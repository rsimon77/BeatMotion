import BeatCore
import simd
import SolidKit

/// Holdbázis. A holdjáró kameraszeme mögött mindig kidugja a fejét egy gombócűrlény. A repülő csészealj a sajtot akarja felszippantani,
/// helyette a holdjárót kapja fel; a sajtot végül az űrlény lopja el, megkóstolja, és visszaköpi. Az űrhörcsög a gömbjében az üvegház
/// kupoláján pattan egyet, fölöttük sisakos tehén lebeg el, és megeszik egy arra úszó százszorszépet.
enum MoonLand: Land {
    static func look(_ mood: Float) -> LandLook {
        // A nap elöl, balról süt: éles, hátra-jobbra vetett árnyékok. A Föld felől kék derítés.
        let lights: [LandLook.Light] = [
            .init(place: dome + [0, 0.55, 0.1], color: [2.6, 1.5, 0.55], reach: 2.4),
            .init(place: farDome + [0, 1.1, 1.0], color: [9, 5.2, 2.0], reach: 5.5),
            .init(place: [-5.5, 3.6, -1.0], color: [1.8, 4.2, 11], reach: 12),
            .init(place: lander + [-0.3, 1.25, 1.0], color: [2.4, 1.7, 0.8], reach: 3),
        ]
        let calm = LandLook(sun: [-0.62, 0.62, 0.48], sunColor: [1.0, 0.95, 0.87], strength: 1.05, disc: 0, zenith: [0.001, 0.002, 0.008], horizon: [0.022, 0.036, 0.095],
                            clouds: 0, cloudColor: [0, 0, 0], stars: 1, fog: [0.16, 0.24, 0.45], fogDensity: 0, blur: 0.5, wind: 0.012, lights: lights)
        let storm = LandLook(sun: [-0.62, 0.55, 0.48], sunColor: [0.92, 0.72, 0.72], strength: 0.74, disc: 0, zenith: [0.006, 0.002, 0.018], horizon: [0.10, 0.035, 0.13],
                             clouds: 0, cloudColor: [0, 0, 0], stars: 0.7, fog: [0.24, 0.14, 0.34], fogDensity: 0, blur: 0.6, wind: 0.012, lights: lights)
        return .mix(calm, storm, mood)
    }

    private enum Part: Int, CaseIterable {
        case land, plants, rover, roverHead, wheel, alien, eye, pupil, cheese, saucer, saucerLamps, beam, hamster, hamsterEye, hamsterPupil, ball
        case tongue, cow, cowHead, cowJaw, cowEye, cowPupil, daisy, earth, clouds, halo, dish, meteor, satellite
    }

    private static let dome: V3 = [-2.62, 0, -2.55], farDome: V3 = [5.7, 0, -9.5], lander: V3 = [2.05, -0.05, -8.2], domeRadius: Float = 0.78
    private static let craterA: V3 = [1.42, 0, -2.35], craterB: V3 = [2.74, 0, -1.72]
    private static let earthSpot: V3 = [-29, 15.2, -95]

    // MARK: Hálók

    static func parts() -> [SolidPart] {
        Part.allCases.map { part in
            switch part {
            case .land: SolidPart(mesh: scenery())
            case .plants: SolidPart(mesh: plants(), sway: 0.6)
            case .rover: SolidPart(mesh: rover())
            case .roverHead: SolidPart(mesh: roverHead())
            case .wheel: SolidPart(mesh: wheel())
            case .alien: SolidPart(mesh: alien())
            case .eye: SolidPart(mesh: Gaze.ballMesh(0.046))
            case .pupil: SolidPart(mesh: Gaze.pupilMesh(0.046))
            case .cheese: SolidPart(mesh: cheese())
            case .saucer: SolidPart(mesh: saucer())
            case .saucerLamps: SolidPart(mesh: saucerLamps())
            case .beam: SolidPart(mesh: beamRing())
            case .hamster: SolidPart(mesh: hamster(), fur: 0.022)
            case .hamsterEye: SolidPart(mesh: Gaze.ballMesh(0.034))
            case .hamsterPupil: SolidPart(mesh: Gaze.pupilMesh(0.036))
            case .ball: SolidPart(mesh: glassBall())
            case .tongue: SolidPart(mesh: tongue())
            case .cow: SolidPart(mesh: cow())
            case .cowHead: SolidPart(mesh: cowHead())
            case .cowJaw: SolidPart(mesh: cowJaw())
            case .cowEye: SolidPart(mesh: Gaze.ballMesh(0.058))
            case .cowPupil: SolidPart(mesh: Gaze.pupilMesh(0.062))
            case .daisy: SolidPart(mesh: daisy())
            case .earth: SolidPart(mesh: earth())
            case .clouds: SolidPart(mesh: earthClouds())
            case .halo: SolidPart(mesh: halo())
            case .dish: SolidPart(mesh: dish())
            case .meteor: SolidPart(mesh: meteor())
            case .satellite: SolidPart(mesh: satellite())
            }
        }
    }

    private static let steel = Paint(0xC9CDD4, rough: 0.35, metal: 0.7), white = Paint(0xE9EAEC, rough: 0.45), dark = Paint(0x2A2D36, rough: 0.6)
    private static let gold = Paint(0xD9A441, rough: 0.32, metal: 0.85, pattern: .concrete), glass = Paint(0xBFE4FF, rough: 0.06, metal: 0.55, glow: 0.12)
    private static let green = Paint(0x7FD14A, rough: 0.42), cheeseYellow = Paint(0xFFC83A, rough: 0.55)

    // MARK: A felszín

    /// Kráter: hely (x, z), sugár, mélység, perem.
    private static let craters: [(x: Float, z: Float, r: Float, deep: Float, rim: Float)] = [
        (1.42, -2.35, 0.30, 0.38, 0.085), (2.74, -1.72, 0.29, 0.38, 0.085), (-1.55, -3.3, 0.55, 0.16, 0.09), (0.15, -5.4, 1.15, 0.30, 0.17),
        (-4.3, -4.6, 0.9, 0.30, 0.16), (4.6, -3.2, 0.7, 0.22, 0.13), (-0.9, -9.5, 1.7, 0.5, 0.28), (7.5, -13, 2.6, 0.7, 0.45),
        (-9, -14, 2.9, 0.8, 0.5), (2.6, -17, 2.2, 0.55, 0.35), (-3.9, -1.0, 0.34, 0.09, 0.055), (3.9, -0.5, 0.30, 0.08, 0.05),
        (-0.55, -2.05, 0.24, 0.05, 0.03), (-13, -26, 4.5, 1.0, 0.8), (11, -28, 4, 0.9, 0.7), (-2, -31, 5, 1.0, 0.7),
    ]

    private static func surface(_ x: Float, _ z: Float) -> Float {
        let flat = ease(-0.5, -1.8, z)
        var h = (bumps(x * 1.5, z * 1.5) - 0.5) * 0.07 * flat + (bumps(x * 0.45 + 7, z * 0.45) - 0.5) * 0.30 * ease(-3, -7, z)
        for c in craters {
            let r = ((x - c.x) * (x - c.x) + (z - c.z) * (z - c.z)).squareRoot() / c.r
            guard r < 2 else { continue }
            h += c.rim * exp(-pow((r - 1.08) / 0.24, 2)) - c.deep * (1 - ease(0.55, 1.05, r))
        }
        // Dűnék a széleken, a háttérben hegyek; középen alacsonyabbak, hogy nyugodt maradjon.
        h += ease(3.6, 8, abs(x)) * bumps(x * 0.35, z * 0.35) * 0.8 * (1 - ease(-12, -20, z))
        let range = ease(-34, -75, z) * (1 - ease(-130, -190, z))
        if range > 0 {
            let peaks = 1.2 + 8.5 * pow(bumps(x * 0.055, z * 0.055), 1.6) + 2.6 * bumps(x * 0.16 + 3, z * 0.16) + 0.7 * bumps(x * 0.5, z * 0.5)
            h += range * peaks * (0.42 + 0.75 * ease(6, 42, abs(x + 4)))
        }
        return h
    }

