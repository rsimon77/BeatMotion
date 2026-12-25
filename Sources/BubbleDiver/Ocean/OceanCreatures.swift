import BeatCore
import Foundation
import simd

/// Az állatok hálói. Mindegyik +x felé néz, egységnyi hosszú: x = 0,5 az orr, x = −0,5 a farok.
enum Creatures {
    struct Fish {
        var top: Profile, bottom: Profile, width: Profile
        var dorsal: (from: Float, to: Float, height: Float) = (0.28, 0.82, 0.07)
        var anal: (from: Float, to: Float, height: Float) = (0.56, 0.83, 0.06)
        /// A farokuszony fél magassága, hossza és villássága.
        var tail: (height: Float, length: Float, fork: Float) = (0.13, 0.15, 0.5)
        var eye: (u: Float, y: Float, radius: Float) = (0.12, 0.03, 0.022)
        /// Hosszan kihúzott hátuszony-csúcs.
        var streamer: Float = 0
    }

    private static func same(_ points: [(Float, Float)]) -> (Profile, Profile) {
        (Profile(points), Profile(points.map { ($0.0, $0.1 * 0.94) }))
    }

    private static func fish(_ outline: [(Float, Float)], width: [(Float, Float)], _ change: (inout Fish) -> Void = { _ in }) -> OceanMesh {
        let (top, bottom) = same(outline)
        var spec = Fish(top: top, bottom: bottom, width: Profile(width))
        change(&spec)
        return mesh(spec)
    }

    static let sardine = fish([(0, 0.006), (0.05, 0.032), (0.15, 0.062), (0.35, 0.086), (0.6, 0.07), (0.8, 0.036), (0.93, 0.018), (1, 0.018)],
                              width: [(0, 0.005), (0.06, 0.022), (0.2, 0.04), (0.45, 0.045), (0.75, 0.022), (0.93, 0.008), (1, 0.004)]) {
        $0.dorsal = (0.42, 0.6, 0.055)
        $0.anal = (0.68, 0.84, 0.03)
        $0.tail = (0.1, 0.15, 0.75)
        $0.eye = (0.085, 0.012, 0.017)
    }

    static let tang = fish([(0, 0.018), (0.05, 0.06), (0.14, 0.15), (0.32, 0.235), (0.52, 0.24), (0.72, 0.155), (0.87, 0.045), (1, 0.034)],
                           width: [(0, 0.012), (0.1, 0.045), (0.3, 0.07), (0.6, 0.058), (0.87, 0.018), (1, 0.005)]) {
        $0.dorsal = (0.2, 0.86, 0.085)
        $0.anal = (0.42, 0.86, 0.075)
        $0.tail = (0.17, 0.14, 0.35)
        $0.eye = (0.13, 0.055, 0.024)
    }

    static let clown = fish([(0, 0.03), (0.05, 0.075), (0.17, 0.135), (0.38, 0.17), (0.6, 0.15), (0.8, 0.082), (0.93, 0.055), (1, 0.05)],
                            width: [(0, 0.018), (0.08, 0.06), (0.3, 0.095), (0.6, 0.075), (0.87, 0.026), (1, 0.006)]) {
        $0.dorsal = (0.26, 0.84, 0.075)
        $0.anal = (0.56, 0.84, 0.075)
        $0.tail = (0.115, 0.15, -0.35)
        $0.eye = (0.12, 0.045, 0.028)
    }

    static let butterfly = fish([(0, 0.01), (0.07, 0.024), (0.13, 0.075), (0.24, 0.19), (0.42, 0.285), (0.62, 0.275), (0.78, 0.155), (0.89, 0.045), (1, 0.038)],
                                width: [(0, 0.008), (0.1, 0.028), (0.3, 0.06), (0.6, 0.05), (0.89, 0.014), (1, 0.004)]) {
        $0.dorsal = (0.3, 0.86, 0.095)
        $0.anal = (0.5, 0.86, 0.09)
        $0.tail = (0.11, 0.13, 0)
        $0.eye = (0.155, 0.04, 0.024)
        $0.streamer = 0.5
    }

