import BeatCore
import Foundation

/// Kamerapróba egy játékossal: vezetett hullámvonal mindkét kézzel, hat pedál, végül nyugodt állás.
/// Azt méri, hogy a törlés a kéz alatt történik-e. Az óra csak addig jár, amíg a játékos látszik.
public struct FoamTrial {
    public enum Step: Equatable, Sendable {
        /// Felkészülés: a feladat már látszik, de még semmi sem számít.
        case ready(Limb)
        case follow(Limb, guide: SIMD2<Double>)
        /// - side: −1 a bal, 1 a jobb oldali pedál.
        case pedal(index: Int, side: Double)
        case still(remaining: Double)
        case done
    }

    private enum Part: Sendable { case wipe(Limb), pedals, still }

    public static let pedalCount = 6
    public static let readyTime = 1.5, wipeTime = 9.0, pedalTime = 2.0, stillTime = 10.0
    public static let sponge = 0.30
    /// A vezetett vonal körül ilyen széles sáv tisztulását mérjük.
    private static let band = 0.10
    /// Akadozó kameránál se ugorjon ennél többet az óra.
    private static let maxStep = 0.25
    private static let parts: [Part] = [.wipe(.leftHand), .wipe(.rightHand), .pedals, .still]

    /// A mostani rész üvege; minden rész tiszta lappal indul.
    public private(set) var glass = Self.newGlass()
    public private(set) var tools: ToolTracker
    /// Ennyi ideje nem látszik a játékos.
    public private(set) var unseen = 0.0
    /// Az eddig lenyomott pedálok.
    public private(set) var pedals = 0
    public private(set) var result: FoamTrialResult?

    private var part = 0
    /// A mostani rész, illetve pedál látható ideje; a felkészülés alatt negatív.
    private var elapsed = -Self.readyTime
    private var pedalIndex = 0
    private var switches = [Pedal(home: 0, side: -1), Pedal(home: 0, side: 1)]
    private var offsets: [Double] = [], coverages: [Double] = []
    private var seenAt: Double?, lostSince: Double?

    public init(stage: StageMap) { tools = ToolTracker(stage: stage) }

    private static func newGlass() -> Glass { Glass(origin: [-1.1, 0.3], size: [2.2, 1.9], seed: 1) }

    public var step: Step {
        guard result == nil else { return .done }
        switch Self.parts[part] {
        case .wipe(let limb): return elapsed < 0 ? .ready(limb) : .follow(limb, guide: Self.guide(limb, at: wipeShare))
        case .pedals: return elapsed < 0 ? .ready(.leftFoot) : .pedal(index: pedalIndex, side: Self.side(pedalIndex))
        // Felkészülés közben engedi le a kezét.
        case .still: return .still(remaining: min(Self.stillTime, Self.stillTime - elapsed))
        }
    }

    /// A vezetett vonal megtett része, 0…1.
    public var wipeShare: Double { min(1, max(0, elapsed / Self.wipeTime)) }

    private static func side(_ pedal: Int) -> Double { pedal % 2 == 0 ? -1 : 1 }

    // MARK: A vezetett vonal

    /// A vonal pontja; `share` 0…1, egyenletes sebességgel. A két kéz vonala egymás tükörképe.
    public static func guide(_ limb: Limb, at share: Double) -> SIMD2<Double> {
        let place = min(1, max(0, share)) * Double(line.count - 1), i = min(line.count - 2, Int(place))
        let p = line[i] + (line[i + 1] - line[i]) * (place - Double(i))
        return limb == .leftHand || limb == .leftFoot ? [-p.x, p.y] : p
    }

    /// Hullám a jobb kéznek: a saját oldalától kicsit a túlsóra, majd vissza, lágy fordulókkal, egyenlő hosszú szakaszokra osztva.
    private static let line: [SIMD2<Double>] = {
        let raw = (0...2000).map { i -> SIMD2<Double> in
            let turn = 2 * .pi * Double(i) / 2000
            // Az eltolás miatt a túlsó végen is ívben fordul, nem áll meg.
            return [0.125 + 0.425 * cos(turn), 1.3 + 0.35 * sin(2.5 * turn + .pi / 2)]
        }
        var lengths = [0.0]
        for (a, b) in zip(raw, raw.dropFirst()) { lengths.append(lengths[lengths.count - 1] + length(b - a)) }
        let count = 400
        var points: [SIMD2<Double>] = [], i = 0
        for k in 0...count {
            let at = lengths[lengths.count - 1] * Double(k) / Double(count)
            while i < raw.count - 2, lengths[i + 1] < at { i += 1 }
            points.append(raw[i] + (raw[i + 1] - raw[i]) * ((at - lengths[i]) / (lengths[i + 1] - lengths[i])))
        }
        return points
    }()

    // MARK: Mérés

    /// A `poses` első eleme a próbázó játékos; `nil`, ha a kamera most nem látja.
    public mutating func add(_ poses: [BodyPose?], time now: Double) {
        guard result == nil else { return }
        let pose = poses.first.flatMap { $0 }
        let moves = tools.add([pose], time: now)
        guard pose != nil else {
            seenAt = nil
            let since = lostSince ?? now
            lostSince = since
            unseen = now - since
            return
        }
        lostSince = nil
        unseen = 0
        elapsed += seenAt.map { min(Self.maxStep, max(0, now - $0)) } ?? 0
        seenAt = now

        switch Self.parts[part] {
        case .wipe(let limb): wipe(limb, moves)
        case .pedals: step(on: moves)
        case .still: rest(moves)
        }
    }

