import Testing
@testable import BeatCore

/// 30 FPS-es álló alak a `from`…`to` időközben.
private func stillPoses(_ from: Double, _ to: Double, legs: Bool = true) -> [BodyPose] {
    (Int(from * 30)...Int(to * 30)).map { standing(time: Double($0) / 30, legs: legs) }
}

@Suite struct SkippedEventTests {
    @Test func judgeNamesTheSkippedEvents() {
        let events = [ChartEvent(beat: 2, move: .clap), ChartEvent(beat: 4, move: .squat)]
        var judge = Judge(events: events, difficulty: .normal)
        for i in 0...600 { _ = judge.observe(time: Double(i) / 100, active: nil, grid: BeatGrid(bpm: 60, anchors: [0], confidence: 1)) }
        #expect(judge.skippedEvents == events)
        #expect(judge.skipped == 2)
    }
}

@Suite struct CalibrationCollectorTests {
    @Test func needsAboutOneAndAHalfSecondsOfStandingStill() {
        var c = CalibrationCollector()
        var doneAt: Double?
        for pose in stillPoses(0, 3) where c.add(pose) != nil { doneAt = pose.time; break }
        #expect(doneAt.map { $0 >= 1.45 && $0 <= 1.65 } == true)
        #expect(c.progress == 1)
    }

    @Test func movingKeepsItWaitingThenStandingSucceeds() {
        var c = CalibrationCollector()
        for i in 0..<90 {
            #expect(c.add(standing(x: Double(i) * 0.02, time: Double(i) / 30)) == nil)
            #expect(c.progress < 0.8)
        }
        let done = (90..<150).contains { c.add(standing(x: 1.78, time: Double($0) / 30)) != nil }
        #expect(done)
    }

    @Test func leavingThePictureStartsOver() {
        var c = CalibrationCollector()
        for pose in stillPoses(0, 1) { _ = c.add(pose) }
        #expect(c.add(standing(time: 3)) == nil)
        #expect(c.progress < 0.1)
    }

    @Test func slowCameraStillCalibrates() {
        var c = CalibrationCollector()
        let done = (0..<40).contains { c.add(standing(time: Double($0) / 10)) != nil }
        #expect(done)
    }
}

@Suite struct TimingTests {
    @Test func countdownGoesThreeTwoOneAndFreezesWhilePaused() {
        var c = Countdown(start: 10)
        #expect(c.number(at: 10) == 3 && c.sceneTime(at: 10) == -3)
        #expect(c.number(at: 11.01) == 2)
        c.setPaused(true, at: 11.5)
        #expect(c.number(at: 30) == 2 && c.sceneTime(at: 30) == -1.5)
        c.setPaused(false, at: 30)
        #expect(c.number(at: 30.6) == 1 && !c.isOver(at: 31.4))
        #expect(c.isOver(at: 31.5))
        #expect(c.sceneTime(at: 40) == 0)
    }

    @Test func sceneTimeNeverJittersBackwards() {
        var t = SceneTime(-3)
        #expect(t.update(1, host: 0, isFlowing: false) == 1)
        #expect(t.update(0.9, host: 0.1, isFlowing: false) == 1)
        #expect(t.update(nil, host: 0.2, isFlowing: false) == 1)
        #expect(t.update(1.1, host: 0.3, isFlowing: false) == 1.1)
        #expect(t.update(0, host: 0.4, isFlowing: true) == 0, "nagy ugrás: tekerés")
    }

    /// A lejátszó ideje zajos és lépcsős, a kép mégis egyenletesen halad, és nem marad le.
    @Test func thePictureFlowsEvenlyOverANoisyClock() {
        var t = SceneTime(0), last = 0.0, slowest = 9.0, fastest = 0.0
        for i in 0..<1200 {
            let host = Double(i) / 60, noise = [0.03, -0.02, 0.01, -0.03][(i / 6) % 4] + (host > 5 ? 0.12 : 0)
            let value = t.update(host + noise, host: host, isFlowing: true)
            if i > 60 { slowest = min(slowest, (value - last) * 60); fastest = max(fastest, (value - last) * 60) }
            last = value
        }
        #expect(slowest > 0.9 && fastest < 1.1)
        #expect(abs(last - 1199.0 / 60 - 0.12) < 0.03)
    }

    @Test func monitorWaitsWhileTheClockStalls() {
        var m = MusicMonitor(start: 0)
        #expect(m.update(host: 0.3, running: false, time: 0, duration: 100, ended: false) == .starting)
        #expect(m.update(host: 0.6, running: false, time: 0, duration: 100, ended: false) == .waiting)
        #expect(m.update(host: 20, running: true, time: 0.2, duration: 100, ended: false) == .running)
        #expect(m.update(host: 20.4, running: false, time: 0.6, duration: 100, ended: false) == .starting)
        #expect(m.update(host: 21, running: false, time: 0.6, duration: 100, ended: false) == .waiting)
        m.restartPatience(at: 30)
        #expect(m.update(host: 30.1, running: false, time: 0.6, duration: 100, ended: false) == .starting)
    }

