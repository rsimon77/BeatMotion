import CoreGraphics

/// A játékképernyő elrendezése: a jobb oldali oszlop és a videó helye. A pálya a maradék bal oldalt kapja.
struct GameFrames: Equatable {
    enum Video {
        /// Nagyban, az oszlop tetején.
        case large
        /// Kikapcsolt YouTube-videó: a szabályok miatt látható marad, a legkisebb méretben a sarokban.
        case corner
        /// Kikapcsolt helyi videó: csak a hang szól.
        case hidden
        /// A zenének nincs videója.
        case absent
    }

    /// A YouTube-lejátszó megengedett legkisebb oldala.
    static let cornerSide: CGFloat = 200
    static let padding: CGFloat = 16

    /// A jobb oldali oszlop teljes szélessége; a videó benne legalább 480×270.
    static func columnWidth(in total: CGFloat) -> CGFloat { max(512, total * 0.33) }

    /// Nulla, ha nincs oszlop.
    var columnWidth: CGFloat = 0
    var video: CGRect?
    /// A kamerakép és a sziluett helye az oszlopban; `nil`, ha nincs oszlop, vagy éppen nem táncolnak.
    var dancers: CGRect?

    init(size: CGSize, video place: Video, showsCamera: Bool, isDancing: Bool) {
        let padding = Self.padding, side = Self.cornerSide
        let camera = showsCamera && isDancing
        // A nagy videó mindig oszlopot kap, a kicsi táncon kívül egy keskenyet, hogy semmit ne takarjon.
        switch place {
        case .large: columnWidth = Self.columnWidth(in: size.width)
        case .corner: columnWidth = !isDancing ? side + 2 * padding : camera ? Self.columnWidth(in: size.width) : 0
        case .hidden: columnWidth = camera ? Self.columnWidth(in: size.width) : 0
        case .absent: columnWidth = 0
        }
        let left = size.width - columnWidth + padding, width = columnWidth - 2 * padding
        var top = padding, bottom = size.height - padding
        switch place {
        case .large:
            let large = CGRect(x: left, y: padding, width: width, height: width * 9 / 16)
            video = large
            top = large.maxY + padding
        case .corner:
            let small = CGRect(x: size.width - padding - side, y: size.height - padding - side,
                               width: side, height: side)
            video = small
            bottom = small.minY - padding
        case .hidden, .absent: break
        }
        if columnWidth > 0, isDancing {
            dancers = CGRect(x: left, y: top, width: width, height: max(0, bottom - top))
        }
    }
}
