import BeatCore
import MotionKit
import SwiftUI
import simd

/// A panel bemenete egy játékosról, sima értékekből.
struct SilhouettePlayer {
    var name: String
    var color: Color
    var pose: BodyPose?
    /// Növekszik minden új minősítésnél.
    var judgementCount = 0
    var missed = false
}

/// A képkockák közti átmenet állapota.
@MainActor
final class SilhouetteModel {
    private struct Shape {
        var source = -1.0
        var target = Outline(loops: [])
        var shown: [SIMD2<Double>] = []
    }
    private struct Player {
        var pose: BodyPose?
        var body: (time: Double, outline: Outline)?
        var appear = 0.0
        var count: Int?
        var flashAt = -10.0
    }

    private var shapes: [String: Shape] = [:]
    private var players: [String: Player] = [:]
    private var last = 0.0
    /// Ennyi pontra mintázzuk a külső körvonalat az átmenethez.
    private static let samples = 160
    /// A testhelyzetből rajzolt alak karcsúsága.
    private static let build = 0.72

    /// - Parameter everyone: a képen látott összes alak, a nézelődők kiszűréséhez.
    func step(players states: [SilhouettePlayer], frame latest: SilhouetteFrame?, everyone: [BodyPose],
              now: Double, reduceMotion: Bool)
        -> (figures: [SilhouetteFigure], tags: [SilhouetteTag], aspect: Double) {
        let dt = min(0.2, max(0, now - last))
        last = now
        let ease = reduceMotion ? 1 : 1 - exp(-dt / 0.05)
        let fade = reduceMotion ? 1 : 1 - exp(-dt / 0.18)

        let frame = latest.flatMap { now - $0.time < 0.5 ? $0 : nil }
        let aspect = frame?.aspect ?? 16.0 / 9.0

        var poses: [BodyPose?] = []
        for state in states {
            var player = players[state.name] ?? Player()
            if let pose = state.pose { player.pose = pose }
            // Rövid kimaradást átvészel, hogy ne villogjon.
            if let pose = player.pose, now - pose.time > 1 { player.pose = nil }
            if let count = player.count, state.judgementCount > count, !state.missed { player.flashAt = now }
            player.count = state.judgementCount
            player.appear += ((player.pose == nil ? 0 : 1) - player.appear) * fade
            players[state.name] = player
            poses.append(player.pose)
        }

        let outlines = frame?.outlines ?? []
        let matches = SilhouetteMatcher.match(outlines, players: poses)
        let owned = poses.compactMap { $0?.center }
        let strangers = everyone.filter { pose in
            // Törzs nélküli töredék ne takarjon ki semmit.
            guard let center = pose.center, pose[.neck] != nil, pose[.root] != nil else { return false }
            return owned.allSatisfy { simd_distance($0, center) > 0.2 }
        }

        var figures: [SilhouetteFigure] = [], live: [String: Shape] = [:]
        var drawn = Set<Int>()
        var centers: [Double] = []
        for (i, state) in states.enumerated() {
            guard let pose = poses[i], !drawn.contains(i) else { continue }
            let group = matches[i].map { match in states.indices.filter { matches[$0] == match } } ?? [i]
            drawn.formUnion(group)
            let key = group.map { states[$0].name }.joined(separator: "+")

            let source: Double, target: Outline
            if let match = matches[i], let frame {
                source = frame.time
                target = outlines[match]
            } else {
                // Maszk még nincs: a testhelyzetből rajzolunk alakot.
                if players[state.name]?.body?.time != pose.time {
                    players[state.name]?.body = (pose.time, BodyShape.outline(of: pose, build: Self.build))
                }
                source = pose.time
                target = players[state.name]?.body?.outline ?? Outline(loops: [])
            }
            var shape = shapes[key] ?? Shape()
            if shape.source != source, let outer = target.loops.first {
                var next = Contour.resample(outer, count: Self.samples)
                if shape.shown.count == next.count { next = Contour.align(next, to: shape.shown) }
                shape.source = source
                shape.target = Outline(loops: [next] + target.loops.dropFirst())
            }
            guard let goal = shape.target.loops.first else { continue }
            if shape.shown.count == goal.count, simd_distance(mean(shape.shown), mean(goal)) < 0.25 {
                for k in goal.indices { shape.shown[k] += (goal[k] - shape.shown[k]) * ease }
            } else {
                shape.shown = goal
            }
            live[key] = shape

            let outline = Outline(loops: [shape.shown] + shape.target.loops.dropFirst())
            let owners = group.compactMap { poses[$0] }
            let shares = owners.count > 1 || !strangers.isEmpty
                ? outline.loops.map { SilhouetteMatcher.shares(of: $0, between: owners, strangers: strangers) } : []
            let flash = group.map { flash(of: states[$0].name, now: now, reduceMotion: reduceMotion) }.max() ?? 0
            figures.append(SilhouetteFigure(
                outline: outline, colors: group.map { states[$0].color }, shares: shares,
                opacity: group.compactMap { players[states[$0].name]?.appear }.max() ?? 1, flash: flash))
            centers.append(mean(shape.shown).x)
        }
        shapes = live

        var tags: [SilhouetteTag] = []
        for (i, state) in states.enumerated() {
            var x = aspect / 2 + (states.count > 1 ? (i == 0 ? -0.38 : 0.38) : 0)
            // A helykitöltő ne takarja a már látható játékost.
            if poses[i] == nil, let other = centers.first(where: { abs($0 - x) < 0.4 }) {
                x = aspect / 2 + (other < aspect / 2 ? 0.45 : -0.45)
            }
            let appear = players[state.name]?.appear ?? 0
            if poses[i] == nil {
                let outline = BodyShape.outline(of: BodyShape.standing(x: x, floor: 0.03, height: 0.86), build: Self.build)
                figures.insert(SilhouetteFigure(isGhost: true, outline: outline, colors: [state.color],
                                                opacity: 1 - appear), at: 0)
            }
            tags.append(SilhouetteTag(name: state.name, color: state.color,
                                      isVisible: poses[i] != nil, ghostX: x))
        }
        return (figures, tags, aspect)
    }

    private func flash(of id: String, now: Double, reduceMotion: Bool) -> Double {
        let age = now - (players[id]?.flashAt ?? -10)
        // Csökkentett mozgásnál nincs lecsengő lüktetés, csak rövid kiemelés.
        if reduceMotion { return age < 0.35 ? 0.6 : 0 }
        return age < 1.2 ? exp(-age / 0.3) : 0
    }

    private func mean(_ loop: [SIMD2<Double>]) -> SIMD2<Double> {
        loop.reduce(.zero, +) / Double(max(1, loop.count))
    }
}
