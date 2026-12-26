import BeatCore
import Foundation
import simd
import SolidKit

/// Akvárium: az ablak egy óriásakvárium fala. A polip belülről mossa az üveget, és utánozza a kezet, a végén habszakállat növeszt.
/// A gömbhal felfújódik és pörögve leereszt, a kincsesládából napszemüveges rák int ki, a teknős pedig nekiúszik az üvegnek.
enum Aquarium: Room {
    static let look = RoomLook(wall: Paint.linear(0x2A7C98), floor: Paint.linear(0xB89A68), lamp: [0.1, 3.0, -1.7], lampColor: [0.86, 0.90, 0.92],
                               lights: [.init(place: [-1.7, 2.3, -1.6], color: [0.14, 0.42, 0.50], reach: 3.2),
                                        .init(place: [1.6, 2.2, -2.2], color: [0.40, 0.22, 0.48], reach: 3.0),
                                        .init(place: [0.0, 2.0, -0.7], color: [0.34, 0.36, 0.34], reach: 3.0),
                                        .init(place: [0.92, 0.95, -1.35], color: [0.45, 0.28, 0.08], reach: 1.1)],
                               fog: Paint.linear(0x1B7E9E), fogDensity: 0.13, caustics: 0.75)

    private enum Part: Int, CaseIterable {
        case room, fishA, tailA, fishB, tailB, fishC, tailC, weed, tentacle, bubble
        case octoHead, octoArm, sponge, eye, pupil, mouthO
        case puffer, spikes, fin, blush
        case lid, crab, claw
        case turtle, turtleHead, flipper, star, foam
    }

    // MARK: Hálók

    static func parts() -> [SolidPart] {
        Part.allCases.map { part in
            switch part {
            case .room: SolidPart(mesh: seabed())
            case .fishA: SolidPart(mesh: fish(0xFFC21C, band: 0x23326E, fin: 0xFF9A1F))
            case .tailA: SolidPart(mesh: fishTail(0xFF9A1F))
            case .fishB: SolidPart(mesh: fish(0x2E7BFF, band: 0x8FF3FF, fin: 0xFFD93A))
            case .tailB: SolidPart(mesh: fishTail(0xFFD93A))
            case .fishC: SolidPart(mesh: fish(0xF4527A, band: 0xFFF3E6, fin: 0x9B4BD6))
            case .tailC: SolidPart(mesh: fishTail(0x9B4BD6))
            case .weed: SolidPart(mesh: blade())
            case .tentacle: SolidPart(mesh: tentacle())
            case .bubble: SolidPart(mesh: bubble())
            case .octoHead: SolidPart(mesh: octopusHead())
            case .octoArm: SolidPart(mesh: octopusArm())
            case .sponge: SolidPart(mesh: sponge())
            case .eye: SolidPart(mesh: ball(1, Paint(0xFBFBF4, rough: 0.12, glow: 0.12)))
            case .pupil: SolidPart(mesh: pupil())
            case .mouthO: SolidPart(mesh: mouthO())
            case .puffer: SolidPart(mesh: pufferBody())
            case .spikes: SolidPart(mesh: pufferSpikes())
            case .fin: SolidPart(mesh: pufferFin())
            case .blush: SolidPart(mesh: blush())
            case .lid: SolidPart(mesh: chestLid())
            case .crab: SolidPart(mesh: crab())
            case .claw: SolidPart(mesh: claw())
            case .turtle: SolidPart(mesh: turtleBody())
            case .turtleHead: SolidPart(mesh: turtleHead())
            case .flipper: SolidPart(mesh: flipper())
            case .star: SolidPart(mesh: star())
            case .foam: SolidPart(mesh: ball(1, Paint(0xF4FBFF, rough: 0.35, glow: 0.22), rows: 10, columns: 14))
            }
        }
    }

    private static func ball(_ r: Float, _ paint: Paint, rows: Int = 16, columns: Int = 24) -> SolidMesh {
        var m = SolidMesh()
        m.ball(.zero, V3(repeating: r), paint, rows: rows, columns: columns)
        return m
    }

    // MARK: Halak

    /// +x felé néző, kb. 0,22 m-es hal; a farka külön darab.
    private static func fish(_ body: UInt32, band: UInt32, fin: UInt32) -> SolidMesh {
        var m = SolidMesh()
        let skin = Paint(body, rough: 0.28, metal: 0.15, pattern: .scales, scale: 0.022, glow: 0.10), stripe = Paint(band, rough: 0.3, glow: 0.16)
        let finPaint = Paint(fin, rough: 0.35, glow: 0.14)
        m.ball(.zero, [0.110, 0.066, 0.034], skin, rows: 14, columns: 20)
        // A csíkok vékony, a testnél alig nagyobb korongok.
        for (x, s) in [(Float(0.030), Float(0.93)), (-0.040, 0.91)] {
            m.ball([x, 0, 0], [0.012, 0.066 * s + 0.002, 0.034 * s + 0.0025], stripe, rows: 14, columns: 16)
        }
        m.slab([[-0.055, 0.050], [0.040, 0.055], [-0.005, 0.098], [-0.070, 0.100]], z: 0, depth: 0.006, finPaint)
        m.slab([[-0.050, -0.050], [-0.055, -0.090], [-0.005, -0.085], [0.020, -0.055]], z: 0, depth: 0.006, finPaint)
        for s in [Float(-1), 1] {
            m.ball([0.005, -0.015, s * 0.037], [0.028, 0.014, 0.004], finPaint, rows: 8, columns: 10)
            m.ball([0.066, 0.012, s * 0.028], [0.019, 0.019, 0.008], Paint(0xFFFFFF, rough: 0.1, glow: 0.2), rows: 10, columns: 14)
            m.ball([0.072, 0.012, s * 0.035], [0.010, 0.010, 0.005], Paint(0x060810, rough: 0.05), rows: 8, columns: 12)
        }
        m.tube([[0.104, -0.010, 0], [0.090, -0.022, 0]], [0.006], Paint(0x8A2A30, rough: 0.5), sides: 6)
        return m
    }

    private static func fishTail(_ color: UInt32) -> SolidMesh {
        var m = SolidMesh()
        m.slab([[0.012, -0.016], [0.012, 0.016], [-0.075, 0.064], [-0.048, 0], [-0.075, -0.064]], z: 0, depth: 0.007, Paint(color, rough: 0.35, glow: 0.14))
        return m
    }

    /// Egy tengerifűszál negyede.
    private static func blade() -> SolidMesh {
        var m = SolidMesh()
        m.ball([0, 0.10, 0], [0.030, 0.125, 0.007], Paint(0x3FA356, rough: 0.55, glow: 0.04), rows: 10, columns: 12)
        m.rod([0, 0, 0.006], [0, 0.19, 0.006], 0.004, Paint(0x9BD86A, rough: 0.6))
        return m
    }

    private static func tentacle() -> SolidMesh {
        var m = SolidMesh()
        m.tube([.zero, [0.008, 0.075, 0], [0, 0.145, 0.006]], [0.018, 0.012, 0.010], Paint(0xF27BC0, rough: 0.35, glow: 0.14), sides: 8, smooth: 3)
        m.ball([0, 0.150, 0.006], [0.015, 0.015, 0.015], Paint(0xFFE06A, rough: 0.3, glow: 0.45), rows: 7, columns: 10)
        return m
    }

    private static func bubble() -> SolidMesh {
        var m = SolidMesh()
        m.ring(.zero, normal: [0, 0, 1], radius: 1, thickness: 0.09, Paint(0xBFF2FF, rough: 0.05, glow: 0.55))
        m.ball([-0.42, 0.42, 0], [0.20, 0.20, 0.08], Paint(0xFFFFFF, rough: 0.05, glow: 0.9), rows: 8, columns: 10)
        return m
    }

    // MARK: Polip

    private static let octoSkin = Paint(0xE4604E, rough: 0.38), octoSpot = Paint(0xF59A78, rough: 0.4)

