import Testing
@testable import BeatCore

private let mirroredPairs: [(Move, Move)] = [(.leftHandUp, .rightHandUp), (.leanLeft, .leanRight), (.stepLeft, .stepRight),
                                             (.punchLeft, .punchRight), (.stompLeft, .stompRight), (.fistsLeft, .fistsRight),
                                             (.kneeLeft, .kneeRight), (.widePunchLeft, .widePunchRight), (.kickLeft, .kickRight)]

@Suite struct ObstacleTests {
    static let blocked = Move.allCases.filter { Obstacle(for: $0) != nil }

    @Test(arguments: blocked)
    func theRightPoseFitsWithRoomToSpare(move: Move) {
        #expect(Obstacle(for: move)!.clearance(of: NeonFigure(move)) > 0.04)
    }

    @Test(arguments: blocked)
    func standingStillRunsIntoTheBlock(move: Move) {
        #expect(Obstacle(for: move)!.clearance(of: .neutral) < 0)
    }

    @Test(arguments: blocked)
    func theBlockStaysWithinItsLane(move: Move) {
        let block = Obstacle(for: move)!
        #expect(block.low.x >= -1.75 && block.high.x <= 1.75 && block.low.y >= 0)
        #expect(block.high.x > block.low.x && block.high.y > block.low.y)
    }

    /// Nincs több ember alakú fal: a kéz- és törzsmozdulatoknak csak célpontjuk van.
    @Test func onlySolidBlocksAreLeft() {
        #expect(Set(Self.blocked) == [.jump, .jumpUp, .stompLeft, .stompRight, .hop, .squat, .squatUp,
                                      .wideStance, .star, .widePunchLeft, .widePunchRight, .stepLeft, .stepRight])
    }

    @Test func blocksTellWhatToDo() {
        func block(_ move: Move) -> Obstacle { Obstacle(for: move)! }
        #expect(block(.jump).high.y < 0.7)          // alacsony gát: át kell ugrani
        #expect(block(.jumpUp).high.y < 0.7)
        #expect(block(.squat).low.y > 1.8)          // magas gerenda: alá kell bújni
        #expect(block(.squat).high.x - block(.squat).low.x > 3)
        #expect(block(.squatUp).high.x < 0.45)      // rövid gerenda: a kezeknek marad hely
        #expect(block(.stepLeft).low.x > 0)         // a jobb oldal zárva
        #expect(block(.stepRight).high.x < 0)
        #expect(block(.stepLeft).tiles.allSatisfy { $0 < 0 })
        #expect(block(.wideStance).tiles.count == 2 && block(.star).tiles.count == 2)
        #expect(block(.wideStance).high.y < 0.7)
        // lapos kocka a padlón: rá kell lépni
        #expect(block(.stompLeft).high.y < 0.4 && block(.stompLeft).high.x < 0)
        #expect(block(.stompRight).low.x > 0 && block(.hop).tiles.count == 2)
    }

    @Test func mirroredBlocksNeedTheOppositePose() {
        for (left, right) in mirroredPairs {
            guard let a = Obstacle(for: left), let b = Obstacle(for: right) else { continue }
            #expect(a.low.x == -b.high.x && a.high.x == -b.low.x)
            #expect(a.tiles.map { -$0 }.sorted() == b.tiles.sorted())
        }
    }
}

@Suite struct TargetTests {
    @Test(arguments: Move.allCases)
    func everyMoveShowsSomething(move: Move) {
        #expect(!Target.targets(for: move).isEmpty || Obstacle(for: move) != nil)
    }

    @Test(arguments: Move.allCases)
    func theRightPoseReachesEveryTarget(move: Move) {
        for target in Target.targets(for: move) { #expect(target.isReached(by: NeonFigure(move)), "\(target)") }
    }

    @Test(arguments: Move.allCases)
    func standingStillReachesNothing(move: Move) {
        for target in Target.targets(for: move) { #expect(!target.isReached(by: .neutral), "\(target)") }
    }

    @Test(arguments: Move.allCases)
    func targetsStayInTheLaneAndApart(move: Move) {
        let targets = Target.targets(for: move)
        for (i, t) in targets.enumerated() {
            #expect(abs(t.center.x) + t.radius <= 1.75 && t.center.y - t.radius >= 0)
            if let block = Obstacle(for: move) { #expect(block.distance(to: t.center) >= t.radius) }
            for other in targets[..<i] {
                let d = t.center - other.center
                #expect((d * d).sum().squareRoot() >= t.radius + other.radius)
            }
        }
    }

    @Test func mirroredMovesHaveMirroredTargets() {
        for (left, right) in mirroredPairs {
            let a = Target.targets(for: left).map { Target(part: $0.part, center: [-$0.center.x, $0.center.y], radius: $0.radius) }
            let b = Target.targets(for: right)
            #expect(a.count == b.count)
            for target in a { #expect(b.contains(target), "\(left) \(right)") }
        }
    }

    @Test func theKindOfTargetTellsWhichPartHits() {
        func parts(_ move: Move) -> [Target.Part] { Target.targets(for: move).map(\.part).sorted { "\($0)" < "\($1)" } }
        #expect(parts(.leftHandUp) == [.hand] && parts(.bothHandsUp) == [.hand, .hand])
        #expect(parts(.clap) == [.hand] && parts(.clapUp) == [.hand])
        #expect(parts(.fistsLeft) == [.hand, .hand] && parts(.punchRight) == [.hand])
        #expect(parts(.kickLeft) == [.foot] && parts(.kneeLeft) == [.foot, .hand])
        #expect(parts(.leanLeft) == [.body])
        #expect(parts(.star) == [.hand, .hand] && parts(.widePunchLeft) == [.hand])
        #expect(parts(.squatUp) == [.hand, .hand] && parts(.jumpUp) == [.hand, .hand])
        #expect(Target.targets(for: .kneeLeft).first { $0.part == .foot }!.center == NeonFigure(.kneeLeft).joints[.leftKnee]!)
        #expect(Target.targets(for: .kickRight)[0].center == NeonFigure(.kickRight).joints[.rightAnkle]!)
    }
}

@Suite struct WorldTourTests {
    @Test func theWorldChangesOnlyWhileItIsVeiled() {
        var last = WorldTour.leg(atBeat: 0), seen = Set([last.index])
        #expect(last.index == 0 && last.veil == 0)
        for i in 1...6000 {
            let leg = WorldTour.leg(atBeat: Double(i) / 10)
            #expect((0...1).contains(leg.veil))
            #expect(abs(leg.veil - last.veil) < 0.2)       // nincs felvillanás
            if leg.index != last.index { #expect(leg.veil > 0.9 && last.veil > 0.85) }
            seen.insert(leg.index)
            last = leg
        }
        #expect(seen.count >= 4)
    }

    @Test func theCountInKeepsTheFirstWorld() {
        #expect(WorldTour.leg(atBeat: -6).index == 0)
        #expect(WorldTour.leg(atBeat: -6).veil == 0)
    }
}
