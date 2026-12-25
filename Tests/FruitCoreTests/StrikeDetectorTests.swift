import BeatCore
import Testing
@testable import FruitCore

@Suite struct StrikeDetectorTests {
    /// Egy játékos a színpad közepén; a képen 1 egység 3,6 méter.
    private static let stage = StageMap(spaces: [BodySpace(torso: 0.2, hipHeight: 0.4, homeX: 0.6)])

    /// A test `body`, a jobb kéz és láb ezen felül `hand`, illetve `foot` méterrel mozdul el.
    private func pose(_ time: Double, body: SIMD2<Double> = [0, 0], hand: SIMD2<Double> = [0, 0],
                      foot: SIMD2<Double> = [0, 0]) -> BodyPose {
        func image(_ base: SIMD2<Double>, _ meters: SIMD2<Double>) -> SIMD2<Double> { base + (body + meters) / 3.6 }
        return BodyPose(time: time, points: [
            .root: image([0.6, 0.4], [0, 0]), .neck: image([0.6, 0.6], [0, 0]),
            .rightWrist: image([0.7, 0.45], hand), .rightAnkle: image([0.65, 0.15], foot),
        ])
    }

    /// 30 kép/mp; a `skip` időközben a kamera nem lát senkit.
    private func run(seconds: Double = 0.5, skip: Range<Double>? = nil,
                     _ pose: (Double) -> BodyPose) -> [Strike] {
        var detector = StrikeDetector(stage: Self.stage)
        return (0...Int((seconds * 30).rounded())).flatMap { frame -> [Strike] in
            let time = Double(frame) / 30
            return detector.add([skip?.contains(time) == true ? nil : pose(time)], time: time)
        }
    }

    private func wrist(_ pose: BodyPose) -> SIMD2<Double> { Self.stage.limbs(of: pose, player: 0)[.rightHand]! }

    @Test func aGyorsKezUt() throws {
        let strikes = run { pose($0, hand: [3 * $0, 0]) }
        let first = try #require(strikes.first)
        #expect(strikes.allSatisfy { $0.limb == .rightHand && $0.player == 0 && abs($0.speed - 3) < 1e-6 })
        // A szakaszok a mozdulat elejétől a végéig hézag nélkül követik egymást.
        #expect(length(first.from - wrist(pose(0))) < 1e-9)
        #expect(zip(strikes, strikes.dropFirst()).allSatisfy { length($0.to - $1.from) < 1e-9 })
        #expect(length(strikes.last!.to - wrist(pose(0.5, hand: [1.5, 0]))) < 1e-9)
    }

    @Test func aLassuKezNemUt() {
        #expect(run { pose($0, hand: [$0, 0]) }.isEmpty)
    }

    @Test func aGyorsLabRug() {
        let strikes = run { pose($0, foot: [2 * $0, 0]) }
        #expect(!strikes.isEmpty)
        #expect(strikes.allSatisfy { $0.limb == .rightFoot })
    }

    @Test func aSetaNemUtes() {
        #expect(run(seconds: 1) { pose($0, body: [1.5 * $0, 0]) }.isEmpty)
    }

    @Test func azUgrasNemUtes() {
        #expect(run(seconds: 0.6) { pose($0, body: [0, max(0, 3 * $0 - 5 * $0 * $0)]) }.isEmpty)
    }

    @Test func aKetTizedesKiesestAthidalja() throws {
        // Az utolsó látott kép 0,1 mp-nél, a következő 0,3 mp-nél van.
        let strikes = run(skip: 0.11..<0.29) { pose($0, hand: [3 * $0, 0]) }
        let after = try #require(strikes.first { $0.time > 0.29 })
        #expect(abs(after.time - 0.3) < 1e-9)
        #expect(length(after.from - wrist(pose(0.1, hand: [0.3, 0]))) < 1e-9)
        #expect(abs(after.speed - 3) < 1e-6)
    }

    @Test func hosszuKiesesUtanUjrakezdi() {
        // 0,4 mp alatt a kéz máshová került: ebből nem lehet ütés, az utána jövő gyors mozdulatból igen.
        let strikes = run(seconds: 1, skip: 0.11..<0.49) { pose($0, hand: [$0 < 0.45 ? 0 : 1.5 + max(0, $0 - 0.7) * 3, 0]) }
        #expect(!strikes.isEmpty)
        #expect(strikes.allSatisfy { $0.time > 0.7 })
    }

    @Test func azUtKozbenErintettGyumolcsIsTalalat() {
        // Képkockánként 0,4 m: a gyümölcs két kép között, félúton van.
        let strikes = run { pose($0, hand: [12 * $0, 0]) }
        let center = (wrist(pose(0, hand: [1.2, 0])) + wrist(pose(0, hand: [1.6, 0]))) / 2
        #expect(strikes.allSatisfy { length($0.from - center) > 0.13 && length($0.to - center) > 0.13 })
        #expect(strikes.count { $0.hits(center, radius: 0.05) } == 1)
        #expect(!strikes.contains { $0.hits(center + [0, 0.14], radius: 0.05) })
    }

    /// Csípő nélkül a nyak lenne a viszonyítási pont, és az álló kéz is ütésnek látszana.
    @Test func aCsipoElveszteseNemUtes() {
        #expect(run { time in
            var result = pose(time)
            if time > 0.2 && time < 0.3 { result.points[.root] = nil }
            return result
        }.isEmpty)
    }

    /// Könyök nélkül a kézvég a csuklóra ugrik (7 cm): a követés legelején sem lehet ütés.
    @Test func aKovetesElejenEltunoKonyokNemUtes() {
        #expect(run { time in
            var result = pose(time)
            if Int((time * 30).rounded()) != 1 { result.points[.rightElbow] = result[.rightWrist]! - [0.28 / 3.6, 0] }
            return result
        }.isEmpty)
    }

    /// Két kimaradt kép (a 6. és a 7.) utáni első, illetve második képen zajos a csukló és a boka.
    @Test(arguments: [8, 9], [0.05, 0.06, 0.07]) func aKiesesUtaniZajNemUtes(noisy: Int, noise: Double) {
        #expect(run(skip: 0.19..<0.24) { time in
            let jump: SIMD2<Double> = Int((time * 30).rounded()) == noisy ? [noise, 0] : [0, 0]
            // A lábnál 5 cm egy képkocka alatt már éppen a küszöb.
            return pose(time, hand: jump, foot: jump)
        }.isEmpty)
    }

    @Test func aHianyzoJatekosNemCsusztatjaElAzIndexet() {
        let spaces = [0.6, 1.4].map { BodySpace(torso: 0.2, hipHeight: 0.4, homeX: $0) }
        for present in 0...1 {
            var detector = StrikeDetector(stage: StageMap(spaces: spaces))
            let strikes = (0...15).flatMap { frame -> [Strike] in
                let time = Double(frame) / 30
                var poses: [BodyPose?] = [nil, nil]
                poses[present] = pose(time, hand: [3 * time, 0])
                return detector.add(poses, time: time)
            }
            #expect(!strikes.isEmpty)
            #expect(strikes.allSatisfy { $0.player == present && $0.limb == .rightHand })
        }
    }

    /// Közelebb lépve a kamera képén az egész test megnő.
    @Test func aKozelebbLepesNemUtes() {
        #expect(run(seconds: 1) { time in
            var result = pose(time)
            result.points = result.points.mapValues { [0.6, 0.5] + ($0 - [0.6, 0.5]) * (1 + 0.5 * time) }
            return result
        }.isEmpty)
    }
}
