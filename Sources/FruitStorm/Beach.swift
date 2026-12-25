import SwiftUI

/// Trópusi tengerpart alkonyatkor, vihar előtt. Minden a `clock` függvénye; villámlás nincs.
enum Beach {
    /// A távoli derengés teljes ciklusa; lassú, hogy ne legyen villódzás.
    static let glowPeriod = 9.0

    /// - Parameters:
    ///   - floor: a játékosok talpa a képernyőn.
    ///   - mood: 0…2, egyre sötétebb felhők.
    ///   - still: álló pálmák és lassabb víz.
    static func draw(_ context: GraphicsContext, _ size: CGSize, floor: Double, clock: Double, mood: Double, still: Bool) {
        let storm = Scenery.share(mood)
        let w = size.width, h = size.height, horizon = h * 0.57, shore = h * 0.74
        sky(context, w, horizon, storm)
        sun(context, w, h, horizon)
        glow(context, w, h, clock)
        clouds(context, w, h, clock, storm, still)
        island(context, w, horizon)
        sea(context, w, h, horizon, shore, still ? clock * 0.3 : clock)
        sand(context, size, shore, floor, still ? 0 : clock)
        let sway = still ? 0 : clock
        palm(context, root: CGPoint(x: w * 0.035, y: h * 0.86), height: h * 0.62, lean: w * 0.055, sway: sway, seed: 0)
        palm(context, root: CGPoint(x: w * -0.01, y: h * 0.8), height: h * 0.4, lean: w * 0.085, sway: sway, seed: 2)
        palm(context, root: CGPoint(x: w * 0.97, y: h * 0.86), height: h * 0.55, lean: -w * 0.05, sway: sway, seed: 4)
    }

    static func rgb(_ hex: Int) -> Color { FruitArt.rgb(hex) }

    static func disc(_ c: CGPoint, _ rx: Double, _ ry: Double) -> Path {
        Path(ellipseIn: CGRect(x: c.x - rx, y: c.y - ry, width: rx * 2, height: ry * 2))
    }

    static func random(_ k: Int) -> Double {
        let v = sin(Double(k) * 12.9898) * 43758.5453
        return v - v.rounded(.down)
    }

    private static func sky(_ context: GraphicsContext, _ w: Double, _ horizon: Double, _ storm: Double) {
        let top = Color(red: 0.09 - 0.04 * storm, green: 0.06 - 0.02 * storm, blue: 0.24 - 0.08 * storm)
        context.fill(Path(CGRect(x: -40, y: -40, width: w + 80, height: horizon + 40)), with: .linearGradient(
            Gradient(colors: [top, rgb(0x4A2170), rgb(0xA8376F), rgb(0xF0715A), rgb(0xFFB65C)]),
            startPoint: .zero, endPoint: CGPoint(x: 0, y: horizon)))
    }

    private static func sun(_ context: GraphicsContext, _ w: Double, _ h: Double, _ horizon: Double) {
        let c = CGPoint(x: w * 0.6, y: horizon), r = h * 0.11
        context.fill(disc(c, r * 2.6, r * 2.6), with: .radialGradient(
            Gradient(colors: [rgb(0xFFD98A).opacity(0.55), rgb(0xFFD98A).opacity(0)]), center: c, startRadius: r * 0.6, endRadius: r * 2.6))
        context.fill(disc(c, r, r), with: .linearGradient(Gradient(colors: [rgb(0xFFF0B0), rgb(0xFF9C4A)]),
                                                         startPoint: CGPoint(x: 0, y: c.y - r), endPoint: CGPoint(x: 0, y: c.y)))
    }

    /// Lassan derengő fény a viharfelhő mögött.
    private static func glow(_ context: GraphicsContext, _ w: Double, _ h: Double, _ clock: Double) {
        let pulse = 0.5 - 0.5 * cos(clock / glowPeriod * 2 * .pi)
        let c = CGPoint(x: w * 0.2, y: h * 0.27), r = h * 0.3
        context.fill(disc(c, r, r * 0.7), with: .radialGradient(
            Gradient(colors: [rgb(0xC9B8FF).opacity(0.08 + 0.2 * pulse), rgb(0xC9B8FF).opacity(0)]), center: c, startRadius: 0, endRadius: r * 0.8))
    }

