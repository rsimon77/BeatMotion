# Gyümölcsvihar – építési terv

**Cél:** a harmadik játék: kézzel szelni, lábbal rúgni, 1 vagy 2 játékossal; vele a közös személyes profil és feladatválasztás.

**Felépítés:** a szabályok a `FruitCore` targetbe kerülnek (tiszta, magból ismételhető), a nézet, rajz és hang a `FruitStorm` targetbe. A profil és a feladatválasztó a `BeatCore`-ban van, hogy más játék is használhassa. A minta végig a `BubbleCore` és a `BubbleDiver`.

**Terv, amit megvalósít:** [Gyümölcsvihar – terv](../specs/2026-12-25-gyumolcsvihar-design.md)

**Végrehajtás:** subagentekkel (Sonnet, közepes effort). Az 1–2. feladatot a fő munkamenet végzi és commitolja, mert a többi erre épül. A 3–6. párhuzamosan mehet, mindegyik külön worktree-ben. A 7–10. sorban következik.

## Korlátok

- Swift 6, SwiftPM, macOS 15+, külső függőség nélkül.
- Minden, amit a játékos lát, magyar. Képen, videón, tesztben Anna és Bence szerepel.
- Kamerakép és hallgatott hang nem kerül lemezre.
- A `BeatMotion/zenetar.json` és a `Buborekbuvar/proba.json` érintetlen marad. A tesztek soha nem írnak az Application Supportba, mindig ideiglenes mappát kapnak.
- Előbb a bukó teszt, aztán a kód. Feladatonként egy commit, push nincs.
- A játékot senki nem indítja el. A lefordított program csak képkészítő kapcsolóval futhat, és csak sikeres build után.

## Amire figyelni kell

1. A gyors csukló néhány képkockára eltűnik: a szelésnek ettől még számítania kell (3. feladat).
2. Séta, ugrás vagy közelebb lépés közben nem lehet ütés (3. feladat).
3. A játékos kimegy a képből, miközben neki szánt gyümölcs repül: nem hiba, és a profilját sem rontja (7. feladat).
4. Sérült vagy régi profilfájl: a játék üres profillal elindul, a hibás fájlt félreteszi (4. feladat).
5. Megakadó kép, például 0,5 mp-es kiesés: a hullám nem ugrik előre, és nem születik egyszerre több gyümölcs (7. feladat).

## Közös egységek

Minden hossz „alakméter”, ahogy a `BodySpace` számolja: a padló y = 0, a csípő 1,12. A színpad koordinátája a `StageMap` szerinti, a játékosok helye a `homes`.

## Feladatok

- [x] **1. Közös alapok befejezése.** A munkamappában már elkezdett, még nem fordított átköltöztetés vége.
  - `BodySpace.swift`, `StageMap.swift` → `Sources/BeatCore`; `DiverOutlines` → `Sources/MotionKit/PlayerOutlines.swift`; `Synth.swift` → `Sources/MotionKit`.
  - Hátravan: a két MotionKit-fájlból kivenni az `import MotionKit` sort; `package` láthatóság a `PlayerOutlines`, `SoundCanvas`, `Noise` és `glide` kívülről használt részeire, `package init() {}` a `PlayerOutlines`-ra; a hiányzó importok pótlása a `BubbleDiver` és a tesztek fájljaiban.
  - Viselkedés nem változik. **Kész, ha** a meglévő tesztek mind átmennek (42 + 79 + 241).

