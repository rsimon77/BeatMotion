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
