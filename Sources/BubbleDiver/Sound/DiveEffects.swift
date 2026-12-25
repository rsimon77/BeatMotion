import BubbleCore
import Foundation
import MotionKit

/// A merülés hangjelzései, mind kódból szintetizálva.
enum DiveCue: CaseIterable, Sendable {
    case seal, impactSealed, crack, flood, approach, impact, surpriseAppears, surpriseCaught, waveStart, win, lose

    /// A szabályok két egymás utáni állapotából adódó jelzések; egy képkockán mindegyik legfeljebb egyszer.
    static func cues(from old: Dive, to new: Dive) -> [DiveCue] {
        // Vereségnél csak a `lose` szól, utána csönd: a későbbi `isFinished` nem győzelem.
        if new.isLost { return old.isLost ? [] : [.lose] }
        var cues: [DiveCue] = []
        if new.isWaveRunning, !old.isWaveRunning { cues.append(.waveStart) }
        if let attack = new.attack, attack.id != old.attack?.id { cues.append(.approach) }

        let known = Set(old.leaks.map(\.id))
        let opened = new.leaks.filter { !known.contains($0.id) }
        if opened.contains(where: { $0.kind == .crack }) { cues.append(.crack) }
        if opened.contains(where: { $0.kind == .impact }) { cues.append(.impact) }
        if opened.contains(where: { if case .surprise = $0.kind { true } else { false } }) { cues.append(.surpriseAppears) }

        let sealedBefore = Set(old.seals.map(\.leak.id))
        let sealedNow = new.seals.filter { !sealedBefore.contains($0.leak.id) }
        if sealedNow.contains(where: { $0.leak.kind == .crack }) { cues.append(.seal) }
        if sealedNow.contains(where: { $0.leak.kind == .impact }) { cues.append(.impactSealed) }
        if new.surprises > old.surprises { cues.append(.surpriseCaught) }

        let flooded = Set(old.floods.map(\.leak.id))
        if new.floods.contains(where: { !flooded.contains($0.leak.id) }) { cues.append(.flood) }
        if new.isFinished, !old.isFinished { cues.append(.win) }
        return cues
    }

    static func render(_ cue: DiveCue) -> StereoSound {
        switch cue {
        case .seal: seal()
        case .impactSealed: impactSealed()
        case .crack: crack()
        case .flood: flood()
        case .approach: approach()
        case .impact: impact()
        case .surpriseAppears: surpriseAppears()
        case .surpriseCaught: surpriseCaught()
        case .waveStart: waveStart()
        case .win: win()
        case .lose: lose()
        }
    }

    // MARK: Hangok

    /// Vidám buborékpukkanás.
    private static func pop(_ canvas: inout SoundCanvas, at start: Double, pitch: Double, gain: Double, pan: Double = 0) {
        canvas.add(at: start, length: 0.16, gain: gain, pan: pan) { t in
            sin(glide(t, from: pitch, to: pitch * 3, time: 0.07)) * exp(-t / 0.045)
        }
    }

    /// Csengő hang, a felhangja gyorsabban hal el.
    private static func chime(_ canvas: inout SoundCanvas, _ note: Int, at start: Double, length: Double, gain: Double, pan: Double = 0) {
        let f = SoundCanvas.frequency(note)
        canvas.add(at: start, length: length, gain: gain, pan: pan, release: 0.05) { t in
            (sin(2 * .pi * f * t) + 0.3 * sin(4 * .pi * f * t) * exp(-t / 0.08)) * exp(-t / (length * 0.35))
        }
    }

    private static func seal() -> StereoSound {
        var canvas = SoundCanvas(seconds: 0.45)
        pop(&canvas, at: 0, pitch: 340, gain: 0.9)
        chime(&canvas, 81, at: 0.07, length: 0.3, gain: 0.35, pan: -0.2)
        chime(&canvas, 86, at: 0.13, length: 0.3, gain: 0.35, pan: 0.2)
        return canvas.peaked(at: 0.8)
    }

    private static func impactSealed() -> StereoSound {
        var canvas = SoundCanvas(seconds: 1.0)
        pop(&canvas, at: 0, pitch: 200, gain: 0.9)
        pop(&canvas, at: 0.09, pitch: 300, gain: 0.7, pan: -0.4)
        for (i, note) in [62, 69, 74, 78].enumerated() {
            chime(&canvas, note, at: 0.16 + 0.07 * Double(i), length: 0.6, gain: 0.4, pan: i % 2 == 0 ? -0.3 : 0.3)
        }
        canvas.echo(delay: 0.11, gain: 0.25, repeats: 2)
        return canvas.peaked(at: 0.85)
    }

