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
    public func steadied() -> BeatGrid { bridged().followingClearPart().straightened() }

    private static func median(_ x: some Collection<Double>) -> Double { x.sorted()[x.count / 2] }
    private static func isNear(_ gap: Double, _ period: Double, _ limit: Double) -> Bool { abs(log(gap / period)) < limit }
    private var gaps: [Double] { zip(anchors.dropFirst(), anchors).map { $0 - $1 } }

    /// Hosszú, halk rész után tiszta, egyenletes ütem jön: ha előtte pontosan a tempó felét, 5/8-át vagy kétharmadát
    /// hallotta a felismerő, akkor az is ugyanaz a zene, ezért visszafelé is ez a tempó szól.
    private func followingClearPart() -> BeatGrid {
        let run = 32, gaps = gaps
        guard gaps.count > run + 8 else { return self }
        var result = self, i = gaps.count - run
        while i > 0 {
            let clear = gaps[i..<(i + run)], period = clear.reduce(0, +) / Double(run)
            guard clear.allSatisfy({ Self.isNear($0, period, 0.03) }), !Self.isNear(gaps[i - 1], period, 0.03) else { i -= 1; continue }
            // a kitöltött átvezetőkben a fél tempó pontatlanabb; a kétharmad közel eshet egy másik dalhoz, ott szigorúbb
            func isRelated(_ gap: Double) -> Bool {
                Self.isNear(gap, period * 2, 0.03) || Self.isNear(gap, period * 1.6, 0.015) || Self.isNear(gap, period * 1.5, 0.018)
            }
            // meddig tart visszafelé a rokon tempó; rövid átmenet lehet benne
            var first = i, misses = 0, hits = 0, j = i - 1
            // egyetlen, véletlenül hasonló ütésköz a váltásnál még nem az előző, azonos tempójú rész
            while j >= 0, misses < 8, !(Self.isNear(gaps[j], period, 0.06) && (j == 0 || Self.isNear(gaps[j - 1], period, 0.06))) {
                if isRelated(gaps[j]) { first = j; misses = 0; hits += 1 } else { misses += 1 }
                j -= 1
            }
            if hits >= 8, hits * 2 > i - first {
                // az átmenet is ide tartozik az előző, tisztán más tempóig
                if misses < 8 { first = min(first, j + 1) } else {
                    // a bizonytalan kezdés is, amíg a korábbi, egyenletes rész el nem fogy
                    var steps = 0
                    while first > 8, steps < 16, !Self.isNear(gaps[first - 1], Self.median(gaps[(first - 9)..<(first - 1)]), 0.012) {
                        first -= 1
                        steps += 1
                    }
                }
                let count = max(1, Int(((anchors[i] - anchors[first]) / period - 0.6).rounded(.up)) - 1)
                // a hallott ütések a hosszú visszaszámolás közben is helyben tartják a rácsot
                var filled: [Double] = [], time = anchors[i], near = i
                for _ in 0..<count {
                    time -= period
                    while near > first, anchors[near - 1] >= time { near -= 1 }
                    let off = [near, max(first, near - 1)].map { anchors[$0] - time }.min { abs($0) < abs($1) }!
                    if abs(off) < 0.15 * period { time += 0.15 * off }
                    filled.append(time)
                }
                filled.reverse()
                result.anchors.replaceSubrange((first + 1)..<i, with: filled)
            }
            i = first - run
        }
        return result
    }

    /// Azonos tempójú részek között a rács néha elhagy vagy hozzáad egy ütést. Ha a kitérő hossza egész számú ütés, végig egyenletes.
    private func straightened() -> BeatGrid {
        let run = 8, longest = 30.0, gaps = gaps
        guard gaps.count > 3 * run else { return self }
        var beats = [anchors[0]], i = 0
        while i < gaps.count {
            if i >= run {
                let before = gaps[max(0, i - 2 * run)..<i], period = before.reduce(0, +) / Double(before.count)
                if before.allSatisfy({ Self.isNear($0, period, 0.012) }), !Self.isNear(gaps[i], period, 0.012) {
                    var j = i + 1, back: (index: Int, count: Int)?
                    while j + run <= gaps.count, anchors[j] - anchors[i] <= longest {
                        if gaps[j..<(j + run)].allSatisfy({ Self.isNear($0, period, 0.012) }) {
                            let length = (anchors[j] - anchors[i]) / period, count = Int(length.rounded())
                            if abs(length - Double(count)) < 0.15 { back = (j, count); break }
                        }
                        j += 1
                    }
                    if let back, back.count != back.index - i, abs(back.count - (back.index - i)) <= 2 {
                        let start = anchors[i], length = anchors[back.index] - start
                        beats += (1...back.count).map { start + length * Double($0) / Double(back.count) }
                        i = back.index
                        continue
                    }
                }
            }
            beats.append(anchors[i + 1])
            i += 1
        }
        var result = self
        result.anchors = beats
        return result
    }

    private func bridged() -> BeatGrid {
        let run = 8, longest = 30.0
        guard anchors.count > 2 * run else { return self }
        let gaps = gaps
        func fits(_ gap: Double, _ period: Double, _ limit: Double = 0.12) -> Bool { abs(log(gap / period)) < limit }

        var beats = [anchors[0]], period = Self.median(gaps.prefix(run)), i = 0
        /// `period` egyenletes ütései az utolsó jó ütéstől `end`-ig.
        func fill(to end: Double) {
            let start = beats[beats.count - 1], count = max(1, Int(((end - start) / period).rounded()))
            beats += (1...count).map { start + (end - start) * Double($0) / Double(count) }
        }
        while i < gaps.count {
            if fits(gaps[i], period) {
                beats.append(anchors[i + 1])
                i += 1
                period = Self.median(gaps[max(0, i - run)..<i].filter { fits($0, period) }[...])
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
            let next = Self.median(gaps[i..<min(gaps.count, i + run)])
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
