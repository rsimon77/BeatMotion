import BeatCore
import Testing
@testable import FruitCore

/// Gépi játékos: valódi testhelyzeteket ad a játéknak, 30 kép/mp.
/// A kéz és a láb a test mellett nyugszik. Suhintás előtt egy kicsit eltűnik, így az odavezető út nem ütés.
private struct Bot {
    var game: FruitGame
    let stage: StageMap, players: Int
    private(set) var clock = 100.0
    /// Aki nincs benne, azt nem látja a kamera.
    var visible: Set<Int>
    /// Ezeket a végtagokat nem látja a kamera, amíg nem mozdulnak.
    var hidden: Set<Limb> = []
    /// Ilyenkor a csípő nem látszik.
    var hipless = false
    /// Mikor mozgott utoljára a végtag: utána ennyi ideig nem jelenik meg a nyugalmi helyén.
    private var used: [Int: [Limb: Double]] = [:]
    private static let settle = 0.28
    private static let rest: [Limb: SIMD2<Double>] = [.leftHand: [-0.45, 0.9], .rightHand: [0.45, 0.9],
                                                     .leftFoot: [-0.2, 0.1], .rightFoot: [0.2, 0.1]]
    private(set) var events: [FruitEvent] = []
    /// Minden valaha kiadott gyümölcs, a kiadás sorrendjében, és a hulláma.
    private(set) var launched: [(fruit: Fruit, wave: Int)] = []

    init(players: Int = 1, difficulty: FruitDifficulty = .normal, profiles: [PlayerProfile]? = nil,
         adapts: Bool = true, seed: UInt64 = 1, swapped: Bool = false) {
        // Felcserélve a 0. játékos áll a jobb oldalon.
        let homes = players == 1 ? [0.6] : swapped ? [1.0, 0.2] : [0.2, 1.0]
        stage = StageMap(spaces: homes.map { BodySpace(torso: 0.2, hipHeight: 0.4, homeX: $0) })
        self.players = players
        visible = Set(0..<players)
        game = FruitGame(stage: stage, difficulty: difficulty,
                         profiles: profiles ?? Array(repeating: PlayerProfile(), count: players), adapts: adapts, seed: seed)
    }

    /// A színpad méteréből a kamera képe; mindkét beállásnál ugyanaz a képlet.
    private func image(_ p: SIMD2<Double>) -> SIMD2<Double> { [0.6 + p.x / 3.6, 0.4 + (p.y - 1.12) / 3.6] }

    mutating func frame(_ limbs: [Int: [Limb: SIMD2<Double>]] = [:], after: Double = 1.0 / 30) {
        clock += after
        let poses: [BodyPose?] = (0..<players).map { player in
            guard visible.contains(player) else { return nil }
            let home = stage.homes[player]
            var points: [Joint: SIMD2<Double>] = [.root: image([home, 1.12]), .neck: image([home, 1.84])]
            let moving = limbs[player] ?? [:]
            for limb in moving.keys { used[player, default: [:]][limb] = clock }
            for (limb, offset) in Self.rest {
                if let p = moving[limb] {
                    points[limb.joint] = image(p)
                } else if !hidden.contains(limb), clock - (used[player]?[limb] ?? 0) > Self.settle {
                    points[limb.joint] = image([home + offset.x, offset.y])
                }
            }
            if hipless { points[.root] = nil }
            return BodyPose(time: clock, points: points)
        }
        game.add(poses, time: clock)
        events += game.events
        for case let .launched(id) in game.events {
            launched.append((game.fruits.first { $0.id == id }!, game.wave))
        }
    }

    mutating func wait(_ seconds: Double) {
        for _ in 0..<Int((seconds * 30).rounded()) { frame() }
    }

    /// A nyugvó végtag eltűnik annyi időre, hogy a következő helyén ne számítson ütésnek az odavezető út.
    mutating func lift(_ limb: Limb, player: Int = 0) {
        guard !hidden.contains(limb), clock - (used[player]?[limb] ?? 0) > Self.settle else { return }
        for _ in 0..<7 {
            used[player, default: [:]][limb] = clock + 1.0 / 30
            frame()
        }
    }

    /// Vízszintes suhintás a `point` körül, utána annyi szünet, hogy a követés újrainduljon.
    mutating func swipe(_ limb: Limb, player: Int = 0, at point: (Bot) -> SIMD2<Double>) {
        lift(limb, player: player)
        for step in 0..<4 {
            let p = point(self) + [(Double(step) - 1.5) * 0.2, 0]
            frame([player: [limb: p]])
        }
        for _ in 0..<10 { frame() }
    }

