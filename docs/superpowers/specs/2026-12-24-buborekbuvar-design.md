# Buborékbúvár: játékterv

Állapot: jóváhagyva (2026-12-24), a játszható első változat kész. Lásd: [Változások az építés közben](#változások-az-építés-közben). Kutatás: [kinect-jatek-kutatas.md](../../kinect-jatek-kutatas.md).

A **(döntésem)** jelű pontokat én választottam, ezek szabadon módosíthatók.

## Miért és kinek

Két gyereknek készül, TV elé, magyarul. A kérés: a BeatMotion motorjával és mozdulataival olyan játék, mint amilyeneket az Xbox 360 Kinecthez adtak. Ihletője a Kinect Adventures „20,000 Leaks” játéka, de saját névvel, rajzokkal és hangokkal.

Akkor sikerült, ha a gyerekek magyarázat nélkül értik, nevetve kitekerednek, és kérik a következő kört.

## Mit látnak és csinálnak

Egy víz alatti neon üvegkupolában állnak. Saját neonfigurájuk tükörként követi őket. Az üveg megreped, spriccel a víz, a lékre rá kell tenni a kezüket vagy a lábukat, amíg be nem forr.

```
  ★ ★ ☆     2. hullám      0:18      4 250
 ╭───────────────────────────────────────────╮
 │      ✺ kéz                      ✺ kéz     │
 │        \  o                 o  /          │
 │         \/|\               /|\/           │
 │           |\                |             │
 │  ✺ láb __/  \              / \            │
 │~~~~~~~~~~~~~~~~ vízszint ~~~~~~~~~~~~~~~~~│
 ╰───────────────────────────────────────────╯
     Anna (lila)               Bence (türkiz)
```

Egy játék menete:
1. Főképernyő: „Merülés!” gomb, egy vagy két játékos, fokozat. Egérrel és a kezet 1,5 mp-ig a gombon tartva is indítható.
2. Beállás: a mostani kalibráció, kb. 2 mp nyugodt állás.
3. Bemutató: 5 mp, egy neonfigura betöm egy léket. Bármikor átugorható.
4. Három hullám, egyenként legfeljebb 25 mp, köztük 3 mp-es átvezető.
5. Eredmény: csillagok, közös pont, „Újra!” gomb, ez is indítható kézzel.

## Szabályok

**Tömítés**
- Egy lék akkor forr be, ha a megfelelő testrész összesen 0,6 mp-ig rajta van. A lékből ilyenkor buborék lesz, ami kipukkan.
- Ha a testrész lecsúszik róla, a haladás 1 mp alatt fogy el. Ha a kamera veszíti szem elől a testrészt, 0,5 mp-ig megáll, és csak utána fogy.
- Kéz-lékhez bármelyik kéz, láb-lékhez bármelyik láb jó. Két játékosnál bárki betömheti bármelyiket, a lék színe csak azt jelzi, kinek van könnyen elérhető helyen.

**Hullámok**

| Hullám | Egyszerre, egy játékosnak | Jellemző póz |
|---|---|---|
| 1. | 1–2 lék | kezek fent, oldalt, lent |
| 2. | 2 lék | kéz és láb együtt, guggolás |
| 3. | 2–3 lék | két kéz és egy láb, hajolás, nagy terpesz |

- Csoport: az egy pózhoz tartozó, egyszerre megnyíló lékek. Két játékosnál mindenkinek saját, egymástól független csoportsora és ideje van, így a gyorsabb nem vár a lassabbra. Összesen legfeljebb öt lék lehet nyitva: ha a következő csoporttal több lenne, az a csoport két lékesre rövidül.
- Egy csoport betömése után 0,5 mp-en belül jön a következő, így nincs üres várakozás.
- Egy hullámban játékosonként legfeljebb 8 csoport van. Ha mindenkié elfogy, a hullám véget ér, a maradék idő pontot ér. Aki előbb végez, segíthet a másiknak.
- Egy csoport a fokozat szerinti idő (6, 5 vagy 4 mp) után magától lezárul, így senki nem ragad le egy túl nehéz póznál. Ez kimaradt léknek számít.

**Változatosság**
- A lékek kész pózokból születnek (legalább 24 póz, tükrözve is), nem véletlen pontokból. Így mindig van testhelyzet, amellyel egyszerre elérhetők.
- Egy hullámon belül nincs ismétlődő póz, és egymás után két hasonló sem. Minden kör új sorrendet kap.
- Merülésenként legfeljebb két meglepetés (az 1. és a 3. hullámban): vicces lény dugja ki a fejét (hal, polip, gumikacsa), a megérintése 200 pont, a kihagyása nem hiba.
- A 2. és a 3. hullámban egy-egy nagy állat (bálna, óriáshal, teknős vagy rája) 4 mp alatt odaúszik, és nekiütközik az üvegnek. A nyoma közös lék: másfélszer akkora és másfélszer annyi ideig van nyitva, 1,2 mp-ig kell tartani, 200 pontot ér, kihagyva kétszeres víz jön be. Amíg nyitva van, más lék nem nyílik.

**Pont és csillag**
- Lékenként 100 pont, gyors tömítésért legfeljebb 50 plusz, meglepetés 200, minden megmaradt másodperc 10. A pont közös.
- A nyitott lékek miatt lassan emelkedik a víz, a betömöttek után és a hullámok közti szünetben apad. Egy kimaradt léken bezúdul: könnyű fokozaton a kupola 8, közepesen 11, nehezen 14%-a, két játékosnál lékenként ennek 60%-a.
- Ha a kupola megtelik, vége a merülésnek, és **mindkét játékos veszít**. A csillag ilyenkor nulla, a pontszám megmarad. Amíg egy játékost nem lát a kamera, a lékei miatt nem emelkedik a víz.
- Bronz csillag minden végigjátszott körért jár, ezüst a lékek 65%-ának, arany a 85%-ának betöméséért. Csak a megjelent lékek számítanak, a hullám végén éppen nyitva lévők nem, így a csillag a pontosságot jutalmazza, a gyorsaságot a pontszám.

**Fokozat**: könnyű, közepes, nehéz. A tartás ideje mindig 0,6 mp.

| | Lék mérete | Csoport ideje | Lábas lékek |
|---|---|---|---|
| Könnyű | 0,34 m | 6 mp | ritkán |
| Közepes | 0,28 m | 5 mp | gyakran |
| Nehéz | 0,22 m | 4 mp | gyakran, több hajolással |

A méret sugár, a figura világában mérve, ahol a figura kb. 2,2 m magas. Játék közben a fokozat nem változik magától.

**Játékosok**
- A neveket és színeket a BeatMotionból veszi át induláskor, ha ott már meg vannak adva; különben a mostani névkérő ablak jelenik meg. Innentől saját mentése van.
- Egyjátékos körbe a második gyerek bármikor beszállhat: ha 2 mp-ig jól látszik mellette, a következő hullámtól ő is kap lékeket. Kiszállásnál 5 mp után megszűnnek az ő lékei, és nem számítanak kimaradtnak.
- Ha a bokák nem látszanak, csak kéz-lékek jönnek, és a beállásnál megjelenik: „Lépjetek hátrébb, hogy a lábatok is látszódjon!”

**Kinyúlás**: a lékek helye a játékos törzsének kalibrált hosszához igazodik, és a legszélső pontok 10%-kal közelebb kerülnek. Így a magasságukat nem kell megadni.

## Kép és hang

- Az üvegkupolán túl részletgazdag, élethű, mozgó tenger látszik: korallok, tengerifű, halrajok, delfinek, bálna, teknősök, ráják, medúzák. A figurák és a lékek neonszínűek, a BeatMotion betűivel. Három helyszín: korallzátony, hajóroncs, mélytenger. Körönként másik.
- A figura a játékos valódi, a kamera által felismert sziluettje a saját színével kitöltve, világító kezekkel és lábakkal. A lassabb maszkot a friss testhelyzet mozgatja tovább, így nem marad le a mozdulatról. Ha épp nincs maszk, a testhelyzetből készült emberalak látszik, sosem pálcikafigura. A lékek betömését továbbra is a kéz és a láb felismert helye dönti el. A kamerakép kis ablakban látható, kikapcsolható.
- A kéz-lék kerek, tenyérjellel, a láb-lék szélesebb, cipőjellel, így szín nélkül is felismerhető.
- Saját, kódból készült zene és hangok, a hullámokkal gyorsulva. YouTube-zene az első változatban nincs. **(döntésem)**
- Villogás nincs. A mozgáscsökkentés beállítását követi.

## Megközelítések

| | Előny | Hátrány |
|---|---|---|
| A) Új mód a BeatMotionban | egy app, gyors kezdés | a `GameSession` és a képernyők zenére épülnek, a két játék összekeveredne |
| **B) Külön app ugyanebben a repóban, csak a szükséges közös részek kiemelésével** | a táncjáték alig változik, a kamera és a követés közös | két app, két kameraengedély |
| C) Előbb a teljes motor szétbontása három rétegre | a legtisztább hosszú távon | napokig semmi játszható, nagyobb kockázat a kész játéknak |

