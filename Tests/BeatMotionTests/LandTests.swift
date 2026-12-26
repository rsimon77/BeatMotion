import Foundation
@testable import FruitStorm
import simd
import SolidKit
import Testing

@Suite struct LandTests {
    private static func moment(_ time: Double, fruit: Bool = true, mood: Float = 0, calm: Bool = false) -> LandMoment {
        LandMoment(time: time, mood: mood, focus: fruit ? [Float(1.2 * sin(time * 0.9)), Float(1.6 + 0.6 * cos(time * 0.7)), 0] : [0, 1.6, 0],
                   attention: fruit ? 1 : 0, isCalm: calm)
    }

    @Test(arguments: FruitPlace.allCases) func aTajMozog(_ place: FruitPlace) {
        let a = place.land.pose(Self.moment(3, fruit: false)), b = place.land.pose(Self.moment(4.3, fruit: false))
        #expect(zip(a, b).count { $0.model != $1.model } >= 5, "\(place.title)")
    }

    /// Egy darab sem ugrik, nem pördül át és nem villan két képkocka között; a jelenetek ismétlődésekor sem. A távoli elemek arányosan többet mozdulhatnak.
    @Test(arguments: FruitPlace.allCases) func aTajFolytonos(_ place: FruitPlace) {
        for fruit in [true, false] {
            var last = place.land.pose(Self.moment(0, fruit: fruit))
            for frame in 1...(125 * 60) {
                let time = Double(frame) / 60, next = place.land.pose(Self.moment(time, fruit: fruit))
                #expect(next.map(\.part) == last.map(\.part), "\(place.title): \(time) mp-nél más darabok vannak")
                for (i, (a, b)) in zip(last, next).enumerated() {
                    let size = max(1, length(b.model.columns.0)), limit = 0.1 * max(1, (6 - b.model.place.z) / 6)
                    let jump = distance(a.model.place, b.model.place), glow = abs(a.tint.w - b.tint.w)
                    let turn = max(distance(a.model.columns.0, b.model.columns.0), distance(a.model.columns.1, b.model.columns.1)) / size
                    guard jump > limit || turn > 0.6 || glow > 0.12 || !jump.isFinite || !turn.isFinite else { continue }
                    Issue.record("\(place.title): a(z) \(b.part). darab (\(i). példány) \(time) mp-nél ugrik: \(jump) m, fordulás \(turn), fény \(glow)")
                    return
                }
                last = next
            }
        }
    }

    @Test(arguments: FruitPlace.allCases) func aTajKiferAPufferben(_ place: FruitPlace) {
        let parts = place.land.parts(), pose = place.land.pose(Self.moment(5))
        #expect(pose.count < 1500)
        #expect(pose.allSatisfy { parts.indices.contains($0.part) })
        #expect(pose.first?.part == 0 && pose.first?.model == matrix_identity_float4x4)
        let triangles = pose.reduce(0) { $0 + parts[$1.part].mesh.indices.count / 3 * (parts[$1.part].fur > 0 ? 15 : 1) }
        #expect(triangles < 2_500_000, "\(place.title): \(triangles) háromszög")
        for (i, part) in parts.enumerated() {
            #expect(!part.mesh.indices.isEmpty, "\(place.title): a(z) \(i). darab üres")
            #expect(part.mesh.vertices.allSatisfy { ($0.position.x + $0.position.y + $0.position.z + $0.normal.x + $0.normal.y + $0.normal.z).isFinite })
        }
        for mood in [Float(0), 0.5, 1] { #expect(place.land.look(mood).lights.count <= 4) }
    }

    /// Középen, ahol a gyerekek állnak és a gyümölcsök repülnek, a szereplők nem jönnek a játékosok elé.
    @Test(arguments: FruitPlace.allCases) func aJatekosokElottNincsSemmi(_ place: FruitPlace) {
        for i in 0..<250 {
            for item in place.land.pose(Self.moment(Double(i) / 2)).dropFirst() {
                let p = item.model.place
                #expect(!(abs(p.x) < 1.2 && p.z > -0.5 && p.y > 0.15 && length(item.model.columns.0) > 0.01), "\(place.title): \(item.part). darab \(Double(i) / 2) mp-nél")
            }
        }
    }

    @Test(arguments: FruitPlace.allCases) func csokkentettMozgasnalNyugodtabb(_ place: FruitPlace) {
        func path(_ calm: Bool) -> Float {
            (0..<900).reduce(0) { sum, i in
                let t = Double(i) / 30
                let a = place.land.pose(Self.moment(t, fruit: false, calm: calm)), b = place.land.pose(Self.moment(t + 1.0 / 30, fruit: false, calm: calm))
                return sum + zip(a, b).reduce(0) { $0 + distance($1.0.model.place, $1.1.model.place) }
            }
        }
        #expect(path(true) <= path(false))
    }
}
