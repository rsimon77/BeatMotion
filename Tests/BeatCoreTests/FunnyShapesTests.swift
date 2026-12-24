import Testing
@testable import BeatCore

private let grid = BeatGrid(bpm: 128, anchors: [0.4], confidence: 1)

private func events(_ difficulty: Difficulty = .normal, seed: UInt64, play: UInt64 = 0, warmUpEnd: Double? = nil,
                    keeping kept: [ChartEvent] = [], from: Double? = nil) -> [ChartEvent] {
    Chart.generate(grid: grid, duration: 180, difficulty: difficulty, allowed: Set(Move.allCases), seed: seed, play: play,
                   warmUpEnd: warmUpEnd, keeping: kept, from: from).events
}

private func funny(_ events: [ChartEvent]) -> [Int] { events.indices.filter { events[$0].isFunny } }
private func gaps(_ events: [ChartEvent]) -> [Int] { zip(funny(events), funny(events).dropFirst()).map { $1 - $0 } }

@Suite struct FunnyShapeSelectionTests {
    @Test(arguments: Difficulty.allCases) func aboutEveryTenthAndNeverCloseTogether(difficulty: Difficulty) {
        var all = 0, chosen = 0, distances: Set<Int> = []
        for seed in 0..<50 as Range<UInt64> {
            let e = events(difficulty, seed: seed)
            all += e.count
            chosen += funny(e).count
            distances.formUnion(gaps(e))
            #expect(gaps(e).allSatisfy { (5...15).contains($0) }, "\(seed): \(gaps(e))")
        }
        #expect((8.5...11.5).contains(Double(all) / Double(chosen)), "\(Double(all) / Double(chosen))")
        #expect(distances.count > 6, "meglepetés legyen: \(distances)")
    }

    @Test func noneDuringTheWarmUp() {
        let end = Chart.firstBeat(grid: grid, from: nil) + Chart.warmUpBeats
        for seed in 0..<50 as Range<UInt64> {
            let e = events(seed: seed, warmUpEnd: end)
            #expect(e.allSatisfy { !$0.isFunny || $0.beat >= end })
            #expect(!funny(e).isEmpty)
        }
    }

    @Test func sameSongAndPlayGiveTheSameOnesAndAnotherPlayDoesNot() {
        #expect(events(seed: 3, play: 1) == events(seed: 3, play: 1))
        #expect((0..<10 as Range<UInt64>).contains { funny(events(seed: 3, play: $0)) != funny(events(seed: 3)) })
    }

    @Test func markingOnlySetsTheFlag() {
        let plain = (0..<200).map { ChartEvent(beat: Double($0), move: $0 % 2 == 0 ? .clap : .hop) }
        var marked = plain
        FunnyShapes.mark(&marked, from: 0, warmUpEnd: nil, seed: 5, play: 0)
        #expect(marked.map(\.beat) == plain.map(\.beat) && marked.map(\.move) == plain.map(\.move))
        #expect(!funny(marked).isEmpty)
    }

    /// Fokozat- és zenerészváltáskor a megtartott mozdulatok nem változnak, és a határon sem sűrűsödnek.
    @Test func renewingKeepsTheSpacingAndTheRate() {
        var all = 0, chosen = 0
        for seed in 0..<30 as Range<UInt64> {
            var e = events(seed: seed)
            for kept in stride(from: 3, to: 120, by: 3) where kept < e.count {
                let old = Array(e[..<kept])
                e = events(seed: seed, play: UInt64(kept), keeping: old, from: grid.time(atBeat: e[kept].beat))
                #expect(Array(e[..<kept]) == old)
                #expect(gaps(e).allSatisfy { (5...15).contains($0) }, "\(seed) \(kept): \(gaps(e))")
            }
            all += e.count
            chosen += funny(e).count
        }
        #expect((8.5...11.5).contains(Double(all) / Double(chosen)), "\(Double(all) / Double(chosen))")
    }
}

@Suite struct FunnyShapeScoringTests {
    private let slow = BeatGrid(bpm: 60, anchors: [0], confidence: 1)

    /// Egy tappantás a 2., 4., 6.… másodpercre; `hit` mondja meg, melyiket táncolja el.
    private func play(_ funny: [Bool], hit: (Int) -> Bool) -> (Judge, [Judgement]) {
        let events = funny.indices.map { ChartEvent(beat: Double(2 * $0 + 2), move: .clap, isFunny: funny[$0]) }
        var judge = Judge(events: events, difficulty: .normal), results: [Judgement] = []
        for i in 0..<(30 * (2 * funny.count + 3)) {
            let t = Double(i) / 30
            let dancing = funny.indices.contains { hit($0) && abs(t - Double(2 * $0 + 2)) < 0.05 }
            results += judge.observe(time: t, active: dancing ? [.clap] : [], grid: slow)
        }
        return (judge, results)
    }

    @Test func hittingAFunnyOneAddsAFlatBonus() {
        let (judge, results) = play(Array(repeating: false, count: 10) + [true]) { _ in true }
        #expect(Judge.funnyBonus == 500)
        #expect(results.map(\.bonus) == Array(repeating: 0, count: 10) + [500])
        // a 10-es sorozat szorzója a bónuszra nem vonatkozik
        #expect(results.last?.points == 1200 + 500)
        #expect(judge.score == results.map(\.points).reduce(0, +))
    }

    @Test func missingAFunnyOneCostsNothingExtra() {
        let (judge, results) = play([false, true]) { $0 == 0 }
        #expect(results.map(\.grade) == [.perfect, .miss])
        #expect(results.map(\.bonus) == [0, 0] && results.last?.points == 0 && judge.score == 1000)
    }

    @Test func aSkippedFunnyOneCostsNothing() {
        var judge = Judge(events: [ChartEvent(beat: 2, move: .clap, isFunny: true)], difficulty: .normal)
        for i in 0..<150 { _ = judge.observe(time: Double(i) / 30, active: nil, grid: slow) }
        #expect(judge.skipped == 1 && judge.score == 0)
    }

    @Test func theBonusIsCheeredInHungarian() {
        #expect(Praise.funny(count: 0) == "Vicces!")
        #expect(Praise.funny(count: 1) != Praise.funny(count: 2))
    }
}
