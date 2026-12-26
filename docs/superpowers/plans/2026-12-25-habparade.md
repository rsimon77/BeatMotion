# Habparádé – építési terv

> **Végrehajtóknak:** kötelező alskill: `superpowers:subagent-driven-development`. A lépések jelölőnégyzettel (`- [ ]`) követhetők.

**Cél:** a negyedik játék: élethű, animált ablakmosás kézzel és lábbal, 1 vagy 2 játékossal.

**Felépítés:** a `FoamCore` tartja az üveg 1 cm-es rácsát és minden szabályt, képernyő nélkül. A `FoamParade` ugyanebből a rácsból rajzol saját Metal-rajzolóval, efölött SwiftUI-ban vannak a játékosok és a feliratok. A minta a `FruitCore` / `FruitStorm` páros, a Metal-résznél a `BubbleDiver/Ocean`.

**Eszközök:** Swift 6, SwiftPM, Swift Testing, Metal, MetalPerformanceShaders, SwiftUI, AVFoundation.

**Terv, amit megvalósít:** [Habparádé – terv](../specs/2026-12-25-habparade-design.md). A végrehajtó mindkettőt olvassa.

**Végrehajtás:** subagentekkel (Sonnet, közepes effort). Két megálló van: a 4. feladat után **tévés próba veletek**, a 7. után **a képek jóváhagyása**. Ezeken csak a te döntéseddel megyünk túl.

| Feladat | Mire vár | Párhuzamosan mehet |
|---|---|---|
| 1, 2, 3, 4 | egymásra, sorban | – |
| 5, majd 6 | tévés próba | a 7. és a 9. mellett |
| 7 | tévés próba | az 5–6. és a 9. mellett |
| 8 | 6. és a képek jóváhagyása | a 9., 11., 12. mellett |
| 9 | 4. | bármivel az 5. után |
| 10 | 6., 8., 9. | a 11., 12. mellett |
| 11, 12 | a képek jóváhagyása | egymás mellett |
| 13, majd 14 | minden előző | – |

A párhuzamos feladatok külön worktree-ben futnak.

## Korlátok

- macOS 15+, külső függőség nélkül. Kép-, hang- és modellfájl sincs, minden kódból készül.
- Minden, amit a játékos lát, magyar. Képen, videón, tesztben Anna és Bence szerepel.
- Kamerakép nem kerül lemezre. A `BeatMotion/zenetar.json` és a `Buborekbuvar/proba.json` érintetlen marad. A tesztek ideiglenes mappába írnak, soha nem az Application Supportba.
- A sziluett karcsú, teli, lyuk nélküli. A pályán nincs emberalak. Villanás és villódzás nincs.
- Előbb a bukó teszt, aztán a kód. Feladatonként egy commit, push nincs. A munkamappában lévő `Resources/AppIcon.icns` és `scripts/make-icon.swift` módosítása nem ide tartozik, commitba nem kerülhet.
- A játékot senki nem indítja el. A lefordított program csak képkészítő kapcsolóval futhat, és csak sikeres build után.
- Hosszak alakméterben, idők másodpercben. Véletlen csak `SplitMix64`-ből.

Minden feladat így zárul: `swift test` teljes egészében zöld, majd commit a feladat fájljaival, a feladat címével.

## Amire figyelni kell

A terv ezekről nem beszél külön, de játék közben a legvalószínűbbek:

1. **Akadozó kamera** (10 kép/mp): ugyanaz a mozdulat ugyanakkora felületet tisztítson, mint 30 kép/mp-nél → `aKepszamNemSzamit` (1. feladat).
2. **Felcserélt vagy kiugró csukló:** ne húzzon csíkot az ablakon át → `aKiugroCsukloNemHuzCsikot` (2.).
3. **A játékos a társa ablaka elé lép:** a kéz ott dolgozik, ahol látszik, az eszköz pedig az ottani szakaszé → `amelyikAblakFolottVanAnnakAzEszkoze` (6.).
4. **Az idő pont szakaszváltáskor vagy a 3 mp-es ráadásban jár le:** az ablak egyszer zárul, egyszer kap pontot → `azIdoLejartaNemPontozKetszer` (6.).
5. **Kilépés az emelkedés vagy a várakozás közben:** a kamera és minden folyamatos hang leáll → `kilepeskorMindenHangElhallgat` (10.).

## Fájlok

| Fájl | Feladata |
|---|---|
| `Sources/BeatCore/StrikeDetector.swift` | a `FruitCore`-ból átköltözik, változatlanul |
| `Sources/FoamCore/Glass.swift` | rács: dörzsölés, lehúzás, csorgás, arányok |
| `Sources/FoamCore/ToolTracker.swift` | testhelyzet → a kezek és lábak útja az üvegen |
| `Sources/FoamCore/FoamTrial.swift` | kamerapróba és naplója |
| `Sources/FoamCore/Pedal.swift` | padlópedál, a próbának és a játéknak is |
| `Sources/FoamCore/FoamRules.swift` | fokozatok, pontok, minden szám egy helyen |
| `Sources/FoamCore/Stain.swift`, `Pane.swift` | foltok; egy játékos ablaka és szakaszai |
| `Sources/FoamCore/FoamGame.swift` | menet: idő, két ablak, meglepetések, pont, hiányzó játékos |
| `Sources/FoamParade/FoamModel.swift`, `FoamView.swift` | képernyők, kamera, mentés |
| `Sources/FoamParade/FoamStage.swift`, `FoamHUD.swift` | jelenet, szerszámok, sziluett; feliratok |
| `Sources/SolidKit/` | közös 3D-alap: hálók, anyagok, mozgásfüggvények, árnyalók (a Gyümölcsvihar tájai is ezt használják) |
| `Sources/FoamParade/Glass/` | `GlassPipeline` és `GlassRenderer`, `GlassShaders`, `GlassScene`, `GlassView`, `Facade` |
| `Sources/FoamParade/FoamShowcase.swift` | a kezdőlap háttere: a szobák sorban, habbal és lehúzással váltva |
| `Sources/FoamParade/Rooms/` | `Room.swift` és szobánként egy fájl |
| `Sources/FoamParade/Sound/` | `FoamCue`, `FoamEffects`, `FoamMusic`, `FoamSound` |
| `Sources/FoamParade/FoamDemo.swift`, `Snapshots.swift` | demóvideó, mintaképek |

