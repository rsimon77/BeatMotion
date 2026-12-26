import BeatCore
import Foundation
import simd
import SolidKit

/// Őserdei tisztás vízeséssel. A lajhár végtelen lassan nyúl egy banánért, a tukán az utolsó pillanatban elkapja előle, a lajhár egy másodperccel később pislog.
/// A béka nyelve a szentjánosbogár helyett a tukán csőrén köt ki. A farönk valójában krokodil, akinek egy kismadár mossa a fogát.
/// A fürdősapkás víziló szökőkútja felkapja a gumikacsát, és a sapkája tetejére ejti.
enum WaterfallLand: Land {
    static func look(_ mood: Float) -> LandLook {
        let lights: [LandLook.Light] = [.init(place: [-2.3, 2.3, -0.1], color: [0.34, 0.27, 0.14], reach: 2.6),
                                        .init(place: [2.3, 2.1, -0.1], color: [0.30, 0.24, 0.13], reach: 2.6),
                                        .init(place: [-3.0, 1.3, -2.4], color: [0.20, 0.18, 0.10], reach: 2.2),
                                        .init(place: [0.4, 0.9, -8.6], color: [0.45, 0.62, 0.70], reach: 4.5)]
        let calm = LandLook(sun: [-0.42, 0.68, 0.58], sunColor: [1.0, 0.90, 0.68], strength: 1.05, disc: 0, zenith: [0.16, 0.36, 0.72], horizon: [0.66, 0.82, 0.80],
                            clouds: 0.38, cloudColor: [1.0, 0.97, 0.90], cloudSpeed: 0.010, fog: [0.32, 0.52, 0.52], fogDensity: 0.022, blur: 1.5, wind: 0.05, lights: lights)
        let storm = LandLook(sun: [-0.42, 0.68, 0.58], sunColor: [0.72, 0.78, 0.92], strength: 0.62, disc: 0, zenith: [0.07, 0.10, 0.18], horizon: [0.24, 0.32, 0.38],
                             clouds: 0.96, cloudColor: [0.34, 0.38, 0.48], fog: [0.17, 0.27, 0.32], fogDensity: 0.040, blur: 1.6, lights: lights)
        return .mix(calm, storm, mood)
    }

    private enum Part: Int, CaseIterable {
        case land, falls, clump, clumpDark, fern, bigLeaf, tuft, reeds, vine, pad, flower, foam, drop, butterfly, butterflyWing, firefly
        case slothBody, slothHead, slothFace, slothArm, slothClaw, eye, pupil, lid, banana, bananaString
        case toucan, toucanHead, toucanWing, frog, tongue, tongueTip
        case crocBody, crocUpper, crocLower, bird, brush, bubble, hippo, cap, ear, duck, jet
    }

    // MARK: Hálók

    static func parts() -> [SolidPart] {
        Part.allCases.map { part in
            switch part {
            case .land: SolidPart(mesh: ground())
            case .falls: SolidPart(mesh: falls())
            case .clump: SolidPart(mesh: clump(seed: 4, greens: [0x3E7D3A, 0x548F3E, 0x6AA048, 0x2F6A38]), sway: 0.05)
            case .clumpDark: SolidPart(mesh: clump(seed: 11, greens: [0x25573A, 0x2F6640, 0x3B7446, 0x1F4A34]), sway: 0.04)
            case .fern: SolidPart(mesh: fern(), sway: 0.35)
            case .bigLeaf: SolidPart(mesh: bigLeaf(), sway: 0.20)
            case .tuft: SolidPart(mesh: .tuft(height: 0.34, blades: 24, color: 0x6E9A40, seed: 7), sway: 1.1)
            case .reeds: SolidPart(mesh: reeds(), sway: 0.45)
            case .vine: SolidPart(mesh: vine())
            case .pad: SolidPart(mesh: pad())
            case .flower: SolidPart(mesh: flower())
            case .foam: SolidPart(mesh: foam())
            case .drop: SolidPart(mesh: ball(0.022, Paint(0xD8F4FA, rough: 0.1, glow: 0.25)))
            case .butterfly: SolidPart(mesh: butterfly())
            case .butterflyWing: SolidPart(mesh: butterflyWing())
            case .firefly: SolidPart(mesh: firefly())
            case .slothBody: SolidPart(mesh: slothBody(), fur: 0.028)
            case .slothHead: SolidPart(mesh: slothHead(), fur: 0.022)
            case .slothFace: SolidPart(mesh: slothFace())
            case .slothArm: SolidPart(mesh: slothArm(), fur: 0.026)
            case .slothClaw: SolidPart(mesh: slothClaw())
            case .eye: SolidPart(mesh: Gaze.ballMesh(0.04))
            case .pupil: SolidPart(mesh: Gaze.pupilMesh(0.04))
            case .lid: SolidPart(mesh: lid())
            case .banana: SolidPart(mesh: banana())
            case .bananaString: SolidPart(mesh: rod(0.009, Paint(0x4E6E32, rough: 0.8)))
            case .toucan: SolidPart(mesh: toucan())
            case .toucanHead: SolidPart(mesh: toucanHead())
            case .toucanWing: SolidPart(mesh: toucanWing())
            case .frog: SolidPart(mesh: frog())
            case .tongue: SolidPart(mesh: rod(0.019, Paint(0xF26A8D, rough: 0.3)))
            case .tongueTip: SolidPart(mesh: ball(0.042, Paint(0xF26A8D, rough: 0.3)))
            case .crocBody: SolidPart(mesh: crocBody())
            case .crocUpper: SolidPart(mesh: crocUpper())
            case .crocLower: SolidPart(mesh: crocLower())
            case .bird: SolidPart(mesh: bird())
            case .brush: SolidPart(mesh: brush())
            case .bubble: SolidPart(mesh: ball(0.03, Paint(0xF4FBFF, rough: 0.08, glow: 0.15)))
            case .hippo: SolidPart(mesh: hippo())
            case .cap: SolidPart(mesh: cap())
            case .ear: SolidPart(mesh: ear())
            case .duck: SolidPart(mesh: duck())
            case .jet: SolidPart(mesh: jet())
            }
        }
    }

    // Helyek
    private static let water: Float = -0.07
    private static let slothSpot: V3 = [-2.62, 1.50, -1.45], bananaSpot: V3 = [-1.86, 1.50, -1.22]
    private static let perch: V3 = [2.62, 0.98, -1.55]
    private static let padSpot: V3 = [1.90, -0.05, -1.55]
    private static let crocSpot: V3 = [-3.2, -0.07, -2.75]
    private static let hippoSpot: V3 = [1.75, -0.07, -5.6]

    private static func ball(_ r: Float, _ paint: Paint) -> SolidMesh {
        var m = SolidMesh()
        m.ball(.zero, [r, r, r], paint, rows: 8, columns: 12)
        return m
    }

    /// Egységnyi hosszú rúd +x felé: `between` feszíti ki két pont közé.
    private static func rod(_ r: Float, _ paint: Paint) -> SolidMesh {
        var m = SolidMesh()
        m.rod(.zero, [1, 0, 0], r, paint)
        return m
    }

    /// A +x felé épített, `long` hosszú darab `a`-ból `b`-be.
    private static func between(_ a: V3, _ b: V3, long: Float = 1) -> simd_float4x4 {
        let d = b - a, flat = (d.x * d.x + d.z * d.z).squareRoot()
        return move(a) * turnY(atan2(-d.z, d.x)) * turnZ(atan2(d.y, flat)) * grow([max(0.001, length(d) / long), 1, 1])
    }

    // MARK: Táj

    /// A tó medre: 1 a belsejében, 0 a parton.
    private static func basin(_ x: Float, _ z: Float) -> Float {
        let r = ((x / 5.6) * (x / 5.6) + ((z + 6.0) / 4.9) * ((z + 6.0) / 4.9)).squareRoot() + (bumps(x * 1.3, z * 1.3) - 0.5) * 0.12
        return ease(1.04, 0.86, r)
    }

    private static func soil(_ x: Float, _ z: Float) -> Float {
        let hills = ease(4.0, 8, abs(x)) * (0.4 + 0.9 * bumps(x * 0.5, z * 0.5))
        return (bumps(x * 1.7, z * 1.7) - 0.5) * 0.07 * ease(-0.3, -1.4, z) - 0.55 * basin(x, z) + hills * (1 - basin(x, z))
    }

