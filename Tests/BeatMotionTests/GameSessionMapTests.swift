@testable import BeatCore
@testable import BeatMotion
import Foundation
import MotionKit
import QuartzCore
import Testing

@MainActor
private final class FakePlayer: MusicPlayer {
    var status = PlayerStatus.ready
    var clock = SongClock()
    var duration = 180.0
    var title: String?
    func play() { status = .playing }
    func pause() { status = .paused }
    func seek(to time: Double) {}
    func close() {}
    func jump(to time: Double) { clock.add(host: CACurrentMediaTime(), song: time, playing: true) }
}

@MainActor
struct GameSessionMapTests {
    private let folder = FileManager.default.temporaryDirectory.appending(path: "terkep-\(UUID().uuidString)")
    private let grid = BeatGrid(bpm: 120, anchors: [0], confidence: 1)
    /// Nyugodt eleje, refrén a 60. mp-től.
    private var map: SongMap {
        SongMap(duration: 180, grid: grid, sections: [SectionSpan(start: 0, section: .calm), SectionSpan(start: 60, section: .intense)],
                hits: [.init(time: 30, isLow: false, isHigh: true)], levels: Array(repeating: 0.5, count: 1800), heard: [0...180])
    }
    private var store: SongMapStore { SongMapStore(folder: folder.appending(path: "terkepek")) }

    private func session(_ song: Song, _ player: FakePlayer) -> GameSession {
        let library = Library(file: folder.appending(path: "zenetar.json"))
        let session = GameSession(song: song, player: player, camera: CameraController(), listener: nil, library: library, maps: store)
        session.skipCalibration()
        session.startPlaying()
        return session
    }
    private var song: Song { Song(title: "Próba", source: .youtube(id: "proba"), grid: grid, seed: 5) }

    @Test func keszTerkepnelAPalyaEloreIsmeriARefrent() {
        let song = song, player = FakePlayer()
        store.store(map, for: song.id)
        let session = session(song, player)
        #expect(session.isPrepared)
        #expect(session.road.speed(at: 30) < session.road.speed(at: 70), "a refrén gyorsabb, már az elején eltervezve")
        let holds = session.rounds[0].holds
        let calm = holds.count { (30..<60).contains($0.start) }, intense = holds.count { (60..<90).contains($0.start) }
        #expect(intense > calm)
        #expect(session.scene(at: CACurrentMediaTime()).players[0].holds.count == holds.count)
        // a refrén elején a hír is megjelenik, a pálya nem változik
        player.jump(to: 61)
        session.tick()
        #expect(session.rounds[0].section == .intense)
        #expect(session.rounds[0].holds.map(\.hold) == holds.map(\.hold))
    }

    @Test func elcsuszasnalEloModraValt() {
        let song = song, player = FakePlayer()
        store.store(map, for: song.id)
        let session = session(song, player)
        player.jump(to: 30)
        let shifted = BeatAnalyzer.Hearing(grid: BeatGrid(bpm: 120, anchors: [0.1], confidence: 1), clearSince: 10)
        for until in [26.0, 28] {
            session.apply(.same, known: grid, hearing: shifted, until: until)
            #expect(session.isPrepared, "egy-két eltérő mérés tévedés is lehet")
        }
        session.apply(.refined(shifted.grid), known: shifted.grid, hearing: shifted, until: 30)
        #expect(!session.isPrepared)
        let scene = session.scene(at: CACurrentMediaTime())
        #expect(abs(scene.beat - shifted.grid.beat(at: scene.songTime)) < 0.01, "a hallott ritmus szerint megy tovább")
        // a hibás térkép alapján nem gyorsul fel az út
        #expect(session.road.speed(at: 70) == session.road.speed(at: 50))
    }

    @Test func aPontosTerkepMarad() {
        let song = song, player = FakePlayer()
        store.store(map, for: song.id)
        let session = session(song, player)
        player.jump(to: 30)
        // fele tempót is hallhat az elemző, és pár ezredmásodperc eltérés rendben van
        for grid in [BeatGrid(bpm: 120, anchors: [0.02], confidence: 1), BeatGrid(bpm: 60, anchors: [0.5], confidence: 1),
                     BeatGrid(bpm: 240, anchors: [0], confidence: 1), BeatGrid(bpm: 120, anchors: [0.01], confidence: 1)] {
            session.apply(.same, known: grid, hearing: BeatAnalyzer.Hearing(grid: grid, clearSince: 5), until: 30)
        }
        #expect(session.isPrepared)
        #expect(session.song.grid == grid)
    }

