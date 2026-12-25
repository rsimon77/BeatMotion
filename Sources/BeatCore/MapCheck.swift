/// Játék közben ellenőrzi, hogy az előkészített ütések egybeesnek-e a hallottal.
public struct MapCheck: Sendable {
    /// Ennél nagyobb, tartós eltérésnél (mp) a térkép nem használható.
    public static let limit = 0.06
    private static let needed = 3

    private var errors: [Double] = []

    public init() {}

    /// - Parameters:
    ///   - clearSince: mióta tiszta a ritmus; `now`: a meghallgatott szakasz vége (zenei idő).
    /// - Returns: `true`, ha az utolsó három mérés szerint a térkép elcsúszott.
    public mutating func hear(_ heard: BeatGrid, clearSince: Double?, now: Double, map: BeatGrid) -> Bool {
        guard let from = clearSince, now - from >= TempoFollower.minimumClear,
              let error = TempoFollower.difference(heard, from: map, now: now) else { return false }
        errors = (errors + [error]).suffix(Self.needed)
        return errors.count == Self.needed && errors.sorted()[Self.needed / 2] > Self.limit
    }
}
