import BeatCore
import FruitCore
import MotionKit
import SwiftUI
import simd

/// 30 másodperces bemutató: a valódi szabályok és képernyők, kamera helyett két bábuval.
@MainActor
package final class FruitDemo {
    package static let duration = 30.0
    /// A vágások a videóban: kezdőlap, 1. hullám, 2. hullám, óriásdinnye, eredmény.
    private static let cuts = [2.5, 11, 18.5, 25.5]
    /// Az egyes játékrészletek kezdete a játék órájával.
    private static let windows = [2.0, 30.0, 71.5]

    struct Frame {
        var game: FruitGame
        var poses: [BodyPose?]
        var show: FruitShow
        var cues: [FruitCue]

        func scene(_ place: FruitPlace) -> FruitScene {
            let outlines = poses.map { $0.map { FruitDemo.outline($0) } }
            return show.scene(game, poses: poses, outlines: outlines, time: game.time, place: place)
        }
    }

    private let frames: [Frame]
    private let model: FruitModel

    package init?() {
        frames = Self.play()
        guard frames.last?.game.isFinished == true else { return nil }
        // Kitalált beállítások és ideiglenes profilfájl: a gépen lévő adatokhoz nem nyúl.
        model = FruitModel(camera: CameraController(), names: ["Anna", "Bence"], defaults: nil,
                           store: ProfileStore(file: FileManager.default.temporaryDirectory.appending(path: "demo-profilok.json")))
        model.playerCount = 2
    }

    /// A videóban látszó játékrészletek eseményei.
    var highlights: (sliced: Int, kicked: Int, burst: Bool) {
        var sliced = 0, kicked = 0, burst = false
        for part in Self.windows.indices {
            let length = Self.cuts[part + 1] - Self.cuts[part]
            for frame in frames where (Self.windows[part]..<Self.windows[part] + length).contains(frame.game.time) {
                for event in frame.game.events {
                    switch event {
                    case .sliced: sliced += 1
                    case .kicked: kicked += 1
                    case .giantBurst: burst = true
                    default: break
                    }
                }
            }
        }
        return (sliced, kicked, burst)
    }

    package func view(at time: Double) -> AnyView {
        let cut = Self.cuts.map { abs(time - $0) }.min()!
        let phase: FruitModel.Phase
        var scene = FruitScene(place: model.place)
        if time < Self.cuts[0] {
            phase = .start
        } else if time >= Self.cuts[3] {
            phase = .result(frames.last!.game)
        } else {
            let frame = frames[index(at: time)]
            phase = .playing(frame.game)
            scene = frame.scene(model.place)
        }
        return AnyView(FruitLayout(model: model, phase: phase, scene: { scene })
            .overlay { Theme.night.opacity(max(0, 1 - cut / 0.25)).ignoresSafeArea() }
            .environment(\.demoFrame, DemoFrame(time: time)))
    }

    private func index(at time: Double) -> Int {
        let part = max(0, Self.cuts.lastIndex { time >= $0 } ?? 0)
        let game = Self.windows[min(part, 2)] + (time - Self.cuts[min(part, 2)])
        return frames.firstIndex { $0.game.time >= game } ?? frames.count - 1
    }

    package func sound() -> StereoSound {
        var mix = SoundMix(seconds: Self.duration, rate: SoundCanvas.rate)
        func stereo(_ canvas: SoundCanvas) -> StereoSound {
            StereoSound(left: canvas.left.map { Float($0) }, right: canvas.right.map { Float($0) })
        }
        let parts = [0, Self.cuts[1], Self.cuts[2], Self.cuts[3]]
        for wave in 0..<3 {
            mix.add(stereo(FruitMusic.loop(wave: wave)), at: max(0, parts[wave] - 0.3), gain: 0.45,
                    until: min(Self.duration, parts[wave + 1] + 0.3), fade: 0.6)
        }
        var rendered: [FruitCue: StereoSound] = [:]
        func play(_ cue: FruitCue, at time: Double) {
            let sound = rendered[cue] ?? stereo(FruitEffects.canvas(for: cue))
            rendered[cue] = sound
            mix.add(sound, at: time, gain: 0.5)
        }
        var last = -1
        for i in Int(Self.cuts[0] * FrameRecorder.rate)..<Int(Self.cuts[3] * FrameRecorder.rate) {
            let time = Double(i) / FrameRecorder.rate, now = index(at: time)
            // Vágásnál az ugrást átugorjuk.
            if now == last + 1 { frames[now].cues.forEach { play($0, at: time) } }
            last = now
        }
        play(.finish, at: Self.cuts[3])
        return mix.normalized
    }

    // MARK: Bábuk

    nonisolated static func outline(_ pose: BodyPose) -> Outline {
        let shape = BodyShape.outline(of: BodyPose(time: 0, points: pose.points.mapValues { $0 * 0.4 }), build: PlayerOutlines.fallbackBuild)
        return Outline(loops: shape.loops.map { $0.map { $0 / 0.4 } })
    }

    /// Egy teljes, közepes fokozatú játék két bábuval; minden hetedik gyümölcsöt kihagyják.
    static func play(players: Int = 2, seed: UInt64 = 5) -> [Frame] {
        let homes = players == 2 ? [-1.4, 1.4] : [0.0]
        // Az egységnyi léptékű tér a figura méterét adja vissza, így a bábu közvetlenül testhelyzet.
        let stage = StageMap(spaces: homes.map { BodySpace(torso: 0.72, hipHeight: 1.12, homeX: $0) })
        var game = FruitGame(stage: stage, difficulty: .normal, profiles: Array(repeating: PlayerProfile(), count: players),
                             adapts: false, seed: seed)
        var show = FruitShow(stage: stage)
        var frames: [Frame] = []
        while !game.isFinished, frames.count < 4000 {
            let time = Double(frames.count + 1) / FrameRecorder.rate
            let poses: [BodyPose?] = homes.indices.map { pose(player: $0, homes: homes, game: game, time: time) }
            game.add(poses, time: time)
            let cues = show.follow(game, poses: poses, time: time)
            frames.append(Frame(game: game, poses: poses, show: show, cues: cues))
        }
        return frames
    }

    /// Álló alak, amelynek a keze vagy lába a neki szánt gyümölcsön át lendül.
    private static func pose(player: Int, homes: [Double], game: FruitGame, time: Double) -> BodyPose {
        let home = homes[player], phase = Double(player) * 1.9
        let sway = SIMD2(0.04 * sin(time * 1.3 + phase), 0.015 * sin(time * 2.6 + phase))
        var hands: [SIMD2<Double>] = [[-0.56, 1.06], [0.56, 1.06]]
        var feet: [SIMD2<Double>] = [[-0.27, 0.09], [0.27, 0.09]]
        let rest = (hands: hands, feet: feet)

        /// Mennyire jár úton a végtag a `hit` időpont körül: gyorsan ki, lassabban vissza.
        func swing(_ hit: Double) -> Double {
            let t = game.time - hit
            return t < -0.16 || t > 0.45 ? 0 : t < 0.04 ? (t + 0.16) / 0.2 : 1 - (t - 0.04) / 0.41
        }
        func reach(_ limb: Limb, _ point: SIMD2<Double>, _ amount: Double) {
            guard amount > 0 else { return }
            let i = limb == .leftHand || limb == .leftFoot ? 0 : 1
            let from = limb.isFoot ? rest.feet[i] : rest.hands[i]
            let away = point - from
            let end = point + away / max(0.001, simd_length(away)) * 0.25
            if limb.isFoot { feet[i] = from + (end - from) * amount } else { hands[i] = from + (end - from) * amount }
        }

        for fruit in game.fruits where fruit.state == .flying {
            if fruit.kind == .giant {
                let half = homes.count > 1 && home > 0 ? 1.0 : -1.0
                reach(half < 0 ? .rightHand : .leftHand, SIMD2(half * 0.35 - home, 1.7), swing(fruit.start + 2))
            } else if fruit.player == player, fruit.id % 7 != 3, let move = fruit.move {
                let hit = fruit.start + fruit.flight * (fruit.kind.isKick ? 0.72 : 0.5)
                reach(move.limb, fruit.position(at: hit) - [home, 0], swing(hit))
            }
        }

        /// A könyök, illetve a térd a két csont hosszából.
        func bend(_ a: SIMD2<Double>, _ b: SIMD2<Double>, _ length: Double, towards out: SIMD2<Double>) -> SIMD2<Double> {
            let v = b - a, d = max(0.001, simd_length(v)), across = SIMD2(-v.y, v.x) / d
            let height = max(0, length * length - d * d / 4).squareRoot()
            return (a + b) / 2 + across * (simd_dot(across, out) >= 0 ? height : -height)
        }
        var p: [BeatCore.Joint: SIMD2<Double>] = [.nose: sway + [0, 2.17], .neck: sway + [0, 1.84], .root: [0, 1.12]]
        let joints: [(Double, BeatCore.Joint, BeatCore.Joint, BeatCore.Joint, BeatCore.Joint, BeatCore.Joint, BeatCore.Joint)] = [
            (-1, .leftShoulder, .leftElbow, .leftWrist, .leftHip, .leftKnee, .leftAnkle),
            (1, .rightShoulder, .rightElbow, .rightWrist, .rightHip, .rightKnee, .rightAnkle),
        ]
        for (i, (side, shoulder, elbow, wrist, hip, knee, ankle)) in joints.enumerated() {
            let s = sway + [side * 0.33, 1.78], h = SIMD2(side * 0.2, 1.1)
            p[shoulder] = s
            p[wrist] = hands[i]
            p[elbow] = bend(s, hands[i], 0.4, towards: [side, -0.6])
            p[hip] = h
            p[ankle] = feet[i]
            p[knee] = bend(h, feet[i], 0.52, towards: [side, 0.2])
        }
        return BodyPose(time: time, points: p.mapValues { $0 + [home, 0] })
    }
}
