import Testing
@testable import BeatCore

private let grid = BeatGrid(bpm: 128, anchors: [0.4], confidence: 1)
private let all = Set(Move.allCases)
private let noLegs = Set(Move.allCases.filter { !$0.needsLegs })
private let seeds = 0..<40 as Range<UInt64>
/// Csendes eleje, csúcspont a 90. mp-től.
private let twoParts = [SectionSpan(start: 0, section: .calm), SectionSpan(start: 90, section: .intense)]
private let sideWalls: Set<HoldKind> = [.wallLeft, .wallRight]
private let walls: Set<HoldKind> = [.wallLeft, .wallRight, .wallBoth]
private let hands: Set<Move> = [.leftHandUp, .rightHandUp, .bothHandsUp, .clap, .clapUp, .punchLeft, .punchRight,
                                .armsOut, .fistsLeft, .fistsRight]

private func chart(_ d: Difficulty, _ seed: UInt64, allowed: Set<Move> = all, section: MusicSection = .groove,
                   sections: [SectionSpan] = [], warmUpEnd: Double? = nil) -> Chart {
    Chart.generate(grid: grid, duration: 180, difficulty: d, allowed: allowed, seed: seed, section: section,
                   warmUpEnd: warmUpEnd, sections: sections)
}
/// Minden fokozat, lábbal és láb nélkül, egy és két zenei résszel.
private func everyChart(_ check: (Chart, UInt64) -> Void) {
    for d in Difficulty.allCases {
        for allowed in [all, noLegs] {
            for sections in [[], twoParts] {
                for seed in seeds { check(chart(d, seed, allowed: allowed, sections: sections, warmUpEnd: 44), seed) }
            }
        }
    }
}
extension Chart {
    /// A hosszú akadályokon kívüli mozdulatok: alattuk csak szűkebb a választék.
    var freeMoves: [Move] { events.filter { e in !holds.contains { e.beat >= $0.beat && e.beat < $0.end } }.map(\.move) }
}
private func events(_ c: Chart, during hold: Hold) -> [ChartEvent] { c.events.filter { $0.beat >= hold.beat && $0.beat < hold.end } }

@Suite struct HoldPlannerTests {
    @Test func sosemJonKetFalUgyanarraAzOldalra() {
        everyChart { c, seed in
            let w = c.holds.filter { walls.contains($0.kind) }
            for (a, b) in zip(w, w.dropFirst()) where sideWalls.contains(a.kind) {
                #expect(b.kind == a.kind.mirrored || b.kind == .wallBoth, "\(seed): \(a.kind) \(b.kind)")
            }
        }
    }

