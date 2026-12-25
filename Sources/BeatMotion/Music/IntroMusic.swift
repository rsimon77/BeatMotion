import BeatCore
import Foundation
import MotionKit

/// Az indító intro saját zenéje: kódból szintetizált, 125 BPM, tíz ütem, minta és ismert dallam nélkül.
///
/// Ütemek: 0–4 felvezetés (lábdob, emelkedő futam, zaj, pergőtremoló), 4-nél robbanás (basszus,
/// akkordok, taps a gyenge ütésrészeken), 8-nál záró ütés, ami a 10. ütemre teljesen elhal.
enum IntroMusic {
    static let sampleRate = 44_100.0

    typealias Stereo = StereoSound

    static func render(sampleRate: Double = IntroMusic.sampleRate) -> Stereo {
        var mix = Mixer(rate: sampleRate, seconds: IntroTimeline.duration)
        let beat = IntroTimeline.beat
        func at(_ beats: Double) -> Double { beats * beat }

        // lábdob minden ütésen, a záró ütésen a legnagyobb
        for i in 0...8 { mix.kick(at: at(Double(i)), gain: i == 4 || i == 8 ? 1.15 : 0.95) }

        // felvezetés: emelkedő tizenhatodok (A-moll ötfokú), egyre hangosabban
        let rise = [57, 60, 62, 64, 67, 69, 72, 74, 76, 79, 81, 84, 86, 88, 91, 93]
        for (i, note) in rise.enumerated() {
            mix.pluck(note, at: at(Double(i) / 4), length: 0.16, gain: 0.13 + 0.010 * Double(i), pan: i % 2 == 0 ? -0.5 : 0.5)
        }
        // a három felirat alá egy-egy rövid jelzés, egyre magasabban
        for (i, chord) in [[64, 69, 72], [67, 72, 76], [71, 74, 79]].enumerated() {
            mix.stab(chord, at: at(Double(i + 1)), length: 0.22, gain: 0.26)
        }
        mix.riser(from: 0, to: at(4), gain: 0.22)
        // pergő az utolsó ütemben, sűrűsödve
        for (i, offset) in [3.0, 3.25, 3.5, 3.625, 3.75, 3.875].enumerated() {
            mix.snare(at: at(offset), gain: 0.22 + 0.05 * Double(i))
        }

        // robbanás: F–G, a végén C
        mix.crash(at: at(4), length: 1.1, gain: 0.30)
        let bass = [41, 41, 43, 43]
        let chords = [[65, 69, 72, 77], [65, 69, 72, 77], [67, 71, 74, 79], [67, 71, 74, 79]]
        for i in 0..<4 {
            let start = 4 + Double(i)
            // a basszus kikerüli a lábdobot, ettől lüktet
            mix.bass(bass[i], at: at(start + 0.25), length: beat * 0.22, gain: 0.34)
            mix.bass(bass[i] + 12, at: at(start + 0.5), length: beat * 0.36, gain: 0.30)
            mix.stab(chords[i], at: at(start), length: 0.20, gain: 0.30)
            mix.stab(chords[i], at: at(start + 0.5), length: 0.14, gain: 0.22)
            mix.clap(at: at(start + 0.5), gain: 0.34)
        }
        for (note, offset) in [(84, 4.0), (81, 4.75), (84, 5.5), (86, 6.0), (83, 6.75), (86, 7.25), (89, 7.5), (91, 7.75)] {
            mix.pluck(note, at: at(offset), length: 0.22, gain: 0.20, pan: offset.truncatingRemainder(dividingBy: 1) == 0 ? -0.3 : 0.3)
        }

        // záró akkord, hosszan cseng
        mix.crash(at: at(8), length: 0.9, gain: 0.26)
        mix.clap(at: at(8), gain: 0.30)
        mix.stab([60, 64, 67, 72, 76, 84], at: at(8), length: at(2), gain: 0.44)
        mix.bass(36, at: at(8) + 0.09, length: at(2), gain: 0.26)

        return mix.master(fadeFrom: at(8.8))
    }