    mutating func strike(_ fruit: Fruit, player: Int? = nil, limb: Limb? = nil) {
        let limb = limb ?? fruit.move?.limb ?? (fruit.kind.isKick ? .rightFoot : .rightHand)
        swipe(limb, player: player ?? fruit.player) { fruit.position(at: $0.game.time + 1.0 / 30) }
    }

    /// A legrégebbi még repülő, már eltalálható gyümölcs.
    var ready: Fruit? {
        game.fruits.first { $0.state == .flying && $0.kind != .giant && game.time >= $0.hittableFrom }
    }

    /// Végigjátssza a játékot (vagy a `stop` feltételig); a `wanted` gyümölcsöket eltalálja.
    mutating func play(_ wanted: (Fruit) -> Bool = { _ in false }, until stop: (Bot) -> Bool = { _ in false }) {
        for _ in 0..<6000 {
            if game.isFinished || stop(self) { return }
            if let fruit = game.fruits.first(where: {
                $0.state == .flying && $0.kind != .giant && game.time >= $0.hittableFrom && wanted($0)
            }) {
                strike(fruit)
            } else {
                frame()
            }
        }
        Issue.record("a játék nem ért véget")
    }

    /// Az első eltalálható gyümölcsig vár.
    mutating func first() -> Fruit {
        play(until: { $0.ready != nil })
        return ready!
    }

    var missed: Int { events.count { if case .missed = $0 { true } else { false } } }
}

@Suite struct FruitGameTests {
    private static func isGood(_ f: Fruit) -> Bool { f.kind != .cactus }

    /// Az első mag, amelynél az első feladat a kért fajta.
    private func bot(kick: Bool) -> Bot {
        for seed in UInt64(1)...50 {
            var result = Bot(seed: seed)
            if result.first().kind.isKick == kick { return result }
        }
        fatalError("nincs ilyen mag")
    }

    @Test func szelesTizPont() {
        var bot = bot(kick: false)
        let fruit = bot.ready!
        bot.strike(fruit)
        #expect(bot.game.score == 10)
        #expect(bot.game.slices == [1] && bot.game.kicks == [0] && bot.game.combo == 1)
        #expect(bot.events.contains(.sliced(fruit.id, player: 0)))
    }

    @Test func rugasTizenotPont() {
        var bot = bot(kick: true)
        let fruit = bot.ready!
        bot.strike(fruit, limb: .rightHand)
        #expect(bot.game.score == 0)
        bot.strike(fruit)
        #expect(bot.game.score == 15)
        #expect(bot.game.kicks == [1] && bot.game.slices == [0])
        #expect(bot.events.contains(.kicked(fruit.id, player: 0)))
    }

    @Test func aHarmadiktolJarARaadas() {
        var bot = Bot()
        bot.play(Self.isGood, until: { $0.game.combo >= 4 })
        let hits = bot.game.slices[0] + bot.game.kicks[0]
        #expect(hits == bot.game.combo && bot.missed == 0)
        #expect(bot.game.score == bot.game.slices[0] * 10 + bot.game.kicks[0] * 15 + (hits - 2) * 5)
        #expect(bot.events.filter { if case .combo = $0 { true } else { false } } == (3...hits).map { .combo($0) })
    }

    @Test func aKaktuszMegszakitjaASorozatot() {
        var bot = Bot()
        bot.play(Self.isGood, until: { $0.ready?.kind == .cactus && $0.game.combo > 0 })
        let cactus = bot.ready!, score = bot.game.score, seen = bot.events.count
        bot.strike(cactus)
        #expect(bot.events.dropFirst(seen).contains(.cactus(player: 0)))
        #expect(bot.events.dropFirst(seen).count { if case .cactus = $0 { true } else { false } } == 1)
        #expect(bot.game.combo == 0)
        #expect(bot.game.score == score - 10)
    }

    @Test func aKaktuszEsAzElszalasztottGyumolcsUtanNemHibatlan() {
        var clean = bot(kick: false)
        clean.play(Self.isGood, until: { $0.game.score > 0 })
        #expect(clean.game.isFlawless)

        var pricked = bot(kick: false)
        pricked.play({ $0.kind == .cactus }, until: { $0.events.contains(.cactus(player: 0)) })
        #expect(!pricked.game.isFlawless)

        var idle = bot(kick: false)
        idle.play(until: { $0.events.contains { if case .missed = $0 { true } else { false } } })
        #expect(!idle.game.isFlawless)
    }

