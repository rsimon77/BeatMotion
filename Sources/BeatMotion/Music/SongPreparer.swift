import BeatCore
import Foundation
import Observation

/// Az előkészítés döntései, lejátszó nélkül.
enum PreparationPlan {
    /// A leghosszabb előkészíthető klip (mp).
    static let longest = 20 * 60.0
    /// A pótlandó rész előtt és után ennyit még hallgatunk, hogy a szakasz elég hosszú legyen.
    static let lead = 8.0
    /// Ennél rövidebb kimaradást nem pótolunk.
    static let smallest = 5.0

    struct Pass: Equatable {
        var start: Double
        /// `nil`: a klip végéig.
        var end: Double?
    }

    /// A még hiányzó részek, a meghallgatás sorrendjében.
    static func passes(map: SongMap?, duration: Double) -> [Pass] {
        guard let map else { return [Pass(start: 0)] }
        return SongMap.gaps(in: map.heard, from: map.danceStart, to: duration)
            .filter { $0.upperBound - $0.lowerBound >= smallest }
            .map { gap in
                let end = gap.upperBound + lead
                return Pass(start: max(0, gap.lowerBound - lead), end: end < duration ? end : nil)
            }
    }

    static func progress(map: SongMap?, current: ClosedRange<Double>?, duration: Double) -> Double {
        let heard = (map?.heard ?? []) + (current.map { [$0] } ?? [])
        return SongMap.coverage(of: heard, from: map?.danceStart ?? 0, to: duration)
    }
}

/// Egy zene előkészítése: YouTube-klipnél egyszeri végighallgatás a látható lejátszóval, fájlnál gyors elemzés.
/// Csak számokat ment; semmit nem tölt le.
@MainActor @Observable
final class SongPreparer {
    enum State: Equatable {
        case idle
        /// Reklám, pufferelés vagy indulás.
        case waiting
        case listening(progress: Double)
        case analysing
        case done
        /// Maradt ki rész; a következő előkészítés pótolja.
        case partial
        case failed(String)
        case cancelled
    }

    private(set) var state = State.idle
    /// A felület ennek a nézetét mutatja, amíg nem `nil`.
    private(set) var player: YouTubePlayer?
    /// A most előkészített zene eddig kész térképe.
    private(set) var map: SongMap?
    /// A most (vagy utoljára) előkészített zene.
    private(set) var song: Song?
    /// A most előkészített videó címe és hossza; a lejátszó elengedése után is megmarad.
    private(set) var title: String?
    private(set) var duration = 0.0

    let store: SongMapStore
    @ObservationIgnored private var task: Task<Void, Never>?
    @ObservationIgnored private var run = 0

    init(store: SongMapStore = SongMapStore()) { self.store = store }

    static let noRhythm = "Nem találtam ritmust ebben a zenében."
    static let noSound = "Nem hallom a hangot. Engedélyezd a BeatMotionnek a rendszerhang felvételét a Rendszerbeállításokban."

    /// - Parameter player: kész lejátszó; ha nincs, az előkészítő indít egyet.
    func prepare(song: Song, player: YouTubePlayer? = nil) {
        cancel()
        run += 1
        let run = run
        self.song = song
        map = store.load(song.id)
        title = nil
        duration = map?.duration ?? 0
        state = .waiting
        switch song.source {
        case .file(let path):
            task = Task { await self.read(URL(filePath: path), id: song.id, run: run) }
        case .youtube(let video):
            if map?.isReady == true { state = .done; return }
            let owned = player == nil, used = player ?? YouTubePlayer(videoID: video)
            self.player = used
            task = Task {
                await self.listen(to: used, id: song.id, run: run)
                if owned { used.close() } else { used.pause() }
                if run == self.run { self.player = nil }
            }
        }
    }

    /// Megszakítás; a már meghallgatott rész megmarad.
    func cancel() {
        guard let task else { return }
        task.cancel()
        self.task = nil
        switch state {
        case .waiting, .listening, .analysing: state = .cancelled
        default: break
        }
    }

    /// Megvárja a folyamatban lévő előkészítést.
    func wait() async { await task?.value }

    private func set(_ new: State, run: Int) {
        if run == self.run, state != .cancelled { state = new }
    }

    private func finish(id: UUID, run: Int) {
        guard run == self.run else { return }
        map = store.load(id)
        set(map.map { $0.isReady ? .done : .partial } ?? .failed(Self.noRhythm), run: run)
    }

    /// Egy meghallgatott szakasz feldolgozása és azonnali mentése.
    @discardableResult
    static func absorb(samples: [Float], sampleRate: Double, from: Double, duration: Double,
                       id: UUID, store: SongMapStore) async -> SongMap? {
        let part = await Task.detached(priority: .userInitiated) {
            SongMapper.map(samples: samples, sampleRate: sampleRate, startTime: max(0, from), duration: duration)
        }.value
        return part.map { store.add($0, for: id) }
    }

