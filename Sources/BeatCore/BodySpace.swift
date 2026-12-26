public enum Limb: String, CaseIterable, Codable, Sendable {
    case leftHand, rightHand, leftFoot, rightFoot

    public var isFoot: Bool { self == .leftFoot || self == .rightFoot }

    public var joint: Joint {
        switch self {
        case .leftHand: .leftWrist
        case .rightHand: .rightWrist
        case .leftFoot: .leftAnkle
        case .rightFoot: .rightAnkle
        }
    }

    private var elbow: Joint? {
        switch self {
        case .leftHand: .leftElbow
        case .rightHand: .rightElbow
        default: nil
        }
    }

    /// A tenyér a csukló előtt van az alkar irányában; a lábnál a boka számít.
    public func tip(in pose: BodyPose) -> SIMD2<Double>? {
        guard let end = pose[joint] else { return nil }
        guard let elbow, let start = pose[elbow] else { return end }
        return end + (end - start) * 0.25
    }
}

/// A kamera képe és a figura világa (méter, a padló y = 0) közötti átszámítás a játékos saját méreteivel.
/// Kis és nagy gyereknek így ugyanaz a kör ugyanannyira van messze.
public struct BodySpace: Sendable {
    /// A mintafigura törzse és csípőmagassága.
    private static let torso = 0.72
    package static let hip = 1.12
    public let scale: Double, homeX: Double
    private let hipHeight: Double

    public init(torso: Double, hipHeight: Double, homeX: Double) {
        scale = Self.torso / torso
        self.hipHeight = hipHeight
        self.homeX = homeX
    }

    public init(_ calibration: Calibration, homeX: Double) {
        self.init(torso: calibration.torso, hipHeight: calibration.hipHeight, homeX: homeX)
    }

    public func figure(_ p: SIMD2<Double>) -> SIMD2<Double> {
        [(p.x - homeX) * scale, Self.hip + (p.y - hipHeight) * scale]
    }

    public func image(_ p: SIMD2<Double>) -> SIMD2<Double> {
        [p.x / scale + homeX, (p.y - Self.hip) / scale + hipHeight]
    }

    /// A kezek és lábak végpontjai a figura világában.
    public func limbs(of pose: BodyPose) -> [Limb: SIMD2<Double>] {
        var result: [Limb: SIMD2<Double>] = [:]
        for limb in Limb.allCases { result[limb] = limb.tip(in: pose).map(figure) }
        return result
    }
}

package func length(_ v: SIMD2<Double>) -> Double { (v * v).sum().squareRoot() }

/// Milyen messze van a `p` pont az `a`–`b` szakasztól.
package func distance(from p: SIMD2<Double>, toSegment a: SIMD2<Double>, _ b: SIMD2<Double>) -> Double {
    let ab = b - a, square = (ab * ab).sum()
    let t = square > 0 ? min(1, max(0, ((p - a) * ab).sum() / square)) : 0
    return length(p - (a + ab * t))
}
