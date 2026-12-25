import BeatCore
import MotionKit
import SwiftUI

extension Theme {
    /// A bal és a jobb oldal színe minden helyszínen ugyanaz.
    static let left = Color(red: 0.133, green: 0.902, blue: 1.0)          // #22E6FF türkiz
    static let right = Color(red: 1.0, green: 0.239, blue: 0.745)         // #FF3DBE pink
    static let firstPlayer = Color(red: 1.0, green: 0.788, blue: 0.239)   // #FFC93D arany
    static let secondPlayer = Color(red: 0.486, green: 0.949, blue: 0.357) // #7CF25B zöld
}

extension PlayerID {
    var color: Color { self == .first ? Theme.firstPlayer : Theme.secondPlayer }
}

/// Melyik oldalhoz tartozik egy jel; ettől függ a színe.
enum BodySide: Equatable {
    case left, right, both

    init(_ move: Move) {
        switch move {
        case .leftHandUp, .leanLeft, .stepLeft, .punchLeft, .stompLeft, .fistsLeft, .widePunchLeft, .kneeLeft, .kickLeft:
            self = .left
        default:
            self = move.mirrored == move ? .both : .right
        }
    }

    var opposite: BodySide {
        switch self {
        case .left: .right
        case .right: .left
        case .both: .both
        }
    }

    var color: Color {
        switch self {
        case .left: Theme.left
        case .right: Theme.right
        case .both: .white
        }
    }
}

extension BeatGrid {
    /// „128 BPM”, változó tempójú zenénél „95–130 BPM”.
    var tempoText: String {
        let range = tempoRange
        return range.count == 1 ? "\(range.lowerBound) BPM" : "\(range.lowerBound)–\(range.upperBound) BPM"
    }
}
