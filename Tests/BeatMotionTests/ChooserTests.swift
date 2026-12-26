import BeatCore
@testable import BeatMotion
import AppKit
import BubbleCore
@testable import BubbleDiver
@testable import FoamParade
import Foundation
import MotionKit
import Testing

@MainActor
struct ChooserTests {
    private func model(names: [String] = [], playsIntro: Bool = true) -> AppModel {
        let library = Library(file: FileManager.default.temporaryDirectory.appending(path: "valaszto-\(UUID().uuidString).json"))
        if !names.isEmpty { library.settings.setNames(names) }
        return AppModel(library: library, playsIntro: playsIntro)
    }

    @Test func azIntroUtanAValasztoJon() {
        let model = model()
        model.endIntro()
        guard case .chooser = model.screen else { return #expect(Bool(false), "nem a választó látszik") }
        // A névkérés csak a táncjátékhoz tartozik.
        #expect(!model.isHome && !model.isAskingNames)
        model.goHome()
        #expect(model.isHome && model.isAskingNames)
    }

    @Test func mindketJatekbolVisszaLehetTerni() {
        let model = model(names: ["Anna", "Bence"])
        model.endIntro()
        model.dive()
        guard case .diver(let diver) = model.screen else { return #expect(Bool(false), "nem indult a Buborékbúvár") }
        #expect(diver.names == ["Anna", "Bence"])
        model.chooseGame()
        guard case .chooser = model.screen else { return #expect(Bool(false), "nem jött vissza a választó") }
        model.goHome()
        model.chooseGame()
        guard case .chooser = model.screen else { return #expect(Bool(false), "nem jött vissza a választó") }
    }

    @Test func aNegyesGombAHabparadetNyitja() {
        let model = model(names: ["Anna", "Bence"])
        model.endIntro()
        model.foam()
        guard case .foam(let foam) = model.screen else { return #expect(Bool(false), "nem indult a Habparádé") }
        #expect(foam.names == ["Anna", "Bence"])
        model.chooseGame()
        guard case .chooser = model.screen else { return #expect(Bool(false), "nem jött vissza a választó") }
    }

    /// Négy plakátnál, 1280 pontos ablakban is elférnek a címek egy sorban, vágás nélkül.
    @Test(arguments: [1280.0, 1920]) func aCimekKifernek(width: Double) {
        #expect(ChooserView.titles.count == 4)
        let poster = width / 4
        let font = NSFont.systemFont(ofSize: ChooserView.titleSize(poster: poster), weight: .black, width: .expanded)
        for title in ChooserView.titles {
            let wide = NSAttributedString(string: title, attributes: [.font: font]).size().width
            #expect(wide <= poster - 2 * ChooserView.margin(poster: poster), "\(title): \(wide)")
        }
    }
}

@MainActor
struct DiverModelTests {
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

    @Test(arguments: [1, 2]) func aBeallasUtanMerulesAztanEredmeny(players: Int) {
        let model = DiverModel(camera: CameraController(), defaults: nil)
        model.playerCount = players
        // A kamera nélküli indulás: a képkockákat a teszt adja.
        model.prepare()
        var sawLeak = false
        for step in 1...3600 {
            let time = Double(step) / 30
            model.frame((0..<players).map { body(x: players == 1 ? 0.9 : 0.55 + 0.7 * Double($0), time) }, time)
            if case .diving(let game) = model.phase {
                let scene = DiveScene(game, poses: model.poses, outlines: model.outlines, name: model.name)
                #expect(scene.divers.count == players && scene.divers.allSatisfy { $0.outline?.loops.isEmpty == false })
                #expect(scene.targets.count == game.leaks.count)
                sawLeak = sawLeak || !scene.targets.isEmpty
            }
        }
        #expect(sawLeak)
        guard case .result(let game) = model.phase else { return #expect(Bool(false), "nem ért véget a játék") }
        // Aki csak áll, azt elönti a víz.
        #expect(game.isFinished && game.isLost && game.missed > 5)
    }

    @Test func aBeallitasokMegmaradnak() throws {
        let name = "teszt-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let model = DiverModel(camera: CameraController(), names: ["Anna", "Bence"], defaults: defaults)
        #expect(model.playerCount == 2 && model.difficulty == .easy)
        model.playerCount = 1
        model.difficulty = .hard
        let next = DiverModel(camera: CameraController(), names: ["Anna", "Bence"], defaults: defaults)
        #expect(next.playerCount == 1 && next.difficulty == .hard)
    }

    @Test(arguments: [CGSize(width: 1920, height: 1080), CGSize(width: 1100, height: 640), CGSize(width: 1200, height: 1100)])
    func mindenLekKiferAKepernyon(size: CGSize) {
        for (players, reach) in [(1, 1.15 + 0.34), (2, 1.6 + 1.15 + 0.34)] {
            let view = StageView(size: size, players: players)
            for x in [-reach, reach] {
                let p = view.point([x, 2.2 + 0.34])
                #expect(p.x >= 0 && p.x <= size.width && p.y >= 0, "\(players) játékos, \(size)")
            }
        }
    }
}

struct RenderQualityTests {
    @Test func aTengerCsakKimaradoKepeknelLeszEletlenebb() {
        var quality = RenderQuality()
        for _ in 0..<600 { quality.record(delta: 1.0 / 60, thermal: .nominal) }
        #expect(quality.scale == 1)
        for _ in 0..<90 { quality.record(delta: 1.0 / 30, thermal: .nominal) }
        #expect(quality.scale < 1)
        for _ in 0..<3000 { quality.record(delta: 1.0 / 60, thermal: .nominal) }
        #expect(quality.scale == 1)
    }
}
