import BeatCore
import FoamCore
import simd
import SolidKit

/// Egyezik az árnyaló `Decal` elrendezésével: az üvegre simuló rajz (folt, vetett árnyék, fénykarika).
struct Decal {
    /// A négyszög bal alsó és jobb felső sarka a z = 0 síkban.
    var quad: V4
    /// xy: közép, z: fajta, w: a folt haladása.
    var a: V4
    /// Fajtánként más: irány, sarok, méret.
    var b: V4
}

/// Az ablak előtti tárgyak: szerszámok, galamb, pedálok. Minden kódból készül, a mozdulat az időből jön.
enum Props {
    static let maxStains = 12, maxTools = 8, maxPedals = 4
    /// Ennyi árnyék, illetve folt és darab fér a pufferekbe.
    static let decals = maxStains + maxTools + maxPedals + 1, instances = 128
    private static let distance: Float = 5

    enum Part: Hashable {
        case sponge(Int), foamPile, brush(Int), squeegee(Int), wideSqueegee(Int)
        case body, head, wing, tail, leg, feather, blob
        case pedalBase, pedalPad
    }

    struct Item {
        var part: Part
        var model: simd_float4x4
        var tint: V4 = [1, 1, 1, 0]
        /// x: a gumi előrehajlása (m), y: a sörték elhajlása (m).
        var bend: SIMD2<Float> = .zero
    }

    // MARK: Elhelyezés

    /// A képernyőn a `spot` helyén látszó, az üvegtől `z`-re lévő pont.
    private static func front(_ spot: SIMD2<Float>, _ z: Float, _ eye: V3) -> V3 {
        let k = (distance - z) / distance
        return [eye.x + (spot.x - eye.x) * k, eye.y + (spot.y - eye.y) * k, z]
    }

    private static func soft(_ v: SIMD2<Float>, _ full: Float) -> (way: SIMD2<Float>, strength: Float) {
        let speed = length(v)
        return speed > 1e-4 ? (v / speed, min(1, speed / full)) : (.zero, 0)
    }

    /// A lehúzó nyelének iránya: nyugalomban lefelé, mozgás közben a haladás felé, mert a gumi mögötte vonszolódik.
    private static func handle(_ tool: ToolLook) -> (way: SIMD2<Float>, lead: Float) {
        let across = SIMD2<Float>(tool.blade.across), side = SIMD2(-across.y, across.x)
        let rest = side.y < -0.01 ? side : side.y > 0.01 ? -side : side.x > 0 ? side : -side
        let speed = dot(SIMD2<Float>(tool.velocity), rest), way = speed < -0.15 ? -rest : rest
        return (way, 0.027 + 0.030 * min(1, abs(speed)))
    }

