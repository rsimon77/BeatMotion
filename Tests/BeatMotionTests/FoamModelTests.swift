import BeatCore
@testable import BeatMotion
import FoamCore
@testable import FoamParade
import Foundation
import MotionKit
import Testing

/// Álló alak a kamera képén; a kép magassága az egység.
private func body(_ time: Double, x: Double = 0.9) -> BodyPose {
    BodyPose(time: time, points: [
        .nose: [x, 0.80], .neck: [x, 0.72], .root: [x, 0.45],
        .leftShoulder: [x - 0.08, 0.71], .leftElbow: [x - 0.10, 0.58], .leftWrist: [x - 0.11, 0.46],
        .rightShoulder: [x + 0.08, 0.71], .rightElbow: [x + 0.10, 0.58], .rightWrist: [x + 0.11, 0.46],
        .leftHip: [x - 0.05, 0.45], .leftKnee: [x - 0.05, 0.27], .leftAnkle: [x - 0.05, 0.08],
        .rightHip: [x + 0.05, 0.45], .rightKnee: [x + 0.05, 0.27], .rightAnkle: [x + 0.05, 0.08],
    ])
}

/// Hang helyett napló: a teszt valódi hangot nem szólaltat meg.
@MainActor
private final class SilentFoam: FoamAudio {
    var log: [String] = []
    var levels: [FoamLoop: Float] = [:]
    /// Volt-e valaha hangos.
    var heard: Set<FoamLoop> = []
    func play(_ cue: FoamCue) { log.append("\(cue)") }
    func loop(_ loop: FoamLoop, level: Float) {
        levels[loop] = level
        if level > 0 { heard.insert(loop) }
    }
    func window(_ index: Int) { if log.last != "ablak \(index)" { log.append("ablak \(index)") } }
    func stop() {
        levels = [:]
        log.append("csend")
    }
    var isQuiet: Bool { levels.values.allSatisfy { $0 == 0 } }
}

private func temporaryStore() -> (ProfileStore, URL) {
    let file = FileManager.default.temporaryDirectory.appending(path: "hab-\(UUID().uuidString)/profilok.json")
    return (ProfileStore(file: file), file)
}

private func profile(_ reach: Double) -> PlayerProfile {
    var profile = PlayerProfile()
    profile.reach = reach
    return profile
}

/// A teljes játék a beállástól az eredményig, kamera helyett bábukkal.
@MainActor
struct FoamPlayTests {
    private let store: ProfileStore, file: URL
    private let audio = SilentFoam()

    init() { (store, file) = temporaryStore() }

    private func model(names: [String] = ["Anna", "Bence"], defaults: UserDefaults? = nil) -> FoamModel {
        let audio = audio
        return FoamModel(camera: CameraController(), names: names, defaults: defaults, store: store, makeAudio: { audio })
    }

    /// Előbb nyugodtan áll, aztán a bábu a játék állása szerint mos.
    private final class Actors {
        var time = 0.0
        var puppets: [FoamPuppet] = []
    }

    private func spaces(_ count: Int) -> [BodySpace] { (count == 1 ? [0.9] : [0.55, 1.25]).map { BodySpace(torso: 0.27, hipHeight: 0.45, homeX: $0) } }

    private func run(_ model: FoamModel, _ actors: Actors, seconds: Double, isEmpty: Bool = false, until stop: () -> Bool = { false }) {
        let count = model.playerCount
        // 15 kép/mp: a játék ennyivel is ugyanúgy megy, a teszt pedig gyorsabb.
        for _ in 0..<Int(seconds * 15) where !stop() {
            actors.time += 1.0 / 15
            let poses: [BodyPose]
            if isEmpty {
                poses = []
            } else if case .playing(let game) = model.phase {
                if actors.puppets.isEmpty {
                    actors.puppets = spaces(count).enumerated().map { FoamPuppet(stage: game.stage, space: $1, player: $0, speed: 1.2) }
                }
                poses = actors.puppets.indices.map { actors.puppets[$0].pose(for: game, time: actors.time) }
            } else {
                poses = spaces(count).map { body(actors.time, x: $0.homeX) }
            }
            model.frame(poses, actors.time)
        }
    }

    private func isDone(_ model: FoamModel) -> Bool { if case .result = model.phase { true } else { false } }
    private func isPlaying(_ model: FoamModel) -> Bool { if case .playing = model.phase { true } else { false } }

    /// Csak áll, amíg a menet véget nem ér.
    private func idle(_ model: FoamModel) {
        model.prepare()
        for step in 1...5000 where !isDone(model) {
            let time = Double(step) / 10
            model.frame(spaces(model.playerCount).map { body(time, x: $0.homeX) }, time)
        }
    }

