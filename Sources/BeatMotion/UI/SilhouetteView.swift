import BeatCore
import QuartzCore
import SwiftUI

/// Sarokpanel a felismert játékosok neon körvonalával (kb. 320×240, arányosan méretezhető).
struct SilhouetteView: View {
    let session: GameSession
    @State private var model = SilhouetteModel()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(session: GameSession) { self.session = session }

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30)) { _ in
            let scene = step()
            SilhouetteDrawing(figures: scene.figures, tags: scene.tags, aspect: scene.aspect)
        }
        .aspectRatio(4.0 / 3.0, contentMode: .fit)
        .onAppear { session.camera.silhouettesEnabled = true }
        .onDisappear { session.camera.silhouettesEnabled = false }
        // Ha közben egy másik, eltűnő példány kikapcsolta, visszakapcsoljuk.
        .onChange(of: session.camera.silhouettesEnabled) { _, on in
            if !on { session.camera.silhouettesEnabled = true }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Játékosok sziluettje")
        .accessibilityValue(session.players.map {
            "\($0.id.rawValue): \($0.isVisible ? "látszik" : "állj be a képbe")"
        }.joined(separator: ", "))
    }

    private func step() -> (figures: [SilhouetteFigure], tags: [SilhouetteTag], aspect: Double) {
        let players = session.players.map {
            SilhouettePlayer(name: $0.id.rawValue, color: $0.id.color, pose: session.currentPose(of: $0.id),
                             judgementCount: $0.judgementCount, missed: $0.lastJudgement?.grade == .miss)
        }
        return model.step(players: players, frame: session.camera.silhouettes, everyone: session.camera.poses,
                          now: CACurrentMediaTime(), reduceMotion: reduceMotion)
    }
}