---

### 1. feladat: Váz és üvegrács

**Fájlok:** `Package.swift`; `StrikeDetector.swift` és tesztje átköltözik a `BeatCore`, illetve `BeatCoreTests` mappába; új: `Glass.swift`, `Tests/FoamCoreTests/GlassTests.swift`.

**Ad:**
```swift
/// Egy rácspont: x kosz, y oldottság, z hab, w víz; mind 0…1.
public typealias GlassCell = SIMD4<Float>
/// A lehúzó éle: a közepe és az él irányának egységvektora.
public struct Blade: Equatable, Sendable { public var center: SIMD2<Double>, across: SIMD2<Double> }
public struct Drip: Sendable { public var position: SIMD2<Double>, speed: Double, size: Double }

public struct Glass: Sendable {
    public static let cell = 0.01, step = 1.0 / 60
    public let origin: SIMD2<Double>, size: SIMD2<Double>, columns: Int, rows: Int  // origin: bal alsó sarok
    public private(set) var cells: [GlassCell]        // soronként, alulról
    public private(set) var drips: [Drip]             // legfeljebb 60
    public init(origin: SIMD2<Double>, size: SIMD2<Double>, seed: UInt64)
    public mutating func rub(from: SIMD2<Double>, to: SIMD2<Double>, width: Double, strength: Double = 1)
    @discardableResult
    public mutating func pull(from: Blade, to: Blade, width: Double) -> Int   // újonnan tiszta pontok száma
    public mutating func cap(_ center: SIMD2<Double>, radius: Double, loosened: Float) // el nem készült folt
    public mutating func advance()                    // egy 1/60 mp-es lépés
    public mutating func coverWithFoam()              // mindenhol oldottság 1, hab 1
    public mutating func rinse()                      // kosz, hab, víz 0
    public var foamedShare: Double, wipedShare: Double, streakShare: Double { get }
    public subscript(_ point: SIMD2<Double>) -> GlassCell? { get }
}
```

**Döntések:**
- Kezdéskor a kosz 0,55–1,0, magból számolt foltos zaj; a többi 0.
- `rub`: egy rácspont érintkezése = a `from`–`to` szakasz azon részének **hossza**, amely a ponttól `width / 2`-n belül van. Ettől független az eredmény a képszámtól. Hab += érintkezés · strength / 0,10; oldottság += érintkezés · strength / 0,15; mindkettő legfeljebb 1.
- `pull`: a két él végpontjai közti négyszöget járja be. Ott kosz ·= 1 − oldottság, hab = 0, víz = 0.
- **Vízcsík:** az él két végén 3 cm-en a víz 0,6 lesz, de csak ahol a kifelé következő 3 cm még habos (hab ≥ 0,1). Így az átfedő húzás eltünteti a csíkot, és nem hagy újat a tiszta oldalon.
- `advance`: a hab 1 cm/s-mal csúszik, de tisztára törölt pontra soha. Csepp 0,5 fölötti víznél indul, 0,15–0,4 m/s, kanyarog, összeolvad; a nyoma legfeljebb 0,3 víz, és 6 mp alatt felszárad.
- Arányok: habos = oldottság ≥ 0,9; tiszta = kosz < 0,1 és hab < 0,1; csík = víz ≥ 0,5. Az oldottság nem csökken, tehát a habos arány sem.

**Lépések:**
- [x] A két új target (`FoamCore` → BeatCore; `FoamParade` → BeatCore, FoamCore, MotionKit) és a `FoamCoreTests` felvétele; a `BeatMotion` és a `BeatMotionTests` is függ tőlük. A `StrikeDetector` átköltöztetése `git mv`-vel, az importok javítása. `swift test`: minden eddigi teszt zöld.
- [x] Bukó tesztek, 1,4 × 1,9 m-es üvegen:
  - `egySzivacsvonasBehaboz`: 1 m-es vízszintes vonás 0,30 m-es szivaccsal; a vonás közepén hab == 1 és oldottság == 1, 0,2 m-rel fölötte mindkettő 0.
  - `aKepszamNemSzamit`: ugyanaz a vonás 1, 5 és 30 szakaszban; a rácspontok eltérése ≤ 0,001.
  - `felMeterEgyKepkockaAlattIsFolytonos`: egyetlen 0,5 m-es `pull` behabozott üvegen; a sáv minden belső pontja tiszta.
  - `aLehuzoCsakAzOldottKosztViszi`: behabozatlan üvegen a kosz nem változik; `coverWithFoam` után 0.
  - `azAtfedoHuzasFelszediACsikot`: egy húzás után `streakShare > 0`; egymást 5 cm-rel átfedő húzásokkal a teljes üvegen `streakShare == 0` és `wipedShare == 1`.
  - `aCsorgasNemRontjaATisztat`: félig lehúzott üvegen 10 mp `advance` után `wipedShare` nem csökkent.
  - `aNyomHatMasodpercAlattFelszarad`, `legfeljebbHatvanCsepp`, `ugyanabbolAMagbolUgyanazAzUveg`, `azUvegenKivuliMozdulatNemSzamit` (nem omlik össze, a rács nem változik).
- [x] `swift test --filter GlassTests`: bukik, mert nincs `Glass`.
- [x] Megvalósítás, zöld, teljes tesztkör, commit.

### 2. feladat: Szerszámkövetés

**Fájlok:** `ToolTracker.swift`, `Tests/FoamCoreTests/ToolTrackerTests.swift`.

**Használja:** `StageMap.limbs(of:player:)`, `StageMap.root(of:player:)`, `HandTracker.update(_:)`.

**Ad:**
```swift
public struct ToolMove: Sendable {
    public let player: Int, limb: Limb
    public let from: Blade, to: Blade      // a szivacs csak a center-t használja
    public let isTouching: Bool            // lelógó kéznél hamis
    public let time: Double
    public var path: Double                // a két közép távolsága
}
public struct ToolTracker: Sendable {
    public init(stage: StageMap)
    /// Játékosonként a követett testhelyzet; a 2. hívástól adja a szakaszokat.
    public mutating func add(_ poses: [BodyPose?], time: Double) -> [ToolMove]
    public private(set) var tracked: [BodyPose?]
    /// A szerszám mostani helye, a rajzhoz; `nil`, ha a végtag nem látszik.
    public func tool(_ limb: Limb, of player: Int) -> (blade: Blade, isTouching: Bool)?
}
```

