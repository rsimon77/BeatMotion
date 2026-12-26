import BeatCore

/// Egy kéz vagy láb egy képkockányi útja a színpadon.
public struct ToolMove: Sendable {
    public let player: Int, limb: Limb
    /// Az egymás utáni szakaszok közös éllel illeszkednek. A szivacs csak az él közepét használja.
    public let from: Blade, to: Blade
    /// Hamis, ha a kéz csak lelóg a test mellett.
    public let isTouching: Bool
    public let time: Double

    public var path: Double { length(to.center - from.center) }
}

/// Testhelyzetekből szerszámutak: pótolja a rövid kieséseket, és felismeri a lelógó kezet.
public struct ToolTracker: Sendable {
    /// Ennél rövidebb kiesést áthidal; hosszabb után új út indul.
    private static let gap = 0.25
    /// Lelógó kéz: a csípő alatt ennyivel, attól oldalra legfeljebb ennyire (m).
    private static let hangsBelow = 0.1, hangsWithin = 0.35
    /// A lelógó kéz csak ennél gyorsabban és ennél lassabban haladó testnél töröl (m/s).
    private static let handSpeed = 0.3, walkSpeed = 0.3
    /// Ennyi idő elmozdulásából számoljuk a sebességet.
    private static let window = 0.12
    /// Ennyi elmozdulásból derül ki az él iránya (m).
    private static let turnPath = 0.05
    /// A mintafigura törzse: ennyivel van a csípő a nyak alatt.
    private static let torso = 0.72

    private struct Key: Hashable { let player: Int, limb: Limb }

    private struct Track: Sendable {
        var blade: Blade
        /// Ahonnan az él irányát mérjük.
        var anchor: SIMD2<Double>
        /// A testhez képest, a sebességhez.
        var samples: [(time: Double, place: SIMD2<Double>)] = []
        var isTouching = true
        /// Mikor látta a kamera utoljára; a pótolt pont nem számít.
        var seen: Double
    }

    private let stage: StageMap
    private var hands: [HandTracker]
    private var tracks: [Key: Track] = [:]
    /// Játékosonként a csípő oldalirányú helye.
    private var hips: [[(time: Double, x: Double)]]
    private var time: Double?
    /// Játékosonként a követett testhelyzet; `nil`, ha a kamera most nem látja.
    public private(set) var tracked: [BodyPose?]

    public init(stage: StageMap) {
        self.stage = stage
        let count = stage.homes.count
        hands = Array(repeating: HandTracker(), count: count)
        hips = Array(repeating: [], count: count)
        tracked = Array(repeating: nil, count: count)
    }

    /// A `poses` indexe a játékos. Egy végtag a második látott képkockájától ad szakaszt.
    public mutating func add(_ poses: [BodyPose?], time now: Double) -> [ToolMove] {
        if let time, now <= time {
            guard now < time else { return [] }
            self = ToolTracker(stage: stage)
        }
        time = now
        var moves: [ToolMove] = []
        for player in tracked.indices {
            tracked[player] = nil
            guard poses.indices.contains(player), let raw = poses[player] else { continue }
            let pose = hands[player].update(raw)
            tracked[player] = pose
            guard let hip = hip(of: pose, player) else { continue }
            Self.keep(&hips[player], now, \.time)
            let walk = hips[player].first.map { abs(hip.x - $0.x) / (now - $0.time) } ?? 0
            hips[player].append((now, hip.x))
            let limbs = stage.limbs(of: pose, player: player)
            for limb in Limb.allCases {
                guard let point = limbs[limb] else { continue }
                let key = Key(player: player, limb: limb)
                if let move = follow(key, point, hip: hip, walk: walk, isSeen: raw[limb.joint] != nil, now) { moves.append(move) }
            }
        }
        // Ami rég nem látszik, annak az útja véget ért.
        tracks = tracks.filter { now - $0.value.seen <= Self.gap + 1e-9 }
        return moves
    }

    /// A szerszám mostani helye, a rajzhoz. Rövid kiesésnél az utolsó helyén marad, utána `nil`.
    public func tool(_ limb: Limb, of player: Int) -> (blade: Blade, isTouching: Bool)? {
        tracks[Key(player: player, limb: limb)].map { ($0.blade, $0.isTouching) }
    }

    private mutating func follow(_ key: Key, _ point: SIMD2<Double>, hip: SIMD2<Double>, walk: Double, isSeen: Bool,
                                 _ now: Double) -> ToolMove? {
        let known = tracks[key].flatMap { now - $0.seen <= Self.gap + 1e-9 ? $0 : nil }
        // Pótolt pontból nem indul új út.
        guard known != nil || isSeen else { return nil }
        let old = known?.blade
        var track = known ?? Track(blade: Blade(center: point, across: [1, 0]), anchor: point, seen: now)
        if isSeen { track.seen = now }

        let place = point - hip
        Self.keep(&track.samples, now, \.time)
        let speed = track.samples.first.map { length(place - $0.place) / (now - $0.time) } ?? 0
        track.samples.append((now, place))
        let hangs = !key.limb.isFoot && place.y < -Self.hangsBelow && abs(place.x) <= Self.hangsWithin
        track.isTouching = !hangs || (speed >= Self.handSpeed && walk <= Self.walkSpeed)

        track.blade.center = point
        let path = point - track.anchor, long = length(path)
        if long >= Self.turnPath {
            var across: SIMD2<Double> = [-path.y / long, path.x / long]
            // Visszafelé húzva ugyanaz a vége marad felül, különben a két él keresztezné egymást.
            if (across * track.blade.across).sum() < 0 { across = -across }
            track.blade.across = across
            track.anchor = point
        }
        tracks[key] = track
        return old.map { ToolMove(player: key.player, limb: key.limb, from: $0, to: track.blade, isTouching: track.isTouching, time: now) }
    }

    /// A csípő a színpadon; ha nem látszik, a nyakból becsüljük, hogy a lelógó kéz ne kezdjen mosni.
    private func hip(of pose: BodyPose, _ player: Int) -> SIMD2<Double>? {
        guard let center = stage.root(of: pose, player: player) else { return nil }
        return pose[.root] == nil ? center - [0, Self.torso] : center
    }

    /// Az ablaknál régebbi mintákból csak a legfrissebb marad.
    private static func keep<S>(_ samples: inout [S], _ now: Double, _ time: (S) -> Double) {
        while samples.count > 1, now - time(samples[1]) >= window - 1e-9 { samples.removeFirst() }
    }
}
