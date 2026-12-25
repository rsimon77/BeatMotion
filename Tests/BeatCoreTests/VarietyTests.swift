import Testing
@testable import BeatCore

/// Minden zene saját koreográfiát kap, és újrajátszva sem ugyanaz jön.
@Suite struct VarietyTests {
    let grid = BeatGrid(bpm: 128, anchors: [0.4], confidence: 1)
    func moves(_ d: Difficulty, song: UInt64, play: UInt64 = 0, allowed: Set<Move> = Set(Move.allCases)) -> [Move] {
        Chart.generate(grid: grid, duration: 180, difficulty: d, allowed: allowed, seed: song, play: play).events.map(\.move)
    }
    func triples(_ m: [Move]) -> Set<[Move]> { Set((0..<(m.count - 2)).map { Array(m[$0..<($0 + 3)]) }) }
    func overlap(_ a: [Move], _ b: [Move]) -> Double {
        let x = triples(a), y = triples(b)
        return Double(x.intersection(y).count) / Double(min(x.count, y.count))
    }

    @Test(arguments: Difficulty.allCases) func songsHaveDifferentDances(d: Difficulty) {
        var total = 0.0, pairs = 0.0
        for a in 1...8 as ClosedRange<UInt64> { for b in (a + 1)...9 {
            total += overlap(moves(d, song: a), moves(d, song: b)); pairs += 1
        } }
        #expect(total / pairs < 0.4, "\(total / pairs)")
    }

    @Test(arguments: Difficulty.allCases) func theSameFootIsNotNeededTwiceInARow(d: Difficulty) {
        for song in 0..<30 as Range<UInt64> {
            let e = Chart.generate(grid: grid, duration: 180, difficulty: d, allowed: Set(Move.allCases), seed: song).events
            for (a, b) in zip(e, e.dropFirst()) where b.beat - a.beat < 1.5 && a.move.liftedFoot != 0 {
                #expect(a.move.liftedFoot != b.move.liftedFoot, "\(song): \(a.move), \(b.move)")
            }
        }
    }

    @Test(arguments: Difficulty.allCases) func playingAgainIsNotTheSameDance(d: Difficulty) {
        for song in 1...10 as ClosedRange<UInt64> {
            #expect(moves(d, song: song, play: 1) != moves(d, song: song, play: 2))
            #expect(moves(d, song: song, play: 1) == moves(d, song: song, play: 1))
            #expect(overlap(moves(d, song: song, play: 1), moves(d, song: song, play: 2)) < 0.8)
        }
    }

    /// A hosszú akadályok alatt csak kéz (falnál tappantás) jöhet, ezért az arányok az azokon kívüli részre szólnak.
    @Test(arguments: Difficulty.allCases) func everySongUsesManyMovesWithLegsAndArms(d: Difficulty) {
        for song in 0..<30 as Range<UInt64> {
            let m = Chart.generate(grid: grid, duration: 180, difficulty: d, allowed: Set(Move.allCases), seed: song).freeMoves
            let n = Double(m.count)
            #expect(Set(m).count >= 14, "\(song): \(Set(m).count)")
            #expect(Double(m.filter(\.isStomp).count) / n > 0.2, "\(song) tappantás")
            #expect(Double(m.filter(\.isJump).count) / n > 0.1, "\(song) ugrás")
            #expect(Double(m.filter(\.usesArms).count) / n > 0.2, "\(song) kéz")
            #expect(Double(m.filter(\.usesLegs).count) / n > 0.65, "\(song) láb: \(Double(m.filter(\.usesLegs).count) / n)")
            #expect(m.contains { $0.needsLegs && $0.usesArms }, "\(song) láb és kéz egyszerre")
        }
    }

    /// Nem kell másodperceket várni két mozdulat között, frázisok végén és fokozatváltásnál sem.
    @Test(arguments: Difficulty.allCases, [70.0, 95, 117, 128, 146, 172]) func thereIsNoWaitingBetweenMoves(d: Difficulty, bpm: Double) {
        let grid = BeatGrid(bpm: bpm, anchors: [0.4], confidence: 1)
        let limit = [Difficulty.kids: 1.2, .easy: 1.05, .normal: 0.87][d]!
        for song in 0..<10 as Range<UInt64> {
            let first = Chart.generate(grid: grid, duration: 180, difficulty: .kids, allowed: Set(Move.allCases), seed: song).events
            let kept = Array(first.prefix(20))
            for e in [Chart.generate(grid: grid, duration: 180, difficulty: d, allowed: Set(Move.allCases), seed: song).events,
                      Chart.generate(grid: grid, duration: 180, difficulty: d, allowed: Set(Move.allCases), seed: song,
                                     keeping: kept, from: grid.time(atBeat: first[20].beat)).events] {
                let times = e.map { grid.time(atBeat: $0.beat) }
                let gap = zip(times.dropFirst(), times).map { $0 - $1 }.max()!
                #expect(gap <= max(limit, e.count > 20 && e.prefix(20) == kept[...] ? 1.75 : 0), "\(gap)")
            }
        }
    }

