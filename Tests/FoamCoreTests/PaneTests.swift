@testable import BeatCore
@testable import FoamCore
import Foundation
import Testing

@Suite struct PaneTests {
    private static let frame = 1.0 / 30

    private func pane(_ difficulty: FoamDifficulty = .normal, window: Int = 1, hasFeet: Bool = true, width: Double = 1.4, seed: UInt64 = 5) -> Pane {
        Pane(center: 0, width: width, difficulty: difficulty, window: window, hasFeet: hasFeet, profile: PlayerProfile(), adapts: false, seed: seed)
    }

    /// Olyan ablak, amelyen van ilyen folt.
    private func pane(with kind: StainKind) throws -> (Pane, Stain) {
        for seed in 0..<20 as Range<UInt64> {
            let pane = pane(window: 3, seed: seed)
            if let stain = pane.stains.first(where: { $0.kind == kind }) { return (pane, stain) }
        }
        return try #require(nil)
    }

    private func move(_ from: SIMD2<Double>, _ to: SIMD2<Double>, limb: Limb = .rightHand, time: Double = 0, isTouching: Bool = true) -> ToolMove {
        let path = to - from, long = length(path)
        let across: SIMD2<Double> = long > 0 ? [-path.y / long, path.x / long] : [1, 0]
        return ToolMove(player: 0, limb: limb, from: Blade(center: from, across: across), to: Blade(center: to, across: across),
                        isTouching: isTouching, time: time)
    }

    private func strike(_ from: SIMD2<Double>, _ to: SIMD2<Double>, limb: Limb = .rightHand) -> Strike {
        Strike(player: 0, limb: limb, from: from, to: to, speed: 3, time: 0)
    }

    /// Vízszintes sávok fentről lefelé, egymást átfedve.
    private func sweep(_ pane: inout Pane, from top: Double = 2.2, to bottom: Double = 0.3) -> [PaneEvent] {
        let x = pane.glass.size.x / 2 + 0.2
        return stride(from: top, through: bottom, by: -0.1).flatMap { y in pane.add([move([-x, y], [x, y])], strikes: [], elapsed: Self.frame) }
    }

    /// A foltokhoz illő mozdulatok; a kész foltok eseményei.
    private func clean(_ pane: inout Pane) -> [PaneEvent] {
        var events: [PaneEvent] = []
        for stain in pane.stains where !stain.isDone {
            let c = stain.center
            switch stain.kind {
            case .web: events += pane.add([], strikes: [strike(c - [0.2, 0], c + [0.2, 0])], elapsed: Self.frame)
            case .mud, .dropping:
                for i in 0..<8 {
                    let side = i % 2 == 0 ? 0.2 : -0.2
                    events += pane.add([move(c - [side, 0], c + [side, 0])], strikes: [], elapsed: Self.frame)
                }
            case .sticker: events += peel(&pane, stain, along: stain.peel)
            }
        }
        return events
    }

    /// Megfogja a matrica sarkát `hold` mp-ig, aztán `along` irányába húzza.
    private func peel(_ pane: inout Pane, _ stain: Stain, hold: Double = 0.4, along: SIMD2<Double>, distance: Double = 0.45) -> [PaneEvent] {
        var events: [PaneEvent] = [], time = 0.0
        func step(_ from: SIMD2<Double>, _ to: SIMD2<Double>) {
            time += Self.frame
            events += pane.add([move(from, to, time: time)], strikes: [], elapsed: Self.frame)
        }
        for _ in 0..<Int((hold / Self.frame).rounded()) { step(stain.corner, stain.corner) }
        for i in 0..<15 { step(stain.corner + along * distance * Double(i) / 15, stain.corner + along * distance * Double(i + 1) / 15) }
        return events
    }

    /// Csupa hab ablak, épp a lehúzás elején.
    private func wiping(_ difficulty: FoamDifficulty = .normal) -> Pane {
        var pane = pane(difficulty)
        _ = clean(&pane)
        for y in stride(from: 2.2, through: 0.3, by: -0.05) where pane.stage == .foam {
            _ = pane.add([move([-0.9, y], [0.9, y])], strikes: [], elapsed: Self.frame)
        }
        return pane
    }

    // MARK: Szakaszok

    @Test func aFokozatokATervSzerintiek() {
        #expect(FoamDifficulty.allCases.map(\.sponge) == [0.34, 0.30, 0.26])
        #expect(FoamDifficulty.allCases.map(\.squeegee) == [0.42, 0.36, 0.30])
        #expect(FoamDifficulty.allCases.map(\.needed) == [0.85, 0.90, 0.94])
        #expect(FoamDifficulty.allCases.map(\.stains) == [2, 3, 4])
        #expect(FoamDifficulty.allCases.map { $0.time(players: 2) } == [60, 50, 40])
        #expect(FoamDifficulty.allCases.map { $0.time(players: 1) } == [80, 68, 56])
    }

