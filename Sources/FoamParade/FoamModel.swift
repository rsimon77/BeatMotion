import BeatCore
import FoamCore
import Foundation
import MotionKit
import Observation
import QuartzCore

/// A Habparádé menete. Egyelőre csak a kamerapróba: kezdőképernyő → beállás → próba → eredmény.
@MainActor @Observable
package final class FoamModel {
    enum Phase {
        case start
        /// Játékosonként 0…1, mennyire állt már be.
        case standing([Double])
        case trial(FoamTrial)
        case trialDone(FoamTrialResult)
    }

    private(set) var phase = Phase.start
    /// A beállásnál látszik-e a játékos lába.
    private(set) var needsStepBack = false
    let camera: CameraController
    /// A táncjátékban megadott nevek, balról jobbra; üres is lehet.
    package let names: [String]

    @ObservationIgnored private let cameraID: String?
    // Ezt a kettőt majd a játék használja: a beállítások és a közös profilok.
    @ObservationIgnored private let defaults: UserDefaults?
    @ObservationIgnored private let store: ProfileStore
    @ObservationIgnored private let trialFile: URL
    /// A próba egy játékosé.
    @ObservationIgnored private var lineup = Lineup(players: 1)
    @ObservationIgnored private var stage = StageMap(spaces: [])
    /// A próba legutóbbi testhelyzetének ideje, és az utolsó, amelyik már kirajzolódott.
    @ObservationIgnored private var seenAt = 0.0
    @ObservationIgnored private var drawnAt = 0.0
    @ObservationIgnored private var latencies: [Double] = []
    /// A legutóbb eltalált pedál, a visszajelzéshez.
    @ObservationIgnored private var pressed: (side: Double, time: Double)?

    package init(camera: CameraController, cameraID: String? = nil, names: [String] = [], defaults: UserDefaults? = .standard,
                 store: ProfileStore = ProfileStore(file: ProfileStore.defaultFile), trialFile: URL = FoamTrialLog.defaultFile) {
        self.camera = camera
        self.cameraID = cameraID
        self.names = names
        self.defaults = defaults
        self.store = store
        self.trialFile = trialFile
    }

    var outlines: [Outline?] { lineup.outlines }

    func startTrial() {
        prepare()
        camera.watchPlayers(deviceID: cameraID) { [weak self] poses, time in self?.frame(poses, time) }
    }

    /// Tiszta lap a beálláshoz; a kamerát a `startTrial` indítja.
    func prepare() {
        lineup = Lineup(players: 1)
        needsStepBack = false
        phase = .standing([0])
    }

    func backToStart() {
        camera.stopWatching()
        phase = .start
    }

    /// Kilépés a játékból.
    package func close() { camera.stopWatching() }

    func frame(_ found: [BodyPose], _ time: Double) {
        lineup.see(found, silhouettes: camera.silhouettes, time: time)
        switch phase {
        case .standing: stand(time)
        case .trial(let trial): follow(trial, time)
        case .start, .trialDone: break
        }
    }

    private func stand(_ time: Double) {
        let ready = lineup.stand(time: time)
        needsStepBack = lineup.needsStepBack
        guard let ready else {
            phase = .standing(lineup.progress)
            return
        }
        stage = StageMap(spaces: ready)
        (seenAt, drawnAt, latencies, pressed) = (time, time, [], nil)
        phase = .trial(FoamTrial(stage: stage))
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

    /// Amit most ki kell rajzolni.
    func scene() -> FoamScene {
        guard case .trial(let trial) = phase else { return FoamScene() }
        let pose = lineup.poses.first.flatMap { $0 }
        let outline = pose.flatMap { pose in outlines.first.flatMap { $0 }.map { stage.outline($0, of: pose, player: 0) } }
        return FoamScene(trial, outline: outline, pressed: pressed.flatMap { seenAt - $0.time < FoamScene.pressTime ? $0.side : nil })
    }
}
