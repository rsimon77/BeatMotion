import BeatCore
import FoamCore
import MotionKit
import SwiftUI

/// A kezdőképernyő háttere: sorra bemutatja a szobákat. A váltásnál hab futja be az üveget, aztán a lehúzó elviszi.
struct FoamShowcase: View {
    /// Egy szoba ennyi ideig látszik, ebből a váltás két fele a két szélén van (mp).
    static let stay = 24.0, cover = 1.6, wipe = 1.8
    @Environment(\.isSnapshot) private var isSnapshot
    @State private var start = Date.now

    var body: some View {
        if isSnapshot {
            GlassView(scene: Self.scene(at: 10))
        } else {
            TimelineView(.animation) { timeline in GlassView(scene: Self.scene(at: max(0, timeline.date.timeIntervalSince(start)))) }
                .task { for room in RoomKind.allCases { await GlassPipeline.shared?.prepare(room) } }
        }
    }

    static func scene(at time: Double) -> GlassScene {
        let order: [RoomKind] = [.livingRoom, .bakery, .aquarium, .toyShop, .museum, .rehearsal]
        let turn = Int(time / stay), t = time - Double(turn) * stay
        var scene = GlassScene(room: order[turn % order.count])
        // Reggeltől estig lassan megy a nap, aztán vissza: ugrás nincs.
        let day = (time / (stay * 6)).truncatingRemainder(dividingBy: 2)
        scene.daylight = 0.5 + 2.5 * (day < 1 ? day : 2 - day)
        if t > stay - cover { scene.curtain = (t - stay + cover) / cover }
        if turn > 0, t < wipe { (scene.curtain, scene.wipe) = (1, max(0.001, t / wipe)) }
        // A lakók egy képzeletbeli kezet figyelnek a kör egy részében.
        if t > 5, t < 14 { scene.hand = [0.8 * sin(time * 0.7), 1.4 + 0.35 * sin(time * 1.1)] }
        return scene
    }
}
