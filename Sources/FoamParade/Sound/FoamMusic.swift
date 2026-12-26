import Foundation
import MotionKit

/// A Habparádé saját, füttyös-basszusos zenéje, kódból szintetizálva: minta és ismert dallam nélkül.
///
/// Négy, egyforma hosszú, nyolcütemes hurok ugyanarra a G-dúr témára; ablakonként eggyel több hangszer:
/// fütty és basszus, majd ukulele, ütősök, végül harangjáték.
enum FoamMusic {
    /// Negyed per perc.
    static let tempo = 104.0
    static let bars = 8

    /// Ütemenként egy akkord: G, Em, C, D, G, C, Am, D.
    private static let chords: [[Int]] = [
        [59, 62, 67], [59, 64, 67], [60, 64, 67], [57, 62, 66],
        [59, 62, 67], [60, 64, 67], [57, 60, 64], [57, 62, 66],
    ]
    private static let roots = [43, 40, 48, 50, 43, 48, 45, 50]

    /// A téma ütemenként: (negyed az ütemben, hang, hossz).
    private static let melody: [[(Double, Int, Double)]] = [
        [(0, 79, 0.5), (0.5, 83, 0.5), (1.5, 86, 1), (3, 83, 0.5), (3.5, 81, 0.5)],
        [(0, 79, 1.5), (2, 76, 0.5), (2.5, 79, 0.5), (3, 83, 0.75)],
        [(0, 84, 0.75), (0.75, 83, 0.25), (1, 84, 0.5), (2, 88, 1), (3.5, 84, 0.5)],
        [(0, 86, 1.5), (2, 81, 0.5), (2.5, 78, 0.5), (3, 81, 0.75)],
        [(0, 83, 0.5), (0.5, 86, 0.5), (1, 83, 0.5), (2, 79, 1), (3, 74, 0.5), (3.5, 79, 0.5)],
        [(0, 76, 0.5), (0.5, 79, 0.5), (1.5, 84, 1), (3, 83, 0.5), (3.5, 81, 0.5)],
        [(0, 81, 0.5), (0.75, 84, 0.5), (1.5, 81, 0.5), (2, 76, 0.75), (3, 81, 0.5), (3.5, 83, 0.5)],
        [(0, 86, 0.75), (1, 81, 0.5), (1.5, 78, 0.5), (2, 79, 1.5)],
    ]

    /// `window` 0-tól számít; a határon kívüli érték a szélső sávot adja.
    static func loop(window: Int) -> SoundCanvas {
        let window = min(3, max(0, window))
        let beat = 60 / tempo
        var voices = SoundCanvas(seconds: Double(bars * 4) * beat, wraps: true)
        var low = voices
        var noise = Noise(UInt64(71 + window))
        func at(_ beats: Double) -> Double { beats * beat }

        for (bar, chord) in chords.enumerated() {
            let start = Double(bar * 4), root = roots[bar]

            // lépegető basszus: alap, kvint, alap, átvezető
            for (b, up, length) in [(0.0, 0, 0.9), (1.5, 0, 0.4), (2, 7, 0.9), (3.5, 4, 0.4)] {
                bass(&low, root + (up == 4 && (bar == 1 || bar == 6) ? 3 : up), at: at(start + b), length: at(length), gain: 0.34)
            }
            for (b, note, length) in melody[bar] {
                whistle(&voices, &noise, note, at: at(start + b), length: at(length) + 0.06, gain: 0.2, pan: -0.1)
            }

            guard window > 0 else { continue }
            // ukulele az ellenütemen, kissé elhúzva
            for b in [1.0, 2.5, 3.0] {
                for (i, note) in chord.enumerated() {
                    pluck(&voices, note, at: at(start + b) + 0.014 * Double(i), gain: 0.085, pan: 0.45)
                }
            }

            guard window > 1 else { continue }
            for i in 0..<8 { shaker(&voices, &noise, at: at(start + Double(i) / 2), gain: i % 2 == 1 ? 0.14 : 0.07) }
            for b in [0.0, 2] { kick(&low, at: at(start + b), gain: 0.3) }
            for b in [1.0, 3] { woodblock(&voices, at: at(start + b), gain: 0.09) }

            guard window > 2 else { continue }
            // harangjáték: szellős felbontás a dallam alatt
            for (i, b) in [0.5, 1.5, 2.0, 3.0].enumerated() {
                chime(&voices, chord[[0, 1, 2, 1][i]] + 24, at: at(start + b), gain: 0.07, pan: i % 2 == 0 ? -0.5 : 0.5)
            }
        }

        voices.echo(delay: at(0.75), gain: 0.18, repeats: 2)
        voices.mix(low, gain: 0.8)
        voices.lowPass(7_000, poles: 1)
        return leveled(voices, rms: [0.085, 0.095, 0.105, 0.115][window])
    }

