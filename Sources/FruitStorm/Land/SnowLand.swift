import BeatCore
import simd
import SolidKit

/// Havas hegyvidék alkonyi fényben. A pingvinek sorban hason csúsznak a jégre, az utolsó pörögve érkezik és tekegolyóként szétszórja őket, azok jégkockában állnak fel.
/// A jegesmedve a léken bakancsokat horgász, végül a hal húzza be a botot. A róka fejest ugrik a hóba. Az alvó hókupac tüsszent: mormota van alatta.
enum SnowLand: Land {
    static func look(_ mood: Float) -> LandLook {
        let window = LandLook.Light(place: cabinSpot + [0.2, 0.7, 1.5], color: [3.2, 1.5, 0.5], reach: 5)
        let lamp = LandLook.Light(place: lanternSpot + [0, 0.34, 0.12], color: [0.55, 0.30, 0.10], reach: 2.2)
        let calm = LandLook(sun: [-0.72, 0.36, 0.55], sunColor: [1.0, 0.66, 0.50], strength: 0.92, disc: 0, zenith: [0.035, 0.075, 0.26], horizon: [0.60, 0.30, 0.40],
                            clouds: 0.28, cloudColor: [0.62, 0.36, 0.52], cloudSpeed: 0.008, stars: 0.35, aurora: 1.0, fog: [0.30, 0.27, 0.46], fogDensity: 0.0036,
                            blur: 1.1, wind: 0.035, lights: [window, lamp])
        let storm = LandLook(sun: [-0.72, 0.36, 0.55], sunColor: [0.74, 0.68, 0.82], strength: 0.68, disc: 0, zenith: [0.035, 0.050, 0.14], horizon: [0.24, 0.23, 0.36],
                             clouds: 0.92, cloudColor: [0.25, 0.25, 0.38], cloudSpeed: 0.008, stars: 0.05, aurora: 0.45, fog: [0.22, 0.24, 0.36], fogDensity: 0.009,
                             blur: 1.3, wind: 0.035, lights: [window, lamp])
        return .mix(calm, storm, mood)
    }

    private enum Part: Int, CaseIterable {
        case land, fir, firSmall, tuft, flake, puff
        case penguin, penguinHead, flipper, eye, pupil, ice, shard
        case bear, bearTrim, bearHead, bearFace, muffs, arm, bearEye, bearPupil, rod, line, boot, fish
        case fox, foxHead, foxFace, foxEar, foxTail, foxLeg, foxEye, foxPupil, snowball, pile, mouse
        case heap, marmot, marmotPaw, marmotNose, bubble, chunk
    }

    // MARK: Helyek

    private static let cabinSpot: V3 = [-6.1, 0.05, -13.5]
    private static let bearSpot: V3 = [2.55, 0, -1.55], hole: V3 = [1.72, 0, -0.95], lanternSpot: V3 = [2.95, 0, -0.35]
    private static let foxSpot: V3 = [-1.85, 0, -1.0], pileSpot: V3 = [-2.62, 0, -1.02]
    private static let heapSpot: V3 = [-3.85, 0, -3.1]

    // MARK: Hálók

    static func parts() -> [SolidPart] {
        Part.allCases.map { part in
            switch part {
            case .land: SolidPart(mesh: scenery())
            case .fir: SolidPart(mesh: fir(height: 2.6, seed: 2, detail: 22), sway: 0.05)
            case .firSmall: SolidPart(mesh: fir(height: 1.9, seed: 7, detail: 16))
            case .tuft: SolidPart(mesh: .tuft(height: 0.30, blades: 20, color: 0xB89A62, seed: 4), sway: 1.0)
            case .flake: SolidPart(mesh: ball(0.010, Paint(0xF4F8FF, rough: 0.9, glow: 0.35), rows: 5, columns: 7))
            case .puff: SolidPart(mesh: puff())
            case .penguin: SolidPart(mesh: penguin())
            case .penguinHead: SolidPart(mesh: penguinHead())
            case .flipper: SolidPart(mesh: flipper())
            case .eye: SolidPart(mesh: Gaze.ballMesh(0.036))
            case .pupil: SolidPart(mesh: pupil(0.040))
            case .ice: SolidPart(mesh: iceCube())
            case .shard: SolidPart(mesh: shard())
            case .bear: SolidPart(mesh: bear(), fur: 0.020)
            case .bearTrim: SolidPart(mesh: bearTrim())
            case .bearHead: SolidPart(mesh: bearHead(), fur: 0.016)
            case .bearFace: SolidPart(mesh: bearFace())
            case .muffs: SolidPart(mesh: muffs())
            case .arm: SolidPart(mesh: arm(), fur: 0.018)
            case .bearEye: SolidPart(mesh: Gaze.ballMesh(0.040))
            case .bearPupil: SolidPart(mesh: pupil(0.044))
            case .rod: SolidPart(mesh: fishingRod())
            case .line: SolidPart(mesh: line())
            case .boot: SolidPart(mesh: boot())
            case .fish: SolidPart(mesh: fish())
            case .fox: SolidPart(mesh: fox(), fur: 0.016)
            case .foxHead: SolidPart(mesh: foxHead(), fur: 0.011)
            case .foxFace: SolidPart(mesh: foxFace())
            case .foxEar: SolidPart(mesh: foxEar())
            case .foxTail: SolidPart(mesh: foxTail(), fur: 0.030)
            case .foxLeg: SolidPart(mesh: foxLeg())
            case .foxEye: SolidPart(mesh: Gaze.ballMesh(0.032, Paint(0xFFE9A8, rough: 0.08)))
            case .foxPupil: SolidPart(mesh: pupil(0.035))
            case .snowball: SolidPart(mesh: snowball())
            case .pile: SolidPart(mesh: pile())
            case .mouse: SolidPart(mesh: mouse())
            case .heap: SolidPart(mesh: heap())
            case .marmot: SolidPart(mesh: marmot())
            case .marmotPaw: SolidPart(mesh: marmotPaw())
            case .marmotNose: SolidPart(mesh: sleepyFace())
            case .bubble: SolidPart(mesh: ball(0.05, Paint(0xBFE4FF, rough: 0.06, metal: 0.5, glow: 0.12)))
            case .chunk: SolidPart(mesh: chunk())
            }
        }
    }

    private static let snow = Paint(0xD3DEF0, rough: 0.8, pattern: .snow)
    private static let white = Paint(0xF4F1EA, rough: 0.8), black = Paint(0x1C2233, rough: 0.55), orange = Paint(0xFF9A1F, rough: 0.4)
    private static let bearFur = Paint(0xF3EAD6, rough: 0.9), red = Paint(0xD9342E, rough: 0.9, pattern: .weave), teal = Paint(0x1E9C93, rough: 0.9, pattern: .weave)
    private static let foxFur = Paint(0xE2671C, rough: 0.85), foxWhite = Paint(0xFBF1E2, rough: 0.85), dark = Paint(0x3A2018, rough: 0.7)

    private static func ball(_ r: Float, _ paint: Paint, rows: Int = 14, columns: Int = 20) -> SolidMesh {
        var m = SolidMesh()
        m.ball(.zero, V3(repeating: r), paint, rows: rows, columns: columns)
        return m
    }

    /// A közös pupilla ritkább hálóval: sok van belőle, és apró.
    private static func pupil(_ radius: Float) -> SolidMesh {
        var m = SolidMesh()
        m.ball(.zero, [radius * 0.55, radius * 0.55, radius * 0.28], Paint(0x07070A, rough: 0.05), rows: 10, columns: 16)
        m.ball([-radius * 0.18, radius * 0.20, radius * 0.24], [radius * 0.13, radius * 0.13, radius * 0.13], Paint(0xFFFFFF, rough: 0.2, glow: 0.5), rows: 6, columns: 8)
        return m
    }

    // MARK: Táj

    /// A tó partja: z, ahonnan hátrafelé jég van. A medve előtt előrenyúlik.
    private static func shore(_ x: Float) -> Float {
        let bay = exp(-pow((x - 2.1) / 1.25, 2))
        return -3.3 + 2.8 * bay + (bumps(x * 0.9, 3) - 0.5) * 0.5
    }

    private static func height(_ x: Float, _ z: Float) -> Float {
        let lake = ease(0, 0.7, shore(x) - z) * ease(0, 2.5, z + 17 + (bumps(x * 0.3, 9) - 0.5) * 3)
        // A széleken buckák, a játékosok alatt sík.
        let side = ease(3.0, 5.5, abs(x)) * (0.15 + 0.55 * bumps(x * 0.55, z * 0.55)) * (1 - ease(-3.0, -5, z) * (1 - ease(9, 13, abs(x))))
        let far = ease(-16, -22, z) * (0.5 * bumps(x * 0.14, z * 0.14) + 0.06 * max(0, -z - 24))
        let ripple = (bumps(x * 2.1, z * 2.1) - 0.5) * 0.035 * ease(-0.2, -1.2, z)
        return (side + ripple) * (1 - lake) + far - 0.14 * lake
    }

    private static let peaks: [(x: Float, z: Float, r: Float, h: Float)] = [
        (-36, -88, 24, 21), (-62, -105, 30, 20), (-15, -112, 22, 14), (6, -122, 26, 17), (20, -92, 17, 11), (36, -86, 22, 22), (58, -104, 28, 19), (-80, -92, 30, 16),
        (84, -95, 30, 17), (-3, -84, 15, 7.5),
    ]

    private static func mountain(_ x: Float, _ z: Float) -> Float {
        var top: Float = -1
        for (i, p) in peaks.enumerated() {
            let dx = x - p.x, dz = (z - p.z) * 1.5, angle = atan2(dz, dx)
            // Gerincek: a sugár irányonként más.
            let ridge = 1 + 0.22 * sin(angle * 5 + Float(i)) + 0.12 * sin(angle * 11 + Float(i) * 2)
            let v = max(0, 1 - (dx * dx + dz * dz).squareRoot() / p.r * ridge)
            top = max(top, p.h * pow(v, 1.15))
        }
        let rough = (bumps(x * 0.22, z * 0.22) - 0.5) * 3.2 + (bumps(x * 0.65, z * 0.65) - 0.5) * 1.3
        return top + rough * ease(0, 4, top) - 0.5
    }

