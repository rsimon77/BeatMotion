import Foundation
import Testing
@testable import BeatCore

@Suite struct DanceTrialTests {
    private let player = SyntheticPlayer()

    /// Végigjátssza a próbát 30 kép/mp-cel; `pose` az aktuális lépéshez ad testhelyzetet.
    private func run(_ pose: (DanceTrial.Step, Double) -> BodyPose?) -> DanceTrial {
        var trial = DanceTrial(calibration: player.calibration)
        for frame in 0..<6000 where trial.result == nil {
            let time = Double(frame) / 30
            trial.add(pose(trial.step, time), time: time)
        }
        return trial
    }

    private func good(_ step: DanceTrial.Step, _ time: Double) -> BodyPose {
        if case .request(let request) = step { return player.pose(time, NeonFigure(request.move)) }
        return player.pose(time)
    }

    @Test func tizenketKeresUtanSzabadMozgas() throws {
        #expect(DanceTrial.moves.count == 12)
        #expect(DanceTrial.moves.allSatisfy { HandReach.handMoves.contains($0) })
        var asked: [Int] = [], sawFree = false
        _ = run { step, time in
            if case .ready(let request) = step, asked.last != request.index { asked.append(request.index) }
            if case .free = step { sawFree = true }
            return good(step, time)
        }
        #expect(asked == Array(0..<12))
        #expect(sawFree)
    }

    @Test func aJoMozdulatotFelismeri() throws {
        let result = try #require(run(good).result)
        #expect(result.newFound == 12)
        #expect(result.requests.map(\.move) == DanceTrial.moves)
        #expect(result.newFalseHits == 0)
        #expect(result.isGood)
        #expect(result.wristShare == 1)
        #expect(abs(result.frameRate - 30) < 0.5)
        #expect(result.summary.contains("12/12"))
    }

    @Test func allvaSemmitNemIsmerFel() throws {
        let result = try #require(run { _, time in player.pose(time) }.result)
        #expect(result.newFound == 0 && result.oldFound == 0 && result.newFalseHits == 0 && result.oldFalseHits == 0)
        #expect(!result.isGood)
    }

    @Test func aSzabadReszbenATalalatTeves() throws {
        let result = try #require(run { step, time in
            // két külön ütés a szabad mozgás közben
            if case .free(let free) = step, !free.isSettling, (15.0..<16).contains(free.remaining) || (5.0..<6).contains(free.remaining) {
                return player.pose(time, NeonFigure(.punchLeft))
            }
            return good(step, time)
        }.result)
        #expect(result.newFalseHits == 2)
        #expect(result.oldFalseHits == 2)
        #expect(!result.isGood)
    }

    @Test func aKesestMeri() throws {
        var since: Double?
        var index = -1
        let result = try #require(run { step, time in
            guard case .request(let request) = step else { return player.pose(time) }
            if request.index != index { index = request.index; since = time }
            return time - since! < 0.5 ? player.pose(time) : player.pose(time, NeonFigure(request.move))
        }.result)
        #expect(result.requests.allSatisfy { abs(($0.newDelay ?? 0) - 0.5) < 0.15 })
    }

    @Test func eltunesKozbenAllAzOra() {
        var trial = DanceTrial(calibration: player.calibration)
        for frame in 0..<300 { trial.add(nil, time: Double(frame) / 30) }
        #expect(trial.step == .ready(DanceTrial.Request(index: 0, move: DanceTrial.moves[0])))
        #expect(trial.unseen > 9)
    }

    @Test func azEredmenyHozzafuzodikAFajlhoz() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: "tancproba-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        let file = folder.appending(path: "tancproba.json")
        let result = try #require(run(good).result)
        try result.append(to: file)
        try result.append(to: file)
        let saved = try JSONSerialization.jsonObject(with: Data(contentsOf: file)) as? [Any]
        #expect(saved?.count == 2)
    }

    @Test func serultFajltNemIrFelul() throws {
        let file = FileManager.default.temporaryDirectory.appending(path: "tancproba-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: file) }
        try Data("nem json".utf8).write(to: file)
        #expect(throws: (any Error).self) { try DanceTrialResult().append(to: file) }
        #expect(try Data(contentsOf: file) == Data("nem json".utf8))
    }
}
