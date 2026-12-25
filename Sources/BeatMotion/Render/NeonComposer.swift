import BeatCore
import MotionKit
import SwiftUI

/// Egy izzó szakasz a GPU-nak; a mezők sorrendje egyezik az árnyaló `Capsule` szerkezetével.
struct NeonCapsule {
    var a: SIMD4<Float>
    var b: SIMD4<Float>
    var color: SIMD4<Float>
}

/// Egy szembe forduló kép a GPU-nak; a mezők sorrendje egyezik az árnyaló `Sprite` szerkezetével.
struct NeonSprite {
    /// Hogyan színezi az árnyaló: az atlasz színezhető cellája, természetes kép, vagy díszes udvar.
    enum Mode: Float { case tinted, natural, halo, label }

    /// xyz és a cella fél oldala méterben.
    var place: SIMD4<Float>
    var color: SIMD4<Float>
    /// cella, mód, forgatás (radián), szélesség szorzója (negatív: tükrözve).
    var shape: SIMD4<Float>
    /// szürkeség, felvillanás, szétesés, fényerő.
    var effect: SIMD4<Float>
}

/// Ami az izzó szakaszok közé ékelődik: tömör akadály vagy alakzatok.
struct NeonLayer {
    enum Content {
        /// Csíkos tégla `float4`-enként.
        case wall([SIMD4<Float>])
        case sprites([NeonSprite])
        /// Hosszú akadály lapjai.
        case quads([HoldQuad])
    }
    /// Ennyi izzó szakasz kerül mögé; így marad meg a távolról közelre sorrend.
    var after: Int
    var content: Content
}

/// A pálya állandó méretei, a CPU és az árnyaló közös alapja.
enum Highway {
    static let cameraHeight: Float = 3.6
    static let horizon: Float = 0.35
    static let hitZ: Float = 7
    static let liveZ: Float = 5.8
    /// Ennél közelebb a kamerához már nem rajzoljuk az akadályt.
    static let goneZ: Float = 3.7

    static func laneCentres(_ count: Int) -> [Float] { count >= 2 ? [-2.05, 2.05] : [0] }
    static func laneHalfWidth(_ count: Int) -> Float { count >= 2 ? 1.75 : 2.0 }
}

enum NeonPalette {
    static func rgb(_ color: Color) -> SIMD3<Float> {
        let c = NSColor(color).usingColorSpace(.sRGB) ?? .white
        return [Float(c.redComponent), Float(c.greenComponent), Float(c.blueComponent)]
    }
    static let night = rgb(Theme.night)
    static let gold = rgb(Theme.gold)
    static let text = rgb(Theme.text)
    static let grey: SIMD3<Float> = [0.45, 0.43, 0.52]
    static func player(_ id: PlayerID) -> SIMD3<Float> { rgb(id.color) }
    static let left = rgb(Theme.left)
    static let right = rgb(Theme.right)
    static let both: SIMD3<Float> = [1, 1, 1]
    static func side(_ side: BodySide) -> SIMD3<Float> {
        switch side {
        case .left: left
        case .right: right
        case .both: both
        }
    }
}

/// A jelenetből szakaszlistát épít. A részecskék és a simítás állapota itt él.
struct NeonComposer {
    private struct Key: Hashable { var player: PlayerID; var id: Int }
    struct Smoothed {
        var points: [Joint: SIMD2<Double>]; var torso: Double; var floor: Double
        /// Simított oldalra lépés méterben.
        var shift: Float
        /// A kezek és lábak utolsó helyei a csóvához.
        var trail: [Joint: [SIMD3<Float>]] = [:]
    }

    private var upcoming: Set<Key> = []
    /// A lezáródás zenei ideje.
    private var resolved: [Key: Double] = [:]
    var live: [PlayerID: Smoothed] = [:]
    private var lastSongTime = -Double.infinity
    private(set) var out: [NeonCapsule] = []
    /// A legutóbb összeállított kép akadályai és alakzatai, távolról közelre.
    var layers: [NeonLayer] = []

