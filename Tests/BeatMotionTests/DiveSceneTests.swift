import BeatCore
import BubbleCore
@testable import BubbleDiver
import CoreGraphics
import Testing

/// Az új szabályok rajza: a valódi merülést egy bábu viszi a kívánt állásig.
@MainActor
struct DiveSceneTests {
    private func scene(_ game: Dive) -> DiveScene { DiveScene(game, poses: [], outlines: [], name: { _ in nil }) }

    /// Aki mindent betöm, csak a meglepetést hagyja.
    private func game(_ players: Int = 2, seed: UInt64 = 11, difficulty: DiveDifficulty = .easy,
                      touches: (Dive, Dive.Leak) -> Bool = { _, leak in leak.kind == .crack || leak.kind == .impact },
                      until: (Dive) -> Bool) -> Dive {
        BubbleSnapshots.dive(players, difficulty, seed: seed, touches: touches, until: until)
    }

    @Test func aLekSajatMeretetEsIdejetKapja() throws {
        let game = game { $0.leaks.contains { $0.kind == .impact } }
        let leak = try #require(game.leaks.first { $0.kind == .impact })
        let target = try #require(scene(game).targets.first { $0.id == leak.id })
        #expect(target.kind == .impact && target.radius == leak.radius && target.limit == leak.limit)
        #expect(target.radius > game.radius && target.limit > game.difficulty.groupTime)
    }

    @Test(arguments: Dive.Creature.allCases) func aMeglepetesFajtajaAtjon(creature: Dive.Creature) throws {
        let seed = try #require(BubbleSnapshots.seed(for: creature))
        let game = game(seed: seed) { $0.leaks.contains { $0.kind == .surprise(creature) } }
        #expect(scene(game).targets.contains { $0.kind == .surprise(creature) })
    }

    @Test func aBetoroVizEsAKoraMegjelenik() throws {
        let game = game(touches: { _, _ in false }) { !$0.floods.isEmpty }
        let flood = try #require(game.floods.first), drawn = try #require(scene(game).floods.first)
        #expect(drawn.center == flood.leak.center && drawn.radius == flood.leak.radius)
        #expect(drawn.age == game.now - flood.time)
        #expect(scene(game).water == game.water)
    }

    @Test func aKozeledoAllatHelyeJelolveVanAmigNemUt() throws {
        let coming = game { game in game.attack.map { game.now > $0.startedAt + 2 } ?? false }
        let attack = try #require(coming.attack), mark = try #require(scene(coming).approach)
        #expect(mark.spot == attack.spot && mark.progress > 0.4 && mark.progress < 0.6)
        #expect(scene(coming).hitAge == nil)
        let hit = game { game in game.attack.map { game.now > $0.hitsAt + 0.1 } ?? false }
        #expect(scene(hit).approach == nil)
        #expect(try #require(scene(hit).hitAge) < 0.2)
    }

    @Test func aVizszintAPadlotolAKupolaTetejeigEmelkedik() {
        let levels = stride(from: 0.0, through: 1, by: 0.05).map { DiveScene.surfaceY(water: $0, height: 1000) }
        #expect(zip(levels, levels.dropFirst()).allSatisfy { $0 > $1 })
        #expect(levels.first! > 900 && levels.last! < 80)
        #expect(DiveScene.surfaceY(water: 2, height: 1000) == levels.last!)
    }

    @Test func aVizsugarFelfutEsElhal() {
        #expect(DiveScene.floodStrength(age: -0.1) == 0 && DiveScene.floodStrength(age: Dive.floodTime) == 0)
        #expect(DiveScene.floodStrength(age: 0.3) > 0.9)
        #expect(DiveScene.floodStrength(age: 1.2) > DiveScene.floodStrength(age: 1.9))
    }

    @Test func aRazkodasRovidEsCsokkentettMozgasnalNincs() {
        #expect(DiveScene.shake(age: 0.03, height: 1080, reduceMotion: false) != .zero)
        #expect(DiveScene.shake(age: 0.03, height: 1080, reduceMotion: true) == .zero)
        #expect(DiveScene.shake(age: 0.5, height: 1080, reduceMotion: false) == .zero)
        #expect(DiveScene.shake(age: nil, height: 1080, reduceMotion: false) == .zero)
    }

    @Test func aFeliratAzEsemenytKoveti() {
        func banner(_ animal: Dive.Animal? = nil, impact: Bool = false, water: Double = 0, players: Int = 2) -> String? {
            DiveBanner(approaching: animal, isImpactOpen: impact, water: water, players: players).map { "\($0.title) \($0.detail ?? "")" }
        }
        #expect(banner() == nil && banner(water: 0.7) == nil)
        #expect(banner(.whale) == "Vigyázzatok, jön egy bálna!")
        #expect(banner(.fish, players: 1) == "Vigyázz, jön egy óriáshal!")
        #expect(banner(.turtle, players: 1) == "Vigyázz, jön egy teknős!")
        #expect(banner(.manta) == "Vigyázzatok, jön egy rája!")
        #expect(banner(.manta, impact: true, water: 0.9) == "Megrepedt az üveg! Tömjétek be!")
        #expect(banner(impact: true, players: 1) == "Megrepedt az üveg! Tömd be!")
        #expect(banner(water: 0.71) == "Sok a víz! Tömjétek be gyorsan!")
        #expect(banner(water: 0.71, players: 1) == "Sok a víz! Tömd be gyorsan!")
    }

    @Test func elontesUtanNincsFeliratEsHullamsem() {
        let game = game(difficulty: .hard, touches: { _, _ in false }) { $0.isLost }
        #expect(game.isLost && !game.isFinished)
        #expect(DiveBanner(game) == nil && scene(game).approach == nil && scene(game).water == 1)
    }

    @Test func aVeresegSzovegeAJatekosokSzamahozIgazodik() {
        let two = DiveResultText(isLost: true, stars: 0, players: 2), one = DiveResultText(isLost: true, stars: 0, players: 1)
        #expect(two.title == "Elöntött a víz!" && two.line == "Ezt most mindketten elvesztettétek. Próbáljátok újra!")
        #expect(one.line == "Ezt most elvesztetted. Próbáld újra!")
        #expect(DiveResultText(isLost: false, stars: 3, players: 2).title == "Hibátlan búvármunka!")
        #expect(DiveResultText(isLost: false, stars: 1, players: 2).line == nil)
    }
}
