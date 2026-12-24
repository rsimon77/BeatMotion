import BeatCore
import QuartzCore
import SwiftUI

extension EnvironmentValues {
    /// PNG-rajzoláskor a kamera, a videó és a 3D pálya helyett helykitöltő látszik.
    @Entry var isSnapshot = false
}

extension Int {
    /// Magyar tagolású pontszám: 12 450.
    var pont: String { formatted(.number.locale(Locale(identifier: "hu_HU")).grouping(.automatic)) }
}

extension Theme {
    static let panel = Color(red: 0.118, green: 0.058, blue: 0.263).opacity(0.94)
    static let line = Color.white.opacity(0.16)
    static let soft = text.opacity(0.78)
}

struct BigButtonStyle: ButtonStyle {
    enum Kind { case primary, secondary, quiet }
    var kind = Kind.secondary
    var size: CGFloat = 24

    func makeBody(configuration: Configuration) -> some View {
        Face(configuration: configuration, kind: kind, size: size)
    }

    private struct Face: View {
        let configuration: Configuration
        let kind: Kind
        let size: CGFloat
        @Environment(\.isEnabled) private var isEnabled
        @Environment(\.isFocused) private var isFocused

        var body: some View {
            let shape = Capsule(style: .circular)
            configuration.label
                .font(Theme.body(size, .bold))
                .lineLimit(1)
                .padding(.horizontal, size * 1.1)
                .padding(.vertical, size * 0.55)
                .foregroundStyle(kind == .primary ? Theme.night : Theme.text)
                .background(fill, in: shape)
                .overlay(shape.strokeBorder(kind == .secondary ? Theme.turquoise.opacity(0.7) : .clear, lineWidth: 2))
                .overlay { if isFocused { shape.strokeBorder(.white, lineWidth: 4).padding(-6) } }
                .shadow(color: kind == .primary && isEnabled ? Theme.gold.opacity(0.6) : .clear, radius: 14)
                .contentShape(shape)
                .opacity(isEnabled ? (configuration.isPressed ? 0.7 : 1) : 0.4)
        }

        private var fill: Color {
            switch kind {
            case .primary: Theme.gold
            case .secondary: Theme.dusk
            case .quiet: .clear
            }
        }
    }
}

extension ButtonStyle where Self == BigButtonStyle {
    static var big: BigButtonStyle { BigButtonStyle() }
    static var primary: BigButtonStyle { BigButtonStyle(kind: .primary, size: 28) }
    static var quiet: BigButtonStyle { BigButtonStyle(kind: .quiet, size: 22) }
}

extension View {
    /// Sötét lap neoncső-kerettel.
    func panel(padding: CGFloat = 28, border: Color = Theme.line) -> some View {
        self.padding(padding)
            .background(Theme.panel, in: RoundedRectangle(cornerRadius: 28))
            .overlay(RoundedRectangle(cornerRadius: 28).strokeBorder(border, lineWidth: 2)
                .shadow(color: border, radius: 9))
    }

    /// Neonfelirat: színes derengés a betűk körül.
    func neon(_ color: Color, radius: CGFloat = 12) -> some View {
        shadow(color: color.opacity(0.9), radius: radius / 3).shadow(color: color.opacity(0.6), radius: radius)
    }
}

/// Vastag, jól látható folyamatjelző.
struct Meter: View {
    var value: Double
    var color: Color
    var label: String

    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                Capsule().fill(.white.opacity(0.14))
                Capsule().fill(color).frame(width: max(0, min(1, value)) * geometry.size.width)
            }
        }
        .frame(height: 18)
        .accessibilityElement()
        .accessibilityLabel(label)
        .accessibilityValue("\(Int(value * 100)) százalék")
    }
}

/// Középre igazított üzenet gombokkal: hibák, engedélyek, szünet.
struct MessageCard<Actions: View>: View {
    var title: String
    var message: String?
    @ViewBuilder var actions: Actions

    var body: some View {
        VStack(spacing: 24) {
            Text(title).font(Theme.display(44)).multilineTextAlignment(.center).minimumScaleFactor(0.6)
            if let message {
                Text(message).font(Theme.body(24)).foregroundStyle(Theme.soft)
                    .multilineTextAlignment(.center).lineSpacing(4).fixedSize(horizontal: false, vertical: true)
            }
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 20) { actions }
                VStack(spacing: 16) { actions }
            }
        }
        .frame(maxWidth: 720)
        .panel(padding: 40, border: Theme.sun)
        .padding(32)
    }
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

/// Ébren tartja a kijelzőt, amíg a nézet látszik.
private struct KeepAwake: ViewModifier {
    @State private var token: (any NSObjectProtocol)?

    func body(content: Content) -> some View {
        content
            .onAppear {
                guard token == nil else { return }
                token = ProcessInfo.processInfo.beginActivity(
                    options: [.userInitiated, .idleDisplaySleepDisabled], reason: "Tánc közben ne aludjon el a kijelző")
            }
            .onDisappear {
                if let token { ProcessInfo.processInfo.endActivity(token) }
                token = nil
            }
    }
}

extension View {
    func keepsDisplayAwake() -> some View { modifier(KeepAwake()) }
}
