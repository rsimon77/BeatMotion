/// A próba eredménye és az értékelése. Csak számok, kép nincs benne.
public struct TrialReport: Codable, Equatable, Sendable {
    enum Touch { case inTime, late, missed }

    public struct Score: Codable, Equatable, Sendable {
        public var hits = 0, total = 0
        /// Két és négy mp között megérintve; az első mérésekben még nem volt.
        public var late: Int?

        public init(hits: Int = 0, total: Int = 0, late: Int? = nil) {
            self.hits = hits
            self.total = total
            self.late = late
        }

        public var share: Double? { total > 0 ? Double(hits) / Double(total) : nil }

        mutating func add(_ touch: Touch) {
            total += 1
            switch touch {
            case .inTime: hits += 1
            case .late: late = (late ?? 0) + 1
            case .missed: break
            }
        }
    }

    /// `nil`, ha nem mérhető.
    public var latency: Double?
    public var hands: Score, feet: Score
    public var anklesVisible: Double?
    public var swaps: Int
    public var minutes: Double

    public init(latency: Double?, hands: Score, feet: Score, anklesVisible: Double?, swaps: Int, minutes: Double) {
        // Ennyi késés nem lehet valódi: a kamera órája nem a gépé.
        self.latency = latency.flatMap { (0...2).contains($0) ? $0 : nil }
        self.hands = hands
        self.feet = feet
        self.anklesVisible = anklesVisible
        self.swaps = swaps
        self.minutes = minutes
    }

    public var isLatencyGood: Bool { latency.map { $0 <= 0.12 } ?? false }
    public var areHandsGood: Bool { hands.share.map { $0 >= 0.9 } ?? false }
    public var areFeetGood: Bool { feet.share.map { $0 >= 0.75 } ?? false }
    public var areAnklesGood: Bool { anklesVisible.map { $0 >= 0.8 } ?? false }
    public var areSwapsGood: Bool { Double(swaps) <= max(1, minutes) }
    public var isGood: Bool { isLatencyGood && areHandsGood && areFeetGood && areAnklesGood && areSwapsGood }
}
