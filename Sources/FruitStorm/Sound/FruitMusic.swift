import Foundation
import MotionKit

/// A Gyümölcsvihar saját, kódból szintetizált trópusi zenéje (marimba és ütősök): minta és ismert dallam nélkül.
///
/// Mindhárom hullám nyolcütemes, varrat nélküli hurok ugyanarra a C-dúr témára; hullámonként teltebb.
enum FruitMusic {
    /// Negyed per perc.
    static let tempo = 112.0
    static let bars = 8

    /// Ütemenként egy akkord: C, F, G, C, Am, F, G, C.
    private static let chords: [[Int]] = [
        [60, 64, 67], [60, 65, 69], [59, 62, 67], [60, 64, 67],
        [60, 64, 69], [60, 65, 69], [59, 62, 67], [60, 64, 67],
    ]
    private static let roots = [48, 41, 43, 48, 45, 41, 43, 48]

    /// A téma ütemenként: (negyed az ütemben, hang, hossz). Az utolsó ütem vége visszavezet az elejére.
    private static let melody: [[(Double, Int, Double)]] = [
        [(0, 76, 0.5), (0.75, 79, 0.5), (1.5, 76, 0.5), (2, 72, 0.5), (3, 74, 0.5), (3.5, 76, 0.5)],
        [(0, 77, 1), (1.5, 81, 0.5), (2.5, 77, 0.5), (3, 76, 0.5), (3.5, 74, 0.5)],
        [(0, 74, 0.5), (0.75, 79, 0.5), (1.5, 83, 1), (3, 81, 0.5), (3.5, 79, 0.5)],
        [(0, 76, 1.5), (2, 67, 0.5), (2.5, 72, 0.5), (3, 76, 1)],
        [(0, 81, 0.5), (0.75, 84, 0.5), (1.5, 81, 0.5), (2, 76, 1), (3.5, 79, 0.5)],
        [(0, 81, 0.5), (0.5, 79, 0.5), (1.5, 77, 1), (3, 72, 0.5), (3.5, 74, 0.5)],
        [(0, 79, 0.75), (0.75, 77, 0.75), (1.5, 74, 0.5), (2.5, 71, 0.5), (3, 74, 0.5), (3.5, 79, 0.5)],
        [(0, 72, 1.5), (1.5, 76, 0.5), (2, 72, 1), (3, 67, 0.5), (3.5, 74, 0.5)],
    ]

    /// `wave` 0-tól számít; a határon kívüli érték a szélső sávot adja.
    static func loop(wave: Int) -> SoundCanvas {
        let wave = min(2, max(0, wave))
        let beat = 60 / tempo
        var voices = SoundCanvas(seconds: Double(bars * 4) * beat, wraps: true)
        var low = voices
        var noise = Noise(UInt64(41 + wave))
        func at(_ beats: Double) -> Double { beats * beat }

        for (bar, chord) in chords.enumerated() {
            let start = Double(bar * 4), root = roots[bar]

            // tresillo basszus (3+3+2), alapból ez viszi a ringást
            for (b, up) in [(0.0, 0), (1.5, 7), (3, 12)] {
                bass(&low, root + up, at: at(start + b), gain: 0.3)
            }
            for i in 0..<8 {
                shaker(&voices, &noise, at: at(start + Double(i) / 2), gain: i % 2 == 1 ? 0.09 : 0.045)
            }
            for (b, note, length) in melody[bar] {
                marimba(&voices, note, at: at(start + b), length: at(length) + 0.25, gain: 0.3, pan: -0.15)
                // a harmadik hullámban acéldob kettőzi a témát
                if wave == 2 { steelpan(&voices, note - 12, at: at(start + b), gain: 0.14, pan: 0.35) }
            }

            guard wave > 0 else { continue }
            // konga és klávé, ellenütemes marimba-akkordok
            for (b, pitch) in [(1.0, 220.0), (1.75, 220), (2.5, 165), (3.5, 196)] {
                conga(&voices, pitch, at: at(start + b), gain: 0.22, pan: -0.45)
            }
            for b in bar % 2 == 0 ? [0.0, 1.5, 3] : [1.0, 2] { clave(&voices, at: at(start + b), gain: 0.09) }
            for b in [0.5, 1.5, 2.5, 3.5] {
                for note in chord { marimba(&voices, note, at: at(start + b), length: 0.3, gain: 0.075, pan: 0.5) }
            }

            guard wave > 1 else { continue }
            for b in 0..<4 { kick(&low, at: at(start + Double(b)), gain: 0.36) }
            for i in 0..<16 where i % 2 == 1 { shaker(&voices, &noise, at: at(start + Double(i) / 4), gain: 0.05) }
            for (b, f) in [(0.5, 880.0), (0.75, 660), (2.0, 880), (3.25, 660)] {
                agogo(&voices, f, at: at(start + b), gain: 0.06)
            }
        }
        // átvezetés a varraton: felfutó marimba, a lecsengése az elejére fordul
        for (i, note) in [67, 71, 74, 79].enumerated() {
            marimba(&voices, note, at: at(31 + Double(i) / 4), length: 0.6, gain: 0.1 + 0.02 * Double(wave), pan: 0.2)
        }

        voices.echo(delay: at(0.75), gain: 0.22, repeats: 2)
        voices.mix(low, gain: 0.8)
        return leveled(voices, rms: [0.09, 0.105, 0.12][wave])
    }

