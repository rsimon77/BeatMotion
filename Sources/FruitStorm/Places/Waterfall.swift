import SwiftUI

/// Őserdei vízesés nappali fényben: sziklafal, zuhogó víz, pára, liánok és virágok.
enum Waterfall {
    static func draw(_ context: GraphicsContext, _ size: CGSize, floor: Double, clock: Double, mood: Double, still: Bool) {
        let deep = Scenery.share(mood)
        let w = size.width, h = size.height, pool = h * 0.64, shore = h * 0.745
        let water = still ? clock * 0.3 : clock, sway = still ? 0 : clock
        sky(context, w, h, pool, deep)
        hills(context, w, h, pool)
        cliff(context, w, h, pool)
        fall(context, w, h, x: w * 0.56, width: w * 0.13, top: h * 0.2, bottom: pool + h * 0.02, clock: water, seed: 0)
        fall(context, w, h, x: w * 0.425, width: w * 0.032, top: h * 0.37, bottom: pool + h * 0.015, clock: water, seed: 60)
        lake(context, w, h, pool, shore, water)
        mist(context, w, h, pool, water, still, deep)
        bank(context, w, h, shore, floor)
        trunk(context, w, h, left: true)
        trunk(context, w, h, left: false)
        canopy(context, w, h, sway, deep)
        lianas(context, w, h, sway)
        undergrowth(context, w, h, sway)
    }

    private static func rgb(_ hex: Int) -> Color { Beach.rgb(hex) }
    private static func random(_ k: Int) -> Double { Beach.random(k) }

    static func streakCount(_ width: Double, _ h: Double) -> Int { max(12, Int(width / h * 190)) }
    static func streakCycle(_ k: Int) -> Cycle { Cycle(offset: random(k), rate: 0.3 + 0.12 * random(k + 90)) }
    /// Csökkentett mozgásnál a pára harmada marad.
    static func mistCount(still: Bool) -> Int { still ? 8 : 24 }
    static func mistCycle(_ i: Int) -> Cycle { Cycle(offset: random(i + 40), rate: 0.07 + 0.05 * random(i + 41)) }

    static func cycles(_ size: CGSize) -> [[Cycle]] {
        let main = streakCount(size.width * 0.13, size.height), side = streakCount(size.width * 0.032, size.height)
        return [(0..<main).map { streakCycle($0) }, (0..<side).map { streakCycle(60 + $0) }, (0..<mistCount(still: false)).map(mistCycle)]
    }

    private static func sky(_ context: GraphicsContext, _ w: Double, _ h: Double, _ pool: Double, _ deep: Double) {
        context.fill(Path(CGRect(x: -40, y: -40, width: w + 80, height: pool + 60)),
                     with: Scenery.vertical([0x5FB7E0, 0x9FDCE6, 0xDDF2E4], from: 0, to: pool * 0.8))
        context.fill(Path(CGRect(x: -40, y: -40, width: w + 80, height: pool + 60)), with: .color(rgb(0x1E6E78).opacity(0.14 * deep)))
        Scenery.puff(context, CGPoint(x: w * 0.3, y: h * 0.06), h * 0.55, h * 0.4, rgb(0xFFF7D0).opacity(0.6))
    }

    /// Két távoli, párás erdősáv: minél messzebb, annál világosabb.
    private static func hills(_ context: GraphicsContext, _ w: Double, _ h: Double, _ pool: Double) {
        for (layer, color) in [(0, 0x8FC4B8), (1, 0x5FA18C)] {
            let base = h * (0.34 + 0.1 * Double(layer))
            func top(_ x: Double) -> Double { base + sin(x / h * (3.1 + Double(layer)) + Double(layer) * 2) * h * 0.05 }
            context.fill(Scenery.band(w, bottom: pool + h * 0.03, top), with: .color(rgb(color)))
            for i in 0..<34 {
                let x = (Double(i) + random(i + layer * 50)) / 34 * w, r = h * (0.022 + 0.022 * random(i + 7 + layer * 90))
                context.fill(Beach.disc(CGPoint(x: x, y: top(x) + r * 0.3), r, r * 0.9), with: .color(rgb(color)))
            }
        }
    }

