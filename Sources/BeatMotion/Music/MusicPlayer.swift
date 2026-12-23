import AVFoundation
import BeatCore
import Observation
import QuartzCore

enum PlayerStatus: Equatable {
    case loading, ready, playing, paused, ended
    case failed(String)
}

@MainActor
protocol MusicPlayer: AnyObject {
    var status: PlayerStatus { get }
    var clock: SongClock { get }
    var duration: Double { get }
    var title: String? { get }
    func play()
    func pause()
    func seek(to time: Double)
    /// Lejátszás leállítása és az erőforrások elengedése.
    func close()
}

extension MusicPlayer {
    /// Ugyanaz az időalap, mint a kameraképek és a hangcsomagok időbélyegénél.
    static var hostNow: Double { CACurrentMediaTime() }
    var songTime: Double? { clock.time(atHost: Self.hostNow) }
}

@MainActor @Observable
final class LocalPlayer: MusicPlayer {
    private(set) var status = PlayerStatus.loading
    @ObservationIgnored private(set) var clock = SongClock()
    private(set) var duration = 0.0
    private(set) var title: String?
    private(set) var hasVideo = false
    @ObservationIgnored let player: AVPlayer
    @ObservationIgnored private var timer: Timer?

    init(url: URL) {
        title = url.deletingPathExtension().lastPathComponent
        let asset = AVURLAsset(url: url, options: [AVURLAssetPreferPreciseDurationAndTimingKey: true])
        player = AVPlayer(playerItem: AVPlayerItem(asset: asset))
        player.actionAtItemEnd = .pause
        Task {
            do {
                duration = try await asset.load(.duration).seconds
                hasVideo = try await !asset.loadTracks(withMediaType: .video).isEmpty
                guard try await !asset.loadTracks(withMediaType: .audio).isEmpty else {
                    status = .failed("Ebben a fájlban nincs hang. Válassz másik zenét.")
                    return
                }
                if status == .loading { status = .ready }
            } catch {
                status = .failed("Ezt a fájlt nem lehet lejátszani. MP3, WAV, FLAC, M4A vagy MP4 fájlt válassz.")
            }
        }
        timer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.poll() }
        }
    }

    private func poll() {
        guard status == .playing || status == .paused else { return }
        let now = player.currentTime().seconds
        clock.add(host: Self.hostNow, song: now, playing: player.timeControlStatus == .playing)
        if status == .playing, duration > 0, now >= duration - 0.1 { status = .ended }
    }

    func play() { player.play(); status = .playing }
    func pause() { player.pause(); status = .paused }

    func seek(to time: Double) {
        clock.add(host: Self.hostNow, song: time, playing: false)
        player.seek(to: CMTime(seconds: time, preferredTimescale: 600), toleranceBefore: .zero, toleranceAfter: .zero)
    }

    func close() {
        player.pause()
        timer?.invalidate()
        timer = nil
    }
}
