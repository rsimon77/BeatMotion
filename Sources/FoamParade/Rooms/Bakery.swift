import BeatCore
import simd
import SolidKit

/// Cukrászda. A barnamedve cukrász tortát díszít: a habzsák eldugul, a hab az orrán landol; egy egér ellopja a cseresznyét és
/// cseresznyedísznek tetteti magát; a kemencében kelt tészta dagad, kinyomja az ajtót, majd elégedetten leereszt. Ünnepléskor a medve a magasba emeli a tortát.
enum Bakery: Room {
    static let look = RoomLook(wall: Paint.linear(0xE9B7A8), floor: Paint.linear(0xC9A27E), lamp: [-0.15, 2.95, -1.55], lampColor: [1, 0.76, 0.50],
                               lights: [.init(place: [1.30, 1.25, -2.80], color: [1.0, 0.48, 0.16], reach: 1.4),
                                        .init(place: [-0.25, 1.85, -1.05], color: [0.55, 0.45, 0.36], reach: 1.8),
                                        .init(place: [-1.55, 2.05, -3.9], color: [0.9, 0.60, 0.34], reach: 2.2),
                                        .init(place: [1.20, 0.95, -1.30], color: [0.55, 0.42, 0.28], reach: 0.9)])

    private enum Part: Int, CaseIterable {
        case room, body, apron, head, face, hat, eye, pupil, lid, brow, mouth, tongue, arm, bag, cake, dollop, cherry, mouse, mouseEye, snail,
             dough, door, ember, whisk, pan, cream, puff, confetti
    }

    static func parts() -> [SolidPart] {
        Part.allCases.map { part in
            switch part {
            case .room: SolidPart(mesh: interior())
            case .body: SolidPart(mesh: bearBody(), fur: 0.022)
            case .apron: SolidPart(mesh: apron())
            case .head: SolidPart(mesh: bearHead(), fur: 0.012)
            case .face: SolidPart(mesh: bearFace())
            case .hat: SolidPart(mesh: hat())
            case .eye: SolidPart(mesh: eyeWhite())
            case .pupil: SolidPart(mesh: pupil())
            case .lid: SolidPart(mesh: lid())
            case .brow: SolidPart(mesh: brow())
            case .mouth: SolidPart(mesh: mouth())
            case .tongue: SolidPart(mesh: tongue())
            case .arm: SolidPart(mesh: bearArm(), fur: 0.018)
            case .bag: SolidPart(mesh: pipingBag())
            case .cake: SolidPart(mesh: cake())
            case .dollop: SolidPart(mesh: dollop())
            case .cherry: SolidPart(mesh: cherry())
            case .mouse: SolidPart(mesh: mouse(), fur: 0.0022)
            case .mouseEye: SolidPart(mesh: mouseEye())
            case .snail: SolidPart(mesh: snail())
            case .dough: SolidPart(mesh: dough())
            case .door: SolidPart(mesh: ovenDoor())
            case .ember: SolidPart(mesh: flame())
            case .whisk: SolidPart(mesh: whisk())
            case .pan: SolidPart(mesh: pan())
            case .cream: SolidPart(mesh: creamBlob())
            case .puff: SolidPart(mesh: ball(0.05, Paint(0xF4EFE8, rough: 1, glow: 0.12)))
            case .confetti: SolidPart(mesh: star())
            }
        }
    }

    // MARK: Anyagok és helyek

    private static let fur = Paint(0x8C5A30, rough: 0.95, pattern: .fur, scale: 0), snout = Paint(0xD9B084, rough: 0.95, pattern: .fur, scale: 0)
    private static let ink = Paint(0x0B0705, rough: 0.08), linen = Paint(0xF6F1E8, rough: 0.85, pattern: .weave), pink = Paint(0xF07F96, rough: 0.35)
    private static let copper = Paint(0xD07A48, rough: 0.22, metal: 1, pattern: .brushed), brass = Paint(0xD2AA50, rough: 0.22, metal: 1)
    private static let walnut = Paint(0x7A4524, rough: 0.4, pattern: .wood), iron = Paint(0x34302E, rough: 0.35, metal: 0.8, pattern: .brushed)
    private static let cream = Paint(0xFFF6E6, rough: 0.45), berry = Paint(0xC90F2E, rough: 0.08), sugar = Paint(0xF59AB0, rough: 0.4)

    private static let bear: V3 = [-0.56, 0, -2.22], counterTop: Float = 0.74, cakeHome: V3 = [0.30, 0.74, -1.80]
    private static let oven: V3 = [1.30, 1.28, -3.02]

    private static func ball(_ r: Float, _ paint: Paint) -> SolidMesh {
        var m = SolidMesh()
        m.ball(.zero, r, paint)
        return m
    }

    // MARK: A medve

    private static func bearBody() -> SolidMesh {
        var m = SolidMesh()
        m.blob([
            .ball([0, 0.82, -0.01], 0.245, stretch: [1.05, 1.1, 0.9], fur), .ball([0, 1.09, 0], 0.215, stretch: [1.12, 1, 0.9], fur),
            .limb([0, 1.18, 0], [0, 1.36, 0.01], 0.14, 0.11, fur),
            .limb([-0.14, 0.62, 0], [-0.15, 0.10, 0.02], 0.12, 0.095, fur), .limb([0.14, 0.62, 0], [0.15, 0.10, 0.02], 0.12, 0.095, fur),
            .ball([-0.16, 0.05, 0.10], 0.07, stretch: [1.1, 0.7, 1.6], fur), .ball([0.16, 0.05, 0.10], 0.07, stretch: [1.1, 0.7, 1.6], fur),
        ], blend: 0.07, cell: 0.027)
        return m
    }

    /// Kötény a has elején; `s` alulról felfelé, `t` körbeér a külső és a belső lapon.
    private static func apron() -> SolidMesh {
        var m = SolidMesh()
        func sheet(_ low: Float, _ high: Float, _ width: (Float) -> Float, _ radius: (Float) -> SIMD2<Float>, _ paint: Paint, thick: Float) {
            m.surface(16, 48, paint) { s, t in
                let y = low + (high - low) * s, turn = t * 2 * .pi, a = sin(turn) * width(y), r = radius(y) + (cos(turn) >= 0 ? thick : 0)
                let n: V3 = normalize([sin(a) / r.x, 0, cos(a) / r.y]) * (cos(turn) >= 0 ? 1 : -1)
                return ([sin(a) * r.x, y, cos(a) * r.y - 0.005], n)
            }
        }
        // A test sugara magasság szerint, a szőr hegyénél kicsivel kijjebb.
        func torso(_ y: Float) -> SIMD2<Float> {
            let points: [(Float, Float, Float)] = [(0.55, 0.255, 0.215), (0.70, 0.285, 0.250), (0.82, 0.290, 0.257), (0.95, 0.278, 0.245),
                                                  (1.09, 0.272, 0.228), (1.20, 0.235, 0.198), (1.30, 0.165, 0.160)]
            let k = points.firstIndex { $0.0 >= y } ?? points.count - 1
            let a = points[max(0, k - 1)], b = points[k], f = b.0 > a.0 ? min(1, max(0, (y - a.0) / (b.0 - a.0))) : 0
            return [a.1 + (b.1 - a.1) * f, a.2 + (b.2 - a.2) * f]
        }
        sheet(0.55, 0.99, { _ in 1.15 }, { torso($0) }, linen, thick: 0.010)
        sheet(0.99, 1.19, { y in 0.62 - (y - 0.99) * 0.9 }, { torso($0) }, linen, thick: 0.012)
        sheet(0.965, 1.005, { _ in 1.6 }, { torso($0) + [0.008, 0.008] }, sugar, thick: 0.012)
        sheet(0.555, 0.60, { _ in 1.15 }, { torso($0) + [0.008, 0.008] }, sugar, thick: 0.012)
        for side in [Float(-1), 1] {
            m.tube([[side * 0.12, 1.17, 0.19], [side * 0.14, 1.27, 0.14], [side * 0.11, 1.33, 0.05]], [0.012], sugar, sides: 8)
        }
        // Zseb, benne kanál.
        m.box([0.09, 0.80, 0.262], [0.14, 0.11, 0.014], sugar, round: 0.006)
        m.rod([0.07, 0.82, 0.272], [0.05, 0.93, 0.278], 0.009, walnut)
        m.ball([0.047, 0.95, 0.279], [0.022, 0.030, 0.008], walnut)
        return m
    }

    /// Az origó a nyak töve; a fej közepe 0,18 m-rel fölötte.
    private static func bearHead() -> SolidMesh {
        var m = SolidMesh()
        var lumps: [SolidMesh.Lump] = [
            .ball([0, 0.18, 0], 0.190, stretch: [1.12, 0.96, 0.94], fur),
            .ball([-0.11, 0.11, 0.05], 0.092, fur), .ball([0.11, 0.11, 0.05], 0.092, fur),
            .ball([0, 0.108, 0.152], 0.092, stretch: [1.12, 0.86, 1], snout), .ball([0, 0.065, 0.14], 0.060, snout),
        ]
        for side in [Float(-1), 1] { lumps.append(.ball([side * 0.175, 0.335, -0.01], 0.078, stretch: [1, 1, 0.65], fur)) }
        m.blob(lumps, blend: 0.038, cell: 0.0143)
        return m
    }

