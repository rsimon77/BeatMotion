import Foundation
import Testing
@testable import BeatCore

/// A dobok mintája élőben: melyik fél ütésen szól a lábdob és a pergő, és ezt követik a mozdulatok.
@Suite struct AccentFollowerTests {
    enum Drum { case kick, snare, hat }
    typealias Pattern = [(beat: Double, drum: Drum)]

    static let fourOnTheFloor: Pattern = [(0, .kick), (1, .kick), (2, .kick), (3, .kick)]
    static let backbeat: Pattern = [(0, .kick), (1, .snare), (2, .kick), (3, .snare)]
    static let halfTime: Pattern = [(0, .kick), (2, .snare)]
    static let syncopated: Pattern = [(0, .kick), (1, .snare), (1.5, .kick), (2.5, .kick), (3, .snare)]
    static let hats: Pattern = (0..<8).map { (Double($0) / 2, .hat) }

    /// Szintetikus dobok halk szőnyegen, az ütések ±`jitter` mp-et csúsznak.
    static func drums(_ pattern: Pattern, bars: Int, bpm: Double, first: Double = 0.5, jitter: Double = 0.015) -> [Float] {
        let rate = 22050.0, beat = 60 / bpm
        var random = SplitMix64(seed: 5)
        func noise() -> Float { Float(random.next() >> 40) / Float(1 << 23) - 1 }
        var out = (0..<Int((first + Double(4 * bars) * beat) * rate)).map { i in
            let t = Double(i) / rate
            return 0.03 * Float(sin(2 * .pi * 220 * t) + sin(2 * .pi * 330 * t))
        }
        for bar in 0..<bars {
            for hit in pattern {
                let shift = (Double(random.next() % 1000) / 500 - 1) * jitter
                let start = Int((first + (Double(4 * bar) + hit.beat) * beat + shift) * rate)
                var previous: Float = 0
                for i in 0..<Int(0.15 * rate) where start + i >= 0 && start + i < out.count {
                    let t = Double(i) / rate, white = noise()
                    switch hit.drum {
                    case .kick: out[start + i] += 0.8 * Float(exp(-t / 0.08) * sin(2 * .pi * 55 * t))
                    case .snare: out[start + i] += Float(exp(-t / 0.05)) * (0.4 * white + 0.15 * Float(sin(2 * .pi * 190 * t)))
                    case .hat: out[start + i] += 0.15 * Float(exp(-t / 0.015)) * (white - previous)
                    }
                    previous = white
                }
            }
        }
        return out
    }

    /// A játék módjára: a hang darabonként megy a `SectionFollower`-be, az ütések onnan a mintakövetőbe.
    static func listen(_ x: [Float], grid: BeatGrid, sections: inout SectionFollower, accents: inout AccentFollower,
                       from: Double = 0, chunk: Double = 0.2) {
        let n = Int(chunk * 22050)
        for start in stride(from: 0, to: x.count, by: n) {
            sections.add(Array(x[start..<min(start + n, x.count)]), at: from + Double(start) / 22050)
            accents.add(sections.takeHits(), grid: grid)
        }
    }

    static func accents(of pattern: Pattern, bars: Int = 8, bpm: Double = 120) -> Accents? {
        let grid = BeatGrid(bpm: bpm, anchors: [0.5], confidence: 1)
        var sections = SectionFollower(sampleRate: 22050), follower = AccentFollower()
        listen(drums(pattern, bars: bars, bpm: bpm), grid: grid, sections: &sections, accents: &follower)
        return follower.accents
    }

    /// Pontosan a felsorolt fél ütéseken erős, máshol gyenge.
    func expect(_ values: [Double], strongAt slots: Set<Int>, _ label: String, sourceLocation: SourceLocation = #_sourceLocation) {
        for (i, value) in values.enumerated() {
            #expect(slots.contains(i) ? value > 0.7 : value < 0.25, "\(label) \(i): \(values)", sourceLocation: sourceLocation)
        }
    }

    @Test(arguments: [90.0, 120, 150]) func hearsFourOnTheFloor(bpm: Double) throws {
        let a = try #require(Self.accents(of: Self.fourOnTheFloor, bpm: bpm))
        expect(a.low, strongAt: [0, 2, 4, 6], "mély")
        expect(a.high, strongAt: [], "magas")
    }

    @Test(arguments: [90.0, 120, 150]) func tellsKickFromSnare(bpm: Double) throws {
        let a = try #require(Self.accents(of: Self.backbeat, bpm: bpm))
        expect(a.low, strongAt: [0, 4], "mély")
        expect(a.high, strongAt: [2, 6], "magas")
    }

