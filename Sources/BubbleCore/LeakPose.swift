/// Egy testhelyzet lékjei a játékos figurájának világában. Kész pózokból dolgozunk, így a lékek egyszerre is elérhetők.
///
/// A határok a TV előtti mérésből jönnek: a rövidebb karú játékos keze 2,13 m-ig ér fel, ezért a legmagasabb lék
/// közepe 2,2 m-en van.
struct LeakPose: Equatable, Sendable {
    struct Spot: Equatable, Sendable {
        var x: Double, y: Double
        var isFoot: Bool
    }

    /// A tükörképek közös azonosítója: egymás után nem jöhetnek.
    var family: Int
    var spots: [Spot]

    var hasFeet: Bool { spots.contains(where: \.isFoot) }

    private static func hand(_ x: Double, _ y: Double) -> Spot { Spot(x: x, y: y, isFoot: false) }
    private static func foot(_ x: Double, _ y: Double) -> Spot { Spot(x: x, y: y, isFoot: true) }

    /// 1. hullám: kezek. 2.: kéz és láb együtt, guggolás. 3.: két kéz és láb, hajolás, terpesz.
    static let waves: [[LeakPose]] = {
        let shapes: [[[Spot]]] = [
            [
                [hand(0.55, 2.2)], [hand(1.05, 1.8)], [hand(1.05, 1.4)],
                [hand(-0.5, 2.2), hand(0.5, 2.2)], [hand(-1.0, 1.6), hand(1.0, 1.6)],
                [hand(0.5, 2.2), hand(-1.05, 1.45)], [hand(0.95, 2.0), hand(0.25, 1.7)],
                [hand(1.0, 0.8), hand(-0.5, 2.2)],
            ],
            [
                [hand(0.5, 2.2), foot(-0.85, 0.15)], [hand(1.0, 1.6), foot(-0.85, 0.15)],
                [hand(0.95, 1.7), foot(0.85, 0.3)], [hand(-0.95, 0.65), hand(0.95, 0.65)],
                [hand(0.95, 0.65), foot(-0.85, 0.12)], [foot(-0.75, 0.1), foot(0.75, 0.1)],
                [hand(0.25, 1.7), foot(0.8, 0.35)], [hand(0.5, 2.2), foot(0.9, 0.2)],
            ],
            [
                [hand(-0.5, 2.2), hand(0.5, 2.2), foot(0.85, 0.15)], [hand(-1.0, 1.6), hand(1.0, 1.6), foot(0.85, 0.15)],
                [hand(0.75, 2.1), hand(-1.05, 1.4), foot(-0.85, 0.2)], [hand(1.15, 1.6), hand(0.65, 2.15)],
                [hand(0.95, 0.7), hand(-0.5, 2.2), foot(-0.85, 0.15)], [foot(-0.75, 0.1), foot(0.75, 0.1), hand(0.5, 2.2)],
                [hand(0.25, 1.7), hand(1.0, 1.6), foot(-0.85, 0.2)], [hand(-0.9, 2.0), hand(0.9, 2.0), foot(0.8, 0.1)],
            ],
        ]
        return shapes.enumerated().map { wave, poses in
            poses.enumerated().flatMap { i, spots -> [LeakPose] in
                let pose = LeakPose(family: wave * 100 + i, spots: spots)
                let mirror = LeakPose(family: pose.family, spots: spots.map { Spot(x: -$0.x, y: $0.y, isFoot: $0.isFoot) })
                let isSymmetric = mirror.spots.allSatisfy(pose.spots.contains)
                return isSymmetric ? [pose] : [pose, mirror]
            }
        }
    }()
}
