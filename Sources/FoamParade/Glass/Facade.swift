import BeatCore
import simd
import SolidKit

/// A házfal az ablaknyílásokkal: tégla, fehér keret, kőpárkány, alul az állvány deszkája, két oldalt a kötelek.
enum Facade {
    private static let brick = Paint(0xA5523C, rough: 0.92, pattern: .brick)
    private static let frame = Paint(0xF1EFE9, rough: 0.38)
    private static let stone = Paint(0xC9C2B4, rough: 0.85, pattern: .concrete)
    private static let steel = Paint(0x8E97A3, rough: 0.35, metal: 0.9, pattern: .brushed)
    private static let board = Paint(0xB58450, rough: 0.7, pattern: .planks, scale: 0.16)
    private static let rope = Paint(0xD8C08A, rough: 0.9, pattern: .weave)

    /// Egy emelet: ennyi méter után a fal képe ismétlődik (a téglasorok is).
    static let floor: Float = 6.8

    /// - Parameter reach: a kép széle középről, m-ben; a fal ennél kicsit nagyobb. `top`: a kép teteje.
    static func wall(panes: [GlassScene.Pane], reach: Float, top: Float) -> SolidMesh {
        var mesh = SolidMesh()
        let holes = panes.map { (low: SIMD2<Float>($0.origin), high: SIMD2<Float>($0.origin + $0.size)) }.sorted { $0.low.x < $1.low.x }
        func wall(_ low: SIMD2<Float>, _ high: SIMD2<Float>) {
            guard high.x > low.x, high.y > low.y else { return }
            mesh.box(V3((low.x + high.x) / 2, (low.y + high.y) / 2, -0.04), V3(high.x - low.x, high.y - low.y, 0.24), brick, round: 0.0003)
        }
        // Emelkedéskor a fal ablak alatti és fölötti része is látszik.
        let edge = reach + 0.6, low = -0.7 - floor, high = top + 0.6 + floor, rim: Float = 0.07
        var x = -edge
        for hole in holes {
            wall([x, low], [hole.low.x - rim, high])
            wall([hole.low.x - rim, low], [hole.high.x + rim, hole.low.y - rim])
            wall([hole.low.x - rim, hole.high.y + rim], [hole.high.x + rim, high])
            x = hole.high.x + rim
        }
        wall([x, low], [edge, high])

        for hole in holes {
            let middle = (hole.low + hole.high) / 2, size = hole.high - hole.low
            for side in [Float(-1), 1] {
                mesh.box([middle.x + side * (size.x / 2 + rim / 2), middle.y, 0.02], [rim, size.y + 2 * rim, 0.16], frame, round: 0.014)
                mesh.box([middle.x, middle.y + side * (size.y / 2 + rim / 2), 0.02], [size.x + 2 * rim, rim, 0.16], frame, round: 0.014)
                // Tömítés az üveg körül.
                mesh.box([middle.x + side * (size.x / 2 - 0.004), middle.y, 0.012], [0.014, size.y, 0.03], Paint(0x23262B, rough: 0.7), round: 0.003)
                mesh.box([middle.x, middle.y + side * (size.y / 2 - 0.004), 0.012], [size.x, 0.014, 0.03], Paint(0x23262B, rough: 0.7), round: 0.003)
            }
            mesh.box([middle.x, hole.low.y - rim - 0.035, 0.12], [size.x + 0.34, 0.07, 0.30], stone, round: 0.02)
            mesh.box([middle.x, hole.high.y + rim + 0.06, 0.09], [size.x + 0.30, 0.12, 0.10], stone, round: 0.02)
        }

        for (side, x) in [(Float(-1), holes.first?.low.x ?? 0), (1, holes.last?.high.x ?? 0)] {
            guard let hole = holes.first else { break }
            shutter(&mesh, edge: x + side * (rim + 0.02), side: side, low: hole.low.y - rim, high: hole.high.y + rim)
            let lamp = x + side * 0.92
            if abs(lamp) < reach { lantern(&mesh, at: [lamp, 1.78, 0.08]) }
            if abs(x) + 1.0 < reach { ivy(&mesh, side: side, from: x + side * 1.18, to: side * edge, top: 2.95) }
        }
        return mesh
    }

