import AppKit
import BeatCore
import MotionKit
import Observation
import SwiftUI

enum PreparingStage: Equatable {
    case loading, analyzing, waiting, listening, noSound
    case found(bpm: Int)
    case failed(String)
}

/// Betölti a zenét, és ha még nincs ritmusa, felismeri.
@MainActor @Observable
final class PreparingModel {
    private(set) var stage = PreparingStage.loading
    private(set) var song: Song
    @ObservationIgnored let player: any MusicPlayer
    private(set) var listener: RhythmListener?
    @ObservationIgnored private let library: Library
    @ObservationIgnored private var isHandedOver = false

    init(song: Song, library: Library) {
        self.song = song
        self.library = library
        player = AppModel.makePlayer(for: song)
    }

    var progress: Double { listener?.progress ?? 0 }
    var isYouTube: Bool { if case .youtube = song.source { true } else { false } }

    func run(app: AppModel) async {
        while player.status == .loading {
            guard await pause(.milliseconds(100)) else { return }
        }
        if case .failed(let message) = player.status { stage = .failed(message); return }
        adoptTitle()

        if song.grid != nil { return startGame(app) }

        let grid: BeatGrid?
        switch song.source {
        case .file(let path):
            stage = .analyzing
            do {
                let samples = try await AudioFileReader.monoSamples(of: URL(filePath: path))
                let found = await Task.detached(priority: .userInitiated) {
                    let grid = BeatAnalyzer.analyze(samples: samples, sampleRate: AudioFileReader.sampleRate)
                    let sound = SoundProfile.analyze(samples: samples, sampleRate: AudioFileReader.sampleRate,
                                                     bpm: grid?.bpm ?? 120)
                    return (grid: grid, sound: sound)
                }.value
                grid = found.grid
                song.sound = found.sound
            } catch {
                stage = .failed("Nem sikerült beolvasni a zene hangját. Próbálj másik fájlt.")
                return
            }
        case .youtube:
            guard let youtube = player as? YouTubePlayer else { return }
            let listener = RhythmListener()
            self.listener = listener
            if let start = song.start { player.seek(to: start) }
            player.play()
            listener.start(with: youtube)
            listening: while true {
                if case .failed(let message) = player.status { stage = .failed(message); return }
                switch self.listener?.phase {
                case .waiting: stage = .waiting
                case .listening: stage = .listening
                case .noSound: stage = .noSound
                case .done, .unavailable, nil: break listening
                }
                // Túl rövid videónál nem várunk a végtelenségig.
                if player.status == .ended { break }
                guard await pause(.milliseconds(200)) else { return }
            }
            grid = self.listener?.grid
            song.sound = self.listener?.sound ?? song.sound
        }
        guard !Task.isCancelled, !isHandedOver else { return }
        adoptTitle()

        guard let grid, grid.confidence >= 0.5 else { return fixByHand(app, grid: grid) }
        song.grid = grid
        library.store(song)
        AppModel.rewind(player)
        stage = .found(bpm: Int(grid.bpm.rounded()))
        guard await pause(.seconds(1.8)) else { return }
        startGame(app)
    }

    /// Újrapróbálás az engedély megadása után.
    func retry() {
        guard let youtube = player as? YouTubePlayer else { return }
        listener?.stop()
        let next = RhythmListener()
        listener = next
        youtube.seek(to: song.start ?? 0)
        youtube.play()
        next.start(with: youtube)
        stage = .waiting
    }

    func fixByHand(_ app: AppModel, grid: BeatGrid? = nil) {
        guard !isHandedOver else { return }
        isHandedOver = true
        song.grid = grid ?? song.grid
        listener?.stop()
        AppModel.rewind(player)
        app.fixRhythm(RhythmModel(song: song, player: player, listener: nil, library: library))
    }

    func close() {
        guard !isHandedOver else { return }
        isHandedOver = true
        listener?.stop()
        player.close()
    }

    private func startGame(_ app: AppModel) {
        guard !isHandedOver else { return }
        isHandedOver = true
        app.startGame(song: song, player: player, listener: listener)
    }

    private func adoptTitle() {
        if case .youtube = song.source, let title = player.title { song.title = title }
    }

    /// `false`, ha közben elhagyták a képernyőt.
    private func pause(_ duration: Duration) async -> Bool {
        (try? await Task.sleep(for: duration)) != nil && !isHandedOver
    }
}

