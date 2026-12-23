import Foundation

/// Ütemszám ↔ idő megfeleltetés. Egyetlen horgony állandó tempót jelent,
/// több horgony egymást követő ütések tényleges idejét (változó tempó).
public struct BeatGrid: Codable, Equatable, Sendable {
    public var bpm: Double
    public var anchors: [Double]
    /// 0…1; 0,5 alatt a felületnek jeleznie kell a bizonytalanságot.
    public var confidence: Double

    public init(bpm: Double, anchors: [Double], confidence: Double) {
        precondition(bpm > 0 && !anchors.isEmpty)
        self.bpm = bpm
        self.anchors = anchors
        self.confidence = confidence
    }

    public var period: Double { 60 / bpm }

    public func time(atBeat beat: Double) -> Double {
        let last = Double(anchors.count - 1)
        if beat <= 0 { return anchors[0] + beat * period }
        if beat >= last { return anchors[anchors.count - 1] + (beat - last) * period }
        let i = Int(beat)
        return anchors[i] + (beat - Double(i)) * (anchors[i + 1] - anchors[i])
    }

    public func beat(at time: Double) -> Double {
        if time <= anchors[0] { return (time - anchors[0]) / period }
        let last = anchors.count - 1
        if time >= anchors[last] { return Double(last) + (time - anchors[last]) / period }
        var lo = 0, hi = last
        while hi - lo > 1 {
            let mid = (lo + hi) / 2
            if anchors[mid] <= time { lo = mid } else { hi = mid }
        }
        return Double(lo) + (time - anchors[lo]) / (anchors[hi] - anchors[lo])
    }

    /// 2 = dupla tempó, 0,5 = fele.
    public func scaled(by factor: Double) -> BeatGrid {
        var result = self
        result.bpm = bpm * factor
        if anchors.count > 1 {
            let count = Int((Double(anchors.count - 1) * factor).rounded(.down)) + 1
            result.anchors = (0..<count).map { time(atBeat: Double($0) / factor) }
        }
        return result
    }

    /// Pontosabb mérés átvétele úgy, hogy a már kiosztott ütemszámok ne csússzanak el.
    /// `nil`, ha a két mérés nem ugyanarra a tempóra vonatkozik.
    public func refined(with other: BeatGrid) -> BeatGrid? {
        guard abs(other.bpm / bpm - 1) < 0.02 else { return nil }
        let reference = other.anchors[0]
        let index = beat(at: reference).rounded()
        guard abs(time(atBeat: index) - reference) < period * 0.3 else { return nil }
        return BeatGrid(bpm: other.bpm, anchors: [reference - index * other.period],
                        confidence: max(confidence, other.confidence))
    }
}
