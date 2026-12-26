import BeatCore
import BubbleDiver
import FoamParade
import FruitStorm
import MotionKit
import SwiftUI

/// Demóvideó képkockái és hangja, ablak, kamera és idegen zene nélkül. A `scripts/demo-video.sh` fűzi össze.
@MainActor
enum DemoVideo {
    static func frames(of game: String, _ range: Range<Int>) {
        guard let recorder = FrameRecorder(size: CGSize(width: 1920, height: 1080)), let view = view(of: game) else { fail("nincs ilyen demó") }
        do {
            for i in range {
                try autoreleasepool { try recorder.write(view(i), to: .standardOutput) }
            }
        } catch { fail("\(error)") }
    }

    static func sound(of game: String, into file: URL) {
        let sound: StereoSound? = switch game {
        case "dive": DiveDemo()?.sound()
        case "fruit": FruitDemo()?.sound()
        case "foam": FoamDemo()?.sound()
        case "dance": DanceDemo.sound()
        default: nil
        }
        guard let sound else { fail("nincs ilyen demó") }
        do { try sound.wav(sampleRate: IntroMusic.sampleRate).write(to: file) } catch { fail("\(error)") }
    }

    private static func view(of game: String) -> ((Int) -> AnyView)? {
        switch game {
        case "dive":
            guard let demo = DiveDemo() else { return nil }
            return { demo.view(at: Double($0) / FrameRecorder.rate) }
        case "fruit":
            guard let demo = FruitDemo() else { return nil }
            return { demo.view(at: Double($0) / FrameRecorder.rate) }
        case "foam":
            guard let demo = FoamDemo() else { return nil }
            return { demo.view(at: Double($0) / FrameRecorder.rate) }
        case "dance":
            let demo = DanceDemo()
            return { demo.view(frame: $0) }
        default: return nil
        }
    }

    private static func fail(_ text: String) -> Never {
        FileHandle.standardError.write(Data("Nem készült el a demó: \(text)\n".utf8))
        exit(1)
    }
}

/// Intro, tánc, szintlépés, eredmény: a valódi pályakészítő és pontozás, kamera helyett két bábuval.
@MainActor
final class DanceDemo {
    static let duration = 30.0
    private static let start = IntroTimeline.duration
    /// Ütésben, a tánc kezdetétől.
    private static let levelUp = 28, finale = 44
    private static let grid = BeatGrid(bpm: 125, anchors: [0], confidence: 1)

    private struct Dancer {
        var hud: HUDData
        var track: EventTrack
        var judge: Judge
        /// Mozdulatonként mikor mozdul az alak; `nil`: elrontja.
        var starts: [Double?]
        var holds: [SceneState.Hold]
        var holdJudge: HoldJudge
        var judgedAt = -10.0
    }
    private struct Frame { var dancers: [Dancer]; var poses: [BodyPose] }

    private let frames: [Frame]
    private let silhouettes = SilhouetteModel()
    private var drawn = 0
    private var figures: (figures: [SilhouetteFigure], tags: [SilhouetteTag], aspect: Double) = ([], [], 16.0 / 9)
    private let camera = CameraController()

    init() {
        let grid = Self.grid
        var dancers = [("Anna", PlayerID.first), ("Bence", .second)].enumerated().map { lane, who -> Dancer in
            func generate(_ difficulty: Difficulty, keeping: [ChartEvent], holds: [Hold] = [], from beat: Int) -> Chart {
                Chart.generate(grid: grid, duration: 26, difficulty: difficulty, allowed: Set(Move.allCases), seed: 7, play: UInt64(lane),
                               section: .intense, keeping: keeping, from: grid.time(atBeat: Double(beat)), keepingHolds: holds)
            }
            var chart = generate(.easy, keeping: [], from: 4)
            if lane == 0 { chart = generate(.normal, keeping: chart.events.filter { $0.beat < Double(Self.levelUp) },
                                          holds: chart.holds.filter { $0.beat < Double(Self.levelUp) }, from: Self.levelUp) }
            for i in chart.events.indices { chart.events[i].isFunny = i % 9 == 5 }
            var random = SplitMix64(seed: UInt64(lane) + 3)
            let starts = chart.events.indices.map { i -> Double? in
                if i % (lane == 0 ? 19 : 11) == 8 { return nil }
                let late = Double(random.next() % 100) / 100
                return grid.time(atBeat: chart.events[i].beat) + (lane == 0 ? 0.12 : 0.2) * late * late
            }
            var hud = HUDData(id: who.1, name: who.0)
            hud.difficulty = .easy
            let holds = chart.holds.enumerated().map { i, hold in
                SceneState.Hold(id: i, kind: hold.kind, start: grid.time(atBeat: hold.beat), end: grid.time(atBeat: hold.end), beat: hold.beat,
                                isLabelled: !chart.holds[..<i].contains { $0.kind == hold.kind })
            }
            return Dancer(hud: hud, track: EventTrack(chart: chart, grid: grid), judge: Judge(events: chart.events, difficulty: .easy), starts: starts,
                          holds: holds, holdJudge: HoldJudge(holds: chart.holds))
        }
        var frames: [Frame] = []
        for i in 0...Int((Self.duration - Self.start) * FrameRecorder.rate) + 1 {
            let time = Double(i) / FrameRecorder.rate
            // Az eredménytáblán már nem változik a pontszám.
            if time < grid.time(atBeat: Double(Self.finale)) { for lane in dancers.indices { Self.step(&dancers[lane], lane, time) } }
            frames.append(Frame(dancers: dancers, poses: dancers.enumerated().map { Self.pose($1, $0, time) }))
        }
        self.frames = frames
    }