- [x] **2. Váz és közös típusok.** `Package.swift`: `FruitCore` (→ BeatCore), `FruitStorm` (→ BeatCore, FruitCore, MotionKit), `FruitCoreTests`; a `BeatMotion` és a `BeatMotionTests` is függ tőlük.
  - `StageMap`: `public func root(of pose: BodyPose, player: Int) -> SIMD2<Double>?` – a csípő közepe a színpadon. Teszt: `aCsipoKozepeAJatekosHelyenVan`.
  - `Limb` megkapja a `Codable`-t. `Sources/BeatCore/MoveKind.swift`:
    ```swift
    public struct MoveKind: Hashable, Codable, Sendable {
        public enum Zone: String, CaseIterable, Codable, Sendable { case low, mid, high }
        public enum Side: String, CaseIterable, Codable, Sendable { case own, cross }
        public var limb: Limb, zone: Zone, side: Side
        public var key: String            // pl. "leftHand.high.own"
        public static let all: [MoveKind] // 12 kezes + 8 lábas (lábnál nincs high)
    }
    ```
  - `Sources/FruitCore/Fruit.swift`:
    ```swift
    public enum FruitKind: String, CaseIterable, Sendable {
        case apple, orange, mango, pineapple, kiwi   // szelni
        case melon, coconut                          // rúgni
        case cactus, giant
        public var isKick: Bool
    }
    public struct Fruit: Identifiable, Sendable {
        public enum State: Equatable, Sendable {
            case flying
            case hit(time: Double, direction: SIMD2<Double>, player: Int)
            case gone
        }
        public let id: Int, kind: FruitKind, player: Int, move: MoveKind?
        public let start: Double, flight: Double, radius: Double
        public let target: SIMD2<Double>, enterX: Double
        public var state: State
        public func position(at time: Double) -> SIMD2<Double>
        public var hittableFrom: Double
    }
    ```
  - Pálya, ahol s = (idő − start) / flight. **Szelnivaló:** x egyenletesen megy `enterX`-ről a `target`-en át (s = 0,5), y = target.y − (target.y + 0,4)·(2s − 1)²; s = 0,25-től üthető. **Rúgnivaló:** kívülről gurul, s = 0,6-nál ér a célhoz, ott marad s = 0,9-ig, aztán visszagurul; `mid` zónában pattog, a csúcsa target.y; s = 0,5-től üthető. **Óriás:** a célnál lebeg.
  - `Sources/FruitStorm/Sound/FruitCue.swift`: `package enum FruitCue: CaseIterable, Sendable { swish, slice, kick, cactus, combo, giantHit, giantBurst, waveEnd, finish }`.
  - Tesztek: `huszFeleMozdulatVan`, `aGyumolcsFelidobenACelnalVan`, `aDinnyeACelnalMegall`.

- [ ] **3. Ütésfelismerés** *(párhuzamos)*. `Sources/FruitCore/StrikeDetector.swift`, `Tests/FruitCoreTests/StrikeDetectorTests.swift`.
  ```swift
  public struct Strike: Sendable {
      public let player: Int, limb: Limb
      public let from: SIMD2<Double>, to: SIMD2<Double>
      public let speed: Double, time: Double
      public func hits(_ center: SIMD2<Double>, radius: Double) -> Bool // szakasz távolsága ≤ sugár + 0,08
  }
  public struct StrikeRule: Sendable { hand = 2.0; foot = 1.5; window = 0.12; gap = 0.25 }
  public struct StrikeDetector {
      public init(stage: StageMap, rule: StrikeRule = .init())
      public mutating func add(_ poses: [BodyPose?], time: Double) -> [Strike]
  }
  ```
  - A sebesség a `window` alatti elmozdulás a `root`-hoz képest; a `from`–`to` szakasz a színpadon értendő. Amíg a mozdulat gyors, minden képkocka ad egy szakaszt.
  - Tesztek: `aGyorsKezUt` (3 m/s), `aLassuKezNemUt` (1 m/s), `aGyorsLabRug` (2 m/s), `aSetaNemUtes` (az egész test 1,5 m/s-mal megy), `azUgrasNemUtes`, `aKetTizedesKiesestAthidalja` (0,2 mp), `hosszuKiesesUtanUjrakezdi` (0,4 mp), `azUtKozbenErintettGyumolcsIsTalalat` (30 kép/mp, a két végpont kívül esik).

- [ ] **4. Profil és feladatválasztó** *(párhuzamos)*. `Sources/BeatCore/PlayerProfile.swift`, `ProfileStore.swift`, `TaskPicker.swift` és tesztjeik a `BeatCoreTests`-ben.
  ```swift
  public struct MoveStats: Codable, Equatable, Sendable { attempts = 0; rate = 0.6 }
  public struct PlayerProfile: Codable, Equatable, Sendable {
      public var reach = 0.75, reaction = 0.6
      public var moves: [String: MoveStats]        // MoveKind.key szerint
      public mutating func record(_ move: MoveKind, hit: Bool)  // rate 0,2-es simítással
      public mutating func blend(reach: Double)                 // 0,3-as simítással
      public mutating func blend(reaction: Double)              // 0,2-es simítással
      public var reachScale: Double   // reach / 0,75, 0,85…1,1 közé szorítva
      public var extraTime: Double    // reaction − 0,6, 0…0,6 közé szorítva
  }
  public struct ProfileStore: Sendable {
      public init(file: URL)
      public func load() -> [String: PlayerProfile]
      public func save(_ profiles: [String: PlayerProfile]) throws
      public func delete() throws
      public static func key(name: String?, player: Int) -> String  // név, vagy "jatekos-1"
  }
  public struct TaskPicker: Sendable {
      public init(adapts: Bool)
      public func weight(_ move: MoveKind, in profile: PlayerProfile) -> Double
      public mutating func pick(from moves: [MoveKind], profile: PlayerProfile, using random: inout SplitMix64) -> MoveKind
  }
  ```
  - Súly: 5 próba alatt 1,0; utána 0,6 + 1,4·max(0, 1 − |rate − 0,6| / 0,4). Kikapcsolva mindenre 1,0.
  - Az éles fájl: `~/Library/Application Support/BeatMotion/profilok.json`. Olvashatatlan fájlt `profilok.hibas.json` néven félretesz, és üres profillal indul.
  - Tesztek: `aMajdnemMenoMozdulatKapjaALegnagyobbSulyt` (2,0), `aBiztosanMenoRitkabb` (0,6), `azIsmeretlenEgyetEr`, `haromszorNemJonUgyanaz` (1000 húzás), `kikapcsolvaMindenEgyforma`, `aHatarokonBelulMarad`, `ugyanabbolAMagbolUgyanaz`, `mentesUtanUgyanaztOlvassa`, `aSerultFajltFelreteszi`.