struct PreparingView: View {
    let app: AppModel
    let model: PreparingModel

    var body: some View {
        PreparingLayout(stage: model.stage, title: model.song.title, progress: model.progress,
                        player: model.player, showsVideo: MusicVideo.hasVideo(model.player),
                        cancel: { app.goHome() }, retry: { model.retry() }, tap: { model.fixByHand(app) },
                        prepare: model.isYouTube ? { app.prepare([model.song]) } : nil)
            .background { SongBackdrop(song: model.song) }
            .task { await model.run(app: app) }
            .keepsDisplayAwake()
    }
}

struct PreparingLayout: View {
    let stage: PreparingStage
    let title: String
    let progress: Double
    let player: (any MusicPlayer)?
    let showsVideo: Bool
    var cancel: () -> Void = {}
    var retry: () -> Void = {}
    var tap: () -> Void = {}
    /// YouTube-zenénél: inkább végighallgatás, aztán tánc.
    var prepare: (() -> Void)?

    var body: some View {
        VStack(spacing: 28) {
            Text(title).font(Theme.display(34)).lineLimit(1).neon(Theme.violet)
            if showsVideo {
                MusicVideo(player: player)
                    .frame(minWidth: 480, maxWidth: 1100, minHeight: 270)
            }
            status
                .frame(maxWidth: 900)
                .panel(border: Theme.turquoise)
            HStack(spacing: 24) {
                Button("Mégse", action: cancel)
                    .buttonStyle(.big)
                    .keyboardShortcut(.cancelAction)
                if let prepare, canPrepare {
                    Button("Inkább előkészítem", action: prepare).buttonStyle(.big)
                }
            }
        }
        .padding(32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var canPrepare: Bool {
        switch stage {
        case .loading, .waiting, .listening: true
        default: false
        }
    }

    @ViewBuilder private var status: some View {
        VStack(spacing: 16) {
            switch stage {
            case .loading:
                headline("Betöltöm a zenét…")
            case .analyzing:
                headline("Figyelem a ritmust…")
                detail("Mindjárt megvan.")
            case .waiting:
                headline("Várom, hogy induljon a zene")
                detail("Ha reklám megy, várjuk meg a végét.")
                tapButton
            case .listening:
                headline("Figyelem a ritmust…")
                Meter(value: progress, color: Theme.gold, label: "Ritmusfelismerés")
                detail("Körülbelül fél percig tart. Addig bemelegíthetsz!")
                tapButton
            case .noSound:
                headline("Nem hallom a zenét")
                detail("Engedélyezni kell, hogy a BeatMotion hallja: Rendszerbeállítások > Adatvédelem és biztonság > "
                       + "Képernyő- és rendszerhang-felvétel. Azt is nézd meg, nincs-e lenémítva a videó.")
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 16) { permissionButtons }
                    VStack(spacing: 12) { permissionButtons }
                }
            case .found(let bpm):
                Text("\(bpm) BPM").font(Theme.display(72)).foregroundStyle(Theme.gold).neon(Theme.gold, radius: 20)
                detail("Megvan a ritmus. Indulunk!")
            case .failed(let message):
                headline("Ez most nem sikerült")
                detail(message)
                Button("Vissza a zenékhez", action: cancel).buttonStyle(.primary)
            }
        }
        .frame(maxWidth: .infinity)
    }

    @ViewBuilder private var permissionButtons: some View {
        Button("Beállítások megnyitása") { openPrivacySettings("Privacy_ScreenCapture") }
            .buttonStyle(.primary)
        Button("Újrapróbálom", action: retry).buttonStyle(.big)
        Button("Inkább koppintok", action: tap).buttonStyle(.big)
    }

    private var tapButton: some View {
        Button("Inkább koppintok", action: tap).buttonStyle(.quiet)
    }

    private func headline(_ text: String) -> some View {
        Text(text).font(Theme.display(36)).multilineTextAlignment(.center).minimumScaleFactor(0.6)
    }

    private func detail(_ text: String) -> some View {
        Text(text).font(Theme.body(22)).foregroundStyle(Theme.soft)
            .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
    }
}

@MainActor
func openPrivacySettings(_ pane: String) {
    if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?\(pane)") {
        NSWorkspace.shared.open(url)
    }
}
