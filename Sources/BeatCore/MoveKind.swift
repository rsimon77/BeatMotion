/// Egy mozdulatfajta: melyik végtag, milyen magasra, és a saját oldalán vagy keresztbe.
public struct MoveKind: Hashable, Codable, Sendable {
    public enum Zone: String, CaseIterable, Codable, Sendable { case low, mid, high }
    public enum Side: String, CaseIterable, Codable, Sendable { case own, cross }

    public var limb: Limb, zone: Zone, side: Side

    public init(limb: Limb, zone: Zone, side: Side) {
        self.limb = limb
        self.zone = zone
        self.side = side
    }

    /// A profilfájlban használt név, pl. "leftHand.high.own".
    public var key: String { "\(limb.rawValue).\(zone.rawValue).\(side.rawValue)" }

    /// 12 kezes és 8 lábas mozdulat; lábbal nincs magas.
    public static let all: [MoveKind] = Limb.allCases.flatMap { limb in
        Zone.allCases.filter { !limb.isFoot || $0 != .high }.flatMap { zone in
            Side.allCases.map { MoveKind(limb: limb, zone: zone, side: $0) }
        }
    }
}
