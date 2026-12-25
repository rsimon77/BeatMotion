/// A következő feladatot sorsolja: ami már majdnem megy, gyakrabban jön.
public struct TaskPicker: Sendable {
    private let adapts: Bool
    /// Az utolsó két kiadott mozdulat.
    private var recent: [MoveKind] = []

    public init(adapts: Bool) { self.adapts = adapts }

    public func weight(_ move: MoveKind, in profile: PlayerProfile) -> Double {
        guard adapts, let stats = profile.moves[move.key], stats.attempts >= 5 else { return 1 }
        return 0.6 + 1.4 * max(0, 1 - abs(stats.rate - 0.6) / 0.4)
    }

    /// Ugyanaz a mozdulat nem jön háromszor egymás után, hacsak nincs más választás.
    /// A `moves` nem lehet üres.
    public mutating func pick(from moves: [MoveKind], profile: PlayerProfile,
                              using random: inout SplitMix64) -> MoveKind {
        precondition(!moves.isEmpty, "TaskPicker.pick: üres a mozdulatlista")
        var choices = moves
        if recent.count == 2, recent[0] == recent[1] {
            let others = moves.filter { $0 != recent[0] }
            if !others.isEmpty { choices = others }
        }
        let weights = choices.map { weight($0, in: profile) }
        var left = Double.random(in: 0..<weights.reduce(0, +), using: &random)
        var picked = choices[choices.count - 1]
        for (move, weight) in zip(choices, weights) {
            left -= weight
            if left < 0 {
                picked = move
                break
            }
        }
        recent = Array((recent + [picked]).suffix(2))
        return picked
    }
}