    /// - Parameter veil: 0…1, az átvezető alagútban ennyire tűnik el a díszlet.
    /// - Parameter delta: valós idő az előző képkocka óta, a kameraképes figura simításához.
    mutating func compose(_ scene: SceneState, world: World, delta: Double, veil: Double = 0) -> [NeonCapsule] {
        out.removeAll(keepingCapacity: true)
        layers.removeAll(keepingCapacity: true)
        let now = scene.songTime
        // újraindításnál minden részecske elvész
        if now < lastSongTime - 0.25 { upcoming = []; resolved = [:] }
        lastSongTime = now

        let players = Array(scene.players.prefix(2))
        let centres = Highway.laneCentres(players.count)
        roadside(world, scene: scene, players: players.count)
        if veil > 0 {
            let visible = 1 - smooth(Float(veil) * 1.25)
            for i in out.indices { out[i].color.w *= visible }
        }

        holds(scene, players: players)

        var present: Set<Key> = []
        var items: [(z: Float, event: SceneState.Event, x: Float, lane: Int, resolvedAt: Double?)] = []
        let travelled = scene.road.travel(at: scene.songTime)
        for (lane, player) in players.enumerated() {
            for event in player.events {
                let ahead = event.time - now
                let distance = scene.road.travel(at: event.time) - travelled
                guard event.beat - scene.beat <= Road.previewBeats, distance <= Road.visibleDistance, ahead > -2.5 else { continue }
                let key = Key(player: player.id, id: event.id)
                present.insert(key)
                var resolvedAt: Double?
                if event.outcome == .upcoming {
                    upcoming.insert(key)
                    resolved[key] = nil
                } else {
                    // ha sosem láttuk várakozni, a saját idejéhez kötjük
                    resolvedAt = resolved[key] ?? (upcoming.contains(key) || now < event.time ? now : event.time)
                    resolved[key] = resolvedAt
                }
                // az akadály megállás nélkül átfut a játékoson, és a kamera mellett tűnik el
                let z = Highway.hitZ + Float(distance)
                guard z > Highway.goneZ || event.outcome != .upcoming else { continue }
                items.append((z, event, centres[lane] + HoldShape.shift(of: event, holds: player.holds), lane, resolvedAt))
            }
        }
        upcoming.formIntersection(present)
        resolved = resolved.filter { present.contains($0.key) }

        // távolról közelre, hogy a közelebbi takarjon
        for item in items.sorted(by: { $0.z > $1.z }) {
            let player = players[item.lane], x = item.x
            // a jel színe az oldalé, nem a játékosé
            let tint = NeonPalette.side(BodySide(item.event.move))
            let ahead = item.event.time - now
            let age = item.resolvedAt.map { max(0, now - $0) } ?? 0
            let near = smooth((item.z - Highway.goneZ) / 2.1)
            let targets = Target.targets(for: item.event.move)
            func draw(_ look: Look) {
                var look = look
                obstacle(item.event.move, world: world, x: x, z: item.z, tint: tint, alpha: look.alpha * near, look: look)
                // a pattanás és a hullás a célvonalnál látszik, nem a kamera orra előtt
                let z = look.age > 0 ? max(item.z, Highway.hitZ - 0.5) : item.z
                if look.age == 0 { look.alpha *= near }
                shapes(item.event, targets: targets, x: x, z: z, tint: tint, look: look, scene: scene)
            }
            switch item.event.outcome {
            case .upcoming:
                let entry = min(1, max(0, (Float(Road.visibleDistance) + Highway.hitZ - item.z) / 10))
                draw(Look(alpha: entry, strength: 1 - 0.55 * smooth(Float((ahead - 0.15) / 2.2))))
            case .hit:
                draw(Look(alpha: 1, strength: 1, flash: Float(exp(-age * 3)), age: Float(age), hit: true))
                // a szikrák a játékosnál maradnak, amikor a fal már elsuhant
                burst(item.event, age: age, x: x, z: max(item.z, Highway.hitZ - 0.6), tint: tint, combo: player.combo)
            case .missed:
                // elszürkül, lehull és szétfoszlik
                if age < 0.8 {
                    draw(Look(alpha: 1, strength: 0.8, grey: smooth(Float(age / 0.15)), dissolve: Float(age / 0.8),
                              age: Float(age)))
                    rubble(item.event, age: age, x: x)
                }
            case .skipped:
                if age < 0.4 { draw(Look(alpha: Float(1 - age / 0.4), strength: 0.6)) }
            }
        }

        for (lane, player) in players.enumerated() where player.combo >= 10 {
            flames(x: centres[lane], half: Highway.laneHalfWidth(players.count), combo: player.combo,
                   beat: scene.beat, tint: NeonPalette.player(player.id))
        }
        if world.isWinter { snowfall(travelled: scene.road.travel(at: scene.songTime), time: now) }
        for (lane, player) in players.enumerated() {
            limbs(player, x: centres[lane], delta: delta)
        }
        labels(scene, players: players)
        return out
    }

