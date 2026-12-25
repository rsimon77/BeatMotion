import Foundation
import Testing
@testable import BeatCore

/// A profilfájl; minden teszt saját ideiglenes mappát kap.
@Suite struct ProfileStoreTests {
    let folder = FileManager.default.temporaryDirectory.appending(path: "profil-\(UUID().uuidString)")
    var file: URL { folder.appending(path: "BeatMotion/profilok.json") }
    var aside: URL { folder.appending(path: "BeatMotion/profilok.hibas.json") }
    var store: ProfileStore { ProfileStore(file: file) }

    func write(_ text: String, to url: URL) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(text.utf8).write(to: url)
    }
    func text(_ url: URL) -> String? { try? String(contentsOf: url, encoding: .utf8) }
    func cleanUp() { try? FileManager.default.removeItem(at: folder) }

    @Test func mentesUtanUgyanaztOlvassa() throws {
        defer { cleanUp() }
        #expect(store.load().isEmpty)
        #expect(!FileManager.default.fileExists(atPath: aside.path))
        var anna = PlayerProfile()
        anna.record(MoveKind.all[0], hit: true)
        anna.blend(reach: 0.9)
        let profiles = ["Anna": anna, "Bence": PlayerProfile()]
        try store.save(profiles)
        #expect(store.load() == profiles)
    }

    @Test func aSerultFajltFelreteszi() throws {
        defer { cleanUp() }
        try write("ez nem JSON", to: file)
        #expect(store.load().isEmpty)
        #expect(!FileManager.default.fileExists(atPath: file.path))
        #expect(text(aside) == "ez nem JSON")
        // a későbbi hibás fájl kerül a helyére
        try write("{\"Anna\":3}", to: file)
        #expect(store.load().isEmpty)
        #expect(text(aside) == "{\"Anna\":3}")
    }

    @Test func haNemTehetoFelreAzEredetiMegmarad() throws {
        defer { cleanUp() }
        try write("ez nem JSON", to: file)
        // nem üres mappa áll a félretett fájl helyén, ezért az áthelyezés nem sikerülhet
        try write("x", to: aside.appending(path: "x"))
        #expect(store.load().isEmpty)
        #expect(text(file) == "ez nem JSON")
        #expect(throws: (any Error).self) { try store.save(["Bence": PlayerProfile()]) }
        #expect(text(file) == "ez nem JSON")
    }

    @Test func aHianyosProfilAlaperteketKap() throws {
        defer { cleanUp() }
        try write("{\"Anna\":{}}", to: file)
        #expect(store.load() == ["Anna": PlayerProfile()])
        #expect(!FileManager.default.fileExists(atPath: aside.path))
        try write("{\"Bence\":{\"reach\":1,\"moves\":{\"a\":{},\"b\":{\"attempts\":3}}}}", to: file)
        var bence = PlayerProfile()
        bence.reach = 1
        bence.moves = ["a": MoveStats(), "b": MoveStats(attempts: 3)]
        #expect(store.load() == ["Bence": bence])
    }

    @Test func azOlvashatatlanFajlAHelyenMarad() throws {
        defer { cleanUp() }
        try write("{}", to: file)
        try FileManager.default.setAttributes([.posixPermissions: 0], ofItemAtPath: file.path)
        #expect(store.load().isEmpty)
        #expect(throws: (any Error).self) { try store.save(["Bence": PlayerProfile()]) }
        #expect(!FileManager.default.fileExists(atPath: aside.path))
        try FileManager.default.setAttributes([.posixPermissions: 0o644], ofItemAtPath: file.path)
        #expect(text(file) == "{}")
    }

    @Test func aTorlesAFelretettFajltIsTorli() throws {
        defer { cleanUp() }
        try write("x", to: aside)
        try store.delete()
        #expect(!FileManager.default.fileExists(atPath: aside.path))
        try write("x", to: aside)
        try store.save(["Anna": PlayerProfile()])
        try store.delete()
        #expect(!FileManager.default.fileExists(atPath: file.path))
        #expect(!FileManager.default.fileExists(atPath: aside.path))
    }

    @Test(arguments: [false, true]) func azEgyikTorlesHibajaNemAkadalyozzaAMasikat(asideLocked: Bool) throws {
        defer { cleanUp() }
        try write("x", to: file)
        try write("x", to: aside)
        let locked = asideLocked ? aside : file, other = asideLocked ? file : aside
        try FileManager.default.setAttributes([.immutable: true], ofItemAtPath: locked.path)
        defer { try? FileManager.default.setAttributes([.immutable: false], ofItemAtPath: locked.path) }
        #expect(throws: (any Error).self) { try store.delete() }
        #expect(!FileManager.default.fileExists(atPath: other.path))
    }

    @Test func aTorlesHianyzoFajlnalSemHiba() throws {
        defer { cleanUp() }
        try store.delete()
        try store.save(["Anna": PlayerProfile()])
        try store.delete()
        #expect(store.load().isEmpty)
    }

    @Test func aKulcsANevVagyASorszam() {
        #expect(ProfileStore.key(name: " Anna ", player: 1) == "Anna")
        #expect(ProfileStore.key(name: nil, player: 1) == "jatekos-1")
        #expect(ProfileStore.key(name: "  ", player: 2) == "jatekos-2")
    }
}
