import BeatCore
import MotionKit
import SwiftUI

/// Egy játékos kijelzőjének adatai, sima értékekként.
struct HUDData: Identifiable {
    var id: PlayerID
    var name: String
    var score = 0
    var combo = 0
    var bestCombo = 0
    var counts: [Grade: Int] = [:]
    var grade: Grade?
    /// Az utolsó mozdulatért kapott pont.
    var points = 0
    /// Ebből ennyi a vicces alakzatért járó külön pont.
    var bonus = 0
    var judgementCount = 0
    var nextMove: Move?
    /// Közeledő hosszú akadály; a mozdulat helyett ez látszik.
    var nextHold: HoldKind?
    var isVisible = true
    var calibration = 1.0
    var legsVisible = true
    var isRecord = false
    var difficulty = Difficulty.kids
    /// `nil`, ha nincs automatikus szintváltás: ilyenkor nincs mit tölteni.
    var levelProgress: Double?
    var hasFinishedLevels = false

    @MainActor init(_ state: GameSession.PlayerState) {
        id = state.id
        name = state.name
        score = state.judge.score
        combo = state.judge.combo
        bestCombo = state.judge.bestCombo
        counts = state.judge.counts
        grade = state.lastJudgement?.grade
        points = state.lastJudgement?.points ?? 0
        bonus = state.lastJudgement?.bonus ?? 0
        judgementCount = state.judgementCount
        nextMove = state.nextMove
        nextHold = state.nextHold
        isVisible = state.isVisible
        calibration = state.calibration
        legsVisible = state.legsVisible
        isRecord = state.isRecord
        difficulty = state.difficulty
        levelProgress = state.levelProgress
        hasFinishedLevels = state.hasFinishedLevels
    }

    init(id: PlayerID, name: String) { self.id = id; self.name = name }
}

extension HoldKind {
    /// A kijelző ábrája és az irány színe.
    var sign: (symbol: String, side: BodySide) {
        switch self {
        case .wallLeft: ("arrow.right", .right)
        case .wallRight: ("arrow.left", .left)
        case .wallBoth: ("arrow.right.and.line.vertical.and.arrow.left", .both)
        case .block: ("arrow.left.and.right", .both)
        case .beam: ("arrow.down", .both)
        case .stripLeft: ("arrow.down.left", .left)
        case .stripRight: ("arrow.down.right", .right)
        }
    }
}

extension Grade {
    var color: Color {
        switch self {
        case .perfect: Theme.gold
        case .great: Theme.turquoise
        case .good: Color(red: 0.55, green: 0.86, blue: 0.45)
        case .ok: Theme.text
        case .miss: Theme.sun
        }
    }
}

/// Név, pont, COMBO, a következő mozdulat és a minősítés, egymás alatt a saját oldalon.
struct PlayerHUD: View {
    let data: HUDData
    /// Jobb oldali játékosnál a szöveg jobbra zárt.
    let alignment: HorizontalAlignment

