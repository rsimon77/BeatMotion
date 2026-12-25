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

    /// Egy kimaradt léken ennyi víz zúdul be; 1 a tele kupola.
    var missedWater: Double {
        switch self {
        case .easy: 0.08
        case .normal: 0.11
        case .hard: 0.14
        }
    }

    /// Hullámonként legfeljebb ennyi lábas csoport.
    var footGroups: Int { self == .easy ? 3 : Dive.groupsPerWave }
}

/// Egy merülés: három hullám, amelyben a lékekre rá kell tartani a kezet vagy a lábat.
/// Az idő a kamera képeinek ideje, a helyek a közös színpad méterei.
public struct Dive: Sendable {
    /// Vicces lény, amely a lékből kukucskál ki.
    public enum Creature: CaseIterable, Sendable { case fish, octopus, duck }
    /// Nagy állat, amely nekiúszik a kupolának.
    public enum Animal: CaseIterable, Sendable { case whale, fish, turtle, manta }

    public enum Kind: Equatable, Sendable {
        case crack
        /// Nagy állat ütötte repedés: közös feladat, tovább kell tartani.
        case impact
        /// Megérinteni plusz pont, kihagyni nem hiba.
        case surprise(Creature)
    }

    public struct Leak: Identifiable, Sendable {
        public let id: Int
        /// Az egy pózhoz tartozó lékek közös száma.
        public let group: Int
        /// Akinek szól; betömni bárki betömheti.
        public let player: Int
        public let center: SIMD2<Double>
        public let isFoot: Bool
        public let openedAt: Double
        public let kind: Kind
        public let radius: Double
        /// Ennyi ideig marad nyitva.
        public let limit: Double
        /// Ennyi ideig kell rajta tartani a kezet vagy a lábat.
        let holdTime: Double
        /// 0…1, mennyire forrt már be.
        public internal(set) var progress = 0.0
        /// Mikor látszott utoljára olyan végtag, amelyik betömheti.
        var seenAt: Double
        public var isSurprise: Bool { if case .surprise = kind { true } else { false } }
        /// Hány képen volt nyitva, és ebből hányon látszott játékos; csak az ütésnyomnál számoljuk.
        var frames = 0, present = 0
    }

    /// Egy kimaradt lék, amelyen bezúdul a víz.
    public struct Flood: Sendable {
        public var leak: Leak
        public var time: Double
    }

    /// Egy nagy állat útja: közeledik, `hitsAt`-kor nekiütközik az üvegnek, aztán elúszik.
    public struct Attack: Identifiable, Equatable, Sendable {
        public let id: Int
        public let animal: Animal
        /// Itt éri az üveget, a színpad méterében.
        public let spot: SIMD2<Double>
        /// Melyik oldalról jön: −1 vagy 1.
        public let side: Double
        public let startedAt: Double
        public var hitsAt: Double { startedAt + Dive.approach }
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
    /// Ennyi ideig közeledik egy nagy állat, és ennyi idő alatt tűnik el az ütközés után.
    public static let approach = 4.0, retreat = 4.0
    public static let floodTime = 2.2
    /// Vereségnél ennyi ideig látszik még az elöntött kupola.
    private static let sinking = 2.5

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
    public private(set) var floods: [Flood] = []
    public private(set) var attack: Attack?
    public private(set) var sealed = 0, missed = 0, score = 0
    /// Ennyi meglepetést értek el.
    public private(set) var surprises = 0
    /// 0…1; ha megtelik a kupola, mindenki veszít.
    public private(set) var water = 0.0
    /// Tele a kupola. A merülés ezután még pár másodpercig látszik.
    public private(set) var isLost = false
    /// Ennyi víz ömlik még be a kimaradt lékeken.
    private var pouring = 0.0
    private var hasHit = false
    private var attackAt: Double?, surpriseAt: Double?
    private var animals: [Animal] = [], creatures: [Creature] = []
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
        animals = Animal.allCases.shuffled(using: &random)
        creatures = Creature.allCases.shuffled(using: &random)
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

    /// Ketten kétszer annyi lékkel küzdenek, ezért egy lékre kevesebb víz jut.
    private var share: Double { players.count > 1 ? 0.6 : 1 }

    /// 1–3, vereségnél 0. Bronz minden végigjátszott merülésért jár; csak a lezárult lékek számítanak.
    public var stars: Int {
        if isLost { return 0 }
        let share = Double(sealed) / Double(max(1, sealed + missed))
        return sealed == 0 || share < 0.65 ? 1 : share < 0.85 ? 2 : 3
    }

