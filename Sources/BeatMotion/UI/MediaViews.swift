import AVFoundation
import AVKit
import BeatCore
import SwiftUI
import WebKit

/// A zene videója 16:9-ben. A YouTube-lejátszót soha ne takarja el semmi.
struct MusicVideo: View {
    let player: (any MusicPlayer)?
    @Environment(\.isSnapshot) private var isSnapshot

    var body: some View {
        Group {
            if isSnapshot {
                Placeholder(text: "YouTube-videó")
            } else if let youtube = player as? YouTubePlayer {
                WebViewHost(webView: youtube.webView).id(ObjectIdentifier(youtube))
            } else if let local = player as? LocalPlayer {
                PlayerViewHost(player: local.player)
            }
        }
        .aspectRatio(16 / 9, contentMode: .fit)
        .background(.black)
        .accessibilityLabel("A zene videója")
    }

    /// Van-e mit mutatni; helyi hangfájlnál nincs videó.
    static func hasVideo(_ player: (any MusicPlayer)?) -> Bool {
        player is YouTubePlayer || (player as? LocalPlayer)?.hasVideo == true
    }

    /// A jobb oldali oszlop szélessége; a videó benne legalább 480×270.
    static func columnWidth(in total: CGFloat) -> CGFloat { max(512, total * 0.33) }
}

private struct Placeholder: View {
    let text: String

    var body: some View {
        ZStack {
            Rectangle().fill(Color.black)
            Text(text).font(Theme.body(24)).foregroundStyle(.gray)
        }
    }
}

/// Ugyanaz a `WKWebView` példány vándorol az előkészítés és a játék között.
private struct WebViewHost: NSViewRepresentable {
    let webView: WKWebView

    final class Container: NSView {
        var webView: WKWebView?

        func adopt() {
            guard window != nil, let webView, webView.superview !== self else { return }
            webView.frame = bounds
            webView.autoresizingMask = [.width, .height]
            addSubview(webView)
        }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            adopt()
        }
    }

    func makeNSView(context: Context) -> Container {
        let view = Container()
        view.webView = webView
        return view
    }

    func updateNSView(_ view: Container, context: Context) { view.adopt() }
}

private struct PlayerViewHost: NSViewRepresentable {
    let player: AVPlayer

    func makeNSView(context: Context) -> AVPlayerView {
        let view = AVPlayerView()
        view.controlsStyle = .none
        view.player = player
        return view
    }

    func updateNSView(_ view: AVPlayerView, context: Context) { view.player = player }
}

/// Tükrözött kamerakép a felismert alakokkal. A bal oldali alak az első játékos színét kapja.
struct CameraPanel: View {
    let camera: CameraController
    let colors: [Color]
    @Environment(\.isSnapshot) private var isSnapshot

    var body: some View {
        ZStack {
            if isSnapshot {
                Placeholder(text: "Kamerakép")
                Skeletons(poses: Self.samplePoses(count: colors.count), aspect: 16 / 9, colors: colors)
            } else {
                Color.black
                CameraPreview(session: camera.session, isRunning: camera.status == .running)
                Skeletons(poses: camera.poses, aspect: aspect, colors: colors)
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