    /// Ami az állvánnyal együtt marad: deszka, korlát, kötelek, vödör.
    static func scaffold(reach: Float, isShared: Bool = false) -> SolidMesh {
        var mesh = SolidMesh()
        let edge = reach + 0.6
        mesh.box([0, -0.07, 0.62], [2 * edge, 0.06, 0.86], board, round: 0.012)
        mesh.box([0, -0.10, 1.07], [2 * edge, 0.12, 0.04], steel, round: 0.012)
        for side in [Float(-1), 1] {
            let x = side * ropeSide(reach)
            mesh.rod([x, -0.05, ropeDepth], [x, 0.16, ropeDepth], 0.030, steel)
        }
        // Két ablaknál középen áll, hogy ne lógjon a külső pedálra.
        bucket(&mesh, at: [isShared ? 0 : reach * 0.80, -0.04, 0.55])
        return mesh
    }

    /// Ennyivel van az állvány két kötele a fal előtt, és ilyen magasan van a tövük (m).
    private static let ropeDepth: Float = 0.75, ropeFoot: Float = 0.10

    /// Közelebb van a fal síkjánál, ezért beljebb kell állnia, hogy a képen maradjon; a kamera 5 m-re van.
    private static func ropeSide(_ reach: Float) -> Float { reach * (1 - ropeDepth / GlassRenderer.distance) - 0.10 }

    /// A két kötél, amely szélben kileng.
    static func ropes(reach: Float, top: Float) -> SolidMesh {
        var mesh = SolidMesh()
        for side in [Float(-1), 1] { mesh.rod([side * ropeSide(reach), ropeFoot, ropeDepth], [side * ropeSide(reach), top + 0.6, ropeDepth], 0.014, rope) }
        return mesh
    }

    /// A kötelek dőlése a tövüktől fölfelé, az állvánnyal együtt emelkedve.
    static func ropes(sway: Double, lift: Float) -> SolidInstance {
        var lean = matrix_identity_float4x4
        lean.columns.1.x = Float(tan(sway))
        return SolidInstance(part: 0, model: move(0, lift + ropeFoot, 0) * lean * move(0, -ropeFoot, 0))
    }

    /// Zsalugáter, a kerettől kifelé nyitva.
    private static func shutter(_ mesh: inout SolidMesh, edge: Float, side: Float, low: Float, high: Float) {
        let paint = Paint(0x2F6F73, rough: 0.5, pattern: .wood), wide: Float = 0.50, x = edge + side * wide / 2, y = (low + high) / 2, tall = high - low
        for s in [Float(-1), 1] { mesh.box([x + s * (wide / 2 - 0.03), y, 0.115], [0.06, tall, 0.045], paint, round: 0.008) }
        for k in [Float(0), 0.5, 1] { mesh.box([x, low + 0.04 + k * (tall - 0.08), 0.115], [wide - 0.08, 0.08, 0.040], paint, round: 0.006) }
        let count = Int(tall / 0.062)
        for i in 0..<count {
            let at = low + 0.09 + Float(i) * 0.062
            guard at < high - 0.08, abs(at - y) > 0.055 else { continue }
            var slat = SolidMesh()
            slat.box(.zero, [wide - 0.10, 0.060, 0.010], paint, round: 0.004)
            mesh.add(slat, at: move(x, at, 0.112) * turnX(-0.62))
        }
        for h in [Float(0.18), 0.82] { mesh.box([edge + side * 0.07, low + h * tall, 0.142], [0.16, 0.028, 0.010], Paint(0x20242A, rough: 0.5, metal: 0.8), round: 0.004) }
    }

    /// Kovácsoltvas fali lámpa; az üvege külön darab, mert este világít.
    private static func lantern(_ mesh: inout SolidMesh, at p: V3) {
        let iron = Paint(0x1D2126, rough: 0.45, metal: 0.7)
        mesh.box(p + [0, 0.02, 0.01], [0.08, 0.20, 0.02], iron, round: 0.01)
        mesh.tube([p + [0, 0.06, 0.02], p + [0, 0.17, 0.08], p + [0, 0.17, 0.17], p + [0, 0.10, 0.19]], [0.010], iron)
        mesh.lathe(p + [0, 0.05, 0.19], [[0.085, 0], [0.050, 0.04], [0.012, 0.065], [0, 0.07]], iron, columns: 6)
        mesh.lathe(p + [0, -0.15, 0.19], [[0, 0], [0.035, 0], [0.050, 0.015], [0.046, 0.022]], iron, columns: 6)
        for k in 0..<6 {
            let a = Float(k) / 6 * 2 * .pi
            mesh.rod(p + [cos(a) * 0.046, -0.13, 0.19 + sin(a) * 0.046], p + [cos(a) * 0.074, 0.05, 0.19 + sin(a) * 0.074], 0.004, iron)
        }
    }