    /// Orr, száj vonala, fül belseje, pofapír: szőr nélkül, a szőrből kiállva.
    private static func bearFace() -> SolidMesh {
        var m = SolidMesh()
        m.ball([0, 0.146, 0.262], [0.050, 0.034, 0.030], Paint(0x1A0E0A, rough: 0.12))
        let line = Paint(0x3A1F12, rough: 0.6)
        m.tube([[0, 0.125, 0.278], [0, 0.092, 0.270]], [0.0055], line, sides: 7)
        m.tube([[-0.054, 0.094, 0.254], [-0.028, 0.079, 0.266], [0, 0.092, 0.270], [0.028, 0.079, 0.266], [0.054, 0.094, 0.254]], [0.0055], line, sides: 7)
        for side in [Float(-1), 1] {
            m.ball([side * 0.180, 0.340, 0.056], [0.042, 0.042, 0.012], Paint(0xE8A08C, rough: 0.8))
            m.ball([side * 0.148, 0.118, 0.158], [0.030, 0.018, 0.008], Paint(0xE9808A, rough: 0.8))
        }
        return m
    }

    /// Ráncolt szakácssapka; az alja az origóban.
    private static func hat() -> SolidMesh {
        var m = SolidMesh()
        let white = Paint(0xFBF8F2, rough: 0.8, pattern: .weave)
        m.cylinder(.zero, radius: 0.102, height: 0.09, white)
        m.ring([0, 0.016, 0], radius: 0.103, thickness: 0.009, sugar)
        var lumps: [SolidMesh.Lump] = [.ball([0, 0.135, 0], 0.095, stretch: [1, 0.85, 1], white)]
        for k in 0..<6 {
            let a = Float(k) / 6 * 2 * .pi
            lumps.append(.ball([cos(a) * 0.076, 0.125, sin(a) * 0.076], 0.060, white))
        }
        m.blob(lumps, blend: 0.025, cell: 0.012)
        return m
    }

    private static func eyeWhite() -> SolidMesh { ball(0.044, Paint(0xFCFAF4, rough: 0.12, glow: 0.05)) }

    private static func pupil() -> SolidMesh {
        var m = SolidMesh()
        m.ball(.zero, [0.026, 0.028, 0.014], Paint(0x2A1408, rough: 0.06))
        m.ball([0, 0, 0.006], [0.017, 0.019, 0.011], ink)
        m.ball([0.009, 0.011, 0.015], 0.0068, Paint(0xFFFFFF, rough: 0.1, glow: 0.8))
        return m
    }

    /// Szemhéj: a szem fölött ülő félgömbhéj, lehúzva takar.
    private static func lid() -> SolidMesh {
        var m = SolidMesh()
        m.surface(10, 24, Paint(0x8C5A30, rough: 0.9)) { s, t in
            let a = s * .pi * 0.5, b = t * 2 * .pi, n: V3 = [sin(a) * cos(b), cos(a), sin(a) * sin(b)]
            return (n * 0.049, n)
        }
        m.ring(.zero, radius: 0.049, thickness: 0.004, Paint(0x4A2A16, rough: 0.7))
        return m
    }

    private static func brow() -> SolidMesh {
        var m = SolidMesh()
        m.tube([[-0.040, 0, -0.006], [0, 0.012, 0.006], [0.040, 0, -0.006]], [0.008, 0.012, 0.008], Paint(0x3E230F, rough: 0.85), sides: 8)
        return m
    }

    private static func mouth() -> SolidMesh {
        var m = SolidMesh()
        m.ball(.zero, [0.042, 0.034, 0.012], Paint(0x4A1418, rough: 0.5))
        m.ball([0, -0.014, 0.006], [0.028, 0.016, 0.010], pink)
        return m
    }

    /// Az origóból felfelé nyúló nyelv, az orr megnyalásához.
    private static func tongue() -> SolidMesh {
        var m = SolidMesh()
        m.tube([[0, 0, -0.01], [0, 0.035, 0.018], [0, 0.072, 0.020]], [0.018, 0.022, 0.020], Paint(0xEE6A80, rough: 0.3), sides: 12)
        return m
    }

    private static func bearArm() -> SolidMesh {
        var m = SolidMesh()
        m.blob([.limb(.zero, [0, -0.28, 0], 0.096, 0.072, fur), .limb([0, -0.28, 0], [0, -0.47, 0], 0.072, 0.056, fur),
                .ball([0, -0.52, 0], 0.074, stretch: [1.05, 0.95, 1], fur)], blend: 0.035, cell: 0.019)
        return m
    }

    /// Habzsák: a csúcs az origóban, felfelé szélesedik.
    private static func pipingBag() -> SolidMesh {
        var m = SolidMesh()
        m.lathe([0, 0.040, 0], [[0.014, 0], [0.036, 0.050], [0.066, 0.135], [0.072, 0.175], [0.050, 0.210], [0.016, 0.228], [0.030, 0.262], [0.0, 0.266]],
                Paint(0xF9C6D0, rough: 0.6, pattern: .dots, scale: 0.045))
        m.lathe(.zero, [[0.006, 0], [0.020, 0.046], [0.0, 0.048]], brass)
        m.ring([0, 0.264, 0], radius: 0.017, thickness: 0.007, sugar)
        return m
    }

    private static func creamBlob() -> SolidMesh {
        var m = SolidMesh()
        m.blob([.ball(.zero, 0.052, stretch: [1.15, 0.8, 1], cream), .limb([0, 0.01, 0], [0.008, 0.065, 0], 0.035, 0.006, cream),
                .ball([-0.035, -0.022, 0.01], 0.022, cream), .limb([0.030, -0.015, 0.02], [0.034, -0.062, 0.022], 0.018, 0.012, cream)], blend: 0.02, cell: 0.007)
        return m
    }

    // MARK: Torta, cseresznye

    private static func tiers() -> [(y: Float, r: Float, h: Float, side: UInt32)] {
        [(0.075, 0.262, 0.160, 0xFFD9A0), (0.235, 0.188, 0.135, 0xF7A8BC), (0.370, 0.118, 0.115, 0xB7E3CF)]
    }

    private static func cake() -> SolidMesh {
        var m = SolidMesh()
        m.lathe(.zero, [[0, 0], [0.13, 0], [0.12, 0.012], [0.04, 0.030], [0.035, 0.055], [0.29, 0.064], [0.30, 0.076], [0, 0.076]], brass, columns: 40)
        for (k, tier) in tiers().enumerated() {
            let (y, r, h) = (tier.y, tier.r, tier.h)
            m.cylinder([0, y, 0], radius: r, height: h, Paint(tier.side, rough: 0.55), round: 0.022)
            m.lathe([0, y + h - 0.02, 0], [[r + 0.003, 0], [r + 0.004, 0.018], [r - 0.012, 0.026], [0, 0.028]], cream, columns: 40)
            let n = Int(r * 90)
            for i in 0..<n {
                let a = Float(i) / Float(n) * 2 * .pi, drip = 0.022 + 0.030 * Float((i * 7 + k * 3) % 5) / 4
                m.tube([[cos(a) * r, y + h, sin(a) * r], [cos(a) * (r + 0.002), y + h - drip, sin(a) * (r + 0.002)]], [0.012, 0.014], cream, sides: 8, smooth: 1)
                // Gyöngysor az emelet alján és cukorpöttyök az oldalán.
                m.ball([cos(a) * (r + 0.006), y + 0.012, sin(a) * (r + 0.006)], V3(repeating: 0.015), Paint(k == 1 ? 0xFFF6E6 : 0xF27392, rough: 0.25), rows: 6, columns: 8)
                let b = a + .pi / Float(n)
                m.ball([cos(b) * r, y + h * 0.40, sin(b) * r], V3(repeating: 0.012), Paint([0x7B4B8C, 0x2F8FBF, 0xE8A020][i % 3], rough: 0.2), rows: 6, columns: 8)
            }
        }
        // Eperszemek a legalsó emeleten.
        for i in 0..<9 {
            let a = Float(i) / 9 * 2 * .pi + 0.2, p: V3 = [cos(a) * 0.222, 0.255, sin(a) * 0.222]
            m.lathe(p, [[0, 0], [0.018, 0.010], [0.028, 0.032], [0.018, 0.050], [0, 0.052]], Paint(0xE0243C, rough: 0.3, pattern: .dots, scale: 0.012), columns: 14)
            m.ball(p + [0, 0.052, 0], [0.020, 0.006, 0.020], Paint(0x4E9A3A, rough: 0.6), rows: 6, columns: 8)
        }
        return m
    }

    /// Kinyomott habrózsa.
    private static func dollop() -> SolidMesh {
        var m = SolidMesh()
        m.lathe(.zero, [[0, 0], [0.030, 0], [0.033, 0.012], [0.019, 0.022], [0.022, 0.030], [0.008, 0.048], [0, 0.056]], Paint(0xFFFDF6, rough: 0.4), columns: 14)
        return m
    }

