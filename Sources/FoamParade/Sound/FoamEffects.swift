import Foundation
import MotionKit

/// A Habparádé jelzései és folyamatos hangjai, mind kódból szintetizálva.
enum FoamEffects {
    static func canvas(for cue: FoamCue) -> SoundCanvas {
        switch cue {
        case .pedal: pedal()
        case .stain: stain()
        case .peel: peel()
        case .web: web()
        case .pigeon: pigeon()
        case .wind: wind()
        case .bubble: bubble()
        case .foamed: foamed()
        case .wiped: wiped()
        case .bigPull: bigPull()
        case .rise: rise()
        case .finish: finish()
        }
    }

    /// Varrat nélküli hurok a folyamatos hanghoz.
    static func canvas(for loop: FoamLoop) -> SoundCanvas {
        switch loop {
        case .sponge: sponge()
        case .squeak: squeak()
        case .water: water()
        }
    }

    // MARK: Folyamatos hangok

    /// Nedves, habos szivacs: tompa súrlódás, cuppanások és apró buboréksercegés.
    private static func sponge() -> SoundCanvas {
        let seconds = 2.4
        var canvas = bed(seconds: seconds, seed: 201, from: 350, to: 2_600) { t in
            // nyolc törlés egy körben: hol erősebb, hol gyengébb
            0.65 + 0.35 * abs(sin(.pi * 8 * t / seconds))
        }
        var noise = Noise(202)
        for i in 0..<26 {
            let pitch = 230 + 90 * noise.next(), side = 0.4 * noise.next()
            canvas.add(at: seconds * (Double(i) + 0.3 * noise.next()) / 26, length: 0.075, gain: 0.16, pan: side,
                       attack: 0.012, release: 0.02) { t in
                sin(glide(t, from: pitch, to: pitch * 2.3, time: 0.035)) * exp(-t / 0.028)
            }
        }
        pops(&canvas, &noise, count: 220, over: 0...seconds, pitch: 1_200...3_200, gain: 0.055)
        canvas.lowPass(4_200)
        return scaled(canvas, rms: 0.1, peak: 0.45)
    }

    /// Gumiszélű lehúzó: halk, ingadozó magasságú nyikorgás kevés surrogással; magasan erősen levágva.
    private static func squeak() -> SoundCanvas {
        let seconds = 2.4
        var canvas = bed(seconds: seconds, seed: 211, from: 300, to: 1_100) { _ in 0.5 }
        var noise = Noise(212)
        for i in 0..<6 {
            let pitch = 820 + 130 * noise.next(), length = 0.36 + 0.05 * noise.next()
            canvas.add(at: seconds * Double(i) / 6, length: length, gain: 0.16, pan: 0.25 * noise.next(),
                       attack: 0.07, release: 0.1) { t in
                let phase = glide(t, from: pitch * 0.85, to: pitch * 1.1, time: 0.2) + 1.6 * sin(2 * .pi * 7 * t)
                // a tapadás és csúszás váltakozása adja a gumis hangot
                let grip = 0.7 + 0.3 * sin(2 * .pi * 43 * t)
                return (sin(phase) + 0.3 * sin(2 * phase) + 0.08 * sin(3 * phase)) * grip
            }
        }
        canvas.lowPass(2_400, poles: 3)
        return scaled(canvas, rms: 0.065, peak: 0.22)
    }

    /// Csobogó víz: lágy zúgás és sok felfelé hajló cseppbuborék.
    private static func water() -> SoundCanvas {
        let seconds = 3.0
        var canvas = bed(seconds: seconds, seed: 221, from: 400, to: 1_800) { t in
            0.8 + 0.2 * sin(2 * .pi * 5 * t / seconds)
        }
        var noise = Noise(222)
        for i in 0..<130 {
            let pitch = 650 + 350 * noise.next(), side = 0.6 * noise.next(), level = 0.09 + 0.05 * noise.next()
            canvas.add(at: seconds * (Double(i) + noise.next()) / 130, length: 0.06, gain: level, pan: side,
                       attack: 0.006, release: 0.015) { t in
                sin(glide(t, from: pitch, to: pitch * 1.8, time: 0.03)) * exp(-t / 0.022)
            }
        }
        canvas.lowPass(3_800)
        return scaled(canvas, rms: 0.1, peak: 0.45)
    }

    // MARK: Jelzések

