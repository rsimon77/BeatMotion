import BeatCore
import FoamCore
import MotionKit
import SwiftUI

/// Mi látszik a játékból egy pillanatban. A helyek a színpad méterei.
struct FoamGameScene {
    struct Glove {
        var player: Int, place: SIMD2<Double>, isFoot: Bool
    }

    struct Pop {
        var place: SIMD2<Double>, radius: Double
        /// 0…1.
        var age: Double
    }

    /// Ilyen széles legyen legalább a kép, hogy a külső pedálok is kiférjenek (m).
    static func wide(_ players: Int) -> Double { players > 1 ? 5.4 : 4.2 }

    var glass = GlassScene()
    var outlines: [Outline?] = []
    var gloves: [Glove] = []
    var bubbles: [FoamGame.Bubble] = []
    var pops: [Pop] = []
    /// Itt van még dolga annak, aki már majdnem kész.
    var hints: [SIMD2<Double>] = []
    /// A széllökés kezdete óta eltelt idő.
    var gust: Double?
    /// A szél ereje (0–1).
    var gale = 0.0
    /// Csökkentett mozgásnál emelkedés helyett ennyire takar a lágy átúszás.
    var veil = 0.0
    var time = 0.0
}

/// A játék állása mellé, amit a rajz és a hang jegyez meg: sebességek, elszállt galamb, kipukkadt buborékok.
struct FoamShow {
    private struct Hand: Hashable { let player: Int, limb: Limb }

    /// Ennyit emelkedik az állvány egy emeleten (m).
    static let floor = 6.8
    /// Ennyi ideig látszik a pukkanás, a pedál fröccse és a távozó galamb.
    private static let popTime = 0.35, pressTime = 0.7, leaveTime = 1.2
    /// A mosó kéz ennyivel lóghat az üveg mellé, hogy még ott legyen a szerszám (m).
    private static let margin = 0.3
    /// Ilyen magasan van a párkányon álló galamb teste (m).
    private static let perch = 0.43

    private var speeds: [Hand: (place: SIMD2<Double>, time: Double, speed: SIMD2<Double>)] = [:]
    private var left: (pigeon: FoamGame.Pigeon, time: Double, chased: Bool)?
    private var landed: FoamGame.Pigeon?
    private var bubbles: [FoamGame.Bubble] = []
    private var pops: [(bubble: FoamGame.Bubble, time: Double)] = []
    private var presses: [Double: Double] = [:]

    /// Egy játékbeli képkocka után; a megszólaltatandó jelzéseket adja.
    /// Mióta fúj a szél, és mikor állt el; ennyi idő alatt csitul el (s).
    private var wind: (start: Double, end: Double?)?
    private static let lullTime = 0.5

    mutating func follow(_ game: FoamGame, time: Double) -> [FoamCue] {
        for player in game.stage.homes.indices {
            for limb in Limb.allCases {
                let hand = Hand(player: player, limb: limb)
                guard let place = game.tools.tool(limb, of: player)?.blade.center else {
                    speeds[hand] = nil
                    continue
                }
                guard let old = speeds[hand], time > old.time else {
                    if speeds[hand] == nil { speeds[hand] = (place, time, .zero) }
                    continue
                }
                let speed = (place - old.place) / (time - old.time)
                speeds[hand] = (place, time, old.speed + (speed - old.speed) * 0.5)
            }
        }
        for event in game.events {
            switch event {
            case .pigeonLeft(_, let chased): if let landed { left = (landed, game.time, chased) }
            case .pedal(let player):
                let feet = Limb.allCases.filter(\.isFoot).compactMap { game.tools.tool($0, of: player)?.blade.center }
                let pedal = game.pedals[player].min { a, b in Self.gap(a, feet) < Self.gap(b, feet) }
                if let pedal { presses[pedal.position.x] = game.time }
            default: break
            }
        }
        landed = game.pigeon
        if let start = game.gust { wind = (start, nil) } else if let blowing = wind {
            let end = blowing.end ?? time
            wind = time - end < Self.lullTime ? (blowing.start, end) : nil
        }
        // Ami eltűnt, az kipukkadt.
        let kept = Set(game.bubbles.map(\.id))
        pops = pops.filter { game.time - $0.time < Self.popTime } + bubbles.filter { !kept.contains($0.id) }.map { ($0, game.time) }
        bubbles = game.bubbles
        return FoamCue.cues(for: game.events)
    }

    private static func gap(_ pedal: Pedal, _ feet: [SIMD2<Double>]) -> Double {
        feet.map { abs($0.x - pedal.position.x) }.min() ?? .infinity
    }

