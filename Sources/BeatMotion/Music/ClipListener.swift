import BeatCore
import Foundation

/// Reklám, pufferelés vagy tekerés vágja szakaszokra a hallgatást; ez dönti el, hol.
struct SegmentSplitter {
    struct Step: Equatable {
        /// Lezárult egy szakasz; ennyi volt a zenei idő és a gépidő különbsége.
        var finished: Double?
        /// Az eddig felvett hang nem illeszthető tovább.
        var reset = false
        var giveUp = false
    }

    /// Ennél nagyobb ugrás a zenei időben új szakaszt kezd; `nil`: csak a megállás.
    var jumpLimit: Double?
    /// Ennyi megállás utáni lépés (200 ms-osával három perc) után feladjuk.
    var patience = 900
    private(set) var offset: Double?
    private var idle = 0

    /// - Parameter offset: zenei idő mínusz gépidő; `nil`, ha nem a zene szól.
    mutating func observe(offset new: Double?) -> Step {
        var step = Step()
        guard let new else {
            step.finished = offset
            step.reset = true
            offset = nil
            idle += 1
            step.giveUp = idle > patience
            return step
        }
        idle = 0
        if let offset, let jumpLimit, abs(new - offset) > jumpLimit {
            step.finished = offset
            step.reset = true
        }
        offset = new
        return step
    }
}

/// Valós idejű végighallgatás a látható YouTube-lejátszóval; a `--analyze` és az előkészítés közös része.
/// A hang csak a memóriában létezik.
@MainActor
enum ClipListener {
    enum Outcome: Equatable { case reachedEnd, gaveUp, cancelled, stopped, failed(String) }

    /// Ennél rövidebb szakaszból nem lesz ritmus.
    static let shortest = 12.0

    /// Halkan elindítja, és ha kell, a megadott helyre teker. `false`, ha közben leállították.
    static func start(_ player: YouTubePlayer, at start: Double) async -> Bool {
        player.setVolume(6)
        player.play()
        guard start > 0 else { return true }
        // A YouTube csak elindított videóban tud megbízhatóan tekerni.
        while !player.clock.isRunning {
            if Task.isCancelled || isFailed(player) { return false }
            try? await Task.sleep(for: .milliseconds(100))
        }
        player.seek(to: start)
        while (player.songTime ?? 0) < start || !player.clock.isRunning {
            if Task.isCancelled || isFailed(player) { return false }
            try? await Task.sleep(for: .milliseconds(100))
        }
        return true
    }

    private static func isFailed(_ player: YouTubePlayer) -> Bool {
        if case .failed = player.status { true } else { false }
    }

    /// - Parameters:
    ///   - keepsRest: hiba vagy leállítás után is átadja-e a félbemaradt szakaszt.
    ///   - offset: zenei idő mínusz gépidő; `nil`, ha nem a zene szól.
    ///   - tick: 200 ms-onként; `false` leállítja.
    ///   - segment: egy összefüggő szakasz és a kezdete zenei időben.
    static func listen(to player: YouTubePlayer, tap: SystemAudioTap, until end: Double?,
                       splitter: SegmentSplitter = SegmentSplitter(), keepsRest: Bool = false,
                       offset: () -> Double?, tick: () -> Bool = { true },
                       segment: (ListeningBuffer, Double) async -> Void) async -> Outcome {
        var splitter = splitter
        func finish(_ offset: Double) async {
            guard let start = tap.snapshot().startHost, tap.duration > shortest else { return }
            await segment(tap.snapshot(), start + offset)
        }
        var outcome = Outcome.reachedEnd
        while player.status != .ended, (player.songTime ?? 0) < end ?? .infinity {
            try? await Task.sleep(for: .milliseconds(200))
            if Task.isCancelled { outcome = .cancelled; break }
            if case .failed(let message) = player.status { outcome = .failed(message); break }
            let step = splitter.observe(offset: offset())
            if let finished = step.finished { await finish(finished) }
            if step.reset { tap.reset() }
            if step.giveUp { outcome = .gaveUp; break }
            if !tick() { outcome = .stopped; break }
        }
        if let rest = splitter.offset, outcome == .reachedEnd || keepsRest { await finish(rest) }
        return outcome
    }
}