    @Test func aHosszakEsAKoztukLevoSzunetSzabalyos() {
        let lengths: [HoldKind: ClosedRange<Double>] = [.wallLeft: 4...8, .wallRight: 4...8, .wallBoth: 2...4,
                                                        .block: 4...4, .beam: 2...2, .stripLeft: 2...4, .stripRight: 2...4]
        var seen: Set<HoldKind> = []
        everyChart { c, seed in
            #expect(!c.holds.isEmpty)
            for h in c.holds {
                seen.insert(h.kind)
                #expect(lengths[h.kind]!.contains(h.length), "\(seed): \(h)")
                #expect(h.beat.truncatingRemainder(dividingBy: 4) == 0, "\(seed): \(h)")
                #expect(grid.time(atBeat: h.end) <= 177 && grid.time(atBeat: h.beat) >= 4)
            }
            for (a, b) in zip(c.holds, c.holds.dropFirst()) { #expect(b.beat - a.end >= 1, "\(seed): \(a) \(b)") }
        }
        #expect(seen == Set(HoldKind.allCases))
    }

    @Test(arguments: Difficulty.allCases) func aSurusegAZeneReszetKoveti(d: Difficulty) {
        let expected: [MusicSection: ClosedRange<Int>] = [.calm: 1...1, .groove: 1...2, .intense: 2...2]
        for (section, range) in expected {
            var counts: Set<Int> = []
            for seed in seeds {
                for allowed in [all, noLegs] {
                    let c = chart(d, seed, allowed: allowed, section: section)
                    for w in stride(from: 16.0, to: 352, by: 16) {
                        let n = c.holds.count { $0.beat >= w && $0.beat < w + 16 }
                        counts.insert(n)
                        #expect(range.contains(n), "\(seed) \(section) \(w): \(n)")
                    }
                }
            }
            #expect(counts.count == range.count, "\(section): \(counts)")
        }
    }

    @Test func aReszekHataranKezdodikAkadaly() {
        let boundary = (grid.beat(at: 90) / 4).rounded() * 4
        for d in Difficulty.allCases {
            for seed in seeds {
                let c = chart(d, seed, sections: twoParts)
                #expect(c.holds.contains { $0.beat == boundary }, "\(seed)")
                let late = c.holds.count { $0.beat >= 208 && $0.beat < 304 }, early = c.holds.count { $0.beat >= 48 && $0.beat < 144 }
                #expect(early == 6 && late == 12, "\(seed): \(early) \(late)")
            }
        }
    }

    @Test(arguments: Difficulty.allCases) func aMozdulatokIsAReszekhezIgazodnak(d: Difficulty) {
        var calm = 0.0, intense = 0.0
        for seed in seeds {
            let c = chart(d, seed, sections: twoParts)
            func jumpShare(_ range: ClosedRange<Double>) -> Double {
                let part = c.events.filter { e in range.contains(grid.time(atBeat: e.beat)) && !c.holds.contains { e.beat >= $0.beat && e.beat < $0.end } }
                return Double(part.count { $0.move.isJump }) / Double(max(1, part.count))
            }
            calm += jumpShare(20...80)
            intense += jumpShare(100...160)
        }
        #expect(intense > 1.3 * calm, "\(calm) \(intense)")
    }

    @Test func aBemelegitesbenCsakOldalfalVan() {
        everyChart { c, seed in
            let warm = c.holds.filter { $0.beat < 44 }
            #expect(warm.allSatisfy { sideWalls.contains($0.kind) }, "\(seed): \(warm)")
        }
    }

    @Test func falAlattCsakASzabadOldalonVanFeladat() {
        let free: [HoldKind: Set<Move>] = [
            .wallLeft: [.rightHandUp, .bothHandsUp, .clap, .clapUp, .punchRight, .fistsRight, .stompLeft, .stompRight],
            .wallRight: [.leftHandUp, .bothHandsUp, .clap, .clapUp, .punchLeft, .fistsLeft, .stompLeft, .stompRight],
            .wallBoth: [.leftHandUp, .rightHandUp, .bothHandsUp, .clap, .clapUp, .stompLeft, .stompRight],
        ]
        var stomps = 0
        everyChart { c, seed in
            for h in c.holds where walls.contains(h.kind) {
                for e in events(c, during: h) {
                    #expect(free[h.kind]!.contains(e.move), "\(seed): \(h.kind) \(e.move)")
                    if e.move.isStomp { stomps += 1 }
                }
            }
        }
        #expect(stomps > 100)
    }

    @Test func guggolasAlattCsakKezJon() {
        everyChart { c, seed in
            for h in c.holds where !walls.contains(h.kind) {
                for e in events(c, during: h) { #expect(hands.contains(e.move), "\(seed): \(h.kind) \(e.move)") }
            }
        }
    }

    @Test func akadalyUtanVanIdoFelkeszulni() {
        everyChart { c, seed in
            for h in c.holds {
                let soon = c.events.filter { $0.beat >= h.end && $0.beat < h.end + 1 }
                #expect(soon.allSatisfy { !$0.move.isDemanding }, "\(seed): \(soon)")
            }
        }
    }

    @Test func nincsOldallepesEsNemIsmetlodikMozdulat() {
        everyChart { c, seed in
            #expect(!c.events.contains { $0.move.isStep }, "\(seed)")
            for (a, b) in zip(c.events, c.events.dropFirst()) {
                #expect(a.move != b.move && a.beat < b.beat, "\(seed): \(a) \(b)")
            }
        }
    }

    @Test func ugyanazAMagUgyanazAPalya() {
        for d in Difficulty.allCases {
            for seed in seeds { #expect(chart(d, seed, sections: twoParts) == chart(d, seed, sections: twoParts)) }
            #expect(chart(d, 1).holds != chart(d, 2).holds)
        }
    }

    @Test func labNelkulNincsTerpeszEsCsik() {
        for d in Difficulty.allCases {
            for seed in seeds {
                #expect(chart(d, seed, allowed: noLegs).holds.allSatisfy { walls.contains($0.kind) })
                let noStomp = chart(d, seed, allowed: all.subtracting([.stompLeft]))
                #expect(!noStomp.holds.contains { $0.kind == .stripLeft })
                let noWalls = chart(d, seed, allowed: all.subtracting([.stepLeft, .stepRight]))
                #expect(noWalls.holds.allSatisfy { !walls.contains($0.kind) })
            }
        }
    }

    @Test(arguments: [70.0, 95, 128, 172]) func nincsHosszuVarakozas(bpm: Double) {
        let grid = BeatGrid(bpm: bpm, anchors: [0.4], confidence: 1)
        for d in Difficulty.allCases {
            for allowed in [all, noLegs] {
                for seed in seeds {
                    let c = Chart.generate(grid: grid, duration: 180, difficulty: d, allowed: allowed, seed: seed)
                    let times = c.events.map { grid.time(atBeat: $0.beat) }
                    let gap = zip(times.dropFirst(), times).map { $0 - $1 }.max()!
                    #expect(gap <= (d == .normal ? 0.87 : d.longestWait), "\(seed): \(gap)")
                }
            }
        }
    }

    @Test func aMegtartottAkadalyNemValtozik() {
        for d in Difficulty.allCases {
            for seed in seeds {
                let first = chart(d, seed)
                guard let hold = first.holds.first(where: { $0.beat > 60 }) else { Issue.record("nincs akadály"); continue }
                // a megtartott rész az akadály közepéig tart
                let kept = first.events.filter { $0.beat < hold.beat + 1 }, holds = first.holds.filter { $0.beat <= hold.beat }
                let c = Chart.generate(grid: grid, duration: 180, difficulty: d, allowed: all, seed: seed, play: 7,
                                       section: .intense, keeping: kept, from: grid.time(atBeat: hold.beat + 1), keepingHolds: holds)
                #expect(Array(c.events.prefix(kept.count)) == kept && Array(c.holds.prefix(holds.count)) == holds)
                for (a, b) in zip(c.holds, c.holds.dropFirst()) { #expect(b.beat - a.end >= 1) }
                if walls.contains(hold.kind) {
                    let under = events(c, during: hold)
                    #expect(under.allSatisfy { !$0.move.isJump && !$0.move.isDemanding }, "\(under)")
                } else {
                    #expect(events(c, during: hold).dropFirst(kept.count { $0.beat >= hold.beat }).allSatisfy { hands.contains($0.move) })
                }
            }
        }
    }
}