    private static func ground() -> SolidMesh {
        var m = SolidMesh()
        m.terrain(x: -16...16, near: 4.5, far: -14, rows: 64, columns: 110, { x, z in
            var paint = Paint(0x4E7C32, rough: 0.95, pattern: .grass)
            let path = ease(0.45, 0.75, bumps(x * 0.9 + 3, z * 1.4))
            paint.color = simd_mix(paint.color, Paint.linear(0x6E6238), V3(repeating: path * 0.7))
            // A víz szélén sötét, nedves föld.
            paint.color = simd_mix(paint.color, Paint.linear(0x3C3A28), V3(repeating: ease(0.02, 0.35, basin(x, z))))
            return paint
        }, height: soil)
        m.terrain(x: -6.4...6.4, near: -0.95, far: -11.4, rows: 60, columns: 80, { x, z in
            let shore = 1 - ease(0.02, 0.55, water - soil(x, z))
            let splash = max(ease(2.4, 0.4, distance(SIMD2(x, z * 1.3), SIMD2(0.45, -10.2 * 1.3))), ease(0.9, 0.2, distance(SIMD2(x, z), SIMD2(-4.7, -9.2))))
            return Paint(0x1E7268, rough: 0.05, pattern: .water, scale: 0.007, glow: min(0.97, max(shore * 0.55, splash)))
        }, height: { _, _ in water })
        cliff(&m)
        // Sziklák a parton és a vízesés tövében.
        let stone = Paint(0x6E7468, rough: 0.9, pattern: .rock)
        for (i, (x, z, s)) in [(Float(-1.55), Float(-10.0), Float(0.75)), (-1.0, -9.6, 0.4), (2.05, -10.0, 0.8), (2.7, -9.3, 0.45), (-6.0, -8.0, 1.0), (5.9, -7.4, 1.1),
                               (-5.3, -3.6, 0.55), (-4.8, -2.3, 0.32), (4.7, -2.6, 0.5), (5.3, -4.4, 0.8), (-3.9, -1.15, 0.2), (3.55, -1.05, 0.24), (0.55, -9.7, 0.28)].enumerated() {
            m.boulder([x, 0, z], [s, s * 0.62, s * 0.8], stone, seed: Float(i) * 1.7)
        }
        for (i, x) in [Float(-0.95), -0.5, 1.45, 1.95].enumerated() { m.boulder([x, 3.72 + 0.1 * Float(i % 2), -10.55], [0.42, 0.36, 0.5], stone, seed: Float(i) * 3 + 2) }
        var random = SplitMix64(seed: 12)
        for k in 0..<70 {
            let x = Float.random(in: -4.6...4.6, using: &random), z = Float.random(in: -1.4...1.3, using: &random), y = soil(x, z)
            guard y > water else { continue }
            if k % 3 == 0 {
                m.ball([x, y + 0.008, z], [0.045, 0.022, 0.035], Paint(0x8B8A7C, rough: 0.8, pattern: .rock), rows: 7, columns: 10)
            } else if abs(x) > 1.6 {
                // Apró virágok a fűben.
                let color: UInt32 = [0xF7F1E3, 0xF2C14E, 0xE88BB0][k % 3]
                for p in 0..<5 {
                    let a = Float(p) * 1.2566
                    m.ball([x + 0.022 * cos(a), y + 0.07, z + 0.022 * sin(a)], [0.018, 0.006, 0.018], Paint(color, rough: 0.6), rows: 6, columns: 8)
                }
                m.ball([x, y + 0.073, z], 0.010, Paint(0xE8902A, rough: 0.6))
                m.rod([x, y, z], [x, y + 0.07, z], 0.004, Paint(0x4E7A32))
            }
        }
        // Két óriásfa keretezi a tisztást.
        let bark = Paint(0x6A513A, rough: 0.95, pattern: .bark)
        m.tube([[-4.5, -0.2, -2.6], [-4.25, 1.3, -2.5], [-4.4, 2.8, -2.55], [-4.2, 4.6, -2.6]], [0.42, 0.29, 0.26, 0.22], bark, sides: 20)
        m.tube([[4.45, -0.2, -2.8], [4.25, 1.5, -2.7], [4.5, 3.0, -2.8], [4.3, 4.6, -2.9]], [0.46, 0.30, 0.27, 0.22], bark, sides: 20)
        let roots: [(V3, Float)] = [([-4.45, 0.35, -2.5], 1), ([4.4, 0.35, -2.7], -1)]
        for (root, out) in roots {
            for a in [Float(-0.5), 0.25, 1.0] { m.tube([root, root + [out * 0.45 * cos(a), -0.25, 0.45 * sin(a)], root + [out * 0.85 * cos(a), -0.38, 0.8 * sin(a)]], [0.16, 0.09, 0.03], bark) }
        }
        // A lajhár ága és a tukán csonkja.
        m.tube([[-4.3, 2.22, -2.45], [-3.4, 2.04, -1.75], [-2.55, 2.00, -1.5], [-1.95, 2.07, -1.5]], [0.13, 0.085, 0.07, 0.035], bark, sides: 14)
        m.tube([[-2.15, 2.05, -1.5], [-1.9, 2.24, -1.55]], [0.028, 0.010], bark)
        m.tube([[4.4, 0.45, -2.6], [3.45, 0.82, -1.95], [2.85, 0.90, -1.6], [2.38, 0.93, -1.52]], [0.15, 0.085, 0.066, 0.05], bark, sides: 14)
        let shoots: [(V3, Float)] = [([-2.05, 2.08, -1.48], 0.6), ([-3.25, 2.10, -1.72], -0.5), ([3.2, 0.92, -1.78], 0.4), ([-1.92, 2.22, -1.55], 1)]
        for (p, a) in shoots {
            for s in [Float(-1), 1] { m.blade(p, p + [s * 0.22, 0.10 + 0.04 * a, 0.05 * s], width: 0.06, droop: 0.06, Paint(0x5A9A3E, rough: 0.45, pattern: .leaf), steps: 5) }
        }
        return m
    }

    /// Mohás sziklafal: fektetett domborzat, a tetején hátrahajlik.
    private static func cliff(_ m: inout SolidMesh) {
        func top(_ x: Float) -> Float { 3.9 + 1.0 * bumps(x * 0.45, 3) + 0.35 * bumps(x * 1.6, 7) - 0.35 * ease(2.2, 0.8, abs(x - 0.45)) }
        func relief(_ x: Float, _ back: Float) -> Float {
            let y = -back
            // Álló sziklaoszlopok és vízszintes párkányok.
            let column = bumps(x * 1.1 + bumps(y, x) * 0.7, y * 0.28), ledge = bumps(x * 0.5, y * 1.7 + 4)
            let lump = column * 0.75 + ledge * 0.5 + bumps(x * 3.1, y * 3.3) * 0.16
            let behind = ease(2.0, 1.1, abs(x - 0.45))
            return lump * (1 - behind) + 0.1 * behind - max(0, y - top(x)) * 5
        }
        var wall = SolidMesh()
        wall.terrain(x: -15...15, near: 0, far: -6.2, rows: 80, columns: 160, { x, back in
            let y = -back, moss = ease(0.46, 0.66, bumps(x * 0.9 + 5, y * 1.3) * 0.7 + bumps(x * 3, y * 4) * 0.3 + 0.25 * ease(top(x) - 0.8, top(x), y))
            var paint = Paint(0x6B716C, rough: 0.95, pattern: .rock)
            paint.color = simd_mix(paint.color, Paint.linear(0x4A7034), V3(repeating: moss))
            let wet = ease(2.4, 1.2, abs(x - 0.45))
            paint.color *= 1 - 0.45 * wet
            paint.rough -= 0.5 * wet
            return paint
        }, height: relief)
        m.add(wall, at: move(0, -0.3, -11.1) * turnX(.pi / 2))
    }

    private static func falls() -> SolidMesh {
        var m = SolidMesh()
        func sheet(_ center: Float, _ wide: Float, _ z: Float, _ high: Float, _ color: UInt32) {
            m.surface(36, 40, Paint(color, rough: 0.2, pattern: .falls)) { s, t in
                let u = (t < 0.5 ? t * 2 : 2 - t * 2) - 0.5
                // Felül a perem hátrahajlik, lefelé a víz kiszélesedik és előrébb ér.
                let y = high * (1 - s) - 0.25 * s, lip = ease(0.12, 0, s)
                let x = center + u * wide * (0.82 + 0.34 * s) + 0.05 * sin(y * 2.3 + u * 9)
                return ([x, y - 0.12 * lip, z + 0.55 * s - 0.9 * lip + 0.07 * sin(u * 17) * (1 - abs(u) * 2) + 0.12 * (0.25 - u * u)], normalize([u * 0.6, 0.25, 1]))
            }
        }
        sheet(0.45, 2.0, -10.62, 4.05, 0x8CC4C8)
        sheet(0.15, 0.55, -10.42, 3.95, 0xB6E0E2)
        sheet(1.05, 0.35, -10.38, 4.0, 0xB6E0E2)
        sheet(-4.7, 0.5, -9.75, 2.6, 0x8CC4C8)
        return m
    }

    /// Lombcsomó: gömbre ültetett levelek, sötét maggal.
    private static func clump(seed: UInt64, greens: [UInt32]) -> SolidMesh {
        var m = SolidMesh(), random = SplitMix64(seed: seed)
        m.ball(.zero, [0.34, 0.27, 0.30], Paint(greens[3], rough: 0.9, pattern: .leaf), rows: 12, columns: 16)
        for k in 0..<120 {
            let y = Float.random(in: -0.55...1, using: &random), a = Float(k) * 2.399, r = (1 - y * y).squareRoot()
            let n: V3 = [r * cos(a), y, r * sin(a)], root = n * V3(0.36, 0.28, 0.32)
            let tip = root + n * Float.random(in: 0.10...0.24, using: &random) + [Float.random(in: -0.08...0.08, using: &random), -0.05, 0]
            m.blade(root, tip, width: 0.055, droop: 0.07, side: cross(n, [0.2, 1, 0.3]), fold: 0.15, Paint(greens[k % 4], rough: 0.5, pattern: .leaf), steps: 2)
        }
        return m
    }

    private static func fern() -> SolidMesh {
        var m = SolidMesh(), random = SplitMix64(seed: 9)
        for k in 0..<9 {
            let a = Float(k) * 2.399, up = Float.random(in: 0.45...1.1, using: &random), long = Float.random(in: 0.55...0.85, using: &random)
            let way = normalize(V3(cos(a), up, sin(a))), paint = Paint([0x4C9A3C, 0x63AC45, 0x3C8438][k % 3], rough: 0.5, pattern: .leaf)
            func rib(_ t: Float) -> V3 { way * long * t + [0, -0.55 * long * t * t, 0] }
            m.tube((0...5).map { rib(Float($0) / 5) }, [0.010, 0.009, 0.007, 0.006, 0.004, 0.002], paint, sides: 5, smooth: 2)
            let across = normalize(cross(way, [0, 1, 0]))
            for j in 2..<15 {
                let t = Float(j) / 15, size = 0.17 * pow(sin(.pi * min(1, t * 0.85 + 0.12)), 0.7), ahead = normalize(rib(t + 0.05) - rib(t))
                for s in [Float(-1), 1] { m.blade(rib(t), rib(t) + (across * s * 0.9 + ahead * 0.5) * size, width: 0.022, droop: 0.02, side: ahead, fold: 0.1, paint, steps: 3) }
            }
        }
        return m
    }

    /// Szív alakú óriáslevél száron, világos erekkel.
    private static func bigLeaf() -> SolidMesh {
        var m = SolidMesh()
        let green = Paint(0x3F8E46, rough: 0.35, pattern: .leaf), vein = Paint(0x9CCB6A, rough: 0.5)
        let base: V3 = [0, 0.62, 0.05], tip: V3 = [0, 0.78, 0.66]
        m.tube([.zero, [0, 0.40, -0.04], base], [0.022, 0.016, 0.012], Paint(0x5C8A34, rough: 0.6), sides: 8)
        m.blade(base, tip, width: 0.30, droop: 0.20, side: [1, 0, 0], fold: 0.12, green, steps: 14)
        for s in [Float(-1), 1] { m.blade(base, base + [s * 0.27, 0.06, -0.06], width: 0.12, droop: 0.08, side: [0, 0, 1], fold: 0.1, green, steps: 6) }
        func rib(_ t: Float) -> V3 { base + (tip - base) * t + [0, -0.20 * t * t + 0.008, 0] }
        m.tube((0...6).map { rib(Float($0) / 6 * 0.94) }, [0.009, 0.008, 0.007, 0.005, 0.004, 0.003, 0.002], vein, sides: 6, smooth: 2)
        for k in 1...4 {
            for s in [Float(-1), 1] {
                let t = Float(k) / 6, wide = 0.22 * sin(.pi * (0.1 + t * 0.85))
                m.rod(rib(t), rib(t + 0.13) + [s * wide, -0.03, 0], 0.003, vein)
            }
        }
        return m
    }

