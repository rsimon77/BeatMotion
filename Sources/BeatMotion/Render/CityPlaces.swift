import BeatCore
import Foundation

/// Helyszínek: párizsi utca, holdfényes város, aranytorony, cukorország, fényalagút.
extension World {
    // skyTop, skyLow, glow, sunTop, sunBottom, grid, silhouette
    static let cityPalettes: [Place: Palette] = [
        .parisStreet: Palette("párizsi utca", [0x2F8BE0, 0xC4E6FF, 0xEAF2FF, 0xFFF6D0, 0xFFC76B, 0x8C93A8, 0x716E86]),
        .moonCity: Palette("holdfényes város", [0x050828, 0x1B1F6B, 0xB04FE0, 0xFFFBE0, 0xBFD0FF, 0x27E0FF, 0x0A0C2A]),
        .goldenTower: Palette("aranytorony", [0x1A0B36, 0x5A2A7C, 0xC08A70, 0xFFE48A, 0xE89A1C, 0xFFC445, 0x2A1438]),
        .candyLand: Palette("cukorország", [0x7FD0FF, 0xFFC4E6, 0xFFE4F6, 0xFFF7C2, 0xFF7FBF, 0xFFFFFF, 0x8A6292]),
        .lightTunnel: Palette("fényalagút", [0x07020F, 0x14061F, 0x8A4BE0, 0xFFFFFF, 0x2C6BFF, 0x5A5AD0, 0x0C0616]),
    ]
}

extension NeonComposer {
    /// Egy ütésnyi hely út menti díszlete.
    mutating func cityStop(_ s: Stop, place: World.Place, palette: World.Palette) {
        switch place {
        case .parisStreet: cityParis(s)
        case .moonCity: cityMoon(s)
        case .goldenTower: cityGolden(s)
        case .candyLand: cityCandy(s)
        case .lightTunnel: cityTunnel(s)
        default: break
        }
    }

    private static func cityColor(_ v: UInt32) -> SIMD3<Float> {
        SIMD3(Float(v >> 16 & 255), Float(v >> 8 & 255), Float(v & 255)) / 255
    }

    /// Tömör folt: fény és udvar nélkül.
    private mutating func cityBar(_ a: SIMD3<Float>, _ b: SIMD3<Float>, _ r: Float, _ c: UInt32, _ alpha: Float) {
        line(a, b, r, Self.cityColor(c), alpha: alpha, glow: 0)
    }

    private mutating func cityDot(_ p: SIMD3<Float>, _ r: Float, _ c: UInt32, _ alpha: Float, glow: Float = 0) {
        line(p, p, r, Self.cityColor(c), alpha: alpha, glow: glow)
    }

    // MARK: Párizs

    private mutating func cityParis(_ s: Stop) {
        for side: Float in [-1, 1] {
            if s.index % 2 == 0 {
                // jobbra a csatorna túlpartján állnak a házak
                cityHouse(s, side: side, near: s.edge + (side < 0 ? 1.7 : 5.4), variant: (s.index / 2 + (side < 0 ? 0 : 1)) % 3)
            } else if side < 0 {
                cityTree(s, x: -(s.edge + 1.5))
            }
            if (side > 0 && s.index % 2 == 1) || (side < 0 && s.index % 4 == 3) {
                cityLamp(s, x: side * (s.edge + 0.95), side: side)
            }
        }
    }

    private mutating func cityHouse(_ s: Stop, side: Float, near: Float, variant: Int) {
        let a = s.fade
        let wall: [UInt32] = [0xEAD7AE, 0xF2E3C2, 0xDCC39A]
        let awning: [UInt32] = [0xC8453F, 0x2F7A5C, 0x33589A]
        let h: Float = [4.6, 5.4, 4.1][variant]
        func p(_ dx: Float, _ y: Float) -> SIMD3<Float> { [side * (near + dx), y, s.z] }
        for k in 0..<5 {
            let dx = 0.45 + Float(k) * 0.55
            cityBar(p(dx, 0.45), p(dx, h - 0.45), 0.45, wall[variant], a)
        }
        cityBar(p(0.12, 0.14), p(2.98, 0.14), 0.15, 0x8F8373, a)
        // manzárdtető: felfelé keskenyedő szürke sávok
        for k in 0..<4 {
            let t = Float(k), inset = 0.1 + t * 0.17
            cityBar(p(inset + 0.15, h + 0.14 + t * 0.27), p(3.1 - inset - 0.15, h + 0.14 + t * 0.27), 0.18,
                    k == 3 ? 0x7F8AA0 : 0x5D677E, a)
        }
        cityBar(p(0.75, h + 1.0), p(0.75, h + 1.55), 0.13, 0xB5654A, a)
        cityBar(p(2.35, h + 1.0), p(2.35, h + 1.4), 0.13, 0xB5654A, a)
        // manzárdablak
        cityBar(p(1.55, h + 0.35), p(1.55, h + 0.6), 0.22, 0xF4EBD6, a)
        cityBar(p(1.55, h + 0.38), p(1.55, h + 0.56), 0.11, 0x2E4260, a)
        cityBar(p(0, h - 0.02), p(3.1, h - 0.02), 0.09, 0xFFF4DC, a)
        cityBar(p(0, 1.95), p(3.1, 1.95), 0.07, 0xFFF4DC, a)
        let floors = variant == 2 ? 1 : 2
        for f in 0..<floors {
            let y = 2.45 + Float(f) * 1.35
            for k in 0..<3 {
                let dx = 0.6 + Float(k) * 0.95
                cityBar(p(dx, y), p(dx, y + 0.62), 0.19, 0x3D5576, a)
                cityBar(p(dx - 0.26, y - 0.2), p(dx + 0.26, y - 0.2), 0.045, 0x3A3A48, a)
            }
        }
        // üzlet: kirakat, ajtó, csíkos ponyva
        cityBar(p(0.75, 0.55), p(0.75, 1.15), 0.38, 0x5B7B98, a)
        cityBar(p(2.25, 0.3), p(2.25, 1.15), 0.3, 0x6E4632, a)
        for k in 0..<8 {
            let dx = 0.22 + Float(k) * 0.38
            cityBar(p(dx, 1.78), [side * (near + dx), 1.38, s.z - 0.45], 0.19, k % 2 == 0 ? awning[variant] : 0xFFF6E8, a)
        }
    }

    private mutating func cityTree(_ s: Stop, x: Float) {
        let a = s.fade, sway = 0.05 * sin(s.time * 0.7 + Float(s.index))
        cityBar([x, 0, s.z], [x, 2.2, s.z], 0.13, 0x6B4A34, a)
        let leaves: [(Float, Float, Float, UInt32)] = [
            (0, 2.9, 0.85, 0x3E8A46), (-0.55, 2.6, 0.55, 0x3E8A46), (0.6, 2.65, 0.55, 0x357A3E),
            (0.1, 3.55, 0.6, 0x55A350), (-0.3, 3.2, 0.5, 0x6DB85A), (0.3, 3.05, 0.35, 0x80C864),
        ]
        for (dx, y, r, c) in leaves { cityDot([x + dx + sway, y, s.z], r, c, a) }
        cityBar([x - 0.45, 0.12, s.z], [x + 0.45, 0.12, s.z], 0.13, 0x8A8578, a)
    }

