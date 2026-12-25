import Testing
@testable import BeatCore

/// 60 BPM: egy ütés egy mp.
private let slow = BeatGrid(bpm: 60, anchors: [0], confidence: 1)
private let wall = Hold(beat: 4, length: 4, kind: .wallLeft)

private func stance(_ offset: Double = 0, wide: Bool = false, low: Bool = false, left: Bool = false, right: Bool = false) -> Stance {
    Stance(offset: offset, isWide: wide, isLow: low, leftFootOut: left, rightFootOut: right)
}

/// 100 kép másodpercenként 10 mp-ig; minden ítéletet visszaad.
private func run(_ holds: [Hold], _ at: (Double) -> Stance?) -> [HoldJudgement] {
    var judge = HoldJudge(holds: holds)
    return (0...1000).flatMap { judge.observe(time: Double($0) / 100, stance: at(Double($0) / 100), grid: slow) }
}

@Suite struct HoldJudgeTests {
    @Test func aTurelmiIdoNemSzamit() {
        let r = run([wall]) { $0 < 4.35 ? stance(-1) : stance(0.5) }
        #expect(r.map(\.grade) == [.perfect] && r[0].hold == wall)
    }

    /// A türelmi idő utáni 3,65 mp-ből ekkora rész jó.
    @Test(arguments: [(0.95, Grade.perfect), (0.86, .perfect), (0.83, .great), (0.66, .great), (0.63, .good), (0.46, .good),
                      (0.43, .ok), (0.26, .ok), (0.23, .miss), (0, .miss)])
    func azAranySzerintJarAFokozat(share: Double, grade: Grade) {
        let r = run([wall]) { $0 < 4.35 + 3.65 * share ? stance(0.5) : stance() }
        #expect(r.map(\.grade) == [grade], "\(share)")
    }

    @Test func mindenFajtanakMegVanAJoHelye() {
        let cases: [(HoldKind, good: Stance, bad: Stance)] = [
            (.wallLeft, stance(0.36), stance(0.3)), (.wallRight, stance(-0.36), stance(-0.3)), (.wallBoth, stance(0.24), stance(0.3)),
            (.block, stance(wide: true), stance(low: true)), (.beam, stance(low: true), stance(wide: true)),
            (.stripLeft, stance(left: true), stance(right: true)), (.stripRight, stance(right: true), stance(left: true)),
        ]
        for (kind, good, bad) in cases {
            let hold = Hold(beat: 4, length: 4, kind: kind)
            #expect(run([hold]) { _ in good }.map(\.grade) == [.perfect], "\(kind)")
            #expect(run([hold]) { _ in bad }.map(\.grade) == [.miss], "\(kind)")
        }
    }

    @Test func kiesesnelKimaradNemHiba() {
        #expect(run([wall]) { _ in nil }.map(\.grade) == [nil])
        // az idő 65%-ában nem látszik: kimarad
        #expect(run([wall]) { $0 < 4.35 + 3.65 * 0.35 ? stance() : nil }.map(\.grade) == [nil])
        // a látott rész számít: a kiesés nem rontja az arányt
        #expect(run([wall]) { $0 < 4.35 + 3.65 * 0.45 ? stance(0.5) : nil }.map(\.grade) == [.perfect])
        // nem jön kép a kiesés alatt: az is kiesés
        var judge = HoldJudge(holds: [wall])
        #expect(judge.observe(time: 3, stance: stance(0.5), grid: slow).isEmpty)
        #expect(judge.observe(time: 9, stance: stance(0.5), grid: slow).map(\.grade) == [nil])
        // ha a láb nem látszik, a lábas feladat marad ki
        let block = Hold(beat: 4, length: 4, kind: .block)
        #expect(run([block]) { _ in Stance(offset: 0, isWide: nil, isLow: nil, leftFootOut: nil, rightFootOut: nil) }.map(\.grade) == [nil])
    }