    /// A kért átlagos hangerőre hozza, de a csúcs 0,9 fölé nem mehet.
    private static func leveled(_ canvas: SoundCanvas, rms target: Double) -> SoundCanvas {
        let samples = canvas.left + canvas.right
        let rms = (samples.reduce(0) { $0 + $1 * $1 } / Double(samples.count)).squareRoot()
        let top = samples.map(abs).max() ?? 0
        guard rms > 0 else { return canvas }
        // csak egyszerű erősítés: a vászon hurok marad, a varrat nem változik
        var out = SoundCanvas(seconds: Double(canvas.left.count) / SoundCanvas.rate, wraps: canvas.wraps)
        out.mix(canvas, gain: min(target / rms, 0.9 / top))
        return out
    }

    // MARK: Hangszerek

    /// Fa lapocska: alaphang és a gyorsan elhaló negyedik felhang.
    static func marimba(_ canvas: inout SoundCanvas, _ note: Int, at start: Double, length: Double, gain: Double, pan: Double = 0) {
        let f = SoundCanvas.frequency(note)
        canvas.add(at: start, length: length, gain: gain, pan: pan, release: 0.06) { t in
            sin(2 * .pi * f * t) * exp(-t / 0.22) + 0.35 * sin(2 * .pi * 4 * f * t) * exp(-t / 0.035)
        }
    }

    /// Acéldob: kettős alaphang lebegéssel, erős oktávval.
    static func steelpan(_ canvas: inout SoundCanvas, _ note: Int, at start: Double, gain: Double, pan: Double = 0) {
        let f = SoundCanvas.frequency(note)
        canvas.add(at: start, length: 0.55, gain: gain, pan: pan, attack: 0.006, release: 0.08) { t in
            let phase = glide(t, from: f * 1.015, to: f, time: 0.03)
            return (sin(phase) + 0.6 * sin(2.003 * phase) * exp(-t / 0.15) + 0.25 * sin(2.99 * phase) * exp(-t / 0.08))
                * exp(-t / 0.2)
        }
    }

    private static func bass(_ canvas: inout SoundCanvas, _ note: Int, at start: Double, gain: Double) {
        let f = SoundCanvas.frequency(note)
        canvas.add(at: start, length: 0.5, gain: gain, attack: 0.008, release: 0.08) { t in
            let phase = 2 * .pi * f * t
            return (sin(phase) + 0.4 * sin(2 * phase)) * exp(-t / 0.25)
        }
    }

    static func conga(_ canvas: inout SoundCanvas, _ pitch: Double, at start: Double, gain: Double, pan: Double = 0) {
        canvas.add(at: start, length: 0.22, gain: gain, pan: pan, release: 0.04) { t in
            sin(glide(t, from: pitch * 1.5, to: pitch, time: 0.012)) * exp(-t / 0.07)
        }
    }

    private static func clave(_ canvas: inout SoundCanvas, at start: Double, gain: Double) {
        canvas.add(at: start, length: 0.08, gain: gain, pan: 0.4) { t in
            sin(2 * .pi * 2_450 * t) * exp(-t / 0.018)
        }
    }

    private static func agogo(_ canvas: inout SoundCanvas, _ f: Double, at start: Double, gain: Double) {
        canvas.add(at: start, length: 0.2, gain: gain, pan: -0.3) { t in
            (sin(2 * .pi * f * t) + 0.5 * sin(2 * .pi * f * 2.76 * t)) * exp(-t / 0.05)
        }
    }

    private static func kick(_ canvas: inout SoundCanvas, at start: Double, gain: Double) {
        canvas.add(at: start, length: 0.26, gain: gain, attack: 0.004, release: 0.05) { t in
            sin(glide(t, from: 140, to: 55, time: 0.035)) * exp(-t / 0.085)
        }
    }

    private static func shaker(_ canvas: inout SoundCanvas, _ noise: inout Noise, at start: Double, gain: Double) {
        var last = 0.0, low = 0.0
        canvas.add(at: start, length: 0.07, gain: gain, pan: 0.3, attack: 0.008) { t in
            let n = noise.next()
            low += 0.5 * (n - last - low)
            last = n
            return low * exp(-t / 0.022)
        }
    }
}
