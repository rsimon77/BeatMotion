/// Egy hosszú akadály időponttal és eredménnyel, a kirajzoláshoz.
public struct HoldTrackItem: Equatable, Sendable {
    public var id: Int
    public var hold: Hold
    /// Zenei idő (mp).
    public var start, end: Double
    /// Most fut, és a játékos jó helyen áll.
    public var isGood = false
    public var outcome = EventTrack.Outcome.upcoming
    /// Kell-e felirat: fajtánként az első két alkalommal.
    public var isLabelled = false
}

/// Egy játékos teljes állapota: láthatóság, kalibráció, mozdulatfelismerés, pontozás, pálya.
public struct PlayerRound: Sendable {
    /// Az éppen érvényes fokozat; a zene közben nőhet.
    public private(set) var difficulty: Difficulty
    private let firstDifficulty: Difficulty
    public private(set) var calibration: Calibration?
    public private(set) var judge: Judge
    public private(set) var track = EventTrack()
    public private(set) var holds: [HoldTrackItem] = []
    /// A `holds` minden változásánál nő.
    public private(set) var holdRevision = 0
    public private(set) var lastHoldJudgement: HoldJudgement?
    private var holdJudge = HoldJudge()
    private var stanceTracker: StanceTracker?
    /// A zene előre ismert részei; ha nem üres, az élő figyelés nem írja felül.
    private var sections: [SectionSpan] = []
    private var collector = CalibrationCollector()
    private var detector: MoveDetector?
    /// Egyetlen képből becsült kalibráció; egy rendes mérés még felülírja.
    private var isProvisional = false
    private var lastPose: BodyPose?
    /// Ennek a játéknak a száma: ugyanarra a zenére minden alkalommal más koreográfia jön.
    private var play: UInt64 = 0
    /// A zene éppen szóló része, ehhez igazodnak a következő mozdulatok.
    public private(set) var section = MusicSection.groove
    /// A dobok hallott mintája, ehhez igazodnak a következő mozdulatok; `nil`, amíg nem ismert.
    public private(set) var accents: Accents?
    /// Eddig az ütésig tart a bemelegítés; `nil`, ha nincs.
    public private(set) var warmUpEnd: Double?

    /// Mennyivel áll odébb a kezdőhelyétől, törzshosszban; jobbra pozitív.
    public private(set) var offset = 0.0

    public init(difficulty: Difficulty) {
        self.difficulty = difficulty
        firstDifficulty = difficulty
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
        if !jumping { moves = moves.filter { !$0.isJump } }
        return moves
    }

    /// Új pálya, tiszta pontszám, a kiválasztott első fokozattól. `start`: itt kezdődik a tánc,
    /// `seed`: a zene száma, `play`: ennek a játéknak a száma, `warmUp`: könnyű bemelegítéssel indul.
    public mutating func newChart(grid: BeatGrid, duration: Double, seed: UInt64, play: UInt64 = 0, jumping: Bool,
                                  start: Double = 0, warmUp: Bool = false, sections: [SectionSpan] = []) {
        self.sections = sections
        self.play = play
        offset = 0
        section = .groove
        accents = nil
        let from = start > 0 ? start + Chart.leadIn : nil
        warmUpEnd = warmUp ? Chart.firstBeat(grid: grid, from: from) + Chart.warmUpBeats : nil
        difficulty = firstDifficulty
        let chart = Chart.generate(grid: grid, duration: duration, difficulty: difficulty,
                                   allowed: allowedMoves(jumping: jumping), seed: seed, play: play,
                                   warmUpEnd: warmUpEnd, from: from, sections: sections)
        judge = Judge(events: chart.events, difficulty: difficulty)
        track = EventTrack(chart: chart, grid: grid, revision: track.revision)
        detector = calibration.map { MoveDetector(calibration: $0) }
        holdJudge = HoldJudge(holds: chart.holds)
        holds = []
        lastHoldJudgement = nil
        setHolds(chart.holds, grid: grid)
        stanceTracker = calibration.map { StanceTracker(calibration: $0) }
        // a kezdőhely az, ahol most áll
        if let lastPose { _ = stanceTracker?.stance(of: lastPose, isFrozen: true) }
    }

    /// Tempóváltás játék közben: `from` előtt minden marad, utána új pálya készül az új tempóra.
    public mutating func continueChart(grid: BeatGrid, from: Double, duration: Double, seed: UInt64, jumping: Bool,
                                       sections: [SectionSpan] = []) {
        if !sections.isEmpty { self.sections = sections }
        let old = track.items.map { ChartEvent(beat: $0.beat, move: $0.move, isFunny: $0.isFunny) }
        let kept = max(judge.resolvedCount, old.firstIndex { grid.time(atBeat: $0.beat) >= from } ?? old.count)
        // ami látszik, fut, vagy alatta megtartott mozdulat van, az marad
        let lastKept = kept > 0 ? old[kept - 1].beat : -.infinity
        let keptHolds = holds.enumerated().prefix {
            $0.offset < holdJudge.resolvedCount || grid.time(atBeat: $0.element.hold.beat) < from || $0.element.hold.beat <= lastKept
        }.map(\.element.hold)
        let chart = Chart.generate(grid: grid, duration: duration, difficulty: difficulty, allowed: allowedMoves(jumping: jumping),
                                   seed: seed, play: play &+ UInt64(kept) &+ UInt64(difficulty.level) << 32,
                                   section: section, warmUpEnd: warmUpEnd, keeping: Array(old[..<kept]), from: from, accents: accents,
                                   sections: self.sections, keepingHolds: keptHolds)
        judge.replaceEvents(with: chart.events)
        track.replace(after: kept, with: chart, grid: grid)
        holdJudge.replace(chart.holds)
        setHolds(chart.holds, grid: grid)
    }

