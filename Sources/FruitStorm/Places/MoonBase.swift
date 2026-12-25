import SwiftUI

/// Holdbázis: csillagos ég, kelő Föld, kráterek, világító kupolák és lassan közlekedő holdjáró.
enum MoonBase {
    static func draw(_ context: GraphicsContext, _ size: CGSize, floor: Double, clock: Double, mood: Double, still: Bool) {
        let rise = Scenery.share(mood)
        let w = size.width, h = size.height, plain = h * 0.73
        let motion = still ? 0 : clock
        sky(context, w, h)
        stars(context, w, h, motion)
        earth(context, CGPoint(x: w * 0.465, y: h * (0.55 - 0.04 * rise)), h * 0.145)
        ridge(context, w, h, base: 0.6, swing: 0.045, seed: 0, colors: [0x57566E, 0x3C3B52])
        ridge(context, w, h, base: 0.655, swing: 0.025, seed: 40, colors: [0x76758A, 0x514F64])
        base(context, w, h)
        track(context, w, h)
        // Körbejár: a kép szélein kívül fordul vissza az elejére.
        let drive = still ? 0.45 : roverCycle.phase(clock) * 1.4 - 0.2
        rover(context, CGPoint(x: w * drive, y: h * 0.712), h * 0.042, turn: still ? 0 : clock * roverCycle.rate * 1.4 * w / (h * 0.042 * 0.42))
        ground(context, w, h, plain, floor)
        boulders(context, w, h)
    }

    static let roverCycle = Cycle(offset: 0, rate: 0.012)

    private static func rgb(_ hex: Int) -> Color { Beach.rgb(hex) }
    private static func random(_ k: Int) -> Double { Beach.random(k) }

    private static func sky(_ context: GraphicsContext, _ w: Double, _ h: Double) {
        context.fill(Path(CGRect(x: -40, y: -40, width: w + 80, height: h * 0.78)),
                     with: Scenery.vertical([0x020208, 0x0A0A1E, 0x1B1638], from: 0, to: h * 0.64))
        // Halvány Tejút ferde sávja.
        for i in 0..<14 {
            let k = Double(i) / 13
            Scenery.puff(context, CGPoint(x: w * (0.38 + 0.66 * k), y: h * (0.46 - 0.44 * k) + h * 0.04 * random(i + 5000)),
                         h * 0.19, h * 0.08, rgb(i % 3 == 0 ? 0xB08CD8 : 0x8FA8E0).opacity(0.1))
        }
    }

    private static func stars(_ context: GraphicsContext, _ w: Double, _ h: Double, _ clock: Double) {
        for i in 0..<220 {
            let c = CGPoint(x: random(i + 5100) * w, y: random(i + 5400) * h * 0.62)
            let bright = random(i + 5700)
            let r = h * (0.001 + 0.0017 * bright * bright)
            let glow = 0.3 + 0.55 * bright + 0.12 * sin(clock * 0.6 + Double(i) * 1.3)
            context.fill(Beach.disc(c, r, r), with: .color(rgb(i % 9 == 0 ? 0xFFE6C0 : 0xE6EEFF).opacity(glow)))
        }
    }