    /// - Parameter lift: ennyivel van a kamera az állvánnyal a fal nullpontja fölött.
    static func tools(_ tools: [ToolLook], eye: V3, lift: Float, time: Double, isCalm: Bool) -> (items: [Item], shadows: [Decal]) {
        var items: [Item] = [], shadows: [Decal] = []
        for tool in tools.prefix(maxTools) {
            let spot = SIMD2<Float>(tool.blade.center) + [0, lift]
            let width = Float(min(3, max(0.1, tool.width))), centimeters = Int((width * 100).rounded())
            let raised: Float = tool.isTouching ? 0 : 0.14
            let big: Float = tool.isTouching ? 1 : 1.07
            let v = SIMD2<Float>(tool.velocity)
            let kind: Float
            var turned = SIMD2<Float>(0, -1)
            switch tool.kind {
            case .sponge:
                kind = 4
                let (way, s) = soft(v, 1.2)
                let at = front(spot, 0.01 + raised, eye)
                // Dől a mozgás felé, és abban az irányban összenyomódik.
                let lean = s > 0 ? turn(0.55 * s, [-way.y, way.x, 0]) * turnZ(-way.x * s * 0.16) : matrix_identity_float4x4
                let along = atan2(way.y, way.x), squash = turnZ(along) * grow([1 - 0.20 * s, 1 + 0.08 * s, 1]) * turnZ(-along)
                let breathe: Float = isCalm || !tool.isTouching ? 0 : 0.012 * swing(time, 0.45) * s
                items.append(Item(part: .sponge(centimeters), model: move(at) * squash * lean * turnX(-0.20) * grow(big + breathe)))
                if s > 0.05, tool.isTouching {
                    // A hab feltorlódik a szivacs előtt.
                    let ahead = spot + way * width * 0.50
                    items.append(Item(part: .foamPile, model: move(front(ahead, 0.02, eye)) * turnZ(along) * grow(width / 0.30 * (0.45 + 0.55 * s))))
                }
            case .brush:
                kind = 6
                let at = front(spot, 0.01 + raised, eye), face: Float = v.x < -0.15 ? -1 : 1
                let roll = max(-0.28, min(0.28, -v.x * 0.14 + v.y * face * 0.08))
                let mirrored = face < 0 ? turnY(.pi) * move(0, 0, -0.09) : matrix_identity_float4x4
                items.append(Item(part: .brush(centimeters), model: move(at) * turnZ(roll) * mirrored * turnX(-0.12) * grow(width / 0.24 * big),
                                  bend: [0, -face * max(-1, min(1, v.x)) * 0.030]))
            case .squeegee, .wideSqueegee:
                let wide = tool.kind == .wideSqueegee
                kind = wide ? 7 : 5
                let (way, lead) = handle(tool)
                turned = way
                let angle = atan2(-way.x, way.y), at = front(spot, 0.004 + raised, eye)
                items.append(Item(part: wide ? .wideSqueegee(centimeters) : .squeegee(centimeters),
                                  model: move(at) * turnZ(angle) * grow(big), bend: [tool.isTouching ? lead : 0.024, 0]))
            }
            let reach = max(width / 2, 0.2) + 0.3
            shadows.append(Decal(quad: [spot.x - reach, spot.y - reach, spot.x + reach, spot.y + reach],
                                 a: [spot.x, spot.y, kind, tool.isTouching ? 0 : 1], b: [turned.x, turned.y, width, 0]))
        }
        return (items, shadows)
    }

    /// A foltok az üveg saját koordinátáin maradnak.
    static func stains(_ panes: [GlassScene.Pane]) -> [Decal] {
        var all: [Decal] = []
        for pane in panes.prefix(2) {
            let low = SIMD2<Float>(pane.origin), high = SIMD2<Float>(pane.origin + pane.size)
            for stain in pane.stains where !stain.isDone && all.count < maxStains {
                let c = SIMD2<Float>(stain.center), progress = Float(max(0, stain.progress))
                let seed = Float((stain.center.x * 13.7 + stain.center.y * 7.3).truncatingRemainder(dividingBy: 10))
                var kind: Float = 0, b = V4(seed, 0, 0, 0), half: Float = 0.21
                switch stain.kind {
                case .mud: break
                case .web:
                    kind = 1
                    half = 0.30
                    // A legközelebbi felső sarok.
                    let corner = SIMD2(c.x - low.x < high.x - c.x ? low.x : high.x, high.y)
                    b = [corner.x - c.x, corner.y - c.y, seed, 0]
                case .dropping:
                    kind = 2
                    half = 0.24
                case .sticker:
                    kind = 3
                    half = 0.36
                    b = [Float(stain.peel.x), Float(stain.peel.y), seed, 0]
                }
                var quad = V4(c.x - half, c.y - half, c.x + half, c.y + half)
                if stain.kind == .web { quad = [max(quad.x, low.x), max(quad.y, low.y), min(quad.z, high.x), min(quad.w, high.y)] }
                all.append(Decal(quad: quad, a: [c.x, c.y, kind, progress], b: b))
            }
        }
        return all
    }

