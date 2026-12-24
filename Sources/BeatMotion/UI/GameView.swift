import BeatCore
import MotionKit
import SwiftUI

/// A játékképernyő pillanatképe sima értékekként.
struct GameScreenData {
    var phase: GameSession.Phase
    var players: [HUDData]
    var isWaitingForMusic = false
    var isPaused = false
    var failure: String?
    var cameraStatus = CameraController.Status.running
    var announcement: GameSession.Announcement?
    var showsCamera = true
    var showsVideo = true
}

struct GameActions {
    var skip: () -> Void = {}, pause: () -> Void = {}, restart: () -> Void = {}, exit: () -> Void = {}
    var alone: (PlayerID) -> Void = { _ in }
    var toggleCamera: () -> Void = {}, toggleVideo: () -> Void = {}
}

struct GameView: View {
    let app: AppModel
    let session: GameSession

    var body: some View {
        let data = GameScreenData(
            phase: session.phase, players: session.players.map(HUDData.init),
            isWaitingForMusic: session.isWaitingForMusic, isPaused: session.isPaused,
            failure: failure, cameraStatus: session.camera.status,
            announcement: session.announcement,
            showsCamera: app.library.settings.showsCamera, showsVideo: app.library.settings.showsVideo)
        GameLayout(data: data,
                   stage: NeonStage(id: "\(ObjectIdentifier(session))", scene: { session.scene(at: $0) }),
                   camera: session.camera, player: session.player,
                   hasVideo: MusicVideo.hasVideo(session.player), isYouTube: session.player is YouTubePlayer,
                   silhouette: AnyView(SilhouetteView(session: session)),
                   actions: GameActions(skip: { session.skipCalibration() }, pause: { session.togglePause() },
                                        restart: { session.restart() }, exit: { app.goHome() },
                                        alone: { session.playAlone($0) },
                                        toggleCamera: { app.library.settings.showsCamera.toggle() },
                                        toggleVideo: { app.library.settings.showsVideo.toggle() }))
            // A kijelzőt a `GameSession` tartja ébren.
            .task { session.start() }
    }

    private var failure: String? {
        if case .failed(let message) = session.player.status { message } else { nil }
    }
}

struct GameLayout: View {
    let data: GameScreenData
    let stage: NeonStage
    let camera: CameraController
    let player: (any MusicPlayer)?
    let hasVideo: Bool
    let isYouTube: Bool
    /// A játékosok neon körvonala; csak a játék alatt látszik, a jobb alsó sarokban.
    var silhouette: AnyView?
    var actions = GameActions()

