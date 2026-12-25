import AppKit

/// `--video-probe <YouTube-azonosító> <jelentésfájl>`: hozzáfér-e az app a látható lejátszó képéhez.
/// Másodpercenként egy 32 × 18-as kép készül a memóriában; a jelentésbe csak számok kerülnek.
@MainActor
enum VideoProbe {
    /// Ennyi másodpercnyi lejátszást mérünk, és ennyi idő után feladjuk.
    static let samples = 20, patience = 90

    static func verdict(_ stats: [VideoFrame.Stats]) -> String {
        stats.allSatisfy(\.isBlank)
            ? "EREDMÉNY: nem használható (minden kép fekete vagy üres)"
            : "EREDMÉNY: használható (\(stats.count { !$0.isBlank })/\(stats.count) kép mutat tartalmat)"
    }

    static func run(videoID: String, report: URL) {
        let app = NSApplication.shared
        app.setActivationPolicy(.regular)
        let player = YouTubePlayer(videoID: videoID)
        let window = NSWindow(contentRect: .init(x: 80, y: 80, width: 640, height: 360),
                              styleMask: [.titled, .miniaturizable], backing: .buffered, defer: false)
        window.title = "BeatMotion – képpróba"
        window.contentView = player.webView
        window.orderFront(nil)
        Task {
            var lines: [String] = []
            func log(_ line: String) {
                lines.append(line)
                try? lines.joined(separator: "\n").write(to: report, atomically: true, encoding: .utf8)
            }
            await probe(player, log: log)
            player.close()
            log("KÉSZ")
            exit(0)
        }
        app.run()
    }

    private static func probe(_ player: YouTubePlayer, log: (String) -> Void) async {
        while player.status == .loading { try? await Task.sleep(for: .milliseconds(100)) }
        guard player.status == .ready else { return log("Nem indult: \(player.status)") }
        player.setVolume(6)
        player.play()
        var found: [VideoFrame.Stats] = []
        for _ in 0..<patience where found.count < samples {
            try? await Task.sleep(for: .seconds(1))
            if case .failed(let message) = player.status { log(message); break }
            if player.status == .ended { break }
            guard player.clock.isRunning else { continue }
            guard let stats = await VideoFrame.snapshot(of: player.webView) else { log("Nem készült kép."); continue }
            found.append(stats)
            log(String(format: "%2d. mp  rgb %.3f %.3f %.3f  világosság %.3f  szórásnégyzet %.4f",
                       found.count, stats.red, stats.green, stats.blue, stats.luminance, stats.variance))
        }
        log(found.isEmpty ? "EREDMÉNY: nem használható (nem készült kép)" : verdict(found))
    }
}
