import BeatCore
import FruitCore
import MotionKit
import SwiftUI

/// Mi látszik a parton egy adott pillanatban. A helyek a közös színpad méterei.
package struct FruitScene {
    package var fruits: [Fruit]
    /// Játékosonként a körvonal a színpadon.
    package var outlines: [Outline?]
    /// A gyors kezek útja, a legrégebbi ponttal elöl.
    package var trails: [[SIMD2<Double>]]
    /// A játék ideje; a gyümölcsök rajza csak ebből és az állapotukból számolódik.
    package var time: Double
    /// 0-tól, mint a `FruitGame.wave`.
    package var wave: Int
    /// Kétjátékosnál a bal oldali játékos; `nil`: a körvonalak helyéből derül ki.
    package var leftPlayer: Int?
    package var place: FruitPlace
    /// Játékosonként, hányszor ütötte már meg a lebegő óriásdinnyét.
    package var giantHits: [Int]
    private var blend: Double?
    /// A háttér folytonos hullámértéke, 0…2 (0 = 1. hullám). Ha nincs megadva, a `wave` adja.
    package var mood: Double {
        get { blend ?? Double(min(2, max(0, wave))) }
        set { blend = newValue }
    }

    package init(fruits: [Fruit] = [], outlines: [Outline?] = [], trails: [[SIMD2<Double>]] = [], time: Double = 0, wave: Int = 0,
                 giantHits: [Int] = [], place: FruitPlace = .beach, mood: Double? = nil, leftPlayer: Int? = nil) {
        self.fruits = fruits
        self.outlines = outlines
        self.trails = trails
        self.time = time
        self.wave = wave
        self.place = place
        self.giantHits = giantHits
        blend = mood
        self.leftPlayer = leftPlayer
    }

    /// Ennyi idő alatt vált át a háttér a következő hullámra.
    static let moodTime = 3.0

    /// A háttér `mood` értéke `elapsed` másodperccel a `from` → `to` hullámváltás után, lágy indulással és érkezéssel.
    package static func mood(from: Double, to: Double, elapsed: Double) -> Double {
        let t = min(1, max(0, elapsed / moodTime))
        let start = min(2, max(0, from)), end = min(2, max(0, to))
        return start + (end - start) * t * t * (3 - 2 * t)
    }
}

/// A színpad métereiből képernyőpontok.
struct FruitViewport {
    let size: CGSize
    let scale: Double
    /// Ennyi méter látszik függőlegesen, és ennyi marad a padló alatt.
    private static let height = 3.35, below = 0.36

    init(size: CGSize, players: Int) {
        self.size = size
        scale = min(size.height / Self.height, size.width / (players > 1 ? 5.9 : 4.2))
    }

    var floor: Double { size.height - Self.below * scale }

    func point(_ p: SIMD2<Double>) -> CGPoint { CGPoint(x: size.width / 2 + p.x * scale, y: floor - p.y * scale) }
}

