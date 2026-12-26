import BeatCore
import simd
import SolidKit

/// Természettudományi múzeum. A ragadozó csontváza, amíg figyelik, kiállítási tárgy; ha nem, sunyin körülnéz, tüsszent, leesik az állkapcsa,
/// a rövid karja nem éri el, végül a farkával pöcköli vissza. A tojásból kikukucskál egy kis dinó, a birka átsétál a szomszéd képbe,
/// a bagoly teremőr pedig mindenről lemarad. Ünnepléskor a csontváz táncol, a kicsi a bordáin xilofonozik.
enum Museum: Room {
    static let look = RoomLook(wall: Paint.linear(0x7A2632), floor: Paint.linear(0xBFB09A), lamp: [-0.25, 2.95, -1.95], lampColor: [1, 0.80, 0.55],
                               lights: [.init(place: [-1.7, 2.1, -4.35], color: [0.9, 0.55, 0.28], reach: 2.2),
                                        .init(place: [1.7, 2.1, -4.35], color: [0.9, 0.55, 0.28], reach: 2.2),
                                        .init(place: [1.35, 1.75, -1.35], color: [0.55, 0.42, 0.28], reach: 1.5),
                                        .init(place: [0.3, 2.2, -4.1], color: [0.45, 0.33, 0.22], reach: 2.0)])

    private enum Part: Int, CaseIterable {
        case room, spine, rib, vertebra, skull, jaw, socketEye, pupil, arm, leg, dust, pterosaur
        case shellLow, shellCap, babyBody, babyHead, babyEye, babyPupil, mallet
        case owlBody, owlHead, owlFace, owlEye, owlPupil, owlLid, owlCap, owlWing, bubble
        case sheepBody, sheepHead, sheepLeg, mote
    }

    static func parts() -> [SolidPart] {
        Part.allCases.map { part in
            switch part {
            case .room: SolidPart(mesh: interior())
            case .spine: SolidPart(mesh: spine())
            case .rib: SolidPart(mesh: rib())
            case .vertebra: SolidPart(mesh: vertebra())
            case .skull: SolidPart(mesh: skull())
            case .jaw: SolidPart(mesh: jaw())
            case .socketEye: SolidPart(mesh: ball(0.052, Paint(0xFFD447, rough: 0.08, glow: 0.18)))
            case .pupil: SolidPart(mesh: pupil(0.028))
            case .arm: SolidPart(mesh: arm())
            case .leg: SolidPart(mesh: leg())
            case .dust: SolidPart(mesh: ball(0.05, Paint(0xBFA882, rough: 1), rows: 8))
            case .pterosaur: SolidPart(mesh: pterosaur())
            case .shellLow: SolidPart(mesh: shellLow())
            case .shellCap: SolidPart(mesh: shellCap())
            case .babyBody: SolidPart(mesh: babyBody())
            case .babyHead: SolidPart(mesh: babyHead())
            case .babyEye: SolidPart(mesh: ball(0.034, Paint(0xFDFDF8, rough: 0.08, glow: 0.1)))
            case .babyPupil: SolidPart(mesh: pupil(0.020))
            case .mallet: SolidPart(mesh: mallet())
            case .owlBody: SolidPart(mesh: owlBody(), fur: 0.012)
            case .owlHead: SolidPart(mesh: owlHead(), fur: 0.010)
            case .owlFace: SolidPart(mesh: owlFace())
            case .owlEye: SolidPart(mesh: ball(0.043, Paint(0xFFC021, rough: 0.07, glow: 0.14)))
            case .owlPupil: SolidPart(mesh: pupil(0.025))
            case .owlLid: SolidPart(mesh: ball(0.047, Paint(0x9C6B42, rough: 0.9)))
            case .owlCap: SolidPart(mesh: owlCap())
            case .owlWing: SolidPart(mesh: owlWing(), fur: 0.008)
            case .bubble: SolidPart(mesh: ball(0.05, Paint(0xBFE6FF, rough: 0.05, glow: 0.25)))
            case .sheepBody: SolidPart(mesh: sheepBody(), fur: 0.008)
            case .sheepHead: SolidPart(mesh: sheepHead())
            case .sheepLeg: SolidPart(mesh: sheepLeg())
            case .mote: SolidPart(mesh: ball(0.006, Paint(0xFFE6B0, rough: 1, glow: 0.7), rows: 5))
            }
        }
    }

    // MARK: Anyagok

    private static let bone = Paint(0xEBDDBA, rough: 0.5, pattern: .bone), boneDark = Paint(0xCBB68C, rough: 0.6, pattern: .bone)
    private static let hole = Paint(0x3A2616, rough: 0.95), tooth = Paint(0xFFF8E4, rough: 0.25)
    private static let brass = Paint(0xC9A14A, rough: 0.25, metal: 1), gold = Paint(0xD3A94B, rough: 0.3, metal: 0.9, pattern: .brushed)
    private static let walnut = Paint(0x5B3420, rough: 0.35, pattern: .wood), velvet = Paint(0x9A1630, rough: 0.9, pattern: .weave)
    private static let green = Paint(0x6FBF4A, rough: 0.55, pattern: .scales, scale: 0.035), belly = Paint(0xF3E6A6, rough: 0.6)

    private static func ball(_ r: Float, _ paint: Paint, rows: Int = 14) -> SolidMesh {
        var m = SolidMesh()
        m.ball(.zero, V3(repeating: r), paint, rows: rows, columns: rows * 3 / 2)
        return m
    }

    private static func pupil(_ r: Float) -> SolidMesh {
        var m = SolidMesh()
        m.ball(.zero, r, Paint(0x0A0705, rough: 0.05))
        m.ball([r * 0.35, r * 0.4, r * 0.82], r * 0.24, Paint(0xFFFFFF, rough: 0.1, glow: 0.7))
        return m
    }

    // MARK: A csontváz

    /// A test tengelye: csípő és váll; `forward` a fej felé, `side` a néző felé eső oldal.
    private static let hips: V3 = [0.62, 1.12, -3.22], chest: V3 = [0.00, 1.24, -2.72]
    private static let forward = normalize(V3(chest.x - hips.x, 0, chest.z - hips.z))
    private static let side = V3(forward.z, 0, -forward.x)

    private static func spinePoint(_ k: Float) -> V3 { hips + (chest - hips) * k + [0, sin(k * .pi) * 0.13, 0] }

    /// A gerinc és a medence; az origója a világé, hogy együtt ringhasson.
    private static func spine() -> SolidMesh {
        var m = SolidMesh()
        for i in 0..<9 {
            let k = Float(i) / 8, p = spinePoint(k)
            m.add(vertebra(), at: move(p) * orient(spinePoint(k + 0.05) - spinePoint(k - 0.05)) * grow(1.15))
        }
        m.tube((0...6).map { spinePoint(Float($0) / 6) + [0, -0.02, 0] }, [0.030], boneDark)
        for s in [Float(-1), 1] {
            var hip = SolidMesh()
            hip.blob([.ball([0, 0.03, 0.02], 0.12, stretch: [0.32, 0.85, 1.25], bone), .limb([0, -0.02, 0], [0, -0.22, 0.12], 0.045, 0.022, bone),
                      .limb([0, -0.02, -0.05], [0, -0.17, -0.18], 0.038, 0.018, bone)], blend: 0.04, cell: 0.011)
            hip.ball([s * 0.045, -0.03, 0], [0.012, 0.042, 0.042], hole)
            m.add(hip, at: move(hips + side * (s * 0.12)) * orient(forward))
        }
        // Mellcsont és vállöv.
        m.tube([spinePoint(0.5) + [0, -0.56, 0], spinePoint(0.75) + [0, -0.55, 0], chest + [0, -0.42, 0]], [0.018, 0.026], boneDark)
        for s in [Float(-1), 1] { m.tube([chest + side * (s * 0.07) + [0, 0.02, 0], shoulder(s), chest + [0, -0.42, 0]], [0.024, 0.032, 0.02], bone) }
        return m
    }

    private static func vertebra() -> SolidMesh {
        var m = SolidMesh()
        m.tube([[0, 0, -0.034], [0, 0, 0], [0, 0, 0.034]], [0.046, 0.034, 0.046], bone, sides: 12, smooth: 3)
        m.tube([[0, 0.025, 0], [0, 0.085, -0.012], [0, 0.125, -0.030]], [0.020, 0.015, 0.018], bone, sides: 8, smooth: 3)
        for s in [Float(-1), 1] { m.tube([[0, 0, 0], [s * 0.075, -0.012, -0.012]], [0.018, 0.010], boneDark, sides: 8, smooth: 1) }
        return m
    }

    /// Egy bordapár: az origó a gerincen, a sík merőleges rá.
    private static func rib() -> SolidMesh {
        var m = SolidMesh()
        for s in [Float(-1), 1] {
            m.tube([[s * 0.03, -0.01, 0], [s * 0.19, -0.05, -0.01], [s * 0.27, -0.23, 0], [s * 0.23, -0.42, 0.025], [s * 0.08, -0.53, 0.055]],
                   [0.026, 0.025, 0.022, 0.019, 0.009], bone, sides: 10)
        }
        return m
    }

