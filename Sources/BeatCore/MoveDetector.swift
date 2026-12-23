import Foundation

/// Testhelyzetből mozdulatok. Minden küszöb a törzs hosszához viszonyul, így gyerekre és felnőttre is jó.
public struct MoveDetector: Sendable {
    private var base: Calibration
    private var clapArmed = false
    private var clapStart: Double?
    private var lastTime: Double?

    public init(calibration: Calibration) { base = calibration }

    public mutating func update(_ pose: BodyPose) -> Set<Move> {
        let t = base.torso
        var moves: Set<Move> = []

        if let neck = pose[.neck] {
            let limit = neck.y + 0.25 * t
            let left = pose[.leftWrist].map { $0.y > limit } ?? false
            let right = pose[.rightWrist].map { $0.y > limit } ?? false
            switch (left, right) {
            case (true, true): moves.insert(.bothHandsUp)
            case (true, false): moves.insert(.leftHandUp)
            case (false, true): moves.insert(.rightHandUp)
            default: break
            }
            if let root = pose[.root], neck.y > root.y {
                let angle = atan2(neck.x - root.x, neck.y - root.y) * 180 / .pi
                if angle < -15 { moves.insert(.leanLeft) }
                if angle > 15 { moves.insert(.leanRight) }
            }
        }
        if isClapping(pose, torso: t) { moves.insert(.clap) }
        moves.formUnion(legMoves(pose, torso: t))
        if moves.isEmpty { adapt(to: pose) }
        lastTime = pose.time
        return moves
    }

    private func legMoves(_ pose: BodyPose, torso t: Double) -> Set<Move> {
        guard let baseAnkle = base.ankleHeight, let root = pose[.root], let ankle = pose.ankleHeight,
              let left = pose[.leftAnkle], let right = pose[.rightAnkle] else { return [] }
        if abs(left.x - right.x) > 1.05 * t { return [.wideStance] }
        if root.y - ankle < 0.76 * (base.hipHeight - baseAnkle) { return [.squat] }
        if ankle > baseAnkle + 0.13 * t, root.y > base.hipHeight + 0.13 * t { return [.jump] }
        return []
    }

    /// Csak a kezek összeérkezése számít, az összetett kéz nem.
    private mutating func isClapping(_ pose: BodyPose, torso t: Double) -> Bool {
        guard let l = pose[.leftWrist], let r = pose[.rightWrist], let root = pose[.root] else { return false }
        let gap = distance(l, r)
        if gap > 0.6 * t { clapArmed = true; clapStart = nil }
        guard gap < 0.38 * t, (l.y + r.y) / 2 > root.y + 0.1 * t else { return false }
        if clapArmed { clapArmed = false; clapStart = pose.time }
        return clapStart.map { pose.time - $0 < 0.3 } ?? false
    }

    /// Lassan követi, ha a játékos közelebb vagy távolabb lép.
    private mutating func adapt(to pose: BodyPose) {
        guard let torso = pose.torso, let root = pose[.root] else { return }
        let dt = min(0.1, max(0, pose.time - (lastTime ?? pose.time)))
        let k = 1 - exp(-dt / 0.7)
        base.torso += k * (torso - base.torso)
        base.hipHeight += k * (root.y - base.hipHeight)
        if let old = base.ankleHeight, let new = pose.ankleHeight { base.ankleHeight = old + k * (new - old) }
    }
}
