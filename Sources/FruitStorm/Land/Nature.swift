import BeatCore
import Foundation
import simd
import SolidKit

/// Ismétlődő, 0…1 értékű zaj a domborzathoz; ugyanarra a helyre mindig ugyanaz.
func bumps(_ x: Float, _ z: Float) -> Float {
    func corner(_ x: Float, _ z: Float) -> Float {
        let v = sin(x * 127.1 + z * 311.7) * 43758.547
        return v - v.rounded(.down)
    }
    let i = x.rounded(.down), j = z.rounded(.down), u = ease(0, 1, x - i), v = ease(0, 1, z - j)
    let a = corner(i, j) * (1 - u) + corner(i + 1, j) * u, b = corner(i, j + 1) * (1 - u) + corner(i + 1, j + 1) * u
    return a * (1 - v) + b * v
}

extension SolidMesh {
    /// Szabálytalan szikla: gyűrött gömb.
    mutating func boulder(_ center: V3, _ size: V3, _ paint: Paint, seed: Float) {
        func point(_ s: Float, _ t: Float) -> V3 {
            let a = s * .pi, b = t * 2 * .pi, n: V3 = [sin(a) * cos(b), cos(a), sin(a) * sin(b)]
            // A gömb két vetületéből vett zaj a t = 0 varratnál is összeér.
            let lump = bumps(n.x * 1.9 + seed, n.y * 1.9 + n.z * 1.3) + 0.45 * bumps(n.z * 4.1 + seed * 3, n.x * 3.7 + n.y * 2.9)
            return center + n * size * (0.62 + 0.42 * lump)
        }
        surface(22, 34, paint) { s, t in
            let e: Float = 0.012, u = point(min(1, s + e), t) - point(max(0, s - e), t), v = point(s, t + e) - point(s, t - e)
            let n = cross(v, u), out = point(s, t) - center
            guard length(n) > 1e-7 else { return (point(s, t), [0, s < 0.5 ? 1 : -1, 0]) }
            return (point(s, t), normalize(dot(n, out) < 0 ? -n : n))
        }
    }

    /// Hajlított, két oldalról látható levél: a tőtől a `tip`-ig, középen a legszélesebb.
    mutating func blade(_ root: V3, _ tip: V3, width: Float, droop: Float, side: V3 = [0, 0, 1], fold: Float = 0.25, _ paint: Paint, steps: Int = 6) {
        let way = tip - root, across = normalize(cross(way, abs(dot(normalize(way), side)) > 0.95 ? [0, 1, 0] : side))
        let up = normalize(cross(across, way)) * (cross(across, way).y < 0 ? -1 : 1)
        func rib(_ t: Float) -> V3 { root + way * t + [0, -droop * t * t, 0] }
        for half in [Float(-1), 1] {
            surfaceStrip(steps, paint) { t, k in
                let wide = width * pow(max(0, sin(.pi * min(1, 0.06 + t * 0.94))), 0.7) * k * half
                let p = rib(t) + across * wide - up * abs(wide) * fold
                return (p, normalize(up + across * half * fold))
            }
        }
    }

    /// Szalag: `steps` lépés hosszában, kettő széltében.
    private mutating func surfaceStrip(_ steps: Int, _ paint: Paint, _ point: (Float, Float) -> (V3, V3)) {
        // A `surface` körbeér, ezért a szalag oda-vissza megy rajta: ugyanaz a lap, két irányból.
        surface(steps + 1, 2, paint) { s, t in point(s, t < 0.25 ? 0 : 1) }
    }

