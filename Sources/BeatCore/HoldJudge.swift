import Foundation

/// A játékos testtartása a hosszú akadályokhoz. `nil` egy kérdésnél: a képen nem dönthető el.
public struct Stance: Equatable, Sendable {
    /// Ennyire áll a kezdőhelytől, törzshosszban; jobbra pozitív.
    public var offset: Double
    public var isWide, isLow, leftFootOut, rightFootOut: Bool?

    public init(offset: Double, isWide: Bool?, isLow: Bool?, leftFootOut: Bool?, rightFootOut: Bool?) {
        self.offset = offset
        self.isWide = isWide
        self.isLow = isLow
        self.leftFootOut = leftFootOut
        self.rightFootOut = rightFootOut
    }

    /// Jó helyen áll-e; `nil`, ha nem látszik.
    func isGood(for kind: HoldKind) -> Bool? {
        switch kind {
        case .wallLeft: offset >= 0.35
        case .wallRight: offset <= -0.35
        case .wallBoth: abs(offset) <= 0.25
        case .block: isWide
        case .beam: isLow
        case .stripLeft: leftFootOut
        case .stripRight: rightFootOut
        }
    }
}

/// Testhelyzetből testtartás. Minden a törzs hosszához viszonyul, így gyerekre és felnőttre is jó.
public struct StanceTracker: Sendable {
    /// A kezdőhely ennyi idő alatt követi a játékost (időállandó, mp).
    static let follow = 4.0
    /// Akadály után ennyi ideig (mp) megvárja a kint maradt játékost, hogy visszaálljon.
    static let returnTime = 6.0

    private let base: Calibration
    private var torso: Double
    private var home: Double?
    private var lastTime: Double?
    private var lastFrozen: Double?

    public init(calibration: Calibration) {
        base = calibration
        torso = calibration.torso
    }

    /// - Parameter isFrozen: akadály alatt és közvetlenül előtte a kezdőhely nem mozdul.
    public mutating func stance(of pose: BodyPose, isFrozen: Bool) -> Stance? {
        guard let root = pose[.root] else { return nil }
        let dt = max(0, pose.time - (lastTime ?? pose.time))
        lastTime = pose.time
        var home = home ?? root.x
        if isFrozen {
            lastFrozen = pose.time
        } else {
            let k = 1 - exp(-min(dt, 0.5) / Self.follow)
            let isReturning = lastFrozen.map { pose.time - $0 < Self.returnTime } ?? false
            if !isReturning || abs(root.x - home) <= 0.25 * torso { home += k * (root.x - home) }
            if let new = pose.torso { torso += k * (new - torso) }
        }
        self.home = home
        let t = torso
        var result = Stance(offset: (root.x - home) / t, isWide: nil, isLow: nil, leftFootOut: nil, rightFootOut: nil)
        guard let ankle = base.ankleHeight else { return result }
        let leg = (base.hipHeight - ankle) * t / base.torso
        if let left = pose[.leftAnkle], let right = pose[.rightAnkle] {
            result.isWide = abs(left.x - right.x) > 1.05 * t
            // ugyanaz a mérce, mint a guggolás felismerésénél
            result.isLow = root.y - min(left.y, right.y) < 0.76 * leg
        } else if base.hipHeight - root.y > 0.3 * t {
            // guggolás közben a boka gyakran eltűnik, a csípő süllyedése is elárulja
            result.isLow = true
        }
        result.leftFootOut = pose[.leftAnkle].map { root.x - $0.x > 0.5 * t }
        result.rightFootOut = pose[.rightAnkle].map { $0.x - root.x > 0.5 * t }
        return result
    }
}

public struct HoldJudgement: Equatable, Sendable {
    public var hold: Hold
    /// `nil`: a játékos nem látszott eleget, ez nem hiba.
    public var grade: Grade?
    public var points = 0
}

/// Egy játékos hosszú akadályai: az idő mekkora részében állt jó helyen.
public struct HoldJudge: Sendable {
    /// Ennyi idő jut a helyezkedésre (mp).
    static let grace = 0.35
    /// Két kép között legfeljebb ennyi időt fed le egy minta, a többi kiesés.
    private static let longestSample = 0.2

    private var holds: [Hold]
    /// Ennyi akadály dőlt már el.
    public private(set) var resolvedCount = 0
    /// Az éppen futó akadálynál jó helyen áll-e a játékos.
    public private(set) var isGood = false
    private var seen = 0.0, good = 0.0
    private var lastTime: Double?

    /// - Parameter holds: kezdet szerint, átfedés nélkül.
    public init(holds: [Hold] = []) { self.holds = holds }

    /// A még el nem bírált akadályok cseréje; a futó akadály eddigi mérése megmarad, ha az akadály is megmarad.
    mutating func replace(_ new: [Hold]) {
        precondition(new.count >= resolvedCount && new[..<resolvedCount] == holds[..<resolvedCount])
        let current = resolvedCount < holds.count ? holds[resolvedCount] : nil
        holds = new
        if resolvedCount >= new.count || new[resolvedCount] != current { (seen, good, isGood) = (0, 0, false) }
    }

    /// Akadály alatt és 1 mp-cel előtte a kezdőhely nem követi a játékost.
    public func isHomeFrozen(at time: Double, grid: BeatGrid) -> Bool {
        holds[resolvedCount...].first.map { time >= grid.time(atBeat: $0.beat) - 1 } ?? false
    }

    public mutating func observe(time: Double, stance: Stance?, grid: BeatGrid) -> [HoldJudgement] {
        let sample = min(Self.longestSample, max(0, time - (lastTime ?? time)))
        lastTime = time
        var results: [HoldJudgement] = []
        isGood = false
        while resolvedCount < holds.count {
            let hold = holds[resolvedCount]
            let start = grid.time(atBeat: hold.beat), end = grid.time(atBeat: hold.end), counted = start + Self.grace
            guard time >= start else { break }
            let now = stance?.isGood(for: hold.kind)
            let length = min(time, end) - max(time - sample, counted)
            if let now, length > 0 {
                seen += length
                if now { good += length }
            }
            guard time >= end - 1e-9 else { isGood = now == true; break }
            results.append(HoldJudgement(hold: hold, grade: grade(window: end - counted)))
            (seen, good) = (0, 0)
            resolvedCount += 1
        }
        return results
    }

    /// Ha az idő több mint 60%-ában nem látszott, kimarad.
    private func grade(window: Double) -> Grade? {
        guard window > 0, seen > 0, seen >= 0.4 * window - 1e-9 else { return nil }
        let share = good / seen
        return [(0.85, Grade.perfect), (0.65, .great), (0.45, .good), (0.25, .ok)].first { share >= $0.0 - 1e-9 }?.1 ?? .miss
    }
}
