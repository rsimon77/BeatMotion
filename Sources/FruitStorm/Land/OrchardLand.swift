import BeatCore
import simd
import SolidKit

/// Nyári gyümölcsöskert. Bal oldalt a bárányok sorban átugranak a kerítésen, a kövér ötödik fennakad, és alulról tolják át.
/// Jobb oldalt a kérődző tehén orrára méh száll: bandzsít, tüsszent, a virág szirmai szétrepülnek. A sündisznó hátára addig
/// potyog az alma, míg csak egy almakupac sétál el. A szemüveges vakond lyukába épp alma pottyan, és almacsutkás fejjel bújik elő.
enum OrchardLand: Land {
    static func look(_ mood: Float) -> LandLook {
        // A nap elöl, balról, magasan süt: a szereplők arca fényben van, az árnyékok hátra dőlnek.
        let calm = LandLook(sun: [-0.45, 0.68, 0.58], sunColor: [1.0, 0.91, 0.74], strength: 0.98, disc: 0, zenith: [0.09, 0.27, 0.68], horizon: [0.52, 0.72, 0.90],
                            clouds: 0.50, cloudColor: [0.92, 0.93, 0.98], cloudSpeed: 0.010, fog: [0.54, 0.70, 0.82], fogDensity: 0.0065, blur: 1.5, wind: 0.05)
        let storm = LandLook(sun: [-0.45, 0.68, 0.58], sunColor: [0.80, 0.82, 0.90], strength: 0.62, disc: 0, zenith: [0.07, 0.10, 0.19], horizon: [0.27, 0.34, 0.42],
                             clouds: 0.96, cloudColor: [0.30, 0.33, 0.42], fog: [0.25, 0.31, 0.37], fogDensity: 0.010, blur: 1.6)
        return .mix(calm, storm, mood)
    }

    private enum Part: Int, CaseIterable {
        case land, crown, branchLeaves, tuft, lowTuft, daisy, poppy, bluebell
        case wool, sheepHead, sheepLeg, sheepTail, sheepEye, sheepPupil
        case cow, cowNeck, cowHead, cowJaw, cowEar, cowTail, cowEye, cowPupil, stem, petal, flowerEye
        case bee, beeWing
        case hedgehog, hedgehogFoot, hogEye, hogPupil, apple, core
        case mole, moleGlasses, molePaw, moleEye, molePupil
        case sails, butterflyBody, wingOrange, wingBlue, wingYellow, bird, birdWing
    }

    // MARK: Hálók

    static func parts() -> [SolidPart] {
        Part.allCases.map { part in
            switch part {
            case .land: SolidPart(mesh: ground())
            case .crown: SolidPart(mesh: crown(), sway: 0.05)
            case .branchLeaves: SolidPart(mesh: branchLeaves(), sway: 0.012)
            case .tuft: SolidPart(mesh: .tuft(height: 0.34, blades: 26, color: 0x5E9136, seed: 11), sway: 1.0)
            case .lowTuft: SolidPart(mesh: .tuft(height: 0.13, blades: 12, color: 0x7DAA42, seed: 12), sway: 0.8)
            case .daisy: SolidPart(mesh: flower(0xFFFBF0, heart: 0xFFC21A, petals: 11, height: 0.19), sway: 1.2)
            case .poppy: SolidPart(mesh: flower(0xE8402C, heart: 0x2A1712, petals: 5, height: 0.23), sway: 1.4)
            case .bluebell: SolidPart(mesh: flower(0x8A63D8, heart: 0xF6D94A, petals: 6, height: 0.16), sway: 1.2)
            case .wool: SolidPart(mesh: wool(), fur: 0.022)
            case .sheepHead: SolidPart(mesh: sheepHead())
            case .sheepLeg: SolidPart(mesh: sheepLeg())
            case .sheepTail: SolidPart(mesh: sheepTail(), fur: 0.018)
            case .sheepEye: SolidPart(mesh: eyeball(0.042))
            case .sheepPupil: SolidPart(mesh: pupil(0.042))
            case .cow: SolidPart(mesh: cowBody())
            case .cowNeck: SolidPart(mesh: cowNeck())
            case .cowHead: SolidPart(mesh: cowHead())
            case .cowJaw: SolidPart(mesh: cowJaw())
            case .cowEar: SolidPart(mesh: cowEar())
            case .cowTail: SolidPart(mesh: cowTail())
            case .cowEye: SolidPart(mesh: eyeball(0.056))
            case .cowPupil: SolidPart(mesh: pupil(0.056))
            case .stem: SolidPart(mesh: stem())
            case .petal: SolidPart(mesh: petal())
            case .flowerEye: SolidPart(mesh: flowerHeart())
            case .bee: SolidPart(mesh: bee())
            case .beeWing: SolidPart(mesh: beeWing())
            case .hedgehog: SolidPart(mesh: hedgehog())
            case .hedgehogFoot: SolidPart(mesh: hedgehogFoot())
            case .hogEye: SolidPart(mesh: eyeball(0.032))
            case .hogPupil: SolidPart(mesh: pupil(0.032))
            case .apple: SolidPart(mesh: apple())
            case .core: SolidPart(mesh: core())
            case .mole: SolidPart(mesh: mole())
            case .moleGlasses: SolidPart(mesh: moleGlasses())
            case .molePaw: SolidPart(mesh: molePaw())
            case .moleEye: SolidPart(mesh: eyeball(0.034))
            case .molePupil: SolidPart(mesh: pupil(0.034))
            case .sails: SolidPart(mesh: sails())
            case .butterflyBody: SolidPart(mesh: butterflyBody())
            case .wingOrange: SolidPart(mesh: butterflyWing(0xFF9326))
            case .wingBlue: SolidPart(mesh: butterflyWing(0x45A8F0))
            case .wingYellow: SolidPart(mesh: butterflyWing(0xFFD933))
            case .bird: SolidPart(mesh: bird())
            case .birdWing: SolidPart(mesh: birdWing())
            }
        }
    }

    /// Mint a `Gaze` hálói, de ritkábban: tizennyolc szem ne vigye el a háromszögkeretet.
    private static func eyeball(_ radius: Float) -> SolidMesh {
        var m = SolidMesh()
        m.ball(.zero, V3(repeating: radius), Paint(0xFBFAF4, rough: 0.08), rows: 12, columns: 18)
        return m
    }

    private static func pupil(_ radius: Float) -> SolidMesh {
        var m = SolidMesh()
        m.ball(.zero, [radius * 0.55, radius * 0.55, radius * 0.28], Paint(0x07070A, rough: 0.05), rows: 10, columns: 14)
        m.ball([-radius * 0.18, radius * 0.20, radius * 0.24], V3(repeating: radius * 0.13), Paint(0xFFFFFF, rough: 0.2, glow: 0.5), rows: 6, columns: 8)
        return m
    }

    // MARK: Táj

    private static let white = Paint(0xF4F0E6, rough: 0.75), black = Paint(0x26211F, rough: 0.6), pink = Paint(0xF0A0A0, rough: 0.55)
    private static let trunk = Paint(0x7A5638, rough: 0.95, pattern: .bark), timber = Paint(0xB08258, rough: 0.85, pattern: .wood)

    /// A szereplők környéke sík, hátrébb dombok emelkednek.
    private static func height(_ x: Float, _ z: Float) -> Float {
        let near = ease(-7, -15, z) * (bumps(x * 0.13 + 3, z * 0.11) * 0.9)
        let far = ease(-17, -34, z) * (0.3 + 3.4 * bumps(x * 0.065 + 9, z * 0.05)) * (0.55 + 0.45 * ease(4, 16, abs(x)))
        let ridge = ease(-45, -80, z) * (3 + 9 * bumps(x * 0.028 + 1, z * 0.02))
        return near + far + ridge
    }

