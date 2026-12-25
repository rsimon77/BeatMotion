import Foundation

public enum MusicSection: String, Codable, Sendable { case calm, groove, intense }

/// A zene szerkezetét követi élőben: csendes rész, alapritmus, csúcspont. Előre semmit nem tud a dalról,
/// mindent a dalban eddig hallottakhoz mér, ezért a hangerő nem számít.
public struct SectionFollower: Sendable {
    public struct Change: Equatable, Sendable {
        /// Zenei idő: ekkor vettük észre a váltást (a valódi váltás legfeljebb kb. 2,5 mp-cel korábbi).
        public var time: Double
        public var section: MusicSection
    }

    /// Egy dobütés: hirtelen erősödés a mély vagy a magas sávban.
    public struct Hit: Codable, Equatable, Sendable {
        /// Zenei idő.
        public var time: Double
        public var isLow: Bool
        public var isHigh: Bool
        public init(time: Double, isLow: Bool, isHigh: Bool) { self.time = time; self.isLow = isLow; self.isHigh = isHigh }
    }

    /// A még el nem vitt ütések.
    private var hits: [Hit] = []
    public private(set) var section = MusicSection.groove
    public private(set) var changes: [Change] = []
    /// 0…1, simított, a látványhoz.
    public private(set) var energy = 0.5

    /// Egy elemzési keret hossza, az ablak keretekben, és a döntésekhez szükséges idők (mp).
    private static let frameSeconds = 0.02, windowFrames = 80
    private static let firstDecision = 4.0, confirm = 0.9, settle = 0.3, shortest = 8.0
    /// A viszonyítás felejtése (dB/mp): egy hosszabb leállás még csendesnek számít.
    private static let drift = 0.04

    private struct Frame {
        var total = 0.0, low = 0.0, high = 0.0
        var onset = false
    }

    /// A dal eddigi leghangosabb (`hi`) és leghalkabb (`lo`) része, decibelben.
    private struct Reference {
        var hi = -200.0, lo = 200.0, highHi = -200.0, highLo = 200.0

        mutating func add(level: Double, high: Double, drift: Double) {
            hi = max(level, hi - drift)
            lo = min(level, lo + drift)
            highHi = max(high, highHi - drift)
            highLo = min(high, highLo + drift)
        }
    }

    private let sampleRate: Double
    private let frameLength: Int
    private let lowK: Double
    /// Másodfokú (Butterworth) felüláteresztő 4 kHz-en: b0, a1, a2.
    private let highB: Double, highA1: Double, highA2: Double

    // egypólusú szűrők állapota
    private var low1 = 0.0, low2 = 0.0, high1 = 0.0, high2 = 0.0
    private var sum = Frame(), count = 0, silent = true
    private var previous: Frame?
    private var sinceOnset = 0
    /// Az utolsó ütés előtti keret.
    private var beforeHit = Frame()
    /// Az utolsó 1,6 mp keretei körbeforgó tárban.
    private var window = [Frame](repeating: Frame(), count: windowFrames)
    private var filled = 0, next = 0

    private var reference = Reference()
    /// Az eddig hallott (nem néma) zene hossza; a váltások közti időt is ebben mérjük.
    private var heard = 0.0
    private var lastChange = -Double.infinity
    private var candidate: MusicSection?, candidateSince = 0.0, leftSince: Double?
    private var decided = false
    private var expected: Double?

    public init(sampleRate: Double) {
        self.sampleRate = sampleRate
        frameLength = max(1, Int(sampleRate * Self.frameSeconds))
        lowK = 1 - exp(-2 * .pi * 150 / sampleRate)
        let w = 2 * .pi * min(4000, 0.4 * sampleRate) / sampleRate
        let alpha = sin(w) / 2.0.squareRoot()
        highB = (1 + cos(w)) / 2 / (1 + alpha)
        highA1 = -2 * cos(w) / (1 + alpha)
        highA2 = (1 - alpha) / (1 + alpha)
    }

    /// - Parameters:
    ///   - samples: egycsatornás hang, tetszőleges darabokban.
    ///   - songTime: a darab első mintájának helye a dalban (mp).
    public mutating func add(_ samples: [Float], at songTime: Double) {
        if let expected, songTime < expected - 0.5 || songTime > expected + 2 { seek(to: songTime) }
        expected = songTime + Double(samples.count) / sampleRate
        for (i, sample) in samples.enumerated() {
            let s = Double(sample)
            low1 += lowK * (s - low1)
            low2 += lowK * (low1 - low2)
            // transzponált direkt II alak (b1 = -2·b0, b2 = b0)
            let high = highB * s + high1
            high1 = -2 * highB * s - highA1 * high + high2
            high2 = highB * s - highA2 * high
            sum.total += s * s
            sum.low += low2 * low2
            sum.high += high * high
            if abs(sample) > 1e-5 { silent = false }
            count += 1
            if count == frameLength { close(at: songTime + Double(i + 1) / sampleRate) }
        }
    }

    /// A legfrissebb ütés még egy-két keretig visszamarad, amíg a másik sávja is megszólalhat.
    public mutating func takeHits() -> [Hit] {
        let done = sinceOnset < 2 ? max(0, hits.count - 1) : hits.count
        defer { hits.removeFirst(done) }
        return Array(hits.prefix(done))
    }

    /// Tekerés: a simítás elölről indul, a dalhoz tartozó viszonyítás megmarad.
    private mutating func seek(to time: Double) {
        low1 = 0; low2 = 0; high1 = 0; high2 = 0
        sum = Frame(); count = 0; silent = true
        previous = nil
        filled = 0; next = 0
        hits.removeAll()
        candidate = nil; leftSince = nil
        lastChange = -.infinity
        changes.removeAll { $0.time >= time }
    }