    private static func reeds() -> SolidMesh {
        var m = SolidMesh.tuft(height: 0.7, blades: 30, color: 0x6E9438, seed: 21)
        for (x, z, h) in [(Float(-0.05), Float(0.02), Float(0.66)), (0.07, -0.03, 0.55), (0.01, 0.06, 0.45)] {
            m.rod([x * 0.4, 0, z * 0.4], [x, h, z], 0.006, Paint(0x8A9A3E))
            m.tube([[x, h - 0.02, z], [x * 1.05, h + 0.11, z]], [0.022], Paint(0x6E4326, rough: 0.9, pattern: .bark))
        }
        return m
    }

    /// Lelógó inda levelekkel; az origó a felfüggesztés.
    private static func vine() -> SolidMesh {
        var m = SolidMesh()
        let stem = Paint(0x4E6E32, rough: 0.8, pattern: .bark)
        let spine = (0...8).map { i in V3(0.07 * sin(Float(i) * 1.3), -Float(i) * 0.22, 0.04 * cos(Float(i) * 1.9)) }
        m.tube(spine, [0.014], stem, sides: 6, smooth: 3)
        for (i, p) in spine.enumerated().dropFirst() {
            let s: Float = i % 2 == 0 ? 1 : -1
            m.blade(p, p + [s * 0.17, -0.07, 0.06], width: 0.055, droop: 0.05, Paint(i % 3 == 0 ? 0x6DAA44 : 0x458C3A, rough: 0.45, pattern: .leaf), steps: 4)
            if i % 3 == 2 {
                for k in 0..<5 {
                    let a = Float(k) * 1.2566
                    m.ball(p + [-s * 0.06 + 0.028 * cos(a), 0.028 * sin(a), 0.04], [0.022, 0.022, 0.010], Paint(0xE5578A, rough: 0.5), rows: 7, columns: 9)
                }
                m.ball(p + [-s * 0.06, 0, 0.052], 0.014, Paint(0xFFD94A, rough: 0.5))
            }
        }
        return m
    }

    private static func pad() -> SolidMesh {
        var flat = SolidMesh(), m = SolidMesh()
        let outline = (0..<24).map { k -> SIMD2<Float> in
            let a = 0.28 + Float(k) / 23 * (2 * .pi - 0.56)
            return [0.30 * cos(a - 1.2), 0.30 * sin(a - 1.2)]
        } + [[0, 0]]
        flat.slab(outline, z: 0, depth: 0.014, Paint(0x4F9A3E, rough: 0.35, pattern: .leaf))
        m.add(flat, at: turnX(-.pi / 2))
        for k in 0..<7 {
            let a = Float(k) * 0.85 + 0.4
            m.rod([0, 0.009, 0], [0.25 * cos(a), 0.009, 0.25 * sin(a)], 0.003, Paint(0x8FC65A, rough: 0.5))
        }
        return m
    }

    /// Tavirózsa.
    private static func flower() -> SolidMesh {
        var m = SolidMesh()
        for (count, long, up, color) in [(9, Float(0.14), Float(0.05), UInt32(0xF28DB2)), (7, 0.10, 0.09, 0xFFC2D6), (5, 0.06, 0.10, 0xFFF0F4)] {
            for k in 0..<count {
                let a = Float(k) / Float(count) * 2 * .pi + up * 20
                m.blade([0, 0.015, 0], [long * cos(a), up, long * sin(a)], width: 0.032, droop: -0.02, side: [-sin(a), 0, cos(a)], fold: 0.1, Paint(color, rough: 0.5), steps: 5)
            }
        }
        m.ball([0, 0.06, 0], [0.028, 0.02, 0.028], Paint(0xFFC928, rough: 0.6))
        return m
    }

    private static func foam() -> SolidMesh {
        var m = SolidMesh()
        let white = Paint(0xE4F6F6, rough: 0.9)
        m.blob([.ball(.zero, 0.16, stretch: [1.3, 0.8, 1], white), .ball([0.18, -0.03, 0.04], 0.11, white), .ball([-0.17, -0.02, 0.02], 0.12, white),
                .ball([0.04, 0.09, 0], 0.09, white)], blend: 0.06, cell: 0.028)
        return m
    }

    private static func butterfly() -> SolidMesh {
        var m = SolidMesh()
        let dark = Paint(0x2A2230, rough: 0.6)
        m.ball(.zero, [0.012, 0.012, 0.05], dark, rows: 8, columns: 10)
        for s in [Float(-1), 1] { m.rod([0, 0.005, 0.04], [s * 0.035, 0.045, 0.075], 0.003, dark) }
        return m
    }

    private static func butterflyWing() -> SolidMesh {
        var m = SolidMesh()
        let blue = Paint(0x3FA9F5, rough: 0.35, glow: 0.15)
        m.ball([0.065, 0, 0.022], [0.065, 0.004, 0.045], blue, rows: 8, columns: 14)
        m.ball([0.045, 0, -0.038], [0.045, 0.004, 0.035], Paint(0x7B5CE0, rough: 0.35, glow: 0.15), rows: 8, columns: 12)
        m.ball([0.095, 0.005, 0.03], [0.018, 0.002, 0.014], Paint(0xF4FAFF, rough: 0.5), rows: 6, columns: 8)
        return m
    }

    private static func firefly() -> SolidMesh {
        var m = SolidMesh()
        m.ball(.zero, [0.022, 0.018, 0.018], Paint(0x3A2C1C, rough: 0.6), rows: 8, columns: 10)
        m.ball([-0.026, -0.004, 0], 0.024, Paint(0xD8FF5A, rough: 0.4, glow: 3.2))
        for s in [Float(-1), 1] { m.ball([0.002, 0.024, s * 0.018], [0.016, 0.004, 0.022], Paint(0xDCEEF8, rough: 0.2), rows: 6, columns: 8) }
        return m
    }

    // MARK: Lajhár

    private static let coat = Paint(0x9A8264, rough: 0.95, pattern: .fur, scale: 0.22), cream = Paint(0xE9D9B6, rough: 0.75), mask = Paint(0x513A2A, rough: 0.8)

    private static func slothBody() -> SolidMesh {
        var m = SolidMesh()
        m.blob([.ball([0, 0, 0], 0.19, stretch: [1.15, 1.05, 0.85], coat), .ball([-0.14, -0.06, 0], 0.15, coat),
                .ball([0.10, 0.09, 0.02], 0.12, coat)], blend: 0.08, cell: 0.025)
        return m
    }

    private static func slothHead() -> SolidMesh {
        var m = SolidMesh()
        m.blob([.ball(.zero, 0.165, stretch: [1.12, 0.98, 0.95], coat)], blend: 0.05, cell: 0.022)
        return m
    }

    /// Világos arc, sötét szemsáv, fekete orr és örök mosoly; a szőr elé ül.
    private static func slothFace() -> SolidMesh {
        var m = SolidMesh()
        m.blob([.ball([0, -0.012, 0.135], 0.096, stretch: [1.25, 1.02, 0.62], cream), .ball([0, -0.055, 0.17], 0.052, stretch: [1.2, 0.85, 0.9], cream)], blend: 0.04, cell: 0.008)
        for s in [Float(-1), 1] {
            m.tube([[s * 0.042, 0.028, 0.188], [s * 0.095, 0.004, 0.180], [s * 0.140, -0.035, 0.140]], [0.036, 0.031, 0.015], mask, sides: 10)
        }
        m.ball([0, -0.028, 0.222], [0.036, 0.025, 0.022], Paint(0x1C1210, rough: 0.25))
        m.tube([[-0.055, -0.065, 0.205], [-0.025, -0.084, 0.216], [0.025, -0.084, 0.216], [0.055, -0.065, 0.205]], [0.0065], Paint(0x2A1812, rough: 0.6), sides: 7)
        return m
    }

    private static let armLength: Float = 0.36

    private static func slothArm() -> SolidMesh {
        var m = SolidMesh()
        m.blob([.limb(.zero, [armLength, 0, 0], 0.064, 0.048, coat)], blend: 0.02, cell: 0.0245)
        return m
    }

    /// Kéz három hosszú karommal; az origó a csukló, +x az ujjak felé.
    private static func slothClaw() -> SolidMesh {
        var m = SolidMesh()
        m.ball([0.01, 0, 0], [0.055, 0.048, 0.048], mask)
        for z in [Float(-0.026), 0, 0.026] { m.tube([[0.03, 0.008, z], [0.10, 0.022, z], [0.135, -0.012, z]], [0.015, 0.012, 0.003], Paint(0xE6D7B8, rough: 0.35), sides: 8) }
        return m
    }

    /// Szemhéj nélkül a pislogás nem látszana a sötét sávban: világos héj csukódik a szemre.
    private static func lid() -> SolidMesh {
        var m = SolidMesh()
        m.ball(.zero, [0.043, 0.043, 0.035], Paint(0xC9A981, rough: 0.8), rows: 10, columns: 14)
        m.tube([[-0.040, -0.002, 0.026], [0, -0.010, 0.038], [0.040, -0.002, 0.026]], [0.006], Paint(0x2A1812, rough: 0.6), sides: 6)
        return m
    }

    /// Banánfürt; az origó a kocsány teteje.
    private static func banana() -> SolidMesh {
        var m = SolidMesh()
        let yellow = Paint(0xFFD230, rough: 0.4), tip = Paint(0x6A4A18, rough: 0.6)
        for (k, x) in [Float(-0.055), 0, 0.055].enumerated() {
            let z: Float = k == 1 ? 0.035 : 0
            let path: [V3] = [[x * 0.2, -0.02, 0], [x, -0.08, z], [x * 1.5, -0.17, z], [x * 1.25, -0.25, z]]
            m.tube(path, [0.014, 0.035, 0.033, 0.012], yellow, sides: 10)
            m.ball(path[3] + [0, -0.008, 0], 0.012, tip)
        }
        m.ball([0, -0.015, 0], [0.028, 0.025, 0.028], tip)
        return m
    }