    /// A galamb: berepül, tipeg, a farkát az üveg felé fordítja, aztán ijedten vagy peckesen elrepül.
    static func pigeon(_ look: PigeonLook, isCalm: Bool) -> (items: [Item], shadows: [Decal]) {
        let gone = Float(look.leaving ?? -1)
        guard gone < 1.2 else { return ([], []) }
        var items: [Item] = [], shadows: [Decal] = []
        let age = Float(max(0, look.age)), place = SIMD2<Float>(look.place), side: Float = place.x < 0 ? -1 : 1
        let arriving = 1 - ease(0, 0.5, age), leaving = gone >= 0
        var at = place + [side * arriving * 1.5, arriving * arriving * 0.5]
        if leaving {
            at += look.chased ? [side * gone * 0.8, gone * 1.5 + gone * gone * 0.5] : [side * gone * gone * 1.1, gone * 0.45 + gone * gone * 0.8]
        }
        let flies = arriving > 0.02 || leaving
        // Tipegés: lassú oda-vissza, biccentő fejjel.
        let strolls: Float = flies || isCalm ? 0 : ease(0.5, 0.9, age) * (1 - ease(2.8, 3.2, age))
        let pace = age * 5.2
        at.x += sin(age * 1.7) * 0.055 * strolls
        at.y += abs(sin(pace)) * 0.012 * strolls
        let away = leaving || flies ? 0 : ease(3, 3.7, age)
        let walking: Float = cos(age * 1.7) > 0 ? 0 : .pi
        // −π/2: a néző felé néz; a farka ilyenkor az üveg felé áll.
        let front = -Float.pi / 2
        let heading = flies ? front : walking + (front - walking) * away
        let strain = away * ease(3.6, 4.4, age)
        let wiggle: Float = isCalm ? 0 : strain * sin(age * 22) * 0.10
        let body = move(at.x, at.y - 0.025 * strain, 0.22) * turnY(heading + wiggle) * turnZ(flies ? 0 : 0.07 * sin(pace) * strolls)
        items.append(Item(part: .body, model: body * grow([1, 1 - 0.07 * strain, 1])))
        items.append(Item(part: .tail, model: body * move(-0.13, -0.02, 0) * turnZ(-0.15 - 0.75 * strain) * turnX(wiggle * 2)))
        let scared = leaving && look.chased
        let peck = strolls * max(0, sin(pace)) * 0.035
        let headYaw = front + (flies ? 0 : (walking == 0 ? 0.45 : -0.45) * (1 - away))
        let head = move(at.x, at.y - 0.025 * strain, 0.22) * turnY(heading) * move(0.07 + peck, 0.165 - peck * 0.4 - 0.02 * strain, 0)
        items.append(Item(part: .head, model: move(head.place) * turnY(headYaw) * turnZ(flies ? 0 : 0.10 * sin(age * 2.3)) * grow(scared ? 1.12 : 1)))
        for s in [Float(-1), 1] {
            let flap = sin((leaving ? gone : age) * (scared ? 34 : leaving ? 19 : 24)) * 0.85 + 0.25
            // Állva a test mellé simul, hátrafelé; repülve kitárva csapkod.
            let pose = flies ? move(0, 0.045, s * 0.105) * turnY(s > 0 ? 0 : .pi) * turnX(-flap) * grow(1.25)
                : move(0.055, 0.012, s * 0.128) * turnZ(0.12) * turnY(-.pi / 2) * turnZ(s * .pi / 2) * grow(0.82)
            items.append(Item(part: .wing, model: body * pose))
            let swingLeg: Float = sin(pace + (s > 0 ? 0 : .pi)) * 0.45 * strolls + (flies ? 0.9 : 0)
            items.append(Item(part: .leg, model: body * move(0.01, -0.10, s * 0.065) * turnZ(swingLeg)))
        }
        if scared {
            for i in 0..<9 {
                let k = Float(i), a = k * 2.39996, far = 0.34 * ease(0, 0.5, gone) * (0.6 + 0.4 * sin(k * 7.1))
                let p = place + [cos(a) * far, sin(a) * far * 0.7 + 0.05 - gone * gone * 0.22]
                items.append(Item(part: .feather, model: move(p.x, p.y, 0.25) * turnZ(a + gone * (2 + k.truncatingRemainder(dividingBy: 3))) * turnY(gone * 3 + k)
                    * grow(1 - ease(0.9, 1.2, gone))))
            }
        } else if leaving, gone < 0.4 {
            // Ívben hullik az üvegre; a galamb előtt marad, hogy jól látsszon.
            let t = gone / 0.4, p = arc([place.x - side * 0.14, place.y - 0.08, 0.5], [place.x, 0.95, 0.4], t, lift: 0.30)
            items.append(Item(part: .blob, model: move(p) * grow([0.034, 0.054, 0.034]), tint: [0.93, 0.92, 0.82, 0.1]))
            items.append(Item(part: .blob, model: move(p + [0.007, -0.016, 0.03]) * grow(0.019), tint: [0.14, 0.18, 0.08, 0]))
        }
        if !flies { shadows.append(Decal(quad: [at.x - 0.4, at.y - 0.4, at.x + 0.4, at.y + 0.4], a: [at.x, at.y, 9, 0], b: .zero)) }
        return (items, shadows)
    }