    @Test func aPontNemMegyNullaAla() {
        var bot = Bot()
        bot.play({ $0.kind == .cactus })
        #expect(bot.events.contains(.cactus(player: 0)))
        #expect(bot.game.score == 0)
    }

    @Test func azElsoHullambanNincsKaktusz() {
        var bot = Bot(players: 2)
        bot.play()
        #expect(!bot.launched.contains { $0.wave == 0 && $0.fruit.kind == .cactus })
        for wave in 1...2 { #expect(bot.launched.contains { $0.wave == wave && $0.fruit.kind == .cactus }) }
        #expect(bot.events.filter { if case .waveEnd = $0 { true } else { false } } == [.waveEnd(0), .waveEnd(1), .waveEnd(2)])
        #expect(bot.events.count { $0 == .finished } == 1 && bot.events.count { $0 == .giantBurst } == 0)
    }

    private static func hasGiant(_ bot: Bot) -> Bool { bot.game.fruits.contains { $0.kind == .giant && $0.state == .flying } }

    /// Suhintás az óriásdinnye bal vagy jobb felén.
    private func hitGiant(_ bot: inout Bot, player: Int, side: Double = 0) {
        let limb: Limb = side > 0 ? .leftHand : .rightHand
        bot.swipe(limb, player: player) { _ in [side * 0.4, 1.7] }
        // Utána a kéz láthatóan elhagyja a dinnyét.
        bot.frame([player: [limb: [side * 0.4, 0.3]]])
        for _ in 0..<10 { bot.frame() }
    }

    @Test func azOriasKetJatekostKer() throws {
        var bot = Bot(players: 2)
        bot.play(until: Self.hasGiant)
        let giant = try #require(bot.game.fruits.first { $0.kind == .giant })
        #expect(giant.radius == 0.7 && giant.target == [0, 1.7])
        #expect(abs(bot.game.time - 17) < 0.1)
        #expect(bot.game.giantHits == [0, 0])

        hitGiant(&bot, player: 0, side: -1)
        hitGiant(&bot, player: 0, side: -1)
        #expect(bot.game.giantHits == [1, 0] && !bot.events.contains(.giantBurst))
        bot.wait(1.6)
        #expect(bot.game.giantHits == [0, 0])
        // A másik felére nyúlás nem számít.
        hitGiant(&bot, player: 1, side: -1)
        #expect(bot.game.giantHits == [0, 0])

        hitGiant(&bot, player: 0, side: -1)
        let score = bot.game.score
        hitGiant(&bot, player: 1, side: 1)
        #expect(bot.events.count { $0 == .giantBurst } == 1)
        #expect(bot.events.contains(.giantHit(player: 1)))
        #expect(bot.game.score == score + 50 && bot.game.giantHits == [0, 0])
    }

    @Test func egyedulHaromUtesKell() {
        var bot = Bot()
        // A dinnye csak a hullám végéig lebeg: a kezek ne nyugodjanak a test mellett, hogy a suhintások ne várjanak.
        bot.hidden = [.leftHand, .rightHand]
        bot.play(until: Self.hasGiant)
        hitGiant(&bot, player: 0)
        hitGiant(&bot, player: 0)
        #expect(bot.game.giantHits == [2] && !bot.events.contains(.giantBurst))
        // Négy másodperc után elévülnek.
        bot.wait(4)
        #expect(bot.game.giantHits == [0])
        // Az odatartott, végig gyorsan mozgó kéz egyetlen ütés.
        for step in 0..<30 { bot.frame([0: [.rightHand: [step % 2 == 0 ? -0.15 : 0.15, 1.7]]]) }
        #expect(bot.game.giantHits == [1])
        bot.frame([0: [.rightHand: [0, 0.3]]])
        bot.wait(0.4)
        hitGiant(&bot, player: 0)
        hitGiant(&bot, player: 0)
        #expect(bot.events.count { $0 == .giantBurst } == 1)
        #expect(bot.events.count { $0 == .giantHit(player: 0) } == 5)
    }

    @Test func azEltalaltKetMasodpercigMarad() {
        var bot = bot(kick: false)
        let fruit = bot.ready!
        bot.strike(fruit)
        guard case let .hit(time, direction, player) = bot.game.fruits.first(where: { $0.id == fruit.id })?.state else {
            Issue.record("nincs eltalálva")
            return
        }
        #expect(player == 0 && direction.x > 0)
        bot.play(until: { $0.game.time >= time + 1.9 })
        #expect(bot.game.fruits.contains { $0.id == fruit.id })
        bot.play(until: { $0.game.time >= time + 2.1 })
        #expect(!bot.game.fruits.contains { $0.id == fruit.id })
    }

    @Test func ketJatekosnalKivulJonARugnivalo() {
        var kicks = 0, limbs: Set<Limb> = []
        for seed in UInt64(1)...5 {
            var bot = Bot(players: 2, seed: seed)
            bot.play()
            for (fruit, _) in bot.launched where fruit.kind.isKick {
                let home = bot.stage.homes[fruit.player]
                #expect((fruit.target.x - home) * home > 0)
                #expect((fruit.enterX - fruit.target.x) * home > 0)
                limbs.insert(fruit.move!.limb)
                kicks += 1
            }
        }
        #expect(kicks > 50 && limbs == [.leftFoot, .rightFoot])
    }

    @Test func aCelNemVisziOssezOket() {
        var far = PlayerProfile()
        far.reach = 2
        var count = 0
        for seed in UInt64(1)...12 {
            var bot = Bot(players: 2, profiles: [far, far], seed: seed)
            bot.play()
            for (fruit, _) in bot.launched where fruit.kind != .giant {
                let home = bot.stage.homes[fruit.player], offset = fruit.target.x - home
                #expect(abs(offset) <= 0.55 + 1e-9)
                if let move = fruit.move {
                    // A kéz saját oldala az, amelyiken a színpadon látszik.
                    let own = move.limb == .leftHand || move.limb == .leftFoot ? -1.0 : 1
                    #expect(offset * own * (move.side == .own ? 1 : -1) > 0)
                    let base = move.limb.isFoot ? 0.50 : move.side == .own ? 0.55 : 0.30
                    #expect(abs(abs(offset) - min(0.55, base * 1.1)) < 1e-9)
                    let height = switch move.zone {
                    case .low: move.limb.isFoot ? 0.20 : 0.95
                    case .mid: move.limb.isFoot ? 0.50 : 1.40
                    case .high: 1.95
                    }
                    #expect(abs(fruit.target.y - height) <= 0.08 + 1e-9)
                }
                count += 1
            }
        }
        #expect(count >= 1000)
    }

    @Test func aKaktuszNemKerulGyumolcsKozelebe() {
        var cacti = 0
        for seed in UInt64(1)...6 {
            var bot = Bot(players: 1 + Int(seed % 2), seed: seed)
            var seen = 0
            while !bot.game.isFinished {
                bot.frame()
                for (fruit, _) in bot.launched.dropFirst(seen) {
                    for other in bot.game.fruits where other.id != fruit.id && other.state == .flying {
                        if fruit.kind == .cactus || other.kind == .cactus {
                            #expect(length(fruit.target - other.target) >= 0.5 - 1e-9)
                        }
                    }
                    if fruit.kind == .cactus { cacti += 1 }
                }
                seen = bot.launched.count
            }
        }
        #expect(cacti > 10)
    }

    /// Minden képkockán: a még büntető kaktusz sem kezes gyümölcsöt, sem az óriást nem közelíti meg.
    @Test func aKaktuszUtjaElkeruliAGyumolcsoket() {
        var cacti = 0, pairs = 0
        for seed in UInt64(1)...20 {
            var bot = Bot(players: 1 + Int(seed % 2), difficulty: FruitDifficulty.allCases[Int(seed % 3)], seed: seed)
            while !bot.game.isFinished {
                bot.frame()
                let time = bot.game.time
                let flying = bot.game.fruits.filter { $0.state == .flying }
                for cactus in flying where cactus.kind == .cactus
                    && time >= cactus.hittableFrom && time <= cactus.start + 0.75 * cactus.flight {
                    for other in flying where !other.kind.isKick && other.kind != .cactus && time >= other.hittableFrom {
                        let gap = length(cactus.position(at: time) - other.position(at: time))
                        #expect(gap >= (other.kind == .giant ? 1.0 : 0.5) - 1e-6, "mag \(seed), \(time) mp")
                        pairs += 1
                    }
                }
            }
            cacti += bot.launched.count { $0.fruit.kind == .cactus }
        }
        #expect(cacti > 30 && pairs > 100)
    }

    @Test func aLefeleEsoKaktuszNemBuntet() {
        var bot = Bot()
        bot.play(until: { $0.ready?.kind == .cactus })
        let cactus = bot.ready!
        bot.play(until: { $0.game.time > cactus.start + 0.76 * cactus.flight })
        bot.strike(cactus)
        #expect(!bot.events.contains(.cactus(player: 0)))
    }

    /// A dinnyén maradó kéz nem ad új ütést.
    @Test func aDinnyenRazottKezEgyUtes() {
        var bot = Bot()
        bot.play(until: Self.hasGiant)
        func shake(_ bot: inout Bot, frames: Int) {
            for step in 0..<frames { bot.frame([0: [.rightHand: [step % 4 < 2 ? -0.15 : 0.15, 1.7]]]) }
        }
        bot.lift(.rightHand)
        shake(&bot, frames: 20)
        // Egy helyben megáll (lassú képkockák), aztán újra ráz.
        for _ in 0..<12 { bot.frame([0: [.rightHand: [0, 1.7]]]) }
        shake(&bot, frames: 20)
        #expect(bot.game.giantHits == [1])
        #expect(bot.events.count { $0 == .giantHit(player: 0) } == 1)

        // Hosszú söprés, közben egy képkockára kiesik a csukló: ez is egy ütés.
        var swept = Bot()
        swept.play(until: Self.hasGiant)
        swept.lift(.rightHand)
        swept.hidden = [.rightHand]
        for x in [-0.6, -0.4, -0.2, nil, 0.2, 0.4, 0.6] {
            swept.hidden = x == nil ? [.rightHand] : []
            swept.frame(x.map { [0: [.rightHand: [$0, 1.7]]] } ?? [:])
        }
        #expect(swept.game.giantHits == [1])
        #expect(swept.events.count { $0 == .giantHit(player: 0) } == 1)
    }

    /// A hosszú, 0,5 mp-nél tovább tartó söprés akkor is egy ütés, ha közben akadozik a felismerés.
    @Test(arguments: Hiccup.allCases, [2.2, 2.6, 3.2]) func aHosszuSopresEgyUtes(hiccup: Hiccup, speed: Double) {
        var bot = Bot()
        bot.play(until: Self.hasGiant)
        bot.lift(.rightHand)
        let step = speed / 30, count = Int(1.7 / step)
        for i in 0...count {
            var x = -0.85 + Double(i) * step
            switch hiccup {
            case .none: break
            case .hips: bot.hipless = i % 7 == 6
            // Minden hatodik kép az előző ismétlése.
            case .stall: if i % 6 == 5 { x -= step }
            case .noise: x += i % 2 == 0 ? 0.02 : -0.02
            }
            bot.frame([0: [.rightHand: [x, 1.7]]])
        }
        #expect(bot.events.count { $0 == .giantHit(player: 0) } == 1)
    }

    enum Hiccup: CaseIterable { case none, hips, stall, noise }

    /// Mellmagasságban, fel-le csapkodó kézzel is szétrobban a dinnye: nem kell a körből kivinni a kezet.
    @Test(arguments: [1, 2], [false, true]) func aTermeszetesCsapkodasSzetrobbantja(players: Int, jumpy: Bool) {
        var bot = Bot(players: players)
        bot.play(until: Self.hasGiant)
        for player in 0..<players { for limb in [Limb.leftHand, .rightHand] { bot.lift(limb, player: player) } }
        for step in 0..<180 {
            // Fél periódus 0,3 mp: simán, illetve ugrásszerűen.
            let phase = Double(step % 18) / 9, up = phase < 1 ? phase : 2 - phase
            let y = 1.1 + 1.1 * (jumpy ? (step % 18 < 9 ? 0 : 1) : up)
            bot.frame(players == 1 ? [0: [.leftHand: [-0.3, y], .rightHand: [0.3, y]]]
                                   : [0: [.rightHand: [-0.3, y]], 1: [.leftHand: [0.3, y]]])
        }
        #expect(bot.events.count { $0 == .giantBurst } == 1)
    }

    /// A 0,25 mp-en belül érkező második kéz nem vész el: a mozgását később még beszámítjuk.
    @Test func aTulKoraiMasodikKezNemHasznalodikEl() {
        var bot = Bot()
        bot.play(until: Self.hasGiant)
        bot.lift(.leftHand)
        bot.lift(.rightHand)
        func frame(_ right: Double, _ left: Double) { bot.frame([0: [.rightHand: [right, 1.7], .leftHand: [left, 1.7]]]) }
        frame(-0.15, -0.15)
        frame(0.15, -0.15)
        frame(0.15, 0.15)
        #expect(bot.game.giantHits == [1])
        for step in 0..<20 { frame(0.15, step % 4 < 2 ? -0.15 : 0.15) }
        #expect(bot.game.giantHits == [2])
    }

    /// A bekötött végtag nélkül a lejáró gyümölcs nem hiba, és a profilba sem kerül.
    @Test(arguments: [true, false]) func aNemLatszoVegtagMiattNincsElszalasztas(kick: Bool) {
        for late in [false, true] {
            var bot = bot(kick: kick)
            let fruit = bot.ready!
            if late { bot.play(until: { $0.game.time > fruit.start + fruit.flight - 0.2 }) }
            bot.hidden = kick ? [.leftFoot, .rightFoot] : [.leftHand, .rightHand]
            bot.play(until: { $0.game.time > fruit.start + fruit.flight + 0.1 })
            #expect(!bot.events.contains(.missed(fruit.id)), "késve: \(late)")
            #expect(bot.game.learned[0].moves[fruit.move!.key] == nil, "késve: \(late)")
        }
        // Egyetlen látszó boka, illetve csukló mellett ez már kimaradás.
        var one = bot(kick: kick)
        let fruit = one.ready!
        one.hidden = [kick ? .leftFoot : .leftHand]
        one.play(until: { $0.game.time > fruit.start + fruit.flight + 0.1 })
        #expect(one.events.contains(.missed(fruit.id)))
    }

    @Test func rejtettLabbalCsakKezesFeladatJon() {
        var bot = Bot(players: 2)
        bot.hidden = [.leftFoot, .rightFoot]
        bot.play(until: { $0.game.time > 20 })
        #expect(bot.launched.count > 10)
        #expect(!bot.launched.contains { $0.fruit.kind.isKick && $0.fruit.start > 0.6 })
        bot.hidden = []
        let count = bot.launched.count
        bot.play()
        #expect(bot.launched.dropFirst(count).contains { $0.fruit.kind.isKick })
    }

    @Test func aKoraiUtesNemSzamit() {
        var bot = bot(kick: false)
        let count = bot.launched.count
        // A kezek eleve ne nyugodjanak a test mellett, hogy a suhintás azonnal mehessen.
        bot.hidden = [.leftHand, .rightHand]
        bot.wait(0.3)
        bot.play(until: { $0.launched.count > count && !$0.launched.last!.fruit.kind.isKick })
        let fruit = bot.launched.last!.fruit
        bot.strike(fruit)
        #expect(bot.game.time < fruit.hittableFrom)
        #expect(!bot.events.contains(.sliced(fruit.id, player: 0)))
        #expect(bot.game.fruits.first { $0.id == fruit.id }?.state == .flying)
    }

    @Test func aTurelmiIdonBelulSemHibazhat() {
        var bot = bot(kick: false)
        bot.strike(bot.ready!)
        let fruit = bot.first()
        bot.play(until: { $0.game.time > fruit.start + fruit.flight - 0.2 })
        let missed = bot.missed, profile = bot.game.learned
        #expect(bot.game.combo == 1)
        bot.visible = []
        bot.wait(0.3)
        #expect(!bot.game.fruits.contains { $0.id == fruit.id && $0.state == .flying })
        #expect(bot.missed == missed && bot.game.combo == 1 && bot.game.learned == profile)
    }

    @Test func felcserelveIsKivulRugnakEsASajatFeluketUtik() {
        var bot = Bot(players: 2, swapped: true)
        #expect(bot.stage.homes[0] > 0 && bot.stage.homes[1] < 0)
        bot.play(until: Self.hasGiant)
        let kicks = bot.launched.filter { $0.fruit.kind.isKick }
        #expect(kicks.count > 3)
        for (fruit, _) in kicks {
            let home = bot.stage.homes[fruit.player]
            #expect((fruit.target.x - home) * home > 0)
        }
        hitGiant(&bot, player: 0, side: -1)
        hitGiant(&bot, player: 1, side: 1)
        #expect(bot.game.giantHits == [0, 0] && !bot.events.contains(.giantBurst))
        hitGiant(&bot, player: 0, side: 1)
        hitGiant(&bot, player: 1, side: -1)
        #expect(bot.events.count { $0 == .giantBurst } == 1)
    }

    @Test func azAlloVagyLassuKezNemSzel() {
        var bot = bot(kick: false)
        let fruit = bot.ready!
        // Végig a célon tartott kéz, amelyen a gyümölcs átrepül.
        bot.lift(.rightHand)
        while bot.game.time < fruit.start + 0.5 * fruit.flight {
            bot.frame([0: [.rightHand: fruit.target]])
        }
        bot.wait(0.3)
        bot.lift(.rightHand)
        // Lassú (1 m/s) átmozgatás a gyümölcsön.
        let middle = fruit.position(at: bot.game.time + 0.3)
        for step in -9...9 {
            bot.frame([0: [.rightHand: middle + [Double(step) / 30, 0]]])
        }
        #expect(!bot.events.contains(.sliced(fruit.id, player: 0)))
    }

    @Test func akiKimegyNemVeszit() {
        var bot = Bot(players: 2)
        bot.play(Self.isGood, until: { $0.game.time > 4 })
        let missed = bot.missed, combo = bot.game.combo, start = bot.clock
        bot.visible = []
        bot.wait(0.6)
        let count = bot.launched.count
        bot.wait(6)
        #expect(bot.clock > start + 6)
        #expect(bot.missed == missed && bot.game.combo == combo)
        #expect(bot.launched.count == count)
        #expect(!bot.game.fruits.contains { $0.state == .flying })
        bot.visible = [0, 1]
        bot.wait(1.2)
        // Visszatérve mindenki a saját ütemében kap egyet, nem az elmaradtakat egyszerre.
        for player in 0...1 { #expect(bot.launched.dropFirst(count).count { $0.fruit.player == player } == 1) }
    }

    @Test func aKiesesNemRontjaAProfilt() {
        var bot = Bot()
        bot.visible = []
        bot.play()
        #expect(bot.launched.allSatisfy { $0.fruit.kind == .giant })
        #expect(bot.game.learned == [PlayerProfile()])

        // Látszik, kap egy gyümölcsöt, majd még a célba érés előtt eltűnik.
        var gone = Bot()
        _ = gone.first()
        gone.visible = []
        gone.play()
        #expect(gone.game.learned == [PlayerProfile()])
        #expect(gone.missed == 0 && gone.game.stars == 1)

        // Aki látszik, de nem üt, annak ez kimaradás.
        var idle = Bot()
        idle.play()
        #expect(idle.missed > 0)
        #expect(idle.game.learned[0].moves.values.contains { $0.rate < 0.6 })
    }

    @Test func aProfilCsakACelzottTalalatbolTanul() {
        var own = bot(kick: false)
        let fruit = own.ready!
        own.strike(fruit)
        let stats = own.game.learned[0].moves[fruit.move!.key]
        #expect(stats?.attempts == 1 && stats!.rate > 0.6)
        #expect(own.game.learned[0].reaction < 0.6)
        #expect(own.game.learned[0].reach != 0.75)

        var other = bot(kick: false)
        let same = other.ready!
        other.strike(same, limb: same.move!.limb == .leftHand ? .rightHand : .leftHand)
        #expect(other.game.slices == [1])
        #expect(other.game.learned[0].moves.isEmpty && other.game.learned[0].reaction == 0.6)
    }

    @Test func aMegakadasNemUgratjaAHullamot() {
        var bot = Bot(players: 2)
        bot.wait(1)
        for _ in 0..<20 {
            let time = bot.game.time, count = bot.launched.count
            bot.frame(after: 5)
            #expect(bot.game.time - time <= 0.1 + 1e-9)
            #expect(bot.launched.count - count <= 2)
        }
        #expect(bot.game.wave == 0 && bot.game.isWaveRunning)
        // Visszafelé járó óra nem léptet.
        let time = bot.game.time
        bot.frame(after: -1)
        #expect(bot.game.time == time && bot.game.events.isEmpty)
    }

    @Test func kikapcsolvaNemTanul() {
        var profile = PlayerProfile()
        profile.reach = 2
        profile.reaction = 1.5
        for move in MoveKind.all { profile.moves[move.key] = MoveStats(attempts: 9, rate: 0.6) }
        var bot = Bot(profiles: [profile], adapts: false)
        bot.play({ Self.isGood($0) && $0.id % 3 != 0 })
        #expect(bot.game.slices[0] > 0 && bot.missed > 0)
        #expect(bot.game.learned == [profile])
        for (fruit, _) in bot.launched where fruit.kind != .giant {
            #expect(fruit.flight == 2.6)
            if let move = fruit.move {
                let base = move.limb.isFoot ? 0.50 : move.side == .own ? 0.55 : 0.30
                #expect(abs(abs(fruit.target.x) - base) < 1e-9)
            }
        }
        // Bekapcsolva ugyanez a profil messzebbre teszi a célt és több időt ad.
        var adapting = Bot(profiles: [profile])
        let fruit = adapting.first()
        #expect(abs(fruit.flight - 3.2) < 1e-9)
    }

    @Test func aFokozatNemValtozik() {
        let values: [(FruitDifficulty, Double, Double, Double)] =
            [(.easy, 1.6, 3.0, 0.22), (.normal, 1.2, 2.6, 0.19), (.hard, 0.9, 2.2, 0.16)]
        for (difficulty, interval, flight, radius) in values {
            #expect(difficulty.interval == interval && difficulty.flight == flight && difficulty.radius == radius)
            var bot = Bot(difficulty: difficulty)
            bot.play()
            #expect(bot.game.difficulty == difficulty)
            #expect(bot.launched.allSatisfy { $0.fruit.kind == .giant || ($0.fruit.flight == flight && $0.fruit.radius == radius) })
        }
    }

    @Test func aLabasFeladatokAranya() {
        var kicks = 0, all = 0
        for seed in UInt64(1)...10 {
            var bot = Bot(players: 2, seed: seed)
            bot.play()
            kicks += bot.launched.count { $0.fruit.kind.isKick }
            all += bot.launched.count { $0.fruit.kind != .giant }
        }
        let share = Double(kicks) / Double(all)
        #expect(share > 0.35 && share < 0.45)
    }

    @Test(arguments: FruitDifficulty.allCases) func nincsHosszuVarakozas(difficulty: FruitDifficulty) {
        var bot = Bot(players: 2, difficulty: difficulty)
        var last: [Int: (time: Double, wave: Int)] = [:]
        bot.play()
        for (fruit, wave) in bot.launched where fruit.kind != .giant {
            if let before = last[fruit.player], before.wave == wave {
                #expect(fruit.start - before.time <= difficulty.interval + 0.1)
                #expect(fruit.start - before.time >= difficulty.interval - 0.1)
            }
            last[fruit.player] = (fruit.start, wave)
        }
        // A hullám végéig jön feladat.
        for wave in 0...2 {
            let end = Double(wave) * 28 + 25
            #expect(bot.launched.contains { $0.wave == wave && $0.fruit.start > end - difficulty.interval - 0.1 })
        }
    }

    @Test func legalabbEgyCsillag() {
        var idle = Bot()
        idle.play()
        #expect(idle.game.isFinished && idle.game.stars == 1 && idle.game.score == 0)
        var good = Bot()
        good.play(Self.isGood)
        #expect(good.game.stars == 3)
        var half = Bot()
        var seen: [Int: Bool] = [:], count = 0
        half.play({ fruit in
            guard Self.isGood(fruit) else { return false }
            if seen[fruit.id] == nil {
                count += 1
                seen[fruit.id] = count % 3 != 0
            }
            return seen[fruit.id]!
        })
        #expect(half.game.stars == 2)
    }

    @Test func ugyanabbolAMagbolUgyanazAJatek() {
        func run(seed: UInt64) -> (log: [String], events: [FruitEvent], learned: [PlayerProfile]) {
            var bot = Bot(players: 2, seed: seed)
            bot.play(Self.isGood)
            let log = bot.launched.map { "\($0.fruit.kind) \($0.fruit.player) \($0.fruit.start) \($0.fruit.target) \($0.fruit.enterX)" }
            return (log + ["\(bot.game.score)"], bot.events, bot.game.learned)
        }
        let a = run(seed: 7), b = run(seed: 7)
        #expect(a.log == b.log && a.events == b.events && a.learned == b.learned)
        #expect(run(seed: 8).log != a.log)
    }
}
