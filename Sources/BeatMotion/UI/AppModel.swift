import BeatCore
import BubbleDiver
import FoamParade
import Foundation
import FruitStorm
import MotionKit
import Observation
import SwiftUI
import UniformTypeIdentifiers

/// Melyik képernyő látszik, és ki birtokolja éppen a lejátszót.
@MainActor @Observable
final class AppModel {
    enum Screen {
        /// Induláskor: melyik játék jöjjön.
        case chooser
        case diver(DiverModel)
        case fruit(FruitModel)
        case foam(FoamModel)
        /// A táncjáték kezdőlapja.
        case home
        case preparing(PreparingModel)
        case rhythm(RhythmModel)
        case game(GameSession)
        /// Zenék előkészítése a látható lejátszóval.
        case mapping
        /// Táncos kamerapróba.
        case handTrial
    }

    let library: Library
    let camera = CameraController()
    /// Az előkészített zenék térképei; alapból a zenetár melletti `terkepek` mappa.
    let maps: SongMapStore
    let preparation: PreparationQueue
    private(set) var screen = Screen.home
    var showSettings = false
    /// A nevek ablaka kérésre; ha még nincs név, magától is megjelenik.
    var showNames = false
    /// A második játékos felvételével nyílik meg.
    @ObservationIgnored var addsPlayer = false
    var showFileImporter = false
    var homeError: String?
    /// Az indító intro alatt a kezdőlap még fel sem épül.
    private(set) var isIntroPlaying: Bool

    static let fileTypes: [UTType] = [.mp3, .wav, .mpeg4Audio, .aiff, .mpeg4Movie, .quickTimeMovie]
        + [UTType(filenameExtension: "flac")].compactMap { $0 }
    private static let extensions: Set<String> = ["mp3", "wav", "flac", "m4a", "aif", "aiff", "mp4", "mov"]

    /// A kamerás játékok beállításai és profiljai; teszt sajátot ad.
    @ObservationIgnored private let defaults: UserDefaults?
    @ObservationIgnored private let profiles: ProfileStore

    /// - Parameter playsIntro: csak az alkalmazás valódi indulásakor; képeknél és teszteknél nem.
    init(library: Library = Library(), playsIntro: Bool = false, defaults: UserDefaults? = .standard,
         profiles: ProfileStore = ProfileStore(file: ProfileStore.defaultFile),
         maps: SongMapStore? = nil, preparer: (any SongPreparing)? = nil) {
        self.library = library
        let maps = maps ?? SongMapStore(folder: library.file.deletingLastPathComponent().appending(path: "terkepek"))
        self.maps = maps
        preparation = PreparationQueue(library: library, store: maps, preparer: preparer)
        self.defaults = defaults
        self.profiles = profiles
        isIntroPlaying = playsIntro
        if playsIntro { screen = .chooser }
    }

    var isAskingNames: Bool { isHome && (showNames || library.settings.needsNames) }

    func editNames(addingPlayer: Bool = false) {
        addsPlayer = addingPlayer
        showNames = true
    }

    var isHome: Bool {
        if case .home = screen { !isIntroPlaying } else { false }
    }

    func endIntro() { isIntroPlaying = false }

    // MARK: Zene bedobása

    /// Beillesztett vagy behúzott szöveg.
    @discardableResult
    func open(text: String) -> Bool {
        guard let id = YouTubeLink.videoID(from: text) else {
            homeError = "Ez nem YouTube-link. Másold ki a videó címét a böngészőből, "
                + "például: youtube.com/watch?v=…"
            return false
        }
        var song = library.song(for: .youtube(id: id), title: "YouTube-videó")
        // A linkben megadott időponttól indul a tánc, például a hosszú bevezető után.
        song.start = YouTubeLink.start(from: text) ?? song.start
        play(song)
        return true
    }

    @discardableResult
    func open(url: URL) -> Bool {
        guard url.isFileURL else { return open(text: url.absoluteString) }
        guard Self.extensions.contains(url.pathExtension.lowercased()) else {
            homeError = "Ezt a fájlt nem tudom lejátszani. MP3, WAV, FLAC, M4A, AIFF, MP4 vagy MOV fájlt válassz."
            return false
        }
        play(library.song(for: .file(path: url.path(percentEncoded: false)),
                          title: url.deletingPathExtension().lastPathComponent))
        return true
    }

    // MARK: Képernyőváltás

    func play(_ song: Song) {
        guard !song.isMissing else {
            homeError = "Ez a fájl már nincs a helyén: \(song.title). Tedd vissza, vagy dobd be újra."
            return
        }
        homeError = nil
        // A saját fájl lejátszó nélkül, a háttérben gyorsan elkészül.
        if case .file = song.source, preparation.status(of: song.id) == .none { preparation.add([song]) }
        show(.preparing(PreparingModel(song: song, library: library)))
    }

    func fixRhythm(of song: Song) {
        guard !song.isMissing else { return play(song) }
        show(.rhythm(RhythmModel(song: song, player: Self.makePlayer(for: song), listener: nil, library: library)))
    }

    func fixRhythm(_ model: RhythmModel) { show(.rhythm(model)) }

    /// Elmenti a kézzel javított ritmust; az előkészített térkép is ezt használja ezután.
    @discardableResult
    func saveRhythm(_ model: RhythmModel) -> Bool {
        guard model.save() else { return false }
        if let grid = model.song.grid { maps.replaceGrid(grid, for: model.song.id) }
        return true
    }

