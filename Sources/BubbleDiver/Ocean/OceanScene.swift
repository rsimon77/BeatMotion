import BeatCore
import Foundation
import simd

/// Egyezik az árnyaló `Instance` elrendezésével.
struct OceanInstance {
    var model: simd_float4x4
    var color: V4
    var color2: V4
    var anim: V4
    var extra: V4 = .zero
}

enum OceanModel: Int, CaseIterable {
    case terrain, rock, staghorn, brain, table, sponge, fan, anemone, kelp, grass, starfish
    case sardine, tang, clown, butterfly, anthias, parrot, dolphin, whale, turtle, manta, jelly

    /// Eddig tart a mozdulatlan díszlet; ezek helye egyszer készül el.
    var isStatic: Bool { rawValue <= Self.starfish.rawValue }

    var mesh: OceanMesh {
        switch self {
        case .terrain: Reef.terrain
        case .rock: Reef.rock
        case .staghorn: Reef.staghorn
        case .brain: Reef.brain
        case .table: Reef.table
        case .sponge: Reef.sponge
        case .fan: Reef.fan
        case .anemone: Reef.anemone
        case .kelp: Reef.kelp
        case .grass: Reef.grass
        case .starfish: Reef.starfish
        case .sardine: Creatures.sardine
        case .tang: Creatures.tang
        case .clown: Creatures.clown
        case .butterfly: Creatures.butterfly
        case .anthias: Creatures.anthias
        case .parrot: Creatures.parrot
        case .dolphin: Creatures.dolphin
        case .whale: Creatures.whale
        case .turtle: Creatures.turtle
        case .manta: Creatures.manta
        case .jelly: Creatures.jelly
        }
    }
}

/// Mi hol van a tengerben egy adott pillanatban. Minden pálya az idő folytonos függvénye, így semmi nem ugrik.
enum OceanScene {
    typealias Group = (model: OceanModel, instances: [OceanInstance])

    // MARK: Díszlet

