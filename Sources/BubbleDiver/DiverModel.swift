import BeatCore
import BubbleCore
import MotionKit
import Observation
import QuartzCore
import SwiftUI

/// Egy játék vagy kamerapróba menete: kezdőképernyő → beállás → merülés → eredmény.
@MainActor @Observable
package final class DiverModel {
    enum Phase {
        case start
        /// Játékosonként 0…1, mennyire állt már be.
        case standing([Double])
        case diving(Dive)
        case result(Dive)
        case trial(Trial)
        case trialDone(TrialReport)
    }

    private(set) var phase = Phase.start { didSet { updateMusic() } }
    /// Kamerapróba megy, nem játék.
    private(set) var isTrial = false
    var playerCount: Int { didSet { defaults?.set(playerCount, forKey: "buborek.jatekosok") } }
    var difficulty: DiveDifficulty { didSet { defaults?.set(difficulty.rawValue, forKey: "buborek.fokozat") } }
    /// A beállásnál látszik-e mindenki lába.
    private(set) var needsStepBack = false
    private(set) var swaps = 0
    let camera: CameraController
    let names: [String]

    /// Játékosonként a legutóbbi testhelyzet és a hozzá tartozó átszámítás.
    @ObservationIgnored private(set) var poses: [BodyPose?] = []
    @ObservationIgnored private(set) var spaces: [BodySpace?] = []
    @ObservationIgnored private var silhouettes = PlayerOutlines()
    /// Csak akkor van, amikor a játék a képernyőn látszik.
    @ObservationIgnored private var sound: DiveSound?
    @ObservationIgnored private var hasLegs: [Bool] = []
    @ObservationIgnored private let cameraID: String?
    @ObservationIgnored private let defaults: UserDefaults?
    @ObservationIgnored private var tracker = PlayerTracker(playerCount: 1)
    @ObservationIgnored private var collectors: [CalibrationCollector] = []
    @ObservationIgnored private var standingSince: Double?
    @ObservationIgnored private var latencies: [Double] = []
    @ObservationIgnored private var lastDrawn = 0.0

    /// Ennyi ideig várunk a lábakra; utána nélkülük is indul, a hiányuk a mérésben látszik.
    private static let patience = 8.0

    /// - Parameter names: a táncjátékban megadott nevek, balról jobbra; üres is lehet.
    package init(camera: CameraController, cameraID: String? = nil, names: [String] = [], defaults: UserDefaults? = .standard) {
        self.camera = camera
        self.cameraID = cameraID
        self.names = names
        self.defaults = defaults
        let saved = defaults?.integer(forKey: "buborek.jatekosok") ?? 0
        playerCount = (1...2).contains(saved) ? saved : max(1, min(2, names.count))
        difficulty = defaults?.string(forKey: "buborek.fokozat").flatMap(DiveDifficulty.init) ?? .easy
    }

    /// Egy játékosnál a kamera nem tudja, melyikük az, ezért csak kettőnél írjuk ki.
    func name(_ player: Int) -> String? { playerCount == 2 && names.count == 2 ? names[player] : nil }

    /// Játékosonként a sziluett a kamera koordinátáiban.
    var outlines: [Outline?] { silhouettes.current }

    /// Megjelent a képernyőn: innentől szól.
    func enter() {
        guard sound == nil else { return }
        sound = DiveSound()
        updateMusic()
    }

    private func updateMusic() {
        guard let sound else { return }
        switch phase {
        case .diving(let game) where game.isLost: sound.music(nil)
        case .diving(let game): sound.music([.wave1, .wave2, .wave3][min(2, game.wave)])
        default: sound.music(.calm)
        }
    }

    func start(isTrial: Bool = false) {
        prepare(isTrial: isTrial)
        camera.silhouettesEnabled = true
        camera.onPoses = { [weak self] poses, time in self?.frame(poses, time) }
        if camera.status != .running { Task { await camera.start(deviceID: cameraID) } }
    }

    /// Tiszta lap a beálláshoz; a kamerát a `start` indítja.
    func prepare(isTrial: Bool = false) {
        self.isTrial = isTrial
        tracker = PlayerTracker(playerCount: playerCount)
        collectors = Array(repeating: CalibrationCollector(), count: playerCount)
        poses = Array(repeating: nil, count: playerCount)
        spaces = Array(repeating: nil, count: playerCount)
        silhouettes = PlayerOutlines()
        hasLegs = Array(repeating: false, count: playerCount)
        standingSince = nil
        latencies = []
        swaps = 0
        needsStepBack = false
        phase = .standing(Array(repeating: 0, count: playerCount))
    }

    func backToStart() {
        stopCamera()
        phase = .start
    }

    /// Kilépés a játékból.
    package func close() {
        stopCamera()
        sound?.stop()
        sound = nil
    }

    private func stopCamera() {
        camera.onPoses = nil
        camera.silhouettesEnabled = false
        camera.stop()
    }

    func noteSwap() { swaps += 1 }

    /// Egy új testhelyzet első kirajzolásakor: ennyivel a kamera képe után került képernyőre.
    func noteDrawn() {
        guard case .trial(let trial) = phase, trial.now > lastDrawn else { return }
        lastDrawn = trial.now
        latencies.append(CACurrentMediaTime() - trial.now)
    }

    func frame(_ found: [BodyPose], _ time: Double) {
        poses = tracker.assign(found, time: time)
        silhouettes.update(poses, found: found, frame: camera.silhouettes, time: time)
        switch phase {
        case .standing: stand(time)
        case .trial(var trial):
            let hits = trial.hits
            trial.add(poses, time: time)
            if trial.hits > hits { sound?.play(.seal) }
            if trial.isFinished { finish(trial) } else { phase = .trial(trial) }
        case .diving(var game):
            let old = game
            game.add(poses, time: time)
            if let sound { DiveCue.cues(from: old, to: game).forEach(sound.play) }
            if game.isFinished {
                phase = .result(game)
                stopCamera()
            } else {
                phase = .diving(game)
            }
        case .start, .result, .trialDone: break
        }
    }

    private func stand(_ time: Double) {
        var waitsForLegs = false
        for i in poses.indices {
            guard let pose = poses[i], let calibration = collectors[i].add(pose), let center = pose.center else { continue }
            hasLegs[i] = calibration.ankleHeight != nil
            if !hasLegs[i] { waitsForLegs = true }
            spaces[i] = BodySpace(calibration, homeX: center.x)
        }
        phase = .standing(collectors.map(\.progress))
        let ready = spaces.compactMap { $0 }
        guard ready.count == playerCount else { return }
        if standingSince == nil { standingSince = time }
        needsStepBack = waitsForLegs
        guard !waitsForLegs || time - standingSince! > Self.patience else { return }
        let seed = UInt64.random(in: 1...UInt64.max)
        if isTrial {
            lastDrawn = 0
            phase = .trial(Trial(spaces: ready, start: time, seed: seed))
        } else {
            phase = .diving(Dive(map: StageMap(spaces: ready), difficulty: difficulty, hasLegs: hasLegs, start: time, seed: seed))
        }
    }

    private func finish(_ trial: Trial) {
        // Az első képek még a felépülő képernyővel versenyeznek; a középértéket nem viszik el.
        let sorted = latencies.sorted()
        let report = trial.report(latency: sorted.isEmpty ? nil : sorted[sorted.count / 2], swaps: swaps)
        phase = .trialDone(report)
        stopCamera()
        TrialLog.append(report, records: trial.records, players: playerCount)
    }
}

