import AVFoundation
import MotionKit

/// Amit a játék a hangtól kér; a teszt néma változatot ad.
@MainActor
package protocol FoamAudio: AnyObject {
    func play(_ cue: FoamCue)
    func loop(_ loop: FoamLoop, level: Float)
    func window(_ index: Int)
    func stop()
}

/// Egy lejátszó, amennyit a hang használ belőle; a teszt hangszóró nélküli változatot ad.
@MainActor
protocol FoamVoice: AnyObject {
    var isPlaying: Bool { get }
    var currentTime: TimeInterval { get set }
    var numberOfLoops: Int { get set }
    func prepareToPlay() -> Bool
    func play() -> Bool
    func stop()
    func setVolume(_ volume: Float, fadeDuration: TimeInterval)
}

extension AVAudioPlayer: FoamVoice {}

/// A Habparádé zenéje és hangjai. Induláskor mindent párhuzamosan, a háttérben állít elő; lemezre semmi nem kerül.
@MainActor
package final class FoamSound: FoamAudio {
    nonisolated static let musicVolume: Float = 0.45, effectVolume: Float = 0.5
    /// A folyamatos hangok hangereje teljes sebességnél.
    nonisolated static func volume(_ loop: FoamLoop) -> Float {
        switch loop {
        case .sponge: 0.7
        case .squeak: 0.65
        case .water: 0.5
        }
    }
    private static let crossfade = 0.8, stopFade = 0.2
    /// A folyamatos hangok ennyi idő alatt követik a kért szintet, hogy ne kattogjanak.
    static let ramp = 0.08

    private enum Item: Sendable { case music(Int), cue(FoamCue), loop(FoamLoop) }

    private let makeVoice: @MainActor (Data) -> (any FoamVoice)?
    private var music: [Int: any FoamVoice] = [:]
    /// Jelzésenként néhány lejátszó, hogy a gyors ismétlések egymásra szólhassanak.
    private var cues: [FoamCue: [any FoamVoice]] = [:]
    private var loops: [FoamLoop: any FoamVoice] = [:]
    private var levels: [FoamLoop: Float] = [:]
    private var wanted: Int?
    /// A halkuló lejátszók sorszáma; aki közben újra megszólal, kikerül innen, és nem áll meg.
    private var fading: [ObjectIdentifier: Int] = [:]
    private var ticket = 0
    private var preparation: Task<Void, Never>?

    package convenience init() {
        self.init { try? AVAudioPlayer(data: $0) }
    }

    init(makeVoice: @escaping @MainActor (Data) -> (any FoamVoice)?) {
        self.makeVoice = makeVoice
        preparation = Task { [weak self] in
            await withTaskGroup(of: (Item, Data).self) { group in
                for cue in FoamCue.allCases {
                    group.addTask(priority: .userInitiated) { (.cue(cue), Self.wav(FoamEffects.canvas(for: cue))) }
                }
                for loop in FoamLoop.allCases {
                    group.addTask(priority: .userInitiated) { (.loop(loop), Self.wav(FoamEffects.canvas(for: loop))) }
                }
                for window in 0..<4 {
                    group.addTask(priority: .userInitiated) { (.music(window), Self.wav(FoamMusic.loop(window: window))) }
                }
                for await (item, data) in group { self?.store(item, data) }
            }
        }
    }

    /// Megvárja, amíg minden hang elkészül.
    func ready() async { await preparation?.value }

    package func play(_ cue: FoamCue) {
        // Ami még nem készült el, az kimarad: késve már félrevezető lenne.
        guard let players = cues[cue],
              let player = players.first(where: { !$0.isPlaying }) ?? players.max(by: { $0.currentTime < $1.currentTime })
        else { return }
        fading[ObjectIdentifier(player)] = nil
        player.currentTime = 0
        player.setVolume(Self.effectVolume, fadeDuration: 0)
        _ = player.play()
    }

    /// A szint 0…1; 0 = csend. Képkockánként hívható.
    package func loop(_ loop: FoamLoop, level: Float) {
        let level = level.isFinite ? min(1, max(0, level)) : 0
        guard level != levels[loop, default: 0] else { return }
        levels[loop] = level
        apply(loop)
    }

    /// Átúsztat az ablak zenéjére (0-tól számítva). Ha még nem készült el, amint kész, megszólal.
    package func window(_ index: Int) {
        let index = min(3, max(0, index))
        guard index != wanted else { return }
        wanted = index
        fadeMusic()
    }

    /// Mindent rövid halkítással leállít.
    package func stop() {
        wanted = nil
        levels = [:]
        let all = Array(music.values) + Array(loops.values) + cues.values.flatMap { $0 }
        fadeOut(all.filter(\.isPlaying), over: Self.stopFade)
    }

    nonisolated private static func wav(_ canvas: SoundCanvas) -> Data {
        // simítás nélkül, mintáról mintára: a hurkok így maradnak varrat nélküliek
        StereoSound(left: canvas.left.map { Float($0) }, right: canvas.right.map { Float($0) }).wav(sampleRate: SoundCanvas.rate)
    }

    private func store(_ item: Item, _ data: Data) {
        func voice(loops: Int = 0) -> (any FoamVoice)? {
            let player = makeVoice(data)
            player?.numberOfLoops = loops
            _ = player?.prepareToPlay()
            return player
        }
        switch item {
        case .cue(let cue):
            let count = cue == .stain || cue == .bubble || cue == .pedal || cue == .peel ? 4 : 2
            cues[cue] = (0..<count).compactMap { _ in voice() }
        case .loop(let loop):
            loops[loop] = voice(loops: -1)
            apply(loop)
        case .music(let window):
            music[window] = voice(loops: -1)
            if window == wanted { fadeMusic() }
        }
    }

    private func apply(_ loop: FoamLoop) {
        guard let player = loops[loop] else { return }
        let level = levels[loop, default: 0]
        guard level > 0 else {
            if player.isPlaying { fadeOut([player], over: Self.ramp) }
            return
        }
        fading[ObjectIdentifier(player)] = nil
        if !player.isPlaying {
            player.setVolume(0, fadeDuration: 0)
            _ = player.play()
        }
        player.setVolume(Self.volume(loop) * level, fadeDuration: Self.ramp)
    }

    private func fadeMusic() {
        let others = music.filter { $0.key != wanted && $0.value.isPlaying }
        // Az egyforma hosszú hurkok ugyanott folytatódnak: az ütem nem törik meg, csak belép az új hangszer.
        // Ha több is szól, a még nem halkulótól vesszük át a helyet.
        let position = (others.values.first { fading[ObjectIdentifier($0)] == nil } ?? others.values.first)?.currentTime
        fadeOut(others.values.filter { fading[ObjectIdentifier($0)] == nil }, over: Self.crossfade)
        guard let wanted, let player = music[wanted] else { return }
        fading[ObjectIdentifier(player)] = nil
        if !player.isPlaying {
            player.currentTime = position ?? 0
            player.setVolume(0, fadeDuration: 0)
            _ = player.play()
        }
        player.setVolume(Self.musicVolume, fadeDuration: Self.crossfade)
    }

    /// Elhalkít, majd megállít; amit közben újra kértek, azt békén hagyja.
    private func fadeOut(_ players: [any FoamVoice], over seconds: Double) {
        guard !players.isEmpty else { return }
        ticket += 1
        let mine = ticket
        for player in players {
            player.setVolume(0, fadeDuration: seconds)
            fading[ObjectIdentifier(player)] = mine
        }
        // a feladat a lejátszókat is életben tartja, amíg el nem halkulnak
        Task {
            try? await Task.sleep(for: .seconds(seconds + 0.02))
            for player in players where fading[ObjectIdentifier(player)] == mine {
                player.stop()
                fading[ObjectIdentifier(player)] = nil
            }
        }
    }
}
