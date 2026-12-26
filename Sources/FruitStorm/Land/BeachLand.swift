import BeatCore
import simd
import SolidKit

/// Tengerpart naplementében. A napozó rák napernyőjére kókuszdió esik, lepattan róla, és a rák ollójában köt ki: szívószállal megissza.
/// A pelikán torkából kiugrik a hal, ő röptében visszakapja. A hullámokon teknős szörfözik, a hátán egy szintén szörföző csirkével.
enum BeachLand: Land {
    static func look(_ mood: Float) -> LandLook {
        let calm = LandLook(sun: [0.16, 0.17, -1], sunColor: [1.0, 0.62, 0.34], strength: 1.0, disc: 0.034, zenith: [0.10, 0.10, 0.42], horizon: [0.95, 0.34, 0.15],
                            clouds: 0.42, cloudColor: [0.55, 0.24, 0.42], cloudSpeed: 0.010, stars: 0.12, fog: [0.72, 0.30, 0.24], fogDensity: 0.0045, blur: 1.4, wind: 0.05)
        let storm = LandLook(sun: [0.16, 0.13, -1], sunColor: [1.0, 0.50, 0.26], strength: 0.72, disc: 0.034, zenith: [0.06, 0.07, 0.20], horizon: [0.50, 0.17, 0.16],
                             clouds: 0.95, cloudColor: [0.26, 0.20, 0.32], stars: 0, fog: [0.34, 0.16, 0.20], fogDensity: 0.009, blur: 1.5)
        return .mix(calm, storm, mood)
    }

    private enum Part: Int, CaseIterable {
        case land, palm, palmSmall, tuft, crab, claw, clawTip, leg, stalk, eye, pupil, glasses, umbrella, coconut, straw, pelican, pelicanHead, jaw, wing, bigEye, bigPupil, fish
        case board, turtle, turtleHead, flipper, chick, boat, gull, gullWing, star
    }

    // MARK: Hálók

    static func parts() -> [SolidPart] {
        Part.allCases.map { part in
            switch part {
            case .land: SolidPart(mesh: ground())
            case .palm: SolidPart(mesh: .palm(height: 3.1, lean: 0.75, seed: 3), sway: 0.35)
            case .palmSmall: SolidPart(mesh: .palm(height: 2.2, lean: -0.55, seed: 8), sway: 0.40)
            case .tuft: SolidPart(mesh: .tuft(height: 0.42, blades: 26, color: 0x7FA04A, seed: 5), sway: 1.2)
            case .crab: SolidPart(mesh: crab())
            case .claw: SolidPart(mesh: claw())
            case .clawTip: SolidPart(mesh: clawTip())
            case .leg: SolidPart(mesh: leg())
            case .stalk: SolidPart(mesh: rod([0, 0.075, 0], 0.012, red))
            case .eye: SolidPart(mesh: Gaze.ballMesh(0.034))
            case .pupil: SolidPart(mesh: Gaze.pupilMesh(0.034))
            case .glasses: SolidPart(mesh: glasses())
            case .umbrella: SolidPart(mesh: umbrella())
            case .coconut: SolidPart(mesh: coconut())
            case .straw: SolidPart(mesh: straw())
            case .pelican: SolidPart(mesh: pelican())
            case .pelicanHead: SolidPart(mesh: pelicanHead())
            case .jaw: SolidPart(mesh: jaw())
            case .wing: SolidPart(mesh: wing())
            case .bigEye: SolidPart(mesh: Gaze.ballMesh(0.030, Paint(0xFFF3C4, rough: 0.08)))
            case .bigPupil: SolidPart(mesh: Gaze.pupilMesh(0.030))
            case .fish: SolidPart(mesh: fish())
            case .board: SolidPart(mesh: board())
            case .turtle: SolidPart(mesh: turtle())
            case .turtleHead: SolidPart(mesh: turtleHead())
            case .flipper: SolidPart(mesh: flipper())
            case .chick: SolidPart(mesh: chick())
            case .boat: SolidPart(mesh: boat())
            case .gull: SolidPart(mesh: gull())
            case .gullWing: SolidPart(mesh: gullWing())
            case .star: SolidPart(mesh: star())
            }
        }
    }

    private static let red = Paint(0xE2452E, rough: 0.35), white = Paint(0xFBF7EE, rough: 0.6), beak = Paint(0xF4A62A, rough: 0.4)

    private static func rod(_ to: V3, _ r: Float, _ paint: Paint) -> SolidMesh {
        var m = SolidMesh()
        m.rod(.zero, to, r, paint)
        return m
    }

    /// A homok a játékosok alatt sík, hátul a víz alá lejt.
    private static func sand(_ x: Float, _ z: Float) -> Float {
        let dunes = ease(3.2, 7, abs(x)) * (0.35 + 0.5 * bumps(x * 0.4, z * 0.4)), flat = ease(-0.6, -2.2, z)
        return (bumps(x * 1.6, z * 1.6) - 0.5) * 0.06 * flat + dunes * (1 - ease(-4, -8, z)) - 1.4 * ease(-3.4, -12, z)
    }