    @Test func hearsHalfTime() throws {
        let a = try #require(Self.accents(of: Self.halfTime))
        expect(a.low, strongAt: [0], "mély")
        expect(a.high, strongAt: [4], "magas")
    }

    @Test func hearsSyncopation() throws {
        let a = try #require(Self.accents(of: Self.syncopated))
        expect(a.low, strongAt: [0, 3, 5], "mély")
        expect(a.high, strongAt: [2, 6], "magas")
    }

    @Test func hatsDoNotHideTheKick() throws {
        let a = try #require(Self.accents(of: Self.fourOnTheFloor + Self.hats))
        expect(a.low, strongAt: [0, 2, 4, 6], "mély")
        #expect(a.high.allSatisfy { $0 > 0.7 }, "\(a.high)")
    }

    @Test func needsAboutFourBars() {
        #expect(Self.accents(of: Self.backbeat, bars: 3) == nil)
        #expect(Self.accents(of: Self.backbeat, bars: 6) != nil)
    }

    @Test func forgetsTheOldPatternInAFewBars() throws {
        let grid = BeatGrid(bpm: 120, anchors: [0.5], confidence: 1)
        var sections = SectionFollower(sampleRate: 22050), follower = AccentFollower()
        Self.listen(Self.drums(Self.fourOnTheFloor, bars: 8, bpm: 120), grid: grid, sections: &sections, accents: &follower)
        Self.listen(Self.drums(Self.halfTime, bars: 12, bpm: 120, first: 0), grid: grid, sections: &sections,
                    accents: &follower, from: 16.5)
        let a = try #require(follower.accents)
        expect(a.low, strongAt: [0], "mély")
        expect(a.high, strongAt: [4], "magas")
    }

    static let period = 0.5
    static let grid = BeatGrid(bpm: 120, anchors: [0], confidence: 1)
    /// Kézzel gyártott ütések: ütemenként a felsorolt ütéseken.
    static func hits(bars: Range<Int>, low: [Double] = [0, 2], high: [Double] = [1, 3]) -> [SectionFollower.Hit] {
        bars.flatMap { bar in
            (low.map { (Double($0), true) } + high.map { (Double($0), false) }).sorted { $0.0 < $1.0 }.map {
                SectionFollower.Hit(time: (Double(4 * bar) + $0.0) * period, isLow: $0.1, isHigh: !$0.1)
            }
        }
    }

    @Test func batchingAndLatenessDoNotMatter() {
        var one = AccentFollower(), many = AccentFollower()
        one.add(Self.hits(bars: 0..<10), grid: Self.grid)
        for hit in Self.hits(bars: 0..<10) { many.add([hit], grid: Self.grid) }
        #expect(one.accents != nil && one.accents == many.accents)
        // egy rég lezárt ütemből későn érkező ütés nem számít
        let before = many.accents
        many.add([SectionFollower.Hit(time: 33 * Self.period + 0.001, isLow: true, isHigh: true)], grid: Self.grid)
        #expect(many.accents == before)
    }

    @Test func silenceChangesNothing() {
        var f = AccentFollower()
        f.add(Self.hits(bars: 0..<8), grid: Self.grid)
        let before = f.accents
        f.add([], grid: Self.grid)
        f.add(Self.hits(bars: 30..<32), grid: Self.grid)
        #expect(f.accents == before)
    }

    @Test func seekingBackStartsOver() {
        var f = AccentFollower()
        f.add(Self.hits(bars: 0..<20), grid: Self.grid)
        f.add(Self.hits(bars: 2..<3), grid: Self.grid)
        #expect(f.accents == nil)
        f.add(Self.hits(bars: 3..<9), grid: Self.grid)
        #expect(f.accents != nil)
    }

    @Test func aNewTempoOrGridStartsOverButARefinedOneDoesNot() {
        var f = AccentFollower()
        f.add(Self.hits(bars: 0..<8), grid: Self.grid)
        f.add(Self.hits(bars: 8..<9), grid: BeatGrid(bpm: 120.05, anchors: [0.004], confidence: 1))
        #expect(f.accents != nil)
        f.add([], grid: BeatGrid(bpm: 132, anchors: [0], confidence: 1))
        #expect(f.accents == nil)
        f.add(Self.hits(bars: 9..<20), grid: Self.grid)
        // az eddigi ütemek maradnak, de a váltás után már más tempó szól
        f.add([], grid: Self.grid.spliced(with: BeatGrid(bpm: 90, anchors: [41], confidence: 1), from: 41))
        #expect(f.accents == nil)
        f.add(Self.hits(bars: 20..<30), grid: Self.grid)
        f.add([], grid: BeatGrid(bpm: 120, anchors: [0.25], confidence: 1))
        #expect(f.accents == nil, "fél ütéssel elcsúszott rács")
    }