    public mutating func add(_ poses: [BodyPose?], time: Double) {
        guard !isFinished, time > now else { return }
        // Akadozó kameránál se ugorjon nagyot a haladás.
        let delta = min(time - now, 0.1)
        now = time
        seals.removeAll { time - $0.time > 1.5 }
        floods.removeAll { time - $0.time > Self.floodTime }
        if let attack, time > attack.hitsAt + Self.retreat { self.attack = nil }
        guard !isLost else {
            if time >= until { isFinished = true }
            return
        }
        let poured = pouring * min(1, delta * 2.5)
        pouring -= poured
        water = min(1, water + poured)
        if water > 0.999 { return lose() }

        guard isWaveRunning else {
            water = max(0, water - delta * 0.06)
            if time >= until { startWave() }
            return
        }
        let limbs = players.indices.map { i in
            poses.indices.contains(i) ? poses[i].map { map.limbs(of: $0, player: i) } : nil
        }
        hold(limbs.compactMap { $0 }, delta)
        // Aki nem látszik, annak a lékei nem emelik a vizet.
        let open = leaks.count { limbs[$0.player] != nil && !$0.isSurprise }
        water = min(1, max(0, water + delta * (open == 0 ? -0.02 : 0.01 * Double(open) * share)))
        ram(limbs.compactMap { $0 })
        surprise(limbs.compactMap { $0 })
        for i in players.indices { step(i, isPresent: limbs[i] != nil, limbs.compactMap { $0 }) }

        let isDone = leaks.isEmpty && players.allSatisfy { $0.groups >= Self.groupsPerWave && $0.openedAt == nil }
            && attackAt == nil && (attack == nil || hasHit)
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
        // Az első hullám még az ismerkedésé, a többiben jön egy-egy nagy állat.
        attackAt = wave > 0 ? now + 2 + 1.5 * chance() : nil
        surpriseAt = wave == 0 ? now + 3 + 2 * chance() : wave == 2 ? now + 0.5 + chance() : nil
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

    private mutating func lose() {
        water = 1
        isLost = true
        leaks = []
        isWaveRunning = false
        until = now + Self.sinking
    }

    private mutating func chance() -> Double { Double(random.next() >> 11) * 0x1p-53 }

    // MARK: Állatok és meglepetések

    private mutating func ram(_ bodies: [[Limb: SIMD2<Double>]]) {
        if let at = attackAt, now >= at, !bodies.isEmpty {
            attackAt = nil
            // Túl kevés idő maradt: ebben a hullámban nem jön.
            guard remaining > Self.approach + 5 else { return }
            let side = chance() < 0.5 ? -1.0 : 1
            // Ketten középen, egyformán messze; egyedül kinyújtott kézzel oldalt.
            let spot = players.count > 1 ? SIMD2(0, 1.45) : SIMD2(map.homes[0] + side * 0.75, 1.65)
            attack = Attack(id: nextID, animal: animals[wave % animals.count], spot: spot, side: side, startedAt: now)
            nextID += 10
            hasHit = false
        }
        if let attack, !hasHit, now >= attack.hitsAt {
            hasHit = true
            let player = map.homes.indices.min { abs(map.homes[$0] - attack.spot.x) < abs(map.homes[$1] - attack.spot.x) } ?? 0
            leaks.append(Leak(id: attack.id, group: attack.id, player: player, center: attack.spot, isFoot: false, openedAt: now, kind: .impact,
                              radius: radius * 1.5, limit: difficulty.groupTime * 1.5, holdTime: 1.2, seenAt: now))
        }
        for i in leaks.indices where leaks[i].kind == .impact {
            leaks[i].frames += 1
            if !bodies.isEmpty { leaks[i].present += 1 }
        }
        for leak in leaks where leak.kind == .impact && now - leak.openedAt >= leak.limit {
            if leak.present * 2 >= leak.frames { miss(leak) }
            leaks.removeAll { $0.id == leak.id }
        }
    }

    private mutating func surprise(_ bodies: [[Limb: SIMD2<Double>]]) {
        leaks.removeAll { $0.isSurprise && now - $0.openedAt >= $0.limit }
        guard let at = surpriseAt, now >= at, !bodies.isEmpty else { return }
        guard remaining > 5 else { return surpriseAt = nil }
        let spots: [SIMD2<Double>] = [[0.45, 2.1], [0.8, 1.9], [1.0, 1.5], [1.0, 1.15]]
        var places: [(player: Int, spot: SIMD2<Double>)] = []
        for (i, home) in map.homes.enumerated() {
            for spot in spots {
                for side in [-1.0, 1] { places.append((player: i, spot: SIMD2(home + side * spot.x, spot.y))) }
            }
        }
        let free = places.filter { place in
            leaks.allSatisfy { length($0.center - place.spot) > $0.radius + 0.3 + 0.05 }
                && !bodies.contains { $0.contains { length($0.value - place.spot) < 0.45 } }
        }
        // Ha most nincs hely, a következő képnél újra próbáljuk.
        guard let (player, spot) = free.randomElement(using: &random) else { return }
        surpriseAt = nil
        leaks.append(Leak(id: nextID, group: nextID, player: player, center: spot, isFoot: false, openedAt: now,
                          kind: .surprise(creatures[wave % creatures.count]), radius: 0.3, limit: 5, holdTime: 0.12, seenAt: now))
        nextID += 10
    }

    /// Kimaradt lék: bezúdul rajta a víz.
    private mutating func miss(_ leak: Leak) {
        missed += 1
        floods.append(Flood(leak: leak, time: now))
        pouring += difficulty.missedWater * share * (leak.kind == .impact ? 2 : 1)
    }

    // MARK: Lékek

    private mutating func hold(_ bodies: [[Limb: SIMD2<Double>]], _ delta: Double) {
        for i in leaks.indices {
            let fitting = bodies.flatMap { $0.filter { $0.key.isFoot == leaks[i].isFoot }.values }
            // Csak akkor látszik biztosan az elengedés, ha minden szóba jövő végtag megvan.
            if !bodies.isEmpty, fitting.count == bodies.count * 2 { leaks[i].seenAt = now }
            if fitting.contains(where: { length($0 - leaks[i].center) <= leaks[i].radius }) {
                leaks[i].seenAt = now
                leaks[i].progress += delta / leaks[i].holdTime
            } else if leaks[i].seenAt == now || now - leaks[i].seenAt > Self.dropout {
                leaks[i].progress = max(0, leaks[i].progress - delta)
            }
        }
        for leak in leaks where leak.progress >= 1 {
            let quick = max(0, 1 - (now - leak.openedAt) / leak.limit)
            let points = leak.isSurprise ? 200 : (leak.kind == .impact ? 200 : 100) + Int(50 * quick)
            seals.append(Seal(leak: leak, time: now, points: points))
            score += points
            if leak.isSurprise {
                surprises += 1
            } else {
                sealed += 1
                water = max(0, water - 0.06 * share)
            }
        }
        leaks.removeAll { $0.progress >= 1 }
    }

    private mutating func step(_ i: Int, isPresent: Bool, _ bodies: [[Limb: SIMD2<Double>]]) {
        if let openedAt = players[i].openedAt {
            players[i].frames += 1
            if isPresent { players[i].present += 1 }
            let left = leaks.filter { $0.player == i && $0.kind == .crack }
            guard left.isEmpty || now - openedAt >= difficulty.groupTime else { return }
            // Aki közben nem volt a képen, annak nem számít.
            if players[i].present * 2 >= players[i].frames { left.forEach { miss($0) } }
            leaks.removeAll { $0.player == i && $0.kind == .crack }
            players[i].openedAt = nil
            players[i].nextAt = now + Self.pause
        } else if isPresent, players[i].groups < Self.groupsPerWave, now >= players[i].nextAt, remaining > 1.5,
                  !leaks.contains(where: { $0.kind == .impact }) {
            // Az ütésnyom alatt nem nyílik új lék: az a közös feladat.
            open(i, bodies.flatMap { $0 })
        }
    }

    private mutating func open(_ i: Int, _ limbs: [(key: Limb, value: SIMD2<Double>)]) {
        let player = players[i], home = map.homes[i], radius = radius
        var open = leaks.map { (center: $0.center, radius: $0.radius) }
        // Ahová éppen egy állat tart, oda ne nyíljon lék.
        if let attack, !hasHit { open.append((attack.spot, radius * 1.5)) }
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
            pose.spots.allSatisfy { spot in open.allSatisfy { length($0.center - center(spot)) > radius + $0.radius + 0.05 } }
        }
        // A legfontosabb feltétel marad meg legtovább.
        let choices = [
            pool.filter { isFresh($0) && isFree($0) && isApart($0) }, pool.filter { isFree($0) && isApart($0) },
            pool.filter(isApart), pool,
        ]
        guard let pose = choices.first(where: { !$0.isEmpty })?.randomElement(using: &random) else { return }
        let count = leaks.count { $0.kind == .crack } + pose.spots.count > Self.mostLeaks ? 2 : pose.spots.count
        for spot in pose.spots.prefix(count) {
            leaks.append(Leak(id: nextID, group: nextID - nextID % 10, player: i, center: center(spot), isFoot: spot.isFoot,
                              openedAt: now, kind: .crack, radius: radius, limit: difficulty.groupTime, holdTime: Self.holdTime, seenAt: now))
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