    static let anthias = fish([(0, 0.014), (0.06, 0.05), (0.18, 0.1), (0.38, 0.125), (0.6, 0.104), (0.8, 0.055), (0.93, 0.036), (1, 0.034)],
                              width: [(0, 0.01), (0.1, 0.04), (0.3, 0.058), (0.65, 0.042), (0.93, 0.012), (1, 0.004)]) {
        $0.dorsal = (0.24, 0.82, 0.075)
        $0.tail = (0.17, 0.22, 0.85)
        $0.eye = (0.1, 0.028, 0.024)
    }

    static let parrot = fish([(0, 0.045), (0.05, 0.088), (0.18, 0.138), (0.4, 0.16), (0.65, 0.135), (0.85, 0.07), (0.94, 0.058), (1, 0.056)],
                             width: [(0, 0.028), (0.08, 0.06), (0.3, 0.09), (0.6, 0.076), (0.9, 0.022), (1, 0.006)]) {
        $0.dorsal = (0.22, 0.88, 0.055)
        $0.anal = (0.56, 0.88, 0.045)
        $0.tail = (0.14, 0.15, 0.25)
        $0.eye = (0.13, 0.055, 0.018)
    }

    private static func mesh(_ f: Fish) -> OceanMesh {
        var mesh = OceanMesh()
        let rows = 30, sides = 16
        mesh.grid(rows, sides, wrap: true) { r, c in
            let u = pow(Float(r) / Float(rows - 1), 1.25), a = Float(c) / Float(sides) * 2 * .pi
            let up = cos(a), out = sin(a)
            // Enyhén szögletes keresztmetszet: a háton és a hason keskenyebb.
            let y = up > 0 ? up * f.top(u) : up * f.bottom(u), z = out * abs(out).squareRoot() * f.width(u)
            return ([0.5 - u, y, z], V4(u, up, 0, 0))
        }
        func ridge(_ range: (from: Float, to: Float, height: Float), _ sign: Float, streamer: Float = 0) {
            mesh.grid(16, 5) { r, c in
                let t = Float(r) / 15, k = Float(c) / 4, u = range.from + (range.to - range.from) * t
                let base = sign > 0 ? f.top(u) : f.bottom(u)
                let lobe = pow(sin(.pi * min(1, 0.12 + t * 0.8)), 0.6) * (0.75 + 0.35 * sin(t * 2.6))
                let point = range.height * (lobe + streamer * exp(-pow((t - 0.3) / 0.1, 2)))
                return ([0.5 - u - k * (0.05 + streamer * 0.12), sign * (base * 0.93 + point * k), 0], V4(k, t * 14, 1, 0))
            }
        }
        ridge(f.dorsal, 1, streamer: f.streamer)
        ridge(f.anal, -1)
        // A farokuszony a tőtől legyezőszerűen nyílik.
        mesh.grid(17, 9) { r, c in
            let s = Float(r) / 8 - 1, k = Float(c) / 8
            let reach = f.tail.length * (1 - f.tail.fork * (1 - pow(abs(s), 1.4)) * 0.75)
            let height = f.top(0.96) * 0.9 + (f.tail.height - f.top(0.96) * 0.9) * pow(k, 0.75)
            return ([-0.44 - k * reach, s * height, 0], V4(k, s * 9, 1, 0))
        }
        for side in [Float(1), -1] {
            let z = f.width(0.3) * side
            mesh.fin(root: [0.21, -0.02, z * 0.95], span: [-0.13, -0.035, 0.075 * side], chord: [-0.02, -0.075, 0], thickness: 0,
                     flex: side) { s in (-0.35 * s, 0.35 + 1.1 * sin(.pi * (0.15 + 0.8 * s))) }
            mesh.fin(root: [0.16, -f.bottom(0.34) * 0.88, z * 0.35], span: [-0.1, -0.075, 0.02 * side], chord: [-0.05, 0.01, 0],
                     thickness: 0) { s in (0, 1 - 0.8 * s) }
            let r = f.eye.radius
            mesh.ellipsoid([0.5 - f.eye.u, f.eye.y, f.width(f.eye.u) * 0.86 * side], [r, r, r * 0.55], aux: V4(0, side, 2, 0))
        }
        // A szem mintája a középpontjától mérve készül.
        mesh.computeNormals()
        return mesh
    }

    // MARK: Nagy állatok