    /// Táncolható folytatás a demóvideóhoz, ugyanezekkel a hangszerekkel.
    /// - Parameters:
    ///   - finale: ezen az ütésen a záró akkord; utána már csak cseng.
    ///   - change: itt lép szintet a játékos: rövid felvezetés, majd sűrűbb kíséret.
    static func groove(finale: Int, change: Int, seconds: Double) -> Stereo {
        var mix = Mixer(rate: sampleRate, seconds: seconds)
        let beat = IntroTimeline.beat
        func at(_ beats: Double) -> Double { beats * beat }
        // Am – F – C – G
        let roots = [45, 41, 48, 43]
        let chords = [[57, 60, 64, 69], [57, 60, 65, 69], [55, 60, 64, 67], [55, 59, 62, 67]]
        let line = [0, 2, 3, 2, 1, 3, 2, 3]
        for b in 0..<finale {
            let start = Double(b), bar = b / 4 % 4, isBreak = b >= change - 4 && b < change, isFull = b >= change
            if b == 0 || b == change { mix.crash(at: at(start), length: 1.1, gain: 0.26) }
            if !isBreak || b % 2 == 0 { mix.kick(at: at(start), gain: 1) }
            if b % 2 == 1, !isBreak { mix.clap(at: at(start), gain: 0.36) }
            if isBreak { for k in 0..<4 { mix.snare(at: at(start + Double(k) / 4), gain: 0.10 + 0.05 * Double(b - change + 4)) } }
            if !isBreak {
                mix.snare(at: at(start + 0.5), gain: 0.10)
                mix.bass(roots[bar], at: at(start + 0.5), length: beat * 0.38, gain: 0.36)
                if b % 4 == 3 { mix.bass(roots[bar] + 12, at: at(start + 0.75), length: beat * 0.2, gain: 0.26) }
            }
            if b % 4 == 0 || (b % 4 == 1 && isFull) { mix.stab(chords[bar], at: at(start + (b % 4 == 1 ? 0.5 : 0)), length: 0.26, gain: 0.28) }
            for k in 0..<(isFull ? 4 : 2) {
                let step = Double(k) / (isFull ? 4 : 2)
                let note = chords[bar][line[(b * 2 + k) % 8]] + (isFull && k % 2 == 1 ? 24 : 12)
                mix.pluck(note, at: at(start + step), length: 0.22, gain: 0.17, pan: k % 2 == 0 ? -0.45 : 0.45)
            }
        }
        mix.riser(from: at(Double(change - 4)), to: at(Double(change)), gain: 0.2)
        let end = at(Double(finale))
        mix.kick(at: end, gain: 1.15)
        mix.crash(at: end, length: 1.6, gain: 0.28)
        mix.stab([57, 60, 64, 69, 72, 76], at: end, length: 3, gain: 0.42)
        mix.bass(45, at: end + 0.05, length: 2.4, gain: 0.26)
        return mix.master(fadeFrom: seconds - 1.2)
    }

    static func wav(_ music: Stereo, sampleRate: Double = IntroMusic.sampleRate) -> Data { music.wav(sampleRate: sampleRate) }
}

/// Egyszerű hangszerek két csatornára; minden determinisztikus.
private struct Mixer {
    let rate: Double
    var left: [Double]
    var right: [Double]
    private var rng = SplitMix64(seed: 125)

    init(rate: Double, seconds: Double) {
        self.rate = rate
        let count = Int((rate * seconds).rounded())
        left = Array(repeating: 0, count: count)
        right = left
    }

    private mutating func noise() -> Double { Double(rng.next() >> 11) * 0x1p-52 - 1 }

    private static func frequency(_ note: Int) -> Double { 440 * pow(2, Double(note - 69) / 12) }

    /// A `voice` a megszólalás óta eltelt időből adja a két csatorna mintáját; a széleit lesimítjuk.
    private mutating func add(at start: Double, length: Double, _ voice: (inout Mixer, Double) -> (Double, Double)) {
        let first = Int((start * rate).rounded()), count = Int(length * rate)
        for i in 0..<count where first + i >= 0 && first + i < left.count {
            let t = Double(i) / rate
            let edge = min(1, t / 0.002) * min(1, (length - t) / 0.012)
            let (l, r) = voice(&self, t)
            left[first + i] += l * edge
            right[first + i] += r * edge
        }
    }

    mutating func kick(at start: Double, gain: Double) {
        add(at: start, length: 0.32) { _, t in
            // gyorsan lecsúszó szinusz, az elején koppanás
            let phase = 2 * .pi * (52 * t + 110 * 0.03 * (1 - exp(-t / 0.03)))
            let v = (sin(phase) * exp(-t / 0.11) + 0.25 * sin(2 * .pi * 1800 * t) * exp(-t / 0.004)) * gain
            return (v, v)
        }
    }

    mutating func snare(at start: Double, gain: Double) {
        var last = 0.0
        add(at: start, length: 0.11) { mix, t in
            let n = mix.noise()
            let bright = n - last
            last = n
            let v = (bright * 0.7 + 0.4 * sin(2 * .pi * 210 * t)) * exp(-t / 0.035) * gain
            return (v, v)
        }
    }

