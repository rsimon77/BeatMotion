import BeatCore
import SwiftUI

/// Nappali TV-re, 3 méterről olvasható: nagy betűk, kevés elem.
enum Theme {
    static let night = Color(red: 0.082, green: 0.039, blue: 0.200)   // #150A33
    static let dusk = Color(red: 0.176, green: 0.082, blue: 0.361)    // #2D155C
    static let violet = Color(red: 0.706, green: 0.420, blue: 1.0)    // #B46BFF lila
    static let turquoise = Color(red: 0.184, green: 0.902, blue: 0.827)  // #2FE6D3 türkiz
    static let sun = Color(red: 1.0, green: 0.302, blue: 0.553)       // #FF4D8D
    static let gold = Color(red: 1.0, green: 0.831, blue: 0.369)      // #FFD45E, fő gomb és COMBO
    static let text = Color(red: 0.945, green: 0.918, blue: 1.0)      // #F1EAFF

    static func display(_ size: CGFloat) -> Font { .system(size: size, weight: .black).width(.expanded) }
    static func body(_ size: CGFloat, _ weight: Font.Weight = .semibold) -> Font { .system(size: size, weight: weight, design: .rounded) }
}

extension PlayerID {
    var color: Color { self == .first ? Theme.violet : Theme.turquoise }
}

extension BeatGrid {
    /// „128 BPM”, változó tempójú zenénél „95–130 BPM”.
    var tempoText: String {
        let range = tempoRange
        return range.count == 1 ? "\(range.lowerBound) BPM" : "\(range.lowerBound)–\(range.upperBound) BPM"
    }
}