    private static func cliff(_ context: GraphicsContext, _ w: Double, _ h: Double, _ pool: Double) {
        let outline = [(0.15, 0.66), (0.17, 0.55), (0.2, 0.5), (0.205, 0.41), (0.24, 0.36), (0.285, 0.385), (0.32, 0.36), (0.355, 0.43),
                       (0.385, 0.41), (0.4, 0.37), (0.45, 0.36), (0.465, 0.26), (0.485, 0.205), (0.53, 0.215), (0.57, 0.19), (0.635, 0.195),
                       (0.66, 0.25), (0.7, 0.26), (0.72, 0.33), (0.765, 0.34), (0.785, 0.43), (0.83, 0.47), (0.84, 0.57), (0.87, 0.66)]
        let rock = Scenery.polygon(outline.map { CGPoint(x: w * $0.0, y: h * $0.1) })
        context.fill(rock, with: Scenery.vertical([0x829A8A, 0x5A766C, 0x385350], from: h * 0.2, to: pool))
        var inside = context
        inside.clip(to: rock)
        // Függőleges repedések.
        for i in 0..<18 {
            var x = w * (0.17 + 0.68 * random(i + 150)), y = h * (0.2 + 0.3 * random(i + 160))
            var crack = Path()
            crack.move(to: CGPoint(x: x, y: y))
            for k in 0..<4 {
                x += h * 0.022 * (random(i * 7 + k + 170) - 0.5)
                y += h * (0.025 + 0.035 * random(i * 7 + k + 180))
                crack.addLine(to: CGPoint(x: x, y: y))
            }
            inside.stroke(crack, with: .color(rgb(0x233A3A).opacity(0.35)), lineWidth: h * 0.004)
        }
        // Szögletes sziklapadok: világos felső lap, alatta árnyék.
        for i in 0..<46 {
            let x = w * (0.16 + 0.7 * random(i + 200)), y = h * (0.21 + 0.42 * random(i + 300))
            let rx = w * (0.012 + 0.022 * random(i + 500)), ry = h * (0.014 + 0.022 * random(i + 600))
            func point(_ dx: Double, _ dy: Double) -> CGPoint { CGPoint(x: x + dx * rx, y: y + dy * ry) }
            inside.fill(Scenery.polygon([point(-1, 0), point(-0.6, -0.7), point(0.5, -0.9), point(1, -0.1), point(0.8, 1), point(-0.7, 0.8)]),
                        with: .color(rgb(0x2C4444).opacity(0.28)))
            inside.fill(Scenery.polygon([point(-1, 0), point(-0.6, -0.7), point(0.5, -0.9), point(1, -0.1), point(0.2, -0.25), point(-0.4, -0.05)]),
                        with: .color(rgb(0xAEC2A6).opacity(0.3)))
        }
        // Moha és bokrok a perem mentén, lecsüngő indákkal.
        for i in 0..<130 {
            let edge = 1 + i % (outline.count - 3), t = random(i + 700)
            let a = outline[edge], b = outline[edge + 1]
            let p = CGPoint(x: w * (a.0 + (b.0 - a.0) * t), y: h * (a.1 + (b.1 - a.1) * t))
            guard abs(p.x - w * 0.56) > w * 0.064 else { continue }
            let r = h * (0.01 + 0.016 * random(i + 800))
            context.fill(Beach.disc(CGPoint(x: p.x, y: p.y + r * 0.4), r * 1.2, r * 0.9),
                         with: .color(rgb([0x6FA564, 0x4C8558, 0x5C9660][i % 3])))
            if i % 4 == 0 {
                for k in 1...4 {
                    let q = CGPoint(x: p.x + sin(Double(k + i)) * h * 0.006, y: p.y + Double(k) * h * 0.017)
                    Scenery.leaf(context, q, CGPoint(x: q.x + (k % 2 == 0 ? 1 : -1) * h * 0.016, y: q.y + h * 0.012), h * 0.006, rgb(0x4C8558))
                }
            }
        }
    }