    private static func cherry() -> SolidMesh {
        var m = SolidMesh()
        m.ball([0, 0.036, 0], [0.040, 0.037, 0.040], berry)
        m.tube([[0, 0.065, 0], [0.008, 0.102, 0], [0.032, 0.122, 0]], [0.0045], Paint(0x3F6E28, rough: 0.6), sides: 6)
        m.ball([0.050, 0.121, 0], [0.024, 0.005, 0.012], Paint(0x57A03A, rough: 0.4), rows: 7, columns: 9)
        return m
    }

    // MARK: Egér, csiga

    private static func mouse() -> SolidMesh {
        var m = SolidMesh()
        let grey = Paint(0x77738A, rough: 0.95, pattern: .fur, scale: 0), light = Paint(0xE3D8D4, rough: 0.95, pattern: .fur, scale: 0)
        m.blob([
            .ball([0, 0.055, 0], 0.046, stretch: [1, 1.2, 1], grey), .ball([0, 0.055, 0.024], 0.030, light), .ball([0, 0.132, 0.006], 0.042, grey),
            .limb([0, 0.124, 0.030], [0, 0.116, 0.066], 0.022, 0.009, light), .limb([-0.030, 0.090, 0.012], [-0.052, 0.078, 0.050], 0.012, 0.011, grey),
            .limb([0.030, 0.090, 0.012], [0.052, 0.078, 0.050], 0.012, 0.011, grey), .ball([-0.028, 0.008, 0.032], 0.017, stretch: [1, 0.7, 1.6], pink),
            .ball([0.028, 0.008, 0.032], 0.017, stretch: [1, 0.7, 1.6], pink),
        ], blend: 0.016, cell: 0.0064)
        for side in [Float(-1), 1] {
            m.ball([side * 0.046, 0.176, -0.004], [0.034, 0.034, 0.008], grey, rows: 12, columns: 16)
            m.ball([side * 0.046, 0.176, 0.003], [0.024, 0.024, 0.006], pink, rows: 10, columns: 14)
            for k in 0..<2 {
                m.tube([[side * 0.012, 0.116 + Float(k) * 0.006, 0.066], [side * 0.075, 0.108 + Float(k) * 0.022, 0.060]], [0.0012, 0.0005], Paint(0xFFFFFF, rough: 0.4), sides: 5, smooth: 1)
            }
        }
        m.ball([0, 0.122, 0.076], 0.009, pink)
        m.tube([[0, 0.03, -0.04], [0.04, 0.022, -0.085], [0.085, 0.035, -0.070], [0.10, 0.075, -0.045]], [0.006, 0.003], pink, sides: 7)
        return m
    }

    private static func mouseEye() -> SolidMesh {
        var m = SolidMesh()
        m.ball(.zero, 0.0135, Paint(0xFFFFFF, rough: 0.15))
        m.ball([0, 0, 0.008], 0.0092, ink)
        m.ball([0.003, 0.004, 0.0165], 0.0028, Paint(0xFFFFFF, rough: 0.1, glow: 0.8))
        return m
    }

    /// Mézeskalács csiga cukormázzal; +x felé mászik.
    private static func snail() -> SolidMesh {
        var m = SolidMesh()
        let dough = Paint(0xB0662A, rough: 0.75, pattern: .bone), icing = Paint(0xFFFDF4, rough: 0.35), shell = Paint(0x8E4A1E, rough: 0.55, pattern: .bone)
        m.tube([[-0.10, 0.018, 0], [-0.02, 0.022, 0], [0.07, 0.024, 0], [0.095, 0.060, 0]], [0.014, 0.022, 0.024, 0.027], dough)
        m.ball([-0.012, 0.085, 0], [0.072, 0.070, 0.036], shell)
        for side in [Float(-1), 1] {
            let spiral: [V3] = (0..<26).map { i in
                let a = Float(i) * 0.5, r = 0.058 - Float(i) * 0.0021
                return [-0.012 + cos(a) * r, 0.085 + sin(a) * r, side * (0.034 + Float(i) * 0.0002)]
            }
            m.tube(spiral, [0.0055], icing, sides: 6, smooth: 2)
            m.rod([0.096, 0.076, side * 0.012], [0.116, 0.130, side * 0.022], 0.005, dough)
            m.ball([0.117, 0.136, side * 0.022], 0.013, icing)
            m.ball([0.125, 0.137, side * 0.026], 0.0065, ink)
        }
        for i in 0..<5 { m.ball([-0.08 + Float(i) * 0.038, 0.040, 0.020], V3(repeating: 0.005), icing, rows: 6, columns: 8) }
        return m
    }

    // MARK: Kemence, egyebek

    private static func dough() -> SolidMesh {
        var m = SolidMesh()
        let paste = Paint(0xFFE2AC, rough: 0.55, pattern: .concrete)
        m.blob([.ball(.zero, 0.150, stretch: [1.15, 0.90, 1], paste), .ball([-0.09, 0.06, 0.03], 0.082, paste), .ball([0.09, 0.05, 0.05], 0.090, paste),
                .ball([0.02, 0.10, -0.01], 0.085, paste), .ball([0.0, -0.05, 0.08], 0.095, paste)], blend: 0.022, cell: 0.012)
        return m
    }

    /// Vasajtó, az alsó éle az origóban (zsanér), közepén kémlelő.
    private static func ovenDoor() -> SolidMesh {
        var m = SolidMesh()
        m.box([0, 0.20, 0], [0.54, 0.40, 0.030], iron, round: 0.012)
        for y in [Float(0.035), 0.365] { m.box([0, y, 0.020], [0.50, 0.026, 0.012], Paint(0x55504C, rough: 0.3, metal: 1), round: 0.004) }
        m.ring([0, 0.205, 0.022], normal: [0, 0, 1], radius: 0.085, thickness: 0.014, brass)
        m.ball([0, 0.205, 0.012], [0.078, 0.078, 0.012], Paint(0x7A2A08, rough: 0.1, glow: 0.9))
        m.rod([-0.09, 0.345, 0.055], [0.09, 0.345, 0.055], 0.012, brass)
        for x in [Float(-0.07), 0.07] { m.rod([x, 0.345, 0.012], [x, 0.345, 0.055], 0.008, brass) }
        return m
    }

    private static func flame() -> SolidMesh {
        var m = SolidMesh()
        m.lathe(.zero, [[0, 0], [0.030, 0.010], [0.034, 0.035], [0.018, 0.070], [0, 0.115]], Paint(0xFF7A18, rough: 1, glow: 1.3), columns: 14)
        m.lathe([0, 0.004, 0.018], [[0, 0], [0.018, 0.012], [0.015, 0.035], [0, 0.066]], Paint(0xFFD040, rough: 1, glow: 1.8), columns: 12)
        return m
    }

    /// Habverő: a nyél teteje az origóban, lefelé lóg.
    private static func whisk() -> SolidMesh {
        var m = SolidMesh()
        let steel = Paint(0xD8DCE0, rough: 0.2, metal: 1)
        m.tube([.zero, [0, -0.13, 0]], [0.015, 0.013], walnut)
        for k in 0..<6 {
            let a = Float(k) / 6 * .pi, out: V3 = [cos(a), 0, sin(a)]
            m.tube([[0, -0.13, 0], out * 0.055 + [0, -0.215, 0], out * 0.040 + [0, -0.285, 0], [0, -0.305, 0],
                    out * -0.040 + [0, -0.285, 0], out * -0.055 + [0, -0.215, 0], [0, -0.13, 0]], [0.0032], steel, sides: 5, smooth: 3)
        }
        return m
    }

    /// Lógó rézlábas: a fül az origóban.
    private static func pan() -> SolidMesh {
        var m = SolidMesh()
        m.ring([0, -0.020, 0], normal: [0, 0, 1], radius: 0.022, thickness: 0.005, brass)
        m.box([0, -0.12, 0], [0.030, 0.17, 0.014], brass, round: 0.006)
        var bowl = SolidMesh()
        bowl.lathe(.zero, [[0, -0.055], [0.11, -0.050], [0.135, 0.030], [0.142, 0.035], [0.122, 0.032], [0.10, -0.034], [0, -0.038]], copper, columns: 30)
        m.add(bowl, at: move(0, -0.33, 0) * turnX(.pi / 2))
        return m
    }

    private static func star() -> SolidMesh {
        var m = SolidMesh()
        for k in 0..<5 {
            let a = Float(k) / 5 * 2 * .pi
            m.slab([[cos(a - 0.62) * 0.018, sin(a - 0.62) * 0.018], [cos(a) * 0.045, sin(a) * 0.045], [cos(a + 0.62) * 0.018, sin(a + 0.62) * 0.018], [0, 0]],
                   z: 0, depth: 0.008, Paint(0xFFFFFF, rough: 0.35, glow: 0.25))
        }
        return m
    }

    // MARK: A berendezés

