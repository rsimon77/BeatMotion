import Testing
@testable import BeatCore

@Suite struct ObstacleTests {
    @Test(arguments: Move.allCases)
    func theRightPoseFitsThroughWithRoomToSpare(move: Move) {
        #expect(Obstacle(for: move).clearance(of: NeonFigure(move)) > 0.04)
    }

    @Test(arguments: Move.allCases)
    func standingStillRunsIntoTheObstacle(move: Move) {
        #expect(Obstacle(for: move).clearance(of: .neutral) < 0)
    }

    @Test(arguments: Move.allCases)
    func theObstacleStaysWithinItsLane(move: Move) {
        let obstacle = Obstacle(for: move)
        #expect(obstacle.low.x >= -1.75 && obstacle.high.x <= 1.75 && obstacle.low.y >= 0)
        #expect(obstacle.high.x > obstacle.low.x && obstacle.high.y > obstacle.low.y)
    }

    @Test func mirroredMovesNeedTheOppositePose() {
        for (left, right) in [(Move.leftHandUp, Move.rightHandUp), (.leanLeft, .leanRight), (.stepLeft, .stepRight),
                              (.punchLeft, .punchRight), (.clap, .clapUp), (.stompLeft, .stompRight),
                              (.fistsLeft, .fistsRight), (.kneeLeft, .kneeRight), (.widePunchLeft, .widePunchRight), (.kickLeft, .kickRight)] {
            #expect(Obstacle(for: left).clearance(of: NeonFigure(right)) < 0)
            #expect(Obstacle(for: right).clearance(of: NeonFigure(left)) < 0)
        }
    }

    @Test func obstaclesTellWhatToDo() {
        #expect(Obstacle(for: .jump).high.y < 0.7)          // alacsony gát: át kell ugrani
        #expect(Obstacle(for: .squat).low.y > 1.8)          // magas gerenda: alá kell bújni
        #expect(Obstacle(for: .stepLeft).low.x > 0)         // a jobb oldal zárva
        #expect(Obstacle(for: .stepRight).high.x < 0)
        #expect(Obstacle(for: .stepLeft).tiles.allSatisfy { $0 < 0 })
        #expect(Obstacle(for: .wideStance).tiles.count == 2)
        #expect(Obstacle(for: .wideStance).high.y < 0.7)
        // lapos kocka a padlón: rá kell lépni
        #expect(Obstacle(for: .stompLeft).high.y < 0.4 && Obstacle(for: .stompLeft).high.x < 0)
        #expect(Obstacle(for: .stompRight).low.x > 0 && Obstacle(for: .hop).tiles.count == 2)
        #expect(!Obstacle(for: .leftHandUp).hole.isEmpty)
        #expect(Obstacle(for: .leftHandUp).hole.contains { $0.isKey && $0.a.x < 0 })
        #expect(!Obstacle(for: .leftHandUp).hole.contains { $0.isKey && $0.a.x > 0 })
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
