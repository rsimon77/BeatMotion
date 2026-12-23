/// Az utolsó kb. 1,5 mp nyugodt állásából kalibrál. Ha a játékos mozog vagy eltűnik, a csúszó ablak újraindul.
public struct CalibrationCollector: Sendable {
    public static let window = 1.5
    /// 0…1
    public private(set) var progress = 0.0
    private var poses: [BodyPose] = []
    private let gap = 0.5, longest = 4.0

    public init() {}

    public mutating func add(_ pose: BodyPose) -> Calibration? {
        if let last = poses.last, pose.time - last.time > gap { poses = [] }
        guard pose.torso != nil else { return nil }
        poses.append(pose)
        while poses.count > 1, !Calibration.isStill(poses) { poses.removeFirst() }
        // Lassú kameránál hosszabb ablak kell, hogy meglegyen a szükséges képszám.
        while poses.count > Calibration.requiredPoses, pose.time - poses[1].time >= Self.window { poses.removeFirst() }
        while pose.time - poses[0].time > longest { poses.removeFirst() }
        let span = pose.time - poses[0].time
        progress = min(1, span / Self.window, Double(poses.count) / Double(Calibration.requiredPoses))
        return progress >= 1 ? Calibration(poses: poses) : nil
    }
}
