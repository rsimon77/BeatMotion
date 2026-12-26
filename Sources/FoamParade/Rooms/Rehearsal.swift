import BeatCore
import simd
import SolidKit

/// Próbaterem robotzenekarral, 104 BPM-re. Négykarú kenyérpirító dobol, porszívócső-nyakú gép basszusozik egy keréken,
/// lánctalpas rádió billentyűzik, a nagydobban egér alszik. A dobos akkorát üt, hogy a cintányér repülő csészealjként
/// a basszista fejére száll; a rádió túlhevül és pirítóst lő ki; a basszista felszippantja a kottát, és konfettit tüsszent.
enum Rehearsal: Room {
    static let look = RoomLook(wall: Paint.linear(0x8C4A36), floor: Paint.linear(0x5E3A24), lamp: [-0.1, 2.85, -1.75], lampColor: [1, 0.76, 0.48],
                               lights: [.init(place: [-2.1, 2.35, -4.3], color: [1.0, 0.55, 0.25], reach: 2.4),
                                        .init(place: [2.1, 2.25, -4.3], color: [1.0, 0.45, 0.50], reach: 2.4),
                                        .init(place: [0.2, 1.9, -0.8], color: [0.55, 0.42, 0.30], reach: 2.4),
                                        .init(place: [0.2, 2.2, -3.7], color: [0.75, 0.50, 0.28], reach: 2.2)])

    private enum Part: Int, CaseIterable {
        case room, toaster, eye, pupil, lid, mouth, bone, joint, grip, stick, baton, tom, kickHoop, cymbal, mouse, mouseEye, mousePaw, plug,
             bassBody, wheel, neckRing, bassHead, bass, radio, radioLid, radioEars, treads, key, needle, toast, puff, sheet,
             confettiA, confettiB, confettiC, noteA, noteB, cone, reel, pendulum, vu
    }

    // MARK: Hálók

    static func parts() -> [SolidPart] {
        Part.allCases.map { part in
            switch part {
            case .room: SolidPart(mesh: interior())
            case .toaster: SolidPart(mesh: toaster())
            case .eye: SolidPart(mesh: ball(1, Paint(0xF6F4EA, rough: 0.05, glow: 0.22)))
            case .pupil: SolidPart(mesh: pupil())
            case .lid: SolidPart(mesh: eyelid())
            case .mouth: SolidPart(mesh: mouth())
            case .bone: SolidPart(mesh: bone())
            case .joint: SolidPart(mesh: ball(0.038, chrome))
            case .grip: SolidPart(mesh: grip())
            case .stick: SolidPart(mesh: stick())
            case .baton: SolidPart(mesh: baton())
            case .tom: SolidPart(mesh: drum(radius: 1, height: 1, shell: Paint(0x1F7F86, rough: 0.2, metal: 0.4)))
            case .kickHoop: SolidPart(mesh: kickHoop())
            case .cymbal: SolidPart(mesh: cymbal())
            case .mouse: SolidPart(mesh: mouse(), fur: 0.006)
            case .mouseEye: SolidPart(mesh: mouseEye())
            case .mousePaw: SolidPart(mesh: mousePaw())
            case .plug: SolidPart(mesh: plug())
            case .bassBody: SolidPart(mesh: bassBody())
            case .wheel: SolidPart(mesh: wheel())
            case .neckRing: SolidPart(mesh: neckRing())
            case .bassHead: SolidPart(mesh: bassHead())
            case .bass: SolidPart(mesh: bassGuitar())
            case .radio: SolidPart(mesh: radio())
            case .radioLid: SolidPart(mesh: radioLid())
            case .radioEars: SolidPart(mesh: radioEar())
            case .treads: SolidPart(mesh: treads())
            case .key: SolidPart(mesh: key())
            case .needle: SolidPart(mesh: needle())
            case .toast: SolidPart(mesh: toast())
            case .puff: SolidPart(mesh: puff())
            case .sheet: SolidPart(mesh: sheet())
            case .confettiA: SolidPart(mesh: confetti(0xF4F0E4))
            case .confettiB: SolidPart(mesh: confetti(0xFFB02E))
            case .confettiC: SolidPart(mesh: confetti(0x35C4C9))
            case .noteA: SolidPart(mesh: note(0xFFC83D, double: false))
            case .noteB: SolidPart(mesh: note(0x5FE0E6, double: true))
            case .cone: SolidPart(mesh: cone())
            case .reel: SolidPart(mesh: reel())
            case .pendulum: SolidPart(mesh: pendulum())
            case .vu: SolidPart(mesh: vuNeedle())
            }
        }
    }

    private static let chrome = Paint(0xD6DAE0, rough: 0.14, metal: 1), brass = Paint(0xD2A548, rough: 0.24, metal: 1, pattern: .brushed)
    private static let black = Paint(0x17181C, rough: 0.45), rubber = Paint(0x22242A, rough: 0.75)
    private static let cream = Paint(0xE9DCC0, rough: 0.35), red = Paint(0xC4392F, rough: 0.3)
    private static let walnut = Paint(0x6B3A1E, rough: 0.3, pattern: .wood)

    private static func ball(_ r: Float, _ paint: Paint) -> SolidMesh {
        var m = SolidMesh()
        m.ball(.zero, r, paint)
        return m
    }

    /// Csavarfej, hornyokkal; a lap a +z felé néz.
    private static func screw(_ m: inout SolidMesh, _ p: V3, _ r: Float = 0.012) {
        m.ball(p, [r, r, r * 0.5], Paint(0xB9BEC6, rough: 0.25, metal: 1), rows: 8, columns: 10)
        m.box(p + [0, 0, r * 0.5], [r * 1.4, r * 0.28, r * 0.25], black, round: 0.001)
    }

    /// Lencse foglalata a robotokon.
    private static func socket(_ m: inout SolidMesh, _ p: V3, _ r: Float) {
        m.ring(p, normal: [0, 0, 1], radius: r * 1.14, thickness: r * 0.24, chrome)
        m.ring(p + [0, 0, -0.012], normal: [0, 0, 1], radius: r * 1.45, thickness: r * 0.14, black)
    }

    private static func pupil() -> SolidMesh {
        var m = SolidMesh()
        m.ball(.zero, [1, 1, 0.5], Paint(0x1E6F8E, rough: 0.05, glow: 0.2), rows: 14, columns: 20)
        m.ball([0, 0, 0.3], [0.62, 0.62, 0.35], Paint(0x06080A, rough: 0.03), rows: 12, columns: 18)
        m.ball([0.28, 0.32, 0.64], [0.2, 0.2, 0.1], Paint(0xFFFFFF, rough: 0.1, glow: 0.9), rows: 8, columns: 10)
        return m
    }

    /// Fém szemhéj: a felső éle az origóban, lefelé ereszkedik.
    private static func eyelid() -> SolidMesh {
        var m = SolidMesh()
        m.ball([0, -1, 0], [1.08, 1.02, 0.7], Paint(0xD9C7A6, rough: 0.55, metal: 0.2), rows: 14, columns: 20)
        // Szempilla a szemhéj alján.
        m.tube([[-0.9, -1.55, 0.45], [0, -1.8, 0.62], [0.9, -1.55, 0.45]], [0.09], black, sides: 6)
        return m
    }

    private static func mouth() -> SolidMesh {
        var m = SolidMesh()
        m.tube([[-0.07, 0.018, 0], [-0.035, -0.014, 0.006], [0, -0.024, 0.008], [0.035, -0.014, 0.006], [0.07, 0.018, 0]], [0.010], black, sides: 8)
        return m
    }

    /// Harmonikás karcső az origótól lefelé, egységnyi hosszan.
    private static func bone() -> SolidMesh {
        var m = SolidMesh()
        var profile: [SIMD2<Float>] = [[0, 0]]
        for i in 0...9 {
            let y = Float(i) / 9
            profile.append([i % 2 == 0 ? 0.021 : 0.030, y])
        }
        profile.append([0, 1])
        var up = SolidMesh()
        up.lathe(.zero, profile, Paint(0x8F97A3, rough: 0.28, metal: 0.9), columns: 16)
        m.add(up, at: move(0, -1, 0))
        return m
    }

    private static func grip() -> SolidMesh {
        var m = SolidMesh()
        m.ball(.zero, [0.042, 0.042, 0.042], red, rows: 12, columns: 18)
        m.ring(.zero, radius: 0.040, thickness: 0.008, chrome)
        for side in [Float(-1), 1] { m.tube([[side * 0.030, 0.012, 0], [side * 0.046, -0.025, 0.012], [side * 0.012, -0.050, 0.018]], [0.013, 0.009], chrome, sides: 8) }
        return m
    }

    private static func stick() -> SolidMesh {
        var m = SolidMesh()
        m.tube([[0, 0.08, 0], [0, -0.5, 0], [0, -1, 0]], [0.013, 0.011, 0.007], Paint(0xE3B878, rough: 0.35, pattern: .wood), sides: 8, smooth: 1)
        m.ball([0, -1, 0], [0.020, 0.030, 0.020], Paint(0xF4E2BE, rough: 0.4), rows: 8, columns: 10)
        return m
    }

    private static func baton() -> SolidMesh {
        var m = SolidMesh()
        m.rod([0, 0.04, 0], [0, -1, 0], 0.006, Paint(0xFFFFFF, rough: 0.3, glow: 0.25))
        m.ball([0, 0.02, 0], [0.022, 0.035, 0.022], Paint(0xC08A4A, rough: 0.6), rows: 8, columns: 10)
        return m
    }

    /// Álló dob egységnyi sugárral és magassággal; a teteje y = 0.
    private static func drum(radius r: Float, height h: Float, shell: Paint) -> SolidMesh {
        var m = SolidMesh()
        m.lathe([0, -h, 0], [[0, 0], [r, 0], [r, h], [0, h]], shell)
        m.lathe([0, -0.02, 0], [[r * 0.94, 0], [r * 0.94, 0.022], [0, 0.026]], Paint(0xF1EADA, rough: 0.55))
        for y in [Float(0), -h] { m.lathe([0, y - 0.05, 0], [[r * 0.97, 0], [r * 1.05, 0.02], [r * 1.05, 0.08], [r * 0.95, 0.10]], chrome) }
        for k in 0..<8 {
            let a = Float(k) / 8 * 2 * .pi
            m.rod([cos(a) * r * 1.04, -h * 0.85, sin(a) * r * 1.04], [cos(a) * r * 1.04, -h * 0.15, sin(a) * r * 1.04], r * 0.045, chrome)
        }
        return m
    }

    private static let kickRadius: Float = 0.34

    private static func kickHoop() -> SolidMesh {
        var m = SolidMesh()
        m.ring(.zero, normal: [0, 0, 1], radius: kickRadius, thickness: 0.028, Paint(0xC9342C, rough: 0.2))
        m.ring([0, 0, 0.012], normal: [0, 0, 1], radius: kickRadius - 0.030, thickness: 0.008, chrome)
        for k in 0..<10 {
            let a = Float(k) / 10 * 2 * .pi + 0.3
            m.ball([cos(a) * kickRadius, sin(a) * kickRadius, 0.030], 0.014, chrome)
        }
        return m
    }

