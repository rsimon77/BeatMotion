// Az alkalmazás ikonja: csillagos égből szabott, ugró alak szivárványörvény előtt,
// körülötte a három játék jele: buborék, hangjegy és dinnye.
// Használat: swift scripts/make-icon.swift <kimeneti .iconset mappa>
import AppKit

guard CommandLine.arguments.count == 2 else { fatalError("Adj meg egy .iconset mappát.") }
let folder = URL(fileURLWithPath: CommandLine.arguments[1])
try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)

func color(_ hex: UInt32, _ alpha: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: CGFloat(hex >> 16 & 255) / 255, green: CGFloat(hex >> 8 & 255) / 255,
            blue: CGFloat(hex & 255) / 255, alpha: alpha)
}

func gradient(_ colors: [CGColor]) -> CGGradient {
    CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB), colors: colors as CFArray, locations: nil)!
}

func point(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: x, y: y) }

func circle(_ center: CGPoint, _ r: Double) -> CGRect { CGRect(x: center.x - r, y: center.y - r, width: 2 * r, height: 2 * r) }

/// Két különböző sugarú kör közös burka: vékonyodó végtag.
func limb(_ a: CGPoint, _ ra: Double, _ b: CGPoint, _ rb: Double) -> CGPath {
    let angle = atan2(b.y - a.y, b.x - a.x), spread = acos((ra - rb) / hypot(b.x - a.x, b.y - a.y))
    let path = CGMutablePath()
    path.addArc(center: a, radius: ra, startAngle: angle + spread, endAngle: angle - spread, clockwise: false)
    path.addArc(center: b, radius: rb, startAngle: angle - spread, endAngle: angle + spread, clockwise: false)
    path.closeSubpath()
    return path
}

/// Karcsú, teli, ugró alak: a részek egyetlen folttá olvadnak össze.
let figure: CGPath = {
    var parts = [CGPath(ellipseIn: circle(point(494, 716), 72), transform: nil)]
    func chain(_ joints: [(CGPoint, Double)]) {
        for (a, b) in zip(joints, joints.dropFirst()) { parts.append(limb(a.0, a.1, b.0, b.1)) }
    }
    chain([(point(496, 690), 30), (point(502, 590), 34)])
    chain([(point(440, 588), 36), (point(330, 566), 30), (point(262, 668), 25)])
    chain([(point(566, 596), 36), (point(660, 590), 30), (point(690, 690), 25)])
    chain([(point(474, 440), 48), (point(398, 330), 40), (point(268, 286), 30), (point(238, 318), 24)])
    chain([(point(540, 444), 48), (point(646, 374), 40), (point(752, 440), 30), (point(782, 484), 24)])
    let torso = CGMutablePath()
    torso.move(to: point(424, 620))
    torso.addCurve(to: point(584, 626), control1: point(470, 646), control2: point(540, 648))
    torso.addCurve(to: point(588, 440), control1: point(596, 560), control2: point(562, 520))
    torso.addCurve(to: point(426, 440), control1: point(560, 384), control2: point(450, 384))
    torso.addCurve(to: point(424, 620), control1: point(450, 520), control2: point(406, 560))
    torso.closeSubpath()
    parts.append(torso)
    // A belső sarkokat lekerekíti: kövérít, aztán ugyanannyit visszavesz.
    let sharp = parts.dropFirst().reduce(parts[0]) { $0.union($1) }, width = 64.0
    func edge(_ path: CGPath) -> CGPath { path.copy(strokingWithWidth: width, lineCap: .round, lineJoin: .round, miterLimit: 1) }
    let thick = sharp.union(edge(sharp))
    return thick.subtracting(edge(thick))
}()

