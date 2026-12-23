import AppKit
import BeatCore

/// `--analyze <YouTube-azonosító> <jelentésfájl>`: valós időben, halkan végighallgatja a klipet,
/// majd a teljes ritmusát elmenti a zenéhez. A hang csak a memóriában létezik.
@MainActor
enum ClipAnalysis {
    static func run(videoID: String, report: URL) {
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
            await listen(to: player, videoID: videoID, log: log)
            player.close()
            log("KÉSZ")
            exit(0)
        }
        app.run()
    }

    private static func listen(to player: YouTubePlayer, videoID: String, log: (String) -> Void) async {
        while player.status == .loading { try? await Task.sleep(for: .milliseconds(100)) }
        guard player.status == .ready, let tap = try? SystemAudioTap(capacity: 1200) else {
            return log("Nem indult: \(player.status)")
        }
        log("\(player.title ?? "?"), \(Int(player.duration)) mp")
        player.setVolume(6)
        player.play()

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
        while player.status != .ended {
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
        var song = library.song(for: .youtube(id: videoID), title: player.title ?? "YouTube-videó")
        song.grid = grid
        song.sound = song.sound ?? sound
        library.store(song)
        log("Elmentve: \(grid.tempoText), \(grid.anchors.count) ütés")
    }
}
