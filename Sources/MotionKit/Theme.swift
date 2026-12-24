import SwiftUI

/// Nappali TV-re, 3 méterről olvasható: nagy betűk, kevés elem.
package enum Theme {
    package static let night = Color(red: 0.082, green: 0.039, blue: 0.200)   // #150A33
    package static let dusk = Color(red: 0.176, green: 0.082, blue: 0.361)    // #2D155C
    package static let violet = Color(red: 0.706, green: 0.420, blue: 1.0)    // #B46BFF lila
    package static let turquoise = Color(red: 0.184, green: 0.902, blue: 0.827)  // #2FE6D3 türkiz
    package static let sun = Color(red: 1.0, green: 0.302, blue: 0.553)       // #FF4D8D
    package static let gold = Color(red: 1.0, green: 0.831, blue: 0.369)      // #FFD45E, fő gomb és COMBO
    package static let text = Color(red: 0.945, green: 0.918, blue: 1.0)      // #F1EAFF

    package static func display(_ size: CGFloat) -> Font { .system(size: size, weight: .black).width(.expanded) }
    package static func body(_ size: CGFloat, _ weight: Font.Weight = .semibold) -> Font { .system(size: size, weight: weight, design: .rounded) }
}

extension Theme {
    package static let panel = Color(red: 0.118, green: 0.058, blue: 0.263).opacity(0.94)
    package static let line = Color.white.opacity(0.16)
    package static let soft = text.opacity(0.78)
}
