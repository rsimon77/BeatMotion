import BeatCore
import simd
import SolidKit

/// Régimódi játékbolt. Villanyvonat kerüli az elöl álló dobogót; a második kocsi malacperselye az alagútból sapkában jön ki, a következő körben anélkül.
/// A felhúzható kacsa ledönti a kockatornyot, a kockák visszaugrálnak; a békás meglepetésdoboz hátradönti a macit;
/// a nyuszi csak akkor dobol, amikor senki sem figyel.
enum ToyShop: Room {
    static let look = RoomLook(wall: Paint.linear(0x4E7F86), floor: Paint.linear(0x9C6838), lamp: [0, 2.72, -2.0], lampColor: [1, 0.76, 0.48],
                               lights: [.init(place: [-1.55, 2.05, -3.9], color: [1.0, 0.62, 0.30], reach: 2.4),
                                        .init(place: [1.55, 2.05, -3.9], color: [1.0, 0.62, 0.30], reach: 2.4),
                                        .init(place: [0, 1.0, -0.6], color: [0.22, 0.17, 0.12], reach: 3.0)])

    private enum Part: Int, CaseIterable {
        case room, loco, wagonRed, wagonBlue, wagonYellow, wagonGreen, axle, puff, piggy, cap
        case bearBody, bearFeet, bearHead, bearFace, bearArm, bearPad, bow, eyeWhite, pupil, lid
        case jackLid, crank, spring, frog, frogTongue
        case duckBody, duckHead, duckFoot, windKey, blockA, blockB, blockC, blockD
        case bunnyBody, bunnyHead, bunnyFace, bunnyEar, bunnyEarInner, bunnyArm, drumstick
        case horse, plane, propeller, kite, kiteTail, spinTop, springBase, ladybug, chick
    }

    // MARK: Hálók

    static func parts() -> [SolidPart] {
        Part.allCases.map { part in
            switch part {
            case .room: SolidPart(mesh: interior())
            case .loco: SolidPart(mesh: locomotive())
            case .wagonRed: SolidPart(mesh: wagon(0xC9362C))
            case .wagonBlue: SolidPart(mesh: wagon(0x2F66B8))
            case .wagonYellow: SolidPart(mesh: cargo())
            case .wagonGreen: SolidPart(mesh: caboose())
            case .axle: SolidPart(mesh: axle())
            case .puff: SolidPart(mesh: puff())
            case .piggy: SolidPart(mesh: piggy())
            case .cap: SolidPart(mesh: cap())
            case .bearBody: SolidPart(mesh: bearBody(), fur: 0.014)
            case .bearFeet: SolidPart(mesh: bearFeet())
            case .bearHead: SolidPart(mesh: bearHead(), fur: 0.012)
            case .bearFace: SolidPart(mesh: bearFace())
            case .bearArm: SolidPart(mesh: bearArm(), fur: 0.012)
            case .bearPad: SolidPart(mesh: bearPad())
            case .bow: SolidPart(mesh: bow())
            case .eyeWhite: SolidPart(mesh: eyeWhite())
            case .pupil: SolidPart(mesh: pupil())
            case .lid: SolidPart(mesh: eyeLid())
            case .jackLid: SolidPart(mesh: jackLid())
            case .crank: SolidPart(mesh: crank())
            case .spring: SolidPart(mesh: coil(0.075, turns: 7, Paint(0xD7DCE2, rough: 0.25, metal: 1)))
            case .frog: SolidPart(mesh: frog())
            case .frogTongue: SolidPart(mesh: frogTongue())
            case .duckBody: SolidPart(mesh: duckBody())
            case .duckHead: SolidPart(mesh: duckHead())
            case .duckFoot: SolidPart(mesh: duckFoot())
            case .windKey: SolidPart(mesh: windKey())
            case .blockA: SolidPart(mesh: block(0xD8402F, 0xFFE9B0, 0))
            case .blockB: SolidPart(mesh: block(0x2F7FC4, 0xFFFFFF, 1))
            case .blockC: SolidPart(mesh: block(0xF2B21F, 0x8A2F6A, 2))
            case .blockD: SolidPart(mesh: block(0x3C9A52, 0xFFE9B0, 0))
            case .bunnyBody: SolidPart(mesh: bunnyBody(), fur: 0.016)
            case .bunnyHead: SolidPart(mesh: bunnyHead(), fur: 0.012)
            case .bunnyFace: SolidPart(mesh: bunnyFace())
            case .bunnyEar: SolidPart(mesh: bunnyEar(), fur: 0.008)
            case .bunnyEarInner: SolidPart(mesh: bunnyEarInner())
            case .bunnyArm: SolidPart(mesh: bunnyArm(), fur: 0.012)
            case .drumstick: SolidPart(mesh: drumstick())
            case .horse: SolidPart(mesh: rockingHorse())
            case .plane: SolidPart(mesh: toyPlane())
            case .propeller: SolidPart(mesh: propeller())
            case .kite: SolidPart(mesh: kite())
            case .kiteTail: SolidPart(mesh: kiteBow())
            case .spinTop: SolidPart(mesh: spinTop())
            case .springBase: SolidPart(mesh: coil(0.035, turns: 6, Paint(0xF0C040, rough: 0.3, metal: 0.8)))
            case .ladybug: SolidPart(mesh: ladybug())
            case .chick: SolidPart(mesh: chick())
            }
        }
    }

    private static let brass = Paint(0xD3A84C, rough: 0.25, metal: 1), steel = Paint(0xB9C0C8, rough: 0.28, metal: 1)
    private static let black = Paint(0x17181C, rough: 0.35), ink = Paint(0x07070A, rough: 0.05), white = Paint(0xFBF8F0, rough: 0.25)
    private static let bearFur = Paint(0xB4713A, rough: 0.95, pattern: .fur, scale: 0), bearPale = Paint(0xF0CF9C, rough: 0.95, pattern: .fur, scale: 0)
    private static let bunnyFur = Paint(0xD9C6CE, rough: 0.95, pattern: .fur, scale: 0), bunnyPale = Paint(0xFFF6F0, rough: 0.95, pattern: .fur, scale: 0)

    private static func mesh(_ build: (inout SolidMesh) -> Void) -> SolidMesh {
        var m = SolidMesh()
        build(&m)
        return m
    }

    /// Ötágú csillag az x–y síkban; háromszög-slabekből, mert a `slab` csak domború alakot tud.
    private static func star(_ m: inout SolidMesh, _ c: V3, _ r: Float, depth: Float, _ paint: Paint) {
        let p = (0..<10).map { k -> SIMD2<Float> in
            let a = Float(k) * .pi / 5 + .pi / 2, l = k % 2 == 0 ? r : r * 0.45
            return [c.x + cos(a) * l, c.y + sin(a) * l]
        }
        for k in stride(from: 0, to: 10, by: 2) { m.slab([[c.x, c.y], p[(k + 9) % 10], p[k], p[k + 1]], z: c.z, depth: depth, paint) }
    }

    // MARK: A vonat

    /// Előre, +z felé néz; a sínfej a helyi y = 0.
    private static func locomotive() -> SolidMesh {
        mesh { m in
            let red = Paint(0xC22D24, rough: 0.18), green = Paint(0x1F6B48, rough: 0.2)
            m.box([0, 0.075, 0], [0.13, 0.030, 0.25], black, round: 0.008)
            var boiler = SolidMesh()
            boiler.cylinder([0, 0, 0], radius: 0.056, height: 0.15, green, round: 0.012)
            m.add(boiler, at: move(0, 0.145, -0.02) * turnX(.pi / 2))
            for z in [Float(0.0), 0.07] { m.ring([0, 0.145, z], normal: [0, 0, 1], radius: 0.057, thickness: 0.005, brass) }
            m.ball([0, 0.145, 0.128], [0.044, 0.044, 0.016], black)
            m.ball([0, 0.145, 0.145], 0.011, brass)
            m.lathe([0, 0.19, 0.08], [[0, 0], [0.022, 0], [0.018, 0.05], [0.034, 0.082], [0.026, 0.09], [0, 0.085]], black)
            m.ball([0, 0.198, 0.012], [0.026, 0.030, 0.026], brass)
            // Vezetőfülke ablakkal.
            m.box([0, 0.175, -0.085], [0.135, 0.17, 0.085], red, round: 0.014)
            m.box([0, 0.275, -0.085], [0.165, 0.022, 0.12], black, round: 0.010)
            for s in [Float(-1), 1] {
                m.box([s * 0.068, 0.20, -0.085], [0.006, 0.065, 0.05], Paint(0xFFE7A8, rough: 0.2, glow: 0.45), round: 0.002)
                m.box([s * 0.069, 0.125, -0.085], [0.006, 0.012, 0.07], brass, round: 0.002)
                m.box([s * 0.069, 0.06, 0.02], [0.008, 0.012, 0.15], steel, round: 0.003)
                m.box([s * 0.033, 0.215, -0.040], [0.038, 0.050, 0.006], Paint(0xFFE7A8, rough: 0.2, glow: 0.45), round: 0.002)
            }
            for k in -3...3 { m.rod([Float(k) * 0.019, 0.075, 0.13], [Float(k) * 0.024, 0.018, 0.165], 0.004, brass) }
            m.rod([-0.075, 0.018, 0.165], [0.075, 0.018, 0.165], 0.005, brass)
            m.ball([0, 0.21, 0.125], 0.018, Paint(0xFFF2BE, rough: 0.1, glow: 1.4))
        }
    }

    private static func wagonBase(_ m: inout SolidMesh) {
        m.box([0, 0.075, 0], [0.135, 0.026, 0.20], black, round: 0.006)
        for z in [Float(-0.115), 0.115] { m.rod([0, 0.075, z * 0.8], [0, 0.075, z], 0.009, brass) }
    }

    private static func wagon(_ hex: UInt32) -> SolidMesh {
        mesh { m in
            wagonBase(&m)
            let paint = Paint(hex, rough: 0.18)
            m.box([0, 0.095, 0], [0.14, 0.018, 0.19], paint, round: 0.004)
            for s in [Float(-1), 1] {
                m.box([s * 0.066, 0.130, 0], [0.016, 0.072, 0.19], paint, round: 0.006)
                m.box([0, 0.130, s * 0.088], [0.14, 0.072, 0.016], paint, round: 0.006)
                m.box([s * 0.0675, 0.170, 0], [0.020, 0.012, 0.20], brass, round: 0.004)
                m.box([0, 0.170, s * 0.090], [0.150, 0.012, 0.020], brass, round: 0.004)
                star(&m, [0, 0.128, s * 0.0975], 0.026, depth: 0.004, Paint(0xFFD447, rough: 0.3))
                for z in [Float(-0.045), 0.045] { m.ball([s * 0.074, 0.128, z], [0.004, 0.018, 0.018], Paint(0xFFD447, rough: 0.3), rows: 8, columns: 12) }
            }
        }
    }

    private static func cargo() -> SolidMesh {
        var m = wagon(0xE9A81E)
        for (i, (x, y, z)) in [(Float(-0.025), Float(0.135), Float(-0.04)), (0.026, 0.135, 0.035), (-0.005, 0.195, 0.0)].enumerated() {
            var cube = SolidMesh()
            cube.box(.zero, [0.062, 0.062, 0.062], Paint([0x3C9A52, 0x2F7FC4, 0xD8402F][i], rough: 0.3, pattern: .wood), round: 0.008)
            cube.ball([0, 0, 0.032], [0.017, 0.017, 0.004], white, rows: 8, columns: 12)
            m.add(cube, at: move(x, y, z) * turnY(Float(i) * 0.5 - 0.3))
        }
        return m
    }