    // MARK: Tukán

    private static let black = Paint(0x17171F, rough: 0.55), toucanNeck: V3 = [0.04, 0.31, 0]

    private static func toucan() -> SolidMesh {
        var m = SolidMesh()
        m.blob([.limb([-0.03, 0.17, 0], [0.03, 0.29, 0], 0.125, 0.095, black), .ball([0.085, 0.24, 0], 0.075, stretch: [0.8, 1.2, 1], Paint(0xFFF1C9, rough: 0.6))], blend: 0.03, cell: 0.011)
        m.blob([.limb([-0.08, 0.12, 0], [-0.28, -0.04, 0], 0.055, 0.025, black)], blend: 0.02, cell: 0.012)
        m.ball([-0.11, 0.095, 0], [0.055, 0.035, 0.07], Paint(0xE83A2E, rough: 0.6))
        for s in [Float(-1), 1] {
            m.rod([0, 0.08, s * 0.055], [0.015, 0.015, s * 0.055], 0.016, Paint(0x3E86C8, rough: 0.5))
            m.tube([[-0.04, 0.012, s * 0.055], [0.02, 0.025, s * 0.055], [0.075, 0.0, s * 0.055]], [0.014], Paint(0x3E86C8, rough: 0.5), sides: 8)
        }
        return m
    }

    /// Az origó a nyak; a csőr +x felé, a hegye `beakTip`.
    private static func toucanHead() -> SolidMesh {
        var m = SolidMesh()
        m.blob([.ball([0.01, 0.075, 0], 0.092, black), .ball([0.055, 0.03, 0], 0.062, Paint(0xFFE48A, rough: 0.6))], blend: 0.03, cell: 0.009)
        for s in [Float(-1), 1] { m.ball([0.045, 0.098, s * 0.072], [0.050, 0.050, 0.022], Paint(0x35B8C9, rough: 0.5)) }
        // Nagy, tarka csőr.
        m.blob([.limb([0.09, 0.085, 0], [0.22, 0.09, 0], 0.052, 0.050, Paint(0xFFB01F, rough: 0.25)), .limb([0.22, 0.09, 0], [0.33, 0.055, 0], 0.050, 0.020, Paint(0xFF7A1A, rough: 0.25)),
                .limb([0.33, 0.055, 0], [0.355, 0.015, 0], 0.020, 0.009, Paint(0xD62F2F, rough: 0.25))], blend: 0.015, cell: 0.006)
        m.blob([.limb([0.09, 0.028, 0], [0.30, 0.022, 0], 0.030, 0.012, Paint(0x7CC23A, rough: 0.3))], blend: 0.01, cell: 0.006)
        m.tube([[0.092, 0.050, 0.046], [0.20, 0.046, 0.043], [0.31, 0.032, 0.017]], [0.005], Paint(0x2A2016), sides: 6)
        return m
    }

    private static let beakTip: V3 = [0.34, 0.035, 0]

    private static func toucanWing() -> SolidMesh {
        var m = SolidMesh()
        m.blob([.limb(.zero, [-0.17, -0.07, 0], 0.052, 0.030, Paint(0x242634, rough: 0.5)), .limb([-0.10, -0.05, 0], [-0.26, -0.09, 0], 0.030, 0.008, Paint(0x2C3A6A, rough: 0.5))],
               blend: 0.025, cell: 0.011)
        return m
    }

    // MARK: Béka

    private static func frog() -> SolidMesh {
        var m = SolidMesh()
        let green = Paint(0x58C23A, rough: 0.3), belly = Paint(0xE7F29A, rough: 0.45)
        m.blob([.ball([0, 0.09, 0], 0.10, stretch: [1.2, 0.95, 1], green), .ball([0, 0.065, 0.04], 0.082, stretch: [1.15, 0.85, 1], belly),
                .ball([-0.062, 0.19, 0.03], 0.048, green), .ball([0.062, 0.19, 0.03], 0.048, green), .ball([0, 0.13, 0.04], 0.075, stretch: [1.3, 0.8, 1], green)],
               blend: 0.035, cell: 0.008)
        for s in [Float(-1), 1] {
            m.tube([[s * 0.09, 0.07, -0.03], [s * 0.18, 0.10, 0.0], [s * 0.14, 0.02, 0.07]], [0.045, 0.032, 0.018], green, sides: 10)
            m.tube([[s * 0.06, 0.08, 0.08], [s * 0.085, 0.015, 0.14]], [0.024, 0.015], green, sides: 8)
            for d in [Float(-0.035), 0, 0.035] { m.ball([s * 0.09 + d, 0.012, 0.165], 0.014, green) }
            m.ball([s * 0.07, 0.115, 0.115], [0.020, 0.013, 0.008], Paint(0xF59A9A, rough: 0.5))
        }
        m.tube([[-0.062, 0.122, 0.128], [-0.03, 0.104, 0.140], [0.03, 0.104, 0.140], [0.062, 0.122, 0.128]], [0.006], Paint(0x1E4A14, rough: 0.6), sides: 7)
        return m
    }

    // MARK: Krokodil

    private static let hide = Paint(0x759640, rough: 0.6), snout = Paint(0x7FA044, rough: 0.55)
    private static let hinge: V3 = [0.40, 0.11, 0]

    /// Farönknek álcázott hát: kéreg, mohafolt, gomba, hajtás.
    private static func crocBody() -> SolidMesh {
        var m = SolidMesh()
        let bark = Paint(0x6E6236, rough: 0.9, pattern: .bark)
        m.blob([.limb([-0.75, 0.03, 0], [0.12, 0.07, 0], 0.13, 0.17, bark), .limb([0.12, 0.07, 0], [0.36, 0.09, 0], 0.17, 0.13, hide), .ball([0.36, 0.25, 0.085], 0.075, snout), .ball([0.36, 0.25, -0.085], 0.075, snout),
                .limb([-0.75, 0.03, 0], [-1.20, -0.02, 0.05], 0.12, 0.04, bark)], blend: 0.05, cell: 0.017)
        for k in 0..<9 {
            let x = -0.90 + Float(k) * 0.125
            for z in [Float(-0.055), 0.055] { m.ball([x, 0.19 + 0.04 * ease(-0.95, -0.2, x), z], [0.035, 0.028, 0.026], Paint(0x57602E, rough: 0.8), rows: 7, columns: 10) }
        }
        for (x, z, r) in [(Float(-0.52), Float(0.09), Float(0.055)), (-0.44, 0.12, 0.035)] {
            m.rod([x, 0.16, z], [x, 0.26 + r, z], 0.014, Paint(0xF2E6CC))
            m.ball([x, 0.27 + r, z], [r, r * 0.55, r], Paint(0xE04A32, rough: 0.4))
        }
        for s in [Float(-1), 1] { m.blade([-0.1, 0.22, 0], [-0.1 + s * 0.14, 0.36, 0.02], width: 0.04, droop: 0.03, Paint(0x6DBA44, rough: 0.4, pattern: .leaf), steps: 5) }
        return m
    }

    /// Felső állkapocs; az origó a csuklója. A szemdombok a fejen maradnak, hogy tátott szájnál is lássanak.
    private static func crocUpper() -> SolidMesh {
        var m = SolidMesh()
        m.blob([.limb([0.0, 0.035, 0], [0.56, 0.028, 0], 0.085, 0.052, snout), .ball([0.56, 0.042, 0], 0.062, stretch: [1, 0.8, 1.15], snout)], blend: 0.045, cell: 0.012)
        for s in [Float(-1), 1] {
            m.ball([0.59, 0.09, s * 0.030], [0.014, 0.010, 0.014], Paint(0x2E3A14))
            for k in 0..<6 {
                let x = 0.16 + Float(k) * 0.08
                m.tube([[x, -0.015, s * (0.066 - Float(k) * 0.004)], [x, -0.065, s * (0.062 - Float(k) * 0.004)]], [0.019, 0.010], Paint(0xFFFDF2, rough: 0.2), sides: 8)
            }
        }
        return m
    }

    private static func crocLower() -> SolidMesh {
        var m = SolidMesh()
        m.blob([.limb([0.0, -0.045, 0], [0.56, -0.060, 0], 0.070, 0.040, Paint(0xC9C77A, rough: 0.6))], blend: 0.03, cell: 0.012)
        m.ball([0.28, -0.008, 0], [0.24, 0.022, 0.052], Paint(0xE8707E, rough: 0.5))
        for s in [Float(-1), 1] {
            for k in 0..<6 {
                let x = 0.19 + Float(k) * 0.075
                m.tube([[x, -0.03, s * 0.058], [x, 0.018, s * 0.056]], [0.016, 0.008], Paint(0xFFFDF2, rough: 0.2), sides: 8)
            }
        }
        return m
    }

    private static func bird() -> SolidMesh {
        var m = SolidMesh()
        let blue = Paint(0x2F9FE8, rough: 0.6), belly = Paint(0xFFE27A, rough: 0.6)
        m.blob([.ball([0, 0.085, 0], 0.062, blue), .ball([-0.025, 0.07, 0], 0.048, belly), .ball([-0.02, 0.158, 0], 0.052, blue),
                .limb([0.04, 0.085, 0], [0.13, 0.13, 0], 0.028, 0.007, blue)], blend: 0.025, cell: 0.007)
        m.tube([[-0.065, 0.155, 0], [-0.105, 0.146, 0]], [0.016, 0.003], Paint(0xFF8A1E, rough: 0.4), sides: 8)
        for s in [Float(-1), 1] {
            m.ball([-0.045, 0.175, s * 0.036], 0.019, Paint(0xFFFFFF, rough: 0.1))
            m.ball([-0.056, 0.176, s * 0.047], 0.010, Paint(0x08080A, rough: 0.05))
            m.rod([0, 0.04, s * 0.025], [-0.005, 0.0, s * 0.025], 0.006, Paint(0xFF8A1E))
            m.ball([0.005, 0.095, s * 0.060], [0.045, 0.032, 0.012], Paint(0x1C6FB8, rough: 0.6))
        }
        for x in [Float(-0.02), 0.01] { m.tube([[x, 0.20, 0], [x + 0.03, 0.245, 0]], [0.009, 0.003], blue, sides: 6) }
        return m
    }

