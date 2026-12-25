import BeatCore
import Foundation

/// Kamerapróba: egy játékosnak kér egy-egy szelést és rúgást, majd sétát, és méri, mit ismert fel a kamera.
/// Az idő a kamera képeinek ideje; a kérés és a séta órája csak addig jár, amíg a játékos látszik.
public struct FruitTrial {
    public struct Request: Equatable, Sendable {
        /// Hányadik kérés, 0-tól.
        public let index: Int
        public let limb: Limb
        /// A cél helye a színpadon.
        public let target: SIMD2<Double>
    }

    public struct Walk: Equatable, Sendable {
        /// Rövid szünet a séta előtt: az utolsó rúgás visszahúzása még nem téves ütés.
        public var isSettling: Bool
        /// A sétából, illetve a szünetből ennyi van hátra.
        public var remaining: Double
    }

    public enum Step: Equatable, Sendable {
        /// A kérés már látszik, de az órája még nem jár, és ütés sem számít.
        case ready(Request)
        case request(Request), walk(Walk), done
    }

    /// Egy felismert kérés, a kirajzoláshoz.
    public struct Hit: Equatable, Sendable {
        public let limb: Limb
        public let target: SIMD2<Double>, direction: SIMD2<Double>
        public let time: Double
    }

    public static let slicesPerHand = 8, kicksPerFoot = 6
    public static let requestCount = 2 * slicesPerHand + 2 * kicksPerFoot
    public static let readyTime = 2.0, requestTime = 3.0, settleTime = 1.5, walkTime = 10.0
    public static let radius = 0.22
    /// Ennyi szünet után a végtag gyors mozgása már új ütés.
    private static let strikeGap = 0.25

    public private(set) var time = 0.0
    /// Ennyi ideje nem látszik a játékos.
    public private(set) var unseen = 0.0
    public private(set) var lastHit: Hit?
    public private(set) var result: FruitTrialResult?

    private let stage: StageMap
    private var detector: StrikeDetector
    /// Küszöb nélküli példány: a lassabb mozdulat sebességét is ebből tudjuk.
    private var meter: StrikeDetector
    private var scores = FruitTrialResult()
    private var index = 0
    /// A mostani kérésből, illetve a sétából eltelt, látható idő.
    private var elapsed = 0.0
    private var seenAt: Double?, lostSince: Double?
    /// A kért végtag mostani kiesése.
    private var missing = 0.0
    private var lastStrike: [Limb: Double] = [:]

    public init(stage: StageMap, rule: StrikeRule = .init()) {
        self.stage = stage
        detector = StrikeDetector(stage: stage, rule: rule)
        var all = rule
        all.hand = 0
        all.foot = 0
        meter = StrikeDetector(stage: stage, rule: all)
    }

    public var step: Step {
        if result != nil { return .done }
        if index < Self.requestCount {
            return elapsed < preparation - 1e-9 ? .ready(Self.request(index)) : .request(Self.request(index))
        }
        return elapsed < Self.settleTime
            ? .walk(Walk(isSettling: true, remaining: Self.settleTime - elapsed))
            : .walk(Walk(isSettling: false, remaining: Self.settleTime + Self.walkTime - elapsed))
    }

    /// Az első kérés előtt, és amikor a kezek után a lábak jönnek, felkészülési idő jár.
    private var preparation: Double { index == 0 || index == 2 * Self.slicesPerHand ? Self.readyTime : 0 }

    /// Előbb felváltva a két kéz, aztán felváltva a két láb; a magasság körbejár.
    private static func request(_ index: Int) -> Request {
        let isFoot = index >= 2 * slicesPerHand
        let number = isFoot ? index - 2 * slicesPerHand : index
        let side = number % 2 == 0 ? -1.0 : 1
        let limb: Limb = isFoot ? (side < 0 ? .leftFoot : .rightFoot) : (side < 0 ? .leftHand : .rightHand)
        // A helyek a játékéi.
        let heights = isFoot ? [0.20, 0.50] : [1.40, 1.95, 0.95]
        return Request(index: index, limb: limb, target: [side * (isFoot ? 0.50 : 0.55), heights[number / 2 % heights.count]])
    }

    /// A `poses` első eleme a próbázó játékos; `nil`, ha a kamera most nem látja.
    public mutating func add(_ poses: [BodyPose?], time now: Double) {
        guard result == nil else { return }
        time = now
        let pose = poses.first.flatMap { $0 }
        let strikes = detector.add([pose], time: now), speeds = meter.add([pose], time: now)
        // Csípő nélkül a felismerő sem mér, ezért ez is kiesés.
        guard let pose, pose[.root] != nil else {
            seenAt = nil
            missing = 0
            let since = lostSince ?? now
            lostSince = since
            unseen = now - since
            return
        }
        lostSince = nil
        unseen = 0
        // Akadozó kameránál se ugorjon az óra.
        let passed = seenAt.map { min(0.25, max(0, now - $0)) } ?? 0
        seenAt = now
        elapsed += passed

        // Ami az előző ütés folytatása, az nem új.
        var fresh = 0
        for strike in strikes {
            if lastStrike[strike.limb].map({ now - $0 > Self.strikeGap }) ?? true { fresh += 1 }
            lastStrike[strike.limb] = now
        }

        // A sebesség a kérés teljesítése után is számít: a mozdulat akkor még tart.
        if index < Self.requestCount || elapsed <= Self.settleTime {
            for speed in speeds { scores[speed.limb].maxSpeed = max(scores[speed.limb].maxSpeed, speed.speed) }
        }

        if index < Self.requestCount {
            ask(Self.request(index), pose, strikes, passed)
        } else {
            if elapsed > Self.settleTime { scores.falseHits += fresh }
            if elapsed >= Self.settleTime + Self.walkTime - 1e-9 { result = scores }
        }
    }