    private static func cymbal() -> SolidMesh {
        var m = SolidMesh()
        let bronze = Paint(0xD99A3E, rough: 0.2, metal: 1, pattern: .brushed)
        m.lathe(.zero, [[0, -0.004], [0.235, -0.014], [0.245, -0.006], [0.10, 0.018], [0.060, 0.026], [0.042, 0.052], [0, 0.058]], bronze, columns: 48)
        for r in [Float(0.13), 0.19] { m.ring([0, 0.019 - r * 0.11, 0], radius: r, thickness: 0.003, Paint(0xF0C878, rough: 0.2, metal: 1)) }
        // Szegecsek: ezeken látszik a pörgés.
        for k in 0..<3 {
            let a = Float(k) * 2.1
            m.ball([cos(a) * 0.20, 0.0, sin(a) * 0.20], [0.020, 0.012, 0.020], chrome, rows: 8, columns: 10)
        }
        m.cylinder([0, 0.050, 0], radius: 0.014, height: 0.022, chrome)
        return m
    }

    /// Kenyérpirító-dobos törzse; az origó a test közepe.
    private static func toaster() -> SolidMesh {
        var m = SolidMesh()
        let enamel = Paint(0xE4572E, rough: 0.22, metal: 0.15), worn = Paint(0xB9BEC4, rough: 0.3, metal: 1, pattern: .brushed)
        m.box([0, 0, 0], [0.56, 0.42, 0.32], enamel, round: 0.14)
        m.box([0, -0.205, 0], [0.58, 0.07, 0.34], chrome, round: 0.03)
        m.box([0, 0.205, 0], [0.42, 0.04, 0.24], worn, round: 0.018)
        for x in [Float(-0.085), 0.085] { m.box([x, 0.228, 0], [0.12, 0.008, 0.18], black, round: 0.003) }
        for side in [Float(-1), 1] {
            socket(&m, [side * 0.115, 0.045, 0.170], 0.068)
            screw(&m, [side * 0.235, -0.12, 0.150])
            screw(&m, [side * 0.225, 0.135, 0.148])
            m.ball([side * 0.285, 0.05, 0], [0.035, 0.070, 0.070], chrome)
            m.ball([side * 0.285, -0.12, 0], [0.030, 0.055, 0.055], chrome)
        }
        // Lepattogzott festék és a pirító karja.
        for (x, y, r) in [(Float(-0.19), Float(-0.10), Float(0.022)), (0.17, 0.12, 0.014), (0.21, -0.07, 0.018), (-0.05, -0.15, 0.012)] {
            m.ball([x, y, 0.155], [r, r * 0.7, 0.008], worn, rows: 8, columns: 12)
        }
        m.box([0.33, -0.02, 0.09], [0.05, 0.03, 0.07], black)
        // Nyak és forgószék.
        m.cylinder([0, -0.34, 0], radius: 0.05, height: 0.12, worn)
        for k in 0..<3 { m.ring([0, -0.32 + Float(k) * 0.035, 0], radius: 0.055, thickness: 0.011, rubber) }
        m.lathe([0, -0.42, 0], [[0, 0], [0.19, 0], [0.21, 0.03], [0.17, 0.08], [0, 0.09]], Paint(0x2B2F6B, rough: 0.6, pattern: .weave))
        return m
    }

    private static func mouse() -> SolidMesh {
        var m = SolidMesh()
        let grey = Paint(0xA9A6B4, rough: 0.95, pattern: .fur, scale: 0.05), light = Paint(0xEFE6E0, rough: 0.95, pattern: .fur, scale: 0)
        let pink = Paint(0xF09AA4, rough: 0.4)
        m.blob([
            .ball([0, 0.052, 0], 0.048, stretch: [1, 1.15, 1], grey), .ball([0, 0.05, 0.025], 0.030, light), .ball([0, 0.132, 0.008], 0.040, grey),
            .limb([0, 0.125, 0.032], [0, 0.117, 0.066], 0.022, 0.009, light),
            .ball([-0.028, 0.010, 0.035], 0.017, stretch: [1, 0.7, 1.5], pink), .ball([0.028, 0.010, 0.035], 0.017, stretch: [1, 0.7, 1.5], pink),
        ], blend: 0.016, cell: 0.0062)
        for side in [Float(-1), 1] {
            m.ball([side * 0.042, 0.172, -0.004], [0.030, 0.030, 0.007], grey, rows: 12, columns: 16)
            m.ball([side * 0.042, 0.172, 0.006], [0.021, 0.021, 0.005], pink, rows: 10, columns: 14)
            // Csukott szem íve; a nyitott szem külön darab, ez elé kerül.
            m.tube([[side * 0.007, 0.142, 0.050], [side * 0.018, 0.136, 0.052], [side * 0.029, 0.142, 0.046]], [0.0028], Paint(0x2A1C1C, rough: 0.6), sides: 5)
            for k in 0..<2 {
                let y = 0.115 - Float(k) * 0.008
                m.tube([[side * 0.012, y, 0.064], [side * 0.058, y - Float(k) * 0.01, 0.052]], [0.0006], Paint(0xD8D2D8), sides: 4)
            }
        }
        m.ball([0, 0.121, 0.075], 0.008, Paint(0xE0606E, rough: 0.2))
        m.tube([[0, 0.03, -0.04], [0.05, 0.015, -0.05], [0.10, 0.02, -0.01]], [0.006, 0.002], pink, sides: 7)
        return m
    }

    private static func mouseEye() -> SolidMesh {
        var m = SolidMesh()
        m.ball(.zero, [0.012, 0.013, 0.008], Paint(0xFFFFFF, rough: 0.1, glow: 0.15), rows: 10, columns: 14)
        m.ball([0, 0, 0.006], [0.007, 0.008, 0.004], Paint(0x08080A, rough: 0.05), rows: 8, columns: 12)
        return m
    }

    private static func mousePaw() -> SolidMesh {
        var m = SolidMesh()
        m.tube([.zero, [0, -1, 0]], [0.010, 0.010], Paint(0xA9A6B4, rough: 0.9), sides: 8, smooth: 1)
        return m
    }

    private static func plug() -> SolidMesh {
        var m = SolidMesh()
        m.tube([.zero, [0, 0.022, 0], [0, 0.04, 0]], [0.013, 0.012, 0.006], Paint(0xFF8A1E, rough: 0.8, glow: 0.15), sides: 10)
        return m
    }

    /// Porszívótest-basszista törzse; az origó a kerék tengelye fölött, a padlón.
    private static func bassBody() -> SolidMesh {
        var m = SolidMesh()
        let teal = Paint(0x2D9C8F, rough: 0.2, metal: 0.25)
        m.lathe([0, 0.40, 0], [[0, 0], [0.14, 0], [0.21, 0.05], [0.225, 0.30], [0.21, 0.46], [0.13, 0.54], [0.07, 0.56], [0, 0.56]], teal)
        for y in [Float(0.48), 0.83] { m.ring([0, y, 0], radius: 0.222, thickness: 0.014, chrome) }
        m.cylinder([0, 0.95, 0], radius: 0.075, height: 0.035, chrome)
        for k in 0..<5 { m.box([0, 0.55 + Float(k) * 0.028, -0.215], [0.16, 0.012, 0.02], black, round: 0.003) }
        for k in -2...2 { screw(&m, [Float(k) * 0.07, 0.86, 0.215 - abs(Float(k)) * 0.012], 0.011) }
        // Villa a kerékhez.
        for side in [Float(-1), 1] {
            m.tube([[side * 0.08, 0.42, 0], [side * 0.115, 0.32, 0], [side * 0.105, 0.20, 0]], [0.022, 0.018], chrome, sides: 10)
            m.ball([side * 0.115, 0.20, 0], 0.030, red)
        }
        return m
    }

    private static func wheel() -> SolidMesh {
        var m = SolidMesh()
        m.ring(.zero, normal: [1, 0, 0], radius: 0.150, thickness: 0.050, rubber)
        m.ring(.zero, normal: [1, 0, 0], radius: 0.095, thickness: 0.012, chrome)
        for k in 0..<4 {
            let a = Float(k) * .pi / 4
            m.rod([0, cos(a) * 0.10, sin(a) * 0.10], [0, -cos(a) * 0.10, -sin(a) * 0.10], 0.012, brass)
        }
        m.ball(.zero, [0.05, 0.035, 0.035], chrome)
        return m
    }

    /// Egy gyűrű a porszívócsőből, a tengelye y.
    private static func neckRing() -> SolidMesh {
        var m = SolidMesh()
        m.lathe(.zero, [[0, -0.045], [0.048, -0.045], [0.062, -0.012], [0.062, 0.012], [0.048, 0.045], [0, 0.045]], Paint(0x8C93A0, rough: 0.3, metal: 0.8), columns: 20)
        m.ring(.zero, radius: 0.062, thickness: 0.007, rubber)
        return m
    }

    /// Szívófej-arc: széles lekerekített fej két lencsével, alul rés. Az origó a közepe, +z felé néz.
    private static func bassHead() -> SolidMesh {
        var m = SolidMesh()
        let teal = Paint(0x2D9C8F, rough: 0.2, metal: 0.25)
        m.box([0, 0.015, 0], [0.36, 0.23, 0.22], teal, round: 0.10)
        m.box([0, -0.105, 0.045], [0.30, 0.055, 0.17], rubber, round: 0.025)
        for k in -5...5 { m.box([Float(k) * 0.025, -0.135, 0.085], [0.010, 0.028, 0.06], Paint(0xE9DCC0, rough: 0.8), round: 0.003) }
        for side in [Float(-1), 1] {
            socket(&m, [side * 0.082, 0.035, 0.118], 0.055)
            m.ball([side * 0.19, 0.01, 0], [0.028, 0.055, 0.055], chrome)
            screw(&m, [side * 0.145, -0.055, 0.105], 0.010)
        }
        m.rod([0.05, 0.12, -0.02], [0.09, 0.22, -0.03], 0.006, chrome)
        m.ball([0.09, 0.23, -0.03], 0.022, red)
        return m
    }

    /// Saját formájú basszusgitár; az origó a húrláb, a nyak +x felé megy.
    private static func bassGuitar() -> SolidMesh {
        var m = SolidMesh()
        let body = Paint(0xE8A33A, rough: 0.15, pattern: .wood)
        m.ball([0, 0, 0], [0.155, 0.115, 0.040], body)
        m.ball([0.09, 0.055, 0], [0.095, 0.065, 0.034], body)
        m.ball([0.08, -0.060, 0], [0.085, 0.058, 0.034], body)
        m.box([-0.005, -0.01, 0.040], [0.16, 0.085, 0.008], cream, round: 0.004)
        m.box([0.33, 0, 0.030], [0.42, 0.042, 0.025], walnut, round: 0.008)
        m.ball([0.56, 0.006, 0.030], [0.050, 0.038, 0.018], body)
        for k in 0..<4 {
            let y = Float(k) * 0.010 - 0.015
            m.rod([-0.07, y, 0.050], [0.55, y, 0.048], 0.0016, chrome)
            m.ball([0.55 + Float(k % 2) * 0.03, k < 2 ? -0.035 : 0.045, 0.030], 0.010, chrome)
        }
        for k in 1..<9 { m.box([0.14 + Float(k) * 0.044, 0, 0.044], [0.004, 0.040, 0.003], chrome, round: 0.001) }
        for x in [Float(-0.03), 0.02] { m.box([x, 0, 0.046], [0.028, 0.065, 0.008], black, round: 0.003) }
        return m
    }

