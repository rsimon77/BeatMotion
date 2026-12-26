import BeatCore
import Foundation

public enum StainKind: String, CaseIterable, Sendable {
    case mud, web, dropping, sticker

    public var radius: Double {
        switch self {
        case .mud, .dropping: 0.12
        case .web: 0.20
        case .sticker: 0.14
        }
    }

    /// Az első ablak (1-től számolva), amelyen már előjöhet.
    var firstWindow: Int {
        switch self {
        case .mud, .web: 1
        case .dropping: 2
        case .sticker: 3
        }
    }
}

/// Egy makacs folt: a szivacs magában nem viszi le, mindegyikhez más mozdulat kell.
public struct Stain: Identifiable, Sendable {
    /// Ennyi dörzsölés kell a közepén (m), a pöttynél ennyi irányváltással.
    private static let mudPath = 0.6, droppingPath = 0.9, turns = 2
    /// Ekkora útból derül ki a dörzsölés iránya (m).
    private static let turnPath = 0.05
    /// A matrica sarkát ekkora körben, ennyi ideig kell fogni, aztán ennyit húzni.
    private static let grip = 0.12, hold = 0.3, pull = 0.4
    /// Ennyi időnél hosszabb kiesés után a kéz elengedte a matricát.
    private static let gap = 0.25
    private static let slack = 1e-9

    public let id: Int, kind: StainKind, center: SIMD2<Double>, radius: Double
    /// A matrica húzásának iránya, egységvektor; a többi foltnál nulla.
    public let peel: SIMD2<Double>
    /// 0…1.
    public internal(set) var progress = 0.0
    public var isDone: Bool { progress >= 1 }
    /// A matrica felpöndörödött sarka: innen kell húzni.
    public var corner: SIMD2<Double> { center - peel * radius }

    private struct Hand: Hashable { let player: Int, limb: Limb }

    /// A dörzsölés iránya és az azóta megtett út.
    private struct Rub: Sendable { var direction: SIMD2<Double>?, run: SIMD2<Double> = .zero }

    private struct Grip: Sendable {
        let since: Double
        var seen: Double
        /// Innen húzza; `nil`, amíg csak fogja a sarkát.
        var anchor: SIMD2<Double>?
    }

    private var path = 0.0, turned = 0
    private var rubs: [Hand: Rub] = [:]
    private var grips: [Hand: Grip] = [:]

    init(id: Int, kind: StainKind, center: SIMD2<Double>, peel: SIMD2<Double> = .zero) {
        self.id = id
        self.kind = kind
        self.center = center
        self.peel = peel
        radius = kind.radius
    }

    // MARK: Tisztítás

    /// Egy kéz mozdulata; `strength` a szivacs ereje.
    mutating func add(_ move: ToolMove, sponge: Double, strength: Double) {
        guard !isDone, !move.limb.isFoot else { return }
        switch kind {
        case .mud where move.isTouching: rub(move, sponge, strength, needed: Self.mudPath, turns: 0)
        case .dropping where move.isTouching: rub(move, sponge, strength, needed: Self.droppingPath, turns: Self.turns)
        // Mozdulatlanul fogva a kéz lelógónak látszhat, a matricát attól még tartja.
        case .sticker: peel(move)
        default: break
        }
        if progress > 1 - Self.slack { progress = 1 }
    }

    mutating func add(_ strike: Strike) {
        guard kind == .web, !strike.limb.isFoot, strike.hits(center, radius: radius) else { return }
        progress = 1
    }

    private mutating func rub(_ move: ToolMove, _ sponge: Double, _ strength: Double, needed: Double, turns: Int) {
        let hand = Hand(player: move.player, limb: move.limb), from = move.from.center, to = move.to.center
        var rub = rubs[hand] ?? Rub()
        let contact = Glass.contact(from: from, to: to, near: center, radius: sponge / 2)
        if contact > 0 {
            path += contact * strength
            rub.run += to - from
            let long = length(rub.run)
            if long >= Self.turnPath {
                let direction = rub.run / long
                if let old = rub.direction, (old * direction).sum() < -Self.slack { turned += 1 }
                rub = Rub(direction: direction)
            }
        } else {
            rub.run = .zero
        }
        rubs[hand] = rub
        progress = min(path / needed, Double(min(turned, turns) + 1) / Double(turns + 1))
    }

