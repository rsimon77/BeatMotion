# BeatMotion – macOS táncos ritmusjáték

**Munkanév:** BeatMotion  
**Célplatform:** macOS, Apple Silicon, MacBook Air M5  
**Játékosok:** 1–2 fő  
**Külső eszközigény:** nincs  
**Elsődleges megjelenítő:** nappali TV

Az alkalmazást úgy tervezném meg, hogy Rebeka és Regina önállóan is tudja használni, és egy YouTube-link bedobásával új zenére játszhassanak.

## 1. Felhasználói élmény

1. Elindítod az alkalmazást.
2. Bedobod a YouTube-linket az ablakba.
3. Az alkalmazás betölti a videót.
4. Beállítja vagy bekéri a zene ritmusát.
5. Generál egy egyedi pályát.
6. A kamera felismeri a játékosokat.
7. Három másodperces visszaszámlálás után indul a játék.
8. A végén megjelenik az eredmény és a ranglista.

A már beállított zenéket elmenti, így legközelebb egyetlen kattintással indíthatók.

## 2. A játék látványvilága

A küldött videó hangulatából kiindulva saját, háromdimenziós látványvilágot készítenék.

- Végtelen, neonfényes pálya
- Zenére pulzáló környezet
- Közeledő színes akadályok
- Mozdulatokat előre bemutató emberalak
- Részecskeeffektek sikeres találatkor
- Valós idejű pontszám és COMBO
- Játékosonként eltérő színvilág

### Választható pályák

| Pálya | Látványvilág |
|---|---|
| Neon Highway | A küldött videóhoz hasonló futurisztikus út |
| Cyber Tokyo | Éjszakai japán nagyváros |
| Candy World | Édességek, cukorkák, szivárvány |
| Crystal Galaxy | Világűr, kristályok, bolygók |
| Magic Forest | Varázserdő, szentjánosbogarak |
| Disco Fever | Retró diszkó, lézerfények |
| Christmas Run | Havas karácsonyi világ |
| Volcano Rush | Láva, vulkánok, tüzes akadályok |

A játékos bármelyik zenéhez bármelyik pályát kiválaszthatja.

## 3. YouTube-integráció

Ez lenne az alkalmazás egyik legfontosabb funkciója.

### Támogatott bevitel

- YouTube-link beillesztése ⌘+V kombinációval
- Böngészőből drag & drop
- Rövidített `youtu.be` linkek
- YouTube Shorts-linkek
- YouTube-lejátszási listák
- Helyi MP3, WAV, FLAC, M4A fájlok
- Helyi MP4 videók

### Technikai megvalósítás

A hivatalos YouTube IFrame Player API-t használnám egy WKWebView komponensben.