    private static func octopusHead() -> SolidMesh {
        var m = SolidMesh()
        m.blob([
            .ball([0, 0.11, -0.05], 0.19, stretch: [1, 1.08, 1], octoSkin), .ball([0, -0.04, 0.02], 0.155, stretch: [1.1, 0.8, 1], octoSkin),
            .ball([-0.078, 0.065, 0.085], 0.080, octoSkin), .ball([0.078, 0.065, 0.085], 0.080, octoSkin),
        ], blend: 0.07, cell: 0.012)
        for (x, y, z, r) in [(Float(-0.11), Float(0.24), Float(0.075), Float(0.028)), (0.04, 0.29, 0.07, 0.020), (0.12, 0.20, 0.085, 0.024), (-0.02, 0.215, 0.12, 0.014)] {
            m.ball([x, y, z], [r, r, r * 0.45], octoSpot, rows: 8, columns: 12)
        }
        m.tube([[-0.055, -0.050, 0.170], [-0.022, -0.072, 0.180], [0.022, -0.072, 0.180], [0.055, -0.050, 0.170]], [0.007], Paint(0x6E1C22, rough: 0.5), sides: 8)
        return m
    }

    /// Az origótól +z felé 0,1 m hosszú karszelet, alul tapadókoronggal.
    private static func octopusArm() -> SolidMesh {
        var m = SolidMesh()
        m.tube([.zero, [0, 0, 0.1]], [0.05], octoSkin, sides: 12, smooth: 1)
        m.ball([0, -0.047, 0.05], [0.026, 0.010, 0.026], Paint(0xFFD0BC, rough: 0.35), rows: 6, columns: 12)
        m.ball([0, -0.056, 0.05], [0.010, 0.004, 0.010], Paint(0xB8463C, rough: 0.5), rows: 5, columns: 8)
        return m
    }

    private static func sponge() -> SolidMesh {
        var m = SolidMesh()
        m.box(.zero, [0.18, 0.125, 0.055], Paint(0xFFD43C, rough: 0.95, pattern: .concrete, glow: 0.10), round: 0.025)
        // A zöld dörzsi az üveg felőli oldal; a széle körben látszik.
        m.box([0, 0, -0.030], [0.195, 0.14, 0.022], Paint(0x2FA66A, rough: 0.95, pattern: .weave), round: 0.010)
        for (x, y) in [(Float(-0.05), Float(0.025)), (0.03, -0.02), (0.055, 0.03), (-0.02, -0.035)] {
            m.ball([x, y, 0.028], [0.012, 0.012, 0.003], Paint(0xC9921C, rough: 1), rows: 6, columns: 8)
        }
        return m
    }

    private static func pupil() -> SolidMesh {
        var m = ball(1, Paint(0x0A0C14, rough: 0.04))
        m.ball([-0.34, 0.38, 0.86], [0.26, 0.26, 0.2], Paint(0xFFFFFF, rough: 0.1, glow: 1.0), rows: 8, columns: 10)
        return m
    }

    private static func mouthO() -> SolidMesh {
        var m = SolidMesh()
        m.ring(.zero, normal: [0, 0, 1], radius: 0.028, thickness: 0.012, Paint(0xC2505E, rough: 0.35))
        m.ball([0, 0, -0.008], [0.026, 0.026, 0.006], Paint(0x3A0E16, rough: 0.8))
        return m
    }

    // MARK: Gömbhal

    private static func pufferBody() -> SolidMesh {
        var m = SolidMesh()
        m.ball(.zero, [0.165, 0.155, 0.150], Paint(0xF2B630, rough: 0.45, pattern: .scales, scale: 0.05, glow: 0.05), rows: 28, columns: 40)
        m.ball([0, -0.045, 0.028], [0.143, 0.112, 0.130], Paint(0xFFF0C8, rough: 0.5, glow: 0.05), rows: 24, columns: 32)
        for (x, y, z) in [(Float(-0.07), Float(0.125), Float(0.055)), (0.05, 0.135, 0.050), (0.0, 0.148, -0.01), (0.11, 0.08, 0.075), (-0.115, 0.075, 0.07)] {
            m.ball([x, y, z], [0.020, 0.012, 0.020], Paint(0x8A5A1E, rough: 0.6), rows: 8, columns: 10)
        }
        return m
    }

    /// A tüskék: leeresztve a test alá húzódnak.
    private static func pufferSpikes() -> SolidMesh {
        var m = SolidMesh()
        let paint = Paint(0xD9801F, rough: 0.5)
        for i in 0..<64 {
            let y = 1 - 2 * (Float(i) + 0.5) / 64, r = (1 - y * y).squareRoot(), a = Float(i) * 2.39996
            let n: V3 = [cos(a) * r, y, sin(a) * r]
            // Az arc körül nincs tüske.
            guard !(n.z > 0.55 && n.y > -0.5) else { continue }
            let p = n * V3(0.160, 0.150, 0.145)
            m.tube([p, p + n * 0.045], [0.011, 0.001], paint, sides: 6, smooth: 1)
        }
        return m
    }

    private static func pufferFin() -> SolidMesh {
        var m = SolidMesh()
        m.slab([[0, -0.018], [0.085, -0.052], [0.105, 0], [0.085, 0.052], [0, 0.018]], z: 0, depth: 0.008, Paint(0xFF8A2A, rough: 0.4, glow: 0.1))
        return m
    }

    private static func blush() -> SolidMesh {
        var m = SolidMesh()
        m.ball(.zero, [0.040, 0.026, 0.010], Paint(0xFF4F6A, rough: 0.6, glow: 0.35))
        return m
    }

    // MARK: Láda és rák

    private static let chest: V3 = [0.88, 0.40, -1.65]

    private static func chestLid() -> SolidMesh {
        var m = SolidMesh()
        let wood = Paint(0x8A5228, rough: 0.55, pattern: .wood), brass = Paint(0xE0B44A, rough: 0.28, metal: 1)
        // A zsanér az origóban, a fedél előrefelé (+z) nyúlik, ívesen.
        for k in 0..<7 {
            let a = (Float(k) + 0.5) / 7 * .pi
            var board = SolidMesh()
            board.box(.zero, [0.60, 0.022, 0.078], wood, round: 0.006)
            for x in [Float(-0.24), 0.24] { board.box([x, 0.004, 0], [0.045, 0.024, 0.082], brass, round: 0.004) }
            m.add(board, at: move(0, sin(a) * 0.12, 0.17 - cos(a) * 0.17) * turnX(-atan2(0.12 * cos(a), 0.17 * sin(a))))
        }
        for side in [Float(-1), 1] {
            var cap = SolidMesh()
            cap.slab((0...10).map { let a = Float($0) / 10 * .pi; return [cos(a) * 0.168, sin(a) * 0.118] }, z: 0, depth: 0.022, wood)
            m.add(cap, at: move(side * 0.29, 0, 0.17) * turnY(.pi / 2))
        }
        m.box([0, 0.012, 0.343], [0.07, 0.07, 0.02], brass, round: 0.008)
        return m
    }

    private static func chestBox(_ m: inout SolidMesh) {
        let wood = Paint(0x8A5228, rough: 0.55, pattern: .wood), brass = Paint(0xE0B44A, rough: 0.28, metal: 1)
        m.box(chest + [0, -0.09, 0.16], [0.60, 0.20, 0.025], wood)
        m.box(chest + [0, -0.09, -0.16], [0.60, 0.20, 0.025], wood)
        for s in [Float(-1), 1] {
            m.box(chest + [s * 0.29, -0.09, 0], [0.025, 0.20, 0.34], wood)
            m.box(chest + [s * 0.24, -0.09, 0.175], [0.05, 0.21, 0.014], brass, round: 0.004)
        }
        m.box(chest + [0, -0.18, 0], [0.60, 0.025, 0.34], wood)
        m.box(chest + [0, -0.035, 0.180], [0.09, 0.09, 0.016], brass, round: 0.01)
        m.ball(chest + [0, -0.040, 0.192], [0.012, 0.018, 0.004], Paint(0x2A1A08, rough: 0.6))
        // Aranypénz és drágakövek.
        var random = SplitMix64(seed: 31)
        for _ in 0..<70 {
            let x = Float.random(in: -0.25...0.25, using: &random), z = Float.random(in: -0.12...0.12, using: &random)
            var coin = SolidMesh()
            coin.cylinder(.zero, radius: 0.034, height: 0.010, Paint(0xFFC83C, rough: 0.22, metal: 1, glow: 0.12))
            let y = -0.055 + 0.04 * (1 - abs(x) * 3) + Float.random(in: -0.02...0.012, using: &random)
            m.add(coin, at: move(chest + [x, y, z]) * turnX(Float.random(in: -0.5...0.6, using: &random)) * turnZ(Float.random(in: -0.5...0.5, using: &random)))
        }
        for (x, y, z, hex) in [(Float(-0.18), Float(0.0), Float(0.11), UInt32(0xE0284A)), (0.20, -0.005, 0.09, 0x2FD080), (-0.06, 0.005, 0.12, 0x3A8CFF), (0.09, -0.01, 0.13, 0xC060F0)] {
            m.lathe(chest + [x, y - 0.03, z], [[0, 0], [0.032, 0.030], [0.020, 0.048], [0, 0.050]], Paint(hex, rough: 0.05, metal: 0.4, glow: 0.35), columns: 7)
        }
        for k in 0..<12 {
            let a = Float(k) / 11
            m.ball(chest + [0.22 + 0.11 * a, 0.03 - a * 0.20, 0.17 + 0.03 * sin(a * 3)], V3(repeating: 0.017), Paint(0xFFF2E6, rough: 0.15, glow: 0.15), rows: 8, columns: 12)
        }
    }

