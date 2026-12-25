import Accelerate
import Foundation

/// Egy meghallgatott szakaszból térképet készít. Nem valós idejű: az egész hangot egyszerre látja.
public enum SongMapper {
    /// Ennyire a dal elején kell kezdődnie a szakasznak, hogy bevezetőt keressünk benne.
    private static let introStart = 5.0

    /// - Parameters:
    ///   - startTime: az első minta helye a zenében (mp).
    ///   - duration: az egész zene hossza.
    /// - Returns: `nil`, ha nincs benne ritmus.
    public static func map(samples: [Float], sampleRate: Double, startTime: Double, duration: Double) -> SongMap? {
        guard sampleRate > 0, duration > 0, startTime >= 0 else { return nil }
        let audio = BeatAnalyzer.resample(samples, from: sampleRate)
        let rate = BeatAnalyzer.workingRate
        let end = min(duration, startTime + Double(audio.count) / rate)
        guard end - startTime >= BeatAnalyzer.minimumDuration else { return nil }

        let danceStart = startTime < introStart ? introEnd(audio, startTime: startTime) : 0
        var grid: BeatGrid?
        // A beszédes bevezető zaja ne kerüljön a ritmusba.
        if danceStart > startTime {
            let skip = Int((danceStart - startTime) * rate)
            if Double(audio.count - skip) / rate >= 9 {
                grid = BeatAnalyzer.analyze(samples: Array(audio.dropFirst(skip)), sampleRate: rate, startTime: danceStart)
            }
        }
        guard let grid = grid ?? BeatAnalyzer.analyze(samples: audio, sampleRate: rate, startTime: startTime) else { return nil }

        let (bins, hits) = features(audio, startTime: startTime, count: Int((duration * SongMap.levelRate).rounded(.up)))
        let peak = bins.total.max() ?? 0
        guard peak > 1e-5 else { return nil }
        func scaled(_ x: [Double]) -> [Double] { x.map { SongMap.rounded(min(1, $0 / peak)) } }
        var map = SongMap(duration: duration, grid: grid, hits: hits.filter { $0.time <= end }, levels: scaled(bins.total),
                          heard: [startTime...end], sound: SoundProfile.analyze(samples: audio, sampleRate: rate, bpm: grid.bpm),
                          danceStart: danceStart, lows: scaled(bins.low), highs: scaled(bins.high), peak: peak)
        map.sections = SongSections.classify(map)
        return map
    }

    /// Az első tartósan tiszta ritmus kezdete; 0, ha a zene rögtön indul.
    private static func introEnd(_ audio: [Float], startTime: Double) -> Double {
        let rate = BeatAnalyzer.workingRate
        // Rövidebbtől haladunk, hogy egy későbbi leállás ne tolja hátra a kezdést.
        for length in [20.0, 30, 45, 60, 90] {
            let prefix = Array(audio.prefix(Int(length * rate)))
            guard let since = BeatAnalyzer.hear(samples: prefix, sampleRate: rate)?.clearSince, since < length - 10 else { continue }
            // Az első tiszta ablak eleje még belelóghat a beszédbe.
            return since > 1 ? startTime + since + 2 : 0
        }
        return 0
    }

    private struct Bins { var total, low, high: [Double] }

    /// Tizedmásodpercenként a teljes, a mély és a magas sáv ereje (effektív érték), és a dobütések.
    private static func features(_ audio: [Float], startTime: Double, count: Int) -> (Bins, [SectionFollower.Hit]) {
        let rate = BeatAnalyzer.workingRate
        var total = [Double](repeating: 0, count: count), low = total, high = total, samples = total
        // Ugyanazok a sávok, mint a `SectionFollower`-ben.
        let lowK = 1 - exp(-2 * .pi * 150 / rate)
        let w = 2 * .pi * 4000 / rate, alpha = sin(w) / 2.0.squareRoot()
        let b = (1 + cos(w)) / 2 / (1 + alpha), a1 = -2 * cos(w) / (1 + alpha), a2 = (1 - alpha) / (1 + alpha)
        var low1 = 0.0, low2 = 0.0, high1 = 0.0, high2 = 0.0
        for (i, sample) in audio.enumerated() {
            let s = Double(sample)
            low1 += lowK * (s - low1)
            low2 += lowK * (low1 - low2)
            let h = b * s + high1
            high1 = -2 * b * s - a1 * h + high2
            high2 = b * s - a2 * h
            let bin = Int((startTime + Double(i) / rate) * SongMap.levelRate)
            guard bin < count else { break }
            total[bin] += s * s; low[bin] += low2 * low2; high[bin] += h * h; samples[bin] += 1
        }
        for i in 0..<count where samples[i] > 0 {
            total[i] = (total[i] / samples[i]).squareRoot()
            low[i] = (low[i] / samples[i]).squareRoot()
            high[i] = (high[i] / samples[i]).squareRoot()
        }

        var follower = SectionFollower(sampleRate: rate), hits: [SectionFollower.Hit] = []
        for start in stride(from: 0, to: audio.count, by: Int(rate)) {
            follower.add(Array(audio[start..<min(audio.count, start + Int(rate))]), at: startTime + Double(start) / rate)
            hits += follower.takeHits()
        }
        return (Bins(total: total, low: low, high: high), hits)
    }
}

/// Zenei részek a teljes (hallott) dal ismeretében: előbb az egész hangerő-eloszlása, utána ütemenkénti besorolás.
enum SongSections {
    static let shortest = 8.0

