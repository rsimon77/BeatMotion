import BeatCore
import MotionKit
import Observation
import SwiftUI

/// A ritmus kézi javítása: felezés, duplázás, koppintás.
@MainActor @Observable
final class RhythmModel {
    private(set) var song: Song
    private(set) var grid: BeatGrid?
    private(set) var tapCount = 0
    @ObservationIgnored let player: any MusicPlayer
    @ObservationIgnored private var listener: RhythmListener?
    @ObservationIgnored private let library: Library
    @ObservationIgnored private var taps: [Double] = []
    @ObservationIgnored private var isHandedOver = false

    init(song: Song, player: any MusicPlayer, listener: RhythmListener?, library: Library) {
        self.song = song
        grid = song.grid
        self.player = player
        self.listener = listener
        self.library = library
    }

    func begin() async {
        while player.status == .loading {
            guard (try? await Task.sleep(for: .milliseconds(100))) != nil else { return }
        }
        if !isHandedOver { player.play() }
    }

    func restartMusic() {
        taps = []
        tapCount = 0
        player.seek(to: 0)
        player.play()
    }

    func scale(by factor: Double) {
        guard let grid else { return }
        let bpm = grid.bpm * factor
        if (30...300).contains(bpm) { self.grid = grid.scaled(by: factor) }
    }

    func tap() {
        guard let time = player.songTime, player.status == .playing else { return }
        // Hosszabb szünet után új sorozat kezdődik.
        if let last = taps.last, time - last > 2.5 || time < last { taps = [] }
        taps.append(time)
        tapCount = taps.count
        if let found = TapTempo.grid(from: taps) { grid = found }
    }

    /// Elmenti a ritmust; `false`, ha még nincs.
    @discardableResult
    func save() -> Bool {
        guard let grid else { return false }
        if case .youtube = song.source, let title = player.title { song.title = title }
        song.grid = grid
        song.isRhythmFixed = true
        library.store(song)
        return true
    }

    func saveAndPlay(app: AppModel) {
        guard app.saveRhythm(self), !isHandedOver else { return }
        isHandedOver = true
        app.startGame(song: song, player: player, listener: listener)
    }

    func close() {
        guard !isHandedOver else { return }
        isHandedOver = true
        listener?.stop()
        player.close()
    }
}

struct RhythmFixView: View {
    let app: AppModel
    let model: RhythmModel

    var body: some View {
        RhythmLayout(title: model.song.title, grid: model.grid, tapCount: model.tapCount,
                     player: model.player, showsVideo: MusicVideo.hasVideo(model.player),
                     screenDelay: app.library.settings.screenDelay, failure: failure,
                     actions: .init(halve: { model.scale(by: 0.5) }, double: { model.scale(by: 2) },
                                    tap: { model.tap() }, restart: { model.restartMusic() },
                                    save: { if app.saveRhythm(model) { app.goHome() } },
                                    play: { model.saveAndPlay(app: app) }, back: { app.goHome() }))
            .background { SongBackdrop(song: model.song) }
            .task { await model.begin() }
            .keepsDisplayAwake()
    }

    private var failure: String? {
        if case .failed(let message) = model.player.status { message } else { nil }
    }
}

struct RhythmLayout: View {
    struct Actions {
        var halve: () -> Void = {}, double: () -> Void = {}, tap: () -> Void = {}
        var restart: () -> Void = {}, save: () -> Void = {}, play: () -> Void = {}, back: () -> Void = {}
    }

    let title: String
    let grid: BeatGrid?
    let tapCount: Int
    let player: (any MusicPlayer)?
    let showsVideo: Bool
    let screenDelay: Double
    var failure: String?
    var actions = Actions()