**Döntések:**
- Játékosonként egy `HandTracker`. Ha a végtag 0,25 mp-nél tovább hiányzik, a következő pont új útkezdet, nem szakasz.
- **Lelógó kéz:** a tenyér a csípő alatt több mint 0,1 m-rel, vízszintesen 0,35 m-en belül, **és** (a testhez mért sebessége < 0,3 m/s **vagy** a csípő oldalsebessége > 0,3 m/s). Sebességablak: 0,12 mp.
- Az él merőleges az utolsó 0,05 m elmozdulás irányára; amíg nincs ennyi, vízszintes. Az él iránya 180°-os átfordulásnál nem cserél véget, különben a négyszög önmagát metszené.
- Lábnál nincs lelógás-szabály; hogy meddig mos, azt az ablak dönti el.

**Lépések:**
- [x] Bukó tesztek, a `StrikeDetectorTests` testkészítőjének mintájára, 30 kép/mp:
  - `aMozgoKezUtjaHezagNelkuli` (egymás utáni szakaszok végei azonosak), `aLelogoKezNemEr`, `jarasKozbenLengoKarNemEr` (oldalra 1 m/s, a kéz ±0,15 m-t leng 1 m/s-mal), `guggolvaAzAlsoSavbanEr` (0,6 m/s-os kézmozgás álló csípővel), `aFejFolottiNyugvoKezIsEr`.
  - `aKetTizedesKiesestAthidalja`, `hosszuKiesesUtanUjUtIndul`.
  - `aKiugroCsukloNemHuzCsikot`: egyetlen képkockán 1,5 m-re ugró csukló; az összes út < 0,1 m.
  - `azElMerolegesAMozgasra`, `odaVisszaAzElNemFordulAt`.
- [x] Futtatás: bukik. Megvalósítás, zöld, teljes tesztkör, commit.

### 3. feladat: Kamerapróba szabályai

**Fájlok:** `FoamTrial.swift`, `Tests/FoamCoreTests/FoamTrialTests.swift`. Minta: `FruitTrial.swift`.

**Ad:**
```swift
public struct FoamTrial {
    public enum Step: Equatable, Sendable {
        case ready(Limb), follow(Limb, guide: SIMD2<Double>), pedal(index: Int, side: Double), still(remaining: Double), done
    }
    public init(stage: StageMap)
    public mutating func add(_ poses: [BodyPose?], time: Double)
    public var step: Step { get }
    public private(set) var glass: Glass, tools: ToolTracker, unseen: Double
    public private(set) var result: FoamTrialResult?
}
public struct FoamTrialResult: Codable, Equatable, Sendable {
    public var offset: Double?, coverage: Double, pedals: Int, idleArea: Double, latency: Double?
    public var isOffsetGood, isCoverageGood, arePedalsGood, isIdleGood, isLatencyGood, isGood: Bool { get }
}
public enum FoamTrialLog {
    public static let defaultFile: URL       // …/Application Support/Habparade/proba.json
    public static func append(_ result: FoamTrialResult, to file: URL) throws
}
```

**Döntések:** 9 mp hullámvonal bal, 9 mp jobb kézzel (y = 1,3 ± 0,35 m, 0,45 m/s, a játékostól legfeljebb 0,55 m-re, oda-vissza, éles forduló nélkül), 6 pedál felváltva x = ±0,85, y = 0,10, sugár 0,22, egyenként legfeljebb 2 mp, majd 10 mp állás. Vezetésenként, a pedálok és az állás előtt 1,5 mp felkészülés, ez nem számít a 40 mp-be. A pedál akkor számít újra, ha a láb legalább 0,1 m-rel elhagyta. Határok: eltérés középértéke ≤ 0,12 m, lefedettség ≥ 0,85, pedál ≥ 5, véletlen felület ≤ 0,10 m², késés ≤ 0,12 mp. A késést a modell tölti ki (4. feladat). Az óra csak látható játékosnál jár.

**Lépések:**
- [x] Bukó tesztek: `aPontosKezAtmegy`, `aKesoKezEltereseLatszik` (0,2 m-rel lemaradó kéz: `isOffsetGood == false`), `hatPedalbolOtEleg`, `aRajtaAlloLabEgyszerSzamit`, `alloKezzelNincsVeletlenFelulet`, `kiesesKozbenAllAzOra`, `azEredmenybenCsakSzamVan` (a JSON-ban nincs név és pont), `aNaploHozzafuz` (ideiglenes fájl).
- [x] Futtatás: bukik. Megvalósítás, zöld, teljes tesztkör, commit.

### 4. feladat: Próbaképernyő az appban

**Fájlok:** `FoamModel.swift`, `FoamView.swift`, `Snapshots.swift` a `FoamParade`-ban; módosul: `AppModel.swift`, `ChooserView.swift`, `BeatMotionApp.swift`, `UI/Snapshots.swift`. Teszt: `FoamModelTests.swift`, `ChooserTests.swift`.

**Ad:**
```swift
@MainActor @Observable package final class FoamModel {
    enum Phase { case start, standing([Double]), trial(FoamTrial), trialDone(FoamTrialResult) }  // a 10. feladat bővíti
    package init(camera: CameraController, cameraID: String? = nil, names: [String] = [], defaults: UserDefaults? = .standard,
                 store: ProfileStore = ProfileStore(file: ProfileStore.defaultFile), trialFile: URL = FoamTrialLog.defaultFile)
    package func enter(); func startTrial(); func frame(_ found: [BodyPose], _ time: Double); func backToStart(); package func close()
}
package struct FoamView: View { package init(model: FoamModel, leave: @escaping () -> Void) }
package struct FoamPoster: View
```

