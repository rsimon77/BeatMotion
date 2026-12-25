/// A zenéhez tartozó videó képe számokban: 2 másodpercenként az átlagszín és a világosság.
/// Kép nincs benne, csak ezek a számok.
public struct SongLook: Codable, Equatable, Sendable {
    public static let interval = 2.0
    /// Egy időszak jellemző színét legfeljebb ennyi másodpercből számoljuk.
    public static let window = 16.0
    /// Ennyin belüli vágásnál már az új képsor színe számít.
    private static let soon = 4.0
    /// Ennél nagyobb színugrás két szomszédos minta között vágás.
    private static let jump = 0.25
    /// Ennél sötétebb minta fekete képnek számít.
    private static let dark = 0.02

    public struct Sample: Codable, Equatable, Sendable {
        /// Zenei idő (mp).
        public var time: Double
        /// 0…1.
        public var red, green, blue, luminance: Double

        public init(time: Double, red: Double, green: Double, blue: Double, luminance: Double) {
            self.time = time
            self.red = red
            self.green = green
            self.blue = blue
            self.luminance = luminance
        }

        var slot: Int { Int((time / SongLook.interval).rounded(.down)) }
    }

    /// Időrendben, 2 másodpercenként legfeljebb egy.
    public private(set) var samples: [Sample]

    /// `nil`, ha nincs egyetlen használható minta sem. Ugyanarra a 2 másodpercre az első számít.
    public init?(samples: [Sample]) {
        var slots: [Int: Sample] = [:]
        for sample in samples where sample.time >= 0 && sample.luminance >= Self.dark && slots[sample.slot] == nil {
            slots[sample.slot] = sample
        }
        guard !slots.isEmpty else { return nil }
        self.samples = slots.values.sorted { $0.time < $1.time }
    }

    /// Ahol mindkettőnek van mintája, a meglévő marad.
    public static func merged(_ old: SongLook?, _ new: SongLook?) -> SongLook? {
        SongLook(samples: (old?.samples ?? []) + (new?.samples ?? []))
    }

    /// A nagy színváltások ideje: az új képsor első mintája.
    public var cuts: [Double] {
        zip(samples, samples.dropFirst()).compactMap { a, b in
            let d = (a.red - b.red, a.green - b.green, a.blue - b.blue)
            let far = d.0 * d.0 + d.1 * d.1 + d.2 * d.2 > Self.jump * Self.jump
            return far && b.time - a.time <= 2 * Self.interval ? b.time : nil
        }
    }

    /// Az időszak jellemző színe és világossága (a középső érték); `nil`, ha nincs benne minta.
    public func typical(in range: Range<Double>) -> Sample? {
        let inside = samples.filter { range.contains($0.time) }
        guard !inside.isEmpty else { return nil }
        func median(_ value: KeyPath<Sample, Double>) -> Double {
            let sorted = inside.map { $0[keyPath: value] }.sorted()
            return (sorted[(sorted.count - 1) / 2] + sorted[sorted.count / 2]) / 2
        }
        return Sample(time: range.lowerBound, red: median(\.red), green: median(\.green), blue: median(\.blue),
                      luminance: median(\.luminance))
    }

    /// Ami a `time` pillanattól a következő vágásig jellemző.
    public func typical(at time: Double) -> Sample? {
        let cuts = cuts
        var start = max(0, time)
        if let cut = cuts.last(where: { $0 > start && $0 <= start + Self.soon }) { start = cut }
        let end = min(start + Self.window, cuts.first { $0 > start } ?? .infinity)
        // a most futó minta is ide tartozik, ha közben nem volt vágás
        let early = max(start - Self.interval, cuts.last { $0 <= start } ?? 0)
        return typical(in: early..<end)
    }
}
