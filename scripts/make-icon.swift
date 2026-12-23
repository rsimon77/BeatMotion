// Az alkalmazás ikonja: táncoló neon pálcikaember indigó–naplemente háttéren.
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

/// 1024×1024-es koordinátákban rajzol, az origó bal alul van.
func draw(_ c: CGContext) {
    let tile = CGRect(x: 100, y: 100, width: 824, height: 824)
    c.addPath(CGPath(roundedRect: tile, cornerWidth: 186, cornerHeight: 186, transform: nil))
    c.clip()
    c.drawLinearGradient(gradient([color(0x150A33), color(0x3A1670), color(0xC9347F), color(0xFF9A5A)]),
                         start: CGPoint(x: 512, y: 924), end: CGPoint(x: 512, y: 300),
                         options: [.drawsAfterEndLocation])
    // Naplemente: csíkos nap a látóhatár mögött.
    c.saveGState()
    c.addEllipse(in: CGRect(x: 282, y: 250, width: 460, height: 460))
    c.clip()
    c.drawLinearGradient(gradient([color(0xFFD45E), color(0xFF4D8D)]),
                         start: CGPoint(x: 512, y: 710), end: CGPoint(x: 512, y: 300), options: [])
    c.setFillColor(color(0x8A2A78))
    for (y, height) in [(330, 26), (385, 19), (437, 13), (486, 8)] {
        c.fill(CGRect(x: 250, y: y, width: 524, height: height))
    }
    c.restoreGState()
    // Padló perspektivikus rácsa.
    c.setFillColor(color(0x150A33))
    c.fill(CGRect(x: 100, y: 100, width: 824, height: 210))
    c.setStrokeColor(color(0x2FE6D3, 0.75))
    c.setLineWidth(5)
    for x in stride(from: -4, through: 4, by: 1) {
        c.move(to: CGPoint(x: 512 + x * 60, y: 310))
        c.addLine(to: CGPoint(x: 512 + x * 210, y: 100))
    }
    for y in [308, 270, 220, 155] {
        c.move(to: CGPoint(x: 100, y: y))
        c.addLine(to: CGPoint(x: 924, y: y))
    }
    c.strokePath()

    // Táncos: egyik kar fent, másik oldalra lendül, egyik láb kirúg.
    let body = CGMutablePath()
    body.addLines(between: [CGPoint(x: 262, y: 500), CGPoint(x: 370, y: 590), CGPoint(x: 500, y: 605),
                            CGPoint(x: 646, y: 668), CGPoint(x: 690, y: 804)])
    body.addLines(between: [CGPoint(x: 500, y: 605), CGPoint(x: 540, y: 448)])
    body.addLines(between: [CGPoint(x: 540, y: 448), CGPoint(x: 428, y: 350), CGPoint(x: 450, y: 210)])
    body.addLines(between: [CGPoint(x: 540, y: 448), CGPoint(x: 666, y: 368), CGPoint(x: 790, y: 424)])
    let head = CGRect(x: 420, y: 662, width: 128, height: 128)
    c.setLineCap(.round)
    c.setLineJoin(.round)
    for (width, glow, stroke) in [(46.0, 60.0, color(0x2FE6D3)), (34, 26, color(0x8FFFF2)), (12, 0, color(0xFFFFFF))] {
        c.saveGState()
        if glow > 0 { c.setShadow(offset: .zero, blur: glow * c.ctm.a, color: stroke) }
        c.setStrokeColor(stroke)
        c.setLineWidth(width)
        c.addPath(body)
        c.addEllipse(in: head)
        c.strokePath()
        c.restoreGState()
    }
}

for (points, scale) in [16, 32, 128, 256, 512].flatMap({ [($0, 1), ($0, 2)] }) {
    let pixels = points * scale
    let context = CGContext(data: nil, width: pixels, height: pixels, bitsPerComponent: 8, bytesPerRow: 0,
                            space: CGColorSpace(name: CGColorSpace.sRGB)!,
                            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    context.scaleBy(x: CGFloat(pixels) / 1024, y: CGFloat(pixels) / 1024)
    draw(context)
    let png = NSBitmapImageRep(cgImage: context.makeImage()!).representation(using: .png, properties: [:])!
    let name = "icon_\(points)x\(points)\(scale == 2 ? "@2x" : "").png"
    try png.write(to: folder.appending(path: name))
}