    private static func clouds(_ context: GraphicsContext, _ w: Double, _ h: Double, _ clock: Double, _ storm: Double, _ still: Bool) {
        for i in 0..<7 {
            let size = h * (0.11 + 0.07 * random(i + 3)), y = h * (0.04 + 0.27 * random(i + 11))
            let x = cloudCycle(i, CGSize(width: w, height: h)).phase(still ? 0 : clock) * w * 1.4 - w * 0.2
            var cloud = Path()
            for (dx, dy, rx, ry) in [(0.0, 0.0, 1.5, 0.42), (-0.55, -0.2, 0.62, 0.45), (0.2, -0.34, 0.72, 0.55), (0.85, -0.1, 0.6, 0.38)] {
                cloud = cloud.union(disc(CGPoint(x: x + dx * size, y: y + dy * size), rx * size, ry * size))
            }
            context.fill(cloud, with: .linearGradient(
                Gradient(colors: [rgb(0x2B1B4C).opacity(0.55 + 0.35 * storm), rgb(0x7A3570).opacity(0.45 + 0.3 * storm), rgb(0xF08A6A).opacity(0.5)]),
                startPoint: CGPoint(x: 0, y: y - size * 0.85), endPoint: CGPoint(x: 0, y: y + size * 0.45)))
        }
    }

    /// A felhő a kép bal szélén túlról a jobb szélén túlra sodródik.
    static func cloudCycle(_ i: Int, _ size: CGSize) -> Cycle {
        Cycle(offset: random(i + 23), rate: (6 + 6 * random(i + 17)) / (size.width * 1.4))
    }

    private static func island(_ context: GraphicsContext, _ w: Double, _ horizon: Double) {
        var hill = Path()
        hill.move(to: CGPoint(x: w * 0.12, y: horizon + 2))
        hill.addQuadCurve(to: CGPoint(x: w * 0.23, y: horizon + 2), control: CGPoint(x: w * 0.17, y: horizon - w * 0.055))
        hill.addQuadCurve(to: CGPoint(x: w * 0.3, y: horizon + 2), control: CGPoint(x: w * 0.265, y: horizon - w * 0.025))
        context.fill(hill, with: .color(rgb(0x3A1D55)))
    }

    private static func sea(_ context: GraphicsContext, _ w: Double, _ h: Double, _ horizon: Double, _ shore: Double, _ clock: Double) {
        context.fill(Path(CGRect(x: -40, y: horizon, width: w + 80, height: shore - horizon + 40)), with: .linearGradient(
            Gradient(colors: [rgb(0x7A3F7E), rgb(0x1E4F7A), rgb(0x12706F)]),
            startPoint: CGPoint(x: 0, y: horizon), endPoint: CGPoint(x: 0, y: shore)))
        // A lenyugvó nap csíkjai a vízen.
        for i in 0..<12 {
            let k = Double(i) / 12, y = horizon + (shore - horizon) * k + 6
            let half = h * (0.03 + 0.09 * k) * (0.8 + 0.2 * sin(clock * 1.3 + Double(i) * 2))
            var glint = Path()
            glint.move(to: CGPoint(x: w * 0.6 - half, y: y))
            glint.addLine(to: CGPoint(x: w * 0.6 + half, y: y))
            context.stroke(glint, with: .color(rgb(0xFFC070).opacity(0.55 * (1 - k))), style: StrokeStyle(lineWidth: 3 + 3 * k, lineCap: .round))
        }
        for row in 0..<4 {
            let k = Double(row) / 3, y = horizon + (shore - horizon) * (0.18 + 0.7 * k)
            var line = Path()
            for step in 0...80 {
                let x = Double(step) / 80 * w
                let wave = sin(x / h * (14 - 6 * k) + clock * (0.8 + k) + Double(row) * 2) * h * (0.003 + 0.006 * k)
                if step == 0 { line.move(to: CGPoint(x: x, y: y + wave)) } else { line.addLine(to: CGPoint(x: x, y: y + wave)) }
            }
            context.stroke(line, with: .color(.white.opacity(0.16 + 0.12 * k)), lineWidth: 1.5 + 2.5 * k)
        }
    }

