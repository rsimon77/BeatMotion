/// Egy fokozat célja: az utolsó `window` mozdulatból `needed` sikerüljön. Jöhet hiba, és a régi hibák elfelejtődnek.
public struct LevelGoal: Sendable {
    public static let window = 24, needed = 18
    private var recent: [Bool] = []

    public init() {}

    public var hits: Int { recent.filter { $0 }.count }
    public var isReached: Bool { hits >= Self.needed }
    public var progress: Double { min(1, Double(hits) / Double(Self.needed)) }

    public mutating func add(_ grade: Grade) {
        recent.append(grade != .miss)
        if recent.count > Self.window { recent.removeFirst() }
    }
}
