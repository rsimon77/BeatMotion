import BeatCore

/// A felismerés próbája: egy percig egyesével nyíló köröket kell megérinteni kézzel vagy lábbal.
/// Az idő a kamera képeinek ideje, másodpercben.
public struct Trial: Sendable {
    public struct Circle: Equatable, Sendable {
        /// A figura világában, a játékos alaphelyéhez képest.
        public var center: SIMD2<Double>
        public var isFoot: Bool
        public var openedAt: Double
    }

    /// Egy lezárult kör a kirajzoláshoz.
    public struct Outcome: Sendable {
        public var circle: Circle
        public var isHit: Bool
        public var time: Double
    }

    /// Egy kör mért adatai: ebből látszik, miért maradt ki.
    public struct Record: Codable, Sendable {
        public var player: Int
        public var isFoot: Bool
        public var x: Double, y: Double
        /// Hányadik másodpercben nyílt.
        public var opened: Double
        /// Ennyi idő után érintette meg; `nil`, ha sosem.
        public var after: Double?
        /// A legkisebb távolság a kör szélétől méterben; `nil`, ha a végtag sosem látszott.
        public var closest: Double?
        /// Az idő hányadában látszott megfelelő kéz vagy láb, 0…1.
        public var visible: Double
    }

    private struct Player: Sendable {
        var space: BodySpace
        var circle: Circle?
        var nextAt: Double
        /// A legutóbbi végpontok és idejük, az út kiszámításához.
        var last: [Limb: (point: SIMD2<Double>, time: Double)] = [:]
        var frames = 0, present = 0, visible = 0
        var closest: Double?
        var opened = 0
        var previous: SIMD2<Double>?
    }

    public static let duration = 60.0
    /// Ennyi időn belül számít találatnak.
    public static let timeLimit = 2.0
    /// Ennyi ideig marad nyitva; a kettő között késői találat.
    public static let patience = 4.0
    public static let radius = 0.34
    private static let pause = 0.4
    /// Ennyi idő után a régi hely már nem az út kezdete.
    private static let trail = 0.25

    /// Elérhető pontok, a legszélsők kissé behúzva, hogy rövidebb karral is meglegyenek.
    private static let handSpots = mirrored([
        [0.55, 2.55], [0.85, 2.30], [1.05, 1.85], [1.0, 1.45], [0.30, 2.60], [0.75, 0.45], [0.25, 1.65],
    ])
    private static let footSpots = mirrored([
        [0.85, 0.10], [0.75, 0.45], [1.0, 0.25],
    ])

    private static func mirrored(_ spots: [SIMD2<Double>]) -> [SIMD2<Double>] {
        spots.flatMap { [$0, SIMD2(-$0.x, $0.y)] }
    }

    private var players: [Player]
    private var random: SplitMix64
    private let start: Double
    /// A legutóbbi kép ideje.
    public private(set) var now: Double
    private var hands = TrialReport.Score(), feet = TrialReport.Score()
    private var seen = 0, ankles = 0
    /// Játékosonként a legutóbb lezárult kör.
    public private(set) var outcomes: [Outcome?]
    public private(set) var records: [Record] = []

    public init(spaces: [BodySpace], start: Double, seed: UInt64) {
        self.start = start
        now = start
        random = SplitMix64(seed: seed)
        outcomes = spaces.map { _ in nil }
        // A két játékos köre eltolva nyílik, hogy mindig történjen valami.
        players = spaces.enumerated().map { Player(space: $1, nextAt: start + 0.5 + Double($0) * 0.7) }
    }

    public var circles: [Circle?] { players.map(\.circle) }
    public var remaining: Double { max(0, start + Self.duration - now) }
    /// A 30 kép/mp-es időbélyegek kerekítése ne tartsa nyitva az utolsó képnél.
    public var isFinished: Bool { remaining < 1e-6 }
    public var hits: Int { hands.hits + feet.hits }

    public mutating func add(_ poses: [BodyPose?], time: Double) {
        guard !isFinished else { return }
        now = time
        for i in players.indices { step(i, poses.indices.contains(i) ? poses[i] : nil, time) }
    }

