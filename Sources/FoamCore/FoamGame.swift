import BeatCore

public enum FoamEvent: Equatable, Sendable {
    /// A `player` az ablak gazdája.
    case pane(player: Int, PaneEvent)
    case pedal(player: Int), bubble(player: Int)
    case pigeonLanded(player: Int), pigeonLeft(player: Int, chased: Bool)
    case gustWarning, ducked(player: Int), gustOver
    case bigPull(player: Int)
    /// Ketten egyszerre húzták le.
    case together
    /// Az ablakok 0-tól számolnak.
    case windowDone(Int), rise(to: Int)
    case finished
}

/// Ami az ablak előtt a kézben van; az ablak szakasza adja.
public enum FoamTool: Sendable { case sponge, squeegee, none }

/// Négy ablak, 1 vagy 2 játékos. A pont közös, levonás nincs.
public struct FoamGame {
    public enum Phase: Equatable, Sendable { case washing, bigPull(since: Double), rising(since: Double), finished }

    public struct Pigeon: Equatable, Sendable {
        /// Akinek az ablakára szállt.
        public let player: Int
        public let position: SIMD2<Double>, since: Double
    }

    public struct Bubble: Identifiable, Sendable {
        public let id: Int, player: Int
        public let radius: Double, isLow: Bool, since: Double
        public var position: SIMD2<Double>
    }

    public static let windowCount = 4, roomCount = 6
    /// Az emelkedés és a nagy lehúzás leghosszabb ideje.
    public static let riseTime = 3.0, bigPullTime = 5.0
    /// Ennyi a szélroham figyelmeztetése, és utána ennyi idő jut a guggolásra.
    public static let gustWarning = 1.5, gustTime = 3.0
    /// A galamb eddig marad; leszállás közben a mosó kéz még nem zavarja el.
    public static let pigeonTime = 4.0, pigeonLanding = 0.7
    /// Egy képkocka legfeljebb ennyit léptet, hogy akadozó kameránál se ugorjon a játék.
    private static let maxStep = 0.1
    /// Ennyi láthatatlanság után nincs új feladat és áll az idő; ennyi után tisztul meg magától az ablaka.
    private static let lostAfter = 0.5, awayAfter = 20.0
    /// Aki az új ablaknál sincs itt, arra már csak ennyit vár a társa. Ennyi után számít kilógónak a boka.
    private static let returnTime = 5.0, footless = 2.0
    /// A nagy lehúzás: a kezek e fölé, majd ennyi időn belül ez alá.
    private static let raised = 1.7, lowered = 0.9, pullTime = 2.0, togetherTime = 1.5
    private static let gustAt = 12.0, crouch = 0.25, crouchTime = 1.0
    private static let pigeonAt = 4.0...12.0, pigeonShare = 0.6, pigeonReach = 0.35
    /// Hol száll le, és honnan pottyant (m).
    private static let pigeonOffset = 0.35, pigeonHeight = 0.55, dropHeight = 0.95
    private static let bubbleRadius = 0.14, bubbleReach = 0.08, bubbleLife = 4.0, bubbleGap = 0.8, bubbleFirst = 0.8
    private static let bubbleHeights = 0.9...2.0, bubbleRise = 0.06
    private static let lowGap = 5.0, lowHeight = 0.25
    private static let slack = 1e-9

    private struct Seat: Sendable {
        /// Ennyi ideje nem látszik. Akit még nem látott a kamera, az hiányzik.
        var unseen = FoamGame.lostAfter
        /// Ebből ennyi, amíg a társa játszott.
        var absent = 0.0
        /// Ennyi ideje nem látszik a bokája, miközben ő igen.
        var footless = 0.0
        /// Az ablaka magától tisztult meg; a következőtől újra játszik.
        var isAway = false
        /// Mikor voltak utoljára fent a kezei, és mikor sikerült a nagy lehúzás.
        var raisedAt: Double?, pulledAt: Double?
        /// Mióta guggol a szélben, és megkapta-e érte a pontot.
        var crouchedSince: Double?, hasDucked = false
        var bubbleAt: Double?, lowAt: Double?
        /// A kezek vízszintes távolsága a csípőtől.
        var reaches: [Double] = []

        var isHere: Bool { unseen < FoamGame.lostAfter }
    }