    /// Íves tetejű régi rádió; az origó a közepe.
    private static func radio() -> SolidMesh {
        var m = SolidMesh()
        var arch: [SIMD2<Float>] = [[-0.25, -0.24], [0.25, -0.24]]
        for i in 0...14 {
            let a = Float(i) / 14 * .pi
            arch.append([cos(a) * 0.25, 0.08 + sin(a) * 0.19])
        }
        let wood = Paint(0xA8572A, rough: 0.18, pattern: .wood)
        m.slab(arch, z: 0, depth: 0.26, wood)
        for i in 0..<(arch.count) {
            let a = arch[i], b = arch[(i + 1) % arch.count]
            m.rod([a.x, a.y, 0.130], [b.x, b.y, 0.130], 0.016, brass)
        }
        for side in [Float(-1), 1] {
            socket(&m, [side * 0.098, 0.11, 0.140], 0.062)
            screw(&m, [side * 0.21, -0.20, 0.135])
        }
        // Hangszóró-szövet, skála és gombok.
        m.box([0, -0.08, 0.130], [0.34, 0.14, 0.012], Paint(0xE8CC8E, rough: 0.9, pattern: .weave), round: 0.004)
        for k in -4...4 { m.rod([Float(k) * 0.036, -0.14, 0.140], [Float(k) * 0.036, -0.02, 0.140], 0.004, brass) }
        m.box([0, -0.19, 0.132], [0.24, 0.055, 0.012], Paint(0xFFE7A8, rough: 0.2, glow: 0.5), round: 0.004)
        for side in [Float(-1), 1] {
            m.ball([side * 0.17, -0.19, 0.140], [0.030, 0.030, 0.022], cream)
            m.box([side * 0.17, -0.19, 0.163], [0.006, 0.040, 0.006], black, round: 0.001)
        }
        m.rod([-0.19, 0.19, -0.05], [-0.36, 0.46, -0.08], 0.007, chrome)
        m.ball([-0.36, 0.46, -0.08], 0.022, red)
        m.cylinder([0, -0.40, -0.02], radius: 0.055, height: 0.17, chrome)
        return m
    }

    private static func radioLid() -> SolidMesh {
        var m = SolidMesh()
        m.box([0.09, 0.012, 0], [0.18, 0.026, 0.18], brass, round: 0.011)
        m.ball([0.09, 0.035, 0], 0.018, red)
        return m
    }

    /// Oldalsó tölcsérfül a +x felé.
    private static func radioEar() -> SolidMesh {
        var m = SolidMesh()
        var horn = SolidMesh()
        horn.lathe(.zero, [[0, 0], [0.028, 0], [0.032, 0.035], [0.070, 0.085], [0.062, 0.085], [0.026, 0.045], [0, 0.045]], brass)
        m.add(horn, at: turnZ(-.pi / 2))
        return m
    }

    private static func treads() -> SolidMesh {
        var m = SolidMesh()
        for side in [Float(-1), 1] {
            let x = side * 0.20
            m.box([x, 0.11, 0], [0.13, 0.20, 0.46], rubber, round: 0.095)
            for k in 0..<3 {
                let z = Float(k - 1) * 0.14
                m.ball([x, 0.11, z], [0.072, 0.052, 0.052], brass, rows: 12, columns: 18)
                m.ball([x + side * 0.070, 0.11, z], 0.018, red)
            }
            for k in 0..<8 { m.box([x, 0.215, Float(k) * 0.045 - 0.16], [0.135, 0.018, 0.022], black, round: 0.004) }
        }
        m.box([0, 0.19, 0], [0.30, 0.10, 0.28], Paint(0x6E7E4C, rough: 0.45, metal: 0.4, pattern: .concrete), round: 0.03)
        m.cylinder([0, 0.22, -0.02], radius: 0.035, height: 0.42, chrome)
        for k in 0..<5 { m.ring([0, 0.30 + Float(k) * 0.06, -0.02], radius: 0.042, thickness: 0.012, rubber) }
        return m
    }

    /// Egy fehér billentyű; lenyomáskor lejjebb süllyed.
    private static func key() -> SolidMesh {
        var m = SolidMesh()
        m.box(.zero, [0.046, 0.028, 0.16], Paint(0xF8F3E6, rough: 0.2), round: 0.006)
        return m
    }

    private static func needle() -> SolidMesh {
        var m = SolidMesh()
        m.box([0, 0, 0], [0.008, 0.048, 0.004], red, round: 0.001)
        return m
    }

    private static func toast() -> SolidMesh {
        var m = SolidMesh()
        let crust = Paint(0x9A5A22, rough: 0.9, pattern: .concrete), crumb = Paint(0xE9BC6C, rough: 0.95, pattern: .concrete)
        m.box([0, -0.01, 0], [0.13, 0.11, 0.032], crust, round: 0.012)
        for x in [Float(-0.033), 0.033] { m.ball([x, 0.042, 0], [0.042, 0.036, 0.016], crust) }
        m.box([0, -0.01, 0.010], [0.108, 0.090, 0.018], crumb, round: 0.008)
        for x in [Float(-0.028), 0.028] { m.ball([x, 0.036, 0.008], [0.032, 0.028, 0.012], crumb) }
        return m
    }

    private static func puff() -> SolidMesh {
        var m = SolidMesh()
        let steam = Paint(0xF4F6FA, rough: 1, glow: 0.18)
        for (p, r) in [(V3.zero, Float(0.05)), ([0.035, 0.018, 0], 0.035), ([-0.03, 0.022, 0.01], 0.032)] {
            m.ball(p, V3(repeating: r), steam, rows: 9, columns: 14)
        }
        return m
    }

    /// Kotta: vonalak és hangjegyfejek, szöveg nélkül.
    private static func sheet() -> SolidMesh {
        var m = SolidMesh()
        m.box(.zero, [0.30, 0.21, 0.006], Paint(0xFBF6E8, rough: 0.8), round: 0.002)
        var random = SplitMix64(seed: 3)
        for row in 0..<3 {
            let y = 0.060 - Float(row) * 0.062
            for k in 0..<4 { m.box([0, y + Float(k) * 0.009 - 0.013, 0.004], [0.26, 0.0022, 0.002], black, round: 0.0005) }
            for k in 0..<5 {
                let x = -0.10 + Float(k) * 0.05, h = y + Float.random(in: -0.012...0.012, using: &random)
                m.ball([x, h, 0.006], [0.010, 0.008, 0.003], black, rows: 6, columns: 8)
                m.box([x + 0.008, h + 0.018, 0.006], [0.003, 0.036, 0.002], black, round: 0.0005)
            }
        }
        return m
    }

    private static func confetti(_ hex: UInt32) -> SolidMesh {
        var m = SolidMesh()
        m.box(.zero, [0.064, 0.044, 0.005], Paint(hex, rough: 0.5, glow: 0.3), round: 0.001)
        return m
    }

    private static func note(_ hex: UInt32, double: Bool) -> SolidMesh {
        var m = SolidMesh()
        let paint = Paint(hex, rough: 0.25, glow: 0.35)
        for k in 0..<(double ? 2 : 1) {
            let x = Float(k) * 0.075
            m.ball([x, 0, 0], [0.032, 0.024, 0.018], paint, rows: 10, columns: 14)
            m.rod([x + 0.027, 0, 0], [x + 0.027, 0.11, 0], 0.006, paint)
        }
        if double { m.rod([0.027, 0.11, 0], [0.102, 0.11, 0], 0.012, paint) } else { m.tube([[0.027, 0.11, 0], [0.060, 0.085, 0], [0.062, 0.05, 0]], [0.009, 0.003], paint, sides: 8) }
        return m
    }

    /// Hangszóró-kúp, +z felé.
    private static func cone() -> SolidMesh {
        var m = SolidMesh()
        m.ring(.zero, normal: [0, 0, 1], radius: 0.13, thickness: 0.018, rubber)
        m.ring([0, 0, -0.008], normal: [0, 0, 1], radius: 0.085, thickness: 0.030, Paint(0x3A3C44, rough: 0.6))
        m.ball([0, 0, -0.008], [0.060, 0.060, 0.038], Paint(0xB8BCC4, rough: 0.2, metal: 1))
        return m
    }

    private static func reel() -> SolidMesh {
        var m = SolidMesh()
        m.ball(.zero, [0.105, 0.105, 0.010], Paint(0x35231A, rough: 0.35))
        m.ring([0, 0, 0.010], normal: [0, 0, 1], radius: 0.108, thickness: 0.010, chrome)
        for k in 0..<3 {
            let a = Float(k) * 2 * .pi / 3
            m.ball([cos(a) * 0.055, sin(a) * 0.055, 0.010], [0.030, 0.030, 0.006], cream)
        }
        m.ball([0, 0, 0.014], [0.022, 0.022, 0.012], chrome)
        return m
    }

    private static func pendulum() -> SolidMesh {
        var m = SolidMesh()
        m.rod(.zero, [0, 0.25, 0], 0.006, chrome)
        m.box([0, 0.17, 0], [0.045, 0.035, 0.020], brass)
        return m
    }

    private static func vuNeedle() -> SolidMesh {
        var m = SolidMesh()
        m.rod(.zero, [0, 0.075, 0], 0.0035, black)
        return m
    }

    // MARK: A berendezés

    private static let rackToms: [V3] = [[-1.07, 0.80, -2.00], [-0.63, 0.80, -2.00]]
    private static let snare: V3 = [-0.36, 0.71, -2.15], floorTom: V3 = [-1.40, 0.64, -2.12]
    private static let hat: V3 = [-0.24, 0.93, -2.35], crash: V3 = [-1.36, 1.46, -2.28], ride: V3 = [-0.30, 1.42, -2.60]
    private static let kick: V3 = [-0.85, 0.365, -1.86]
    private static let drummer: V3 = [-0.85, 1.14, -2.45], bassist: V3 = [0.46, 0, -2.75], keys: V3 = [0.98, 0, -1.78]
    private static let stand: V3 = [1.12, 1.55, -2.95]
    private static let amps: [(place: V3, size: V3)] = [([-2.0, 0, -4.35], [0.86, 1.05, 0.40]), ([0.05, 0, -4.45], [1.00, 0.78, 0.40]), ([1.85, 0, -4.20], [0.90, 0.90, 0.42])]
    private static let metronome: V3 = [0.20, 0.98, -4.35], recorder: V3 = [1.86, 1.10, -4.12]

    private static func interior() -> SolidMesh {
        var m = SolidMesh()
        m.shell(wall: Paint(0xAE5C40, rough: 0.95, pattern: .brick), floor: Paint(0x84502E, rough: 0.3, pattern: .planks, scale: 0.13),
                ceiling: Paint(0x6E5848, rough: 0.95, pattern: .concrete), skirting: Paint(0x3A241A, rough: 0.5, pattern: .wood))
        rug(&m)
        foam(&m)
        posters(&m)
        stringLights(&m)
        for amp in amps { amplifier(&m, amp.place, amp.size) }
        drumKit(&m)
        keyboard(&m)
        furnishings(&m)
        cables(&m)
        return m
    }