    /// A folyamatos hangok szintje.
    func loops(_ game: FoamGame) -> [FoamLoop: Float] {
        var levels: [FoamLoop: Float] = [.sponge: 0, .squeak: 0, .water: 0]
        guard !game.isPaused else { return levels }
        switch game.phase {
        case .washing:
            for (hand, track) in speeds {
                guard let tool = game.tools.tool(hand.limb, of: hand.player), tool.isTouching, isOnGlass(track.place, game, isFoot: hand.limb.isFoot) else { continue }
                let level = FoamLoop.level(speed: (track.speed * track.speed).sum().squareRoot())
                switch game.tool(at: track.place) {
                case .sponge: levels[.sponge] = max(levels[.sponge]!, level)
                case .squeegee: levels[.squeak] = max(levels[.squeak]!, level)
                case .none: break
                }
            }
            if presses.values.contains(where: { game.time - $0 < Self.pressTime }) { levels[.water] = 0.8 }
        case .bigPull: levels[.water] = 0.7
        case .rising(let since): levels[.water] = Float(max(0, 0.5 - (game.time - since)))
        case .finished: break
        }
        return levels
    }

    private func isOnGlass(_ place: SIMD2<Double>, _ game: FoamGame, isFoot: Bool) -> Bool {
        game.panes.contains { pane in
            let low = pane.glass.origin - Self.margin, high = pane.glass.origin + pane.glass.size + Self.margin
            // A padlón lépő láb nem mos.
            if isFoot, place.y < pane.glass.origin.y { return false }
            return place.x >= low.x && place.x <= high.x && place.y >= low.y && place.y <= high.y
        }
    }

    // MARK: Kép

    /// - Parameter time: a játék órája, két kameraképkocka között előbbre is járhat.
    func scene(_ game: FoamGame, poses: [BodyPose?], outlines: [Outline?], time: Double, calm: Bool = false) -> FoamGameScene {
        var scene = FoamGameScene()
        let stage = game.stage, isWashing = game.phase == .washing
        scene.time = time
        scene.outlines = stage.homes.indices.map { i in
            guard poses.indices.contains(i), let pose = poses[i], outlines.indices.contains(i), let outline = outlines[i] else { return nil }
            return stage.outline(outline, of: pose, player: i)
        }
        for player in stage.homes.indices where game.isHere[player] {
            for limb in Limb.allCases {
                if let tool = game.tools.tool(limb, of: player) { scene.gloves.append(.init(player: player, place: tool.blade.center, isFoot: limb.isFoot)) }
            }
        }
        scene.bubbles = game.bubbles
        scene.pops = pops.filter { time - $0.time < Self.popTime }
            .map { .init(place: $0.bubble.position, radius: $0.bubble.radius, age: max(0, time - $0.time) / Self.popTime) }
        if let wind {
            scene.gust = time - wind.start
            scene.gale = min(1, max(0, time - wind.start) / 0.6) * (wind.end.map { max(0, 1 - (time - $0) / Self.lullTime) } ?? 1)
        }
        if isWashing { scene.hints = game.panes.flatMap(Self.hints) }
        scene.glass = glass(game, time, calm)
        if !calm, let age = scene.gust { scene.glass.sway = 2 * .pi / 180 * scene.gale * sin(age * 2.4) }
        if calm, case .rising(let since) = game.phase { scene.veil = 1 - abs(2 * min(1, max(0, (time - since) / FoamGame.riseTime)) - 1) }
        return scene
    }