    private static func scenery() -> SolidMesh {
        var m = SolidMesh()
        m.terrain(x: -55...55, near: 4.5, far: -56, rows: 100, columns: 160, { x, z in
            // Szélfútta, kékesebb foltok.
            var paint = snow
            paint.color = simd_mix(paint.color, Paint.linear(0x9DB4DA), V3(repeating: ease(0.45, 0.8, bumps(x * 0.9, z * 1.6))))
            return paint
        }, height: height)
        // Jég: sötét, tükrös, a távoli hegyek hosszú csíkjaival.
        m.terrain(x: -24...24, near: -0.2, far: -19, rows: 80, columns: 100, { x, z in
            let streak = bumps(x * 1.3, z * 0.12), band = bumps(x * 0.35 + 4, z * 0.9)
            var paint = Paint(0x5C86B8, rough: 0.07, metal: 0.35)
            paint.color = simd_mix(Paint.linear(0x3D5F96), Paint.linear(0x9FC0DC), V3(repeating: ease(0.3, 0.8, streak)))
            paint.color = simd_mix(paint.color, Paint.linear(0xC79AB8), V3(repeating: 0.5 * ease(0.6, 0.85, band)))
            return paint
        }, height: { x, z in z > shore(x) - 0.25 ? -0.08 : 0.004 })
        // Karcolások, repedések a jégen.
        var random = SplitMix64(seed: 11)
        for _ in 0..<70 {
            let x = Float.random(in: -9...9, using: &random), z = Float.random(in: -14 ... -3.8, using: &random), a = Float.random(in: -0.35...0.35, using: &random)
            let long = Float.random(in: 0.2...0.9, using: &random)
            m.tube([[x, 0.001, z], [x + long * cos(a), 0.001, z + long * sin(a) * 0.5]], [0.006, 0.002], Paint(0xBDD6EC, rough: 0.2), sides: 4, smooth: 1)
        }
        mountains(&m)
        forest(&m)
        cabin(&m)
        fishingSpot(&m)
        // Hófedte sziklák a széleken és a parton.
        let rock = Paint(0x4F4A5E, rough: 0.9, pattern: .rock)
        for (x, z, s, seed) in [(Float(-4.2), Float(-1.1), Float(0.5), Float(2)), (4.7, -2.1, 0.65, 5), (-5.6, -3.3, 0.8, 8), (5.0, -4.2, 0.9, 3), (3.2, 0.3, 0.22, 6),
                                (-3.15, 0.55, 0.2, 9), (-6.5, -4.5, 1.1, 4), (7.8, -10, 1.3, 7), (-9, -15.5, 1.5, 1)] {
            let base = max(0, height(x, z))
            m.boulder([x, base + s * 0.15, z], [s, s * 0.6, s * 0.7], rock, seed: seed)
            m.boulder([x, base + s * 0.52, z + 0.02], [s * 0.82, s * 0.28, s * 0.62], snow, seed: seed + 1)
        }
        // Puha hóbuckák az előtér szélein.
        for (x, z, s) in [(Float(-3.0), Float(0.9), Float(0.3)), (-3.45, -0.2, 0.42), (3.05, 0.95, 0.34), (3.55, -0.1, 0.45), (-4.6, -2.0, 0.34), (3.35, -2.6, 0.4)] {
            m.blob([.ball([x, -0.04, z], s * 0.55, stretch: [1.8, 0.6, 1.2], snow), .ball([x + s * 0.55, -0.05, z + 0.05], s * 0.38, stretch: [1.5, 0.7, 1], snow)],
                   blend: 0.12, cell: 0.035)
        }
        // Apró rögök az előtérben, hogy a hó ne legyen sima folt.
        var litter = SplitMix64(seed: 5)
        for _ in 0..<60 {
            let x = Float.random(in: -3.4...3.4, using: &litter), z = Float.random(in: -0.1...1.5, using: &litter), r = Float.random(in: 0.012...0.045, using: &litter)
            m.ball([x, 0, z], [r * 1.6, r * 0.55, r], snow, rows: 6, columns: 10)
        }
        // Jégcsapos, korhadt törzs a tó szélén.
        let bark = Paint(0x5A4436, rough: 0.9, pattern: .bark)
        m.tube([[-5.4, 0.15, -3.9], [-4.3, 0.28, -4.3], [-3.0, 0.2, -4.5]], [0.16, 0.13, 0.08], bark)
        m.tube([[-5.35, 0.29, -3.9], [-4.3, 0.41, -4.3], [-3.1, 0.29, -4.5]], [0.08, 0.075, 0.04], snow)
        return m
    }

    private static func mountains(_ m: inout SolidMesh) {
        m.terrain(x: -125...125, near: -55, far: -145, rows: 105, columns: 200, { x, z in
            let h = mountain(x, z), e: Float = 0.6
            let steep = abs(mountain(x + e, z) - mountain(x - e, z)) / (2 * e)
            // Fent hó, a meredek oldalakon kibúvó szikla.
            let streak = bumps(x * 0.9 + z * 0.3, h * 0.25) + 0.5 * bumps(x * 0.25, z * 0.25)
            let bare = ease(0.75, 1.25, steep * 0.75 + streak * 0.7 - ease(9, 20, h) * 0.45)
            var paint = Paint(0xCBD6EE, rough: 0.9, pattern: .snow)
            paint.color = simd_mix(paint.color, Paint.linear(0x45416A), V3(repeating: bare))
            return paint
        }, height: mountain)
    }

    private static func forest(_ m: inout SolidMesh) {
        let shapes = [fir(height: 2.4, seed: 3, detail: 10, rows: 3), fir(height: 3.3, seed: 5, detail: 10, rows: 3), fir(height: 1.7, seed: 9, detail: 9, rows: 3)]
        var random = SplitMix64(seed: 21)
        for k in 0..<140 {
            let x = Float.random(in: -38...38, using: &random), z = Float.random(in: -36 ... -18, using: &random), s = Float.random(in: 0.7...1.25, using: &random)
            // Középen ritkásabb és alacsonyabb, hogy a gyümölcsök mögött nyugodt maradjon.
            let middle = 1 - ease(5, 14, abs(x))
            if middle > 0.5 && k % 3 == 0 { continue }
            m.add(shapes[k % 3], at: move(x, height(x, z) - 0.15, z) * turnY(Float(k)) * grow(s * (1 - 0.35 * middle)))
        }
    }

    private static func cabin(_ m: inout SolidMesh) {
        let c = cabinSpot, log = Paint(0x8A5432, rough: 0.85, pattern: .bark), end = Paint(0xC79060, rough: 0.8, pattern: .wood)
        for k in 0..<8 {
            let y = 0.11 + Float(k) * 0.19
            m.rod(c + [-1.25, y, 0.75], c + [1.25, y, 0.75], 0.11, log)
            for x in [Float(-1.14), 1.14] {
                m.rod(c + [x, y + 0.08, 0.95], c + [x, y + 0.08, -0.7], 0.105, log)
                m.ball(c + [x, y + 0.08, 1.02], [0.085, 0.085, 0.03], end, rows: 8, columns: 10)
            }
        }
        m.box(c + [0, 0.75, -0.05], [2.2, 1.5, 1.5], log)
        // Oromfal és havas nyeregtető.
        m.slab([c.xy + [-1.2, 1.55], c.xy + [1.2, 1.55], c.xy + [0, 2.35]], z: c.z + 0.72, depth: 0.1, Paint(0x74452A, rough: 0.85, pattern: .planks, scale: 0.16))
        for s in [Float(-1), 1] {
            let slope = move(c + [s * 0.72, 2.03, 0.05]) * turnZ(-s * 0.60)
            var roof = SolidMesh()
            roof.box(.zero, [1.85, 0.11, 2.0], Paint(0x4A2C22, rough: 0.8, pattern: .wood), round: 0.02)
            roof.box([0, 0.14, 0], [1.9, 0.20, 2.05], snow, round: 0.095)
            m.add(roof, at: slope)
        }
        let stone = Paint(0x77687A, rough: 0.95, pattern: .brick)
        m.box(c + [0.7, 2.25, -0.3], [0.32, 0.9, 0.32], stone, round: 0.02)
        m.box(c + [0.7, 2.74, -0.3], [0.42, 0.10, 0.42], snow, round: 0.045)
        let glass = Paint(0xFFB84A, rough: 0.3, glow: 3.2), frame = Paint(0x3A2418, rough: 0.8, pattern: .wood)
        for x in [Float(-0.68), 0.68] {
            m.box(c + [x, 0.85, 0.87], [0.5, 0.5, 0.02], glass, round: 0.005)
            m.box(c + [x, 0.85, 0.885], [0.05, 0.54, 0.03], frame)
            m.box(c + [x, 0.85, 0.885], [0.54, 0.05, 0.03], frame)
            m.box(c + [x, 0.57, 0.91], [0.62, 0.08, 0.12], snow, round: 0.035)
        }
        m.ball(c + [0, 1.88, 0.79], [0.15, 0.15, 0.02], glass)
        m.ring(c + [0, 1.88, 0.80], normal: [0, 0, 1], radius: 0.16, thickness: 0.025, frame)
        m.box(c + [0, 0.55, 0.87], [0.5, 1.05, 0.05], Paint(0x2F6B58, rough: 0.6, pattern: .wood), round: 0.02)
        m.ball(c + [0.16, 0.55, 0.91], 0.03, Paint(0xE8B84A, rough: 0.3, metal: 1))
        // Farakás.
        for (i, n) in [3, 2, 1].enumerated() {
            for k in 0..<n {
                let p = c + [1.6 + Float(k) * 0.24 + Float(i) * 0.12, 0.11 + Float(i) * 0.2, 0.5]
                m.rod(p + [0, 0, -0.35], p + [0, 0, 0.3], 0.10, log)
                m.ball(p + [0, 0, 0.4], [0.075, 0.075, 0.02], end, rows: 8, columns: 10)
            }
        }
    }

