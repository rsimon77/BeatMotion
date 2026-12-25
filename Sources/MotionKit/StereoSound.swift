import Foundation

/// Memóriában lévő sztereó hang: a kódból szintetizált zenék és effektek közös alakja.
package struct StereoSound: Equatable, Sendable {
    package var left: [Float]
    package var right: [Float]

    package init(left: [Float], right: [Float]) {
        self.left = left
        self.right = right
    }

    /// 16 bites sztereó WAV a memóriában; lemezre semmi nem kerül.
    package func wav(sampleRate: Double) -> Data {
        let bytes = left.count * 4
        var data = Data(capacity: 44 + bytes)
        func text(_ s: String) { data.append(contentsOf: s.utf8) }
        func put<T: FixedWidthInteger>(_ value: T) { withUnsafeBytes(of: value.littleEndian) { data.append(contentsOf: $0) } }
        text("RIFF"); put(UInt32(36 + bytes)); text("WAVE")
        text("fmt "); put(UInt32(16)); put(UInt16(1)); put(UInt16(2))
        put(UInt32(sampleRate)); put(UInt32(sampleRate) * 4); put(UInt16(4)); put(UInt16(16))
        text("data"); put(UInt32(bytes))
        for (l, r) in zip(left, right) {
            put(Int16(max(-1, min(1, l)) * 32_767))
            put(Int16(max(-1, min(1, r)) * 32_767))
        }
        return data
    }
}

/// Hangok összekeverése egy sávba, demóvideóhoz.
package struct SoundMix {
    private let rate: Double
    private var left: [Float], right: [Float]

    package init(seconds: Double, rate: Double) {
        self.rate = rate
        left = Array(repeating: 0, count: Int(seconds * rate))
        right = left
    }

    /// - Parameter until: megadva a hang eddig ismétlődik, a két végén `fade` idejű átúsztatással.
    package mutating func add(_ sound: StereoSound, at start: Double, gain: Float, until: Double? = nil, fade: Double = 0) {
        guard !sound.left.isEmpty else { return }
        let first = Int(start * rate)
        let count = until.map { Int(($0 - start) * rate) } ?? sound.left.count
        for i in 0..<max(0, count) where left.indices.contains(first + i) {
            let edge = fade > 0 ? min(1, Double(i) / rate / fade, Double(count - i) / rate / fade) : 1
            left[first + i] += sound.left[i % sound.left.count] * gain * Float(edge)
            right[first + i] += sound.right[i % sound.right.count] * gain * Float(edge)
        }
    }

    /// A legnagyobb kitérés 0,89.
    package var normalized: StereoSound {
        let peak = max(0.001, (left + right).reduce(0) { max($0, abs($1)) })
        return StereoSound(left: left.map { $0 * 0.89 / peak }, right: right.map { $0 * 0.89 / peak })
    }
}