    private static func soil(_ x: Float, _ z: Float) -> Paint {
        var paint = Paint(0x827F7E, rough: 0.96, pattern: .concrete)
        var tone = 0.78 + 0.45 * bumps(x * 0.7 + 3, z * 0.7) + 0.12 * (bumps(x * 4, z * 4) - 0.5)
        for c in craters {
            let r = ((x - c.x) * (x - c.x) + (z - c.z) * (z - c.z)).squareRoot() / c.r
            guard r < 2.4 else { continue }
            // Sötét belső, világos, kiszórt törmelék a peremen.
            tone *= 1 - 0.45 * (1 - ease(0.6, 1.0, r))
            tone *= 1 + 0.30 * exp(-pow((r - 1.15) / 0.3, 2))
        }
        paint.color *= tone
        return paint
    }

    private static func scenery() -> SolidMesh {
        var m = SolidMesh()
        m.terrain(x: -12...12, near: 4.5, far: -15, rows: 150, columns: 260, soil, height: surface)
        m.terrain(x: -230...230, near: -15, far: -260, rows: 120, columns: 240, soil, height: { x, z in surface(x, z) - (abs(x) < 11.9 && z > -15.2 ? 0.02 : 0) })
        for s in [Float(-1), 1] { m.terrain(x: s < 0 ? -40 ... -11.9 : 11.9...40, near: 4.5, far: -15.2, rows: 40, columns: 40, soil, height: surface) }
        rocks(&m)
        stars(&m)
        greenhouse(&m, dome, domeRadius)
        greenhouse(&m, farDome, 1.7)
        // Folyosó a távoli kupola felé.
        m.tube([farDome + [1.5, 0.35, 0], farDome + [4.5, 0.35, -0.6]], [0.42], white, sides: 18, smooth: 1)
        for k in 0..<5 { m.ring(farDome + [1.9 + Float(k) * 0.55, 0.35, -0.1 - Float(k) * 0.11], normal: [1, 0, -0.2], radius: 0.44, thickness: 0.035, steel) }
        solarPanels(&m)
        landingModule(&m)
        // Az antenna talpa és árboca; a tányér külön fordul.
        m.cylinder([-4.9, -0.1, -7.4], radius: 0.30, height: 0.3, steel)
        m.rod([-4.9, 0, -7.4], [-4.9, 1.55, -7.4], 0.075, white)
        for k in 0..<3 {
            let a = Float(k) * 2.094 + 0.5
            m.rod([-4.9 + cos(a) * 0.65, 0, -7.4 + sin(a) * 0.65], [-4.9, 0.95, -7.4], 0.025, steel)
        }
        // Kábel a napelemektől a leszállóegységig.
        m.tube([[3.1, 0.03, -3.9], [2.7, 0.03, -4.8], [2.9, 0.03, -6.2], [2.4, 0.05, -7.6]], [0.022], dark, sides: 8)
        // A holdjáró nyomai.
        for k in 0..<22 {
            let x = 2.3 + Float(k) * 0.14
            for z in [Float(-1.55), -1.12] { m.box([x, surface(x, z) + 0.002, z], [0.05, 0.012, 0.085], Paint(0x57544F, rough: 1, pattern: .concrete), round: 0.004) }
        }
        return m
    }

    private static func rocks(_ m: inout SolidMesh) {
        let grey = Paint(0x8B8783, rough: 0.95, pattern: .concrete), pale = Paint(0xA9A49E, rough: 0.95, pattern: .concrete)
        for (x, z, s, seed) in [(Float(-3.45), Float(-0.75), Float(0.34), Float(1)), (-3.1, -0.35, 0.17, 2), (3.35, -0.95, 0.30, 3), (3.05, -0.45, 0.13, 4),
                                (-3.9, -2.4, 0.5, 5), (4.2, -2.1, 0.42, 6), (0.95, -3.9, 0.22, 7), (-0.75, -4.1, 0.14, 8), (-6.5, -7, 0.9, 9), (6.8, -5.5, 0.8, 11),
                                (-2.6, -11, 0.7, 12), (5, -19, 1.5, 13), (-15, -22, 2.4, 14), (18, -35, 3.2, 15)] {
            m.boulder([x, surface(x, z) + s * 0.25, z], [s * 1.15, s * 0.8, s], seed > 6 ? grey : pale, seed: seed)
        }
        var random = SplitMix64(seed: 21)
        for k in 0..<330 {
            let x = Float.random(in: -7...7, using: &random), z = Float.random(in: -9...1.6, using: &random)
            let r = Float.random(in: 0.008...0.032, using: &random) * (k % 17 == 0 ? 2.6 : 1)
            // A játékosok talpa alatt csak apró kavics marad.
            let size = abs(x) < 1.6 && z > -0.8 ? min(r, 0.016) : r
            m.ball([x, surface(x, z) + size * 0.3, z], [size * 1.2, size * 0.75, size], k % 3 == 0 ? pale : grey, rows: 5, columns: 7)
        }
    }

    /// A nagyobb csillagok: az árnyaló apró pontjai mellé, állandó fénnyel.
    private static func stars(_ m: inout SolidMesh) {
        var random = SplitMix64(seed: 77)
        for k in 0..<170 {
            let x = Float.random(in: -170...170, using: &random), y = Float.random(in: 3...80, using: &random)
            let size = Float.random(in: 0.09...0.20, using: &random) * (k % 23 == 0 ? 2.1 : 1)
            m.ball([x, y, -220], V3(repeating: size), Paint([0xFFFFFF, 0xCFE0FF, 0xFFE9C4][k % 3], rough: 1, glow: 1.3), rows: 4, columns: 6)
        }
    }

    /// Üvegkupola: fémváz és csillogó bordák, belül virágláda; az üveg maga nem látszik, a váz rajzolja ki.
    private static func greenhouse(_ m: inout SolidMesh, _ at: V3, _ r: Float) {
        let thick = r * 0.016
        m.lathe(at + [0, -0.05, 0], [[r * 1.10, 0], [r * 1.08, 0.16 * r], [r * 1.0, 0.20 * r], [r * 0.93, 0.19 * r], [r * 0.90, 0.10 * r], [0, 0.10 * r]], white, columns: 48)
        m.ring(at + [0, 0.17 * r, 0], radius: r * 1.005, thickness: thick * 1.6, steel)
        // Meleg fényű lámpák a talapzat peremén.
        for k in 0..<14 {
            let a = Float(k) / 14 * 2 * .pi
            m.ball(at + [cos(a) * r * 1.085, 0.06 * r, sin(a) * r * 1.085], r * 0.028, Paint(0xFFC46A, rough: 0.3, glow: 1.8))
        }
        for k in 0..<8 {
            let a = Float(k) / 8 * 2 * .pi + 0.2
            m.tube((0...8).map { i in
                let b = Float(i) / 8 * .pi / 2
                return at + [cos(a) * cos(b) * r, 0.17 * r + sin(b) * r * 0.92, sin(a) * cos(b) * r]
            }, [thick * 0.75], steel, sides: 7, smooth: 3)
        }
        m.ring(at + [0, 0.17 * r + r * 0.92 * 0.58, 0], radius: r * 0.815, thickness: thick * 0.7, steel)
        m.ball(at + [0, 0.17 * r + r * 0.92, 0], [r * 0.14, r * 0.05, r * 0.14], white)
        // Fénycsillanás az üvegen.
        for (from, to, high) in [(Float(1.9), Float(2.35), Float(0.62)), (2.0, 2.2, 0.45)] {
            m.tube((0...4).map { i in
                let a = from + (to - from) * Float(i) / 4
                return at + [cos(a) * cos(high) * r, 0.17 * r + sin(high) * r * 0.92, sin(a) * cos(high) * r]
            }, [thick * 0.3, thick, thick * 1.1, thick, thick * 0.3], Paint(0xEAF7FF, rough: 0.1, glow: 0.8), sides: 6)
        }
        // Virágláda földdel.
        m.lathe(at + [0, 0.09 * r, 0], [[r * 0.74, 0], [r * 0.76, 0.14 * r], [r * 0.69, 0.15 * r], [0, 0.17 * r]], Paint(0x5B3A26, rough: 0.95, pattern: .bark), columns: 36)
    }