    /// Gumis padlópedál az állványon; lenyomva víz fröccsen belőle.
    static func pedals(_ pedals: [PedalLook], eye: V3, lift: Float, time: Double) -> (items: [Item], shadows: [Decal]) {
        var items: [Item] = [], shadows: [Decal] = []
        for pedal in pedals.prefix(maxPedals) {
            let x = Float(pedal.x), press = Float(min(1, max(0, pedal.press))), glow = Float(min(1, max(0, pedal.glow)))
            let spot = SIMD2<Float>(x, 0.10 + lift)
            let base = move(front(spot, 0.45, eye)) * turnX(0.42) * grow(0.91)
            items.append(Item(part: .pedalBase, model: base))
            let gold = V3(1, 1, 1) + (V3(30, 2.6, 0.05) - V3(1, 1, 1)) * glow
            items.append(Item(part: .pedalPad, model: base * move(0, 0.028 - 0.045 * press, 0), tint: V4(gold, 0.06 * glow)))
            shadows.append(Decal(quad: [x - 0.45, spot.y - 0.22, x + 0.45, spot.y + 0.22], a: [x, spot.y, 8, 0], b: [glow, 0, 0, 0]))
            let count = Int((press * 18).rounded())
            for i in 0..<count {
                let k = Float(i), t = loop(time + Double(i) * 0.6 / 18, every: 0.6) / 0.6, side: Float = i % 2 == 0 ? -1 : 1
                let far = 0.08 + 0.13 * (k * 0.37).truncatingRemainder(dividingBy: 1), high = 0.14 + 0.16 * (k * 0.61).truncatingRemainder(dividingBy: 1)
                let p = arc([x + side * 0.19, spot.y, 0.55], [x + side * (0.19 + far), spot.y - 0.08, 0.6], t, lift: high)
                items.append(Item(part: .blob, model: move(front([p.x, p.y], p.z, eye)) * grow((0.023 - 0.010 * t) * press.squareRoot()), tint: [0.22, 0.62, 1.0, 0.22]))
            }
        }
        return (items, shadows)
    }

    // MARK: Hálók

