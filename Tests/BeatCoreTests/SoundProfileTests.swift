import Foundation
import Testing
@testable import BeatCore

@Suite struct SoundProfileTests {
    func tone(_ hz: Double, gain: Double = 0.3) -> [Float] {
        (0..<22050 * 8).map { Float(gain * sin(2 * .pi * hz * Double($0) / 22050)) }
    }
    func profile(_ x: [Float], bpm: Double = 120) -> SoundProfile { SoundProfile.analyze(samples: x, sampleRate: 22050, bpm: bpm) }

    @Test func deepSoundHasMoreBass() { #expect(profile(tone(60)).bass > profile(tone(1000)).bass + 0.4) }
    @Test func highSoundIsBrighter() { #expect(profile(tone(6000)).brightness > profile(tone(300)).brightness + 0.4) }

    @Test func drumsArePunchierThanASustainedTone() {
        let drums = profile(drumLoop(beats: steadyBeats(120, offset: 0.2, duration: 8), duration: 8))
        #expect(drums.punch > profile(tone(300)).punch + 0.3)
    }

    @Test func fasterMusicHasMoreEnergy() {
        #expect(profile(tone(300), bpm: 160).energy > profile(tone(300), bpm: 70).energy)
    }

    /// YouTube-nál a hangerő bármi lehet, a látvány nem függhet tőle.
    @Test func volumeDoesNotMatter() {
        let loud = drumLoop(beats: steadyBeats(120, offset: 0.2, duration: 8), duration: 8)
        let a = profile(loud), b = profile(loud.map { $0 * 0.1 })
        #expect(abs(a.bass - b.bass) < 0.02 && abs(a.brightness - b.brightness) < 0.02 && abs(a.punch - b.punch) < 0.02)
    }

    @Test func valuesStayInRange() {
        for x in [tone(60), tone(8000), [Float](repeating: 0, count: 22050 * 8), []] {
            let p = profile(x)
            for v in [p.energy, p.bass, p.brightness, p.punch] { #expect(v >= 0 && v <= 1) }
        }
    }
}
