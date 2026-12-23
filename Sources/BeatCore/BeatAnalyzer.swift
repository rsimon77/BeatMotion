import Accelerate
import Foundation

/// Automatikus BPM- és ütemkezdet-felismerés.
/// Spektrális fluxus → autokorreláció → tempómenet → ütemkövetés → egyenes illesztése szakaszonként.
public enum BeatAnalyzer {
    static let workingRate = 22050.0
    static let fftSize = 1024
    static let hop = 220
    static let minimumDuration = 6.0

    public struct Hearing: Sendable {
        public var grid: BeatGrid
        /// Innentől a felvétel végéig folyamatosan tiszta a ritmus; `nil`, ha a végén nincs (beszéd, zaj).
        public var clearSince: Double?
    }

    /// - Parameter startTime: az első minta helye a zenében (mp).
    public static func analyze(samples: [Float], sampleRate: Double, startTime: Double = 0) -> BeatGrid? {
        hear(samples: samples, sampleRate: sampleRate, startTime: startTime)?.grid
    }

    /// Beszédes bevezető után csak a zenés részből számol ritmust, hogy a beszéd zaja ne kerüljön bele.
    public static func analyzeClearPart(samples: [Float], sampleRate: Double, startTime: Double = 0) -> BeatGrid? {
        guard let all = hear(samples: samples, sampleRate: sampleRate, startTime: startTime) else { return nil }
        guard let since = all.clearSince, since > startTime + 1 else { return all.grid }
        // Az első tiszta ablak eleje még belelóghat a beszédbe.
        let clear = since + 2
        let rest = Array(samples.dropFirst(Int((clear - startTime) * sampleRate)))
        guard Double(rest.count) / sampleRate >= 9 else { return all.grid }
        return analyze(samples: rest, sampleRate: sampleRate, startTime: clear) ?? all.grid
    }

    public static func hear(samples: [Float], sampleRate: Double, startTime: Double = 0) -> Hearing? {
        guard sampleRate > 0, Double(samples.count) / sampleRate >= minimumDuration else { return nil }
        let audio = resample(samples, from: sampleRate)
        guard vDSP.rootMeanSquare(audio) > 1e-4 else { return nil }
        let onset = onsetEnvelope(audio)
        let fps = workingRate / Double(hop)
        guard let path = tempoPath(onset, fps: fps) else { return nil }
        let frames = trackBeats(onset, path: path)
        guard frames.count >= 6 else { return nil }
        // A fluxus akkor ugrik meg, amikor az ütés az ablak végéhez ér; ez az állandó késés korrekciója.
        let latency = Double(fftSize) * 0.68 / workingRate + startTime
        let confidence = Self.confidence(path.clarity)
        let clearSince = path.clearFrame.map { Double($0) / fps + startTime }

        let sections = path.sections.compactMap { range -> (times: [Double], fit: LineFit?)? in
            let times = frames.filter { range.contains($0) }.map { $0 / fps + latency }
            return times.isEmpty ? nil : (times, steadyFit(times))
        }
        if sections.count == 1, let fit = sections[0].fit {
            return Hearing(grid: BeatGrid(bpm: 60 / fit.slope, anchors: [fit.intercept], confidence: confidence), clearSince: clearSince)
        }
        var anchors: [Double] = []
        for (times, fit) in sections {
            let beats: [Double]
            if let fit {
                let count = Int(((times[times.count - 1] - fit.intercept) / fit.slope).rounded())
                beats = (0...max(0, count)).map { fit.intercept + Double($0) * fit.slope }
            } else {
                beats = smoothed(times)
            }
            // A szakaszhatáron ne torlódjanak össze az ütések.
            let gap = beats.count > 1 ? 0.6 * (beats[1] - beats[0]) : 0.2
            anchors += beats.filter { $0 > (anchors.last ?? -.infinity) + gap }
        }
        guard anchors.count >= 6 else { return nil }
        let tail = zip(anchors.dropFirst(), anchors).map { $0 - $1 }.suffix(8).sorted()
        let period = sections[sections.count - 1].fit?.slope ?? tail[tail.count / 2]
        return Hearing(grid: BeatGrid(bpm: 60 / period, anchors: anchors, confidence: confidence).steadied(), clearSince: clearSince)
    }

    private static func confidence(_ clarity: Double) -> Double { min(1, max(0, (clarity - 0.1) / 0.4)) }

    /// Az utolsó, megszakítás nélkül tiszta ritmusú rész első ablaka. Négy ablak átlaga számít, hogy egy halk ütem ne szakítsa meg.
    private static func clearStart(_ clarities: [Double]) -> Int? {
        var first: Int?
        for end in clarities.indices.reversed() {
            let recent = clarities[max(0, end - 3)...end]
            guard confidence(recent.reduce(0, +) / Double(recent.count)) >= 0.5 else { break }
            first = end
        }
        return first
    }

    // MARK: - Lépések

