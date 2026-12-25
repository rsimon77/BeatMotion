import BeatCore
import BubbleCore
import MotionKit
import SwiftUI

package struct DiverView: View {
    let model: DiverModel
    let leave: () -> Void

    /// - Parameter leave: vissza a játékválasztóhoz.
    package init(model: DiverModel, leave: @escaping () -> Void) {
        self.model = model
        self.leave = leave
    }

    package var body: some View {
        DiverLayout(model: model, phase: model.phase, cameraStatus: model.camera.status, needsStepBack: model.needsStepBack, scene: scene, leave: leave)
            .preferredColorScheme(.dark)
            .keepsDisplayAwake()
            .onAppear { model.enter() }
    }

    private func scene() -> DiveScene {
        switch model.phase {
        case .diving(let game): return DiveScene(game, poses: model.poses, outlines: model.outlines, name: model.name)
        case .trial(let trial):
            model.noteDrawn()
            return DiveScene(trial, spaces: model.spaces, poses: model.poses, outlines: model.outlines)
        default: return DiveScene()
        }
    }
}

struct DiverLayout: View {
    let model: DiverModel
    let phase: DiverModel.Phase
    var cameraStatus = CameraController.Status.running
    var needsStepBack = false
    let scene: @MainActor () -> DiveScene
    var leave: () -> Void = {}

    @Environment(\.isSnapshot) private var isSnapshot

    /// A kupolának úszó állat ugyanoda ér, ahol a repedés nyílik.
    private func visitor(in size: CGSize) -> OceanVisitor? {
        guard case .diving(let game) = phase, let attack = game.attack, size.width > 0, size.height > 0 else { return nil }
        let p = StageView(size: size, players: game.map.homes.count).point(attack.spot)
        // A játék órája a kameráé, az pedig a gép közös órája; állóképen a pillanathoz mérünk.
        return OceanVisitor(animal: attack.animal, spot: CGPoint(x: p.x / size.width, y: p.y / size.height), side: attack.side,
                            hitsAt: attack.hitsAt - (isSnapshot ? game.now : 0))
    }

    private var isPlaying: Bool {
        switch phase {
        case .diving, .trial: true
        default: false
        }
    }

    private var isCameraNeeded: Bool {
        if case .standing = phase { true } else { isPlaying }
    }

    var body: some View {
        ZStack {
            // Játék közben kicsit sötétebb, hogy a lékek és a figurák kiemelkedjenek.
            GeometryReader { OceanStage(light: isPlaying ? 0.62 : 0.8, visitor: visitor(in: $0.size)) }.ignoresSafeArea()
            if isPlaying { DiveStage(scene: scene) }
            if isCameraNeeded, cameraStatus == .denied || cameraStatus == .missing {
                noCamera
            } else {
                switch phase {
                case .start: startScreen
                case .standing(let progress): standing(progress)
                case .diving(let game): diving(game)
                case .result(let game): DiveResult(game: game, again: { model.start() }, back: model.backToStart)
                case .trial(let trial): trying(trial)
                case .trialDone(let report):
                    ReportCard(report: report, players: model.playerCount, again: { model.start(isTrial: true) }, back: model.backToStart)
                }
            }
        }
        .foregroundStyle(Theme.text)
        .tint(Theme.gold)
    }

    private var noCamera: some View {
        MessageCard(title: cameraStatus == .denied ? "A kamera le van tiltva" : "Nem találok kamerát",
                    message: cameraStatus == .denied
                        ? "Engedélyezd a BeatMotionnak: Rendszerbeállítások → Adatvédelem és biztonság → Kamera."
                        : "Csatlakoztass egy kamerát, és próbáld újra.") {
            Button("Vissza", action: model.backToStart).buttonStyle(.big)
        }
    }

    // MARK: Kezdőképernyő

