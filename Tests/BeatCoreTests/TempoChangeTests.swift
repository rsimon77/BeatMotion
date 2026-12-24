import Foundation
import Testing
@testable import BeatCore

/// Egymás után következő zenék: (BPM, hossz mp-ben).
func medley(_ parts: [(bpm: Double, length: Double)]) -> (beats: [Double], changes: [Double], duration: Double) {
    var beats: [Double] = [], changes: [Double] = [], start = 0.0
    for p in parts {
        if start > 0 { changes.append(start) }
        beats += stride(from: start + 0.2, to: start + p.length - 0.1, by: 60 / p.bpm)
        start += p.length
    }
    return (beats, changes, start)
}

func worstError(_ grid: BeatGrid, _ beats: [Double], where keep: (Double) -> Bool) -> Double {
    let errors = beats.filter(keep).map { abs(grid.time(atBeat: grid.beat(at: $0).rounded()) - $0) }.sorted()
    return errors.isEmpty ? .infinity : errors[Int(Double(errors.count - 1) * 0.95)]
}

/// Szótagszerű, szabálytalan zajlöketek.
func addSpeech(to audio: inout [Float], from start: Double, to end: Double, seed: UInt64) {
    var rng = SplitMix64(seed: seed), t = start
    while t < end {
        let length = Double.random(in: 0.08...0.3, using: &rng), level = Float.random(in: 0.2...0.8, using: &rng)
        let first = Int(t * 22050), count = Int(length * 22050)
        for i in 0..<count where first + i < audio.count {
            audio[first + i] += level * Float.random(in: -1...1, using: &rng) * min(1, Float(i) / 90) * exp(-Float(i) / (Float(count) * 0.4))
        }
        t += Double.random(in: 0.12...0.7, using: &rng)
    }
}

@Suite struct TempoChangeTests {
    @Test(arguments: [[(100.0, 40.0), (132, 40)], [(140, 30), (90, 30), (120, 30)], [(120, 40), (126, 40)]])
    func analyzerFollowsMedley(parts: [(Double, Double)]) throws {
        let m = medley(parts.map { (bpm: $0.0, length: $0.1) })
        let grid = try #require(BeatAnalyzer.analyze(samples: drumLoop(beats: m.beats, duration: m.duration), sampleRate: 22050))
        #expect(worstError(grid, m.beats) { t in m.changes.allSatisfy { abs(t - $0) > 4 } } < 0.045)
        #expect(abs(grid.bpm - parts.last!.0) < 0.5, "\(grid.bpm)")
        var start = 0.0
        for p in parts {
            let local = grid.localBPM(at: start + p.1 / 2)
            #expect(abs(local - p.0) < 1.5, "\(local) != \(p.0)")
            start += p.1
        }
    }

    @Test func spliceContinuesNumberingWithTheNewTempo() {
        let old = BeatGrid(bpm: 120, anchors: [0], confidence: 1), new = BeatGrid(bpm: 60, anchors: [10.3], confidence: 0.8)
        let s = old.spliced(with: new, from: 10)
        #expect(s.time(atBeat: 19) == 9.5)
        #expect(abs(s.time(atBeat: 20) - 10.3) < 1e-9 && abs(s.time(atBeat: 25) - 15.3) < 1e-9)
        #expect(s.bpm == 60 && s.localBPM(at: 5) == 120)
    }

    @Test func spliceCanKeepTheKnownFuture() {
        let old = BeatGrid(bpm: 60, anchors: (0...100).map(Double.init), confidence: 1)
        let s = old.spliced(with: BeatGrid(bpm: 60, anchors: [0.1], confidence: 1), from: 20, to: 30)
        #expect(abs(s.time(atBeat: 25) - 25.1) < 1e-9 && s.time(atBeat: 10) == 10)
        #expect(s.anchors.last == 100 && zip(s.anchors, s.anchors.dropFirst()).allSatisfy { $1 - $0 > 0.5 })
    }

    @Test func beforeTheFirstBeatTheFirstTempoCounts() {
        let g = BeatGrid(bpm: 60, anchors: (0...10).map { Double($0) * 0.5 } + [6, 7], confidence: 1)
        #expect(g.time(atBeat: -2) == -1 && g.beat(at: -1) == -2)
    }

