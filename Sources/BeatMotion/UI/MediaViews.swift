import AVFoundation
import AVKit
import BeatCore
import MotionKit
import SwiftUI
import WebKit

/// A zene videója 16:9-ben, vagy kikapcsolva négyzetben. A YouTube-lejátszót soha ne takarja el semmi.
struct MusicVideo: View {
    let player: (any MusicPlayer)?
    var isSquare = false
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
        .aspectRatio(isSquare ? 1 : 16.0 / 9, contentMode: .fit)
        .background(.black)
        .accessibilityLabel("A zene videója")
    }

    /// Van-e mit mutatni; helyi hangfájlnál nincs videó.
    static func hasVideo(_ player: (any MusicPlayer)?) -> Bool {
        player is YouTubePlayer || (player as? LocalPlayer)?.hasVideo == true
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