    /// Fogkefe; az origó a nyele vége a madárnál, a sörték −x felé.
    private static func brush() -> SolidMesh {
        var m = SolidMesh()
        m.rod(.zero, [-0.20, -0.02, 0], 0.012, Paint(0xF2459A, rough: 0.2))
        m.box([-0.21, -0.022, 0], [0.07, 0.022, 0.034], Paint(0xF2459A, rough: 0.2), round: 0.008)
        m.box([-0.21, -0.047, 0], [0.062, 0.030, 0.028], Paint(0xF6FBFF, rough: 0.6), round: 0.004)
        return m
    }

    // MARK: Víziló

    private static let skinPaint = Paint(0xA58AA8, rough: 0.35), muzzle = Paint(0xD9A8B6, rough: 0.35)

    private static func hippo() -> SolidMesh {
        var m = SolidMesh()
        m.blob([.ball([0, 0.27, -0.06], 0.24, stretch: [1.05, 1, 0.95], skinPaint), .ball([0, 0.15, 0.18], 0.22, stretch: [1.25, 0.78, 1], muzzle),
                .ball([0, -0.05, -0.28], 0.34, stretch: [1.1, 0.8, 1.15], skinPaint), .ball([-0.12, 0.43, 0.08], 0.085, skinPaint), .ball([0.12, 0.43, 0.08], 0.085, skinPaint)],
               blend: 0.07, cell: 0.022)
        for s in [Float(-1), 1] {
            m.ball([s * 0.11, 0.31, 0.33], [0.055, 0.042, 0.045], muzzle)
            m.ball([s * 0.11, 0.325, 0.372], [0.022, 0.018, 0.008], Paint(0x4A2A44, rough: 0.6))
            m.ball([s * 0.075, 0.015, 0.38], [0.032, 0.038, 0.020], Paint(0xFFF8E8, rough: 0.2))
            m.ball([s * 0.215, 0.17, 0.32], [0.040, 0.025, 0.014], Paint(0xE87C96, rough: 0.5))
        }
        m.tube([[-0.20, 0.09, 0.33], [-0.10, 0.052, 0.385], [0.10, 0.052, 0.385], [0.20, 0.09, 0.33]], [0.010], Paint(0x5A2E48, rough: 0.6), sides: 8)
        return m
    }

    /// Pöttyös fürdősapka virággal; az origó a fej teteje.
    private static func cap() -> SolidMesh {
        var m = SolidMesh()
        m.lathe(.zero, [[0.20, 0], [0.205, 0.03], [0.175, 0.095], [0.11, 0.14], [0, 0.158]], Paint(0x2FB8C9, rough: 0.25, pattern: .dots, scale: 0.075), columns: 32)
        m.ring([0, 0.008, 0], radius: 0.20, thickness: 0.018, Paint(0xFFF3DC, rough: 0.4))
        for k in 0..<6 {
            let a = Float(k) * 1.047
            m.ball([0.14 + 0.036 * cos(a), 0.11 + 0.036 * sin(a), 0.085], [0.028, 0.028, 0.012], Paint(0xFF6FA5, rough: 0.4))
        }
        m.ball([0.14, 0.11, 0.10], 0.022, Paint(0xFFD94A, rough: 0.4))
        return m
    }

    private static func ear() -> SolidMesh {
        var m = SolidMesh()
        m.ball([0, 0.05, 0], [0.045, 0.062, 0.028], skinPaint)
        m.ball([0, 0.05, 0.02], [0.025, 0.040, 0.012], Paint(0xE88CA4, rough: 0.6))
        return m
    }

    private static func duck() -> SolidMesh {
        var m = SolidMesh()
        let yellow = Paint(0xFFD61F, rough: 0.15)
        m.blob([.ball([0, 0.065, 0], 0.085, stretch: [1.25, 0.85, 1], yellow), .ball([0.055, 0.17, 0], 0.062, yellow), .limb([-0.08, 0.08, 0], [-0.15, 0.13, 0], 0.035, 0.010, yellow)],
               blend: 0.028, cell: 0.008)
        m.ball([0.125, 0.158, 0], [0.038, 0.014, 0.030], Paint(0xFF7A1A, rough: 0.2))
        for s in [Float(-1), 1] { m.ball([0.095, 0.19, s * 0.043], 0.012, Paint(0x0A0A10, rough: 0.05)) }
        return m
    }

    /// Egységnyi magas, felfelé kiszélesedő vízoszlop.
    private static func jet() -> SolidMesh {
        var m = SolidMesh()
        m.lathe(.zero, [[0.035, 0], [0.028, 0.45], [0.040, 0.80], [0.11, 0.95], [0.085, 1.0], [0, 1.02]], Paint(0xA8E2EC, rough: 0.15, pattern: .falls), columns: 18)
        return m
    }

    // MARK: Mozgás

    static func pose(_ now: LandMoment) -> [SolidInstance] {
        var all = [SolidInstance(part: Part.land.rawValue)]
        func put(_ part: Part, _ model: simd_float4x4, tint: V4 = [1, 1, 1, 0]) { all.append(SolidInstance(part: part.rawValue, model: model, tint: tint)) }
        let calm: Float = now.isCalm ? 0.35 : 1
        put(.falls, matrix_identity_float4x4)
        scenery(now, calm, put)
        func add(_ more: [SolidInstance]) { all += more }
        slothAndToucan(now, calm, put, add)
        crocScene(now, calm, put, add)
        hippoScene(now, calm, put, add)
        flyers(now, calm, put)
        return all
    }

    private static func scenery(_ now: LandMoment, _ calm: Float, _ put: (Part, simd_float4x4, V4) -> Void) {
        func set(_ part: Part, _ model: simd_float4x4) { put(part, model, [1, 1, 1, 0]) }
        // Lomb a sziklafal tetején és párkányain.
        var random = SplitMix64(seed: 31)
        for k in 0..<30 {
            let x = -12.5 + Float(k) * 0.86 + Float.random(in: -0.25...0.25, using: &random)
            let gap = abs(x - 0.45) < 1.5
            let y = (gap ? 4.45 : 3.9 + 1.0 * bumps(x * 0.45, 3)) + Float.random(in: -0.15...0.3, using: &random)
            set(k % 3 == 0 ? .clumpDark : .clump, move(x, y, gap ? -12.4 : -11.1) * turnY(Float(k)) * grow(Float.random(in: 1.3...1.9, using: &random)))
        }
        for (k, (x, y, s)) in [(Float(-2.4), Float(3.2), Float(0.9)), (-3.3, 1.7, 0.8), (-6.2, 3.0, 1.3), (-7.8, 1.4, 1.5), (2.6, 2.9, 1.0), (3.6, 3.5, 0.9), (4.6, 1.6, 1.2),
                               (6.8, 2.6, 1.6), (8.6, 1.0, 1.7), (-9.6, 2.8, 1.7), (-1.5, 4.0, 0.8), (2.2, 4.2, 0.9)].enumerated() {
            set(k % 2 == 0 ? .clumpDark : .clump, move(x, y, -10.2) * turnY(Float(k) * 2) * grow(s))
        }
        // Parti bokrok a tó két oldalán.
        for (k, (x, z, s)) in [(Float(-6.6), Float(-7.0), Float(1.7)), (-7.2, -5.0, 1.9), (-5.9, -9.2, 1.5), (6.4, -8.6, 1.8), (7.2, -5.8, 2.0), (6.3, -3.4, 1.2), (-6.4, -2.8, 1.3)].enumerated() {
            set(k % 2 == 0 ? .clump : .clumpDark, move(x, 0.35 * s, z) * turnY(Float(k) * 1.3) * grow(s))
        }
        // Perembokrok a vízesés két oldalán.
        for (k, x) in [Float(-1.15), 2.05].enumerated() { set(.clumpDark, move(x, 4.15, -10.5) * turnY(Float(k) * 2) * grow(1.2)) }
        // A fák koronája fent a széleken.
        for (k, (x, y, z, s)) in [(Float(-4.1), Float(3.75), Float(-2.6), Float(1.5)), (-3.1, 4.05, -3.1, 1.2), (-5.2, 3.0, -3.0, 1.3), (4.1, 3.7, -2.8, 1.5), (3.0, 4.1, -3.4, 1.2), (5.3, 2.9, -3.2, 1.4)].enumerated() {
            set(k % 3 == 1 ? .clump : .clumpDark, move(x, y, z) * turnY(Float(k) * 0.9) * grow(s))
        }
        for (k, (x, z, s)) in [(Float(-3.55), Float(-1.35), Float(1.05)), (-3.0, -0.5, 0.65), (-4.3, -1.5, 1.3), (3.55, -1.6, 1.0), (3.15, -0.45, 0.7), (4.3, -1.3, 1.25), (-5.0, -4.6, 1.4),
                               (5.0, -5.6, 1.6), (-4.4, -9.4, 1.3), (3.9, -9.6, 1.4), (-2.6, -10.4, 1.0), (3.0, -10.4, 1.1)].enumerated() {
            set(.fern, move(x, max(0, soil(x, z)) - 0.02, z) * turnY(Float(k) * 2.1) * grow(s))
        }
        for (x, y, z, a, s) in [(Float(-3.5), Float(-0.1), Float(-0.3), Float(0.85), Float(0.95)), (-3.9, 0.0, -0.9, 0.3, 1.15), (3.55, -0.1, -0.3, -0.9, 1.0), (3.95, 0.0, -0.95, -0.35, 1.2),
                                (-4.3, 0.9, -2.3, 0.9, 0.9), (4.15, 1.9, -2.5, -0.8, 0.85), (4.35, 0.1, -2.1, -0.2, 1.3), (-5.6, 0.2, -5.4, 0.6, 1.7), (5.8, 0.2, -6.4, -0.5, 1.8)] {
            set(.bigLeaf, move(x, y, z) * turnY(a) * grow(s))
        }
        for (k, (x, z)) in [(Float(-2.6), Float(-0.55)), (-1.9, -0.7), (-3.2, 0.3), (2.45, -0.5), (3.0, 0.35), (1.55, -0.75), (-4.1, -0.2), (4.0, -0.1), (-1.0, -0.9), (0.4, -0.95)].enumerated() {
            set(.tuft, move(x, soil(x, z) - 0.02, z) * turnY(Float(k)) * grow(abs(x) < 1.6 ? 0.55 : 1))
        }
        for (k, (x, z, s)) in [(Float(-4.6), Float(-2.9), Float(1.1)), (4.15, -3.3, 1.2), (-4.9, -6.6, 1.5), (4.9, -7.8, 1.6), (-3.4, -10.0, 1.2), (3.6, -1.35, 0.8)].enumerated() {
            set(.reeds, move(x, water - 0.03, z) * turnY(Float(k) * 1.7) * grow(s))
        }
        for (k, (x, y, z, s)) in [(Float(-3.55), Float(3.45), Float(-1.6), Float(0.8)), (-2.95, 3.9, -2.4, 1.1), (3.35, 3.4, -1.7, 0.9), (2.75, 4.1, -2.8, 1.0), (-4.9, 5.0, -8.5, 1.5),
                                  (4.4, 5.1, -8.8, 1.7), (3.9, 3.1, -2.2, 0.7)].enumerated() {
            set(.vine, move(x, y, z) * turnZ(swing(now.time, 5.5 + Double(k) * 0.6, Double(k) * 0.3) * 0.05 * calm) * turnX(swing(now.time, 7.1, Double(k) * 0.17) * 0.03 * calm) * grow(s))
        }
        // Tavirózsák.
        for (k, (x, z, s, bloom)) in [(Float(-1.7), Float(-3.4), Float(0.9), true), (-0.9, -4.8, 1.0, false), (1.4, -5.6, 1.1, true), (0.5, -3.0, 0.7, false), (-2.4, -6.6, 1.3, true),
                                      (3.9, -5.4, 1.2, false), (-4.3, -5.8, 1.2, true), (2.4, -7.6, 1.2, false), (1.25, -2.15, 0.65, true), (4.1, -2.2, 0.8, true)].enumerated() {
            let y = water + 0.012 + swing(now.time, 4.2, Double(k) * 0.21) * 0.006 * calm
            set(.pad, move(x, y, z) * turnY(Float(k) * 2.3 + swing(now.time, 11, Double(k) * 0.1) * 0.12 * calm) * grow(s))
            set(.flower, move(x + 0.05, y + 0.005, z) * turnY(Float(k)) * grow(bloom ? s * 0.95 : 0.001))
        }
        // Hab és permet a vízesés tövében.
        for k in 0..<14 {
            let side = k < 11, x: Float = side ? -0.75 + Float(k) * 0.24 : -5.05 + Float(k - 11) * 0.33, z: Float = side ? -9.85 + 0.14 * Float(k % 3) : -9.15
            let puff = 0.85 + 0.25 * swing(now.time, 1.1 + Double(k % 4) * 0.23, Double(k) * 0.31) * calm
            set(.foam, move(x, water + 0.02, z) * turnY(Float(k)) * grow((side ? (k % 2 == 0 ? 1.15 : 0.8) : 0.7) * puff))
        }
        for k in 0..<46 {
            // Zárt pálya: ívben fel, a víz alatt vissza.
            let period = 1.1 + Double(k % 5) * 0.13, f = loop(now.time, every: period, delay: Double(k) * 0.137) / Float(period)
            let x0 = -0.8 + Float(k % 23) * 0.115, reach = (Float(k % 7) - 3) * 0.14
            let up: Float = f < 0.75 ? sin(.pi * f / 0.75) : -0.5 * sin(.pi * (f - 0.75) / 0.25)
            let along: Float = f < 0.75 ? ease(0, 0.75, f) : 1 - ease(0.75, 1, f)
            set(.drop, move(x0 + reach * along, water + (0.25 + Float(k % 4) * 0.14) * up * (0.4 + 0.6 * calm), -9.7 + 0.3 * along) * grow(1.3))
        }
    }

