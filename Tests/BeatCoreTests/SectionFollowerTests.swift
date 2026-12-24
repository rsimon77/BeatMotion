import Foundation
import Testing
@testable import BeatCore

@Suite struct SectionFollowerTests {
    enum Part { case calm, groove, drop, build }

    /// Szintetikus zene: szőnyeg, lábdob + basszus, a csúcsponton cintányér is.
    static func song(_ parts: [(Part, Double)], bpm: Double = 120, rate: Double = 22050,
                     gain: Float = 1, noise: Float = 0) -> [Float] {
        let beat = 60 / bpm
        var random = SplitMix64(seed: 7), out: [Float] = [], t = 0.0, previous: Float = 0
        out.reserveCapacity(Int(parts.reduce(0) { $0 + $1.1 } * rate))
        for (part, length) in parts {
            for i in 0..<Int(length * rate) {
                let white = Float(random.next() >> 40) / Float(1 << 23) - 1
                let hiss = (white - previous) / 2
                previous = white
                var s = 0.08 * Float(sin(2 * .pi * 220 * t) + sin(2 * .pi * 277 * t) + sin(2 * .pi * 330 * t))
                let inBeat = t.truncatingRemainder(dividingBy: beat)
                let inHalf = t.truncatingRemainder(dividingBy: beat / 2)
                switch part {
                case .calm: break
                case .groove, .drop:
                    let loud = part == .drop
                    s += (loud ? 0.9 : 0.6) * Float(exp(-inBeat / 0.1) * sin(2 * .pi * 55 * inBeat))
                    s += (loud ? 0.3 : 0.15) * Float(sin(2 * .pi * 82 * t))
                    if loud { s += 0.5 * Float(exp(-inHalf / 0.03)) * hiss }
                case .build:
                    // gyorsuló, erősödő pergő, basszus nélkül
                    let done = Double(i) / rate / length
                    let step = beat / (done < 0.5 ? 1 : done < 0.8 ? 2 : 4)
                    s += Float(0.1 + 0.25 * done) * Float(exp(-t.truncatingRemainder(dividingBy: step) / 0.03)) * hiss
                }
                out.append((s + noise * white) * gain)
                t += 1 / rate
            }
        }
        return out
    }

    @discardableResult
    static func feed(_ f: inout SectionFollower, _ x: [Float], rate: Double = 22050, from: Double = 0,
                     chunk: Double = 0.0107) -> SectionFollower {
        let n = max(1, Int(chunk * rate))
        for start in stride(from: 0, to: x.count, by: n) {
            f.add(Array(x[start..<min(start + n, x.count)]), at: from + Double(start) / rate)
        }
        return f
    }

    static func follow(_ x: [Float], rate: Double = 22050, chunk: Double = 0.0107) -> SectionFollower {
        var f = SectionFollower(sampleRate: rate)
        return feed(&f, x, rate: rate, chunk: chunk)
    }

    /// Minden váltás a várt helyen, legfeljebb 2,5 mp késéssel.
    func expect(_ f: SectionFollower, _ wanted: [(Double, MusicSection)], _ label: String = "",
                sourceLocation: SourceLocation = #_sourceLocation) {
        let got = f.changes
        #expect(got.map(\.section) == wanted.map(\.1), "\(label) \(got)", sourceLocation: sourceLocation)
        for (change, want) in zip(got, wanted) {
            #expect(change.time >= want.0 && change.time <= want.0 + 2.5, "\(label) \(got)", sourceLocation: sourceLocation)
        }
    }

    static let story: [(Part, Double)] = [(.calm, 12), (.groove, 16), (.drop, 16), (.calm, 12), (.drop, 12)]
    static let storyChanges: [(Double, MusicSection)] = [(4, .calm), (12, .groove), (28, .intense), (44, .calm), (56, .intense)]

    @Test func startsInGroove() {
        let f = Self.follow(Self.song([(.calm, 3.8)]))
        #expect(f.section == .groove && f.changes.isEmpty)
    }

    @Test(arguments: [90.0, 128, 170]) func followsTheStoryAtAnyTempo(bpm: Double) {
        expect(Self.follow(Self.song(Self.story, bpm: bpm)), Self.storyChanges)
    }

