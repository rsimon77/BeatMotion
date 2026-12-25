/// Hosszú akadály, amely mellett, fölött vagy alatt egy ideig jó helyen kell maradni.
public enum HoldKind: String, Codable, CaseIterable, Sendable {
    /// Fal a bal oldalon: jobbra kell állni.
    case wallLeft
    /// Fal a jobb oldalon: balra kell állni.
    case wallRight
    /// Fal két oldalon: középen kell maradni.
    case wallBoth
    /// Tömb középen: terpesz.
    case block
    /// Gerenda fent: guggolás.
    case beam
    /// Lábcsík: az a láb kint marad rajta.
    case stripLeft, stripRight

    public var title: String {
        switch self {
        case .wallLeft: "JOBBRA!"
        case .wallRight: "BALRA!"
        case .wallBoth: "KÖZÉPRE!"
        case .block: "TERPESZ!"
        case .beam: "GUGGOLJ!"
        case .stripLeft, .stripRight: "MARADJ RAJTA!"
        }
    }

    public var mirrored: HoldKind {
        switch self {
        case .wallLeft: .wallRight
        case .wallRight: .wallLeft
        case .stripLeft: .stripRight
        case .stripRight: .stripLeft
        case .wallBoth, .block, .beam: self
        }
    }
}

public struct Hold: Codable, Equatable, Sendable {
    /// Kezdet és hossz ütésben.
    public var beat, length: Double
    public var kind: HoldKind
    public init(beat: Double, length: Double, kind: HoldKind) { self.beat = beat; self.length = length; self.kind = kind }
    public var end: Double { beat + length }
}

/// A zene egy része; a következő kezdetéig tart.
public struct SectionSpan: Codable, Equatable, Sendable {
    /// Zenei idő (mp).
    public var start: Double
    public var section: MusicSection
    public init(start: Double, section: MusicSection) { self.start = start; self.section = section }
}
