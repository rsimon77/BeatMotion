import AppKit
import BeatCore
import CoreText
import Metal

/// A szembe jövő alakzatok egyetlen textúraatlasza, induláskor egyszer CoreGraphics-szal rajzolva.
///
/// Kétféle cella van. A színezhető cellák csatornái: R = belső árnyalás, G = neonkontúr, B = udvar,
/// A = takarás; a színt az árnyaló adja. A természetes cellák (emoji, jelvény, felirat) előszorzott RGBA képek.
enum SpriteAtlas {
    static let columns = 8
    private static let cellRows = (Cell.allCases.count + columns - 1) / columns
    static let rows = cellRows + (HoldKind.allCases.count + 1) / 2
    static let cell = 256
    /// Az alakzat a cella ekkora részét tölti ki (félméret a cella félméretéhez képest).
    static let content: Float = 0.80
    /// Egy hosszú akadály felirata ennyi egymás melletti cellát foglal el.
    static let labelSpan = 4

    /// A felirat első cellájának sorszáma.
    static func labelCell(_ kind: HoldKind) -> Int {
        let i = HoldKind.allCases.firstIndex(of: kind)!
        return (cellRows + i / 2) * columns + i % 2 * labelSpan
    }

    enum Cell: Int, CaseIterable {
        // színezhető
        case star, heart, diamond, hexagon, ring, bolt, note, flower, planet
        case handFrame, footFrame, bodyFrame, gloveLeft, gloveRight, shoeLeft, shoeRight
        // természetes
        case clapBadge, leanBadge, bonus
        case duck, donut, pizza, banana, octopus, cactus, sock, unicorn, iceCream, frog, watermelon, penguin

        static let shapes: [Cell] = [.star, .heart, .diamond, .hexagon, .ring, .bolt, .note, .flower, .planet]
        static let funny: [Cell] = [.duck, .donut, .pizza, .banana, .octopus, .cactus, .sock, .unicorn, .iceCream,
                                    .frog, .watermelon, .penguin]

        var isTinted: Bool { rawValue <= Cell.shoeRight.rawValue }

        var emoji: String? {
            switch self {
            case .duck: "🦆"
            case .donut: "🍩"
            case .pizza: "🍕"
            case .banana: "🍌"
            case .octopus: "🐙"
            case .cactus: "🌵"
            case .sock: "🧦"
            case .unicorn: "🦄"
            case .iceCream: "🍦"
            case .frog: "🐸"
            case .watermelon: "🍉"
            case .penguin: "🐧"
            case .clapBadge: "👏"
            default: nil
            }
        }
    }

