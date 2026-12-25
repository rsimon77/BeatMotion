import Foundation
import Testing
@testable import BeatCore

@Suite struct ChartTests {
    @Test(arguments: Difficulty.allCases, [70.0, 95, 120, 145, 180])
    func densityStaysInRange(d: Difficulty, bpm: Double) {
        let c = Chart.generate(grid: BeatGrid(bpm: bpm, anchors: [0.4], confidence: 1), duration: 200,
                               difficulty: d, allowed: Set(Move.allCases), seed: 5)
        let times = c.events.map { 0.4 + $0.beat * 60 / bpm }
        let perMinute = Double(times.count - 1) / (times.last! - times.first!) * 60
        #expect(d.movesPerMinute.contains(perMinute), "\(d) \(bpm): \(perMinute)")
    }

    let grid = BeatGrid(bpm: 120, anchors: [0.4], confidence: 1)
    func chart(_ d: Difficulty = .normal, allowed: Set<Move> = Set(Move.allCases), seed: UInt64 = 1, duration: Double = 180) -> Chart {
        Chart.generate(grid: grid, duration: duration, difficulty: d, allowed: allowed, seed: seed)
    }

    @Test func sameSeedSameChart() {
        #expect(chart(seed: 9) == chart(seed: 9))
        #expect(chart(seed: 9) != chart(seed: 10))
    }

    @Test func usesOnlyAllowedMoves() {
        let allowed = Set(Move.allCases).subtracting([.jump])
        #expect(chart(allowed: allowed).events.allSatisfy { allowed.contains($0.move) })
    }

    @Test func leavesTimeToGetReadyAndToFinish() {
        let times = chart().events.map { grid.time(atBeat: $0.beat) }
        #expect(times.first! >= 4 && times.last! <= 177)
    }

    @Test func neverRepeatsAMoveBackToBack() {
        for seed in 0..<20 as Range<UInt64> {
            let e = chart(seed: seed).events
            #expect(zip(e, e.dropFirst()).allSatisfy { $0.move != $1.move && $0.beat < $1.beat })
        }
    }

    @Test func demandingMovesGetRecoveryTime() {
        for seed in 0..<20 as Range<UInt64> {
            let e = chart(seed: seed).events
            for (a, b) in zip(e, e.dropFirst()) where a.move.isDemanding && b.move.isDemanding {
                #expect(b.beat - a.beat >= 2)
            }
        }
    }

