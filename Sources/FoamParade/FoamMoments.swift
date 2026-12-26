import BeatCore
import FoamCore
import MotionKit
import SwiftUI

extension FoamSnapshots {
    /// Egy bábumenet megmutatandó pillanatai a valódi képernyővel, Anna és Bence néven.
    static func moments(players: Int, _ write: (String, AnyView) throws -> Void) throws {
        let model = FoamModel(camera: CameraController(), names: ["Anna", "Bence"], defaults: nil,
                              store: ProfileStore(file: FileManager.default.temporaryDirectory.appending(path: "mintakep-profilok.json")))
        model.playerCount = players
        var run = FoamRun(players: players, speeds: [1.1, 0.85], seed: 9), done: Set<String> = []
        func shoot(_ name: String, calm: Bool = false) throws {
            guard done.insert(name).inserted else { return }
            let scene = run.scene(calm: calm), game = run.game
            let phase: FoamModel.Phase = game.phase == .finished ? .result(game) : .playing(game)
            try write(name, AnyView(FoamLayout(model: model, phase: phase, gameScene: { _ in scene })))
        }
        while run.count < 15_000 {
            run.step()
            let game = run.game
            switch game.phase {
            case .washing:
                let stages = game.panes.map(\.stage), age = game.gust.map { game.time - $0 }
                if game.window == 0, game.time > 3.5, stages[0] == .foam { try shoot("habozas") }
                if stages.contains(.wipe), let pane = game.panes.first(where: { $0.stage == .wipe }), pane.progress > 0.45 { try shoot("lehuzas") }
                if stages.contains(.waiting), !game.bubbles.isEmpty { try shoot("buborek") }
                if let pigeon = game.pigeon, game.time - pigeon.since > 0.6 { try shoot("galamb") }
                if let age, age > 1.2 {
                    try shoot("szel")
                    try shoot("szel-nyugodt", calm: true)
                }
            case .bigPull(let since): if game.time - since > 1.35 { try shoot("nagy-lehuzas") }
            case .rising(let since):
                if game.time - since > 0.9 { try shoot("emelkedes") }
                if game.time - since > 0.7 { try shoot("emelkedes-nyugodt", calm: true) }
            case .finished:
                try shoot("eredmeny")
                return
            }
        }
    }
}