    private var startScreen: some View {
        VStack(spacing: 14) {
            Text("Buborékbúvár").font(Theme.display(92)).foregroundStyle(.white).neon(DiverColor.deep, radius: 14)
                .accessibilityAddTraits(.isHeader)
            VStack(alignment: .leading, spacing: 14) {
                rule("hand.raised.fill", "Betört a víz! Tartsd a kezed a tenyeres lékre, amíg be nem forr.")
                rule("shoe.fill", "A cipős lékre a lábadat tedd.")
                rule("drop.fill", "Ha megtelik vízzel a kupola, vége a merülésnek.")
                choice("Játékosok") {
                    ForEach(1...2, id: \.self) { count in
                        option(count == 1 ? "Egy játékos" : "Két játékos", isOn: model.playerCount == count) { model.playerCount = count }
                    }
                }
                choice("Fokozat") {
                    ForEach(DiveDifficulty.allCases, id: \.self) { level in
                        option(level.title, isOn: model.difficulty == level) { model.difficulty = level }
                    }
                }
            }
            .panel(padding: 22, border: DiverColor.light.opacity(0.5))
            .frame(maxWidth: 1180)
            Button("Merülés!") { model.start() }
                .buttonStyle(BigButtonStyle(kind: .primary, size: 46)).keyboardShortcut(.defaultAction)
            HStack(spacing: 24) {
                Button("Játékválasztó", action: leave)
                Button("Kamerapróba") { model.start(isTrial: true) }
            }
            .buttonStyle(.big)
        }
        .padding(16)
    }

    private func rule(_ icon: String, _ text: String) -> some View {
        HStack(spacing: 20) {
            Image(systemName: icon).font(.system(size: 38, weight: .bold)).foregroundStyle(Theme.gold).frame(width: 56)
            Text(text).font(Theme.body(30)).fixedSize(horizontal: false, vertical: true)
        }
    }

    private func choice(_ title: String, @ViewBuilder _ options: () -> some View) -> some View {
        HStack(spacing: 14) {
            Text(title).font(Theme.body(28, .bold)).frame(width: 170, alignment: .leading)
            options()
        }
    }

    private func option(_ title: String, isOn: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) { Text(title).frame(maxWidth: .infinity) }
            .buttonStyle(ChoiceStyle(color: DiverColor.light, isOn: isOn, size: 28))
            .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    // MARK: Beállás és játék

    private func standing(_ progress: [Double]) -> some View {
        VStack(spacing: 24) {
            Text(needsStepBack ? "Lépj hátrébb!" : "Állj be, és maradj nyugton!").font(Theme.display(54))
            Text(needsStepBack ? "A lábad nem látszik a képen." : "Kezek a test mellett.").font(Theme.body(30))
            CameraPanel(camera: model.camera, colors: Array(DiverColor.players.prefix(progress.count)), outlines: model.outlines)
                .frame(maxWidth: 1000, maxHeight: 580)
            HStack(spacing: 40) {
                ForEach(progress.indices, id: \.self) { i in
                    Meter(value: progress[i], color: DiverColor.players[i], label: "\(model.name(i) ?? "\(i + 1). játékos") beállása").frame(width: 380)
                }
            }
            Button("Vissza", action: model.backToStart).buttonStyle(.big)
        }
        .panel(padding: 34, border: DiverColor.light.opacity(0.5))
        .padding(30)
    }

    private func diving(_ game: Dive) -> some View {
        let banner = DiveBanner(game)
        return ZStack {
            VStack {
                HStack(alignment: .top) {
                    HStack(spacing: 14) {
                        stat("\(game.wave + 1)/\(Dive.waveCount)", "hullám")
                        stat(game.isWaveRunning ? "\(Int(game.remaining.rounded(.up)))" : "–", "másodperc")
                        WaterGauge(water: game.water)
                    }
                    .plate()
                    .frame(maxWidth: .infinity, alignment: .leading)
                    // A felirat a kamerakép helyére kerül: lejjebb léket takarna.
                    camera.opacity(banner == nil ? 1 : 0)
                    stat(game.score.formatted(.number.locale(Locale(identifier: "hu_HU"))), "pont").frame(minWidth: 200).plate()
                        .frame(maxWidth: .infinity, alignment: .trailing)
                }
                Spacer()
                HStack(alignment: .bottom) {
                    Button("Vissza", action: model.backToStart).buttonStyle(BigButtonStyle(size: 18)).keyboardShortcut(.cancelAction)
                    Spacer()
                }
            }
            .padding(30)
            // A felirat a kamerakép helyére kerül: lejjebb léket takarna. Ha középen nem fér el, a két tábla közé csúszik.
            if let banner {
                ViewThatFits(in: .horizontal) {
                    BannerCard(banner: banner).fixedSize().padding(.horizontal, 505)
                    BannerCard(banner: banner).padding(.leading, 505).padding(.trailing, 290)
                }
                .frame(maxWidth: .infinity).padding(.top, 30).frame(maxHeight: .infinity, alignment: .top)
            }
            if game.isLost {
                Text("Elöntött a víz!").font(Theme.display(84)).foregroundStyle(.white)
                    .panel(padding: 40, border: DiverColor.light)
            } else if !game.isWaveRunning {
                announcement(game)
            }
        }
    }

