import SwiftUI

/// Havas hegyek kék esti fényben: csúcsok, fenyők, világító ablakú faházak, sarki fény, gyér hóesés.
enum SnowPeaks {
    static func draw(_ context: GraphicsContext, _ size: CGSize, floor: Double, clock: Double, mood: Double, still: Bool) {
        scenery(context, size, floor: floor, clock: clock, mood: mood, still: still)
        snowfall(context, size.width, size.height, clock, still)
    }

    /// Minden a hóesés nélkül; csökkentett mozgásnál teljesen áll.
    static func scenery(_ context: GraphicsContext, _ size: CGSize, floor: Double, clock: Double, mood: Double, still: Bool) {
        let night = Scenery.share(mood)
        let w = size.width, h = size.height, field = h * 0.73
        let motion = still ? 0 : clock
        sky(context, w, h, night)
        stars(context, w, h, motion)
        aurora(context, w, h, motion, night)
        range(context, w, h, peaks: [(-0.02, 0.4), (0.14, 0.27), (0.31, 0.43), (0.47, 0.33), (0.66, 0.45), (0.8, 0.25), (1.02, 0.4)],
              base: 0.62, rock: [0x3E5590, 0x52699F], cap: 0xAFC2EA)
        range(context, w, h, peaks: [(0.0, 0.55), (0.22, 0.46), (0.4, 0.58), (0.58, 0.49), (0.74, 0.58), (0.92, 0.47), (1.05, 0.55)],
              base: 0.68, rock: [0x2C3F72, 0x435A8E], cap: 0x8EA5D8)
        slope(context, w, h, base: 0.645, color: 0x6E86BC)
        forest(context, w, h, motion)
        slope(context, w, h, base: 0.7, color: 0x8BA0CE)
        cabin(context, CGPoint(x: w * 0.132, y: h * 0.718), h * 0.07, motion, seed: 0)
        cabin(context, CGPoint(x: w * 0.47, y: h * 0.708), h * 0.058, motion, seed: 5)
        cabin(context, CGPoint(x: w * 0.89, y: h * 0.706), h * 0.052, motion, seed: 9)
        ground(context, w, h, field, floor)
        for (i, spot) in [(0.02, 0.875, 0.55), (0.065, 0.79, 0.26), (0.975, 0.865, 0.5), (0.945, 0.785, 0.25)].enumerated() {
            fir(context, CGPoint(x: w * spot.0, y: h * spot.1), h * spot.2, motion, seed: i, dark: 0x122A45, snow: 0xBCCDF0)
        }
    }

    /// Csökkentett mozgásnál a pelyhek harmada marad.
    static func flakeCount(still: Bool) -> Int { still ? 36 : 108 }
    static func flakeCycle(_ i: Int) -> Cycle { Cycle(offset: random(i + 4100), rate: 0.035 + 0.04 * random(i + 4000)) }
    static func smokeCycle(_ i: Int) -> Cycle { Cycle(offset: Double(i) / 6, rate: 0.05) }

    private static func rgb(_ hex: Int) -> Color { Beach.rgb(hex) }
    private static func random(_ k: Int) -> Double { Beach.random(k) }

    private static func sky(_ context: GraphicsContext, _ w: Double, _ h: Double, _ night: Double) {
        context.fill(Path(CGRect(x: -40, y: -40, width: w + 80, height: h * 0.75)),
                     with: Scenery.vertical([0x070F30, 0x142658, 0x2C4C86, 0x6C86B8], from: 0, to: h * 0.62))
        context.fill(Path(CGRect(x: -40, y: -40, width: w + 80, height: h * 0.75)), with: .color(rgb(0x040820).opacity(0.3 * night)))
    }

    private static func stars(_ context: GraphicsContext, _ w: Double, _ h: Double, _ clock: Double) {
        for i in 0..<90 {
            let c = CGPoint(x: random(i + 2000) * w, y: random(i + 2100) * h * 0.42)
            let glow = 0.35 + 0.3 * random(i + 2200) + 0.15 * sin(clock * 0.7 + Double(i))
            context.fill(Beach.disc(c, h * 0.0016, h * 0.0016), with: .color(.white.opacity(glow)))
        }
    }

