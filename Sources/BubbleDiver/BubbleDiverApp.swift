import AppKit
import MotionKit
import SwiftUI

@main
enum BubbleDiverMain {
    @MainActor static func main() {
        let arguments = CommandLine.arguments
        // Rejtett kapcsoló: a képernyők PNG-be rajzolása kamera nélkül.
        if let i = arguments.firstIndex(of: "--ui-snapshots"), i + 1 < arguments.count {
            Snapshots.run(into: URL(filePath: arguments[i + 1], directoryHint: .isDirectory))
        } else {
            BubbleDiverApp.main()
        }
    }
}

struct BubbleDiverApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @State private var model = TrialModel()

    var body: some Scene {
        Window("Buborékbúvár", id: "main") {
            TrialView(model: model).frame(minWidth: 1100, minHeight: 640)
        }
        .defaultSize(width: 1680, height: 1000)
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        NSApp.activate()
        DispatchQueue.main.async { GameWindow.open() }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
}
