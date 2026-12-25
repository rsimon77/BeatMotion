import Foundation

public struct ChartEvent: Codable, Equatable, Sendable {
    public var beat: Double
    public var move: Move
    /// Vicces alakzat jön a szokásos helyett, eltalálva plusz pontot ér.
    public var isFunny: Bool
    public init(beat: Double, move: Move, isFunny: Bool = false) { self.beat = beat; self.move = move; self.isFunny = isFunny }
}

public struct Chart: Codable, Equatable, Sendable {
    public var difficulty: Difficulty
    public var seed: UInt64
    public var events: [ChartEvent]
    /// Hosszú akadályok, kezdet szerint.
    public var holds: [Hold] = []

    static let phraseBeats = 16.0
    /// A bemelegítés hossza: két frázis.
    public static let warmUpBeats = 32.0
    static let leadIn = 4.5, leadOut = 3.0
    /// Ilyen sorrendben telik meg egy 16 ütéses frázis: előbb az ütemek eleje, aztán a felük, végül a többi ütés.
    static let strongFirst: [Double] = {
        let beats: [Double] = [0, 8, 4, 12, 6, 14, 2, 10, 7, 15, 3, 11, 5, 13, 1, 9]
        return beats + beats.map { $0 + 0.5 }
    }()

    /// 16 ütéses frázisokból épít pályát, rövid táncfigurákból. A `seed` (a zene száma) választja ki a zene saját
    /// figuráit, a `play` a sorrendjüket, így újrajátszva sem ugyanaz jön. Négy frázisból a második az első
    /// tükörképe, hogy tanulható legyen. Két mozdulat között sosem kell `longestWait`-nél többet várni.
    /// - Parameters:
    ///   - sections: a zene előre ismert részei; ha nem üres, minden frázis a kezdetekor szóló részhez igazodik.
    ///   - keepingHolds: a megtartott hosszú akadályok; újak csak az új szakaszra kerülnek.
    ///   - section: a zene éppen szóló része; csúcspontnál sűrűbb és ugrálósabb, csendes résznél lazább.
    ///   - warmUpEnd: eddig az ütésig egyenletes, könnyű bemelegítés.
    ///   - accents: a dobok élőben hallott mintája: a sűrítő mozdulatok a hangsúlyos helyekre kerülnek,
    ///     mély ütésre inkább láb-, magasra inkább karmozdulat.
    public static func generate(grid: BeatGrid, duration: Double, difficulty: Difficulty,
                                allowed: Set<Move>, seed: UInt64, play: UInt64 = 0,
                                section: MusicSection = .groove, warmUpEnd: Double? = nil,
                                keeping kept: [ChartEvent] = [], from: Double? = nil,
                                accents: Accents? = nil, sections: [SectionSpan] = [],
                                keepingHolds: [Hold] = []) -> Chart {
        var chart = Chart(difficulty: difficulty, seed: seed, events: kept, holds: keepingHolds)
        // oldalra lépni a falak miatt kell
        let moves = Move.allCases.filter { allowed.contains($0) && !$0.isStep }
        guard !moves.isEmpty else { return chart }
        var rng = SplitMix64(seed: seed &+ play &* 0x9E37_79B9_7F4A_7C15)

        var start = firstBeat(grid: grid, from: from)
        // a kerekítési hiba ne toljon el két ütést
        if let last = kept.last { start = max(from.map { ((grid.beat(at: $0) - 1e-6) / 2).rounded(.up) * 2 } ?? 0, ((last.beat + 1) / 2).rounded(.up) * 2) }
        let last = grid.beat(at: duration - leadOut)
        let range = difficulty.movesPerMinute
        var carry = 0.0, phraseIndex = 0
        var pattern: [Move] = [], wasWarmUp = false
        let gentle = moves.filter { !$0.isJump && $0 != .squat && $0 != .squatUp }
        var routines: [MusicSection: Routine] = [:]
        let regionStart = start
        var warmUp = Routine(warmUpWith: moves, song: seed)

        while start < last {
            let now = Self.section(at: grid.time(atBeat: start), in: sections, or: section)
            let perMinute = switch now {
            case .calm: range.lowerBound
            case .groove: (range.lowerBound + range.upperBound) / 2
            case .intense: range.upperBound
            }
            // A frázis tényleges hosszából, így tempóváltás után is jó a sűrűség.
            let seconds = grid.time(atBeat: start + phraseBeats) - grid.time(atBeat: start)
            let exact = perMinute * seconds / 60 + carry
            let isWarmUp = warmUpEnd.map { start < $0 } ?? false
            // a bemelegítés és a legkönnyebb fokozat ritmusa egyenletes
            let positions = Self.positions(count: isWarmUp || difficulty == .kids ? 0 : Int(exact.rounded()), beat: seconds / phraseBeats,
                                           longestWait: isWarmUp ? Difficulty.kids.longestWait : difficulty.longestWait,
                                           start: start, accents: accents)
            let count = positions.count
            carry = max(-2, min(2, exact - Double(count)))
            pattern = phraseIndex % 4 == 1 && !isWarmUp && !wasWarmUp ? pattern.map(\.mirrored) : []
            wasWarmUp = isWarmUp
            let isFresh = pattern.isEmpty
            var routine = routines[now] ?? Routine(moves, song: seed, section: now)
            while pattern.count < count { pattern += isWarmUp ? warmUp.nextFigure(using: &rng) : routine.nextFigure(using: &rng) }
            routines[now] = routine
            // a tükrözött ismétlés marad, ahogy megtanulták
            if isFresh, let accents { match(&pattern, to: accents, at: positions.map { start + $0 }, after: chart.events.last?.move) }

            for (i, position) in positions.enumerated() {
                guard start + position <= last else { break }
                let beat = start + position
                let move = fitting(pattern[i], at: beat, after: chart.events, moves: isWarmUp ? gentle : moves, using: &rng)
                pattern[i] = move
                chart.events.append(ChartEvent(beat: beat, move: move))
            }
            phraseIndex += 1
            // tempóváltás után a bemelegítés vége frázis közepére is eshet
            if isWarmUp, let warmUpEnd, start + phraseBeats > warmUpEnd {
                chart.events.removeAll { $0.beat >= warmUpEnd && $0.beat >= start }
                start = warmUpEnd
            } else {
                start += phraseBeats
            }
        }
        // saját véletlen, így a mozdulatok választása nem változik
        var holdRng = SplitMix64(seed: seed &+ play &* 0x9E37_79B9_7F4A_7C15 ^ 0x401D)
        chart = HoldPlanner.plan(chart: chart, sections: sections, grid: grid, allowed: allowed, using: &holdRng,
                                 section: section, from: regionStart, until: last, warmUpEnd: warmUpEnd, keptEvents: kept.count)
        FunnyShapes.mark(&chart.events, from: kept.count, warmUpEnd: warmUpEnd, seed: seed, play: play)
        return chart
    }

