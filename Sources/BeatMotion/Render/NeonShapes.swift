import BeatCore
import Foundation

/// Egy lezárt vagy várakozó mozdulat megjelenése ebben a képkockában.
struct Look {
    var alpha: Float
    /// 0…1: a távoliak halványabbak.
    var strength: Float
    var grey: Float = 0
    var flash: Float = 0
    var dissolve: Float = 0
    /// A lezáródás óta eltelt zenei idő, ha már eltaláltuk vagy elhibáztuk.
    var age: Float = 0
    var hit = false
}

/// A szembe jövő alakzatok és az élő játékos kezének, lábának jelei.
extension NeonComposer {
    /// A vicces alakzatok fölötti pontfelirat.
    private static let bonusSize: Float = 0.56
    /// A célpont a találati körénél nagyobbra rajzolódik, hogy a szoba másik végéből is jól látszódjon.
    private static let shown: Float = 1.22

    mutating func shapes(_ event: SceneState.Event, targets: [Target], x: Float, z: Float, tint: SIMD3<Float>,
                         look: Look, scene: SceneState) {
        var alpha = look.alpha, scale: Float = 1, drop: Float = 0, spin: Float = 0
        if look.hit {
            // kipattan és elillan
            alpha *= 1 - smooth((look.age - 0.08) / 0.4)
            scale = 1 + 0.9 * smooth(look.age / 0.45)
        } else if look.grey > 0 {
            drop = 4 * look.age * look.age
            spin = look.age * 1.4
        }
        guard alpha > 0.004 else { return }

        // azonos esemény mindig ugyanazt az alakzatot kapja, így nem villog
        var rng = SplitMix64(seed: scene.seed &* 31 &+ UInt64(bitPattern: Int64(event.id)) &* 2_654_435_761)
        let shape = SpriteAtlas.Cell.shapes[Int(rng.next() % UInt64(SpriteAtlas.Cell.shapes.count))]
        let funny = SpriteAtlas.Cell.funny[Int(rng.next() % UInt64(SpriteAtlas.Cell.funny.count))]
        let time = Float(scene.songTime.truncatingRemainder(dividingBy: 600)) + Float(event.id % 17)
        let beatCurve = Float(0.5 + 0.5 * cos(scene.beat * 2 * .pi))
        let pulse = beatCurve * beatCurve * Float(0.3 + 0.7 * (scene.loudness ?? 0.7))
        let dim = 0.45 + 0.55 * look.strength
        let effect = SIMD4<Float>(look.grey, look.flash, look.dissolve, dim)

        var sprites: [NeonSprite] = []
        func add(_ cell: SpriteAtlas.Cell, _ mode: NeonSprite.Mode, at p: SIMD3<Float>, half: Float, colour: SIMD3<Float>,
                 turn: Float = 0, width: Float = 1, opacity: Float = 1, shade: Float = 1) {
            sprites.append(NeonSprite(place: SIMD4(p, half), color: SIMD4(colour, alpha * opacity),
                                      shape: [Float(cell.rawValue), mode.rawValue, turn, width],
                                      effect: [effect.x, effect.y, effect.z, effect.w * shade]))
        }
        /// Az alakzat `radius` méteres tartalommal: mögötte sötétebb rétegek adják a mélységét.
        func solid(_ centre: SIMD3<Float>, radius: Float, side: Float) {
            let turn = spin + 0.14 * sin(time * 1.7)
            let width = 0.90 + 0.10 * cos(time * 2.3)
            let half = radius / SpriteAtlas.content * (1 + 0.07 * pulse)
            let cell = event.isFunny ? funny : shape
            let mode: NeonSprite.Mode = event.isFunny ? .natural : .tinted
            for layer in stride(from: event.isFunny ? 1 : 3, through: 1, by: -1) {
                let k = Float(layer)
                add(cell, mode, at: centre + [side * 0.022 * k, -0.022 * k, 0.04 * k], half: half, colour: tint,
                    turn: turn, width: width, opacity: 0.9, shade: event.isFunny ? 0.3 : 0.42)
            }
            add(cell, mode, at: centre, half: half, colour: tint, turn: turn, width: width)
        }
        func halo(_ centre: SIMD3<Float>, radius: Float) {
            add(.ring, .halo, at: centre, half: radius * 1.9, colour: NeonPalette.gold)
        }
        func bonus(_ centre: SIMD3<Float>) {
            add(.bonus, .natural, at: centre + [0, 0.03 * pulse, 0], half: Self.bonusSize, colour: tint)
        }

        let light = tint + (NeonPalette.text - tint) * 0.25
        for target in targets {
            let size = target.radius * Self.shown
            let r = size * scale
            let centre = SIMD3<Float>(x + target.center.x, target.center.y - drop, z)
            // melyik oldalra essen a jelvény: kifelé, hogy a két célpont közé ne lógjon
            let side: Float = target.center.x < -0.01 ? -1 : 1
            if look.dissolve == 0, !look.hit, target.center.y > size + 0.2 {
                floorRing(x: centre.x, z: z, radius: size, colour: light, alpha: alpha * 0.55 * look.strength)
            }
            if event.isFunny { halo(centre, radius: r) }
            let frame: SpriteAtlas.Cell = switch target.part {
            case .hand: .handFrame
            case .foot: .footFrame
            case .body: .bodyFrame
            }
            add(frame, .tinted, at: centre, half: r * 1.04 / SpriteAtlas.content * (1 + 0.04 * pulse),
                colour: event.isFunny ? NeonPalette.gold : light)
            solid(centre, radius: r * (target.part == .body ? 0.66 : event.isFunny ? 1.0 : 0.76), side: side)
            let badge: SpriteAtlas.Cell = switch (target.part, event.move) {
            case (.foot, _): .footBadge
            case (.body, _): .leanBadge
            case (.hand, .clap), (.hand, .clapUp): .clapBadge
            case (.hand, .punchLeft), (.hand, .punchRight), (.hand, .widePunchLeft), (.hand, .widePunchRight),
                 (.hand, .fistsLeft), (.hand, .fistsRight): .fistBadge
            case (.hand, _): .palmBadge
            }
            let offset: SIMD3<Float> = target.part == .body ? [side * r * 0.98, 0, 0] : [side * r * 0.78, -r * 0.74, 0]
            add(badge, .natural, at: centre + offset, half: r * (target.part == .body ? 0.60 : 0.55), colour: tint,
                width: target.part == .body ? side : 1)
        }

        // célpont nélküli mozdulatnál a vicces alakzat a tömbön ül
        if event.isFunny, targets.isEmpty, let block = Obstacle(for: event.move) {
            let radius: Float = 0.34 * scale
            let centre = SIMD3<Float>(x + (block.low.x + block.high.x) / 2, block.high.y + 0.36 - drop, z)
            halo(centre, radius: radius)
            solid(centre, radius: radius, side: 1)
            if !look.hit, look.grey == 0 { bonus(centre + [0, radius + 0.20, 0]) }
        }
        if event.isFunny, let top = targets.max(by: { $0.center.y < $1.center.y }), !look.hit, look.grey == 0 {
            bonus([x + top.center.x, top.center.y + top.radius * Self.shown + 0.26, z])
        }
        if !sprites.isEmpty { layers.append(NeonLayer(after: out.count, content: .sprites(sprites))) }
    }

