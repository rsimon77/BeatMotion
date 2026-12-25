import AppKit
import BeatCore
import Foundation
import MotionKit
import Observation
import QuartzCore

/// Egy játék a kalibrációtól az eredményig.
@MainActor @Observable
final class GameSession {
    enum Phase: Equatable { case calibrating, countdown(Int), playing, finished }

    /// A legutóbb elbírált mozdulat vagy hosszú akadály.
    struct Feedback: Equatable {
        var grade: Grade
        var points: Int
        var bonus = 0
    }

    struct PlayerState: Identifiable {
        let id: PlayerID
        let name: String
        /// Az éppen táncolt fokozat; ha teljesül, a következőre vált.
        var difficulty: Difficulty
        /// 0…1, mennyi van meg a mostani fokozatból.
        /// `nil`, ha az automatikus szintváltás ki van kapcsolva.
        var levelProgress: Double?
        /// Mindhárom fokozat teljesült.
        var hasFinishedLevels = false
        var isVisible = false
        /// 0…1, a kalibráció haladása.
        var calibration = 0.0
        /// Kalibráció után: látszanak-e a lábak.
        var legsVisible = true
        var judge: Judge
        var lastJudgement: Feedback?
        /// Növekszik minden új minősítésnél, animációhoz.
        var judgementCount = 0
        var nextMove: Move?
        /// Közeledő hosszú akadály.
        var nextHold: HoldKind?
        /// Az új eredmény jobb-e a korábbi legjobbnál; a `finished` fázisban érvényes.
        var isRecord = false
    }

    /// Hír a pálya alján, pár másodpercig látszik.
    struct Announcement: Equatable {
        enum News: Equatable {
            /// Teljesített fokozat; `next` az új, `nil`, ha a harmadik is megvan.
            case level(PlayerID, next: Difficulty?)
            case warmUp, dance
            /// A zene új részhez ért.
            case music(MusicSection)
        }
        var news: News
        var until: Double
    }

    private(set) var phase = Phase.calibrating
    private(set) var announcement: Announcement?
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
    @ObservationIgnored private(set) var rounds: [PlayerRound]
    @ObservationIgnored private var goals: [LevelGoal]
    @ObservationIgnored private var levelBeats: [Double] = []
    /// Ennek a játéknak a száma; a mozdulatok és a helyszínek sorrendje függ tőle.
    @ObservationIgnored private var play: UInt64 = 0
    /// A bemelegítés vége ütésben; `nil`, ha már túl vagyunk rajta.
    @ObservationIgnored private var warmUpEnd: Double?
    @ObservationIgnored private(set) var road = Road()
    @ObservationIgnored private let maps: SongMapStore
    /// Az előkészített zene térképe; `nil`, ha nincs, vagy kiderült, hogy nem illik a zenére.
    @ObservationIgnored private var map: SongMap?
    /// A térkép pergőütései, előre ritkítva, hogy a lámpa ne villódzzon.
    @ObservationIgnored private var mapSnares: [SectionFollower.Hit] = []
    /// A zene hossza a kör elején; reklám alatt a lejátszó mást mond.
    @ObservationIgnored private var musicLength = 0.0
    @ObservationIgnored private var mapCheck = MapCheck()
    @ObservationIgnored private var hasDrifted = false
    /// Térkép mellett kapott ritmusváltás; csak akkor kell, ha a térkép elcsúszott.
    @ObservationIgnored private var heldUpdate: TempoFollower.Update?
    /// Térkép nélkül játék közben gyűlik, a végén ebből lesz térkép.
    @ObservationIgnored private var heard: LiveSongMap?
    @ObservationIgnored private var heardSection: MusicSection?
    /// A zene dobmintáját tanulja; a két játékos ugyanazt kapja.
    @ObservationIgnored private var accentFollower = AccentFollower()
    /// Itt kezdődik a tánc a zenében.
    @ObservationIgnored private let danceStart: Double
    @ObservationIgnored private var tracker: PlayerTracker
    @ObservationIgnored private var countdown: Countdown?
    @ObservationIgnored private var monitor: MusicMonitor?
    @ObservationIgnored private var sceneTime: SceneTime
    @ObservationIgnored private var sceneEvents: [(revision: Int, events: [SceneState.Event])]
    @ObservationIgnored private var sceneHolds: [(revision: Int, holds: [SceneState.Hold])]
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
    /// A hang ennyivel később ér a táncoshoz, mint ahogy a lejátszó órája mutatja.
    private static let hearingDelay = 0.05

