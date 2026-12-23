import Foundation

/// Játék közben, folyamatosan hallgatott zenéből eldönti, hogy a tempó változott-e.
public struct TempoFollower: Sendable {
    public enum Update: Equatable, Sendable {
        case same
        /// Ugyanaz a zene, pontosabb ritmussal: az ütemszámok nem változnak.
        case refined(BeatGrid)
        /// Más tempó vagy ütemkezdet: `from` után új pálya kell.
        case changed(BeatGrid, from: Double)
    }

    /// Minden eddig megtanult ütés a valódi helyén; ezt érdemes a zenével elmenteni.
    public private(set) var known: BeatGrid
    private var pending: BeatGrid?
    /// Ennyi idővel előbb nem írjuk át a pályát, mert a játékos már készül rá.
    static let notice = 2.5
    static let minimumConfidence = 0.5

    public init(known: BeatGrid) { self.known = known }

    /// - Parameters:
    ///   - heard: a legutóbbi szakasz elemzése.
    ///   - from: a szakasz kezdete, `now`: a vége (zenei idő).
    ///   - current: a rács, amelyre a pálya éppen épül.
    public mutating func hear(_ heard: BeatGrid, from: Double, now: Double, current: BeatGrid) -> Update {
        guard heard.confidence >= Self.minimumConfidence else { return .same }
        let ratio = heard.localBPM(at: now - 3) / current.localBPM(at: now - 3)
        // A fele és a dupla tempó ugyanaz a ritmus, csak másképp számolva.
        let heard = abs(ratio - 0.5) < 0.02 ? heard.scaled(by: 2) : abs(ratio - 2) < 0.06 ? heard.scaled(by: 0.5) : heard

        let error = Self.mismatch(heard, current, in: (now - 5)...now)
        let period = 60 / heard.localBPM(at: now - 2)
        if error < 0.12 * period {
            pending = nil
            learn(heard, from: from, now: now)
            let knowsFuture = current.anchors[current.anchors.count - 1] > now + Self.notice
            let ahead = knowsFuture ? error : Self.mismatch(heard, current, in: now...(now + 10))
            guard ahead > (knowsFuture ? 0.05 : 0.015) else { return .same }
            return .refined(current.spliced(with: heard, from: now + Self.notice))
        }

        // Egyetlen eltérő mérés lehet tévedés is; a második megerősíti.
        guard let earlier = pending, Self.mismatch(heard, earlier, in: (now - 5)...now) < 0.12 * period else {
            pending = heard
            return .same
        }
        pending = nil
        learn(heard, from: from, now: now)
        return .changed(current.spliced(with: heard, from: now + Self.notice), from: now + Self.notice)
    }

    private mutating func learn(_ heard: BeatGrid, from: Double, now: Double) {
        guard Self.mismatch(heard, known, in: from...now) > 0.015 else { return }
        known = known.spliced(with: heard, from: from, to: now)
    }

    /// Két rács ütéseinek jellemző (80%-os) távolsága az adott időszakban.
    static func mismatch(_ a: BeatGrid, _ b: BeatGrid, in range: ClosedRange<Double>) -> Double {
        var errors: [Double] = []
        var k = a.beat(at: range.lowerBound).rounded(.up)
        while case let t = a.time(atBeat: k), t <= range.upperBound {
            errors.append(abs(b.time(atBeat: b.beat(at: t).rounded()) - t))
            k += 1
        }
        errors.sort()
        return errors.isEmpty ? 0 : errors[Int(Double(errors.count - 1) * 0.8)]
    }
}