- A `FruitModel` beállási és próbamenetét követi. A próba rajza egyszerű `Canvas`: üveg, tisztított sáv, vezetőpont, szerszám, sziluett. A kezdőlapon egyelőre csak a **Kamerapróba** gomb él; mellette ez áll: „A játék még készül.” A próbán még nincs hang (9. feladat).
- A késés a kirajzoláskor mért `CACurrentMediaTime() − pose.time` középértéke, ahogy a `DiverModel` csinálja.
- Választó: `ChooserView(dance:dive:fruit:foam:)`, negyedik plakát „Habparádé”, „Mossátok csillogóra az ablakokat!”, `4`-es billentyű. Négy plakátnál a címnek 1280 pontos szélességben is egy sorban, vágás nélkül kell elférnie. `AppModel.foam()`, `case foam(FoamModel)`; a névsorrend a `fruit()` szerinti.
- Kapcsoló: `Command.foamSnapshots(String)` ← `--foam-snapshots <mappa>`.

**Lépések:**
- [x] Bukó tesztek: `aNegyesGombAHabparadetNyitja`, `aBeallasUtanJonAProba`, `aProbaEredmenyeMentodik` (ideiglenes fájl), `kilepeskorLeallAKamera`, `aHabKapcsoloMappatKer` (mappa nélkül `.unknown`).
- [x] Megvalósítás, zöld, teljes tesztkör.
- [x] `swift build -c release`, majd a programmal `--foam-snapshots` és `--ui-snapshots … 1920`: a választó, a próba három lépése és az eredmény képét **meg kell nézni**. `scripts/build-app.sh`. Commit.

> ### Megálló: tévés próba
> Te indítod el, és mindkét gyerek végigcsinálja a kamerapróbát. A `proba.json` alapján döntünk. Ha valami nem elég jó, előbb a szerszám szélességén, a lelógó kéz határain és a pedál sugarán állítunk, és újra próbálunk.

### 5. feladat: Ablak, szakaszok, foltok

**Fájlok:** `FoamRules.swift`, `Stain.swift`, `Pane.swift`, `Tests/FoamCoreTests/PaneTests.swift`.

**Ad:**
```swift
public enum FoamDifficulty: String, CaseIterable, Sendable { case easy, normal, hard }
// sponge 0,34/0,30/0,26 · squeegee 0,42/0,36/0,30 · needed 0,85/0,90/0,94 · stains 2/3/4
// time(players: 2) 60/50/40 · time(players: 1) 80/68/56
public enum StainKind: String, CaseIterable, Sendable { case mud, web, dropping, sticker }
public struct Stain: Identifiable, Sendable {
    public let id: Int, kind: StainKind, center: SIMD2<Double>, radius: Double, peel: SIMD2<Double>
    public internal(set) var progress: Double      // 0…1
    public var isDone: Bool
}
public enum PaneEvent: Equatable, Sendable { case stainDone(StainKind), foamed, wiped(streakFree: Bool), sponge(refilled: Bool) }
public struct Pane: Sendable {
    public enum Stage: Equatable, Sendable { case foam, wipe, waiting, rinsed }
    public init(center: Double, width: Double, difficulty: FoamDifficulty, window: Int, hasFeet: Bool,
                profile: PlayerProfile, adapts: Bool, seed: UInt64)
    public private(set) var glass: Glass, stains: [Stain], stage: Stage
    public private(set) var wetness: Double        // 1 tele, 0 száraz
    public var cleanliness: Double { get }         // waiting-ben 1, különben habos/2 + tiszta/2
    public mutating func add(_ moves: [ToolMove], strikes: [Strike], elapsed: Double) -> [PaneEvent]
    public mutating func refill(); public mutating func drop(at: SIMD2<Double>); public mutating func rinse()
}
```

**Döntések:**
- Az üveg y = 0,30-tól 2,20-ig ér. Két játékosnál a szélesség 1,4 · min(1, `reachScale`), egyedül 2,2 · `reachScale`; kikapcsolt igazításnál szorzó nélkül.
- **Foltok:** sár 0,6 m, madárpötty 0,9 m érintkezés a közepén, utóbbihoz legalább két, 90°-nál nagyobb irányváltás; pókháló egy kézi `Strike` a sugarán belül; matrica: kéz 0,12 m-en belül 0,3 mp-ig, majd 0,4 m elmozdulás a `peel` irányában, ±45°. Sugár: sár és pötty 0,12, háló 0,20, matrica 0,14. Pókháló a két felső sarok egyikében. Az ablakszám szerint engedett fajták: 1.: sár, háló; 2.: + pötty; 3.–4.: + matrica.
- A sár, a pötty és a matrica helye: `TaskPicker` a kezes `MoveKind`-okból; x = ±0,55 saját, ±0,30 átnyúló; y = 0,95 / 1,40 / 1,95, szórás ±0,08. Két folt középpontja legalább 0,35 m-re van egymástól. Kész foltig alatta az oldottság legfeljebb 0,5.
- **foam → wipe:** `foamedShare ≥ needed` és minden folt kész; ekkor `coverWithFoam()`.
- **wipe → waiting:** `wipedShare ≥ needed`, és a csík ≤ 5% vagy eltelt 3 mp. Csíkmentes, ha ekkor a csík ≤ 5%.
- Szivacs: a két kéz és a láb közös 8 m-e; szárazon `strength` 0,4. A `refill` vízsugara 1,0 m széles sávban teljes habot ad az üveg közepén.
- Láb csak y < 0,60-nál dolgozik, 0,24 m széles kefével, minden fokozaton: `foam` alatt `rub`, `wipe` alatt `pull`. Ha `hasFeet == false`: nem szárad, és az alsó sáv szakaszonként magától kész.

**Megvalósítás közben eldöntve:**
- A `window` 1-től számol. Az ablak szélességét a `Pane.width(players:profile:adapts:)` adja, ezt kell az `init`-nek átadni.
- A pedál vízsugara csak látható habot ad (`z = 1`), a koszt a kéznek kell feloldania. Különben egyetlen taposás az ablak 70%-át megoldaná. Lehúzás közben csak a szivacsot tölti fel.
- A matricát a `corner` pontján kell megfogni. Rossz irányba 0,12 m-nél messzebb húzva, vagy 0,25 mp-nél hosszabb kiesés után kicsúszik a kézből, és elölről kell kezdeni.
- A szivacsot csak az üvegen megtett út szárítja, és csak a `foam` szakaszban. A foltokat láb nem tisztítja.
- A `rinse()` maga rögzíti az addigi tisztaságot, többször hívva sem változik.
- A 6. feladatnak kell: a `Pane` még nem mondja meg, ki hány m²-t törölt (`washed`); a `Glass.pull` visszatérési értékéből kell továbbadni.

