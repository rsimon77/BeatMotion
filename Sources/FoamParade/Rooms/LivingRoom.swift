import BeatCore
import simd
import SolidKit

/// Nappali. A cirmos a kezet figyeli és kap utána; ha unatkozik, lelöki a vázát, amelyet a porszívón utazó egér elkap és visszadob.
/// A falon a kutya portréja a szemével követi a mosót, a kakukk napszemüvegben jön elő.
enum LivingRoom: Room {
    static let look = RoomLook(wall: Paint.linear(0x7FA08A), floor: Paint.linear(0x9A6236), lamp: [-0.2, 2.72, -2.7], lampColor: [1, 0.74, 0.46],
                               lights: [.init(place: [-2.05, 1.62, -4.1], color: [1.0, 0.62, 0.30], reach: 2.6)])

    private enum Part: Int, CaseIterable { case room, body, head, face, eye, pupil, arm, tail, vase, vacuum, mouse, bird, doors, portraitEye, tongue, pendulum }

    // MARK: Hálók

    static func parts() -> [SolidPart] {
        Part.allCases.map { part in
            switch part {
            case .room: SolidPart(mesh: interior())
            case .body: SolidPart(mesh: catBody(), fur: 0.026)
            case .head: SolidPart(mesh: catHead(), fur: 0.010)
            case .face: SolidPart(mesh: catFace())
            case .eye: SolidPart(mesh: ball(0.036, Paint(0xA6D63E, rough: 0.05, glow: 0.10)))
            case .pupil: SolidPart(mesh: ball(0.02, Paint(0x050505, rough: 0.05)))
            case .arm: SolidPart(mesh: catArm(), fur: 0.016)
            case .tail: SolidPart(mesh: catTail(), fur: 0.022)
            case .vase: SolidPart(mesh: vase())
            case .vacuum: SolidPart(mesh: vacuum())
            case .mouse: SolidPart(mesh: mouse(), fur: 0.005)
            case .bird: SolidPart(mesh: bird())
            case .doors: SolidPart(mesh: door())
            case .portraitEye: SolidPart(mesh: ball(0.012, Paint(0x080808, rough: 0.1)))
            case .tongue: SolidPart(mesh: tongue())
            case .pendulum: SolidPart(mesh: pendulum())
            }
        }
    }

    private static let ginger = Paint(0xD98A42, rough: 0.95, pattern: .fur, scale: 0.9), cream = Paint(0xFFF3E0, rough: 0.95, pattern: .fur, scale: 0.05)
    private static let pink = Paint(0xF0909A, rough: 0.4)

    private static func ball(_ r: Float, _ paint: Paint) -> SolidMesh {
        var m = SolidMesh()
        m.ball(.zero, r, paint)
        return m
    }

    private static func catBody() -> SolidMesh {
        var m = SolidMesh()
        m.blob([
            .ball([0, 0.21, -0.03], 0.18, stretch: [1.02, 1.12, 0.98], ginger), .ball([0, 0.42, 0.03], 0.125, stretch: [1, 1.1, 0.95], ginger),
            .ball([0, 0.38, 0.09], 0.085, stretch: [0.9, 1.4, 0.8], cream), .limb([0, 0.48, 0.03], [0, 0.60, 0.05], 0.095, 0.085, ginger),
            .ball([-0.14, 0.11, 0.05], 0.10, stretch: [0.8, 1, 1.2], ginger), .ball([0.14, 0.11, 0.05], 0.10, stretch: [0.8, 1, 1.2], ginger),
            .ball([-0.15, 0.03, 0.17], 0.042, stretch: [1, 0.8, 1.5], cream), .ball([0.15, 0.03, 0.17], 0.042, stretch: [1, 0.8, 1.5], cream),
        ], blend: 0.07, cell: 0.012)
        return m
    }

    private static func catHead() -> SolidMesh {
        var m = SolidMesh()
        m.blob([
            .ball([0, 0.03, 0], 0.125, stretch: [1.12, 0.94, 0.95], ginger), .ball([-0.036, -0.018, 0.098], 0.040, cream), .ball([0.036, -0.018, 0.098], 0.040, cream),
            .ball([0, -0.045, 0.085], 0.036, cream), .ball([-0.085, -0.02, 0.045], 0.052, ginger), .ball([0.085, -0.02, 0.045], 0.052, ginger),
            .ball([0, 0.045, 0.095], 0.036, stretch: [0.75, 1.5, 1], ginger),
            .limb([-0.082, 0.105, 0], [-0.112, 0.195, -0.005], 0.042, 0.006, ginger), .limb([0.082, 0.105, 0], [0.112, 0.195, -0.005], 0.042, 0.006, ginger),
        ], blend: 0.035, cell: 0.0075)
        return m
    }

