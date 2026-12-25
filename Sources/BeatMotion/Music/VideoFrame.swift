import AppKit
import WebKit

/// A látható lejátszó képe számokban: 32 × 18-as minta a memóriában, lemezre nem kerül.
@MainActor
enum VideoFrame {
    static let width = 32, height = 18

    struct Stats: Equatable {
        var red: Double, green: Double, blue: Double
        /// Átlagos világosság és annak szórásnégyzete, 0…1.
        var luminance: Double, variance: Double

        /// Fekete vagy egyszínű (üres) kép.
        var isBlank: Bool { luminance < 0.02 || variance < 0.0005 }
    }

    /// - Parameter rgba: képpontonként négy bájt.
    nonisolated static func stats(rgba: [UInt8]) -> Stats {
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

    /// `nil`, ha nem készült kép.
    static func snapshot(of webView: WKWebView) async -> Stats? {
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