    /// A koponya: az origó a nyakszirtnél, az orra +z felé.
    private static func skull() -> SolidMesh {
        var m = SolidMesh()
        m.blob([
            .ball([0, 0.045, 0.12], 0.14, stretch: [1.0, 0.92, 1.05], bone), .limb([0, 0.035, 0.20], [0, 0.015, 0.50], 0.112, 0.078, bone),
            .ball([0, 0.04, 0.50], 0.068, stretch: [1.1, 0.95, 1], bone), .ball([-0.10, -0.02, 0.09], 0.058, stretch: [0.8, 1.15, 1], bone),
            .ball([0.10, -0.02, 0.09], 0.058, stretch: [0.8, 1.15, 1], bone), .limb([-0.088, 0.15, 0.14], [-0.075, 0.125, 0.31], 0.036, 0.026, boneDark),
            .limb([0.088, 0.15, 0.14], [0.075, 0.125, 0.31], 0.036, 0.026, boneDark),
        ], blend: 0.035, cell: 0.0105)
        for s in [Float(-1), 1] {
            m.ball([s * 0.090, 0.085, 0.245], [0.052, 0.062, 0.060], hole)
            m.ring([s * 0.108, 0.088, 0.262], normal: [s * 0.65, 0.12, 0.75], radius: 0.059, thickness: 0.014, bone)
            // Ablakok a pofacsonton és orrlyuk.
            m.ball([s * 0.095, 0.020, 0.355], [0.016, 0.034, 0.058], hole)
            m.ball([s * 0.128, 0.010, 0.11], [0.014, 0.048, 0.030], hole)
            m.ball([s * 0.047, 0.070, 0.525], [0.022, 0.018, 0.030], hole)
            for i in 0..<5 {
                let k = Float(i) / 4, z = 0.23 + k * 0.30, x = s * (0.094 - 0.040 * k), long: Float = i % 2 == 0 ? 0.080 : 0.056
                m.tube([[x, -0.045, z], [x * 1.03, -0.045 - long * 0.6, z + 0.004], [x * 0.98, -0.050 - long, z - 0.008]], [0.017, 0.011, 0.002], tooth, sides: 8, smooth: 3)
            }
        }
        return m
    }

    /// Az alsó állkapocs: az origó a forgáspont.
    private static func jaw() -> SolidMesh {
        var m = SolidMesh()
        m.blob([
            .limb([-0.092, 0.01, 0.0], [-0.056, -0.075, 0.40], 0.040, 0.030, bone), .limb([0.092, 0.01, 0.0], [0.056, -0.075, 0.40], 0.040, 0.030, bone),
            .limb([-0.056, -0.075, 0.40], [0, -0.072, 0.47], 0.030, 0.034, bone), .limb([0.056, -0.075, 0.40], [0, -0.072, 0.47], 0.030, 0.034, bone),
        ], blend: 0.03, cell: 0.008)
        for s in [Float(-1), 1] {
            m.ball([s * 0.108, -0.014, 0.08], [0.012, 0.018, 0.045], hole)
            for i in 0..<4 {
                let k = Float(i) / 3, z = 0.20 + k * 0.23, x = s * (0.072 - 0.030 * k), y = -0.035 - 0.030 * k
                m.tube([[x, y, z], [x, y + (i % 2 == 0 ? 0.075 : 0.055), z + 0.006]], [0.015, 0.002], tooth, sides: 8, smooth: 2)
            }
        }
        return m
    }

    /// Az origóból lefelé nyúló, mulatságosan rövid mellső láb.
    private static func arm() -> SolidMesh {
        var m = SolidMesh()
        m.tube([.zero, [0, -0.13, -0.035]], [0.032, 0.024], bone, smooth: 2)
        m.ball([0, -0.135, -0.035], 0.033, boneDark)
        m.tube([[0, -0.135, -0.035], [0, -0.25, 0.04]], [0.023, 0.019], bone, smooth: 2)
        for s in [Float(-1), 1] {
            m.tube([[0, -0.25, 0.04], [s * 0.032, -0.30, 0.05], [s * 0.044, -0.335, 0.085], [s * 0.040, -0.335, 0.115]], [0.014, 0.012, 0.009, 0.002], boneDark, sides: 8)
        }
        return m
    }

    /// Hátsó láb: az origó a csípőízület, a talp a talapzaton.
    private static func leg() -> SolidMesh {
        var m = SolidMesh()
        let knee: V3 = [0, -0.40, 0.21], ankle: V3 = [0, -0.76, -0.07], foot: V3 = [0, -0.94, 0.05]
        m.tube([.zero, knee * 0.5, knee], [0.072, 0.045, 0.062], bone)
        m.ball(.zero, 0.082, boneDark)
        m.ball(knee, 0.068, boneDark)
        m.tube([knee, (knee + ankle) / 2, ankle], [0.050, 0.033, 0.045], bone)
        m.tube([knee + [0.045, -0.02, -0.01], ankle + [0.035, 0.02, 0.01]], [0.016], boneDark, smooth: 1)
        m.ball(ankle, 0.050, boneDark)
        for x in [Float(-0.035), 0, 0.035] { m.tube([ankle, foot + [x, 0, 0]], [0.026, 0.023], bone, smooth: 1) }
        for x in [Float(-1), 0, 1] {
            let toe = foot + [x * 0.11, -0.015, 0.14 - abs(x) * 0.03]
            m.tube([foot + [x * 0.03, 0, 0], (foot + toe) / 2 + [0, 0.02, 0], toe], [0.028, 0.024, 0.021], bone)
            m.tube([toe, toe + [x * 0.025, 0.004, 0.055], toe + [x * 0.035, -0.028, 0.085]], [0.020, 0.013, 0.002], hole, sides: 9)
        }
        return m
    }

    /// Függő repülőgyík-csontváz a háttérben, az origó a felfüggesztés.
    private static func pterosaur() -> SolidMesh {
        var m = SolidMesh()
        let wire = Paint(0x8D8578, rough: 0.4, metal: 0.8)
        for x in [Float(-0.2), 0.2] { m.rod([x, 0, 0], [x * 1.2, -0.42, 0], 0.003, wire) }
        for s in [Float(-1), 1] {
            m.tube([[0, -0.50, 0], [s * 0.20, -0.42, 0], [s * 0.34, -0.47, 0], [s * 0.66, -0.36, 0]], [0.022, 0.016, 0.012, 0.004], bone, sides: 9)
            for (a, b) in [(V3(0.20, -0.42, 0), V3(0.26, -0.62, 0)), ([0.34, -0.47, 0], [0.47, -0.60, 0])] {
                m.rod([s * a.x, a.y, 0], [s * b.x, b.y, 0], 0.006, boneDark)
            }
            m.slab(s > 0 ? [[0.04, -0.53], [0.26, -0.62], [0.47, -0.60], [0.64, -0.37], [0.34, -0.47], [0.20, -0.43]]
                         : [[-0.04, -0.53], [-0.20, -0.43], [-0.34, -0.47], [-0.64, -0.37], [-0.47, -0.60], [-0.26, -0.62]],
                   z: -0.012, depth: 0.004, Paint(0xB58A58, rough: 0.9, pattern: .weave))
        }
        m.tube([[0, -0.46, 0], [0, -0.66, 0]], [0.030, 0.012], bone)
        m.tube([[0, -0.47, 0.01], [0, -0.40, 0.08], [0.02, -0.38, 0.12]], [0.014, 0.016], bone)
        m.tube([[0.02, -0.38, 0.12], [0.20, -0.44, 0.18]], [0.034, 0.004], bone, smooth: 1)
        m.tube([[0.02, -0.38, 0.12], [-0.10, -0.31, 0.08]], [0.020, 0.003], boneDark, smooth: 1)
        m.ball([0.045, -0.375, 0.152], 0.012, hole)
        return m
    }

    // MARK: A kis dinó és a tojás

    private static let nest: V3 = [1.03, 0.66, -1.70], crate: V3 = [0.30, 0, -2.45]

    /// Az alsó héj, cikcakkos peremmel; az origó az alja.
    private static func shellLow() -> SolidMesh {
        var m = SolidMesh()
        let shell = Paint(0xF4E9CF, rough: 0.35), spot = Paint(0x7FAE8C, rough: 0.4)
        m.lathe(.zero, [[0, 0], [0.075, 0.008], [0.125, 0.045], [0.148, 0.10], [0.150, 0.140]], shell)
        m.lathe(.zero, [[0.140, 0.140], [0.135, 0.095], [0.08, 0.035], [0, 0.028]], Paint(0xD9C9A5, rough: 0.8))
        teeth(&m, y: 0.140, up: 1, shell)
        for (a, y, r) in [(Float(1.2), Float(0.085), Float(0.026)), (2.0, 0.06, 0.017), (0.4, 0.105, 0.018), (2.7, 0.10, 0.022)] {
            m.ball([cos(a) * 0.138, y, sin(a) * 0.138], r, spot)
        }
        return m
    }

    private static func teeth(_ m: inout SolidMesh, y: Float, up: Float, _ paint: Paint) {
        for i in 0..<14 {
            let a = Float(i) / 14 * 2 * .pi, step = Float.pi / 14
            let p = { (b: Float, h: Float) -> V3 in [cos(b) * 0.147, y + h * up, sin(b) * 0.147] }
            m.tube([p(a - step * 0.6, 0), p(a, 0.030), p(a + step * 0.6, 0)], [0.009, 0.004, 0.009], paint, sides: 6, smooth: 1)
        }
    }

    /// A felső héj: az origó a pereme közepe.
    private static func shellCap() -> SolidMesh {
        var m = SolidMesh()
        let shell = Paint(0xF4E9CF, rough: 0.35), spot = Paint(0x7FAE8C, rough: 0.4)
        m.lathe(.zero, [[0.151, 0], [0.140, 0.055], [0.108, 0.108], [0.055, 0.148], [0, 0.158]], shell)
        teeth(&m, y: 0, up: -1, shell)
        for (a, y, r) in [(Float(1.6), Float(0.07), Float(0.028)), (0.6, 0.045, 0.017), (2.5, 0.10, 0.018)] {
            let w: Float = y > 0.09 ? 0.108 : 0.128
            m.ball([cos(a) * w, y, sin(a) * w], r, spot)
        }
        return m
    }

