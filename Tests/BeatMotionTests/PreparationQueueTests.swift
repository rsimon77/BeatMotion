import BeatCore
import Foundation
import Testing
@testable import BeatMotion

/// Lejátszó és hang nélküli előkészítő: a teszt dönti el, mikor és hogyan ér véget egy zene.
@MainActor private final class FakePreparer: SongPreparing {
    var state = SongPreparer.State.idle
    var player: YouTubePlayer? { nil }
    var map: SongMap?
    var title: String?
    var duration = 0.0
    private(set) var started: [String] = []
    private var continuation: CheckedContinuation<Void, Never>?

    func prepare(song: Song, player: YouTubePlayer?) {
        started.append(song.title)
        state = .waiting
        title = nil
    }

    func wait() async { await withCheckedContinuation { continuation = $0 } }

    func cancel() {
        guard continuation != nil else { return }
        end(.cancelled)
    }

    func end(_ state: SongPreparer.State) {
        self.state = state
        continuation?.resume()
        continuation = nil
    }

    var isRunning: Bool { continuation != nil }
}

@MainActor @Suite struct PreparationQueueTests {
    private let folder = FileManager.default.temporaryDirectory.appending(path: "sor-\(UUID().uuidString)")
    private let fake = FakePreparer()

    private func app() -> AppModel {
        AppModel(library: Library(file: folder.appending(path: "zenetar.json")), defaults: nil, preparer: fake)
    }

    private func song(_ app: AppModel, _ title: String, start: Double? = nil) -> Song {
        var song = app.library.song(for: .youtube(id: title), title: title)
        song.start = start
        app.library.store(song)
        return song
    }

    private func until(_ condition: () -> Bool) async {
        for _ in 0..<10_000 where !condition() { await Task.yield() }
        #expect(condition())
    }

    private static func map(heard: Double, danceStart: Double = 12) -> SongMap {
        SongMap(duration: 100, grid: BeatGrid(bpm: 128, anchors: [0], confidence: 0.9), heard: [0...heard],
                sound: SoundProfile(energy: 1, bass: 1, brightness: 1, punch: 1), danceStart: danceStart)
    }

    @Test func sorbanHaladEsAHibasUtanJonAKovetkezo() async {
        defer { try? FileManager.default.removeItem(at: folder) }
        let app = app(), queue = app.preparation
        let songs = ["a", "b", "c"].map { song(app, $0) }
        queue.add(songs)
        queue.add([songs[0]])
        await until { fake.isRunning }
        #expect(queue.current == songs[0].id && queue.waiting == [songs[1].id, songs[2].id])
        fake.end(.failed("hiba"))
        await until { fake.started.count == 2 && fake.isRunning }
        #expect(queue.failures[songs[0].id] == "hiba")
        fake.end(.partial)
        await until { fake.started.count == 3 && fake.isRunning }
        fake.end(.done)
        await queue.wait()
        #expect(fake.started == ["a", "b", "c"] && !queue.isBusy)
        #expect(queue.results.map(\.outcome) == [.failed("hiba"), .partial, .done])
    }

    @Test func aKihagyasAKovetkezovelFolytatjaAMegszakitasMegall() async {
        defer { try? FileManager.default.removeItem(at: folder) }
        let app = app(), queue = app.preparation
        let songs = ["a", "b", "c"].map { song(app, $0) }
        app.prepare(songs)
        guard case .mapping = app.screen else { return #expect(Bool(false), "nem az előkészítés látszik") }
        await until { fake.isRunning }
        queue.skip()
        await until { fake.started.count == 2 && fake.isRunning }
        // a megszakítás előtt elkészült rész megmarad
        queue.store.store(Self.map(heard: 50), for: songs[1].id)
        app.goHome()
        await queue.wait()
        #expect(fake.started == ["a", "b"] && !queue.isBusy && queue.results.isEmpty)
        #expect(queue.status(of: songs[1].id) == .partial)
        #expect(queue.store.load(songs[1].id) != nil)
        // megszakítás után újra indítható
        queue.add([songs[2]])
        await until { fake.started.count == 3 && fake.isRunning }
        fake.end(.done)
        await queue.wait()
    }

    @Test func aKeszTerkepAdataiAZeneheZKerulnekASorrendMarad() async throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        let app = app(), queue = app.preparation
        let own = song(app, "sajat", start: 30), new = song(app, "uj")
        let order = app.library.songs.map(\.id)
        queue.add([own, new])
        for id in [own.id, new.id] {
            await until { fake.isRunning && queue.current == id }
            queue.store.store(Self.map(heard: 100), for: id)
            fake.title = "Videó címe"
            fake.end(.done)
        }
        await queue.wait()
        #expect(app.library.songs.map(\.id) == order)
        let saved = Library(file: app.library.file).songs
        let first = try #require(saved.first { $0.id == own.id }), second = try #require(saved.first { $0.id == new.id })
        #expect(first.start == 30 && second.start == 12)
        #expect(second.grid?.bpm == 128 && second.sound?.bass == 1 && second.title == "Videó címe")
        #expect(queue.status(of: new.id) == .ready)
    }

