@testable import BeatCore
@testable import FoamCore
import Foundation
import Testing

@Suite struct FoamGameTests {
    private static let frame = 1.0 / 30

    /// Egységnyi léptékű színpad: a testhelyzet pontjai a színpad méterei.
    static func stage(_ players: Int) -> (stage: StageMap, spaces: [BodySpace]) {
        let spaces = (players == 2 ? [-1.4, 1.4] : [0.0]).map { BodySpace(torso: 0.72, hipHeight: 1.12, homeX: $0) }
        return (StageMap(spaces: spaces), spaces)
    }

    private func game(_ players: Int = 2, _ difficulty: FoamDifficulty = .normal, legs: Bool = true, adapts: Bool = false,
                      profiles: [PlayerProfile]? = nil, seed: UInt64 = 5) -> FoamGame {
        FoamGame(stage: Self.stage(players).stage, hasLegs: Array(repeating: legs, count: players), difficulty: difficulty,
                 profiles: profiles ?? Array(repeating: PlayerProfile(), count: players), adapts: adapts, seed: seed)
    }

    /// A kezek alapból oldalt, az üvegen kívül állnak, hogy ne mossanak.
    private func pose(_ x: Double, hip: Double = 1.12, hands: [SIMD2<Double>?] = [nil, nil], feet: [SIMD2<Double>?] = [[-0.15, 0.05], [0.15, 0.05]],
                      time: Double) -> BodyPose {
        var points: [Joint: SIMD2<Double>] = [.root: [x, hip], .neck: [x, hip + 0.72]]
        points[.leftWrist] = hands[0]
        points[.rightWrist] = hands[1]
        points[.leftAnkle] = feet[0].map { $0 + [x, 0] }
        points[.rightAnkle] = feet[1].map { $0 + [x, 0] }
        return BodyPose(time: time, points: points)
    }

    /// Lépteti a játékot; a `body` a játékosok testhelyzetét adja az addig eltelt időből.
    @discardableResult
    private func run(_ game: inout FoamGame, _ seconds: Double, from start: Double, stop: Bool = false,
                     _ body: (Double) -> [BodyPose?]) -> [FoamEvent] {
        var events: [FoamEvent] = []
        for i in 0..<Int((seconds / Self.frame).rounded()) {
            let time = start + Double(i) * Self.frame
            game.add(body(Double(i) * Self.frame), time: time)
            events += game.events
            // `stop`: csak a mosás végéig, illetve az első meglepetésig.
            if stop, game.phase != .washing || game.pigeon != nil || game.gust != nil { break }
        }
        return events
    }

    /// Mindenki csak áll.
    @discardableResult
    private func run(_ game: inout FoamGame, _ seconds: Double, from start: Double, stop: Bool = false) -> [FoamEvent] {
        let homes = game.stage.homes
        return run(&game, seconds, from: start, stop: stop) { t in homes.map { pose($0, time: start + t) } }
    }

    private func still(_ game: FoamGame, _ time: Double) -> [BodyPose?] { game.stage.homes.map { pose($0, time: time) } }

    /// Olyan ablak, amelynek már csak várnia kell, illetve egy húzás híja van.
    private func pane(_ game: FoamGame, _ player: Int, _ stage: Pane.Stage) -> Pane {
        var pane = Pane(center: game.stage.homes[player], width: game.panes[player].glass.size.x, difficulty: .easy, window: 1, hasFeet: true,
                        profile: PlayerProfile(), adapts: false, seed: 5)
        PaneDriver.advance(&pane, to: stage)
        return pane
    }

    // MARK: Menet

