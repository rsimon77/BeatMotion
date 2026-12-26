@testable import BeatCore
import Foundation
@testable import FoamCore
import Testing

@Suite struct ToolTrackerTests {
    /// A képen 1 egység 3,6 méter; a csípő a színpadon 1,12 m magasan van.
    private static let space = BodySpace(torso: 0.2, hipHeight: 0.4, homeX: 0.6)
    private static let stage = StageMap(spaces: [space])

    /// A test `body` méterrel mozdul el, a jobb kéz és láb a csípőhöz képest `hand`, illetve `foot` méterre van.
    private func pose(_ time: Double, body: SIMD2<Double> = [0, 0], hand: SIMD2<Double>? = [0.4, 0.3],
                      foot: SIMD2<Double>? = nil, homeX: Double = 0.6) -> BodyPose {
        func image(_ meters: SIMD2<Double>) -> SIMD2<Double> { [homeX, 0.4] + (body + meters) / 3.6 }
        var points: [Joint: SIMD2<Double>] = [.root: image([0, 0]), .neck: image([0, 0.72])]
        points[.rightWrist] = hand.map(image)
        points[.rightAnkle] = foot.map(image)
        return BodyPose(time: time, points: points)
    }

    /// 30 kép/mp; képkockánként a szakaszok.
    private func run(seconds: Double, _ pose: (Double) -> BodyPose?) -> [ToolMove] {
        var tracker = ToolTracker(stage: Self.stage)
        return (0...Int((seconds * 30).rounded())).flatMap { frame -> [ToolMove] in
            let time = Double(frame) / 30
            return tracker.add([pose(time)], time: time)
        }
    }

    // MARK: Az út

    @Test func aMozgoKezUtjaHezagNelkuli() throws {
        let moves = run(seconds: 1) { pose($0, hand: [0.4, -0.5 + $0]) }
        #expect(moves.count == 30 && moves.allSatisfy { $0.limb == .rightHand && $0.player == 0 })
        #expect(zip(moves, moves.dropFirst()).allSatisfy { $0.to == $1.from })
        let first = try #require(moves.first), last = try #require(moves.last)
        #expect(length(first.from.center - [0.4, 0.62]) < 1e-9 && length(last.to.center - [0.4, 1.62]) < 1e-9)
        #expect(abs(moves.map(\.path).reduce(0, +) - 1) < 1e-9)
    }

    @Test func aLabUtjaIsMegvan() {
        let moves = run(seconds: 0.5) { pose($0, hand: nil, foot: [0.2 + $0, -0.9]) }
        #expect(moves.count == 15 && moves.allSatisfy { $0.limb == .rightFoot && $0.isTouching })
    }

    @Test func aKetJatekosKulonKovetheto() {
        let stage = StageMap(spaces: [BodySpace(torso: 0.2, hipHeight: 0.4, homeX: 0.4), BodySpace(torso: 0.2, hipHeight: 0.4, homeX: 1.2)])
        var tracker = ToolTracker(stage: stage)
        var moves: [ToolMove] = []
        for frame in 0...15 {
            let time = Double(frame) / 30
            moves += tracker.add([pose(time, hand: [0.3, time], homeX: 0.4), pose(time, hand: [0.3, -time], homeX: 1.2)], time: time)
        }
        #expect(moves.filter { $0.player == 0 }.allSatisfy { $0.to.center.x < 0 && $0.to.center.y > $0.from.center.y })
        #expect(moves.filter { $0.player == 1 }.allSatisfy { $0.to.center.x > 0 && $0.to.center.y < $0.from.center.y })
        #expect(moves.count == 30)
    }

    // MARK: Mikor ér az üveghez

    @Test func aLelogoKezNemEr() {
        let moves = run(seconds: 1) { pose($0, hand: [0.2 + 0.01 * sin($0 * 6), -0.25]) }
        #expect(!moves.isEmpty && moves.allSatisfy { !$0.isTouching })
    }

    @Test func jarasKozbenLengoKarNemEr() {
        // A kar ±0,15 m-t leng 1 m/s-mal, a test oldalra megy.
        let moves = run(seconds: 1.5) { time in
            pose(time, body: [time, 0], hand: [0.15 + 0.15 * sin(time * 1 / 0.15), -0.25])
        }
        // Az első tizedben még nem tudni, hogy jár.
        #expect(moves.filter { $0.time > 0.15 }.allSatisfy { !$0.isTouching })
    }

    @Test func guggolvaAzAlsoSavbanEr() {
        // 0,6 m/s-os törlés a test előtt, álló csípővel.
        let moves = run(seconds: 0.9) { pose($0, body: [0, -0.4], hand: [-0.27 + 0.6 * $0, -0.25]) }
        #expect(moves.filter { $0.time > 0.15 }.allSatisfy { $0.isTouching })
    }