    @Test func aKezzelJavitottRitmusATerkepbeIsBekerul() throws {
        let song = song, better = BeatGrid(bpm: 100, anchors: [0.3], confidence: 1)
        store.store(map, for: song.id)
        store.replaceGrid(better, for: song.id)
        let saved = try #require(store.load(song.id))
        #expect(saved.grid == better)
        #expect(saved.sections == map.sections)
    }

    @Test func terkepNelkulIsElindul() {
        let player = FakePlayer(), session = session(song, player)
        #expect(session.phase == .playing)
        #expect(!session.isPrepared)
        #expect(!session.rounds[0].holds.isEmpty)
        player.jump(to: 61)
        session.tick()
        #expect(session.rounds[0].section == .groove)
    }

    @Test func masHosszuVideonalNemHasznaljaATerkepet() {
        let song = song, player = FakePlayer()
        player.duration = 200
        store.store(map, for: song.id)
        #expect(!session(song, player).isPrepared)
    }

    @Test func eloJatekUtanMaradTerkep() throws {
        let song = song, player = FakePlayer(), session = session(song, player)
        for i in 0...1799 {
            let time = Double(i) / 10
            session.hear(loudness: 0.6, section: time < 90 ? .groove : .intense, at: time)
        }
        session.close()
        let saved = try #require(store.load(song.id))
        #expect(saved.isReady)
        #expect(saved.section(at: 40) == .groove && saved.section(at: 120) == .intense)
        // a következő játék már ebből indul
        #expect(self.session(song, FakePlayer()).isPrepared)
    }

    @Test func aHosszuAkadalyLatszikAKijelzon() throws {
        let song = song, player = FakePlayer()
        store.store(map, for: song.id)
        let session = session(song, player)
        // a pálya minden játéknál más: olyan akadály kell, amely után van egy kis szünet
        let holds = session.rounds[0].holds
        let hold = try #require(zip(holds, holds.dropFirst()).first { $0.start > 20 && $1.start > $0.start + 3.6 }?.0)
        player.jump(to: hold.start - 1)
        session.tick()
        // a korábbi akadályok kamera nélkül kimaradtnak számítanak
        #expect(session.players[0].nextHold == hold.hold.kind)
        player.jump(to: hold.start + 1)
        session.tick()
        #expect(session.players[0].nextHold == nil)
    }

    @Test func aReklamHangjaNemKerulATerkepbe() {
        let song = song, player = FakePlayer(), session = session(song, player)
        player.duration = 30
        for i in 0...299 { session.hear(loudness: 0.6, section: .groove, at: Double(i) / 10) }
        session.close()
        #expect(store.load(song.id) == nil)
    }

    @Test func azElcsuszottTerkepUjraElokeszitheto() {
        let song = song, player = FakePlayer()
        store.store(map, for: song.id)
        let session = session(song, player)
        player.jump(to: 30)
        let shifted = BeatAnalyzer.Hearing(grid: BeatGrid(bpm: 120, anchors: [0.1], confidence: 1), clearSince: 10)
        for until in [26.0, 28, 30] { session.apply(.same, known: grid, hearing: shifted, until: until) }
        for i in 300...700 { session.hear(loudness: 0.6, section: .groove, at: Double(i) / 10) }
        session.close()
        #expect(store.load(song.id)?.isReady == false)
    }

    @Test func aPergolampaNemVillodzikATerkepbol() {
        let hits = (0..<200).map { SectionFollower.Hit(time: Double($0) * 0.2, isLow: false, isHigh: true) }
        let snares = BeatLights.snares(in: hits)
        var last = 0.0, rises = 0, isRising = false
        for i in 0..<1200 {
            let time = 5 + Double(i) / 60
            let now = BeatLights.at(time: time, grid: grid, hits: snares.near(time), loudness: 1, section: .groove, isCalm: false).snare
            #expect(abs(now - last) < 0.45, "ugrás itt: \(time)")
            if now > last + 0.001 { if !isRising { rises += 1 }; isRising = true } else if now < last - 0.001 { isRising = false }
            last = now
        }
        #expect(rises <= 61, "20 mp alatt \(rises)")
    }
}