    /// Repkény a fal szélén, föntről lefelé ritkulva.
    private static func ivy(_ mesh: inout SolidMesh, side: Float, from: Float, to: Float, top: Float) {
        var random = SplitMix64(seed: side < 0 ? 21 : 22)
        let greens: [UInt32] = [0x2F6B2E, 0x4C8F3A, 0x3B7A3A, 0x6AA84A]
        for stem in 0..<5 {
            var p = V3(from + (to - from) * (0.25 + Float(stem) * 0.19), top, 0.09), way: Float = 0
            let end = Float.random(in: 0.5...1.7, using: &random)
            var line = [p]
            while p.y > end {
                way += Float.random(in: -0.35...0.35, using: &random)
                way *= 0.8
                p += [way * 0.08, -0.09, 0]
                line.append(p)
                for _ in 0..<3 {
                    let size = Float.random(in: 0.030...0.058, using: &random) * min(1, 0.55 + (p.y - end) * 0.8)
                    var leaf = SolidMesh()
                    leaf.slab([[0, -1.1], [0.55, -0.45], [1, 0.05], [0.55, 0.25], [0.45, 0.75], [0, 0.5], [-0.45, 0.75], [-0.55, 0.25], [-1, 0.05], [-0.55, -0.45]].map { $0 * size },
                              z: 0, depth: 0.004, Paint(greens[Int.random(in: 0..<greens.count, using: &random)], rough: 0.5))
                    let off: V3 = [Float.random(in: -0.10...0.10, using: &random), Float.random(in: -0.05...0.05, using: &random), Float.random(in: 0.02...0.06, using: &random)]
                    mesh.add(leaf, at: move(p + off) * turnZ(Float.random(in: -0.9...0.9, using: &random)) * turnX(Float.random(in: -0.7...0.1, using: &random))
                        * turnY(Float.random(in: -0.5...0.5, using: &random)))
                }
            }
            if line.count > 1 { mesh.tube(line, [0.010, 0.005], Paint(0x5A4630, rough: 0.9), sides: 6, smooth: 2) }
        }
    }

    // MARK: Ami odakint mozog

    /// 0 lámpaüveg, 1 galambtest, 2 galambfej, 3 galambláb.
    static func parts() -> [SolidPart] {
        var glass = SolidMesh(), body = SolidMesh(), head = SolidMesh(), leg = SolidMesh()
        glass.lathe(.zero, [[0.040, 0], [0.068, 0.17]], Paint(0xFFE3AE, rough: 0.2, glow: 0.12), columns: 6)
        let grey = Paint(0x8C97A8, rough: 0.8), dark = Paint(0x59626F, rough: 0.8), red = Paint(0xD9584A, rough: 0.5)
        body.blob([.ball([0, 0.105, 0], 0.062, stretch: [1.45, 1, 1], grey), .limb([0.06, 0.125, 0], [0.085, 0.175, 0], 0.040, 0.027, Paint(0x4E8576, rough: 0.35)),
                   .limb([-0.07, 0.10, 0], [-0.175, 0.080, 0], 0.036, 0.014, dark), .ball([-0.02, 0.115, 0.045], 0.036, stretch: [1.9, 0.9, 0.7], dark),
                   .ball([-0.02, 0.115, -0.045], 0.036, stretch: [1.9, 0.9, 0.7], dark)], blend: 0.03, cell: 0.007)
        head.blob([.ball(.zero, 0.031, grey), .limb([0, -0.01, 0], [-0.012, -0.04, 0], 0.024, 0.024, Paint(0x6A4E86, rough: 0.35))], blend: 0.015, cell: 0.005)
        head.tube([[0.025, -0.002, 0], [0.055, -0.012, 0]], [0.009, 0.003], Paint(0xE0C9A0, rough: 0.4), sides: 8)
        for s in [Float(-1), 1] {
            head.ball([0.010, 0.007, s * 0.026], 0.009, Paint(0xF08A2A, rough: 0.1))
            head.ball([0.011, 0.007, s * 0.031], 0.005, Paint(0x080808, rough: 0.05))
        }
        leg.rod([0, 0, 0], [0, -0.055, 0], 0.005, red)
        for a in [Float(-0.6), 0, 0.6] { leg.rod([0, -0.055, 0], [0.028 * cos(a), -0.056, 0.028 * sin(a)], 0.004, red) }
        return [glass, body, head, leg].map { SolidPart(mesh: $0) }
    }