    static let reef: [Group] = {
        var random = SplitMix64(seed: 77)
        var groups: [OceanModel: [OceanInstance]] = [:]
        groups[.terrain] = [OceanInstance(model: matrix_identity_float4x4, color: .one, color2: .one, anim: [0, 0, 0, 30])]

        func place(_ model: OceanModel, _ x: Float, _ z: Float, _ size: V3, sink: Float = 0.05, tilt: Float = 0.12, sway: Float = 0,
                   material: Float, _ color: V3, _ color2: V3) {
            let turn = simd_quatf(angle: random.float(0...(2 * .pi)), axis: [0, 1, 0])
            let lean = simd_quatf(angle: random.float(-tilt...tilt), axis: normalize([random.float(-1...1), 0, random.float(-1...1.01)]))
            var m = simd_float4x4(lean * turn) * simd_float4x4(diagonal: V4(size, 1))
            m.columns.3 = [x, Reef.ground(x, z) - sink * size.y, z, 1]
            groups[model, default: []].append(OceanInstance(model: m, color: V4(color, 1), color2: V4(color2, 1), anim: [0, sway, 0, material],
                                                            extra: [random.float(0...1), 0, 0, 0]))
        }
        /// Véletlen hely a zátonyon; a középső tisztás szabad marad.
        func spot(_ near: Float, _ far: Float) -> (Float, Float) {
            while true {
                let z = -random.float(near...far), half = 3 - z * 0.92, x = random.float(-half...half)
                if abs(x) > 2.7 - z * 0.13 || -z > 19 { return (x, z) }
            }
        }
        let corals: [(V3, V3)] = [([0.62, 0.20, 0.10], [1.0, 0.72, 0.42]), ([0.42, 0.13, 0.42], [0.95, 0.62, 0.98]), ([0.20, 0.30, 0.55], [0.65, 0.85, 1.0]),
                                  ([0.62, 0.42, 0.10], [1.0, 0.92, 0.55]), ([0.62, 0.13, 0.20], [1.0, 0.60, 0.62]), ([0.20, 0.42, 0.16], [0.75, 0.98, 0.50])]
        func hue() -> (V3, V3) { corals[Int(random.next() % UInt64(corals.count))] }

        for _ in 0..<46 { let (x, z) = spot(3, 34), s = random.float(0.5...1.9); place(.rock, x, z, [s, s * random.float(0.6...1.3), s], sink: 0.2, tilt: 0.4, material: 20, .one, .one) }
        for _ in 0..<54 { let (x, z) = spot(2.4, 24), s = random.float(0.7...1.7), c = hue(); place(.staghorn, x, z, [s, s, s], material: 21, c.0, c.1) }
        for _ in 0..<26 { let (x, z) = spot(2.4, 22), s = random.float(0.6...1.7), c = hue(); place(.brain, x, z, [s, s, s], sink: 0.12, material: 22, c.1 * V3(0.62, 0.55, 0.5), c.0) }
        for _ in 0..<20 { let (x, z) = spot(4, 25), s = random.float(1...2.3), c = hue(); place(.table, x, z, [s, s * 0.85, s], material: 23, c.0 * 0.9, c.1) }
        for _ in 0..<20 { let (x, z) = spot(2.6, 20), s = random.float(0.8...1.7), c = hue(); place(.sponge, x, z, [s, s, s], material: 24, c.0 * 0.8, c.0 * 1.1 + c.1 * 0.12) }
        for _ in 0..<20 { let (x, z) = spot(3, 22), s = random.float(1.2...2.4), c = hue(); place(.fan, x, z, [s, s, s], sway: 0.05, material: 21, c.0, c.1) }
        for _ in 0..<12 { let (x, z) = spot(2.6, 14), s = random.float(0.6...1), c = hue(); place(.anemone, x, z, [s, s, s], sway: 0.16, material: 28, c.0, c.1) }
        // A bohóchalak otthona, jól látható helyen.
        for (x, z) in anemones { place(.anemone, x, z, [1, 1, 1], tilt: 0.02, sway: 0.16, material: 28, [0.45, 0.16, 0.42], [1.0, 0.78, 0.92]) }
        for i in 0..<20 {
            let side: Float = i % 2 == 0 ? 1 : -1, z = -random.float(5...24), x = side * (3.6 - z * 0.52 + random.float(-0.5...4))
            let tall = random.float(6...10.5)
            place(.kelp, x, z, [tall, tall, tall], sink: 0.01, tilt: 0.03, sway: 0.75, material: 26, [0.045, 0.06, 0.006], [0.30, 0.25, 0.025])
        }
        for _ in 0..<70 { let (x, z) = spot(2.2, 18), s = random.float(0.4...1); place(.grass, x, z, [s, s, s], sway: 0.14, material: 27, [0.02, 0.09, 0.02], [0.17, 0.38, 0.07]) }
        for i in 0..<9 {
            let z = -random.float(3.4...11), x = random.float(-1...1) * (2.4 - z * 0.2), s = random.float(0.13...0.24)
            place(.starfish, x, z, [s, s, s], sink: -0.02, tilt: 0.05, material: 29, i % 2 == 0 ? [0.85, 0.22, 0.05] : [0.55, 0.12, 0.35], .one)
        }
        return OceanModel.allCases.compactMap { model in groups[model].map { (model, $0) } }
    }()

    static let anemones: [(Float, Float)] = [(-3.5, -4.4), (3.9, -5.4)]

    // MARK: Állatok

    /// Helyzet és irány egy pályán: a pálya deriváltja felé néz, kanyarban bedől.
    private static func swimmer(_ time: Double, size: V3, bank: Float = 0, level: Float = 1, _ path: (Double) -> SIMD3<Double>) -> simd_float4x4 {
        let h = 0.08, a = path(time - h), p = path(time), b = path(time + h)
        let velocity = (b - a) / (2 * h), turn = (b - 2 * p + a) / (h * h)
        var heading = V3(velocity)
        heading.y *= level
        let l = length(heading)
        heading = l > 1e-4 ? heading / l : [1, 0, 0]
        var up: V3 = [0, 1, 0]
        if bank > 0 { up = normalize(up + V3(turn) * bank / max(0.4, l)) }
        let side = normalize(cross(heading, up)), top = cross(side, heading)
        return simd_float4x4(V4(heading * size.x, 0), V4(top * size.y, 0), V4(side * size.z, 0), V4(V3(p), 1))
    }