    /// Lék jégperemmel, a kifogott holmik helye, viharlámpa.
    private static func fishingSpot(_ m: inout SolidMesh) {
        m.ball(hole + [0, 0.006, 0], [0.30, 0.006, 0.21], Paint(0x061A34, rough: 0.05, metal: 0.4))
        for k in 0..<18 {
            let a = Float(k) / 18 * 2 * .pi
            m.ball(hole + [0.33 * cos(a), 0.008, 0.235 * sin(a)], [0.06 + 0.015 * sin(Float(k) * 3), 0.032, 0.05], Paint(0xC4E2F6, rough: 0.15), rows: 8, columns: 10)
        }
        let p = lanternSpot, iron = Paint(0x26323C, rough: 0.4, metal: 0.8)
        m.cylinder(p, radius: 0.085, height: 0.05, iron)
        m.cylinder(p + [0, 0.05, 0], radius: 0.06, height: 0.14, Paint(0xFFC260, rough: 0.2, glow: 3.0))
        for k in 0..<4 {
            let a = Float(k) * .pi / 2 + 0.6
            m.rod(p + [0.07 * cos(a), 0.05, 0.07 * sin(a)], p + [0.07 * cos(a), 0.19, 0.07 * sin(a)], 0.006, iron)
        }
        m.lathe(p + [0, 0.19, 0], [[0.09, 0], [0.03, 0.06], [0, 0.065]], iron, columns: 18)
        m.ring(p + [0, 0.28, 0], normal: [0, 0, 1], radius: 0.045, thickness: 0.006, iron)
    }

    /// Lucfenyő: cakkos szintek, mindegyiken hósapka.
    private static func fir(height: Float, seed: Float, detail: Int, rows: Int = 4) -> SolidMesh {
        var m = SolidMesh()
        m.cylinder([0, 0, 0], radius: height * 0.04, height: height * 0.22, Paint(0x4A3328, rough: 0.9, pattern: .bark))
        let tiers = 6, green = Paint(0x1F4E46, rough: 0.9, pattern: .leaf)
        for k in 0..<tiers {
            let f = Float(k) / Float(tiers - 1), low = height * (0.14 + 0.64 * f), tall = height * (0.27 - 0.07 * f), wide = height * (0.30 - 0.22 * f)
            func layer(_ paint: Paint, _ reach: Float, _ lift: Float, _ jag: Float) {
                m.surface(rows, detail * 2, paint) { s, t in
                    let a = t * 2 * .pi, teeth = 1 + jag * s * (sin(a * Float(detail) / 2 + seed + Float(k) * 2) + 0.4 * sin(a * 5 + seed * 3 + Float(k)))
                    let r = wide * reach * s * teeth, y = low + tall * (1 - s) - tall * 0.12 * s * s * teeth + lift
                    return ([r * cos(a), y, r * sin(a)], normalize([cos(a) * tall, wide, sin(a) * tall]))
                }
            }
            layer(green, 1, 0, 0.17)
            layer(snow, 0.66, height * 0.022, 0.20)
        }
        return m
    }

    // MARK: Pingvin

    private static func puff() -> SolidMesh {
        var m = SolidMesh()
        let smoke = Paint(0xB9B4CC, rough: 1, glow: 0.05)
        m.blob([.ball(.zero, 0.16, smoke), .ball([0.11, 0.05, 0], 0.11, smoke), .ball([-0.10, 0.04, 0.03], 0.10, smoke)], blend: 0.06, cell: 0.035)
        return m
    }

    /// Talpon áll az origóban, +z felé néz; 0,8 m magas.
    private static func penguin() -> SolidMesh {
        var m = SolidMesh()
        m.blob([.ball([0, 0.29, 0], 0.21, stretch: [1, 1.25, 0.95], black), .ball([0, 0.50, 0], 0.13, black)], blend: 0.09, cell: 0.026)
        m.blob([.ball([0, 0.27, 0.075], 0.165, stretch: [0.95, 1.3, 0.9], white), .ball([0, 0.44, 0.09], 0.09, white)], blend: 0.07, cell: 0.020)
        for s in [Float(-1), 1] { m.ball([s * 0.095, 0.025, 0.10], [0.08, 0.028, 0.13], orange, rows: 10, columns: 16) }
        return m
    }

    /// Külön mozog, hogy hason csúszva is előre nézzen; az origó a nyak.
    private static func penguinHead() -> SolidMesh {
        var m = SolidMesh()
        m.ball([0, 0.085, 0.01], [0.155, 0.155, 0.155], black, rows: 14, columns: 22)
        for s in [Float(-1), 1] { m.ball([s * 0.062, 0.105, 0.135], [0.066, 0.072, 0.040], white, rows: 10, columns: 16) }
        m.blob([.limb([0, 0.045, 0.155], [0, 0.030, 0.27], 0.045, 0.010, orange)], blend: 0.02, cell: 0.008)
        m.ball([0, -0.030, 0.125], [0.11, 0.035, 0.07], Paint(0xFFC93C, rough: 0.6), rows: 8, columns: 16)
        return m
    }

    private static func flipper() -> SolidMesh {
        var m = SolidMesh()
        m.blob([.limb(.zero, [0, -0.25, 0], 0.045, 0.028, black)], blend: 0.02, cell: 0.016)
        return m
    }

    /// A jégkocka élei: átlátszó felület nincs, a csillogó váz mutatja a kockát.
    private static func iceCube() -> SolidMesh {
        var m = SolidMesh()
        let glint = Paint(0xD2F4FF, rough: 0.06, metal: 0.3, glow: 0.55), h: Float = 0.29
        let c: [V3] = [[-h, 0, h], [h, 0, h], [h, 0, -h], [-h, 0, -h]]
        for i in 0..<4 {
            let a = c[i], b = c[(i + 1) % 4], up: V3 = [0, 0.84, 0]
            m.rod(a, b, 0.022, glint)
            m.rod(a + up, b + up, 0.022, glint)
            m.rod(a, a + up, 0.022, glint)
        }
        // Fénycsíkok az elülső lapon.
        m.tube([[-0.22, 0.62, h], [-0.12, 0.74, h]], [0.012], glint)
        m.tube([[-0.22, 0.50, h], [-0.04, 0.72, h]], [0.007], glint)
        return m
    }

    private static func shard() -> SolidMesh {
        var m = SolidMesh()
        m.box(.zero, [0.10, 0.07, 0.05], Paint(0xC4EEFF, rough: 0.06, metal: 0.3, glow: 0.4), round: 0.012)
        return m
    }

    // MARK: Jegesmedve

    /// Ülő test az origó fölött, +z felé néz.
    private static func bear() -> SolidMesh {
        var m = SolidMesh()
        var lumps: [SolidMesh.Lump] = [.ball([0, 0.30, -0.06], 0.29, stretch: [1.05, 1, 1], bearFur), .limb([0, 0.36, -0.02], [0, 0.66, 0.02], 0.25, 0.17, bearFur),
                                       .ball([0, 0.22, -0.34], 0.08, bearFur)]
        for s in [Float(-1), 1] {
            lumps.append(.limb([s * 0.19, 0.17, -0.02], [s * 0.28, 0.12, 0.30], 0.15, 0.10, bearFur))
            lumps.append(.ball([s * 0.29, 0.11, 0.38], 0.10, stretch: [1, 1.05, 0.9], bearFur))
        }
        m.blob(lumps, blend: 0.09, cell: 0.037)
        return m
    }

    /// Talppárnák és sál: ezek nem szőrösek.
    private static func bearTrim() -> SolidMesh {
        var m = SolidMesh()
        let pad = Paint(0x5A4A50, rough: 0.6)
        for s in [Float(-1), 1] {
            m.ball([s * 0.295, 0.095, 0.485], [0.052, 0.046, 0.025], pad, rows: 8, columns: 12)
            for k in 0..<3 { m.ball([s * 0.295 + Float(k - 1) * 0.046, 0.167 - abs(Float(k - 1)) * 0.012, 0.472], [0.018, 0.018, 0.016], pad, rows: 6, columns: 8) }
        }
        // Kötött sál lelógó véggel.
        for (y, r, paint) in [(Float(0.655), Float(0.195), red), (0.71, 0.175, white), (0.755, 0.16, red)] { m.ring([0, y, 0.025], radius: r, thickness: 0.038, paint) }
        m.tube([[0.10, 0.69, 0.20], [0.14, 0.56, 0.30], [0.15, 0.40, 0.31]], [0.050, 0.055, 0.055], red)
        m.tube([[0.13, 0.55, 0.335], [0.145, 0.51, 0.345]], [0.045], white)
        for k in 0..<4 { m.rod([0.11 + Float(k) * 0.027, 0.36, 0.33], [0.11 + Float(k) * 0.027, 0.29, 0.34], 0.008, white) }
        return m
    }

    /// Az origó a nyakszirt.
    private static func bearHead() -> SolidMesh {
        var m = SolidMesh()
        m.blob([.ball([0, 0.13, 0], 0.18, stretch: [1.1, 0.98, 1], bearFur), .limb([0, 0.09, 0.09], [0, 0.07, 0.215], 0.105, 0.075, bearFur),
                .ball([-0.145, 0.27, -0.02], 0.06, bearFur), .ball([0.145, 0.27, -0.02], 0.06, bearFur)], blend: 0.05, cell: 0.024)
        return m
    }

    private static func bearFace() -> SolidMesh {
        var m = SolidMesh()
        m.ball([0, 0.105, 0.302], [0.052, 0.036, 0.030], Paint(0x14121A, rough: 0.15))
        m.tube([[0, 0.075, 0.308], [0, 0.038, 0.300]], [0.007], Paint(0x2A1A20, rough: 0.6), sides: 6)
        m.tube([[-0.045, 0.030, 0.282], [0, 0.020, 0.300], [0.045, 0.030, 0.282]], [0.008], Paint(0x2A1A20, rough: 0.6), sides: 6)
        return m
    }

    private static func muffs() -> SolidMesh {
        var m = SolidMesh()
        m.tube([[-0.21, 0.17, 0], [-0.17, 0.315, 0], [0, 0.36, 0], [0.17, 0.315, 0], [0.21, 0.17, 0]], [0.018], Paint(0x2C3448, rough: 0.4, metal: 0.4))
        for s in [Float(-1), 1] {
            m.ball([s * 0.222, 0.15, 0.01], [0.055, 0.092, 0.092], teal)
            m.ball([s * 0.268, 0.15, 0.01], [0.022, 0.05, 0.05], white)
        }
        return m
    }

    /// Lefelé lógó mancs, 0,4 m.
    private static func arm() -> SolidMesh {
        var m = SolidMesh()
        m.blob([.limb(.zero, [0, -0.28, 0], 0.095, 0.07, bearFur), .ball([0, -0.35, 0], 0.082, bearFur)], blend: 0.05, cell: 0.029)
        return m
    }