    @Test(arguments: [1, 2], FoamDifficulty.allCases) func aBabuHaromCsillagotKap(players: Int, difficulty: FoamDifficulty) {
        let (stage, spaces) = Self.stage(players)
        var game = self.game(players, difficulty), events: [FoamEvent] = []
        var puppets = spaces.indices.map { FoamPuppet(stage: stage, space: spaces[$0], player: $0, speed: 1) }
        var i = 0
        while game.phase != .finished, i < 9000 {
            let time = Double(i) * Self.frame
            game.add(puppets.indices.map { puppets[$0].pose(for: game, time: time) }, time: time)
            events += game.events
            i += 1
        }
        #expect(game.phase == .finished && game.stars == 3, "\(game.phase) \(game.window) \(game.time)")
        #expect(events.compactMap { if case .windowDone(let n) = $0 { n } else { nil } } == [0, 1, 2, 3])
        #expect(events.compactMap { if case .rise(let n) = $0 { n } else { nil } } == [1, 2, 3])
        #expect(events.count { $0 == .finished } == 1)
        #expect(events.count { if case .pane(_, .wiped) = $0 { true } else { false } } == 4 * players)
        #expect(events.count { if case .bigPull = $0 { true } else { false } } == 4 * players)
        #expect(events.contains { if case .pedal = $0 { true } else { false } })
        #expect(events.contains(.gustWarning) && events.contains { if case .ducked = $0 { true } else { false } })
        #expect(events.contains { if case .pigeonLeft(_, true) = $0 { true } else { false } })
        if players == 2 { #expect(events.contains(.together)) }
        // A négy ablak felületéből majdnem mindet a játékosok törölték.
        let area = game.panes.map { $0.glass.size.x * $0.glass.size.y }.reduce(0, +) * 4
        #expect(game.washed.reduce(0, +) > area * 0.7 && game.washed.reduce(0, +) <= area * 1.001)
        #expect(game.time < 60 * 4)
    }

    @Test func akiCsakAllAzIsVegigjut() {
        var game = self.game(2, .hard)
        var i = 0
        // Kihagyva a mosásidő zömét: csak a szakaszok vége érdekes.
        while game.phase != .finished, i < 3000 {
            if game.phase == .washing, game.remaining > 1 { game.remaining = 1 }
            let time = Double(i) * Self.frame
            game.add(still(game, time), time: time)
            i += 1
        }
        #expect(game.phase == .finished && game.stars == 1 && game.score == 0)
    }

    @Test func azIdoLejartaUtanTovabbmegy() {
        var game = self.game()
        run(&game, 1, from: 0)
        #expect(abs(game.remaining - (50 - 29.0 / 30)) < 1e-6)
        game.remaining = 0.5
        let events = run(&game, 1, from: 1)
        #expect(events.contains(.windowDone(0)) && events.contains(.rise(to: 1)) && !events.contains(.together))
        guard case .rising = game.phase else { Issue.record("emelkednie kell"); return }
        #expect(game.panes.allSatisfy { $0.stage == .rinsed } && game.window == 0)
        // Félúton már az új, koszos ablak ereszkedik be, de mosni még nem lehet.
        run(&game, 1.2, from: 2) { t in [pose(-1.4, hands: [nil, [-1.4 + 0.4 * sin(t * 6), 1.3]], time: 2 + t), pose(1.4, time: 2 + t)] }
        guard case .rising = game.phase else { Issue.record("még emelkedik"); return }
        #expect(game.window == 1 && game.panes.allSatisfy { $0.stage == .foam && $0.glass.foamedShare == 0 })
        run(&game, 1.8, from: 3.2)
        #expect(game.phase == .washing && game.window == 1 && game.panes.allSatisfy { $0.stage == .foam } && game.remaining > 49)
    }

    @Test func azIdoLejartaNemPontozKetszer() {
        // Az idő a csíkra járó ráadásban, illetve a kész ablak mellett jár le.
        var game = self.game()
        game.panes[0] = pane(game, 0, .waiting)
        let before = game.score
        run(&game, 1, from: 0)
        game.remaining = 0.2
        let events = run(&game, 1.2, from: 1)
        #expect(events.count { if case .windowDone = $0 { true } else { false } } == 1)
        #expect(events.allSatisfy { if case .pane(_, .wiped) = $0 { false } else { true } })
        #expect(game.score == before && game.panes[0].cleanliness == 1 && game.panes[1].cleanliness == 0 && game.settled == [1, 0])
    }

    /// Ha az idő a csíkra járó ráadásban jár le, a lehúzott ablak késznek számít.
    @Test func aRaadasbanLejaroIdoIsKeszAblakotAd() {
        var game = self.game()
        game.panes[0] = pane(game, 0, .wipe)
        game.panes[1] = pane(game, 1, .waiting)
        // Hézagos húzások: a tiszta rész elég, de csík marad.
        for x in [-0.6, -0.15, 0.3, 0.75] { _ = game.panes[0].add([PaneDriver.move([x - 1.4, 2.3], [x - 1.4, 0.2])], strikes: [], elapsed: 0) }
        run(&game, 0.2, from: 0)
        #expect(game.panes[0].stage == .wipe && game.panes[0].progress == 1)
        game.remaining = 0.1
        let events = run(&game, 0.3, from: 0.2)
        #expect(events.contains(.pane(player: 0, .wiped(streakFree: false))) && game.score == 500 && game.panes[0].cleanliness == 1)
        guard case .bigPull = game.phase else { Issue.record("a kész ablakot le is lehet zárni"); return }
    }

    @Test func aFokozatNemValtozik() {
        var game = self.game(1, .hard)
        for time in [0.0, 5, 10] {
            game.remaining = 0.1
            run(&game, 4, from: time)
            #expect(game.difficulty == .hard && game.panes[0].stains.count == 4)
        }
    }

    @Test func ugyanabbolAMagbolUgyanazAJatek() {
        func play(_ seed: UInt64) -> FoamGame {
            var game = self.game(seed: seed)
            run(&game, 2, from: 0) { t in [-1.4, 1.4].map { x in
                pose(x, hands: [[x - 0.3, 1.2 + 0.4 * sin(t * 5)], [x + 0.3, 1.4 + 0.4 * cos(t * 5)]], time: t)
            } }
            return game
        }
        let a = play(3), b = play(3)
        #expect(a.panes.map(\.glass.cells) == b.panes.map(\.glass.cells) && a.score == b.score && a.rooms == b.rooms)
        #expect(a.panes[0].glass.foamedShare > 0.05)
        #expect(a.panes.map(\.glass.cells) != play(4).panes.map(\.glass.cells))
    }

    @Test func negyKulonbozoSzoba() {
        var seen: Set<Int> = []
        for seed in 0..<30 as Range<UInt64> {
            let rooms = FoamGame.rooms(seed: seed)
            #expect(rooms.count == 4 && Set(rooms).count == 4 && rooms.allSatisfy((0..<6).contains))
            seen.formUnion(rooms)
        }
        #expect(seen.count == 6)
    }

    // MARK: Két játékos

    @Test func aKetAblakFuggetlen() {
        var game = self.game()
        let start = game.panes[1].glass.foamedShare
        run(&game, 1, from: 0) { t in [pose(-1.4, hands: [nil, [-1.4 + 0.5 * sin(t * 4), 1.3]], time: t), pose(1.4, time: t)] }
        #expect(game.panes[0].glass.foamedShare > 0.05 && game.panes[1].glass.foamedShare == start)
        #expect(game.panes[0].stains.map(\.center) != game.panes[1].stains.map { $0.center - [2.8, 0] })
    }

    @Test func aNagyLehuzasMegvarjaAMasikat() {
        var game = self.game()
        game.panes[0] = pane(game, 0, .waiting)
        run(&game, 1, from: 0)
        #expect(game.phase == .washing)
        game.panes[1] = pane(game, 1, .waiting)
        run(&game, 0.1, from: 1)
        guard case .bigPull = game.phase else { Issue.record("most jön a nagy lehúzás"); return }
        // Aki nem csinálja, annak 5 mp múlva magától lefolyik.
        let score = game.score
        let events = run(&game, 5.1, from: 1.1)
        #expect(events.contains(.windowDone(0)) && game.score == score)
    }

    @Test func akiVegzettEgyMasodpercenBelulBuborekotKap() {
        var game = self.game()
        game.panes[0] = pane(game, 0, .waiting)
        run(&game, 1.05, from: 0)
        #expect(game.bubbles.count == 1 && game.bubbles[0].player == 0 && !game.bubbles[0].isLow)
        run(&game, 1.6, from: 1.05)
        #expect(game.bubbles.count == 3)
        #expect(game.bubbles.allSatisfy { abs($0.position.x + 1.4) <= 0.7 && (0.9...2.3).contains($0.position.y) })
        let target = game.bubbles[0].position, score = game.score
        let events = run(&game, 0.1, from: 2.65) { t in [pose(-1.4, hands: [nil, target + [0, t]], time: 2.65 + t), pose(1.4, time: 2.65 + t)] }
        #expect(events.contains(.bubble(player: 0)) && game.score == score + 5)
        // Amit nem érnek el, magától tűnik el.
        run(&game, 6, from: 2.75)
        #expect(game.bubbles.count <= 6)
    }

    @Test func amelyikAblakFolottVanAnnakAzEszkoze() {
        var game = self.game()
        game.panes[1] = pane(game, 1, .wipe)
        // A bal játékos átlép a társa elé: a keze ott lehúzó.
        run(&game, 1, from: 0) { t in [pose(1.0, hands: [nil, [1.4, 1.0 + t * 0.6]], time: t), pose(1.8, time: t)] }
        #expect(game.tool(at: [1.4, 1]) == .squeegee && game.tool(at: [-1.4, 1]) == .sponge)
        #expect(game.panes[1].glass.wipedShare > 0.02 && game.panes[0].glass.foamedShare == 0)
        #expect(game.washed[0] > 0.05 && game.washed[1] == 0)
    }

    @Test func azEgyuttesHuzasRaadastEr() {
        func score(_ delays: [Double]) -> (Int, [FoamEvent]) {
            var game = self.game()
            for player in 0..<2 { game.panes[player] = pane(game, player, .waiting) }
            run(&game, 0.1, from: 0)
            let before = game.score, homes = game.stage.homes
            let events = run(&game, 4.8, from: 0.1) { t in
                zip(homes, delays).map { x, delay in
                    let y = t < delay ? 1.9 : max(0.7, 1.9 - (t - delay) * 1.5)
                    return pose(x, hip: y < 1 ? 0.8 : 1.12, hands: [[x - 0.2, y], [x + 0.2, y]], time: 0.1 + t)
                }
            }
            return (game.score - before, events)
        }
        let same = score([0.3, 1.2]), apart = score([0.3, 2.5])
        #expect(same.0 == 300 && same.1.contains(.together))
        #expect(apart.0 == 200 && !apart.1.contains(.together))
        #expect(same.1.count { if case .bigPull = $0 { true } else { false } } == 2)
    }

    @Test func aNagyLehuzashozKetSecondVan() {
        var game = self.game(1)
        game.panes[0] = pane(game, 0, .waiting)
        run(&game, 0.1, from: 0)
        // Túl lassan ér le.
        let events = run(&game, 4.5, from: 0.1) { t in
            let y = max(0.7, 1.9 - t * 0.35)
            return [pose(0, hip: 0.9, hands: [[-0.2, y], [0.2, y]], time: 0.1 + t)]
        }
        #expect(!events.contains(.bigPull(player: 0)))
    }

    @Test func aNagyLehuzaskorVizFolyik() {
        var game = self.game(1)
        game.panes[0] = pane(game, 0, .waiting)
        run(&game, 1, from: 0)
        #expect(game.panes[0].glass.drips.count > 20 && game.panes[0].cleanliness == 1)
    }

    // MARK: Pont

    @Test func aPontokATervSzerintiek() {
        var game = self.game(1)
        run(&game, 0.1, from: 0)
        // Az utolsó húzás előtt álló ablak: 500 + 100 csíkmentesért, és a megmaradt másodpercek.
        game.panes[0] = pane(game, 0, .wipe)
        PaneDriver.wipe(&game.panes[0], to: 0.86)
        game.remaining = 20.9
        let events = run(&game, 2, from: 0.1, stop: true) { t in
            [pose(0, hip: 0.8, hands: [nil, [-0.9 + t * 1.8, 0.5]], time: 0.1 + t)]
        }
        #expect(events.contains(.pane(player: 0, .wiped(streakFree: true))))
        #expect(game.score == 500 + 100 + 5 * Int(game.remaining) && game.remaining > 18)

        var stains = self.game(1)
        run(&stains, 0.1, from: 0)
        let web = stains.panes[0].stains.first { $0.kind == .web }!.center
        let done = run(&stains, 0.3, from: 0.1) { t in [pose(web.x, hands: [nil, web + [-0.4 + t * 4, 0]], time: 0.1 + t)] }
        #expect(done.contains(.pane(player: 0, .stainDone(.web))) && stains.score == 50)
    }

    @Test func aCsillagokHatarai() {
        #expect(FoamGame.stars([0.749]) == 1 && FoamGame.stars([0.75]) == 2 && FoamGame.stars([0.949]) == 2 && FoamGame.stars([0.95]) == 3)
        #expect(FoamGame.stars([1, 0.5]) == 2 && FoamGame.stars([]) == 1)
    }

    // MARK: Meglepetések

    /// Galambra váró játék a második ablaknál.
    private func pigeonGame() -> FoamGame {
        var game = self.game()
        game.window = 1
        run(&game, 14, from: 0, stop: true)
        return game
    }

    @Test func aGalambElhessegetheto() throws {
        var game = pigeonGame()
        let pigeon = try #require(game.pigeon), x = game.stage.homes[pigeon.player], score = game.score
        let stains = game.panes[pigeon.player].stains.count, homes = game.stage.homes
        func swipe(_ start: Double) -> [FoamEvent] {
            run(&game, 0.4, from: start) { t in
                homes.map { home in
                    pose(home, hands: [nil, home == x ? pigeon.position + [-0.6 + t * 3.5, 0.1] : nil], time: start + t)
                }
            }
        }
        // Leszállás közben az éppen mosó kéz még nem zavarja el, különben meg sem látnánk.
        let landing = swipe(game.time + 0.1)
        #expect(!landing.contains { if case .pigeonLeft = $0 { true } else { false } } && game.pigeon != nil)
        run(&game, 0.4, from: game.time + 0.1)
        let start = game.time + 0.1, events = swipe(start)
        #expect(events.contains(.pigeonLeft(player: pigeon.player, chased: true)) && game.score == score + 30)
        #expect(game.pigeon == nil && game.panes[pigeon.player].stains.count == stains)
        // Ennél az ablaknál több nem jön.
        #expect(!run(&game, 12, from: start + 0.4).contains { if case .pigeonLanded = $0 { true } else { false } })
    }

    @Test func aGalambPottyotHagy() throws {
        var game = pigeonGame()
        let pigeon = try #require(game.pigeon), stains = game.panes[pigeon.player].stains.count
        let events = run(&game, 4.2, from: game.time + 0.1)
        #expect(events.contains(.pigeonLeft(player: pigeon.player, chased: false)) && game.score == 0)
        #expect(game.panes[pigeon.player].stains.count == stains + 1)
    }

    @Test func lehuzasKozbenNincsGalamb() throws {
        var game = self.game()
        game.window = 1
        for player in 0..<2 { game.panes[player] = pane(game, player, .wipe) }
        run(&game, 14, from: 0)
        #expect(game.pigeon == nil)
        // Szakaszváltáskor pötty nélkül elszáll.
        var late = pigeonGame()
        let player = try #require(late.pigeon).player
        late.panes[player] = pane(late, player, .wipe)
        let stains = late.panes[player].stains.count
        #expect(run(&late, 0.1, from: late.time + 0.1).contains(.pigeonLeft(player: player, chased: false)))
        #expect(late.panes[player].stains.count == stains)
    }

    /// Szélre váró játék a harmadik ablaknál.
    private func gustGame() -> FoamGame {
        var game = self.game()
        game.window = 2
        // Előbb a galamb jöhet; azt kivárja a szél.
        for _ in 0..<3 where game.gust == nil {
            run(&game, 25, from: game.time + 0.1, stop: true)
            if game.pigeon != nil { run(&game, 4.1, from: game.time + 0.1) }
        }
        return game
    }

    @Test func aSzelrohamAGuggolasertPontotAd() {
        var game = gustGame()
        #expect(game.gust != nil && game.time >= 12 - 1e-9 && game.pigeon == nil)
        let start = game.time + 0.1, remaining = game.remaining
        let events = run(&game, 4.6, from: start) { t in
            [pose(-1.4, hip: t > 1.2 ? 0.8 : 1.12, time: start + t), pose(1.4, time: start + t)]
        }
        #expect(events.filter { $0 == .ducked(player: 0) }.count == 1 && !events.contains(.ducked(player: 1)))
        #expect(events.contains(.gustOver) && game.gust == nil && game.score == 50)
        #expect(remaining - game.remaining < 0.3, "közben áll az idő")
    }

    @Test func aSzelNemBuntet() {
        var game = gustGame()
        let start = game.time + 0.1
        let events = run(&game, 20, from: start)
        #expect(events.count { $0 == .gustOver } == 1 && !events.contains(.gustWarning) && game.score == 0)
    }

    // MARK: Láb

    @Test func aPedalEgyszerNyomodik() {
        var game = self.game()
        let events = run(&game, 1, from: 0) { t in
            [pose(-1.4, feet: [[-0.85, 0.1], [0.15, 0.05]], time: t), pose(1.4, feet: [[-0.85, 0.1], [0.15, 0.05]], time: t)]
        }
        // Kettőnél csak a külső oldalon van pedál.
        #expect(events.filter { $0 == .pedal(player: 0) }.count == 1 && !events.contains(.pedal(player: 1)))
        #expect(game.pedals.map(\.count) == [1, 1] && self.game(1).pedals.map(\.count) == [2])
        #expect(self.game(1, legs: false).pedals.map(\.count) == [0])
    }

    @Test func alacsonyBuborekALehuzasKozben() {
        var game = self.game(1)
        game.panes[0] = pane(game, 0, .wipe)
        run(&game, 5.2, from: 0)
        #expect(game.bubbles.count == 1 && game.bubbles[0].isLow && game.bubbles[0].position.y == 0.25)
        var blind = self.game(1, legs: false)
        blind.panes[0] = pane(blind, 0, .wipe)
        run(&blind, 6, from: 0)
        #expect(blind.bubbles.isEmpty)
    }

    // MARK: Kiesés

    @Test func akiKimegyNemVeszit() {
        var game = self.game()
        run(&game, 1, from: 0)
        let remaining = game.remaining
        run(&game, 10, from: 1) { t in [pose(-1.4, time: 1 + t), nil] }
        #expect(remaining - game.remaining < 0.6 && game.panes[1].stage == .foam && game.score == 0 && !game.isPaused)
        // Visszajött: ott folytatja.
        run(&game, 1, from: 11)
        #expect(remaining - game.remaining > 0.9 && game.panes[1].stage == .foam)
    }

    @Test func huszMasodpercUtanMegtisztulAzAblaka() {
        var game = self.game()
        run(&game, 1, from: 0)
        run(&game, 20.6, from: 1) { t in [pose(-1.4, time: 1 + t), nil] }
        #expect(game.panes[1].stage == .rinsed && game.score == 0)
        // Az idő újra megy, és a nagy lehúzás nem várja a hiányzót.
        let remaining = game.remaining
        run(&game, 1, from: 21.6) { t in [pose(-1.4, time: 21.6 + t), nil] }
        #expect(remaining - game.remaining > 0.9)
        game.panes[0] = pane(game, 0, .waiting)
        run(&game, 0.1, from: 22.6) { t in [pose(-1.4, time: 22.6 + t), nil] }
        guard case .bigPull = game.phase else { Issue.record("a társa egyedül is csinálja"); return }
        run(&game, 5.2, from: 22.7)
        #expect(game.settled == [1], "a hiányzó ablaka nem számít")
    }

    @Test func visszaterveFolytatja() {
        var game = self.game()
        run(&game, 1, from: 0)
        run(&game, 20.6, from: 1) { t in [pose(-1.4, time: 1 + t), nil] }
        run(&game, 1, from: 21.6)
        #expect(game.panes[1].stage == .rinsed)
        game.remaining = 0.1
        run(&game, 3.5, from: 22.6)
        #expect(game.window == 1 && game.panes[1].stage == .foam)
        run(&game, 1, from: 26.1)
        #expect(game.panes[1].stage == .foam)
    }

    /// Aki az új ablak elején ér vissza, azt nem előzi meg az öblítővíz; aki nem jön, arra a társa nem vár megint 20 mp-et.
    @Test func azUjAblaknalVanIdoVisszaterni() {
        var game = self.game()
        run(&game, 1, from: 0)
        run(&game, 20.6, from: 1) { t in [pose(-1.4, time: 1 + t), nil] }
        game.remaining = 0.1
        run(&game, 5, from: 21.6) { t in [pose(-1.4, time: 21.6 + t), nil] }
        #expect(game.window == 1 && game.phase == .washing && game.panes[1].stage == .foam && !game.isAway[1])
        var other = game
        run(&game, 2, from: 26.6)
        #expect(game.panes[1].stage == .foam && !game.isAway[1])
        run(&other, 5, from: 26.6) { t in [pose(-1.4, time: 26.6 + t), nil] }
        #expect(other.panes[1].stage == .rinsed && other.isAway[1])
    }

    /// Ha a boka menet közben lóg ki a képből, a szivacs nem szárad ki, mert a pedált sem lehetne lenyomni.
    @Test func eltunoBokaMellettNemSzaradKi() {
        func wash(feet: Bool) -> FoamGame {
            var game = self.game(1)
            run(&game, 3, from: 0)
            run(&game, 12, from: 3) { t in
                [pose(0, hands: [nil, [0.8 * sin(t * 5), 1.3]], feet: feet ? [[-0.15, 0.05], [0.15, 0.05]] : [nil, nil], time: 3 + t)]
            }
            return game
        }
        #expect(wash(feet: true).panes[0].wetness == 0)
        var game = wash(feet: false)
        let wetness = game.panes[0].wetness
        #expect(wetness > 0.2)
        run(&game, 1, from: 15) { t in [pose(0, hands: [nil, [0.8 * sin(t * 5), 1.3]], feet: [nil, nil], time: 15 + t)] }
        #expect(game.panes[0].wetness == wetness && game.panes[0].stage == .foam)
        // Amint megint látszik, újra a pedál tölti.
        run(&game, 12, from: 16) { t in [pose(0, hands: [nil, [0.8 * sin(t * 5), 1.3]], time: 16 + t)] }
        #expect(game.panes[0].stage != .foam || game.panes[0].wetness == 0)
    }

    /// A buborékhoz nyúlni kell: a mozdulatlanul lógó kézen nem pukkan ki.
    @Test func aLelogoKezNemPukkaszt() {
        var game = self.game()
        game.panes[0] = pane(game, 0, .waiting)
        let hang: [SIMD2<Double>?] = [[-1.65, 0.85], [-1.15, 0.85]]
        let events = run(&game, 20, from: 0) { t in [pose(-1.4, hands: hang, time: t), pose(1.4, time: t)] }
        #expect(!events.contains(.bubble(player: 0)) && game.score == 0)
    }

    @Test func uresSzobaElottAll() {
        var game = self.game()
        run(&game, 1, from: 0)
        let time = game.time, remaining = game.remaining
        run(&game, 600, from: 1) { _ in [nil, nil] }
        #expect(game.isPaused && game.time - time < 0.6 && remaining - game.remaining < 0.6 && game.phase == .washing)
        #expect(game.panes.allSatisfy { $0.stage == .foam })
        // Aki előbb ér vissza, az nem veszíti el a társát.
        run(&game, 5, from: 601) { t in [pose(-1.4, time: 601 + t), nil] }
        #expect(!game.isPaused && game.panes[1].stage == .foam)
    }

    @Test func felMasodpercAkadasNemUgrat() {
        var game = self.game()
        run(&game, 1, from: 0)
        let time = game.time
        game.add(still(game, 1.5), time: 1.5)
        #expect(abs(game.time - time - 0.1) < 1e-9)
        game.add(still(game, 1.5), time: 1.5)
        #expect(abs(game.time - time - 0.1) < 1e-9 && game.events.isEmpty)
    }

    // MARK: Profil

    @Test func csakAKinyulastTanulja() {
        var profile = PlayerProfile()
        profile.reaction = 0.8
        profile.moves = ["leftHand.high.own": MoveStats(attempts: 7, rate: 0.4)]
        func play(adapts: Bool) -> [PlayerProfile] {
            var game = self.game(1, adapts: adapts, profiles: [profile])
            run(&game, 3, from: 0) { t in [pose(0, hands: [nil, [0.5 + 0.5 * sin(t * 4), 1.4]], time: t)] }
            return game.learned
        }
        let learned = play(adapts: true)[0]
        #expect(learned.reach > 0.8 && learned.reach < 0.85)
        #expect(learned.reaction == profile.reaction && learned.moves == profile.moves)
        #expect(play(adapts: false) == [profile])
    }
}

/// Teszthez gyorsan előreviszi az ablakot, nagy söprésekkel.
enum PaneDriver {
    static func move(_ from: SIMD2<Double>, _ to: SIMD2<Double>, time: Double = 0) -> ToolMove {
        let path = to - from, long = max(1e-9, length(path)), across = SIMD2(-path.y / long, path.x / long)
        return ToolMove(player: 9, limb: .rightHand, from: Blade(center: from, across: across), to: Blade(center: to, across: across),
                        isTouching: true, time: time)
    }

