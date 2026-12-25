import Foundation
import MotionKit

/// A Gyümölcsvihar hangjelzései, mind kódból szintetizálva.
enum FruitEffects {
    static func canvas(for cue: FruitCue) -> SoundCanvas {
        switch cue {
        case .swish: swish()
        case .slice: slice()
        case .kick: kick()
        case .cactus: cactus()
        case .combo: combo()
        case .giantHit: giantHit()
        case .giantBurst: giantBurst()
        case .waveEnd: waveEnd()
        case .finish: finish()
        }
    }

    /// Suhintás: felfényesedő, majd elhaló levegő.
    private static func swish() -> SoundCanvas {
        var canvas = SoundCanvas(seconds: 0.22)
        var noise = Noise(51), low = 0.0, floor = 0.0
        canvas.add(at: 0, length: 0.22, gain: 1, attack: 0.06, release: 0.09) { t in
            low += (0.08 + 1.8 * t) * (noise.next() - low)
            floor += 0.06 * (low - floor)
            return low - floor
        }
        return peaked(canvas, at: 0.35)
    }

    /// Lédús nyisszanás: éles kezdet, cuppanás és egy vidám koppanás.
    private static func slice() -> SoundCanvas {
        var canvas = SoundCanvas(seconds: 0.4)
        var noise = Noise(52), last = 0.0
        canvas.add(at: 0, length: 0.14, gain: 0.7) { t in
            let n = noise.next(), bright = n - last
            last = n
            return bright * exp(-t / 0.035)
        }
        canvas.add(at: 0.015, length: 0.18, gain: 0.8, release: 0.04) { t in
            sin(glide(t, from: 900, to: 220, time: 0.045)) * exp(-t / 0.06)
        }
        FruitMusic.marimba(&canvas, 88, at: 0.05, length: 0.32, gain: 0.45, pan: 0.2)
        return peaked(canvas, at: 0.8)
    }

    /// Rúgás: tompa puffanás és faütés.
    private static func kick() -> SoundCanvas {
        var canvas = SoundCanvas(seconds: 0.45)
        canvas.add(at: 0, length: 0.3, gain: 1, release: 0.06) { t in
            let phase = glide(t, from: 230, to: 60, time: 0.04)
            return (sin(phase) + 0.35 * sin(2 * phase)) * exp(-t / 0.1)
        }
        FruitMusic.conga(&canvas, 330, at: 0.01, gain: 0.55, pan: -0.2)
        FruitMusic.marimba(&canvas, 72, at: 0.09, length: 0.34, gain: 0.35, pan: 0.2)
        return peaked(canvas, at: 0.85)
    }

    /// Kaktusz: két lefelé lépő, puha „hoppá” hang; nem ijesztő.
    private static func cactus() -> SoundCanvas {
        var canvas = SoundCanvas(seconds: 0.6)
        for (start, f, length) in [(0.0, 392.0, 0.2), (0.2, 294, 0.36)] {
            canvas.add(at: start, length: length, gain: 0.8, attack: 0.02, release: 0.09) { t in
                let phase = glide(t, from: f * 1.12, to: f, time: 0.05) + 0.25 * sin(2 * .pi * 9 * t)
                return (sin(phase) + 0.15 * sin(2 * phase)) * exp(-t / 0.25)
            }
        }
        return peaked(canvas, at: 0.5)
    }

    /// Sorozat: felfelé futó marimba.
    private static func combo() -> SoundCanvas {
        var canvas = SoundCanvas(seconds: 0.9)
        for (i, note) in [72, 76, 79, 84, 88].enumerated() {
            FruitMusic.marimba(&canvas, note, at: 0.07 * Double(i), length: 0.5, gain: 0.5, pan: i % 2 == 0 ? -0.4 : 0.4)
        }
        return peaked(canvas, at: 0.7)
    }