**Megvalósult: B, de egy appban.** A kérés szerint induláskor lehessen választani a két játék közül. A Buborékbúvár ezért önálló modul maradt, amelyet a BeatMotion app indít a közös játékválasztóból. Így egy app és egy kameraengedély van, a két játék kódja mégsem keveredik.

Részei:
- `BeatCore`: marad, ahol van. Az új játék a pózt és a kalibrációt változatlanul használja belőle. A `PlayerTracker` rögzített létszámra készült, a beszállást nem tudja: ehhez új, külön beszálláskezelő kell a `BubbleCore`-ban, amely egy játékosnál is figyeli a második alakot. A meglévő követő viselkedése nem változik.
- `MotionKit` (új, közös): kamerakezelő, színek és betűk, névkérő, gombstílusok. Ezek átkerülnek a BeatMotionból.
- `BubbleCore` (új, teljesen tesztelt, képernyő nélkül): pózok, lékek, hullámok, pont, vízszint, beszállás.
- `BubbleDiver` (új modul, „Buborékbúvár”): képernyők, rajz, hang, a tenger.

A figurák és a lékek rajza SwiftUI `Canvas`, a tenger saját Metal-rajzoló. A cél 1080p-ben legalább 50 kép/mp.

## Építési sorrend

**1. Próbaképernyő, még játék nélkül.** Az appban a gyerekek 60 mp-ig köröket érintenek kézzel és lábbal. Utána ez látszik, képet nem mentünk:

