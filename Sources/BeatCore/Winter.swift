import Foundation

/// A cím alapján ismeri fel a téli és karácsonyi zenét, hogy havas világot kapjon.
public enum Winter {
    private static let signs: [Unicode.Scalar] = ["🎄", "⛄", "☃", "❄", "🎅", "🤶", "⛸", "🎿"]
    /// Ékezet nélkül is egyértelmű szókezdetek.
    private static let starts = ["christmas", "xmas", "karacsony", "winter", "snow", "jingle", "mikulas", "telapo",
                                 "szenteste", "frozen", "pelyhes", "hopehely", "hoember", "havaz", "korcsolya", "szanko"]
    /// Csak így, egész szóként.
    private static let words: Set<String> = ["tél", "téli", "télen", "hó", "havas", "santa", "advent", "noel", "noël"]

    public static func matches(title: String) -> Bool {
        if title.unicodeScalars.contains(where: signs.contains) { return true }
        return title.precomposedStringWithCanonicalMapping.lowercased()
            .split { !$0.isLetter }
            .contains { word in
                let plain = word.folding(options: .diacriticInsensitive, locale: nil)
                return words.contains(String(word)) || starts.contains { plain.hasPrefix($0) }
            }
    }
}