    static func resample(_ x: [Float], from rate: Double) -> [Float] {
        let ratio = rate / workingRate
        guard abs(ratio - 1) > 1e-6 else { return x }
        let count = Int(Double(x.count) / ratio)
        let width = max(1, Int(ratio.rounded()))
        return (0..<count).map { i in
            // Dobozátlag: ritmuselemzéshez elég aluláteresztő szűrő.
            let start = Int(Double(i) * ratio)
            let end = min(x.count, start + width)
            var sum: Float = 0
            for j in start..<end { sum += x[j] }
            return sum / Float(max(1, end - start))
        }
    }

    static func onsetEnvelope(_ audio: [Float]) -> [Float] {
        let n = fftSize, half = n / 2
        let frameCount = (audio.count - n) / hop + 1
        guard frameCount > 8, let fft = vDSP.FFT(log2n: 10, radix: .radix2, ofType: DSPSplitComplex.self) else { return [] }
        let window = vDSP.window(ofType: Float.self, usingSequence: .hanningDenormalized, count: n, isHalfWindow: false)
        let edges = bandEdges(count: 32, bins: half)
        let gain = 1 / max(1e-6, vDSP.rootMeanSquare(audio))

        var previous = [Float](repeating: 0, count: edges.count - 1)
        var flux = [Float](repeating: 0, count: frameCount)
        var re = [Float](repeating: 0, count: half), im = re, power = re
        for f in 0..<frameCount {
            let frame = vDSP.multiply(audio[(f * hop)..<(f * hop + n)], window)
            re.withUnsafeMutableBufferPointer { r in
                im.withUnsafeMutableBufferPointer { i in
                    var split = DSPSplitComplex(realp: r.baseAddress!, imagp: i.baseAddress!)
                    frame.withUnsafeBytes {
                        vDSP_ctoz($0.bindMemory(to: DSPComplex.self).baseAddress!, 2, &split, 1, vDSP_Length(half))
                    }
                    fft.forward(input: split, output: &split)
                    vDSP.squareMagnitudes(split, result: &power)
                }
            }
            var sum: Float = 0
            for b in 0..<(edges.count - 1) {
                let energy = vDSP.mean(power[edges[b]..<edges[b + 1]])
                let level = log(1 + gain * energy.squareRoot())
                if f > 0 { sum += max(0, level - previous[b]) }
                previous[b] = level
            }
            flux[f] = sum
        }
        return normalized(flux)
    }

    private static func bandEdges(count: Int, bins: Int) -> [Int] {
        var edges = [1]
        for i in 1...count {
            let edge = Int(pow(Double(bins), Double(i) / Double(count)))
            if edge > edges.last! { edges.append(edge) }
        }
        return edges
    }

    /// Helyi átlag levonása, majd enyhe simítás és szórásra normálás.
    private static func normalized(_ x: [Float]) -> [Float] {
        let radius = 40
        var prefix = [Float](repeating: 0, count: x.count + 1)
        for i in x.indices { prefix[i + 1] = prefix[i] + x[i] }
        var y = x.indices.map { i -> Float in
            let a = max(0, i - radius), b = min(x.count, i + radius + 1)
            return max(0, x[i] - (prefix[b] - prefix[a]) / Float(b - a))
        }
        let kernel: [Float] = [0.06, 0.24, 0.4, 0.24, 0.06]
        let source = y
        for i in 2..<max(2, y.count - 2) {
            y[i] = (0..<5).reduce(0) { $0 + kernel[$1] * source[i + $1 - 2] }
        }
        let deviation = vDSP.standardDeviation(y)
        return deviation > 0 ? vDSP.divide(y, deviation) : y
    }

    struct TempoPath {
        /// Ütésköz képkockában, `step` képkockánként.
        var lags: [Double]
        var step: Int
        /// Az első érték helye (az ablak közepe).
        var origin: Int
        var clarity: Double
        /// Innentől végig tiszta a ritmus.
        var clearFrame: Int?
        /// Egységes tempójú szakaszok képkockában.
        var sections: [Range<Double>]

        func lag(at frame: Int) -> Double {
            lags[min(lags.count - 1, max(0, (frame - origin + step / 2) / step))]
        }
    }