    private func glass(_ game: FoamGame, _ time: Double, _ calm: Bool) -> GlassScene {
        let homes = game.stage.homes, order = homes.indices.sorted { homes[$0] < homes[$1] }
        var glass = GlassScene(room: RoomKind(rawValue: game.rooms[game.window]) ?? .bakery)
        glass.panes = order.map { i in
            let pane = game.panes[i]
            return .init(origin: pane.glass.origin, size: pane.glass.size, glass: pane.glass, stains: pane.stains)
        }
        glass.wide = FoamGameScene.wide(homes.count)
        glass.daylight = Double(game.window)
        let bodies = homes.indices.compactMap { i in game.tools.tracked[i].flatMap { game.stage.root(of: $0, player: i) }.map { $0.x - homes[i] } }
        glass.viewpoint = bodies.isEmpty ? 0 : min(1, max(-1, bodies.reduce(0, +) / Double(bodies.count)))
        glass.pedals = game.pedals.enumerated().flatMap { player, pedals in
            pedals.map { pedal in
                let x = pedal.position.x, age = presses[x].map { time - $0 } ?? .infinity
                let isDry = game.phase == .washing && game.panes[player].stage == .foam && game.panes[player].wetness == 0
                return PedalLook(x: x, press: max(0, 1 - age / Self.pressTime), glow: isDry ? 1 : 0)
            }
        }
        if let pigeon = game.pigeon {
            glass.pigeon = PigeonLook(place: [pigeon.position.x, Self.perch], age: time - pigeon.since)
        } else if let left, time - left.time < Self.leaveTime {
            glass.pigeon = PigeonLook(place: [left.pigeon.position.x, Self.perch], age: left.time - left.pigeon.since, leaving: max(0, time - left.time), chased: left.chased)
        }

        switch game.phase {
        case .washing:
            for player in homes.indices where game.isHere[player] { glass.tools += tools(game, player) }
            // A szoba lakói a legélénkebb kezet figyelik.
            glass.hand = glass.tools.filter { $0.isTouching && $0.kind != .brush }.max { ($0.velocity * $0.velocity).sum() < ($1.velocity * $1.velocity).sum() }?.blade.center
        case .bigPull:
            glass.party = 1
            for player in homes.indices where game.isHere[player] && !game.isAway[player] {
                guard let left = game.tools.tool(.leftHand, of: player)?.blade.center, let right = game.tools.tool(.rightHand, of: player)?.blade.center else { continue }
                let speed = speeds[Hand(player: player, limb: .leftHand)]?.speed ?? .zero
                glass.tools.append(ToolLook(kind: .wideSqueegee, blade: Blade(center: (left + right) / 2, across: [1, 0]), velocity: speed,
                                            width: game.panes[player].glass.size.x * 0.85, isTouching: true))
            }
        case .rising(let since):
            let share = min(1, max(0, (time - since) / FoamGame.riseTime)), way = Self.floor * share * share * (3 - 2 * share)
            // Félútig a kész szoba süllyed el, onnan a következő érkezik.
            if !calm { glass.lift = game.hasRisen ? min(0, way - Self.floor) : min(Self.floor / 2, way) }
            glass.daylight = Double(game.hasRisen ? game.window - 1 : game.window) + share
            glass.party = game.hasRisen ? 0 : 1
        case .finished: glass.party = 1
        }
        return glass
    }

    private func tools(_ game: FoamGame, _ player: Int) -> [ToolLook] {
        Limb.allCases.compactMap { limb in
            // A kefés papucs a padlón is a lábon marad.
            guard let tool = game.tools.tool(limb, of: player), isOnGlass(tool.blade.center, game, isFoot: false) else { return nil }
            let kind = game.tool(at: tool.blade.center)
            guard kind != .none, !limb.isFoot || tool.blade.center.y <= Pane.footTop else { return nil }
            let speed = speeds[Hand(player: player, limb: limb)]?.speed ?? .zero
            if limb.isFoot { return ToolLook(kind: .brush, blade: tool.blade, velocity: speed, width: Pane.brush, isTouching: true) }
            let isSponge = kind == .sponge
            return ToolLook(kind: isSponge ? .sponge : .squeegee, blade: tool.blade, velocity: speed,
                            width: isSponge ? game.difficulty.sponge : game.difficulty.squeegee, isTouching: tool.isTouching)
        }
    }

    /// 80%-tól a hiányzó részek közepe, 15 cm-enként.
    static func hints(_ pane: Pane) -> [SIMD2<Double>] {
        guard pane.stage == .foam || pane.stage == .wipe, pane.progress >= 0.8 else { return [] }
        let size = pane.glass.size, columns = Int(size.x / 0.15), rows = Int(size.y / 0.15)
        return (0..<rows).flatMap { j in
            (0..<columns).map { i in pane.glass.origin + size * [(Double(i) + 0.5) / Double(columns), (Double(j) + 0.5) / Double(rows)] }
        }.filter(pane.needsWork).map { $0 + [0.03 * sin($0.y * 40), 0.03 * sin($0.x * 47)] }
    }
}

