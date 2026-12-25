import FruitCore
import SwiftUI

/// A gyümölcsök saját rajzai. Minden rajz a helyi origó köré készül, 100 egységes sugárral.
package enum FruitArt {
    /// Az egész gyümölcs `radius` képpont sugárral.
    package static func whole(_ context: GraphicsContext, _ kind: FruitKind, radius: Double, angle: Double = 0) {
        var context = context
        context.rotate(by: .radians(angle))
        context.scaleBy(x: radius / 100, y: radius / 100)
        skin(context, kind)
    }

    /// Félbevágott gyümölcs: `side` −1 a bal, 1 a jobb fél, a vágás a helyi függőleges tengely.
    package static func half(_ context: GraphicsContext, _ kind: FruitKind, radius: Double, angle: Double = 0, side: Double) {
        var context = context
        context.rotate(by: .radians(angle))
        context.scaleBy(x: radius / 100, y: radius / 100)
        var part = context
        part.clip(to: Path(CGRect(x: side < 0 ? -250 : 0, y: -250, width: 250, height: 500)))
        skin(part, kind)
        cut(context, kind)
    }

    /// A lé és a folt színe.
    static func juice(_ kind: FruitKind) -> Color {
        switch kind {
        case .apple: rgb(0xFFE9A0)
        case .orange: rgb(0xFFA114)
        case .mango: rgb(0xFFC21E)
        case .pineapple: rgb(0xFFE23C)
        case .kiwi: rgb(0x9BE22D)
        case .melon, .giant: rgb(0xFF3B55)
        case .coconut: rgb(0xF4FBFF)
        case .cactus: rgb(0x7BD44A)
        }
    }

    static func rgb(_ hex: Int) -> Color {
        Color(red: Double(hex >> 16 & 255) / 255, green: Double(hex >> 8 & 255) / 255, blue: Double(hex & 255) / 255)
    }

    private static let ink = rgb(0x1A0A22)

    private static func oval(_ x: Double, _ y: Double, _ rx: Double, _ ry: Double) -> Path {
        Path(ellipseIn: CGRect(x: x - rx, y: y - ry, width: rx * 2, height: ry * 2))
    }

    /// Fentről-balról megvilágított, gömbölyű test sötét körvonallal.
    private static func ball(_ context: GraphicsContext, _ path: Path, _ light: Int, _ mid: Int, _ dark: Int) {
        context.stroke(path, with: .color(ink), lineWidth: 14)
        context.fill(path, with: .radialGradient(Gradient(colors: [rgb(light), rgb(mid), rgb(dark)]),
                                                 center: CGPoint(x: -35, y: -40), startRadius: 0, endRadius: 170))
    }

    private static func shine(_ context: GraphicsContext, _ x: Double, _ y: Double, _ size: Double) {
        var context = context
        context.translateBy(x: x, y: y)
        context.rotate(by: .degrees(-40))
        context.fill(oval(0, 0, size, size * 0.55), with: .color(.white.opacity(0.75)))
        context.fill(oval(size * 1.5, 0, size * 0.22, size * 0.22), with: .color(.white.opacity(0.7)))
    }

    private static func leaf(_ context: GraphicsContext, from: CGPoint, to: CGPoint, width: Double, _ color: Int = 0x3FA52B) {
        let dx = to.x - from.x, dy = to.y - from.y, length = max(1, hypot(dx, dy))
        let nx = -dy / length * width, ny = dx / length * width, mid = CGPoint(x: (from.x + to.x) / 2, y: (from.y + to.y) / 2)
        var path = Path()
        path.move(to: from)
        path.addQuadCurve(to: to, control: CGPoint(x: mid.x + nx, y: mid.y + ny))
        path.addQuadCurve(to: from, control: CGPoint(x: mid.x - nx, y: mid.y - ny))
        context.stroke(path, with: .color(ink), lineWidth: 9)
        context.fill(path, with: .color(rgb(color)))
        var vein = Path()
        vein.move(to: from)
        vein.addLine(to: CGPoint(x: from.x + dx * 0.85, y: from.y + dy * 0.85))
        context.stroke(vein, with: .color(.white.opacity(0.4)), lineWidth: 3)
    }

    // MARK: Egész gyümölcs

    private static func skin(_ context: GraphicsContext, _ kind: FruitKind) {
        switch kind {
        case .apple: apple(context)
        case .orange: orange(context)
        case .mango: mango(context)
        case .pineapple: pineapple(context)
        case .kiwi: kiwi(context)
        case .melon: watermelon(context)
        case .coconut: coconut(context)
        case .cactus: cactus(context)
        case .giant: giant(context)
        }
    }

    private static var appleShape: Path {
        var p = Path()
        p.move(to: CGPoint(x: 0, y: -62))
        p.addCurve(to: CGPoint(x: 96, y: -20), control1: CGPoint(x: 40, y: -100), control2: CGPoint(x: 98, y: -78))
        p.addCurve(to: CGPoint(x: 30, y: 96), control1: CGPoint(x: 94, y: 44), control2: CGPoint(x: 64, y: 100))
        p.addQuadCurve(to: CGPoint(x: -30, y: 96), control: CGPoint(x: 0, y: 84))
        p.addCurve(to: CGPoint(x: -96, y: -20), control1: CGPoint(x: -64, y: 100), control2: CGPoint(x: -94, y: 44))
        p.addCurve(to: CGPoint(x: 0, y: -62), control1: CGPoint(x: -98, y: -78), control2: CGPoint(x: -40, y: -100))
        p.closeSubpath()
        return p
    }

    private static func apple(_ context: GraphicsContext) {
        ball(context, appleShape, 0xFF8A70, 0xE5142B, 0x8E0620)
        var stem = Path()
        stem.move(to: CGPoint(x: 0, y: -62))
        stem.addQuadCurve(to: CGPoint(x: 14, y: -118), control: CGPoint(x: -2, y: -100))
        context.stroke(stem, with: .color(ink), style: StrokeStyle(lineWidth: 20, lineCap: .round))
        context.stroke(stem, with: .color(rgb(0x7A4A22)), style: StrokeStyle(lineWidth: 11, lineCap: .round))
        leaf(context, from: CGPoint(x: 6, y: -88), to: CGPoint(x: 78, y: -112), width: 36)
        shine(context, -48, -40, 22)
    }

    private static func orange(_ context: GraphicsContext) {
        ball(context, oval(0, 0, 97, 95), 0xFFD36A, 0xFF8C00, 0xC25200)
        for i in 0..<60 {
            let a = Double(i) * 2.4, d = 88 * (Double(i) / 60).squareRoot()
            context.fill(oval(cos(a) * d, sin(a) * d, 3, 3), with: .color(rgb(0xB24C00).opacity(0.45)))
        }
        context.fill(oval(6, -84, 11, 6), with: .color(rgb(0x5D7A1E)))
        leaf(context, from: CGPoint(x: 6, y: -88), to: CGPoint(x: 72, y: -104), width: 32, 0x2F8F2A)
        shine(context, -44, -44, 24)
    }

    private static var mangoShape: Path {
        var p = Path()
        p.move(to: CGPoint(x: 30, y: -86))
        p.addCurve(to: CGPoint(x: 96, y: 6), control1: CGPoint(x: 74, y: -84), control2: CGPoint(x: 100, y: -40))
        p.addCurve(to: CGPoint(x: -54, y: 88), control1: CGPoint(x: 90, y: 80), control2: CGPoint(x: 8, y: 108))
        p.addCurve(to: CGPoint(x: -92, y: 46), control1: CGPoint(x: -74, y: 82), control2: CGPoint(x: -104, y: 70))
        p.addCurve(to: CGPoint(x: 30, y: -86), control1: CGPoint(x: -70, y: -4), control2: CGPoint(x: -46, y: -88))
        p.closeSubpath()
        return p
    }

    private static func mango(_ context: GraphicsContext) {
        context.stroke(mangoShape, with: .color(ink), lineWidth: 14)
        context.fill(mangoShape, with: .linearGradient(
            Gradient(colors: [rgb(0xE8243C), rgb(0xFF7A1F), rgb(0xFFC928), rgb(0x8FBF2A)]),
            startPoint: CGPoint(x: 70, y: -80), endPoint: CGPoint(x: -70, y: 90)))
        var stem = Path()
        stem.move(to: CGPoint(x: 32, y: -84))
        stem.addLine(to: CGPoint(x: 38, y: -108))
        context.stroke(stem, with: .color(rgb(0x6B4A1E)), style: StrokeStyle(lineWidth: 12, lineCap: .round))
        leaf(context, from: CGPoint(x: 36, y: -96), to: CGPoint(x: -50, y: -108), width: 34, 0x2F8F2A)
        shine(context, -10, -50, 24)
    }

    private static func pineapple(_ context: GraphicsContext) {
        for (x, y, w) in [(-64.0, -108.0, 22.0), (64, -108, 22), (-38, -138, 22), (38, -138, 22), (0, -156, 24)] {
            leaf(context, from: CGPoint(x: x * 0.2, y: -50), to: CGPoint(x: x, y: y), width: w, x == 0 ? 0x3DAA3A : 0x2B8A34)
        }
        let body = oval(0, 20, 70, 90)
        ball(context, body, 0xFFE866, 0xF2AE12, 0xA8620A)
        var inside = context
        inside.clip(to: body)
        var net = Path()
        for i in -5...5 {
            let x = Double(i) * 36
            net.move(to: CGPoint(x: x - 90, y: -80))
            net.addLine(to: CGPoint(x: x + 90, y: 120))
            net.move(to: CGPoint(x: x + 90, y: -80))
            net.addLine(to: CGPoint(x: x - 90, y: 120))
        }
        inside.stroke(net, with: .color(rgb(0x8A4B06).opacity(0.85)), lineWidth: 6)
        for row in -4...5 {
            for column in -3...3 {
                let x = Double(column) * 36 + (row % 2 == 0 ? 0 : 18), y = 20 + Double(row) * 20
                inside.fill(oval(x, y, 4, 4), with: .color(rgb(0x5C3304)))
            }
        }
        shine(context, -34, -28, 18)
    }

    /// Vastag kiwiszelet: barna héj, zöld hús, magkoszorú; messziről is egyből kiwi.
    private static func kiwi(_ context: GraphicsContext) {
        context.stroke(oval(0, 0, 96, 92), with: .color(ink), lineWidth: 14)
        context.fill(oval(0, 0, 96, 92), with: .color(rgb(0x8B5E2B)))
        for i in 0..<44 {
            let a = Double(i) / 44 * 2 * .pi
            var hair = Path()
            hair.move(to: CGPoint(x: cos(a) * 92, y: sin(a) * 88))
            hair.addLine(to: CGPoint(x: cos(a + 0.05) * 106, y: sin(a + 0.05) * 102))
            context.stroke(hair, with: .color(rgb(0x6A4420)), lineWidth: 5)
        }
        kiwiFlesh(context, rx: 82, ry: 78)
    }

    private static func kiwiFlesh(_ context: GraphicsContext, rx: Double, ry: Double) {
        context.fill(oval(0, 0, rx, ry), with: .radialGradient(Gradient(colors: [rgb(0xE9F9A0), rgb(0x8FD11F), rgb(0x55900F)]),
                                                               center: .zero, startRadius: 0, endRadius: ry))
        context.fill(oval(0, 0, rx * 0.26, ry * 0.3), with: .color(rgb(0xF7FBDD)))
        for i in 0..<22 {
            let a = Double(i) / 22 * 2 * .pi
            var ray = Path()
            ray.move(to: CGPoint(x: cos(a) * rx * 0.28, y: sin(a) * ry * 0.32))
            ray.addLine(to: CGPoint(x: cos(a) * rx * 0.68, y: sin(a) * ry * 0.68))
            context.stroke(ray, with: .color(rgb(0xE6F7A8).opacity(0.8)), lineWidth: 4)
            let d = i % 2 == 0 ? 0.52 : 0.42
            context.fill(oval(cos(a + 0.14) * rx * d, sin(a + 0.14) * ry * d, 5, 6), with: .color(ink))
        }
    }

    private static func watermelon(_ context: GraphicsContext) {
        let body = oval(0, 0, 100, 96)
        ball(context, body, 0xA9E45A, 0x3E9E2E, 0x155C22)
        var inside = context
        inside.clip(to: body)
        stripes(inside, color: rgb(0x0C4A1C))
        shine(context, -44, -46, 26)
    }

    /// Cikcakkos, hosszanti dinnyecsíkok.
    private static func stripes(_ context: GraphicsContext, color: Color) {
        for i in -2...2 {
            let k = Double(i)
            var line = Path()
            for step in 0...14 {
                let t = Double(step) / 14, y = -100 + 200 * t
                let x = k * 24 + k * 22 * sin(t * .pi) + (step % 2 == 0 ? -5 : 5)
                if step == 0 { line.move(to: CGPoint(x: x, y: y)) } else { line.addLine(to: CGPoint(x: x, y: y)) }
            }
            context.stroke(line, with: .color(color), style: StrokeStyle(lineWidth: 16, lineJoin: .round))
        }
    }

    private static func coconut(_ context: GraphicsContext) {
        ball(context, oval(0, 0, 96, 98), 0xB9814A, 0x74431D, 0x351B09)
        for i in 0..<90 {
            let a = Double(i) * 2.4, d = 92 * (Double(i) / 90).squareRoot(), x = cos(a) * d, y = sin(a) * d
            var hair = Path()
            hair.move(to: CGPoint(x: x, y: y))
            hair.addQuadCurve(to: CGPoint(x: x + 8, y: y + 17), control: CGPoint(x: x + 9, y: y + 5))
            context.stroke(hair, with: .color(rgb(i % 3 == 0 ? 0xD9A86A : 0x2A1406).opacity(0.75)), lineWidth: 3.5)
        }
        // Kilógó rostok a tetején.
        for x in [-30.0, -10, 12, 30] {
            var tuft = Path()
            tuft.move(to: CGPoint(x: x * 0.5, y: -94))
            tuft.addQuadCurve(to: CGPoint(x: x * 1.5, y: -122), control: CGPoint(x: x * 0.4, y: -116))
            context.stroke(tuft, with: .color(rgb(0xD9A86A)), style: StrokeStyle(lineWidth: 7, lineCap: .round))
        }
        for (x, y) in [(-26.0, -34.0), (26, -34), (0, 8)] {
            context.fill(oval(x, y, 18, 19), with: .color(rgb(0xD39A5E)))
            context.fill(oval(x, y + 2, 12, 13), with: .color(rgb(0x1E0D03)))
        }
    }

    private static var cactusShape: Path {
        let trunk = Path(roundedRect: CGRect(x: -34, y: -108, width: 68, height: 168), cornerRadius: 34)
        var arms = Path()
        arms.move(to: CGPoint(x: -20, y: 16))
        arms.addLine(to: CGPoint(x: -82, y: 16))
        arms.addLine(to: CGPoint(x: -82, y: -44))
        arms.move(to: CGPoint(x: 20, y: -14))
        arms.addLine(to: CGPoint(x: 82, y: -14))
        arms.addLine(to: CGPoint(x: 82, y: -70))
        return trunk.union(arms.strokedPath(StrokeStyle(lineWidth: 36, lineCap: .round, lineJoin: .round)))
    }

    private static func cactus(_ context: GraphicsContext) {
        let shape = cactusShape
        context.stroke(shape, with: .color(ink), lineWidth: 16)
        context.fill(shape, with: .linearGradient(Gradient(colors: [rgb(0x6FE05A), rgb(0x1F8F45), rgb(0x0E5A33)]),
                                                  startPoint: CGPoint(x: -80, y: -60), endPoint: CGPoint(x: 80, y: 40)))
        var ribs = Path()
        for x in [-14.0, 14] {
            ribs.move(to: CGPoint(x: x, y: -90))
            ribs.addLine(to: CGPoint(x: x, y: 50))
        }
        context.stroke(ribs, with: .color(rgb(0x0E5A33).opacity(0.7)), lineWidth: 5)
        // Hosszú, világos tüskék körben.
        var spines = Path()
        func spine(_ x: Double, _ y: Double, _ dx: Double, _ dy: Double) {
            for turn in [-0.45, 0.45] {
                spines.move(to: CGPoint(x: x, y: y))
                spines.addLine(to: CGPoint(x: x + (dx * cos(turn) - dy * sin(turn)) * 24, y: y + (dx * sin(turn) + dy * cos(turn)) * 24))
            }
        }
        for y in stride(from: -68.0, through: 46, by: 38) {
            if y < -30 || y > 20 { spine(-32, y, -1, 0) }
            if y < -40 || y > 5 { spine(32, y, 1, 0) }
        }
        spine(0, -106, 0, -1)
        spine(-99, -4, -1, 0); spine(-82, -60, 0, -1); spine(-64, 32, 0, 1)
        spine(99, -30, 1, 0); spine(82, -86, 0, -1); spine(64, 2, 0, 1)
        context.stroke(spines, with: .color(ink), style: StrokeStyle(lineWidth: 9, lineCap: .round))
        context.stroke(spines, with: .color(rgb(0xFFF3C4)), style: StrokeStyle(lineWidth: 4.5, lineCap: .round))
        // Mérges arc: ne üsd meg.
        for side in [-1.0, 1.0] {
            context.fill(oval(side * 15, -44, 12, 13), with: .color(.white))
            context.fill(oval(side * 12, -42, 6, 7), with: .color(ink))
            var brow = Path()
            brow.move(to: CGPoint(x: side * 30, y: -68))
            brow.addLine(to: CGPoint(x: side * 4, y: -54))
            context.stroke(brow, with: .color(ink), style: StrokeStyle(lineWidth: 8, lineCap: .round))
        }
        var mouth = Path()
        mouth.move(to: CGPoint(x: -18, y: -8))
        mouth.addQuadCurve(to: CGPoint(x: 18, y: -8), control: CGPoint(x: 0, y: -30))
        context.stroke(mouth, with: .color(ink), style: StrokeStyle(lineWidth: 8, lineCap: .round))
        // Virág a fején és cserép az alján.
        for i in 0..<6 {
            let a = Double(i) / 6 * 2 * .pi
            context.fill(oval(18 + cos(a) * 14, -108 + sin(a) * 14, 11, 11), with: .color(rgb(0xFF4D8D)))
        }
        context.fill(oval(18, -108, 9, 9), with: .color(rgb(0xFFD45E)))
        var pot = Path()
        pot.addLines([CGPoint(x: -56, y: 54), CGPoint(x: 56, y: 54), CGPoint(x: 40, y: 108), CGPoint(x: -40, y: 108)])
        pot.closeSubpath()
        context.stroke(pot, with: .color(ink), lineWidth: 14)
        context.fill(pot, with: .color(rgb(0xD0642F)))
        let rim = Path(roundedRect: CGRect(x: -64, y: 48, width: 128, height: 22), cornerRadius: 8)
        context.stroke(rim, with: .color(ink), lineWidth: 8)
        context.fill(rim, with: .color(rgb(0xF08A45)))
    }

    /// Az óriásdinnye: aranypántos, koronás görögdinnye, hogy a kis dinnyétől elsőre elváljon.
    private static func giant(_ context: GraphicsContext) {
        let body = oval(0, 0, 100, 96)
        ball(context, body, 0x8BE070, 0x1F8A4A, 0x07402E)
        var inside = context
        inside.clip(to: body)
        stripes(inside, color: rgb(0x063A24))
        inside.fill(Path(CGRect(x: -110, y: 18, width: 220, height: 30)), with: .color(rgb(0xFFC93C)))
        inside.stroke(Path(CGRect(x: -110, y: 18, width: 220, height: 30)), with: .color(ink), lineWidth: 4)
        for i in -4...4 { star(inside, CGPoint(x: Double(i) * 30, y: 33), 10, rgb(0xC0264B)) }
        var crown = Path()
        crown.addLines([CGPoint(x: -42, y: -88), CGPoint(x: -52, y: -136), CGPoint(x: -22, y: -112), CGPoint(x: 0, y: -148),
                        CGPoint(x: 22, y: -112), CGPoint(x: 52, y: -136), CGPoint(x: 42, y: -88)])
        crown.closeSubpath()
        context.stroke(crown, with: .color(ink), style: StrokeStyle(lineWidth: 12, lineJoin: .round))
        context.fill(crown, with: .color(rgb(0xFFD45E)))
        for (x, y) in [(-52.0, -138.0), (0, -150), (52, -138)] { context.fill(oval(x, y, 9, 9), with: .color(rgb(0xFF4D8D))) }
        shine(context, -46, -48, 26)
    }

    static func star(_ context: GraphicsContext, _ c: CGPoint, _ r: Double, _ color: Color) {
        var p = Path()
        for i in 0..<10 {
            let a = Double(i) / 10 * 2 * .pi - .pi / 2, d = i % 2 == 0 ? r : r * 0.45
            let q = CGPoint(x: c.x + cos(a) * d, y: c.y + sin(a) * d)
            if i == 0 { p.move(to: q) } else { p.addLine(to: q) }
        }
        p.closeSubpath()
        context.fill(p, with: .color(color))
    }

    // MARK: Vágásfelület

    /// A vágás lapja kissé felénk fordulva: ettől látszik a gyümölcs belseje.
    private static func cut(_ context: GraphicsContext, _ kind: FruitKind) {
        let (y, rx, ry): (Double, Double, Double) = switch kind {
        case .apple: (10, 46, 80)
        case .orange: (0, 50, 93)
        case .mango: (4, 44, 82)
        case .pineapple: (20, 38, 88)
        case .kiwi: (0, 44, 90)
        case .melon: (0, 52, 94)
        case .coconut: (0, 52, 96)
        case .cactus: (-20, 26, 80)
        case .giant: (0, 52, 94)
        }
        var face = context
        face.translateBy(x: 0, y: y)
        let rim = oval(0, 0, rx, ry)
        face.stroke(rim, with: .color(ink), lineWidth: 10)
        func flesh(_ color: Int, _ scale: Double) { face.fill(oval(0, 0, rx * scale, ry * scale), with: .color(rgb(color))) }
        func seeds(_ count: Int, _ d: Double, _ color: Color, _ w: Double, _ h: Double) {
            for i in 0..<count {
                let a = Double(i) / Double(count) * 2 * .pi + 0.3
                face.fill(oval(cos(a) * rx * d, sin(a) * ry * d, w, h), with: .color(color))
            }
        }
        switch kind {
        case .apple:
            flesh(0xD8132C, 1); flesh(0xFFF3C9, 0.9)
            seeds(5, 0.25, rgb(0x4A2408), 6, 10)
        case .orange:
            flesh(0xFF8C00, 1); flesh(0xFFF1D6, 0.9); flesh(0xFFA51E, 0.8)
            for i in 0..<9 {
                let a = Double(i) / 9 * 2 * .pi
                var spoke = Path()
                spoke.move(to: .zero)
                spoke.addLine(to: CGPoint(x: cos(a) * rx * 0.82, y: sin(a) * ry * 0.82))
                face.stroke(spoke, with: .color(rgb(0xFFF1D6)), lineWidth: 5)
            }
        case .mango:
            flesh(0xF2641E, 1); flesh(0xFFC21E, 0.9)
            face.fill(oval(0, 0, rx * 0.42, ry * 0.58), with: .color(rgb(0xF7E3A1)))
        case .pineapple:
            flesh(0xC87E0C, 1); flesh(0xFFE45C, 0.88); flesh(0xFFF4B0, 0.25)
            seeds(14, 0.56, rgb(0xE5A914), 4, 8)
        case .kiwi:
            flesh(0x8B5E2B, 1)
            kiwiFlesh(face, rx: rx * 0.88, ry: ry * 0.9)
        case .melon, .giant:
            flesh(0x1E7A2C, 1); flesh(0xEAF6C0, 0.91); flesh(0xFF3650, 0.81)
            seeds(9, 0.5, ink, 5, 9)
            seeds(4, 0.2, ink, 4, 7)
        case .coconut:
            flesh(0x5E3414, 1); flesh(0xFFFDF4, 0.86); flesh(0xD9EEF5, 0.5)
        case .cactus:
            flesh(0x1F8F45, 1); flesh(0xC9F29B, 0.8)
        }
    }
}
