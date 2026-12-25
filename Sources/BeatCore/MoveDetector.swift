import Foundation

/// Testhelyzetből mozdulatok. Minden küszöb a törzs hosszához viszonyul, így gyerekre és felnőttre is jó.
public struct MoveDetector: Sendable {
    private var base: Calibration
    private var clapArmed = false
    private var clapStart: Double?
    private var lastTime: Double?
    private var held: (move: Move, since: Double)?
    private struct Place: Sendable { var time: Double, root: Double, neck: Double, ankles: Double? }
    /// A játékos helye az utolsó 0,6 mp-ben.
    private var path: [Place] = []
    private struct Pair: Sendable { var time: Double, root: Double, left: SIMD2<Double>, right: SIMD2<Double> }
    /// A bokák és a térdek helye az utolsó 6,5 mp-ben; a közepe mutatja, hogyan áll a játékos.
    /// Így a 3 mp-ig fent tartott térd még nem válik megszokottá.
    private var ankles: [Pair] = [], knees: [Pair] = []

    /// Csak a `follow` használja.
    private var hands = HandTracker()

    public init(calibration: Calibration) { base = calibration }

    /// Mint az `update`, de követett csuklókkal, és a célpont elérése is elég. A `pose` a követett testhelyzet.
    public mutating func follow(_ raw: BodyPose) -> (pose: BodyPose, active: Set<Move>, watched: Set<Move>) {
        let pose = hands.update(raw)
        var active = update(pose)
        var reached = HandReach.moves(in: pose, torso: base.torso, detected: active)
        // az összetett kéz itt sem taps: előbb szét kell nyílnia
        if reached.contains(.clap) {
            if clapArmed { clapArmed = false; clapStart = pose.time }
            if !(clapStart.map { pose.time - $0 < 0.3 } ?? false) { reached.subtract([.clap, .clapUp]) }
        }
        active.formUnion(reached)
        if active.contains(.armsOut) { active.subtract([.punchLeft, .punchRight]) }
        if active.contains(.bothHandsUp) { active.subtract([.leftHandUp, .rightHandUp]) }
        return (pose, active, watched(in: pose))
    }

    public mutating func update(_ pose: BodyPose) -> Set<Move> {
        let t = base.torso
        var moves: Set<Move> = []

        if let neck = pose[.neck] {
            let limit = neck.y + 0.25 * t
            let left = pose[.leftWrist].map { $0.y > limit } ?? false
            let right = pose[.rightWrist].map { $0.y > limit } ?? false
            switch (left, right) {
            case (true, true): moves.insert(.bothHandsUp)
            case (true, false): moves.insert(.leftHandUp)
            case (false, true): moves.insert(.rightHandUp)
            default: break
            }
            if let root = pose[.root], neck.y > root.y {
                let angle = atan2(neck.x - root.x, neck.y - root.y) * 180 / .pi
                if angle < -15 { moves.insert(.leanLeft) }
                if angle > 15 { moves.insert(.leanRight) }
            }
        }
        let punches = (left: isPunching(pose, .leftWrist, .leftElbow, other: .rightWrist, torso: t),
                       right: isPunching(pose, .rightWrist, .rightElbow, other: .leftWrist, torso: t))
        // két kinyújtott kar nem ütés
        if punches.left != punches.right { moves.insert(punches.left ? .punchLeft : .punchRight) }
        if let neck = pose[.neck], let left = pose[.leftWrist], let right = pose[.rightWrist] {
            if punches.left, punches.right, right.x - left.x > 1.2 * t { moves.insert(.armsOut) }
            // mindkét ököl a test egyik oldalán, mellmagasságban vagy följebb
            if min(left.y, right.y) > neck.y - 0.6 * t {
                if max(left.x, right.x) < neck.x - 0.25 * t { moves.insert(.fistsLeft) }
                if min(left.x, right.x) > neck.x + 0.25 * t { moves.insert(.fistsRight) }
            }
        }
        if isClapping(pose, torso: t) {
            moves.insert(.clap)
            if moves.contains(.bothHandsUp) { moves.insert(.clapUp) }
        }
        let legs = legMoves(pose, torso: t)
        let isStuck = isStuck(legs, at: pose.time)
        if !isStuck { moves.formUnion(legs) }
        let steps = stomps(pose, torso: t)
        if !legs.contains(.jump) { moves.formUnion(steps) }
        moves.formUnion(kicks(pose, torso: t))
        if moves.isEmpty || isStuck { adapt(to: pose) }
        moves.formUnion(combined(moves))
        // A lépés után a testméretek is változhatnak, ezért az alaphelyzet közben is követ.
        moves.formUnion(stepMoves(pose, torso: t))
        lastTime = pose.time
        return moves
    }

