import BeatCore
import Testing
@testable import BubbleCore

/// Álló alak a kamera képén; a kezek és lábak áthelyezhetők a figura világában megadott pontra.
private struct Puppet {
    let space = BodySpace(torso: 0.24, hipHeight: 0.45, homeX: 0.6)
    var limbs: [Limb: SIMD2<Double>] = [:]
    var hidden: Set<Limb> = []

    func pose(at time: Double) -> BodyPose {
        var points: [Joint: SIMD2<Double>] = [:]
        for (joint, p) in NeonFigure.neutral.joints { points[joint] = space.image(SIMD2(Double(p.x), Double(p.y))) }
        // Könyök és térd nélkül a végpont maga a csukló és a boka.
        for joint in [Joint.leftElbow, .rightElbow] { points[joint] = nil }
        for (limb, p) in limbs { points[limb.joint] = space.image(p) }
        for limb in hidden { points[limb.joint] = nil }
        return BodyPose(time: time, points: points)
    }
}

@Suite struct BodySpaceTests {
    @Test func imageAndFigureAreInverse() {
        let space = BodySpace(torso: 0.2, hipHeight: 0.4, homeX: 0.9)
        let p = space.figure(space.image([0.7, 2.1]))
        #expect(abs(p.x - 0.7) < 1e-9 && abs(p.y - 2.1) < 1e-9)
    }

    @Test func smallAndTallChildrenReachTheSameHeight() {
        let small = BodySpace(torso: 0.15, hipHeight: 0.35, homeX: 0.5), tall = BodySpace(torso: 0.3, hipHeight: 0.5, homeX: 0.5)
        // Két törzsnyivel a csípő fölött mindkettőnek ugyanaz a pont.
        #expect(abs(small.figure([0.5, 0.65]).y - tall.figure([0.5, 1.1]).y) < 1e-9)
    }
}

@Suite struct TrialTests {
    private let step = 1.0 / 30

    /// Lefuttatja a próbát; a `move` a látható kör alapján mozgatja a bábut.
    private func run(players: Int = 1, seconds: Double = 60, seed: UInt64 = 1,
                     move: (Trial, Int, Double, inout Puppet) -> Bool) -> Trial {
        var puppets = Array(repeating: Puppet(), count: players)
        var trial = Trial(spaces: puppets.map(\.space), start: 0, seed: seed)
        for i in 1...Int(seconds / step) {
            let time = Double(i) * step
            let poses = puppets.indices.map { p in move(trial, p, time, &puppets[p]) ? puppets[p].pose(at: time) : nil }
            trial.add(poses, time: time)
        }
        return trial
    }

    private func reach(_ trial: Trial, _ player: Int, _ puppet: inout Puppet) {
        puppet.limbs = [:]
        if let circle = trial.circles[player] { puppet.limbs[circle.isFoot ? .leftFoot : .leftHand] = circle.center }
    }

    @Test func touchingEveryCircleIsPerfect() {
        let trial = run { trial, p, _, puppet in reach(trial, p, &puppet); return true }
        #expect(trial.isFinished)
        let report = trial.report(latency: 0.05, swaps: 0)
        #expect(report.hands.hits == report.hands.total && report.hands.total > 20)
        #expect(report.feet.hits == report.feet.total && report.feet.total > 10)
        #expect(report.isGood)
    }

    @Test func standingStillHitsNothing() {
        for seed in 1...20 as ClosedRange<UInt64> {
            let report = run(seed: seed) { _, _, _, _ in true }.report(latency: 0.05, swaps: 0)
            #expect(report.hands.hits == 0 && report.feet.hits == 0)
            #expect(report.hands.total > 0 && !report.isGood)
        }
    }

    /// Két mp után még megérinthető, de az már csak késői találat.
    @Test func slowTouchIsLateNotAHit() {
        var openedAt = 0.0, center: SIMD2<Double>?
        let trial = run { trial, p, time, puppet in
            puppet.limbs = [:]
            guard let circle = trial.circles[p] else { return true }
            if circle.center != center { center = circle.center; openedAt = time }
            if time - openedAt > 2.5 { puppet.limbs[circle.isFoot ? .leftFoot : .leftHand] = circle.center }
            return true
        }
        let report = trial.report(latency: 0.05, swaps: 0)
        #expect(report.hands.hits == 0 && report.hands.late == report.hands.total && report.hands.total > 5)
        #expect(trial.records.allSatisfy { ($0.after ?? 0) > 2.4 && $0.closest == 0 && $0.visible == 1 })
    }

    @Test func recordsTellWhyACircleWasMissed() {
        // A keze 0,16 méterrel a kör széle előtt megáll, és a lába nem látszik.
        let trial = run { trial, p, _, puppet in
            puppet.hidden = [.leftFoot, .rightFoot]
            puppet.limbs = [:]
            if let circle = trial.circles[p], !circle.isFoot {
                let back = SIMD2(-0.56, 1.04) - circle.center
                puppet.limbs[.leftHand] = circle.center + back * (0.5 / length(back))
            }
            return true
        }
        let hands = trial.records.filter { !$0.isFoot }, feet = trial.records.filter(\.isFoot)
        #expect(!hands.isEmpty && !feet.isEmpty)
        #expect(hands.allSatisfy { $0.after == nil && $0.visible == 1 && $0.closest.map { $0 > 0 && $0 < 0.161 } == true })
        #expect(feet.allSatisfy { $0.after == nil && $0.visible == 0 && $0.closest == nil })
    }

