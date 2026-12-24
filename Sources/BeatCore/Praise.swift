/// Dicséretek magyarul. A hibát sem szidjuk.
public enum Praise {
    /// A minősítés állandó neve, az eredménytáblához.
    public static func title(of grade: Grade) -> String { String(words(grade)[0].dropLast()) }

    /// - Parameters:
    ///   - count: hányadik minősítés; ettől változatos a szöveg.
    ///   - combo: a mostani sorozat hossza ezzel a mozdulattal együtt.
    public static func text(for grade: Grade, count: Int, combo: Int) -> String {
        if grade != .miss, let special = streak(combo) { return special }
        let words = words(grade)
        return words[count % words.count]
    }

    /// Az eltalált vicces alakzat vidám köszöntése.
    public static func funny(count: Int) -> String {
        let words = ["Vicces!", "Hahaha!", "De mókás!"]
        return words[count % words.count]
    }

    /// Külön dicséret a sorozat kerek állomásainál.
    public static func streak(_ combo: Int) -> String? {
        switch combo {
        case 5: "Szép sorozat!"
        case 10: "Tűzben vagy!"
        case 25: "Elképesztő!"
        case 50: "Táncbajnok!"
        case 100: "Igazi sztár!"
        case 200: "Legenda vagy!"
        default: nil
        }
    }

    private static func words(_ grade: Grade) -> [String] {
        switch grade {
        case .perfect: ["Tökéletes!", "Zseniális!", "Csodás!"]
        case .great: ["Szuper!", "Nagyszerű!", "Remek!"]
        case .good: ["Ügyes!", "Ez az!", "Klassz!"]
        case .ok: ["Jó!", "Hajrá!", "Megvan!"]
        case .miss: ["Majdnem!", "Mindjárt megy!"]
        }
    }
}
