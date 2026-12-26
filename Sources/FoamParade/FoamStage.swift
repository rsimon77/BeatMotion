import BeatCore
import FoamCore
import MotionKit
import SwiftUI

/// Mi látszik a kamerapróba egy pillanatában. A helyek a színpad méterei.
struct FoamScene {
    struct Tool {
        var center: SIMD2<Double>
        /// Lelógó kéznél hamis: a szivacs ilyenkor halvány, és nem mos.
        var isTouching: Bool
    }

    /// Ennyi ideig zöld az eltalált pedál.
    static let pressTime = 0.6

    var glass: FoamCore.Glass?
    var outline: Outline?
    /// A követendő pont és előtte az út eleje.
    var guide: SIMD2<Double>?
    var ahead: [SIMD2<Double>] = []
    var tools: [Tool] = []
    /// A kért, illetve az éppen eltalált pedál oldala: −1 a bal, 1 a jobb.
    var pedal: Double?
    var pressed: Double?
    var showsPedals = false

    init() {}

    init(_ trial: FoamTrial, outline: Outline?, pressed: Double?) {
        glass = trial.glass
        self.outline = outline
        self.pressed = pressed
        showsPedals = pressed != nil
        func show(_ limbs: [Limb]) {
            tools = limbs.compactMap { limb in trial.tools.tool(limb, of: 0).map { Tool(center: $0.blade.center, isTouching: $0.isTouching) } }
        }
        func lead(_ limb: Limb, from share: Double) {
            guide = FoamTrial.guide(limb, at: share)
            // Másfél másodpercnyi út látszik előre.
            ahead = (0...24).map { FoamTrial.guide(limb, at: share + Double($0) / 24 * 1.5 / FoamTrial.wipeTime) }
            show([limb])
        }
        switch trial.step {
        case .ready(let limb) where limb.isFoot:
            pedal = -1
            showsPedals = true
        case .ready(let limb): lead(limb, from: 0)
        case .follow(let limb, _): lead(limb, from: trial.wipeShare)
        case .pedal(_, let side):
            pedal = side
            showsPedals = true
        case .still: show([.leftHand, .rightHand])
        case .done: break
        }
    }
}

/// A próba képe: a 3D-s ablak, előtte szivacs, vezetőpont, pedálok és a játékos sziluettje.
struct FoamStage: View {
    let scene: FoamScene

