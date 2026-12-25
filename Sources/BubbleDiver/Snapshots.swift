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
        func show(_ dive: Dive, _ moves: [Move] = [.clap, .wideStance]) -> AnyView {
            let players = dive.map.homes.count
            let poses = (0..<players).map { sample(NeonFigure(moves[$0 % moves.count]), x: x($0, players), 0) }
            return layout(.diving(dive), players: players,
                          scene: DiveScene(dive, poses: poses, outlines: poses.map(outline),
                                           name: { players == 2 ? ["Anna", "Bence"][$0] : nil }))
        }
        // Minden harmadik léket kihagyja, az ütésnyomot nem.
        let usual = { (_: Dive, leak: Dive.Leak) in leak.kind == .impact || (leak.kind == .crack && (leak.group / 10) % 3 != 2) }
        let careful = { (_: Dive, leak: Dive.Leak) in leak.kind == .impact || leak.kind == .crack }
        let idle = { (_: Dive, _: Dive.Leak) in false }
        func game(_ players: Int, until: Double, _ moves: [Move], _ difficulty: DiveDifficulty = .easy) -> AnyView {
            show(dive(players, difficulty, touches: usual, until: { $0.now >= until }), moves)
        }
        /// Az első hullámban előbújó lény.
        func creature(_ creature: Dive.Creature, players: Int = 2) -> AnyView {
            let dive = dive(players, .easy, seed: seed(for: creature) ?? 1, touches: careful, until: { game in
                game.leaks.contains { $0.kind == .surprise(creature) && game.now - $0.openedAt > 1 }
            })
            return show(dive, [.bothHandsUp, .stepLeft])
        }
        func flooding(_ level: Double) -> Dive {
            dive(2, .easy, touches: idle, until: { game in
                game.water > level && game.isWaveRunning && game.floods.contains { (0.5...0.9).contains(game.now - $0.time) }
            })
        }
        let attacked = { (players: Int, after: Double) in
            dive(players, .easy, touches: usual, until: { game in game.attack.map { game.now > $0.startedAt + after } ?? false })
        }
        let lost = { (players: Int) in dive(players, .hard, touches: idle, until: { $0.isLost && !$0.floods.isEmpty }) }
        let over = { (players: Int) in dive(players, .hard, touches: idle, until: { _ in false }) }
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
            ("3c-egyedul-nehez", show(dive(1, .hard, touches: careful, until: { $0.now >= 66 }), [.bothHandsUp])),
            ("4-eredmeny", layout(.result(dive(2, .easy, touches: { _, leak in leak.kind != .crack || (leak.group / 10) % 7 != 6 },
                                               until: { _ in false })))),
            ("7a-kozeledik", show(attacked(2, 3.2), [.stepLeft, .bothHandsUp])),
            ("7b-kozeledik-egyedul", show(attacked(1, 2), [.stepLeft])),
            ("7c-repedes", show(attacked(2, Dive.approach + 1), [.leftHandUp, .stepLeft])),
            ("7d-repedes-egyedul", show(attacked(1, Dive.approach + 0.15), [.stepLeft])),
            ("7e-betores", show(flooding(0.45), [.squat, .stepLeft])),
            ("7f-sok-viz", show(flooding(0.75), [.bothHandsUp, .stepLeft])),
            ("7g-tele", show(dive(2, .hard, touches: idle, until: { $0.water > 0.93 }), [.stepLeft, .clap])),
            ("8a-hal", creature(.fish)),
            ("8b-polip", creature(.octopus)),
            ("8c-kacsa", creature(.duck, players: 1)),
            ("8d-elkapva", show(dive(2, .easy, seed: seed(for: .duck) ?? 1, touches: { _, _ in true }, until: { game in
                game.seals.contains { seal in seal.points == 200 && game.now - seal.time > 0.15 }
            }))),
            ("9a-elontott", show(lost(2), [.stepLeft, .stepLeft])),
            ("9b-vereseg", layout(.result(over(2)))),
            ("9c-vereseg-egyedul", layout(.result(over(1)), players: 1)),
            ("5-kameraproba", layout(.trial(trial.0), scene: trial.1)),
            ("5b-jo", layout(.trialDone(good))),
            ("5c-gyenge", layout(.trialDone(weak))),
            ("6-nincs-kamera", layout(.standing([0]), players: 1, status: .denied)),
        ]
    }

    // Az egységnyi léptékű tér a figura méterét adja vissza, így a minta közvetlenül testhelyzet.
    static func space(_ x: Double) -> BodySpace { BodySpace(torso: 0.72, hipHeight: 1.12, homeX: x) }
    private static func x(_ i: Int, _ players: Int) -> Double { players == 1 ? 0 : i == 0 ? -1.4 : 1.4 }

    private static func sample(_ figure: NeonFigure, x: Double, _ time: Double) -> BodyPose {
        var points = figure.joints.mapValues { SIMD2(Double($0.x) + x, Double($0.y)) }
        points[.nose] = SIMD2(Double(figure.head.x) + x, Double(figure.head.y))
        return BodyPose(time: time, points: points)
    }

    /// Kamera nélkül a testhelyzetből készült emberalak; képmagasság-egységben számol, a minta viszont méterben van.
    static func outline(_ pose: BodyPose) -> Outline {
        let shape = BodyShape.outline(of: BodyPose(time: 0, points: pose.points.mapValues { $0 * 0.4 }), build: PlayerOutlines.fallbackBuild)
        return Outline(loops: shape.loops.map { $0.map { $0 / 0.4 } })
    }

    /// Valódi játék egy bábuval: azt tömi be, amit a `touches` enged, amíg az `until` nem teljesül.
    static func dive(_ players: Int, _ difficulty: DiveDifficulty, seed: UInt64 = 11,
                     touches: (Dive, Dive.Leak) -> Bool, until: (Dive) -> Bool) -> Dive {
        var game = Dive(map: StageMap(spaces: (0..<players).map { space(x($0, players)) }), difficulty: difficulty,
                        hasLegs: Array(repeating: true, count: players), start: 0, seed: seed)
        for step in 1...3600 where !game.isFinished && !until(game) {
            let time = Double(step) / 30
            game.add((0..<players).map { i in
                var pose = sample(.neutral, x: x(i, players), time)
                let home = SIMD2(x(i, players) - game.map.homes[i], 0)
                let mine = game.leaks.filter { $0.player == i && time - $0.openedAt > 1.6 && touches(game, $0) }
                for (leak, joint) in zip(mine.filter { !$0.isFoot }, [BeatCore.Joint.leftWrist, .rightWrist]) { pose.points[joint] = leak.center + home }
                for (leak, joint) in zip(mine.filter(\.isFoot), [BeatCore.Joint.leftAnkle, .rightAnkle]) { pose.points[joint] = leak.center + home }
                return pose
            }, time: time)
        }
        return game
    }

    /// Olyan mag, amelynél az első hullámban ez a lény bújik elő.
    static func seed(for creature: Dive.Creature) -> UInt64? {
        (1...60).first { seed in
            dive(2, .easy, seed: seed, touches: { _, _ in false }, until: { $0.leaks.contains { $0.kind != .crack } })
                .leaks.contains { $0.kind == .surprise(creature) }
        }
    }

    private static func trial() -> (Trial, DiveScene) {
        let spaces = [space(0), space(0)]
        var trial = Trial(spaces: spaces, start: 0, seed: 5)
        for i in 1...160 { trial.add(Array(repeating: sample(.neutral, x: 0, Double(i) / 30), count: 2), time: Double(i) / 30) }
        let poses = [Move.leftHandUp, .wideStance].map { sample(NeonFigure($0), x: 0, 0) }
        return (trial, DiveScene(trial, spaces: spaces, poses: poses, outlines: poses.map(outline)))
    }
}