    private static let level: Float = -0.16

    private static func ground() -> SolidMesh {
        var m = SolidMesh()
        m.terrain(x: -16...16, near: 4.5, far: -13, rows: 90, columns: 130, { _, z in
            // A víz szélén nedves, sötét homok.
            var paint = Paint(0xE8C08A, rough: 0.95, pattern: .sand)
            let wet = ease(-3.6, -4.8, z)
            paint.color *= 1 - 0.5 * wet
            paint.rough = 0.95 - 0.65 * wet
            return paint
        }, height: sand)
        m.terrain(x: -260...260, near: -3.6, far: -380, rows: 110, columns: 120, { x, z in
            let shallow = 1 - ease(0.02, 0.85, level - sand(max(-3, min(3, x)), z))
            return Paint(0x1C7F92, rough: 0.05, pattern: .water, scale: z < -9 ? 0.05 : 0.018, glow: z < -13 ? 0 : shallow)
        }, height: { _, _ in level })
        // Szigetek a távolban, világítótoronnyal.
        let rock = Paint(0x6E5A66, rough: 0.95, pattern: .rock)
        m.boulder([-34, -1, -95], [15, 7.5, 8], rock, seed: 2)
        m.boulder([-49, -1, -100], [11, 4.5, 7], rock, seed: 5)
        m.boulder([62, -2, -160], [24, 10, 12], rock, seed: 9)
        m.lathe([-33, 4.6, -92], [[1.0, 0], [0.75, 4.2], [0.95, 4.3], [0.95, 4.7]], Paint(0xF4EEE2, rough: 0.6), columns: 20)
        m.lathe([-33, 6.0, -92], [[0.95, 0], [0.90, 1.0]], Paint(0xD6402E, rough: 0.6), columns: 20)
        m.lathe([-33, 9.3, -92], [[0.55, 0], [0.55, 0.9]], Paint(0xFFE1A0, rough: 0.3, glow: 2.2), columns: 14)
        m.lathe([-33, 10.2, -92], [[0.95, 0], [0, 0.9]], Paint(0xB63324, rough: 0.6), columns: 18)
        // Sziklák, kagylók, uszadékfa a parton.
        let grey = Paint(0x8C7C78, rough: 0.9, pattern: .rock)
        m.boulder([-3.9, 0.05, -3.4], [0.75, 0.55, 0.6], grey, seed: 1)
        m.boulder([-4.8, 0.05, -2.9], [0.55, 0.36, 0.5], grey, seed: 4)
        m.boulder([4.4, 0.0, -4.4], [0.9, 0.7, 0.7], grey, seed: 7)
        m.tube([[1.15, 0.05, -3.0], [1.6, 0.10, -3.15], [2.1, 0.08, -3.0], [2.5, 0.2, -3.2]], [0.055, 0.06, 0.045, 0.02], Paint(0xA08A74, rough: 0.9, pattern: .bark))
        var random = SplitMix64(seed: 6)
        for k in 0..<26 {
            let x = Float.random(in: -3.4...3.4, using: &random), z = Float.random(in: -3.3...1.2, using: &random)
            let paint = Paint([0xF6D9C8, 0xE9A48C, 0xFFF1DC, 0xC98FA0][k % 4], rough: 0.35)
            m.ball([x, sand(x, z) + 0.006, z], [0.026, 0.012, 0.020], paint, rows: 7, columns: 10)
        }
        // Homokvár zászlóval, vödör.
        let castle: V3 = [-1.55, 0, -2.4], wet = Paint(0xC79A62, rough: 0.95, pattern: .sand)
        m.box(castle + [0, 0.10, 0], [0.56, 0.22, 0.46], wet, round: 0.03)
        for (x, z, h) in [(Float(-0.26), Float(0.2), Float(0.36)), (0.26, 0.2, 0.36), (-0.26, -0.2, 0.36), (0.26, -0.2, 0.36), (0, 0, 0.56)] {
            m.lathe(castle + [x, 0, z], [[0.12, 0], [0.095, h - 0.06], [0.125, h - 0.05], [0.120, h], [0, h]], wet, columns: 18)
            m.lathe(castle + [x, h, z], [[0.10, 0], [0, 0.13]], wet, columns: 14)
        }
        m.rod(castle + [0, 0.66, 0], castle + [0, 0.92, 0], 0.006, Paint(0xF2EAD8))
        m.slab([[castle.x, 0.80], [castle.x + 0.16, 0.86], [castle.x, 0.92]], z: castle.z, depth: 0.006, Paint(0x2FB3C9, rough: 0.7))
        // Törölköző a rák alatt, oszlop a pelikánnak.
        m.box(crabSpot + [0, 0.012, 0.05], [0.95, 0.024, 0.66], Paint(0x2FA8B8, rough: 0.95, pattern: .weave), round: 0.008)
        for k in 0..<4 { m.box(crabSpot + [-0.36 + Float(k) * 0.24, 0.022, 0.05], [0.10, 0.012, 0.655], Paint(0xFFF2DA, rough: 0.95, pattern: .weave), round: 0.004) }
        let wood = Paint(0x8A6B50, rough: 0.9, pattern: .bark)
        m.cylinder(post + [0, -0.3, 0], radius: 0.10, height: postTop + 0.3, wood)
        m.cylinder(post + [-0.42, -0.3, -0.35], radius: 0.075, height: 0.95, wood)
        m.tube([post + [-0.10, 0.75, 0.02], post + [-0.26, 0.55, -0.1], post + [-0.42, 0.6, -0.27]], [0.018], Paint(0xD8C08A, rough: 0.9, pattern: .weave))
        return m
    }

