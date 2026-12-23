import Foundation

public struct ChartEvent: Codable, Equatable, Sendable {
    public var beat: Double
    public var move: Move
    public init(beat: Double, move: Move) { self.beat = beat; self.move = move }
}

public struct Chart: Codable, Equatable, Sendable {
    public var difficulty: Difficulty
    public var seed: UInt64
    public var events: [ChartEvent]

    static let phraseBeats = 16.0
    static let leadIn = 4.5, leadOut = 3.0

    /// 16 ütemes frázisokból épít pályát. Minden frázis kétszer hangzik el, hogy tanulható legyen,
    /// minden negyedik vége pedig pihenő.
    public static func generate(grid: BeatGrid, duration: Double, difficulty: Difficulty,
                                allowed: Set<Move>, seed: UInt64,
                                keeping kept: [ChartEvent] = [], from: Double? = nil) -> Chart {
        var chart = Chart(difficulty: difficulty, seed: seed, events: kept)
        let moves = Move.allCases.filter(allowed.contains)
        guard !moves.isEmpty else { return chart }
        var rng = SplitMix64(seed: seed)

        var start = from.map { grid.beat(at: $0).rounded(.up) } ?? (grid.beat(at: leadIn) / 4).rounded(.up) * 4
        if let last = kept.last { start = max(start, last.beat + 2) }
        let last = grid.beat(at: duration - leadOut)
        let range = difficulty.movesPerMinute
        let perMinute = (range.lowerBound + range.upperBound) / 2 * 1.05
        var carry = 0.0, phraseIndex = 0
        var pattern: [Move] = []

        while start < last {
            // A frázis tényleges hosszából, így tempóváltás után is jó a sűrűség.
            let seconds = grid.time(atBeat: start + phraseBeats) - grid.time(atBeat: start)
            let exact = perMinute * seconds / 60 + carry
            let count = max(1, Int(exact.rounded()))
            carry = exact - Double(count)
            let slot = [2, 1, 0.5].first { Double(count) <= phraseBeats / $0 } ?? 0.25
            if phraseIndex % 2 == 0 { pattern = [] }
            while pattern.count < count { pattern.append(moves.randomElement(using: &rng)!) }

            for i in 0..<count {
                let position = (Double(i) * phraseBeats / Double(count) / slot).rounded(.down) * slot
                if phraseIndex % 4 == 3, position >= 12 { continue }
                guard start + position <= last else { break }
                let beat = start + position
                let move = fitting(pattern[i], at: beat, after: chart.events.last, moves: moves, using: &rng)
                pattern[i] = move
                chart.events.append(ChartEvent(beat: beat, move: move))
            }
            phraseIndex += 1
            start += phraseBeats
        }
        return chart
    }

    private static func fitting(_ move: Move, at beat: Double, after previous: ChartEvent?, moves: [Move],
                                using rng: inout SplitMix64) -> Move {
        guard let previous else { return move }
        func fits(_ m: Move) -> Bool {
            m != previous.move && !(m.isDemanding && previous.move.isDemanding && beat - previous.beat < 2)
        }
        return fits(move) ? move : moves.filter(fits).randomElement(using: &rng) ?? move
    }
}