    @Test func aChangeIsPassedOnOnlyWhenClearAndNotTooOften() throws {
        var f = AccentFollower()
        #expect(f.change(from: nil, at: 0) == nil)
        f.add(Self.hits(bars: 0..<8), grid: Self.grid)
        let change = f.change(from: nil, at: 10)
        let first = try #require(change)
        #expect(f.change(from: first, at: 30) == nil, "nincs mit váltani")
        f.add(Self.hits(bars: 8..<20, low: [0], high: [2]), grid: Self.grid)
        #expect(f.change(from: first, at: 17) == nil, "8 mp-en belül nem")
        #expect(f.change(from: first, at: 18) != nil)
    }

    // MARK: - Pálya

    static func accents(low: [Int] = [], high: [Int] = []) -> Accents {
        Accents(low: (0..<8).map { low.contains($0) ? 1 : 0 }, high: (0..<8).map { high.contains($0) ? 1 : 0 })
    }
    static let kit = accents(low: [0, 4], high: [2, 6])
    static let patterns = [kit, accents(low: [0, 2, 4, 6]), accents(low: [0], high: [4]), accents(low: [0, 3, 5], high: [2, 6])]

    func events(_ bpm: Double, _ d: Difficulty, seed: UInt64, _ accents: Accents?, section: MusicSection = .groove) -> [ChartEvent] {
        Chart.generate(grid: BeatGrid(bpm: bpm, anchors: [0.4], confidence: 1), duration: 200, difficulty: d,
                       allowed: Set(Move.allCases), seed: seed, section: section, accents: accents).events
    }
    func slot(_ e: ChartEvent) -> Int { Int((e.beat * 2).rounded()) % 8 }

    /// Közepes fokozaton 128-as tempónál minden második ütés biztos, a többi a hangsúlyos helyekre kerül.
    @Test func extraMovesComeWhereTheDrumsAre() {
        for seed in 0..<10 as Range<UInt64> {
            for (strong, weak) in [(2, 6), (6, 2)] {
                let e = events(128, .easy, seed: seed, Self.accents(high: [strong]))
                let a = e.filter { slot($0) == strong }.count, b = e.filter { slot($0) == weak }.count
                #expect(a > 2 * b, "\(seed): \(a) \(b)")
                #expect(e.count == events(128, .easy, seed: seed, nil).count, "a sűrűség nem változik")
            }
        }
    }

    @Test func slowSongsPutOffBeatsOnTheSyncopation() {
        let e = events(70, .normal, seed: 3, Self.accents(low: [3]), section: .calm)
        let off = e.filter { $0.beat != $0.beat.rounded() }
        #expect(off.count > 10 && off.filter { slot($0) == 3 }.count * 2 > off.count, "\(off.map(slot))")
        #expect(events(128, .normal, seed: 3, Self.accents(low: [3])).allSatisfy { $0.beat == $0.beat.rounded() })
    }

    @Test(arguments: Difficulty.allCases) func legsFollowTheKickAndArmsTheSnare(d: Difficulty) {
        // a saját ütemezésű részeket mérjük: a fokozattól függetlenül mind a négy ütés kap mozdulatot
        func share(_ accents: Accents?) -> (kick: Double, snare: Double) {
            var right = [0.0, 0], all = [0.0, 0]
            for seed in 0..<40 as Range<UInt64> {
                for e in events(100, d, seed: seed, accents, section: .intense) {
                    let i = slot(e) % 4 == 0 ? 0 : 1
                    guard e.move.usesArms != e.move.usesLegs, slot(e) % 2 == 0 else { continue }
                    all[i] += 1
                    if i == 0 ? e.move.usesLegs : e.move.usesArms { right[i] += 1 }
                }
            }
            return (right[0] / max(1, all[0]), right[1] / max(1, all[1]))
        }
        // a kids és a ritkább fokozat csak az 1. és 3. ütésre lép, ott a lábdob és a pergő váltakozását nézzük
        let kit = d == .normal ? Self.kit : Self.accents(low: [0], high: [4])
        func split(_ accents: Accents?) -> Double {
            var legs = [0.0, 0], all = [0.0, 0]
            for seed in 0..<40 as Range<UInt64> {
                for e in events(100, d, seed: seed, accents, section: .intense) where e.move.usesArms != e.move.usesLegs {
                    let s = slot(e)
                    let i = d == .normal ? (s % 4 == 0 ? 0 : 1) : (s == 0 ? 0 : s == 4 ? 1 : -1)
                    guard i >= 0 else { continue }
                    all[i] += 1
                    if e.move.usesLegs { legs[i] += 1 }
                }
            }
            return legs[0] / max(1, all[0]) - legs[1] / max(1, all[1])
        }
        // nehéz fokozaton a sok gyors láb között kevesebb a felcserélhető pár
        #expect(split(kit) > split(nil) + (d == .normal ? 0.02 : 0.1), "\(split(kit)) \(split(nil))")
    }