    @Test(arguments: FoamDifficulty.allCases) func aSzakaszokSorbanJonnek(difficulty: FoamDifficulty) {
        var pane = pane(difficulty, window: 3)
        #expect(pane.stage == .foam && pane.stains.count == difficulty.stains && pane.cleanliness == 0)
        let stains = clean(&pane)
        #expect(stains.count { if case .stainDone = $0 { true } else { false } } == difficulty.stains)
        #expect(pane.stage == .foam)
        #expect(sweep(&pane).contains(.foamed))
        #expect(pane.stage == .wipe && pane.cleanliness >= 0.5)
        #expect(sweep(&pane).contains(.wiped(streakFree: true)))
        #expect(pane.stage == .waiting && pane.cleanliness == 1)
        pane.rinse()
        #expect(pane.stage == .rinsed && pane.cleanliness == 1 && pane.glass.wipedShare == 1)
    }

    @Test func foltNelkulNemLepTovabb() {
        var pane = pane()
        for _ in 0..<3 { _ = sweep(&pane) }
        // A pókhálót csak a suhintás viszi, ezért itt biztosan marad folt.
        #expect(pane.glass.foamedShare > 0.9 && pane.stains.contains { !$0.isDone })
        #expect(pane.stage == .foam)
    }

    @Test func aHabBefutAMaradekra() {
        let pane = wiping()
        // A 90%-nál vált, az alja még poros volt.
        #expect(pane.stage == .wipe && pane.glass.foamedShare == 1)
    }

    @Test func aLehuzoMindenholTisztit() {
        var pane = wiping()
        for x in stride(from: -0.6, through: 0.6, by: 0.3) {
            _ = pane.add([move([x, 2.3], [x, 0.2])], strikes: [], elapsed: Self.frame)
        }
        #expect(pane.glass.wipedShare == 1)
    }

    @Test func aCsikraHaromMasodpercJar() {
        // Hézagos húzások: a tiszta rész elég, de a keskeny habsávok mellett csík marad.
        func striped() -> Pane {
            var pane = wiping(.easy)
            for x in [-0.6, -0.15, 0.3, 0.75] {
                _ = pane.add([move([x, 2.3], [x, 0.2])], strikes: [], elapsed: Self.frame)
            }
            return pane
        }
        var late = striped()
        #expect(late.stage == .wipe && late.glass.wipedShare >= 0.85 && late.glass.streakShare > 0.05)
        var events: [PaneEvent] = []
        for _ in 0..<87 { events += late.add([], strikes: [], elapsed: Self.frame) }
        #expect(late.stage == .wipe && events.isEmpty)
        for _ in 0..<5 { events += late.add([], strikes: [], elapsed: Self.frame) }
        #expect(late.stage == .waiting && events == [.wiped(streakFree: false)])

        var quick = striped()
        #expect(sweep(&quick).contains(.wiped(streakFree: true)))
    }

    @Test func azOblitesRogzitiATisztasagot() {
        var pane = pane()
        _ = sweep(&pane, to: 1.3)
        let before = pane.cleanliness
        #expect(before > 0.1 && before < 0.5)
        pane.rinse()
        #expect(pane.stage == .rinsed && pane.cleanliness == before)
        #expect(pane.glass.wipedShare == 1 && pane.stains.isEmpty)
        pane.rinse()
        #expect(pane.cleanliness == before)
        #expect(sweep(&pane).isEmpty && pane.stage == .rinsed)
    }

    // MARK: Foltok

    @Test func aSarHatvanCentitKer() throws {
        var (pane, mud) = try pane(with: .mud)
        let c = mud.center
        // Egy áthaladás a 0,30 m-es szivaccsal 0,30 m érintkezés, bármilyen hosszú is a mozdulat.
        #expect(pane.add([move(c - [0.5, 0], c + [0.5, 0])], strikes: [], elapsed: Self.frame).isEmpty)
        #expect(abs(pane.stains[mud.id].progress - 0.5) < 1e-9)
        // A foltot elkerülő, a csak lelógó és a lábbal tett mozdulat nem számít.
        _ = pane.add([move(c + [-0.5, 0.2], c + [0.5, 0.2]), move(c - [0.5, 0], c + [0.5, 0], isTouching: false),
                      move(c - [0.5, 0], c + [0.5, 0], limb: .leftFoot)], strikes: [], elapsed: Self.frame)
        #expect(abs(pane.stains[mud.id].progress - 0.5) < 1e-9)
        #expect(try #require(pane.glass[c]).y == 0.5)
        #expect(pane.add([move(c - [0.5, 0], c + [0.5, 0], limb: .leftHand)], strikes: [], elapsed: Self.frame) == [.stainDone(.mud)])
        _ = pane.add([move(c - [0.5, 0], c + [0.5, 0])], strikes: [], elapsed: Self.frame)
        #expect(try #require(pane.glass[c]).y == 1)
    }

