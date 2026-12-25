import BeatCore

extension Fruit {
    /// Eddig számít a találat: a lefelé eső kaktusz már nem büntet.
    var hittableUntil: Double { start + (kind == .cactus ? 0.75 : 1) * flight }

    /// Milyen közel jár egymáshoz a kettő, amíg mindkettő eltalálható; `.infinity`, ha sosem egyszerre.
    func closest(to other: Fruit) -> Double {
        let from = max(hittableFrom, other.hittableFrom), to = min(hittableUntil, other.hittableUntil)
        guard from <= to else { return .infinity }
        func apart(_ time: Double) -> SIMD2<Double> { position(at: time) - other.position(at: time) }
        var result = Double.infinity, last = apart(from)
        // Két minta között a köztük lévő elmozdulás egyenesnek vehető.
        for time in Array(stride(from: from + 0.1, to: to, by: 0.1)) + [to] {
            let now = apart(time)
            result = min(result, distance(from: .zero, toSegment: last, now))
            last = now
        }
        return result
    }
}

/// A feladatkiosztás: melyik játékos mit kap, és hová.
struct FruitDealer: Sendable {
    /// Ennyi a lábas feladat esélye.
    private static let kickChance = 0.4
    /// Kaktusz ennyiedik kezes feladatonként, és ennél közelebb nem lehet más gyümölcs céljához.
    private static let cactusEvery = 6, cactusGap = 0.5
    /// A mintavételek közti görbülés ráhagyása, és ennyivel kerüli a kaktusz az óriás szélét.
    private static let slack = 0.01, giantGap = 0.3
    /// A saját oldali, az átnyúló és a lábas cél távolsága a játékos helyétől.
    private static let ownOffset = 0.55, crossOffset = 0.30, footOffset = 0.50
    /// Két játékosnál ennél messzebb nem megy a cél a játékos helyétől.
    private static let pairLimit = 0.55
    private static let heightJitter = 0.08

    private struct Player: Sendable {
        var picker: TaskPicker
        var handTasks = 0, cactusDue = false
    }

    private let stage: StageMap, difficulty: FruitDifficulty, adapts: Bool
    private var players: [Player]
    private var random: SplitMix64

    init(stage: StageMap, difficulty: FruitDifficulty, players: Int, adapts: Bool, seed: UInt64) {
        self.stage = stage
        self.difficulty = difficulty
        self.adapts = adapts
        self.players = Array(repeating: Player(picker: TaskPicker(adapts: adapts)), count: players)
        random = SplitMix64(seed: seed)
    }

    mutating func deal(id: Int, player: Int, wave: Int, time: Double, profile: PlayerProfile,
                       flying: [Fruit], canKick: Bool = true, giant: Fruit) -> Fruit {
        // Akinek nem látszik a lába, az csak kezes feladatot kap; a sorsolás ilyenkor is ugyanúgy halad.
        let isKick = Double.random(in: 0..<1, using: &random) < Self.kickChance && canKick
        let jitter = Double.random(in: -Self.heightJitter...Self.heightJitter, using: &random)
        let flight = difficulty.flight + (adapts ? profile.extraTime : 0)

        func fruit(_ kind: FruitKind, _ move: MoveKind?, at target: SIMD2<Double>) -> Fruit {
            let out = target.x < stage.homes[player] ? -1.0 : 1
            // A rúgnivaló a kép széléről gurul be, a szelnivaló a cél mellől repül fel.
            let enterX = kind.isKick ? out * (players.count > 1 ? 3.25 : 2.4) : target.x + out * 0.25
            return Fruit(id: id, kind: kind, player: player, move: move, start: time, flight: flight,
                         radius: difficulty.radius, target: target, enterX: enterX)
        }
        func target(_ move: MoveKind) -> SIMD2<Double> {
            self.target(move, player: player, profile: profile) + [0, jitter]
        }
        /// A két cél és a két pálya legkisebb távolsága; a lábas gyümölcsnél csak a céloké.
        func room(_ a: Fruit, _ b: Fruit) -> Double {
            let targets = length(a.target - b.target)
            return a.kind.isKick || b.kind.isKick ? targets : min(targets, a.closest(to: b))
        }
        let others = flying.filter { $0.kind != .giant }

        if !isKick {
            players[player].handTasks += 1
            if wave > 0, players[player].handTasks % Self.cactusEvery == 0 { players[player].cactusDue = true }
            if players[player].cactusDue {
                let spots = MoveKind.all.filter { !$0.limb.isFoot }.shuffled(using: &random).map(target)
                // Ha most nincs hely, a következő kezes feladat lesz a kaktusz.
                for spot in spots {
                    let cactus = fruit(.cactus, nil, at: spot)
                    // Az óriás a hullám vége felé jön: a kaktusz előre kikerüli.
                    if cactus.closest(to: giant) >= giant.radius + Self.giantGap + Self.slack,
                       others.allSatisfy({ room(cactus, $0) >= Self.cactusGap + Self.slack }) {
                        players[player].cactusDue = false
                        return cactus
                    }
                }
            }
        }

        var moves = MoveKind.all.filter { $0.limb.isFoot == isKick }
        if isKick, players.count > 1 {
            // Ketten a láb célja mindig a külső oldalon van, hogy ne rúgják meg egymást.
            let outer = stage.homes[player] < 0 ? -1.0 : 1
            moves = moves.filter { side($0) == outer }
        }
        let cacti = flying.filter { $0.kind == .cactus }
        func clearance(_ move: MoveKind) -> Double {
            let candidate = fruit(isKick ? .melon : .apple, move, at: target(move))
            return cacti.map { room(candidate, $0) }.min() ?? .infinity
        }
        var free = moves.filter { clearance($0) >= Self.cactusGap + Self.slack }
        // Ha egyik sem szabad, a kaktusztól legtávolabbi jön.
        if free.isEmpty { free = [moves.max { clearance($0) < clearance($1) }!] }
        let move = players[player].picker.pick(from: free, profile: profile, using: &random)
        let kinds: [FruitKind] = isKick ? [.melon, .coconut] : [.apple, .orange, .mango, .pineapple, .kiwi]
        return fruit(kinds.randomElement(using: &random)!, move, at: target(move))
    }

    /// Melyik oldalra esik a cél: a bal végtag saját oldala a színpadon is bal (−1).
    private func side(_ move: MoveKind) -> Double {
        let own = move.limb == .leftHand || move.limb == .leftFoot ? -1.0 : 1
        return move.side == .own ? own : -own
    }

    private func target(_ move: MoveKind, player: Int, profile: PlayerProfile) -> SIMD2<Double> {
        let base = move.limb.isFoot ? Self.footOffset : move.side == .own ? Self.ownOffset : Self.crossOffset
        var offset = base * (adapts ? profile.reachScale : 1)
        if players.count > 1 { offset = min(offset, Self.pairLimit) }
        let height = switch move.zone {
        case .low: move.limb.isFoot ? 0.20 : 0.95
        case .mid: move.limb.isFoot ? 0.50 : 1.40
        case .high: 1.95
        }
        return [stage.homes[player] + side(move) * offset, height]
    }
}