    /// `song.grid` nem lehet nil. A `listener` csak YouTube-nál van: játék közben pontosítja a ritmust.
    init(song: Song, player: any MusicPlayer, camera: CameraController, listener: RhythmListener?, library: Library,
         maps: SongMapStore) {
        self.song = song
        self.maps = maps
        let map = maps.load(song.id).flatMap { $0.isReady && $0.grid.confidence >= 0.5 ? $0 : nil }
        self.map = map
        mapSnares = map.map { BeatLights.snares(in: $0.hits) } ?? []
        grid = map?.grid ?? song.grid ?? BeatGrid(bpm: 120, anchors: [0], confidence: 0)
        self.player = player
        self.camera = camera
        self.listener = listener
        self.library = library
        let settings = library.settings
        self.settings = settings
        rounds = settings.players.map { PlayerRound(difficulty: settings.difficulty(of: $0)) }
        goals = settings.players.map { _ in LevelGoal() }
        danceStart = song.start ?? map?.danceStart ?? 0
        sceneTime = SceneTime(danceStart - Countdown.length)
        tracker = PlayerTracker(playerCount: settings.players.count)
        sceneEvents = settings.players.map { _ in (0, []) }
        sceneHolds = settings.players.map { _ in (-1, []) }
        players = settings.players.map {
            PlayerState(id: $0, name: settings.name(of: $0), difficulty: settings.difficulty(of: $0),
                        judge: Judge(events: [], difficulty: settings.difficulty(of: $0)))
        }
    }

    /// Előre ismeri-e az egész zenét.
    var isPrepared: Bool { map != nil }

    private var now: Double { CACurrentMediaTime() }

    /// Az utolsó másodperc dobütései a fényekhez, a látott zenei időben.
    @ObservationIgnored private var recentHits: [SectionFollower.Hit] = []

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