    @Test func aPottyIranyvaltastKer() throws {
        var (pane, spot) = try pane(with: .dropping)
        let c = spot.center
        // Körbe-körbe, mindig ugyanabba az irányba: hiába hosszú.
        for _ in 0..<6 { #expect(pane.add([move(c - [0.2, 0], c + [0.2, 0])], strikes: [], elapsed: Self.frame).isEmpty) }
        #expect(!pane.stains[spot.id].isDone)
        #expect(pane.add([move(c + [0.2, 0], c - [0.2, 0])], strikes: [], elapsed: Self.frame).isEmpty)
        #expect(pane.add([move(c - [0.2, 0], c + [0.2, 0])], strikes: [], elapsed: Self.frame) == [.stainDone(.dropping)])
    }

    @Test func aPottyKepkockankentIsUgyanannyi() throws {
        let (start, spot) = try pane(with: .dropping)
        /// Három húzás oda-vissza, `pieces` darabban.
        func play(_ pieces: Int) -> Double {
            var pane = start
            for side in [0.2, -0.2, 0.2] {
                let a = spot.center - [side, 0], b = spot.center + [side, 0]
                for i in 0..<pieces {
                    _ = pane.add([move(a + (b - a) * Double(i) / Double(pieces), a + (b - a) * Double(i + 1) / Double(pieces))],
                                 strikes: [], elapsed: 0.01)
                }
            }
            return pane.stains[spot.id].progress
        }
        #expect(play(1) > 0.99 && abs(play(1) - play(20)) < 1e-6)
    }

    @Test func aHalotSuhintasViszi() throws {
        var (pane, web) = try pane(with: .web)
        let c = web.center
        _ = pane.add([move(c - [0.3, 0], c + [0.3, 0])], strikes: [], elapsed: Self.frame)
        #expect(pane.add([], strikes: [strike(c - [0.2, 0], c + [0.2, 0], limb: .rightFoot)], elapsed: Self.frame).isEmpty)
        #expect(pane.add([], strikes: [strike(c + [-0.2, 0.5], c + [0.2, -0.5])], elapsed: Self.frame).isEmpty == false)
        #expect(pane.stains[web.id].isDone)
        // Másodszor már nem ér semmit.
        #expect(pane.add([], strikes: [strike(c - [0.2, 0], c + [0.2, 0])], elapsed: Self.frame).isEmpty)
    }

    @Test func aMatricaCsakAzIranybanValikLe() throws {
        let (start, sticker) = try pane(with: .sticker)
        func turned(_ degrees: Double) -> SIMD2<Double> {
            let a = degrees * .pi / 180, p = sticker.peel
            return [p.x * cos(a) - p.y * sin(a), p.x * sin(a) + p.y * cos(a)]
        }
        func result(hold: Double = 0.4, _ degrees: Double, _ distance: Double = 0.45) -> Bool {
            var pane = start
            _ = peel(&pane, sticker, hold: hold, along: turned(degrees), distance: distance)
            return pane.stains[sticker.id].isDone
        }
        #expect(abs(length(sticker.peel) - 1) < 1e-9)
        #expect(result(0) && result(40) && result(-40))
        #expect(!result(50) && !result(-50) && !result(180))
        #expect(!result(hold: 0.2, 0), "előbb meg kell fogni")
        #expect(!result(0, 0.35))
    }

    @Test func azElengedettMatricaUjrakezdodik() throws {
        var (pane, sticker) = try pane(with: .sticker)
        _ = peel(&pane, sticker, along: sticker.peel, distance: 0.3)
        #expect(pane.stains[sticker.id].progress > 0.7)
        // Rossz irányba elhúzva kicsúszik a kézből, innen hiába megy a jó irányba.
        _ = pane.add([move(sticker.corner, sticker.corner - sticker.peel * 0.3, time: 0.95)], strikes: [], elapsed: Self.frame)
        #expect(pane.stains[sticker.id].progress == 0)
        _ = pane.add([move(sticker.corner, sticker.corner + sticker.peel * 0.5, time: 1.0)], strikes: [], elapsed: Self.frame)
        #expect(!pane.stains[sticker.id].isDone)
        #expect(peel(&pane, sticker, along: sticker.peel).contains(.stainDone(.sticker)))
    }

    @Test func aMatricaMegfoghatoAlloKezzel() throws {
        // Lent a mozdulatlan kéz lelógónak számít, a matricát mégis tartja.
        var (pane, sticker) = try pane(with: .sticker)
        for i in 1...12 { _ = pane.add([move(sticker.corner, sticker.corner, time: Double(i) / 30, isTouching: false)], strikes: [], elapsed: Self.frame) }
        #expect(pane.add([move(sticker.corner, sticker.corner + sticker.peel * 0.41, time: 0.44)], strikes: [], elapsed: Self.frame)
            .contains(.stainDone(.sticker)))
    }

