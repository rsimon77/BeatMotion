import BeatCore

/// Egy gyors kéz- vagy lábmozdulat egy képkockányi útja a színpadon.
public struct Strike: Sendable {
    /// Ennyivel nagyobb a gyümölcs, mint a rajza, hogy a súrolás is számítson.
    private static let reach = 0.08

    public let player: Int, limb: Limb
    public let from: SIMD2<Double>, to: SIMD2<Double>
    /// A testhez képest, m/s.
    public let speed: Double, time: Double

    public func hits(_ center: SIMD2<Double>, radius: Double) -> Bool {
        distance(from: center, toSegment: from, to) <= radius + Self.reach
    }
}

public struct StrikeRule: Sendable {
    /// Ennél gyorsabb mozdulat üt, m/s.
    public var hand = 2.0, foot = 1.5
    /// Ennyi idő elmozdulásából számoljuk a sebességet.
    public var window = 0.12
    /// Ennél rövidebb időre nem osztunk, hogy egy-egy képkocka kulcspont-ugrása ne legyen ütés.
    public var span = 0.06
    /// Ennél rövidebb kiesést a szabály áthidal.
    public var gap = 0.25

    public init() {}
}

/// A sebességet a csípőhöz képest méri, így a séta, az ugrás és a közelebb lépés nem ütés.
public struct StrikeDetector {
    private struct Sample {
        let time: Double
        /// A csípőhöz képest, illetve a színpadon.
        let relative: SIMD2<Double>, point: SIMD2<Double>
    }

    private struct Track {
        var samples: [Sample] = []
        var fast = false
    }

    private struct Key: Hashable {
        let player: Int, limb: Limb
    }

    private let stage: StageMap, rule: StrikeRule
    private var tracks: [Key: Track] = [:]

    public init(stage: StageMap, rule: StrikeRule = .init()) {
        self.stage = stage
        self.rule = rule
    }

    /// A `poses` indexe a játékos; `nil`, ha a kamera most nem látja.
    public mutating func add(_ poses: [BodyPose?], time: Double) -> [Strike] {
        var strikes: [Strike] = []
        for (player, pose) in poses.enumerated() {
            // Csípő nélkül a `root` a nyakra váltana, és ez ugrásnak látszana: ez is kiesés.
            guard let pose, pose[.root] != nil, let root = stage.root(of: pose, player: player) else { continue }
            let limbs = stage.limbs(of: pose, player: player)
            for limb in Limb.allCases {
                guard let point = limbs[limb] else { continue }
                let key = Key(player: player, limb: limb), now = Sample(time: time, relative: point - root, point: point)
                var track = tracks[key] ?? Track()
                if let strike = step(&track, now, key) { strikes.append(strike) }
                tracks[key] = track
            }
        }
        return strikes
    }

    private func step(_ track: inout Track, _ now: Sample, _ key: Key) -> Strike? {
        // Az időket kerekítési hibával kapjuk.
        let slack = 1e-9
        if let last = track.samples.last, now.time <= last.time || now.time - last.time > rule.gap + slack {
            track = Track()
        }
        guard let last = track.samples.last else {
            track.samples = [now]
            return nil
        }
        // Kiesés után lehet, hogy az ablakban nincs korábbi minta: akkor az utolsó ismerthez mérünk.
        // Az ablakon kívüli minta is marad, amíg az utána jövő `span`-nél frissebb.
        while track.samples.count > 1, track.samples[0].time < now.time - rule.window - slack,
              now.time - track.samples[1].time >= rule.span - slack {
            track.samples.removeFirst()
        }
        let reference = track.samples.first ?? last
        track.samples.append(now)

        let speed = length(now.relative - reference.relative) / max(now.time - reference.time, rule.span)
        let wasFast = track.fast
        track.fast = speed >= (key.limb.isFoot ? rule.foot : rule.hand) - slack
        guard track.fast else { return nil }
        // Az első gyors képkocka a lendületvételt is viszi, utána a szakaszok egymáshoz érnek.
        return Strike(player: key.player, limb: key.limb, from: wasFast ? last.point : reference.point, to: now.point,
                      speed: speed, time: now.time)
    }
}
