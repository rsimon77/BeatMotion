# Kinect-szerű második játék: kutatás és javaslat

A „forrás” jelzésű rész a linkelt oldalakból, főleg keresési kivonatokból származik. A „következtetés” a saját ítéletem a kód alapján. Kipróbálni semmit nem tudtam.

## 1. Mit mondanak a források

**Kinect Adventures!** ([Wikipedia](https://en.wikipedia.org/wiki/Kinect_Adventures!))
Egy játék kb. 3 perc. „Kalandtűket” gyűjtesz, ezekből bronz, ezüst, arany vagy platina érem lesz. A második játékos bármikor be- és kiszállhat.

| Játék | Szabály és mozdulat | Pontozás, kétjátékos mód |
|---|---|---|
| 20,000 Leaks | víz alatti üvegkocka repedéseit kézzel, lábbal, fejjel kell betömni; 3 hullám, legfeljebb 5 lék egyszerre | a maradék idő is pont; közös |
| River Rush | tutaj oldallépéssel kormányozva, ugrással emelve; rámpák rejtett utakra | tűgyűjtés; közös |
| Rally Ball | falbontó játék testtel visszaütött labdákkal, 3 kör | maradék idő; közös |
| Reflex Ridge | pályán haladva ugrás, elhajlás, lebújás; helyben ugrálás gyorsít | az egyetlen versengő, osztott képernyő |
| Space Pop | buborékpukkasztás; karcsapás emel, közeledés és távolodás mozgat | tűk buborékokért |

A kritika vegyes. Erősség a családi és a kétfős játék, gyengeség a kevés tartalom, a fárasztóság és néha a játékosok elvesztése ([GameSpot](https://gamespot.com/reviews/kinect-adventures-review/1900-6283808/), [Digital Trends](https://digitaltrends.com/?p=323754), [Outcyders](https://www.outcyders.net/review/kinect-adventures-review)).

**A többi cím**
- **Kinect Sports 1** ([Wikipedia](https://en.wikipedia.org/wiki/Kinect_Sports)): bowling, boksz, atlétika, asztalitenisz, röplabda, foci, egymás ellen vagy együtt. Az asztaliteniszt sokan dicsérték, mások késést panaszoltak; a bowlingról megoszlottak a vélemények ([keresett kritikák](https://www.engadget.com/2010/11/04/kinect-sports-review/)).
- **Season 2:** golf, darts, tenisz, baseball, amerikai foci, sí. A tenisz lomha, a darts megosztó ([GamesRadar](https://gamesradar.com/kinect-sports-season-two-review), [Engadget](https://www.engadget.com/2011-10-31-kinect-sports-season-two-review.html)).
- **Joy Ride:** képzeletbeli kormány. A finom kormányzás nehéz és késik, a gyerekeknek mégis bejöhet ([GameSpot](https://gamespot.com/videos/kinect-joy-ride-video-review/2300-6283879/), [Digital Trends](https://www.digitaltrends.com/gaming/kinect-joy-ride-review)).
- **Kinectimals:** bájos, de ismétlődő, sok benne a dobálás ([GamesRadar](https://gamesradar.com/kinectimals-review)).
- **Fruit Ninja Kinect:** karral szelés, a játékos sziluettje látszik; közös vagy egymás elleni mód, ahol a másik színének eltalálása pontlevonás ([Co-optimus](https://www.co-optimus.com/review/825/page/1/fruit-ninja-kinect-co-op-review.html), [Wikipedia](https://en.wikipedia.org/wiki/Fruit_Ninja)). A körhosszt a Kinect-változatra nem találtam meg.
- **Dance Central:** a „Break It Down” mód egyenként, lassítva tanítja a mozdulatokat, ezt dicsérték ([GamesRadar](https://www.gamesradar.com/dance-central-review), [Trusted Reviews](https://www.trustedreviews.com/reviews/dance-central-2)).
- **Your Shape:** inkább edzés, mint játék ([Pocket-lint](https://www.pocket-lint.com/games/reviews/72140-your-shape-fitness-evolved-review)).
- **Happy Action Theater / Kinect Party:** nyitott, sokszor befejezhetetlen játéktér, kisebb gyerekeknek való, gyorsan kimeríthető ([Wikipedia](https://en.wikipedia.org/wiki/Double_Fine_Happy_Action_Theater)).
- **Kisgyerek-gondok:** a nagyon kicsiket rosszul követte, a tévé felé rontanak, gyerek és felnőtt együtt nehezen fér a képbe ([NBC](https://www.nbcnews.com/id/wbna40097124)).

A Kinect Adventures betanítási módjáról nem találtam érdemi forrást.

## 2. Megvalósíthatóság (következtetés)

**Változtatás nélkül használható**
- a `CameraController` (Vision testpóz)
- a `PlayerTracker`, a kalibráció és a `MoveDetector` (ugrás, guggolás, lépés, hajolás, ütés, rúgás)
- a `PersonOutliner` és a sziluettek
- a `NeonRenderer`, a világok és palettáik, az akadályrajzok
- a `NeonComposer` élő, simított kéz- és lábkövetése (ehhez a zeneeseményektől le kell választani)

**Új kell**
- folyamatos testhely: a `Calibration` ma nem tárol x alaphelyzetet, csak csípőmagasságot; kell `homeX`, dőlés és guggolásmélység
- képpont → játékvilág leképezés, és ütközés a csukló mozgásának szakaszára, nem egy pontra
- csuklósebesség, labdafizika, dobásfelismerés
- játékkör-logika zene nélkül (a `Judge`, a `Chart` és a `BeatGrid` ritmusra épül)

**Korlátok**
- Mélység nincs: a közeledés-távolodás csak a törzsméretből becsülhető, zajosan. A Space Pop ilyen formában gyenge.
- A labda jöhet mélységből, ha a találat a játékos síkjában, 2D-ben dől el.
- Ha a láb nem látszik, minden játéknak felsőtesttel is működnie kell.
- Két gyerek egymás mellett szűk sávot kap, átfedéskor felcserélődhetnek (ezt a README is írja).
- A README szerint a felismerés tűrései még nincsenek a tévé előtt kipróbálva. Ez a legfontosabb nyitott kockázat.

## 3. Rangsor (szórakozás × megvalósíthatóság)

| # | Munkanév | Ihlet | Miért itt |
|---|---|---|---|
| 1 | **Buborékbúvár**: neon üvegkupola repedéseit tömitek | Leaks | késést tűr, nevetős kitekeredés, közös; alig kell fizika |
| 2 | **Fénytutaj**: közös tutaj neonfolyón | River Rush | az út és a világok nagyrészt megvannak; kell folyamatos kormányzás |
| 3 | **Csillagpattogó**: labdákkal fénytéglákat bontotok | Rally Ball | nagyon mozgalmas; labdafizika kell, a késés érződhet |
| 4 | **Üstökösvágó**: repülő kristályok szelése | Fruit Ninja | érthető azonnal; a gyors, elmosódó csukló kockázat |
| 5 | **Szurdokfutam**: akadályverseny két sávon | Reflex Ridge | a mozdulatok megvannak, de hasonlít a mostani játékra |
| 6 | **Varázsszoba**: buborék, festék, hó a sziluettre | Action Theater | jó kicsiknek; a maszk csak kb. 12 kép/mp |

Kihagynám: tenisz és asztalitenisz (késés), darts, golf, bowling (dobás, mélység), autóverseny (sok tartalom, finom kormányzás), háziállat.

## Első kis változat

**Először a Buborékbúvár, másodiknak a Fénytutaj.**

A Buborékbúvár a legkisebb kockázattal kipróbálja az új alapot (testrész a képernyőn, két játékos, érintés, közös pont). A Fénytutaj utána ugyanezt folyamatos irányítással bővíti.

Javaslat az első változathoz:
- 60–90 másodperces körök, 3 hullám
- közös pont, bronz, ezüst, arany csillag
- 5 másodperces mutatvány neonfigurával minden játék előtt
- bármikor beszállhat a második játékos
- láb nélkül csak fent megjelenő lékek

**Legelső lépés:** egy próbakép, ahol a két gyerek keze és lába köröket érint. Ezzel mérhető a késés, a látótér és a felcserélődés.

## Közös motor

Ugyanabban a repóban és `Package.swift`-ben **külön második alkalmazást** javaslok, három réteggel:
- `MotionCore`: `Pose`, `Move`, `MoveDetector`, `Calibration`, `PlayerTracker`, `Silhouette`, `NeonFigure`
- `MotionKit`: kamera, Metal-rajzolás, világok, játékosprofilok
- játékonként egy app a saját logikájával (a ritmusrész a `BeatCore`-ban marad)

Egy appon belüli mód gyorsabb indulás, de a `GameSession` (516 sor) zenére épül, és a kétféle játék összekeveredne.

## Kockázatok

- Kis gyerekek és alacsonyan álló MacBook-kamera: levágott láb, követési hiba.
- Kevés hely két gyereknek.
- A szétválasztás elronthatja a mostani játékot; lépésenként, a tesztek futtatásával érdemes.
- A tartalom hamar elfogy (a Kinect-kritikák fő panasza); kellenek változatok, gyűjthető díjak.
- Fáradás: rövid körök, szünetek.

## Döntendő kérdések

1. Hány évesek és milyen magasak a gyerekek, és mekkora a hely a tévé előtt?
2. Külön alkalmazás legyen, vagy egy közös főmenü a táncjátékkal?
3. Inkább együtt játsszanak, vagy legyen egymás elleni mód is?
4. Marad a beépített kamera, vagy szóba jöhet magasabbra tett külső kamera, illetve iPhone?
5. Melyik világ tetszik nekik (víz alatti, űr, tél, cukorország), és legyen-e saját zene a minijátékok alatt?
