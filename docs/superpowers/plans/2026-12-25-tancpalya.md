# BeatMotion táncpálya megújítása – építési terv

**Cél:** hosszú, érthető akadályok, gyorsabb út, boombox-ütemfények, előre elkészített zene és megbízhatóbb kézfelismerés a táncos játékban.

**Felépítés:** a szabályok és számítások a `BeatCore`-ba kerülnek, tesztelhetően. A rajz, a hang és a felület a `BeatMotion` targetben marad.

**Terv, amit megvalósít:** [Táncpálya – terv](../specs/2026-12-25-tancpalya-design.md)

**Végrehajtás:** subagentekkel (Sonnet, közepes effort). Az 1. feladat az alap, a fő munkamenet végzi. A 2., 4., 5. és 7. utána párhuzamosan mehet, külön worktree-ben. A 3. a 2. után, a 6. az 5. után, a 8. a 7. után, a 9. legvégül jön.

## Korlátok

- Swift 6, SwiftPM, macOS 15+, külső függőség nélkül. Minden, amit a játékos lát, magyar.
- Kamerakép, videókép és hallgatott hang nem kerül lemezre.
- A `zenetar.json` és a `proba.json` tartalma nem veszhet el. Az előkészítés külön fájlba ment. Teszt nem ír az Application Supportba.
- Az út simán gördül, soha nem lép az ütemre.
- A YouTube-lejátszó mindig látszik, és semmi nem takarja. Videót nem töltünk le.
- Előbb a bukó teszt, aztán a kód. Feladatonként egy commit, push nincs. A játékot senki nem indítja el.

## Amire figyelni kell

1. Sebességváltás közben egy már látható akadály nem ugorhat, és ütésre kell odaérnie (1. feladat).
2. A játékos fal alatt kimegy a képből: kimarad, nem hiba (3. feladat).
3. Reklám szakítja meg az előkészítést: a két fél ritmusa nem csúszhat el (5. feladat).
4. 190 BPM-es zene: a fények nem lépik át a 3 villanás/mp-et (4. feladat).
5. Sérült vagy régi előkészítési fájl: a zene előkészítetlennek számít, a játék elindul (5. feladat).

## Feladatok

- [x] **1. Változó sebességű út és közös típusok.**
  - `Sources/BeatCore/Road.swift`:
    ```swift
    public struct Road: Equatable, Sendable {
        public static let visibleDistance = 52.0, ramp = 2.5
        public init(origin: Double, section: MusicSection, difficulty: Difficulty, isCalm: Bool)
        public static func speed(_ section: MusicSection, _ difficulty: Difficulty, isCalm: Bool) -> Double // 20, 26, 32; .kids × 0,85; isCalm: 20
        public mutating func change(to section: MusicSection, at time: Double) // csak előre, `time` utáni idő
        public func speed(at time: Double) -> Double
        public func travel(at time: Double) -> Double
    }
    ```
    A `travel` a sebesség pontos integrálja, a váltás smoothstep. Két játékosnál az alacsonyabb fokozat számít.
  - `NeonComposer`: `z = hitZ + travel(event.time) - travel(now)`. Láthatóság távolság szerint. A `previewBeats` csak a pálya újratervezésénél marad (8 ütés).
  - Új típusok a `Sources/BeatCore/Hold.swift` fájlban:
    ```swift
    public enum HoldKind: String, Codable, CaseIterable, Sendable { case wallLeft, wallRight, wallBoth, block, beam, stripLeft, stripRight }
    public struct Hold: Codable, Equatable, Sendable { public var beat, length: Double; public var kind: HoldKind }
    public struct SectionSpan: Codable, Equatable, Sendable { public var start: Double; public var section: MusicSection }
    ```
    A `SectionFollower.Hit` megkapja a `Codable`-t.
    `Chart.holds: [Hold]`, alapból üres.
  - Tesztek (`RoadTests`): `aSebessegReszenkentMasEsSimaAValtas` (két 1/120 mp-es lépés között legfeljebb 0,15 m/s ugrás), `aValtasElottiUtNemValtozik`, `azAkadalyUtesreErOda` (az esemény idején z = hitZ, váltás közben is), `mozgasCsokkentesnelAllando`.

