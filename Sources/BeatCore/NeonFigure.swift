import Foundation

/// A bemutató figura testhelyzetei. Hátulról látjuk, a játékos bal keze a képen balra van.
/// Egység a világ métere, a padló y = 0.
public struct NeonFigure: Sendable {
    public var joints: [Joint: SIMD2<Float>]
    public var head: SIMD2<Float>
    /// A mozdulat szempontjából fontos végtagok, ezek aranyszínűek.
    public var key: Set<Joint>

    public static let neutral = NeonFigure(joints: [
        .neck: [0, 1.84], .root: [0, 1.12],
        .leftShoulder: [-0.33, 1.78], .rightShoulder: [0.33, 1.78],
        .leftElbow: [-0.50, 1.42], .rightElbow: [0.50, 1.42],
        .leftWrist: [-0.56, 1.04], .rightWrist: [0.56, 1.04],
        .leftHip: [-0.20, 1.10], .rightHip: [0.20, 1.10],
        .leftKnee: [-0.24, 0.60], .rightKnee: [0.24, 0.60],
        .leftAnkle: [-0.27, 0.09], .rightAnkle: [0.27, 0.09],
    ], head: [0, 2.17], key: [])

    private static let leftArm: Set<Joint> = [.leftElbow, .leftWrist]
    private static let rightArm: Set<Joint> = [.rightElbow, .rightWrist]
    private static let legs: Set<Joint> = [.leftKnee, .rightKnee, .leftAnkle, .rightAnkle]

    public init(joints: [Joint: SIMD2<Float>], head: SIMD2<Float>, key: Set<Joint>) {
        self.joints = joints
        self.head = head
        self.key = key
    }