    private mutating func cityLamp(_ s: Stop, x: Float, side: Float) {
        let a = s.fade, c: UInt32 = 0x23303A
        cityBar([x, 0, s.z], [x, 3.4, s.z], 0.07, c, a)
        cityBar([x, 0, s.z], [x, 0.5, s.z], 0.14, c, a)
        for d: Float in [-0.38, 0.38] {
            cityBar([x, 3.0, s.z], [x + d, 3.3, s.z], 0.045, c, a)
            cityDot([x + d, 3.52, s.z], 0.17, 0xFFE9A8, a, glow: 0.35)
            cityBar([x + d - 0.16, 3.72, s.z], [x + d + 0.16, 3.72, s.z], 0.05, c, a)
        }
        cityDot([x, 3.62, s.z], 0.09, c, a)
        // virágkosár
        cityDot([x, 2.35, s.z], 0.24, 0x3E8A46, a)
        cityDot([x - 0.17, 2.45, s.z], 0.09, 0xE8607A, a)
        cityDot([x + 0.15, 2.52, s.z], 0.09, 0xF6B844, a)
    }

    // MARK: holdfényes város

    private mutating func cityMoon(_ s: Stop) {
        let neons: [UInt32] = [0xFF3FB4, 0x2FE4FF, 0x9C6BFF, 0xFFC94A]
        for side: Float in [-1, 1] {
            let k = (s.index + (side < 0 ? 0 : 2)) % 4
            let near = s.edge + (s.index % 2 == 0 ? 2.5 : 4.0)
            let h: Float = [6.4, 5.2, 7.8, 5.8][k]
            let neon = Self.cityColor(neons[(s.index + (side < 0 ? 0 : 1)) % 4])
            let other = Self.cityColor(neons[(s.index + (side < 0 ? 2 : 3)) % 4])
            let a = s.fade
            func p(_ dx: Float, _ y: Float, _ dz: Float = 0) -> SIMD3<Float> { [side * (near + dx), y, s.z + dz] }
            for i in 0..<3 {
                let dx = 0.55 + Float(i) * 0.7
                cityBar(p(dx, 0.55), p(dx, h - 0.5), 0.55, i == 0 ? 0x171A4A : 0x0E1036, a)
            }
            polyline([p(0, 0), p(0, h), p(2.5, h), p(2.5, 0)], 0.035, neon, alpha: a * 0.9, glow: 0.5)
            // lépcsős tető és antenna
            polyline([p(0.5, h), p(0.5, h + 0.55), p(1.9, h + 0.55), p(1.9, h)], 0.03, neon, alpha: a * 0.7, glow: 0.4)
            line(p(1.2, h + 0.55), p(1.2, h + 1.7), 0.035, other, alpha: a * 0.8, glow: 0.4)
            // ablakok
            var y: Float = 1.0
            var row = 0
            while y < h - 0.5 && row < 7 {
                let on = (s.index * 7 + row * 3 + k) % 5
                let light = Self.cityColor(on % 2 == 0 ? 0x7FD8FF : 0xFFD58A)
                for col in 0..<2 {
                    let dx = 0.55 + Float(col) * 0.95 + (on > 2 ? 0.25 : 0)
                    line(p(dx, y), p(dx + 0.32, y), 0.11, light, alpha: a * ((on + col) % 4 == 0 ? 0.25 : 0.85), glow: 0)
                }
                y += 0.85
                row += 1
            }
            cityBar(p(0.1, 0.16), p(2.4, 0.16), 0.17, 0x0E1036, a)
            // függőleges cégtábla elvont jelekkel
            let top = min(h - 0.5, 5.4), bottom = top - 3.2, cx: Float = -0.35
            cityBar(p(cx, bottom + 0.3, -0.2), p(cx, top - 0.3, -0.2), 0.36, 0x14082C, a)
            polyline([p(cx - 0.38, bottom, -0.2), p(cx - 0.38, top, -0.2), p(cx + 0.38, top, -0.2),
                      p(cx + 0.38, bottom, -0.2), p(cx - 0.38, bottom, -0.2)], 0.045, other, alpha: a, glow: 0.55 + 0.15 * s.beat)
            for j in 0..<3 {
                let y = top - 0.6 - Float(j) * 1.0
                switch (s.index + j + k) % 3 {
                case 0:
                    polyline((0...6).map { i in
                        let t = Float(i) / 6 * 2 * .pi
                        return p(cx + cos(t) * 0.22, y + sin(t) * 0.22, -0.25)
                    }, 0.04, neon, alpha: a, glow: 0.4)
                case 1:
                    polyline([p(cx - 0.22, y - 0.2, -0.25), p(cx, y + 0.25, -0.25), p(cx + 0.22, y - 0.2, -0.25),
                              p(cx - 0.22, y - 0.2, -0.25)], 0.04, neon, alpha: a, glow: 0.4)
                default:
                    polyline([p(cx - 0.2, y + 0.25, -0.25), p(cx + 0.2, y + 0.08, -0.25), p(cx - 0.2, y - 0.08, -0.25),
                              p(cx + 0.2, y - 0.25, -0.25)], 0.04, neon, alpha: a, glow: 0.4)
                }
            }
            // alsó fénycsík a nedves járdán
            line([side * (s.edge + 0.9), 0.04, s.z - 1.6], [side * (s.edge + 0.9), 0.04, s.z + 1.6], 0.05, neon, alpha: a * 0.8, glow: 0.6)
        }
    }

    // MARK: aranytorony

    private mutating func cityGolden(_ s: Stop) {
        let a = s.fade
        let dark: UInt32 = 0x8A5210, mid: UInt32 = 0xC9871C, light: UInt32 = 0xF2BE48, shine: UInt32 = 0xFFEBA6
        for side: Float in [-1, 1] {
            let x = side * (s.edge + 1.55)
            func p(_ dx: Float, _ y: Float, _ dz: Float = 0) -> SIMD3<Float> { [x + dx, y, s.z + dz] }
            // hengeres oszloptörzs: sötét szélek, világos közép, fényes csík
            cityBar(p(0, 0.8), p(0, 5.0), 0.46, dark, a)
            cityBar(p(-0.05, 0.8), p(-0.05, 5.0), 0.34, mid, a)
            cityBar(p(-0.12, 0.8), p(-0.12, 5.0), 0.19, light, a)
            cityBar(p(-0.17, 0.9), p(-0.17, 4.9), 0.055, shine, a)
            cityBar(p(0.2, 0.9), p(0.2, 4.9), 0.035, dark, a)
            // lábazat
            cityBar(p(-0.5, 0.18), p(0.5, 0.18), 0.2, mid, a)
            cityBar(p(-0.42, 0.52), p(0.42, 0.52), 0.17, light, a)
            cityBar(p(-0.46, 0.85), p(0.46, 0.85), 0.08, shine, a)
            // fejezet csigákkal
            cityBar(p(-0.45, 4.9), p(0.45, 4.9), 0.09, shine, a)
            cityBar(p(-0.42, 5.2), p(0.42, 5.2), 0.24, mid, a)
            for d: Float in [-1, 1] {
                cityDot(p(d * 0.6, 5.22), 0.24, light, a)
                cityDot(p(d * 0.6, 5.22), 0.09, dark, a)
            }
            cityBar(p(-0.72, 5.56), p(0.72, 5.56), 0.13, light, a)
            cityBar(p(-0.72, 5.68), p(0.72, 5.68), 0.04, shine, a)
            if s.index % 2 == 0 {
                // bordó zászló aranyszegéllyel
                let bx = -side * 0.1, wave = 0.07 * sin(s.time * 0.9 + Float(s.index))
                cityBar(p(bx, 2.5, -0.55), p(bx + wave, 4.2, -0.55), 0.34, 0x8E1C3C, a)
                for d: Float in [-0.34, 0.34] {
                    line(p(bx + d + wave, 4.4, -0.6), p(bx + d, 2.4, -0.6), 0.035, Self.cityColor(light), alpha: a, glow: 0.2)
                    line(p(bx + d, 2.4, -0.6), p(bx, 1.85, -0.6), 0.045, Self.cityColor(light), alpha: a, glow: 0.2)
                }
                cityDot(p(bx, 3.35, -0.62), 0.14, light, a, glow: 0.3)
            } else {
                // láncon függő lámpás
                let swing = 0.1 * sin(s.time * 0.8 + Float(s.index) * 1.7)
                let lx = -side * 0.85
                cityBar(p(-side * 0.3, 4.75), p(lx, 4.75), 0.045, mid, a)
                cityBar(p(lx, 4.75), p(lx + swing, 3.8), 0.022, mid, a)
                let c = p(lx + swing, 3.35)
                line(c - [0, 0.12, 0], c + [0, 0.12, 0], 0.25, Self.cityColor(0xFFC860), alpha: a, glow: 0.55 + 0.15 * s.beat)
                cityBar(c + [-0.3, 0.42, -0.05], c + [0.3, 0.42, -0.05], 0.07, light, a)
                cityBar(c + [-0.2, -0.42, -0.05], c + [0.2, -0.42, -0.05], 0.07, light, a)
                cityBar(c + [0, -0.4, -0.08], c + [0, 0.4, -0.08], 0.025, dark, a)
            }
        }
        if s.index % 2 == 0 {
            // boltív az út fölött
            let w = s.edge + 1.55
            let arch: [SIMD3<Float>] = (0...12).map { k in
                let t = Float(k) / 12 * .pi
                return [-w * cos(t), 5.7 + 1.9 * sin(t), s.z]
            }
            polyline(arch, 0.17, Self.cityColor(mid), alpha: a, glow: 0)
            polyline(arch.map { $0 - [0, 0.1, 0.05] }, 0.05, Self.cityColor(shine), alpha: a, glow: 0.15)
            cityDot([0, 7.6, s.z - 0.1], 0.34, light, a, glow: 0.4)
            cityDot([0, 7.6, s.z - 0.15], 0.15, 0xB0183E, a)
        }
    }