    /// Az origó a markolat, a hegye +y felé 0,9 m-re.
    private static func fishingRod() -> SolidMesh {
        var m = SolidMesh()
        m.tube([[0, -0.12, 0], [0, 0.10, 0]], [0.030], Paint(0x3C2416, rough: 0.6, pattern: .wood))
        m.tube([[0, 0.08, 0], [0, 0.9, 0]], [0.018, 0.008], Paint(0xC98A3C, rough: 0.35, pattern: .wood), sides: 8)
        m.ring([0, 0.13, 0.04], normal: [1, 0, 0], radius: 0.035, thickness: 0.012, Paint(0x9AA8B8, rough: 0.2, metal: 1))
        m.ball([0, 0.9, 0], 0.016, Paint(0xD9342E, rough: 0.4))
        return m
    }

    /// 1 m hosszú zsinór +y felé; nyújtva a két vége közé kerül.
    private static func line() -> SolidMesh {
        var m = SolidMesh()
        m.tube([.zero, [0, 1, 0]], [0.0055], Paint(0xE8F4FF, rough: 0.2, glow: 0.25), sides: 5, smooth: 1)
        return m
    }

    /// Az origó a bakancs szája fölötti fül, ahol a horog fogja.
    private static func boot() -> SolidMesh {
        var m = SolidMesh()
        let leather = Paint(0x8A4A22, rough: 0.55), sole = Paint(0x26201E, rough: 0.8)
        m.blob([.limb([0, -0.08, 0], [0, -0.22, 0], 0.075, 0.072, leather), .limb([0, -0.23, 0.0], [0.16, -0.245, 0], 0.070, 0.062, leather)], blend: 0.04, cell: 0.012)
        m.tube([[-0.04, -0.305, 0], [0.19, -0.305, 0]], [0.040], sole)
        m.ring([0, -0.07, 0], radius: 0.072, thickness: 0.018, Paint(0xD9A45A, rough: 0.9, pattern: .weave))
        m.ball([0, -0.065, 0], [0.060, 0.012, 0.060], sole)
        for k in 0..<3 { m.rod([0.05, -0.11 - Float(k) * 0.035, -0.035], [0.075, -0.125 - Float(k) * 0.035, 0.06], 0.007, Paint(0xF4E4B8, rough: 0.8)) }
        return m
    }

    /// Az orra +z felé néz, 0,55 m.
    private static func fish() -> SolidMesh {
        var m = SolidMesh()
        let skin = Paint(0xFF8A2A, rough: 0.25, metal: 0.25, pattern: .scales, scale: 0.05), fin = Paint(0xFFC93C, rough: 0.45), lip = Paint(0xE84A55, rough: 0.35)
        m.blob([.ball(.zero, 0.13, stretch: [0.75, 1.05, 1.45], skin), .limb([0, 0, -0.12], [0, 0, -0.24], 0.065, 0.028, skin)], blend: 0.05, cell: 0.012)
        var tail = SolidMesh()
        tail.slab([[0, 0], [-0.15, 0.13], [-0.10, 0], [-0.15, -0.13]], z: 0, depth: 0.02, fin)
        m.add(tail, at: move(0, 0, -0.24) * turnY(-.pi / 2))
        var top = SolidMesh()
        top.slab([[-0.11, 0], [0.09, 0], [-0.09, 0.10]], z: 0, depth: 0.018, fin)
        m.add(top, at: move(0, 0.12, 0) * turnY(-.pi / 2))
        m.ring([0, -0.015, 0.185], normal: [0, 0, 1], radius: 0.032, thickness: 0.015, lip)
        for s in [Float(-1), 1] {
            m.ball([s * 0.080, 0.045, 0.11], 0.045, Paint(0xFFFFFF, rough: 0.1))
            m.ball([s * 0.108, 0.045, 0.133], 0.024, Paint(0x050505, rough: 0.05))
        }
        return m
    }

    // MARK: Róka és egér

    /// Az origó a törzs közepe, +z felé néz.
    private static func fox() -> SolidMesh {
        var m = SolidMesh()
        m.blob([.limb([0, 0, -0.17], [0, 0.015, 0.13], 0.135, 0.125, foxFur), .ball([0, -0.04, 0.15], 0.105, foxWhite), .limb([0, 0.03, 0.15], [0, 0.14, 0.23], 0.085, 0.07, foxFur)],
               blend: 0.06, cell: 0.024)
        return m
    }

    /// Az origó a nyak vége.
    private static func foxHead() -> SolidMesh {
        var m = SolidMesh()
        m.blob([.ball([0, 0.07, 0.02], 0.125, stretch: [1.12, 0.95, 0.95], foxFur), .limb([0, 0.045, 0.10], [0, 0.025, 0.25], 0.062, 0.022, foxFur),
                .ball([-0.085, 0.025, 0.065], 0.062, foxWhite), .ball([0.085, 0.025, 0.065], 0.062, foxWhite), .limb([0, 0.015, 0.11], [0, 0.005, 0.23], 0.048, 0.016, foxWhite)],
               blend: 0.035, cell: 0.017)
        return m
    }

    private static func foxFace() -> SolidMesh {
        var m = SolidMesh()
        m.ball([0, 0.033, 0.274], [0.030, 0.025, 0.022], Paint(0x14121A, rough: 0.15))
        m.tube([[-0.04, -0.018, 0.19], [0, -0.028, 0.225], [0.04, -0.018, 0.19]], [0.006], Paint(0x3A1410, rough: 0.6), sides: 6)
        return m
    }

    private static func foxEar() -> SolidMesh {
        var m = SolidMesh()
        m.blob([.limb(.zero, [0, 0.14, 0], 0.050, 0.006, foxFur)], blend: 0.02, cell: 0.008)
        m.blob([.limb([0, 0.02, 0.033], [0, 0.10, 0.018], 0.024, 0.004, Paint(0x4A2418, rough: 0.8))], blend: 0.01, cell: 0.006)
        return m
    }

    /// A töve az origóban, +y felé nő; a vége fehér.
    private static func foxTail() -> SolidMesh {
        var m = SolidMesh()
        m.blob([.limb(.zero, [0, 0.17, 0], 0.045, 0.095, foxFur), .limb([0, 0.17, 0], [0, 0.34, 0], 0.095, 0.075, foxFur), .limb([0, 0.34, 0], [0, 0.46, 0], 0.075, 0.015, foxWhite)],
               blend: 0.04, cell: 0.021)
        return m
    }

    private static func foxLeg() -> SolidMesh {
        var m = SolidMesh()
        m.blob([.limb(.zero, [0, -0.13, 0], 0.052, 0.033, foxFur), .limb([0, -0.13, 0], [0, -0.23, 0], 0.033, 0.028, dark), .ball([0, -0.235, 0.022], 0.035, dark)],
               blend: 0.02, cell: 0.013)
        return m
    }

    private static func snowball() -> SolidMesh {
        var m = SolidMesh()
        m.boulder(.zero, [0.125, 0.11, 0.125], snow, seed: 4)
        m.boulder([0.02, 0.085, 0], [0.06, 0.055, 0.06], snow, seed: 9)
        return m
    }

    private static func pile() -> SolidMesh {
        var m = SolidMesh()
        m.blob([.ball([0, 0.02, 0], 0.30, stretch: [1.15, 0.95, 1.05], snow), .ball([0.24, -0.02, 0.06], 0.17, snow), .ball([-0.26, -0.03, 0.02], 0.18, snow),
                .ball([-0.05, 0.19, -0.03], 0.17, snow)], blend: 0.12, cell: 0.026)
        return m
    }

    private static func mouse() -> SolidMesh {
        var m = SolidMesh()
        let fur = Paint(0x8A7A78, rough: 0.9), pink = Paint(0xF2A0A8, rough: 0.6)
        m.blob([.ball([0, 0.06, 0], 0.065, stretch: [1, 1.1, 1], fur), .ball([0, 0.155, 0.015], 0.055, fur), .limb([0, 0.145, 0.05], [0, 0.135, 0.095], 0.028, 0.008, fur)],
               blend: 0.03, cell: 0.011)
        for s in [Float(-1), 1] {
            m.ball([s * 0.055, 0.215, 0], [0.040, 0.040, 0.010], fur, rows: 10, columns: 14)
            m.ball([s * 0.055, 0.215, 0.009], [0.026, 0.026, 0.006], pink, rows: 8, columns: 12)
            m.ball([s * 0.026, 0.175, 0.062], 0.014, Paint(0x07070A, rough: 0.05))
            m.ball([s * 0.022, 0.181, 0.075], 0.004, Paint(0xFFFFFF, rough: 0.2, glow: 0.6))
            m.ball([s * 0.035, 0.075, 0.062], [0.018, 0.012, 0.018], pink, rows: 8, columns: 10)
        }
        m.ball([0, 0.136, 0.102], 0.012, pink)
        return m
    }

    // MARK: Mormota

    /// Lapos hókupac; a talpa az origóban, így lélegezve sem emelkedik el.
    private static func heap() -> SolidMesh {
        var m = SolidMesh()
        m.blob([.ball([0, 0.10, 0], 0.34, stretch: [1.2, 0.95, 1], snow), .ball([-0.27, 0.04, 0.05], 0.20, snow), .ball([0.28, 0.03, 0.03], 0.19, snow),
                .ball([0.06, 0.33, -0.03], 0.17, snow)], blend: 0.14, cell: 0.028)
        return m
    }

    private static func marmot() -> SolidMesh {
        var m = SolidMesh()
        let brown = Paint(0x9A6A40, rough: 0.9, pattern: .fur, scale: 0.35), cream = Paint(0xE8CFA0, rough: 0.9)
        m.blob([.ball([0, 0.22, 0], 0.21, stretch: [1.05, 1.1, 0.95], brown), .ball([0, 0.48, 0.02], 0.15, stretch: [1.1, 0.95, 1], brown),
                .ball([0, 0.20, 0.10], 0.14, stretch: [0.95, 1.15, 0.8], cream), .ball([-0.055, 0.425, 0.125], 0.065, cream), .ball([0.055, 0.425, 0.125], 0.065, cream),
                .ball([-0.13, 0.59, -0.01], 0.042, brown), .ball([0.13, 0.59, -0.01], 0.042, brown)], blend: 0.05, cell: 0.019)
        m.ball([0, 0.455, 0.192], [0.035, 0.026, 0.022], Paint(0x3A2420, rough: 0.3))
        m.box([0, 0.372, 0.178], [0.045, 0.045, 0.015], Paint(0xFFF8E8, rough: 0.3), round: 0.007)
        for s in [Float(-1), 1] {
            for k in 0..<3 {
                m.rod([s * 0.06, 0.42 - Float(k) * 0.012, 0.19], [s * 0.20, 0.45 - Float(k) * 0.035, 0.17], 0.0015, Paint(0xD8C8B0, rough: 0.6))
            }
        }
        return m
    }