    /// Perzsaszőnyeg: keretsávok, középső medál, rombuszok, rojtok.
    private static func rug(_ m: inout SolidMesh) {
        let c: V3 = [0.0, 0, -2.45]
        for (i, (w, d, hex)) in [(Float(3.9), Float(2.7), UInt32(0x6E1F24)), (3.70, 2.50, 0xD9B97C), (3.58, 2.38, 0x1F3060), (3.28, 2.08, 0xD9B97C), (3.20, 2.00, 0x8E2A2C)].enumerated() {
            m.box(c + [0, 0.004 + Float(i) * 0.0022, 0], [w, 0.008, d], Paint(hex, rough: 0.98, pattern: .weave), round: 0.002)
        }
        func diamond(_ p: V3, _ w: Float, _ d: Float, _ hex: UInt32, _ y: Float) {
            var shape = SolidMesh()
            shape.slab([[0, -d], [w, 0], [0, d], [-w, 0]], z: 0, depth: 0.004, Paint(hex, rough: 0.98, pattern: .weave))
            m.add(shape, at: move(p + [0, y, 0]) * turnX(.pi / 2))
        }
        for (k, hex) in [UInt32(0xD9B97C), 0x1F3060, 0x3D8C7A, 0xD9B97C, 0x8E2A2C].enumerated() {
            diamond(c, 0.95 - Float(k) * 0.17, 0.68 - Float(k) * 0.12, hex, 0.018 + Float(k) * 0.001)
        }
        for x in [Float(-1.2), 1.2] { for z in [Float(-0.62), 0.62] { diamond(c + [x, 0, z], 0.22, 0.20, 0x1F3060, 0.019); diamond(c + [x, 0, z], 0.12, 0.11, 0xD9B97C, 0.021) } }
        for k in 0..<24 {
            let x = Float(k) / 23 * 3.0 - 1.5
            for z in [Float(-1.19), 1.19] { diamond(c + [x, 0, z], 0.045, 0.055, k % 2 == 0 ? 0xD9B97C : 0x3D8C7A, 0.018) }
        }
        for k in 0..<60 {
            let x = Float(k) / 59 * 3.86 - 1.93
            m.rod(c + [x, 0.008, 1.35], c + [x + 0.01, 0.004, 1.44], 0.006, Paint(0xEADFC4, rough: 0.95))
        }
    }

    /// Ékes hangszigetelő lapok az oldalfalakon és a hátsó fal két szélén.
    private static func foam(_ m: inout SolidMesh) {
        let colors = [Paint(0x34343E, rough: 1, pattern: .concrete), Paint(0x2D6570, rough: 1, pattern: .concrete), Paint(0x5A3458, rough: 1, pattern: .concrete)]
        func tile(_ i: Int, _ j: Int) -> SolidMesh {
            var t = SolidMesh()
            let paint = colors[(i * 2 + j) % 3]
            t.box([0, 0, 0.015], [0.44, 0.44, 0.03], paint, round: 0.008)
            for k in 0..<4 {
                let o = Float(k) * 0.11 - 0.165
                // Háromszög keresztmetszetű ék: kevés háromszögből, mert sok van belőle.
                var wedge = SolidMesh()
                wedge.slab([[-0.052, 0], [0.052, 0], [0, 0.062]], z: 0, depth: 0.42, paint)
                t.add(wedge, at: (i + j) % 2 == 0 ? move(o, 0, 0.028) * turnX(.pi / 2) : move(0, o, 0.028) * turnZ(.pi / 2) * turnX(.pi / 2))
            }
            return t
        }
        for j in 0..<5 {
            let y = 0.55 + Float(j) * 0.46
            for i in 0..<8 where !(j == 0 && i % 3 == 0) {
                let z = -1.1 - Float(i) * 0.46
                m.add(tile(i, j), at: move(-4.28, y, z) * turnY(.pi / 2))
                m.add(tile(i + 1, j), at: move(4.28, y, z) * turnY(-.pi / 2))
            }
            for i in 0..<3 where j > 1 {
                for side in [Float(-1), 1] { m.add(tile(i, j), at: move(side * (2.85 + Float(i) * 0.46), y, -4.89)) }
            }
        }
    }

    /// Elvont poszterek: körök, háromszögek, csíkok.
    private static func posters(_ m: inout SolidMesh) {
        func frame(_ c: V3, _ w: Float, _ h: Float, _ paper: UInt32) {
            m.box(c, [w + 0.05, h + 0.05, 0.02], black, round: 0.004)
            m.box(c + [0, 0, 0.012], [w, h, 0.006], Paint(paper, rough: 0.6), round: 0.002)
        }
        func disc(_ p: V3, _ r: Float, _ hex: UInt32) { m.ball(p, [r, r, 0.005], Paint(hex, rough: 0.55)) }
        func shape(_ c: V3, _ pts: [SIMD2<Float>], _ hex: UInt32, _ z: Float = 0.018) {
            m.slab(pts.map { $0 + SIMD2(c.x, c.y) }, z: c.z + z, depth: 0.004, Paint(hex, rough: 0.55))
        }
        let a: V3 = [-1.02, 1.95, -4.88]
        frame(a, 0.56, 0.74, 0xF2D9A0)
        disc(a + [0.02, 0.10, 0.018], 0.19, 0xE4572E)
        disc(a + [0.07, 0.06, 0.024], 0.09, 0x1F3060)
        shape(a, [[-0.24, -0.34], [0.24, -0.34], [0.02, -0.02]], 0x2D9C8F, 0.028)
        let b: V3 = [0.62, 2.02, -4.88]
        frame(b, 0.62, 0.62, 0x1F3060)
        for k in 0..<4 { m.ring(b + [0, 0, 0.018], normal: [0, 0, 1], radius: 0.055 + Float(k) * 0.065, thickness: 0.016, Paint([0xFFD23F, 0xE4572E, 0x35C4C9, 0xF2D9A0][k], rough: 0.5)) }
        let c: V3 = [2.55, 1.55, -4.86]
        frame(c, 0.52, 0.70, 0x2D6570)
        for k in 0..<5 {
            let x = Float(k) * 0.09 - 0.18, h = [Float(0.14), 0.30, 0.22, 0.40, 0.18][k]
            shape(c, [[x - 0.03, -0.30], [x + 0.03, -0.30], [x + 0.03, -0.30 + h], [x - 0.03, -0.30 + h]], k % 2 == 0 ? 0xFFB02E : 0xF2D9A0)
        }
        disc(c + [0.08, 0.22, 0.02], 0.08, 0xE4572E)
        let d: V3 = [-2.75, 0.75, -4.80]
        frame(d, 0.44, 0.44, 0xE4572E)
        shape(d, [[0, -0.16], [0.17, 0], [0, 0.16], [-0.17, 0]], 0xF2D9A0)
        disc(d + [0, 0, 0.024], 0.07, 0x1F3060)
    }

    /// Égősor két füzérben; az égők állandó fénnyel világítanak.
    private static func stringLights(_ m: inout SolidMesh) {
        let colors: [UInt32] = [0xFFD27A, 0xFF8A66, 0x8FE0D0, 0xFFE9A8]
        for (row, (y, sag, z)) in [(Float(2.66), Float(0.20), Float(-4.82)), (2.46, 0.13, -4.78)].enumerated() {
            for span in 0..<4 {
                let x0 = -4.0 + Float(span) * 2.0 + Float(row) * 0.5
                func at(_ t: Float) -> V3 { [x0 + t * 2, y - 4 * t * (1 - t) * sag, z] }
                m.tube((0...6).map { at(Float($0) / 6) }, [0.006], black, sides: 6, smooth: 3)
                for k in 0..<6 {
                    let p = at((Float(k) + 0.5) / 6)
                    m.rod(p, p + [0, -0.035, 0], 0.012, black)
                    m.ball(p + [0, -0.065, 0], [0.028, 0.038, 0.028], Paint(colors[(k + span + row) % 4], rough: 0.2, glow: 1.5), rows: 10, columns: 14)
                }
            }
        }
        // Mennyezeti lámpa, a fény a búrából jön.
        let p = look.lamp
        m.rod([p.x, p.y + 0.12, p.z], [p.x, 3.2, p.z], 0.010, black)
        m.lathe(p + [0, -0.06, 0], [[0.26, 0], [0.22, 0.09], [0.09, 0.17], [0.03, 0.19], [0, 0.19]], Paint(0xC9342C, rough: 0.3))
        m.ball(p + [0, -0.03, 0], 0.07, Paint(0xFFE9B8, rough: 0.2, glow: 1.4))
    }

    private static func amplifier(_ m: inout SolidMesh, _ p: V3, _ s: V3) {
        let tolex = Paint(0x26262C, rough: 0.75, pattern: .weave), grille = Paint(0xB49A6C, rough: 0.9, pattern: .weave)
        m.box(p + [0, s.y / 2, 0], s, tolex, round: 0.05)
        let front = s.z / 2
        m.box(p + [0, s.y * 0.40, front + 0.005], [s.x - 0.12, s.y * 0.62, 0.015], grille, round: 0.006)
        m.box(p + [0, s.y - 0.12, front + 0.006], [s.x - 0.12, 0.13, 0.014], Paint(0xD8D2C0, rough: 0.3, metal: 0.6, pattern: .brushed), round: 0.005)
        for k in 0..<5 {
            let x = -s.x * 0.34 + Float(k) * 0.075
            m.ball(p + [x, s.y - 0.12, front + 0.022], [0.022, 0.022, 0.020], black)
            m.box(p + [x, s.y - 0.108, front + 0.043], [0.004, 0.016, 0.003], cream, round: 0.001)
        }
        // Kivezérlésmérő háttere.
        m.box(p + [s.x * 0.30, s.y - 0.12, front + 0.016], [0.17, 0.095, 0.012], Paint(0xFFE7A8, rough: 0.2, glow: 0.6), round: 0.004)
        for x in [Float(-1), 1] { for y in [Float(0.04), 1] { screw(&m, p + [x * (s.x / 2 - 0.05), y * (s.y - 0.08) + 0.04, front + 0.005], 0.014) } }
        m.tube([p + [-0.14, s.y, 0], p + [-0.10, s.y + 0.06, 0], p + [0.10, s.y + 0.06, 0], p + [0.14, s.y, 0]], [0.018], Paint(0x3A241A, rough: 0.5), sides: 8)
    }

    private static func stand(_ m: inout SolidMesh, _ foot: V3, _ top: V3) {
        let base: V3 = [foot.x, 0, foot.z]
        m.rod(base + [0, 0.18, 0], top, 0.012, chrome)
        for k in 0..<3 {
            let a = Float(k) * 2.094 + 0.5
            m.rod(base + [cos(a) * 0.17, 0.012, sin(a) * 0.17], base + [0, 0.20, 0], 0.010, chrome)
            m.ball(base + [cos(a) * 0.17, 0.014, sin(a) * 0.17], 0.016, rubber)
        }
    }