    @Test func aGalambPottyeUjFolt() throws {
        var pane = pane()
        let count = pane.stains.count
        pane.drop(at: [5, 5])
        let spot = try #require(pane.stains.last)
        #expect(pane.stains.count == count + 1 && spot.kind == .dropping && !spot.isDone)
        #expect(pane.stains.map(\.id) == Array(0...count))
        #expect(spot.center.x <= 0.7 - spot.radius + 1e-9 && spot.center.y <= 2.2 - spot.radius + 1e-9)
        #expect(clean(&pane).contains(.stainDone(.dropping)))
        var late = wiping()
        late.drop(at: [0, 1])
        #expect(late.stains.allSatisfy { $0.isDone }, "lehúzóval nem kell foltot dörzsölni")
    }

    // MARK: Szivacs

    @Test func aSzarazSzivacsIsHaboz() throws {
        var pane = pane()
        var events: [PaneEvent] = []
        // Az üvegen 1,4 m egy húzás; ami mellette megy el, az nem fogyaszt.
        for _ in 0..<5 { events += pane.add([move([-1, 1.2], [1, 1.2])], strikes: [], elapsed: Self.frame) }
        #expect(abs(pane.wetness - (1 - 7.0 / 8)) < 1e-6 && events.isEmpty)
        events += pane.add([move([-1, 1.2], [1, 1.2])], strikes: [], elapsed: Self.frame)
        #expect(pane.wetness == 0 && events == [.sponge(refilled: false)])
        #expect(pane.add([move([-0.05, 0.4], [0.05, 0.4])], strikes: [], elapsed: 0).isEmpty)
        #expect(abs(try #require(pane.glass[[0, 0.4]]).z - 0.4) < 0.01)
    }

    @Test func aPedalUjratolti() throws {
        var pane = pane()
        for _ in 0..<6 { _ = pane.add([move([-1, 1.2], [1, 1.2])], strikes: [], elapsed: Self.frame) }
        let share = pane.glass.foamedShare
        pane.refill()
        #expect(pane.wetness == 1)
        #expect(pane.add([], strikes: [], elapsed: 0) == [.sponge(refilled: true)])
        #expect(pane.add([], strikes: [], elapsed: 0).isEmpty)
        // A sugár habot ad, de a koszt a kéznek kell feloldania.
        #expect(try #require(pane.glass[[0.45, 0.4]]).z == 1)
        #expect(try #require(pane.glass[[-0.45, 2.1]]).z == 1)
        #expect(try #require(pane.glass[[0.6, 0.4]]).z == 0)
        #expect(pane.glass.foamedShare == share)
        // Lehúzás közben nem habozza vissza a tisztát.
        var late = wiping()
        _ = late.add([move([0, 2.3], [0, 0.2])], strikes: [], elapsed: Self.frame)
        let wiped = late.glass.wipedShare
        late.refill()
        #expect(late.glass.wipedShare == wiped)
    }

    // MARK: Láb

    @Test func aLabCsakAzAlsoSavotMossa() throws {
        var pane = pane()
        _ = pane.add([move([0.4, 0.45], [-0.4, 0.45], limb: .leftFoot), move([-0.4, 1.2], [0.4, 1.2], limb: .rightFoot),
                      move([0.6, 0.3], [0.6, 1.5], limb: .rightFoot)], strikes: [], elapsed: 0)
        #expect(try #require(pane.glass[[0, 0.45]]).y == 1)
        #expect(try #require(pane.glass[[0, 0.58]]).y == 0, "a kefe 0,24 m széles")
        #expect(try #require(pane.glass[[0, 1.2]]).y == 0)
        #expect(try #require(pane.glass[[0.6, 0.4]]).y == 1)
        #expect(try #require(pane.glass[[0.6, 0.9]]).y == 0)
        var late = wiping()
        _ = late.add([move([-0.4, 0.45], [0.4, 0.45], limb: .leftFoot), move([-0.4, 1.2], [0.4, 1.2], limb: .rightFoot)], strikes: [], elapsed: 0)
        #expect(try #require(late.glass[[0, 0.45]]).x == 0)
        #expect(try #require(late.glass[[0, 1.2]]).z > 0.9)
    }

