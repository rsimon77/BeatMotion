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
        func solid(_ centre: SIMD3<Float>, tint: SIMD3<Float>, radius: Float, side: Float) {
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

        for (index, target) in targets.enumerated() {
            // páros mozdulatnál mindkét kéz a saját oldala színét kapja
            let limb = Self.side(of: event.move, target: index, count: targets.count)
            let tint = NeonPalette.side(limb)
            let light = tint + (NeonPalette.text - tint) * 0.2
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
            add(frame, .tinted, at: centre, half: r * 1.04 / SpriteAtlas.content * (1 + 0.04 * pulse), colour: light)
            solid(centre, tint: tint, radius: r * (target.part == .body ? 0.66 : event.isFunny ? 1.0 : 0.76), side: side)
            switch (target.part, limb) {
            case (.body, _):
                add(.leanBadge, .natural, at: centre + [side * r * 0.98, 0, 0], half: r * 0.60, colour: tint, width: side)
            case (_, .both):
                add(.clapBadge, .natural, at: centre + [side * r * 0.78, -r * 0.74, 0], half: r * 0.55, colour: tint)
            case (_, let limb):
                let cell: SpriteAtlas.Cell = target.part == .foot
                    ? (limb == .left ? .shoeLeft : .shoeRight) : (limb == .left ? .gloveLeft : .gloveRight)
                sprites += limbSprites(cell, at: centre + [side * r * 0.82, -r * 0.74, -0.02], half: r * 0.66,
                                       colour: tint, alpha: alpha, grey: look.grey, dissolve: look.dissolve)
            }
        }

        // célpont nélküli mozdulatnál a vicces alakzat a tömbön ül
        if event.isFunny, targets.isEmpty, let block = Obstacle(for: event.move) {
            let radius: Float = 0.34 * scale
            let centre = SIMD3<Float>(x + (block.low.x + block.high.x) / 2, block.high.y + 0.36 - drop, z)
            halo(centre, radius: radius)
            solid(centre, tint: tint, radius: radius, side: 1)
            if !look.hit, look.grey == 0 { bonus(centre + [0, radius + 0.20, 0]) }
        }
        if event.isFunny, let top = targets.max(by: { $0.center.y < $1.center.y }), !look.hit, look.grey == 0 {
            bonus([x + top.center.x, top.center.y + top.radius * Self.shown + 0.26, z])
        }
        if !sprites.isEmpty { layers.append(NeonLayer(after: out.count, content: .sprites(sprites))) }
    }

    /// Melyik kéz vagy láb való a célpontba.
    static func side(of move: Move, target index: Int, count: Int) -> BodySide {
        if move == .clap || move == .clapUp { return .both }
        // térdelésnél az első a láb, a második az ellentétes kéz
        if move == .kneeLeft || move == .kneeRight { return index == 0 ? BodySide(move) : BodySide(move).opposite }
        if count == 2 { return index == 0 ? .left : .right }
        return BodySide(move)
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

        // oldalra lépés: törzshosszból méter, a sávon belül
        let wanted = max(-0.85, min(0.85, Float(player.offset) * 0.72))
        let shift = old.map { $0.shift + (wanted - $0.shift) * Float(ease(delta, 0.12)) } ?? wanted
        var trail = old?.trail ?? [:]
        var sprites: [NeonSprite] = []
        for (joint, cell, half, side) in [(Joint.leftAnkle, SpriteAtlas.Cell.shoeLeft, Float(0.33), BodySide.left),
                                          (.rightAnkle, .shoeRight, 0.33, .right),
                                          (.leftWrist, .gloveLeft, 0.31, .left), (.rightWrist, .gloveRight, 0.31, .right)] {
            let tint = NeonPalette.side(side)
            let colour = tint + (NeonPalette.text - tint) * 0.15
            guard let p = points[joint] else {
                trail[joint] = nil
                continue
            }
            let at = SIMD3<Float>(x + shift + Float((p.x - middle) * unit), Float((p.y - floor) * unit) + ground, Highway.hitZ)
            var path = trail[joint] ?? []
            if delta > 0 || path.isEmpty { path = Array((path + [at]).suffix(9)) }
            trail[joint] = path
            for (k, (a, b)) in zip(path, path.dropFirst()).enumerated() {
                let t = Float(k + 1) / Float(path.count)
                line(a, b, 0.02 + 0.07 * t, colour, alpha: 0.45 * t, glow: 0.6)
            }
            sprites += limbSprites(cell, at: at, half: half, colour: colour, alpha: 1)
        }
        live[player.id] = Smoothed(points: points, torso: torso, floor: floor, shift: shift, trail: trail)
        if !sprites.isEmpty { layers.append(NeonLayer(after: out.count, content: .sprites(sprites))) }
    }

    private func ease(_ delta: Double, _ tau: Double) -> Double { 1 - exp(-max(0, delta) / tau) }
}
