# Habparádé – terv

**Állapot:** 2026-12-25-én jóváhagyva; [építési terv](../plans/2026-12-25-habparade.md). Te kérted: ablakmosós játék, akár ketten is, élethű, részletes, animált. Minden mást én találtam ki; a fontosabb választásaim **(döntésem)** jelet kaptak, szabadon átírhatók.

## Miért és kinek

Két gyereknek a tévé elé, 1 vagy 2 játékossal. Egy magas ház oldalán, függőállványon állnak, és emeletről emeletre haladva koszos ablakokat mosnak. Minden ablak mögött más, élő szoba van, amely a kosz alól bukkan elő.

Két dolog viszi a játékot:

- **A tisztítás öröme:** egyetlen húzás után csillogó sáv marad az üvegen.
- **A kíváncsiság:** mi van az ablak mögött?

Akkor sikerült, ha a gyerekek magyarázat nélkül törölni kezdenek, és a negyedik ablak után kérik a következő házat. Akkor bukott meg, ha az utolsó foltok keresgélése unalmas, vagy ha az üveg nem ott tisztul, ahol a kezüket látják.

A név **Habparádé (döntésem)**.

## Mit látnak és csinálnak

```
  3. emelet      ★ 2 340 pont      idő ▓▓▓▓▓▓░░░
 ║                                                 ║  kötél
 ║ ┌───────────────┐         ┌───────────────┐     ║
 ║ │▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒│  tégla  │░hab░░│        │     ║
 ║ │▒▒ ▟█▙ ▒▒✺sár▒▒│   fal   │░░░ ▟█▙  macska│     ║
 ║ │▒▒▒ █  ▒▒▒▒▒▒▒▒│ ┌─────┐ │░░░░ █ │ a     │     ║
 ║ │▒▒ ▟ ▙ ▒▒▒▒▒▒▒▒│ │vödör│ │░░░ ▟ ▙│kanapén│     ║
 ║ └───────────────┘ └─────┘ └───────────────┘     ║
 ╚═[pedál]════════ függőállvány ═════════[pedál]═══╝
          Anna: habozz!         Bence: húzd le!
```

1. **Kezdőlap:** játékosok száma, fokozat, „Egyéni igazítás”, kamerapróba.
2. **Beállás:** ugyanaz, mint a többi játéknál.
3. **Négy ablak**, köztük 3 másodperces emelkedés az állvánnyal. Egy menet nagyjából 2–3 perc.
4. **Eredmény:** közös pont, csillagok, a négy megtisztított szoba képe, és hogy ki mekkora felületet mosott.

Két játékosnál mindenkinek saját ablaka van egymás mellett, mögöttük ugyanaz a szoba folytatódik. Egyedül egy széles ablak jön, amelyhez oldalra is kell lépni.

## Egy ablak menete

| Szakasz | Mit csinál a játékos | Mi van a kezében | Mikor lép tovább |
|---|---|---|---|
| 1. **Habozz!** | mindkét kézzel, a lábával az alsó sávot | habos mosószivacs, a lábán kefés papucs | a felület elég nagy része habos, és minden folt feloldódott |
| 2. **Húzd le!** | hosszú húzások fentről le vagy oldalra | gumis ablaklehúzó | a felület elég nagy része tiszta |
| 3. **Nagy lehúzás** | kezek fel, aztán guggolásig le | egy széles lehúzó, két kézzel fogva | a mozdulat sikerül, vagy 5 mp letelt |

- **A szerszámot az ablak szakasza adja, nem a kéz (döntésem).** Mindkét kézben mindig ugyanaz van, nem kell választani vagy eszközért nyúlni.
- Az 1. és a 2. szakaszban a két ablak egymástól függetlenül halad, a 3. szakasz közösen indul, amikor mindkettő kész. Aki előbb végez, annak szappanbuborékok szállnak a saját ablaka elé, amíg a másik befejezi. A társa ablakához nem kell átmennie, így nem ütköznek össze.
- **Nem kell a maradékot keresgélni.** Az 1. szakasz végén a hab magától befut a kihagyott foltokra, így a lehúzó mindig tisztít. A 2. szakasz végén a maradékot a 3. szakasz öblítővize viszi el. 80%-tól a hiányzó részek lágyan csillognak.
- A 3. szakaszban víz fut végig a tiszta üvegen. A kezek 1,7 m fölé, majd 2 mp-en belül 0,9 m alá mennek. A szoba lakója ekkor ünnepel. Ha nem sikerül, a víz magától lefolyik.

