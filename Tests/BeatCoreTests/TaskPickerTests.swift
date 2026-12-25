import Testing
@testable import BeatCore

/// A feladatválasztó súlyai és sorsolása.
@Suite struct TaskPickerTests {
    let move = MoveKind(limb: .rightHand, zone: .mid, side: .cross)

    func profile(rate: Double, attempts: Int = 5) -> PlayerProfile {
        var p = PlayerProfile()
        p.moves[move.key] = MoveStats(attempts: attempts, rate: rate)
        return p
    }

    func picks(_ count: Int, from moves: [MoveKind], seed: UInt64, profile: PlayerProfile = PlayerProfile()) -> [MoveKind] {
        var picker = TaskPicker(adapts: true)
        var random = SplitMix64(seed: seed)
        return (0..<count).map { _ in picker.pick(from: moves, profile: profile, using: &random) }
    }

    @Test func aMajdnemMenoMozdulatKapjaALegnagyobbSulyt() {
        let picker = TaskPicker(adapts: true)
        #expect(abs(picker.weight(move, in: profile(rate: 0.6)) - 2.0) < 1e-9)
        #expect(abs(picker.weight(move, in: profile(rate: 0.8)) - 1.3) < 1e-9)
    }

    @Test func aBiztosanMenoRitkabb() {
        let picker = TaskPicker(adapts: true)
        #expect(abs(picker.weight(move, in: profile(rate: 1)) - 0.6) < 1e-9)
        #expect(abs(picker.weight(move, in: profile(rate: 0)) - 0.6) < 1e-9)
    }

    @Test func azIsmeretlenEgyetEr() {
        let picker = TaskPicker(adapts: true)
        #expect(picker.weight(move, in: PlayerProfile()) == 1)
        #expect(picker.weight(move, in: profile(rate: 0.6, attempts: 4)) == 1)
    }

    @Test func haromszorNemJonUgyanaz() {
        let drawn = picks(1000, from: Array(MoveKind.all.prefix(2)), seed: 1)
        #expect((2..<drawn.count).allSatisfy { !(drawn[$0] == drawn[$0 - 1] && drawn[$0] == drawn[$0 - 2]) })
        #expect(picks(5, from: [move], seed: 1) == Array(repeating: move, count: 5))
    }

    @Test func kikapcsolvaMindenEgyforma() {
        let picker = TaskPicker(adapts: false)
        #expect([0.0, 0.6, 1.0].allSatisfy { picker.weight(move, in: profile(rate: $0)) == 1 })
    }

    @Test func ugyanabbolAMagbolUgyanaz() {
        #expect(picks(50, from: MoveKind.all, seed: 7) == picks(50, from: MoveKind.all, seed: 7))
        #expect(picks(50, from: MoveKind.all, seed: 7) != picks(50, from: MoveKind.all, seed: 8))
    }

    @Test func aNagyobbSulyGyakrabbanJon() {
        let other = MoveKind.all[0]
        let drawn = picks(3000, from: [other, MoveKind.all[1], move], seed: 3, profile: profile(rate: 0.6))
        #expect(drawn.filter { $0 == move }.count > drawn.filter { $0 == other }.count + 200)
    }
}