    mutating func clap(at start: Double, gain: Double) {
        var low = 0.0, last = 0.0
        add(at: start, length: 0.18) { mix, t in
            // három gyors csattanás, majd rövid visszhang
            let burst = t < 0.03 ? exp(-t.truncatingRemainder(dividingBy: 0.01) / 0.003) : exp(-(t - 0.03) / 0.04)
            let n = mix.noise()
            low += 0.35 * (n - low)
            let v = (low - last * 0.6) * burst * gain * 1.8
            last = low
            return (v, v * 0.92)
        }
    }

    mutating func crash(at start: Double, length: Double, gain: Double) {
        var lastL = 0.0, lastR = 0.0
        add(at: start, length: length) { mix, t in
            let l = mix.noise(), r = mix.noise()
            let envelope = exp(-t / (length * 0.28)) * gain
            let out = ((l - lastL) * envelope * 0.6, (r - lastR) * envelope * 0.6)
            lastL = l
            lastR = r
            return out
        }
    }

    /// Emelkedő zaj: a szűrő nyílik, a hang erősödik.
    mutating func riser(from: Double, to: Double, gain: Double) {
        var lowL = 0.0, lowR = 0.0
        add(at: from, length: to - from) { mix, t in
            let p = t / (to - from)
            let k = 0.02 + 0.5 * p * p * p
            lowL += k * (mix.noise() - lowL)
            lowR += k * (mix.noise() - lowR)
            // a lábdob után visszahúzódik, hogy az ütés tisztán szóljon
            let since = t.truncatingRemainder(dividingBy: IntroTimeline.beat)
            let duck = min(1, 0.15 + since / 0.2)
            let envelope = p * p * gain * duck
            return (lowL * envelope * 2, lowR * envelope * 2)
        }
    }

    mutating func pluck(_ note: Int, at start: Double, length: Double, gain: Double, pan: Double) {
        let f = Self.frequency(note)
        add(at: start, length: length) { _, t in
            let phase = 2 * .pi * f * t
            // négyszögjel-szerű, de lágy, a felhangok gyorsabban halnak el
            let v = (sin(phase) + 0.35 * sin(3 * phase) * exp(-t / 0.05) + 0.2 * sin(2 * phase))
                * exp(-t / (length * 0.45)) * gain
            return (v * (1 - pan * 0.6), v * (1 + pan * 0.6))
        }
    }

    /// Fényes szintiakkord: hangonként két, kissé elhangolt fűrészjel, a két oldalon másképp.
    mutating func stab(_ notes: [Int], at start: Double, length: Double, gain: Double) {
        var lowL = 0.0, lowR = 0.0
        let rate = rate
        add(at: start, length: length) { _, t in
            var l = 0.0, r = 0.0
            for note in notes {
                let f = Self.frequency(note)
                let a = (f * 0.996 * t).truncatingRemainder(dividingBy: 1) * 2 - 1
                let b = (f * 1.004 * t).truncatingRemainder(dividingBy: 1) * 2 - 1
                l += a * 0.8 + b * 0.3
                r += b * 0.8 + a * 0.3
            }
            let cutoff = 1200 + 6000 * exp(-t / 0.12)
            let k = 1 - exp(-2 * .pi * cutoff / rate)
            lowL += k * (l - lowL)
            lowR += k * (r - lowR)
            let envelope = exp(-t / (length * 0.55)) * gain / Double(notes.count).squareRoot()
            return (lowL * envelope, lowR * envelope)
        }
    }

    mutating func bass(_ note: Int, at start: Double, length: Double, gain: Double) {
        let f = Self.frequency(note)
        add(at: start, length: length) { _, t in
            let phase = 2 * .pi * f * t
            let v = tanh(1.6 * (sin(phase) + 0.4 * sin(2 * phase))) * min(1, t / 0.008) * exp(-t / (length * 0.9)) * gain
            return (v, v)
        }
    }

    /// Lágy határolás 0,9 alá, az elején és a végén teljes csönd.
    func master(fadeFrom: Double) -> IntroMusic.Stereo {
        let end = Double(left.count) / rate - 0.01
        func finish(_ samples: [Double]) -> [Float] {
            samples.enumerated().map { i, sample in
                let t = Double(i) / rate
                let out = t < fadeFrom ? 1 : max(0, (end - t) / (end - fadeFrom))
                let into = min(1, t / 0.002)
                return Float(0.89 * tanh(sample * 1.1) * into * out * out)
            }
        }
        return IntroMusic.Stereo(left: finish(left), right: finish(right))
    }
}
