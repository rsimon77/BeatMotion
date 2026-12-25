import Testing
@testable import BeatCore

@Suite struct BeatLightsTests {
    private func grid(_ bpm: Double) -> BeatGrid { BeatGrid(bpm: bpm, anchors: [0], confidence: 1) }

    private func lights(_ time: Double, _ bpm: Double = 120, hits: [SectionFollower.Hit] = [], loudness: Double? = 1,
                        section: MusicSection = .intense, isCalm: Bool = false) -> BeatLights {
        .at(time: time, grid: grid(bpm), hits: hits, loudness: loudness, section: section, isCalm: isCalm)
    }

    /// Hány felvillanás indul a legsűrűbb egy másodpercben.
    private func mostPerSecond(_ values: [Double]) -> Int {
        var starts: [Int] = []
        for i in 1..<values.count - 1 where values[i] > values[i - 1] && values[i] >= values[i + 1] { starts.append(i) }
        return starts.indices.map { i in starts[i...].prefix { $0 - starts[i] < 999 }.count }.max() ?? 0
    }

    @Test(arguments: (60...220).map(Double.init))
    func masodpercenkentLegfeljebbHaromVillanas(bpm: Double) {
        // sűrű pergő: tizedmásodpercenként egy magas ütés
        let hits = (0..<80).map { SectionFollower.Hit(time: Double($0) * 0.1, isLow: false, isHigh: true) }
        let all = (0..<8000).map { lights(Double($0) / 1000, bpm, hits: hits) }
        #expect(mostPerSecond(all.map(\.kick)) <= 3)
        #expect(mostPerSecond(all.map(\.bar)) <= 3)
        #expect(mostPerSecond(all.map(\.snare)) <= 3)
    }

    @Test(arguments: [60.0, 128, 180, 200, 220])
    func aFelfutasLegalabb60ms(bpm: Double) {
        let hits = [SectionFollower.Hit(time: 1, isLow: false, isHigh: true)]
        let all = (0..<4000).map { lights(Double($0) / 1000, bpm, hits: hits) }
        for values in [all.map(\.kick), all.map(\.bar), all.map(\.snare)] {
            // 1 ms alatt legfeljebb a 60 ms-os, lágy indulású felfutás meredeksége
            for (a, b) in zip(values, values.dropFirst()) { #expect(b - a <= 1.5 / 60 + 1e-9) }
        }
    }

    @Test func aCsucsAzUtesenVan() {
        #expect(lights(2).kick == 1)
        #expect(lights(2).bar == 1)
        #expect(lights(2.5).kick < 1)
        #expect(lights(2.5).bar == 0)
        #expect(lights(2 - 0.061).kick == 0)
        #expect(lights(2 + 0.261).kick == 0)
    }

    @Test func csendbenAll() {
        let hits = [SectionFollower.Hit(time: 1, isLow: true, isHigh: true)]
        for time in stride(from: 0.0, to: 4, by: 0.03) { #expect(lights(time, hits: hits, loudness: 0) == .off) }
    }

    @Test func hallgatasNelkulIsVanRitmus() {
        #expect(lights(2, loudness: nil).kick > 0.5)
    }

    @Test func mozgasCsokkentesnelHarmadAkkora() {
        let hits = [SectionFollower.Hit(time: 1.94, isLow: false, isHigh: true)]
        for time in [2.0, 2.1, 2.7] {
            let full = lights(time, hits: hits), calm = lights(time, hits: hits, isCalm: true)
            #expect(abs(calm.kick - full.kick / 3) < 1e-9)
            #expect(abs(calm.bar - full.bar / 3) < 1e-9)
            #expect(abs(calm.snare - full.snare / 3) < 1e-9)
            for (a, b) in zip(calm.levels, full.levels) { #expect(abs(a - b / 3) < 1e-9) }
            #expect(calm.wave == 0)
        }
        #expect(lights(2.7).wave > 0)
    }
}