    /// Halvány gyűrű a padlón a lebegő célpont alatt: ebből látszik, milyen messze van.
    private mutating func floorRing(x: Float, z: Float, radius: Float, colour: SIMD3<Float>, alpha: Float) {
        let ring: [SIMD3<Float>] = (0...18).map { k in
            let a = Float(k) / 18 * 2 * .pi
            return [x + cos(a) * radius, 0.02, z + sin(a) * radius * 0.7]
        }
        polyline(ring, 0.022, colour, alpha: alpha, glow: 0.5)
    }

    // MARK: - élő kezek és lábak

    /// Csak a két kéz és a két láb világít, a célvonalnál, ugyanabban a léptékben, mint a célpontok.
    mutating func limbs(_ player: SceneState.Player, x: Float, delta: Double) {
        guard let pose = player.pose, let center = pose.center else {
            live[player.id] = nil
            return
        }
        let old = live[player.id]
        var torso = old?.torso
        if let neck = pose[.neck], let root = pose[.root] {
            let d = neck - root, length = (d.x * d.x + d.y * d.y).squareRoot()
            if length > 0.02 { torso = torso.map { $0 + (length - $0) * ease(delta, 0.6) } ?? length }
        }
        guard let torso else { return }

        var points: [Joint: SIMD2<Double>] = [:]
        for (joint, p) in pose.points {
            if let previous = old?.points[joint] {
                points[joint] = previous + (p - previous) * ease(delta, 0.06)
            } else {
                points[joint] = p
            }
        }
        // a padló gyorsan lejjebb, lassan feljebb követ, így az ugrás és a guggolás is látszik
        let ankles = [points[.leftAnkle], points[.rightAnkle]].compactMap { $0?.y }
        let measured = ankles.min() ?? (points[.root] ?? center).y - 1.55 * torso
        var floor = old?.floor ?? measured
        floor += (measured - floor) * ease(delta, measured < floor ? 0.1 : 1.4)

        let figure = NeonFigure.neutral
        let unit = Double(figure.joints[.neck]!.y - figure.joints[.root]!.y) / torso
        let ground = figure.joints[.leftAnkle]!.y
        let middle = (points[.root] ?? points[.neck] ?? center).x
        let tint = NeonPalette.player(player.id)
        let colour = tint + (NeonPalette.text - tint) * 0.45

        var trail = old?.trail ?? [:]
        var sprites: [NeonSprite] = []
        for (joint, cell, half, mirrored) in [(Joint.leftAnkle, SpriteAtlas.Cell.shoe, Float(0.31), false),
                                              (.rightAnkle, .shoe, 0.31, true),
                                              (.leftWrist, .glove, 0.29, false), (.rightWrist, .glove, 0.29, true)] {
            guard let p = points[joint] else {
                trail[joint] = nil
                continue
            }
            let at = SIMD3<Float>(x + Float((p.x - middle) * unit), Float((p.y - floor) * unit) + ground, Highway.hitZ)
            var path = trail[joint] ?? []
            if delta > 0 || path.isEmpty { path = Array((path + [at]).suffix(9)) }
            trail[joint] = path
            for (k, (a, b)) in zip(path, path.dropFirst()).enumerated() {
                let t = Float(k + 1) / Float(path.count)
                line(a, b, 0.02 + 0.07 * t, colour, alpha: 0.45 * t, glow: 0.6)
            }
            let width: Float = mirrored ? -1 : 1
            // sötét alátét, hogy az alakzatok előtt is elváljon
            for (size, shade, shown) in [(half * 1.18, Float(0.12), Float(0.8)), (half, 1, 1)] {
                sprites.append(NeonSprite(place: SIMD4(at, size), color: SIMD4(colour, shown),
                                          shape: [Float(cell.rawValue), NeonSprite.Mode.tinted.rawValue, 0, width],
                                          effect: [0, 0, 0, shade]))
            }
        }
        live[player.id] = Smoothed(points: points, torso: torso, floor: floor, trail: trail)
        if !sprites.isEmpty { layers.append(NeonLayer(after: out.count, content: .sprites(sprites))) }
    }

    private func ease(_ delta: Double, _ tau: Double) -> Double { 1 - exp(-max(0, delta) / tau) }
}