    private static func crab() -> SolidMesh {
        var m = SolidMesh()
        let shell = Paint(0xEE4A2C, rough: 0.3, glow: 0.05), dark = Paint(0x10141C, rough: 0.04, metal: 0.5), gold = Paint(0xFFD05A, rough: 0.2, metal: 1)
        m.blob([.ball([0, 0, 0], 0.085, stretch: [1.6, 1, 1], shell), .ball([0, -0.04, 0.02], 0.065, stretch: [1.6, 0.8, 1], Paint(0xFFA274, rough: 0.4))],
               blend: 0.04, cell: 0.007)
        for s in [Float(-1), 1] {
            m.tube([[s * 0.040, 0.06, 0.035], [s * 0.050, 0.135, 0.05]], [0.014, 0.012], shell, sides: 10)
            m.ball([s * 0.052, 0.150, 0.052], 0.032, Paint(0xFBFBF4, rough: 0.1, glow: 0.1))
            // Napszemüveg.
            m.ball([s * 0.058, 0.148, 0.090], [0.050, 0.036, 0.010], dark, rows: 12, columns: 18)
            m.ring([s * 0.058, 0.148, 0.091], normal: [0, 0, 1], radius: 0.043, thickness: 0.006, gold)
            m.rod([s * 0.102, 0.155, 0.085], [s * 0.115, 0.160, 0.030], 0.005, gold)
            m.tube([[s * 0.035, 0.165, 0.102], [s * 0.062, 0.170, 0.102]], [0.003], Paint(0xFFFFFF, rough: 0.1, glow: 0.8), sides: 5)
            for k in 0..<3 {
                let z = Float(k) * 0.035 - 0.03
                m.tube([[s * 0.12, -0.01, z], [s * 0.19, 0.0, z], [s * 0.21, -0.07, z]], [0.016, 0.012, 0.006], shell, sides: 8)
            }
        }
        m.ring([0, 0.148, 0.094], normal: [0, 1, 0], radius: 0.012, thickness: 0.004, gold)
        m.tube([[-0.042, 0.000, 0.098], [-0.015, -0.022, 0.106], [0.020, -0.020, 0.106], [0.048, 0.008, 0.096]], [0.006], Paint(0x4A0C10, rough: 0.5), sides: 8)
        return m
    }

    /// Olló az origótól fölfelé.
    private static func claw() -> SolidMesh {
        var m = SolidMesh()
        let shell = Paint(0xEE4A2C, rough: 0.3, glow: 0.05)
        m.blob([
            .limb(.zero, [0, 0.085, 0], 0.020, 0.022, shell), .ball([0, 0.125, 0], 0.040, stretch: [1, 1.15, 0.7], shell),
            .limb([-0.022, 0.14, 0], [-0.030, 0.215, 0], 0.022, 0.006, shell), .limb([0.022, 0.14, 0], [0.046, 0.19, 0], 0.018, 0.006, shell),
        ], blend: 0.018, cell: 0.006)
        return m
    }

    // MARK: Teknős

    private static let turtleGreen = Paint(0x6DBA62, rough: 0.5, pattern: .scales, scale: 0.045, glow: 0.03)

    private static func turtleBody() -> SolidMesh {
        var m = SolidMesh()
        m.blob([.ball([0, 0.02, -0.02], 0.20, stretch: [1.35, 0.85, 1.5], Paint(0x7A5A26, rough: 0.35)),
                .ball([0, -0.075, 0.0], 0.15, stretch: [1.55, 0.6, 1.7], Paint(0xEAD694, rough: 0.55)),
                .limb([0, -0.02, 0.20], [0, 0.0, 0.33], 0.085, 0.075, turtleGreen), .limb([0, -0.05, -0.27], [0, -0.07, -0.40], 0.045, 0.012, turtleGreen)],
               blend: 0.03, cell: 0.014)
        // Domború pajzslemezek.
        let plates: [UInt32] = [0xC8902E, 0xA8741F, 0xD9A53C]
        for (i, (x, z)) in [(Float(0), Float(-0.02)), (0, 0.145), (0, -0.185), (0.14, 0.06), (-0.14, 0.06), (0.14, -0.105), (-0.14, -0.105)].enumerated() {
            let u = x / 0.27, w = (z + 0.02) / 0.30, y = 0.02 + 0.17 * max(0, 1 - u * u - w * w).squareRoot()
            let n = normalize(V3(u / 0.27 * 0.17, (y - 0.02) / 0.17, w / 0.30 * 0.17))
            var plate = SolidMesh()
            plate.ball(.zero, [0.072, 0.022, 0.078], Paint(plates[i % 3], rough: 0.25, pattern: .marble), rows: 10, columns: 6)
            m.add(plate, at: move(V3(x, y - 0.006, z)) * simd_float4x4(simd_quatf(from: [0, 1, 0], to: n)))
        }
        m.ring([0, -0.015, -0.02], radius: 0.268, thickness: 0.022, Paint(0x5A3F18, rough: 0.4))
        return m
    }

    private static func turtleHead() -> SolidMesh {
        var m = SolidMesh()
        m.blob([.ball([0, 0, 0], 0.125, stretch: [1.05, 0.95, 1], turtleGreen), .ball([0, -0.035, 0.075], 0.075, stretch: [1.2, 0.85, 1], turtleGreen)],
               blend: 0.04, cell: 0.008)
        for s in [Float(-1), 1] {
            m.ball([s * 0.024, -0.012, 0.150], 0.008, Paint(0x1E3A1A, rough: 0.6))
            m.ball([s * 0.090, -0.035, 0.085], [0.022, 0.016, 0.012], Paint(0xF08A8A, rough: 0.6))
        }
        m.tube([[-0.055, -0.055, 0.130], [-0.022, -0.072, 0.146], [0.022, -0.072, 0.146], [0.055, -0.055, 0.130]], [0.006], Paint(0x1E3A1A, rough: 0.6), sides: 7)
        return m
    }

    /// Úszóláb az origótól +x felé.
    private static func flipper() -> SolidMesh {
        var m = SolidMesh()
        m.blob([.limb([0.02, 0, 0], [0.15, 0, 0.0], 0.052, 0.062, turtleGreen), .limb([0.15, 0, 0], [0.30, 0, -0.07], 0.062, 0.018, turtleGreen)],
               blend: 0.03, cell: 0.010)
        return m
    }

    private static func star() -> SolidMesh {
        var m = SolidMesh()
        let outline: [SIMD2<Float>] = (0..<10).map { let a = Float($0) / 10 * 2 * .pi + .pi / 2, r: Float = $0 % 2 == 0 ? 0.055 : 0.024; return [cos(a) * r, sin(a) * r] }
        m.slab(outline, z: 0, depth: 0.016, Paint(0xFFE04A, rough: 0.3, glow: 0.9))
        return m
    }

    // MARK: A tengerfenék

    private static func seabed() -> SolidMesh {
        var m = SolidMesh()
        water(&m)
        sand(&m)
        rocks(&m)
        corals(&m)
        chestBox(&m)
        decor(&m)
        return m
    }

    /// A háttér vízszíne sávonként világosodik fölfelé.
    private static func water(_ m: inout SolidMesh) {
        let count = 48
        for i in 0..<count {
            let k = Float(i) / Float(count - 1), t = k * k * (3 - 2 * k)
            var paint = Paint(0x000000, rough: 1, glow: 0.62)
            paint.color = Paint.linear(0x0A3656) * (1 - t) + Paint.linear(0x2FA9BE) * t
            m.box([0, -0.3 + (Float(i) + 0.5) * 3.9 / Float(count), -4.95], [10, 3.9 / Float(count), 0.1], paint, round: 0.0003)
        }
        // Távoli sziklaormok sötét foltjai a mélyben.
        let far = Paint(0x14506A, rough: 1, glow: 0.30)
        for (x, h, w) in [(Float(-3.0), Float(1.7), Float(0.7)), (-2.1, 1.1, 0.5), (-0.9, 0.55, 0.6), (0.55, 0.8, 0.45), (1.9, 1.35, 0.6), (3.0, 1.9, 0.7)] {
            m.ball([x, 0, -4.88], [w, h, 0.04], far)
            m.ball([x + w * 0.5, 0, -4.87], [w * 0.55, h * 0.72, 0.04], far)
        }
    }