    var body: some View {
        ZStack {
            GlassView(scene: window)
            Canvas { context, size in draw(context, size) }
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }

    /// A cirmos szobája; a macska a mosó kezet figyeli.
    private var window: GlassScene {
        var window = GlassScene(room: .livingRoom, hand: scene.tools.first { $0.isTouching }?.center)
        if let glass = scene.glass { window.panes = [.init(origin: glass.origin, size: glass.size, glass: glass)] }
        if let hand = window.hand { window.viewpoint = hand.x * 0.4 }
        return window
    }

    private func draw(_ context: GraphicsContext, _ size: CGSize) {
        let view = FoamViewport(size)
        // A játékos rajta áll a pedálon.
        if scene.showsPedals { for side in [-1.0, 1] { pedal(context, side, view) } }
        if let outline = scene.outline { figure(context, outline, view) }
        for tool in scene.tools { sponge(context, tool, view) }
        if let guide = scene.guide { lead(context, guide, view) }
    }

    /// Karcsú, teli sziluett; kissé áttetsző, hogy a test előtt megmosott üveg is látsszon.
    private func figure(_ context: GraphicsContext, _ outline: Outline, _ view: FoamViewport) {
        let shape = outline.solidPath(view.point)
        guard !shape.isEmpty else { return }
        let line = { (width: Double) in StrokeStyle(lineWidth: view.scale * width, lineCap: .round, lineJoin: .round) }
        var outside = context
        outside.clip(to: shape, options: .inverse)
        outside.stroke(shape, with: .color(FoamArt.ink.opacity(0.75)), style: line(0.075))
        context.fill(shape, with: .color(Color(red: 0.30, green: 0.18, blue: 0.52).opacity(0.6)))
        context.stroke(shape, with: .color(Theme.violet), style: line(0.042))
    }

    /// Lapos fellépő a járdán; a kért pedál arany, az eltalált zöld.
    private func pedal(_ context: GraphicsContext, _ side: Double, _ view: FoamViewport) {
        let c = view.point([side * Pedal.offset, Pedal.height]), r = view.scale * Pedal.radius
        let isPressed = scene.pressed == side, isAsked = scene.pedal == side
        let color = isPressed ? Color(red: 0.35, green: 0.90, blue: 0.45) : isAsked ? Theme.gold : Color(red: 0.45, green: 0.52, blue: 0.64)
        func plate(_ grow: Double, lift: Double) -> Path {
            Path(ellipseIn: CGRect(x: c.x - r * grow, y: c.y - r * 0.45 * grow - lift, width: r * 2 * grow, height: r * 0.9 * grow))
        }
        if isAsked || isPressed { context.stroke(plate(1.25, lift: 0), with: .color(color), lineWidth: r * 0.08) }
        context.fill(plate(1, lift: -r * 0.14), with: .color(FoamArt.ink))
        context.fill(plate(1, lift: isPressed ? -r * 0.08 : 0), with: .color(color))
        guard isAsked, !isPressed else { return }
        var arrow = Path()
        arrow.move(to: CGPoint(x: c.x, y: c.y - r * 0.75))
        arrow.addLine(to: CGPoint(x: c.x - r * 0.45, y: c.y - r * 1.35))
        arrow.addLine(to: CGPoint(x: c.x + r * 0.45, y: c.y - r * 1.35))
        arrow.closeSubpath()
        context.fill(arrow, with: .color(Theme.gold))
        context.stroke(arrow, with: .color(FoamArt.ink), lineWidth: r * 0.06)
    }

    /// Pontosan akkora, amekkora sávot mos.
    private func sponge(_ context: GraphicsContext, _ tool: FoamScene.Tool, _ view: FoamViewport) {
        let c = view.point(tool.center), wide = view.scale * FoamTrial.sponge, tall = wide * 0.62
        let box = CGRect(x: c.x - wide / 2, y: c.y - tall / 2, width: wide, height: tall)
        let shape = Path(roundedRect: box, cornerRadius: wide * 0.14)
        var context = context
        context.opacity = tool.isTouching ? 0.95 : 0.35
        context.fill(shape, with: .color(Color(red: 1.0, green: 0.80, blue: 0.25)))
        for (x, y, size) in [(0.2, 0.3, 0.09), (0.45, 0.62, 0.12), (0.72, 0.32, 0.08), (0.83, 0.68, 0.06), (0.22, 0.74, 0.06)] {
            let d = wide * size
            context.fill(Path(ellipseIn: CGRect(x: box.minX + box.width * x - d / 2, y: box.minY + box.height * y - d / 2, width: d, height: d)),
                         with: .color(Color(red: 0.86, green: 0.58, blue: 0.10)))
        }
        context.stroke(shape, with: .color(FoamArt.ink), lineWidth: wide * 0.035)
    }

    /// A vezetőpont a szivacs fölött is látszik; előtte halványuló pontsor mutatja az utat.
    private func lead(_ context: GraphicsContext, _ guide: SIMD2<Double>, _ view: FoamViewport) {
        func disc(_ p: SIMD2<Double>, _ radius: Double) -> Path {
            let c = view.point(p), r = view.scale * radius
            return Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2))
        }
        for (i, p) in scene.ahead.enumerated().dropFirst(3) where i % 2 == 1 {
            let fade = 1 - Double(i) / Double(scene.ahead.count)
            context.fill(disc(p, 0.026), with: .color(FoamArt.ink.opacity(fade)))
            context.fill(disc(p, 0.018), with: .color(Theme.gold.opacity(fade)))
        }
        context.fill(disc(guide, 0.085), with: .color(FoamArt.ink))
        context.fill(disc(guide, 0.07), with: .color(Theme.sun))
        context.fill(disc(guide, 0.03), with: .color(.white))
    }
}

/// A próba és a plakát közös rajzelemei.
enum FoamArt {
    static let ink = Color(red: 0.05, green: 0.09, blue: 0.22)

    private static let brick = CGSize(width: 0.075, height: 0.035)