    var body: some View {
        GeometryReader { geometry in
            let frames = GameFrames(size: geometry.size, video: video,
                                    showsCamera: data.showsCamera, isDancing: isDancing)
            // A videó az elrendezés fölött, egyetlen nézetként él: kapcsoláskor csak a helye változik,
            // így a lejátszó nem kerül ki az ablakból, és a zene nem szakad meg.
            ZStack {
                HStack(spacing: 0) {
                    // Minden rátét a bal oldali területen belül marad, így a videót semmi sem takarja.
                    ZStack {
                        stage.equatable()
                        // A tarka világok felett is olvasható maradjon a szabadon álló szöveg.
                        if data.phase == .calibrating || data.phase == .finished { Theme.night.opacity(0.65) }
                        if frames.columnWidth == 0, isDancing {
                            // Ha ott a kis YouTube-lejátszó, balra mellé kerül, vele egy magasságban.
                            silhouette
                                .frame(width: frames.video.map { $0.height * 4 / 3 }
                                       ?? min(400, geometry.size.width * 0.24))
                                .padding([.bottom, .trailing], frames.video == nil ? 28 : GameFrames.padding)
                                .padding(.trailing, frames.video?.width ?? 0)
                                .padding(.trailing, frames.video == nil ? 0 : GameFrames.padding)
                                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                        }
                        content
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .clipped()
                    Color.clear.frame(width: frames.columnWidth)
                }
                if let area = frames.dancers {
                    VStack(spacing: GameFrames.padding) {
                        if data.showsCamera { CameraPanel(camera: camera, colors: colors) }
                        Spacer(minLength: 0)
                        silhouette
                    }
                    .frame(width: area.width, height: area.height)
                    .position(x: area.midX, y: area.midY)
                }
                if let rect = frames.video {
                    MusicVideo(player: player, isSquare: video == .corner)
                        .frame(width: rect.width, height: rect.height)
                        .position(x: rect.midX, y: rect.midY)
                }
            }
        }
        .background(Theme.night)
    }

    private var video: GameFrames.Video {
        if !hasVideo { .absent } else if data.showsVideo { .large } else if isYouTube { .corner } else { .hidden }
    }

    private var isDancing: Bool {
        (data.phase == .playing || data.phase.isCountdown) && data.failure == nil
            && data.cameraStatus != .denied && data.cameraStatus != .missing
    }

    private var colors: [Color] { data.players.map(\.id.color) }

    @ViewBuilder private var content: some View {
        if let failure = data.failure {
            MessageCard(title: "A zene megállt", message: failure) {
                Button("Vissza a zenékhez", action: actions.exit).buttonStyle(.primary)
                    .keyboardShortcut(.cancelAction)
            }
        } else if data.phase == .finished {
            ResultsView(players: data.players, again: actions.restart, other: actions.exit)
        } else if data.cameraStatus == .denied {
            MessageCard(title: "Nem látlak még",
                        message: "Engedélyezd a kamerát: Rendszerbeállítások > Adatvédelem és biztonság > Kamera. "
                            + "Utána indítsd újra a számot.") {
                Button("Beállítások megnyitása") { openPrivacySettings("Privacy_Camera") }.buttonStyle(.primary)
                Button("Vissza a zenékhez", action: actions.exit).buttonStyle(.big).keyboardShortcut(.cancelAction)
            }
        } else if data.cameraStatus == .missing {
            MessageCard(title: "Nem találok kamerát",
                        message: "Csatlakoztass egy kamerát, vagy válassz másikat a beállításokban.") {
                Button("Vissza a zenékhez", action: actions.exit).buttonStyle(.primary)
                    .keyboardShortcut(.cancelAction)
            }
        } else if data.phase == .calibrating {
            calibration
        } else {
            play
        }
    }

    private var calibration: some View {
        VStack(spacing: 20) {
            Text(data.players.count > 1 ? "Álljatok be a kamera elé, hogy a lábatok is látszódjon"
                 : "Állj be a kamera elé, hogy a lábad is látszódjon")
                .font(Theme.display(34)).multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            CameraPanel(camera: camera, colors: colors)
                .frame(maxWidth: 1100)
            HStack(spacing: 24) {
                ForEach(data.players) { player in
                    VStack(alignment: .leading, spacing: 10) {
                        Text(player.name).font(Theme.display(28)).foregroundStyle(player.id.color)
                        Meter(value: player.calibration, color: player.id.color,
                              label: "\(player.name) beállása")
                        Text(player.calibration >= 1 ? "Kész!" : player.isVisible ? "Állj nyugodtan…" : "Még nem látlak")
                            .font(Theme.body(22))
                    }
                    .panel(padding: 18, border: player.id.color)
                }
            }
            .frame(maxWidth: 900)
            if data.players.count > 1 {
                HStack(spacing: 16) {
                    Text("Egyedül táncolsz?").font(Theme.body(24, .bold))
                    ForEach(data.players) { player in
                        Button("Csak \(player.name)") { actions.alone(player.id) }.buttonStyle(.big)
                    }
                }
            }
            HStack(spacing: 20) {
                Button("Kihagyás", action: actions.skip)
                    .buttonStyle(.primary)
                    .disabled(!data.players.contains(where: \.isVisible))
                Button("Vissza a zenékhez", action: actions.exit).buttonStyle(.big).keyboardShortcut(.cancelAction)
            }
        }
        .padding(28)
    }

    /// Játék közben is mindig látszik, hogy bármikor másik klipet lehessen választani.
    private var back: some View {
        ViewThatFits(in: .horizontal) {
            backButton { Label("Vissza a zenékhez", systemImage: "chevron.left") }
            backButton { Label("Vissza", systemImage: "chevron.left") }
            backButton { Image(systemName: "chevron.left") }
        }
    }

    private func backButton(@ViewBuilder label: () -> some View) -> some View {
        Button(action: actions.exit) { label().lineLimit(1).fixedSize() }
            .buttonStyle(BigButtonStyle(kind: .secondary, size: 22))
            .accessibilityLabel("Vissza a zenékhez")
            .opacity(data.isPaused ? 0 : 1)
    }

    /// A pontok és a gombok sora. Szünetben a gombok még egyszer, a sötétítés fölé is kikerülnek.
    private func topRow(controlsOnly: Bool = false) -> some View {
        let controls = VStack(spacing: 12) {
            back
            if hasVideo {
                if data.isPaused, !controlsOnly { switches.hidden() } else { switches }
            }
        }
        return HStack(alignment: .top) {
            ForEach(Array(data.players.enumerated()), id: \.element.id) { index, player in
                let isRight = index == 1
                if isRight { Spacer(minLength: 12); controls; Spacer(minLength: 12) }
                PlayerHUD(data: player, alignment: isRight ? .trailing : .leading)
                    .opacity(controlsOnly ? 0 : 1)
                    .accessibilityHidden(controlsOnly)
            }
            if data.players.count == 1 { Spacer(minLength: 12); controls }
        }
        .padding(28)
    }

    /// Kamerakép és videó ki-be; a kikapcsolt állapotot az áthúzott jel mutatja.
    private var switches: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 10) { switchPair(showsText: true) }
            VStack(spacing: 10) { switchPair(showsText: true) }
            HStack(spacing: 10) { switchPair(showsText: false) }
        }
    }

    @ViewBuilder private func switchPair(showsText: Bool) -> some View {
        toggle("Kamera", data.showsCamera ? "video.fill" : "video.slash.fill", isOn: data.showsCamera,
               label: "Kamerakép", key: "K", showsText: showsText, action: actions.toggleCamera)
        toggle("Videó", data.showsVideo ? "play.rectangle.fill" : "play.slash.fill", isOn: data.showsVideo,
               label: "A zene videója", key: "V", showsText: showsText, action: actions.toggleVideo)
    }

    private func toggle(_ title: String, _ symbol: String, isOn: Bool, label: String, key: String,
                        showsText: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: symbol).frame(width: 24)
                if showsText { Text(title) }
            }
            .fixedSize()
        }
        .buttonStyle(BigButtonStyle(kind: .secondary, size: 18))
        .help("\(label) ki-be (\(key))")
        .accessibilityLabel(label)
        .accessibilityValue(isOn ? "Bekapcsolva" : "Kikapcsolva")
    }

    @ViewBuilder private var play: some View {
        topRow()

        if case .countdown(let number) = data.phase, !data.isPaused {
            Countdown(number: number)
        }
        if let news = data.announcement, !data.isPaused {
            NewsBanner(news: news.news, players: data.players).id(news.until)
                // teljes szélességű pályánál ne érjen a sarokban lévő kis lejátszó alá
                .padding(.horizontal, video == .corner && !data.showsCamera ? GameFrames.cornerSide : 0)
                .frame(maxHeight: .infinity, alignment: .bottom).padding(.bottom, 40)   // a következő mozdulat kártyája látszik
        }
        if data.isWaitingForMusic, !data.isPaused {
            Text("Várom a zenét…").font(Theme.display(40)).panel(border: Theme.turquoise)
        }
        if data.isPaused {
            Theme.night.opacity(0.6)
            MessageCard(title: "Szünet", message: nil) {
                Button("Folytatás", action: actions.pause).buttonStyle(.primary)
                Button("Újrakezdés", action: actions.restart).buttonStyle(.big)
                Button("Vissza a zenékhez", action: actions.exit).buttonStyle(.big)
            }
            if hasVideo { topRow(controlsOnly: true).frame(maxHeight: .infinity, alignment: .top) }
        }
        // Esc és szóköz: szünet, illetve folytatás. K: kamerakép, V: videó.
        Group {
            Button("Szünet", action: actions.pause).keyboardShortcut(.cancelAction)
            Button("Szünet", action: actions.pause).keyboardShortcut(.space, modifiers: [])
            if hasVideo {
                Button("Kamerakép", action: actions.toggleCamera).keyboardShortcut("k", modifiers: [])
                Button("Videó", action: actions.toggleVideo).keyboardShortcut("v", modifiers: [])
            }
        }
        .opacity(0)
        .frame(width: 0, height: 0)
        .accessibilityHidden(true)
    }
}

