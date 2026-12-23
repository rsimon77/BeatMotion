import Foundation

/// Ütemszám ↔ idő megfeleltetés. Egyetlen horgony állandó tempót jelent,
/// több horgony egymást követő ütések tényleges idejét (változó tempó).
public struct BeatGrid: Codable, Equatable, Sendable {
    /// Az utolsó horgony utáni tempó; állandó tempójú zenénél az egész számé.
    public var bpm: Double
    public var anchors: [Double]
    /// 0…1; 0,5 alatt a felületnek jeleznie kell a bizonytalanságot.
    public var confidence: Double

    public init(bpm: Double, anchors: [Double], confidence: Double) {
        precondition(bpm > 0 && !anchors.isEmpty)
        self.bpm = bpm
        self.anchors = anchors
        self.confidence = confidence
    }

    public var period: Double { 60 / bpm }

    /// Az első ütés előtti tempó változó zenénél az elejéből jön.
    private var firstPeriod: Double { anchors.count > 1 ? anchors[1] - anchors[0] : period }

    /// A legkisebb és legnagyobb tartós tempó, egészre kerekítve.
    public var tempoRange: ClosedRange<Int> {
        let tempos = zip(anchors.dropFirst(), anchors).map { 60 / ($0 - $1) }.sorted()
        guard tempos.count >= 8 else { return Int(bpm.rounded())...Int(bpm.rounded()) }
        let low = tempos[tempos.count / 10], high = tempos[tempos.count * 9 / 10]
        guard high / low > 1.03 else { let middle = Int(tempos[tempos.count / 2].rounded()); return middle...middle }
        return Int(low.rounded())...Int(high.rounded())
    }

    public func localBPM(at time: Double) -> Double {
        let b = beat(at: time)
        return 60 * 4 / (self.time(atBeat: b + 2) - self.time(atBeat: b - 2))
    }

    /// Dob nélküli átvezetőnél az elemző fél-, másfél- vagy dupla ütemközre ugorhat, pedig a zene nem lassul.
    /// Az ilyen, legfeljebb fél perces kitérőt az előtte és utána hallott tempó egyenletes ütéseivel tölti ki.
    /// A tartós tempóváltás és a lassú gyorsulás érintetlen marad.
    public func steadied() -> BeatGrid {
        let run = 8, longest = 30.0
        guard anchors.count > 2 * run else { return self }
        let gaps = zip(anchors.dropFirst(), anchors).map { $0 - $1 }
        func median(_ x: ArraySlice<Double>) -> Double { x.sorted()[x.count / 2] }
        func fits(_ gap: Double, _ period: Double, _ limit: Double = 0.12) -> Bool { abs(log(gap / period)) < limit }

        var beats = [anchors[0]], period = median(gaps.prefix(run)), i = 0
        /// `period` egyenletes ütései az utolsó jó ütéstől `end`-ig.
        func fill(to end: Double) {
            let start = beats[beats.count - 1], count = max(1, Int(((end - start) / period).rounded()))
            beats += (1...count).map { start + (end - start) * Double($0) / Double(count) }
        }
        while i < gaps.count {
            if fits(gaps[i], period) {
                beats.append(anchors[i + 1])
                i += 1
                period = median(gaps[max(0, i - run)..<i].filter { fits($0, period) }[...])
                continue
            }
            // visszatér-e hamarosan ugyanez a tempó?
            var back: Int?
            var j = i + 1
            while j + run <= gaps.count, anchors[j] - anchors[i] <= longest {
                if gaps[j..<(j + run)].allSatisfy({ fits($0, period) }) { back = j; break }
                j += 1
            }
            if let back {
                fill(to: anchors[back])
                i = back
                continue
            }
            let next = median(gaps[i..<min(gaps.count, i + run)])
            let isOctave = [2, 0.5].contains { fits(next, period * $0, 0.06) }
            if isOctave, anchors[anchors.count - 1] - anchors[i] <= longest {
                fill(to: anchors[anchors.count - 1])
                break
            }
            // valódi váltás: innen ez az új tempó
            beats += anchors[(i + 1)...min(gaps.count, i + run)]
            i = min(gaps.count, i + run)
            period = next
        }
        return BeatGrid(bpm: fits(self.period, period) ? bpm : 60 / period, anchors: beats, confidence: confidence)
    }

    /// Váltás más zenére vagy tempóra: `from`-ig ez a rács szól, utána a másik; az ütemszámozás folytatódik.
    /// `to` után visszatér ez a rács, ha ott már ismert ütései vannak.
    public func spliced(with other: BeatGrid, from: Double, to: Double? = nil) -> BeatGrid {
        var beats: [Double] = []
        for k in 0...max(0, Int(beat(at: from).rounded(.up))) {
            let t = time(atBeat: Double(k))
            if t < from { beats.append(t) }
        }
        let keepsFuture = to.map { anchors[anchors.count - 1] > $0 } ?? false
        let gap = 0.6 * min(other.period, beats.isEmpty ? other.period : 60 / localBPM(at: from))
        var k = other.beat(at: max(from, (beats.last ?? -.infinity) + gap)).rounded(.up)
        let end = keepsFuture ? to! : max(from + other.period, other.anchors[other.anchors.count - 1])
        repeat {
            beats.append(other.time(atBeat: k))
            k += 1
        } while other.time(atBeat: k) <= end
        if keepsFuture {
            let last = beats[beats.count - 1]
            beats += anchors.filter { $0 > last + gap }
        }
        return BeatGrid(bpm: keepsFuture ? bpm : other.bpm, anchors: beats, confidence: other.confidence)
    }

    public func time(atBeat beat: Double) -> Double {
        let last = Double(anchors.count - 1)
        if beat <= 0 { return anchors[0] + beat * firstPeriod }
        if beat >= last { return anchors[anchors.count - 1] + (beat - last) * period }
        let i = Int(beat)
        return anchors[i] + (beat - Double(i)) * (anchors[i + 1] - anchors[i])
    }

    public func beat(at time: Double) -> Double {
        if time <= anchors[0] { return (time - anchors[0]) / firstPeriod }
        let last = anchors.count - 1
        if time >= anchors[last] { return Double(last) + (time - anchors[last]) / period }
        var lo = 0, hi = last
        while hi - lo > 1 {
            let mid = (lo + hi) / 2
            if anchors[mid] <= time { lo = mid } else { hi = mid }
        }
        return Double(lo) + (time - anchors[lo]) / (anchors[hi] - anchors[lo])
    }

    /// 2 = dupla tempó, 0,5 = fele.
    public func scaled(by factor: Double) -> BeatGrid {
        var result = self
        result.bpm = bpm * factor
        if anchors.count > 1 {
            let count = Int((Double(anchors.count - 1) * factor).rounded(.down)) + 1
            result.anchors = (0..<count).map { time(atBeat: Double($0) / factor) }
        }
        return result
    }

    /// Pontosabb mérés átvétele úgy, hogy a már kiosztott ütemszámok ne csússzanak el.
    /// `nil`, ha a két mérés nem ugyanarra a tempóra vonatkozik.
    public func refined(with other: BeatGrid) -> BeatGrid? {
        guard abs(other.bpm / bpm - 1) < 0.02 else { return nil }
        let reference = other.anchors[0]
        let index = beat(at: reference).rounded()
        guard abs(time(atBeat: index) - reference) < period * 0.3 else { return nil }
        return BeatGrid(bpm: other.bpm, anchors: [reference - index * other.period],
                        confidence: max(confidence, other.confidence))
    }
}
