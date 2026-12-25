import BeatCore
@testable import BubbleDiver
import MotionKit
import Testing

struct PlayerOutlinesTests {
    private func pose(_ x: Double, _ time: Double) -> BodyPose {
        BodyPose(time: time, points: BodyShape.standing(x: x, floor: 0.05, height: 0.8).points)
    }

    /// Széles „kabát”, hogy a maszk megkülönböztethető legyen a testhelyzetből rajzolt alaktól.
    private func coat(_ x: Double, half: Double = 0.3) -> Outline {
        Outline(loops: [[[x - half, 0.02], [x + half, 0.02], [x + half, 0.95], [x - half, 0.95]]])
    }

    private func width(_ outline: Outline?) -> Double {
        let xs = outline?.loops.first?.map(\.x) ?? []
        return (xs.max() ?? 0) - (xs.min() ?? 0)
    }

    @Test func aKesveErkezoMaszkAFrissTesthelyzethezIgazodik() throws {
        var outlines = PlayerOutlines()
        outlines.update([pose(0.8, 1)], found: [], frame: nil, time: 1)
        #expect(width(outlines.current[0]) < 0.5)
        // A maszk az 1. pillanatról szól, a játékos közben arrébb lépett.
        outlines.update([pose(0.9, 1.1)], found: [], frame: SilhouetteFrame(time: 1, aspect: 1.78, outlines: [coat(0.8)]), time: 1.1)
        let xs = try #require(outlines.current[0]?.loops.first).map(\.x)
        #expect(abs(xs.min()! - 0.636) < 0.03 && abs(xs.max()! - 1.164) < 0.03)
    }

    @Test func regiMaszkHelyettEmberalakLatszik() {
        var outlines = PlayerOutlines()
        outlines.update([pose(0.8, 1)], found: [], frame: SilhouetteFrame(time: 1, aspect: 1.78, outlines: [coat(0.8)]), time: 1)
        #expect(abs(width(outlines.current[0]) - 0.528) < 0.05)
        outlines.update([pose(0.8, 2.5)], found: [], frame: nil, time: 2.5)
        #expect(width(outlines.current[0]) < 0.5 && outlines.current[0]?.loops.isEmpty == false)
        outlines.update([nil], found: [], frame: nil, time: 2.6)
        #expect(outlines.current[0] == nil)
    }

    @Test func osszeeroJatekosokMegosztoznakAMaszkon() throws {
        var outlines = PlayerOutlines()
        let both = Outline(loops: [Contour.resample(coat(0.8, half: 0.45).loops[0], count: 400)])
        outlines.update([pose(0.6, 1), pose(1.0, 1)], found: [], frame: SilhouetteFrame(time: 1, aspect: 1.78, outlines: [both]), time: 1)
        let left = try #require(outlines.current[0]?.loops.first).map(\.x), right = try #require(outlines.current[1]?.loops.first).map(\.x)
        #expect(left.max()! < 0.9 && left.min()! < 0.4)
        #expect(right.min()! > 0.7 && right.max()! > 1.2)
    }

    @Test func helycsereUtanNemMaradMasKorvonala() {
        var outlines = PlayerOutlines()
        outlines.update([pose(0.5, 1)], found: [], frame: SilhouetteFrame(time: 1, aspect: 1.78, outlines: [coat(0.5)]), time: 1)
        outlines.update([pose(1.2, 1.03)], found: [], frame: nil, time: 1.03)
        #expect(width(outlines.current[0]) < 0.5)
    }
}
