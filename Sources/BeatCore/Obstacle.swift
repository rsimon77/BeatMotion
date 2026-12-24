import Foundation

/// Akadály a pályán. Az alakja maga mondja meg, mit kell csinálni: test alakú lyukba kell beleállni,
/// gátat átugrani, padlókockára rálépni, gerenda alá bújni, falat kikerülni vagy egy tömb fölött terpeszbe állni.
/// A sáv közepe x = 0, a padló y = 0, méterben, mint a `NeonFigure`.
public struct Obstacle: Sendable {
    /// A lyuk egy testrésze: lekerekített szakasz.
    public struct Limb: Sendable {
        public var a, b: SIMD2<Float>
        public var radius: Float
        /// A mozdulat szempontjából fontos testrész, ezt emeli ki a rajz.
        public var isKey: Bool
    }

    /// Az út menti hossza; a padlókocka rövidebb.
    public let depth: Float
    private static let halfWidth: Float = 1.55
    private static let height: Float = 3.3

    /// A tömör tégla két sarka.
    public let low, high: SIMD2<Float>
    /// Test alakú kivágás a téglában; üres, ha az akadály tömör.
    public let hole: [Limb]
    /// Lábnyomos padlólapok közepe.
    public let tiles: [Float]

    public init(for move: Move) {
        let w = Self.halfWidth, h = Self.height
        var tiles: [Float] = [], hole: [Limb] = []
        depth = move.isStomp || move == .hop ? 1.2 : 1.6
        switch move {
        case .jump:
            (low, high) = ([-w, 0], [w, 0.5])
        case .stompLeft:
            (low, high) = ([-0.90, 0], [-0.06, 0.34])
            tiles = [-0.48]
        case .stompRight:
            (low, high) = ([0.06, 0], [0.90, 0.34])
            tiles = [0.48]
        case .hop:
            (low, high) = ([-0.90, 0], [0.90, 0.34])
            tiles = [-0.48, 0.48]
        case .squat:
            (low, high) = ([-w, 2.02], [w, h])
        case .wideStance:
            (low, high) = ([-0.5, 0], [0.5, 0.42])
            tiles = [-0.98, 0.98]
        case .stepLeft:
            (low, high) = ([0.55, 0], [w, h])
            tiles = [-1.02]
        case .stepRight:
            (low, high) = ([-w, 0], [-0.55, h])
            tiles = [1.02]
        case .leftHandUp, .rightHandUp, .bothHandsUp, .leanLeft, .leanRight, .clap, .clapUp, .punchLeft, .punchRight,
             .armsOut, .fistsLeft, .fistsRight, .star, .widePunchLeft, .widePunchRight, .kneeLeft, .kneeRight, .kickLeft, .kickRight, .squatUp, .jumpUp:
            (low, high) = ([-w, 0], [w, h])
            hole = Self.hole(for: NeonFigure(move), leaning: move == .leanLeft || move == .leanRight)
        }
        self.tiles = tiles
        self.hole = hole
    }

    private static func hole(for figure: NeonFigure, leaning: Bool) -> [Limb] {
        func limb(_ a: Joint, _ b: Joint, _ radius: Float = 0.19, isKey: Bool = false) -> Limb {
            Limb(a: figure.joints[a]!, b: figure.joints[b]!, radius: radius, isKey: isKey || figure.key.contains(b))
        }
        return [
            limb(.leftShoulder, .leftElbow), limb(.leftElbow, .leftWrist),
            limb(.rightShoulder, .rightElbow), limb(.rightElbow, .rightWrist),
            limb(.leftHip, .leftKnee), limb(.leftKnee, .leftAnkle),
            limb(.rightHip, .rightKnee), limb(.rightKnee, .rightAnkle),
            limb(.leftShoulder, .rightShoulder, isKey: leaning),
            limb(.neck, .root, 0.32, isKey: leaning),
            Limb(a: figure.head, b: figure.joints[.neck]!, radius: 0.16, isKey: leaning),
            Limb(a: figure.head, b: figure.head, radius: 0.32, isKey: leaning),
        ]
    }

    /// Előjeles távolság az anyagtól: negatív, ha a pont benne van.
    public func distance(to p: SIMD2<Float>) -> Float {
        let middle = (low + high) / 2, half = (high - low) / 2
        let q = SIMD2(abs(p.x - middle.x), abs(p.y - middle.y)) - half
        let outside = SIMD2(max(q.x, 0), max(q.y, 0))
        let box = length(outside) + min(max(q.x, q.y), 0)
        let body = hole.map { Self.distance(p, $0.a, $0.b) - $0.radius }.min() ?? .infinity
        return max(box, -body)
    }

    /// Mekkora hely marad a figura és az akadály között; negatív, ha beleütközik.
    public func clearance(of figure: NeonFigure) -> Float {
        let limb: Float = 0.105, head: Float = 0.24
        var least = distance(to: figure.head) - head
        for (a, b) in Joint.bones {
            guard let from = figure.joints[a], let to = figure.joints[b] else { continue }
            for k in 0...12 { least = min(least, distance(to: from + (to - from) * (Float(k) / 12)) - limb) }
        }
        return least
    }

    private func length(_ v: SIMD2<Float>) -> Float { (v * v).sum().squareRoot() }

    private static func distance(_ p: SIMD2<Float>, _ a: SIMD2<Float>, _ b: SIMD2<Float>) -> Float {
        let axis = b - a, d = p - a
        let h = min(1, max(0, (d * axis).sum() / max((axis * axis).sum(), 0.0001)))
        let e = d - axis * h
        return (e * e).sum().squareRoot()
    }
}