    /// A lejátszó és a belehallgatás átkerül a játékhoz.
    func startGame(song: Song, player: any MusicPlayer, listener: RhythmListener?) {
        var song = song
        song.lastPlayed = .now
        library.store(song)
        Self.rewind(player)
        // Mentett YouTube-zenénél is kell figyelő, hogy játék közben pontosodjon a ritmus.
        var listener = listener
        if listener == nil, player is YouTubePlayer { listener = RhythmListener() }
        show(.game(GameSession(song: song, player: player, camera: camera, listener: listener, library: library, maps: maps)))
    }

    /// YouTube-zenéknél az előkészítés képernyőjén, fájloknál a háttérben fut.
    func prepare(_ songs: [Song]) {
        let songs = songs.filter { !$0.isMissing }
        guard !songs.isEmpty else { return }
        let needsPlayer = songs.contains { if case .youtube = $0.source { true } else { false } }
        if needsPlayer {
            close()
            preparation.clearResults()
        }
        preparation.add(songs)
        if needsPlayer { show(.mapping) }
    }

    func remove(_ song: Song) {
        preparation.remove(song.id)
        library.remove(song)
    }

    /// Kamerapróba: csak a tánc kezdőlapjáról, játék közben soha.
    func handTrial() {
        guard isHome else { return }
        show(.handTrial)
    }

    func goHome() {
        close()
        preparation.refresh()
        show(.home)
    }

    func chooseGame() {
        close()
        show(.chooser)
    }

    /// A táncjátékban megadott nevek; amíg nincsenek, üres.
    private var playerNames: [String] {
        let settings = library.settings
        return settings.needsNames ? [] : settings.namedPlayers.map(settings.name(of:))
    }

    /// A „Helycsere” utáni sorrendben; egy táncosnál marad a rögzített.
    private var orderedNames: [String] {
        let settings = library.settings
        return settings.players.count == 2 && !settings.needsNames ? settings.players.map(settings.name(of:)) : playerNames
    }

    func dive() {
        close()
        show(.diver(DiverModel(camera: camera, cameraID: library.settings.cameraID, names: playerNames, defaults: defaults)))
    }

    func fruit() {
        close()
        show(.fruit(FruitModel(camera: camera, cameraID: library.settings.cameraID, names: orderedNames, defaults: defaults,
                               store: profiles)))
    }

    func foam() {
        close()
        show(.foam(FoamModel(camera: camera, cameraID: library.settings.cameraID, names: orderedNames, defaults: defaults,
                             store: profiles)))
    }

    /// Leállítja, ami a mostani képernyőn fut.
    func close() {
        switch screen {
        case .chooser, .home, .handTrial: break
        // A képernyő elhagyása megszakítja az előkészítést.
        case .mapping: preparation.cancel()
        case .diver(let model): model.close()
        case .fruit(let model): model.close()
        case .foam(let model): model.close()
        case .preparing(let model): model.close()
        case .rhythm(let model): model.close()
        case .game(let session): session.close()
        }
    }

    private func show(_ next: Screen) {
        showSettings = false
        showNames = false
        screen = next
    }

    /// Az elejére, állva. A még el sem indított lejátszóhoz nem nyúl: a YouTube tekerésre elindulna.
    static func rewind(_ player: any MusicPlayer) {
        guard player.status != .loading, player.status != .ready else { return }
        player.pause()
        player.seek(to: 0)
        player.pause()
    }

    /// Új véletlen mag: új látványvilág és új koreográfia, a legjobb eredmények maradnak.
    func newWorld(for song: Song) {
        var song = song
        song.seed = UInt64.random(in: 1...UInt64(UInt32.max))
        library.store(song)
    }

    func toggleWinter(for song: Song) {
        var song = song
        song.winter = !song.isWinter
        library.store(song)
    }

    static func makePlayer(for song: Song) -> any MusicPlayer {
        switch song.source {
        case .youtube(let id): YouTubePlayer(videoID: id)
        case .file(let path): LocalPlayer(url: URL(filePath: path))
        }
    }
}

struct RootView: View {
    let model: AppModel

    var body: some View {
        ZStack {
            Theme.night.ignoresSafeArea()
            if model.isIntroPlaying {
                IntroView(onEnd: model.endIntro).transition(.opacity).zIndex(1)
            } else {
                switch model.screen {
                case .chooser:
                    ChooserView(dance: model.goHome, dive: model.dive, fruit: model.fruit, foam: model.foam)
                case .diver(let diver):
                    DiverView(model: diver, leave: model.chooseGame).id(ObjectIdentifier(diver))
                case .fruit(let fruit):
                    FruitView(model: fruit, leave: model.chooseGame).id(ObjectIdentifier(fruit))
                case .foam(let foam):
                    FoamView(model: foam, leave: model.chooseGame).id(ObjectIdentifier(foam))
                case .home:
                    HomeView(model: model)
                case .preparing(let preparing):
                    PreparingView(app: model, model: preparing).id(ObjectIdentifier(preparing))
                case .rhythm(let rhythm):
                    RhythmFixView(app: model, model: rhythm).id(ObjectIdentifier(rhythm))
                case .game(let session):
                    GameView(app: model, session: session).id(ObjectIdentifier(session))
                case .mapping:
                    MappingView(app: model)
                case .handTrial:
                    DanceTrialView(camera: model.camera, cameraID: model.library.settings.cameraID, onClose: model.goHome)
                }
            }
        }
        .animation(.easeOut(duration: IntroTimeline.duration - IntroTimeline.handoff), value: model.isIntroPlaying)
        .foregroundStyle(Theme.text)
        .preferredColorScheme(.dark)
        .tint(Theme.gold)
    }
}