    private static func drumKit(_ m: inout SolidMesh) {
        let teal = Paint(0x1F7F86, rough: 0.2, metal: 0.4)
        // Nagydob: elöl nyitott köpeny, belül párna az egérnek.
        var shell = SolidMesh()
        let r = kickRadius
        shell.lathe(.zero, [[0, -0.30], [r, -0.30], [r, 0]], teal, columns: 44)
        shell.lathe(.zero, [[r - 0.022, 0], [r - 0.022, -0.27], [0, -0.27]], Paint(0x5A2A38, rough: 0.9, pattern: .weave), columns: 44)
        m.add(shell, at: move(kick) * turnX(.pi / 2))
        m.ball(kick + [0.0, -r + 0.095, -0.02], [0.23, 0.045, 0.11], Paint(0xE9C9D2, rough: 0.9, pattern: .weave))
        m.ball(kick + [-0.17, -r + 0.140, -0.03], [0.075, 0.040, 0.085], Paint(0xFFF2D8, rough: 0.9, pattern: .weave))
        for side in [Float(-1), 1] { m.rod(kick + [side * 0.29, -0.14, -0.10], [kick.x + side * 0.48, 0.012, kick.z - 0.06], 0.014, chrome) }
        // Tamok a nagydob fölött.
        for p in rackToms { m.rod(kick + [0, r - 0.01, -0.12], p + [0, -0.12, 0], 0.016, chrome) }
        for (p, radius) in [(snare, Float(0.155)), (floorTom, 0.19)] {
            var d = SolidMesh()
            d.add(drum(radius: 1, height: 1, shell: p.x > -1 ? Paint(0xD8DCE2, rough: 0.2, metal: 1) : teal), at: grow([radius, p.x > -1 ? 0.14 : 0.30, radius]))
            m.add(d, at: move(p))
            stand(&m, p, p + [0, -0.12, 0])
        }
        stand(&m, [hat.x + 0.03, 0, hat.z], hat + [0, -0.02, 0])
        m.add(cymbal(), at: move(hat + [0, -0.035, 0]) * turnX(.pi) * grow(0.62))
        m.add(cymbal(), at: move(hat) * grow(0.62))
        stand(&m, [crash.x - 0.20, 0, crash.z - 0.15], [crash.x - 0.12, crash.y - 0.22, crash.z - 0.08])
        m.rod([crash.x - 0.12, crash.y - 0.22, crash.z - 0.08], crash + [0, -0.02, 0], 0.010, chrome)
        stand(&m, [ride.x + 0.08, 0, ride.z - 0.20], ride + [0, -0.02, 0])
        m.add(cymbal(), at: move(ride) * turnX(0.25) * turnZ(-0.15))
        // Dobosszék lába.
        stand(&m, [drummer.x, 0, drummer.z], drummer + [0, -0.40, 0])
    }

    private static let keyCount = 14

    private static func keyPlace(_ i: Int) -> V3 { [keys.x + (Float(i) - Float(keyCount - 1) / 2) * 0.049, 0.665, keys.z + 0.33] }

    private static func keyboard(_ m: inout SolidMesh) {
        let c: V3 = [keys.x, 0.625, keys.z + 0.29]
        m.box(c, [0.78, 0.075, 0.27], Paint(0xB8392F, rough: 0.22, metal: 0.2), round: 0.025)
        m.box(c + [0, 0.045, -0.085], [0.70, 0.035, 0.07], Paint(0xC9CDD4, rough: 0.25, metal: 1, pattern: .brushed))
        for k in 0..<6 { m.ball(c + [-0.27 + Float(k) * 0.108, 0.072, -0.085], 0.020, k % 2 == 0 ? black : cream) }
        for i in 0..<(keyCount - 1) where [0, 1, 3, 4, 5].contains(i % 7) {
            m.box(keyPlace(i) + [0.0245, 0.026, -0.035], [0.026, 0.026, 0.09], black, round: 0.004)
        }
        for side in [Float(-1), 1] {
            screw(&m, c + [side * 0.35, 0, 0.138], 0.012)
            m.rod([c.x + side * 0.34, 0.012, c.z + 0.11], [c.x - side * 0.20, 0.59, c.z], 0.015, chrome)
        }
    }

    private static func furnishings(_ m: inout SolidMesh) {
        // Metronóm és orsós magnó az erősítőkön.
        m.slab([[-0.10, -0.20], [0.10, -0.20], [0.035, 0.14], [-0.035, 0.14]].map { $0 + SIMD2(metronome.x, metronome.y) }, z: metronome.z, depth: 0.12, walnut)
        m.box([recorder.x, recorder.y, recorder.z - 0.04], [0.56, 0.42, 0.14], Paint(0xC9C2AE, rough: 0.3, metal: 0.5, pattern: .brushed), round: 0.03)
        for k in 0..<4 { m.ball([recorder.x - 0.12 + Float(k) * 0.08, recorder.y - 0.16, recorder.z + 0.04], 0.020, k == 0 ? red : black) }
        // Lemezpolc a hátsó falon, a középső erősítő mögött.
        m.box([1.55, 2.02, -4.76], [0.90, 0.04, 0.26], walnut)
        var random = SplitMix64(seed: 17)
        let covers: [UInt32] = [0xC4392F, 0x1F3060, 0xD9A441, 0x2D9C8F, 0xEADFC4, 0x7B4B8C]
        var x: Float = 1.14
        while x < 1.90 {
            let w = Float.random(in: 0.018...0.034, using: &random)
            m.box([x, 2.18, -4.76], [w, 0.28, 0.22], Paint(covers[Int.random(in: 0..<covers.count, using: &random)], rough: 0.5), round: 0.004)
            x += w + 0.004
        }
        // Gitárforma hangszer a falon.
        let g: V3 = [-1.88, 1.72, -4.84]
        m.ball(g, [0.19, 0.17, 0.05], Paint(0x2D9C8F, rough: 0.15))
        m.ball(g + [0, 0.20, 0], [0.135, 0.12, 0.045], Paint(0x2D9C8F, rough: 0.15))
        m.ball(g + [0, 0.04, 0.05], [0.055, 0.055, 0.008], black)
        m.box(g + [0, 0.48, 0.02], [0.05, 0.40, 0.025], walnut)
        m.box(g + [0, 0.73, 0.02], [0.09, 0.12, 0.03], cream)
        // Mikrofonállványok.
        for (foot, head) in [(V3(0.34, 0, -3.35), V3(0.20, 1.42, -3.15)), (V3(-1.95, 0, -2.9), V3(-1.72, 1.55, -2.75))] {
            stand(&m, foot, [foot.x, 1.30, foot.z])
            m.rod([foot.x, 1.30, foot.z], head, 0.010, chrome)
            m.ball(head, [0.045, 0.060, 0.045], Paint(0xB8BCC4, rough: 0.35, metal: 1, pattern: .weave))
            m.ring(head, normal: [1, 0, 0], radius: 0.055, thickness: 0.008, black)
        }
        // Kottaállvány.
        Self.stand(&m, [stand.x, 0, stand.z - 0.05], stand + [0, -0.13, -0.04])
        m.box(stand + [0, -0.12, -0.02], [0.36, 0.022, 0.07], black)
        m.box(stand + [0, -0.02, -0.035], [0.34, 0.20, 0.012], black, round: 0.004)
        // Lemezes láda, cserép, bögre.
        let crate: V3 = [-1.95, 0, -2.1]
        m.box(crate + [0, 0.17, 0], [0.44, 0.34, 0.36], Paint(0xC08A4A, rough: 0.6, pattern: .wood), round: 0.012)
        for k in 0..<7 {
            var lp = SolidMesh()
            lp.box([0, 0, 0], [0.34, 0.34, 0.016], Paint(covers[k % covers.count], rough: 0.4), round: 0.004)
            m.add(lp, at: move(crate + [0, 0.36, -0.14 + Float(k) * 0.045]) * turnX(-0.18))
        }
        let pot: V3 = [2.25, 0, -2.9]
        m.lathe(pot, [[0, 0], [0.15, 0], [0.21, 0.32], [0.23, 0.35], [0.19, 0.35], [0, 0.31]], Paint(0xC96A3A, rough: 0.7, pattern: .concrete))
        for k in 0..<14 {
            let a = Float(k) * 2.4, tilt = 0.3 + Float(k % 5) * 0.14, long = 0.55 + Float(k % 4) * 0.14
            let tip = pot + [0, 0.30, 0] + normalize(V3(cos(a) * tilt, 1, sin(a) * tilt)) * long
            m.tube([pot + [0, 0.30, 0], pot + [0, 0.30 + long * 0.5, 0], tip], [0.008, 0.005], Paint(0x3E6B34, rough: 0.6), sides: 6)
            var leaf = SolidMesh()
            leaf.ball([0, 0, 0.11], [0.075, 0.006, 0.13], Paint(k % 3 == 0 ? 0x5DA24A : 0x3F8740, rough: 0.35), rows: 10, columns: 16)
            m.add(leaf, at: move(tip) * turnY(.pi / 2 - a) * turnX(0.6))
        }
        let mug: V3 = [-0.28, 0.78, -4.30]
        m.lathe(mug, [[0, 0], [0.045, 0], [0.052, 0.01], [0.055, 0.11], [0.048, 0.11], [0.045, 0.09], [0, 0.09]], Paint(0xF6F2EA, rough: 0.15))
        m.ring(mug + [0.062, 0.058, 0], normal: [0, 0, 1], radius: 0.030, thickness: 0.008, Paint(0xF6F2EA, rough: 0.15))
        // Elemlámpa-doboz és tartalék dobverők elöl.
        for k in 0..<3 {
            let z = -1.35 - Float(k) * 0.04
            m.rod([-1.60 + Float(k) * 0.03, 0.02, z], [-1.22 + Float(k) * 0.04, 0.02, z - 0.10], 0.010, Paint(0xE3B878, rough: 0.35, pattern: .wood))
        }
    }

    private static func cables(_ m: inout SolidMesh) {
        for (points, hex) in [([V3(0.55, 0.03, -2.85), [0.25, 0.025, -2.6], [0.45, 0.025, -3.4], [0.05, 0.025, -3.9], [0.05, 0.3, -4.22]], UInt32(0x17181C)),
                              ([V3(1.10, 0.15, -1.95), [0.55, 0.025, -1.55], [0.20, 0.025, -1.85], [0.55, 0.025, -2.25], [1.30, 0.025, -3.3], [1.75, 0.3, -3.98]], 0xC4392F),
                              ([V3(-1.95, 0.3, -4.14), [-1.6, 0.025, -3.4], [-2.2, 0.025, -2.7], [-1.95, 0.025, -2.9]], 0x2D6570)] {
            m.tube(points, [0.016], Paint(hex, rough: 0.5), sides: 8, smooth: 6)
        }
    }

    // MARK: Mozgás

    private static let bpm = 104.0, cycle = 64.0

    /// Ütés: a verő magassága 0…1; `at` (mod `every`) ütemnél ér le, utána felpattan, majd lecsap.
    private static func lift(_ beat: Double, _ every: Double, _ at: Double = 0) -> Float {
        let f = phase(beat, every, at)
        return f < 0.68 ? sin(f / 0.68 * .pi / 2) : 1 - ((f - 0.68) / 0.32) * ((f - 0.68) / 0.32)
    }

