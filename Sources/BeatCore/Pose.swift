import Foundation

public enum Joint: String, CaseIterable, Sendable {
    case nose, neck, root
    case leftShoulder, rightShoulder, leftElbow, rightElbow, leftWrist, rightWrist
    case leftHip, rightHip, leftKnee, rightKnee, leftAnkle, rightAnkle

    public static let bones: [(Joint, Joint)] = [
        (.neck, .leftShoulder), (.leftShoulder, .leftElbow), (.leftElbow, .leftWrist),
        (.neck, .rightShoulder), (.rightShoulder, .rightElbow), (.rightElbow, .rightWrist),
        (.neck, .root), (.root, .leftHip), (.leftHip, .leftKnee), (.leftKnee, .leftAnkle),
        (.root, .rightHip), (.rightHip, .rightKnee), (.rightKnee, .rightAnkle),
    ]
}

/// Tükrözött testhelyzet: a játékos bal keze a kép bal oldalán van.
/// Egység a kép magassága, y felfelé nő.
public struct BodyPose: Sendable {
    public var time: Double
    public var points: [Joint: SIMD2<Double>]
    /// Bizonytalanul látott csuklók; csak a `HandTracker` használja, ha a várt helyükön vannak.
    public var faint: [Joint: SIMD2<Double>]

    public init(time: Double, points: [Joint: SIMD2<Double>], faint: [Joint: SIMD2<Double>] = [:]) {
        self.time = time
        self.points = points
        self.faint = faint
    }

    public subscript(_ joint: Joint) -> SIMD2<Double>? { points[joint] }

    public var center: SIMD2<Double>? { self[.root] ?? self[.neck] }

    var torso: Double? {
        guard let neck = self[.neck], let root = self[.root] else { return nil }
        return distance(neck, root)
    }

    var ankleHeight: Double? {
        guard let l = self[.leftAnkle], let r = self[.rightAnkle] else { return nil }
        return (l.y + r.y) / 2
    }
}

func distance(_ a: SIMD2<Double>, _ b: SIMD2<Double>) -> Double {
    let d = a - b
    return (d.x * d.x + d.y * d.y).squareRoot()
}

/// A játékos alaphelyzetének méretei.
public struct Calibration: Sendable {
    public var torso: Double
    public var hipHeight: Double
    /// Láb nélküli kalibrációnál `nil`.
    public var ankleHeight: Double?

    public var availableMoves: Set<Move> {
        Set(Move.allCases.filter { ankleHeight != nil || !$0.needsLegs })
    }

    public static let requiredPoses = 20

    /// `nil`, ha a test nem látszik eléggé, vagy a játékos még mozog.
    public init?(poses: [BodyPose]) {
        let usable = poses.filter { $0.torso != nil }
        guard usable.count >= Self.requiredPoses, usable.count * 10 >= poses.count * 8 else { return nil }
        let torso = Self.median(usable.compactMap(\.torso))
        let roots = usable.compactMap { $0[.root] }
        guard torso > 0.05, Self.isStill(usable) else { return nil }
        self.torso = torso
        hipHeight = Self.median(roots.map(\.y))
        let ankles = usable.compactMap(\.ankleHeight)
        ankleHeight = ankles.count * 10 >= usable.count * 6 ? Self.median(ankles) : nil
    }

    /// Igaz, ha a csípő alig mozdult el a képek között.
    static func isStill(_ poses: [BodyPose]) -> Bool {
        let torsos = poses.compactMap(\.torso), roots = poses.compactMap { $0[.root] }
        guard !torsos.isEmpty, let minX = roots.map(\.x).min(), let maxX = roots.map(\.x).max(),
              let minY = roots.map(\.y).min(), let maxY = roots.map(\.y).max() else { return false }
        let torso = median(torsos)
        return maxX - minX < torso * 0.8 && maxY - minY < torso * 0.4
    }

    private static func median(_ x: [Double]) -> Double { x.sorted()[x.count / 2] }
}