    @Test func akadalyonkentEgyItelet() {
        let holds = [wall, Hold(beat: 9, length: 1, kind: .wallRight)]
        #expect(run(holds) { $0 < 8.5 ? stance(0.5) : stance(-0.5) }.map(\.grade) == [.perfect, .perfect])
    }

    @Test func aPontEsASorozatABiroSzabalyaiSzerintJar() {
        var judge = Judge(events: [], difficulty: .normal)
        for _ in 0..<9 { _ = judge.add(hold: .perfect) }
        #expect(judge.add(hold: .great) == 900 && judge.combo == 10 && judge.score == 9900 && judge.counts[.great] == 1)
        #expect(judge.add(hold: .miss) == 0 && judge.combo == 0 && judge.bestCombo == 10)
    }

    // MARK: - Testtartás a kameraképből

    private func calibration(_ scale: Double) -> Calibration {
        Calibration(poses: (0..<30).map { standing(time: Double($0) / 30, scale: scale) })!
    }
    /// A törzs hossza az álló alaknál 0,22.
    private func pose(_ offset: Double, time: Double, scale: Double = 1) -> BodyPose {
        standing(x: 0.9 + offset * 0.22 * scale, time: time, scale: scale)
    }

    @Test func aFalAlattNemVandorolAKozep() {
        var frozen = StanceTracker(calibration: calibration(1)), following = frozen
        var a = 0.0, b = 0.0
        for i in 0..<600 {
            let t = Double(i) / 30, p = pose(i < 30 ? 0 : 0.5, time: t)
            a = frozen.stance(of: p, isFrozen: i >= 30)!.offset
            b = following.stance(of: p, isFrozen: false)!.offset
        }
        #expect(abs(a - 0.5) < 0.01, "\(a)")
        #expect(abs(b) < 0.01, "\(b)")
        let judge = HoldJudge(holds: [wall])
        #expect(!judge.isHomeFrozen(at: 2.9, grid: slow) && judge.isHomeFrozen(at: 3.1, grid: slow))
        #expect(judge.isHomeFrozen(at: 7.9, grid: slow))
    }

    @Test func falUtanMegvarjaAKintMaradtJatekost() {
        var tracker = StanceTracker(calibration: calibration(1))
        var last = 0.0
        for i in 0..<30 { _ = tracker.stance(of: pose(0, time: Double(i) / 30), isFrozen: false) }
        for i in 30..<120 { _ = tracker.stance(of: pose(0.6, time: Double(i) / 30), isFrozen: true) }
        for i in 120..<270 { _ = tracker.stance(of: pose(0.6, time: Double(i) / 30), isFrozen: false) }
        last = tracker.stance(of: pose(0, time: 9), isFrozen: true)!.offset
        #expect(abs(last) < 0.05, "\(last)")
    }

    @Test func aKozepNegyMasodpercAlattKovet() {
        var tracker = StanceTracker(calibration: calibration(1))
        _ = tracker.stance(of: pose(0, time: 0), isFrozen: false)
        var last = 0.0
        for i in 1...120 { last = tracker.stance(of: pose(1, time: Double(i) / 30), isFrozen: false)!.offset }
        #expect(abs(last - 0.37) < 0.02, "\(last)")
    }

