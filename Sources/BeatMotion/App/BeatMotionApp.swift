import AppKit
import BubbleDiver
import FoamParade
import FruitStorm
import MotionKit
import SwiftUI

/// A parancssori kapcsolók; a rejtett kapcsolók képet, videót vagy elemzést készítenek.
enum Command: Equatable {
    case uiSnapshots(String, only: String?)
    case obstacleSnapshots(String, only: String?)
    case bubbleSnapshots(String)
    case fruitSnapshots(String)
    case foamSnapshots(String)
    case demoVideo(String, first: Int, count: Int)
    case demoSound(String, into: String)
    case analyze(videoID: String, report: String, start: Double, end: Double?, isPatch: Bool)
    case videoProbe(videoID: String, report: String)
    /// Elgépelt vagy hiányos kapcsoló.
    case unknown(String)
    case app

    static let unknownExitCode: Int32 = 2

    init(_ arguments: [String]) {
        func argument(_ i: Int) -> String? { i < arguments.count ? arguments[i] : nil }
        if let i = arguments.firstIndex(of: "--ui-snapshots"), let path = argument(i + 1) {
            self = .uiSnapshots(path, only: argument(i + 2))
        } else if let i = arguments.firstIndex(of: "--obstacle-snapshots"), let path = argument(i + 1) {
            self = .obstacleSnapshots(path, only: argument(i + 2))
        } else if let i = arguments.firstIndex(of: "--bubble-snapshots"), let path = argument(i + 1) {
            self = .bubbleSnapshots(path)
        } else if let i = arguments.firstIndex(of: "--fruit-snapshots"), let path = argument(i + 1) {
            self = .fruitSnapshots(path)
        } else if let i = arguments.firstIndex(of: "--foam-snapshots"), let path = argument(i + 1) {
            self = .foamSnapshots(path)
        } else if let i = arguments.firstIndex(of: "--demo-video"), i + 3 < arguments.count,
                  let first = Int(arguments[i + 2]), let count = Int(arguments[i + 3]) {
            self = .demoVideo(arguments[i + 1], first: first, count: count)
        } else if let i = arguments.firstIndex(of: "--demo-sound"), i + 2 < arguments.count {
            self = .demoSound(arguments[i + 1], into: arguments[i + 2])
        } else if let i = arguments.firstIndex(of: "--analyze"), i + 2 < arguments.count {
            self = .analyze(videoID: arguments[i + 1], report: arguments[i + 2], start: argument(i + 3).flatMap(Double.init) ?? 0,
                            end: argument(i + 4).flatMap(Double.init), isPatch: arguments.contains("--patch"))
        } else if let i = arguments.firstIndex(of: "--video-probe"), i + 2 < arguments.count {
            self = .videoProbe(videoID: arguments[i + 1], report: arguments[i + 2])
        } else if let unknown = arguments.dropFirst().first(where: { $0.hasPrefix("--") }) {
            self = .unknown(unknown)
        } else {
            self = .app
        }
    }
}

@main
enum BeatMotionMain {
    @MainActor static func main() {
        switch Command(CommandLine.arguments) {
        // Rejtett kapcsoló: a képernyők PNG-be rajzolása kamera és hangfigyelés nélkül.
        case .uiSnapshots(let path, let only):
            UISnapshots.run(into: URL(filePath: path, directoryHint: .isDirectory), only: only)
        case .obstacleSnapshots(let path, let only):
            UISnapshots.obstacles(into: URL(filePath: path), only: only)
        case .bubbleSnapshots(let path):
            BubbleSnapshots.run(into: URL(filePath: path, directoryHint: .isDirectory))
        case .fruitSnapshots(let path):
            FruitSnapshots.run(into: URL(filePath: path, directoryHint: .isDirectory))
        case .foamSnapshots(let path):
            FoamSnapshots.run(into: URL(filePath: path, directoryHint: .isDirectory))
        // Rejtett kapcsoló: `dance`, `dive` vagy `fruit`, az első képkocka és a darabszám; nyers képek a kimenetre.
        case .demoVideo(let game, let first, let count):
            DemoVideo.frames(of: game, first..<first + count)
        case .demoSound(let game, let path):
            DemoVideo.sound(of: game, into: URL(filePath: path))
        // Rejtett kapcsoló: egy klip végighallgatása halkan, a teljes ritmus elmentése a zenetárba.
        case .analyze(let videoID, let report, let start, let end, let isPatch):
            ClipAnalysis.run(videoID: videoID, report: URL(filePath: report), start: start, end: end, isPatch: isPatch)
        // Rejtett kapcsoló: hozzáfér-e az app a lejátszó képéhez; csak számokat ír ki.
        case .videoProbe(let videoID, let report):
            VideoProbe.run(videoID: videoID, report: URL(filePath: report))
        // Elgépelt vagy hiányos kapcsolóra ne nyíljon meg a játék.
        case .unknown(let flag):
            FileHandle.standardError.write(Data("Ismeretlen vagy hiányos kapcsoló: \(flag)\n".utf8))
            exit(Command.unknownExitCode)
        case .app:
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
