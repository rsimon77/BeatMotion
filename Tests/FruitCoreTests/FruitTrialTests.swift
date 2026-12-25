import BeatCore
import Foundation
import Testing
@testable import FruitCore

/// Bábu a kamerapróbához: a képe maga a színpad (egy egység egy méter).
private struct Puppet {
    static let stage = StageMap(spaces: [BodySpace(torso: 0.72, hipHeight: 1.12, homeX: 0)])
    static let rest: [Limb: SIMD2<Double>] = [
        .leftHand: [-0.45, 0.95], .rightHand: [0.45, 0.95], .leftFoot: [-0.2, 0.09], .rightFoot: [0.2, 0.09],
    ]

    var trial = FruitTrial(stage: stage)
    var time = 0.0
    var body = 0.0
    var limbs = rest
    /// A kamera nem látja ezeket.
    var hidden: Set<Limb> = []
    var isAway = false

    mutating func frame() {
        time += 1.0 / 30
        var points: [Joint: SIMD2<Double>] = [.root: [body, 1.12], .neck: [body, 1.84]]
        for (limb, point) in limbs where !hidden.contains(limb) { points[limb.joint] = point + [body, 0] }
        trial.add([isAway ? nil : BodyPose(time: time, points: points)], time: time)
    }

    mutating func wait(_ seconds: Double) {
        for _ in 0..<Int((seconds * 30).rounded()) { frame() }
    }

    /// A végtag egyenletesen a `point` helyre megy.
    mutating func move(_ limb: Limb, to point: SIMD2<Double>, speed: Double) {
        let from = limbs[limb]!, way = point - from
        let count = max(1, Int((length(way) / speed * 30).rounded(.up)))
        for i in 1...count {
            limbs[limb] = from + way * (Double(i) / Double(count))
            frame()
        }
    }

    var request: FruitTrial.Request? {
        if case .request(let request) = trial.step { request } else { nil }
    }

    var isWalking: Bool {
        if case .walk(let walk) = trial.step { !walk.isSettling } else { false }
    }

    /// A felkészülést kivárja; a séta előtt `nil`.
    mutating func next() -> FruitTrial.Request? {
        while request == nil {
            if case .walk = trial.step { return nil }
            if trial.result != nil { return nil }
            frame()
        }
        return request
    }

    /// Lassan a cél alá megy, onnan gyorsan átlendül rajta, aztán lassan vissza.
    mutating func strike(_ request: FruitTrial.Request, limb: Limb? = nil, speed: Double = 4) {
        let limb = limb ?? request.limb
        move(limb, to: request.target - [0, 0.35], speed: 0.9)
        move(limb, to: request.target + [0, 0.35], speed: speed)
        move(limb, to: Self.rest[limb]!, speed: 0.9)
    }

    /// Végigmegy a kéréseken; a `skip` sorszámúakat hagyja lejárni.
    mutating func answer(skip: Set<Int> = []) {
        while let request = next() {
            if skip.contains(request.index) {
                while self.request?.index == request.index { frame() }
            } else {
                strike(request)
            }
        }
    }

    mutating func startWalk() {
        while !isWalking { frame() }
    }

    mutating func finish() {
        while trial.result == nil { frame() }
    }
}

@Suite struct FruitTrialTests {
    @Test func aKeresekSorban() {
        var puppet = Puppet()
        var asked: [Limb: Int] = [:]
        while let request = puppet.next() {
            #expect(request.index == asked.values.reduce(0, +))
            asked[request.limb, default: 0] += 1
            // A bal végtag célja a bal oldalon van, mint a játékban.
            #expect((request.target.x < 0) == (request.limb == .leftHand || request.limb == .leftFoot))
            while puppet.request?.index == request.index { puppet.frame() }
        }
        #expect(asked == [.leftHand: 8, .rightHand: 8, .leftFoot: 6, .rightFoot: 6])
    }

    @Test func aJoProbaAtmegy() throws {
        var puppet = Puppet()
        puppet.frame()
        puppet.answer()
        puppet.finish()
        let perfect = try #require(puppet.trial.result)
        #expect(perfect.hands.found == 16 && perfect.feet.found == 12 && perfect.falseHits == 0 && perfect.isGood)

        // 14/16 szelés, 11/12 rúgás és egy téves ütés még átmegy.
        var good = Puppet()
        good.frame()
        good.answer(skip: [0, 1, 16])
        good.startWalk()
        good.move(.rightHand, to: [0.45, 1.6], speed: 4)
        good.finish()
        let result = try #require(good.trial.result)
        #expect(result.hands.asked == 16 && result.hands.found == 14 && result.feet.found == 11)
        #expect(result.falseHits == 1 && result.isGood)

        var weak = Puppet()
        weak.frame()
        weak.answer(skip: [16, 17])
        weak.finish()
        #expect(weak.trial.result?.feet.found == 10 && weak.trial.result?.isGood == false)
    }

    @Test func aSetaKozbeniUtesTeves() throws {
        var puppet = Puppet()
        puppet.frame()
        puppet.answer()
        puppet.startWalk()
        // A séta maga nem ütés.
        for _ in 0..<30 {
            puppet.body += 0.03
            puppet.frame()
        }
        // Egy hosszú, több képkockás lendület egynek számít.
        puppet.move(.rightHand, to: [0.45, 2.3], speed: 3)
        puppet.wait(0.6)
        puppet.move(.leftFoot, to: [-0.9, 0.5], speed: 3)
        puppet.finish()
        let result = try #require(puppet.trial.result)
        #expect(result.falseHits == 2 && !result.isGood)
    }

