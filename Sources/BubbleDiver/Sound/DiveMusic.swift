import Foundation
import MotionKit

/// A Buborékbúvár saját, kódból szintetizált víz alatti zenéje: minta és ismert dallam nélkül.
///
/// Mind a négy sáv nyolcütemes, varrat nélküli hurok ugyanarra a D-dór témára. A hullámokkal gyorsul
/// és sűrűsödik; a `calm` a menü és az eredmény alatt szól.
enum DiveMusic {
    enum Track: CaseIterable, Sendable {
        case calm, wave1, wave2, wave3

        /// Negyed per perc.
        var tempo: Double {
            switch self {
            case .calm: 72
            case .wave1: 96
            case .wave2: 108
            case .wave3: 122
            }
        }
    }

    struct Note: Equatable, Sendable {
        /// A hurok elejétől, negyedekben.
        var beat: Double
        var note: Int
        var length: Double
    }

    static let sampleRate = SoundCanvas.rate
    static let bars = 8

    /// Ütemenként egy akkord: Dm7, G, Dm7, G, Fmaj7, C, Em7, Am7.
    static let chords: [[Int]] = [
        [50, 57, 60, 65], [55, 59, 62, 67], [50, 57, 60, 65], [55, 59, 62, 67],
        [53, 57, 60, 64], [48, 55, 60, 64], [52, 55, 59, 62], [57, 60, 64, 67],
    ]
    private static let roots = [38, 43, 38, 43, 41, 36, 40, 45]

    /// A téma: kérdés és válasz, a végén visszavezet az elejére.
    static let melody: [Note] = [
        [(0, 62, 0.5), (0.5, 65, 0.5), (1, 69, 1.5), (2.5, 67, 0.5), (3, 69, 1)],
        [(0, 71, 1.5), (1.5, 69, 0.5), (2, 67, 1), (3, 62, 1)],
        [(0, 65, 0.5), (0.5, 69, 0.5), (1, 74, 1.5), (2.5, 72, 0.5), (3, 69, 1)],
        [(0, 71, 0.5), (0.5, 72, 0.5), (1, 71, 0.5), (1.5, 67, 2)],
        [(0, 72, 1.5), (1.5, 69, 0.5), (2, 65, 1), (3, 69, 1)],
        [(0, 67, 1.5), (1.5, 64, 0.5), (2, 67, 1), (3, 72, 1)],
        [(0, 71, 1), (1, 67, 0.5), (1.5, 64, 0.5), (2, 67, 1), (3, 71, 1)],
        [(0, 69, 1.5), (1.5, 72, 0.5), (2, 64, 1), (3, 64, 0.5), (3.5, 60, 0.5)],
    ].enumerated().flatMap { bar, notes in notes.map { Note(beat: Double(bar * 4) + $0.0, note: $0.1, length: $0.2) } }

