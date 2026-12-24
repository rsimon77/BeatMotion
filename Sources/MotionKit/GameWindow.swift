import AppKit

@MainActor
package enum GameWindow {
    /// Az első ablak a TV-n vagy külső kijelzőn nyílik meg, ha van ilyen, és kitölti.
    package static func open() {
        guard let window = NSApp.windows.first else { return }
        window.collectionBehavior.insert(.fullScreenPrimary)
        let external = NSScreen.screens.first { screen in
            let id = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID
            return id.map { CGDisplayIsBuiltin($0) == 0 } ?? false
        }
        if let screen = external ?? window.screen { window.setFrame(screen.visibleFrame, display: true) }
    }
}