    private static func sand(_ m: inout SolidMesh) {
        let sand = Paint(0xE3C48A, rough: 0.95, pattern: .concrete)
        m.box([0, -0.05, -2.55], [9, 0.1, 4.8], sand, round: 0.001)
        var random = SplitMix64(seed: 7)
        // Homokfodrok.
        for i in 0..<16 {
            let z = -0.55 - Float(i) * 0.27
            var x: Float = -3.2
            var line: [V3] = []
            while x <= 3.2 {
                line.append([x, -0.012, z + Float.random(in: -0.06...0.06, using: &random)])
                x += 0.8
            }
            m.tube(line, [0.030], sand, sides: 8, smooth: 3)
        }
        let pebbles: [UInt32] = [0x9A8E80, 0x6E7A86, 0xD8CBB8, 0xB0705A]
        for _ in 0..<110 {
            let r = Float.random(in: 0.018...0.06, using: &random)
            m.ball([Float.random(in: -2.8...2.8, using: &random), r * 0.3, Float.random(in: -4.4 ... -0.6, using: &random)], [r, r * 0.6, r * 0.85],
                   Paint(pebbles[Int.random(in: 0..<4, using: &random)], rough: 0.7, pattern: .marble), rows: 7, columns: 10)
        }
    }

    private static func rock(_ m: inout SolidMesh, _ balls: [(V3, Float)], _ hex: UInt32, cell: Float = 0.04) {
        let paint = Paint(hex, rough: 0.85, pattern: .concrete), moss = Paint(0x4E8A5A, rough: 0.9, pattern: .concrete)
        var lumps = balls.map { SolidMesh.Lump.ball($0.0, $0.1, paint) }
        // Moha a tetején.
        if let top = balls.max(by: { $0.0.y + $0.1 < $1.0.y + $1.1 }) { lumps.append(.ball(top.0 + [0, top.1 * 0.55, 0.02], top.1 * 0.55, moss)) }
        m.blob(lumps, blend: 0.10, cell: cell)
    }

    private static func rocks(_ m: inout SolidMesh) {
        // Bal oldali sziklafal és a polip párkánya.
        rock(&m, [([-2.25, 0.25, -2.5], 0.45), ([-2.45, 0.85, -2.7], 0.36), ([-2.3, 1.35, -2.9], 0.24), ([-1.85, 0.12, -2.3], 0.3)], 0x6C6480, cell: 0.045)
        rock(&m, [([-0.88, 0.05, -1.42], 0.22), ([-0.62, 0.02, -1.50], 0.17), ([-1.18, 0.03, -1.55], 0.19)], 0x8A6E70, cell: 0.025)
        // A láda alatt.
        rock(&m, [([0.80, 0.02, -1.72], 0.19), ([1.10, 0.01, -1.75], 0.18), ([1.42, 0.03, -1.9], 0.17)], 0x756C86, cell: 0.025)
        // Jobb oldali fal.
        rock(&m, [([2.20, 0.30, -2.6], 0.48), ([2.45, 0.95, -2.8], 0.34), ([2.35, 1.5, -3.0], 0.25), ([1.85, 0.10, -2.4], 0.28)], 0x647088, cell: 0.045)
        // Hátul boltív.
        rock(&m, [([-0.75, 0.10, -4.2], 0.38), ([-0.68, 0.65, -4.25], 0.26), ([-0.40, 1.05, -4.3], 0.24), ([0.02, 1.17, -4.3], 0.22),
                  ([0.45, 1.0, -4.3], 0.24), ([0.70, 0.55, -4.25], 0.27), ([0.82, 0.05, -4.2], 0.40)], 0x4E6478, cell: 0.05)
        rock(&m, [([-2.4, 0.3, -4.3], 0.55), ([-2.7, 1.1, -4.4], 0.4), ([-1.75, 0.1, -4.0], 0.35)], 0x4A5874, cell: 0.06)
        rock(&m, [([2.3, 0.35, -4.3], 0.55), ([2.7, 1.2, -4.4], 0.42), ([1.7, 0.1, -3.9], 0.32)], 0x52607A, cell: 0.06)
    }

    /// Elágazó korall.
    private static func branch(_ m: inout SolidMesh, _ base: V3, size: Float, _ hex: UInt32, seed: UInt64) {
        let paint = Paint(hex, rough: 0.55, pattern: .concrete, glow: 0.08), tip = Paint(hex, rough: 0.4, glow: 0.35)
        var random = SplitMix64(seed: seed)
        func grow(_ from: V3, _ way: V3, _ long: Float, _ r: Float, _ depth: Int) {
            let bend = from + way * long * 0.55, end = bend + normalize(way + [0, 0.7, 0]) * long * 0.5
            m.tube([from, bend, end], [r, r * 0.85, r * 0.7], paint, sides: 8, smooth: 3)
            guard depth > 0 else {
                m.ball(end, V3(repeating: r * 0.95), tip, rows: 8, columns: 12)
                return
            }
            for s in [Float(-1), 1] {
                let next = normalize(way + [s * Float.random(in: 0.45...0.9, using: &random), Float.random(in: 0.1...0.6, using: &random), Float.random(in: -0.4...0.4, using: &random)])
                grow(end, next, long * 0.74, r * 0.7, depth - 1)
            }
        }
        grow(base, [0, 1, 0], size * 0.4, size * 0.07, 2)
    }

    private static func corals(_ m: inout SolidMesh) {
        branch(&m, [-1.55, 0.25, -2.05], size: 0.75, 0xFF6A55, seed: 2)
        branch(&m, [-2.15, 0.62, -2.35], size: 0.65, 0xFFB03A, seed: 3)
        branch(&m, [1.55, 0.18, -2.05], size: 0.70, 0xE650A0, seed: 4)
        branch(&m, [2.05, 0.68, -2.35], size: 0.75, 0xFF8A40, seed: 5)
        branch(&m, [-0.55, 0.0, -3.1], size: 0.60, 0xB468E0, seed: 6)
        branch(&m, [-2.5, 1.45, -2.85], size: 0.55, 0xFF5A78, seed: 8)
        branch(&m, [0.55, 1.20, -4.2], size: 0.55, 0xFF7A60, seed: 9)
        branch(&m, [1.45, 0.0, -3.4], size: 0.80, 0xFFC040, seed: 10)
        // Agykorall.
        let brains: [(V3, Float, UInt32)] = [([-1.45, 0.08, -1.75], 0.17, 0x58C8A8), ([1.52, 0.08, -1.60], 0.13, 0xC878D8),
                                             ([0.30, 0.06, -2.55], 0.15, 0xE8A048), ([-1.9, 0.55, -3.6], 0.20, 0x60B8D0)]
        for (c, r, hex) in brains {
            let paint = Paint(hex, rough: 0.6, pattern: .marble, glow: 0.10)
            m.ball(c, [r, r * 0.75, r], paint)
            for k in 0..<5 {
                let y = Float(k) / 5
                m.ring(c + [0, r * 0.75 * y, 0], normal: [0.15 * sin(Float(k) * 2), 1, 0.12], radius: r * (1 - y * y).squareRoot(), thickness: r * 0.055, paint)
            }
        }
        // Csőkorallok.
        var random = SplitMix64(seed: 12)
        let pipes: [(V3, UInt32)] = [([-1.22, 0.02, -2.6], 0x8C5CF0), ([1.12, 0.02, -2.75], 0xFF5C8A), ([2.15, 0.70, -2.55], 0x40C8E0), ([-2.2, 0.75, -2.3], 0x9AE050)]
        for (c, hex) in pipes {
            for k in 0..<7 {
                let a = Float(k) * 2.4, d = 0.035 * Float(k).squareRoot() * 1.6
                let h = Float.random(in: 0.14...0.38, using: &random), at = c + [cos(a) * d, 0, sin(a) * d]
                m.lathe(at, [[0.030, 0], [0.024, h * 0.6], [0.040, h], [0.030, h], [0.016, h - 0.06]], Paint(hex, rough: 0.45, glow: 0.14), columns: 14)
            }
        }
        // Legyezőkorall.
        let fans: [(V3, UInt32, Float)] = [([-1.85, 1.0, -3.1], 0xE04870, 0.55), ([1.95, 0.9, -3.3], 0xA85CD8, 0.6), ([-1.2, 0.3, -3.9], 0xFF8850, 0.45)]
        for (c, hex, r) in fans {
            let paint = Paint(hex, rough: 0.6, glow: 0.16)
            for k in 0..<11 {
                let a = (Float(k) - 5) / 5 * 1.25
                m.tube([c, c + [sin(a) * r * 0.55, cos(a) * r * 0.55, 0.02], c + [sin(a * 1.1) * r, cos(a * 0.9) * r, 0]], [0.018, 0.012, 0.007], paint, sides: 6, smooth: 3)
            }
            for k in 1..<5 {
                let d = r * Float(k) / 5
                m.tube((0...8).map { let a = (Float($0) - 4) / 4 * 1.2; return c + [sin(a) * d, cos(a) * d, 0.01] }, [0.006], paint, sides: 5, smooth: 2)
            }
        }
        // Az anemónák töve.
        for c in anemones { m.lathe(c - [0, 0.13, 0], [[0.13, 0], [0.09, 0.05], [0.10, 0.11], [0.115, 0.13], [0, 0.14]], Paint(0xB0408A, rough: 0.5, pattern: .concrete)) }
        for c in anemones { m.rod([c.x, 0, c.z], c - [0, 0.12, 0], 0.08, Paint(0x7A5A70, rough: 0.9, pattern: .concrete)) }
    }