    private static func babyBody() -> SolidMesh {
        var m = SolidMesh()
        m.blob([.ball([0, 0.075, 0], 0.070, stretch: [1, 1.15, 0.95], green), .ball([0, 0.07, 0.038], 0.047, stretch: [1, 1.25, 0.8], belly),
                .limb([0, 0.10, 0], [0, 0.19, 0.012], 0.043, 0.042, green), .limb([0, 0.045, -0.05], [0, 0.02, -0.12], 0.035, 0.008, green),
                .ball([-0.048, 0.015, 0.035], 0.030, stretch: [1, 0.7, 1.5], green), .ball([0.048, 0.015, 0.035], 0.030, stretch: [1, 0.7, 1.5], green),
                .limb([-0.055, 0.115, 0.02], [-0.095, 0.085, 0.085], 0.020, 0.014, green), .limb([0.055, 0.115, 0.02], [0.095, 0.085, 0.085], 0.020, 0.014, green)],
               blend: 0.02, cell: 0.0065)
        return m
    }

    private static func babyHead() -> SolidMesh {
        var m = SolidMesh()
        m.blob([.ball([0, 0.02, 0], 0.074, stretch: [1.05, 0.95, 0.95], green), .limb([0, -0.008, 0.04], [0, -0.014, 0.10], 0.046, 0.033, green),
                .ball([0, -0.030, 0.07], 0.030, stretch: [1.1, 0.7, 1.2], belly)], blend: 0.022, cell: 0.0055)
        for s in [Float(-1), 1] {
            m.ball([s * 0.016, 0.006, 0.130], 0.006, hole)
            m.ball([s * 0.050, -0.020, 0.086], [0.012, 0.008, 0.008], Paint(0xF08A80, rough: 0.6))
        }
        m.tube([[-0.030, -0.030, 0.108], [0, -0.040, 0.128], [0.030, -0.030, 0.108]], [0.0038], Paint(0x2F4A1E, rough: 0.8), sides: 6)
        for (y, z) in [(Float(0.098), Float(0)), (0.082, -0.042), (0.048, -0.068)] {
            m.tube([[0, y - 0.015, z], [0, y + 0.028, z - 0.012]], [0.018, 0.003], Paint(0xF2A63A, rough: 0.5), sides: 8, smooth: 1)
        }
        return m
    }

    private static func mallet() -> SolidMesh {
        var m = SolidMesh()
        m.rod(.zero, [0, 0, 0.21], 0.008, Paint(0xD9A860, rough: 0.4, pattern: .wood))
        m.ball([0, 0, 0.22], 0.028, Paint(0xE8382F, rough: 0.25))
        return m
    }

    // MARK: A bagoly

    private static let perch: V3 = [-1.17, 0.80, -1.78]
    private static let feather = Paint(0x9C6B42, rough: 0.95, pattern: .fur, scale: 0.35), down = Paint(0xF0DDB8, rough: 0.95, pattern: .fur, scale: 0.25)

    private static func owlBody() -> SolidMesh {
        var m = SolidMesh()
        m.blob([.ball([0, 0.15, 0], 0.125, stretch: [1, 1.2, 0.92], feather), .ball([0, 0.135, 0.055], 0.092, stretch: [1, 1.25, 0.8], down),
                .limb([0, 0.07, -0.08], [0, 0.0, -0.17], 0.045, 0.022, feather)], blend: 0.04, cell: 0.016)
        return m
    }

    private static func owlHead() -> SolidMesh {
        var m = SolidMesh()
        m.blob([.ball([0, 0.06, 0], 0.118, stretch: [1.12, 0.95, 0.92], feather),
                .limb([-0.085, 0.13, 0], [-0.13, 0.205, -0.01], 0.038, 0.008, feather), .limb([0.085, 0.13, 0], [0.13, 0.205, -0.01], 0.038, 0.008, feather)],
               blend: 0.03, cell: 0.0125)
        return m
    }

    /// Arctányér és csőr, szőr nélkül.
    private static func owlFace() -> SolidMesh {
        var m = SolidMesh()
        for s in [Float(-1), 1] {
            m.ball([s * 0.053, 0.060, 0.102], [0.066, 0.068, 0.022], Paint(0xF6E7C6, rough: 0.8))
            m.ring([s * 0.053, 0.062, 0.116], normal: [s * 0.15, 0, 1], radius: 0.052, thickness: 0.006, Paint(0x6E4526, rough: 0.8))
        }
        m.tube([[0, 0.040, 0.128], [0, 0.015, 0.155], [0, -0.012, 0.150]], [0.020, 0.014, 0.002], Paint(0xF09A24, rough: 0.35))
        return m
    }

    private static func owlCap() -> SolidMesh {
        var m = SolidMesh()
        let navy = Paint(0x1F3A6E, rough: 0.7, pattern: .weave)
        m.lathe(.zero, [[0, 0], [0.092, 0], [0.096, 0.030], [0.122, 0.070], [0.108, 0.088], [0, 0.098]], navy)
        m.ring([0, 0.022, 0], radius: 0.097, thickness: 0.010, gold)
        m.lathe([0, 0.002, 0.085], [[0, 0], [0.060, 0], [0.058, 0.010], [0, 0.012]], Paint(0x0E1830, rough: 0.15))
        m.ball([0, 0.052, 0.110], [0.022, 0.022, 0.010], gold)
        return m
    }

    /// Szárny: az origó a vállánál, lefelé lóg.
    private static func owlWing() -> SolidMesh {
        var m = SolidMesh()
        m.blob([.ball([0, -0.085, 0], 0.090, stretch: [0.42, 1.2, 0.85], feather), .limb([0, -0.14, -0.01], [0, -0.23, -0.05], 0.028, 0.006, feather)],
               blend: 0.03, cell: 0.013)
        return m
    }

    // MARK: A birka

    private static let wool = Paint(0xFBF6EA, rough: 0.95, pattern: .fur, scale: 0), coal = Paint(0x3A302C, rough: 0.7)

    private static func sheepBody() -> SolidMesh {
        var m = SolidMesh()
        var lumps: [SolidMesh.Lump] = [.ball(.zero, 0.072, stretch: [1.3, 1, 0.55], wool)]
        for i in 0..<9 {
            let a = Float(i) / 9 * 2 * .pi
            lumps.append(.ball([cos(a) * 0.082, sin(a) * 0.055, 0], 0.033, stretch: [1, 1, 0.75], wool))
        }
        m.blob(lumps, blend: 0.02, cell: 0.0105)
        return m
    }

    private static func sheepHead() -> SolidMesh {
        var m = SolidMesh()
        m.ball([0.01, 0, 0], [0.040, 0.048, 0.034], coal)
        for s in [Float(-1), 1] {
            m.ball([0.01 + s * 0.045, 0.008, -0.004], [0.022, 0.011, 0.010], coal)
            m.ball([0.01 + s * 0.016, 0.010, 0.032], 0.0125, Paint(0xFFFFFF, rough: 0.2, glow: 0.2))
            m.ball([0.01 + s * 0.016, 0.009, 0.043], 0.0062, Paint(0x050505, rough: 0.1))
        }
        m.ball([0.01, 0.044, 0.004], [0.030, 0.020, 0.026], wool)
        m.ball([0.01, -0.020, 0.032], [0.014, 0.007, 0.006], Paint(0xE89098, rough: 0.5))
        return m
    }

    private static func sheepLeg() -> SolidMesh {
        var m = SolidMesh()
        m.tube([.zero, [0, -0.085, 0]], [0.012, 0.010], coal, sides: 8, smooth: 1)
        return m
    }

    // MARK: A terem

    private static let art: V3 = [0, 2.30, -4.86], frames: [Float] = [-0.50, 0.50]

    private static func interior() -> SolidMesh {
        var m = SolidMesh()
        m.shell(wall: Paint(0x7A2632, rough: 0.85, pattern: .stripes, scale: 0.22), floor: Paint(0xD8CCB8, rough: 0.16, pattern: .marble),
                ceiling: Paint(0xEFE3CC, rough: 0.95), skirting: Paint(0x3A2418, rough: 0.35, pattern: .marble))
        floorInlay(&m)
        wainscot(&m)
        paintings(&m)
        plinth(&m)
        cases(&m)
        eggStand(&m)
        owlPerch(&m)
        cordon(&m)
        cleaning(&m)
        lamps(&m)
        return m
    }

    private static func floorInlay(_ m: inout SolidMesh) {
        let dark = Paint(0x5E3B34, rough: 0.14, pattern: .marble)
        for i in -5...5 {
            m.box([Float(i) * 0.78, 0.001, -2.5], [0.035, 0.004, 4.8], dark, round: 0.001)
        }
        for k in 0..<7 { m.box([0, 0.0015, -0.55 - Float(k) * 0.72], [8.6, 0.004, 0.035], dark, round: 0.001) }
        for i in -5...4 {
            for k in 0..<6 where (i + k) % 2 == 0 {
                m.box([Float(i) * 0.78 + 0.39, 0.002, -0.91 - Float(k) * 0.72], [0.16, 0.004, 0.16], dark, round: 0.001)
            }
        }
    }