    static let dolphin: OceanMesh = {
        var mesh = OceanMesh()
        let top = Profile([(0, 0.006), (0.02, 0.012), (0.07, 0.015), (0.105, 0.021), (0.13, 0.045), (0.17, 0.063), (0.24, 0.078), (0.36, 0.092),
                           (0.48, 0.09), (0.62, 0.07), (0.76, 0.044), (0.88, 0.024), (0.95, 0.014), (1, 0.006)])
        let bottom = Profile([(0, 0.006), (0.02, 0.012), (0.07, 0.018), (0.12, 0.03), (0.18, 0.05), (0.28, 0.076), (0.4, 0.086),
                              (0.52, 0.078), (0.66, 0.056), (0.78, 0.036), (0.88, 0.022), (0.95, 0.013), (1, 0.006)])
        let width = Profile([(0, 0.008), (0.03, 0.015), (0.09, 0.021), (0.13, 0.043), (0.18, 0.06), (0.3, 0.082), (0.42, 0.086),
                             (0.56, 0.07), (0.7, 0.042), (0.82, 0.02), (0.92, 0.011), (1, 0.006)])
        mesh.grid(52, 22, wrap: true) { r, c in
            let u = Float(r) / 51, a = Float(c) / 22 * 2 * .pi
            return ([0.5 - u, cos(a) * (cos(a) > 0 ? top(u) : bottom(u)), sin(a) * width(u)], V4(u, cos(a), 0, 0))
        }
        // Sarló alakú hátuszony.
        mesh.fin(root: [0.075, 0.08, 0], span: [-0.115, 0.098, 0], chord: [-0.135, 0, 0], thickness: 0.011, part: 3, rows: 14) { s in
            (0.1 * s * s, 1.05 * pow(1 - s, 0.75) + 0.05)
        }
        for side in [Float(1), -1] {
            mesh.fin(root: [0.255, -0.045, 0.052 * side], span: [-0.095, -0.07, 0.105 * side], chord: [-0.075, 0, 0], thickness: 0.009,
                     part: 3, flex: side, rows: 12) { s in (0.15 * s * s, 1 * pow(1 - s * 0.97, 0.6)) }
            // Vízszintes farokúszó, középen bevágva.
            mesh.fin(root: [-0.435, 0, 0], span: [-0.055, 0, 0.13 * side], chord: [-0.082, 0, 0], thickness: 0.008, part: 3, rows: 12) { s in
                (0.42 * s * s, 1.02 * pow(1 - s * 0.97, 0.65))
            }
            mesh.ellipsoid([0.327, 0.002, 0.0585 * side], [0.0068, 0.0055, 0.004], aux: V4(0, side, 2, 0))
        }
        mesh.computeNormals()
        return mesh
    }()

    /// Hosszúszárnyú bálna: a távolban úszik el.
    static let whale: OceanMesh = {
        var mesh = OceanMesh()
        let top = Profile([(0, 0.012), (0.04, 0.03), (0.12, 0.05), (0.25, 0.075), (0.42, 0.088), (0.6, 0.07), (0.78, 0.037), (0.92, 0.016), (1, 0.008)])
        let bottom = Profile([(0, 0.014), (0.04, 0.042), (0.14, 0.085), (0.28, 0.105), (0.42, 0.095), (0.6, 0.06), (0.78, 0.032), (0.92, 0.015), (1, 0.008)])
        let width = Profile([(0, 0.02), (0.05, 0.05), (0.15, 0.075), (0.3, 0.092), (0.45, 0.086), (0.62, 0.055), (0.8, 0.024), (0.92, 0.012), (1, 0.006)])
        mesh.grid(44, 24, wrap: true) { r, c in
            let u = Float(r) / 43, a = Float(c) / 24 * 2 * .pi
            // Az orra zárt: az üvegnél közelről látszik.
            let closed: Float = r == 0 ? 0 : 1
            return ([0.5 - u, cos(a) * (cos(a) > 0 ? top(u) : bottom(u)) * closed, sin(a) * width(u) * closed], V4(u, cos(a), 0, 0))
        }
        mesh.fin(root: [-0.1, 0.066, 0], span: [-0.05, 0.03, 0], chord: [-0.08, 0, 0], thickness: 0.008, part: 3) { s in (0.1 * s, 1 - 0.9 * s) }
        for side in [Float(1), -1] {
            mesh.fin(root: [0.21, -0.05, 0.07 * side], span: [-0.13, -0.08, 0.22 * side], chord: [-0.065, 0, 0], thickness: 0.011,
                     part: 3, flex: side * 1.6, rows: 16) { s in (0.06 * sin(s * 22) * (1 - s), 1 * pow(1 - s * 0.95, 0.4)) }
            mesh.fin(root: [-0.44, 0, 0], span: [-0.05, 0, 0.17 * side], chord: [-0.085, 0, 0], thickness: 0.009, part: 3, rows: 14) { s in
                (0.4 * s * s, pow(1 - s * 0.97, 0.6))
            }
            mesh.ellipsoid([0.31, -0.02, 0.076 * side], [0.006, 0.005, 0.005], aux: V4(0, side, 2, 0))
        }
        mesh.computeNormals()
        return mesh
    }()