    /// A hóból kikandikáló alvó pofa: orr, pofazacskók, csukott szemek. Az origó az orr hegye.
    private static func sleepyFace() -> SolidMesh {
        var m = SolidMesh()
        let brown = Paint(0x9A6A40, rough: 0.9, pattern: .fur, scale: 0.3), cream = Paint(0xE8CFA0, rough: 0.9)
        m.blob([.ball([0, 0.02, -0.12], 0.11, stretch: [1.15, 1, 0.9], brown), .ball([-0.036, -0.012, -0.045], 0.046, cream), .ball([0.036, -0.012, -0.045], 0.046, cream)],
               blend: 0.03, cell: 0.009)
        m.ball([0, 0.012, -0.002], [0.028, 0.020, 0.018], Paint(0x3A2420, rough: 0.3))
        for s in [Float(-1), 1] {
            m.tube([[s * 0.085, 0.072, -0.040], [s * 0.055, 0.052, -0.022], [s * 0.025, 0.070, -0.022]], [0.0075], Paint(0x25140E, rough: 0.6), sides: 6)
        }
        return m
    }

    private static func marmotPaw() -> SolidMesh {
        var m = SolidMesh()
        m.blob([.limb(.zero, [0, -0.14, 0], 0.045, 0.036, Paint(0x7A4E2E, rough: 0.9))], blend: 0.02, cell: 0.010)
        return m
    }

    private static func chunk() -> SolidMesh {
        var m = SolidMesh()
        m.boulder(.zero, [0.085, 0.07, 0.08], snow, seed: 6)
        return m
    }

    // MARK: Mozgás

    /// Kulcspontok között lágyan átmenő érték; az első és az utolsó egyezzen, hogy a ciklus varrata is folytonos legyen.
    private static func track(_ t: Float, _ keys: [(Float, Float)]) -> Float {
        guard let next = keys.firstIndex(where: { $0.0 > t }) else { return keys[keys.count - 1].1 }
        guard next > 0 else { return keys[0].1 }
        let a = keys[next - 1], b = keys[next]
        return a.1 + (b.1 - a.1) * ease(a.0, b.0, t)
    }

    private static func path(_ t: Float, _ keys: [(Float, V3)]) -> V3 {
        guard let next = keys.firstIndex(where: { $0.0 > t }) else { return keys[keys.count - 1].1 }
        guard next > 0 else { return keys[0].1 }
        let a = keys[next - 1], b = keys[next]
        return a.1 + (b.1 - a.1) * ease(a.0, b.0, t)
    }

    static func pose(_ now: LandMoment) -> [SolidInstance] {
        var all = [SolidInstance(part: Part.land.rawValue)]
        func put(_ part: Part, _ model: simd_float4x4) { all.append(SolidInstance(part: part.rawValue, model: model)) }
        for (x, z, s) in [(Float(-5.3), Float(-2.5), Float(1.1)), (4.45, -2.9, 1.15), (-5.6, -3.9, 1.3), (5.5, -5.4, 1.35), (-7.6, -8.5, 1.4), (7.4, -8.2, 1.2)] {
            put(.fir, move(x, max(0, height(x, z)) - 0.06, z) * turnY(x * 3) * grow(s))
        }
        for (x, z, s) in [(Float(-3.6), Float(0.45), Float(0.42)), (3.75, 0.2, 0.5), (-5.4, -1.3, 0.8), (5.3, -1.6, 0.75), (8.6, -12.5, 1.2), (-9.6, -12, 1.25), (9.8, -9, 1.0),
                         (-8.8, -5.5, 0.9), (4.6, -15.5, 0.8), (-2.9, -17, 0.75)] {
            put(.firSmall, move(x, max(0, height(x, z)) - 0.05, z) * turnY(z * 5) * grow(s))
        }
        for (x, z, s) in [(Float(-2.75), Float(0.55), Float(0.9)), (2.95, 0.4, 1.0), (-3.5, -0.9, 1.2), (3.45, -1.0, 1.1), (-4.2, -3.4, 1.3), (4.1, -3.3, 1.3), (-1.4, -3.2, 0.8)] {
            put(.tuft, move(x, max(0, height(x, z)) - 0.02, z) * turnY(x * 7) * grow(s))
        }
        penguins(now, &all)
        fishing(now, &all)
        hunting(now, &all)
        sleeper(now, &all)
        smoke(now, &all)
        snowfall(now, &all)
        return all
    }

    // MARK: Pingvinek

    /// 32 mp: 0–6 öten hason becsúsznak és tekebábuként felállnak, 10,4-től pörögve jön a hatodik, 13-kor tarol,
    /// 16,5-től sorban jégkockában állnak fel, 22,5-kor szétpattan a jég, 23–28 kicsúsznak balra; a jég alatt térnek vissza.
    private static func penguins(_ now: LandMoment, _ all: inout [SolidInstance]) {
        let t = loop(now.time, every: 32, delay: -2), calm: Float = now.isCalm ? 0.4 : 1
        let pins: [V3] = [[-2.65, 0, -6.9], [-3.4, 0, -7.6], [-3.35, 0, -6.2], [-4.15, 0, -8.3], [-4.2, 0, -6.9]]
        let fallen: [V3] = [[-1.95, 0, -6.3], [-3.6, 0, -9.3], [-2.45, 0, -4.6], [-5.3, 0, -9.0], [-4.3, 0, -5.6]]
        let start: V3 = [8.0, 0, -7], gone: V3 = [-9.8, 0, -7], under: Float = -1.6
        func put(_ part: Part, _ model: simd_float4x4) { all.append(SolidInstance(part: part.rawValue, model: model)) }
        for k in 0..<6 {
            let spinner = k == 5, late = Float(k) * 0.55
            var place: V3, lie: Float, yaw: Float, size: Float = 1.25, flap: Float = 0
            // A visszaút a jég alatt: lemerül, átúszik, a képen kívül felbukkan.
            let leave = 23.2 + Float(k) * 0.3, hidden = ease(28.9, 29.5, t) * (1 - ease(31.4, 31.95, t))
            if spinner {
                let hit: V3 = [-2.2, 0, -6.9], rest: V3 = [-1.2, 0, -5.6]
                if t < 10.4 { place = start }
                else if t < 13 { let f = (t - 10.4) / 2.6; place = start + (hit - start) * (f * (1.25 - 0.25 * f)); place.z += sin(f * .pi * 3) * 0.35 * (1 - f) }
                else { place = path(t, [(13, hit), (14.6, rest), (leave, rest), (leave + 4.2, gone), (29.0, gone), (31.7, start), (32, start)]) }
                lie = track(t, [(0, 1), (14.2, 1), (15.0, 0), (leave - 0.5, 0), (leave, 1), (32, 1)])
                // Három fordulat a jégen, aztán a nézők felé.
                let spin = t < 10.4 ? 0 : min(1, (t - 10.4) / 3.8)
                yaw = track(t, [(0, -.pi / 2), (14.2, -.pi / 2), (15.0, 0.15), (leave - 0.6, 0.15), (leave, -.pi / 2), (32, -.pi / 2)]) + 6 * .pi * spin * (2 - spin)
                flap = during(t, 15.0, 20.5, soft: 0.5) * (0.6 + 0.4 * swing(now.time, 0.55)) * calm
                place.y += during(t, 15.2, 18.8, soft: 0.3) * abs(swing(now.time, 1.1)) * 0.22 * calm
            } else {
                let pin = pins[k], down = fallen[k], up = 16.6 + Float(k) * 0.8
                let arrive = 1.0 + late, stop = 5.4 + late
                if t < arrive { place = start }
                else if t < stop { let f = (t - arrive) / (stop - arrive); place = start + (pin - start) * (1 - pow(1 - f, 1.7)) }
                else if t < 13 { place = pin }
                else if t < 14.6 { let f = (t - 13) / 1.6; place = arc(pin, down, 1 - (1 - f) * (1 - f), lift: 0.5 + Float(k % 3) * 0.25) }
                else { place = path(t, [(14.6, down), (up, down), (up + 0.8, pin), (leave, pin), (leave + 4.2, gone), (29.0, gone), (31.7, start), (32, start)]) }
                // Hanyatt, ki jobban, ki kevésbé, hogy a pocakjuk és a képük látsszon.
                let sprawl: Float = [-0.55, -0.95, -0.5, -0.9, -0.6][k]
                lie = track(t, [(0, 1), (stop - 0.4, 1), (stop + 0.5, 0), (13, 0), (14.6, sprawl), (up, sprawl), (up + 0.7, 0), (leave - 0.5, 0), (leave, 1), (32, 1)])
                // Repülés közben bukfenc is: egy teljes kör.
                lie -= 4 * ease(13, 14.6, t) * (t < 28 ? 1 : 0)
                if t >= 28 { lie = 1 }
                yaw = track(t, [(0, -.pi / 2), (stop - 0.4, -.pi / 2), (stop + 0.6, 0.35), (10.8, 0.35), (11.6, 0.9), (13, 0.9), (14.6, k % 2 == 0 ? 0.6 : -0.6), (up, k % 2 == 0 ? 0.6 : -0.6), (up + 0.8, 0.2), (leave - 0.6, 0.25),
                                    (leave, -.pi / 2), (32, -.pi / 2)])
                flap = during(t, 13, 14.5, soft: 0.2) * 0.9 + during(t, 11.3, 13.0, soft: 0.3) * 0.5 * calm + during(t, up + 4.2 - Float(k) * 0.55, leave, soft: 0.3) * 0.4 * calm
                place.y += during(t, 13, 14.6, soft: 0.3) * 0.12
            }
            place.y += under * hidden
            size *= max(0.001, 1 - hidden)
            // Álltában toporog, hason enyhén ring.
            let pitch = lie * .pi / 2, flat = abs(sin(pitch))
            let waddle = (1 - flat) * swing(now.time, 1.5, Double(k) * 0.17) * 0.07 * calm
            let center = place + [0, (0.40 - 0.19 * flat) * 1.25, 0]
            let base = move(center) * turnY(yaw) * turnX(pitch) * turnZ(waddle) * move(0, -0.40 * size, 0) * grow(size)
            put(.penguin, base)
            let prone = max(0, sin(pitch))
            let head = base * move(0, 0.52, 0) * turnX(-1.45 * prone) * turnY(1.0 * prone * min(1, max(0, 2 * cos(yaw + .pi / 2))))
                * turnX(0.55 * max(0, -sin(pitch)))
            put(.penguinHead, head)
            for s in [Float(-1), 1] { put(.flipper, base * move(s * 0.195, 0.42, 0) * turnZ(s * (0.28 + 1.7 * flap)) * turnX(0.15 * flat)) }
            var target = simd_mix(V3(-2 + swing(now.time, 7, Double(k) * 0.3), 1.0, 3), now.focus, V3(repeating: now.attention))
            let watch = during(t, 11.2, 13.1, soft: 0.3)
            if !spinner { target += ([2.0, 0.4, -6.8] - target) * watch }
            let wide: Float = spinner ? 1 : 1 - 0.3 * during(t, 11.6, 14.6, soft: 0.3)
            // A feldöntöttek szédelegnek, a győztes elégedetten hunyorog.
            let blink = max(blinking(now.time, every: 4.1, delay: Double(k) * 0.9), spinner ? during(t, 15.4, 18.6, soft: 0.3) * 0.85 : during(t, 14.1, 16.6, soft: 0.3) * 0.55)
            all += Gaze(ball: Part.eye.rawValue, pupil: Part.pupil.rawValue, radius: 0.036)
                .pose(head, [[-0.060, 0.112, 0.160], [0.060, 0.112, 0.160]], target: target, blink: blink, wide: wide)
            if !spinner {
                // Jégkocka a felállás körül, majd szétpattan.
                let up = 16.6 + Float(k) * 0.8, cube = ease(up + 0.4, up + 1.0, t) * (1 - ease(22.3, 22.55, t))
                let shiver = during(t, 21.4, 22.4, soft: 0.3) * swing(now.time, 0.13) * 0.014 * calm
                let spot = pins[k] + [shiver, 0, 0]
                put(.ice, move(spot) * turnY(0.25) * grow(max(0.001, cube * 1.02)))
                for j in 0..<4 {
                    let f = max(0, min(1, (t - 22.35) / 1.0)), a = Float(j) * 1.7 + Float(k), from = pins[k] + [0.2 * cos(a), 0.35 + 0.12 * Float(j), 0.2]
                    let to = pins[k] + [0.85 * cos(a), 0.03, 0.5 * sin(a) + 0.2]
                    let home = t < 23.6 ? arc(from, to, f, lift: 0.5) : path(t, [(23.6, to), (24.4, to + [0, -0.4, 0]), (27, from)])
                    let shown = ease(22.25, 22.45, t) * (1 - ease(23.1, 23.5, t))
                    put(.shard, move(home) * turnZ(a + 5 * f) * turnX(3 * f) * grow(max(0.001, shown)))
                }
            }
        }
    }

