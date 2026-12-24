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

/// Mi látszik a kupolában egy adott pillanatban.
struct DiveScene {
    struct Diver {
        var color: Color
        var pose: BodyPose?
        var space: BodySpace?
        var circle: Trial.Circle?
        var outcome: Trial.Outcome?
    }

    var divers: [Diver]
    /// A kamera képeinek ideje.
    var time: Double
}

/// A víz alatti üvegkupola a játékosok neonfiguráival és a körökkel.
struct DiveStage: View {
    let scene: @MainActor () -> DiveScene
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isSnapshot) private var isSnapshot

    var body: some View {
        TimelineView(.animation(paused: isSnapshot)) { timeline in
            let scene = scene()
            Canvas { context, size in
                let clock = isSnapshot || reduceMotion ? 7 : timeline.date.timeIntervalSinceReferenceDate
                water(context, size, clock)
                let view = StageView(size: size)
                for (i, diver) in scene.divers.enumerated() {
                    let home = view.home(i, of: scene.divers.count)
                    if let circle = diver.circle {
                        target(context, circle, diver.color, view, home, age: scene.time - circle.openedAt)
                    }
                    figure(context, diver, view, home)
                    if let outcome = diver.outcome { burst(context, outcome, diver.color, view, home, age: scene.time - outcome.time) }
                }
            }
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }

    // MARK: Díszlet

    private func water(_ context: GraphicsContext, _ size: CGSize, _ clock: Double) {
        let all = CGRect(origin: .zero, size: size)
        context.fill(Path(all), with: .linearGradient(Gradient(colors: [DiverColor.water, DiverColor.deep]),
                                                      startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height)))
        // Felülről beszűrődő fénynyalábok.
        for i in 0..<5 {
            let x = size.width * (0.12 + 0.19 * Double(i)), sway = sin(clock * 0.25 + Double(i)) * size.width * 0.02
            var ray = Path()
            ray.move(to: CGPoint(x: x, y: 0))
            ray.addLine(to: CGPoint(x: x + size.width * 0.05, y: 0))
            ray.addLine(to: CGPoint(x: x + size.width * 0.15 + sway, y: size.height))
            ray.addLine(to: CGPoint(x: x - size.width * 0.05 + sway, y: size.height))
            ray.closeSubpath()
            context.fill(ray, with: .linearGradient(Gradient(colors: [DiverColor.light.opacity(0.13), .clear]),
                                                    startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height * 0.8)))
        }
        // Felszálló buborékok, mindig ugyanazon a pályán.
        for i in 0..<34 {
            let k = Double(i), r = 3 + (k * 7).truncatingRemainder(dividingBy: 11)
            let speed = 0.035 + 0.004 * (k * 5).truncatingRemainder(dividingBy: 9)
            let y = 1.05 - (k * 0.137 + clock * speed).truncatingRemainder(dividingBy: 1.1)
            let x = (k * 0.618).truncatingRemainder(dividingBy: 1) + 0.008 * sin(clock * 0.9 + k)
            let box = CGRect(x: x * size.width - r, y: y * size.height - r, width: r * 2, height: r * 2)
            context.stroke(Path(ellipseIn: box), with: .color(DiverColor.light.opacity(0.35)), lineWidth: 1.5)
        }
        // A kupola bordái és a padló íve.
        let center = CGPoint(x: size.width / 2, y: size.height * 0.96)
        for i in 0..<4 {
            let w = size.width * (0.98 - 0.29 * Double(i))
            var rib = Path()
            rib.addArc(center: .zero, radius: 1, startAngle: .degrees(180), endAngle: .degrees(360), clockwise: false)
            let shape = rib.applying(CGAffineTransform(translationX: center.x, y: center.y).scaledBy(x: w / 2, y: size.height * 0.93))
            glow(context, shape, DiverColor.light, width: i == 0 ? 6 : 2.5, strength: i == 0 ? 0.55 : 0.22)
        }
        let floor = CGRect(x: -size.width * 0.1, y: size.height * 0.915, width: size.width * 1.2, height: size.height * 0.3)
        context.fill(Path(ellipseIn: floor), with: .color(DiverColor.deep.opacity(0.85)))
        glow(context, Path(ellipseIn: floor), DiverColor.light, width: 3, strength: 0.4)
    }

    /// Neoncső elmosás nélkül: egyre keskenyebb, egyre fényesebb vonalak.
    private func glow(_ context: GraphicsContext, _ path: Path, _ color: Color, width: Double, strength: Double = 1) {
        for (factor, alpha) in [(3.2, 0.12), (2.0, 0.22), (1.0, 1.0)] {
            context.stroke(path, with: .color(color.opacity(alpha * strength)),
                           style: StrokeStyle(lineWidth: width * factor, lineCap: .round, lineJoin: .round))
        }
    }

    // MARK: Játékos és körök

    private func figure(_ context: GraphicsContext, _ diver: DiveScene.Diver, _ view: StageView, _ home: Double) {
        guard let pose = diver.pose, let space = diver.space else { return }
        func at(_ joint: BeatCore.Joint) -> CGPoint? { pose[joint].map { view.point(space.figure($0), home) } }
        var bones = Path()
        for (a, b) in BeatCore.Joint.bones {
            guard let from = at(a), let to = at(b) else { continue }
            bones.move(to: from)
            bones.addLine(to: to)
        }
        glow(context, bones, diver.color, width: view.scale * 0.10)
        context.stroke(bones, with: .color(.white.opacity(0.75)),
                       style: StrokeStyle(lineWidth: view.scale * 0.03, lineCap: .round, lineJoin: .round))
        if let nose = at(.nose) {
            let r = view.scale * 0.21
            let head = Path(ellipseIn: CGRect(x: nose.x - r, y: nose.y - r * 1.1, width: r * 2, height: r * 2))
            context.fill(head, with: .color(DiverColor.deep.opacity(0.7)))
            glow(context, head, diver.color, width: view.scale * 0.05)
        }
        for (limb, point) in space.limbs(of: pose) {
            let c = view.point(point, home), r = view.scale * (limb.isFoot ? 0.10 : 0.12)
            for (factor, alpha) in [(2.0, 0.18), (1.4, 0.35), (1.0, 1.0)] {
                context.fill(Path(ellipseIn: CGRect(x: c.x - r * factor, y: c.y - r * factor,
                                                    width: r * factor * 2, height: r * factor * 2)),
                             with: .color((factor == 1 ? .white : diver.color).opacity(alpha)))
            }
        }
    }

    private func target(_ context: GraphicsContext, _ circle: Trial.Circle, _ color: Color, _ view: StageView,
                        _ home: Double, age: Double) {
        let c = view.point(circle.center, home)
        let grow = reduceMotion ? 1 : min(1, 0.6 + age * 3), r = view.scale * Trial.radius * grow
        let box = CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2)
        context.fill(Path(ellipseIn: box), with: .color(color.opacity(0.28)))
        context.stroke(Path(ellipseIn: box), with: .color(color.opacity(0.45)), lineWidth: r * 0.10)
        // A hátralévő idő a peremen fogy.
        var left = Path()
        left.addArc(center: c, radius: r, startAngle: .degrees(-90),
                    endAngle: .degrees(-90 + 360 * max(0, 1 - age / Trial.timeLimit)), clockwise: false)
        glow(context, left, color, width: r * 0.11)
        var icon = context.resolve(Image(systemName: circle.isFoot ? "shoe.fill" : "hand.raised.fill"))
        icon.shading = .color(.white)
        let scale = r * (circle.isFoot ? 1.3 : 1.0) / max(icon.size.width, icon.size.height)
        context.draw(icon, in: CGRect(x: c.x - icon.size.width * scale / 2, y: c.y - icon.size.height * scale / 2,
                                      width: icon.size.width * scale, height: icon.size.height * scale))
    }

    /// Találatnál kipukkan és szétszáll, kihagyott körnél csak elhalványul.
    private func burst(_ context: GraphicsContext, _ outcome: Trial.Outcome, _ color: Color, _ view: StageView,
                       _ home: Double, age: Double) {
        guard age >= 0, age < 0.6 else { return }
        let t = age / 0.6, c = view.point(outcome.circle.center, home), r = view.scale * Trial.radius
        guard outcome.isHit else {
            context.stroke(Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2)),
                           with: .color(color.opacity(0.3 * (1 - t))), lineWidth: 4)
            return
        }
        for i in 0..<12 {
            let angle = Double(i) / 12 * 2 * .pi, reach = r * (1 + (reduceMotion ? 0.3 : t) * 0.9), dot = r * 0.13 * (1 - t * 0.6)
            let p = CGPoint(x: c.x + cos(angle) * reach, y: c.y + sin(angle) * reach)
            context.fill(Path(ellipseIn: CGRect(x: p.x - dot, y: p.y - dot, width: dot * 2, height: dot * 2)),
                         with: .color((i % 2 == 0 ? Theme.gold : color).opacity(1 - t)))
        }
    }
}

/// A figura világa (méter) → képernyő.
struct StageView {
    let size: CGSize
    /// Ennyi méter látszik függőlegesen, és ennyi marad a padló alatt.
    private static let height = 3.6, below = 0.28

    var scale: Double { size.height / Self.height }

    func home(_ index: Int, of count: Int) -> Double {
        // Keskeny ablakban közelebb állnak, hogy a szélső körök is kiférjenek.
        count < 2 ? 0 : (index == 0 ? -1 : 1) * min(1.45, max(0.8, size.width / scale / 2 - 1.42))
    }

    func point(_ p: SIMD2<Double>, _ home: Double) -> CGPoint {
        CGPoint(x: size.width / 2 + (p.x + home) * scale, y: size.height - (p.y + Self.below) * scale)
    }
}