    /// Orr, száj, bajusz és a fül belseje: ezeken nincs szőr.
    private static func catFace() -> SolidMesh {
        var m = SolidMesh()
        for side in [Float(-1), 1] {
            m.ball([side * 0.094, 0.137, 0.040], [0.017, 0.032, 0.010], Paint(0xE7A08E, rough: 0.8))
            for k in 0..<3 {
                let y = Float(k) * 0.014 - 0.030
                m.tube([[side * 0.055, y, 0.138], [side * 0.13, y * 1.4, 0.145], [side * 0.205, y * 2.4 - 0.008, 0.110]], [0.0016, 0.0006], Paint(0xFFFFFF, rough: 0.4), sides: 5)
            }
        }
        m.ball([0, 0.012, 0.150], [0.019, 0.013, 0.012], pink)
        m.tube([[-0.034, -0.030, 0.146], [-0.014, -0.042, 0.152], [0, -0.024, 0.151], [0.014, -0.042, 0.152], [0.034, -0.030, 0.146]], [0.0034], Paint(0x4A2A1E, rough: 0.7), sides: 6)
        return m
    }

    /// Az origóból lefelé nyúló mellső láb.
    private static func catArm() -> SolidMesh {
        var m = SolidMesh()
        m.blob([.limb(.zero, [0, -0.27, 0], 0.048, 0.034, ginger), .ball([0, -0.30, 0.012], 0.043, stretch: [1.05, 0.9, 1.15], cream)], blend: 0.03, cell: 0.008)
        return m
    }

    /// A farok egyharmada; három ilyen fűződik össze.
    private static func catTail() -> SolidMesh {
        var m = SolidMesh()
        m.tube([.zero, [0, 0.10, 0], [0, 0.20, 0]], [0.030, 0.029, 0.027], ginger)
        return m
    }

    private static func vase() -> SolidMesh {
        var m = SolidMesh()
        m.lathe(.zero, [[0, 0], [0.045, 0], [0.050, 0.008], [0.078, 0.07], [0.080, 0.10], [0.060, 0.155], [0.034, 0.19], [0.032, 0.21], [0.046, 0.232],
                        [0.040, 0.232], [0.028, 0.21]], Paint(0x2E6FC4, rough: 0.12, pattern: .dots, scale: 0.05))
        let stem = Paint(0x3C8A3A, rough: 0.6)
        for (i, (x, z, h, hex)) in [(Float(-0.05), Float(0.01), Float(0.40), UInt32(0xFF5A7D)), (0.045, 0.02, 0.43, 0xFFD23F), (0, -0.04, 0.47, 0xFF8A3C)].enumerated() {
            let top: V3 = [x * 1.7, h, z]
            m.tube([[0, 0.18, 0], [x * 0.5, h * 0.7, z * 0.5], top], [0.005], stem, sides: 7)
            for k in 0..<8 {
                let a = Float(k) / 8 * 2 * .pi + Float(i)
                m.ball(top + [cos(a) * 0.030, sin(a) * 0.030, 0.004], [0.020, 0.020, 0.008], Paint(hex, rough: 0.6), rows: 8, columns: 10)
            }
            m.ball(top + [0, 0, 0.010], [0.017, 0.017, 0.010], Paint(0x7A4A1C, rough: 0.9), rows: 8, columns: 12)
        }
        return m
    }

    private static func vacuum() -> SolidMesh {
        var m = SolidMesh()
        m.lathe(.zero, [[0, 0.012], [0.205, 0.012], [0.215, 0.025], [0.215, 0.075], [0.200, 0.092], [0, 0.095]], Paint(0xE9EDF2, rough: 0.22))
        m.ring([0, 0.052, 0], radius: 0.214, thickness: 0.010, Paint(0x2B3038, rough: 0.6))
        m.cylinder([0, 0.092, -0.10], radius: 0.045, height: 0.028, Paint(0x2B3038, rough: 0.3))
        for x in [Float(-0.05), 0.05] { m.ball([x, 0.062, 0.210], 0.016, Paint(0x3FE0FF, rough: 0.2, glow: 1.6)) }
        return m
    }

