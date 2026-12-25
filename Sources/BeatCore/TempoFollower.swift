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
    /// A legutóbbi váltás helye: az előtte szóló rácshoz már nem hasonlítunk.
    private var switched = -Double.infinity
    /// Ennyi idővel előbb nem írjuk át a pályát, mert a játékos már készül rá.
    public static let notice = 2.5
    /// Legalább ennyi ideje tisztán hallható ritmus kell, különben beszéd vagy zaj is „tempót” adna.
    static let minimumClear = 8.0

    public init(known: BeatGrid) { self.known = known }

    /// - Parameters:
    ///   - heard: a legutóbbi szakasz elemzése.
    ///   - clearSince: mióta tiszta a ritmus a szakasz végéig; `now`: a szakasz vége (zenei idő).
    ///   - current: a rács, amelyre a pálya éppen épül.
    public mutating func hear(_ heard: BeatGrid, clearSince: Double?, now: Double, current: BeatGrid) -> Update {
        guard let from = clearSince, now - from >= Self.minimumClear else {
            pending = nil
            return .same
        }
        // Közvetlenül a váltás körül még a régi rácsot látnánk, és ugyanazt a váltást jelentenénk újra.
        // (Jóval korábbi idő visszatekerés: ott a váltás nem számít.)
        guard now < switched - 10 || now >= switched + 2 else { pending = nil; return .same }
        let recent = max(now - 5, now >= switched ? switched : -.infinity)...now
        let tempoAt = max(now - 3, now >= switched ? switched + 1 : -.infinity)
        let ratio = heard.localBPM(at: now - 3) / current.localBPM(at: tempoAt)
        let knowsFuture = current.anchors[current.anchors.count - 1] > now + Self.notice
        // Ismert klip dob nélküli részén az elemző másfélszeres ütemközt is hallhat; ilyenkor a teljes felvétel ritmusa a jó.
        if knowsFuture, (0.64...0.69).contains(ratio) {
            pending = nil
            return .same
        }
        // A fele és a dupla tempó ugyanaz a ritmus, csak másképp számolva.
        let heard = switch ratio {
        case 0.49...0.51: heard.scaled(by: 2)
        case 1.94...2.06: Self.halved(heard, like: current, now: now)
        // Az elemző maga is hallhat fele tempót, a másik ütéstől számolva: ez sem váltás.
        case 0.97...1.03: Self.halved(heard.scaled(by: 2), like: current, now: now)
        default: heard
        }

        let error = Self.mismatch(heard, current, in: recent)
        let period = 60 / heard.localBPM(at: now - 2)
        if error < 0.12 * period {
            pending = nil
            learn(heard, from: from, now: now)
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
        switched = now + Self.notice
        return .changed(current.spliced(with: heard, from: now + Self.notice), from: now + Self.notice)
    }

    /// Fele tempónál minden második ütés marad: az a fele, amelyik a mostani rácsra esik.
    private static func halved(_ heard: BeatGrid, like current: BeatGrid, now: Double) -> BeatGrid {
        var shifted = heard
        shifted.anchors = heard.anchors.count > 1 ? Array(heard.anchors.dropFirst()) : [heard.anchors[0] + heard.period]
        let recent = (now - 5)...now
        let a = heard.scaled(by: 0.5), b = shifted.scaled(by: 0.5)
        return mismatch(a, current, in: recent) <= mismatch(b, current, in: recent) ? a : b
    }

    /// Mennyire esnek a hallott ütések a `current` rácsra (mp), a fele és a dupla tempót ugyanannak véve.
    /// `nil`, ha a mérésből nem dönthető el (másfélszeres ütemköz).
    static func difference(_ heard: BeatGrid, from current: BeatGrid, now: Double) -> Double? {
        let recent = (now - 5)...now
        let ratio = heard.localBPM(at: now - 3) / current.localBPM(at: now - 3)
        switch ratio {
        case 0.64...0.69, 1.45...1.55: return nil
        case 0.49...0.51: return mismatch(heard.scaled(by: 2), current, in: recent)
        case 1.94...2.06: return mismatch(halved(heard, like: current, now: now), current, in: recent)
        case 0.97...1.03: return mismatch(halved(heard.scaled(by: 2), like: current, now: now), current, in: recent)
        default: return mismatch(heard, current, in: recent)
        }
    }

    private mutating func learn(_ heard: BeatGrid, from: Double, now: Double) {
        guard Self.mismatch(heard, known, in: from...now) > 0.015 else { return }
        known = known.spliced(with: heard, from: from, to: now)
        known.confidence = max(known.confidence, 0.5)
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