extension GameSession.Phase {
    var isCountdown: Bool { if case .countdown = self { true } else { false } }
}

/// Nagy felirat: új fokozat, bemelegítés vagy a zene új része, az átvezetővel együtt.
private struct NewsBanner: View {
    let news: GameSession.Announcement.News
    let players: [HUDData]
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isBig = false

    /// Egyedül játszva nem kell a név.
    private func praise(_ id: PlayerID) -> String {
        guard players.count > 1, let player = players.first(where: { $0.id == id }) else { return "Teljesítve!" }
        return "\(player.name), teljesítve!"
    }

    private var text: (small: String, color: Color, big: String) {
        switch news {
        case .level(let player, let next):
            (praise(player), player.color,
             next.map { "Jön a \($0.level). fokozat!" } ?? "Mind a három fokozat kész!")
        case .warmUp: ("Utánozd a mozdulatokat!", Theme.turquoise, "Bemelegítés")
        case .dance: ("Bemelegítés kész!", Theme.turquoise, "Indul a tánc!")
        case .music(.intense): ("Felpörög a zene!", Theme.violet, "Ugorj nagyokat!")
        case .music(.calm): ("Nyugodt rész jön", Theme.turquoise, "Táncolj lazán!")
        case .music(.groove): ("Jön a ritmus!", Theme.turquoise, "Mozogj a zenére!")
        }
    }