extension FoamCue {
    /// Egy képkocka eseményeinek hangjai; ugyanaz a jelzés csak egyszer szól.
    static func cues(for events: [FoamEvent]) -> [FoamCue] {
        var result: [FoamCue] = []
        for event in events {
            let cue: FoamCue? = switch event {
            case .pane(_, .stainDone(.sticker)): .peel
            case .pane(_, .stainDone(.web)): .web
            case .pane(_, .stainDone): .stain
            case .pane(_, .foamed): .foamed
            case .pane(_, .wiped): .wiped
            case .pane(_, .sponge): nil
            case .pedal: .pedal
            case .bubble: .bubble
            case .pigeonLanded, .pigeonLeft: .pigeon
            case .gustWarning: .wind
            case .ducked: .bubble
            case .bigPull: .bigPull
            case .rise: .rise
            // A `finish` az eredménylapé.
            case .gustOver, .together, .windowDone, .finished: nil
            }
            if let cue, !result.contains(cue) { result.append(cue) }
        }
        return result
    }
}

/// A játék képe: a 3D-s ház, előtte a játékosok, a buborékok és a szél.
struct FoamGameStage: View {
    static let colors = [Theme.violet, Theme.turquoise]
    private static let fills = [Color(red: 0.30, green: 0.18, blue: 0.52), Color(red: 0.05, green: 0.36, blue: 0.42)]

