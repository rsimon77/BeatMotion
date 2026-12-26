import BeatCore
import FoamCore
import MotionKit
import SwiftUI

/// Játék közbeni feliratok: fent középen az emelet, a pont és a közös idő, két oldalt játékosonként a teendő.
struct FoamHUD: View {
    struct Task: Equatable {
        var text: String, icon: String
        /// Rendkívüli teendő: arany kerettel.
        var isUrgent = false
    }

    let game: FoamGame
    let name: (Int) -> String?

    init(game: FoamGame, name: @escaping (Int) -> String?) {
        self.game = game
        self.name = name
    }

    /// Mit csináljon most a játékos.
    static func task(_ game: FoamGame, _ player: Int) -> Task {
        guard game.isHere[player] else { return Task(text: "Gyere vissza a képbe!", icon: "figure.walk", isUrgent: true) }
        let pane = game.panes[player]
        switch game.phase {
        case .rising: return Task(text: "Irány a következő emelet!", icon: "arrow.up")
        case .finished: return Task(text: "Szép munka!", icon: "sparkles")
        case .washing where game.gust != nil:
            return game.hasDucked[player] ? Task(text: "Ügyes!", icon: "checkmark") : Task(text: "Guggolj!", icon: "arrow.down", isUrgent: true)
        case _ where game.isAway[player]: return Task(text: "A következő ablaknál folytatod!", icon: "hourglass")
        case .bigPull:
            return game.hasPulled[player] ? Task(text: "Szép munka!", icon: "sparkles")
                : Task(text: "Kezek fel, aztán húzd le!", icon: "arrow.up.and.down", isUrgent: true)
        case .washing: break
        }
        switch pane.stage {
        case .foam:
            if game.pigeon?.player == player { return Task(text: "Hessegesd el a galambot!", icon: "bird.fill", isUrgent: true) }
            if pane.wetness == 0, !game.pedals[player].isEmpty { return Task(text: "Taposs a pedálra!", icon: "shoe.fill", isUrgent: true) }
            // Ha a hab már majdnem elég, a folt van hátra.
            if pane.progress >= 0.75, let stain = pane.stains.first(where: { !$0.isDone }) { return task(stain.kind) }
            return Task(text: "Habozz!", icon: "bubbles.and.sparkles.fill")
        case .wipe: return Task(text: "Húzd le!", icon: "arrow.down.to.line")
        case .waiting: return Task(text: "Szép munka! Pukkaszd a buborékokat!", icon: "sparkles")
        case .rinsed: return Task(text: "Szép munka!", icon: "sparkles")
        }
    }

    private static func task(_ kind: StainKind) -> Task {
        switch kind {
        case .mud: Task(text: "Dörzsöld le a sarat!", icon: "hand.raised.fill")
        case .dropping: Task(text: "Dörzsöld oda-vissza a pöttyöt!", icon: "arrow.left.arrow.right")
        case .web: Task(text: "Suhints a pókhálóra!", icon: "wind")
        case .sticker: Task(text: "Fogd meg a matrica sarkát, és húzd!", icon: "hand.draw.fill")
        }
    }

    /// A játékosok a színpadon balról jobbra.
    static func order(_ homes: [Double]) -> [Int] { homes.indices.sorted { homes[$0] < homes[$1] } }

    var body: some View {
        ZStack {
            VStack {
                HStack(alignment: .top) {
                    plate(order[0]).frame(width: 520, alignment: .leading)
                    Spacer(minLength: 0)
                    middle
                    Spacer(minLength: 0)
                    Group { if order.count > 1 { plate(order[1]) } }.frame(width: 520, alignment: .trailing)
                }
                .padding(.horizontal, 24).padding(.top, 18)
                Spacer()
            }
            // Egyedül a tábla oldalt van, hogy a játékost ne takarja.
            if game.gust != nil { gust.frame(maxWidth: .infinity, alignment: order.count > 1 ? .center : .trailing).padding(.horizontal, 24) }
        }
    }