    static func mesh(_ part: Part) -> SolidPart {
        var mesh = SolidMesh()
        switch part {
        case .sponge(let width): sponge(&mesh, Float(width) / 100 / 0.30)
        case .foamPile: foamPile(&mesh)
        case .brush: brush(&mesh)
        case .squeegee(let width): squeegee(&mesh, Float(width) / 100, wide: false)
        case .wideSqueegee(let width): squeegee(&mesh, Float(width) / 100, wide: true)
        case .body: pigeonBody(&mesh)
        case .head: pigeonHead(&mesh)
        case .wing: pigeonWing(&mesh)
        case .tail: pigeonTail(&mesh)
        case .leg: pigeonLeg(&mesh)
        case .feather:
            mesh.slab([[0, -0.05], [0.016, -0.02], [0.019, 0.02], [0.009, 0.046], [0, 0.052], [-0.009, 0.046], [-0.019, 0.02], [-0.016, -0.02]], z: 0, depth: 0.004,
                      Paint(0xB9C3D4, rough: 0.7))
            mesh.rod([0, -0.07, 0], [0, 0.03, 0], 0.0025, Paint(0x4A5262, rough: 0.6))
        case .blob: mesh.ball(.zero, 1, Paint(0xFFFFFF, rough: 0.12))
        case .pedalBase: pedalBase(&mesh)
        case .pedalPad: pedalPad(&mesh)
        }
        return SolidPart(mesh: mesh)
    }

    private static let foam = Paint(0xF2F9FF, rough: 0.25, glow: 0.07)

    private static func sponge(_ mesh: inout SolidMesh, _ scale: Float) {
        var m = SolidMesh(), random = SplitMix64(seed: 41)
        func pick(_ range: ClosedRange<Float>) -> Float { Float.random(in: range, using: &random) }
        m.box([0, -0.016, 0.045], [0.30, 0.172, 0.074], Paint(0xFFC819, rough: 0.92), round: 0.036)
        m.box([0, 0.082, 0.045], [0.296, 0.050, 0.082], Paint(0x1F9A48, rough: 0.98, pattern: .concrete), round: 0.020)
        // Likacsok: rácsra szórva, hogy ne érjenek össze.
        for row in 0..<4 {
            for column in 0..<7 {
                let x = -0.115 + Float(column) * 0.037 + (row % 2 == 0 ? 0 : 0.018) + pick(-0.008...0.008)
                let y = -0.082 + Float(row) * 0.036 + pick(-0.007...0.007), r = pick(0.005...0.0125)
                if abs(x) < 0.128 { m.ball([x, y, 0.0815], [r, r * 0.8, 0.0035], Paint(0xC57A08, rough: 1)) }
            }
        }
        // Hab a szivacs szélein.
        for i in 0..<34 {
            let t = Float(i) / 33, a = Float.pi * (0.93 + 1.14 * t)
            let x = cos(a) * 0.155 + pick(-0.012...0.012), y = -0.035 + max(-0.072, sin(a) * 0.135) + pick(-0.012...0.012)
            m.ball([x, y, pick(0.055...0.095)], pick(0.011...0.029), foam)
        }
        for (x, y, r) in [(-0.135, 0.108, 0.024), (-0.102, 0.118, 0.016), (0.148, 0.094, 0.019), (-0.168, 0.075, 0.012), (0.175, 0.125, 0.011), (0.12, 0.128, 0.008)] as [(Float, Float, Float)] {
            m.ball([x, y, 0.07], r, foam)
        }
        mesh.add(m, at: grow(scale))
    }

    private static func foamPile(_ mesh: inout SolidMesh) {
        var random = SplitMix64(seed: 43)
        for i in 0..<30 {
            let y = -0.12 + Float(i % 15) / 14 * 0.24, x = (0.030 - y * y * 3.0) + Float.random(in: -0.022...0.022, using: &random)
            mesh.ball([x, y + Float.random(in: -0.010...0.010, using: &random), 0.03], Float.random(in: 0.008...0.027, using: &random), foam)
        }
    }

