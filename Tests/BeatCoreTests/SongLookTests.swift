import BeatCore
import Foundation
import Testing

@Suite struct SongLookTests {
    private static func sample(_ time: Double, _ red: Double, _ green: Double, _ blue: Double,
                               light: Double = 0.4) -> SongLook.Sample {
        .init(time: time, red: red, green: green, blue: blue, luminance: light)
    }

    private static let grid = BeatGrid(bpm: 120, anchors: [0], confidence: 1)

    @Test func aFeketeMintakKimaradnak() throws {
        #expect(SongLook(samples: []) == nil)
        #expect(SongLook(samples: [Self.sample(0, 0, 0, 0, light: 0.01)]) == nil)
        let look = try #require(SongLook(samples: [Self.sample(0, 0, 0, 0, light: 0), Self.sample(2, 0.8, 0.2, 0.1),
                                                   Self.sample(3, 0.1, 0.1, 0.9)]))
        #expect(look.samples == [Self.sample(2, 0.8, 0.2, 0.1)], "2 másodpercenként egy minta")
    }

    @Test func azIdoszakJellemzoSzineAKozepsoErtek() throws {
        let look = try #require(SongLook(samples: [Self.sample(0, 0.2, 0.2, 0.2), Self.sample(2, 0.3, 0.2, 0.2),
                                                   Self.sample(4, 1, 1, 1, light: 1)]))
        let typical = try #require(look.typical(in: 0..<6))
        #expect(typical.red == 0.3 && typical.green == 0.2 && typical.luminance == 0.4)
        #expect(look.typical(in: 10..<20) == nil)
        #expect(look.typical(at: 100) == nil)
    }

    @Test func aNagySzinvaltasVagas() throws {
        let look = try #require(SongLook(samples: (0..<20).map { i in
            i < 10 ? Self.sample(Double(i) * 2, 0.6, 0.2, 0.1) : Self.sample(Double(i) * 2, 0.1, 0.2, 0.6)
        }))
        #expect(look.cuts == [20])
        #expect(look.typical(at: 4)?.red == 0.6)
        #expect(look.typical(at: 17)?.red == 0.1, "a hamarosan jövő képsor számít")
        #expect(look.typical(at: -6)?.red == 0.6)
    }

    @Test func aKetLookOsszefuzodik() throws {
        var map = SongMap(duration: 60, grid: Self.grid, heard: [0...20],
                          look: SongLook(samples: [Self.sample(0, 0.5, 0.1, 0.1)]))
        // hangból nincs benne új, képből igen
        map.merge(SongMap(duration: 60, grid: Self.grid, heard: [0...20],
                          look: SongLook(samples: [Self.sample(0, 0, 0, 1), Self.sample(8, 0.1, 0.5, 0.1)])))
        #expect(map.look?.samples == [Self.sample(0, 0.5, 0.1, 0.1), Self.sample(8, 0.1, 0.5, 0.1)])
        map.merge(SongMap(duration: 60, grid: Self.grid, heard: [20...40]))
        #expect(map.look?.samples.count == 2, "kép nélküli rész nem törli a meglévőt")
    }

    @Test func aRegiTerkepKepNelkulIsBetoltodik() throws {
        let old = SongMap(duration: 60, grid: Self.grid, heard: [0...20])
        let data = try JSONEncoder().encode(old)
        #expect(!String(decoding: data, as: UTF8.self).contains("\"look\""))
        let read = try JSONDecoder().decode(SongMap.self, from: data)
        #expect(read == old && read.look == nil && read.version == SongMap.currentVersion)
        var new = old
        new.look = SongLook(samples: [Self.sample(2, 0.5, 0.1, 0.1)])
        #expect(try JSONDecoder().decode(SongMap.self, from: JSONEncoder().encode(new)) == new)
    }
}