    // MARK: - alapelemek

    func smooth(_ x: Float) -> Float {
        let t = min(1, max(0, x))
        return t * t * (3 - 2 * t)
    }

    mutating func line(_ a: SIMD3<Float>, _ b: SIMD3<Float>, _ radius: Float,
                               _ color: SIMD3<Float>, alpha: Float = 1, glow: Float = 0.5) {
        guard alpha > 0.004 else { return }
        out.append(NeonCapsule(a: SIMD4(a, radius), b: SIMD4(b, glow), color: SIMD4(color, alpha)))
    }

    mutating func polyline(_ points: [SIMD3<Float>], _ radius: Float, _ color: SIMD3<Float>,
                                   alpha: Float, glow: Float) {
        for (a, b) in zip(points, points.dropFirst()) { line(a, b, radius, color, alpha: alpha, glow: glow) }
    }

    // MARK: - út menti tárgyak

    private mutating func roadside(_ world: World, scene: SceneState, players: Int) {
        let spacing = world.roadsideSpacing
        // egyenletes tempónál minden tárgy ütésre ér a célvonalhoz
        let travelled = scene.road.travel(at: scene.songTime) + 3 - Double(Highway.hitZ)
        let first = (travelled / spacing).rounded(.down)
        let offset = Float(travelled - first * spacing)
        let edge = players >= 2 ? Highway.laneCentres(2)[1] + Highway.laneHalfWidth(2) : Highway.laneHalfWidth(1)
        let palette = world.palette
        let mass = Float(0.7 + 0.9 * world.sound.bass)
        let angular = world.sound.punch > 0.5
        let count = Int(60 / spacing)

        // a hangfaltornyok a díszlet közé, mélység szerint kerülnek
        var towers = boomboxDepths(scene)[...]
        func towersBehind(_ limit: Float) {
            while let depth = towers.first, depth > limit {
                boombox(depth, edge: edge, palette: palette, scene: scene)
                towers.removeFirst()
            }
        }

        for i in stride(from: count, through: 0, by: -1) {
            let z = 3 + Float(i) * Float(spacing) - offset
            guard z > 2 else { continue }
            // a fényvonat hosszanti elemei a következő helyig érnek, ezért ott a torony utánuk jön
            towersBehind(world.isWinter && world.roadside == .lightTrain ? z + Float(spacing) : z)
            // a tárgy saját sorszáma, hogy görgetés közben ne változzon a mérete
            var rng = SplitMix64(seed: UInt64(bitPattern: Int64(first) &+ Int64(i)) &+ 97)
            let r1 = Float(rng.next() % 1000) / 1000, r2 = Float(rng.next() % 1000) / 1000
            let fade = smooth((60 - z) / 18) * smooth((z - 2) / 2)
            let beat = Float((0.5 + 0.5 * cos(scene.beat * 2 * .pi)) * (0.3 + 0.7 * (scene.loudness ?? 0.7)))
            let color = (Int(first) + i) % 2 == 0 ? palette.glow : palette.sunBottom

            if world.isWinter {
                winterStop(Stop(index: Stop.index(Int(first) + i), z: z, edge: edge, fade: fade, beat: beat, time: Float(scene.songTime)),
                           roadside: world.roadside)
                continue
            }
            if world.place != .retro {
                let stop = Stop(index: Stop.index(Int(first) + i), z: z, edge: edge, fade: fade, beat: beat, time: Float(scene.songTime))
                if world.place.isCity { cityStop(stop, place: world.place, palette: palette) }
                else { natureStop(stop, place: world.place, palette: palette) }
                continue
            }
            for side: Float in [-1, 1] {
                let x = side * (edge + 1.3 + r1 * 1.1)
                func p(_ dx: Float, _ y: Float) -> SIMD3<Float> { [x + side * dx, y, z] }
                switch world.roadside {
                case .pylons:
                    let h = (1.4 + 1.6 * r2 * mass) * (0.9 + 0.3 * beat)
                    line(p(0, 0), p(0, h), 0.07 * mass, color, alpha: fade * 0.8, glow: 0.4)
                    line(p(0, h + 0.25), p(0, h + 0.25), 0.16 * mass, palette.sunTop, alpha: fade,
                         glow: 0.55 + 0.25 * beat)
                case .arches:
                    guard side > 0 else { continue }
                    // az alagút ívei ütésre finoman kitágulnak
                    let swell = 1 + 0.10 * beat
                    let w = (edge + 1.6) * swell, h = (5.2 + r2) * swell
                    let points: [SIMD3<Float>] = (0...14).map { k in
                        let a = Float(k) / 14 * .pi
                        let c = cos(a), s = sin(a)
                        // ütősnél szögletesebb, simánál kerek ív
                        let power: Float = angular ? 0.45 : 1
                        return [-w * copysign(pow(abs(c), power), c), h * pow(max(0, s), power), z]
                    }
                    polyline(points, 0.034 * mass, color, alpha: fade * (0.45 + 0.3 * beat), glow: 0.45 + 0.2 * beat)
                case .rings:
                    let radius = (0.45 + 0.5 * r2) * mass * 0.8 * (0.9 + 0.3 * beat)
                    let y = 1.5 + 2.2 * r1 + 0.15 * sin(Float(scene.songTime) + r2 * 6)
                    let sides = angular ? 6 : 18
                    let points: [SIMD3<Float>] = (0...sides).map { k in
                        let a = Float(k) / Float(sides) * 2 * .pi
                        return p(cos(a) * radius, y + sin(a) * radius)
                    }
                    polyline(points, 0.055 * mass, color, alpha: fade * 0.8, glow: 0.5)
                case .crystals:
                    for (k, dx) in [Float(-0.45), 0, 0.5].enumerated() {
                        let h = (k == 1 ? 1.9 : 1.0) * (0.6 + 0.7 * r2) * mass * (0.9 + 0.3 * beat)
                        let tip = p(dx * 1.6, h), width = 0.20 * mass
                        line(p(dx - width, 0), tip, 0.04, color, alpha: fade * 0.85, glow: 0.45)
                        line(p(dx + width, 0), tip, 0.04, color, alpha: fade * 0.85, glow: 0.45)
                        line(p(dx, 0), tip, 0.025, palette.sunTop, alpha: fade * 0.7, glow: 0.4)
                    }
                case .icePalace, .lightTrain, .iceRink: break // a téli díszlet egyben készül
                }
            }
        }
        towersBehind(2)
        edgeWave(edge: edge, palette: palette, lights: scene.lights)
    }

