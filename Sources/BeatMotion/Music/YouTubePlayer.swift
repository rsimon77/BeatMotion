import BeatCore
import Observation
import WebKit

/// A hivatalos YouTube IFrame lejátszó. A nézetének mindig látszania kell.
@MainActor @Observable
final class YouTubePlayer: NSObject, MusicPlayer {
    private(set) var status = PlayerStatus.loading
    @ObservationIgnored private(set) var clock = SongClock()
    private(set) var duration = 0.0
    private(set) var title: String?
    @ObservationIgnored let webView: WKWebView
    @ObservationIgnored private var timeout: Task<Void, Never>?

    init(videoID: String) {
        let config = WKWebViewConfiguration()
        config.mediaTypesRequiringUserActionForPlayback = []
        config.websiteDataStore = .nonPersistent()
        webView = WKWebView(frame: .init(x: 0, y: 0, width: 640, height: 360), configuration: config)
        super.init()
        webView.configuration.userContentController.add(WeakHandler(self), name: "beat")
        webView.navigationDelegate = self
        // A YouTube az alkalmazást azonosító Referer nélkül nem engedi a beágyazást (153-as hiba).
        let origin = "https://\(Bundle.main.bundleIdentifier ?? "hu.beatmotion.app")".lowercased()
        webView.loadHTMLString(Self.page(videoID: videoID, origin: origin), baseURL: URL(string: origin))
        timeout = Task { [weak self] in
            try? await Task.sleep(for: .seconds(20))
            guard !Task.isCancelled, let self, status == .loading else { return }
            status = .failed("A YouTube nem válaszol. Nézd meg, van-e internet, és próbáld újra.")
        }
    }

    func play() { run("player.playVideo()") }
    func pause() { run("player.pauseVideo()") }
    /// 0…100
    func setVolume(_ volume: Int) { run("player.setVolume(\(volume))") }
    func seek(to time: Double) {
        clock.add(host: Self.hostNow, song: time, playing: false)
        run("player.seekTo(\(time), true)")
    }

    func close() {
        timeout?.cancel()
        webView.configuration.userContentController.removeAllScriptMessageHandlers()
        webView.loadHTMLString("", baseURL: nil)
    }

    private func run(_ js: String) { webView.evaluateJavaScript(js + ";null") { _, _ in } }

    fileprivate func receive(_ body: [String: Any]) {
        switch body["type"] as? String {
        case "ready":
            timeout?.cancel()
            duration = body["duration"] as? Double ?? 0
            title = (body["title"] as? String).flatMap { $0.isEmpty ? nil : $0 }
            if status == .loading { status = .ready }
        case "tick":
            guard let time = body["time"] as? Double, let state = body["state"] as? Int else { return }
            clock.add(host: Self.hostNow, song: time, playing: state == 1)
            if let d = body["duration"] as? Double, d > 0 { duration = d }
            if let t = body["title"] as? String, !t.isEmpty { title = t }
            if case .failed = status { return }
            let new: PlayerStatus = switch state {
            case 0: .ended
            case 1: .playing
            case 2: .paused
            default: status
            }
            if new != status { status = new }
        case "error":
            timeout?.cancel()
            status = .failed(Self.message(for: body["code"] as? Int ?? 0))
        default: break
        }
    }

    private static func message(for code: Int) -> String {
        switch code {
        case 100: "Ez a videó nem elérhető. Lehet, hogy törölték vagy privát. Próbálj másikat."
        case 101, 150: "Ennek a videónak a feltöltője nem engedi, hogy más alkalmazásban lejátsszák. Próbáld a szám egy másik videóját."
        default: "A YouTube nem tudta elindítani ezt a videót (\(code)). Próbálj másikat."
        }
    }

    private static func page(videoID: String, origin: String) -> String {
        """
        <!doctype html><html><head><meta name="referrer" content="strict-origin-when-cross-origin">
        <style>html,body,#p{margin:0;width:100%;height:100%;background:#000;overflow:hidden;border:0}</style></head>
        <body><div id="p"></div><script>
        const send = m => window.webkit.messageHandlers.beat.postMessage(m);
        let player;
        function onYouTubeIframeAPIReady() {
          player = new YT.Player('p', { width:'100%', height:'100%', videoId:'\(videoID)',
            playerVars:{ playsinline:1, rel:0, origin:'\(origin)' },
            events:{
              onReady: () => {
                send({type:'ready', duration:player.getDuration(), title:(player.getVideoData()||{}).title||''});
                setInterval(() => send({type:'tick', time:player.getCurrentTime()||0, state:player.getPlayerState(),
                  duration:player.getDuration()||0, title:(player.getVideoData()||{}).title||''}), 100);
              },
              onError: e => send({type:'error', code:e.data})
            }});
        }
        </script><script src="https://www.youtube.com/iframe_api" onerror="send({type:'error',code:-1})"></script></body></html>
        """
    }
}

extension YouTubePlayer: WKNavigationDelegate {
    /// A panelben csak a lejátszó maradhat; a videóból nyíló linkek nem vihetik el a játékot.
    func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction) async -> WKNavigationActionPolicy {
        action.targetFrame?.isMainFrame == true && action.navigationType == .linkActivated ? .cancel : .allow
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        status = .failed("A YouTube-lejátszó leállt. Indítsd újra a számot.")
    }
}

/// A WKUserContentController erősen tartja a kezelőt, ezért kell a gyenge közvetítő.
private final class WeakHandler: NSObject, WKScriptMessageHandler {
    weak var owner: YouTubePlayer?
    init(_ owner: YouTubePlayer) { self.owner = owner }
    func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
        if message.frameInfo.isMainFrame, let body = message.body as? [String: Any] { owner?.receive(body) }
    }
}
