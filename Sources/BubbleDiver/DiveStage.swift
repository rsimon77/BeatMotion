import BeatCore
import BubbleCore
import MotionKit
import SwiftUI

enum DiverColor {
    static let players = [Theme.violet, Theme.turquoise]
    static let deep = Color(red: 0.012, green: 0.075, blue: 0.165)
    static let water = Color(red: 0.020, green: 0.290, blue: 0.420)
    static let light = Color(red: 0.420, green: 0.880, blue: 0.930)
}

/// Mi látszik a kupolában egy adott pillanatban. A helyek a közös színpad méterei.
struct DiveScene {
    struct Diver {
        var color: Color
        var name: String?
        var home: Double
        var joints: [BeatCore.Joint: SIMD2<Double>] = [:]
        var limbs: [Limb: SIMD2<Double>] = [:]
    }

    /// Lék vagy a kamerapróba köre.
    struct Target {
        var id: Int
        var center: SIMD2<Double>
        var radius: Double
        var color: Color
        var isFoot: Bool
        /// 0…1, mennyire forrt már be.
        var progress = 0.0
        var age: Double
        /// Ennyi ideig marad nyitva.
        var limit: Double
        var kind = Dive.Kind.crack
    }

    /// Kimaradt lék, amelyen éppen bezúdul a víz.
    struct Flood {
        var id: Int
        var center: SIMD2<Double>
        var radius: Double
        var age: Double
    }

    /// Ahová egy nagy állat tart; `progress` 0…1 az ütközésig.
    struct Approach: Equatable {
        var spot: SIMD2<Double>
        var radius: Double
        var progress: Double
    }

    struct Burst {
        var center: SIMD2<Double>
        var radius: Double
        var color: Color
        var age: Double
        /// Kihagyott körnél csak elhalványul.
        var isHit = true
        var points: Int?
    }

    var divers: [Diver] = []
    var targets: [Target] = []
    var bursts: [Burst] = []
    var floods: [Flood] = []
    var approach: Approach?
    /// Az ütközés óta eltelt idő, amíg a kupola még rázkódik.
    var hitAge: Double?
    /// 0…1, a kupolába ömlött víz.
    var water = 0.0

    static let shakeTime = 0.4

    /// A víz felszíne a képernyőn: 0 a padló, 1 a kupola teteje.
    static func surfaceY(water: Double, height: Double) -> Double { height * (0.955 - 0.90 * min(1, max(0, water))) }

    /// A vízsugár ereje 0…1: gyorsan feltör, és `Dive.floodTime` alatt elhal.
    static func floodStrength(age: Double) -> Double {
        guard age >= 0, age < Dive.floodTime else { return 0 }
        let fall = max(0, (age / Dive.floodTime - 0.35) / 0.65)
        return min(1, age / 0.15) * (1 - fall * fall * (3 - 2 * fall))
    }

    /// Lecsengő, enyhe rázkódás az ütés után.
    static func shake(age: Double?, height: Double, reduceMotion: Bool) -> CGSize {
        guard !reduceMotion, let age, age >= 0, age < shakeTime else { return .zero }
        let strength = height * 0.012 * pow(1 - age / shakeTime, 2)
        return CGSize(width: strength * cos(age * 55), height: strength * 0.6 * sin(age * 71))
    }
}