    /// A galamb a szemöldökpárkányon sétál, a fejét minden lépésnél előretolja, a végén megáll, és fejjel lefelé belép az ablakon.
    static func pose(_ now: RoomMoment, panes: [GlassScene.Pane], daylight: Double) -> [SolidInstance] {
        guard let first = panes.min(by: { $0.origin.x < $1.origin.x }), let last = panes.max(by: { $0.origin.x < $1.origin.x }) else { return [] }
        let low = Float(first.origin.x), high = Float(last.origin.x + last.size.x), glow = ease(1.6, 3, Float(daylight)) * 2.4
        var all = [low - 0.92, high + 0.92].map { SolidInstance(part: 0, model: move($0, 1.65, 0.27), tint: [1, 1, 1, glow]) }
        let ledge = Float(first.origin.y + first.size.y) + 0.19, left = low + 0.18, right = low + Float(first.size.x) - 0.25
        let t = now.isCalm ? 13 : loop(now.time, every: 34), ahead = ease(2, 11, t), back = ease(19, 28, t)
        let x = left + (right - left) * (ahead - back), walking = during(t, 2, 11, soft: 0.6) + during(t, 19, 28, soft: 0.6)
        let step = (t * 2.2).truncatingRemainder(dividingBy: 1), heading = .pi * (ease(17.6, 18.6, t) - ease(31, 32, t))
        let peek = during(t, 12.4, 16.8, soft: 0.6), base = move(x, ledge + 0.055, 0.10) * turnY(heading)
        let tilt = base * turnZ(-0.75 * peek)
        all.append(SolidInstance(part: 1, model: tilt * move(0, -0.045 - 0.01 * peek, 0) * turnZ(0.05 * walking * sin(step * 2 * .pi))))
        let thrust = walking * 0.022 * (step < 0.3 ? ease(0, 0.3, step) : 1 - ease(0.3, 1, step))
        all.append(SolidInstance(part: 2, model: tilt * move(0.092 + thrust + 0.02 * peek, 0.155 - 0.05 * peek, 0) * turnZ(-1.1 * peek) * turnX(peek * swing(now.time, 1.7) * 0.5)))
        for s in [Float(-1), 1] { all.append(SolidInstance(part: 3, model: base * move(0, 0, s * 0.022) * turnZ(walking * s * sin(step * 2 * .pi) * 0.45))) }
        return all
    }

    /// Habos vödör, benne gumikacsa úszik.
    private static func bucket(_ mesh: inout SolidMesh, at p: V3) {
        let blue = Paint(0x1F7FD0, rough: 0.35), foam = Paint(0xF6FBFF, rough: 0.6), yellow = Paint(0xFFCB1F, rough: 0.3)
        mesh.lathe(p, [[0, 0], [0.105, 0], [0.115, 0.012], [0.150, 0.235], [0.162, 0.245], [0.150, 0.252], [0.135, 0.235]], blue)
        mesh.blob([(-0.06, 0.02, 0.05), (0.05, 0.05, 0.055), (0.0, -0.05, 0.06), (-0.03, 0.07, 0.05), (0.075, -0.03, 0.045)].map {
            .ball(p + V3(Float($0.0), 0.245, Float($0.1)), Float($0.2), foam)
        }, blend: 0.03, cell: 0.009)
        let duck = p + [-0.01, 0.31, 0.04]
        mesh.blob([.ball(duck, 0.052, stretch: [1.25, 0.85, 1], yellow), .ball(duck + [0.045, 0.062, 0], 0.036, yellow),
                   .limb(duck + [-0.05, 0.01, 0], duck + [-0.085, 0.045, 0], 0.022, 0.008, yellow)], blend: 0.02, cell: 0.005)
        mesh.ball(duck + [0.086, 0.057, 0], [0.018, 0.007, 0.014], Paint(0xFF7A1A, rough: 0.35))
        for side in [Float(-1), 1] { mesh.ball(duck + [0.064, 0.074, side * 0.024], 0.007, Paint(0x101010, rough: 0.1)) }
    }
}
