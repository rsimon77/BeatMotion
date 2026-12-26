import BeatCore

/// Padlópedál. Aki rajta marad, annak csak egyszer számít: előbb le kell lépnie róla.
public struct Pedal: Sendable {
    /// Ennyire van a játékos helyétől oldalra, és ilyen magasan (m).
    public static let offset = 0.85, height = 0.10
    public static let radius = 0.22
    /// Ennyivel kell a szélén túlra lépni, hogy újra lehessen nyomni.
    private static let release = 0.1

    public let position: SIMD2<Double>
    private var isArmed = true

    /// - Parameter side: −1 a bal, 1 a jobb oldali pedál.
    public init(home: Double, side: Double) { position = [home + side * Self.offset, Self.height] }

    /// - Returns: igaz, ha a lábak valamelyike most nyomta le.
    public mutating func press(_ feet: [SIMD2<Double>]) -> Bool {
        // Láthatatlan lábról nem tudjuk, hogy lelépett-e.
        guard let nearest = feet.map({ length($0 - position) }).min() else { return false }
        if nearest > Self.radius + Self.release { isArmed = true }
        guard isArmed, nearest <= Self.radius else { return false }
        isArmed = false
        return true
    }
}
