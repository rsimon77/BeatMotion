/// Kézmozdulat a célpont elérése alapján: elég, ha a kéz odaér a `Target` körébe, a könyök magassága nem számít.
/// A célpontok a játékos mostani helyéhez és saját testméretéhez igazodnak.
public enum HandReach {
    private typealias Hand = (wrist: SIMD2<Double>, tip: SIMD2<Double>)

    /// Amelyik mozdulatot a kezek elérése is bizonyíthatja (összetettnél a lábak mellett).
    public static let handMoves: Set<Move> = [
        .leftHandUp, .rightHandUp, .bothHandsUp, .punchLeft, .punchRight, .armsOut, .clap, .clapUp, .fistsLeft, .fistsRight,
    ]

    /// - Parameters:
    ///   - torso: a játékos törzshossza a kameraképen.
    ///   - detected: a már felismert mozdulatok; az összetett mozdulat lábmunkáját ebből tudjuk.
    public static func moves(in pose: BodyPose, torso: Double, detected: Set<Move> = []) -> Set<Move> {
        guard let neck = pose[.neck], torso > 0 else { return [] }
        let space = BodySpace(torso: torso, hipHeight: neck.y - torso, homeX: pose[.root]?.x ?? neck.x)
        /// A kézfej: a csuklótól a tenyérig.
        func hand(_ limb: Limb) -> (wrist: SIMD2<Double>, tip: SIMD2<Double>)? {
            guard let wrist = pose[limb.joint], let tip = limb.tip(in: pose) else { return nil }
            return (space.figure(wrist), space.figure(tip))
        }
        let left = hand(.leftHand), right = hand(.rightHand)
        let neckHeight = Double(NeonFigure.neutral.joints[.neck]!.y)

        /// A mozdulat kézi célpontjai a mintafigura nyakától számítva.
        func targets(_ move: Move) -> [(center: SIMD2<Double>, radius: Double)] {
            let lift = neckHeight - Double(NeonFigure(move).joints[.neck]!.y)
            return Target.targets(for: move).filter { $0.part == .hand }
                .map { (SIMD2<Double>($0.center) + [0, lift], Double($0.radius)) }
        }
        func isIn(_ hand: Hand?, _ target: (center: SIMD2<Double>, radius: Double)) -> Bool {
            hand.map { distance(from: target.center, toSegment: $0.wrist, $0.tip) <= target.radius } ?? false
        }
        func one(_ move: Move, _ hand: Hand?) -> Bool { targets(move).first.map { isIn(hand, $0) } ?? false }
        func both(_ move: Move) -> Bool {
            let t = targets(move)
            return t.count == 2 && isIn(left, t[0]) && isIn(right, t[1])
        }
        func together(_ move: Move) -> Bool {
            guard one(move, left), one(move, right), let left, let right else { return false }
            return length(left.tip - right.tip) < 0.38 * 0.72
        }
        // Kinyújtva oldalra: két kinyújtott kar nem ütés.
        func isOut(_ hand: Hand?, _ side: Double) -> Bool {
            hand.map { $0.tip.x * side > 0.75 && abs($0.tip.y - neckHeight) < 0.45 } ?? false
        }
        func isHigh(_ hand: Hand?) -> Bool { hand.map { $0.tip.y > neckHeight + 0.25 * 0.72 } ?? false }

        var moves: Set<Move> = []
        if both(.bothHandsUp) {
            moves.insert(.bothHandsUp)
        } else {
            if one(.leftHandUp, left), !isHigh(right) { moves.insert(.leftHandUp) }
            if one(.rightHandUp, right), !isHigh(left) { moves.insert(.rightHandUp) }
        }
        let punchLeft = one(.punchLeft, left) && !isOut(right, 1), punchRight = one(.punchRight, right) && !isOut(left, -1)
        if punchLeft { moves.insert(.punchLeft) }
        if punchRight { moves.insert(.punchRight) }
        if both(.armsOut) { moves.insert(.armsOut) }
        if together(.clap) { moves.insert(.clap) }
        if together(.clapUp) { moves.formUnion([.clap, .clapUp]) }
        for move in [Move.fistsLeft, .fistsRight] where both(move) { moves.insert(move) }

        if detected.contains(.wideStance) {
            if both(.star) { moves.insert(.star) }
            if one(.widePunchLeft, left), !isOut(right, 1) { moves.insert(.widePunchLeft) }
            if one(.widePunchRight, right), !isOut(left, -1) { moves.insert(.widePunchRight) }
        }
        if detected.contains(.squat), both(.squatUp) { moves.insert(.squatUp) }
        if detected.contains(.jump), both(.jumpUp) { moves.insert(.jumpUp) }
        // térdemelésnél a másik kéz megy fel
        if detected.contains(.stompLeft), one(.kneeLeft, right) { moves.insert(.kneeLeft) }
        if detected.contains(.stompRight), one(.kneeRight, left) { moves.insert(.kneeRight) }
        return moves
    }
}
