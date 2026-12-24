/// Egy fokozat célja: az utolsó `window` mozdulatból `needed` sikerüljön. Jöhet hiba, és a régi hibák elfelejtődnek.
public struct LevelGoal: Sendable {
    public static let window = 36, needed = 27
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