**Lépések:**
- [x] Bukó tesztek: `aSzakaszokSorbanJonnek`, `foltNelkulNemLepTovabb`, `aHabBefutAMaradekra` (váltáskor `foamedShare == 1`), `aLehuzoMindenholTisztit`, `aSarHatvanCentitKer`, `aPottyIranyvaltastKer`, `aHalotSuhintasViszi`, `aMatricaCsakAzIranybanValikLe`, `aSzarazSzivacsIsHaboz`, `aPedalUjratolti`, `aCsikraHaromMasodpercJar`, `lathatatlanBokavalIsVegigmegy`, `aLabCsakAzAlsoSavotMossa`, `aFoltokNemErnekOssze` (1000 mag), `azElsoAblakbanNincsMatrica`, `ketJatekosnalAzAblakNemSzelesebb`.
- [x] Futtatás: bukik. Megvalósítás, zöld, teljes tesztkör, commit.

### 6. feladat: A menet

**Fájlok:** `FoamGame.swift`, `Tests/FoamCoreTests/FoamGameTests.swift`.

**Ad:**
```swift
public enum FoamEvent: Equatable, Sendable {
    case pane(player: Int, PaneEvent), pedal(player: Int), bubble(player: Int)
    case pigeonLanded(player: Int), pigeonLeft(player: Int, chased: Bool)
    case gustWarning, ducked(player: Int), gustOver
    case bigPull(player: Int), together, windowDone(Int), rise(to: Int), finished
}
public struct FoamGame {
    public enum Phase: Equatable, Sendable { case washing, bigPull(since: Double), rising(since: Double), finished }
    public struct Pigeon: Equatable, Sendable { public let player: Int, position: SIMD2<Double>, since: Double }
    public struct Bubble: Identifiable, Sendable { public let id: Int, player: Int, radius: Double, isLow: Bool; public var position: SIMD2<Double> }
    public init(stage: StageMap, hasLegs: [Bool], difficulty: FoamDifficulty, profiles: [PlayerProfile], adapts: Bool, seed: UInt64)
    public mutating func add(_ poses: [BodyPose?], time: Double)
    public let stage: StageMap
    public private(set) var time: Double, phase: Phase, window: Int, panes: [Pane], tools: ToolTracker
    public private(set) var remaining: Double, score: Int, washed: [Double]        // m² játékosonként
    public private(set) var pigeon: Pigeon?, bubbles: [Bubble], gust: Double?      // a széllökés kezdete
    public private(set) var isPaused: Bool, events: [FoamEvent], learned: [PlayerProfile]
    public let rooms: [Int]                                                        // négy különböző, 0…5
    public var stars: Int { get }
}
```

**Döntések (a számok a terv táblázataiból):**
- Egy képkocka legfeljebb 0,1 mp-et léptet; az üveg ebből 1/60-os lépéseket kap, a maradékot továbbviszi.
- **Melyik ablak:** a szakasz azé az ablaké, amelyik fölött a szerszám közepe van. A `washed` azé, aki törölte.
- **Idő:** közös; akkor fut, ha van `foam` vagy `wipe` szakaszú ablak, mindenki látszik, és nincs széllökés. Lejártakor előbb a tisztaság rögzül, aztán `rinse()`, és `bigPull` nélkül `rising`.
- **bigPull:** ha minden ablak `waiting`. Mindkét kéz > 1,7 m, majd 2 mp-en belül mindkettő < 0,9 m; 5 mp a határ. Utána 3 mp `rising`, a negyedik ablak után `finished`.
- **Pont:** kész ablak 500, folt 50, csíkmentes 100, nagy lehúzás 100 fejenként, ketten 1,5 mp-en belül +100, megmaradt másodperc 5, buborék 5, galamb 30, guggolás 50.
- **Csillag:** a rögzített tisztaságok átlaga: ≥ 0,95 → 3, ≥ 0,75 → 2, különben, és ha nincs mit átlagolni, 1.
- **Galamb:** a 2. ablaktól, ablakonként legfeljebb egy, olyan `foam` szakaszú ablakon, ahol `foamedShare ≤ 0,6`; 0,35 m-en belüli kézi `Strike` hessegeti el; 4 mp után `drop(at:)`. Szakaszváltáskor pötty nélkül elszáll.
- **Szélroham:** a 3. ablak 12. másodperce után, amint nincs galamb. 1,5 mp figyelmeztetés, majd legfeljebb 3 mp alatt 1 mp-ig a csípő ≥ 0,25 m-rel az alapmagassága alatt.
- **Buborék:** `waiting` ablaknál az első legfeljebb 1 mp múlva, aztán 0,8 mp-enként, y 0,9–2,0; `wipe` alatt 5 mp-enként egy alacsony, y = 0,25, a külső oldalon, 0,85 m-re. Élettartam 4 mp, sugár 0,14. Kihagyva nem történik semmi.
- **Pedál:** x = ±0,85 a játékos helyétől a külső oldalon, egyedül mindkettőn; y = 0,10, sugár 0,22; újra csak 0,1 m eltávolodás után.
- **Hiányzó:** 0,5 mp után nincs szerszáma és új feladata, az idő áll. 20 mp után, ha a társa látszik: `rinse()`, az ablak kimarad az átlagból és a pontból, a `bigPull` nem várja; a következő ablaktól újra játszik. Ha senki sem látszik, `isPaused`, és semmi nem halad.
- **Profil:** csak a `reach` frissül, a `FruitGame` módján (a kézmozgások vízszintes távolságának 95. százaléka); `moves` és `reaction` nem változik. `adapts == false` esetén a `learned` azonos a kapottal.

