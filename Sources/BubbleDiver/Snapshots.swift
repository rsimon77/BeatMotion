import AppKit
import BeatCore
import BubbleCore
import MotionKit
import SwiftUI

/// `--bubble-snapshots <mappa>`: minden képernyő mintaadatokkal PNG-be, kamera nélkül.
@MainActor
package enum BubbleSnapshots {
    package static func run(into directory: URL) {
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
        func layout(_ phase: DiverModel.Phase, players: Int = 2, stepBack: Bool = false, status: CameraController.Status = .running,
                    scene: DiveScene = .init()) -> AnyView {
            let model = DiverModel(camera: CameraController(), names: ["Anna", "Bence"], defaults: nil)
            model.playerCount = players
            return AnyView(DiverLayout(model: model, phase: phase, cameraStatus: status, needsStepBack: stepBack, scene: { scene }))
        }
        func game(_ players: Int, until: Double, _ moves: [Move], _ difficulty: DiveDifficulty = .easy) -> AnyView {
            let dive = dive(players, until: until, difficulty)
            return layout(.diving(dive), players: players,
                          scene: DiveScene(dive, poses: (0..<players).map { sample(NeonFigure(moves[$0]), x: x($0, players), 0) },
                                           name: { players == 2 ? ["Anna", "Bence"][$0] : nil }))
        }
        let trial = trial()
        let good = TrialReport(latency: 0.084, hands: .init(hits: 31, total: 33), feet: .init(hits: 13, total: 16),
                               anklesVisible: 0.94, swaps: 0, minutes: 1)
        let weak = TrialReport(latency: 0.146, hands: .init(hits: 30, total: 43, late: 7), feet: .init(hits: 6, total: 16),
                               anklesVisible: 0.41, swaps: 3, minutes: 1)
        return [
            ("1-kezdo", layout(.start)),
            ("2-beallas", layout(.standing([1, 0.45]))),
            ("2b-hatrebb", layout(.standing([1, 1]), stepBack: true)),
            ("3-hullam-jon", game(2, until: 1.2, [.clap, .clap])),
            ("3a-ketten", game(2, until: 7, [.leftHandUp, .wideStance])),
            ("3b-masodik-hullam", game(2, until: 38, [.squat, .bothHandsUp], .normal)),
            ("3c-egyedul-nehez", game(1, until: 66, [.star], .hard)),
            ("4-eredmeny", layout(.result(dive(2, until: 500, .easy)))),
            ("5-kameraproba", layout(.trial(trial.0), scene: trial.1)),
            ("5b-jo", layout(.trialDone(good))),
            ("5c-gyenge", layout(.trialDone(weak))),
            ("6-nincs-kamera", layout(.standing([0]), players: 1, status: .denied)),
        ]
    }

    // Az egységnyi léptékű tér a figura méterét adja vissza, így a minta közvetlenül testhelyzet.
    private static func space(_ x: Double) -> BodySpace { BodySpace(torso: 0.72, hipHeight: 1.12, homeX: x) }
    private static func x(_ i: Int, _ players: Int) -> Double { players == 1 ? 0 : i == 0 ? -1.4 : 1.4 }

    private static func sample(_ figure: NeonFigure, x: Double, _ time: Double) -> BodyPose {
        var points = figure.joints.mapValues { SIMD2(Double($0.x) + x, Double($0.y)) }
        points[.nose] = SIMD2(Double(figure.head.x) + x, Double(figure.head.y))
        return BodyPose(time: time, points: points)
    }

    /// Valódi játék egy ügyes bábuval: minden harmadik léket kihagyja.
    private static func dive(_ players: Int, until: Double, _ difficulty: DiveDifficulty) -> Dive {
        var game = Dive(map: StageMap(spaces: (0..<players).map { space(x($0, players)) }), difficulty: difficulty,
                        hasLegs: Array(repeating: true, count: players), start: 0, seed: 11)
        for step in 1...Int(until * 30) where !game.isFinished {
            let time = Double(step) / 30
            game.add((0..<players).map { i in
                var pose = sample(.neutral, x: x(i, players), time)
                let home = SIMD2(x(i, players) - game.map.homes[i], 0)
                let mine = game.leaks.filter { $0.player == i && time - $0.openedAt > 1.6 && ($0.group / 10) % 3 != 2 }
                for (leak, joint) in zip(mine.filter { !$0.isFoot }, [BeatCore.Joint.leftWrist, .rightWrist]) { pose.points[joint] = leak.center + home }
                for (leak, joint) in zip(mine.filter(\.isFoot), [BeatCore.Joint.leftAnkle, .rightAnkle]) { pose.points[joint] = leak.center + home }
                return pose
            }, time: time)
        }
        return game
    }

    private static func trial() -> (Trial, DiveScene) {
        let spaces = [space(0), space(0)]
        var trial = Trial(spaces: spaces, start: 0, seed: 5)
        for i in 1...160 { trial.add(Array(repeating: sample(.neutral, x: 0, Double(i) / 30), count: 2), time: Double(i) / 30) }
        return (trial, DiveScene(trial, spaces: spaces, poses: [Move.leftHandUp, .wideStance].map { sample(NeonFigure($0), x: 0, 0) }))
    }
}
