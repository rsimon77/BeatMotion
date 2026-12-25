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
    /// Az egyes játékrészletek kezdete a játék órájával, és a helyszínük.
    private static let windows = [2.0, 30.0, 71.5]
    private static let places: [FruitPlace] = [.waterfall, .orchard, .moon]

    /// A videó adott pillanatának helyszíne; a kezdőlap és az eredmény a tengerparton marad.
    static func place(at time: Double) -> FruitPlace {
        guard time >= cuts[0], time < cuts[3] else { return .beach }
        return places[cuts.lastIndex { time >= $0 }!]
    }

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
        // Az eredmény a játék végi fényben marad, mint élőben.
        model.restMood = time >= Self.cuts[3] ? frames.last!.show.mood(at: frames.last!.game.time) : 0
        if time < Self.cuts[0] {
            phase = .start
        } else if time >= Self.cuts[3] {
            phase = .result(frames.last!.game)
        } else {
            let frame = frames[index(at: time)]
            phase = .playing(frame.game)
            scene = frame.scene(Self.place(at: time))
        }
        return AnyView(FruitLayout(model: model, phase: phase, scene: { scene })
            .overlay { Theme.night.opacity(max(0, 1 - cut / 0.25)).ignoresSafeArea() }
            .environment(\.demoFrame, DemoFrame(time: time)))
    }

    /// A játékrészletek jelzései a videó idejével.
    var cueTimes: [(time: Double, cue: FruitCue)] {
        var result: [(time: Double, cue: FruitCue)] = []
        for i in Int(Self.cuts[0] * FrameRecorder.rate)..<Int(Self.cuts[3] * FrameRecorder.rate) {
            let time = Double(i) / FrameRecorder.rate
            result += frames[index(at: time)].cues.map { (time, $0) }
        }
        return result
    }

    func index(at time: Double) -> Int {
        let part = max(0, Self.cuts.lastIndex { time >= $0 } ?? 0)
        let game = Self.windows[min(part, 2)] + (time - Self.cuts[min(part, 2)])
        // A `frames[k]` ideje k képkocka, lebegőpontos hibával: kerekítve pontos, `>=` összevetéssel billegne.
        return min(frames.count - 1, max(0, Int((game * FrameRecorder.rate).rounded())))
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
        for (time, cue) in cueTimes { play(cue, at: time) }
        play(.finish, at: Self.cuts[3])
        return mix.normalized
    }

    // MARK: Bábuk

    nonisolated static func outline(_ pose: BodyPose) -> Outline {
        let shape = BodyShape.outline(of: BodyPose(time: 0, points: pose.points.mapValues { $0 * 0.4 }), build: PlayerOutlines.fallbackBuild)
        return Outline(loops: shape.loops.map { $0.map { $0 / 0.4 } })
    }

    /// Egy lendület: melyik végtag, mikor és hol (a bábu helyéhez képest) talál.
    private struct Move {
        let limb: Limb
        let time: Double
        let target: SIMD2<Double>

        private static func smooth(_ from: Double, _ to: Double, _ x: Double) -> Double {
            let t = min(1, max(0, (x - from) / (to - from)))
            return t * t * (3 - 2 * t)
        }

        /// Mennyire ez a lendület vezeti a végtagot; a szélein simán elenged.
        func weight(at now: Double) -> Double {
            let u = now - time
            return Self.smooth(-0.65, -0.45, u) * (1 - Self.smooth(0.5, 0.85, u))
        }

        /// Hátrahúzás, gyors kisuhanás a célon át, majd lágy visszaérkezés.
        func point(at now: Double, rest: SIMD2<Double>) -> SIMD2<Double> {
            let away = target - rest, aim = away / max(0.001, simd_length(away))
            // A kéz a céllal ellentétes irányba lendül hátra; a láb felhúzódik, hogy ne gabalyodjon az állóba.
            let back = limb.isFoot ? rest + [0, 0.25] : rest - aim * 0.3
            let direction = (target - back) / max(0.001, simd_length(target - back))
            let end = target + direction * 0.3
            let u = now - time
            if u < -0.17 { return rest + (back - rest) * Self.smooth(-0.65, -0.2, u) }
            if u < 0.08 { return back + (end - back) * (u + 0.17) / 0.25 }
            return end + (rest - end) * Self.smooth(0.14, 0.82, u)
        }
    }

    /// Egy teljes, közepes fokozatú játék két bábuval; ritkán egy-egy gyümölcs kimarad.
    static func play(players: Int = 2, seed: UInt64 = 5) -> [Frame] {
        let homes = players == 2 ? [-1.4, 1.4] : [0.0]
        // Az egységnyi léptékű tér a figura méterét adja vissza, így a bábu közvetlenül testhelyzet.
        let stage = StageMap(spaces: homes.map { BodySpace(torso: 0.72, hipHeight: 1.12, homeX: $0) })
        var game = FruitGame(stage: stage, difficulty: .normal, profiles: Array(repeating: PlayerProfile(), count: players),
                             adapts: false, seed: seed)
        var show = FruitShow(stage: stage)
        var frames: [Frame] = []
        var moves = Array(repeating: [Move](), count: players)
        var planned: Set<Int> = []
        while !game.isFinished, frames.count < 4000 {
            let time = Double(frames.count + 1) / FrameRecorder.rate
            let poses: [BodyPose?] = homes.indices.map {
                pose(player: $0, home: homes[$0], moves: moves[$0], clock: game.time + 1 / FrameRecorder.rate, time: time)
            }
            game.add(poses, time: time)
            // A most elindult gyümölcsökre előre megtervezzük a lendületet: a találat után is végigfut.
            for fruit in game.fruits where planned.insert(fruit.id).inserted {
                if fruit.kind == .giant {
                    for (player, home) in homes.enumerated() {
                        let half = players > 1 && home > 0 ? 1.0 : -1.0
                        moves[player].append(Move(limb: half < 0 ? .rightHand : .leftHand, time: fruit.start + 2,
                                                  target: [half * 0.35 - home, 1.7]))
                    }
                } else if fruit.id % 9 != 4, let limb = fruit.move?.limb {
                    let hit = fruit.start + fruit.flight * (fruit.kind.isKick ? 0.72 : 0.5)
                    let target = fruit.position(at: hit) - [homes[fruit.player], 0]
                    // A céllal egy oldalon lévő lábbal rúg: a keresztező láb egybeolvadna az állóval.
                    let foot: Limb = target.x < 0 ? .leftFoot : .rightFoot
                    moves[fruit.player].append(Move(limb: limb.isFoot ? foot : limb, time: hit, target: target))
                }
            }
            for player in moves.indices { moves[player].sort { $0.time < $1.time } }
            let cues = show.follow(game, poses: poses, time: time)
            frames.append(Frame(game: game, poses: poses, show: show, cues: cues))
        }
        return frames
    }

    /// Ringatózó alak, amely a tervezett lendületeket végzi; a teste és a másik karja is vele mozdul.
    private static func pose(player: Int, home: Double, moves: [Move], clock: Double, time: Double) -> BodyPose {
        let phase = Double(player) * 1.9, beat = time * 4.2 + phase
        var hands: [SIMD2<Double>] = [-1.0, 1].map { side in
            [side * (0.6 + 0.07 * sin(beat * 0.5 + side)), 1.14 + 0.13 * sin(beat + side * 1.4)]
        }
        var feet: [SIMD2<Double>] = [[-0.3, 0.09], [0.3, 0.09]]
        let rest = (hands: hands, feet: feet)
        // Könnyed testsúlyáthelyezés egyik lábról a másikra.
        var hips = SIMD2(0.09 * sin(beat * 0.5), -0.035 * (1 - cos(beat)))
        var lean = SIMD2(0.05 * sin(beat * 0.5 + 0.6), 0.012 * sin(beat))
        var busy = [0.0, 0.0]
        var counter: [SIMD2<Double>] = [.zero, .zero]

        for move in moves {
            let amount = move.weight(at: clock)
            guard amount > 0 else { continue }
            let i = move.limb == .leftHand || move.limb == .leftFoot ? 0 : 1
            let from = move.limb.isFoot ? rest.feet[i] : rest.hands[i]
            let point = move.point(at: clock, rest: from)
            let toward = move.target.x < 0 ? -1.0 : 1.0
            if move.limb.isFoot {
                feet[i] += (point - feet[i]) * amount
                // A súly az álló lábra kerül, a karok ellensúlyoznak.
                hips += [(i == 0 ? 0.12 : -0.12) * amount, 0]
                lean += [-toward * 0.08 * amount, 0]
                for hand in 0..<2 { counter[hand] += [-(point.x - from.x) * 0.25, 0.2] * amount }
            } else {
                hands[i] += (point - hands[i]) * amount
                busy[i] = max(busy[i], amount)
                hips += [toward * 0.07 * amount, (move.target.y < 1.2 ? -0.14 : 0.02) * amount]
                lean += [toward * 0.11 * amount, (move.target.y < 1.2 ? -0.06 : 0.02) * amount]
                let swing = point - from
                counter[1 - i] += [-swing.x * 0.3, -swing.y * 0.2] * amount
            }
        }
        for i in 0..<2 {
            let pull = counter[i] * (1 - busy[i])
            hands[i] += pull / max(1, simd_length(pull) / 0.3)
        }
        hips = simd_clamp(hips, [-0.18, -0.2], [0.18, 0.02])
        lean = simd_clamp(lean, [-0.16, -0.1], [0.16, 0.05])

        /// A könyök, illetve a térd: mindig ugyanabba az irányba hajlik, így nem ugrik át a túloldalra.
        func bend(_ a: SIMD2<Double>, _ b: SIMD2<Double>, _ length: Double, towards out: SIMD2<Double>) -> SIMD2<Double> {
            let d = simd_length(b - a), height = max(0, length * length - d * d / 4).squareRoot()
            return (a + b) / 2 + simd_normalize(out) * height * 0.65
        }
        /// A végtag nem nyúlhat a hosszánál messzebb.
        func within(_ root: SIMD2<Double>, _ point: SIMD2<Double>, _ length: Double) -> SIMD2<Double> {
            let v = point - root
            return root + v / max(1, simd_length(v) / length)
        }
        let body = hips + lean
        var p: [BeatCore.Joint: SIMD2<Double>] = [.nose: body + lean * 0.3 + [0, 2.17], .neck: body + [0, 1.84], .root: hips + [0, 1.12]]
        let joints: [(Double, BeatCore.Joint, BeatCore.Joint, BeatCore.Joint, BeatCore.Joint, BeatCore.Joint, BeatCore.Joint)] = [
            (-1, .leftShoulder, .leftElbow, .leftWrist, .leftHip, .leftKnee, .leftAnkle),
            (1, .rightShoulder, .rightElbow, .rightWrist, .rightHip, .rightKnee, .rightAnkle),
        ]
        for (i, (side, shoulder, elbow, wrist, hip, knee, ankle)) in joints.enumerated() {
            let s = body + [side * 0.33, 1.78], h = hips + SIMD2(side * 0.2, 1.1)
            let hand = within(s, hands[i], 0.92), foot = within(h, feet[i], 1.12)
            p[shoulder] = s
            p[wrist] = hand
            p[elbow] = bend(s, hand, 0.42, towards: [side, -0.6])
            p[hip] = h
            p[ankle] = foot
            p[knee] = bend(h, foot, 0.53, towards: [side, 0.2])
        }
        return BodyPose(time: time, points: p.mapValues { $0 + [home, 0] })
    }
}
