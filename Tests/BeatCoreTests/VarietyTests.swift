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

    @Test(arguments: Difficulty.allCases) func playingAgainIsNotTheSameDance(d: Difficulty) {
        for song in 1...10 as ClosedRange<UInt64> {
            #expect(moves(d, song: song, play: 1) != moves(d, song: song, play: 2))
            #expect(moves(d, song: song, play: 1) == moves(d, song: song, play: 1))
            #expect(overlap(moves(d, song: song, play: 1), moves(d, song: song, play: 2)) < 0.8)
        }
    }

    @Test(arguments: Difficulty.allCases) func everySongUsesManyMovesWithLegsAndArms(d: Difficulty) {
        for song in 0..<30 as Range<UInt64> {
            let m = moves(d, song: song), n = Double(m.count)
            #expect(Set(m).count >= 14, "\(song): \(Set(m).count)")
            #expect(Double(m.filter(\.isStomp).count) / n > 0.2, "\(song) tappantás")
            #expect(Double(m.filter(\.isJump).count) / n > 0.1, "\(song) ugrás")
            #expect(Double(m.filter(\.usesArms).count) / n > 0.25, "\(song) kéz")
            #expect(m.contains { $0.needsLegs && $0.usesArms }, "\(song) láb és kéz egyszerre")
        }
    }

    @Test func everyMoveComesUpSomewhere() {
        var seen: Set<Move> = []
        for song in 0..<30 as Range<UInt64> { seen.formUnion(moves(.easy, song: song)) }
        #expect(seen == Set(Move.allCases))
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
            let t = Double(i) / 30, up = t.truncatingRemainder(dividingBy: 0.5) < 0.249
            #expect(moves == (up ? [Int(t / 0.5 + 1e-6) % 2 == 0 ? .stompLeft : .stompRight] : []), "\(t)")
        }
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
