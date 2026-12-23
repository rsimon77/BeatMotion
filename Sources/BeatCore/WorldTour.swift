import Foundation

/// Hosszú zenénél nagyjából percenként új világba visz az út. A váltás ütemhatáron,
/// lágy elsötétülés alatt történik.
public enum WorldTour {
    private static let beatsPerWorld = 128.0
    private static let fade = 1.5

    /// `veil`: 0 = teljes fény, 1 = a váltás pillanata.
    public static func leg(atBeat beat: Double) -> (index: Int, veil: Double) {
        let index = max(0, Int((beat / beatsPerWorld).rounded(.down)))
        let nearest = max(1, (beat / beatsPerWorld).rounded()) * beatsPerWorld
        return (index, max(0, 1 - abs(beat - nearest) / fade))
    }
}