- [x] **2. Hosszú akadályok a pályán.** `Chart.swift`, új `HoldPlanner.swift`.
  - `static func plan(chart: Chart, sections: [SectionSpan], grid: BeatGrid, allowed: Set<Move>, using: inout SplitMix64) -> Chart`.
  - A `stepLeft` és a `stepRight` kikerül a figurákból, helyettük falak jönnek. 16 ütésenként 1 (nyugodt), 1–2 (alap), 2 (csúcspont) hosszú akadály, 4 ütésre igazítva, a zenei részek határán előnyben. Bemelegítésben csak oldalfal.
  - Átfedő mozdulatok szűrése a terv 1. fejezete szerint. Két hosszú akadály nem fedi egymást, köztük legalább 1 ütés van.
  - Tesztek (`HoldPlannerTests`): `sosemJonKetFalUgyanarraAzOldalra`, `falAlattCsakASzabadOldalonVanFeladat`, `guggolasAlattCsakKezJon`, `ugyanazAMagUgyanazAPalya`, `labNelkulNincsTerpeszEsCsik`, `nincsHosszuVarakozas` (a mostani `longestWait` marad érvényes).

- [x] **3. A hosszú akadályok pontozása.** Új `HoldJudge.swift`, bekötés a `PlayerRound`-ba.
  - `mutating func observe(time: Double, stance: Stance?, grid: BeatGrid) -> [HoldJudgement]`; `Stance { offset: Double /* törzshosszban, jobbra + */; isWide, isLow, leftFootOut, rightFootOut: Bool }`.
  - Oldal: az eltérés legalább 0,35 törzshossz; közép: legfeljebb 0,25. A kezdőhely fal nélkül 4 mp-es időállandóval lassan követ, fal alatt áll.
  - A pont és a combo a `Judge` szabályai szerint, a `Judge.add(hold:)` útján.
  - Tesztek (`HoldJudgeTests`): `aTurelmiIdoNemSzamit`, `azAranySzerintJarAFokozat` (85/65/45/25%), `kiesesnelKimaradNemHiba`, `aFalAlattNemVandorolAKozep`, `kisEsNagyGyerekreUgyanaz`.

- [x] **4. Ütemfények.** Új `Sources/BeatCore/BeatLights.swift`, `Render/Boombox.swift`; `SceneState.lights`.
  - ```swift
    public struct BeatLights: Equatable, Sendable {
        public var kick, bar, snare, wave: Double   // 0…1
        public var levels: [Double]                 // 8 oszlop
        public static func at(time: Double, grid: BeatGrid, hits: [SectionFollower.Hit], loudness: Double?, section: MusicSection, isCalm: Bool) -> BeatLights
    }
    ```
  - Felfutás 60 ms, lecsengés 260 ms. Ha a helyi tempó 180 BPM fölötti, csak minden második ütés. `isCalm`: harmad erő, nincs `wave`. Hang nélkül minden 0.
  - Rajz: torony 24 méterenként, az út szélén kívül, 3,2 m magas. Nem takarhat akadályt vagy kijelzőt. A meglévő lágy pulzus marad.
  - Tesztek: `masodpercenkentLegfeljebbHaromVillanas` (60–220 BPM), `aFelfutasLegalabb60ms`, `csendbenAll`, `mozgasCsokkentesnelHarmadAkkora`; `BoomboxTests.legfeljebbAKepTizedeVillan` (két mintakép összevetése, 1 és 2 játékossal).

- [x] **5. Zenetérkép és mentése.** Új `BeatCore/SongMap.swift`, `BeatMotion/App/SongMapStore.swift`, `Music/SongPreparer.swift`.
  - ```swift
    public struct SongMap: Codable, Equatable, Sendable {
        public var version = 1, duration: Double, grid: BeatGrid, sections: [SectionSpan], hits: [SectionFollower.Hit]
        public var levels: [Double] /* 10 érték/mp */, heard: [ClosedRange<Double>], sound: SoundProfile, danceStart: Double
        public var coverage: Double
        public var isReady: Bool   // coverage ≥ 0,9
        public mutating func merge(_ other: SongMap)
    }
    public enum SongMapper { public static func map(samples: [Float], sampleRate: Double, startTime: Double, duration: Double) -> SongMap? }
    ```
    A zenei részeket a teljes hang ismeretében, két menetben sorolja be.
  - Fájl: `BeatMotion/terkepek/<zene azonosítója>.json`. Sérült fájlt félretesz.
  - A `SongPreparer` a `ClipAnalysis` hallgató részéből lesz kiemelve, és azt a `--analyze` is használja. 6-os hangerő, legfeljebb 20 perces klip. `BeatGrid.spliced` fűzi össze a reklámmal elvágott részeket.
  - Tesztek: `aReszekHataraEgyMasodpercenBelulVan` (mesterséges csendes–alap–csúcspont zene), `aReklamUtanNemCsuszikAzUtem`, `aHianyzoReszPotolhato`, `serultFajlFelreKerul`, `aZenetarErintetlenMarad`.

