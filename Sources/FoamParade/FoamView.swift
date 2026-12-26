import BeatCore
import FoamCore
import MotionKit
import SwiftUI

package struct FoamView: View {
    let model: FoamModel
    let leave: () -> Void

    /// - Parameter leave: vissza a játékválasztóhoz.
    package init(model: FoamModel, leave: @escaping () -> Void) {
        self.model = model
        self.leave = leave
    }

    package var body: some View {
        FoamLayout(model: model, phase: model.phase, cameraStatus: model.camera.status, needsStepBack: model.needsStepBack, scene: {
            model.noteDrawn()
            return model.scene()
        }, leave: leave)
        .preferredColorScheme(.dark)
        .keepsDisplayAwake()
    }
}

struct FoamLayout: View {
    let model: FoamModel
    let phase: FoamModel.Phase
    var cameraStatus = CameraController.Status.running
    var needsStepBack = false
    let scene: @MainActor () -> FoamScene
    var leave: () -> Void = {}

    @Environment(\.isSnapshot) private var isSnapshot

    private var isCameraNeeded: Bool {
        switch phase {
        case .standing, .trial: true
        case .start, .trialDone: false
        }
    }

    var body: some View {
        ZStack {
            stage
            if isCameraNeeded, cameraStatus == .denied || cameraStatus == .missing {
                NoCameraCard(status: cameraStatus, back: model.backToStart)
            } else {
                switch phase {
                case .start: Fitted { startScreen }
                case .standing(let progress):
                    Fitted {
                        StandingCard(camera: model.camera, outlines: model.outlines, progress: progress, needsStepBack: needsStepBack,
                                     colors: [Theme.violet], border: Theme.turquoise.opacity(0.6), name: { _ in nil }, back: model.backToStart)
                    }
                case .trial(let trial): Fitted { trying(trial) }
                case .trialDone(let result): Fitted { FoamTrialCard(result: result, again: model.startTrial, back: model.backToStart) }
                }
            }
        }
        .foregroundStyle(Theme.text)
        .tint(Theme.gold)
    }

    @ViewBuilder private var stage: some View {
        if case .trial = phase {
            // A kijelző ütemére rajzol, így a mért késés a valódi.
            if isSnapshot { FoamStage(scene: scene()) } else { TimelineView(.animation) { _ in FoamStage(scene: scene()) } }
        } else {
            FoamShowcase()
            FoamArt.ink.opacity(0.30).ignoresSafeArea()
        }
    }

    private var startScreen: some View {
        VStack(spacing: 34) {
            Text("Habparádé").font(Theme.display(110)).foregroundStyle(.white).neon(Theme.turquoise, radius: 16)
                .accessibilityAddTraits(.isHeader)
            VStack(spacing: 14) {
                Text("A játék még készül.").font(Theme.display(48)).foregroundStyle(.white)
                Text("A kamerapróba már megy: megmutatja, jól követi-e a szivacs a kezedet.").font(Theme.body(32))
            }
            .panel(padding: 40, border: Theme.turquoise.opacity(0.6))
            Button("Kamerapróba", action: model.startTrial)
                .buttonStyle(BigButtonStyle(kind: .primary, size: 48)).keyboardShortcut(.defaultAction)
            Button("Játékválasztó", action: leave).buttonStyle(BigButtonStyle(size: 32)).keyboardShortcut(.cancelAction)
        }
    }

    // MARK: Kamerapróba

    private func trying(_ trial: FoamTrial) -> some View {
        ZStack {
            VStack {
                progress(trial).plate(FoamArt.ink, border: Theme.gold).padding(.top, 20)
                Spacer()
                HStack {
                    Button("Vissza", action: model.backToStart).buttonStyle(BigButtonStyle(size: 30)).keyboardShortcut(.cancelAction)
                    Spacer()
                }
                .padding(.horizontal, 24).padding(.bottom, 8)
            }
            if trial.unseen > 0.6 {
                Text("Gyere vissza a kamera elé!").font(Theme.display(58)).foregroundStyle(.white).panel(padding: 44, border: Theme.gold)
            } else {
                card(trial.step)
            }
        }
    }

    @ViewBuilder private func progress(_ trial: FoamTrial) -> some View {
        switch trial.step {
        case .pedal(let index, _): stat("\(index + 1)/\(FoamTrial.pedalCount)", "pedál")
        case .still(let remaining): stat("\(Int(remaining.rounded(.up)))", "másodperc")
        case .ready, .follow, .done: Text("Kamerapróba").font(Theme.display(40))
        }
    }