    var body: some View {
        VStack(spacing: 6) {
            Text(text.small)
                .font(Theme.display(40)).foregroundStyle(text.color).neon(text.color)
            Text(text.big)
                .font(Theme.display(76)).foregroundStyle(Theme.gold).neon(Theme.sun, radius: 26)
        }
        .lineLimit(1).minimumScaleFactor(0.4)
        .shadow(color: Theme.night, radius: 0, x: 4, y: 4)
        .padding(28)
        .background(Theme.night.opacity(0.6), in: RoundedRectangle(cornerRadius: 28))
        .padding(.horizontal, 40)
        .scaleEffect(isBig && !reduceMotion ? 1.2 : 1)
        .allowsHitTesting(false)
        .onAppear {
            isBig = true
            withAnimation(.spring(duration: 0.5)) { isBig = false }
        }
    }
}

private struct Countdown: View {
    let number: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isBig = false

    var body: some View {
        Text("\(number)")
            .font(Theme.display(280))
            .foregroundStyle(Theme.gold)
            .shadow(color: Theme.night, radius: 0, x: 8, y: 8)
            .neon(Theme.sun, radius: 40)
            .scaleEffect(isBig && !reduceMotion ? 1.3 : 1)
            .task(id: number) {
                isBig = true
                withAnimation(.spring(duration: 0.4)) { isBig = false }
            }
    }
}