    // MARK: cukorország

    private mutating func cityCandy(_ s: Stop) {
        for side: Float in [-1, 1] {
            let k = (s.index + (side < 0 ? 0 : 2)) % 4
            let x = side * (s.edge + 1.9 + (k % 2 == 0 ? 0 : 0.5))
            switch k {
            case 0: cityLollipop(s, x: x, hue: (s.index / 2) % 3)
            case 1:
                cityCane(s, x: x, side: side)
                cityGumdrop(s, x: x + side * 1.6, c: 0x63D68A, r: 0.7)
            case 2: cityCone(s, x: x, flavor: (s.index / 2) % 3)
            default:
                cityGumdrop(s, x: x - side * 0.3, c: 0xFFA23E, r: 0.75)
                cityGumdrop(s, x: x + side * 1.1, c: 0xB878F0, r: 1.0)
                cityLollipop(s, x: x + side * 2.6, hue: (s.index / 2 + 1) % 3)
            }
        }
    }

    private mutating func cityLollipop(_ s: Stop, x: Float, hue: Int) {
        let a = s.fade, body: [UInt32] = [0xFF4F8E, 0x2FB8F0, 0x8FD43C]
        let c = SIMD3<Float>(x, 3.9 + 0.08 * s.beat, s.z), r: Float = 1.15
        cityBar([x, 0, s.z], [x, c.y - 0.9, s.z], 0.11, 0xFFF8F0, a)
        cityDot(c, r + 0.1, 0xFFFFFF, a)
        cityDot(c, r, body[hue], a)
        let turn = s.time * 0.25
        let spiral: [SIMD3<Float>] = (0...22).map { i in
            let t = Float(i) / 22
            let angle = t * 5.0 * .pi + turn
            return c + [cos(angle) * r * 0.9 * t, sin(angle) * r * 0.9 * t, -0.05]
        }
        polyline(spiral, 0.11, Self.cityColor(0xFFF4FA), alpha: a, glow: 0)
        // masni
        for d: Float in [-1, 1] {
            cityBar([x, c.y - 1.45, s.z - 0.1], [x + d * 0.45, c.y - 1.3, s.z - 0.1], 0.13, 0xFFD23C, a)
        }
    }

    private mutating func cityCane(_ s: Stop, x: Float, side: Float) {
        var points: [SIMD3<Float>] = (0...7).map { [x, Float($0) * 0.5, s.z] }
        for i in 1...8 {
            let t = Float(i) / 8 * .pi
            points.append([x - side * 0.65 * (1 - cos(t)), 3.5 + 0.65 * sin(t), s.z])
        }
        points.append([x - side * 1.3, 3.1, s.z])
        polyline(points, 0.23, Self.cityColor(0xFFFFFF), alpha: s.fade, glow: 0)
        // ferde piros csíkok
        for (p, q) in zip(points, points.dropFirst()) {
            let d = q - p, n = SIMD3<Float>(-d.y, d.x, 0) / max(0.001, (d.x * d.x + d.y * d.y).squareRoot()) * 0.17
            let m = (p + q) / 2, along = d * 0.22
            cityBar(m - n - along - [0, 0, 0.05], m + n + along - [0, 0, 0.05], 0.085, 0xE8283C, s.fade)
        }
    }

    private mutating func cityGumdrop(_ s: Stop, x: Float, c: UInt32, r: Float) {
        let a = s.fade, h = r * 0.75
        cityBar([x, r * 0.55, s.z], [x, h + r * 0.25, s.z], r * 0.8, c, a)
        cityBar([x - r * 0.45, r * 0.4, s.z], [x + r * 0.45, r * 0.4, s.z], r * 0.42, c, a)
        cityBar([x - r * 0.45, h + r * 0.2, s.z - 0.05], [x - r * 0.2, h + r * 0.65, s.z - 0.05], r * 0.09, 0xFFFFFF, a * 0.7)
        for k in 0..<7 {
            let u = Float((k * 37 + s.index * 11) % 19) / 19, v = Float((k * 53 + 7) % 17) / 17
            cityDot([x + (u - 0.5) * r * 1.3, r * 0.3 + v * r * 1.1, s.z - 0.08], 0.04, 0xFFFFFF, a * 0.85)
        }
    }

    private mutating func cityCone(_ s: Stop, x: Float, flavor: Int) {
        let a = s.fade
        // tölcsér: alul hegyes, fölfelé szélesedő
        for k in 0..<9 {
            let t = Float(k) / 8, w = 0.04 + 0.62 * t, y = 0.1 + t * 2.2
            cityBar([x - w, y, s.z], [x + w, y, s.z], 0.17, 0xE0A458, a)
        }
        for d: Float in [-1, 1] {
            cityBar([x + d * 0.08, 0.15, s.z - 0.02], [x + d * 0.68, 2.3, s.z - 0.02], 0.11, 0xE0A458, a)
        }
        for d: Float in [-0.4, 0.05, 0.5] {
            cityBar([x + d * 0.2, 0.3, s.z - 0.05], [x + d + 0.25, 2.25, s.z - 0.05], 0.025, 0xA8692E, a)
            cityBar([x - d * 0.2, 0.3, s.z - 0.05], [x - d - 0.25, 2.25, s.z - 0.05], 0.025, 0xA8692E, a)
        }
        let scoops: [[UInt32]] = [[0xFF86B8, 0xFFF0C8], [0x8CE8C8, 0xFF86B8], [0x9C6A48, 0x8CE8C8]]
        cityDot([x, 2.85, s.z - 0.1], 0.82, scoops[flavor][0], a)
        for d: Float in [-0.55, -0.1, 0.4] { cityDot([x + d, 2.4, s.z - 0.12], 0.2, scoops[flavor][0], a) }
        cityDot([x, 3.85, s.z - 0.15], 0.62, scoops[flavor][1], a)
        cityDot([x - 0.22, 4.05, s.z - 0.2], 0.12, 0xFFFFFF, a * 0.6)
        cityDot([x + 0.05, 4.6 + 0.06 * s.beat, s.z - 0.2], 0.23, 0xE8203C, a)
        cityBar([x + 0.05, 4.75, s.z - 0.2], [x + 0.35, 5.15, s.z - 0.2], 0.03, 0x4C8A3A, a)
    }