    private static func caboose() -> SolidMesh {
        mesh { m in
            wagonBase(&m)
            m.box([0, 0.145, 0], [0.13, 0.115, 0.17], Paint(0x2E8A55, rough: 0.2), round: 0.012)
            m.box([0, 0.215, 0], [0.155, 0.026, 0.20], Paint(0xB5332A, rough: 0.3), round: 0.012)
            m.box([0, 0.238, 0], [0.07, 0.026, 0.09], Paint(0xB5332A, rough: 0.3), round: 0.010)
            for s in [Float(-1), 1] {
                for z in [Float(-0.042), 0.042] { m.box([s * 0.066, 0.158, z], [0.006, 0.048, 0.040], Paint(0xFFE7A8, rough: 0.2, glow: 0.6), round: 0.002) }
                m.box([0, 0.150, s * 0.086], [0.050, 0.060, 0.006], Paint(0xFFE7A8, rough: 0.2, glow: 0.6), round: 0.002)
            }
            m.ball([0, 0.13, -0.095], 0.014, Paint(0xFF4A36, rough: 0.2, glow: 0.9))
        }
    }

    private static func axle() -> SolidMesh {
        mesh { m in
            m.rod([-0.07, 0, 0], [0.07, 0, 0], 0.006, steel)
            for s in [Float(-1), 1] {
                var tyre = SolidMesh()
                tyre.lathe(.zero, [[0.022, -0.007], [0.036, -0.007], [0.038, 0], [0.036, 0.007], [0.022, 0.007], [0.022, -0.007]], black, columns: 20)
                m.add(tyre, at: move(s * 0.062, 0, 0) * turnZ(.pi / 2))
                m.ball([s * 0.062, 0, 0], [0.008, 0.012, 0.012], brass, rows: 6, columns: 8)
                for k in 0..<3 {
                    let a = Float(k) * .pi / 3
                    m.rod([s * 0.062, -cos(a) * 0.028, -sin(a) * 0.028], [s * 0.062, cos(a) * 0.028, sin(a) * 0.028], 0.0036, Paint(0xD23A2E, rough: 0.3))
                }
            }
        }
    }

    private static func puff() -> SolidMesh {
        let smoke = Paint(0xD9DCE4, rough: 1, glow: 0.06)
        return mesh { m in
            m.blob([.ball([0, 0, 0], 0.045, smoke), .ball([0.035, 0.012, 0], 0.032, smoke), .ball([-0.034, 0.006, 0.008], 0.030, smoke),
                    .ball([0.006, 0.038, -0.006], 0.032, smoke), .ball([-0.008, -0.020, 0.028], 0.028, smoke)], blend: 0.012, cell: 0.014)
        }
    }

    /// A persely: az origó az ülőhelye, a pofája +z felé.
    private static func piggy() -> SolidMesh {
        let pink = Paint(0xF59AA8, rough: 0.12), dark = Paint(0xB9566A, rough: 0.3)
        return mesh { m in
            m.blob([.ball([0, 0.055, -0.01], 0.064, stretch: [1, 0.95, 1.05], pink), .ball([0, 0.125, 0.015], 0.055, pink),
                    .limb([-0.030, 0.165, 0.010], [-0.055, 0.200, 0.012], 0.020, 0.005, pink), .limb([0.030, 0.165, 0.010], [0.055, 0.200, 0.012], 0.020, 0.005, pink)],
                   blend: 0.02, cell: 0.007)
            m.ball([0, 0.113, 0.068], [0.029, 0.022, 0.016], Paint(0xEE7F93, rough: 0.2))
            for s in [Float(-1), 1] {
                m.ball([s * 0.011, 0.113, 0.0835], [0.005, 0.009, 0.003], dark, rows: 8, columns: 10)
                m.ball([s * 0.024, 0.146, 0.060], [0.014, 0.016, 0.008], white)
                m.ball([s * 0.022, 0.146, 0.068], [0.0075, 0.0095, 0.004], ink)
                m.ball([s * 0.043, 0.118, 0.052], [0.010, 0.008, 0.004], Paint(0xF2647F, rough: 0.5))
            }
            m.box([0, 0.178, -0.012], [0.040, 0.004, 0.010], black, round: 0.001)
        }
    }

    private static func cap() -> SolidMesh {
        mesh { m in
            let wool = Paint(0x2F9D5A, rough: 0.95, pattern: .weave)
            m.lathe([0, 0, 0], [[0.050, 0], [0.047, 0.022], [0.035, 0.050], [0.014, 0.072], [0, 0.078]], wool)
            m.ring([0, 0.006, 0], radius: 0.050, thickness: 0.011, Paint(0xF4F0E4, rough: 0.95, pattern: .weave))
            m.ball([0, 0.088, 0], 0.022, Paint(0xFF5A3C, rough: 0.95, pattern: .weave))
        }
    }

    // MARK: A maci

    private static func bearBody() -> SolidMesh {
        mesh { m in
            m.blob([
                .ball([0, 0.17, 0], 0.145, stretch: [1, 1.12, 0.92], bearFur), .ball([0, 0.15, 0.075], 0.092, stretch: [0.95, 1.15, 0.8], bearPale),
                .ball([0, 0.30, 0], 0.095, bearFur),
                .limb([-0.085, 0.07, 0.03], [-0.165, 0.068, 0.235], 0.072, 0.066, bearFur), .limb([0.085, 0.07, 0.03], [0.165, 0.068, 0.235], 0.072, 0.066, bearFur),
            ], blend: 0.035, cell: 0.0205)
        }
    }

    /// Talppárnák, a test koordinátáiban.
    private static func bearFeet() -> SolidMesh {
        mesh { m in
            for s in [Float(-1), 1] {
                let foot: V3 = [s * 0.176, 0.070, 0.306]
                m.ball(foot, [0.048, 0.055, 0.016], Paint(0xF2D3A6, rough: 0.9, pattern: .weave))
                for k in -1...1 { m.ball(foot + [Float(k) * 0.026, 0.040 - Float(abs(k)) * 0.008, 0.010], [0.012, 0.012, 0.008], Paint(0x8A4E28, rough: 0.7), rows: 8, columns: 10) }
                m.ball(foot + [0, -0.008, 0.014], [0.026, 0.022, 0.008], Paint(0x8A4E28, rough: 0.7), rows: 10, columns: 14)
            }
        }
    }

    /// Az origó a nyaknál van.
    private static func bearHead() -> SolidMesh {
        mesh { m in
            m.blob([
                .ball([0, 0.115, 0], 0.145, stretch: [1.10, 0.98, 0.95], bearFur),
                .ball([-0.125, 0.235, -0.01], 0.058, stretch: [1, 1, 0.7], bearFur), .ball([0.125, 0.235, -0.01], 0.058, stretch: [1, 1, 0.7], bearFur),
            ], blend: 0.030, cell: 0.0155)
        }
    }

    private static func bearFace() -> SolidMesh {
        mesh { m in
            m.ball([0, 0.072, 0.135], [0.072, 0.054, 0.048], Paint(0xF3D6A8, rough: 0.9, pattern: .weave))
            m.ball([0, 0.100, 0.181], [0.030, 0.021, 0.018], Paint(0x2A150E, rough: 0.12))
            let lip = Paint(0x4A2416, rough: 0.6)
            m.rod([0, 0.085, 0.183], [0, 0.062, 0.184], 0.0035, lip)
            m.tube([[-0.034, 0.062, 0.174], [-0.016, 0.047, 0.180], [0, 0.060, 0.184], [0.016, 0.047, 0.180], [0.034, 0.062, 0.174]], [0.0038], lip, sides: 7)
            for s in [Float(-1), 1] {
                m.ball([s * 0.132, 0.238, 0.040], [0.030, 0.032, 0.010], Paint(0xF0BC8C, rough: 0.9, pattern: .weave))
                // Szemöldök.
                m.tube([[s * 0.030, 0.205, 0.147], [s * 0.060, 0.215, 0.146], [s * 0.088, 0.204, 0.134]], [0.0055], Paint(0x5A2E14, rough: 0.8), sides: 7)
            }
        }
    }

    private static func bearArm() -> SolidMesh {
        mesh { m in
            m.blob([.limb(.zero, [0, -0.17, 0], 0.054, 0.046, bearFur), .ball([0, -0.19, 0], 0.050, bearFur)], blend: 0.025, cell: 0.0155)
        }
    }

    private static func bearPad() -> SolidMesh {
        mesh { $0.ball([0, -0.205, 0.050], [0.028, 0.032, 0.012], Paint(0xF2D3A6, rough: 0.9, pattern: .weave)) }
    }

    private static func bow() -> SolidMesh {
        mesh { m in
            let silk = Paint(0xD8243C, rough: 0.35, pattern: .dots, scale: 0.028)
            for s in [Float(-1), 1] {
                m.blob([.limb([s * 0.012, 0, 0], [s * 0.085, 0.008, -0.004], 0.014, 0.040, silk)], blend: 0.01, cell: 0.006)
                m.tube([[s * 0.008, -0.012, 0.004], [s * 0.030, -0.055, 0.016], [s * 0.052, -0.095, 0.012]], [0.012, 0.017], silk, sides: 8)
            }
            m.ball([0, 0, 0.012], [0.024, 0.026, 0.020], Paint(0xB31830, rough: 0.35))
        }
    }

    private static func eyeWhite() -> SolidMesh { mesh { $0.ball(.zero, [0.032, 0.035, 0.020], white) } }

    private static func pupil() -> SolidMesh {
        mesh { m in
            m.ball(.zero, [0.019, 0.022, 0.008], Paint(0x24120A, rough: 0.05))
            m.ball([0.006, 0.008, 0.007], 0.0055, Paint(0xFFFFFF, rough: 0.1, glow: 0.7))
        }
    }

    /// Szemhéj: pisloginál a szem elé nő.
    private static func eyeLid() -> SolidMesh { mesh { $0.ball(.zero, [0.036, 0.039, 0.022], Paint(0xA86530, rough: 0.9, pattern: .weave)) } }

    // MARK: A békás doboz

    private static let boxSize: Float = 0.28

    private static func jackBox(_ m: inout SolidMesh, at p: V3) {
        let tin = Paint(0x6B3FA8, rough: 0.22), edge = brass, w = boxSize
        m.box(p + [0, w / 2, 0], [w, w, w], tin, round: 0.016)
        for s in [Float(-1), 1] {
            for t in [Float(-1), 1] {
                m.box(p + [s * w / 2, w / 2, t * w / 2], [0.022, w + 0.006, 0.022], edge, round: 0.008)
            }
        }
        for y in [Float(0.008), w - 0.008] { m.box(p + [0, y, w / 2], [w, 0.020, 0.016], edge, round: 0.006) }
        star(&m, p + [0, w / 2, w / 2 + 0.004], 0.075, depth: 0.008, Paint(0xFFD23C, rough: 0.3))
        for s in [Float(-1), 1] {
            for t in [Float(-1), 1] { m.ball(p + [s * 0.085, w / 2 + t * 0.080, w / 2 + 0.002], [0.016, 0.016, 0.005], Paint(0x4FD0C8, rough: 0.25), rows: 8, columns: 12) }
        }
        m.box(p + [0, w + 0.002, 0], [w - 0.05, 0.006, w - 0.05], Paint(0x1A0E26, rough: 0.9), round: 0.002)
    }

    /// A fedél a hátsó élén forog; az origó a zsanér.
    private static func jackLid() -> SolidMesh {
        mesh { m in
            let w = boxSize
            m.box([0, 0.016, w / 2], [w + 0.015, 0.030, w + 0.015], Paint(0x8A52C8, rough: 0.22), round: 0.010)
            m.box([0, 0.016, w + 0.008], [w + 0.02, 0.020, 0.012], brass, round: 0.004)
            m.ball([0, 0.040, w / 2], 0.024, brass)
        }
    }

    private static func crank() -> SolidMesh {
        mesh { m in
            m.rod(.zero, [0.035, 0, 0], 0.010, steel)
            m.rod([0.035, 0, 0], [0.035, -0.070, 0], 0.009, steel)
            m.rod([0.035, -0.070, 0], [0.075, -0.070, 0], 0.008, steel)
            m.ball([0.080, -0.070, 0], 0.022, Paint(0xE0392C, rough: 0.15))
        }
    }

    /// Egységnyi magas rugó; y irányban nyújtva nyílik.
    private static func coil(_ r: Float, turns: Int, _ paint: Paint) -> SolidMesh {
        mesh { m in
            let steps = turns * 10
            m.tube((0...steps).map { k -> V3 in
                let a = Float(k) / 10 * 2 * .pi
                return [cos(a) * r, Float(k) / Float(steps), sin(a) * r]
            }, [r * 0.12], paint, sides: 7, smooth: 2)
        }
    }

