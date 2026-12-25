import BeatCore
import MotionKit
import SwiftUI

/// Az előkészítés képernyőjének egy pillanata.
struct MappingData: Equatable {
    enum Stage: Equatable {
        case working(SongPreparer.State)
        /// A sor kiürült. `ready`: a legutóbb elkészült zene címe.
        case finished(ready: String?, isPartial: Bool, failures: [String])
    }

    var stage: Stage
    var title = ""
    var progress = 0.0
    var minutesLeft: Int?
    /// A sorban várakozó zenék címe.
    var queue: [String] = []

    /// A hátralévő idő percben, felfelé kerekítve; `nil`, ha a hossz még nem ismert.
    static func minutes(progress: Double, duration: Double) -> Int? {
        duration > 0 ? Int((max(0, 1 - progress) * duration / 60).rounded(.up)) : nil
    }
}

/// Zene előkészítése a látható lejátszóval. A lejátszót semmi nem takarhatja.
struct MappingView: View {
    let app: AppModel

    private var queue: PreparationQueue { app.preparation }

    private func song(_ id: UUID?) -> Song? { app.library.songs.first { $0.id == id } }

    private var lastReady: (song: Song, isPartial: Bool)? {
        for result in queue.results.reversed() where result.outcome == .done || result.outcome == .partial {
            if let song = song(result.id) { return (song, result.outcome == .partial) }
        }
        return nil
    }

    private var data: MappingData {
        guard queue.isBusy else {
            let failures = queue.results.compactMap { result -> String? in
                guard case .failed(let message) = result.outcome else { return nil }
                return "\(song(result.id)?.title ?? "Zene"): \(message)"
            }
            let ready = lastReady
            return MappingData(stage: .finished(ready: ready?.song.title, isPartial: ready?.isPartial ?? false,
                                                failures: failures))
        }
        let preparer = queue.preparer
        let progress: Double = if case .listening(let value) = preparer.state { value }
            else { PreparationPlan.progress(map: preparer.map, current: nil, duration: preparer.duration) }
        return MappingData(stage: .working(preparer.state), title: preparer.title ?? song(queue.current)?.title ?? "",
                           progress: progress,
                           minutesLeft: MappingData.minutes(progress: progress, duration: preparer.duration),
                           queue: queue.waiting.compactMap { song($0)?.title })
    }

    var body: some View {
        MappingLayout(data: data, player: queue.preparer.player,
                      cancel: { app.goHome() }, skip: { queue.skip() },
                      dance: { if let song = lastReady?.song { app.play(song) } })
            .background { SongBackdrop(song: song(queue.current) ?? lastReady?.song) }
            .keepsDisplayAwake()
    }
}

struct MappingLayout: View {
    let data: MappingData
    var player: (any MusicPlayer)?
    var cancel: () -> Void = {}
    var skip: () -> Void = {}
    var dance: () -> Void = {}
    @Environment(\.isSnapshot) private var isSnapshot

    var body: some View {
        Group {
            switch data.stage {
            case .working(let state): working(state)
            case .finished(let ready, let isPartial, let failures):
                finished(ready: ready, isPartial: isPartial, failures: failures)
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func working(_ state: SongPreparer.State) -> some View {
        VStack(spacing: 14) {
            Text(data.title).font(Theme.display(34)).lineLimit(1).neon(Theme.violet)
            if player != nil || isSnapshot {
                // A YouTube legalább 480 × 270 pontos, takaratlan lejátszót kér.
                MusicVideo(player: player)
                    .frame(minWidth: 480, maxWidth: 960, minHeight: 270)
            }
            VStack(spacing: 10) {
                Text(Self.headline(state)).font(Theme.display(32)).multilineTextAlignment(.center)
                    .lineLimit(1).minimumScaleFactor(0.6)
                HStack(spacing: 20) {
                    Meter(value: data.progress, color: Theme.gold, label: "Előkészítés")
                    Text("\(Int((data.progress * 100).rounded(.down)))%").font(Theme.body(30, .heavy)).monospacedDigit()
                        .frame(width: 100, alignment: .trailing)
                }
                if let minutes = data.minutesLeft {
                    Text(minutes < 1 ? "Mindjárt kész." : "Még körülbelül \(minutes) perc.").font(Theme.body(24, .bold))
                }
                detail("Egyszer, halkan végighallgatom a zenét, hogy a pálya pontosan illjen hozzá.")
                detail("Megszakításkor a már kész rész megmarad.")
                if !data.queue.isEmpty {
                    detail(Self.queueText(data.queue)).lineLimit(2)
                }
            }
            .frame(maxWidth: 900)
            .panel(padding: 16, border: Theme.turquoise)
            HStack(spacing: 24) {
                Button("Megszakítás", action: cancel).buttonStyle(.big).keyboardShortcut(.cancelAction)
                Button("Kihagyás", action: skip).buttonStyle(.big)
            }
        }
    }

    private func finished(ready: String?, isPartial: Bool, failures: [String]) -> some View {
        VStack(spacing: 24) {
            Text(ready != nil ? "Kész, jöhet a tánc!" : failures.isEmpty ? "Abbahagytam" : "Ez most nem sikerült")
                .font(Theme.display(52)).multilineTextAlignment(.center).minimumScaleFactor(0.6)
                .neon(ready != nil ? Theme.turquoise : Theme.sun)
            if let ready {
                Text(ready).font(Theme.body(30, .bold)).multilineTextAlignment(.center).lineLimit(2)
                if isPartial { detail("Egy része kimaradt, azt a következő előkészítéskor pótolom.") }
            } else if failures.isEmpty {
                detail("Ami elkészült, megmaradt.")
            }
            ForEach(Array(failures.suffix(4).enumerated()), id: \.offset) { _, failure in
                Label(failure, systemImage: "exclamationmark.triangle.fill")
                    .font(Theme.body(22, .bold)).foregroundStyle(Theme.sun)
                    .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
            }
            if failures.contains(where: { $0.hasSuffix(SongPreparer.noSound) }) {
                Button("Beállítások megnyitása") { openPrivacySettings("Privacy_ScreenCapture") }.buttonStyle(.big)
            }
            HStack(spacing: 24) {
                if ready != nil {
                    Button("Táncoljunk!", action: dance).buttonStyle(.primary).keyboardShortcut(.defaultAction)
                }
                Button("Vissza", action: cancel).buttonStyle(.big).keyboardShortcut(.cancelAction)
            }
        }
        .frame(maxWidth: 900)
        .panel(padding: 40, border: Theme.turquoise)
    }

    private static func headline(_ state: SongPreparer.State) -> String {
        switch state {
        case .listening: "Hallgatom a zenét…"
        case .analysing: "Összerakom a pályát…"
        case .done, .partial: "Ez megvan!"
        default: "Reklám vagy töltés miatt várok…"
        }
    }

    private static func queueText(_ titles: [String]) -> String {
        let shown = titles.prefix(2).joined(separator: ", ")
        return "Utána jön: \(shown)" + (titles.count > 2 ? " és még \(titles.count - 2)" : "")
    }

    private func detail(_ text: String) -> some View {
        Text(text).font(Theme.body(22)).foregroundStyle(Theme.soft)
            .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
    }
}