    private static func ground() -> SolidMesh {
        var m = SolidMesh()
        m.terrain(x: -100...100, near: 4.5, far: -140, rows: 100, columns: 160, { x, z in
            var paint = Paint(0x76A83E, rough: 0.95, pattern: .grass)
            let patch = bumps(x * 0.7, z * 0.7)
            paint.color *= 0.82 + 0.34 * patch
            if z < -13 {
                // Távol parcellák: lekaszált, érett és zöld táblák váltakoznak.
                let field = bumps((x + z * 0.4) * 0.11 + 5, (z - x * 0.2) * 0.09)
                let gold = ease(0.56, 0.62, field), dark = ease(0.42, 0.36, field), stripe = 1 + 0.12 * sin((x * 0.8 + z * 0.5) * 3.2)
                paint.color += (Paint.linear(0xC9B14E) * stripe - paint.color) * gold * ease(-13, -17, z)
                paint.color *= 1 - 0.40 * dark
            }
            return paint
        }, height: height)
        // Kitaposott ösvény a pajta felé.
        for i in 0..<46 {
            let t = Float(i) / 45, z = -5.2 - 7.5 * t, x = -0.6 - 5.2 * t * t + 0.5 * sin(t * 5)
            m.ball([x, height(x, z) - 0.005, z], [0.30, 0.018, 0.22], Paint(0xB89466, rough: 0.98, pattern: .sand), rows: 6, columns: 14)
        }
        var random = SplitMix64(seed: 21)
        fence(&m, from: [-9.5, -4.7], to: [-1.9, -4.9], posts: 12)
        fence(&m, from: [2.0, -4.9], to: [9.5, -4.6], posts: 12)
        // Az ugrókerítés: átlósan áll, hogy szemből is látsszon.
        fence(&m, from: [jumpEnds.0.x, jumpEnds.0.y], to: [jumpEnds.1.x, jumpEnds.1.y], posts: 5)

        // Almafák törzse.
        for spot in orchard {
            let base: V3 = [spot.x, height(spot.x, spot.z), spot.z], s = spot.size
            m.tube([base + [0, -0.1, 0], base + [0.04, 0.45, 0] * s, base + [-0.02, 0.95, 0] * s, base + [0.02, 1.45, 0] * s], [0.17 * s, 0.12 * s, 0.10 * s, 0.08 * s], trunk, sides: 10, smooth: 3)
            for way in [V3(-0.55, 1.75, 0.1), [0.5, 1.8, -0.1], [0.05, 2.0, 0.3]] {
                m.tube([base + [0, 1.05, 0] * s, base + way * s], [0.07 * s, 0.025 * s], trunk, sides: 7, smooth: 2)
            }
        }
        // Lehullott almák a fák alatt.
        for spot in orchard.prefix(4) {
            for _ in 0..<7 {
                let x = spot.x + Float.random(in: -0.9...0.9, using: &random), z = spot.z + Float.random(in: -0.5...0.8, using: &random)
                m.ball([x, height(x, z) + 0.05, z], V3(repeating: 0.055), Paint(0xD8302A, rough: 0.3), rows: 7, columns: 10)
            }
        }
        // Előlógó ágak a két felső sarokban.
        for s in [Float(-1), 1] {
            m.tube([[s * 3.75, 1.7, -0.7], [s * 3.1, 2.55, -0.55], [s * 2.3, 2.62, -0.4], [s * 1.75, 2.50, -0.3]], [0.10, 0.065, 0.04, 0.014], trunk, sides: 9)
            m.tube([[s * 2.7, 2.60, -0.47], [s * 2.35, 2.85, -0.6], [s * 1.9, 2.92, -0.65]], [0.03, 0.018, 0.008], trunk, sides: 7)
        }

        // Kocsányágak, amelyekről a pottyanó almák lógnak.
        for (x, y) in [(Float(2.15), Float(2.45)), (1.95, 2.40), (1.74, 2.33), (2.3, 2.32), (-1.64, 2.36)] {
            m.tube([[x + (x < 0 ? -0.08 : 0.08), 2.58, -0.4], [x, y + 0.13, x < 0 ? -0.22 : -0.3]], [0.012, 0.005], trunk, sides: 6, smooth: 1)
        }

        barn(&m, at: [-6.4, height(-6.4, -13), -13])
        // Szénabálák a pajta előtt és jobbra.
        let hay = Paint(0xD9B455, rough: 0.95, pattern: .weave)
        for (x, z, a, s) in [(Float(-4.0), Float(-9.6), Float(0.3), Float(1)), (-5.1, -10.0, -0.2, 1), (3.3, -7.0, -0.5, 0.9), (5.6, -9.0, 0.6, 1.1), (1.9, -12.5, 0.2, 1.1)] {
            var bale = SolidMesh()
            bale.lathe([0, -0.4, 0], [[0, 0], [0.40, 0.0], [0.45, 0.08], [0.45, 0.72], [0.40, 0.80], [0, 0.80]], hay, columns: 28)
            for r in [Float(0.12), 0.24, 0.35] { bale.ring([0, 0.402, 0], radius: r, thickness: 0.014, Paint(0xB88F3A, rough: 0.95)) }
            for y in [Float(0)] { bale.ring([0, y, 0], radius: 0.452, thickness: 0.011, Paint(0x8C6A2C, rough: 0.9)) }
            m.add(bale, at: move(x, height(x, z) + 0.42 * s, z) * turnY(a) * turnX(.pi / 2) * grow(s))
        }
        hive(&m, at: [-3.25, 0, -3.95])

        // Szélmalom a jobb oldali dombon.
        let foot = mill
        m.lathe(foot, [[1.05, -0.5], [0.95, 0.2], [0.62, 3.1], [0.70, 3.2], [0, 3.2]], Paint(0xEFE4CE, rough: 0.85, pattern: .concrete), columns: 24)
        m.lathe(foot + [0, 3.2, 0], [[0.78, 0], [0.55, 0.5], [0, 0.95]], Paint(0x9C3B2C, rough: 0.7), columns: 24)
        m.box(foot + [0, 0.55, 0.93], [0.34, 0.75, 0.1], Paint(0x6A4128, rough: 0.8, pattern: .wood))
        for y in [Float(1.55), 2.35] { m.ball(foot + [0, y, 0.93 - y * 0.11], [0.13, 0.17, 0.08], Paint(0x3D5C78, rough: 0.2)) }
        m.rod(foot + [0, 3.0, 0.4], foot + [0, 3.0, 0.92], 0.10, trunk)

        // Távoli fák, sövények.
        for i in 0..<170 {
            let x = Float.random(in: -38...38, using: &random), z = Float.random(in: -44 ... -15, using: &random)
            guard abs(x - mill.x) > 2 || abs(z - mill.z) > 3, abs(x + 6.4) > 3 || z < -18 else { continue }
            let s = Float.random(in: 0.35...0.85, using: &random), y = height(x, z)
            let green = Paint([0x3E7A34, 0x56903A, 0x2F6630][i % 3], rough: 0.95, pattern: .grass)
            m.ball([x, y + s * 1.0, z], [s * 0.75, s * 0.85, s * 0.75], green, rows: 7, columns: 9)
            m.ball([x + s * 0.4, y + s * 0.75, z + s * 0.2], [s * 0.5, s * 0.55, s * 0.5], green, rows: 6, columns: 8)
            m.tube([[x, y - 0.1, z], [x, y + s * 0.5, z]], [0.09 * s], trunk, sides: 6, smooth: 1)
        }
        // Kövek, gombák az előtérben.
        for (x, z, s) in [(Float(-2.95), Float(-0.55), Float(0.16)), (-3.2, -0.3, 0.1), (3.0, -2.9, 0.2), (-1.55, -3.6, 0.12)] {
            m.boulder([x, 0.02, z], [s, s * 0.7, s], Paint(0x9A948A, rough: 0.9, pattern: .rock), seed: x)
        }
        for (x, z, s) in [(Float(-2.55), Float(0.05), Float(1)), (-2.42, -0.12, 0.7), (2.6, -0.75, 0.8), (-1.45, -3.0, 0.9)] {
            m.cylinder([x, 0, z], radius: 0.022 * s, height: 0.09 * s, Paint(0xF2E8D4, rough: 0.7))
            m.lathe([x, 0.08 * s, z], [[0.065 * s, 0], [0.055 * s, 0.03 * s], [0.03 * s, 0.05 * s], [0, 0.056 * s]], Paint(0xD8362A, rough: 0.35, pattern: .dots, scale: 0.035), columns: 18)
        }
        // Apró vadvirágok szerte a réten.
        for i in 0..<400 {
            let x = Float.random(in: -9...9, using: &random), z = Float.random(in: -10...0.9, using: &random)
            let color: UInt32 = [0xFFFFFF, 0xFFE04A, 0xF590B8, 0xB59AF0][i % 4]
            m.ball([x, 0.030, z], [0.018, 0.009, 0.018], Paint(color, rough: 0.7), rows: 4, columns: 7)
        }
        // Vakondtúrás: földhányás sötét lyukkal.
        let dirt = Paint(0x6E4A30, rough: 1, pattern: .rock)
        m.lathe(moleSpot, [[0.36, -0.01], [0.29, 0.05], [0.21, 0.105], [0.17, 0.10], [0.15, 0.015]], dirt, columns: 30)
        m.lathe(moleSpot, [[0.155, 0.016], [0, 0.018]], Paint(0x140C08, rough: 1), columns: 24)
        for _ in 0..<22 {
            let a = Float.random(in: 0..<(2 * .pi), using: &random), r = Float.random(in: 0.22...0.42, using: &random)
            m.ball(moleSpot + [cos(a) * r, 0.02 + max(0, 0.32 - r) * 0.35, sin(a) * r * 0.8], V3(repeating: Float.random(in: 0.015...0.035, using: &random)), dirt, rows: 6, columns: 9)
        }
        return m
    }

    /// Két pont között léckerítés; a pontok (x, z).
    private static func fence(_ m: inout SolidMesh, from a: SIMD2<Float>, to b: SIMD2<Float>, posts: Int) {
        var spots: [V3] = []
        for i in 0..<posts {
            let p = a + (b - a) * (Float(i) / Float(posts - 1)), foot: V3 = [p.x, 0, p.y]
            m.tube([foot + [0, -0.05, 0], foot + [0, fenceTop + 0.04, 0]], [0.042, 0.034], timber, sides: 9, smooth: 1)
            spots.append(foot)
        }
        for i in 0..<(spots.count - 1) {
            for y in [fenceTop * 0.45, fenceTop * 0.86] { m.rod(spots[i] + [0, y, 0], spots[i + 1] + [0, y, 0], 0.026, timber) }
        }
    }

    private static func barn(_ m: inout SolidMesh, at p: V3) {
        var b = SolidMesh()
        let red = Paint(0xB8382A, rough: 0.8, pattern: .wood), trim = Paint(0xF4EDE0, rough: 0.7), roof = Paint(0x5A3A38, rough: 0.85, pattern: .planks, scale: 0.18)
        b.box([0, 0.85, 0], [2.9, 1.9, 2.0], red, round: 0.02)
        b.slab([[-1.45, 1.75], [1.45, 1.75], [1.05, 2.45], [0, 2.95], [-1.05, 2.45]], z: 0, depth: 1.98, red)
        // Tető: kétszer tört nyereg.
        for s in [Float(-1), 1] {
            for (a, c) in [(SIMD2<Float>(1.62, 1.72), SIMD2<Float>(1.10, 2.54)), (SIMD2<Float>(1.10, 2.52), SIMD2<Float>(0, 3.05))] {
                let way = c - a, mid = (a + c) / 2
                var slope = SolidMesh()
                slope.box(.zero, [length(way) + 0.04, 0.10, 2.3], roof, round: 0.015)
                b.add(slope, at: move(mid.x * s, mid.y, 0) * turnZ(atan2(way.y, way.x * s)))
                b.rod([a.x * s, a.y, 1.15], [c.x * s, c.y, 1.15], 0.055, trim)
            }
        }
        // Kapu kereszttel, padlásablak.
        b.box([0, 0.62, 1.02], [1.05, 1.28, 0.05], Paint(0x8E2A20, rough: 0.8, pattern: .wood))
        for x in [Float(-0.53), 0, 0.53] { b.box([x, 0.62, 1.055], [0.07, 1.30, 0.03], trim) }
        b.box([0, 1.27, 1.055], [1.14, 0.08, 0.03], trim)
        for s in [Float(-1), 1] {
            for x in [Float(-0.265), 0.265] { b.rod([x - 0.24, 0.05, 1.06], [x + 0.24, 1.22, 1.06], 0.030, trim) ; if s > 0 { b.rod([x + 0.24, 0.05, 1.06], [x - 0.24, 1.22, 1.06], 0.030, trim) } }
        }
        b.box([0, 2.18, 1.02], [0.52, 0.46, 0.05], Paint(0x2C1C14, rough: 0.9))
        for (x, y, w, h) in [(Float(0), Float(2.43), Float(0.62), Float(0.06)), (0, 1.93, 0.62, 0.06), (-0.29, 2.18, 0.06, 0.52), (0.29, 2.18, 0.06, 0.52)] { b.box([x, y, 1.05], [w, h, 0.04], trim) }
        for k in 0..<14 { b.rod([-0.2 + Float(k) * 0.03, 1.96, 1.05], [-0.26 + Float(k) * 0.04, 2.02 + 0.05 * sin(Float(k) * 2.3), 1.09], 0.012, Paint(0xE0BC55, rough: 0.9)) }
        for x in [Float(-1.45), 1.45] { b.box([x, 0.85, 1.01], [0.10, 1.9, 0.05], trim) }
        for x in [Float(-1.0), 1.0] { b.box([x, 0.95, 1.01], [0.34, 0.40, 0.04], trim); b.box([x, 0.95, 1.035], [0.26, 0.32, 0.02], Paint(0x35526E, rough: 0.15)) }
        m.add(b, at: move(p) * turnY(0.38) * grow(1.05))
    }