    /// Békafej gallérral; az origó a rugó teteje.
    private static func frog() -> SolidMesh {
        let green = Paint(0x6CC23C, rough: 0.28), pale = Paint(0xE8F0A0, rough: 0.4)
        return mesh { m in
            for k in 0..<10 {
                let a = Float(k) / 10 * 2 * .pi
                m.ball([cos(a) * 0.080, 0.015, sin(a) * 0.080], [0.044, 0.014, 0.044], Paint(k % 2 == 0 ? 0xFF7A30 : 0xFFD23C, rough: 0.6), rows: 8, columns: 12)
            }
            m.blob([.ball([0, 0.10, 0], 0.105, stretch: [1.22, 0.85, 1], green), .ball([0, 0.070, 0.045], 0.078, stretch: [1.35, 0.7, 0.8], pale),
                    .ball([-0.065, 0.185, 0.030], 0.048, green), .ball([0.065, 0.185, 0.030], 0.048, green)], blend: 0.025, cell: 0.010)
            for s in [Float(-1), 1] {
                m.ball([s * 0.065, 0.195, 0.066], [0.036, 0.038, 0.022], white)
                m.ball([s * 0.022, 0.128, 0.104], [0.006, 0.005, 0.004], Paint(0x2C5C18, rough: 0.4), rows: 8, columns: 10)
                m.ball([s * 0.098, 0.092, 0.078], [0.022, 0.015, 0.008], Paint(0xF2788A, rough: 0.5))
            }
            m.tube([[-0.092, 0.098, 0.090], [-0.050, 0.068, 0.110], [0, 0.058, 0.112], [0.050, 0.068, 0.110], [0.092, 0.098, 0.090]], [0.0065], Paint(0x7A1F2E, rough: 0.4), sides: 8)
        }
    }

    private static func frogTongue() -> SolidMesh {
        mesh { $0.tube([[0, 0, 0], [0, -0.030, 0.030], [0.006, -0.075, 0.036]], [0.022, 0.028], Paint(0xF0486A, rough: 0.35), sides: 10) }
    }

    // MARK: A kacsa és a kockák

    private static let duckYellow = Paint(0xFFCB1F, rough: 0.16), orange = Paint(0xFF7A1A, rough: 0.2)

    /// +z felé néző felhúzható bádogkacsa; az origó a talpa alatt.
    private static func duckBody() -> SolidMesh {
        mesh { m in
            m.blob([.ball([0, 0.095, -0.005], 0.070, stretch: [0.95, 0.88, 1.2], duckYellow), .limb([0, 0.10, -0.06], [0, 0.155, -0.11], 0.038, 0.008, duckYellow),
                    .ball([0, 0.125, 0.04], 0.045, duckYellow)], blend: 0.025, cell: 0.0075)
            for s in [Float(-1), 1] { m.ball([s * 0.066, 0.102, -0.015], [0.014, 0.034, 0.055], Paint(0xF2A50F, rough: 0.2)) }
            m.ring([0, 0.150, 0.042], normal: [0, 1, 0.2], radius: 0.040, thickness: 0.008, Paint(0x2F66B8, rough: 0.25))
        }
    }

    private static func duckHead() -> SolidMesh {
        mesh { m in
            m.blob([.ball([0, 0.040, 0], 0.056, duckYellow), .limb([0, 0.07, -0.02], [0.004, 0.115, -0.035], 0.012, 0.003, duckYellow)], blend: 0.015, cell: 0.006)
            m.ball([0, 0.028, 0.064], [0.036, 0.012, 0.034], orange)
            m.ball([0, 0.012, 0.055], [0.026, 0.009, 0.026], Paint(0xE5600F, rough: 0.25))
            for s in [Float(-1), 1] {
                m.ball([s * 0.026, 0.060, 0.046], [0.018, 0.021, 0.010], white)
                m.ball([s * 0.024, 0.061, 0.056], [0.009, 0.012, 0.005], ink)
                m.ball([s * 0.0215, 0.066, 0.060], 0.0032, Paint(0xFFFFFF, rough: 0.1, glow: 0.7))
            }
        }
    }

    private static func duckFoot() -> SolidMesh {
        mesh { m in
            m.ball([0, 0.010, 0.025], [0.032, 0.010, 0.044], orange)
            m.rod([0, 0.01, 0], [0, 0.05, 0], 0.008, orange)
        }
    }

    private static func windKey() -> SolidMesh {
        mesh { m in
            m.rod(.zero, [0, 0.055, 0], 0.007, brass)
            for s in [Float(-1), 1] { m.ring([s * 0.026, 0.070, 0], normal: [0, 0, 1], radius: 0.020, thickness: 0.008, brass) }
        }
    }

    private static let cube: Float = 0.118

    private static func block(_ hex: UInt32, _ mark: UInt32, _ shape: Int) -> SolidMesh {
        mesh { m in
            let h = cube / 2
            m.box(.zero, [cube, cube, cube], Paint(hex, rough: 0.3, pattern: .wood), round: 0.012)
            let paint = Paint(mark, rough: 0.35)
            var face = SolidMesh()
            face.box([0, 0, h + 0.001], [cube * 0.74, cube * 0.74, 0.003], Paint(0xF7EBD0, rough: 0.5), round: 0.001)
            switch shape {
            case 0: star(&face, [0, 0, h + 0.005], 0.036, depth: 0.005, Paint(hex, rough: 0.3))
            case 1: face.ball([0, 0, h + 0.003], [0.030, 0.030, 0.007], Paint(hex, rough: 0.3))
            default: face.slab([[-0.033, -0.026], [0.033, -0.026], [0, 0.034]], z: h + 0.005, depth: 0.005, Paint(hex, rough: 0.3))
            }
            m.add(face)
            for a in [Float.pi / 2, -.pi / 2] { m.add(face, at: turnY(a)) }
            m.ball([0, h + 0.001, 0], [0.028, 0.004, 0.028], paint)
        }
    }

    // MARK: A nyuszi

    private static func bunnyBody() -> SolidMesh {
        mesh { m in
            m.blob([.ball([0, 0.115, -0.01], 0.105, stretch: [1, 1.12, 0.95], bunnyFur), .ball([0, 0.11, 0.055], 0.066, stretch: [0.95, 1.2, 0.8], bunnyPale),
                    .ball([-0.085, 0.045, 0.06], 0.045, stretch: [1, 0.85, 1.7], bunnyFur), .ball([0.085, 0.045, 0.06], 0.045, stretch: [1, 0.85, 1.7], bunnyFur),
                    .ball([0.02, 0.07, -0.12], 0.045, bunnyPale)], blend: 0.03, cell: 0.0175)
            for s in [Float(-1), 1] { m.ball([s * 0.085, 0.045, 0.148], [0.026, 0.024, 0.010], Paint(0xF29CB0, rough: 0.8)) }
        }
    }

    private static func bunnyHead() -> SolidMesh {
        mesh { m in
            m.blob([.ball([0, 0.085, 0], 0.100, stretch: [1.08, 0.95, 0.95], bunnyFur), .ball([-0.035, 0.052, 0.072], 0.040, bunnyPale),
                    .ball([0.035, 0.052, 0.072], 0.040, bunnyPale)], blend: 0.025, cell: 0.0137)
        }
    }

    private static func bunnyFace() -> SolidMesh {
        mesh { m in
            m.ball([0, 0.074, 0.127], [0.018, 0.012, 0.010], Paint(0xE8607E, rough: 0.3))
            let lip = Paint(0x7A3A48, rough: 0.6)
            m.tube([[-0.030, 0.042, 0.125], [-0.012, 0.033, 0.130], [0, 0.052, 0.128], [0.012, 0.033, 0.130], [0.030, 0.042, 0.125]], [0.0032], lip, sides: 7)
            for s in [Float(-1), 1] {
                m.box([s * 0.0085, 0.018, 0.122], [0.015, 0.030, 0.006], white, round: 0.002)
                for k in 0..<3 {
                    let y = Float(k) * 0.011 + 0.045
                    m.tube([[s * 0.045, y, 0.115], [s * 0.11, y + Float(k - 1) * 0.008, 0.118], [s * 0.165, y + Float(k - 1) * 0.018 - 0.008, 0.095]], [0.0014, 0.0005], white, sides: 5)
                }
            }
        }
    }

    /// Fül, az origó a tövénél.
    private static func bunnyEar() -> SolidMesh {
        mesh { m in
            m.blob([.limb([0, 0.01, 0], [0, 0.17, -0.005], 0.026, 0.038, bunnyFur), .ball([0, 0.175, -0.005], 0.035, stretch: [1, 1.2, 0.7], bunnyFur)],
                   blend: 0.02, cell: 0.012)
        }
    }

    private static func bunnyEarInner() -> SolidMesh {
        mesh { $0.blob([.limb([0, 0.045, 0.034], [0, 0.160, 0.032], 0.012, 0.022, Paint(0xF29CB0, rough: 0.8))], blend: 0.01, cell: 0.008) }
    }

    private static func bunnyArm() -> SolidMesh {
        mesh { $0.blob([.limb(.zero, [0, -0.105, 0], 0.033, 0.028, bunnyFur), .ball([0, -0.125, 0], 0.033, bunnyPale)], blend: 0.015, cell: 0.012) }
    }

    private static func drumstick() -> SolidMesh {
        mesh { m in
            m.rod(.zero, [0, 0, 0.13], 0.007, Paint(0xE0B478, rough: 0.35, pattern: .wood))
            m.ball([0, 0, 0.14], 0.017, Paint(0xD8342C, rough: 0.2))
        }
    }

    private static func drum(_ m: inout SolidMesh, at p: V3, r: Float, h: Float, _ hex: UInt32) {
        m.cylinder(p + [0, 0.008, 0], radius: r, height: h, Paint(hex, rough: 0.2))
        for y in [Float(0.010), h + 0.006] { m.hoop(p + [0, y, 0], radius: r + 0.002, thickness: 0.010, brass) }
        m.cylinder(p + [0, h + 0.008, 0], radius: r - 0.008, height: 0.004, Paint(0xF6EAD0, rough: 0.7), round: 0.001)
        for k in 0..<12 {
            let a = Float(k) / 12 * 2 * .pi, b = a + .pi / 12
            m.tube([p + [cos(a) * (r + 0.004), 0.012, sin(a) * (r + 0.004)], p + [cos(b) * (r + 0.004), h + 0.006, sin(b) * (r + 0.004)]], [0.0035], white, sides: 5, smooth: 1)
        }
    }

    // MARK: Hintaló, repülő, sárkány, csigák

