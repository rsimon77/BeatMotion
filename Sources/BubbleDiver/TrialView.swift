import BeatCore
import BubbleCore
import MotionKit
import SwiftUI

struct TrialView: View {
    let model: TrialModel

    var body: some View {
        TrialLayout(phase: model.phase, players: model.playerCount, needsStepBack: model.needsStepBack, swaps: model.swaps,
                    camera: model.camera, cameraStatus: model.camera.status, scene: scene,
                    start: model.start, back: model.backToStart, swap: model.noteSwap)
            .preferredColorScheme(.dark)
            .keepsDisplayAwake()
    }

    private func scene() -> DiveScene {
        guard case .running(let trial) = model.phase else { return DiveScene(divers: [], time: 0) }
        model.noteDrawn()
        return DiveScene(divers: (0..<model.playerCount).map { i in
            .init(color: DiverColor.players[i], pose: model.poses[i], space: model.spaces[i],
                  circle: trial.circles[i], outcome: trial.outcomes[i])
        }, time: trial.now)
    }
}

struct TrialLayout: View {
    let phase: TrialModel.Phase
    var players = 1
    var needsStepBack = false
    var swaps = 0
    let camera: CameraController
    var cameraStatus = CameraController.Status.running
    let scene: @MainActor () -> DiveScene
    var start: (Int) -> Void = { _ in }
    var back: () -> Void = {}
    var swap: () -> Void = {}

    var body: some View {
        ZStack {
            DiveStage(scene: scene)
            if isCameraNeeded, cameraStatus == .denied || cameraStatus == .missing {
                noCamera
            } else {
                switch phase {
                case .start: startScreen
                case .standing(let progress): standing(progress)
                case .running(let trial): running(trial)
                case .done(let report): ReportCard(report: report, players: players, again: { start(players) }, back: back)
                }
            }
        }
        .foregroundStyle(Theme.text)
        .tint(Theme.gold)
    }

    private var isCameraNeeded: Bool {
        switch phase {
        case .standing, .running: true
        case .start, .done: false
        }
    }

    private var noCamera: some View {
        MessageCard(title: cameraStatus == .denied ? "A kamera le van tiltva" : "Nem találok kamerát",
                    message: cameraStatus == .denied
                        ? "Engedélyezd a Buborékbúvárnak: Rendszerbeállítások → Adatvédelem és biztonság → Kamera."
                        : "Csatlakoztass egy kamerát, és próbáld újra.") {
            Button("Vissza", action: back).buttonStyle(.big)
        }
    }

    private var startScreen: some View {
        VStack(spacing: 34) {
            Text("Buborékbúvár").font(Theme.display(104)).neon(DiverColor.light, radius: 22)
            Text("Próbamerülés: jól lát-e titeket a kamera?").font(Theme.body(36))
            VStack(alignment: .leading, spacing: 18) {
                rule("figure.stand", "Álljatok úgy, hogy a lábatok is látszódjon a képen.")
                rule("hand.raised.fill", "A tenyeres kört kézzel, a cipős kört lábbal érintsétek meg.")
                rule("circle.dotted", "Mindenki a saját színét kapja: balra a lila, jobbra a türkiz.")
            }
            .panel(padding: 34, border: DiverColor.light.opacity(0.5))
            HStack(spacing: 28) {
                Button("Egy játékos") { start(1) }
                Button("Két játékos") { start(2) }
            }
            .buttonStyle(BigButtonStyle(kind: .primary, size: 34))
        }
        .padding(40)
    }

    private func rule(_ icon: String, _ text: String) -> some View {
        HStack(spacing: 20) {
            Image(systemName: icon).font(.system(size: 34, weight: .bold)).foregroundStyle(Theme.gold).frame(width: 52)
            Text(text).font(Theme.body(28))
        }
    }

    private func standing(_ progress: [Double]) -> some View {
        VStack(spacing: 28) {
            Text(needsStepBack ? "Lépjetek hátrébb!" : "Álljatok be, és maradjatok nyugton!")
                .font(Theme.display(54)).neon(DiverColor.light)
            Text(needsStepBack ? "A lábatok nem látszik a képen." : "Kezek a test mellett.").font(Theme.body(30))
            CameraPanel(camera: camera, colors: Array(DiverColor.players.prefix(players)))
                .frame(maxWidth: 1000, maxHeight: 620)
            HStack(spacing: 40) {
                ForEach(progress.indices, id: \.self) { i in
                    Meter(value: progress[i], color: DiverColor.players[i], label: "\(i + 1). játékos beállása").frame(width: 380)
                }
            }
            Button("Vissza", action: back).buttonStyle(.big)
        }
        .padding(30)
    }

    private func running(_ trial: Trial) -> some View {
        VStack {
            HStack(alignment: .top) {
                stat("\(Int(trial.remaining.rounded(.up)))", "másodperc")
                Spacer()
                CameraPanel(camera: camera, colors: Array(DiverColor.players.prefix(players))).frame(width: 250)
                Spacer()
                stat("\(trial.hits)", "találat")
            }
            Spacer()
            HStack {
                Button("Vissza", action: back).buttonStyle(BigButtonStyle(size: 18))
                Spacer()
                if players > 1 {
                    Button("Felcserélődött a két szín (szóköz): \(swaps)", action: swap)
                        .keyboardShortcut(.space, modifiers: [])
                        .buttonStyle(BigButtonStyle(size: 18))
                }
            }
        }
        .padding(30)
    }

    private func stat(_ value: String, _ label: String) -> some View {
        VStack(spacing: 0) {
            Text(value).font(Theme.display(76)).monospacedDigit().neon(DiverColor.light)
            Text(label).font(Theme.body(24))
        }
        .frame(width: 260)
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
                .font(Theme.display(60)).neon(report.isGood ? Theme.turquoise : Theme.sun)
            Grid(alignment: .leading, horizontalSpacing: 40, verticalSpacing: 20) {
                row(report.isLatencyGood, "Késés", report.latency.map { "\(Int(($0 * 1000).rounded())) ms" } ?? "nem mérhető", "legfeljebb 120 ms")
                row(report.areHandsGood, "Kézzel eltalált körök", score(report.hands), "legalább 90%")
                row(report.areFeetGood, "Lábbal eltalált körök", score(report.feet), "legalább 75%")
                row(report.areAnklesGood, "Látszottak a bokák", report.anklesVisible.map(percent) ?? "nem mérhető", "legalább 80%")
                if players > 1 { row(report.areSwapsGood, "Felcserélődések", "\(report.swaps)", "percenként legfeljebb 1") }
            }
            .panel(padding: 38, border: DiverColor.light.opacity(0.5))
            HStack(spacing: 28) {
                Button("Újra", action: again).buttonStyle(BigButtonStyle(kind: .primary, size: 32))
                Button("Vissza", action: back).buttonStyle(BigButtonStyle(size: 32))
            }
        }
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