    /// Az egér kis sisakban, nadrágtartó nélkül; előre, +z felé néz.
    private static func mouse() -> SolidMesh {
        var m = SolidMesh()
        let grey = Paint(0x9A9AA6, rough: 0.95, pattern: .fur, scale: 0.05), light = Paint(0xE5DDDA, rough: 0.95, pattern: .fur, scale: 0)
        m.blob([
            .ball([0, 0.055, 0], 0.045, stretch: [1, 1.2, 1], grey), .ball([0, 0.055, 0.022], 0.030, light), .ball([0, 0.130, 0.008], 0.036, grey),
            .limb([0, 0.125, 0.03], [0, 0.118, 0.062], 0.020, 0.009, light), .limb([-0.03, 0.085, 0.01], [-0.075, 0.135, 0.02], 0.010, 0.009, grey),
            .limb([0.03, 0.085, 0.01], [0.075, 0.135, 0.02], 0.010, 0.009, grey), .ball([-0.025, 0.010, 0.03], 0.016, stretch: [1, 0.7, 1.6], pink),
            .ball([0.025, 0.010, 0.03], 0.016, stretch: [1, 0.7, 1.6], pink),
        ], blend: 0.016, cell: 0.0045)
        for side in [Float(-1), 1] {
            m.ball([side * 0.036, 0.166, 0], [0.026, 0.026, 0.007], grey, rows: 12, columns: 16)
            m.ball([side * 0.036, 0.166, 0.005], [0.018, 0.018, 0.005], pink, rows: 10, columns: 14)
            m.ball([side * 0.015, 0.140, 0.040], 0.0062, Paint(0x060606, rough: 0.05))
        }
        m.ball([0, 0.119, 0.071], 0.006, Paint(0x2A1A1A, rough: 0.2))
        m.tube([[0, 0.03, -0.04], [0.03, 0.03, -0.09], [0.0, 0.05, -0.13]], [0.005, 0.002], pink, sides: 7)
        m.lathe([0, 0.150, 0.004], [[0.040, 0], [0.037, 0.018], [0.022, 0.034], [0, 0.038]], Paint(0xE8372C, rough: 0.2))
        return m
    }

    private static func bird() -> SolidMesh {
        var m = SolidMesh()
        let yellow = Paint(0xFFC928, rough: 0.7)
        m.blob([.ball(.zero, 0.045, yellow), .ball([0, 0.055, 0.02], 0.034, yellow), .limb([0, 0, -0.03], [0, 0.02, -0.085], 0.02, 0.008, yellow)], blend: 0.02, cell: 0.005)
        m.ball([0, 0.048, 0.060], [0.009, 0.007, 0.018], Paint(0xFF7420, rough: 0.4))
        for side in [Float(-1), 1] {
            m.ball([side * 0.015, 0.064, 0.050], [0.014, 0.010, 0.006], Paint(0x07080A, rough: 0.06))
            m.ball([side * 0.045, 0.005, -0.01], [0.010, 0.022, 0.035], Paint(0xF2A81C, rough: 0.7))
        }
        m.rod([-0.03, 0.068, 0.049], [0.03, 0.068, 0.049], 0.003, Paint(0x07080A, rough: 0.1))
        return m
    }

    /// Ajtószárny, a bal éle az origóban.
    private static func door() -> SolidMesh {
        var m = SolidMesh()
        m.box([0.03, 0, 0], [0.06, 0.12, 0.008], Paint(0x7D4A24, rough: 0.5, pattern: .wood), round: 0.003)
        return m
    }

    private static func tongue() -> SolidMesh {
        var m = SolidMesh()
        m.ball([0, -0.03, 0], [0.018, 0.034, 0.006], Paint(0xE8506A, rough: 0.35))
        return m
    }

    private static func pendulum() -> SolidMesh {
        var m = SolidMesh()
        m.rod(.zero, [0, -0.26, 0], 0.004, Paint(0xC9A14A, rough: 0.25, metal: 1))
        m.ball([0, -0.28, 0], [0.035, 0.035, 0.008], Paint(0xD8AE4E, rough: 0.2, metal: 1))
        return m
    }

    // MARK: A berendezés

    private static let pouf: V3 = [0.86, 0, -1.55], seat: Float = 0.52, table: V3 = [0.30, 0, -1.75], tableTop: Float = 0.62
    private static let clock: V3 = [-1.62, 2.02, -4.80], portrait: V3 = [-0.42, 1.98, -4.86]

