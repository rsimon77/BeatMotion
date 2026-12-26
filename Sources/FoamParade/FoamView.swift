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
        FoamLayout(model: model, phase: model.phase, cameraStatus: model.camera.status, needsStepBack: model.needsStepBack,
                   isAway: model.isAway, scene: {
            model.noteDrawn()
            return model.scene()
        }, gameScene: { model.gameScene(calm: $0) }, leave: leave)
        .preferredColorScheme(.dark)
        .keepsDisplayAwake()
        .onAppear { model.enter() }
    }
}

struct FoamLayout: View {
    let model: FoamModel
    let phase: FoamModel.Phase
    var cameraStatus = CameraController.Status.running
    var needsStepBack = false
    var isAway = false
    var scene: @MainActor () -> FoamScene = { FoamScene() }
    /// A paraméter a csökkentett mozgás.
    var gameScene: @MainActor (Bool) -> FoamGameScene = { _ in FoamGameScene() }
    var leave: () -> Void = {}

    @Environment(\.isSnapshot) private var isSnapshot
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var isCameraNeeded: Bool {
        switch phase {
        case .standing, .playing, .trial: true
        case .start, .result, .trialDone: false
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
                                     colors: FoamGameStage.colors, border: Theme.turquoise.opacity(0.6), name: model.name, back: model.backToStart)
                    }
                case .playing(let game): Fitted { playing(game) }
                case .result(let game): Fitted { result(game) }
                case .trial(let trial): Fitted { trying(trial) }
                case .trialDone(let result):
                    Fitted { FoamTrialCard(result: result, again: { model.start(isTrial: true) }, back: model.backToStart) }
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
        } else if case .playing(let game) = phase {
            let players = game.stage.homes.count
            if isSnapshot {
                FoamGameStage(scene: gameScene(reduceMotion), players: players)
            } else {
                TimelineView(.animation) { _ in FoamGameStage(scene: gameScene(reduceMotion), players: players) }
            }
        } else {
            FoamShowcase()
            FoamArt.ink.opacity(0.30).ignoresSafeArea()
        }
    }

    // MARK: Kezdőképernyő

    private var startScreen: some View {
        VStack(spacing: 26) {
            Text("Habparádé").font(Theme.display(110)).foregroundStyle(.white).neon(Theme.turquoise, radius: 16)
                .accessibilityAddTraits(.isHeader)
            VStack(alignment: .leading, spacing: 18) {
                HStack(spacing: 40) {
                    rule("bubbles.and.sparkles.fill", "Habozd be az ablakot!")
                    rule("arrow.down.to.line", "Húzd le a habot!")
                    rule("shoe.fill", "Száraz a szivacs? Taposs a pedálra!")
                }
                .padding(.bottom, 8)
                choice("Játékosok") {
                    ForEach(1...2, id: \.self) { count in
                        option(count == 1 ? "Egy játékos" : "Két játékos", isOn: model.playerCount == count) { model.playerCount = count }
                    }
                }
                if model.playerCount == 1, model.names.count == 2 {
                    choice("Ki játszik?") {
                        ForEach(model.names, id: \.self) { name in
                            option(name, isOn: model.soloName == name) { model.pickedName = name }
                        }
                    }
                }
                choice("Fokozat") {
                    ForEach(FoamDifficulty.allCases, id: \.self) { level in
                        option(level.title, isOn: model.difficulty == level) { model.difficulty = level }
                    }
                }
                HStack(spacing: 14) {
                    Text("Egyéni igazítás").font(Theme.body(28, .bold)).lineLimit(1).fixedSize().frame(width: 250, alignment: .leading)
                    option("Be", isOn: model.adapts) { model.adapts = true }.frame(width: 130)
                    option("Ki", isOn: !model.adapts) { model.adapts = false }.frame(width: 130)
                    Text("A játék megjegyzi, ki meddig ér el.").font(Theme.body(24)).foregroundStyle(Theme.soft)
                }
            }
            .panel(padding: 34, border: Theme.turquoise.opacity(0.6))
            .frame(width: 1560)
            Button("Mossuk le!") { model.start() }
                .buttonStyle(BigButtonStyle(kind: .primary, size: 48)).keyboardShortcut(.defaultAction)
            HStack(spacing: 24) {
                Button("Játékválasztó", action: leave).keyboardShortcut(.cancelAction)
                Button("Kamerapróba") { model.start(isTrial: true) }
            }
            .buttonStyle(.big)
        }
    }

    private func rule(_ icon: String, _ text: String) -> some View {
        HStack(spacing: 14) {
            Image(systemName: icon).font(.system(size: 36, weight: .bold)).foregroundStyle(Theme.gold).accessibilityHidden(true)
            Text(text).font(Theme.body(28)).lineLimit(1).minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity)
    }

    private func choice(_ title: String, @ViewBuilder _ options: () -> some View) -> some View {
        HStack(spacing: 14) {
            Text(title).font(Theme.body(28, .bold)).frame(width: 250, alignment: .leading)
            options()
        }
    }

    private func option(_ title: String, isOn: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) { Text(title).frame(maxWidth: .infinity) }
            .buttonStyle(ChoiceStyle(color: Theme.gold, isOn: isOn, size: 28))
            .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    // MARK: Játék

    private func playing(_ game: FoamGame) -> some View {
        ZStack {
            FoamHUD(game: game, name: model.name)
            backButton
            if isAway { comeBack(game.stage.homes.count) }
        }
    }

    private var backButton: some View {
        VStack {
            Spacer()
            HStack {
                Button("Vissza", action: model.backToStart).buttonStyle(BigButtonStyle(size: 30)).keyboardShortcut(.cancelAction)
                Spacer()
            }
            .padding(.horizontal, 24).padding(.bottom, 8)
        }
    }

    private func comeBack(_ players: Int) -> some View {
        Text(players == 1 ? "Gyere vissza a kamera elé!" : "Gyertek vissza a kamera elé!").font(Theme.display(58)).foregroundStyle(.white)
            .panel(padding: 44, border: Theme.gold)
    }

    // MARK: Eredmény

    static func title(stars: Int) -> String { stars >= 3 ? "Ragyog az egész ház!" : stars == 2 ? "Szép tiszta munka!" : "Jó kezdés!" }

    private func result(_ game: FoamGame) -> some View {
        VStack(spacing: 22) {
            Text(Self.title(stars: game.stars)).font(Theme.display(68)).foregroundStyle(.white)
            HStack(spacing: 30) {
                ForEach(1...3, id: \.self) { i in
                    Image(systemName: i <= game.stars ? "star.fill" : "star").font(.system(size: 92, weight: .bold))
                        .foregroundStyle(i <= game.stars ? Theme.gold : Theme.text.opacity(0.35))
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(game.stars) csillag a háromból")
            Text("\(game.score.formatted(.number.locale(Self.hungarian))) pont").font(Theme.display(70)).foregroundStyle(Theme.gold)
            HStack(spacing: 20) {
                ForEach(Array(game.rooms.enumerated()), id: \.offset) { window, room in
                    if let kind = RoomKind(rawValue: room) {
                        VStack(spacing: 8) {
                            RoomThumbnail(room: kind, daylight: Double(window)).frame(width: 350, height: 230).clipShape(RoundedRectangle(cornerRadius: 16))
                                .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(.white.opacity(0.7), lineWidth: 3))
                                .accessibilityHidden(true)
                            Text(kind.title).font(Theme.body(26, .bold)).lineLimit(1)
                        }
                    }
                }
            }
            VStack(spacing: 6) {
                ForEach(FoamHUD.order(game.stage.homes), id: \.self) { i in
                    Text("\(model.name(i) ?? "\(i + 1). játékos"): \(Self.area(game.washed[i])) m² tiszta ablak")
                        .font(Theme.body(36, .bold)).foregroundStyle(FoamGameStage.colors[i % 2])
                }
            }
            HStack(spacing: 28) {
                Button("Újra!") { model.start() }.buttonStyle(BigButtonStyle(kind: .primary, size: 40)).keyboardShortcut(.defaultAction)
                Button("Vissza", action: model.backToStart).buttonStyle(BigButtonStyle(size: 32)).keyboardShortcut(.cancelAction)
            }
        }
        .padding(.horizontal, 30)
        .panel(padding: 40, border: Theme.turquoise.opacity(0.6))
    }

    private static let hungarian = Locale(identifier: "hu_HU")
    static func area(_ value: Double) -> String { value.formatted(.number.precision(.fractionLength(1)).locale(hungarian)) }

    // MARK: Kamerapróba

    private func trying(_ trial: FoamTrial) -> some View {
        ZStack {
            VStack {
                progress(trial).plate(FoamArt.ink, border: Theme.gold).padding(.top, 20)
                Spacer()
            }
            backButton
            if trial.unseen > 0.6 {
                comeBack(1)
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

private extension FoamDifficulty {
    var title: String {
        switch self {
        case .easy: "Könnyű"
        case .normal: "Közepes"
        case .hard: "Nehéz"
        }
    }
}

/// Egy kész szoba kicsi képe tiszta ablakkal, ünneplő lakókkal.
private struct RoomThumbnail: View {
    let room: RoomKind, daylight: Double
    @Environment(\.isSnapshot) private var isSnapshot
    @State private var image: CGImage?
    @MainActor private static var made: [String: CGImage] = [:]

    private var key: String { "\(room)-\(daylight)" }

    var body: some View {
        ZStack {
            Color(red: 0.36, green: 0.45, blue: 0.66)
            if let image = image ?? Self.made[key] ?? (isSnapshot ? make() : nil) {
                Image(decorative: image, scale: 1).resizable().aspectRatio(contentMode: .fill)
            }
        }
        .task {
            guard image == nil, !isSnapshot else { return }
            await GlassPipeline.shared?.prepare(room)
            image = make()
        }
    }

    private func make() -> CGImage? {
        if let ready = Self.made[key] { return ready }
        // A teljes képből csak az üveg mögötti szoba kell.
        let scene = GlassScene(room: room, daylight: daylight, party: 1), size = CGSize(width: 1440, height: 1097), view = FoamViewport(size)
        let from = view.point([-1.08, 2.02]), to = view.point([1.08, 0.6])
        let whole = GlassRenderer.image(scene, GlassWatcher.still(scene, time: 14.2), width: Int(size.width), height: Int(size.height))?.image
        let image = whole?.cropping(to: CGRect(x: from.x, y: from.y, width: to.x - from.x, height: to.y - from.y))
        Self.made[key] = image
        return image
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

/// A játékválasztó plakátja: habos cukrászdaablak, amelyen a lehúzó kígyózó tiszta csíkot hagyott, körülötte buborékok.
package struct FoamPoster: View {
    @Environment(\.isSnapshot) private var isSnapshot
    @State private var image: CGImage?
    @MainActor private static var made: CGImage?

    package init() {}

    package var body: some View {
        GeometryReader { geometry in
            let size = geometry.size
            ZStack(alignment: .top) {
                FoamArt.ink
                // Az alján a felirat áll, oda már nem kell kép.
                if let image = image ?? Self.made ?? (isSnapshot ? Self.make() : nil) {
                    Image(decorative: image, scale: 1).resizable().aspectRatio(contentMode: .fill)
                        .frame(width: size.width, height: size.height * 0.78, alignment: .top).clipped()
                        .mask(LinearGradient(stops: [.init(color: .black, location: 0.86), .init(color: .clear, location: 1)], startPoint: .top, endPoint: .bottom))
                }
                Canvas { context, size in bubbles(context, size) }
            }
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
        .task {
            guard image == nil, !isSnapshot else { return }
            await GlassPipeline.shared?.prepare(.bakery)
            image = Self.make()
        }
    }

    private static func make() -> CGImage? {
        if let made { return made }
        var glass = FoamCore.Glass(origin: [-0.7, 0.3], size: [1.4, 1.9], seed: 5)
        glass.coverWithFoam()
        // S alakban, folyamatosan forduló éllel végighúzva.
        func blade(_ k: Int) -> Blade {
            let t = Double(k) / 120, a = t * 3 * .pi, y = 2.18 - 1.5 * t, x = cos(a) * 0.62
            let way = SIMD2(-sin(a) * 0.62 * 3 * .pi, -1.5), long = (way.x * way.x + way.y * way.y).squareRoot()
            return Blade(center: [x, y], across: [-way.y / long, way.x / long])
        }
        for k in 0..<120 { glass.pull(from: blade(k), to: blade(k + 1), width: 0.34) }
        let scene = GlassScene(room: .bakery, panes: [.init(origin: glass.origin, size: glass.size, glass: glass)], tall: 2.6, wide: 1.75)
        made = GlassRenderer.image(scene, GlassWatcher.still(scene, time: 3), width: 720, height: 1264)?.image
        return made
    }

    private static let spots: [(x: Double, y: Double, r: Double)] = {
        var random = SplitMix64(seed: 4)
        return (0..<26).map { _ in (.random(in: 0...1, using: &random), .random(in: 0.05...0.72, using: &random), .random(in: 0.008...0.04, using: &random)) }
    }()

    private func bubbles(_ context: GraphicsContext, _ size: CGSize) {
        for bubble in Self.spots {
            let r = min(size.width, size.height) * bubble.r * 1.4, c = CGPoint(x: size.width * bubble.x, y: size.height * bubble.y)
            let disc = Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2))
            context.fill(disc, with: .radialGradient(Gradient(colors: [.white.opacity(0.05), Theme.turquoise.opacity(0.45)]), center: c, startRadius: r * 0.3, endRadius: r))
            context.stroke(disc, with: .color(.white.opacity(0.8)), lineWidth: max(1, r * 0.07))
            context.fill(Path(ellipseIn: CGRect(x: c.x - r * 0.5, y: c.y - r * 0.55, width: r * 0.35, height: r * 0.25)), with: .color(.white))
        }
    }
}