    /// Szalmakas állványon.
    private static func hive(_ m: inout SolidMesh, at p: V3) {
        m.box(p + [0, 0.42, 0], [0.62, 0.07, 0.5], timber)
        for x in [Float(-0.24), 0.24] { m.box(p + [x, 0.20, 0], [0.07, 0.40, 0.4], timber) }
        let straw = Paint(0xE3A93C, rough: 0.9, pattern: .weave)
        for i in 0..<8 {
            let t = Float(i) / 7, r = 0.27 * cos(t * 1.25) + 0.015
            m.ring(p + [0, 0.50 + t * 0.44, 0], radius: max(0.02, r - 0.045), thickness: 0.048, straw)
        }
        m.ball(p + [0, 0.99, 0], [0.09, 0.05, 0.09], straw)
        m.ball(p + [0.02, 0.56, 0.255], [0.060, 0.050, 0.03], Paint(0x1D1208, rough: 1))
    }

    private static let fenceTop: Float = 0.50
    private static let mill: V3 = [8.6, 1.3, -22]
    private static let moleSpot: V3 = [-1.62, 0, 0.12]
    private static let orchard: [(x: Float, z: Float, size: Float)] = [(-4.7, -5.6, 1.15), (4.5, -5.7, 1.2), (-7.6, -8.5, 1.1), (7.0, -8.8, 1.15), (3.6, -13, 1.0), (10.5, -13, 1.0), (-11, -13.5, 1.1)]

    /// Almafa lombja: sötét mag, rajta sok levél és piros alma; a közepe a törzs tetején.
    private static func crown() -> SolidMesh {
        var m = SolidMesh(), random = SplitMix64(seed: 31)
        let core = Paint(0x2E5E22, rough: 0.95, pattern: .grass)
        let lumps: [(V3, Float)] = [([0, 0.12, 0], 0.66), ([-0.55, -0.05, 0.05], 0.46), ([0.56, 0, -0.05], 0.48), ([0.1, 0.45, 0.1], 0.45), ([0, -0.12, 0.35], 0.42)]
        for (c, r) in lumps { m.ball(c, V3(repeating: r * 0.78), core, rows: 10, columns: 16) }
        let greens: [UInt32] = [0x4F9A30, 0x6FB83C, 0x3D8228, 0x8CC847]
        for i in 0..<950 {
            let (c, r) = lumps[i % lumps.count]
            let way = normalize(V3(Float.random(in: -1...1, using: &random), Float.random(in: -1...1, using: &random), Float.random(in: -1...1, using: &random)))
            let root = c + way * r * Float.random(in: 0.78...1.0, using: &random)
            let side = normalize(cross(way, [0.3, 1, 0.2])), lean = Float.random(in: -1...1, using: &random)
            m.blade(root, root + (way * 0.4 + side * lean + [0, -0.45, 0]) * 0.14, width: 0.048, droop: 0.012, side: way, fold: 0.2, Paint(greens[i % 4], rough: 0.5, pattern: .leaf), steps: 2)
        }
        for i in 0..<34 {
            let (c, r) = lumps[i % lumps.count]
            let way = normalize(V3(Float.random(in: -1...1, using: &random), Float.random(in: -0.9...0.8, using: &random), Float.random(in: 0.0...1, using: &random)))
            m.ball(c + way * r * 1.02, V3(repeating: 0.068), Paint(i % 5 == 0 ? 0xF28A2E : 0xDB2A22, rough: 0.28), rows: 8, columns: 12)
        }
        return m
    }

    /// A jobb felső előlógó ág lombja; a balhoz tükrözve áll.
    private static func branchLeaves() -> SolidMesh {
        var m = SolidMesh(), random = SplitMix64(seed: 37)
        let greens: [UInt32] = [0x4F9A30, 0x6FB83C, 0x3D8228, 0x8CC847]
        let spots: [(V3, Float)] = [([3.25, 2.75, -0.6], 0.42), ([2.8, 2.85, -0.55], 0.30), ([2.35, 2.80, -0.55], 0.22), ([1.95, 2.95, -0.65], 0.18), ([1.72, 2.55, -0.3], 0.13), ([3.35, 2.2, -0.75], 0.25)]
        for (c, r) in spots {
            for i in 0..<Int(r * 330) {
                let way = V3(Float.random(in: -1...1, using: &random), Float.random(in: -0.8...1, using: &random), Float.random(in: -1...1, using: &random))
                let root = c + way * r * 0.75, tip = root + [Float.random(in: -0.11...0.11, using: &random), Float.random(in: -0.12...0.05, using: &random), Float.random(in: -0.08...0.08, using: &random)]
                m.blade(root, tip, width: 0.040, droop: 0.02, side: [0.2, 0.3, 1], fold: 0.2, Paint(greens[i % 4], rough: 0.45, pattern: .leaf), steps: 3)
            }
        }
        for (x, y, z) in [(Float(3.0), Float(2.55), Float(-0.35)), (2.55, 2.68, -0.35), (3.2, 2.35, -0.6)] {
            m.ball([x, y, z], 0.075, Paint(0xDB2A22, rough: 0.28))
            m.rod([x, y + 0.06, z], [x, y + 0.12, z], 0.006, trunk)
        }
        return m
    }

    private static func flower(_ color: UInt32, heart: UInt32, petals: Int, height: Float) -> SolidMesh {
        var m = SolidMesh()
        m.tube([.zero, [0.012, height * 0.6, 0], [0, height, 0.01]], [0.006, 0.005, 0.004], Paint(0x4C8A2C, rough: 0.7), sides: 5, smooth: 2)
        m.blade([0, height * 0.2, 0], [0.07, height * 0.4, 0.02], width: 0.016, droop: 0.02, Paint(0x5A9A34, rough: 0.6, pattern: .leaf), steps: 3)
        var head = SolidMesh()
        for k in 0..<petals {
            var one = SolidMesh()
            one.ball([0, 0, 0.030], [0.016 * 6 / Float(max(6, petals)) + 0.006, 0.005, 0.030], Paint(color, rough: 0.55), rows: 4, columns: 6)
            head.add(one, at: turnY(Float(k) / Float(petals) * 2 * .pi) * turnX(-0.25))
        }
        head.ball([0, 0.006, 0], [0.018, 0.012, 0.018], Paint(heart, rough: 0.8), rows: 6, columns: 10)
        m.add(head, at: move(0, height, 0.01) * turnX(0.55))
        return m
    }

    // MARK: Bárány

    private static func wool() -> SolidMesh {
        var m = SolidMesh(), random = SplitMix64(seed: 41)
        let fleece = Paint(0xF7F1E4, rough: 0.95)
        var lumps: [SolidMesh.Lump] = [.ball(.zero, 0.17, stretch: [1, 0.92, 1.3], fleece)]
        for k in 0..<30 {
            let y = 1 - (Float(k) + 0.5) / 15, r = (1 - y * y).squareRoot(), a = Float(k) * 2.399
            lumps.append(.ball([cos(a) * r * 0.165, y * 0.14, sin(a) * r * 0.215], Float.random(in: 0.055...0.072, using: &random), fleece))
        }
        m.blob(lumps, blend: 0.022, cell: 0.033)
        return m
    }

    private static let face = Paint(0x4A3B36, rough: 0.7)

    /// Az origó a nyak töve, az orr a +z felé.
    private static func sheepHead() -> SolidMesh {
        var m = SolidMesh()
        m.blob([.ball([0, 0.035, 0.085], 0.085, stretch: [0.9, 1, 1.1], face), .ball([0, -0.012, 0.145], 0.062, stretch: [1.05, 0.85, 1], Paint(0x6A554C, rough: 0.7))], blend: 0.04, cell: 0.012)
        for s in [Float(-1), 1] {
            m.blob([.limb([s * 0.06, 0.075, 0.055], [s * 0.17, 0.045, 0.05], 0.026, 0.020, face)], blend: 0.02, cell: 0.012)
            m.ball([s * 0.125, 0.060, 0.068], [0.040, 0.012, 0.010], pink, rows: 6, columns: 10)
            m.ball([s * 0.022, 0.002, 0.204], [0.010, 0.008, 0.008], black, rows: 6, columns: 8)
        }
        m.tube([[-0.030, -0.035, 0.192], [0, -0.046, 0.200], [0.030, -0.035, 0.192]], [0.0055], Paint(0xE08A88, rough: 0.6), sides: 6)
        // Gyapjúpamacs a homlokán.
        let fleece = Paint(0xFBF6EA, rough: 0.95)
        for (x, y, z, r) in [(Float(0), Float(0.135), Float(0.07), Float(0.048)), (-0.045, 0.12, 0.065, 0.036), (0.045, 0.12, 0.065, 0.036), (0.01, 0.15, 0.04, 0.034)] {
            m.ball([x, y, z], V3(repeating: r), fleece, rows: 9, columns: 12)
        }
        return m
    }

    private static func sheepLeg() -> SolidMesh {
        var m = SolidMesh()
        m.tube([.zero, [0, -0.19, 0]], [0.032, 0.026], face, sides: 9, smooth: 1)
        m.ball([0, -0.205, 0.006], [0.034, 0.028, 0.038], black, rows: 8, columns: 10)
        return m
    }

    private static func sheepTail() -> SolidMesh {
        var m = SolidMesh()
        m.ball(.zero, [0.055, 0.06, 0.05], Paint(0xF7F1E4, rough: 0.95), rows: 9, columns: 12)
        return m
    }

    // MARK: Tehén

    private static let coat = Paint(0xF4F0E8, rough: 0.75), spot = Paint(0x2B2422, rough: 0.75)

    /// Fekvő tehén; az eleje +z felé.
    private static func cowBody() -> SolidMesh {
        var m = SolidMesh()
        m.blob([.ball([0, 0.34, -0.16], 0.31, stretch: [1.05, 0.95, 1.35], coat), .ball([0, 0.40, -0.46], 0.27, coat), .ball([0, 0.38, 0.17], 0.25, coat),
                .limb([0, 0.42, 0.22], [0, 0.56, 0.32], 0.19, 0.15, coat),
                .limb([-0.20, 0.14, 0.24], [-0.27, 0.075, 0.55], 0.10, 0.065, coat), .limb([0.20, 0.14, 0.24], [0.14, 0.072, 0.60], 0.10, 0.065, coat),
                .limb([0.30, 0.16, -0.45], [0.38, 0.09, 0.0], 0.14, 0.07, coat), .limb([-0.30, 0.16, -0.45], [-0.36, 0.09, -0.05], 0.14, 0.07, coat),
                // Foltok: a felszínre kiülő sötét gombócok.
                .ball([0.27, 0.54, -0.14], 0.14, spot), .ball([0.31, 0.44, -0.02], 0.09, spot), .ball([-0.24, 0.56, -0.38], 0.16, spot), .ball([0.22, 0.52, -0.55], 0.13, spot),
                .ball([-0.29, 0.35, 0.02], 0.11, spot), .ball([0.04, 0.66, -0.24], 0.10, spot)],
               blend: 0.07, cell: 0.024)
        for (x, z) in [(Float(-0.28), Float(0.60)), (0.135, 0.65)] { m.ball([x, 0.062, z], [0.070, 0.058, 0.065], Paint(0x3A2E28, rough: 0.5)) }
        // Nyakörv kolomppal.
        m.ring([0, 0.55, 0.32], normal: [0, 0.8, 0.55], radius: 0.165, thickness: 0.024, Paint(0xC8372B, rough: 0.6))
        m.lathe([0, 0.31, 0.50], [[0.078, 0], [0.070, 0.02], [0.050, 0.09], [0, 0.11]], Paint(0xE8B23A, rough: 0.25, metal: 0.8), columns: 20)
        return m
    }

