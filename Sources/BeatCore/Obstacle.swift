import Foundation

/// Tömör akadály a pályán: gátat átugrani, padlókockára rálépni, gerenda alá bújni, falat kikerülni vagy
/// egy tömb fölött terpeszbe állni. A kézzel, lábbal, testtel elérendő célpontokat a `Target` adja.
/// A sáv közepe x = 0, a padló y = 0, méterben, mint a `NeonFigure`.
public struct Obstacle: Sendable {
    /// Az út menti hossza; a padlókocka rövidebb.
    public let depth: Float
    private static let halfWidth: Float = 1.55

    /// A tömör tégla két sarka.
    public let low, high: SIMD2<Float>
    /// Lábnyomos padlólapok közepe.
    public let tiles: [Float]

    /// `nil`, ha a mozdulathoz nem kell akadály.
    public init?(for move: Move) {
        let w = Self.halfWidth
        var tiles: [Float] = []
        depth = move.isStomp || move == .hop ? 1.2 : 1.6
        switch move {
        case .jump, .jumpUp:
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
            (low, high) = ([-w, 2.02], [w, 2.62])
        case .squatUp:
            (low, high) = ([-0.38, 2.02], [0.38, 2.62])
        case .wideStance, .star, .widePunchLeft, .widePunchRight:
            (low, high) = ([-0.5, 0], [0.5, 0.42])
            tiles = [-0.98, 0.98]
        case .stepLeft:
            (low, high) = ([0.55, 0], [w, 2.5])
            tiles = [-1.02]
        case .stepRight:
            (low, high) = ([-w, 0], [-0.55, 2.5])
            tiles = [1.02]
        case .leftHandUp, .rightHandUp, .bothHandsUp, .leanLeft, .leanRight, .clap, .clapUp, .punchLeft, .punchRight,
             .armsOut, .fistsLeft, .fistsRight, .kneeLeft, .kneeRight, .kickLeft, .kickRight:
            return nil
        }
        self.tiles = tiles
    }

    /// Előjeles távolság az anyagtól: negatív, ha a pont benne van.
    public func distance(to p: SIMD2<Float>) -> Float {
        let middle = (low + high) / 2, half = (high - low) / 2
        let q = SIMD2(abs(p.x - middle.x), abs(p.y - middle.y)) - half
        let outside = SIMD2(max(q.x, 0), max(q.y, 0))
        return (outside * outside).sum().squareRoot() + min(max(q.x, q.y), 0)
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
}