    private static let crabSpot: V3 = [1.98, 0.0, -1.05], post: V3 = [-2.30, 0, -1.5], postTop: Float = 0.95

    private static func crab() -> SolidMesh {
        var m = SolidMesh()
        let belly = Paint(0xFFD0A8, rough: 0.5)
        m.blob([.ball(.zero, 0.15, stretch: [1.25, 0.72, 0.9], red), .ball([0, -0.045, 0.04], 0.12, stretch: [1.2, 0.6, 0.85], belly),
                .ball([-0.15, 0.03, 0], 0.05, red), .ball([0.15, 0.03, 0], 0.05, red)], blend: 0.05, cell: 0.009)
        for (x, y, r) in [(Float(-0.06), Float(0.098), Float(0.016)), (0.05, 0.102, 0.020), (0.105, 0.075, 0.013), (-0.11, 0.072, 0.012), (0.0, 0.106, 0.010)] {
            m.ball([x, y, -0.02], [r, r * 0.4, r], Paint(0xFFA079, rough: 0.4), rows: 8, columns: 12)
        }
        m.tube([[-0.05, -0.005, 0.137], [-0.025, -0.024, 0.142], [0.025, -0.024, 0.142], [0.05, -0.005, 0.137]], [0.005], Paint(0x5A1410, rough: 0.6), sides: 7)
        return m
    }

    /// Olló: kar az origóból +y felé, a végén az alsó pofa.
    private static func claw() -> SolidMesh {
        var m = SolidMesh()
        m.blob([.limb(.zero, [0, 0.12, 0], 0.026, 0.030, red), .ball([0, 0.185, 0], 0.062, stretch: [0.9, 1.1, 0.7], red), .limb([0.028, 0.21, 0], [0.036, 0.30, 0], 0.030, 0.008, red)],
               blend: 0.03, cell: 0.007)
        return m
    }

    private static func clawTip() -> SolidMesh {
        var m = SolidMesh()
        m.blob([.limb(.zero, [-0.012, 0.09, 0], 0.026, 0.007, red)], blend: 0.02, cell: 0.006)
        return m
    }

    private static func leg() -> SolidMesh {
        var m = SolidMesh()
        m.tube([.zero, [0.10, 0.035, 0], [0.16, -0.075, 0]], [0.018, 0.015, 0.004], red, sides: 9)
        return m
    }

    private static func glasses() -> SolidMesh {
        var m = SolidMesh()
        let frame = Paint(0x12131A, rough: 0.12)
        for s in [Float(-1), 1] { m.ball([s * 0.052, 0, 0], [0.046, 0.034, 0.012], frame) }
        m.rod([-0.02, 0.008, 0.004], [0.02, 0.008, 0.004], 0.006, frame)
        return m
    }

    private static func umbrella() -> SolidMesh {
        var m = SolidMesh()
        m.rod(.zero, [0, 1.42, 0], 0.017, Paint(0xF2EAD8, rough: 0.5))
        for k in 0..<10 {
            let paint = Paint(k % 2 == 0 ? 0xF25C4A : 0xFFF3DC, rough: 0.85, pattern: .weave), from = Float(k) / 10 * 2 * .pi, wide = 2 * Float.pi / 10
            // Cikkenként két réteg: kívül a vászon, belül a visszája.
            for inside in [Float(1), 0.985] {
                m.surface(9, 14, paint) { s, t in
                    let u = t < 0.5 ? t * 2 : 2 - t * 2, a = from + wide * u, scallop = 0.035 * sin(.pi * u) * s
                    let r = 0.80 * sin(s * 1.25) / sin(1.25) * inside, y = 1.40 - 0.36 * (1 - cos(s * 1.25)) / (1 - cos(1.25)) + scallop - (1 - inside)
                    return ([r * cos(a), y, r * sin(a)], normalize([cos(a) * s * 0.8, 1, sin(a) * s * 0.8]))
                }
            }
        }
        m.ball([0, 1.43, 0], 0.028, Paint(0xF25C4A, rough: 0.4))
        return m
    }

