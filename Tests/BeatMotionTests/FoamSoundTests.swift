import Foundation
import MotionKit
import Testing
@testable import FoamParade

private let music = (0..<4).map { FoamMusic.loop(window: $0) }
private let effects = Dictionary(uniqueKeysWithValues: FoamCue.allCases.map { ($0, FoamEffects.canvas(for: $0)) })
private let loops = Dictionary(uniqueKeysWithValues: FoamLoop.allCases.map { ($0, FoamEffects.canvas(for: $0)) })

private func rms(_ samples: some Collection<Double>) -> Double {
    (samples.reduce(0) { $0 + $1 * $1 } / Double(max(1, samples.count))).squareRoot()
}

private func peak(_ canvas: SoundCanvas) -> Double { max(canvas.left.map(abs).max() ?? 0, canvas.right.map(abs).max() ?? 0) }

/// Teljesítményspektrum Hann-ablakos, félig átfedő szeletek átlagából.
private func spectrum(_ samples: [Double]) -> [Double] {
    let n = 4096
    var power = [Double](repeating: 0, count: n / 2)
    for start in stride(from: 0, to: samples.count - n, by: n / 2) {
        var re = (0..<n).map { samples[start + $0] * (0.5 - 0.5 * cos(2 * .pi * Double($0) / Double(n))) }
        var im = [Double](repeating: 0, count: n)
        var j = 0
        for i in 1..<n {
            var bit = n / 2
            while j & bit != 0 { j ^= bit; bit /= 2 }
            j |= bit
            if i < j { re.swapAt(i, j) }
        }
        var size = 2
        while size <= n {
            let step = -2 * .pi / Double(size)
            for base in stride(from: 0, to: n, by: size) {
                for k in 0..<size / 2 {
                    let c = cos(step * Double(k)), s = sin(step * Double(k)), a = base + k, b = a + size / 2
                    let r = re[b] * c - im[b] * s, m = re[b] * s + im[b] * c
                    re[b] = re[a] - r; im[b] = im[a] - m
                    re[a] += r; im[a] += m
                }
            }
            size *= 2
        }
        for i in 0..<n / 2 { power[i] += re[i] * re[i] + im[i] * im[i] }
    }
    return power
}

private func share(of canvas: SoundCanvas, above frequency: Double) -> Double {
    let power = zip(spectrum(canvas.left), spectrum(canvas.right)).map { $0 + $1 }
    let first = Int(frequency / SoundCanvas.rate * Double(power.count * 2))
    return power[first...].reduce(0, +) / power.reduce(0, +)
}

/// Hangszóró nélküli lejátszó: csak megjegyzi, mit kértek tőle.
@MainActor
private final class MuteVoice: FoamVoice {
    var isPlaying = false
    var currentTime: TimeInterval = 0
    var numberOfLoops = 0
    var volume: Float = 1
    var lastFade: TimeInterval = 0
    func prepareToPlay() -> Bool { true }
    func play() -> Bool { isPlaying = true; return true }
    func stop() { isPlaying = false }
    func setVolume(_ volume: Float, fadeDuration: TimeInterval) { self.volume = volume; lastFade = fadeDuration }
}

@MainActor
private final class Voices {
    var all: [MuteVoice] = []
    func sound() -> FoamSound {
        FoamSound { _ in
            let voice = MuteVoice()
            self.all.append(voice)
            return voice
        }
    }
    var playing: [MuteVoice] { all.filter(\.isPlaying) }
}

