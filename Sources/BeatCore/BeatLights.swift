import Foundation

/// A boombox ütemfényei egy pillanatban. Minden érték folyamatos, és másodpercenként legfeljebb háromszor villan.
public struct BeatLights: Equatable, Sendable {
    /// A mélynyomó kilökése; az ütem első ütésén erősebb.
    public var kick: Double
    /// Csak az ütem első ütésén.
    public var bar: Double
    /// Pergő és taps: a kis lámpák.
    public var snare: Double
    /// Csúcspontnál az út szélén futó fény helye 0…1 között; 0: nincs fény.
    public var wave: Double
    /// 8 hangszínoszlop.
    public var levels: [Double]

    public static let off = BeatLights(kick: 0, bar: 0, snare: 0, wave: 0, levels: Array(repeating: 0, count: 8))

    public init(kick: Double, bar: Double, snare: Double, wave: Double, levels: [Double]) {
        self.kick = kick
        self.bar = bar
        self.snare = snare
        self.wave = wave
        self.levels = levels
    }

    public static let rise = 0.06, decay = 0.26
    /// Két felvillanás között legalább ennyi idő telik el.
    public static let gap = 1.0 / 3

    /// Egy egész zene pergőütései, legalább `gap` távolságra egymástól. Csúszó ablakon ritkítva a válogatás
    /// képkockánként más lenne, és a lámpa villódzna.
    public static func snares(in hits: [SectionFollower.Hit]) -> [SectionFollower.Hit] {
        var last = -Double.infinity
        return hits.sorted { $0.time < $1.time }.filter {
            guard $0.isHigh, $0.time - last >= gap else { return false }
            last = $0.time
            return true
        }
    }

    /// - Parameters:
    ///   - hits: a közelmúlt dobütései; a lámpa az ütés után `rise` idővel a legfényesebb.
    ///   - loudness: a zene ereje 0…1; `nil`, ha nem halljuk (ekkor a ritmus szerint villog), 0: csend.
    ///   - isCalm: a „mozgás csökkentése” beállítás.
    public static func at(time: Double, grid: BeatGrid, hits: [SectionFollower.Hit], loudness: Double?,
                          section: MusicSection, isCalm: Bool) -> BeatLights {
        let heard = min(1, max(0, loudness ?? 0.7))
        // halk zajra ne villogjon
        let power = min(1, heard / 0.15) * (0.65 + 0.35 * heard) * (isCalm ? 1.0 / 3 : 1)
        guard power > 0 else { return .off }

        let beat = grid.beat(at: time), now = Int(beat.rounded(.down))
        var kick = 0.0, bar = 0.0, pulse = 0.0
        for k in (now - 2)...(now + 2) {
            let due = grid.time(atBeat: Double(k))
            // gyors zenénél csak minden második ütés
            guard k & 1 == 0 || grid.localBPM(at: due) <= 180.5 else { continue }
            let value = envelope(time - due)
            let first = k & 3 == 0
            kick = max(kick, value * (first ? 1 : 0.75))
            if first { bar = max(bar, value) }
            pulse = max(pulse, value)
        }

        var snare = 0.0, last = -Double.infinity
        for hit in hits.sorted(by: { $0.time < $1.time }) where hit.isHigh && hit.time - last >= gap {
            last = hit.time
            snare = max(snare, envelope(time - hit.time - rise))
        }

        // egyetlen hangerőnk van: az oszlopok az ütemből és a sorszámukból kapnak saját mozgást
        let levels = (0..<8).map { i in
            let speed = i % 3 == 0 ? 0.5 : 0.25
            let wobble = 0.5 + 0.5 * sin(2 * .pi * (beat * speed + Double(i) * 0.37))
            let low = 1 - Double(i) / 9
            return power * (0.15 + 0.45 * wobble + 0.4 * pulse * low)
        }
        let bars = beat / 4
        return BeatLights(kick: kick * power, bar: bar * power, snare: snare * power,
                          wave: section == .intense && !isCalm ? bars - bars.rounded(.down) : 0, levels: levels)
    }

    /// `dt` az ütéshez képest: előtte `rise` alatt fel, utána `decay` alatt le.
    private static func envelope(_ dt: Double) -> Double {
        func smooth(_ x: Double) -> Double { x * x * (3 - 2 * x) }
        if dt <= -rise || dt >= decay { return 0 }
        return dt < 0 ? smooth(1 + dt / rise) : 1 - smooth(dt / decay)
    }
}