/// A szabályok állása → rajz.
extension DiveScene {
    init(_ game: Dive, poses: [BodyPose?], outlines: [Outline?], name: (Int) -> String?) {
        divers = game.map.homes.indices.map { i in
            let pose = poses.indices.contains(i) ? poses[i] : nil
            let outline = outlines.indices.contains(i) ? outlines[i] : nil
            return Diver(color: DiverColor.players[i], name: name(i), home: game.map.homes[i],
                         outline: pose.flatMap { pose in outline.map { game.map.outline($0, of: pose, player: i) } },
                         limbs: pose.map { game.map.limbs(of: $0, player: i) } ?? [:])
        }
        // A betömött meglepetés és ütésnyom pontja közös, ezért arany.
        targets = game.leaks.map {
            Target(id: $0.id, center: $0.center, radius: $0.radius, color: $0.kind == .crack ? DiverColor.players[$0.player] : Theme.gold,
                   isFoot: $0.isFoot, progress: $0.progress, age: game.now - $0.openedAt, limit: $0.limit, kind: $0.kind)
        }
        bursts = game.seals.map {
            Burst(center: $0.leak.center, radius: $0.leak.radius, color: $0.leak.kind == .crack ? DiverColor.players[$0.leak.player] : Theme.gold,
                  age: game.now - $0.time, points: $0.points)
        }
        floods = game.floods.map {
            Flood(id: $0.leak.id, center: $0.leak.center, radius: $0.leak.radius, age: game.now - $0.time)
        }
        if let attack = game.attack, !game.isLost {
            if game.now < attack.hitsAt, game.isWaveRunning {
                approach = Approach(spot: attack.spot, radius: game.radius * 1.5, progress: max(0, (game.now - attack.startedAt) / Dive.approach))
            } else if game.now >= attack.hitsAt, game.now - attack.hitsAt < Self.shakeTime {
                hitAge = game.now - attack.hitsAt
            }
        }
        water = game.water
    }

    init(_ trial: Trial, spaces: [BodySpace?], poses: [BodyPose?], outlines: [Outline?]) {
        for i in trial.circles.indices {
            let home = trial.circles.count < 2 ? 0 : i == 0 ? -1.45 : 1.45, color = DiverColor.players[i]
            var diver = Diver(color: color, home: home)
            if let pose = poses[i], let space = spaces[i] {
                diver.outline = outlines[i].map { Outline(loops: $0.loops.map { $0.map { space.figure($0) + [home, 0] } }) }
                diver.limbs = space.limbs(of: pose).mapValues { $0 + [home, 0] }
            }
            divers.append(diver)
            if let circle = trial.circles[i] {
                targets.append(Target(id: Int(circle.openedAt * 10) + i, center: circle.center + [home, 0], radius: Trial.radius, color: color,
                                      isFoot: circle.isFoot, age: trial.now - circle.openedAt, limit: Trial.timeLimit))
            }
            if let outcome = trial.outcomes[i] {
                bursts.append(Burst(center: outcome.circle.center + [home, 0], radius: Trial.radius, color: color, age: trial.now - outcome.time,
                                    isHit: outcome.isHit))
            }
        }
    }
}

/// A mért számok naplója. Kép és testhelyzet nem kerül bele.
enum TrialLog {
    struct Entry: Codable {
        var date: Date
        var players: Int
        var report: TrialReport
        /// Körönként; az első mérésekben még nem volt.
        var records: [Trial.Record]?
    }

    static let file = URL.applicationSupportDirectory.appending(path: "Buborekbuvar/proba.json")

    static func append(_ report: TrialReport, records: [Trial.Record], players: Int) {
        var entries = (try? JSONDecoder().decode([Entry].self, from: Data(contentsOf: file))) ?? []
        entries.append(Entry(date: .now, players: players, report: report, records: records))
        try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? JSONEncoder().encode(entries).write(to: file, options: .atomic)
    }
}