    private static let anemones: [V3] = [[-1.25, 0.34, -2.05], [1.38, 0.45, -1.95], [-0.05, 0.22, -2.25]]

    private static func decor(_ m: inout SolidMesh) {
        // Tengeri csillagok.
        let stars: [(V3, UInt32, Float, Float)] = [([-0.30, 0.03, -1.35], 0xFF7A2A, 0.14, 0.3), ([0.40, 0.03, -1.8], 0xE8405A, 0.12, 1.2),
                                                   ([-2.0, 0.66, -2.14], 0xFFC02A, 0.13, 0), ([2.0, 0.72, -2.22], 0xFF6A8A, 0.14, 0.6)]
        for (c, hex, size, spin) in stars {
            var arms = SolidMesh()
            let paint = Paint(hex, rough: 0.8, pattern: .concrete, glow: 0.08)
            for k in 0..<5 {
                let a = Float(k) / 5 * 2 * .pi + spin
                arms.tube([.zero, [cos(a) * size * 0.55, sin(a) * size * 0.55, 0], [cos(a) * size, sin(a) * size, -0.01]], [size * 0.24, size * 0.16, size * 0.06], paint, sides: 9, smooth: 3)
                arms.ball([cos(a) * size * 0.5, sin(a) * size * 0.5, size * 0.19], V3(repeating: 0.010), Paint(0xFFF0D0, rough: 0.6), rows: 6, columns: 8)
            }
            m.add(arms, at: move(c) * turnX(c.y > 0.3 ? 0 : -1.1) * grow([1, 1, 0.6]))
        }
        // Kagylók.
        let shells: [(V3, UInt32)] = [([0.15, 0.02, -1.25], 0xFFC8D0), ([-1.35, 0.03, -1.25], 0xFFE0B0), ([1.3, 0.02, -1.2], 0xE8D0FF)]
        for (c, hex) in shells {
            for k in 0..<7 {
                let a = (Float(k) - 3) / 3 * 1.1
                m.tube([c, c + [sin(a) * 0.11, 0.02 + cos(a) * 0.05, -cos(a) * 0.06]], [0.010, 0.024], Paint(hex, rough: 0.3, glow: 0.08), sides: 8, smooth: 3)
            }
        }
        // Elsüllyedt amfora.
        var jar = SolidMesh()
        jar.lathe(.zero, [[0, 0], [0.07, 0], [0.16, 0.12], [0.17, 0.24], [0.07, 0.40], [0.055, 0.50], [0.085, 0.54], [0.06, 0.54], [0.04, 0.46]], Paint(0xC2703E, rough: 0.6, pattern: .concrete))
        for s in [Float(-1), 1] { jar.tube([[s * 0.06, 0.50, 0], [s * 0.15, 0.44, 0], [s * 0.14, 0.30, 0]], [0.018], Paint(0xC2703E, rough: 0.6), sides: 8) }
        jar.ring([0, 0.24, 0], radius: 0.170, thickness: 0.010, Paint(0x2F5E6A, rough: 0.5))
        m.add(jar, at: move(0.55, 0.03, -3.25) * turnZ(0.75) * turnX(0.15))
        // Horgony a boltív előtt.
        let iron = Paint(0x3C4C58, rough: 0.5, metal: 0.8, pattern: .concrete)
        var anchor = SolidMesh()
        anchor.rod([0, 0, 0], [0, 0.75, 0], 0.035, iron)
        anchor.rod([-0.20, 0.60, 0], [0.20, 0.60, 0], 0.025, iron)
        anchor.ring([0, 0.84, 0], normal: [0, 0, 1], radius: 0.075, thickness: 0.022, iron)
        anchor.tube([[-0.32, 0.28, 0], [-0.24, 0.07, 0], [0, -0.01, 0], [0.24, 0.07, 0], [0.32, 0.28, 0]], [0.018, 0.035, 0.042, 0.035, 0.018], iron)
        m.add(anchor, at: move(-0.15, 0.02, -3.6) * turnZ(-0.28))
    }

    // MARK: Mozgás

    private static let period = 32.0

    static func pose(_ now: RoomMoment) -> [SolidInstance] {
        var scene = Scene(now: now)
        scene.weeds()
        scene.anemoneArms()
        scene.school()
        scene.octopus()
        scene.pufferfish()
        scene.treasure()
        scene.seaTurtle()
        scene.bubbles()
        return scene.all
    }

    private struct Scene {
        let now: RoomMoment
        /// A jelenet ideje, a mozgás ereje és az időé.
        let t: Float, pace: Float, clock: Double
        var all = [SolidInstance(part: Part.room.rawValue)]

        init(now: RoomMoment) {
            self.now = now
            t = loop(now.time, every: period)
            pace = now.isCalm ? 0.4 : 1
            clock = now.time * (now.isCalm ? 0.55 : 1)
        }

        mutating func put(_ part: Part, _ model: simd_float4x4, tint: V4 = [1, 1, 1, 0]) { all.append(SolidInstance(part: part.rawValue, model: model, tint: tint)) }

        /// A kéz a megadott mélységben, a nézőtől nézve ugyanott.
        func hand(at z: Float) -> V3 {
            let k = (5 - z) / 5
            return [now.focus.x * k, 1.45 + (now.focus.y - 1.45) * k, z]
        }

        /// Ide néznek a lakók: a kézre, különben a nézőre.
        func watched(_ from: V3) -> V3 {
            let idle: V3 = [from.x + swing(clock, 9, Double(from.x)) * 0.7, 1.45 + swing(clock, 6.5) * 0.25, 4]
            return idle + (now.focus - idle) * now.attention
        }

        /// Egy szem pupillával; `lid` 1-nél csukva.
        mutating func eye(_ head: simd_float4x4, at p: V3, radius: Float, look target: V3, lid: Float, wide: Float = 0.55, cross: V3 = .zero) {
            let socket = head * move(p)
            put(.eye, socket * grow([radius, radius * max(0.08, 1 - lid), radius * 0.8]))
            let local = socket.inverse * V4(target, 1), way = normalize(V3(local.x, local.y, max(0.35, local.z)))
            let offset = V3(way.x * 0.42 + cross.x, way.y * 0.38 + cross.y, 0.70) * radius
            put(.pupil, socket * move([offset.x, offset.y * max(0.08, 1 - lid), offset.z]) * grow([radius * wide, radius * wide * max(0.05, 1 - lid), radius * 0.32]))
        }

        func blink(_ every: Double, _ delay: Double) -> Float { during(loop(now.time, every: every, delay: delay), 0.2, 0.46, soft: 0.11) }

        // MARK: Növények