    /// Zuhogó víz: lefelé egyenletesen futó, a két végükön elhalványuló csíkok.
    private static func fall(_ context: GraphicsContext, _ w: Double, _ h: Double, x: Double, width: Double,
                             top: Double, bottom: Double, clock: Double, seed: Int) {
        let sheet = Scenery.polygon([CGPoint(x: x - width * 0.42, y: top), CGPoint(x: x + width * 0.42, y: top),
                                     CGPoint(x: x + width * 0.56, y: bottom), CGPoint(x: x - width * 0.56, y: bottom)])
        context.fill(sheet, with: Scenery.vertical([0xBFE9EE, 0x8FCFDD, 0xD8F3F4], from: top, to: bottom))
        var inside = context
        inside.clip(to: sheet)
        let count = streakCount(width, h), drop = bottom - top
        for i in 0..<count {
            let phase = streakCycle(seed + i).phase(clock)
            let length = drop * (0.12 + 0.18 * random(seed + i + 40))
            let lane = x + width * (random(seed + i + 140) - 0.5) * 1.05
            let y = top - length + phase * (drop + length)
            var streak = Path()
            streak.move(to: CGPoint(x: lane, y: y))
            streak.addLine(to: CGPoint(x: lane + (lane - x) * 0.06, y: y + length))
            let light = i % 3 != 0
            inside.stroke(streak, with: .color(rgb(light ? 0xFFFFFF : 0x4FA3BD).opacity((light ? 0.75 : 0.5) * sin(phase * .pi))),
                          style: StrokeStyle(lineWidth: h * (0.003 + 0.005 * random(seed + i + 210)), lineCap: .round))
        }
        // A perem habja: kerek csomók, a zuhatag szélén belül.
        for i in 0..<7 {
            let k = Double(i) / 6, rx = width * (0.085 + 0.035 * random(seed + i + 260))
            context.fill(Beach.disc(CGPoint(x: x + width * (k - 0.5) * 0.66, y: top + h * 0.004 * random(seed + i + 270)), rx, min(h * 0.009, rx * 0.7)),
                         with: .color(rgb(0xF2FFFF)))
        }
    }

    private static func lake(_ context: GraphicsContext, _ w: Double, _ h: Double, _ pool: Double, _ shore: Double, _ clock: Double) {
        context.fill(Path(CGRect(x: -40, y: pool, width: w + 80, height: shore - pool + 40)),
                     with: Scenery.vertical([0x7CC6C4, 0x2F8F8C, 0x1F6E6C], from: pool, to: shore))
        for i in 0..<30 {
            let k = random(i + 900), y = pool + h * 0.008 + (shore - pool - h * 0.012) * k
            let x = random(i + 930) * w + sin(clock * 0.6 + Double(i)) * h * 0.012
            var glint = Path()
            glint.move(to: CGPoint(x: x - h * (0.01 + 0.025 * k), y: y))
            glint.addLine(to: CGPoint(x: x + h * (0.01 + 0.025 * k), y: y))
            context.stroke(glint, with: .color(.white.opacity(0.22 + 0.1 * sin(clock * 0.9 + Double(i) * 3))),
                           style: StrokeStyle(lineWidth: h * 0.0035, lineCap: .round))
        }
    }

    /// Pára a zuhatag alján; csökkentett mozgásnál harmadannyi.
    private static func mist(_ context: GraphicsContext, _ w: Double, _ h: Double, _ pool: Double, _ clock: Double,
                             _ still: Bool, _ deep: Double) {
        for i in 0..<mistCount(still: still) {
            let big = i % 6 != 5
            let x = big ? w * 0.56 : w * 0.425, spread = big ? w * 0.11 : w * 0.035
            let phase = mistCycle(i).phase(clock)
            let p = CGPoint(x: x + (random(i + 42) - 0.5) * spread * 2 * (0.6 + phase), y: pool + h * 0.02 - phase * h * 0.11)
            let r = h * (big ? 0.05 : 0.028) * (0.6 + phase)
            Scenery.puff(context, p, r * 1.5, r, .white.opacity((0.6 + 0.15 * deep) * sin(phase * .pi)))
        }
        Scenery.puff(context, CGPoint(x: w * 0.56, y: pool + h * 0.01), w * 0.15, h * 0.06, .white.opacity(0.7))
    }

