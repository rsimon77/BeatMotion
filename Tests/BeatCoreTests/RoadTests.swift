import Testing
@testable import BeatCore

@Suite struct RoadTests {
    private var changing: Road {
        var road = Road(origin: 3)
        road.change(to: .intense, at: 20)
        road.change(to: .calm, at: 40)
        // félbeszakított váltás
        road.change(to: .intense, at: 41)
        return road
    }

    @Test func aSebessegReszenkentMasEsSimaAValtas() {
        let road = changing
        #expect(road.speed(at: 10) == 26 && road.speed(at: 30) == 32 && road.speed(at: 60) == 32)
        for i in 0..<(70 * 120) {
            let t = Double(i) / 120
            #expect(abs(road.speed(at: t + 1.0 / 120) - road.speed(at: t)) <= 0.15)
        }
        #expect(Road(difficulty: .kids).speed(at: 0) == 26 * 0.85)
    }

    @Test func aMegtettUtASebessegOsszege() {
        let road = changing
        var sum = 0.0
        for i in 0..<60_000 { sum += road.speed(at: 3 + (Double(i) + 0.5) / 1000) / 1000 }
        #expect(abs(road.travel(at: 63) - sum) < 0.01)
        #expect(road.travel(at: 3) == 0)
    }

    @Test func aValtasElottiUtNemValtozik() {
        let before = Road(origin: 3), after = changing
        for t in stride(from: 0.0, through: 20, by: 0.5) { #expect(abs(before.travel(at: t) - after.travel(at: t)) < 1e-9) }
    }

    @Test func mozgasCsokkentesnelAllando() {
        var road = Road(isCalm: true)
        road.change(to: .intense, at: 5)
        #expect(road.speed(at: 4) == 20 && road.speed(at: 30) == 20)
    }
}