/// A helyszín a játékosok sziluettjével és a repülő gyümölcsökkel.
package struct FruitStage: View {
    private static let colors = [Theme.violet, Theme.turquoise]
    /// Ennyi ideig látszik egy találat nyoma, és ennyi ideig remeg a kép.
    static let effectTime = 2.0, shakeTime = 0.4

    private let scene: FruitScene
    private let players: Int
    private let isSnapshot: Bool
    private let forcedMotion: Bool?
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion

    package init(scene: FruitScene, players: Int, isSnapshot: Bool = false) {
        self.init(scene: scene, players: players, isSnapshot: isSnapshot, reduceMotion: nil)
    }

    /// A képekhez a „mozgás csökkentése” kézzel is beállítható.
    init(scene: FruitScene, players: Int, isSnapshot: Bool, reduceMotion: Bool?) {
        self.scene = scene
        self.players = players
        self.isSnapshot = isSnapshot
        forcedMotion = reduceMotion
    }

    private var reduceMotion: Bool { forcedMotion ?? systemReduceMotion }

    package var body: some View {
        Group {
            // Álló- és demóképnél közvetlenül az adott időre rajzol, nem a kijelző órájára.
            if isSnapshot {
                canvas(clock: scene.time)
            } else {
                // A díszlet a játék szünetében is mozog.
                TimelineView(.animation) { canvas(clock: $0.date.timeIntervalSinceReferenceDate) }
            }
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }

    private func canvas(clock: Double) -> some View {
        GeometryReader { geometry in
            let shake = shake(geometry.size.height)
            ZStack {
                LandView(place: scene.place, mood: scene.mood, focus: focus, players: players, still: isSnapshot ? clock : nil, calm: reduceMotion)
                    // Remegéskor se látsszon ki a széle; a talaj vonala a helyén marad.
                    .scaleEffect(1.02, anchor: UnitPoint(x: 0.5, y: 0.89))
                Canvas { context, size in draw(context, size) }
            }
            .offset(shake)
        }
    }

    /// A repülő gyümölcsök közepe; a táj állatai ezt követik a szemükkel.
    private var focus: SIMD2<Double>? {
        let flying = scene.fruits.filter { $0.state == .flying && isShown($0, at: scene.time) }
        guard !flying.isEmpty else { return nil }
        return flying.map { $0.position(at: scene.time) }.reduce(.zero, +) / Double(flying.count)
    }

    private func draw(_ context: GraphicsContext, _ size: CGSize) {
        let view = FruitViewport(size: size, players: players)

        let shown = scene.fruits.filter { $0.state != .gone }
        // A foltok és az árnyékok a játékosok mögött, a gyümölcsök előttük.
        for fruit in shown { stain(context, fruit, view) }
        for fruit in shown where fruit.kind.isKick && fruit.state == .flying { ground(context, fruit, view) }
        // A lebegő óriás a játékosok mögött van, hogy a feléje nyúló kar mindig látsszon.
        for fruit in shown where fruit.kind == .giant && fruit.state == .flying { flying(context, fruit, view) }
        for (i, outline) in scene.outlines.enumerated() {
            if let outline { figure(context, outline, Self.colors[i % Self.colors.count], view) }
        }
        for trail in scene.trails { streak(context, trail, view) }
        for fruit in shown {
            switch fruit.state {
            case .flying: if fruit.kind != .giant { flying(context, fruit, view) }
            case let .hit(time, direction, _): hit(context, fruit, since: scene.time - time, at: time, direction, view)
            case .gone: break
            }
        }
    }

    /// Rövid, lecsengő remegés a kaktusz és az óriásdinnye után.
    private func shake(_ height: Double) -> CGSize {
        guard !reduceMotion else { return .zero }
        for fruit in scene.fruits where fruit.kind == .cactus || fruit.kind == .giant {
            guard case let .hit(time, _, _) = fruit.state else { continue }
            let age = scene.time - time
            guard age >= 0, age < Self.shakeTime else { continue }
            let strength = height * 0.012 * pow(1 - age / Self.shakeTime, 2)
            return CGSize(width: strength * cos(age * 55), height: strength * 0.6 * sin(age * 71))
        }
        return .zero
    }

    // MARK: Játékos

    /// Karcsú, teli sziluett.
    private func figure(_ context: GraphicsContext, _ outline: Outline, _ color: Color, _ view: FruitViewport) {
        let shape = outline.solidPath(view.point)
        guard !shape.isEmpty else { return }
        let box = shape.boundingRect
        let line = { (width: Double) in StrokeStyle(lineWidth: view.scale * width, lineCap: .round, lineJoin: .round) }
        // Árnyék a homokon.
        context.fill(disc(CGPoint(x: box.midX, y: view.floor), view.scale * 0.34, view.scale * 0.055), with: .color(.black.opacity(0.3)))
        context.stroke(shape, with: .color(FruitArt.rgb(0x160A2C).opacity(0.75)), style: line(0.075))
        context.stroke(shape, with: .color(color), style: line(0.042))
        context.fill(shape, with: .color(FruitArt.rgb(0x1C0E3A)))
        context.fill(shape, with: .linearGradient(Gradient(colors: [color.opacity(0.85), color.opacity(0.5)]),
                                                  startPoint: CGPoint(x: 0, y: box.minY), endPoint: CGPoint(x: 0, y: box.maxY)))
    }

    /// A kéz mögötti fénycsík: a vége felé vékonyodik és halványul.
    private func streak(_ context: GraphicsContext, _ trail: [SIMD2<Double>], _ view: FruitViewport) {
        guard trail.count > 1 else { return }
        let points = trail.map(view.point)
        for (width, color) in [(0.11, FruitArt.rgb(0xFFD45E).opacity(0.35)), (0.045, Color.white)] {
            for i in 1..<points.count {
                let k = Double(i) / Double(points.count - 1)
                var line = Path()
                line.move(to: points[i - 1])
                line.addLine(to: points[i])
                context.stroke(line, with: .color(color.opacity(k)), style: StrokeStyle(lineWidth: view.scale * width * k, lineCap: .round))
            }
        }
    }

    // MARK: Repülő gyümölcs

    private func disc(_ c: CGPoint, _ rx: Double, _ ry: Double) -> Path {
        Path(ellipseIn: CGRect(x: c.x - rx, y: c.y - ry, width: rx * 2, height: ry * 2))
    }

    private func disc(_ c: CGPoint, _ r: Double) -> Path { disc(c, r, r) }

    private func isShown(_ fruit: Fruit, at time: Double) -> Bool {
        time >= fruit.start && time <= fruit.start + fruit.flight
    }

    private func playerColor(_ fruit: Fruit) -> Color {
        players > 1 ? Self.colors[abs(fruit.player) % Self.colors.count] : FruitArt.rgb(0xFFF2C0)
    }

    func angle(_ fruit: Fruit, at time: Double) -> Double {
        let age = time - fruit.start, turn = fruit.id % 2 == 0 ? 1.0 : -1.0
        switch fruit.kind {
        case .orange, .kiwi: return turn * age * (reduceMotion ? 0.5 : 2.2)
        // Ezek állva ismerhetők fel a legkönnyebben: csak billegnek.
        case .apple, .mango, .pineapple, .cactus: return reduceMotion ? 0 : turn * 0.3 * sin(age * 3)
        // Gurulás.
        case .melon, .coconut: return (fruit.position(at: time).x) / fruit.radius
        case .giant: return reduceMotion ? 0 : 0.06 * sin(age * 2)
        }
    }

    /// A rúgnivaló alatt a homokon fénylő talpkör: ebből látszik, hogy lábbal kell.
    private func ground(_ context: GraphicsContext, _ fruit: Fruit, _ view: FruitViewport) {
        guard isShown(fruit, at: scene.time) else { return }
        let p = fruit.position(at: scene.time), c = view.point([p.x, 0]), r = view.scale * fruit.radius
        let color = players > 1 ? playerColor(fruit) : FruitArt.rgb(0xFFD45E)
        context.fill(disc(c, r * 1.9, r * 0.5), with: .color(color.opacity(0.35)))
        context.stroke(disc(c, r * 1.9, r * 0.5), with: .color(.white.opacity(0.9)), lineWidth: r * 0.12)
        context.stroke(disc(c, r * 2.3, r * 0.66), with: .color(color), lineWidth: r * 0.14)
        context.fill(disc(c, r * 0.9, r * 0.22), with: .color(.black.opacity(0.4)))
    }

    private func flying(_ context: GraphicsContext, _ fruit: Fruit, _ view: FruitViewport) {
        let time = scene.time
        guard isShown(fruit, at: time) else { return }
        let c = view.point(fruit.position(at: time)), r = view.scale * fruit.radius
        switch fruit.kind {
        case .cactus:
            // Piros tiltókör, lassan lélegzik.
            let breath = reduceMotion ? 1 : 1 + 0.05 * sin((time - fruit.start) * 4)
            context.fill(disc(c, r * 1.6 * breath), with: .color(FruitArt.rgb(0xFF1E3C).opacity(0.3)))
            context.stroke(disc(c, r * 1.6 * breath), with: .color(.white), lineWidth: r * 0.22)
            context.stroke(disc(c, r * 1.6 * breath), with: .color(FruitArt.rgb(0xE80F2F)), lineWidth: r * 0.15)
        case .giant:
            giantAura(context, c, r, time - fruit.start)
        default:
            halo(context, c, r * 1.55, playerColor(fruit))
            if !fruit.kind.isKick { trace(context, fruit, view) }
        }
        var body = context
        body.translateBy(x: c.x, y: c.y)
        FruitArt.whole(body, fruit.kind, radius: r * 1.06, angle: angle(fruit, at: time))
        if fruit.kind == .cactus {
            // Tiltótábla-jel a sarkon.
            let badge = CGPoint(x: c.x + r * 1.15, y: c.y - r * 1.15)
            context.fill(disc(badge, r * 0.46), with: .color(.white))
            context.fill(disc(badge, r * 0.38), with: .color(FruitArt.rgb(0xE80F2F)))
            var cross = Path()
            for side in [-1.0, 1.0] {
                cross.move(to: CGPoint(x: badge.x - r * 0.17, y: badge.y - side * r * 0.17))
                cross.addLine(to: CGPoint(x: badge.x + r * 0.17, y: badge.y + side * r * 0.17))
            }
            context.stroke(cross, with: .color(.white), style: StrokeStyle(lineWidth: r * 0.13, lineCap: .round))
        }
    }

    /// Lágy udvar a gyümölcs mögött, hogy az alkonyi égen is elváljon.
    private func halo(_ context: GraphicsContext, _ c: CGPoint, _ r: Double, _ color: Color) {
        context.fill(disc(c, r), with: .radialGradient(Gradient(stops: [
            .init(color: color.opacity(0.95), location: 0), .init(color: color.opacity(0.75), location: 0.68),
            .init(color: color.opacity(0), location: 1),
        ]), center: c, startRadius: 0, endRadius: r))
    }

    private func trace(_ context: GraphicsContext, _ fruit: Fruit, _ view: FruitViewport) {
        for i in 1...4 {
            let time = scene.time - Double(i) * 0.05
            guard time > fruit.start else { break }
            context.fill(disc(view.point(fruit.position(at: time)), view.scale * fruit.radius * (0.55 - 0.1 * Double(i))),
                         with: .color(FruitArt.juice(fruit.kind).opacity(0.4 - 0.08 * Double(i))))
        }
    }

    /// Melyik játékos áll bal oldalt. A helyük számít, nem a sorszámuk; ha valamelyik nem látszik, a 0.
    static func leftPlayer(_ outlines: [Outline?]) -> Int {
        let middles = outlines.map { outline -> Double? in
            let xs = outline?.loops.flatMap { $0.map(\.x) } ?? []
            guard let low = xs.min(), let high = xs.max() else { return nil }
            return (low + high) / 2
        }
        guard middles.count == 2, let first = middles[0], let second = middles[1] else { return 0 }
        return second < first ? 1 : 0
    }

    private func giantAura(_ context: GraphicsContext, _ c: CGPoint, _ r: Double, _ age: Double) {
        context.fill(disc(c, r * 1.4), with: .radialGradient(Gradient(stops: [
            .init(color: FruitArt.rgb(0xFFD45E).opacity(0.55), location: 0.65), .init(color: FruitArt.rgb(0xFFD45E).opacity(0), location: 1),
        ]), center: c, startRadius: 0, endRadius: r * 1.4))
        // Lassan forgó, rövid sugarak.
        let turn = reduceMotion ? 0 : age * 0.25
        for i in 0..<12 {
            let a = Double(i) / 12 * 2 * .pi + turn
            var ray = Path()
            ray.move(to: CGPoint(x: c.x + cos(a) * r * 1.26, y: c.y + sin(a) * r * 1.26))
            ray.addLine(to: CGPoint(x: c.x + cos(a) * r * 1.36, y: c.y + sin(a) * r * 1.36))
            context.stroke(ray, with: .color(FruitArt.rgb(0xFFF2C0).opacity(0.5)), style: StrokeStyle(lineWidth: r * 0.04, lineCap: .round))
        }
        let hits = { (player: Int) in scene.giantHits.indices.contains(player) ? scene.giantHits[player] : 0 }
        if players > 1 {
            // Két játékosnál mindenki a saját oldali, saját színű felét üti.
            let left = scene.leftPlayer ?? Self.leftPlayer(scene.outlines)
            for (player, start) in [(left, 100.0), (1 - left, -80.0)] {
                arc(context, c, r, from: start, span: 160, Self.colors[player], done: hits(player) > 0)
            }
        } else {
            // Egyedül három ütés kell: a gyűrű harmadonként telik meg.
            for i in 0..<3 {
                arc(context, c, r, from: -86 + Double(i) * 120, span: 112, FruitArt.rgb(0xFFD45E), done: hits(0) > i)
            }
        }
    }

    /// A gyűrű egy darabja: üresen vékony és halvány, a megütött vastag, telt és fényes.
    private func arc(_ context: GraphicsContext, _ c: CGPoint, _ r: Double, from: Double, span: Double, _ color: Color, done: Bool) {
        var path = Path()
        path.addArc(center: c, radius: r * 1.16, startAngle: .degrees(from), endAngle: .degrees(from + span), clockwise: false)
        func stroke(_ color: Color, _ width: Double) {
            context.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: r * width, lineCap: .round))
        }
        if done {
            stroke(.white, 0.21)
            stroke(color, 0.15)
            stroke(.white.opacity(0.75), 0.035)
            let middle = (from + span / 2) * .pi / 180
            let p = CGPoint(x: c.x + cos(middle) * r * 1.16, y: c.y + sin(middle) * r * 1.16)
            FruitArt.star(context, p, r * 0.17, FruitArt.rgb(0x1A0A22))
            FruitArt.star(context, p, r * 0.12, .white)
        } else {
            // Sötét sín: egy játékosnál az arany gyűrű is csak így válik el a megtelttől.
            stroke(FruitArt.rgb(0x1A0A22).opacity(0.65), 0.09)
            stroke(players > 1 ? color.opacity(0.8) : .white.opacity(0.45), 0.035)
        }
    }

    // MARK: Találat

    private static func random(_ id: Int, _ k: Int) -> Double {
        let value = sin(Double(id &* 37 &+ k) * 12.9898) * 43758.5453
        return value - value.rounded(.down)
    }

    /// Léfolt ott, ahol a találat érte.
    private func stain(_ context: GraphicsContext, _ fruit: Fruit, _ view: FruitViewport) {
        guard case let .hit(time, _, _) = fruit.state, fruit.kind != .cactus else { return }
        let age = scene.time - time
        guard age >= 0, age < Self.effectTime else { return }
        let c = view.point(fruit.position(at: time)), grow = min(1, 0.5 + age * 5)
        let r = view.scale * fruit.radius * grow, fade = min(1, (Self.effectTime - age) / 1.2)
        var blot = disc(c, r * 0.85)
        for i in 0..<11 {
            let a = (Double(i) + Self.random(fruit.id, i)) / 11 * 2 * .pi, d = r * (0.8 + 0.8 * Self.random(fruit.id, 20 + i))
            let size = r * (0.12 + 0.2 * Self.random(fruit.id, 40 + i))
            // Azonos körüljárású körök: a nem-nulla kitöltés egy foltot ad belőlük.
            blot.addPath(disc(CGPoint(x: c.x + cos(a) * d, y: c.y + sin(a) * d), size))
            blot.addPath(disc(CGPoint(x: c.x + cos(a) * d * 0.62, y: c.y + sin(a) * d * 0.62), size * 1.5))
        }
        context.fill(blot, with: .color(FruitArt.juice(fruit.kind).opacity(0.62 * fade)))
    }

    private func hit(_ context: GraphicsContext, _ fruit: Fruit, since age: Double, at time: Double,
                     _ direction: SIMD2<Double>, _ view: FruitViewport) {
        guard age >= 0, age < Self.effectTime else { return }
        let from = view.point(fruit.position(at: time)), r = view.scale * fruit.radius
        let norm = length(direction)
        // Képernyőirány: felfelé negatív.
        let d = norm > 0.001 ? SIMD2(direction.x / norm, -direction.y / norm) : SIMD2(1, 0)
        let gravity = view.scale * 3.2

        if fruit.kind.isKick {
            // Az elrúgott gyümölcs egészben repül el, pörögve, kisebbedve és elhalványulva.
            func at(_ t: Double) -> CGPoint {
                let offset = Self.kickOffset(direction, age: t, scale: view.scale)
                return CGPoint(x: from.x + offset.x, y: from.y + offset.y)
            }
            var flight = context
            flight.opacity = Self.kickOpacity(age: age)
            for i in 1...6 {
                let t = age - Double(i) * 0.035
                guard t > 0 else { break }
                flight.fill(disc(at(t), r * (0.8 - 0.1 * Double(i))), with: .color(.white.opacity(0.45 - 0.06 * Double(i))))
            }
            flight.translateBy(x: at(age).x, y: at(age).y)
            FruitArt.whole(flight, fruit.kind, radius: r * 1.06 * max(0.35, 1 - 0.4 * age),
                           angle: kickAngle(fruit, hitAt: time, age: age, toward: direction))
            impact(context, from, r, age)
        } else if fruit.kind == .cactus {
            var body = context
            body.opacity = min(1, (Self.effectTime - age) * 2)
            body.translateBy(x: from.x + d.x * view.scale * 0.5 * age, y: from.y - view.scale * 0.8 * age + gravity * 0.6 * age * age)
            FruitArt.whole(body, .cactus, radius: r * 1.06, angle: (d.x < 0 ? -1 : 1) * age * (reduceMotion ? 1 : 4))
            prickle(context, from, r, age)
        } else {
            // Két fél a vágás mentén, a vágásra merőlegesen szétválva.
            let tilt = atan2(d.x, -d.y), across = SIMD2(cos(tilt), sin(tilt))
            var fade = context
            fade.opacity = min(1, (Self.effectTime - age) * 2)
            for side in [-1.0, 1.0] {
                let apart = r * 0.35 + view.scale * 0.75 * age
                var body = fade
                body.translateBy(x: from.x + across.x * side * apart + d.x * view.scale * 0.5 * age,
                                 y: from.y + across.y * side * apart + d.y * view.scale * 0.5 * age - view.scale * 0.5 * age + gravity * 0.55 * age * age)
                FruitArt.half(body, fruit.kind, radius: r * 1.06, angle: tilt + side * age * (reduceMotion ? 0.8 : 2.6), side: side)
            }
            // A vágás fénye: rövid, halványuló vonal.
            if age < 0.2 {
                var slash = Path()
                slash.move(to: CGPoint(x: from.x - d.x * r * 2.4, y: from.y - d.y * r * 2.4))
                slash.addLine(to: CGPoint(x: from.x + d.x * r * 2.4, y: from.y + d.y * r * 2.4))
                context.stroke(slash, with: .color(.white.opacity(1 - age / 0.2)), style: StrokeStyle(lineWidth: r * 0.16, lineCap: .round))
            }
        }
        if fruit.kind != .cactus { drops(context, fruit, from, r, age, view) }
    }

    /// Az elrúgott gyümölcs elmozdulása képpontban. Mindig legalább kissé felfelé megy, és a hatás végéig nem fordul vissza.
    static func kickOffset(_ direction: SIMD2<Double>, age: Double, scale: Double) -> CGPoint {
        let norm = length(direction)
        let d = norm > 0.001 ? direction / norm : SIMD2(1, 0)
        return CGPoint(x: d.x * scale * 3.4 * age, y: min(-d.y, -0.6) * scale * 3.4 * age + scale * 0.4 * age * age)
    }

    static func kickOpacity(age: Double) -> Double { min(1, max(0, (effectTime - age) / 0.8)) }

    /// A pörgés a találat pillanatának gurulási szögéről indul.
    func kickAngle(_ fruit: Fruit, hitAt time: Double, age: Double, toward direction: SIMD2<Double>) -> Double {
        angle(fruit, at: time) + (direction.x < 0 ? -1.0 : 1.0) * age * (reduceMotion ? 2 : 9)
    }

    /// Fröccsenő lé: csökkentett mozgásnál harmadannyi csepp.
    private func drops(_ context: GraphicsContext, _ fruit: Fruit, _ from: CGPoint, _ r: Double, _ age: Double, _ view: FruitViewport) {
        guard age < 1.2 else { return }
        let count = (fruit.kind == .giant ? 90 : 30) / (reduceMotion ? 3 : 1)
        let color = FruitArt.juice(fruit.kind), big = fruit.kind == .giant ? 0.6 : 1.0
        for i in 0..<count {
            let random = { Self.random(fruit.id, $0 + i * 5) }
            let a = random(100) * 2 * .pi, speed = view.scale * (0.5 + 1.6 * random(101)) * (fruit.kind == .giant ? 1.5 : 1)
            let p = CGPoint(x: from.x + cos(a) * (r * 0.6 + speed * age),
                            y: from.y + sin(a) * (r * 0.6 + speed * age) - view.scale * 0.6 * age + view.scale * 2 * age * age)
            let size = r * (0.07 + 0.13 * random(102)) * (1 - age / 1.2) * big
            context.fill(disc(p, size), with: .color(color))
            context.fill(disc(CGPoint(x: p.x - size * 0.3, y: p.y - size * 0.3), size * 0.3), with: .color(.white.opacity(0.8)))
        }
    }

    /// Rúgás csattanása: táguló gyűrű és csillagok; csökkentett mozgásnál helyben, halványabban.
    private func impact(_ context: GraphicsContext, _ c: CGPoint, _ r: Double, _ age: Double) {
        guard age < 0.5 else { return }
        let life = age / 0.5, spread = reduceMotion ? 0 : life, strength = (reduceMotion ? 0.5 : 1) * (1 - life)
        context.stroke(disc(c, r * (1.2 + 1.6 * spread)), with: .color(.white.opacity(strength)),
                       lineWidth: r * (reduceMotion ? 0.08 : 0.2 * (1 - life)))
        let count = reduceMotion ? 3 : 6
        for i in 0..<count {
            let a = Double(i) / Double(count) * 2 * .pi + 0.4, d = r * (1.4 + 1.4 * spread)
            FruitArt.star(context, CGPoint(x: c.x + cos(a) * d, y: c.y + sin(a) * d),
                          r * (reduceMotion ? 0.2 : 0.3 * (1 - life * 0.5)), FruitArt.rgb(0xFFD45E).opacity(strength))
        }
    }

    /// Megszúrta: piros, tüskés villanás a kaktusz körül (helyben, nem az egész képen).
    private func prickle(_ context: GraphicsContext, _ c: CGPoint, _ r: Double, _ age: Double) {
        guard age < 0.8 else { return }
        let life = age / 0.8, out = r * (1.4 + 0.9 * min(1, age * 4))
        var burst = Path()
        for i in 0..<24 {
            let a = Double(i) / 24 * 2 * .pi, d = i % 2 == 0 ? out : out * 0.6
            let p = CGPoint(x: c.x + cos(a) * d, y: c.y + sin(a) * d)
            if i == 0 { burst.move(to: p) } else { burst.addLine(to: p) }
        }
        burst.closeSubpath()
        context.fill(burst, with: .color(FruitArt.rgb(0xFF1430).opacity(0.85 * (1 - life * life))))
        context.stroke(burst, with: .color(.white.opacity(1 - life)), lineWidth: r * 0.1)
        let text = context.resolve(Text("Au!").font(Theme.display(r * 0.8)).foregroundStyle(.white.opacity(1 - life)))
        context.draw(text, at: CGPoint(x: c.x, y: c.y - out - r * 0.4))
    }
}