    /// Pedál koppanása, utána a vízsugár felsistereg és elhal.
    private static func pedal() -> SoundCanvas {
        var canvas = SoundCanvas(seconds: 0.95)
        canvas.add(at: 0, length: 0.18, gain: 1, release: 0.04) { t in
            sin(glide(t, from: 210, to: 75, time: 0.03)) * exp(-t / 0.06)
        }
        var spray = SoundCanvas(seconds: 0.95)
        var noise = Noise(231)
        spray.add(at: 0.07, length: 0.85, gain: 0.8, attack: 0.09, release: 0.45) { _ in noise.next() }
        band(&spray, from: 600, to: 3_200)
        spray.lowPass(3_500)
        canvas.mix(spray)
        pops(&canvas, &noise, count: 40, over: 0.15...0.75, pitch: 700...1_500, gain: 0.12)
        return peaked(canvas, at: 0.7)
    }

    /// Eltűnt a folt: cuppanás és két csillanó harang.
    private static func stain() -> SoundCanvas {
        var canvas = SoundCanvas(seconds: 0.7)
        canvas.add(at: 0, length: 0.14, gain: 0.8, attack: 0.008, release: 0.03) { t in
            sin(glide(t, from: 380, to: 1_100, time: 0.05)) * exp(-t / 0.05)
        }
        FoamMusic.chime(&canvas, 86, at: 0.05, gain: 0.45, pan: -0.3)
        FoamMusic.chime(&canvas, 91, at: 0.1, gain: 0.4, pan: 0.3)
        return peaked(canvas, at: 0.6)
    }

    /// Matrica: egyre sűrűbb ragacsos reccsenések, a végén egy pukkanás.
    private static func peel() -> SoundCanvas {
        var canvas = SoundCanvas(seconds: 0.6)
        var noise = Noise(241)
        var time = 0.0, gap = 0.035
        while time < 0.34 {
            canvas.add(at: time, length: 0.014, gain: 0.35 + time, pan: 0.3 * noise.next(), attack: 0.002, release: 0.004) { t in
                noise.next() * exp(-t / 0.003)
            }
            time += gap
            gap *= 0.9
        }
        canvas.lowPass(2_800)
        canvas.add(at: 0.37, length: 0.16, gain: 0.5, attack: 0.005, release: 0.04) { t in
            sin(glide(t, from: 300, to: 750, time: 0.03)) * exp(-t / 0.04)
        }
        return peaked(canvas, at: 0.6)
    }

    /// Pókháló: könnyű suhanás és lefelé pergő, halk húrok.
    private static func web() -> SoundCanvas {
        var canvas = SoundCanvas(seconds: 0.95)
        var noise = Noise(251)
        canvas.add(at: 0, length: 0.5, gain: 0.5, attack: 0.15, release: 0.25) { _ in noise.next() }
        band(&canvas, from: 900, to: 2_800)
        for (i, note) in [93, 90, 86, 83, 79].enumerated() {
            FoamMusic.chime(&canvas, note, at: 0.06 * Double(i), gain: 0.16, pan: 0.6 - 0.3 * Double(i))
        }
        return peaked(canvas, at: 0.45)
    }

    /// Galamb: szárnycsapások, aztán gurgulázó „gru-gruu”.
    private static func pigeon() -> SoundCanvas {
        var canvas = SoundCanvas(seconds: 1.6)
        var noise = Noise(261)
        for i in 0..<7 {
            canvas.add(at: 0.085 * Double(i), length: 0.07, gain: 0.9 - 0.09 * Double(i), pan: -0.5 + 0.12 * Double(i),
                       attack: 0.018, release: 0.03) { t in
                noise.next() * exp(-t / 0.028)
            }
        }
        band(&canvas, from: 180, to: 1_500)
        for (start, length, pitch) in [(0.66, 0.22, 390.0), (0.94, 0.55, 350)] {
            canvas.add(at: start, length: length, gain: 0.45, attack: 0.05, release: 0.12) { t in
                // felhajlik, majd leereszkedik, közben pörög a torokhang
                let phase = 2 * .pi * pitch * t + 4 * sin(.pi * t / length)
                let roll = 0.6 + 0.4 * sin(2 * .pi * 26 * t)
                return (sin(phase) + 0.3 * sin(2 * phase) + 0.1 * sin(3 * phase)) * roll
            }
        }
        return peaked(canvas, at: 0.65)
    }

    /// Szélroham: lassan dagadó és elülő zúgás, egy halk, hajló süvítéssel.
    private static func wind() -> SoundCanvas {
        var canvas = SoundCanvas(seconds: 2.0)
        for (seed, pan) in [(271, -0.6), (272, 0.6)] as [(UInt64, Double)] {
            var noise = Noise(seed), low = 0.0, floor = 0.0
            canvas.add(at: 0, length: 2.0, gain: 1, pan: pan, attack: 0.01, release: 0.01) { t in
                let swell = pow(sin(.pi * t / 2.0), 2)
                low += (0.03 + 0.09 * swell) * (noise.next() - low)
                floor += 0.02 * (low - floor)
                return (low - floor) * swell
            }
        }
        canvas.lowPass(3_000)
        canvas.add(at: 0.3, length: 1.4, gain: 0.03, attack: 0.5, release: 0.6) { t in
            sin(2 * .pi * 520 * t + 30 * sin(.pi * t / 1.4))
        }
        return peaked(canvas, at: 0.5)
    }

