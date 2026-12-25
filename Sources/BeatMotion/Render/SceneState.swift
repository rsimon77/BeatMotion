import BeatCore

/// Egy képkocka teljes bemenete a grafikának. A renderelő csak ezt látja, a játéklogikát nem.
struct SceneState {
    struct Event {
        enum Outcome: Equatable { case upcoming, hit(Grade), missed, skipped }
        var id: Int
        var move: Move
        /// Zenei idő, amikor a mozdulatnak kész kell lennie.
        var time: Double
        /// Ugyanez ütemben.
        var beat: Double
        var outcome = Outcome.upcoming
        /// Vicces, plusz pontos alakzat.
        var isFunny = false
    }

    /// Hosszú akadály a pályán.
    struct Hold {
        var id: Int
        var kind: HoldKind
        /// Zenei idő: az eleje és a vége ekkor ér a játékoshoz.
        var start, end: Double
        /// Kezdet ütésben.
        var beat: Double
        /// Éppen jó helyen áll a játékos.
        var isGood = false
        /// Az első alkalmakkor felirat és nyíl is mutatja.
        var isLabelled = false
    }

    struct Player {
        var id: PlayerID
        /// Hosszú akadályok, időrendben.
        var holds: [Hold] = []
        /// Időrendben; a renderelő maga szűr a látható tartományra.
        var events: [Event]
        /// Élő testhelyzet, `nil`, ha nem látszik.
        var pose: BodyPose?
        var combo = 0
        /// A kezdőhelytől mért oldalirányú eltérés törzshosszban, jobbra pozitív; a kezek és lábak ennyivel arrébb látszanak.
        var offset = 0.0
    }

    var songTime: Double
    /// Folyamatos ütemszám; a tört része az ütemen belüli hely. A környezet erre pulzál.
    var beat: Double
    var players: [Player]
    /// Az út egyenletes gördülése.
    var road = Road()
    /// A zene saját száma: ugyanaz a seed és hangzás mindig ugyanazt a világot adja.
    var seed: UInt64 = 1
    var sound = SoundProfile.neutral
    /// Havas, karácsonyi világ.
    var isWinter = false
    /// Csak ellenőrző képekhez: ezen a helyszínen vagyunk.
    var place: World.Place?
    /// A zene videójának színei; a helyszínt és az árnyalatot hangolják.
    var look: SongLook?
    /// Hosszú zenénél új világokba visz az út.
    var isTouring = false
    /// Ezeknél az ütéseknél lépett valaki új fokozatra; ott is új világ jön.
    var levelBeats: [Double] = []
    /// A zene éppen szóló része; az átvezetők színe és lendülete függ tőle.
    var section = MusicSection.groove
    /// 0…1: a kezdő fényalagút, amíg az első helyszín ki nem nyílik.
    var intro = 0.0
    /// A zene pillanatnyi ereje 0…1; `nil`, ha nem halljuk.
    var loudness: Double?
    /// A boombox ütemfényei.
    var lights = BeatLights.off
    /// A „mozgás csökkentése” beállítás.
    var isCalm = false
}
