import AppKit
import BeatCore
import BubbleCore
import MotionKit
import SwiftUI

/// `--ui-snapshots <mappa>`: minden képernyő mintaadatokkal PNG-be, kamera nélkül.
@MainActor
enum Snapshots {
    static func run(into directory: URL) {
        NSApplication.shared.setActivationPolicy(.prohibited)
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            for (suffix, size) in [("1920", CGSize(width: 1920, height: 1080)), ("1280", CGSize(width: 1280, height: 720))] {
                for (name, view) in screens() {
                    try SnapshotImage.write(view, size: size, to: directory.appending(path: "\(name)-\(suffix).png"))
                }
            }
        } catch {
            FileHandle.standardError.write(Data("Nem sikerült a képek mentése: \(error)\n".utf8))
            exit(1)
        }
    }

    private static func screens() -> [(String, AnyView)] {
        let camera = CameraController()
        func layout(_ phase: TrialModel.Phase, players: Int = 2, stepBack: Bool = false,
                    status: CameraController.Status = .running, scene: DiveScene = .init(divers: [], time: 0)) -> AnyView {
            AnyView(TrialLayout(phase: phase, players: players, needsStepBack: stepBack, camera: camera, cameraStatus: status,
                                scene: { scene }))
        }
        let two = running(players: 2, [.leftHandUp, .wideStance]), one = running(players: 1, [.bothHandsUp])
        let good = TrialReport(latency: 0.084, hands: .init(hits: 31, total: 33), feet: .init(hits: 13, total: 16),
                               anklesVisible: 0.94, swaps: 0, minutes: 1)
        let weak = TrialReport(latency: 0.146, hands: .init(hits: 30, total: 43, late: 7), feet: .init(hits: 6, total: 16),
                               anklesVisible: 0.41, swaps: 3, minutes: 1)
        return [
            ("1-kezdo", layout(.start)),
            ("2-beallas", layout(.standing([1, 0.45]))),
            ("2b-hatrebb", layout(.standing([1, 1]), stepBack: true)),
            ("3-ketten", layout(.running(two.trial), scene: two.scene)),
            ("3b-egyedul", layout(.running(one.trial), players: 1, scene: one.scene)),
            ("4-jo", layout(.done(good))),
            ("4b-gyenge", layout(.done(weak))),
            ("5-nincs-kamera", layout(.standing([0]), players: 1, status: .denied)),
        ]
    }

    /// Mintafigurák valódi próbával: a kamera képe helyett a megadott mozdulatok pózai.
    private static func running(players: Int, _ moves: [Move]) -> (trial: Trial, scene: DiveScene) {
        // Az egységnyi léptékű tér a figura méterét adja vissza, így a minta közvetlenül testhelyzet.
        let space = BodySpace(torso: 0.72, hipHeight: 1.12, homeX: 0)
        func pose(_ figure: NeonFigure, _ time: Double) -> BodyPose {
            var points = figure.joints.mapValues { SIMD2(Double($0.x), Double($0.y)) }
            points[.nose] = SIMD2(Double(figure.head.x), Double(figure.head.y))
            return BodyPose(time: time, points: points)
        }
        var trial = Trial(spaces: Array(repeating: space, count: players), start: 0, seed: 5)
        // A harmadik kör nyitva, az előző épp lezárult: mindkettő látszik.
        for i in 1...160 { trial.add(Array(repeating: pose(.neutral, Double(i) / 30), count: players), time: Double(i) / 30) }
        return (trial, DiveScene(divers: (0..<players).map { i in
            var outcome = trial.outcomes[i]
            outcome?.isHit = true
            outcome?.time = trial.now - 0.25
            return .init(color: DiverColor.players[i], pose: pose(NeonFigure(moves[i]), 0), space: space,
                         circle: trial.circles[i], outcome: outcome)
        }, time: trial.now))
    }
}
