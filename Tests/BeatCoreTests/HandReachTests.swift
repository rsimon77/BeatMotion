import Foundation
import Testing
@testable import BeatCore

@Suite struct HandReachTests {
    /// Bal ütés leengedett könyökkel: a régi felismerőnek ez nem elég.
    private let lowPunch: [Joint: SIMD2<Double>] = [.leftElbow: [-0.62, 1.36], .leftWrist: [-0.95, 1.63]]

    private func active(_ player: SyntheticPlayer, _ figure: NeonFigure = .neutral,
                        _ changes: [Joint: SIMD2<Double>] = [:]) -> Set<Move> {
        var detector = MoveDetector(calibration: player.calibration)
        return detector.follow(player.pose(0, figure, changes)).active
    }

    @Test func alacsonyKonyokkelIsJoAzUtes() {
        let player = SyntheticPlayer()
        var old = MoveDetector(calibration: player.calibration)
        #expect(!old.update(player.pose(0, .neutral, lowPunch)).contains(.punchLeft))
        #expect(active(player, .neutral, lowPunch).contains(.punchLeft))
    }

    @Test(arguments: [0.11, 0.2, 0.32]) func kisEsNagyGyerekreUgyanaz(torso: Double) {
        let player = SyntheticPlayer(torso: torso)
        #expect(active(player, .neutral, lowPunch).contains(.punchLeft))
        #expect(active(player).isDisjoint(with: HandReach.handMoves))
    }

    @Test func aFelreallasUtanIsElerheto() {
        // A játékos fél méterrel odébb áll, mint a beállásnál.
        var player = SyntheticPlayer()
        var detector = MoveDetector(calibration: player.calibration)
        player.root.x += 0.5 / 3.6
        #expect(detector.follow(player.pose(0, .neutral, lowPunch)).active.contains(.punchLeft))
    }

    @Test(arguments: [Move.leftHandUp, .rightHandUp, .bothHandsUp, .punchLeft, .punchRight, .armsOut, .clap, .clapUp,
                      .fistsLeft, .fistsRight])
    func aMintapozElEriACelt(move: Move) {
        let player = SyntheticPlayer()
        #expect(HandReach.moves(in: player.pose(0, NeonFigure(move)), torso: player.torso).contains(move))
    }

    @Test func ketKinyujtottKarNemUtes() {
        let found = active(SyntheticPlayer(), NeonFigure(.armsOut))
        #expect(found.contains(.armsOut))
        #expect(found.isDisjoint(with: [.punchLeft, .punchRight]))
    }

    @Test func ketFeltartottKezNemEgy() {
        let found = active(SyntheticPlayer(), NeonFigure(.bothHandsUp))
        #expect(found.contains(.bothHandsUp))
        #expect(found.isDisjoint(with: [.leftHandUp, .rightHandUp]))
    }

    @Test(arguments: [Move.star, .widePunchLeft, .widePunchRight, .squatUp, .jumpUp, .kneeLeft, .kneeRight])
    func azOsszetettMozdulatKezeALabbalEgyutt(move: Move) {
        let player = SyntheticPlayer()
        let pose = player.pose(0, NeonFigure(move))
        let legs: Set<Move> = [.wideStance, .squat, .jump, .stompLeft, .stompRight]
        let leg: Move = switch move {
        case .squatUp: .squat
        case .jumpUp: .jump
        case .kneeLeft: .stompLeft
        case .kneeRight: .stompRight
        default: .wideStance
        }
        #expect(HandReach.moves(in: pose, torso: player.torso, detected: legs.intersection([leg])).contains(move))
        // lábmunka nélkül nem jár
        #expect(!HandReach.moves(in: pose, torso: player.torso).contains(move))
    }

    @Test(arguments: [0.11, 0.2, 0.32]) func allasKozbenNincsTalalat(torso: Double) {
        let player = SyntheticPlayer(torso: torso)
        var detector = MoveDetector(calibration: player.calibration)
        var random = SplitMix64(seed: 3)
        for frame in 0..<90 {
            var pose = player.pose(Double(frame) / 30)
            pose.points = pose.points.mapValues {
                $0 + SIMD2(Double.random(in: -1...1, using: &random), Double.random(in: -1...1, using: &random)) * torso * 0.03
            }
            #expect(detector.follow(pose).active.isDisjoint(with: HandReach.handMoves))
        }
    }

    @Test func setalasKozbenNincsTalalat() {
        var player = SyntheticPlayer()
        var detector = MoveDetector(calibration: player.calibration)
        for frame in 0..<300 {
            let time = Double(frame) / 30
            player.root.x = 0.8 + sin(time) * 0.25
            // lengő karok
            let swing = sin(time * 6) * 0.3
            let pose = player.pose(time, .neutral, [
                .leftElbow: [-0.45 + swing / 2, 1.42], .leftWrist: [-0.45 + swing, 1.10],
                .rightElbow: [0.45 + swing / 2, 1.42], .rightWrist: [0.45 + swing, 1.10],
            ])
            #expect(detector.follow(pose).active.isDisjoint(with: HandReach.handMoves))
        }
    }

    @Test func aKiesettCsukloIsFigyelt() {
        let player = SyntheticPlayer()
        var detector = MoveDetector(calibration: player.calibration)
        _ = detector.follow(player.pose(0, NeonFigure(.leftHandUp)))
        var blurred = player.pose(0.1, NeonFigure(.leftHandUp))
        blurred.points[.leftWrist] = nil
        let seen = detector.follow(blurred)
        #expect(seen.watched.contains(.leftHandUp))
        #expect(seen.active.contains(.leftHandUp))
    }

    /// Az összetett kéz nem taps, csak az összeérkezése.
    @Test func azOsszekulcsoltKezNemTaps() throws {
        let c = try #require(Calibration(poses: (0..<30).map { standing(time: Double($0) / 30) }))
        var detector = MoveDetector(calibration: c)
        func clap(_ i: Int, _ gap: Double) -> Bool {
            detector.follow(standing(time: Double(i) / 30) {
                $0[.leftWrist] = [-gap, 0.45]; $0[.rightWrist] = [gap, 0.45]
            }).active.contains(.clap)
        }
        for i in 30..<45 { _ = clap(i, 0.1) }
        #expect((45..<60).map { clap($0, 0.02) }.contains(true))
        #expect(!(75..<150).map { clap($0, 0.02) }.contains(true))
    }
}