    /// Az adott képen eldönthető mozdulatok. Ami nem látszik, az nem hiba.
    public func watched(in pose: BodyPose) -> Set<Move> {
        func sees(_ joints: Joint...) -> Bool { joints.allSatisfy { pose[$0] != nil } }
        var moves: Set<Move> = []
        if sees(.neck, .leftWrist) { moves.insert(.leftHandUp) }
        if sees(.neck, .rightWrist) { moves.insert(.rightHandUp) }
        if sees(.neck, .leftWrist, .rightWrist) { moves.insert(.bothHandsUp) }
        if sees(.root, .leftWrist, .rightWrist) { moves.insert(.clap) }
        if sees(.neck, .root, .leftWrist, .rightWrist) { moves.insert(.clapUp) }
        if sees(.neck, .leftWrist) { moves.insert(.punchLeft) }
        if sees(.neck, .rightWrist) { moves.insert(.punchRight) }
        if sees(.neck, .root) { moves.formUnion([.leanLeft, .leanRight, .stepLeft, .stepRight, .jump]) }
        if sees(.neck, .root) { moves.insert(.hop) }
        if sees(.neck, .leftWrist, .rightWrist) {
            moves.formUnion([.armsOut, .fistsLeft, .fistsRight])
            if sees(.root) { moves.insert(.jumpUp) }
        }
        if base.ankleHeight != nil, sees(.root, .leftAnkle, .rightAnkle) {
            moves.formUnion([.wideStance, .squat, .kickLeft, .kickRight])
            if sees(.neck, .leftWrist) { moves.insert(.widePunchLeft) }
            if sees(.neck, .rightWrist) { moves.insert(.widePunchRight) }
            if sees(.neck, .leftWrist, .rightWrist) { moves.formUnion([.star, .squatUp, .kneeLeft, .kneeRight]) }
        }
        if base.ankleHeight != nil, sees(.root), sees(.leftAnkle, .rightAnkle) || sees(.leftKnee, .rightKnee) {
            moves.formUnion([.stompLeft, .stompRight])
        }
        return moves
    }

    /// Láb és kéz egyszerre. A térdemelésnél bármelyik magas kéz jó.
    private func combined(_ m: Set<Move>) -> Set<Move> {
        var moves: Set<Move> = []
        let handUp = !m.isDisjoint(with: [.leftHandUp, .rightHandUp, .bothHandsUp])
        if m.contains(.wideStance) {
            if m.contains(.bothHandsUp) { moves.insert(.star) }
            if m.contains(.punchLeft) { moves.insert(.widePunchLeft) }
            if m.contains(.punchRight) { moves.insert(.widePunchRight) }
        }
        if m.contains(.squat), m.contains(.bothHandsUp) { moves.insert(.squatUp) }
        if m.contains(.jump), m.contains(.bothHandsUp) { moves.insert(.jumpUp) }
        if m.contains(.stompLeft), handUp { moves.insert(.kneeLeft) }
        if m.contains(.stompRight), handUp { moves.insert(.kneeRight) }
        return moves
    }