    private static func tipNow(_ head: simd_float4x4) -> V3 {
        let tip = head * V4(beakTip, 1)
        return [tip.x, tip.y, tip.z]
    }

    /// Két ponthoz a könyök: a kar két `armLength` hosszú darabja lefelé hajlik.
    private static func elbow(_ a: V3, _ b: V3, bend: V3) -> V3 {
        let d = b - a, far = min(length(d), armLength * 1.98), middle = a + normalize(d) * far / 2
        let out = bend - normalize(d) * dot(bend, normalize(d))
        return middle + normalize(out) * max(0, armLength * armLength - far * far / 4).squareRoot()
    }

    /// 44 mp: 3–17 nyúl a banánért, 16,6-kor indul a tukán, 18-nál elkapja, 19,4-kor pislog a lajhár, 21,5-kor a tukán lenyeli, 22–29 a lajhár a nézőkre mered.
    /// 29-től jön a béka: 31-nél ölti a nyelvét, 31,4-kor a csőrre ragad, a tukán felemeli, 36,6-nál elengedi, 37,5-kor csobban, 40-re a bogár a fején ül.
    private static func slothAndToucan(_ now: LandMoment, _ calm: Float, _ put: (Part, simd_float4x4, V4) -> Void, _ add: ([SolidInstance]) -> Void) {
        func set(_ part: Part, _ model: simd_float4x4) { put(part, model, [1, 1, 1, 0]) }
        let t = loop(now.time, every: 44)

        // Tukán
        let perched = perch, grabbed = bananaSpot + [0.34, -0.40, 0.02]
        let go = ease(16.4, 18.1, t), back = ease(18.3, 20.6, t)
        let feet: V3 = t < 18.2 ? arc(perched, grabbed, go, lift: 0.75) + [0, 0, -4 * go * (1 - go) * 0.8] : arc(grabbed, perched, back, lift: 0.95) + [0, 0, -4 * back * (1 - back) * 1.0]
        let flying = max(during(t, 16.3, 18.3, soft: 0.25), during(t, 18.2, 20.8, soft: 0.25))
        // Visszaút közben jobbra néz, leszálláskor a nézők felé fordulva vissza.
        let yaw = .pi + 0.45 - (.pi + 0.45 - 0.05) * (ease(18.25, 18.8, t) - ease(20.3, 20.95, t))
        let swallow = during(t, 21.0, 22.2, soft: 0.35)
        let stuck = during(t, 31.4, 36.6, soft: 0.5), shake = during(t, 34.8, 36.6, soft: 0.3)
        let hop = max(0, swing(now.time, 0.9)) * during(loop(now.time, every: 9.5, delay: 2), 0, 1.8) * 0.035 * calm * (1 - flying)
        let bird = move(feet + [0, hop * (1 - stuck), 0]) * turnY(yaw) * turnZ(-flying * 0.18) * grow(1.12)
        set(.toucan, bird)
        let flap = swing(now.time, 0.62) * 0.9 * flying * (0.5 + 0.5 * calm)
        for s in [Float(-1), 1] {
            set(.toucanWing, bird * move(0.02, 0.24, s * 0.11) * turnX(s * (-0.12 - 1.1 * flying - flap)) * turnY(s * 0.5 * flying))
        }
        // A fej: figyeli a lajhárt, nyeléskor hátraszegi, ha ráragad a nyelv, felrántja és rázza.
        let nod = 0.04 * swing(now.time, 3.4) * calm + 0.75 * swallow + 0.55 * during(t, 32.0, 36.4, soft: 0.8) - 0.12 * during(t, 31.4, 32.0, soft: 0.2)
        let head = bird * move(toucanNeck) * turnZ(nod) * turnY(shake * swing(now.time, 0.5) * 0.32 * calm + 0.12 * swing(now.time, 6.7) * (1 - stuck) * calm)
        set(.toucanHead, head)
        let awed = max(during(t, 31.4, 37, soft: 0.3), during(t, 17.9, 18.8, soft: 0.3))
        for s in [Float(-1), 1] {
            let eye = head * move(0.062, 0.100, s * 0.088) * turnY(s > 0 ? 0.25 : .pi - 0.25) * grow(0.85 + 0.12 * awed)
            var look = simd_mix(bananaSpot, V3(2.2, 1.4, 4), V3(repeating: ease(19, 21, t) * (1 - ease(26, 28, t))))
            look += (V3(1.9, 0.6, 0) - look) * during(t, 26, 31.4, soft: 1)
            // Ragadáskor bandzsít a csőre hegyére.
            look += (tipNow(head) + [0, 0, 0.3] - look) * during(t, 31.4, 37, soft: 0.3)
            add(Gaze(ball: Part.eye.rawValue, pupil: Part.pupil.rawValue, radius: 0.04).pose(eye, [.zero], target: look, blink: blinking(now.time, every: 4.9, delay: 0.4) * (1 - awed)))
        }
        let beak = tipNow(head)

        // Szentjánosbogár és béka
        let hover = beak + [-0.09, -0.02, 0.05]
        let wander: V3 = [1.85 + 0.30 * swing(now.time, 3.7) * calm, 0.95 + 0.20 * swing(now.time, 2.3, 0.2) * calm, -1.25 + 0.12 * swing(now.time, 4.9)]
        let tease = during(t, 28.5, 31.6, soft: 1.2), dodge = during(t, 31.1, 39.6, soft: 0.45), sit = during(t, 39.2, 43.2, soft: 0.9)

        let dive = during(t, 37.0, 38.9, soft: 0.6)
        let lift = ease(32.0, 33.8, t)
        let pad = padSpot + [0, swing(now.time, 4.2) * 0.008 * calm, 0]
        let hang = beak + [-0.16 + 0.09 * swing(now.time, 1.5) * during(t, 33, 36.4, soft: 0.6) * calm, -0.66, 0.16]
        let fall = min(1, max(0, (t - 36.6) / 1.0))
        var sits = pad + (hang - pad) * lift * (t < 36.6 ? 1 : 0)
        if t >= 36.6 { sits = arc(hang, pad, fall, lift: 0.18) }
        sits.y -= dive * 0.42
        let breath = 1 + 0.05 * swing(now.time, 1.3) * calm, gulp = during(t, 30.3, 31.0, soft: 0.3)
        let swingFrog = during(t, 32.6, 36.8, soft: 0.6)
        let frog = move(sits) * turnY(0.15) * turnZ(swingFrog * (0.35 + 0.18 * swing(now.time, 1.5, 0.25) * calm)) * turnX(-0.25 * swingFrog) * grow([1.3 * breath, 1.3 * (1 + 0.12 * gulp), 1.3])
        set(.frog, frog)
        set(.pad, move(padSpot + [0, swing(now.time, 4.2) * 0.008 * calm, 0]) * turnY(2.6) * grow(1.15 - 0.08 * dive))
        let lips = frog * V4(0, 0.10, 0.145, 1)
        let mouth: V3 = [lips.x, lips.y, lips.z]
        let out = ease(31.05, 31.4, t) - ease(36.6, 36.95, t)
        let end = mouth + (beak - mouth) * out
        let thick = max(0.001, ease(31.0, 31.2, t) - ease(36.8, 37.0, t))
        set(.tongue, between(mouth, mouth + (beak - mouth) * max(0.001, out)) * grow([1, thick, thick]))
        set(.tongueTip, move(end) * grow(thick))

        var bug = simd_mix(wander, hover, V3(repeating: tease))
        bug = simd_mix(bug, beak + [-0.42, 0.34, 0.1], V3(repeating: dodge * (1 - sit)))
        let crown = frog * V4(0, 0.265, 0.05, 1)
        bug = simd_mix(bug, [crown.x, crown.y, crown.z], V3(repeating: sit))
        set(.firefly, move(bug + V3(0, 0.02, 0) * swing(now.time, 0.7) * (1 - sit) * calm) * turnY(0.4 * swing(now.time, 3)) * grow(1.15))

        // Csobbanás a béka után.
        for k in 0..<10 {
            let f = min(1, max(0, (t - 37.35) / 0.9)), a = Float(k) * 0.628
            let p = pad + [cos(a) * 0.42 * f, -0.15 + 0.55 * sin(.pi * f) - 0.05 * Float(k % 3), sin(a) * 0.25 * f]
            set(.drop, move(f < 1 ? p : simd_mix(p, pad + [0, -0.15, 0], V3(repeating: ease(38.3, 40.5, t)))) * grow(max(0.001, during(t, 37.3, 38.3, soft: 0.2)) * V3(1, 1.8, 1)))
        }

        // Békaszemek: a bogarat követik, ragadás után ijedten tágra nyílnak.
        var frogSees = bug
        frogSees += (beak - frogSees) * during(t, 31.3, 37, soft: 0.6)
        let shock = during(t, 31.4, 37.4, soft: 0.3)
        for s in [Float(-1), 1] {
            let eye = frog * move(s * 0.062, 0.195, 0.068) * grow(0.82 + 0.16 * shock)
            add(Gaze(ball: Part.eye.rawValue, pupil: Part.pupil.rawValue, radius: 0.04)
                .pose(eye, [.zero], target: frogSees + [0, 0, 1.0], blink: blinking(now.time, every: 3.7, delay: 1.3) * (1 - during(t, 29, 37.5)), wide: 1.15 - 0.45 * shock))
        }

        // Lajhár
        let reachT = ease(3, 17.2, t), drop = ease(29, 36, t)
        let stare = during(t, 22.0, 29.5, soft: 2.0)
        let breathe = swing(now.time, 5.5) * 0.012 * calm
        let sway = turnZ(swing(now.time, 8.0) * 0.025 * calm)
        let trunk = move(slothSpot) * sway * grow(1 + breathe)
        set(.slothBody, trunk)
        let neck = slothSpot + [0.20, 0.10, 0.17]
        var sees = bananaSpot
        sees += (V3(-1.9, 1.5, 5) - sees) * stare
        sees += (now.focus - sees) * now.attention * ease(36, 38, t) * (1 - ease(43, 44, t))
        let tilt = turnZ(-0.10 - 0.22 * stare + 0.03 * swing(now.time, 6.5) * calm)
        let face = move(neck) * aim(from: neck, to: sees, limit: 0.45) * tilt * grow(1.12)
        set(.slothHead, face)
        set(.slothFace, face)
        // A lajhár pislogása lassú; a csattanó pislogás 19,4-nél.
        let slow = max(during(t, 19.3, 20.7, soft: 0.55), during(loop(now.time, every: 11, delay: 7), 0, 1.0, soft: 0.45) * (1 - during(t, 16, 23)))
        for s in [Float(-1), 1] {
            let eye = face * move(s * 0.072, 0.016, 0.198) * grow(0.82)
            add(Gaze(ball: Part.eye.rawValue, pupil: Part.pupil.rawValue, radius: 0.04).pose(eye, [.zero], target: sees, blink: slow, wide: 1.1))
            set(.lid, eye * move(0, 0.040 * (1 - slow), 0.002) * grow([1.06, max(0.001, slow) * 1.08, 1.05]))
        }

        func limb(_ from: V3, _ to: V3, bend: V3, hand: V3) {
            let joint = elbow(from, to, bend: bend)
            set(.slothArm, between(from, joint, long: armLength))
            set(.slothArm, between(joint, to, long: armLength) * grow([1, 0.88, 0.88]))
            set(.slothClaw, between(to, to + normalize(hand)))
        }
        let shift = slothSpot
        // Három végtag az ágon.
        limb(shift + [-0.10, 0.07, 0.05], [-2.93, 1.99, -1.42], bend: [-1, 0, 0.4], hand: [0.3, 1, -0.2])
        limb(shift + [-0.20, -0.09, 0.02], [-3.17, 2.02, -1.56], bend: [-1, -0.4, 0.3], hand: [0.5, 1, 0])
        limb(shift + [0.02, -0.08, -0.08], [-2.48, 2.02, -1.56], bend: [0.3, 0, -1], hand: [-0.3, 1, 0])
        // A negyedik a banán felé araszol, aztán a levegőben marad.
        let rest: V3 = [-2.30, 1.28, -1.14], touch = bananaSpot + [-0.15, -0.09, 0.03]
        var hand = simd_mix(rest, touch, V3(repeating: reachT))
        hand = simd_mix(hand, rest, V3(repeating: drop))
        hand.y += swing(now.time, 2.4) * 0.006 * calm
        limb(shift + [0.17, -0.02, 0.14], hand, bend: [0, -1, 0.3], hand: [1, 0.15 + 0.3 * reachT * (1 - drop), 0])

        // Banán: indán lóg, a tukán elviszi; a lenyelés után láthatatlanul visszaér a helyére, és lenő egy új.
        let refill = ease(36, 40, t)
        let hung = bananaSpot + [swing(now.time, 3.3) * 0.008 * calm, 0.02, 0]
        let carried = beak + [0.01, 0.03, 0.02]
        var fruit = hung, size: Float = 1.2, lean = swing(now.time, 3.3) * 0.05 * calm
        let source: V3 = [bananaSpot.x, 3.7, bananaSpot.z]
        if t >= 17.9 && t < 36 {
            let take = ease(17.95, 18.25, t)
            fruit = simd_mix(hung, carried, V3(repeating: take))
            lean = 1.25 * take + 1.3 * swallow
            // A torkába csúszik.
            let gone = ease(21.2, 21.9, t)
            fruit = simd_mix(fruit, beak - normalize(beak - head.place) * 0.22, V3(repeating: ease(20.9, 21.6, t)))
            size = max(0.001, 1.2 * (1 - gone))
            fruit = simd_mix(fruit, source, V3(repeating: ease(23, 30, t)))
            lean *= 1 - ease(23, 30, t)
        } else if t >= 36 {
            fruit = simd_mix(source, hung, V3(repeating: refill))
            size = max(0.001, 1.2 * ease(36, 37.2, t))
        }
        set(.banana, move(fruit) * turnZ(lean) * grow(size))
        // Az inda üresen visszalendül, majd felhúzódik.
        let free = ease(17.95, 18.3, t) * (1 - ease(36, 40, t))
        var low = simd_mix(fruit, hung + [0.10 * sin(max(0, t - 18.2) * 3.5) * exp(-max(0, t - 18.2) * 0.5) * calm, 0.45, 0], V3(repeating: free))
        if t >= 36 { low = simd_mix(low, fruit, V3(repeating: ease(36, 37, t))) }
        // Közel függőleges: a `between` itt átpördülne, ezért a lefelé álló irányból forgat.
        let knot: V3 = [bananaSpot.x + 0.02, 3.6, bananaSpot.z]
        set(.bananaString, move(knot) * reach(low - knot) * turnZ(-.pi / 2) * grow([max(0.001, length(low - knot)), 1, 1]))
    }