    /// A `time`-kor szóló rész; előre ismert részek nélkül `section`.
    static func section(at time: Double, in sections: [SectionSpan], or section: MusicSection) -> MusicSection {
        (sections.last { $0.start <= time + 1e-6 } ?? sections.first)?.section ?? section
    }

    /// Itt jön az első mozdulat: a kezdet (`from`, vagy a rövid felvezetés) utáni első ütemkezdet.
    static func firstBeat(grid: BeatGrid, from: Double?) -> Double { (grid.beat(at: from ?? leadIn) / 4).rounded(.up) * 4 }

    /// Egyenletes alap, hogy ne legyen várakozás, és annyi további ütés, amennyi a sűrűséghez kell.
    private static func positions(count: Int, beat: Double, longestWait: Double, start: Double,
                                  accents: Accents?) -> [Double] {
        let steady = stride(from: 0, to: phraseBeats, by: 2 * beat <= longestWait ? 2 : 1).map { $0 }
        // fél ütésre csak lassú zenénél jut idő
        var extra = strongFirst.filter { !steady.contains($0) && ($0 == $0.rounded() || beat > 0.7) }
        if let accents {
            // a hangsúlyosabb előre, egyforma erősnél a szokásos sorrend
            extra = extra.enumerated().map { (strength: accents.strength(atBeat: start + $0.element), order: $0.offset, position: $0.element) }
                .sorted { ($0.strength, -$0.order) > ($1.strength, -$1.order) }.map(\.position)
        }
        return (steady + extra.prefix(max(0, count - steady.count))).sorted()
    }

