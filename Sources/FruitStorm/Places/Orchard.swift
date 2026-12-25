import SwiftUI

/// Gyümölcsöskert derűs délelőtt: dombok, fasorok, lassan forgó szélmalom, kerítés.
enum Orchard {
    static func draw(_ context: GraphicsContext, _ size: CGSize, floor: Double, clock: Double, mood: Double, still: Bool) {
        let late = Scenery.share(mood)
        let w = size.width, h = size.height, meadow = h * 0.735
        let motion = still ? 0 : clock
        sky(context, w, h, late)
        clouds(context, w, h, motion, late)
        hill(context, w, h, base: 0.53, swing: 0.045, rate: 2.6, shift: 0.4, colors: [0xA9CDBB, 0x97BFA8])
        hill(context, w, h, base: 0.6, swing: 0.04, rate: 3.7, shift: 2.3, colors: [0xB4D48C, 0x8FB870])
        windmill(context, w, h, motion)
        rows(context, w, h)
        hill(context, w, h, base: 0.665, swing: 0.012, rate: 5, shift: 1, colors: [0x9CC46C, 0x7BA654])
        for (i, spot) in [(0.2, 0.13), (0.335, 0.085), (0.665, 0.08), (0.815, 0.135)].enumerated() {
            tree(context, CGPoint(x: w * spot.0, y: h * 0.71), h * spot.1 * 1.35, motion, seed: i + 3, shades: [0x5E8F52, 0x73A45C, 0x8BB96A])
        }
        fence(context, w, h, meadow)
        ground(context, w, h, meadow, floor)
        tree(context, CGPoint(x: w * 0.035, y: h * 0.87), h * 0.56, motion, seed: 0, shades: [0x3F7040, 0x558A49, 0x74A656])
        tree(context, CGPoint(x: w * 0.97, y: h * 0.86), h * 0.5, motion, seed: 1, shades: [0x3F7040, 0x558A49, 0x74A656])
    }

    private static func rgb(_ hex: Int) -> Color { Beach.rgb(hex) }
    private static func random(_ k: Int) -> Double { Beach.random(k) }

    private static func sky(_ context: GraphicsContext, _ w: Double, _ h: Double, _ late: Double) {
        context.fill(Path(CGRect(x: -40, y: -40, width: w + 80, height: h * 0.75)),
                     with: Scenery.vertical([0x3F8FE0, 0x7FBDF0, 0xC8E6F6, 0xFFF3D6], from: 0, to: h * 0.6))
        context.fill(Path(CGRect(x: -40, y: -40, width: w + 80, height: h * 0.75)), with: .color(rgb(0xE8A860).opacity(0.1 * late)))
        // Kicsi, lágy szélű nap a sarokban, a gyümölcsök sávján kívül.
        let sun = CGPoint(x: w * 0.055, y: h * 0.085)
        Scenery.puff(context, sun, h * 0.26, h * 0.26, rgb(0xFFF2B8).opacity(0.65))
        context.fill(Beach.disc(sun, h * 0.045, h * 0.045), with: .radialGradient(
            Gradient(stops: [.init(color: rgb(0xFFF8DA), location: 0.45), .init(color: rgb(0xFFF8DA).opacity(0), location: 1)]),
            center: sun, startRadius: 0, endRadius: h * 0.045))
    }

    static func cloudCycle(_ i: Int) -> Cycle {
        Cycle(offset: Double(i) / 5 + 0.08 * random(i + 9), rate: 0.003 + 0.002 * random(i + 14))
    }

    private static func clouds(_ context: GraphicsContext, _ w: Double, _ h: Double, _ clock: Double, _ late: Double) {
        for i in 0..<5 {
            let size = h * (0.06 + 0.035 * random(i + 5)), y = h * (0.08 + 0.3 * random(i + 61))
            let x = cloudCycle(i).phase(clock) * w * 1.5 - w * 0.25
            var cloud = Path()
            for (dx, dy, rx, ry) in [(0.0, 0.0, 1.7, 0.5), (-0.7, -0.25, 0.7, 0.55), (0.1, -0.5, 0.85, 0.75), (0.85, -0.2, 0.65, 0.5)] {
                cloud.addPath(Beach.disc(CGPoint(x: x + dx * size, y: y + dy * size), rx * size, ry * size))
            }
            var soft = context
            soft.opacity = 0.75 + 0.15 * late
            soft.drawLayer { layer in
                layer.fill(cloud, with: Scenery.vertical([0xFFFFFF, 0xFDFDFF, 0xC9DDF2], from: y - size * 1.2, to: y + size * 0.5))
            }
        }
    }

