import MetalKit
import SwiftUI

/// A 3D pálya nézete. A `scene` minden képkockánál lefut a fő szálon.
struct NeonView: View {
    var scene: @MainActor () -> SceneState

    var body: some View {
        if let pipeline = NeonPipeline.shared {
            MetalHighway(pipeline: pipeline, scene: scene)
        } else {
            Theme.night
        }
    }
}

private struct MetalHighway: NSViewRepresentable {
    var pipeline: NeonPipeline
    var scene: @MainActor () -> SceneState

    func makeCoordinator() -> Coordinator { Coordinator(renderer: NeonRenderer(pipeline: pipeline), scene: scene) }

    func makeNSView(context: Context) -> MTKView {
        let view = MTKView(frame: .zero, device: pipeline.device)
        view.colorPixelFormat = NeonPipeline.pixelFormat
        view.clearColor = MTLClearColor(red: 0.082, green: 0.039, blue: 0.2, alpha: 1)
        view.preferredFramesPerSecond = 60
        view.autoResizeDrawable = false
        view.delegate = context.coordinator
        return view
    }

    func updateNSView(_ view: MTKView, context: Context) { context.coordinator.scene = scene }

    static func dismantleNSView(_ view: MTKView, coordinator: Coordinator) {
        view.isPaused = true
        view.delegate = nil
    }

    @MainActor
    final class Coordinator: NSObject, MTKViewDelegate {
        let renderer: NeonRenderer?
        var scene: @MainActor () -> SceneState
        private var quality = RenderQuality()
        private var lastFrame: CFTimeInterval?

        init(renderer: NeonRenderer?, scene: @escaping @MainActor () -> SceneState) {
            self.renderer = renderer
            self.scene = scene
        }

        func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {}

        func draw(in view: MTKView) {
            guard let renderer else { return }
            let start = CACurrentMediaTime()
            let delta = min(0.1, start - (lastFrame ?? start))
            lastFrame = start

            let pixels = view.convertToBacking(view.bounds).size
            guard pixels.width >= 1, pixels.height >= 1 else { return }
            // legfeljebb 1920×1080 képpontnyi, azon belül a minőség szerint
            let cap = min(1, 1920 / pixels.width, 1080 / pixels.height) * quality.scale
            let size = CGSize(width: max(1, (pixels.width * cap).rounded()), height: max(1, (pixels.height * cap).rounded()))
            if view.drawableSize != size { view.drawableSize = size }

            let state = scene()
            let prepared = CACurrentMediaTime()
            guard let drawable = view.currentDrawable, let pass = view.currentRenderPassDescriptor else { return }
            // a rajzolható felületre várás nem számít CPU-időnek
            let encodeStart = CACurrentMediaTime()
            guard let command = renderer.encode(state, into: pass, width: drawable.texture.width,
                                                height: drawable.texture.height, delta: delta) else { return }
            command.present(drawable)
            command.commit()
            let cpu = (prepared - start) + (CACurrentMediaTime() - encodeStart)
            quality.record(frameTime: cpu + renderer.gpuTime.withLock { $0 }, delta: delta,
                           thermal: ProcessInfo.processInfo.thermalState)
        }
    }
}

/// Felbontásszabályozó: tartós túlterhelésnél vagy melegedésnél visszavesz, lassan adja vissza.
struct RenderQuality {
    private(set) var scale: CGFloat = 1
    static let budget = 0.014
    private var total = 0.0, frames = 0, window = 0.0, calm = 0.0

    mutating func record(frameTime: Double, delta: Double, thermal: ProcessInfo.ThermalState) {
        total += frameTime
        frames += 1
        window += delta
        guard window >= 1 else { return }
        let average = total / Double(frames)
        let hot = thermal == .serious || thermal == .critical
        if hot || average > Self.budget {
            scale = max(0.5, scale - 0.125)
            calm = 0
        } else if average < Self.budget * 0.6 {
            calm += window
            if calm >= 8 {
                scale = min(1, scale + 0.125)
                calm = 0
            }
        } else {
            calm = 0
        }
        total = 0
        frames = 0
        window = 0
    }
}
