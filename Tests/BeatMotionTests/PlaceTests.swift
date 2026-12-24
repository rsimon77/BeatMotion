import BeatCore
import Testing
@testable import BeatMotion

@Suite struct PlaceTests {
    private func tour(_ seed: UInt64, _ legs: Int = 24) -> [World] {
        (0..<legs).map { World(seed: seed, sound: .neutral, leg: $0) }
    }

    @Test func theRoadNeverStaysInTheSamePlace() {
        for seed in 1...40 as ClosedRange<UInt64> {
            let worlds = tour(seed)
            for (a, b) in zip(worlds, worlds.dropFirst()) { #expect(a.place != b.place, "\(seed)") }
            #expect(Set(worlds.prefix(12).map(\.place)).count == World.Place.allCases.count)
        }
    }

    @Test func songsStartInDifferentPlaces() {
        let firsts = Set((1...60 as ClosedRange<UInt64>).map { World(seed: $0, sound: .neutral).place })
        #expect(firsts.count >= 8)
    }

    @Test func everyNamedPlaceHasItsOwnColours() {
        let palettes = World.Place.allCases.filter { $0 != .retro }.map { World.palette(of: $0) }
        for (i, a) in palettes.enumerated() { for b in palettes[..<i] { #expect(a != b, "\(a.name)") } }
    }

    @Test(arguments: World.Place.allCases) func everyPlaceCanBeDrawnBeforeTheFirstBeat(place: World.Place) {
        let world = World(place: place, seed: 3, sound: .neutral)
        for players in 1...2 {
            var composer = NeonComposer()
            for time in stride(from: -120.0, through: 60, by: 0.4) {
                let scene = SceneState.demo(time: time, playerCount: players, seed: 3)
                #expect(!composer.compose(scene, world: world, delta: 1 / 60).isEmpty)
            }
        }
    }

    @Test func winterStaysWinter() {
        for leg in 0..<12 { #expect(World(seed: 5, sound: .neutral, isWinter: true, leg: leg).place == .retro) }
    }
}