    private static func interior() -> SolidMesh {
        var m = SolidMesh()
        m.shell(wall: Paint(0x7FA08A, rough: 0.9, pattern: .stripes, scale: 0.24), floor: Paint(0xA86C3C, rough: 0.34, pattern: .planks, scale: 0.14))
        rug(&m)
        sofa(&m, at: [-0.42, 0, -4.25])
        shelf(&m, at: [1.62, 0, -4.66])
        pictures(&m)
        lamps(&m)
        plant(&m, at: [-1.62, 0, -2.75])

        // Puff és asztalka elöl.
        let velvet = Paint(0x9C2F4D, rough: 0.9, pattern: .weave), brass = Paint(0xC9A14A, rough: 0.25, metal: 1), walnut = Paint(0x6E4022, rough: 0.35, pattern: .wood)
        m.lathe(pouf, [[0, 0.05], [0.30, 0.05], [0.35, 0.09], [0.365, 0.25], [0.35, 0.42], [0.30, 0.49], [0.18, 0.515], [0, 0.52]], velvet)
        m.ring(pouf + [0, 0.26, 0], radius: 0.366, thickness: 0.010, brass)
        m.cylinder(pouf, radius: 0.27, height: 0.06, walnut)
        m.cylinder(table + [0, tableTop - 0.03, 0], radius: 0.21, height: 0.03, walnut, round: 0.010)
        m.rod(table + [0, 0.05, 0], table + [0, tableTop - 0.03, 0], 0.022, brass)
        m.lathe(table, [[0, 0], [0.16, 0], [0.16, 0.012], [0.05, 0.035], [0.022, 0.07], [0, 0.07]], brass)
        // Könyvek és bögre bal oldalt, egy zsámolyon.
        let stool: V3 = [-1.02, 0, -1.72]
        for (x, z) in [(Float(-0.17), Float(-0.13)), (0.17, -0.13), (-0.17, 0.13), (0.17, 0.13)] {
            m.rod(stool + [x * 1.15, 0, z * 1.15], stool + [x, 0.50, z], 0.018, walnut)
        }
        m.box(stool + [0, 0.52, 0], [0.50, 0.045, 0.38], walnut, round: 0.015)
        for (i, hex) in [UInt32(0x2F5D8C), 0xD9A441, 0xA83A32].enumerated() {
            m.box(stool + [Float(i) * 0.012 - 0.06, 0.562 + Float(i) * 0.042, 0], [0.26 - Float(i) * 0.02, 0.038, 0.19], Paint(hex, rough: 0.55), round: 0.006)
            m.box(stool + [Float(i) * 0.012 - 0.052, 0.562 + Float(i) * 0.042, 0.003], [0.255 - Float(i) * 0.02, 0.028, 0.192], Paint(0xF4ECD8, rough: 0.9), round: 0.002)
        }
        m.lathe(stool + [0.16, 0.543, 0.05], [[0, 0], [0.034, 0], [0.040, 0.01], [0.042, 0.085], [0.037, 0.085], [0.035, 0.07], [0, 0.07]], Paint(0xF6F2EA, rough: 0.15))
        m.ring(stool + [0.208, 0.588, 0.05], normal: [0, 0, 1], radius: 0.024, thickness: 0.006, Paint(0xF6F2EA, rough: 0.15))
        // Gombolyag.
        for k in 0..<9 {
            let a = Float(k) * 0.7
            m.ring([-0.42, 0.10, -2.15], normal: [sin(a) * cos(a * 1.7), cos(a), sin(a * 1.3)], radius: 0.085, thickness: 0.017, Paint(0x3BA7C9, rough: 0.95, pattern: .weave))
        }
        m.ball([-0.42, 0.10, -2.15], 0.090, Paint(0x3496B6, rough: 0.95, pattern: .weave))
        m.tube([[-0.36, 0.02, -2.10], [-0.10, 0.012, -2.02], [0.10, 0.012, -2.20], [0.34, 0.012, -2.12], [0.55, 0.012, -2.0]], [0.006], Paint(0x3BA7C9, rough: 0.95), sides: 6)
        return m
    }

    private static func rug(_ m: inout SolidMesh) {
        for (i, (r, hex)) in [(Float(1.25), UInt32(0xE8DCC4)), (1.10, 0xC4553F), (0.86, 0xF0E4CC), (0.62, 0x35667A), (0.36, 0xF0E4CC)].enumerated() {
            m.lathe([-0.1, 0, -2.75], [[0, 0.012 + Float(i) * 0.002], [r - 0.01, 0.012 + Float(i) * 0.002], [r, 0.002]].reversed(), Paint(hex, rough: 0.98, pattern: .weave), columns: 56)
        }
    }