/// Az üvegkupola a tenger előtt, a játékosok neonfiguráival és a lékekkel.
struct DiveStage: View {
    let scene: @MainActor () -> DiveScene
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isSnapshot) private var isSnapshot

    var body: some View {
        TimelineView(.animation(paused: isSnapshot)) { timeline in
            let scene = scene()
            Canvas { context, size in
                let clock = isSnapshot ? 7.3 : timeline.date.timeIntervalSinceReferenceDate * (reduceMotion ? 0.3 : 1)
                let view = StageView(size: size, players: scene.divers.count)
                let shake = DiveScene.shake(age: scene.hitAge, height: size.height, reduceMotion: reduceMotion)
                var context = context
                context.translateBy(x: shake.width, y: shake.height)
                // Amíg zúdul a víz, nyugtalanabb a felszín.
                let agitation = reduceMotion ? 0 : scene.floods.map { DiveScene.floodStrength(age: $0.age) }.max() ?? 0
                dome(context, size)
                flood(context, size, scene.water, agitation, clock)
                // A lék a test előtt is látszik, a kéz és a láb a lék előtt.
                for diver in scene.divers { figure(context, diver, view) }
                if let approach = scene.approach { mark(context, approach, view, clock) }
                let surface = DiveScene.surfaceY(water: scene.water, height: size.height)
                for flood in scene.floods { jet(context, flood, view, surface, clock) }
                // A közös repedés legalul, hogy a törései ne takarják a többi léket.
                for target in scene.targets.sorted(by: { $0.kind == .impact && $1.kind != .impact }) {
                    switch target.kind {
                    case .crack: leak(context, target, view, clock)
                    case .impact: impact(context, target, view, clock)
                    case .surprise(let creature): surprise(context, target, creature, view, clock)
                    }
                }
                for diver in scene.divers { limbs(context, diver, view) }
                for burst in scene.bursts { draw(context, burst, view) }
            }
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }

    // MARK: Díszlet

    /// Vékony üvegbordák, hogy a tenger maradjon a főszereplő.
    private func dome(_ context: GraphicsContext, _ size: CGSize) {
        let center = CGPoint(x: size.width / 2, y: size.height * 0.96)
        for i in 0..<4 {
            let w = size.width * (0.99 - 0.3 * Double(i))
            var rib = Path()
            rib.addArc(center: .zero, radius: 1, startAngle: .degrees(180), endAngle: .degrees(360), clockwise: false)
            let shape = rib.applying(CGAffineTransform(translationX: center.x, y: center.y).scaledBy(x: w / 2, y: size.height * 0.94))
            context.stroke(shape, with: .color(.white.opacity(0.07)), lineWidth: i == 0 ? 22 : 9)
            context.stroke(shape, with: .color(.white.opacity(i == 0 ? 0.42 : 0.2)), lineWidth: i == 0 ? 3 : 1.5)
        }
        let floor = Path(ellipseIn: CGRect(x: -size.width * 0.1, y: size.height * 0.905, width: size.width * 1.2, height: size.height * 0.32))
        context.fill(floor, with: .color(DiverColor.deep.opacity(0.42)))
        context.stroke(floor, with: .color(.white.opacity(0.45)), lineWidth: 3)
    }

    /// A kupola belseje a padlóval; a víz nem folyik ki az üvegen.
    private func inside(_ size: CGSize) -> Path {
        var path = Path()
        path.addArc(center: .zero, radius: 1, startAngle: .degrees(180), endAngle: .degrees(360), clockwise: false)
        path = path.applying(CGAffineTransform(translationX: size.width / 2, y: size.height * 0.96)
            .scaledBy(x: size.width * 0.495, y: size.height * 0.94))
        path.addLine(to: CGPoint(x: size.width * 0.995, y: size.height + 20))
        path.addLine(to: CGPoint(x: size.width * 0.005, y: size.height + 20))
        path.closeSubpath()
        return path
    }

    /// A lékeken beömlött víz: áttetsző, hullámzó felszín a kupolában.
    private func flood(_ context: GraphicsContext, _ size: CGSize, _ water: Double, _ agitation: Double, _ clock: Double) {
        guard water > 0.005 else { return }
        var context = context
        context.clip(to: inside(size))
        let level = DiveScene.surfaceY(water: water, height: size.height)
        let height = size.height * (0.007 + 0.014 * agitation)
        for layer in 0..<2 {
            let k = Double(layer)
            var line = Path()
            for step in 0...64 {
                let x = Double(step) / 64
                let wave = sin(x * 9 + clock * (1.1 + k * 0.4) + k * 2) + 0.5 * sin(x * 21 - clock * 1.7 + k)
                    + agitation * 0.6 * sin(x * 47 + clock * 5 + k * 3)
                let p = CGPoint(x: x * size.width, y: level + wave * height + k * 9)
                if step == 0 { line.move(to: p) } else { line.addLine(to: p) }
            }
            var body = line
            body.addLine(to: CGPoint(x: size.width, y: size.height + 20))
            body.addLine(to: CGPoint(x: 0, y: size.height + 20))
            body.closeSubpath()
            context.fill(body, with: .linearGradient(Gradient(colors: [DiverColor.light.opacity(0.34), DiverColor.water.opacity(0.36)]),
                                                     startPoint: CGPoint(x: 0, y: level), endPoint: CGPoint(x: 0, y: size.height)))
            if layer == 0 {
                context.stroke(line, with: .color(DiverColor.light.opacity(0.35)), lineWidth: 12)
                context.stroke(line, with: .color(.white.opacity(0.85)), lineWidth: 4)
            }
        }
        // Lassan szálló buborékok mutatják, hogy ez víz a kupolán belül.
        let depth = size.height - level
        for i in 0..<28 {
            let life = (clock * (0.06 + 0.07 * Self.random(i, 3)) + Self.random(i, 4)).truncatingRemainder(dividingBy: 1)
            let p = CGPoint(x: size.width * Self.random(i, 5) + sin(clock + Double(i)) * 8, y: size.height - depth * life)
            context.stroke(disc(p, size.height * (0.003 + 0.006 * Self.random(i, 6))), with: .color(.white.opacity(0.4)), lineWidth: 1.5)
        }
    }

    /// A kimaradt lékből ívben zúduló víz, csobbanással ott, ahol a felszínre ér.
    private func jet(_ context: GraphicsContext, _ flood: DiveScene.Flood, _ view: StageView, _ surface: Double, _ clock: Double) {
        let strength = DiveScene.floodStrength(age: flood.age)
        guard strength > 0.01 else { return }
        let c = view.point(flood.center), r = view.scale * flood.radius, random = { Self.random(flood.id, $0) }
        let power = reduceMotion ? strength * 0.7 : strength
        // Befelé, a kupola közepe felé spriccel.
        let side: Double = abs(c.x - view.size.width / 2) < r ? (flood.id % 2 == 0 ? 1 : -1) : c.x < view.size.width / 2 ? 1 : -1
        let isUnder = surface < c.y + r * 0.6
        let drop = isUnder ? r * 1.4 : surface - c.y
        let reach = (r * 2.4 + drop * 0.22) * (0.55 + 0.45 * power), lift = r * 1.5 * power
        func at(_ u: Double) -> CGPoint { CGPoint(x: c.x + side * reach * u, y: c.y - lift * u + (drop + lift) * u * u) }

        // Csipkés szélű lyuk az üvegben; a sugár ebből tör elő.
        var hole = Path(), shards = Path()
        for i in 0..<14 {
            let angle = Double(i) / 14 * 2 * .pi, out = r * (i % 2 == 0 ? 0.62 : 0.4) * (0.85 + 0.3 * random(350 + i))
            let p = CGPoint(x: c.x + cos(angle) * out, y: c.y + sin(angle) * out)
            if i == 0 { hole.move(to: p) } else { hole.addLine(to: p) }
            guard i % 2 == 0 else { continue }
            let far = r * (0.95 + 0.45 * random(370 + i)), bend = angle + 0.2 * (random(390 + i) - 0.5)
            shards.move(to: p)
            shards.addLine(to: CGPoint(x: c.x + cos(bend) * far, y: c.y + sin(bend) * far))
        }
        hole.closeSubpath()
        let fade = min(1, power * 2)
        context.fill(hole, with: .color(DiverColor.deep.opacity(0.85 * fade)))
        context.stroke(hole, with: .color(.white.opacity(0.9 * fade)), style: StrokeStyle(lineWidth: 3, lineJoin: .miter))
        context.stroke(shards, with: .color(.white.opacity(0.75 * fade)), lineWidth: 2.5)

        // A sugár eleje kilő, a végén elszakad a léktől.
        let head = reduceMotion ? 1 : min(1, flood.age / 0.3)
        let tail = reduceMotion ? 0 : max(0, (flood.age - 1.7) / (Dive.floodTime - 1.7))
        if head > tail {
            func ribbon(_ factor: Double) -> Path {
                var upper: [CGPoint] = [], lower: [CGPoint] = []
                for step in 0...24 {
                    let u = tail + (head - tail) * Double(step) / 24, p = at(u), q = at(u + 0.01)
                    let length = max(0.001, hypot(q.x - p.x, q.y - p.y)), nx = -(q.y - p.y) / length, ny = (q.x - p.x) / length
                    let ripple = reduceMotion ? 1 : 1 + 0.12 * sin(u * 26 - clock * 17)
                    // Víz alatt a vége elvékonyodik.
                    let half = r * (0.2 + 0.28 * u) * factor * power * ripple * (isUnder ? 1 - 0.9 * u * u : 1)
                    upper.append(CGPoint(x: p.x + nx * half, y: p.y + ny * half))
                    lower.append(CGPoint(x: p.x - nx * half, y: p.y - ny * half))
                }
                var path = Path()
                path.addLines(upper + lower.reversed())
                path.closeSubpath()
                return path
            }
            context.fill(ribbon(1.55), with: .color(DiverColor.light.opacity(0.32)))
            context.fill(ribbon(1), with: .color(Color(red: 0.55, green: 0.86, blue: 0.98).opacity(0.92)))
            context.stroke(ribbon(1), with: .color(DiverColor.deep.opacity(0.45)), lineWidth: 2)
            context.fill(ribbon(0.38), with: .color(.white.opacity(0.95)))
            if head < 1 { context.fill(disc(at(head), r * (0.2 + 0.28 * head) * power), with: .color(.white.opacity(0.9))) }
            // Futó csíkok: ettől látszik, hogy folyik.
            for (k, offset) in [-0.55, 0.6].enumerated() {
                var line = Path()
                for step in 0...24 {
                    let u = tail + (head - tail) * Double(step) / 24, p = at(u)
                    let q = CGPoint(x: p.x, y: p.y + offset * r * (0.2 + 0.28 * u) * power)
                    if step == 0 { line.move(to: q) } else { line.addLine(to: q) }
                }
                context.stroke(line, with: .color(.white.opacity(0.75)),
                               style: StrokeStyle(lineWidth: r * 0.06, lineCap: .round, dash: [r * 0.3, r * 0.45],
                                                  dashPhase: -clock * r * 5 + Double(k) * r * 0.3))
            }
        }

        // Elszabadult cseppek a sugár körül.
        for i in 0..<(reduceMotion ? 10 : 30) {
            let u = (clock * (0.8 + 0.5 * random(200 + i)) + random(230 + i)).truncatingRemainder(dividingBy: 1)
            guard u >= tail, u <= head else { continue }
            let p = at(u), jitter = r * (0.25 + 0.7 * u)
            let q = CGPoint(x: p.x + (random(260 + i) - 0.5) * jitter * 1.6, y: p.y + (random(290 + i) - 0.5) * jitter * 1.6)
            context.fill(disc(q, r * (0.04 + 0.06 * random(320 + i)) * power), with: .color(.white.opacity(0.9 * power)))
        }

        if isUnder {
            // Víz alatt: felfelé törő buborékok.
            for i in 0..<22 {
                let life = (clock * (0.6 + 0.4 * random(380 + i)) + random(410 + i)).truncatingRemainder(dividingBy: 1)
                let p = CGPoint(x: c.x + side * reach * life * 0.6 + (random(440 + i) - 0.5) * r * 1.8 * life,
                                y: c.y - max(0, c.y - surface) * life * life)
                context.stroke(disc(p, r * (0.05 + 0.1 * random(470 + i))), with: .color(.white.opacity((1 - life * 0.6) * power)), lineWidth: 2.5)
            }
        } else if head >= 1 {
            splash(context, at(1), r, power, clock, random)
        }
    }

    private func splash(_ context: GraphicsContext, _ p: CGPoint, _ r: Double, _ power: Double, _ clock: Double, _ random: (Int) -> Double) {
        // Táguló hullámgyűrűk.
        for i in 0..<3 {
            let life = reduceMotion ? Double(i + 1) / 4 : (clock * 0.9 + Double(i) / 3).truncatingRemainder(dividingBy: 1)
            let w = r * (1.2 + 3.2 * life)
            context.stroke(Path(ellipseIn: CGRect(x: p.x - w / 2, y: p.y - w * 0.11, width: w, height: w * 0.22)),
                           with: .color(.white.opacity(0.7 * (1 - life) * power)), lineWidth: 3)
        }
        // Felcsapódó cseppek.
        for i in 0..<(reduceMotion ? 6 : 18) {
            let life = (clock * (1.1 + 0.6 * random(500 + i)) + random(530 + i)).truncatingRemainder(dividingBy: 1)
            let x = (random(560 + i) - 0.5) * r * 4 * life, y = -r * (1 + 1.4 * random(590 + i)) * 4 * life * (1 - life) * power
            context.fill(disc(CGPoint(x: p.x + x, y: p.y + y), r * (0.05 + 0.07 * random(620 + i)) * power),
                         with: .color(.white.opacity((1 - life * 0.5) * power)))
        }
        // Hab.
        for i in 0..<11 {
            let x = (Double(i) / 10 - 0.5) * r * 2.4, bob = reduceMotion ? 0 : sin(clock * 6 + Double(i) * 2) * r * 0.05
            let size = r * (0.14 + 0.16 * random(650 + i)) * power * (1 - abs(x) / (r * 2.6))
            context.fill(disc(CGPoint(x: p.x + x, y: p.y + bob - size * 0.4), size), with: .color(.white.opacity(0.92 * power)))
        }
    }

    /// Neoncső elmosás nélkül: egyre keskenyebb, egyre fényesebb vonalak.
    private func glow(_ context: GraphicsContext, _ path: Path, _ color: Color, width: Double) {
        for (factor, alpha) in [(3.0, 0.16), (1.9, 0.3), (1.0, 1.0)] {
            context.stroke(path, with: .color(color.opacity(alpha)), style: StrokeStyle(lineWidth: width * factor, lineCap: .round, lineJoin: .round))
        }
    }

    private func disc(_ c: CGPoint, _ r: Double) -> Path { Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2)) }

    // MARK: Játékos

    private func figure(_ context: GraphicsContext, _ diver: DiveScene.Diver, _ view: StageView) {
        if let name = diver.name {
            let text = context.resolve(Text(name).font(Theme.display(30)).foregroundStyle(diver.color)), c = view.point([diver.home, -0.18])
            let box = CGRect(x: c.x, y: c.y, width: 0, height: 0)
                .insetBy(dx: -text.measure(in: CGSize(width: 600, height: 100)).width / 2 - 22, dy: -25)
            context.fill(Path(roundedRect: box, cornerRadius: 25), with: .color(DiverColor.deep.opacity(0.8)))
            context.draw(text, at: c)
        }
        guard !diver.joints.isEmpty else { return }
        func at(_ joint: BeatCore.Joint) -> CGPoint? { diver.joints[joint].map(view.point) }
        var bones = Path()
        for (a, b) in BeatCore.Joint.bones {
            guard let from = at(a), let to = at(b) else { continue }
            bones.move(to: from)
            bones.addLine(to: to)
        }
        // Sötét perem választja el a színes tengertől.
        let line = { (width: Double) in StrokeStyle(lineWidth: view.scale * width, lineCap: .round, lineJoin: .round) }
        context.stroke(bones, with: .color(DiverColor.deep.opacity(0.6)), style: line(0.21))
        context.stroke(bones, with: .color(diver.color.opacity(0.4)), style: line(0.165))
        context.stroke(bones, with: .color(diver.color), style: line(0.10))
        context.stroke(bones, with: .color(.white.opacity(0.8)), style: line(0.03))
        if let nose = at(.nose) {
            // Búvársisak.
            let r = view.scale * 0.22
            context.fill(disc(nose, r * 1.18), with: .color(DiverColor.deep.opacity(0.6)))
            context.fill(disc(nose, r), with: .color(DiverColor.deep.opacity(0.55)))
            glow(context, disc(nose, r), diver.color, width: view.scale * 0.045)
            var shine = Path()
            shine.addArc(center: nose, radius: r * 0.7, startAngle: .degrees(200), endAngle: .degrees(255), clockwise: false)
            context.stroke(shine, with: .color(.white.opacity(0.85)), style: line(0.035))
        }
    }

    private func limbs(_ context: GraphicsContext, _ diver: DiveScene.Diver, _ view: StageView) {
        for (limb, point) in diver.limbs {
            let c = view.point(point), r = view.scale * (limb.isFoot ? 0.10 : 0.12)
            context.fill(disc(c, r * 1.9), with: .color(diver.color.opacity(0.3)))
            context.fill(disc(c, r * 1.35), with: .color(diver.color.opacity(0.8)))
            context.fill(disc(c, r), with: .color(.white))
        }
    }

    // MARK: Lék

    private static func random(_ id: Int, _ k: Int) -> Double {
        let value = sin(Double(id &* 37 &+ k) * 12.9898) * 43758.5453
        return value - value.rounded(.down)
    }

    private func leak(_ context: GraphicsContext, _ target: DiveScene.Target, _ view: StageView, _ clock: Double) {
        let c = view.point(target.center), grow = reduceMotion ? 1 : min(1, 0.55 + target.age * 3)
        let r = view.scale * target.radius * grow, random = { Self.random(target.id, $0) }

        // Szétfutó repedések az üvegben.
        var cracks = Path()
        for i in 0..<9 {
            var angle = (Double(i) + 0.7 * random(i)) / 9 * 2 * .pi, p = CGPoint(x: c.x + cos(angle) * r * 0.8, y: c.y + sin(angle) * r * 0.8)
            cracks.move(to: p)
            for j in 0..<3 {
                angle += (random(20 + i * 3 + j) - 0.5) * 1.1
                let step = r * (0.18 + 0.22 * random(60 + i * 3 + j))
                p = CGPoint(x: p.x + cos(angle) * step, y: p.y + sin(angle) * step)
                cracks.addLine(to: p)
            }
        }
        context.stroke(cracks, with: .color(DiverColor.deep.opacity(0.5)), style: StrokeStyle(lineWidth: 6, lineJoin: .miter))
        context.stroke(cracks, with: .color(.white.opacity(0.9)), style: StrokeStyle(lineWidth: 2.5, lineJoin: .miter))

        spray(context, target, c, r, clock, count: 26)
        plate(context, target, c, r, color: target.color, healing: Theme.gold)
    }

    /// Ahová a nagy állat tart: növekvő, lágy célkereszt, hogy tudják, hol fog megrepedni.
    private func mark(_ context: GraphicsContext, _ approach: DiveScene.Approach, _ view: StageView, _ clock: Double) {
        let c = view.point(approach.spot), grow = min(1, max(0, approach.progress))
        let r = view.scale * approach.radius * (0.35 + 0.65 * grow), alpha = min(1, grow * 5)
        let breath = reduceMotion ? 0 : sin(clock * 3) * 0.04
        context.fill(disc(c, r), with: .color(DiverColor.deep.opacity(0.4 * alpha)))
        context.fill(disc(c, r * grow), with: .color(Theme.gold.opacity(0.16 * alpha)))
        context.stroke(disc(c, r * (1 + breath)), with: .color(Theme.gold.opacity(0.9 * alpha)),
                       style: StrokeStyle(lineWidth: r * 0.09, lineCap: .round, dash: [r * 0.32, r * 0.2],
                                          dashPhase: reduceMotion ? 0 : clock * r * 0.4))
        context.stroke(disc(c, r * 0.55), with: .color(.white.opacity(0.7 * alpha)), lineWidth: r * 0.05)
        var ticks = Path()
        for i in 0..<4 {
            let angle = Double(i) / 4 * 2 * .pi, x = cos(angle), y = sin(angle)
            ticks.move(to: CGPoint(x: c.x + x * r * 0.75, y: c.y + y * r * 0.75))
            ticks.addLine(to: CGPoint(x: c.x + x * r * 1.3, y: c.y + y * r * 1.3))
        }
        glow(context, ticks, Theme.gold.opacity(alpha), width: r * 0.06)
        context.fill(disc(c, r * 0.1), with: .color(.white.opacity(alpha)))
    }

    /// A nagy állat ütötte repedés: hosszú, elágazó törések, közös arany gyűrű.
    private func impact(_ context: GraphicsContext, _ target: DiveScene.Target, _ view: StageView, _ clock: Double) {
        let c = view.point(target.center), grow = reduceMotion ? 1 : min(1, 0.6 + target.age * 2.5)
        let r = view.scale * target.radius * grow, random = { Self.random(target.id, $0) }
        // Ahogy forr, a törések is húzódnak vissza.
        let length = 1 - 0.45 * target.progress

        var cracks = Path(), twigs = Path()
        var ring: [CGPoint] = []
        for i in 0..<9 {
            var angle = (Double(i) + 0.5 * random(i)) / 9 * 2 * .pi, p = CGPoint(x: c.x + cos(angle) * r, y: c.y + sin(angle) * r)
            cracks.move(to: p)
            for j in 0..<4 {
                let turn = (random(20 + i * 4 + j) - 0.5) * 0.9
                let step = r * (0.25 + 0.3 * random(70 + i * 4 + j)) * length * (i % 2 == 0 ? 1.25 : 0.85)
                p = CGPoint(x: p.x + cos(angle + turn) * step, y: p.y + sin(angle + turn) * step)
                cracks.addLine(to: p)
                if j == 0 { ring.append(p) }
                if j == 1 || j == 2 {
                    var branch = angle + (j == 1 ? 0.9 : -0.9), q = p
                    twigs.move(to: q)
                    for k in 0..<2 {
                        branch += (random(130 + i * 6 + j * 2 + k) - 0.5) * 0.8
                        q = CGPoint(x: q.x + cos(branch) * step * 0.6, y: q.y + sin(branch) * step * 0.6)
                        twigs.addLine(to: q)
                    }
                }
            }
        }
        // Pókháló: a törések között néhány megtört keresztrepedés.
        for i in ring.indices where random(200 + i) > 0.45 {
            let next = ring[(i + 1) % ring.count]
            let middle = CGPoint(x: c.x + ((ring[i].x + next.x) / 2 - c.x) * 0.86, y: c.y + ((ring[i].y + next.y) / 2 - c.y) * 0.86)
            twigs.move(to: ring[i])
            twigs.addLine(to: middle)
            twigs.addLine(to: next)
        }
        let style = { (width: Double) in StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .miter) }
        context.stroke(cracks, with: .color(DiverColor.deep.opacity(0.65)), style: style(r * 0.11))
        context.stroke(twigs, with: .color(DiverColor.deep.opacity(0.5)), style: style(r * 0.065))
        context.stroke(cracks, with: .color(Theme.gold), style: style(r * 0.055))
        context.stroke(twigs, with: .color(Theme.gold.opacity(0.9)), style: style(r * 0.028))
        context.stroke(cracks, with: .color(.white), style: style(r * 0.018))

        spray(context, target, c, r, clock, count: 44)
        plate(context, target, c, r, color: Theme.gold, healing: .white)
    }

    /// Spriccelő buborékok; ahogy beforr, egyre kevesebb.
    private func spray(_ context: GraphicsContext, _ target: DiveScene.Target, _ c: CGPoint, _ r: Double, _ clock: Double, count: Int) {
        let random = { Self.random(target.id, $0) }
        for i in 0..<count where Double(i) < Double(count) * (1 - target.progress) {
            let life = (clock * (0.7 + 0.5 * random(400 + i)) + random(450 + i)).truncatingRemainder(dividingBy: 1)
            let angle = random(500 + i) * 2 * .pi, reach = r * (0.75 + 1.15 * life)
            let p = CGPoint(x: c.x + cos(angle) * reach, y: c.y + sin(angle) * reach - r * 0.9 * life * life)
            let size = r * (0.04 + 0.07 * random(550 + i)) * (1 - 0.4 * life), alpha = min(1, life * 6) * (1 - life)
            context.fill(disc(p, size), with: .color(.white.opacity(0.35 * alpha)))
            context.stroke(disc(p, size), with: .color(.white.opacity(alpha)), lineWidth: 2)
        }
    }

    /// Sötét üveg a tenyérnek vagy a cipőnek, fogyó időgyűrűvel.
    private func plate(_ context: GraphicsContext, _ target: DiveScene.Target, _ c: CGPoint, _ r: Double, color: Color, healing: Color) {
        // Sötét, hogy bármilyen hal előtt jól látszódjon.
        context.fill(disc(c, r), with: .color(DiverColor.deep.opacity(0.78)))
        context.fill(disc(c, r), with: .color(color.opacity(0.32)))
        context.stroke(disc(c, r), with: .color(.white.opacity(0.35)), lineWidth: r * 0.12)
        // A hátralévő idő a peremen fogy.
        context.stroke(arc(c, r, 1 - target.age / target.limit), with: .color(color),
                       style: StrokeStyle(lineWidth: r * 0.14, lineCap: .round))
        if target.progress > 0 {
            glow(context, arc(c, r * 0.80, target.progress), healing, width: r * 0.14)
        }
        var icon = context.resolve(Image(systemName: target.isFoot ? "shoe.fill" : "hand.raised.fill"))
        icon.shading = .color(target.progress > 0 ? healing : .white)
        let scale = r * (target.isFoot ? 1.1 : 0.9) / max(icon.size.width, icon.size.height)
        context.draw(icon, in: CGRect(x: c.x - icon.size.width * scale / 2, y: c.y - icon.size.height * scale / 2,
                                      width: icon.size.width * scale, height: icon.size.height * scale))
    }

    // MARK: Meglepetés

    /// A lyukból kiugró lény arany gyűrűben: nincs fogyó idő, csak hívogat.
    private func surprise(_ context: GraphicsContext, _ target: DiveScene.Target, _ creature: Dive.Creature, _ view: StageView, _ clock: Double) {
        let c = view.point(target.center), r = view.scale * target.radius
        // Rugós kiugrás, a végén pedig visszabújik.
        let pop = reduceMotion ? 1 : max(0, 1 - exp(-target.age * 7) * cos(target.age * 14))
        let size = pop * min(1, max(0, target.limit - target.age) / 0.35)
        let breath = reduceMotion ? 0 : sin(clock * 3.2) * 0.04
        context.fill(disc(c, r * 1.05), with: .color(DiverColor.deep.opacity(0.62)))
        context.fill(disc(c, r * 1.05), with: .color(Theme.gold.opacity(0.14)))
        glow(context, disc(c, r * (1.12 + breath)), Theme.gold, width: r * 0.09)
        // Csillagocskák keringenek körülötte.
        for i in 0..<6 {
            let angle = Double(i) / 6 * 2 * .pi + (reduceMotion ? 0 : clock * 0.6)
            let p = CGPoint(x: c.x + cos(angle) * r * 1.5, y: c.y + sin(angle) * r * 1.5)
            context.fill(Self.sparkle(p, r * (i % 2 == 0 ? 0.17 : 0.11)), with: .color(i % 2 == 0 ? Theme.gold : .white))
        }
        // A lyuk, amelyből előbújt.
        context.fill(Path(ellipseIn: CGRect(x: c.x - r * 0.7, y: c.y + r * 0.55, width: r * 1.4, height: r * 0.42)),
                     with: .color(.black.opacity(0.7)))
        let peek = reduceMotion ? 0 : sin(clock * 1.7)
        var body = context
        body.translateBy(x: c.x + peek * r * 0.16, y: c.y + r * 0.7 - size * r * 0.7)
        body.rotate(by: .radians(peek * 0.12))
        body.scaleBy(x: size, y: size)
        // Pislogás nagyjából három másodpercenként.
        let isBlinking = !isSnapshot && clock.truncatingRemainder(dividingBy: 2.9) < 0.14
        CreatureArt.draw(creature, in: body, radius: r, look: reduceMotion ? 0 : peek, isBlinking: isBlinking,
                         clock: reduceMotion ? 0 : clock)
        // A lyuk pereme a lény előtt.
        var lip = Path()
        lip.addArc(center: .zero, radius: 1, startAngle: .degrees(0), endAngle: .degrees(180), clockwise: false)
        let edge = lip.applying(CGAffineTransform(translationX: c.x, y: c.y + r * 0.76).scaledBy(x: r * 0.7, y: r * 0.21))
        context.stroke(edge, with: .color(.white.opacity(0.9)), style: StrokeStyle(lineWidth: r * 0.07, lineCap: .round))
    }

    private static func sparkle(_ c: CGPoint, _ r: Double) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: c.x, y: c.y - r))
        for (end, _) in [(CGPoint(x: c.x + r, y: c.y), 0), (CGPoint(x: c.x, y: c.y + r), 1),
                         (CGPoint(x: c.x - r, y: c.y), 2), (CGPoint(x: c.x, y: c.y - r), 3)] {
            path.addQuadCurve(to: end, control: c)
        }
        return path
    }

    /// Fentről induló ív, `share` 0…1.
    private func arc(_ c: CGPoint, _ r: Double, _ share: Double) -> Path {
        var path = Path()
        path.addArc(center: c, radius: r, startAngle: .degrees(-90), endAngle: .degrees(-90 + 360 * min(1, max(0, share))), clockwise: false)
        return path
    }

    /// A betömött lék buborékként kipukkan, a pont felszáll belőle.
    private func draw(_ context: GraphicsContext, _ burst: DiveScene.Burst, _ view: StageView) {
        let c = view.point(burst.center), r = view.scale * burst.radius, t = burst.age / 0.6
        if burst.age >= 0, t < 1 {
            guard burst.isHit else {
                context.stroke(disc(c, r), with: .color(burst.color.opacity(0.4 * (1 - t))), lineWidth: 4)
                return
            }
            let spread = reduceMotion ? 0.3 : 1 - (1 - t) * (1 - t)
            context.stroke(disc(c, r * (1 + 0.5 * spread)), with: .color(.white.opacity(0.8 * (1 - t))), lineWidth: r * 0.1 * (1 - t))
            for i in 0..<14 {
                let angle = Double(i) / 14 * 2 * .pi, reach = r * (1 + spread * 0.9)
                context.fill(disc(CGPoint(x: c.x + cos(angle) * reach, y: c.y + sin(angle) * reach), r * 0.13 * (1 - t * 0.6)),
                             with: .color((i % 2 == 0 ? Theme.gold : burst.color).opacity(1 - t)))
            }
        }
        if let points = burst.points, burst.age >= 0, burst.age < 1.2 {
            let fade = min(1, (1.2 - burst.age) / 0.4), at = CGPoint(x: c.x, y: c.y - (reduceMotion ? 0 : burst.age * r * 0.8))
            for (color, shift) in [(DiverColor.deep, 4.0), (Theme.gold, 0)] {
                context.draw(Text("+\(points)").font(Theme.display(r * 0.62)).foregroundStyle(color.opacity(fade)), at: CGPoint(x: at.x + shift, y: at.y + shift))
            }
        }
    }
}

