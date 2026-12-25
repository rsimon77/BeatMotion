import BeatCore
import Foundation

/// Egy hosszú akadály egyik lapjának darabja a GPU-nak; a mezők sorrendje egyezik az árnyaló `HoldQuad` szerkezetével.
struct HoldQuad {
    /// xyz méterben, w: hely a test hossza mentén. Sorrend: (0, 0), (1, 0), (0, 1), (1, 1).
    var a, b, c, d: SIMD4<Float>
    var color: SIMD4<Float>
    /// a csíkokra merőleges méret (m), a lap fényessége, 1: padlón fekszik (közelről sem halványul), takarás.
    var info: SIMD4<Float>
    var corners: [SIMD3<Float>] { [a, b, c, d].map { [$0.x, $0.y, $0.z] } }
}

/// A hosszú akadályok alakja és rajza. A sáv közepe x = 0, a padló y = 0.
enum HoldShape {
    struct Box: Equatable {
        var low, high: SIMD2<Float>
        var side: BodySide
    }

    /// Terpesznél itt van a két láb, a lábcsík is itt fut.
    static let footX: Float = 0.98

    static func boxes(_ kind: HoldKind, half: Float) -> [Box] {
        let wall: Float = 2.4, gap: Float = 0.45
        let leftWall = Box(low: [-half, 0], high: [-gap, wall], side: .left)
        let rightWall = Box(low: [gap, 0], high: [half, wall], side: .right)
        return switch kind {
        case .wallLeft: [leftWall]
        case .wallRight: [rightWall]
        case .wallBoth: [Box(low: [-half, 0], high: [-0.9, wall], side: .left), Box(low: [0.9, 0], high: [half, wall], side: .right)]
        case .block: [Box(low: [-0.55, 0], high: [0.55, 0.5], side: .both)]
        case .beam: [Box(low: [-half, 2.05], high: [half, 2.55], side: .both)]
        case .stripLeft: [Box(low: [-footX - 0.34, 0], high: [-footX + 0.34, 0.05], side: .left)]
        case .stripRight: [Box(low: [footX - 0.34, 0], high: [footX + 0.34, 0.05], side: .right)]
        }
    }

    /// Ennyivel a kezdet után tűnik el a felirat (mp).
    static let labelAfter = 0.5

    /// A sávban most felirattal mutatott akadály: a soron következő jelölt, amíg éppen el nem kezdődött.
    static func labelled(_ holds: [SceneState.Hold], at time: Double, road: Road) -> SceneState.Hold? {
        let now = road.travel(at: time)
        return holds.first {
            $0.isLabelled && time < $0.start + labelAfter && road.travel(at: $0.start) - now < Road.visibleDistance
        }
    }
}

extension NeonComposer {
    /// Minden hosszú akadály, a mozdulatok elé kerülő sorrendben: a feladatok mindig rájuk rajzolódnak.
    mutating func holds(_ scene: SceneState, players: [SceneState.Player]) {
        let centres = Highway.laneCentres(players.count), half = Highway.laneHalfWidth(players.count)
        let travelled = scene.road.travel(at: scene.songTime)
        var items: [(front: Float, back: Float, hold: SceneState.Hold, lane: Int)] = []
        for (lane, player) in players.enumerated() {
            for hold in player.holds {
                let front = Highway.hitZ + Float(scene.road.travel(at: hold.start) - travelled)
                let back = Highway.hitZ + Float(scene.road.travel(at: hold.end) - travelled)
                items.append((front, back, hold, lane))
            }
        }
        for item in items.sorted(by: { $0.front > $1.front }) {
            body(item.hold, x: centres[item.lane], half: half, front: item.front, back: item.back)
        }
    }

