import Testing
@testable import BeatCore

@Suite struct SilhouetteRigTests {
    private let still = BodyShape.standing(x: 0.8, floor: 0.05, height: 0.8)

    @Test func theSamePoseGivesBackTheOutline() {
        let outline = BodyShape.outline(of: still), moved = SilhouetteRig(outline, pose: still).outline(for: still)
        for (a, b) in zip(outline.loops[0], moved.loops[0]) { #expect(distance(a, b) < 1e-9) }
    }

    @Test func itWalksTogetherWithThePlayer() {
        let outline = BodyShape.outline(of: still)
        let next = BodyPose(time: 1, points: still.points.mapValues { $0 + [0.3, 0.02] })
        let moved = SilhouetteRig(outline, pose: still).outline(for: next)
        for (a, b) in zip(outline.loops[0], moved.loops[0]) { #expect(distance(a + [0.3, 0.02], b) < 1e-9) }
    }

    /// A felemelt kéz köré kerül a körvonal, a lábak helyben maradnak.
    @Test func theArmFollowsTheHand() {
        var next = still
        next.points[.leftElbow] = still[.leftShoulder]! + [-0.14, 0.03]
        next.points[.leftWrist] = still[.leftShoulder]! + [-0.27, 0.10]
        let outline = BodyShape.outline(of: still), moved = SilhouetteRig(outline, pose: still).outline(for: next)
        #expect(!outline.contains(next[.leftWrist]!))
        #expect(moved.contains(next[.leftWrist]!) && moved.contains(next[.rightAnkle]!) && moved.contains(next[.root]!))
        let feet = zip(outline.loops[0], moved.loops[0]).filter { $0.0.y < 0.25 }
        #expect(!feet.isEmpty && feet.allSatisfy { distance($0.0, $0.1) < 1e-6 })
    }

    @Test func aHiddenHandDoesNotTearTheShape() {
        var next = BodyPose(time: 1, points: still.points.mapValues { $0 + [0.1, 0] })
        next.points[.leftWrist] = nil
        let outline = BodyShape.outline(of: still), moved = SilhouetteRig(outline, pose: still).outline(for: next)
        for (a, b) in zip(outline.loops[0], moved.loops[0]) { #expect(distance(a + [0.1, 0], b) < 0.02) }
    }
}
