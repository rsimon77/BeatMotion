import BeatCore
import Foundation
import Observation

/// Amit a sor az előkészítőtől kér; teszt sajátot ad.
@MainActor
protocol SongPreparing: AnyObject {
    var state: SongPreparer.State { get }
    var player: YouTubePlayer? { get }
    var map: SongMap? { get }
    var title: String? { get }
    var duration: Double { get }
    func prepare(song: Song, player: YouTubePlayer?)
    func cancel()
    func wait() async
}

extension SongPreparer: SongPreparing {}

/// Az előkészítendő zenék sora: egy előkészítő, egymás után. Az elkészült térkép adatait átírja a zenetárba.
@MainActor @Observable
final class PreparationQueue {
    enum Status: Equatable { case none, partial, ready }

    struct Result: Equatable {
        var id: UUID
        var outcome: SongPreparer.State
    }

    private(set) var current: UUID?
    private(set) var waiting: [UUID] = []
    /// A most lezárult zenék, sorban; a megszakított nincs köztük.
    private(set) var results: [Result] = []
    private(set) var failures: [UUID: String] = [:]
    /// A térképek a lemezről, hogy a kezdőlap ne olvassa őket minden rajzoláskor.
    private(set) var maps: [UUID: SongMap] = [:]
    let preparer: any SongPreparing
    let store: SongMapStore
    @ObservationIgnored private let library: Library
    @ObservationIgnored private var loop: Task<Void, Never>?
    @ObservationIgnored private var run = 0

    init(library: Library, store: SongMapStore, preparer: (any SongPreparing)? = nil) {
        self.library = library
        self.store = store
        self.preparer = preparer ?? SongPreparer(store: store)
        refresh()
    }

    var isBusy: Bool { current != nil || !waiting.isEmpty }

    func contains(_ id: UUID) -> Bool { current == id || waiting.contains(id) }

    func status(of id: UUID) -> Status {
        guard let map = maps[id] else { return .none }
        return map.isReady ? .ready : .partial
    }

    /// Újraolvassa a térképeket (játék közben is keletkezhet).
    func refresh() {
        maps = Dictionary(uniqueKeysWithValues: library.songs.compactMap { song in store.load(song.id).map { (song.id, $0) } })
    }

    func add(_ songs: [Song]) {
        let idle = !isBusy
        for song in songs where !contains(song.id) {
            // Az új zene bekerül a zenetárba; a meglévőnél (például új kezdési idővel) a helye marad.
            library.update(song)
            failures[song.id] = nil
            results.removeAll { $0.id == song.id }
            waiting.append(song.id)
        }
        if idle, !waiting.isEmpty { start() }
    }

    func clearResults() { results = [] }

    /// A zene törléskor: kikerül a sorból, a térképe is törlődik.
    func remove(_ id: UUID) {
        waiting.removeAll { $0 == id }
        results.removeAll { $0.id == id }
        failures[id] = nil
        maps[id] = nil
        store.remove(id)
        if current == id { preparer.cancel() }
    }

    /// A mostanit abbahagyja, jöhet a következő.
    func skip() {
        guard current != nil else { return }
        preparer.cancel()
    }

    /// Mindent abbahagy; ami elkészült, megmarad.
    func cancel() {
        run += 1
        waiting = []
        current = nil
        preparer.cancel()
    }

    /// Megvárja, amíg a sor kiürül.
    func wait() async { await loop?.value }

    private func start() {
        run += 1
        let run = run, previous = loop
        loop = Task {
            // Egy megszakított előkészítés még mentheti, amit hallott.
            await previous?.value
            await work(run)
        }
    }

    private func work(_ run: Int) async {
        while run == self.run, !waiting.isEmpty {
            let id = waiting.removeFirst()
            guard let song = library.songs.first(where: { $0.id == id }) else { continue }
            current = id
            preparer.prepare(song: song, player: nil)
            await preparer.wait()
            let outcome = preparer.state
            adopt(id)
            guard run == self.run else { return }
            current = nil
            guard library.songs.contains(where: { $0.id == id }) else { continue }
            switch outcome {
            case .done, .partial: results.append(Result(id: id, outcome: outcome))
            case .failed(let message):
                failures[id] = message
                results.append(Result(id: id, outcome: outcome))
            default: break
            }
        }
    }

    /// A térképből a zenetárba: ritmus, hangzás, a tánc kezdete és a videó címe.
    private func adopt(_ id: UUID) {
        guard var song = library.songs.first(where: { $0.id == id }) else {
            // Közben törölték.
            return store.remove(id)
        }
        if case .youtube = song.source, let title = preparer.title { song.title = title }
        // A régebbi zenéknél nem tudjuk, ki állította be a ritmust: a biztos, de más tempójú is marad.
        if let known = song.grid, let found = store.load(id)?.grid,
           song.isRhythmFixed == true || known.confidence >= 0.5 && abs(known.bpm / found.bpm - 1) > 0.02 {
            store.replaceGrid(known, for: id)
        }
        let map = store.load(id)
        maps[id] = map
        if let map {
            if map.grid.confidence >= 0.5, song.grid == nil || map.isReady { song.grid = map.grid }
            if song.sound == nil || map.isReady { song.sound = map.sound }
            // A linkben vagy a játékos által megadott kezdés marad.
            if song.start == nil, map.danceStart > 0 { song.start = map.danceStart }
        }
        library.update(song)
    }
}