    /// Lassan hullámzó, halvány fényszalagok: egymásra rajzolt, egyre keskenyebb vonalakból lágy a szélük.
    private static func aurora(_ context: GraphicsContext, _ w: Double, _ h: Double, _ clock: Double, _ night: Double) {
        for (ribbon, color) in [(0, 0x4FF0B4), (1, 0x7C8CFF), (2, 0x3FD8D0)] {
            let y = h * (0.12 + 0.085 * Double(ribbon)), phase = Double(ribbon) * 2.1
            func wave(_ x: Double) -> Double {
                y + sin(x / h * 2.6 + phase + clock * 0.11) * h * 0.055 + sin(x / h * 6 - clock * 0.07 + phase) * h * 0.016
            }
            var line = Path()
            line.addLines((0...60).map { step in
                let x = Double(step) / 60 * (w + 80) - 40
                return CGPoint(x: x, y: wave(x))
            })
            for (width, alpha) in [(0.12, 0.035), (0.085, 0.04), (0.055, 0.045), (0.03, 0.055), (0.008, 0.12)] {
                context.stroke(line, with: .color(rgb(color).opacity(alpha * (1 + 0.35 * night))),
                               style: StrokeStyle(lineWidth: h * width, lineCap: .round, lineJoin: .round))
            }
            // Felfelé nyúló, puha nyalábok.
            for i in 0..<9 {
                let x = (Double(i) + 0.5 + 0.3 * sin(Double(i * 5 + ribbon))) / 9 * w
                let shine = 0.5 + 0.5 * sin(Double(i) * 1.9 + phase * 2 + clock * 0.16)
                Scenery.puff(context, CGPoint(x: x, y: wave(x) - h * 0.05), h * 0.022, h * (0.07 + 0.05 * shine),
                             rgb(color).opacity(0.1 + 0.14 * shine))
            }
        }
    }

    /// Csipkés hegylánc: árnyékos és megvilágított oldal, hósapkával.
    private static func range(_ context: GraphicsContext, _ w: Double, _ h: Double, peaks: [(Double, Double)], base: Double,
                              rock: [Int], cap: Int) {
        var top: [CGPoint] = []
        var summits: [Int] = []
        for (i, peak) in peaks.enumerated() {
            summits.append(top.count)
            top.append(CGPoint(x: w * peak.0, y: h * peak.1))
            guard i + 1 < peaks.count else { continue }
            let next = peaks[i + 1], valley = max(peak.1, next.1) + (base - max(peak.1, next.1)) * 0.45
            let mid = (peak.0 + next.0) / 2
            for (x, y) in [((peak.0 + mid) / 2, (peak.1 + valley) / 2 - 0.012), (mid, valley), ((mid + next.0) / 2, (next.1 + valley) / 2 + 0.01)] {
                top.append(CGPoint(x: w * x, y: h * y))
            }
        }
        let bottom = h * (base + 0.08)
        let body = Scenery.polygon([CGPoint(x: -w * 0.05, y: bottom)] + top + [CGPoint(x: w * 1.05, y: bottom)])
        context.fill(body, with: Scenery.vertical(rock, from: h * 0.25, to: h * base))
        for i in summits {
            let summit = top[i]
            let left = i > 0 ? top[i - 1] : CGPoint(x: summit.x - w * 0.06, y: summit.y + h * 0.08)
            let right = i + 1 < top.count ? top[i + 1] : CGPoint(x: summit.x + w * 0.06, y: summit.y + h * 0.08)
            // Árnyékos jobb oldal.
            context.fill(Scenery.polygon([summit, right, CGPoint(x: right.x - w * 0.01, y: bottom), CGPoint(x: summit.x + w * 0.012, y: bottom)]),
                         with: .color(rgb(0x14224A).opacity(0.28)))
            func between(_ a: CGPoint, _ t: Double) -> CGPoint { CGPoint(x: summit.x + (a.x - summit.x) * t, y: summit.y + (a.y - summit.y) * t) }
            let l = between(left, 0.85), r = between(right, 0.85)
            let snow = Scenery.polygon([summit, r,
                                        CGPoint(x: summit.x + (r.x - summit.x) * 0.55, y: r.y - h * 0.012),
                                        CGPoint(x: summit.x + (r.x - summit.x) * 0.25, y: r.y + h * 0.022),
                                        CGPoint(x: summit.x - w * 0.004, y: max(l.y, r.y) - h * 0.02),
                                        CGPoint(x: summit.x + (l.x - summit.x) * 0.45, y: l.y + h * 0.018),
                                        CGPoint(x: summit.x + (l.x - summit.x) * 0.7, y: l.y - h * 0.012), l])
            context.fill(snow, with: .linearGradient(Gradient(colors: [rgb(cap), rgb(cap).opacity(0.65)]), startPoint: summit,
                                                     endPoint: CGPoint(x: summit.x, y: max(l.y, r.y) + h * 0.02)))
        }
    }

