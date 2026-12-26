/// Mennyi pontot érnek a dolgok.
enum FoamPoints {
    static let window = 500, stain = 50, streakFree = 100, bigPull = 100, together = 100
    static let second = 5, bubble = 5, pigeon = 30, duck = 50
}

public enum FoamDifficulty: String, CaseIterable, Sendable {
    case easy, normal, hard

    /// A szivacs szélessége méterben.
    public var sponge: Double { pick(0.34, 0.30, 0.26) }
    /// A lehúzó szélessége méterben.
    public var squeegee: Double { pick(0.42, 0.36, 0.30) }
    /// Az ablak ekkora részének kell késznek lennie a továbblépéshez.
    public var needed: Double { pick(0.85, 0.90, 0.94) }
    /// Ennyi folt van egy ablakon.
    public var stains: Int { pick(2, 3, 4) }

    /// Ablakonként ennyi másodperc jut a két mosó szakaszra.
    public func time(players: Int) -> Double { players > 1 ? pick(60, 50, 40) : pick(80, 68, 56) }

    private func pick<T>(_ easy: T, _ normal: T, _ hard: T) -> T {
        switch self {
        case .easy: easy
        case .normal: normal
        case .hard: hard
        }
    }
}