    private static func brush(_ mesh: inout SolidMesh) {
        var m = SolidMesh()
        let felt = Paint(0xF0453F, rough: 0.95, pattern: .weave), white = Paint(0xFFF8EE, rough: 1)
        m.box([0.004, -0.040, 0.045], [0.252, 0.032, 0.11], Paint(0x8A1F33, rough: 0.6), round: 0.015)
        m.blob([.ball([-0.074, 0.002, 0.045], 0.050, felt), .limb([-0.07, -0.008, 0.045], [0.07, -0.014, 0.045], 0.038, 0.040, felt),
                .ball([0.072, -0.002, 0.045], 0.052, stretch: [1.15, 0.92, 1], felt)], blend: 0.035, cell: 0.005)
        // Bebújónyílás bolyhos szegéllyel.
        m.ball([-0.060, 0.043, 0.047], [0.043, 0.014, 0.038], Paint(0x4A0E18, rough: 1))
        for i in 0..<20 {
            let a = Float(i) / 20 * 2 * .pi
            m.ball([-0.060 + cos(a) * 0.046, 0.046 + sin(a) * 0.012, 0.047 + sin(a) * 0.040], 0.0145, white)
        }
        m.ball([0.078, 0.052, 0.075], 0.026, Paint(0xFFD23A, rough: 0.9))
        for i in 0..<10 {
            let a = Float(i) / 10 * 2 * .pi
            m.ball([0.078 + cos(a) * 0.022, 0.052 + sin(a) * 0.022, 0.078], 0.0095, Paint(0xFFE17A, rough: 0.9))
        }
        for i in 0..<24 {
            let x = -0.114 + Float(i) * 0.0103
            for (z, splay) in [(Float(0.093), Float(0.20)), (0.03, 0.12)] {
                m.rod([x, -0.050, z], [x * (1 + splay), -0.100, z + 0.006], 0.0043, Paint(i % 3 == 0 ? 0xF5FCFF : 0x35BDEB, rough: 0.35))
            }
        }
        for (x, y, r) in [(-0.14, -0.088, 0.020), (-0.112, -0.103, 0.014), (0.142, -0.086, 0.023), (0.115, -0.106, 0.013), (0.163, -0.060, 0.010), (-0.155, -0.062, 0.009)] as [(Float, Float, Float)] {
            m.ball([x, y, 0.085], r, foam)
        }
        mesh.add(m, at: move(0, 0.018, 0))
    }

    /// Az él a helyén (y = 0, az üvegen), a sín előtte; a nyél +y felé lóg. A hajlást az árnyaló adja hozzá.
    private static func squeegee(_ mesh: inout SolidMesh, _ width: Float, wide: Bool) {
        let half = width / 2
        let steel = Paint(0xD5DEE9, rough: 0.28, metal: 0.85, pattern: .brushed)
        let accent = Paint(wide ? 0x2468E8 : 0xE93A30, rough: 0.32), sleeve = Paint(0xFFC51E, rough: 0.4)
        let rubber = Paint(0x06070B, rough: 0.55)
        // Hajlékony gumilap: elég sűrű ahhoz, hogy az árnyaló ívbe hajlíthassa.
        for face in [Float(-1), 1] {
            mesh.surface(10, 24, rubber) { s, t in
                let a = t * 2 * .pi
                return ([-half + s * width, face * 0.0035 + 0.0035 * sin(a), 0.027 - 0.024 * cos(a)], normalize([0, 0.45 * sin(a), 0.9]))
            }
        }
        mesh.box([0, 0, 0.058], [width + 0.014, 0.030, 0.022], steel, round: 0.008)
        mesh.box([0, 0.004, 0.073], [width * (wide ? 0.9 : 0.62), 0.030, 0.016], accent, round: 0.007)
        for s in [Float(-1), 1] { mesh.box([s * (half + 0.012), 0, 0.050], [0.022, 0.036, 0.044], accent, round: 0.010) }
        if wide {
            let at = min(0.32, width * 0.28)
            for s in [Float(-1), 1] {
                mesh.tube([[s * at, 0.008, 0.078], [s * at, 0.07, 0.10], [s * at, 0.135, 0.112]], [0.013], steel)
            }
            mesh.rod([-at - 0.09, 0.14, 0.114], [at + 0.09, 0.14, 0.114], 0.022, accent)
            for s in [Float(-1), 1] {
                mesh.rod([s * at - 0.055, 0.14, 0.114], [s * at + 0.055, 0.14, 0.114], 0.033, sleeve)
                mesh.ball([s * (at + 0.105), 0.14, 0.114], 0.028, sleeve)
            }
        } else {
            mesh.tube([[0, 0.008, 0.078], [0, 0.045, 0.094], [0, 0.085, 0.104]], [0.017, 0.013, 0.015], steel)
            mesh.tube([[0, 0.085, 0.104], [0, 0.20, 0.124]], [0.025, 0.030], accent)
            for k in 0..<4 {
                let y = 0.112 + Float(k) * 0.022
                mesh.ring([0, y, 0.104 + (y - 0.085) * 0.174], normal: [0, 1, 0.17], radius: 0.0255 + Float(k) * 0.001, thickness: 0.0042, Paint(0x8F1C1C, rough: 0.5))
            }
            mesh.ball([0, 0.215, 0.127], 0.034, sleeve)
        }
        // Vízgyöngyök az él mentén, a két végén habos lé.
        var random = SplitMix64(seed: 47)
        let water = Paint(0xD4F0FF, rough: 0.06, glow: 0.12)
        for i in 0..<max(3, Int(width * 16)) {
            let x = -half + (Float(i) + Float.random(in: 0.2...0.8, using: &random)) * width / Float(max(3, Int(width * 16)))
            mesh.ball([x, -0.016, 0.012], Float.random(in: 0.005...0.010, using: &random), water)
        }
        for s in [Float(-1), 1] {
            for (dx, y, r) in [(0.014, -0.004, 0.017), (0.030, -0.024, 0.010), (0.022, 0.016, 0.009), (0.026, -0.052, 0.007)] as [(Float, Float, Float)] {
                mesh.ball([s * (half + dx), y, 0.03], r, foam)
            }
        }
    }