    /// Fent középen, ahová sem lék, sem láb nem kerül.
    private var camera: some View {
        CameraPanel(camera: model.camera, colors: Array(DiverColor.players.prefix(model.playerCount)), outlines: model.outlines).frame(width: 220)
    }

    private func announcement(_ game: Dive) -> some View {
        VStack(spacing: 6) {
            Text("\(game.wave + 1). hullám").font(Theme.display(84)).foregroundStyle(.white)
            Text(["Kezeket a lékre!", "Most már a lábad is kell!", "Nyújtózz nagyot!"][min(2, game.wave)]).font(Theme.body(38))
            Text("\(max(1, Int(game.remaining.rounded(.up))))").font(Theme.display(72)).monospacedDigit().foregroundStyle(Theme.gold)
        }
        .panel(padding: 34, border: DiverColor.light.opacity(0.6))
    }

    private func trying(_ trial: Trial) -> some View {
        VStack {
            HStack(alignment: .top) {
                stat("\(Int(trial.remaining.rounded(.up)))", "másodperc").plate().frame(maxWidth: .infinity, alignment: .leading)
                camera
                stat("\(trial.hits)", "találat").plate().frame(maxWidth: .infinity, alignment: .trailing)
            }
            Spacer()
            HStack(alignment: .bottom) {
                Button("Vissza", action: model.backToStart)
                Spacer()
                if model.playerCount > 1 {
                    Button("Felcserélődött a két szín (szóköz): \(model.swaps)", action: model.noteSwap).keyboardShortcut(.space, modifiers: [])
                }
            }
            .buttonStyle(BigButtonStyle(size: 18))
        }
        .padding(30)
    }

    private func stat(_ value: String, _ label: String) -> some View {
        VStack(spacing: 0) {
            Text(value).font(Theme.display(58)).monospacedDigit().foregroundStyle(.white)
            Text(label).font(Theme.body(24))
        }
        .frame(minWidth: 130)
    }
}

extension View {
    /// Sötét alátét a számoknak, hogy a világos víz előtt is olvashatók legyenek.
    fileprivate func plate() -> some View {
        padding(.horizontal, 24).padding(.vertical, 12).background(DiverColor.deep.opacity(0.72), in: RoundedRectangle(cornerRadius: 24))
    }
}

extension DiveDifficulty {
    var title: String {
        switch self {
        case .easy: "Könnyű"
        case .normal: "Közepes"
        case .hard: "Nehéz"
        }
    }
}

/// Figyelmeztetés merülés közben. Egyszerre egy: a repedés és az állat fontosabb, a vízszintet a mérő is mutatja.
struct DiveBanner: Equatable {
    var title: String
    var detail: String?
    var icon: String

    static let highWater = 0.7

    init?(approaching animal: Dive.Animal?, isImpactOpen: Bool, water: Double, players: Int) {
        let seal = players == 1 ? "Tömd be" : "Tömjétek be"
        if isImpactOpen {
            (title, detail, icon) = ("Megrepedt az üveg!", "\(seal)!", "hand.raised.fill")
        } else if let animal {
            let name = switch animal {
            case .whale: "bálna"
            case .fish: "óriáshal"
            case .turtle: "teknős"
            case .manta: "rája"
            }
            (title, detail, icon) = ("\(players == 1 ? "Vigyázz" : "Vigyázzatok"),", "jön egy \(name)!", "exclamationmark.triangle.fill")
        } else if water > Self.highWater {
            (title, detail, icon) = ("Sok a víz!", "\(seal) gyorsan!", "drop.fill")
        } else {
            return nil
        }
    }

    init?(_ game: Dive) {
        guard !game.isLost else { return nil }
        let coming = game.attack.flatMap { game.isWaveRunning && game.now < $0.hitsAt ? $0.animal : nil }
        self.init(approaching: coming, isImpactOpen: game.leaks.contains { $0.kind == .impact }, water: game.water,
                  players: game.map.homes.count)
    }
}