    static let turtle: OceanMesh = {
        var mesh = OceanMesh()
        // Páncél: felül domború, alul lapos, hátrafelé csúcsosodik.
        mesh.grid(26, 32, wrap: true) { r, c in
            let a = Float(r) / 25 * .pi, b = Float(c) / 32 * 2 * .pi
            let x = cos(a), ring = sin(a), y = ring * cos(b), z = ring * sin(b)
            let narrow = 1 - 0.16 * max(0, -x) - 0.05 * max(0, x)
            return ([x * 0.33 - 0.03, y > 0 ? y * 0.135 : y * 0.055, z * 0.27 * narrow], V4(x, cos(b), y > -0.12 ? 0 : 4, 0))
        }
        let neck = [V3(0.27, 0.0, 0), [0.35, 0.02, 0], [0.4, 0.035, 0]]
        mesh.tube(neck, [0.06, 0.052, 0.05], sides: 12) { _ in V4(0, 0, 1, 0) }
        mesh.ellipsoid([0.44, 0.04, 0], [0.075, 0.05, 0.05], rows: 12, columns: 14, aux: V4(0, 0, 1, 0))
        for side in [Float(1), -1] {
            mesh.fin(root: [0.19, -0.005, 0.18 * side], span: [-0.16, 0, 0.4 * side], chord: [-0.13, 0, 0], thickness: 0.018,
                     flex: side, rows: 14) { s in (-0.7 * sin(.pi * s * 0.9) * 0.6, 0.85 * pow(1 - s * 0.94, 0.5) + 0.25 * s * (1 - s)) }
            mesh.fin(root: [-0.25, -0.01, 0.13 * side], span: [-0.16, 0, 0.13 * side], chord: [-0.1, 0, 0], thickness: 0.014,
                     flex: side * 0.35) { s in (0, 1 - 0.75 * s * s) }
            mesh.ellipsoid([0.475, 0.052, 0.04 * side], [0.011, 0.011, 0.007], aux: V4(0, side, 2, 0))
        }
        mesh.computeNormals()
        return mesh
    }()

    static let manta: OceanMesh = {
        var mesh = OceanMesh()
        for face in [Float(1), -1] {
            mesh.grid(49, 18) { r, c in
                let s = Float(r) / 24 - 1, k = Float(c) / 17, a = abs(s)
                let lead = 0.3 - 0.36 * pow(a, 1.25), width = 0.58 * pow(1 - a, 0.8) + 0.02
                let body = 0.075 * exp(-pow(a / 0.24, 2)) + 0.014 * (1 - a)
                return ([lead - k * width, face * body * pow(sin(.pi * pow(k, 0.7)), 0.8), s * 0.78], V4(s, k, face > 0 ? 0 : 4, 0))
            }
        }
        for side in [Float(1), -1] {
            mesh.fin(root: [0.27, -0.005, 0.105 * side], span: [0.13, -0.035, -0.02 * side], chord: [0, -0.05, 0], thickness: 0.008) { s in
                (0, 1 - 0.55 * s)
            }
            mesh.ellipsoid([0.262, 0.005, 0.14 * side], [0.014, 0.012, 0.01], aux: V4(0, side, 2, 0))
        }
        mesh.tube((0..<10).map { [-0.26 - Float($0) * 0.055, 0, 0] }, (0..<10).map { 0.012 * (1 - Float($0) / 10) + 0.001 }, sides: 6) { _ in V4(0, 0, 0, 0) }
        mesh.computeNormals()
        return mesh
    }()