    // MARK: - tömör akadály

    private mutating func obstacle(_ move: Move, world: World, x: Float, z: Float, tint: SIMD3<Float>, alpha: Float, look: Look) {
        guard alpha > 0.004, let block = Obstacle(for: move) else { return }
        let night = NeonPalette.night, grey = look.grey, strength = look.strength, dissolve = look.dissolve
        func shade(_ c: SIMD3<Float>) -> SIMD3<Float> {
            let base = c + (NeonPalette.grey - c) * grey
            return night + (base - night) * (0.35 + 0.65 * strength)
        }
        let body = shade(tint), light = shade(NeonPalette.text)
        let glow = (0.15 + 0.45 * strength) * (1 - grey)

        // a padlókockán a talpnyom a tetején van
        let isBlock = move.isStomp || move == .hop
        let top = isBlock ? block.high.y + 0.02 : 0.02
        var shoes: [NeonSprite] = []
        for tile in block.tiles {
            let side: BodySide = tile < 0 ? .left : .right
            // a lap a saját oldala színében, akkor is, ha a mozdulat kétoldalas; rálépő cipő csak a lapon maradó lábhoz
            footprint(x: x + tile, y: top, z: z, left: tile < 0, tint: shade(NeonPalette.side(side)), alpha: alpha, glow: glow)
            if !move.isStep, look.age == 0 {
                shoes += limbSprites(side == .left ? .shoeLeft : .shoeRight, at: [x + tile, top + 0.42, z], half: 0.33,
                                     colour: NeonPalette.side(side), alpha: alpha)
            }
        }

        layers.append(NeonLayer(after: out.count, content: .wall([
            [x, z, block.depth, alpha],
            SIMD4(tint, strength),
            [block.low.x, block.low.y, block.high.x, block.high.y],
            [grey, dissolve, look.flash, 0],
            [Float(world.pattern.rawValue), 0, 0, 0],
        ])))

        func at(_ p: SIMD2<Float>) -> SIMD3<Float> { [x + p.x, p.y, z] }
        /// Irányjelző nyilak, merre kell mozdulni.
        func chevron(_ tip: SIMD2<Float>, _ dir: SIMD2<Float>, _ colour: SIMD3<Float>) {
            let side = SIMD2<Float>(-dir.y, dir.x)
            for offset: Float in [0, 0.26] {
                let t = tip - dir * offset
                polyline([at(t - dir * 0.2 + side * 0.24), at(t), at(t - dir * 0.2 - side * 0.24)],
                         0.052, colour, alpha: alpha * (1 - min(1, dissolve * 3)), glow: glow)
            }
        }
        switch move {
        case .jump: chevron([0, 1.25], [0, 1], light)
        case .stepLeft: chevron([-1.38, 1.05], [-1, 0], body)
        case .stepRight: chevron([1.38, 1.05], [1, 0], body)
        case .squat: chevron([0, 1.55], [0, -1], light)
        case .wideStance:
            chevron([-1.45, 0.75], [-1, 0], shade(NeonPalette.left))
            chevron([1.45, 0.75], [1, 0], shade(NeonPalette.right))
        default: break
        }
        if !shoes.isEmpty { layers.append(NeonLayer(after: out.count, content: .sprites(shoes))) }
    }