    private static func sofa(_ m: inout SolidMesh, at p: V3) {
        let cloth = Paint(0x35667A, rough: 0.9, pattern: .weave), mustard = Paint(0xE0A030, rough: 0.9, pattern: .weave)
        m.box(p + [0, 0.24, 0], [1.90, 0.26, 0.82], cloth, round: 0.06)
        m.box(p + [0, 0.62, -0.32], [1.90, 0.74, 0.24], cloth, round: 0.11)
        for side in [Float(-1), 1] {
            m.box(p + [side * 0.96, 0.42, 0], [0.24, 0.58, 0.86], cloth, round: 0.11)
            m.box(p + [side * 0.43, 0.43, 0.05], [0.84, 0.18, 0.70], cloth, round: 0.07)
            for z in [Float(-0.32), 0.32] { m.rod(p + [side * 0.86, 0, z], p + [side * 0.84, 0.12, z], 0.025, Paint(0x5A3218, rough: 0.4)) }
        }
        var pillow = SolidMesh()
        pillow.blob([.ball(.zero, 0.17, stretch: [1, 1, 0.42], mustard)] + [(-1, -1), (1, -1), (-1, 1), (1, 1)].map {
            .limb(.zero, [Float($0.0) * 0.17, Float($0.1) * 0.17, 0], 0.07, 0.022, mustard)
        }, blend: 0.09, cell: 0.014)
        m.add(pillow, at: move(p + [-0.62, 0.66, -0.10]) * turnZ(0.25) * turnX(-0.25))
        m.add(pillow, at: move(p + [0.66, 0.65, -0.12]) * turnZ(-0.2) * turnX(-0.25))
    }

    private static func shelf(_ m: inout SolidMesh, at p: V3) {
        let wood = Paint(0x7A4A28, rough: 0.45, pattern: .wood)
        var random = SplitMix64(seed: 11)
        for side in [Float(-1), 1] { m.box(p + [side * 0.62, 1.15, 0], [0.045, 2.30, 0.34], wood, round: 0.006) }
        m.box(p + [0, 1.15, -0.15], [1.22, 2.28, 0.02], Paint(0x5A3218, rough: 0.6, pattern: .wood), round: 0.003)
        let colors: [UInt32] = [0xA83A32, 0x2F5D8C, 0xD9A441, 0x3F7A54, 0x7B4B8C, 0xD8CDB8, 0x20404F, 0xC96A3A]
        for row in 0...5 {
            let y = 0.06 + Float(row) * 0.445
            m.box(p + [0, y, 0], [1.22, 0.035, 0.33], wood, round: 0.005)
            guard row < 5 else { continue }
            var x: Float = -0.57
            while x < 0.52 {
                if Float.random(in: 0...1, using: &random) < 0.10 { x += 0.12; continue }
                let w = Float.random(in: 0.024...0.055, using: &random), h = Float.random(in: 0.24...0.35, using: &random)
                var book = SolidMesh()
                book.box([0, h / 2, 0], [w, h, 0.21], Paint(colors[Int.random(in: 0..<colors.count, using: &random)], rough: 0.55, pattern: .books, scale: h), round: 0.006)
                let lean: Float = Float.random(in: 0...1, using: &random) < 0.12 ? 0.12 : 0
                m.add(book, at: move(p + [x + w / 2 + lean * 0.12, y + 0.018, 0.02]) * turnZ(lean))
                x += w + 0.003 + lean * 0.35
            }
        }
        m.ball(p + [-0.30, 2.42, 0.02], 0.13, Paint(0x3C7FB8, rough: 0.35, pattern: .marble))
        m.ring(p + [-0.30, 2.42, 0.02], normal: [0.4, 0.1, 1], radius: 0.15, thickness: 0.008, Paint(0xC9A14A, rough: 0.25, metal: 1))
    }