    private struct School {
        var model: OceanModel, material: Float, count: Int
        var size: ClosedRange<Double>
        var center: SIMD3<Double>, reach: SIMD3<Double>
        /// Egy kör ideje; negatívnál visszafelé.
        var period: Double, phase: Double
        var spread: SIMD3<Double>
        /// Ennyi másodperccel lemaradva követi az utolsó az elsőt.
        var tail: Double
        var beat: Double
        var color: V3, color2: V3
    }

    private static let schools: [School] = [
        // Nagy ezüst rajok hátul és középen.
        School(model: .sardine, material: 1, count: 190, size: 0.34...0.46, center: [0, 5.2, -12], reach: [7.5, 0.9, 4.5], period: 52, phase: 0.4,
               spread: [0.8, 0.95, 0.9], tail: 4.6, beat: 2.3, color: [0.05, 0.17, 0.25], color2: [0.75, 0.68, 0.30]),
        School(model: .sardine, material: 1, count: 120, size: 0.36...0.5, center: [3, 7.2, -21], reach: [12, 0.8, 5], period: -70, phase: 2.6,
               spread: [0.9, 0.8, 1.0], tail: 5, beat: 2.1, color: [0.05, 0.17, 0.25], color2: [0.75, 0.68, 0.30]),
        School(model: .anthias, material: 6, count: 46, size: 0.24...0.36, center: [-5.2, 2.7, -8], reach: [1.3, 0.35, 1.0], period: 24, phase: 1,
               spread: [1.2, 0.75, 1.0], tail: 9, beat: 2.4, color: [0.95, 0.27, 0.08], color2: [1.0, 0.45, 0.62]),
        School(model: .anthias, material: 6, count: 46, size: 0.24...0.36, center: [5.8, 2.9, -9.5], reach: [1.5, 0.35, 1.1], period: -27, phase: 3,
               spread: [1.3, 0.8, 1.0], tail: 9, beat: 2.4, color: [0.92, 0.20, 0.36], color2: [1.0, 0.62, 0.20]),
        School(model: .tang, material: 2, count: 16, size: 0.42...0.6, center: [1.6, 3.3, -7], reach: [4.8, 0.6, 2.8], period: 44, phase: 4,
               spread: [0.7, 0.55, 0.7], tail: 4.5, beat: 1.6, color: [0.015, 0.10, 0.80], color2: [1.0, 0.80, 0.02]),
        School(model: .tang, material: 3, count: 20, size: 0.36...0.5, center: [-1.8, 2.5, -6], reach: [4.0, 0.5, 2.3], period: -39, phase: 1.2,
               spread: [0.7, 0.5, 0.6], tail: 5, beat: 1.7, color: [1.0, 0.74, 0.01], color2: [1.0, 0.90, 0.25]),
        School(model: .butterfly, material: 5, count: 5, size: 0.46...0.58, center: [-3.8, 2.7, -6.2], reach: [2.2, 0.4, 1.2], period: 31, phase: 5,
               spread: [0.4, 0.35, 0.35], tail: 3, beat: 1.3, color: [1.0, 0.72, 0.03], color2: [0.32, 0.26, 0.10]),
        School(model: .butterfly, material: 5, count: 4, size: 0.46...0.58, center: [4.2, 3.4, -7], reach: [2.0, 0.4, 1.3], period: -34, phase: 2,
               spread: [0.4, 0.35, 0.35], tail: 3, beat: 1.3, color: [1.0, 0.72, 0.03], color2: [0.32, 0.26, 0.10]),
        School(model: .parrot, material: 7, count: 6, size: 0.75...1.05, center: [0, 1.9, -11], reach: [7.5, 0.4, 2.4], period: 58, phase: 0,
               spread: [1.0, 0.5, 0.8], tail: 7, beat: 1.1, color: [0.03, 0.48, 0.52], color2: [0.10, 0.72, 0.42]),
    ]