    @Test func veryShortSongGivesEmptyChart() { #expect(chart(duration: 3).events.isEmpty) }
    @Test func singleAllowedMoveStillWorks() { #expect(!chart(allowed: [.clap]).events.isEmpty) }
    @Test func noAllowedMovesGivesEmptyChart() { #expect(chart(allowed: []).events.isEmpty) }
}

@Suite struct JudgeTests {
    let grid = BeatGrid(bpm: 60, anchors: [0], confidence: 1)

    /// 30 FPS kamera; `active` megadja, mikor melyik mozdulat látszik (nil = nem látszik a játékos).
    func play(_ events: [ChartEvent], _ d: Difficulty = .normal, until end: Double, _ active: (Double) -> Set<Move>?) -> Judge {
        var judge = Judge(events: events, difficulty: d)
        for i in 0...Int(end * 100) { _ = judge.observe(time: Double(i) / 100, active: active(Double(i) / 100), grid: grid) }
        return judge
    }

    @Test(arguments: [(0.05, Grade.perfect, 1000), (0.12, .great, 750), (0.2, .good, 500), (0.35, .ok, 250), (0.5, .miss, 0)])
    func gradesByDelay(delay: Double, grade: Grade, points: Int) {
        let j = play([ChartEvent(beat: 5, move: .jump)], until: 7) { $0 >= 5 + delay && $0 < 5.9 ? [.jump] : [] }
        #expect(j.counts == [grade: 1])
        #expect(j.score == points)
    }

    @Test func holdingThePoseOnTheBeatIsPerfect() {
        #expect(play([ChartEvent(beat: 5, move: .squat)], until: 7) { $0 > 4.4 && $0 < 5.3 ? [.squat] : [] }.counts == [.perfect: 1])
    }

    @Test func holdingForeverDoesNotScore() {
        #expect(play([ChartEvent(beat: 5, move: .bothHandsUp)], until: 7) { _ in [.bothHandsUp] }.counts == [.miss: 1])
    }

    @Test func oneMoveCannotScoreTwice() {
        let e = [ChartEvent(beat: 5, move: .clap), ChartEvent(beat: 6, move: .clap)]
        #expect(play(e, until: 8) { $0 > 4.9 && $0 < 6.2 ? [.clap] : [] }.counts == [.perfect: 1, .miss: 1])
    }

    @Test func shortDropoutDoesNotSplitAMove() {
        let e = [ChartEvent(beat: 5, move: .squat), ChartEvent(beat: 6, move: .squat)]
        let j = play(e, until: 8) { $0 > 4.9 && $0 < 6.2 && !($0 > 5.4 && $0 < 5.46) ? [.squat] : [] }
        #expect(j.counts == [.perfect: 1, .miss: 1])
    }

    @Test func kidsGetWiderWindows() {
        #expect(play([ChartEvent(beat: 5, move: .jump)], .kids, until: 7) { $0 >= 5.11 ? [.jump] : [] }.counts == [.perfect: 1])
    }

    @Test func lostTrackingIsNotPunished() {
        let e = [ChartEvent(beat: 3, move: .jump), ChartEvent(beat: 5, move: .jump)]
        let j = play(e, until: 7) { $0 > 4 ? nil : ($0 > 3 && $0 < 3.3 ? [.jump] : []) }
        #expect(j.counts == [.perfect: 1])
        #expect(j.combo == 1)
        #expect(j.skipped == 1)
    }

    /// A bal és a jobb könnyen összekeveredik: a másik lábbal is ér valamit, de egy tappantás csak egyszer.
    @Test func theOtherFootStillCounts() {
        let e = [ChartEvent(beat: 3, move: .stompLeft), ChartEvent(beat: 5, move: .stompLeft)]
        #expect(play(e, until: 7) { $0 > 2.9 && $0 < 3.2 ? [.stompRight] : [] }.counts == [.ok: 1, .miss: 1])
        // rúgás helyett tappantás: ugyanígy
        let kicks = [ChartEvent(beat: 3, move: .kickLeft), ChartEvent(beat: 5, move: .kickLeft)]
        #expect(play(kicks, until: 7) { $0 > 2.9 && $0 < 3.2 ? [.stompLeft] : [] }.counts == [.ok: 1, .miss: 1])
        #expect(play([ChartEvent(beat: 3, move: .punchLeft)], until: 5) { $0 > 2.9 && $0 < 3.2 ? [.punchRight] : [] }.counts == [.miss: 1])
    }

    @Test func missBreaksComboButKeepsBest() {
        let e = (2...5).map { ChartEvent(beat: Double($0), move: .jump) }
        let j = play(e, until: 7) { t in t < 4.5 && t - floor(t) < 0.3 ? [.jump] : [] }
        #expect(j.combo == 0 && j.bestCombo == 3)
    }

    @Test func comboMultipliers() {
        #expect([0, 9, 10, 25, 50, 100, 200].map(Judge.multiplier) == [1, 1, 1.2, 1.5, 2, 3, 4])
    }
}

/// Álló alak; y felfelé nő, a képmagasság az egység.
func standing(x: Double = 0.9, time: Double = 0, scale: Double = 1, legs: Bool = true, _ change: (inout [Joint: SIMD2<Double>]) -> Void = { _ in }) -> BodyPose {
    var p: [Joint: SIMD2<Double>] = [
        .nose: [0, 0.62], .neck: [0, 0.52], .leftShoulder: [-0.08, 0.51], .rightShoulder: [0.08, 0.51],
        .leftElbow: [-0.11, 0.4], .rightElbow: [0.11, 0.4], .leftWrist: [-0.12, 0.29], .rightWrist: [0.12, 0.29],
        .root: [0, 0.3], .leftHip: [-0.05, 0.3], .rightHip: [0.05, 0.3],
        .leftKnee: [-0.05, 0.17], .rightKnee: [0.05, 0.17], .leftAnkle: [-0.05, 0.04], .rightAnkle: [0.05, 0.04],
    ]
    if !legs { for j in [Joint.leftKnee, .rightKnee, .leftAnkle, .rightAnkle] { p[j] = nil } }
    change(&p)
    return BodyPose(time: time, points: p.mapValues { $0 * scale + [x, 0] })
}

@Suite struct MoveDetectorTests {
    func active(scale: Double = 1, legs: Bool = true, _ change: @escaping (inout [Joint: SIMD2<Double>]) -> Void) throws -> Set<Move> {
        let c = try #require(Calibration(poses: (0..<30).map { standing(time: Double($0) / 30, scale: scale, legs: legs) }))
        var d = MoveDetector(calibration: c)
        for i in 0..<30 { _ = d.update(standing(time: 1 + Double(i) / 30, scale: scale, legs: legs)) }
        return d.update(standing(time: 2.03, scale: scale, legs: legs, change))
    }

    @Test(arguments: [0.6, 1.0, 1.4]) func recognisesEveryMove(scale: Double) throws {
        #expect(try active(scale: scale) { _ in } == [])
        #expect(try active(scale: scale) { $0[.leftWrist] = [-0.15, 0.72] } == [.leftHandUp])
        #expect(try active(scale: scale) { $0[.rightWrist] = [0.15, 0.72] } == [.rightHandUp])
        #expect(try active(scale: scale) { $0[.leftWrist] = [-0.15, 0.72]; $0[.rightWrist] = [0.15, 0.72] } == [.bothHandsUp])
        #expect(try active(scale: scale) { $0[.leftAnkle] = [-0.17, 0.05]; $0[.rightAnkle] = [0.17, 0.05] } == [.wideStance])
        #expect(try active(scale: scale) { p in
            for j in p.keys where ![.leftAnkle, .rightAnkle].contains(j) { p[j]!.y -= 0.1 }
        } == [.squat])
        #expect(try active(scale: scale) { p in for j in p.keys { p[j]!.y += 0.06 } } == [.jump, .hop])
        #expect(try active(scale: scale) { p in
            for j in [Joint.neck, .nose, .leftShoulder, .rightShoulder] { p[j]!.x -= 0.09 }
        } == [.leanLeft])
        #expect(try active(scale: scale) { p in
            for j in [Joint.neck, .nose, .leftShoulder, .rightShoulder] { p[j]!.x += 0.09 }
        } == [.leanRight])
        #expect(try active(scale: scale) { $0[.leftWrist] = [-0.02, 0.45]; $0[.rightWrist] = [0.02, 0.45] } == [.clap])
        #expect(try active(scale: scale) { $0[.leftElbow] = [-0.2, 0.5]; $0[.leftWrist] = [-0.3, 0.5] } == [.punchLeft])
        #expect(try active(scale: scale) { $0[.rightElbow] = [0.2, 0.5]; $0[.rightWrist] = [0.3, 0.5] } == [.punchRight])
        // a fej fölötti taps magas kéz és taps is
        #expect(try active(scale: scale) { $0[.leftWrist] = [-0.02, 0.75]; $0[.rightWrist] = [0.02, 0.75] }
            == [.bothHandsUp, .clap, .clapUp])
    }

    /// A kamera felé ütő kar rövidnek látszik, a könyököt pedig az ököl eltakarhatja.
    @Test func punchTowardsTheCameraCounts() throws {
        #expect(try active { $0[.leftElbow] = [-0.09, 0.49]; $0[.leftWrist] = [-0.09, 0.5] } == [.punchLeft])
        #expect(try active { $0[.rightElbow] = nil; $0[.rightWrist] = [0.09, 0.5] } == [.punchRight])
    }

    @Test func guardAndSpreadArmsAreNotPunches() throws {
        // boksztartás: ököl az állnál, könyök lent
        #expect(try active { $0[.leftWrist] = [-0.07, 0.5]; $0[.leftElbow] = [-0.11, 0.38] } == [])
        #expect(try active {
            $0[.leftElbow] = [-0.2, 0.5]; $0[.leftWrist] = [-0.3, 0.5]
            $0[.rightElbow] = [0.2, 0.5]; $0[.rightWrist] = [0.3, 0.5]
        } == [.armsOut])
    }

    @Test func punchingWhileTheOtherFistGuardsCounts() throws {
        #expect(try active {
            $0[.leftElbow] = [-0.2, 0.5]; $0[.leftWrist] = [-0.3, 0.5]
            $0[.rightWrist] = [0.07, 0.5]; $0[.rightElbow] = [0.11, 0.38]
        } == [.punchLeft])
    }

    @Test func handsKeptTogetherAreOneShortClap() throws {
        let c = try #require(Calibration(poses: (0..<30).map { _ in standing() }))
        var d = MoveDetector(calibration: c)
        _ = d.update(standing(time: 0))
        let results = (1...40).map { i in
            d.update(standing(time: Double(i) / 30) { $0[.leftWrist] = [-0.02, 0.45]; $0[.rightWrist] = [0.02, 0.45] })
        }
        #expect(results.first == [.clap] && results.last == [])
    }

    @Test func hiddenLegsLimitTheMoves() throws {
        let c = try #require(Calibration(poses: (0..<30).map { _ in standing(legs: false) }))
        #expect(c.availableMoves == Set(Move.allCases.filter { !$0.needsLegs }))
        #expect(try active(legs: false) { $0[.leftWrist] = [-0.15, 0.72] } == [.leftHandUp])
    }

    @Test func calibrationNeedsAStillVisibleBody() {
        #expect(Calibration(poses: []) == nil)
        #expect(Calibration(poses: (0..<30).map { i in standing(x: Double(i) * 0.04) }) == nil)
        #expect(Calibration(poses: (0..<30).map { _ in standing { $0[.root] = nil } }) == nil)
    }

    @Test func steppingCloserIsNotAMove() throws {
        let c = try #require(Calibration(poses: (0..<30).map { _ in standing() }))
        var d = MoveDetector(calibration: c)
        for i in 0..<240 {
            #expect(d.update(standing(time: Double(i) / 30, scale: 1 + Double(i) / 240 * 0.3)) == [], "\(i)")
        }
    }
}