    @Test func lathatatlanBokavalIsVegigmegy() throws {
        var pane = pane(hasFeet: false)
        #expect(clean(&pane).count == 3)
        // A kéz 0,6 m alá soha nem megy.
        #expect(sweep(&pane, to: 0.7).contains(.foamed))
        #expect(pane.wetness == 1, "pedál nélkül nem szárad ki")
        #expect(sweep(&pane, to: 0.7).contains(.wiped(streakFree: true)))
        #expect(try #require(pane.glass[[0, 0.35]]).x == 0)
    }

    // MARK: Elhelyezés

    @Test func aFoltokNemErnekOssze() {
        for seed in 0..<1000 as Range<UInt64> {
            var random = SplitMix64(seed: seed), profile = PlayerProfile()
            profile.reach = [0.6, 0.75, 0.9][Int(seed % 3)]
            let window = Int(seed % 4) + 1, players = Int(seed / 4 % 2) + 1
            let width = Pane.width(players: players, profile: profile, adapts: true)
            let stains = Stain.scatter(4, center: -1.5, width: width, window: window, profile: profile, adapts: true, using: &random)
            #expect(stains.count == 4 && stains.map(\.id) == [0, 1, 2, 3])
            for (i, a) in stains.enumerated() {
                #expect(abs(a.center.x + 1.5) <= width / 2 - a.radius + 1e-9 && (0.3 + a.radius...2.2 - a.radius + 1e-9).contains(a.center.y))
                for b in stains[..<i] { #expect(length(a.center - b.center) >= 0.35, "\(seed)") }
                if a.kind == .web { #expect(a.center.y > 1.9 && abs(a.center.x + 1.5) > width / 2 - 0.21) }
                guard a.kind == .sticker else { continue }
                let end = a.corner + a.peel * 0.4
                #expect(abs(end.x + 1.5) <= width / 2 && (0.6...2.2).contains(end.y), "\(seed): a húzás férjen az ablakra")
            }
        }
    }

    @Test func azElsoAblakbanNincsMatrica() {
        func kinds(_ window: Int) -> Set<StainKind> {
            Set((0..<20 as Range<UInt64>).flatMap { seed -> [StainKind] in
                var random = SplitMix64(seed: seed)
                return Stain.scatter(4, center: 0, width: 1.4, window: window, profile: PlayerProfile(), adapts: false, using: &random).map(\.kind)
            })
        }
        #expect(kinds(1) == [.mud, .web])
        #expect(kinds(2) == [.mud, .web, .dropping])
        #expect(kinds(3) == Set(StainKind.allCases) && kinds(4) == Set(StainKind.allCases))
    }

    @Test func ketJatekosnalAzAblakNemSzelesebb() {
        var far = PlayerProfile(), near = PlayerProfile()
        far.reach = 2
        near.reach = 0.1
        #expect(Pane.width(players: 2, profile: far, adapts: true) == 1.4)
        #expect(abs(Pane.width(players: 2, profile: near, adapts: true) - 1.4 * 0.85) < 1e-9)
        #expect(abs(Pane.width(players: 1, profile: far, adapts: true) - 2.2 * 1.1) < 1e-9)
        #expect(Pane.width(players: 1, profile: far, adapts: false) == 2.2 && Pane.width(players: 2, profile: near, adapts: false) == 1.4)
    }

    @Test func ugyanabbolAMagbolUgyanazAzAblak() {
        let a = pane(window: 4, seed: 9), b = pane(window: 4, seed: 9)
        #expect(a.stains.map(\.center) == b.stains.map(\.center) && a.stains.map(\.kind) == b.stains.map(\.kind) && a.glass.cells == b.glass.cells)
        #expect(a.stains.map(\.center) != pane(window: 4, seed: 10).stains.map(\.center))
    }

    @Test func azUvegIdejeNemFuggAKepszamtol() {
        func play(_ frames: Int, _ elapsed: Double) -> [GlassCell] {
            var pane = wiping()
            for _ in 0..<frames { _ = pane.add([], strikes: [], elapsed: elapsed) }
            return pane.glass.cells
        }
        #expect(play(30, 1.0 / 30) == play(60, 1.0 / 60))
    }
}
