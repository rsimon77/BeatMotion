import Foundation
import Testing
@testable import BeatMotion

@Suite @MainActor struct SettingsTests {
    private func temporaryFile() -> URL {
        FileManager.default.temporaryDirectory.appending(path: "beatmotion-test-\(UUID().uuidString)/zenetar.json")
    }

    /// A kapcsolók előtti zenetar.json: a dalok és a beállítások nem veszhetnek el.
    @Test func oldLibraryFileKeepsSongsAndSettings() throws {
        let file = temporaryFile()
        defer { try? FileManager.default.removeItem(at: file.deletingLastPathComponent()) }
        let writer = Library(file: file)
        writer.settings.players = [.rebeka]
        writer.settings.jumpingAllowed = false
        writer.settings.screenDelay = 0.12
        writer.store(writer.song(for: .youtube(id: "aaaaaaaaaaa"), title: "Régi dal"))

        var json = try #require(try JSONSerialization.jsonObject(with: Data(contentsOf: file)) as? [String: Any])
        var settings = try #require(json["settings"] as? [String: Any])
        settings["showsCamera"] = nil
        settings["levelsUp"] = nil
        settings["showsVideo"] = nil
        json["settings"] = settings
        try JSONSerialization.data(withJSONObject: json).write(to: file)

        let library = Library(file: file)
        #expect(library.songs.map(\.title) == ["Régi dal"])
        #expect(library.settings.players == [.rebeka])
        #expect(!library.settings.jumpingAllowed)
        #expect(library.settings.screenDelay == 0.12)
        #expect(library.settings.showsCamera)
        #expect(!library.settings.levelsUp, "magától nem vált fokozatot, amíg nem kérik")
        #expect(library.settings.showsVideo)
    }

    @Test func switchesSurviveSaveAndReload() {
        let file = temporaryFile()
        defer { try? FileManager.default.removeItem(at: file.deletingLastPathComponent()) }
        let writer = Library(file: file)
        writer.settings.showsCamera = false
        writer.settings.showsVideo = false
        writer.settings.cameraID = "kamera"
        writer.settings.levelsUp = true

        #expect(Library(file: file).settings == writer.settings)
    }

    /// Bármelyik hiányzó kulcs az alapértékre esik vissza.
    @Test func missingKeysFallBackToDefaults() throws {
        #expect(try JSONDecoder().decode(Settings.self, from: Data("{}".utf8)) == Settings())
    }
}