    private static func hill(_ context: GraphicsContext, _ w: Double, _ h: Double, base: Double, swing: Double,
                             rate: Double, shift: Double, colors: [Int]) {
        let path = Scenery.band(w, bottom: h * 0.78) { h * base + sin($0 / h * rate + shift) * h * swing + sin($0 / h * rate * 2.3) * h * swing * 0.3 }
        context.fill(path, with: Scenery.vertical(colors, from: h * (base - swing), to: h * 0.74))
    }

    /// Apró fasorok a középső dombon.
    private static func rows(_ context: GraphicsContext, _ w: Double, _ h: Double) {
        for row in 0..<3 {
            let y = h * (0.625 + 0.022 * Double(row)), r = h * (0.011 + 0.003 * Double(row))
            for i in 0..<Int(w / (r * 3.6)) {
                let x = Double(i) * r * 3.6 + Double(row) * r * 1.7 + random(i + row * 80) * r
                context.fill(Path(CGRect(x: x - r * 0.12, y: y, width: r * 0.24, height: r * 1.1)), with: .color(rgb(0x7A6A4C).opacity(0.7)))
                context.fill(Beach.disc(CGPoint(x: x, y: y - r * 0.3), r, r * 0.9), with: .color(rgb(row == 1 ? 0x689A5A : 0x76A862)))
            }
        }
    }

    private static func windmill(_ context: GraphicsContext, _ w: Double, _ h: Double, _ clock: Double) {
        let base = CGPoint(x: w * 0.49, y: h * 0.63), height = h * 0.2
        let hub = CGPoint(x: base.x, y: base.y - height)
        let tower = Scenery.polygon([CGPoint(x: base.x - h * 0.038, y: base.y), CGPoint(x: base.x - h * 0.022, y: hub.y),
                                     CGPoint(x: base.x + h * 0.022, y: hub.y), CGPoint(x: base.x + h * 0.038, y: base.y)])
        context.fill(tower, with: .linearGradient(Gradient(colors: [rgb(0xF4EBDD), rgb(0xC3B4A6)]),
                                                  startPoint: CGPoint(x: base.x - h * 0.03, y: 0), endPoint: CGPoint(x: base.x + h * 0.038, y: 0)))
        context.fill(Scenery.polygon([CGPoint(x: hub.x - h * 0.03, y: hub.y + h * 0.004), CGPoint(x: hub.x, y: hub.y - h * 0.036),
                                      CGPoint(x: hub.x + h * 0.03, y: hub.y + h * 0.004)]), with: .color(rgb(0x8C6A66)))
        context.fill(Path(roundedRect: CGRect(x: base.x - h * 0.009, y: base.y - h * 0.045, width: h * 0.018, height: h * 0.045),
                          cornerRadius: h * 0.008), with: .color(rgb(0x7A5A48)))
        context.fill(Path(CGRect(x: base.x - h * 0.007, y: base.y - h * 0.115, width: h * 0.014, height: h * 0.018)), with: .color(rgb(0x6B7C94)))
        // Négy rácsos lapát, egy fordulat bő fél perc.
        for i in 0..<4 {
            var blade = context
            blade.translateBy(x: hub.x, y: hub.y)
            blade.rotate(by: .radians(clock * 0.2 + Double(i) * .pi / 2 + 0.4))
            let length = h * 0.135, wide = h * 0.03
            blade.fill(Path(CGRect(x: h * 0.025, y: 0, width: length - h * 0.025, height: wide)), with: .color(rgb(0xFBF6EC).opacity(0.9)))
            var frame = Path()
            frame.addRect(CGRect(x: h * 0.025, y: 0, width: length - h * 0.025, height: wide))
            for k in 1...4 {
                let x = h * 0.025 + (length - h * 0.025) * Double(k) / 5
                frame.move(to: CGPoint(x: x, y: 0))
                frame.addLine(to: CGPoint(x: x, y: wide))
            }
            frame.move(to: .zero)
            frame.addLine(to: CGPoint(x: length, y: 0))
            blade.stroke(frame, with: .color(rgb(0x8C6F5C)), lineWidth: h * 0.003)
        }
        context.fill(Beach.disc(hub, h * 0.009, h * 0.009), with: .color(rgb(0x6E5248)))
    }

