import BeatCore
import MotionKit
import SwiftUI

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