    private static func phase(_ beat: Double, _ every: Double, _ at: Double = 0) -> Float {
        let t = ((beat - at) / every).truncatingRemainder(dividingBy: 1)
        return Float(t < 0 ? t + 1 : t)
    }

    /// Rövid lökés az ütem elején.
    private static func thump(_ beat: Double, _ every: Double, _ at: Double = 0) -> Float {
        let f = phase(beat, every, at) * Float(every)
        return ease(0, 0.12, f) * (1 - ease(0.12, 0.7, f))
    }

    /// Körbejáró pálya ugrás nélkül: `k` elején látszik és halad, a végén láthatatlanul visszasiklik.
    private static func drift(_ k: Float) -> (along: Float, shown: Float) {
        k < 0.7 ? (k / 0.7, ease(0, 0.12, k) * (1 - ease(0.52, 0.7, k))) : (1 - ease(0.7, 1, k), 0)
    }

    /// Fordulat a cél felé; a mélység alsó korlátja miatt sosem fordul át.
    private static func gaze(_ from: V3, _ to: V3, limit: Float) -> simd_float4x4 {
        var d = to - from
        d.z = max(d.z, 0.7)
        return aim(from: .zero, to: d, limit: limit)
    }

    /// A −y tengelyt a `way` irányba fordítja és a hosszára nyújtja.
    private static func span(_ a: V3, _ b: V3, pole: V3 = [0, 0, 1], thick: Float = 1) -> simd_float4x4 {
        let way = b - a, long = max(0.001, length(way)), y = -way / long
        var x = cross(y, pole)
        if length(x) < 0.05 { x = cross(y, [1, 0, 0]) }
        x = normalize(x)
        let z = cross(x, y)
        return simd_float4x4(columns: (V4(x * thick, 0), V4(y * long, 0), V4(z * thick, 0), V4(a, 1)))
    }

    /// Kétrészes kar könyöke; `side` felé hajlik.
    private static func elbow(_ a: V3, _ b: V3, _ upper: Float, _ lower: Float, side: V3) -> V3 {
        let way = b - a, far = max(0.02, length(way)), n = way / far
        let reachable = min(far, (upper + lower) * 0.98)
        let along = max(0, min(reachable, (upper * upper - lower * lower + reachable * reachable) / (2 * reachable)))
        let out = max(0.0004, upper * upper - along * along).squareRoot()
        var bend = side - n * dot(side, n)
        bend = length(bend) > 0.01 ? normalize(bend) : [0, 0, 1]
        return a + n * (along * far / reachable) + bend * out
    }

