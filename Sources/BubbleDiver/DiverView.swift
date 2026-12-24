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
    }

    private func scene() -> DiveScene {
        switch model.phase {
        case .diving(let game): return DiveScene(game, poses: model.poses, name: model.name)
        case .trial(let trial):
            model.noteDrawn()
            return DiveScene(trial, spaces: model.spaces, poses: model.poses)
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
            OceanStage(light: isPlaying ? 0.62 : 0.8)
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
        VStack(spacing: 30) {
            Text("Buborékbúvár").font(Theme.display(108)).foregroundStyle(.white).neon(DiverColor.deep, radius: 14)
                .accessibilityAddTraits(.isHeader)
            VStack(alignment: .leading, spacing: 24) {
                rule("hand.raised.fill", "Betört a víz! Tartsd a kezed a tenyeres lékre, amíg be nem forr.")
                rule("shoe.fill", "A cipős lékre a lábadat tedd.")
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
            .panel(padding: 34, border: DiverColor.light.opacity(0.5))
            .frame(maxWidth: 1180)
            Button("Merülés!") { model.start() }
                .buttonStyle(BigButtonStyle(kind: .primary, size: 46)).keyboardShortcut(.defaultAction)
            HStack(spacing: 24) {
                Button("Játékválasztó", action: leave)
                Button("Kamerapróba") { model.start(isTrial: true) }
            }
            .buttonStyle(.big)
        }
        .padding(40)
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
            CameraPanel(camera: model.camera, colors: Array(DiverColor.players.prefix(progress.count)))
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
        ZStack {
            VStack {
                HStack(alignment: .top) {
                    HStack(spacing: 26) {
                        stat("\(game.wave + 1)/\(Dive.waveCount)", "hullám")
                        stat(game.isWaveRunning ? "\(Int(game.remaining.rounded(.up)))" : "–", "másodperc")
                    }
                    .plate()
                    .frame(maxWidth: .infinity, alignment: .leading)
                    camera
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
            if !game.isWaveRunning { announcement(game) }
        }
    }

    /// Fent középen, ahová sem lék, sem láb nem kerül.
    private var camera: some View {
        CameraPanel(camera: model.camera, colors: Array(DiverColor.players.prefix(model.playerCount))).frame(width: 220)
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

/// A kör vége: csillagok és a közös pont.
struct DiveResult: View {
    let game: Dive
    let again: () -> Void
    let back: () -> Void

    var body: some View {
        VStack(spacing: 28) {
            Text(["Szép merülés!", "Nagyszerű merülés!", "Hibátlan búvármunka!"][game.stars - 1]).font(Theme.display(64)).foregroundStyle(.white)
            HStack(spacing: 34) {
                ForEach(1...3, id: \.self) { i in
                    Image(systemName: i <= game.stars ? "star.fill" : "star").font(.system(size: 120, weight: .bold))
                        .foregroundStyle(i <= game.stars ? Theme.gold : Theme.text.opacity(0.35))
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(game.stars) csillag a háromból")
            Text("\(game.score.formatted(.number.locale(Locale(identifier: "hu_HU")))) pont").font(Theme.display(76)).foregroundStyle(Theme.gold)
            Text("\(game.sealed) lék betömve, \(game.missed) kimaradt").font(Theme.body(32))
            HStack(spacing: 28) {
                Button("Újra!", action: again).buttonStyle(BigButtonStyle(kind: .primary, size: 40)).keyboardShortcut(.defaultAction)
                Button("Vissza", action: back).buttonStyle(BigButtonStyle(size: 32))
            }
        }
        .panel(padding: 50, border: DiverColor.light.opacity(0.6))
        .padding(40)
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