    /// Kókuszpálma: ívelt, gyűrűs törzs, sok szeletelt levél.
    static func palm(height: Float, lean: Float, seed: UInt64) -> SolidMesh {
        var m = SolidMesh(), random = SplitMix64(seed: seed)
        let bark = Paint(0x8A6A4C, rough: 0.9, pattern: .bark), top: V3 = [lean, height, 0]
        func spine(_ t: Float) -> V3 { [lean * t * t, height * t, 0] }
        m.tube((0...8).map { spine(Float($0) / 8) }, (0...8).map { 0.13 - 0.055 * Float($0) / 8 + ($0 == 0 ? 0.05 : 0) }, bark, sides: 12, smooth: 3)
        for i in 1..<Int(height / 0.13) {
            let t = Float(i) * 0.13 / height
            m.ring(spine(t), normal: [2 * lean * t / height, 1, 0], radius: 0.122 - 0.05 * t, thickness: 0.014, bark)
        }
        let greens: [UInt32] = [0x3F8F3A, 0x57A544, 0x2F7A36, 0x74B34A]
        for k in 0..<13 {
            let a = Float(k) * 2.399, lift = Float.random(in: -0.10...0.75, using: &random), long = Float.random(in: 1.15...1.55, using: &random)
            let way = normalize(V3(cos(a), lift, sin(a))), paint = Paint(greens[k % 4], rough: 0.45, pattern: .leaf)
            func rib(_ t: Float) -> V3 { top + way * long * t + [0, -0.85 * t * t * long * 0.75, 0] }
            m.tube((0...5).map { rib(Float($0) / 5) }, [0.018, 0.015, 0.012, 0.009, 0.006, 0.003], Paint(0x9AA84E, rough: 0.6), sides: 5, smooth: 2)
            let across = normalize(cross(way, [0, 1, 0]))
            for j in 2..<20 {
                let t = Float(j) / 20, size = 0.40 * pow(sin(.pi * min(1, t * 0.86 + 0.12)), 0.6)
                let ahead = normalize(rib(t + 0.03) - rib(t))
                for s in [Float(-1), 1] {
                    let tip = rib(t) + (across * s * 0.85 + ahead * 0.55 + [0, -0.22, 0]) * size
                    m.blade(rib(t), tip, width: 0.026, droop: 0.05, side: ahead, fold: 0.1, paint, steps: 3)
                }
            }
        }
        for (x, z) in [(Float(0.12), Float(0.05)), (-0.08, 0.11), (0.0, -0.12)] {
            m.ball(top + [x, -0.12, z], [0.085, 0.10, 0.085], Paint(0x6B4A2A, rough: 0.85, pattern: .bark), rows: 12, columns: 16)
        }
        return m
    }

    /// Fűcsomó.
    static func tuft(height: Float, blades: Int, color: UInt32, seed: UInt64) -> SolidMesh {
        var m = SolidMesh(), random = SplitMix64(seed: seed)
        for _ in 0..<blades {
            let a = Float.random(in: 0..<(2 * .pi), using: &random), r = Float.random(in: 0...0.07, using: &random), out = Float.random(in: 0.05...0.35, using: &random)
            let root: V3 = [cos(a) * r, 0, sin(a) * r], h = height * Float.random(in: 0.55...1, using: &random)
            m.blade(root, root + [cos(a) * out * height, h, sin(a) * out * height], width: 0.007, droop: height * 0.12, fold: 0.1, Paint(color, rough: 0.6, pattern: .leaf), steps: 3)
        }
        return m
    }
}

/// Egy állat szempárja: szemgolyó, a célpont felé néző pupilla és szemhéj helyett lapuló golyó pislogáskor.
struct Gaze {
    var ball: Int, pupil: Int
    var radius: Float

    /// - Parameters:
    ///   - spots: a szemek helye a fej saját terében; a +z a fej eleje.
    ///   - scale: a pupilla helye és mérete az 1 egység sugarú golyóhoz képest.
    func pose(_ head: simd_float4x4, _ spots: [V3], target: V3, blink: Float, wide: Float = 1) -> [SolidInstance] {
        let local = head.inverse * V4(target, 1)
        return spots.flatMap { spot -> [SolidInstance] in
            let way = normalize(V3(local.x - spot.x, local.y - spot.y, max(0.15, local.z - spot.z)))
            let side = max(-0.5, min(0.5, way.x)), up = max(-0.45, min(0.45, way.y)), eye = head * move(spot)
            return [SolidInstance(part: ball, model: eye * grow([1, 1 - 0.92 * blink, 1])),
                    SolidInstance(part: pupil, model: eye * move(V3(side, up * (1 - blink), 0.80) * radius) * grow([wide, max(0.05, wide * (1 - blink)), 1]))]
        }
    }

    static func ballMesh(_ radius: Float, _ paint: Paint = Paint(0xFBFAF4, rough: 0.08)) -> SolidMesh {
        var m = SolidMesh()
        m.ball(.zero, radius, paint)
        return m
    }

    /// Fekete pupilla fehér csillanással.
    static func pupilMesh(_ radius: Float) -> SolidMesh {
        var m = SolidMesh()
        m.ball(.zero, [radius * 0.55, radius * 0.55, radius * 0.28], Paint(0x07070A, rough: 0.05))
        m.ball([-radius * 0.18, radius * 0.20, radius * 0.24], radius * 0.13, Paint(0xFFFFFF, rough: 0.2, glow: 0.5))
        return m
    }
}

/// Pislogás: 0 nyitva, 1 csukva.
func blinking(_ time: Double, every: Double = 4.3, delay: Double = 0) -> Float { during(loop(time, every: every, delay: delay), 0.2, 0.44, soft: 0.1) }
