import BeatCore
import Foundation

/// A zenetérképek: zenénként egy JSON fájl. A zenetárhoz nem nyúl.
struct SongMapStore: Sendable {
    let folder: URL

    init(folder: URL = URL.applicationSupportDirectory.appending(path: "BeatMotion/terkepek")) {
        self.folder = folder
    }

    private func file(_ id: UUID) -> URL { folder.appending(path: "\(id.uuidString).json") }

    /// `nil`, ha a zene nincs előkészítve. A sérült vagy ismeretlen változatú fájlt félreteszi.
    func load(_ id: UUID) -> SongMap? {
        let file = file(id)
        guard let data = try? Data(contentsOf: file) else { return nil }
        if let map = try? JSONDecoder().decode(SongMap.self, from: data), map.version == SongMap.currentVersion,
           map.grid.bpm > 0, !map.grid.anchors.isEmpty {
            return map
        }
        try? FileManager.default.moveItem(at: file, to: file.appendingPathExtension("serult-\(UUID().uuidString)"))
        return nil
    }

    @discardableResult
    func store(_ map: SongMap, for id: UUID) -> Bool {
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try JSONEncoder().encode(map).write(to: file(id), options: .atomic)
            return true
        } catch {
            NSLog("BeatMotion: a zenetérkép mentése nem sikerült: \(error)")
            return false
        }
    }

    /// A meglévő térképhez fűzi az újat (a meglévő részek maradnak), és elmenti.
    @discardableResult
    func add(_ map: SongMap, for id: UUID) -> SongMap {
        var result = load(id) ?? map
        result.merge(map)
        store(result, for: id)
        return result
    }

    /// A videó mintáit a meglévő térképhez teszi; térkép nélkül nincs mihez.
    func add(look: SongLook?, for id: UUID) {
        guard let look, var map = load(id) else { return }
        map.look = SongLook.merged(map.look, look)
        store(map, for: id)
    }

    /// A játékos által javított ritmus az előkészített zenénél is érvényes.
    func replaceGrid(_ grid: BeatGrid, for id: UUID) {
        guard var map = load(id) else { return }
        map.grid = grid
        store(map, for: id)
    }

    func remove(_ id: UUID) { try? FileManager.default.removeItem(at: file(id)) }
}
