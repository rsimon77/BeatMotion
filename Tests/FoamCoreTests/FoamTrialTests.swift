@testable import BeatCore
import Foundation
@testable import FoamCore
import Testing

@Suite struct FoamTrialTests {
    private static let space = BodySpace(torso: 0.2, hipHeight: 0.4, homeX: 0.6)
    private static let stage = StageMap(spaces: [space])
    /// Nyugalmi helyek a színpadon.
    private static let hanging: [Limb: SIMD2<Double>] = [
        .leftHand: [-0.2, 0.85], .rightHand: [0.2, 0.85], .leftFoot: [-0.15, 0.1], .rightFoot: [0.15, 0.1],
    ]

    private func pose(_ time: Double, _ limbs: [Limb: SIMD2<Double>]) -> BodyPose {
        var points: [Joint: SIMD2<Double>] = [.root: Self.space.image([0, 1.12]), .neck: Self.space.image([0, 1.84])]
        for (limb, place) in Self.hanging.merging(limbs, uniquingKeysWith: { $1 }) { points[limb.joint] = Self.space.image(place) }
        return BodyPose(time: time, points: points)
    }

    /// Ahová egy pontos játékos teszi a kért végtagot.
    private func obey(_ step: FoamTrial.Step) -> [Limb: SIMD2<Double>] {
        switch step {
        case .ready(let limb): limb.isFoot ? [:] : [limb: FoamTrial.guide(limb, at: 0)]
        case .follow(let limb, let guide): [limb: guide]
        case .pedal(_, let side): [side < 0 ? .leftFoot : .rightFoot: [side * 0.85, 0.1]]
        case .still, .done: [:]
        }
    }

    /// Végigjátssza a próbát 30 kép/mp-cel; `nil` testhelyzet: a kamera nem lát senkit.
    private func play(_ limbs: (FoamTrial, Double) -> [Limb: SIMD2<Double>]?) -> FoamTrial {
        var trial = FoamTrial(stage: Self.stage)
        for frame in 0..<3600 where trial.result == nil {
            let time = Double(frame) / 30
            trial.add([limbs(trial, time).map { pose(time, $0) }], time: time)
        }
        return trial
    }

    // MARK: A menet

