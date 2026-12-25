import BeatCore

public enum FruitDifficulty: String, CaseIterable, Sendable {
    case easy, normal, hard

    /// Játékosonként ennyi időnként jön új feladat.
    public var interval: Double {
        switch self {
        case .easy: 1.6
        case .normal: 1.2
        case .hard: 0.9
        }
    }

    /// Egy gyümölcs ennyi ideig van úton.
    public var flight: Double {
        switch self {
        case .easy: 3.0
        case .normal: 2.6
        case .hard: 2.2
        }
    }

    /// Gyümölcs sugara méterben.
    public var radius: Double {
        switch self {
        case .easy: 0.22
        case .normal: 0.19
        case .hard: 0.16
        }
    }
}

public enum FruitEvent: Equatable, Sendable {
    case launched(Int), sliced(Int, player: Int), kicked(Int, player: Int), missed(Int)
    case cactus(player: Int), combo(Int), giantHit(player: Int), giantBurst, waveEnd(Int), finished
}

/// Egy játék: három hullám, amelyben a gyümölcsöket kézzel kell átszelni, illetve lábbal elrúgni.
/// Ketten együtt játszanak, a pont közös.
public struct FruitGame {
    public static let waveCount = 3
    private static let waveTime = 25.0, breakTime = 3.0
    /// Egy képkocka legfeljebb ennyit léptet, hogy akadozó kameránál se ugorjon a játék.
    private static let maxStep = 0.1
    /// Ennyi láthatatlanság után a játékos nem kap feladatot, és a gyümölcsei eltűnnek.
    private static let lostAfter = 0.5
    /// Ennyi ideig marad a listában az eltalált gyümölcs, amíg a rajz a feleit mutatja.
    private static let hitKept = 2.0
    private static let slicePoints = 10, kickPoints = 15, cactusPoints = 10, comboBonus = 5, giantPoints = 50
    /// Az óriásdinnye a hullám ennyiedik másodpercében jön.
    private static let giantAt = 17.0, giantRadius = 0.7
    private static let giantSpot: SIMD2<Double> = [0, 1.7]
    /// A dinnyén lévő végtag csak ezen a ráhagyáson kívül hagyta el.
    private static let giantLeft = 0.08
    /// Ennyire kell eltávolodni az előző ütés helyétől, hogy ugyanaz a kéz újra üthessen.
    private static let rearm = 0.35
    /// Ennél kisebb visszafelé mozgás még nem irányváltás, csak remegés.
    private static let jitter = 0.05
    /// Ennél rövidebb lassulás (akadó kamera, remegő kulcspont) nem szakítja meg az ütő mozdulatot.
    private static let pause = 0.1
    /// Ketten ennyi időn belül kell megütni, egyedül ennyi időn belül háromszor, legalább ilyen közökkel.
    private static let pairWindow = 1.5, soloWindow = 4.0, soloHits = 3, soloGap = 0.25

    private struct Contact: Hashable, Sendable {
        let player: Int, limb: Limb
    }

    /// A dinnyét megütött kéz: hol ütött, hol látszott utoljára, és tart-e még az ütő mozdulat.
    private struct Grip: Sendable {
        let spot: SIMD2<Double>
        var last: SIMD2<Double>, direction: SIMD2<Double>
        var swinging = true
        /// Az utolsó gyors képkocka ideje.
        var fastAt: Double
    }

    public let stage: StageMap
    public let difficulty: FruitDifficulty
    private let adapts: Bool
    /// A játék saját órája; a gyümölcsök `start` ideje is ebben van.
    public private(set) var time = 0.0
    public private(set) var fruits: [Fruit] = []
    public private(set) var score = 0, combo = 0
    public private(set) var slices: [Int], kicks: [Int]
    /// 0-tól; szünetben már a következő hullám száma.
    public private(set) var wave = 0
    public private(set) var isWaveRunning = true
    /// Ennyi van hátra a hullámból, illetve szünetben a szünetből.
    public var remaining: Double { isLastWaveOver ? 0 : max(0, until - time) }
    public private(set) var isFinished = false
    /// Az utolsó képkocka eseményei.
    public private(set) var events: [FruitEvent] = []
    /// A lebegő óriásdinnyét ennyiszer ütötte meg egy-egy játékos az időablakon belül.
    public var giantHits: [Int] { giantTimes.map(\.count) }

