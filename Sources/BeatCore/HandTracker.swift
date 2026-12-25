import Foundation

/// A két csukló követése képről képre: a gyors mozgásnál elmosódó kezet rövid ideig pótolja,
/// a felcserélt két kezet és az egyetlen képes kiugrást kiszűri. A biztos pontot nem simítja, így nem késik.
/// Minden küszöb a törzs hosszához és az eltelt időhöz viszonyul.
public struct HandTracker: Sendable {
    /// Ennyi kiesést hidal át (mp).
    static let bridge = 0.25
    /// Bizonytalan pont csak a várt helytől ennyire jó (törzshossz).
    private static let faintReach = 0.3
    /// A pótolt kéz mozgása ennyi idő alatt lassul le (mp).
    private static let slowing = 0.1
    /// A váll–csukló távolság: ennél messzebb nem vetítjük ki (törzshossz).
    private static let armLength = 1.4

    /// A hely és a sebesség a nyakhoz képest, hogy a test mozgása ne számítson.
    private struct Hand: Sendable { var place: SIMD2<Double>, speed: SIMD2<Double>, time: Double }
    private struct Candidate: Sendable { var place: SIMD2<Double>, time: Double }
    private static let wrists: [Joint] = [.leftWrist, .rightWrist]
    private static let elbows: [Joint] = [.leftElbow, .rightElbow]
    private static let shoulders: [Joint] = [.leftShoulder, .rightShoulder]

    private var hands: [Hand?] = [nil, nil]
    private var candidates: [Candidate?] = [nil, nil]
    private var swappedSince: Double?
    private var torso: Double?
    private var last: BodyPose?

    public init() {}

    public mutating func update(_ pose: BodyPose) -> BodyPose {
        if let last, pose.time == last.time { return last }
        if let last, pose.time < last.time { self = HandTracker() }
        var out = pose
        out.faint = [:]
        if let t = pose.torso, t > 0.02 { torso = t }
        // Nyak nélkül nincs mihez mérni.
        guard let neck = pose[.neck], let t = torso else {
            last = out
            return out
        }
        let now = pose.time
        var seen = Self.wrists.map { joint in pose[joint].map { $0 - neck } }
        unswap(&seen, &out, neck: neck, torso: t, time: now)

        for i in 0..<2 {
            let joint = Self.wrists[i]
            var found = seen[i]
            let hand = hands[i].flatMap { now - $0.time <= Self.bridge + 1e-9 ? $0 : nil }
            if hand == nil { hands[i] = nil }
            var speed: SIMD2<Double>?
            if let hand, let place = found {
                let age = now - hand.time
                if length(place - Self.expected(hand, at: now)) > Self.limit(age) * t {
                    if let candidate = candidates[i], now - candidate.time <= Self.bridge,
                       length(place - candidate.place) <= Self.limit(now - candidate.time) * t {
                        // A második kép is ott látja: valódi mozdulat volt.
                        speed = (place - candidate.place) / (now - candidate.time)
                    } else {
                        candidates[i] = Candidate(place: place, time: now)
                        found = nil
                    }
                }
            } else if let hand, let faint = pose.faint[joint].map({ $0 - neck }),
                      length(faint - Self.expected(hand, at: now)) <= Self.faintReach * t {
                found = faint
            }

            if let place = found {
                candidates[i] = nil
                if let old = hands[i] {
                    let age = now - old.time
                    let measured = speed ?? (place - old.place) / age
                    var next = old.speed + (measured - old.speed) * (1 - exp(-age / 0.03))
                    let fastest = 15 * t, size = length(next)
                    if size > fastest { next *= fastest / size }
                    hands[i] = Hand(place: place, speed: next, time: now)
                } else {
                    hands[i] = Hand(place: place, speed: .zero, time: now)
                }
                out.points[joint] = place + neck
            } else if let hand {
                var p = Self.expected(hand, at: now)
                let shoulder = pose[Self.shoulders[i]].map { $0 - neck } ?? .zero
                let reach = max(Self.armLength * t, length(hand.place - shoulder))
                let size = length(p - shoulder)
                if size > reach { p = shoulder + (p - shoulder) * (reach / size) }
                out.points[joint] = p + neck
            } else {
                out.points[joint] = nil
            }
        }
        last = out
        return out
    }

    /// Ha a két csukló egyszerre ugrik egymás várt helyére, a kamera felcserélte őket.
    private mutating func unswap(_ seen: inout [SIMD2<Double>?], _ out: inout BodyPose, neck: SIMD2<Double>,
                                 torso t: Double, time now: Double) {
        guard let left = seen[0], let right = seen[1], let a = hands[0], let b = hands[1],
              now - a.time <= Self.bridge, now - b.time <= Self.bridge else { swappedSince = nil; return }
        let pa = Self.expected(a, at: now), pb = Self.expected(b, at: now)
        guard length(left - pa) > 0.5 * t, length(right - pb) > 0.5 * t,
              length(left - pb) < 0.3 * t, length(right - pa) < 0.3 * t else { swappedSince = nil; return }
        let since = swappedSince ?? now
        swappedSince = since
        // Ami tartósan így látszik, az már nem csere: onnan újrakezdjük.
        guard now - since <= Self.bridge else {
            hands = [nil, nil]
            swappedSince = nil
            return
        }
        seen = [right, left]
        // A könyök is cserélődhetett, különben a tenyér iránya lenne rossz.
        if let l = out[Self.elbows[0]], let r = out[Self.elbows[1]],
           length(r - (right + neck)) < length(l - (right + neck)), length(l - (left + neck)) < length(r - (left + neck)) {
            out.points[Self.elbows[0]] = r
            out.points[Self.elbows[1]] = l
        }
    }

    /// Ennyit mozdulhat a kéz a várt helyétől (törzshossz), mielőtt kiugrásnak vesszük.
    private static func limit(_ age: Double) -> Double { 0.25 + 12 * age }

    private static func expected(_ hand: Hand, at time: Double) -> SIMD2<Double> {
        hand.place + hand.speed * (slowing * (1 - exp(-(time - hand.time) / slowing)))
    }
}