    /// Tappantás: az egyik láb megmozdul vagy fel van emelve, a másik a helyén marad. Mindegy, merre indul:
    /// aki előrelép a kockára, annak a lába a képen lejjebb kerül.
    private mutating func stomps(_ pose: BodyPose, torso t: Double) -> Set<Move> {
        guard base.ankleHeight != nil, let root = pose[.root] else { return [] }
        func pair(_ l: Joint, _ r: Joint) -> Pair? {
            pose[l].flatMap { left in pose[r].map { Pair(time: pose.time, root: root.y, left: left, right: $0) } }
        }
        let feet = pair(.leftAnkle, .rightAnkle), legs = pair(.leftKnee, .rightKnee)
        let byFeet = feet.flatMap { Self.busySide($0, &ankles, torso: t, reach: 0.13) }
        // a gyorsan mozgó boka gyakran elmosódik
        let byKnees = legs.flatMap { Self.busySide($0, &knees, torso: t, reach: 0.16) }
        if let side = byFeet ?? byKnees { return [side] }
        guard let feet else { return [] }
        let out = (left: root.x - feet.left.x, right: feet.right.x - root.x)
        if out.left > 0.55 * t, out.right < 0.35 * t { return [.stompLeft] }
        if out.right > 0.55 * t, out.left < 0.35 * t { return [.stompRight] }
        return []
    }

    /// Rúgás oldalra: az egyik láb messze kint és a másiknál feljebb van.
    private func kicks(_ pose: BodyPose, torso t: Double) -> Set<Move> {
        guard base.ankleHeight != nil, let root = pose[.root], let left = pose[.leftAnkle], let right = pose[.rightAnkle] else { return [] }
        if root.x - left.x > 0.55 * t, left.y - right.y > 0.12 * t { return [.kickLeft] }
        if right.x - root.x > 0.55 * t, right.y - left.y > 0.12 * t { return [.kickRight] }
        return []
    }

    private static func busySide(_ now: Pair, _ past: inout [Pair], torso t: Double, reach: Double) -> Move? {
        past.removeAll { $0.time < now.time - 6.5 || $0.time > now.time }
        // elmozdulás az utolsó 0,2 mp-ben
        let recent = past.filter { $0.time > now.time - 0.2 }
        let left = recent.map { distance($0.left, now.left) }.max() ?? 0
        let right = recent.map { distance($0.right, now.right) }.max() ?? 0
        past.append(now)
        if max(left, right) > reach * t, max(left, right) > 1.7 * min(left, right) { return left > right ? .stompLeft : .stompRight }
        // a csípőhöz képest mennyivel van feljebb a megszokottnál
        func rise(_ y: (Pair) -> Double) -> Double {
            y(now) - now.root - past.map { y($0) - $0.root }.sorted()[(past.count - 1) / 2]
        }
        let up = (left: rise { $0.left.y }, right: rise { $0.right.y })
        if up.left > reach * t, up.left - up.right > reach * t { return .stompLeft }
        if up.right > reach * t, up.right - up.left > reach * t { return .stompRight }
        return nil
    }

    private func legMoves(_ pose: BodyPose, torso t: Double) -> Set<Move> {
        guard let root = pose[.root] else { return [] }
        let rise = root.y - base.hipHeight
        guard let baseAnkle = base.ankleHeight, let ankle = pose.ankleHeight,
              let left = pose[.leftAnkle], let right = pose[.rightAnkle] else {
            // Boka nélkül (elmosódott vagy a képen kívül van) az egész felsőtestnek kell emelkednie.
            guard let neck = pose[.neck] else { return [] }
            return min(rise, neck.y - base.hipHeight - t) > 0.16 * t ? [.jump, .hop] : []
        }
        if abs(left.x - right.x) > 1.05 * t { return [.wideStance] }
        // az alacsonyabb láb számít, a felemelt térd nem guggolás
        if root.y - min(left.y, right.y) < 0.76 * (base.hipHeight - baseAnkle) { return [.squat] }
        if ankle > baseAnkle + 0.13 * t, rise > 0.13 * t { return [.jump, .hop] }
        return []
    }