/// A lékből kukucskáló lények; az origó a test közepe, `radius` a gyűrű sugara.
enum CreatureArt {
    private static let orange = Color(red: 1.0, green: 0.56, blue: 0.12), peach = Color(red: 1.0, green: 0.76, blue: 0.35)
    private static let pink = Color(red: 0.98, green: 0.45, blue: 0.66), yellow = Color(red: 1.0, green: 0.86, blue: 0.16)
    private static let beak = Color(red: 1.0, green: 0.50, blue: 0.08), ink = Color(red: 0.07, green: 0.05, blue: 0.14)

    static func draw(_ creature: Dive.Creature, in context: GraphicsContext, radius r: Double, look: Double, isBlinking: Bool, clock: Double) {
        func oval(_ x: Double, _ y: Double, _ w: Double, _ h: Double) -> Path {
            Path(ellipseIn: CGRect(x: (x - w / 2) * r, y: (y - h / 2) * r, width: w * r, height: h * r))
        }
        func p(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: x * r, y: y * r) }
        func part(_ path: Path, _ color: Color, rim: Double = 0.05) {
            context.stroke(path, with: .color(ink.opacity(0.75)), style: StrokeStyle(lineWidth: rim * 2 * r, lineJoin: .round))
            context.fill(path, with: .color(color))
        }
        func eye(_ x: Double, _ y: Double, _ size: Double) {
            part(oval(x, y, size, size), .white, rim: 0.035)
            guard !isBlinking else {
                part(oval(x, y, size, size), creature == .fish ? orange : creature == .octopus ? pink : yellow, rim: 0.035)
                var lid = Path()
                lid.move(to: p(x - size * 0.4, y))
                lid.addQuadCurve(to: p(x + size * 0.4, y), control: p(x, y + size * 0.3))
                context.stroke(lid, with: .color(ink), style: StrokeStyle(lineWidth: r * 0.05, lineCap: .round))
                return
            }
            let px = x + look * size * 0.16
            context.fill(oval(px, y + size * 0.04, size * 0.56, size * 0.56), with: .color(ink))
            context.fill(oval(px - size * 0.1, y - size * 0.1, size * 0.2, size * 0.2), with: .color(.white))
        }

