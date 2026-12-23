import Testing
@testable import BeatCore

/// Valódi klip mérése: 172 BPM-es zenénél a felismerő fél percig a felét hallotta, és egy rövidebb ütéssel váltott át.
@Suite struct HalfTempoTests {
    static let grid: BeatGrid = {
        var beats = [0.0]
        for (gap, count) in [(0.487, 60), (0.534, 1), (0.6976, 42), (0.337, 1), (0.3488, 80), (0.552, 1), (0.487, 41)] {
            for _ in 0..<count { beats.append(beats.last! + gap) }
        }
        return BeatGrid(bpm: 123.2, anchors: beats, confidence: 1).steadied()
    }()

    @Test func theHalfTempoPartGetsTheRealTempo() {
        for t in stride(from: 32.0, to: 86, by: 2) { #expect(abs(Self.grid.localBPM(at: t) - 172) < 2, "\(t)") }
    }

    @Test func thePreviousAndNextSongKeepTheirTempo() {
        for t in stride(from: 2.0, to: 28, by: 2) { #expect(abs(Self.grid.localBPM(at: t) - 123.2) < 1, "\(t)") }
        for t in stride(from: 92.0, to: 104, by: 2) { #expect(abs(Self.grid.localBPM(at: t) - 123.2) < 1, "\(t)") }
    }

    /// Ugyanez a dal az elejétől: előbb a kétharmadát, aztán a felét hallotta, közben egyszer elszámolt fél ütést.
    @Test func aWholeSongHeardAtRelatedTemposIsPutRight() {
        let period = 0.3488, start = 30.0
        func beat(_ k: Double) -> Double { start + k * period }
        var beats = Array(stride(from: 0.0, to: start - 0.3, by: 0.487))
        beats += (0..<60).map { beat(Double($0) * 1.5) }                      // 90 ütés kétharmad tempóval
        beats += (0..<30).map { beat(90 + Double($0) * 2) }                   // 60 ütés fél tempóval
        beats += (0..<21).map { beat(150 + Double($0) * 43 / 21) }            // 43 ütés, rosszul elosztva
        beats += (0..<120).map { beat(193 + Double($0)) }
        let grid = BeatGrid(bpm: 172, anchors: beats, confidence: 1).steadied()
        for k in stride(from: 4.0, to: 300, by: 1) {
            let position = grid.beat(at: beat(k))
            #expect(abs(position - position.rounded()) < 0.1, "\(k)")
            #expect(abs(grid.localBPM(at: beat(k)) - 172) < 3, "\(k)")
        }
        for t in stride(from: 2.0, to: 26, by: 2) { #expect(abs(grid.localBPM(at: t) - 123.2) < 1, "\(t)") }
    }
}
