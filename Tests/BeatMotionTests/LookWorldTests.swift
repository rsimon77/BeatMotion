import BeatCore
import Testing
@testable import BeatMotion

@Suite struct LookWorldTests {
    private static func video(_ red: Double, _ green: Double, _ blue: Double) -> SongLook? {
        SongLook(samples: (0..<600).map { .init(time: Double($0) * 2, red: red, green: green, blue: blue, luminance: 0.35) })
    }

    private static func scene(seed: UInt64, look: SongLook?, time: Double = 0) -> SceneState {
        var scene = SceneState(songTime: time, beat: time * 2, players: [], seed: seed)
        scene.look = look
        return scene
    }

    private static func tour(seed: UInt64, look: SongLook?, legs: Int = 24) -> [World] {
        var picker = WorldPicker()
        return (0..<legs).map { picker.world(for: scene(seed: seed, look: look, time: Double($0) * 32), leg: $0) }
    }

    @Test func kepNelkulPontosanAMostaniVilagJon() {
        for seed in 1...10 as ClosedRange<UInt64> {
            #expect(Self.tour(seed: seed, look: nil) == (0..<24).map { World(seed: seed, sound: .neutral, leg: $0) })
        }
    }

    @Test func aHelyszinvalasztasIsmetelhetoEsValtozatos() {
        let look = Self.video(0.6, 0.3, 0.15)
        for seed in 1...20 as ClosedRange<UInt64> {
            let worlds = Self.tour(seed: seed, look: look)
            #expect(worlds == Self.tour(seed: seed, look: look))
            for (a, b) in zip(worlds, worlds.dropFirst()) { #expect(a.place != b.place, "\(seed)") }
            #expect(Set(worlds.map(\.place)).count >= 6, "\(seed)")
        }
    }

    @Test func aVideoSzinehezIlloHelyszinJon() {
        func warmth(_ look: SongLook?) -> Float {
            (1...60 as ClosedRange<UInt64>).reduce(0) { sum, seed in
                let place = Self.tour(seed: seed, look: look, legs: 1)[0].place
                let p = World(place: place, seed: seed, sound: .neutral).palette
                let c = (p.skyLow + p.glow + p.sunBottom) / 3
                return sum + c.x - c.z
            }
        }
        #expect(warmth(Self.video(0.7, 0.35, 0.1)) > warmth(Self.video(0.1, 0.3, 0.7)) + 10)
    }

    @Test func szakaszonBelulNemValtozikASzin() throws {
        let warm = try #require(Self.video(0.6, 0.2, 0.1)), cold = try #require(Self.video(0.1, 0.2, 0.6))
        let look = SongLook(samples: warm.samples.filter { $0.time < 40 } + cold.samples.filter { $0.time >= 40 })
        var picker = WorldPicker()
        let first = picker.world(for: Self.scene(seed: 7, look: look, time: 2), leg: 0)
        #expect(picker.world(for: Self.scene(seed: 7, look: look, time: 60), leg: 0) == first)
    }

    @Test func azArnyalatKicsiEsSzurkeKepnelNincs() {
        let palette = World.palette(of: .moonCity)
        let grey = SongLook.Sample(time: 0, red: 0.4, green: 0.4, blue: 0.4, luminance: 0.4)
        #expect(WorldPicker.tinted(palette, towards: grey) == palette)
        let red = SongLook.Sample(time: 0, red: 0.8, green: 0.1, blue: 0.1, luminance: 0.25)
        let tinted = WorldPicker.tinted(palette, towards: red)
        #expect(tinted != palette && tinted.grid == palette.grid && tinted.silhouette == palette.silhouette)
        for change in [tinted.skyTop - palette.skyTop, tinted.glow - palette.glow] {
            #expect(max(abs(change.x), abs(change.y), abs(change.z)) < 0.25)
        }
    }

    @Test func telenMaradATel() {
        var picker = WorldPicker()
        var scene = Self.scene(seed: 5, look: Self.video(0.6, 0.2, 0.1))
        scene.isWinter = true
        #expect(picker.world(for: scene, leg: 1) == World(seed: 5, sound: .neutral, isWinter: true, leg: 1))
    }
}
