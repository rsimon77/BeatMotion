import BeatCore
import Foundation

/// A téli világ út menti díszlete: jégpalota, fényvonat és jégpálya, meg a játékosok előtt hulló hó.
extension NeonComposer {
    /// Egy ütésnyi hely az út mentén.
    struct Stop {
        /// A hely saját sorszáma; görgetés közben nem változik.
        var index: Int
        /// A zene első üteme előtt a sorszám negatív lenne; a díszletek mintái 840 helyenként ismétlődnek.
        static func index(_ raw: Int) -> Int { (raw % 840 + 840) % 840 }
        var z: Float
        /// Az út széle.
        var edge: Float
        var fade: Float
        /// 0…1, ütésre lágyan megnő.
        var beat: Float
        var time: Float
    }

    private static let snow: SIMD3<Float> = [0.80, 0.90, 1.0]
    private static let ice: SIMD3<Float> = [0.45, 0.80, 1.0]
    private static let gold: SIMD3<Float> = [1.0, 0.76, 0.28]
    private static let red: SIMD3<Float> = [1.0, 0.22, 0.27]
    private static let green: SIMD3<Float> = [0.16, 0.80, 0.42]
    private static let warm: SIMD3<Float> = [1.0, 0.88, 0.60]
    private static let bulbs = [red, gold, green, ice]

    mutating func winterStop(_ stop: Stop, roadside: World.Roadside) {
        let isGate = stop.index % 2 == 0
        switch roadside {
        case .lightTrain:
            carriage(stop)
        case .iceRink:
            if isGate { garlandArch(stop) } else {
                lanterns(stop)
                if stop.index % 4 == 1 { lightSphere(stop, side: stop.index % 8 == 1 ? -1 : 1) }
                else { snowman(stop, side: stop.index % 8 == 3 ? -1 : 1) }
            }
        default:
            if isGate { iceArch(stop) } else {
                let side: Float = stop.index % 4 == 1 ? -1 : 1
                snowman(stop, side: side)
                stop.index % 8 < 4 ? gifts(stop, side: -side) : bauble(stop, side: -side)
            }
        }
    }

    /// Néhány hópehely az akadályok előtt; a többit az árnyaló rajzolja a háttérbe.
    mutating func snowfall(travelled: Double, time: Double) {
        var rng = SplitMix64(seed: 2024)
        func unit() -> Double { Double(rng.next() >> 11) * 0x1p-53 }
        func wrap(_ x: Double, _ length: Double) -> Double { x - (x / length).rounded(.down) * length }
        for _ in 0..<70 {
            let x = unit() * 14 - 7, start = unit(), speed = 0.7 + 0.7 * unit(), depth = unit(), size = unit()
            let y = 6 - wrap(start * 6.5 + time * speed, 6.5)
            // a hó lassabban jön szembe, mint az út
            let z = 4.5 + wrap(depth * 16 - travelled * 0.35, 16)
            let sway = 0.35 * sin(time * 0.8 + start * 40)
            let alpha = Float(min(1, (z - 4.5) / 1.5) * min(1, (20.5 - z) / 4) * 0.55)
            let p = SIMD3<Float>(Float(x + sway), Float(y), Float(z))
            line(p, p, Float(0.018 + 0.018 * size), Self.snow, alpha: alpha, glow: 0.25)
        }
    }

    // MARK: - tárgyak

    private mutating func flake(_ centre: SIMD3<Float>, radius: Float, width: Float, color: SIMD3<Float>, alpha: Float,
                                glow: Float, turn: Float = 0) {
        for k in 0..<6 {
            let a = Float(k) / 6 * 2 * .pi + .pi / 2 + turn
            func at(_ r: Float, _ da: Float = 0) -> SIMD3<Float> {
                centre + [cos(a) * r * cos(da) - sin(a) * r * sin(da), sin(a) * r * cos(da) + cos(a) * r * sin(da), 0]
            }
            line(centre, at(radius), width, color, alpha: alpha, glow: glow)
            for side: Float in [-1, 1] {
                line(at(radius * 0.55), at(radius * 0.86, side * 0.36), width * 0.8, color, alpha: alpha, glow: glow)
            }
        }
    }

    private func arc(_ stop: Stop, width: Float, height: Float, steps: Int) -> [SIMD3<Float>] {
        // függőleges lábak, fölöttük félkör
        let leg = max(0, height - width)
        return [[-width, 0, stop.z]] + (0...steps).map { k in
            let a = Float.pi * (1 - Float(k) / Float(steps))
            return [width * cos(a), leg + (height - leg) * sin(a), stop.z]
        } + [[width, 0, stop.z]]
    }

