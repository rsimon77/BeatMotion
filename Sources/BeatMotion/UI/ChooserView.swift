import BubbleDiver
import FoamParade
import FruitStorm
import MotionKit
import SwiftUI

/// Az intro után: melyik játék induljon. Mindegyik plakát a játék saját, mozgó világa.
struct ChooserView: View {
    let dance: () -> Void
    let dive: () -> Void
    let fruit: () -> Void
    let foam: () -> Void

    static let titles = ["BeatMotion", "Buborékbúvár", "Gyümölcsvihar", "Habparádé"]

    /// A betűk a plakáttal nőnek, így minden cím egyforma nagy, és egy sorban elfér.
    static func titleSize(poster width: Double) -> Double { width * 0.085 }
    static func margin(poster width: Double) -> Double { width * 0.04 }

    var body: some View {
        GeometryReader { geometry in posters(width: geometry.size.width / Double(Self.titles.count)) }
            .ignoresSafeArea()
    }

    private func posters(width: Double) -> some View {
        ZStack(alignment: .top) {
            HStack(spacing: 0) {
                Button(action: dance) {
                    poster(width, 0, "Táncoljatok bármilyen zenére!", "figure.dance", Theme.sun) {
                        SongBackdrop(song: nil, dim: 0.1, playerCount: 2)
                    }
                }
                .keyboardShortcut("1", modifiers: [])
                Button(action: dive) {
                    poster(width, 1, "Tömjétek be a lékeket a tenger mélyén!", "bubbles.and.sparkles.fill", Theme.turquoise) {
                        OceanStage()
                    }
                }
                .keyboardShortcut("2", modifiers: [])
                Button(action: fruit) {
                    poster(width, 2, "Szeljétek és rúgjátok a gyümölcsöket!", "leaf.fill", Theme.gold) {
                        FruitPoster()
                    }
                }
                .keyboardShortcut("3", modifiers: [])
                Button(action: foam) {
                    poster(width, 3, "Mossátok csillogóra az ablakokat!", "sparkles", Theme.turquoise) { FoamPoster() }
                }
                .keyboardShortcut("4", modifiers: [])
            }
            .buttonStyle(PosterStyle())
            Text("Mit játsszunk?")
                .font(Theme.display(56)).neon(Theme.gold)
                .padding(.horizontal, 44).padding(.vertical, 18)
                .background(Theme.night.opacity(0.85), in: Capsule(style: .circular))
                .padding(.top, 40)
                .accessibilityAddTraits(.isHeader)
        }
    }

    private func poster(_ width: Double, _ index: Int, _ line: String, _ icon: String, _ color: Color,
                        @ViewBuilder _ world: () -> some View) -> some View {
        let title = Self.titles[index]
        return Color.clear
            .overlay { world() }
            .overlay(alignment: .bottom) {
                VStack(spacing: 14) {
                    Image(systemName: icon).font(.system(size: width * 0.17, weight: .bold)).foregroundStyle(.white).neon(color)
                        .accessibilityHidden(true)
                    Text(title).font(Theme.display(Self.titleSize(poster: width))).lineLimit(1).fixedSize().foregroundStyle(.white).neon(color, radius: 18)
                    Text(line).font(Theme.body(width * 0.058)).lineLimit(2, reservesSpace: true).multilineTextAlignment(.center).foregroundStyle(Theme.text)
                }
                .padding(.horizontal, Self.margin(poster: width)).padding(.top, 120).padding(.bottom, 70)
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
