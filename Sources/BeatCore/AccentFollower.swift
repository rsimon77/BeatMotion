/// A dobok mintája egy 4 ütéses ütemben: a nyolc fél ütés mindegyikén milyen gyakran szól valami (0…1),
/// külön a mély (lábdob) és a magas (pergő, taps, cin) sávban.
public struct Accents: Equatable, Sendable {
    public static let slots = 8
    public var low: [Double]
    public var high: [Double]

    public init(low: [Double], high: [Double]) {
        precondition(low.count == Self.slots && high.count == Self.slots)
        self.low = low
        self.high = high
    }

    /// Az `beat` abszolút ütemszámhoz tartozó fél ütés.
    private static func slot(atBeat beat: Double) -> Int {
        let i = Int((beat * 2).rounded()) % slots
        return i < 0 ? i + slots : i
    }
    /// Mennyire hangsúlyos a hely. Negyedekre kerekítve, hogy a mérés apró ingadozása ne rendezze át a sort.
    func strength(atBeat beat: Double) -> Double {
        let i = Self.slot(atBeat: beat)
        return ((low[i] + high[i]) * 4).rounded()
    }
    /// -1 (inkább kéz) … 1 (inkább láb).
    func legPreference(atBeat beat: Double) -> Double {
        let i = Self.slot(atBeat: beat)
        return low[i] - high[i]
    }
    /// A legnagyobb eltérés egy helyen.
    func distance(to other: Accents) -> Double {
        zip(low + high, other.low + other.high).map { abs($0 - $1) }.max() ?? 0
    }
}

/// A zene ütéseit a rácsra hajtva, élőben tanulja a dobok mintáját; kb. 4 ütem alatt felejt.
public struct AccentFollower: Sendable {
    /// Ennyi ütést tartalmazó ütem után mond mintát.
    static let readyBars = 4
    /// Ennyivel térhet el egy ütés a fél ütéstől (ütésben).
    private static let tolerance = 0.12
    private static let decay = 0.78
    /// Az ütem ennyi ütéssel a vége után zárul le, hogy a késve érkező ütés is beleférjen.
    private static let grace = 2.0
    /// Ennyit kell változnia egy helynek, és ennyi időnek eltelnie, hogy a pálya átrajzolódjon.
    private static let clearChange = 0.35, quiet = 8.0

    /// Ütemenként a megszólalt helyek, bitenként.
    private var open: [Int: (low: UInt8, high: UInt8)] = [:]
    private var closedBelow = Int.min
    private var low = [Double](repeating: 0, count: Accents.slots)
    private var high = [Double](repeating: 0, count: Accents.slots)
    private var weight = 0.0, bars = 0
    private var grid: BeatGrid?
    private var latest: Double?
    private var lastChange = -Double.infinity

    public init() {}

    public var accents: Accents? {
        guard bars >= Self.readyBars else { return nil }
        return Accents(low: low.map { $0 / weight }, high: high.map { $0 / weight })
    }

    /// - Parameters:
    ///   - hits: a legutóbbi hívás óta hallott ütések, zenei időben.
    ///   - grid: a most érvényes rács; ha a tempó vagy az ütemkezdet megváltozik, elölről tanul.
    public mutating func add(_ hits: [SectionFollower.Hit], grid: BeatGrid) {
        if let old = self.grid, old != grid, let latest, Self.differ(old, grid, after: latest) { forget() }
        self.grid = grid
        for hit in hits {
            // visszatekerés vagy újrakezdés
            if let latest, hit.time < latest - 4 { forget() }
            latest = max(latest ?? hit.time, hit.time)
            let beat = grid.beat(at: hit.time)
            close(before: Int(((beat - Self.grace) / 4).rounded(.down)))
            let half = (beat * 2).rounded()
            guard abs(beat * 2 - half) <= 2 * Self.tolerance, hit.isLow || hit.isHigh else { continue }
            let bar = Int((half / Double(Accents.slots)).rounded(.down))
            guard bar >= closedBelow else { continue }
            let bit = UInt8(1) << (Int(half) - bar * Accents.slots)
            var heard = open[bar] ?? (0, 0)
            if hit.isLow { heard.low |= bit }
            if hit.isHigh { heard.high |= bit }
            open[bar] = heard
        }
    }

    /// Az új minta, ha egyértelműen más, mint a használt (`current`), és elég rég volt az előző váltás.
    public mutating func change(from current: Accents?, at time: Double) -> Accents? {
        guard time - lastChange >= Self.quiet, let accents,
              current.map({ accents.distance(to: $0) >= Self.clearChange }) ?? true else { return nil }
        lastChange = time
        return accents
    }

    /// A néma ütem nem számít: sem nem erősít, sem nem felejt.
    private mutating func close(before bar: Int) {
        guard bar > closedBelow else { return }
        for done in open.keys.filter({ $0 < bar }).sorted() {
            let heard = open.removeValue(forKey: done)!
            for i in 0..<Accents.slots {
                low[i] = low[i] * Self.decay + Double((heard.low >> i) & 1)
                high[i] = high[i] * Self.decay + Double((heard.high >> i) & 1)
            }
            weight = weight * Self.decay + 1
            bars += 1
        }
        closedBelow = bar
    }

    /// A pontosított rács ugyanoda teszi az ütéseket; a más tempójú vagy elcsúsztatott nem.
    private static func differ(_ old: BeatGrid, _ new: BeatGrid, after time: Double) -> Bool {
        [time, time + 6].contains { abs(new.beat(at: $0) - old.beat(at: $0)) > 0.25 }
    }

    /// A mintát felejti el; a váltások közti szünet megmarad.
    private mutating func forget() {
        let changed = lastChange, current = grid
        self = AccentFollower()
        lastChange = changed
        grid = current
    }
}