    /// Kékesszürke téglafal.
    static func wall(_ context: GraphicsContext, _ box: CGRect) {
        context.fill(Path(box), with: .linearGradient(
            Gradient(colors: [Color(red: 0.36, green: 0.45, blue: 0.66), Color(red: 0.24, green: 0.31, blue: 0.50)]),
            startPoint: CGPoint(x: 0, y: box.minY), endPoint: CGPoint(x: 0, y: box.maxY)))
        let tall = box.height * brick.height, wide = box.height * brick.width
        var joints = Path()
        for (row, y) in stride(from: box.minY, to: box.maxY, by: tall).enumerated() {
            joints.move(to: CGPoint(x: box.minX, y: y))
            joints.addLine(to: CGPoint(x: box.maxX, y: y))
            for x in stride(from: box.minX + (row % 2 == 0 ? 0 : wide / 2), to: box.maxX, by: wide) {
                joints.move(to: CGPoint(x: x, y: y))
                joints.addLine(to: CGPoint(x: x, y: y + tall))
            }
        }
        context.stroke(joints, with: .color(.black.opacity(0.14)), lineWidth: max(1, box.height * 0.0025))
    }

    /// Fehér keret, mögötte meleg fényű szoba polccal és lámpával.
    static func window(_ context: GraphicsContext, _ box: CGRect, frame: Double) {
        context.fill(Path(roundedRect: box.insetBy(dx: -frame, dy: -frame), cornerRadius: frame * 0.5),
                     with: .color(Color(red: 0.95, green: 0.95, blue: 0.98)))
        context.fill(Path(CGRect(x: box.minX - frame * 1.6, y: box.maxY + frame, width: box.width + frame * 3.2, height: frame * 0.7)),
                     with: .color(Color(red: 0.80, green: 0.82, blue: 0.90)))
        var room = context
        room.clip(to: Path(box))
        room.fill(Path(box), with: .linearGradient(
            Gradient(colors: [Color(red: 1.0, green: 0.80, blue: 0.48), Color(red: 0.86, green: 0.46, blue: 0.32)]),
            startPoint: CGPoint(x: 0, y: box.minY), endPoint: CGPoint(x: 0, y: box.maxY)))
        let unit = min(box.width, box.height)
        let lamp = CGPoint(x: box.midX, y: box.minY + unit * 0.2)
        room.fill(Path(CGRect(x: lamp.x - unit * 0.006, y: box.minY, width: unit * 0.012, height: unit * 0.14)), with: .color(FoamArt.ink))
        room.fill(Path(ellipseIn: CGRect(x: lamp.x - unit * 0.3, y: lamp.y - unit * 0.3, width: unit * 0.6, height: unit * 0.6)),
                  with: .radialGradient(Gradient(colors: [.white.opacity(0.7), .white.opacity(0)]), center: lamp, startRadius: 0, endRadius: unit * 0.3))
        room.fill(Path(ellipseIn: CGRect(x: lamp.x - unit * 0.07, y: lamp.y - unit * 0.07, width: unit * 0.14, height: unit * 0.14)),
                  with: .color(Color(red: 1, green: 0.96, blue: 0.80)))
        for (row, y) in [0.52, 0.80].enumerated() {
            let shelf = box.minY + box.height * y
            room.fill(Path(CGRect(x: box.minX, y: shelf, width: box.width, height: unit * 0.03)), with: .color(Color(red: 0.42, green: 0.20, blue: 0.16)))
            let colors: [Color] = [Theme.turquoise, Theme.sun, Theme.gold, Theme.violet, Color(red: 0.35, green: 0.70, blue: 0.40)]
            let count = max(3, Int(box.width / (unit * 0.2)))
            for i in 0..<count {
                let tall = unit * [0.15, 0.10, 0.18, 0.12][(i + row) % 4], wide = unit * 0.1
                let x = box.minX + box.width * (Double(i) + 0.5) / Double(count)
                room.fill(Path(roundedRect: CGRect(x: x - wide / 2, y: shelf - tall, width: wide, height: tall), cornerRadius: wide * 0.25),
                          with: .color(colors[(i + row * 2) % colors.count].opacity(0.85)))
            }
        }
    }
}