    private var detector: StrikeDetector
    private var dealer: FruitDealer
    private let profiles: [PlayerProfile]
    /// A játék közben tanuló profilok.
    private var memory: [PlayerProfile]
    /// A kezes ütések vízszintes távolsága a csípőtől.
    private var reaches: [[Double]]
    private var unseen: [Double]
    /// Ennyi ideje nem látszik egyik csukló, illetve egyik boka sem.
    private var handsGone: [Double], feetGone: [Double]
    /// Ezekhez repülés közben nem látszott a szükséges végtag: az elszalasztásuk nem hiba.
    private var excused: Set<Int> = []
    private var nextAt: [Double]
    private var giantTimes: [[Double]]
    private var touching: [Contact: Grip] = [:]
    private var giantSent = false
    private var isLastWaveOver = false
    private var missed = 0, pricks = 0, nextID = 0
    /// Az utolsó képkocka valódi ideje.
    private var clock: Double?
    /// A hullám vagy a szünet vége.
    private var until = Self.waveTime

    /// A `profiles` a játékosok sorrendjében, annyi, ahány hely van a színpadon.
    public init(stage: StageMap, difficulty: FruitDifficulty, profiles: [PlayerProfile], adapts: Bool, seed: UInt64) {
        precondition(profiles.count == stage.homes.count, "FruitGame: minden játékoshoz egy profil kell")
        self.stage = stage
        self.difficulty = difficulty
        self.adapts = adapts
        self.profiles = profiles
        memory = profiles
        let count = profiles.count
        detector = StrikeDetector(stage: stage)
        dealer = FruitDealer(stage: stage, difficulty: difficulty, players: count, adapts: adapts, seed: seed)
        slices = Array(repeating: 0, count: count)
        kicks = slices
        reaches = Array(repeating: [], count: count)
        giantTimes = reaches
        // Akit még nem látott a kamera, az nem kap feladatot.
        unseen = Array(repeating: Self.lostAfter, count: count)
        handsGone = Array(repeating: 0, count: count)
        feetGone = handsGone
        // A második játékos fél ütemmel később kezd, így folyamatosan történik valami.
        nextAt = (0..<count).map { Double($0) * difficulty.interval / 2 }
    }

    /// Nem maradt el gyümölcs, és kaktuszt sem érintettek meg.
    public var isFlawless: Bool { missed == 0 && pricks == 0 }

    /// 1–3: a lezárult gyümölcsökből mennyit találtak el. A kaktusz és az óriás nem számít.
    public var stars: Int {
        let hits = slices.reduce(0, +) + kicks.reduce(0, +)
        let share = Double(hits) / Double(max(1, hits + missed))
        return share >= 0.8 ? 3 : share >= 0.55 ? 2 : 1
    }

    /// A játék végén menthető profilok; kikapcsolt igazításnál a kapottak.
    public var learned: [PlayerProfile] {
        guard adapts else { return profiles }
        var result = memory
        for (player, values) in reaches.enumerated() where !values.isEmpty {
            result[player].blend(reach: values.sorted()[Int((Double(values.count - 1) * 0.95).rounded())])
        }
        return result
    }

    /// A `poses` indexe a játékos, `nil`, ha a kamera nem látja; `time` a kamera ideje.
    public mutating func add(_ poses: [BodyPose?], time now: Double) {
        events = []
        if let clock, now <= clock { return }
        let delta = clock.map { min(now - $0, Self.maxStep) } ?? 0
        time += delta
        clock = now
        fruits.removeAll { fruit in
            switch fruit.state {
            case .flying: false
            case let .hit(at, _, _): time - at >= Self.hitKept
            case .gone: true
            }
        }
        let visible = memory.indices.map { player in
            poses.indices.contains(player) && poses[player].flatMap { stage.root(of: $0, player: player) } != nil
        }
        for player in memory.indices {
            unseen[player] = visible[player] ? 0 : unseen[player] + delta
        }
        let limbs = memory.indices.map { player -> [Limb: SIMD2<Double>] in
            guard visible[player], let pose = poses[player] else { return [:] }
            return stage.limbs(of: pose, player: player)
        }
        for player in memory.indices {
            handsGone[player] = limbs[player].keys.contains { !$0.isFoot } ? 0 : handsGone[player] + delta
            feetGone[player] = limbs[player].keys.contains { $0.isFoot } ? 0 : feetGone[player] + delta
        }
        let strikes = detector.add(poses, time: now)
        guard !isFinished else { return }

        measure(strikes, poses)
        hitFruits(strikes)
        hitGiant(strikes, poses)
        expire(visible, limbs)
        advance()
    }

    // MARK: Ütések

    private mutating func measure(_ strikes: [Strike], _ poses: [BodyPose?]) {
        for strike in strikes where !strike.limb.isFoot {
            guard reaches.indices.contains(strike.player), let pose = poses[strike.player],
                  let root = stage.root(of: pose, player: strike.player) else { continue }
            reaches[strike.player].append(abs(strike.to.x - root.x))
        }
    }