@Suite struct FoamSoundTests {
    @Test func mindenJelnekVanHangja() {
        for (cue, sound) in effects {
            let seconds = Double(sound.left.count) / SoundCanvas.rate
            #expect(seconds > 0.1 && seconds <= 3.0, "\(cue)")
            #expect(peak(sound) > 0.3 && peak(sound) <= 0.8, "\(cue)")
            // nem kattan: csöndből indul és csöndbe ér
            for channel in [sound.left, sound.right] {
                #expect(abs(channel.first!) < 0.02 && abs(channel.last!) < 0.02, "\(cue)")
            }
            // gyerekfülnek: kevés az éles tartomány
            if seconds > 0.2 { #expect(share(of: sound, above: 5_000) < 0.05, "\(cue)") }
        }
        for (loop, sound) in loops { #expect(peak(sound) > 0.15 && rms(sound.left) > 0.04, "\(loop)") }
    }

    @Test func semmiNemTorzit() {
        for sound in music + Array(effects.values) + Array(loops.values) {
            for channel in [sound.left, sound.right] {
                #expect(channel.allSatisfy { $0.isFinite })
                #expect(channel.map(abs).max()! <= 1.0)
            }
        }
        // együtt: a leghangosabb zene és a három hurok teljes hangerőn, mintáról mintára összeadva,
        // rá a leghangosabb jel csúcsa a legrosszabb pillanatban
        var base = 0.0
        for track in music {
            for (channel, side) in [(track.left, \SoundCanvas.left), (track.right, \SoundCanvas.right)] {
                var mix = channel.map { $0 * Double(FoamSound.musicVolume) }
                for (loop, sound) in loops {
                    let samples = sound[keyPath: side], gain = Double(FoamSound.volume(loop))
                    for i in mix.indices { mix[i] += samples[i % samples.count] * gain }
                }
                base = max(base, mix.map(abs).max()!)
            }
        }
        let worst = base + effects.values.map(peak).max()! * Double(FoamSound.effectVolume)
        print("zene+hurkok \(base), jellel \(worst)")
        #expect(worst <= 1.0, "\(worst)")
    }

    @Test func aHurkokVarratNelkuliek() {
        for sound in Array(loops.values) + music {
            #expect(sound.wraps)
            for channel in [sound.left, sound.right] {
                let steps = zip(channel.dropFirst(), channel).map { abs($0 - $1) }.sorted()
                #expect(abs(channel.first! - channel.last!) <= steps[steps.count * 99 / 100])
            }
        }
        // a folyamatos hangokban a varratnál sincs lyuk
        for (loop, sound) in loops {
            let window = Int(0.1 * SoundCanvas.rate)
            let seam = rms(sound.left.suffix(window / 2) + sound.left.prefix(window / 2))
            #expect(seam > rms(sound.left) * 0.5 && seam < rms(sound.left) * 1.6, "\(loop): \(seam / rms(sound.left))")
        }
    }

    @Test func aNyikorgasNemBanto() {
        let squeak = loops[.squeak]!
        #expect(share(of: squeak, above: 3_500) < 0.05)
        #expect(peak(squeak) <= 0.25)
    }

    @Test @MainActor func alloKeznelCsend() async {
        #expect(FoamLoop.level(speed: 0) == 0)
        #expect(FoamLoop.level(speed: 0.099) == 0)
        #expect(FoamLoop.level(speed: .nan) == 0)
        #expect(FoamLoop.level(speed: 0.65) > 0.4 && FoamLoop.level(speed: 0.65) < 0.6)
        #expect(FoamLoop.level(speed: 1.2) > 0.999)
        #expect(FoamLoop.level(speed: 9) == 1)

        let voices = Voices()
        let sound = voices.sound()
        await sound.ready()
        for loop in FoamLoop.allCases { sound.loop(loop, level: 0) }
        #expect(voices.playing.isEmpty)
        // mozgó kéz: rámpával indul; megálló kéz: elhallgat és megáll
        sound.loop(.sponge, level: 0.5)
        #expect(voices.playing.count == 1)
        #expect(voices.playing[0].lastFade == 0.08 && voices.playing[0].volume > 0)
        sound.loop(.sponge, level: 0)
        #expect(voices.all.allSatisfy { !$0.isPlaying || $0.volume == 0 })
        try? await Task.sleep(for: .seconds(0.3))
        #expect(voices.playing.isEmpty)
        // a halkulás közben újra mozduló kéz nem hallgat el
        sound.loop(.water, level: 1)
        sound.loop(.water, level: 0)
        sound.loop(.water, level: 1)
        try? await Task.sleep(for: .seconds(0.3))
        #expect(voices.playing.count == 1)
    }

    @Test func azAblakokZenejeKulonbozik() {
        for i in 0..<4 {
            // 8 ütem, 104 BPM
            #expect(music[i].left.count == Int((32.0 * 60 / 104 * SoundCanvas.rate).rounded()))
            for j in i + 1..<4 { #expect(music[i].left != music[j].left) }
        }
        let levels = music.map { rms($0.left + $0.right) }
        #expect(levels[0] > 0.07, "\(levels)")
        for i in 1..<4 { #expect(levels[i] > levels[i - 1] * 1.05, "\(levels)") }
        #expect(FoamMusic.loop(window: 9).left == music[3].left)
    }

    @Test @MainActor func aStopMindentElhallgattat() async {
        let voices = Voices()
        let sound = voices.sound()
        // a kész előtt kért, majd leállított hang később sem indul el
        sound.window(0)
        sound.loop(.sponge, level: 1)
        sound.stop()
        await sound.ready()
        #expect(voices.playing.isEmpty)

        sound.window(0)
        sound.window(1)
        for loop in FoamLoop.allCases { sound.loop(loop, level: 1) }
        for cue in FoamCue.allCases { sound.play(cue) }
        #expect(voices.playing.count == 2 + 3 + FoamCue.allCases.count)
        sound.stop()
        #expect(voices.playing.allSatisfy { $0.volume == 0 })
        try? await Task.sleep(for: .seconds(0.4))
        #expect(voices.playing.isEmpty)

        // utána újra indulhat, és a régi leállítás nem némítja el
        sound.window(1)
        sound.stop()
        sound.window(1)
        sound.play(.bubble)
        sound.loop(.sponge, level: 1)
        try? await Task.sleep(for: .seconds(0.4))
        #expect(voices.playing.count == 3)
    }
}