        mutating func weeds() {
            var random = SplitMix64(seed: 17)
            let clumps: [(V3, Int, Float)] = [([-1.65, 0, -1.55], 6, 1.0), ([1.70, 0, -1.5], 6, 1.15), ([-0.25, 0, -2.9], 5, 1.0), ([2.15, 0, -3.3], 5, 1.5),
                                              ([-2.3, 0, -3.4], 5, 1.6), ([0.95, 0, -3.8], 4, 1.2), ([0.25, 0, -1.95], 3, 0.55)]
            for (c, (base, count, tall)) in clumps.enumerated() {
                for i in 0..<count {
                    let x = (Float(i) - Float(count) / 2) * 0.075 + Float.random(in: -0.03...0.03, using: &random)
                    let size = tall * Float.random(in: 0.65...1.15, using: &random), lean = Float.random(in: -0.18...0.18, using: &random)
                    let shift = Double.random(in: 0...1, using: &random), shade = Float.random(in: 0.7...1.3, using: &random)
                    var m = move(base + [x, -0.01, Float.random(in: -0.12...0.12, using: &random)]) * turnZ(lean) * turnY(lean * 4)
                    for k in 0..<4 {
                        m = m * turnZ((swing(clock, 4.4, shift + Double(c) * 0.13 - Double(k) * 0.12) * 0.13 - lean * 0.2) * pace + 0.015)
                        put(.weed, m * grow([(1.15 - Float(k) * 0.2) * min(1, size + 0.3), size, 1]), tint: [shade, 1, 2 - shade, 0])
                        m = m * move(0, 0.19 * size, 0)
                    }
                }
            }
        }

        mutating func anemoneArms() {
            for (i, c) in anemones.enumerated() {
                for k in 0..<28 {
                    let a = Float(k) * 2.4, d = (Float(k) / 28).squareRoot()
                    let way = turnY(-a) * turnZ(-d * 1.05 + swing(clock, 3.1, Double(k) * 0.137 + Double(i) * 0.3) * 0.22 * pace)
                    put(.tentacle, move(c + [cos(a) * d * 0.085, 0, sin(a) * d * 0.085]) * way, tint: i == 1 ? [0.55, 1.3, 1.5, 0] : [1, 1, 1, 0])
                }
            }
        }

        // MARK: A raj

        mutating func school() {
            let count = 46, party = now.party
            var random = SplitMix64(seed: 23)
            let turnRate = 2 * Float.pi / 17, base = Float((clock / 17).truncatingRemainder(dividingBy: 1)) * 2 * .pi
            for i in 0..<count {
                let kind = i % 3
                // Három csapat, mindegyik a saját magasságában kering.
                let cy: Float = [2.20, 1.30, 0.85][kind] + Float.random(in: -0.22...0.22, using: &random)
                let cz: Float = [-3.2, -3.3, -2.9][kind] + Float.random(in: -0.3...0.3, using: &random)
                let cx = Float([-0.4, 0.45, 0.0][kind]) + Float.random(in: -0.2...0.2, using: &random)
                let rx = Float.random(in: 0.95...1.65, using: &random), rz = Float.random(in: 0.45...1.0, using: &random)
                let ry = Float.random(in: 0.06...0.2, using: &random), size = Float.random(in: 0.75...1.15, using: &random)
                let spread = Float(kind) * 2.1 + Float.random(in: -0.9...0.9, using: &random), shift = Double.random(in: 0...1, using: &random)
                // Ünnepléskor két egyenletes kör az üveg felé fordulva.
                let outer = i % 2 == 0
                var even = Float(i / 2) / Float(count / 2) * 2 * .pi
                // A közelebbik körön át: átálláskor így legfeljebb fél kört tesz meg.
                even += 2 * .pi * ((spread - even) / (2 * .pi)).rounded()
                let a = base + spread + (even - spread) * party
                let radius: Float = outer ? 0.88 : 0.55
                func mix(_ x: Float, _ y: Float) -> Float { x + (y - x) * party }
                let bx = mix(rx, radius), by = mix(ry, radius), bz = mix(rz, 0.30)
                var p: V3 = [mix(cx, 0) + bx * cos(a), mix(cy, 1.45) + by * sin(a) + swing(clock, 2.7, shift) * 0.05, mix(cz, outer ? -2.0 : -1.8) + bz * sin(a)]
                // Sebesség: a haladás iránya, vízszintesen sosem nulla.
                let v: V3 = [-bx * sin(a), by * cos(a) + swing(clock, 2.7, shift + 0.25) * 0.05 * 2.3 / turnRate, bz * cos(a)]
                // A raj a kéz felé húzódik, de a halak tisztes távolságot tartanak.
                let reachOut = now.attention * (1 - party)
                p.x += now.focus.x * 0.30 * reachOut
                p.y += (now.focus.y - 1.3) * 0.30 * reachOut
                let away = p - hand(at: p.z), near = away.x * away.x + away.y * away.y
                p += V3(away.x, away.y, 0) * (1.3 * exp(-near / 0.14) * now.attention)
                p.z = min(p.z, -0.7)
                let flat = (v.x * v.x + v.z * v.z).squareRoot()
                let turn = move(p) * turnY(atan2(-v.z, v.x)) * turnZ(max(-0.9, min(0.9, atan2(v.y, flat)))) * grow(size)
                let wag = swing(clock, 0.55, shift) * 0.55 * (now.isCalm ? 0.5 : 1)
                put([Part.fishA, .fishB, .fishC][kind], turn * turnY(-wag * 0.10))
                put([Part.tailA, .tailB, .tailC][kind], turn * move(-0.102, 0, 0) * turnY(wag))
            }
        }

        // MARK: Polip

        mutating func octopus() {
            // 26,5 mp-től belefeledkezik a mosásba: habsapka és habszakáll nő rá, aztán lerázza.
            let lather = ease(26.6, 29.0, t) * (1 - ease(30.6, 31.2, t))
            let frenzy = during(t, 25.6, 28.6, soft: 0.8), shake = during(t, 30.2, 31.8, soft: 0.3)
            let hop = now.party * abs(swing(clock, 1.1)) * 0.08 * pace
            let home: V3 = [-0.80, 0.90, -1.30]
            let c = home + [swing(clock, 7) * 0.03 + now.focus.x * 0.05 * now.attention, swing(clock, 3.2) * 0.025 + hop, 0]
            let target = watched(c)
            let tilt = turnZ(swing(clock, 5.5) * 0.08 + swing(now.time, 0.3) * 0.16 * shake * pace + swing(clock, 1.7) * 0.14 * now.party)
            let head = move(c) * turnY(max(-0.5, min(0.5, (target.x - c.x) * 0.2))) * tilt * grow(1 + swing(clock, 3.2, 0.25) * 0.012)
            put(.octoHead, head)
            let puzzled = during(t, 29.0, 30.3, soft: 0.25)
            let lid = max(blink(4.3, 0.7), max(during(t, 29.6, 29.95, soft: 0.12), shake * 0.9))
            for s in [Float(-1), 1] {
                eye(head, at: [s * 0.078, 0.070, 0.150], radius: 0.066, look: puzzled > 0 ? target + ([0, 1.45, 5] - target) * puzzled : target,
                    lid: lid, wide: 0.55 + 0.1 * now.attention - 0.2 * puzzled)
            }

            // Négy kar mos, négy a szikláról lóg; a két felső a kéz mozdulatát utánozza.
            let washers: [(V3, Float, Double)] = [([-0.82, 1.60, -0.46], 1, 0), ([-0.36, 1.46, -0.46], 1, 0.4), ([-0.93, 0.68, -0.48], 0, 0.55), ([-0.32, 0.74, -0.48], 0, 0.15)]
            let speed = now.isCalm ? 3.6 : 2.4
            for (i, (anchor, mimic, shift)) in washers.enumerated() {
                // A páros sorszámú kar a bal oldali; a fej mozgása ezt nem cserélheti fel.
                let side: Float = i % 2 == 0 ? -1 : 1
                let round = Float((now.time / speed + shift).truncatingRemainder(dividingBy: 1)) * 2 * .pi
                let fast = Float((now.time / (speed / 3) + shift).truncatingRemainder(dividingBy: 1)) * 2 * .pi
                var tip = anchor + V3(cos(round), sin(round), 0) * (0.10 * pace)
                tip += V3(cos(fast), sin(fast), 0) * (0.07 * frenzy * pace)
                let copy = V3((now.focus.x) * 0.40, (now.focus.y - 1.3) * 0.55, 0) * (mimic * now.attention)
                tip += simd_clamp(copy, [-0.14, -0.40, 0], [0.34, 0.32, 0])
                // Ünnepléskor mind a négy szivacs a magasba.
                let up: V3 = [c.x + side * (i < 2 ? 0.28 : 0.55) + swing(clock, 0.9, shift) * 0.10 * pace, i < 2 ? 1.85 : 1.45, -0.60]
                tip += (up - tip) * now.party
                let root = head * V4(side * (i < 2 ? 0.13 : 0.09), i < 2 ? -0.02 : -0.10, 0.02, 1)
                let from = V3(root.x, root.y, root.z)
                let bend = from + [side * 0.36, i < 2 ? 0.06 : -0.20, 0.10]
                arm(from, bend, tip - [0, 0, 0.06], thick: 1.0, curl: 0, phase: shift)
                put(.sponge, move(tip) * turnZ(sin(round) * 0.45) * grow(1 + 0.04 * sin(fast)))
            }
            for i in 0..<4 {
                let side: Float = i % 2 == 0 ? -1 : 1, outer = i < 2
                let from = c + [side * (outer ? 0.12 : 0.06), -0.12, outer ? -0.05 : 0.07]
                let tip: V3 = [c.x + side * (outer ? 0.52 : 0.22) + swing(clock, 3.7, Double(i) * 0.3) * 0.06 * pace,
                               0.34 + (outer ? 0.14 : 0), c.z + (outer ? -0.02 : 0.30)]
                arm(from, from + [side * (outer ? 0.34 : 0.10), -0.34, 0.14], tip, thick: 0.95, curl: side * 0.11, phase: Double(i) * 0.3)
            }

            // Habsapka és -szakáll.
            var random = SplitMix64(seed: 41)
            for i in 0..<34 {
                let hat = i < 20
                let a = Float.random(in: -1...1, using: &random), b = Float.random(in: -1...1, using: &random), r = Float.random(in: 0.038...0.066, using: &random)
                let local: V3 = hat ? [a * 0.17, 0.285 + (1 - a * a) * 0.075 + b * 0.04, 0.045 + b * 0.05]
                    : [a * 0.14, -0.135 + a * a * 0.055 + b * 0.04, 0.165 - a * a * 0.05]
                let grown = ease(Float(i % 9) * 0.06, 0.45 + Float(i % 9) * 0.06, lather)
                // Lerázáskor szétrepül.
                let fly = ease(30.6, 31.3, t) * (1 - ease(31.4, 31.9, t))
                let p = head * V4(local, 1)
                put(.foam, move(V3(p.x, p.y, p.z) + V3(a, b + 0.4, 0.2) * (0.35 * fly * pace)) * grow(max(0.001, r * grown)))
            }
        }