    @Test func aKezzelJavitottRitmusMegmarad() async {
        defer { try? FileManager.default.removeItem(at: folder) }
        let app = app(), queue = app.preparation
        // azonos tempó, elcsúsztatott ütem; illetve régi, jelöletlen, felezett tempó
        var fixed = song(app, "a"), old = song(app, "b")
        fixed.grid = BeatGrid(bpm: 128, anchors: [0.2], confidence: 0.9)
        fixed.isRhythmFixed = true
        old.grid = BeatGrid(bpm: 64, anchors: [0], confidence: 0.9)
        for song in [fixed, old] { app.library.update(song) }
        queue.add([fixed, old])
        for song in [fixed, old] {
            await until { fake.isRunning && queue.current == song.id }
            queue.store.store(Self.map(heard: 100), for: song.id)
            fake.end(.done)
        }
        await queue.wait()
        for song in [fixed, old] {
            #expect(app.library.songs.first { $0.id == song.id }?.grid == song.grid)
            #expect(queue.store.load(song.id)?.grid == song.grid)
        }
    }

    @Test func aTorolZeneTerkepeIsEltunik() async {
        defer { try? FileManager.default.removeItem(at: folder) }
        let app = app(), queue = app.preparation
        let a = song(app, "a"), b = song(app, "b"), c = song(app, "c")
        queue.store.store(Self.map(heard: 100), for: c.id)
        queue.refresh()
        queue.add([a, b])
        await until { fake.isRunning }
        app.remove(c)
        #expect(queue.store.load(c.id) == nil && queue.status(of: c.id) == .none)
        // a most készülő törlése a következőre lép
        app.remove(a)
        await until { fake.started == ["a", "b"] && fake.isRunning }
        #expect(app.library.songs.map(\.id) == [b.id] && queue.results.isEmpty)
        app.remove(b)
        await queue.wait()
    }

    @Test func aKamerapobaCsakAKezdolaprolIndul() {
        defer { try? FileManager.default.removeItem(at: folder) }
        let app = app()
        app.chooseGame()
        app.handTrial()
        guard case .chooser = app.screen else { return #expect(Bool(false), "máshonnan is elindult") }
        app.goHome()
        app.handTrial()
        guard case .handTrial = app.screen else { return #expect(Bool(false), "nem indult el") }
    }

    @Test func aRegiZenetarOlvashatoMarad() throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let file = folder.appending(path: "zenetar.json")
        let old = """
        {"songs":[{"id":"6F9619FF-8B86-D011-B42D-00C04FC964FF","title":"Régi dal","source":{"youtube":{"id":"aaaaaaaaaaa"}},\
        "seed":5,"best":{"1":100},"lastPlayed":700000000}],"settings":{}}
        """
        try Data(old.utf8).write(to: file)
        let library = Library(file: file)
        #expect(library.songs.map(\.title) == ["Régi dal"])
        #expect(library.songs.first?.best["1"] == 100)
    }

    @Test func aKepprobaKapcsoloEsAzItelet() {
        #expect(Command(["BeatMotion", "--video-probe", "abc", "/tmp/j"]) == .videoProbe(videoID: "abc", report: "/tmp/j"))
        #expect(Command(["BeatMotion", "--video-probe", "abc"]) == .unknown("--video-probe"))
        let black = VideoFrame.stats(rgba: [UInt8](repeating: 0, count: 64))
        let mixed = VideoFrame.stats(rgba: (0..<16).flatMap { i -> [UInt8] in i % 2 == 0 ? [0, 0, 0, 255] : [255, 255, 255, 255] })
        #expect(black.isBlank && !mixed.isBlank && abs(mixed.luminance - 0.5) < 0.001)
        #expect(VideoProbe.verdict([black, black]).contains("nem használható"))
        #expect(!VideoProbe.verdict([black, mixed]).contains("nem használható"))
    }

    @Test func aBoomboxAHangerotKovetiEsKorbeJar() {
        let map = SongMap(duration: 100, grid: BeatGrid(bpm: 120, anchors: [0], confidence: 1),
                          levels: Array(repeating: 0.8, count: 1000), heard: [0...100], danceStart: 10)
        #expect(BoomboxBadge.time(elapsed: 33, map: map) == 11)
        #expect(BoomboxBadge.lights(at: 12, map: map, hits: [], isCalm: false).kick > 0.5)
        var silent = map
        silent.levels = Array(repeating: 0, count: 1000)
        #expect(BoomboxBadge.lights(at: 12, map: silent, hits: [], isCalm: false) == .off)
    }
}
