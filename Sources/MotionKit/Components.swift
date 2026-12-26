import BeatCore
import SwiftUI

extension EnvironmentValues {
    /// PNG-rajzoláskor a kamera, a videó és a 3D pálya helyett helykitöltő látszik.
    @Entry package var isSnapshot = false
    /// Demóvideó képkockája: ilyenkor az állóképek is haladnak az idővel.
    @Entry package var demoFrame: DemoFrame?
}

package struct DemoFrame {
    /// A videó kezdete óta eltelt idő.
    package var time: Double
    /// A kamerakép helyén látszó alakok, a kamera koordinátáiban.
    package var outlines: [Outline]

    package init(time: Double, outlines: [Outline] = []) {
        self.time = time
        self.outlines = outlines
    }
}

package struct BigButtonStyle: ButtonStyle {
    package enum Kind { case primary, secondary, quiet }
    var kind = Kind.secondary
    var size: CGFloat = 24

    package init(kind: Kind = .secondary, size: CGFloat = 24) {
        self.kind = kind
        self.size = size
    }

    package func makeBody(configuration: Configuration) -> some View {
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
    package static var big: BigButtonStyle { BigButtonStyle() }
    package static var primary: BigButtonStyle { BigButtonStyle(kind: .primary, size: 28) }
    package static var quiet: BigButtonStyle { BigButtonStyle(kind: .quiet, size: 22) }
}

extension View {
    /// Sötét lap neoncső-kerettel.
    package func panel(padding: CGFloat = 28, border: Color = Theme.line) -> some View {
        self.padding(padding)
            .background(Theme.panel, in: RoundedRectangle(cornerRadius: 28))
            .overlay(RoundedRectangle(cornerRadius: 28).strokeBorder(border, lineWidth: 2)
                .shadow(color: border, radius: 9))
    }

    /// Neonfelirat: színes derengés a betűk körül.
    package func neon(_ color: Color, radius: CGFloat = 12) -> some View {
        shadow(color: color.opacity(0.9), radius: radius / 3).shadow(color: color.opacity(0.6), radius: radius)
    }
}

/// Vastag, jól látható folyamatjelző.
package struct Meter: View {
    var value: Double
    var color: Color
    var label: String

    package init(value: Double, color: Color, label: String) {
        self.value = value
        self.color = color
        self.label = label
    }

    package var body: some View {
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
package struct MessageCard<Actions: View>: View {
    var title: String
    var message: String?
    var actions: Actions

    package init(title: String, message: String? = nil, @ViewBuilder actions: () -> Actions) {
        self.title = title
        self.message = message
        self.actions = actions()
    }

    package var body: some View {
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
    package func keepsDisplayAwake() -> some View { modifier(KeepAwake()) }
}

/// Választható lehetőség: a kiválasztott a szín teljes erejével világít.
package struct ChoiceStyle: ButtonStyle {
    let color: Color
    let isOn: Bool
    let size: CGFloat

    package init(color: Color, isOn: Bool, size: CGFloat) {
        self.color = color
        self.isOn = isOn
        self.size = size
    }

    package func makeBody(configuration: Configuration) -> some View {
        Face(configuration: configuration, color: color, isOn: isOn, size: size)
    }

    private struct Face: View {
        let configuration: Configuration
        let color: Color
        let isOn: Bool
        let size: CGFloat
        @Environment(\.isFocused) private var isFocused

        var body: some View {
            configuration.label
                .font(Theme.body(size, .bold))
                .lineLimit(1)
                .padding(.vertical, size * 0.5)
                .padding(.horizontal, 8)
                .foregroundStyle(isOn ? Theme.night : Theme.text)
                .background(isOn ? color : Theme.night, in: Capsule(style: .circular))
                .overlay(Capsule(style: .circular).strokeBorder(color.opacity(0.7), lineWidth: 2))
                .overlay { if isFocused { Capsule(style: .circular).strokeBorder(.white, lineWidth: 4).padding(-4) } }
                .opacity(configuration.isPressed ? 0.7 : 1)
                .contentShape(Capsule(style: .circular))
        }
    }
}

/// 1920×1080-ra tervezett tartalom, kisebb ablakban arányosan kicsinyítve.
package struct Fitted<Content: View>: View {
    private let content: Content

    package init(@ViewBuilder content: () -> Content) { self.content = content() }

    package var body: some View {
        GeometryReader { geometry in
            let scale = min(geometry.size.width / 1920, geometry.size.height / 1080)
            content
                .frame(width: geometry.size.width / scale, height: geometry.size.height / scale)
                .scaleEffect(scale)
                .frame(width: geometry.size.width, height: geometry.size.height)
        }
    }
}

extension View {
    /// Sötét alátét színes kerettel, hogy minden háttér előtt olvasható legyen.
    package func plate(_ ink: Color, border: Color) -> some View {
        padding(.horizontal, 26).padding(.vertical, 12)
            .background(ink.opacity(0.82), in: RoundedRectangle(cornerRadius: 26))
            .overlay(RoundedRectangle(cornerRadius: 26).strokeBorder(border, lineWidth: 4))
    }
}

extension Outline {
    /// A hurkok egyesítve egy tömör alakot adnak, így nem maradhat rajta lyuk.
    package func solidPath(_ point: (SIMD2<Double>) -> CGPoint) -> Path {
        var shape = Path()
        for loop in loops where loop.count > 2 {
            var path = Path()
            path.addLines(loop.map(point))
            path.closeSubpath()
            shape = shape.isEmpty ? path : shape.union(path)
        }
        return shape
    }
}
