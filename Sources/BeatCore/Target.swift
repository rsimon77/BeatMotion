/// Szembe jövő célpont: ide kell tenni a kezet, a lábat vagy a felsőtestet.
/// A középpont méterben, a `NeonFigure` koordináta-rendszerében.
public struct Target: Equatable, Sendable {
    public enum Part: Sendable { case hand, foot, body }

    public var part: Part
    public var center: SIMD2<Float>
    public var radius: Float

    public init(part: Part, center: SIMD2<Float>, radius: Float) {
        self.part = part
        self.center = center
        self.radius = radius
    }

    private static let handRadius: Float = 0.34
    private static let bodyRadius: Float = 0.42

    /// A mozdulathoz tartozó célpontok; üres, ha csak tömör akadály mutatja (lásd `Obstacle`).
    public static func targets(for move: Move) -> [Target] {
        let figure = NeonFigure(move)
        func at(_ joint: Joint) -> SIMD2<Float> { figure.joints[joint]! }
        func hand(_ center: SIMD2<Float>) -> Target { Target(part: .hand, center: center, radius: handRadius) }
        func foot(_ joint: Joint) -> Target { Target(part: .foot, center: at(joint), radius: handRadius) }
        let both = [hand(at(.leftWrist)), hand(at(.rightWrist))]
        switch move {
        case .leftHandUp, .punchLeft, .widePunchLeft: return [hand(at(.leftWrist))]
        case .rightHandUp, .punchRight, .widePunchRight: return [hand(at(.rightWrist))]
        case .bothHandsUp, .armsOut, .star, .squatUp, .jumpUp: return both
        case .clap, .clapUp: return [hand((at(.leftWrist) + at(.rightWrist)) / 2)]
        case .fistsLeft, .fistsRight:
            // a két ököl egymás mellett van, a két célpontot kicsit széthúzzuk, hogy ne érjen össze
            let middle = (at(.leftWrist).x + at(.rightWrist).x) / 2
            return [Joint.leftWrist, .rightWrist].map { hand([middle + (at($0).x < middle ? -0.42 : 0.42), at($0).y]) }
        case .kickLeft: return [foot(.leftAnkle)]
        case .kickRight: return [foot(.rightAnkle)]
        case .kneeLeft: return [foot(.leftKnee), hand(at(.rightWrist))]
        case .kneeRight: return [foot(.rightKnee), hand(at(.leftWrist))]
        case .leanLeft, .leanRight: return [Target(part: .body, center: figure.head, radius: bodyRadius)]
        case .wideStance, .squat, .jump, .hop, .stompLeft, .stompRight, .stepLeft, .stepRight: return []
        }
    }

    /// Igaz, ha a figura megfelelő testrésze benne van a célpontban.
    public func isReached(by figure: NeonFigure) -> Bool {
        let points: [SIMD2<Float>] = switch part {
        case .hand: [.leftWrist, .rightWrist].compactMap { figure.joints[$0] }
        case .foot: [.leftAnkle, .rightAnkle, .leftKnee, .rightKnee].compactMap { figure.joints[$0] }
        case .body: [figure.head]
        }
        return points.contains { p in
            let d = p - center
            return (d * d).sum() <= radius * radius
        }
    }
}