    @Test func withoutAccentsNothingChanges() {
        for d in Difficulty.allCases { #expect(events(100, d, seed: 2, nil) == events(100, d, seed: 2, Self.accents())) }
    }

    @Test(arguments: Difficulty.allCases, [70.0, 95, 117, 128, 146, 172]) func accentsNeverMakeThePlayerWait(d: Difficulty, bpm: Double) {
        let grid = BeatGrid(bpm: bpm, anchors: [0.4], confidence: 1)
        let limit = [Difficulty.kids: 1.2, .easy: 1.05, .normal: 0.87][d]!
        for (n, accents) in Self.patterns.enumerated() {
            for song in 0..<5 as Range<UInt64> {
                let e = events(bpm, d, seed: song, accents)
                let times = e.map { grid.time(atBeat: $0.beat) }
                #expect(zip(times.dropFirst(), times).allSatisfy { $0 - $1 <= limit }, "\(n) \(song)")
            }
        }
    }

    @Test(arguments: Difficulty.allCases) func theDanceStaysSafeAndVaried(d: Difficulty) {
        for accents in Self.patterns {
            for song in 0..<30 as Range<UInt64> {
                let e = events(128, d, seed: song, accents)
                // az arányok a hosszú akadályokon kívüli részre szólnak
                let m = Chart.generate(grid: BeatGrid(bpm: 128, anchors: [0.4], confidence: 1), duration: 200, difficulty: d,
                                       allowed: Set(Move.allCases), seed: song, accents: accents).freeMoves
                let n = Double(m.count)
                for (a, b) in zip(e, e.dropFirst()) where b.beat - a.beat < 1.5 && a.move.liftedFoot != 0 {
                    #expect(a.move.liftedFoot != b.move.liftedFoot, "\(song): \(a.move), \(b.move)")
                }
                #expect(Set(m).count >= 14, "\(song): \(Set(m).count)")
                #expect(Double(m.filter(\.isStomp).count) / n > 0.2, "\(song) tappantás")
                #expect(Double(m.filter(\.isJump).count) / n > 0.08, "\(song) ugrás")
                #expect(Double(m.filter(\.usesArms).count) / n > 0.2, "\(song) kéz")
                #expect(Double(m.filter(\.usesLegs).count) / n > 0.6, "\(song) láb")
            }
        }
    }

    @Test(arguments: Difficulty.allCases) func aNewPatternLeavesWhatIsVisibleAlone(d: Difficulty) {
        let grid = BeatGrid(bpm: 100, anchors: [0.4], confidence: 1)
        var r = PlayerRound(difficulty: d)
        for i in 0...60 { r.see(standing(time: Double(i) / 30), time: Double(i) / 30) }
        r.newChart(grid: grid, duration: 240, seed: 11, jumping: true)
        let before = r.track.items
        r.follow(accents: Self.kit, now: 60, grid: grid, duration: 240, seed: 11, jumping: true)
        let edge = grid.beat(at: 60) + Road.previewBeats
        #expect(r.track.items.filter { $0.beat < edge } == before.filter { $0.beat < edge })
        #expect(r.track.items != before)
        let times = r.track.items.map(\.time)
        #expect(zip(times.dropFirst(), times).allSatisfy { $0 - $1 < 1.75 })
        let changed = r.track.items
        r.follow(accents: Self.kit, now: 70, grid: grid, duration: 240, seed: 11, jumping: true)
        #expect(r.track.items == changed, "ugyanaz a minta nem rajzol újra")
        r.follow(.intense, now: 80, grid: grid, duration: 240, seed: 11, jumping: true)
        #expect(r.accents == Self.kit)
        r.newChart(grid: grid, duration: 240, seed: 11, jumping: true)
        #expect(r.accents == nil)
    }
}
