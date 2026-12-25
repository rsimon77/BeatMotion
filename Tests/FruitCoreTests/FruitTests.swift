import BeatCore
import Foundation
import Testing
@testable import FruitCore

@Suite struct FruitTests {
    private func fruit(_ kind: FruitKind, _ move: MoveKind?, target: SIMD2<Double>, enterX: Double) -> Fruit {
        Fruit(id: 1, kind: kind, player: 0, move: move, start: 10, flight: 3, radius: 0.2, target: target, enterX: enterX)
    }

    @Test func huszFeleMozdulatVan() throws {
        #expect(MoveKind.all.count == 20 && Set(MoveKind.all.map(\.key)).count == 20)
        #expect(MoveKind.all.count { $0.limb.isFoot } == 8)
        #expect(!MoveKind.all.contains { $0.limb.isFoot && $0.zone == .high })
        let move = MoveKind(limb: .leftHand, zone: .high, side: .own)
        #expect(move.key == "leftHand.high.own" && MoveKind.all.contains(move))
        #expect(try JSONDecoder().decode(MoveKind.self, from: JSONEncoder().encode(move)) == move)
    }

    @Test func aGyumolcsFelidobenACelnalVan() {
        let apple = fruit(.apple, MoveKind(limb: .leftHand, zone: .high, side: .own), target: [-0.5, 1.9], enterX: -0.8)
        #expect(length(apple.position(at: 11.5) - [-0.5, 1.9]) < 1e-9)
        #expect(length(apple.position(at: 10) - [-0.8, -0.4]) < 1e-9)
        #expect(length(apple.position(at: 13) - [-0.2, -0.4]) < 1e-9)
        #expect(abs(apple.hittableFrom - 10.75) < 1e-9)
    }

    @Test func aDinnyeACelnalMegall() {
        let melon = fruit(.melon, MoveKind(limb: .rightFoot, zone: .low, side: .own), target: [0.5, 0.2], enterX: 3)
        #expect(melon.position(at: 10).x == 3)
        for s in [0.6, 0.7, 0.8, 0.9] { #expect(length(melon.position(at: 10 + 3 * s) - [0.5, 0.2]) < 1e-9) }
        #expect(melon.position(at: 12.9).x > 0.6 && abs(melon.position(at: 13).x - 3) < 1e-9)
        #expect(abs(melon.hittableFrom - 11.5) < 1e-9)
    }

    @Test func aPattogoKokuszCsucsaACel() {
        let coconut = fruit(.coconut, MoveKind(limb: .leftFoot, zone: .mid, side: .own), target: [-0.5, 0.5], enterX: -3)
        #expect(length(coconut.position(at: 11.8) - [-0.5, 0.5]) < 1e-9)
        let heights = (0...300).map { coconut.position(at: 10 + Double($0) / 100).y }
        #expect(abs(heights.max()! - 0.5) < 1e-3 && abs(heights.min()! - 0.2) < 1e-3)
    }

    @Test func azOriasACelnalLebeg() {
        let giant = fruit(.giant, nil, target: [0, 1.7], enterX: 0)
        for time in [10, 11.2, 13] { #expect(giant.position(at: time) == [0, 1.7]) }
        #expect(giant.hittableFrom == 10)
    }
}