    /// Betűjeles kesztyű vagy cipő sötét alátéttel, hogy bármilyen háttér előtt elváljon.
    func limbSprites(_ cell: SpriteAtlas.Cell, at place: SIMD3<Float>, half: Float, colour: SIMD3<Float>,
                     alpha: Float, grey: Float = 0, dissolve: Float = 0) -> [NeonSprite] {
        [(half * 1.18, Float(0.12), Float(0.8)), (half, Float(1), Float(1))].map { size, shade, shown in
            NeonSprite(place: SIMD4(place, size), color: SIMD4(colour, alpha * shown),
                       shape: [Float(cell.rawValue), NeonSprite.Mode.tinted.rawValue, 0, 1],
                       effect: [grey, 0, dissolve, shade])
        }
    }

    // MARK: - részecskék

    /// Teljesen a zenei időből számolt: megállított zenénél a szikrák is megállnak.
    private mutating func burst(_ event: SceneState.Event, age: Double, x: Float, z: Float, tint: SIMD3<Float>, combo: Int) {
        guard case .hit(let grade) = event.outcome, age < 1.1 else { return }
        let count = switch grade {
        case .perfect: 60
        case .great: 42
        case .good: 28
        case .ok, .miss: 16
        }
        // a szikrák a célpontokról pattannak le, célpont nélkül a tömb tetejéről
        var sources = Target.targets(for: event.move).map { ($0.center, SIMD2<Float>(repeating: $0.radius)) }
        if sources.isEmpty, let block = Obstacle(for: event.move) {
            let half = (block.high.x - block.low.x) / 2
            sources = [([block.low.x + half, block.high.y], [half, 0.1])]
        }
        let extra = min(30, combo / 2)
        var rng = SplitMix64(seed: UInt64(bitPattern: Int64(event.id)) &* 2_654_435_761 &+ 17)
        func unit() -> Float { Float(rng.next() >> 40) / Float(1 << 24) }
        let t = Float(age)
        for i in 0..<(count + extra) {
            let angle = unit() * 2 * .pi
            let speed = 1.2 + unit() * (grade == .perfect ? 3.2 : 2.2)
            let life = 0.35 + unit() * 0.45
            let lift = (unit() - 0.5) * 2
            let size = 0.022 + unit() * 0.028
            guard t < life else { continue }
            let (centre, spread) = sources[i % sources.count]
            let around = unit() * 2 * .pi
            let p = centre + SIMD2(cos(around), sin(around)) * spread
            let start = SIMD3<Float>(x + p.x + cos(angle) * 0.2, p.y + sin(angle) * 0.2, z)
            let velocity = SIMD3<Float>(cos(angle) * speed, sin(angle) * speed + 1.2, lift)
            func position(_ t: Float) -> SIMD3<Float> {
                let drag = (1 - exp(-2.2 * t)) / 2.2
                return start + velocity * drag + [0, -2.6 * t * t, 0]
            }
            let color = grade == .perfect && i % 3 == 0 ? NeonPalette.gold : (i % 7 == 0 ? NeonPalette.text : tint)
            line(position(max(0, t - 0.06)), position(t), size, color, alpha: 1 - smooth((t / life - 0.5) * 2), glow: 0.6)
        }
        // nagyobb, pörgő szilánkok, mint amikor egy neonlap szétpattan
        for i in 0..<(grade == .perfect ? 14 : 8) {
            let angle = unit() * 2 * .pi, speed = 1.4 + unit() * 2.4, spin = (unit() - 0.5) * 14, size = 0.07 + unit() * 0.10
            let life = 0.5 + unit() * 0.45
            guard t < life else { continue }
            let c = SIMD3<Float>(x + cos(angle) * (0.5 + speed * t), 1.5 + sin(angle) * (0.6 + speed * t) - 3 * t * t, z)
            let corners: [SIMD3<Float>] = (0...3).map { k in
                let a = Float(k % 3) * 2.094 + spin * t + angle
                return c + [cos(a) * size, sin(a) * size, 0]
            }
            let color = i % 4 == 0 ? NeonPalette.gold : tint
            polyline(corners, 0.020, color, alpha: 1 - smooth((t / life - 0.4) * 1.7), glow: 0.5)
        }
        // lágy, táguló gyűrű a talajon
        if age < 0.6 {
            let radius = 0.6 + t * 2.2
            let ring: [SIMD3<Float>] = (0...24).map { k in
                let a = Float(k) / 24 * 2 * .pi
                return [x + cos(a) * radius, 0.02, z + sin(a) * radius * 0.45]
            }
            polyline(ring, 0.035, tint, alpha: (1 - t / 0.6) * 0.7, glow: 0.5)
        }
    }

