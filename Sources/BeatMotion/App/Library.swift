import BeatCore
import Foundation
import Observation

struct Song: Codable, Identifiable, Equatable {
    enum Source: Codable, Equatable {
        case youtube(id: String)
        case file(path: String)
    }

    var id = UUID()
    var title: String
    var source: Source
    var grid: BeatGrid?
    /// A ritmust a játékos állította be; ezt az előkészítés nem írja felül.
    var isRhythmFixed: Bool?
    /// A ritmussal együtt mért hangzás; a látványvilágot alakítja.
    var sound: SoundProfile?
    var seed: UInt64
    /// Havas világ; `nil`, amíg a játékos nem dönt róla, addig a cím számít.
    var winter: Bool?
    /// Itt kezdődik a tánc (mp); a hosszú, beszédes bevezetőt a játék átugorja.
    var start: Double?
    /// Legjobb eredmény játékosonként.
    var best: [String: Int] = [:]
    var lastPlayed = Date.now

    var isWinter: Bool { winter ?? Winter.matches(title: title) }

    var isMissing: Bool {
        if case .file(let path) = source { return !FileManager.default.fileExists(atPath: path) }
        return false
    }
}

/// A két játékos helye és színe. A nevüket ők adják meg, az a `Settings` része.
enum PlayerID: String, Codable, CaseIterable, Identifiable {
    case first = "1", second = "2"
    var id: String { rawValue }
}

struct Settings: Codable, Equatable {
    /// Akik most táncolnak, balról jobbra.
    var players: [PlayerID] = [.first, .second]
    /// A megadott nevek a játékos azonosítója szerint; amíg üres, a játék bekéri.
    private(set) var names: [String: String] = [:]
    var difficulty: [String: Difficulty] = [:]
    var jumpingAllowed = true
    /// Zene közben magától jöhet-e a következő fokozat; enélkül végig a kiválasztott marad.
    var levelsUp = false
    /// Ennyivel később jelenik meg a kép a TV-n (mp).
    var screenDelay = 0.05
    var cameraID: String?
    /// Látszik-e játék közben a kamerakép, illetve a zene videója.
    var showsCamera = true
    var showsVideo = true

    func difficulty(of player: PlayerID) -> Difficulty { difficulty[player.rawValue] ?? .kids }
}

extension Settings {
    /// Minden hiányzó kulcs az alapértéket kapja, hogy a régebben mentett zenetár ne számítson sérültnek.
    init(from decoder: any Decoder) throws {
        self.init()
        let values = try decoder.container(keyedBy: CodingKeys.self)
        func read<T: Decodable>(_ key: CodingKeys, into value: inout T) throws {
            value = try values.decodeIfPresent(T.self, forKey: key) ?? value
        }
        // Ismeretlen játékosnál (a nevek előtti zenetárban) az alapérték marad.
        let known = try values.decodeIfPresent([String].self, forKey: .players)?.compactMap(PlayerID.init) ?? []
        if !known.isEmpty { players = known }
        try read(.names, into: &names)
        try read(.difficulty, into: &difficulty)
        try read(.jumpingAllowed, into: &jumpingAllowed)
        try read(.levelsUp, into: &levelsUp)
        try read(.screenDelay, into: &screenDelay)
        try read(.cameraID, into: &cameraID)
        try read(.showsCamera, into: &showsCamera)
        try read(.showsVideo, into: &showsVideo)
    }
}

// MARK: Játékosnevek

extension Settings {
    /// Ennyi betű fér ki a játék közbeni kijelzőre.
    static let longestName = 12

    var namedPlayers: [PlayerID] { PlayerID.allCases.filter { names[$0.rawValue] != nil } }
    var needsNames: Bool { players.contains { names[$0.rawValue] == nil } }

    func name(of player: PlayerID) -> String { names[player.rawValue] ?? "\(player.rawValue). játékos" }

    static func limited(_ name: String) -> String { String(name.prefix(longestName)) }

    private static func trimmed(_ name: String) -> String {
        limited(name.trimmingCharacters(in: .whitespacesAndNewlines)).trimmingCharacters(in: .whitespaces)
    }

    /// Egy vagy két név, egyik sem üres, és nem egyformák.
    static func areValid(names: [String]) -> Bool {
        let names = names.map { trimmed($0).lowercased() }
        return (1...PlayerID.allCases.count).contains(names.count) && !names.contains("") && Set(names).count == names.count
    }

    /// Átnevezéskor marad, hogy ki táncol és hol áll; új játékossal mindketten táncolnak.
    mutating func setNames(_ new: [String]) {
        guard Self.areValid(names: new) else { return }
        let before = namedPlayers
        names = Dictionary(uniqueKeysWithValues: zip(PlayerID.allCases.map(\.rawValue), new.map(Self.trimmed)))
        if namedPlayers != before { players = namedPlayers }
    }
}

/// Zenetár és beállítások egyetlen JSON fájlban.
@MainActor @Observable
final class Library {
    private(set) var songs: [Song] = []
    var settings = Settings() { didSet { if settings != oldValue { save() } } }
    @ObservationIgnored let file: URL

    private struct Contents: Codable { var songs: [Song]; var settings: Settings }

    init(file: URL = URL.applicationSupportDirectory.appending(path: "BeatMotion/zenetar.json")) {
        self.file = file
        guard let data = try? Data(contentsOf: file) else { return }
        if let contents = try? JSONDecoder().decode(Contents.self, from: data) {
            // a régebben mentett ritmusokban még maradhattak téves lassulások
            songs = contents.songs.map { song in
                var song = song
                song.grid = song.grid?.steadied()
                return song
            }
            settings = contents.settings
        } else {
            // Sérült fájlt nem írunk felül, félretesszük.
            try? FileManager.default.moveItem(at: file, to: file.appendingPathExtension("serult-\(Int(Date.now.timeIntervalSince1970))"))
        }
    }

    /// Ugyanazt a zenét nem veszi fel kétszer.
    func song(for source: Song.Source, title: String) -> Song {
        if let known = songs.first(where: { $0.source == source }) { return known }
        return Song(title: title, source: source, seed: UInt64.random(in: 1...UInt64(UInt32.max)))
    }

    func store(_ song: Song) {
        songs.removeAll { $0.id == song.id }
        songs.insert(song, at: 0)
        save()
    }

    /// A meglévő zene adatait írja át, a helye a listában marad.
    func update(_ song: Song) {
        guard let i = songs.firstIndex(where: { $0.id == song.id }) else { return store(song) }
        guard songs[i] != song else { return }
        songs[i] = song
        save()
    }

    func remove(_ song: Song) {
        songs.removeAll { $0.id == song.id }
        save()
    }

    private func save() {
        do {
            try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            try JSONEncoder().encode(Contents(songs: songs, settings: settings)).write(to: file, options: .atomic)
        } catch { NSLog("BeatMotion: a zenetár mentése nem sikerült: \(error)") }
    }
}