    // MARK: Horgászat

    /// 36 mp: 6-nál és 15-nél bakancs, 22-től a nagy kapás, 25-kor a hal beviszi a botot, 27-kor felbukkan vele és a medve fejére dob egy bakancsot.
    private static func fishing(_ now: LandMoment, _ all: inout [SolidInstance]) {
        let t = loop(now.time, every: 36, delay: -1), calm: Float = now.isCalm ? 0.4 : 1
        func put(_ part: Part, _ model: simd_float4x4) { all.append(SolidInstance(part: part.rawValue, model: model)) }
        let turn: Float = -0.42, breath = swing(now.time, 3.2) * 0.012 * calm
        let lean = track(t, [(0, 0), (4.4, 0), (4.9, 0.10), (5.8, -0.10), (7, 0), (13.4, 0), (13.9, 0.12), (14.8, -0.10), (16, 0), (21.6, 0), (22.4, 0.24), (23.2, 0.12),
                             (24.0, 0.34), (24.6, 0.24), (25.3, 0.42), (27.0, 0.40), (27.7, -0.06), (29, -0.10), (30, 0), (36, 0)])
        let shake = during(t, 22, 25, soft: 0.3) * swing(now.time, 0.42) * 0.035 * calm
        let body = move(bearSpot) * turnY(turn) * turnX(lean * 0.55) * turnZ(shake) * grow([1, 1 + breath, 1])
        put(.bear, body)
        put(.bearTrim, body)

        // A bot: a markolat a mancsokban, a hegye a lék fölött.
        let rest = V3(2.02, 0.54, -1.02), pull = track(t, [(0, 0), (4.6, 0), (6.2, 1), (9.2, 1), (10.4, 0), (13.6, 0), (15.2, 1), (18.6, 1), (19.8, 0), (36, 0)])
        let yank = track(t, [(0, 0), (21.6, 0), (22.2, 0.7), (23.0, 0.3), (23.8, 0.9), (24.4, 0.6), (25.0, 1), (29, 1), (31, 0), (36, 0)])
        var grip = rest + [0.10, 0.12, -0.02] * pull + [-0.14, -0.10, 0.04] * yank * (1 - ease(25, 25.4, t))
        let nibble = (during(t, 3.6, 4.6, soft: 0.2) + during(t, 12.6, 13.6, soft: 0.2) + during(t, 20.6, 21.8, soft: 0.2)) * swing(now.time, 0.3) * 0.05 * calm
        var way = normalize(V3(-0.50, 0.55, 0.14) + V3(0.22, 0.45, 0) * pull + V3(-0.25, -0.75, 0) * yank + V3(0, nibble, 0))
        // 25–25,6: a bot kicsúszik és eltűnik a lékben; 27–29: a hal szájában; 29–31: visszakerül.
        let jumpOut = max(0, min(1, (t - 26.7) / 1.2)) * (1 - ease(30.0, 30.9, t))
        let fishAt: V3 = arc(hole + [0, -0.55, 0], hole + [-0.05, 0.72, 0.05], 1 - (1 - jumpOut) * (1 - jumpOut), lift: 0.12)
            + [0, swing(now.time, 1.4) * 0.035 * calm * during(t, 27.5, 30, soft: 0.3), 0]
        let paws = grip
        var rodSize: Float = 1
        if t >= 25 && t < 33 {
            let sunk = hole + [0.02, -0.92, 0], mouth = fishAt + [-0.22, -0.01, 0.12], mouthWay = V3(1, 0.12, 0.05)
            let restWay = way
            grip = path(t, [(25, paws), (25.95, sunk), (26.4, sunk), (27.8, mouth), (30.0, mouth), (30.7, sunk), (31.3, hole + [0, -0.2, 0]), (32.6, rest), (33, rest)])
            if t >= 27.8 && t < 30 { grip = mouth }
            let down = V3(0, -1, 0.02), mix = ease(25, 25.85, t) * (1 - ease(31.6, 32.9, t)), held = ease(26.4, 27.8, t) * (1 - ease(30, 31.4, t))
            way = normalize(simd_mix(simd_mix(restWay, down, V3(repeating: mix)), mouthWay, V3(repeating: held)))
            if t > 25.9 && t < 26.6 { rodSize = 1 - ease(25.9, 26.1, t) + ease(26.4, 26.6, t) }
        }
        put(.rod, move(grip) * reach(way) * turnX(.pi) * grow(max(0.001, rodSize)))
        let tip = grip + way * 0.9

        // Mancsok: a botot fogják; a nagy húzás után a lék fölött, majd a fején a bakancsnál.
        let letGo = ease(25.1, 25.7, t) * (1 - ease(32.2, 32.8, t))
        for s in [Float(-1), 1] {
            let root4 = body * V4(s * 0.205, 0.58, 0.02, 1), root = V3(root4.x, root4.y, root4.z)
            let onRod = paws + (s < 0 ? [-0.03, 0.05, 0.02] : [0.05, -0.06, 0.02])
            let idle4 = body * V4(s * 0.24, 0.30 + 0.12 * during(t, 28.6, 31.6, soft: 0.5), 0.34, 1), idle = V3(idle4.x, idle4.y, idle4.z)
            let hand = simd_mix(onRod, idle, V3(repeating: letGo))
            let d = hand - root
            put(.arm, move(root) * reach(d) * grow([1, max(0.75, min(1.5, length(d) / 0.38)), 1]))
        }

        // Bakancsok: a horgon feljön, a medve megnézi, félredobja. A végén egyik a fejére, aztán mindkettő vissza a lékbe.
        let deep = hole + [0, -0.6, 0]
        let dangle: V3 = hole + [0.02, 0.78, 0.05], pileA: V3 = [3.4, 0.38, -1.5], pileB: V3 = [3.05, 0.38, -2.5]
        let neck4 = body * V4(0, 0.76, 0.05, 1), neck = V3(neck4.x, neck4.y, neck4.z)
        let onHead: V3 = neck + [-0.04, 0.72, 0.08]
        var hook = hole + [0, 0.0, 0]
        var bootPlaces: [V3] = [], bootTurns: [Float] = []
        for (k, from) in [(Float(0), Float(5.0)), (1, 14.0)].enumerated() {
            let begin = from.1, side = k == 0 ? pileA : pileB
            var p: V3, angle: Float = 0
            let hanging = dangle + [swing(now.time, 1.6, Double(k) * 0.4) * 0.05 * calm, Float(k) * 0.03, 0]
            if t < begin { p = deep }
            else if t < begin + 3.5 {
                p = path(t, [(begin, deep), (begin + 1.3, hanging)])
                if t >= begin + 1.3 { p = hanging }
                angle = swing(now.time, 1.6, 0.25) * 0.18 * calm * ease(begin + 0.8, begin + 1.4, t)
                hook = [p.x, max(p.y, 0), p.z]
            } else if t < begin + 4.6 {
                let f = (t - begin - 3.5) / 1.1
                p = arc(hanging, side, f, lift: 0.55)
                angle = -2 * .pi * f
                hook = simd_mix(hanging, hole, V3(repeating: ease(begin + 3.5, begin + 4.3, t)))
            } else { p = side }
            if k == 0 && t >= 28.0 && t >= begin + 4.6 {
                if t < 29.0 { let f = (t - 28.0); p = arc(side, onHead, f, lift: 0.9); angle = 2 * .pi * f }
                else if t < 33.2 { p = onHead + [0, 0.015 * swing(now.time, 1.1), 0]; angle = 0 }
                else if t < 34.4 { let f = (t - 33.2) / 1.2; p = arc(onHead, hole + [0, 0.1, 0], f, lift: 0.5); angle = -2 * .pi * f }
                else { p = path(t, [(34.4, hole + [0, 0.1, 0]), (35.0, deep)]) }
            }
            if k == 1 && t >= 33.0 {
                if t < 34.2 { let f = (t - 33.0) / 1.2; p = arc(side, hole + [0, 0.1, 0], f, lift: 0.9); angle = 2 * .pi * f }
                else { p = path(t, [(34.2, hole + [0, 0.1, 0]), (34.9, deep)]) }
            }
            bootPlaces.append(p)
            bootTurns.append(angle)
        }
        for (p, a) in zip(bootPlaces, bootTurns) { put(.boot, move(p) * turnY(-0.4) * turnZ(a) * grow(1.25)) }

        // Zsinór: a bot hegyétől a horogig; a hal alatt a lékbe lóg.
        let loose = ease(25.0, 25.6, t) * (1 - ease(32.0, 32.6, t))
        let cord = simd_mix(hook, tip + [0.02, -0.25, 0], V3(repeating: loose)) - tip
        let taut = max(0.001, 1 - ease(25.85, 26.1, t) + ease(26.5, 26.8, t))
        put(.line, move(tip) * reach(cord) * turnX(.pi) * grow([taut, max(0.001, length(cord)), taut]))

        // A hal: kiugrik a bottal a szájában, kacsint, visszabukik.
        let fishShown = ease(26.7, 26.9, t) * (1 - ease(30.5, 30.8, t))
        put(.fish, move(fishAt) * turnY(0.55) * turnZ(swing(now.time, 0.5) * 0.10 * calm * fishShown) * turnX(-0.15 - 0.35 * ease(29.6, 30.4, t) + 1.4 * ease(29.9, 30.6, t))
            * grow(max(0.001, 1.15 * fishShown)))

        // Fej: a lékre, a bakancsra, a halra, különben a gyümölcsökre.
        var target = simd_mix(V3(0.2 + swing(now.time, 9) * 1.2, 1.3, 3), now.focus, V3(repeating: now.attention))
        let atHole = max(during(t, 2.8, 6.0, soft: 0.6), max(during(t, 12, 15, soft: 0.6), during(t, 20.4, 27.0, soft: 0.6)))
        target += (hole + [0, 0.1, 0] - target) * atHole
        let atBoot = max(during(t, 5.6, 8.4, soft: 0.5), during(t, 14.6, 17.4, soft: 0.5))
        target += (dangle + [-0.1, -0.2, 0.5] - target) * atBoot
        target += (fishAt + [0, 0, 0.4] - target) * during(t, 26.9, 28.6, soft: 0.5)
        // A végén rezzenéstelenül a nézőkre néz.
        target += ([1.2, 1.2, 4] - target) * during(t, 28.8, 33.4, soft: 0.6)
        let disbelief = max(during(t, 7.0, 8.6, soft: 0.4), during(t, 16.0, 17.6, soft: 0.4))
        let head = move(neck) * aim(from: neck + [0, 0.12, 0], to: target, limit: 0.85) * turnZ(disbelief * 0.28 - 0.1 * during(t, 29, 33, soft: 0.4))
        put(.bearHead, head)
        put(.bearFace, head)
        put(.muffs, head)
        let blink = max(blinking(now.time, every: 4.7, delay: 0.5), max(disbelief * 0.5, during(t, 29.2, 32.4, soft: 0.3) * 0.45))
        all += Gaze(ball: Part.bearEye.rawValue, pupil: Part.bearPupil.rawValue, radius: 0.040)
            .pose(head, [[-0.082, 0.180, 0.170], [0.082, 0.180, 0.170]], target: target, blink: blink,
                  wide: 1 - 0.35 * during(t, 24, 28.6, soft: 0.5))
    }