## Szabályok

Minden hossz „alakméter”, ahogy a `BodySpace` számolja: a padló 0, a csípő 1,12. Így kis és nagy gyereknek ugyanannyira van messze az ablak széle.

### Az ablak mérete

| | Két játékos | Egyedül |
|---|---|---|
| Szélesség | 1,4 m, a játékos helyére középre | 2,2 m |
| Alsó és felső széle | 0,30 m és 2,20 m | 0,30 m és 2,20 m |

A korábbi két tévés próbában 2,3 m magasan 8-ból 7 kör sikerült, 2,5 m fölött 9-ből 5. Ezért a felső szél 2,20 m. A szélesség a profil `reachScale` értékével szorzódik, de két játékosnál legfeljebb 1,4 m.

### Fokozatok (döntésem)

| | Könnyű | Közepes | Nehéz |
|---|---|---|---|
| Szivacs szélessége | 0,34 m | 0,30 m | 0,26 m |
| Lehúzó szélessége | 0,42 m | 0,36 m | 0,30 m |
| Mennyi kell a továbblépéshez | 85% | 90% | 94% |
| Folt egy ablakon | 2 | 3 | 4 |
| Idő ablakonként, két játékos | 60 mp | 50 mp | 40 mp |
| Idő ablakonként, egyedül | 80 mp | 68 mp | 56 mp |

Az idő közös, egyetlen sáv mutatja, és addig fut, amíg valamelyik ablak az 1. vagy a 2. szakaszban van. Ha letelik, a tisztaságot rögzítjük, az öblítővíz lemossa a maradékot és a foltokat, a 3. szakasz elmarad, és az állvány továbbmegy. Így a szoba mindig megmutatja magát, és senki nem ragad le. A lemosott részért és foltért nem jár pont. A fokozatot csak a játékos váltja.

### Mikor ér az üveghez a kéz

A kamera nem látja a mélységet, ezért a kéz alapból az üvegen van. **Lelógó kéz nem töröl:** a szerszám elemelkedik, ha a tenyér a csípőnél 0,1 m-rel mélyebben, a törzstől 0,35 m-en belül van, és vagy a kéz lassabb 0,3 m/s-nál a testhez képest, vagy a test halad oldalra 0,3 m/s-nál gyorsabban. Így a járás közben lengő kar sem mos.

- A szerszám pontosan ott tisztít, ahol a képernyőn látszik. Két kameraképkocka között az útja folytonos sáv, nem pöttyök sora.
- A gyorsan mozgó, elmosódó csuklót a meglévő `HandTracker` legfeljebb 0,25 mp-ig pótolja.
- A láb csak a 0,60 m alatti sávot mossa. Ezt a sávot guggolva kézzel is lehet.

### Lábmunka

| Mi | Hogyan | Mit ad |
|---|---|---|
| **Vízpedál** | oldalra lépve rá kell taposni a külső pedálra (0,85 m-re a helyétől, 0,22 m sugárral); egyedül mindkét oldalon van | vízsugár az üvegre, a szivacs újra tele |
| **Kefés papucs** | a lábfej az ablak alsó sávján | habosítja, a 2. szakaszban tisztítja |
| **Alacsony buborék** | a 2. szakaszban 5 mp-enként, 0,25 m magasan, a külső oldalon | +5 pont |

A szivacs 8 méternyi törlés után kiszárad. Szárazon is működik, csak 40%-os erővel, ezért soha nem állítja meg a játékot. Ha a boka nem látszik, a szivacs nem szárad ki, pedál és alacsony buborék nincs, az alsó sáv pedig magától tisztul.