    private struct Beat {
        var index: Int
        var level = 0.0, high = 0.0, lowShare = 0.0, highShare = 0.0, rate = 0.0
    }

    static func classify(_ map: SongMap) -> [SectionSpan] {
        let beats = features(map)
        guard !beats.isEmpty else { return [] }
        let dancing = beats.filter { map.grid.time(atBeat: Double($0.index)) >= map.danceStart }
        let measured = dancing.isEmpty ? beats : dancing
        func percentile(_ values: [Double], _ p: Double) -> Double {
            let sorted = values.sorted()
            return sorted[Int(p * Double(sorted.count - 1))]
        }
        let top = percentile(measured.map(\.level), 0.95), bottom = percentile(measured.map(\.level), 0.05)
        let highTop = percentile(measured.map(\.high), 0.95), highBottom = percentile(measured.map(\.high), 0.05)

        let raw: [MusicSection] = beats.map { beat in
            let below = top - beat.level
            if beat.rate < 0.7 || below > 8 { return .calm }
            // Teli hangzás (dob, basszus, cintányér) a csúcs közelében, és érezhetően több a halk részeknél.
            let full = below < 2.5 && highTop - beat.high < 6 && beat.highShare > 0.008 && beat.lowShare > 0.1
            let risen = beat.level - bottom > 2.5 || beat.high - highBottom > 6
            return full && risen ? .intense : .groove
        }
        // Egy-egy kilógó ütem ne számítson.
        let smooth = raw.indices.map { i -> MusicSection in
            let near = raw[max(0, i - 2)...min(raw.count - 1, i + 2)]
            return [MusicSection.calm, .groove, .intense].first { kind in near.filter { $0 == kind }.count * 2 > near.count } ?? raw[i]
        }

        let begin = map.heard.map(\.lowerBound).min() ?? 0, end = map.heard.map(\.upperBound).max() ?? map.duration
        var spans = [SectionSpan(start: begin, section: smooth[0])]
        for i in beats.indices.dropFirst() where smooth[i] != smooth[i - 1] {
            // a legközelebbi ütemkezdetre (4 ütés)
            let bar = (Double(beats[i].index) / 4).rounded() * 4
            let start = max(begin, map.grid.time(atBeat: bar))
            while spans.count > 1, spans[spans.count - 1].start >= start { spans.removeLast() }
            if start <= spans[spans.count - 1].start { spans[spans.count - 1].section = smooth[i] }
            else { spans.append(SectionSpan(start: start, section: smooth[i])) }
        }

        // A túl rövid részek a hosszabbik szomszédjukhoz kerülnek.
        spans = compact(spans)
        while spans.count > 1 {
            let lengths = spans.indices.map { (($0 + 1 < spans.count) ? spans[$0 + 1].start : end) - spans[$0].start }
            let i = lengths.indices.min { lengths[$0] < lengths[$1] }!
            guard lengths[i] < shortest - 0.01 else { break }
            if i == 0 || (i + 1 < spans.count && lengths[i + 1] > lengths[i - 1]) { spans[i + 1].start = spans[i].start }
            spans.remove(at: i)
            spans = compact(spans)
        }
        return spans
    }

    /// Az egymás utáni egyforma részek egybe.
    static func compact(_ spans: [SectionSpan]) -> [SectionSpan] {
        spans.reduce(into: []) { result, span in
            if result.last?.section != span.section { result.append(span) }
        }
    }

    private static func features(_ map: SongMap) -> [Beat] {
        let count = min(map.levels.count, map.lows.count, map.highs.count)
        guard count > 0 else { return [] }
        let rate = SongMap.levelRate, grid = map.grid
        var beats: [Beat] = [], hit = 0
        let first = Int(grid.beat(at: 0).rounded(.down)), last = Int(grid.beat(at: map.duration).rounded(.up))
        for k in first..<max(first + 1, last) {
            let from = max(0, grid.time(atBeat: Double(k))), to = min(map.duration, grid.time(atBeat: Double(k + 1)))
            let middle = (from + to) / 2
            guard to > from, map.heard.contains(where: { $0.contains(middle) }) else { continue }
            var total = 0.0, low = 0.0, high = 0.0, weight = 0.0
            for i in Int(from * rate)..<min(count, Int((to * rate).rounded(.up))) {
                let part = min(to, Double(i + 1) / rate) - max(from, Double(i) / rate)
                guard part > 0 else { continue }
                total += part * map.levels[i] * map.levels[i]
                low += part * map.lows[i] * map.lows[i]
                high += part * map.highs[i] * map.highs[i]
                weight += part
            }
            guard weight > 0 else { continue }
            // dobütések sűrűsége az ütem körüli három ütésben
            let near = grid.time(atBeat: Double(k - 1)), far = grid.time(atBeat: Double(k + 2))
            while hit < map.hits.count, map.hits[hit].time < near { hit += 1 }
            var next = hit
            while next < map.hits.count, map.hits[next].time < far { next += 1 }
            beats.append(Beat(index: k,
                              level: 10 * log10(total / weight + 1e-9), high: 10 * log10(high / weight + 1e-9),
                              lowShare: low / max(1e-12, total), highShare: high / max(1e-12, total),
                              rate: Double(next - hit) / max(0.1, far - near)))
        }
        return beats
    }
}