    /// Élő követés: 3 mp-enként az utolsó 40 mp-et elemzi, mint a játék.
    func follow(_ parts: [(bpm: Double, length: Double)], start: BeatGrid) -> (played: BeatGrid, learned: BeatGrid, changedAt: [Double], truth: [Double]) {
        let m = medley(parts)
        return follow(drumLoop(beats: m.beats, duration: m.duration), truth: m.beats, start: start)
    }

    func follow(_ audio: [Float], truth: [Double], start: BeatGrid) -> (played: BeatGrid, learned: BeatGrid, changedAt: [Double], truth: [Double]) {
        var follower = TempoFollower(known: start), current = start, changedAt: [Double] = []
        for now in stride(from: 9.0, through: Double(audio.count) / 22050, by: 3) {
            let from = max(0, now - 40)
            guard let heard = BeatAnalyzer.hear(samples: Array(audio[Int(from * 22050)..<Int(now * 22050)]), sampleRate: 22050, startTime: from)
            else { continue }
            switch follower.hear(heard.grid, clearSince: heard.clearSince, now: now, current: current) {
            case .same: break
            case .refined(let g): current = g
            case .changed(let g, _): current = g; changedAt.append(now)
            }
        }
        return (current, follower.known, changedAt, truth)
    }

    /// A tárolt ritmus fele annyi, mint amit az elemző hall („Fele tempó”): nem ugrálhat az ütések között.
    @Test(arguments: [0.2, 0.2 + 60 / 160.0]) func halfTempoRhythmStaysOnItsOwnBeats(anchor: Double) {
        let start = BeatGrid(bpm: 80, anchors: [anchor], confidence: 1)
        let r = follow([(160, 120)], start: start)
        #expect(r.changedAt.isEmpty, "\(r.changedAt)")
        let expected = stride(from: anchor, to: 119, by: 0.75).map { $0 }
        #expect(worstError(r.played, expected) { _ in true } < 0.03)
        #expect(worstError(r.learned, expected) { _ in true } < 0.03)
    }

    /// Zene, 30 mp beszéd, majd ugyanaz a zene: a beszéd nem új tempó.
    @Test(arguments: [1, 2, 3, 4, 5, 6] as [UInt64]) func talkingIsNotATempoChange(seed: UInt64) {
        let beats = Array(stride(from: 0.2, to: 40, by: 0.5)) + Array(stride(from: 70.2, to: 119, by: 0.5))
        var audio = drumLoop(beats: beats, duration: 120)
        addSpeech(to: &audio, from: 40, to: 70, seed: seed)
        let r = follow(audio, truth: beats, start: BeatGrid(bpm: 120, anchors: [0.2], confidence: 1))
        #expect(r.changedAt.isEmpty, "\(r.changedAt)")
        #expect(worstError(r.played, beats) { _ in true } < 0.03)
        #expect(worstError(r.learned, beats) { _ in true } < 0.03)
    }

    @Test(arguments: [1, 2, 3] as [UInt64]) func rhythmIsFoundAfterALongSpokenIntro(seed: UInt64) throws {
        let beats = Array(stride(from: 25.2, to: 40, by: 60 / 128.0))
        var audio = drumLoop(beats: beats, duration: 40)
        addSpeech(to: &audio, from: 0, to: 25, seed: seed)
        let grid = try #require(BeatAnalyzer.analyzeClearPart(samples: audio, sampleRate: 22050, startTime: 3))
        #expect(grid.confidence >= 0.5 && abs(grid.bpm - 128) < 0.7, "\(grid.bpm) \(grid.confidence)")
        #expect(grid.tempoRange == 128...128, "\(grid.tempoRange)")
        #expect(worstError(grid, beats.map { $0 + 3 }) { $0 > 30 } < 0.03)
    }

    @Test func followsAChangeWhilePlaying() {
        let r = follow([(120, 40), (95, 50)], start: BeatGrid(bpm: 120, anchors: [0.2], confidence: 1))
        #expect(r.changedAt.count == 1, "\(r.changedAt)")
        #expect((r.changedAt.first ?? 99) <= 55, "\(r.changedAt)")
        #expect(worstError(r.played, r.truth) { $0 > 60 || $0 < 38 } < 0.045)
        #expect(worstError(r.learned, r.truth) { abs($0 - 40) > 4 } < 0.045)
    }