**Lépések:**
- [x] Tesztsegéd: bábu, amely a szabályos testhelyzetekkel végigmossa az ablakát (előbb szivacs-, aztán lehúzósávok, foltonként a kellő mozdulat). A 13. feladat demója is erre épül, ezért a `FoamCore/FoamPuppet.swift` fájlba kerül: `public struct FoamPuppet { init(stage: StageMap, space: BodySpace, player: Int, speed: Double); mutating func pose(for game: FoamGame, time: Double) -> BodyPose }`.
- [x] Bukó tesztek:
  - Menet: `negyAblakUtanVege`, `aBabuHaromCsillagotKap` (1 és 2 játékos, mindhárom fokozat, 1 m/s-os kéz; egyben azt is igazolja, hogy az idő elég), `akiCsakAllAzIsVegigjut` (1 csillag), `azIdoLejartaUtanTovabbmegy`, `azIdoLejartaNemPontozKetszer`, `aFokozatNemValtozik`, `ugyanabbolAMagbolUgyanazAJatek`, `negyKulonbozoSzoba`.
  - Két játékos: `aKetAblakFuggetlen`, `aNagyLehuzasMegvarjaAMasikat`, `akiVegzettEgyMasodpercenBelulBuborekotKap`, `amelyikAblakFolottVanAnnakAzEszkoze`, `azEgyuttesHuzasRaadastEr`.
  - Pont: `aPontokATervSzerintiek` (tételenként), `aCsillagokHatarai` (0,749 → 1; 0,75 → 2; 0,95 → 3).
  - Meglepetés: `aGalambElhessegetheto`, `aGalambPottyotHagy`, `lehuzasKozbenNincsGalamb`, `aSzelrohamAGuggolasertPontotAd`, `aSzelNemBuntet`.
  - Kiesés: `akiKimegyNemVeszit`, `huszMasodpercUtanMegtisztulAzAblaka`, `visszaterveFolytatja`, `uresSzobaElottAll` (10 percnyi üres képkocka), `felMasodpercAkadasNemUgrat`.
  - Profil: `csakAKinyulastTanulja`, `kikapcsolvaNemTanul`.
- [x] Futtatás: bukik. Megvalósítás, zöld, teljes tesztkör, commit.

**Megvalósítás közben eldőlt:** a `window` 0-tól számol, és az emelkedés felénél vált (`hasRisen`): onnan már az új, koszos ablak érkezik, de mosni csak a végén lehet. A galamb a játékos helyétől 0,35 m-re ül, és 0,95 m magasra pottyant. A 20 mp-es kiesés csak addig számít, amíg a társ látszik. A szél feltartja a nagy lehúzást, alatta víz csorog az üvegen.

### 7. feladat: Élethű üveg, ház és a macskás nappali

> **Sorrendcsere (2026. 12. 26., kérésre):** a hátterek előre kerültek, a 7., 11. és 12. feladat képi része az 5. és 6. előtt készült el, minden szoba gegekkel. A foltok (`stains`), a csöpögő cseppek és a szerszámok rajza az 5. feladat után jön, mert a `Stain` ott születik. A `Room` végleges felülete: `parts()`, `look`, `pose(_ moment: RoomMoment)`; a pillanatból mindig ugyanaz a kép lesz.

**Fájlok:** `Glass/*`, `Rooms/Room.swift`, `Rooms/LivingRoom.swift`, `Snapshots.swift`; teszt: `Tests/BeatMotionTests/GlassRendererTests.swift`.

**Ad:**
```swift
package struct GlassScene {
    package struct Pane { package var glass: Glass; package var stains: [Stain] }
    package var panes: [Pane], tools: [ToolLook], room: RoomKind, daylight: Double   // 0 reggel … 3 este
    package var viewpoint: Double      // a játékosok átlagos x-e, a szoba mélységéhez
    package var lift: Double           // emelkedés 0…1
    package var party: Double, time: Double, isCalm: Bool
}
package struct ToolLook { var kind: Kind /* sponge, squeegee, brush, wideSqueegee */; var blade: Blade; var velocity: SIMD2<Double>; var width: Double; var isTouching: Bool }
package enum RoomKind: Int, CaseIterable, Sendable { case bakery, livingRoom, aquarium, toyShop, museum, rehearsal }
protocol Room { static var look: RoomLook { get }; static func parts() -> [SolidPart]; static func pose(_ now: RoomMoment) -> [SolidInstance] }
@MainActor final class GlassRenderer {
    init?(pipeline: GlassPipeline)
    func encode(_ scene: GlassScene, players: Int, into: any MTLTexture) -> (any MTLCommandBuffer)?
    static func image(_ scene: GlassScene, players: Int, width: Int, height: Int) -> (image: CGImage, gpu: Double)?
}
package struct FoamViewport { init(size: CGSize, players: Int); func point(_ p: SIMD2<Double>) -> CGPoint }  // 3,35 m magas kép, 0,36 m a padló alatt
```

**Döntések, menetenként:**
1. **Árnyéktérkép:** egy fényforrás, 2048², lágy szélű.
2. **Szoba:** 3D-s háló, fizikai alapú anyagok (szín, érdesség, fémesség), árnyék, sarkok sötétedése; 4× MSAA, `rgba16Float`. A nézőpont a `viewpoint` 25%-ával mozdul.
3. **Homály:** a szobakép fele, negyede, nyolcada méretű elmosott változatai.
4. **Üveg:** a rács `rgba32Float` textúrából, köbös simítással, a széleken finom zajjal, hogy a pontok ne látsszanak. A kosz és a hab vastagsága választja a homályt. A hab és a víz magasságából felületi irány lesz; ez adja a fénytörést, a csillanást és a cseppekben a fejjel lefelé látszó képet. A tiszta üvegen az ég és a szemközti házak tükröződnek, laposabb szögben erősebben.
5. **Hab:** három méretű, magból számolt buborékréteg, fényes peremmel, lassan pattanva. A szivacs előtt feltorlódik.
6. **Szerszámok és foltok**, vetett árnyékkal az üvegre; a gumi a mozgással ellentétesen hajlik.
7. **Homlokzat:** tégla, fém keret, korlát, kötelek, alul az utca.
8. **Végső kép:** visszafogott ragyogás, színleképezés, enyhe szemcse. A szemcse áll, nem villódzik.

Az árnyalóforrás Swift-szöveg, mint az `oceanShaderSource`. A cellák feltöltése három, felváltva használt pufferből megy. Ha nincs Metal, álló színátmenetes háttér látszik, és a játék akkor is játszható.

