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
    @ObservationIgnored private var tap: SystemAudioTap?
    @ObservationIgnored private var task: Task<Void, Never>?

    static let firstAnalysis = 10.0, longest = 24.0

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
        var playingSince: Double?
        while !Task.isCancelled, let tap {
            try? await Task.sleep(for: .milliseconds(200))
            guard player.clock.isRunning else {
                // Reklám, pufferelés vagy szünet: az addigi hang nem illeszthető a zenéhez.
                tap.reset()
                playingSince = nil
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
            let duration = tap.duration
            progress = min(1, duration / Self.longest)
            guard duration >= nextAnalysis else { continue }
            nextAnalysis = duration + 3
            guard let (found, _, _) = await Self.analyze(tap, player) else {
                if duration > Self.longest { break }
                continue
            }
            // Akkor biztos, ha két egymást követő mérés egyezik.
            let agrees = previous.map { abs($0.bpm / found.bpm - 1) < 0.006 } ?? false
            if (agrees && found.confidence >= 0.5) || duration >= Self.longest {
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

    /// Játék közben végig figyel: 3 másodpercenként az utolsó 40 másodpercet elemzi,
    /// így a klipen belüli tempóváltást is észreveszi.
    /// - Parameter apply: a változás és az eddig megtanult teljes ritmus.
    func follow(_ player: YouTubePlayer, known: BeatGrid, current: @escaping @MainActor () -> BeatGrid,
                apply: @escaping @MainActor (TempoFollower.Update, BeatGrid) -> Void) {
        // A még futó első felismerést leváltja; mentett zenénél itt indul a figyelés.
        if tap == nil { tap = try? SystemAudioTap() }
        guard tap != nil else { return }
        task?.cancel()
        task = Task { [weak self] in
            var follower = TempoFollower(known: known)
            var next = Self.shortest
            var offset: Double?
            while !Task.isCancelled, let tap = self?.tap {
                try? await Task.sleep(for: .milliseconds(200))
                guard player.clock.isRunning, let latest = player.clock.hostOffset else {
                    tap.reset(); next = Self.shortest; offset = nil; continue
                }
                // Tekerés vagy újrakezdés: a régi hang már nem illik a zenei időhöz.
                if let offset, abs(latest - offset) > 0.15 { tap.reset(); next = Self.shortest }
                offset = latest
                let heardUntil = tap.end.map { $0 + latest } ?? 0
                guard tap.duration >= Self.shortest, heardUntil >= next else { continue }
                next = heardUntil + 3
                guard let (heard, from, until) = await Self.analyze(tap, player), !Task.isCancelled,
                      let after = player.clock.hostOffset, abs(after - latest) < 0.15 else { continue }
                let update = follower.hear(heard, from: from, now: until, current: current())
                apply(update, follower.known)
            }
        }
    }

    private static let shortest = 9.0

    /// A meghallgatott szakasz ritmusa, a szakasz eleje és vége zenei időben.
    private static func analyze(_ tap: SystemAudioTap, _ player: YouTubePlayer) async -> (BeatGrid, Double, Double)? {
        guard let offset = player.clock.hostOffset else { return nil }
        let buffer = tap.snapshot()
        guard let start = buffer.startHost else { return nil }
        let from = start + offset
        let grid = await Task.detached(priority: .userInitiated) {
            BeatAnalyzer.analyze(samples: buffer.samples, sampleRate: buffer.sampleRate, startTime: from)
        }.value
        return grid.map { ($0, from, from + buffer.duration) }
    }
}