    /// Növények a két kupolában: fű, nagy levelek, paradicsom, napraforgó.
    private static func plants() -> SolidMesh {
        var m = SolidMesh(), random = SplitMix64(seed: 12)
        for (at, r) in [(dome, domeRadius), (farDome, Float(1.7))] {
            let base = at + [0, 0.24 * r, 0]
            for k in 0..<22 {
                let a = Float(k) * 2.399, far = (Float(k) / 22).squareRoot() * 0.62 * r
                let root = base + [cos(a) * far, 0, sin(a) * far]
                let h = Float.random(in: 0.18...0.40, using: &random) * r * (1.15 - far / r * 0.6)
                let leaf = Paint([0x4FA83E, 0x6FC24A, 0x35893A, 0x93C94E][k % 4], rough: 0.5, pattern: .leaf)
                m.tube([root, root + [0, h, 0]], [0.012 * r, 0.008 * r], Paint(0x5C8A34, rough: 0.7), sides: 5, smooth: 1)
                for j in 0..<6 {
                    let b = Float(j) * 2.399 + a, level = root + [0, h * (0.25 + 0.15 * Float(j)), 0]
                    m.blade(level, level + [cos(b) * 0.17 * r, 0.07 * r, sin(b) * 0.17 * r], width: 0.038 * r, droop: 0.05 * r, leaf, steps: 4)
                }
                if k % 4 == 1 {
                    for j in 0..<3 {
                        let b = Float(j) * 2.1 + a
                        m.ball(root + [cos(b) * 0.06 * r, h * (0.45 + 0.15 * Float(j)), 0.06 * r + sin(b) * 0.04 * r], 0.033 * r, Paint(0xE8402C, rough: 0.25, glow: 0.12))
                    }
                }
            }
            // Napraforgó középen.
            let top = base + [0.05 * r, 0.52 * r, 0.1 * r]
            m.tube([base + [0, 0, 0.05 * r], base + [0.07 * r, 0.3 * r, 0.08 * r], top], [0.016 * r], Paint(0x5C8A34, rough: 0.7), sides: 6)
            for j in 0..<14 {
                let b = Float(j) / 14 * 2 * .pi
                m.blade(top, top + [cos(b) * 0.15 * r, sin(b) * 0.15 * r, 0.02 * r], width: 0.028 * r, droop: 0, Paint(0xFFC928, rough: 0.6), steps: 4)
            }
            m.ball(top + [0, 0, 0.025 * r], [0.058 * r, 0.058 * r, 0.03 * r], Paint(0x6A3F1C, rough: 0.9, pattern: .bark))
        }
        return m
    }

    private static func solarPanels(_ m: inout SolidMesh) {
        let cell = Paint(0x1E3A8C, rough: 0.14, metal: 0.55)
        for (x, z) in [(Float(3.05), Float(-3.65)), (4.25, -3.95), (3.75, -4.9)] {
            var panel = SolidMesh()
            panel.box(.zero, [0.98, 0.64, 0.035], steel, round: 0.008)
            for i in 0..<5 {
                for j in 0..<3 { panel.box([-0.372 + Float(i) * 0.186, -0.192 + Float(j) * 0.192, 0.022], [0.172, 0.178, 0.012], cell, round: 0.003) }
            }
            let y = surface(x, z)
            m.rod([x, y - 0.05, z], [x, y + 0.60, z - 0.05], 0.035, steel)
            m.cylinder([x, y - 0.04, z], radius: 0.11, height: 0.07, dark)
            m.add(panel, at: move(x, y + 0.66, z) * turnY(-0.35) * turnX(-0.62))
        }
    }

    private static func landingModule(_ m: inout SolidMesh) {
        let c = lander
        m.box(c + [0, 0.72, 0], [1.05, 0.52, 0.9], gold, round: 0.08)
        m.lathe(c + [0, 0.98, 0], [[0.50, 0], [0.55, 0.20], [0.46, 0.55], [0.22, 0.72], [0, 0.76]], white, columns: 10)
        m.ring(c + [0, 1.00, 0], radius: 0.52, thickness: 0.035, steel)
        m.ring(c + [-0.14, 1.30, 0.50], normal: [-0.2, 0.15, 1], radius: 0.13, thickness: 0.030, steel)
        m.ball(c + [-0.14, 1.30, 0.475], [0.12, 0.12, 0.05], Paint(0xFFDD9A, rough: 0.08, glow: 1.3))
        m.rod(c + [0.1, 1.7, 0], c + [0.35, 2.12, 0], 0.012, steel)
        m.ball(c + [0.36, 2.14, 0], 0.035, Paint(0xFF7A50, rough: 0.3, glow: 1.2))
        m.lathe(c + [0, 0.22, 0], [[0.26, 0], [0.14, 0.14], [0.12, 0.26]], dark, columns: 20)
        for (x, z) in [(Float(-1), Float(1)), (1, 1), (-1, -1), (1, -1)] {
            let foot = c + [x * 0.82, 0.04, z * 0.70]
            m.rod(c + [x * 0.48, 0.86, z * 0.40], foot, 0.036, steel)
            m.rod(c + [x * 0.45, 0.50, z * 0.38], c + [x * 0.68, 0.34, z * 0.58], 0.020, steel)
            m.lathe(foot + [0, -0.06, 0], [[0, 0], [0.15, 0.01], [0.11, 0.06], [0, 0.07]], gold, columns: 18)
        }
        for k in 0..<4 { m.rod(c + [-0.16, 0.14 + Float(k) * 0.13, 0.78 - Float(k) * 0.09], c + [0.16, 0.14 + Float(k) * 0.13, 0.78 - Float(k) * 0.09], 0.015, steel) }
        for x in [Float(-0.16), 0.16] { m.rod(c + [x, 0.05, 0.84], c + [x, 0.66, 0.45], 0.017, steel) }
    }

    // MARK: Szereplők

    /// Hatkerekű holdjáró teste; az origó a talajon, a kerekek és a fej külön darabok.
    private static func rover() -> SolidMesh {
        var m = SolidMesh()
        m.box([0, 0.235, 0], [0.56, 0.15, 0.30], white, round: 0.045)
        m.box([0, 0.215, 0.153], [0.44, 0.085, 0.015], gold, round: 0.006)
        for x in [Float(-0.2), 0, 0.2] {
            m.rod([x, 0.19, -0.19], [x, 0.19, 0.19], 0.018, dark)
        }
        for z in [Float(-0.17), 0.17] { m.tube([[-0.2, 0.10, z * 1.12], [-0.1, 0.20, z], [0, 0.10, z * 1.12]], [0.014], steel, sides: 7, smooth: 1) }
        // Napelemes hátlap.
        var panel = SolidMesh()
        panel.box(.zero, [0.30, 0.012, 0.32], steel, round: 0.004)
        for i in 0..<3 { for j in 0..<3 { panel.box([-0.098 + Float(i) * 0.098, 0.009, -0.102 + Float(j) * 0.102], [0.088, 0.008, 0.092], Paint(0x22408F, rough: 0.15, metal: 0.5), round: 0.002) } }
        m.add(panel, at: move(-0.15, 0.345, 0) * turnZ(0.16) * turnX(0.20))
        m.cylinder([0.13, 0.30, 0], radius: 0.040, height: 0.05, dark)
        m.rod([0.13, 0.33, 0], [0.13, 0.50, 0], 0.022, steel)
        m.tube([[-0.24, 0.30, -0.1], [-0.30, 0.48, -0.1], [-0.31, 0.60, -0.1]], [0.008, 0.006, 0.004], steel, sides: 6)
        m.ball([-0.31, 0.61, -0.1], 0.022, Paint(0xFF6B4A, rough: 0.3, glow: 0.9))
        return m
    }

    /// Kamerafej: az origó a nyak teteje; a lencséi a két szem.
    private static func roverHead() -> SolidMesh {
        var m = SolidMesh()
        m.box([0, 0.075, 0], [0.27, 0.13, 0.13], white, round: 0.045)
        for s in [Float(-1), 1] { m.ring([s * 0.062, 0.078, 0.068], normal: [0, 0, 1], radius: 0.052, thickness: 0.012, dark) }
        m.box([0, 0.150, 0.015], [0.29, 0.022, 0.16], gold, round: 0.008)
        return m
    }