    /// Világos homokkő part: nyugodt, a sötét dinnye és kókusz jól látszik rajta.
    private static func bank(_ context: GraphicsContext, _ w: Double, _ h: Double, _ shore: Double, _ floor: Double) {
        func edge(_ x: Double) -> Double { shore + sin(x / h * 9) * h * 0.007 + sin(x / h * 23) * h * 0.003 }
        context.fill(Scenery.band(w, bottom: h + 40, edge), with: Scenery.vertical([0xD9CDA4, 0xC4B489, 0x968763], from: shore, to: h))
        context.fill(Scenery.band(w, bottom: shore + h * 0.02) { edge($0) - h * 0.004 }, with: .color(rgb(0x6D8F5C).opacity(0.75)))
        // Lapos, a homokba simuló kövek.
        for i in 0..<24 {
            let y = shore + h * 0.04 + (h - shore) * random(i + 1000), x = random(i + 1100) * w
            let rx = h * (0.018 + 0.028 * random(i + 1200))
            context.fill(Beach.disc(CGPoint(x: x, y: y + rx * 0.05), rx, rx * 0.24), with: .color(rgb(0x7C6E4E).opacity(0.3)))
            context.fill(Beach.disc(CGPoint(x: x, y: y - rx * 0.04), rx * 0.92, rx * 0.19), with: .color(rgb(0xE6DCB6).opacity(0.45)))
        }
        for i in 0..<140 {
            let y = shore + h * 0.03 + (h - shore) * random(i + 1300)
            context.fill(Beach.disc(CGPoint(x: random(i + 1400) * w, y: y), h * 0.0025, h * 0.0016),
                         with: .color(rgb(i % 2 == 0 ? 0xF0E6C6 : 0x7C6E4E).opacity(0.55)))
        }
        for (x, y) in [(0.11, 0.8), (0.2, 0.975), (0.79, 0.985), (0.9, 0.805), (0.5, 0.99)] {
            let root = CGPoint(x: w * x, y: y > 0.9 ? h * y : (floor + h * y) / 2 - h * 0.03)
            for k in -3...3 {
                Scenery.leaf(context, root, CGPoint(x: root.x + Double(k) * h * 0.011, y: root.y - h * (0.035 - 0.005 * Double(abs(k)))),
                             h * 0.005, rgb(k % 2 == 0 ? 0x4F7F45 : 0x6B9A52))
            }
        }
    }