    private var middle: some View {
        VStack(spacing: 8) {
            HStack(spacing: 30) {
                Text("\(game.window + 1). emelet").font(Theme.display(38))
                Text("\(game.score.formatted(.number.locale(Locale(identifier: "hu_HU")))) pont").font(Theme.display(46)).foregroundStyle(Theme.gold).monospacedDigit()
            }
            .lineLimit(1).fixedSize()
            HStack(spacing: 14) {
                Image(systemName: "clock.fill").font(.system(size: 26, weight: .bold)).accessibilityHidden(true)
                GeometryReader { box in
                    let share = min(1, max(0, game.remaining / game.difficulty.time(players: game.stage.homes.count)))
                    ZStack(alignment: .leading) {
                        Capsule().fill(.white.opacity(0.18))
                        Capsule().fill(game.remaining > 10 ? Theme.turquoise : Theme.sun).frame(width: max(18, box.size.width * share))
                    }
                }
                .frame(width: 380, height: 18)
                .accessibilityElement()
                .accessibilityLabel("Hátralévő idő")
                .accessibilityValue("\(Int(game.remaining.rounded(.up))) másodperc")
                if game.window > 0 {
                    HStack(spacing: 4) {
                        ForEach(1...3, id: \.self) { i in
                            Image(systemName: i <= game.stars ? "star.fill" : "star").font(.system(size: 26, weight: .bold))
                                .foregroundStyle(i <= game.stars ? Theme.gold : Theme.soft)
                        }
                    }
                    .accessibilityElement(children: .ignore).accessibilityLabel("\(game.stars) csillag")
                }
            }
        }
        .plate(FoamArt.ink, border: Theme.gold)
    }

    private func plate(_ player: Int) -> some View {
        let color = FoamGameStage.colors[player % 2], task = Self.task(game, player), pane = game.panes[player]
        return VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 16) {
                Text(name(player) ?? "\(player + 1). játékos").font(Theme.display(32)).foregroundStyle(color).lineLimit(1).minimumScaleFactor(0.6)
                Spacer(minLength: 0)
                if game.phase == .washing, pane.stage == .foam, !game.pedals[player].isEmpty { sponge(pane.wetness) }
            }
            HStack(spacing: 14) {
                Image(systemName: task.icon).font(.system(size: 34, weight: .black)).foregroundStyle(task.isUrgent ? Theme.gold : .white).frame(width: 48)
                Text(task.text).font(Theme.display(34)).foregroundStyle(task.isUrgent ? Theme.gold : .white)
                    .lineLimit(2).minimumScaleFactor(0.6).fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(width: 440, alignment: .leading)
        .plate(FoamArt.ink, border: task.isUrgent ? Theme.gold : color)
        .accessibilityElement(children: .combine)
    }

    /// Mennyi víz van a szivacsban.
    private func sponge(_ wetness: Double) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "drop.fill").font(.system(size: 22, weight: .bold)).foregroundStyle(wetness > 0 ? Theme.turquoise : Theme.soft)
            ZStack(alignment: .leading) {
                Capsule().fill(.white.opacity(0.18))
                Capsule().fill(Theme.turquoise).frame(width: 90 * wetness)
            }
            .frame(width: 90, height: 12)
        }
        .accessibilityElement(children: .ignore).accessibilityLabel("A szivacs vize \(Int((wetness * 100).rounded())) százalék")
    }

    private var order: [Int] { Self.order(game.stage.homes) }

    private var gust: some View {
        VStack(spacing: 10) {
            Text("Jön a szél!").font(Theme.display(56)).foregroundStyle(.white)
            Text("Guggolj!").font(Theme.display(order.count > 1 ? 104 : 84)).foregroundStyle(Theme.gold)
            Image(systemName: "arrow.down").font(.system(size: 120, weight: .black)).foregroundStyle(Theme.gold)
        }
        .panel(padding: 34, border: Theme.gold)
        .accessibilityElement(children: .combine)
    }
}
