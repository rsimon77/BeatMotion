import Testing
@testable import BeatCore

/// A profil tanulása és a belőle számolt igazítás.
@Suite struct PlayerProfileTests {
    let move = MoveKind(limb: .leftHand, zone: .high, side: .own)

    @Test func aHatarokonBelulMarad() {
        var p = PlayerProfile()
        #expect(p.reachScale == 1 && p.extraTime == 0)
        for _ in 0..<100 {
            p.blend(reach: 3)
            p.blend(reaction: 5)
            p.record(move, hit: true)
        }
        #expect(p.reachScale == 1.1 && p.extraTime == 0.6)
        #expect(p.moves[move.key]!.rate <= 1)
        for _ in 0..<100 {
            p.blend(reach: 0)
            p.blend(reaction: 0)
            p.record(move, hit: false)
        }
        #expect(p.reachScale == 0.85 && p.extraTime == 0)
        #expect(p.moves[move.key]!.rate >= 0)
    }

    @Test func aSimitasAProbakatEsAzAranytKoveti() {
        var p = PlayerProfile()
        p.record(move, hit: true)
        #expect(p.moves[move.key]!.attempts == 1)
        #expect(abs(p.moves[move.key]!.rate - 0.68) < 1e-9)
        p.blend(reach: 1.75)
        p.blend(reaction: 1.6)
        #expect(abs(p.reach - 1.05) < 1e-9)
        #expect(abs(p.reaction - 0.8) < 1e-9)
    }

    @Test func aNemVegesErteketKihagyja() {
        var p = PlayerProfile()
        for bad in [Double.nan, .infinity, -.infinity] {
            p.blend(reach: bad)
            p.blend(reaction: bad)
        }
        #expect(p == PlayerProfile())
    }
}