    @Test func aSorrendKezekPedalokAllas() {
        var seen: [String] = []
        let trial = play { trial, _ in
            let name = switch trial.step {
            case .ready(let limb): "kész \(limb)"
            case .follow(let limb, _): "követ \(limb)"
            case .pedal(let index, let side): "pedál \(index) \(side < 0 ? "bal" : "jobb")"
            case .still: "áll"
            case .done: "vége"
            }
            if seen.last != name { seen.append(name) }
            return obey(trial.step)
        }
        #expect(seen == ["kész leftHand", "követ leftHand", "kész rightHand", "követ rightHand", "kész leftFoot",
                         "pedál 0 bal", "pedál 1 jobb", "pedál 2 bal", "pedál 3 jobb", "pedál 4 bal", "pedál 5 jobb", "áll"])
        #expect(trial.step == .done)
    }

    @Test(arguments: [Limb.leftHand, .rightHand]) func aVezetoEgyenletesenMegyAzElerhetoReszen(limb: Limb) {
        let points = (0...270).map { FoamTrial.guide(limb, at: Double($0) / 270) }
        let speeds = zip(points, points.dropFirst()).map { length($1 - $0) * 30 }
        #expect(speeds.allSatisfy { (0.42...0.49).contains($0) })
        #expect(points.allSatisfy { abs($0.x) <= 0.55 + 1e-9 && (0.95 - 1e-9...1.65 + 1e-9).contains($0.y) })
        // Nincs tűhegyes forduló: képkockánként legfeljebb 45 fok.
        let steps = zip(points, points.dropFirst()).map { $1 - $0 }
        #expect(zip(steps, steps.dropFirst()).allSatisfy { ($0 * $1).sum() > 0.707 * length($0) * length($1) })
        // A saját oldalán kezdi.
        #expect(points[0].x * (limb == .leftHand ? -1 : 1) > 0.5)
    }

    // MARK: Mérések

    @Test func aPontosJatekosAtmegy() throws {
        var result = try #require(play { trial, _ in obey(trial.step) }.result)
        #expect(try #require(result.offset) < 0.03 && result.coverage > 0.95 && result.pedals == 6 && result.idleArea == 0)
        #expect(result.latency == nil && !result.isLatencyGood && !result.isGood)
        result.latency = 0.115
        #expect(result.isGood)
    }

    @Test func aKesoKezEltereseLatszik() throws {
        // 0,2 m-rel, azaz 0,43 mp-cel jár a vezető mögött.
        var past: [SIMD2<Double>] = []
        let trial = play { trial, _ in
            guard case .follow(let limb, let guide) = trial.step else {
                past = []
                return obey(trial.step)
            }
            past.append(guide)
            return [limb: past[max(0, past.count - 14)]]
        }
        let result = try #require(trial.result)
        #expect(try #require(result.offset) > 0.12 && !result.isOffsetGood)
        // Az út ettől még megtisztul.
        #expect(result.isCoverageGood)
    }

    @Test func akiNemKovetiAnnakNemTisztul() throws {
        let result = try #require(play { trial, _ in if case .pedal = trial.step { obey(trial.step) } else { [:] } }.result)
        #expect(result.coverage < 0.1 && !result.isCoverageGood && !result.isOffsetGood)
    }

    @Test func aMasikKezNemSegit() throws {
        let trial = play { trial, _ in
            if case .ready = trial.step { return [:] }
            guard case .follow(let limb, let guide) = trial.step else { return obey(trial.step) }
            return [limb == .leftHand ? .rightHand : .leftHand: guide]
        }
        #expect(try #require(trial.result).coverage < 0.1)
    }

    @Test(arguments: [(1, 5, true), (2, 4, false)]) func hatPedalbolOtEleg(skipped: Int, pressed: Int, isGood: Bool) throws {
        let trial = play { trial, _ in
            if case .pedal(let index, _) = trial.step, index < skipped { return [:] }
            return obey(trial.step)
        }
        let result = try #require(trial.result)
        #expect(result.pedals == pressed && result.arePedalsGood == isGood)
    }

    @Test func aRajtaAlloLabEgyszerSzamit() throws {
        let trial = play { trial, _ in
            if case .pedal = trial.step { return [.leftFoot: [-0.85, 0.1]] }
            return obey(trial.step)
        }
        #expect(try #require(trial.result).pedals == 1)
    }

    @Test func aFejFolottMozgoKezVeletlenulMos() throws {
        let trial = play { trial, time in
            if case .still = trial.step { return [.rightHand: [0.4 * sin(time * 2), 1.6]] }
            return obey(trial.step)
        }
        let result = try #require(trial.result)
        #expect(result.idleArea > 0.1 && !result.isIdleGood)
    }

    @Test func azAllasElejenLeengedettKezMegNemSzamit() throws {
        var started: Double?
        let trial = play { trial, time in
            guard case .still = trial.step else { return obey(trial.step) }
            let since = started ?? time
            started = since
            // Fél másodperc alatt engedi le.
            return [.rightHand: [0.2, max(0.85, 1.9 - (time - since) * 2.1)]]
        }
        #expect(try #require(trial.result).idleArea == 0)
    }

    // MARK: Kiesés

    @Test func kiesesKozbenAllAzOra() throws {
        var trial = FoamTrial(stage: Self.stage), time = 0.0
        func run(_ seconds: Double, seen: Bool) {
            for _ in 0..<Int((seconds * 30).rounded()) {
                trial.add([seen ? pose(time, obey(trial.step)) : nil], time: time)
                time += 1.0 / 30
            }
        }
        run(4, seen: true)
        guard case .follow(_, let before) = trial.step else { return #expect(Bool(false), "nem a vezetés megy") }
        run(60, seen: false)
        #expect(trial.unseen > 59)
        guard case .follow(_, let after) = trial.step else { return #expect(Bool(false), "a próba továbbment") }
        #expect(before == after && trial.result == nil)
        run(1, seen: true)
        #expect(trial.unseen == 0)
        guard case .follow(_, let later) = trial.step else { return #expect(Bool(false), "nem folytatódott") }
        #expect(later != before)
    }

    // MARK: Napló

    @Test func azEredmenybenCsakSzamVan() throws {
        let result = FoamTrialResult(offset: 0.08, coverage: 0.9, pedals: 5, idleArea: 0.02, latency: 0.1)
        let json = try #require(JSONSerialization.jsonObject(with: JSONEncoder().encode(result)) as? [String: Any])
        #expect(Set(json.keys) == ["offset", "coverage", "pedals", "idleArea", "latency"])
        #expect(json.values.allSatisfy { $0 is NSNumber })
        #expect(result.isGood)
    }

    @Test func aHatarokATervSzerintiek() {
        let good = FoamTrialResult(offset: 0.12, coverage: 0.85, pedals: 5, idleArea: 0.10, latency: 0.12)
        #expect(good.isGood)
        let weak = FoamTrialResult(offset: 0.121, coverage: 0.849, pedals: 4, idleArea: 0.101, latency: 0.121)
        #expect(!weak.isOffsetGood && !weak.isCoverageGood && !weak.arePedalsGood && !weak.isIdleGood && !weak.isLatencyGood)
    }

    @Test func aNaploHozzafuz() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: "habproba-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        let file = folder.appending(path: "Habparade/proba.json")
        for pedals in [4, 6] {
            try FoamTrialLog.append(FoamTrialResult(offset: nil, coverage: 0, pedals: pedals, idleArea: 0, latency: nil), to: file)
        }
        let entries = try #require(JSONSerialization.jsonObject(with: Data(contentsOf: file)) as? [[String: Any]])
        #expect(entries.compactMap { ($0["result"] as? [String: Any])?["pedals"] as? Int } == [4, 6])
        #expect(FoamTrialLog.defaultFile.path(percentEncoded: false).hasSuffix("Application Support/Habparade/proba.json"))
    }

    @Test func aSerultNaplotNemIrjaFelul() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: "habproba-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let file = folder.appending(path: "proba.json"), broken = Data("[{".utf8)
        try broken.write(to: file)
        #expect(throws: (any Error).self) {
            try FoamTrialLog.append(FoamTrialResult(offset: nil, coverage: 0, pedals: 0, idleArea: 0, latency: nil), to: file)
        }
        #expect(try Data(contentsOf: file) == broken)
    }
}
