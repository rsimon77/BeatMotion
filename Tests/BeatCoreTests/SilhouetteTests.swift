import Testing
@testable import BeatCore

private func box(_ x0: Double, _ y0: Double, _ x1: Double, _ y1: Double) -> [SIMD2<Double>] {
    [[x0, y0], [x1, y0], [x1, y1], [x0, y1]]
}

/// Álló alak `x` körül, 0,2-es törzzsel.
private func figure(_ x: Double) -> BodyPose {
    BodyShape.standing(x: x, floor: 0.05, height: 0.8)
}

/// Kör alakú maszk (opcionálisan lyukkal).
private func disc(_ size: Int, radius: Double, hole: Double = 0) -> [Float] {
    (0..<size * size).map { i in
        let dx = Double(i % size) - Double(size - 1) / 2, dy = Double(i / size) - Double(size - 1) / 2
        let r = (dx * dx + dy * dy).squareRoot()
        return r <= radius && r >= hole ? 1 : 0
    }
}

@Suite struct OutlineGeometryTests {
    @Test func insideRespectsHoles() {
        let outline = Outline(loops: [box(0, 0, 10, 10), box(4, 4, 6, 6)])
        #expect(outline.contains([2, 2]))
        #expect(!outline.contains([5, 5]))
        #expect(!outline.contains([11, 5]))
    }

    @Test func marchingSquaresTracesADiscAndItsHole() {
        let full = Contour.trace(disc(64, radius: 20), width: 64, height: 64, level: 0.5)
        #expect(full.count == 1)
        #expect(abs(abs(Contour.area(full[0])) - 1256) < 60)
        let ring = Contour.trace(disc(64, radius: 20, hole: 8), width: 64, height: 64, level: 0.5)
        #expect(ring.count == 2)
    }

    @Test func maskTouchingTheEdgeStillCloses() {
        let loops = Contour.trace([Float](repeating: 1, count: 16), width: 4, height: 4, level: 0.5)
        #expect(loops.count == 1)
        #expect(abs(abs(Contour.area(loops[0])) - 16) < 1)
    }

    @Test func simplifyDropsPointsOnStraightEdges() {
        var loop: [SIMD2<Double>] = []
        for i in 0..<10 { loop.append([Double(i), 0]) }
        for i in 0..<10 { loop.append([10, Double(i)]) }
        for i in 0..<10 { loop.append([Double(10 - i), 10]) }
        for i in 0..<10 { loop.append([0, Double(10 - i)]) }
        let simple = Contour.simplify(loop, tolerance: 0.1)
        #expect(simple.count == 4)
        #expect(abs(abs(Contour.area(simple)) - 100) < 1e-9)
    }

    @Test func smoothingRoundsCornersInsideTheShape() {
        let smooth = Contour.smooth(box(0, 0, 10, 10), passes: 3)
        #expect(smooth.count == 32)
        #expect(smooth.allSatisfy { $0.x >= 0 && $0.x <= 10 && $0.y >= 0 && $0.y <= 10 })
        #expect(!smooth.contains([0, 0]))
    }

    @Test func resampleSpacesEvenlyAndAlignUndoesRotation() {
        let loop = Contour.resample(box(0, 0, 10, 10), count: 40)
        #expect(loop.count == 40)
        for i in 0..<40 { #expect(abs(distance(loop[i], loop[(i + 1) % 40]) - 1) < 1e-9) }
        let shifted = Array(loop[13...] + loop[..<13])
        #expect(Contour.align(shifted, to: loop) == loop)
    }
}

@Suite struct SilhouetteMatcherTests {
    let left = Outline(loops: [BodyShape.outline(of: figure(0.5)).loops[0]])
    let right = Outline(loops: [BodyShape.outline(of: figure(1.3)).loops[0]])

    @Test func eachPlayerGetsTheOutlineAroundTheirTorso() {
        #expect(SilhouetteMatcher.match([right, left], players: [figure(0.5), figure(1.3)]) == [1, 0])
    }

    @Test func backgroundPeopleAndMissingPlayersGetNothing() {
        let background = Outline(loops: [box(1.6, 0.4, 1.75, 0.8)])
        #expect(SilhouetteMatcher.match([background, left], players: [figure(0.5), nil]) == [1, nil])
        #expect(SilhouetteMatcher.match([background], players: [figure(0.5), figure(1.0)]) == [nil, nil])
    }

    @Test func touchingPlayersShareAnOutline() {
        let both = Outline(loops: [box(0.2, 0, 1.6, 1)])
        #expect(SilhouetteMatcher.match([both], players: [figure(0.7), figure(1.0)]) == [0, 0])
    }

    @Test func sharedOutlineIsSplitByTheNearerSkeleton() {
        let owners = [figure(0.6), figure(1.2)]
        let mix = SilhouetteMatcher.shares(of: [[0.45, 0.5], [1.35, 0.5], [0.9, 0.5]], between: owners, strangers: [])
        #expect(mix[0].mix == 0 && mix[1].mix == 1)
        #expect(abs(mix[2].mix - 0.5) < 0.05)
        #expect(mix.allSatisfy { $0.visibility == 1 })
    }

    @Test func partsNearAStrangerAreHidden() {
        let shares = SilhouetteMatcher.shares(of: [[0.45, 0.5], [1.35, 0.5]], between: [figure(0.6)], strangers: [figure(1.2)])
        #expect(shares[0].visibility == 1)
        #expect(shares[1].visibility == 0)
    }
}

@Suite struct BodyShapeTests {
    @Test func standingBodyIsOnePieceAroundItsJoints() {
        let pose = figure(0.9)
        let shape = BodyShape.outline(of: pose)
        #expect(!shape.loops.isEmpty)
        for joint in [Joint.neck, .root, .leftElbow, .rightKnee, .leftHip] { #expect(shape.contains(pose[joint]!)) }
        let ys = shape.loops[0].map(\.y)
        #expect(ys.min()! < 0.09 && ys.max()! > 0.8 && ys.max()! < 0.92)
    }

    @Test func raisedHandReachesAboveTheHead() {
        var pose = figure(0.9)
        pose.points[.leftElbow] = [0.75, 0.82]
        pose.points[.leftWrist] = [0.73, 0.98]
        #expect(BodyShape.outline(of: pose).loops[0].map(\.y).max()! > 0.97)
    }

    @Test func emptyPoseHasNoOutline() {
        #expect(BodyShape.outline(of: BodyPose(time: 0, points: [:])).loops.isEmpty)
    }
}
