import Foundation

/// Kamerapróba a tánchoz: 12 kért kézmozdulat, majd 20 mp szabad mozgás. Ugyanazokon a képeken fut a régi
/// (`MoveDetector.update`) és az új (`MoveDetector.follow`) felismerés.
/// Az órája csak addig jár, amíg a játékos látszik.
public struct DanceTrial: Sendable {
    public struct Request: Equatable, Sendable {
        /// Hányadik kérés, 0-tól.
        public let index: Int
        public let move: Move
    }

    public struct Free: Equatable, Sendable {
        /// Rövid szünet a szabad rész előtt: az utolsó mozdulat visszahúzása még nem téves találat.
        public var isSettling: Bool
        /// A szabad mozgásból, illetve a szünetből ennyi van hátra.
        public var remaining: Double
    }

    public enum Step: Equatable, Sendable {
        /// A mozdulat bejelentése: még nem számít.
        case ready(Request)
        /// „Most!”
        case request(Request)
        case free(Free), done
    }

    public static let moves: [Move] = [
        .leftHandUp, .rightHandUp, .punchLeft, .punchRight, .bothHandsUp, .armsOut,
        .clap, .clapUp, .fistsLeft, .fistsRight, .punchLeft, .punchRight,
    ]
    public static let readyTime = 1.5, requestTime = 2.5, settleTime = 1.5, freeTime = 20.0
    /// Ennyi szünet után számít új téves találatnak.
    private static let episodeGap = 0.25

    /// Ennyi ideje nem látszik a játékos.
    public private(set) var unseen = 0.0
    public private(set) var result: DanceTrialResult?
    /// A mostani kérést az új felismerés már elfogadta.
    public private(set) var isFound = false

    private var old: MoveDetector, new: MoveDetector
    private var score = DanceTrialResult()
    private var index = 0
    /// A mostani kérésből, illetve a szabad részből eltelt, látható idő.
    private var elapsed = 0.0
    private var seenAt: Double?, lostSince: Double?
    private var oldDelay: Double?, newDelay: Double?
    private var lastOld = -Double.infinity, lastNew = -Double.infinity
    private var frames = 0, wrists = 0, trackedWrists = 0, poses = 0
    private var firstFrame: Double?

    public init(calibration: Calibration) {
        old = MoveDetector(calibration: calibration)
        new = MoveDetector(calibration: calibration)
    }

    public var step: Step {
        if result != nil { return .done }
        if index < Self.moves.count {
            let request = Request(index: index, move: Self.moves[index])
            return elapsed < Self.readyTime - 1e-9 ? .ready(request) : .request(request)
        }
        return elapsed < Self.settleTime
            ? .free(Free(isSettling: true, remaining: Self.settleTime - elapsed))
            : .free(Free(isSettling: false, remaining: Self.settleTime + Self.freeTime - elapsed))
    }

    /// Minden kameraképnél; `pose` `nil`, ha a kamera most nem látja a játékost.
    public mutating func add(_ pose: BodyPose?, time: Double) {
        guard result == nil else { return }
        frames += 1
        if firstFrame == nil { firstFrame = time }
        guard let pose, pose[.neck] != nil else {
            seenAt = nil
            let since = lostSince ?? time
            lostSince = since
            unseen = time - since
            return
        }
        lostSince = nil
        unseen = 0
        // Akadozó kameránál se ugorjon az óra.
        elapsed += seenAt.map { min(0.25, max(0, time - $0)) } ?? 0
        seenAt = time

        let before = old.update(pose), after = new.follow(pose)
        poses += 1
        wrists += [Joint.leftWrist, .rightWrist].count { pose[$0] != nil }
        trackedWrists += [Joint.leftWrist, .rightWrist].count { after.pose[$0] != nil }

        if index < Self.moves.count {
            ask(Self.moves[index], before, after.active)
        } else {
            let counts = elapsed > Self.settleTime
            if !before.isDisjoint(with: HandReach.handMoves) {
                if counts, time - lastOld > Self.episodeGap { score.oldFalseHits += 1 }
                lastOld = time
            }
            if !after.active.isDisjoint(with: HandReach.handMoves) {
                if counts, time - lastNew > Self.episodeGap { score.newFalseHits += 1 }
                lastNew = time
            }
            if elapsed >= Self.settleTime + Self.freeTime - 1e-9 { finish(time) }
        }
    }

