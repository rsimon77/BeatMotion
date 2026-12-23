import BeatCore
import Foundation
import Observation

/// YouTube-zene ritmusának felismerése belehallgatással, majd pontosítása játék közben.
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
            let duration = tap.snapshot().duration
            progress = min(1, duration / Self.longest)
            guard duration >= nextAnalysis else { continue }
            nextAnalysis = duration + 3
            guard let found = await Self.analyze(tap, player) else {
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

    /// Játék közben 10 másodpercenként pontosítja a rácsot, így hosszú számnál sem csúszik el.
    func refine(during player: YouTubePlayer, current: @escaping @MainActor () -> BeatGrid,
                apply: @escaping @MainActor (BeatGrid) -> Void) {
        // A még futó első felismerést leváltja; mentett zenénél itt indul a figyelés.
        if tap == nil { tap = try? SystemAudioTap() }
        guard tap != nil else { return }
        task?.cancel()
        task = Task { [weak self] in
            var next = 20.0
            var offset: Double?
            while !Task.isCancelled, let tap = self?.tap {
                try? await Task.sleep(for: .milliseconds(200))
                guard player.clock.isRunning, let latest = player.clock.hostOffset else {
                    tap.reset(); next = 20; offset = nil; continue
                }
                // Alvás közbeni szünet vagy újrakezdés: a régi hang már nem illik a zenei időhöz.
                if let offset, abs(latest - offset) > 0.15 { tap.reset(); next = 20 }
                offset = latest
                let duration = tap.snapshot().duration
                guard duration >= next || duration >= 80 else { continue }
                if let found = await Self.analyze(tap, player), found.confidence >= 0.5,
                   !Task.isCancelled, let better = current().refined(with: found) { apply(better) }
                next = duration + 10
                try? await Task.sleep(for: .seconds(8))
            }
        }
    }

    private static func analyze(_ tap: SystemAudioTap, _ player: YouTubePlayer) async -> BeatGrid? {
        guard let offset = player.clock.hostOffset else { return nil }
        let buffer = tap.snapshot()
        guard let start = buffer.startHost else { return nil }
        return await Task.detached(priority: .userInitiated) {
            guard let grid = BeatAnalyzer.analyze(samples: buffer.samples, sampleRate: buffer.sampleRate, startTime: start + offset)
            else { return nil }
            // Előre is használjuk, ezért itt állandó tempóval számolunk tovább az utolsó ütéstől.
            return BeatGrid(bpm: grid.bpm, anchors: [grid.anchors.last!], confidence: grid.confidence)
        }.value
    }
}
