import BeatCore
import FoamCore
import MotionKit
import SwiftUI

/// Egy menet bábukkal, a valódi szabályokkal; a demónak és a mintaképeknek. Egyszerre csak a mostani állás van a memóriában.
@MainActor
struct FoamRun {
    static let rate = FrameRecorder.rate

    private(set) var game: FoamGame, show = FoamShow(), poses: [BodyPose?] = [], cues: [FoamCue] = []
    /// Hány képkocka telt el.
    private(set) var count = 0
    private var puppets: [FoamPuppet]

    init(players: Int, speeds: [Double], difficulty: FoamDifficulty = .easy, seed: UInt64) {
        // Az egységnyi léptékű tér a figura méterét adja vissza, így a bábu közvetlenül testhelyzet.
        let spaces = (players == 2 ? [-1.4, 1.4] : [0.0]).map { BodySpace(torso: 0.72, hipHeight: 1.12, homeX: $0) }
        let stage = StageMap(spaces: spaces)
        game = FoamGame(stage: stage, hasLegs: Array(repeating: true, count: players), difficulty: difficulty,
                        profiles: Array(repeating: PlayerProfile(), count: players), adapts: false, seed: seed)
        puppets = spaces.indices.map { FoamPuppet(stage: stage, space: spaces[$0], player: $0, speed: speeds[$0 % speeds.count]) }
    }

    mutating func step() {
        count += 1
        let time = Double(count) / Self.rate
        poses = puppets.indices.map { puppets[$0].pose(for: game, time: time) }
        game.add(poses, time: time)
        cues = show.follow(game, time: time)
    }

    func scene(calm: Bool = false) -> FoamGameScene {
        show.scene(game, poses: poses, outlines: poses.map { $0.map(Self.outline) }, time: game.time, calm: calm)
    }

    static func outline(_ pose: BodyPose) -> Outline {
        let shape = BodyShape.outline(of: BodyPose(time: 0, points: pose.points.mapValues { $0 * 0.4 }), build: PlayerOutlines.fallbackBuild)
        return Outline(loops: shape.loops.map { $0.map { $0 / 0.4 } })
    }
}