    /// Oldalnézetben, −x felé néz; az origó a talpak alja.
    private static func rockingHorse() -> SolidMesh {
        let coat = Paint(0xF0E6D4, rough: 0.2, pattern: .marble), mane = Paint(0x7A3A1C, rough: 0.5), wood = Paint(0xC0392B, rough: 0.2)
        return mesh { m in
            m.blob([.limb([-0.14, 0.40, 0], [0.16, 0.40, 0], 0.105, 0.11, coat), .limb([-0.16, 0.43, 0], [-0.265, 0.62, 0], 0.075, 0.052, coat),
                    .limb([-0.27, 0.64, 0], [-0.40, 0.56, 0], 0.070, 0.042, coat), .limb([-0.255, 0.69, 0.04], [-0.245, 0.77, 0.055], 0.022, 0.004, coat),
                    .limb([-0.255, 0.69, -0.04], [-0.245, 0.77, -0.055], 0.022, 0.004, coat)], blend: 0.035, cell: 0.013)
            for s in [Float(-1), 1] {
                m.ball([-0.30, 0.655, s * 0.062], [0.022, 0.026, 0.010], white)
                m.ball([-0.305, 0.655, s * 0.072], [0.012, 0.015, 0.005], ink)
                m.ball([-0.423, 0.565, s * 0.022], [0.008, 0.008, 0.006], Paint(0x6A3A30, rough: 0.5), rows: 8, columns: 10)
                for x in [Float(-0.13), 0.15] {
                    m.tube([[x, 0.36, s * 0.065], [x * 1.45, 0.20, s * 0.09], [x * 1.75, 0.065, s * 0.11]], [0.042, 0.027], coat, sides: 12)
                    m.ball([x * 1.75, 0.065, s * 0.11], [0.034, 0.030, 0.030], mane)
                }
                let arc: [V3] = (-5...5).map { k in
                    let a = Float(k) * 0.13
                    return [sin(a) * 0.72, 0.026 + (1 - cos(a)) * 0.55, s * 0.11]
                }
                m.tube(arc, [0.026], wood, sides: 10, smooth: 3)
                m.rod([-0.30, 0.43, s * 0.10], [-0.30, 0.55, s * 0.085], 0.006, brass)
                m.ring([-0.34, 0.57, s * 0.055], normal: [0, 0, 1], radius: 0.022, thickness: 0.005, brass)
            }
            for x in [Float(-0.22), 0.26] { m.rod([x, 0.050, -0.11], [x, 0.050, 0.11], 0.015, wood) }
            for k in 0..<9 {
                let a = Float(k) / 8
                m.tube([[-0.255 + a * 0.12, 0.72 - a * 0.22, 0], [-0.19 + a * 0.13, 0.715 - a * 0.22, 0.02], [-0.155 + a * 0.13, 0.66 - a * 0.22, 0.055]], [0.022, 0.006], mane, sides: 8)
            }
            m.tube([[0.25, 0.45, 0], [0.36, 0.44, 0], [0.40, 0.30, 0.02], [0.38, 0.18, 0.03]], [0.035, 0.05, 0.012], mane, sides: 10)
            m.box([0.02, 0.515, 0], [0.17, 0.035, 0.19], Paint(0x2F66B8, rough: 0.5, pattern: .weave), round: 0.015)
            m.ring([0.02, 0.41, 0], normal: [1, 0, 0], radius: 0.110, thickness: 0.010, wood)
        }
    }

    private static func toyPlane() -> SolidMesh {
        let red = Paint(0xE04030, rough: 0.2), cream = Paint(0xF8E7B4, rough: 0.25)
        return mesh { m in
            m.blob([.limb([0, 0, 0.11], [0, 0.015, -0.14], 0.058, 0.022, red), .ball([0, 0.0, 0.10], 0.060, red)], blend: 0.02, cell: 0.008)
            m.box([0, -0.01, 0.045], [0.46, 0.016, 0.095], cream, round: 0.008)
            m.box([0, 0.095, 0.045], [0.42, 0.016, 0.085], cream, round: 0.008)
            for s in [Float(-1), 1] {
                m.rod([s * 0.13, -0.01, 0.045], [s * 0.12, 0.095, 0.045], 0.006, brass)
                m.ball([s * 0.175, 0.108, 0.045], [0.028, 0.004, 0.028], Paint(0x2F66B8, rough: 0.3))
                m.ring([s * 0.06, -0.085, 0.06], normal: [1, 0, 0], radius: 0.022, thickness: 0.010, black)
                m.rod([s * 0.03, -0.03, 0.06], [s * 0.06, -0.085, 0.06], 0.005, steel)
            }
            m.box([0, 0.02, -0.135], [0.16, 0.012, 0.050], cream, round: 0.005)
            m.box([0, 0.065, -0.14], [0.012, 0.085, 0.048], Paint(0x2F66B8, rough: 0.25), round: 0.005)
            m.ball([0, 0.055, -0.005], [0.034, 0.028, 0.040], Paint(0xA8E4F4, rough: 0.05, metal: 0.4))
        }
    }

    private static func propeller() -> SolidMesh {
        mesh { m in
            for s in [Float(-1), 1] { m.ball([0, s * 0.052, 0], [0.016, 0.052, 0.005], Paint(0xC9984E, rough: 0.3, pattern: .wood)) }
            m.ball([0, 0, 0.008], 0.017, brass)
        }
    }

    private static func kite() -> SolidMesh {
        mesh { m in
            let top: SIMD2<Float> = [0, 0.20], bottom: SIMD2<Float> = [0, -0.26], left: SIMD2<Float> = [-0.17, 0.04], right: SIMD2<Float> = [0.17, 0.04], mid: SIMD2<Float> = [0, 0.04]
            m.slab([mid, top, left], z: 0, depth: 0.006, Paint(0xE8452F, rough: 0.7, pattern: .weave))
            m.slab([mid, right, top], z: 0, depth: 0.006, Paint(0xF7C531, rough: 0.7, pattern: .weave))
            m.slab([mid, left, bottom], z: 0, depth: 0.006, Paint(0x2F9ED0, rough: 0.7, pattern: .weave))
            m.slab([mid, bottom, right], z: 0, depth: 0.006, Paint(0x4DAE55, rough: 0.7, pattern: .weave))
            let stick = Paint(0x9A6A38, rough: 0.6)
            m.rod([0, 0.20, 0.006], [0, -0.26, 0.006], 0.005, stick)
            m.rod([-0.17, 0.04, 0.006], [0.17, 0.04, 0.006], 0.005, stick)
        }
    }

    private static func kiteBow() -> SolidMesh {
        mesh { m in
            for s in [Float(-1), 1] { m.slab([[0, 0], [s * 0.040, -s * 0.022], [s * 0.040, s * 0.022]], z: 0, depth: 0.008, Paint(0xF26A9A, rough: 0.6)) }
            m.rod([0, 0, 0], [-0.055, 0.085, 0], 0.0025, white)
        }
    }

    private static func spinTop() -> SolidMesh {
        mesh { m in
            m.lathe(.zero, [[0, 0], [0.012, 0.012], [0.07, 0.055], [0.095, 0.085], [0.085, 0.105], [0.045, 0.125], [0.014, 0.135], [0.014, 0.175], [0, 0.18]], Paint(0x2FA6B8, rough: 0.12))
            m.ring([0, 0.088, 0], radius: 0.095, thickness: 0.007, Paint(0xF7C531, rough: 0.2))
            for k in 0..<6 {
                let a = Float(k) / 6 * 2 * .pi
                m.ball([cos(a) * 0.069, 0.114, sin(a) * 0.069], V3(repeating: 0.016), Paint(k % 2 == 0 ? 0xE8452F : 0xFFFFFF, rough: 0.2), rows: 8, columns: 10)
            }
            m.ball([0, 0.182, 0], 0.020, Paint(0xE8452F, rough: 0.2))
        }
    }

    private static func ladybug() -> SolidMesh {
        mesh { m in
            m.ball([0, 0.035, 0], [0.068, 0.055, 0.062], Paint(0xDF2F24, rough: 0.1))
            m.ball([0, 0.030, 0.052], 0.034, black)
            for s in [Float(-1), 1] {
                m.ball([s * 0.015, 0.042, 0.083], V3(repeating: 0.011), white, rows: 10, columns: 14)
                m.ball([s * 0.014, 0.042, 0.093], V3(repeating: 0.006), ink, rows: 8, columns: 10)
                m.ball([s * 0.036, 0.079, 0.006], [0.015, 0.008, 0.015], black, rows: 8, columns: 10)
                m.rod([s * 0.012, 0.060, 0.062], [s * 0.035, 0.105, 0.070], 0.003, black)
                m.ball([s * 0.035, 0.105, 0.070], V3(repeating: 0.008), black, rows: 8, columns: 10)
            }
        }
    }

    private static func chick() -> SolidMesh {
        mesh { m in
            m.ball([0, 0.052, 0], [0.058, 0.055, 0.055], Paint(0xFFD84A, rough: 0.6))
            m.ball([0, 0.048, 0.055], [0.014, 0.010, 0.018], orange)
            for s in [Float(-1), 1] {
                m.ball([s * 0.022, 0.070, 0.047], [0.009, 0.012, 0.006], ink, rows: 10, columns: 14)
                m.ball([s * 0.057, 0.042, 0], [0.012, 0.025, 0.032], Paint(0xF2B420, rough: 0.6))
            }
            m.tube([[0, 0.10, 0], [0.006, 0.135, 0], [0.025, 0.145, 0]], [0.007, 0.003], Paint(0xF2B420, rough: 0.6), sides: 7)
        }
    }

    // MARK: A berendezés

    private static let daisTop: Float = 0.13
    private static let bearAt: V3 = [-0.57, daisTop, -2.20], jackAt: V3 = [0.62, daisTop, -2.17]
    private static let bunnyAt: V3 = [-1.13, 0.56, -2.95], horseAt: V3 = [1.28, 0.30, -3.05], towerAt: V3 = [0.17, daisTop, -1.78]

    private static func interior() -> SolidMesh {
        var m = SolidMesh()
        m.shell(wall: Paint(0x4E7F86, rough: 0.9, pattern: .stripes, scale: 0.22), floor: Paint(0xA6713F, rough: 0.34, pattern: .planks, scale: 0.13),
                ceiling: Paint(0xF2E6D0, rough: 0.95), skirting: nil)
        panelling(&m)
        playMat(&m)
        railway(&m)
        dais(&m)
        jackBox(&m, at: jackAt)
        shelf(&m, at: [-1.52, 0, -4.66], seed: 3)
        shelf(&m, at: [1.52, 0, -4.66], seed: 9)
        counter(&m)
        stands(&m)
        floorToys(&m)
        ceiling(&m)
        return m
    }

    private static func panelling(_ m: inout SolidMesh) {
        let wood = Paint(0x8C4A2A, rough: 0.4, pattern: .wood), trim = Paint(0xE8C780, rough: 0.35)
        m.box([0, 0.36, -4.88], [8.7, 0.72, 0.05], wood)
        m.box([0, 0.73, -4.85], [8.7, 0.045, 0.09], trim)
        for k in -8...8 { m.flat([Float(k) * 0.52, 0.37, -4.85], [0.36, 0.50, 0.012], Paint(0x9E5A34, rough: 0.4, pattern: .wood)) }
        for side in [Float(-1), 1] {
            m.box([side * 4.28, 0.36, -2.5], [0.05, 0.72, 4.9], wood)
            m.box([side * 4.25, 0.73, -2.5], [0.09, 0.045, 4.9], trim)
        }
        // Mennyezeti párkány.
        m.box([0, 3.06, -4.85], [8.7, 0.09, 0.10], trim, round: 0.02)
    }

    private static func playMat(_ m: inout SolidMesh) {
        for (i, (r, hex)) in [(Float(1.62), UInt32(0xE9C46A)), (1.54, 0x3E7C4A), (0.80, 0x549A58)].enumerated() {
            let y = 0.006 + Float(i) * 0.002
            var disc = SolidMesh()
            disc.lathe(.zero, [[r, 0.001], [r - 0.015, y], [0, y]], Paint(hex, rough: 0.98, pattern: .weave), columns: 72)
            m.add(disc, at: move(0, 0, track.center.y) * grow([1, 1, 0.58]))
        }
    }

    // MARK: A pálya

    /// Ellipszis alakú pálya ívhossz szerint; s = 0 elöl középen, a vonat elöl balról jobbra halad.
    private struct Track {
        let center: SIMD2<Float> = [0, -2.05], radius: SIMD2<Float> = [1.16, 0.63]
        private var lengths: [Float] = [0]
        static let steps = 720

        init() {
            var last = spot(0)
            for k in 1...Self.steps {
                let p = spot(k)
                lengths.append(lengths[k - 1] + distance(p, last))
                last = p
            }
        }

        private func spot(_ k: Int) -> SIMD2<Float> {
            let a = Float.pi / 2 - Float(k) / Float(Self.steps) * 2 * .pi
            return center + [cos(a) * radius.x, sin(a) * radius.y]
        }

        var length: Float { lengths[Self.steps] }

        /// A híd a jobb oldalon (a kör negyedénél) emelkedik meg.
        func height(_ s: Float) -> Float {
            let d = abs(s - length / 4), half: Float = 0.55
            guard d < half else { return 0 }
            let c = cos(d / half * .pi / 2)
            return 0.11 * c * c
        }