| Mérés | Elég jó |
|---|---|
| késés a kamera képétől a kirajzolásig (középérték; a TV saját késése nincs benne) | legfeljebb 120 ms |
| 2 mp-en belül megérintett körök, kéz | legalább 90% |
| ugyanez lábbal | legalább 75% |
| az idő hányadában látszanak a bokák | legalább 80% |
| a két játékos felcserélődése (a program ezt nem veszi észre, ezért egy felnőtt a szóközzel jelzi) | percenként legfeljebb 1 |

Ha valamelyik nem teljesül, előbb azon javítunk (nagyobb lék, hosszabb türelem, kameraállás), és csak utána épül a játék. Gyenge láberedménynél a játék kéz-lékekkel indul.

**2. Egy játszható hullám** egy helyszínnel, egy játékossal.
**3. Teljes kör:** három hullám, pont, csillag, két játékos, beszállás.
**4. Látvány és hang:** három helyszín, zene, meglepetések, bemutató.

Minden lépés után próba a TV előtt.

## Nem cél az első változatban

Egymás elleni mód, YouTube-zene, ritmusra érkező lékek, gyűjthető díjak, több minijáték, külső kamera külön támogatása.

## Amit el kell kerülni

- A mostani BeatMotion romlása: minden lépésnél a teljes tesztkészlete is lefut.
- Unalmas ismétlődés és üres várakozás, mert ezek a táncjátéknál is zavartak.
- Kamerakép vagy hang lemezre mentése.
- Pontlevonás azért, mert a kamera nem látta a játékost.

## Az építőre bízva

A pózok pontos listája, a rajzok, a zene és a hangok, a részecskék, a fájlok felosztása, a simítás módja.

## Változások az építés közben

- A TV előtti két próba szerint a gyerekek a 2,5 m fölötti körökhöz többnyire nem értek fel, ezért a lékek a figura világában legfeljebb 2,2 m magasan vannak.
- A neveket a táncjátékból veszi át. Ha ott még nincsenek megadva, név nélkül indul, és nem kérdez rá.
- Még hiányzik: a kézzel vezérelt gombok, a bemutató, a beszállás és kiszállás kör közben, a másik két helyszín.
- Az első próba utáni kérésre veszíteni is lehet: a kimaradt lékeken bezúdul a víz, és a tele kupola közös vereség. Új a nekiúszó állat is.