    private static func coconut() -> SolidMesh {
        var m = SolidMesh()
        m.ball(.zero, [0.088, 0.095, 0.088], Paint(0x6B4528, rough: 0.9, pattern: .bark))
        for (x, y) in [(Float(-0.026), Float(0.028)), (0.026, 0.028), (0, -0.014)] { m.ball([x, y, 0.081], [0.012, 0.012, 0.008], Paint(0x25140A, rough: 0.9), rows: 8, columns: 10) }
        return m
    }

    private static func straw() -> SolidMesh {
        var m = SolidMesh()
        m.tube([.zero, [0, 0.12, 0], [-0.01, 0.155, 0.02], [-0.02, 0.17, 0.07]], [0.0075], Paint(0xFF5C93, rough: 0.35), sides: 9)
        return m
    }

    private static func pelican() -> SolidMesh {
        var m = SolidMesh()
        m.blob([.ball([0, 0.20, 0], 0.15, stretch: [0.9, 1.05, 1.25], white), .limb([0, 0.27, 0.10], [0, 0.44, 0.12], 0.072, 0.048, white),
                .limb([0, 0.44, 0.12], [0, 0.56, 0.07], 0.046, 0.044, white), .limb([0, 0.17, -0.14], [0, 0.13, -0.27], 0.075, 0.025, white)], blend: 0.06, cell: 0.011)
        for s in [Float(-1), 1] {
            m.rod([s * 0.055, 0.075, 0.02], [s * 0.055, 0.01, 0.03], 0.014, beak)
            for a in [Float(-0.5), 0, 0.5] { m.rod([s * 0.055, 0.010, 0.03], [s * 0.055 + 0.07 * sin(a), 0.006, 0.03 + 0.08 * cos(a)], 0.009, beak) }
        }
        return m
    }

    /// Fej a felső csőrkávával, az origóban a nyak vége.
    private static func pelicanHead() -> SolidMesh {
        var m = SolidMesh()
        m.blob([.ball([0, 0.02, 0.01], 0.062, stretch: [0.95, 0.95, 1.15], white), .limb([0, 0.06, -0.05], [0, 0.10, -0.12], 0.02, 0.005, white)], blend: 0.03, cell: 0.007)
        m.blob([.limb([0, 0.005, 0.05], [0, -0.035, 0.42], 0.030, 0.015, beak), .limb([0, -0.035, 0.42], [0, -0.062, 0.435], 0.014, 0.008, Paint(0xE07A20, rough: 0.4))], blend: 0.02, cell: 0.007)
        return m
    }

    /// Alsó káva a zacskóval; az origó a csuklója.
    private static func jaw() -> SolidMesh {
        var m = SolidMesh()
        let pouch = Paint(0xF08A52, rough: 0.45)
        m.blob([.limb([0, -0.004, 0], [0, -0.004, 0.36], 0.020, 0.009, beak), .ball([0, -0.045, 0.13], 0.062, stretch: [0.55, 0.85, 2.0], pouch)], blend: 0.03, cell: 0.008)
        return m
    }

    private static func wing() -> SolidMesh {
        var m = SolidMesh()
        m.blob([.limb(.zero, [0, -0.09, -0.17], 0.06, 0.05, white), .limb([0, -0.06, -0.12], [0, -0.10, -0.30], 0.045, 0.012, Paint(0x3A3C46, rough: 0.7))], blend: 0.03, cell: 0.010)
        return m
    }

    /// A hal orra +z felé néz.
    private static func fish() -> SolidMesh {
        var m = SolidMesh()
        let silver = Paint(0x59C3D8, rough: 0.2, metal: 0.3, pattern: .scales, scale: 0.02), fin = Paint(0xFF9A3C, rough: 0.5)
        m.ball(.zero, [0.026, 0.042, 0.085], silver)
        m.slab([[-0.05, 0.05], [0, 0], [-0.05, -0.05], [-0.035, 0]], z: 0, depth: 0.008, fin)
        var tail = SolidMesh()
        tail.slab([[0, 0], [-0.055, 0.045], [-0.04, 0], [-0.055, -0.045]], z: 0, depth: 0.008, fin)
        m.add(tail, at: move(0, 0, -0.075) * turnY(-.pi / 2))
        for s in [Float(-1), 1] {
            m.ball([s * 0.020, 0.012, 0.052], 0.013, Paint(0xFFFFFF, rough: 0.1))
            m.ball([s * 0.029, 0.012, 0.055], 0.007, Paint(0x050505, rough: 0.05))
        }
        return m
    }