    /// Gyümölcsfa: törzs, ágak, dús lomb; a termés csak apró, tompa pötty.
    private static func tree(_ context: GraphicsContext, _ root: CGPoint, _ height: Double, _ clock: Double, seed: Int, shades: [Int]) {
        let crown = CGPoint(x: root.x, y: root.y - height * 0.7)
        context.fill(Beach.disc(root, height * 0.22, height * 0.025), with: .color(rgb(0x3F5A2C).opacity(0.3)))
        var trunk = Path()
        trunk.move(to: CGPoint(x: root.x - height * 0.075, y: root.y))
        trunk.addQuadCurve(to: CGPoint(x: crown.x - height * 0.03, y: crown.y), control: CGPoint(x: root.x - height * 0.025, y: root.y - height * 0.2))
        trunk.addLine(to: CGPoint(x: crown.x + height * 0.03, y: crown.y))
        trunk.addQuadCurve(to: CGPoint(x: root.x + height * 0.075, y: root.y), control: CGPoint(x: root.x + height * 0.025, y: root.y - height * 0.2))
        trunk.closeSubpath()
        context.fill(trunk, with: .color(rgb(0x715039)))
        for side in [-1.0, 1.0] {
            var branch = Path()
            branch.move(to: CGPoint(x: root.x, y: root.y - height * 0.35))
            branch.addQuadCurve(to: CGPoint(x: root.x + side * height * 0.2, y: crown.y), control: CGPoint(x: root.x + side * height * 0.04, y: root.y - height * 0.52))
            context.stroke(branch, with: .color(rgb(0x715039)), style: StrokeStyle(lineWidth: height * 0.032, lineCap: .round))
        }
        // A lomb három rétege: hátul sötét, elöl és felül világos.
        for (layer, shade) in shades.enumerated() {
            let breeze = sin(clock * 0.8 + Double(seed * 3 + layer)) * height * 0.008
            let spread = 1 - 0.22 * Double(layer), lift = Double(layer) * height * 0.035
            var leaves = Path()
            for i in 0..<9 {
                let a = Double(i) / 9 * 2 * .pi + Double(layer), r = height * (0.11 + 0.04 * random(seed * 40 + layer * 10 + i)) * spread
                leaves.addPath(Beach.disc(CGPoint(x: crown.x + cos(a) * height * 0.19 * spread + breeze - lift * 0.4,
                                                  y: crown.y + sin(a) * height * 0.15 * spread - lift), r, r * 0.92))
            }
            leaves.addPath(Beach.disc(CGPoint(x: crown.x + breeze, y: crown.y - lift), height * 0.19 * spread, height * 0.16 * spread))
            context.fill(leaves, with: .color(rgb(shade)))
        }
        let breeze = sin(clock * 0.8 + Double(seed * 3 + 2)) * height * 0.008
        for i in 0..<34 {
            let a = random(seed * 100 + i) * 2 * .pi, d = sqrt(random(seed * 100 + i + 50))
            let p = CGPoint(x: crown.x + cos(a) * d * height * 0.26 + breeze, y: crown.y + sin(a) * d * height * 0.2 - height * 0.02)
            Scenery.leaf(context, p, CGPoint(x: p.x + height * 0.026 * cos(a), y: p.y + height * 0.018), height * 0.009, rgb(0xA6CC7A).opacity(0.7))
        }
        for i in 0..<11 {
            let a = random(seed * 100 + i + 200) * 2 * .pi, d = sqrt(random(seed * 100 + i + 260))
            let p = CGPoint(x: crown.x + cos(a) * d * height * 0.24 + breeze, y: crown.y + sin(a) * d * height * 0.17)
            context.fill(Beach.disc(p, height * 0.011, height * 0.011), with: .color(rgb(0xA8705C).opacity(0.8)))
        }
    }