        /// Kar: ív a tőtől a hegyéig, a végén kunkorodva.
        mutating func arm(_ from: V3, _ bend: V3, _ to: V3, thick: Float, curl: Float, phase: Double) {
            let segments = 13
            func point(_ k: Int) -> V3 {
                let u = Float(k) / Float(segments), v = 1 - u
                var p = from * (v * v) + bend * (2 * v * u) + to * (u * u)
                let wave = swing(clock, 2.3, phase - Double(u) * 0.8) * 0.030 * u * v * 4 * pace
                p.y += wave
                // A lógó karok vége felkunkorodik.
                let tail = ease(0.62, 1, u) * 2.6 * .pi / 2
                p += V3(sin(tail) * curl, (1 - cos(tail)) * abs(curl), 0) * ease(0.62, 0.8, u)
                return p
            }
            var last = point(0)
            for k in 1...segments {
                let next = point(k), way = next - last, long = max(0.012, length(way)), u = Float(k - 1) / Float(segments)
                let turn = simd_float4x4(simd_quatf(from: [0, 0, 1], to: way / max(1e-5, length(way))))
                let r = thick * (1.25 - 0.85 * u)
                put(.octoArm, move(last) * turn * grow([r, r, long / 0.1]))
                last = next
            }
        }

        // MARK: Gömbhal

        mutating func pufferfish() {
            // 6–8 mp: kortyol; 8,2: óriási; 10,2–12,6: pörögve leereszt; 12,6–16: szégyenkezve elúszik.
            var full: Float = 0
            for (at, size) in [(Float(6.0), Float(0.16)), (6.9, 0.36), (7.8, 1.0)] { full += (size - full) * ease(at, at + 0.35, t) }
            full *= 1 - ease(10.2, 12.4, t)
            let letGo = during(t, 10.2, 12.8, soft: 0.5), k = ease(10.2, 12.5, t)
            let shy = during(t, 12.5, 17.4, soft: 0.6), hide = during(t, 13.6, 18.4, soft: 1.4)
            var c: V3 = [0.68, 1.48, -1.40]
            c += V3(sin(k * 3 * .pi) * 0.42, sin(k * 5 * .pi) * 0.28 + sin(k * .pi) * 0.12, sin(k * 2 * .pi) * 0.15) * (pace * letGo)
            c += V3(0.55, -0.20, -0.55) * hide
            c += V3(swing(clock, 6.1) * 0.06, swing(clock, 2.9) * 0.04, 0)
            c += V3(now.focus.x - c.x, now.focus.y - c.y, 0) * (0.14 * now.attention * (1 - hide) * (1 - letGo))
            c.y += now.party * abs(swing(clock, 0.8, 0.3)) * 0.12 * pace
            let target = watched(c)
            let spin = k * (now.isCalm ? 2 : 4) * .pi
            let yaw = max(-0.55, min(0.55, (target.x - c.x) * 0.35)) - 0.9 * hide + swing(clock, 4.4) * 0.08
            let breathe = 1 + swing(clock, 2.2) * 0.025
            let size = (0.98 + 1.18 * full) * breathe
            let body = move(c) * turnY(yaw) * turnZ(spin + now.party * swing(clock, 1.2) * 0.3) * turnX(0.25 * shy)
            let flush = V4(1, 1 - 0.30 * shy, 1 - 0.12 * shy, 0)
            put(.puffer, body * grow(size), tint: flush)
            put(.spikes, body * grow(size * (0.80 + 0.27 * ease(0.25, 0.9, full))))
            let lid = max(blink(3.7, 1.9) * (1 - full), max(shy * 0.55, during(t, 14.0, 14.5, soft: 0.2)))
            let low: V3 = [c.x - 1.5, c.y - 3, 3]
            let dizzy: V3 = [sin(k * 14) * 0.3, cos(k * 14) * 0.3, 0] * letGo
            for s in [Float(-1), 1] {
                // A szem kevésbé nő, mint a test.
                let eyeSize = 0.055 * (1 + 0.5 * full)
                eye(body, at: [s * 0.062 * size, 0.040 * size, 0.139 * size], radius: eyeSize, look: target + (low - target) * shy, lid: lid,
                    wide: 0.58 - 0.22 * ease(0.4, 1, full), cross: dizzy * s)
                put(.blush, body * move([s * 0.105 * size, -0.022 * size, 0.118 * size]) * turnY(s * 0.75) * grow(max(0.001, shy)))
                let flap = swing(clock, 0.42, s > 0 ? 0 : 0.5) * 0.4 * pace
                put(.fin, body * move([s * 0.150 * size, -0.02, 0]) * turnY(s > 0 ? -flap : .pi + flap) * grow(1 + 0.15 * full))
            }
            put(.fin, body * move([0, 0, -0.142 * size]) * turnY(.pi / 2 + swing(clock, 0.6) * 0.5 * pace) * grow(1.1))
            let gulp = during(t, 5.9, 8.3, soft: 0.2) * abs(sin((t - 5.9) * .pi / 0.9))
            let open = 0.8 + 1.0 * gulp - 0.3 * shy + 0.6 * now.party
            put(.mouthO, body * move([0, -0.030 * size, 0.152 * size]) * grow([open, open * (1 - 0.6 * shy), 1]))
        }

        // MARK: Kincsesláda