    private mutating func ask(_ move: Move, _ before: Set<Move>, _ after: Set<Move>) {
        guard elapsed >= Self.readyTime - 1e-9 else { return }
        let delay = max(0, elapsed - Self.readyTime)
        if oldDelay == nil, before.contains(move) { oldDelay = delay }
        if newDelay == nil, after.contains(move) { newDelay = delay }
        isFound = newDelay != nil
        guard elapsed >= Self.readyTime + Self.requestTime - 1e-9 else { return }
        score.requests.append(.init(move: move, oldDelay: oldDelay, newDelay: newDelay))
        (oldDelay, newDelay, isFound) = (nil, nil, false)
        index += 1
        elapsed = 0
    }

    private mutating func finish(_ time: Double) {
        let span = time - (firstFrame ?? time)
        score.wristShare = poses > 0 ? Double(wrists) / Double(2 * poses) : 0
        score.trackedWristShare = poses > 0 ? Double(trackedWrists) / Double(2 * poses) : 0
        score.frameRate = span > 0 ? Double(frames - 1) / span : 0
        result = score
    }
}

/// A próba eredménye: csak számok.
public struct DanceTrialResult: Codable, Equatable, Sendable {
    public struct Request: Codable, Equatable, Sendable {
        public var move: Move
        /// A „most!” után ennyivel ismerte fel (mp); `nil`, ha nem.
        public var oldDelay: Double?, newDelay: Double?

        public init(move: Move, oldDelay: Double?, newDelay: Double?) {
            self.move = move
            self.oldDelay = oldDelay
            self.newDelay = newDelay
        }
    }

    /// Ennyi a felismerés elvárt aránya, és ennyi téves találat fér bele.
    public static let goodShare = 0.9, allowedFalseHits = 1

    public var requests: [Request] = []
    public var oldFalseHits = 0, newFalseHits = 0
    /// A látott csuklók aránya a kamerától, illetve a követés pótlásával.
    public var wristShare = 0.0, trackedWristShare = 0.0
    /// Kamerakép másodpercenként.
    public var frameRate = 0.0

    public init() {}

    public var oldFound: Int { requests.count { $0.oldDelay != nil } }
    public var newFound: Int { requests.count { $0.newDelay != nil } }
    public var share: Double { requests.isEmpty ? 0 : Double(newFound) / Double(requests.count) }
    public var oldDelay: Double? { Self.average(requests.compactMap(\.oldDelay)) }
    public var newDelay: Double? { Self.average(requests.compactMap(\.newDelay)) }
    public var isShareGood: Bool { share >= Self.goodShare - 1e-9 }
    public var areFalseHitsGood: Bool { newFalseHits <= Self.allowedFalseHits }
    public var isGood: Bool { isShareGood && areFalseHitsGood }

    public var summary: String {
        func percent(_ x: Double) -> String { "\(Int((x * 100).rounded()))%" }
        func seconds(_ x: Double?) -> String {
            x.map { $0.formatted(.number.precision(.fractionLength(2)).locale(Locale(identifier: "hu_HU"))) + " mp" } ?? "–"
        }
        return """
        \(isGood ? "A kézfelismerés megfelel." : "A kézfelismerés még nem elég jó.")
        Felismert mozdulat: \(newFound)/\(requests.count), a régi felismeréssel \(oldFound)/\(requests.count).
        Átlagos késés: \(seconds(newDelay)), régen \(seconds(oldDelay)).
        Téves találat szabad mozgás közben: \(newFalseHits), régen \(oldFalseHits).
        A csukló látszott: \(percent(wristShare)), pótlással \(percent(trackedWristShare)).
        Kamera: \(Int(frameRate.rounded())) kép/mp.
        """
    }

    public static let defaultFile = URL.applicationSupportDirectory.appending(path: "BeatMotion/tancproba.json")

    private struct Entry: Codable {
        var date: Date
        var result: DanceTrialResult
    }

    /// Hozzáfűzi a naplóhoz; az olvashatatlan fájlt nem írja felül, hanem hibát ad.
    public func append(to file: URL) throws {
        var entries: [Entry] = []
        if FileManager.default.fileExists(atPath: file.path) {
            entries = try JSONDecoder().decode([Entry].self, from: Data(contentsOf: file))
        }
        entries.append(Entry(date: .now, result: self))
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try JSONEncoder().encode(entries).write(to: file, options: .atomic)
    }

    private static func average(_ x: [Double]) -> Double? { x.isEmpty ? nil : x.reduce(0, +) / Double(x.count) }
}