    public let stage: StageMap, difficulty: FoamDifficulty
    /// Négy különböző szoba, 0…5.
    public let rooms: [Int]
    /// A játék saját órája; szünetben áll.
    public private(set) var time = 0.0
    public private(set) var phase = Phase.washing
    /// Hányadik ablak, 0-tól; az emelkedés felénél vált.
    public internal(set) var window = 0
    public internal(set) var panes: [Pane] = []
    public private(set) var tools: ToolTracker
    /// Az ablak közös idejéből hátralévő másodpercek.
    public internal(set) var remaining: Double
    public private(set) var score = 0
    public private(set) var pigeon: Pigeon?, bubbles: [Bubble] = []
    /// A széllökés kezdete a játék órájával.
    public private(set) var gust: Double?
    /// Senki sem látszik: minden áll.
    public private(set) var isPaused = false
    /// Az utolsó képkocka eseményei.
    public private(set) var events: [FoamEvent] = []
    /// Játékosonként a padlópedálok.
    public private(set) var pedals: [[Pedal]]
    /// A lezárt ablakok rögzített tisztasága.
    private(set) var settled: [Double] = []

    private let hasLegs: [Bool], profiles: [PlayerProfile], adapts: Bool
    private var seats: [Seat], detector: StrikeDetector, random: SplitMix64
    private var clock: Double?
    /// Az előző ablakokon lehúzott felület.
    private var washedBefore: [Double]
    /// Mikor kezdődött az ablak mosása, és mikor jöhet a galamb.
    private var washingSince = 0.0, pigeonDue = 0.0
    /// Az emelkedés közben már az új ablak látszik.
    public private(set) var hasRisen = false
    private var pigeonCame = false, gustCame = false
    private var nextBubble = 0

    /// - Parameters:
    ///   - hasLegs: játékosonként, látszik-e a bokája.
    ///   - profiles: a játékosok sorrendjében, annyi, ahány hely van a színpadon.
    public init(stage: StageMap, hasLegs: [Bool], difficulty: FoamDifficulty, profiles: [PlayerProfile], adapts: Bool, seed: UInt64) {
        let count = stage.homes.count
        precondition(profiles.count == count && hasLegs.count == count, "FoamGame: minden játékoshoz egy profil kell")
        self.stage = stage
        self.hasLegs = hasLegs
        self.difficulty = difficulty
        self.profiles = profiles
        self.adapts = adapts
        rooms = Self.rooms(seed: seed)
        random = SplitMix64(seed: seed &+ 1)
        tools = ToolTracker(stage: stage)
        detector = StrikeDetector(stage: stage)
        seats = Array(repeating: Seat(), count: count)
        washedBefore = Array(repeating: 0, count: count)
        remaining = difficulty.time(players: count)
        pedals = stage.homes.indices.map { player in
            guard hasLegs[player] else { return [] }
            return Self.outer(stage.homes, player).map { Pedal(home: stage.homes[player], side: $0) }
        }
        open()
        begin()
    }

    static func rooms(seed: UInt64) -> [Int] {
        var random = SplitMix64(seed: seed)
        return Array((0..<roomCount).shuffled(using: &random).prefix(windowCount))
    }

    /// Ketten csak a külső oldal használható, hogy ne lépjenek egymásra.
    private static func outer(_ homes: [Double], _ player: Int) -> [Double] {
        homes.count == 1 ? [-1, 1] : [homes[player] < homes[1 - player] ? -1 : 1]
    }

    // MARK: Eredmény

    /// Játékosonként az általuk lehúzott felület (m²).
    public var washed: [Double] {
        washedBefore.indices.map { player in washedBefore[player] + panes.reduce(0) { $0 + ($1.washed[player] ?? 0) } }
    }

    /// 1–3, a lezárt ablakok átlagos tisztaságából.
    public var stars: Int { Self.stars(settled) }

    static func stars(_ cleanliness: [Double]) -> Int {
        guard !cleanliness.isEmpty else { return 1 }
        let mean = cleanliness.reduce(0, +) / Double(cleanliness.count) + slack
        return mean >= 0.95 ? 3 : mean >= 0.75 ? 2 : 1
    }

    /// A játék végén menthető profilok; kikapcsolt igazításnál a kapottak.
    public var learned: [PlayerProfile] {
        guard adapts else { return profiles }
        return zip(profiles, seats).map { profile, seat in
            guard !seat.reaches.isEmpty else { return profile }
            var profile = profile
            profile.blend(reach: seat.reaches.sorted()[Int((Double(seat.reaches.count - 1) * 0.95).rounded())])
            return profile
        }
    }

