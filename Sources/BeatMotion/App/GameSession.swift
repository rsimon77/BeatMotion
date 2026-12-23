import BeatCore
import Foundation
import Observation

/// Egy játék a kalibrációtól az eredményig.
@MainActor @Observable
final class GameSession {
    enum Phase: Equatable { case calibrating, countdown(Int), playing, finished }

    struct PlayerState: Identifiable {
        let id: PlayerID
        var difficulty: Difficulty
        var isVisible = false
        /// 0…1, a kalibráció haladása.
        var calibration = 0.0
        /// Kalibráció után: látszanak-e a lábak.
        var legsVisible = true
        var judge: Judge
        var lastJudgement: Judgement?
        /// Növekszik minden új minősítésnél, animációhoz.
        var judgementCount = 0
        var nextMove: Move?
        /// Az új eredmény jobb-e a korábbi legjobbnál; a `finished` fázisban érvényes.
        var isRecord = false
    }

    private(set) var phase = Phase.calibrating
    private(set) var players: [PlayerState]
    private(set) var song: Song
    /// Pufferelés vagy reklám miatt áll a zene.
    private(set) var isWaitingForMusic = false
    private(set) var isPaused = false
    @ObservationIgnored let player: any MusicPlayer
    @ObservationIgnored let camera: CameraController

    /// `song.grid` nem lehet nil. A `listener` csak YouTube-nál van: játék közben pontosítja a ritmust.
    init(song: Song, player: any MusicPlayer, camera: CameraController, listener: RhythmListener?, library: Library) {
        self.song = song
        self.player = player
        self.camera = camera
        players = library.settings.players.map {
            PlayerState(id: $0, difficulty: library.settings.difficulty(of: $0),
                        judge: Judge(events: [], difficulty: .kids))
        }
    }

    /// Kamera indítása és kalibráció.
    func start() {}
    /// Kalibráció kihagyása ésszerű alapértékekkel, ha már látszik valaki.
    func skipCalibration() {}
    func togglePause() {}
    /// Ugyanaz a zene és pálya elölről, új kalibráció nélkül.
    func restart() {}
    /// Mindent leállít: zene, kamera, belehallgatás.
    func close() {}
    /// A `NeonView` hívja képkockánként.
    func scene() -> SceneState { SceneState(songTime: 0, beat: 0, players: []) }
}
