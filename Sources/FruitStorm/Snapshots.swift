import AppKit
import BeatCore
import FruitCore
import MotionKit
import SwiftUI

/// Mintaképek a Gyümölcsviharról, kamera és ablak nélkül.
@MainActor
package enum FruitSnapshots {
    package static func write(to directory: URL) throws {
        NSApplication.shared.setActivationPolicy(.prohibited)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        for (suffix, size) in [("1920", CGSize(width: 1920, height: 1080)), ("1280", CGSize(width: 1280, height: 720))] {
            for (name, scene, reduceMotion) in screens() {
                let view = AnyView(FruitStage(scene: scene, players: 2, isSnapshot: true, reduceMotion: reduceMotion))
                try SnapshotImage.write(view, size: size, to: directory.appending(path: "gyumolcs-\(name)-\(suffix).png"))
            }
        }
    }

    /// A képek pillanata.
    private static let now = 20.0

    /// Repülő gyümölcs, amely éppen a pályája `s` pontján jár.
    private static func fruit(_ id: Int, _ kind: FruitKind, player: Int, at target: SIMD2<Double>, s: Double = 0.5,
                              enter: Double? = nil, radius: Double = 0.19, zone: MoveKind.Zone = .low,
                              hit: (age: Double, direction: SIMD2<Double>)? = nil) -> Fruit {
        let flight = 2.6, age = hit?.age ?? 0
        let move = MoveKind(limb: kind.isKick ? .leftFoot : .leftHand, zone: zone, side: .own)
        return Fruit(id: id, kind: kind, player: player, move: move, start: now - age - s * flight, flight: flight, radius: radius,
                     target: target, enterX: enter ?? target.x + (player == 0 ? -0.25 : 0.25),
                     state: hit.map { .hit(time: now - $0.age, direction: $0.direction, player: player) } ?? .flying)
    }

    private static func melon(_ id: Int, _ kind: FruitKind, player: Int, x: Double, zone: MoveKind.Zone = .low,
                              hit: (age: Double, direction: SIMD2<Double>)? = nil) -> Fruit {
        let side = player == 0 ? -1.0 : 1.0
        return fruit(id, kind, player: player, at: [x, zone == .mid ? 0.6 : 0.2], s: 0.7, enter: side * 3.4, zone: zone, hit: hit)
    }

    /// Minta testhelyzet: az egységnyi léptékű tér miatt a figura méretében.
    static func outline(_ move: Move, x: Double) -> Outline {
        let figure = NeonFigure(move)
        var points = figure.joints.mapValues { SIMD2(Double($0.x), Double($0.y)) * 0.4 }
        points[.nose] = SIMD2(Double(figure.head.x), Double(figure.head.y)) * 0.4
        let shape = BodyShape.outline(of: BodyPose(time: 0, points: points), build: PlayerOutlines.fallbackBuild)
        return Outline(loops: shape.loops.map { $0.map { $0 / 0.4 + [x, 0] } })
    }

    private static func scene(_ wave: Int, _ moves: (Move, Move), _ fruits: [Fruit], trails: [[SIMD2<Double>]] = [],
                              giantHits: [Int] = []) -> FruitScene {
        FruitScene(fruits: fruits, outlines: [outline(moves.0, x: -1.4), outline(moves.1, x: 1.4)], trails: trails,
                   time: now, wave: wave, giantHits: giantHits)
    }

    private static func screens() -> [(String, FruitScene, Bool)] {
        let swipe: [SIMD2<Double>] = (0...7).map { i in
            let t = Double(i) / 7
            return [-0.75 - 0.2 * sin(t * 2), 1.05 + 0.75 * t]
        }
        let first = scene(1, (.leftHandUp, .wideStance), [
            fruit(1, .apple, player: 0, at: [-1.95, 1.75]),
            fruit(2, .orange, player: 0, at: [-0.85, 2.3], s: 0.42),
            fruit(3, .mango, player: 1, at: [0.8, 1.55]),
            fruit(4, .pineapple, player: 1, at: [1.95, 2.0]),
            fruit(5, .kiwi, player: 1, at: [0.3, 2.35], s: 0.55),
            melon(6, .melon, player: 0, x: -2.15),
            melon(7, .coconut, player: 1, x: 2.1, zone: .mid),
        ], trails: [swipe])
        let second = scene(2, (.clap, .bothHandsUp), [
            fruit(11, .apple, player: 0, at: [-0.8, 1.7], hit: (0.16, [1, 0.6])),
            fruit(12, .orange, player: 1, at: [0.85, 2.2], hit: (0.45, [-0.3, 1])),
            fruit(13, .kiwi, player: 0, at: [-2.0, 2.1], hit: (0.7, [1, 0])),
            fruit(14, .mango, player: 1, at: [2.05, 1.45]),
            melon(15, .melon, player: 0, x: -2.0, hit: (0.18, [-1, 0.5])),
            melon(16, .coconut, player: 1, x: 2.1),
            fruit(17, .cactus, player: 0, at: [0.0, 1.25]),
        ])
        let third = scene(3, (.bothHandsUp, .squat), [
            fruit(21, .pineapple, player: 0, at: [-2.0, 1.6], hit: (0.3, [0.5, 1])),
            fruit(22, .mango, player: 1, at: [2.0, 1.9], hit: (0.1, [1, -0.4])),
            fruit(23, .apple, player: 0, at: [-0.7, 1.95]),
            fruit(24, .orange, player: 1, at: [0.75, 1.3]),
            melon(25, .coconut, player: 0, x: -2.1, zone: .mid),
            melon(26, .melon, player: 1, x: 2.05, hit: (0.4, [1, 0.8])),
        ])
        let prickly = scene(2, (.leftHandUp, .stepLeft), [
            fruit(31, .cactus, player: 0, at: [-0.7, 1.9]),
            fruit(32, .cactus, player: 1, at: [1.2, 1.7], hit: (0.15, [1, 0.3])),
            fruit(33, .apple, player: 1, at: [0.4, 2.2]),
            melon(34, .melon, player: 0, x: -2.1),
        ])
        let giant = scene(3, (.leftHandUp, .bothHandsUp), [
            fruit(41, .giant, player: 0, at: [0, 1.7], radius: 0.7),
            melon(42, .melon, player: 0, x: -2.15),
            melon(43, .coconut, player: 1, x: 2.15),
        ], giantHits: [1, 0])
        return [("hullam-1", first, false), ("hullam-2", second, false), ("hullam-3", third, false),
                ("kaktusz", prickly, false), ("oriasdinnye", giant, false), ("nyugodt", second, true)]
    }
}
