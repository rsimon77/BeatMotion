import Foundation

/// Egy előre (vagy játék közben) meghallgatott zene térképe. Csak számok; hang nincs benne.
/// Az idők zenei idők (mp).
public struct SongMap: Codable, Equatable, Sendable {
    public static let currentVersion = 1
    /// Ennyi hangerőérték jut egy másodpercre.
    public static let levelRate = 10.0

    public var version = SongMap.currentVersion
    public var duration: Double
    public var grid: BeatGrid
    public var sections: [SectionSpan]
    public var hits: [SectionFollower.Hit]
    /// Hangerő 0…1, `levelRate` érték másodpercenként; a nem hallott helyeken 0.
    public var levels: [Double]
    public var heard: [ClosedRange<Double>]
    public var sound: SoundProfile
    public var danceStart: Double
    /// A mély és a magas sáv ereje, a `levels` léptékében; élő játékból származó térképnél üres.
    public var lows: [Double]
    public var highs: [Double]
    /// Az 1 értékű `levels` valódi ereje; 0, ha nem ismert (élő játék).
    public var peak: Double
    /// A videó képe számokban; `nil`, ha nincs (fájl, élő játék, régi térkép).
    public var look: SongLook?

    public init(duration: Double, grid: BeatGrid, sections: [SectionSpan] = [], hits: [SectionFollower.Hit] = [],
                levels: [Double] = [], heard: [ClosedRange<Double>] = [], sound: SoundProfile = .neutral,
                danceStart: Double = 0, lows: [Double] = [], highs: [Double] = [], peak: Double = 0, look: SongLook? = nil) {
        self.duration = duration
        self.grid = grid
        self.sections = sections
        self.hits = hits
        self.levels = levels
        self.heard = heard
        self.sound = sound
        self.danceStart = danceStart
        self.lows = lows
        self.highs = highs
        self.peak = peak
        self.look = look
    }

    /// A tánc kezdete utáni résznek ekkora hányadát hallottuk, 0…1.
    public var coverage: Double { Self.coverage(of: heard, from: danceStart, to: duration) }
    public var isReady: Bool { coverage >= 0.9 }

    public func section(at time: Double) -> MusicSection {
        (sections.last { $0.start <= time } ?? sections.first)?.section ?? .groove
    }

    /// Hangerő 0…1; `nil`, ahol nem hallottuk a zenét.
    public func loudness(at time: Double) -> Double? {
        let i = Int((time * Self.levelRate).rounded(.down))
        return time >= 0 && levels.indices.contains(i) && hasHeard(time) ? levels[i] : nil
    }

    private func hasHeard(_ time: Double) -> Bool { heard.contains { $0.contains(time) } }

    // MARK: Tartományok

    public static func union(_ ranges: [ClosedRange<Double>]) -> [ClosedRange<Double>] {
        var result: [ClosedRange<Double>] = []
        for range in ranges.sorted(by: { $0.lowerBound < $1.lowerBound }) {
            if let last = result.last, range.lowerBound <= last.upperBound {
                result[result.count - 1] = last.lowerBound...max(last.upperBound, range.upperBound)
            } else {
                result.append(range)
            }
        }
        return result
    }

    /// A `start`…`end` közti, `heard` által le nem fedett részek.
    public static func gaps(in heard: [ClosedRange<Double>], from start: Double, to end: Double) -> [ClosedRange<Double>] {
        var gaps: [ClosedRange<Double>] = [], reached = start
        for range in union(heard) where range.upperBound > reached && range.lowerBound < end {
            if range.lowerBound > reached { gaps.append(reached...range.lowerBound) }
            reached = range.upperBound
        }
        if reached < end { gaps.append(reached...end) }
        return gaps
    }

    public static func coverage(of heard: [ClosedRange<Double>], from start: Double, to end: Double) -> Double {
        guard end > start else { return 0 }
        let missing = gaps(in: heard, from: start, to: end).reduce(0) { $0 + $1.upperBound - $1.lowerBound }
        return max(0, min(1, 1 - missing / (end - start)))
    }

    // MARK: Összefűzés

