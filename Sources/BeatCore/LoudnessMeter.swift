import Foundation

/// A zene pillanatnyi ereje 0…1 között, a hangerőtől függetlenül: a nemrég hallott leghangosabb részhez mér.
public struct LoudnessMeter: Sendable {
    public private(set) var level = 0.0
    private var peak: Float = 0

    public init() {}

    public mutating func add(rms: Float, seconds: Double) {
        guard seconds > 0 else { return }
        // a csúcs lassan felejt, így a halk átvezető halknak is látszik
        peak = max(rms, peak * Float(exp(-seconds / 25)))
        let target = peak > 1e-4 ? Double(rms / peak) : 0
        level += (target - level) * (1 - exp(-seconds / (target > level ? 0.08 : 0.30)))
    }
}