    private static func board() -> SolidMesh {
        var m = SolidMesh()
        m.ball(.zero, [0.95, 0.045, 0.24], Paint(0xFFD23F, rough: 0.2), rows: 14, columns: 40)
        m.ball([0, 0.006, 0], [0.93, 0.044, 0.05], Paint(0xF25C4A, rough: 0.2), rows: 14, columns: 40)
        return m
    }

    private static func turtle() -> SolidMesh {
        var m = SolidMesh()
        let skin = Paint(0x86A84E, rough: 0.6)
        m.ball([0, 0.36, 0], [0.33, 0.25, 0.30], Paint(0x4E7A3A, rough: 0.4, pattern: .scales, scale: 0.16))
        m.ring([0, 0.31, 0], radius: 0.31, thickness: 0.030, Paint(0xD9B25A, rough: 0.5))
        for (x, z) in [(Float(-0.19), Float(0.12)), (0.19, 0.12), (-0.19, -0.12), (0.19, -0.12)] { m.tube([[x, 0.28, z], [x * 1.15, 0.13, z], [x * 1.25, 0.035, z]], [0.075, 0.065, 0.075], skin) }
        return m
    }

    private static func turtleHead() -> SolidMesh {
        var m = SolidMesh()
        let skin = Paint(0x86A84E, rough: 0.6)
        m.blob([.limb([0, -0.14, -0.16], .zero, 0.07, 0.075, skin), .ball([0, 0.03, 0.03], 0.12, stretch: [1, 0.95, 1.05], skin)], blend: 0.05, cell: 0.011)
        m.tube([[-0.07, -0.02, 0.125], [0, -0.05, 0.150], [0.07, -0.02, 0.125]], [0.007], Paint(0x2F4418, rough: 0.6), sides: 7)
        m.lathe([0, 0.095, 0.01], [[0.135, 0], [0.125, 0.025], [0.085, 0.035], [0.075, 0.09], [0, 0.10]], Paint(0xF6E7C0, rough: 0.9, pattern: .weave), columns: 24)
        return m
    }

    private static func flipper() -> SolidMesh {
        var m = SolidMesh()
        m.blob([.limb(.zero, [0, -0.30, 0], 0.055, 0.05, Paint(0x86A84E, rough: 0.6))], blend: 0.03, cell: 0.012)
        return m
    }

    /// Csirke a saját kis szörfdeszkáján, búvárszemüvegben.
    private static func chick() -> SolidMesh {
        var m = SolidMesh()
        let yellow = Paint(0xFFD84A, rough: 0.85)
        m.ball(.zero, [0.20, 0.014, 0.06], Paint(0x39B6D8, rough: 0.25), rows: 10, columns: 24)
        m.blob([.ball([0, 0.10, 0], 0.075, stretch: [1.1, 1, 1], yellow), .ball([0.03, 0.20, 0], 0.058, yellow), .limb([-0.05, 0.11, 0], [-0.12, 0.16, 0], 0.03, 0.01, yellow),
                .limb([0, 0.12, 0.06], [-0.01, 0.17, 0.13], 0.02, 0.01, yellow), .limb([0, 0.12, -0.06], [-0.01, 0.17, -0.13], 0.02, 0.01, yellow)], blend: 0.03, cell: 0.008)
        m.ball([0.095, 0.195, 0], [0.028, 0.012, 0.018], Paint(0xFF7A1A, rough: 0.4), rows: 8, columns: 12)
        for s in [Float(-1), 1] { m.ball([0.068, 0.215, s * 0.028], [0.016, 0.020, 0.024], Paint(0x14202E, rough: 0.06)) }
        return m
    }

    private static func boat() -> SolidMesh {
        var m = SolidMesh()
        m.ball([0, 0.1, 0], [2.6, 0.75, 0.8], Paint(0xE9E2D4, rough: 0.4))
        m.rod([0.2, 0.5, 0], [0.2, 6.4, 0], 0.06, Paint(0x8A5A34, rough: 0.6))
        m.slab([[0.35, 0.95], [2.9, 1.1], [0.35, 6.2]], z: 0, depth: 0.04, Paint(0xFFF6E4, rough: 0.9, pattern: .weave))
        m.slab([[0.05, 5.6], [-2.2, 1.0], [0.05, 0.95]], z: 0.02, depth: 0.04, Paint(0xF2705A, rough: 0.9, pattern: .weave))
        return m
    }

    private static func gull() -> SolidMesh {
        var m = SolidMesh()
        m.blob([.limb([-0.18, 0, 0], [0.12, 0.02, 0], 0.035, 0.075, white), .ball([0.21, 0.05, 0], 0.055, white)], blend: 0.05, cell: 0.014)
        m.rod([0.25, 0.045, 0], [0.32, 0.035, 0], 0.012, beak)
        return m
    }

    private static func gullWing() -> SolidMesh {
        var m = SolidMesh()
        m.ball([0, 0, 0.26], [0.085, 0.012, 0.28], Paint(0xE4E6EC, rough: 0.7), rows: 12, columns: 18)
        m.ball([-0.03, 0.002, 0.50], [0.05, 0.010, 0.10], Paint(0x2A2C34, rough: 0.7), rows: 10, columns: 14)
        return m
    }

