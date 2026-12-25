import Foundation

public enum Grade: String, Codable, CaseIterable, Sendable {
    case perfect = "PERFECT", great = "GREAT", good = "GOOD", ok = "OK", miss = "MISS"

    public var points: Int {
        switch self {
        case .perfect: 1000
        case .great: 750
        case .good: 500
        case .ok: 250
        case .miss: 0
        }
    }

    var window: Double {
        switch self {
        case .perfect: 0.08
        case .great: 0.15
        case .good: 0.25
        case .ok, .miss: 0.4
        }
    }
}

public struct Judgement: Equatable, Sendable {
    public var event: ChartEvent
    public var grade: Grade
    /// A vicces alakzatért járó külön pont, egyébként 0.
    public var bonus: Int
    /// A mozdulatért kapott összes pont, a bónusszal együtt.
    public var points: Int
}

/// Egy játékos pontozása. A kameraképek időbélyegével dolgozik, nem a feldolgozás idejével.
public struct Judge: Sendable {
    /// Eltalált vicces alakzatért ennyi jár, a sorozat szorzója nélkül.
    public static let funnyBonus = 500

    public private(set) var score = 0
    public private(set) var combo = 0
    public private(set) var bestCombo = 0
    public private(set) var counts: [Grade: Int] = [:]
    /// Érzékelési kiesés miatt nem értékelt mozdulatok.
    public private(set) var skippedEvents: [ChartEvent] = []
    public var skipped: Int { skippedEvents.count }

    private struct Span { var start: Double; var end: Double; var used = false }
    private var events: [ChartEvent]
    /// Fokozatonként az időablak szorzója és az ütem, amelytől érvényes.
    private var scales: [(fromBeat: Double, scale: Double)]
    private var next = 0
    private var spans: [Move: [Span]] = [:]
    private var visibility: [(time: Double, seen: Set<Move>)] = []
    /// Ennél régebben felvett tartás már nem számít a mozdulatnak. Eddig látszik előre a kapu,
    /// így aki azonnal felveszi a testhelyzetet és megvárja az ütemet, jól csinálja.
    private let holdLimit = 4.0
    private let dropout = 0.15

    public init(events: [ChartEvent], difficulty: Difficulty) {
        self.events = events
        scales = [(-.infinity, difficulty.toleranceScale)]
    }

    /// A még el nem bírált mozdulatok cseréje tempóváltásnál; a pontszám megmarad.
    mutating func replaceEvents(with new: [ChartEvent]) {
        precondition(new.count >= next && new[..<next] == events[..<next])
        events = new
    }

    /// Új fokozat: a már látható mozdulatokra a régi időablak marad.
    mutating func change(to difficulty: Difficulty, fromBeat: Double) {
        scales.append((fromBeat, difficulty.toleranceScale))
    }

    private func scale(atBeat beat: Double) -> Double { scales.last { $0.fromBeat <= beat }!.scale }

    /// Ennyi mozdulat dőlt már el.
    var resolvedCount: Int { next }

    public static func multiplier(for combo: Int) -> Double {
        switch combo {
        case 200...: 4
        case 100...: 3
        case 50...: 2
        case 25...: 1.5
        case 10...: 1.2
        default: 1
        }
    }

    /// - Parameters:
    ///   - active: az éppen látható mozdulatok; `nil`, ha a játékos nem látszik.
    ///   - watched: a képen eldönthető mozdulatok; amihez nem látszik elég a testből, az kimarad, nem hiba.
    public mutating func observe(time: Double, active: Set<Move>?, watched: Set<Move> = Set(Move.allCases),
                                 grid: BeatGrid) -> [Judgement] {
        visibility.append((time, active == nil ? [] : watched))
        visibility.removeAll { $0.time < time - 3 }
        for move in active ?? [] {
            if let last = spans[move]?.last, time - last.end <= dropout {
                spans[move]![spans[move]!.count - 1].end = time
            } else {
                spans[move, default: []].append(Span(start: time, end: time))
            }
        }
        for move in spans.keys { spans[move]!.removeAll { $0.end < time - 3 } }

        var results: [Judgement] = []
        while next < events.count {
            let event = events[next], due = grid.time(atBeat: event.beat), scale = scale(atBeat: event.beat), limit = Grade.ok.window * scale
            guard time >= due else { break }
            let best = (spans[event.move] ?? []).indices
                .compactMap { i in delay(of: spans[event.move]![i], due: due).map { (i, $0) } }
                .min { $0.1 < $1.1 }
            if let (index, delay) = best, delay <= limit + 1e-9 {
                guard time >= due + delay - 1e-9 else { break }
                spans[event.move]![index].used = true
                results.append(record(event, grade(for: delay, scale: scale)))
            } else {
                guard time > due + limit else { break }
                // a másik lábbal tappantás és a rúgás helyetti tappantás is ér valamit
                let nearly: Move? = switch event.move {
                case .stompLeft, .stompRight: event.move.mirrored
                case .kickLeft: .stompLeft
                case .kickRight: .stompRight
                default: nil
                }
                let other = nearly.flatMap { spans[$0]?.firstIndex(where: { !$0.used && abs($0.start - due) <= limit }) }
                if let nearly, let i = other {
                    spans[nearly]![i].used = true
                    results.append(record(event, .ok))
                    next += 1
                    continue
                }
                let around = visibility.filter { abs($0.time - due) <= limit }
                if around.isEmpty || around.count(where: { $0.seen.contains(event.move) }) * 2 < around.count {
                    skippedEvents.append(event)
                } else {
                    results.append(record(event, .miss))
                }
            }
            next += 1
        }
        return results
    }

    /// Hosszú akadály eredménye: ugyanaz a sorozat, szorzó és számlálás. A kapott pontot adja vissza.
    public mutating func add(hold grade: Grade) -> Int {
        combo = grade == .miss ? 0 : combo + 1
        bestCombo = max(bestCombo, combo)
        counts[grade, default: 0] += 1
        let points = Int((Double(grade.points) * Self.multiplier(for: combo)).rounded())
        score += points
        return points
    }

    private func delay(of span: Span, due: Double) -> Double? {
        guard !span.used, due - span.start <= holdLimit else { return nil }
        if span.start > due { return span.start - due }
        return max(0, due - span.end)
    }

    private func grade(for delay: Double, scale: Double) -> Grade {
        [Grade.perfect, .great, .good, .ok].first { delay <= $0.window * scale + 1e-9 } ?? .miss
    }

    private mutating func record(_ event: ChartEvent, _ grade: Grade) -> Judgement {
        let bonus = event.isFunny && grade != .miss ? Self.funnyBonus : 0
        let points = add(hold: grade) + bonus
        score += bonus
        return Judgement(event: event, grade: grade, bonus: bonus, points: points)
    }
}
