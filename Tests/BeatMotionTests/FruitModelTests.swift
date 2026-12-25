import BeatCore
@testable import BeatMotion
import Foundation
import FruitCore
@testable import FruitStorm
import MotionKit
import Testing

/// Hang helyett napló: a teszt valódi hangot nem szólaltat meg.
@MainActor
private final class SilentAudio: FruitAudio {
    var log: [String] = []
    func play(_ cue: FruitCue) { log.append("\(cue)") }
    func wave(_ index: Int) { if log.last != "wave \(index)" { log.append("wave \(index)") } }
    func stop() { log.append("stop") }
}

private func temporaryStore() -> (ProfileStore, URL) {
    let file = FileManager.default.temporaryDirectory.appending(path: "gyumolcs-\(UUID().uuidString)/profilok.json")
    return (ProfileStore(file: file), file)
}

/// Álló alak a kamera képén; a kép magassága az egység.
private func body(x: Double, _ time: Double) -> BodyPose {
    BodyPose(time: time, points: [
        .nose: [x, 0.80], .neck: [x, 0.72], .root: [x, 0.45],
        .leftShoulder: [x - 0.08, 0.71], .leftElbow: [x - 0.10, 0.58], .leftWrist: [x - 0.11, 0.46],
        .rightShoulder: [x + 0.08, 0.71], .rightElbow: [x + 0.10, 0.58], .rightWrist: [x + 0.11, 0.46],
        .leftHip: [x - 0.05, 0.45], .leftKnee: [x - 0.05, 0.27], .leftAnkle: [x - 0.05, 0.08],
        .rightHip: [x + 0.05, 0.45], .rightKnee: [x + 0.05, 0.27], .rightAnkle: [x + 0.05, 0.08],
    ])
}

@MainActor
struct FruitModelTests {
    private func model(store: ProfileStore, names: [String] = ["Anna", "Bence"], defaults: UserDefaults? = nil,
                       audio: SilentAudio = SilentAudio()) -> FruitModel {
        FruitModel(camera: CameraController(), names: names, defaults: defaults, store: store, makeAudio: { audio })
    }

    /// Végigjátszik egy játékot mozdulatlan alakokkal; a képkockákat a teszt adja.
    private func play(_ model: FruitModel) {
        model.prepare()
        for step in 1...3600 {
            let time = Double(step) / 30
            model.frame((0..<model.playerCount).map { body(x: 0.55 + 0.7 * Double($0), time) }, time)
            if case .result = model.phase { return }
        }
    }

