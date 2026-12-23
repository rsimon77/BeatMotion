import Testing
@testable import BeatCore

@Suite struct WinterTests {
    @Test(arguments: [
        "DANCE MODE: Can You Stay On Beat? 🎄 Christmas Workout Immersive Interactive Full Body Warm Up!",
        "Karácsonyi buli mix", "KARACSONYI dalok", "Last Xmas", "Let It Snow!", "Hull a pelyhes", "Hull a hó",
        "Télapó itt van", "Téli tánc", "Jingle Bells", "Frozen – Let It Go", "Mikulás csizmája", "Winter Dance", "Snowman ⛄️",
    ])
    func winterSongsAreRecognised(title: String) { #expect(Winter.matches(title: title)) }

    /// Csak egész szó vagy szókezdet számít, a szó belseje nem.
    @Test(arguments: [
        "Régi nyári sláger", "Hónapok óta", "Hotel California", "Telefon", "Ice Ice Baby", "Dance Monkey",
        "How Deep Is Your Love", "Entertainer", "Santana – Smooth", "Teli pohár", "",
    ])
    func otherSongsStayAsTheyAre(title: String) { #expect(!Winter.matches(title: title)) }
}
