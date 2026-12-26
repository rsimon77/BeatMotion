import BeatCore
import FoamCore
import MotionKit
import SwiftUI

/// Mi látszik a kamerapróba egy pillanatában. A helyek a színpad méterei.
struct FoamScene {
    struct Tool {
        var center: SIMD2<Double>
        /// Lelógó kéznél hamis: a szivacs ilyenkor elemelkedik, és nem mos.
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

/// A próba képe: a 3D-s ablak, benne szivacs és pedálok, előtte a vezetőpont és a játékos sziluettje.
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
        window.tools = scene.tools.map {
            ToolLook(kind: .sponge, blade: Blade(center: $0.center, across: [1, 0]), velocity: .zero, width: FoamTrial.sponge, isTouching: $0.isTouching)
        }
        if scene.showsPedals {
            window.pedals = [-1.0, 1].map { PedalLook(x: $0 * Pedal.offset, press: scene.pressed == $0 ? 1 : 0, glow: scene.pedal == $0 ? 1 : 0) }
        }
        if let hand = window.hand { window.viewpoint = hand.x * 0.4 }
        return window
    }

    private func draw(_ context: GraphicsContext, _ size: CGSize) {
        let view = FoamViewport(size)
        if let outline = scene.outline { FoamGameStage.figure(context, outline, view, player: 0) }
        if scene.showsPedals, let side = scene.pedal, scene.pressed != side { arrow(context, side, view) }
        if let guide = scene.guide { lead(context, guide, view) }
    }

    /// Nyíl a kért pedál fölött.
    private func arrow(_ context: GraphicsContext, _ side: Double, _ view: FoamViewport) {
        let c = view.point([side * Pedal.offset, Pedal.height]), r = view.scale * Pedal.radius
        var arrow = Path()
        arrow.move(to: CGPoint(x: c.x, y: c.y - r * 0.75))
        arrow.addLine(to: CGPoint(x: c.x - r * 0.45, y: c.y - r * 1.35))
        arrow.addLine(to: CGPoint(x: c.x + r * 0.45, y: c.y - r * 1.35))
        arrow.closeSubpath()
        context.fill(arrow, with: .color(Theme.gold))
        context.stroke(arrow, with: .color(FoamArt.ink), lineWidth: r * 0.06)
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
}
