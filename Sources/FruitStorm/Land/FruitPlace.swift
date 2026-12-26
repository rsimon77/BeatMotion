/// A Gyümölcsvihar helyszínei; a tájukat a `land` adja.
package enum FruitPlace: String, CaseIterable, Sendable {
    case beach, waterfall, orchard, snow, moon

    package var title: String {
        switch self {
        case .beach: "Tengerpart"
        case .waterfall: "Őserdei vízesés"
        case .orchard: "Gyümölcsöskert"
        case .snow: "Havas hegyek"
        case .moon: "Holdbázis"
        }
    }
}
