import AVFoundation
import BeatCore
import SwiftUI

package struct Placeholder: View {
    let text: String

    package init(text: String) { self.text = text }

    package var body: some View {
        ZStack {
            Rectangle().fill(Color.black)
            Text(text).font(Theme.body(24)).foregroundStyle(.gray)
        }
    }
}

/// Tükrözött kamerakép a felismert alakokkal. A bal oldali alak az első játékos színét kapja.
package struct CameraPanel: View {
    let camera: CameraController
    let colors: [Color]
    let outlines: [Outline?]?
    @Environment(\.isSnapshot) private var isSnapshot
    @Environment(\.demoFrame) private var demo

    /// - Parameter outlines: játékosonként a sziluett; ha meg van adva, a csontváz helyett ez látszik.
    package init(camera: CameraController, colors: [Color], outlines: [Outline?]? = nil) {
        self.camera = camera
        self.colors = colors
        self.outlines = outlines
    }

    package var body: some View {
        ZStack {
            if let demo {
                Color.black
                Silhouettes(outlines: demo.outlines, aspect: 16 / 9, colors: colors)
            } else if isSnapshot {
                Placeholder(text: "Kamerakép")
                let samples = Self.samplePoses(count: colors.count)
                if outlines == nil {
                    Skeletons(poses: samples, aspect: 16 / 9, colors: colors)
                } else {
                    Silhouettes(outlines: samples.map { BodyShape.outline(of: $0, build: 0.66) }, aspect: 16 / 9, colors: colors)
                }
            } else {
                Color.black
                CameraPreview(session: camera.session, isRunning: camera.status == .running)
                if let outlines {
                    Silhouettes(outlines: outlines, aspect: aspect, colors: colors)
                } else {
                    Skeletons(poses: camera.poses, aspect: aspect, colors: colors)
                }
            }
        }
        .aspectRatio(isSnapshot ? 16 / 9 : aspect, contentMode: .fit)
        .clipShape(RoundedRectangle(cornerRadius: 20))
        .accessibilityElement()
        .accessibilityLabel("Kamerakép a felismert alakokkal")
    }

    private var aspect: Double {
        guard camera.status == .running,
              let input = camera.session.inputs.first as? AVCaptureDeviceInput else { return 16 / 9 }
        let size = CMVideoFormatDescriptionGetDimensions(input.device.activeFormat.formatDescription)
        return size.height > 0 ? Double(size.width) / Double(size.height) : 16 / 9
    }

    private static func samplePoses(count: Int) -> [BodyPose] {
        (0..<count).map { index in
            let x = count == 1 ? 0.89 : index == 0 ? 0.55 : 1.22
            let shape: [BeatCore.Joint: (Double, Double)] = [
                .nose: (0, 0.74), .neck: (0, 0.67), .root: (0, 0.43),
                .leftShoulder: (-0.08, 0.66), .leftElbow: (-0.14, 0.55), .leftWrist: (-0.16, 0.44),
                .rightShoulder: (0.08, 0.66), .rightElbow: (0.17, 0.72), .rightWrist: (0.2, 0.86),
                .leftHip: (-0.05, 0.43), .leftKnee: (-0.07, 0.26), .leftAnkle: (-0.08, 0.09),
                .rightHip: (0.05, 0.43), .rightKnee: (0.07, 0.26), .rightAnkle: (0.08, 0.09),
            ]
            return BodyPose(time: 0, points: shape.mapValues { [x + $0.0, $0.1] })
        }
    }
}

private struct Silhouettes: View {
    let outlines: [Outline?]
    let aspect: Double
    let colors: [Color]

    var body: some View {
        Canvas { context, size in
            for (outline, color) in zip(outlines, colors) {
                var shape = Path()
                for loop in outline?.loops ?? [] where loop.count > 2 {
                    shape.addLines(loop.map { CGPoint(x: $0.x / aspect * size.width, y: (1 - $0.y) * size.height) })
                    shape.closeSubpath()
                }
                context.fill(shape, with: .color(color.opacity(0.45)), style: FillStyle(eoFill: true))
                context.stroke(shape, with: .color(color), style: StrokeStyle(lineWidth: max(2, size.width / 200), lineJoin: .round))
            }
        }
    }
}

private struct Skeletons: View {
    let poses: [BodyPose]
    let aspect: Double
    let colors: [Color]

    var body: some View {
        Canvas { context, size in
            // Csak a legnagyobb (legközelebbi) alakok, balról jobbra.
            let shown = poses.filter { $0.center != nil }
                .sorted { height($0) > height($1) }.prefix(colors.count)
                .sorted { $0.center!.x < $1.center!.x }
            for (pose, color) in zip(shown, colors) {
                func point(_ p: SIMD2<Double>) -> CGPoint {
                    CGPoint(x: p.x / aspect * size.width, y: (1 - p.y) * size.height)
                }
                var path = Path()
                for (a, b) in BeatCore.Joint.bones {
                    guard let from = pose[a], let to = pose[b] else { continue }
                    path.move(to: point(from))
                    path.addLine(to: point(to))
                }
                context.stroke(path, with: .color(color),
                               style: StrokeStyle(lineWidth: max(3, size.width / 140), lineCap: .round))
                if let nose = pose[.nose] {
                    let r = size.width / 45, c = point(nose)
                    context.fill(Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2)),
                                 with: .color(color))
                }
            }
        }
    }

    private func height(_ pose: BodyPose) -> Double {
        let ys = pose.points.values.map(\.y)
        return (ys.max() ?? 0) - (ys.min() ?? 0)
    }
}

private struct CameraPreview: NSViewRepresentable {
    let session: AVCaptureSession
    /// A tükrözés csak bemenettel rendelkező munkamenetnél állítható, ezért figyeljük.
    let isRunning: Bool

    final class Host: NSView {
        let preview = AVCaptureVideoPreviewLayer()

        override init(frame: NSRect) {
            super.init(frame: frame)
            preview.videoGravity = .resizeAspect
            layer = preview
            wantsLayer = true
        }

        required init?(coder: NSCoder) { fatalError() }
    }

    func makeNSView(context: Context) -> Host {
        let host = Host(frame: .zero)
        host.preview.session = session
        return host
    }

    func updateNSView(_ host: Host, context: Context) {
        guard isRunning, let connection = host.preview.connection, connection.isVideoMirroringSupported else { return }
        connection.automaticallyAdjustsVideoMirroring = false
        connection.isVideoMirrored = true
    }
}
