import Testing
@testable import BeatCore

/// Bemelegítés a dal elején, utána a mozdulatok a zene éppen szóló részéhez igazodnak.
@Suite struct MusicFlowTests {
    let grid = BeatGrid(bpm: 128, anchors: [0.4], confidence: 1)

    private func round(_ d: Difficulty, warmUp: Bool = true) -> PlayerRound {
        var round = PlayerRound(difficulty: d)
        for i in 0...60 { round.see(standing(time: Double(i) / 30), time: Double(i) / 30) }
        round.newChart(grid: grid, duration: 240, seed: 11, jumping: true, warmUp: warmUp)
        return round
    }
    private func share(_ items: [EventTrack.Item], _ test: (Move) -> Bool) -> Double {
        Double(items.filter { test($0.move) }.count) / Double(max(1, items.count))
    }

    @Test(arguments: Difficulty.allCases) func theDanceBeginsWithAnEasyWarmUp(d: Difficulty) throws {
        let r = round(d), end = try #require(r.warmUpEnd)
        let first = r.track.items[0].beat
        #expect(end - first == Chart.warmUpBeats)
        let warm = r.track.items.filter { $0.beat < end }
        #expect(warm.allSatisfy { !$0.move.isJump && $0.move != .squat && $0.move != .squatUp })
        #expect(share(warm, \.usesLegs) >= 0.5 && share(warm, \.usesArms) >= 0.2)
        #expect(Set(warm.map(\.move)).count >= 5)
        let times = r.track.items.map(\.time)
        #expect(zip(times.dropFirst(), times).allSatisfy { $0 - $1 < 1.2 }, "bemelegítés közben és utána sincs várakozás")
        #expect(r.track.items.contains { $0.beat >= end && $0.move.isJump })
    }

    @Test func withoutAWarmUpTheDanceStartsAtOnce() { #expect(round(.easy, warmUp: false).warmUpEnd == nil) }

    @Test func aTempoChangeDoesNotCutTheWarmUpShort() throws {
        var r = round(.easy)
        let end = try #require(r.warmUpEnd)
        r.continueChart(grid: grid, from: 9, duration: 240, seed: 11, jumping: true)
        #expect(r.track.items.filter { $0.beat < end }.allSatisfy { !$0.move.isJump })
    }

    @Test(arguments: Difficulty.allCases) func theMovesFollowTheMusic(d: Difficulty) {
        var dances: [MusicSection: [EventTrack.Item]] = [:]
        for section in [MusicSection.calm, .intense] {
            var r = round(d)
            let before = r.track.items
            r.follow(section, now: 60, grid: grid, duration: 240, seed: 11, jumping: true)
            let edge = grid.beat(at: 60) + Road.previewBeats
            #expect(r.track.items.filter { $0.beat < edge } == before.filter { $0.beat < edge }, "ami látszik, az marad")
            let times = r.track.items.map(\.time)
            #expect(zip(times.dropFirst(), times).allSatisfy { $0 - $1 < 1.2 }, "váltáskor sincs várakozás")
            // a hosszú akadályok alatt szűkebb a választék, az arányok a többi részre szólnak
            dances[section] = r.track.items.filter { item in
                item.beat > edge + 4 && !r.holds.contains { item.beat >= $0.hold.beat && item.beat < $0.hold.end }
            }
        }
        let calm = dances[.calm]!, intense = dances[.intense]!
        #expect(share(intense, \.isJump) > 1.8 * share(calm, \.isJump))
        #expect(share(calm, \.usesArms) > share(intense, \.usesArms))
        #expect(share(calm, \.usesLegs) > 0.4)
        // nehéz fokozaton a nyugodt rész is minden ütésre ad mozdulatot
        if d == .easy {
            var all: [Int] = []
            for section in [MusicSection.calm, .intense] {
                var r = round(d)
                r.follow(section, now: 60, grid: grid, duration: 240, seed: 11, jumping: true)
                all.append(r.track.items.filter { $0.beat > grid.beat(at: 60) + Road.previewBeats + 4 }.count)
            }
            #expect(Double(all[1]) > 1.1 * Double(all[0]))
        }
    }

    @Test func theSectionSurvivesALevelUpButNotARestart() {
        var r = round(.kids)
        r.follow(.calm, now: 60, grid: grid, duration: 240, seed: 11, jumping: true)
        r.levelUp(to: .easy, now: 80, grid: grid, duration: 240, seed: 11, jumping: true)
        #expect(r.section == .calm)
        r.newChart(grid: grid, duration: 240, seed: 11, jumping: true)
        #expect(r.section == .groove)
    }

    /// Két átvezető ne érjen egymásba.
    @Test func transitionsKeepTheirDistance() {
        #expect(WorldTour.hasRoom(atBeat: 30, levels: []))
        #expect(!WorldTour.hasRoom(atBeat: 60, levels: []) && !WorldTour.hasRoom(atBeat: 70, levels: []))
        #expect(!WorldTour.hasRoom(atBeat: 30, levels: [36]))
        #expect(WorldTour.hasRoom(atBeat: 4, levels: []), "a dal eleje nem világváltás")
    }
}