@Suite struct PlayerTrackerTests {
    @Test func startsLeftToRight() {
        var t = PlayerTracker(playerCount: 2)
        let r = t.assign([standing(x: 1.3), standing(x: 0.5)], time: 0)
        #expect(r[0]?.center?.x == 0.5 && r[1]?.center?.x == 1.3)
    }

    @Test func keepsIdentityWhenPlayersCross() {
        var t = PlayerTracker(playerCount: 2)
        var last: [BodyPose?] = []
        for i in 0...60 {
            let s = Double(i) / 60, a = standing(x: 0.4 + s), b = standing(x: 1.4 - s)
            let hidden = abs(s - 0.5) < 0.06 // takarás középen
            last = t.assign(hidden ? [a] : (i % 2 == 0 ? [a, b] : [b, a]), time: Double(i) / 30)
        }
        #expect(abs((last[0]?.center?.x ?? 0) - 1.4) < 0.01)
        #expect(abs((last[1]?.center?.x ?? 0) - 0.4) < 0.01)
    }

    @Test func remainingPlayerKeepsIdentity() {
        var t = PlayerTracker(playerCount: 2)
        _ = t.assign([standing(x: 0.5), standing(x: 1.3)], time: 0)
        for i in 1...60 {
            let r = t.assign([standing(x: 1.3)], time: Double(i) / 30)
            #expect(r[0] == nil && r[1] != nil)
        }
        #expect(t.assign([standing(x: 1.3), standing(x: 0.6)], time: 2.1)[0]?.center?.x == 0.6)
    }