    private static func interior() -> SolidMesh {
        var m = SolidMesh()
        m.shell(wall: Paint(0xE9A99C, rough: 0.9, pattern: .stripes, scale: 0.22), floor: Paint(0xF1DFC2, rough: 0.28, pattern: .tiles, scale: 0.34),
                ceiling: Paint(0xF8EEDD, rough: 0.95), skirting: nil)
        wallTiles(&m)
        counter(&m)
        vitrine(&m, at: [1.20, 0, -1.68])
        ovenBuild(&m)
        backShelves(&m)
        worktable(&m)
        pendants(&m)
        floorThings(&m)
        return m
    }

    /// Mázas csempe a hátfal alján, soronként kicsit eltérő árnyalatokkal.
    private static func wallTiles(_ m: inout SolidMesh) {
        var random = SplitMix64(seed: 21)
        m.box([0, 0.72, -4.895], [8.6, 1.44, 0.01], Paint(0xF4EBDD, rough: 0.9), round: 0.001)
        let shades: [UInt32] = [0x9AD2C4, 0x8CC9BC, 0xA9DBCB, 0x93CDBF, 0xF6EEDD]
        for row in 0..<9 {
            var x: Float = -3.1 + (row % 2 == 0 ? 0 : 0.11)
            while x < 3.1 {
                let hex = row == 7 ? 0xE46F7E : shades[Int.random(in: 0..<4, using: &random)]
                m.slab([[x, Float(row) * 0.16 + 0.008], [x + 0.206, Float(row) * 0.16 + 0.008], [x + 0.206, Float(row) * 0.16 + 0.152], [x, Float(row) * 0.16 + 0.152]],
                       z: -4.875, depth: 0.022, Paint(hex, rough: 0.07))
                x += 0.22
            }
        }
        m.box([0, 1.465, -4.86], [8.6, 0.05, 0.07], walnut, round: 0.012)
    }

    private static func counter(_ m: inout SolidMesh) {
        let paint = Paint(0x2F8C86, rough: 0.35), trim = Paint(0x3FA79E, rough: 0.3)
        m.box([-0.33, 0.35, -1.76], [2.12, 0.70, 0.44], paint, round: 0.02)
        m.box([-0.33, counterTop - 0.025, -1.76], [2.22, 0.05, 0.56], Paint(0xF4EEE6, rough: 0.12, pattern: .marble), round: 0.014)
        m.box([-0.33, 0.030, -1.75], [2.16, 0.06, 0.48], walnut, round: 0.010)
        for i in [0, 3] {
            let x = -1.12 + Float(i) * 0.525
            m.box([x, 0.37, -1.535], [0.44, 0.50, 0.018], trim, round: 0.008)
            m.box([x, 0.37, -1.524], [0.34, 0.40, 0.010], paint, round: 0.005)
            m.ball([x, 0.37, -1.508], 0.030, brass)
        }
        // Csipkés szegély a márvány alatt.
        for i in 0..<20 {
            m.ball([-1.34 + Float(i) * 0.106, 0.69, -1.525], [0.054, 0.058, 0.016], Paint(i % 2 == 0 ? 0xF7A8BC : 0xFFF6E6, rough: 0.6, pattern: .weave), rows: 10, columns: 16)
        }
        // Nagy cégér-sütemény a pult közepén.
        let sign: V3 = [-0.33, 0.35, -1.515]
        m.ball(sign, [0.215, 0.215, 0.022], Paint(0xFFF1D8, rough: 0.25))
        m.ring(sign + [0, 0, 0.012], normal: [0, 0, 1], radius: 0.215, thickness: 0.018, brass)
        m.slab([[-0.072, -0.150], [0.072, -0.150], [0.108, -0.028], [-0.108, -0.028]].map { $0 + SIMD2(sign.x, sign.y) }, z: sign.z + 0.028, depth: 0.018,
               Paint(0xE8566F, rough: 0.5, pattern: .stripes, scale: 0.05))
        for (dx, dy, r) in [(Float(-0.075), Float(0.0), Float(0.062)), (0.075, 0.0, 0.062), (0, 0.008, 0.075), (-0.038, 0.062, 0.058), (0.038, 0.062, 0.058), (0, 0.110, 0.045)] {
            m.ball(sign + [dx, dy, 0.030], [r, r * 0.8, 0.024], Paint(0xF59AB0, rough: 0.3))
        }
        m.ball(sign + [0, 0.162, 0.040], 0.032, berry)
    }

    /// Kis süteménytorony-kosár: muffinpapír, hab, cukor vagy bogyó a tetején.
    private static func cupcake(_ m: inout SolidMesh, at p: V3, _ kind: Int, size: Float = 1) {
        let cups: [UInt32] = [0xE8566F, 0x4C9FD0, 0xF2B134, 0x8E62B0, 0x58A868], tops: [UInt32] = [0xFFF4E2, 0xF7A8BC, 0x7A4526, 0xC9EBD8, 0xFFE08A]
        var c = SolidMesh()
        c.lathe(.zero, [[0, 0], [0.036, 0], [0.052, 0.058], [0.046, 0.060], [0, 0.060]], Paint(cups[kind % 5], rough: 0.5), columns: 16)
        let top = Paint(tops[(kind * 3 + 1) % 5], rough: 0.4)
        c.lathe([0, 0.056, 0], [[0, 0], [0.050, 0], [0.056, 0.014], [0.036, 0.028], [0.040, 0.038], [0.020, 0.058], [0, 0.072]], top, columns: 18)
        c.ball([0, 0.128, 0], V3(repeating: 0.014), kind % 2 == 0 ? berry : Paint(0x3A2A6A, rough: 0.15), rows: 8, columns: 10)
        m.add(c, at: move(p) * grow(size))
    }

    private static func vitrine(_ m: inout SolidMesh, at p: V3) {
        let gloss = Paint(0xEAF6F6, rough: 0.06, metal: 0.55)
        m.box(p + [0, 0.11, 0], [0.82, 0.22, 0.42], Paint(0x2F8C86, rough: 0.35), round: 0.02)
        m.box(p + [0, 0.135, 0.214], [0.70, 0.10, 0.012], Paint(0x3FA79E, rough: 0.3), round: 0.004)
        m.box(p + [0, 0.55, -0.19], [0.80, 0.66, 0.02], Paint(0x6A3850, rough: 0.7, pattern: .weave), round: 0.004)
        for x in [Float(-0.40), 0.40] {
            for z in [Float(-0.19), 0.19] { m.rod(p + [x, 0.22, z], p + [x, 0.88, z], 0.012, brass) }
            m.rod(p + [x, 0.88, -0.19], p + [x, 0.88, 0.19], 0.012, brass)
        }
        m.rod(p + [-0.40, 0.88, 0.19], p + [0.40, 0.88, 0.19], 0.012, brass)
        m.box(p + [0, 0.88, -0.02], [0.82, 0.016, 0.40], gloss, round: 0.004)
        for (row, y) in [Float(0.232), 0.455, 0.670].enumerated() {
            m.box(p + [0, y, 0], [0.80, 0.014, 0.37], gloss, round: 0.004)
            for i in 0..<5 {
                let q = p + [-0.30 + Float(i) * 0.15, y + 0.008, 0.07]
                if row == 1 {
                    // Fánkok cukormázzal.
                    m.ring(q + [0, 0.030, 0], normal: [0, 1, 0.9], radius: 0.040, thickness: 0.023, Paint(0xD99A4E, rough: 0.6))
                    m.ring(q + [0, 0.044, 0.010], normal: [0, 1, 0.9], radius: 0.040, thickness: 0.018, Paint([0xF27392, 0x6B3A1E, 0xFFF0D0][i % 3], rough: 0.2))
                } else {
                    cupcake(&m, at: q, i + row)
                }
            }
        }
        // Tortaharang helyett kis emeletes sütemény a tetején.
        for i in 0..<3 { cupcake(&m, at: p + [-0.22 + Float(i) * 0.21, 0.89, -0.04], i + 2) }
    }