    private static let grey = Paint(0x93A3BE, rough: 0.75), slate = Paint(0x56627A, rough: 0.75)

    private static func pigeonBody(_ mesh: inout SolidMesh) {
        mesh.blob([.ball([0, -0.01, 0], 0.125, stretch: [1.18, 1, 1], grey), .ball([0.045, 0.0, 0], 0.11, grey),
                   .limb([0.05, 0.05, 0], [0.068, 0.14, 0], 0.070, 0.050, Paint(0x3E9C7C, rough: 0.3)),
                   .ball([0.055, 0.052, 0], 0.074, Paint(0x8357A8, rough: 0.3)),
                   .ball([0.06, -0.045, 0], 0.088, Paint(0xC9D2E2, rough: 0.85))], blend: 0.05, cell: 0.011)
    }

    private static func pigeonHead(_ mesh: inout SolidMesh) {
        mesh.ball(.zero, [0.080, 0.078, 0.078], grey)
        let beak = Paint(0xFFA51E, rough: 0.35)
        mesh.tube([[0.066, -0.014, 0], [0.11, -0.024, 0], [0.148, -0.046, 0]], [0.030, 0.019, 0.004], beak)
        mesh.tube([[0.066, -0.038, 0], [0.118, -0.047, 0]], [0.016, 0.005], Paint(0xD9780C, rough: 0.4))
        mesh.ball([0.082, 0.008, 0], [0.020, 0.013, 0.026], Paint(0xF4F0E8, rough: 0.5))
        for s in [Float(-1), 1] {
            // Nagy, kaján szemek ferde szemöldökkel.
            mesh.ball([0.047, 0.026, s * 0.043], 0.036, Paint(0xFFFFFF, rough: 0.15, glow: 0.04))
            mesh.ball([0.078, 0.019, s * 0.047], [0.010, 0.019, 0.017], Paint(0x0B0B10, rough: 0.06))
            mesh.ball([0.089, 0.027, s * 0.042], 0.0048, Paint(0xFFFFFF, rough: 0.2, glow: 0.6))
            mesh.tube([[0.074, 0.050, s * 0.016], [0.073, 0.066, s * 0.048], [0.052, 0.066, s * 0.074]], [0.0095, 0.0105, 0.006], Paint(0x333B52, rough: 0.8))
        }
        for (x, h) in [(Float(-0.005), Float(0.045)), (-0.035, 0.038)] { mesh.tube([[x, 0.07, 0], [x - 0.02, 0.07 + h, 0]], [0.010, 0.003], slate) }
    }