    @Test(arguments: [1, 2]) func aBabuVegigjatszikEgyMenetet(players: Int) throws {
        defer { try? FileManager.default.removeItem(at: file.deletingLastPathComponent()) }
        let model = model(), actors = Actors()
        model.playerCount = players
        model.enter()
        model.prepare()
        run(model, actors, seconds: 400) { isDone(model) }
        guard case .result(let game) = model.phase else { Issue.record("nem ért véget a játék"); return }
        #expect(game.stars == 3 && game.score > 4000 && game.washed.allSatisfy { $0 > 2 }, "\(game.score) \(game.washed)")
        #expect(audio.log.contains("ablak 3") && Array(audio.log.suffix(2)) == ["csend", "finish"])
        #expect(audio.heard == Set(FoamLoop.allCases) && audio.isQuiet)
    }

    @Test func aBeallitasokMegmaradnak() throws {
        let name = "teszt-\(UUID().uuidString)", defaults = try #require(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let first = model(defaults: defaults)
        #expect(first.playerCount == 2 && first.difficulty == .easy && first.adapts)
        first.playerCount = 1
        first.difficulty = .hard
        first.adapts = false
        first.pickedName = "Bence"
        let next = model(defaults: defaults)
        #expect(next.playerCount == 1 && next.difficulty == .hard && !next.adapts && next.soloName == "Bence" && next.name(0) == "Bence")
        #expect(defaults.integer(forKey: "hab.jatekosok") == 1 && defaults.string(forKey: "hab.fokozat") == "hard")
        #expect(defaults.string(forKey: "hab.jatekos") == "Bence" && defaults.object(forKey: "kozos.igazitas") as? Bool == false)
        // Törölt vagy átnevezett név: az első jön.
        #expect(model(names: ["Anna", "Dóra"], defaults: defaults).soloName == "Anna")
        #expect(model(names: [], defaults: defaults).name(0) == nil)
    }

    @Test func aProfilAJatekVegenMentodik() throws {
        defer { try? FileManager.default.removeItem(at: file.deletingLastPathComponent()) }
        try store.save(["Régi": profile(0.9), "Bence": profile(0.6)])
        let model = model(), actors = Actors()
        model.prepare()
        run(model, actors, seconds: 20)
        #expect(isPlaying(model) && store.load() == ["Régi": profile(0.9), "Bence": profile(0.6)])
        model.backToStart()
        #expect(store.load().count == 2)
        idle(model)
        guard case .result(let game) = model.phase else { Issue.record("nem ért véget a játék"); return }
        #expect(game.stars == 1)
        let saved = store.load()
        #expect(Set(saved.keys) == ["Régi", "Anna", "Bence"] && saved["Régi"] == profile(0.9))
        #expect(saved["Bence"] == game.learned[1])
    }

    @Test func kikapcsoltIgazitasNemMent() {
        let model = model()
        model.playerCount = 1
        model.adapts = false
        model.difficulty = .hard
        idle(model)
        #expect(isDone(model) && !FileManager.default.fileExists(atPath: file.path))
    }

    /// Mosás, szünet és emelkedés közben is.
    @Test func kilepeskorMindenHangElhallgat() {
        let model = model(), actors = Actors()
        model.playerCount = 1
        model.enter()
        model.prepare()
        run(model, actors, seconds: 60) { !audio.isQuiet }
        #expect(isPlaying(model) && !audio.isQuiet)
        run(model, actors, seconds: 1, isEmpty: true)
        #expect(audio.isQuiet)
        run(model, actors, seconds: 20) { !audio.isQuiet }
        #expect(!audio.isQuiet)
        // Ha a kamera képe elakad, a rajz veszi észre.
        _ = model.gameScene(now: model.frameArrived + 1)
        #expect(audio.isQuiet)
        run(model, actors, seconds: 20) { !audio.isQuiet }
        model.backToStart()
        #expect(audio.isQuiet && audio.log.last == "ablak 0")

        model.prepare()
        actors.puppets = []
        run(model, actors, seconds: 150) {
            if case .playing(let game) = model.phase, case .rising = game.phase { true } else { false }
        }
        guard case .playing(let game) = model.phase, case .rising = game.phase else { Issue.record("nem emelkedik"); return }
        model.close()
        #expect(audio.isQuiet && audio.log.last == "csend")
        // Utána már semmi nem szólhat.
        let count = audio.log.count
        run(model, actors, seconds: 5)
        #expect(audio.log.count == count && audio.isQuiet)
    }

