import BeatCore
import MotionKit
import SwiftUI

/// Kis boombox az előkészített zene kártyáján: a térkép ütemére lüktet, hang nélkül, saját órával.
struct BoomboxBadge: View {
    let map: SongMap
    /// Ritkítva, hogy a lámpák ablakozva se villanjanak sűrűbben a megengedettnél.
    private let hits: [SectionFollower.Hit]
    @State private var start = Date.now
    @State private var isVisible = true
    @Environment(\.isSnapshot) private var isSnapshot
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase

    /// Ennyi ideig játssza a zene elejét, aztán elölről.
    private static let loop = 32.0

    init(map: SongMap) {
        self.map = map
        var last = -Double.infinity
        hits = map.hits.sorted { $0.time < $1.time }.filter {
            guard $0.isHigh, $0.time - last >= BeatLights.gap else { return false }
            last = $0.time
            return true
        }
    }

    /// A kártya órája szerinti zenei idő: a tánc kezdetétől, körbe.
    static func time(elapsed: Double, map: SongMap) -> Double {
        let length = min(loop, max(1, map.duration - map.danceStart))
        return map.danceStart + max(0, elapsed).truncatingRemainder(dividingBy: length)
    }

    static func lights(at time: Double, map: SongMap, hits: [SectionFollower.Hit], isCalm: Bool) -> BeatLights {
        let index = Int(time * SongMap.levelRate)
        return BeatLights.at(time: time, grid: map.grid, hits: hits.filter { abs($0.time - time) < 1 },
                             loudness: map.levels.indices.contains(index) ? map.levels[index] : nil,
                             section: map.section(at: time), isCalm: isCalm)
    }

    var body: some View {
        Group {
            if isSnapshot {
                drawing(Self.lights(at: map.grid.time(atBeat: map.grid.beat(at: map.danceStart).rounded(.up) + 4),
                                    map: map, hits: hits, isCalm: false))
            } else {
                TimelineView(.animation(minimumInterval: 1.0 / 30, paused: !isVisible || scenePhase == .background)) { context in
                    let time = Self.time(elapsed: context.date.timeIntervalSince(start), map: map)
                    drawing(Self.lights(at: time, map: map, hits: hits, isCalm: reduceMotion))
                }
            }
        }
        .frame(width: 76, height: 48)
        .onScrollVisibilityChange(threshold: 0.1) { isVisible = $0 }
        .accessibilityHidden(true)
    }

    private func drawing(_ lights: BeatLights) -> some View {
        Canvas { context, size in
            // 92 × 58-as rajz
            context.scaleBy(x: size.width / 92, y: size.height / 58)
            func rounded(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ r: Double) -> Path {
                Path(roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerRadius: r)
            }
            func circle(_ x: Double, _ y: Double, _ r: Double) -> Path {
                Path(ellipseIn: CGRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r))
            }
            // fogantyú és szekrény
            context.stroke(rounded(22, 4, 48, 20, 8), with: .color(Theme.turquoise), lineWidth: 3)
            context.fill(rounded(2, 14, 88, 42, 9), with: .color(Theme.night))
            context.stroke(rounded(2, 14, 88, 42, 9), with: .color(Theme.turquoise), lineWidth: 2)

            // két hangszóró: ütésre megnő a membrán, és gyűrű indul
            let push = reduceMotion ? 0 : lights.kick
            for x in [21.0, 71.0] {
                context.fill(circle(x, 37, 14), with: .color(Theme.dusk))
                context.stroke(circle(x, 37, 14 + 3 * push), with: .color(Theme.sun.opacity(0.35 + 0.65 * lights.kick)), lineWidth: 2)
                context.fill(circle(x, 37, 8 + 3 * push), with: .color(Theme.sun.opacity(0.55 + 0.45 * lights.kick)))
                context.fill(circle(x, 37, 3.5 + 2 * push), with: .color(Theme.text))
            }
            // hangszínoszlopok középen
            for k in 0..<4 {
                let high = 3 + 19 * lights.levels[k * 2]
                context.fill(rounded(38.5 + Double(k) * 4, 46 - high, 3, high, 1), with: .color(Theme.gold))
            }
            // pergőlámpák
            for x in [40.0, 46.0, 52.0] {
                context.fill(circle(x, 51, 2), with: .color(Theme.gold.opacity(0.3 + 0.7 * lights.snare)))
            }
        }
    }
}