    /// Kis üvegpattanás: halk, nem bántó.
    private static func crack() -> StereoSound {
        var canvas = SoundCanvas(seconds: 0.3)
        for (start, f, gain, pan) in [(0.0, 2_350.0, 1.0, -0.2), (0.028, 3_150, 0.6, 0.3), (0.06, 1_760, 0.45, 0.0)] {
            canvas.add(at: start, length: 0.12, gain: gain, pan: pan) { t in
                sin(2 * .pi * f * t) * exp(-t / 0.022)
            }
        }
        return canvas.peaked(at: 0.28)
    }

    /// Zúduló víz, bugyborékolással.
    private static func flood() -> StereoSound {
        var canvas = SoundCanvas(seconds: 2.0)
        for (seed, pan) in [(11, -0.7), (12, 0.7)] as [(UInt64, Double)] {
            var noise = Noise(seed), low = 0.0, floor = 0.0
            canvas.add(at: 0, length: 2, gain: 1, pan: pan, attack: 0.18, release: 0.7) { t in
                let cutoff = 0.09 + 0.07 * sin(2 * .pi * (2.1 + pan) * t)
                low += cutoff * (noise.next() - low)
                floor += 0.01 * (low - floor)
                return (low - floor) * (1 + 0.35 * sin(2 * .pi * 7.3 * t + pan))
            }
        }
        var noise = Noise(13)
        for i in 0..<22 {
            let pitch = 260 + 200 * noise.next()
            pop(&canvas, at: Double(i) * 0.075, pitch: pitch, gain: 0.12, pan: noise.next())
        }
        canvas.lowPass(3_000, poles: 1)
        return canvas.peaked(at: 0.7)
    }

    /// Közeledő morajlás, pontosan az állat útjának hosszáig erősödik. A felhangok a tévé kis hangszóróján is szólnak.
    private static func approach() -> StereoSound {
        let length = Dive.approach
        var canvas = SoundCanvas(seconds: length)
        var noise = Noise(21), low = 0.0, phase = 0.0
        canvas.add(at: 0, length: length, gain: 1, attack: 0.05, release: 0.01) { t in
            let p = t / length
            phase += 2 * .pi * (42 + 34 * p * p) / SoundCanvas.rate
            low += (0.008 + 0.03 * p) * (noise.next() - low)
            let tone = sin(phase) + 0.6 * sin(2 * phase) + 0.35 * sin(3 * phase) + 0.2 * sin(4 * phase)
            let throb = 1 + 0.12 * sin(2 * .pi * (2 * t + 0.6 * t * t))
            return (tone + 3 * low) * throb * (0.08 + 0.92 * p * p)
        }
        return canvas.peaked(at: 0.85)
    }

    /// Mély puffanás és reccsenő üveg.
    private static func impact() -> StereoSound {
        var canvas = SoundCanvas(seconds: 1.3)
        canvas.add(at: 0, length: 0.9, gain: 1, release: 0.2) { t in
            let phase = glide(t, from: 170, to: 45, time: 0.07)
            return (sin(phase) + 0.4 * sin(2 * phase)) * exp(-t / 0.22)
        }
        var noise = Noise(31), last = 0.0
        canvas.add(at: 0, length: 0.25, gain: 0.45) { t in
            let n = noise.next(), bright = n - last
            last = n
            return bright * exp(-t / 0.05)
        }
        for i in 0..<14 {
            let start = 0.02 + 0.03 * Double(i) + 0.01 * noise.next(), f = 2_600 + 1_300 * noise.next()
            canvas.add(at: start, length: 0.15, gain: 0.32 * exp(-Double(i) / 9), pan: noise.next()) { t in
                sin(2 * .pi * f * t) * exp(-t / 0.028)
            }
        }
        return canvas.peaked(at: 0.9)
    }

    /// Vicces „bojoing” és utána egy kis háp.
    private static func surpriseAppears() -> StereoSound {
        var canvas = SoundCanvas(seconds: 0.8)
        var phase = 0.0
        canvas.add(at: 0, length: 0.45, gain: 0.8, release: 0.08) { t in
            phase += 2 * .pi * (220 + 320 * t + 120 * exp(-t / 0.2) * sin(2 * .pi * 13 * t)) / SoundCanvas.rate
            return (sin(phase) + 0.3 * sin(2 * phase)) * exp(-t / 0.3)
        }
        var quack = 0.0
        canvas.add(at: 0.48, length: 0.24, gain: 0.5, attack: 0.015, release: 0.06) { t in
            quack += 2 * .pi * (430 - 500 * t) / SoundCanvas.rate
            // orrhang: erős páratlan felhangok
            return (sin(quack) + 0.7 * sin(3 * quack) + 0.45 * sin(5 * quack)) * (0.6 + 0.4 * sin(2 * .pi * 34 * t))
        }
        return canvas.peaked(at: 0.7)
    }

