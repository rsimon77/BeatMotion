import BeatCore
import FoamCore
import Foundation
import MotionKit
import Observation
import QuartzCore

/// Egy Habparádé menete vagy kamerapróbája: kezdőképernyő → beállás → játék → eredmény.
@MainActor @Observable
package final class FoamModel {
    enum Phase {
        case start
        /// Játékosonként 0…1, mennyire állt már be.
        case standing([Double])
        case playing(FoamGame)
        case result(FoamGame)
        case trial(FoamTrial)
        case trialDone(FoamTrialResult)
    }

    private(set) var phase = Phase.start { didSet { updateMusic() } }
    var playerCount: Int { didSet { defaults?.set(playerCount, forKey: "hab.jatekosok") } }
    var difficulty: FoamDifficulty { didSet { defaults?.set(difficulty.rawValue, forKey: "hab.fokozat") } }
    /// „Egyéni igazítás”: tanuljon-e a játék a játékosokról. Minden játékban közös.
    var adapts: Bool { didSet { defaults?.set(adapts, forKey: "kozos.igazitas") } }
    /// Egy játékosnál a kezdőlapon választott név.
    var pickedName: String? { didSet { defaults?.set(pickedName, forKey: "hab.jatekos") } }
    /// Aki egyedül játszik; ha a választott név már nincs meg, az első.
    var soloName: String? { pickedName.flatMap { names.contains($0) ? $0 : nil } ?? names.first }
    /// Kamerapróba megy, nem játék.
    private(set) var isTrial = false
    /// Ennyien állnak a kamera elé; a próba mindig egy játékosé.
    var seats: Int { isTrial ? 1 : playerCount }
    /// A beállásnál látszik-e mindenki lába.
    private(set) var needsStepBack = false
    /// Egy ideje egyik játékos sem látszik.
    private(set) var isAway = false
    let camera: CameraController
    /// A táncjátékban megadott nevek, balról jobbra; üres is lehet.
    package let names: [String]

    /// Ennyi ideig nem látszhat senki, mielőtt visszahívjuk őket.
    private static let awayAfter = 3.0
    /// Két kameraképkocka között a rajz legfeljebb ennyit fut előre; ha a kép ennél is tovább késik, a folyamatos hangok elhallgatnak.
    private static let maxAhead = 0.1, stalled = 0.5

    /// Csak akkor van, amikor a játék a képernyőn látszik.
    @ObservationIgnored private var audio: (any FoamAudio)?
    @ObservationIgnored private let makeAudio: @MainActor () -> any FoamAudio
    @ObservationIgnored private let cameraID: String?
    @ObservationIgnored private let defaults: UserDefaults?
    @ObservationIgnored private let store: ProfileStore
    @ObservationIgnored private let trialFile: URL
    /// A most játszók profiljának kulcsai.
    @ObservationIgnored private var keys: [String] = []
    @ObservationIgnored private var show = FoamShow()
    /// Mikor érkezett a legutóbbi képkocka, a gép órájával.
    @ObservationIgnored private(set) var frameArrived = 0.0
    @ObservationIgnored private var shownTime = 0.0
    @ObservationIgnored private var lastSeen = 0.0
    @ObservationIgnored private var lineup = Lineup()
    /// A próba színpada.
    @ObservationIgnored private var stage = StageMap(spaces: [])
    /// A próba legutóbbi testhelyzetének ideje, és az utolsó, amelyik már kirajzolódott.
    @ObservationIgnored private var seenAt = 0.0
    @ObservationIgnored private var drawnAt = 0.0
    @ObservationIgnored private var latencies: [Double] = []
    /// A legutóbb eltalált pedál, a visszajelzéshez.
    @ObservationIgnored private var pressed: (side: Double, time: Double)?

    package init(camera: CameraController, cameraID: String? = nil, names: [String] = [], defaults: UserDefaults? = .standard,
                 store: ProfileStore = ProfileStore(file: ProfileStore.defaultFile), trialFile: URL = FoamTrialLog.defaultFile,
                 makeAudio: @escaping @MainActor () -> any FoamAudio = { FoamSound() }) {
        self.camera = camera
        self.cameraID = cameraID
        self.names = names
        self.defaults = defaults
        self.store = store
        self.trialFile = trialFile
        self.makeAudio = makeAudio
        pickedName = defaults?.string(forKey: "hab.jatekos")
        let saved = defaults?.integer(forKey: "hab.jatekosok") ?? 0
        playerCount = (1...2).contains(saved) ? saved : max(1, min(2, names.count))
        difficulty = defaults?.string(forKey: "hab.fokozat").flatMap(FoamDifficulty.init) ?? .easy
        adapts = defaults?.object(forKey: "kozos.igazitas") as? Bool ?? true
    }

    /// Kettőnél csak két névvel írunk nevet: különben a kamera nem tudja, ki kicsoda.
    func name(_ player: Int) -> String? {
        // A próbán nincs név: bárki beállhat.
        if isTrial { return nil }
        if playerCount == 1 { return soloName }
        return names.count == 2 && names.indices.contains(player) ? names[player] : nil
    }

    var outlines: [Outline?] { lineup.outlines }

    /// Megjelent a képernyőn: innentől szól.
    package func enter() {
        guard audio == nil else { return }
        audio = makeAudio()
        updateMusic()
    }

    private func updateMusic() {
        switch phase {
        case .playing(let game): audio?.window(game.window)
        case .result: break
        default: audio?.window(0)
        }
    }

    private func silenceLoops() { FoamLoop.allCases.forEach { audio?.loop($0, level: 0) } }

    func start(isTrial: Bool = false) {
        prepare(isTrial: isTrial)
        camera.watchPlayers(deviceID: cameraID) { [weak self] poses, time in self?.frame(poses, time) }
    }

    /// Tiszta lap a beálláshoz; a kamerát a `start` indítja.
    func prepare(isTrial: Bool = false) {
        self.isTrial = isTrial
        lineup = Lineup(players: seats)
        needsStepBack = false
        isAway = false
        silenceLoops()
        phase = .standing(Array(repeating: 0, count: seats))
    }

    func backToStart() {
        camera.stopWatching()
        silenceLoops()
        isAway = false
        isTrial = false
        phase = .start
    }

    /// Kilépés a játékból.
    package func close() {
        camera.stopWatching()
        audio?.stop()
        audio = nil
    }

    func frame(_ found: [BodyPose], _ time: Double) {
        lineup.see(found, silhouettes: camera.silhouettes, time: time)
        switch phase {
        case .standing: stand(time)
        case .playing(var game): play(&game, time)
        case .trial(let trial): follow(trial, time)
        case .start, .result, .trialDone: break
        }
    }

    private func stand(_ time: Double) {
        let ready = lineup.stand(time: time)
        needsStepBack = lineup.needsStepBack
        guard let ready else {
            phase = .standing(lineup.progress)
            return
        }
        if isTrial {
            stage = StageMap(spaces: ready)
            (seenAt, drawnAt, latencies, pressed) = (time, time, [], nil)
            phase = .trial(FoamTrial(stage: stage))
            return
        }
        keys = []
        for player in ready.indices {
            var key = ProfileStore.key(name: name(player), player: player + 1)
            // Azonos névnél se írják felül egymást.
            while keys.contains(key) { key += "-\(player + 1)" }
            keys.append(key)
        }
        let saved = adapts ? store.load() : [:]
        show = FoamShow()
        (shownTime, lastSeen, frameArrived) = (0, time, CACurrentMediaTime())
        phase = .playing(FoamGame(stage: StageMap(spaces: ready), hasLegs: lineup.hasLegs, difficulty: difficulty,
                                  profiles: keys.map { saved[$0] ?? PlayerProfile() }, adapts: adapts, seed: UInt64.random(in: 1...UInt64.max)))
    }

    private func play(_ game: inout FoamGame, _ time: Double) {
        game.add(lineup.poses, time: time)
        frameArrived = CACurrentMediaTime()
        if lineup.poses.contains(where: { $0 != nil }) { lastSeen = time }
        let away = time - lastSeen > Self.awayAfter
        if away != isAway { isAway = away }
        let cues = show.follow(game, time: time)
        guard game.phase == .finished else {
            phase = .playing(game)
            cues.forEach { audio?.play($0) }
            for (loop, level) in show.loops(game) { audio?.loop(loop, level: level) }
            return
        }
        save(game)
        audio?.stop()
        audio?.play(.finish)
        isAway = false
        phase = .result(game)
        camera.stopWatching()
    }

    /// Csak végigjátszott menet után; a többi játékos profilja érintetlen marad.
    private func save(_ game: FoamGame) {
        guard adapts else { return }
        var all = store.load()
        for (key, profile) in zip(keys, game.learned) { all[key] = profile }
        do { try store.save(all) } catch { NSLog("BeatMotion: a profilok nem menthetők: \(error)") }
    }

    private func follow(_ old: FoamTrial, _ time: Double) {
        var trial = old
        trial.add(lineup.poses, time: time)
        seenAt = time
        if trial.pedals > old.pedals, case .pedal(_, let side) = old.step { pressed = (side, time) }
        guard var result = trial.result else {
            phase = .trial(trial)
            return
        }
        let sorted = latencies.sorted()
        result.latency = sorted.isEmpty ? nil : sorted[sorted.count / 2]
        phase = .trialDone(result)
        camera.stopWatching()
        do { try FoamTrialLog.append(result, to: trialFile) } catch { NSLog("BeatMotion: a kamerapróba nem menthető: \(error)") }
    }

    /// Egy új testhelyzet első kirajzolásakor: ennyivel a kamera képe után került képernyőre.
    func noteDrawn(at now: Double = CACurrentMediaTime()) {
        guard case .trial = phase, seenAt > drawnAt else { return }
        drawnAt = seenAt
        latencies.append(now - seenAt)
    }

    /// A játék képe. Az órája két képkocka között is halad, és sosem megy vissza.
    func gameScene(now: Double = CACurrentMediaTime(), calm: Bool = false) -> FoamGameScene {
        guard case .playing(let game) = phase else { return FoamGameScene() }
        if now - frameArrived > Self.stalled { silenceLoops() }
        let ahead = game.isPaused ? 0 : min(Self.maxAhead, max(0, now - frameArrived))
        shownTime = max(shownTime, game.time + ahead)
        return show.scene(game, poses: lineup.poses, outlines: lineup.outlines, time: shownTime, calm: calm)
    }

    /// A próba képe.
    func scene() -> FoamScene {
        guard case .trial(let trial) = phase else { return FoamScene() }
        let pose = lineup.poses.first.flatMap { $0 }
        let outline = pose.flatMap { pose in outlines.first.flatMap { $0 }.map { stage.outline($0, of: pose, player: 0) } }
        return FoamScene(trial, outline: outline, pressed: pressed.flatMap { seenAt - $0.time < FoamScene.pressTime ? $0.side : nil })
    }
}