    @Test func monitorFinishesOnlyAfterTheMusicStarted() {
        var m = MusicMonitor(start: 0)
        #expect(m.update(host: 0.1, running: false, time: 100, duration: 100, ended: true) != .finished, "elavult állapot")
        _ = m.update(host: 1, running: true, time: 0.5, duration: 100, ended: false)
        #expect(m.update(host: 2, running: true, time: 100.1, duration: 100, ended: false) == .finished)
        #expect(m.update(host: 2, running: false, time: 40, duration: 100, ended: true) == .finished)
        #expect(m.update(host: 2, running: true, time: 500, duration: 0, ended: false) == .running)
    }
}

@Suite struct PlayerRoundTests {
    let grid = BeatGrid(bpm: 60, anchors: [0], confidence: 1)

    func calibrated(legs: Bool = true) -> PlayerRound {
        var round = PlayerRound(difficulty: .normal)
        for pose in stillPoses(0, 2, legs: legs) { round.see(pose, time: pose.time) }
        return round
    }

    @Test func calibratesFromWhatItSees() {
        let round = calibrated(legs: false)
        #expect(round.isCalibrated && round.calibrationProgress == 1 && !round.legsVisible)
        #expect(round.allowedMoves(jumping: true) == Set(Move.allCases.filter { !$0.needsLegs }))
        #expect(!calibrated().allowedMoves(jumping: false).contains(.jump))
        #expect(calibrated().allowedMoves(jumping: true).contains(.jump))
    }

    @Test func shortDetectionDropKeepsThePlayerVisible() {
        var round = calibrated()
        round.see(nil, time: 2.1)
        #expect(round.pose(at: 2.1) != nil)
        #expect(round.pose(at: 3) == nil)
    }

    @Test func fallbackUsesTheLatestPose() {
        var round = PlayerRound(difficulty: .kids)
        round.see(standing(time: 1), time: 1)
        round.useFallbackCalibration(at: 1.2)
        #expect(round.isCalibrated && round.legsVisible)
    }

    @Test func unseenPlayerIsNotScoredButGetsAnUpperBodyChart() {
        var round = PlayerRound(difficulty: .normal)
        round.useFallbackCalibration(at: 1)
        #expect(!round.isCalibrated)
        round.newChart(grid: grid, duration: 40, seed: 3, jumping: true)
        #expect(!round.track.items.isEmpty && round.track.items.allSatisfy { !$0.move.needsLegs })
        for i in 0..<400 { _ = round.play(pose: standing(time: Double(i) / 10), songTime: Double(i) / 10, grid: grid) }
        #expect(round.judge.score == 0 && round.judge.counts.isEmpty)
        #expect(round.track.items.allSatisfy { $0.outcome == .skipped })
        #expect(round.track.nextMove == nil)
    }

    @Test func outcomesFollowTheJudge() throws {
        var round = calibrated()
        round.newChart(grid: grid, duration: 40, seed: 3, jumping: true)
        let first = try #require(round.track.items.first)
        #expect(round.track.nextMove == first.move)
        let revision = round.track.revision
        var results: [Judgement] = []
        for i in 0..<Int((first.time + 1.5) * 30) {
            let t = Double(i) / 30
            results += round.play(pose: standing(time: t), songTime: t, grid: grid)
        }
        #expect(results.first?.grade == .miss)
        #expect(round.track.items[0].outcome == .judged(.miss))
        #expect(round.track.revision > revision)
    }

    @Test func retimingMovesEventsAndKeepsOutcomes() {
        var round = calibrated()
        round.newChart(grid: grid, duration: 40, seed: 3, jumping: true)
        let before = round.track.items
        round.retime(BeatGrid(bpm: 60, anchors: [0.1], confidence: 1))
        #expect(zip(before, round.track.items).allSatisfy { abs($1.time - $0.time - 0.1) < 1e-9 && $0.id == $1.id })
    }

    @Test func newChartStartsAFreshRound() {
        var round = calibrated()
        round.newChart(grid: grid, duration: 40, seed: 3, jumping: true)
        for i in 0..<400 { _ = round.play(pose: nil, songTime: Double(i) / 10, grid: grid) }
        round.newChart(grid: grid, duration: 40, seed: 3, jumping: true)
        #expect(round.judge.skipped == 0 && round.track.items.allSatisfy { $0.outcome == .upcoming } && round.isCalibrated)
    }
}