    /// Hibánál szürke kockák potyognak a játékos elé; a fal maga addigra már elsuhant.
    private mutating func rubble(_ event: SceneState.Event, age: Double, x: Float) {
        guard age < 0.7 else { return }
        var rng = SplitMix64(seed: UInt64(bitPattern: Int64(event.id)) &* 40_503 &+ 5)
        func unit() -> Float { Float(rng.next() >> 40) / Float(1 << 24) }
        let t = Float(age)
        for _ in 0..<14 {
            let p = SIMD3<Float>(x + (unit() - 0.5) * 2.6 * (1 + t), max(0.06, 0.4 + unit() * 2.2 - 4.5 * t * t), Highway.liveZ)
            line(p, p + [0.05, 0, 0], 0.045 + unit() * 0.04, NeonPalette.grey, alpha: 0.8 * (1 - t / 0.7), glow: 0)
        }
    }

    // MARK: - padlólapok és lángok

    /// Neonlap talpnyommal: ide kell lépni.
    private mutating func footprint(x: Float, y: Float, z: Float, left: Bool, tint: SIMD3<Float>,
                                    alpha: Float, glow: Float) {
        let w: Float = 0.42, l: Float = 0.62
        func at(_ dx: Float, _ dz: Float) -> SIMD3<Float> { [x + dx, y, z + dz] }
        polyline([at(-w, -l), at(w, -l), at(w, l), at(-w, l), at(-w, -l)], 0.06, tint, alpha: alpha, glow: glow)
        let side: Float = left ? 1 : -1
        line(at(0.03 * side, -0.32), at(0.03 * side, -0.24), 0.10, tint, alpha: alpha, glow: glow)
        line(at(0, -0.02), at(0.02 * side, 0.18), 0.13, tint, alpha: alpha, glow: glow)
        for k in 0..<4 {
            let t = Float(k)
            line(at(side * (0.14 - 0.09 * t), 0.42 - 0.035 * t), at(side * (0.14 - 0.09 * t), 0.42 - 0.035 * t),
                 0.055 - 0.006 * t, tint, alpha: alpha, glow: glow)
        }
    }

    /// Tíz fölötti sorozatnál neonlángok a sáv két szélén; ütésre lágyan megnőnek.
    private mutating func flames(x: Float, half: Float, combo: Int, beat: Double, tint: SIMD3<Float>) {
        let power = min(1, Float(combo) / 50)
        let pulse = Float(0.5 + 0.5 * cos(beat * 2 * .pi))
        for i in 0..<9 {
            let z = 4.6 + Float(i) * 0.9
            for side: Float in [-1, 1] {
                let sway = sin(Float(beat) * 1.6 + Float(i) * 1.9 + side)
                let h = (0.16 + 0.34 * power) * (0.75 + 0.3 * pulse + 0.25 * sway)
                let base = SIMD3<Float>(x + side * half, 0.03, z)
                let color = i % 3 == 0 ? NeonPalette.gold : tint
                polyline([base, base + [sway * 0.05, h * 0.55, 0], base + [-sway * 0.04, h, 0]], 0.035, color,
                         alpha: 0.35 + 0.35 * power, glow: 0.6)
            }
        }
    }
}