    private mutating func iceArch(_ s: Stop) {
        let w = s.edge + 1.0, h: Float = 6.4
        let inner = arc(s, width: w, height: h, steps: 14)
        let outer = arc(s, width: w + 0.75, height: h + 0.75, steps: 14)
        // jégtömbök: sötétebb test, világos fugák
        for k in 0..<(inner.count - 1) {
            let a = (inner[k] + outer[k]) / 2, b = (inner[k + 1] + outer[k + 1]) / 2
            line(a, b, 0.34, [0.15, 0.40, 0.68], alpha: s.fade * 0.75, glow: 0)
        }
        for (a, b) in zip(inner, outer).dropFirst().dropLast() { line(a, b, 0.022, Self.snow, alpha: s.fade * 0.6, glow: 0.2) }
        polyline(inner, 0.045, Self.ice, alpha: s.fade * 0.9, glow: 0.35 + 0.2 * s.beat)
        polyline(outer, 0.045, Self.snow, alpha: s.fade * 0.9, glow: 0.30)
        for side: Float in [-1, 1] {
            for y: Float in [0.12, h - w] {
                line([side * (w - 0.12), y, s.z], [side * (w + 0.87), y, s.z], 0.11, Self.gold, alpha: s.fade, glow: 0.35)
            }
        }
        // jégcsapok a belső íven
        for k in 2..<(inner.count - 2) {
            let top = (inner[k] + inner[min(k + 1, inner.count - 2)]) / 2
            let length = 0.22 + 0.30 * Float((k * 7 + s.index) % 5) / 5
            line(top, top - [0, length, 0], 0.028, Self.snow, alpha: s.fade * 0.8, glow: 0.2)
        }
        flake([0, h + 0.45, s.z], radius: 0.95 + 0.08 * s.beat, width: 0.055, color: Self.snow, alpha: s.fade,
              glow: 0.55 + 0.25 * s.beat)
    }

    private mutating func snowman(_ s: Stop, side: Float) {
        let x = side * (s.edge + 1.9)
        func p(_ dx: Float, _ y: Float) -> SIMD3<Float> { [x + dx, y, s.z] }
        let hop = 0.10 * s.beat
        for (y, r) in [(Float(0.55), Float(0.62)), (1.38 + hop * 0.5, 0.46), (2.02 + hop, 0.33)] {
            line(p(0, y), p(0, y), r + 0.03, Self.ice, alpha: s.fade * 0.8, glow: 0.35)
            line(p(0, y), p(0, y), r - 0.03, Self.snow * 0.88, alpha: s.fade, glow: 0)
        }
        let head = 2.02 + hop, dark: SIMD3<Float> = [0.04, 0.05, 0.12]
        for dx: Float in [-0.12, 0.12] { line(p(dx, head + 0.08), p(dx, head + 0.08), 0.045, dark, alpha: s.fade, glow: 0) }
        line(p(0, head - 0.02), p(-side * 0.26, head - 0.06), 0.045, [1, 0.5, 0.12], alpha: s.fade, glow: 0.2)
        for y: Float in [1.30, 1.55] { line(p(0, y + hop * 0.5), p(0, y + hop * 0.5), 0.05, dark, alpha: s.fade, glow: 0) }
        // sál és kalap
        line(p(-0.30, head - 0.33), p(0.30, head - 0.33), 0.09, Self.red, alpha: s.fade, glow: 0.35)
        line(p(0.22, head - 0.36), p(0.32, head - 0.80), 0.075, Self.red, alpha: s.fade, glow: 0.35)
        line(p(-0.38, head + 0.29), p(0.38, head + 0.29), 0.055, dark, alpha: s.fade, glow: 0)
        line(p(-0.10, head + 0.42), p(0.10, head + 0.42), 0.17, dark, alpha: s.fade, glow: 0)
        line(p(-0.24, head + 0.37), p(0.24, head + 0.37), 0.035, Self.gold, alpha: s.fade, glow: 0.35)
        // integető ágkezek
        line(p(-0.40, 1.45), p(-0.86, 1.72 + 0.25 * s.beat), 0.035, Self.gold * 0.7, alpha: s.fade, glow: 0.15)
        line(p(0.40, 1.45), p(0.86, 1.72 + 0.25 * s.beat), 0.035, Self.gold * 0.7, alpha: s.fade, glow: 0.15)
    }

