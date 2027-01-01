# BeatMotion

[English](README.md) | **Magyar**

Magyar nyelvű, kamerás mozgásos játék Macre és TV-re: táncos ritmusjáték, a [Buborékbúvár](#buborékbúvár), a
[Gyümölcsvihar](#gyümölcsvihar) és a [Habparádé](#habparádé).

A táncjátékban bedobsz egy YouTube-linket vagy egy zenefájlt, a játék
magától megtalálja a ritmust, a kamera pedig figyeli, hogy időben csinálod-e a mozdulatokat. 1–2 játékos
(az egyik arany, a másik zöld), külön ponttal, COMBO-val és három fokozattal (könnyű, közepes, nehéz). Alapból végig
a kezdésnél választott fokozat marad. A beállításokban bekapcsolható az automatikus szintváltás: ekkor, ha egy
fokozat teljesül (az utolsó 36 mozdulatból 27 sikerül), zene közben magától jön a következő.
A táncjáték első indításakor a játék megkérdezi, hányan vagytok és hogy hívnak titeket; később a főképernyőn, a „Ki táncol?”
mellett a **Nevek** gombbal lehet változtatni. A pontok a színhez tartoznak, névváltáskor is megmaradnak.
A YouTube-link időpontjától (`t=98s`) indul a tánc.

Induláskor ötmásodperces zenés intro fut. Bármelyik billentyű vagy kattintás átugorja. Utána a játékválasztó jön.

Zene közben félpercenként és minden új fokozatnál más helyszínre visz az út: napsütötte párizsi utca, holdfényes
város, aranytorony, cukorország, fényalagút, kristálybarlang, neonerdő, víz alatt, kanyon, űrállomás, köztük
véletlenül összerakott neon-retró világok. A sorrend minden játéknál más.

Minden tánc egy fényalagúttal és könnyű bemelegítéssel indul (32 ütés, ugrás és guggolás nélkül), utána jön az igazi
tánc. YouTube-zenénél a játék élőben követi, hogy nyugodt, lendületes vagy csúcsponti részhez ért-e a zene: ehhez
igazítja a mozdulatokat, és rövid átvezetővel új helyszínre visz. Közben sem kell várni, a mozdulatok végig jönnek.
A pálya a zene részeihez igazítja a sebességét: nyugodt résznél lassabb, a refrénnél gyorsabb, és mindig simán vált.
A dobok mintáját is élőben tanulja: mély ütésre inkább láb-, pergőre inkább kézmozdulat jön, és ahol van hely
sűríteni, ott a hangsúlyos ütésekre kerülnek a mozdulatok.

Egy zenét **elő is lehet készíteni**: a zene melletti **Előkészítés** gombbal (vagy az **Összes előkészítése** gombbal) a
játék egyszer, halkan végighallgatja a YouTube-klipet, a saját fájlt pedig pár másodperc alatt elemzi. Ezután már a tánc
elején tudja, hol jön a refrén, ezért a falak, a sebesség és az átvezetők pontosan a zenére esnek. Megszakításkor a már kész
rész megmarad. YouTube-klipnél a videó színei is
számítanak: ezekhez illő helyszínt választ, és finoman árnyalja az eget és a fényeket. Előkészítés nélkül is lehet játszani: ilyenkor élőben figyel, és a végén megjegyzi, amit hallott. Ha az
előkészített ritmus elcsúszna a zenétől, játék közben magától élő figyelésre vált. Hang és kép soha nem kerül lemezre, csak
számok, ide: `~/Library/Application Support/BeatMotion/terkepek`.

Az út mellett **boombox** hangfalak lüktetnek az ütemre. Másodpercenként legfeljebb háromszor villannak, kis felületen; a macOS
„Mozgás csökkentése” beállításánál csak lágyan.

A pályán **hosszú akadályok** suhannak be: fal az egyik oldalon (állj a másikra, közben a szabad oldalon jönnek a feladatok), falak
kétoldalt (állj középre), alacsony tömb (terpesz), gerenda (guggolj) és padlócsík (tartsd rajta a lábad). Az első néhánynál
felirat és nyíl is mutatja, mit kell tenni. A türkiz mindig a bal, a rózsaszín mindig a jobb oldal; a kesztyűkön és a
cipőkön B és J betű van.

A pályán alakzatok is jönnek szembe, oda, ahová a testrésznek kerülnie kell: a kerek a kézé, a szögletes a lábé, a nagy
dupla gyűrű a felsőtesté. Ugrani gát fölött, guggolni gerenda alatt, tappantani padlókockára kell. A játékos kezét és
lábát világító kesztyű és cipő mutatja. Néha vicces alakzat (kacsa, fánk, polip…) érkezik, eltalálva 500 plusz pontot ér.

A téli és karácsonyi zene (a címéből derül ki) havas világot kap: jégpalota, fényvonat és jégpálya követi egymást,
sarki fénnyel, hóeséssel és égősoros fenyőkkel. A zenére jobb gombbal kattintva bármelyik számnál be- vagy
kikapcsolható.

29 mozdulat van. Lábbal: tappantás bal és jobb lábbal a padlón érkező kockákra, szökkenés, ugrás, lépés, terpesz,
guggolás, rúgás oldalra. Kézzel: kézemelés, taps elöl és a fej fölött, ütés, két ököllel oldalra, széttárt kar, hajolás. Lábbal és
kézzel egyszerre: csillag, térdemelés, terpeszben ütés, guggolás és ugrás feltett kézzel. Minden zene saját
táncfigurákat kap, és újrajátszva sem ugyanaz a tánc jön.

## Fordítás és indítás

Kell hozzá macOS 15 vagy újabb, Apple Silicon Mac és az Xcode (Swift 6). Külső függősége nincs.

```sh
./scripts/build-app.sh
open build/BeatMotion.app
```

A kamera- és hangengedély miatt az alkalmazást a kész `.app`-ból indítsd, ne `swift run`-nal.
A tesztek: `swift test`.

Ha van a gépen „Apple Development” tanúsítvány, a script azzal ír alá, így az engedélyek újrafordítás után is
megmaradnak. Ha nincs, helyi (ad hoc) aláírás készül, és a macOS újra rákérdezhet.

A kamerakép (a felismert drótvázzal) és a zene videója játék közben a fenti **Kamera** és **Videó** gombbal,
a **K** és **V** billentyűvel vagy a beállításokban kapcsolható ki-be; a játék megjegyzi a választást.
A kikapcsolt kamerakép mellett is figyeli a mozdulatokat, és a beálláskor mindig látszik.

A beállítások **Kézpróba** gombja egy perc alatt megméri, hogyan ismeri fel a kamera a táncos mozdulatokat. Csak számokat ment, ide:
`~/Library/Application Support/BeatMotion/tancproba.json`.

## Buborékbúvár

A második játék ugyanebben az appban: az intro után a játékválasztóban lehet eldönteni, hogy a táncjáték vagy a
Buborékbúvár induljon. Egy üvegkupolában álltok a tenger mélyén, és a lékekre rá kell tenni a kezeteket vagy a
lábatokat, amíg be nem forrnak. Három hullám van, 1–2 játékos, három fokozat, közös pont. Ha egy lék kimarad,
bezúdul rajta a víz, és ha a kupola megtelik, mindketten veszítetek. A 2. és a 3. hullámban egy-egy nagy állat is
nekiúszik az üvegnek: a repedést közösen kell betömni. A lékekből néha vicces lény kukucskál ki, a megérintése 200 pont.
A kupolán túl élő tenger mozog halrajokkal, delfinekkel és bálnával. A zenét és a hangokat a program maga állítja elő, a zene hullámonként gyorsul.

A **Kamerapróba** egy perc alatt megméri, elég jól lát-e titeket a kamera. A mért számok (kép soha) a
`~/Library/Application Support/Buborekbuvar/proba.json` fájlba kerülnek.

Még készül: bemutató, újabb helyszínek, kézzel vezérelt gombok, beszállás játék közben.
A terve: `docs/superpowers/specs/2026-12-24-buborekbuvar-design.md`.

## Gyümölcsvihar

A harmadik játék (a játékválasztóban a **3** billentyű): repülő gyümölcsöket kell kézzel átszelni, a guruló dinnyét és
kókuszt lábbal elrúgni, a kaktuszhoz pedig nem szabad érni. Három hullám, 1–2 játékos, három fokozat, közös pont; a
hullámok vége felé óriásdinnye jön, amelyet ketten egyszerre (egyedül háromszor) kell megütni. A kezdőlapon öt helyszín
közül választhattok (tengerpart, őserdei vízesés, gyümölcsöskert, havas hegyek, holdbázis), vagy kérhettek meglepetést.
A helyszínek háromdimenziósak és élnek: az állatok a szemükkel követik a repülő gyümölcsöket, és közben megy a saját
bohózatuk – például a napozó rák ernyőjéről lepattanó kókuszdióból ital lesz.

Ha egyedül játszol és két név van megadva, a **Ki játszik?** sorban választhatod ki, kié legyen a kör. Ketten a
táncjáték „Helycsere” utáni sorrendje szerint kapjátok a neveteket.

A kezdőlapi **Kamerapróba** egy játékossal megméri, mennyire ismeri fel a kamera a szeléseket és a rúgásokat; csak számokat
ment, ide: `~/Library/Application Support/Gyumolcsvihar/proba.json`.

Bekapcsolt **Egyéni igazítás** mellett a játék megjegyzi, ki meddig ér el, milyen gyorsan reagál és melyik mozdulat
megy neki, és ehhez igazítja a feladatokat. Ez csak néhány szám a
`~/Library/Application Support/BeatMotion/profilok.json` fájlban; a **Profilok törlése** gombbal eltüntethető.
A terve: `docs/superpowers/specs/2026-12-25-gyumolcsvihar-design.md`.

## Habparádé

A negyedik játék (a játékválasztóban a **4** billentyű): ablakmosás egy magas ház falán, függőállványról. A koszos
ablakot előbb két kézzel, szivaccsal be kell habozni, aztán a gumis lehúzóval csíkról csíkra tisztára húzni; az üveg
mögött közben előkerül a szoba. Négy emelet van reggeltől estig, menetenként más szobákkal (cukrászda, nappali,
akváriumterem, játékbolt, múzeum, próbaterem), és mindegyikben történik valami vicces.

- Ha kiszárad a szivacs, a láb melletti **pedálra** kell taposni. Az ablak alját lábbal, kefével is lehet súrolni.
- A sarat dörzsölni, a matricát a sarkánál fogva lehúzni, a pókhálót lesöpörni kell. A galambot el lehet hessegetni,
  mielőtt pöttyöt hagy.
- Ha jön a **szél**, guggolj le! Ha egy ablak kész, két kézzel, egyetlen nagy húzással lehet lezárni, és az állvány
  följebb emelkedik.
- 1–2 játékos, három fokozat, közös idő és közös pont; mindenkinek saját ablaka van. A fokozat magától nem változik.
  Veszíteni nem lehet: ha lejár az idő, az állvány továbbmegy, legfeljebb kevesebb csillag jár.

Az **Egyéni igazítás** és a nevek ugyanúgy működnek, mint a Gyümölcsviharban. A kezdőlapi **Kamerapróba** megméri,
mennyire követi a kamera a kezedet és a pedálra lépő lábadat; csak számokat ment, ide:
`~/Library/Application Support/Habparade/proba.json`.
A terve: `docs/superpowers/specs/2026-12-25-habparade-design.md`.

## Engedélyek

- **Kamera:** a mozdulatok felismeréséhez és a játékosok sziluettjéhez (a táncjátékban a jobb alsó sarokban, a Buborékbúvárban maga a búvár, a Gyümölcsviharban és a Habparádéban a pálya előtt álló alakotok). A kép csak a memóriában létezik, semmi nem kerül lemezre vagy hálózatra.
- **Rendszerhang rögzítése:** csak YouTube-zenénél, a ritmus felismeréséhez. A hang sem kerül mentésre.

Ha véletlenül letiltottad: Rendszerbeállítások → Adatvédelem és biztonság → Kamera, illetve
Képernyő- és rendszerhang-felvétel. Utána indítsd újra a játékot.

## Felállás a TV-nél

- Kösd a Macet HDMI-vel a TV-re, és kapcsold a TV-t **játék módba** (Game Mode), különben a kép késik.
- A macOS Game Mode teljes képernyőn kapcsol be.
- A MacBook maradjon nyitva, a TV alatt vagy mellett, a kamerája nézzen a játékosokra.
- Álljatok kb. **2–3,5 méterre**, hogy fejtől lábfejig látszódjatok. Ha a láb nem látszik, csak felsőtestes
  mozdulatok jönnek (nincs tappantás, terpesz, guggolás, ugrás).
- A fény szemből vagy felülről jöjjön; a hátatok mögötti ablak vagy lámpa zavarja a felismerést.
- Kalibráláskor álljatok nyugodtan körülbelül másfél másodpercig. Kétjátékos módban egyszerre legyetek a képben;
  induláskor a bal oldali játékos az első.
- Ha a pontozás rendszeresen késésnek látja a mozdulatokat, állíts a képkésés beállításán (alapérték: 50 ms).
- Esti játéknál az ugrás kikapcsolható.

## Hogyan működik az automatikus BPM?

A program a hangban a hirtelen energiaugrásokat (dob, basszus, új hang) keresi, ezekből megméri, milyen
időközönként ismétlődnek (ez a tempó), majd megkeresi, hol vannak pontosan az ütések.

- **Helyi fájlnál** az egész zenét közvetlenül elemzi.
- **YouTube-nál** a videóból nem lehet kivenni a hangot, ezért az app belehallgat abba, amit a Mac lejátszik
  (nagyjából 10–25 másodperc). Játék közben is végig figyel: ha a klipben megváltozik a zene vagy a tempó, néhány
  másodperc múlva az új ritmusra jönnek a mozdulatok, a pontszám megmarad. Közben ne szóljon más a gépen.
- **Amit megtanult, elmenti** a zenével, így a következő játéknál a tempóváltások már a helyükön vannak.

Ha a ritmus bizonytalan, az app jelzi. Ilyenkor megfelezheted vagy megduplázhatod a tempót, vagy te magad
kopoghatod ki a szóközzel (legalább 8 koppintás).

## Ismert korlátok

- A felismerés tévedhet fél- vagy dupla tempót, és ritmus nélküli, lassan induló vagy nagyon változó zenénél
  bizonytalan. YouTube-nál az első lejátszáskor a tempóváltást csak pár másodperc késéssel tudja követni.
- Van olyan videó, amelyet a feltöltő nem enged más alkalmazásban lejátszani.
- A YouTube-reklám alatt a pálya általában megáll és vár; ezt érdemes a saját gépeteken kipróbálni.
- A kamerás felismerés tűrései még a TV előtti kipróbálásra várnak. Takarás, rossz fény vagy laza, egybeolvadó
  ruha ronthatja. Ha nem látszol, a mozdulat kimarad, nem hibának számít.
- Kétjátékos módban a követés arcfelismerés nélkül, helyzet alapján megy: ha egymást hosszan takarjátok,
  felcserélődhettek.
- Ha a két játékos nehézsége vagy a lábai láthatósága eltér, a pályájuk is különbözik.

- A zene részeit pár másodperc késéssel ismeri fel, és eddig csak mesterséges zenén volt kipróbálva. Helyi
  fájlnál nem követi a részeket, ott csak a bemelegítés és a helyszínváltás működik.

## A YouTube-ról

A videó mindig látható, takaratlan panelen, a hivatalos YouTube lejátszóban fut. Ha kikapcsolod, a zene
tovább szól, de a lejátszó a YouTube szabályai miatt 200×200 pontos méretben a jobb alsó sarokban marad
(helyi videófájlnál a kép teljesen eltűnik). A lejátszott hangba való
belehallgatás viszont a YouTube felhasználási feltételei szempontjából **szürke zóna**: a hangot nem mentjük
és nem adjuk tovább, de a YouTube feltételei ezt kifejezetten nem is engedik meg. Saját, otthoni
használatra készült; ha biztosra akarsz menni, játssz helyi zenefájllal.

## Demóvideók

`scripts/demo-video.sh` mind a négy játékról 30 másodperces videót készít a `build/demo` mappába. Nem nyit ablakot, és nem használ kamerát: két bábu játszik a valódi szabályok szerint, saját zenére. Az `ffmpeg` kell hozzá.
