import Testing
@testable import BeatCore

/// Szimulált táncos: `amount` 0…1, mennyire vette fel a mozdulatot. A lépés eltolódása az `x`-ben van.
private func dancing(_ move: Move?, x: Double = 0.9, time: Double, legs: Bool = true) -> BodyPose {
    standing(x: x, time: time, legs: legs) { p in
        func lift(_ joints: [Joint], _ dx: Double, _ dy: Double) { for j in joints where p[j] != nil { p[j]! += [dx, dy] } }
        let upper: [Joint] = [.neck, .nose, .leftShoulder, .rightShoulder]
        switch move {
        case .leftHandUp: p[.leftWrist] = [-0.15, 0.72]
        case .rightHandUp: p[.rightWrist] = [0.15, 0.72]
        case .bothHandsUp: p[.leftWrist] = [-0.15, 0.72]; p[.rightWrist] = [0.15, 0.72]
        case .wideStance: p[.leftAnkle] = [-0.17, 0.05]; p[.rightAnkle] = [0.17, 0.05]
        case .squat: lift(p.keys.filter { $0 != .leftAnkle && $0 != .rightAnkle }, 0, -0.1)
        case .leanLeft: lift(upper, -0.09, 0)
        case .leanRight: lift(upper, 0.09, 0)
        case .clap: p[.leftWrist] = [-0.02, 0.45]; p[.rightWrist] = [0.02, 0.45]
        case .punchLeft: p[.leftElbow] = [-0.2, 0.5]; p[.leftWrist] = [-0.3, 0.5]
        case .punchRight: p[.rightElbow] = [0.2, 0.5]; p[.rightWrist] = [0.3, 0.5]
        case .clapUp: p[.leftWrist] = [-0.02, 0.75]; p[.rightWrist] = [0.02, 0.75]
        case .jump, .hop: lift(Array(p.keys), 0, 0.06)
        case .jumpUp: p[.leftWrist] = [-0.15, 0.72]; p[.rightWrist] = [0.15, 0.72]; lift(Array(p.keys), 0, 0.06)
        case .stompLeft: lift([.leftAnkle], 0, 0.06)
        case .stompRight: lift([.rightAnkle], 0, 0.06)
        case .kneeLeft: lift([.leftAnkle], 0, 0.1); p[.rightWrist] = [0.15, 0.72]
        case .kneeRight: lift([.rightAnkle], 0, 0.1); p[.leftWrist] = [-0.15, 0.72]
        case .kickLeft: p[.leftAnkle] = [-0.2, 0.1]
        case .kickRight: p[.rightAnkle] = [0.2, 0.1]
        case .armsOut:
            p[.leftElbow] = [-0.2, 0.5]; p[.leftWrist] = [-0.3, 0.5]; p[.rightElbow] = [0.2, 0.5]; p[.rightWrist] = [0.3, 0.5]
        case .fistsLeft: p[.leftWrist] = [-0.3, 0.5]; p[.rightWrist] = [-0.12, 0.5]
        case .fistsRight: p[.rightWrist] = [0.3, 0.5]; p[.leftWrist] = [0.12, 0.5]
        case .star:
            p[.leftAnkle] = [-0.17, 0.05]; p[.rightAnkle] = [0.17, 0.05]
            p[.leftWrist] = [-0.15, 0.72]; p[.rightWrist] = [0.15, 0.72]
        case .widePunchLeft:
            p[.leftAnkle] = [-0.17, 0.05]; p[.rightAnkle] = [0.17, 0.05]
            p[.leftElbow] = [-0.2, 0.5]; p[.leftWrist] = [-0.3, 0.5]
        case .widePunchRight:
            p[.leftAnkle] = [-0.17, 0.05]; p[.rightAnkle] = [0.17, 0.05]
            p[.rightElbow] = [0.2, 0.5]; p[.rightWrist] = [0.3, 0.5]
        case .squatUp:
            p[.leftWrist] = [-0.15, 0.72]; p[.rightWrist] = [0.15, 0.72]
            lift(p.keys.filter { $0 != .leftAnkle && $0 != .rightAnkle }, 0, -0.1)
        case .stepLeft, .stepRight, nil: break
        }
    }
}

@Suite struct FairScoringTests {
    let grid = BeatGrid(bpm: 128, anchors: [0.4], confidence: 1)

    func round(_ difficulty: Difficulty, legs: Bool = true) -> PlayerRound {
        var round = PlayerRound(difficulty: difficulty)
        for i in 0...60 { round.see(standing(time: Double(i) / 30, legs: legs), time: Double(i) / 30) }
        round.newChart(grid: grid, duration: 180, seed: 11, jumping: true)
        return round
    }

