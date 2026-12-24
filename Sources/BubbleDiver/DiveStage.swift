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
    /// 0…1, a kupolába ömlött víz.
    var water = 0.0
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
                dome(context, size)
                flood(context, size, scene.water, clock)
                // A lék a test előtt is látszik, a kéz és a láb a lék előtt.
                for diver in scene.divers { figure(context, diver, view) }
                for target in scene.targets { leak(context, target, view, clock) }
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

    /// A lékeken beömlött víz: áttetsző, hullámzó felszín a kupolában.
    private func flood(_ context: GraphicsContext, _ size: CGSize, _ water: Double, _ clock: Double) {
        guard water > 0.005 else { return }
        for layer in 0..<2 {
            let k = Double(layer), top = size.height * (1 - 0.06 - 0.4 * water)
            var surface = Path()
            surface.move(to: CGPoint(x: 0, y: size.height))
            for step in 0...48 {
                let x = Double(step) / 48
                let wave = sin(x * 9 + clock * (1.1 + k * 0.4) + k * 2) + 0.5 * sin(x * 21 - clock * 1.7 + k)
                surface.addLine(to: CGPoint(x: x * size.width, y: top + wave * size.height * 0.008 + k * 7))
            }
            surface.addLine(to: CGPoint(x: size.width, y: size.height))
            surface.closeSubpath()
            context.fill(surface, with: .linearGradient(Gradient(colors: [DiverColor.light.opacity(0.26), DiverColor.water.opacity(0.24)]),
                                                        startPoint: CGPoint(x: 0, y: top), endPoint: CGPoint(x: 0, y: size.height)))
            if layer == 0 { context.stroke(surface, with: .color(.white.opacity(0.55)), lineWidth: 3) }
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

        // Spriccelő buborékok; ahogy beforr, egyre kevesebb.
        for i in 0..<26 where Double(i) < 26 * (1 - target.progress) {
            let life = (clock * (0.7 + 0.5 * random(100 + i)) + random(130 + i)).truncatingRemainder(dividingBy: 1)
            let angle = random(160 + i) * 2 * .pi, reach = r * (0.75 + 1.15 * life)
            let p = CGPoint(x: c.x + cos(angle) * reach, y: c.y + sin(angle) * reach - r * 0.9 * life * life)
            let size = r * (0.05 + 0.09 * random(190 + i)) * (1 - 0.4 * life), alpha = min(1, life * 6) * (1 - life)
            context.fill(disc(p, size), with: .color(.white.opacity(0.35 * alpha)))
            context.stroke(disc(p, size), with: .color(.white.opacity(alpha)), lineWidth: 2)
        }

        // Sötét üveg a tenyérnek, hogy bármilyen hal előtt jól látszódjon.
        context.fill(disc(c, r), with: .color(DiverColor.deep.opacity(0.78)))
        context.fill(disc(c, r), with: .color(target.color.opacity(0.32)))
        context.stroke(disc(c, r), with: .color(.white.opacity(0.35)), lineWidth: r * 0.12)
        // A hátralévő idő a peremen fogy.
        context.stroke(arc(c, r, 1 - target.age / target.limit), with: .color(target.color),
                       style: StrokeStyle(lineWidth: r * 0.14, lineCap: .round))
        if target.progress > 0 {
            glow(context, arc(c, r * 0.80, target.progress), Theme.gold, width: r * 0.14)
        }
        var icon = context.resolve(Image(systemName: target.isFoot ? "shoe.fill" : "hand.raised.fill"))
        icon.shading = .color(target.progress > 0 ? Theme.gold : .white)
        let scale = r * (target.isFoot ? 1.1 : 0.9) / max(icon.size.width, icon.size.height)
        context.draw(icon, in: CGRect(x: c.x - icon.size.width * scale / 2, y: c.y - icon.size.height * scale / 2,
                                      width: icon.size.width * scale, height: icon.size.height * scale))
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