    /// Egy buborék: kerek „blupp”.
    private static func bubble() -> SoundCanvas {
        var canvas = SoundCanvas(seconds: 0.22)
        canvas.add(at: 0, length: 0.2, gain: 1, attack: 0.012, release: 0.05) { t in
            sin(glide(t, from: 320, to: 950, time: 0.07)) * exp(-t / 0.07)
        }
        return peaked(canvas, at: 0.5)
    }

    /// Behabozott ablak: sziszegő hab, pattogó buborékok, két felfelé lépő hang.
    private static func foamed() -> SoundCanvas {
        var canvas = SoundCanvas(seconds: 1.2)
        var noise = Noise(281)
        canvas.add(at: 0, length: 1.0, gain: 0.35, attack: 0.12, release: 0.6) { _ in noise.next() }
        band(&canvas, from: 1_200, to: 3_600)
        pops(&canvas, &noise, count: 90, over: 0...0.9, pitch: 900...2_600, gain: 0.14)
        FoamMusic.chime(&canvas, 79, at: 0.35, gain: 0.45, pan: -0.3)
        FoamMusic.chime(&canvas, 86, at: 0.52, gain: 0.45, pan: 0.3)
        return peaked(canvas, at: 0.65)
    }

    /// Kész a törlés: rövid, derűs felbontás füttyel.
    private static func wiped() -> SoundCanvas {
        var canvas = SoundCanvas(seconds: 1.2)
        var noise = Noise(291)
        for (i, note) in [79, 83, 86, 91].enumerated() {
            FoamMusic.chime(&canvas, note, at: 0.09 * Double(i), gain: 0.35, pan: i % 2 == 0 ? -0.4 : 0.4)
        }
        FoamMusic.whistle(&canvas, &noise, 86, at: 0.4, length: 0.16, gain: 0.3)
        FoamMusic.whistle(&canvas, &noise, 91, at: 0.58, length: 0.5, gain: 0.3)
        return peaked(canvas, at: 0.7)
    }

    /// Nagy lehúzás: hosszan felfutó suhanás, a végén csillanás.
    private static func bigPull() -> SoundCanvas {
        var canvas = SoundCanvas(seconds: 1.5)
        var noise = Noise(301), low = 0.0, floor = 0.0
        canvas.add(at: 0, length: 0.8, gain: 1, attack: 0.2, release: 0.15) { t in
            low += (0.05 + 0.3 * t) * (noise.next() - low)
            floor += 0.04 * (low - floor)
            return low - floor
        }
        canvas.lowPass(3_500)
        canvas.add(at: 0.05, length: 0.7, gain: 0.14, attack: 0.15, release: 0.12) { t in
            sin(glide(t, from: 420, to: 1_300, time: 0.45))
        }
        for (i, note) in [86, 91, 95, 98].enumerated() {
            FoamMusic.chime(&canvas, note, at: 0.7 + 0.06 * Double(i), gain: 0.3, pan: i % 2 == 0 ? -0.5 : 0.5)
        }
        return peaked(canvas, at: 0.7)
    }

    /// Emelkedik az állvány: puhán kattogó csörlő és felfelé lépő fütty.
    private static func rise() -> SoundCanvas {
        var canvas = SoundCanvas(seconds: 1.9)
        canvas.add(at: 0, length: 1.6, gain: 0.25, attack: 0.15, release: 0.3) { t in
            let phase = glide(t, from: 90, to: 180, time: 0.8)
            return (sin(phase) + 0.5 * sin(2 * phase) + 0.25 * sin(3 * phase)) * (0.8 + 0.2 * sin(2 * .pi * 12 * t))
        }
        for i in 0..<10 {
            canvas.add(at: 0.14 * Double(i), length: 0.05, gain: 0.16, pan: -0.3) { t in
                sin(2 * .pi * 620 * t) * exp(-t / 0.01)
            }
        }
        var noise = Noise(311)
        for (i, note) in [74, 79, 83, 86].enumerated() {
            FoamMusic.whistle(&canvas, &noise, note, at: 0.3 + 0.28 * Double(i), length: i == 3 ? 0.6 : 0.24, gain: 0.3, pan: 0.2)
        }
        return peaked(canvas, at: 0.65)
    }