    /// 6 mp-es ablakok autokorrelációjából a legvalószínűbb tempómenet (Viterbi), 50–200 BPM.
    /// A tempóváltásnak ára van, ezért csak akkor vált, ha a zene is tartósan vált.
    static func tempoPath(_ onset: [Float], fps: Double) -> TempoPath? {
        let minLag = Int(fps * 60 / 200), maxLag = Int(fps * 60 / 50)
        let segment = min(onset.count, Int(fps * 6)), step = Int(fps)
        guard segment > maxLag * 2 + 2 else { return nil }
        let lags = Array(minLag...maxLag)

        var correlations: [[Double]] = [], scores: [[Double]] = []
        for start in stride(from: 0, through: onset.count - segment, by: step) {
            let part = Array(onset[start..<(start + segment)])
            let x = vDSP.add(-vDSP.mean(part), part)
            let energy = Double(vDSP.sumOfSquares(x)) / Double(segment)
            var ac = [Double](repeating: 0, count: 2 * maxLag + 2)
            if energy > 1e-6 {
                for lag in 0..<ac.count {
                    let n = segment - lag
                    ac[lag] = Double(vDSP.dot(x[0..<n], x[lag..<segment])) / Double(n) / energy
                }
            }
            correlations.append(ac)
            scores.append(lags.map { lag in
                let octaves = log2(60 * fps / Double(lag) / 118)
                let prior = exp(-0.5 * pow(octaves / 0.75, 2))
                let double = max(ac[2 * lag - 1], ac[2 * lag], ac[2 * lag + 1])
                // Ha a kétszeres köz jóval erősebb, akkor ez csak a köztes nyolcadokat követi.
                return (ac[lag] + 0.5 * double - 2 * max(0, double - ac[lag])) * prior
            })
        }

        let logs = lags.map { log2(Double($0)) }
        var total = scores[0], back: [[Int]] = []
        for row in scores.dropFirst() {
            var next = [Double](repeating: 0, count: lags.count), from = [Int](repeating: 0, count: lags.count)
            for j in lags.indices {
                var best = -Double.infinity
                for i in lags.indices {
                    let value = total[i] - min(0.9, 4 * abs(logs[i] - logs[j]))
                    if value > best { best = value; from[j] = i }
                }
                next[j] = best + row[j]
            }
            total = next
            back.append(from)
        }
        var state = total.indices.max { total[$0] < total[$1] }!
        var states = [state]
        for from in back.reversed() { state = from[state]; states.append(state) }
        states.reverse()

        let clarities = zip(states, correlations).map { $1[lags[$0]] }
        let clarity = clarities.reduce(0, +) / Double(clarities.count)
        guard clarity > 0 else { return nil }
        let path = states.map { Double(lags[$0]) }
        let origin = segment / 2
        var cuts = [-Double.infinity]
        for i in path.indices.dropFirst() where abs(log(path[i] / path[i - 1])) > 0.04 {
            cuts.append(Double(origin + i * step) - Double(step) / 2)
        }
        cuts.append(.infinity)
        return TempoPath(lags: path, step: step, origin: origin, clarity: clarity, clearFrame: clearStart(clarities).map { $0 * step },
                         sections: zip(cuts, cuts.dropFirst()).map { $0..<$1 })
    }

    /// Ellis-féle ütemkövetés: erős ütések láncát keresi, a helyi tempóhoz közeli távolsággal.
    static func trackBeats(_ onset: [Float], path: TempoPath) -> [Double] {
        let tightness = 120.0
        var score = onset.map(Double.init)
        var back = [Int](repeating: -1, count: onset.count)
        var penalties: [Double: [Double]] = [:]
        for i in onset.indices {
            let lag = path.lag(at: i)
            let near = max(1, Int(lag * 0.6)), far = Int(lag * 1.6)
            guard i >= near else { continue }
            let penalty = penalties[lag] ?? (0...far).map { d in d < near ? 0 : tightness * pow(log(Double(d) / lag), 2) }
            penalties[lag] = penalty
            var best = 0.0, from = -1
            for d in near...min(far, i) {
                let s = score[i - d] - penalty[d]
                if s > best { best = s; from = i - d }
            }
            score[i] += best
            back[i] = from
        }
        guard let lag = path.lags.last else { return [] }
        let tail = max(0, onset.count - Int(lag * 1.2))
        var i = (tail..<onset.count).max { score[$0] < score[$1] }!
        var frames: [Double] = []
        while i >= 0 {
            frames.append(refinedPeak(onset, near: i))
            i = back[i]
        }
        return frames.reversed()
    }

    private static func refinedPeak(_ x: [Float], near i: Int) -> Double {
        guard i > 0, i < x.count - 1, x[i] >= x[i - 1], x[i] >= x[i + 1] else { return Double(i) }
        let curve = Double(x[i - 1] - 2 * x[i] + x[i + 1])
        return curve < 0 ? Double(i) + 0.5 * Double(x[i - 1] - x[i + 1]) / curve : Double(i)
    }

    /// Állandó tempó, ha az ütések 90%-a 35 ms-on belül egy egyenesre esik.
    private static func steadyFit(_ times: [Double]) -> LineFit? {
        let points = times.enumerated().map { (Double($0.offset), $0.element) }
        guard points.count >= 6, var fit = LineFit(points) else { return nil }
        for _ in 0..<3 {
            let kept = points.filter { abs(fit.intercept + fit.slope * $0.0 - $0.1) < 0.05 }
            guard kept.count >= 6, let next = LineFit(kept) else { return nil }
            fit = next
        }
        let close = points.filter { abs(fit.intercept + fit.slope * $0.0 - $0.1) < 0.035 }
        return Double(close.count) > 0.9 * Double(points.count) ? fit : nil
    }

    private static func smoothed(_ times: [Double]) -> [Double] {
        times.indices.map { i in
            let r = min(3, i, times.count - 1 - i)
            guard r > 0 else { return times[i] }
            return times[(i - r)...(i + r)].reduce(0, +) / Double(2 * r + 1)
        }
    }
}