A macska szeme és mancsa a `hand` felé fordul, legfeljebb 1,5 m/s-mal; `party`-nál feláll és dorombol.

**Lépések:**
- [x] Bukó tesztek (Metal nélküli gépen kimaradnak): `azArnyalokLefordulnak`; `aTisztaUvegElesebb` (ugyanaz a jelenet koszosan és tisztán: a tiszta kép szomszédos képpontjai közti átlagos eltérés legalább kétszeres); `aHabVilagosit`; `aRacsHelyenVanAKep` (egyetlen tiszta sáv képernyőhelye a `FoamViewport` szerint, ≤ 3 képpont eltéréssel); `ugyanazAzIdoUgyanazAKep`; `csokkentettMozgasnalANezopontAll`.
- [x] Megvalósítás, zöld, teljes tesztkör.
- [x] `--foam-snapshots`: koszos, félig habos, habos, félig lehúzott, csorgó, tiszta; 1920 és 1280 szélességben, egy és két ablakkal. A készítő **megnézi, és addig javít**, amíg a terv „Kép: mitől élethű” részének minden pontja felismerhető a képen.
- [x] GPU-idő 1920×1080-ban, két ablakkal, 60 csepppel: ≤ 12 ms. Commit.

> ### Megálló: képek
> Megkapod a mintaképeket, és te mondod meg, elég élethű-e. Itt még olcsó változtatni. Az 5–6. feladat ettől függetlenül haladhat.

> **Elkészült (2026. 12. 26.):** a foltok, cseppek, szerszámok, a galamb és a pedálok 3D-s hálóból vagy az üvegre vetített rajzból készülnek (`Glass/Props.swift`, `PropShaders.swift`). A házfal emeletenként (6,8 m) ismétlődik, ezért az emelkedés folytonos. A kamerapróba is ugyanezt a szivacsot és pedált mutatja.

### 8. feladat: Játékosok, élő rajz, feliratok

**Fájlok:** `FoamStage.swift`, `FoamHUD.swift`, `Glass/GlassView.swift`; teszt: `FoamStageTests.swift`.

**Ad:**
```swift
package struct FoamScene { package var glass: GlassScene, outlines: [Outline?], bubbles: [FoamGame.Bubble], pigeon: FoamGame.Pigeon?, gust: Double?, leftPlayer: Int
    package init(_ game: FoamGame, poses: [BodyPose?], outlines: [Outline?], time: Double) }
package struct FoamStage: View { package init(scene: FoamScene, players: Int, isSnapshot: Bool = false) }
struct FoamHUD: View { init(game: FoamGame, name: @escaping (Int) -> String?) }
```

- `GlassView`: `MTKView` a `MetalOcean` mintájára, `RenderQuality`-vel, 60 kép/mp.
- A sziluett a hurkok egyesítése: 60%-os kitöltés, teljesen fedő körvonal, világító kesztyű és papucs, a játékos színe `Theme.violet` / `Theme.turquoise`.
- Galamb, szappanbuborék, pedál, kötélkilengés: `Canvas`. A kilengés legfeljebb 2°, csökkentett mozgásnál 0.
- Feliratok: emelet, pont, csillag, egy közös idősáv, játékosonként „Habozz!”, „Húzd le!”, „Szép munka!”, „Kezek fel, aztán húzd le!”, a szélnél „Guggolj!” és lefelé nyíl. Száraz szivacsnál „Taposs a pedálra!”. 80%-tól a hiányzó pontok 2 mp-es, lágy csillanása.

**Lépések:**
- [x] Bukó tesztek: `mindenKiferAKepernyon` (1920×1080, 1280×720, 1200×1100; a külső pedál is), `aSziluettbenNincsLyuk`, `aSzerszamAKezHelyenVan`, `mindenSzakasznakVanFelirata`, `aBalJatekosBalOldalonVan`.
- [x] Megvalósítás, zöld, mintaképek megnézése 1 és 2 játékossal, csökkentett mozgással is. Teljes tesztkör, commit.

> **Elkészült (2026. 12. 26.):** a jelenetet a `FoamShow` követi (`FoamGameStage.swift`), a feliratok a `FoamHUD.swift`-ben vannak. A galamb, a pedál és a kötelek 3D-sek, nem `Canvas`-rajzok. A galambot leszállás közben (0,7 mp) még nem lehet elhessegetni, különben a mosó kéz észrevétlenül elzavarná.

### 9. feladat: Zene és hangok

**Fájlok:** `Sound/*`; teszt: `FoamSoundTests.swift`. Minta: a `FruitStorm/Sound`.

**Ad:**
```swift
package enum FoamCue: CaseIterable, Sendable { case pedal, stain, peel, web, pigeon, wind, bubble, foamed, wiped, bigPull, rise, finish }
package enum FoamLoop: CaseIterable, Sendable { case sponge, squeak, water }
@MainActor package protocol FoamAudio: AnyObject { func play(_ cue: FoamCue); func loop(_ loop: FoamLoop, level: Float); func window(_ index: Int); func stop() }
@MainActor package final class FoamSound: FoamAudio
```

- Hangerő: 0 alatta 0,1 m/s-nak, 1,2 m/s-nál teljes; 80 ms-os simítás. A nyikorgás 3,5 kHz fölött vágott, csúcsa legfeljebb 0,25.
- Zene: 104 BPM, 8 ütem, négy változat, mindegyikben eggyel több hangszer. Ablakváltáskor átúsztat.

**Lépések:**
- [x] Bukó tesztek: `mindenJelnekVanHangja`, `semmiNemTorzit` (csúcs ≤ 1), `aHurkokVarratNelkuliek`, `aNyikorgasNemBanto` (3,5 kHz fölötti energia < 5%), `alloKeznelCsend`, `azAblakokZenejeKulonbozik`.
- [x] Futtatás: bukik. Megvalósítás, zöld, teljes tesztkör, commit.

### 10. feladat: Összekötés *(a 6., 8. és 9. után)*

**Fájlok:** `FoamModel.swift`, `FoamView.swift`; teszt: `FoamModelTests.swift`.

