import BeatCore
import Foundation

/// Egyszerű hangvászon két csatornára, a játékok zenéjéhez és effektjeihez; minden determinisztikus.
/// Hurokban (`wraps`) ami a végén túllóg, az az elején folytatódik, így a varrat nem hallatszik.
package struct SoundCanvas {
    package static let rate = 44_100.0
    package let wraps: Bool
    package private(set) var left: [Double]
    package private(set) var right: [Double]

    package init(seconds: Double, wraps: Bool = false) {
        self.wraps = wraps
        left = Array(repeating: 0, count: Int((seconds * Self.rate).rounded()))
        right = left
    }

    package static func frequency(_ note: Int) -> Double { 440 * pow(2, Double(note - 69) / 12) }

    /// A `voice` a megszólalás óta eltelt időből adja a mintát; a széleit lesimítjuk. `pan`: −1 bal, 1 jobb.
    package mutating func add(at start: Double, length: Double, gain: Double, pan: Double = 0, attack: Double = 0.003,
                      release: Double = 0.012, _ voice: (Double) -> Double) {
        let first = Int((start * Self.rate).rounded()), count = Int((length * Self.rate).rounded()), total = left.count
        let l = gain * min(1, 1 - pan), r = gain * min(1, 1 + pan)
        for i in 0..<count {
            var at = first + i
            if wraps { at = (at % total + total) % total } else if at < 0 || at >= total { continue }
            let t = Double(i) / Self.rate
            let v = voice(t) * min(1, t / attack) * min(1, Double(count - 1 - i) / (release * Self.rate))
            left[at] += v * l
            right[at] += v * r
        }
    }

    package mutating func mix(_ other: SoundCanvas, gain: Double = 1) {
        for i in left.indices {
            left[i] += other.left[i] * gain
            right[i] += other.right[i] * gain
        }
    }

    /// Tompítás; hurokban a vége felől melegítjük be a szűrőt, hogy a varraton se ugorjon.
    package mutating func lowPass(_ cutoff: Double, poles: Int = 2) {
        let k = 1 - exp(-2 * .pi * cutoff / Self.rate), warmUp = wraps ? min(left.count, 8_192) : 0
        func filter(_ samples: inout [Double]) {
            for _ in 0..<poles {
                var low = 0.0
                for i in samples.count - warmUp..<samples.count { low += k * (samples[i] - low) }
                for i in samples.indices {
                    low += k * (samples[i] - low)
                    samples[i] = low
                }
            }
        }
        filter(&left)
        filter(&right)
    }

    /// Víz alatti visszhang: tompa ismétlések, felváltva a két oldalról.
    package mutating func echo(delay: Double, gain: Double, repeats: Int = 4) {
        var send = self
        send.lowPass(1_800, poles: 1)
        let step = Int((delay * Self.rate).rounded()), total = left.count
        var level = 1.0
        for n in 1...repeats {
            level *= gain
            for i in 0..<total {
                var from = i - n * step
                if wraps { from = (from % total + total) % total } else if from < 0 { continue }
                left[i] += (n % 2 == 1 ? send.right[from] : send.left[from]) * level
                right[i] += (n % 2 == 1 ? send.left[from] : send.right[from]) * level
            }
        }
    }

    /// Lassú kórus: a késleltetés ringatózik. A körök száma egész, ezért a hurokban is folytonos.
    package mutating func chorus(cycles: Int) {
        let dry = self, total = left.count
        func read(_ samples: [Double], _ position: Double) -> Double {
            let low = position.rounded(.down), part = position - low
            let a = ((Int(low) % total) + total) % total
            return samples[a] * (1 - part) + samples[(a + 1) % total] * part
        }
        for i in 0..<total {
            let phase = 2 * .pi * Double(cycles) * Double(i) / Double(total)
            let a = (0.014 + 0.004 * sin(phase)) * Self.rate, b = (0.019 + 0.004 * cos(phase)) * Self.rate
            left[i] = 0.75 * dry.left[i] + 0.45 * read(dry.left, Double(i) - a)
            right[i] = 0.75 * dry.right[i] + 0.45 * read(dry.right, Double(i) - b)
        }
    }

    /// A kért átlagos hangerőre hozza, a csúcsokat lágyan 0,88 alatt tartja.
    package func leveled(rms target: Double) -> StereoSound {
        let energy = left.reduce(0) { $0 + $1 * $1 } + right.reduce(0) { $0 + $1 * $1 }
        let gain = energy > 0 ? target / (energy / Double(2 * left.count)).squareRoot() : 0
        func finish(_ samples: [Double]) -> [Float] { samples.map { Float(0.88 * tanh($0 * gain / 0.88)) } }
        return StereoSound(left: finish(left), right: finish(right))
    }

    /// A kért csúcsra hozza, az elejét és a végét csöndbe simítja.
    package func peaked(at target: Double) -> StereoSound {
        let top = max(left.map(abs).max() ?? 0, right.map(abs).max() ?? 0)
        let gain = top > 0 ? target / top : 0, count = left.count
        func finish(_ samples: [Double]) -> [Float] {
            samples.enumerated().map { i, v in
                Float(v * gain * min(1, Double(i) / 90) * min(1, Double(count - 1 - i) / 400))
            }
        }
        return StereoSound(left: finish(left), right: finish(right))
    }
}

/// Ismételhető zaj −1…1 között.
package struct Noise {
    private var random: SplitMix64
    package init(_ seed: UInt64) { random = SplitMix64(seed: seed) }
    package mutating func next() -> Double { Double(random.next() >> 11) * 0x1p-52 - 1 }
}

/// Lecsúszó vagy felcsúszó szinusz fázisa: `from` Hz-ről `to` Hz-re, `time` időállandóval.
package func glide(_ t: Double, from: Double, to: Double, time: Double) -> Double {
    2 * .pi * (to * t + (from - to) * time * (1 - exp(-t / time)))
}