    var body: some View {
        GeometryReader { geometry in
            HStack(spacing: 0) {
                if let failure {
                    MessageCard(title: "Ez most nem sikerült", message: failure) {
                        Button("Vissza a zenékhez", action: actions.back).buttonStyle(.primary)
                    }
                    .frame(maxWidth: .infinity)
                } else {
                    controls.frame(maxWidth: .infinity)
                }
                if showsVideo {
                    VStack {
                        MusicVideo(player: player)
                        Spacer()
                    }
                    .padding(16)
                    .frame(width: GameFrames.columnWidth(in: geometry.size.width))
                }
            }
        }
    }

    private var controls: some View {
        VStack(spacing: 14) {
            Text("Ritmus javítása").font(Theme.display(34)).neon(Theme.sun)
            Text(title).font(Theme.body(24)).foregroundStyle(Theme.soft).lineLimit(1)
            BeatDot(grid: grid, player: player, screenDelay: screenDelay)
            Text(grid.map { "\(Int($0.bpm.rounded())) BPM" } ?? "Még nincs ritmus")
                .font(Theme.display(38)).foregroundStyle(Theme.gold)
            Text("Akkor jó, ha a pötty együtt villan a zene ütemével.")
                .font(Theme.body(22)).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 16) {
                Button("Fele tempó", action: actions.halve)
                Button("Dupla tempó", action: actions.double)
            }
            .buttonStyle(.big)
            .disabled(grid == nil)

            VStack(spacing: 8) {
                Text("Koppints a szóközre a zene ütemére")
                    .font(Theme.body(26, .bold)).multilineTextAlignment(.center)
                Button(action: actions.tap) { Text("Koppintás").frame(width: 280) }
                    .buttonStyle(BigButtonStyle(size: 28))
                    .keyboardShortcut(.space, modifiers: [])
                Text(tapCount >= TapTempo.minimumTaps ? "Szuper, \(tapCount) koppintás!"
                     : "\(tapCount) / \(TapTempo.minimumTaps) koppintás")
                    .font(Theme.body(22)).foregroundStyle(Theme.soft).monospacedDigit()
            }
            .frame(maxWidth: 640)
            .panel(padding: 14, border: Theme.violet)

            ViewThatFits(in: .horizontal) {
                HStack(spacing: 16) { bottomButtons }
                VStack(spacing: 12) {
                    Button("Mentés és játék", action: actions.play).buttonStyle(.primary).disabled(grid == nil)
                    HStack(spacing: 12) { secondaryButtons }
                }
            }
        }
        .padding(16)
    }

    @ViewBuilder private var bottomButtons: some View {
        Button("Mentés és játék", action: actions.play).buttonStyle(.primary).disabled(grid == nil)
        secondaryButtons
    }

    @ViewBuilder private var secondaryButtons: some View {
        Button("Mentés", action: actions.save).buttonStyle(.big).disabled(grid == nil)
        Button("Zene elölről", action: actions.restart).buttonStyle(.big)
        Button("Vissza", action: actions.back).buttonStyle(.quiet).keyboardShortcut(.cancelAction)
    }
}

/// A rács ütemeire felvillanó pötty; minden negyedik ütés nagyobb.
private struct BeatDot: View {
    let grid: BeatGrid?
    let player: (any MusicPlayer)?
    let screenDelay: Double
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation) { _ in
            let flash = strength
            Circle()
                .fill(Theme.sun.opacity(0.18 + 0.82 * flash.value))
                .overlay(Circle().strokeBorder(Theme.text.opacity(0.5), lineWidth: 3))
                .frame(width: 90, height: 90)
                .scaleEffect(reduceMotion ? 1 : 1 + (flash.isDownbeat ? 0.3 : 0.15) * flash.value)
                .shadow(color: Theme.sun.opacity(flash.value), radius: 30)
        }
        .frame(height: 118)
        .accessibilityLabel("Ütemjelző")
    }

    private var strength: (value: Double, isDownbeat: Bool) {
        guard let grid, let time = player?.songTime else { return (0, false) }
        let beat = grid.beat(at: time + screenDelay)
        let phase = beat - beat.rounded(.down)
        return (max(0, 1 - phase * 3), Int(beat.rounded(.down)) % 4 == 0)
    }
}