    private mutating func gifts(_ s: Stop, side: Float) {
        for (k, (dx, size)) in [(Float(0), Float(0.95)), (1.05, 0.65), (-0.85, 0.55)].enumerated() {
            let x = side * (s.edge + 2.2) + dx, half = size / 2
            let color = Self.bulbs[(s.index / 2 + k) % 4], ribbon = Self.bulbs[(s.index / 2 + k + 1) % 4]
            func p(_ dx: Float, _ y: Float) -> SIMD3<Float> { [x + dx, y, s.z] }
            for j in 0..<4 {
                let y = size * (0.14 + 0.24 * Float(j))
                line(p(-half + 0.1, y), p(half - 0.1, y), size * 0.14, color * 0.42, alpha: s.fade, glow: 0)
            }
            polyline([p(-half, 0), p(-half, size), p(half, size), p(half, 0), p(-half, 0)], 0.032, color, alpha: s.fade, glow: 0.4)
            line(p(0, 0), p(0, size), 0.05, ribbon, alpha: s.fade, glow: 0.3)
            for d: Float in [-1, 1] {
                polyline([p(0, size), p(d * 0.24, size + 0.24), p(d * 0.30, size + 0.06), p(0, size)], 0.032, ribbon,
                         alpha: s.fade, glow: 0.35)
            }
        }
    }

    private mutating func circle(_ c: SIMD3<Float>, _ radius: Float, _ width: Float, _ color: SIMD3<Float>,
                                 alpha: Float, glow: Float, squash: Float = 1) {
        polyline((0...20).map { k in
            let a = Float(k) / 20 * 2 * .pi
            return c + [cos(a) * radius * squash, sin(a) * radius, 0]
        }, width, color, alpha: alpha, glow: glow)
    }

    private mutating func bauble(_ s: Stop, side: Float) {
        let r: Float = 0.95, c = SIMD3<Float>(side * (s.edge + 2.2), r + 0.05, s.z)
        let color = Self.bulbs[(s.index / 4) % 3 == 0 ? 2 : (s.index / 4) % 3 == 1 ? 0 : 3]
        line(c, c, r, color * 0.40, alpha: s.fade, glow: 0.4)
        circle(c, r, 0.045, color, alpha: s.fade, glow: 0.45)
        flake(c, radius: 0.62 + 0.05 * s.beat, width: 0.045, color: Self.snow, alpha: s.fade, glow: 0.5)
        line(c + [-0.12, r + 0.08, 0], c + [0.12, r + 0.08, 0], 0.10, Self.gold, alpha: s.fade, glow: 0.3)
        circle(c + [0, r + 0.30, 0], 0.13, 0.03, Self.gold, alpha: s.fade, glow: 0.3)
    }

    /// Színes izzók egy vonal mentén; lassan, egymás után erősödnek fel, nem villognak.
    private mutating func bulbs(_ points: [SIMD3<Float>], _ s: Stop, size: Float, colors: [SIMD3<Float>]) {
        for (k, p) in points.enumerated() {
            let shine = 0.75 + 0.25 * sin(s.time * 1.8 + Float(k) * 1.3)
            line(p, p, size, colors[(k + abs(s.index)) % colors.count], alpha: s.fade * shine, glow: 0.45)
        }
    }

    private mutating func garlandArch(_ s: Stop) {
        let points = arc(s, width: s.edge + 1.1, height: 5.9, steps: 16)
        polyline(points, 0.17, Self.green * 0.42, alpha: s.fade * 0.95, glow: 0.1)
        polyline(points, 0.03, Self.green, alpha: s.fade * 0.6, glow: 0.2)
        let middles = zip(points, points.dropFirst()).flatMap { a, b in [a, (a + b) / 2] }
        bulbs(middles, s, size: 0.085, colors: Self.bulbs)
        // csillag a tetején, alatta hópehely
        let c = SIMD3<Float>(0, 6.75, s.z)
        let star: [SIMD3<Float>] = (0...10).map { k in
            let a = Float(k) / 10 * 2 * .pi + .pi / 2, r: Float = (k % 2 == 0 ? 0.62 : 0.26) * (1 + 0.10 * s.beat)
            return c + [cos(a) * r, sin(a) * r, 0]
        }
        line(c, c, 0.24, Self.gold, alpha: s.fade, glow: 0.4)
        polyline(star, 0.05, Self.gold, alpha: s.fade, glow: 0.6)
        flake(c - [0, 1.65, 0], radius: 0.48, width: 0.035, color: Self.snow, alpha: s.fade, glow: 0.5)
    }

