import Foundation
import Testing
@testable import BeatMotion

@Suite @MainActor struct PlayerNameTests {
    private func temporaryFile() -> URL {
        FileManager.default.temporaryDirectory.appending(path: "beatmotion-test-\(UUID().uuidString)/zenetar.json")
    }

    @Test func newGameAsksForNames() {
        #expect(Settings().needsNames)
        let model = AppModel(library: Library(file: temporaryFile()))
        #expect(model.isAskingNames)
    }

    @Test func onePlayerIsEnough() {
        var settings = Settings()
        settings.setNames(["  Anna "])
        #expect(!settings.needsNames)
        #expect(settings.players == [.first])
        #expect(settings.name(of: .first) == "Anna")
        #expect(settings.namedPlayers == [.first])
    }

    @Test func twoPlayersBothDance() {
        var settings = Settings()
        settings.setNames(["Anna"])
        settings.setNames(["Anna", "Bence"])
        #expect(settings.players == [.first, .second])
        #expect(settings.namedPlayers == [.first, .second])
    }

    /// Átnevezéskor marad, hogy ki táncol, ki melyik oldalon áll, és ki milyen fokozaton.
    @Test func renamingKeepsLineupAndDifficulty() {
        var settings = Settings()
        settings.setNames(["Anna", "Bence"])
        settings.players = [.second, .first]
        settings.difficulty[PlayerID.second.rawValue] = .normal
        settings.setNames(["Anna", "Dani"])
        #expect(settings.players == [.second, .first])
        #expect(settings.difficulty(of: .second) == .normal)
        settings.players = [.second]
        settings.setNames(["Anna", "Bence"])
        #expect(settings.players == [.second])
    }

    @Test func goingBackToOnePlayerForgetsTheSecondName() {
        var settings = Settings()
        settings.setNames(["Anna", "Bence"])
        settings.players = [.second]
        settings.setNames(["Anna"])
        #expect(settings.players == [.first])
        #expect(settings.namedPlayers == [.first])
    }

    @Test func badNamesAreRefused() {
        #expect(!Settings.areValid(names: []))
        #expect(!Settings.areValid(names: ["  "]))
        #expect(!Settings.areValid(names: ["Anna", ""]))
        #expect(!Settings.areValid(names: ["Anna", " anna "]))
        #expect(!Settings.areValid(names: ["A", "B", "C"]))
        #expect(Settings.areValid(names: ["Anna"]))
        #expect(Settings.areValid(names: ["Anna", "Bence"]))
        var settings = Settings()
        settings.setNames(["", "Bence"])
        #expect(settings.needsNames, "érvénytelen névvel nem változik semmi")
    }

    @Test func longNamesAreShortened() {
        #expect(Settings.limited("Hosszúnevűkeresztnév").count == Settings.longestName)
        #expect(Settings.limited("Anna") == "Anna")
    }

    @Test func namesSurviveReload() {
        let file = temporaryFile()
        defer { try? FileManager.default.removeItem(at: file.deletingLastPathComponent()) }
        let writer = Library(file: file)
        writer.settings.setNames(["Anna", "Bence"])
        let library = Library(file: file)
        #expect(library.settings == writer.settings)
        #expect(!library.settings.needsNames)
    }

    /// A nevek előtti zenetárban még név volt a játékosok kulcsa: a zenék és a többi beállítás megmarad,
    /// a neveket pedig bekéri a játék.
    @Test func oldLibraryWithUnknownPlayersIsKept() throws {
        let file = temporaryFile()
        defer { try? FileManager.default.removeItem(at: file.deletingLastPathComponent()) }
        let writer = Library(file: file)
        writer.settings.jumpingAllowed = false
        writer.store(writer.song(for: .youtube(id: "aaaaaaaaaaa"), title: "Régi dal"))
        var json = try #require(try JSONSerialization.jsonObject(with: Data(contentsOf: file)) as? [String: Any])
        var settings = try #require(json["settings"] as? [String: Any])
        settings["names"] = nil
        settings["players"] = ["Anna"]
        settings["difficulty"] = ["Anna": "kids"]
        json["settings"] = settings
        try JSONSerialization.data(withJSONObject: json).write(to: file)

        let library = Library(file: file)
        #expect(library.songs.map(\.title) == ["Régi dal"])
        #expect(!library.settings.jumpingAllowed)
        #expect(library.settings.needsNames)
        #expect(!library.settings.players.isEmpty)
    }
}
