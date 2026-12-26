import BeatCore

public enum PaneEvent: Equatable, Sendable {
    case stainDone(StainKind)
    /// Kész a habozás, jöhet a lehúzás.
    case foamed
    case wiped(streakFree: Bool)
    /// Kiszáradt vagy újra megtelt a szivacs.
    case sponge(refilled: Bool)
}

/// Egy játékos ablaka: habozás, lehúzás, várakozás a nagy lehúzásra.
public struct Pane: Sendable {
    public enum Stage: Equatable, Sendable { case foam, wipe, waiting, rinsed }

    /// Az üveg alsó és felső széle (m).
    static let bottom = 0.30, top = 2.20
    /// A láb csak ez alatt mos, ekkora kefével (m).
    public static let footTop = 0.60, brush = 0.24
    /// Ennyi törlésre elég egy szivacsnyi víz (m), és ennyit ér szárazon.
    private static let spongePath = 8.0, dryStrength = 0.4
    /// A pedál vízsugarának szélessége (m).
    private static let jet = 1.0
    /// El nem készült folt alatt a kosz legfeljebb ennyire oldódik.
    private static let stuck: Float = 0.5
    /// Ennyi csík fér a csíkmentes ablakba, és ennyi idő jár az eltüntetésére.
    private static let streaks = 0.05, streakTime = 3.0
    private static let slack = 1e-9

    public private(set) var glass: Glass, stains: [Stain], stage = Stage.foam
    /// A szivacs vize: 1 tele, 0 száraz.
    public private(set) var wetness = 1.0

    /// Játékosonként az általuk lehúzott felület (m²).
    public private(set) var washed: [Int: Double] = [:]

    private let difficulty: FoamDifficulty, hasFeet: Bool
    /// Az üvegnek még nem átadott idő.
    private var carry = 0.0
    /// Ennyi ideje elég nagy a tiszta rész.
    private var enough: Double?
    /// Az öblítéskor rögzített tisztaság.
    private var settled: Double?
    private var refilled = false, seesFeet = true

    /// Az ablak szélessége. Két játékosnál a messzire nyúló játékosé sem szélesebb, hogy ne érjen a társáéba.
    public static func width(players: Int, profile: PlayerProfile, adapts: Bool) -> Double {
        let scale = adapts ? profile.reachScale : 1
        return players > 1 ? 1.4 * min(1, scale) : 2.2 * scale
    }

    /// - Parameters:
    ///   - center: a játékos helye a színpadon.
    ///   - window: hányadik ablak, 1-től.
    ///   - hasFeet: látszik-e a boka; ha nem, a szivacs nem szárad ki, és az alsó sáv magától elkészül.
    public init(center: Double, width: Double, difficulty: FoamDifficulty, window: Int, hasFeet: Bool,
                profile: PlayerProfile, adapts: Bool, seed: UInt64) {
        self.difficulty = difficulty
        self.hasFeet = hasFeet
        var random = SplitMix64(seed: seed)
        glass = Glass(origin: [center - width / 2, Self.bottom], size: [width, Self.top - Self.bottom], seed: random.next())
        stains = Stain.scatter(difficulty.stains, center: center, width: width, window: window, profile: profile, adapts: adapts, using: &random)
        finishBottom(wiped: false)
    }

    /// 0…1; a kész ablak egészen tiszta, a félbemaradtnál a hab és a lehúzás fele-fele.
    public var cleanliness: Double {
        if let settled { return settled }
        return stage == .waiting ? 1 : (glass.foamedShare + glass.wipedShare) / 2
    }

    /// 0…1, mennyi van meg a szakasz továbblépéséhez kellő felületből.
    public var progress: Double {
        switch stage {
        case .foam: min(1, glass.foamedShare / difficulty.needed)
        case .wipe: min(1, glass.wipedShare / difficulty.needed)
        case .waiting, .rinsed: 1
        }
    }

    /// Van-e még dolga a szivacsnak, illetve a lehúzónak ezen a ponton.
    public func needsWork(at point: SIMD2<Double>) -> Bool {
        guard let cell = glass[point] else { return false }
        return switch stage {
        case .foam: !Glass.isLoose(cell)
        case .wipe: !Glass.isClean(cell)
        case .waiting, .rinsed: false
        }
    }

    /// Egy képkocka mozdulatai és a közben eltelt idő.
    public mutating func add(_ moves: [ToolMove], strikes: [Strike], elapsed: Double) -> [PaneEvent] {
        var events: [PaneEvent] = refilled ? [.sponge(refilled: true)] : []
        refilled = false
        switch stage {
        case .foam: foam(moves, strikes, &events)
        case .wipe: wipe(moves, elapsed, &events)
        case .waiting, .rinsed: break
        }
        carry += elapsed
        while carry >= Glass.step - Self.slack {
            glass.advance()
            carry -= Glass.step
        }
        return events
    }

    /// Az öblítővíz egy képkockája a nagy lehúzás alatt.
    mutating func shower() {
        glass.shower()
        glass.shower()
    }

    /// A vízpedál: újra tele a szivacs, habozás közben az üvegre is jut egy sugár.
    public mutating func refill() {
        wetness = 1
        refilled = true
        guard stage == .foam else { return }
        let center = glass.origin.x + glass.size.x / 2
        glass.spray([center - Self.jet / 2, Self.bottom], [center + Self.jet / 2, Self.top])
    }