    @Test func circleClosesAfterFourSeconds() {
        var trial = Trial(spaces: [Puppet().space], start: 0, seed: 3)
        trial.add([Puppet().pose(at: 0.6)], time: 0.6)
        let opened = trial.circles[0]
        #expect(opened != nil)
        for i in 1...121 { let t = 0.6 + Double(i) * step; trial.add([Puppet().pose(at: t)], time: t) }
        #expect(trial.circles[0] != opened)
        #expect(trial.report(latency: nil, swaps: 0).hands.total + trial.report(latency: nil, swaps: 0).feet.total == 1)
    }

    /// Két kép között a kéz átugorja a kört: a megtett út számít.
    @Test func fastSwipeThroughCounts() {
        var puppet = Puppet(), trial = Trial(spaces: [puppet.space], start: 0, seed: 1)
        var time = 0.0
        while trial.circles[0]?.isFoot != false { time += step; trial.add([puppet.pose(at: time)], time: time) }
        let circle = trial.circles[0]!, before = trial.report(latency: nil, swaps: 0).hands.hits
        puppet.limbs[.leftHand] = circle.center + [-0.6, 0]
        time += step; trial.add([puppet.pose(at: time)], time: time)
        puppet.limbs[.leftHand] = circle.center + [0.6, 0]
        time += step; trial.add([puppet.pose(at: time)], time: time)
        #expect(trial.report(latency: nil, swaps: 0).hands.hits == before + 1)
    }

    @Test func handDoesNotTouchFootCircle() {
        let report = run { trial, p, _, puppet in
            puppet.limbs = [:]
            if let circle = trial.circles[p] { puppet.limbs[circle.isFoot ? .leftHand : .leftFoot] = circle.center }
            return true
        }.report(latency: 0.05, swaps: 0)
        #expect(report.feet.hits == 0 && report.hands.hits == 0)
    }

    @Test func absentPlayerIsNotPunished() {
        let report = run { _, _, time, _ in time < 0.1 }.report(latency: 0.05, swaps: 0)
        #expect(report.hands.total == 0 && report.feet.total == 0)
        #expect(!report.isGood, "mérés nélkül nem lehet jó")
    }

    @Test func hiddenAnklesShowInTheReport() {
        let report = run { trial, p, time, puppet in
            reach(trial, p, &puppet)
            puppet.hidden = time < 30 ? [.leftFoot, .rightFoot] : []
            return true
        }.report(latency: 0.05, swaps: 0)
        #expect(abs((report.anklesVisible ?? 0) - 0.5) < 0.02)
        #expect(!report.isGood)
    }

    @Test func twoPlayersGetTheirOwnCircles() {
        let trial = run(players: 2) { trial, p, _, puppet in
            if p == 0 { reach(trial, p, &puppet) } else { puppet.limbs = [:] }
            return true
        }
        let hands = trial.report(latency: 0.05, swaps: 0).hands
        #expect(hands.hits > 0 && hands.hits < hands.total)
    }

    @Test func circlesNeverOpenOnALimbAndRarelyRepeat() {
        var last: SIMD2<Double>?, seen = 0, touching = 0
        _ = run { trial, p, _, puppet in
            if let circle = trial.circles[p], circle.center != last {
                #expect(last.map { $0 != circle.center } ?? true)
                seen += 1
                for limb in Limb.allCases where limb.isFoot == circle.isFoot {
                    if length(puppet.space.figure(puppet.pose(at: 0)[limb.joint]!) - circle.center) < Trial.radius { touching += 1 }
                }
                last = circle.center
            }
            // A kéz ott marad, ahol az előző kört érintette.
            if let circle = trial.circles[p] { puppet.limbs[circle.isFoot ? .leftFoot : .leftHand] = circle.center }
            return true
        }
        #expect(seen > 30)
        #expect(touching == 0)
    }

    @Test func verdictFollowsTheLimits() {
        func report(_ latency: Double?, hands: Int = 9, feet: Int = 8, ankles: Double = 0.8, swaps: Int = 1) -> TrialReport {
            TrialReport(latency: latency, hands: .init(hits: hands, total: 10), feet: .init(hits: feet, total: 10),
                        anklesVisible: ankles, swaps: swaps, minutes: 1)
        }
        #expect(report(0.12).isGood)
        #expect(!report(0.121).isGood)
        #expect(!report(nil).isGood)
        #expect(!report(5).isGood, "eltérő óra: nem mérhető")
        #expect(report(5).latency == nil)
        #expect(!report(0.1, hands: 8).isGood)
        #expect(!report(0.1, feet: 7).isGood)
        #expect(!report(0.1, ankles: 0.79).isGood)
        #expect(!report(0.1, swaps: 2).isGood)
    }
}