    /// Egyszerű erősítés a kért átlagos hangerőre (a csúcs legfeljebb 0,75): a hurok varrata nem változik.
    private static func leveled(_ canvas: SoundCanvas, rms target: Double) -> SoundCanvas {
        let samples = canvas.left + canvas.right
        let rms = (samples.reduce(0) { $0 + $1 * $1 } / Double(samples.count)).squareRoot()
        let top = samples.map(abs).max() ?? 0
        guard rms > 0 else { return canvas }
        var out = SoundCanvas(seconds: Double(canvas.left.count) / SoundCanvas.rate, wraps: canvas.wraps)
        out.mix(canvas, gain: min(target / rms, 0.75 / top))
        return out
    }

    // MARK: Hangszerek

    /// Fütty: tiszta szinusz alulról becsúszva, késve induló vibratóval és egy kevés levegővel.
    static func whistle(_ canvas: inout SoundCanvas, _ noise: inout Noise, _ note: Int, at start: Double, length: Double,
                        gain: Double, pan: Double = 0) {
        let f = SoundCanvas.frequency(note)
        var air = 0.0
        canvas.add(at: start, length: length, gain: gain, pan: pan, attack: 0.03, release: 0.07) { t in
            air += 0.2 * (noise.next() - air)
            let vibrato = 0.9 * min(1, max(0, (t - 0.12) / 0.2)) * sin(2 * .pi * 5.5 * t)
            let phase = glide(t, from: f * 0.95, to: f, time: 0.025) + vibrato
            return (sin(phase) + 0.05 * sin(2 * phase) + 0.12 * air) * (0.75 + 0.25 * exp(-t / 0.15))
        }
    }

    /// Harang: alaphang és egy gyorsan elhaló, nem egész felhang.
    static func chime(_ canvas: inout SoundCanvas, _ note: Int, at start: Double, gain: Double, pan: Double = 0) {
        let f = SoundCanvas.frequency(note)
        canvas.add(at: start, length: 0.6, gain: gain, pan: pan, attack: 0.005, release: 0.1) { t in
            sin(2 * .pi * f * t) * exp(-t / 0.2) + 0.2 * sin(2 * .pi * 2.76 * f * t) * exp(-t / 0.04)
        }
    }

    /// Ukulele: pengetett húr, a felhangok hamarabb halnak el.
    private static func pluck(_ canvas: inout SoundCanvas, _ note: Int, at start: Double, gain: Double, pan: Double) {
        let f = SoundCanvas.frequency(note)
        canvas.add(at: start, length: 0.34, gain: gain, pan: pan, attack: 0.004, release: 0.06) { t in
            let phase = 2 * .pi * f * t
            return sin(phase) * exp(-t / 0.13) + 0.45 * sin(2 * phase) * exp(-t / 0.07) + 0.25 * sin(3 * phase) * exp(-t / 0.04)
        }
    }

    private static func bass(_ canvas: inout SoundCanvas, _ note: Int, at start: Double, length: Double, gain: Double) {
        let f = SoundCanvas.frequency(note)
        canvas.add(at: start, length: length, gain: gain, attack: 0.01, release: 0.07) { t in
            let phase = 2 * .pi * f * t
            return (sin(phase) + 0.45 * sin(2 * phase) * exp(-t / 0.2) + 0.12 * sin(3 * phase) * exp(-t / 0.08)) * exp(-t / 0.4)
        }
    }

    private static func kick(_ canvas: inout SoundCanvas, at start: Double, gain: Double) {
        canvas.add(at: start, length: 0.24, gain: gain, attack: 0.005, release: 0.05) { t in
            sin(glide(t, from: 120, to: 55, time: 0.035)) * exp(-t / 0.08)
        }
    }

    private static func woodblock(_ canvas: inout SoundCanvas, at start: Double, gain: Double) {
        canvas.add(at: start, length: 0.09, gain: gain, pan: -0.4) { t in
            (sin(2 * .pi * 880 * t) + 0.4 * sin(2 * .pi * 1_320 * t)) * exp(-t / 0.018)
        }
    }

    private static func shaker(_ canvas: inout SoundCanvas, _ noise: inout Noise, at start: Double, gain: Double) {
        var last = 0.0, low = 0.0
        canvas.add(at: start, length: 0.08, gain: gain, pan: 0.3, attack: 0.012) { t in
            let n = noise.next()
            low += 0.4 * (n - last - low)
            last = n
            return low * exp(-t / 0.022)
        }
    }
}