    private mutating func hitFruits(_ strikes: [Strike]) {
        for i in fruits.indices {
            let fruit = fruits[i]
            guard fruit.state == .flying, fruit.kind != .giant, time >= fruit.hittableFrom,
                  time < fruit.hittableUntil else { continue }
            let center = fruit.position(at: time)
            let touches = strikes.filter {
                $0.limb.isFoot == fruit.kind.isKick && $0.hits(center, radius: fruit.radius)
            }
            // Ha egyszerre többen érik el, a célzott játékos célzott végtagja az első.
            guard let strike = touches.first(where: { $0.player == fruit.player && $0.limb == fruit.move?.limb })
                ?? touches.first(where: { $0.player == fruit.player }) ?? touches.first else { continue }
            fruits[i].state = .hit(time: time, direction: strike.to - strike.from, player: strike.player)
            if fruit.kind == .cactus {
                score = max(0, score - Self.cactusPoints)
                pricks += 1
                combo = 0
                events.append(.cactus(player: strike.player))
                continue
            }
            if fruit.kind.isKick {
                kicks[strike.player] += 1
                score += Self.kickPoints
                events.append(.kicked(fruit.id, player: strike.player))
            } else {
                slices[strike.player] += 1
                score += Self.slicePoints
                events.append(.sliced(fruit.id, player: strike.player))
            }
            combo += 1
            if combo >= 3 {
                score += Self.comboBonus
                events.append(.combo(combo))
            }
            if adapts, strike.player == fruit.player, let move = fruit.move, strike.limb == move.limb {
                memory[fruit.player].record(move, hit: true)
                memory[fruit.player].blend(reaction: time - fruit.hittableFrom)
            }
        }
    }

    private mutating func hitGiant(_ strikes: [Strike], _ poses: [BodyPose?]) {
        guard let i = fruits.firstIndex(where: { $0.kind == .giant && $0.state == .flying }) else {
            touching = [:]
            return
        }
        let giant = fruits[i], pair = memory.count > 1
        let window = pair ? Self.pairWindow : Self.soloWindow
        for player in giantTimes.indices { giantTimes[player].removeAll { time - $0 > window } }
        release(strikes, poses)
        for strike in strikes where !strike.limb.isFoot && strike.hits(giant.target, radius: giant.radius) {
            let player = strike.player
            if pair {
                // Mindenki a saját felét üti.
                let half = stage.homes[player] < stage.homes[1 - player] ? -1.0 : 1
                guard max(strike.from.x * half, strike.to.x * half) > 0 else { continue }
            }
            // Egy söprés, illetve a dinnyén tartott vagy rázott kéz egyetlen ütés.
            let contact = Contact(player: player, limb: strike.limb)
            guard touching[contact] == nil else { continue }
            // A túl korán jövő ütés nem használja el a kezet: a mozgása később még számíthat.
            if !pair, let last = giantTimes[player].last, time - last < Self.soloGap { continue }
            touching[contact] = Grip(spot: strike.to, last: strike.to, direction: strike.to - strike.from, fastAt: time)
            giantTimes[player] = pair ? [time] : giantTimes[player] + [time]
            events.append(.giantHit(player: player))
            let isBurst = pair ? giantTimes.allSatisfy { !$0.isEmpty } : giantTimes[player].count >= Self.soloHits
            guard isBurst else { continue }
            fruits[i].state = .hit(time: time, direction: strike.to - strike.from, player: player)
            score += Self.giantPoints
            events.append(.giantBurst)
            giantTimes = giantTimes.map { _ in [] }
            break
        }
        // Csak az hagyta el, akit a dinnyén kívül látunk: a kieső vagy lassú képkocka nem számít.
        touching = touching.filter { contact, _ in
            guard let point = point(of: contact, poses) else { return true }
            return length(point - giant.target) <= giant.radius + Self.giantLeft
        }
    }

    /// Csípő nélkül a mozdulatot sem mérjük, ezért az is kiesés.
    private func point(of contact: Contact, _ poses: [BodyPose?]) -> SIMD2<Double>? {
        guard poses.indices.contains(contact.player), let pose = poses[contact.player], pose[.root] != nil else { return nil }
        return stage.limbs(of: pose, player: contact.player)[contact.limb]
    }

