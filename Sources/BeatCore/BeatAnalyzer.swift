import Accelerate
import Foundation

/// Automatikus BPM- és ütemkezdet-felismerés.
/// Spektrális fluxus → autokorreláció → dinamikus programozású ütemkövetés → egyenes illesztése.
public enum BeatAnalyzer {
    static let workingRate = 22050.0
    static let fftSize = 1024
    static let hop = 220
    static let minimumDuration = 6.0

    /// - Parameter startTime: az első minta helye a zenében (mp).
    public static func analyze(samples: [Float], sampleRate: Double, startTime: Double = 0) -> BeatGrid? {
        guard sampleRate > 0, Double(samples.count) / sampleRate >= minimumDuration else { return nil }
        let audio = resample(samples, from: sampleRate)
        guard vDSP.rootMeanSquare(audio) > 1e-4 else { return nil }
        let onset = onsetEnvelope(audio)
        let fps = workingRate / Double(hop)
        guard let (lag, clarity) = dominantLag(onset, fps: fps) else { return nil }

        let frames = trackBeats(onset, lag: lag)
        guard frames.count >= 6 else { return nil }
        // A fluxus akkor ugrik meg, amikor az ütés az ablak végéhez ér; ez az állandó késés korrekciója.
        let latency = Double(fftSize) * 0.68 / workingRate
        let times = frames.map { $0 / fps + latency + startTime }
        let confidence = min(1, max(0, (clarity - 0.1) / 0.4))

        if let steady = steadyGrid(times, period: lag / fps, confidence: confidence) { return steady }
        let smooth = smoothed(times)
        let intervals = zip(smooth.dropFirst(), smooth).map { $0 - $1 }.sorted()
        return BeatGrid(bpm: 60 / intervals[intervals.count / 2], anchors: smooth, confidence: confidence)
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

    /// 10 mp-es szakaszok autokorrelációjának átlagából választ tempót (50–200 BPM).
    static func dominantLag(_ onset: [Float], fps: Double) -> (lag: Double, clarity: Double)? {
        let minLag = Int(fps * 60 / 200), maxLag = Int(fps * 60 / 50)
        let segment = min(onset.count, Int(fps * 10))
        guard segment > maxLag * 2 else { return nil }
        let longest = min(maxLag * 2 + 2, segment - 1)
        var ac = [Double](repeating: 0, count: longest + 1)
        var used = 0
        for start in stride(from: 0, through: onset.count - segment, by: max(1, segment / 2)) {
            let part = Array(onset[start..<(start + segment)])
            let x = vDSP.add(-vDSP.mean(part), part)
            let energy = Double(vDSP.sumOfSquares(x)) / Double(segment)
            guard energy > 1e-6 else { continue }
            used += 1
            for lag in 0...longest {
                let n = segment - lag
                ac[lag] += Double(vDSP.dot(x[0..<n], x[lag..<segment])) / Double(n) / energy
            }
        }
        guard used > 0 else { return nil }
        ac = ac.map { $0 / Double(used) }

        func score(_ lag: Int) -> Double {
            let octaves = log2(60 * fps / Double(lag) / 118)
            let prior = exp(-0.5 * pow(octaves / 0.75, 2))
            let double = (2 * lag - 1...2 * lag + 1).map { $0 <= longest ? ac[$0] : 0 }.max()!
            // Ha a kétszeres köz jóval erősebb, akkor ez csak a köztes nyolcadokat követi.
            return (ac[lag] + 0.5 * double - 2 * max(0, double - ac[lag])) * prior
        }
        let candidates = (minLag...maxLag).filter { ac[$0] >= ac[$0 - 1] && ac[$0] >= ac[$0 + 1] }
        guard let best = candidates.max(by: { score($0) < score($1) }), ac[best] > 0 else { return nil }
        let (a, b, c) = (ac[best - 1], ac[best], ac[best + 1])
        let curve = a - 2 * b + c
        let shift = curve < 0 ? 0.5 * (a - c) / curve : 0
        return (Double(best) + shift, b)
    }

    /// Ellis-féle ütemkövetés: erős ütések láncát keresi, közel egyenletes távolsággal.
    static func trackBeats(_ onset: [Float], lag: Double) -> [Double] {
        let tightness = 120.0
        let near = max(1, Int(lag * 0.6)), far = Int(lag * 1.6)
        guard onset.count > far else { return [] }
        let penalty = (0...far).map { d in d < near ? 0 : tightness * pow(log(Double(d) / lag), 2) }
        var score = onset.map(Double.init)
        var back = [Int](repeating: -1, count: onset.count)
        for i in near..<onset.count {
            var best = 0.0, from = -1
            for d in near...min(far, i) {
                let s = score[i - d] - penalty[d]
                if s > best { best = s; from = i - d }
            }
            score[i] += best
            back[i] = from
        }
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
    private static func steadyGrid(_ times: [Double], period: Double, confidence: Double) -> BeatGrid? {
        var points = times.enumerated().map { (Double($0.offset), $0.element) }
        guard var fit = LineFit(points) else { return nil }
        for _ in 0..<3 {
            let kept = points.filter { abs(fit.intercept + fit.slope * $0.0 - $0.1) < 0.05 }
            guard kept.count >= 6, let next = LineFit(kept) else { return nil }
            fit = next
        }
        points = points.filter { abs(fit.intercept + fit.slope * $0.0 - $0.1) < 0.035 }
        guard Double(points.count) > 0.9 * Double(times.count) else { return nil }
        // Az első valódi ütés legyen a nulladik.
        return BeatGrid(bpm: 60 / fit.slope, anchors: [fit.intercept], confidence: confidence)
    }

    private static func smoothed(_ times: [Double]) -> [Double] {
        times.indices.map { i in
            let r = min(3, i, times.count - 1 - i)
            guard r > 0 else { return times[i] }
            return times[(i - r)...(i + r)].reduce(0, +) / Double(2 * r + 1)
        }
    }
}
