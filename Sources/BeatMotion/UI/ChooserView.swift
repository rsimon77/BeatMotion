import BubbleDiver
import FruitStorm
import MotionKit
import SwiftUI

/// Az intro után: melyik játék induljon. Mindhárom plakát a játék saját, mozgó világa.
struct ChooserView: View {
    let dance: () -> Void
    let dive: () -> Void
    let fruit: () -> Void

    var body: some View {
        ZStack(alignment: .top) {
            HStack(spacing: 0) {
                Button(action: dance) {
                    poster("BeatMotion", "Táncoljatok bármilyen zenére!", "figure.dance", Theme.sun) {
                        SongBackdrop(song: nil, dim: 0.1, playerCount: 2)
                    }
                }
                .keyboardShortcut("1", modifiers: [])
                Button(action: dive) {
                    poster("Buborékbúvár", "Tömjétek be a lékeket a tenger mélyén!", "bubbles.and.sparkles.fill", Theme.turquoise) {
                        OceanStage()
                    }
                }
                .keyboardShortcut("2", modifiers: [])
                Button(action: fruit) {
                    poster("Gyümölcsvihar", "Szeljétek és rúgjátok a gyümölcsöket!", "leaf.fill", Theme.gold) {
                        FruitPoster()
                    }
                }
                .keyboardShortcut("3", modifiers: [])
            }
            .buttonStyle(PosterStyle())
            Text("Mit játsszunk?")
                .font(Theme.display(56)).neon(Theme.gold)
                .padding(.horizontal, 44).padding(.vertical, 18)
                .background(Theme.night.opacity(0.85), in: Capsule(style: .circular))
                .padding(.top, 40)
                .accessibilityAddTraits(.isHeader)
        }
        .ignoresSafeArea()
    }

    private func poster(_ title: String, _ line: String, _ icon: String, _ color: Color,
                        @ViewBuilder _ world: () -> some View) -> some View {
        Color.clear
            .overlay { world() }
            .overlay(alignment: .bottom) {
                VStack(spacing: 14) {
                    Image(systemName: icon).font(.system(size: 84, weight: .bold)).foregroundStyle(.white).neon(color)
                        .accessibilityHidden(true)
                    Text(title).font(Theme.display(72)).lineLimit(1).minimumScaleFactor(0.5).foregroundStyle(.white).neon(color, radius: 18)
                    Text(line).font(Theme.body(30)).lineLimit(1).minimumScaleFactor(0.6).foregroundStyle(Theme.text)
                }
                .padding(.horizontal, 40).padding(.top, 120).padding(.bottom, 70)
                .frame(maxWidth: .infinity)
                .background(LinearGradient(colors: [.clear, Theme.night.opacity(0.85), Theme.night], startPoint: .top, endPoint: .bottom))
            }
            .clipped()
            .contentShape(Rectangle())
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(title). \(line)")
    }
}

/// A plakát széle kiemelkedik, ha rajta az egér vagy a billentyűzet.
private struct PosterStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View { Face(configuration: configuration) }

    private struct Face: View {
        let configuration: Configuration
        @Environment(\.isFocused) private var isFocused
        @State private var isHovered = false

        var body: some View {
            configuration.label
                .overlay { Rectangle().strokeBorder(Theme.gold, lineWidth: 10).opacity(isFocused || isHovered ? 1 : 0) }
                .opacity(configuration.isPressed ? 0.8 : 1)
                .onHover { isHovered = $0 }
        }
    }
}
