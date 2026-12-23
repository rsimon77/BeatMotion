import Foundation

/// Az út haladása az ütemekhez kötve: gyorsabb zenére gyorsabban fut, és minden ütésre lendül egyet.
public enum Road {
    public static let metresPerBeat = 6.0
    /// Ennyi ütéssel előbb tűnik fel egy akadály.
    public static let previewBeats = 8.0
    /// 0 = egyenletes, 1 = két ütés között megáll.
    private static let push = 0.4

    /// Megtett út méterben. Egész ütemeknél pontosan ütemenként `metresPerBeat`, így a kapuk ütésre érkeznek.
    public static func travel(atBeat beat: Double) -> Double {
        metresPerBeat * (beat + push * sin(beat * 2 * .pi) / (2 * .pi))
    }
}
