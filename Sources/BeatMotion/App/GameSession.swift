import BeatCore
import Foundation
import Observation
import QuartzCore

/// Egy játék a kalibrációtól az eredményig.
@MainActor @Observable
final class GameSession {
    enum Phase: Equatable { case calibrating, countdown(Int), playing, finished }

    struct PlayerState: Identifiable {
        let id: PlayerID
        var difficulty: Difficulty
        var isVisible = false
        /// 0…1, a kalibráció haladása.
        var calibration = 0.0
        /// Kalibráció után: látszanak-e a lábak.
        var legsVisible = true
        var judge: Judge
        var lastJudgement: Judgement?
        /// Növekszik minden új minősítésnél, animációhoz.
        var judgementCount = 0
        var nextMove: Move?
        /// Az új eredmény jobb-e a korábbi legjobbnál; a `finished` fázisban érvényes.
        var isRecord = false
    }

    private(set) var phase = Phase.calibrating
    private(set) var players: [PlayerState]
    private(set) var song: Song
    /// Pufferelés vagy reklám miatt áll a zene.
    private(set) var isWaitingForMusic = false
    private(set) var isPaused = false
    @ObservationIgnored let player: any MusicPlayer
    @ObservationIgnored let camera: CameraController

    /// Amire a mostani pálya épül. A `song.grid` ettől eltérhet: abba a megtanult, pontos ritmus kerül.
    @ObservationIgnored private var grid: BeatGrid
    @ObservationIgnored private var hasLearned = false
    @ObservationIgnored private let library: Library
    @ObservationIgnored private let listener: RhythmListener?
    @ObservationIgnored private let settings: Settings
    @ObservationIgnored private var rounds: [PlayerRound]
    @ObservationIgnored private var tracker: PlayerTracker
    @ObservationIgnored private var countdown: Countdown?
    @ObservationIgnored private var monitor: MusicMonitor?
    @ObservationIgnored private var sceneTime = SceneTime(-Countdown.length)
    @ObservationIgnored private var sceneEvents: [(revision: Int, events: [SceneState.Event])]
    @ObservationIgnored private var ticker: Task<Void, Never>?
    @ObservationIgnored private var activity: (any NSObjectProtocol)?
    @ObservationIgnored private var lastFrame = 0.0
    /// Az utolsó lejátszás/szünet parancs ideje; a lejátszó állapota késve követi.
    @ObservationIgnored private var lastCommand = 0.0
    @ObservationIgnored private var skipRequested = false
    @ObservationIgnored private var isRefining = false
    @ObservationIgnored private var isStarted = false
    @ObservationIgnored private var isClosed = false

    /// Ennyi kimaradt kamerakép után az események „kimaradtak” lesznek, hogy ne ragadjanak be.
    private static let cameraTimeout = 0.5

    /// `song.grid` nem lehet nil. A `listener` csak YouTube-nál van: játék közben pontosítja a ritmust.
    init(song: Song, player: any MusicPlayer, camera: CameraController, listener: RhythmListener?, library: Library) {
        self.song = song
        grid = song.grid ?? BeatGrid(bpm: 120, anchors: [0], confidence: 0)
        self.player = player
        self.camera = camera
        self.listener = listener
        self.library = library
        let settings = library.settings
        self.settings = settings
        rounds = settings.players.map { PlayerRound(difficulty: settings.difficulty(of: $0)) }
        tracker = PlayerTracker(playerCount: settings.players.count)
        sceneEvents = settings.players.map { _ in (0, []) }
        players = settings.players.map {
            PlayerState(id: $0, difficulty: settings.difficulty(of: $0),
                        judge: Judge(events: [], difficulty: settings.difficulty(of: $0)))
        }
    }

    private var now: Double { CACurrentMediaTime() }

    private var playerFailed: Bool {
        if case .failed = player.status { return true }
        return false
    }

    /// Kamera indítása és kalibráció.
    func start() {
        guard !isStarted, !isClosed else { return }
        isStarted = true
        activity = ProcessInfo.processInfo.beginActivity(options: [.userInitiated, .idleDisplaySleepDisabled],
                                                         reason: "Táncjáték")
        rewind()
        camera.onPoses = { [weak self] poses, time in self?.frame(poses, time: time) }
        Task { [weak self] in
            guard let self, !isClosed else { return }
            await camera.start(deviceID: settings.cameraID)
        }
        ticker = Task { [weak self] in
            while !Task.isCancelled, self != nil {
                self?.tick()
                try? await Task.sleep(for: .milliseconds(50))
            }
        }
    }

