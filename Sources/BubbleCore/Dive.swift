import BeatCore

public enum DiveDifficulty: String, Codable, CaseIterable, Sendable {
    case easy, normal, hard

    /// Egy csoport ennyi ideig marad nyitva.
    public var groupTime: Double {
        switch self {
        case .easy: 6
        case .normal: 5
        case .hard: 4
        }
    }

    /// Hullámonként legfeljebb ennyi lábas csoport.
    var footGroups: Int { self == .easy ? 3 : Dive.groupsPerWave }
}

/// Egy merülés: három hullám, amelyben a lékekre rá kell tartani a kezet vagy a lábat.
/// Az idő a kamera képeinek ideje, a helyek a közös színpad méterei.
public struct Dive: Sendable {
    public struct Leak: Identifiable, Sendable {
        public let id: Int
        /// Az egy pózhoz tartozó lékek közös száma.
        public let group: Int
        /// Akinek szól; betömni bárki betömheti.
        public let player: Int
        public let center: SIMD2<Double>
        public let isFoot: Bool
        public let openedAt: Double
        /// 0…1, mennyire forrt már be.
        public internal(set) var progress = 0.0
        /// Mikor látszott utoljára olyan végtag, amelyik betömheti.
        var seenAt: Double
    }

    /// Egy betömött lék a kirajzoláshoz.
    public struct Seal: Sendable {
        public var leak: Leak
        public var time: Double
        public var points: Int
    }

    public static let groupsPerWave = 8, waveCount = 3
    public static let waveTime = 25.0, breakTime = 3.0
    private static let holdTime = 0.6, dropout = 0.5, pause = 0.4, mostLeaks = 5

    private struct Player: Sendable {
        var hasLegs: Bool
        var nextAt = 0.0
        var groups = 0, footGroups = 0
        var used: [LeakPose] = []
        var openedAt: Double?
        var frames = 0, present = 0
    }

    public let map: StageMap
    public let difficulty: DiveDifficulty
    /// 0-tól; szünetben már a következő hullám száma.
    public private(set) var wave = 0
    public private(set) var isWaveRunning = false
    public private(set) var isFinished = false
    public private(set) var leaks: [Leak] = []
    public private(set) var seals: [Seal] = []
    public private(set) var sealed = 0, missed = 0, score = 0
    /// 0…1, csak látvány.
    public private(set) var water = 0.0
    public private(set) var now: Double
    private var players: [Player]
    private var random: SplitMix64
    /// A szünet vagy a hullám vége.
    private var until: Double
    private var nextID = 0

    public init(map: StageMap, difficulty: DiveDifficulty, hasLegs: [Bool], start: Double, seed: UInt64) {
        self.map = map
        self.difficulty = difficulty
        players = hasLegs.map { Player(hasLegs: $0) }
        now = start
        until = start + Self.breakTime
        random = SplitMix64(seed: seed)
    }

    /// Lék sugara méterben.
    public static func radius(_ difficulty: DiveDifficulty) -> Double {
        switch difficulty {
        case .easy: 0.34
        case .normal: 0.28
        case .hard: 0.22
        }
    }

    public var radius: Double { Self.radius(difficulty) }
    /// A hullámból vagy a szünetből hátralévő idő.
    public var remaining: Double { max(0, until - now) }

    /// 1–3. Bronz mindig jár; csak a lezárult lékek számítanak.
    public var stars: Int {
        let share = Double(sealed) / Double(max(1, sealed + missed))
        return sealed == 0 || share < 0.65 ? 1 : share < 0.85 ? 2 : 3
    }

    public mutating func add(_ poses: [BodyPose?], time: Double) {
        guard !isFinished, time > now else { return }
        // Akadozó kameránál se ugorjon nagyot a haladás.
        let delta = min(time - now, 0.1)
        now = time
        seals.removeAll { time - $0.time > 1.5 }

        guard isWaveRunning else {
            water = max(0, water - delta * 0.15)
            if time >= until { startWave() }
            return
        }
        let limbs = players.indices.map { i in
            poses.indices.contains(i) ? poses[i].map { map.limbs(of: $0, player: i) } : nil
        }
        hold(limbs.compactMap { $0 }, delta)
        water = min(1, max(0, water + delta * (leaks.isEmpty ? -0.06 : 0.025 * Double(leaks.count))))
        for i in players.indices { step(i, isPresent: limbs[i] != nil, limbs.compactMap { $0 }) }

        let isDone = leaks.isEmpty && players.allSatisfy { $0.groups >= Self.groupsPerWave && $0.openedAt == nil }
        if isDone { score += Int(remaining) * 10 }
        if isDone || time >= until { endWave() }
    }

    // MARK: Hullámok

