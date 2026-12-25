import AVFoundation
import MotionKit

/// Amit a játék a hangtól kér; a teszt néma változatot ad.
@MainActor
package protocol FruitAudio: AnyObject {
    func play(_ cue: FruitCue)
    func wave(_ index: Int)
    func stop()
}

/// A Gyümölcsvihar zenéje és hangjelzései. Induláskor mindent párhuzamosan, a háttérben állít elő; lemezre semmi nem kerül.
@MainActor
package final class FruitSound: FruitAudio {
    private static let musicVolume: Float = 0.45, effectVolume: Float = 0.5
    private static let crossfade = 0.8, stopFade = 0.2

    private enum Item: Sendable { case music(Int), cue(FruitCue) }

    private var music: [Int: AVAudioPlayer] = [:]
    /// Jelzésenként néhány lejátszó, hogy a gyors ismétlések egymásra szólhassanak.
    private var cues: [FruitCue: [AVAudioPlayer]] = [:]
    private var wanted: Int?
    /// Minden új lejátszás vagy leállítás növeli; az elavult halkítás ebből tudja, hogy nem kell megállnia semminek.
    private var generation = 0

    package init() {
        Task { [weak self] in
            await withTaskGroup(of: (Item, Data).self) { group in
                for cue in FruitCue.allCases {
                    group.addTask(priority: .userInitiated) { (.cue(cue), Self.wav(FruitEffects.canvas(for: cue))) }
                }
                for wave in 0..<3 {
                    group.addTask(priority: .userInitiated) { (.music(wave), Self.wav(FruitMusic.loop(wave: wave))) }
                }
                for await (item, data) in group { self?.store(item, data) }
            }
        }
    }

    package func play(_ cue: FruitCue) {
        // Ami még nem készült el, az kimarad: késve már félrevezető lenne.
        guard let players = cues[cue],
              let player = players.first(where: { !$0.isPlaying }) ?? players.max(by: { $0.currentTime < $1.currentTime })
        else { return }
        generation += 1
        player.currentTime = 0
        player.volume = Self.effectVolume
        player.play()
    }

    /// Átúsztat a hullám zenéjére (0-tól számítva). Ha még nem készült el, amint kész, megszólal.
    package func wave(_ index: Int) {
        let index = min(2, max(0, index))
        guard index != wanted else { return }
        wanted = index
        fadeMusic()
    }

    /// Mindent rövid halkítással leállít.
    package func stop() {
        wanted = nil
        generation += 1
        let players = (Array(music.values) + cues.values.flatMap { $0 }).filter(\.isPlaying)
        for player in players { player.setVolume(0, fadeDuration: Self.stopFade) }
        stop(players, after: Self.stopFade)
    }

    /// Simítás nélkül, mintáról mintára: a zene hurka így marad varrat nélküli.
    nonisolated private static func wav(_ canvas: SoundCanvas) -> Data {
        StereoSound(left: canvas.left.map { Float($0) }, right: canvas.right.map { Float($0) }).wav(sampleRate: SoundCanvas.rate)
    }

    private func store(_ item: Item, _ data: Data) {
        switch item {
        case .cue(let cue):
            let voices = cue == .swish || cue == .slice || cue == .kick ? 4 : 2
            cues[cue] = (0..<voices).compactMap { _ in
                let player = try? AVAudioPlayer(data: data)
                player?.prepareToPlay()
                return player
            }
        case .music(let wave):
            let player = try? AVAudioPlayer(data: data)
            player?.numberOfLoops = -1
            player?.prepareToPlay()
            music[wave] = player
            if wave == wanted { fadeMusic() }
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
