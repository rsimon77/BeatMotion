import Foundation

/// A játékosok profiljai egyetlen JSON fájlban.
public struct ProfileStore: Sendable {
    /// Az éles fájl; teszt mindig ideiglenes mappát ad meg.
    public static let defaultFile = URL.applicationSupportDirectory.appending(path: "BeatMotion/profilok.json")

    private let file: URL

    public init(file: URL) { self.file = file }

    /// Hiányzó vagy olvashatatlan fájlnál üres; a hibás tartalmút félreteszi.
    public func load() -> [String: PlayerProfile] {
        do {
            if let profiles = try read() { return profiles }
            try setAside()
        } catch { NSLog("BeatMotion: a profilfájl nem olvasható be vagy nem tehető félre: \(error)") }
        return [:]
    }

    public func save(_ profiles: [String: PlayerProfile]) throws {
        // Amit nem tudunk elolvasni vagy félretenni, azt nem írjuk felül: a mentés marad el.
        if try read() == nil { try setAside() }
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try JSONEncoder().encode(profiles).write(to: file, options: .atomic)
    }

    /// A félretett fájlt is törli, mert abban is nevek vannak.
    public func delete() throws {
        var failure: (any Error)?
        for url in [file, asideFile] {
            do { try FileManager.default.removeItem(at: url) }
            catch CocoaError.fileNoSuchFile {}
            catch { failure = error }
        }
        if let failure { throw failure }
    }

    /// A profil kulcsa: a megadott név, név nélkül a játékos sorszáma (1-től).
    public static func key(name: String?, player: Int) -> String {
        let name = name?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return name.isEmpty ? "jatekos-\(player)" : name
    }

    private var asideFile: URL { file.deletingPathExtension().appendingPathExtension("hibas.json") }

    /// `nil`, ha a tartalom hibás; hiányzó fájl üres. Olvasási hibát továbbad.
    private func read() throws -> [String: PlayerProfile]? {
        let data: Data
        do { data = try Data(contentsOf: file) }
        catch CocoaError.fileReadNoSuchFile { return [:] }
        return try? JSONDecoder().decode([String: PlayerProfile].self, from: data)
    }

    /// A `rename` egy lépésben cseréli le a korábbi hibás fájlt; ha nem sikerül, mindkettő megmarad.
    private func setAside() throws {
        guard rename(file.path, asideFile.path) == 0 else {
            throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
        }
    }
}