    /// Ütés az óriásdinnyén: nagy, öblös dob.
    private static func giantHit() -> SoundCanvas {
        var canvas = SoundCanvas(seconds: 0.7)
        canvas.add(at: 0, length: 0.65, gain: 1, release: 0.15) { t in
            let phase = glide(t, from: 190, to: 80, time: 0.06) + 0.6 * exp(-t / 0.2) * sin(2 * .pi * 11 * t)
            return (sin(phase) + 0.35 * sin(2 * phase)) * exp(-t / 0.2)
        }
        FruitMusic.conga(&canvas, 150, at: 0.02, gain: 0.5)
        return peaked(canvas, at: 0.85)
    }

    /// Szétrobban a dinnye: loccsanás, dob és csilingelő futam.
    private static func giantBurst() -> SoundCanvas {
        var canvas = SoundCanvas(seconds: 1.6)
        canvas.add(at: 0, length: 0.6, gain: 0.9, release: 0.15) { t in
            sin(glide(t, from: 170, to: 50, time: 0.07)) * exp(-t / 0.18)
        }
        for (seed, pan) in [(53, -0.6), (54, 0.6)] as [(UInt64, Double)] {
            var noise = Noise(seed), low = 0.0
            canvas.add(at: 0, length: 0.8, gain: 0.55, pan: pan, release: 0.2) { t in
                low += 0.3 * (noise.next() - low)
                return low * exp(-t / 0.16)
            }
        }
        var noise = Noise(55)
        for i in 0..<12 {
            let pitch = 500 + 300 * noise.next(), side = noise.next()
            canvas.add(at: 0.08 + 0.05 * Double(i), length: 0.09, gain: 0.2, pan: side) { t in
                sin(glide(t, from: pitch, to: pitch * 2.2, time: 0.05)) * exp(-t / 0.03)
            }
        }
        for (i, note) in [72, 76, 79, 84, 88, 91].enumerated() {
            FruitMusic.steelpan(&canvas, note, at: 0.2 + 0.08 * Double(i), gain: 0.35, pan: i % 2 == 0 ? -0.5 : 0.5)
        }
        return peaked(canvas, at: 0.9)
    }

    /// Hullám vége: rövid acéldob-csattanó.
    private static func waveEnd() -> SoundCanvas {
        var canvas = SoundCanvas(seconds: 1.3)
        for (start, note) in [(0.0, 79), (0.16, 76), (0.32, 79), (0.56, 84)] {
            FruitMusic.steelpan(&canvas, note, at: start, gain: 0.5)
        }
        for note in [72, 76] { FruitMusic.marimba(&canvas, note, at: 0.56, length: 0.7, gain: 0.3) }
        return peaked(canvas, at: 0.7)
    }

    /// Záró fanfár C-dúrban, konga-pergetéssel.
    private static func finish() -> SoundCanvas {
        var canvas = SoundCanvas(seconds: 2.8)
        for (start, note) in [(0.0, 72), (0.18, 76), (0.36, 79), (0.54, 84), (0.9, 81), (1.08, 83), (1.3, 84)] {
            FruitMusic.steelpan(&canvas, note, at: start, gain: 0.55, pan: -0.2)
            FruitMusic.marimba(&canvas, note + 12, at: start, length: 0.5, gain: 0.2, pan: 0.3)
        }
        for (i, note) in [60, 64, 67, 72].enumerated() {
            FruitMusic.marimba(&canvas, note, at: 1.3 + 0.03 * Double(i), length: 1.3, gain: 0.35, pan: i % 2 == 0 ? -0.5 : 0.5)
        }
        for i in 0..<8 {
            FruitMusic.conga(&canvas, i % 2 == 0 ? 220 : 175, at: 0.7 + 0.075 * Double(i), gain: 0.25)
        }
        return peaked(canvas, at: 0.8)
    }

    /// A kért csúcsra hozza; a széleket már a hangonkénti burkoló csöndbe viszi.
    private static func peaked(_ canvas: SoundCanvas, at target: Double) -> SoundCanvas {
        let top = max(canvas.left.map(abs).max() ?? 0, canvas.right.map(abs).max() ?? 0)
        var out = SoundCanvas(seconds: Double(canvas.left.count) / SoundCanvas.rate)
        if top > 0 { out.mix(canvas, gain: target / top) }
        return out
    }
}
