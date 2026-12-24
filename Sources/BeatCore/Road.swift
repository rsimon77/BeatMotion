import Foundation

/// Az út végig egyenletes sebességgel gördül. A sebesség a zene átlagos tempójához illik, de zene közben
/// nem változik: az ütések apró egyenetlensége és a tempóváltás sem rángathatja.
public struct Road: Equatable, Sendable {
    /// Ekkora távolságonként ismétlődnek az út menti tárgyak és a keresztvonalak.
    public static let spacing = 6.0
    /// Ennyi ütéssel előbb tűnik fel egy akadály.
    public static let previewBeats = 8.0

    /// Méter másodpercenként.
    public var speed: Double
    /// Ennél a zenei időnél nulla a megtett út.
    public var origin: Double

    public init(speed: Double = 12, origin: Double = 0) { self.speed = speed; self.origin = origin }

    /// Egyenletes tempójú zenénél a keresztvonalak éppen ütésre érnek a célvonalhoz.
    public init(grid: BeatGrid, start: Double = 0) {
        let range = grid.tempoRange
        let bpm = Double(range.lowerBound + range.upperBound) / 2
        self.init(speed: min(15, max(11, Self.spacing * bpm / 60)),
                  origin: grid.time(atBeat: (grid.beat(at: start) / 4).rounded() * 4))
    }

    /// Megtett út méterben.
    public func travel(at time: Double) -> Double { speed * (time - origin) }
}