### Foltok

| Folt | Mit kell tenni | Első ablak |
|---|---|---|
| Sár | 0,6 m-nyi dörzsölés rajta | 1. |
| Pókháló a sarokban | egy gyors suhintás | 1. |
| Madárpötty | 0,9 m-nyi dörzsölés, közben legalább két irányváltás | 2. |
| Matrica | a felpöndörödött sarkát 0,3 mp-ig tartani, majd a nyíl irányába 0,4 m-t húzni | 3. |

A helyüket a meglévő `TaskPicker` választja a kezes mozdulatokból: magasan, középen, alul, saját oldalon 0,55 m-re, átnyúló oldalon 0,30 m-re a játékos helyétől. Bármelyik kéz letisztíthatja.

A foltok sikere **nem** kerül a profilba: előbb-utóbb mindegyik lejön, ezért a többi játék feladatválasztását félrevinné. A profilból ez a játék csak a kinyúlást (`reach`) frissíti.

### Meglepetések (egyszerre csak egy)

- **Galamb** a 2. ablaktól, ablakonként legfeljebb egy: a párkányra száll. Ha 4 mp-en belül gyors kézmozdulattal elhessegetik, elrepül, +30 pont. Ha nem, otthagy egy pöttyöt, és úgy száll el. Ez egy új folt, nem levonás. Csak az 1. szakaszban jön, amikor a felületnek még legfeljebb a 60%-a habos; ha közben az ablak továbblép, pötty nélkül repül el. Így lehúzóval soha nem kell foltot dörzsölni.
- **Szélroham** egyszer, a 3. ablaknál: a kötelek nyikorognak, az állvány lassan kileng, felirat és lefelé mutató nyíl jelenik meg. Aki 1,5 mp múlva guggol, és 1 mp-ig úgy marad, +50 pontot kap. Aki nem, annak nem történik semmi. Az idő közben áll.

### Pont és csillag

| Miért | Pont |
|---|---|
| Kész ablak, játékosonként | 500 |
| Folt | 50 |
| Csíkmentes ablak, játékosonként: a 2. szakasz végén a felület legfeljebb 5%-án áll vízcsík | 100 |
| Nagy lehúzás, játékosonként | 100 |
| Ha ketten 1,5 mp-en belül együtt csinálják | még 100, közösen |
| Minden megmaradt másodperc, ha minden ablak kész; ablakonként egyszer | 5 |
| Szappanbuborék | 5 |

**Tiszta** az a rácspont, ahonnan a kosz és a hab eltűnt; a vízcsík nem számít kosznak. Amikor a lehúzott felület eléri a szükséges arányt, a 2. szakasz még addig tart, amíg a csík 5% alá nem megy, de legfeljebb 3 mp-ig. Így mindig van idő az utolsó átfedő húzásra.

A pont közös, levonás nincs, veszíteni nem lehet. A csillagot az ablakok átlagos tisztasága adja: mindig jár 1, 75%-tól 2, 95%-tól 3. Kész ablak 100%-ot ér; a félbemaradtnál a habos arány fele és a lehúzott arány fele adódik össze.

### Ha a kamera elveszti a játékost

Fél másodperc után a szerszáma eltűnik, új feladatot nem kap, és az ablak közös ideje megáll.

- **Ha a társa még játszik:** ő tovább moshat, az álló idő ajándék. Ha a hiányzó 20 mp-en belül visszajön, ott folytatja, ahol abbahagyta. Ha nem, az ablaka magától megtisztul, pontot nem ad, és nem számít bele a csillagba. A 3. szakaszt ilyenkor a társa egyedül csinálja. A hiányzó a következő ablaktól újra játszhat.
- **Ha senki sem látszik,** vagy az egyetlen játékos ment ki: a játék korlátlan ideig áll és vár, 3 mp után hívó felirattal. Üres szoba előtt soha nem megy végig.

## Hogyan viselkedik az üveg

