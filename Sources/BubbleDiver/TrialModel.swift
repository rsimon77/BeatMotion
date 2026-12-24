import AppKit
import BeatCore
import BubbleCore
import MotionKit
import Observation
import QuartzCore
import SwiftUI

/// A próba menete: kezdő képernyő → beállás → egy perc kör → eredmény.
@MainActor @Observable
final class TrialModel {
    enum Phase {
        case start
        /// Játékosonként 0…1, mennyire állt már be.
        case standing([Double])
        case running(Trial)
        case done(TrialReport)
    }

    private(set) var phase = Phase.start
    private(set) var playerCount = 1
    /// A beállásnál látszik-e mindenki lába.
    private(set) var needsStepBack = false
    private(set) var swaps = 0
    let camera = CameraController()

    /// Játékosonként a legutóbbi testhelyzet és a hozzá tartozó átszámítás.
    @ObservationIgnored private(set) var poses: [BodyPose?] = []
    @ObservationIgnored private(set) var spaces: [BodySpace?] = []
    @ObservationIgnored private var tracker = PlayerTracker(playerCount: 1)
    @ObservationIgnored private var collectors: [CalibrationCollector] = []
    @ObservationIgnored private var standingSince: Double?
    @ObservationIgnored private var latencies: [Double] = []
    @ObservationIgnored private var lastDrawn = 0.0
    @ObservationIgnored private let pop = NSSound(named: "Pop")

    /// Ennyi ideig várunk a lábakra; utána nélkülük is indul, a hiányuk a mérésben látszik.
    private static let patience = 8.0

    var colors: [Color] { Array(DiverColor.players.prefix(playerCount)) }

    func start(players: Int) {
        playerCount = players
        tracker = PlayerTracker(playerCount: players)
        collectors = Array(repeating: CalibrationCollector(), count: players)
        poses = Array(repeating: nil, count: players)
        spaces = Array(repeating: nil, count: players)
        standingSince = nil
        latencies = []
        swaps = 0
        needsStepBack = false
        phase = .standing(Array(repeating: 0, count: players))
        camera.onPoses = { [weak self] poses, time in self?.frame(poses, time) }
        if camera.status != .running { Task { await camera.start(deviceID: nil) } }
    }

    func backToStart() {
        camera.onPoses = nil
        camera.stop()
        phase = .start
    }

    func noteSwap() { swaps += 1 }

    /// Egy új testhelyzet első kirajzolásakor: ennyivel a kamera képe után került képernyőre.
    func noteDrawn() {
        guard case .running(let trial) = phase, trial.now > lastDrawn else { return }
        lastDrawn = trial.now
        latencies.append(CACurrentMediaTime() - trial.now)
    }

    private func frame(_ found: [BodyPose], _ time: Double) {
        poses = tracker.assign(found, time: time)
        switch phase {
        case .standing: stand(time)
        case .running(var trial):
            let hits = trial.hits
            trial.add(poses, time: time)
            if trial.hits > hits {
                pop?.stop()
                pop?.play()
            }
            if trial.isFinished { finish(trial) } else { phase = .running(trial) }
        case .start, .done: break
        }
    }

    private func stand(_ time: Double) {
        var waitsForLegs = false
        for i in poses.indices {
            guard let pose = poses[i], let calibration = collectors[i].add(pose), let center = pose.center else { continue }
            if calibration.ankleHeight == nil { waitsForLegs = true }
            spaces[i] = BodySpace(calibration, homeX: center.x)
        }
        phase = .standing(collectors.map(\.progress))
        let ready = spaces.compactMap { $0 }
        guard ready.count == playerCount else { return }
        if standingSince == nil { standingSince = time }
        needsStepBack = waitsForLegs
        guard !waitsForLegs || time - standingSince! > Self.patience else { return }
        lastDrawn = 0
        phase = .running(Trial(spaces: ready, start: time, seed: .random(in: 1...UInt64.max)))
    }

    private func finish(_ trial: Trial) {
        // Az első képek még a felépülő képernyővel versenyeznek; a középértéket nem viszik el.
        let sorted = latencies.sorted()
        let report = trial.report(latency: sorted.isEmpty ? nil : sorted[sorted.count / 2], swaps: swaps)
        phase = .done(report)
        camera.onPoses = nil
        camera.stop()
        TrialLog.append(report, records: trial.records, players: playerCount)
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
