import AVFoundation
import MotionKit

/// A merülés zenéje és hangjelzései. Induláskor mindent párhuzamosan, a háttérben állít elő; lemezre semmi nem kerül.
@MainActor
final class DiveSound {
    private static let musicVolume: Float = 0.35, effectVolume: Float = 0.7
    private static let crossfade = 0.8, stopFade = 0.2

    private enum Item: Sendable { case music(DiveMusic.Track), cue(DiveCue) }

    private var music: [DiveMusic.Track: AVAudioPlayer] = [:]
    /// Jelzésenként néhány lejátszó, hogy a gyors ismétlések egymásra szólhassanak.
    private var cues: [DiveCue: [AVAudioPlayer]] = [:]
    private var wanted: DiveMusic.Track?
    /// Minden új lejátszás vagy leállítás növeli; az elavult halkítás ebből tudja, hogy nem kell megállnia semminek.
    private var generation = 0

    init() {
        Task { [weak self] in
            await withTaskGroup(of: (Item, Data).self) { group in
                for cue in DiveCue.allCases {
                    group.addTask(priority: .userInitiated) { (.cue(cue), DiveCue.render(cue).wav(sampleRate: DiveMusic.sampleRate)) }
                }
                for track in DiveMusic.Track.allCases {
                    group.addTask(priority: .userInitiated) { (.music(track), DiveMusic.render(track).wav(sampleRate: DiveMusic.sampleRate)) }
                }
                for await (item, data) in group { self?.store(item, data) }
            }
        }
    }

    /// Átúsztat a kért sávra; `nil`: elhalkul. Ha még nem készült el, amint kész, megszólal.
    func music(_ track: DiveMusic.Track?) {
        guard track != wanted else { return }
        wanted = track
        fadeMusic()
    }

    func play(_ cue: DiveCue) {
        // Ami még nem készült el, az kimarad: késve már félrevezető lenne.
        guard let players = cues[cue],
              let player = players.first(where: { !$0.isPlaying }) ?? players.max(by: { $0.currentTime < $1.currentTime })
        else { return }
        generation += 1
        player.currentTime = 0
        player.volume = Self.effectVolume
        player.play()
    }

    /// Mindent rövid halkítással leállít.
    func stop() {
        wanted = nil
        generation += 1
        let players = (Array(music.values) + cues.values.flatMap { $0 }).filter(\.isPlaying)
        for player in players { player.setVolume(0, fadeDuration: Self.stopFade) }
        stop(players, after: Self.stopFade)
    }

    private func store(_ item: Item, _ data: Data) {
        switch item {
        case .cue(let cue):
            let voices = cue == .seal || cue == .crack ? 4 : 2
            cues[cue] = (0..<voices).compactMap { _ in
                let player = try? AVAudioPlayer(data: data)
                player?.prepareToPlay()
                return player
            }
        case .music(let track):
            let player = try? AVAudioPlayer(data: data)
            player?.numberOfLoops = -1
            player?.prepareToPlay()
            music[track] = player
            if track == wanted { fadeMusic() }
        }
    }

    private func fadeMusic() {
        generation += 1
        let others = music.filter { $0.key != wanted && $0.value.isPlaying }.map(\.value)
        for player in others { player.setVolume(0, fadeDuration: Self.crossfade) }
        stop(others, after: Self.crossfade)
        guard let wanted, let player = music[wanted] else { return }
        if !player.isPlaying {
            player.currentTime = 0
            player.volume = 0
            player.play()
        }
        player.setVolume(Self.musicVolume, fadeDuration: Self.crossfade)
    }

    /// Az elhalkult lejátszókat megállítja; amit közben újra kértek, azt békén hagyja.
    private func stop(_ players: [AVAudioPlayer], after seconds: Double) {
        guard !players.isEmpty else { return }
        let started = generation
        // a feladat a lejátszókat is életben tartja, amíg el nem halkulnak
        Task {
            try? await Task.sleep(for: .seconds(seconds + 0.05))
            for player in players {
                let isWanted = wanted.map { music[$0] === player } ?? false
                let isCue = cues.values.contains { $0.contains { $0 === player } }
                if !isWanted, !isCue || generation == started { player.stop() }
            }
        }
    }
}