    /// Amíg a boka kilóg a képből, a pedált sem lehet lenyomni, ezért a szivacs nem szárad.
    mutating func watch(seesFeet: Bool) {
        self.seesFeet = seesFeet
        if !seesFeet, hasFeet, wetness == 0 { (wetness, refilled) = (1, true) }
    }

    /// A galamb pöttye. Csak habozás közben jön, hogy lehúzóval ne kelljen foltot dörzsölni.
    public mutating func drop(at spot: SIMD2<Double>) {
        guard stage == .foam else { return }
        let center = Stain.clamp(spot, .dropping, glass.origin.x + glass.size.x / 2, glass.size.x)
        stains.append(Stain(id: stains.count, kind: .dropping, center: center))
    }

    /// Az öblítővíz a maradékot és a foltokat is leviszi; a tisztaság az öblítés előtti marad.
    public mutating func rinse() {
        guard stage != .rinsed else { return }
        settled = cleanliness
        stage = .rinsed
        stains = []
        glass.rinse()
    }

    // MARK: Szakaszok

    private mutating func foam(_ moves: [ToolMove], _ strikes: [Strike], _ events: inout [PaneEvent]) {
        let left = stains.filter { !$0.isDone }.map(\.id)
        for strike in strikes {
            for id in left { stains[id].add(strike) }
        }
        for move in moves {
            let strength = wetness > 0 ? 1 : Self.dryStrength
            for id in left { stains[id].add(move, sponge: difficulty.sponge, strength: strength) }
            guard let move = onGlass(move) else { continue }
            glass.rub(from: move.from.center, to: move.to.center, width: move.limb.isFoot ? Self.brush : difficulty.sponge, strength: strength)
            wear(move, &events)
        }
        for id in left {
            if stains[id].isDone {
                events.append(.stainDone(stains[id].kind))
            } else {
                glass.cap(stains[id].center, radius: stains[id].radius, loosened: Self.stuck)
            }
        }
        guard stains.allSatisfy(\.isDone), glass.foamedShare >= difficulty.needed else { return }
        glass.coverWithFoam()
        stage = .wipe
        finishBottom(wiped: true)
        events.append(.foamed)
    }

    private mutating func wipe(_ moves: [ToolMove], _ elapsed: Double, _ events: inout [PaneEvent]) {
        for move in moves.compactMap(onGlass) {
            let cells = glass.pull(from: move.from, to: move.to, width: move.limb.isFoot ? Self.brush : difficulty.squeegee)
            washed[move.player, default: 0] += Double(cells) * Glass.cell * Glass.cell
        }
        if let enough {
            self.enough = enough + elapsed
        } else if glass.wipedShare >= difficulty.needed {
            enough = 0
        }
        guard let enough else { return }
        finish(late: enough >= Self.streakTime - Self.slack, &events)
    }

    /// Lejárt az idő: ha a felület már megvan, és csak a csíkokra járó ráadás tart, az ablak kész.
    mutating func timeUp() -> [PaneEvent] {
        var events: [PaneEvent] = []
        if stage == .wipe, enough != nil { finish(late: true, &events) }
        return events
    }

    private mutating func finish(late: Bool, _ events: inout [PaneEvent]) {
        let streakFree = glass.streakShare <= Self.streaks
        guard streakFree || late else { return }
        stage = .waiting
        events.append(.wiped(streakFree: streakFree))
    }

    /// Csak az üvegen megtett út szárítja a szivacsot.
    private mutating func wear(_ move: ToolMove, _ events: inout [PaneEvent]) {
        guard hasFeet, seesFeet, wetness > 0,
              let path = Self.clip(move.from.center, move.to.center, glass.origin, glass.origin + glass.size) else { return }
        wetness = max(0, wetness - length(path.to - path.from) / Self.spongePath)
        if wetness == 0 { events.append(.sponge(refilled: false)) }
    }

    /// Ha a boka nem látszik, a láb sávja minden szakaszban magától elkészül.
    private mutating func finishBottom(wiped: Bool) {
        guard !hasFeet else { return }
        glass.finish(glass.origin, [glass.origin.x + glass.size.x, Self.footTop], wiped: wiped)
    }

    // MARK: Vágás

    /// Az üvegen dolgozó rész: a lelógó kéz nem mos, a láb útjából csak az alsó sávba eső darab számít.
    private func onGlass(_ move: ToolMove) -> ToolMove? {
        guard move.isTouching else { return nil }
        guard move.limb.isFoot else { return move }
        let wide = SIMD2(Double.infinity, 0)
        guard let path = Self.clip(move.from.center, move.to.center, -wide - [0, .infinity], wide + [0, Self.footTop]) else { return nil }
        return ToolMove(player: move.player, limb: move.limb, from: Blade(center: path.from, across: move.from.across),
                        to: Blade(center: path.to, across: move.to.across), isTouching: true, time: move.time)
    }

    /// A szakasz téglalapba eső darabja; `nil`, ha nincs ilyen.
    private static func clip(_ from: SIMD2<Double>, _ to: SIMD2<Double>, _ low: SIMD2<Double>,
                             _ high: SIMD2<Double>) -> (from: SIMD2<Double>, to: SIMD2<Double>)? {
        let path = to - from
        var start = 0.0, end = 1.0
        for axis in 0..<2 {
            if path[axis] == 0 {
                guard (low[axis]...high[axis]).contains(from[axis]) else { return nil }
            } else {
                let a = (low[axis] - from[axis]) / path[axis], b = (high[axis] - from[axis]) / path[axis]
                start = max(start, min(a, b))
                end = min(end, max(a, b))
            }
        }
        return start <= end ? (from + path * start, from + path * end) : nil
    }
}