    private mutating func peel(_ move: ToolMove) {
        let hand = Hand(player: move.player, limb: move.limb), place = move.to.center
        var grip = grips[hand].flatMap { move.time - $0.seen <= Self.gap + Self.slack ? $0 : nil }
        if let anchor = grip?.anchor {
            let way = place - anchor, long = length(way)
            if (way * peel).sum() >= long * 0.5.squareRoot() - Self.slack {
                progress = long / Self.pull
            } else if long > Self.grip {
                // Rossz irányba húzta, kicsúszott a kezéből.
                grip = nil
                progress = 0
            }
        } else if length(place - corner) <= Self.grip + Self.slack {
            let since = grip?.since ?? move.time
            grip = Grip(since: since, seen: move.time, anchor: move.time - since >= Self.hold - Self.slack ? place : nil)
        } else {
            grip = nil
        }
        grip?.seen = move.time
        grips[hand] = grip
    }

    // MARK: Elhelyezés

    /// Két folt közepe legalább ilyen messze van egymástól (m).
    private static let spacing = 0.35
    private static let ownOffset = 0.55, crossOffset = 0.30, jitter = 0.08

    /// Egy új ablak foltjai; a `window` 1-től számol. Minden megengedett fajta sorra kerül, mielőtt ismétlődne.
    static func scatter(_ count: Int, center: Double, width: Double, window: Int, profile: PlayerProfile, adapts: Bool,
                        using random: inout SplitMix64) -> [Stain] {
        let allowed = StainKind.allCases.filter { $0.firstWindow <= window }.shuffled(using: &random)
        // A pókhálók helye kötött, a többi hozzájuk igazodik.
        let kinds = (0..<count).map { allowed[$0 % allowed.count] }.sorted { $0 == .web && $1 != .web }
        var picker = TaskPicker(adapts: adapts), corners = [-1.0, 1].shuffled(using: &random)
        let moves = MoveKind.all.filter { !$0.limb.isFoot }, scale = adapts ? profile.reachScale : 1

        func spot(_ kind: StainKind) -> SIMD2<Double> {
            if kind == .web, let side = corners.popLast() { return clamp([center + side * width, .infinity], kind, center, width) }
            let move = picker.pick(from: moves, profile: profile, using: &random)
            let side = (move.limb == .leftHand) == (move.side == .own) ? -1.0 : 1
            let height = switch move.zone {
            case .low: 0.95
            case .mid: 1.40
            case .high: 1.95
            }
            let shift = SIMD2(Double.random(in: -jitter...jitter, using: &random), Double.random(in: -jitter...jitter, using: &random))
            return clamp([center + side * (move.side == .own ? ownOffset : crossOffset) * scale, height] + shift, kind, center, width)
        }

        var stains: [Stain] = []
        for (id, kind) in kinds.enumerated() {
            func room(_ spot: SIMD2<Double>) -> Double { stains.map { length($0.center - spot) }.min() ?? .infinity }
            var best = spot(kind)
            for _ in 0..<200 where room(best) < spacing {
                let other = spot(kind)
                if room(other) > room(best) { best = other }
            }
            stains.append(Stain(id: id, kind: kind, center: best, peel: kind == .sticker ? way(from: best, center, width, using: &random) : .zero))
        }
        return stains
    }

    /// A folt egészen az üvegen legyen.
    static func clamp(_ spot: SIMD2<Double>, _ kind: StainKind, _ center: Double, _ width: Double) -> SIMD2<Double> {
        let side = max(0, width / 2 - kind.radius)
        return [min(center + side, max(center - side, spot.x)), min(Pane.top - kind.radius, max(Pane.bottom + kind.radius, spot.y))]
    }

    /// Olyan húzásirány, amely az ablakon belül, kényelmes magasságban ér véget.
    private static func way(from spot: SIMD2<Double>, _ center: Double, _ width: Double, using random: inout SplitMix64) -> SIMD2<Double> {
        let ways = (0..<8).map { SIMD2(cos(Double($0) * .pi / 4), sin(Double($0) * .pi / 4)) }
        let free = ways.filter {
            let end = spot + $0 * (pull - StainKind.sticker.radius)
            return abs(end.x - center) <= width / 2 - 0.05 && (0.7...2.1).contains(end.y)
        }
        // Az ablak közepe felé mindig van hely.
        return free.randomElement(using: &random) ?? [spot.x > center ? -1 : 1, 0]
    }
}
