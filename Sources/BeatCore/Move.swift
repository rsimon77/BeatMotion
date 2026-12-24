public enum Move: String, Codable, CaseIterable, Sendable {
    case leftHandUp = "raise_left_hand"
    case rightHandUp = "raise_right_hand"
    case bothHandsUp = "raise_both_hands"
    case wideStance = "wide_stance"
    case squat
    case leanLeft = "lean_left"
    case leanRight = "lean_right"
    case clap
    case jump
    case stepLeft = "step_left"
    case stepRight = "step_right"
    case punchLeft = "punch_left"
    case punchRight = "punch_right"
    case clapUp = "clap_up"
    // padlókockák
    case stompLeft = "stomp_left"
    case stompRight = "stomp_right"
    case hop
    // kezek
    case armsOut = "arms_out"
    case fistsLeft = "fists_left"
    case fistsRight = "fists_right"
    // láb és kéz egyszerre
    case star
    case widePunchLeft = "wide_punch_left"
    case widePunchRight = "wide_punch_right"
    case kneeLeft = "knee_left"
    case kneeRight = "knee_right"
    case kickLeft = "kick_left"
    case kickRight = "kick_right"
    case squatUp = "squat_up"
    case jumpUp = "jump_up"

    public var title: String {
        switch self {
        case .leftHandUp: "Bal kéz fel"
        case .rightHandUp: "Jobb kéz fel"
        case .bothHandsUp: "Két kéz fel"
        case .wideStance: "Terpesz"
        case .squat: "Guggolás"
        case .leanLeft: "Hajolj balra"
        case .leanRight: "Hajolj jobbra"
        case .clap: "Taps"
        case .jump: "Ugrás"
        case .stepLeft: "Lépj balra"
        case .stepRight: "Lépj jobbra"
        case .punchLeft: "Üss balra"
        case .punchRight: "Üss jobbra"
        case .clapUp: "Taps fent"
        case .stompLeft: "Tappants ballal"
        case .stompRight: "Tappants jobbal"
        case .hop: "Páros ugrás"
        case .armsOut: "Karok oldalra"
        case .fistsLeft: "Két ököl balra"
        case .fistsRight: "Két ököl jobbra"
        case .star: "Csillag"
        case .widePunchLeft: "Terpesz, üss balra"
        case .widePunchRight: "Terpesz, üss jobbra"
        case .kneeLeft: "Bal térd, jobb kéz"
        case .kneeRight: "Jobb térd, bal kéz"
        case .kickLeft: "Rúgás balra"
        case .kickRight: "Rúgás jobbra"
        case .squatUp: "Guggolj, kezek fel"
        case .jumpUp: "Ugorj, kezek fel"
        }
    }

    /// Csak látható bokával ismerhető fel. Az ugrás és a lépés a csípőn és a nyakon is látszik.
    public var needsLegs: Bool {
        switch self {
        case .wideStance, .squat, .stompLeft, .stompRight, .star, .widePunchLeft, .widePunchRight,
             .kneeLeft, .kneeRight, .kickLeft, .kickRight, .squatUp: true
        default: false
        }
    }
    public var usesLegs: Bool { needsLegs || isJump || isStep }
    public var usesArms: Bool {
        switch self {
        case .leftHandUp, .rightHandUp, .bothHandsUp, .clap, .clapUp, .punchLeft, .punchRight, .armsOut, .fistsLeft, .fistsRight,
             .star, .widePunchLeft, .widePunchRight, .kneeLeft, .kneeRight, .squatUp, .jumpUp: true
        default: false
        }
    }
    /// Fárasztó vagy súlyponthelyezős mozdulat, utána kell egy kis idő. A tappantás gyorsan jöhet egymás után.
    public var isDemanding: Bool { needsLegs && !isStomp || isJump }
    /// Amelyik lábat fel kell emelni hozzá: -1 bal, 1 jobb, 0 egyik sem.
    var liftedFoot: Int {
        switch self {
        case .stompLeft, .kneeLeft, .kickLeft: -1
        case .stompRight, .kneeRight, .kickRight: 1
        default: 0
        }
    }
    public var isStep: Bool { self == .stepLeft || self == .stepRight }
    public var isStomp: Bool { self == .stompLeft || self == .stompRight }
    public var isJump: Bool { self == .jump || self == .hop || self == .jumpUp }

    /// Ugyanez a másik oldalra.
    public var mirrored: Move {
        let pairs: [(Move, Move)] = [(.leftHandUp, .rightHandUp), (.leanLeft, .leanRight), (.stepLeft, .stepRight),
                                     (.punchLeft, .punchRight), (.stompLeft, .stompRight), (.fistsLeft, .fistsRight),
                                     (.widePunchLeft, .widePunchRight), (.kneeLeft, .kneeRight),
                                     (.kickLeft, .kickRight)]
        for (left, right) in pairs {
            if self == left { return right }
            if self == right { return left }
        }
        return self
    }
}

public enum Difficulty: String, Codable, CaseIterable, Sendable {
    case kids, easy, normal

    public var title: String {
        switch self {
        case .kids: "Könnyű"
        case .easy: "Közepes"
        case .normal: "Nehéz"
        }
    }

    public var movesPerMinute: ClosedRange<Double> {
        switch self {
        case .kids: 45...100
        case .easy: 70...105
        case .normal: 95...135
        }
    }
    /// Ennél többet (mp) sosem kell várni két mozdulat között.
    public var longestWait: Double {
        switch self {
        case .kids: 1.2
        case .easy: 1.05
        case .normal: 0.86
        }
    }

    /// 1, 2 vagy 3.
    public var level: Int { Self.allCases.firstIndex(of: self)! + 1 }
    /// A következő fokozat; a harmadik után nincs több.
    public var next: Difficulty? { level < Self.allCases.count ? Self.allCases[level] : nil }

    public var toleranceScale: Double { self == .kids ? 1.5 : 1 }
}