        /// A pálya pontja és az x–z síkbeli menetirány.
        func at(_ distanceAlong: Float) -> (place: V3, way: V3) {
            var s = distanceAlong.truncatingRemainder(dividingBy: length)
            if s < 0 { s += length }
            var low = 0, high = Self.steps
            while high - low > 1 {
                let mid = (low + high) / 2
                if lengths[mid] <= s { low = mid } else { high = mid }
            }
            let f = (s - lengths[low]) / max(1e-6, lengths[high] - lengths[low])
            let a = Float.pi / 2 - (Float(low) + f) / Float(Self.steps) * 2 * .pi
            let p = center + [cos(a) * radius.x, sin(a) * radius.y]
            return ([p.x, height(s), p.y], normalize(V3(sin(a) * radius.x, 0, -cos(a) * radius.y)))
        }
    }

    private static let track = Track()
    /// A sínfej magassága a padló fölött.
    private static let railTop: Float = 0.040
    private static var tunnelMiddle: Float { track.length * 0.75 }
    private static let tunnelHalf: Float = 0.36

    private static func railway(_ m: inout SolidMesh) {
        let length = track.length, wood = Paint(0x6A4126, rough: 0.6, pattern: .wood)
        func side(_ s: Float, _ off: Float, _ y: Float) -> V3 {
            let (p, way) = track.at(s)
            return p + V3(-way.z, 0, way.x) * off + [0, y, 0]
        }
        let count = 72
        for k in 0..<count {
            let s = Float(k) / Float(count) * length, (p, way) = track.at(s)
            var sleeper = SolidMesh()
            sleeper.flat(.zero, [0.175, 0.014, 0.036], wood)
            m.add(sleeper, at: move(p + [0, 0.017, 0]) * turnY(atan2(way.x, way.z)))
        }
        for off in [Float(-0.062), 0.062] {
            m.tube((0...120).map { side(Float($0) / 120 * length, off, railTop - 0.008) }, [0.008], steel, sides: 8, smooth: 2)
        }
        // Híd: patak, pillérek és korlát a jobb oldalon.
        let middle = length / 4
        var water = SolidMesh()
        water.box(.zero, [0.62, 0.006, 0.20], Paint(0x3A9BD0, rough: 0.08, metal: 0.3, pattern: .marble), round: 0.002)
        let under = track.at(middle).place
        m.add(water, at: move(under.x - 0.02, 0.012, under.z))
        for k in -5...5 {
            let s = middle + Float(k) * 0.11, h = track.height(s)
            for off in [Float(-0.105), 0.105] {
                let foot = side(s, off, 0), top: V3 = [foot.x, h + 0.015, foot.z]
                if h > 0.02, abs(k) > 1 { m.rod([foot.x, 0, foot.z], top, 0.022, Paint(0xB8563C, rough: 0.8, pattern: .brick)) }
                m.rod(top, top + [0, 0.075, 0], 0.007, Paint(0xD8402F, rough: 0.3))
            }
        }
        for off in [Float(-0.105), 0.105] {
            let span = (-10...10).map { side(middle + Float($0) * 0.055, off, 0.012) }
            m.tube(span, [0.018], Paint(0xB8563C, rough: 0.8), sides: 8, smooth: 2)
            m.tube((-10...10).map { side(middle + Float($0) * 0.055, off, 0.090) }, [0.009], Paint(0xD8402F, rough: 0.3), sides: 8, smooth: 2)
        }
        tunnel(&m)
    }

    /// Domboldalnak festett alagút a bal oldalon, kőkeretes kapukkal.
    private static func tunnel(_ m: inout SolidMesh) {
        let bends = 16, rows = 16, inner: SIMD2<Float> = [0.135, 0.385]
        func point(_ s: Float, _ a: Float, _ grown: Float) -> V3 {
            let (p, way) = track.at(s), out = V3(-way.z, 0, way.x)
            // Téglalapba hajló boltív.
            let c = cos(a), n = sin(a)
            let x = (c < 0 ? -1 : 1) * pow(abs(c), 0.6) * (inner.x + grown), y = pow(max(0, n), 0.6) * (inner.y + grown)
            return [p.x, 0, p.z] + out * x + [0, y, 0]
        }
        let grass = Paint(0x5E9E3E, rough: 0.95, pattern: .concrete), rock = Paint(0x9C948A, rough: 0.9, pattern: .concrete)
        let s0 = tunnelMiddle - tunnelHalf
        // Kívül domb, belül sötét boltozat.
        for (grown, paint, outward) in [(Float(0.075), grass, Float(1)), (0.0, Paint(0x2A201C, rough: 1), -1)] {
            m.surface(rows, bends * 2, paint, flips: true) { u, t in
                // A körbeérő oszlopok fele odafelé, fele visszafelé járja az ívet.
                let a = (t < 0.5 ? t * 2 : 2 - t * 2) * .pi
                let s = s0 + u * tunnelHalf * 2, swell = grown > 0 ? 0.035 * sin(u * .pi) : 0
                let p = point(s, a, grown + swell), middle = track.at(s).place
                return (p, normalize(p - V3(middle.x, 0.08, middle.z)) * outward)
            }
        }
        for (end, sign) in [(s0, Float(-1)), (s0 + tunnelHalf * 2, 1)] {
            let normal = track.at(end).way * sign
            m.surface(2, bends * 2, rock) { u, t in
                let a = (t < 0.5 ? t * 2 : 2 - t * 2) * .pi
                return (point(end, a, u * 0.075), normal)
            }
            for k in 0...8 {
                let a = Float(k) / 8 * .pi
                m.ball(point(end + sign * 0.006, a, 0.045), V3(repeating: 0.040), Paint(k % 2 == 0 ? 0xB3A99C : 0x8F867C, rough: 0.9, pattern: .concrete), rows: 7, columns: 10)
            }
        }
        // Fenyők a domb tetején.
        for (k, ds) in [(0, Float(-0.19)), (1, 0.03), (2, 0.21)] {
            let base = point(tunnelMiddle + ds, .pi / 2, 0.085)
            for i in 0..<3 {
                let f = Float(i)
                m.lathe(base + [0, f * 0.045, 0], [[0.055 - f * 0.012, 0], [0, 0.085 - f * 0.008]], Paint(k == 1 ? 0x1F6B40 : 0x2C8248, rough: 0.9), columns: 14)
            }
        }
    }

    private static func dais(_ m: inout SolidMesh) {
        var body = SolidMesh()
        body.lathe(.zero, [[0.90, 0], [0.93, 0.012], [0.93, 0.095], [0.96, 0.102], [0.965, 0.118], [0.94, daisTop], [0, daisTop]], Paint(0xB93A32, rough: 0.3), columns: 72)
        var top = SolidMesh()
        top.lathe(.zero, [[0.89, daisTop + 0.001], [0, daisTop + 0.002]], Paint(0x274B8C, rough: 0.9, pattern: .weave), columns: 72)
        body.add(top)
        m.add(body, at: move(0, 0, -2.05) * grow([1, 1, 0.43]))
        for k in 0..<28 {
            let a = Float(k) / 28 * 2 * .pi
            let p: V3 = [cos(a) * 0.932, 0.058, -2.05 + sin(a) * 0.932 * 0.43]
            if k % 2 == 0 { m.ball(p, [0.024, 0.024, 0.012], brass, rows: 7, columns: 10) } else { m.ball(p, [0.014, 0.032, 0.010], Paint(0xF4D58A, rough: 0.35), rows: 10, columns: 12) }
        }
    }

    private static func shelf(_ m: inout SolidMesh, at p: V3, seed: UInt64) {
        let wood = Paint(0x7E4626, rough: 0.4, pattern: .wood)
        var random = SplitMix64(seed: seed)
        for side in [Float(-1), 1] { m.box(p + [side * 0.63, 1.22, 0], [0.055, 2.44, 0.36], wood, round: 0.010) }
        m.flat(p + [0, 1.22, -0.16], [1.24, 2.42, 0.02], Paint(0xE9D3A8, rough: 0.85))
        m.box(p + [0, 2.47, 0.02], [1.40, 0.07, 0.42], wood, round: 0.02)
        let levels: [Float] = [0.06, 0.55, 1.04, 1.53, 2.02]
        let colors: [UInt32] = [0xE0442F, 0x2F6FC0, 0xF2B722, 0x3F9A58, 0x9A4FB0, 0xEE7A2A, 0x25A8B0, 0xF06A95]
        func color() -> UInt32 { colors[Int.random(in: 0..<colors.count, using: &random)] }
        for (row, level) in levels.enumerated() {
            m.flat(p + [0, level, 0], [1.24, 0.035, 0.34], wood)
            let y = level + 0.018
            var x: Float = -0.48
            var kind = row + Int(seed)
            while x < 0.50 {
                let at = p + [x, y, 0.03]
                switch kind % 6 {
                case 0: // Labda csíkkal.
                    let r = Float.random(in: 0.075...0.11, using: &random)
                    m.bead(at + [0, r, 0], r, Paint(color(), rough: 0.15))
                    m.hoop(at + [0, r, 0], normal: [0.3, 1, 0.2], radius: r, thickness: 0.009, white)
                case 1: // Kockatorony.
                    for i in 0..<3 {
                        var c = SolidMesh()
                        c.box(.zero, [0.095, 0.095, 0.095], Paint(color(), rough: 0.3, pattern: .wood), round: 0.010)
                        c.ball([0, 0, 0.048], [0.026, 0.026, 0.005], white, rows: 7, columns: 10)
                        m.add(c, at: move(at + [i == 2 ? 0 : Float(i) * 0.098 - 0.049, i == 2 ? 0.143 : 0.048, 0]) * turnY(Float.random(in: -0.3...0.3, using: &random)))
                    }
                case 2:
                    drum(&m, at: at, r: 0.09, h: 0.13, color())
                case 3: // Plüssállat.
                    let paint = Paint([0xC98A50, 0xE8D6C0, 0x8C9AB8, 0xD99AB0][Int.random(in: 0..<4, using: &random)], rough: 0.95, pattern: .weave)
                    var plush = SolidMesh()
                    plush.blob([.ball([0, 0.08, 0], 0.075, stretch: [1, 1.1, 0.9], paint), .ball([0, 0.20, 0.01], 0.065, paint),
                                .ball([-0.05, 0.255, 0], 0.028, paint), .ball([0.05, 0.255, 0], 0.028, paint),
                                .ball([-0.06, 0.028, 0.05], 0.032, paint), .ball([0.06, 0.028, 0.05], 0.032, paint)], blend: 0.02, cell: 0.017)
                    m.add(plush, at: move(at))
                    for s in [Float(-1), 1] { m.ball(at + [s * 0.024, 0.215, 0.070], V3(repeating: 0.010), ink, rows: 8, columns: 10) }
                    m.ball(at + [0, 0.185, 0.076], [0.016, 0.012, 0.010], Paint(0x3A1E18, rough: 0.2), rows: 8, columns: 10)
                case 4: // Vitorlás.
                    m.blob([.limb(at + [-0.07, 0.035, 0], at + [0.07, 0.035, 0], 0.028, 0.038, Paint(color(), rough: 0.2))], blend: 0.01, cell: 0.015)
                    m.rod(at + [0, 0.05, 0], at + [0, 0.27, 0], 0.006, brass)
                    m.slab([[at.x + 0.008, at.y + 0.09], [at.x + 0.10, at.y + 0.09], [at.x + 0.008, at.y + 0.26]], z: at.z, depth: 0.006, white)
                    m.slab([[at.x - 0.075, at.y + 0.09], [at.x - 0.008, at.y + 0.09], [at.x - 0.008, at.y + 0.22]], z: at.z, depth: 0.006, Paint(color(), rough: 0.6))
                default: // Gyűrűs torony.
                    m.rod(at, at + [0, 0.25, 0], 0.012, Paint(0xD9B37A, rough: 0.4))
                    for (i, hex) in [UInt32(0xE0442F), 0xEE7A2A, 0xF2B722, 0x3F9A58, 0x2F6FC0].enumerated() {
                        m.hoop(at + [0, 0.026 + Float(i) * 0.044, 0], radius: 0.075 - Float(i) * 0.010, thickness: 0.023, Paint(hex, rough: 0.2))
                    }
                    m.bead(at + [0, 0.265, 0], 0.028, Paint(0x9A4FB0, rough: 0.2))
                }
                x += 0.31
                kind += 1
            }
        }
        // Kis lámpa a polc fölött.
        m.lathe(p + [0, 2.54, 0.14], [[0.10, 0], [0.085, 0.06], [0.02, 0.10], [0, 0.10]], Paint(0xFFD9A0, rough: 0.7, pattern: .weave, glow: 0.8))
    }

