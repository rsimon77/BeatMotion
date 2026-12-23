import QuartzCore

/// IDEIGLENES háttérjelenet. Cseréld `SceneState.demo(time:playerCount:)` hívásra, ha a renderelő elkészült.
@MainActor
func demoScene(playerCount: Int) -> @MainActor () -> SceneState {
    {
        let time = CACurrentMediaTime()
        return SceneState(songTime: time, beat: time * 2, players: [])
    }
}