    private static func fence(_ context: GraphicsContext, _ w: Double, _ h: Double, _ meadow: Double) {
        let step = h * 0.055, top = meadow - h * 0.06
        for rail in [0.018, 0.042] {
            context.fill(Path(CGRect(x: -40, y: top + h * rail, width: w + 80, height: h * 0.009)), with: .color(rgb(0xC9A87C)))
        }
        for i in 0...Int(w / step) {
            let x = Double(i) * step, half = h * 0.008
            let post = Scenery.polygon([CGPoint(x: x - half, y: meadow + h * 0.008), CGPoint(x: x - half, y: top + half),
                                        CGPoint(x: x, y: top - half * 0.4), CGPoint(x: x + half, y: top + half),
                                        CGPoint(x: x + half, y: meadow + h * 0.008)])
            context.fill(post, with: .color(rgb(0xE6D0A8)))
            context.fill(Path(CGRect(x: x + half * 0.3, y: top + half, width: half * 0.7, height: meadow - top)), with: .color(rgb(0xB8966C)))
        }
    }

    /// Lenyírt, szalmaszínű rét: világos és nyugodt, hogy a dinnye és a kókusz elváljon.
    private static func ground(_ context: GraphicsContext, _ w: Double, _ h: Double, _ meadow: Double, _ floor: Double) {
        func edge(_ x: Double) -> Double { meadow + sin(x / h * 11) * h * 0.004 }
        context.fill(Scenery.band(w, bottom: h + 40, edge), with: Scenery.vertical([0xC9CE7C, 0xD8C883, 0xB29C5E], from: meadow, to: h))
        // Fűcsomók a kerítés tövében.
        for i in 0..<130 {
            let x = (Double(i) + random(i + 30)) / 130 * w, y = meadow + h * 0.012 * random(i + 31)
            var blades = Path()
            for k in -1...1 {
                blades.move(to: CGPoint(x: x + Double(k) * h * 0.003, y: y + h * 0.006))
                blades.addLine(to: CGPoint(x: x + Double(k) * h * 0.009, y: y - h * 0.012 - h * 0.006 * random(i + k + 40)))
            }
            context.stroke(blades, with: .color(rgb(i % 2 == 0 ? 0x6F9844 : 0x8FB255)), style: StrokeStyle(lineWidth: h * 0.003, lineCap: .round))
        }
        // Kaszálás sávjai.
        for i in 0..<4 {
            let y = meadow + (h - meadow) * (0.18 + 0.22 * Double(i))
            context.fill(Scenery.band(w, bottom: y + h * 0.022) { y + sin($0 / h * 3 + Double(i)) * h * 0.006 }, with: .color(rgb(0xF2E3A0).opacity(0.18)))
        }
        for i in 0..<170 {
            let y = meadow + h * 0.025 + (h - meadow) * random(i + 500), x = random(i + 600) * w
            var blade = Path()
            blade.move(to: CGPoint(x: x, y: y))
            blade.addLine(to: CGPoint(x: x + h * 0.005 * (random(i + 700) - 0.5), y: y - h * 0.008))
            context.stroke(blade, with: .color(rgb(i % 2 == 0 ? 0x8A8238 : 0xEFE4A6).opacity(0.6)), lineWidth: h * 0.0022)
        }
        // Margaréták, jóval a talpak alatt és a széleken.
        for i in 0..<16 {
            let x = w * (i % 2 == 0 ? 0.03 + 0.22 * random(i + 800) : 0.75 + 0.22 * random(i + 800))
            let c = CGPoint(x: x, y: floor + h * 0.022 + (h - floor - h * 0.035) * random(i + 820))
            for k in 0..<5 {
                let a = Double(k) / 5 * 2 * .pi
                context.fill(Beach.disc(CGPoint(x: c.x + cos(a) * h * 0.006, y: c.y + sin(a) * h * 0.004), h * 0.004, h * 0.003), with: .color(rgb(0xFFFDF0)))
            }
            context.fill(Beach.disc(c, h * 0.0033, h * 0.0025), with: .color(rgb(0xE0B640)))
        }
    }
}