    /// A tő az origóban, a szárny +z felé nyúlik.
    private static func pigeonWing(_ mesh: inout SolidMesh) {
        mesh.ball([-0.012, 0, 0.085], [0.085, 0.024, 0.105], grey)
        for (i, x) in [Float(0.028), -0.006, -0.040, -0.072].enumerated() {
            mesh.tube([[x, -0.004, 0.11], [x - 0.035, -0.008, 0.225 - Float(i) * 0.016]], [0.022, 0.007], i % 2 == 0 ? slate : grey)
        }
        mesh.ball([-0.022, 0.012, 0.085], [0.020, 0.018, 0.080], Paint(0x2E3448, rough: 0.7))
    }

    private static func pigeonTail(_ mesh: inout SolidMesh) {
        for (z, y) in [(Float(-0.042), Float(-0.008)), (0, 0.006), (0.042, -0.008)] {
            mesh.tube([[0.03, 0, z * 0.5], [-0.07, y, z], [-0.135, y + 0.012, z * 1.5]], [0.040, 0.030, 0.015], slate)
            mesh.ball([-0.137, y + 0.012, z * 1.5], 0.0165, Paint(0x252A38, rough: 0.8))
        }
    }

    private static func pigeonLeg(_ mesh: inout SolidMesh) {
        let red = Paint(0xF2604A, rough: 0.45)
        mesh.rod([0, 0.01, 0], [0, -0.085, 0], 0.012, red)
        for a in [Float(-0.7), 0, 0.7] { mesh.rod([0, -0.084, 0], [0.052 * cos(a), -0.090, 0.052 * sin(a)], 0.009, red) }
        mesh.rod([0, -0.084, 0], [-0.028, -0.090, 0], 0.008, red)
    }

    private static func pedalBase(_ mesh: inout SolidMesh) {
        let steel = Paint(0xAEB9C7, rough: 0.32, metal: 0.85, pattern: .brushed), dark = Paint(0x2A303A, rough: 0.5, metal: 0.6)
        mesh.box([0, -0.048, 0], [0.48, 0.030, 0.26], steel, round: 0.012)
        // Talapzat a deszkáig.
        mesh.box([0, -0.102, -0.02], [0.40, 0.085, 0.18], dark, round: 0.016)
        for x in [Float(-0.15), 0.15] {
            for k in 0..<4 { mesh.ring([x, -0.028 + Float(k) * 0.014, 0.03], radius: 0.030, thickness: 0.0055, steel) }
        }
        for x in [Float(-0.222), 0.222] {
            for z in [Float(-0.10), 0.10] { mesh.ball([x, -0.030, z], 0.012, dark) }
        }
        for s in [Float(-1), 1] { mesh.cylinder([s * 0.215, -0.04, 0.08], radius: 0.018, height: 0.035, Paint(0xFFC51E, rough: 0.4)) }
    }

    private static func pedalPad(_ mesh: inout SolidMesh) {
        mesh.box([0, 0.012, 0], [0.40, 0.050, 0.22], Paint(0x2F7BE0, rough: 0.55), round: 0.020)
        for k in 0..<6 { mesh.box([-0.15 + Float(k) * 0.06, 0.040, 0], [0.022, 0.012, 0.19], Paint(0x1B4F9C, rough: 0.8), round: 0.005) }
        // Vízcsepp az elején: innen látszik, mire való.
        var drop: [SIMD2<Float>] = (0...14).map { let a = Float.pi * (0.85 + 1.3 * Float($0) / 14); return [cos(a) * 0.026, sin(a) * 0.026] }
        drop.append([0, 0.044])
        var face = SolidMesh()
        face.slab(drop, z: 0, depth: 0.006, Paint(0xF4FBFF, rough: 0.2, glow: 0.25))
        mesh.add(face, at: move(0, 0.006, 0.113) * grow(0.72))
    }
}