        mutating func treasure() {
            // 14,6: megzörren; 15,4: nyílik; 16: kibújik a rák; 17–19,6: integet; 20,4: lebukik, csatt.
            let rattle = during(t, 14.4, 15.5, soft: 0.2)
            var open = ease(15.3, 16.0, t) * (1 - ease(20.8, 21.15, t))
            open += during(t, 21.15, 21.5, soft: 0.17) * 0.07
            let lidOpen = max(open, max(now.party, rattle * max(0, swing(now.time, 0.45)) * 0.10))
            let shiver = swing(now.time, 0.24) * 0.035 * rattle * pace
            put(.lid, move(chest + [0, 0.015, -0.17]) * turnZ(shiver) * turnX(-1.75 * lidOpen))

            let up = max(ease(15.8, 16.7, t) * (1 - ease(20.1, 20.75, t)), now.party)
            let peek = during(t, 19.3, 20.2, soft: 0.3)
            let c = chest + [swing(clock, 2.4) * 0.025 * up, -0.11 + 0.30 * up, 0.04]
            let target = watched(c)
            let body = move(c) * turnY(max(-0.35, min(0.35, (target.x - c.x) * 0.2))) * turnZ(swing(clock, 1.4) * 0.08 * up - 0.12 * peek)
                * grow(0.001 + 1.05 * ease(0, 0.35, up))
            put(.crab, body)
            for s in [Float(-1), 1] {
                // A jobb ollójával integet, ünnepléskor mindkettővel.
                let waving = s > 0 ? max(during(t, 16.7, 20.0, soft: 0.4), now.party) : now.party
                let wave = swing(clock, 0.85, s > 0 ? 0 : 0.5) * 0.55 * waving * pace
                put(.claw, body * move([s * 0.135, 0.0, 0.05]) * turnZ(-s * (0.95 - 0.55 * waving) + wave) * grow(0.95 + 0.2 * waving))
            }
        }

        // MARK: Teknős

        mutating func seaTurtle() {
            // 21,6-tól jön előre, 24,2-nél koppan, 27-ig szédeleg, aztán visszaúszik.
            let come = ease(21.4, 24.2, t) * (1 - ease(26.8, 29.6, t))
            let squash = during(t, 24.05, 26.6, soft: 0.16) * (1 - 0.35 * ease(24.3, 25.0, t))
            let dazed = during(t, 24.3, 27.4, soft: 0.3)
            let b = Float((clock / 16).truncatingRemainder(dividingBy: 1)) * 2 * .pi
            var cruise: V3 = [0.15 + sin(b) * 1.15, 2.05 + sin(b * 2) * 0.08, -2.15 + cos(b) * 0.40]
            cruise += V3((now.focus.x - cruise.x) * 0.45, (now.focus.y - cruise.y) * 0.35, 0.45) * (now.attention * (1 - now.party))
            cruise.y += now.party * 0.1
            let spot: V3 = [0.56, 1.08, -0.96]
            var c = cruise + (spot - cruise) * come
            // Koppanás után kissé visszapattan.
            c.z -= during(t, 24.25, 25.2, soft: 0.4) * 0.14
            let yaw = (cos(b) * 1.15 * (1 - now.attention * 0.6)) * (1 - come)
            let wobble = swing(now.time, 0.9) * 0.16 * dazed * pace
            let body = move(c) * turnY(yaw + now.party * swing(clock, 2.4) * 0.5) * turnX(0.20) * turnZ(wobble * 0.4 + swing(clock, 4.1) * 0.05)
            put(.turtle, body)

            let neck = body * move([0, 0.015, 0.385])
            let at = neck.place
            let target = watched(at)
            let local = neck.inverse * V4(target, 1)
            let turnHead = turnY(max(-0.6, min(0.6, atan2(local.x, max(0.6, local.z)))) * (1 - come))
            let head = neck * turnHead * turnZ(wobble) * grow([1 + 0.36 * squash, 1 + 0.24 * squash, 1 - 0.45 * squash])
            put(.turtleHead, head)
            // Az üvegen szétlapuló orr, és a koppanás gyűrűje.
            put(.blush, head * move([0, -0.014, 0.150]) * grow([max(0.001, 1.45 * squash), max(0.001, 1.25 * squash), max(0.001, 0.8 * squash)]), tint: [1, 1.5, 1.2, 0])
            let ripple = min(1, max(0, (t - 24.1) / 1.1))
            for k in 0..<2 {
                let r = 0.12 + (0.34 - Float(k) * 0.12) * ripple
                put(.bubble, move(at.x, at.y, -0.42) * grow([r, r, max(0.001, 0.25 * (1 - ripple))]) * grow(max(0.001, during(t, 24.08, 25.25, soft: 0.12))))
            }
            let lid = max(blink(5.1, 2.6) * (1 - dazed), during(t, 25.3, 25.65, soft: 0.12) + during(t, 26.0, 26.35, soft: 0.12))
            let spin: V3 = [sin(t * 7), cos(t * 7), 0]
            for s in [Float(-1), 1] {
                // Koppanáskor összenéz a két szeme.
                let cross: V3 = [-s * 0.34 * squash, 0, 0]
                eye(head, at: [s * 0.075, 0.048, 0.093], radius: 0.052, look: target, lid: lid, wide: 0.55 + 0.1 * now.attention - 0.18 * dazed,
                    cross: cross + spin * (0.16 * s * dazed * (1 - squash)))
            }

            let stroke = swing(clock, 2.6), idle = 1 - 0.7 * dazed
            for s in [Float(-1), 1] {
                let flip = stroke * 0.55 * idle * pace
                let front = move([s * 0.22, -0.045, 0.13]) * (s > 0 ? turnY(-0.35 + swing(clock, 2.6, 0.25) * 0.25 * pace) * turnZ(flip)
                    : turnY(.pi + 0.35 - swing(clock, 2.6, 0.25) * 0.25 * pace) * turnZ(flip))
                // A bal oldali láb a tükörképe a jobbnak.
                put(.flipper, body * front * (s > 0 ? matrix_identity_float4x4 : grow([1, 1, -1])))
                let rear = move([s * 0.16, -0.06, -0.23]) * turnY(s > 0 ? 0.9 : .pi - 0.9) * turnZ(-flip * 0.5)
                put(.flipper, body * rear * grow([0.55, 0.8, s > 0 ? 0.8 : -0.8]))
            }
            let stars = during(t, 24.3, 27.2, soft: 0.35)
            for i in 0..<5 {
                let a = Float((now.time / (now.isCalm ? 4 : 2)).truncatingRemainder(dividingBy: 1)) * 2 * .pi + Float(i) / 5 * 2 * .pi
                let p = at + [cos(a) * 0.29, 0.29 + sin(a) * 0.045, sin(a) * 0.10 + 0.14]
                put(.star, move(p) * turnZ(a) * grow(max(0.001, 1.35 * stars)))
            }
        }

        // MARK: Buborékok

        /// Fölfelé száll, majd láthatatlanul visszatér; `f` 0…1.
        mutating func rising(from p: V3, height: Float, f: Float, radius: Float, shown: Float = 1, sway: Float = 0.04) {
            let y = f < 0.82 ? f / 0.82 : (1 - f) / 0.18
            let size = radius * ease(0, 0.06, f) * (1 - ease(0.74, 0.82, f)) * shown
            put(.bubble, move(p + [sin(y * 17 + p.x * 5) * sway, y * height, 0]) * grow(max(0.0005, size)))
        }

        mutating func bubbles() {
            var random = SplitMix64(seed: 53)
            let sources: [V3] = [[-1.72, 0.6, -1.9], [0.05, 0.1, -2.9], [1.75, 0.7, -2.1], [-0.55, 0.15, -3.6], [1.25, 0.2, -1.6]]
            for i in 0..<45 {
                let source = sources[i % sources.count]
                let every = 7.0 + Double(i % sources.count) * 0.9, shift = Double(i / sources.count) / 9 + Double.random(in: 0...0.05, using: &random)
                let f = Float((clock / every + shift).truncatingRemainder(dividingBy: 1))
                rising(from: source + [Float.random(in: -0.07...0.07, using: &random), 0, 0], height: 3.2 - source.y, f: f,
                       radius: Float.random(in: 0.014...0.034, using: &random))
            }
            // A leeresztő gömbhal, a lecsapódó láda és a koppanás buborékai.
            let bursts: [(start: Float, p: V3, spread: Float)] = [(10.3, [0.80, 1.65, -1.25], 0.55), (20.9, chest + [0, 0.05, 0.12], 0.40), (24.2, [0.62, 1.30, -0.55], 0.45)]
            for burst in bursts {
                for i in 0..<9 {
                    let delay = Float(i) * 0.09, f = min(1, max(0, (t - burst.start - delay) / 2.6))
                    let x = Float.random(in: -0.5...0.5, using: &random) * burst.spread
                    rising(from: burst.p + [x, Float.random(in: -0.1...0.1, using: &random), 0], height: 1.3, f: f,
                           radius: Float.random(in: 0.022...0.045, using: &random))
                }
            }
        }
    }
}
