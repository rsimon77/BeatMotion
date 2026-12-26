import AppKit
import BeatCore
@testable import FoamCore
@testable import FoamParade
import Foundation
import MotionKit
import SwiftUI
import Testing

@MainActor
struct FoamStageTests {
    private static let sizes = [CGSize(width: 1920, height: 1080), CGSize(width: 1280, height: 720), CGSize(width: 1200, height: 1100)]

    private func stage(_ homes: [Double]) -> StageMap { StageMap(spaces: homes.map { BodySpace(torso: 0.72, hipHeight: 1.12, homeX: $0) }) }

    private func game(_ homes: [Double]) -> FoamGame {
        FoamGame(stage: stage(homes), hasLegs: homes.map { _ in true }, difficulty: .easy, profiles: homes.map { _ in PlayerProfile() }, adapts: false, seed: 3)
    }

    @Test(arguments: [1, 2]) func mindenKiferAKepernyon(players: Int) {
        for size in Self.sizes {
            var run = FoamRun(players: players, speeds: [1.2], seed: 4)
            for _ in 0..<30 { run.step() }
            let scene = run.scene(), glass = scene.glass, view = FoamViewport(size, tall: glass.tall, wide: glass.wide)
            func fits(_ p: SIMD2<Double>, _ what: String) {
                #expect(CGRect(origin: .zero, size: size).insetBy(dx: -0.5, dy: -0.5).contains(view.point(p)), "\(what) \(size)")
            }
            #expect(glass.panes.count == players && glass.pedals.count == 2)
            for pane in glass.panes { fits(pane.origin, "ablak"); fits(pane.origin + pane.size, "ablak") }
            for pedal in glass.pedals { for side in [-1.0, 1] { fits([pedal.x + side * Pedal.radius, 0], "pedál") } }
            for outline in scene.outlines { for loop in outline?.loops ?? [] { for point in loop { fits(point, "játékos") } } }
            #expect(scene.outlines.compactMap { $0 }.count == players)
        }
    }

    /// Csípőre tett kézzel is teli: a körülzárt részen sem látszik át a háttér.
    @Test func aSziluettbenNincsLyuk() throws {
        let x = 0.0
        let pose = BodyPose(time: 0, points: [
            .nose: [x, 2.1], .neck: [x, 1.84], .root: [x, 1.12], .leftShoulder: [-0.2, 1.78], .leftElbow: [-0.55, 1.45], .leftWrist: [-0.16, 1.2],
            .rightShoulder: [0.2, 1.78], .rightElbow: [0.55, 1.45], .rightWrist: [0.16, 1.2], .leftHip: [-0.12, 1.1], .leftKnee: [-0.14, 0.6],
            .leftAnkle: [-0.16, 0.08], .rightHip: [0.12, 1.1], .rightKnee: [0.14, 0.6], .rightAnkle: [0.16, 0.08],
        ])
        let outline = FoamRun.outline(pose), wide = 420, high = 320
        let canvas = Canvas { context, size in FoamGameStage.figure(context, outline, FoamViewport(size), player: 0) }
        let image = try #require(ImageRenderer(content: canvas.frame(width: Double(wide), height: Double(high))).cgImage)
        var data = [UInt8](repeating: 0, count: wide * high * 4)
        data.withUnsafeMutableBytes { buffer in
            CGContext(data: buffer.baseAddress, width: wide, height: high, bitsPerComponent: 8, bytesPerRow: wide * 4, space: CGColorSpaceCreateDeviceRGB(),
                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)?.draw(image, in: CGRect(x: 0, y: 0, width: wide, height: high))
        }
        // A széléről elárasztjuk az átlátszó részt; ami kimarad, az lyuk lenne.
        var outside = [Bool](repeating: false, count: wide * high), queue = [0]
        outside[0] = true
        while let i = queue.popLast() {
            for n in [i % wide > 0 ? i - 1 : -1, i % wide < wide - 1 ? i + 1 : -1, i - wide, i + wide]
            where n >= 0 && n < wide * high && !outside[n] && data[n * 4 + 3] < 20 { outside[n] = true; queue.append(n) }
        }
        let holes = outside.indices.count { !outside[$0] && data[$0 * 4 + 3] < 20 }, body = outside.count { !$0 }
        #expect(holes == 0 && body > 4000 && body < wide * high / 5, "\(holes) \(body)")
    }

