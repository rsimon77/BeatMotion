import BeatCore
import Testing
import simd
@testable import BeatMotion

@MainActor @Suite struct HoldLookTests {
    private func compose(_ scene: SceneState) -> NeonComposer {
        var composer = NeonComposer()
        _ = composer.compose(scene, world: World(seed: 7, sound: .neutral), delta: 1 / 60)
        return composer
    }

    private func quads(_ scene: SceneState) -> [HoldQuad] {
        compose(scene).layers.flatMap { layer -> [HoldQuad] in
            if case .quads(let quads) = layer.content { return quads }
            return []
        }
    }

    private func labels(_ scene: SceneState) -> Int {
        compose(scene).layers.reduce(0) { sum, layer in
            guard case .sprites(let sprites) = layer.content else { return sum }
            return sum + sprites.count { $0.shape.y == NeonSprite.Mode.label.rawValue }
        }
    }

    @Test func mindenOldalszinMasMintAJatekosoke() {
        let sides = [NeonPalette.left, NeonPalette.right, NeonPalette.both]
        let players = PlayerID.allCases.map(NeonPalette.player)
        for side in sides {
            for player in players { #expect(simd_distance(side, player) > 0.4) }
        }
        #expect(simd_distance(NeonPalette.left, NeonPalette.right) > 0.4)
        #expect(simd_distance(players[0], players[1]) > 0.4)
    }

    @Test(arguments: [HoldKind.wallLeft, .wallRight, .wallBoth], [1, 2])
    func aFalNemTakarjaASzabadOldalt(kind: HoldKind, players: Int) {
        for lane in 0..<players {
            let centre = Highway.laneCentres(players)[lane], half = Highway.laneHalfWidth(players)
            for ahead in [1.5, 0.3, -1.0, -3.0] {
                var scene = SceneState.hold(kind, ahead: ahead, playerCount: players)
                for other in scene.players.indices where other != lane { scene.players[other].holds = [] }
                let all = quads(scene)
                #expect(!all.isEmpty)
                for corner in all.flatMap(\.corners) {
                    let x = corner.x - centre
                    #expect(abs(x) <= half + 0.001)
                    switch kind {
                    case .wallLeft: #expect(x < 0)
                    case .wallRight: #expect(x > 0)
                    default: #expect(abs(x) > 0.5)
                    }
                    // a képernyőn sem lóg át a másik játékos felére
                    if players == 2 { #expect(corner.x / corner.z * (lane == 0 ? -1 : 1) > 0) }
                    #expect(corner.y <= 2.5)
                }
            }
        }
    }

    @Test(arguments: HoldKind.allCases)
    func aFeliratCsakJelolteknelLatszik(kind: HoldKind) {
        #expect(labels(.hold(kind, ahead: 1, playerCount: 1)) == 1)
        #expect(labels(.hold(kind, ahead: 1, playerCount: 2)) == 2)
        #expect(labels(.hold(kind, ahead: 1, playerCount: 1, isLabelled: false)) == 0)
        #expect(labels(.hold(kind, ahead: -0.3, playerCount: 1)) == 1)
        #expect(labels(.hold(kind, ahead: -0.6, playerCount: 1)) == 0)
    }

    @Test(arguments: HoldKind.allCases)
    func aHosszuAkadalyVegigLatszik(kind: HoldKind) {
        for ahead in stride(from: 1.5, through: -3.5, by: -0.25) {
            #expect(!quads(.hold(kind, ahead: ahead, playerCount: 2)).isEmpty, "\(ahead)")
        }
        #expect(quads(.hold(kind, ahead: 4, playerCount: 2)).isEmpty)
        #expect(quads(.hold(kind, ahead: -5, playerCount: 2)).isEmpty)
    }

    @Test(arguments: [(1.0, Float(0.72)), (-1.0, -0.72), (5.0, 0.85)])
    func azOldalraLepesLatszik(offset: Double, metres: Float) {
        func hands(_ offset: Double) -> [Float] {
            var scene = SceneState.hold(.beam, ahead: 1, playerCount: 1)
            scene.players[0].offset = offset
            return compose(scene).layers.flatMap { layer -> [Float] in
                guard case .sprites(let sprites) = layer.content else { return [] }
                return sprites.filter { $0.shape.x == Float(SpriteAtlas.Cell.gloveLeft.rawValue) && $0.place.z == Highway.hitZ }
                    .map(\.place.x)
            }
        }
        #expect(!hands(0).isEmpty)
        #expect(zip(hands(offset), hands(0)).allSatisfy { abs($0 - $1 - metres) < 0.001 })
    }

    @Test func aBemutatobanNincsKetFalUgyanottEgymasUtan() {
        let holds = SceneState.demoHolds(upTo: 120)
        let walls = holds.map(\.kind).filter { [.wallLeft, .wallRight, .wallBoth].contains($0) }
        #expect(zip(walls, walls.dropFirst()).allSatisfy { $0 == .wallBoth || $0 != $1 })
        #expect(Set(holds.map(\.kind)) == Set(HoldKind.allCases))
        for time in stride(from: 0.0, through: 80, by: 0.5) {
            let player = SceneState.demo(time: time, playerCount: 1).players[0]
            for hold in player.holds {
                for event in player.events where event.time >= hold.start && event.time <= hold.end {
                    #expect(SceneState.freeMoves(during: hold.kind).contains(event.move))
                }
            }
        }
    }

    @Test func aFeladatNemLogAFalba() {
        for (kind, move) in [(HoldKind.wallLeft, Move.stompLeft), (.wallRight, .stompRight)] {
            let hold = SceneState.Hold(id: 0, kind: kind, start: 10, end: 13, beat: 20)
            let event = SceneState.Event(id: 1, move: move, time: 11, beat: 22, outcome: .upcoming)
            let wall = HoldShape.boxes(kind, half: Highway.laneHalfWidth(2))[0], block = Obstacle(for: move)!.high
            let shift = HoldShape.shift(of: event, holds: [hold])
            let low = Obstacle(for: move)!.low.x + shift, high = block.x + shift
            #expect(kind == .wallLeft ? low >= wall.high.x : high <= wall.low.x)
        }
    }
}