    private static func wainscot(_ m: inout SolidMesh) {
        let panel = Paint(0x4A2A1A, rough: 0.4, pattern: .wood)
        m.box([0, 0.48, -4.885], [8.6, 0.96, 0.03], panel)
        m.box([0, 0.99, -4.86], [8.6, 0.06, 0.07], gold, round: 0.02)
        for i in -5...5 {
            let x = Float(i) * 0.72
            for s in [Float(-1), 1] {
                m.box([x + s * 0.26, 0.52, -4.86], [0.025, 0.62, 0.02], walnut)
                m.box([x, 0.52 + s * 0.31, -4.86], [0.545, 0.025, 0.02], walnut)
            }
        }
        // Féloszlopok, fent párkány.
        let stone = Paint(0xE9DCC0, rough: 0.3, pattern: .marble)
        for x in [Float(-1.30), 1.30, -3.1, 3.1] {
            m.box([x, 1.55, -4.84], [0.22, 3.1, 0.12], stone, round: 0.03)
            m.box([x, 3.02, -4.80], [0.34, 0.16, 0.2], stone, round: 0.04)
            m.box([x, 0.09, -4.80], [0.32, 0.18, 0.2], stone, round: 0.04)
        }
        m.box([0, 3.12, -4.84], [8.6, 0.14, 0.12], stone, round: 0.04)
    }

    private static func frame(_ m: inout SolidMesh, _ c: V3, _ w: Float, _ h: Float) {
        for s in [Float(-1), 1] {
            m.box(c + [s * w / 2, 0, 0.015], [0.06, h + 0.06, 0.05], gold, round: 0.02)
            m.box(c + [0, s * h / 2, 0.015], [w + 0.06, 0.06, 0.05], gold, round: 0.02)
            for t in [Float(-1), 1] { m.ball(c + [s * w / 2, t * h / 2, 0.042], 0.030, gold) }
        }
    }

    private static func paintings(_ m: inout SolidMesh) {
        for (i, x) in frames.enumerated() {
            let c: V3 = [x, art.y, art.z]
            m.box(c, [0.68, 0.48, 0.015], Paint(i == 0 ? 0x9CCBEA : 0xF2C9A0, rough: 0.8, glow: 0.12), round: 0.002)
            let back = Paint(0x86AE5A, rough: 0.9, glow: 0.08), front = Paint(0x4F8A3E, rough: 0.9, glow: 0.08)
            m.slab([[x - 0.33, c.y - 0.23], [x + 0.33, c.y - 0.23], [x + 0.33, c.y - 0.05], [x + 0.10, c.y + 0.03], [x - 0.16, c.y - 0.04], [x - 0.33, c.y - 0.02]],
                   z: c.z + 0.011, depth: 0.004, back)
            m.slab([[x - 0.33, c.y - 0.23], [x + 0.33, c.y - 0.23], [x + 0.33, c.y - 0.13], [x, c.y - 0.085], [x - 0.33, c.y - 0.14]],
                   z: c.z + 0.015, depth: 0.004, front)
            let far: Float = i == 0 ? -0.22 : 0.22
            m.ball([x + far, c.y + 0.14, c.z + 0.012], [0.045, 0.045, 0.004], Paint(i == 0 ? 0xFFF0A0 : 0xFF9A50, rough: 0.8, glow: 0.4))
            for (dx, dy) in [(Float(0.02), Float(0.13)), (0.07, 0.145), (0.11, 0.128)] {
                m.ball([x + dx * (i == 0 ? 1 : -1), c.y + dy, c.z + 0.012], [0.040, 0.025, 0.004], Paint(0xFFFFFF, rough: 0.9, glow: 0.15))
            }
            // Fa.
            m.rod([x + far, c.y - 0.08, c.z + 0.02], [x + far, c.y + 0.01, c.z + 0.02], 0.010, walnut)
            for (dx, dy, r) in [(Float(0), Float(0.045), Float(0.05)), (-0.035, 0.02, 0.035), (0.035, 0.022, 0.038)] {
                m.ball([x + far + dx, c.y + dy, c.z + 0.022], [r, r, 0.015], Paint(0x35702F, rough: 0.9, pattern: .weave))
            }
            frame(&m, c, 0.70, 0.50)
            m.box([x, c.y - 0.325, c.z + 0.02], [0.16, 0.045, 0.012], brass, round: 0.004)
        }
        // Két nagy kőlenyomat a jobb és bal oldalon.
        for (x, seed) in [(Float(-1.85), Float(1)), (1.85, -1)] {
            let c: V3 = [x, 2.12, -4.86]
            m.box(c, [0.62, 0.62, 0.03], Paint(0xB7A488, rough: 0.9, pattern: .concrete), round: 0.008)
            frame(&m, c, 0.64, 0.64)
            if seed > 0 { ammonite(&m, at: c + [0, 0, 0.035], 0.23, facing: 0) } else { fish(&m, at: c + [0, 0, 0.03]) }
        }
    }

    private static func fish(_ m: inout SolidMesh, at c: V3) {
        m.tube([c + [-0.20, 0, 0], c + [0.0, 0.02, 0], c + [0.16, 0, 0]], [0.012, 0.010, 0.006], bone, sides: 8)
        m.ball(c + [-0.20, 0, 0], [0.075, 0.062, 0.015], bone)
        m.ball(c + [-0.215, 0.015, 0.016], 0.013, hole)
        for i in 0..<8 {
            let x = -0.12 + Float(i) * 0.033, long = 0.11 - Float(i) * 0.009
            for s in [Float(-1), 1] { m.tube([c + [x, 0, 0], c + [x + 0.025, s * long, 0]], [0.006, 0.002], bone, sides: 7, smooth: 1) }
        }
        for s in [Float(-1), 1] { m.tube([c + [0.16, 0, 0], c + [0.23, s * 0.075, 0]], [0.010, 0.003], bone, sides: 7, smooth: 1) }
    }

    /// Csigavonalban táguló ház, bordákkal.
    private static func ammonite(_ m: inout SolidMesh, at c: V3, _ r: Float, facing: Float) {
        var spiral = SolidMesh()
        var points: [V3] = [], radii: [Float] = []
        for i in 0...40 {
            let a = Float(i) / 40 * 2.6 * 2 * .pi, grow = exp((a - 2.6 * 2 * .pi) * 0.17)
            points.append([cos(a) * r * 0.74 * grow, sin(a) * r * 0.74 * grow, 0])
            radii.append(r * 0.28 * grow)
        }
        spiral.tube(points, radii, Paint(0xC9824A, rough: 0.3, pattern: .marble), sides: 14, smooth: 3)
        for i in stride(from: 14, through: 38, by: 4) {
            spiral.ring(points[i], normal: points[i + 1] - points[i - 1], radius: radii[i] * 0.95, thickness: radii[i] * 0.16, Paint(0xF0D2A0, rough: 0.3))
        }
        m.add(spiral, at: move(c) * turnY(facing) * grow([1, 1, 0.55]))
    }

    private static func plinth(_ m: inout SolidMesh) {
        var base = SolidMesh()
        base.box([0, 0.05, 0], [1.45, 0.10, 1.75], Paint(0x2E2420, rough: 0.2, pattern: .marble), round: 0.02)
        base.box([0, 0.108, 0], [1.36, 0.016, 1.66], Paint(0x8B7250, rough: 0.9, pattern: .concrete), round: 0.004)
        for s in [Float(-1), 1] {
            base.box([s * 0.705, 0.105, 0], [0.025, 0.025, 1.73], brass, round: 0.008)
            base.box([0, 0.105, s * 0.855], [1.43, 0.025, 0.025], brass, round: 0.008)
        }
        m.add(base, at: move(0.22, 0, -2.90) * turnY(atan2(forward.x, forward.z)))
        // Kavicsok és tartórudak.
        var random = SplitMix64(seed: 23)
        for _ in 0..<40 {
            let p: V3 = hips + forward * Float.random(in: -0.35...0.75, using: &random) + side * Float.random(in: -0.5...0.5, using: &random)
            let r = Float.random(in: 0.012...0.035, using: &random)
            m.ball([p.x, 0.115, p.z], [r, r * 0.55, r * 0.8], Paint(0xA08B6A, rough: 0.9, pattern: .concrete), rows: 8, columns: 10)
        }
        for p in [spinePoint(0.12), spinePoint(0.72)] {
            m.rod([p.x, 0.11, p.z], p + [0, -0.03, 0], 0.012, Paint(0x2A2A2E, rough: 0.35, metal: 1))
            m.cylinder([p.x, 0.11, p.z], radius: 0.055, height: 0.022, brass)
        }
        // Alacsony zsámoly, amelyre a kicsi ünnepléskor felugrik.
        m.box(crate + [0, 0.23, 0], [0.24, 0.23, 0.24], walnut, round: 0.015)
        for y in [Float(0.13), 0.34] { m.box(crate + [0, y, 0], [0.26, 0.025, 0.26], brass, round: 0.006) }
    }

    /// Üvegtárló: talapzat, rézélek, üveg nélkül, hogy lássunk a belsejébe.
    private static func vitrine(_ m: inout SolidMesh, at p: V3, _ w: Float, _ d: Float, base: Float, top: Float) {
        m.box(p + [0, base / 2, 0], [w, base, d], walnut, round: 0.015)
        m.box(p + [0, 0.05, 0], [w + 0.04, 0.10, d + 0.04], Paint(0x2E2420, rough: 0.2, pattern: .marble), round: 0.012)
        m.box(p + [0, base + 0.012, 0], [w + 0.02, 0.025, d + 0.02], brass, round: 0.008)
        m.box(p + [0, base + 0.028, 0], [w - 0.06, 0.012, d - 0.06], velvet, round: 0.004)
        for x in [-w / 2, w / 2] {
            for z in [-d / 2, d / 2] { m.rod(p + [x, base, z], p + [x, top, z], 0.009, brass) }
            m.rod(p + [x, top, -d / 2], p + [x, top, d / 2], 0.009, brass)
        }
        for z in [-d / 2, d / 2] { m.rod(p + [-w / 2, top, z], p + [w / 2, top, z], 0.009, brass) }
    }