    private static func wheel() -> SolidMesh {
        var m = SolidMesh()
        m.ring(.zero, normal: [0, 0, 1], radius: 0.066, thickness: 0.028, Paint(0x33353C, rough: 0.8, pattern: .concrete))
        m.ball(.zero, [0.050, 0.050, 0.022], steel)
        for k in 0..<6 {
            let a = Float(k) / 6 * 2 * .pi
            m.rod([0, 0, 0.018], [cos(a) * 0.066, sin(a) * 0.066, 0.018], 0.007, gold)
        }
        return m
    }

    /// Gombócűrlény: az origó a test közepe.
    private static func alien() -> SolidMesh {
        var m = SolidMesh()
        let belly = Paint(0xC6EE7A, rough: 0.5), spot = Paint(0x4FA63C, rough: 0.4), limb = Paint(0x66BC40, rough: 0.45)
        m.blob([.ball(.zero, 0.15, stretch: [1.08, 0.95, 0.95], green), .ball([0, -0.055, 0.045], 0.11, stretch: [1.1, 0.75, 0.9], belly),
                .limb([0, 0.08, 0.01], [0, 0.15, 0.055], 0.055, 0.035, green)], blend: 0.05, cell: 0.011)
        for (x, y, r) in [(Float(-0.125), Float(0.055), Float(0.024)), (0.13, 0.015, 0.019), (-0.135, -0.03, 0.015)] { m.ball([x, y, 0.07], [r, r, r * 0.6], spot, rows: 8, columns: 12) }
        // Széles vigyor egy foggal.
        m.tube([[-0.07, -0.045, 0.138], [-0.035, -0.072, 0.147], [0.035, -0.072, 0.147], [0.07, -0.045, 0.138]], [0.008], Paint(0x1F4A18, rough: 0.6), sides: 7)
        m.box([0.018, -0.078, 0.152], [0.022, 0.022, 0.012], Paint(0xFFFFF4, rough: 0.2), round: 0.004)
        for s in [Float(-1), 1] {
            m.tube([[s * 0.07, 0.11, -0.01], [s * 0.14, 0.21, 0], [s * 0.21, 0.23, 0.01]], [0.016, 0.010, 0.008], limb, sides: 8)
            m.ball([s * 0.215, 0.232, 0.01], 0.028, Paint(0xFF77C8, rough: 0.3, glow: 0.9))
            // Csápok, előre kapaszkodva.
            m.tube([[s * 0.11, -0.07, 0.05], [s * 0.20, -0.04, 0.14], [s * 0.23, -0.11, 0.18], [s * 0.19, -0.15, 0.17]], [0.038, 0.028, 0.019, 0.012], limb, sides: 10)
            m.tube([[s * 0.13, -0.08, -0.03], [s * 0.23, -0.10, 0.02], [s * 0.27, -0.06, 0.07]], [0.032, 0.022, 0.011], limb, sides: 9)
        }
        return m
    }

    /// Nyelv: az origótól +y felé 1 m; a hosszát a póz nyújtja.
    private static func tongue() -> SolidMesh {
        var m = SolidMesh()
        m.lathe(.zero, [[0.022, 0], [0.016, 0.5], [0.022, 0.97], [0, 1.0]], Paint(0xFF6F9F, rough: 0.35, glow: 0.12), columns: 10)
        return m
    }

    /// Sajtcikk lyukakkal.
    private static func cheese() -> SolidMesh {
        var m = SolidMesh()
        let hole = Paint(0xC9861A, rough: 0.8), rind = Paint(0xF29A22, rough: 0.5)
        m.slab([[-0.15, 0], [0.15, 0], [0.15, 0.17], [0.11, 0.18]], z: 0, depth: 0.17, cheeseYellow)
        m.box([0.155, 0.085, 0], [0.022, 0.178, 0.178], rind, round: 0.008)
        for (x, y, r) in [(Float(0.055), Float(0.065), Float(0.032)), (0.105, 0.125, 0.018), (-0.035, 0.032, 0.020), (0.11, 0.032, 0.014)] {
            m.ball([x, y, 0.085], [r, r, 0.006], hole, rows: 8, columns: 14)
        }
        return m
    }

    /// Csészealj: az origó a korong közepe.
    private static func saucer() -> SolidMesh {
        var m = SolidMesh()
        let hull = Paint(0xB9C2D6, rough: 0.22, metal: 0.8), trim = Paint(0x8A5BD6, rough: 0.3, metal: 0.4)
        m.lathe([0, -0.09, 0], [[0, 0], [0.18, 0.005], [0.34, 0.045], [0.47, 0.09], [0.47, 0.11], [0.30, 0.155], [0.20, 0.175], [0, 0.18]], hull, columns: 48)
        m.ring([0, 0.01, 0], radius: 0.47, thickness: 0.024, trim)
        m.ring([0, -0.085, 0], radius: 0.17, thickness: 0.022, Paint(0x7DF5E0, rough: 0.2, glow: 1.4))
        // A pilótafülke üvege: perem és két bordaív.
        m.ring([0, 0.095, 0], radius: 0.215, thickness: 0.018, trim)
        for turn in [Float(0.35), -0.35] {
            m.tube((0...10).map { i in
                let a = Float(i) / 10 * .pi
                return [cos(a) * 0.215, 0.09 + sin(a) * 0.30, turn * sin(a) * 0.20 - 0.04]
            }, [0.008], glass, sides: 7, smooth: 3)
        }
        m.ball([-0.11, 0.31, 0.08], [0.012, 0.035, 0.008], Paint(0xF2FBFF, rough: 0.1, glow: 1.0))
        return m
    }

    private static func saucerLamps() -> SolidMesh {
        var m = SolidMesh()
        for k in 0..<10 {
            let a = Float(k) / 10 * 2 * .pi
            m.ball([cos(a) * 0.40, -0.028, sin(a) * 0.40], 0.028, Paint([0xFFE066, 0xFF77C8][k % 2], rough: 0.3, glow: 1.3))
        }
        return m
    }

    private static func beamRing() -> SolidMesh {
        var m = SolidMesh()
        m.ring(.zero, radius: 1, thickness: 0.028, Paint(0x6FF0E0, rough: 0.4, glow: 1.1))
        return m
    }

    private static func hamster() -> SolidMesh {
        var m = SolidMesh()
        let gold = Paint(0xE0934A, rough: 0.95), cream = Paint(0xFFF0D8, rough: 0.95)
        m.blob([.ball([0, -0.01, -0.01], 0.108, stretch: [1.05, 1, 0.95], gold), .ball([0, -0.05, 0.035], 0.082, stretch: [1.1, 0.9, 1], cream),
                .ball([-0.052, -0.02, 0.06], 0.048, cream), .ball([0.052, -0.02, 0.06], 0.048, cream), .ball([-0.072, 0.085, 0], 0.030, gold), .ball([0.072, 0.085, 0], 0.030, gold)],
               blend: 0.03, cell: 0.010)
        return m
    }

    /// Gömbkalitka: az átlátszó gömböt csillogó gyűrűk rajzolják ki, hogy a hörcsög látsszon.
    private static func glassBall() -> SolidMesh {
        var m = SolidMesh()
        for n in [V3(1, 0, 0.3), [0, 1, 0.12]] { m.ring(.zero, normal: n, radius: 0.215, thickness: 0.0045, glass) }
        m.ring([0, 0, -0.02], normal: [0, 0, 1], radius: 0.215, thickness: 0.008, glass)
        return m
    }