    @Test func aSzerszamAKezHelyenVan() throws {
        var run = FoamRun(players: 2, speeds: [1.2], seed: 4)
        var seen: Set<String> = []
        while run.game.phase == .washing, run.count < 3000 {
            run.step()
            guard run.game.phase == .washing, run.count % 5 == 0 else { continue }
            let scene = run.scene(), places = scene.gloves.map(\.place)
            for tool in scene.glass.tools {
                #expect(places.contains(tool.blade.center))
                seen.insert("\(tool.kind)")
                let stage = run.game.panes[tool.blade.center.x < 0 ? 0 : 1].stage
                if tool.kind == .sponge { #expect(stage == .foam && tool.width == run.game.difficulty.sponge) }
                if tool.kind == .squeegee { #expect(stage == .wipe && tool.width == run.game.difficulty.squeegee) }
                #expect(length(tool.velocity) < 6)
            }
            for (player, outline) in scene.outlines.enumerated() {
                let points = try #require(outline).loops.flatMap { $0 }
                for glove in scene.gloves where glove.player == player { #expect(points.contains { length($0 - glove.place) < 0.15 }, "\(glove)") }
            }
        }
        #expect(seen.isSuperset(of: ["sponge", "squeegee"]), "\(seen)")
    }

    @Test func aNagyLehuzasnalEgySzelesLehuzoVan() {
        var run = FoamRun(players: 2, speeds: [1.2], seed: 4)
        while run.count < 3000 { if case .bigPull(let since) = run.game.phase, run.game.time - since > 0.3 { break }; run.step() }
        let scene = run.scene()
        #expect(scene.glass.tools.map(\.kind) == [.wideSqueegee, .wideSqueegee] && scene.glass.party == 1)
    }

    @Test func mindenSzakasznakVanFelirata() {
        var run = FoamRun(players: 1, speeds: [1.3], seed: 5), texts: [String: Set<String>] = [:]
        while run.game.phase != .finished, run.count < 9000 {
            run.step()
            let name = switch run.game.phase {
            case .washing: run.game.gust != nil ? "szél" : "\(run.game.panes[0].stage)"
            case .bigPull: "nagy"
            case .rising: "emelkedés"
            case .finished: "vége"
            }
            let task = FoamHUD.task(run.game, 0)
            texts[name, default: []].insert(task.text)
            #expect(NSImage(systemSymbolName: task.icon, accessibilityDescription: nil) != nil, "\(task.icon)")
        }
        #expect(texts["foam"]?.isSuperset(of: ["Habozz!", "Hessegesd el a galambot!"]) == true && texts["wipe"] == ["Húzd le!"], "\(texts)")
        #expect(texts["szél"]?.contains("Guggolj!") == true && texts["nagy"]?.contains("Kezek fel, aztán húzd le!") == true)
        #expect(texts["emelkedés"] == ["Irány a következő emelet!"] && texts["vége"] == ["Szép munka!"])
        // Aki nem látszik, azt visszahívjuk.
        #expect(FoamHUD.task(game([0]), 0).text == "Gyere vissza a képbe!")
    }

    @Test func aBalJatekosBalOldalonVan() {
        // Az első játékos áll jobbra.
        let game = game([1.4, -1.4]), scene = FoamShow().scene(game, poses: [nil, nil], outlines: [nil, nil], time: 0)
        #expect(FoamHUD.order(game.stage.homes) == [1, 0] && FoamHUD.order([-1, 1]) == [0, 1])
        #expect(scene.glass.panes[0].origin.x < scene.glass.panes[1].origin.x)
        #expect(scene.glass.panes[0].origin == game.panes[1].glass.origin)
    }

    /// Emelkedéskor a ház végig egyenletesen süllyed; a szoba akkor vált, amikor az ablak nem látszik.
    @Test func azEmelkedesFolytonos() {
        var run = FoamRun(players: 1, speeds: [1.2], seed: 4)
        var last: (lift: Double, daylight: Double, room: RoomKind)?, lifts: [Double] = []
        while run.count < 4000, run.game.window == 0 || run.game.phase != .washing {
            run.step()
            guard case .rising = run.game.phase else { continue }
            let glass = run.scene().glass
            if let last {
                let step = glass.lift - last.lift + (glass.lift < last.lift ? FoamShow.floor : 0)
                #expect(step >= -1e-9 && step < 0.2, "\(step)")
                #expect(abs(glass.daylight - last.daylight) < 0.05)
                if glass.room != last.room { #expect(last.lift > 3.2 && glass.lift < -3.2) }
            }
            last = (glass.lift, glass.daylight, glass.room)
            lifts.append(glass.lift)
            let calm = run.scene(calm: true)
            #expect(calm.glass.lift == 0 && (0...1).contains(calm.veil))
        }
        #expect(lifts.count > 80 && abs(lifts.last!) < 0.05 && lifts.max()! > 3.2)
        let after = run.scene()
        #expect(after.glass.lift == 0 && after.glass.daylight == 1)
    }

    /// Helyben járásnál a padlón lévő láb nem mos, ezért hangja sincs; az üvegen már van.
    @Test func aPadlonLepoLabNemaMarad() {
        func level(_ height: Double) -> Float {
            var game = self.game([0]), show = FoamShow(), most: Float = 0
            for i in 0..<60 {
                let time = Double(i) / 30, x = 0.3 * sin(time * 8)
                game.add([BodyPose(time: time, points: [.root: [0, 1.12], .neck: [0, 1.84], .leftAnkle: [x - 0.15, height], .rightAnkle: [x + 0.15, height]])], time: time)
                _ = show.follow(game, time: time)
                most = max(most, show.loops(game)[.sponge]!)
            }
            return most
        }
        #expect(level(0.05) == 0 && level(0.45) > 0.1)
    }

    /// Csökkentett mozgásnál harmadannyi csepp folyik, és egyik sem tűnik el útközben.
    @Test func nyugodtModbanHarmadannyiACsepp() {
        var glass = FoamCore.Glass(origin: [-1.1, 0.3], size: [2.2, 1.9], seed: 3), all = 0, calm = 0, kept = Set<Int>()
        for i in 0..<300 {
            if i % 3 == 0 { glass.shower() }
            glass.advance()
            let few = GlassRenderer.drips(of: glass, isCalm: true), many = GlassRenderer.drips(of: glass, isCalm: false)
            #expect(many.count == glass.drips.count)
            (all, calm) = (all + many.count, calm + few.count)
            let now = Set(few.map(\.id))
            #expect(kept.intersection(many.map(\.id)).isSubset(of: now))
            kept = now
        }
        #expect(all > 1000 && abs(Double(calm) / Double(all) - 1.0 / 3) < 0.1, "\(calm)/\(all)")
    }

    /// Szélben a kötelek kilengenek, legfeljebb két fokkal; nyugodt módban állnak.
    @Test func aSzelMozgatjaAKoteleket() {
        var run = FoamRun(players: 1, speeds: [1.2], seed: 4), most = 0.0, last = 0.0, gusts = 0, lull = 0
        let limit = 2 * Double.pi / 180
        while run.count < 6000, run.game.phase != .finished {
            run.step()
            let sway = run.scene().glass.sway
            #expect(abs(sway) <= limit && abs(sway - last) < limit / 4)
            if run.game.gust == nil {
                // Elálláskor nem áll meg egyik kockáról a másikra.
                lull += 1
                if gusts == 0 || lull > 20 { #expect(sway == 0) }
            } else {
                (gusts, lull) = (gusts + 1, 0)
                #expect(run.scene(calm: true).glass.sway == 0)
            }
            most = max(most, abs(sway))
            last = sway
        }
        #expect(gusts > 60 && most > limit * 0.6)
    }

    @Test func aHianyzoReszekCsakAVegenCsillannak() {
        var run = FoamRun(players: 1, speeds: [1.2], seed: 4), early = 0, late = 0
        while run.game.panes[0].stage == .foam, run.count < 2000 {
            run.step()
            guard run.game.panes[0].stage == .foam, run.count % 10 == 0 else { continue }
            let hints = run.scene().hints.count
            if run.game.panes[0].progress < 0.8 { early += hints } else { late = max(late, hints) }
        }
        #expect(early == 0 && late > 0 && late < 60, "\(late)")
    }

    @Test func azElhessegetettGalambMegLatszik() {
        var run = FoamRun(players: 1, speeds: [1.3], seed: 5), seen = 0, chased = false
        while run.count < 9000, run.game.phase != .finished {
            run.step()
            for event in run.game.events { if case .pigeonLeft(_, let c) = event { chased = chased || c } }
            guard let pigeon = run.scene().glass.pigeon, let leaving = pigeon.leaving else { continue }
            #expect((0..<1.3).contains(leaving) && pigeon.age > 0)
            seen += 1
        }
        #expect(chased && seen > 20)
    }
}