    private mutating func wipe(_ limb: Limb, _ moves: [ToolMove]) {
        guard elapsed >= 0 else { return }
        rub(moves.filter { $0.limb == limb })
        if let hand = tools.tool(limb, of: 0) {
            offsets.append(length(hand.blade.center - Self.guide(limb, at: elapsed / Self.wipeTime)))
        }
        guard elapsed >= Self.wipeTime - 1e-9 else { return }
        coverages.append(coverage(of: limb))
        next()
    }

    private mutating func step(on moves: [ToolMove]) {
        let feet = moves.filter(\.limb.isFoot).map(\.to.center), side = Self.side(pedalIndex)
        // Mindkettőt figyeljük, hogy a lelépés is látsszon.
        let pressed = switches.indices.filter { switches[$0].press(feet) }
        guard elapsed >= 0 else { return }
        let isHit = pressed.contains(side < 0 ? 0 : 1)
        if isHit { pedals += 1 }
        guard isHit || elapsed >= Self.pedalTime - 1e-9 else { return }
        elapsed = 0
        pedalIndex += 1
        if pedalIndex == Self.pedalCount { next() }
    }

    private mutating func rest(_ moves: [ToolMove]) {
        guard elapsed >= 0 else { return }
        rub(moves.filter { !$0.limb.isFoot })
        guard elapsed >= Self.stillTime - 1e-9 else { return }
        let sorted = offsets.sorted()
        result = FoamTrialResult(offset: sorted.isEmpty ? nil : sorted[sorted.count / 2],
                                 coverage: coverages.reduce(0, +) / Double(coverages.count), pedals: pedals,
                                 idleArea: glass.foamedShare * glass.size.x * glass.size.y, latency: nil)
    }

    private mutating func rub(_ moves: [ToolMove]) {
        for move in moves where move.isTouching { glass.rub(from: move.from.center, to: move.to.center, width: Self.sponge) }
    }

    private mutating func next() {
        part += 1
        elapsed = -Self.readyTime
        glass = Self.newGlass()
    }

    /// A vonal menti sáv megtisztult része.
    private func coverage(of limb: Limb) -> Double {
        var clean = 0, count = 0
        for i in 0..<400 {
            let a = Self.guide(limb, at: Double(i) / 400), b = Self.guide(limb, at: Double(i + 1) / 400)
            let along = (b - a) / length(b - a), across: SIMD2<Double> = [-along.y, along.x]
            for offset in [-Self.band / 2, 0, Self.band / 2] {
                count += 1
                if let cell = glass[a + across * offset], Glass.isLoose(cell) { clean += 1 }
            }
        }
        return Double(clean) / Double(count)
    }
}

/// A próba eredménye: csak számok.
public struct FoamTrialResult: Codable, Equatable, Sendable {
    /// A kéz távolsága a vezetőponttól, középérték méterben; `nil`, ha a kéz végig nem látszott.
    public var offset: Double?
    /// A vezetett sáv megtisztult része, 0…1.
    public var coverage: Double
    public var pedals: Int
    /// Állás közben véletlenül megtörölt felület, m².
    public var idleArea: Double
    /// A kamera képétől a kirajzolásig eltelt idő középértéke; a megjelenítés tölti ki.
    public var latency: Double?

    public init(offset: Double?, coverage: Double, pedals: Int, idleArea: Double, latency: Double?) {
        self.offset = offset
        self.coverage = coverage
        self.pedals = pedals
        self.idleArea = idleArea
        self.latency = latency
    }

    public var isOffsetGood: Bool { offset.map { $0 <= 0.12 } ?? false }
    public var isCoverageGood: Bool { coverage >= 0.85 }
    public var arePedalsGood: Bool { pedals >= 5 }
    public var isIdleGood: Bool { idleArea <= 0.10 }
    public var isLatencyGood: Bool { latency.map { $0 <= 0.12 } ?? false }
    public var isGood: Bool { isOffsetGood && isCoverageGood && arePedalsGood && isIdleGood && isLatencyGood }
}

/// A próbák naplója. Kép, név és testhelyzet nem kerül bele.
public enum FoamTrialLog {
    private struct Entry: Codable {
        var date: Date
        var result: FoamTrialResult
    }

    public static let defaultFile = URL.applicationSupportDirectory.appending(path: "Habparade/proba.json")

    /// Olvashatatlan naplót nem ír felül, hanem hibát dob.
    public static func append(_ result: FoamTrialResult, to file: URL) throws {
        var entries: [Entry] = []
        if FileManager.default.fileExists(atPath: file.path(percentEncoded: false)) {
            entries = try JSONDecoder().decode([Entry].self, from: Data(contentsOf: file))
        }
        entries.append(Entry(date: .now, result: result))
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try JSONEncoder().encode(entries).write(to: file, options: .atomic)
    }
}
