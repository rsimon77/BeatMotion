# BeatMotion 1. verzió – terv

Állapot: jóváhagyva 2026-12-23. Alap: a projekt gyökerében lévő eredeti leírás.

## Cél
Magyar nyelvű, natív macOS táncos ritmusjáték TV-re. Rebeka és Regina (feltételezésünk szerint)
felnőtt segítsége nélkül bedobnak egy zenét, és a kamera előtt játszanak. Ezért a BPM automatikus.

## Az 1. verzió tartalma
- YouTube-link vagy helyi zene/videó → BPM-felismerés → kalibráció → 3-2-1 → játék → eredmény.
- Zenetár: a felismert ritmus mentése, egykattintásos újraindítás.
- Classic mód, 1–2 játékos. Regina lila, Rebeka türkiz; külön pont, COMBO, nehézség.
- Mozdulatok: bal/jobb/két kéz fel, terpesz, guggolás, balra/jobbra hajlás, taps, kikapcsolható ugrás.
- Neon Highway, Metal 3D, mozdulatot előre mutató figurával.
- Kids (alapértelmezett), Easy, Normal.
- Bizonytalan ritmus: jelzés, felezés/duplázás, kopogás.

## Menet közben kért kiegészítések (2026-12-23)
- **Folyamatos BPM:** a YouTube-klipen belül változhat a zene és a tempó, ezért a játék végig figyel.
  Váltás után néhány másodperccel a hátralévő pálya az új tempóhoz igazodik, a pontszám megmarad,
  és a megtanult ritmus a zenével együtt mentődik. Helyi fájlnál a váltások előre ismertek.
- **Generált látvány:** futurisztikus, színes neon-retró világ, zenénként véletlen, a hangzáshoz igazodva.
- **Neon sziluett:** a játékképernyő sarkában a felismert játékosok valódi körvonala, saját színükkel.
  Csak a memóriában készül, és a YouTube-videót nem takarja.

## Nem része
Többi pálya és játékmód, trófeák, lejátszási listák, külső BPM-adatbázis, MediaPipe.

## Korlátok
- A YouTube-videó mindig látható, takaratlan, saját panelen fut, hivatalos IFrame lejátszóval.
- A kamerakép csak memóriában van. A belehallgatott hang sem kerül mentésre.
- Kameraérzékelési hiba miatt nincs büntetés.
- A grafika, a kamera és a pontozás nem akaszthatja meg egymást.

## Megközelítések
1. **Belehallgatás (választott):** az app 15–20 mp-ig elemzi a Mac által lejátszott hangot.
   Automatikus; egyszeri macOS-engedély kell, a YouTube szabályai szempontjából szürke zóna.
2. Kopogás: szabályos, de nem automatikus. Tartaléknak marad.
Helyi fájlnál közvetlen, teljesen automatikus elemzés.

## Az építőre bízva
Kódszerkezet, elemző algoritmus, vizuális részletek, tárolási forma.

## Ellenőrzés
Az elemzés, pályagenerálás, pontozás és mozdulatfelismerés automatikus tesztet kap.
A mozgáskövetés tűréseit a család a TV előtt teszteli.