    // MARK: fényalagút

    private mutating func cityTunnel(_ s: Stop) {
        let red = Self.cityColor(0xFF2450), blue = Self.cityColor(0x2468FF)
        let w = s.edge + 1.5
        let square = s.index % 2 == 1
        for side: Float in [-1, 1] {
            let tint = side < 0 ? red : blue
            func at(_ x: Float, _ y: Float, _ z: Float = 0) -> SIMD3<Float> { [side * x, y, s.z + z] }
            let shape: [SIMD3<Float>] = square
                ? [at(0.12, 7.3), at(w + 0.5, 7.3), at(w + 0.5, 0.05)]
                : [at(0.12, 7.6), at(w - 1.0, 7.6), at(w + 1.3, 3.8), at(w - 0.1, 0.05)]
            polyline(shape, 0.11, tint, alpha: s.fade, glow: 0.45 + 0.35 * s.beat)
            let outer = shape.map { p -> SIMD3<Float> in [p.x * 1.18, p.y * 1.1 + 0.1, p.z] }
            polyline(outer, 0.05, tint, alpha: s.fade * 0.55, glow: 0.4)
            // hosszanti fénycsíkok a következő keretig
            line(at(w + (square ? 0.5 : 1.3), square ? 2.2 : 3.8, 0.8), at(w + (square ? 0.5 : 1.3), square ? 2.2 : 3.8, 5.2),
                 0.045, tint, alpha: s.fade * (0.45 + 0.35 * s.beat), glow: 0.5)
            line(at(w - 1.0, 7.6, 0.8), at(w - 1.0, 7.6, 5.2), 0.035, tint, alpha: s.fade * 0.4, glow: 0.4)
            // csomópontok
            for p in shape.dropFirst().dropLast() { line(p, p, 0.2, tint, alpha: s.fade, glow: 0.6) }
        }
    }
}

