import BeatCore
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
}

struct GameActions {
    var skip: () -> Void = {}, pause: () -> Void = {}, restart: () -> Void = {}, exit: () -> Void = {}
    var alone: (PlayerID) -> Void = { _ in }
}

struct GameView: View {
    let app: AppModel
    let session: GameSession

    var body: some View {
        let data = GameScreenData(
            phase: session.phase, players: session.players.map(HUDData.init),
            isWaitingForMusic: session.isWaitingForMusic, isPaused: session.isPaused,
            failure: failure, cameraStatus: session.camera.status,
            announcement: session.announcement)
        GameLayout(data: data,
                   stage: NeonStage(id: "\(ObjectIdentifier(session))", scene: { session.scene() }),
                   camera: session.camera, player: session.player,
                   showsVideo: MusicVideo.hasVideo(session.player),
                   silhouette: AnyView(SilhouetteView(session: session)),
                   actions: GameActions(skip: { session.skipCalibration() }, pause: { session.togglePause() },
                                        restart: { session.restart() }, exit: { app.goHome() },
                                        alone: { session.playAlone($0) }))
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
    let showsVideo: Bool
    /// A játékosok neon körvonala; csak a játék alatt látszik, a jobb alsó sarokban.
    var silhouette: AnyView?
    var actions = GameActions()

    var body: some View {
        GeometryReader { geometry in
            HStack(spacing: 0) {
                // Minden rátét a bal oldali területen belül marad, így a videót semmi sem takarja.
                ZStack {
                    stage.equatable()
                    // A tarka világok felett is olvasható maradjon a szabadon álló szöveg.
                    if data.phase == .calibrating || data.phase == .finished { Theme.night.opacity(0.65) }
                    if !showsVideo, isDancing {
                        silhouette
                            .frame(width: min(400, geometry.size.width * 0.24))
                            .padding(28)
                            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                    }
                    content
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .clipped()
                if showsVideo {
                    column.frame(width: MusicVideo.columnWidth(in: geometry.size.width))
                }
            }
        }
        .background(Theme.night)
    }

    private var isDancing: Bool {
        (data.phase == .playing || data.phase.isCountdown) && data.failure == nil
            && data.cameraStatus != .denied && data.cameraStatus != .missing
    }

    private var colors: [Color] { data.players.map(\.id.color) }

    private var column: some View {
        VStack(spacing: 16) {
            MusicVideo(player: player)
            if isDancing { CameraPanel(camera: camera, colors: colors) }
            Spacer(minLength: 0)
            if isDancing { silhouette }
        }
        .padding(16)
    }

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
                        Text(player.id.rawValue).font(Theme.display(28)).foregroundStyle(player.id.color)
                        Meter(value: player.calibration, color: player.id.color,
                              label: "\(player.id.rawValue) beállása")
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
                        Button("Csak \(player.id.rawValue)") { actions.alone(player.id) }.buttonStyle(.big)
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

    @ViewBuilder private var play: some View {
        HStack(alignment: .top) {
            ForEach(Array(data.players.enumerated()), id: \.element.id) { index, player in
                let isRight = index == 1
                if isRight { Spacer(minLength: 12); back; Spacer(minLength: 12) }
                PlayerHUD(data: player, alignment: isRight ? .trailing : .leading)
            }
            if data.players.count == 1 { Spacer(minLength: 12); back }
        }
        .padding(28)

        if case .countdown(let number) = data.phase, !data.isPaused {
            Countdown(number: number)
        }
        if let news = data.announcement, !data.isPaused {
            LevelBanner(news: news, showsName: data.players.count > 1).id(news.until)
                .frame(maxHeight: .infinity, alignment: .bottom).padding(.bottom, 40)   // a következő mozdulat kártyája látszik
        }
        if data.isWaitingForMusic, !data.isPaused {
            Text("Várom a zenét…").font(Theme.display(40)).panel(border: Theme.rebeka)
        }
        if data.isPaused {
            Theme.night.opacity(0.6)
            MessageCard(title: "Szünet", message: nil) {
                Button("Folytatás", action: actions.pause).buttonStyle(.primary)
                Button("Újrakezdés", action: actions.restart).buttonStyle(.big)
                Button("Vissza a zenékhez", action: actions.exit).buttonStyle(.big)
            }
        }
        // Esc és szóköz: szünet, illetve folytatás.
        Group {
            Button("Szünet", action: actions.pause).keyboardShortcut(.cancelAction)
            Button("Szünet", action: actions.pause).keyboardShortcut(.space, modifiers: [])
        }
        .opacity(0)
        .frame(width: 0, height: 0)
        .accessibilityHidden(true)
    }
}

extension GameSession.Phase {
    var isCountdown: Bool { if case .countdown = self { true } else { false } }
}

/// Új fokozat: nagy felirat, a világváltással együtt.
private struct LevelBanner: View {
    let news: GameSession.Announcement
    let showsName: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isBig = false

    var body: some View {
        VStack(spacing: 6) {
            Text(showsName ? "\(news.player.rawValue), teljesítve!" : "Teljesítve!")
                .font(Theme.display(40)).foregroundStyle(news.player.color).neon(news.player.color)
            Text(news.next.map { "Jön a \($0.level). fokozat!" } ?? "Mind a három fokozat kész!")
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