    /// Ketten voltak beállítva, de most csak egyikük táncol.
    func playAlone(_ id: PlayerID) {
        guard phase == .calibrating, players.count > 1, !isClosed else { return }
        let difficulty = settings.difficulty(of: id)
        rounds = [PlayerRound(difficulty: difficulty)]
        goals = [LevelGoal()]
        tracker = PlayerTracker(playerCount: 1)
        sceneEvents = [(0, [])]
        sceneHolds = [(-1, [])]
        players = [PlayerState(id: id, name: settings.name(of: id), difficulty: difficulty,
                               judge: Judge(events: [], difficulty: difficulty))]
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
        saveHeard()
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
    /// - Parameter host: a gépidő, amikor a kép megjelenik.
    func scene(at host: Double) -> SceneState {
        // A TV késését előre behozzuk, így a kép az ütéssel egyszerre látszik.
        let lead = player.clock.isRunning ? settings.screenDelay : 0
        let raw: Double? = switch phase {
        case .calibrating: danceStart - Countdown.length
        case .countdown: (countdown?.sceneTime(at: host)).map { $0 + danceStart }
        case .playing, .finished: player.clock.time(atHost: host).map { max($0, danceStart) + lead }
        }
        let time = sceneTime.update(raw, host: host, isFlowing: phase == .playing && player.clock.isRunning)
        let states = rounds.indices.map { i in
            let track = rounds[i].track
            if sceneEvents[i].revision != track.revision {
                sceneEvents[i] = (track.revision, track.items.map(Self.event))
            }
            if sceneHolds[i].revision != rounds[i].holdRevision {
                sceneHolds[i] = (rounds[i].holdRevision, rounds[i].holds.map(Self.hold))
            }
            return SceneState.Player(id: players[i].id, holds: sceneHolds[i].holds, events: sceneEvents[i].events,
                                     pose: rounds[i].pose(at: host), combo: rounds[i].judge.combo, offset: rounds[i].offset)
        }
        let loudness = map.map { $0.loudness(at: time) } ?? listener?.loudness
        var scene = SceneState(songTime: time, beat: grid.beat(at: time), players: states, road: road,
                          seed: song.seed &+ play, sound: song.sound ?? .neutral, isWinter: song.isWinter, isTouring: true, levelBeats: levelBeats,
                          section: rounds.first?.section ?? .groove, intro: intro(at: time), loudness: phase == .playing ? loudness : nil)
        // szünetben és várakozásnál a boombox megáll; hallgatás nélkül (`nil`) a ritmus szerint villog
        let isSounding = phase == .playing && !isPaused && player.clock.isRunning
        scene.look = map?.look
        scene.isCalm = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        scene.lights = .at(time: time, grid: grid, hits: map == nil ? recentHits : mapSnares.near(time),
                           loudness: isSounding ? loudness : 0,
                           section: scene.section, isCalm: scene.isCalm)
        return scene
    }

    /// A visszaszámlálás alatt fényalagútban repülünk, a zene indulására nyílik ki az első helyszín.
    private func intro(at time: Double) -> Double {
        switch phase {
        case .calibrating: 1
        case .countdown, .playing: min(1, max(0, (danceStart + 1.2 - time) / 2.4))
        case .finished: 0
        }
    }

    static func hold(_ item: HoldTrackItem) -> SceneState.Hold {
        SceneState.Hold(id: item.id, kind: item.hold.kind, start: item.start, end: item.end, beat: item.hold.beat,
                        isGood: item.isGood, isLabelled: item.isLabelled)
    }

    static func event(_ item: EventTrack.Item) -> SceneState.Event {
        let outcome: SceneState.Event.Outcome = switch item.outcome {
        case .upcoming: .upcoming
        case .skipped: .skipped
        case .judged(.miss): .missed
        case .judged(let grade): .hit(grade)
        }
        return SceneState.Event(id: item.id, move: item.move, time: item.time, beat: item.beat, outcome: outcome, isFunny: item.isFunny)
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
        player.seek(to: danceStart)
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
        musicLength = player.duration
        // más hosszú videóhoz a térkép nem illik
        if let known = map, player.duration > 0, abs(player.duration - known.duration) > 2 { map = nil }
        let sections = map?.sections ?? []
        grid = map?.grid ?? song.grid ?? grid
        mapCheck = MapCheck()
        heldUpdate = nil
        heardSection = nil
        // az egész játékra szól, hogy a ritmus menet közbeni pontosítása se rántson az úton
        road = Road(origin: danceStart, section: map?.section(at: danceStart) ?? .groove,
                    difficulty: rounds.contains { $0.difficulty == .kids } ? .kids : .normal,
                    isCalm: NSWorkspace.shared.accessibilityDisplayShouldReduceMotion)
        for part in sections where part.start > danceStart { road.change(to: part.section, at: part.start) }
        recentHits = []
        accentFollower = AccentFollower()
        announcement = nil
        // minden játék új koreográfia és új útvonal, de a két játékos ugyanazt táncolja
        play = UInt64.random(in: 0...UInt64(UInt32.max))
        for i in rounds.indices {
            rounds[i].newChart(grid: grid, duration: player.duration, seed: song.seed, play: play,
                               jumping: settings.jumpingAllowed, start: danceStart, warmUp: true, sections: sections)
            goals[i] = LevelGoal()
            players[i].difficulty = rounds[i].difficulty
            players[i].levelProgress = settings.levelsUp ? 0 : nil
            players[i].hasFinishedLevels = false
            players[i].judge = rounds[i].judge
            players[i].lastJudgement = nil
            players[i].nextMove = rounds[i].track.nextMove
            players[i].nextHold = nil
            players[i].isRecord = false
            publish(i)
        }
        warmUpEnd = rounds.first?.warmUpEnd
        // a bemelegítés után átvezető visz a tánc helyszínére
        levelBeats = warmUpEnd.map { [$0] } ?? []
        // az ismert zenénél az új részek átvezetői is előre megvannak
        for part in sections where part.start > danceStart {
            let beat = grid.beat(at: part.start).rounded()
            if beat > warmUpEnd ?? 0, WorldTour.hasRoom(atBeat: beat, levels: levelBeats) { levelBeats.append(beat) }
        }
        countdown = Countdown(start: now)
        monitor = nil
        sceneTime = SceneTime(danceStart - Countdown.length)
        isPaused = false
        setWaiting(false)
        phase = .countdown(Int(Countdown.length))
    }

    func startPlaying() {
        countdown = nil
        monitor = MusicMonitor(start: now)
        lastCommand = now
        lastFrame = now
        if !playerFailed {
            player.seek(to: danceStart)
            player.play()
        }
        phase = .playing
        announcement = Announcement(news: .warmUp, until: now + 4)
        refineRhythm()
    }

    private func refineRhythm() {
        guard !isRefining, let listener, let youtube = player as? YouTubePlayer else { return }
        isRefining = true
        listener.follow(youtube, known: grid, current: { [weak self, grid] in self?.grid ?? grid },
                        apply: { [weak self] in self?.apply($0, known: $1, hearing: $2, until: $3) })
    }

    func apply(_ update: TempoFollower.Update, known: BeatGrid, hearing: BeatAnalyzer.Hearing, until: Double) {
        guard !isClosed, !isAd else { return }
        if let map {
            // a térkép pontosabb az élő mérésnél, amíg egybeesik vele
            if update != .same { heldUpdate = update }
            guard phase == .playing, mapCheck.hear(hearing.grid, clearSince: hearing.clearSince, now: until, map: map.grid) else { return }
            leaveMap(at: until)
            switch heldUpdate {
            case .changed(let new, let from): follow(.changed(new, from: max(from, until + TempoFollower.notice)))
            case .some(let held): follow(held)
            case nil: break
            }
            heldUpdate = nil
            return
        }
        if song.grid != known { song.grid = known; hasLearned = true }
        guard phase == .playing else { return }
        follow(update)
    }

    /// A térkép elcsúszott a zenéhez képest: innentől a hallott zene számít.
    private func leaveMap(at time: Double) {
        map = nil
        hasDrifted = true
        for i in rounds.indices { rounds[i].forgetSections() }
        road.change(to: rounds.first?.section ?? .groove, at: time)
        let seen = grid.beat(at: time) + Road.previewBeats
        levelBeats.removeAll { $0 > seen }
    }

    private func follow(_ update: TempoFollower.Update) {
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

    func tick() {
        guard !isClosed else { return }
        for i in players.indices { publish(i) }
        if let shown = announcement, now > shown.until { announcement = nil }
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
        if state == .running { followMusic(at: host) }
        setWaiting(state == .waiting && !playerFailed)
        // Reklám után a YouTube néha az elejéről indul, a kért hely helyett.
        if state == .running, danceStart > 3, host - lastCommand > 2, let time = player.clock.time(atHost: host), time < danceStart - 2 {
            player.seek(to: danceStart)
            lastCommand = host
        }
        if state == .waiting, watched.hasStarted, player.status == .paused, host - lastCommand > 1.5 {
            // A videóban állították meg.
            isPaused = true
            setWaiting(false)
        } else if host - lastFrame > Self.cameraTimeout, let time = judgingTime(atHost: host) {
            for i in rounds.indices { judge(i, pose: nil, time: time - Self.cameraTimeout) }
        }
    }

    /// A bemelegítés vége és a zene új részei: hír, átvezető és a részhez illő mozdulatok.
    private func followMusic(at host: Double) {
        guard let time = player.clock.time(atHost: host) else { return }
        let beat = grid.beat(at: time)
        if let end = warmUpEnd, beat >= end - 2 {
            warmUpEnd = nil
            announcement = Announcement(news: .dance, until: host + 3)
        }
        showHolds(at: time)
        if let listener { hear(loudness: listener.loudness, section: listener.section, at: time) }
        followDrums(at: time, host: host)
        guard let section = map?.section(at: time) ?? listener?.section, let current = rounds.first?.section, section != current else { return }
        if map == nil { road.change(to: section, at: time) }
        for i in rounds.indices {
            rounds[i].follow(section, now: time, grid: grid, duration: player.duration, seed: song.seed, jumping: settings.jumpingAllowed)
            players[i].judge = rounds[i].judge
            players[i].nextMove = rounds[i].track.nextMove
        }
        guard map == nil else {
            // az út és az átvezető előre tudta, csak a hír hiányzik
            if warmUpEnd == nil, announcement == nil { announcement = Announcement(news: .music(section), until: host + 3) }
            return
        }
        // bemelegítés közben és egy másik átvezető közelében csak a mozdulatok váltanak
        let next = (beat + 4).rounded()
        guard warmUpEnd == nil, WorldTour.hasRoom(atBeat: next, levels: levelBeats) else { return }
        levelBeats.append(next)
        if announcement == nil { announcement = Announcement(news: .music(section), until: host + 3) }
    }

    /// Reklám alatt a lejátszó a reklám hosszát mondja; ami ilyenkor szól, az nem a zene.
    private var isAd: Bool { musicLength > 0 && abs(player.duration - musicLength) >= 2 }

    /// A kijelző a hosszú akadály előtt és az elején azt mutatja, hová kell állni.
    private func showHolds(at time: Double) {
        for i in rounds.indices {
            let next = rounds[i].holds.first { $0.outcome == .upcoming && $0.start + 0.8 > time }
            let kind = next.flatMap { $0.start - time < 2.5 ? $0.hold.kind : nil }
            if players[i].nextHold != kind { players[i].nextHold = kind }
        }
    }

    /// Térkép nélkül megjegyzi, amit a zenéből hallottunk. Csak számok, hang nem.
    func hear(loudness: Double?, section: MusicSection?, at time: Double) {
        guard map == nil, !isAd, let loudness, musicLength > 0 else { return }
        var heard = heard ?? LiveSongMap(duration: musicLength)
        heard.add(loudness: loudness, at: time)
        if let section, section != heardSection {
            heard.add(section: section, at: time)
            heardSection = section
        }
        self.heard = heard
    }

    /// Amit játék közben hallottunk, az a következő játéknál már előre ismert.
    private func saveHeard() {
        defer { heard = nil }
        // az elcsúszott térkép nem maradhat „kész”: a helyére kerül, amit hallottunk, vagy újra elő lehet készíteni
        if hasDrifted {
            maps.remove(song.id)
            hasDrifted = false
        }
        guard map == nil, let grid = song.grid, grid.confidence >= 0.5,
              let new = heard?.map(grid: grid, sound: song.sound ?? .neutral, danceStart: danceStart),
              new.heard.reduce(0, { $0 + $1.upperBound - $1.lowerBound }) >= 20 else { return }
        maps.add(new, for: song.id)
    }

    /// Ha a dobok mintája érezhetően más lett, a még nem látható mozdulatok ahhoz igazodnak, hír nélkül.
    private func followDrums(at time: Double, host: Double) {
        let hits = listener?.takeHits() ?? []
        if !isAd {
            accentFollower.add(hits, grid: grid)
            if map == nil { heard?.add(hits: hits) }
        }
        remember(hits, at: time + settings.screenDelay)
        guard let accents = accentFollower.change(from: rounds.first?.accents, at: host) else { return }
        for i in rounds.indices {
            rounds[i].follow(accents: accents, now: time, grid: grid, duration: player.duration, seed: song.seed,
                             jumping: settings.jumpingAllowed)
            players[i].judge = rounds[i].judge
            players[i].nextMove = rounds[i].track.nextMove
        }
    }

    /// A későn érkező ütés a mostani pillanattól számít, hogy a lámpa ne egyből teljes fénnyel gyulladjon ki.
    private func remember(_ hits: [SectionFollower.Hit], at time: Double) {
        recentHits.removeAll { $0.time < time - 1 || $0.time > time + 0.5 }
        for var hit in hits where hit.isHigh {
            hit.time = max(hit.time, time)
            if hit.time - (recentHits.last?.time ?? -.infinity) >= BeatLights.gap { recentHits.append(hit) }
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
        saveHeard()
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
        return time - Self.hearingDelay
    }

    private func judge(_ i: Int, pose: BodyPose?, time: Double) {
        let revision = rounds[i].track.revision, lastHold = rounds[i].lastHoldJudgement
        let results = rounds[i].play(pose: pose, songTime: time, grid: grid)
        let hold = rounds[i].lastHoldJudgement.flatMap { $0 != lastHold ? $0 : nil }
        guard rounds[i].track.revision != revision || hold != nil else { return }
        players[i].judge = rounds[i].judge
        var grades = results.map { (beat: $0.event.beat, grade: $0.grade) }
        if let last = results.last {
            players[i].lastJudgement = Feedback(grade: last.grade, points: last.points, bonus: last.bonus)
        }
        if let hold, let grade = hold.grade {
            players[i].lastJudgement = Feedback(grade: grade, points: hold.points)
            grades.append((hold.hold.beat, grade))
        }
        players[i].judgementCount += grades.count
        advanceLevel(i, grades, time: time)
        players[i].nextMove = rounds[i].track.nextMove
    }

    /// Ha a fokozat célja teljesült, a zene megállása nélkül jön a következő.
    private func advanceLevel(_ i: Int, _ results: [(beat: Double, grade: Grade)], time: Double) {
        // a bemelegítés pontot ér, de a fokozat célja csak utána számít
        let results = results.filter { result in rounds[i].warmUpEnd.map { result.beat >= $0 } ?? true }
        guard settings.levelsUp, !results.isEmpty, !players[i].hasFinishedLevels else { return }
        for result in results { goals[i].add(result.grade) }
        if goals[i].isReached {
            let next = rounds[i].difficulty.next
            announcement = Announcement(news: .level(players[i].id, next: next), until: now + 3.5)
            if let next {
                addLevel(after: grid.beat(at: time))
                rounds[i].levelUp(to: next, now: time, grid: grid, duration: player.duration, seed: song.seed,
                                  jumping: settings.jumpingAllowed)
                players[i].difficulty = next
                goals[i] = LevelGoal()
            } else {
                players[i].hasFinishedLevels = true
            }
        }
        players[i].levelProgress = goals[i].progress
    }

    /// Átvezető az új fokozathoz. A már eltervezettek közül ami túl közel van, elmarad; ha egy épp jön, az elég.
    private func addLevel(after beat: Double) {
        guard !levelBeats.contains(where: { $0 > beat && $0 < beat + 8 }) else { return }
        let next = (beat + 4).rounded()
        levelBeats.removeAll { $0 > next && $0 < next + 24 }
        levelBeats.append(next)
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