/// 30 másodperces bemutató: a valódi szabályok és képernyők, kamera helyett két bábuval.
@MainActor
package final class FoamDemo {
    package static let duration = 30.0
    /// A vágások: kezdőlap; az első ablak egyben, a habozástól az emelkedésig; galamb; eredmény.
    static let cuts = [2.5, 19.5, 25.5]
    static let seed: UInt64 = 9

    private struct Moment { var cues: [FoamCue], loops: [FoamLoop: Float], events: [FoamEvent] }

    /// A részletek első képkockája a menetben.
    let starts: [Int]
    private var moments: [Int: Moment] = [:]
    private let result: FoamGame
    private let model: FoamModel
    private var run = FoamDemo.fresh()

    private static func fresh() -> FoamRun { FoamRun(players: 2, speeds: [1.1, 0.85], seed: seed) }

    package init?() {
        // Az első végigjátszás megkeresi a megmutatandó részleteket, és feljegyzi a hangjukat.
        var run = Self.fresh(), all: [Moment] = []
        var pigeon: Int?
        while run.game.phase != .finished, run.count < 12_000 {
            run.step()
            all.append(Moment(cues: run.cues, loops: run.show.loops(run.game), events: run.game.events))
            if pigeon == nil, run.game.pigeon != nil { pigeon = run.count }
        }
        guard run.game.phase == .finished, let pigeon else { return nil }
        result = run.game
        let rate = FrameRecorder.rate
        starts = [Int(1.3 * rate), pigeon - Int(1.2 * rate)]
        // Kitalált beállítások és ideiglenes profilfájl: a gépen lévő adatokhoz nem nyúl.
        model = FoamModel(camera: CameraController(), names: ["Anna", "Bence"], defaults: nil,
                          store: ProfileStore(file: FileManager.default.temporaryDirectory.appending(path: "demo-profilok.json")))
        model.playerCount = 2
        for i in Int(Self.cuts[0] * rate)..<Int(Self.cuts[2] * rate) {
            guard let frame = frame(at: Double(i) / rate), all.indices.contains(frame - 1) else { return nil }
            moments[i] = all[frame - 1]
        }
    }

    /// A menet képkockája a videó idejéhez; a kezdőlapon és az eredménynél nincs.
    func frame(at time: Double) -> Int? {
        guard time >= Self.cuts[0] - 1e-6, time < Self.cuts[2] - 1e-6, let part = Self.cuts.lastIndex(where: { time >= $0 - 1e-6 }) else { return nil }
        return starts[part] + Int(((time - Self.cuts[part]) * FrameRecorder.rate).rounded())
    }

    /// A videóban látszó részletek eseményei.
    var highlights: [FoamEvent] { moments.sorted { $0.key < $1.key }.flatMap(\.value.events) }

    package func view(at time: Double) -> AnyView {
        let cut = Self.cuts.map { abs(time - $0) }.min()!
        let phase: FoamModel.Phase
        var scene = FoamGameScene()
        if let frame = frame(at: time) {
            if frame < run.count { run = Self.fresh() }
            while run.count < frame { run.step() }
            phase = .playing(run.game)
            scene = run.scene()
        } else {
            phase = time < Self.cuts[0] ? .start : .result(result)
        }
        return AnyView(FoamLayout(model: model, phase: phase, gameScene: { _ in scene })
            .overlay { Theme.night.opacity(max(0, 1 - cut / 0.25)).ignoresSafeArea() }
            .environment(\.demoFrame, DemoFrame(time: time)))
    }

    package func sound() -> StereoSound {
        var mix = SoundMix(seconds: Self.duration, rate: SoundCanvas.rate)
        func stereo(_ canvas: SoundCanvas) -> StereoSound {
            StereoSound(left: canvas.left.map { Float($0) }, right: canvas.right.map { Float($0) })
        }
        // Az új ablak az emelkedés felénél jön, vele vált a zene.
        let rise = moments.first { $0.value.events.contains(.rise(to: 1)) }.map { Double($0.key) / FrameRecorder.rate }
        let change = (rise ?? Self.cuts[1]) + FoamGame.riseTime / 2
        for (window, from, to) in [(0, 0.0, change), (1, change - 0.3, Self.cuts[2])] {
            mix.add(stereo(FoamMusic.loop(window: window)), at: from, gain: FoamSound.musicVolume, until: to + 0.3, fade: 0.6)
        }
        var rendered: [FoamCue: StereoSound] = [:]
        func play(_ cue: FoamCue, at time: Double) {
            let sound = rendered[cue] ?? stereo(FoamEffects.canvas(for: cue))
            rendered[cue] = sound
            mix.add(sound, at: time, gain: FoamSound.effectVolume)
        }
        for (i, moment) in moments { for cue in moment.cues { play(cue, at: Double(i) / FrameRecorder.rate) } }
        play(.finish, at: Self.cuts[2])
        for loop in FoamLoop.allCases { mix.add(following(loop, stereo(FoamEffects.canvas(for: loop))), at: 0, gain: FoamSound.volume(loop)) }
        return mix.normalized
    }

    /// A folyamatos hang a kéz sebessége szerint, a játékéval egyező simítással.
    private func following(_ loop: FoamLoop, _ sound: StereoSound) -> StereoSound {
        let count = Int(Self.duration * SoundCanvas.rate), step = Float(1 / (FoamSound.ramp * SoundCanvas.rate))
        var left = [Float](repeating: 0, count: count), right = left, level: Float = 0
        for i in 0..<count {
            let goal = moments[Int(Double(i) / SoundCanvas.rate * FrameRecorder.rate)]?.loops[loop] ?? 0
            level += min(step, max(-step, goal - level))
            guard level > 0 else { continue }
            left[i] = sound.left[i % sound.left.count] * level
            right[i] = sound.right[i % sound.right.count] * level
        }
        return StereoSound(left: left, right: right)
    }
}