    private static func pictures(_ m: inout SolidMesh) {
        let gold = Paint(0xC89B3C, rough: 0.3, metal: 0.9, pattern: .brushed)
        func frame(_ c: V3, _ w: Float, _ h: Float, _ back: UInt32) {
            m.box(c, [w, h, 0.02], Paint(back, rough: 0.8), round: 0.002)
            for s in [Float(-1), 1] {
                m.box(c + [s * w / 2, 0, 0.015], [0.055, h + 0.055, 0.05], gold, round: 0.018)
                m.box(c + [0, s * h / 2, 0.015], [w + 0.055, 0.055, 0.05], gold, round: 0.018)
            }
        }
        // A kutya portréja, domború képként.
        frame(portrait, 0.62, 0.74, 0x3A4F6B)
        let fur = Paint(0xB9834E, rough: 0.8), dark = Paint(0x6E4526, rough: 0.8), snout = Paint(0xE9D3B2, rough: 0.8), suit = Paint(0x7E1F2C, rough: 0.7)
        var dog = SolidMesh()
        dog.blob([
            .ball([0, 0.06, 0], 0.13, stretch: [1, 1.05, 0.45], fur), .ball([0, -0.02, 0.045], 0.068, stretch: [1.05, 0.8, 0.6], snout),
            .limb([-0.12, 0.11, 0], [-0.165, -0.04, 0.01], 0.042, 0.045, dark), .limb([0.12, 0.11, 0], [0.165, -0.04, 0.01], 0.042, 0.045, dark),
            .ball([0, -0.27, -0.01], 0.20, stretch: [1.15, 0.62, 0.3], suit),
        ], blend: 0.03, cell: 0.010)
        dog.ball([0, 0.015, 0.092], [0.026, 0.018, 0.014], Paint(0x16100E, rough: 0.15))
        for s in [Float(-1), 1] {
            dog.ball([s * 0.047, 0.088, 0.048], [0.024, 0.026, 0.012], Paint(0xFBFBF6, rough: 0.2))
            dog.slab([[0, -0.185], [s * 0.065, -0.155], [s * 0.065, -0.215]], z: 0.055, depth: 0.012, Paint(0xE9B93C, rough: 0.5))
        }
        m.add(dog, at: move(portrait + [0, 0, 0.02]))
        frame([0.52, 2.10, -4.86], 0.36, 0.30, 0x9CC7DF)
        m.slab([[0.36, 1.97], [0.68, 1.97], [0.58, 2.13], [0.46, 2.06]], z: -4.845, depth: 0.004, Paint(0x4F8A55, rough: 0.9))
        m.ball([0.60, 2.18, -4.845], [0.025, 0.025, 0.004], Paint(0xFFD95A, rough: 0.8))
        // Kakukkos óra.
        let wood = Paint(0x5C3317, rough: 0.5, pattern: .wood)
        m.box(clock, [0.30, 0.34, 0.16], wood, round: 0.012)
        m.slab([[-0.22, 0.14], [0.22, 0.14], [0, 0.34]].map { $0 + SIMD2(clock.x, clock.y) }, z: clock.z + 0.01, depth: 0.24, Paint(0x8A2F22, rough: 0.6))
        m.box(clock + [0, 0.085, 0.078], [0.122, 0.122, 0.012], Paint(0x120A06, rough: 0.9), round: 0.002)
        m.ball(clock + [0, -0.07, 0.080], [0.078, 0.078, 0.010], Paint(0xF6EED8, rough: 0.4))
        m.rod(clock + [0, -0.07, 0.093], clock + [0.035, -0.035, 0.093], 0.004, Paint(0x1A1A1A))
        m.rod(clock + [0, -0.07, 0.093], clock + [-0.02, -0.01, 0.093], 0.003, Paint(0x1A1A1A))
    }

    private static func lamps(_ m: inout SolidMesh) {
        let shade = Paint(0xFFE2B0, rough: 0.8, pattern: .weave, glow: 0.55), brass = Paint(0xC9A14A, rough: 0.25, metal: 1)
        // Mennyezeti lámpa: a fény a búra alól indul.
        m.rod([-0.2, 2.95, -2.7], [-0.2, 3.2, -2.7], 0.008, brass)
        m.lathe([-0.2, 2.76, -2.7], [[0.27, 0], [0.24, 0.08], [0.14, 0.17], [0.03, 0.20], [0.028, 0.20]], shade)
        // Állólámpa a kanapé mellett.
        let p: V3 = [-2.05, 0, -4.35]
        m.lathe(p, [[0, 0], [0.15, 0], [0.15, 0.015], [0.03, 0.035], [0, 0.035]], brass)
        m.rod(p, p + [0, 1.45, 0], 0.013, brass)
        m.lathe(p + [0, 1.38, 0], [[0.20, 0], [0.13, 0.27], [0.125, 0.27]], Paint(0xFFD898, rough: 0.8, pattern: .weave, glow: 1.1))
    }

    private static func plant(_ m: inout SolidMesh, at p: V3) {
        m.lathe(p, [[0, 0], [0.13, 0], [0.14, 0.01], [0.18, 0.27], [0.19, 0.29], [0.165, 0.29], [0.155, 0.25], [0, 0.25]], Paint(0xD9D2C4, rough: 0.35, pattern: .marble))
        var random = SplitMix64(seed: 5)
        for k in 0..<16 {
            let a = Float(k) * 2.4, tilt = Float.random(in: 0.25...0.95, using: &random), long = Float.random(in: 0.55...1.05, using: &random)
            let way: V3 = [cos(a) * tilt, 1, sin(a) * tilt], tip = p + [0, 0.25, 0] + normalize(way) * long
            m.tube([p + [0, 0.25, 0], p + [0, 0.25, 0] + normalize(way + [0, 0.6, 0]) * long * 0.55, tip], [0.008, 0.005], Paint(0x3E6B34, rough: 0.6), sides: 7)
            var leaf = SolidMesh()
            leaf.ball([0, 0, 0.13], [0.085, 0.006, 0.15], Paint(k % 3 == 0 ? 0x5DA24A : 0x3F8740, rough: 0.35), rows: 12, columns: 18)
            m.add(leaf, at: move(tip) * turnY(.pi / 2 - a) * turnX(0.55))
        }
    }