    static func texture(device: any MTLDevice, queue: any MTLCommandQueue) -> (any MTLTexture)? {
        let width = columns * cell, height = rows * cell
        var pixels = [UInt8](repeating: 0, count: width * height * 4)
        for kind in Cell.allCases {
            guard let image = kind.isTinted ? tinted(kind) : natural(kind) else { return nil }
            let left = kind.rawValue % columns * cell, top = kind.rawValue / columns * cell
            for y in 0..<cell {
                let from = y * cell * 4, to = ((top + y) * width + left) * 4
                pixels.replaceSubrange(to..<(to + cell * 4), with: image[from..<(from + cell * 4)])
            }
        }
        for kind in HoldKind.allCases {
            let span = labelSpan * cell, at = labelCell(kind)
            guard let image = label(kind) else { return nil }
            let left = at % columns * cell, top = at / columns * cell
            for y in 0..<cell {
                let from = y * span * 4, to = ((top + y) * width + left) * 4
                pixels.replaceSubrange(to..<(to + span * 4), with: image[from..<(from + span * 4)])
            }
        }
        let descriptor = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .rgba8Unorm, width: width, height: height,
                                                                  mipmapped: true)
        // ennél kisebb szinteken a szomszéd cellák összefolynának
        descriptor.mipmapLevelCount = 5
        descriptor.usage = .shaderRead
        guard let texture = device.makeTexture(descriptor: descriptor), let command = queue.makeCommandBuffer(),
              let blit = command.makeBlitCommandEncoder() else { return nil }
        texture.replace(region: MTLRegionMake2D(0, 0, width, height), mipmapLevel: 0, withBytes: pixels, bytesPerRow: width * 4)
        blit.generateMipmaps(for: texture)
        blit.endEncoding()
        command.commit()
        command.waitUntilCompleted()
        return texture
    }

    // MARK: - rajzvászon

    /// Egy cella RGBA bájtjai; a rajz koordinátái: középen (0, 0), y felfelé, a tartalom széle 1.
    private static func canvas(_ draw: (CGContext) -> Void) -> [UInt8]? {
        var bytes = [UInt8](repeating: 0, count: cell * cell * 4)
        let done = bytes.withUnsafeMutableBytes { buffer -> Bool in
            guard let space = CGColorSpace(name: CGColorSpace.sRGB),
                  let context = CGContext(data: buffer.baseAddress, width: cell, height: cell, bitsPerComponent: 8,
                                          bytesPerRow: cell * 4, space: space,
                                          bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
            context.translateBy(x: CGFloat(cell) / 2, y: CGFloat(cell) / 2)
            let unit = CGFloat(cell) / 2 * CGFloat(content)
            context.scaleBy(x: unit, y: unit)
            context.setLineJoin(.round)
            context.setLineCap(.round)
            draw(context)
            return true
        }
        return done ? bytes : nil
    }

    // MARK: - színezhető cellák

    /// Zárt területek (takarás és árnyalás) és neonvonalak.
    private struct Drawing {
        var body = CGMutablePath()
        /// Világos vonalak: kontúr és belső díszek.
        var lines = CGMutablePath()
        var width: CGFloat = 0.085
        /// Belső árnyalás erőssége; a kereteknél 0.
        var shade: CGFloat = 1
        /// Takarás a vonalakon kívül; a kereteknél áttetsző sötét hát.
        var cover: CGFloat = 1
        /// Sötét betűjel a világos felületen: „B” bal, „J” jobb.
        var letter: CGPath?
    }

    private static func tinted(_ kind: Cell) -> [UInt8]? {
        let d = drawing(kind)
        let white = CGColor(gray: 1, alpha: 1)
        let fill = canvas { c in
            guard d.shade > 0 else { return }
            c.addPath(d.body)
            c.clip(using: .evenOdd)
            // betűjelnél egyenletesen világos, hogy a sötét betű elváljon
            let steps = d.letter == nil ? [1.0, 0.62, 0.30] : [1.0, 0.95, 0.80]
            let colours = steps.map { CGColor(gray: $0 * d.shade, alpha: 1) }
            guard let space = CGColorSpace(name: CGColorSpace.sRGB),
                  let gradient = CGGradient(colorsSpace: space, colors: colours as CFArray, locations: [0, 0.55, 1]) else { return }
            c.drawRadialGradient(gradient, startCenter: CGPoint(x: -0.35, y: 0.42), startRadius: 0,
                                 endCenter: CGPoint(x: -0.1, y: 0.1), endRadius: 1.45, options: .drawsAfterEndLocation)
            if let letter = d.letter {
                c.resetClip()
                c.addPath(letter)
                c.setFillColor(CGColor(gray: 0, alpha: 1))
                c.fillPath()
            }
        }
        let cover = canvas { c in
            c.addPath(d.body)
            c.setFillColor(CGColor(gray: 1, alpha: d.cover))
            c.fillPath(using: .evenOdd)
        }
        func stroke(_ c: CGContext, _ width: CGFloat) {
            c.setStrokeColor(white)
            c.setLineWidth(width)
            c.addPath(d.lines)
            c.strokePath()
        }
        let outline = canvas { stroke($0, d.width) }
        let glow = canvas { c in
            c.setShadow(offset: .zero, blur: 26, color: white)
            stroke(c, d.width * 1.5)
        }
        guard let fill, let cover, let outline, let glow else { return nil }
        var out = [UInt8](repeating: 0, count: cell * cell * 4)
        for i in stride(from: 0, to: out.count, by: 4) {
            out[i] = fill[i]
            out[i + 1] = outline[i + 3]
            out[i + 2] = glow[i + 3]
            out[i + 3] = max(cover[i + 3], outline[i + 3])
        }
        return out
    }

    private static func drawing(_ kind: Cell) -> Drawing {
        var d = Drawing()
        func polygon(_ points: [CGPoint], into path: CGMutablePath) {
            path.addLines(between: points)
            path.closeSubpath()
        }
        func point(_ angle: CGFloat, _ radius: CGFloat) -> CGPoint {
            CGPoint(x: cos(angle) * radius, y: sin(angle) * radius)
        }
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }
        func circle(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat, into path: CGMutablePath) {
            path.addEllipse(in: CGRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r))
        }
        func both(_ path: CGPath) {
            d.body.addPath(path)
            d.lines.addPath(path)
        }
        let outline = CGMutablePath()
        switch kind {
        case .star:
            let tips = (0..<10).map { k in point(.pi / 2 + CGFloat(k) * .pi / 5, k % 2 == 0 ? 1.06 : 0.50) }
            polygon(tips, into: outline)
            both(outline)
            for k in stride(from: 0, to: 10, by: 2) { d.lines.move(to: .zero); d.lines.addLine(to: point(.pi / 2 + CGFloat(k) * .pi / 5, 0.62)) }
        case .heart:
            outline.move(to: p(0, -0.92))
            outline.addCurve(to: p(-1.0, 0.30), control1: p(-0.35, -0.62), control2: p(-1.0, -0.22))
            outline.addCurve(to: p(0, 0.50), control1: p(-1.0, 0.98), control2: p(-0.20, 1.02))
            outline.addCurve(to: p(1.0, 0.30), control1: p(0.20, 1.02), control2: p(1.0, 0.98))
            outline.addCurve(to: p(0, -0.92), control1: p(1.0, -0.22), control2: p(0.35, -0.62))
            outline.closeSubpath()
            both(outline)
        case .diamond:
            polygon([p(-0.55, 0.82), p(0.55, 0.82), p(1.0, 0.30), p(0, -0.98), p(-1.0, 0.30)], into: outline)
            both(outline)
            d.lines.addLines(between: [p(-1.0, 0.30), p(1.0, 0.30)])
            d.lines.addLines(between: [p(-0.55, 0.82), p(-0.34, 0.30), p(0, -0.98), p(0.34, 0.30), p(0.55, 0.82)])
            d.lines.addLines(between: [p(-0.34, 0.30), p(0, 0.82), p(0.34, 0.30)])
        case .hexagon:
            polygon((0..<6).map { point(CGFloat($0) * .pi / 3, 1.02) }, into: outline)
            both(outline)
            polygon((0..<6).map { point(CGFloat($0) * .pi / 3, 0.55) }, into: d.lines)
            for k in 0..<6 { d.lines.addLines(between: [point(CGFloat(k) * .pi / 3, 0.55), point(CGFloat(k) * .pi / 3, 1.02)]) }
        case .ring:
            circle(0, 0, 0.98, into: outline)
            circle(0, 0, 0.56, into: outline)
            circle(0, 0, 0.24, into: outline)
            both(outline)
        case .bolt:
            polygon([p(0.24, 1.08), p(-0.66, -0.08), p(-0.10, -0.08), p(-0.30, -1.08), p(0.68, 0.20), p(0.10, 0.20),
                     p(0.56, 1.08)], into: outline)
            both(outline)
        case .note:
            for x: CGFloat in [-0.52, 0.52] {
                let y: CGFloat = x < 0 ? -0.66 : -0.46
                var tilt = CGAffineTransform(translationX: x, y: y).rotated(by: 0.35)
                both(CGPath(ellipseIn: CGRect(x: -0.40, y: -0.28, width: 0.80, height: 0.56), transform: &tilt))
            }
            let beam = CGMutablePath()
            polygon([p(-0.30, 0.66), p(0.90, 0.96), p(0.90, -0.40), p(0.72, -0.40), p(0.72, 0.52), p(-0.14, 0.31),
                     p(-0.14, -0.62), p(-0.30, -0.62)], into: beam)
            both(beam)
        case .flower:
            for k in 0..<6 {
                let a = CGFloat(k) * .pi / 3 + .pi / 2
                var turn = CGAffineTransform(rotationAngle: a)
                let petal = CGPath(ellipseIn: CGRect(x: 0.22, y: -0.30, width: 0.84, height: 0.60), transform: &turn)
                d.body.addPath(petal.subtracting(CGPath(ellipseIn: CGRect(x: -0.34, y: -0.34, width: 0.68, height: 0.68), transform: nil)))
                d.lines.addPath(petal)
            }
            circle(0, 0, 0.34, into: d.body)
            circle(0, 0, 0.34, into: d.lines)
            circle(0, 0, 0.14, into: d.lines)
        case .planet:
            circle(0, 0, 0.66, into: d.body)
            circle(0, 0, 0.66, into: d.lines)
            d.lines.move(to: p(-0.55, 0.28))
            d.lines.addQuadCurve(to: p(0.60, 0.20), control: p(0.0, 0.02))
            d.lines.addEllipse(in: CGRect(x: -1.08, y: -0.28, width: 2.16, height: 0.56),
                               transform: CGAffineTransform(rotationAngle: 0.32))
        case .handFrame:
            d.shade = 0; d.cover = 0.42; d.width = 0.10
            circle(0, 0, 1.0, into: d.body)
            circle(0, 0, 1.0, into: d.lines)
        case .footFrame:
            d.shade = 0; d.cover = 0.42; d.width = 0.10
            outline.addRoundedRect(in: CGRect(x: -0.96, y: -0.96, width: 1.92, height: 1.92), cornerWidth: 0.30, cornerHeight: 0.30)
            both(outline)
        case .bodyFrame:
            d.shade = 0; d.cover = 0.42; d.width = 0.075
            circle(0, 0, 1.0, into: d.body)
            circle(0, 0, 1.0, into: d.lines)
            for k in 0..<12 {
                let a = CGFloat(k) * .pi / 6
                d.lines.move(to: point(a, 0.80))
                d.lines.addArc(center: .zero, radius: 0.80, startAngle: a, endAngle: a + .pi / 10, clockwise: false)
            }
        case .gloveRight, .shoeRight:
            // a bal tükörképe, de a betű olvasható marad
            let left = drawing(kind == .gloveRight ? .gloveLeft : .shoeLeft)
            var flip = CGAffineTransform(scaleX: -1, y: 1)
            d = left
            d.body = left.body.mutableCopy(using: &flip)!
            d.lines = left.lines.mutableCopy(using: &flip)!
            d.letter = kind == .gloveRight ? glyph("J", height: 0.95, at: p(0, 0.2)) : glyph("J", height: 0.78, at: p(-0.42, 0.05))
        case .gloveLeft:
            // kesztyű hátulról, a hüvelykujj jobbra: a bal kéz
            outline.move(to: p(-0.50, -0.98))
            outline.addLine(to: p(0.34, -0.98))
            outline.addLine(to: p(0.40, -0.48))
            outline.addCurve(to: p(1.00, 0.10), control1: p(0.66, -0.36), control2: p(0.96, -0.18))
            outline.addCurve(to: p(0.52, 0.16), control1: p(1.04, 0.42), control2: p(0.68, 0.46))
            outline.addCurve(to: p(-0.06, 1.02), control1: p(0.60, 0.76), control2: p(0.40, 1.02))
            outline.addCurve(to: p(-0.62, 0.30), control1: p(-0.50, 1.02), control2: p(-0.66, 0.74))
            outline.addLine(to: p(-0.58, -0.48))
            outline.closeSubpath()
            both(outline)
            d.lines.addLines(between: [p(-0.56, -0.54), p(0.40, -0.54)])
            d.width = 0.11
            d.letter = glyph("B", height: 0.95, at: p(-0.04, 0.2))
        case .shoeLeft:
            // cipő hátulról-oldalról, az orra balra: a bal láb
            outline.move(to: p(-0.98, -0.62))
            outline.addCurve(to: p(-0.40, 0.04), control1: p(-1.04, -0.16), control2: p(-0.74, -0.02))
            outline.addCurve(to: p(0.08, 0.66), control1: p(-0.12, 0.12), control2: p(-0.06, 0.36))
            outline.addCurve(to: p(0.86, 0.66), control1: p(0.30, 0.46), control2: p(0.62, 0.46))
            outline.addCurve(to: p(0.94, -0.62), control1: p(1.04, 0.24), control2: p(1.04, -0.24))
            outline.closeSubpath()
            both(outline)
            d.lines.addLines(between: [p(-0.98, -0.34), p(0.98, -0.34)])
            d.width = 0.11
            d.letter = glyph("B", height: 0.78, at: p(0.42, 0.05))
        default:
            break
        }
        return d
    }

    /// Vastag betű körvonala, a közepe `centre`-ben.
    private static func glyph(_ letter: Character, height: CGFloat, at centre: CGPoint) -> CGPath {
        let font = NSFont.systemFont(ofSize: 100, weight: .black) as CTFont
        var characters = Array(String(letter).utf16), glyphs = [CGGlyph](repeating: 0, count: 1)
        CTFontGetGlyphsForCharacters(font, &characters, &glyphs, 1)
        guard let path = CTFontCreatePathForGlyph(font, glyphs[0], nil) else { return CGMutablePath() }
        let box = path.boundingBoxOfPath, scale = height / box.height
        var place = CGAffineTransform(translationX: centre.x, y: centre.y).scaledBy(x: scale, y: scale)
            .translatedBy(x: -box.midX, y: -box.midY)
        return path.copy(using: &place) ?? path
    }

    // MARK: - feliratok

    /// Sötét tábla a teendővel és nyíllal; a kerete az irány színe.
    private static func label(_ kind: HoldKind) -> [UInt8]? {
        let width = labelSpan * cell, height = cell
        let (arrows, side): ((String, String), BodySide) = switch kind {
        case .wallLeft: (("", "➡"), .right)
        case .wallRight: (("⬅", ""), .left)
        case .wallBoth: (("➡", "⬅"), .both)
        case .block: (("⬅", "➡"), .both)
        case .beam: (("⬇", "⬇"), .both)
        case .stripLeft: (("⬇", ""), .left)
        case .stripRight: (("", "⬇"), .right)
        }
        let title = [arrows.0, kind.title, arrows.1].filter { !$0.isEmpty }.joined(separator: " ")
        var bytes = [UInt8](repeating: 0, count: width * height * 4)
        let done = bytes.withUnsafeMutableBytes { buffer -> Bool in
            guard let space = CGColorSpace(name: CGColorSpace.sRGB),
                  let c = CGContext(data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8,
                                    bytesPerRow: width * 4, space: space,
                                    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
            let colour = NSColor(side.color).usingColorSpace(.sRGB)?.cgColor ?? CGColor(gray: 1, alpha: 1)
            let plate = CGRect(x: 14, y: 22, width: width - 28, height: height - 44)
            c.addPath(CGPath(roundedRect: plate, cornerWidth: 80, cornerHeight: 80, transform: nil))
            c.setFillColor(CGColor(srgbRed: 0.05, green: 0.02, blue: 0.14, alpha: 0.9))
            c.setStrokeColor(colour)
            c.setLineWidth(16)
            c.drawPath(using: .fillStroke)
            func line(_ size: CGFloat) -> CTLine {
                let attributes: [NSAttributedString.Key: Any] = [
                    .init(kCTFontAttributeName as String): NSFont.systemFont(ofSize: size, weight: .black) as CTFont,
                    .init(kCTForegroundColorAttributeName as String): colour,
                ]
                return CTLineCreateWithAttributedString(NSAttributedString(string: title, attributes: attributes))
            }
            var text = line(150)
            let wide = CTLineGetImageBounds(text, c).width
            if wide > plate.width - 90 { text = line(150 * (plate.width - 90) / wide) }
            c.textPosition = .zero
            let box = CTLineGetImageBounds(text, c)
            c.textPosition = CGPoint(x: CGFloat(width) / 2 - box.midX, y: CGFloat(height) / 2 - box.midY)
            CTLineDraw(text, c)
            return true
        }
        return done ? bytes : nil
    }

    // MARK: - természetes cellák

    private static func natural(_ kind: Cell) -> [UInt8]? {
        canvas { c in
            let dark = CGColor(srgbRed: 0.05, green: 0.02, blue: 0.14, alpha: 0.92)
            let white = CGColor(srgbRed: 1, green: 0.97, blue: 0.92, alpha: 1)
            let gold = CGColor(srgbRed: 1, green: 0.80, blue: 0.30, alpha: 1)
            func disc() {
                let box = CGRect(x: -0.94, y: -0.94, width: 1.88, height: 1.88)
                c.setFillColor(dark)
                c.fillEllipse(in: box)
                c.setStrokeColor(gold)
                c.setLineWidth(0.13)
                c.strokeEllipse(in: box)
            }
            switch kind {
            case .clapBadge:
                disc()
                text(kind.emoji!, height: 1.22, at: .zero, in: c)
            case .leanBadge:
                disc()
                // két nyíl jobbra; balra tükrözve rajzoljuk
                c.setStrokeColor(white)
                c.setLineWidth(0.19)
                for x: CGFloat in [-0.36, 0.14] {
                    c.addLines(between: [CGPoint(x: x, y: 0.42), CGPoint(x: x + 0.34, y: 0), CGPoint(x: x, y: -0.42)])
                }
                c.strokePath()
            case .bonus:
                // sötét táblácska, hogy az aranyló háttér előtt is olvasható legyen
                c.addPath(CGPath(roundedRect: CGRect(x: -1.2, y: -0.48, width: 2.4, height: 0.96),
                                 cornerWidth: 0.48, cornerHeight: 0.48, transform: nil))
                c.setFillColor(dark)
                c.setStrokeColor(gold)
                c.setLineWidth(0.09)
                c.drawPath(using: .fillStroke)
                text("+500", height: 0.74, at: .zero, in: c, colour: white)
            default:
                c.setShadow(offset: .zero, blur: 10, color: white)
                text(kind.emoji!, height: 1.70, at: .zero, in: c)
            }
        }
    }

    /// Szöveg vagy emoji középre igazítva; `height` a betűméret a rajz egységében. Szín nélkül emoji.
    private static func text(_ string: String, height: CGFloat, at centre: CGPoint, in context: CGContext,
                             colour: CGColor? = nil) {
        // a CoreText nagy méretben pontos, ezért képpontban dolgozunk
        let unit = CGFloat(cell) / 2 * CGFloat(content)
        context.saveGState()
        context.scaleBy(x: 1 / unit, y: 1 / unit)
        let font = colour == nil
            ? CTFontCreateWithName("AppleColorEmoji" as CFString, height * unit, nil)
            : NSFont.systemFont(ofSize: height * unit, weight: .black) as CTFont
        var attributes: [NSAttributedString.Key: Any] = [.init(kCTFontAttributeName as String): font]
        if let colour { attributes[.init(kCTForegroundColorAttributeName as String)] = colour }
        let line = CTLineCreateWithAttributedString(NSAttributedString(string: string, attributes: attributes))
        context.textPosition = .zero
        let box = CTLineGetImageBounds(line, context)
        context.textPosition = CGPoint(x: centre.x * unit - box.midX, y: centre.y * unit - box.midY)
        CTLineDraw(line, context)
        context.restoreGState()
    }
}