    /// Lépés: a csípő, a nyak és a lábak együtt kerülnek odébb rövid idő alatt. A kiinduló hely mindegy.
    private mutating func stepMoves(_ pose: BodyPose, torso t: Double) -> Set<Move> {
        guard let root = pose[.root], let neck = pose[.neck] else { return [] }
        var ankles: Double?
        if let left = pose[.leftAnkle], let right = pose[.rightAnkle] { ankles = (left.x + right.x) / 2 }
        let place = Place(time: pose.time, root: root.x, neck: neck.x, ankles: ankles)
        path.removeAll { $0.time < pose.time - 0.6 || $0.time > pose.time }
        defer { path.append(place) }
        func moved(_ side: Double) -> Bool {
            path.contains { old in
                let feet = zip2(place.ankles, old.ankles).map { ($0 - $1) * side } ?? .infinity
                return (place.root - old.root) * side > 0.45 * t && (place.neck - old.neck) * side > 0.35 * t && feet > 0.38 * t
            }
        }
        return moved(-1) ? [.stepLeft] : moved(1) ? [.stepRight] : []
    }

    private func zip2(_ a: Double?, _ b: Double?) -> (Double, Double)? {
        guard let a, let b else { return nil }
        return (a, b)
    }

    /// A levegőben senki sem marad fél másodpercnél sokkal tovább: ha mégis „ugrik”, akkor arrébb állt.
    private mutating func isStuck(_ moves: Set<Move>, at time: Double) -> Bool {
        guard let move = moves.first(where: { $0 == .jump || $0 == .squat }) else { held = nil; return false }
        if held?.move != move { held = (move, time) }
        return time - held!.since > (move == .jump ? 0.9 : 5)
    }

    /// Ütés oldalra vagy előre: az ököl és a könyök is vállmagasságban van. A kamera felé ütő kar rövidnek
    /// látszik, ezért a hossza nem számít. Boksztartásban a könyök lent marad.
    private func isPunching(_ pose: BodyPose, _ wrist: Joint, _ elbow: Joint, other: Joint, torso t: Double) -> Bool {
        guard let neck = pose[.neck], let fist = pose[wrist] else { return false }
        func isAtShoulder(_ y: Double) -> Bool { y > neck.y - 0.3 * t && y <= neck.y + 0.25 * t }
        guard isAtShoulder(fist.y) else { return false }
        if let elbow = pose[elbow] { return elbow.y > neck.y - 0.4 * t }
        // eltakart könyöknél a másik kéz dönt: ha az is fent van, inkább nem ütés
        return pose[other].map { !isAtShoulder($0.y) } ?? false
    }

    /// Csak a kezek összeérkezése számít, az összetett kéz nem.
    private mutating func isClapping(_ pose: BodyPose, torso t: Double) -> Bool {
        guard let l = pose[.leftWrist], let r = pose[.rightWrist], let root = pose[.root] else { return false }
        let gap = distance(l, r)
        if gap > 0.6 * t { clapArmed = true; clapStart = nil }
        guard gap < 0.38 * t, (l.y + r.y) / 2 > root.y + 0.1 * t else { return false }
        if clapArmed { clapArmed = false; clapStart = pose.time }
        return clapStart.map { pose.time - $0 < 0.3 } ?? false
    }

    /// Lassan követi, ha a játékos közelebb vagy távolabb lép.
    private mutating func adapt(to pose: BodyPose) {
        guard let torso = pose.torso, let root = pose[.root] else { return }
        let dt = min(0.1, max(0, pose.time - (lastTime ?? pose.time)))
        let k = 1 - exp(-dt / 0.7)
        base.torso += k * (torso - base.torso)
        base.hipHeight += k * (root.y - base.hipHeight)
        if let old = base.ankleHeight, let new = pose.ankleHeight { base.ankleHeight = old + k * (new - old) }
    }
}