    private mutating func ask(_ request: Request, _ pose: BodyPose, _ strikes: [Strike], _ passed: Double) {
        guard elapsed >= preparation - 1e-9 else { return }
        var score = scores[request.limb]
        if stage.limbs(of: pose, player: 0)[request.limb] == nil {
            missing += passed
            score.longestGap = max(score.longestGap, missing)
        } else {
            missing = 0
        }
        let strike = strikes.first { $0.limb == request.limb && $0.hits(request.target, radius: Self.radius) }
        if let strike {
            score.found += 1
            lastHit = Hit(limb: request.limb, target: request.target, direction: strike.to - strike.from, time: time)
        }
        let isOver = strike != nil || elapsed >= preparation + Self.requestTime - 1e-9
        if isOver { score.asked += 1 }
        scores[request.limb] = score
        guard isOver else { return }
        index += 1
        elapsed = 0
        missing = 0
    }
}

/// A próba eredménye: csak számok.
public struct FruitTrialResult: Codable, Equatable, Sendable {
    public struct Score: Codable, Equatable, Sendable {
        public var asked = 0, found = 0
        /// A testhez képest, m/s.
        public var maxSpeed = 0.0
        /// Ennyi másodpercig nem látszott a leghosszabban a kért végtag, miközben a játékos látszott.
        public var longestGap = 0.0

        public init(asked: Int = 0, found: Int = 0, maxSpeed: Double = 0, longestGap: Double = 0) {
            self.asked = asked
            self.found = found
            self.maxSpeed = maxSpeed
            self.longestGap = longestGap
        }

        public var share: Double { asked > 0 ? Double(found) / Double(asked) : 0 }
    }

    /// Ennyi a felismerés elvárt aránya, és ennyi téves ütés fér bele.
    public static let goodShare = 0.85, allowedFalseHits = 1

    public var leftHand = Score(), rightHand = Score(), leftFoot = Score(), rightFoot = Score()
    /// A séta és állás alatt felismert ütések.
    public var falseHits = 0

    public init() {}

    public init(leftHand: Score, rightHand: Score, leftFoot: Score, rightFoot: Score, falseHits: Int) {
        self.leftHand = leftHand
        self.rightHand = rightHand
        self.leftFoot = leftFoot
        self.rightFoot = rightFoot
        self.falseHits = falseHits
    }

    public subscript(limb: Limb) -> Score {
        get {
            switch limb {
            case .leftHand: leftHand
            case .rightHand: rightHand
            case .leftFoot: leftFoot
            case .rightFoot: rightFoot
            }
        }
        set {
            switch limb {
            case .leftHand: leftHand = newValue
            case .rightHand: rightHand = newValue
            case .leftFoot: leftFoot = newValue
            case .rightFoot: rightFoot = newValue
            }
        }
    }

    public var hands: Score { sum(leftHand, rightHand) }
    public var feet: Score { sum(leftFoot, rightFoot) }

    public var areSlicesGood: Bool { hands.share >= Self.goodShare }
    public var areKicksGood: Bool { feet.share >= Self.goodShare }
    public var areFalseHitsGood: Bool { falseHits <= Self.allowedFalseHits }
    public var isGood: Bool { areSlicesGood && areKicksGood && areFalseHitsGood }

    private func sum(_ a: Score, _ b: Score) -> Score {
        Score(asked: a.asked + b.asked, found: a.found + b.found, maxSpeed: max(a.maxSpeed, b.maxSpeed),
              longestGap: max(a.longestGap, b.longestGap))
    }
}

/// A próbák naplója. Kép, név és testhelyzet nem kerül bele.
public enum FruitTrialLog {
    private struct Entry: Codable {
        var date: Date
        var result: FruitTrialResult
    }

    public static let defaultFile = URL.applicationSupportDirectory.appending(path: "Gyumolcsvihar/proba.json")

    public static func append(_ result: FruitTrialResult, to file: URL) throws {
        var entries = (try? JSONDecoder().decode([Entry].self, from: Data(contentsOf: file))) ?? []
        entries.append(Entry(date: .now, result: result))
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try JSONEncoder().encode(entries).write(to: file, options: .atomic)
    }
}
