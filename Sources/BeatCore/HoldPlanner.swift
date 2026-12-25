/// Hosszú akadályok a pályára, és az alattuk, utánuk nem illő mozdulatok cseréje.
enum HoldPlanner {
    private static let phrase = Chart.phraseBeats
    /// Ennyi ütés telik el legalább két akadály között, és az akadály utáni nehéz mozdulatig.
    private static let rest = 1.0

    /// - Parameters:
    ///   - chart: a mozdulatok; a `holds` a megtartott akadályok, ezek nem változnak.
    ///   - sections: a zene előre ismert részei; ha üres, végig `section`.
    ///   - from: innen (ütés) jöhet új akadály.
    ///   - until: eddig kell véget érnie.
    ///   - keptEvents: ennyi mozdulat a korábbi pályából való, ezek nem cserélhetők.
    static func plan(chart: Chart, sections: [SectionSpan], grid: BeatGrid, allowed: Set<Move>,
                     using rng: inout SplitMix64, section: MusicSection = .groove, from: Double = 0, until: Double,
                     warmUpEnd: Double? = nil, keptEvents: Int = 0) -> Chart {
        var chart = chart
        let boundaries = sections.dropFirst().map { (grid.beat(at: $0.start) / 4).rounded() * 4 }
        var window = (from / phrase).rounded(.down) * phrase

        while window < until {
            let isWarmUp = warmUpEnd.map { max(window, from) < $0 } ?? false
            let now = Chart.section(at: grid.time(atBeat: window), in: sections, or: section)
            let count = switch isWarmUp ? .calm : now {
            case .calm: 1
            case .groove: Int.random(in: 1...2, using: &rng)
            case .intense: 2
            }
            let span = phrase / Double(count)
            for part in 0..<count {
                let start = window + Double(part) * span, end = start + span
                guard !chart.holds.contains(where: { $0.beat >= start && $0.beat < end }) else { continue }
                let earliest = max(from, chart.holds.last.map { $0.end + rest } ?? 0)
                func kinds(at beat: Double) -> [HoldKind] {
                    let room = min(end - rest, until) - beat
                    return Self.kinds(allowed, after: chart.holds, isWarmUp: warmUpEnd.map { beat < $0 } ?? false)
                        .filter { lengths($0).lowerBound <= room }
                }
                let slots = stride(from: start, to: end, by: 4).filter { $0 >= earliest && !kinds(at: $0).isEmpty }
                guard !slots.isEmpty else { continue }
                // a zene részének határán a legjobb; két akadálynál a fél frázis eleje, egynél bárhol
                let beat = slots.first(where: boundaries.contains)
                    ?? (count == 1 ? slots.randomElement(using: &rng)! : slots[0])
                let kind = kinds(at: beat).randomElement(using: &rng)!
                let longest = min(lengths(kind).upperBound, (min(end - rest, until) - beat).rounded(.down))
                let length = Double(Int.random(in: Int(lengths(kind).lowerBound)...Int(longest), using: &rng))
                chart.holds.append(Hold(beat: beat, length: length, kind: kind))
            }
            window += phrase
        }
        fit(&chart, from: keptEvents, allowed: allowed, using: &rng)
        enliven(&chart, from: keptEvents, allowed: allowed, warmUpEnd: warmUpEnd, using: &rng) {
            Chart.section(at: grid.time(atBeat: $0), in: sections, or: section)
        }
        return chart
    }

    private static func lengths(_ kind: HoldKind) -> ClosedRange<Double> {
        switch kind {
        case .wallLeft, .wallRight: 4...8
        case .wallBoth, .stripLeft, .stripRight: 2...4
        case .block: 4...4
        case .beam: 2...2
        }
    }

    /// A most jöhető fajták; az oldalfalak többször szerepelnek, mert azoknál lépni is kell.
    private static func kinds(_ allowed: Set<Move>, after holds: [Hold], isWarmUp: Bool) -> [HoldKind] {
        let lastWall = holds.last { [.wallLeft, .wallRight, .wallBoth].contains($0.kind) }?.kind
        let walls: [HoldKind] = [.wallLeft, .wallRight, .wallBoth].filter { kind in
            let needs: [Move] = switch kind {
            case .wallLeft: [.stepRight]
            case .wallRight: [.stepLeft]
            default: [.stepLeft, .stepRight]
            }
            // egy oldalfal után nem jöhet ugyanarra az oldalra
            return needs.allSatisfy(allowed.contains) && kind != lastWall && (kind != .wallBoth || lastWall != nil)
        }
        if isWarmUp { return walls.filter { $0 != .wallBoth } }
        let legs: [(HoldKind, Move)] = [(.block, .wideStance), (.beam, .squat), (.stripLeft, .stompLeft), (.stripRight, .stompRight)]
        let sides = walls.filter { $0 != .wallBoth }
        return walls + sides + sides + legs.filter { allowed.contains($0.1) }.map(\.0)
    }

    private static let hands: Set<Move> = [.leftHandUp, .rightHandUp, .bothHandsUp, .clap, .clapUp, .punchLeft, .punchRight,
                                           .armsOut, .fistsLeft, .fistsRight]

