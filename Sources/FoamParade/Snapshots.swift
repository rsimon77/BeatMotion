import AppKit
import BeatCore
import FoamCore
import MotionKit
import SwiftUI

/// Mintaképek a Habparádéról, kamera és ablak nélkül.
@MainActor
package enum FoamSnapshots {
    /// `--foam-snapshots <mappa>`.
    package static func run(into directory: URL) {
        do { try write(to: directory) } catch {
            FileHandle.standardError.write(Data("Nem sikerült a képek mentése: \(error)\n".utf8))
            exit(1)
        }
    }

    static func write(to directory: URL) throws {
        NSApplication.shared.setActivationPolicy(.prohibited)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let pages = pages()
        for (suffix, size) in [("1920", CGSize(width: 1920, height: 1080)), ("1280", CGSize(width: 1280, height: 720))] {
            for (name, view) in pages {
                try SnapshotImage.write(view, size: size, to: directory.appending(path: "hab-\(name)-\(suffix).png"))
            }
        }
    }

    private static func pages() -> [(String, AnyView)] {
        func layout(_ phase: FoamModel.Phase, scene: FoamScene = FoamScene()) -> AnyView {
            let model = FoamModel(camera: CameraController(), defaults: nil)
            return AnyView(FoamLayout(model: model, phase: phase, scene: { scene }))
        }
        var pages = [("kezdolap", layout(.start)), ("beallas", layout(.standing([0.6])))]
        for (name, trial, pose, pressed) in moments() {
            let outline = pose.map { stage.outline(BodyShape.outline(of: $0, build: PlayerOutlines.fallbackBuild), of: $0, player: 0) }
            pages.append((name, layout(.trial(trial), scene: FoamScene(trial, outline: outline, pressed: pressed))))
        }
        pages.append(("proba-jo", layout(.trialDone(FoamTrialResult(offset: 0.07, coverage: 0.93, pedals: 6, idleArea: 0.02, latency: 0.095)))))
        pages.append(("proba-gyenge", layout(.trialDone(FoamTrialResult(offset: 0.19, coverage: 0.61, pedals: 3, idleArea: 0.24, latency: 0.163)))))
        return pages
    }

    // MARK: Mintajátékos

    private static let space = BodySpace(torso: 0.288, hipHeight: 0.448, homeX: 0)
    private static let stage = StageMap(spaces: [space])

    /// Végigjátssza a próbát, és közben elteszi a megmutatandó pillanatokat.
    private static func moments() -> [(String, FoamTrial, BodyPose?, Double?)] {
        var trial = FoamTrial(stage: stage)
        var shots: [String: (FoamTrial, BodyPose?, Double?)] = [:]
        var pressed: (side: Double, frame: Int)?
        for frame in 0..<3600 where trial.result == nil {
            let time = Double(frame) / 30, old = trial, pose = pose(trial.step, time)
            trial.add([pose], time: time)
            if trial.pedals > old.pedals, case .pedal(_, let side) = old.step { pressed = (side, frame) }
            let green = pressed.flatMap { frame - $0.frame < 12 ? $0.side : nil }
            func shoot(_ name: String) { if shots[name] == nil { shots[name] = (trial, pose, green) } }
            switch trial.step {
            case .ready(.leftHand) where time > 1: shoot("proba-keszulj")
            case .follow(.leftHand, _) where trial.wipeShare > 0.62: shoot("proba-bal-kez")
            case .follow(.rightHand, _) where trial.wipeShare > 0.9: shoot("proba-jobb-kez")
            case .pedal(1, _): shoot("proba-pedal")
            case .still(let remaining) where remaining < 6: shoot("proba-allas")
            default: break
            }
        }
        var lost = shots["proba-bal-kez"]
        for i in 1...30 { lost?.0.add([nil], time: 1000 + Double(i) / 30) }
        lost?.1 = nil
        shots["proba-tavol"] = lost
        return shots.sorted { $0.key < $1.key }.map { ($0.key, $0.value.0, $0.value.1, $0.value.2) }
    }

    private static func pose(_ step: FoamTrial.Step, _ time: Double) -> BodyPose {
        var places: [Joint: SIMD2<Double>] = [
            .nose: [0, 2.02], .neck: [0, 1.84], .root: [0, 1.12],
            .leftShoulder: [-0.19, 1.8], .rightShoulder: [0.19, 1.8], .leftHip: [-0.12, 1.1], .rightHip: [0.12, 1.1],
            .leftKnee: [-0.15, 0.6], .rightKnee: [0.15, 0.6], .leftAnkle: [-0.18, 0.1], .rightAnkle: [0.18, 0.1],
        ]
        var hands: [Limb: SIMD2<Double>] = [.leftHand: [-0.3, 0.92], .rightHand: [0.3, 0.92]]
        switch step {
        case .ready(let limb) where !limb.isFoot: hands[limb] = FoamTrial.guide(limb, at: 0)
        case .follow(let limb, let guide): hands[limb] = guide
        case .pedal(_, let side):
            places[side < 0 ? .leftAnkle : .rightAnkle] = [side * 0.8, 0.12]
            places[side < 0 ? .leftKnee : .rightKnee] = [side * 0.5, 0.62]
        case .ready, .still, .done: break
        }
        for (limb, tip) in hands {
            let isLeft = limb == .leftHand, shoulder: SIMD2<Double> = [isLeft ? -0.19 : 0.19, 1.8]
            // A könyök kissé kifelé hajlik, a tenyér a csukló előtt van.
            let elbow = (shoulder + tip) / 2 + [isLeft ? -0.12 : 0.12, -0.06]
            places[isLeft ? .leftElbow : .rightElbow] = elbow
            places[isLeft ? .leftWrist : .rightWrist] = elbow + (tip - elbow) / 1.25
        }
        return BodyPose(time: time, points: places.mapValues(space.image))
    }
}
