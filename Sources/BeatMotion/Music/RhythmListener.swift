import BeatCore
import Foundation
import Observation

/// YouTube-zene ritmusának felismerése belehallgatással, majd folyamatos követése játék közben.
@MainActor @Observable
final class RhythmListener {
    enum Phase: Equatable { case waiting, listening, noSound, unavailable, done }

    private(set) var phase = Phase.waiting
    /// 0…1, a felület folyamatjelzőjéhez.
    private(set) var progress = 0.0
    private(set) var grid: BeatGrid?
    private(set) var sound: SoundProfile?
    /// A zene éppen szóló része, élőben; `nil`, amíg nem figyelünk.
    var section: MusicSection? { sections?.section }
    /// A legutóbbi hívás óta hallott dobütések.
    func takeHits() -> [SectionFollower.Hit] { sections?.takeHits() ?? [] }
    @ObservationIgnored private var sections: SectionFollower?
    @ObservationIgnored private var tap: SystemAudioTap?
    @ObservationIgnored private var task: Task<Void, Never>?

    /// A most szóló zene ereje a látványhoz.
    var loudness: Double? { tap?.loudness }

    static let firstAnalysis = 10.0, longest = 24.0
    /// Beszédes bevezetőnél eddig várunk a zenére.
    static let patience = 45.0

    func start(with player: YouTubePlayer) {
        guard task == nil else { return }
        phase = .waiting
        do { tap = try SystemAudioTap() } catch {
            phase = .unavailable
            return
        }
        task = Task { [weak self] in
            await self?.listen(to: player)
            // Leállított feladat nem törölheti az utána indított pontosítást.
            if !Task.isCancelled { self?.task = nil }
        }
    }

    func stop() {
        task?.cancel()
        task = nil
        tap?.stop()
        tap = nil
    }

    private func listen(to player: YouTubePlayer) async {
        var previous: BeatGrid?
        var nextAnalysis = Self.firstAnalysis
        var playingSince: Double?, started: Double?
        while !Task.isCancelled, let tap {
            try? await Task.sleep(for: .milliseconds(200))
            guard player.clock.isRunning else {
                // Reklám, pufferelés vagy szünet: az addigi hang nem illeszthető a zenéhez.
                tap.reset()
                playingSince = nil
                started = nil
                previous = nil
                nextAnalysis = Self.firstAnalysis
                progress = 0
                if phase != .noSound { phase = .waiting }
                continue
            }
            let now = YouTubePlayer.hostNow
            playingSince = playingSince ?? now
            guard tap.heardSound else {
                if now - playingSince! > 6 { phase = .noSound }
                tap.reset()
                continue
            }
            phase = .listening
            // A pufferben csak az utolsó 40 mp van, ezért a kezdettől eltelt időt mérjük.
            started = started ?? tap.end.map { $0 - tap.duration }
            let duration = (tap.end ?? 0) - (started ?? 0)
            progress = min(1, duration / Self.longest)
            guard duration >= nextAnalysis else { continue }
            nextAnalysis = duration + 3
            guard let found = await Self.firstRhythm(tap, player) else {
                if duration > Self.patience { break }
                continue
            }
            // Akkor biztos, ha két egymást követő mérés egyezik.
            let agrees = previous.map { abs($0.bpm / found.bpm - 1) < 0.006 } ?? false
            let isSure = found.confidence >= 0.5 && (agrees || duration >= Self.longest)
            if isSure || duration >= Self.patience {
                grid = found
                let heard = tap.snapshot()
                sound = await Task.detached {
                    SoundProfile.analyze(samples: heard.samples, sampleRate: heard.sampleRate, bpm: found.bpm)
                }.value
                break
            }
            previous = found
        }
        if !Task.isCancelled { progress = 1; phase = .done }
    }

    /// Játék közben végig figyel: 2 másodpercenként az utolsó 40 másodpercet elemzi,
    /// így a klipen belüli tempóváltást is észreveszi.
    /// - Parameter apply: a változás, az eddig megtanult teljes ritmus, a mérés és a meghallgatott szakasz vége.
    func follow(_ player: YouTubePlayer, known: BeatGrid, current: @escaping @MainActor () -> BeatGrid,
                apply: @escaping @MainActor (TempoFollower.Update, BeatGrid, BeatAnalyzer.Hearing, Double) -> Void) {
        // A még futó első felismerést leváltja; mentett zenénél itt indul a figyelés.
        if tap == nil { tap = try? SystemAudioTap() }
        guard tap != nil else { return }
        task?.cancel()
        sections = tap.map { SectionFollower(sampleRate: $0.sampleRate) }
        _ = tap?.drain()
        task = Task { [weak self] in
            var follower = TempoFollower(known: known)
            var next = Self.shortest
            var offset: Double?
            while !Task.isCancelled, let tap = self?.tap {
                try? await Task.sleep(for: .milliseconds(200))
                guard player.clock.isRunning, let latest = player.clock.hostOffset else {
                    tap.reset(); _ = tap.drain(); next = Self.shortest; offset = nil; continue
                }
                // Tekerés vagy újrakezdés: a régi hang már nem illik a zenei időhöz.
                if let offset, abs(latest - offset) > 0.15 { tap.reset(); next = Self.shortest }
                offset = latest
                for chunk in tap.drain() { self?.sections?.add(chunk.samples, at: chunk.host + latest) }
                let heardUntil = tap.end.map { $0 + latest } ?? 0
                guard tap.duration >= Self.shortest, heardUntil >= next else { continue }
                next = heardUntil + 2
                guard let (heard, until) = await Self.analyze(tap, player), !Task.isCancelled,
                      let after = player.clock.hostOffset, abs(after - latest) < 0.15 else { continue }
                let update = follower.hear(heard.grid, clearSince: heard.clearSince, now: until, current: current())
                apply(update, follower.known, heard, until)
            }
        }
    }

    private static let shortest = 9.0

    /// Az első felismerés: a beszédes bevezetőt kihagyja.
    private static func firstRhythm(_ tap: SystemAudioTap, _ player: YouTubePlayer) async -> BeatGrid? {
        guard let offset = player.clock.hostOffset else { return nil }
        let buffer = tap.snapshot()
        guard let start = buffer.startHost else { return nil }
        return await Task.detached(priority: .userInitiated) {
            BeatAnalyzer.analyzeClearPart(samples: buffer.samples, sampleRate: buffer.sampleRate, startTime: start + offset)
        }.value
    }

    /// A meghallgatott szakasz ritmusa és a szakasz vége zenei időben.
    private static func analyze(_ tap: SystemAudioTap, _ player: YouTubePlayer) async -> (BeatAnalyzer.Hearing, Double)? {
        guard let offset = player.clock.hostOffset else { return nil }
        let buffer = tap.snapshot()
        guard let start = buffer.startHost else { return nil }
        let from = start + offset
        let grid = await Task.detached(priority: .userInitiated) {
            BeatAnalyzer.hear(samples: buffer.samples, sampleRate: buffer.sampleRate, startTime: from)
        }.value
        return grid.map { ($0, from + buffer.duration) }
    }
}
