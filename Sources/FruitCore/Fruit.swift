import BeatCore

public enum FruitKind: String, CaseIterable, Sendable {
    case apple, orange, mango, pineapple, kiwi
    case melon, coconut
    case cactus, giant

    /// Lábbal kell eltalálni.
    public var isKick: Bool { self == .melon || self == .coconut }
}

/// Egy repülő, guruló vagy lebegő gyümölcs. A pályája csak az időtől függ, ezért megismételhető.
public struct Fruit: Identifiable, Sendable {
    public enum State: Equatable, Sendable {
        case flying
        case hit(time: Double, direction: SIMD2<Double>, player: Int)
        case gone
    }

    public let id: Int, kind: FruitKind, player: Int, move: MoveKind?
    public let start: Double, flight: Double, radius: Double
    public let target: SIMD2<Double>, enterX: Double
    public var state: State

    public init(id: Int, kind: FruitKind, player: Int, move: MoveKind?, start: Double, flight: Double, radius: Double,
                target: SIMD2<Double>, enterX: Double, state: State = .flying) {
        self.id = id
        self.kind = kind
        self.player = player
        self.move = move
        self.start = start
        self.flight = flight
        self.radius = radius
        self.target = target
        self.enterX = enterX
        self.state = state
    }

    /// Hol van `time` idejekor, ha senki nem találja el.
    public func position(at time: Double) -> SIMD2<Double> {
        let s = (time - start) / flight
        if kind == .giant { return target }
        if kind.isKick { return [rollX(s), bounceY(s)] }
        let height = target.y - (target.y + 0.4) * (2 * s - 1) * (2 * s - 1)
        return [enterX + (target.x - enterX) * 2 * s, height]
    }

    /// Ettől az időtől számít a találat.
    public var hittableFrom: Double {
        if kind == .giant { return start }
        return start + (kind.isKick ? 0.5 : 0.25) * flight
    }

    /// Begurul a célhoz, ott megáll, aztán gyorsulva visszagurul.
    private func rollX(_ s: Double) -> Double {
        if s < 0.6 { return enterX + (target.x - enterX) * max(0, s) / 0.6 }
        let back = min(1, max(0, (s - 0.9) / 0.1))
        return target.x + (enterX - target.x) * back * back
    }

    /// Közepes magasságnál pattog: a csúcsa a cél, és a célhoz érve éppen a csúcson van.
    private func bounceY(_ s: Double) -> Double {
        guard move?.zone == .mid else { return target.y }
        let ground = min(radius, target.y)
        let beat = (s - 0.5) / 0.2
        let u = beat - beat.rounded(.down)
        return ground + (target.y - ground) * (1 - (2 * u - 1) * (2 * u - 1))
    }
}