    private mutating func body(_ hold: SceneState.Hold, x: Float, half: Float, front: Float, back: Float) {
        let far = Highway.hitZ + Float(Road.visibleDistance)
        let flat = hold.kind == .stripLeft || hold.kind == .stripRight
        let near: Float = flat ? 4.6 : Highway.goneZ
        guard back > near + 0.05, front < far else { return }
        let z0 = max(front, near), z1 = min(back, far)
        let alpha = min(1, (far - front) / 8) * min(1, (back - near) / 1.5)
        let good: Float = hold.isGood ? 1 : 0
        let count = max(1, Int(((z1 - z0) / 2.5).rounded(.up)))
        let cuts = (0...count).map { z0 + (z1 - z0) * Float($0) / Float(count) }

        for box in HoldShape.boxes(hold.kind, half: half) {
            let tint = NeonPalette.side(box.side)
            let lo = SIMD2(x + box.low.x, box.low.y), hi = SIMD2(x + box.high.x, box.high.y)
            var quads: [HoldQuad] = []
            func quad(_ a: SIMD3<Float>, _ b: SIMD3<Float>, _ c: SIMD3<Float>, _ d: SIMD3<Float>, across: Float, light: Float, cover: Float = 1) {
                func v(_ p: SIMD3<Float>) -> SIMD4<Float> { SIMD4(p, p.z - front) }
                quads.append(HoldQuad(a: v(a), b: v(b), c: v(c), d: v(d), color: SIMD4(tint, alpha),
                                      info: [across, light + 0.15 * good, flat ? 1 : 0, cover]))
            }
            // csak a kamera felé néző oldallap látszik (a kamera x = 0-ban van)
            let inner: Float? = lo.x > 0 ? lo.x : hi.x < 0 ? hi.x : nil
            // a fedlap a kép nagy részét eltakarná, ezért áttetszőbb; a gerendáé a leginkább
            let lid: Float = switch hold.kind {
            case .wallLeft, .wallRight, .wallBoth: 0.7
            case .beam: 0.5
            case .block, .stripLeft, .stripRight: 1
            }
            for (a, b) in zip(cuts, cuts.dropFirst()).reversed() {
                if let side = inner, !flat {
                    quad([side, lo.y, a], [side, lo.y, b], [side, hi.y, a], [side, hi.y, b], across: hi.y - lo.y, light: 0.78)
                }
                quad([lo.x, hi.y, a], [lo.x, hi.y, b], [hi.x, hi.y, a], [hi.x, hi.y, b], across: hi.x - lo.x, light: flat ? 1 : 0.62, cover: lid)
            }
            if front >= near, !flat {
                quad([lo.x, lo.y, front], [hi.x, lo.y, front], [lo.x, hi.y, front], [hi.x, hi.y, front],
                     across: hi.y - lo.y, light: 1)
            }
            layers.append(NeonLayer(after: out.count, content: .quads(quads)))

            // hosszirányú élek; jó helyen állva vastagon izzanak
            let edge = tint + (SIMD3<Float>(repeating: 1) - tint) * (hold.isGood ? 0.65 : 0.25)
            for corner: SIMD2<Float> in [lo, [hi.x, lo.y], [lo.x, hi.y], hi] where !flat || corner.y == hi.y {
                for (a, b) in zip(cuts, cuts.dropFirst()).reversed() {
                    let close = smooth((a - 5) / 9)
                    // közel a kamerához vékonyabb, hogy ne legyen belőle vastag sugár
                    line([corner.x, corner.y, a], [corner.x, corner.y, b], (hold.isGood ? 0.05 : 0.028) * min(1, (a + b) / 32), edge,
                         alpha: alpha * (hold.isGood ? 0.6 : 0.5) * (1 + 0.7 * close), glow: hold.isGood ? 0.8 : 0.4)
                }
            }
            // a fal bordái a testen rögzített helyen vannak: elhaladás közben is falnak látszik, és mutatják a mozgást
            if hold.kind == .wallLeft || hold.kind == .wallRight || hold.kind == .wallBoth {
                let ribs = max(1, ((back - front) / 6).rounded(.up))
                for k in 1..<max(2, Int(ribs)) {
                    let z = front + (back - front) * Float(k) / ribs
                    guard z > near, z < far else { continue }
                    polyline([[lo.x, hi.y, z], [hi.x, hi.y, z]], 0.04 * min(1, z / 14), edge, alpha: alpha * 0.8, glow: 0.4)
                    if let side = inner { line([side, 0, z], [side, hi.y, z], 0.04 * min(1, z / 14), edge, alpha: alpha * 0.8, glow: 0.4) }
                }
            }
            // fényes keret elöl és halvány hátul
            func frame(_ z: Float, _ radius: Float, _ opacity: Float, _ glow: Float) {
                polyline([[lo.x, lo.y, z], [hi.x, lo.y, z], [hi.x, hi.y, z], [lo.x, hi.y, z], [lo.x, lo.y, z]],
                         radius * min(1, z / 14), tint + (SIMD3<Float>(repeating: 1) - tint) * 0.55, alpha: alpha * opacity, glow: glow)
            }
            if back <= far { frame(back, 0.035, 0.7, 0.4) }
            if front >= near { frame(front, flat ? 0.05 : hold.isGood ? 0.11 : 0.075, 1, hold.isGood ? 1 : 0.7) }
        }
        extras(hold.kind, x: x, half: half, front: front, back: back, alpha: alpha)
    }