    /// Amit bármelyik hallott, megmarad; ahol mindkettő, ott a meglévő. A már kiosztott ütemek nem csúsznak el.
    public mutating func merge(_ other: SongMap) {
        // A kép mintái akkor is bekerülnek, ha hangból nincs új rész.
        let joinedLook = SongLook.merged(look, other.look)
        defer { look = joinedLook }
        guard !other.heard.isEmpty else { return }
        guard !heard.isEmpty else { self = other; return }
        let old = self
        let added = other.heard.flatMap { range in
            Self.gaps(in: old.heard, from: range.lowerBound, to: range.upperBound)
        }
        guard !added.isEmpty else { return }
        duration = max(duration, other.duration)
        heard = Self.union(old.heard + other.heard)

        // Ütemrács
        let first = old.heard.map(\.lowerBound).min()!
        var joined = Self.anchored(old.grid, to: old.heard.map(\.upperBound).max()!)
        let new = Self.anchored(other.grid, to: other.heard.map(\.upperBound).max()!)
        for range in added.sorted(by: { $0.lowerBound < $1.lowerBound }) where range.upperBound - range.lowerBound > 1 {
            joined = range.upperBound <= first
                ? new.spliced(with: joined, from: range.upperBound)
                : joined.spliced(with: new, from: range.lowerBound, to: range.upperBound)
        }
        joined.confidence = max(old.grid.confidence, other.grid.confidence)
        grid = joined.steadied()

        hits = (old.hits + other.hits.filter { !old.hasHeard($0.time) }).sorted { $0.time < $1.time }

        // Hangerő: közös léptékre hozva
        let top = max(old.peak, other.peak)
        let scaleOld = old.peak > 0 ? old.peak / top : 1, scaleNew = other.peak > 0 ? other.peak / top : 1
        let count = max(old.levels.count, other.levels.count)
        func combine(_ a: [Double], _ b: [Double]) -> [Double] {
            (0..<count).map { i in
                let time = (Double(i) + 0.5) / Self.levelRate
                if old.hasHeard(time), i < a.count { return Self.rounded(a[i] * scaleOld) }
                return i < b.count ? Self.rounded(b[i] * scaleNew) : 0
            }
        }
        levels = combine(old.levels, other.levels)
        peak = top
        let hasBands = !old.lows.isEmpty && !other.lows.isEmpty
        lows = hasBands ? combine(old.lows, other.lows) : []
        highs = hasBands ? combine(old.highs, other.highs) : []

        let kept = Self.length(old.heard), extra = Self.length(added)
        func mix(_ a: Double, _ b: Double) -> Double { (a * kept + b * extra) / (kept + extra) }
        sound = SoundProfile(energy: mix(old.sound.energy, other.sound.energy), bass: mix(old.sound.bass, other.sound.bass),
                             brightness: mix(old.sound.brightness, other.sound.brightness), punch: mix(old.sound.punch, other.sound.punch))
        // A tánc kezdetét az tudja, aki korábbról hallotta a dalt.
        if other.heard.map(\.lowerBound).min()! < first { danceStart = other.danceStart }

        if hasBands {
            // Most több a dalból: a részeket újra az egészhez mérjük.
            sections = SongSections.classify(self)
        } else {
            let cuts = Set(old.sections.map(\.start) + other.sections.map(\.start) + heard.map(\.lowerBound)
                + old.heard.flatMap { [$0.lowerBound, $0.upperBound.nextUp] }).sorted()
            sections = SongSections.compact(cuts.map { time in
                let owner = old.hasHeard(time) || !other.hasHeard(time) ? old : other
                return SectionSpan(start: time, section: owner.section(at: time))
            })
        }
    }

    private static func length(_ ranges: [ClosedRange<Double>]) -> Double {
        ranges.reduce(0) { $0 + $1.upperBound - $1.lowerBound }
    }

    /// Az egyenletes folytatást is kiírja horgonyokba, hogy az összefűzés ne veszítse el.
    private static func anchored(_ grid: BeatGrid, to end: Double) -> BeatGrid {
        var result = grid
        while result.anchors[result.anchors.count - 1] + result.period <= end {
            result.anchors.append(result.anchors[result.anchors.count - 1] + result.period)
        }
        return result
    }

    static func rounded(_ x: Double) -> Double { (x * 10000).rounded() / 10000 }
}

/// Élő játék közben gyűjti, amit hallottunk, hogy a végén térkép legyen belőle.
public struct LiveSongMap: Sendable {
    public let duration: Double
    private var heard: [ClosedRange<Double>] = []
    private var current: ClosedRange<Double>?
    private var levels: [Double]
    private var hits: [SectionFollower.Hit] = []
    private var sections: [SectionSpan] = []

    /// Ennél rövidebb, összefüggő rész nem számít.
    private static let shortest = 4.0

    public init(duration: Double) {
        self.duration = max(0, duration)
        levels = [Double](repeating: 0, count: Int((self.duration * SongMap.levelRate).rounded(.up)))
    }

    /// Képkockánként hívandó, amíg szól a zene: ebből tudjuk, mit hallottunk.
    public mutating func add(loudness: Double, at time: Double) {
        guard time >= 0, time <= duration else { return }
        // Megállás, reklám vagy tekerés után új rész kezdődik.
        if let range = current, time >= range.upperBound - 0.1, time <= range.upperBound + 1 {
            let from = Int(range.upperBound * SongMap.levelRate), to = Int(time * SongMap.levelRate)
            for i in from...max(from, to) where i < levels.count { levels[i] = SongMap.rounded(min(1, max(0, loudness))) }
            current = range.lowerBound...max(range.upperBound, time)
        } else {
            close()
            current = time...time
        }
    }

    public mutating func add(hits new: [SectionFollower.Hit]) { hits += new }

    /// A zenerész-váltások (és az induló rész), a `SectionFollower` szerint.
    public mutating func add(section: MusicSection, at time: Double) {
        sections.removeAll { abs($0.start - time) < 0.5 }
        sections.append(SectionSpan(start: max(0, time), section: section))
    }

    private mutating func close() {
        if let current, current.upperBound - current.lowerBound >= Self.shortest { heard = SongMap.union(heard + [current]) }
        current = nil
    }

    /// `nil`, ha nem hallottunk eleget.
    public func map(grid: BeatGrid, sound: SoundProfile = .neutral, danceStart: Double = 0) -> SongMap? {
        var copy = self
        copy.close()
        guard !copy.heard.isEmpty else { return nil }
        var kept: [SectionFollower.Hit] = []
        for hit in hits.sorted(by: { $0.time < $1.time }) where copy.heard.contains(where: { $0.contains(hit.time) }) {
            if let last = kept.last, hit.time - last.time < 0.05 { continue }
            kept.append(hit)
        }
        return SongMap(duration: duration, grid: grid, sections: SongSections.compact(sections.sorted { $0.start < $1.start }),
                       hits: kept, levels: copy.levels, heard: copy.heard, sound: sound, danceStart: danceStart)
    }
}

extension [SectionFollower.Hit] {
    /// A `time` körüli ütések; a tömb időrendben van.
    public func near(_ time: Double) -> [SectionFollower.Hit] {
        var low = 0, high = count
        while low < high {
            let middle = (low + high) / 2
            if self[middle].time < time - 1 { low = middle + 1 } else { high = middle }
        }
        return Array(self[low...].prefix { $0.time <= time + 0.5 })
    }
}
