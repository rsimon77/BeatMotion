import BeatCore
import SwiftUI

/// Egy játékos kijelzőjének adatai, sima értékekként.
struct HUDData: Identifiable {
    var id: PlayerID
    var score = 0
    var combo = 0
    var bestCombo = 0
    var counts: [Grade: Int] = [:]
    var grade: Grade?
    var judgementCount = 0
    var nextMove: Move?
    var isVisible = true
    var calibration = 1.0
    var legsVisible = true
    var isRecord = false

    @MainActor init(_ state: GameSession.PlayerState) {
        id = state.id
        score = state.judge.score
        combo = state.judge.combo
        bestCombo = state.judge.bestCombo
        counts = state.judge.counts
        grade = state.lastJudgement?.grade
        judgementCount = state.judgementCount
        nextMove = state.nextMove
        isVisible = state.isVisible
        calibration = state.calibration
        legsVisible = state.legsVisible
        isRecord = state.isRecord
    }

    init(id: PlayerID) { self.id = id }
}

extension Grade {
    /// A hibát sem szidjuk.
    var cheer: String { self == .miss ? "Majdnem!" : rawValue }

    var color: Color {
        switch self {
        case .perfect: Theme.gold
        case .great: Theme.rebeka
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
                Text(data.id.rawValue).font(Theme.display(28)).foregroundStyle(data.id.color)
                Text(data.score.pont).font(Theme.display(52)).monospacedDigit()
                    .lineLimit(1).minimumScaleFactor(0.6)
                if data.combo > 1 {
                    let multiplier = Judge.multiplier(for: data.combo)
                    Text("COMBO \(data.combo)" + (multiplier > 1
                         ? "  ×\(multiplier.formatted(.number.locale(Locale(identifier: "hu_HU"))))" : ""))
                        .font(Theme.body(28, .heavy)).foregroundStyle(Theme.gold).monospacedDigit()
                }
            }
            .panel(padding: 18, border: data.id.color)
            .accessibilityElement(children: .combine)

            if !data.isVisible {
                note("Nem látlak. Lépj vissza a kamera elé!")
            } else if !data.legsVisible {
                note("A lábad nem látszik, ezért a lábas mozdulatok kimaradnak.")
            }

            // Minden felül marad: alul van a célvonal és a beállandó alakok.
            if let move = data.nextMove {
                VStack(spacing: 4) {
                    MovePictogram(move: move, color: data.id.color).frame(width: 96, height: 96)
                        .neon(data.id.color)
                    Text(move.title).font(Theme.display(26)).lineLimit(1).minimumScaleFactor(0.6)
                }
                .frame(width: 210)
                .panel(padding: 12, border: data.id.color)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(data.id.rawValue), következő mozdulat: \(move.title)")
            }
            if let grade = data.grade {
                JudgementText(grade: grade, count: data.judgementCount)
            }
        }
        .frame(maxWidth: 360, maxHeight: .infinity, alignment: Alignment(horizontal: alignment, vertical: .top))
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
    let count: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isSnapshot) private var isSnapshot
    @State private var shownCount = -1
    @State private var isBig = false

    var body: some View {
        Text(grade.cheer)
            .font(Theme.display(46))
            .foregroundStyle(grade.color)
            .shadow(color: Theme.night, radius: 0, x: 3, y: 3)
            .neon(grade.color, radius: 18)
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            .scaleEffect(isBig && !reduceMotion ? 1.25 : 1)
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
