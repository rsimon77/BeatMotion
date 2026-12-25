/// Egy mozdulatfajta eddigi eredménye.
public struct MoveStats: Codable, Equatable, Sendable {
    public var attempts: Int
    /// Simított sikerarány, 0…1.
    public var rate: Double

    public init(attempts: Int = 0, rate: Double = 0.6) {
        self.attempts = attempts
        self.rate = rate
    }

    /// Hiányzó mező alapértéket kap, hogy egy új mező ne tegye hibássá a régi profilt.
    public init(from decoder: any Decoder) throws {
        self.init()
        let c = try decoder.container(keyedBy: CodingKeys.self)
        attempts = try c.decodeIfPresent(Int.self, forKey: .attempts) ?? attempts
        rate = try c.decodeIfPresent(Double.self, forKey: .rate) ?? rate
    }
}

/// Amit a gép egy játékosról megjegyez: csak számok.
public struct PlayerProfile: Codable, Equatable, Sendable {
    /// Meddig ér el oldalra a keze, alakméterben.
    public var reach = 0.75
    /// Mennyi idő alatt reagál, másodpercben.
    public var reaction = 0.6
    /// `MoveKind.key` szerint.
    public var moves: [String: MoveStats] = [:]

    public init() {}

    /// Mint a `MoveStats`-nál: ami hiányzik, alapérték marad.
    public init(from decoder: any Decoder) throws {
        self.init()
        let c = try decoder.container(keyedBy: CodingKeys.self)
        reach = try c.decodeIfPresent(Double.self, forKey: .reach) ?? reach
        reaction = try c.decodeIfPresent(Double.self, forKey: .reaction) ?? reaction
        moves = try c.decodeIfPresent([String: MoveStats].self, forKey: .moves) ?? moves
    }

    public mutating func record(_ move: MoveKind, hit: Bool) {
        var stats = moves[move.key] ?? MoveStats()
        stats.attempts += 1
        stats.rate += 0.2 * ((hit ? 1 : 0) - stats.rate)
        moves[move.key] = stats
    }

    public mutating func blend(reach new: Double) {
        if new.isFinite { reach += 0.3 * (new - reach) }
    }

    public mutating func blend(reaction new: Double) {
        if new.isFinite { reaction += 0.2 * (new - reaction) }
    }

    /// Ennyiszer messzebb (vagy közelebb) legyen a cél az alapnál.
    public var reachScale: Double { min(max(reach / 0.75, 0.85), 1.1) }
    /// Ennyivel több idő jusson egy feladatra, másodpercben.
    public var extraTime: Double { min(max(reaction - 0.6, 0), 0.6) }
}
