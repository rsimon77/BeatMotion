/// 3-2-1, szüneteltethető. A jelenetidő -3-ról fut 0-ig, a zene kezdetéig.
public struct Countdown: Sendable {
    public static let length = 3.0
    private var start: Double
    private var pausedAt: Double?

    public init(start: Double) { self.start = start }

    public mutating func setPaused(_ paused: Bool, at host: Double) {
        if paused {
            pausedAt = pausedAt ?? host
        } else if let since = pausedAt {
            start += host - since
            pausedAt = nil
        }
    }

    public func sceneTime(at host: Double) -> Double { min(0, (pausedAt ?? host) - start - Self.length) }
    public func isOver(at host: Double) -> Bool { sceneTime(at: host) >= 0 }
    public func number(at host: Double) -> Int { max(1, min(3, Int((-sceneTime(at: host) - 1e-9).rounded(.up)))) }
}

/// A rajzolás ideje. Futó zenénél a gép egyenletes óráján halad, és a lejátszó zajosan jelentett idejéhez
/// csak észrevétlenül lassan igazodik, így a pálya nem döcög. Nagy eltérésnél (tekerés) ugrik.
public struct SceneTime: Sendable {
    public private(set) var value: Double
    private var lastHost: Double?
    public init(_ value: Double) { self.value = value }

    /// - Parameter isFlowing: szól a zene; enélkül (visszaszámlálás, szünet) `raw` pontos.
    public mutating func update(_ raw: Double?, host: Double, isFlowing: Bool) -> Double {
        let step = max(0, host - (lastHost ?? host))
        lastHost = max(host, lastHost ?? host)
        guard let raw else { return value }
        let error = raw - value - step
        if isFlowing, abs(error) < 0.3 {
            // legfeljebb 8%-kal gyorsabb vagy lassabb
            value += step + min(0.08 * step, max(-0.08 * step, error * step))
        } else if raw >= value || value - raw > 0.3 {
            value = raw
        }
        return value
    }
}

/// Egy kör zenéjét figyeli: elindult-e, áll-e, véget ért-e.
public struct MusicMonitor: Sendable {
    public enum State: Equatable, Sendable { case starting, running, waiting, finished }
    public private(set) var hasStarted = false
    private var lastRunning: Double
    private let patience = 0.5

    public init(start: Double) { lastRunning = start }

    /// Indítás vagy folytatás után újra türelmes.
    public mutating func restartPatience(at host: Double) { lastRunning = host }

    /// - Parameter duration: 0, ha még nem ismert.
    public mutating func update(host: Double, running: Bool, time: Double?, duration: Double, ended: Bool) -> State {
        if running { hasStarted = true; lastRunning = host }
        // Az elindulás előtti „vége” állapot az előző körből maradhatott.
        if hasStarted, ended || (duration > 0 && (time ?? 0) >= duration) { return .finished }
        if running { return .running }
        return host - lastRunning > patience ? .waiting : .starting
    }
}
