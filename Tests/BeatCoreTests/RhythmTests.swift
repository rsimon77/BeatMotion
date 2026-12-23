import Foundation
import Testing
@testable import BeatCore

/// Szintetikus dobkíséret: lábdob, pergő, nyolcados cin és egy kitartott akkord.
func drumLoop(beats: [Double], duration: Double, rate: Double = 22050, hats: Bool = true) -> [Float] {
    var out = [Float](repeating: 0, count: Int(duration * rate))
    var rng = SplitMix64(seed: 7)
    func add(at t: Double, length: Double, _ f: (Double) -> Double) {
        let start = Int(t * rate)
        for i in 0..<Int(length * rate) where start + i >= 0 && start + i < out.count {
            out[start + i] += Float(f(Double(i) / rate))
        }
    }
    for (i, b) in beats.enumerated() {
        add(at: b, length: 0.15) { 0.8 * sin(2 * .pi * (50 + 60 * exp(-$0 * 40)) * $0) * exp(-$0 * 25) }
        if i % 2 == 1 {
            add(at: b, length: 0.12) { 0.4 * Double.random(in: -1...1, using: &rng) * exp(-$0 * 30) }
        }
        if hats, i + 1 < beats.count {
            for t in [b, (b + beats[i + 1]) / 2] {
                add(at: t, length: 0.04) { 0.15 * Double.random(in: -1...1, using: &rng) * exp(-$0 * 90) }
            }
        }
    }
    for i in out.indices {
        out[i] += 0.08 * Float(sin(2 * .pi * 220 * Double(i) / rate) + sin(2 * .pi * 277 * Double(i) / rate))
    }
    return out
}

func steadyBeats(_ bpm: Double, offset: Double, duration: Double) -> [Double] {
    Array(stride(from: offset, to: duration, by: 60 / bpm))
}

/// A legközelebbi valódi ütéstől mért átlagos eltérés.
func meanPhaseError(_ grid: BeatGrid, truth: [Double]) -> Double {
    let inner = truth.dropFirst(2).dropLast(2)
    let errors = inner.map { t in abs(grid.time(atBeat: grid.beat(at: t).rounded()) - t) }
    return errors.reduce(0, +) / Double(errors.count)
}

@Suite struct BeatAnalyzerTests {
    @Test(arguments: [75.0, 92, 100, 113.4, 120, 128, 140, 150])
    func findsTempoAndPhaseFromTwentySeconds(bpm: Double) throws {
        let beats = steadyBeats(bpm, offset: 0.35, duration: 20)
        let grid = try #require(BeatAnalyzer.analyze(samples: drumLoop(beats: beats, duration: 20), sampleRate: 22050))
        #expect(abs(grid.bpm - bpm) < 0.3, "\(grid.bpm)")
        #expect(meanPhaseError(grid, truth: beats) < 0.03)
        #expect(grid.confidence > 0.5, "\(grid.confidence)")
    }

    @Test func staysOnBeatThroughFourMinutes() throws {
        let beats = steadyBeats(117.3, offset: 1.2, duration: 240)
        let grid = try #require(BeatAnalyzer.analyze(samples: drumLoop(beats: beats, duration: 240), sampleRate: 22050))
        #expect(meanPhaseError(grid, truth: beats) < 0.03)
    }

    @Test func followsDriftingTempo() throws {
        var beats = [0.5]
        while beats.last! < 88 { beats.append(beats.last! + 60 / (110 + beats.last! / 90 * 12)) }
        let grid = try #require(BeatAnalyzer.analyze(samples: drumLoop(beats: beats, duration: 90), sampleRate: 22050))
        #expect(meanPhaseError(grid, truth: beats) < 0.04)
    }

    @Test func startTimeShiftsTheGrid() throws {
        let beats = steadyBeats(120, offset: 0.2, duration: 16)
        let grid = try #require(BeatAnalyzer.analyze(samples: drumLoop(beats: beats, duration: 16), sampleRate: 22050, startTime: 40.1))
        #expect(meanPhaseError(grid, truth: beats.map { $0 + 40.1 }) < 0.03)
    }