    private mutating func step(_ i: Int, _ pose: BodyPose?, _ time: Double) {
        let limbs = pose.map { players[i].space.limbs(of: $0) } ?? [:]
        if pose != nil {
            seen += 1
            if limbs[.leftFoot] != nil, limbs[.rightFoot] != nil { ankles += 1 }
        }
        if let circle = players[i].circle {
            players[i].frames += 1
            if pose != nil { players[i].present += 1 }
            let gap = gap(circle, limbs, players[i].last, time)
            if let gap {
                players[i].visible += 1
                players[i].closest = min(gap, players[i].closest ?? gap)
            }
            if gap == 0 {
                close(i, circle, isHit: true, time)
            } else if time - circle.openedAt >= Self.patience {
                // Aki közben nem volt a képen, annak ez a kör nem számít.
                if players[i].present * 2 >= players[i].frames {
                    close(i, circle, isHit: false, time)
                } else {
                    players[i].circle = nil
                    players[i].nextAt = time + Self.pause
                }
            }
        } else if pose != nil, time >= players[i].nextAt, remaining > Self.patience {
            open(i, limbs, time)
        }
        for (limb, point) in limbs { players[i].last[limb] = (point, time) }
    }

    /// A legközelebbi megfelelő végtag távolsága a kör szélétől; 0, ha érinti.
    private func gap(_ circle: Circle, _ limbs: [Limb: SIMD2<Double>],
                         _ last: [Limb: (point: SIMD2<Double>, time: Double)], _ time: Double) -> Double? {
        limbs.compactMap { limb, point -> Double? in
            guard limb.isFoot == circle.isFoot else { return nil }
            let from = last[limb].flatMap { time - $0.time <= Self.trail && $0.time >= circle.openedAt ? $0.point : nil } ?? point
            return max(0, distance(from: circle.center, toSegment: from, point) - Self.radius)
        }.min()
    }

    private mutating func open(_ i: Int, _ limbs: [Limb: SIMD2<Double>], _ time: Double) {
        // Minden harmadik kör a lábé.
        let isFoot = players[i].opened % 3 == 2
        let spots = isFoot ? Self.footSpots : Self.handSpots
        let free = spots.filter { spot in
            spot != players[i].previous && !limbs.contains { $0.key.isFoot == isFoot && length($0.value - spot) < Self.radius + 0.12 }
        }
        guard let center = free.randomElement(using: &random) else { return }
        players[i].circle = Circle(center: center, isFoot: isFoot, openedAt: time)
        players[i].previous = center
        players[i].opened += 1
        players[i].frames = 0
        players[i].present = 0
        players[i].visible = 0
        players[i].closest = nil
    }

    private mutating func close(_ i: Int, _ circle: Circle, isHit: Bool, _ time: Double) {
        let after = time - circle.openedAt
        let result = !isHit ? TrialReport.Touch.missed : after <= Self.timeLimit ? .inTime : .late
        if circle.isFoot { feet.add(result) } else { hands.add(result) }
        records.append(Record(player: i, isFoot: circle.isFoot, x: circle.center.x, y: circle.center.y,
                              opened: circle.openedAt - start, after: isHit ? after : nil, closest: players[i].closest,
                              visible: Double(players[i].visible) / Double(max(1, players[i].frames))))
        outcomes[i] = Outcome(circle: circle, isHit: isHit, time: time)
        players[i].circle = nil
        players[i].nextAt = time + Self.pause
    }

    /// - Parameters:
    ///   - latency: a kamera képétől a kirajzolásig eltelt idő középértéke másodpercben.
    ///   - swaps: hányszor cserélődött fel a két játékos (kézzel jelezve).
    public func report(latency: Double?, swaps: Int) -> TrialReport {
        TrialReport(latency: latency, hands: hands, feet: feet,
                    anklesVisible: seen > 0 ? Double(ankles) / Double(seen) : nil,
                    swaps: swaps, minutes: max(now - start, 1) / 60)
    }
}