    /// A kelő Föld alja a hegyek mögött marad; nagy és tompa, nem nézhető találandónak.
    private static func earth(_ context: GraphicsContext, _ c: CGPoint, _ r: Double) {
        Scenery.puff(context, c, r * 1.4, r * 1.4, rgb(0x5FA8FF).opacity(0.24))
        let globe = Beach.disc(c, r, r)
        context.fill(globe, with: .color(rgb(0x2F5C96)))
        var inside = context
        inside.clip(to: globe)
        func land(_ points: [(Double, Double)]) {
            var path = Path()
            let p = points.map { CGPoint(x: c.x + $0.0 * r, y: c.y + $0.1 * r) }
            path.move(to: CGPoint(x: (p[0].x + p[p.count - 1].x) / 2, y: (p[0].y + p[p.count - 1].y) / 2))
            for i in p.indices {
                let next = p[(i + 1) % p.count]
                path.addQuadCurve(to: CGPoint(x: (p[i].x + next.x) / 2, y: (p[i].y + next.y) / 2), control: p[i])
            }
            inside.fill(path, with: .color(rgb(0x4F8066)))
        }
        land([(-0.75, -0.45), (-0.35, -0.72), (-0.05, -0.5), (-0.25, -0.28), (-0.1, -0.05), (-0.45, -0.02), (-0.55, -0.25), (-0.9, -0.2)])
        land([(0.2, -0.3), (0.55, -0.42), (0.85, -0.15), (0.6, 0.05), (0.62, 0.45), (0.35, 0.35), (0.38, 0.08), (0.1, -0.05)])
        land([(-0.35, 0.18), (-0.05, 0.3), (-0.18, 0.7), (-0.35, 0.5)])
        for (x, y, rx) in [(-0.3, -0.55, 0.55), (0.35, -0.62, 0.35), (-0.55, 0.05, 0.4), (0.15, 0.18, 0.6), (0.6, -0.2, 0.3)] {
            Scenery.puff(inside, CGPoint(x: c.x + x * r, y: c.y + y * r), rx * r, rx * r * 0.22, .white.opacity(0.75))
        }
        // Éjszakai oldal.
        inside.fill(globe, with: .radialGradient(
            Gradient(stops: [.init(color: .clear, location: 0.5), .init(color: rgb(0x050618).opacity(0.75), location: 1)]),
            center: CGPoint(x: c.x - r * 0.4, y: c.y - r * 0.4), startRadius: 0, endRadius: r * 1.7))
        context.stroke(globe, with: .color(rgb(0x9CD0FF).opacity(0.55)), lineWidth: r * 0.025)
    }

    private static func ridge(_ context: GraphicsContext, _ w: Double, _ h: Double, base: Double, swing: Double, seed: Int, colors: [Int]) {
        let path = Scenery.band(w, bottom: h * 0.78, steps: 90) { x in
            let u = x / h
            let jag = sin(u * 5.3 + Double(seed)) * 0.55 + sin(u * 13 + Double(seed) * 2) * 0.3 + sin(u * 31) * 0.15
            return h * base - abs(jag) * h * swing
        }
        context.fill(path, with: Scenery.vertical(colors, from: h * (base - swing), to: h * 0.73))
    }

    private static func dome(_ context: GraphicsContext, _ c: CGPoint, _ r: Double) {
        Scenery.puff(context, c, r * 1.7, r * 0.6, rgb(0x9FE0FF).opacity(0.22))
        var shell = Path()
        shell.addArc(center: c, radius: r, startAngle: .degrees(180), endAngle: .degrees(360), clockwise: false)
        shell.closeSubpath()
        context.fill(shell, with: .linearGradient(Gradient(colors: [rgb(0xC9D3E6), rgb(0x767E9C), rgb(0x454A66)]),
                                                  startPoint: CGPoint(x: c.x - r * 0.7, y: c.y - r), endPoint: CGPoint(x: c.x + r, y: c.y)))
        var ribs = Path()
        for k in [0.45, 0.82] {
            ribs.move(to: CGPoint(x: c.x, y: c.y - r))
            ribs.addQuadCurve(to: CGPoint(x: c.x - r * k, y: c.y), control: CGPoint(x: c.x - r * k * 1.1, y: c.y - r * 0.8))
            ribs.move(to: CGPoint(x: c.x, y: c.y - r))
            ribs.addQuadCurve(to: CGPoint(x: c.x + r * k, y: c.y), control: CGPoint(x: c.x + r * k * 1.1, y: c.y - r * 0.8))
        }
        context.stroke(ribs, with: .color(rgb(0x343850).opacity(0.6)), lineWidth: r * 0.025)
        for i in -2...2 {
            let window = CGRect(x: c.x + Double(i) * r * 0.3 - r * 0.09, y: c.y - r * 0.3, width: r * 0.18, height: r * 0.15)
            context.fill(Path(roundedRect: window, cornerRadius: r * 0.04), with: .color(rgb(0xFFE29A)))
        }
        context.fill(Path(CGRect(x: c.x - r * 1.05, y: c.y - r * 0.05, width: r * 2.1, height: r * 0.1)), with: .color(rgb(0x3A3E58)))
    }