    private func read(_ url: URL, id: UUID, run: Int) async {
        set(.analysing, run: run)
        guard let samples = try? await AudioFileReader.monoSamples(of: url), !samples.isEmpty else {
            return set(.failed("Nem tudtam beolvasni a zenefájlt."), run: run)
        }
        guard !Task.isCancelled else { return }
        let rate = AudioFileReader.sampleRate
        let part = await Task.detached(priority: .userInitiated) {
            SongMapper.map(samples: samples, sampleRate: rate, startTime: 0, duration: Double(samples.count) / rate)
        }.value
        guard !Task.isCancelled else { return }
        guard let part else { return set(.failed(Self.noRhythm), run: run) }
        // A fájlt egyben látjuk, ezért a régi térképet felülírja.
        store.store(part, for: id)
        finish(id: id, run: run)
    }

    private final class Frames {
        var samples: [SongLook.Sample] = []
    }

    /// 2 másodpercenként egy minta, amíg fut az óra és nem reklám megy. Fekete vagy elmaradt kép kimarad.
    private static func sample(_ player: YouTubePlayer, duration: Double, into frames: Frames) async {
        func time() -> Double? {
            player.clock.isRunning && abs(player.duration - duration) < 2 ? player.songTime : nil
        }
        while !Task.isCancelled {
            if let now = time(), let frame = await VideoFrame.snapshot(of: player.webView), !frame.isBlank, time() != nil {
                frames.samples.append(SongLook.Sample(time: now, red: frame.red, green: frame.green,
                                                      blue: frame.blue, luminance: frame.luminance))
            }
            try? await Task.sleep(for: .seconds(SongLook.interval))
        }
    }

    private func listen(to player: YouTubePlayer, id: UUID, run: Int) async {
        while player.status == .loading, !Task.isCancelled { try? await Task.sleep(for: .milliseconds(100)) }
        guard !Task.isCancelled else { return }
        if case .failed(let message) = player.status { return set(.failed(message), run: run) }
        let duration = player.duration
        guard duration > 0 else { return set(.failed("Ennek a videónak nincs ismert hossza."), run: run) }
        guard duration <= PreparationPlan.longest else {
            return set(.failed("Ez a klip túl hosszú: legfeljebb 20 perces lehet."), run: run)
        }
        title = player.title
        self.duration = duration
        let passes = PreparationPlan.passes(map: map, duration: duration)
        guard !passes.isEmpty else { return finish(id: id, run: run) }
        guard let tap = try? SystemAudioTap(capacity: PreparationPlan.longest, bridge: 1) else { return set(.failed(Self.noSound), run: run) }
        defer { tap.stop() }

        // A szakaszok sorban, a hallgatás mellett készülnek el, hogy közben ne vesszen el hang.
        var work: Task<Void, Never>?
        var problem: String?
        // A videó képe külön feladatban, hogy a hang hallgatása ne akadjon meg miatta.
        let frames = Frames()
        let sampler = Task { await Self.sample(player, duration: duration, into: frames) }
        defer { sampler.cancel() }
        for pass in passes where problem == nil && !Task.isCancelled {
            set(.waiting, run: run)
            tap.reset()
            guard await ClipListener.start(player, at: pass.start) else { break }
            tap.reset()
            var silent = 0
            let outcome = await ClipListener.listen(
                to: player, tap: tap, until: pass.end, splitter: SegmentSplitter(jumpLimit: 0.5), keepsRest: true,
                // Reklám alatt a lejátszó a reklám hosszát mondja.
                offset: { player.clock.isRunning && abs(player.duration - duration) < 2 ? player.clock.hostOffset : nil },
                tick: {
                    guard player.clock.isRunning, let now = player.songTime else {
                        set(.waiting, run: run)
                        return true
                    }
                    silent = tap.heardSound ? 0 : silent + 1
                    let current = max(0, now - tap.duration)...max(0, now)
                    set(.listening(progress: PreparationPlan.progress(map: map, current: current, duration: duration)), run: run)
                    return silent < 40
                },
                segment: { buffer, from in
                    guard tap.heardSound else { return }
                    let before = work
                    work = Task {
                        await before?.value
                        let result = await Self.absorb(samples: buffer.samples, sampleRate: buffer.sampleRate, from: from,
                                                       duration: duration, id: id, store: self.store)
                        if run == self.run, let result { self.map = result }
                    }
                })
            switch outcome {
            case .failed(let message): problem = message
            case .gaveUp: problem = "Három perce nem szól a zene, abbahagytam."
            case .stopped: problem = Self.noSound
            case .reachedEnd, .cancelled: break
            }
        }
        sampler.cancel()
        player.pause()
        if !Task.isCancelled { set(.analysing, run: run) }
        await work?.value
        store.add(look: SongLook(samples: frames.samples), for: id)
        guard !Task.isCancelled else {
            if run == self.run { map = store.load(id) }
            return
        }
        if let problem { return set(.failed(problem), run: run) }
        finish(id: id, run: run)
    }
}
