import Foundation

/// A lejátszó ritkán és zajosan jelentett pozíciójából folyamatos zenei idő.
/// Pufferelésnél, szünetnél és reklámnál megáll.
public struct SongClock: Sendable {
    public private(set) var isRunning = false
    private var samples: [(host: Double, song: Double)] = []
    private var frozen: Double?
    private var offset = 0.0
    private let stallWindow = 0.6

    public init() {}

    /// Zenei idő mínusz gépidő; csak futó óránál.
    public var hostOffset: Double? { isRunning ? offset : nil }

    public mutating func add(host: Double, song: Double, playing: Bool) {
        guard playing else { return stop(at: song) }
        if let last = samples.last, abs((song - host) - (last.song - last.host)) > 0.35 { samples = [] }
        samples.append((host, song))
        samples.removeAll { $0.host < host - 2 }
        if let old = samples.last(where: { $0.host <= host - stallWindow }), song - old.song < 0.3 * (host - old.host) {
            samples = [(host, song)]
            isRunning = false
            frozen = song
            return
        }
        if !isRunning, frozen != nil, let first = samples.first, song - first.song < 0.1 { return }
        let recent = samples.map { $0.song - $0.host }.sorted()
        offset = recent[recent.count / 2]
        isRunning = true
        frozen = nil
    }

    public func time(atHost host: Double) -> Double? { isRunning ? host + offset : frozen }

    private mutating func stop(at song: Double) {
        samples = []
        isRunning = false
        frozen = song
    }
}