    private static func star() -> SolidMesh {
        var m = SolidMesh()
        let coral = Paint(0xFF7A59, rough: 0.8)
        m.blob((0..<5).map { k in
            let a = Float(k) / 5 * 2 * .pi
            return .limb(.zero, [cos(a) * 0.12, 0, sin(a) * 0.12], 0.035, 0.012, coral)
        }, blend: 0.03, cell: 0.008)
        return m
    }

    // MARK: Mozgás

    static func pose(_ now: LandMoment) -> [SolidInstance] {
        var all = [SolidInstance(part: Part.land.rawValue)]
        func put(_ part: Part, _ model: simd_float4x4, tint: V4 = [1, 1, 1, 0]) { all.append(SolidInstance(part: part.rawValue, model: model, tint: tint)) }
        put(.palm, move(-3.35, 0.12, -2.2))
        put(.palm, move(3.75, 0.1, -3.4) * turnY(.pi) * grow(1.08))
        put(.palmSmall, move(3.05, 0, -1.75) * grow(1.12))
        put(.palmSmall, move(-4.7, 0.25, -4.2) * turnY(2.2))
        for (x, z, s) in [(Float(-2.75), Float(-1.9), Float(1)), (-3.2, -1.3, 1.2), (2.75, -1.95, 0.9), (3.3, -1.2, 1.25), (-3.9, -2.6, 1.3), (4.2, -2.4, 1.3)] {
            put(.tuft, move(x, sand(x, z) - 0.02, z) * turnY(x * 7) * grow(s))
        }
        put(.star, move(-1.25, 0.012, 0.35) * turnY(0.4))
        put(.star, move(2.35, 0.012, 0.25) * turnY(1.1) * grow(0.8))
        func place(_ part: Part, _ model: simd_float4x4) { put(part, model) }
        func add(_ more: [SolidInstance]) { all += more }
        crabScene(now, place, add)
        pelicanScene(now, place, add)
        surfers(now, place)

        let calm: Float = now.isCalm ? 0.3 : 1
        put(.boat, move(-14 + swing(now.time, 190) * 10, 0.1 + swing(now.time, 5) * 0.15 * calm, -62) * turnZ(swing(now.time, 6.3) * 0.05 * calm) * turnY(0.3))
        for k in 0..<4 {
            let a = Float(loop(now.time, every: 38, delay: Double(k) * 1.3) / 38 * 2 * .pi) + Float(k / 2) * 2.4
            let p: V3 = [cos(a) * (9 + Float(k)) + 1, 6.2 + Float(k) * 0.5 + sin(a * 2) * 0.6, -20 + sin(a) * 6]
            let base = move(p) * turnY(-a - .pi / 2) * turnX(0.25) * grow(1.5), flap = swing(now.time, 0.95, Double(k) * 0.23) * 0.5 * during(loop(now.time, every: 7, delay: Double(k)), 0, 4) * calm
            put(.gull, base)
            for s in [Float(-1), 1] { put(.gullWing, base * move(0, 0.03, s * 0.03) * turnY(s < 0 ? .pi : 0) * turnX(-flap - 0.12)) }
        }
        return all
    }