- [ ] **5. Látvány** *(párhuzamos)*. `Sources/FruitStorm/FruitStage.swift` (színpad, játékosok), `Beach.swift` (helyszín), `FruitArt.swift` (gyümölcsök, felek, lé).
  ```swift
  package struct FruitScene { fruits: [Fruit]; outlines: [Outline?]; trails: [[SIMD2<Double>]]; time: Double; wave: Int }
  package struct FruitStage: View { init(scene: FruitScene, players: Int, isSnapshot: Bool = false) }
  ```
  - Canvas és `TimelineView`, a `DiveStage` mintájára. A sziluett a `PlayerOutlines` körvonala: karcsú, teli, lyuk nélkül.
  - `accessibilityReduceMotion`: álló pálmák, harmadannyi csepp, nincs rázás. Teljes képernyős fényváltás legfeljebb 1,5 másodpercenként egy, lassú átmenettel.
  - `FruitSnapshots.write(to: URL)`: 1920 és 1280 szélességben hullámonként egy kép, egy kaktuszos, egy óriásdinnyés és egy csökkentett mozgású.
  - Teszt: `mindenGyumolcsnekVanRajza`, `aKepekElkeszulnek`. **Kész, ha** a készítő meg is nézte a képeket.

- [ ] **6. Zene és hangok** *(párhuzamos)*. `Sources/FruitStorm/Sound/FruitMusic.swift`, `FruitEffects.swift`, `FruitSound.swift`; teszt: `Tests/BeatMotionTests/FruitSoundTests.swift`.
  - `FruitMusic.loop(wave: Int) -> SoundCanvas` (112 BPM, 8 ütem, varrat nélkül ismételhető), `FruitEffects.canvas(for: FruitCue) -> SoundCanvas`, `@MainActor package final class FruitSound { init(); play(_ cue: FruitCue); wave(_ index: Int); stop() }`.
  - Tesztek: `mindenJelnekVanHangja`, `semmiNemTorzit` (csúcs ≤ 1,0), `aZeneVarratNelkulIsmetlodik`, `aHullamokZenejeKulonbozik`.