    private static func ovenBuild(_ m: inout SolidMesh) {
        let brick = Paint(0xC8603C, rough: 0.9, pattern: .brick), stone = Paint(0xE4D6BC, rough: 0.7, pattern: .concrete)
        let x = oven.x, front = oven.z - 0.02
        m.box([x, 0.52, front - 0.30], [1.02, 1.04, 0.58], brick, round: 0.02)
        m.box([x, 1.065, front - 0.26], [1.10, 0.09, 0.66], stone, round: 0.02)
        // Fatároló nyílás alul.
        m.box([x, 0.45, front - 0.005], [0.56, 0.42, 0.02], Paint(0x241008, rough: 1), round: 0.004)
        for (i, (dx, dy)) in [(Float(-0.17), Float(0.31)), (0, 0.31), (0.17, 0.31), (-0.085, 0.45), (0.085, 0.45)].enumerated() {
            m.rod([x + dx, dy, front - 0.25], [x + dx, dy, front + 0.02], 0.072, walnut)
            m.ball([x + dx, dy, front + 0.090], [0.055, 0.055, 0.008], Paint(i % 2 == 0 ? 0xD9A86A : 0xC8955A, rough: 0.8, pattern: .wood))
        }
        for side in [Float(-1), 1] { m.box([x + side * 0.40, 1.36, front - 0.24], [0.24, 0.52, 0.48], brick, round: 0.02) }
        m.box([x, 1.74, front - 0.24], [1.04, 0.26, 0.48], brick, round: 0.02)
        m.box([x, 1.36, front - 0.46], [0.60, 0.52, 0.06], Paint(0x3A1204, rough: 1, glow: 0.35), round: 0.004)
        for i in 0..<15 {
            let a = Float(i) * 2.4
            m.ball([x - 0.24 + Float(i) * 0.034, 1.122 + abs(sin(a)) * 0.008, front - 0.20 + cos(a) * 0.10], [0.034, 0.016, 0.034],
                   Paint(i % 3 == 0 ? 0xFFB030 : 0xE84A10, rough: 1, glow: 0.9), rows: 7, columns: 9)
        }
        // Boltív faragott kövekből.
        for i in 0..<9 {
            let a = Float(i) / 8 * .pi
            var key = SolidMesh()
            key.box(.zero, [0.09, 0.11, 0.07], stone, round: 0.014)
            m.add(key, at: move(x - cos(a) * 0.32, 1.55 + sin(a) * 0.14, front + 0.015) * turnZ(.pi / 2 - a))
        }
        m.lathe([x, 1.86, front - 0.24], [[0.54, 0], [0.52, 0.03], [0.34, 0.17], [0.12, 0.22], [0.11, 0.24], [0, 0.24]], brick)
        m.cylinder([x, 2.05, front - 0.30], radius: 0.11, height: 1.1, brick)
        // Péklapát a kemence oldalán.
        m.rod([x - 0.62, 0.03, front], [x - 0.56, 1.45, front - 0.10], 0.018, walnut)
        m.box([x - 0.555, 1.60, front - 0.11], [0.18, 0.28, 0.018], walnut, round: 0.012)
    }

    private static func loaf(_ m: inout SolidMesh, at p: V3, _ kind: Int, turn: Float) {
        let crust = Paint([0xC9853C, 0xB5692C, 0xD99A4E][kind % 3], rough: 0.65, pattern: .bone)
        var l = SolidMesh()
        if kind % 3 == 2 {
            l.ball([0, 0.075, 0], [0.105, 0.085, 0.105], crust)
            for s in [Float(-1), 0, 1] { l.tube([[s * 0.045 - 0.025, 0.150, -0.05], [s * 0.045, 0.163, 0], [s * 0.045 + 0.025, 0.150, 0.05]], [0.010], Paint(0xF0CC90, rough: 0.8), sides: 6) }
        } else {
            l.ball([0, 0.062, 0], [0.165, 0.070, 0.085], crust)
            for s in [Float(-1), 0, 1] { l.tube([[s * 0.07 - 0.02, 0.122, -0.04], [s * 0.07, 0.132, 0], [s * 0.07 + 0.02, 0.122, 0.04]], [0.010], Paint(0xF0CC90, rough: 0.8), sides: 6) }
        }
        m.add(l, at: move(p) * turnY(turn))
    }

    private static func backShelves(_ m: inout SolidMesh) {
        // Kenyeres polc balra.
        for (row, y) in [Float(1.62), 2.06, 2.50].enumerated() {
            m.box([-1.55, y, -4.70], [1.50, 0.045, 0.34], walnut, round: 0.010)
            for i in 0..<4 { loaf(&m, at: [-2.10 + Float(i) * 0.36, y + 0.022, -4.68], i + row, turn: Float((i * 3 + row) % 5) * 0.12 - 0.24) }
        }
        for x in [Float(-2.28), -0.82] { m.box([x, 2.05, -4.70], [0.05, 1.04, 0.34], walnut, round: 0.012) }
        // Sorakozó torták középen.
        for (y, count) in [(Float(1.66), 4), (2.22, 3)] {
            m.box([0.20, y, -4.70], [Float(count) * 0.40 + 0.10, 0.04, 0.36], Paint(0xF6F0E6, rough: 0.2, pattern: .marble), round: 0.010)
            for x in [Float(-1), 1] { m.rod([0.20 + x * Float(count) * 0.17, y - 0.02, -4.84], [0.20 + x * Float(count) * 0.17, y - 0.16, -4.88], 0.012, brass) }
            for i in 0..<count {
                let x = 0.20 + (Float(i) - Float(count - 1) / 2) * 0.40, k = i + count
                let side = Paint([0xF7A8BC, 0x7A4526, 0xFFE3A8, 0xB7E3CF, 0xC9A0DC][k % 5], rough: 0.5)
                m.lathe([x, y + 0.02, -4.68], [[0, 0], [0.05, 0], [0.02, 0.04], [0.15, 0.052], [0, 0.056]], brass, columns: 24)
                let h: Float = 0.10 + Float(k % 3) * 0.035
                m.cylinder([x, y + 0.075, -4.68], radius: 0.13, height: h, side, round: 0.025)
                m.lathe([x, y + 0.06 + h, -4.68], [[0.133, 0], [0.12, 0.028], [0, 0.034]], cream, columns: 24)
                for j in 0..<7 {
                    let a = Float(j) / 7 * 2 * .pi
                    m.ball([x + cos(a) * 0.09, y + 0.095 + h, -4.68 + sin(a) * 0.09], V3(repeating: 0.020), j % 2 == 0 ? berry : sugar, rows: 8, columns: 10)
                }
            }
        }
        // Üvegbödönök cukorkákkal jobbra hátul.
        m.box([2.10, 1.70, -4.70], [0.95, 0.045, 0.34], walnut, round: 0.010)
        var random = SplitMix64(seed: 4)
        for i in 0..<3 {
            let p: V3 = [1.82 + Float(i) * 0.29, 1.72, -4.70]
            for j in 0..<28 {
                let a = Float(j) * 2.4, y = 0.025 + Float(j) * 0.008
                m.ball(p + [cos(a) * 0.065, y, sin(a) * 0.065], V3(repeating: 0.030), Paint([0xF2495C, 0xFFB52E, 0x3FB6C8, 0x8CCB4C, 0xB266D9][Int.random(in: 0..<5, using: &random)], rough: 0.15), rows: 7, columns: 9)
            }
            m.lathe(p + [0, 0.255, 0], [[0.105, 0], [0.11, 0.02], [0.07, 0.05], [0, 0.055]], brass, columns: 20)
            m.ball(p + [0, 0.33, 0], 0.028, brass)
        }
        // Falióra helyett nagy fatányér mézes díszítéssel a torták fölött.
        m.ball([0.20, 2.72, -4.87], [0.22, 0.22, 0.025], Paint(0xF6EEDD, rough: 0.15))
        m.ring([0.20, 2.72, -4.85], normal: [0, 0, 1], radius: 0.215, thickness: 0.020, Paint(0x2F8C86, rough: 0.2))
        for j in 0..<6 {
            let a = Float(j) / 6 * 2 * .pi
            m.ball([0.20 + cos(a) * 0.085, 2.72 + sin(a) * 0.085, -4.84], [0.058, 0.058, 0.014], j % 2 == 0 ? sugar : Paint(0xFFC94A, rough: 0.2))
        }
        m.ball([0.20, 2.72, -4.83], [0.040, 0.040, 0.02], berry)
    }

    /// Hátsó munkaasztal rézüsttel, lisztes zsákkal és tojásos tállal.
    private static func worktable(_ m: inout SolidMesh) {
        let top: Float = 0.92
        m.box([-1.45, top, -3.35], [1.10, 0.07, 0.60], Paint(0xC28A50, rough: 0.4, pattern: .planks, scale: 0.12), round: 0.015)
        for x in [Float(-1.94), -0.96] {
            for z in [Float(-3.58), -3.12] { m.rod([x, 0, z], [x, top, z], 0.035, walnut) }
        }
        m.box([-1.45, 0.34, -3.35], [1.0, 0.04, 0.50], walnut, round: 0.008)
        for i in 0..<3 { m.lathe([-1.80 + Float(i) * 0.35, 0.36, -3.35], [[0, 0], [0.10, 0], [0.14, 0.20], [0.12, 0.20], [0.09, 0.02], [0, 0.02]], copper) }
        // Habüst.
        let pot: V3 = [-1.38, top + 0.035, -3.28]
        m.lathe(pot, [[0, 0], [0.08, 0], [0.19, 0.06], [0.235, 0.17], [0.245, 0.205], [0.228, 0.210], [0.215, 0.175], [0.17, 0.08], [0, 0.045]], copper, columns: 40)
        m.ring(pot + [0, 0.205, 0], radius: 0.240, thickness: 0.012, copper)
        for side in [Float(-1), 1] { m.ring(pot + [side * 0.262, 0.17, 0], normal: [0, 0, 1], radius: 0.035, thickness: 0.008, brass) }
        m.blob([.ball(pot + [0, 0.13, 0], 0.16, stretch: [1.1, 0.45, 1.1], cream), .limb(pot + [0.03, 0.17, 0.02], pot + [0.07, 0.27, 0.02], 0.06, 0.008, cream),
                .ball(pot + [-0.07, 0.17, 0.03], 0.055, cream)], blend: 0.03, cell: 0.016)
        for i in 0..<4 {
            m.ball([-1.86 + Float(i % 2) * 0.075 + Float(i / 2) * 0.02, top + 0.075, -3.14 - Float(i / 2) * 0.07], [0.030, 0.040, 0.030], Paint(0xF2D2AC, rough: 0.5))
        }
        m.rod([-1.20, top + 0.065, -3.10], [-0.95, top + 0.065, -3.16], 0.030, Paint(0xD9A86A, rough: 0.45, pattern: .wood))
        m.rod([-1.26, top + 0.065, -3.085], [-0.89, top + 0.065, -3.175], 0.012, walnut)
        // Rúd a lógó szerszámoknak.
        m.rod([-1.90, 2.12, -3.55], [-0.55, 2.12, -3.55], 0.014, brass)
        for x in [Float(-1.90), -0.55] { m.rod([x, 2.12, -3.55], [x, 3.2, -3.55], 0.008, brass) }
    }