    /// 31 mp: farönk; 6-nál kinyílik a szeme, 8-ra a szája, 9–19 a kismadár fogat mos, 19-től a krokodil orra viszket, 21,5-nél tüsszent (buborékok), a madár előtte felröppen.
    private static func crocScene(_ now: LandMoment, _ calm: Float, _ put: (Part, simd_float4x4, V4) -> Void, _ add: ([SolidInstance]) -> Void) {
        func set(_ part: Part, _ model: simd_float4x4) { put(part, model, [1, 1, 1, 0]) }
        let t = loop(now.time, every: 31, delay: -5)
        let itch = during(t, 19, 21.6, soft: 0.8), sneeze = during(t, 21.4, 22.6, soft: 0.2)
        let bob = swing(now.time, 3.8) * 0.012 * calm
        let base = move(crocSpot + [0, bob, 0]) * turnY(-0.22) * turnZ(0.05 * itch - 0.04 * sneeze) * grow(1.25)
        set(.crocBody, base)
        let open = 0.82 * ease(7.4, 9.2, t) * (1 - ease(21.4, 21.65, t)) + 0.28 * during(t, 21.9, 24.5, soft: 0.9)
        let joint = base * move(hinge)
        let upper = joint * turnZ(0.74 * open + 0.02 + 0.14 * itch * max(0, swing(now.time, 0.55)) * calm)
        let lower = joint * turnZ(-0.05 * open)
        set(.crocUpper, upper)
        set(.crocLower, lower)
        let awake = ease(5.8, 6.3, t) * (1 - ease(26, 27, t))
        var sees = simd_mix(crocSpot + [1.6, 0.8, 2.5], crocSpot + [0.9, 0.45, 0.6], V3(repeating: during(t, 9, 19)))
        sees += (now.focus - sees) * now.attention * (1 - during(t, 8, 23, soft: 1))
        for s in [Float(-1), 1] {
            let eye = base * move(0.39, 0.285, s * 0.095) * turnY(0.25) * grow(1.3)
            let squint = max(max(1 - awake, blinking(now.time, every: 4.7)), itch * 0.75)
            add(Gaze(ball: Part.eye.rawValue, pupil: Part.pupil.rawValue, radius: 0.04).pose(eye, [.zero], target: sees, blink: squint))
        }
        // Kismadár: a szájban súrol, tüsszentés előtt felszáll, a végén az orrán pihen.
        let into = lower * V4(0.54, 0.005, 0.02, 1), nose = upper * V4(0.53, 0.095, 0, 1)
        let inside: V3 = [into.x, into.y, into.z], top: V3 = [nose.x, nose.y, nose.z]
        let scrub = during(t, 10, 19.5, soft: 0.6)
        var spot = top
        if t >= 8.6 && t < 10 { spot = arc(top, inside, ease(8.6, 10, t), lift: 0.3) }
        else if t >= 10 && t < 20.4 { spot = inside + [swing(now.time, 0.55) * 0.02 * scrub * calm, 0, 0] }
        else if t >= 20.4 {
            let up = crocSpot + [1.45, 0.62, 0.2]
            spot = t < 23.5 ? arc(inside, up, ease(20.4, 21.3, t), lift: 0.15) : arc(up, top, ease(23.5, 26, t), lift: 0.25)
        }
        let air = max(during(t, 8.6, 10.1, soft: 0.2), during(t, 20.4, 26, soft: 0.3))
        spot.y += air * 0.04 * swing(now.time, 0.45) * calm
        let small = move(spot) * turnY(-0.35) * turnZ(swing(now.time, 0.55) * 0.14 * scrub * calm - 0.15 * air) * grow(1.3)
        set(.bird, small)
        set(.brush, small * move(-0.035, 0.085 + 0.012 * scrub, 0.062) * turnZ(0.25 + swing(now.time, 0.55, 0.25) * 0.28 * scrub * calm))
        // Hab a fogakon, tüsszentéskor buborékfelhő.
        let mouth = lower * V4(0.36, 0.05, 0.05, 1)
        let foam: V3 = [mouth.x, mouth.y, mouth.z]
        for k in 0..<12 {
            let rise = loop(now.time, every: 1.6 + Double(k % 3) * 0.2, delay: Double(k) * 0.19) / Float(1.6 + Double(k % 3) * 0.2)
            let cling = foam + [(Float(k % 4) - 1.5) * 0.065, Float(k % 3) * 0.028 + 0.012 * swing(now.time, 1.1, Double(k) * 0.13) * calm, 0.02 * Float(k % 2)]
            let burst = ease(21.45, 22.6, t), a = Float(k) * 2.4
            let far = top + [0.15 + burst * (0.55 + 0.25 * cos(a)), burst * (0.25 + 0.3 * sin(a)) + 0.05 * rise, 0.2 * sin(a * 1.7)]
            let fly = ease(21.4, 21.9, t) * (1 - ease(25, 29, t))
            let grown = max(during(t, 11.5, 21.5, soft: 0.8) * (0.55 + 0.45 * ease(12, 17, t)), during(t, 21.4, 24.5, soft: 0.5) * 1.5)
            set(.bubble, move(simd_mix(cling, far, V3(repeating: fly))) * grow(max(0.001, grown * (0.8 + Float(k % 4) * 0.2))))
        }
    }

