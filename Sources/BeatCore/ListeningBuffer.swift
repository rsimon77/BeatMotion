import Foundation

/// Belehallgatott hang, kizárólag memóriában. Kihagyásnál újrakezdi, hogy az ütemek ne csússzanak el.
public struct ListeningBuffer: Sendable {
    public let sampleRate: Double
    public private(set) var samples: [Float] = []
    public private(set) var startHost: Double?
    private let capacity: Int
    /// Legfeljebb ekkora kihagyást (mp) csenddel tölt ki, az idők helyén maradnak.
    private let bridge: Double

    public init(sampleRate: Double, capacity seconds: Double, bridge: Double = 0) {
        self.bridge = bridge
        self.sampleRate = sampleRate
        capacity = Int(seconds * sampleRate)
    }

    public var duration: Double { Double(samples.count) / sampleRate }

    public mutating func append(_ new: [Float], hostTime: Double) {
        if let start = startHost {
            let gap = hostTime - (start + duration)
            if gap > 0.03, gap <= bridge {
                samples += [Float](repeating: 0, count: Int((gap * sampleRate).rounded()))
            } else if abs(gap) > 0.03 {
                reset()
            }
        }
        if startHost == nil { startHost = hostTime }
        samples += new
        if samples.count > capacity {
            // Nagyobb darabot dob el, hogy ne kelljen minden csomagnál másolni.
            let drop = max(samples.count - capacity, capacity / 8)
            samples.removeFirst(drop)
            startHost! += Double(drop) / sampleRate
        }
    }

    public mutating func reset() {
        samples = []
        startHost = nil
    }
}