- [ ] **7. Játékszabályok** *(a 3. és 4. után)*. `Sources/FruitCore/FruitGame.swift`, `Tests/FruitCoreTests/FruitGameTests.swift`.
  ```swift
  public enum FruitDifficulty: String, CaseIterable, Sendable { case easy, normal, hard } // interval, flight, radius
  public enum FruitEvent: Equatable, Sendable {
      case launched(Int), sliced(Int, player: Int), kicked(Int, player: Int), missed(Int)
      case cactus(player: Int), combo(Int), giantHit(player: Int), giantBurst, waveEnd(Int), finished
  }
  public struct FruitGame {
      public init(stage: StageMap, difficulty: FruitDifficulty, profiles: [PlayerProfile], adapts: Bool, seed: UInt64)
      public mutating func add(_ poses: [BodyPose?], time: Double)
      public var fruits: [Fruit], score: Int, combo: Int, slices: [Int], kicks: [Int]
      public var wave: Int, isWaveRunning: Bool, isFinished: Bool, stars: Int
      public var events: [FruitEvent]           // az utolsó képkockáé
      public var learned: [PlayerProfile]       // a játék végén menthető
  }
  ```
  - Számok a terv táblázataiból. Játékosonként külön ütem fut; a lábas feladat esélye 40%.
  - Célok a játékos helyétől: saját oldal 0,55 m, átnyúló 0,30 m, láb 0,50 m, mind szorozva a `reachScale`-lel, de két játékosnál legfeljebb 0,55 m. Magasság: kéz 0,95 / 1,40 / 1,95; láb 0,20 / 0,50; szórás ±0,08. Két játékosnál a láb célja mindig a külső oldalon van.
  - A repülési idő `flight + extraTime`. Szelnivalót csak kéz, rúgnivalót csak láb talál el.
  - Kaktusz a 2. hullámtól minden 6. kezes feladat helyén, legalább 0,5 m-re a repülő gyümölcsök céljától. Óriásdinnye a hullám 17. másodpercében, 0,7 m sugárral, x = 0, y = 1,7; egyedül két ütés között legalább 0,25 mp teljen el.
  - Profil: célzott játékos a célzott végtaggal → siker; elszalasztva → hiba; más találta el, vagy más végtaggal → nem számít. A `reach` a játék ütéseinek 95. százaléka vízszintesen, a `reaction` a `hittableFrom` óta eltelt idő. `adapts == false` esetén a `learned` azonos a kapottal.
  - Kiesés: 0,5 mp láthatatlanság után a játékos nem kap új feladatot, a repülői `gone` állapotba kerülnek `missed` nélkül. Egy képkocka legfeljebb 0,1 mp-et léptet.
  - Tesztek: `szelesTizPont`, `rugasTizenotPont`, `aHarmadiktolJarARaadas`, `aKaktuszMegszakitjaASorozatot`, `aPontNemMegyNullaAla`, `azElsoHullambanNincsKaktusz`, `azOriasKetJatekostKer`, `egyedulHaromUtesKell`, `ketJatekosnalKivulJonARugnivalo`, `aCelNemVisziOssezOket` (1000 feladat), `akiKimegyNemVeszit`, `aKiesesNemRontjaAProfilt`, `aMegakadasNemUgratjaAHullamot`, `kikapcsolvaNemTanul`, `aFokozatNemValtozik`, `aLabasFeladatokAranya` (35–45%), `nincsHosszuVarakozas` (két feladat között legfeljebb `interval` + 0,1 mp, hullámon belül), `legalabbEgyCsillag`, `ugyanabbolAMagbolUgyanazAJatek`.

- [ ] **8. Összekötés** *(az 5–7. után)*. `Sources/FruitStorm/FruitModel.swift`, `FruitView.swift`, `FruitDemo.swift`; módosul az `AppModel`, `RootView`, `ChooserView`, `BeatMotionApp`, `DemoVideo`, `scripts/demo-video.sh`, `README.md`, `CLAUDE.md`.
  - `FruitModel` a `DiverModel` mintájára; fázisok: start, standing, playing, result, trial, trialDone. Kulcsok: `gyumolcs.jatekosok`, `gyumolcs.fokozat`, `kozos.igazitas` (alapból be). Az eredménynél menti a profilt.
  - Kezdőlap: „Egyéni igazítás” kapcsoló, és „Profilok törlése” megerősítő kérdéssel.
  - Választó: harmadik plakát, 3-as billentyű; `ChooserView(dance:dive:fruit:)`. Új képernyő: `fruit(FruitModel)`.
  - Új kapcsoló: `--fruit-snapshots <mappa>`; a demóvideó új neve `fruit`, 30 másodperc, Annával és Bencével.
  - Tesztek: `aHarmasGombAGyumolcsotNyitja`, `aBeallitasokMegmaradnak`, `aProfilAJatekVegenMentodik` (ideiglenes fájlba), `kikapcsoltIgazitasNemMent`, `kilepeskorLeallAKameraEsAHang`, `aHianyosKapcsoloKettessel`.

- [ ] **9. Kamerapróba.** `Sources/FruitCore/FruitTrial.swift`, a nézet a `FruitView`-ban, `Tests/FruitCoreTests/FruitTrialTests.swift`.
  - `public struct FruitTrial { init(stage: StageMap); mutating add(_ poses: [BodyPose?], time: Double); var step; var result: FruitTrialResult? }`. Lépések: 8 szelés kezenként, 6 rúgás lábanként, 10 mp séta és állás. Egy kérés 3 mp-ig él.
  - Eredmény végtagonként: kért, felismert, legnagyobb sebesség, leghosszabb kiesés; továbbá a téves ütések száma. Mentés: `~/Library/Application Support/Gyumolcsvihar/proba.json`, csak számok.
  - Tesztek: `aJoProbaAtmegy` (≥ 85%, ≤ 1 téves), `aSetaKozbeniUtesTeves`, `aNagySebessegBekerulAzEredmenybe`, `azEredmenybenCsakSzamVan`.

- [ ] **10. Ellenőrzés.** Független átnézés a terv alapján, a hibák javítása, minden teszt, mintaképek és demókockák megnézése, `scripts/build-app.sh`. A játék nem indul el.

**Utána, veletek:** kamerapróba a tévé előtt. Abból állnak be a küszöbök, és akkor döntünk a betanított modellről.