    /// Végigtáncolja a pályát; `lead` mp-cel az ütem előtt kezdi és utána 0,2 mp-ig tartja a mozdulatot.
    func dance(_ round: inout PlayerRound, legs: Bool = true, lead: (Move, Double) -> Double) -> [Judgement] {
        let items = round.track.items
        var results: [Judgement] = []
        for i in 0..<(180 * 30) {
            let t = Double(i) / 30
            var x = 0.9, move: Move?
            for (k, item) in items.enumerated() {
                let gap = k > 0 ? item.time - items[k - 1].time : 4
                let start = item.time - lead(item.move, gap)
                if item.move == .stepLeft || item.move == .stepRight {
                    x += (item.move == .stepLeft ? -0.25 : 0.25) * min(1, max(0, (t - start) / 0.3))
                } else if t >= start, t < item.time + 0.2 { move = item.move }
            }
            results += round.play(pose: dancing(move, x: x, time: t, legs: legs), songTime: t, grid: grid)
        }
        return results
    }

    @Test(arguments: Difficulty.allCases, [true, false])
    func dancingOnTheBeatIsAlwaysPerfectAndAddsUp(difficulty: Difficulty, legs: Bool) {
        var round = round(difficulty, legs: legs)
        let results = dance(&round, legs: legs) { move, _ in move == .stepLeft || move == .stepRight ? 0.3 : 0.1 }
        #expect(results.count == round.track.items.count)
        for r in results where r.grade != .perfect { Issue.record("\(r.event.beat) \(r.event.move): \(r.grade)") }
        var expected = 0
        for combo in 1...results.count { expected += Int((1000 * Judge.multiplier(for: combo)).rounded()) }
        // a vicces alakzatok szorzó nélküli külön pontja
        let funny = results.count { $0.event.isFunny }
        expected += funny * Judge.funnyBonus
        #expect(funny > 0 && results.allSatisfy { $0.bonus == ($0.event.isFunny ? Judge.funnyBonus : 0) })
        #expect(round.judge.score == expected && round.judge.score == results.map(\.points).reduce(0, +))
        #expect(round.judge.combo == results.count)
    }

    /// A gyerek rögtön felveszi a következő kapun látott testhelyzetet, és megvárja az ütemet.
    @Test func takingThePoseEarlyAndWaitingIsNotAMistake() {
        var round = round(.kids)
        let results = dance(&round) { move, gap in
            move.isJump || move.isStomp || [.clap, .clapUp].contains(move) ? 0.1 : [.stepLeft, .stepRight].contains(move) ? 0.3 : gap - 0.3
        }
        #expect(results.allSatisfy { $0.grade == .perfect }, "\(results.filter { $0.grade != .perfect }.map(\.event))")
    }

    @Test func hiddenAnklesDuringASquatAreNotAMistake() {
        let events = [ChartEvent(beat: 4, move: .squat)], slow = BeatGrid(bpm: 60, anchors: [0], confidence: 1)
        var judge = Judge(events: events, difficulty: .normal)
        for i in 0..<180 {
            _ = judge.observe(time: Double(i) / 30, active: [], watched: Set(Move.allCases).subtracting([.squat]), grid: slow)
        }
        #expect(judge.skipped == 1 && judge.counts.isEmpty)
    }
}

@Suite struct StepTests {
    let calibration = Calibration(poses: (0..<30).map { _ in standing() })!

    /// 0,3 mp alatt `distance`-szal odébb lép; minden képkocka eredménye.
    func step(_ distance: Double, legs: Bool = true, hold: Double = 1) -> [Set<Move>] {
        var d = MoveDetector(calibration: calibration)
        return (0..<Int((1 + hold) * 30)).map { i in
            let t = Double(i) / 30
            return d.update(standing(x: 0.9 + distance * min(1, max(0, (t - 0.7) / 0.3)), time: t, legs: legs))
        }
    }

    @Test(arguments: [true, false]) func recognisesStepsToBothSides(legs: Bool) {
        #expect(step(-0.2, legs: legs).contains([.stepLeft]) && step(0.2, legs: legs).contains([.stepRight]))
        #expect(step(-0.2, legs: legs).allSatisfy { $0.isSubset(of: [.stepLeft]) })
        #expect(step(0.2).last == [], "a megérkezés után vége")
    }

