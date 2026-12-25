import AppKit
import SwiftUI

/// Egy nézet PNG-be rajzolása ablak és kamera nélkül.
@MainActor
package enum SnapshotImage {
    fileprivate static func root(_ view: AnyView, size: CGSize) -> AnyView {
        AnyView(view
            .frame(width: size.width, height: size.height)
            .background(Theme.night)
            .foregroundStyle(Theme.text)
            .tint(Theme.gold)
            .environment(\.isSnapshot, true)
            .environment(\.colorScheme, .dark))
    }

    package static func write(_ view: AnyView, size: CGSize, to url: URL) throws {
        let host = NSHostingView(rootView: root(view, size: size))
        host.frame = CGRect(origin: .zero, size: size)
        let window = NSWindow(contentRect: host.frame, styleMask: .borderless, backing: .buffered, defer: false)
        window.appearance = NSAppearance(named: .darkAqua)
        window.contentView = host
        host.layoutSubtreeIfNeeded()
        RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.3))
        guard let image = NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: Int(size.width), pixelsHigh: Int(size.height), bitsPerSample: 8,
            samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
            bytesPerRow: 0, bitsPerPixel: 0) else { throw CocoaError(.fileWriteUnknown) }
        image.size = size
        host.cacheDisplay(in: host.bounds, to: image)
        guard let png = image.representation(using: .png, properties: [:]) else { throw CocoaError(.fileWriteUnknown) }
        try png.write(to: url)
    }
}

/// Képkockák egymás után, nyers RGBA-ban, látható ablak nélkül. Demóvideóhoz.
@MainActor
package final class FrameRecorder {
    package nonisolated static let rate = 30.0
    private let size: CGSize
    private let host: NSHostingView<AnyView>
    private let window: NSWindow
    private let image: NSBitmapImageRep

    package init?(size: CGSize) {
        NSApplication.shared.setActivationPolicy(.prohibited)
        guard let image = NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: Int(size.width), pixelsHigh: Int(size.height), bitsPerSample: 8,
            samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
            bytesPerRow: Int(size.width) * 4, bitsPerPixel: 32) else { return nil }
        image.size = size
        self.image = image
        self.size = size
        host = NSHostingView(rootView: AnyView(EmptyView()))
        host.frame = CGRect(origin: .zero, size: size)
        window = NSWindow(contentRect: host.frame, styleMask: .borderless, backing: .buffered, defer: false)
        window.appearance = NSAppearance(named: .darkAqua)
        window.contentView = host
    }

    package func write(_ view: AnyView, to file: FileHandle) throws {
        host.rootView = SnapshotImage.root(view, size: size)
        host.layoutSubtreeIfNeeded()
        RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.005))
        host.cacheDisplay(in: host.bounds, to: image)
        guard let pixels = image.bitmapData else { throw CocoaError(.fileWriteUnknown) }
        try file.write(contentsOf: Data(bytes: pixels, count: Int(size.width * size.height) * 4))
    }
}
