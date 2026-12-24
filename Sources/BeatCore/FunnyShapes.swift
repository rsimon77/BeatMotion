/// Néha vicces alakzat jön a szokásos helyett: átlagosan minden tizedik mozdulatnál, rendszertelenül.
public enum FunnyShapes {
    /// Két vicces alakzat között legalább és legfeljebb ennyi mozdulat a távolság.
    static let spacing = 5...15

    /// A `start`-tól kezdődő (most készült) mozdulatok közül megjelöli a viccesnek szánttakat.
    /// Saját véletlenje van, így a mozdulatok választását nem változtatja meg.
    /// - Parameter warmUpEnd: eddig az ütésig bemelegítés van, addig nincs vicces alakzat.
    static func mark(_ events: inout [ChartEvent], from start: Int, warmUpEnd: Double?, seed: UInt64, play: UInt64) {
        var rng = SplitMix64(seed: seed &+ play &* 0x9E37_79B9_7F4A_7C15 ^ 0xF0_77E5)
        let firstEligible = events.firstIndex { $0.beat >= warmUpEnd ?? -.infinity } ?? events.count
        // az első is olyan, mintha közvetlenül előtte lett volna egy
        var previous = events[..<start].lastIndex(where: \.isFunny) ?? firstEligible - 1
        for i in max(start, firstEligible)..<events.count {
            // Ekkora eséllyel egyenletesen oszlik el a távolság, akkor is, ha a pálya közben megújul.
            let distance = i - previous
            guard distance >= spacing.lowerBound,
                  Int.random(in: 0..<max(1, spacing.upperBound + 1 - distance), using: &rng) == 0 else { continue }
            events[i].isFunny = true
            previous = i
        }
    }
}