/// A helyszínek ege és talaja. `q`: x középről, y a horizonttól fölfelé, a képmagasság felében mérve.
let cityPlacesShader = """
static float cityFill(float d, float aa) { return 1 - smoothstep(-aa, aa, d); }

static float cityBox(float2 p, float2 c, float2 h) {
    float2 d = abs(p - c) - h;
    return length(max(d, 0.0)) + min(max(d.x, d.y), 0.0);
}

static float cityNoise(float2 p) {
    float2 i = floor(p), f = fract(p);
    f = f * f * (3 - 2 * f);
    return mix(mix(hash2(i), hash2(i + float2(1, 0)), f.x), mix(hash2(i + float2(0, 1)), hash2(i + float2(1, 1)), f.x), f.y);
}

static float cityFbm(float2 p) {
    return 0.5 * cityNoise(p) + 0.27 * cityNoise(p * 2.1 + 3.7) + 0.15 * cityNoise(p * 4.3 + 9.1) + 0.08 * cityNoise(p * 8.9);
}

static float3 cityParisSky(float2 q, constant Uniforms& u) {
    float aa = 2.0 / u.res.y, t = u.misc.x;
    float3 col = mix(u.skyLow.rgb, u.skyTop.rgb, smoothstep(0.0, 0.55, q.y));
    // nap
    float sun = length(q - float2(-0.95, 0.47));
    col += float3(1.0, 0.85, 0.45) * exp(-sun * 7.0) * 0.55;
    col = mix(col, float3(1.0, 0.97, 0.78), cityFill(sun - 0.075, aa));
    // lassan úszó felhők
    float2 cp = float2(q.x * 2.4 + t * 0.025, q.y * 6.0);
    float n = cityFbm(cp);
    float lit = cityFbm(cp + float2(0.0, 0.35));
    float cloud = smoothstep(0.50, 0.66, n) * smoothstep(0.14, 0.26, q.y);
    col = mix(col, mix(float3(1.0), float3(0.80, 0.86, 0.96), smoothstep(0.45, 0.75, lit)), cloud * 0.95);

    // torony a távolban
    float y = q.y, x = abs(q.x);
    float3 iron = float3(0.40, 0.33, 0.36);
    if (y < 0.56 && x < 0.2) {
        float w = 0.150 * exp(-y * 7.0) + 0.012 * (1 - smoothstep(0.3, 0.47, y));
        float d = x - w;
        float arch = length(float2(q.x / 0.085, y / 0.085)) - 1.0;
        float body = cityFill(d, aa) * (1 - cityFill(arch * 0.085, aa)) * step(y, 0.47);
        float lattice = min(abs(fract((q.x + y) * 45.0) - 0.5), abs(fract((q.x - y) * 45.0) - 0.5));
        float open = smoothstep(0.12, 0.28, lattice) * smoothstep(0.012, 0.03, w - x) * 0.45;
        col = mix(col, iron, body * (1 - open));
        col = mix(col, iron, cityFill(cityBox(q, float2(0, 0.105), float2(0.092, 0.010)), aa));
        col = mix(col, iron, cityFill(cityBox(q, float2(0, 0.235), float2(0.049, 0.008)), aa));
        col = mix(col, iron, cityFill(cityBox(q, float2(0, 0.465), float2(0.017, 0.012)), aa));
        col = mix(col, iron, cityFill(segment(q, float2(0, 0.47), float2(0, 0.55)) - 0.0035, aa));
    }

    // krémszínű házsorok manzárdtetővel, két mélységben
    for (int layer = 0; layer < 2; layer++) {
        float fl = float(layer);
        float width = layer == 0 ? 0.15 : 0.21;
        float shifted = q.x + fl * 0.071;
        float i = floor(shifted / width);
        float cx = (i + 0.5) * width - fl * 0.071;
        float away = abs(cx);
        if (away < (layer == 0 ? 0.24 : 0.5)) continue;
        float r = hash1(i * 3.1 + fl * 17);
        float grow = smoothstep(0.2, 1.5, away);
        float h = (layer == 0 ? 0.075 : 0.055) + grow * (layer == 0 ? 0.13 : 0.09) + 0.025 * r;
        float lx = q.x - cx, half_ = width * 0.485;
        if (abs(lx) > half_) continue;
        float roof = 0.028 + 0.022 * grow;
        float3 stone = mix(float3(0.93, 0.84, 0.66), float3(0.98, 0.92, 0.80), r);
        stone = mix(stone, u.skyLow.rgb, layer == 0 ? 0.35 : 0.08);
        if (q.y < h) {
            col = stone;
            float2 w = float2(lx / width * 4.0 + 0.5, q.y / 0.034);
            float2 wf = fract(w);
            if (abs(wf.x - 0.5) < 0.22 && wf.y > 0.25 && wf.y < 0.82 && q.y < h - 0.012) col = mix(stone, float3(0.24, 0.34, 0.50), 0.8);
            if (abs(q.y - h + 0.006) < 0.004) col = float3(1.0, 0.96, 0.86);
            col *= 1 - 0.12 * step(half_ - 0.008, lx);
        } else if (q.y < h + roof && abs(lx) < half_ - (q.y - h) * 0.55) {
            col = mix(float3(0.38, 0.43, 0.55), u.skyLow.rgb, layer == 0 ? 0.3 : 0.05);
            if (cityBox(float2(lx, q.y), float2(0, h + roof * 0.45), float2(0.009, roof * 0.28)) < 0) col = float3(0.95, 0.9, 0.8);
        }
        float chimney = cityBox(float2(lx, q.y), float2(half_ * (r - 0.5), h + roof + 0.008), float2(0.007, 0.012));
        col = mix(col, float3(0.70, 0.40, 0.30), cityFill(chimney, aa));
    }
    // fasor a házak előtt
    float ti = floor(q.x / 0.075);
    for (int j = -1; j <= 1; j++) {
        float i = ti + float(j);
        float cx = (i + 0.5) * 0.075;
        if (abs(cx) < 0.2) continue;
        float r = 0.020 + 0.018 * hash1(i);
        float d = length(q - float2(cx, r * 0.6)) - r;
        float3 leaf = mix(float3(0.24, 0.52, 0.28), float3(0.45, 0.68, 0.34), smoothstep(-r, r, q.y - r * 0.6));
        col = mix(col, leaf, cityFill(d, aa));
    }
    return col;
}

static float3 cityMoonSky(float2 q, float2 frag, constant Uniforms& u) {
    float aa = 2.0 / u.res.y, t = u.misc.x;
    float3 col = mix(u.skyLow.rgb, u.skyTop.rgb, smoothstep(0.0, 0.55, q.y));
    float cell = u.res.y / 45.0;
    float2 g = floor(frag / cell);
    float h = hash2(g);
    if (h > 0.90) {
        float2 c = (g + 0.2 + 0.6 * float2(hash2(g + 3.1), hash2(g + 7.7))) * cell;
        float r = u.res.y * 0.0016;
        col += float3(0.8, 0.85, 1.0) * (1 - smoothstep(r * 0.4, r * 1.5, length(frag - c))) * (0.6 + 0.3 * sin(t * (0.6 + h) + h * 40));
    }
    // óriás telihold
    float2 m = q - float2(0, 0.335);
    float d = length(m), radius = 0.30;
    col += float3(0.55, 0.62, 1.0) * exp(-max(d - radius, 0.0) * 8.0) * (0.42 + 0.06 * u.misc.y);
    if (d < radius + aa) {
        float2 n = m / radius;
        float3 moon = float3(1.0, 0.96, 0.84);
        moon *= 1 - 0.26 * smoothstep(0.46, 0.68, cityFbm(n * 2.6 + 11.0));
        moon *= 0.93 + 0.12 * cityNoise(n * 14.0);
        float3 craters[9] = { float3(-0.45, 0.35, 0.17), float3(0.38, 0.52, 0.11), float3(0.55, 0.05, 0.20),
                              float3(-0.62, -0.12, 0.09), float3(0.08, 0.68, 0.07), float3(-0.12, 0.18, 0.08),
                              float3(0.20, 0.28, 0.05), float3(-0.30, 0.66, 0.06), float3(0.68, 0.40, 0.08) };
        for (int i = 0; i < 9; i++) {
            float2 p = n - craters[i].xy;
            float r = craters[i].z, len = length(p);
            if (len > r * 1.35) continue;
            float light = dot(p / max(len, 0.001), float2(-0.6, 0.6));
            moon *= 1 - 0.14 * (1 - smoothstep(r * 0.75, r, len));
            moon += float3(0.20) * exp(-pow((len - r) / (r * 0.16), 2.0)) * (0.35 - light);
        }
        moon *= 1 - 0.22 * pow(clamp(d / radius, 0.0, 1.0), 4.0);
        col = mix(col, moon, cityFill(d - radius, aa));
    }
    // vékony felhőfoszlányok a hold előtt
    float wisp = smoothstep(0.55, 0.75, cityFbm(float2(q.x * 2.0 + t * 0.02, q.y * 16.0))) * smoothstep(0.08, 0.2, q.y) * (1 - smoothstep(0.3, 0.45, q.y));
    col = mix(col, float3(0.30, 0.28, 0.66), wisp * 0.45);

    // felhőkarcolók két sorban
    for (int layer = 0; layer < 2; layer++) {
        float fl = float(layer);
        float width = layer == 0 ? 0.095 : 0.135;
        float shifted = q.x + fl * 0.043;
        float i = floor(shifted / width);
        float cx = (i + 0.5) * width - fl * 0.043;
        float away = abs(cx);
        if (away < (layer == 0 ? 0.34 : 0.55)) continue;
        float r = hash1(i * 5.3 + fl * 31), r2 = hash1(i * 1.7 + fl * 9 + 4);
        float grow = smoothstep(0.3, 1.2, away);
        float height = 0.08 + grow * (layer == 0 ? 0.30 : 0.22) * (0.35 + r) + 0.06 * r2;
        float lx = q.x - cx, half_ = width * (0.40 + 0.07 * r2);
        float3 neon = r2 < 0.34 ? float3(1.0, 0.25, 0.72) : r2 < 0.67 ? float3(0.20, 0.88, 1.0) : float3(0.62, 0.42, 1.0);
        if (r > 0.6) col = mix(col, neon * 0.6, cityFill(segment(float2(lx, q.y), float2(0, height), float2(0, height + 0.07)) - 0.0022, aa));
        if (abs(lx) < half_ && q.y < height) {
            col = layer == 0 ? mix(u.silhouette.rgb, u.skyLow.rgb, 0.55) : u.silhouette.rgb;
            float2 w = float2(lx / 0.022, q.y / 0.024);
            float2 wi = floor(w), wf = fract(w);
            float on = hash2(wi + float2(i * 7.0, fl * 3.0));
            if (on > 0.62 && wf.x > 0.22 && wf.x < 0.72 && wf.y > 0.3 && wf.y < 0.7 && q.y < height - 0.018 && abs(lx) < half_ - 0.01) {
                float3 light = on > 0.86 ? neon : float3(1.0, 0.82, 0.50);
                col = mix(col, light, layer == 0 ? 0.5 : 0.85);
            }
            float rim = min(height - q.y, half_ - abs(lx));
            col += neon * (1 - smoothstep(0.0, 0.006, rim)) * (layer == 0 ? 0.45 : 0.9);
        }
        col += neon * exp(-abs(q.y - height) * 90.0) * cityFill(abs(lx) - half_, 0.02) * 0.14;
    }

    // kastély a hold előtt
    if (abs(q.x) < 0.5 && q.y < 0.42) {
        float x = q.x, y = q.y;
        float d = y - (0.140 * (1 - smoothstep(0.12, 0.46, abs(x))) + 0.012 * cityNoise(float2(x * 30.0, 1.0)));
        d = min(d, cityBox(q, float2(0, 0.15), float2(0.20, 0.060)));
        if (abs(x) < 0.2) d = min(d, cityBox(float2(fract(x / 0.04) - 0.5, y), float2(0, 0.217), float2(0.28, 0.010)));
        // tornyok: x, fél szélesség, magasság, süveg
        float4 towers[7] = { float4(0.0, 0.045, 0.235, 0.105), float4(-0.085, 0.024, 0.200, 0.075), float4(0.092, 0.022, 0.215, 0.085),
                             float4(-0.20, 0.034, 0.185, 0.085), float4(0.205, 0.032, 0.170, 0.080), float4(-0.29, 0.022, 0.125, 0.060),
                             float4(0.295, 0.024, 0.135, 0.065) };
        for (int i = 0; i < 7; i++) {
            float4 w = towers[i];
            w.z += 0.055;
            d = min(d, cityBox(q, float2(w.x, w.z * 0.5), float2(w.y, w.z * 0.5)));
            float up = (y - w.z) / w.w;
            if (up >= -0.02 && up <= 1.0) d = min(d, abs(x - w.x) - w.y * 1.35 * (1 - clamp(up, 0.0, 1.0)));
            d = min(d, segment(q, float2(w.x, w.z + w.w), float2(w.x, w.z + w.w + 0.022)) - 0.0022);
        }
        float3 stone = float3(0.045, 0.035, 0.13);
        col = mix(col, stone, cityFill(d, aa));
        for (int i = 0; i < 7; i++) {
            float4 w = towers[i];
            w.z += 0.055;
            float win = cityBox(q, float2(w.x, w.z - 0.035), float2(0.0055, 0.011));
            col = mix(col, float3(1.0, 0.76, 0.36), cityFill(win, aa));
        }
        float gate = min(cityBox(q, float2(0, 0.130), float2(0.022, 0.025)), length(q - float2(0, 0.155)) - 0.022);
        col = mix(col, float3(1.0, 0.68, 0.30), cityFill(gate, aa) * 0.85);
    }
    col += float3(0.85, 0.25, 0.75) * exp(-q.y * 22.0) * 0.28;
    return col;
}

/// Hengeresen árnyalt arany; `x` -1…1 az oszlop keresztmetszetében.
static float3 cityGold(float x) {
    float round_ = sqrt(max(1.0 - x * x, 0.0));
    float3 col = mix(float3(0.30, 0.13, 0.06), float3(0.90, 0.60, 0.14), round_);
    return col + float3(1.0, 0.90, 0.55) * exp(-pow((x + 0.38) * 4.5, 2.0)) * 0.65;
}

static float3 cityGoldSky(float2 q, constant Uniforms& u) {
    float aa = 2.0 / u.res.y, t = u.misc.x;
    float3 col = mix(u.skyLow.rgb, u.skyTop.rgb, smoothstep(0.0, 0.55, q.y));
    float2 cp = float2(q.x * 1.9 + t * 0.03, q.y * 4.2);
    cp += float2(cityNoise(cp * 1.7 + t * 0.05), cityNoise(cp * 1.7 + 5.0)) * 0.8;
    float n = cityFbm(cp);
    col = mix(col, float3(0.09, 0.03, 0.20), smoothstep(0.40, 0.66, n) * 0.85);
    col = mix(col, float3(0.50, 0.28, 0.70), smoothstep(0.55, 0.80, cityFbm(cp * 1.6 + 7.0)) * 0.55);
    // lágy villámfény a felhők mögött: lassan erősödik és halványul
    for (int i = 0; i < 2; i++) {
        float fi = float(i);
        float ph = fract(t / (9.0 + 4.0 * fi) + 0.21 + 0.47 * fi) * (9.0 + 4.0 * fi);
        float e = smoothstep(0.0, 1.3, ph) * (1 - smoothstep(1.3, 4.2, ph));
        float2 c = float2(i == 0 ? -0.55 : 0.75, 0.40);
        float2 p = (q - c) * float2(1.0, 1.6);
        col += float3(0.62, 0.48, 0.95) * exp(-dot(p, p) * 6.0) * e * (0.25 + 0.75 * smoothstep(0.35, 0.7, n)) * 0.75;
    }

    // oszlopcsarnok boltívekkel, a szélek felé egyre magasabb
    float spacing = 0.36, ax = abs(q.x);
    if (ax > 0.40) {
        float i = floor((ax - 0.40) / spacing);
        float local = ax - 0.40 - i * spacing;
        float mid = local - spacing * 0.5;
        float height = 0.19 + 0.085 * i;
        float colx = min(local, spacing - local);
        float nextH = height + (local > spacing * 0.5 ? 0.085 : 0.0);
        float colH = local > spacing * 0.5 ? nextH : height;
        // boltív
        float ring = length(float2(mid, q.y - height)) - (spacing * 0.5 - 0.012);
        if (q.y > height && abs(ring) < 0.022) col = cityGold(ring / 0.022) * 0.95;
        float wallTop = height + spacing * 0.5 + 0.012;
        if (abs(q.y - wallTop - 0.012) < 0.016) col = cityGold((q.y - wallTop - 0.012) / 0.016 * -0.8);
        // oszlop
        float r = 0.030;
        if (colx < r && q.y < colH) {
            float side = (local < spacing * 0.5 ? local : local - spacing) / r;
            col = cityGold(side) * (1 - 0.18 * step(0.6, fract(side * 2.5)));
        }
        col = mix(col, cityGold(-0.3), cityFill(cityBox(float2(colx, q.y), float2(0, colH), float2(0.045, 0.012)), aa));
        col = mix(col, cityGold(0.2), cityFill(cityBox(float2(colx, q.y), float2(0, 0.012), float2(0.046, 0.014)), aa));
    }

    // trónterem kapuja és aranylépcső középen
    float door = max(length(q - float2(0, 0.27)) - 0.19, 0.27 - q.y);
    door = min(door, cityBox(q, float2(0, 0.135), float2(0.19, 0.135)));
    if (door < 0.06) {
        float3 inside = mix(float3(1.0, 0.72, 0.34), float3(0.42, 0.14, 0.45), smoothstep(0.02, 0.34, length(q - float2(0, 0.13))));
        col = mix(col, inside, cityFill(door, aa));
        float frame = abs(door - 0.022) - 0.022;
        col = mix(col, cityGold((door - 0.022) / 0.024), cityFill(frame, aa));
        col += float3(1.0, 0.95, 0.7) * neonLine(door - 0.052, 0.002, aa) * 0.4;
    }
    float gem = length(q - float2(0, 0.50)) - 0.028;
    col = mix(col, float3(0.75, 0.08, 0.25), cityFill(gem, aa));
    col += float3(1.0, 0.78, 0.3) * neonLine(gem, 0.006, aa);
    if (q.y < 0.15) {
        float step_ = floor(q.y / 0.025), f = fract(q.y / 0.025);
        float half_ = 0.36 - 0.042 * step_;
        if (abs(q.x) < half_) {
            col = mix(float3(0.55, 0.30, 0.07), float3(0.98, 0.72, 0.22), smoothstep(0.35, 0.75, f));
            col = mix(col, float3(1.0, 0.94, 0.66), smoothstep(0.78, 0.9, f));
            if (abs(q.x) < half_ * 0.34) col = mix(col, float3(0.55, 0.05, 0.16), 0.85);
        }
    }
    // gazdag párkány a kép tetején
    float scallop = 0.615 - 0.035 * abs(sin(q.x * 12.0));
    if (q.y > scallop) col = cityGold(-0.4 + (q.y - scallop) * 9.0) * 0.85;
    return col;
}

static float3 cityCandySky(float2 q, constant Uniforms& u) {
    float aa = 2.0 / u.res.y, t = u.misc.x;
    float3 col = mix(u.skyLow.rgb, u.skyTop.rgb, smoothstep(0.04, 0.5, q.y));
    // szivárvány
    float r = length(q - float2(0, -0.12));
    float band = (r - 0.55) / 0.15;
    if (band > 0 && band < 1) {
        float3 bands[6] = { float3(0.73, 0.56, 0.96), float3(0.45, 0.72, 1.0), float3(0.52, 0.90, 0.60),
                            float3(1.0, 0.92, 0.45), float3(1.0, 0.66, 0.36), float3(1.0, 0.42, 0.55) };
        float k = band * 6.0 - 0.5;
        int i = int(clamp(floor(k), 0.0, 4.0));
        float3 c = mix(bands[i], bands[i + 1], smoothstep(0.3, 0.7, k - float(i)));
        col = mix(col, c, smoothstep(0.0, 0.06, band) * (1 - smoothstep(0.94, 1.0, band)) * 0.93);
    }
    // vattacukor felhők
    for (int i = 0; i < 6; i++) {
        float fi = float(i);
        float x = fmod(fi * 0.79 + t * (0.008 + 0.002 * fi) + 2.1, 4.4) - 2.2;
        float2 c = float2(x, 0.34 + 0.22 * hash1(fi + 3));
        float2 p = q - c;
        if (abs(p.x) > 0.3 || abs(p.y) > 0.16) continue;
        float size = 0.75 + 0.45 * hash1(fi);
        p /= size;
        float d = length(p) - 0.072;
        d = min(d, length(p - float2(0.085, -0.012)) - 0.055);
        d = min(d, length(p - float2(-0.088, -0.018)) - 0.050);
        d = min(d, length(p - float2(0.15, -0.035)) - 0.032);
        d = min(d, length(p - float2(-0.152, -0.038)) - 0.030);
        d = (d + 0.012 * (cityNoise(q * 42.0 + fi) - 0.5)) * size;
        float3 base = i % 2 == 0 ? float3(1.0, 0.68, 0.85) : float3(0.95, 0.93, 1.0);
        float3 puff = mix(base * float3(0.92, 0.82, 0.92), min(base + 0.18, 1.0), smoothstep(-0.05, 0.05, p.y));
        col = mix(col, puff, cityFill(d, aa * 2.0));
    }
    // tejszínhabos dombok
    for (int layer = 0; layer < 3; layer++) {
        float fl = float(layer);
        float width = 0.50 - 0.07 * fl;
        float shifted = q.x + 0.17 * fl + 0.05;
        float i = floor(shifted / width);
        for (int j = -1; j <= 1; j++) {
            float k = i + float(j);
            float cx = (k + 0.5) * width - 0.17 * fl - 0.05;
            float side = smoothstep(0.1, 1.3, abs(cx));
            float h = (0.19 - 0.052 * fl) * (0.45 + 0.75 * side) * (0.75 + 0.5 * hash1(k * 2.3 + fl * 11));
            float lx = (q.x - cx) / (width * 0.72);
            if (abs(lx) > 1) continue;
            float top = h * (1 - lx * lx);
            float d = q.y - top;
            if (d > aa) continue;
            float pick = hash1(k + fl * 5);
            float3 cake = pick < 0.33 ? float3(0.55, 0.90, 0.75) : pick < 0.66 ? float3(1.0, 0.60, 0.76) : float3(0.76, 0.62, 0.96);
            cake = mix(cake, u.skyLow.rgb, 0.32 - 0.15 * fl);
            cake *= 0.9 + 0.14 * smoothstep(-h, 0.0, d);
            float drip = h * 0.34 + 0.016 * sin(q.x * 55.0 + k) + 0.012 * sin(q.x * 23.0 + fl);
            float cream = smoothstep(-drip - aa, -drip + aa, d);
            float3 body = mix(cake, float3(1.0, 0.97, 0.94) * (0.93 + 0.07 * smoothstep(-drip, 0.0, d)), cream);
            float2 g = q / 0.022;
            float2 cell = floor(g);
            float rnd = hash2(cell + fl * 7);
            if (rnd > 0.55) {
                float2 f = fract(g) - 0.5 - (float2(hash2(cell + 2), hash2(cell + 5)) - 0.5) * 0.4;
                float a = hash2(cell + 9) * 3.14159;
                float2 dir = float2(cos(a), sin(a)) * 0.2;
                float line = segment(f, -dir, dir) - 0.09;
                float3 tint = rnd > 0.85 ? float3(1.0, 0.30, 0.45) : rnd > 0.70 ? float3(0.20, 0.65, 1.0) : float3(1.0, 0.75, 0.10);
                body = mix(body, tint, cityFill(line * 0.022, aa) * cream);
            }
            col = mix(col, body, cityFill(d, aa));
            float cherry = length(q - float2(cx, h + 0.008)) - 0.016;
            if (pick > 0.5) {
                col = mix(col, float3(0.92, 0.12, 0.28), cityFill(cherry, aa));
                col = mix(col, float3(1.0, 0.8, 0.85), cityFill(length(q - float2(cx - 0.005, h + 0.014)) - 0.004, aa));
            }
        }
    }
    return col;
}

/// Alagút: a hatszög-gyűrűk mélysége méterben, az úttal együtt gördülnek.
static float3 cityTunnelSky(float2 q, constant Uniforms& u) {
    float aa = 2.0 / u.res.y, t = u.misc.x, pulse = u.misc.y;
    float ax = abs(q.x), y = max(q.y, 0.0);
    float d = max(y * 1.25, ax * 0.55 + y * 0.62);
    float z = 9.0 / max(d, 0.004);
    float3 tint = mix(float3(1.0, 0.10, 0.28), float3(0.10, 0.36, 1.0), smoothstep(-0.12, 0.12, q.x));
    float far = smoothstep(0.02, 0.22, d);
    float3 col = u.skyTop.rgb + tint * 0.07 * far;

    // keretek hatméterenként, ütésenként egy
    float s = z + u.cam.w;
    float flow = fract(s / 6.0);
    float dz = min(flow, 1 - flow) * 6.0;
    float dq = dz * d / z;
    float width = 0.0016 + 0.010 * d;
    float ring = neonLine(dq, width, aa);
    float blur = smoothstep(0.35, 0.12, d * 6.0 / 9.0 / max(aa * 8.0, 0.001));
    ring = mix(ring, 0.35, clamp(blur, 0.0, 1.0));
    col += tint * ring * (0.55 + 0.35 * pulse) * far;
    col += float3(1.0) * (1 - smoothstep(0.0, width, dq)) * 0.25 * far;
    // köztes vékony gyűrű
    float mid = abs(flow - 0.5) * 6.0 * d / z;
    col += tint * neonLine(mid, width * 0.35, aa) * 0.35 * far;

    // falpanelek: sugárirányú élek és futó fénycsíkok
    float angle = atan2(y, ax);
    float sector = angle * 7.0 / 1.5708;
    float edge = abs(fract(sector + 0.5) - 0.5) * 1.5708 / 7.0 * length(float2(ax, y));
    col += tint * neonLine(edge, 0.0012, aa) * 0.30 * far;
    float id = floor(sector);
    float run = fract((z + u.cam.w * 2.0) / 24.0 + hash1(id * 3.0 + step(0.0, q.x)));
    float streak = exp(-pow((run - 0.5) * 9.0, 2.0)) * exp(-pow((fract(sector) - 0.5) * 7.0, 2.0));
    col += mix(tint, float3(1.0), 0.35) * streak * 0.85 * far * (0.7 + 0.3 * u.extra.w);
    float panel = hash2(float2(id + step(0.0, q.x) * 20.0, fmod(floor(s / 6.0), 4.0)));
    col += tint * step(0.72, panel) * 0.10 * far * (0.7 + 0.3 * sin(t * 0.8 + panel * 20.0));

    // fény az alagút végén
    float len = length(q * float2(1.0, 1.4));
    col += float3(0.75, 0.55, 1.0) * exp(-len * 14.0) * (0.55 + 0.20 * pulse);
    col += float3(1.0, 0.95, 1.0) * exp(-len * 45.0) * 0.6;
    return col;
}

static float3 citySky(int place, float2 q, float2 frag, constant Uniforms& u) {
    if (place == 1) return cityParisSky(q, u);
    if (place == 2) return cityMoonSky(q, frag, u);
    if (place == 3) return cityGoldSky(q, u);
    if (place == 4) return cityCandySky(q, u);
    return cityTunnelSky(q, u);
}

/// `s` 24 méterenként ismétlődik, ezért a hosszanti minták periódusa a 24 osztója. A .w a neonrács ereje.
static float4 cityGround(int place, float x, float s, float px, float pz, float detail, constant Uniforms& u) {
    float t = u.misc.x;
    float edge = u.misc.z > 1.5 ? 3.8 : 2.0;
    float out_ = abs(x) - edge;
    if (place == 1) {
        // macskaköves járda
        float row = floor(s / 0.5);
        float2 g = float2(x / 0.6 + 0.5 * fmod(row, 2.0), s / 0.5);
        float2 f = abs(fract(g) - 0.5);
        float r = hash2(float2(floor(g.x), fmod(row, 48.0)));
        float joint = smoothstep(0.36, 0.48, max(f.x, f.y));
        float3 col = float3(0.60, 0.56, 0.55) * (0.90 + 0.20 * r);
        col = mix(col, float3(0.40, 0.37, 0.40), joint);
        col = mix(float3(0.57, 0.53, 0.53), col, detail);
        // csatorna a jobb oldalon, kőpárkánnyal
        float c = x - edge;
        if (c > 1.4 && c < 4.8) {
            float wave = sin(s * 1.0472 * 3.0 + x * 2.0 + t * 1.3) * 0.5 + sin(s * 0.7854 * 2.0 - x * 3.1 - t * 0.9) * 0.5;
            float3 water = mix(float3(0.10, 0.42, 0.56), float3(0.30, 0.68, 0.82), smoothstep(1.6, 4.6, c));
            water += float3(0.55, 0.65, 0.65) * smoothstep(0.55, 0.95, wave) * 0.6 * detail;
            float bank = min(c - 1.4, 4.8 - c);
            col = bank < 0.35 ? float3(0.86, 0.79, 0.64) : water;
            if (bank > 0.35 && c < 2.1) col *= 0.7;
        }
        if (abs(x) - edge < 0.45) col = float3(0.78, 0.73, 0.64);
        return float4(col, 0.0);
    }
    if (place == 2) {
        // nedves aszfalt, benne nyújtott neonfények
        float3 col = float3(0.025, 0.028, 0.085);
        float cell = floor(s / 3.0);
        float k = fmod(cell, 8.0);
        float side = x < 0 ? 0.0 : 1.0;
        float pick = hash1(k * 7.0 + side * 3.0);
        float3 neon = pick < 0.34 ? float3(1.0, 0.20, 0.70) : pick < 0.67 ? float3(0.15, 0.85, 1.0) : float3(0.60, 0.40, 1.0);
        float ripple = 0.65 + 0.35 * sin(s * 6.2832 / 0.75 + 2.0 * sin(x * 4.0 + t * 0.6));
        ripple = mix(0.75, ripple, detail);
        float along = fract(s / 3.0) - 0.5;
        float streak = exp(-along * along * 18.0) * smoothstep(0.3, 1.0, out_) * (0.55 + 0.45 * sin(x * 3.3 + pick * 20.0));
        col += neon * streak * ripple * 0.36;
        // a hold ezüstje az úton
        col += float3(0.45, 0.50, 0.75) * exp(-abs(out_ - 0.5) * 2.0) * ripple * 0.12;
        float puddle = smoothstep(0.55, 0.8, sin(x * 1.3 + 2.0 * sin(s * 0.5236)) * 0.5 + 0.5);
        col = mix(col, float3(0.10, 0.13, 0.36), puddle * 0.5);
        return float4(col, 0.18);
    }
    if (place == 3) {
        // aranyszegélyes márványkockák
        float2 g = float2(x / 2.0, s / 2.0);
        float2 f = abs(fract(g) - 0.5);
        float check = fmod(abs(floor(g.x) + floor(g.y)), 2.0);
        float vein = sin(x * 3.0 + 2.5 * sin(s * 1.0472) + sin(x * 1.3 + s * 0.5236)) * 0.5 + 0.5;
        float3 col = check < 0.5 ? float3(0.46, 0.28, 0.10) : float3(0.17, 0.06, 0.24);
        col += (check < 0.5 ? float3(0.20, 0.14, 0.05) : float3(0.10, 0.06, 0.14)) * pow(vein, 6.0) * detail;
        float line = smoothstep(0.455, 0.49, max(f.x, f.y));
        col = mix(col, float3(0.80, 0.56, 0.18), line * detail * 0.8);
        float2 d = fract(g) - 0.5;
        float diamond = abs(d.x) + abs(d.y);
        col = mix(col, float3(0.72, 0.50, 0.16), (1 - smoothstep(0.10, 0.14, diamond)) * (1 - check) * detail);
        col *= 1.0 - 0.3 * smoothstep(3.0, 12.0, out_);
        if (out_ < 0.4) col = float3(0.62, 0.40, 0.12);
        return float4(col, 0.0);
    }
    if (place == 4) {
        // mázas süteményföld cukorszórással
        float wave = x + 0.7 * sin(s * 0.5236) + 0.3 * sin(s * 1.5708 + x);
        float stripe = smoothstep(-0.15, 0.15, sin(wave * 1.9));
        float3 col = mix(float3(0.98, 0.66, 0.80), float3(0.66, 0.91, 0.80), stripe);
        float2 g = float2(x / 0.5, s / 0.5);
        float2 cell = float2(floor(g.x), fmod(floor(g.y), 48.0));
        float r = hash2(cell);
        if (r > 0.5) {
            float2 f = fract(g) - 0.5;
            float a = hash2(cell + 9.0) * 3.14159;
            float2 dir = float2(cos(a), sin(a)) * 0.22;
            float d = segment(f, -dir, dir);
            float3 tint = r > 0.88 ? float3(0.95, 0.20, 0.45) : r > 0.76 ? float3(0.20, 0.55, 1.0)
                        : r > 0.63 ? float3(1.0, 0.72, 0.10) : float3(1.0);
            col = mix(col, tint, (1 - smoothstep(0.07, 0.11, d)) * detail);
        }
        // habcsók szegély az út mellett
        float puff = length(float2((out_ - 0.35) / 0.45, (fract(s / 0.8) - 0.5) * 1.8));
        if (out_ < 0.8) col = mix(col, float3(1.0, 0.95, 0.93) * (1.05 - 0.2 * puff), 1 - smoothstep(0.85, 1.0, puff));
        return float4(col, 0.0);
    }
    // fényalagút padlója: sötét, hosszanti vörös és kék csíkokkal
    float3 tint = x < 0 ? float3(1.0, 0.10, 0.28) : float3(0.10, 0.36, 1.0);
    float3 col = float3(0.022, 0.012, 0.045);
    float lane = abs(fract((out_ - 0.7) / 2.2 + 0.5) - 0.5) * 2.2;
    float run = 0.55 + 0.45 * sin(s * 6.2832 / 12.0 + floor(out_ / 2.2) * 1.7);
    if (out_ > 0.35) col += tint * neonLine(lane, 0.05, px) * (0.35 + 0.35 * run);
    float flow = fract(s / 6.0);
    float dz = min(flow, 1 - flow) * 6.0;
    col += tint * neonLine(dz, 0.10, pz) * (0.45 + 0.30 * u.misc.y) * detail;
    float panel = hash2(float2(floor((x + 40.0) / 2.2), fmod(floor(s / 3.0), 8.0)));
    col += tint * step(0.78, panel) * 0.07 * step(0.4, out_);
    return float4(col, 0.0);
}
"""