    /// Játékosonként, hogy a kamera most látja-e.
    public var isHere: [Bool] { seats.map(\.isHere) }

    /// Akinek az ablaka magától tisztult meg, és a következőre vár.
    public var isAway: [Bool] { seats.map(\.isAway) }

    /// Kinek sikerült már ennél az ablaknál a nagy lehúzás.
    public var hasPulled: [Bool] { seats.map { $0.pulledAt != nil } }

    /// Ki guggolt már le a mostani széllökésben.
    public var hasDucked: [Bool] { seats.map { gust != nil && $0.hasDucked } }

    // MARK: Egy képkocka

    /// A `poses` indexe a játékos, `nil`, ha a kamera nem látja; `time` a kamera ideje.
    public mutating func add(_ poses: [BodyPose?], time now: Double) {
        events = []
        if let clock, now <= clock { return }
        let delta = clock.map { min(now - $0, Self.maxStep) } ?? 0
        clock = now
        let moves = tools.add(poses, time: now), strikes = detector.add(tools.tracked, time: now)
        guard phase != .finished else { return }
        for player in seats.indices {
            let isSeen = tools.tracked[player].flatMap { stage.root(of: $0, player: player) } != nil
            seats[player].unseen = isSeen ? 0 : seats[player].unseen + delta
        }
        isPaused = !seats.contains { $0.isHere }
        guard !isPaused else { return }
        time += delta
        for player in seats.indices { seats[player].absent = seats[player].isHere ? 0 : seats[player].absent + delta }
        measure(moves)

        switch phase {
        case .washing: wash(moves, strikes, delta)
        case .bigPull(let since):
            for i in panes.indices {
                panes[i].shower()
                _ = panes[i].add([], strikes: [], elapsed: delta)
            }
            pull(since)
        case .rising(let since):
            for i in panes.indices { _ = panes[i].add([], strikes: [], elapsed: delta) }
            if !hasRisen, time - since >= Self.riseTime / 2 - Self.slack {
                hasRisen = true
                window += 1
                open()
            }
            if time - since >= Self.riseTime - Self.slack {
                phase = .washing
                begin()
            }
        case .finished: break
        }
    }

    private mutating func measure(_ moves: [ToolMove]) {
        for move in moves where !move.limb.isFoot && move.isTouching {
            guard let pose = tools.tracked[move.player], pose[.root] != nil, let root = stage.root(of: pose, player: move.player) else { continue }
            seats[move.player].reaches.append(abs(move.to.center.x - root.x))
        }
    }

    /// Új, koszos ablakok.
    private mutating func open() {
        washedBefore = washed
        panes = stage.homes.indices.map { player in
            Pane(center: stage.homes[player], width: Pane.width(players: stage.homes.count, profile: profiles[player], adapts: adapts),
                 difficulty: difficulty, window: window + 1, hasFeet: hasLegs[player], profile: profiles[player], adapts: adapts, seed: random.next())
        }
        remaining = difficulty.time(players: panes.count)
        for player in seats.indices {
            (seats[player].isAway, seats[player].raisedAt, seats[player].pulledAt) = (false, nil, nil)
            (seats[player].bubbleAt, seats[player].lowAt) = (nil, nil)
        }
    }

    /// Kezdődhet a mosás.
    private mutating func begin() {
        hasRisen = false
        washingSince = time
        for player in seats.indices { seats[player].absent = min(seats[player].absent, Self.awayAfter - Self.returnTime) }
        pigeonDue = time + Double.random(in: Self.pigeonAt, using: &random)
        (pigeonCame, gustCame) = (false, false)
    }

    // MARK: Mosás

    private mutating func wash(_ moves: [ToolMove], _ strikes: [Strike], _ delta: Double) {
        press()
        for player in panes.indices {
            let feet = tools.tracked[player].map { pose in Limb.allCases.contains { $0.isFoot && pose[$0.joint] != nil } }
            if let feet { seats[player].footless = feet ? 0 : seats[player].footless + delta }
            panes[player].watch(seesFeet: seats[player].footless < Self.footless)
            count(panes[player].add(moves.filter { nearest($0.to.center.x) == player }, strikes: strikes, elapsed: delta), player)
            if !seats[player].isAway, seats[player].absent >= Self.awayAfter {
                seats[player].isAway = true
                panes[player].rinse()
            }
        }
        blow(delta)
        visit(strikes)
        float(moves, delta)

        let washing = panes.contains { $0.stage == .foam || $0.stage == .wipe }
        if washing {
            guard gust == nil, seats.allSatisfy({ $0.isHere || $0.isAway }) else { return }
            remaining = max(0, remaining - delta)
            guard remaining <= 0 else { return }
            for player in panes.indices { count(panes[player].timeUp(), player) }
            // Ha ezzel mindenki kész, jöhet a nagy lehúzás.
            if panes.contains(where: { $0.stage == .foam || $0.stage == .wipe }) { close() }
        } else if gust == nil {
            if panes.contains(where: { $0.stage == .waiting }) {
                score += Int(remaining) * FoamPoints.second
                bubbles = []
                phase = .bigPull(since: time)
            } else {
                close()
            }
        }
    }