    private mutating func lanterns(_ s: Stop) {
        for side: Float in [-1, 1] {
            let x = side * (s.edge + 0.75)
            func p(_ dx: Float, _ y: Float) -> SIMD3<Float> { [x + dx, y, s.z] }
            line(p(0, 0), p(0, 2.9), 0.055, Self.ice * 0.45, alpha: s.fade, glow: 0.1)
            line(p(0, 3.2), p(0, 3.5), 0.20, Self.warm, alpha: s.fade, glow: 0.6 + 0.2 * s.beat)
            polyline([p(-0.24, 3.0), p(-0.28, 3.65), p(0, 3.95), p(0.28, 3.65), p(0.24, 3.0), p(-0.24, 3.0)], 0.032, Self.gold,
                     alpha: s.fade, glow: 0.3)
            line(p(-0.26, 3.86), p(0.26, 3.86), 0.05, Self.snow, alpha: s.fade * 0.9, glow: 0.1)
        }
    }

    private mutating func lightSphere(_ s: Stop, side: Float) {
        let r: Float = 1.35, c = SIMD3<Float>(side * (s.edge + 3.4), r, s.z)
        for k in 0..<4 {
            circle(c, r, 0.026, Self.gold, alpha: s.fade * 0.85, glow: 0.4,
                   squash: abs(cos(s.time * 0.25 + Float(k) * .pi / 4)))
        }
        for y: Float in [-0.55, 0, 0.55] {
            let half = r * (1 - y * y).squareRoot()
            line(c + [-half, y * r, 0], c + [half, y * r, 0], y == 0 ? 0.06 : 0.026, y == 0 ? Self.green : Self.gold,
                 alpha: s.fade * 0.85, glow: 0.4)
        }
    }

    /// Üvegtetős karácsonyi vagon: bordák, fényfüzérek, ablakok és koszorúk.
    private mutating func carriage(_ s: Stop) {
        let w = s.edge + 1.5, h: Float = 5.6, step = Float(Road.metresPerBeat)
        let far = s.z + step
        // hosszanti elemek a következő bordáig
        for side: Float in [-1, 1] {
            let x = side * w
            line([x, 0.9, s.z], [x, 0.9, far], 0.05, Self.gold, alpha: s.fade * 0.8, glow: 0.3)
            line([x, h - 1.2, s.z], [x, h - 1.2, far], 0.035, Self.gold, alpha: s.fade * 0.6, glow: 0.3)
            // ablak
            polyline([[x, 1.35, s.z + 0.8], [x, 3.7, s.z + 0.8], [x, 3.7, far - 0.8], [x, 1.35, far - 0.8], [x, 1.35, s.z + 0.8]],
                     0.035, Self.ice, alpha: s.fade * 0.75, glow: 0.35)
            // piros lambéria az ablak alatt
            for y: Float in [0.12, 0.38, 0.64] {
                line([x, y, s.z + 0.15], [x, y, far - 0.15], 0.11, Self.red * 0.5, alpha: s.fade * 0.9, glow: 0.1)
            }
            // belógó fényfüzér
            for line in [Float(0.35), 0.72] {
                let top = SIMD2<Float>(x * (1 - 0.62 * (line - 0.35) / 0.37), h - 0.75 + 0.7 * (line - 0.35) / 0.37)
                let points: [SIMD3<Float>] = (0...7).map { k in
                    let t = Float(k) / 7
                    return [top.x, top.y - 0.45 * 4 * t * (1 - t), s.z + step * t]
                }
                polyline(points, 0.016, Self.gold * 0.6, alpha: s.fade * 0.7, glow: 0.1)
                bulbs(Array(points.dropLast()), s, size: 0.065, colors: line < 0.5 ? Self.bulbs : [Self.warm])
            }
        }
        let rib: [SIMD3<Float>] = [[-w, 0, s.z], [-w, h - 1.2, s.z], [-w * 0.78, h - 0.45, s.z], [-w * 0.4, h, s.z],
                                   [w * 0.4, h, s.z], [w * 0.78, h - 0.45, s.z], [w, h - 1.2, s.z], [w, 0, s.z]]
        polyline(rib, 0.12, Self.red * 0.42, alpha: s.fade * 0.9, glow: 0)
        polyline(rib, 0.04, Self.gold, alpha: s.fade * 0.9, glow: 0.35 + 0.2 * s.beat)
        // koszorú masnival minden második bordán
        guard s.index % 2 == 0 else { return }
        for side: Float in [-1, 1] {
            let c = SIMD3<Float>(side * (w - 0.35), 3.1, s.z)
            circle(c, 0.42, 0.10, Self.green * 0.7, alpha: s.fade, glow: 0.3)
            for d: Float in [-1, 1] {
                polyline([c - [0, 0.42, 0], c + [d * 0.24, -0.24, 0], c + [d * 0.26, -0.56, 0], c - [0, 0.42, 0]], 0.04, Self.red,
                         alpha: s.fade, glow: 0.35)
            }
        }
    }
}