Az üveg állapotát egy 1 cm-es rács tárolja, és **ugyanebből számol a szabály és rajzol a kép**. Ezért a kép és a pontszám nem térhet el egymástól.

| Rácspontonként | Mit jelent |
|---|---|
| kosz | mennyire takar |
| oldottság | mennyire lazult fel; ezt növeli a dörzsölés |
| hab | mennyi hab ül rajta |
| víz | mennyi víz áll vagy csorog rajta |

- **Szivacs:** 0,10 m törlés után teljes a hab, 0,15 m után oldódik a por.
- **Lehúzó:** elviszi a habot, a vizet és az oldott koszt. A két szélén 3 cm-es vízcsík marad. A következő, kicsit átfedő húzás ezt is felszedi, mint a valóságban.
- **Csorgás:** ahol sok a víz, cseppek indulnak lefelé 0,15–0,4 m/s sebességgel, kanyarogva, összeolvadva. A tiszta üvegen hagyott nyomuk 6 mp alatt felszárad, és nem rontja az eredményt.
- **Hab:** lassan, 1 cm/s sebességgel csúszik lefelé, közben a buborékjai pattannak.

A számítás 60-szor fut másodpercenként, állandó lépésközzel, magból ismételhetően.

## Kép: mitől élethű

**Az üveg a főszereplő**, erre megy a legtöbb munka:

- A koszos üvegen át a szoba homályos és fakó. A tiszta sávban éles, élénk, és megjelenik rajta az ég és a szemközti házak halvány tükörképe.
- A por szemcsés, a sárnak vastagsága és árnyéka van, a száradt eső nyoma látszik a sarkokban.
- A hab különböző méretű buborékokból áll, fényes peremmel, a széle foszlik. A szivacs előtt feltorlódik.
- A vízcseppek fejjel lefelé mutatják a mögöttük lévő képet, a csorgó víz megtöri.
- A lehúzó gumija meghajlik, előtte vízgyöngy fut, a végéről habos lé csöpög. A szivacs összenyomódik, és a mozgás irányába dől.
- Dörzsölésnél az üveg fénye finoman megremeg a kéz körül.

**A szobák** háromdimenziósak: ha a játékos oldalra lép, a nézőpont kicsit elmozdul, és a bútorok egymás mögül bukkannak elő. Az első változatban hat szoba van, egy menet ezekből négyet mutat, ismétlés nélkül:

| Szoba | Ki lakik benne | Mit csinál | Gegek |
|---|---|---|---|
| Cukrászda | mackó cukrász | tortát díszít; a végén felmutatja | az eldugult habzsák az orrára lő; az egér ellopja a cseresznyét, és tortadísznek tetteti magát; a kelt tészta kinyomja a kemence ajtaját |
| Nappali | cirmos macska | a szemével és a mancsával követi a szivacsot | lelöki a vázát, de az egér a robotporszívón elkapja és visszadobja; a kutya portréja kinyújtja a nyelvét; a kakukk napszemüveges |
| Akvárium | halak, teknős, polip | odaúsznak a kéz elé | a polip belülről mossa az üveget, és habszakálla nő; a gömbhal felfújódik, majd pörögve leereszt; a ládából napszemüveges rák int; a teknős nekiúszik az üvegnek |
| Játékbolt | villanyvasút, ugráló játékok | a vonat körbejár | a béka a dobozból ráijeszt a macira; a kacsa ledönti a tornyot; a malacpersely sapkában jön ki az alagútból; a nyuszi csak akkor dobol, ha nem figyelik |
| Múzeum | dinoszauruszcsontváz | ha senki nem figyeli, lopva megmozdul | akkorát tüsszent, hogy leesik az állkapcsa, és a farkával pöccinti vissza; a birka átsétál a szomszéd festménybe; a bagoly teremőr mindenről lemarad |
| Próbaterem | robotzenekar | a zene dobjára játszik | a cintányér elszáll, és kalap lesz belőle; a rádió pirítóst lő ki, a dobos elkapja; a basszista beszippantja a kottát, és konfettit tüsszent; az egér a nagydobban aludna |