    private mutating func count(_ news: [PaneEvent], _ player: Int) {
        for event in news {
            events.append(.pane(player: player, event))
            switch event {
            case .stainDone: score += FoamPoints.stain
            case .wiped(let streakFree): score += FoamPoints.window + (streakFree ? FoamPoints.streakFree : 0)
            case .foamed, .sponge: break
            }
        }
    }

    /// Melyik ablak előtt jár a szerszám; a falközben a közelebbié.
    private func nearest(_ x: Double) -> Int {
        func gap(_ pane: Pane) -> Double { abs(x - pane.glass.origin.x - pane.glass.size.x / 2) - pane.glass.size.x / 2 }
        return panes.indices.min { gap(panes[$0]) < gap(panes[$1]) }!
    }

    /// Mi van a kézben az adott helyen.
    public func tool(at point: SIMD2<Double>) -> FoamTool {
        switch panes[nearest(point.x)].stage {
        case .foam: .sponge
        case .wipe: .squeegee
        case .waiting, .rinsed: .none
        }
    }

    private mutating func press() {
        for player in pedals.indices {
            guard let pose = tools.tracked[player] else { continue }
            let feet = stage.limbs(of: pose, player: player).filter { $0.key.isFoot }.map(\.value)
            for i in pedals[player].indices where pedals[player][i].press(feet) {
                guard panes[player].stage == .foam || panes[player].stage == .wipe else { continue }
                panes[player].refill()
                events.append(.pedal(player: player))
            }
        }
    }

    /// Az ablakok lezárása: a tisztaság rögzül, a maradékot az öblítővíz viszi.
    private mutating func close() {
        if pigeon != nil { leave(chased: false) }
        bubbles = []
        gust = nil
        for i in panes.indices {
            panes[i].rinse()
            if !seats[i].isAway { settled.append(panes[i].cleanliness) }
        }
        events.append(.windowDone(window))
        if window + 1 < Self.windowCount {
            phase = .rising(since: time)
            events.append(.rise(to: window + 1))
        } else {
            phase = .finished
            events.append(.finished)
        }
    }

    // MARK: Nagy lehúzás

    private mutating func pull(_ since: Double) {
        for player in seats.indices where seats[player].isHere && !seats[player].isAway && seats[player].pulledAt == nil {
            guard let pose = tools.tracked[player] else { continue }
            let limbs = stage.limbs(of: pose, player: player)
            guard let left = limbs[.leftHand]?.y, let right = limbs[.rightHand]?.y else { continue }
            if min(left, right) > Self.raised { seats[player].raisedAt = time }
            guard max(left, right) < Self.lowered, let raisedAt = seats[player].raisedAt, time - raisedAt <= Self.pullTime + Self.slack else { continue }
            let others = seats.compactMap(\.pulledAt)
            seats[player].pulledAt = time
            score += FoamPoints.bigPull
            events.append(.bigPull(player: player))
            if let first = others.first, time - first <= Self.togetherTime + Self.slack {
                score += FoamPoints.together
                events.append(.together)
            }
        }
        let isDone = seats.allSatisfy { $0.isAway || $0.pulledAt != nil }
        if isDone || time - since >= Self.bigPullTime - Self.slack { close() }
    }

    // MARK: Meglepetések