    private static func crystals(_ m: inout SolidMesh, at p: V3, _ hex: UInt32, seed: UInt64, size: Float) {
        var random = SplitMix64(seed: seed)
        m.ball(p, [0.11 * size, 0.04 * size, 0.09 * size], Paint(0x6B5C50, rough: 0.95, pattern: .concrete))
        for i in 0..<9 {
            var one = SolidMesh()
            let h = Float.random(in: 0.09...0.22, using: &random) * size, r = h * 0.16
            one.lathe(.zero, [[0, 0], [r, 0], [r, h * 0.7], [0, h]], Paint(hex, rough: 0.07, metal: 0.25, glow: 0.22), columns: 6)
            let a = Float(i) * 2.4, lean = i == 0 ? Float(0) : Float.random(in: 0.2...0.75, using: &random)
            m.add(one, at: move(p + [cos(a) * 0.05 * size, 0, sin(a) * 0.04 * size]) * turnY(-a) * turnZ(-lean))
        }
    }

    private static func cases(_ m: inout SolidMesh) {
        // Hátul jobbra: ammonitesz és kristályok, két szinten.
        let right: V3 = [1.62, 0, -3.95]
        vitrine(&m, at: right, 0.85, 0.42, base: 0.78, top: 1.55)
        ammonite(&m, at: right + [-0.16, 1.02, 0.02], 0.19, facing: -0.3)
        crystals(&m, at: right + [0.22, 0.83, 0.02], 0x9A6BE0, seed: 3, size: 1.2)
        crystals(&m, at: right + [0.02, 0.83, 0.12], 0x54C7C0, seed: 9, size: 0.7)
        // Hátul balra: fészek pöttyös tojásokkal.
        let left: V3 = [-1.68, 0, -3.85]
        vitrine(&m, at: left, 0.85, 0.45, base: 0.74, top: 1.48)
        for i in 0..<3 { m.ring(left + [-0.14, 0.80 + Float(i) * 0.022, 0], radius: 0.15 + Float(i) * 0.008, thickness: 0.022, Paint(0xA9793E, rough: 0.95, pattern: .weave)) }
        for (x, z, hex) in [(Float(-0.20), Float(0.02), UInt32(0xD8E8C8)), (-0.08, 0.05, 0xF2D8B0), (-0.13, -0.07, 0xC8DCEB)] {
            m.ball(left + [x, 0.89, z], [0.062, 0.085, 0.062], Paint(hex, rough: 0.3, pattern: .marble))
        }
        crystals(&m, at: left + [0.24, 0.79, 0], 0xF0A040, seed: 5, size: 0.9)
        // Középen hátul: széles, alacsony tárló csigákkal és foggal.
        let back: V3 = [0.05, 0, -4.45]
        vitrine(&m, at: back, 1.5, 0.4, base: 0.62, top: 0.98)
        for (i, x) in [Float(-0.55), -0.18, 0.55].enumerated() { ammonite(&m, at: back + [x, 0.75, 0.05], 0.10 + Float(i) * 0.012, facing: 0.2 - Float(i) * 0.2) }
        crystals(&m, at: back + [0.20, 0.66, 0.0], 0xE8688A, seed: 17, size: 0.9)
        // Pálmaszerű őspáfrány a két sarokban.
        for x in [Float(-2.3), 2.25] { fern(&m, at: [x, 0, -3.1], seed: x > 0 ? 8 : 4) }
        fern(&m, at: [1.95, 0, -2.45], seed: 12)
    }

    private static func fern(_ m: inout SolidMesh, at p: V3, seed: UInt64) {
        m.lathe(p, [[0, 0], [0.14, 0], [0.19, 0.30], [0.21, 0.34], [0.17, 0.34], [0, 0.30]], Paint(0x2F5D5A, rough: 0.25, pattern: .marble))
        var random = SplitMix64(seed: seed)
        for k in 0..<11 {
            let a = Float(k) * 2.4, long = Float.random(in: 0.55...0.95, using: &random), tilt = Float.random(in: 0.3...0.9, using: &random)
            let way: V3 = [cos(a) * tilt, 1, sin(a) * tilt], mid = p + [0, 0.3, 0] + normalize(way) * long * 0.7
            let tip = mid + [cos(a) * long * 0.45, -0.02, sin(a) * long * 0.45]
            let green = Paint(k % 3 == 0 ? 0x5E9E46 : 0x3E7E3C, rough: 0.5)
            m.tube([p + [0, 0.3, 0], mid, tip], [0.010, 0.006, 0.002], green, sides: 6)
            for j in 1...7 {
                let f = Float(j) / 8, q = f < 0.5 ? simd_mix(p + [0, 0.3, 0], mid, V3(repeating: f * 2)) : simd_mix(mid, tip, V3(repeating: f * 2 - 1))
                m.ball(q, [0.075 * (1 - f * 0.6), 0.006, 0.020], green, rows: 6, columns: 10)
            }
        }
    }

    private static func eggStand(_ m: inout SolidMesh) {
        let foot: V3 = [nest.x, 0, nest.z]
        vitrine(&m, at: foot, 0.46, 0.38, base: nest.y - 0.03, top: nest.y + 0.56)
        for i in 0..<2 { m.ring(nest + [0, Float(i) * 0.020 + 0.012, 0], radius: 0.13 + Float(i) * 0.012, thickness: 0.022, Paint(0xB98A48, rough: 0.95, pattern: .weave)) }
        m.box(foot + [0, 0.42, 0.20], [0.22, 0.09, 0.012], brass, round: 0.005)
        ammonite(&m, at: foot + [0, 0.42, 0.212], 0.035, facing: 0)
    }

    private static func owlPerch(_ m: inout SolidMesh) {
        let p: V3 = [perch.x, 0, perch.z]
        m.lathe(p, [[0, 0], [0.17, 0], [0.17, 0.03], [0.06, 0.06], [0.04, 0.09], [0, 0.09]], walnut)
        m.lathe(p, [[0.04, 0.08], [0.030, 0.40], [0.048, 0.46], [0.030, 0.52], [0.034, perch.y - 0.07]], walnut)
        m.cylinder([perch.x, perch.y - 0.08, perch.z], radius: 0.15, height: 0.035, walnut)
        m.cylinder([perch.x, perch.y - 0.045, perch.z], radius: 0.13, height: 0.045, velvet, round: 0.02)
        // Lábak: a párna peremébe kapaszkodnak.
        let claw = Paint(0xF09A24, rough: 0.4)
        for s in [Float(-1), 1] {
            for t in [Float(-1), 0, 1] {
                m.tube([perch + [s * 0.055, 0.02, 0.06], perch + [s * 0.055 + t * 0.024, 0.008, 0.130], perch + [s * 0.055 + t * 0.028, -0.025, 0.148]],
                       [0.015, 0.012, 0.004], claw, sides: 8)
            }
        }
    }

    private static func stanchion(_ m: inout SolidMesh, _ p: V3) {
        m.lathe(p, [[0, 0], [0.11, 0], [0.11, 0.018], [0.03, 0.045], [0, 0.045]], brass)
        m.rod(p, p + [0, 0.62, 0], 0.020, brass)
        m.ball(p + [0, 0.65, 0], 0.040, brass)
    }

    private static func cordon(_ m: inout SolidMesh) {
        for (a, b) in [(V3(-2.15, 0, -1.55), V3(-1.45, 0, -1.40)), ([-1.45, 0, -1.40], [-1.00, 0, -1.22]),
                       ([1.32, 0, -1.45], [1.80, 0, -1.75]), ([1.80, 0, -1.75], [2.20, 0, -2.3])] {
            stanchion(&m, a)
            stanchion(&m, b)
            let top: V3 = [0, 0.59, 0], middle = (a + b) / 2 + [0, 0.44, 0]
            m.tube([a + top, (a + top + middle) / 2 - [0, 0.025, 0], middle, (b + top + middle) / 2 - [0, 0.025, 0], b + top], [0.024], velvet, sides: 10)
        }
    }

    /// Sárga vödör felmosóval és csúszásra figyelmeztető, felirat nélküli tábla.
    private static func cleaning(_ m: inout SolidMesh) {
        let yellow = Paint(0xF7C518, rough: 0.3), black = Paint(0x1E1C1A, rough: 0.5)
        let bucket: V3 = [0.34, 0, -1.40]
        let start = m
        m = SolidMesh()
        m.lathe(bucket, [[0, 0.04], [0.115, 0.04], [0.145, 0.30], [0.158, 0.315], [0.140, 0.320], [0.125, 0.27], [0, 0.27]], yellow)
        m.ball(bucket + [0, 0.272, 0], [0.124, 0.006, 0.124], Paint(0x8FC6E0, rough: 0.03, metal: 0.3))
        for (x, z) in [(Float(-0.08), Float(0.08)), (0.08, 0.08), (-0.08, -0.08), (0.08, -0.08)] { m.ball(bucket + [x, 0.022, z], 0.022, black) }
        m.tube([bucket + [-0.15, 0.30, 0], bucket + [-0.10, 0.41, 0.07], bucket + [0.10, 0.41, 0.07], bucket + [0.15, 0.30, 0]], [0.006], Paint(0xB8BCC2, rough: 0.3, metal: 1), sides: 8)
        for i in 0..<5 {
            m.ball(bucket + [-0.04 + Float(i) * 0.022, 0.29 + Float(i % 2) * 0.015, -0.02], 0.022, Paint(0xFFFFFF, rough: 0.15, glow: 0.1))
        }
        m.rod(bucket + [0.03, 0.22, -0.03], bucket + [-0.20, 0.66, -0.12], 0.014, walnut)
        m.ball(bucket + [0.03, 0.27, -0.03], [0.07, 0.04, 0.055], Paint(0xD9D4C8, rough: 0.95, pattern: .weave))
        // Kisebbre véve, hogy ne takarja a csontvázat.
        let kit = m
        m = start
        m.add(kit, at: move(bucket) * grow(0.72) * move(-bucket))
        // Háromszög tábla: vízcsepp és hullámvonal.
        var sign = SolidMesh()
        sign.slab([[-0.14, 0], [0.14, 0], [0.085, 0.40], [-0.085, 0.40]], z: 0, depth: 0.018, yellow)
        sign.slab([[-0.085, 0.14], [0.085, 0.14], [0, 0.31]], z: 0.012, depth: 0.004, black)
        sign.slab([[-0.058, 0.155], [0.058, 0.155], [0, 0.27]], z: 0.016, depth: 0.003, yellow)
        sign.ball([0, 0.188, 0.019], [0.019, 0.019, 0.004], black)
        sign.slab([[-0.015, 0.195], [0.015, 0.195], [0, 0.238]], z: 0.019, depth: 0.003, black)
        sign.tube((0...8).map { [-0.08 + Float($0) * 0.02, 0.085 + ($0 % 2 == 0 ? 0.012 : -0.012), 0.014] }, [0.007], black, sides: 7)
        sign.ring([0, 0.40, 0], normal: [0, 0, 1], radius: 0.035, thickness: 0.011, yellow)
        m.add(sign, at: move(0.04, 0.012, -1.38) * turnY(0.25) * turnX(-0.14) * grow(0.70))
        var back = SolidMesh()
        back.slab([[-0.14, 0], [0.14, 0], [0.085, 0.40], [-0.085, 0.40]], z: 0, depth: 0.018, yellow)
        m.add(back, at: move(0.02, 0.012, -1.48) * turnY(0.25) * turnX(0.2) * grow(0.70))
    }

