import Foundation

/// Felbontásszabályozó: tartós túlterhelésnél vagy melegedésnél visszavesz, lassan adja vissza.
package struct RenderQuality {
    package private(set) var scale: CGFloat = 1
    package static let budget = 0.014
    private var total = 0.0, frames = 0, window = 0.0, calm = 0.0

    package init() {}

    /// A kimaradt képek alapján dönt. A mért grafikus idő félrevezető, ha a gép kis terhelésnél lassabb órajelre vált:
    /// ilyenkor a kisebb felbontás is ugyanannyi ideig készül.
    package mutating func record(delta: Double, thermal: ProcessInfo.ThermalState) {
        record(frameTime: delta > 0.025 ? delta : Self.budget * 0.5, delta: delta, thermal: thermal)
    }

    package mutating func record(frameTime: Double, delta: Double, thermal: ProcessInfo.ThermalState) {
        total += frameTime
        frames += 1
        window += delta
        guard window >= 1 else { return }
        let average = total / Double(frames)
        let hot = thermal == .serious || thermal == .critical
        if hot || average > Self.budget {
            scale = max(0.5, scale - 0.125)
            calm = 0
        } else if average < Self.budget * 0.6 {
            calm += window
            if calm >= 8 {
                scale = min(1, scale + 0.125)
                calm = 0
            }
        } else {
            calm = 0
        }
        total = 0
        frames = 0
        window = 0
    }
}