    private static func pendants(_ m: inout SolidMesh) {
        for p in [V3(-1.55, 2.42, -3.9), V3(0.55, 2.50, -3.7)] {
            m.rod(p + [0, 0.18, 0], p + [0, 0.8, 0], 0.007, brass)
            m.lathe(p, [[0.20, 0], [0.19, 0.06], [0.11, 0.15], [0.03, 0.18], [0, 0.185]], Paint(0x2F8C86, rough: 0.2))
            m.ring(p, radius: 0.20, thickness: 0.010, brass)
            m.ball(p + [0, 0.015, 0], 0.065, Paint(0xFFE4B0, rough: 0.5, glow: 1.3))
        }
        // Zászlófüzér.
        let flags: [UInt32] = [0xE8566F, 0xFFC94A, 0x3FA79E, 0xF7A8BC, 0x8E62B0]
        var last: V3 = [-2.4, 2.98, -4.4]
        for i in 1...20 {
            let k = Float(i) / 20, p: V3 = [-2.4 + 4.8 * k, 2.98 - sin(k * .pi * 3).magnitude * 0.14, -4.4]
            m.rod(last, p, 0.005, brass)
            let c = (last + p) / 2
            m.slab([[c.x - 0.075, c.y - 0.005], [c.x, c.y - 0.16], [c.x + 0.075, c.y - 0.005]], z: c.z, depth: 0.006, Paint(flags[i % 5], rough: 0.7, pattern: .weave))
            last = p
        }
    }

    private static func floorThings(_ m: inout SolidMesh) {
        // Lisztes zsákok bal elöl.
        let sack = Paint(0xD8C29A, rough: 0.95, pattern: .weave)
        m.blob([.ball([-1.58, 0.17, -1.55], 0.17, stretch: [1, 1.1, 0.9], sack), .limb([-1.58, 0.28, -1.55], [-1.58, 0.42, -1.55], 0.11, 0.07, sack),
                .ball([-1.58, 0.45, -1.55], 0.072, stretch: [1.2, 0.7, 1], sack)], blend: 0.05, cell: 0.017)
        m.ring([-1.58, 0.405, -1.55], radius: 0.080, thickness: 0.012, sugar)
        // Kosár bagettekkel a pult bal végén.
        let basket: V3 = [-1.22, counterTop, -1.82]
        m.lathe(basket, [[0, 0], [0.11, 0], [0.15, 0.16], [0.135, 0.165], [0.10, 0.02], [0, 0.02]], Paint(0xB07C40, rough: 0.8, pattern: .weave))
        m.ring(basket + [0, 0.162, 0], radius: 0.145, thickness: 0.018, Paint(0x8A5A2A, rough: 0.7, pattern: .weave))
        for i in 0..<4 {
            let a = Float(i) * 1.7, low = basket + [cos(a) * 0.05, 0.05, sin(a) * 0.04], high = basket + [cos(a) * 0.13 - 0.03, 0.44 - Float(i % 2) * 0.05, sin(a) * 0.08]
            m.tube([low, (low + high) / 2, high], [0.030, 0.038, 0.028], Paint(0xD08E44, rough: 0.6, pattern: .bone))
        }
        // Sámli tortával a jobb szélen.
        let stool: V3 = [1.92, 0, -2.25]
        for a in [Float(0.6), 2.7, 4.8] { m.rod(stool + [cos(a) * 0.20, 0, sin(a) * 0.20], stool + [cos(a) * 0.10, 0.50, sin(a) * 0.10], 0.024, walnut) }
        m.cylinder(stool + [0, 0.50, 0], radius: 0.20, height: 0.045, walnut, round: 0.014)
        for i in 0..<5 { cupcake(&m, at: stool + [cos(Float(i) * 1.26) * 0.11, 0.545, sin(Float(i) * 1.26) * 0.11], i + 1) }
        // Lábtörlő szőnyeg és szórt liszt.
        for (i, (w, hex)) in [(Float(1.5), UInt32(0xC4485E)), (1.34, 0xF6E6C8), (1.18, 0xD96A74)].enumerated() {
            m.box([-0.35, 0.004 + Float(i) * 0.003, -1.15], [w, 0.006, 0.55 - Float(i) * 0.08], Paint(hex, rough: 0.98, pattern: .weave), round: 0.002)
        }
    }

    // MARK: Mozgás

    private static let period = 36.0

    /// A lefelé álló kart a `way` irányba fordítja; az előre mutató köztes iránnyal felfelé sem pördül meg.
    private static func point(_ way: V3) -> simd_float4x4 {
        simd_float4x4(simd_quatf(from: [0, 0, 1], to: normalize(way)) * simd_quatf(from: [0, -1, 0], to: [0, 0, 1]))
    }

    private static func mix(_ a: V3, _ b: V3, _ t: Float) -> V3 { a + (b - a) * t }

