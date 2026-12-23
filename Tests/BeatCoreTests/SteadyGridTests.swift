import Testing
@testable import BeatCore

/// Dob nélküli átvezetőnél a felismerő fél- vagy másfélszeres ütemközre ugorhat, pedig a zene nem lassul.
@Suite struct SteadyGridTests {
    private func grid(_ parts: [(period: Double, count: Int)]) -> BeatGrid {
        var t = 0.5, anchors = [0.5]
        for part in parts { for _ in 0..<part.count { t += part.period; anchors.append(t) } }
        return BeatGrid(bpm: 60 / parts[0].period, anchors: anchors, confidence: 1)
    }

    @Test(arguments: [(0.9375, 14), (0.703125, 8), (0.5859375, 12), (0.234375, 20)])
    func aBreakWithoutDrumsKeepsTheTempo(period: Double, count: Int) {
        let p = 0.46875
        let fixed = grid([(p, 60), (period, count), (p, 60)]).steadied()
        for (a, b) in zip(fixed.anchors, fixed.anchors.dropFirst()) { #expect(abs(b - a - p) < 0.03) }
        // az ép rész ütései nem mozdulnak
        #expect(fixed.anchors.first == 0.5)
        #expect(abs(fixed.localBPM(at: 45) - 128) < 3)
    }

    @Test func aHalfTimeEndingKeepsTheTempo() {
        let fixed = grid([(0.44, 60), (0.88, 7)]).steadied()
        for (a, b) in zip(fixed.anchors, fixed.anchors.dropFirst()) { #expect(abs(b - a - 0.44) < 0.02) }
    }

    @Test func aRealTempoChangeStays() {
        let parts = [(0.6, 40), (0.46, 60), (0.52, 60)]
        let original = grid(parts)
        #expect(original.steadied().anchors == original.anchors)
    }

    @Test func aSlowlyDriftingTempoStays() {
        var t = 0.0, period = 0.47, anchors: [Double] = []
        for _ in 0..<300 { anchors.append(t); t += period; period *= 0.9995 }
        let original = BeatGrid(bpm: 128, anchors: anchors, confidence: 1)
        #expect(original.steadied().anchors == anchors)
    }

    @Test func aShortOrSingleAnchorGridIsLeftAlone() {
        #expect(BeatGrid(bpm: 120, anchors: [0.4], confidence: 1).steadied().anchors == [0.4])
        #expect(BeatGrid(bpm: 120, anchors: [0, 0.5, 1.5], confidence: 1).steadied().anchors == [0, 0.5, 1.5])
    }

    /// Végighallgatott klipnél a dob nélküli rész másfélszeres ütemköze nem írja át a pályát.
    @Test func aKnownClipIsNotSlowedDownByABreak() {
        let known = BeatGrid(bpm: 136, anchors: (0..<600).map { Double($0) * 60 / 136 }, confidence: 1)
        var follower = TempoFollower(known: known)
        for now in [60.0, 63, 66, 69] {
            let heard = BeatGrid(bpm: 136 / 1.5, anchors: [0], confidence: 1)
            #expect(follower.hear(heard, clearSince: now - 12, now: now, current: known) == .same)
        }
        #expect(follower.known == known)
    }
}