    private static func step(_ dancer: inout Dancer, _ lane: Int, _ time: Double) {
        let items = dancer.track.items
        let active = zip(items, dancer.starts).filter { $1.map { time >= $0 && time < $0 + 0.2 } ?? false }.map(\.0.move)
        for result in dancer.judge.observe(time: time, active: Set(active), grid: grid) {
            dancer.track.mark(result.event, .judged(result.grade))
            dancer.hud.grade = result.grade
            dancer.hud.points = result.points
            dancer.hud.bonus = result.bonus
            dancer.hud.judgementCount += 1
            dancer.judgedAt = time
        }
        for result in dancer.holdJudge.observe(time: time, stance: stance(dancer, lane, time), grid: grid) {
            guard let grade = result.grade else { continue }
            dancer.hud.grade = grade
            dancer.hud.points = dancer.judge.add(hold: grade)
            dancer.hud.bonus = 0
            dancer.hud.judgementCount += 1
            dancer.judgedAt = time
        }
        let running = dancer.holdJudge.resolvedCount
        if running < dancer.holds.count { dancer.holds[running].isGood = dancer.holdJudge.isGood }
        dancer.hud.nextHold = dancer.holds.first { $0.start + 0.8 > time }.flatMap { $0.start - time < 2.5 ? $0.kind : nil }
        // Élőben magától elhalványul, itt mi vesszük le.
        if time - dancer.judgedAt > 0.8 { dancer.hud.grade = nil }
        dancer.hud.score = dancer.judge.score
        dancer.hud.combo = dancer.judge.combo
        dancer.hud.bestCombo = dancer.judge.bestCombo
        dancer.hud.counts = dancer.judge.counts
        dancer.hud.nextMove = dancer.track.nextMove
        let change = grid.time(atBeat: Double(levelUp))
        if lane == 0, time >= change {
            dancer.hud.difficulty = .normal
            dancer.hud.levelProgress = (time - change) / 24
        } else {
            dancer.hud.levelProgress = min(1, (lane == 0 ? 0.35 : 0.2) + 0.65 * time / change * (lane == 0 ? 1 : 0.6))
        }
    }

    /// Melyik akadályhoz állt be, és mennyire (0…1): előtte fél másodperccel indul, utána visszalép.
    private static func standing(_ dancer: Dancer, _ lane: Int, _ time: Double) -> (hold: SceneState.Hold, weight: Double)? {
        for (i, hold) in dancer.holds.enumerated() where time > hold.start - 0.5 && time < hold.end + 0.4 && !(lane == 1 && i == 2) {
            let x = min(1, max(0, min((time - hold.start + 0.5) / 0.5, (hold.end + 0.4 - time) / 0.4)))
            return (hold, x * x * (3 - 2 * x))
        }
        return nil
    }

    private static func offset(_ dancer: Dancer, _ lane: Int, _ time: Double) -> Double {
        standing(dancer, lane, time).map { SceneState.offset(during: $0.hold.kind) * $0.weight } ?? 0
    }

    private static func stance(_ dancer: Dancer, _ lane: Int, _ time: Double) -> Stance {
        let kind = standing(dancer, lane, time).flatMap { $0.weight > 0.6 ? $0.hold.kind : nil }
        return Stance(offset: offset(dancer, lane, time), isWide: kind == .block, isLow: kind == .beam,
                      leftFootOut: kind == .stripLeft, rightFootOut: kind == .stripRight)
    }

    /// A legközelebbi mozdulatba hajlik, és a következő előtt visszaér.
    private static func pose(_ dancer: Dancer, _ lane: Int, _ time: Double) -> BodyPose {
        let moves = zip(dancer.track.items, dancer.starts).compactMap { item, start in start.map { (move: item.move, time: $0 + 0.04) } }
        let i = moves.indices.min { abs(moves[$0].time - time) < abs(moves[$1].time - time) }!
        let other = moves[i].time < time ? i + 1 : i - 1
        let half = min(0.45, moves.indices.contains(other) ? abs(moves[other].time - moves[i].time) / 2 : 0.45)
        let near = max(0, min(1, (half - abs(moves[i].time - time)) / (half * 0.65)))
        var pose = SceneState.demoPose(time: time * 125 / 120, move: moves[i].move, weight: near * near * (3 - 2 * near), lane: lane)
        if let (hold, weight) = standing(dancer, lane, time) {
            let target = SceneState.stand(pose, during: hold.kind, lane: lane)
            for (joint, point) in pose.points { pose.points[joint] = point + (target.points[joint]! - point) * weight }
        }
        pose.time = time
        return pose
    }