- Új fázisok: `playing(FoamGame)`, `result(FoamGame)`. A `frame` és a `scene(now:)` a `FruitModel` mintájára; két képkocka között a rajz legfeljebb 0,1 mp-et fut előre.
- Kulcsok: `hab.jatekosok`, `hab.fokozat`, `hab.jatekos`; közös: `kozos.igazitas`. A profil csak végigjátszott menet után mentődik, a többi játék adatai mellé.
- Kezdőlap: „Mossuk le!”, játékosok száma, fokozat, „Ki játszik?”, „Egyéni igazítás”, „Kamerapróba”. A „még készül” szöveg eltűnik.
- Eredmény: közös pont, csillagok, a négy szoba tiszta képe, játékosonként a mosott m², „Újra!” és „Vissza”.
- Ha 3 mp óta senki sem látszik: „Gyertek vissza a kamera elé!”.

**Lépések:**
- [x] Bukó tesztek: `aBabuVegigjatszikEgyMenetet` (1 és 2 játékos, beállástól eredményig), `aBeallitasokMegmaradnak`, `aProfilAJatekVegenMentodik` (ideiglenes fájl; a másik játékos adata marad), `kikapcsoltIgazitasNemMent`, `kilepeskorMindenHangElhallgat` (mosás, emelkedés és szünet közben is), `ujraUjMenetetIndit`.
- [x] Megvalósítás, zöld, a kezdőlap és az eredmény képének megnézése, teljes tesztkör, commit.

> **Elkészült (2026. 12. 26.):** a kezdőlap, a menet, az eredmény és a profil mentése összekötve; a kamera és a hang minden kilépésnél leáll.

### 11. feladat: Cukrászda, akváriumterem, játékbolt *(a képek jóváhagyása után; a 12.-kel párhuzamos)*

**Fájlok:** `Rooms/Bakery.swift`, `Rooms/Aquarium.swift`, `Rooms/ToyShop.swift`; teszt: `RoomTests.swift`.

- Cukrászda: mackó cukrász tortát díszít, `party`-nál felmutatja. Akvárium: halraj és teknős a `hand` felé úszik, legfeljebb 0,8 m/s. Játékbolt: vonat körpályán, 9 mp-enként kör, `party`-nál ugráló játékok.
- [x] Bukó tesztek szobánként, paraméterezve: `aSzobaMozog` (két időpont eltér), `aSzobaFolytonos` (1/60 mp alatt egyik elem sem ugrik 0,1 m-nél többet), `aSzobaKiferAPufferben`, `kettoAblaknalMindkettoMogottVanLatnivalo` (mindkét ablak képe legalább 20%-ban eltér az üres faltól).
- [x] Megvalósítás, zöld, képek megnézése koszosan és tisztán, commit.

### 12. feladat: Múzeum, próbaterem, napszakok *(a 11.-kel párhuzamos)*

**Fájlok:** `Rooms/Museum.swift`, `Rooms/Rehearsal.swift`, `Glass/Facade.swift`; teszt: `MuseumRehearsalTests.swift`, ugyanazokkal a szobatesztekkel.

- Múzeum: a dinoszaurusz feje 2 mp mozdulatlan kéz után fordul el, új mozdulatra visszafordul. Próbaterem: dobos, bőgős és billentyűs robot, 104 BPM-re.
- Napszak: `daylight` 0…3; a nap iránya, az ég színe, a tükröződő város és a szobai lámpák folytonosan váltanak, az esti ablakok nem villognak.
- [x] Bukó tesztek: a négy szobateszt mindkét szobára, `aNapszakFolytonos` (0,02-es lépésenként az átlagos fényerő ≤ 2%-ot változik).
- [x] Megvalósítás, zöld, mind a négy napszak képének megnézése, commit.

### 13. feladat: Demó, mintaképek, leírás

**Fájlok:** `FoamDemo.swift`, `Snapshots.swift`, `DemoVideo.swift`, `scripts/demo-video.sh`, `README.md`, `CLAUDE.md`; teszt: `FoamDemoTests.swift`.

- `foam` demó, 30 mp: kezdőlap, habozás, lehúzás, galamb, nagy lehúzás, eredmény; `FoamPuppet` játszik Anna és Bence néven, a valódi szabályokkal. A kész fájl neve `Habparade-demo.mp4`.
- Mintaképek: minden szakasz, hat szoba, négy napszak, 1 és 2 játékos, csökkentett mozgás, kezdőlap, eredmény; 1920 és 1280.
- A README-be új fejezet és a `proba.json` helye, a CLAUDE.md-be a két target és a kapcsoló.
- [x] Bukó tesztek: `aDemobanMindenLenyegesLatszik` (habozás, lehúzás, galamb, nagy lehúzás), `aDemoHangjaHarmincMasodperc`, `aMintakepekElkeszulnek`.
- [x] Megvalósítás, zöld, a demó hat kockájának megnézése, commit.

> **Elkészült (2026. 12. 26.):** a demó az első ablakot egyben mutatja, utána a galamb és az eredmény jön. A mintaképek mindegyike 1920 és 1280 szélességben készül.

### 14. feladat: Ellenőrzés

- [x] Független átnézés a terv „Mikor kész” listája alapján, pontonként a bizonyító teszttel vagy képpel. A hibák javítása.
- [x] Teljes `swift test`; a többi játék mintaképeinek összevetése az 1. feladat előttiekkel.
- [x] Egy teljes kétjátékos bábumenet `release` módban: a szabályok ideje képkockánként ≤ 4 ms, a GPU ≤ 12 ms.
- [x] `scripts/build-app.sh`. A játék nem indul el.

> **Elkészült (2026. 12. 26.):** az átnézés öt hibáját javítottuk: a csíkra járó ráadásban lejáró idő is kész ablakot ad; aki új ablaknál tér vissza, annak 5 mp ideje van; menet közben kilógó bokánál nem szárad ki a szivacs; lelógó kézen nem pukkan ki a buborék; a padlón lépő lábnak nincs hangja. Csökkentett mozgásnál harmadannyi a csepp. Release módban a szabályok ideje képkockánként legfeljebb 0,3 ms, a GPU-é legfeljebb 6,7 ms. A többi játék képe a véletlen háttértől és a szándékos Gyümölcsvihar-változástól eltekintve azonos.

**Utána, veletek:** próba a tévé előtt, és a fokozatok idejének beállítása.
