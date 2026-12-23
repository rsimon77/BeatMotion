import Foundation

public enum TapTempo {
    public static let minimumTaps = 8

    /// Egyenest illeszt a koppintásokra; egy-egy kimaradt ütést elvisel.
    public static func grid(from taps: [Double]) -> BeatGrid? {
        guard taps.count >= minimumTaps else { return nil }
        let intervals = zip(taps.dropFirst(), taps).map { $0 - $1 }.sorted()
        let median = intervals[intervals.count / 2]
        guard median > 0.2, median < 2 else { return nil }
        var index = 0.0
        var points = [(0.0, taps[0])]
        for (a, b) in zip(taps, taps.dropFirst()) {
            index += max(1, ((b - a) / median).rounded())
            points.append((index, b))
        }
        guard let fit = LineFit(points) else { return nil }
        return BeatGrid(bpm: 60 / fit.slope, anchors: [fit.intercept], confidence: 1)
    }
}

struct LineFit {
    let slope: Double, intercept: Double

    init?(_ points: [(Double, Double)]) {
        let n = Double(points.count)
        guard n >= 2 else { return nil }
        let mx = points.reduce(0) { $0 + $1.0 } / n, my = points.reduce(0) { $0 + $1.1 } / n
        let sxx = points.reduce(0) { $0 + ($1.0 - mx) * ($1.0 - mx) }
        guard sxx > 0 else { return nil }
        slope = points.reduce(0) { $0 + ($1.0 - mx) * ($1.1 - my) } / sxx
        intercept = my - slope * mx
        guard slope > 0 else { return nil }
    }
}