    static func pose(_ now: RoomMoment) -> [SolidInstance] {
        let t = loop(now.time, every: period), pace: Float = now.isCalm ? 0.35 : 1, party = ease(0, 1, now.party)
        var all = [SolidInstance(part: Part.room.rawValue)]
        func put(_ part: Part, _ model: simd_float4x4, tint: V4 = [1, 1, 1, 0]) { all.append(SolidInstance(part: part.rawValue, model: model, tint: tint)) }

        // Jelenetek: 6–14 eldugult habzsák, 14–24 egér és cseresznye, 24,5–35 kelt tészta. Ünnepléskor a medve gegjei elhalnak.
        let calmDown = 1 - party
        let clog = during(t, 6.0, 8.5, soft: 0.5) * calmDown, splat = ease(8.15, 8.75, t)
        let cross = during(t, 8.6, 11.2, soft: 0.45) * calmDown, lick = during(t, 10.9, 12.7, soft: 0.5) * calmDown, yum = during(t, 12.2, 14.0, soft: 0.4)
        let watchMouse = during(t, 16.7, 23.9, soft: 0.6) * calmDown, squint = during(t, 18.0, 20.5, soft: 0.5) * calmDown
        let shrug = during(t, 20.5, 22.0, soft: 0.45) * calmDown, surprised = during(t, 22.3, 23.6, soft: 0.35) * calmDown
        // A tészta mérete: dagad, kinyomja az ajtót, majd leereszt.
        let rise = ease(24.5, 30.5, t), sigh = ease(32.2, 34.6, t)
        let swell = 0.62 + 0.20 * ease(20, 24.5, t) * (1 - sigh) + 1.05 * rise * (1 - sigh) - 0.04 * sigh * (1 - ease(35, 36, t))
        let doorOpen = ease(0.86, 1.22, swell)
        let ovenWatch = during(t, 27.2, 34.8, soft: 0.8) * calmDown, dismay = during(t, 28.6, 32.4, soft: 0.6) * calmDown, relief = during(t, 33.0, 35.6, soft: 0.5)

        let happy = max(party, max(yum, relief))

        let big: Float = 1.11
        // Test: légzés, ünnepléskor szökdelés.
        let breath = swing(now.time, 3.6) * 0.010 * pace
        let hop = party * abs(swing(now.time, 1.1)) * 0.07 * pace
        let strain = clog * swing(now.time, 0.22) * 0.006 * pace
        let body = move(bear + [strain, hop, 0]) * turnZ(party * swing(now.time, 2.2) * 0.05 * pace) * grow(big)
        put(.body, body * grow([1 + breath * 0.6, 1, 1 + breath]))
        put(.apron, body * grow([1 + breath * 0.6, 1, 1 + breath]))

        // Torta: lassan forog; ünnepléskor a medve büszkén fél mancson a magasba emeli.
        let lifted: V3 = bear + [0.66, 1.80 + hop, 0.22]
        let cakeAt = arc(cakeHome, lifted, party, lift: 0.12), cakeSize = 1 - 0.22 * party
        let cakeSpin = turnY(Float((now.time * 0.16 * Double(pace)).truncatingRemainder(dividingBy: 2 * .pi)))
        let cakeFrame = move(cakeAt) * turnZ(party * swing(now.time, 2.2) * 0.05 * pace) * grow(cakeSize)
        let topSpot = (cakeFrame * V4(0, 0.482, 0, 1))
        let top: V3 = [topSpot.x, topSpot.y, topSpot.z]

        // Habzsák: díszít, eldugul, aztán pihen a pulton.
        let piping = 1 - max(during(t, 13.0, 24.6, soft: 0.9), max(ovenWatch, cross))
        let stroke: V3 = [-0.125 + swing(now.time, 3.1) * 0.035 * pace, 0.372 + abs(swing(now.time, 0.62)) * 0.018 * pace * (1 - clog), 0.135]
        let work = cakeHome + stroke
        let rest: V3 = [-0.16, counterTop + 0.075, -1.62]
        var tip = mix(rest, work, piping * (1 - party))
        tip.y += sin(piping * .pi) * 0.10
        // Dugulásnál maga elé emeli és megfordítja, hogy belekukkantson a csúcsba.
        let peek = during(t, 6.3, 9.4, soft: 0.8) * (1 - party)
        tip = mix(tip, bear + [0.14, 1.44, 0.50], peek)
        let lean = simd_mix(Float(3.05), 2.38, piping * (1 - party))
        let spin = lean + (5.05 - lean) * peek + strain * 8
        let axis: V3 = normalize([cos(spin), sin(spin), -0.08 + 0.12 * peek])
        // A zsák hólyagosra dagad.
        let fat = 1 + clog * (1.05 * ease(6.5, 8.1, t) * (1 - ease(8.15, 8.45, t)) + 0.08 * swing(now.time, 0.3) * pace)
        let bagFrame = move(tip) * point(-axis)
        put(.bag, bagFrame * grow([fat, 1, fat]))

        // Fej: a kezet, a tortát, az egeret vagy a kemencét nézi.
        let neck = bear + [strain, 1.36 * big + hop, 0.05]
        let idle: V3 = [neck.x + swing(now.time, 9) * 0.7, 1.4 + swing(now.time, 6.5) * 0.18, 0.5]
        var target = mix(idle, V3(0.15, 0.95, -1.2), piping * 0.75)
        target = mix(target, now.focus, now.attention)
        target = mix(target, tip, peek * (1 - cross))
        target = mix(target, V3(-0.5, 1.45, 3), max(cross, max(yum, shrug)))
        target = mix(target, top + [-0.05, 0.05, 0.60], watchMouse * (1 - shrug))
        target = mix(target, V3(1.8, 1.25, -1.5), ovenWatch * (1 - relief))
        target = mix(target, V3(-0.5, 1.6, 3), max(relief, party))
        let peer = squint * (1 - shrug)
        let tilt = swing(now.time, 5.7) * 0.04 * pace + party * swing(now.time, 2.2) * 0.12 * pace + peer * 0.20 - shrug * 0.16 + yum * swing(now.time, 1.6) * 0.07 * pace
        let head = move(neck + [peer * 0.10, -peer * 0.04, peer * 0.07]) * aim(from: neck, to: target, limit: 0.75) * turnZ(-tilt) * turnX(-0.04 * happy) * grow(1.15)
        put(.head, head)
        put(.face, head)
        put(.hat, head * move(-0.012, 0.325 + surprised * 0.03 * pace, -0.015) * turnZ(0.10 + swing(now.time, 3.6) * 0.02 * pace) * turnX(-0.10))

        // Szemek: kancsal, összeszűkült, tágra nyílt vagy boldogan csukott.
        let local = head.inverse * V4(target, 1), way = normalize(V3(local.x, local.y - 0.21, max(0.2, local.z)))
        let blinkBase = during(loop(now.time, every: 4.3), 0.2, 0.52, soft: 0.16) * (1 - cross)
        let smile = max(max(yum, relief * 0.8), party * 0.15)
        let wide = max(surprised, max(cross, dismay))
        let shut = min(1, max(blinkBase, max(smile * 0.92, peer * 0.55)))
        for side in [Float(-1), 1] {
            let eye = head * move([side * 0.080, 0.218, 0.183]) * grow(1 + 0.16 * wide)
            put(.eye, eye)
            var gaze: V3 = [way.x * 0.019, way.y * 0.017, 0.038]
            gaze = mix(gaze, [-side * 0.019, -0.016, 0.037], cross)
            let small = 1 - 0.34 * max(surprised, dismay)
            put(.pupil, eye * move(gaze) * grow(small))
            // A héj hátrabillentve nyitott, előrefordulva csuk.
            let close = max(shut, side < 0 ? 0 : peer * 0.75)
            put(.lid, eye * turnX(-0.55 + 1.95 * close) * turnZ(side * 0.08 * peer))
            let lift = 0.045 * max(surprised, cross * 0.6) + 0.02 * party - 0.028 * peer * (side > 0 ? 1 : -0.4) - 0.02 * clog
            let slant = side * (0.45 * clog - 0.40 * dismay - 0.25 * peer - 0.10 * shrug)
            put(.brow, head * move(side * 0.084, 0.285 + lift, 0.182) * turnZ(slant) * turnX(-0.25))
        }

        // Száj és nyelv.
        let open = min(1, max(party, max(surprised, max(dismay * 0.8, max(yum * 0.5, relief * 0.7)))) + lick * 0.5 + clog * 0.25)
        put(.mouth, head * move(0, 0.060 - 0.010 * open, 0.236 + 0.014 * open) * grow([0.3 + 0.8 * open, 0.02 + 0.98 * open, open]))
        let sweep = swing(now.time, 0.95) * lick
        put(.tongue, head * move(sweep * 0.030, 0.070, 0.256) * turnZ(-sweep * 0.55) * turnX(0.10) * grow([1, max(0.02, lick), max(0.02, lick)]))

        // A hab: a csúcsból az orrra repül, ott olvad el, ahogy lenyalja.
        let noseSpot = head * V4(0, 0.150, 0.305, 1), nose: V3 = [noseSpot.x, noseSpot.y, noseSpot.z]
        let home = 1 - ease(13.0, 14.5, t)
        let flight = splat * home
        let creamSize = ease(8.0, 8.25, t) * (1 - 0.92 * ease(11.3, 12.3, t)) * (1 - ease(12.2, 12.5, t)) * calmDown
        let splash = 1 + during(t, 8.7, 9.3, soft: 0.2) * 0.35
        put(.cream, move(arc(tip, nose, flight, lift: 0.10 * pace + 0.03)) * turnZ(sin(flight * .pi) * 1.2)
            * grow([max(0.001, creamSize * splash * 1.1), max(0.001, creamSize * (2 - splash) * 1.0), max(0.001, creamSize * 1.1)]))

        // Karok: jobb mancs a zsákon, bal a pulton; ünnepléskor az egyik a tortát tartja, a másik integet.
        let shoulders: [V3] = [bear + [-0.235, 1.16 * big + hop, 0.02], bear + [0.235, 1.16 * big + hop, 0.02]]
        let onBag = tip + axis * 0.16 + [0.02 + 0.06 * peek * fat, -0.02, -0.045]
        let wave: V3 = mix([bear.x - 0.55, 1.35, -1.75], [now.focus.x * 0.3 - 0.75, min(1.6, max(1.0, now.focus.y)), -1.55], now.attention)
        var leftPaw: V3 = [bear.x - 0.34, counterTop + 0.065, -1.72]
        leftPaw = mix(leftPaw, wave, now.attention * (1 - clog) * (1 - ovenWatch) * (1 - watchMouse))
        leftPaw.x += now.attention * swing(now.time, 0.9) * 0.035 * pace
        leftPaw = mix(leftPaw, tip + axis * 0.24 + [-0.09, -0.02, -0.02], peek)
        leftPaw = mix(leftPaw, [bear.x - 0.42, 1.30, -1.90], max(shrug, surprised * 0.8))
        leftPaw = mix(leftPaw, [bear.x - 0.14, 1.34, -1.90], dismay)
        leftPaw = mix(leftPaw, bear + [-0.62, 1.66 + swing(now.time, 1.1) * 0.08 * pace, 0.30], party)
        var rightPaw = mix(onBag, V3(bear.x + 0.42, 1.30, -1.90), shrug)
        rightPaw = mix(rightPaw, [bear.x + 0.19, 1.34, -1.88], dismay)
        rightPaw = mix(rightPaw, lifted + [-0.05, -0.02, 0.0], party)
        for (k, paw) in [leftPaw, rightPaw].enumerated() {
            let from = shoulders[k]
            let d = paw - from, long = max(0.2, length(d))
            put(.arm, move(from) * point(d) * grow([1, min(1.7, long / 0.52), 1]))
        }

        put(.cake, cakeFrame * cakeSpin)

        // Habrózsák: a díszítés közben sorra nőnek, a jelenetsor végén a medve újrakezdi.
        for i in 0..<14 {
            let lower = i < 9, a = Float(i) * (lower ? 2 * .pi / 9 : 2 * .pi / 5) + 0.3, r: Float = lower ? 0.155 : 0.090
            let born = Float(i) * 0.42 + 0.3
            let size = (0.35 + 0.65 * ease(born, born + 0.5, t)) * (1 - 0.65 * ease(34.4, 36, t))
            put(.dollop, cakeFrame * cakeSpin * move(cos(a) * r, lower ? 0.368 : 0.483, sin(a) * r) * grow(lower ? max(0.001, size) : size * 0.9))
        }

        // Egér: a pult mögül fel, a torta tetejére, tetteti magát, elszalad, végül visszadobja a cseresznyét.
        let hidden: V3 = [0.68, 0.40, -2.10], onCounter: V3 = [0.68, counterTop, -1.74], ledge = cakeHome + [0.155, 0.37, 0.075]
        let pose = cakeHome + [0.0, 0.482, 0.01]
        var spot = hidden
        func hopTo(_ to: V3, _ from: Float, _ till: Float, _ lift: Float) {
            guard t > from else { return }
            spot = arc(spot, to, ease(from, till, t), lift: lift * pace + 0.02)
        }
        hopTo([0.68, counterTop + 0.02, -2.05], 14.0, 14.7, 0)
        hopTo(onCounter, 14.7, 15.2, 0.08)
        hopTo(ledge, 15.6, 16.2, 0.14)
        hopTo(pose + [0.055, 0, 0.0], 16.3, 16.8, 0.08)
        hopTo(pose, 17.3, 17.9, 0.05)
        hopTo(ledge, 21.2, 21.7, 0.10)
        hopTo(onCounter, 21.7, 22.2, 0.08)
        hopTo(hidden, 22.3, 22.9, 0.04)
        hopTo(onCounter, 23.3, 24.0, 0.12)
        hopTo(hidden, 24.9, 25.6, 0.05)
        let dance = party
        let stage: V3 = [0.56, counterTop + abs(swing(now.time, 0.55)) * 0.09 * pace, -1.62]
        spot = arc(spot, stage, dance, lift: 0.20)
        let still = during(t, 17.8, 21.0, soft: 0.3) * (1 - dance)
        let sniff = swing(now.time, 0.5) * 0.04 * pace * (1 - still)
        let faceTurn = -0.5 + 0.9 * ease(15.3, 16.0, t) * (1 - ease(17.2, 17.8, t)) + dance * (0.5 + swing(now.time, 1.4) * 0.7 * pace)
        let mouseFrame = move(spot) * turnY(faceTurn * (1 - still)) * turnZ(sniff + dance * swing(now.time, 0.9) * 0.18 * pace)
            * grow([1.48 - 0.06 * still, 1.48 - 0.12 * still, 1.48])
        put(.mouse, mouseFrame)
        // Megdermedve csukott szemmel, egyszer kikacsint.
        let wink = during(t, 19.3, 20.1, soft: 0.18)
        let mouseBlink = during(loop(now.time, every: 3.7), 0.1, 0.3, soft: 0.08)
        for side in [Float(-1), 1] {
            let closed = max(mouseBlink, still * (side > 0 ? 1 - wink : 1))
            put(.mouseEye, mouseFrame * move(side * 0.019, 0.146, 0.040) * grow([1, max(0.08, 1 - closed), 1]))
        }

        // Cseresznye: a torta tetején, az egér mancsában, a fején, végül vissza.
        let paws = (mouseFrame * V4(0, 0.060, 0.085, 1)), held: V3 = [paws.x, paws.y, paws.z]
        let crown = (mouseFrame * V4(0, 0.168, 0.0, 1)), onHead: V3 = [crown.x, crown.y, crown.z]
        let grab = ease(16.8, 17.2, t), wear = ease(17.6, 18.0, t), takeOff = ease(21.0, 21.3, t), back = ease(23.6, 24.5, t)
        var fruit = mix(top, held, grab)
        fruit = mix(fruit, onHead, wear * (1 - takeOff))
        fruit = arc(fruit, top, back, lift: 0.30 * pace + 0.04)
        fruit = mix(fruit, top, party)
        put(.cherry, move(fruit) * turnZ(sin(back * .pi) * 2.2 * pace) * grow(1.05 * cakeSize))

        // Mézeskalács csiga: lassú ovális a pult bal felén.
        let lap = Float((now.time / 46 * Double(now.isCalm ? 0.6 : 1)).truncatingRemainder(dividingBy: 1)) * 2 * .pi
        let slug: V3 = [-0.63 + cos(lap) * 0.40, counterTop, -1.565 + sin(lap) * 0.035]
        let crawl = 1 + swing(now.time, 1.4) * 0.05 * pace
        put(.snail, move(slug) * turnY(atan2(-cos(lap) * 0.09, -sin(lap) * 0.40)) * grow([crawl, 2 - crawl, 1]))

        // Kemence: tészta, ajtó, parázs, gőz.
        let out = max(0, swell - 0.75)
        let doughAt = oven + [0, -0.06 + out * 0.07, -0.17 + out * 0.30]
        let puffing = dismay * swing(now.time, 0.8) * 0.025 * pace
        put(.dough, move(doughAt) * turnZ(sigh * (1 - sigh) * swing(now.time, 0.35) * 0.3 * pace) * grow([swell + puffing, swell * (1 - 0.06 * sigh * (1 - sigh)) - puffing, swell * 0.92]))
        put(.door, move(oven + [0, -0.20, 0.015]) * turnX(1.62 * doorOpen + swing(now.time, 0.4) * 0.015 * during(t, 27.8, 29.0) * pace))
        for i in 0..<5 {
            let x = -0.22 + Float(i) * 0.11, flicker = swing(now.time, 1.3 + Double(i) * 0.17, Double(i) * 0.37) * 0.18 * pace
            put(.ember, move(oven + [x, -0.165, -0.30]) * turnZ(flicker * 0.5) * grow([1, 1 + flicker, 1]), tint: [1, 1, 1, flicker * 0.2])
        }

        // Habverő az üstben, lógó lábasok, habverő a rúdon.
        let stir = Float((now.time / 3.4).truncatingRemainder(dividingBy: 1)) * 2 * .pi
        let stirAt: V3 = [-1.38 + cos(stir) * 0.085 * pace, 1.50, -3.28 + sin(stir) * 0.085 * pace]
        put(.whisk, move(stirAt) * turnZ(-cos(stir) * 0.22 * pace) * turnX(sin(stir) * 0.22 * pace) * grow(1.25))
        put(.whisk, move(-0.72, 2.11, -3.55) * turnZ(swing(now.time, 2.9) * 0.12 * pace + party * swing(now.time, 1.1) * 0.2 * pace) * grow(1.2))
        for (i, x) in [Float(-1.62), -1.26, -0.98].enumerated() {
            let size: Float = i == 1 ? 0.82 : 1
            put(.pan, move(x, 2.11, -3.55) * turnZ(swing(now.time, 3.3 + Double(i) * 0.4, Double(i) * 0.3) * 0.05 * pace) * grow(size))
        }

        // Gőzpamacsok a leeresztéskor, és halkan a friss kenyér fölött.
        for i in 0..<7 {
            let start = 32.3 + Float(i) * 0.22
            let k = ease(start, start + 1.6, t) * (1 - ease(35.0, 36.0, t))
            let size = during(t, start, start + 1.7, soft: 0.5)
            let side = Float(i % 3 - 1) * 0.10
            put(.puff, move(oven + [-0.04 + side * (0.6 + k), 0.04 + k * 0.62, 0.10 + k * 0.22]) * grow(max(0.001, size * (0.6 + k * 1.1))))
        }
        for i in 0..<5 {
            let k = Float(i) / 5, up = swing(now.time, 7, Double(k)) * 0.5 + 0.5
            put(.puff, move([-1.22 + swing(now.time, 4, Double(k)) * 0.04, 1.14 + up * 0.20, -1.86]) * grow(max(0.001, 0.34 * sin(up * .pi) * pace)))
        }

        // Ünnepi csillagok körben a medve körül.
        let colors: [V4] = [[1, 0.15, 0.25, 0], [1, 0.65, 0.05, 0], [0.1, 0.75, 0.8, 0], [0.45, 0.8, 0.1, 0], [0.65, 0.2, 0.9, 0]]
        for i in 0..<18 {
            let k = Float(i) / 18, a = Float((now.time * Double(0.09 * pace)).truncatingRemainder(dividingBy: 1)) * 2 * .pi + k * 2 * .pi
            let at: V3 = [-0.20 + cos(a) * (0.85 + Float(i % 3) * 0.18), 1.55 + sin(a) * 0.55 + Float(i % 4) * 0.09, -1.95 + Float(i % 5) * 0.12]
            put(.confetti, move(at) * turnZ(swing(now.time, 3, Double(k)) * 1.2 * pace) * grow(max(0.001, party * (0.8 + Float(i % 3) * 0.3))), tint: colors[i % 5])
        }
        return all
    }
}