    @Test func everyMoveComesUpSomewhere() {
        var seen: Set<Move> = []
        for song in 0..<30 as Range<UInt64> { seen.formUnion(moves(.easy, song: song)) }
        // oldalra lépni a falak miatt kell
        #expect(seen == Set(Move.allCases.filter { !$0.isStep }))
    }

    @Test func withoutLegsTheDanceIsStillVaried() {
        let upper = Set(Move.allCases.filter { !$0.needsLegs && !$0.isJump })
        for song in 0..<20 as Range<UInt64> {
            let m = moves(.easy, song: song, allowed: upper)
            #expect(Set(m).isSubset(of: upper) && Set(m).count >= 7)
        }
    }

    @Test func theOtherSideIsTheMirrorImage() {
        for m in Move.allCases { #expect(m.mirrored.mirrored == m) }
        #expect(Move.stompLeft.mirrored == .stompRight && Move.jump.mirrored == .jump)
    }

    @Test func switchingOffJumpsRemovesEveryKindOfJump() {
        var round = PlayerRound(difficulty: .easy)
        for i in 0...60 { round.see(standing(time: Double(i) / 30), time: Double(i) / 30) }
        #expect(round.allowedMoves(jumping: false) == Set(Move.allCases).subtracting([.jump, .hop, .jumpUp]))
    }
}

@Suite struct StompTests {
    let calibration = Calibration(poses: (0..<30).map { _ in standing() })!

    func run(_ seconds: Double, _ change: @escaping (Double, inout [Joint: SIMD2<Double>]) -> Void) -> [Set<Move>] {
        var d = MoveDetector(calibration: calibration)
        for i in 0..<30 { _ = d.update(standing(time: Double(i) / 30)) }
        return (0..<Int(seconds * 30)).map { i in
            let t = Double(i) / 30
            return d.update(standing(time: 1 + t) { change(t, &$0) })
        }
    }

