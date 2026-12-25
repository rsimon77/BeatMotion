import Testing
@testable import BeatCore

@Suite struct HandTrackerTests {
    private let player = SyntheticPlayer()

    /// A bal csukló helye `x` méternél, vállmagasságban.
    private func pose(_ time: Double, left x: Double) -> BodyPose {
        player.pose(time, .neutral, [.leftWrist: [x, 1.7]])
    }

    private func wrist(_ x: Double) -> SIMD2<Double> { player.image([x, 1.7]) }

    /// Egyenletesen kifelé mozgó kéz, majd `skip` alatt eltűnik a csukló.
    private func run(fps: Double, skip: Range<Double>, seconds: Double) -> [(time: Double, pose: BodyPose)] {
        var tracker = HandTracker()
        return (0...Int(seconds * fps)).map { frame in
            let time = Double(frame) / fps
            var raw = pose(time, left: -0.4 - min(time, 0.3))
            if skip.contains(time) { raw.points[.leftWrist] = nil }
            return (time, tracker.update(raw))
        }
    }

    @Test(arguments: [15.0, 30, 60]) func rovidKiesestAthidal(fps: Double) throws {
        let frames = run(fps: fps, skip: 0.21..<0.4, seconds: 0.39)
        let bridged = frames.filter { $0.time > 0.21 }
        #expect(!bridged.isEmpty)
        for frame in bridged {
            let p = try #require(frame.pose[.leftWrist])
            // a mozgás irányában halad tovább, de lassulva, a karnál nem messzebb
            #expect(p.x < wrist(-0.59).x && p.x > wrist(-1.0).x)
            #expect(abs(p.y - wrist(0).y) < 0.01)
        }
    }

    @Test(arguments: [15.0, 30, 60]) func hosszuKiesestNem(fps: Double) {
        let frames = run(fps: fps, skip: 0.21..<2, seconds: 0.8)
        #expect(frames.filter { $0.time > 0.5 }.allSatisfy { $0.pose[.leftWrist] == nil })
    }

    @Test func aBiztosPontNemKesik() {
        var tracker = HandTracker()
        for frame in 0..<60 {
            let time = Double(frame) / 30
            // lendületes, de emberi ütés
            let raw = pose(time, left: -0.4 - min(0.8, max(0, time - 0.5) * 5))
            #expect(tracker.update(raw)[.leftWrist] == raw[.leftWrist])
        }
    }

    @Test func egyKepesKiugrastKiszur() throws {
        var tracker = HandTracker()
        for frame in 0..<10 { _ = tracker.update(pose(Double(frame) / 30, left: -0.6)) }
        let out = try #require(tracker.update(pose(10.0 / 30, left: 1.2))[.leftWrist])
        #expect(length(out - wrist(-0.6)) < 0.02)
        #expect(tracker.update(pose(11.0 / 30, left: -0.6))[.leftWrist] == wrist(-0.6))
    }

    @Test func aValodiNagyUgrastAKovetkezoKepElfogadja() {
        var tracker = HandTracker()
        for frame in 0..<10 { _ = tracker.update(pose(Double(frame) / 30, left: -0.6)) }
        _ = tracker.update(pose(10.0 / 30, left: 1.2))
        #expect(tracker.update(pose(11.0 / 30, left: 1.2))[.leftWrist] == wrist(1.2))
    }

    @Test func aKezNemUgrikAtAMasikra() throws {
        var tracker = HandTracker()
        for frame in 0..<10 { _ = tracker.update(player.pose(Double(frame) / 30)) }
        let neutral = player.pose(0)
        for frame in 10..<13 {
            var swapped = player.pose(Double(frame) / 30)
            swapped.points[.leftWrist] = neutral[.rightWrist]
            swapped.points[.rightWrist] = neutral[.leftWrist]
            swapped.points[.leftElbow] = neutral[.rightElbow]
            swapped.points[.rightElbow] = neutral[.leftElbow]
            let out = tracker.update(swapped)
            for joint in [Joint.leftWrist, .rightWrist, .leftElbow, .rightElbow] {
                #expect(length(try #require(out[joint]) - neutral[joint]!) < 1e-9)
            }
        }
    }

    @Test func aBizonytalanPontCsakAVartHelyenJo() throws {
        var tracker = HandTracker()
        for frame in 0..<10 { _ = tracker.update(pose(Double(frame) / 30, left: -0.8)) }
        var near = pose(10.0 / 30, left: -0.8)
        near.points[.leftWrist] = nil
        near.faint[.leftWrist] = wrist(-0.9)
        let out = tracker.update(near)
        #expect(out[.leftWrist] == wrist(-0.9))
        #expect(out.faint.isEmpty)
        var far = pose(11.0 / 30, left: -0.8)
        far.points[.leftWrist] = nil
        far.faint[.leftWrist] = wrist(0.6)
        let p = try #require(tracker.update(far)[.leftWrist])
        #expect(p.x < wrist(-0.7).x)
    }

    @Test func elozmenyNelkulABizonytalanPontNemSzamit() {
        var tracker = HandTracker()
        var raw = player.pose(0)
        raw.points[.leftWrist] = nil
        raw.faint[.leftWrist] = player.image([-0.5, 1.0])
        #expect(tracker.update(raw)[.leftWrist] == nil)
    }

    @Test func ugyanazAKepKetszerUgyanaztAdja() {
        var tracker = HandTracker()
        for frame in 0..<5 { _ = tracker.update(pose(Double(frame) / 30, left: -0.4 - Double(frame) * 0.05)) }
        var raw = pose(5.0 / 30, left: 0)
        raw.points[.leftWrist] = nil
        #expect(tracker.update(raw)[.leftWrist] == tracker.update(raw)[.leftWrist])
    }
}
