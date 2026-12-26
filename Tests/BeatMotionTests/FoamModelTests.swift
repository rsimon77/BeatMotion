import BeatCore
@testable import BeatMotion
import FoamCore
@testable import FoamParade
import Foundation
import MotionKit
import Testing

/// Álló alak a kamera képén; a kép magassága az egység.
private func body(_ time: Double) -> BodyPose {
    let x = 0.9
    return BodyPose(time: time, points: [
        .nose: [x, 0.80], .neck: [x, 0.72], .root: [x, 0.45],
        .leftShoulder: [x - 0.08, 0.71], .leftElbow: [x - 0.10, 0.58], .leftWrist: [x - 0.11, 0.46],
        .rightShoulder: [x + 0.08, 0.71], .rightElbow: [x + 0.10, 0.58], .rightWrist: [x + 0.11, 0.46],
        .leftHip: [x - 0.05, 0.45], .leftKnee: [x - 0.05, 0.27], .leftAnkle: [x - 0.05, 0.08],
        .rightHip: [x + 0.05, 0.45], .rightKnee: [x + 0.05, 0.27], .rightAnkle: [x + 0.05, 0.08],
    ])
}

@MainActor
struct FoamModelTests {
    private let file = FileManager.default.temporaryDirectory.appending(path: "hab-\(UUID().uuidString)/proba.json")

    private func model(camera: CameraController = CameraController()) -> FoamModel {
        FoamModel(camera: camera, names: ["Anna", "Bence"], defaults: nil, trialFile: file)
    }

    /// Mozdulatlan alak 30 kép/mp-cel, amíg a `stop` meg nem állítja.
    private func stand(_ model: FoamModel, seconds: Double, each: (Double) -> Void = { _ in }, until stop: () -> Bool) {
        for step in 1...Int(seconds * 30) where !stop() {
            let time = Double(step) / 30
            model.frame([body(time)], time)
            each(time)
        }
    }

    private func isTrying(_ model: FoamModel) -> Bool { if case .trial = model.phase { true } else { false } }

    @Test func aBeallasUtanJonAProba() {
        let model = model()
        model.prepare()
        guard case .standing(let progress) = model.phase else { return #expect(Bool(false), "nem a beállás jött") }
        #expect(progress == [0])
        stand(model, seconds: 10) { isTrying(model) }
        #expect(isTrying(model))
        model.frame([body(11)], 11)
        let scene = model.scene()
        #expect(scene.glass != nil && scene.guide != nil && scene.outline?.loops.isEmpty == false)
        #expect(!scene.tools.isEmpty)
    }

    @Test func aProbaEredmenyeMentodik() throws {
        defer { try? FileManager.default.removeItem(at: file.deletingLastPathComponent()) }
        let model = model()
        model.prepare()
        func isDone() -> Bool { if case .trialDone = model.phase { true } else { false } }
        // Minden képet 80 ms késéssel rajzolunk ki, és kétszer is: csak az első számít.
        stand(model, seconds: 80, each: { time in
            model.noteDrawn(at: time + 0.08)
            model.noteDrawn(at: time + 0.09)
            if !isDone() { #expect(!FileManager.default.fileExists(atPath: file.path)) }
        }, until: isDone)
        guard case .trialDone(let result) = model.phase else { return #expect(Bool(false), "nem ért véget a próba") }
        #expect(result.pedals == 0 && !result.isGood && result.isIdleGood)
        #expect(abs(try #require(result.latency) - 0.08) < 1e-6)
        let saved = try #require(JSONSerialization.jsonObject(with: Data(contentsOf: file)) as? [[String: Any]])
        #expect(saved.count == 1)
    }

    @Test func aFelbehagyottProbaNemMent() {
        let model = model()
        model.prepare()
        stand(model, seconds: 10) { isTrying(model) }
        model.backToStart()
        guard case .start = model.phase else { return #expect(Bool(false), "nem lépett vissza") }
        #expect(model.scene().glass == nil)
        #expect(!FileManager.default.fileExists(atPath: file.path))
    }

    @Test func kilepeskorLeallAKamera() async {
        let camera = CameraController(opening: { _ in })
        let model = model(camera: camera)
        model.startTrial()
        try? await Task.sleep(for: .milliseconds(100))
        #expect(camera.onPoses != nil)
        model.close()
        #expect(camera.onPoses == nil && !camera.silhouettesEnabled && camera.status == .off)
    }

    @Test func aTanacsMindenBukottReszhezSzol() {
        func advice(_ change: (inout FoamTrialResult) -> Void) -> [String] {
            var result = FoamTrialResult(offset: 0.05, coverage: 0.95, pedals: 6, idleArea: 0, latency: 0.09)
            change(&result)
            return FoamTrialCard.advice(result)
        }
        #expect(advice { _ in }.isEmpty)
        #expect(advice { $0.offset = 0.2 }.count == 1 && advice { $0.offset = nil }.count == 1)
        // A pontatlan kéz és a kihagyott sáv ugyanaz a baj.
        #expect(advice { $0.offset = 0.2; $0.coverage = 0.5 }.count == 1)
        #expect(advice { $0.pedals = 2 }.contains { $0.contains("lábfej") })
        #expect(advice { $0.idleArea = 0.4 }.contains { $0.contains("lógasd") })
        #expect(advice { $0.latency = 0.3 }.contains { $0.contains("program") })
        #expect(advice { $0 = FoamTrialResult(offset: nil, coverage: 0, pedals: 0, idleArea: 1, latency: 1) }.count == 4)
    }

    @Test func aHabKapcsoloMappatKer() {
        #expect(Command(["BeatMotion", "--foam-snapshots"]) == .unknown("--foam-snapshots"))
        #expect(Command(["BeatMotion", "--foam-snapshots", "/tmp/x"]) == .foamSnapshots("/tmp/x"))
    }
}