    @Test func alternatingStompsAreToldApart() {
        let r = run(6) { t, p in
            guard t.truncatingRemainder(dividingBy: 0.5) < 0.25 else { return }
            p[Int(t / 0.5) % 2 == 0 ? .leftAnkle : .rightAnkle]!.y += 0.05
        }
        for (i, moves) in r.enumerated() {
            let t = Double(i) / 30, foot = Int(t / 0.5 + 1e-6) % 2 == 0 ? Move.stompLeft : .stompRight
            #expect(!moves.contains(foot.mirrored), "\(t)")
            // a leérkezés pillanata még a tappantáshoz tartozik, utána vége
            if t.truncatingRemainder(dividingBy: 0.5) < 0.249 { #expect(moves == [foot], "\(t)") }
            if t.truncatingRemainder(dividingBy: 0.5) > 0.47 { #expect(moves.isEmpty, "\(t)") }
        }
    }

    /// Rálépés az elöl lévő kockára: a láb a képen lejjebb kerül. Nem a másik láb tappant.
    @Test func steppingForwardOnTheTileCountsForThatFoot() {
        for (ankle, move) in [(Joint.leftAnkle, Move.stompLeft), (.rightAnkle, .stompRight)] {
            let r = run(1) { t, p in p[ankle]!.y -= 0.045 * min(1, t / 0.15) }
            #expect(r.contains([move]) && !r.contains { $0.contains(move.mirrored) })
        }
    }

    /// Kis, gyors koppintás bármerre, zajos bokapontokkal; állás közben viszont semmi.
    @Test func smallTapsAreSeenThroughNoiseButStandingIsNot() {
        var rng = SplitMix64(seed: 4)
        func noise() -> Double { (Double(rng.next() % 1000) / 1000 - 0.5) * 0.012 }
        let ways: [SIMD2<Double>] = [[0, 0.035], [-0.04, 0], [0.04, 0], [0, -0.035], [-0.03, 0.02]]
        for way in ways {
            let r = run(0.4) { t, p in
                for j in p.keys { p[j]! += [noise(), noise()] }
                if t > 0.1, t < 0.3 { p[.leftAnkle]! += way }
            }
            #expect(r.contains { $0.contains(.stompLeft) }, "\(way)")
            #expect(!r.contains { $0.contains(.stompRight) }, "\(way)")
        }
        let still = run(10) { _, p in for j in p.keys { p[j]! += [noise(), noise()] } }
        #expect(still.allSatisfy { $0.isEmpty })
    }

    /// A gyors láb bokája elmosódik; a térd ilyenkor is elárulja.
    @Test func aLiftedKneeCountsWhenTheFootIsBlurred() {
        #expect(run(0.1) { _, p in p[.leftAnkle] = nil; p[.leftKnee]!.y += 0.05 }.last == [.stompLeft])
        let d = MoveDetector(calibration: calibration)
        #expect(d.watched(in: standing { $0[.leftAnkle] = nil }).contains(.stompLeft))
    }

    @Test func stompingWithFeetApartCounts() {
        let r = run(8) { t, p in
            p[.leftAnkle] = [-0.13, 0.04]; p[.rightAnkle] = [0.13, 0.04]
            if t > 7.8 { p[.leftAnkle]!.y += 0.05 }
        }
        #expect(r.last!.contains(.stompLeft))
    }

    /// Az előrébb álló láb a képen lejjebb látszik; ettől a másik még nincs felemelve.
    @Test func oneFootInFrontIsNotAnEndlessStomp() {
        let r = run(8) { t, p in
            p[.rightAnkle]!.y -= 0.03
            if t > 7.8 { p[.leftAnkle]!.y += 0.05 }
        }
        #expect(r[200...230].allSatisfy { $0.isEmpty })
        #expect(r.last == [.stompLeft])
    }

    @Test func steppingOutOnTheTileCounts() {
        #expect(run(0.1) { _, p in p[.leftAnkle]!.x -= 0.09 }.last == [.stompLeft])
        #expect(run(0.1) { _, p in p[.rightAnkle]!.x += 0.09 }.last == [.stompRight])
    }

    @Test func aSideKickIsMoreThanAStomp() {
        #expect(run(0.1) { _, p in p[.leftAnkle] = [-0.2, 0.1] }.last!.contains(.kickLeft))
        #expect(run(0.1) { _, p in p[.rightAnkle] = [0.2, 0.1] }.last!.contains(.kickRight))
        #expect(!run(0.1) { _, p in p[.leftAnkle]!.y += 0.05 }.last!.contains(.kickLeft))
        // terpeszben mindkét láb a földön van
        #expect(run(0.1) { _, p in p[.leftAnkle] = [-0.17, 0.05]; p[.rightAnkle] = [0.17, 0.05] }.last!.isDisjoint(with: [.kickLeft, .kickRight]))
    }

    @Test func aRaisedKneeIsNotASquat() {
        #expect(run(0.1) { _, p in p[.leftAnkle]!.y += 0.16; p[.leftKnee]!.y += 0.12 }.last == [.stompLeft])
    }

    @Test func legsAndArmsTogether() {
        func up(_ p: inout [Joint: SIMD2<Double>]) { p[.leftWrist] = [-0.15, 0.72]; p[.rightWrist] = [0.15, 0.72] }
        func wide(_ p: inout [Joint: SIMD2<Double>]) { p[.leftAnkle] = [-0.17, 0.05]; p[.rightAnkle] = [0.17, 0.05] }
        #expect(run(0.1) { _, p in wide(&p); up(&p) }.last!.contains(.star))
        #expect(run(0.1) { _, p in wide(&p); p[.leftElbow] = [-0.2, 0.5]; p[.leftWrist] = [-0.3, 0.5] }.last!.contains(.widePunchLeft))
        #expect(run(0.1) { _, p in up(&p); for j in p.keys { p[j]!.y += 0.06 } }.last!.contains(.jumpUp))
        #expect(run(0.1) { _, p in p[.leftAnkle]!.y += 0.1; p[.rightWrist] = [0.15, 0.72] }.last!.contains(.kneeLeft))
        #expect(run(0.1) { _, p in p[.rightAnkle]!.y += 0.1; p[.leftWrist] = [-0.15, 0.72] }.last!.contains(.kneeRight))
        #expect(run(0.1) { _, p in p[.leftWrist] = [-0.3, 0.5]; p[.rightWrist] = [-0.12, 0.5] }.last == [.fistsLeft])
        #expect(run(0.1) { _, p in p[.rightWrist] = [0.3, 0.5]; p[.leftWrist] = [0.12, 0.5] }.last == [.fistsRight])
        #expect(run(0.1) { _, p in
            up(&p); for j in p.keys where j != .leftAnkle && j != .rightAnkle { p[j]!.y -= 0.1 }
        }.last!.contains(.squatUp))
        // csak a kéz vagy csak a láb nem elég
        #expect(!run(0.1) { _, p in wide(&p) }.last!.contains(.star))
        #expect(!run(0.1) { _, p in up(&p) }.last!.contains(.star))
    }
}