    /// Újra üthet a kéz, ha az ütő mozdulat megszakadt vagy irányt váltott, és már elég messze jár az ütés helyétől.
    private mutating func release(_ strikes: [Strike], _ poses: [BodyPose?]) {
        for (contact, old) in touching {
            // A kieső képkocka nem szakítja meg a mozdulatot.
            guard let point = point(of: contact, poses) else { continue }
            var grip = old
            if grip.swinging {
                if let strike = strikes.first(where: { $0.player == contact.player && $0.limb == contact.limb }) {
                    grip.fastAt = time
                    let step = strike.to - strike.from
                    if (step * grip.direction).sum() < 0, length(point - grip.last) > Self.jitter {
                        grip.swinging = false
                    } else if length(step) > Self.jitter {
                        grip.direction = step
                    }
                } else if time - grip.fastAt > Self.pause {
                    grip.swinging = false
                }
            }
            // Irányváltáskor a mozdulat vége az előző helyen volt.
            let away = max(length(grip.last - grip.spot), length(point - grip.spot))
            grip.last = point
            touching[contact] = !grip.swinging && away >= Self.rearm ? nil : grip
        }
    }

    // MARK: Lejárat és hullámok

    private mutating func expire(_ visible: [Bool], _ limbs: [[Limb: SIMD2<Double>]]) {
        for i in fruits.indices where fruits[i].state == .flying {
            let fruit = fruits[i]
            let gone = fruit.kind.isKick ? feetGone[fruit.player] : handsGone[fruit.player]
            if fruit.kind != .giant, gone > Self.lostAfter { excused.insert(fruit.id) }
            if fruit.kind == .giant {
                if time >= fruit.start + fruit.flight { drop(i) }
            } else if unseen[fruit.player] >= Self.lostAfter {
                drop(i)
            } else if time >= fruit.start + fruit.flight {
                // Aki éppen nem látszik, az nem hibázhat; a kaktuszt pedig jó kihagyni.
                let isSeen = limbs[fruit.player].keys.contains { $0.isFoot == fruit.kind.isKick }
                if visible[fruit.player], isSeen, !excused.contains(fruit.id), fruit.kind != .cactus {
                    missed += 1
                    combo = 0
                    events.append(.missed(fruit.id))
                    if adapts, let move = fruit.move { memory[fruit.player].record(move, hit: false) }
                }
                drop(i)
            }
        }
    }

    /// Büntetés nélkül eltűnik; a következő képkockán kikerül a listából.
    private mutating func drop(_ i: Int) {
        fruits[i].state = .gone
        if fruits[i].kind == .giant { giantTimes = giantTimes.map { _ in [] } }
    }

    private mutating func advance() {
        if isWaveRunning {
            if time >= until { endWave() } else { launch() }
        } else if !isLastWaveOver, time >= until {
            // Ami a szünet végén még repül, az nem számít.
            for i in fruits.indices where fruits[i].state == .flying { drop(i) }
            let start = until
            isWaveRunning = true
            until = start + Self.waveTime
            giantSent = false
            nextAt = nextAt.indices.map { start + Double($0) * difficulty.interval / 2 }
            launch()
        }
        // Az utolsó hullám gyümölcsei még célba érhetnek.
        if isLastWaveOver, !fruits.contains(where: { $0.state == .flying }) {
            isFinished = true
            events.append(.finished)
        }
    }

    private mutating func endWave() {
        events.append(.waveEnd(wave))
        isWaveRunning = false
        // Az óriás nem lebeg át a szünetbe.
        for i in fruits.indices where fruits[i].kind == .giant && fruits[i].state == .flying { drop(i) }
        if wave + 1 < Self.waveCount {
            wave += 1
            until += Self.breakTime
        } else {
            isLastWaveOver = true
        }
    }

    /// A hullám végéig lebegő óriásdinnye.
    private func giant(id: Int, start: Double) -> Fruit {
        Fruit(id: id, kind: .giant, player: 0, move: nil, start: start, flight: until - start,
              radius: Self.giantRadius, target: Self.giantSpot, enterX: Self.giantSpot.x)
    }

    private mutating func launch() {
        if !giantSent, time >= until - Self.waveTime + Self.giantAt {
            giantSent = true
            fruits.append(giant(id: nextID, start: time))
            events.append(.launched(nextID))
            nextID += 1
        }
        for player in nextAt.indices where time >= nextAt[player] {
            // Az ütem a kiesés alatt is megy tovább, így visszatéréskor nem gyűlik össze semmi.
            nextAt[player] += difficulty.interval
            guard unseen[player] < Self.lostAfter else { continue }
            fruits.append(dealer.deal(id: nextID, player: player, wave: wave, time: time, profile: memory[player],
                                      flying: fruits.filter { $0.state == .flying }, canKick: feetGone[player] <= Self.lostAfter,
                                      giant: giant(id: -1, start: until - Self.waveTime + Self.giantAt)))
            events.append(.launched(nextID))
            nextID += 1
        }
    }
}