private struct BannerCard: View {
    let banner: DiveBanner

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: banner.icon).font(.system(size: 36, weight: .bold)).foregroundStyle(Theme.gold)
            VStack(spacing: 2) {
                Text(banner.title).font(Theme.body(32, .black)).foregroundStyle(.white)
                if let detail = banner.detail { Text(detail).font(Theme.body(30, .bold)).foregroundStyle(Theme.gold) }
            }
        }
        .multilineTextAlignment(.center)
        .lineLimit(1).minimumScaleFactor(0.6)
        .padding(.horizontal, 18).padding(.vertical, 14)
        .background(DiverColor.deep.opacity(0.9), in: RoundedRectangle(cornerRadius: 26))
        .overlay(RoundedRectangle(cornerRadius: 26).strokeBorder(Theme.gold, lineWidth: 3))
        .accessibilityElement(children: .combine)
    }
}

/// Függőleges cső a vízzel; 70% fölött figyelmeztető színű.
private struct WaterGauge: View {
    let water: Double

    var body: some View {
        let isHigh = water > DiveBanner.highWater, color = isHigh ? Theme.sun : DiverColor.light
        HStack(spacing: 8) {
            ZStack(alignment: .bottom) {
                Capsule().fill(.white.opacity(0.12))
                Rectangle().fill(color).frame(height: 84 * min(1, max(0, water)))
            }
            .frame(width: 28, height: 84)
            .clipShape(Capsule())
            .overlay(Capsule().strokeBorder(isHigh ? Theme.sun : .white.opacity(0.7), lineWidth: 3))
            VStack(spacing: 0) {
                Text("\(Int((water * 100).rounded()))%").font(Theme.display(34)).monospacedDigit()
                    .foregroundStyle(isHigh ? Theme.sun : .white)
                Text("víz").font(Theme.body(24))
            }
            .lineLimit(1).minimumScaleFactor(0.7)
            .frame(width: 92)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Víz a kupolában: \(Int((water * 100).rounded())) százalék")
    }
}

/// A kör végének címe és, vereségnél, a vigasztaló sor.
struct DiveResultText {
    var title: String
    var line: String?

    init(isLost: Bool, stars: Int, players: Int) {
        if isLost {
            title = "Elöntött a víz!"
            line = players == 1 ? "Ezt most elvesztetted. Próbáld újra!" : "Ezt most mindketten elvesztettétek. Próbáljátok újra!"
        } else {
            title = ["Szép merülés!", "Nagyszerű merülés!", "Hibátlan búvármunka!"][min(3, max(1, stars)) - 1]
        }
    }
}

/// A kör vége: csillagok és a közös pont, vagy a közös vereség.
struct DiveResult: View {
    let game: Dive
    let again: () -> Void
    let back: () -> Void

    var body: some View {
        let text = DiveResultText(isLost: game.isLost, stars: game.stars, players: game.map.homes.count)
        VStack(spacing: game.isLost ? 22 : 28) {
            if game.isLost { FloatingDuck().frame(width: 360, height: 170) }
            Text(text.title).font(Theme.display(64)).foregroundStyle(.white)
            if let line = text.line {
                Text(line).font(Theme.body(34, .bold)).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
            } else {
                stars
            }
            Text("\(game.score.formatted(.number.locale(Locale(identifier: "hu_HU")))) pont")
                .font(Theme.display(game.isLost ? 60 : 76)).foregroundStyle(Theme.gold)
            VStack(spacing: 8) {
                Text("\(game.sealed) lék betömve, \(game.missed) kimaradt")
                if !game.isLost, game.surprises > 0 { Text("\(game.surprises) meglepetés elkapva") }
            }
            .font(Theme.body(32))
            HStack(spacing: 28) {
                Button("Újra!", action: again).buttonStyle(BigButtonStyle(kind: .primary, size: 40)).keyboardShortcut(.defaultAction)
                Button("Vissza", action: back).buttonStyle(BigButtonStyle(size: 32))
            }
        }
        .panel(padding: game.isLost ? 36 : 50, border: DiverColor.light.opacity(0.6))
        .padding(30)
    }