    @Test func aNagySebessegBekerulAzEredmenybe() throws {
        var puppet = Puppet()
        let firstNext = puppet.next()
        let first = try #require(firstNext)
        // 0,7 m négy képkocka alatt: 5,25 m/s.
        puppet.strike(first, speed: 6)
        // A küszöb alatti mozdulat sebessége is látszik (0,7 m tizenhat képkocka alatt).
        let secondNext = puppet.next()
        let second = try #require(secondNext)
        puppet.strike(second, speed: 1.4)
        puppet.finish()
        let result = try #require(puppet.trial.result)
        let fast = result[first.limb], slow = result[second.limb]
        #expect(abs(fast.maxSpeed - 5.25) < 0.01 && fast.found == 1)
        #expect(abs(slow.maxSpeed - 1.3125) < 0.01 && slow.found == 0)
    }

    @Test func azEredmenybenCsakSzamVan() throws {
        var puppet = Puppet()
        puppet.frame()
        puppet.finish()
        let result = try #require(puppet.trial.result)
        let file = FileManager.default.temporaryDirectory.appending(path: "proba-\(UUID().uuidString)/proba.json")
        defer { try? FileManager.default.removeItem(at: file.deletingLastPathComponent()) }
        try FruitTrialLog.append(result, to: file)
        try FruitTrialLog.append(result, to: file)

        func leaves(_ value: Any) -> [Any] {
            if let array = value as? [Any] { return array.flatMap(leaves) }
            if let object = value as? [String: Any] { return object.values.flatMap(leaves) }
            return [value]
        }
        let saved = try JSONSerialization.jsonObject(with: Data(contentsOf: file))
        #expect((saved as? [Any])?.count == 2)
        #expect(leaves(saved).count > 30)
        #expect(leaves(saved).allSatisfy { ($0 as? NSNumber).map { CFGetTypeID($0) != CFBooleanGetTypeID() } ?? false })
    }

    @Test func aKeresHaromMasodpercUtanLejar() {
        var puppet = Puppet()
        puppet.wait(4.9)
        #expect(puppet.request?.index == 0)
        puppet.wait(0.2)
        #expect(puppet.request?.index == 1 && puppet.trial.lastHit == nil)
    }

    @Test func azElsoKeresElottEsLabraValtaskorFelkeszules() throws {
        var puppet = Puppet()
        puppet.frame()
        // Még nincs kérés: a gyors mozdulat sem számít, és a 3 mp nem telik.
        #expect(puppet.request == nil)
        puppet.move(.leftHand, to: [-0.55, 1.75], speed: 5)
        puppet.move(.leftHand, to: Puppet.rest[.leftHand]!, speed: 2)
        #expect(puppet.request == nil && puppet.trial.lastHit == nil)
        let firstNext = puppet.next()
        let first = try #require(firstNext)
        #expect(first.index == 0 && abs(puppet.time - 2) < 0.1)

        // A tizenhat kezes kérés lejár; a lábas előtt újra felkészülés jön.
        while puppet.request != nil { puppet.frame() }
        #expect(puppet.request == nil)
        let start = puppet.time
        puppet.move(.leftFoot, to: [-0.5, 0.55], speed: 4)
        puppet.move(.leftFoot, to: Puppet.rest[.leftFoot]!, speed: 1)
        #expect(puppet.request == nil && puppet.trial.lastHit == nil)
        let footNext = puppet.next()
        let foot = try #require(footNext)
        #expect(foot.index == 16 && foot.limb == .leftFoot && abs(puppet.time - start - 2) < 0.1)
    }

    @Test func aMasikVegtagNemSzamit() throws {
        var puppet = Puppet()
        let requestNext = puppet.next()
        let request = try #require(requestNext)
        puppet.strike(request, limb: .rightHand)
        #expect(puppet.request?.index == 0 && request.limb == .leftHand)
        puppet.strike(request)
        #expect(puppet.request?.index == 1 && puppet.trial.lastHit?.limb == .leftHand)
    }

    @Test func haNemLatszikMegallAzOra() {
        var puppet = Puppet()
        puppet.wait(4)
        puppet.isAway = true
        puppet.wait(5)
        #expect(puppet.request?.index == 0 && puppet.trial.unseen > 4.9)
        puppet.isAway = false
        puppet.wait(0.8)
        #expect(puppet.request?.index == 0 && puppet.trial.unseen == 0)
        puppet.wait(0.4)
        #expect(puppet.request?.index == 1)

        puppet.startWalk()
        puppet.isAway = true
        puppet.wait(20)
        #expect(puppet.trial.result == nil)
        puppet.isAway = false
        puppet.wait(10.2)
        #expect(puppet.trial.result != nil)
    }

    @Test func aLeghosszabbKiesesMerve() throws {
        var puppet = Puppet()
        puppet.wait(2.5)
        puppet.hidden = [.leftHand]
        puppet.wait(0.4)
        puppet.hidden = []
        puppet.wait(0.2)
        puppet.hidden = [.leftHand]
        puppet.wait(0.2)
        puppet.hidden = []
        puppet.finish()
        let result = try #require(puppet.trial.result)
        #expect(abs(result[.leftHand].longestGap - 0.4) < 0.01)
        #expect(result[.rightHand].longestGap == 0)
    }
}