    /// Szomszédos mozdulatok cseréje, ahol így jobban illenek a hanghoz. A fajták aránya nem változik:
    /// csak olyan csere jön, amely után a `fitting`-nek nem akad több cserélnivalója.
    private static func match(_ pattern: inout [Move], to accents: Accents, at beats: [Double], after previous: Move?) {
        func legness(_ m: Move) -> Double { (m.usesLegs ? 1 : 0) - (m.usesArms ? 1 : 0) }
        var i = 0
        while i + 1 < beats.count {
            let wants = accents.legPreference(atBeat: beats[i]) - accents.legPreference(atBeat: beats[i + 1])
            func clashes(_ a: Move, _ b: Move) -> Int {
                let around = [i > 0 ? pattern[i - 1] : previous, a, b, i + 2 < pattern.count ? pattern[i + 2] : nil].compactMap { $0 }
                return zip(around, around.dropFirst()).filter { clash($0, $1) }.count
            }
            if wants * (legness(pattern[i + 1]) - legness(pattern[i])) > 0.5,
               clashes(pattern[i + 1], pattern[i]) <= clashes(pattern[i], pattern[i + 1]) {
                pattern.swapAt(i, i + 1)
                i += 2
            } else {
                i += 1
            }
        }
    }

    /// Ez a kettő nem jöhet gyorsan egymás után.
    static func clash(_ a: Move, _ b: Move, gap: Double = 0) -> Bool {
        // ugyanaz a láb nem ér vissza ilyen gyorsan
        a == b || (b.liftedFoot != 0 && b.liftedFoot == a.liftedFoot && gap < 1.5) || (b.isDemanding && a.isDemanding && gap < 2)
    }

    private static func fitting(_ move: Move, at beat: Double, after events: [ChartEvent], moves: [Move],
                                using rng: inout SplitMix64) -> Move {
        guard let previous = events.last else { return move }
        func fits(_ m: Move) -> Bool { !clash(previous.move, m, gap: beat - previous.beat) }
        if fits(move) { return move }
        if moves.contains(move.mirrored), fits(move.mirrored) { return move.mirrored }
        // két nehéz mozdulat közé gyors tappantás kerül
        return moves.filter { fits($0) && $0.isStomp }.randomElement(using: &rng)
            ?? moves.filter { fits($0) && !$0.isDemanding }.randomElement(using: &rng)
            ?? moves.filter(fits).randomElement(using: &rng) ?? move
    }
}