    let scene: FoamGameScene
    let players: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            GlassView(scene: scene.glass)
            FoamArt.ink.opacity(scene.veil)
            Canvas { context, size in draw(context, size) }
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }

    private func draw(_ context: GraphicsContext, _ size: CGSize) {
        let view = FoamViewport(size, tall: scene.glass.tall, wide: FoamGameScene.wide(players))
        for hint in scene.hints { sparkle(context, hint, view) }
        for (player, outline) in scene.outlines.enumerated() {
            if let outline { Self.figure(context, outline, view, player: player) }
        }
        for glove in scene.gloves { self.glove(context, glove, view) }
        for bubble in scene.bubbles { self.bubble(context, bubble, view) }
        for pop in scene.pops { burst(context, pop, view) }
        if let gust = scene.gust { wind(context, size, gust, scene.gale) }
    }

    /// Karcsú, teli sziluett; kissé áttetsző, hogy a mögötte maradt kosz is látsszon.
    static func figure(_ context: GraphicsContext, _ outline: Outline, _ view: FoamViewport, player: Int) {
        let shape = outline.solidPath(view.point)
        guard !shape.isEmpty else { return }
        let line = { (width: Double) in StrokeStyle(lineWidth: view.scale * width, lineCap: .round, lineJoin: .round) }
        var outside = context
        outside.clip(to: shape, options: .inverse)
        outside.stroke(shape, with: .color(FoamArt.ink.opacity(0.75)), style: line(0.075))
        context.fill(shape, with: .color(fills[player % 2].opacity(0.6)))
        context.stroke(shape, with: .color(colors[player % 2]), style: line(0.042))
    }

    /// Világító kesztyű, illetve papucs: a karcsú kéz így a hab előtt is látszik.
    private func glove(_ context: GraphicsContext, _ glove: FoamGameScene.Glove, _ view: FoamViewport) {
        let c = view.point(glove.place), r = view.scale * (glove.isFoot ? 0.075 : 0.065), color = Self.colors[glove.player % 2]
        func disc(_ r: Double) -> Path { Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r * (glove.isFoot ? 0.7 : 1), width: r * 2, height: r * (glove.isFoot ? 1.4 : 2))) }
        context.fill(disc(r * 2.4), with: .radialGradient(Gradient(colors: [color.opacity(0.55), color.opacity(0)]), center: c, startRadius: r * 0.6, endRadius: r * 2.4))
        context.fill(disc(r), with: .color(color))
        context.stroke(disc(r), with: .color(.white.opacity(0.9)), lineWidth: r * 0.16)
    }

    private func bubble(_ context: GraphicsContext, _ bubble: FoamGame.Bubble, _ view: FoamViewport) {
        let age = max(0, scene.time - bubble.since), sway = reduceMotion ? 0 : 0.03 * sin(age * 2.4 + Double(bubble.id))
        // Felfújódik, a végén elhalványul.
        let grow = min(1, age / 0.25), r = view.scale * bubble.radius * (0.4 + 0.6 * grow), c = view.point(bubble.position + [sway, 0])
        let disc = Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2))
        var context = context
        context.opacity = min(1, max(0, 4 - age) / 0.4)
        context.fill(disc, with: .radialGradient(Gradient(stops: [.init(color: .white.opacity(0.04), location: 0), .init(color: .white.opacity(0.10), location: 0.7),
                                                                 .init(color: Theme.turquoise.opacity(0.55), location: 0.92), .init(color: Theme.sun.opacity(0.55), location: 1)]),
                                                 center: c, startRadius: 0, endRadius: r))
        context.stroke(disc, with: .conicGradient(Gradient(colors: [Theme.turquoise, .white, Theme.violet, Theme.gold, .white, Theme.turquoise]), center: c,
                                                  angle: .radians(age * 0.6)), lineWidth: max(1.5, r * 0.07))
        context.fill(Path(ellipseIn: CGRect(x: c.x - r * 0.58, y: c.y - r * 0.62, width: r * 0.42, height: r * 0.28)), with: .color(.white.opacity(0.9)))
        context.fill(Path(ellipseIn: CGRect(x: c.x + r * 0.32, y: c.y + r * 0.42, width: r * 0.18, height: r * 0.14)), with: .color(.white.opacity(0.6)))
    }

    private func burst(_ context: GraphicsContext, _ pop: FoamGameScene.Pop, _ view: FoamViewport) {
        let c = view.point(pop.place), fade = 1 - pop.age, r = view.scale * pop.radius * (1 + pop.age * 0.7)
        for i in 0..<10 {
            let angle = Double(i) / 10 * 2 * .pi + 0.3, size = view.scale * 0.016 * (i % 2 == 0 ? 1 : 0.7) * fade
            let p = CGPoint(x: c.x + cos(angle) * r, y: c.y + sin(angle) * r + r * pop.age * pop.age * 0.6)
            context.fill(Path(ellipseIn: CGRect(x: p.x - size, y: p.y - size, width: size * 2, height: size * 2)), with: .color(.white.opacity(0.9 * fade)))
        }
    }

    /// Két másodperces, lágy csillanás a kimaradt részen.
    private func sparkle(_ context: GraphicsContext, _ place: SIMD2<Double>, _ view: FoamViewport) {
        let phase = place.x * 2.1 + place.y * 1.3, glow = 0.5 - 0.5 * cos(scene.time * .pi + phase * 2)
        let c = view.point(place), r = view.scale * 0.05 * (0.7 + 0.3 * glow)
        var star = Path()
        for i in 0..<8 {
            let angle = Double(i) * .pi / 4, long = i % 2 == 0 ? r : r * 0.28
            let p = CGPoint(x: c.x + sin(angle) * long, y: c.y - cos(angle) * long)
            if i == 0 { star.move(to: p) } else { star.addLine(to: p) }
        }
        star.closeSubpath()
        context.fill(star, with: .color(Theme.gold.opacity(0.25 + 0.55 * glow)))
    }

    /// Hosszan elnyúló légáramok és velük sodródó falevelek; a végén elülnek.
    private func wind(_ context: GraphicsContext, _ size: CGSize, _ age: Double, _ power: Double) {
        guard power > 0 else { return }
        for i in 0..<14 {
            let seed = Double((i * 7919) % 97) / 97, y = size.height * (0.12 + 0.76 * Double((i * 31) % 14) / 14)
            let travel = reduceMotion ? seed : (seed + age * (0.45 + 0.35 * seed)).truncatingRemainder(dividingBy: 1)
            let x = size.width * (travel * 1.5 - 0.35), wide = size.width * 0.22
            var line = Path()
            line.move(to: CGPoint(x: x, y: y))
            line.addCurve(to: CGPoint(x: x + wide, y: y), control1: CGPoint(x: x + wide * 0.35, y: y - 26), control2: CGPoint(x: x + wide * 0.65, y: y + 26))
            context.stroke(line, with: .linearGradient(Gradient(colors: [.white.opacity(0), .white.opacity(0.42 * power), .white.opacity(0)]),
                                                       startPoint: CGPoint(x: x, y: y), endPoint: CGPoint(x: x + wide, y: y)),
                           style: StrokeStyle(lineWidth: 5, lineCap: .round))
            guard i % 2 == 0 else { continue }
            var leaf = context
            leaf.translateBy(x: x + wide * 0.6, y: y + 34 * sin(age * 3 + seed * 9))
            leaf.rotate(by: .radians(reduceMotion ? seed * 6 : age * 4 + seed * 6))
            let r = size.height * 0.016
            var shape = Path()
            shape.move(to: CGPoint(x: -r, y: 0))
            shape.addQuadCurve(to: CGPoint(x: r, y: 0), control: CGPoint(x: 0, y: -r * 1.1))
            shape.addQuadCurve(to: CGPoint(x: -r, y: 0), control: CGPoint(x: 0, y: r * 1.1))
            leaf.fill(shape, with: .color((i % 4 == 0 ? Theme.gold : Color(red: 0.90, green: 0.45, blue: 0.20)).opacity(power)))
        }
    }
}
