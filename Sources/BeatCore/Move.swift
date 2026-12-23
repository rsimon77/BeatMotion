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
        }
    }

    /// Csak látható bokával ismerhető fel. Az ugrás és a lépés a csípőn és a nyakon is látszik.
    public var needsLegs: Bool { self == .wideStance || self == .squat }
    /// Fárasztó vagy súlyponthelyezős mozdulat, utána kell egy kis idő.
    public var isDemanding: Bool { needsLegs || self == .jump }
    public var isStep: Bool { self == .stepLeft || self == .stepRight }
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
        case .kids: 20...35
        case .easy: 35...50
        case .normal: 50...75
        }
    }

    /// 1, 2 vagy 3.
    public var level: Int { Self.allCases.firstIndex(of: self)! + 1 }
    /// A következő fokozat; a harmadik után nincs több.
    public var next: Difficulty? { level < Self.allCases.count ? Self.allCases[level] : nil }

    public var toleranceScale: Double { self == .kids ? 1.5 : 1 }
}