    func view(frame: Int) -> AnyView {
        let clock = Double(frame) / FrameRecorder.rate
        guard clock >= Self.start else {
            return AnyView(IntroLayout(frame: IntroTimeline(time: clock)).id(frame))
        }
        let time = clock - Self.start, state = frames[min(frames.count - 1, Int((time * FrameRecorder.rate).rounded()))]
        let isOver = time >= Self.grid.time(atBeat: Double(Self.finale))
        var data = GameScreenData(phase: isOver ? .finished : .playing, players: state.dancers.map(\.hud))
        data.showsCamera = false
        if isOver { data.players[0].isRecord = true }
        let change = Self.grid.time(atBeat: Double(Self.levelUp))
        if time < 2 {
            data.announcement = .init(news: .music(.groove), until: 2)
        } else if (change..<change + 2.4).contains(time) {
            data.announcement = .init(news: .level(.first, next: .normal), until: change + 2.4)
        }
        let scene = scene(state, time)
        let cut = min(abs(clock - Self.start), abs(time - Self.grid.time(atBeat: Double(Self.finale))))
        return AnyView(GameLayout(data: data, stage: NeonStage(id: "demo-\(frame)", scene: { _ in scene }), camera: camera, player: nil,
                                  hasVideo: false, isYouTube: false, silhouette: silhouette(time))
            .overlay { Theme.night.opacity(max(0, 1 - cut / 0.15)) }
            .environment(\.demoFrame, DemoFrame(time: clock)))
    }

    private func scene(_ state: Frame, _ time: Double) -> SceneState {
        let players = zip(state.dancers, state.poses).enumerated().map { lane, pair in
            let (dancer, pose) = pair
            return SceneState.Player(id: dancer.hud.id, holds: dancer.holds, events: dancer.track.items.map(GameSession.event), pose: pose, combo: dancer.hud.combo,
                                     offset: Self.offset(dancer, lane, time))
        }
        var road = Road(section: .groove, difficulty: .normal)
        road.change(to: .intense, at: Self.grid.time(atBeat: Double(Self.levelUp)))
        var scene = SceneState(songTime: time, beat: Self.grid.beat(at: time), players: players, road: road, seed: 7,
                               sound: SoundProfile(energy: 0.8, bass: 0.7, brightness: 0.6, punch: 0.7))
        scene.isTouring = true
        scene.levelBeats = [Double(Self.levelUp)]
        scene.section = time < Self.grid.time(atBeat: Double(Self.levelUp)) ? .groove : .intense
        scene.intro = max(0, (1.2 - time) / 1.2)
        scene.loudness = 0.85
        // pergő minden második ütésen
        let beat = Self.grid.beat(at: time).rounded(.down)
        let snares = (-3...1).map { beat + Double($0) }.filter { Int($0) & 1 == 1 }
            .map { SectionFollower.Hit(time: Self.grid.time(atBeat: $0), isLow: false, isHigh: true) }
        scene.lights = .at(time: time, grid: Self.grid, hits: snares, loudness: 0.85, section: scene.section, isCalm: false)
        return scene
    }

    /// A körvonal átmenetei az előző képkockákra épülnek, ezért az elejétől végigjárjuk.
    private func silhouette(_ time: Double) -> AnyView {
        while drawn < frames.count, Double(drawn) / FrameRecorder.rate <= time + 0.001 {
            let states = zip(frames[drawn].dancers, frames[drawn].poses).map { dancer, pose in
                SilhouettePlayer(name: dancer.hud.name, color: dancer.hud.id.color, pose: pose,
                                 judgementCount: dancer.hud.judgementCount, missed: dancer.hud.grade == .miss)
            }
            figures = silhouettes.step(players: states, frame: nil, everyone: [], now: Double(drawn) / FrameRecorder.rate, reduceMotion: false)
            drawn += 1
        }
        return AnyView(SilhouetteDrawing(figures: figures.figures, tags: figures.tags, aspect: figures.aspect)
            .aspectRatio(4.0 / 3.0, contentMode: .fit))
    }

    static func sound() -> StereoSound {
        var mix = SoundMix(seconds: duration, rate: IntroMusic.sampleRate)
        mix.add(IntroMusic.render(), at: 0, gain: 1)
        mix.add(IntroMusic.groove(finale: finale, change: levelUp, seconds: duration - start), at: start, gain: 1)
        return mix.normalized
    }
}