/// Egy zene saját figurái, fajtánként keverve: tappantás, ugrás, kéz, láb és kéz együtt, hajolás.
private struct Routine {
    private static let stomps: [[Move]] = [
        [.stompLeft, .stompRight, .stompLeft, .stompRight],
        [.stompLeft, .stompRight, .hop],
        [.stompLeft, .stompRight, .hop, .stompRight, .stompLeft, .jump],
        [.stompLeft, .stompRight, .stompLeft, .clap],
        [.stompLeft, .stompRight, .armsOut],
        [.stompLeft, .punchLeft, .stompRight, .punchRight],
        [.stompLeft, .stompRight, .jump],
        [.stompLeft, .stompRight, .clapUp],
        [.stompLeft, .leftHandUp, .stompRight, .rightHandUp],
        [.stompLeft, .stompRight, .stompLeft, .jumpUp],
        [.kickLeft, .stompRight, .kickRight, .stompLeft],
        [.kickLeft, .clap, .kickRight, .clapUp],
        [.stompLeft, .kickRight, .hop, .stompRight, .kickLeft, .jump],
    ]
    private static let jumps: [[Move]] = [
        [.hop, .stompLeft, .hop, .stompRight], [.jump, .stompLeft, .stompRight, .clap], [.jumpUp, .stompLeft, .stompRight],
        [.hop, .stompLeft, .stompRight, .hop], [.jump, .fistsLeft, .jump, .fistsRight],
        [.jumpUp, .stompLeft, .hop], [.hop, .punchLeft, .hop, .punchRight], [.jump, .stompLeft, .jumpUp, .stompRight],
    ]
    private static let arms: [[Move]] = [
        [.punchLeft, .punchRight, .fistsLeft, .fistsRight], [.armsOut, .clap, .armsOut, .clapUp],
        [.leftHandUp, .rightHandUp, .bothHandsUp], [.fistsLeft, .fistsRight, .clap],
        [.punchLeft, .punchRight, .clapUp], [.bothHandsUp, .armsOut, .clap],
        [.fistsLeft, .punchRight, .fistsRight, .punchLeft], [.leftHandUp, .fistsRight, .rightHandUp, .fistsLeft],
    ]
    private static let combined: [[Move]] = [
        [.star, .stompLeft, .star], [.widePunchLeft, .clap, .widePunchRight], [.kneeLeft, .kneeRight],
        [.squat, .stompLeft, .jumpUp], [.squatUp, .clapUp, .star], [.kneeLeft, .clap, .kneeRight, .clap],
        [.wideStance, .armsOut, .star], [.squatUp, .stompLeft, .stompRight], [.star, .stompLeft, .stompRight, .star],
        [.widePunchLeft, .widePunchRight, .squat],
        [.kickLeft, .leftHandUp, .kickRight, .rightHandUp], [.kneeLeft, .stompRight, .kickLeft, .clap],
    ]
    private static let sways: [[Move]] = [
        [.leanLeft, .stompLeft, .leanRight, .stompRight], [.stompLeft, .hop, .stompRight, .hop],
        [.leanLeft, .hop, .leanRight, .hop], [.stompLeft, .bothHandsUp, .stompRight, .jump],
        [.stompLeft, .stompRight, .leanLeft, .hop], [.stompLeft, .clap, .stompRight, .clap],
        [.stompLeft, .kickRight, .stompRight, .kickLeft],
    ]
    /// Bemelegítés: helyben járás, karnyitás, hajolgatás; ugrás és guggolás nélkül.
    private static let warmUps: [[Move]] = [
        [.stompLeft, .stompRight, .stompLeft, .stompRight], [.stompLeft, .stompRight, .leftHandUp, .rightHandUp],
        [.stompLeft, .punchLeft, .stompRight, .punchRight], [.stompLeft, .stompRight, .armsOut, .bothHandsUp],
        [.leanLeft, .stompLeft, .leanRight, .stompRight], [.stompLeft, .clap, .stompRight, .clap],
        [.kneeLeft, .stompRight, .kneeRight, .stompLeft],
    ]
    /// Ilyen gyakran jönnek a fajták. Két kisebb kör váltja egymást, hogy egyik fajta se maradjon ki sokáig.
    private static func cycles(_ section: MusicSection) -> [[Int]] {
        switch section {
        case .calm: [[0, 2, 4, 3], [0, 2, 0, 4]]
        case .groove: [[0, 0, 3, 1, 1, 3, 4], [0, 0, 1, 3, 1, 2, 4]]
        case .intense: [[0, 1, 1, 0, 3], [1, 0, 1, 1, 4]]
        }
    }
    private let cycles: [[Int]]

    private let figures: [[[Move]]]
    private var piles: [[[Move]]]
    private var order: [Int] = []
    private var round = 0

    init(_ moves: [Move], song: UInt64, section: MusicSection) {
        cycles = Self.cycles(section)
        var rng = SplitMix64(seed: song &+ 0x5EED)
        figures = [Self.stomps, Self.jumps, Self.arms, Self.combined, Self.sways].map { kind in
            let usable = kind.map { $0.filter(moves.contains) }.filter { !$0.isEmpty }
            return Array(usable.shuffled(using: &rng).prefix(max(3, (kind.count + 1) / 2)))
        }
        piles = figures.map { _ in [] }
        if figures.allSatisfy(\.isEmpty) { fallback = moves }
    }
    init(warmUpWith moves: [Move], song: UInt64) {
        cycles = [[0]]
        let usable = Self.warmUps.map { $0.filter(moves.contains) }.filter { !$0.isEmpty }
        figures = [usable]
        piles = [[]]
        if usable.isEmpty { fallback = moves }
    }
    /// Ha egyik figurából sem maradt semmi, az engedélyezett mozdulatok jönnek.
    private var fallback: [Move] = []

    mutating func nextFigure(using rng: inout SplitMix64) -> [Move] {
        guard fallback.isEmpty else { return fallback.shuffled(using: &rng) }
        while order.isEmpty {
            order = cycles[round % cycles.count].filter { !figures[$0].isEmpty }.shuffled(using: &rng)
            round += 1
        }
        let kind = order.removeLast()
        if piles[kind].isEmpty { piles[kind] = figures[kind].shuffled(using: &rng) }
        let figure = piles[kind].removeLast()
        let first = Bool.random(using: &rng) ? figure : figure.map(\.mirrored)
        // a rövid figura rögtön a másik oldalra is jön, mint a táncórán: így megtanulható
        return first.count == 3 && first != first.map(\.mirrored) ? first + first.map(\.mirrored) : first
    }
}
