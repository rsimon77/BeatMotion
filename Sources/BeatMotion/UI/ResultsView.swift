import BeatCore
import SwiftUI

struct ResultsView: View {
    let players: [HUDData]
    var again: () -> Void = {}
    var other: () -> Void = {}
    @Environment(\.isSnapshot) private var isSnapshot

    var body: some View {
        if isSnapshot {
            content.frame(maxHeight: .infinity)
        } else {
            // Kis ablakban görgethető, nagyban középen áll.
            GeometryReader { geometry in
                ScrollView { content.frame(minHeight: geometry.size.height) }
            }
        }
    }

    private var content: some View {
        VStack(spacing: 24) {
            VStack(spacing: 8) {
                Image(systemName: "trophy.fill").font(.system(size: 64)).foregroundStyle(Theme.gold)
                    .neon(Theme.gold, radius: 20)
                    .accessibilityHidden(true)
                Text(headline).font(Theme.display(52)).multilineTextAlignment(.center)
                    .foregroundStyle(winner?.id.color ?? Theme.gold).minimumScaleFactor(0.5)
                    .neon(winner?.id.color ?? Theme.sun, radius: 18)
                    .accessibilityAddTraits(.isHeader)
                Text(players.count > 1 ? "Mindketten nagyot táncoltatok!" : "Nagyot táncoltál!")
                    .font(Theme.body(26))
            }
            HStack(alignment: .top, spacing: 20) {
                ForEach(players) { card($0) }
            }
            .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 20) {
                Button("Még egyszer", action: again).buttonStyle(.primary).keyboardShortcut(.defaultAction)
                Button("Másik zene", action: other).buttonStyle(.big).keyboardShortcut(.cancelAction)
            }
        }
        .padding(24)
        .frame(maxWidth: .infinity)
    }

    private var winner: HUDData? {
        guard players.count == 2, players[0].score != players[1].score else { return nil }
        return players.max { $0.score < $1.score }
    }

    private var headline: String {
        if let winner { return "\(winner.id.rawValue) nyert!" }
        if players.count == 2 { return "Döntetlen!" }
        return "Szép volt, \(players.first?.id.rawValue ?? "")!"
    }

    private func card(_ player: HUDData) -> some View {
        VStack(spacing: 12) {
            Text(player.id.rawValue).font(Theme.display(30)).foregroundStyle(player.id.color)
            Text(player.score.pont).font(Theme.display(56)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.5)
            Text("Új rekord!")
                .font(Theme.body(24, .heavy)).foregroundStyle(Theme.night)
                .padding(.horizontal, 18).padding(.vertical, 6)
                .background(Theme.gold, in: Capsule())
                .opacity(player.isRecord ? 1 : 0)
                .accessibilityHidden(!player.isRecord)
            VStack(spacing: 6) {
                row(player.hasFinishedLevels ? "Mind a 3 fokozat kész!" : "Elért fokozat", player.difficulty.level, player.id.color)
                row("Leghosszabb COMBO", player.bestCombo, Theme.gold)
                Divider()
                ForEach(Grade.allCases, id: \.self) { grade in
                    row(Praise.title(of: grade), player.counts[grade] ?? 0, grade.color)
                }
            }
        }
        .frame(maxWidth: 360, maxHeight: .infinity, alignment: .top)
        .panel(padding: 22, border: player.id.color)
        .accessibilityElement(children: .combine)
    }

    private func row(_ label: String, _ value: Int, _ color: Color) -> some View {
        HStack {
            Text(label).foregroundStyle(color)
            Spacer(minLength: 8)
            Text("\(value)").monospacedDigit()
        }
        .font(Theme.body(22, .bold))
        .lineLimit(1)
    }
}
