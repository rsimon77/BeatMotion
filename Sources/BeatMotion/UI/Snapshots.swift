import AppKit
import BeatCore
import FruitStorm
import MotionKit
import SwiftUI

/// `--ui-snapshots <mappa>`: minden képernyő mintaadatokkal PNG-be. Kamerát és hangfigyelést nem indít.
@MainActor
enum UISnapshots {
    /// - Parameter only: csak az ilyen szélességű képek, hogy a méretek párhuzamosan is futhassanak.
    static func run(into directory: URL, only: String? = nil) {
        NSApplication.shared.setActivationPolicy(.prohibited)
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            let scratch = FileManager.default.temporaryDirectory.appending(path: "beatmotion-ui-\(UUID().uuidString)")
            defer { try? FileManager.default.removeItem(at: scratch) }
            for (suffix, size) in [("1920", CGSize(width: 1920, height: 1080)), ("1280", CGSize(width: 1280, height: 800))] where only == nil || only == suffix {
                for (name, view) in screens(scratch: scratch) {
                    try SnapshotImage.write(view, size: size, to: directory.appending(path: "\(name)-\(suffix).png"))
                }
            }
        } catch {
            FileHandle.standardError.write(Data("Nem sikerült a képek mentése: \(error)\n".utf8))
            exit(1)
        }
    }

    /// `--obstacle-snapshots <mappa>`: minden mozdulat akadálya távolról, közelről, érintés és átfutás közben,
    /// és néhány vicces alakzat.
    /// - Parameter only: csak ezt a helyszínt (vagy `helyek`: mindet) rajzolja ki, akadályok nélkül;
    ///   `videokep`: a videóképpel hangolt helyszíneket.
    static func obstacles(into directory: URL, only: String? = nil) {
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            let shots: [(String, Double, SceneState.Event.Outcome, Int)] = [
                ("1-tavol", 1.4, .upcoming, 0), ("2-kozel", 0.3, .upcoming, 12),
                ("3-talalat", -0.35, .hit(.perfect), 30), ("4-hiba", -0.35, .missed, 0),
            ]
            var slowest = 0.0
            // a hosszú akadályok: minden fajta, egy és két játékossal, három helyszínen, messziről, közelről, mellette
            for kind in HoldKind.allCases where [nil, "akadalyok"].contains(only) {
                for players in 1...2 {
                    for place in [World.Place.goldenTower, .moonCity, .candyLand] {
                        for (name, ahead) in [("1-tavol", 1.3), ("2-kozel", 0.3), ("3-rajta", -1.2)] {
                            var scene = SceneState.hold(kind, ahead: ahead, playerCount: players, isGood: ahead < 0)
                            scene.place = place
                            slowest = max(slowest, try SceneSnapshot.png(
                                of: scene, width: 1920, height: 1080,
                                at: directory.appending(path: "hosszu-\(kind.rawValue)-\(players)-\(place)-\(name).png")))
                        }
                    }
                }
            }
            for move in Move.allCases where only == nil {
                for (name, ahead, outcome, combo) in shots {
                    let time = try SceneSnapshot.png(of: .obstacle(move, ahead: ahead, outcome: outcome, combo: combo),
                                          width: 1920, height: 1080,
                                          at: directory.appending(path: "\(move.rawValue)-\(name).png"))
                    slowest = max(slowest, time)
                }
                slowest = max(slowest, try SceneSnapshot.png(
                    of: .obstacle(move, ahead: 0, posed: true), width: 1920, height: 1080,
                    at: directory.appending(path: "\(move.rawValue)-5-erintes.png")))
            }
            let funny: [Move] = [.leftHandUp, .bothHandsUp, .clap, .fistsRight, .leanRight, .kickLeft, .kneeRight,
                                 .stompLeft, .jump, .squat, .squatUp, .star, .stepLeft]
            for move in funny where only == nil {
                for (name, ahead) in [("1-tavol", 1.0), ("2-kozel", 0.2)] {
                    slowest = max(slowest, try SceneSnapshot.png(
                        of: .obstacle(move, ahead: ahead, isFunny: true), width: 1920, height: 1080,
                        at: directory.appending(path: "vicces-\(move.rawValue)-\(name).png")))
                }
            }
            for beat in [56.0, 63.0, 65.0, 72.0, 136.0] where only == nil {
                var scene = SceneState.demo(time: beat / 2, seed: 7)
                scene.isTouring = true
                try SceneSnapshot.png(of: scene, width: 960, height: 540,
                                      at: directory.appending(path: "vilag-\(1000 + Int(beat)).png"))
            }
            // az intro és a zenerészek átvezetői: nyílás, tetőpont, zárás
            for (name, section) in [("intro", MusicSection.groove), ("csucs", .intense), ("nyugodt", .calm)] {
                for (i, beat) in [30.0, 31.2, 32.4, 33.6].enumerated() where only == nil || only == "atvezetok" {
                    var scene = SceneState.demo(time: beat / 2, playerCount: 1 + i % 2, seed: 7)
                    scene.isTouring = true
                    scene.section = section
                    if name == "intro" { scene.intro = 1 - Double(i) / 3 } else { scene.levelBeats = [32] }
                    slowest = max(slowest, try SceneSnapshot.png(of: scene, width: 1920, height: 1080,
                                                                 at: directory.appending(path: "atvezeto-\(name)-\(i + 1).png")))
                }
            }
            // `videokep`: három egymás utáni útszakasz videó nélkül, meleg, zöld és hideg videóképpel,
            // majd ugyanaz a helyszín mind a négy árnyalattal
            let videos: [(String, [Double]?)] = [("nelkul", nil), ("meleg", [0.6, 0.3, 0.15]),
                                                 ("zold", [0.2, 0.5, 0.25]), ("hideg", [0.15, 0.3, 0.6])]
            for (name, c) in videos where only == "videokep" {
                let look = c.flatMap { c in
                    SongLook(samples: (0..<60).map {
                        .init(time: Double($0) * 2, red: c[0], green: c[1], blue: c[2], luminance: 0.35)
                    })
                }
                // egy közös választó, mint játék közben: a szakaszok egymásra épülnek
                var picker = WorldPicker()
                for (i, beat) in [40.0, 104.0, 168.0, 40.0].enumerated() {
                    var scene = SceneState.demo(time: beat / 2, playerCount: 1 + i % 2, seed: 7)
                    scene.isTouring = true
                    scene.look = look
                    if i == 3 { scene.place = .spaceStation } else if look != nil { scene.place = picker.world(for: scene, leg: i).place }
                    try SceneSnapshot.png(of: scene, width: 960, height: 540,
                                          at: directory.appending(path: "video-\(name)-\(i + 1).png"))
                }
            }
            // minden helyszín egy és két játékossal
            for place in World.Place.allCases where place != .retro && [nil, "helyek", "\(place)"].contains(only) {
                for players in 1...2 {
                    var scene = SceneState.demo(time: 40.2 + Double(players) * 7.3, playerCount: players, seed: 7)
                    scene.place = place
                    let time = try SceneSnapshot.png(of: scene, width: 1920, height: 1080,
                                                     at: directory.appending(path: "hely-\(place)-\(players).png"))
                    print(String(format: "%@ %d: %.1f ms", "\(place)", players, time * 1000))
                    slowest = max(slowest, time)
                }
            }
            // a három téli táj, egy és két játékossal
            for (i, beat) in [40.0, 75.0, 141.0, 173.0].enumerated() where only == nil {
                var scene = SceneState.demo(time: beat / 2 + 0.2, playerCount: 2 - i % 2, seed: 7, isWinter: true)
                scene.isTouring = true
                slowest = max(slowest, try SceneSnapshot.png(of: scene, width: 1920, height: 1080,
                                                             at: directory.appending(path: "tel-\(i + 1).png")))
            }
            print(String(format: "leglassabb képkocka: %.1f ms", slowest * 1000))
        } catch {
            FileHandle.standardError.write(Data("Nem sikerült a képek mentése: \(error)\n".utf8))
            exit(1)
        }
    }

    private static func screens(scratch: URL) -> [(String, AnyView)] {
        let empty = AppModel(library: Library(file: scratch.appending(path: "ures.json")))
        empty.library.settings.setNames(["Anna"])
        empty.homeError = "Ez nem YouTube-link. Másold ki a videó címét a böngészőből, például: youtube.com/watch?v=…"

        let library = Library(file: scratch.appending(path: "tele.json"))
        let samples: [(String, Song.Source, Double, [String: Int])] = [
            ("Nyári tábor dala", .youtube(id: "ccccccccccc"), 112, [:]),
            ("Régi nyári sláger", .file(path: "/nincs/ilyen.mp3"), 96, ["1": 8250]),
            ("Karácsonyi buli mix", .youtube(id: "aaaaaaaaaaa"), 128, ["2": 23100]),
            ("Táncoljunk együtt! (hivatalos videó, hosszú című változat)", .youtube(id: "bbbbbbbbbbb"), 104,
             ["1": 41800, "2": 39250]),
        ]
        for (title, source, bpm, best) in samples {
            var song = library.song(for: source, title: title)
            song.grid = BeatGrid(bpm: bpm, anchors: [0], confidence: 1)
            song.best = best
            library.store(song)
        }
        // Egy előkészített, egy félig kész és egy előkészítetlen zene.
        let maps = SongMapStore(folder: scratch.appending(path: "terkepek"))
        for (song, heard) in zip(library.songs, [180.0, 70]) {
            maps.store(sampleMap(heard: heard), for: song.id)
        }
        library.settings.setNames(["Anna", "Bence"])
        let full = AppModel(library: library, maps: maps)
        let soloLibrary = Library(file: scratch.appending(path: "egyedul.json"))
        soloLibrary.settings.setNames(["Anna", "Bence"])
        soloLibrary.settings.players = [.second]

        var first = HUDData(id: .first, name: "Anna")
        first.score = 24_850; first.combo = 27; first.bestCombo = 41
        first.grade = .perfect; first.points = 1500; first.nextMove = .stepLeft; first.isRecord = true
        first.counts = [.perfect: 31, .great: 12, .good: 6, .ok: 3, .miss: 4]
        var second = HUDData(id: .second, name: "Bence")
        second.score = 21_300; second.combo = 10; second.points = 900; second.bestCombo = 22
        second.grade = .great; second.nextMove = .jump; second.nextHold = .wallLeft
        second.counts = [.perfect: 22, .great: 15, .good: 9, .ok: 4, .miss: 6]

        first.difficulty = .easy; first.levelProgress = 0.6
        second.levelProgress = 0.35

        var standing = first
        standing.calibration = 0.7
        var hidden = second
        hidden.calibration = 0; hidden.isVisible = false

        let camera = CameraController()
        func game(_ phase: GameSession.Phase, _ players: [HUDData], video: Bool = true, isWinter: Bool = false,
                  change: (inout GameScreenData) -> Void = { _ in }) -> AnyView {
            var data = GameScreenData(phase: phase, players: players)
            change(&data)
            let count = players.count
            let stage = NeonStage(id: "minta", scene: { _ in
                .demo(time: 12.3, playerCount: count, seed: 7,
                      sound: SoundProfile(energy: 0.8, bass: 0.7, brightness: 0.6, punch: 0.7), isWinter: isWinter)
            })
            return AnyView(GameLayout(data: data, stage: stage, camera: camera, player: nil,
                                      hasVideo: video, isYouTube: true,
                                      silhouette: silhouette(players)))
        }
        func onHome(_ dialog: NamesView) -> AnyView {
            AnyView(dialog.clipShape(RoundedRectangle(cornerRadius: 16))
                .frame(maxWidth: .infinity, maxHeight: .infinity))
        }
        func preparing(_ stage: PreparingStage) -> AnyView {
            AnyView(PreparingLayout(stage: stage, title: "Táncoljunk együtt!", progress: 0.55,
                                    player: nil, showsVideo: true, prepare: {}))
        }

        // az intro jellegzetes pillanatai, ütemben megadva
        let intro: [(String, Double, Bool)] = [
            ("00-intro-1", 0.6, false), ("00-intro-2", 1.6, false), ("00-intro-3", 3.6, false),
            ("00-intro-4", 4.3, false), ("00-intro-5", 6.6, false), ("00-intro-6", 8.2, false),
            ("00-intro-7-visszafogott", 5.0, true),
        ]

        // A Gyümölcsvihar kezdőlapja, egy játék közbeni képe és az eredménye.
        let fruit = FruitSnapshots.pages().filter { ["kezdolap", "jatek-part", "eredmeny"].contains($0.0) }
            .map { ("20-gyumolcs-\($0.0)", $0.1) }

        let extra = preparationScreens() + trialScreens(camera: camera, scratch: scratch) + fruit
        let intros: [(String, AnyView)] = intro.map { name, beat, still in
            (name, AnyView(IntroLayout(frame: IntroTimeline(time: beat * IntroTimeline.beat, reduceMotion: still))))
        }
        let pages: [(String, AnyView)] = [
            ("00-valaszto", AnyView(ChooserView(dance: {}, dive: {}, fruit: {}, foam: {}))),
            ("01-fooldal", AnyView(HomeView(model: full))),
            ("02-fooldal-ures", AnyView(HomeView(model: empty))),
            ("02b-fooldal-egyedul", AnyView(HomeView(model: AppModel(library: soloLibrary)))),
            ("02c-nevek-elso", onHome(NamesView(settings: .init(), isFirstTime: true))),
            ("02d-nevek-modositas", onHome(NamesView(settings: library.settings, isFirstTime: false))),
            ("03-figyeles", preparing(.listening)),
            ("04-nincs-hang", preparing(.noSound)),
            ("05-ritmus-megvan", preparing(.found(bpm: 128))),
            ("06-ritmus-javitas", AnyView(RhythmLayout(
                title: "Táncoljunk együtt!", grid: BeatGrid(bpm: 128, anchors: [0], confidence: 0.3), tapCount: 3,
                player: nil, showsVideo: true, screenDelay: 0.05))),
        ]
        let games: [(String, AnyView)] = [
            ("07-kalibracio", game(.calibrating, [standing, hidden])),
            ("08-visszaszamlalas", game(.countdown(3), [first, second])),
            ("09-jatek", game(.playing, [first, second])),
            ("09c-jatek-allando-fokozat", game(.playing, [first, second].map {
                var data = $0
                data.levelProgress = nil
                data.bonus = 500
                data.points += 500
                return data
            })),
            ("09b-jatek-tel", game(.playing, [first, second], isWinter: true)),
            ("10-jatek-hang", game(.playing, [first], video: false) { $0.isWaitingForMusic = true }),
            ("11-szunet", game(.playing, [first, second]) { $0.isPaused = true }),
            ("11b-fokozat", game(.playing, [first, second]) {
                $0.announcement = .init(news: .level(.first, next: .easy), until: 1)
            }),
            ("11i-bemelegites", game(.playing, [first, second]) { $0.announcement = .init(news: .warmUp, until: 1) }),
            ("11j-csucspont", game(.playing, [first]) { $0.announcement = .init(news: .music(.intense), until: 1) }),
        ]
        let others: [(String, AnyView)] = [
            ("11c-kamera-nelkul", game(.playing, [first, second]) { $0.showsCamera = false }),
            ("11d-video-nelkul", game(.playing, [first, second]) { $0.showsVideo = false }),
            ("11e-egyik-sem", game(.playing, [first, second]) { $0.showsCamera = false; $0.showsVideo = false }),
            ("11f-video-nelkul-szunet", game(.playing, [first, second]) { $0.isPaused = true; $0.showsVideo = false }),
            ("11g-egyik-sem-fokozat", game(.playing, [first, second]) {
                $0.showsCamera = false; $0.showsVideo = false
                $0.announcement = .init(news: .level(.first, next: .easy), until: 1)
            }),
            ("11h-video-nelkul-egyedul", game(.playing, [first]) { $0.showsVideo = false }),
            ("13b-video-nelkul-eredmeny", game(.finished, [first, second]) { $0.showsVideo = false }),
            ("13c-video-nelkul-kalibracio", game(.calibrating, [standing, hidden]) { $0.showsVideo = false }),
            ("12-nincs-kamera", game(.calibrating, [first]) { $0.cameraStatus = .denied }),
            ("13-eredmeny", game(.finished, [first, second])),
            ("14-eredmeny-egyedul", game(.finished, [second], video: false)),
            ("15-beallitasok", AnyView(SettingsView(library: library)
                .clipShape(RoundedRectangle(cornerRadius: 16))
                .frame(maxWidth: .infinity, maxHeight: .infinity))),
        ]
        return [extra, intros, pages, games, others].flatMap { $0 }
    }

    /// Az előkészítés képernyője kitalált állapotokkal, hálózat nélkül.
    private static func preparationScreens() -> [(String, AnyView)] {
        func mapping(_ data: MappingData) -> AnyView { AnyView(MappingLayout(data: data)) }
        func working(_ state: SongPreparer.State, _ progress: Double, _ minutes: Int?, _ queue: [String] = []) -> AnyView {
            mapping(MappingData(stage: .working(state), title: "Táncoljunk együtt!", progress: progress,
                                minutesLeft: minutes, queue: queue))
        }
        let waiting = ["Karácsonyi buli mix", "Régi nyári sláger", "Harmadik dal"]
        return [
            ("16-elokeszites-var", working(.waiting, 0, 10)),
            ("16b-elokeszites-sor", working(.listening(progress: 0.45), 0.45, 6,
                                            waiting)),
            ("16c-elokeszites-kesz", mapping(MappingData(stage: .finished(
                ready: "Táncoljunk együtt! (hivatalos videó, hosszú című változat)", isPartial: true,
                failures: ["Régi nyári sláger: \(SongPreparer.noSound)"])))),
            ("16d-elokeszites-hiba", mapping(MappingData(stage: .finished(
                ready: nil, isPartial: false, failures: ["Karácsonyi buli mix: \(SongPreparer.noRhythm)"])))),
        ]
    }

    private static func sampleMap(heard: Double) -> SongMap {
        let hits: [SectionFollower.Hit] = (0..<360).map { (i: Int) -> SectionFollower.Hit in
            let time: Double = Double(i) * 0.46875
            return SectionFollower.Hit(time: time, isLow: i % 2 == 0, isHigh: i % 2 == 1)
        }
        let levels = [Double](repeating: 0.8, count: 1800)
        return SongMap(duration: 180, grid: BeatGrid(bpm: 128, anchors: [0], confidence: 1), hits: hits,
                       levels: levels, heard: [0...heard])
    }

    /// A kamerapróba három pillanata, kamera nélkül.
    private static func trialScreens(camera: CameraController, scratch: URL) -> [(String, AnyView)] {
        func screen(_ phase: DanceTrialModel.Phase) -> AnyView {
            AnyView(DanceTrialView(model: DanceTrialModel(camera: camera, file: scratch.appending(path: "tancproba.json"),
                                                          phase: phase), onClose: {}))
        }
        var pose = BodyShape.standing(x: 0.89, floor: 0.05, height: 0.8)
        var collector = CalibrationCollector()
        var calibration: Calibration?
        for i in 0..<200 where calibration == nil {
            pose.time = Double(i) / 30
            calibration = collector.add(pose)
        }
        var trials: [(String, AnyView)] = [("17-kezproba-beallas", screen(.standing(0.6)))]
        if let calibration {
            var trial = DanceTrial(calibration: calibration)
            trials.append(("17b-kezproba-keszulj", screen(.trial(trial))))
            for i in 0..<50 {
                pose.time = 10 + Double(i) / 30
                trial.add(pose, time: pose.time)
            }
            trials.append(("17c-kezproba-most", screen(.trial(trial))))
        }
        var result = DanceTrialResult()
        result.requests = DanceTrial.moves.enumerated().map { i, move in
            .init(move: move, oldDelay: i % 3 == 0 ? nil : 0.5, newDelay: i == 4 ? nil : 0.3)
        }
        result.newFalseHits = 1
        result.oldFalseHits = 3
        result.wristShare = 0.82
        result.trackedWristShare = 0.95
        result.frameRate = 30
        trials.append(("17d-kezproba-eredmeny", screen(.done(result))))
        return trials
    }

    /// Valódi kamera nélkül: álló mintaalakok a panelen.
    private static func silhouette(_ players: [HUDData]) -> AnyView {
        let model = SilhouetteModel()
        var scene = (figures: [SilhouetteFigure](), tags: [SilhouetteTag](), aspect: 16.0 / 9)
        for i in 0..<30 {
            let now = Double(i) / 30 + 1
            let states = players.enumerated().map { index, player in
                var pose = BodyShape.standing(x: players.count == 1 ? 0.89 : index == 0 ? 0.55 : 1.23, floor: 0.05, height: 0.8)
                pose.time = now
                return SilhouettePlayer(name: player.name, color: player.id.color, pose: pose)
            }
            scene = model.step(players: states, frame: nil, everyone: [], now: now, reduceMotion: false)
        }
        return AnyView(SilhouetteDrawing(figures: scene.figures, tags: scene.tags, aspect: scene.aspect)
            .aspectRatio(4.0 / 3.0, contentMode: .fit))
    }
}
