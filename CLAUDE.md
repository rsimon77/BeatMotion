# BeatMotion

Magyar nyelvű, kamerás macOS-játékgyűjtemény tévére, két gyereknek (1 vagy 2 játékos). Swift 6, SwiftPM, macOS 15+, külső függőség nélkül.

A játékok leírása a `README.hu.md`-ben (angolul: `README.md`; a kettőt együtt frissítsd), a tervek a `docs/superpowers/specs` és `docs/superpowers/plans` mappában vannak. Új munka előtt a legfrissebb tervet olvasd el, ne az egész kódot.

## Munkamód

- Válaszolj magyarul, tegezve. Minden, amit a játékos lát, magyar.
- Nagyobb munkához használj subagenteket: Sonnet, közepes (medium) effort, egymást nem fedő fájlokon.
- **Ne indítsd el a játékot, ha kész.** Csak külön kérésre.
- Ne pusholj.
- Egyszerre egy új játék készül.

## Építés és ellenőrzés

- Teszt: `swift test`
- App: `scripts/build-app.sh` → `build/BeatMotion.app` (megépíteni szabad, megnyitni nem)
- Demóvideók: `scripts/demo-video.sh`
- Mintaképek ablak nélkül, a lefordított programmal: `BeatMotion --bubble-snapshots <mappa>`, `BeatMotion --fruit-snapshots <mappa>`, `BeatMotion --foam-snapshots <mappa>` (`HAB_CSAK=jatek` csak a menet, `HAB_CSAK=eszkoz` csak a szerszámok és foltok), `BeatMotion --ui-snapshots <mappa> 1920`
- Kapcsoló nélkül a program megnyitja a játékot. Sikertelen build után ne futtasd, mert a régi program indulna el.
- Új `--` kapcsolót a `BeatMotionApp.swift`-ben is fel kell venni; az ismeretlen kapcsoló 2-es kóddal kilép.

## Felépítés

- `BeatCore`: közös szabályok és számítások, felület nélkül
- `MotionKit`: közös kamera, hang és megjelenítés
- Játékonként két target: tiszta, tesztelhető szabályok (minta: `BubbleCore`), illetve nézet, rajz és hang (minta: `BubbleDiver`); a Gyümölcsviharé `FruitCore` és `FruitStorm`, a Habparádéé `FoamCore` és `FoamParade`
- A véletlen legyen magból ismételhető (`SplitMix64`).

## Játék és látvány

- A játékos a kamera által felismert, karcsú, teli sziluettként látszik. **Ne pálcikaember legyen, és ne legyen lyuk a sziluetten.**
- A pályán ne legyenek emberalakú lyukak vagy sziluettek, hanem szembejövő alakzatok, amelyeket kézzel, lábbal, testtel kell eltalálni.
- Sok és változatos kéz- és lábmozdulat kell, hosszú várakozás nélkül.
- A táncos játékban a helyszín folyamatosan, egyenletesen gördül, nem a BPM-re lép. A feladatok követik a zenét, a BPM-felismerés folyamatos.
- Játék közben a nehézség automatikus váltása kikapcsolható.
- Ha a kamera elveszti a játékost, azért ne járjon büntetés.
- Ne legyen villódzás; vedd figyelembe a „mozgás csökkentése” beállítást.
- Más játékokból csak az ötlet jöhet: a név, a rajz és a hang legyen saját.

## Adatok

- Kamerakép és a hallgatott hang soha nem kerül lemezre. Csak számokat mentünk, helyben.
- Ne töröld és ne írd felül: `~/Library/Application Support/BeatMotion/zenetar.json` és `Buborekbuvar/proba.json`.
- A játékosok nevét ne égesd be. Képeken, videókon, tesztekben Anna és Bence szerepeljen.
- YouTube-videót ne tölts le. A lejátszó mindig látsszon, ne takarja semmi; kikapcsolva 200×200 pontos a sarokban.
