import BeatCore
import Foundation

/// Egy rácspont: x kosz, y oldottság, z hab, w víz; mind 0…1.
public typealias GlassCell = SIMD4<Float>

/// A lehúzó éle: a közepe és az él irányának egységvektora.
public struct Blade: Equatable, Sendable {
    public var center: SIMD2<Double>, across: SIMD2<Double>

    public init(center: SIMD2<Double>, across: SIMD2<Double>) {
        self.center = center
        self.across = across
    }

    /// Az él pontja a közepétől `offset` méterre.
    func point(_ offset: Double) -> SIMD2<Double> { center + across * offset }
}

/// Az üvegen lecsorgó csepp.
public struct Drip: Sendable {
    /// Végig ugyanaz marad; összeolvadáskor az egyiké.
    public let id: Int
    public var position: SIMD2<Double>
    /// Lefelé, m/s.
    public var speed: Double
    /// Sugár méterben.
    public var size: Double
}

/// Egy ablak üvege 1 cm-es rácson. A szabály és a kép is ebből számol.
public struct Glass: Sendable {
    public static let cell = 0.01, step = 1.0 / 60
    /// Ennyi törlés után teljes a hab, illetve oldódik fel a por (m).
    private static let foamPath = 0.10, dustPath = 0.15
    /// A lehúzó szélén maradó vízcsík szélessége (m) és vize.
    private static let streakWidth = 0.03, streakWater: Float = 0.6
    /// Ennél kevesebb kosz és hab már tiszta; ennél több víz csík, illetve csorog.
    private static let clean: Float = 0.1, wet: Float = 0.5
    private static let loose: Float = 0.9
    /// A csepp nyoma, és ennyi idő alatt szárad fel. Ami ennél vizesebb, az nem szárad.
    private static let trail: Float = 0.3, dryTime = 6.0
    /// A hab csúszása és a cseppek sebessége, m/s.
    private static let slide = 0.01, dripSpeed = 0.15...0.4
    private static let maxDrips = 60, dripSize = 0.004...0.008, maxDripSize = 0.014
    /// Lépésenként ennyi véletlen pontot nézünk meg, és a vizesek közül ekkora eséllyel indul csepp.
    private static let probes = 8, dripChance = 0.15
    /// A lassú változások (csúszás, száradás) soronként csak minden ennyiedik lépésben futnak.
    private static let interval = 6

    /// A bal alsó sarok és a méret a színpad métereiben.
    public let origin: SIMD2<Double>, size: SIMD2<Double>
    public let columns: Int, rows: Int
    /// Soronként, alulról felfelé.
    public private(set) var cells: [GlassCell]
    public private(set) var drips: [Drip] = []
    private var nextDrip = 0
    private var random: SplitMix64
    private var steps = 0

    public init(origin: SIMD2<Double>, size: SIMD2<Double>, seed: UInt64) {
        self.origin = origin
        self.size = size
        columns = max(1, Int((size.x / Self.cell).rounded()))
        rows = max(1, Int((size.y / Self.cell).rounded()))
        random = SplitMix64(seed: seed)
        cells = Self.dirt(columns: columns, rows: rows, using: &random)
    }

    /// Foltos por, 0,55…1: két, egyre finomabb, simán összekötött véletlen rács.
    private static func dirt(columns: Int, rows: Int, using random: inout SplitMix64) -> [GlassCell] {
        var sums = [Float](repeating: 0, count: columns * rows)
        for (spacing, weight) in [(24, Float(0.65)), (7, 0.35)] {
            let wide = columns / spacing + 2, tall = rows / spacing + 2
            let knots = (0..<wide * tall).map { _ in Float.random(in: 0...1, using: &random) }
            func smooth(_ i: Int) -> Float {
                let t = Float(i % spacing) / Float(spacing)
                return t * t * (3 - 2 * t)
            }
            for row in 0..<rows {
                let j = row / spacing * wide, v = smooth(row)
                for column in 0..<columns {
                    let i = j + column / spacing, u = smooth(column)
                    let low = knots[i] + (knots[i + 1] - knots[i]) * u
                    let high = knots[i + wide] + (knots[i + wide + 1] - knots[i + wide]) * u
                    sums[row * columns + column] += (low + (high - low) * v) * weight
                }
            }
        }
        return sums.map { GlassCell(min(1, 0.55 + 0.45 * $0), 0, 0, 0) }
    }