    /// Medúza, a harang teteje y = 0-nál.
    static let jelly: OceanMesh = {
        var mesh = OceanMesh()
        mesh.grid(20, 36, wrap: true) { r, c in
            let t = Float(r) / 19, a = Float(c) / 36 * 2 * .pi, bend = t * 1.75
            let ring = 0.5 * sin(min(bend, 1.75)) * (1 + 0.035 * cos(a * 12) * t * t)
            return ([ring * cos(a), -0.42 * (1 - cos(bend)) , ring * sin(a)], V4(t, a, 0, t))
        }
        for i in 0..<22 {
            let a = Float(i) / 22 * 2 * .pi, long = 0.9 + 0.5 * valueNoise(Float(i) * 1.7, 3)
            mesh.tube((0..<14).map { [0.47 * cos(a), -0.48 - long * Float($0) / 13, 0.47 * sin(a)] },
                      (0..<14).map { 0.008 * (1 - 0.8 * Float($0) / 13) }, sides: 4) { r in V4(Float(r) / 13, a, 1, 1 + Float(r) / 13) }
        }
        for i in 0..<4 {
            let a = Float(i) / 4 * 2 * .pi
            mesh.grid(22, 4) { r, c in
                let t = Float(r) / 21, k = Float(c) / 3 - 0.5, frill = 0.05 * sin(t * 30 + Float(c) * 2)
                let reach = 0.05 + 0.05 * t
                return ([cos(a) * reach + k * 0.16 * (1 - t * 0.7) * -sin(a) + frill * cos(a), -0.2 - t * 1.05,
                         sin(a) * reach + k * 0.16 * (1 - t * 0.7) * cos(a) + frill * sin(a)], V4(t, a, 3, 1 + t))
            }
        }
        mesh.computeNormals()
        return mesh
    }()
}

/// A tengerfenék növényei, korallok és kövek. Alapjuk y = 0-nál, magasságuk kb. 1.
enum Reef {
    static let rock: OceanMesh = {
        var mesh = OceanMesh()
        mesh.grid(26, 36, wrap: true) { r, c in
            let a = Float(r) / 25 * .pi, b = Float(c) / 36 * 2 * .pi, d = V3(sin(a) * cos(b), cos(a), sin(a) * sin(b))
            let bump = fractalNoise(d.x * 1.9 + d.y * 1.3 + 9, d.z * 1.9 - d.y * 1.1 + 4), fine = fractalNoise(d.x * 5 + 2, (d.z + d.y) * 5)
            return (d * (0.55 + bump * 0.75 + fine * 0.16) * V3(1, 0.78, 1) + [0, 0.25, 0], V4(bump, fine, 0, 0))
        }
        mesh.computeNormals()
        return mesh
    }()

    static let staghorn = branching(seed: 3, planar: false)
    static let fan = branching(seed: 8, planar: true)

    private static func branching(seed: UInt64, planar: Bool) -> OceanMesh {
        var mesh = OceanMesh(), random = SplitMix64(seed: seed)
        func grow(_ from: V3, _ direction: V3, _ length: Float, _ radius: Float, _ depth: Int) {
            let steps = planar ? 4 : 5
            var points = [from], heading = direction
            for _ in 1..<steps {
                heading = normalize(heading + V3(random.float(-0.22...0.22), 0.09, planar ? 0 : random.float(-0.22...0.22)))
                points.append(points.last! + heading * length / Float(steps - 1))
            }
            let isTip = depth == 0
            mesh.tube(points, (0..<steps).map { i in
                let t = Float(i) / Float(steps - 1)
                return max(0.0015, radius * (1 - t * (isTip ? 0.85 : 0.28)))
            }, sides: planar ? 4 : 7) { i in V4(isTip ? Float(i) / Float(steps - 1) : 0, 0, 0, 0) }
            guard depth > 0 else { return }
            for i in 0..<(planar ? 3 : 3) {
                let spread: Float = planar ? 0.75 : 0.85
                let lean = planar ? V3((Float(i) - 1) * spread + random.float(-0.2...0.2), 0.25, 0)
                    : V3(random.float(-spread...spread), 0.3, random.float(-spread...spread))
                let start = points[max(1, steps - 1 - i % 2)]
                grow(start, normalize(heading + lean), length * random.float(0.66...0.86), radius * 0.68, depth - 1)
            }
        }
        for i in 0..<(planar ? 2 : 6) {
            let a = Float(i) / 6 * 2 * .pi + 0.4
            let out = planar ? V3(Float(i) * 0.7 - 0.35, 1, 0) : V3(cos(a) * 0.75, 1, sin(a) * 0.75)
            grow(planar ? .zero : V3(cos(a), 0, sin(a)) * 0.08, normalize(out), planar ? 0.27 : 0.32, planar ? 0.02 : 0.05, planar ? 5 : 3)
        }
        mesh.computeNormals()
        return mesh
    }