    private static func cow() -> SolidMesh {
        var m = SolidMesh()
        let hide = Paint(0xF4F0E8, rough: 0.8), black = Paint(0x26242A, rough: 0.8), hoof = Paint(0x4A3A30, rough: 0.6), pink = Paint(0xF0A0A8, rough: 0.6)
        m.blob([.ball([0, 0, 0], 0.30, stretch: [1.55, 1, 0.95], hide), .ball([0.30, 0.06, 0], 0.24, hide), .ball([-0.28, 0.04, 0], 0.25, hide),
                .ball([-0.22, 0.16, 0.17], 0.15, stretch: [1.2, 0.9, 0.7], black), .ball([0.18, -0.02, 0.24], 0.11, stretch: [1.1, 1.2, 0.6], black),
                .ball([0.08, 0.25, -0.02], 0.12, stretch: [1.4, 0.6, 1.2], black), .ball([-0.42, -0.07, 0.14], 0.09, black),
                .limb([0.36, 0.08, 0], [0.55, 0.20, 0], 0.15, 0.12, hide)], blend: 0.045, cell: 0.022)
        m.ball([-0.14, -0.28, 0.02], [0.13, 0.08, 0.11], pink)
        for x in [Float(-0.18), -0.11] { m.ball([x, -0.36, 0.06], [0.022, 0.035, 0.022], pink, rows: 8, columns: 10) }
        // Lelógó, lebegő lábak.
        for (x, z, swing) in [(Float(0.30), Float(0.14), Float(0.16)), (0.27, -0.14, 0.02), (-0.33, 0.15, -0.14), (-0.30, -0.15, -0.02)] {
            m.tube([[x, -0.12, z], [x + swing * 0.5, -0.34, z * 1.15], [x + swing, -0.50, z * 1.2]], [0.085, 0.055, 0.048], hide, sides: 12)
            m.ball([x + swing * 1.08, -0.535, z * 1.2], [0.058, 0.045, 0.058], hoof)
        }
        m.tube([[-0.66, 0.14, 0], [-0.86, 0.26, 0.02], [-0.92, 0.10, 0.04], [-0.99, 0.02, 0.05]], [0.024, 0.018, 0.015, 0.012], hide, sides: 8)
        m.ball([-1.03, -0.02, 0.05], [0.07, 0.05, 0.045], black)
        return m
    }

    /// A fej az origó körül, +z felé néz; körülötte az üvegsisak gyűrűi.
    private static func cowHead() -> SolidMesh {
        var m = SolidMesh()
        let hide = Paint(0xF4F0E8, rough: 0.8), black = Paint(0x26242A, rough: 0.8), pink = Paint(0xF3AAB0, rough: 0.55), horn = Paint(0xE8D3A0, rough: 0.35)
        m.blob([.ball([0, 0.04, 0], 0.17, stretch: [1, 1.08, 0.9], hide), .ball([-0.09, 0.09, 0.07], 0.085, black), .ball([0, -0.075, 0.13], 0.105, stretch: [1.25, 0.8, 0.9], pink)],
               blend: 0.04, cell: 0.012)
        for s in [Float(-1), 1] {
            m.ball([s * 0.045, -0.062, 0.232], [0.017, 0.023, 0.010], Paint(0x7A3A48, rough: 0.7), rows: 8, columns: 10)
            m.tube([[s * 0.09, 0.18, 0], [s * 0.14, 0.27, 0], [s * 0.11, 0.33, 0.01]], [0.032, 0.022, 0.006], horn, sides: 10)
            m.blob([.limb([s * 0.15, 0.09, -0.02], [s * 0.27, 0.11, -0.02], 0.052, 0.022, s < 0 ? black : hide)], blend: 0.02, cell: 0.009)
            m.ball([s * 0.22, 0.104, 0.022], [0.045, 0.022, 0.012], pink, rows: 8, columns: 10)
        }
        // Sisak: nyakgallér, keret, két fénycsík.
        m.ring([0, -0.19, -0.02], normal: [0, 1, -0.3], radius: 0.24, thickness: 0.038, Paint(0xD6DAE2, rough: 0.25, metal: 0.8))
        m.ring([0, 0.05, -0.02], normal: [0, 0, 1], radius: 0.37, thickness: 0.009, glass)
        m.ring([0, 0.05, -0.02], normal: [1, 0, 0], radius: 0.37, thickness: 0.006, glass)
        m.tube((0...5).map { i in
            let a = 1.95 + Float(i) / 5 * 0.85
            return [cos(a) * 0.32, 0.05 + sin(a) * 0.32, 0.16]
        }, [0.004, 0.012, 0.015, 0.015, 0.012, 0.004], Paint(0xF2FBFF, rough: 0.1, glow: 0.9), sides: 7)
        m.ball([0.25, -0.09, 0.22], 0.015, Paint(0xF2FBFF, rough: 0.1, glow: 0.9))
        return m
    }

    private static func cowJaw() -> SolidMesh {
        var m = SolidMesh()
        m.ball(.zero, [0.095, 0.034, 0.065], Paint(0xE58F9A, rough: 0.55))
        return m
    }

    private static func daisy() -> SolidMesh {
        var m = SolidMesh()
        m.tube([[0, 0, 0], [0.10, -0.01, 0], [0.19, 0.02, 0]], [0.010], Paint(0x4FA83E, rough: 0.7), sides: 7)
        m.blade([0.09, -0.01, 0], [0.13, -0.08, 0.01], width: 0.025, droop: 0, Paint(0x5FB846, rough: 0.6), steps: 4)
        for k in 0..<12 {
            let a = Float(k) / 12 * 2 * .pi
            m.ball([0.21 + cos(a) * 0.065, 0.02 + sin(a) * 0.065, 0], [0.033, 0.033, 0.010], Paint(0xFFFDF2, rough: 0.6, glow: 0.12), rows: 8, columns: 10)
        }
        m.ball([0.21, 0.02, 0.012], [0.042, 0.042, 0.022], Paint(0xFFC21E, rough: 0.6, glow: 0.15))
        return m
    }

    // MARK: Föld, ég

    /// Szabálytalan folt az 1 sugarú gömbön, a `way` irány körül.
    private static func patch(_ m: inout SolidMesh, _ way: V3, size: SIMD2<Float>, radius: Float, seed: Float, _ paint: Paint) {
        let c = normalize(way), u = normalize(cross(abs(c.y) > 0.95 ? [1, 0, 0] : [0, 1, 0], c)), v = cross(c, u)
        m.surface(9, 40, paint) { s, t in
            let a = t * 2 * .pi
            // A körön vett zaj a varratnál összeér.
            let edge = 0.45 + 0.8 * bumps(cos(a) * 1.7 + seed, sin(a) * 1.7 + seed) + 0.35 * bumps(cos(a) * 4 + seed * 2, sin(a) * 4)
            let out = u * cos(a) * size.x + v * sin(a) * size.y
            let p = normalize(c + out * s * edge)
            return (p * radius, p)
        }
    }

    private static let earthSize: Float = 8.6

    private static func earth() -> SolidMesh {
        var m = SolidMesh()
        m.ball(.zero, earthSize, Paint(0x1C62C4, rough: 0.35, glow: 0.14))
        var random = SplitMix64(seed: 33)
        let land = Paint(0x4E9A48, rough: 0.9, pattern: .concrete, glow: 0.10), sandy = Paint(0xB7995A, rough: 0.9, pattern: .concrete, glow: 0.10)
        let dense = Paint(0x2F7438, rough: 0.9, glow: 0.08)
        for k in 0..<13 {
            // Aranymetszéses szórás: egyenletesen a gömbön.
            let y = 0.82 - 1.64 * (Float(k) + 0.5) / 13, r = (1 - y * y).squareRoot(), a = Float(k) * 2.399
            let way: V3 = [cos(a) * r, y, sin(a) * r], wide = Float.random(in: 0.16...0.40, using: &random)
            patch(&m, way, size: [wide, wide * 0.75], radius: earthSize * 1.004, seed: Float(k) * 3.1, land)
            patch(&m, way + [0.12, 0.10, -0.05], size: [wide * 0.55, wide * 0.40], radius: earthSize * 1.008, seed: Float(k) * 5.3, k % 3 == 0 ? dense : sandy)
            patch(&m, way + [-0.20, -0.16, 0.10], size: [wide * 0.45, wide * 0.55], radius: earthSize * 1.006, seed: Float(k) * 7.7, dense)
        }
        for s in [Float(-1), 1] { patch(&m, [0, s, 0], size: [0.38, 0.38], radius: earthSize * 1.012, seed: s * 4, Paint(0xEAF4FF, rough: 0.8, glow: 0.12)) }
        return m
    }