    @Test(arguments: [0.6, 1.0, 1.4]) func kisEsNagyGyerekreUgyanaz(scale: Double) {
        var tracker = StanceTracker(calibration: calibration(scale))
        func read(_ offset: Double, _ change: (inout [Joint: SIMD2<Double>]) -> Void = { _ in }) -> Stance {
            tracker.stance(of: standing(x: 0.9 + offset * 0.22 * scale, time: 1, scale: scale, change), isFrozen: true)!
        }
        let still = read(0)
        #expect(still.offset == 0 && still.isWide == false && still.isLow == false
                && still.leftFootOut == false && still.rightFootOut == false)
        #expect(abs(read(0.4).offset - 0.4) < 1e-6 && abs(read(-0.4).offset + 0.4) < 1e-6)
        #expect(read(0) { $0[.leftAnkle] = [-0.17, 0.05]; $0[.rightAnkle] = [0.17, 0.05] }.isWide == true)
        #expect(read(0) { p in for j in p.keys where j != .leftAnkle && j != .rightAnkle { p[j]!.y -= 0.1 } }.isLow == true)
        #expect(read(0) { $0[.leftAnkle]!.x -= 0.09 }.leftFootOut == true)
        #expect(read(0) { $0[.rightAnkle]!.x += 0.09 }.rightFootOut == true)
        let hidden = read(0) { $0[.leftAnkle] = nil; $0[.rightAnkle] = nil }
        #expect(hidden.isWide == nil && hidden.isLow == nil && hidden.leftFootOut == nil)
    }

    /// Fal mellett, félreállva is felismerhető a tappantás.
    @Test func felreallvaIsJoATappantas() {
        var detector = MoveDetector(calibration: calibration(1))
        for i in 0..<30 { _ = detector.update(pose(0, time: Double(i) / 30)) }
        for i in 30..<90 { _ = detector.update(pose(0.8, time: Double(i) / 30)) }
        let moves = detector.update(standing(x: 0.9 + 0.8 * 0.22, time: 3) { $0[.leftAnkle]!.y += 0.06 })
        #expect(moves == [.stompLeft])
    }
}

@Suite struct HoldRoundTests {
    let grid = BeatGrid(bpm: 128, anchors: [0.4], confidence: 1)

    func round(_ d: Difficulty = .normal, sections: [SectionSpan] = []) -> PlayerRound {
        var round = PlayerRound(difficulty: d)
        for i in 0...60 { round.see(standing(time: Double(i) / 30), time: Double(i) / 30) }
        round.newChart(grid: grid, duration: 180, seed: 11, jumping: true, sections: sections)
        return round
    }

    /// A kért helyen álló játékos.
    func pose(for kind: HoldKind?, time: Double) -> BodyPose {
        let x = kind == .wallLeft ? 0.9 + 0.12 : kind == .wallRight ? 0.9 - 0.12 : 0.9
        return standing(x: x, time: time) { p in
            switch kind {
            case .block: p[.leftAnkle] = [-0.17, 0.05]; p[.rightAnkle] = [0.17, 0.05]
            case .beam: for j in p.keys where j != .leftAnkle && j != .rightAnkle { p[j]!.y -= 0.1 }
            case .stripLeft: p[.leftAnkle]!.x -= 0.1
            case .stripRight: p[.rightAnkle]!.x += 0.1
            default: break
            }
        }
    }

    @Test(arguments: Difficulty.allCases) func aJoHelyenAlloMindentMegkap(d: Difficulty) {
        var r = round(d)
        let holds = r.holds
        #expect(holds.count > 10 && holds.allSatisfy { $0.outcome == .upcoming && !$0.isGood })
        var lit: Set<Int> = [], revision = r.holdRevision
        for i in 0..<(180 * 30) {
            let t = Double(i) / 30
            let now = holds.first { t >= $0.start - 0.2 && t < $0.end }
            _ = r.play(pose: pose(for: now?.hold.kind, time: t), songTime: t, grid: grid)
            for h in r.holds where h.isGood { lit.insert(h.id) }
        }
        #expect(r.holds.allSatisfy { $0.outcome == .judged(.perfect) && !$0.isGood }, "\(r.holds.filter { $0.outcome != .judged(.perfect) })")
        #expect(lit.count == holds.count && r.holdRevision > revision)
        #expect(r.lastHoldJudgement?.grade == .perfect && r.lastHoldJudgement!.points >= 1000)
        revision = r.holdRevision
        #expect(r.judge.counts.values.reduce(0, +) + r.judge.skipped == r.track.items.count + holds.count)
    }

