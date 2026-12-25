import BeatCore
import CoreGraphics
import Foundation
import Testing
@testable import BeatMotion

@Suite @MainActor struct BoomboxTests {
    private static let peak = BeatLights(kick: 1, bar: 1, snare: 1, wave: 0.3, levels: Array(repeating: 1, count: 8))

    /// Képpontonkénti relatív fénysűrűség.
    private func luminance(_ scene: SceneState) throws -> [Float] {
        let width = 640, height = 360
        let image = try SceneSnapshot.image(of: scene, width: width, height: height).0
        let data = try #require(image.dataProvider?.data) as Data
        let linear: [Float] = (0..<256).map { v in
            let c = Float(v) / 255
            return c <= 0.04045 ? c / 12.92 : powf((c + 0.055) / 1.055, 2.4)
        }
        return (0..<width * height).map { i in
            0.0722 * linear[Int(data[4 * i])] + 0.7152 * linear[Int(data[4 * i + 1])] + 0.2126 * linear[Int(data[4 * i + 2])]
        }
    }

    @Test(arguments: [1, 2], World.Place.allCases)
    func legfeljebbAKepTizedeVillan(players: Int, place: World.Place) throws {
        var worst = 0.0
        // a torony több távolságban, egészen közel is
        for step in 0..<6 {
            var scene = SceneState.demo(time: 20 + Double(step) * 0.15, playerCount: players)
            scene.place = place
            scene.lights = Self.peak
            let bright = try luminance(scene)
            scene.lights = .off
            let dark = try luminance(scene)
            let changed = zip(bright, dark).count { abs($0 - $1) > 0.1 }
            worst = max(worst, Double(changed) / Double(bright.count))
        }
        print("villanó terület, \(place), \(players) játékos: \(String(format: "%.1f", worst * 100))%")
        #expect(worst < 0.1)
        #expect(worst > 0.001)
    }

    /// `BOOMBOX_KEPEK=<mappa> swift test --filter kepek`: mintaképek az ütés csúcsán és két ütés között.
    @Test(.enabled(if: ProcessInfo.processInfo.environment["BOOMBOX_KEPEK"] != nil))
    func kepek() throws {
        let folder = URL(filePath: ProcessInfo.processInfo.environment["BOOMBOX_KEPEK"]!)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let places: [(String, World.Place?)] = [("retro", .retro), ("parizs", .parisStreet), ("holdvaros", .moonCity),
                                                ("erdo", .neonForest), ("cukor", .candyLand), ("tel0", nil), ("tel1", nil)]
        for (name, place) in places {
            for players in [1, 2] {
                for (moment, time) in [("csucs", 21.0), ("kozte", 21.35)] {
                    var scene = SceneState.demo(time: time, playerCount: players, isWinter: place == nil)
                    scene.place = place
                    if name == "tel1" { scene.levelBeats = [8]; scene.isTouring = true }
                    scene.section = .intense
                    let snares = [SectionFollower.Hit(time: 20.94, isLow: false, isHigh: true)]
                    scene.lights = .at(time: time, grid: BeatGrid(bpm: 120, anchors: [0], confidence: 1), hits: snares,
                                       loudness: 0.85, section: .intense, isCalm: false)
                    try SceneSnapshot.png(of: scene, width: 1280, height: 720,
                                          at: folder.appending(path: "\(name)-\(players)-\(moment).png"))
                }
            }
        }
    }
}
