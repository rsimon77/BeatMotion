import AppKit
import MetalKit
import MotionKit
import SolidKit
import SwiftUI

/// Az élő ablak: szoba, üveg és homlokzat. A `scene` minden képkockánál lefut.
struct GlassView: View {
    let scene: GlassScene
    /// Pillanatképen ennyi az idő.
    var still = 14.2
    @Environment(\.isSnapshot) private var isSnapshot
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Group {
            if isSnapshot {
                GeometryReader { geometry in
                    let size = geometry.size
                    if size.width >= 8, size.height >= 8,
                       let shot = GlassRenderer.image(scene, GlassWatcher.still(scene, time: still), width: Int(size.width), height: Int(size.height)) {
                        Image(decorative: shot.image, scale: 1).resizable()
                    }
                }
            } else if let pipeline = GlassPipeline.shared {
                MetalGlass(pipeline: pipeline, scene: scene, calm: reduceMotion)
            } else {
                LinearGradient(colors: [Color(red: 0.36, green: 0.45, blue: 0.66), Color(red: 0.20, green: 0.24, blue: 0.40)], startPoint: .top, endPoint: .bottom)
            }
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }
}

/// A szoba lakóinak figyelme: legfeljebb 1,5 m/s-mal követi a kezet, és lassan lankad.
struct GlassWatcher {
    private var focus: V3 = [0, 1.3, 0]
    private var attention: Float = 0, party: Float = 0

    mutating func follow(_ scene: GlassScene, time: Double, delta: Double, calm: Bool) -> RoomMoment {
        let d = Float(delta)
        if let hand = scene.hand.map(scene.inward) {
            let way = V3(Float(hand.x), Float(hand.y), 0) - focus, far = length(way)
            if far > 1e-4 { focus += way / far * min(far, 1.5 * d) }
        }
        attention += ((scene.hand == nil ? 0 : 1) - attention) * min(1, d * 2)
        party += (Float(scene.party) - party) * min(1, d * 3)
        return RoomMoment(time: time, focus: focus, attention: attention, party: party, isCalm: calm)
    }

    static func still(_ scene: GlassScene, time: Double) -> RoomMoment {
        RoomMoment(time: time, focus: scene.hand.map(scene.inward).map { [Float($0.x), Float($0.y), 0] } ?? [0, 1.3, 0], attention: scene.hand == nil ? 0 : 1, party: Float(scene.party))
    }
}

private struct MetalGlass: NSViewRepresentable {
    let pipeline: GlassPipeline
    let scene: GlassScene
    let calm: Bool

    func makeCoordinator() -> Coordinator { Coordinator(GlassRenderer(pipeline: pipeline), scene) }

    func makeNSView(context: Context) -> MTKView {
        let view = MTKView(frame: .zero, device: pipeline.device)
        view.colorPixelFormat = GlassPipeline.output
        view.isPaused = true
        view.enableSetNeedsDisplay = false
        view.autoResizeDrawable = false
        view.delegate = context.coordinator
        context.coordinator.follow(view)
        return view
    }

    func updateNSView(_ view: MTKView, context: Context) {
        context.coordinator.scene = scene
        context.coordinator.calm = calm
    }

    static func dismantleNSView(_ view: MTKView, coordinator: Coordinator) {
        coordinator.stop()
        view.delegate = nil
    }

    @MainActor
    final class Coordinator: NSObject, MTKViewDelegate {
        private static let epoch = CACurrentMediaTime()
        private let renderer: GlassRenderer?
        var scene: GlassScene
        var calm = false
        private var watcher = GlassWatcher()
        private var quality = RenderQuality()
        private var lastFrame: CFTimeInterval?
        private var link: CADisplayLink?
        private weak var view: MTKView?

        init(_ renderer: GlassRenderer?, _ scene: GlassScene) {
            self.renderer = renderer
            self.scene = scene
        }

        func follow(_ view: MTKView) {
            self.view = view
            let link = view.displayLink(target: self, selector: #selector(tick))
            link.preferredFrameRateRange = CAFrameRateRange(minimum: 60, maximum: 60, preferred: 60)
            link.add(to: .main, forMode: .common)
            self.link = link
        }

        func stop() { link?.invalidate(); link = nil }

        @objc private func tick() { view?.draw() }

        func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {}

        func draw(in view: MTKView) {
            guard let renderer else { return }
            let shown = link?.targetTimestamp ?? CACurrentMediaTime(), delta = min(0.1, max(0, shown - (lastFrame ?? shown)))
            lastFrame = shown
            let pixels = view.convertToBacking(view.bounds).size
            guard pixels.width >= 1, pixels.height >= 1 else { return }
            let cap = min(1, 1920 / pixels.width, 1080 / pixels.height) * quality.scale
            let size = CGSize(width: max(8, (pixels.width * cap).rounded()), height: max(8, (pixels.height * cap).rounded()))
            if view.drawableSize != size { view.drawableSize = size }
            let moment = watcher.follow(scene, time: shown - Self.epoch, delta: delta, calm: calm)
            guard let drawable = view.currentDrawable, let command = renderer.encode(scene, moment, into: drawable.texture) else { return }
            command.present(drawable)
            command.commit()
            quality.record(delta: delta, thermal: ProcessInfo.processInfo.thermalState)
        }
    }
}