    /// Óriásfa törzse a kép szélén, rátekeredő indával.
    private static func trunk(_ context: GraphicsContext, _ w: Double, _ h: Double, left: Bool) {
        func p(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: left ? x * h : w - x * h, y: y * h) }
        var path = Path()
        path.move(to: p(-0.1, -0.05))
        path.addLine(to: p(0.085, -0.05))
        path.addCurve(to: p(0.085, 0.74), control1: p(0.055, 0.22), control2: p(0.05, 0.5))
        path.addQuadCurve(to: p(0.17, 0.875), control: p(0.095, 0.845))
        path.addLine(to: p(-0.1, 0.9))
        path.closeSubpath()
        context.fill(path, with: .color(rgb(0x3D3324)))
        for i in 0..<4 {
            var bark = Path()
            let x = -0.005 + 0.022 * Double(i)
            bark.move(to: p(x, 0))
            bark.addCurve(to: p(x + 0.012, 0.82), control1: p(x - 0.02, 0.3), control2: p(x - 0.008, 0.55))
            context.stroke(bark, with: .color(rgb(i % 2 == 0 ? 0x5B4C33 : 0x2A2318)), lineWidth: h * 0.005)
        }
        for i in 0..<9 {
            let y = 0.16 + 0.072 * Double(i), x = 0.03 + 0.022 * sin(Double(i) * 1.9)
            let side = i % 2 == 0 ? 1.0 : -1.0
            Scenery.leaf(context, p(x, y), p(x + side * 0.05, y - 0.02), h * 0.017, rgb(0x3F7A45), vein: rgb(0x79AC63))
        }
    }

    /// Nagy lombok a felső sarkokban, lassan billegő levelekkel.
    private static func canopy(_ context: GraphicsContext, _ w: Double, _ h: Double, _ clock: Double, _ deep: Double) {
        for (cluster, spot) in [(0.02, -0.01), (0.13, -0.05), (0.01, 0.14), (0.25, -0.075), (0.98, 0.0), (0.87, -0.05), (0.99, 0.16), (0.73, -0.075)].enumerated() {
            let c = CGPoint(x: w * spot.0, y: h * spot.1)
            for i in 0..<13 {
                let k = cluster * 20 + i
                let a = Double(i) / 13 * 2 * .pi + random(k) * 0.4 + sin(clock * 0.8 + Double(k)) * 0.05
                let reach = h * (0.1 + 0.07 * random(k + 31))
                let shade = [0x1F5238, 0x2E6B41, 0x43854A][(i + cluster) % 3]
                Scenery.leaf(context, c, CGPoint(x: c.x + cos(a) * reach, y: c.y + sin(a) * reach * 0.8 + reach * 0.25),
                             reach * 0.3, rgb(shade), vein: rgb(0x7FB466).opacity(0.6))
            }
        }
        context.fill(Path(CGRect(x: -40, y: -40, width: w + 80, height: h * 0.07 + 40)), with: .linearGradient(
            Gradient(colors: [rgb(0x133A2A).opacity(0.5 + 0.2 * deep), rgb(0x133A2A).opacity(0)]),
            startPoint: .zero, endPoint: CGPoint(x: 0, y: h * 0.07)))
    }

    private static func lianas(_ context: GraphicsContext, _ w: Double, _ h: Double, _ clock: Double) {
        for (i, vine) in [(0.075, 0.5), (0.155, 0.27), (0.2, 0.13), (0.815, 0.16), (0.875, 0.34), (0.935, 0.52)].enumerated() {
            let x = w * vine.0, length = h * vine.1
            let drift = sin(clock * 0.7 + Double(i) * 1.7) * h * 0.012
            func at(_ t: Double) -> CGPoint {
                CGPoint(x: x + drift * t * t + sin(t * 7 + Double(i)) * h * 0.006, y: -h * 0.02 + length * t)
            }
            var line = Path()
            line.addLines((0...20).map { at(Double($0) / 20) })
            context.stroke(line, with: .color(rgb(0x2C5A34)), style: StrokeStyle(lineWidth: h * 0.005, lineCap: .round))
            let count = Int(vine.1 * 28)
            for k in 1...max(1, count) {
                let p = at(Double(k) / Double(count + 1)), side = k % 2 == 0 ? 1.0 : -1.0
                Scenery.leaf(context, p, CGPoint(x: p.x + side * h * 0.027, y: p.y + h * 0.014), h * 0.009, rgb(k % 3 == 0 ? 0x5C9A50 : 0x3C7A42))
            }
            // Virág csak a két szélső indán, halványan: a gyümölcsök sávján kívül.
            if i == 0 || i == 5 {
                var faint = context
                faint.opacity = 0.6
                flower(faint, at(1), h * 0.014, 0xE4D4E6)
            }
        }
    }

    /// Apró, halvány, ötszirmú virág: nem téveszthető össze gyümölccsel.
    private static func flower(_ context: GraphicsContext, _ c: CGPoint, _ r: Double, _ color: Int) {
        for i in 0..<5 {
            let a = Double(i) / 5 * 2 * .pi - .pi / 2
            Scenery.leaf(context, c, CGPoint(x: c.x + cos(a) * r * 1.3, y: c.y + sin(a) * r * 1.3), r * 0.75, rgb(color))
        }
        context.fill(Beach.disc(c, r * 0.28, r * 0.28), with: .color(rgb(0xE8C860)))
    }

    /// Páfrányok és virágok az alsó sarkokban.
    private static func undergrowth(_ context: GraphicsContext, _ w: Double, _ h: Double, _ clock: Double) {
        for (corner, root) in [CGPoint(x: -h * 0.02, y: h * 1.01), CGPoint(x: w + h * 0.02, y: h * 1.01)].enumerated() {
            let side = corner == 0 ? 1.0 : -1.0
            for i in 0..<7 {
                let lift = Double(i) / 6, wind = sin(clock * 0.9 + Double(i + corner * 9)) * h * 0.006
                let end = CGPoint(x: root.x + side * h * (0.06 + 0.17 * lift) + wind, y: root.y - h * (0.25 - 0.19 * lift))
                let mid = CGPoint(x: root.x + side * h * 0.03 + side * h * 0.07 * lift, y: end.y - h * 0.03)
                var stem: [CGPoint] = []
                for step in 0...10 {
                    let t = Double(step) / 10, u = 1 - t
                    let p = CGPoint(x: u * u * root.x + 2 * u * t * mid.x + t * t * end.x, y: u * u * root.y + 2 * u * t * mid.y + t * t * end.y)
                    stem.append(p)
                    guard step > 1 else { continue }
                    let size = h * 0.034 * (1 - t * 0.6)
                    for d in [-1.0, 1.0] {
                        Scenery.leaf(context, p, CGPoint(x: p.x + side * size * 0.7, y: p.y + d * size), size * 0.28,
                                     rgb(i % 2 == 0 ? 0x2F6E3F : 0x4A8C48))
                    }
                }
                var line = Path()
                line.addLines(stem)
                context.stroke(line, with: .color(rgb(0x6FA455)), lineWidth: h * 0.004)
            }
            flower(context, CGPoint(x: root.x + side * h * 0.09, y: h * 0.93), h * 0.022, 0xF6E4F4)
            flower(context, CGPoint(x: root.x + side * h * 0.19, y: h * 0.975), h * 0.018, 0xFFF4E0)
            flower(context, CGPoint(x: root.x + side * h * 0.05, y: h * 0.86), h * 0.014, 0xF4D9F0)
        }
    }
}
