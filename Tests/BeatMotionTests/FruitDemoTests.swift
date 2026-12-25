import BeatCore
import FruitCore
@testable import FruitStorm
import Testing

@MainActor
struct FruitDemoTests {
    private static let frames = FruitDemo.play()

    @Test func aHaromReszletHaromHelyszinenJatszodik() {
        #expect(FruitDemo.place(at: 0) == .beach && FruitDemo.place(at: 28) == .beach)
        let parts = [6.0, 15, 22].map { FruitDemo.place(at: $0) }
        #expect(Set(parts).count == 3 && !parts.contains(.beach) && parts.first == .waterfall && parts.last == .moon)
    }

    @Test func aBabukFolytonosanMozognak() {
        var jump = 0.0, stillest = Double.infinity
        for player in 0..<2 {
            let poses = Self.frames.compactMap { $0.poses[player] }
            for (a, b) in zip(poses, poses.dropFirst()) {
                for (joint, point) in b.points { jump = max(jump, length(point - (a.points[joint] ?? point))) }
            }
            // Bármelyik másodpercben legalább az egyik kéz láthatóan mozog.
            for start in stride(from: 0, to: poses.count - 30, by: 15) {
                let travel = [BeatCore.Joint.leftWrist, .rightWrist].map { joint in
                    (start..<start + 30).reduce(0.0) { $0 + length(poses[$1 + 1].points[joint]! - poses[$1].points[joint]!) }
                }
                stillest = min(stillest, travel.max()!)
            }
        }
        // Egy képkocka alatt (1/30 mp) legfeljebb ennyit mozdul egy ízület, méterben.
        #expect(jump < 0.3, "\(jump)")
        #expect(stillest > 0.2, "\(stillest)")
    }

    @Test func aTalalatokEsAPontokNemRomlanak() {
        let game = Self.frames.last!.game
        let events = Self.frames.flatMap(\.game.events)
        let pricks = events.count { if case .cactus = $0 { true } else { false } }
        let missed = events.count { if case .missed = $0 { true } else { false } }
        #expect(game.slices.reduce(0, +) >= 56 && game.kicks.reduce(0, +) >= 44 && game.score >= 1670, "\(game.slices) \(game.kicks) \(game.score)")
        // Ritkán azért kimarad egy-egy gyümölcs.
        #expect((1...16).contains(missed) && pricks <= 1, "\(missed) \(pricks)")
    }
}