    @Test func firstOfTwoPlayersIsSeenAloneOnTheirSide() {
        var t = PlayerTracker(playerCount: 2)
        let right = t.assign([standing(x: 1.3)], time: 0)
        #expect(right[0] == nil && right[1] != nil)
        let left = t.assign([standing(x: 0.4)], time: 0.03)
        #expect(left[0] != nil && left[1] == nil)
        // Amikor a másik is beáll, a bal–jobb sorrend dönt, akkor is, ha az első középről indult.
        _ = t.assign([standing(x: 0.95)], time: 0.06)
        let both = t.assign([standing(x: 0.95), standing(x: 1.5)], time: 0.1)
        #expect(both[0]?.center?.x == 0.95 && both[1]?.center?.x == 1.5)
    }

    @Test func ignoresSmallFiguresInTheBackground() {
        var t = PlayerTracker(playerCount: 1)
        #expect(t.assign([standing(x: 0.2, scale: 0.35), standing(x: 1)], time: 0)[0]?.center?.x == 1)
    }

    @Test func lonePlayerIsFoundAgainAnywhere() {
        var t = PlayerTracker(playerCount: 1)
        _ = t.assign([standing(x: 0.3)], time: 0)
        #expect(t.assign([standing(x: 1.5)], time: 5)[0] != nil)
    }
}