    private func stat(_ value: String, _ label: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 14) {
            Text(value).font(Theme.display(44)).monospacedDigit()
            Text(label).font(Theme.body(28))
        }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private func card(_ step: FoamTrial.Step) -> some View {
        switch step {
        case .ready(let limb) where limb.isFoot: card("shoe.fill", "Pedálok", "Lépj rá arra,\namelyik arany!", isReady: true, isLeft: true)
        case .ready(let limb): handCard(limb, isReady: true)
        case .follow(let limb, _): handCard(limb, isReady: false)
        case .pedal(_, let side): card("shoe.fill", side < 0 ? "BAL" : "JOBB", "Lépj a pedálra!", isLeft: side < 0)
        case .still: card("pause.circle.fill", "Most állj!", "Lógasd le a kezed,\nés maradj nyugodtan.", isLeft: true)
        case .done: EmptyView()
        }
    }

    private func handCard(_ limb: Limb, isReady: Bool) -> some View {
        let isLeft = limb == .leftHand
        // Tükörkép: a hüvelykujj belül, a test felé van.
        return card("hand.raised.fill", isLeft ? "BAL KÉZ" : "JOBB KÉZ", "Kövesd a pontot,\nmintha szivacs volna nálad!", isReady: isReady,
                    isLeft: isLeft, isFlipped: !isLeft)
    }

    /// Nagy tábla a kért oldalon, az ablak mellett, hogy a játékost és az üveget ne takarja.
    private func card(_ icon: String, _ title: String, _ text: String, isReady: Bool = false, isLeft: Bool,
                      isFlipped: Bool = false) -> some View {
        VStack(spacing: 18) {
            Text("Készülj!").font(Theme.display(44)).foregroundStyle(.white).opacity(isReady ? 1 : 0).accessibilityHidden(!isReady)
            Image(systemName: icon).font(.system(size: 140, weight: .bold)).foregroundStyle(Theme.gold).frame(height: 170)
                .scaleEffect(x: isFlipped ? -1 : 1).accessibilityHidden(true)
            Text(title).font(Theme.display(60)).foregroundStyle(.white).lineLimit(1).minimumScaleFactor(0.6)
            Text(text).font(Theme.body(32, .bold)).multilineTextAlignment(.center)
        }
        .frame(width: 400)
        .padding(.vertical, 20)
        .plate(FoamArt.ink, border: Theme.gold)
        .frame(maxWidth: .infinity, alignment: isLeft ? .leading : .trailing)
        .padding(.horizontal, 24)
    }
}

/// A kamerapróba eredménye a felnőttnek.
struct FoamTrialCard: View {
    let result: FoamTrialResult
    let again: () -> Void
    let back: () -> Void

    /// Minden elbukott méréshez tartozik tanács.
    static func advice(_ result: FoamTrialResult) -> [String] {
        var advice: [String] = []
        if !result.isOffsetGood || !result.isCoverageGood { advice.append("Állj szembe a kamerával, legyen elég fény, és kövesd végig a pontot.") }
        if !result.arePedalsGood { advice.append("Állj messzebb a kamerától, hogy a lábfejed végig látsszon.") }
        if !result.isIdleGood { advice.append("Állás közben lógasd a kezed nyugodtan a tested mellett.") }
        if !result.isLatencyGood { advice.append("Zárd be a többi programot, mert késik a kép.") }
        return advice
    }

    var body: some View {
        VStack(spacing: 26) {
            Text(result.isGood ? "Mehet a játék!" : "Ezen még igazítani kell")
                .font(Theme.display(60)).foregroundStyle(result.isGood ? Theme.turquoise : Theme.sun)
            Grid(alignment: .leading, horizontalSpacing: 40, verticalSpacing: 14) {
                row(result.isOffsetGood, "A kéz eltérése a ponttól", result.offset.map { "\(Int(($0 * 100).rounded())) cm" } ?? "nem látszott", "legfeljebb 12 cm")
                row(result.isCoverageGood, "Megtisztult sáv", "\(Int((result.coverage * 100).rounded()))%", "legalább 85%")
                row(result.arePedalsGood, "Felismert pedál", "\(result.pedals)/\(FoamTrial.pedalCount)", "legalább 5")
                row(result.isIdleGood, "Véletlenül mosott üveg", "\(area(result.idleArea)) m²", "legfeljebb 0,10 m²")
                row(result.isLatencyGood, "A kép késése", result.latency.map { "\(Int(($0 * 1000).rounded())) ms" } ?? "nincs adat", "legfeljebb 120 ms")
            }
            if !result.isGood {
                VStack(alignment: .leading, spacing: 12) {
                    ForEach(Self.advice(result), id: \.self) { text in Label(text, systemImage: "lightbulb.fill") }
                }
                .font(Theme.body(28, .bold)).foregroundStyle(Theme.gold)
            }
            HStack(spacing: 28) {
                Button("Újra", action: again).buttonStyle(BigButtonStyle(kind: .primary, size: 32)).keyboardShortcut(.defaultAction)
                Button("Vissza", action: back).buttonStyle(BigButtonStyle(size: 32)).keyboardShortcut(.cancelAction)
            }
        }
        .panel(padding: 44, border: Theme.turquoise.opacity(0.6))
    }