    /// Záró füttyös-harangos fanfár G-dúrban, buborékokkal.
    private static func finish() -> SoundCanvas {
        var canvas = SoundCanvas(seconds: 3.0)
        var noise = Noise(321)
        for (start, note, length) in [(0.0, 79, 0.18), (0.2, 83, 0.18), (0.4, 86, 0.18), (0.6, 91, 0.42),
                                      (1.1, 88, 0.2), (1.32, 90, 0.2), (1.54, 91, 1.2)] {
            FoamMusic.whistle(&canvas, &noise, note, at: start, length: length, gain: 0.3, pan: -0.15)
            FoamMusic.chime(&canvas, note - 12, at: start, gain: 0.25, pan: 0.35)
        }
        for (i, note) in [55, 59, 62, 67].enumerated() {
            canvas.add(at: 1.54 + 0.03 * Double(i), length: 1.4, gain: 0.16, attack: 0.02, release: 0.3) { t in
                sin(2 * .pi * SoundCanvas.frequency(note) * t) * exp(-t / 0.7)
            }
        }
        pops(&canvas, &noise, count: 60, over: 1.6...2.7, pitch: 900...2_200, gain: 0.07)
        return peaked(canvas, at: 0.75)
    }

    // MARK: Építőkockák

    /// Folytonos, sávszűrt zaj hurokhoz: egymásba úsztatott szemcsék, amelyek a varraton is átérnek.
    private static func bed(seconds: Double, seed: UInt64, from: Double, to: Double,
                            level: (Double) -> Double) -> SoundCanvas {
        var canvas = SoundCanvas(seconds: seconds, wraps: true)
        let grains = Int(seconds / 0.05), step = seconds / Double(grains)
        for i in 0..<grains {
            var noise = Noise(seed &* 1_000 &+ UInt64(i))
            canvas.add(at: step * Double(i), length: 2 * step, gain: 1, attack: step, release: step) { t in
                noise.next() * level(step * Double(i) + t)
            }
        }
        band(&canvas, from: from, to: to)
        return canvas
    }

    /// Sávszűrés; hurokban is folytonos.
    private static func band(_ canvas: inout SoundCanvas, from: Double, to: Double) {
        canvas.lowPass(to)
        var floor = canvas
        floor.lowPass(from, poles: 1)
        canvas.mix(floor, gain: -1)
    }

    /// Apró, elszórt buborékpattanások.
    private static func pops(_ canvas: inout SoundCanvas, _ noise: inout Noise, count: Int, over: ClosedRange<Double>,
                             pitch: ClosedRange<Double>, gain: Double) {
        func random() -> Double { (noise.next() + 1) / 2 }
        for _ in 0..<count {
            let start = over.lowerBound + random() * (over.upperBound - over.lowerBound)
            let f = pitch.lowerBound + random() * (pitch.upperBound - pitch.lowerBound)
            let side = 1.4 * random() - 0.7, level = gain * (0.4 + 0.6 * random())
            canvas.add(at: start, length: 0.018, gain: level, pan: side, attack: 0.002, release: 0.005) { t in
                sin(glide(t, from: f, to: f * 1.4, time: 0.006)) * exp(-t / 0.005)
            }
        }
    }

    /// Erősítés a kért átlagos hangerőre, de a csúcs nem mehet a határ fölé; a varrat nem változik.
    private static func scaled(_ canvas: SoundCanvas, rms target: Double, peak: Double) -> SoundCanvas {
        let samples = canvas.left + canvas.right
        let rms = (samples.reduce(0) { $0 + $1 * $1 } / Double(samples.count)).squareRoot()
        let top = samples.map(abs).max() ?? 0
        guard rms > 0 else { return canvas }
        var out = SoundCanvas(seconds: Double(canvas.left.count) / SoundCanvas.rate, wraps: canvas.wraps)
        out.mix(canvas, gain: min(target / rms, peak / top))
        return out
    }

    /// A kért csúcsra hozza; a széleit 2, illetve 8 ms alatt csöndbe viszi (a szűrt zaj miatt kell).
    private static func peaked(_ canvas: SoundCanvas, at target: Double) -> SoundCanvas {
        let top = max(canvas.left.map(abs).max() ?? 0, canvas.right.map(abs).max() ?? 0)
        let seconds = Double(canvas.left.count) / SoundCanvas.rate
        var out = SoundCanvas(seconds: seconds)
        guard top > 0 else { return out }
        for (channel, pan) in [(canvas.left, -1.0), (canvas.right, 1.0)] {
            var i = -1
            out.add(at: 0, length: seconds, gain: target / top, pan: pan, attack: 0.002, release: 0.008) { _ in
                i += 1
                return channel[i]
            }
        }
        return out
    }
}