    // MARK: Szerszámok

    /// Szivacs. Egy pont annyit kap, amilyen hosszan a szakasz a közelében jár, ezért a képszám nem számít.
    public mutating func rub(from: SIMD2<Double>, to: SIMD2<Double>, width: Double, strength: Double = 1) {
        let radius = width / 2
        guard from != to else { return }
        change(from.min(to) - radius, from.max(to) + radius) { p, cell in
            let contact = Self.contact(from: from, to: to, near: p, radius: radius) * strength
            guard contact > 0 else { return }
            cell.y = min(1, cell.y + Float(contact / Self.dustPath))
            cell.z = min(1, cell.z + Float(contact / Self.foamPath))
        }
    }

    /// Milyen hosszan jár a szakasz a pont `radius` méteres körében.
    static func contact(from: SIMD2<Double>, to: SIMD2<Double>, near p: SIMD2<Double>, radius: Double) -> Double {
        let path = to - from, long = length(path)
        guard long > 0 else { return 0 }
        let toPoint = p - from, along = (toPoint * path).sum() / long
        let square = radius * radius - ((toPoint * toPoint).sum() - along * along)
        guard square > 0 else { return 0 }
        let half = square.squareRoot()
        return max(0, min(long, along + half) - max(0, along - half))
    }

    /// Lehúzó: elviszi a habot, a vizet és az oldott koszt, a habos oldalán pedig vízcsíkot hagy.
    /// - Returns: az újonnan tiszta rácspontok száma.
    @discardableResult
    public mutating func pull(from: Blade, to: Blade, width: Double) -> Int {
        guard from.center != to.center else { return 0 }
        let half = width / 2
        var cleaned = 0
        for i in swept(from, to, -half, half) {
            let wasClean = Self.isClean(cells[i])
            cells[i].x *= 1 - cells[i].y
            cells[i].z = 0
            cells[i].w = 0
            if !wasClean, Self.isClean(cells[i]) { cleaned += 1 }
        }
        for side in [-1.0, 1] {
            let outward = to.across * side * Self.streakWidth
            for i in swept(from, to, side * (half - Self.streakWidth), side * half) {
                guard let next = index(position(i % columns, i / columns) + outward), cells[next].z >= Self.clean else { continue }
                cells[i].w = Self.streakWater
            }
        }
        return cleaned
    }

    /// El nem készült folt alatt a kosz nem oldódhat fel jobban ennél.
    public mutating func cap(_ center: SIMD2<Double>, radius: Double, loosened: Float) {
        change(center - radius, center + radius) { p, cell in
            if length(p - center) <= radius { cell.y = min(cell.y, loosened) }
        }
    }

    /// A hab a kihagyott pontokra is befut.
    public mutating func coverWithFoam() {
        for i in cells.indices {
            cells[i].y = 1
            cells[i].z = 1
        }
    }

    /// Vízsugár: friss hab a téglalapra; a kosz ettől még nem oldódik fel.
    mutating func spray(_ low: SIMD2<Double>, _ high: SIMD2<Double>) {
        change(low, high) { _, cell in cell.z = 1 }
    }

    /// A téglalap magától habos lesz, illetve megtisztul.
    mutating func finish(_ low: SIMD2<Double>, _ high: SIMD2<Double>, wiped: Bool) {
        change(low, high) { _, cell in cell = wiped ? [0, 1, 0, 0] : [cell.x, 1, 1, cell.w] }
    }

    /// Az öblítővíz mindent levisz.
    public mutating func rinse() {
        for i in cells.indices { cells[i] = [0, cells[i].y, 0, 0] }
        drips = []
    }

    // MARK: Az idő múlása