    static func pose(_ now: RoomMoment) -> [SolidInstance] {
        let beat = now.time * bpm / 60, u = Float(beat.truncatingRemainder(dividingBy: cycle))
        let calm = now.isCalm, pace: Float = calm ? 0.35 : 1, party = now.party, watch = now.attention
        var all = [SolidInstance(part: Part.room.rawValue)]
        func put(_ part: Part, _ model: simd_float4x4, tint: V4 = [1, 1, 1, 0]) { all.append(SolidInstance(part: part.rawValue, model: model, tint: tint)) }
        func arm(_ shoulder: V3, _ hand: V3, side: V3, upper: Float = 0.30, lower: Float = 0.32) {
            let e = elbow(shoulder, hand, upper, lower, side: side)
            // A könyök síkjának normálisa mindkét karrészre merőleges, ezért a tengelyük nem pördül meg.
            let flat = cross(hand - shoulder, side), pole = length(flat) > 0.001 ? normalize(flat) : [0, 0, 1]
            put(.joint, move(shoulder))
            put(.bone, span(shoulder, e, pole: pole))
            put(.joint, move(e) * grow(0.85))
            put(.bone, span(e, hand, pole: pole))
            put(.grip, move(hand))
        }
        /// Lencseszem: fehér, pupilla a célpont felé, fém szemhéj.
        func eye(_ base: simd_float4x4, _ local: V3, _ r: Float, _ target: V3, blink: Float, wide: Float = 1) {
            let m = base * move(local)
            put(.eye, m * grow([r, r, r * 0.55]))
            let inv = m.inverse * V4(target, 1)
            let way = normalize(V3(inv.x, inv.y, max(0.35, inv.z)))
            put(.pupil, m * move([way.x * r * 0.45, way.y * r * 0.42, r * 0.52]) * grow(r * 0.50 * wide))
            put(.lid, m * move([0, r * 1.02, r * 0.30]) * grow([r, r * max(0.02, blink), r]))
        }
        func blinks(_ every: Double, _ shift: Double) -> Float { during(loop(now.time, every: every, delay: shift), 0.3, 0.56, soft: 0.11) }
        /// A kéz nélküli nézelődés és a kéz követése.
        func watching(_ idle: V3) -> V3 { idle + (now.focus - idle) * watch }
        let hop = party * abs(swing(beat, 2)) * (calm ? 0.02 : 0.11)
        let conductX = max(-1.2, min(1.2, now.focus.x)), conductY = max(0.4, min(2.0, now.focus.y))

        // MARK: A gegek órája (ütemben; 1 ütem = 0,577 mp)
        // A: 9–12 nagy lendület, 12 csattanás, 12–18 repül a cintányér, 18–26 kalap, 26–29 vissza.
        let wind = ease(8.6, 11.3, u), smash = ease(11.6, 12, u), back = ease(12.2, 13.8, u)
        let fly = ease(12, 18, u), home = ease(26, 29.4, u)
        let hatted = ease(17.4, 18.2, u) * (1 - ease(25.6, 26.4, u))
        // B: 30–36 a rádió túlhevül, 36 pirítós, 40 a dobos elkapja, 44 kilövi, 47 az egérnél.
        let heat = ease(30, 35.2, u) * (1 - ease(36.4, 40, u))
        // C: 48–52 felszippantja a kottát, 55 tüsszentés, 60–63,5 a konfetti visszaáll kottává.
        let leanIn = ease(47, 49.5, u) * (1 - ease(52.2, 53.4, u))
        let suck = ease(49.8, 51.6, u)
        let rear = ease(52.8, 54.7, u) * (1 - ease(54.85, 55.2, u))
        let sneeze = ease(54.85, 55.2, u) * (1 - ease(56, 58, u))

        // MARK: Basszista – a fej helye kell a cintányérnak, ezért először számoljuk.
        let sway = swing(beat, 4) * 0.05 * pace
        let nod = lift(beat, 1) * 0.035 * pace
        let bassBase = bassist + [sway + watch * conductX * 0.05, hop, 0]
        let bassTurn = move(bassBase) * turnZ(-sway * 0.8) * turnY(-0.12 + watch * conductX * 0.15)
        var headPos = bassBase + [0.03 - sway * 1.2 + watch * conductX * 0.20, 1.43 - nod + watch * (conductY - 1.3) * 0.12 + hop * 0.3, 0.22]
        headPos += (stand + [-0.20, -0.05, 0.22] - headPos) * leanIn
        headPos += V3(0, 0.12, -0.14) * rear + V3(-0.04, -0.10, 0.18) * sneeze
        let tremble = ease(52, 54, u) * (1 - ease(54.8, 55, u))
        headPos.x += swing(now.time, 0.16) * 0.012 * tremble * pace
        var bassLook = watching([0.0 + swing(now.time, 9) * 0.8, 1.3, 1.5])
        bassLook += (crash - bassLook) * during(u, 11.8, 17.5, soft: 0.8)
        bassLook += (headPos + [0.15, 1, 0.8] - bassLook) * during(u, 18.2, 21.5, soft: 0.6)
        bassLook += (stand - bassLook) * during(u, 47, 53, soft: 1)
        var headSpin = gaze(headPos, bassLook, limit: 0.7) * turnZ(swing(beat, 4) * 0.10 * pace + party * swing(beat, 2) * 0.15 + hatted * 0.06)
        headSpin = headSpin * turnX(-rear * 0.45 + sneeze * 0.45)
        let head = move(headPos) * headSpin

        put(.bassBody, bassTurn)
        put(.wheel, bassTurn * move(0, 0.20, 0) * turnX(sway * 6))

        // Porszívócső-nyak: Bézier-görbe a törzstől a fej tarkójáig; szippantáskor dudor fut le rajta.
        let p0 = (bassTurn * V4(0, 0.98, 0, 1)), end = (head * V4(0, -0.07, -0.10, 1))
        let a0 = V3(p0.x, p0.y, p0.z), a3 = V3(end.x, end.y, end.z)
        let a1 = a0 + [-0.05, 0.32, -0.12], a2 = a3 + [-0.06, -0.02, -0.30]
        func neck(_ t: Float) -> V3 {
            let s = 1 - t, b0: Float = s * s * s, b1 = 3 * s * s * t, b2 = 3 * s * t * t, b3 = t * t * t
            return a0 * b0 + a1 * b1 + a2 * b2 + a3 * b3
        }
        let gulp = 1 - ease(50.5, 53.5, u)
        for i in 0..<11 {
            let t = (Float(i) + 0.5) / 11
            let here = neck(t), way = neck(min(1, t + 0.04)) - neck(max(0, t - 0.04))
            let bulge = ease(50.2, 51, u) * (1 - ease(53.5, 54.5, u)) * max(0, 1 - abs(t - (0.15 + 0.85 * max(0, gulp))) * 5)
            let y = normalize(way), x = normalize(cross(y, [0, 0, 1])), z = cross(x, y)
            let fat = 1 + bulge * 0.7
            put(.neckRing, simd_float4x4(columns: (V4(x * fat, 0), V4(y, 0), V4(z * fat, 0), V4(here, 1))))
        }
        put(.bassHead, head)
        let bassBlink = max(blinks(4.3, 1.0), during(u, 18.6, 25.4, soft: 0.5) * 0.45, tremble * 0.9, sneeze)
        for side in [Float(-1), 1] { eye(head, [side * 0.082, 0.035, 0.122], 0.055, bassLook, blink: bassBlink, wide: 1 + 0.25 * watch) }
        // Mosoly: kalapban szélesebb, tüsszentés előtt tátott.
        put(.mouth, head * move(0, -0.060, 0.150) * grow([0.85 + 0.6 * hatted + 0.25 * party, 0.7 + 1.1 * hatted + 1.6 * rear + 0.8 * party, 1]))

        // Basszusgitár és a két kar.
        let guitar = bassTurn * move(-0.04, 0.68, 0.31) * turnZ(0.38 + party * swing(beat, 4) * 0.25 * pace)
        put(.bass, guitar)
        let pluck = lift(beat, 0.5) * (0.35 + 0.65 * lift(beat, 4, 1.5))
        let fret = 0.30 + 0.09 * swing(beat, 8) + 0.05 * swing(beat, 3)
        let strum = guitar * V4(-0.02, -0.02 + pluck * 0.075 * pace, 0.08, 1), neckHand = guitar * V4(fret, -0.01, 0.07, 1)
        let leftShoulder = bassTurn * V4(-0.22, 0.90, 0.02, 1), rightShoulder = bassTurn * V4(0.22, 0.90, 0.02, 1)
        arm([leftShoulder.x, leftShoulder.y, leftShoulder.z], [strum.x, strum.y, strum.z], side: [-1, 0.1, 0.3], upper: 0.24, lower: 0.24)
        arm([rightShoulder.x, rightShoulder.y, rightShoulder.z], [neckHand.x, neckHand.y, neckHand.z], side: [1, -0.4, 0.3], upper: 0.24, lower: 0.24)

        // MARK: Dobos
        let bounce = (lift(beat, 1) - 0.5) * 0.022 * pace
        let proud = during(u, 40.2, 45, soft: 0.6)
        let body = drummer + [swing(beat, 8) * 0.03 * pace + watch * conductX * 0.04, bounce + hop * 0.9 + watch * (conductY - 1.3) * 0.04, 0]
        // A pirítós a nyílásban: 39,6-nál beleérkezik, a test megrogy, 44-nél kilövi.
        let slam = thump(beat, cycle, 39.7) * pace, pop = thump(beat, cycle, 43.9) * pace
        var drumLook = watching([swing(now.time, 8) * 0.9 - 0.3, 1.0, 1.0])
        // A cintányér helye.
        let ride0 = head * V4(0.0, 0.19, 0.035, 1), hatSpot = V3(ride0.x, ride0.y, ride0.z)
        let k = fly * (1 - home), loopSize: Float = calm ? 0.12 : 1
        var flyer = crash + (hatSpot - crash) * k
        let arcUp = 4 * k * (1 - k)
        flyer += V3(-sin(k * 2 * .pi) * 0.35 * loopSize * (1 - ease(26, 26.1, u)), arcUp * (calm ? 0.22 : 0.45), sin(k * .pi) * sin(k * .pi) * 0.85 * loopSize)
        drumLook += (flyer - drumLook) * during(u, 12, 24, soft: 0.8)
        drumLook += (V3(keys.x, 1.4, keys.z) - drumLook) * during(u, 34, 39, soft: 0.9)
        drumLook += (V3(kick.x, 0.2, 1) - drumLook) * during(u, 45, 51, soft: 0.8)
        let drumTurn = move(body + [0, -slam * 0.05 - pop * 0.03, 0]) * gaze(body, drumLook, limit: 0.32) * turnZ(swing(beat, 4) * 0.06 * pace + party * swing(beat, 2) * 0.10)
            * grow([1 + slam * 0.10, 1 - slam * 0.14 + pop * 0.06, 1])
        put(.toaster, drumTurn)
        let drumBlink = max(blinks(5.1, 2.3), proud * 0.5, during(u, 11.6, 12.6, soft: 0.2))
        for side in [Float(-1), 1] { eye(drumTurn, [side * 0.115, 0.045, 0.176], 0.068, drumLook, blink: drumBlink, wide: 1 + 0.3 * watch + 0.3 * wind * (1 - back)) }
        put(.mouth, drumTurn * move(0, -0.095, 0.168) * grow([1 + 0.3 * proud + 0.3 * wind * (1 - back), 0.9 + 1.0 * proud + 1.2 * wind * (1 - back), 1]))

        func world(_ local: V3) -> V3 {
            let p = drumTurn * V4(local, 1)
            return [p.x, p.y, p.z]
        }
        /// Kar verővel: a hegy a dob fölött `up` magasan.
        func play(_ shoulder: V3, _ target: V3, up: Float, hand offset: V3, side: V3) {
            let tip = target + [0, 0.025 + up, 0]
            let grip = target + offset + [0, up * 0.55, 0]
            arm(world(shoulder), grip, side: side)
            // A verő a lendítéskor átfordul a +z irányon, ezért a tengelye keresztben áll.
            put(.stick, span(grip, tip, pole: [1, 0, 0]))
        }
        let amp: Float = calm ? 0.35 : 1
        let conductor = max(watch * 0.999, 0)
        // Bal felső: a bal tamon üt; a gegben a cintányérra lendít óriásit.
        let t1 = lift(beat, 1), solo = lift(beat, 0.5, 0.25)
        var leftTip = rackToms[0], leftUp = (t1 + (solo - t1) * party) * 0.20 * amp
        let windSpot: V3 = [-1.22, 2.06, -2.15]
        let big = wind * (1 - back)
        leftTip += (windSpot + (crash - windSpot) * smash - leftTip) * big
        leftUp *= 1 - big
        play([-0.29, 0.06, 0.04], leftTip, up: leftUp, hand: [-0.03 - 0.02 * big, 0.14 - 0.46 * big * (1 - smash), -0.22 + 0.18 * big * (1 - smash)], side: [-1, -0.2, -0.3])
        // Jobb felső: pergő a 2. és 4. negyeden.
        let t2 = lift(beat, 2, 1), solo2 = lift(beat, 0.5)
        var rightTip = snare + (rackToms[1] - snare) * party * (0.5 + 0.5 * swing(beat, 4))
        rightTip += ([-0.42, 2.02, -2.15] - rightTip) * big
        play([0.29, 0.06, 0.04], rightTip, up: (t2 + (solo2 - t2) * party) * 0.24 * amp * (1 - big), hand: [-0.01 + 0.03 * big, 0.15 - 0.47 * big, -0.20 + 0.20 * big], side: [1, -0.1, -0.3])
        // Bal alsó: álló tam.
        play([-0.29, -0.12, 0.03], floorTom, up: (lift(beat, 2, 0.5) * (1 - party) + lift(beat, 1, 0.5) * party) * 0.18 * amp, hand: [0.06, 0.16, -0.20], side: [-1, 0.2, 0.3])
        // Jobb alsó: cin nyolcadokra; ha figyel, karmesterként követi a kezet.
        let tick = lift(beat, 0.5) * 0.07 * amp
        let hatTip = hat + [-0.04, 0.02 + tick, 0.06], hatGrip = hat + [0.02, 0.10 + tick * 0.4, -0.16]
        let wave = V3(swing(beat, 4) * 0.07, abs(swing(beat, 2)) * 0.06, 0) * pace
        let baton = V3(-0.30 + conductX * 0.14, 1.10 + (conductY - 1.3) * 0.40, -1.98) + wave
        let lowShoulder: V3 = [0.29, -0.12, 0.03]
        let grip3 = hatGrip + (baton - hatGrip) * conductor
        let tipDirection = normalize(simd_mix(hatTip - hatGrip, [conductX * 0.15 + wave.x * 2, 0.20 + wave.y * 2, 0.10], V3(repeating: conductor)))
        arm(world(lowShoulder), grip3, side: [0.5, -1, 0])
        put(.stick, span(grip3, grip3 + tipDirection * length(hatTip - hatGrip)) * grow([1, max(0.001, 1 - conductor), 1]))
        put(.baton, span(grip3, grip3 + tipDirection * (0.05 + 0.25 * conductor)) * grow([max(0.001, conductor), 1, max(0.001, conductor)]))

        // Tamok: ütéskor megrezdülnek.
        for (i, p) in rackToms.enumerated() {
            let shake = thump(beat, 1, Double(i) * 0.5) * 0.06 * pace
            put(.tom, move(p + [0, -shake * 0.12, 0]) * turnX(0.20) * turnZ(Float(i == 0 ? 0.08 : -0.08)) * grow([0.15, 0.17, 0.15]))
        }
        let boom = thump(beat, 2)
        put(.kickHoop, move(kick + [0, 0, 0.004]) * grow(1 + boom * 0.035 * pace))

        // A repülő cintányér: a kalap után visszaszáll az állványra.
        let shock = max(0, u - 12) * 6
        let wobble = u > 12 ? sin(shock) * exp(-max(0, u - 29.4) * 1.2) * ease(29, 29.4, u) * 0.22 * pace : 0
        let spin = k * 6 * .pi + party * swing(now.time, 1.6) * 2.6 * pace
        let tiltFly = sin(k * .pi) * 0.45
        let headQuat = simd_quatf(headSpin)
        let hatRot = simd_float4x4(simd_slerp(simd_quatf(angle: 0, axis: [0, 1, 0]), headQuat, ease(0.82, 1, k)))
        let precess = beat.truncatingRemainder(dividingBy: 2) * .pi
        let crashRot = turnX(0.18 * (1 - k) + 0.42 * ease(0.85, 1, k) + wobble + party * 0.22 * Float(sin(precess)) * pace) * turnZ(0.12 * (1 - k) + party * 0.22 * Float(cos(precess)) * pace)
        put(.cymbal, move(flyer) * hatRot * crashRot * turnX(tiltFly) * turnY(spin))

        // MARK: Egér a nagydobban
        // 2–10: felriad, füldugót dug a fülébe, visszafekszik. 45–54: megérzi a pirítós szagát.
        let wake = during(u, 2.2, 8.2, soft: 0.9), snack = during(u, 45.5, 54.5, soft: 0.9)
        let up = max(wake, snack)
        let jump = boom * (0.040 - 0.022 * up) * pace + hop * 0.35
        let lying: Float = 1.32
        let mouseBase = kick + [0.11 * (1 - up), -kickRadius + 0.125 + jump, 0.050]
        let mouseM = move(mouseBase) * turnY(0.10) * turnZ(lying * (1 - up) + boom * 0.10 * pace * (1 - up) + swing(beat, 4) * 0.08 * up * snack * pace) * grow(1.75)
        put(.mouse, mouseM)
        func mousePoint(_ local: V3) -> V3 {
            let p = mouseM * V4(local, 1)
            return [p.x, p.y, p.z]
        }
        let open = max(wake * (1 - ease(6.5, 7.5, u)) * ease(2.4, 3, u), snack * (0.6 + 0.4 * ease(47, 48, u)))
        for side in [Float(-1), 1] { put(.mouseEye, mouseM * move([side * 0.018, 0.141, 0.049]) * grow([1, max(0.02, open), max(0.02, open)])) }
        // Füldugó: a párna alól a fülébe; 57-től vissza a párna alá.
        let take = ease(3.4, 5.4, u) * (1 - ease(57, 60, u))
        for side in [Float(-1), 1] {
            let stash = kick + [-0.17 + side * 0.02, -kickRadius + 0.145, 0.02], ear = mousePoint([side * 0.042, 0.158, 0.012])
            let spot = arc(stash, ear, take, lift: 0.07 * pace)
            put(.plug, move(spot) * turnZ(-side * 0.7 * take) * grow(max(0.001, ease(3.0, 3.5, u) * (1 - ease(59.4, 60, u))) * 1.5))
        }
        for side in [Float(-1), 1] {
            let shoulder = mousePoint([side * 0.030, 0.085, 0.012])
            let rest = mousePoint([side * 0.020, 0.048, 0.060])
            let atEar = mousePoint([side * 0.062, 0.150, 0.030])
            let atMouth = mousePoint([side * 0.018, 0.100, 0.085])
            let plugging = during(u, 3.2, 6.6, soft: 0.8), eating = during(u, 47, 53.5, soft: 0.6)
            var paw = rest + (atEar - rest) * plugging
            paw += (atMouth - paw) * eating
            let across = mouseM.columns.0
            put(.mousePaw, span(shoulder, paw, pole: [across.x, across.y, across.z], thick: 1.3))
        }

        // MARK: Rádió
        let jitter = swing(now.time, 0.19) * 0.014 * heat * pace
        let radioBob = lift(beat, 1, 0.5) * 0.03 * pace
        let radioPos = keys + [swing(beat, 4, 0.25) * 0.04 * pace + jitter + watch * conductX * 0.07, 1.00 - radioBob + hop * 0.7, -0.02]
        var radioLook = watching([keys.x - 1.0 + swing(now.time, 7) * 0.7, 1.1, 1.2])
        radioLook += (flyer - radioLook) * during(u, 13, 19, soft: 0.8)
        radioLook += (V3(drummer.x, 1.6, drummer.z) - radioLook) * during(u, 36.4, 43, soft: 0.8)
        radioLook += (headPos - radioLook) * during(u, 52.5, 59, soft: 0.8)
        let radioM = move(radioPos) * gaze(radioPos, radioLook, limit: 0.45) * turnZ(swing(beat, 4, 0.25) * 0.07 * pace + jitter * 2 + party * swing(beat, 2) * 0.12)
            * grow(1 + heat * 0.05)
        let glow: V4 = [1 + heat * 0.45, 1 - heat * 0.35, 1 - heat * 0.45, heat * 0.12]
        put(.treads, move(keys + [swing(beat, 8) * 0.02 * pace, hop * 0.5, -0.05]))
        put(.radio, radioM, tint: glow)
        let radioBlink = max(blinks(3.9, 0.4), heat * 0.55, during(u, 38, 39, soft: 0.3))
        for side in [Float(-1), 1] { eye(radioM, [side * 0.098, 0.11, 0.146], 0.062, radioLook, blink: radioBlink, wide: 1 - 0.35 * heat + 0.25 * watch) }
        let sing = lift(beat, 1) * (0.4 + 0.6 * party)
        put(.mouth, radioM * move(0, 0.012, 0.150) * grow([0.85 + 0.2 * party, 0.7 + sing * 0.9 * pace + heat, 1]))
        // A tető kinyílik a pirítósnak.
        let lidOpen = ease(35.3, 36, u) * (1 - ease(38, 39.5, u))
        put(.radioLid, radioM * move(-0.09, 0.255, -0.02) * turnZ(lidOpen * 1.9), tint: glow)
        for side in [Float(-1), 1] {
            put(.radioEars, radioM * move([side * 0.245, 0.06, 0]) * turnY(side < 0 ? .pi : 0) * grow(1 + heat * thump(beat, 1) * 0.3))
        }
        put(.needle, radioM * move(0.095 * swing(beat, 16), -0.19, 0.141))
        // Gőz a fülekből.
        for i in 0..<10 {
            let side: Float = i % 2 == 0 ? -1 : 1
            let d = drift(phase(beat, 2.5, Double(i / 2) * 0.5 + Double(i % 2) * 0.25))
            let from = radioM * V4(side * 0.33, 0.06, 0, 1)
            let spot = V3(from.x, from.y, from.z) + V3(side * (side < 0 ? 0.04 : 0.14), 0.52, -0.10) * d.along * (calm ? 0.5 : 1)
            put(.puff, move(spot) * grow(max(0.001, d.shown * ease(31, 33, u) * (1 - ease(37, 40, u)) * (0.6 + d.along))))
        }

        // Billentyűk és a rádió két karja: minden negyeden máshová nyúlnak.
        func handSpot(_ side: Int) -> (x: Float, down: Float) {
            let step = beat - Double(side) * 0.5, n = step.rounded(.down), f = Float(step - n)
            let notes = side == 0 ? [1, 3, 2, 5, 0, 4, 2, 3] : [10, 8, 12, 9, 11, 13, 9, 10]
            let here = notes[Int(n.truncatingRemainder(dividingBy: 8) + 8) % 8], next = notes[Int((n + 1).truncatingRemainder(dividingBy: 8) + 8) % 8]
            let from = keyPlace(here).x, to = keyPlace(next).x
            return (from + (to - from) * ease(0.35, 0.9, f), ease(0.8, 1, f) + (1 - ease(0, 0.3, f)))
        }
        let hands = [handSpot(0), handSpot(1)]
        for i in 0..<keyCount {
            var press: Float = 0
            for h in hands { press = max(press, h.down * max(0, 1 - abs(h.x - keyPlace(i).x) / 0.045)) }
            put(.key, move(keyPlace(i) + [0, -0.018 * press, 0]), tint: [1, 1 - press * 0.12, 1 - press * 0.45, press * 0.10])
        }
        for (i, h) in hands.enumerated() {
            let side: Float = i == 0 ? -1 : 1
            let s = radioM * V4(side * 0.24, -0.10, 0.02, 1)
            let hand = V3(h.x, 0.740 + (1 - h.down) * 0.085 * (calm ? 0.35 : 1), keys.z + 0.34)
            arm([s.x, s.y, s.z], hand, side: [side, 0.1, -0.1], upper: 0.26, lower: 0.27)
        }

        // MARK: Pirítós
        let burst = radioPos + [0, 0.20, -0.02]
        for i in 0..<2 {
            let side: Float = i == 0 ? -1 : 1
            let slot = world([side * 0.095, 0.29, 0]), mouseSpot = kick + [side * 0.095 + 0.02, -kickRadius + 0.21, 0.10]
            let go = ease(36 + Float(i) * 0.35, 40 + Float(i) * 0.3, u), out = ease(43.9 + Float(i) * 0.15, 47 + Float(i) * 0.2, u)
            let rise = ease(35.6, 36.2, u)
            var spot = burst + [side * 0.06, 0, 0]
            var turnBy = turnZ(side * 0.15)
            if u < 43.9 {
                spot = arc(spot + [0, rise * 0.14, 0], slot, go, lift: calm ? 0.25 : 0.65)
                spot.y -= ease(40.4, 41.4, u) * (1 - ease(43.5, 43.9, u)) * 0.05
                turnBy = turnZ(side * 0.15 * (1 - go) + go * 2 * .pi * side) * turnY(go * .pi * 2)
            } else if u < 56 {
                spot = arc(slot, mouseSpot, out, lift: calm ? 0.2 : 0.55) + [side * sin(out * .pi) * 0.25, 0, sin(out * .pi) * 0.25]
                turnBy = turnZ(out * (-2 * .pi * side + side * 0.5)) * turnY(out * .pi * 2)
            } else {
                // Láthatatlanul vissza a rádióba a következő körre.
                spot = mouseSpot + (burst + [side * 0.06, 0, 0] - mouseSpot) * ease(56, 63.8, u)
            }
            let size = u < 56 ? ease(35.6, 36, u) * (1 - ease(50.5 + Float(i), 53 + Float(i) * 0.6, u)) : 0
            put(.toast, move(spot) * turnBy * grow(max(0.001, size * 1.45)))
        }

        // MARK: Kotta és konfetti
        let origin: V3 = bassist + [0.0, 1.40, 0.48]
        let mouthNow = head * V4(0, -0.12, 0.12, 1)
        let nozzle = V3(mouthNow.x, mouthNow.y, mouthNow.z)
        var page = stand + [0, -0.005, -0.016]
        page += (nozzle + [0.02, -0.06, 0.10] - page) * (suck * (1 - ease(57, 58, u)))
        let pageSize = max(0.001, (1 - ease(51.2, 52.2, u)) + ease(62.4, 63.6, u))
        put(.sheet, move(page) * turnZ(suck * (1 - ease(57, 58, u)) * 2.2 + sin(u * 9) * 0.06 * during(u, 49, 51, soft: 0.5)) * turnX(-0.12) * grow(pageSize))
        var random = SplitMix64(seed: 41)
        for i in 0..<48 {
            let way: V3 = [Float.random(in: -1.3...1.1, using: &random), Float.random(in: -0.3...1.0, using: &random), Float.random(in: 0.1...1.2, using: &random)]
            let slowness = Float.random(in: 0.5...1.0, using: &random)
            let tumble = Float.random(in: 0...6.28, using: &random)
            let tau = max(0, u - 55) * 60 / Float(bpm)
            let spread = (1 - exp(-2.4 * tau)) * (calm ? 0.5 : 1)
            var spot = origin + way * 0.75 * spread
            spot.y -= min(0.75, tau * 0.22 * slowness)
            spot.x += sin(tau * 3 + tumble) * 0.04 * spread * pace
            let paper = stand + [Float(i % 8) * 0.036 - 0.126, Float(i / 8) * 0.033 - 0.085, 0]
            let back = ease(59.5 + slowness, 62.5 + slowness, u)
            spot += (paper - spot) * back
            var size = ease(55, 55.25, u) * (1 - ease(63, 63.9, u))
            if u < 40 {
                // Láthatatlanul vissza a tüsszentés helyére.
                spot = paper + (origin - paper) * ease(0.2, 8, u)
                size = 0
            }
            let turning = (tumble + tau * 5 * slowness) * (1 - back)
            let part: Part = i % 3 == 0 ? .confettiB : (i % 3 == 1 ? .confettiC : .confettiA)
            put(part, move(spot) * turnY(turning * pace) * turnX(turning * 0.6 * pace) * grow(max(0.001, size * 1.25)))
        }

        // MARK: Hangjegyek
        for i in 0..<8 {
            let sources: [V3] = [[-0.50, 1.55, -2.5], [0.30, 1.85, -2.7], [1.35, 1.40, -2.1], [-1.55, 1.05, -2.2]]
            let from = sources[i % 4]
            let d = drift(phase(beat, 8, Double(i) * 2.0 + Double(i / 4)))
            let spot = from + V3((i % 2 == 0 ? 0.22 : -0.14) * d.along + sin(d.along * 6 + Float(i)) * 0.07 * pace, d.along * 0.55, 0.05)
            let size = d.shown * (1 + 0.35 * party) * (0.85 + 0.15 * thump(beat, 1))
            put(i % 2 == 0 ? .noteA : .noteB, move(spot) * turnY(sin(d.along * 5 + Float(i)) * 0.5) * turnZ(swing(beat, 4, Double(i) * 0.2) * 0.2 * pace) * grow(max(0.001, size)))
        }

        // MARK: Háttér: hangszórók, mutatók, magnó, metronóm
        for (i, a) in amps.enumerated() {
            let push = thump(beat, i == 1 ? 1 : 2, Double(i % 2)) * pace
            for x in (i == 1 ? [Float(-0.22), 0.22] : [0]) {
                put(.cone, move(a.place + [x, a.size.y * 0.40, a.size.z / 2 + 0.022 + push * 0.025]) * grow((1 + push * 0.08) * (i == 1 ? 0.95 : 1.55)))
            }
            let level = -0.5 + 0.75 * thump(beat, 1, Double(i) * 0.5) * pace + 0.2 * swing(beat, 3) * pace
            put(.vu, move(a.place + [a.size.x * 0.30, a.size.y - 0.155, a.size.z / 2 + 0.028]) * turnZ(-level))
        }
        let reelAngle = Float((now.time * (calm ? 0.6 : 2.0)).truncatingRemainder(dividingBy: 2 * .pi))
        for side in [Float(-1), 1] { put(.reel, move(recorder + [side * 0.135, 0.05, 0.045]) * turnZ(-reelAngle + side)) }
        put(.pendulum, move(metronome + [0, -0.15, 0.085]) * turnZ(Float(sin(beat.truncatingRemainder(dividingBy: 2) * .pi)) * 0.55 * pace))
        return all
    }
}
