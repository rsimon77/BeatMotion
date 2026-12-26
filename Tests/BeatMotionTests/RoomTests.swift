import CoreGraphics
import Foundation
import simd
import SolidKit
import Testing
@testable import FoamParade

@Suite struct RoomTests {
    /// Egy pillanat, amelyben a kéz lassan jár, ahogy a játékban is.
    private static func moment(_ time: Double, hand: Bool = true, party: Float = 0, calm: Bool = false) -> RoomMoment {
        RoomMoment(time: time, focus: hand ? [Float(0.8 * sin(time * 0.8)), Float(1.3 + 0.5 * cos(time * 0.6)), 0] : [0, 1.3, 0],
                   attention: hand ? 1 : 0, party: party, isCalm: calm)
    }

    /// A legnagyobb elmozdulás m-ben két állás között.
    private static func step(_ a: [SolidInstance], _ b: [SolidInstance]) -> Float { zip(a, b).map { distance($0.model.place, $1.model.place) }.max() ?? 0 }

    @Test(arguments: RoomKind.allCases) func aSzobaMozog(_ kind: RoomKind) {
        let a = kind.room.pose(Self.moment(3, hand: false)), b = kind.room.pose(Self.moment(4.3, hand: false))
        let moved = zip(a, b).count { $0.model != $1.model }
        #expect(moved >= 5, "\(kind.title): csak \(moved) darab mozog")
    }

    /// Egy darab sem ugrik, nem pördül át és nem villan két képkocka között; a jelenetek ismétlődésekor sem.
    @Test(arguments: RoomKind.allCases) func aSzobaFolytonos(_ kind: RoomKind) {
        for (hand, party) in [(true, Float(0)), (false, 0), (true, 1)] {
            var last = kind.room.pose(Self.moment(0, hand: hand, party: party))
            for frame in 1...(125 * 60) {
                let time = Double(frame) / 60, next = kind.room.pose(Self.moment(time, hand: hand, party: party))
                #expect(next.map(\.part) == last.map(\.part), "\(kind.title): \(time) mp-nél más darabok vannak")
                for (i, (a, b)) in zip(last, next).enumerated() {
                    let jump = distance(a.model.place, b.model.place), glow = abs(a.tint.w - b.tint.w)
                    let turn = max(distance(a.model.columns.0, b.model.columns.0), distance(a.model.columns.1, b.model.columns.1))
                    guard jump > 0.1 || turn > 0.6 || glow > 0.12 || !jump.isFinite || !turn.isFinite else { continue }
                    Issue.record("\(kind.title): a(z) \(b.part). darab (\(i). példány) \(time) mp-nél ugrik: \(jump) m, fordulás \(turn), fény \(glow)")
                    return
                }
                last = next
            }
        }
    }

    @Test(arguments: RoomKind.allCases) func aSzobaKiferAPufferben(_ kind: RoomKind) {
        let parts = kind.room.parts(), pose = kind.room.pose(Self.moment(5, party: 1))
        #expect(pose.count < 900)
        #expect(pose.allSatisfy { parts.indices.contains($0.part) })
        #expect(pose.first?.part == 0 && pose.first?.model == matrix_identity_float4x4)
        let triangles = pose.reduce(0) { $0 + parts[$1.part].mesh.indices.count / 3 * (parts[$1.part].fur > 0 ? 15 : 1) }
        #expect(triangles < 2_500_000, "\(kind.title): \(triangles) háromszög")
        #expect(kind.room.look.lights.count <= 4)
        for (i, part) in parts.enumerated() {
            #expect(!part.mesh.indices.isEmpty, "\(kind.title): a(z) \(i). darab üres")
            #expect(part.mesh.vertices.allSatisfy { ($0.position.x + $0.position.y + $0.position.z + $0.normal.x + $0.normal.y + $0.normal.z).isFinite })
        }
        // Az üvegen semmi nem lóg ki az utcára.
        #expect(parts[0].mesh.vertices.allSatisfy { $0.position.z < 0.15 })
    }

    @Test(arguments: RoomKind.allCases) func csokkentettMozgasnalNyugodtabb(_ kind: RoomKind) {
        func path(_ calm: Bool) -> Float {
            (0..<900).reduce(0) { sum, i in
                let t = Double(i) / 30
                return sum + Self.step(kind.room.pose(Self.moment(t, hand: false, calm: calm)), kind.room.pose(Self.moment(t + 1.0 / 30, hand: false, calm: calm)))
            }
        }
        #expect(path(true) <= path(false))
    }
}