    var body: some View {
        VStack(alignment: alignment, spacing: 12) {
            VStack(alignment: alignment, spacing: 2) {
                Text(data.name).font(Theme.display(28)).lineLimit(1).minimumScaleFactor(0.6).foregroundStyle(data.id.color)
                Text(data.score.pont).font(Theme.display(52)).monospacedDigit()
                    .lineLimit(1).minimumScaleFactor(0.6)
                Text(data.hasFinishedLevels ? "Mind a 3 fokozat kész!" : "\(data.difficulty.level). fokozat: \(data.difficulty.title.lowercased())")
                    .font(Theme.body(22, .bold)).lineLimit(1).minimumScaleFactor(0.6)
                if let progress = data.levelProgress {
                    Meter(value: data.hasFinishedLevels ? 1 : progress, color: data.id.color,
                          label: "\(data.difficulty.level). fokozat teljesítése")
                        .frame(width: 220)
                }
                if data.combo > 1 {
                    let multiplier = Judge.multiplier(for: data.combo)
                    Text("COMBO \(data.combo)" + (multiplier > 1
                         ? "  ×\(multiplier.formatted(.number.locale(Locale(identifier: "hu_HU"))))" : ""))
                        .font(Theme.body(28, .heavy)).foregroundStyle(Theme.gold).monospacedDigit()
                        .lineLimit(1).minimumScaleFactor(0.6)
                }
            }
            .panel(padding: 18, border: data.id.color)
            .accessibilityElement(children: .combine)

            if !data.isVisible {
                note("Nem látlak. Lépj vissza a kamera elé!")
            } else if !data.legsVisible {
                note("A lábad nem látszik, ezért a terpesz és a guggolás kimarad.")
            }

            // Minden felül marad: alul van a célvonal és a beállandó alakok.
            if let hold = data.nextHold {
                nextCard(title: hold.title) {
                    let (symbol, side) = hold.sign
                    Image(systemName: symbol).font(.system(size: 72, weight: .black)).foregroundStyle(side.color)
                        .neon(side.color)
                }
            } else if let move = data.nextMove {
                // a mozdulat ábrája az oldal színében, a keret a játékoséban
                nextCard(title: move.title) {
                    MovePictogram(move: move, color: BodySide(move).color).neon(BodySide(move).color)
                }
            }
            if let grade = data.grade {
                JudgementText(grade: grade, points: data.points, bonus: data.bonus, combo: data.combo,
                              count: data.judgementCount, alignment: alignment)
            }
        }
        .frame(maxWidth: 360, maxHeight: .infinity, alignment: Alignment(horizontal: alignment, vertical: .top))
    }

    private func nextCard(title: String, @ViewBuilder picture: () -> some View) -> some View {
        VStack(spacing: 4) {
            picture().frame(width: 96, height: 96)
            Text(title).font(Theme.display(26)).lineLimit(1).minimumScaleFactor(0.6)
        }
        .frame(width: 210)
        .panel(padding: 12, border: data.id.color)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(data.name), következő mozdulat: \(title)")
    }

    private func note(_ text: String) -> some View {
        Text(text).font(Theme.body(20, .bold)).multilineTextAlignment(alignment == .leading ? .leading : .trailing)
            .fixedSize(horizontal: false, vertical: true)
            .panel(padding: 14, border: Theme.sun)
    }
}

/// Minden új minősítésnél felugrik, majd halványan eltűnik.
private struct JudgementText: View {
    let grade: Grade
    let points: Int
    let bonus: Int
    let combo: Int
    let count: Int
    let alignment: HorizontalAlignment
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isSnapshot) private var isSnapshot
    @State private var shownCount = -1
    @State private var isBig = false

    var body: some View {
        let isSpecial = grade != .miss && Praise.streak(combo) != nil
        let color = isSpecial ? Theme.gold : grade.color
        VStack(alignment: alignment, spacing: 0) {
            // Keskeny ablakban kisebb betűvel, de mindig teljes szöveggel.
            ViewThatFits(in: .horizontal) {
                ForEach(isSpecial ? [58.0, 46, 36, 28] : [46.0, 36, 28], id: \.self) { size in
                    Text(Praise.text(for: grade, count: count, combo: combo))
                        .font(Theme.display(size)).fixedSize()
                }
            }
            .neon(color, radius: isSpecial ? 26 : 18)
            if points > 0 { Text("+\((points - bonus).pont)").font(Theme.display(34)).monospacedDigit() }
            if bonus > 0 {
                Text("\(Praise.funny(count: count)) +\(bonus.pont)")
                    .font(Theme.display(30)).monospacedDigit().foregroundStyle(Theme.gold)
                    .lineLimit(1).minimumScaleFactor(0.6)
            }
        }
            .foregroundStyle(color)
            .shadow(color: Theme.night, radius: 0, x: 3, y: 3)
            .scaleEffect(isBig && !reduceMotion ? 1.25 : 1, anchor: alignment == .leading ? .leading : .trailing)
            .opacity(isSnapshot || shownCount == count ? 1 : 0)
            .task(id: count) {
                shownCount = count
                isBig = true
                withAnimation(.spring(duration: 0.35)) { isBig = false }
                guard (try? await Task.sleep(for: .seconds(1.1))) != nil else { return }
                withAnimation(.easeOut(duration: 0.25)) { shownCount = -1 }
            }
            .accessibilityHidden(true)
    }
}