    private static func earthClouds() -> SolidMesh {
        var m = SolidMesh(), random = SplitMix64(seed: 44)
        let puff = Paint(0xF4F8FF, rough: 1, glow: 0.16)
        for k in 0..<34 {
            let y = Float.random(in: -0.8...0.8, using: &random), a = Float.random(in: 0..<(2 * .pi), using: &random), r = (1 - y * y).squareRoot()
            let wide = Float.random(in: 0.07...0.24, using: &random)
            patch(&m, [cos(a) * r, y, sin(a) * r], size: [wide, wide * 0.22], radius: earthSize * (1.022 + Float(k % 5) * 0.0015), seed: Float(k), puff)
        }
        return m
    }

    /// Légkör: vékony kék perem.
    private static func halo() -> SolidMesh {
        var m = SolidMesh()
        m.ring(.zero, normal: [0, 0, 1], radius: earthSize * 1.035, thickness: 0.17, Paint(0x3D8FE8, rough: 1, glow: 0.75))
        return m
    }

    private static func dish() -> SolidMesh {
        var m = SolidMesh()
        for k in 0..<2 {
            let off = Float(k) * 0.025
            m.lathe([0, off, 0], [[0.02, 0], [0.35, 0.07], [0.62, 0.20], [0.82, 0.38]], k == 0 ? steel : white, columns: 40)
        }
        m.ring([0, 0.39, 0], radius: 0.82, thickness: 0.035, steel)
        for k in 0..<3 {
            let a = Float(k) * 2.094
            m.rod([cos(a) * 0.62, 0.22, sin(a) * 0.62], [0, 0.72, 0], 0.014, steel)
        }
        m.ball([0, 0.74, 0], 0.085, Paint(0xFF7A4A, rough: 0.3, glow: 0.8))
        return m
    }

    /// Hullócsillag: fej az origóban, csóva +x, +y felé.
    private static func meteor() -> SolidMesh {
        var m = SolidMesh()
        m.ball(.zero, 0.34, Paint(0xFFF4D0, rough: 0.5, glow: 2.4))
        m.tube([[0.1, 0.06, 0], [1.6, 1.0, 0], [3.4, 2.1, 0], [5.4, 3.35, 0]], [0.26, 0.16, 0.08, 0.01], Paint(0xFFB56A, rough: 0.8, glow: 1.1), sides: 8, smooth: 2)
        return m
    }

    private static func satellite() -> SolidMesh {
        var m = SolidMesh()
        m.box(.zero, [0.7, 0.7, 0.7], gold, round: 0.1)
        for s in [Float(-1), 1] {
            m.rod([s * 0.3, 0, 0], [s * 0.7, 0, 0], 0.07, steel)
            for k in 0..<3 { m.box([s * (0.95 + Float(k) * 0.52), 0, 0], [0.48, 0.74, 0.07], Paint(0x2B55B8, rough: 0.2, metal: 0.5, glow: 0.1), round: 0.02) }
        }
        m.ball([0, 0.52, 0], [0.30, 0.10, 0.30], white)
        return m
    }

    // MARK: Mozgás

    private typealias Put = (Part, simd_float4x4) -> Void
    private typealias Add = ([SolidInstance]) -> Void

    static func pose(_ now: LandMoment) -> [SolidInstance] {
        var all = [SolidInstance(part: Part.land.rawValue)]
        func put(_ part: Part, _ model: simd_float4x4) { all.append(SolidInstance(part: part.rawValue, model: model)) }
        func add(_ more: [SolidInstance]) { all += more }
        put(.plants, matrix_identity_float4x4)
        sky(now, put)
        baseScene(now, put, add)
        hamsterScene(now, put, add)
        cowScene(now, put, add)
        return all
    }

    /// A Föld lassan forog, a felhői kicsit gyorsabban; műhold úszik el, az antenna keres, viharban lágy meteorhullás.
    private static func sky(_ now: LandMoment, _ put: Put) {
        let calm: Float = now.isCalm ? 0.35 : 1, time = now.time * Double(calm)
        let tilt = move(earthSpot) * turnZ(0.38) * turnX(0.15)
        put(.earth, tilt * turnY(Float((time / 150).truncatingRemainder(dividingBy: 1)) * 2 * .pi))
        put(.clouds, tilt * turnY(Float((time / 95).truncatingRemainder(dividingBy: 1)) * 2 * .pi + 1))
        put(.halo, move(earthSpot) * aim(from: earthSpot, to: [0, 1.5, 6]))

        put(.dish, move(-4.9, 1.6, -7.4) * turnY(0.7 * swing(time, 23)) * turnX(0.75 + 0.15 * swing(time, 11)) * turnZ(-0.2))

        // A műhold átúszik, majd a látómező fölött tér vissza.
        let s = loop(time, every: 70, delay: -20)
        let sx: Float = s < 50 ? -46 + 92 * s / 50 : 46 - 92 * ease(52, 68, s)
        put(.satellite, move(sx, 17 + sx * 0.04 + 22 * during(s, 50, 70, soft: 3), -80) * turnY(0.5) * turnZ(0.18 + 0.05 * swing(time, 9)) * grow(1.1))

        for k in 0..<7 {
            // Esés 8 mp-ig, utána összehúzva visszacsúszik a kiindulópontra.
            let t = loop(time, every: 14, delay: Double(k) * 2.1)
            let fall: Float = t < 8 ? t / 8 : 1 - ease(8, 14, t)
            let from: V3 = [-30 + Float((k * 37) % 70), 30 + Float(k % 3) * 3, -110]
            let size = max(0.001, now.mood * during(t, 0, 8, soft: 1.4) * (0.6 + 0.1 * Float(k % 4)))
            put(.meteor, move(from + V3(-22, -14, 0) * fall) * grow(size))
        }
    }

    private static let cheeseHome: V3 = [1.58, 0.0, -0.92]

    /// Merre néz a holdjáró kamerája: −1 balra, +1 jobbra, 0 fölfelé a csészealjra.
    private static func gazeSide(_ t: Float) -> Float {
        let keys: [(Float, Float)] = [(0, -1), (4, 1), (8.6, 0), (22.5, 1), (30.5, -1), (34.5, 1), (38.5, -1)]
        var value = keys[keys.count - 1].1
        for (at, next) in keys { value += (next - value) * ease(at, at + 0.9, t) }
        return value
    }

