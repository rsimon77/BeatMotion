import AppKit
import MetalKit
import MotionKit
import simd
import SolidKit
import SwiftUI

/// Az élő helyszín a játékosok mögött.
struct LandView: View {
    let place: FruitPlace
    /// 0…2, a játék hullámaival nő.
    var mood = 0.0
    /// Az állatok ezt nézik: a repülő gyümölcsök közepe.
    var focus: SIMD2<Double>?
    let players: Int
    /// Álló- és demóképnél ez a pillanat látszik.
    var still: Double?
    var calm = false

    var body: some View {
        if let still {
            GeometryReader { geometry in
                let size = geometry.size
                if size.width >= 8, size.height >= 8,
                   let shot = LandRenderer.image(place, moment(still), players: players, width: Int(size.width), height: Int(size.height)) {
                    Image(decorative: shot.image, scale: 1).resizable()
                }
            }
        } else if let pipeline = LandPipeline.shared {
            MetalLand(pipeline: pipeline, view: self)
        } else {
            LinearGradient(colors: [Color(red: 0.35, green: 0.45, blue: 0.75), Color(red: 0.85, green: 0.60, blue: 0.45)], startPoint: .top, endPoint: .bottom)
        }
    }

    private func moment(_ time: Double) -> LandMoment {
        LandMoment(time: time, mood: Float(mood / 2), focus: focus.map { [Float($0.x), Float($0.y), 0] } ?? [0, 1.6, 0], attention: focus == nil ? 0 : 1, isCalm: calm)
    }
}

/// Az állatok figyelme: legfeljebb 3 m/s-mal követi a gyümölcsöket, és lassan lankad.
struct LandWatcher {
    private var focus: V3 = [0, 1.6, 0], attention: Float = 0

    mutating func follow(_ target: SIMD2<Double>?, time: Double, delta: Double, mood: Double, calm: Bool) -> LandMoment {
        let d = Float(delta)
        if let target {
            let way = V3(Float(target.x), Float(target.y), 0) - focus, far = length(way)
            if far > 1e-4 { focus += way / far * min(far, 3 * d) }
        }
        attention += ((target == nil ? 0 : 1) - attention) * min(1, d * 1.5)
        return LandMoment(time: time, mood: Float(mood / 2), focus: focus, attention: attention, isCalm: calm)
    }
}

private struct MetalLand: NSViewRepresentable {
    let pipeline: LandPipeline
    let view: LandView

    func makeCoordinator() -> Coordinator { Coordinator(LandRenderer(pipeline: pipeline), view) }

    func makeNSView(context: Context) -> MTKView {
        let view = MTKView(frame: .zero, device: pipeline.device)
        view.colorPixelFormat = LandPipeline.output
        view.isPaused = true
        view.enableSetNeedsDisplay = false
        view.autoResizeDrawable = false
        view.delegate = context.coordinator
        context.coordinator.follow(view)
        return view
    }

    func updateNSView(_ view: MTKView, context: Context) { context.coordinator.shown = self.view }

    static func dismantleNSView(_ view: MTKView, coordinator: Coordinator) {
        coordinator.stop()
        view.delegate = nil
    }

    @MainActor
    final class Coordinator: NSObject, MTKViewDelegate {
        private static let epoch = CACurrentMediaTime()
        private let renderer: LandRenderer?
        var shown: LandView
        private var watcher = LandWatcher()
        private var quality = RenderQuality()
        private var lastFrame: CFTimeInterval?
        private var link: CADisplayLink?
        private weak var view: MTKView?

        init(_ renderer: LandRenderer?, _ shown: LandView) {
            self.renderer = renderer
            self.shown = shown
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
            let now = link?.targetTimestamp ?? CACurrentMediaTime(), delta = min(0.1, max(0, now - (lastFrame ?? now)))
            lastFrame = now
            let pixels = view.convertToBacking(view.bounds).size
            guard pixels.width >= 1, pixels.height >= 1 else { return }
            let cap = min(1, 1920 / pixels.width, 1080 / pixels.height) * quality.scale
            let size = CGSize(width: max(8, (pixels.width * cap).rounded()), height: max(8, (pixels.height * cap).rounded()))
            if view.drawableSize != size { view.drawableSize = size }
            let moment = watcher.follow(shown.focus, time: now - Self.epoch, delta: delta, mood: shown.mood, calm: shown.calm)
            guard let drawable = view.currentDrawable,
                  let command = renderer.encode(shown.place, moment, players: shown.players, into: drawable.texture) else { return }
            command.present(drawable)
            command.commit()
            quality.record(delta: delta, thermal: ProcessInfo.processInfo.thermalState)
        }
    }
}

/// Kis állókép a helyszínről a választókártyákhoz; egyszer készül el.
struct LandThumbnail: View {
    let place: FruitPlace
    /// A kép oldalaránya és mérete képpontban.
    var width = 640, height = 300
    @Environment(\.isSnapshot) private var isSnapshot
    @State private var image: CGImage?
    @MainActor private static var made: [String: CGImage] = [:]

    private var key: String { "\(place.rawValue)-\(width)-\(height)" }

    var body: some View {
        ZStack {
            Color(red: 0.55, green: 0.55, blue: 0.70)
            if let image = image ?? Self.made[key] ?? (isSnapshot ? make() : nil) {
                Image(decorative: image, scale: 1).resizable().aspectRatio(contentMode: .fill)
            }
        }
        .task {
            guard image == nil, !isSnapshot else { return }
            await LandPipeline.shared?.prepare(place)
            image = make()
        }
    }

    private func make() -> CGImage? {
        if let ready = Self.made[key] { return ready }
        let image = LandRenderer.image(place, LandMoment(time: 14, isCalm: true), players: 1, width: width, height: height)?.image
        Self.made[key] = image
        return image
    }
}