    private static func base(_ context: GraphicsContext, _ w: Double, _ h: Double) {
        let y = h * 0.69
        // Összekötő folyosó.
        for (from, to) in [(0.085, 0.165), (0.83, 0.905)] {
            context.fill(Path(roundedRect: CGRect(x: w * from, y: y - h * 0.024, width: w * (to - from), height: h * 0.022), cornerRadius: h * 0.01),
                         with: .color(rgb(0x8A90AC)))
        }
        dome(context, CGPoint(x: w * 0.085, y: y), h * 0.085)
        dome(context, CGPoint(x: w * 0.165, y: y), h * 0.048)
        dome(context, CGPoint(x: w * 0.905, y: y), h * 0.098)
        dome(context, CGPoint(x: w * 0.83, y: y), h * 0.044)
        // Antennatorony parabolatányérral.
        let root = CGPoint(x: w * 0.955, y: y), tall = h * 0.24
        var mast = Path()
        for side in [-1.0, 1.0] {
            mast.move(to: CGPoint(x: root.x + side * h * 0.018, y: root.y))
            mast.addLine(to: CGPoint(x: root.x, y: root.y - tall))
        }
        for i in 1..<6 {
            let k = Double(i) / 6, half = h * 0.018 * (1 - k)
            mast.move(to: CGPoint(x: root.x - half, y: root.y - tall * k))
            mast.addLine(to: CGPoint(x: root.x + half, y: root.y - tall * k))
        }
        context.stroke(mast, with: .color(rgb(0x9298B4)), lineWidth: h * 0.0035)
        context.fill(Beach.disc(CGPoint(x: root.x, y: root.y - tall), h * 0.006, h * 0.006), with: .color(rgb(0xFF9C8A)))
        var dish = Path()
        dish.addArc(center: CGPoint(x: w * 0.79, y: y - h * 0.075), radius: h * 0.034, startAngle: .degrees(0), endAngle: .degrees(180), clockwise: false)
        dish.closeSubpath()
        context.fill(Path(CGRect(x: w * 0.79 - h * 0.004, y: y - h * 0.045, width: h * 0.008, height: h * 0.045)), with: .color(rgb(0x767C98)))
        context.fill(dish, with: .color(rgb(0xB4BCD4)))
    }

    private static func track(_ context: GraphicsContext, _ w: Double, _ h: Double) {
        context.fill(Path(CGRect(x: -40, y: h * 0.688, width: w + 80, height: h * 0.06)), with: Scenery.vertical([0x6A697C, 0x7E7D90], from: h * 0.69, to: h * 0.73))
    }

    private static func rover(_ context: GraphicsContext, _ root: CGPoint, _ s: Double, turn: Double) {
        context.fill(Beach.disc(CGPoint(x: root.x, y: root.y + s * 0.42), s * 1.8, s * 0.16), with: .color(.black.opacity(0.35)))
        var arm = Path()
        arm.move(to: CGPoint(x: root.x - s * 0.9, y: root.y - s * 0.6))
        arm.addLine(to: CGPoint(x: root.x - s * 0.9, y: root.y - s * 1.7))
        arm.move(to: CGPoint(x: root.x + s * 0.3, y: root.y - s * 0.7))
        arm.addLine(to: CGPoint(x: root.x + s * 0.3, y: root.y - s * 1.15))
        context.stroke(arm, with: .color(rgb(0xAEB4CC)), lineWidth: s * 0.1)
        context.fill(Beach.disc(CGPoint(x: root.x - s * 0.9, y: root.y - s * 1.75), s * 0.2, s * 0.14), with: .color(rgb(0xD6DCEE)))
        // Napelem.
        let panel = Scenery.polygon([CGPoint(x: root.x - s * 0.35, y: root.y - s * 1.1), CGPoint(x: root.x + s * 1.25, y: root.y - s * 1.35),
                                     CGPoint(x: root.x + s * 1.3, y: root.y - s * 1.17), CGPoint(x: root.x - s * 0.3, y: root.y - s * 0.93)])
        context.fill(panel, with: .color(rgb(0x3F5F9C)))
        context.stroke(panel, with: .color(rgb(0x9DB4E0)), lineWidth: s * 0.05)
        context.fill(Path(roundedRect: CGRect(x: root.x - s * 1.35, y: root.y - s * 0.72, width: s * 2.7, height: s * 0.66), cornerRadius: s * 0.2),
                     with: Scenery.vertical([0xE4E8F4, 0x9298B2], from: root.y - s * 0.72, to: root.y))
        context.fill(Path(CGRect(x: root.x - s * 1.2, y: root.y - s * 0.4, width: s * 2.4, height: s * 0.1)), with: .color(rgb(0xC9955C)))
        for dx in [-1.0, 0.0, 1.0] {
            let c = CGPoint(x: root.x + dx * s, y: root.y)
            context.fill(Beach.disc(c, s * 0.42, s * 0.42), with: .color(rgb(0x26263A)))
            context.fill(Beach.disc(c, s * 0.22, s * 0.22), with: .color(rgb(0xAAB0C8)))
            var spokes = Path()
            for i in 0..<3 {
                let a = turn + Double(i) * .pi / 3
                spokes.move(to: CGPoint(x: c.x - cos(a) * s * 0.34, y: c.y - sin(a) * s * 0.34))
                spokes.addLine(to: CGPoint(x: c.x + cos(a) * s * 0.34, y: c.y + sin(a) * s * 0.34))
            }
            context.stroke(spokes, with: .color(rgb(0x6C708C)), lineWidth: s * 0.06)
        }
    }

