import AppKit
import BubbleDiver
import MotionKit
import SwiftUI

@main
enum BeatMotionMain {
    @MainActor static func main() {
        let arguments = CommandLine.arguments
        // Rejtett kapcsoló: a képernyők PNG-be rajzolása kamera és hangfigyelés nélkül.
        if let i = arguments.firstIndex(of: "--ui-snapshots"), i + 1 < arguments.count {
            UISnapshots.run(into: URL(filePath: arguments[i + 1], directoryHint: .isDirectory),
                            only: i + 2 < arguments.count ? arguments[i + 2] : nil)
        } else if let i = arguments.firstIndex(of: "--obstacle-snapshots"), i + 1 < arguments.count {
            UISnapshots.obstacles(into: URL(filePath: arguments[i + 1]),
                                  only: i + 2 < arguments.count ? arguments[i + 2] : nil)
        } else if let i = arguments.firstIndex(of: "--bubble-snapshots"), i + 1 < arguments.count {
            BubbleSnapshots.run(into: URL(filePath: arguments[i + 1], directoryHint: .isDirectory))
        } else if let i = arguments.firstIndex(of: "--demo-video"), i + 3 < arguments.count,
                  let first = Int(arguments[i + 2]), let count = Int(arguments[i + 3]) {
            // Rejtett kapcsoló: `dance` vagy `dive`, az első képkocka és a darabszám; nyers képek a kimenetre.
            DemoVideo.frames(of: arguments[i + 1], first..<first + count)
        } else if let i = arguments.firstIndex(of: "--demo-sound"), i + 2 < arguments.count {
            DemoVideo.sound(of: arguments[i + 1], into: URL(filePath: arguments[i + 2]))
        } else if let i = arguments.firstIndex(of: "--analyze"), i + 2 < arguments.count {
            // Rejtett kapcsoló: egy klip végighallgatása halkan, a teljes ritmus elmentése a zenetárba.
            ClipAnalysis.run(videoID: arguments[i + 1], report: URL(filePath: arguments[i + 2]),
                             start: i + 3 < arguments.count ? Double(arguments[i + 3]) ?? 0 : 0,
                             end: i + 4 < arguments.count ? Double(arguments[i + 4]) : nil,
                             isPatch: arguments.contains("--patch"))
        } else if let unknown = arguments.dropFirst().first(where: { $0.hasPrefix("--") }) {
            // Elgépelt vagy hiányos kapcsolóra ne nyíljon meg a játék.
            FileHandle.standardError.write(Data("Ismeretlen vagy hiányos kapcsoló: \(unknown)\n".utf8))
            exit(2)
        } else {
            BeatMotionApp.main()
        }
    }
}

struct BeatMotionApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @State private var model = AppModel(playsIntro: true)

    var body: some Scene {
        Window("BeatMotion", id: "main") {
            RootView(model: model)
                .frame(minWidth: 1200, minHeight: 720)
                .onAppear { delegate.onQuit = { model.close() } }
        }
        .defaultSize(width: 1680, height: 1000)
        .commands {
            CommandGroup(replacing: .appSettings) {
                Button("Beállítások…") { model.showSettings = true }
                    .keyboardShortcut(",")
                    .disabled(!model.isHome || model.isAskingNames)
            }
            CommandGroup(replacing: .newItem) {
                Button("Fájl kiválasztása…") { model.showFileImporter = true }
                    .keyboardShortcut("o")
                    .disabled(!model.isHome || model.isAskingNames)
            }
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    /// Kilépéskor is elmentjük, amit a zenéről megtudtunk.
    var onQuit: (() -> Void)?

    func applicationWillTerminate(_ notification: Notification) { onQuit?() }

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Csomag nélkül (swift run) is rendes, előtérbe hozható alkalmazás legyen.
        NSApp.setActivationPolicy(.regular)
        NSApp.activate()
        DispatchQueue.main.async {
            GameWindow.open()
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
}