    private mutating func close(at time: Double) {
        var frame = sum
        let audible = !silent
        sum = Frame(); count = 0; silent = true
        // A néma keret (szünet) semmin nem változtat.
        guard audible else { previous = nil; return }
        let n = Double(frameLength)
        frame.total /= n; frame.low /= n; frame.high /= n
        heard += Self.frameSeconds

        // Ütés: hirtelen, legalább 4 dB-es erősödés a mély vagy a magas sávban.
        sinceOnset += 1
        if let previous {
            let floor = max(1e-10, window[0..<filled].reduce(0) { $0 + $1.total } / Double(max(1, filled)) * 0.003)
            func jumps(_ now: Double, _ before: Double) -> Bool { now > floor && now > 2.5 * before }
            /// A pergő zaja a mély sávban is megugrik egy kicsit, a lábdob kattanása a magasban: az arány is számít.
            func bands(since before: Frame) -> (low: Bool, high: Bool) {
                (jumps(frame.low, before.low) && frame.low > 0.1 * frame.total,
                 jumps(frame.high, before.high) && frame.high > 0.01 * frame.total)
            }
            if sinceOnset >= 5, jumps(frame.low, previous.low) || jumps(frame.high, previous.high) {
                frame.onset = true
                sinceOnset = 0
                beforeHit = previous
                // nem gyűlhet a végtelenségig, ha senki sem viszi el
                if hits.count >= 256 { hits.removeFirst(128) }
                let found = bands(since: previous)
                hits.append(Hit(time: time - Self.frameSeconds / 2, isLow: found.low, isHigh: found.high))
            } else if sinceOnset <= 2, !hits.isEmpty {
                // ugyanannak az ütésnek a másik sávja egy-két kerettel később is megszólalhat
                let found = bands(since: beforeHit)
                hits[hits.count - 1].isLow = hits[hits.count - 1].isLow || found.low
                hits[hits.count - 1].isHigh = hits[hits.count - 1].isHigh || found.high
            }
        }
        previous = frame
        window[next] = frame
        next = (next + 1) % Self.windowFrames
        filled = min(Self.windowFrames, filled + 1)
        decide(at: time)
    }

    private mutating func decide(at time: Double) {
        // Fél ablaknyi hang alatt még nincs mit mérni.
        guard filled >= Self.windowFrames / 2 else { return }
        var mean = Frame(), onsets = 0
        for frame in window[0..<filled] {
            mean.total += frame.total; mean.low += frame.low; mean.high += frame.high
            if frame.onset { onsets += 1 }
        }
        let n = Double(filled)
        let level = Self.decibels(mean.total / n), high = Self.decibels(mean.high / n)
        let rate = Double(onsets) / (n * Self.frameSeconds)
        reference.add(level: level, high: high, drift: Self.drift * Self.frameSeconds)

        let target = 0.5 * Self.unit((level - reference.hi + 15) / 15) + 0.5 * Self.unit(rate / 4)
        energy += (target - energy) * (1 - exp(-Self.frameSeconds / 0.6))

        guard heard >= Self.firstDecision else { return }
        let wanted = classify(level: level, high: high, rate: rate,
                              lowShare: mean.low / mean.total, highShare: mean.high / mean.total)
        if !decided {
            decided = true
            change(to: wanted, at: time)
            return
        }
        // Amíg az ablak átfordul, a jelölt még változhat (csendesből előbb alapritmusnak látszik a csúcspont),
        // ezért a váltás óta is várunk, és maga a jelölt is legyen megállapodott.
        guard wanted != section else { candidate = nil; leftSince = nil; return }
        if candidate != wanted { candidate = wanted; candidateSince = heard }
        let left = leftSince ?? heard
        leftSince = left
        if heard - left >= Self.confirm, heard - candidateSince >= Self.settle, heard - lastChange >= Self.shortest {
            change(to: wanted, at: time)
        }
    }

    /// A küszöbök belépéskor szigorúbbak, mint maradáskor, hogy a határon ne ugráljon.
    private func classify(level: Double, high: Double, rate: Double, lowShare: Double, highShare: Double) -> MusicSection {
        let below = reference.hi - level
        // Ütés nélkül (vagy a dal csúcsához képest nagyon halkan) csendes rész.
        let isCalm = section == .calm ? rate < 1.2 || below > 6 : rate < 0.7 || below > 8
        if isCalm { return .calm }
        // Csúcspont: teli hangzás (dob, basszus, cintányér) a csúcs közelében …
        let staying = section == .intense
        let full = below < (staying ? 4.5 : 2.5) && reference.highHi - high < (staying ? 9 : 6)
            && highShare > (staying ? 0.004 : 0.008) && lowShare > (staying ? 0.05 : 0.1)
        // … és belépéskor érezhetően több is, mint amit a dal halkabb részein hallottunk.
        let risen = level - reference.lo > 2.5 || high - reference.highLo > 6
        return full && (staying || risen) ? .intense : .groove
    }

    private mutating func change(to new: MusicSection, at time: Double) {
        candidate = nil; leftSince = nil
        guard new != section else { return }
        section = new
        lastChange = heard
        changes.append(Change(time: time, section: new))
    }

    private static func decibels(_ power: Double) -> Double { 10 * log10(power + 1e-12) }
    private static func unit(_ x: Double) -> Double { min(1, max(0, x)) }
}