    static let brain: OceanMesh = {
        var mesh = OceanMesh()
        mesh.grid(30, 48, wrap: true) { r, c in
            let a = Float(r) / 29 * 1.75, b = Float(c) / 48 * 2 * .pi, d = V3(sin(a) * cos(b), cos(a), sin(a) * sin(b))
            return (d * V3(0.62, 0.52, 0.62) * (0.92 + 0.2 * valueNoise(d.x * 2 + 5, d.z * 2)) + [0, 0.08, 0], V4(b, a, 0, 0))
        }
        mesh.computeNormals()
        return mesh
    }()

    static let table: OceanMesh = {
        var mesh = OceanMesh()
        for (height, size, x) in [(Float(0.52), Float(1), Float(0)), (0.33, 0.62, 0.42), (0.7, 0.55, -0.28)] {
            mesh.tube([[x * 0.4, -0.1, 0], [x * 0.7, height * 0.6, 0], [x, height, 0]], [0.1, 0.07, 0.16], sides: 10) { _ in V4(0, 0, 0, 0) }
            for face in [Float(1), 0] {
                mesh.grid(14, 60, wrap: true) { r, c in
                    let t = Float(r) / 13, a = Float(c) / 60 * 2 * .pi
                    let edge = 0.62 * size * (0.86 + 0.28 * valueNoise(cos(a) * 2.4 + 6 + x, sin(a) * 2.4 + 6))
                    let bump = 0.035 * valueNoise(cos(a) * t * 16 + 40, sin(a) * t * 16 + 40) * face
                    return ([x + cos(a) * edge * t, height + 0.09 * t * t + bump - (1 - face) * 0.05 * (1 - t * t), sin(a) * edge * t], V4(t, face, 0, 0))
                }
            }
        }
        mesh.computeNormals()
        return mesh
    }()

    static let sponge: OceanMesh = {
        var mesh = OceanMesh(), random = SplitMix64(seed: 21)
        for i in 0..<7 {
            let a = Float(i) * 2.4, out: Float = i == 0 ? 0 : 0.2 + random.float(0...0.1), tall = random.float(0.55...1.05), lean = V3(cos(a), 0, sin(a))
            let points = (0..<12).map { k -> V3 in
                let t = min(1, Float(k) / 8), down = max(0, Float(k) - 8) * 0.09
                return lean * (out + 0.13 * t * t) + [0, (t - down) * tall, 0]
            }
            let radii = (0..<12).map { k -> Float in k <= 8 ? 0.075 + 0.04 * Float(k) / 8 + 0.01 * sin(Float(k) * 2.1) : 0.08 - 0.012 * Float(k - 8) }
            mesh.tube(points, radii, sides: 16) { k in V4(Float(k) / 8, 0, k > 8 ? 1 : 0, 0) }
        }
        mesh.computeNormals()
        return mesh
    }()

    static let anemone: OceanMesh = {
        var mesh = OceanMesh(), random = SplitMix64(seed: 5)
        mesh.ellipsoid([0, 0.1, 0], [0.42, 0.24, 0.42], aux: V4(0, 0, 0, 0))
        for i in 0..<130 {
            let r = 0.4 * (Float(i) / 130).squareRoot(), a = Float(i) * 2.399, out = V3(cos(a), 0, sin(a)), tall = random.float(0.4...0.62)
            let points = (0..<7).map { k -> V3 in
                let t = Float(k) / 6
                return out * (r + r * 0.9 * t * t) + [0, 0.24 + tall * t * (1 - 0.3 * t * r / 0.4), 0]
            }
            mesh.tube(points, (0..<7).map { $0 == 6 ? 0.012 : $0 == 5 ? 0.028 : 0.021 }, sides: 6) { k in V4(Float(k) / 6, 0, 0, 0) }
        }
        mesh.computeNormals()
        return mesh
    }()

