import BeatCore
import FruitCore
import MotionKit
import Observation
import QuartzCore

/// A kezdőlapon választott helyszín.
package enum FruitPlaceChoice: Hashable, Sendable {
    case fixed(FruitPlace)
    /// Minden játéknál más.
    case surprise

    init?(saved: String) {
        if saved == "surprise" { self = .surprise } else if let place = FruitPlace(rawValue: saved) { self = .fixed(place) } else { return nil }
    }

    var saved: String {
        switch self {
        case .fixed(let place): place.rawValue
        case .surprise: "surprise"
        }
    }
}

/// Egy Gyümölcsvihar menete vagy kamerapróbája: kezdőképernyő → beállás → játék → eredmény.
@MainActor @Observable
package final class FruitModel {
    enum Phase {
        case start
        /// Játékosonként 0…1, mennyire állt már be.
        case standing([Double])
        case playing(FruitGame)
        case result(FruitGame)
        case trial(FruitTrial)
        case trialDone(FruitTrialResult)
    }

    private(set) var phase = Phase.start { didSet { updateMusic() } }
    var playerCount: Int { didSet { defaults?.set(playerCount, forKey: "gyumolcs.jatekosok") } }
    var difficulty: FruitDifficulty { didSet { defaults?.set(difficulty.rawValue, forKey: "gyumolcs.fokozat") } }
    /// „Egyéni igazítás”: tanuljon-e a játék a játékosokról.
    var adapts: Bool { didSet { defaults?.set(adapts, forKey: "kozos.igazitas") } }
    var choice: FruitPlaceChoice {
        didSet {
            defaults?.set(choice.saved, forKey: "gyumolcs.helyszin")
            if case .fixed(let chosen) = choice { place = chosen }
        }
    }
    /// Kamerapróba megy, nem játék.
    private(set) var isTrial = false
    /// Ennyien állnak a kamera elé; a próba mindig egy játékosé.
    var seats: Int { isTrial ? 1 : playerCount }
    /// A most látszó helyszín.
    private(set) var place: FruitPlace
    /// A háttér hullámfénye játékon kívül: az utoljára látott marad, hogy sehol ne ugorjon.
    @ObservationIgnored var restMood = 0.0
    /// A játék nélküli háttér.
    var restScene: FruitScene { FruitScene(place: place, mood: restMood) }
    /// A beállásnál látszik-e mindenki lába.
    private(set) var needsStepBack = false
    /// Egy ideje egyik játékos sem látszik.
    private(set) var isAway = false
    /// Megerősítésre vár a profilok törlése.
    var isAskingDeletion = false
    var deletionError: String?
    /// Egy játékosnál a kezdőlapon választott név.
    var pickedName: String? { didSet { defaults?.set(pickedName, forKey: "gyumolcs.jatekos") } }
    /// Aki egyedül játszik; ha a választott név már nincs meg, az első.
    var soloName: String? { pickedName.flatMap { names.contains($0) ? $0 : nil } ?? names.first }
    let camera: CameraController
    let names: [String]

    /// Ennyi ideig nem látszhat senki, mielőtt visszahívjuk őket.
    private static let awayAfter = 3.0
    /// Két kameraképkocka között a rajz legfeljebb ennyit fut előre.
    private static let maxAhead = 0.1

    @ObservationIgnored private var lineup = Lineup()
    /// Csak akkor van, amikor a játék a képernyőn látszik.
    @ObservationIgnored private var audio: (any FruitAudio)?
    @ObservationIgnored private let makeAudio: @MainActor () -> any FruitAudio
    @ObservationIgnored private let cameraID: String?
    @ObservationIgnored private let defaults: UserDefaults?
    @ObservationIgnored private let store: ProfileStore
    @ObservationIgnored private let trialFile: URL
    @ObservationIgnored private var trialStage = StageMap(spaces: [])
    /// A most játszók profiljának kulcsai.
    @ObservationIgnored private var keys: [String] = []
    @ObservationIgnored private var show = FruitShow()
    /// Mikor érkezett a legutóbbi képkocka, a gép órájával.
    @ObservationIgnored private(set) var frameArrived = 0.0
    @ObservationIgnored private var shownTime = 0.0
    @ObservationIgnored private var lastSeen = 0.0

    /// - Parameter names: a táncjátékban megadott nevek, balról jobbra; üres is lehet.
    package init(camera: CameraController, cameraID: String? = nil, names: [String] = [], defaults: UserDefaults? = .standard,
                 store: ProfileStore = ProfileStore(file: ProfileStore.defaultFile), trialFile: URL = FruitTrialLog.defaultFile,
                 makeAudio: @escaping @MainActor () -> any FruitAudio = { FruitSound() }) {
        self.camera = camera
        self.cameraID = cameraID
        self.names = names
        self.defaults = defaults
        self.store = store
        self.trialFile = trialFile
        self.makeAudio = makeAudio
        pickedName = defaults?.string(forKey: "gyumolcs.jatekos")
        let saved = defaults?.integer(forKey: "gyumolcs.jatekosok") ?? 0
        playerCount = (1...2).contains(saved) ? saved : max(1, min(2, names.count))
        difficulty = defaults?.string(forKey: "gyumolcs.fokozat").flatMap(FruitDifficulty.init) ?? .easy
        adapts = defaults?.object(forKey: "kozos.igazitas") as? Bool ?? true
        let choice = defaults?.string(forKey: "gyumolcs.helyszin").flatMap(FruitPlaceChoice.init) ?? .fixed(.beach)
        self.choice = choice
        place = switch choice {
        case .fixed(let chosen): chosen
        case .surprise: defaults?.string(forKey: "gyumolcs.utolso").flatMap(FruitPlace.init) ?? .beach
        }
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
        case .playing(let game): audio?.wave(game.wave)
        case .result: break
        default: audio?.wave(0)
        }
    }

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
        isAskingDeletion = false
        if choice == .surprise, !isTrial {
            place = FruitPlace.allCases.filter { $0 != place }.randomElement() ?? place
            defaults?.set(place.rawValue, forKey: "gyumolcs.utolso")
        }
        phase = .standing(Array(repeating: 0, count: seats))
    }

    func backToStart() {
        if case .playing(let game) = phase { restMood = show.mood(at: max(shownTime, game.time)) }
        camera.stopWatching()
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

    func deleteProfiles() {
        isAskingDeletion = false
        do {
            try store.delete()
            deletionError = nil
        } catch {
            NSLog("BeatMotion: a profilok nem törölhetők: \(error)")
            deletionError = "Nem sikerült törölni a profilokat. Próbáld újra később."
        }
    }

    func frame(_ found: [BodyPose], _ time: Double) {
        lineup.see(found, silhouettes: camera.silhouettes, time: time)
        switch phase {
        case .standing: stand(time)
        case .playing(var game):
            game.add(lineup.poses, time: time)
            frameArrived = CACurrentMediaTime()
            if lineup.poses.contains(where: { $0 != nil }) { lastSeen = time }
            let away = time - lastSeen > Self.awayAfter
            if away != isAway { isAway = away }
            let cues = show.follow(game, poses: lineup.poses, time: time)
            if game.isFinished {
                save(game)
                audio?.stop()
                audio?.play(.finish)
                isAway = false
                restMood = show.mood(at: max(shownTime, game.time))
                phase = .result(game)
                camera.stopWatching()
            } else {
                phase = .playing(game)
                cues.forEach { audio?.play($0) }
            }
        case .trial(var trial): follow(&trial, time)
        case .start, .result, .trialDone: break
        }
    }

    private func follow(_ trial: inout FruitTrial, _ time: Double) {
        let hit = trial.lastHit
        trial.add(lineup.poses, time: time)
        frameArrived = CACurrentMediaTime()
        if let new = trial.lastHit, new != hit { audio?.play(new.limb.isFoot ? .kick : .slice) }
        guard let result = trial.result else {
            phase = .trial(trial)
            return
        }
        audio?.play(.finish)
        phase = .trialDone(result)
        camera.stopWatching()
        do { try FruitTrialLog.append(result, to: trialFile) } catch { NSLog("BeatMotion: a kamerapróba nem menthető: \(error)") }
    }

    private func stand(_ time: Double) {
        let ready = lineup.stand(time: time)
        phase = .standing(lineup.progress)
        needsStepBack = lineup.needsStepBack
        guard let ready else { return }
        if isTrial {
            trialStage = StageMap(spaces: ready)
            frameArrived = CACurrentMediaTime()
            phase = .trial(FruitTrial(stage: trialStage))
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
        let game = FruitGame(stage: StageMap(spaces: ready), difficulty: difficulty, profiles: keys.map { saved[$0] ?? PlayerProfile() },
                             adapts: adapts, seed: UInt64.random(in: 1...UInt64.max))
        show = FruitShow(stage: game.stage, mood: restMood)
        shownTime = 0
        frameArrived = CACurrentMediaTime()
        lastSeen = time
        phase = .playing(game)
    }

    /// Csak végigjátszott játék után; a többi játékos profilja érintetlen marad.
    private func save(_ game: FruitGame) {
        guard adapts else { return }
        var all = store.load()
        for (key, profile) in zip(keys, game.learned) { all[key] = profile }
        do { try store.save(all) } catch { NSLog("BeatMotion: a profilok nem menthetők: \(error)") }
    }

    /// Amit most ki kell rajzolni. A játék órája két képkocka között is halad, és sosem megy vissza.
    func scene(now: Double = CACurrentMediaTime()) -> FruitScene {
        if case .trial(let trial) = phase {
            let pose = lineup.poses.first.flatMap { $0 }
            let outline = pose.flatMap { pose in lineup.outlines.first.flatMap { $0 }.map { trialStage.outline($0, of: pose, player: 0) } }
            var scene = FruitScene(trial: trial, outline: outline, time: trial.time + min(Self.maxAhead, max(0, now - frameArrived)), place: place)
            scene.mood = restMood
            return scene
        }
        guard case .playing(let game) = phase else { return restScene }
        shownTime = max(shownTime, game.time + min(Self.maxAhead, max(0, now - frameArrived)))
        return show.scene(game, poses: lineup.poses, outlines: lineup.outlines, time: shownTime, place: place)
    }
}

extension FruitScene {
    /// A kamerapróba képe: a kért gyümölcs a célon áll, a legutóbb felismert pedig szétesik, illetve elrepül.
    @MainActor init(trial: FruitTrial, outline: Outline?, time: Double, place: FruitPlace) {
        /// Olyan pályapontra állítjuk, ahol a gyümölcs éppen a célon van.
        func fruit(_ id: Int, _ limb: Limb, _ target: SIMD2<Double>, at moment: Double, state: Fruit.State = .flying) -> Fruit {
            let flight = 3.0, kind: FruitKind = limb.isFoot ? .melon : .apple
            return Fruit(id: id, kind: kind, player: 0, move: nil, start: moment - flight * (limb.isFoot ? 0.7 : 0.5), flight: flight,
                         radius: FruitTrial.radius, target: target,
                         enterX: limb.isFoot ? (target.x < 0 ? -2.4 : 2.4) : target.x, state: state)
        }
        var fruits: [Fruit] = []
        switch trial.step {
        case .ready(let request), .request(let request): fruits.append(fruit(request.index * 2, request.limb, request.target, at: time))
        case .walk, .done: break
        }
        if let hit = trial.lastHit, time - hit.time < FruitStage.effectTime {
            fruits.append(fruit(1, hit.limb, hit.target, at: hit.time, state: .hit(time: hit.time, direction: hit.direction, player: 0)))
        }
        self.init(fruits: fruits, outlines: [outline], time: time, place: place)
    }
}

/// A játék állása mellé, amit a rajz és a hang jegyez meg: a kezek csíkja és a hullámváltás.
struct FruitShow {
    private struct Hand: Hashable {
        let player: Int, limb: Limb
    }

    /// Ennyi ideig látszik a csík, és legalább ennyi idő van két suhintás hangja között.
    private static let trailTime = 0.18, swishGap = 0.45

    private var detector: StrikeDetector?
    private var trails: [Hand: [(time: Double, point: SIMD2<Double>)]] = [:]
    private var lastSwish = -Double.infinity
    private var moodFrom = 0.0
    private var moodTo = 0
    private var changedAt = 0.0

    /// - Parameter mood: a háttér, ahonnan a játék elején az első hullám fényére úszik.
    init(stage: StageMap? = nil, mood: Double = 0) {
        detector = stage.map { StrikeDetector(stage: $0) }
        moodFrom = mood
    }

    /// A háttér hullámfénye a játék `time` idejekor.
    func mood(at time: Double) -> Double { FruitScene.mood(from: moodFrom, to: Double(moodTo), elapsed: time - changedAt) }

    /// Egy játékbeli képkocka után; a megszólaltatandó jelzéseket adja. `time` a kamera ideje.
    mutating func follow(_ game: FruitGame, poses: [BodyPose?], time: Double) -> [FruitCue] {
        var cues = FruitCue.cues(for: game.events)
        let strikes = (detector?.add(poses, time: time) ?? []).filter { !$0.limb.isFoot }
        for strike in strikes {
            let hand = Hand(player: strike.player, limb: strike.limb)
            if trails[hand] == nil { trails[hand] = [(time - 0.03, strike.from)] }
            trails[hand]?.append((time, strike.to))
        }
        trails = trails.compactMapValues { points in
            let recent = points.filter { time - $0.time <= Self.trailTime }
            return recent.isEmpty ? nil : recent
        }
        if !strikes.isEmpty, cues.isEmpty, time - lastSwish >= Self.swishGap {
            lastSwish = time
            cues.append(.swish)
        }
        if game.wave != moodTo {
            (moodFrom, moodTo, changedAt) = (Double(moodTo), game.wave, game.time)
        }
        return cues
    }

    func scene(_ game: FruitGame, poses: [BodyPose?], outlines: [Outline?], time: Double, place: FruitPlace) -> FruitScene {
        let figures = game.stage.homes.indices.map { i -> Outline? in
            guard poses.indices.contains(i), let pose = poses[i], outlines.indices.contains(i), let outline = outlines[i] else { return nil }
            return game.stage.outline(outline, of: pose, player: i)
        }
        let homes = game.stage.homes
        return FruitScene(fruits: game.fruits, outlines: figures, trails: trails.values.map { $0.map(\.point) }, time: time, wave: game.wave,
                          giantHits: game.giantHits, place: place,
                          mood: mood(at: time),
                          leftPlayer: homes.count == 2 && homes[1] < homes[0] ? 1 : 0)
    }
}

extension FruitCue {
    /// Egy képkocka eseményeinek hangjai; ugyanaz a jelzés csak egyszer szól.
    static func cues(for events: [FruitEvent]) -> [FruitCue] {
        var result: [FruitCue] = []
        for event in events {
            let cue: FruitCue? = switch event {
            case .sliced: .slice
            case .kicked: .kick
            case .cactus: .cactus
            // Ritkítva, hogy ne szóljon minden találatnál.
            case .combo(let count): count == 3 || count == 5 || (count >= 10 && count % 10 == 0) ? .combo : nil
            case .giantHit: .giantHit
            case .giantBurst: .giantBurst
            case .waveEnd: .waveEnd
            case .launched, .missed, .finished: nil
            }
            if let cue, !result.contains(cue) { result.append(cue) }
        }
        return result
    }
}