Két játékosnál a két ablak a szoba egymás melletti részét mutatja, a falköz kimarad: így a középen zajló jelenet is látszik.

Emberalak egyikben sincs, így nem téveszthető össze a játékosokkal.

**A ház és a fény:** téglafal, fém ablakkeret, kopott korlát, lengő kötelek, a mélyben utca apró autókkal. A négy ablakkal telik a nap: reggel, dél, aranyló délután, este kivilágított várossal.

**A játékos** karcsú, teli, lyuk nélküli sziluett a saját színében, világító kesztyűvel és papuccsal, fényes tükörképként az üvegen. A kitöltése 60%-ban fed, hogy a mögötte maradt kosz is látsszon; a körvonala teljesen fed **(döntésem)**.

**Mit értek élethű alatt:** az üveg, a víz, a hab és a fény a valóság szabályai szerint viselkedik. A szobák és a lakóik kódból készülnek, ezért igényes 3D-s animációs filmre hasonlítanak, nem fényképre. Fotószerű állathoz megvásárolt vagy szkennelt modellek kellenének; ezt nem tervezem.

**Mozgás csökkentése:** az állvány nem leng, az emelkedés helyett lágy átúszás van, a nézőpont áll, harmadannyi a csepp és a buborék. Villanás és villódzás sehol nincs.

## Hang

Minden hang kódból készül, mint a többi játéknál.

- **Folyamatos hangok:** szivacs, habsercegés, a lehúzó nyikorgása, víz. A hangerejük a kéz sebességét követi, álló kéznél elhallgatnak. A nyikorgás halk, magasan levágott, hogy ne legyen bántó.
- **Jelzések:** pedál és vízsugár, folt eltűnik, matrica leválik, pókháló, galambszárny, szél, buborék, szakaszváltás, kész ablak, eredmény.
- **Zene:** saját, derűs, füttyös-basszusos dallam 104 BPM körül. Ablakonként egy új hangszer lép be. A mozdulatoknak nem kell a zenére esniük.

## Kamerapróba

A legnagyobb kockázat, hogy a törlés nem a kéz alatt történik, vagy a nyugvó kéz is mos. Ezt a látvány elkészítése előtt mérjük, egy játékossal, 40 mp alatt: vezetett hullámvonal mindkét kézzel, 6 pedál, majd 10 mp nyugodt állás.

| Mérés | Elég jó (döntésem) |
|---|---|
| a kéz eltérése a vezetett vonaltól, középérték | legfeljebb 0,12 m |
| a vonal menti sáv megtisztult része | legalább 85% |
| felismert pedál | legalább 5 a 6-ból |
| álló kézzel véletlenül megtörölt felület | legfeljebb 0,10 m² |
| késés a kameraképtől a rajzig | legfeljebb 120 ms (eddig 87 és 115 ms volt) |

Csak számokat ment, ide: `~/Library/Application Support/Habparade/proba.json`. Ha nem teljesül, előbb a szerszám méretén és a simításon állítunk.

## Megközelítések

**Hogyan rajzoljuk**

| Lehetőség | Előny | Hátrány | |
|---|---|---|---|
| SwiftUI `Canvas`, mint a Gyümölcsvihar | gyorsan kész | nincs homály, fénytörés, valódi hab | elvetve |
| **Saját Metal-rajzoló, mint a Buborékbúvár tengere** | élethű üveg, bevált minta, mintakép is készíthető vele | több munka az árnyalókkal | **ezt javaslom** |
| RealityKit vagy SceneKit | kész fények és árnyékok | a rácsból rajzolt üveget úgyis nekünk kell írni, két rajzolómód keveredne | elvetve |

**Honnan tudja, mi van a kézben**

| Lehetőség | Előny | Hátrány | |
|---|---|---|---|
| **Az ablak szakasza adja** | magától értetődő, két szép, külön ritmus | – | **ezt javaslom** |
| Egyik kézben szivacs, másikban lehúzó | így dolgoznak a profik | sok átnyúlás, könnyű összekeverni | elvetve |
| A játékos a vödörnél cserél | sok mozgás | megtöri a lendületet | elvetve; a mozgást a pedál adja |