    @Test(arguments: [Float(0.02), 0.2, 1]) func volumeDoesNotMatter(gain: Float) {
        expect(Self.follow(Self.song(Self.story, gain: gain)), Self.storyChanges)
    }

    @Test(arguments: [0.005, 0.043, 0.1]) func chunkSizeDoesNotMatter(chunk: Double) {
        expect(Self.follow(Self.song(Self.story), chunk: chunk), Self.storyChanges)
    }

    @Test func worksAtTheTapsSampleRate() {
        expect(Self.follow(Self.song(Self.story, rate: 48000), rate: 48000), Self.storyChanges)
    }

    @Test func noiseDoesNotConfuse() {
        expect(Self.follow(Self.song(Self.story, noise: 0.02)), Self.storyChanges)
    }

    @Test func buildUpLeadsIntoTheDrop() {
        let f = Self.follow(Self.song([(.groove, 16), (.build, 8), (.drop, 12)], bpm: 128))
        #expect(f.section == .intense, "\(f.changes)")
        #expect(f.changes.filter { $0.section == .intense }.allSatisfy { $0.time >= 24 && $0.time <= 26.5 }, "\(f.changes)")
    }

    @Test func breakdownCalmsDown() {
        expect(Self.follow(Self.song([(.drop, 16), (.calm, 16)])), [(16, .calm)])
    }

    @Test(arguments: [Part.groove, .drop]) func constantSongDoesNotFlip(part: Part) {
        #expect(Self.follow(Self.song([(part, 60)], bpm: 100, noise: 0.01)).changes.isEmpty)
    }

    @Test func calmBeginningIsRecognised() {
        let f = Self.follow(Self.song([(.calm, 20)]))
        expect(f, [(4, .calm)])
        #expect(f.energy < 0.6)
    }

    @Test func sectionsAreAtLeastEightSecondsLong() {
        let parts = (0..<10).flatMap { _ -> [(Part, Double)] in [(.drop, 3), (.calm, 3)] }
        let times = Self.follow(Self.song(parts)).changes.map(\.time)
        #expect(zip(times, times.dropFirst()).allSatisfy { $1 - $0 >= 7.99 }, "\(times)")
    }

    @Test(arguments: [Part.calm, .groove, .drop]) func pauseChangesNothing(part: Part) {
        var f = SectionFollower(sampleRate: 22050)
        let music = Self.song([(part, 20)])
        Self.feed(&f, music)
        let before = f.changes, energy = f.energy
        Self.feed(&f, [Float](repeating: 0, count: 22050 * 15), from: 20)
        #expect(f.changes == before && f.energy == energy)
        Self.feed(&f, music, from: 35)
        #expect(f.changes == before, "\(f.changes)")
    }

    @Test func seekingBackForgetsTheSmoothingButNotTheReference() {
        var f = SectionFollower(sampleRate: 22050)
        Self.feed(&f, Self.song([(.drop, 16), (.calm, 14)]))
        #expect(f.section == .calm)
        // Vissza a csendes rész elejére: a megtartott viszonyítás miatt a csúcs rögtön felismerhető.
        Self.feed(&f, Self.song([(.calm, 3), (.drop, 8)]), from: 5)
        #expect(f.section == .intense, "\(f.changes)")
        #expect(f.changes.map(\.time) == f.changes.map(\.time).sorted())
        #expect((f.changes.last?.time ?? 0) >= 8 && (f.changes.last?.time ?? 99) <= 10.5, "\(f.changes)")
    }

    @Test func energyIsSmoothAndFollowsTheMusic() {
        var f = SectionFollower(sampleRate: 22050)
        let x = Self.song([(.drop, 16), (.calm, 10), (.drop, 8)])
        var values: [Double] = []
        for start in stride(from: 0, to: x.count, by: 2205) {
            f.add(Array(x[start..<min(start + 2205, x.count)]), at: Double(start) / 22050)
            values.append(f.energy)
        }
        #expect(values.allSatisfy { (0...1).contains($0) })
        #expect(zip(values, values.dropFirst()).allSatisfy { abs($1 - $0) < 0.15 })
        #expect(values[150] > values[250] + 0.3)
    }
}