    @Test func ujraUjMenetetIndit() {
        let model = model()
        model.playerCount = 1
        model.adapts = false
        model.difficulty = .hard
        idle(model)
        #expect(isDone(model))
        model.prepare()
        guard case .standing(let progress) = model.phase else { Issue.record("nem a beállás jött"); return }
        #expect(progress == [0])
        run(model, Actors(), seconds: 10) { isPlaying(model) }
        guard case .playing(let game) = model.phase else { Issue.record("nem indult el"); return }
        #expect(game.score == 0 && game.window == 0 && game.time < 1)
    }

    @Test func haSenkiNemLatszikHivjaVissza() {
        let model = model(), actors = Actors()
        model.prepare()
        run(model, actors, seconds: 10) { isPlaying(model) }
        run(model, actors, seconds: 2, isEmpty: true)
        #expect(isPlaying(model) && !model.isAway)
        run(model, actors, seconds: 2, isEmpty: true)
        #expect(model.isAway)
        run(model, actors, seconds: 0.1)
        #expect(!model.isAway)
    }

    /// Két képkocka között a rajz előreszalad, de szünetben áll.
    @Test func aRajzOrajaSimanHaladEsNemUgrikVissza() {
        let model = model(), actors = Actors()
        model.prepare()
        run(model, actors, seconds: 10) { if case .playing(let game) = model.phase { game.time > 1 } else { false } }
        guard case .playing(let game) = model.phase else { Issue.record("nem indult el"); return }
        let now = model.frameArrived
        #expect(model.gameScene(now: now).time == game.time)
        #expect(abs(model.gameScene(now: now + 0.05).time - game.time - 0.05) < 1e-9)
        #expect(abs(model.gameScene(now: now + 2).time - game.time - 0.1) < 1e-9)
        #expect(abs(model.gameScene(now: now).time - game.time - 0.1) < 1e-9)
        #expect(model.gameScene(now: now).outlines.compactMap { $0 }.count == 2)
    }

    /// Akinek a bokája a beálláskor nem látszik, attól a játék nem kér pedált.
    @Test func labNelkulNincsPedal() {
        let model = model()
        model.playerCount = 1
        model.prepare()
        for step in 1...600 where !isPlaying(model) {
            let time = Double(step) / 30
            var pose = body(time, x: 0.9)
            pose.points = pose.points.filter { ![.leftKnee, .rightKnee, .leftAnkle, .rightAnkle].contains($0.key) }
            model.frame([pose], time)
        }
        guard case .playing(let game) = model.phase else { Issue.record("nem indult el"); return }
        #expect(game.pedals.map(\.count) == [0])
    }

    @Test func azEsemenyekbolHangLesz() {
        let events: [FoamEvent] = [.pane(player: 0, .stainDone(.mud)), .pane(player: 0, .stainDone(.sticker)), .pane(player: 1, .stainDone(.web)),
                                   .pane(player: 0, .foamed), .pane(player: 0, .wiped(streakFree: true)), .pane(player: 1, .sponge(refilled: true)),
                                   .pedal(player: 0), .pedal(player: 1), .pigeonLanded(player: 0), .gustWarning, .bigPull(player: 0), .windowDone(0), .rise(to: 1), .finished]
        #expect(FoamCue.cues(for: events) == [.stain, .peel, .web, .foamed, .wiped, .pedal, .pigeon, .wind, .bigPull, .rise])
    }

    @Test func aCimACsillagokhozIllik() {
        #expect(Set((1...3).map { FoamLayout.title(stars: $0) }).count == 3 && FoamLayout.area(6.24) == "6,2")
    }
}

@MainActor
struct FoamModelTests {
    private let file = FileManager.default.temporaryDirectory.appending(path: "hab-\(UUID().uuidString)/proba.json")

    private func model(camera: CameraController = CameraController()) -> FoamModel {
        FoamModel(camera: camera, names: ["Anna", "Bence"], defaults: nil, trialFile: file, makeAudio: { SilentFoam() })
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
        model.prepare(isTrial: true)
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
        model.prepare(isTrial: true)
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
        model.prepare(isTrial: true)
        stand(model, seconds: 10) { isTrying(model) }
        model.backToStart()
        guard case .start = model.phase else { return #expect(Bool(false), "nem lépett vissza") }
        #expect(model.scene().glass == nil)
        #expect(!FileManager.default.fileExists(atPath: file.path))
    }

    @Test func kilepeskorLeallAKamera() async {
        let camera = CameraController(opening: { _ in })
        let model = model(camera: camera)
        model.start(isTrial: true)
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