/// 1024×1024-es koordinátákban rajzol, az origó bal alul van. Kis méretben a részletek elmaradnak.
func draw(_ c: CGContext, small: Bool) {
    let tile = CGRect(x: 100, y: 100, width: 824, height: 824)
    c.addPath(CGPath(roundedRect: tile, cornerWidth: 186, cornerHeight: 186, transform: nil))
    c.clip()

    // Szivárványörvény.
    let center = point(512, 500)
    let colors: [UInt32] = [0xFF3B5C, 0xFF7A1A, 0xFFC61A, 0x8FDB2E, 0x14C98B, 0x12BFE6, 0x2F7BFF, 0x7A45FF, 0xC438F0, 0xFF3FA8]
    func arm(_ turn: Double) -> [CGPoint] {
        (0...40).map { i in
            let r = Double(i) * 16, angle = turn + r / 640 * 1.5
            return point(center.x + r * cos(angle), center.y + r * sin(angle))
        }
    }
    let step = 2 * Double.pi / Double(colors.count)
    for (i, hex) in colors.enumerated() {
        // Kis átfedéssel, hogy ne maradjon rés a karok között.
        for (from, to, shade) in [(0.0, i == colors.count - 1 ? 1.003 : 1.02, color(hex)), (0.5, 1.0, color(0xFFFFFF, 0.16))] {
            let path = CGMutablePath()
            path.addLines(between: arm((Double(i) + from) * step) + arm((Double(i) + to) * step).reversed())
            c.addPath(path)
            c.setFillColor(shade)
            c.fillPath()
        }
    }
    c.drawRadialGradient(gradient([color(0xFFFFFF, 0.85), color(0xFFF6C8, 0.35), color(0xFFFFFF, 0)]),
                         startCenter: center, startRadius: 0, endCenter: center, endRadius: 330, options: [])
    c.drawRadialGradient(gradient([color(0x2A0A5E, 0), color(0x2A0A5E, 0.35)]),
                         startCenter: center, startRadius: 380, endCenter: center, endRadius: 600, options: [.drawsAfterEndLocation])

    if !small {
        bubble(c, point(258, 776), 84)
        c.saveGState()
        c.translateBy(x: 803, y: 800)
        c.scaleBy(x: 0.86, y: 0.86)
        c.translateBy(x: -802, y: -826)
        note(c)
        c.restoreGState()
        melon(c, point(776, 302))
    }

    // Az alak: fehér perem, benne csillagos éjszaka.
    c.saveGState()
    c.setShadow(offset: CGSize(width: 0, height: -10 * c.ctm.a), blur: 26 * c.ctm.a, color: color(0x1B0845, 0.55))
    c.setLineJoin(.round)
    c.setLineWidth(small ? 60 : 36)
    c.setStrokeColor(color(0xFFFFFF))
    c.addPath(figure)
    c.strokePath()
    c.restoreGState()
    c.saveGState()
    c.addPath(figure)
    c.clip()
    c.drawLinearGradient(gradient([color(0x4A1FB8), color(0x24107A), color(0x120842)]),
                         start: point(600, 790), end: point(420, 260), options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
    if !small {
        let stars: [(Double, Double, Double, UInt32)] = [
            (470, 736, 15, 0xFFE27A), (520, 690, 8, 0xFFFFFF), (352, 574, 10, 0x7DF3FF), (276, 642, 8, 0xFFFFFF),
            (470, 580, 11, 0xFFFFFF), (546, 556, 17, 0xFFE27A), (492, 500, 9, 0xFF9BD8), (540, 446, 12, 0x7DF3FF),
            (456, 424, 9, 0xFFFFFF), (640, 596, 9, 0xFF9BD8), (680, 660, 10, 0xFFFFFF), (408, 338, 14, 0xFFE27A),
            (312, 300, 9, 0xFFFFFF), (634, 384, 11, 0xFFFFFF), (736, 432, 10, 0xFFE27A)]
        for (x, y, r, hex) in stars { star(c, point(x, y), r, color(hex)) }
    }
    c.restoreGState()
}

/// Négyágú csillám.
func star(_ c: CGContext, _ p: CGPoint, _ r: Double, _ fill: CGColor) {
    let path = CGMutablePath()
    path.move(to: point(p.x, p.y + r))
    for (x, y) in [(1.0, 0.0), (0, -1), (-1, 0), (0, 1)] { path.addQuadCurve(to: point(p.x + x * r, p.y + y * r), control: p) }
    c.addPath(path)
    c.setFillColor(fill)
    c.fillPath()
    c.fillEllipse(in: circle(p, r * 0.32))
}

func bubble(_ c: CGContext, _ p: CGPoint, _ r: Double) {
    c.saveGState()
    c.addEllipse(in: circle(p, r))
    c.clip()
    c.drawRadialGradient(gradient([color(0xD9FBFF, 0.95), color(0x6FE3FF, 0.95), color(0x3E9BFF), color(0xB44DFF)]),
                         startCenter: p, startRadius: 0, endCenter: p, endRadius: r, options: [])
    c.restoreGState()
    c.setStrokeColor(color(0xFFFFFF))
    c.setLineWidth(9)
    c.strokeEllipse(in: circle(p, r))
    c.setLineCap(.round)
    c.setLineWidth(15)
    c.addArc(center: p, radius: r * 0.66, startAngle: 1.9, endAngle: 2.8, clockwise: false)
    c.strokePath()
}

func note(_ c: CGContext) {
    // Fehér perem, rajta sötét hangjegy.
    for (grow, fill) in [(15.0, color(0xFFFFFF)), (0, color(0x3A169A))] {
        let path = CGMutablePath()
        for x in [738.0, 834] {
            let y = x == 738 ? 716.0 : 740
            path.addEllipse(in: circle(point(0, 0), 1), transform: CGAffineTransform(translationX: x, y: y + 66).rotated(by: 0.35).scaledBy(x: 33 + grow, y: 25 + grow))
            path.addRect(CGRect(x: x + 17 - grow, y: y + 66, width: 14 + 2 * grow, height: 84))
        }
        path.addLines(between: [point(755 - grow, 838 - grow), point(865 + grow, 866 - grow), point(865 + grow, 896 + grow), point(755 - grow, 868 + grow)])
        path.closeSubpath()
        c.addPath(path)
        c.setFillColor(fill)
        c.fillPath()
    }
}

/// Félbevágott dinnye, a vágott lapja balra fel néz.
func melon(_ c: CGContext, _ p: CGPoint) {
    c.saveGState()
    c.translateBy(x: p.x, y: p.y)
    c.rotate(by: 0.5)
    for (r, fill) in [(116.0, color(0xFFFFFF)), (102, color(0x0E8F4F)), (84, color(0xD9F7B0)), (74, color(0xFF2F55))] {
        c.move(to: point(-r, r > 110 ? 14 : 0))
        c.addArc(center: .zero, radius: r, startAngle: .pi, endAngle: 2 * .pi, clockwise: false)
        if r > 110 { c.addLine(to: point(r, 14)) }
        c.closePath()
        c.setFillColor(fill)
        c.fillPath()
    }
    c.setFillColor(color(0x3A0A24))
    for (x, y) in [(-42.0, -20.0), (0, -20), (42, -20), (-21, -46), (21, -46)] {
        c.fillEllipse(in: CGRect(x: x - 5, y: y - 9, width: 10, height: 18))
    }
    c.restoreGState()
}

for (points, scale) in [16, 32, 128, 256, 512].flatMap({ [($0, 1), ($0, 2)] }) {
    let pixels = points * scale
    let context = CGContext(data: nil, width: pixels, height: pixels, bitsPerComponent: 8, bytesPerRow: 0,
                            space: CGColorSpace(name: CGColorSpace.sRGB)!,
                            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    context.scaleBy(x: CGFloat(pixels) / 1024, y: CGFloat(pixels) / 1024)
    draw(context, small: pixels <= 32)
    let png = NSBitmapImageRep(cgImage: context.makeImage()!).representation(using: .png, properties: [:])!
    let name = "icon_\(points)x\(points)\(scale == 2 ? "@2x" : "").png"
    try png.write(to: folder.appending(path: name))
}