    /// Nyak: az origóból lefelé, egységnyi hosszú; a mozgás nyújtja a fejig.
    private static func cowNeck() -> SolidMesh {
        var m = SolidMesh()
        m.tube([.zero, [0, -1, 0]], [0.125, 0.15], coat, sides: 16, smooth: 1)
        return m
    }

    private static func cowHead() -> SolidMesh {
        var m = SolidMesh()
        let muzzle = Paint(0xF2ACA4, rough: 0.55)
        m.blob([.ball([0, 0.06, 0.03], 0.15, stretch: [1.05, 1.05, 0.95], coat), .limb([0, 0.04, 0.06], [0, -0.05, 0.16], 0.11, 0.095, coat),
                .ball([-0.10, 0.11, 0.075], 0.072, spot), .ball([0.02, 0.19, -0.05], 0.07, spot)], blend: 0.04, cell: 0.013)
        m.blob([.ball([0, -0.065, 0.19], 0.092, stretch: [1.3, 0.82, 0.95], muzzle)], blend: 0.02, cell: 0.011)
        for s in [Float(-1), 1] {
            m.ball([s * 0.050, -0.047, 0.270], [0.020, 0.026, 0.012], Paint(0x8A3E44, rough: 0.6), rows: 8, columns: 12)
            m.tube([[s * 0.085, 0.175, 0.01], [s * 0.15, 0.235, 0.01], [s * 0.155, 0.30, 0.025]], [0.032, 0.022, 0.007], Paint(0xE9D8AE, rough: 0.35), sides: 10)
        }
        // Sötét szemkeret: a fehér pofán enélkül elvész a szem, és nem látszik a bandzsítás.
        for s in [Float(-1), 1] { m.ring([s * 0.072, 0.082, 0.168], normal: [s * 0.15, 0.1, 1], radius: 0.055, thickness: 0.0065, black) }
        // Bóbita.
        for (x, r) in [(Float(-0.035), Float(0.035)), (0.02, 0.045), (0.06, 0.028)] { m.ball([x, 0.205, 0.07], [r * 0.8, r, r * 0.7], Paint(0x3A2C24, rough: 0.95), rows: 8, columns: 10) }
        return m
    }

    private static func cowJaw() -> SolidMesh {
        var m = SolidMesh()
        m.ball([0, -0.02, 0.01], [0.085, 0.032, 0.070], Paint(0xE69890, rough: 0.55))
        return m
    }

    /// Fül: az origóból +x felé.
    private static func cowEar() -> SolidMesh {
        var m = SolidMesh()
        m.blob([.limb([0.01, 0, 0], [0.13, 0.01, 0], 0.030, 0.042, spot)], blend: 0.02, cell: 0.009)
        m.ball([0.11, 0.008, 0.030], [0.046, 0.026, 0.016], pink, rows: 8, columns: 12)
        return m
    }

    private static func cowTail() -> SolidMesh {
        var m = SolidMesh()
        m.tube([.zero, [0.10, -0.08, -0.08], [0.22, -0.28, -0.05], [0.30, -0.34, 0.08]], [0.030, 0.022, 0.018, 0.018], coat, sides: 9)
        m.blob([.limb([0.30, -0.34, 0.08], [0.38, -0.36, 0.17], 0.045, 0.015, spot)], blend: 0.02, cell: 0.010)
        return m
    }

    private static func stem() -> SolidMesh {
        var m = SolidMesh()
        let green = Paint(0x4C8A2C, rough: 0.6)
        m.tube([.zero, [0.07, -0.015, 0.035], [0.15, 0.03, 0.05]], [0.012], green, sides: 8)
        m.blade([0.05, -0.012, 0.028], [0.09, -0.10, 0.08], width: 0.030, droop: 0.02, Paint(0x5A9A34, rough: 0.6, pattern: .leaf), steps: 4)
        return m
    }

    /// Nagy szirom: az origóból +y felé.
    private static func petal() -> SolidMesh {
        var m = SolidMesh()
        m.ball([0, 0.082, 0], [0.033, 0.066, 0.009], Paint(0xFF6FA8, rough: 0.5), rows: 10, columns: 14)
        return m
    }

    private static func flowerHeart() -> SolidMesh {
        var m = SolidMesh()
        m.ball(.zero, [0.047, 0.047, 0.026], Paint(0xFFC21A, rough: 0.85, pattern: .dots, scale: 0.016))
        return m
    }

    private static func bee() -> SolidMesh {
        var m = SolidMesh()
        let gold = Paint(0xFFC61F, rough: 0.8)
        m.ball(.zero, [0.050, 0.048, 0.068], gold, rows: 10, columns: 14)
        for (z, r) in [(Float(-0.022), Float(0.047)), (0.012, 0.0495)] { m.ring([0, 0, z], normal: [0, 0, 1], radius: r - 0.006, thickness: 0.009, black) }
        m.ball([0, 0.008, 0.070], V3(repeating: 0.036), black, rows: 9, columns: 12)
        for s in [Float(-1), 1] {
            m.ball([s * 0.018, 0.020, 0.098], V3(repeating: 0.014), Paint(0xFFFFFF, rough: 0.1), rows: 7, columns: 10)
            m.ball([s * 0.018, 0.020, 0.111], V3(repeating: 0.007), Paint(0x050505, rough: 0.05), rows: 6, columns: 8)
            m.rod([s * 0.012, 0.035, 0.085], [s * 0.035, 0.085, 0.11], 0.0035, black)
            m.ball([s * 0.035, 0.085, 0.11], V3(repeating: 0.008), black, rows: 5, columns: 7)
        }
        m.tube([[0, -0.004, -0.062], [0, -0.010, -0.090]], [0.010, 0.002], black, sides: 7)
        return m
    }

    private static func beeWing() -> SolidMesh {
        var m = SolidMesh()
        m.ball([0.052, 0, 0], [0.052, 0.004, 0.030], Paint(0xDDF2FF, rough: 0.1, glow: 0.15), rows: 8, columns: 16)
        return m
    }

    // MARK: Sündisznó és alma

    private static func hedgehog() -> SolidMesh {
        var m = SolidMesh(), random = SplitMix64(seed: 47)
        let fur = Paint(0x7A5A40, rough: 0.95), tan = Paint(0xE8C79A, rough: 0.8)
        m.blob([.ball([0, 0.135, -0.03], 0.125, stretch: [1.05, 0.95, 1.2], fur), .ball([0, 0.115, 0.085], 0.085, tan), .limb([0, 0.11, 0.11], [0, 0.085, 0.235], 0.062, 0.022, tan)],
               blend: 0.035, cell: 0.010)
        for k in 0..<340 {
            let y = 1 - Float(k) / 340 * 1.25, r = (1 - min(1, y * y)).squareRoot(), a = Float(k) * 2.399
            let n: V3 = [cos(a) * r, y, sin(a) * r]
            // Az arc körül nincs tüske.
            guard n.z < 0.45 - 0.1 * y || y > 0.75 && n.z < 0.6 else { continue }
            let root: V3 = [n.x * 0.125, 0.135 + n.y * 0.110, -0.03 + n.z * 0.145]
            let way = normalize(n + [Float.random(in: -0.2...0.2, using: &random), 0.1, -0.55])
            m.tube([root, root + way * 0.072], [0.0095, 0.0008], Paint(k % 3 == 0 ? 0xD9C2A0 : 0x5A3E2A, rough: 0.6), sides: 4, smooth: 1)
        }
        m.ball([0, 0.092, 0.252], 0.024, Paint(0x1A1210, rough: 0.15))
        m.tube([[-0.028, 0.058, 0.19], [0, 0.048, 0.212], [0.028, 0.058, 0.19]], [0.0045], Paint(0x6A3A30, rough: 0.7), sides: 6)
        for s in [Float(-1), 1] {
            m.ball([s * 0.072, 0.195, 0.07], [0.030, 0.032, 0.014], Paint(0xC99A72, rough: 0.8))
            m.ball([s * 0.052, 0.108, 0.165], [0.018, 0.012, 0.01], pink, rows: 6, columns: 10)
        }
        return m
    }

    private static func hedgehogFoot() -> SolidMesh {
        var m = SolidMesh()
        m.ball([0, 0.022, 0.012], [0.030, 0.022, 0.045], Paint(0xC79872, rough: 0.8))
        return m
    }

    private static func apple() -> SolidMesh {
        var m = SolidMesh()
        m.lathe([0, -0.075, 0], [[0, 0.012], [0.040, 0], [0.072, 0.030], [0.083, 0.080], [0.072, 0.125], [0.045, 0.147], [0.018, 0.140], [0, 0.128]], Paint(0xDE2B20, rough: 0.22), columns: 24)
        m.tube([[0, 0.05, 0], [0.008, 0.085, 0], [0.022, 0.108, 0]], [0.007, 0.005, 0.004], trunk, sides: 6)
        m.blade([0.008, 0.085, 0], [0.075, 0.105, 0.02], width: 0.022, droop: 0.015, Paint(0x58A032, rough: 0.5, pattern: .leaf), steps: 4)
        return m
    }

    private static func core() -> SolidMesh {
        var m = SolidMesh()
        let flesh = Paint(0xF6E8B8, rough: 0.6), skin = Paint(0xDE2B20, rough: 0.22)
        m.lathe([0, -0.07, 0], [[0, 0], [0.062, 0.008], [0.060, 0.028]], skin, columns: 20)
        m.lathe([0, -0.07, 0], [[0.060, 0.028], [0.028, 0.050], [0.024, 0.085], [0.058, 0.112]], flesh, columns: 20)
        m.lathe([0, -0.07, 0], [[0.058, 0.112], [0.050, 0.135], [0.015, 0.142], [0, 0.132]], skin, columns: 20)
        m.rod([0, 0.06, 0], [0.012, 0.11, 0], 0.006, trunk)
        for s in [Float(-1), 1] { m.ball([s * 0.011, 0.002, 0.024], [0.006, 0.010, 0.004], Paint(0x3A2410, rough: 0.4), rows: 6, columns: 8) }
        return m
    }

    // MARK: Vakond

    private static let velvet = Paint(0x4E3D3A, rough: 0.9)

    private static func mole() -> SolidMesh {
        var m = SolidMesh()
        m.blob([.limb([0, -0.06, 0], [0, 0.15, 0], 0.122, 0.108, velvet), .ball([0, 0.19, 0.01], 0.105, velvet),
                .limb([0, 0.165, 0.07], [0, 0.15, 0.17], 0.052, 0.028, Paint(0xC9968A, rough: 0.7))], blend: 0.045, cell: 0.010)
        m.ball([0, 0.155, 0.196], [0.036, 0.030, 0.028], Paint(0xFF7F95, rough: 0.25))
        m.box([0, 0.100, 0.135], [0.030, 0.032, 0.012], Paint(0xFFFDF4, rough: 0.2), round: 0.006)
        m.tube([[-0.045, 0.122, 0.128], [0, 0.112, 0.148], [0.045, 0.122, 0.128]], [0.005], Paint(0x2A1A18, rough: 0.8), sides: 6)
        for s in [Float(-1), 1] {
            for k in 0..<3 { m.rod([s * 0.035, 0.148 - Float(k) * 0.008, 0.165], [s * 0.135, 0.165 - Float(k) * 0.028, 0.15], 0.0022, Paint(0xEDE2D8, rough: 0.6)) }
        }
        for (x, r) in [(Float(-0.02), Float(0.022)), (0.012, 0.028)] { m.ball([x, 0.295, 0.02], [r * 0.5, r, r * 0.5], velvet, rows: 8, columns: 10) }
        return m
    }

