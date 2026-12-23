import Foundation

/// Játékosok azonosítása pozíció és mozgásirány alapján, arcfelismerés nélkül.
/// A 0. játékos kezdetben bal oldalon áll.
public struct PlayerTracker: Sendable {
    private struct Track: Sendable { var position: SIMD2<Double>; var velocity: SIMD2<Double>; var time: Double }
    private let count: Int
    private var tracks: [Track?]
    private let forgetAfter = 3.0
    /// 16:9-es kép közepe képmagasságban mérve.
    private static let imageCenter = 8.0 / 9.0

    public init(playerCount: Int) {
        count = playerCount
        tracks = Array(repeating: nil, count: playerCount)
    }

    public mutating func assign(_ poses: [BodyPose], time: Double) -> [BodyPose?] {
        let sized = poses.filter { $0.center != nil }
        let largest = sized.compactMap(\.torso).max() ?? 0
        let candidates = sized.filter { ($0.torso ?? largest) >= largest * 0.5 }
        var result = [BodyPose?](repeating: nil, count: count)
        guard !candidates.isEmpty else { return result }

        if tracks.allSatisfy({ $0 == nil }) {
            // Induláskor a legnagyobb (legközelebbi) alakok számítanak, balról jobbra.
            guard candidates.count >= count else {
                // Amíg a másik nem állt be, a kép fele dönt; a végleges sorrendet még nem jegyezzük meg.
                let pose = candidates.max { ($0.torso ?? 0) < ($1.torso ?? 0) }!
                result[pose.center!.x < Self.imageCenter ? 0 : 1] = pose
                return result
            }
            let chosen = candidates.sorted { ($0.torso ?? 0) > ($1.torso ?? 0) }.prefix(count)
                .sorted { $0.center!.x < $1.center!.x }
            for (i, pose) in chosen.enumerated() { set(i, pose, time); result[i] = pose }
            return result
        }

        var pairs: [(cost: Double, player: Int, pose: Int)] = []
        for i in 0..<count {
            guard let track = tracks[i] else { continue }
            let age = time - track.time
            let predicted = track.position + track.velocity * min(age, 0.4)
            // Minél régebben láttuk, annál messzebb bukkanhat fel.
            let reach = count == 1 && age > 1 ? .infinity : 0.25 + 0.5 * min(age, forgetAfter)
            for (j, pose) in candidates.enumerated() {
                let d = distance(predicted, pose.center!)
                if d <= reach { pairs.append((d, i, j)) }
            }
        }
        for assignment in bestAssignment(pairs) {
            set(assignment.player, candidates[assignment.pose], time)
            result[assignment.player] = candidates[assignment.pose]
        }
        // Ha valaki elveszett, de pontosan egy gazdátlan alak maradt, ő az.
        let taken = Set(result.compactMap { $0?.center }.map { "\($0)" })
        let free = candidates.filter { !taken.contains("\($0.center!)") }
        let missing = result.indices.filter { result[$0] == nil }
        if missing.count == 1, free.count == 1 {
            set(missing[0], free[0], time)
            result[missing[0]] = free[0]
        }
        return result
    }

    private func bestAssignment(_ pairs: [(cost: Double, player: Int, pose: Int)]) -> [(player: Int, pose: Int)] {
        // Legfeljebb két játékos van: a lehetséges párosítások egyszerűen végignézhetők.
        var best: [(player: Int, pose: Int)] = [], bestCost = Double.infinity
        for a in pairs {
            for b in pairs where b.player > a.player && b.pose != a.pose {
                if a.cost + b.cost < bestCost { best = [(a.player, a.pose), (b.player, b.pose)]; bestCost = a.cost + b.cost }
            }
        }
        if best.isEmpty, let single = pairs.min(by: { $0.cost < $1.cost }) { best = [(single.player, single.pose)] }
        return best
    }

    private mutating func set(_ i: Int, _ pose: BodyPose, _ time: Double) {
        let p = pose.center!
        var velocity = SIMD2<Double>.zero
        if let old = tracks[i], time > old.time, time - old.time < 0.5 {
            velocity = old.velocity * 0.6 + (p - old.position) / (time - old.time) * 0.4
        }
        tracks[i] = Track(position: p, velocity: velocity, time: time)
    }
}
