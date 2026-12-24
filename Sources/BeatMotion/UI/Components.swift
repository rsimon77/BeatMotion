import BeatCore
import MotionKit
import QuartzCore
import SwiftUI

extension Int {
    /// Magyar tagolású pontszám: 12 450.
    var pont: String { formatted(.number.locale(Locale(identifier: "hu_HU")).grouping(.automatic)) }
}

/// A 3D pálya. Egyenlőség alapján nem épül újra, amikor a felette lévő számok változnak.
struct NeonStage: View, Equatable {
    let id: String
    let scene: @MainActor (Double) -> SceneState
    var dim = 0.0
    @Environment(\.isSnapshot) private var isSnapshot

    nonisolated static func == (a: Self, b: Self) -> Bool { a.id == b.id && a.dim == b.dim }

    var body: some View {
        ZStack {
            if isSnapshot {
                StillStage(scene: scene)
            } else {
                NeonView(scene: scene)
            }
            Theme.night.opacity(dim)
        }
        .accessibilityHidden(true)
    }
}

/// PNG-rajzoláskor a `MTKView` üres maradna, ezért a pályát képként rajzoljuk ki.
private struct StillStage: View {
    let scene: @MainActor (Double) -> SceneState

    var body: some View {
        GeometryReader { geometry in
            if let image = render(geometry.size) {
                Image(nsImage: image).resizable()
            }
        }
    }

    private func render(_ size: CGSize) -> NSImage? {
        guard size.width >= 1, size.height >= 1 else { return nil }
        let file = FileManager.default.temporaryDirectory.appending(path: "beatmotion-stage-\(UUID().uuidString).png")
        defer { try? FileManager.default.removeItem(at: file) }
        guard (try? SceneSnapshot.png(of: scene(CACurrentMediaTime()), width: Int(size.width), height: Int(size.height), at: file)) != nil,
              let data = try? Data(contentsOf: file) else { return nil }
        return NSImage(data: data)
    }
}

/// Egy zene saját világa háttérként, a bemutató jelenettel.
struct SongBackdrop: View {
    let song: Song?
    var dim = 0.6
    var playerCount = 1

    var body: some View {
        let seed = song?.seed ?? 1
        let sound = song?.sound ?? .neutral
        let isWinter = song?.isWinter ?? false
        NeonStage(id: "\(seed)-\(playerCount)-\(sound)-\(isWinter)",
                  scene: { .demo(time: $0, playerCount: playerCount, seed: seed, sound: sound,
                                 isWinter: isWinter) },
                  dim: dim)
            .equatable()
            .ignoresSafeArea()
    }
}