**Hol fut az üveg számítása:** a processzoron, a `FoamCore`-ban. A grafikus kártyán finomabb lehetne, de onnan lassú visszaolvasni a pontozáshoz, és nem lehetne egyszerűen tesztelni.

## Felépítés

| Rész | Feladata |
|---|---|
| `FoamCore` (→ `BeatCore`) | üvegrács, szerszámok, szakaszok, foltok, meglepetések, pont, kamerapróba; képernyő nélkül tesztelhető |
| `FoamParade` (→ `BeatCore`, `FoamCore`, `MotionKit`, `SolidKit`) | képernyők, Metal-üveg, ház, szobák, hang, demó, mintaképek |
| `SolidKit` | közös 3D-alap: hálók, anyagok, mozgásfüggvények, árnyalók; a Gyümölcsvihar tájai is ezt használják |
| `BeatCore` | ide költözik a `FruitCore`-ból a `StrikeDetector`, mert a suhintáshoz itt is kell; a viselkedése nem változik |

- **Változatlanul használja:** `CameraController`, `PlayerOutlines`, `Lineup`, `HandTracker`, `StageMap`, `PlayerProfile`, `TaskPicker`, `RenderQuality`, `Synth`.
- **Egy képkocka útja:** testhelyzet → követett kéz és láb a színpadon → szerszám útja → rács → ebből pont és kép.
- **Rajzolás:** a szoba külön képre készül, annak homályosított változataiból és a rácsból áll össze az üveg. A sziluett és a feliratok efölött SwiftUI-ban vannak. A rács és a feliratok között nincs más kapcsolat, csak a `FoamCore` állapota.
- **Az appban:** negyedik plakát a játékválasztóban, **4**-es billentyű, `--foam-snapshots <mappa>` kapcsoló, `foam` demóvideó Annával és Bencével. A beállítások kulcsai `hab.` kezdetűek, az egyéni igazítás a közös `kozos.igazitas`.
- **Sebesség:** 1080p-ben a cél 60, legalább 50 kép/mp. Túlterhelésnél a `RenderQuality` csökkenti a felbontást.

## Építési sorrend

1. **Rács, szerszámok és kamerapróba** egyszerű rajzzal. Utána próba a tévé előtt, és csak jó eredménnyel megyünk tovább.
2. **Egy teljes ablak** Metal-üveggel, a macskás nappalival, egy játékossal. Itt dől el, elég élethű-e.
3. **Teljes játék:** négy ablak, két játékos, foltok, pedál, meglepetések, pont, eredmény.
4. **A többi öt szoba, napszakok, zene és hangok.**
5. **Bekötés, demó, átnézés.** A játék nem indul el, csak ha kéred.

Részletesen: [építési terv](../plans/2026-12-25-habparade.md).

## Mikor kész

- Azonos magból és mozdulatsorból mindig ugyanaz az üveg, pont és csillag jön ki.
- Folytonos a sáv akkor is, ha a kéz két képkocka között 0,5 m-t mozdul.
- Lelógó kéz és séta közben nem tisztul az üveg.
- A lehúzó minden ponton tisztít, ahol átmegy.
- Aki kimegy a képből, nem veszít pontot, időt vagy csillagot.
- Aki végzett, 1 mp-en belül kap buborékot.
- Láthatatlan bokával is végigjátszható.
- Fél másodperces akadás után a játék ideje nem ugrik előre.
- Mintaképek 1920 és 1280 szélességben: minden szakasz, minden szoba, mind a négy napszak, egy és két játékos, csökkentett mozgás.
- A többi játék összes tesztje átmegy.

## Nem cél az első változatban

Egymás elleni verseny, vásárolható eszközök, saját zene betöltése, ritmusra törlés, kör közbeni beszállás, több épület.

## Az építőre bízva

Az árnyalók és a 3D-s alakok részletei, a foltok pontos rajza, a hangok felépítése, a fájlok felosztása, a buborékok pontos üteme.