    private static func lamps(_ m: inout SolidMesh) {
        let shade = Paint(0xFFE2B0, rough: 0.8, glow: 0.6)
        // Csillár a csontváz fölött.
        m.rod([-0.25, 3.05, -1.95], [-0.25, 3.2, -1.95], 0.01, brass)
        m.lathe([-0.25, 2.98, -1.95], [[0.26, 0], [0.22, 0.07], [0.08, 0.12], [0, 0.13]], brass)
        for k in 0..<8 {
            let a = Float(k) / 8 * 2 * .pi
            m.ball([-0.25 + cos(a) * 0.24, 2.97, -1.95 + sin(a) * 0.24], 0.034, shade)
        }
        for x in [Float(-1.30), 1.30] {
            m.rod([x, 2.02, -4.78], [x, 2.02, -4.66], 0.012, brass)
            m.lathe([x, 2.0, -4.64], [[0.02, 0], [0.085, 0.04], [0.10, 0.15], [0.092, 0.15]], shade)
            m.ball([x, 2.02, -4.77], [0.05, 0.09, 0.015], brass)
        }
    }

    // MARK: Mozgás

    private static let period = 32.0

    /// A +z irányt a `way` irányba fordítja, dőlés nélkül.
    private static func orient(_ way: V3) -> simd_float4x4 {
        turnY(atan2(way.x, way.z)) * turnX(-atan2(way.y, (way.x * way.x + way.z * way.z).squareRoot()))
    }

    private static func shoulder(_ s: Float) -> V3 { chest + side * (s * 0.19) + forward * 0.03 + [0, -0.24, 0] }

    private static func bezier(_ a: V3, _ b: V3, _ c: V3, _ d: V3, _ t: Float) -> V3 {
        let u = 1 - t, near = a * (u * u * u) + b * (3 * u * u * t)
        return near + c * (3 * u * t * t) + d * (t * t * t)
    }