    /// Kalibráció kihagyása ésszerű alapértékekkel, ha már látszik valaki.
    func skipCalibration() {
        guard phase == .calibrating, !isClosed else { return }
        skipRequested = true
        advanceFromCalibration()
    }

    func togglePause() {
        guard !isClosed else { return }
        switch phase {
        case .countdown:
            isPaused.toggle()
            countdown?.setPaused(isPaused, at: now)
        case .playing:
            guard !playerFailed else { return }
            isPaused.toggle()
            if isPaused { player.pause() } else { player.play() }
            lastCommand = now
            lastFrame = now
            monitor?.restartPatience(at: now)
            setWaiting(false)
        case .calibrating, .finished:
            break
        }
    }

    /// Ugyanaz a zene és pálya elölről, új kalibráció nélkül.
    func restart() {
        guard phase != .calibrating, !isClosed else { return }
        rewind()
        startRound()
    }

    /// Mindent leállít: zene, kamera, belehallgatás.
    func close() {
        guard !isClosed else { return }
        isClosed = true
        // Félbehagyott játéknál se vesszen el, amit a ritmusról megtudtunk.
        if hasLearned, phase != .finished { library.store(song) }
        ticker?.cancel()
        ticker = nil
        camera.onPoses = nil
        camera.stop()
        player.close()
        listener?.stop()
        if let activity { ProcessInfo.processInfo.endActivity(activity) }
        activity = nil
    }

    /// A `NeonView` hívja képkockánként.
    func scene() -> SceneState {
        let host = now
        let raw: Double? = switch phase {
        case .calibrating: -Countdown.length
        case .countdown: countdown?.sceneTime(at: host)
        case .playing, .finished: player.clock.time(atHost: host)
        }
        let time = sceneTime.update(raw)
        let states = rounds.indices.map { i in
            let track = rounds[i].track
            if sceneEvents[i].revision != track.revision {
                sceneEvents[i] = (track.revision, track.items.map(Self.event))
            }
            return SceneState.Player(id: players[i].id, events: sceneEvents[i].events,
                                     pose: rounds[i].pose(at: host), combo: rounds[i].judge.combo)
        }
        return SceneState(songTime: time, beat: grid.beat(at: time), players: states,
                          seed: song.seed, sound: song.sound ?? .neutral, isTouring: true)
    }

    private static func event(_ item: EventTrack.Item) -> SceneState.Event {
        let outcome: SceneState.Event.Outcome = switch item.outcome {
        case .upcoming: .upcoming
        case .skipped: .skipped
        case .judged(.miss): .missed
        case .judged(let grade): .hit(grade)
        }
        return SceneState.Event(id: item.id, move: item.move, time: item.time, beat: item.beat, outcome: outcome)
    }

    /// A játékos pillanatnyi testhelyzete a sziluetthez.
    func currentPose(of id: PlayerID) -> BodyPose? {
        players.firstIndex { $0.id == id }.flatMap { rounds[$0].pose(at: now) }
    }

    // MARK: - Menet

    /// A zene az elejére, állva. A még el sem indított lejátszóhoz nem nyúl (a YouTube tekerésre elindulna).
    private func rewind() {
        guard !playerFailed, player.status != .loading, player.status != .ready else { return }
        player.pause()
        player.seek(to: 0)
        player.pause()
    }

    private func advanceFromCalibration() {
        // A pályához ismerni kell a zene hosszát.
        guard phase == .calibrating, !playerFailed, player.status != .loading, player.duration > 0,
              skipRequested || rounds.allSatisfy(\.isCalibrated) else { return }
        if skipRequested {
            for i in rounds.indices { rounds[i].useFallbackCalibration(at: now) }
        }
        startRound()
    }

    private func startRound() {
        grid = song.grid ?? grid
        for i in rounds.indices {
            rounds[i].newChart(grid: grid, duration: player.duration, seed: song.seed, jumping: settings.jumpingAllowed)
            players[i].judge = rounds[i].judge
            players[i].lastJudgement = nil
            players[i].nextMove = rounds[i].track.nextMove
            players[i].isRecord = false
            publish(i)
        }
        countdown = Countdown(start: now)
        monitor = nil
        sceneTime = SceneTime(-Countdown.length)
        isPaused = false
        setWaiting(false)
        phase = .countdown(Int(Countdown.length))
    }

    private func startPlaying() {
        countdown = nil
        monitor = MusicMonitor(start: now)
        lastCommand = now
        lastFrame = now
        if !playerFailed {
            player.seek(to: 0)
            player.play()
        }
        phase = .playing
        refineRhythm()
    }

    private func refineRhythm() {
        guard !isRefining, let listener, let youtube = player as? YouTubePlayer else { return }
        isRefining = true
        listener.follow(youtube, known: grid, current: { [weak self, grid] in self?.grid ?? grid },
                        apply: { [weak self] in self?.apply($0, known: $1) })
    }