    @Test func swayingIsNotAStep() { #expect(step(0.07).allSatisfy { $0.isEmpty }) }

    @Test func openingOneLegIsNotAStep() {
        var d = MoveDetector(calibration: calibration)
        for i in 0..<60 {
            let k = min(1, max(0, (Double(i) / 30 - 0.7) / 0.3))
            let moves = d.update(standing(time: Double(i) / 30) { p in
                p[.leftAnkle]!.x -= 0.18 * k
                for j in [Joint.root, .neck, .leftHip, .rightHip] { p[j]!.x -= 0.09 * k }
            })
            #expect(moves.isSubset(of: [.wideStance, .stompLeft]))
        }
    }

    /// Hátralépve a kép alján feljebb kerül a láb; ez nem végtelen ugrás.
    @Test func movingAwayDoesNotLeaveTheJumpStuck() {
        var d = MoveDetector(calibration: calibration)
        func pose(_ i: Int, lift: Double) -> BodyPose {
            standing(time: Double(i) / 30) { p in for j in p.keys { p[j]!.y += lift } }
        }
        for i in 0..<30 { _ = d.update(pose(i, lift: 0)) }
        var last: Set<Move> = []
        for i in 30..<150 { last = d.update(pose(i, lift: 0.07)) }
        #expect(last == [])
        #expect(d.update(pose(150, lift: 0.14)) == [.jump, .hop])
    }

    /// Az elmosódott boka gyakran eltűnik ugrás közben.
    @Test func jumpCountsEvenIfTheAnklesBlur() {
        var d = MoveDetector(calibration: calibration)
        for i in 0..<30 { _ = d.update(standing(time: Double(i) / 30)) }
        let jump = standing(time: 1, legs: false) { p in for j in p.keys { p[j]!.y += 0.06 } }
        #expect(d.update(jump) == [.jump, .hop])
    }
}

@Suite struct StepsInTheChartTests {
    let grid = BeatGrid(bpm: 128, anchors: [0.4], confidence: 1)
    func events(_ d: Difficulty, _ seed: UInt64, allowed: Set<Move> = Set(Move.allCases)) -> [ChartEvent] {
        Chart.generate(grid: grid, duration: 180, difficulty: d, allowed: allowed, seed: seed).events
    }

    @Test(arguments: Difficulty.allCases) func stepsComeToo(d: Difficulty) {
        for seed in 0..<30 as Range<UInt64> {
            let e = events(d, seed), n = Double(e.count)
            #expect(Double(e.filter(\.move.isStep).count) / n > 0.03, "\(seed)")
        }
    }

    @Test func stepsNeverLeadOutOfThePicture() {
        for seed in 0..<30 as Range<UInt64> {
            var place = 0
            for e in events(.normal, seed) {
                place += e.move == .stepLeft ? -1 : e.move == .stepRight ? 1 : 0
                #expect(abs(place) <= 1)
            }
        }
    }
}

@Suite struct PraiseTests {
    @Test func everyGradeIsPraisedInHungarian() {
        #expect(Praise.text(for: .perfect, count: 0, combo: 1) == "Tökéletes!")
        #expect(Praise.text(for: .miss, count: 0, combo: 0) == "Majdnem!")
        for grade in Grade.allCases {
            #expect(Praise.text(for: grade, count: 1, combo: 2) != Praise.text(for: grade, count: 2, combo: 3), "változatos")
        }
    }

    @Test func longStreaksGetSpecialPraise() {
        #expect(Praise.text(for: .ok, count: 9, combo: 10) == "Tűzben vagy!")
        #expect(Praise.streak(10) != nil && Praise.streak(11) == nil && Praise.streak(0) == nil)
    }
}

@Suite struct RoadTests {
    /// Az út végig ugyanakkora sebességgel gördül, akkor is, ha az ütések nem egyenletesek.
    @Test func theRoadRollsSteadily() {
        let wobbly = (0..<200).map { Double($0) * 0.47 + ($0 % 3 == 0 ? 0.02 : 0) }
        let road = Road(grid: BeatGrid(bpm: 128, anchors: wobbly, confidence: 1))
        let steps = (0..<900).map { road.travel(at: Double($0 + 1) / 60) - road.travel(at: Double($0) / 60) }
        #expect(steps.max()! - steps.min()! < 1e-9)
    }

    @Test func crossLinesArriveOnTheBeatWhenTheTempoIsSteady() {
        let grid = BeatGrid(bpm: 128, anchors: [0.4], confidence: 1), road = Road(grid: grid, start: 30)
        for beat in [40.0, 73, 120] {
            let lines = road.travel(at: grid.time(atBeat: beat)) / Road.spacing
            #expect(abs(lines - lines.rounded()) < 0.02 * beat / 40)
        }
    }

    @Test func slowAndFastSongsStayPlayable() {
        #expect(Road(grid: BeatGrid(bpm: 70, anchors: [0], confidence: 1)).speed == 11)
        #expect(Road(grid: BeatGrid(bpm: 200, anchors: [0], confidence: 1)).speed == 15)
    }
}
