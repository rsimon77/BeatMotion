import AppKit
import WebKit

/// `--video-probe <YouTube-azonosító> <jelentésfájl>`: hozzáfér-e az app a látható lejátszó képéhez.
/// Másodpercenként egy 32 × 18-as kép készül a memóriában; a jelentésbe csak számok kerülnek.
@MainActor
enum VideoProbe {
    static let width = 32, height = 18
    /// Ennyi másodpercnyi lejátszást mérünk, és ennyi idő után feladjuk.
    static let samples = 20, patience = 90

    struct Stats: Equatable {
        var red: Double, green: Double, blue: Double
        /// Átlagos világosság és annak szórásnégyzete, 0…1.
        var luminance: Double, variance: Double

        /// Fekete vagy egyszínű (üres) kép.
        var isBlank: Bool { luminance < 0.02 || variance < 0.0005 }
    }

    /// - Parameter rgba: képpontonként négy bájt.
    static func stats(rgba: [UInt8]) -> Stats {
        let count = Double(max(1, rgba.count / 4))
        var red = 0.0, green = 0.0, blue = 0.0, sum = 0.0, squares = 0.0
        for i in stride(from: 0, to: rgba.count - 3, by: 4) {
            let r = Double(rgba[i]) / 255, g = Double(rgba[i + 1]) / 255, b = Double(rgba[i + 2]) / 255
            red += r; green += g; blue += b
            let y = 0.2126 * r + 0.7152 * g + 0.0722 * b
            sum += y; squares += y * y
        }
        let mean = sum / count
        return Stats(red: red / count, green: green / count, blue: blue / count,
                     luminance: mean, variance: max(0, squares / count - mean * mean))
    }

    static func verdict(_ stats: [Stats]) -> String {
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
        var found: [Stats] = []
        for _ in 0..<patience where found.count < samples {
            try? await Task.sleep(for: .seconds(1))
            if case .failed(let message) = player.status { log(message); break }
            if player.status == .ended { break }
            guard player.clock.isRunning else { continue }
            guard let stats = await snapshot(of: player.webView) else { log("Nem készült kép."); continue }
            found.append(stats)
            log(String(format: "%2d. mp  rgb %.3f %.3f %.3f  világosság %.3f  szórásnégyzet %.4f",
                       found.count, stats.red, stats.green, stats.blue, stats.luminance, stats.variance))
        }
        log(found.isEmpty ? "EREDMÉNY: nem használható (nem készült kép)" : verdict(found))
    }

    private static func snapshot(of webView: WKWebView) async -> Stats? {
        guard let image = try? await webView.takeSnapshot(configuration: WKSnapshotConfiguration()),
              let source = image.cgImage(forProposedRect: nil, context: nil, hints: nil) else { return nil }
        var pixels = [UInt8](repeating: 0, count: width * height * 4)
        let drawn = pixels.withUnsafeMutableBytes { buffer -> Bool in
            guard let context = CGContext(data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8,
                                          bytesPerRow: width * 4, space: CGColorSpaceCreateDeviceRGB(),
                                          bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
            context.draw(source, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        return drawn ? stats(rgba: pixels) : nil
    }
}