    /// Kerek, aranykeretes szemüveg; lencse nincs, hogy a szem látsszon.
    private static func moleGlasses() -> SolidMesh {
        var m = SolidMesh()
        let gold = Paint(0xF2C14E, rough: 0.2, metal: 0.85)
        for s in [Float(-1), 1] {
            m.ring([s * 0.054, 0, 0], normal: [0, 0, 1], radius: 0.048, thickness: 0.007, gold)
            m.rod([s * 0.100, 0, 0], [s * 0.115, 0.006, -0.07], 0.005, gold)
        }
        m.tube([[-0.012, 0.012, 0], [0, 0.022, 0.004], [0.012, 0.012, 0]], [0.005], gold, sides: 6)
        return m
    }

    private static func molePaw() -> SolidMesh {
        var m = SolidMesh()
        let skin = Paint(0xF0AFA4, rough: 0.6)
        m.ball(.zero, [0.040, 0.022, 0.035], skin)
        for k in -1...1 { m.tube([[Float(k) * 0.022, 0, 0.015], [Float(k) * 0.030, -0.012, 0.055]], [0.011, 0.006], skin, sides: 7, smooth: 1) }
        return m
    }

    // MARK: Háttérélet

    /// Vitorlák a +z felé néző tengelyen.
    private static func sails() -> SolidMesh {
        var m = SolidMesh()
        m.ball(.zero, 0.17, trunk)
        for k in 0..<4 {
            var arm = SolidMesh()
            arm.box([0, 1.15, 0], [0.09, 2.3, 0.06], timber)
            arm.box([0.25, 1.38, -0.02], [0.44, 1.65, 0.02], Paint(0xF7EEDA, rough: 0.9, pattern: .weave))
            for i in 0..<6 { arm.box([0.25, 0.58 + Float(i) * 0.32, 0.01], [0.48, 0.035, 0.03], timber) }
            m.add(arm, at: turnZ(Float(k) * .pi / 2))
        }
        return m
    }

    private static func butterflyBody() -> SolidMesh {
        var m = SolidMesh()
        m.ball(.zero, [0.010, 0.012, 0.045], black)
        for s in [Float(-1), 1] { m.rod([s * 0.004, 0.008, 0.038], [s * 0.022, 0.035, 0.065], 0.002, black) }
        return m
    }

    /// Jobb oldali szárnypár; a bal ugyanez tükrözve.
    private static func butterflyWing(_ color: UInt32) -> SolidMesh {
        var m = SolidMesh()
        m.ball([0.048, 0, 0.018], [0.048, 0.004, 0.034], Paint(color, rough: 0.6), rows: 8, columns: 14)
        m.ball([0.034, 0, -0.030], [0.032, 0.004, 0.028], Paint(color, rough: 0.6), rows: 8, columns: 12)
        m.ball([0.064, 0.003, 0.022], [0.014, 0.003, 0.012], Paint(0xFFFFFF, rough: 0.6), rows: 6, columns: 8)
        return m
    }

    private static func bird() -> SolidMesh {
        var m = SolidMesh()
        m.ball(.zero, [0.20, 0.07, 0.065], Paint(0x34405A, rough: 0.6))
        m.blade([-0.14, 0, 0], [-0.36, 0.03, 0.08], width: 0.02, droop: 0, side: [0, 1, 0], Paint(0x34405A, rough: 0.6), steps: 3)
        m.blade([-0.14, 0, 0], [-0.36, 0.03, -0.08], width: 0.02, droop: 0, side: [0, 1, 0], Paint(0x34405A, rough: 0.6), steps: 3)
        return m
    }

    private static func birdWing() -> SolidMesh {
        var m = SolidMesh()
        m.ball([0, 0, 0.20], [0.075, 0.012, 0.22], Paint(0x34405A, rough: 0.6), rows: 8, columns: 14)
        return m
    }

    // MARK: Mozgás

    /// Kulcsképek között lágy átmenet; a sor eleje és vége egyezzen, hogy a ciklus varrata sima legyen.
    private static func keys(_ t: Float, _ frames: [(Float, Float)]) -> Float {
        guard let i = frames.lastIndex(where: { $0.0 <= t }) else { return frames[0].1 }
        guard i + 1 < frames.count else { return frames[i].1 }
        let a = frames[i], b = frames[i + 1]
        return a.1 + (b.1 - a.1) * ease(a.0, b.0, t)
    }

    static func pose(_ now: LandMoment) -> [SolidInstance] {
        var all = [SolidInstance(part: Part.land.rawValue)]
        func put(_ part: Part, _ model: simd_float4x4) { all.append(SolidInstance(part: part.rawValue, model: model)) }
        func add(_ more: [SolidInstance]) { all += more }
        meadow(put)
        sheepScene(now, put, add)
        cowScene(now, put, add)
        hedgehogScene(now, put, add)
        moleScene(now, put, add)
        ambient(now, put)
        return all
    }

    /// A nézelődés célja: alapból lassan körbe, repülő gyümölcsnél arra.
    private static func gazeTarget(_ now: LandMoment, _ shift: Double) -> V3 {
        simd_mix(V3(swing(now.time, 9, shift) * 1.6, 1.1 + 0.3 * swing(now.time, 6.1, shift), 4), now.focus, V3(repeating: now.attention))
    }

    private static func meadow(_ put: (Part, simd_float4x4) -> Void) {
        for spot in orchard {
            put(.crown, move(spot.x, height(spot.x, spot.z) + 1.85 * spot.size, spot.z) * turnY(spot.x) * grow(spot.size))
        }
        put(.branchLeaves, matrix_identity_float4x4)
        put(.branchLeaves, grow([-1, 1, 1]))
        var random = SplitMix64(seed: 51)
        // Magas fű a széleken, alacsony mindenfelé, virágfoltok.
        for i in 0..<48 {
            let s: Float = i % 2 == 0 ? -1 : 1, x = s * Float.random(in: 2.5...5.5, using: &random), z = Float.random(in: -4.6...0.7, using: &random)
            let size = Float.random(in: 0.7...1.15, using: &random)
            put(.tuft, move(x, -0.02, z) * turnY(x * 7) * grow(size))
        }
        for _ in 0..<120 {
            let x = Float.random(in: -6...6, using: &random), z = Float.random(in: -7...1.0, using: &random)
            put(.lowTuft, move(x, -0.015, z) * turnY(x * 13) * grow(Float.random(in: 0.6...1.1, using: &random)))
        }
        let beds: [(Float, Float, Part)] = [(-2.75, 0.15, .daisy), (2.7, 0.3, .poppy), (-3.1, -1.1, .poppy), (3.2, -1.4, .bluebell), (-1.55, -2.9, .bluebell), (1.35, -2.6, .daisy),
                                           (-0.7, -4.1, .poppy), (0.9, -4.3, .bluebell), (3.0, -3.6, .daisy), (-4.2, -3.0, .daisy), (0.2, -6.3, .daisy), (-2.6, -6.6, .poppy), (2.5, -6.0, .poppy), (1.3, 0.85, .daisy)]
        for (x, z, kind) in beds {
            for _ in 0..<9 {
                let dx = Float.random(in: -0.42...0.42, using: &random), dz = Float.random(in: -0.3...0.3, using: &random)
                let size = Float.random(in: 0.7...1.05, using: &random) * (z > 0.5 ? 0.6 : 1)
                put(kind, move(x + dx, -0.01, z + dz) * turnY(dx * 3) * grow(size))
            }
        }
    }

    // MARK: Bárányok

    private static let jumpMiddle: SIMD2<Float> = [-2.38, -2.1], jumpAlong: SIMD2<Float> = [0.53, -0.848], jumpOver: SIMD2<Float> = [0.848, 0.53]
    private static var jumpEnds: (SIMD2<Float>, SIMD2<Float>) { (jumpMiddle - jumpAlong * 0.72, jumpMiddle + jumpAlong * 0.72) }

    private struct Sheep {
        var place: V3, yaw: Float, pitch: Float = 0, roll: Float = 0
        /// Lábemelés járásban, ugrásban a lábak előre-hátra nyújtása, kapálózás.
        var walk: Float = 0, leap: Float = 0, paddle: Float = 0
        var squash: Float = 0
    }