    /// 42 mp: a holdjáró nézelődik, az űrlények mindig a háta mögött bukkannak fel. 9-nél jön a csészealj a sajtért, 11-nél odagurul a holdjáró,
    /// 13-tól a sugár azt kapja fel, 14–18 között pörög (a lények kibújnak bámulni), 20-ra leteszi, és elmenekül. 24-nél az űrlény elcsapja
    /// a sajtot, rágja; 30,5-nél a kamera odanéz, csak a hűlt helyét látja; 36,5-nél a lény visszaköpi.
    private static func baseScene(_ now: LandMoment, _ put: Put, _ add: Add) {
        let t = loop(now.time, every: 42, delay: -3), calm: Float = now.isCalm ? 0.4 : 1

        // A holdjáró helye.
        let drive = ease(10.2, 12.8, t) - ease(20.6, 23.5, t)
        let lift = ease(13.2, 15.2, t) - ease(17.9, 20.0, t)
        let spin = 2 * .pi * (ease(13.6, 17.6, t)) * (now.isCalm ? 0 : 1)
        let x: Float = 2.05 - 0.37 * drive
        let y = surface(x, -1.33) * 0.5 + lift * (0.92 + 0.05 * swing(now.time, 1.7) * calm)
        let tumble = lift * calm * 0.16
        let base = move(x, y + 0.14, -1.33) * turnY(spin) * turnZ(tumble * swing(now.time, 2.1)) * turnX(tumble * swing(now.time, 2.7)) * move(0, -0.14, 0) * grow(1.18)
        put(.rover, base)
        let roll = -x / 0.094 + lift * 6
        for wx in [Float(-0.21), 0, 0.21] {
            for wz in [Float(-0.2), 0.2] { put(.wheel, base * move(wx, 0.092, wz) * turnZ(roll)) }
        }

        // A fej: jobbra-balra néz; a sajt hűlt helyén tanácstalanul billeg, emelés közben fölfelé, riadtan néz.
        let side = gazeSide(t), sky = during(t, 8.8, 13.6, soft: 0.6), puzzled = during(t, 31.2, 34.2, soft: 0.5)
        let dizzy = during(t, 19.6, 23.5, soft: 0.6)
        let head = base * move(0.13, 0.50, 0) * turnY(side * 0.85 + dizzy * 0.5 * swing(now.time, 0.9) * calm)
            * turnX(-0.45 * sky + 0.22 * puzzled) * turnZ(0.28 * puzzled * swing(now.time, 2.2) + 0.18 * dizzy * swing(now.time, 1.3) * calm)
        put(.roverHead, head)
        let place = head.place
        let ahead = head * V4(0, 0.02, 1.5, 1)
        var look: V3 = [ahead.x, ahead.y, ahead.z]
        look += (V3(1.7, 2.1, -1.2) - look) * sky
        look += (cheeseHome - look) * puzzled
        let wide = 1 + 0.18 * max(puzzled, sky)
        add(Gaze(ball: Part.eye.rawValue, pupil: Part.pupil.rawValue, radius: 0.046)
            .pose(head, [[-0.062, 0.078, 0.072], [0.062, 0.078, 0.072]], target: simd_mix(look, place + [0, 0, 2], V3(repeating: lift)),
                  blink: max(blinking(now.time, every: 3.7), dizzy * 0.45), wide: wide))

        aliens(now, t, side, lift, x, y, put, add)
        cheeseAndSaucer(now, t, put, add)
    }

    private static func aliens(_ now: LandMoment, _ t: Float, _ side: Float, _ lift: Float, _ roverX: Float, _ roverY: Float, _ put: Put, _ add: Add) {
        let calm: Float = now.isCalm ? 0.4 : 1
        // Aki felé a kamera néz, lebukik; a másik kibújik. Emelés közben mindketten bámulnak.
        let watching = during(t, 14.0, 18.9, soft: 0.5)
        let eating = during(t, 24.2, 30.4, soft: 0.4)
        let first = max(ease(0.15, 1.0, side), watching)
        let second = max(ease(0.15, 1.0, -side), watching)
        for (k, spot, out, size) in [(0, craterA, max(first, eating * ease(-0.4, 0.3, side)), Float(1.08)), (1, craterB, second, 0.94)] {
            let bob = swing(now.time, 2.3, Double(k) * 0.4) * 0.012 * calm
            let chew = k == 0 ? during(t, 26.4, 29.8, soft: 0.3) : 0
            let y = -0.55 + 0.72 * out + bob + 0.02 * chew * swing(now.time, 0.5)
            let at = spot + [0, y, 0]
            var target = simd_mix(V3(spot.x - 1, 0.7, 3), now.focus, V3(repeating: now.attention))
            target += (V3(roverX, roverY + 0.6, -1.33) - target) * max(watching, during(t, 30.8, 35, soft: 0.5))
            if k == 0 { target += (cheeseHome - target) * during(t, 22.8, 25.4, soft: 0.5) }
            let yaw = max(-0.6, min(0.6, (target.x - at.x) * 0.22))
            let squash = 1 + swing(now.time, 1.9, Double(k) * 0.3) * 0.02 + chew * 0.07 * swing(now.time, 0.5)
            let body = move(at) * turnY(yaw) * turnZ((k == 0 ? -1 : 1) * 0.10 + swing(now.time, 3.4, Double(k)) * 0.09 * calm) * grow([size * squash, size * (2 - squash), size])
            put(.alien, body)
            add(Gaze(ball: Part.eye.rawValue, pupil: Part.pupil.rawValue, radius: 0.046)
                .pose(body, [[-0.062, 0.042, 0.132], [0.062, 0.042, 0.132], [0, 0.150, 0.088]], target: target,
                      blink: max(blinking(now.time, every: 3.3, delay: Double(k) * 1.2), chew * 0.75), wide: 1 + watching * 0.2))
        }
    }

    private static func cheeseAndSaucer(_ now: LandMoment, _ t: Float, _ put: Put, _ add: Add) {
        let calm: Float = now.isCalm ? 0.4 : 1
        // A sajt: otthon áll, az űrlény elcsapja, rágja, majd visszaköpi.
        let mouth = craterA + [0.02, 0.10, 0.22]
        var cheese = cheeseHome + [0, surface(cheeseHome.x, cheeseHome.z), 0], size: Float = 1.05, turn: Float = -0.25
        if t >= 24.6 && t < 26.0 {
            let k = ease(24.6, 26.0, t)
            cheese = arc(cheese, mouth, k, lift: 0.75)
            turn += 2 * .pi * k
            size = 1.05 - 0.2 * k
        } else if t >= 26.0 && t < 36.6 {
            // A lénnyel együtt bukik le és jön fel.
            let out = max(ease(0.15, 1.0, gazeSide(t)), during(t, 24.2, 30.4, soft: 0.4) * ease(-0.4, 0.3, gazeSide(t)))
            let down = (1 - out) * 0.72 * (1 - ease(35.8, 36.6, t))
            cheese = mouth + [0, -down + 0.015 * swing(now.time, 0.5) * during(t, 26.4, 29.8, soft: 0.3), 0]
            size = 0.85 - 0.22 * ease(27, 29.5, t)
        } else if t >= 36.6 && t < 38.4 {
            let k = (t - 36.6) / 1.8
            cheese = arc(mouth, cheese, k, lift: 1.0)
            turn -= 2 * .pi * k
            size = 0.63 + 0.42 * ease(0, 1, k)
        }
        put(.cheese, move(cheese) * turnY(turn) * grow(size))
        // Az űrlény hosszú nyelve: kinyúlik a sajtért, és azzal együtt húzódik vissza.
        let home = cheeseHome + [0, surface(cheeseHome.x, cheeseHome.z) + 0.09, 0], lips = craterA + [0.01, 0.09, 0.16]
        let tip = t < 24.6 ? lips + (home - lips) * ease(23.9, 24.6, t) : (t < 26.0 ? cheese + [0, 0.07, 0] : lips)
        let length = simd_length(tip - lips), way = length > 0.01 ? tip - lips : home - lips
        let thick = max(0.001, ease(0.15, 0.4, length))
        put(.tongue, move(lips) * reach(way) * turnX(.pi) * grow([thick, max(0.001, length), thick]))

        // A csészealj a képen kívülről érkezik, a sajt fölé áll, majd riadtan elszáll.
        let away: V3 = [5.2, 4.3, -1.4], over: V3 = [1.72, 2.05, -1.28], flee: V3 = [3.3, 4.6, -2.0]
        var place = away
        if t < 9 { place = away }
        else if t < 11.6 { place = arc(away, over, ease(9, 11.6, t), lift: -0.35) }
        else if t < 20.3 { place = over }
        else if t < 23 { place = arc(over, flee, ease(20.3, 23, t), lift: 0.15) }
        else { place = flee + (away - flee) * ease(24, 30, t) }
        let scared = during(t, 17.2, 21.5, soft: 0.5)
        place.x += 0.045 * swing(now.time, 0.42) * scared * calm
        place.y += 0.035 * swing(now.time, 2.4) * calm
        let bank = 0.22 * during(t, 9, 11.6, soft: 1) - 0.3 * during(t, 20.3, 23, soft: 0.9) + 0.07 * swing(now.time, 3.1) * calm
        let ship = move(place) * turnZ(bank) * turnX(0.14)
        put(.saucer, ship)
        put(.saucerLamps, ship * turnY(Float((now.time * Double(calm) / 5).truncatingRemainder(dividingBy: 1)) * 2 * .pi))

        // A pilóta: kicsi űrlény a buborékban.
        let pilot = ship * move(0, 0.195 + 0.03 * scared, 0.02) * grow(0.78)
        put(.alien, pilot)
        let target: V3 = [1.7, simd_mix(0.2, 1.0, ease(13.2, 15.2, t)), -0.6]
        add(Gaze(ball: Part.eye.rawValue, pupil: Part.pupil.rawValue, radius: 0.046)
            .pose(pilot, [[-0.062, 0.042, 0.132], [0.062, 0.042, 0.132], [0, 0.150, 0.088]], target: simd_mix(now.focus, target, V3(repeating: during(t, 9, 21, soft: 1))),
                  blink: blinking(now.time, every: 4.7, delay: 2), wide: 1 + 0.3 * scared))

        // Sugár: álló gyűrűk, amelyeken alulról fölfelé fut a hullám.
        let beam = during(t, 11.6, 20.2, soft: 0.6)
        for k in 0..<7 {
            let s = Float(k) / 7
            let y = place.y - 0.16 - (place.y - 0.30) * (1 - s)
            let wave = 1 + 0.14 * swing(now.time, 1.1, -Double(k) / 7)
            put(.beam, move(place.x, y, place.z) * turnZ(bank * 0.4) * grow(max(0.001, (0.46 - 0.27 * s) * wave * beam)))
        }
    }