        switch creature {
        case .fish:
            // Aranyhal szemből, dülledt szemekkel.
            let wag = sin(clock * 6) * 0.07
            for side in [-1.0, 1] {
                var fin = Path()
                fin.move(to: p(side * 0.45, 0.05))
                fin.addQuadCurve(to: p(side * 0.98, -0.3 + wag), control: p(side * 0.75, -0.3))
                fin.addQuadCurve(to: p(side * 0.45, 0.35), control: p(side * 1.0, 0.35 + wag))
                part(fin, peach)
            }
            var crest = Path()
            crest.move(to: p(-0.25, -0.45))
            crest.addQuadCurve(to: p(0.3, -0.48), control: p(0.15 + wag, -1.05))
            crest.closeSubpath()
            part(crest, peach)
            part(oval(0, 0.05, 1.25, 1.15), orange)
            context.fill(oval(0, 0.33, 0.8, 0.5), with: .color(peach.opacity(0.8)))
            eye(-0.34, -0.3, 0.56)
            eye(0.34, -0.3, 0.56)
            part(oval(0, 0.3, 0.34, 0.24), Color(red: 1.0, green: 0.35, blue: 0.35), rim: 0.04)
            context.fill(oval(0, 0.3, 0.18, 0.12), with: .color(ink))
        case .octopus:
            for i in 0..<6 {
                let side: Double = i < 3 ? -1 : 1, k = Double(i % 3)
                let wave = sin(clock * 4 + Double(i) * 1.3) * 0.13
                var arm = Path()
                arm.move(to: p(side * (0.15 + 0.1 * k), 0.15))
                arm.addCurve(to: p(side * (1.02 - 0.3 * k), -0.05 + 0.33 * k + wave),
                             control1: p(side * (0.45 + 0.05 * k), 0.55 + 0.1 * k), control2: p(side * (0.85 - 0.2 * k), 0.55 + 0.2 * k - wave))
                let style = { (w: Double) in StrokeStyle(lineWidth: w * r, lineCap: .round) }
                context.stroke(arm, with: .color(ink.opacity(0.75)), style: style(0.27))
                context.stroke(arm, with: .color(pink), style: style(0.19))
            }
            part(oval(0, -0.2, 1.05, 1.1), pink)
            context.fill(oval(-0.25, -0.58, 0.22, 0.14), with: .color(.white.opacity(0.55)))
            eye(-0.23, -0.2, 0.38)
            eye(0.23, -0.2, 0.38)
            for side in [-1.0, 1] { context.fill(oval(side * 0.34, 0.08, 0.18, 0.12), with: .color(.red.opacity(0.35))) }
            var smile = Path()
            smile.move(to: p(-0.16, 0.1))
            smile.addQuadCurve(to: p(0.16, 0.1), control: p(0, 0.34))
            context.stroke(smile, with: .color(ink), style: StrokeStyle(lineWidth: r * 0.055, lineCap: .round))
        case .duck:
            part(oval(0, 0.36, 1.3, 0.72), yellow)
            for side in [-1.0, 1] {
                let flap = sin(clock * 5) * 0.08
                var wing = Path()
                wing.move(to: p(side * 0.45, 0.18))
                wing.addQuadCurve(to: p(side * 0.92, 0.08 - flap), control: p(side * 0.68, 0.02))
                wing.addQuadCurve(to: p(side * 0.42, 0.52), control: p(side * 0.82, 0.55))
                part(wing, Color(red: 1.0, green: 0.74, blue: 0.10), rim: 0.035)
            }
            part(oval(0, -0.28, 0.92, 0.9), yellow)
            var tuft = Path()
            tuft.move(to: p(-0.05, -0.7))
            tuft.addQuadCurve(to: p(0.22, -0.92), control: p(-0.02, -0.96))
            context.stroke(tuft, with: .color(yellow), style: StrokeStyle(lineWidth: r * 0.09, lineCap: .round))
            eye(-0.2, -0.42, 0.29)
            eye(0.2, -0.42, 0.29)
            // Csőr.
            part(oval(look * 0.05, -0.02, 0.62, 0.26), beak, rim: 0.04)
            var mouth = Path()
            mouth.move(to: p(look * 0.05 - 0.26, -0.02))
            mouth.addQuadCurve(to: p(look * 0.05 + 0.26, -0.02), control: p(look * 0.05, 0.08))
            context.stroke(mouth, with: .color(ink.opacity(0.7)), style: StrokeStyle(lineWidth: r * 0.035, lineCap: .round))
        }
    }
}

/// A színpad (méter) → képernyő.
struct StageView {
    let size: CGSize
    let scale: Double
    /// Ennyi méter látszik függőlegesen, és ennyi marad a padló alatt.
    private static let height = 3.6, below = 0.30

    init(size: CGSize, players: Int) {
        self.size = size
        // Keskeny ablakban kisebb a figura, hogy a szélső lékek is kiférjenek.
        scale = min(size.height / Self.height, size.width / (players > 1 ? 6.3 : 3.6))
    }

    func point(_ p: SIMD2<Double>) -> CGPoint {
        CGPoint(x: size.width / 2 + p.x * scale, y: size.height - (p.y + Self.below) * scale)
    }
}
