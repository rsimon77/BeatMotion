/// A pálya eseményei időponttal és eredménnyel, a kirajzoláshoz.
public struct EventTrack: Sendable {
    public enum Outcome: Equatable, Sendable { case upcoming, judged(Grade), skipped }
    public struct Item: Equatable, Sendable {
        public var id: Int
        public var beat: Double
        public var move: Move
        public var time: Double
        public var isFunny = false
        public var outcome = Outcome.upcoming
    }

    public private(set) var items: [Item] = []
    /// Minden változásnál nő; így elég ritkán újraépíteni a jelenetet.
    public private(set) var revision = 0
    private var next = 0

    public init() {}

    public init(chart: Chart, grid: BeatGrid, revision: Int = 0) {
        items = chart.events.enumerated().map {
            Item(id: $0.offset, beat: $0.element.beat, move: $0.element.move, time: grid.time(atBeat: $0.element.beat),
                 isFunny: $0.element.isFunny)
        }
        self.revision = revision + 1
    }

    public var nextMove: Move? { next < items.count ? items[next].move : nil }

    /// A `Judge` sorban halad, ezért az eredmények is sorban érkeznek.
    public mutating func mark(_ event: ChartEvent, _ outcome: Outcome) {
        guard let i = items[next...].firstIndex(where: { $0.beat == event.beat }) else { return }
        items[i].outcome = outcome
        next = i + 1
        revision += 1
    }

    /// Az első `kept` esemény marad, utána az új pálya következik.
    mutating func replace(after kept: Int, with chart: Chart, grid: BeatGrid) {
        let fresh = EventTrack(chart: chart, grid: grid)
        items = Array(items[..<kept]) + fresh.items[kept...]
        retime(grid)
    }

    public mutating func retime(_ grid: BeatGrid) {
        for i in items.indices { items[i].time = grid.time(atBeat: items[i].beat) }
        revision += 1
    }
}