    /// 44 mp: 2-től kétmásodpercenként ugrik a négy bárány; 10-kor a kövér indul, 12,8-tól fennakadva kapálózik;
    /// 15-től ketten alátolnak, 21,3-kor átbillen, 27-től mind hátul körbesétál a sor végére.
    private static func sheepScene(_ now: LandMoment, _ put: (Part, simd_float4x4) -> Void, _ add: ([SolidInstance]) -> Void) {
        let t = loop(now.time, every: 44), calm: Float = now.isCalm ? 0.35 : 1
        let n = jumpOver, d = jumpAlong, c = jumpMiddle
        let forward = atan2(n.x, n.y), backward = forward + .pi
        // Az ugrás irányába néző sorban állnak; az ötödik a leghátsó.
        let slots: [SIMD2<Float>] = [c - n * 0.55, c - n * 0.98, c - n * 1.42 - d * 0.10, c - n * 1.80 + d * 0.22, c - n * 1.55 - d * 0.62]
        let parks: [SIMD2<Float>] = [[-1.22, -1.15], [-1.20, -2.45], [-1.30, -3.0], [-1.22, -3.5]]
        let under: [SIMD2<Float>] = [c + n * 0.47 - d * 0.24, c + n * 0.47 + d * 0.27]
        var sheep: [Sheep] = []

        for i in 0..<5 {
            let fat = i == 4, go: Float = fat ? 10 : 2 + 2 * Float(i), slot = slots[i]
            let take = c - n * (fat ? 0.50 : 0.46), land = c + n * 0.55
            let home: Float = 28 + Float(i) * 0.7
            var xs: [(Float, Float)] = [(go, slot.x), (go + 0.8, take.x)], zs: [(Float, Float)] = [(go, slot.y), (go + 0.8, take.y)]
            var yaws: [(Float, Float)]
            var last: SIMD2<Float>
            if fat {
                let end = c + n * 0.75
                xs = [(go, slot.x), (11.9, take.x), (12.8, c.x), (21.3, c.x), (22.5, end.x)]
                zs = [(go, slot.y), (11.9, take.y), (12.8, c.y), (21.3, c.y), (22.5, end.y)]
                yaws = [(home - 0.6, forward)]
                last = end
            } else {
                xs += [(go + 1.6, land.x), (go + 2.7, parks[i].x)]
                zs += [(go + 1.6, land.y), (go + 2.7, parks[i].y)]
                // Leérkezés után visszafordul a kövéret nézni.
                yaws = [(go + 2.3, forward), (go + 3.4, backward)]
                last = parks[i]
                if i < 2 {
                    let u = under[i]
                    xs += [(15 + Float(i) * 0.4, last.x), (17 + Float(i) * 0.4, u.x), (21.6, u.x), (22.4, parks[i].x)]
                    zs += [(15 + Float(i) * 0.4, last.y), (17 + Float(i) * 0.4, u.y), (21.6, u.y), (22.4, parks[i].y)]
                }
            }
            // Hazaút: hátra, a kerítés mögött balra, majd a sorhelyre.
            let back = -3.25 - Float(i % 3) * 0.14
            xs += [(home, last.x), (home + 3, -1.3), (home + 6, -3.1), (home + 8.5, -4.6 + Float(i) * 0.12), (43.2, slot.x)]
            zs += [(home, last.y), (home + 3, back), (home + 6, back), (home + 8.5, -3.1), (43.2, slot.y)]
            let turned = fat ? forward : backward
            yaws += [(home - 0.6, turned), (home + 0.4, .pi * 1.0), (home + 2.6, .pi * 1.0), (home + 3.8, .pi * 1.5), (home + 7.4, .pi * 1.5),
                     (home + 9.6, forward + 2 * .pi), (43.9, forward + 2 * .pi)]
            var yaw = keys(t, yaws)
            if t < yaws[0].0 { yaw = forward }
            var s = Sheep(place: [keys(t, xs), 0, keys(t, zs)], yaw: yaw)
            // A sorhelyen is lépdel a saját ütemében.
            let moving = during(t, go, go + 0.9, soft: 0.2) + during(t, fat ? 40 : go + 1.6, fat ? 40.1 : go + 2.8, soft: 0.2) * (fat ? 0 : 1)
                + during(t, home, 43.2, soft: 0.6) + (i < 2 ? during(t, 15, 17.6, soft: 0.3) + during(t, 21.6, 22.5, soft: 0.2) : 0)
            s.walk = min(1, moving) * calm
            s.place.y = abs(swing(now.time, 0.62, Double(i) * 0.3)) * 0.05 * s.walk
            if fat {
                // Nekifut, de csak a kerítés tetejéig jut.
                let up = ease(11.9, 12.8, t) - ease(21.3, 22.5, t)
                let stuck = during(t, 12.8, 21.4, soft: 0.3)
                let shove = during(t, 17.4, 21.3, soft: 0.3) * max(0, swing(now.time, 0.95))
                let fling = max(0, min(1, (t - 21.3) / 1.2))
                s.place.y += up * (fenceTop - 0.12) + 4 * fling * (1 - fling) * 0.85
                    + 4 * max(0, min(1, (t - 11.9) / 0.9)) * (1 - max(0, min(1, (t - 11.9) / 0.9))) * 0.28 + shove * 0.07 * calm
                s.pitch = -0.35 * during(t, 11.8, 12.6, soft: 0.3) + stuck * (swing(now.time, 2.2) * 0.22 * calm + 0.06) - shove * 0.12
                s.roll = stuck * swing(now.time, 3.1) * 0.08 * calm + 2 * .pi * ease(21.35, 22.45, t)
                s.paddle = stuck * calm
                s.squash = stuck * 0.10 + (t > 22.5 ? exp(-(t - 22.5) * 3) * sin((t - 22.5) * 14) * 0.18 : 0)
            } else {
                let jump = max(0, min(1, (t - go - 0.8) / 0.8))
                s.place.y += 4 * jump * (1 - jump) * 0.62
                s.pitch = sin(jump * 2 * .pi) * -0.35
                s.leap = sin(jump * .pi)
                if i < 2 {
                    let push = during(t, 17.4 + Float(i) * 0.2, 21.6, soft: 0.3)
                    let shove = push * max(0, swing(now.time, 0.95))
                    s.pitch -= push * 0.25 + shove * 0.22
                    s.place.x -= n.x * shove * 0.08 * calm
                    s.place.z -= n.y * shove * 0.08 * calm
                }
            }
            sheep.append(s)
        }

        for (i, s) in sheep.enumerated() {
            let fat = i == 4, size: Float = fat ? 1.30 : [0.98, 0.92, 1.0, 0.90][i]
            let wide: V3 = fat ? [1.22, 1.08, 1.02] : [1, 1, 1]
            let breath = swing(now.time, 2.4, Double(i) * 0.21) * 0.012 * calm
            let center = s.place + V3(0, 0.34 * size, 0)
            let body = move(center) * turnY(s.yaw) * turnX(s.pitch) * turnZ(s.roll) * grow(size)
            put(.wool, body * grow(wide * V3(1 + s.squash * 0.6, 1 - s.squash + breath, 1 + s.squash * 0.3)))
            put(.sheepTail, body * move(0, 0.05 + swing(now.time, 0.7, Double(i)) * 0.012 * calm, -0.275 * wide.z))
            for (k, leg) in [(Float(-1), Float(1)), (1, 1), (-1, -1), (1, -1)].enumerated() {
                let step = swing(now.time, 0.62, Double(i) * 0.3 + (k == 0 || k == 3 ? 0 : 0.5)) * 0.55 * s.walk
                let kick = swing(now.time, 0.55, Double(k) * 0.27) * 0.8 * s.paddle
                let angle = step + kick - leg.1 * 0.95 * s.leap
                put(.sheepLeg, body * move(leg.0 * 0.095 * wide.x, -0.11, leg.1 * 0.13) * turnX(angle))
            }
            // A fej a néző felé fordul, amennyire a nyaka engedi.
            let eyePlace = gazeTarget(now, Double(i) * 0.17)
            var target = simd_mix(V3(0, 1.3, 5), eyePlace, V3(repeating: now.attention * 0.8))
            let stuck = fat ? during(t, 12.8, 21.4, soft: 0.4) : 0
            if stuck > 0 { target = simd_mix(target, V3(-0.5, 1.2, 5), V3(repeating: stuck)) }
            let neck = body * V4(0, 0.075, 0.20 * wide.z, 1)
            let way = normalize(V3(target.x - neck.x, 0, target.z - neck.z))
            let side = way.x * cos(s.yaw) - way.z * sin(s.yaw)
            // Gurulás közben a fej a testtel fordul.
            let turnHead = side * 0.95 * (1 - (fat ? during(t, 21.2, 22.8, soft: 0.3) : 0))
            let graze = i < 4 ? during(t, 24 + Float(i), 27 + Float(i), soft: 0.6) : during(t, 24.5, 27, soft: 0.6) * 0.3
            let head = body * move(0, 0.075 - graze * 0.09, 0.20 * wide.z) * turnY(turnHead) * turnX(graze * 0.75 - s.pitch * 0.5 + swing(now.time, 3.3, Double(i) * 0.4) * 0.05 * calm) * turnZ(swing(now.time, 4.7, Double(i)) * 0.07 * calm + stuck * 0.15)
            put(.sheepHead, head)
            let strain: Float = fat ? during(t, 22.5, 25, soft: 0.3) : 0
            add(Gaze(ball: Part.sheepEye.rawValue, pupil: Part.sheepPupil.rawValue, radius: 0.042)
                .pose(head, [[-0.042, 0.062, 0.158], [0.042, 0.062, 0.158]], target: target,
                      blink: max(blinking(now.time, every: 3.7, delay: Double(i) * 0.8), strain * 0.9), wide: 1 - stuck * 0.35))
        }
    }

    // MARK: Tehén és méh