Fontos korlátozás, hogy a YouTube szabályai tiltják a hangsáv leválasztását, a lejátszó elrejtését és letakarását. Emiatt a videó külön látható panelen futna a játék mellett. [developers.google.com](https://developers.google.com/youtube/terms/required-minimum-functionality?utm_source=chatgpt.com)

A lejátszási pozíció lekérdezhető, így ehhez szinkronizálható a pálya. [developers.google.com](https://developers.google.com/youtube/iframe_api_reference?utm_source=chatgpt.com)

### Ritmusfelismerés

| Funkció | YouTube | Helyi zenefájl |
|---|---|---|
| Lejátszás | ✅ Ha beágyazható | ✅ |
| Automatikus BPM-elemzés közvetlenül a hangból | Korlátozott | ✅ |
| Külső BPM-adatbázis | ✅ Ha van találat | ✅ |
| Manuális ritmusbeállítás | ✅ | ✅ |
| Automatikus pályagenerálás | ✅ Ritmusadatok alapján | ✅ |
| Refrénfelismerés hangból | ❌ | ✅ Tervezett |
| Offline működés | ❌ | ✅ |

YouTube esetén egy **Tap to Beat** funkciót is beépítenék. Elindul a zene, te pedig 8–16 alkalommal ráütsz a szóközre a ritmus szerint. A rendszer ebből kiszámolja a BPM-et és az ütemkezdetet.

Ezt zenénként egyszer kellene megcsinálni, állandó tempójú számoknál.

## 4. Mozgásfelismerés

Natív macOS-es alkalmazásként első körben az Apple Vision frameworköt választanám. Képes emberi testpozíciók felismerésére élő kameraképen. [Apple Developer Documentation](https://developer.apple.com/documentation/vision/vndetecthumanbodyposerequest?utm_source=chatgpt.com)

Alternatív motorként megtartanám a MediaPipe Pose-t.

### Felismerhető mozdulatok

| Mozdulat | Felismerés alapja |
|---|---|
| Bal kéz felemelése | Csukló és váll pozíciója |
| Jobb kéz felemelése | Csukló és váll pozíciója |
| Mindkét kéz fel | Mindkét csukló fejmagasság felett |
| Terpesz | Bokák közötti távolság |
| Ugrás | Csípő és bokák függőleges elmozdulása |
| Guggolás | Térdszög és csípőmagasság |
| Balra, jobbra hajlás | Törzs dőlésszöge |
| Taps | Csuklók közeledése |
| Kézkeresztezés | Csuklók relatív helyzete |
| Térdemelés | Térd és csípő viszonya |
| Csillagugrás | Kar- és lábmozgás kombinációja |
| Bokszolás | Kar kinyújtása és sebessége |

### Automatikus kalibráció

A játék induláskor beméri:

- Testmagasságot a kameraképen
- Vállszélességet
- Karhosszúságot
- Alaphelyzetet
- Mozgástartományt
- Rendelkezésre álló játékteret

Így ugyanaz a pálya használható Rebekával, Reginával vagy akár veled is.

## 5. Játékmódok

| Mód | Leírás |
|---|---|
| **Classic** | A küldött videóhoz hasonló ritmusjáték |
| Dance Battle | Két játékos egymás ellen |
| Co-op | Közös pontszám, együttműködés |
| Mirror | A bemutatott testtartás utánzása |
| Obstacle Run | Ugrálás, guggolás, akadálykerülés |
| Freeze Dance | Megálló zenénél mozdulatlanná kell válni |
| Endless | Folyamatos játék több zenével |
| Family Party | Több játékos felváltva versenyez |
| Training | Egyes mozdulatok gyakorlása |
| Freestyle | Szabad tánc, aktivitásalapú pontozással |

### Kétjátékos mód

Regina és Rebeka egyszerre játszhatna.

- Regina: lila
- Rebeka: türkiz
- Külön pontszám
- Külön COMBO
- Külön nehézségi szint
- Közös zene
- Közös vagy osztott pálya

A kamera a játékosok pozíciója és előző képkockák alapján követné a személyazonosságukat, arcfelismerés nélkül.

## 6. Pontozási rendszer

A rendszer a mozdulat pontosságát és időzítését egyaránt értékelné.

| Minősítés | Időeltérés | Alappont |
|---|---:|---:|
| PERFECT | ±80 ms | 1000 |
| GREAT | ±150 ms | 750 |
| GOOD | ±250 ms | 500 |
| OK | ±400 ms | 250 |
| MISS | 400 ms felett | 0 |

Ezek induló paraméterek, amelyeket valódi kamerás tesztelés után finomítanék.

### COMBO szorzó

- 10 találat: ×1,2
- 25 találat: ×1,5
- 50 találat: ×2
- 100 találat: ×3
- 200 találat: ×4

A gyerek módban nagyobb időzítési tolerancia lenne, és a játékosokat kameraérzékelési hiba miatt nem büntetné a rendszer.

## 7. Intelligens pályagenerátor

Minden zenéhez automatikusan készülne mozdulatsor.

A generátor figyelembe venné:

- BPM
- Zene hosszúsága
- Nehézségi szint
- Játékosok száma
- Engedélyezett mozdulatok
- Egymást követő mozdulatok fizikai teljesíthetősége
- Pihenőszakaszok
- Ismétlődő kombinációk

### Nehézségi szintek

| Szint | Mozdulat/perc | Jellemző |
|---|---:|---|
| Kids | 20–35 | Egyszerű, látványos mozdulatok |
| Easy | 35–50 | Könnyű kombinációk |
| Normal | 50–75 | Teljes test használata |
| Hard | 75–110 | Gyors kombinációk |
| Expert | 110–150 | Összetett ritmusváltások |

Külön kapcsolóval kikapcsolható lenne az ugrálás, például esti játékhoz.

## 8. Technológiai architektúra

Mivel dedikáltan Macre készülne, natív Swift alapú megoldást választanék.

| Komponens | Technológia |
|---|---|
| Programozási nyelv | Swift 6 |
| Felhasználói felület | SwiftUI |
| 3D grafika | Metal + MetalKit |
| Kamerakezelés | AVFoundation |
| Testfelismerés | Apple Vision |
| Alternatív testfelismerés | MediaPipe Pose |
| Helyi hangelemzés | Accelerate / vDSP |
| Helyi zenelejátszás | AVAudioEngine |
| YouTube | WKWebView + IFrame API |
| Adatbázis | SwiftData |
| Pályaformátum | JSON |
| Párhuzamos feldolgozás | Swift Concurrency |
| Tesztelés | Swift Testing, XCTest |
| Profilozás | Instruments |

### Logikai felépítés

```mermaid
flowchart TD
    A["BeatMotion"] --> B["Zenelejátszás"]
    A --> C["Kamerakezelés"]
    A --> D["Játékmotor"]

    B --> E["YouTube Player"]
    B --> F["Helyi zenék"]
    E --> G["Időszinkronizáció"]
    F --> G

    C --> H["Testpozíció felismerése"]
    H --> I["Mozdulatok osztályozása"]

    D --> J["Pályagenerátor"]
    G --> J
    J --> K["Ritmusmotor"]
    I --> L["Pontozás"]
    K --> L

    L --> M["Metal 3D megjelenítés"]
    L --> N["Eredmények és profilok"]
```

A grafikai motor, a kamerafeldolgozás és a pontozás egymástól függetlenül futna. Egy lassabb kameraképkocka nem akaszthatná meg a grafikai megjelenítést.

## 9. Teljesítménycélok az M5-ös Airen

| Paraméter | Célérték |
|---|---:|
| Grafikai felbontás | 1920 × 1080 |
| Grafika | 60 FPS |
| Kamera | 1280 × 720 |
| Kamerafeldolgozás | 30 FPS |
| Mozgásfelismerés | 20–30 FPS |
| Érzékelési késleltetés | 100 ms alatt |
| Memóriahasználat | 2 GB alatt |
| Játékosok | 2 fő |
| Indítás | 3 másodperc alatt |

Ezek tervezési célértékek, mérés nélkül nem garantálhatók.

A ventilátor nélküli MacBook Air miatt adaptív grafikai minőségszabályozást is beépítenék, hogy hosszabb játék alatt is stabil maradjon a teljesítmény.

## 10. Adatmodell

A pályák hordozható JSON-formátumot kapnának.

```json
{
  "title": "Family Dance",
  "source": {
    "type": "youtube",
    "videoId": "GBlqIcME5xQ"
  },
  "bpm": 120,
  "offsetMs": 350,
  "difficulty": "normal",
  "theme": "neon_highway",
  "seed": 20261223,
  "events": [
    {
      "beat": 4,
      "action": "raise_left_hand"
    },
    {
      "beat": 6,
      "action": "raise_right_hand"
    },
    {
      "beat": 8,
      "action": "jump"
    }
  ]
}
```

A BPM és az időeltolás itt szemléltető érték, nem a linkelt videó mért adata.

A `seed` biztosítaná, hogy ugyanahhoz a zenéhez ugyanaz a pálya újragenerálható legyen.

## 11. Profilok és motiváció

Minden családtagnak saját profilja lehetne.

- Egyéni avatar
- Kedvenc zenék
- Legjobb eredmények
- Összes eltáncolt perc
- Leghosszabb COMBO
- Megszerzett trófeák
- Feloldható pályák
- Saját nehézségi beállítások

A kameraképek kizárólag helyben, memóriában lennének feldolgozva. Nem készülne felvétel, és a kamerakép nem kerülne felhőbe.

## 12. Fejlesztési ütemterv

| Fázis | Tartalom | Becsült munka |
|---|---|---:|
| 1. Technikai prototípus | Kamera, testfelismerés, teljesítménymérés | 12–20 óra |
| 2. Mozgásmotor | Kalibráció, mozdulatfelismerés | 20–30 óra |
| 3. Zenei motor | YouTube, helyi zenék, szinkronizáció | 20–35 óra |
| 4. Játékmotor | Pályagenerálás, pontozás | 25–40 óra |
| 5. Grafika | Első teljes 3D neonpálya | 30–50 óra |
| 6. Multiplayer | Két játékos követése | 15–25 óra |
| 7. Felület | Profilok, zenetár, beállítások | 20–30 óra |
| 8. Optimalizálás | Tesztelés, finomhangolás | 20–40 óra |
| **Összesen** | **Első teljes verzió, egy pályatémával** | **162–270 óra** |

## 13. Amit különösen fontosnak tartok

Három technikai kockázatot kellene már a fejlesztés legelején validálni.

1. **YouTube-szinkronizáció.** Reklámok, pufferelés, változó tempójú zenék, beágyazási korlátozások.
2. **Két játékos stabil követése.** Különösen takarás és helycsere esetén.
3. **TV késleltetése.** HDMI-kapcsolatot és Game Mode-ot használnék, beépített késleltetéskalibrációval.

A YouTube-linkes működés megvalósítható a beágyazható videóknál, de a teljesen automatikus, zeneileg pontos pályagenerálás helyi hangfájlokkal lenne a legmegbízhatóbb.

**A meglévő MacBookoddal és tévéddel indulnék.** 