    /// Csilingelő futam.
    private static func surpriseCaught() -> StereoSound {
        var canvas = SoundCanvas(seconds: 1.2)
        for (i, note) in [74, 77, 81, 83, 86, 89, 93].enumerated() {
            chime(&canvas, note, at: 0.06 * Double(i), length: 0.55, gain: 0.5, pan: i % 2 == 0 ? -0.5 : 0.5)
        }
        canvas.echo(delay: 0.09, gain: 0.3, repeats: 3)
        return canvas.peaked(at: 0.7)
    }

    /// Szonár, majd tompa hajókürt.
    private static func waveStart() -> StereoSound {
        var canvas = SoundCanvas(seconds: 1.6)
        DiveMusic.ping(&canvas, at: 0, gain: 0.4, pan: 0)
        for (start, note, length) in [(0.3, 50, 0.3), (0.65, 57, 0.75)] {
            let f = SoundCanvas.frequency(note)
            canvas.add(at: start, length: length, gain: 0.35, attack: 0.06, release: 0.15) { t in
                (1...5).reduce(0) { $0 + sin(2 * .pi * f * Double($1) * t) / Double($1) }
            }
        }
        canvas.echo(delay: 0.16, gain: 0.3, repeats: 2)
        return canvas.peaked(at: 0.6)
    }

    /// Fanfár D-dúrban.
    private static func win() -> StereoSound {
        var canvas = SoundCanvas(seconds: 2.8)
        func brass(_ note: Int, at start: Double, length: Double, gain: Double, pan: Double) {
            let f = SoundCanvas.frequency(note)
            canvas.add(at: start, length: length, gain: gain, pan: pan, attack: 0.02, release: 0.2) { t in
                let phase = 2 * .pi * f * t + 0.6 * min(1, t / 0.3) * sin(2 * .pi * 5.5 * t)
                return sin(phase) + 0.5 * sin(2 * phase) + 0.3 * sin(3 * phase) + 0.15 * sin(4 * phase)
            }
        }
        for (note, start, length) in [(69, 0.0, 0.16), (69, 0.18, 0.16), (69, 0.36, 0.16), (74, 0.54, 0.4), (71, 0.96, 0.24), (74, 1.22, 0.24)] {
            brass(note, at: start, length: length, gain: 0.3, pan: 0)
        }
        for (i, note) in [62, 66, 69, 74, 78].enumerated() {
            brass(note, at: 1.48, length: 1.1, gain: 0.18, pan: Double(i - 2) * 0.3)
        }
        for (i, note) in [86, 90, 93, 98].enumerated() { chime(&canvas, note, at: 1.5 + 0.09 * Double(i), length: 0.8, gain: 0.12) }
        canvas.lowPass(3_500, poles: 1)
        canvas.echo(delay: 0.13, gain: 0.22, repeats: 2)
        return canvas.peaked(at: 0.85)
    }

    /// Mulatságosan lefelé bugyborékoló búcsú, nem ijesztő.
    private static func lose() -> StereoSound {
        var canvas = SoundCanvas(seconds: 2.6)
        for (note, start, length) in [(69, 0.0, 0.32), (67, 0.36, 0.32), (65, 0.72, 0.32), (62, 1.08, 1.1)] {
            let f = SoundCanvas.frequency(note)
            var phase = 0.0
            canvas.add(at: start, length: length, gain: 0.6, attack: 0.02, release: 0.15) { t in
                // a végén elcsuklik, és közben gurgulázik
                let sag = 1 - 0.3 * max(0, t - 0.4)
                phase += 2 * .pi * f * sag * (1 + 0.05 * sin(2 * .pi * 11 * t)) / SoundCanvas.rate
                return sin(phase) + 0.35 * sin(2 * phase) + 0.15 * sin(3 * phase)
            }
        }
        var noise = Noise(41)
        for i in 0..<12 {
            let pitch = 500 - 25 * Double(i) + 40 * noise.next()
            pop(&canvas, at: 1.2 + 0.09 * Double(i), pitch: pitch, gain: 0.22, pan: noise.next() * 0.7)
        }
        canvas.lowPass(2_500, poles: 1)
        return canvas.peaked(at: 0.6)
    }
}
