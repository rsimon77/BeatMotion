import BeatCore
import Testing
@testable import BeatMotion

@Suite struct SceneryTests {
    /// A klip bevezetőjében a zene még a ritmus kezdete előtt jár, ott az ütésszám negatív.
    @Test(arguments: [false, true], [0, 1, 2])
    func everyWorldCanBeDrawnBeforeTheFirstBeat(isWinter: Bool, leg: Int) {
        for seed in 1...6 as ClosedRange<UInt64> {
            let world = World(seed: seed, sound: .neutral, isWinter: isWinter, leg: leg)
            var composer = NeonComposer()
            for time in stride(from: -120.0, through: 60, by: 0.4) {
                let scene = SceneState.demo(time: time, playerCount: 1 + Int(seed % 2), seed: seed, isWinter: isWinter)
                #expect(!composer.compose(scene, world: world, delta: 1 / 60).isEmpty)
            }
        }
    }
}