    // MARK: Mozgás

    private static let period = 30.0

    static func pose(_ now: RoomMoment) -> [SolidInstance] {
        let t = loop(now.time, every: period), pace: Float = now.isCalm ? 0.35 : 1
        var all = [SolidInstance(part: Part.room.rawValue)]
        func put(_ part: Part, _ model: simd_float4x4, tint: V4 = [1, 1, 1, 0]) { all.append(SolidInstance(part: part.rawValue, model: model, tint: tint)) }

        // 11. mp: a macska a vázára néz, óvatosan pöccinti, 13,2-nél leesik.
        let plot = during(t, 10.2, 14.6, soft: 0.7), push = ease(11.6, 12.9, t) - ease(13.4, 14.2, t)
        let cat = pouf + [0, seat, 0], breath = swing(now.time, 3.4) * 0.008 * pace
        let hop = now.party * abs(swing(now.time, 0.9)) * 0.10 * pace
        let base = move(cat + [0, hop, 0]) * turnY(-0.18) * grow([1 - breath, 1 + breath, 1 - breath])
        put(.body, base)

        let neck = cat + [0, 0.62 + hop, 0.10], vaseSpot = table + [0.02, tableTop + 0.15, 0]
        let idle: V3 = [neck.x + swing(now.time, 11) * 0.8, 1.25 + swing(now.time, 7) * 0.2, 0.4]
        // Lökés közben az ártatlan pillantás a nézőre: 13,4 után.
        let innocent = during(t, 13.5, 17, soft: 0.35)
        var target = idle + (now.focus - idle) * now.attention
        target += (vaseSpot - target) * plot
        target += (V3(0.1, 1.5, 4) - target) * innocent
        let head = move(neck) * aim(from: neck, to: target, limit: 1.0) * turnZ(swing(now.time, 5.3) * 0.05 + now.party * swing(now.time, 1.8) * 0.15)
        put(.head, head)
        put(.face, head)
        let blink = max(during(loop(now.time, every: 4.7), 0.2, 0.42, soft: 0.1), innocent * during(t, 14.6, 15.1, soft: 0.2))
        let local = head.inverse * V4(target, 1), way = normalize(V3(local.x, local.y, max(0.2, local.z)))
        let wide = 0.62 + 0.5 * max(now.attention, plot)
        for side in [Float(-1), 1] {
            let eye = head * move([side * 0.056, 0.046, 0.098])
            put(.eye, eye * grow([1, 1 - 0.92 * blink, 1]))
            put(.pupil, eye * move([way.x * 0.012, way.y * 0.010 * (1 - blink), 0.0185]) * grow([wide, max(0.05, 1.25 * (1 - blink)), 1]))
        }

        // Bal mancs a talajon vagy a váza felé; a jobb a kéz után kap.
        let left = cat + [-0.075, 0.39 + hop, 0.15], right = cat + [0.075, 0.39 + hop, 0.15]
        let down: V3 = [0, -1, 0.10]
        let shove = normalize(vaseSpot + [0.10 - push * 0.10, 0, 0.05] - left)
        let raise = ease(0.1, 0.9, max(plot * ease(10.8, 11.6, t) * (1 - ease(14.0, 14.8, t)), now.party))
        let up: V3 = [-0.35, 0.95, 0.35]
        put(.arm, move(left) * reach(down + ((now.party > 0.5 ? up : shove) - down) * raise) * grow([1, 1 + 0.35 * plot * push, 1]))
        let bat = now.attention * (1 - plot) * (0.72 + 0.28 * swing(now.time, 0.85) * pace)
        let swipe = normalize(now.focus - right), reachUp = simd_mix(down, simd_mix(swipe, [0.35, 0.95, 0.35], V3(repeating: now.party)), V3(repeating: max(bat, now.party)))
        put(.arm, move(right) * reach(reachUp))

        var tail = move(cat + [0.10, 0.06, -0.16]) * turnZ(-1.15) * turnX(0.2)
        for k in 0..<3 {
            tail = tail * turnZ(0.42 + swing(now.time, 2.6, -Double(k) * 0.16) * (0.22 + 0.25 * plot) * pace)
            put(.tail, tail * grow(1 - Float(k) * 0.08))
            tail = tail * move(0, 0.19, 0)
        }

        // A porszívó: járőrözik, 13,4-re a váza alá ér, elkapja, aztán az egér visszadobja.
        let under = V3(table.x - 0.32, 0, table.z - 0.02)
        let drive = path(t, under)
        put(.vacuum, move(drive.place) * turnY(drive.heading))
        let cheer = during(t, 13.6, 15.4) + during(t, 21.2, 23) + now.party
        let ride = drive.place + [0, 0.094 + abs(swing(now.time, 0.42)) * 0.035 * cheer * pace, 0]
        put(.mouse, move(ride) * turnY(drive.heading + (0 - drive.heading) * min(1, cheer)) * turnZ(swing(now.time, 0.7) * 0.12 * cheer))

        let rest = table + [0.0, tableTop, 0.0], edge = table + [-0.205, tableTop, 0]
        let onTop = drive.place + [0, 0.27, 0]
        var vase = move(rest)
        if t >= 11.9, t < 12.95 {
            let k = ease(11.9, 12.95, t)
            vase = move(rest + (edge - rest) * k) * turnZ(swing(now.time, 0.35) * 0.05 * k)
        } else if t >= 12.95, t < 13.5 {
            let k = (t - 12.95) / 0.55
            vase = move(arc(edge, under + [0, 0.27, 0], k * k * 0.5 + k * 0.5, lift: 0.05)) * turnZ(sin(k * .pi) * 0.9)
        } else if t >= 13.5, t < 20.6 {
            vase = move(onTop + [0, sin(min(1, (t - 13.5) / 0.5) * .pi) * 0.04, 0]) * turnZ(swing(now.time, 0.9) * 0.08)
        } else if t >= 20.6, t < 21.6 {
            let k = ease(20.6, 21.6, t)
            vase = move(arc(path(20.6, under).place + [0, 0.27, 0], rest, k, lift: 0.42)) * turnZ(-2 * .pi * k)
        } else if t >= 21.6, t < 22.6 {
            vase = move(rest) * turnZ(sin((t - 21.6) * 18) * 0.09 * (22.6 - t))
        }
        put(.vase, vase)

        // Kakukk: háromszor hajol ki, napszemüvegben.
        let c = loop(now.time, every: 18, delay: 4), out = during(c, 0, 4.6, soft: 0.35), nod = out * max(0, swing(Double(c), 1.4)) * 0.35
        put(.bird, move(clock + [0, 0.065, -0.03 + 0.20 * out]) * turnX(nod) * grow(0.9))
        put(.doors, move(clock + [-0.061, 0.085, 0.088]) * turnY(-2.1 * out))
        put(.doors, move(clock + [0.061, 0.085, 0.088]) * turnY(2.1 * out) * turnZ(.pi))
        put(.pendulum, move(clock + [0, -0.16, 0.03]) * turnZ(swing(now.time, 2) * 0.24))

        // A portré szeme a kezet követi; ha a macska rosszban sántikál, a vázát, és kilóg a nyelve.
        let watched = simd_mix(simd_mix([swing(now.time, 13), 1.2, 0], now.focus, V3(repeating: now.attention)), vaseSpot, V3(repeating: plot)) - portrait
        for side in [Float(-1), 1] {
            put(.portraitEye, move(portrait + [side * 0.047 + max(-0.010, min(0.010, watched.x * 0.006)), 0.088 + max(-0.010, min(0.008, watched.y * 0.008)), 0.078]) * grow([1, 1, 0.6]))
        }
        put(.tongue, move(portrait + [0.012, -0.045, 0.078]) * turnZ(swing(now.time, 0.6) * 0.12 * cheer) * grow([1, max(0.02, min(1, innocent + now.party)), 1]))
        return all
    }

    /// A porszívó útja: nagy kör a szőnyegen, a váza alatt megáll.
    private static func path(_ t: Float, _ under: V3) -> (place: V3, heading: Float) {
        // A kör 0…1 fázisa megáll 12,4 és 15,2, illetve 20 és 23 mp között.
        let k = 0.5 * ease(0, 12.4, t) + 0.35 * ease(15.2, 20, t) + 0.15 * ease(23, 30, t), a = (k - 0.5) * 2 * .pi
        // Az irány a pálya érintője, így megálláskor sem fordul el.
        return (under + [-0.62 + 0.62 * cos(a), 0, -0.75 + 0.75 * cos(a) + 0.55 * sin(a)], atan2(-0.62 * sin(a), 0.55 * cos(a) - 0.75 * sin(a)))
    }
}
