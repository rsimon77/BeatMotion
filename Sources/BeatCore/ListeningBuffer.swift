import Foundation

/// Belehallgatott hang, kizárólag memóriában. Kihagyásnál újrakezdi, hogy az ütemek ne csússzanak el.
public struct ListeningBuffer: Sendable {
    public let sampleRate: Double
    public private(set) var samples: [Float] = []
    public private(set) var startHost: Double?
    private let capacity: Int

    public init(sampleRate: Double, capacity seconds: Double) {
        self.sampleRate = sampleRate
        capacity = Int(seconds * sampleRate)
    }

    public var duration: Double { Double(samples.count) / sampleRate }

    public mutating func append(_ new: [Float], hostTime: Double) {
        if let start = startHost, abs(start + duration - hostTime) > 0.03 { reset() }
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