    private static func slope(_ context: GraphicsContext, _ w: Double, _ h: Double, base: Double, color: Int) {
        context.fill(Scenery.band(w, bottom: h * 0.78) { h * base + sin($0 / h * 3.3 + base * 40) * h * 0.016 }, with: .color(rgb(color)))
    }

    /// Havas fenyő: egymásra csúszó, csipkés szintek.
    private static func fir(_ context: GraphicsContext, _ root: CGPoint, _ height: Double, _ clock: Double, seed: Int, dark: Int, snow: Int) {
        context.fill(Path(CGRect(x: root.x - height * 0.025, y: root.y - height * 0.12, width: height * 0.05, height: height * 0.12)),
                     with: .color(rgb(0x1B1F34)))
        for tier in 0..<5 {
            let k = Double(tier) / 5
            let bend = sin(clock * 0.8 + Double(seed) * 1.7) * height * 0.012 * (k + 0.2)
            let y = root.y - height * (0.09 + 0.7 * k), half = height * (0.25 - 0.17 * k)
            let tip = CGPoint(x: root.x + bend, y: y - height * (0.3 - 0.08 * k))
            var points = [tip, CGPoint(x: root.x + half, y: y)]
            for i in 1..<6 {
                points.append(CGPoint(x: root.x + half - half * 2 * Double(i) / 6, y: y + (i % 2 == 0 ? height * 0.012 : -height * 0.028)))
            }
            points.append(CGPoint(x: root.x - half, y: y))
            context.fill(Scenery.polygon(points), with: .color(rgb(dark)))
            var cap = Path()
            cap.move(to: tip)
            cap.addLine(to: CGPoint(x: tip.x - half * 0.72, y: y - height * 0.04))
            cap.addQuadCurve(to: CGPoint(x: tip.x - half * 0.1, y: y - height * 0.11), control: CGPoint(x: tip.x - half * 0.35, y: y - height * 0.045))
            cap.addQuadCurve(to: CGPoint(x: tip.x + half * 0.4, y: y - height * 0.09), control: CGPoint(x: tip.x + half * 0.15, y: y - height * 0.06))
            cap.closeSubpath()
            context.fill(cap, with: .color(rgb(snow).opacity(0.85)))
        }
    }

    private static func forest(_ context: GraphicsContext, _ w: Double, _ h: Double, _ clock: Double) {
        for i in 0..<46 {
            let x = (Double(i) + random(i + 3000)) / 46 * w
            // Középen ritkább, alacsonyabb, hogy ott nyugodt maradjon.
            let edge = abs(x / w - 0.5) * 2
            let height = h * (0.045 + 0.075 * random(i + 3100)) * (0.55 + 0.6 * edge)
            fir(context, CGPoint(x: x, y: h * (0.685 + 0.02 * random(i + 3200))), height, clock * 0.5, seed: i, dark: 0x233B65, snow: 0x93A9D8)
        }
    }