    /// Pult hátul középen, rajta játékvár; fölötte nagy óra.
    private static func counter(_ m: inout SolidMesh) {
        let wood = Paint(0x6E3A1E, rough: 0.3, pattern: .wood)
        m.box([0, 0.38, -4.55], [1.62, 0.76, 0.44], wood, round: 0.02)
        m.box([0, 0.785, -4.53], [1.74, 0.05, 0.52], Paint(0xC9854A, rough: 0.25, pattern: .wood), round: 0.012)
        for k in -1...1 {
            let x = Float(k) * 0.50
            m.box([x, 0.40, -4.32], [0.40, 0.50, 0.02], Paint(0x2F6E62, rough: 0.35), round: 0.008)
            star(&m, [x, 0.40, -4.30], 0.11, depth: 0.012, brass)
        }
        let top: Float = 0.81, stone = Paint(0xF2DFC0, rough: 0.6), roof = Paint(0xD0432F, rough: 0.3)
        m.box([0, top + 0.13, -4.55], [0.56, 0.26, 0.18], stone, round: 0.01)
        for k in -3...3 { m.flat([Float(k) * 0.085, top + 0.285, -4.55], [0.045, 0.055, 0.18], stone) }
        for x in [Float(-0.34), 0.34, 0] {
            let h: Float = x == 0 ? 0.50 : 0.38
            m.cylinder([x, top, x == 0 ? -4.62 : -4.50], radius: 0.085, height: h, stone)
            m.lathe([x, top + h, x == 0 ? -4.62 : -4.50], [[0.115, 0], [0, 0.20]], x == 0 ? Paint(0x2F6FC0, rough: 0.3) : roof)
            let z: Float = x == 0 ? -4.535 : -4.415
            m.flat([x, top + h - 0.09, z], [0.036, 0.060, 0.008], Paint(0xFFD77A, rough: 0.3, glow: 0.9))
            m.rod([x, top + h + 0.19, x == 0 ? -4.62 : -4.50], [x, top + h + 0.28, x == 0 ? -4.62 : -4.50], 0.004, brass)
            m.slab([[x, top + h + 0.22], [x + 0.075, top + h + 0.25], [x, top + h + 0.28]], z: x == 0 ? -4.62 : -4.50, depth: 0.006, Paint(0xF2B722, rough: 0.6))
        }
        m.flat([0, top + 0.075, -4.455], [0.09, 0.14, 0.012], Paint(0x4A2410, rough: 0.6, pattern: .wood))
        m.bead([0, top + 0.145, -4.455], [0.045, 0.045, 0.008], Paint(0x4A2410, rough: 0.6))
        for x in [Float(-0.66), 0.66] {
            for i in 0..<3 { m.bead([x + Float(i % 2) * 0.10 - 0.05, top + 0.055 + (i == 2 ? 0.085 : 0), -4.45], 0.055, Paint([0xF2B722, 0x2F6FC0, 0xE0442F][i], rough: 0.12)) }
        }
        // Óra a vár fölött.
        let clock: V3 = [0, 2.18, -4.86]
        m.ball(clock, [0.27, 0.27, 0.03], Paint(0xF8EFD8, rough: 0.4))
        m.hoop(clock + [0, 0, 0.02], normal: [0, 0, 1], radius: 0.28, thickness: 0.035, brass)
        for k in 0..<12 {
            let a = Float(k) / 12 * 2 * .pi
            m.ball(clock + [sin(a) * 0.21, cos(a) * 0.21, 0.035], V3(repeating: k % 3 == 0 ? 0.020 : 0.011), black, rows: 8, columns: 10)
        }
        m.rod(clock + [0, 0, 0.045], clock + [0.10, 0.075, 0.045], 0.012, black)
        m.rod(clock + [0, 0, 0.052], clock + [-0.06, 0.155, 0.052], 0.008, black)
        m.bead(clock + [0, 0, 0.055], 0.022, brass)
    }

    /// A nyuszi ládája és a hintaló dobogója.
    private static func stands(_ m: inout SolidMesh) {
        let wood = Paint(0xB57A42, rough: 0.5, pattern: .wood), dark = Paint(0x7A4A26, rough: 0.5, pattern: .wood)
        let c: V3 = [bunnyAt.x, 0, bunnyAt.z]
        m.box(c + [0, bunnyAt.y / 2, 0], [0.50, bunnyAt.y - 0.01, 0.38], wood, round: 0.012)
        for y in [Float(0.04), bunnyAt.y - 0.04] { m.flat(c + [0, y, 0.19], [0.52, 0.055, 0.025], dark) }
        for x in [Float(-0.23), 0.23] { m.flat(c + [x, bunnyAt.y / 2, 0.19], [0.055, bunnyAt.y, 0.025], dark) }
        m.rod(c + [-0.20, 0.08, 0.197], c + [0.20, bunnyAt.y - 0.08, 0.197], 0.022, dark)
        drum(&m, at: bunnyAt + [0.02, 0, 0.19], r: 0.092, h: 0.065, 0x2F6FC0)
        // Hintaló alatti dobogó.
        m.box([horseAt.x, horseAt.y / 2, horseAt.z], [0.90, horseAt.y - 0.004, 0.40], Paint(0x2F6E62, rough: 0.35), round: 0.02)
        m.box([horseAt.x, horseAt.y - 0.02, horseAt.z], [0.94, 0.035, 0.44], brass, round: 0.012)
        for k in -2...2 { star(&m, [horseAt.x + Float(k) * 0.17, horseAt.y / 2 - 0.01, horseAt.z + 0.205], 0.045, depth: 0.01, Paint(0xF2C44A, rough: 0.3)) }
    }

    private static func floorToys(_ m: inout SolidMesh) {
        // Labdák, dobok, kockák a pálya mögött és mellett.
        for (x, z, r, hex) in [(Float(-0.55), Float(-3.35), Float(0.17), UInt32(0xE0442F)), (0.30, -3.65, 0.13, 0xF2B722), (-1.95, -2.5, 0.18, 0x2F6FC0), (2.0, -2.9, 0.15, 0x9A4FB0)] {
            m.ball([x, r, z], r, Paint(hex, rough: 0.14))
            m.hoop([x, r, z], normal: [0.4, 1, 0.5], radius: r, thickness: 0.014, white)
            star(&m, [x, r + 0.01, z + r + 0.002], r * 0.4, depth: 0.012, white)
        }
        drum(&m, at: [0.62, 0, -3.50], r: 0.20, h: 0.27, 0xD8402F)
        drum(&m, at: [0.62, 0.285, -3.50], r: 0.13, h: 0.17, 0x2F9A80)
        drum(&m, at: [-1.85, 0, -3.4], r: 0.24, h: 0.34, 0xEE7A2A)
        for (i, (x, y, z)) in [(Float(-0.14), Float(0.10), Float(-3.45)), (0.08, 0.10, -3.40), (-0.03, 0.30, -3.43)].enumerated() {
            var c = SolidMesh()
            c.box(.zero, [0.2, 0.2, 0.2], Paint([0x2F6FC0, 0x3F9A58, 0xF2B722][i], rough: 0.3, pattern: .wood), round: 0.02)
            c.ball([0, 0, 0.1], [0.055, 0.055, 0.008], white)
            m.add(c, at: move(x, y, z) * turnY(Float(i) * 0.3 - 0.25))
        }
    }

    private static func ceiling(_ m: inout SolidMesh) {
        // Lámpa.
        m.rod([0, 2.90, -2.0], [0, 3.2, -2.0], 0.008, brass)
        m.lathe([0, 2.74, -2.0], [[0.26, 0], [0.23, 0.08], [0.13, 0.16], [0.03, 0.19], [0, 0.19]], Paint(0x2F6E62, rough: 0.25))
        m.hoop([0, 2.74, -2.0], radius: 0.262, thickness: 0.010, brass)
        m.bead([0, 2.76, -2.0], [0.10, 0.06, 0.10], Paint(0xFFF0C8, rough: 0.3, glow: 2.2))
        // Zászlófüzér két ívben.
        for (z, y) in [(Float(-3.7), Float(2.78)), (-4.5, 2.92)] {
            func string(_ x: Float) -> V3 { [x, y - 0.22 * (1 - pow((x.truncatingRemainder(dividingBy: 1.3) / 0.65).magnitude - 1, 2)), z] }
            m.tube((0...60).map { string(-2.6 + Float($0) * 5.2 / 60) }, [0.005], white, sides: 6, smooth: 2)
            for k in 0..<30 {
                let p = string(-2.52 + Float(k) * 0.172)
                m.slab([[p.x - 0.055, p.y], [p.x, p.y - 0.13], [p.x + 0.055, p.y]], z: p.z, depth: 0.006,
                       Paint([0xE0442F, 0xF2B722, 0x3F9A58, 0x2F8FD0, 0xF06A95][k % 5], rough: 0.8, pattern: .weave))
            }
        }
        // Csillagok a falon.
        for (x, y, r, hex) in [(Float(-0.62), Float(2.35), Float(0.085), UInt32(0xF2C44A)), (0.66, 2.30, 0.07, 0xF2C44A), (-0.66, 1.72, 0.055, 0xF7E3B0), (0.70, 1.75, 0.09, 0xF08A5A), (0.0, 1.66, 0.04, 0xF7E3B0)] {
            star(&m, [x, y, -4.88], r, depth: 0.03, Paint(hex, rough: 0.35, metal: 0.3))
        }
    }

    // MARK: Mozgás

    /// Lágy lengés, amely `from` után csillapodva hal el.
    private static func wobble(_ t: Float, from: Float, _ speed: Float, _ fade: Float) -> Float {
        let d = t - from
        return d <= 0 ? 0 : sin(d * speed) * exp(-d * fade)
    }

