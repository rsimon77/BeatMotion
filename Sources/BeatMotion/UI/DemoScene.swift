import BeatCore
import QuartzCore

/// IDEIGLENES háttérjelenet. Cseréld `SceneState.demo(time:playerCount:seed:sound:)` hívásra,
/// ha a renderelő elkészült.
@MainActor
func demoScene(playerCount: Int, seed: UInt64 = 1,
               sound: SoundProfile = .neutral) -> @MainActor () -> SceneState {
    {
        let time = CACurrentMediaTime()
        return SceneState(songTime: time, beat: time * 2, players: [], seed: seed, sound: sound)
    }
}
