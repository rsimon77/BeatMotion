import Foundation

/// Hosszú zenénél félpercenként új világba visz az út. A váltás ütemhatáron,
/// egy rövid átvezető fényalagút alatt történik.
public enum WorldTour {
    private static let beatsPerWorld = 64.0
    /// Ennyi ütés alatt nyílik ki, majd zárul az átvezető.
    private static let fade = 3.0

    /// `veil`: 0 = teljes fény, 1 = a váltás pillanata. `levels`: ezeknél az ütéseknél új fokozat, vele új világ jön.
    public static func leg(atBeat beat: Double, levels: [Double] = []) -> (index: Int, veil: Double) {
        let index = max(0, Int((beat / beatsPerWorld).rounded(.down)))
        let nearest = max(1, (beat / beatsPerWorld).rounded()) * beatsPerWorld
        let distance = levels.map { abs(beat - $0) }.reduce(abs(beat - nearest), min)
        return (index + levels.filter { $0 <= beat }.count, max(0, 1 - distance / fade))
    }

    /// Elfér-e itt még egy átvezető úgy, hogy ne érjen össze egy másikkal.
    public static func hasRoom(atBeat beat: Double, levels: [Double]) -> Bool {
        let nearest = max(1, (beat / beatsPerWorld).rounded()) * beatsPerWorld
        return abs(beat - nearest) >= 4 * fade && levels.allSatisfy { abs(beat - $0) >= 8 * fade }
    }
}
