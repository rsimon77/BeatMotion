import Testing
@testable import BeatCore

/// Mesterséges testhelyzetek a mintafigurából. A képen a törzs hossza `torso` (kis és nagy gyerek).
struct SyntheticPlayer {
    var torso = 0.2
    var root = SIMD2(0.8, 0.45)

    func image(_ p: SIMD2<Double>) -> SIMD2<Double> { root + (p - [0, 1.12]) * (torso / 0.72) }

    /// - Parameter changes: ízületek helye a figura méterében, a mintához képest felülírva.
    func pose(_ time: Double, _ figure: NeonFigure = .neutral, _ changes: [Joint: SIMD2<Double>] = [:]) -> BodyPose {
        var points = figure.joints.mapValues { image(SIMD2<Double>($0)) }
        for (joint, p) in changes { points[joint] = image(p) }
        return BodyPose(time: time, points: points)
    }

    var calibration: Calibration {
        Calibration(poses: Array(repeating: pose(0), count: Calibration.requiredPoses))!
    }
}