    static func pose(_ now: RoomMoment) -> [SolidInstance] {
        // Csökkentett mozgásnál minden lassabb és kisebb.
        let time = now.isCalm ? now.time * 0.55 : now.time, pace: Float = now.isCalm ? 0.4 : 1
        var all = [SolidInstance(part: Part.room.rawValue)]
        func put(_ part: Part, _ model: simd_float4x4, tint: V4 = [1, 1, 1, 0]) { all.append(SolidInstance(part: part.rawValue, model: model, tint: tint)) }
        /// Ünnepi ugrálás, darabonként eltolva.
        func hop(_ shift: Double, _ high: Float = 0.11) -> Float { now.party * abs(swing(time, 1.1, shift)) * high * pace }

        train(now, time, put)
        let jack = jackInTheBox(now, time, pace, hop(0.3, 0.06), put)
        bear(now, time, pace, jack, hop(0.1), put)
        duckGag(now, time, pace, hop(0.45, 0.09), put)
        bunny(now, time, pace, hop(0.2), put)

        // Hintaló: a talpívén gördül.
        let rock = swing(time, 2.6) * (0.13 + 0.07 * now.party) * pace
        put(.horse, move(horseAt + [rock * -0.55, hop(0.6, 0.08), 0]) * turnZ(rock))

        // Repülő lassú körön, zsinóron; a zsinór a helyén van, a gép alatta himbál.
        let ring = Float((time / 11).truncatingRemainder(dividingBy: 1)) * 2 * .pi
        let plane: V3 = [0.90 + sin(ring) * 0.22 * pace, 1.98 + swing(time, 3.7) * 0.04 * pace + hop(0.7), -3.0 + cos(ring) * 0.22 * pace]
        let flight = move(plane) * turnY(ring + .pi / 2 - 0.5) * turnZ(-0.18 + swing(time, 2.9) * 0.07 * pace) * turnX(0.12)
        put(.plane, flight * grow(0.95))
        put(.propeller, flight * move(0, 0, 0.170) * turnZ(Float((time / (now.isCalm ? 2.0 : 0.8)).truncatingRemainder(dividingBy: 1)) * 2 * .pi))

        let sail: V3 = [-0.86 + swing(time, 6.3) * 0.08 * pace, 1.93 + swing(time, 4.1) * 0.05 * pace + hop(0.15), -3.2]
        let lean = swing(time, 5.1) * 0.16 * pace + 0.18
        let kiteModel = move(sail) * turnZ(lean) * turnY(swing(time, 7) * 0.2)
        put(.kite, kiteModel)
        for k in 1...4 {
            let f = Float(k)
            put(.kiteTail, move(sail + [0.055 * f + swing(time, 2.2, -Double(k) * 0.17) * 0.022 * f * pace, -0.24 - 0.085 * f, 0.01]) * turnZ(swing(time, 1.9, Double(k) * 0.3) * 0.35 * pace))
        }

        // Búgócsigák: forognak és imbolyognak.
        for (i, spot) in [V3(-0.55, 0.34, -3.35), V3(0.62, 0.46, -3.50)].enumerated() {
            let turning = Float((time * (i == 0 ? 1.1 : 0.9)).truncatingRemainder(dividingBy: 1)) * 2 * .pi
            let tip = swing(time, 1.7, Double(i) * 0.5) * 0.14 * pace, side = swing(time, 1.7, Double(i) * 0.5 + 0.25) * 0.14 * pace
            put(.spinTop, move(spot + [0, hop(Double(i) * 0.4), 0]) * turnZ(tip) * turnX(side) * turnY(turning))
        }

        // Rugós ugrálók a dobogó két szélén kívül, a pult előtt.
        for (i, (spot, part)) in [(V3(-0.98, 0.0, -3.55), Part.ladybug), (V3(1.02, 0.0, -3.6), Part.chick), (V3(-0.36, 0.81, -4.34), Part.chick), (V3(0.38, 0.81, -4.34), Part.ladybug)].enumerated() {
            let small: Float = i < 2 ? 1.5 : 1.1
            let bounce = swing(time, 1.25 + Double(i) * 0.17, Double(i) * 0.3) * (0.2 + 0.2 * now.party) * pace
            let high = (i < 2 ? 0.34 : 0.14) * (1 + bounce)
            put(.springBase, move(spot) * grow([small, high, small]))
            put(part, move(spot + [bounce * 0.05, high, 0]) * turnZ(-bounce * 0.5) * grow(small))
        }
        return all
    }

    private typealias Put = (Part, simd_float4x4, V4) -> Void

    // MARK: Vonat

    private static func train(_ now: RoomMoment, _ time: Double, _ put: Put) {
        let length = track.length, lap = 9.0
        func travel(_ t: Double) -> Float { Float((t / lap).truncatingRemainder(dividingBy: 2)) * length }
        let s = travel(time), gap: Float = 0.232
        let plain: V4 = [1, 1, 1, 0]

        /// A kocsi két tengelye a sínen: ebből áll be az irány és a dőlés.
        func car(_ at: Float) -> simd_float4x4 {
            let front = track.at(at + 0.06).place, back = track.at(at - 0.06).place, d = front - back
            let flat = (d.x * d.x + d.z * d.z).squareRoot()
            return move((front + back) / 2 + [0, railTop, 0]) * turnY(atan2(d.x, d.z)) * turnX(-atan2(d.y, flat))
        }
        let cars: [Part] = [.loco, .wagonRed, .wagonBlue, .wagonYellow, .wagonGreen]
        // 2 kör után az útszámláló nullázódik; a kerék szöge ott se ugorjon.
        let turns = (2 * length / 0.038 / (2 * .pi)).rounded() * 2 * .pi / (2 * length / 0.038)
        for (i, part) in cars.enumerated() {
            let model = car(s - Float(i) * gap)
            put(part, model, plain)
            let spin = (s / 0.038 * turns).truncatingRemainder(dividingBy: 2 * .pi)
            for z in (i == 0 ? [Float(-0.075), 0.005, 0.085] : [-0.062, 0.062]) { put(.axle, model * move(0, 0.038, z) * turnX(spin), plain) }
        }

        // A malac a második kocsiban a néző felé fordul; a sapka az alagútban kerül rá, illetve le.
        let piggyAt = s - 2 * gap, seat = car(piggyAt) * V4(0, 0.10, 0, 1)
        let glance = max(-0.6, min(0.6, (now.focus.x - seat.x) * 0.35)) * now.attention
        let jolly = now.party * swing(time, 0.8) * 0.3
        let piggyModel = move(seat.x, seat.y + now.party * abs(swing(time, 0.9)) * 0.03, seat.z) * turnY(glance) * turnZ(jolly + swing(time, 0.75) * 0.04) * grow(1.12)
        put(.piggy, piggyModel, plain)
        var u = (piggyAt - tunnelMiddle + length / 2).truncatingRemainder(dividingBy: 2 * length)
        if u < 0 { u += 2 * length }
        u -= length / 2
        let worn = ease(-0.12, 0.12, u) * (1 - ease(length - 0.12, length + 0.12, u))
        put(.cap, piggyModel * move(0, 0.165, 0.008) * turnZ(-0.16) * grow(max(0.001, worn)), plain)

        // Füstgömbök: a kéménynél születnek, felszállnak, elfogynak, és láthatatlanul visszaúsznak.
        let count = 26, every = 6.0
        let chimney: V3 = [0, 0.30, 0.085]
        func mouth(_ t: Double) -> V3 {
            let p = car(travel(t)) * V4(chimney, 1)
            return [p.x, p.y, p.z]
        }
        let now3 = mouth(time)
        for k in 0..<count {
            let age = loop(time, every: every, delay: Double(k) * every / Double(count))
            let born = mouth(time - Double(age))
            let rise: V3 = [swing(Double(k) * 0.37, 1) * 0.04 * min(age, 1.6), min(age, 1.6) * 0.27, 0]
            let back = ease(1.6, 5.0, age)
            let place = born + rise + (now3 - born - rise) * back
            // Az alagútban nincs füst.
            let inside = 1 - during(wrapped(travel(time - Double(age))), tunnelMiddle - tunnelHalf - 0.05, tunnelMiddle + tunnelHalf + 0.05, soft: 0.1)
            let size = max(0.001, ease(0, 0.12, age) * (1 - ease(0.8, 1.5, age)) * (0.45 + min(age, 1.6) * 0.42) * inside)
            let hues: [V3] = [[1.0, 0.25, 0.3], [1.0, 0.75, 0.1], [0.25, 0.9, 0.35], [0.2, 0.6, 1.0], [0.85, 0.3, 1.0]]
            let tone = V3(repeating: 1) + (hues[k % hues.count] - V3(repeating: 1)) * now.party
            put(.puff, move(place) * turnZ(age * 0.5 + Float(k)) * grow(size), V4(tone, 0.05 * now.party))
        }
    }

    private static func wrapped(_ s: Float) -> Float {
        let v = s.truncatingRemainder(dividingBy: track.length)
        return v < 0 ? v + track.length : v
    }

    // MARK: Meglepetésdoboz

    private struct Jack {
        /// Mennyire ijedt meg a maci, és mennyire igazítja a masniját.
        var fright: Float, fix: Float, crooked: Float, head: V3
    }

    /// 14 mp-es kör: 1,8-tól tekereg a kar, 3,6-kor kiugrik a béka, 6-nál nyelvet ölt, 8-tól visszahúzódik.
    private static func jackInTheBox(_ now: RoomMoment, _ time: Double, _ pace: Float, _ hop: Float, _ put: Put) -> Jack {
        let t = loop(time, every: 14), plain: V4 = [1, 1, 1, 0]
        let base = jackAt + [0, boxSize, 0]
        let open = max(ease(3.6, 3.85, t) * (1 - ease(8.7, 9.3, t)), now.party)
        let out = max(ease(3.62, 3.95, t) * (1 - ease(8.0, 8.9, t)), now.party)
        // Feszülő fedél a kiugrás előtt.
        let tremble = during(t, 2.7, 3.6, soft: 0.25) * swing(time, 0.16) * 0.06 * pace
        let spring = wobble(t, from: 3.95, 13, 1.1) * 0.09 * pace + swing(time, 1.3) * 0.015 * out * pace
        let high = 0.02 + out * (0.30 * (1 + spring)) + hop * out
        let sway = (wobble(t, from: 3.9, 7.5, 0.6) * 0.22 + swing(time, 2.3) * 0.05) * out * pace + now.party * swing(time, 1.2) * 0.15 * pace

        put(.jackLid, move(base + [0, 0, -boxSize / 2]) * turnX(-open * 2.05 - abs(tremble) - open * wobble(t, from: 3.85, 16, 3) * 0.2 * pace), plain)
        let wind = ease(1.6, 3.6, t) * 4 * 2 * .pi
        put(.crank, move(jackAt + [boxSize / 2, boxSize * 0.5, 0]) * turnX(wind), plain)

        let foot = base + [0, -0.02, 0]
        let lean = turnZ(sway)
        put(.spring, move(foot) * lean * grow([1, max(0.02, high), 1]), plain)
        let top = lean * V4(0, high, 0, 1)
        let headAt = foot + [top.x, top.y - 0.09 * (1 - out), top.z]
        let size = 0.3 + 0.82 * out
        let toward = simd_mix(V3(now.focus.x, now.focus.y, 0.6), V3(bearAt.x, 0.9, -2.0), V3(repeating: during(t, 4.1, 5.6, soft: 0.4) * (1 - now.attention * 0.5)))
        let head = move(headAt) * turnZ(sway * 1.3) * turnY(-0.22 + max(-0.45, min(0.45, (toward.x - headAt.x) * 0.3))) * grow(size)
        put(.frog, head, plain)
        let blink = during(loop(time, every: 3.1), 0.2, 0.45, soft: 0.1)
        for side in [Float(-1), 1] {
            let eye: V3 = [side * 0.065, 0.195, 0.088]
            let way = normalize(toward - headAt)
            put(.pupil, head * move(eye + [way.x * 0.014, way.y * 0.010, 0]) * grow([1.05, max(0.12, 1.05 * (1 - blink)), 0.7]), plain)
        }
        let tongue = during(t, 5.7, 7.6, soft: 0.25)
        put(.frogTongue, head * move(0.012, 0.062, 0.108) * turnZ(swing(time, 0.7) * 0.2 * tongue * pace) * grow(max(0.001, max(tongue, now.party))), plain)

        let calm = 1 - now.party
        return Jack(fright: during(t, 3.68, 6.0, soft: 0.28) * calm, fix: during(t, 6.2, 9.0, soft: 0.5) * calm,
                    crooked: (ease(3.7, 4.0, t) - ease(7.2, 8.2, t)) * calm, head: headAt + [0, 0.1, 0])
    }

    // MARK: Maci