    @Test func aHatterFenyeSehologySemUgrik() {
        let model = model(store: temporaryStore().0)
        play(model)
        guard case .result = model.phase else { return #expect(Bool(false), "nem ért véget a játék") }
        // Az eredménynél, a kezdőlapon és a beálláskor a játék végi fény marad.
        #expect(model.scene().mood == 2)
        model.backToStart()
        #expect(model.scene().mood == 2)
        model.prepare()
        #expect(model.scene().mood == 2)
        // Az új játékban lassan úszik vissza az első hullám fényére.
        var moods = [model.scene().mood]
        for step in 1...300 {
            let time = 200 + Double(step) / 30
            model.frame((0..<model.playerCount).map { body(x: 0.55 + 0.7 * Double($0), time) }, time)
            moods.append(model.scene(now: model.frameArrived).mood)
        }
        guard case .playing = model.phase else { return #expect(Bool(false), "nem indult el az új játék") }
        #expect(zip(moods, moods.dropFirst()).allSatisfy { $1 <= $0 && $0 - $1 < 0.05 })
        #expect(moods.last == 0)
    }

    @Test func aHarmasGombAGyumolcsotNyitja() {
        let library = Library(file: FileManager.default.temporaryDirectory.appending(path: "valaszto-\(UUID().uuidString).json"))
        library.settings.setNames(["Anna", "Bence"])
        let app = AppModel(library: library, playsIntro: true, defaults: nil, profiles: temporaryStore().0)
        app.endIntro()
        app.fruit()
        guard case .fruit(let fruit) = app.screen else { return #expect(Bool(false), "nem indult a Gyümölcsvihar") }
        #expect(fruit.names == ["Anna", "Bence"])
        app.chooseGame()
        guard case .chooser = app.screen else { return #expect(Bool(false), "nem jött vissza a választó") }
    }

    @Test func aBeallitasokMegmaradnak() throws {
        let name = "teszt-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let store = temporaryStore().0
        let first = model(store: store, defaults: defaults)
        #expect(first.playerCount == 2 && first.difficulty == .easy && first.adapts)
        #expect(first.choice == .fixed(.beach) && first.place == .beach)
        first.playerCount = 1
        first.difficulty = .hard
        first.adapts = false
        first.choice = .fixed(.moon)
        #expect(first.place == .moon)
        let next = model(store: store, defaults: defaults)
        #expect(next.playerCount == 1 && next.difficulty == .hard && !next.adapts)
        #expect(next.choice == .fixed(.moon) && next.place == .moon)
        #expect(defaults.string(forKey: "gyumolcs.helyszin") == "moon")
        #expect(defaults.object(forKey: "kozos.igazitas") as? Bool == false)
    }

    @Test func aMeglepetesNemAdjaKetszerUgyanazt() {
        let model = model(store: temporaryStore().0)
        model.choice = .surprise
        var seen: Set<FruitPlace> = []
        var last = model.place
        for _ in 0..<60 {
            model.prepare()
            #expect(model.place != last)
            last = model.place
            seen.insert(last)
        }
        #expect(seen == Set(FruitPlace.allCases))
    }

    @Test func aProfilAJatekVegenMentodik() throws {
        let (store, file) = temporaryStore()
        defer { try? FileManager.default.removeItem(at: file.deletingLastPathComponent()) }
        var other = PlayerProfile()
        other.reach = 0.9
        try store.save(["Régi": other])
        let audio = SilentAudio()
        let model = model(store: store, audio: audio)
        model.enter()
        model.prepare()
        for step in 1...150 {
            model.frame([body(x: 0.55, Double(step) / 30), body(x: 1.25, Double(step) / 30)], Double(step) / 30)
        }
        // Játék közben még semmi nem változik a fájlban.
        #expect(store.load().count == 1)
        play(model)
        guard case .result(let game) = model.phase else { return #expect(Bool(false), "nem ért véget a játék") }
        #expect(game.isFinished && game.stars == 1)
        let saved = store.load()
        #expect(Set(saved.keys) == ["Régi", "Anna", "Bence"] && saved["Régi"] == other)
        #expect(saved["Anna"]?.moves.isEmpty == false)
        // Az eredménynél előbb minden elhallgat, aztán szól a zárójel.
        #expect(Array(audio.log.suffix(2)) == ["stop", "finish"])
        #expect(audio.log.contains("wave 2") && audio.log.contains("waveEnd"))
        model.deleteProfiles()
        #expect(store.load().isEmpty && model.deletionError == nil)
    }

    @Test func kikapcsoltIgazitasNemMent() {
        let (store, file) = temporaryStore()
        let model = model(store: store)
        model.adapts = false
        play(model)
        guard case .result = model.phase else { return #expect(Bool(false), "nem ért véget a játék") }
        #expect(!FileManager.default.fileExists(atPath: file.path))
    }

    @Test func azonosNevuekNemIrjakFelulEgymast() {
        let (store, file) = temporaryStore()
        defer { try? FileManager.default.removeItem(at: file.deletingLastPathComponent()) }
        play(model(store: store, names: ["Anna", "Anna"]))
        #expect(store.load().count == 2)
    }

    @Test func haSenkiNemLatszikHivjaVissza() {
        let model = model(store: temporaryStore().0)
        model.prepare()
        var time = 0.0
        func step(_ players: [Double], _ count: Int) {
            for _ in 0..<count {
                time += 1.0 / 30
                model.frame(players.map { body(x: $0, time) }, time)
            }
        }
        step([0.55, 1.25], 90)
        guard case .playing = model.phase else { return #expect(Bool(false), "nem indult el") }
        step([], 60)
        #expect(!model.isAway)
        step([], 60)
        #expect(model.isAway)
        step([0.55], 1)
        #expect(!model.isAway)
    }

    @Test func aRajzOrajaSimanHaladEsNemUgrikVissza() {
        let model = model(store: temporaryStore().0)
        model.prepare()
        for step in 1...120 { model.frame([body(x: 0.55, Double(step) / 30), body(x: 1.25, Double(step) / 30)], Double(step) / 30) }
        guard case .playing(let game) = model.phase else { return #expect(Bool(false), "nem indult el") }
        let now = model.frameArrived
        #expect(model.scene(now: now).time == game.time)
        #expect(abs(model.scene(now: now + 0.05).time - game.time - 0.05) < 1e-9)
        #expect(abs(model.scene(now: now + 2).time - game.time - 0.1) < 1e-9)
        #expect(abs(model.scene(now: now).time - game.time - 0.1) < 1e-9)
        #expect(model.scene(now: now).leftPlayer == 0 && model.scene(now: now).outlines.count == 2)
    }

    @Test func azEsemenyekbolHangLesz() {
        let events: [FruitEvent] = [.launched(0), .sliced(1, player: 0), .sliced(2, player: 1), .combo(3), .combo(4), .kicked(3, player: 0),
                                    .cactus(player: 1), .giantHit(player: 0), .giantBurst, .waveEnd(0), .missed(4), .finished]
        #expect(FruitCue.cues(for: events) == [.slice, .combo, .kick, .cactus, .giantHit, .giantBurst, .waveEnd])
        #expect((3...30).filter { !FruitCue.cues(for: [.combo($0)]).isEmpty } == [3, 5, 10, 20, 30])
    }

    /// A valódi indítási úton megy, csak a kamera helyett napló áll.
    @Test func kilepeskorLeallAKameraEsAHang() async {
        let audio = SilentAudio()
        var opened = 0
        let camera = CameraController(opening: { _ in opened += 1 })
        let model = FruitModel(camera: camera, defaults: nil, store: temporaryStore().0, makeAudio: { audio })
        /// A sorban előbb lévő feladatok lefutnak.
        func settle() async { try? await Task.sleep(for: .milliseconds(100)) }

        model.enter()
        model.start()
        await settle()
        #expect(opened == 1 && camera.onPoses != nil && camera.silhouettesEnabled)
        model.close()
        #expect(camera.onPoses == nil && !camera.silhouettesEnabled && camera.status == .off)
        #expect(audio.log.last == "stop")

        // Azonnali kilépés: a még el sem indult kamera már nem indulhat el.
        model.start()
        model.close()
        await settle()
        #expect(opened == 1)
    }

    /// Ideiglenes beállítástár a teszt idejére.
    private func withDefaults(_ body: (UserDefaults) throws -> Void) throws {
        let name = "teszt-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        try body(defaults)
    }

    private func profile(reach: Double) -> PlayerProfile {
        var profile = PlayerProfile()
        profile.reach = reach
        return profile
    }

    @Test func aKivalasztottNevProfiljaMentodik() throws {
        try withDefaults { defaults in
            let (store, file) = temporaryStore()
            defer { try? FileManager.default.removeItem(at: file.deletingLastPathComponent()) }
            try store.save(["Anna": profile(reach: 0.6), "Bence": profile(reach: 0.9)])
            let first = model(store: store, defaults: defaults)
            first.playerCount = 1
            #expect(first.soloName == "Anna")
            first.pickedName = "Bence"
            let model = model(store: store, defaults: defaults)
            #expect(model.soloName == "Bence" && model.name(0) == "Bence")
            play(model)
            guard case .result(let game) = model.phase else { return #expect(Bool(false), "nem ért véget a játék") }
            #expect(game.learned[0].reach == 0.9)
            let saved = store.load()
            #expect(Set(saved.keys) == ["Anna", "Bence"] && saved["Anna"] == profile(reach: 0.6))
            #expect(saved["Bence"]?.moves.isEmpty == false)
        }
    }

    @Test func helycsereUtanANevekEsAProfilokAJoJatekoshozTartoznak() throws {
        let (store, file) = temporaryStore()
        defer { try? FileManager.default.removeItem(at: file.deletingLastPathComponent()) }
        try store.save(["Anna": profile(reach: 0.6), "Bence": profile(reach: 0.9)])
        let library = Library(file: FileManager.default.temporaryDirectory.appending(path: "csere-\(UUID().uuidString).json"))
        library.settings.setNames(["Anna", "Bence"])
        library.settings.players = [.second, .first]
        let app = AppModel(library: library, defaults: nil, profiles: store)
        app.fruit()
        guard case .fruit(let fruit) = app.screen else { return #expect(Bool(false), "nem indult a Gyümölcsvihar") }
        #expect(fruit.names == ["Bence", "Anna"] && fruit.name(0) == "Bence" && fruit.name(1) == "Anna")
        play(fruit)
        guard case .result(let game) = fruit.phase else { return #expect(Bool(false), "nem ért véget a játék") }
        #expect(game.learned.map(\.reach) == [0.9, 0.6])

        // Ha épp egyedül táncol valaki, a rögzített sorrend marad.
        library.settings.players = [.second]
        app.fruit()
        guard case .fruit(let solo) = app.screen else { return #expect(Bool(false), "nem indult a Gyümölcsvihar") }
        #expect(solo.names == ["Anna", "Bence"])
        app.close()
    }

    @Test func aHianyzoNevHelyettErtelmesValasztasMarad() throws {
        try withDefaults { defaults in
            let store = temporaryStore().0
            defaults.set("Bence", forKey: "gyumolcs.jatekos")
            @MainActor func solo(_ names: [String]) -> FruitModel {
                let model = model(store: store, names: names, defaults: defaults)
                model.playerCount = 1
                return model
            }
            #expect(solo(["Anna", "Bence"]).name(0) == "Bence")
            // Törölt vagy átnevezett név: az első jön.
            #expect(solo(["Anna", "Dóra"]).name(0) == "Anna")
            #expect(solo(["Anna"]).name(0) == "Anna")
            #expect(solo([]).name(0) == nil)
        }
    }

    @Test func aHibatlanCimCsakHibatlanJatekhozJar() {
        #expect(FruitLayout.title(stars: 3, isFlawless: true) == "Hibátlan vihar!")
        #expect(FruitLayout.title(stars: 3, isFlawless: false) == "Fergeteges vihar!")
        #expect(FruitLayout.title(stars: 2, isFlawless: false) == "Nagyszerű szüret!")
        #expect(FruitLayout.title(stars: 1, isFlawless: false) == "Jó kezdés!")
    }

    private func trialModel(_ file: URL, camera: CameraController = CameraController()) -> FruitModel {
        FruitModel(camera: camera, names: ["Anna", "Bence"], defaults: nil, store: temporaryStore().0, trialFile: file,
                   makeAudio: { SilentAudio() })
    }

    @Test func aKameraprobaEgyJatekossalMegyEsMent() {
        let file = FileManager.default.temporaryDirectory.appending(path: "proba-\(UUID().uuidString)/proba.json")
        defer { try? FileManager.default.removeItem(at: file.deletingLastPathComponent()) }
        let model = trialModel(file)
        model.playerCount = 2
        model.prepare(isTrial: true)
        #expect(model.seats == 1 && model.playerCount == 2 && model.name(0) == nil)
        for step in 1...4000 {
            let time = Double(step) / 30
            model.frame([body(x: 0.9, time)], time)
            if case .trialDone = model.phase { break }
            #expect(!FileManager.default.fileExists(atPath: file.path))
        }
        guard case .trialDone(let result) = model.phase else { return #expect(Bool(false), "nem ért véget a próba") }
        #expect(result.hands.asked == 16 && result.feet.asked == 12 && !result.isGood)
        #expect(FileManager.default.fileExists(atPath: file.path))
        // A játék utána ismét a beállított létszámmal indul.
        model.prepare()
        #expect(model.seats == 2)
    }

    @Test func aFelbehagyottProbaNemMent() {
        let file = FileManager.default.temporaryDirectory.appending(path: "proba-\(UUID().uuidString)/proba.json")
        let model = trialModel(file)
        model.prepare(isTrial: true)
        for step in 1...300 { model.frame([body(x: 0.9, Double(step) / 30)], Double(step) / 30) }
        guard case .trial = model.phase else { return #expect(Bool(false), "nem indult el a próba") }
        #expect(model.scene().fruits.count == 1 && model.scene().outlines.count == 1)
        model.backToStart()
        guard case .start = model.phase else { return #expect(Bool(false), "nem lépett vissza") }
        #expect(model.seats == model.playerCount)
        #expect(!FileManager.default.fileExists(atPath: file.path))
    }

    @Test func kilepeskorAProbaKamerajaIsLeall() async {
        let camera = CameraController(opening: { _ in })
        let model = trialModel(FileManager.default.temporaryDirectory.appending(path: "nem-jon-letre.json"), camera: camera)
        model.start(isTrial: true)
        try? await Task.sleep(for: .milliseconds(100))
        model.close()
        #expect(camera.onPoses == nil && !camera.silhouettesEnabled && camera.status == .off)
    }

    @Test func aTanacsABukottReszhezSzol() {
        func advice(slices: Bool = true, kicks: Bool = true, steady: Bool = true) -> [String] {
            let hand = FruitTrialResult.Score(asked: 8, found: slices ? 8 : 4), foot = FruitTrialResult.Score(asked: 6, found: kicks ? 6 : 3)
            let result = TrialCard.advice(FruitTrialResult(leftHand: hand, rightHand: hand, leftFoot: foot, rightFoot: foot,
                                                           falseHits: steady ? 0 : 3))
            #expect(result.count <= 2)
            #expect(result.filter { $0.contains("fény") }.count <= 1)
            return result
        }
        /// Melyik részről beszélnek a tanácsok: szelés, rúgás, téves ütés.
        func topics(_ advice: [String]) -> [Bool] {
            ["Szelj", "lábfej", "háttér"].map { word in advice.contains { $0.contains(word) } }
        }
        #expect(advice().isEmpty)
        #expect(topics(advice(slices: false)) == [true, false, false])
        #expect(topics(advice(kicks: false)) == [false, true, false])
        #expect(topics(advice(steady: false)) == [false, false, true])
        #expect(topics(advice(slices: false, steady: false)) == [true, false, true])
        #expect(topics(advice(kicks: false, steady: false)) == [false, true, true])
        #expect(topics(advice(slices: false, kicks: false)) == [true, true, false])
        #expect(topics(advice(slices: false, kicks: false, steady: false)) == [true, true, true])
    }

    @Test func aDemoVegigjatszhato() throws {
        let demo = try #require(FruitDemo())
        #expect(demo.highlights.sliced > 10 && demo.highlights.kicked > 4 && demo.highlights.burst)
        #expect(demo.sound().left.count > 0)
    }

    @Test func aHianyosKapcsoloKettessel() {
        #expect(Command(["BeatMotion", "--fruit-snapshots"]) == .unknown("--fruit-snapshots"))
        #expect(Command(["BeatMotion", "--fruit-snapshots", "/tmp/x"]) == .fruitSnapshots("/tmp/x"))
        #expect(Command(["BeatMotion", "--gyumolcs"]) == .unknown("--gyumolcs"))
        #expect(Command(["BeatMotion"]) == .app)
        #expect(Command.unknownExitCode == 2)
    }
}