    @Test func handlesOtherSampleRates() throws {
        let beats = steadyBeats(124, offset: 0.3, duration: 16)
        let grid = try #require(BeatAnalyzer.analyze(samples: drumLoop(beats: beats, duration: 16, rate: 48000), sampleRate: 48000))
        #expect(abs(grid.bpm - 124) < 0.3)
    }

    @Test func silenceHasNoBeat() {
        #expect(BeatAnalyzer.analyze(samples: [Float](repeating: 0, count: 22050 * 15), sampleRate: 22050) == nil)
    }

    @Test func tooShortHasNoBeat() {
        #expect(BeatAnalyzer.analyze(samples: drumLoop(beats: [0.1, 0.6], duration: 1), sampleRate: 22050) == nil)
    }

    @Test func noiseIsReportedAsUncertain() {
        var rng = SplitMix64(seed: 3)
        let noise = (0..<22050 * 20).map { _ in Float.random(in: -0.5...0.5, using: &rng) }
        let grid = BeatAnalyzer.analyze(samples: noise, sampleRate: 22050)
        #expect((grid?.confidence ?? 0) < 0.35, "\(grid?.confidence ?? 0)")
    }
}

@Suite struct BeatGridTests {
    let grid = BeatGrid(bpm: 120, anchors: [1.0], confidence: 1)

    @Test func convertsBothWays() {
        #expect(grid.time(atBeat: 4) == 3.0)
        #expect(grid.time(atBeat: -1) == 0.5)
        #expect(grid.beat(at: 2.25) == 2.5)
    }

    @Test func interpolatesBetweenAnchorsAndExtrapolatesOutside() {
        let g = BeatGrid(bpm: 60, anchors: [0, 1, 3], confidence: 1)
        #expect(g.time(atBeat: 1.5) == 2)
        #expect(g.time(atBeat: 3) == 4)
        #expect(g.beat(at: 2) == 1.5)
        #expect(g.beat(at: 5) == 4)
        #expect(g.beat(at: -1) == -1)
    }

    @Test func halvesAndDoubles() {
        let half = grid.scaled(by: 0.5), double = grid.scaled(by: 2)
        #expect(half.bpm == 60 && half.time(atBeat: 1) == 2)
        #expect(double.bpm == 240 && double.time(atBeat: 1) == 1.25)
        let curve = BeatGrid(bpm: 60, anchors: [0, 1, 3, 5], confidence: 1)
        #expect(curve.scaled(by: 2).anchors == [0, 0.5, 1, 2, 3, 4, 5])
        #expect(curve.scaled(by: 0.5).anchors == [0, 3])
    }

    @Test func refinementKeepsBeatNumbers() throws {
        let better = BeatGrid(bpm: 120.2, anchors: [60.03], confidence: 0.9)
        let r = try #require(grid.refined(with: better))
        let k = grid.beat(at: 60.03).rounded()
        #expect(abs(r.time(atBeat: k) - 60.03) < 1e-9)
        #expect(r.bpm == 120.2)
    }

    @Test func refinementRejectsDifferentTempo() {
        #expect(grid.refined(with: BeatGrid(bpm: 90, anchors: [1], confidence: 1)) == nil)
    }
}

@Suite struct TapTempoTests {
    @Test func averagesUnevenTaps() throws {
        let jitter = [0.01, -0.012, 0.008, 0, -0.006, 0.011, -0.01, 0.004]
        let grid = try #require(TapTempo.grid(from: jitter.enumerated().map { 2 + Double($0.offset) * 0.5 + $0.element }))
        #expect(abs(grid.bpm - 120) < 1)
        #expect(abs(grid.time(atBeat: 0) - 2) < 0.02)
    }

    @Test func toleratesOneMissedTap() throws {
        let grid = try #require(TapTempo.grid(from: [0, 0.5, 1, 2, 2.5, 3, 3.5, 4]))
        #expect(abs(grid.bpm - 120) < 0.5)
    }

    @Test func needsEnoughTaps() { #expect(TapTempo.grid(from: [0, 0.5, 1]) == nil) }
}