    /// 36 mp: 7-nél hull a kókusz, 7,6-nál pattan az ernyőn, 8,6-nál a rák elkapja, 11–22 között issza, 25-nél eldobja.
    private static func crabScene(_ now: LandMoment, _ put: (Part, simd_float4x4) -> Void, _ add: ([SolidInstance]) -> Void) {
        let t = loop(now.time, every: 36), calm: Float = now.isCalm ? 0.4 : 1
        // A rák nagyobb a mintájánál; a talppontja körül nő.
        let big = move(crabSpot) * grow(1.45) * move(-crabSpot)
        let pole = crabSpot + [0.30, 0, -0.42], top = pole + [-0.05, 1.42, 0.03]
        let nut: V3 = [2.33, 2.42, -1.55]
        let sip = during(t, 11, 22, soft: 0.8), breath = swing(now.time, 2.6) * 0.008 * calm, startle = during(t, 7.65, 9.4, soft: 0.25)
        let body = crabSpot + [0, 0.155 + breath + startle * 0.05, 0]
        let tilt = move(body) * turnX(-0.28) * turnZ(swing(now.time, 5.2) * 0.04 * calm + 0.05 * sip * swing(now.time, 1.1))
        put(.crab, big * tilt)

        let hit = t >= 7.6 ? exp(-(t - 7.6) * 3.2) * sin((t - 7.6) * 15) : 0
        put(.umbrella, move(pole) * turnZ(0.10 + hit * 0.10) * turnX(0.10) * grow([1, 1 - max(0, hit) * 0.12, 1]))

        let hand = body + [-0.30, 0.20, 0.13], held = big * V4(hand, 1), grip: V3 = [held.x, held.y, held.z], toss: V3 = [3.4, 0.1, -3.0]
        var nutPlace = nut + [0, 0, 0], spin: Float = 0, size: Float = 1
        if t < 7 { nutPlace.x += during(t, 5.4, 7, soft: 0.3) * swing(now.time, 0.32) * 0.012 }
        else if t < 7.6 { let k = (t - 7) / 0.6; nutPlace = nut + (top + [0, 0.09, 0] - nut) * pow(k, 1.6) }
        else if t < 8.6 { let k = (t - 7.6) / 1.0; nutPlace = arc(top + [0, 0.09, 0], grip, k, lift: 0.55); spin = -2 * .pi * k }
        else if t < 25 { nutPlace = grip + [0, 0.012 * swing(now.time, 1.1) * sip, 0] }
        else if t < 26.2 { let k = (t - 25) / 1.2; nutPlace = arc(grip, toss, k, lift: 1.0); spin = 4 * .pi * k }
        else { let k = ease(28, 35, t); nutPlace = toss + (nut - toss) * k; size = max(0.001, 1 - ease(26.2, 26.8, t)) + (ease(35, 35.9, t)) * 0.999 }
        put(.coconut, move(nutPlace) * turnZ(spin) * grow(size * 1.15))
        let drink = during(t, 9.6, 24.4, soft: 0.5)
        put(.straw, move(nutPlace + [0.02, 0.07, 0.02]) * turnY(1.75) * grow(max(0.001, 1.25 * drink)))

        // Szemek a kocsányon: a kókuszra, különben a gyümölcsökre néznek; ivás közben hunyorítanak.
        let watch = max(during(t, 5.6, 9.6, soft: 0.4), during(t, 24.6, 27, soft: 0.4))
        var target = simd_mix(V3(-0.4 + swing(now.time, 9), 1.4, 3), now.focus, V3(repeating: now.attention))
        target += (nutPlace - target) * watch
        for s in [Float(-1), 1] {
            let stalk = big * tilt * move(s * 0.052, 0.085, 0.055) * turnZ(-s * 0.12 + swing(now.time, 3.1) * 0.05) * grow([1, 1 + 0.35 * startle, 1])
            put(.stalk, stalk)
            let end = stalk * V4(0, 0.10, 0, 1), eye = move(V3(end.x, end.y, end.z)) * grow(1.45)
            add(Gaze(ball: Part.eye.rawValue, pupil: Part.pupil.rawValue, radius: 0.034).pose(eye, [.zero], target: target, blink: max(blinking(now.time), sip * 0.55)))
        }
        // A napszemüveg ijedtében feltolódik, aztán visszacsúszik.
        put(.glasses, big * tilt * move(0, 0.178 + 0.085 * startle, 0.095 - 0.03 * startle) * turnX(-0.25 * startle))

        // Bal olló: nyúl és tart; jobb: integet, tátog.
        let hold = ease(7.6, 8.5, t) - ease(25.1, 26, t), leftRoot = body + [-0.17, 0.05, 0.05], rightRoot = body + [0.17, 0.05, 0.05]
        let up = simd_mix(V3(-0.45, 0.75, 0.25), normalize(hand - leftRoot + [0, -0.05, 0]), V3(repeating: hold))
        let left = move(leftRoot) * reach(up) * turnX(.pi), right = move(rightRoot) * reach([0.5 + 0.18 * swing(now.time, 1.9) * calm, 0.8, 0.2]) * turnX(.pi)
        for (arm, open) in [(left * grow([1, 1 - 0.12 * hold, 1]), 0.35 + 0.35 * hold), (right, 0.30 + 0.25 * max(0, swing(now.time, 0.95)) * during(loop(now.time, every: 8), 1, 4))] {
            put(.claw, big * arm)
            put(.clawTip, big * arm * move(-0.024, 0.215, 0) * turnZ(open))
        }
        for k in 0..<3 {
            for s in [Float(-1), 1] {
                let tap = max(0, swing(now.time, 1.4, Double(k) * 0.12)) * 0.12 * calm * during(loop(now.time, every: 9), 2, 7)
                put(.leg, big * tilt * move(s * 0.13, -0.045, 0.07 - Float(k) * 0.065) * turnY(s < 0 ? .pi : 0) * turnY(s * (0.35 - Float(k) * 0.35)) * turnZ(tap - 0.1))
            }
        }
    }