    @Test func steadyMusicNeverReportsAChange() {
        let r = follow([(128, 90)], start: BeatGrid(bpm: 128, anchors: [0.2], confidence: 1))
        #expect(r.changedAt.isEmpty)
    }

    @Test func smallTempoErrorIsCorrectedWithoutAChange() {
        let r = follow([(130, 90)], start: BeatGrid(bpm: 130.3, anchors: [0.2], confidence: 1))
        #expect(r.changedAt.isEmpty)
        #expect(worstError(r.played, r.truth) { $0 > 60 } < 0.03)
    }

    @Test func halfTempoReadingIsNotAChange() {
        let current = BeatGrid(bpm: 120, anchors: [0], confidence: 1)
        var f = TempoFollower(known: current)
        for now in [20.0, 23, 26] {
            #expect(f.hear(BeatGrid(bpm: 60, anchors: [0], confidence: 1), clearSince: 0, now: now, current: current) == .same)
        }
    }

    @Test func uncertainHearingIsIgnored() {
        let current = BeatGrid(bpm: 120, anchors: [0], confidence: 1)
        var f = TempoFollower(known: current)
        for now in [20.0, 23, 26] {
            #expect(f.hear(BeatGrid(bpm: 97, anchors: [0], confidence: 0.3), clearSince: nil, now: now, current: current) == .same)
        }
    }

    @Test func chartDensityFollowsTheLocalTempo() {
        let grid = BeatGrid(bpm: 80, anchors: (0..<360).map { Double($0) / 3 } + [120.4], confidence: 1) // 180, majd 80 BPM
        let times = Chart.generate(grid: grid, duration: 240, difficulty: .easy, allowed: Set(Move.allCases), seed: 4)
            .events.map { grid.time(atBeat: $0.beat) }
        for part in [10.0..<110, 130..<230] {
            let t = times.filter(part.contains)
            let perMinute = Double(t.count - 1) / (t.last! - t.first!) * 60
            #expect((75...100).contains(perMinute), "\(part): \(perMinute)")
        }
    }

    @Test func roundKeepsTheScoreAndNearMovesWhenTheTempoChanges() {
        let old = BeatGrid(bpm: 120, anchors: [0], confidence: 1)
        var round = PlayerRound(difficulty: .normal)
        round.newChart(grid: old, duration: 120, seed: 3, jumping: true)
        let before = round.track.items
        for i in 0..<3000 { _ = round.play(pose: nil, songTime: Double(i) / 100, grid: old) }
        let done = round.judge.skipped
        let new = old.spliced(with: BeatGrid(bpm: 90, anchors: [33.1], confidence: 1), from: 33)
        round.continueChart(grid: new, from: 33, duration: 120, seed: 3, jumping: true)
        let after = round.track.items
        #expect(round.judge.skipped == done && done > 5)
        #expect(after.filter { $0.time < 33 } .map(\.id) == before.filter { $0.time < 33 }.map(\.id))
        #expect(after.last!.time > 110 && after.last!.time <= 117.01)
        #expect(zip(after, after.dropFirst()).allSatisfy { $1.time - $0.time > 0.3 && $1.id > $0.id })
        for i in 3000..<12000 { _ = round.play(pose: nil, songTime: Double(i) / 100, grid: new) }
        #expect(round.judge.skipped == after.count)
        #expect(round.track.items.allSatisfy { $0.outcome == .skipped })
    }
}

@Suite struct TempoRangeTests {
    @Test func steadyMusicHasOneTempo() {
        #expect(BeatGrid(bpm: 120.2, anchors: [0], confidence: 1).tempoRange == 120...120)
        #expect(BeatGrid(bpm: 120, anchors: (0..<50).map { Double($0) * 0.5 }, confidence: 1).tempoRange == 120...120)
    }
    @Test func changingMusicHasARange() {
        let g = BeatGrid(bpm: 100, anchors: (0..<60).map { Double($0) * 0.5 } + (1..<60).map { 29.5 + Double($0) * 0.6 }, confidence: 1)
        #expect(g.tempoRange == 100...120)
    }
}