    private static func cabin(_ context: GraphicsContext, _ root: CGPoint, _ s: Double, _ clock: Double, seed: Int) {
        Scenery.puff(context, root, s * 2.6, s * 0.7, rgb(0xFFB860).opacity(0.3))
        // Lassan emelkedő kéményfüst.
        for i in 0..<6 {
            let phase = smokeCycle(i).phase(clock)
            let c = CGPoint(x: root.x + s * 0.6 + sin(phase * 4 + Double(seed)) * s * 0.15 + phase * s * 0.7, y: root.y - s * 1.5 - phase * s * 1.8)
            Scenery.puff(context, c, s * (0.18 + 0.35 * phase), s * (0.14 + 0.25 * phase), rgb(0xC8D4F4).opacity(0.5 * sin(phase * .pi)))
        }
        context.fill(Path(CGRect(x: root.x + s * 0.5, y: root.y - s * 1.5, width: s * 0.22, height: s * 0.55)), with: .color(rgb(0x3A2C38)))
        context.fill(Path(CGRect(x: root.x - s, y: root.y - s * 0.85, width: s * 2, height: s * 0.85)), with: .color(rgb(0x55372F)))
        for i in 1..<5 {
            context.fill(Path(CGRect(x: root.x - s, y: root.y - s * 0.85 + s * 0.17 * Double(i), width: s * 2, height: s * 0.035)),
                         with: .color(rgb(0x39231F)))
        }
        let roof = Scenery.polygon([CGPoint(x: root.x - s * 1.25, y: root.y - s * 0.75), CGPoint(x: root.x, y: root.y - s * 1.55),
                                    CGPoint(x: root.x + s * 1.25, y: root.y - s * 0.75)])
        context.fill(roof, with: .color(rgb(0x6B453A)))
        var snow = Path()
        snow.move(to: CGPoint(x: root.x - s * 1.32, y: root.y - s * 0.78))
        snow.addLine(to: CGPoint(x: root.x, y: root.y - s * 1.65))
        snow.addLine(to: CGPoint(x: root.x + s * 1.32, y: root.y - s * 0.78))
        context.stroke(snow, with: .color(rgb(0xD3DFF8)), style: StrokeStyle(lineWidth: s * 0.2, lineCap: .round, lineJoin: .round))
        for x in [-0.62, 0.34] {
            let window = CGRect(x: root.x + s * x, y: root.y - s * 0.62, width: s * 0.3, height: s * 0.3)
            context.fill(Path(window), with: .color(rgb(0xFFD57A)))
            var bars = Path()
            bars.addRect(window)
            bars.move(to: CGPoint(x: window.midX, y: window.minY))
            bars.addLine(to: CGPoint(x: window.midX, y: window.maxY))
            bars.move(to: CGPoint(x: window.minX, y: window.midY))
            bars.addLine(to: CGPoint(x: window.maxX, y: window.midY))
            context.stroke(bars, with: .color(rgb(0x3A231C)), lineWidth: s * 0.045)
        }
        context.fill(Path(roundedRect: CGRect(x: root.x - s * 0.16, y: root.y - s * 0.55, width: s * 0.32, height: s * 0.55), cornerRadius: s * 0.04),
                     with: .color(rgb(0x2C1B1C)))
    }

    /// Kékes hómező: nem vakítóan fehér, így a világos lé és a kókusz is elválik rajta.
    private static func ground(_ context: GraphicsContext, _ w: Double, _ h: Double, _ field: Double, _ floor: Double) {
        func edge(_ x: Double) -> Double { field + sin(x / h * 4.5) * h * 0.009 + sin(x / h * 11) * h * 0.003 }
        context.fill(Scenery.band(w, bottom: h + 40, edge), with: Scenery.vertical([0xA9BCE4, 0x8CA2D2, 0x5E74AC], from: field, to: h))
        context.stroke(Scenery.band(w, bottom: h + 40, edge), with: .color(rgb(0xDCE6FF).opacity(0.7)), lineWidth: h * 0.004)
        // Lágy buckák árnyéka.
        for i in 0..<9 {
            let c = CGPoint(x: random(i + 3300) * w, y: field + h * 0.04 + (h - field) * random(i + 3400))
            Scenery.puff(context, c, h * (0.12 + 0.12 * random(i + 3500)), h * 0.022, rgb(i % 2 == 0 ? 0x40569A : 0xD4E0FF).opacity(0.35))
        }
        // A faházak fénye a havon.
        for x in [0.132, 0.47, 0.89] {
            Scenery.puff(context, CGPoint(x: w * x, y: field + h * 0.02), h * 0.13, h * 0.03, rgb(0xFFC478).opacity(0.3))
        }
        for i in 0..<150 {
            let y = field + h * 0.015 + (h - field) * random(i + 3600)
            context.fill(Beach.disc(CGPoint(x: random(i + 3700) * w, y: y), h * 0.0017, h * 0.0012), with: .color(.white.opacity(0.55)))
        }
    }

    /// Gyér hóesés; minden pehely a képen kívülről indul és oda érkezik.
    private static func snowfall(_ context: GraphicsContext, _ w: Double, _ h: Double, _ clock: Double, _ still: Bool) {
        let time = still ? clock * 0.4 : clock
        for i in 0..<flakeCount(still: still) {
            let near = random(i + 4000)
            let phase = flakeCycle(i).phase(time)
            let x = random(i + 4200) * w + sin(time * 0.8 + Double(i)) * h * 0.018
            let r = h * (0.0016 + 0.0028 * near)
            context.fill(Beach.disc(CGPoint(x: x, y: phase * (h + 40) - 20), r, r), with: .color(.white.opacity(0.4 + 0.4 * near)))
        }
    }
}
