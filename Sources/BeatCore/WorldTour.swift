import Foundation

/// Hosszú zenénél nagyjából percenként új világba visz az út. A váltás ütemhatáron,
/// lágy elsötétülés alatt történik.
public enum WorldTour {
    private static let beatsPerWorld = 128.0
    private static let fade = 1.5

    /// `veil`: 0 = teljes fény, 1 = a váltás pillanata. `levels`: ezeknél az ütéseknél új fokozat, vele új világ jön.
    public static func leg(atBeat beat: Double, levels: [Double] = []) -> (index: Int, veil: Double) {
        let index = max(0, Int((beat / beatsPerWorld).rounded(.down)))
        let nearest = max(1, (beat / beatsPerWorld).rounded()) * beatsPerWorld
        let distance = levels.map { abs(beat - $0) }.reduce(abs(beat - nearest), min)
        return (index + levels.filter { $0 <= beat }.count, max(0, 1 - distance / fade))
    }
}