    static func advance(_ pane: inout Pane, to stage: Pane.Stage) {
        let center = pane.glass.origin.x + pane.glass.size.x / 2, side = pane.glass.size.x / 2 + 0.2
        guard stage != .foam else { return }
        for stain in pane.stains {
            let c = stain.center
            _ = pane.add([], strikes: [Strike(player: 9, limb: .rightHand, from: c - [0.2, 0], to: c + [0.2, 0], speed: 3, time: 0)], elapsed: 0)
            for i in 0..<8 { _ = pane.add([i % 2 == 0 ? move(c - [0.2, 0], c + [0.2, 0]) : move(c + [0.2, 0], c - [0.2, 0])], strikes: [], elapsed: 0) }
        }
        for y in stride(from: 2.2, through: 0.3, by: -0.05) where pane.stage == .foam {
            _ = pane.add([move([center - side, y], [center + side, y])], strikes: [], elapsed: 0)
        }
        guard stage == .waiting else { return }
        wipe(&pane, to: 0.3)
    }

    static func wipe(_ pane: inout Pane, to bottom: Double) {
        let center = pane.glass.origin.x + pane.glass.size.x / 2, side = pane.glass.size.x / 2 + 0.2
        for y in stride(from: 2.1, through: bottom - 0.001, by: -0.1) {
            _ = pane.add([move([center - side, y], [center + side, y])], strikes: [], elapsed: 0)
        }
    }
}