    /// Az elülső lap nyilai, a gerenda oszlopai és a lábak helye.
    private mutating func extras(_ kind: HoldKind, x: Float, half: Float, front: Float, back: Float, alpha: Float) {
        let white = NeonPalette.both
        /// Dupla nyílhegy, a `dir` irányba mutat.
        func chevron(_ tip: SIMD2<Float>, _ dir: SIMD2<Float>, _ colour: SIMD3<Float>, size: Float = 1) {
            let side = SIMD2<Float>(-dir.y, dir.x)
            for offset: Float in [0, 0.3] {
                let t = tip - dir * offset * size
                let points = [t - (dir * 0.22 - side * 0.3) * size, t, t - (dir * 0.22 + side * 0.3) * size]
                polyline(points.map { [x + $0.x, $0.y, front - 0.02] }, 0.065 * size, colour, alpha: alpha, glow: 0.7)
            }
        }
        // az elhaladó akadály nyilai már nem mutatnak semmit
        if front > Highway.hitZ - 1 {
            switch kind {
            case .wallLeft: chevron([-half / 2 + 0.3, 1.3], [1, 0], white, size: 1.3)
            case .wallRight: chevron([half / 2 - 0.3, 1.3], [-1, 0], white, size: 1.3)
            case .wallBoth:
                chevron([-0.95, 1.3], [1, 0], white, size: 0.8)
                chevron([0.95, 1.3], [-1, 0], white, size: 0.8)
            case .block:
                chevron([-1.45, 0.95], [-1, 0], NeonPalette.left)
                chevron([1.45, 0.95], [1, 0], NeonPalette.right)
            case .beam: chevron([0, 1.3], [0, -1], white, size: 1.2)
            case .stripLeft, .stripRight: break
            }
        }
        // a gerenda lábakon áll: ebből látszik, hogy fent van, és alatta kell maradni
        if kind == .beam {
            // a lábak a testen rögzített helyen vannak, így együtt haladnak vele
            let posts = max(1, ((back - front) / 8).rounded(.up))
            for k in 0...Int(posts) {
                let z = front + (back - front) * Float(k) / posts
                guard z > Highway.goneZ, z < Highway.hitZ + Float(Road.visibleDistance) else { continue }
                for side: Float in [-1, 1] {
                    line([x + side * half, 0, z], [x + side * half, 2.05, z], 0.05 * min(1, z / 14), white,
                         alpha: alpha * 0.8, glow: 0.4)
                }
            }
        }

        // cipő mutatja, hová kerüljön a láb; a célvonalnál marad, amíg az akadály tart
        let feet: [BodySide] = switch kind {
        case .block: [.left, .right]
        case .stripLeft: [.left]
        case .stripRight: [.right]
        case .wallLeft, .wallRight, .wallBoth, .beam: []
        }
        guard !feet.isEmpty, back > Highway.hitZ else { return }
        let z = max(front, Highway.hitZ)
        var sprites: [NeonSprite] = []
        for foot in feet {
            let fx = x + (foot == .left ? -HoldShape.footX : HoldShape.footX)
            // terpesznél a lábak sávja is végigfut a tömb két oldalán
            if kind == .block {
                let a = max(front, 4.6), b = min(back, Highway.hitZ + Float(Road.visibleDistance))
                for dx: Float in [-0.24, 0.24] where b > a {
                    line([fx + dx, 0.02, a], [fx + dx, 0.02, b], 0.035, NeonPalette.side(foot), alpha: alpha, glow: 0.6)
                }
            }
            sprites += limbSprites(foot == .left ? .shoeLeft : .shoeRight, at: [fx, 0.45, z], half: 0.4,
                                   colour: NeonPalette.side(foot), alpha: alpha)
        }
        layers.append(NeonLayer(after: out.count, content: .sprites(sprites)))
    }

    /// Feliratok és nyilak a sávok fölött; minden fölé kerülnek.
    mutating func labels(_ scene: SceneState, players: [SceneState.Player]) {
        let centres = Highway.laneCentres(players.count)
        var sprites: [NeonSprite] = []
        for (lane, player) in players.enumerated() {
            guard let hold = HoldShape.labelled(player.holds, at: scene.songTime, road: scene.road) else { continue }
            let ahead = scene.road.travel(at: hold.start) - scene.road.travel(at: scene.songTime)
            let entry = min(1, Float(Road.visibleDistance - ahead) / 6)
            let leave = 1 - smooth(Float((scene.songTime - hold.start - 0.3) / (HoldShape.labelAfter - 0.3)))
            // két játékosnál kisebb és kicsit befelé húzott, így keskeny pályán sem ér a sarkok kijelzői alá
            let height: Float = players.count >= 2 ? 0.8 : 1.15
            let x = centres[lane] * (players.count >= 2 ? 0.83 : 1)
            sprites.append(NeonSprite(place: SIMD4(x, 4.25, 9, height / 2), color: [1, 1, 1, entry * leave],
                                      shape: [Float(SpriteAtlas.labelCell(hold.kind)), NeonSprite.Mode.label.rawValue,
                                              0, Float(SpriteAtlas.labelSpan)],
                                      effect: [0, 0, 0, 1]))
        }
        if !sprites.isEmpty { layers.append(NeonLayer(after: out.count, content: .sprites(sprites))) }
    }
}