    /// Egy 1/60 mp-es lépés: csúszik a hab, szárad és csorog a víz.
    public mutating func advance() {
        settle()
        for _ in 0..<Self.probes {
            let i = Int.random(in: 0..<cells.count, using: &random), chance = Double.random(in: 0..<1, using: &random)
            guard cells[i].w >= Self.wet, chance < Self.dripChance else { continue }
            addDrip(at: position(i % columns, i / columns), size: Double.random(in: Self.dripSize, using: &random))
        }
        flow()
        steps += 1
    }

    private mutating func settle() {
        let time = Double(Self.interval) * Self.step
        let share = Float(Self.slide * time / Self.cell), dry = Self.trail * Float(time / Self.dryTime)
        let columns = columns
        for row in stride(from: steps % Self.interval, to: rows, by: Self.interval) {
            cells.withUnsafeMutableBufferPointer { cells in
                for i in row * columns..<(row + 1) * columns {
                    let water = cells[i].w
                    if water > 0, water <= Self.trail { cells[i].w = max(0, water - dry) }
                    let foam = cells[i].z
                    guard foam > 0 else { continue }
                    if row > 0 {
                        // Tiszta üvegre nem csúszik rá: a szélén megtorlódik.
                        guard !Self.isClean(cells[i - columns]) else { continue }
                        cells[i - columns].z = min(1, cells[i - columns].z + foam * share)
                    }
                    cells[i].z = foam < 0.001 ? 0 : foam * (1 - share)
                }
            }
        }
    }

    /// Fentről víz fut végig az üvegen.
    mutating func shower() {
        addDrip(at: origin + size * [Double.random(in: 0.01...0.99, using: &random), 0.99], size: Double.random(in: Self.dripSize.upperBound...Self.maxDripSize, using: &random))
    }

    /// Új csepp, ha van még hely.
    mutating func addDrip(at position: SIMD2<Double>, size: Double) {
        guard drips.count < Self.maxDrips else { return }
        drips.append(Drip(id: nextDrip, position: position, speed: Self.dripSpeed.lowerBound, size: size))
        nextDrip += 1
    }

    private mutating func flow() {
        for i in drips.indices {
            // A nagyobb csepp gyorsabb; menet közben meg-megtorpan és kanyarog.
            let pace = Self.dripSpeed, pull = drips[i].size / Self.maxDripSize
            let aim = pace.lowerBound + (pace.upperBound - pace.lowerBound) * pull * Double.random(in: 0...2, using: &random)
            let speed = drips[i].speed + (aim - drips[i].speed) * 0.1
            drips[i].speed = min(pace.upperBound, max(pace.lowerBound, speed))
            let old = drips[i].position
            drips[i].position += [Double.random(in: -0.4...0.4, using: &random) * drips[i].speed * Self.step, -drips[i].speed * Self.step]
            wetten(from: old, to: drips[i].position)
        }
        drips = drips.filter { index($0.position) != nil }
        merge()
    }

    /// A csepp nyoma; a legfeljebb 0,7 cm-es lépésbe egy rácspontnál több nem fér.
    private mutating func wetten(from: SIMD2<Double>, to: SIMD2<Double>) {
        for p in [from, to] {
            if let i = index(p) { cells[i].w = max(cells[i].w, Self.trail) }
        }
    }

    private mutating func merge() {
        var kept: [Drip] = []
        for drip in drips {
            if let i = kept.firstIndex(where: { length($0.position - drip.position) < $0.size + drip.size }) {
                let a = kept[i], sum = (a.size * a.size + drip.size * drip.size).squareRoot()
                kept[i].size = min(Self.maxDripSize, sum)
                kept[i].speed = max(a.speed, drip.speed)
                if drip.position.y < a.position.y { kept[i].position = drip.position }
            } else {
                kept.append(drip)
            }
        }
        drips = kept
    }

    // MARK: Mérés

    /// A feloldott koszú felület aránya; soha nem csökken magától.
    public var foamedShare: Double { share(Self.isLoose) }
    /// A tiszta felület aránya; a vízcsík nem számít kosznak.
    public var wipedShare: Double { share(Self.isClean) }
    public var streakShare: Double { share { $0.w >= Self.wet } }