    private func apply(_ update: TempoFollower.Update, known: BeatGrid) {
        guard !isClosed else { return }
        if song.grid != known { song.grid = known; hasLearned = true }
        guard phase == .playing else { return }
        switch update {
        case .same:
            break
        case .refined(let better):
            grid = better
            for i in rounds.indices { rounds[i].retime(better) }
        case .changed(let new, let from):
            grid = new
            for i in rounds.indices {
                rounds[i].continueChart(grid: new, from: from, duration: player.duration, seed: song.seed,
                                        jumping: settings.jumpingAllowed)
                players[i].judge = rounds[i].judge
                players[i].nextMove = rounds[i].track.nextMove
            }
        }
    }

    private func tick() {
        guard !isClosed else { return }
        for i in players.indices { publish(i) }
        switch phase {
        case .calibrating:
            advanceFromCalibration()
        case .countdown:
            guard let countdown else { return }
            if countdown.isOver(at: now) {
                startPlaying()
            } else if phase != .countdown(countdown.number(at: now)) {
                phase = .countdown(countdown.number(at: now))
            }
        case .playing:
            watchMusic()
        case .finished:
            break
        }
    }

    private func watchMusic() {
        let host = now
        if isPaused {
            // Magában a videóban is elindítható.
            if player.status == .playing, player.clock.isRunning, host - lastCommand > 1.5 {
                isPaused = false
                monitor?.restartPatience(at: host)
            }
            return
        }
        guard var watched = monitor else { return }
        let state = watched.update(host: host, running: player.clock.isRunning, time: player.clock.time(atHost: host),
                                   duration: player.duration, ended: player.status == .ended)
        monitor = watched
        if state == .finished { return finish() }
        setWaiting(state == .waiting && !playerFailed)
        if state == .waiting, watched.hasStarted, player.status == .paused, host - lastCommand > 1.5 {
            // A videóban állították meg.
            isPaused = true
            setWaiting(false)
        } else if host - lastFrame > Self.cameraTimeout, let time = judgingTime(atHost: host) {
            for i in rounds.indices { judge(i, pose: nil, time: time - Self.cameraTimeout) }
        }
    }

    private func finish() {
        if player.status != .ended, !playerFailed { player.pause() }
        for i in rounds.indices {
            let score = rounds[i].judge.score, key = players[i].id.rawValue
            players[i].judge = rounds[i].judge
            players[i].isRecord = score > song.best[key] ?? 0
            if players[i].isRecord { song.best[key] = score }
        }
        song.lastPlayed = .now
        library.store(song)
        setWaiting(false)
        phase = .finished
    }

    // MARK: - Kamera és pontozás

    private func frame(_ poses: [BodyPose], time: Double) {
        guard !isClosed else { return }
        lastFrame = time
        let assigned = tracker.assign(poses, time: time)
        let songTime = phase == .playing && !isPaused ? judgingTime(atHost: time) : nil
        for i in rounds.indices {
            rounds[i].see(assigned[i], time: time)
            if let songTime { judge(i, pose: assigned[i], time: songTime) }
            publish(i)
        }
        if phase == .calibrating { advanceFromCalibration() }
    }

    /// `nil`, ha a zene nem megy: olyankor nem pontozunk.
    private func judgingTime(atHost host: Double) -> Double? {
        guard player.clock.isRunning, let time = player.clock.time(atHost: host) else { return nil }
        return time - settings.screenDelay
    }

    private func judge(_ i: Int, pose: BodyPose?, time: Double) {
        let revision = rounds[i].track.revision
        let results = rounds[i].play(pose: pose, songTime: time, grid: grid)
        guard rounds[i].track.revision != revision else { return }
        players[i].judge = rounds[i].judge
        if let last = results.last {
            players[i].lastJudgement = last
            players[i].judgementCount += results.count
        }
        players[i].nextMove = rounds[i].track.nextMove
    }

    /// Csak valódi változásnál ír, hogy a felület ne frissüljön képkockánként.
    private func publish(_ i: Int) {
        let visible = rounds[i].pose(at: now) != nil
        let progress = (rounds[i].calibrationProgress * 20).rounded(.down) / 20
        let legs = rounds[i].legsVisible
        if players[i].isVisible != visible { players[i].isVisible = visible }
        if players[i].calibration != progress { players[i].calibration = progress }
        if players[i].legsVisible != legs { players[i].legsVisible = legs }
    }

    private func setWaiting(_ waiting: Bool) {
        if isWaitingForMusic != waiting { isWaitingForMusic = waiting }
    }
}