    private func row(_ isGood: Bool, _ name: String, _ value: String, _ limit: String) -> some View {
        GridRow {
            Image(systemName: isGood ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                .foregroundStyle(isGood ? Theme.turquoise : Theme.sun)
                .accessibilityLabel(isGood ? "rendben" : "gyenge")
            Text(name)
            Text(value).font(Theme.body(34, .black)).monospacedDigit()
            Text(limit).foregroundStyle(Theme.soft).font(Theme.body(24))
        }
        .font(Theme.body(32))
    }

    private func area(_ value: Double) -> String {
        value.formatted(.number.precision(.fractionLength(2)).locale(Locale(identifier: "hu_HU")))
    }
}

/// A játékválasztó plakátja: poros ablak, amelyen a lehúzó tiszta csíkot hagy, körülötte buborékok.
package struct FoamPoster: View {
    package init() {}

    package var body: some View {
        Canvas { context, size in draw(context, size) }
            .ignoresSafeArea()
            .accessibilityHidden(true)
    }

    private static let bubbles: [(x: Double, y: Double, r: Double)] = {
        var random = SplitMix64(seed: 4)
        return (0..<26).map { _ in (.random(in: 0...1, using: &random), .random(in: 0.05...0.72, using: &random), .random(in: 0.008...0.04, using: &random)) }
    }()

    private func draw(_ context: GraphicsContext, _ size: CGSize) {
        FoamArt.wall(context, CGRect(origin: .zero, size: size))
        let unit = min(size.width, size.height)
        let wide = min(size.width * 0.78, size.height * 0.95), box = CGRect(x: (size.width - wide) / 2, y: size.height * 0.16, width: wide, height: size.height * 0.52)
        FoamArt.window(context, box, frame: unit * 0.035)
        var glass = context
        glass.clip(to: Path(box))
        // A lehúzó S alakú útja kimarad a porból.
        var way = Path()
        way.move(to: CGPoint(x: box.minX - wide * 0.1, y: box.minY + box.height * 0.2))
        way.addCurve(to: CGPoint(x: box.midX, y: box.midY), control1: CGPoint(x: box.maxX * 1.05, y: box.minY), control2: CGPoint(x: box.maxX, y: box.midY))
        way.addCurve(to: CGPoint(x: box.minX + wide * 0.68, y: box.minY + box.height * 0.84), control1: CGPoint(x: box.minX - wide * 0.1, y: box.midY),
                     control2: CGPoint(x: box.minX, y: box.maxY))
        let band = wide * 0.27, path = way.strokedPath(StrokeStyle(lineWidth: band, lineCap: .butt, lineJoin: .round))
        glass.fill(Path(box).subtracting(path), with: .color(Color(red: 0.55, green: 0.60, blue: 0.68).opacity(0.82)))
        glass.stroke(path, with: .color(.white.opacity(0.9)), style: StrokeStyle(lineWidth: wide * 0.025, lineCap: .round, dash: [wide * 0.001, wide * 0.022]))
        squeegee(context, CGPoint(x: box.minX + wide * 0.68, y: box.minY + box.height * 0.84), band)
        for bubble in Self.bubbles {
            let r = unit * bubble.r * 1.4, c = CGPoint(x: size.width * bubble.x, y: size.height * bubble.y)
            let disc = Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2))
            context.fill(disc, with: .radialGradient(Gradient(colors: [.white.opacity(0.05), Theme.turquoise.opacity(0.45)]), center: c, startRadius: r * 0.3, endRadius: r))
            context.stroke(disc, with: .color(.white.opacity(0.8)), lineWidth: max(1, r * 0.07))
            context.fill(Path(ellipseIn: CGRect(x: c.x - r * 0.5, y: c.y - r * 0.55, width: r * 0.35, height: r * 0.25)), with: .color(.white))
        }
    }

    /// Jobbra húzott lehúzó: függőleges gumiél, mögötte nyél.
    private func squeegee(_ context: GraphicsContext, _ c: CGPoint, _ long: Double) {
        var context = context
        context.translateBy(x: c.x, y: c.y)
        context.rotate(by: .degrees(8))
        let part = { (x: Double, y: Double, w: Double, h: Double) in Path(roundedRect: CGRect(x: x * long, y: y * long, width: w * long, height: h * long), cornerRadius: long * 0.05) }
        context.fill(part(0.1, -0.08, 0.75, 0.16), with: .color(Theme.sun))
        context.fill(part(0.02, -0.55, 0.14, 1.1), with: .color(Color(red: 0.88, green: 0.90, blue: 0.95)))
        context.fill(part(-0.04, -0.57, 0.08, 1.14), with: .color(FoamArt.ink))
    }
}
