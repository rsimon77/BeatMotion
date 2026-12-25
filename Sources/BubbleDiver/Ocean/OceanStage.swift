import AppKit
import MetalKit
import MotionKit
import SwiftUI

/// Az élő tenger alatti világ. Képernyőváltáskor is ugyanott folytatódik.
package struct OceanStage: View {
    private let light: Double
    private let visitor: OceanVisitor?
    @Environment(\.isSnapshot) private var isSnapshot
    @Environment(\.demoFrame) private var demo
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// - Parameters:
    ///   - light: 1 a teljes fényerő.
    ///   - visitor: az üvegnek úszó nagy állat. Pillanatképen a „most” a 0 időpont.
    package init(light: Double = 1, visitor: OceanVisitor? = nil) {
        self.light = light
        self.visitor = visitor
    }

    /// Az árnyalók és az állatok előre elkészülnek, hogy az első kép ne akadjon meg.
    @MainActor package static func prepare() { _ = OceanPipeline.shared }

    package var body: some View {
        Group {
            if isSnapshot {
                GeometryReader { geometry in
                    if geometry.size.width >= 8, geometry.size.height >= 8,
                       let shot = OceanRenderer.image(time: 37 + (demo?.time ?? 0), width: Int(geometry.size.width), height: Int(geometry.size.height), light: Float(light),
                                                      visitor: visitor, tau: -(visitor?.hitsAt ?? 0)) {
                        Image(decorative: shot.image, scale: 1).resizable()
                    }
                }
            } else if let pipeline = OceanPipeline.shared {
                MetalOcean(pipeline: pipeline, light: Float(light), pace: reduceMotion ? 0.35 : 1, visitor: visitor, calm: reduceMotion)
            } else {
                LinearGradient(colors: [DiverColor.water, DiverColor.deep], startPoint: .top, endPoint: .bottom)
            }
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }
}

private struct MetalOcean: NSViewRepresentable {
    var pipeline: OceanPipeline
    var light: Float
    var pace: Double
    var visitor: OceanVisitor?
    var calm: Bool

    func makeCoordinator() -> Coordinator { Coordinator(OceanRenderer(pipeline: pipeline), light, pace) }

    func makeNSView(context: Context) -> MTKView {
        let view = MTKView(frame: .zero, device: pipeline.device)
        view.colorPixelFormat = OceanPipeline.output
        view.isPaused = true
        view.enableSetNeedsDisplay = false
        view.autoResizeDrawable = false
        view.delegate = context.coordinator
        context.coordinator.visitor = visitor
        context.coordinator.calm = calm
        context.coordinator.follow(view)
        return view
    }

    func updateNSView(_ view: MTKView, context: Context) {
        context.coordinator.light = light
        context.coordinator.visitor = visitor
        context.coordinator.calm = calm
    }

    static func dismantleNSView(_ view: MTKView, coordinator: Coordinator) {
        coordinator.stop()
        view.delegate = nil
    }

    @MainActor
    final class Coordinator: NSObject, MTKViewDelegate {
        /// Közös kezdőpont; a delfinek nem sokkal az első kép után úsznak be.
        private static let epoch = CACurrentMediaTime() - 28
        private let renderer: OceanRenderer?
        private let pace: Double
        var light: Float
        var visitor: OceanVisitor?
        var calm = false
        private var shownLight: Float
        private var quality = RenderQuality()
        private var lastFrame: CFTimeInterval?
        private var link: CADisplayLink?
        private weak var view: MTKView?

        init(_ renderer: OceanRenderer?, _ light: Float, _ pace: Double) {
            self.renderer = renderer
            self.light = light
            self.pace = pace
            shownLight = light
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
            let shown = link?.targetTimestamp ?? CACurrentMediaTime()
            let delta = min(0.1, max(0, shown - (lastFrame ?? shown)))
            lastFrame = shown
            let pixels = view.convertToBacking(view.bounds).size
            guard pixels.width >= 1, pixels.height >= 1 else { return }
            let cap = min(1, 1920 / pixels.width, 1080 / pixels.height) * quality.scale
            let size = CGSize(width: max(8, (pixels.width * cap).rounded()), height: max(8, (pixels.height * cap).rounded()))
            if view.drawableSize != size { view.drawableSize = size }
            shownLight += (light - shownLight) * Float(min(1, delta * 2))

            guard let drawable = view.currentDrawable else { return }
            // A vendég a valódi órát követi, a lassított tengertől függetlenül.
            let tau = shown - (visitor?.hitsAt ?? 0)
            guard let command = renderer.encode(time: (shown - Self.epoch) * pace, light: shownLight, visitor: visitor, tau: tau, calm: calm,
                                                into: drawable.texture) else { return }
            command.present(drawable)
            command.commit()
            quality.record(delta: delta, thermal: ProcessInfo.processInfo.thermalState)
        }
    }
}
