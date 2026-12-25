import SwiftUI

/// A Gyümölcsvihar helyszínei. A talaj vonala mindenhol ott van, ahol a tengerparton,
/// mert a játékosok, a rúgnivaló és a célkörök ehhez igazodnak.
package enum FruitPlace: String, CaseIterable, Sendable {
    case beach, waterfall, orchard, snow, moon

    package var title: String {
        switch self {
        case .beach: "Tengerpart"
        case .waterfall: "Őserdei vízesés"
        case .orchard: "Gyümölcsöskert"
        case .snow: "Havas hegyek"
        case .moon: "Holdbázis"
        }
    }

    /// A paraméterek ugyanazok, mint a `Beach.draw`-nál.
    func draw(_ context: GraphicsContext, _ size: CGSize, floor: Double, clock: Double, mood: Double, still: Bool) {
        switch self {
        case .beach: Beach.draw(context, size, floor: floor, clock: clock, mood: mood, still: still)
        case .waterfall: Waterfall.draw(context, size, floor: floor, clock: clock, mood: mood, still: still)
        case .orchard: Orchard.draw(context, size, floor: floor, clock: clock, mood: mood, still: still)
        case .snow: SnowPeaks.draw(context, size, floor: floor, clock: clock, mood: mood, still: still)
        case .moon: MoonBase.draw(context, size, floor: floor, clock: clock, mood: mood, still: still)
        }
    }
}

extension FruitPlace {
    /// A körbeforduló elemek ciklusai, fajtánként. A tesztek ebből tudják, mikor fordul vissza valami.
    func cycles(_ size: CGSize) -> [[Cycle]] {
        switch self {
        case .beach: [(0..<7).map { Beach.cloudCycle($0, size) }]
        case .waterfall: Waterfall.cycles(size)
        case .orchard: [(0..<5).map(Orchard.cloudCycle)]
        case .snow: [(0..<SnowPeaks.flakeCount(still: false)).map(SnowPeaks.flakeCycle), (0..<6).map(SnowPeaks.smokeCycle)]
        case .moon: [[MoonBase.roverCycle]]
        }
    }
}

/// Egyenletesen körbejáró mozgás: a fázis 0-ról 1-re nő, majd elölről kezdi.
struct Cycle {
    let offset: Double
    /// Ciklus másodpercenként.
    let rate: Double

    func phase(_ clock: Double) -> Double { Scenery.fraction(offset + clock * rate) }

    /// Az első visszafordulás pillanata.
    var wrap: Double { (1 - Scenery.fraction(offset)) / rate }
}

/// A helyszínek közös rajzsegédei.
enum Scenery {
    static func fraction(_ v: Double) -> Double { v - v.rounded(.down) }

    /// A `mood` 0…2 értéke 0…1 arányként.
    static func share(_ mood: Double) -> Double { min(2, max(0, mood)) / 2 }

    /// Teli sáv: a felső széle a `top` függvény, lefelé a `bottom`-ig tart.
    static func band(_ w: Double, bottom: Double, steps: Int = 60, _ top: (Double) -> Double) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: -40, y: bottom))
        for step in 0...steps {
            let x = Double(step) / Double(steps) * (w + 80) - 40
            path.addLine(to: CGPoint(x: x, y: top(x)))
        }
        path.addLine(to: CGPoint(x: w + 40, y: bottom))
        path.closeSubpath()
        return path
    }

    static func polygon(_ points: [CGPoint]) -> Path {
        var path = Path()
        path.addLines(points)
        path.closeSubpath()
        return path
    }

    static func vertical(_ colors: [Int], from: Double, to: Double) -> GraphicsContext.Shading {
        .linearGradient(Gradient(colors: colors.map(Beach.rgb)), startPoint: CGPoint(x: 0, y: from), endPoint: CGPoint(x: 0, y: to))
    }

    /// Lágy szélű folt: pára, fényudvar.
    static func puff(_ context: GraphicsContext, _ c: CGPoint, _ rx: Double, _ ry: Double, _ color: Color) {
        var soft = context
        soft.translateBy(x: c.x, y: c.y)
        soft.scaleBy(x: 1, y: ry / rx)
        soft.fill(Beach.disc(.zero, rx, rx), with: .radialGradient(
            Gradient(colors: [color, color.opacity(0)]), center: .zero, startRadius: 0, endRadius: rx))
    }

    /// Hegyes levél a tőtől a csúcsig, középérrel.
    static func leaf(_ context: GraphicsContext, _ from: CGPoint, _ to: CGPoint, _ width: Double, _ color: Color, vein: Color? = nil) {
        let dx = to.x - from.x, dy = to.y - from.y, length = max(1, hypot(dx, dy))
        let n = CGPoint(x: -dy / length * width, y: dx / length * width)
        let mid = CGPoint(x: from.x + dx * 0.45, y: from.y + dy * 0.45)
        var path = Path()
        path.move(to: from)
        path.addQuadCurve(to: to, control: CGPoint(x: mid.x + n.x, y: mid.y + n.y))
        path.addQuadCurve(to: from, control: CGPoint(x: mid.x - n.x, y: mid.y - n.y))
        context.fill(path, with: .color(color))
        if let vein {
            var line = Path()
            line.move(to: from)
            line.addLine(to: CGPoint(x: from.x + dx * 0.85, y: from.y + dy * 0.85))
            context.stroke(line, with: .color(vein), lineWidth: max(1, width * 0.08))
        }
    }
}
