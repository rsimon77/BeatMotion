# Buborékbúvár, 1. lépés: próbaképernyő – építési terv

**Cél:** egy külön app, amelyben 60 mp-ig köröket kell érinteni kézzel és lábbal, és a végén látszik, elég jó-e a felismerés a játékhoz.

**Felépítés:** a kamera és az alap felületi elemek a `MotionKit` könyvtárba kerülnek, a próba szabályai a képernyő nélküli `BubbleCore`-ba, az app a `BubbleDiver`. Láthatóság: `package`.

**Terv, amit megvalósít:** [2026-12-24-buborekbuvar-design.md](../specs/2026-12-24-buborekbuvar-design.md), „Építési sorrend”, 1. lépés. A 2–4. lépés terve a mérés után készül, mert az eredménytől függ.

## Korlátok
- Swift 6, macOS 15, külső csomag nélkül. Minden felirat magyar.
- Kamerakép és hang nem kerül lemezre, csak a mért számok.
- A BeatMotion viselkedése nem változik, minden tesztje lefut.

## Amire figyelni kell
1. Ha a játékos kilép a képből, a köre nem számít hibának.
2. Kör sosem nyílik ott, ahol már ott van a kéz vagy a láb.
3. Gyors ütésnél a csukló két kép között átugorhatja a kört: a megtett szakasz számít.
4. Ha a kamera órája nem egyezik a gépével, a késés „nem mérhető”, nem pedig hamis szám.
5. Ha senki nem érintett kört vagy nem volt kör, a mérés nem lehet „elég jó”.

## Feladatok
- [x] **1. MotionKit:** `CameraController`, `PersonOutliner`, `Theme`, gombok, panelek, `CameraPanel`, képernyőkép-készítő, TV-re nyitás. A BeatMotion tesztjei zöldek.
- [x] **2. BubbleCore:** `BodySpace` (kamerakép → figura világa), `Trial` (körök, találatok), `TrialReport` (értékelés). Tesztek előbb.
- [x] **3. BubbleDiver:** kezdő, beálló, próba és eredmény képernyő; szóköz = felcserélődés; `--ui-snapshots`; számok a `~/Library/Application Support/Buborekbuvar/proba.json` fájlba.
- [x] **4. Csomag:** a `scripts/build-app.sh` mindkét appot tudja.
- [x] **5. Mérés a TV előtt** a gyerekekkel (két próba; a lékek ezért alacsonyabban nyílnak).