    private static func sand(_ context: GraphicsContext, _ size: CGSize, _ shore: Double, _ floor: Double, _ clock: Double) {
        let w = size.width, h = size.height
        func edge(_ offset: Double) -> Path {
            var line = Path()
            for step in 0...60 {
                let x = Double(step) / 60 * (w + 80) - 40
                let p = CGPoint(x: x, y: shore + offset + sin(x / h * 7 + clock * 0.9) * h * 0.008)
                if step == 0 { line.move(to: p) } else { line.addLine(to: p) }
            }
            return line
        }
        var beach = edge(0)
        beach.addLine(to: CGPoint(x: w + 40, y: h + 40))
        beach.addLine(to: CGPoint(x: -40, y: h + 40))
        beach.closeSubpath()
        context.fill(beach, with: .linearGradient(Gradient(colors: [rgb(0x8E5A52), rgb(0xC98F62), rgb(0x9A6248)]),
                                                  startPoint: CGPoint(x: 0, y: shore), endPoint: CGPoint(x: 0, y: h)))
        context.stroke(edge(0), with: .color(.white.opacity(0.75)), lineWidth: h * 0.008)
        context.stroke(edge(h * 0.018), with: .color(.white.opacity(0.3)), lineWidth: h * 0.004)
        for i in 0..<220 {
            let y = shore + h * 0.03 + (h - shore) * random(i + 100)
            context.fill(disc(CGPoint(x: random(i + 400) * w, y: y), h * 0.0022, h * 0.0014),
                         with: .color(rgb(i % 2 == 0 ? 0xFFD9A8 : 0x6E4038).opacity(0.5)))
        }
        // Kagyló és tengeri csillag a homokon, jóval a talpak alatt.
        FruitArt.star(context, CGPoint(x: w * 0.13, y: (floor + h) / 2), h * 0.022, rgb(0xFF7A59))
        FruitArt.star(context, CGPoint(x: w * 0.88, y: h * 0.955), h * 0.015, rgb(0xFFB35C))
    }

    private static func palm(_ context: GraphicsContext, root: CGPoint, height: Double, lean: Double, sway: Double, seed: Int) {
        let bend = sin(sway * 0.9 + Double(seed)) * height * 0.018
        let top = CGPoint(x: root.x + lean + bend, y: root.y - height)
        let control = CGPoint(x: root.x + lean * 0.1, y: root.y - height * 0.55)
        var left: [CGPoint] = [], right: [CGPoint] = []
        for step in 0...16 {
            let t = Double(step) / 16, u = 1 - t
            let x = u * u * root.x + 2 * u * t * control.x + t * t * top.x
            let y = u * u * root.y + 2 * u * t * control.y + t * t * top.y
            let half = height * (0.032 - 0.018 * t) * (step % 2 == 0 ? 1.12 : 0.94)
            left.append(CGPoint(x: x - half, y: y))
            right.append(CGPoint(x: x + half, y: y))
        }
        var trunk = Path()
        trunk.addLines(left + right.reversed())
        trunk.closeSubpath()
        context.fill(trunk, with: .color(rgb(0x2E1630)))
        // Levelek: ívelt, fogazott szélű lombok a koronából.
        for i in 0..<6 {
            let angle = -.pi + Double(i) / 5 * .pi + (random(seed + i) - 0.5) * 0.3
            let wind = sin(sway * 1.3 + Double(seed + i)) * 0.06
            let reach = height * (0.3 + 0.1 * random(seed + i + 9))
            let end = CGPoint(x: top.x + cos(angle + wind) * reach, y: top.y + sin(angle + wind) * reach * 0.6 + reach * 0.45)
            let mid = CGPoint(x: top.x + cos(angle + wind) * reach * 0.6, y: top.y + sin(angle + wind) * reach * 0.75 - reach * 0.12)
            var upper: [CGPoint] = [], lower: [CGPoint] = []
            for step in 0...14 {
                let t = Double(step) / 14, u = 1 - t
                let p = CGPoint(x: u * u * top.x + 2 * u * t * mid.x + t * t * end.x, y: u * u * top.y + 2 * u * t * mid.y + t * t * end.y)
                let width = height * 0.05 * sin(t * .pi)
                upper.append(CGPoint(x: p.x, y: p.y - width * 0.35))
                lower.append(CGPoint(x: p.x, y: p.y + width * (step % 2 == 0 ? 1 : 0.4)))
            }
            var frond = Path()
            frond.addLines(upper + lower.reversed())
            frond.closeSubpath()
            context.fill(frond, with: .color(rgb(i % 2 == 0 ? 0x1F1238 : 0x2A1A40)))
        }
        for (dx, dy) in [(-0.02, 0.02), (0.018, 0.025), (0.0, 0.045)] {
            context.fill(disc(CGPoint(x: top.x + dx * height, y: top.y + dy * height), height * 0.02, height * 0.02), with: .color(rgb(0x241030)))
        }
    }
}