    private static func noise(_ i: Int, _ k: Int) -> Double {
        var g = SplitMix64(seed: UInt64(i &* 7_919 &+ k &* 104_729 &+ 1))
        return Double(g.next() >> 11) * 0x1p-53
    }

    /// Az állatok a vendéggel együtt, ha épp úton van.
    static func creatures(at t: Double, visitor: OceanVisitor?, tau: Double, aspect: Float, calm: Bool = false) -> [Group] {
        var groups = creatures(at: t)
        if let guest = visitor?.group(tau: tau, camera: OceanCamera(time: t, aspect: aspect), calm: calm) { groups.append(guest) }
        return groups
    }

    static func creatures(at t: Double) -> [Group] {
        var groups: [OceanModel: [OceanInstance]] = [:]
        func add(_ model: OceanModel, _ matrix: simd_float4x4, phase: Double, amount: Float, kind: Float, material: Float, _ color: V3 = .one,
                 _ color2: V3 = .one, seed: Double) {
            groups[model, default: []].append(OceanInstance(
                model: matrix, color: V4(color, 1), color2: V4(color2, 1),
                anim: [Float(phase.truncatingRemainder(dividingBy: 20 * .pi)), amount, kind, material], extra: [Float(seed), 0, 0, 0]))
        }

        for (s, school) in schools.enumerated() {
            let w = 2 * .pi / school.period
            for i in 0..<school.count {
                let id = s * 1000 + i, r = { (k: Int) in noise(id, k) }
                // Közel egyenletesen töltik ki a gömböt.
                let around = r(1) * 2 * .pi, tall = r(2) * 2 - 1, out = pow(r(3), 0.45), ring = (1 - tall * tall).squareRoot()
                let offset = SIMD3(cos(around) * ring, tall, sin(around) * ring) * out * school.spread, lag = r(4) * school.tail
                let matrix = swimmer(t, size: V3(repeating: Float(school.size.lowerBound + (school.size.upperBound - school.size.lowerBound) * r(5))),
                                     bank: 0.12, level: 0.55) { time in
                    let k = w * (time - lag) + school.phase
                    let c = school.center + school.reach * SIMD3(sin(k), sin(k * 2.3 + school.phase), cos(k))
                    let wander = SIMD3(sin(time * (0.5 + 0.4 * r(6)) + around), 0.7 * sin(time * (0.6 + 0.4 * r(7)) + 3 * around),
                                       cos(time * (0.45 + 0.4 * r(8)) + 2 * around)) * 0.16
                    // A raj lélegzik: lassan szétnyílik és összezár.
                    return c + offset * (1 + 0.25 * sin(time * 0.35 + school.phase)) + wander
                }
                add(school.model, matrix, phase: t * school.beat * 2 * .pi * (0.85 + 0.3 * r(9)) + around, amount: 0.085, kind: 1,
                    material: school.material, school.color, school.color2, seed: r(10))
            }
        }
        // Bohóchalak a két tengeri rózsa körül.
        for (a, home) in anemones.enumerated() {
            let y = Double(Reef.ground(home.0, home.1)) + 0.85
            for i in 0..<4 {
                let k = Double(i) * 1.7 + Double(a), size = Float(0.36 - 0.05 * Double(i))
                let matrix = swimmer(t, size: V3(repeating: size), level: 0.4) { time in
                    [Double(home.0) + 0.6 * sin(time * (0.42 + 0.05 * k) + k), y + 0.16 * sin(time * 0.8 + k * 2) + 0.06 * Double(i),
                     Double(home.1) + 0.45 + 0.35 * cos(time * (0.37 + 0.05 * k) + k * 1.4)]
                }
                add(.clown, matrix, phase: t * 13 + k, amount: 0.1, kind: 1, material: 4, [1.0, 0.24, 0.01], [1.0, 0.42, 0.04], seed: noise(i, a))
            }
        }
        // Delfincsalád: elöl elsuhan, hátul visszakanyarodik.
        for i in 0..<5 {
            let k = Double(i), calf = i == 4, lag = [0, 0.75, 1.5, 2.6, 0.5][i], size = Float(calf ? 1.55 : 2.7 + 0.18 * sin(k * 2))
            let side = SIMD3(0, [0, 0.75, -0.55, 0.35, -0.75][i], [0, -1.2, 0.9, -0.5, 0.9][i])
            let matrix = swimmer(t, size: V3(repeating: size), bank: 0.22) { time in
                let w = 2 * .pi / 46 * (time - lag) + 1.35
                return side + [13 * sin(w), 4.7 + 1.1 * sin(w * 3 + 0.4), -11 + 6.2 * cos(w)]
            }
            add(.dolphin, matrix, phase: (t - lag) * (calf ? 7.6 : 6), amount: 0.062, kind: 2, material: 8, seed: noise(i, 40))
        }
        let whale = swimmer(t, size: V3(repeating: 13), bank: 0.1) { time in
            let w = 2 * .pi / 150 * time + 5.6
            return [34 * sin(w), 9.2 + 1.2 * sin(w * 2.6), -33 + 9 * cos(w)]
        }
        add(.whale, whale, phase: t * 1.25, amount: 0.07, kind: 2, material: 9, seed: 0.3)
        for i in 0..<2 {
            let k = Double(i)
            let matrix = swimmer(t, size: V3(repeating: Float(1.9 - 0.4 * k)), bank: 0.15, level: 0.8) { time in
                let w = 2 * .pi / (84 + 22 * k) * time * (i == 0 ? 1 : -1) + 5.2 + 2.4 * k
                return [8 * sin(w), 3.9 + 1.1 * k + 0.6 * sin(w * 3), -10.5 - 2 * k + 3.8 * cos(w)]
            }
            add(.turtle, matrix, phase: t * 1.9 + k * 2, amount: 0.23, kind: 4, material: 10, seed: noise(i, 41))
        }
        for i in 0..<2 {
            let k = Double(i)
            let matrix = swimmer(t, size: V3(repeating: Float(3.4 - 0.7 * k)), bank: 0.3) { time in
                let w = 2 * .pi / (76 + 14 * k) * time + 2.7 + 2.9 * k
                return [12 * sin(w), 7 + 0.9 * sin(w * 2.4 + k), -18 + 6.5 * cos(w)]
            }
            add(.manta, matrix, phase: t * 1.7 + k * 1.6, amount: 0.24, kind: 5, material: 12, seed: noise(i, 42))
        }
        for i in 0..<9 {
            let k = Double(i), size = Float(0.5 + 0.5 * noise(i, 43)), beat = t * (1.5 + 0.4 * noise(i, 44)) + k
            var m = simd_float4x4(simd_quatf(angle: Float(0.22 * sin(t * 0.21 + k)), axis: [0, 0, 1])) * simd_float4x4(diagonal: [size, size, size, 1])
            let x = (noise(i, 45) * 2 - 1) * 8 + 0.8 * sin(t * 0.06 + k), z = -7 - 9 * noise(i, 46)
            m.columns.3 = [Float(x), Float(5.4 + 2.2 * noise(i, 47) + 0.9 * sin(t * 0.11 + k * 2) + 0.07 * sin(beat - 1)), Float(z), 1]
            let warm = i % 3 == 0
            add(.jelly, m, phase: beat, amount: 0, kind: 6, material: 0, warm ? [0.75, 0.35, 0.75] : [0.35, 0.65, 0.95],
                warm ? [1.0, 0.72, 0.92] : [0.72, 0.95, 1.0], seed: 0)
        }
        return OceanModel.allCases.compactMap { model in groups[model].map { (model, $0) } }
    }
}