    private static func bear(_ now: RoomMoment, _ time: Double, _ pace: Float, _ jack: Jack, _ hop: Float, _ put: Put) {
        let plain: V4 = [1, 1, 1, 0], scale: Float = 1.22
        let breath = swing(time, 3.7) * 0.012 * pace
        // Hátradőlés a hátsó élén, ijedtében.
        let back = jack.fright * (0.42 + swing(time, 0.22) * 0.015) * (now.isCalm ? 0.45 : 1)
        let seat = move(bearAt + [0, hop, 0]) * turnY(0.20) * grow(scale)
        let body = seat * move(0, 0, -0.08) * turnX(-back) * move(0, 0, 0.08)
        let chest = body * grow([1 + breath, 1 - breath * 0.5, 1 + breath])
        put(.bearBody, chest, plain)
        put(.bearFeet, chest, plain)

        let neck = body * move(0, 0.335, 0.015)
        let place = neck.place
        let idle: V3 = [place.x + swing(time, 9) * 0.7, 1.15 + swing(time, 6.3) * 0.2, 0.3]
        var target = idle + (now.focus - idle) * now.attention
        target += (jack.head - target) * jack.fright
        // Masniigazításkor lenéz.
        target += (V3(place.x, place.y - 0.5, place.z + 0.5) - target) * (jack.fix * 0.5)
        let local = body.inverse * V4(target, 1)
        let turnTo = aim(from: [0, 0.335, 0.015], to: [local.x, local.y, local.z], limit: 0.75)
        let head = neck * turnTo * turnZ(swing(time, 5.9) * 0.06 * pace + jack.fix * swing(time, 1.1) * 0.10 + now.party * swing(time, 1.6) * 0.18)
        put(.bearHead, head, plain)
        put(.bearFace, head, plain)

        let eyesLocal = head.inverse * V4(target, 1), way = normalize(V3(eyesLocal.x, eyesLocal.y - 0.155, max(0.3, eyesLocal.z - 0.14)))
        let blink = during(loop(time, every: 4.3), 0.3, 0.52, soft: 0.1) * (1 - jack.fright)
        let wide = 1 + 0.28 * jack.fright
        for side in [Float(-1), 1] {
            let eye: V3 = [side * 0.058, 0.155, 0.140]
            put(.eyeWhite, head * move(eye) * grow([wide, wide, 1]), plain)
            put(.pupil, head * move(eye + [way.x * 0.012, way.y * 0.012, 0.020]) * grow(1 - 0.3 * jack.fright), plain)
            put(.lid, head * move(eye + [0, 0.036 * (1 - blink), 0.006]) * grow([1.02, max(0.02, blink), 1.02]), plain)
        }

        // Karok: ölben, ijedten a magasban, vagy a masninál.
        for side in [Float(-1), 1] {
            let shoulder: V3 = [side * 0.130, 0.29, 0.02]
            var way: V3 = [side * 0.35, -1, 0.45]
            way += (V3(side * 0.85, 0.75, 0.35) - way) * jack.fright
            let fiddle = swing(time, 0.45, side > 0 ? 0.5 : 0) * 0.12 * pace
            way += (V3(-side * 0.55, 0.05 + fiddle, 0.80) - way) * jack.fix
            way += (V3(side * 0.6, 0.9 + swing(time, 0.8, side > 0 ? 0.5 : 0) * 0.3 * pace, 0.3) - way) * now.party
            // Figyelő maci integet a kéznek.
            if side < 0 {
                let wave = now.attention * (1 - jack.fright) * (1 - jack.fix) * (1 - now.party)
                way += (V3(-0.8 + swing(time, 1.0) * 0.35 * pace, 0.55, 0.45) - way) * wave
            }
            let arm = body * move(shoulder) * reach(way)
            put(.bearArm, arm, plain)
            put(.bearPad, arm, plain)
        }
        put(.bow, body * move(jack.crooked * 0.045, 0.315 - jack.crooked * 0.02, 0.135) * turnZ(jack.crooked * 0.75 + jack.fix * swing(time, 0.45) * 0.12) * turnX(-0.15), plain)
    }

    // MARK: Kacsa és torony

    /// 22 mp-es kör: 1–6,4 totyog, 6,4-nél feldönti a tornyot, 9,4-től visszaugrálnak a kockák, 11,8-nál hátranéz, 14,5-től visszaindul.
    private static func duckGag(_ now: RoomMoment, _ time: Double, _ pace: Float, _ hop: Float, _ put: Put) {
        let t = loop(time, every: 22), plain: V4 = [1, 1, 1, 0]
        let home: Float = -0.56, bump = towerAt.x - 0.15
        let go = ease(1.0, 6.5, t), comeBack = ease(15.0, 20.4, t)
        let x = home + (bump - home) * (go - comeBack) - 0.05 * during(t, 6.5, 8.2, soft: 0.3)
        // Először megfordul, aztán megy vissza; a végén újra előre néz.
        let turned = ease(14.2, 15.2, t) - ease(20.6, 21.6, t)
        let walking = max(during(t, 1.0, 6.5, soft: 0.3), during(t, 14.2, 21.4, soft: 0.3))
        let step = swing(time, 0.52)
        let waddle = step * 0.20 * walking * pace
        let at: V3 = [x, daisTop + abs(step) * 0.016 * walking * pace + hop, towerAt.z + 0.035]
        let base = move(at) * turnY(.pi / 2 - .pi * turned) * grow(1.12)
        let body = base * turnZ(waddle)
        put(.duckBody, body, plain)
        // A hátranézés: a fej a nézőre, aztán tovább a háta mögé fordul.
        let look = ease(11.8, 12.4, t) * (1 - ease(13.8, 14.4, t))
        let watch = now.attention * (1 - walking) * (1 - look)
        let turn = -.pi / 2 * max(watch * 0.8, during(t, 7.6, 11.6, soft: 0.5) * 0.45) - 2.4 * look
        let head = body * move(0, 0.150, 0.050) * turnY(turn - 0.35 * (1 - look) * walking) * turnX(-0.25 * during(t, 6.5, 7.6, soft: 0.2)) * turnZ(-waddle * 0.6)
        put(.duckHead, head, plain)
        for side in [Float(-1), 1] {
            let lift = max(0, step * side) * walking * pace
            put(.duckFoot, base * move(side * 0.038, lift * 0.028, 0.0 + lift * 0.012) * turnX(-lift * 0.3), plain)
        }
        let spin = ease(0.0, 1.0, t) * 2 * 2 * .pi + go * 6 * 2 * .pi + comeBack * 6 * 2 * .pi
        put(.windKey, body * move(0, 0.140, -0.040) * turnY(spin), plain)

        // Kockák: a torony jobbra dől, majd alulról felfelé sorban visszaugranak.
        let lands: [V3] = [[0.30, 0, -1.80], [0.40, 0, -1.90], [0.475, 0, -1.755], [0.31, 0, -1.975]]
        let rolls: [Float] = [0.5, 1, 2, 1], yaws: [Float] = [0.15, -0.5, 0.7, -0.9]
        let parts: [Part] = [.blockA, .blockB, .blockC, .blockD]
        for i in 0..<4 {
            let stacked: V3 = [towerAt.x + (i % 2 == 0 ? 0.004 : -0.006), daisTop + cube / 2 + Float(i) * cube, towerAt.z]
            var floor = lands[i]
            floor.y = daisTop + cube / 2
            // A felsők később és nagyobb ívben esnek.
            let delay = Float(3 - i) * 0.06
            let fall = ease(6.45 + delay, 7.15 + delay + Float(i) * 0.07, t)
            let ret = ease(9.4 + Float(i) * 0.62, 10.05 + Float(i) * 0.62, t)
            let k = fall - ret
            var p = stacked + (floor - stacked) * k
            p.y = stacked.y + (floor.y - stacked.y) * (ret > 0 ? k : fall * fall)
            p.y += sin(ret * .pi) * (0.20 + 0.03 * Float(i)) * pace + sin(fall * .pi) * (ret > 0 ? 0 : 0.04)
            let wob = wobble(t, from: 10.05 + Float(i) * 0.62, 17, 5) * 0.06 + during(t, 5.9, 6.5, soft: 0.2) * swing(time, 0.3) * 0.012 * Float(i)
            p.y += hop * Float(i + 1) * 0.35
            let roll = -k * rolls[i] * .pi / 2 * (rolls[i] == 2 ? 0.5 : 1)
            put(parts[i], move(p) * turnZ(roll + wob + sin(ret * .pi) * 0.25) * turnY(k * yaws[i] + (i % 2 == 0 ? 0.08 : -0.1)), plain)
        }
    }

    // MARK: Nyuszi

    /// Amíg senki sem figyel, dobol és táncol; a kéz láttán megdermed, és ártatlanul a plafonra néz.
    private static func bunny(_ now: RoomMoment, _ time: Double, _ pace: Float, _ hop: Float, _ put: Put) {
        let plain: V4 = [1, 1, 1, 0]
        let free = max(1 - now.attention, now.party), caught = 1 - free
        let beat = swing(time, 0.7) * free * pace, dance = swing(time, 1.4) * free * pace
        let lift = abs(beat) * 0.035 + hop
        let seat = move(bunnyAt + [-0.03, lift, -0.04]) * turnY(0.22) * grow(1.18)
        let body = seat * turnZ(dance * 0.12) * grow([1, 1 + swing(time, 3.1) * 0.012 * pace, 1])
        put(.bunnyBody, body, plain)
        let head = body * move(0, 0.215, 0.012) * turnZ(-dance * 0.25 + caught * 0.16) * turnY(dance * 0.2 - caught * 0.12) * turnX(-caught * 0.16 + abs(beat) * 0.10)
        put(.bunnyHead, head, plain)
        put(.bunnyFace, head, plain)
        for side in [Float(-1), 1] {
            // Megdermedve az egyik füle lekonyul.
            let flap = swing(time, 0.7, side > 0 ? 0.25 : 0) * 0.28 * free * pace
            let droop = side > 0 ? caught * 1.5 : caught * 0.02
            let ear = head * move(side * 0.048, 0.165, -0.015) * turnZ(-side * (0.16 + droop) + flap) * turnX(-0.08 + abs(flap) * 0.5)
            put(.bunnyEar, ear, plain)
            put(.bunnyEarInner, ear, plain)
        }
        let blink = max(during(loop(time, every: 3.6), 0.4, 0.62, soft: 0.1), caught * during(loop(time, every: 1.6), 0.2, 0.55, soft: 0.12) * 0.9)
        for side in [Float(-1), 1] {
            let eye: V3 = [side * 0.043, 0.108, 0.098]
            put(.eyeWhite, head * move(eye) * grow([0.95, 1.05 * max(0.1, 1 - blink), 0.9]), plain)
            // Táncnál kifelé mosolyog, megdermedve fölfelé, félre sandít.
            let way: V3 = [0.012 * caught + swing(time, 2.8) * 0.006 * free, 0.014 * caught - 0.002, 0]
            put(.pupil, head * move(eye + way + [0, 0, 0.018]) * grow([1, max(0.1, 1 - blink), 1]), plain)
        }
        for side in [Float(-1), 1] {
            let strike = swing(time, 0.35, side > 0 ? 0.5 : 0) * free * pace
            var way: V3 = [side * 0.75, -0.22 + strike * 0.40, 0.62]
            way += (V3(-side * 0.62, -0.62, 0.48) - way) * caught
            way += (V3(side * 0.7, 0.8 + strike * 0.3, 0.3) - way) * now.party
            let arm = body * move(side * 0.085, 0.175, 0.045) * reach(way)
            put(.bunnyArm, arm, plain)
            let hand = arm * V4(0, -0.125, 0, 1)
            // Az ütő eltűnik, mire a mancsok összeérnek.
            let stick = max(0.001, ease(0.35, 0.85, free))
            put(.drumstick, move(hand.x, hand.y, hand.z) * turnY(-side * 0.85) * turnX(0.20 + strike * 0.55 - now.party * 1.5) * grow(stick * 1.15), plain)
        }
    }
}

private extension SolidMesh {
    /// Kis gömb ritkább hálóval: a polcokon sok van belőle.
    mutating func bead(_ center: V3, _ radius: V3, _ paint: Paint) { ball(center, radius, paint, rows: 8, columns: 12) }

    mutating func bead(_ center: V3, _ radius: Float, _ paint: Paint) { bead(center, V3(repeating: radius), paint) }

    /// Éles léc néhány háromszögből.
    mutating func flat(_ center: V3, _ size: V3, _ paint: Paint) {
        let h = size / 2
        slab([[center.x - h.x, center.y - h.y], [center.x + h.x, center.y - h.y], [center.x + h.x, center.y + h.y], [center.x - h.x, center.y + h.y]],
             z: center.z, depth: size.z, paint)
    }

    /// Ritkább hálójú gyűrű.
    mutating func hoop(_ center: V3, normal: V3 = [0, 1, 0], radius: Float, thickness: Float, _ paint: Paint) {
        let n = normalize(normal), u = normalize(cross(n, abs(n.y) < 0.9 ? [0, 1, 0] : [1, 0, 0])), v = cross(n, u)
        surface(7, 24, paint, flips: true) { s, t in
            let a = s * 2 * .pi, b = t * 2 * .pi, out = u * cos(b) + v * sin(b), normal = out * cos(a) + n * sin(a)
            return (center + out * radius + normal * thickness, normal)
        }
    }
}