    static func pose(_ now: RoomMoment) -> [SolidInstance] {
        let t = loop(now.time, every: period), pace: Float = now.isCalm ? 0.4 : 1, party = now.party
        var all = [SolidInstance(part: Part.room.rawValue)]
        func put(_ part: Part, _ model: simd_float4x4, tint: V4 = [1, 1, 1, 0]) { all.append(SolidInstance(part: part.rawValue, model: model, tint: tint)) }

        // Mennyire mer mozogni a csontváz: ha nem figyelik, bármikor; mosás közben minden második körben nem bírja tovább, és tüsszent.
        let itch = during(loop(now.time, every: 2 * period), 2, 24, soft: 1.5)
        let sneak = max(ease(0.1, 0.95, 1 - now.attention), itch) * (1 - party)

        // A tüsszentés: 5-től gyűlik, 8-nál kitör; 8,2-nél leesik az állkapocs, 18-nál kerül vissza.
        let inhale = ease(5.2, 7.9, t) * (1 - ease(8.0, 8.25, t))
        let burst = ease(8.0, 8.25, t) * (1 - ease(8.7, 9.6, t))
        let fallen = ease(8.15, 9.0, t), flicked = ease(17.2, 18.2, t)
        let lookDown = during(t, 9.3, 15.6, soft: 0.8)
        let reaching = during(t, 11.4, 15.2, soft: 0.7)
        let tailOut = during(t, 14.8, 19.4, soft: 1.8)
        let proud = during(t, 18.6, 22.5, soft: 0.6)

        let beat = swing(now.time, 1.05), beat2 = swing(now.time, 2.1)
        let dance: V3 = [beat2 * 0.05, abs(beat) * 0.07, 0] * (party * pace)
        let breathe: V3 = [0, swing(now.time, 4.2) * 0.006 * pace, 0]
        let lean: V3 = [-0.07, -0.07, 0.07]
        let strained = lean * (reaching * sneak)
        let body = move(dance + breathe * sneak + strained)
        put(.spine, body)

        // Bordák; ünnepléskor sorban felderengenek, ahogy a kicsi üti őket.
        for i in 0..<7 {
            let k = 0.14 + Float(i) * 0.13, p = spinePoint(k), size = 0.74 + 0.30 * sin(Float(i + 1) / 8 * .pi)
            let note = max(0, swing(now.time, 1.4, -Double(i) / 7))
            put(.rib, body * move(p) * orient(spinePoint(k + 0.05) - spinePoint(k - 0.05)) * turnX(party * swing(now.time, 1.4, -Double(i) / 7) * 0.07 * pace) * grow(size),
                tint: [1, 1, 1, party * note * note * 0.3])
        }

        // A fej: alapállásban oldalra néz; sunyin a néző felé fordul és körülnéz.
        let around = swing(now.time, 9.7) * 0.55 + swing(now.time, 5.1) * 0.12
        var yaw: Float = -0.78, pitch: Float = 0.07, roll: Float = 0
        var head: V3 = [-0.46, 1.60, -2.44]
        yaw += sneak * (0.56 + around * pace * (1 - lookDown) * (1 - inhale) * (1 - burst))
        pitch += sneak * (0.02 + swing(now.time, 6.3) * 0.05 * pace)
        roll += sneak * swing(now.time, 7.9) * 0.10 * pace
        // Orrát rángatja, hátrahajol, majd nagyot tüsszent.
        roll += sneak * inhale * swing(now.time, 0.42) * 0.05 * pace
        pitch += sneak * (-0.42 * inhale * (0.4 + 0.6 * pace) + 0.55 * burst * pace)
        head += V3(0.0, 0.10 * inhale, -0.08 * inhale) * (sneak * pace)
        head += V3(0.02, -0.14, 0.10) * (burst * sneak * pace)
        // Lenéz az állkapcsára, fejcsóválva sóhajt.
        pitch += sneak * lookDown * (0.42 + during(t, 13.6, 15.4) * 0.12)
        yaw += sneak * (lookDown * (-0.25) + during(t, 13.8, 15.4) * swing(now.time, 0.9) * 0.14 * pace)
        head += V3(0, -0.14, 0.02) * (lookDown * sneak) + strained
        // Büszkén felszegi.
        pitch -= sneak * proud * 0.20
        roll += sneak * proud * swing(now.time, 1.6) * 0.10 * pace
        // Tánc.
        yaw += party * (0.85 + beat2 * 0.35 * pace)
        pitch += party * (beat * 0.18 * pace - 0.05)
        roll += party * beat2 * 0.28 * pace
        head += dance * 1.8

        // A nyak csigolyái a vállból a fejig.
        let headM = move(head) * turnY(yaw) * turnX(pitch) * turnZ(roll) * grow(1.36)
        let root = chest + dance + breathe * sneak + strained
        let back = headM * V4(0, -0.01, 0.02, 1), neckEnd = V3(back.x, back.y, back.z)
        let lift = root + forward * 0.16 + [0, 0.40, 0]
        let behind = neckEnd - normalize(V3(sin(yaw), 0, cos(yaw))) * 0.18 + [0, -0.04, 0]
        for i in 1...8 {
            let k = Float(i) / 8.5
            let p = bezier(root, lift, behind, neckEnd, k)
            let way = bezier(root, lift, behind, neckEnd, k + 0.04) - bezier(root, lift, behind, neckEnd, k - 0.04)
            put(.vertebra, move(p) * orient(way) * grow(1.08 - k * 0.22))
        }
        put(.skull, headM)

        // Az állkapocs: tüsszentéskor kinyílik, leesik, a farok pöccinti vissza.
        let chatter = sneak * (proud * max(0, swing(now.time, 0.55)) * 0.28 * pace + inhale * 0.30)
        let open = 0.10 + chatter + party * (0.22 + beat * 0.2) * pace
        let hinge = headM * move(0, -0.072, 0.075) * turnX(open)
        let floorSpot: V3 = [-0.62, 0.21, -1.72]
        let lying = move(floorSpot) * turnY(0.55) * turnZ(0.10) * turnX(-0.14) * grow(1.36)
        let off = sneak * fallen * (1 - flicked)
        var jawM = hinge
        if off > 0.0001 {
            let from = hinge.place, to = floorSpot
            var place = from + (to - from) * off
            // Esés után pattan egyet; vissza magas ívben, pörögve repül.
            place.y += (sin(ease(9.0, 9.7, t) * .pi) * 0.10 + sin(flicked * .pi) * 0.55) * sneak * pace
            let spin = (sin(fallen * .pi) * 0.7 - sin(flicked * .pi) * 2.0 * pace) * sneak
            var turned = simd_float4x4(simd_slerp(simd_quatf(rotation(hinge)), simd_quatf(rotation(lying)), off)) * turnX(spin)
            turned.columns.3 = V4(place, 1)
            jawM = turned * grow(1.36)
        }
        put(.jaw, jawM)

        // Szemek a koponyán: figyelve csak apró, leső szempár; sunyítva nagyra nyílik.
        let idle: V3 = [swing(now.time, 7.3) * 0.9, 1.2 + swing(now.time, 4.9) * 0.3, 0.8]
        var gaze = simd_mix(idle, now.focus, V3(repeating: now.attention))
        gaze = simd_mix(gaze, floorSpot, V3(repeating: lookDown * sneak))
        gaze = simd_mix(gaze, [0, 1.45, 4], V3(repeating: max(party, proud * sneak)))
        let blink = max(during(loop(now.time, every: 5.3), 0.3, 0.55, soft: 0.12), max(burst * sneak, during(t, 20.3, 20.8, soft: 0.18) * sneak))
        let wide = 0.86 + 0.14 * sneak + 0.25 * party + 0.15 * inhale * sneak
        for s in [Float(-1), 1] {
            let eye = headM * move([s * 0.098, 0.090, 0.270])
            let local = eye.inverse * V4(gaze, 1), way = normalize(V3(local.x + s * 0.3, local.y, max(1.4, local.z)))
            put(.socketEye, eye * grow([wide, wide * (1 - 0.93 * blink), wide]))
            put(.pupil, eye * move(way * (0.043 * wide)) * grow([wide, max(0.05, wide * (1 - blink)), wide * 0.7]))
        }

        // Rövid karok: a közelebbi az állkapocs felé nyúlik, de sehogy sem éri el.
        for s in [Float(-1), 1] {
            let from = shoulder(s) + dance + breathe * sneak + strained
            let rest = normalize(forward * 0.55 + [0, -0.85, 0] + side * (s * 0.12))
            let toJaw = normalize(floorSpot - from)
            let strain = reaching * sneak * (s > 0 ? 1 : 0.4)
            let wave = normalize(side * (s * 0.8) + forward * 0.3 + [0, 0.35 + beat * 0.6 * s * pace, 0])
            var way = simd_mix(rest, toJaw + [0, swing(now.time, 0.55) * 0.12 * pace, 0], V3(repeating: strain))
            way = simd_mix(way, wave, V3(repeating: party))
            let stretch = 1.15 + strain * (0.55 + swing(now.time, 1.1) * 0.14 * pace)
            put(.arm, move(from) * reach(way) * grow([1.3, stretch, 1.3]))
        }

        // Lábak: ünnepléskor felváltva emelgeti.
        for s in [Float(-1), 1] {
            let step = max(0, beat2 * s) * party * pace
            let at = hips + side * (s * 0.17) + [0, -0.04 + step * 0.14, 0] + forward * (s > 0 ? 0.04 : -0.14)
            put(.leg, move(at) * orient(forward) * turnX(-step * 0.25))
        }

        // Farok: a csípőtől ívben; előrecsap az állkapocs alá, és fellöki.
        let whip = tailOut * sneak
        let start = hips + dance
        let wag: V3 = side * (swing(now.time, 3.1) * 0.10 * pace * (1 - whip)) + [0, party * abs(beat) * 0.25 * pace, 0]
        let c1 = simd_mix(start - forward * 0.60 + [0, 0.02, 0], [1.45, 0.55, -2.75], V3(repeating: whip))
        let c2 = simd_mix(V3(1.50, 0.45, -3.10) + wag, [0.45, 0.10, -1.55], V3(repeating: whip))
        let flick: Float = sin(ease(17.0, 17.7, t) * .pi) * sneak
        let tip = simd_mix(V3(1.50, 1.05, -2.45) + wag * 2.4, floorSpot + [0.10, -0.02, 0.02], V3(repeating: whip)) + [0, 0.45 * flick * pace, 0]
        let count = 24
        for i in 1...count {
            let k = Float(i) / Float(count), a = bezier(start, c1, c2, tip, k - 1 / Float(count)), b = bezier(start, c1, c2, tip, k)
            let size = 1.05 - 0.80 * k, long = max(0.3, length(b - a) / 0.072)
            put(.vertebra, move(b) * orient(b - a) * grow([size, size, min(2.4, long)]))
        }

        // Porfelhő az orra elől.
        let puff = ease(8.05, 9.7, t) - ease(10.5, 11.5, t)
        // Rögzített pontból száll: a fej a tüsszentéskor túl gyorsan mozog.
        let nose: V3 = [-0.62, 1.22, -1.78]
        for i in 0..<30 {
            let a = Float(i) * 2.4, spread = 0.07 + Float(i % 5) * 0.055
            let way: V3 = [sin(yaw) * 0.42 + cos(a) * spread, -0.12 + sin(a) * spread, cos(yaw) * 0.30 + Float(i % 4) * 0.06]
            let size = during(t, 8.05, 10.2, soft: 0.3) * sneak * (0.20 + Float(i % 4) * 0.13) * (0.6 + puff)
            put(.dust, move(nose + way * puff) * grow(max(0.001, size)))
        }

        // Repülőgyík a mennyezet alatt.
        put(.pterosaur, move(-1.30, 3.02, -3.55) * turnY(0.25 + swing(now.time, 13) * 0.35 * pace) * turnZ(swing(now.time, 4.7) * (0.04 + 0.12 * party) * pace))

        let add = { (part: Part, model: simd_float4x4, tint: V4) in put(part, model, tint: tint) }
        egg(now, pace: pace, put: add)
        owl(now, pace: pace, put: add)
        sheep(now, pace: pace, put: add)

        // Porszemek a fényben.
        var random = SplitMix64(seed: 41)
        for i in 0..<24 {
            let x = Float.random(in: -1.5...1.5, using: &random), y = Float.random(in: 0.7...2.4, using: &random), z = Float.random(in: -3.6...(-1.3), using: &random)
            let drift: V3 = [swing(now.time, 17 + Double(i % 5), Double(i) * 0.13), swing(now.time, 11 + Double(i % 7), Double(i) * 0.31), 0]
            put(.mote, move(V3(x, y, z) + drift * (0.14 * pace)))
        }
        return all
    }

    private static func rotation(_ m: simd_float4x4) -> simd_float3x3 {
        func axis(_ c: V4) -> V3 { normalize(V3(c.x, c.y, c.z)) }
        return simd_float3x3(axis(m.columns.0), axis(m.columns.1), axis(m.columns.2))
    }