    private mutating func visit(_ strikes: [Strike]) {
        if let pigeon {
            if panes[pigeon.player].stage != .foam || !seats[pigeon.player].isHere {
                leave(chased: false)
            } else if time - pigeon.since >= Self.pigeonLanding - Self.slack, strikes.contains(where: { !$0.limb.isFoot && distance(from: pigeon.position, toSegment: $0.from, $0.to) <= Self.pigeonReach }) {
                score += FoamPoints.pigeon
                leave(chased: true)
            } else if time - pigeon.since >= Self.pigeonTime - Self.slack {
                panes[pigeon.player].drop(at: [pigeon.position.x, Self.dropHeight])
                leave(chased: false)
            }
            return
        }
        guard window >= 1, !pigeonCame, gust == nil, time >= pigeonDue else { return }
        let hosts = panes.indices.filter { panes[$0].stage == .foam && seats[$0].isHere && panes[$0].glass.foamedShare <= Self.pigeonShare }
        guard let player = hosts.randomElement(using: &random) else { return }
        pigeonCame = true
        let side = Bool.random(using: &random) ? 1.0 : -1
        pigeon = Pigeon(player: player, position: [stage.homes[player] + side * Self.pigeonOffset, Self.pigeonHeight], since: time)
        events.append(.pigeonLanded(player: player))
    }

    private mutating func leave(chased: Bool) {
        guard let pigeon else { return }
        events.append(.pigeonLeft(player: pigeon.player, chased: chased))
        self.pigeon = nil
    }

    private mutating func blow(_ delta: Double) {
        guard let start = gust else {
            guard window == 2, !gustCame, pigeon == nil, time - washingSince >= Self.gustAt,
                  panes.contains(where: { $0.stage == .foam || $0.stage == .wipe }) else { return }
            gustCame = true
            gust = time
            for player in seats.indices { (seats[player].crouchedSince, seats[player].hasDucked) = (nil, false) }
            events.append(.gustWarning)
            return
        }
        guard time - start >= Self.gustWarning - Self.slack else { return }
        for player in seats.indices where !seats[player].hasDucked {
            guard let pose = tools.tracked[player], pose[.root] != nil, let hip = stage.root(of: pose, player: player)?.y,
                  hip <= BodySpace.hip - Self.crouch + Self.slack else {
                seats[player].crouchedSince = nil
                continue
            }
            let since = seats[player].crouchedSince ?? time
            seats[player].crouchedSince = since
            guard time - since >= Self.crouchTime - Self.slack else { continue }
            seats[player].hasDucked = true
            score += FoamPoints.duck
            events.append(.ducked(player: player))
        }
        let isDone = seats.allSatisfy { $0.hasDucked || !$0.isHere }
        if isDone || time - start >= Self.gustWarning + Self.gustTime - Self.slack {
            gust = nil
            events.append(.gustOver)
        }
    }

    /// Szappanbuborékok annak, aki már végzett, és egy-egy alacsony a lehúzás közben, a lábnak.
    private mutating func float(_ moves: [ToolMove], _ delta: Double) {
        for i in bubbles.indices where !bubbles[i].isLow { bubbles[i].position.y += Self.bubbleRise * delta }
        bubbles.removeAll { bubble in
            if time - bubble.since >= Self.bubbleLife { return true }
            // A mozdulatlanul lelógó kézen nem pukkan ki.
            guard let move = moves.first(where: {
                $0.isTouching && distance(from: bubble.position, toSegment: $0.from.center, $0.to.center) <= bubble.radius + Self.bubbleReach
            }) else { return false }
            score += FoamPoints.bubble
            events.append(.bubble(player: move.player))
            return true
        }
        for player in panes.indices {
            let home = stage.homes[player]
            if panes[player].stage == .waiting, seats[player].isHere {
                let due = seats[player].bubbleAt ?? time + Self.bubbleFirst
                seats[player].bubbleAt = due
                if time >= due - Self.slack {
                    seats[player].bubbleAt = due + Self.bubbleGap
                    let x = Double.random(in: -0.6...0.6, using: &random), y = Double.random(in: Self.bubbleHeights, using: &random)
                    blowBubble(player, [home + x, y], isLow: false)
                }
            }
            if panes[player].stage == .wipe, hasLegs[player], seats[player].isHere, seats[player].footless < Self.footless {
                let due = seats[player].lowAt ?? time + Self.lowGap
                seats[player].lowAt = due
                if time >= due - Self.slack {
                    seats[player].lowAt = due + Self.lowGap
                    let side = Self.outer(stage.homes, player).randomElement(using: &random)!
                    blowBubble(player, [home + side * Pedal.offset, Self.lowHeight], isLow: true)
                }
            }
        }
    }

    private mutating func blowBubble(_ player: Int, _ position: SIMD2<Double>, isLow: Bool) {
        bubbles.append(Bubble(id: nextBubble, player: player, radius: Self.bubbleRadius, isLow: isLow, since: time, position: position))
        nextBubble += 1
    }
}