- [x] **6. Előkészítés a felületen és a játékban.** `HomeView`, `PreparingView`, `GameSession`, `RhythmListener`.
  - „Előkészítés”, „Előkészítve”, „Félig kész, folytatás” állapot, haladás, megszakítás, sor. Az előkészített zene kártyáján lüktető boombox.
  - Kész térképnél a `Chart.generate` és a `Road` előre megkapja az összes részt. A `RhythmListener` csak ellenőriz: ha 3 egymást követő mérés mediánja 60 ms-nál nagyobb, élő módra vált.
  - Térkép nélkül a mostani élő mód fut, és a kör végén elmenti, amit hallott.
  - Tesztek: `keszTerkepnelAPalyaEloreIsmeriARefrent`, `elcsuszasnalEloModraValt`, `terkepNelkulIsElindul`, `eloJatekUtanMaradTerkep`.

- [x] **7. Látvány: akadályok, színek, feliratok.** `NeonComposer`, `NeonShapes`, `SpriteAtlas`, `Obstacle`, `HUD`, `Components`.
  - `NeonPalette.left` `#22E6FF`, `.right` `#FF3DBE`, játékosok `#FFC93D` és `#7CF25B`. „B” és „J” jel a kesztyűn és a cipőn.
  - Hosszú test rajza a `travel` szerint, elöl fényes kerettel, oldalán hosszirányú csíkokkal. A közeli rész áttetsző, hogy a mögötte jövő feladat látsszon.
  - Feliratok és nyíl fajtánként az első két alkalommal.
  - Tesztek: `mindenAkadalyMasSzinuMintAJatekosok`, `aFalNemTakarjaASzabadOldalt`, `aFeliratKetszerLatszik`. Mintaképek mind a 7 fajtáról, 1 és 2 játékossal, 3 helyszínen, szemmel átnézve.

- [x] **8. Kézfelismerés és kamerapróba.** Új `BeatCore/HandTracker.swift`, `BeatCore/DanceTrial.swift`; minta a `FruitTrial`.
  - `mutating func update(_ pose: BodyPose) -> BodyPose`: a csuklókat követi, legfeljebb 0,25 mp kiesést a mozgás irányában áthidal, két kéz cseréjét felismeri. A `CameraController` a csuklót 0,15 biztosságtól átadja, külön jelöléssel. A bizonytalan pontot csak a `HandTracker` használhatja, ha a várt hely 0,3 törzshosszos körében van.
  - `HandReach`: a `Target.targets(for:)` köreit a `BodySpace` szerint nézi. A `Judge` a testtartást vagy a célpont elérését fogadja el.
  - Próba: 12 kért mozdulat, 20 mp szabad mozgás, eredmény a `BeatMotion/tancproba.json` fájlban, csak számok. A régi és az új felismerő ugyanazon a mozgáson fut, így összemérhető.
  - Tesztek: `rovidKiesestAthidal`, `hosszuKiesestNem`, `aKezNemUgrikAtAMasikra`, `alacsonyKonyokkelIsJoAzUtes`, `allasKozbenNincsTalalat`.

- [x] **9. Bekötés, képpróba, ellenőrzés.**
  - `--video-probe <YouTube-azonosító> <jelentésfájl>`: 20 mp-ig másodpercenként egy 32 × 18-as képet kér a lejátszóról a memóriába, és csak az átlagszíneket írja ki. Ha a képek feketék vagy üresek, a képes rész kimarad, és a tervbe bekerül az eredmény. Ha működik, `SongMap.look` (átlagszín, világosság, vágások) választ helyszínt és színezést.
  - Minden teszt zöld, `scripts/build-app.sh` lefut, új demóvideó készül Annával és Bencével, az app nem indul el.
  - Friss szemű átnézés subagenttel, a javítások után README és a terv pipái.
  - **Együtt kell kipróbálni:** kamerapróba a gyerekekkel, a sebesség és a fények a tévén, egy YouTube-zene előkészítése.

## Eredmény

- **Képpróba (`--video-probe`):** a YouTube-lejátszó képéből valódi színek olvashatók ki (10+ minta, fényerő 0,21–0,44), ezért a
  videó színei választják a helyszínt és árnyalják az eget meg a fényeket. Kép nem kerül lemezre.
- **Átnézés:** tíz hibát talált (felülírt kézi ritmus, reklám hangja a térképben, villódzó pergőlámpa, elcsúszott térkép és hat
  kisebb); mind javítva.
- **A játékosokkal együtt próbálandó:** kézpróba kamerával, sebesség és fények a tévén, egy YouTube-zene előkészítése.
