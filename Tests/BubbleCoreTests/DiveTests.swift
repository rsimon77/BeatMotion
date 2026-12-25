import BeatCore
import Testing
@testable import BubbleCore

@Suite struct LeakPoseTests {
    @Test func thereAreEnoughDifferentPoses() {
        #expect(LeakPose.waves.count == 3)
        #expect(LeakPose.waves.joined().count >= 24)
        for wave in LeakPose.waves { #expect(wave.count >= Dive.groupsPerWave + 2) }
    }

    /// A második próba mérése: a rövidebb karú játékos keze 2,13 m-ig ér fel.
    @Test func everyLeakIsWithinMeasuredReach() {
        for spot in LeakPose.waves.joined().flatMap(\.spots) {
            if spot.isFoot {
                #expect(abs(spot.x) <= 1.0 && spot.y <= 0.4)
            } else {
                #expect(spot.y - Dive.radius(.easy) < 2.13 - 0.2 && spot.y >= 0.6 && abs(spot.x) <= 1.15)
            }
        }
    }

    @Test func aBodyHasTwoHandsAndTwoFeet() {
        for pose in LeakPose.waves.joined() {
            #expect(pose.spots.count { $0.isFoot } <= 2 && pose.spots.count { !$0.isFoot } <= 2)
            #expect((1...3).contains(pose.spots.count))
        }
    }

    @Test func standingStillPlugsNothing() {
        let hands = [SIMD2(-0.58, 0.95), SIMD2(0.58, 0.95)], feet = [SIMD2(-0.27, 0.09), SIMD2(0.27, 0.09)]
        for spot in LeakPose.waves.joined().flatMap(\.spots) {
            for limb in spot.isFoot ? feet : hands { #expect(length(limb - [spot.x, spot.y]) > 0.34) }
        }
    }
}

@Suite struct StageMapTests {
    private let left = BodySpace(torso: 0.2, hipHeight: 0.4, homeX: 0.6), right = BodySpace(torso: 0.2, hipHeight: 0.4, homeX: 1.2)

    private func body(_ x: Double) -> BodyPose {
        BodyPose(time: 0, points: [.root: [x, 0.4], .neck: [x, 0.6], .leftWrist: [x - 0.2, 0.7]])
    }

    @Test func playersStandAtTheirHomes() {
        let map = StageMap(spaces: [left, right])
        #expect(map.homes[0] < 0 && map.homes[1] > 0)
        #expect(abs(map.joints(of: body(0.6), player: 0)[.root]!.x - map.homes[0]) < 1e-9)
        #expect(abs(map.joints(of: body(1.2), player: 1)[.root]!.x - map.homes[1]) < 1e-9)
    }

    @Test func singlePlayerStandsInTheMiddle() {
        let map = StageMap(spaces: [left])
        #expect(map.homes == [0])
        #expect(abs(map.joints(of: body(0.6), player: 0)[.root]!.x) < 1e-9)
    }

    /// Ha a követés felcseréli őket, vagy helyet cserélnek, a test ott marad a képernyőn, ahol valójában áll.
    @Test func swappedPlayersStayWhereTheyStand() {
        for close in [0.75, 1.2, 1.5] {
            let map = StageMap(spaces: [left, BodySpace(torso: 0.2, hipHeight: 0.4, homeX: close)])
            let real = map.limbs(of: body(0.6), player: 0)[.leftHand]!, swapped = map.limbs(of: body(0.6), player: 1)[.leftHand]!
            #expect(length(real - swapped) < 1e-9)
        }
    }

    @Test func aCsipoKozepeAJatekosHelyenVan() throws {
        let map = StageMap(spaces: [left, right])
        #expect(length(try #require(map.root(of: body(0.6), player: 0)) - [map.homes[0], 1.12]) < 1e-9)
        #expect(length(try #require(map.root(of: body(1.2), player: 1)) - [map.homes[1], 1.12]) < 1e-9)
        #expect(map.root(of: BodyPose(time: 0, points: [:]), player: 0) == nil)
    }

    @Test func handsKeepTheirRealDistanceFromTheBody() {
        let map = StageMap(spaces: [left, right]), joints = map.joints(of: body(0.6), player: 0)
        #expect(abs(joints[.leftWrist]!.x - joints[.root]!.x + 0.2 * 0.72 / 0.2) < 1e-9)
    }
}

@Suite struct DiveTests {
    private static let step = 1.0 / 30

    private struct Diver {
        var space: BodySpace
        var limbs: [Limb: SIMD2<Double>] = [:]
        var hidden: Set<Joint> = []

        /// A `limbs` pontjai a játékos saját figurájának világában.
        func pose(_ time: Double) -> BodyPose {
            var points: [Joint: SIMD2<Double>] = [:]
            for (joint, p) in NeonFigure.neutral.joints { points[joint] = space.image(SIMD2(Double(p.x), Double(p.y))) }
            points[.leftElbow] = nil
            points[.rightElbow] = nil
            for (limb, p) in limbs { points[limb.joint] = space.image(p) }
            for joint in hidden { points[joint] = nil }
            return BodyPose(time: time, points: points)
        }
    }

    private struct Game {
        var divers: [Diver]
        var dive: Dive
        var time = 0.0

        init(players: Int = 1, difficulty: DiveDifficulty = .easy, legs: Bool = true, seed: UInt64 = 1) {
            divers = (0..<players).map { Diver(space: BodySpace(torso: 0.24, hipHeight: 0.45, homeX: 0.5 + Double($0) * 0.8)) }
            dive = Dive(map: StageMap(spaces: divers.map(\.space)), difficulty: difficulty,
                        hasLegs: divers.map { _ in legs }, start: 0, seed: seed)
        }

        mutating func tick(present: [Bool]? = nil) {
            time += step
            dive.add(divers.indices.map { present?[$0] == false ? nil : divers[$0].pose(time) }, time: time)
        }

        /// A játékos a saját lékeire teszi a kezét-lábát.
        mutating func reach(_ i: Int) {
            divers[i].limbs = [:]
            var hands: [Limb] = [.leftHand, .rightHand], feet: [Limb] = [.leftFoot, .rightFoot]
            for leak in dive.leaks where leak.player == i {
                guard let limb = leak.isFoot ? feet.popLast() : hands.popLast() else { continue }
                divers[i].limbs[limb] = leak.center - [dive.map.homes[i], 0]
            }
        }

        mutating func run(_ seconds: Double = 200, _ move: (inout Game) -> Void) {
            for _ in 0..<Int(seconds / step) where !dive.isFinished { move(&self); tick() }
        }

        /// Az első nyitott lékig áll.
        mutating func waitForLeak() { while dive.leaks.isEmpty { tick() } }
    }

    @Test func goodDiverSealsEverythingAndGetsGold() {
        for difficulty in DiveDifficulty.allCases {
            var game = Game(difficulty: difficulty)
            game.run { $0.reach(0) }
            #expect(game.dive.isFinished)
            #expect(game.dive.missed == 0 && game.dive.sealed >= 3 * Dive.groupsPerWave)
            #expect(game.dive.stars == 3)
            #expect(game.dive.score > game.dive.sealed * 100)
        }
    }

    @Test func idleDiversAreFloodedAndLoseTogether() {
        for players in 1...2 {
            for difficulty in DiveDifficulty.allCases {
                var game = Game(players: players, difficulty: difficulty)
                game.run { _ in }
                #expect(game.dive.isFinished && game.dive.isLost && game.dive.stars == 0 && game.dive.water == 1)
                #expect(game.time > 18, "az első néhány hiba még nem a vége: \(game.time)")
            }
        }
    }

    @Test func aMissedLeakLetsTheWaterRushIn() {
        var game = Game()
        while game.dive.missed == 0 { game.tick() }
        #expect(game.dive.floods.count == game.dive.missed)
        let before = game.dive.water, missed = game.dive.missed
        for _ in 0..<30 { game.tick() }
        #expect(game.dive.water - before > 0.06 * Double(missed))
        #expect(!game.dive.isLost)
    }

    /// Aki a lékek nagyobb részét betömi, az végigjut.
    @Test func mostlyGoodDiverSurvives() {
        for difficulty in DiveDifficulty.allCases {
            for seed in 1...10 as ClosedRange<UInt64> {
                var game = Game(difficulty: difficulty, seed: seed)
                game.run { if ($0.dive.leaks.first?.group ?? 0) / 10 % 4 == 3 { $0.divers[0].limbs = [:] } else { $0.reach(0) } }
                #expect(!game.dive.isLost, "\(difficulty), \(seed)")
            }
        }
    }

    /// Kezdőknél egy ügyes játékos elviszi a hátán a másikat.
    @Test func aGoodPartnerSavesTheDive() {
        var game = Game(players: 2)
        game.run { $0.reach(0) }
        #expect(game.dive.isFinished && !game.dive.isLost && game.dive.missed > 0)
    }

    // MARK: Állatok és meglepetések

    @Test func bigAnimalsRamTheDomeTwicePerDive() {
        for seed in 1...10 as ClosedRange<UInt64> {
            var game = Game(players: Int(seed % 2) + 1, seed: seed), waves: [Int] = [], animals: Set<Dive.Animal> = [], last = -1
            game.run {
                for i in $0.divers.indices { $0.reach(i) }
                guard let attack = $0.dive.attack else { return }
                if attack.id != last { waves.append($0.dive.wave); animals.insert(attack.animal); last = attack.id }
                // Előbb látszik az állat, csak az ütközéskor reped meg az üveg.
                let isCracked = $0.dive.leaks.contains { $0.kind == .impact }
                if $0.time < attack.hitsAt { #expect(!isCracked) }
            }
            #expect(waves == [1, 2] && animals.count == 2)
            #expect(game.dive.missed == 0)
        }
    }

    @Test func theImpactCrackNeedsALongerHoldAndLetsMoreWaterIn() {
        var game = Game()
        while !game.dive.leaks.contains(where: { $0.kind == .impact }) { game.reach(0); game.tick() }
        let crack = game.dive.leaks.first { $0.kind == .impact }!, sealed = game.dive.sealed
        #expect(crack.radius > game.dive.radius && crack.limit > game.dive.difficulty.groupTime && !crack.isFoot)
        #expect(length(crack.center - [game.dive.map.homes[0], 1.5]) < 1.3, "elérhető")
        let other = game
        game.divers[0].limbs = [.leftHand: crack.center - [game.dive.map.homes[0], 0]]
        for _ in 0..<24 { game.tick() }
        #expect(game.dive.leaks.contains { $0.id == crack.id })
        for _ in 0..<15 { game.tick() }
        #expect(!game.dive.leaks.contains { $0.id == crack.id } && game.dive.sealed > sealed)
        // Ha nem tömi be, az nagyobb betörés, mint egy sima léknél.
        game = other
        game.divers[0].limbs = [:]
        while game.dive.leaks.contains(where: { $0.id == crack.id }) { game.tick() }
        #expect(game.dive.floods.contains { $0.leak.id == crack.id })
    }

    @Test func noNewGroupOpensWhileTheImpactCrackIsOpen() {
        var game = Game(), known: Set<Int> = []
        game.run {
            $0.divers[0].limbs = [:]
            if !$0.dive.leaks.contains(where: { $0.kind == .impact }) { $0.reach(0) }
            let ids = Set($0.dive.leaks.filter { $0.kind == .crack }.map(\.id))
            if $0.dive.leaks.contains(where: { $0.kind == .impact && $0.openedAt < $0.seenAt }) { #expect(ids.isSubset(of: known)) }
            known.formUnion(ids)
        }
        #expect(game.dive.missed >= 2, "mindkét ütésnyom kimaradt")
    }

    @Test func touchingASurpriseIsWorth200AndMissingItCostsNothing() {
        func play(touching: Bool) -> (seen: Int, dive: Dive) {
            var game = Game(), seen: Set<Int> = []
            game.run {
                $0.reach(0)
                for leak in $0.dive.leaks {
                    guard case .surprise = leak.kind else { continue }
                    seen.insert(leak.id)
                    if touching { $0.divers[0].limbs[.leftHand] = leak.center - [$0.dive.map.homes[0], 0] }
                    else { $0.divers[0].limbs = $0.divers[0].limbs.filter { length($0.value - leak.center) > 0.01 } }
                }
            }
            return (seen.count, game.dive)
        }
        let caught = play(touching: true), left = play(touching: false)
        #expect(caught.seen == 2 && caught.dive.surprises == 2)
        #expect(caught.dive.seals.allSatisfy { $0.points >= 100 })
        #expect(left.seen == 2 && left.dive.missed == 0 && !left.dive.isLost)
    }

    @Test func sealingNeedsHolding() {
        var game = Game()
        game.waitForLeak()
        let leak = game.dive.leaks[0]
        game.reach(0)
        for _ in 0..<15 { game.tick() }
        #expect(game.dive.sealed == 0 && game.dive.leaks[0].progress > 0.7 && game.dive.leaks[0].id == leak.id)
        for _ in 0..<5 { game.tick() }
        #expect(game.dive.sealed >= 1)
    }

    @Test func lettingGoLosesProgressButADropoutDoesNot() {
        var game = Game()
        game.waitForLeak()
        game.reach(0)
        for _ in 0..<12 { game.tick() }
        let reached = game.dive.leaks[0].progress
        // A kamera 0,4 mp-ig nem látja a kezeit.
        game.divers[0].hidden = [.leftWrist, .rightWrist]
        for _ in 0..<12 { game.tick() }
        #expect(abs(game.dive.leaks[0].progress - reached) < 1e-9)
        game.divers[0].hidden = []
        game.divers[0].limbs = [:]
        for _ in 0..<12 { game.tick() }
        #expect(game.dive.leaks[0].progress < reached - 0.3)
    }

    @Test func nextGroupComesQuickly() {
        var game = Game(), gap = 0.0, longest = 0.0
        game.run {
            $0.reach(0)
            gap = $0.dive.leaks.isEmpty && $0.dive.isWaveRunning ? gap + Self.step : 0
            longest = max(longest, gap)
        }
        #expect(longest <= 0.5 + 2 * Self.step)
    }

    @Test func posesDoNotRepeatWithinAWave() {
        for seed in 1...10 as ClosedRange<UInt64> {
            var game = Game(seed: seed), seen: [Int: Set<[SIMD2<Double>]>] = [:], groups: [Int: Int] = [:], last = -1
            game.run {
                $0.reach(0)
                if let leak = $0.dive.leaks.last(where: { $0.kind == .crack }), leak.group != last {
                    last = leak.group
                    seen[$0.dive.wave, default: []].insert($0.dive.leaks.filter { $0.group == leak.group }.map(\.center))
                    groups[$0.dive.wave, default: 0] += 1
                }
            }
            for wave in 0..<3 { #expect(seen[wave]?.count == groups[wave] && groups[wave] == Dive.groupsPerWave) }
        }
    }

    @Test func partnerCanSealAnyLeak() {
        var game = Game(players: 2)
        while !game.dive.leaks.contains(where: { $0.player == 0 && !$0.isFoot }) { game.tick() }
        let leak = game.dive.leaks.first { $0.player == 0 && !$0.isFoot }!
        // A másik játékos átlép, és ő teszi rá a kezét: a kinyúlás a testétől számít.
        game.divers[1].limbs = [.leftHand: leak.center - [game.dive.map.homes[1], 0]]
        for _ in 0..<22 { game.tick() }
        #expect(game.dive.sealed >= 1)
    }

    @Test func atMostFiveLeaksAndTwoPlayersBothPlay() {
        for seed in 1...10 as ClosedRange<UInt64> {
            var game = Game(players: 2, difficulty: .hard, seed: seed), most = 0, owners: Set<Int> = []
            game.run {
                $0.reach(0)
                most = max(most, $0.dive.leaks.count { $0.kind == .crack })
                owners.formUnion($0.dive.leaks.map(\.player))
            }
            #expect(most <= 5)
            #expect(owners == [0, 1])
        }
    }

    @Test func leaksOfTwoPlayersDoNotOverlap() {
        var overlaps = 0, frames = 0
        for seed in 1...10 as ClosedRange<UInt64> {
            var game = Game(players: 2, seed: seed)
            game.run {
                $0.reach(0); $0.reach(1)
                let leaks = $0.dive.leaks.filter { $0.kind == .crack }
                for a in leaks { for b in leaks where a.id < b.id && a.player != b.player {
                    frames += 1
                    if length(a.center - b.center) < Dive.radius(.easy) * 2 { overlaps += 1 }
                } }
            }
        }
        #expect(frames > 100 && Double(overlaps) < Double(frames) * 0.02)
    }

    @Test func withoutLegsOnlyHandLeaksCome() {
        var game = Game(legs: false), feet = 0
        game.run { $0.reach(0); feet += $0.dive.leaks.count { $0.isFoot } }
        #expect(feet == 0 && game.dive.sealed > 15)
    }

    @Test func leavingIsNotPunished() {
        var game = Game()
        for _ in 0..<Int(120 / Self.step) where !game.dive.isFinished { game.tick(present: [game.time < 3]) }
        #expect(game.dive.isFinished)
        #expect(game.dive.missed == 0 && !game.dive.isLost)
    }

    @Test func fasterSealingScoresMore() {
        func score(waiting: Double) -> Int {
            var game = Game(), opened = 0.0, group = -1
            game.run {
                if let leak = $0.dive.leaks.first, leak.group != group { group = leak.group; opened = $0.time }
                if $0.time - opened >= waiting { $0.reach(0) } else { $0.divers[0].limbs = [:] }
            }
            return game.dive.score
        }
        #expect(score(waiting: 0) > score(waiting: 1))
    }

    @Test func waterRisesWithOpenLeaksAndFallsAfterSealing() {
        var game = Game()
        game.run(12) { _ in }
        let high = game.dive.water
        #expect(high > 0.1)
        game.run(12) { $0.reach(0) }
        #expect(game.dive.water < high)
    }
}

private extension StageMap {
    /// Az ízületek ugyanúgy kerülnek a színpadra, mint a körvonal pontjai.
    func joints(of pose: BodyPose, player: Int) -> [Joint: SIMD2<Double>] {
        let keys = Array(pose.points.keys)
        let placed = outline(Outline(loops: [keys.map { pose[$0]! }]), of: pose, player: player)
        return Dictionary(uniqueKeysWithValues: zip(keys, placed.loops[0]))
    }
}