    static func render(_ track: Track) -> StereoSound {
        let beat = 60 / track.tempo, seconds = Double(bars * 4) * beat
        var pad = SoundCanvas(seconds: seconds, wraps: true)
        var voices = pad, low = pad
        var noise = Noise(UInt64(track.tempo))
        func at(_ beats: Double) -> Double { beats * beat }

        for (bar, chord) in chords.enumerated() {
            let start = Double(bar * 4)
            pads(&pad, chord, at: at(start), length: at(4), gain: track == .calm ? 0.11 : 0.075)
            switch track {
            case .calm:
                bass(&low, roots[bar], at: at(start), length: at(3.6), gain: 0.14)
            case .wave1:
                for b in [0.0, 2] { bass(&low, roots[bar], at: at(start + b), length: at(1.6), gain: 0.24) }
                for b in [0.0, 2] { kick(&low, at: at(start + b), gain: 0.34) }
                for b in 0..<4 { shaker(&voices, &noise, at: at(start + Double(b) + 0.5), gain: 0.05) }
                for (i, step) in [0, 1, 2, 3].enumerated() {
                    mallet(&voices, chord[step] + 12, at: at(start + Double(i) + 0.5), gain: 0.09, pan: i % 2 == 0 ? -0.6 : 0.6)
                }
            case .wave2:
                for (b, up) in [(0.0, 0), (1.5, 12), (2, 0), (3, 7)] {
                    bass(&low, roots[bar] + up, at: at(start + b), length: at(0.8), gain: 0.23)
                }
                for b in [0.0, 2, 2.75] { kick(&low, at: at(start + b), gain: b == 2.75 ? 0.22 : 0.36) }
                for i in 0..<8 { shaker(&voices, &noise, at: at(start + Double(i) / 2 + 0.25), gain: 0.05) }
                for (i, step) in [0, 2, 1, 3, 2, 1, 3, 2].enumerated() {
                    mallet(&voices, chord[step] + 12, at: at(start + Double(i) / 2), gain: 0.085, pan: i % 2 == 0 ? -0.6 : 0.6)
                }
            case .wave3:
                for i in 0..<8 {
                    bass(&low, roots[bar] + (i % 4 == 3 ? 12 : 0), at: at(start + Double(i) / 2), length: at(0.42), gain: 0.21)
                }
                for b in 0..<4 { kick(&low, at: at(start + Double(b)), gain: 0.38) }
                for i in 0..<16 { shaker(&voices, &noise, at: at(start + Double(i) / 4), gain: i % 4 == 2 ? 0.07 : 0.032) }
                for i in 0..<16 {
                    let step = [0, 1, 2, 3, 2, 1, 2, 3][i % 8]
                    mallet(&voices, chord[step] + (i < 8 ? 12 : 24), at: at(start + Double(i) / 4), gain: 0.06, pan: i % 2 == 0 ? -0.7 : 0.7)
                }
            }
        }

        // a téma; a nyugodt sávban csak a hosszabb hangjai, halkan
        for note in melody where track != .calm || note.length >= 1 {
            lead(&voices, note.note + (track == .calm ? 0 : 12), at: at(note.beat), length: at(note.length),
                 gain: track == .calm ? 0.12 : 0.23)
        }
        if track == .wave3 {
            for note in melody { mallet(&voices, note.note + 12, at: at(note.beat), gain: 0.07, pan: 0) }
        }

        if track == .calm {
            for (b, pan) in [(2.0, -0.4), (18, 0.4)] { ping(&voices, at: at(b), gain: 0.14, pan: pan) }
            whale(&voices, at: at(9), from: 57, to: 64, length: at(5), gain: 0.07, pan: -0.5)
            whale(&voices, at: at(25), from: 69, to: 62, length: at(6), gain: 0.06, pan: 0.5)
        }
        for _ in 0..<(track == .calm ? 9 : 6) {
            let time = (noise.next() + 1) / 2 * seconds, pan = noise.next() * 0.8
            bubble(&voices, at: time, pitch: 500 + 300 * noise.next(), gain: 0.05, pan: pan)
        }

        voices.echo(delay: at(0.75), gain: track == .calm ? 0.45 : 0.3)
        pad.chorus(cycles: 5)
        voices.chorus(cycles: 9)
        voices.mix(pad)
        voices.mix(low, gain: 0.75)
        // a víz tompít; a gyorsabb hullámok egy kicsit nyitottabbak
        voices.lowPass(track == .calm ? 2_400 : track == .wave3 ? 4_200 : 3_400)
        return voices.leveled(rms: track == .calm ? 0.135 : 0.15)
    }

    // MARK: Hangszerek

    /// Puha szőnyeg: hangonként két, kissé elhangolt szinusz, lassan jön és lassan megy.
    private static func pads(_ canvas: inout SoundCanvas, _ chord: [Int], at start: Double, length: Double, gain: Double) {
        for (i, note) in chord.enumerated() {
            let f = SoundCanvas.frequency(note)
            for (detune, pan) in [(0.997, -0.5), (1.003, 0.5)] {
                canvas.add(at: start, length: length + 0.5, gain: gain, pan: i % 2 == 0 ? pan : -pan, attack: 0.35, release: 0.6) { t in
                    let phase = 2 * .pi * f * detune * t
                    return sin(phase) + 0.25 * sin(2 * phase) + 0.1 * sin(3 * phase)
                }
            }
        }
    }

