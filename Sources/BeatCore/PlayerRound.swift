/// Egy játékos teljes állapota: láthatóság, kalibráció, mozdulatfelismerés, pontozás, pálya.
public struct PlayerRound: Sendable {
    public let difficulty: Difficulty
    public private(set) var calibration: Calibration?
    public private(set) var judge: Judge
    public private(set) var track = EventTrack()
    private var collector = CalibrationCollector()
    private var detector: MoveDetector?
    /// Egyetlen képből becsült kalibráció; egy rendes mérés még felülírja.
    private var isProvisional = false
    private var lastPose: BodyPose?

    public init(difficulty: Difficulty) {
        self.difficulty = difficulty
        judge = Judge(events: [], difficulty: difficulty)
    }

    public var isCalibrated: Bool { calibration != nil }
    public var calibrationProgress: Double { calibration != nil && !isProvisional ? 1 : collector.progress }
    public var legsVisible: Bool { calibration.map { $0.ankleHeight != nil } ?? true }

    /// A legutóbbi testhelyzet; egy-két kimaradt képet elvisel.
    public func pose(at time: Double) -> BodyPose? {
        lastPose.flatMap { time - $0.time < 0.4 ? $0 : nil }
    }

    /// Minden kameraképnél.
    public mutating func see(_ pose: BodyPose?, time: Double) {
        guard let pose else { return }
        lastPose = pose
        guard calibration == nil || isProvisional, let found = collector.add(pose) else { return }
        use(found, provisional: false)
    }

    /// Kalibráció kihagyása: a legutóbbi testhelyzetből becsül. Ha nincs ilyen, egyelőre nem pontozunk.
    public mutating func useFallbackCalibration(at time: Double) {
        guard calibration == nil, let pose = lastPose, time - pose.time < 2,
              let guess = Calibration(poses: Array(repeating: pose, count: Calibration.requiredPoses)) else { return }
        use(guess, provisional: true)
    }

    public func allowedMoves(jumping: Bool) -> Set<Move> {
        var moves = calibration?.availableMoves ?? Set(Move.allCases.filter { !$0.needsLegs })
        if !jumping { moves.remove(.jump) }
        return moves
    }

    /// Új pálya, tiszta pontszám.
    public mutating func newChart(grid: BeatGrid, duration: Double, seed: UInt64, jumping: Bool) {
        let chart = Chart.generate(grid: grid, duration: duration, difficulty: difficulty,
                                   allowed: allowedMoves(jumping: jumping), seed: seed)
        judge = Judge(events: chart.events, difficulty: difficulty)
        track = EventTrack(chart: chart, grid: grid, revision: track.revision)
        detector = calibration.map { MoveDetector(calibration: $0) }
    }

    /// Tempóváltás játék közben: `from` előtt minden marad, utána új pálya készül az új tempóra.
    public mutating func continueChart(grid: BeatGrid, from: Double, duration: Double, seed: UInt64, jumping: Bool) {
        let old = track.items.map { ChartEvent(beat: $0.beat, move: $0.move) }
        let kept = max(judge.resolvedCount, old.firstIndex { grid.time(atBeat: $0.beat) >= from } ?? old.count)
        let chart = Chart.generate(grid: grid, duration: duration, difficulty: difficulty, allowed: allowedMoves(jumping: jumping),
                                   seed: seed &+ UInt64(kept), keeping: Array(old[..<kept]), from: from)
        judge.replaceEvents(with: chart.events)
        track.replace(after: kept, with: chart, grid: grid)
    }

    /// Csak futó zene alatt hívható. `pose` nélkül (vagy kalibráció nélkül) a mozdulat kimarad, nem hiba.
    public mutating func play(pose: BodyPose?, songTime: Double, grid: BeatGrid) -> [Judgement] {
        let active = pose.flatMap { detector?.update($0) }
        let before = judge.skipped
        let watched = pose.flatMap { detector?.watched(in: $0) } ?? []
        let results = judge.observe(time: songTime, active: active, watched: watched, grid: grid)
        if !results.isEmpty || judge.skipped > before {
            // Időrendben jelöljük, különben a sorban haladó jelölés átugorna eseményeket.
            let outcomes = results.map { ($0.event, EventTrack.Outcome.judged($0.grade)) }
                + judge.skippedEvents[before...].map { ($0, .skipped) }
            for (event, outcome) in outcomes.sorted(by: { $0.0.beat < $1.0.beat }) { track.mark(event, outcome) }
        }
        return results
    }

    public mutating func retime(_ grid: BeatGrid) { track.retime(grid) }

    private mutating func use(_ found: Calibration, provisional: Bool) {
        calibration = found
        isProvisional = provisional
        detector = MoveDetector(calibration: found)
    }
}