    /// 23 mp-es kör: a tojás billeg, reped, a kicsi körülnéz, meglátja a csontvázat, és magára húzza a héjat.
    private static func egg(_ now: RoomMoment, pace: Float, put: (Part, simd_float4x4, V4) -> Void) {
        let t = loop(now.time, every: 23, delay: 1), party = now.party
        let up = ease(4.2, 6.2, t) * (1 - ease(12.1, 12.55, t))
        let seen = during(t, 10.6, 12.5, soft: 0.3)
        let wobble = (during(t, 1.5, 4.4) + during(t, 13, 16) * 1.3) * swing(now.time, 0.42) * 0.09 * pace * (1 - party)
        let shell = move(nest) * turnZ(wobble) * turnY(-0.2)
        put(.shellLow, shell, [1, 1, 1, 0])

        // Ünnepléskor a kicsi a ládikára ugrik.
        let jump = ease(0, 1, party)
        let home = nest + [0, -0.055 + 0.175 * up, 0], stage = crate + [0, 0.35, 0.02]
        let bob: V3 = [0, abs(swing(now.time, 0.7)) * 0.04 * party * pace, 0]
        let at = arc(home, stage, jump, lift: 0.35 * pace) + bob
        let size = (0.55 + 0.45 * max(ease(0, 0.25, up), jump)) * (1 + 0.15 * jump)
        let facing = turnY(-0.35 + (0.10 + 0.35) * jump)
        let base = move(at) * facing * grow(size)
        put(.babyBody, base, [1, 1, 1, 0])

        // Fejforgatás: jobbra, balra, aztán hátra a csontváz felé.
        let scan = during(t, 6.4, 9.9, soft: 0.8) * swing(Double(t), 2.6) * 0.8
        let turnBack = during(t, 9.7, 12.3, soft: 0.6)
        let idle: V3 = [at.x, 1.3, 1]
        var target = simd_mix(idle, now.focus, V3(repeating: now.attention * (1 - turnBack)))
        target = simd_mix(target, [-0.4, 1.7, -2.3], V3(repeating: turnBack * (1 - party)))
        let neck = base * move(0, 0.215, 0.015)
        let d = target - neck.place
        let yaw = max(-0.9, min(1.3, atan2(d.x, max(-0.2 * abs(d.x), d.z)))) * (1 - turnBack * 0.25) + scan * pace
        let head = move(neck.place) * turnY(yaw * (1 - party) + (-0.5 + swing(now.time, 1.4) * 0.3 * pace) * party)
            * turnX(-0.08 - 0.12 * seen) * turnZ(swing(now.time, 3.7) * 0.07 + party * swing(now.time, 0.7) * 0.15 * pace) * grow(size * 1.12)
        put(.babyHead, head, [1, 1, 1, 0])
        let blink = max(during(loop(now.time, every: 3.9), 0.2, 0.4, soft: 0.1), party * max(0, swing(now.time, 2.8)) * 0.8)
        let wide = 0.92 + 0.35 * seen
        for s in [Float(-1), 1] {
            let eye = head * move([s * 0.040, 0.048, 0.055])
            let local = eye.inverse * V4(target, 1), way = normalize(V3(local.x + s * 0.2, local.y, max(1.2, local.z)))
            put(.babyEye, eye * grow([wide, wide * (1 - 0.9 * blink), wide]), [1, 1, 1, 0])
            put(.babyPupil, eye * move(way * (0.028 * wide)) * grow([1 - 0.25 * seen, max(0.05, (1 - 0.25 * seen) * (1 - blink)), 0.7]), [1, 1, 1, 0])
        }

        // A sapka: a fején ül, amíg kukucskál; ijedtében a szemére, majd a fészekre húzza.
        let closed = move(nest + [0, 0.150, 0]) * turnZ(wobble * 1.6 + during(t, 3.2, 4.4) * swing(now.time, 0.3) * 0.08 * pace)
        let worn = head * move(0.004, 0.085, -0.02) * turnZ(0.14) * grow(0.66)
        let onHead = up * (1 - ease(11.9, 12.5, t))
        var cap = closed
        if onHead > 0.0001 {
            let q = simd_slerp(simd_quatf(rotation(closed)), simd_quatf(rotation(worn)), onHead)
            let size = 1 + (simd_length(V3(worn.columns.0.x, worn.columns.0.y, worn.columns.0.z)) - 1) * onHead
            cap = simd_float4x4(q)
            cap.columns.3 = V4(simd_mix(closed.place, worn.place, V3(repeating: onHead)), 1)
            cap = cap * grow(size)
        }
        // Ünnepléskor a héj a fészek mellé billen.
        let aside = move(nest + [0.13, 0.05, 0.14]) * turnZ(-1.9) * grow(0.9)
        if party > 0.001 {
            let q = simd_slerp(simd_quatf(rotation(cap)), simd_quatf(rotation(aside)), jump)
            var moved = simd_float4x4(q)
            moved.columns.3 = V4(simd_mix(cap.place, aside.place, V3(repeating: jump)), 1)
            let from = simd_length(V3(cap.columns.0.x, cap.columns.0.y, cap.columns.0.z))
            cap = moved * grow(from + (0.9 - from) * jump)
        }
        put(.shellCap, cap, [1, 1, 1, 0])

        // Ütők a bordákhoz.
        for s in [Float(-1), 1] {
            let hit = swing(now.time, 0.7, s > 0 ? 0.5 : 0)
            put(.mallet, base * move(s * 0.095, 0.085, 0.09) * turnY(s * 0.85) * turnX(-1.05 + hit * 0.35 * pace) * grow(max(0.001, ease(0.5, 1, party))), [1, 1, 1, 0])
        }
    }

    /// A teremőr 32 mp-es köre a csontvázéval együtt jár: épp a tüsszentéskor alszik, és ébredve mindig a rossz irányba néz.
    private static func owl(_ now: RoomMoment, pace: Float, put: (Part, simd_float4x4, V4) -> Void) {
        let t = loop(now.time, every: period), party = now.party
        let doze = max(during(t, 3.8, 9.4, soft: 1.4), during(t, 13.5, 19.2, soft: 1.3), during(t, 26, 29.5, soft: 1.2)) * (1 - party)
        let startled = max(during(t, 9.0, 11.6, soft: 0.25), during(t, 18.9, 21.4, soft: 0.25)) * (1 - party)
        let wrong = during(t, 9.6, 12.4, soft: 0.6) * (1 - party)
        let breath = swing(now.time, 3.1) * 0.018 * pace * (1 + doze)
        let hop = party * abs(swing(now.time, 0.9)) * 0.045 * pace + startled * sin(ease(9.0, 9.5, t) * .pi) * 0.06 * pace
        let base = move(perch + [0, hop, 0]) * turnY(0.22) * grow([1 + breath, 1 - breath * 0.5, 1 + breath])
        put(.owlBody, base, [1, 1, 1, 0])
        for s in [Float(-1), 1] {
            let flap = party * (1.0 + swing(now.time, 0.45) * 0.8 * pace) + startled * (0.9 + swing(now.time, 0.3) * 0.35 * pace)
            put(.owlWing, base * move(s * 0.122, 0.22, 0) * turnZ(s * (0.16 + flap)), [1, 1, 1, 0])
        }
        let neck = perch + [0, 0.275 + hop, 0.01]
        let idle: V3 = [perch.x + 0.6 + swing(now.time, 8.3) * 0.8, 1.2, 0.6]
        let target = simd_mix(idle, now.focus, V3(repeating: now.attention))
        let d = target - neck
        var yaw = max(-0.8, min(0.9, atan2(d.x, max(0.3, d.z))))
        // Ébredés után balra, a falra bámul.
        yaw += (-1.15 - yaw) * wrong
        yaw += party * (swing(now.time, 1.8) * 0.4 * pace)
        let head = move(neck + [0, -0.025 * doze, 0.02 * doze]) * turnY(yaw * (1 - doze) + 0.2 * doze)
            * turnX(0.30 * doze + swing(now.time, 3.1) * 0.05 * doze * pace - 0.10 * startled)
            * turnZ(0.20 * doze + swing(now.time, 5.9) * 0.04 * pace + party * swing(now.time, 0.9) * 0.2 * pace)
        put(.owlHead, head, [1, 1, 1, 0])
        put(.owlFace, head, [1, 1, 1, 0])
        let blink = max(doze, during(loop(now.time, every: 4.1), 0.2, 0.42, soft: 0.1), party * 0.55)
        for s in [Float(-1), 1] {
            let eye = head * move([s * 0.053, 0.062, 0.112])
            let local = eye.inverse * V4(target, 1), way = normalize(V3(local.x, local.y, max(0.9, local.z)))
            let wide = 1 + 0.14 * startled
            put(.owlEye, eye * grow([wide, wide, 0.7]), [1, 1, 1, 0])
            put(.owlPupil, eye * move([way.x * 0.017, way.y * 0.017, 0.030 * wide]) * grow([1 - 0.3 * startled, 1 - 0.3 * startled, 0.55]), [1, 1, 1, 0])
            // Szemhéj: felülről ereszkedik le.
            put(.owlLid, eye * move(0, 0.045 * (1 - blink), 0.012) * grow([0.60 + 0.45 * blink, max(0.02, blink * 1.04), 0.80]), [1, 1, 1, 0])
        }
        // Ijedtében a sapka a fél szemére csúszik, aztán felemelkedik.
        let slip = during(t, 10.0, 13.0, soft: 0.35) * (1 - party)
        let fly = startled * sin(ease(19.0, 19.9, t) * .pi) * pace
        put(.owlCap, head * move(0, 0.158 - 0.052 * slip + 0.14 * fly, 0.0 + 0.035 * slip) * turnZ(-0.12 - 0.30 * slip) * turnX(-0.10 + 0.22 * slip), [1, 1, 1, 0])
        // Szuszogó buborék a csőr előtt.
        let bubble = doze * (0.55 + 0.45 * swing(now.time, 3.1)) * (0.4 + 0.6 * pace)
        put(.bubble, head * move(0.035, -0.005, 0.165 + 0.035 * bubble) * grow(max(0.001, bubble * 0.8)), [1, 1, 1, 0])
    }

    /// 26 mp-es kör: a birka legel, átsétál a szomszéd képbe, onnan kinéz, majd visszaballag.
    private static func sheep(_ now: RoomMoment, pace: Float, put: (Part, simd_float4x4, V4) -> Void) {
        let t = loop(now.time, every: 26, delay: -4), party = now.party
        let walk = ease(6, 11, t) - ease(18, 23, t)
        let walking = max(during(t, 6, 11, soft: 0.5), during(t, 18, 23, soft: 0.5))
        let turned = ease(16.6, 17.8, t) - ease(24.2, 25.4, t)
        let peek = during(t, 8.0, 9.8, soft: 0.5) + during(t, 12, 14.5, soft: 0.5) + party
        let graze = max(during(t, 0.8, 5.6, soft: 0.6), during(t, 14.8, 16.4, soft: 0.4)) * (1 - party)
        let x = frames[0] - 0.08 + (frames[1] - frames[0] + 0.16) * walk
        let hop = abs(swing(Double(t), 0.8)) * 0.018 * walking * pace + abs(swing(now.time, 0.8)) * 0.07 * party * pace
        let at: V3 = [x, art.y - 0.065 + hop, art.z + 0.068]
        let base = move(at) * turnZ(swing(now.time, 0.8) * 0.06 * (walking + party) * pace)
        put(.sheepBody, base, [1, 1, 1, 0])
        let way = 1 - 2 * turned
        let chew = graze * swing(now.time, 0.7) * 0.012
        let head = base * move(0.13 * way, 0.045 - graze * 0.11 + chew, 0.035)
            * turnY((1 - min(1, peek)) * 0.7 * way) * turnZ(-graze * 0.5 * way + min(1, peek) * 0.15)
        put(.sheepHead, head * grow(1 + 0.25 * min(1, peek)), [1, 1, 1, 0])
        for (i, dx) in [Float(-0.075), -0.035, 0.04, 0.08].enumerated() {
            let step = swing(Double(t), 0.8, i % 2 == 0 ? 0 : 0.5) * 0.45 * walking * pace
            put(.sheepLeg, base * move(dx, -0.040, i % 2 == 0 ? 0.01 : -0.01) * turnZ(step), [1, 1, 1, 0])
        }
    }
}