    @Test func aFejFolottiNyugvoKezIsEr() {
        let moves = run(seconds: 0.5) { pose($0, hand: [0.1, 0.9]) }
        #expect(!moves.isEmpty && moves.allSatisfy { $0.isTouching })
    }

    @Test func aTestMellettMesszeNyujtottKezEr() {
        let moves = run(seconds: 0.5) { pose($0, hand: [0.5, -0.25]) }
        #expect(!moves.isEmpty && moves.allSatisfy { $0.isTouching })
    }

    @Test func aCsipoKiesesevelALelogoKezNemKezdMosni() {
        let moves = run(seconds: 1) { time in
            var pose = pose(time, hand: [0.2, -0.25])
            if (0.4..<0.7).contains(time) { pose.points[.root] = nil }
            return pose
        }
        #expect(!moves.isEmpty && moves.allSatisfy { !$0.isTouching })
    }

    // MARK: Kiesés és hibás pont

    @Test(arguments: [true, false]) func aKetTizedesKiesestAthidalja(wholeBody: Bool) {
        let gone = 0.41..<0.61
        let moves = run(seconds: 1) { time in
            if gone.contains(time) { return wholeBody ? nil : pose(time, hand: nil) }
            return pose(time, hand: [0.4, -0.5 + time])
        }
        #expect(zip(moves, moves.dropFirst()).allSatisfy { $0.to == $1.from })
        #expect(length(moves.last!.to.center - [0.4, 1.62]) < 1e-9)
    }

    @Test(arguments: [true, false]) func hosszuKiesesUtanUjUtIndul(wholeBody: Bool) {
        let gone = 0.41..<0.81
        let moves = run(seconds: 1.2) { time in
            if gone.contains(time) { return wholeBody ? nil : pose(time, hand: nil) }
            // Máshol bukkan elő.
            return pose(time, hand: [time < 0.5 ? -0.6 : 0.6, 0.3])
        }
        #expect(moves.allSatisfy { $0.path < 0.05 })
        #expect(moves.contains { $0.to.center.x < 0 } && moves.contains { $0.to.center.x > 0 })
    }

    @Test func aKiugroCsukloNemHuzCsikot() {
        let moves = run(seconds: 1) { time in pose(time, hand: abs(time - 0.5) < 0.01 ? [-1.1, 0.3] : [0.4, 0.3]) }
        #expect(moves.map(\.path).reduce(0, +) < 0.1)
    }

    // MARK: Az él

    @Test func azElMerolegesAMozgasra() {
        let blades = run(seconds: 0.6) { pose($0, hand: [0.3 + 0.7 * $0, 0.1 + 0.7 * $0]) }.map(\.to)
        #expect(blades.allSatisfy { abs(length($0.across) - 1) < 1e-9 })
        // Az első 5 cm-ig vízszintes, utána a mozgásra merőleges.
        #expect(blades[0].across == [1, 0])
        #expect(blades.suffix(12).allSatisfy { abs(($0.across * SIMD2(1, 1)).sum()) < 1e-6 })
    }

    @Test func odaVisszaAzElNemFordulAt() {
        let moves = run(seconds: 3) { pose($0, hand: [0.4, 0.3 + 0.4 * sin($0 * 5)]) }
        #expect(moves.allSatisfy { ($0.from.across * $0.to.across).sum() > 0.5 })
    }

    // MARK: A rajzhoz

    @Test func aSzerszamAKezHelyenVan() throws {
        var tracker = ToolTracker(stage: Self.stage)
        #expect(tracker.tool(.rightHand, of: 0) == nil)
        _ = tracker.add([pose(0, hand: [0.4, 0.5])], time: 0)
        let tool = try #require(tracker.tool(.rightHand, of: 0))
        #expect(length(tool.blade.center - [0.4, 1.62]) < 1e-9 && tool.isTouching)
        #expect(tracker.tool(.leftHand, of: 0) == nil && tracker.tool(.rightHand, of: 1) == nil)
        // Rövid kiesésnél nem villan el, hosszabbnál eltűnik.
        _ = tracker.add([nil], time: 0.2)
        #expect(tracker.tool(.rightHand, of: 0) != nil && tracker.tracked[0] == nil)
        _ = tracker.add([nil], time: 0.4)
        #expect(tracker.tool(.rightHand, of: 0) == nil)
    }

    @Test func ugyanazAKepkockaNemAdSzakaszt() {
        var tracker = ToolTracker(stage: Self.stage)
        _ = tracker.add([pose(0)], time: 0)
        #expect(tracker.add([pose(0.1)], time: 0.1).count == 1)
        #expect(tracker.add([pose(0.1)], time: 0.1).isEmpty)
    }
}
