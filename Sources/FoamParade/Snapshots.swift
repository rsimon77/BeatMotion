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
        // `HAB_CSAK=eszkoz`: csak a foltok, szerszámok, galamb és pedálok; `HAB_CSAK=jatek`: csak a menet pillanatai.
        let only = ProcessInfo.processInfo.environment["HAB_CSAK"]
        if only != "jatek" { try props(into: directory) }
        if only != "eszkoz" { try played(into: directory) }
        if only != nil { return }
        try rooms(into: directory)
        let pages = pages()
        for (suffix, size) in sizes {
            for (name, view) in pages {
                try SnapshotImage.write(view, size: size, to: directory.appending(path: "hab-\(name)-\(suffix).png"))
            }
        }
    }

    private static let sizes = [("1920", CGSize(width: 1920, height: 1080)), ("1280", CGSize(width: 1280, height: 720))]

    private static func played(into directory: URL) throws {
        for players in 1...2 {
            try moments(players: players) { name, view in
                for (suffix, size) in sizes { try SnapshotImage.write(view, size: size, to: directory.appending(path: "hab-jatek\(players)-\(name)-\(suffix).png")) }
            }
        }
    }

    /// Foltok, szerszámok, galamb és pedálok; a fájl neve `eszkoz-<jelenet>.png`. `HAB_EMEL` az állvány emelkedése (m).
    private static func props(into directory: URL) throws {
        let lift = ProcessInfo.processInfo.environment["HAB_EMEL"].flatMap(Double.init) ?? 0
        for (name, scene, time) in propScenes() {
            var scene = scene
            scene.lift = lift
            var shot: (image: CGImage, gpu: Double)?, gpu = Double.infinity, bare = Double.infinity
            var empty = scene
            (empty.tools, empty.pedals, empty.pigeon) = ([], [], nil)
            for i in empty.panes.indices { empty.panes[i].stains = [] }
            // Több rajzolásból a legrövidebb GPU-idő, az üres jelenettel összevetve.
            for _ in 0..<8 {
                shot = GlassRenderer.image(scene, GlassWatcher.still(scene, time: time), width: 1920, height: 1080)
                gpu = min(gpu, shot?.gpu ?? .infinity)
                bare = min(bare, GlassRenderer.image(empty, GlassWatcher.still(empty, time: time), width: 1920, height: 1080)?.gpu ?? .infinity)
            }
            guard let shot, let png = NSBitmapImageRep(cgImage: shot.image).representation(using: .png, properties: [:]) else { throw CocoaError(.fileWriteUnknown) }
            try png.write(to: directory.appending(path: "eszkoz-\(name).png"))
            print("\(name): \((gpu * 10000).rounded() / 10) ms, nélkülük \((bare * 10000).rounded() / 10) ms")
        }
    }

    /// Mind a négy folt a játék saját szórásából.
    private static func stainedPane(width: Double = 2.2) -> FoamCore.Pane {
        FoamCore.Pane(center: 0, width: width, difficulty: .hard, window: 3, hasFeet: true, profile: PlayerProfile(), adapts: false, seed: 12)
    }

    /// Kézzel dolgozik a foltokon, hogy félig kopott, illetve félig leválasztott állapot is látsszon.
    private static func worked(_ pane: FoamCore.Pane) -> FoamCore.Pane {
        var pane = pane, tracker = ToolTracker(stage: stage), time = 0.0
        func hand(_ p: SIMD2<Double>) {
            var places = pose(.still(remaining: 1), time).points
            // A tenyér a csukló előtt van.
            let tip = space.image(p), elbow = space.image(p + [0.25, 0.1])
            places[.rightElbow] = elbow
            places[.rightWrist] = elbow + (tip - elbow) / 1.25
            time += 1.0 / 30
            _ = pane.add(tracker.add([BodyPose(time: time, points: places)], time: time), strikes: [], elapsed: 1.0 / 30)
        }
        func go(_ a: SIMD2<Double>, _ b: SIMD2<Double>, frames: Int) { for i in 0...frames { hand(a + (b - a) * Double(i) / Double(frames)) } }
        for stain in pane.stains {
            tracker = ToolTracker(stage: stage)
            time += 1
            switch stain.kind {
            case .mud, .dropping:
                for _ in 0..<1 {
                    go(stain.center - [0.08, 0], stain.center + [0.08, 0], frames: 6)
                    go(stain.center + [0.08, 0], stain.center - [0.08, 0], frames: 6)
                }
            case .sticker:
                go(stain.corner, stain.corner, frames: 14)
                go(stain.corner, stain.corner + stain.peel * 0.17, frames: 6)
            case .web: break
            }
        }
        return pane
    }

    private static func propScenes() -> [(String, GlassScene, Double)] {
        func blade(_ x: Double, _ y: Double, _ across: SIMD2<Double> = [1, 0]) -> Blade { Blade(center: [x, y], across: across) }
        func look(_ kind: ToolLook.Kind, _ x: Double, _ y: Double, _ v: SIMD2<Double>, _ width: Double, touching: Bool = true, across: SIMD2<Double> = [1, 0]) -> ToolLook {
            ToolLook(kind: kind, blade: blade(x, y, across), velocity: v, width: width, isTouching: touching)
        }
        func pane(_ glass: FoamCore.Glass, _ stains: [Stain] = []) -> GlassScene.Pane {
            .init(origin: glass.origin, size: glass.size, glass: glass, stains: stains)
        }
        let dirty = FoamCore.Glass(origin: [-1.1, 0.3], size: [2.2, 1.9], seed: 7)
        var foamy = dirty
        for pass in 0..<3 {
            for i in 0..<9 {
                let y = 0.45 + Double(i) * 0.2 + Double(pass) * 0.04
                foamy.rub(from: [-1.0, y], to: [i < 4 ? 0.9 : 0.25, y + 0.1], width: 0.24)
            }
        }
        for _ in 0..<90 { foamy.advance() }
        let fresh = stainedPane(), half = worked(fresh)

        var foam = GlassScene(panes: [pane(foamy, fresh.stains)], hand: [0.3, 1.2])
        foam.tools = [look(.sponge, -0.28, 1.25, [1.1, 0.2], 0.30), look(.sponge, 0.66, 1.62, [-0.1, -0.05], 0.30),
                      look(.brush, -0.55, 0.45, [0.8, 0], 0.24), look(.brush, 0.45, 0.45, [0, 0], 0.24, touching: false)]
        var worn = foam
        worn.panes = [pane(foamy, half.stains)]
        worn.tools = [look(.sponge, 0.0, 0.85, [-0.7, -0.7], 0.30, touching: false)]
        var clear = foam
        clear.panes = [pane(dirty, fresh.stains)]
        clear.tools = []
        var bright = clear
        bright.panes = [.init(origin: dirty.origin, size: dirty.size, stains: half.stains)]

        var wet = dirty
        wet.coverWithFoam()
        for i in 0..<30 {
            let y = { (k: Int) in 2.2 - Double(k) * 0.04 }
            wet.pull(from: blade(-0.55, y(i)), to: blade(-0.55, y(i + 1)), width: 0.42)
            wet.pull(from: blade(-0.16, y(i)), to: blade(-0.16, y(i + 1)), width: 0.42)
        }
        for i in 0..<28 {
            let x = { (k: Int) in 0.1 + Double(k) * 0.025 }
            wet.pull(from: blade(x(i), 1.75, [0, 1]), to: blade(x(i + 1), 1.75, [0, 1]), width: 0.36)
        }
        // Sok keskeny csík: ezekből indulnak a cseppek.
        for k in 0..<12 {
            let x = -1.0 + Double(k) * 0.17
            for i in 0..<6 { wet.pull(from: blade(x, 2.15 - Double(i) * 0.04), to: blade(x, 2.11 - Double(i) * 0.04), width: 0.09) }
        }
        for _ in 0..<150 { wet.advance() }
        var pull = GlassScene(panes: [pane(wet)], hand: [0.3, 1.2])
        pull.tools = [look(.squeegee, -0.36, 1.0, [0, -0.9], 0.36), look(.squeegee, 0.82, 1.75, [0.9, 0], 0.36, across: [0, 1])]

        var big = dirty
        big.coverWithFoam()
        for i in 0..<20 {
            let y = { (k: Int) in 2.2 - Double(k) * 0.05 }
            big.pull(from: blade(0, y(i)), to: blade(0, y(i + 1)), width: 2.2)
        }
        for _ in 0..<120 { big.advance() }
        var wide = GlassScene(panes: [pane(big)])
        wide.tools = [look(.wideSqueegee, 0, 1.2, [0, -1], 1.5)]

        var two = GlassScene(hand: [-0.8, 1.2])
        two.panes = [-1.7, 0.3].map { x in
            var glass = FoamCore.Glass(origin: [x, 0.3], size: [1.4, 1.9], seed: 5)
            for i in 0..<6 { glass.rub(from: [x + 0.1, 0.5 + Double(i) * 0.25], to: [x + 1.0, 0.6 + Double(i) * 0.25], width: 0.3) }
            return pane(glass)
        }
        two.pigeon = PigeonLook(place: [-0.75, 0.43], age: 2.1)
        two.pedals = [PedalLook(x: -1.7, press: 0, glow: 1), PedalLook(x: -0.35, press: 1, glow: 0), PedalLook(x: 1.7, press: 0, glow: 0)]
        two.tools = [look(.sponge, 0.95, 1.3, [0.3, 1], 0.30), look(.squeegee, -1.15, 1.55, [0, 0], 0.36, touching: false)]
        func bird(_ age: Double, _ leaving: Double?, _ chased: Bool) -> GlassScene {
            var scene = two
            scene.tools = []
            scene.pigeon = PigeonLook(place: [-0.75, 0.43], age: age, leaving: leaving, chased: chased)
            return scene
        }
        return [("habzo", foam, 3), ("kopott", worn, 3), ("foltok", clear, 3), ("foltok-tiszta", bright, 3), ("lehuzas", pull, 3), ("szeles", wide, 3),
                ("ket", two, 3.2), ("galamb-berepul", bird(0.25, nil, false), 3), ("galamb-keszul", bird(5, nil, false), 3),
                ("galamb-ijed", bird(5, 0.45, true), 3), ("galamb-pottyant", bird(5, 0.25, false), 3)]
    }

    /// A szobák tiszta üvegen át, három pillanatban és három napszakban; a fájl neve: `szoba-<szoba>-<mp>.png`.
    /// A `HAB_SZOBA` és a `HAB_IDO` környezeti változóval egy szoba tetszőleges pillanatai is kérhetők: `HAB_SZOBA=museum HAB_IDO=3,8.5`.
    /// `HAB_NAPSZAK` 0…3, `HAB_UNNEP` 0…1 az ünneplés, `HAB_JATEKOSOK=2` két ablakot ad.
    private static func rooms(into directory: URL) throws {
        let wish = ProcessInfo.processInfo.environment
        let times = wish["HAB_IDO"]?.split(separator: ",").compactMap { Double($0) } ?? [3, 8, 12.8, 21]
        for kind in RoomKind.allCases where wish["HAB_SZOBA"] == nil || wish["HAB_SZOBA"] == "\(kind)" {
            for (i, time) in times.enumerated() {
                var scene = GlassScene(room: kind, daylight: wish["HAB_NAPSZAK"].flatMap(Double.init) ?? [0, 1, 2, 3][i % 4], hand: i % 4 == 0 ? [-0.5, 1.5] : nil)
                scene.party = wish["HAB_UNNEP"].flatMap(Double.init) ?? 0
                if wish["HAB_JATEKOSOK"] == "2" { scene.panes = [-1.7, 0.3].map { .init(origin: [$0, 0.3], size: [1.4, 1.9]) } }
                for (suffix, size) in sizes {
                    guard let shot = GlassRenderer.image(scene, GlassWatcher.still(scene, time: time), width: Int(size.width), height: Int(size.height)),
                          let png = NSBitmapImageRep(cgImage: shot.image).representation(using: .png, properties: [:]) else { throw CocoaError(.fileWriteUnknown) }
                    try png.write(to: directory.appending(path: "szoba-\(kind)-\(time)-\(suffix).png"))
                    print("\(kind) \(time) \(suffix): \((shot.gpu * 10000).rounded() / 10) ms")
                }
            }
        }
        for (name, step) in [("koszos", 0), ("habos", 1), ("felig", 2)] {
            let kind = wish["HAB_SZOBA"].flatMap { name in RoomKind.allCases.first { "\($0)" == name } } ?? .livingRoom
            guard let shot = GlassRenderer.image(washed(kind, step), GlassWatcher.still(washed(kind, step), time: 3), width: 1920, height: 1080),
                  let png = NSBitmapImageRep(cgImage: shot.image).representation(using: .png, properties: [:]) else { throw CocoaError(.fileWriteUnknown) }
            try png.write(to: directory.appending(path: "uveg-\(name).png"))
            print("üveg, \(name): \((shot.gpu * 10000).rounded() / 10) ms")
        }
        if wish["HAB_SZOBA"] != nil { exit(0) }
    }

    /// 0: poros, 1: a bal fele habos, 2: a közepe már le van húzva.
    private static func washed(_ kind: RoomKind, _ step: Int) -> GlassScene {
        var glass = FoamCore.Glass(origin: [-1.1, 0.3], size: [2.2, 1.9], seed: 7)
        if step > 0 {
            for pass in 0..<3 {
                for i in 0..<9 {
                    let y = 0.45 + Double(i) * 0.2, shift = Double(pass) * 0.04
                    glass.rub(from: [-1.0, y + shift], to: [step == 1 ? 0.35 : 0.9, y + 0.1 + shift], width: 0.24)
                }
            }
        }
        if step > 1 {
            for i in 0..<30 {
                let y = { (k: Int) in 2.1 - Double(k) * 0.05 }
                glass.pull(from: Blade(center: [-0.45, y(i)], across: [1, 0]), to: Blade(center: [-0.45, y(i + 1)], across: [1, 0]), width: 0.42)
                glass.pull(from: Blade(center: [0.02, y(i) - 0.1], across: [1, 0]), to: Blade(center: [0.02, y(i + 1) - 0.1], across: [1, 0]), width: 0.42)
            }
        }
        for _ in 0..<150 { glass.advance() }
        return GlassScene(room: kind, panes: [.init(origin: glass.origin, size: glass.size, glass: glass)], hand: [0.3, 1.5])
    }

    private static func pages() -> [(String, AnyView)] {
        func layout(_ phase: FoamModel.Phase, scene: FoamScene = FoamScene()) -> AnyView {
            let model = FoamModel(camera: CameraController(), names: ["Anna", "Bence"], defaults: nil)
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
