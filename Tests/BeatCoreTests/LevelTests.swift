import Foundation
import Testing
@testable import BeatCore

@Suite struct StrongBeatTests {
    /// Az akadályok négyes ütemrácsra esnek: ritkán az ütem elejére, sűrűbben a felére, csak a legsűrűbb pályán máshová.
    @Test(arguments: Difficulty.allCases, [96.0, 128, 140]) func obstaclesLandOnTheStrongBeats(d: Difficulty, bpm: Double) {
        let grid = BeatGrid(bpm: bpm, anchors: [0.4], confidence: 1)
        for seed in 0..<10 as Range<UInt64> {
            let beats = Chart.generate(grid: grid, duration: 180, difficulty: d, allowed: Set(Move.allCases), seed: seed).events.map(\.beat)
            #expect(beats.allSatisfy { $0 == $0.rounded() }, "mindig egész ütésre")
            let strong = beats.filter { $0.truncatingRemainder(dividingBy: 4) == 0 }.count
            let half = beats.filter { $0.truncatingRemainder(dividingBy: 2) == 0 }.count
            if d == .kids, bpm >= 120 { #expect(strong == beats.count) }
            if d != .normal { #expect(half == beats.count) }
        }
    }

    @Test func aNewTempoContinuesOnAStrongBeat() {
        let grid = BeatGrid(bpm: 128, anchors: [0.4], confidence: 1)
        let events = Chart.generate(grid: grid, duration: 180, difficulty: .kids, allowed: Set(Move.allCases), seed: 3, from: 41.3).events
        #expect(events[0].beat.truncatingRemainder(dividingBy: 4) == 0 && grid.time(atBeat: events[0].beat) >= 41.3)
    }

    @Test func theDanceStartsAfterASkippedIntro() {
        let grid = BeatGrid(bpm: 128, anchors: [98.2], confidence: 1)
        let events = Chart.generate(grid: grid, duration: 180, difficulty: .kids, allowed: Set(Move.allCases), seed: 3, from: 98 + Chart.leadIn).events
        #expect(grid.time(atBeat: events[0].beat) >= 102 && grid.time(atBeat: events[0].beat) < 105)
    }
}

@Suite struct LevelTests {
    @Test func theThreeLevelsFollowEachOther() {
        #expect(Difficulty.allCases.map(\.level) == [1, 2, 3])
        #expect(Difficulty.kids.next == .easy && Difficulty.easy.next == .normal && Difficulty.normal.next == nil)
    }

    @Test func aLevelIsDoneWhenMostMovesSucceed() {
        var goal = LevelGoal()
        for _ in 0..<(LevelGoal.needed - 1) { goal.add(.good) }
        #expect(!goal.isReached && goal.progress < 1)
        goal.add(.miss)
        #expect(!goal.isReached)
        goal.add(.perfect)
        #expect(goal.isReached && goal.progress == 1)
    }

    @Test func tooManyMistakesDoNotFulfilALevel() {
        var goal = LevelGoal()
        for i in 0..<200 { goal.add(i % 2 == 0 ? .perfect : .miss) }
        #expect(!goal.isReached)
        // de a régi hibák nem számítanak örökké
        for _ in 0..<LevelGoal.needed { goal.add(.ok) }
        #expect(goal.isReached)
    }

    private func round(_ d: Difficulty = .kids, grid: BeatGrid) -> PlayerRound {
        var round = PlayerRound(difficulty: d)
        for i in 0...60 { round.see(standing(time: Double(i) / 30), time: Double(i) / 30) }
        round.newChart(grid: grid, duration: 300, seed: 11, jumping: true)
        return round
    }

    @Test func theNextLevelIsDenserAndKeepsWhatIsAlreadyVisible() {
        let grid = BeatGrid(bpm: 128, anchors: [0.4], confidence: 1)
        var r = round(grid: grid)
        let before = r.track.items
        r.levelUp(to: .easy, now: 60, grid: grid, duration: 300, seed: 11, jumping: true)
        let edge = grid.beat(at: 60) + Road.previewBeats
        #expect(r.difficulty == .easy)
        #expect(r.track.items.filter { $0.beat < edge }.map(\.move) == before.filter { $0.beat < edge }.map(\.move))
        func density(_ items: [EventTrack.Item]) -> Int { items.filter { $0.time > 80 && $0.time < 280 }.count }
        #expect(Double(density(r.track.items)) > 1.25 * Double(density(before)))
    }

    @Test func restartingBeginsAtTheChosenLevelAgain() {
        let grid = BeatGrid(bpm: 128, anchors: [0.4], confidence: 1)
        var r = round(grid: grid)
        r.levelUp(to: .easy, now: 60, grid: grid, duration: 300, seed: 11, jumping: true)
        r.newChart(grid: grid, duration: 300, seed: 11, jumping: true)
        #expect(r.difficulty == .kids)
    }

    /// Aki jól táncol, a zene közben mindhárom fokozaton végigmegy; aki nem mozdul, az elsőn marad.
    @Test func dancingWellClimbsAllLevels() {
        let grid = BeatGrid(bpm: 128, anchors: [0.4], confidence: 1)
        for dances in [true, false] {
            var goal = LevelGoal(), r = round(grid: grid), reached = [r.difficulty]
            for item in 0..<400 {
                guard item < r.track.items.count, r.track.items[item].time < 290 else { break }
                let time = r.track.items[item].time
                goal.add(dances ? .good : .miss)
                if goal.isReached, let next = r.difficulty.next {
                    r.levelUp(to: next, now: time, grid: grid, duration: 300, seed: 11, jumping: true)
                    goal = LevelGoal(); reached.append(next)
                }
            }
            #expect(reached == (dances ? [.kids, .easy, .normal] : [.kids]))
        }
    }

    /// A már látható akadályokra még a régi, megengedőbb időablak érvényes.
    @Test func theStricterTimingStartsOnlyWithTheNewObstacles() {
        let grid = BeatGrid(bpm: 60, anchors: [0], confidence: 1)
        var j = Judge(events: [ChartEvent(beat: 2, move: .clap), ChartEvent(beat: 6, move: .jump)], difficulty: .kids)
        j.change(to: .easy, fromBeat: 5)
        var grades: [Grade] = []
        for i in 0..<240 {
            let t = Double(i) / 30
            let active: Set<Move> = t >= 2.1 && t < 2.4 ? [.clap] : t >= 6.1 && t < 6.4 ? [.jump] : []
            grades += j.observe(time: t, active: active, grid: grid).map(\.grade)
        }
        #expect(grades == [.perfect, .great])
    }
}

@Suite struct FastRoadTests {
    @Test func theRoadRushesWithTheMusic() {
        // 128 BPM-en legalább 10 m/s, és minden akadály két ütemmel előbb feltűnik
        let speed = (Road.travel(atBeat: 128) - Road.travel(atBeat: 0)) / 60
        #expect(speed >= 10)
        #expect(Road.previewBeats == 8)
    }
}

@Suite struct LoudnessTests {
    @Test func followsTheMusicWhateverTheVolume() {
        for volume: Float in [0.02, 0.6] {
            var m = LoudnessMeter()
            for _ in 0..<200 { m.add(rms: volume, seconds: 0.01) }
            #expect(m.level > 0.9)
            for _ in 0..<100 { m.add(rms: volume * 0.1, seconds: 0.01) }
            #expect(m.level < 0.3, "az elhalkulás látszik")
        }
    }

    @Test func silenceIsZeroAndNothingJumps() {
        var m = LoudnessMeter()
        for _ in 0..<100 { m.add(rms: 0, seconds: 0.01) }
        #expect(m.level == 0)
        var last = m.level
        for i in 0..<400 {
            m.add(rms: i % 20 < 10 ? 0.5 : 0, seconds: 0.01)
            #expect(abs(m.level - last) < 0.2, "nem villog")
            last = m.level
        }
    }
}

@Suite struct LinkStartTests {
    @Test(arguments: [("https://www.youtube.com/watch?v=Z4qkXe9NXXQ&t=98s", 98.0), ("https://youtu.be/Z4qkXe9NXXQ?t=98", 98),
                      ("https://www.youtube.com/watch?v=Z4qkXe9NXXQ&t=1m38s", 98), ("youtube.com/watch?v=Z4qkXe9NXXQ&start=5", 5),
                      ("https://youtu.be/Z4qkXe9NXXQ?t=1h0m2s", 3602)])
    func readsTheStart(link: String, start: Double) { #expect(YouTubeLink.start(from: link) == start) }

    @Test(arguments: ["https://youtu.be/Z4qkXe9NXXQ", "https://youtu.be/Z4qkXe9NXXQ?t=", "https://youtu.be/Z4qkXe9NXXQ?t=abc",
                      "https://youtu.be/Z4qkXe9NXXQ?t=-4", "https://youtu.be/Z4qkXe9NXXQ?t=0", ""])
    func noStartMeansFromTheBeginning(link: String) { #expect(YouTubeLink.start(from: link) == nil) }
}

@Suite struct LevelWorldTests {
    @Test func everyNewLevelOpensANewWorldBehindTheVeil() {
        var last = WorldTour.leg(atBeat: 0, levels: [40, 90.5])
        for i in 1...1200 {
            let leg = WorldTour.leg(atBeat: Double(i) / 10, levels: [40, 90.5])
            #expect(abs(leg.veil - last.veil) < 0.2)
            if leg.index != last.index { #expect(leg.veil > 0.9 && last.veil > 0.85) }
            last = leg
        }
        #expect(WorldTour.leg(atBeat: 38, levels: [40, 90.5]).index == 0)
        #expect(WorldTour.leg(atBeat: 60, levels: [40, 90.5]).index == 1)
        #expect(WorldTour.leg(atBeat: 100, levels: [40, 90.5]).index == 2)
    }
}