    /// 31 mp: 8–10 száll a méh, 10-kor az orrára ül (bandzsítás), 14-től szívja a levegőt, 15,6-kor tüsszent,
    /// 16–23 között zavartan néz, 24–28 között lehajol új virágért.
    private static func cowScene(_ now: LandMoment, _ put: (Part, simd_float4x4) -> Void, _ add: ([SolidInstance]) -> Void) {
        let t = loop(now.time, every: 31, delay: 3), calm: Float = now.isCalm ? 0.35 : 1
        let size: Float = 1.14, yaw: Float = -0.42
        let body = move(2.34, 0, -1.8) * turnY(yaw) * grow(size)
        put(.cow, body * grow([1 + swing(now.time, 3.2) * 0.008 * calm, 1 + swing(now.time, 3.2) * 0.012 * calm, 1]))
        let swish = swing(now.time, 2.3) * 0.5 * during(loop(now.time, every: 7), 1, 4.5) + swing(now.time, 7) * 0.12
        put(.cowTail, body * move(0.10, 0.52, -0.66) * turnY(swish * calm))

        let sniff = keys(t, [(13.6, 0), (15.35, 1), (15.6, -1.1), (16.2, -0.15), (17, 0)])
        let dip = during(t, 24, 28.4, soft: 1.2)
        let chew = 1 - during(t, 9.6, 18, soft: 0.6)
        let cross = during(t, 10, 15.45, soft: 0.35)
        let sheepish = during(t, 16.6, 23, soft: 0.6)
        let target = gazeTarget(now, 0.4)
        let toward = normalize(target - V3(2.3, 0.9, -1.4))
        let idle = max(0, 1 - cross - sheepish - dip)
        let headYaw = yaw * 0.35 + toward.x * 0.45 * idle - 0.15 * sheepish
        let pitch = -sniff * 0.42 + dip * 0.65 + swing(now.time, 1.15) * 0.035 * chew * calm - toward.y * 0.18 * idle
        let pivot = simd_mix(V3(0, 0.76, 0.40), V3(0.02, 0.46, 0.66), V3(repeating: dip)) + [0, 0.03 * max(0, sniff), -0.05 * max(0, sniff) + 0.09 * max(0, -sniff)]
        let worldPivot = body * V4(pivot, 1), neckBase = body * V4(0, 0.47, 0.24, 1)
        let from = V3(worldPivot.x, worldPivot.y, worldPivot.z), base = V3(neckBase.x, neckBase.y, neckBase.z)
        put(.cowNeck, move(from) * reach(base - from) * grow([size, distance(from, base), size]))
        let roll = swing(now.time, 5.5) * 0.05 * calm + sheepish * 0.16
        let rotation = turnY(headYaw) * turnX(pitch) * turnZ(roll)
        let head = move(from) * rotation * grow(size * 1.14)
        put(.cowHead, head)
        let jaw = swing(now.time, 1.15) * chew * calm
        put(.cowJaw, head * move(0.022 * jaw, -0.128 - 0.012 * abs(jaw) - 0.04 * during(t, 15.45, 16.4, soft: 0.2), 0.175) * turnZ(jaw * 0.10))
        for s in [Float(-1), 1] {
            let flap = swing(now.time, 0.5) * 0.3 * during(loop(now.time, every: 6.5, delay: Double(s)), 0.5, 1.8, soft: 0.25) * calm
            let droop = -0.15 + flap - 0.5 * sheepish + 0.45 * during(t, 15.5, 16.6, soft: 0.2)
            put(.cowEar, head * move(s * 0.135, 0.11, -0.01) * turnY(s < 0 ? .pi : 0) * turnZ(droop))
        }
        let squint = max(ease(14.6, 15.3, t) - ease(15.9, 16.3, t), dip * 0.6)
        let eyeSpots: [V3] = [[-0.072, 0.082, 0.155], [0.072, 0.082, 0.155]]
        let gaze = Gaze(ball: Part.cowEye.rawValue, pupil: Part.cowPupil.rawValue, radius: 0.056)
        for (k, place) in eyeSpots.enumerated() {
            // Bandzsításkor mindkét szem az orr felé és lefelé néz.
            let inward = head * V4(k == 0 ? 0.13 : -0.13, -0.03, 0.22, 1)
            let look = simd_mix(simd_mix(target, V3(inward.x, inward.y, inward.z), V3(repeating: cross)), V3(1.5, 0.4, 4), V3(repeating: sheepish))
            add(gaze.pose(head, [place], target: look, blink: max(blinking(now.time, every: 4.9, delay: 0.4) * (1 - cross), squint), wide: 1 - 0.35 * cross + 0.15 * sheepish))
        }

        flowerScene(now, t, head, simd_quatf(rotation), put)

        // A méh: jobbról jön, az orron sétál, a tüsszentés elrepíti, odafenn dühöng, majd elszáll.
        let nose = head * V4(0.008 * swing(now.time, 1.7) * during(t, 10.5, 14, soft: 0.4), -0.040, 0.292, 1)
        let onNose = V3(nose.x, nose.y, nose.z) + [0, 0.012, 0]
        let flung: V3 = [1.55, 1.85, -0.9], away: V3 = [4.6, 2.3, -2.0]
        let buzz = V3(swing(now.time, 0.9), swing(now.time, 0.63, 0.3), 0) * 0.05 * calm
        var place = away, heading: Float = -1.4, landed: Float = 0
        if t < 10 {
            let k = ease(6, 10, t), loopy = sin(k * .pi)
            place = arc(away, onNose, k, lift: 0.35) + (V3(swing(now.time, 1.3) * 0.22, swing(now.time, 0.8) * 0.12, 0) * loopy * calm) + buzz * loopy
            heading = -1.4 + 1.15 * ease(8.6, 10, t)
            landed = ease(9.6, 10, t)
        } else if t < 15.55 {
            place = onNose
            heading = -0.25 + swing(now.time, 4.1) * 0.35 * calm * during(t, 10, 15.55)
            landed = 1
        } else if t < 17 {
            let k = (t - 15.55) / 1.45
            place = arc(onNose, flung, 1 - (1 - k) * (1 - k), lift: 0.3)
            heading = -0.25 + (-1.4 + 0.25) * k
            landed = 1 - ease(15.55, 15.75, t)
        } else {
            let circle = during(t, 17.4, 21.6, soft: 0.8), a = Float(loop(now.time, every: 1.9) / 1.9) * 2 * .pi
            let k = ease(21.6, 25.5, t)
            place = arc(flung, away, k, lift: 0.3) + V3(cos(a) * 0.26, sin(a * 2) * 0.08, sin(a) * 0.2) * circle * calm + buzz * (1 - k) * ease(17, 17.6, t)
            heading = -1.4 + 2.8 * ease(21.4, 22.4, t) - 2.8 * ease(27, 29, t)
        }
        let dizzy = during(t, 15.6, 17.2, soft: 0.2)
        let beeBody = move(place) * turnY(heading) * turnZ(2 * .pi * ease(15.6, 17.1, t) * (now.isCalm ? 0 : 1)) * turnX(0.25 * landed + 0.2 * dizzy) * grow(0.95)
        put(.bee, beeBody)
        for s in [Float(-1), 1] {
            let beat = 0.45 + swing(now.time, 0.17) * 0.45 * (1 - 0.85 * landed) * calm
            put(.beeWing, beeBody * move(s * 0.018, 0.043, -0.005) * turnY(s < 0 ? .pi : 0) * turnZ(beat) * turnY(s * 0.35))
        }
    }

    /// Rózsaszín virág a tehén szájában: a szirmok a tüsszentéskor szétrepülnek, a fűbe hullanak, majd új virág jön.
    private static func flowerScene(_ now: LandMoment, _ t: Float, _ head: simd_float4x4, _ turned: simd_quatf, _ put: (Part, simd_float4x4) -> Void) {
        let mouth: V3 = [0.055, -0.108, 0.232], bloom: V3 = [0.215, -0.072, 0.292]
        let fresh = 1 - ease(24.6, 25.4, t) + ease(26.6, 27.8, t)
        put(.stem, head * move(mouth) * grow(max(0.001, min(1, fresh))))
        let heart = head * move(bloom)
        put(.flowerEye, heart * move(0, 0, 0.012) * grow(max(0.001, min(1, fresh))))
        var random = SplitMix64(seed: 61)
        let count = 11
        for k in 0..<count {
            let around = Float(k) / Float(count) * 2 * .pi
            let attached = head * move(bloom) * turnZ(around) * V4(0, 0.022, 0, 1)
            let start = V3(attached.x, attached.y, attached.z)
            let floor: V3 = [1.45 + Float.random(in: 0...1.35, using: &random), 0.015 + Float(k) * 0.001, -0.75 + Float.random(in: -0.25...0.55, using: &random)]
            let hang = Float.random(in: 0.35...0.95, using: &random), long = Float.random(in: 2.4...4.2, using: &random)
            let fly = max(0, min(1, (t - 15.55) / long)), burst = 1 - (1 - fly) * (1 - fly) * (1 - fly)
            let drift = V3(sin(fly * 9 + Float(k)) * 0.10, 0, 0) * sin(fly * .pi) * (now.isCalm ? 0.3 : 1)
            let loose = arc(start, floor, burst, lift: hang) + drift
            let free = ease(15.55, 15.75, t) * (1 - ease(24.9, 25.5, t))
            // A visszaút a fűből a virágra zsugorítva történik, ezért nem látszik.
            let place = simd_mix(start, loose, V3(repeating: free))
            let flat = simd_quatf(angle: around, axis: [0, 1, 0]) * simd_quatf(angle: .pi / 2, axis: [1, 0, 0])
            let lift = simd_quatf(angle: sin(fly * 7 + Float(k)) * sin(fly * .pi), axis: normalize(V3(1, 0.3, 0.6)))
            // A röpülés két rögzített állás között fordul: a mozgó fejhez képest a gömbi átmenet átpördülhetne.
            let released = simd_quatf(angle: -0.3, axis: [0, 1, 0]) * simd_quatf(angle: around, axis: [0, 0, 1])
            let loosened = lift * simd_slerp(released, flat, ease(0, 0.6, fly))
            let spin = simd_slerp(turned * simd_quatf(angle: around, axis: [0, 0, 1]), loosened, free)
            let size = max(0.001, 1 - ease(24.2, 24.9, t) + ease(26.6 + Float(k) * 0.05, 27.6 + Float(k) * 0.05, t))
            put(.petal, move(place) * simd_float4x4(spin) * grow(min(1, size) * 1.05))
        }
    }

    // MARK: Sündisznó

    /// 38 mp: 7-ig beballag egy almával, 8,6-tól sorra hullanak rá a többiek, 19-től megfordul, 23–30 között az almakupac elsétál.
    private static func hedgehogScene(_ now: LandMoment, _ put: (Part, simd_float4x4) -> Void, _ add: ([SolidInstance]) -> Void) {
        let t = loop(now.time, every: 38, delay: 1.5), calm: Float = now.isCalm ? 0.35 : 1
        let x = keys(t, [(0, 4.1), (7.4, 1.55), (22.4, 1.55), (31, 4.3), (33, 4.1)])
        let yaw = keys(t, [(19.6, -Float.pi / 2 + 0.3), (22.6, Float.pi / 2 - 0.15), (32, Float.pi / 2 - 0.15), (35, -Float.pi / 2 + 0.3)])
        // Az érkező almák: ennyikor esnek, a kupacban ide.
        let drops: [Float] = [-5, 8.6, 10.8, 12.6, 13.6, 14.2, 14.8, 15.35, 15.9, 16.4, 16.85, 17.0, 17.4, 17.9]
        let pile: [V3] = [[0, 0.285, -0.04], [-0.10, 0.235, 0.02], [0.095, 0.24, -0.08], [-0.015, 0.36, -0.06], [0.14, 0.14, 0.02], [-0.135, 0.16, -0.11],
                          [-0.145, 0.085, 0.0], [0.145, 0.11, -0.10], [0.0, 0.20, -0.19], [-0.09, 0.325, 0.005], [0.09, 0.325, 0.0], [-0.08, 0.10, -0.17], [0.085, 0.10, -0.175], [0.006, 0.172, 0.20]]
        var squash: Float = 0
        for (k, when) in drops.enumerated() where k > 0 {
            // A magasabbról induló alma tovább esik.
            let since = t - when - (k < 4 ? 0.78 : 1.0)
            if since > 0, since < 1.6 { squash += exp(-since * 5) * sin(since * 17) * 0.16 * ease(0, 0.06, since) * (1 - ease(1.3, 1.6, since)) }
        }
        let walking = during(t, 0, 7.6, soft: 0.5) + during(t, 19.6, 30.8, soft: 0.5)
        let step = min(1, walking) * calm
        let waddle = swing(now.time, 0.55) * 0.07 * step + swing(now.time, 0.8) * during(t, 17.6, 19.6, soft: 0.3) * 0.10 * calm
        let size: Float = 1.45
        let foot = move(x, 0, -0.10) * turnY(yaw) * grow(size)
        let bent = foot * turnZ(waddle) * grow([1 + squash * 0.6, 1 - squash, 1 + squash * 0.3])
        put(.hedgehog, bent * move(0, abs(swing(now.time, 0.55)) * 0.012 * step, 0))
        for (k, leg) in [(Float(-1), Float(1)), (1, 1), (-1, -1), (1, -1)].enumerated() {
            let phase = swing(now.time, 0.55, k == 0 || k == 3 ? 0 : 0.5) * step
            put(.hedgehogFoot, foot * move(leg.0 * 0.095, max(0, phase) * 0.035, leg.1 * 0.10 + phase * 0.035))
        }
        let up = during(t, 7.6, 8.9, soft: 0.35) + during(t, 9.8, 11.1, soft: 0.35) + during(t, 11.9, 12.9, soft: 0.3)
        var target = simd_mix(V3(0.4, 0.9, 4), gazeTarget(now, 0.6), V3(repeating: now.attention))
        target += (V3(1.6, 3.2, 1.5) - target) * min(1, up)
        let hit = max(during(t, 9.2, 9.8, soft: 0.15), during(t, 11.4, 12.0, soft: 0.15), during(t, 13.2, 17.9, soft: 0.2) * 0.45, during(t, 18.85, 19.45, soft: 0.15))
        add(Gaze(ball: Part.hogEye.rawValue, pupil: Part.hogPupil.rawValue, radius: 0.032)
            .pose(bent, [[-0.042, 0.158, 0.160], [0.042, 0.158, 0.160]], target: target, blink: max(blinking(now.time, every: 3.9, delay: 2), hit), wide: 1 + 0.2 * min(1, up)))

        for (k, when) in drops.enumerated() {
            // Fennről, az ágról: a várakozó alma a fejünk fölött lóg.
            let hang: V3 = k < 4 ? [[2.15, 2.45, -0.3], [1.95, 2.40, -0.3], [1.74, 2.33, -0.28], [2.3, 2.32, -0.25]][k] : [1.6 + 0.13 * Float(k % 4), 3.15 + 0.05 * Float(k % 3), -0.3]
            let slot = bent * V4(pile[k], 1)
            let rest = V3(slot.x, slot.y, slot.z)
            var place = hang, grown: Float = 1, spin: Float = 0
            if when < 0 {
                place = rest
            } else if t < when {
                place.x += swing(now.time, 0.3, Double(k)) * 0.012 * during(t, when - 0.9, when, soft: 0.3) * calm
            } else if t < 33 {
                // Az esés ideje a magassággal nő, hogy két képkocka között ne ugorjon nagyot.
                let fall = min(1, (t - when) / ((hang.y - 0.2) * 0.37))
                let way = simd_mix(hang, rest, V3(repeating: fall * fall))
                place = V3(hang.x + (rest.x - hang.x) * fall, way.y, hang.z + (rest.z - hang.z) * fall)
                spin = fall * 2 * .pi
                // A kifutó kupac a képen kívül tűnik el.
                grown = 1 - ease(31.3, 32, t)
            } else {
                place = simd_mix(rest, hang, V3(repeating: ease(33, 34, t)))
                grown = ease(34.2 + Float(k) * 0.08, 35.4 + Float(k) * 0.08, t)
            }
            let lean = simd_quatf(angle: (Float(k % 5) - 2) * 0.22 + spin, axis: [0, 0, 1])
            put(.apple, move(place) * simd_float4x4(lean) * grow(max(0.001, grown * (k == 0 ? 1.0 : 1.08))))
        }
    }

