import Foundation
import Testing
@testable import BeatCore

@Suite struct SongMapTests {
    @Test func aReszekHataraEgyMasodpercenBelulVan() throws {
        let audio = SectionFollowerTests.song([(.calm, 15), (.groove, 15), (.drop, 15)], bpm: 128)
        let map = try #require(SongMapper.map(samples: audio, sampleRate: 22050, startTime: 0, duration: 45))
        #expect(map.sections.map(\.section) == [.calm, .groove, .intense], "\(map.sections)")
        for (span, truth) in zip(map.sections.dropFirst(), [15.0, 30]) { #expect(abs(span.start - truth) <= 1, "\(map.sections)") }
        #expect(map.isReady && map.levels.count == 450 && !map.hits.isEmpty)
        #expect(map.levels.allSatisfy { (0...1).contains($0) })
    }

    @Test func aBeszedesBevezetoUtanKezdodikATanc() throws {
        var random = SplitMix64(seed: 3)
        var audio = (0..<22050 * 12).map { _ in Float.random(in: -0.2...0.2, using: &random) }
        audio += drumLoop(beats: steadyBeats(120, offset: 0.1, duration: 30), duration: 30)
        let map = try #require(SongMapper.map(samples: audio, sampleRate: 22050, startTime: 0, duration: 42))
        #expect(map.danceStart >= 9 && map.danceStart <= 16, "\(map.danceStart)")
        let atOnce = try #require(SongMapper.map(samples: drumLoop(beats: steadyBeats(120, offset: 0.1, duration: 30), duration: 30),
                                                 sampleRate: 22050, startTime: 0, duration: 30))
        #expect(atOnce.danceStart == 0)
    }

    static let beats = steadyBeats(124, offset: 0.3, duration: 90)
    static let audio = drumLoop(beats: beats, duration: 90)

    static func part(_ from: Double, _ to: Double) -> SongMap? {
        SongMapper.map(samples: Array(audio[Int(from * 22050)..<Int(to * 22050)]), sampleRate: 22050, startTime: from, duration: 90)
    }

    @Test func aReklamUtanNemCsuszikAzUtem() throws {
        var map = try #require(Self.part(0, 35))
        map.merge(try #require(Self.part(38, 90)))
        #expect(meanPhaseError(map.grid, truth: Self.beats) < 0.03)
        // az ütemszámozás is folyamatos
        #expect(abs(map.grid.beat(at: Self.beats[170]) - map.grid.beat(at: Self.beats[10]) - 160) < 0.2)
        #expect(map.coverage > 0.95)
        #expect(map.hits.map(\.time) == map.hits.map(\.time).sorted())
    }

    @Test func aHianyzoReszPotolhato() throws {
        var map = try #require(Self.part(0, 30))
        map.merge(try #require(Self.part(60, 90)))
        #expect(!map.isReady && abs(map.coverage - 2.0 / 3) < 0.01)
        let before = map
        map.merge(try #require(Self.part(27, 63)))
        #expect(map.isReady && map.heard.count == 1)
        #expect(meanPhaseError(map.grid, truth: Self.beats) < 0.03)
        // ami megvolt, az marad
        #expect(map.hits.filter { $0.time <= 30 } == before.hits.filter { $0.time <= 30 })
        let full = map
        map.merge(before)
        #expect(map == full)
    }

    @Test func aKorabbiReszUtolagIsBeillesztheto() throws {
        var map = try #require(Self.part(40, 90))
        map.merge(try #require(Self.part(0, 42)))
        #expect(map.isReady)
        #expect(meanPhaseError(map.grid, truth: Self.beats) < 0.03)
    }

    @Test func eloJatekbolIsLeszTerkep() throws {
        var live = LiveSongMap(duration: 60)
        live.add(section: .groove, at: 0)
        live.add(section: .intense, at: 20)
        for i in 0..<30 * 60 { live.add(loudness: 0.5, at: Double(i) / 60) }
        // reklám utáni folytatás
        for i in 40 * 60..<60 * 60 { live.add(loudness: 0.8, at: Double(i) / 60) }
        live.add(hits: [.init(time: 5, isLow: true, isHigh: false), .init(time: 35, isLow: true, isHigh: false)])
        let grid = BeatGrid(bpm: 120, anchors: [0], confidence: 1)
        var map = try #require(live.map(grid: grid))
        #expect(map.heard.count == 2 && map.hits.count == 1 && map.sections.count == 2)
        #expect(map.levels[100] == 0.5 && map.levels[350] == 0 && map.levels[500] == 0.8)
        #expect(!map.isReady)
        let filled = SongMap(duration: 60, grid: grid, sections: [.init(start: 28, section: .calm)],
                             levels: .init(repeating: 1, count: 600), heard: [28...45], peak: 0.3)
        map.merge(filled)
        #expect(map.isReady && map.section(at: 25) == .intense && map.section(at: 35) == .calm && map.section(at: 50) == .intense)
        #expect(LiveSongMap(duration: 60).map(grid: grid) == nil)
    }

    @Test func kodolhatoEsVisszaolvashato() throws {
        let map = try #require(Self.part(0, 20))
        #expect(try JSONDecoder().decode(SongMap.self, from: JSONEncoder().encode(map)) == map)
    }
}
