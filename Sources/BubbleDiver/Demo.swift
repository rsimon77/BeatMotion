import BeatCore
import BubbleCore
import MotionKit
import SwiftUI
import simd

/// 30 másodperces bemutató: a valódi szabályok és képernyők, kamera helyett két bábuval.
@MainActor
package final class DiveDemo {
    package static let duration = 30.0
    /// A vágások: kezdőlap, első hullám, második hullám, eredmény.
    private static let first = 2.5, second = 14.5, result = 25.5

    private struct Frame { var game: Dive; var poses: [BodyPose] }

    private let frames: [Frame]
    /// Az itt kezdődő képkockák látszanak az első, illetve a második hullámból.
    private let starts: (Int, Int)
    private let model: DiverModel

    package init?() {
        // Olyan merülés kell, amelyben a kiválasztott részletekbe minden belefér.
        let found = (1...200).lazy.compactMap { seed -> ([Frame], (Int, Int))? in
            let frames = Self.play(seed: UInt64(seed))
            guard let swim = frames.firstIndex(where: { $0.game.attack != nil }) else { return nil }
            let starts = (Int(1.6 * FrameRecorder.rate), swim - Int(0.7 * FrameRecorder.rate))
            let wave = frames[starts.0..<starts.0 + Int((Self.second - Self.first) * FrameRecorder.rate)]
            let hit = frames[starts.1..<min(frames.count, starts.1 + Int((Self.result - Self.second - 1) * FrameRecorder.rate))]
            guard wave.last!.game.surprises == 1, wave.contains(where: { !$0.game.floods.isEmpty }),
                  hit.contains(where: { $0.game.seals.contains { $0.leak.kind == .impact } }),
                  frames.last!.game.isFinished, !frames.last!.game.isLost else { return nil }
            return (frames, starts)
        }.first
        guard let found else { return nil }
        (frames, starts) = found
        model = DiverModel(camera: CameraController(), names: ["Anna", "Bence"], defaults: nil)
        model.playerCount = 2
    }

    package func view(at time: Double) -> AnyView {
        let cut = [Self.first, Self.second, Self.result].map { abs(time - $0) }.min()!
        let phase: DiverModel.Phase
        var scene = DiveScene(), camera: [Outline] = []
        if time < Self.first {
            phase = .start
        } else if time >= Self.result {
            phase = .result(frames.last!.game)
        } else {
            let frame = frames[index(at: time)]
            phase = .diving(frame.game)
            scene = DiveScene(frame.game, poses: frame.poses, outlines: frame.poses.map(BubbleSnapshots.outline), name: { ["Anna", "Bence"][$0] })
            camera = frame.poses.map { pose in
                BodyShape.outline(of: BodyPose(time: 0, points: pose.points.mapValues { $0 * 0.3 + SIMD2(0.89, 0.06) }),
                                  build: PlayerOutlines.fallbackBuild)
            }
        }
        return AnyView(DiverLayout(model: model, phase: phase, scene: { scene })
            .overlay { Theme.night.opacity(max(0, 1 - cut / 0.25)).ignoresSafeArea() }
            .environment(\.demoFrame, DemoFrame(time: time, outlines: camera)))
    }

    private func index(at time: Double) -> Int {
        let isSecond = time >= Self.second
        let since = time - (isSecond ? Self.second : Self.first)
        return min(frames.count - 1, (isSecond ? starts.1 : starts.0) + Int((since * FrameRecorder.rate).rounded()))
    }

    package func sound() -> StereoSound {
        var mix = SoundMix(seconds: Self.duration, rate: DiveMusic.sampleRate)
        let music: [(DiveMusic.Track, Double, Double)] = [
            (.calm, 0, Self.first + 0.3), (.wave1, Self.first - 0.3, Self.second + 0.3),
            (.wave2, Self.second - 0.3, Self.result + 0.3), (.calm, Self.result - 0.3, Self.duration),
        ]
        for (track, from, to) in music { mix.add(DiveMusic.render(track), at: from, gain: 0.35, until: to, fade: 0.6) }
        var rendered: [DiveCue: StereoSound] = [:]
        func play(_ cue: DiveCue, at time: Double) {
            let sound = rendered[cue] ?? DiveCue.render(cue)
            rendered[cue] = sound
            mix.add(sound, at: time, gain: 0.7)
        }
        for i in Int(Self.first * FrameRecorder.rate) + 1..<Int(Self.result * FrameRecorder.rate) {
            let time = Double(i) / FrameRecorder.rate, now = index(at: time), before = index(at: time - 1 / FrameRecorder.rate)
            guard now == before + 1 else { continue }
            for cue in DiveCue.cues(from: frames[before].game, to: frames[now].game) { play(cue, at: time) }
        }
        play(.win, at: Self.result)
        return mix.normalized
    }

    // MARK: Bábuk

    private static func play(seed: UInt64) -> [Frame] {
        let homes = [-1.4, 1.4]
        var game = Dive(map: StageMap(spaces: homes.map(BubbleSnapshots.space)), difficulty: .easy, hasLegs: [true, true], start: 0, seed: seed)
        var puppets = [Puppet(phase: 0), Puppet(phase: 1.9)]
        var frames: [Frame] = []
        while !game.isFinished, frames.count < 4000 {
            let time = Double(frames.count + 1) / FrameRecorder.rate
            let poses = homes.indices.map { i -> BodyPose in
                let mine = game.leaks.filter { leak in
                    guard leak.kind == .impact || leak.player == i else { return false }
                    // Az első hullám egyik lékje kimarad, hogy látszódjon a betörő víz.
                    if i == 1, leak.openedAt < 3.8, leak.kind == .crack, leak.id % 10 == 1 { return false }
                    return time - leak.openedAt > (leak.isSurprise ? 1.1 : 0.35 + 0.15 * Double(leak.id % 3))
                }
                puppets[i].step(hands: mine.filter { !$0.isFoot }.map { $0.center - [homes[i], 0] },
                                feet: mine.filter(\.isFoot).map { $0.center - [homes[i], 0] }, time: time)
                return puppets[i].pose(x: homes[i], time: time)
            }
            game.add(poses, time: time)
            frames.append(Frame(game: game, poses: poses))
        }
        return frames
    }

    /// Simán mozgó alak: a keze és a lába a lékek felé nyúl, a teste utánuk hajol vagy guggol.
    private struct Puppet {
        var phase: Double
        private var hands: [SIMD2<Double>] = [[-0.56, 1.04], [0.56, 1.04]]
        private var feet: [SIMD2<Double>] = [[-0.27, 0.09], [0.27, 0.09]]
        private var body = SIMD2(0.0, 0.0)

        init(phase: Double) { self.phase = phase }

        /// Oldalanként a cél; `nil`: a végtag pihen.
        private static func sides(_ targets: [SIMD2<Double>]) -> [SIMD2<Double>?] {
            let two = targets.prefix(2).sorted { $0.x < $1.x }
            if two.count == 2 { return two }
            guard let one = two.first else { return [nil, nil] }
            return one.x < 0 ? [one, nil] : [nil, one]
        }

        mutating func step(hands targets: [SIMD2<Double>], feet footTargets: [SIMD2<Double>], time: Double) {
            let reach = Self.sides(targets), stand = Self.sides(footTargets)
            var lean = SIMD2(0.05 * sin(time * 1.3 + phase), 0.015 * sin(time * 2.6 + phase) - (footTargets.count > 1 ? 0.15 : 0))
            for _ in 0..<4 {
                for (side, target) in zip([-1.0, 1], reach) {
                    guard let target else { continue }
                    let away = target - (SIMD2(side * 0.33, 1.78) + lean), far = simd_length(away) - 0.74
                    if far > 0 { lean += away / simd_length(away) * far }
                    lean = simd_clamp(lean, [-0.4, -0.62], [0.4, 0.05])
                }
            }
            let quick = 1 - exp(-8 / FrameRecorder.rate)
            body += (lean - body) * (1 - exp(-6 / FrameRecorder.rate))
            for (i, side) in [-1.0, 1].enumerated() {
                let rest = SIMD2(side * (0.54 + 0.04 * sin(time * 1.7 + phase + side)), 1.06 + 0.05 * sin(time * 2.1 + phase + side)) + body
                hands[i] += ((reach[i] ?? rest) - hands[i]) * quick
                feet[i] += ((stand[i] ?? SIMD2(side * 0.27, 0.09)) - feet[i]) * quick
            }
        }

        private static func bend(_ a: SIMD2<Double>, _ b: SIMD2<Double>, _ upper: Double, _ lower: Double, towards out: SIMD2<Double>) -> SIMD2<Double> {
            let v = b - a, d = max(0.001, simd_length(v)), u = v / d
            let along = min(upper, max(-upper, (d * d + upper * upper - lower * lower) / (2 * d)))
            let height = max(0, upper * upper - along * along).squareRoot()
            let across = SIMD2(-u.y, u.x)
            return a + u * (d > upper + lower ? d / 2 : along) + across * (simd_dot(across, out) >= 0 ? height : -height)
        }

        func pose(x: Double, time: Double) -> BodyPose {
            let low = SIMD2(body.x * 0.55, body.y * 0.9)
            var p: [BeatCore.Joint: SIMD2<Double>] = [.nose: body + [0, 2.17], .neck: body + [0, 1.84], .root: low + [0, 1.12]]
            let joints: [(Double, BeatCore.Joint, BeatCore.Joint, BeatCore.Joint, BeatCore.Joint, BeatCore.Joint, BeatCore.Joint)] = [
                (-1, .leftShoulder, .leftElbow, .leftWrist, .leftHip, .leftKnee, .leftAnkle),
                (1, .rightShoulder, .rightElbow, .rightWrist, .rightHip, .rightKnee, .rightAnkle),
            ]
            for (i, (side, shoulder, elbow, wrist, hip, knee, ankle)) in joints.enumerated() {
                let s = body + [side * 0.33, 1.78], h = low + [side * 0.2, 1.1]
                let arm = hands[i] - s, long = simd_length(arm)
                let hand = long > 0.84 ? s + arm / long * 0.84 : hands[i]
                p[shoulder] = s; p[wrist] = hand; p[hip] = h; p[ankle] = feet[i]
                p[elbow] = Self.bend(s, hand, 0.40, 0.39, towards: [side, -0.6])
                p[knee] = Self.bend(h, feet[i], 0.51, 0.52, towards: [side, 0.2])
            }
            return BodyPose(time: time, points: p.mapValues { $0 + [x, 0] })
        }
    }
}