    public init(_ move: Move) {
        self = Self.neutral
        func set(_ joint: Joint, _ x: Float, _ y: Float) { joints[joint] = [x, y] }
        switch move {
        case .leftHandUp:
            set(.leftElbow, -0.55, 2.22); set(.leftWrist, -0.55, 2.82)
            key = Self.leftArm
        case .rightHandUp:
            set(.rightElbow, 0.55, 2.22); set(.rightWrist, 0.55, 2.82)
            key = Self.rightArm
        case .bothHandsUp:
            set(.leftElbow, -0.70, 2.16); set(.leftWrist, -0.90, 2.74)
            set(.rightElbow, 0.70, 2.16); set(.rightWrist, 0.90, 2.74)
            key = Self.leftArm.union(Self.rightArm)
        case .wideStance:
            set(.neck, 0, 1.72); head = [0, 2.05]; set(.root, 0, 1.0)
            set(.leftShoulder, -0.33, 1.66); set(.rightShoulder, 0.33, 1.66)
            set(.leftElbow, -0.66, 1.33); set(.rightElbow, 0.66, 1.33)
            set(.leftWrist, -0.26, 1.08); set(.rightWrist, 0.26, 1.08)
            set(.leftHip, -0.20, 0.98); set(.rightHip, 0.20, 0.98)
            set(.leftKnee, -0.60, 0.56); set(.rightKnee, 0.60, 0.56)
            set(.leftAnkle, -0.98, 0.09); set(.rightAnkle, 0.98, 0.09)
            key = Self.legs
        case .squat:
            set(.neck, 0, 1.30); head = [0, 1.63]; set(.root, 0, 0.60)
            set(.leftShoulder, -0.33, 1.24); set(.rightShoulder, 0.33, 1.24)
            set(.leftElbow, -0.66, 1.06); set(.rightElbow, 0.66, 1.06)
            set(.leftWrist, -1.02, 1.10); set(.rightWrist, 1.02, 1.10)
            set(.leftHip, -0.22, 0.58); set(.rightHip, 0.22, 0.58)
            set(.leftKnee, -0.76, 0.64); set(.rightKnee, 0.76, 0.64)
            set(.leftAnkle, -0.54, 0.09); set(.rightAnkle, 0.54, 0.09)
            key = Self.legs
        case .leanLeft, .leanRight:
            let side: Float = move == .leanLeft ? -1 : 1
            set(.leftKnee, -0.36, 0.60); set(.rightKnee, 0.36, 0.60)
            set(.leftAnkle, -0.48, 0.09); set(.rightAnkle, 0.48, 0.09)
            // a felsőtest a csípő körül dől
            let angle = side * 36 * .pi / 180, pivot = joints[.root]!
            func tilt(_ p: SIMD2<Float>) -> SIMD2<Float> {
                let d = p - pivot
                return pivot + [d.x * cos(angle) + d.y * sin(angle), d.y * cos(angle) - d.x * sin(angle)]
            }
            for joint in [Joint.neck, .leftShoulder, .rightShoulder, .leftElbow, .rightElbow, .leftWrist, .rightWrist] {
                joints[joint] = tilt(joints[joint]!)
            }
            head = tilt(head)
            // a karok lazán lógnak, így a dőlő törzs tisztán látszik
            for (shoulder, elbow, wrist, out) in [(Joint.leftShoulder, Joint.leftElbow, Joint.leftWrist, Float(-1)),
                                                  (.rightShoulder, .rightElbow, .rightWrist, 1)] {
                let top = joints[shoulder]!, spread: Float = out == side ? 0.10 : 0.24
                joints[elbow] = top + [out * spread, -0.40]
                joints[wrist] = top + [out * spread * 1.4, -0.80]
            }
        case .clap:
            set(.leftElbow, -0.76, 1.34); set(.rightElbow, 0.76, 1.34)
            set(.leftWrist, -0.09, 1.55); set(.rightWrist, 0.09, 1.55)
            key = Self.leftArm.union(Self.rightArm)
        case .clapUp:
            set(.leftElbow, -0.52, 2.26); set(.rightElbow, 0.52, 2.26)
            set(.leftWrist, -0.08, 2.74); set(.rightWrist, 0.08, 2.74)
            key = Self.leftArm.union(Self.rightArm)
        case .punchLeft:
            // a másik ököl az állnál véd
            set(.leftElbow, -0.74, 1.76); set(.leftWrist, -1.16, 1.76)
            set(.rightElbow, 0.52, 1.36); set(.rightWrist, 0.24, 1.62)
            key = Self.leftArm
        case .punchRight:
            set(.rightElbow, 0.74, 1.76); set(.rightWrist, 1.16, 1.76)
            set(.leftElbow, -0.52, 1.36); set(.leftWrist, -0.24, 1.62)
            key = Self.rightArm
        case .stepLeft, .stepRight:
            // a test már a kilépő láb felé tart, a másik láb még hátul van
            let side: Float = move == .stepLeft ? -1 : 1
            let shift: Float = 0.24 * side
            for joint in [Joint.neck, .root, .leftShoulder, .rightShoulder, .leftHip, .rightHip,
                          .leftElbow, .rightElbow, .leftWrist, .rightWrist] { joints[joint]!.x += shift }
            head.x += shift
            let lead: (Joint, Joint) = side < 0 ? (.leftKnee, .leftAnkle) : (.rightKnee, .rightAnkle)
            let trail: (Joint, Joint) = side < 0 ? (.rightKnee, .rightAnkle) : (.leftKnee, .leftAnkle)
            set(lead.0, side * 0.72, 0.64); set(lead.1, side * 1.02, 0.09)
            set(trail.0, side * -0.08, 0.58); set(trail.1, side * -0.34, 0.09)
            key = [lead.0, lead.1]
        case .stompLeft, .stompRight, .kneeLeft, .kneeRight:
            // a kocka fölé emelt láb; a térdemeléshez a másik kéz is felmegy
            let left = move == .stompLeft || move == .kneeLeft, side: Float = left ? -1 : 1
            let isKnee = move == .kneeLeft || move == .kneeRight
            let knee = left ? Joint.leftKnee : .rightKnee, ankle = left ? Joint.leftAnkle : .rightAnkle
            set(knee, side * 0.46, isKnee ? 1.18 : 1.02); set(ankle, side * 0.46, isKnee ? 0.68 : 0.52)
            key = [knee, ankle]
            if isKnee {
                let elbow = left ? Joint.rightElbow : .leftElbow, wrist = left ? Joint.rightWrist : .leftWrist
                set(elbow, side * -0.55, 2.22); set(wrist, side * -0.55, 2.82)
                key.formUnion([elbow, wrist])
            }
        case .kickLeft, .kickRight:
            // egyenes láb oldalra
            let side: Float = move == .kickLeft ? -1 : 1
            let knee = side < 0 ? Joint.leftKnee : .rightKnee, ankle = side < 0 ? Joint.leftAnkle : .rightAnkle
            set(knee, side * 0.66, 0.92); set(ankle, side * 1.08, 0.70)
            key = [knee, ankle]
        case .armsOut:
            set(.leftElbow, -0.74, 1.76); set(.leftWrist, -1.16, 1.76)
            set(.rightElbow, 0.74, 1.76); set(.rightWrist, 1.16, 1.76)
            key = Self.leftArm.union(Self.rightArm)
        case .fistsLeft, .fistsRight:
            let side: Float = move == .fistsLeft ? -1 : 1
            let near: (Joint, Joint) = side < 0 ? (.leftElbow, .leftWrist) : (.rightElbow, .rightWrist)
            let far: (Joint, Joint) = side < 0 ? (.rightElbow, .rightWrist) : (.leftElbow, .leftWrist)
            set(near.0, side * 0.76, 1.66); set(near.1, side * 1.14, 1.96)
            set(far.0, side * 0.02, 1.48); set(far.1, side * 0.66, 1.84)
            key = Self.leftArm.union(Self.rightArm)
        case .star:
            self = NeonFigure(.wideStance)
            set(.leftElbow, -0.70, 2.02); set(.leftWrist, -0.98, 2.58)
            set(.rightElbow, 0.70, 2.02); set(.rightWrist, 0.98, 2.58)
            key.formUnion(Self.leftArm.union(Self.rightArm))
        case .widePunchLeft, .widePunchRight:
            self = NeonFigure(.wideStance)
            let punch = NeonFigure(move == .widePunchLeft ? .punchLeft : .punchRight)
            for joint in Self.leftArm.union(Self.rightArm) { joints[joint] = punch.joints[joint]! - [0, 0.12] }
            key.formUnion(punch.key)
        case .squatUp:
            self = NeonFigure(.squat)
            set(.leftElbow, -0.62, 1.66); set(.leftWrist, -0.78, 2.18)
            set(.rightElbow, 0.62, 1.66); set(.rightWrist, 0.78, 2.18)
            key.formUnion(Self.leftArm.union(Self.rightArm))
        case .hop:
            self = NeonFigure(.jump)
            // egyenes láb, lent tartott kar: kis páros szökkenés
            set(.leftElbow, -0.62, 1.72); set(.leftWrist, -0.86, 1.44)
            set(.rightElbow, 0.62, 1.72); set(.rightWrist, 0.86, 1.44)
            set(.leftKnee, -0.40, 1.00); set(.rightKnee, 0.40, 1.00)
            set(.leftAnkle, -0.46, 0.50); set(.rightAnkle, 0.46, 0.50)
            for joint in [Joint.neck, .root, .leftShoulder, .rightShoulder, .leftHip, .rightHip] { joints[joint]!.y -= 0.17 }
            head.y -= 0.17
        case .jumpUp:
            self = NeonFigure(.jump)
            for (joint, p) in joints { joints[joint] = p - [0, 0.2] }
            head.y -= 0.2
            set(.leftElbow, -0.64, 2.46); set(.leftWrist, -0.78, 2.98)
            set(.rightElbow, 0.64, 2.46); set(.rightWrist, 0.78, 2.98)
            key.formUnion(Self.leftArm.union(Self.rightArm))
        case .jump:
            let lift: Float = 0.55
            set(.leftElbow, -0.72, 1.72); set(.rightElbow, 0.72, 1.72)
            set(.leftWrist, -1.04, 2.00); set(.rightWrist, 1.04, 2.00)
            set(.leftKnee, -0.52, 0.74); set(.rightKnee, 0.52, 0.74)
            set(.leftAnkle, -0.28, 0.36); set(.rightAnkle, 0.28, 0.36)
            for (joint, p) in joints { joints[joint] = p + [0, lift] }
            head.y += lift
            key = Self.legs
        }
    }
}