@Suite struct MusicTests {
    @Test(arguments: [
        "https://www.youtube.com/watch?v=GBlqIcME5xQ", "https://youtu.be/GBlqIcME5xQ?si=abc", "youtu.be/GBlqIcME5xQ",
        "https://www.youtube.com/shorts/GBlqIcME5xQ", "https://m.youtube.com/watch?list=PL1&v=GBlqIcME5xQ&t=4s",
        "  https://music.youtube.com/watch?v=GBlqIcME5xQ\n", "https://www.youtube.com/live/GBlqIcME5xQ",
    ])
    func readsYouTubeLinks(link: String) { #expect(YouTubeLink.videoID(from: link) == "GBlqIcME5xQ") }

    @Test(arguments: ["", "hello", "https://example.com/watch?v=GBlqIcME5xQ", "https://notyoutube.com/watch?v=GBlqIcME5xQ",
                      "https://www.youtube.com/watch?v=short", "https://www.youtube.com/playlist?list=PL1", "https://youtu.be/GBlqIcME5x'"])
    func rejectsOtherText(link: String) { #expect(YouTubeLink.videoID(from: link) == nil) }

    @Test func clockSmoothsJitter() throws {
        var c = SongClock()
        for i in 0..<20 { c.add(host: 100 + Double(i) * 0.1, song: 5 + Double(i) * 0.1 + (i % 2 == 0 ? 0.02 : -0.02), playing: true) }
        #expect(c.isRunning)
        #expect(abs(try #require(c.time(atHost: 102)) - 7) < 0.025)
    }

    @Test func clockStopsWhileBufferingAndResumes() throws {
        var c = SongClock()
        for i in 0..<20 { c.add(host: Double(i) * 0.1, song: Double(i) * 0.1, playing: true) }
        for i in 20..<40 { c.add(host: Double(i) * 0.1, song: 2, playing: true) }
        #expect(!c.isRunning)
        #expect(c.time(atHost: 10) == 2)
        for i in 40..<60 { c.add(host: Double(i) * 0.1, song: Double(i) * 0.1 - 2, playing: true) }
        #expect(c.isRunning)
        #expect(abs(try #require(c.time(atHost: 6)) - 4) < 0.02)
    }

    @Test func clockFollowsSeekAndPause() throws {
        var c = SongClock()
        for i in 0..<20 { c.add(host: Double(i) * 0.1, song: Double(i) * 0.1, playing: true) }
        for i in 20..<30 { c.add(host: Double(i) * 0.1, song: 50 + Double(i) * 0.1, playing: true) }
        #expect(abs(try #require(c.time(atHost: 3)) - 53) < 0.02)
        c.add(host: 3, song: 53, playing: false)
        #expect(!c.isRunning && c.time(atHost: 9) == 53)
    }

    @Test func emptyClockHasNoTime() { #expect(SongClock().time(atHost: 1) == nil) }

    @Test func listeningBufferJoinsAdjacentAndRestartsOnGap() {
        var b = ListeningBuffer(sampleRate: 1000, capacity: 10)
        b.append([Float](repeating: 1, count: 500), hostTime: 5)
        b.append([Float](repeating: 1, count: 500), hostTime: 5.501)
        #expect(b.duration == 1 && b.startHost == 5)
        b.append([Float](repeating: 1, count: 500), hostTime: 9)
        #expect(b.duration == 0.5 && b.startHost == 9)
    }

    @Test func listeningBufferKeepsOnlyTheMostRecentPart() {
        var b = ListeningBuffer(sampleRate: 1000, capacity: 2)
        for i in 0..<10 { b.append([Float](repeating: Float(i), count: 500), hostTime: Double(i) * 0.5) }
        #expect(b.duration <= 2 && b.samples.last == 9)
        #expect(abs((b.startHost ?? 0) + b.duration - 5) < 1e-9)
    }
}

@Test func aRovidHangkimaradasNemDobjaElAFelvetelt() {
    var b = ListeningBuffer(sampleRate: 1000, capacity: 10, bridge: 1)
    b.append([Float](repeating: 1, count: 1000), hostTime: 5)
    b.append([Float](repeating: 1, count: 1000), hostTime: 6.2)
    #expect(b.startHost == 5 && b.samples.count == 2200)
    b.append([1], hostTime: 20)
    #expect(b.startHost == 20)
}