    /// 27 mp: 3-nál felbukkan, az orrán a gumikacsával; 8–14 szökőkút, a kacsa a tetején táncol; 14-nél leesik a sapkára; 16–21 a víziló felnéz rá; 22-től lemerül, a kacsa ott marad a vízen.
    private static func hippoScene(_ now: LandMoment, _ calm: Float, _ put: (Part, simd_float4x4, V4) -> Void, _ add: ([SolidInstance]) -> Void) {
        func set(_ part: Part, _ model: simd_float4x4) { put(part, model, [1, 1, 1, 0]) }
        let t = loop(now.time, every: 27, delay: -1)
        let up = ease(3, 5.4, t) * (1 - ease(22, 24.6, t))
        let spout = during(t, 8, 14.4, soft: 0.7)
        let base = move(hippoSpot + [0, -0.62 + 0.66 * up + swing(now.time, 3.1) * 0.012 * calm, 0]) * turnY(-0.22) * turnX(-0.10 * spout) * grow(1.55)
        set(.hippo, base)
        let crown = base * move(0, 0.47, -0.08)
        set(.cap, crown * turnX(-0.08))
        for s in [Float(-1), 1] {
            let flick = swing(now.time, 0.35) * during(loop(now.time, every: 6.5, delay: Double(s)), 0, 0.8, soft: 0.2) * 0.5 * calm
            set(.ear, base * move(s * 0.225, 0.42, -0.02) * turnZ(-s * 0.55 + flick))
        }
        let nose = base * V4(0, 0.34, 0.36, 1)
        let nozzle: V3 = [nose.x, nose.y, nose.z]
        // Cseppek zárt pályán: felfelé, szétnyílva le, a víz alatt vissza.
        for k in 0..<44 {
            let f = loop(now.time, every: 1.2, delay: Double(k) * 0.0271) / 1.2, a = Float(k) * 2.399
            let out: Float = 0.10 + Float(k % 5) * 0.05
            let low = hippoSpot + [0, -0.35, 0.36]
            var p: V3
            if f < 0.78 {
                let g = f / 0.78
                p = nozzle + [cos(a) * out * g, 1.05 * 4 * g * (1 - g) * (0.55 + 0.45 * calm) - 0.6 * g * g * g, sin(a) * out * g]
            } else {
                let g = (f - 0.78) / 0.22, end = nozzle + [cos(a) * out, -0.6, sin(a) * out]
                p = arc(end, nozzle, g, lift: -0.3)
            }
            set(.drop, move(simd_mix(low, p, V3(repeating: spout))) * grow(max(0.001, spout) * V3(0.8, 1.5, 0.8)))
        }
        // Kacsa: az orron ül, a sugár felkapja, a sapkára pottyan.
        let float = hippoSpot + [-0.12, -0.03 + swing(now.time, 2.7) * 0.012 * calm, 0.52]
        let snoutSeat = base * V4(0, 0.37, 0.30, 1), headSeat = crown * V4(0, 0.148, 0, 1)
        let seat: V3 = [snoutSeat.x, snoutSeat.y, snoutSeat.z], hat: V3 = [headSeat.x, headSeat.y, headSeat.z]
        let jet = nozzle + [swing(now.time, 1.3) * 0.05 * calm, 0.92 * (0.6 + 0.4 * calm) + swing(now.time, 0.9) * 0.05 * calm, 0]
        var duck = float, spin: Float = 0
        if t < 8 {
            duck = simd_mix(float, seat, V3(repeating: ease(3.6, 4.8, t)))
        } else if t < 14 {
            let k = ease(8.3, 9.8, t)
            duck = simd_mix(seat, jet, V3(repeating: k))
            spin = 4 * .pi * ease(9, 13.6, t)
        } else if t < 22 {
            let k = min(1, (t - 14) / 0.9)
            duck = arc(jet, hat, k, lift: 0.12)
        } else {
            // A víziló lemerül alóla, a kacsa a vízre ül, és visszaúszik.
            var y = max(hat.y, float.y)
            if t >= 24.6 { y = float.y }
            let k = ease(22.4, 26, t)
            duck = [hat.x + (float.x - hat.x) * k, t < 24.6 ? y + (float.y - y) * ease(23.6, 24.6, t) : y, hat.z + (float.z - hat.z) * k]
        }
        // A vízoszlop az orrtól a kacsáig ér.
        let column = max(0.001, (duck.y - nozzle.y) * ease(8.2, 9.4, t) * (1 - ease(13.5, 14.2, t)))
        set(.jet, move(nozzle) * grow([max(0.001, spout), column, max(0.001, spout)]))
        let proud = during(t, 14.9, 22.5, soft: 0.6)
        set(.duck, move(duck) * turnY(.pi + 0.7 + spin + 0.5 * swing(now.time, 4.1) * proud * calm) * turnZ(swing(now.time, 1.2) * 0.12 * spout * calm) * grow(1.3))
        var sees = hippoSpot + [-1.2, 0.8, 3]
        sees += (now.focus - sees) * now.attention
        sees += (duck + [0, 0.1, 0] - sees) * during(t, 8.4, 21.5, soft: 0.8)
        for s in [Float(-1), 1] {
            let eye = base * move(s * 0.12, 0.45, 0.155) * grow(1.35)
            add(Gaze(ball: Part.eye.rawValue, pupil: Part.pupil.rawValue, radius: 0.04)
                .pose(eye, [.zero], target: sees, blink: max(blinking(now.time, every: 4.1, delay: 2), during(t, 18.5, 19.6, soft: 0.35))))
        }
    }

    private static func flyers(_ now: LandMoment, _ calm: Float, _ put: (Part, simd_float4x4, V4) -> Void) {
        func set(_ part: Part, _ model: simd_float4x4) { put(part, model, [1, 1, 1, 0]) }
        let flights: [(V3, Float)] = [([-1.6, 2.5, -4.0], 0.9), ([2.0, 2.3, -5.0], 0.9), ([-3.6, 0.9, -1.6], 0.9), ([1.2, 1.1, -6.0], 1.1)]
        for (k, (center, size)) in flights.enumerated() {
            let period = 17 + Double(k) * 3, a = loop(now.time, every: period) / Float(period) * 2 * .pi
            let p = center + V3(cos(a) * 0.8, sin(a * 3) * 0.22, sin(a * 2) * 0.35) * (0.4 + 0.6 * calm)
            let base = move(p) * turnY(-a) * turnX(-0.5) * grow(size * 1.15)
            set(.butterfly, base)
            let flap = swing(now.time, 0.55, Double(k) * 0.3) * 0.8 * calm + 0.25
            for s in [Float(-1), 1] { set(.butterflyWing, base * turnY(s < 0 ? .pi : 0) * turnZ(flap)) }
        }
        for k in 0..<7 {
            let shift = Double(k) * 0.143
            let p: V3 = [-4.2 + Float(k) * 1.4 + swing(now.time, 7 + Double(k), shift) * 0.35 * calm,
                         0.45 + Float(k % 3) * 0.35 + swing(now.time, 4.3, shift) * 0.18 * calm, -7.0 - Float(k % 2) * 1.4]
            set(.firefly, move(p) * grow(0.9))
        }
    }
}