    /// Gyors zenénél nyolc ütés rövidebb, mint ameddig a fal látszik.
    @Test func gyorsZenenelSemTunikElALathatoAkadaly() {
        let fast = BeatGrid(bpm: 190, anchors: [0.4], confidence: 1)
        for step in 0..<30 {
            var r = PlayerRound(difficulty: .easy)
            r.newChart(grid: fast, duration: 180, seed: 11, jumping: true)
            let now = 20 + Double(step), edge = now + Road.longestPreview
            let before = r.holds.map(\.hold).filter { fast.time(atBeat: $0.beat) < edge }
            r.follow(.intense, now: now, grid: fast, duration: 180, seed: 11, jumping: true)
            #expect(r.holds.map(\.hold).filter { fast.time(atBeat: $0.beat) < edge } == before, "\(now)")
        }
    }

    @Test func kepNelkulMindKimarad() {
        var r = round()
        for i in 0..<(180 * 30) { _ = r.play(pose: nil, songTime: Double(i) / 30, grid: grid) }
        #expect(r.holds.allSatisfy { $0.outcome == .skipped } && r.judge.counts.isEmpty && r.judge.combo == 0)
    }

    @Test func azElsoKetAlkalommalVanFelirat() {
        var r = round()
        r.follow(.intense, now: 40, grid: grid, duration: 180, seed: 11, jumping: true)
        var seen: [HoldKind: Int] = [:]
        for h in r.holds {
            seen[h.hold.kind, default: 0] += 1
            #expect(h.isLabelled == (seen[h.hold.kind]! <= 2), "\(h)")
        }
        #expect(seen.values.contains { $0 > 2 })
        #expect(r.holds.map(\.id) == Array(r.holds.indices))
    }

    @Test(arguments: Difficulty.allCases) func amiLatszikEsFutAzNemValtozik(d: Difficulty) {
        var r = round(d)
        let kit = Accents(low: [1, 0, 0, 0, 1, 0, 0, 0], high: [0, 0, 1, 0, 0, 0, 1, 0])
        let start = r.holds[3].start + 0.5
        for i in 0..<Int(start * 30) { _ = r.play(pose: pose(for: nil, time: Double(i) / 30), songTime: Double(i) / 30, grid: grid) }
        let edge = grid.time(atBeat: grid.beat(at: start) + Road.previewBeats)
        func visible() -> [HoldTrackItem] { r.holds.filter { $0.start < edge } }
        let before = visible(), revision = r.holdRevision
        r.follow(.intense, now: start, grid: grid, duration: 180, seed: 11, jumping: true)
        r.follow(accents: kit, now: start, grid: grid, duration: 180, seed: 11, jumping: true)
        r.levelUp(to: .normal, now: start, grid: grid, duration: 180, seed: 11, jumping: true)
        r.continueChart(grid: grid, from: edge, duration: 180, seed: 11, jumping: true)
        #expect(visible() == before && r.holdRevision > revision)
        for (a, b) in zip(r.holds, r.holds.dropFirst()) { #expect(b.hold.beat - a.hold.end >= 1) }
        let later = BeatGrid(bpm: 128, anchors: [0.5], confidence: 1)
        r.retime(later)
        #expect(r.holds.allSatisfy { $0.start == later.time(atBeat: $0.hold.beat) && $0.end == later.time(atBeat: $0.hold.end) })
    }

    @Test func azElorIsmertReszeketNemIrjaFelulAzEloFigyeles() {
        let sections = [SectionSpan(start: 0, section: .calm), SectionSpan(start: 90, section: .intense)]
        var r = round(sections: sections)
        let items = r.track.items, holds = r.holds
        r.follow(.groove, now: 30, grid: grid, duration: 180, seed: 11, jumping: true)
        r.follow(.calm, now: 120, grid: grid, duration: 180, seed: 11, jumping: true)
        #expect(r.track.items == items && r.holds == holds)
        #expect(r.holds != round().holds)
        r.newChart(grid: grid, duration: 180, seed: 11, jumping: true)
        r.follow(.calm, now: 30, grid: grid, duration: 180, seed: 11, jumping: true)
        #expect(r.track.items != items)
    }
}
