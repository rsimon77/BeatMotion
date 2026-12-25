import Foundation

/// Az út sebessége a zene részeihez igazodik: nyugodtnál lassabb, csúcspontnál gyorsabb. A váltás sima, az ütések
/// és a tempó apró egyenetlensége nem rángathatja.
public struct Road: Equatable, Sendable {
    /// Ekkora távolságonként ismétlődnek az út menti tárgyak és a keresztvonalak.
    public static let spacing = 6.0
    /// Ennyi ütésen belül már nem változhat a pálya.
    public static let previewBeats = 8.0
    /// Ilyen messziről látszanak az akadályok (m).
    public static let visibleDistance = 52.0
    /// A leglassabb úton ennyi idővel előre látszik egy akadály (mp).
    public static let longestPreview = visibleDistance / 17
    /// Ennyi ideig tart egy sebességváltás (mp).
    public static let ramp = 2.5

    private struct Change: Equatable, Sendable { var start, from, to: Double }

    /// Ennél a zenei időnél nulla a megtett út.
    public let origin: Double
    private let first: Double
    private let difficulty: Difficulty, isCalm: Bool
    private var changes: [Change] = []

    /// - Parameter isCalm: a „mozgás csökkentése” beállítás; végig egyforma, lassú út.
    public init(origin: Double = 0, section: MusicSection = .groove, difficulty: Difficulty = .normal, isCalm: Bool = false) {
        self.origin = origin
        self.difficulty = difficulty
        self.isCalm = isCalm
        first = Self.speed(section, difficulty, isCalm: isCalm)
    }

    /// Méter másodpercenként.
    public static func speed(_ section: MusicSection, _ difficulty: Difficulty, isCalm: Bool) -> Double {
        let full = switch section {
        case .calm: 20.0
        case .groove: 26.0
        case .intense: 32.0
        }
        return (isCalm ? 20 : full) * (difficulty == .kids ? 0.85 : 1)
    }

    /// `time`-tól simán az új rész sebességére vált. Az addig megtett út nem változik, a későbbre tervezett váltások törlődnek.
    public mutating func change(to section: MusicSection, at time: Double) {
        changes.removeAll { $0.start >= time }
        let from = speed(at: time), to = Self.speed(section, difficulty, isCalm: isCalm)
        if from != to || changes.last.map({ $0.to != to }) ?? false { changes.append(Change(start: time, from: from, to: to)) }
    }

    public func speed(at time: Double) -> Double {
        guard let change = changes.last(where: { $0.start <= time }) else { return first }
        let x = min(1, (time - change.start) / Self.ramp)
        return change.from + (change.to - change.from) * x * x * (3 - 2 * x)
    }

    /// Megtett út méterben; a sebesség pontos integrálja.
    public func travel(at time: Double) -> Double { distance(at: time) - distance(at: origin) }

    private func distance(at time: Double) -> Double {
        guard let start = changes.first?.start, time > start else { return first * time }
        var sum = first * start
        for (i, change) in changes.enumerated() where change.start < time {
            let end = i + 1 < changes.count ? min(time, changes[i + 1].start) : time
            let length = end - change.start, x = min(1, length / Self.ramp)
            sum += change.from * length
                + (change.to - change.from) * (Self.ramp * (x * x * x - x * x * x * x / 2) + max(0, length - Self.ramp))
        }
        return sum
    }
}