    /// 19 mp: a hörcsög előregurul, körülnéz, visszagurul, 7-nél nagyot ugrik a kupola tetejére, onnan visszapattan, még kettőt szökken.
    private static func hamsterScene(_ now: LandMoment, _ put: Put, _ add: Add) {
        let t = loop(now.time, every: 19, delay: -1.5), calm: Float = now.isCalm ? 0.45 : 1
        let r: Float = 0.215
        let start: V3 = [-2.20, r, -1.05], near: V3 = [-1.58, r, -0.85], top = dome + [0, domeRadius * 1.09 + r, 0], land: V3 = [-1.72, r, -1.35]
        var p = start, extra: Float = 0
        if t < 3.6 { p = start + (near - start) * ease(0.4, 3.6, t) }
        else if t < 5.0 { p = near }
        else if t < 6.8 { p = near + (start - near) * ease(5.0, 6.8, t) }
        else if t < 9.6 { let k = (t - 6.8) / 2.8; p = arc(start, top, k, lift: 0.85 * calm); extra = -2 * .pi * k }
        else if t < 12.2 { let k = (t - 9.6) / 2.6; p = arc(top, land, k, lift: 0.75 * calm); extra = -2 * .pi - 2 * .pi * k }
        else if t < 13.8 { p = arc(land, land + [0.28, 0, 0.1], (t - 12.2) / 1.6, lift: 0.55 * calm) }
        else if t < 14.8 { p = arc(land + [0.28, 0, 0.1], land + [0.40, 0, 0.14], t - 13.8, lift: 0.22 * calm) }
        else { p = land + [0.40, 0, 0.14] + (start - land - [0.40, 0, 0.14]) * ease(15.4, 18.6, t) }
        // Pattanáskor belapul.
        var squash: Float = 0
        for at in [Float(9.6), 12.2, 13.8, 14.8] { squash += during(t, at - 0.14, at + 0.24, soft: 0.14) }
        p.y -= squash * 0.035
        let body = move(p) * grow([1 + squash * 0.12, 1 - squash * 0.16, 1 + squash * 0.12]) * grow(1.18)
        // A gömb gurul, a hörcsög közben nagyjából talpon marad.
        put(.ball, body * turnZ(-(p.x - start.x) / r + extra))
        let flying = during(t, 6.9, 12.2, soft: 0.5)
        var target = simd_mix(V3(0.2 + swing(now.time, 7) * 1.5, 0.8, 4), now.focus, V3(repeating: now.attention))
        target += (V3(dome.x, 0.3, 2) - target) * flying
        let run = during(t, 0.5, 3.6, soft: 0.4) + during(t, 15.4, 18.6, soft: 0.4)
        let h = body * turnY(max(-0.4, min(0.4, (target.x - p.x) * 0.15))) * turnZ(flying * 0.35 * swing(now.time, 1.3) * calm + run * 0.10 * swing(now.time, 0.45) * calm)
            * grow(1.12 + 0.012 * swing(now.time, 1.4))
        put(.hamster, h)
        add(Gaze(ball: Part.hamsterEye.rawValue, pupil: Part.hamsterPupil.rawValue, radius: 0.034)
            .pose(h, [[-0.045, 0.032, 0.110], [0.045, 0.032, 0.110]], target: target, blink: max(blinking(now.time, every: 3.9, delay: 0.7), min(1, squash)), wide: 1 + 0.2 * flying))
        // Orr, fogak, mancsok: a bundából kiáll.
        put(.hamsterPupil, h * move(0, -0.012, 0.141) * grow([0.85, 0.65, 1]))
        for s in [Float(-1), 1] {
            put(.hamsterEye, h * move(s * 0.011, -0.043 - 0.006 * flying, 0.137) * grow([0.3, 0.48, 0.2]))
            let step = run * 0.014 * swing(now.time, 0.3, s > 0 ? 0.5 : 0)
            put(.hamsterPupil, h * move(s * 0.055, -0.092 + step, 0.095) * grow([1.2, 0.8, 1]))
        }
    }

    /// 42 mp: a tehén balról jobbra lebeg, lassan billegve; egy százszorszép sodródik elé, 16-nál bekapja, és azzal a szájában rágcsál tovább.
    private static func cowScene(_ now: LandMoment, _ put: Put, _ add: Add) {
        let t = loop(now.time, every: 42, delay: 11.5), calm: Float = now.isCalm ? 0.35 : 1
        // Kint a képen kívül, magasan megy vissza.
        let x: Float = t < 31 ? -8.0 + 16 * t / 31 : 8.0 - 16 * ease(31.8, 41.5, t)
        let y = 3.32 + 0.22 * swing(now.time, 7.3) * calm + 7 * during(t, 30.6, 42, soft: 1.4)
        let body = move(x, y, -7.2) * turnY(-0.22) * turnZ(0.16 * swing(now.time, 11) * calm + 0.05) * grow(1.08)
        put(.cow, body)
        let glance = during(t, 13, 24, soft: 1.5)
        let neck = body * V4(0.70, 0.28, 0.08, 1)
        let head = move(neck.x, neck.y, neck.z) * turnY(0.45 - 0.35 * glance + 0.08 * swing(now.time, 5) * calm) * turnZ(0.08 * swing(now.time, 4.1) * calm - 0.04) * grow(1.12)
        put(.cowHead, head)
        // Kérődzés: az alsó állkapocs lassan körbejár.
        let chew = swing(now.time, 1.3), slide = swing(now.time, 1.3, 0.25)
        put(.cowJaw, head * move(0.022 * slide * calm, -0.158 - 0.012 * chew * calm - 0.028 * during(t, 15.2, 16.6, soft: 0.5), 0.152))
        let mouth = head * V4(0.015, -0.12, 0.235, 1)
        let bite = ease(14.6, 16.2, t) * (1 - ease(33, 36, t))
        let float: V3 = [neck.x + 1.0 - 0.45 * (ease(6, 14.4, t) - ease(33, 36, t)), neck.y + 0.05 + 0.10 * swing(now.time, 3.7) * calm, neck.z + 0.45]
        let flower = arc(float, [mouth.x, mouth.y, mouth.z], bite, lift: 0.12)
        let loose = 1 - bite
        put(.daisy, move(flower) * turnZ(loose * (0.5 + 0.5 * swing(now.time, 4.5)) - bite * (0.28 + 0.14 * chew * calm)) * grow(1.3))
        var target = simd_mix(V3(x * 0.3, 1.2, 4), now.focus, V3(repeating: now.attention * 0.7))
        target += (flower - target) * during(t, 8, 15.8, soft: 1)
        // Falatozás után elégedetten hunyorít.
        add(Gaze(ball: Part.cowEye.rawValue, pupil: Part.cowPupil.rawValue, radius: 0.058)
            .pose(head, [[-0.072, 0.072, 0.142], [0.072, 0.072, 0.142]], target: target,
                  blink: max(blinking(now.time, every: 5.3, delay: 1.4), during(t, 16.8, 20, soft: 0.6) * 0.85)))
    }
}