    // MARK: Vakond

    /// 29 mp: 3-kor előbújik, szétnéz, 8-kor meglátja az almát; 9,4-kor lebukik, az alma a lyukba csapódik;
    /// 12-től alulról rángatja, 14-kor a fején hozza fel, megeszi, a csutkával a fején néz körül.
    private static func moleScene(_ now: LandMoment, _ put: (Part, simd_float4x4) -> Void, _ add: ([SolidInstance]) -> Void) {
        let t = loop(now.time, every: 29, delay: 5), calm: Float = now.isCalm ? 0.35 : 1
        let size: Float = 1.40
        let lift = keys(t, [(2.6, -0.50), (3.2, 0.05), (3.6, -0.01), (9.15, -0.01), (9.55, -0.50), (13.6, -0.50), (14.3, 0.05), (14.7, -0.01), (23.2, -0.01), (24.2, -0.55)])
        let looking = during(t, 4, 7.4, soft: 0.6) * sin((t - 4) * 1.9)
        let up = during(t, 7.6, 9.4, soft: 0.35)
        let happy = during(t, 14.4, 23, soft: 0.5)
        let watch = gazeTarget(now, 0.8)
        let toward = normalize(watch - moleSpot - [0, 0.3, 0])
        let free = max(0, 1 - up - abs(looking))
        let yaw = 0.25 + looking * 0.85 + toward.x * 0.5 * free * now.attention
        let chew = during(t, 16, 19.4, soft: 0.3)
        let base = move(moleSpot + [0, lift, 0]) * turnY(yaw) * grow(size)
        let tremble = swing(now.time, 0.3) * 0.006 * up * calm
        put(.mole, base * move(tremble, swing(now.time, 2.1) * 0.006 * calm, 0))
        let tilt = base * move(0, 0.19, 0) * turnX(-0.55 * up - 0.12 * toward.y * now.attention * free + swing(now.time, 0.42) * 0.07 * chew * calm) * turnZ(happy * swing(now.time, 2.2) * 0.08 * calm) * move(0, -0.19, 0)
        // A szemüveg a felnézéskor lecsúszik, majd visszaigazítja.
        let slip = during(t, 8.5, 11, soft: 0.3) * 0.5 + during(t, 4.6, 6.0, soft: 0.5)
        put(.moleGlasses, tilt * move(0, 0.222 - slip * 0.022, 0.140) * turnZ(slip * 0.10))
        var target = simd_mix(V3(0.3, 0.8, 4), watch, V3(repeating: now.attention))
        target += (V3(moleSpot.x, 2.4, 0.4) - target) * up
        add(Gaze(ball: Part.moleEye.rawValue, pupil: Part.molePupil.rawValue, radius: 0.034)
            .pose(tilt, [[-0.054, 0.225, 0.093], [0.054, 0.225, 0.093]], target: target,
                  blink: max(blinking(now.time, every: 3.1), during(t, 17, 19, soft: 0.4)), wide: 1 + 0.3 * up))
        // Mancsok a lyuk peremén, amíg kint van.
        let grip = ease(-0.25, -0.02, lift)
        for s in [Float(-1), 1] {
            let rim = moleSpot + [s * 0.165, 0.115, 0.135]
            let wave: Float = s > 0 ? during(t, 19.8, 22.6, soft: 0.4) : 0
            let hand = rim + V3(wave * 0.07, wave * 0.22 + wave * 0.03 * swing(now.time, 0.6) * calm, 0)
            put(.molePaw, move(hand) * turnZ(wave * (0.3 + 0.5 * swing(now.time, 0.6) * calm)) * turnX(-wave * 1.3) * grow(max(0.001, grip * size)))
        }

        // Az alma: lóg, pottyan, a lyukban rángatózik, a vakond fején jön elő, majd elfogy.
        let hang: V3 = [moleSpot.x - 0.02, 2.36, -0.22], plug = moleSpot + [0, 0.13, 0]
        let crownOfHead = tilt * V4(0, 0.335, 0.015, 1)
        let onHead = V3(crownOfHead.x, crownOfHead.y, crownOfHead.z) + [0, 0.085, 0]
        var place = hang, grown: Float = 1, turned: Float = 0
        if t < 9.2 {
            place.x += swing(now.time, 0.28) * 0.016 * during(t, 7.4, 9.2, soft: 0.3) * calm
        } else if t < 10.0 {
            let fall = (t - 9.2) / 0.8
            place = V3(hang.x + (plug.x - hang.x) * fall, hang.y + (plug.y - hang.y) * fall * fall, hang.z + (plug.z - hang.z) * fall)
            turned = 2 * .pi * fall
        } else if t < 13.6 {
            let thud = exp(-(t - 10) * 4) * sin((t - 10) * 18) * 0.06
            let tug = during(t, 11.4, 13.4, soft: 0.3)
            place = plug + [0, max(0, thud) + tug * 0.025 * (1 + swing(now.time, 0.35)) * calm - tug * 0.02, 0]
            turned = tug * swing(now.time, 0.55) * 0.35 * calm
        } else if t < 24.4 {
            place = simd_mix(plug, onHead, V3(repeating: ease(13.7, 14.2, t)))
            turned = happy * swing(now.time, 2.2) * 0.12 * calm
            grown = 1 - 0.25 * ease(16, 16.4, t) - 0.25 * ease(17.2, 17.5, t) - 0.499 * ease(18.4, 18.8, t)
        } else {
            place = simd_mix(onHead, hang, V3(repeating: ease(24.5, 25.5, t)))
            grown = max(0.001, 0.001 + ease(25.8, 27.6, t))
        }
        put(.apple, move(place) * turnZ(turned) * grow(max(0.001, grown * 1.25)))
        let eaten = ease(18.4, 18.9, t) * (1 - ease(24.2, 24.6, t))
        put(.core, move(onHead + [0, -0.01, 0]) * turnZ(0.25 + turned) * grow(max(0.001, eaten * 1.25)))
    }

    // MARK: Háttérélet

    private static func ambient(_ now: LandMoment, _ put: (Part, simd_float4x4) -> Void) {
        let calm: Float = now.isCalm ? 0.35 : 1
        put(.sails, move(mill + [0, 3.0, 0.98]) * turnZ(loop(now.time, every: now.isCalm ? 40 : 14) / (now.isCalm ? 40 : 14) * 2 * .pi) * grow(0.95))
        // Méhek a kas körül.
        for k in 0..<4 {
            let a = loop(now.time, every: 3.4 + Double(k) * 0.6) / (3.4 + Float(k) * 0.6) * 2 * .pi
            let p: V3 = [-3.2 + cos(a) * (0.35 + 0.1 * Float(k)) * calm, 0.75 + 0.18 * Float(k % 3) + sin(a * 3) * 0.08 * calm, -3.6 + sin(a) * 0.3 * calm]
            let body = move(p) * turnY(-a) * grow(0.85)
            put(.bee, body)
            for s in [Float(-1), 1] { put(.beeWing, body * move(s * 0.018, 0.043, 0) * turnY(s < 0 ? .pi : 0) * turnZ(0.45 + swing(now.time, 0.17, Double(k) * 0.2) * 0.4 * calm)) }
        }
        let homes: [(V3, Part)] = [([-2.45, 1.45, -1.8], .wingOrange), ([2.9, 1.55, -2.6], .wingBlue), ([-1.3, 0.75, -4.0], .wingYellow), ([1.6, 0.9, -3.9], .wingOrange),
                                   ([-3.0, 0.55, -0.4], .wingBlue), ([2.75, 0.5, 0.2], .wingYellow)]
        for (i, home) in homes.enumerated() {
            let s = Double(i) * 0.37
            let p = home.0 + V3(swing(now.time, 7.3, s) * 0.45 + swing(now.time, 2.9, s) * 0.12, swing(now.time, 4.1, s) * 0.18 + swing(now.time, 0.9, s) * 0.04,
                                swing(now.time, 5.7, s) * 0.25) * calm
            let body = move(p) * turnY(swing(now.time, 7.3, s + 0.25) * 1.2) * turnX(-0.5) * grow(1.15)
            put(.butterflyBody, body)
            let flap = 0.35 + swing(now.time, 0.42, s) * 0.75 * calm
            for side in [Float(-1), 1] { put(home.1, body * grow([side, 1, 1]) * turnZ(flap)) }
        }
        // Fecskék a magasban.
        for k in 0..<3 {
            let a = loop(now.time, every: 31, delay: Double(k) * 1.7) / 31 * 2 * .pi
            let p: V3 = [cos(a) * (8 + Float(k)), 6.0 + 0.6 * Float(k) + sin(a * 3) * 0.5, -19 + sin(a) * 6]
            let body = move(p) * turnY(-a - .pi / 2) * turnX(0.3) * grow(1.1)
            put(.bird, body)
            let flap = swing(now.time, 0.6, Double(k) * 0.3) * 0.6 * during(loop(now.time, every: 5, delay: Double(k)), 0, 3) * calm
            for s in [Float(-1), 1] { put(.birdWing, body * turnY(s < 0 ? .pi : 0) * turnX(-flap - 0.1)) }
        }
    }
}