    static let kelp: OceanMesh = {
        var mesh = OceanMesh(), random = SplitMix64(seed: 11)
        for stem in 0..<4 {
            let foot = V3(random.float(-0.05...0.05), 0, random.float(-0.05...0.05)), tall = 1 - Float(stem) * 0.14, twist = Float(stem) * 1.3
            func at(_ t: Float) -> V3 { foot * (1 + t * 1.5) + [0.022 * sin(t * 9 + twist), t * tall, 0.022 * cos(t * 8 + twist)] }
            mesh.tube((0..<24).map { at(Float($0) / 23) }, Array(repeating: 0.0028, count: 24), sides: 5) { k in V4(Float(k) / 23, 0, 0, 0) }
            for leaf in 0..<34 {
                let t = 0.06 + 0.93 * Float(leaf) / 34, a = Float(leaf) * 2.4 + twist, root = at(t), out = V3(cos(a), 0, sin(a))
                let long = random.float(0.075...0.12), side = V3(-sin(a), 0, cos(a))
                mesh.grid(8, 3) { r, c in
                    let s = Float(r) / 7, k = Float(c) - 1, width = 0.0125 * pow(sin(.pi * min(1, 0.08 + s * 0.92)), 0.7)
                    let ripple = 0.004 * sin(s * 14 + Float(leaf)) * k
                    return (root + out * long * s + V3(0, long * (0.55 * s - 0.75 * s * s) + ripple, 0) + side * width * k, V4(s, k, 1, 0))
                }
            }
        }
        mesh.computeNormals()
        return mesh
    }()

    static let grass: OceanMesh = {
        var mesh = OceanMesh(), random = SplitMix64(seed: 17)
        for i in 0..<46 {
            let r = 0.42 * (Float(i) / 46).squareRoot(), a = Float(i) * 2.399, tall = random.float(0.45...1), lean = V3(cos(a), 0, sin(a)), turn = random.float(0...3)
            mesh.grid(8, 2) { row, c in
                let t = Float(row) / 7, k = Float(c) - 0.5
                return (lean * (r + 0.22 * t * t) + V3(0, t * tall, 0) + V3(cos(turn), 0, sin(turn)) * k * 0.035 * (1 - t * 0.85), V4(t, k, 0, 0))
            }
        }
        mesh.computeNormals()
        return mesh
    }()

    static let starfish: OceanMesh = {
        var mesh = OceanMesh()
        mesh.grid(9, 60, wrap: true) { r, c in
            let t = Float(r) / 8, a = Float(c) / 60 * 2 * .pi, arm = pow(abs(cos(a * 2.5)), 2.2)
            let edge = 0.17 + 0.83 * arm
            return ([cos(a) * edge * t, 0.2 * (1 - t * t) * (0.35 + 0.65 * (1 - t)), sin(a) * edge * t], V4(t, arm, 0, 0))
        }
        mesh.computeNormals()
        return mesh
    }()

    /// A tengerfenék magassága: elöl-középen homokos tisztás, kétoldalt és hátul zátony.
    static func ground(_ x: Float, _ z: Float) -> Float {
        func ramp(_ v: Float, _ a: Float, _ b: Float) -> Float { let t = min(1, max(0, (v - a) / (b - a))); return t * t * (3 - 2 * t) }
        let far = -z, clear: Float = 3.4 + far * 0.16
        let sides = ramp(abs(x), clear, clear + 9), rough = fractalNoise(x * 0.17 + 20, z * 0.17 + 50)
        let ridge = ramp(far, 17, 30) * (1 - 0.65 * ramp(far, 34, 60))
        let hills = sides * (1.3 + 3.1 * rough) + ridge * (0.5 + 2.6 * pow(fractalNoise(x * 0.11 + 3, z * 0.09 + 8), 1.5) * 1.6)
        return hills + 0.25 * valueNoise(x * 0.35, z * 0.35 + 9) + (sides + ridge) * 0.35 * fractalNoise(x * 0.9, z * 0.9)
    }

    static let terrain: OceanMesh = {
        var mesh = OceanMesh()
        let rows = 200, columns = 220
        mesh.grid(rows, columns) { r, c in
            // A közelben sűrűbb a rács.
            let far = 78 * pow(Float(r) / Float(rows - 1), 1.7), z = 1 - far, x = (Float(c) / Float(columns - 1) * 2 - 1) * (9 + far * 0.95)
            return ([x, ground(x, z), z], .zero)
        }
        mesh.computeNormals()
        return mesh
    }()
}