    private var stars: some View {
        HStack(spacing: 34) {
            ForEach(1...3, id: \.self) { i in
                Image(systemName: i <= game.stars ? "star.fill" : "star").font(.system(size: 120, weight: .bold))
                    .foregroundStyle(i <= game.stars ? Theme.gold : Theme.text.opacity(0.35))
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(game.stars) csillag a háromból")
    }
}

/// Hullámokon ringatózó gumikacsa: a vereség se legyen ijesztő.
private struct FloatingDuck: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isSnapshot) private var isSnapshot

    var body: some View {
        TimelineView(.animation(paused: isSnapshot || reduceMotion)) { timeline in
            let clock = isSnapshot || reduceMotion ? 0 : timeline.date.timeIntervalSinceReferenceDate
            Canvas { context, size in
                let r = size.height * 0.52
                var duck = context
                duck.translateBy(x: size.width / 2, y: size.height * 0.52 + sin(clock * 1.6) * 5)
                duck.rotate(by: .radians(sin(clock * 1.1) * 0.07))
                CreatureArt.draw(.duck, in: duck, radius: r, look: sin(clock * 0.9), isBlinking: false, clock: clock)
                for layer in 0..<2 {
                    var wave = Path()
                    for step in 0...48 {
                        let x = Double(step) / 48
                        let y = size.height * (0.76 + 0.11 * Double(layer)) + sin(x * 19 + clock * (1.5 + Double(layer))) * 6
                        let p = CGPoint(x: x * size.width, y: y)
                        if step == 0 { wave.move(to: p) } else { wave.addLine(to: p) }
                    }
                    var body = wave
                    body.addLine(to: CGPoint(x: size.width, y: size.height))
                    body.addLine(to: CGPoint(x: 0, y: size.height))
                    body.closeSubpath()
                    context.fill(body, with: .color(DiverColor.water.opacity(layer == 0 ? 0.85 : 0.95)))
                    context.stroke(wave, with: .color(DiverColor.light), style: StrokeStyle(lineWidth: 4, lineCap: .round))
                }
            }
        }
        .accessibilityHidden(true)
    }
}

/// A mérés eredménye soronként, a felnőttnek.
struct ReportCard: View {
    let report: TrialReport
    let players: Int
    let again: () -> Void
    let back: () -> Void

    var body: some View {
        VStack(spacing: 30) {
            Text(report.isGood ? "Mehet a játék!" : "Ezen még igazítani kell")
                .font(Theme.display(60)).foregroundStyle(report.isGood ? Theme.turquoise : Theme.sun)
            Grid(alignment: .leading, horizontalSpacing: 40, verticalSpacing: 20) {
                row(report.isLatencyGood, "Késés", report.latency.map { "\(Int(($0 * 1000).rounded())) ms" } ?? "nem mérhető", "legfeljebb 120 ms")
                row(report.areHandsGood, "Kézzel eltalált körök", score(report.hands), "legalább 90%")
                row(report.areFeetGood, "Lábbal eltalált körök", score(report.feet), "legalább 75%")
                row(report.areAnklesGood, "Látszottak a bokák", report.anklesVisible.map(percent) ?? "nem mérhető", "legalább 80%")
                if players > 1 { row(report.areSwapsGood, "Felcserélődések", "\(report.swaps)", "percenként legfeljebb 1") }
            }
            HStack(spacing: 28) {
                Button("Újra", action: again).buttonStyle(BigButtonStyle(kind: .primary, size: 32))
                Button("Vissza", action: back).buttonStyle(BigButtonStyle(size: 32))
            }
        }
        .panel(padding: 44, border: DiverColor.light.opacity(0.5))
        .padding(40)
    }

    private func row(_ isGood: Bool, _ name: String, _ value: String, _ limit: String) -> some View {
        GridRow {
            Image(systemName: isGood ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                .foregroundStyle(isGood ? Theme.turquoise : Theme.sun)
                .accessibilityLabel(isGood ? "rendben" : "gyenge")
            Text(name)
            Text(value).font(Theme.body(32, .black)).monospacedDigit()
            Text(limit).foregroundStyle(Theme.soft).font(Theme.body(24))
        }
        .font(Theme.body(30))
    }

    private func percent(_ share: Double) -> String { "\(Int((share * 100).rounded()))%" }

    private func score(_ score: TrialReport.Score) -> String {
        score.share.map { "\(percent($0)) (\(score.hits)/\(score.total))" + (score.late.map { ", később még \($0)" } ?? "") } ?? "nem volt kör"
    }
}
