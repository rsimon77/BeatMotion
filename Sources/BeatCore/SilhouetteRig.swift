import Foundation

/// Egy maszkból kapott körvonal a hozzá tartozó csontvázhoz kötve.
///
/// A maszk ritkábban készül el és később, mint a testhelyzet. A körvonal pontjai ezért a közeli csontokkal
/// együtt mozognak tovább, így a sziluett keze ott van, ahol a játékosé.
public struct SilhouetteRig: Sendable {
    private struct Bond: Sendable {
        var bone: Int
        var weight: Double
        /// Helye a csont mentén: `ratio` a csonton belül, `over` a végein túl (az elején negatív).
        var ratio: Double, over: Double
        var side: Double
    }

    private static let bones = Joint.bones
    private let pose: BodyPose
    private let loops: [[[Bond]]]

    public init(_ outline: Outline, pose: BodyPose) {
        self.pose = pose
        let soft = (pose.torso ?? 0.2) * 0.12
        let present = Self.bones.indices.compactMap { i -> (Int, SIMD2<Double>, SIMD2<Double>)? in
            guard let a = pose[Self.bones[i].0], let b = pose[Self.bones[i].1] else { return nil }
            return (i, a, b)
        }
        loops = outline.loops.map { loop in
            loop.map { p in
                let near = present.map { distance(p, segment: $0.1, $0.2) }, least = near.min() ?? 0
                var bonds: [Bond] = []
                for (bone, gap) in zip(present, near) where gap - least < soft * 5 {
                    let along = bone.2 - bone.1, length = max(1e-6, distance(bone.1, bone.2)), dir = along / length, q = p - bone.1
                    let u = q.x * dir.x + q.y * dir.y, inside = min(length, max(0, u))
                    bonds.append(Bond(bone: bone.0, weight: exp(-(gap - least) / soft), ratio: inside / length, over: u - inside,
                                      side: q.y * dir.x - q.x * dir.y))
                }
                return bonds
            }
        }
    }

    /// A körvonal az új testhelyzetben.
    /// - Parameter build: a csontoktól oldalra mért távolság szorzója; 1 alatt karcsúbb.
    public func outline(for new: BodyPose, build: Double = 1) -> Outline {
        // Ami most nem látszik, az a törzzsel együtt mozog.
        let shift = new.center.flatMap { a in pose.center.map { a - $0 } } ?? .zero
        let frames = Self.bones.map { a, b -> (SIMD2<Double>, SIMD2<Double>, SIMD2<Double>)? in
            guard let oldA = pose[a], let oldB = pose[b] else { return nil }
            let from = new[a] ?? oldA + shift, along = (new[b] ?? oldB + shift) - from
            let length = (along.x * along.x + along.y * along.y).squareRoot(), old = oldB - oldA
            // Szemből látott csontnak nincs iránya: a régit tartjuk.
            let base = length > 0.01 ? along / length : old / max(1e-6, distance(oldA, oldB))
            return (from, along, base)
        }
        return Outline(loops: loops.map { loop in
            loop.map { bonds in
                var sum = SIMD2<Double>.zero, total = 0.0
                for bond in bonds {
                    guard let (from, along, dir) = frames[bond.bone] else { continue }
                    sum += (from + along * bond.ratio + dir * bond.over + SIMD2(-dir.y, dir.x) * (bond.side * build)) * bond.weight
                    total += bond.weight
                }
                return total > 0 ? sum / total : shift
            }
        })
    }
}