    /// Csak futó zene alatt hívható. `pose` nélkül (vagy kalibráció nélkül) a mozdulat kimarad, nem hiba.
    public mutating func play(pose: BodyPose?, songTime: Double, grid: BeatGrid) -> [Judgement] {
        let seen = pose.flatMap { detector?.follow($0) }
        let before = judge.skipped
        let results = judge.observe(time: songTime, active: seen?.active, watched: seen?.watched ?? [], grid: grid)
        if !results.isEmpty || judge.skipped > before {
            // Időrendben jelöljük, különben a sorban haladó jelölés átugorna eseményeket.
            let outcomes = results.map { ($0.event, EventTrack.Outcome.judged($0.grade)) }
                + judge.skippedEvents[before...].map { ($0, .skipped) }
            for (event, outcome) in outcomes.sorted(by: { $0.0.beat < $1.0.beat }) { track.mark(event, outcome) }
        }
        judgeHolds(pose: pose, songTime: songTime, grid: grid)
        return results
    }

    private mutating func judgeHolds(pose: BodyPose?, songTime: Double, grid: BeatGrid) {
        let isFrozen = holdJudge.isHomeFrozen(at: songTime, grid: grid)
        let stance = pose.flatMap { stanceTracker?.stance(of: $0, isFrozen: isFrozen) }
        if let stance { offset = stance.offset }
        let first = holdJudge.resolvedCount
        for (i, result) in holdJudge.observe(time: songTime, stance: stance, grid: grid).enumerated() {
            var result = result
            if let grade = result.grade { result.points = judge.add(hold: grade) }
            holds[first + i].outcome = result.grade.map { .judged($0) } ?? .skipped
            holds[first + i].isGood = false
            lastHoldJudgement = result
            holdRevision += 1
        }
        let current = holdJudge.resolvedCount
        if current < holds.count, holds[current].isGood != holdJudge.isGood {
            holds[current].isGood = holdJudge.isGood
            holdRevision += 1
        }
    }

    /// Az eredmény a megmaradt akadályoknál megmarad.
    private mutating func setHolds(_ new: [Hold], grid: BeatGrid) {
        var seen: [HoldKind: Int] = [:]
        holds = new.enumerated().map { i, hold in
            seen[hold.kind, default: 0] += 1
            let old = i < holds.count && holds[i].hold == hold ? holds[i] : nil
            return HoldTrackItem(id: i, hold: hold, start: grid.time(atBeat: hold.beat), end: grid.time(atBeat: hold.end),
                                 isGood: old?.isGood ?? false, outcome: old?.outcome ?? .upcoming, isLabelled: seen[hold.kind]! <= 2)
        }
        holdRevision += 1
    }

    /// Az előre ismert részek nem illenek a zenére: innentől a hallott rész számít.
    public mutating func forgetSections() { sections = [] }

    /// A következő fokozat pályája a már látható akadályok után.
    public mutating func levelUp(to next: Difficulty, now: Double, grid: BeatGrid, duration: Double, seed: UInt64, jumping: Bool) {
        difficulty = next
        judge.change(to: next, fromBeat: grid.beat(at: now) + Road.previewBeats)
        renew(now: now, grid: grid, duration: duration, seed: seed, jumping: jumping)
    }

    /// A zene új részhez ért: a már látható akadályok után ahhoz illő mozdulatok jönnek.
    public mutating func follow(_ section: MusicSection, now: Double, grid: BeatGrid, duration: Double, seed: UInt64, jumping: Bool) {
        guard section != self.section else { return }
        self.section = section
        // az előre ismert részek pontosabbak
        guard sections.isEmpty else { return }
        renew(now: now, grid: grid, duration: duration, seed: seed, jumping: jumping)
    }

    /// Megváltozott a dobok mintája: a még nem látható mozdulatok ahhoz igazodnak.
    public mutating func follow(accents: Accents, now: Double, grid: BeatGrid, duration: Double, seed: UInt64, jumping: Bool) {
        guard accents != self.accents else { return }
        self.accents = accents
        renew(now: now, grid: grid, duration: duration, seed: seed, jumping: jumping)
    }

    /// Ami már látszik, az marad, utána új mozdulatok jönnek.
    private mutating func renew(now: Double, grid: BeatGrid, duration: Double, seed: UInt64, jumping: Bool) {
        // gyors zenénél nyolc ütés rövidebb, mint ameddig a hosszú akadályok látszanak
        continueChart(grid: grid, from: max(grid.time(atBeat: grid.beat(at: now) + Road.previewBeats), now + Road.longestPreview),
                      duration: duration, seed: seed, jumping: jumping)
    }

    public mutating func retime(_ grid: BeatGrid) {
        track.retime(grid)
        setHolds(holds.map(\.hold), grid: grid)
    }

    private mutating func use(_ found: Calibration, provisional: Bool) {
        calibration = found
        isProvisional = provisional
        detector = MoveDetector(calibration: found)
        stanceTracker = StanceTracker(calibration: found)
    }
}