    /// Jöhet-e ez a mozdulat az akadály alatt: fal mellett a szabad oldalon kéz és tappantás, különben csak kéz.
    private static func suits(_ move: Move, _ kind: HoldKind) -> Bool {
        switch kind {
        case .wallLeft: move.isStomp || hands.subtracting([.leftHandUp, .punchLeft, .fistsLeft, .armsOut]).contains(move)
        case .wallRight: move.isStomp || hands.subtracting([.rightHandUp, .punchRight, .fistsRight, .armsOut]).contains(move)
        case .wallBoth: move.isStomp || [.leftHandUp, .rightHandUp, .bothHandsUp, .clap, .clapUp].contains(move)
        case .block, .beam, .stripLeft, .stripRight: hands.contains(move)
        }
    }

    /// A nem illő mozdulat helyére illő kerül, nem marad ki, így nem kell várakozni.
    private static func fit(_ chart: inout Chart, from first: Int, allowed: Set<Move>, using rng: inout SplitMix64) {
        let moves = Move.allCases.filter { allowed.contains($0) && !$0.isStep }
        var i = first
        while i < chart.events.count {
            let beat = chart.events[i].beat, move = chart.events[i].move
            let hold = chart.holds.last { $0.beat <= beat && beat < $0.end }
            let ended = chart.holds.last { beat >= $0.end && beat < $0.end + rest }?.kind
            // a csíkon tartott láb még nincs a helyén, azzal nem jöhet rögtön feladat
            let held = ended == .stripLeft ? -1 : ended == .stripRight ? 1 : 0
            func suitsHere(_ m: Move) -> Bool {
                hold.map { suits(m, $0.kind) } ?? !(ended != nil && (m.isDemanding || held != 0 && m.liftedFoot == held))
            }
            func follows(_ m: Move) -> Bool { i == 0 || !Chart.clash(chart.events[i - 1].move, m, gap: beat - chart.events[i - 1].beat) }
            if !suitsHere(move) || !follows(move) {
                let next = i + 1 < chart.events.count ? chart.events[i + 1] : nil
                let usable = moves.filter { suitsHere($0) && follows($0) }
                let free = usable.filter { m in next.map { !Chart.clash(m, $0.move, gap: $0.beat - beat) } ?? true }
                let pool = free.isEmpty ? usable : free
                // lábas helyére lehetőleg lábas, karos helyére karos jön
                let alike = pool.filter { $0.usesLegs == move.usesLegs }
                if pool.contains(move.mirrored), move.mirrored != move {
                    chart.events[i].move = move.mirrored
                } else if let new = (alike.isEmpty ? pool : alike).randomElement(using: &rng) {
                    chart.events[i].move = new
                } else if !suitsHere(move) {
                    chart.events.remove(at: i)
                    continue
                }
            }
            i += 1
        }
    }

    /// A nehéz mozdulatok egy része az akadályok miatt kiesik; ez a szabad részeken pótolja az ugrást és a lábmunkát.
    private static func enliven(_ chart: inout Chart, from first: Int, allowed: Set<Move>, warmUpEnd: Double?,
                                using rng: inout SplitMix64, section: (Double) -> MusicSection) {
        let jumps = Move.allCases.filter { allowed.contains($0) && $0.isJump }
        let stomps = Move.allCases.filter { allowed.contains($0) && $0.isStomp }
        let armMoves = Move.allCases.filter { allowed.contains($0) && hands.contains($0) }
        // ennyivel több kellett volna eddig, mint amennyi jött
        var missingJumps = 0.5, missingLegs = 0.5, missingArms = 0.0
        for i in chart.events.indices.dropFirst(first) {
            let beat = chart.events[i].beat, move = chart.events[i].move
            // akadály alatt és közvetlenül utána a `fit` dönt
            guard beat >= warmUpEnd ?? 0, !chart.holds.contains(where: { $0.beat <= beat && beat < $0.end + rest }) else { continue }
            let (jumpShare, legShare) = switch section(beat) {
            case .calm: (0.06, 0.55)
            case .groove: (0.17, 0.72)
            case .intense: (0.3, 0.72)
            }
            func follows(_ m: Move) -> Bool {
                (i == 0 || !Chart.clash(chart.events[i - 1].move, m, gap: beat - chart.events[i - 1].beat))
                    && (i + 1 == chart.events.count || !Chart.clash(m, chart.events[i + 1].move, gap: chart.events[i + 1].beat - beat))
            }
            missingJumps += jumpShare
            missingLegs += legShare
            missingArms += 0.25
            var new = move
            if missingJumps >= 1, !move.isJump, !move.usesArms || missingArms < 1 {
                let fitting = jumps.filter(follows), withArms = fitting.filter(\.usesArms)
                new = (missingArms >= 1 && !withArms.isEmpty ? withArms : fitting).randomElement(using: &rng) ?? move
            }
            if new == move, missingLegs >= 1, !move.usesLegs, missingArms < 1 {
                new = stomps.filter(follows).randomElement(using: &rng) ?? move
            } else if new == move, missingArms >= 2, move.isStomp, missingLegs < 1 {
                new = armMoves.filter(follows).randomElement(using: &rng) ?? move
            }
            chart.events[i].move = new
            if new.isJump { missingJumps -= 1 }
            if new.usesLegs { missingLegs -= 1 }
            if new.usesArms { missingArms -= 1 }
        }
    }
}
