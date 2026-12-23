import AppKit
import BeatCore

/// `--analyze <YouTube-azonosító> <jelentésfájl> [kezdet mp-ben] [vég mp-ben]`: valós időben, halkan végighallgatja a klipet,
/// majd a teljes ritmusát elmenti a zenéhez. Megadott véggel nem ment: a mentett ritmust méri össze a most hallottal. A vég után írt `--patch` a mentett
/// ritmusnak ezt a szakaszát lecseréli a most hallottra (például ha ott reklám szakította meg). A hang csak a memóriában létezik.
@MainActor
enum ClipAnalysis {
    static func run(videoID: String, report: URL, start: Double = 0, end: Double? = nil, isPatch: Bool = false) {
        let app = NSApplication.shared
        app.setActivationPolicy(.regular)
        let player = YouTubePlayer(videoID: videoID)
        let window = NSWindow(contentRect: .init(x: 80, y: 80, width: 640, height: 360),
                              styleMask: [.titled, .miniaturizable], backing: .buffered, defer: false)
        window.title = "BeatMotion – ritmuselemzés"
        window.contentView = player.webView
        window.orderFront(nil)
        Task {
            var lines: [String] = []
            func log(_ line: String) {
                lines.append(line)
                try? lines.joined(separator: "\n").write(to: report, atomically: true, encoding: .utf8)
            }
            await listen(to: player, videoID: videoID, start: start, end: end, isPatch: isPatch, log: log)
            player.close()
            log("KÉSZ")
            exit(0)
        }
        app.run()
    }

    private static func listen(to player: YouTubePlayer, videoID: String, start: Double, end: Double?, isPatch: Bool, log: (String) -> Void) async {
        while player.status == .loading { try? await Task.sleep(for: .milliseconds(100)) }
        guard player.status == .ready else { return log("Nem indult: \(player.status)") }
        log("\(player.title ?? "?"), \(Int(player.duration)) mp")
        player.setVolume(6)
        player.play()
        if start > 0 {
            // A YouTube csak elindított videóban tud megbízhatóan tekerni.
            while !player.clock.isRunning { try? await Task.sleep(for: .milliseconds(100)) }
            player.seek(to: start)
            while (player.songTime ?? 0) < start || !player.clock.isRunning { try? await Task.sleep(for: .milliseconds(100)) }
        }
        guard let tap = try? SystemAudioTap(capacity: 1200) else { return log("Nem hallom a hangot.") }

        var grid: BeatGrid?, sound: SoundProfile?
        /// Reklám vagy pufferelés szakaszokra vágja a zenét; mindegyiket külön elemezzük.
        func finishSegment() async {
            guard let offset = lastOffset, let start = tap.snapshot().startHost, tap.duration > 12 else { return }
            let buffer = tap.snapshot(), from = start + offset
            let found = await Task.detached {
                (BeatAnalyzer.hear(samples: buffer.samples, sampleRate: buffer.sampleRate, startTime: from),
                 SoundProfile.analyze(samples: buffer.samples, sampleRate: buffer.sampleRate, bpm: 120))
            }.value
            log("Szakasz \(Int(from))–\(Int(from + buffer.duration)) mp")
            guard let part = found.0 else { return log("  nincs ritmus") }
            for t in stride(from: from + 5, to: from + buffer.duration - 3, by: 10) {
                log(String(format: "  %4.0f mp  %.1f BPM", t, part.grid.localBPM(at: t)))
            }
            log(String(format: "  biztosság %.2f", part.grid.confidence))
            grid = grid.map { $0.spliced(with: part.grid, from: from) } ?? part.grid
            sound = sound ?? found.1
        }
        var lastOffset: Double?, idle = 0
        while player.status != .ended, (player.songTime ?? 0) < end ?? .infinity {
            try? await Task.sleep(for: .milliseconds(200))
            if case .failed(let message) = player.status { return log(message) }
            guard player.clock.isRunning, let offset = player.clock.hostOffset else {
                if lastOffset != nil { await finishSegment(); lastOffset = nil }
                tap.reset()
                idle += 1
                if idle > 900 { return log("Három perce nem szól a zene, feladom.") }
                continue
            }
            idle = 0
            lastOffset = offset
        }
        if lastOffset != nil { await finishSegment() }

        guard let grid = grid?.steadied() else { return log("Nem találtam ritmust.") }
        let library = Library()
        if let end {
            guard let saved = library.song(for: .youtube(id: videoID), title: "").grid else { return log("Nincs mentett ritmus.") }
            guard isPatch else { return compare(saved, with: grid, until: end, log: log) }
            var song = library.song(for: .youtube(id: videoID), title: "")
            song.grid = saved.spliced(with: grid, from: grid.anchors[0], to: end - 1).steadied()
            library.store(song)
            return log("Pótolva: \(song.grid!.tempoText)")
        }
        var song = library.song(for: .youtube(id: videoID), title: player.title ?? "YouTube-videó")
        song.grid = grid
        song.sound = sound ?? song.sound
        if start > 0 { song.start = start }
        library.store(song)
        log("Elmentve: \(grid.tempoText), \(grid.anchors.count) ütés")
    }

    /// Mennyire esnek egybe a mentett ütések a mostani hallgatás ütéseivel.
    private static func compare(_ saved: BeatGrid, with heard: BeatGrid, until end: Double, log: (String) -> Void) {
        let first = heard.anchors.first ?? 0, last = max(heard.anchors.last ?? 0, end - 1)
        let beats = Array(stride(from: heard.beat(at: first).rounded(.up), through: heard.beat(at: last), by: 1))
        let off = beats.map { beat in
            let time = heard.time(atBeat: beat), position = saved.beat(at: time)
            return time - saved.time(atBeat: position.rounded())
        }
        for t in stride(from: first + 2, to: last, by: 5) { log(String(format: "  %4.0f mp  mentett ritmus %.1f BPM", t, saved.localBPM(at: t))) }
        guard !off.isEmpty else { return log("Nincs mit összemérni.") }
        let mean = off.reduce(0, +) / Double(off.count)
        log(String(format: "%d ütés, átlagos eltérés %+.0f ms, legnagyobb %.0f ms", off.count, mean * 1000, off.map(abs).max()! * 1000))
    }
}