    // MARK: Róka

    /// 25 mp: 6-nál fülel, 8-kor fejest ugrik a hóba, csak a hátsója látszik; közben az egér kibújik mögötte. 14-kor kihátrál, hógolyóval a fején, 19-nél lerázza.
    private static func hunting(_ now: LandMoment, _ all: inout [SolidInstance]) {
        let t = loop(now.time, every: 25, delay: -3), calm: Float = now.isCalm ? 0.4 : 1
        func put(_ part: Part, _ model: simd_float4x4) { all.append(SolidInstance(part: part.rawValue, model: model)) }
        put(.pile, move(pileSpot) * grow([1.05, 1 + 0.06 * during(t, 8.9, 9.5, soft: 0.25), 1.05]))
        let stand: V3 = foxSpot + [0, 0.33, 0], dived: V3 = pileSpot + [0.04, 0.45, 0.02]
        let crouch = during(t, 7.0, 8.1, soft: 0.4), inside = ease(8.1, 9.0, t) - ease(14.0, 14.9, t)
        var place = stand
        if t >= 8.1 && t < 9.0 { place = arc(stand, dived, (t - 8.1) / 0.9, lift: 0.75) }
        else if t >= 9.0 && t < 14.0 { place = dived + [0, -0.03 * ease(9, 9.4, t) * (1 - ease(13, 14, t)), 0] }
        else if t >= 14.0 && t < 14.9 { place = arc(dived, stand, (t - 14.0) / 0.9, lift: 0.45) }
        let pitch = track(t, [(0, 0), (7.0, 0), (7.6, 0.18), (8.1, -0.55), (8.6, 0.8), (9.0, 1.85), (14.0, 1.85), (14.45, 0.5), (14.9, 0), (25, 0)])
        let wiggle = during(t, 9.2, 13.8, soft: 0.3) * calm
        let shake = during(t, 18.6, 19.9, soft: 0.3) * calm
        place.y -= 0.09 * crouch
        let body = move(place) * turnY(-.pi / 2 + 0.18) * turnX(pitch + wiggle * swing(now.time, 0.8) * 0.08)
            * turnZ(wiggle * swing(now.time, 0.6) * 0.14 + shake * swing(now.time, 0.22) * 0.22) * grow([1, 1 - 0.12 * crouch, 1])
        put(.fox, body * grow(1.1))
        for (i, (x, z)) in [(Float(-0.09), Float(0.14)), (0.09, 0.14), (-0.10, -0.17), (0.10, -0.17)].enumerated() {
            let kick = wiggle * swing(now.time, 0.55, Double(i) * 0.31) * (i > 1 ? 0.9 : 0.2)
            let stretch = track(t, [(0, 0), (8.1, 0), (8.5, i > 1 ? 0.8 : -1.1), (9.2, i > 1 ? 0.5 : -0.6), (14.0, i > 1 ? 0.5 : -0.6), (14.9, 0), (25, 0)])
            put(.foxLeg, body * move(x, -0.075, z) * turnX(stretch + kick - crouch * (i > 1 ? -0.3 : 0.3)) * grow(1.08))
        }
        // Farok: lassan söpör, a hóból égnek áll és csóvál.
        let sweep = swing(now.time, 2.4) * 0.30 * calm + wiggle * swing(now.time, 0.45) * 0.45
        put(.foxTail, body * move(0, 0.04, -0.27) * turnZ(sweep) * turnX(-1.15 - 0.45 * inside + 0.5 * crouch) * grow(1.05))

        // Fej: a nézők felé; fülelés közben a hókupacra, a hógolyóval felfelé kancsalít.
        let neck4 = body * V4(0, 0.16, 0.25, 1), neck = V3(neck4.x, neck4.y, neck4.z)
        var target = simd_mix(V3(-0.6 + swing(now.time, 7.3) * 1.2, 1.0, 3), now.focus, V3(repeating: now.attention))
        let listen = during(t, 5.4, 8.0, soft: 0.5)
        target += (pileSpot + [-0.1, 0.25, 0.7] - target) * listen
        target += (neck + [0.1, 0.9, 1.2] - target) * during(t, 15.2, 17.0, soft: 0.5)
        target += ([-0.5, 1.2, 4] - target) * during(t, 16.8, 18.8, soft: 0.5)
        let buried = during(t, 8.4, 14.6, soft: 0.4)
        let free = move(neck) * aim(from: neck, to: target, limit: 1.15) * turnZ(0.30 * during(t, 6.0, 7.0, soft: 0.3) + shake * swing(now.time, 0.22, 0.3) * 0.35)
        // Ugrás közben a fej a testtel fordul, hogy a hóban maradjon.
        let attached = body * move(0, 0.16, 0.25) * turnX(-0.3)
        let q = simd_slerp(simd_quatf(free), simd_quatf(attached), buried)
        let head = move(neck) * simd_float4x4(q) * grow(1.18)
        put(.foxHead, head)
        put(.foxFace, head)
        let perk = during(t, 5.6, 8.0, soft: 0.3)
        for s in [Float(-1), 1] {
            let flick = max(0, swing(now.time, 0.3)) * during(loop(now.time, every: 5.7, delay: Double(s)), 0.3, 1.0, soft: 0.2) * calm
            put(.foxEar, head * move(s * 0.085, 0.155, 0) * turnZ(-s * (0.34 - 0.2 * perk + 0.3 * flick)))
        }
        let dizzy = during(t, 14.9, 16.6, soft: 0.3)
        all += Gaze(ball: Part.foxEye.rawValue, pupil: Part.foxPupil.rawValue, radius: 0.032)
            .pose(head, [[-0.056, 0.100, 0.122], [0.056, 0.100, 0.122]], target: target, blink: max(blinking(now.time, every: 3.7, delay: 2), shake * 0.9), wide: 1 + 0.15 * perk - 0.3 * dizzy)

        // Hógolyó a fejtetőn: a kupacban kapja, lerázáskor elrepül, a kupacba olvad vissza.
        let topPlace4 = head * V4(0, 0.265, 0, 1), top = V3(topPlace4.x, topPlace4.y, topPlace4.z)
        let drop: V3 = [-1.35, 0.05, -0.55]
        var ballAt = top
        if t >= 19.0 && t < 19.9 { ballAt = arc(top, drop, (t - 19.0) / 0.9, lift: 0.45) }
        else if t >= 19.9 && t < 23 { ballAt = drop }
        else if t >= 23 || t < 8 { ballAt = path(t < 8 ? t + 25 : t, [(23, drop), (25, drop + [0, -0.4, 0]), (31, drop + [0, -0.4, 0]), (33, dived + [0, -0.35, 0])]) }
        else if t < 14 { ballAt = path(t, [(8, dived + [0, -0.35, 0]), (9.2, dived + [0, -0.35, 0])]) }
        else if t < 14.9 { ballAt = simd_mix(dived + [0, -0.35, 0], top, V3(repeating: ease(14.0, 14.5, t))) }
        let ballShown = ease(14.0, 14.4, t) * (1 - ease(20.6, 22.5, t))
        put(.snowball, move(ballAt) * turnZ(t >= 19 && t < 19.9 ? 4 * ease(19, 19.9, t) * .pi / 2 : 0) * grow(max(0.001, ballShown)))

        // Az egér a róka háta mögött bújik elő, és jót kacag rajta.
        let out = ease(10.2, 10.7, t) * (1 - ease(13.4, 13.9, t)), giggle = during(t, 11.3, 13.2, soft: 0.2) * abs(swing(now.time, 0.42)) * 0.05 * calm
        let mouseAt: V3 = [-1.66, -0.34 + 0.34 * out + giggle, -0.72]
        put(.mouse, move(mouseAt) * turnY(-0.55 + 0.5 * during(t, 11.2, 13.2, soft: 0.4)) * turnZ(giggle * 2) * grow(1.3))
    }