    private static func crater(_ context: GraphicsContext, _ c: CGPoint, _ rx: Double) {
        let ry = rx * 0.24
        context.fill(Beach.disc(CGPoint(x: c.x, y: c.y + ry * 0.18), rx * 1.12, ry * 1.2), with: .color(rgb(0xB4B5C4).opacity(0.5)))
        context.fill(Beach.disc(c, rx, ry), with: Scenery.vertical([0x50515F, 0x777888], from: c.y - ry, to: c.y + ry))
    }

    /// Nyugodt, szürke por: a sötét kókusz, a zöld dinnye és a világos lé is elválik rajta.
    private static func ground(_ context: GraphicsContext, _ w: Double, _ h: Double, _ plain: Double, _ floor: Double) {
        func edge(_ x: Double) -> Double { plain + sin(x / h * 6) * h * 0.006 + sin(x / h * 17) * h * 0.003 }
        context.fill(Scenery.band(w, bottom: h + 40, edge), with: Scenery.vertical([0xA3A4B2, 0x8D8E9E, 0x5A5B6C], from: plain, to: h))
        context.stroke(Scenery.band(w, bottom: h + 40, edge), with: .color(rgb(0xD4D6E4).opacity(0.6)), lineWidth: h * 0.003)
        for (x, y, r) in [(0.09, 0.79, 0.07), (0.22, 0.955, 0.1), (0.385, 0.77, 0.035), (0.5, 0.94, 0.055), (0.615, 0.765, 0.03),
                          (0.78, 0.96, 0.085), (0.91, 0.785, 0.06), (0.04, 0.93, 0.04), (0.64, 0.985, 0.04)] {
            crater(context, CGPoint(x: w * x, y: h * y), h * r)
        }
        for i in 0..<230 {
            let y = plain + h * 0.015 + (h - plain) * random(i + 6000)
            context.fill(Beach.disc(CGPoint(x: random(i + 6300) * w, y: y), h * 0.0025, h * 0.0015),
                         with: .color(rgb(i % 2 == 0 ? 0xC8C9D6 : 0x4E4F5E).opacity(0.55)))
        }
    }

    /// Sziklák a két alsó sarokban.
    private static func boulders(_ context: GraphicsContext, _ w: Double, _ h: Double) {
        for (x, y, r) in [(0.015, 0.99, 0.09), (0.075, 1.01, 0.055), (0.98, 0.98, 0.075), (0.93, 1.015, 0.05), (0.13, 0.875, 0.018), (0.87, 0.89, 0.022)] {
            let c = CGPoint(x: w * x, y: h * y), s = h * r
            context.fill(Beach.disc(CGPoint(x: c.x + s * 0.3, y: c.y), s * 1.4, s * 0.28), with: .color(.black.opacity(0.28)))
            let rock = [(-1.1, 0.0), (-0.85, -0.6), (-0.2, -0.95), (0.45, -0.75), (1.05, -0.25), (1.15, 0.05)]
                .map { CGPoint(x: c.x + $0.0 * s, y: c.y + $0.1 * s) }
            context.fill(Scenery.polygon(rock), with: Scenery.vertical([0x8E8FA0, 0x3E3F50], from: c.y - s, to: c.y))
            context.fill(Scenery.polygon([rock[1], rock[2], rock[3], CGPoint(x: c.x - s * 0.1, y: c.y - s * 0.5)]), with: .color(rgb(0xC4C6D6).opacity(0.45)))
        }
    }
}