    private func share(_ isCounted: (GlassCell) -> Bool) -> Double {
        var count = 0
        for cell in cells where isCounted(cell) { count += 1 }
        return Double(count) / Double(cells.count)
    }

    static func isLoose(_ cell: GlassCell) -> Bool { cell.y >= loose }
    static func isClean(_ cell: GlassCell) -> Bool { cell.x < clean && cell.z < clean }

    /// Az üveg állapota egy ponton; `nil`, ha a pont az üvegen kívül van.
    public subscript(_ point: SIMD2<Double>) -> GlassCell? { index(point).map { cells[$0] } }

    // MARK: Rács

    private func index(_ point: SIMD2<Double>) -> Int? {
        // Az üveg széle még hozzá tartozik, a kerekítési hiba ne tolja át a szomszédba.
        let p = (point - origin) / Self.cell + 1e-9
        let column = p.x.rounded(.down), row = p.y.rounded(.down)
        guard column >= 0, row >= 0, column < Double(columns), row < Double(rows) else { return nil }
        return Int(row) * columns + Int(column)
    }

    /// A rácspont közepe a színpadon.
    private func position(_ column: Int, _ row: Int) -> SIMD2<Double> {
        origin + SIMD2(Double(column) + 0.5, Double(row) + 0.5) * Self.cell
    }

    /// A téglalapba eső oszlopok és sorok.
    private func range(_ low: SIMD2<Double>, _ high: SIMD2<Double>) -> (columns: Range<Int>, rows: Range<Int>) {
        func range(_ low: Double, _ high: Double, _ count: Int) -> Range<Int> {
            let first = Int(min(Double(count), max(0, (low / Self.cell).rounded(.down))))
            return first..<max(first, Int(min(Double(count), max(0, (high / Self.cell).rounded(.up)))))
        }
        let a = low - origin, b = high - origin
        return (range(a.x, b.x, columns), range(a.y, b.y, rows))
    }

    private mutating func change(_ low: SIMD2<Double>, _ high: SIMD2<Double>, _ body: (SIMD2<Double>, inout GlassCell) -> Void) {
        let area = range(low, high)
        for row in area.rows {
            for column in area.columns { body(position(column, row), &cells[row * columns + column]) }
        }
    }

    /// Az él `left`…`right` darabja által súrolt négyszög rácspontjai.
    private func swept(_ from: Blade, _ to: Blade, _ left: Double, _ right: Double) -> [Int] {
        let a = from.point(left), b = from.point(right), c = to.point(right), d = to.point(left)
        let area = range(a.min(b).min(c).min(d), a.max(b).max(c).max(d))
        var result: [Int] = []
        for row in area.rows {
            for column in area.columns {
                let p = position(column, row)
                if Self.contains(p, a, b, c) || Self.contains(p, a, c, d) { result.append(row * columns + column) }
            }
        }
        return result
    }

    /// A háromszögben vagy a szélén van-e a pont; a közös élű négyszögek közt így nem marad hézag.
    private static func contains(_ p: SIMD2<Double>, _ a: SIMD2<Double>, _ b: SIMD2<Double>, _ c: SIMD2<Double>) -> Bool {
        func side(_ a: SIMD2<Double>, _ b: SIMD2<Double>) -> Double { (b.x - a.x) * (p.y - a.y) - (b.y - a.y) * (p.x - a.x) }
        let slack = 1e-12
        // Elfajult háromszögnek nincs belseje.
        guard abs((b.x - a.x) * (c.y - a.y) - (b.y - a.y) * (c.x - a.x)) > slack else { return false }
        let u = side(a, b), v = side(b, c), w = side(c, a)
        return (u >= -slack && v >= -slack && w >= -slack) || (u <= slack && v <= slack && w <= slack)
    }
}

private extension SIMD2<Double> {
    func min(_ other: Self) -> Self { [Swift.min(x, other.x), Swift.min(y, other.y)] }
    func max(_ other: Self) -> Self { [Swift.max(x, other.x), Swift.max(y, other.y)] }
}