    /// 26 mp: 8-tól ficánkol a zacskóban a hal, 10-nél kiugrik, 11,3-nál a pelikán visszakapja, 12-kor nyel, 13-nál elégedetten csukja a szemét.
    private static func pelicanScene(_ now: LandMoment, _ put: (Part, simd_float4x4) -> Void, _ add: ([SolidInstance]) -> Void) {
        let t = loop(now.time, every: 26, delay: 4), calm: Float = now.isCalm ? 0.4 : 1
        let base = move(post + [0, postTop, 0]) * turnY(0.75) * grow([1, 1 + swing(now.time, 3.6) * 0.012, 1])
        put(.pelican, base)
        let flap = during(t, 9.9, 11.8, soft: 0.25) * (0.7 + 0.3 * swing(now.time, 0.34)) * calm + 0.05
        for s in [Float(-1), 1] { put(.wing, base * move(s * 0.125, 0.29, 0.05) * turnZ(s * flap * 1.3) * turnX(-flap * 0.3)) }

        let neck = base * V4(0, 0.59, 0.07, 1), wiggle = during(t, 8, 10, soft: 0.4)
        let mouth: V3 = V3(neck.x, neck.y, neck.z) + [0.16, -0.02, 0.17], peak = mouth + [0.10, 0.42, 0.06]
        let leap = max(0, min(1, (t - 10) / 1.3)), fishPlace = arc(mouth, mouth, leap, lift: 0.42)
        let watch = during(t, 9.9, 11.6, soft: 0.3)
        var target = simd_mix(V3(0.6 + swing(now.time, 8) * 1.5, 1.2, 3), now.focus, V3(repeating: now.attention))
        target += (peak - target) * watch
        let from = V3(neck.x, neck.y, neck.z), gulp = during(t, 11.7, 13.2, soft: 0.4)
        let head = move(from) * aim(from: from, to: target, limit: 0.95) * turnX(-0.35 * watch - 0.55 * gulp) * turnZ(wiggle * swing(now.time, 0.4) * 0.10 * calm)
        put(.pelicanHead, head)
        let open = ease(9.9, 10.05, t) - ease(11.25, 11.45, t), bulge = 1 + wiggle * (0.5 + 0.3 * swing(now.time, 0.3)) + 0.4 * during(t, 11.3, 12.2, soft: 0.3)
        put(.jaw, head * move(0, -0.022, 0.045) * turnX(0.75 * open + 0.09) * grow([bulge, bulge, 1]))
        add(Gaze(ball: Part.bigEye.rawValue, pupil: Part.bigPupil.rawValue, radius: 0.030)
            .pose(head, [[-0.046, 0.038, 0.034], [0.046, 0.038, 0.034]], target: target, blink: max(blinking(now.time, every: 5.1, delay: 1), during(t, 12, 14.5, soft: 0.4))))
        put(.fish, move(fishPlace) * turnY(0.8) * turnX(-1.3 + leap * 2.6) * turnZ(swing(now.time, 0.28) * 0.35 * calm) * grow(max(0.001, 1.2 * (ease(9.95, 10.1, t) - ease(11.2, 11.32, t)))))
    }

    /// 44 mp: a teknős balról jobbra siklik; 16-nál fordul egyet a hullám tetején, a hátán végig ott a szörföző csirke. Kint a kép szélén túl merül le, és úszik vissza.
    private static func surfers(_ now: LandMoment, _ put: (Part, simd_float4x4) -> Void) {
        let t = loop(now.time, every: 44, delay: -9), calm: Float = now.isCalm ? 0.35 : 1
        // Végig egyenletesen siklik, a széleken kívül, víz alatt fordul vissza.
        let ride: Float = t < 30 ? -11 + 22 * t / 30 : 11 - 22 * ease(30, 44, t), sink = during(t, 28.5, 43.9, soft: 1.2)
        let bob = swing(now.time, 2.9) * 0.07 * calm
        let spin = 2 * .pi * ease(13.4, 15.4, t), jump = during(t, 13.4, 15.4, soft: 0.9) * 0.55 * calm
        let base = move(ride, level + 0.10 + bob + jump - 3 * sink, -9.5) * turnY(-0.30 + spin) * turnZ(0.10 + swing(now.time, 2.9, 0.2) * 0.09 * calm)
        put(.board, base * grow(1.25))
        put(.turtle, base * move(0, 0.05, 0) * grow(1.25))
        let head = base * move(0.44, 0.72, 0.04) * turnY(1.0) * turnZ(swing(now.time, 1.7) * 0.10 * calm) * grow(1.25)
        put(.turtleHead, head)
        for s in [Float(-1), 1] {
            let eye = head * move(s * 0.055, 0.055, 0.122) * grow(1.05)
            put(.eye, eye)
            put(.pupil, eye * move(0.004, 0, 0.026))
            put(.flipper, base * move(0.10, 0.48, s * 0.30) * reach([0.15, 0.55 + swing(now.time, 1.3, Double(s) * 0.2) * 0.3 * calm, s]) * grow(1.25))
        }
        put(.chick, base * move(-0.02, 0.80 + jump * 0.35, 0) * turnZ(swing(now.time, 1.2) * 0.12 * calm) * turnY(-spin * 2) * grow(1.35))
    }
}