    /// Kerek, puha basszus.
    private static func bass(_ canvas: inout SoundCanvas, _ note: Int, at start: Double, length: Double, gain: Double) {
        let f = SoundCanvas.frequency(note)
        canvas.add(at: start, length: length, gain: gain, attack: 0.012, release: 0.06) { t in
            let phase = 2 * .pi * f * t
            return (sin(phase) + 0.35 * sin(2 * phase)) * exp(-t / (length * 0.8))
        }
    }

    /// Buborékos ütős: a hang alulról csúszik fel.
    private static func mallet(_ canvas: inout SoundCanvas, _ note: Int, at start: Double, gain: Double, pan: Double) {
        let f = SoundCanvas.frequency(note)
        canvas.add(at: start, length: 0.3, gain: gain, pan: pan, release: 0.05) { t in
            let phase = glide(t, from: f * 0.8, to: f, time: 0.018)
            return (sin(phase) + 0.25 * sin(3 * phase) * exp(-t / 0.02)) * exp(-t / 0.09)
        }
    }

    /// A dallamot vivő, fuvolás hang enyhe vibratóval.
    private static func lead(_ canvas: inout SoundCanvas, _ note: Int, at start: Double, length: Double, gain: Double) {
        let f = SoundCanvas.frequency(note)
        canvas.add(at: start, length: length + 0.08, gain: gain, attack: 0.025, release: 0.12) { t in
            let phase = 2 * .pi * f * t + 0.012 * f / 5.2 * min(1, t / 0.25) * sin(2 * .pi * 5.2 * t)
            return (sin(phase) + 0.3 * sin(2 * phase) * exp(-t / 0.2) + 0.08 * sin(3 * phase)) * (0.65 + 0.35 * exp(-t / 0.15))
        }
    }

    /// Tompa lábdob.
    private static func kick(_ canvas: inout SoundCanvas, at start: Double, gain: Double) {
        canvas.add(at: start, length: 0.28, gain: gain, attack: 0.004, release: 0.05) { t in
            sin(glide(t, from: 150, to: 55, time: 0.035)) * exp(-t / 0.09)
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

    /// Szonárjel.
    static func ping(_ canvas: inout SoundCanvas, at start: Double, gain: Double, pan: Double) {
        let f = SoundCanvas.frequency(86)
        canvas.add(at: start, length: 1.4, gain: gain, pan: pan, release: 0.2) { t in
            (sin(2 * .pi * f * t) + 0.2 * sin(2 * .pi * f * 1.5 * t)) * exp(-t / 0.3)
        }
    }

    /// Távoli bálnaének: lassan hajló, lüktető hang.
    private static func whale(_ canvas: inout SoundCanvas, at start: Double, from: Int, to: Int, length: Double, gain: Double, pan: Double) {
        let a = SoundCanvas.frequency(from), b = SoundCanvas.frequency(to)
        var phase = 0.0
        canvas.add(at: start, length: length, gain: gain, pan: pan, attack: length * 0.3, release: length * 0.4) { t in
            let p = t / length, bend = p * p * (3 - 2 * p)
            phase += 2 * .pi * (a + (b - a) * bend) * (1 + 0.012 * sin(2 * .pi * 4.3 * t)) / SoundCanvas.rate
            return sin(phase) + 0.3 * sin(2 * phase) + 0.12 * sin(3 * phase)
        }
    }

    /// Egy-két felfelé cuppanó buborék.
    private static func bubble(_ canvas: inout SoundCanvas, at start: Double, pitch: Double, gain: Double, pan: Double) {
        for (i, delay) in [0.0, 0.09].enumerated() {
            let f = pitch * (1 + 0.35 * Double(i))
            canvas.add(at: start + delay, length: 0.08, gain: gain, pan: pan) { t in
                sin(glide(t, from: f, to: f * 2.4, time: 0.06)) * exp(-t / 0.03)
            }
        }
    }
}