    // MARK: Alvó mormota

    /// 21 mp: a kupac szuszog, az orrán buborék nő; 9-től csiklandozza valami, 11,2-nél tüsszent és szétrepül a hó; 17-től visszaalszik, ráhullik a hó.
    private static func sleeper(_ now: LandMoment, _ all: inout [SolidInstance]) {
        let t = loop(now.time, every: 21, delay: 1.5), calm: Float = now.isCalm ? 0.4 : 1
        func put(_ part: Part, _ model: simd_float4x4) { all.append(SolidInstance(part: part.rawValue, model: model)) }
        let big: Float = 1.15
        let breathe = swing(now.time, 3.5) * calm, awake = ease(11.15, 11.4, t) * (1 - ease(17.2, 18.6, t))
        let swell = during(t, 9.2, 11.3, soft: 0.9), tremble = during(t, 9.4, 11.1, soft: 0.5) * swing(now.time, 0.18) * 0.012 * calm
        let covered = max(0.001, 1 - awake)
        put(.heap, move(heapSpot + [tremble, 0, 0]) * grow([covered * (1 + 0.04 * swell), covered * (1 + 0.05 * breathe + 0.22 * swell), covered]) * grow(big))

        // A mormota a hó alatt lapul, tüsszentéskor kiegyenesedik.
        let sneeze = during(t, 11.2, 12.2, soft: 0.2), up = ease(11.15, 11.6, t) - ease(17.0, 18.0, t)
        let place = heapSpot + [0, -0.28 + 0.34 * up + 0.14 * during(t, 11.2, 11.9, soft: 0.3), 0]
        let target = simd_mix(V3(-1.6 + swing(now.time, 4.7) * 2.2, 1.1, 2), now.focus, V3(repeating: now.attention))
        let nod = 0.35 * during(t, 10.6, 11.2, soft: 0.5) * -1 + 0.45 * sneeze + 0.3 * during(t, 16.4, 18.4, soft: 0.8)
        let body = move(place) * turnY(0.35 + up * swing(now.time, 6) * 0.25 * during(t, 12.4, 15, soft: 0.6)) * turnX(nod) * grow(V3(1, 1 + 0.02 * breathe, 1) * big)
        put(.marmot, body)
        let yawn = during(t, 14.8, 16.8, soft: 0.6)
        for s in [Float(-1), 1] {
            put(.marmotPaw, body * move(s * 0.165, 0.30, 0.10) * turnZ(s * (0.25 + 2.2 * yawn + 0.9 * sneeze)) * turnX(-0.7 * (1 - yawn)))
        }
        let shut = max(blinking(now.time, every: 2.9), max(1 - ease(11.6, 11.9, t), ease(16.2, 17.0, t)) + during(t, 11.0, 12.0, soft: 0.3) + yawn)
        let shown = ease(11.0, 11.3, t) * (1 - ease(17.8, 18.4, t))
        for eye in Gaze(ball: Part.eye.rawValue, pupil: Part.pupil.rawValue, radius: 0.036)
            .pose(body, [[-0.072, 0.515, 0.150], [0.072, 0.515, 0.150]], target: target, blink: min(1, shut), wide: 1.0) {
            all.append(SolidInstance(part: eye.part, model: eye.model * grow(max(0.001, shown * 1.2))))
        }
        // Az orr kikandikál a hóból, rajta a szuszogás buborékja; egy pihe száll rá.
        let nose = heapSpot + [0.06, 0.30, 0.52]
        let hidden = max(0.001, (1 - ease(11.0, 11.25, t)) + ease(18.4, 19.2, t))
        let twitch = swell * swing(now.time, 0.22) * 0.018 * calm
        put(.marmotNose, move(nose + [twitch, 0.02 * swell + 0.01 * breathe, 0]) * grow(hidden * 1.45 * (1 + 0.15 * swell)))
        let puffUp = (0.5 + 0.45 * swing(now.time, 3.5)) * (1 - ease(9.0, 9.4, t) + ease(19.2, 20.2, t))
        let bubbleSize = max(0.001, puffUp * 1.6)
        put(.bubble, move(nose + [0.04 + 0.04 * bubbleSize, -0.02, 0.05]) * grow(bubbleSize))
        let fall = ease(7.4, 9.3, t)
        let flake = nose + [0.35 * (1 - fall) + swing(now.time, 1.3) * 0.06 * (1 - fall), 0.8 * (1 - fall) + 0.055, 0.04]
        put(.flake, move(t < 12 ? flake : path(t, [(12, nose + [0, 0.055, 0.04]), (16, nose + [0.35, 0.855, 0.04])]))
            * grow(max(0.001, 3.2 * (ease(7.4, 7.8, t) - ease(11.1, 11.3, t)))))

        // Szétrepülő hórögök.
        for k in 0..<14 {
            let a = Float(k) * 2.399, f = max(0, min(1, (t - 11.2) / 1.1)), far = 0.55 + 0.35 * Float(k % 4) / 3
            let from = heapSpot + [0.2 * cos(a), 0.25, 0.15 * sin(a)], to = heapSpot + [cos(a) * far * 1.2, 0.04, sin(a) * far * 0.8 + 0.15]
            let p = t < 13 ? arc(from, to, f, lift: 0.45 + 0.12 * Float(k % 5)) : path(t, [(13, to), (17, to), (19.5, from)])
            let size = ease(11.15, 11.3, t) * (1 - ease(16.8, 18.2, t))
            put(.chunk, move(p) * turnY(a) * turnZ(4 * f) * grow(max(0.001, size * (0.7 + 0.15 * Float(k % 3)))))
        }
        // „Hapci”: a kitörő hópor.
        for k in 0..<5 {
            let f = max(0, min(1, (t - 11.2) / 1.3)), a = Float(k) * 1.26
            let p: V3 = nose + [cos(a) * 0.5 * f, 0.12 + 0.45 * f * sin(a).magnitude, 0.2 * f]
            let size = ease(11.2, 11.35, t) * (1 - ease(11.9, 12.5, t))
            put(.puff, move(t < 13 ? p : path(t, [(13, p), (15, nose + [0, 0.1, 0])])) * grow(max(0.001, size * (0.3 + 0.4 * f))))
        }
    }

    // MARK: Füst és hó

    private static func smoke(_ now: LandMoment, _ all: inout [SolidInstance]) {
        let top = cabinSpot + [0.7, 2.85, -0.3], calm: Float = now.isCalm ? 0.4 : 1
        for k in 0..<7 {
            // Fent eltűnik, és láthatatlanul ereszkedik vissza a kéményhez.
            let t = loop(now.time, every: 9.8, delay: Double(k) * 1.4) / 9.8
            let rise = t < 0.82 ? t / 0.82 : 1 - ease(0.82, 1, t)
            let size = ease(0, 0.12, t) * (1 - ease(0.6, 0.82, t))
            let p = top + [rise * (0.9 + now.mood * 0.9) + swing(now.time, 4.3, Double(k) * 0.3) * 0.12 * rise * calm, rise * 2.1, 0]
            all.append(SolidInstance(part: Part.puff.rawValue, model: move(p) * grow(max(0.001, size * (0.45 + 1.0 * rise)))))
        }
    }

    private static let flakes: [(x: Float, z: Float, speed: Float, phase: Float, sway: Float)] = {
        var random = SplitMix64(seed: 77)
        return (0..<230).map { _ in
            let z = Float.random(in: -9 ... -0.8, using: &random), wide = 3.2 * (6 - z) / 6
            return (Float.random(in: -wide...wide, using: &random), z, Float.random(in: 0.22...0.42, using: &random), Float.random(in: 0...1, using: &random),
                    Float.random(in: 0...1, using: &random))
        }
    }()

    private static func snowfall(_ now: LandMoment, _ all: inout [SolidInstance]) {
        let calm: Float = now.isCalm ? 0.45 : 1
        for f in flakes {
            let top = 1.7 + 1.6 * (6 - f.z) / 6
            // A leérő pehely láthatatlanul száll vissza a tetejére.
            let every = Double(top / f.speed) + 1.2, t = loop(now.time, every: every, delay: -Double(f.phase) * every), falling = Float(every) - 1.2
            let y: Float, seen: Float
            if t < falling { y = top * (1 - t / falling); seen = ease(0, 0.6, t) * ease(0, 0.2, y) }
            else { y = top * (t - falling) / 1.2; seen = 0 }
            let drift = swing(now.time, 3.6 + Double(f.sway) * 2, Double(f.phase)) * (0.10 + 0.22 * now.mood) * calm
            all.append(SolidInstance(part: Part.flake.rawValue, model: move(f.x + drift, y, f.z) * grow(max(0.001, seen * (0.8 + f.sway * 0.7)))))
        }
    }
}

private extension V3 {
    var xy: SIMD2<Float> { [x, y] }
}