    private mutating func startWave() {
        isWaveRunning = true
        until = now + Self.waveTime
        for i in players.indices {
            // A második játékos fél ütemmel később kezd, így folyamatosan történik valami.
            players[i] = Player(hasLegs: players[i].hasLegs, nextAt: now + Double(i) * 0.4)
        }
    }

    private mutating func endWave() {
        // Ami éppen nyitva van, az nem számít kimaradtnak.
        leaks = []
        isWaveRunning = false
        if wave + 1 < Self.waveCount {
            wave += 1
            until = now + Self.breakTime
        } else {
            isFinished = true
        }
    }

    // MARK: Lékek

    private mutating func hold(_ bodies: [[Limb: SIMD2<Double>]], _ delta: Double) {
        for i in leaks.indices {
            let fitting = bodies.flatMap { $0.filter { $0.key.isFoot == leaks[i].isFoot }.values }
            // Csak akkor látszik biztosan az elengedés, ha minden szóba jövő végtag megvan.
            if !bodies.isEmpty, fitting.count == bodies.count * 2 { leaks[i].seenAt = now }
            if fitting.contains(where: { length($0 - leaks[i].center) <= radius }) {
                leaks[i].seenAt = now
                leaks[i].progress += delta / Self.holdTime
            } else if leaks[i].seenAt == now || now - leaks[i].seenAt > Self.dropout {
                leaks[i].progress = max(0, leaks[i].progress - delta)
            }
        }
        for leak in leaks where leak.progress >= 1 {
            let quick = max(0, 1 - (now - leak.openedAt) / difficulty.groupTime), points = 100 + Int(50 * quick)
            seals.append(Seal(leak: leak, time: now, points: points))
            sealed += 1
            score += points
            water = max(0, water - 0.06)
        }
        leaks.removeAll { $0.progress >= 1 }
    }

    private mutating func step(_ i: Int, isPresent: Bool, _ bodies: [[Limb: SIMD2<Double>]]) {
        if let openedAt = players[i].openedAt {
            players[i].frames += 1
            if isPresent { players[i].present += 1 }
            let left = leaks.count { $0.player == i }
            guard left == 0 || now - openedAt >= difficulty.groupTime else { return }
            // Aki közben nem volt a képen, annak nem számít.
            if players[i].present * 2 >= players[i].frames { missed += left }
            leaks.removeAll { $0.player == i }
            players[i].openedAt = nil
            players[i].nextAt = now + Self.pause
        } else if isPresent, players[i].groups < Self.groupsPerWave, now >= players[i].nextAt, remaining > 1.5 {
            open(i, bodies.flatMap { $0 })
        }
    }

    private mutating func open(_ i: Int, _ limbs: [(key: Limb, value: SIMD2<Double>)]) {
        let player = players[i], home = map.homes[i], radius = radius, open = leaks
        let feetAllowed = player.hasLegs && player.footGroups < difficulty.footGroups
        var pool = LeakPose.waves[wave].filter { feetAllowed || !$0.hasFeet }
        // Láb nélkül a későbbi hullámokban kevés a póz: az első hullám kezes pózai pótolják.
        if pool.count < Self.groupsPerWave + 4 { pool += LeakPose.waves[0].filter { !pool.contains($0) } }
        pool.removeAll { player.used.contains($0) }

        func center(_ spot: LeakPose.Spot) -> SIMD2<Double> { [home + spot.x, spot.y] }
        let isFresh = { (pose: LeakPose) in pose.family != player.used.last?.family }
        let isFree = { (pose: LeakPose) in
            pose.spots.allSatisfy { spot in
                !limbs.contains { $0.key.isFoot == spot.isFoot && length($0.value - center(spot)) < radius }
            }
        }
        let isApart = { (pose: LeakPose) in
            pose.spots.allSatisfy { spot in open.allSatisfy { length($0.center - center(spot)) > radius * 2 + 0.05 } }
        }
        // A legfontosabb feltétel marad meg legtovább.
        let choices = [
            pool.filter { isFresh($0) && isFree($0) && isApart($0) }, pool.filter { isFree($0) && isApart($0) },
            pool.filter(isApart), pool,
        ]
        guard let pose = choices.first(where: { !$0.isEmpty })?.randomElement(using: &random) else { return }
        let count = leaks.count + pose.spots.count > Self.mostLeaks ? 2 : pose.spots.count
        for spot in pose.spots.prefix(count) {
            leaks.append(Leak(id: nextID, group: nextID - nextID % 10, player: i, center: center(spot), isFoot: spot.isFoot,
                              openedAt: now, seenAt: now))
            nextID += 1
        }
        nextID += 10 - nextID % 10
        players[i].openedAt = now
        players[i].frames = 0
        players[i].present = 0
        players[i].groups += 1
        if pose.hasFeet { players[i].footGroups += 1 }
        players[i].used.append(pose)
    }
}
