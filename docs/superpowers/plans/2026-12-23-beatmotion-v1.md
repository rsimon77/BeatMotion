# BeatMotion v1 Implementation Plan

> **For agentic workers:** execute with superpowers:executing-plans (native, in-session). Steps use `- [ ]`.

**Goal:** Magyar nyelvű macOS táncjáték automatikus BPM-felismeréssel, kamerás mozgáskövetéssel.

**Architecture:** Swift package. `BeatCore` (tiszta logika, tesztelt, UI nélkül) + `BeatMotion` (SwiftUI app: lejátszók, kamera, Metal). `scripts/build-app.sh` készít aláírt `.app`-ot, mert a kamera- és hangengedélyhez bundle kell.

**Tech Stack:** Swift 6, SwiftUI, MetalKit, Vision, AVFoundation, Accelerate, WKWebView, Core Audio process tap, Swift Testing.

**Spec:** `docs/superpowers/specs/2026-12-23-beatmotion-v1-design.md`

## Global Constraints
- macOS 15+, Apple Silicon, külső függőség nélkül. Minden felhasználói szöveg magyar.
- Kamerakép és belehallgatott hang nem kerül lemezre. YouTube-videó mindig látható és takaratlan.
- Időablakok: PERFECT 80, GREAT 150, GOOD 250, OK 400 ms → 1000/750/500/250; Kids ×1,5.
- COMBO: 10→1,2; 25→1,5; 50→2; 100→3; 200→4. Mozdulat/perc: Kids 20–35, Easy 35–50, Normal 50–75.
- Érzékelési kiesés nem törheti meg a COMBO-t.

## Review Focus
1. Néma vagy ritmus nélküli hang → `nil`/alacsony bizonyosság, nem kitalált BPM (Task 1).
2. YouTube-reklám/pufferelés → az óra megáll, a belehallgatás újraindul (Task 3).
3. Lábak nem látszanak → csak felsőtestes mozdulatok (Task 2).
4. Játékosok keresztezik egymást vagy egyikük kilép → azonosság megmarad (Task 2).
5. Nagyon rövid zene → üres vagy rövid pálya, nincs összeomlás (Task 2).

### Task 1: Ritmus
Files: `Sources/BeatCore/{BeatGrid,BeatAnalyzer,TapTempo}.swift`, `Tests/BeatCoreTests/RhythmTests.swift`
Produces: `BeatGrid(bpm:anchors:confidence:)`, `.time(atBeat:)`, `.beat(at:)`, `.scaled(by:)`, `.refined(with:)`; `BeatAnalyzer.analyze(samples:sampleRate:startTime:) -> BeatGrid?`; `TapTempo.grid(from:) -> BeatGrid?`
- [ ] Tesztek: szintetikus dob 75/100/120/128/150 BPM-en ±0,3 BPM (oktáv nem tévedhet), fázishiba <30 ms; csend és zaj; tempóváltó sáv; felezés/duplázás; finomítás megőrzi az ütemszámozást
- [ ] Megvalósítás: spektrális fluxus → autokorreláció tempópriorral → DP ütemkövetés → egyenes illesztése, ha a tempó állandó
- [ ] `swift test` zöld, commit

### Task 2: Játéklogika
Files: `Sources/BeatCore/{Move,Chart,Scoring,Pose,MoveDetector,PlayerTracker}.swift` + tesztek
Produces: `Move`, `Difficulty`, `Chart.generate(...)`, `Judge`, `BodyPose`, `Calibration`, `MoveDetector`, `PlayerTracker`
- [ ] Tesztek: sűrűség tartományban, determinisztikus seed, ugrástiltás, minősítési határok, COMBO, kihagyás nem büntet, minden mozdulat felismerése, követés keresztezésnél
- [ ] Megvalósítás, `swift test` zöld, commit

### Task 3: Zene
Files: `Sources/BeatCore/{YouTubeLink,SongClock}.swift`, `Sources/BeatMotion/Music/*.swift`
Produces: `YouTubeLink.videoID(from:)`, `SongClock`, `MusicPlayer` protokoll, `LocalPlayer`, `YouTubePlayer`, `SystemAudioTap`, `ListeningSession`
- [ ] Tesztek: linkformák, óra megállása és ugrása; megvalósítás; commit

### Task 4: Kamera
Files: `Sources/BeatMotion/Camera/*.swift` – `CameraController` 720p/30, Vision, `[BodyPose]` időbélyeggel, előnézet

### Task 5: Neon Highway
Files: `Sources/BeatMotion/Render/*.swift` – egyetlen primitív: izzó 3D szakasz; háttér shaderből; előrejelző figurák, élő játékosfigura, részecskék; adaptív felbontás

### Task 6: Felület
Files: `Sources/BeatMotion/{App,Library,UI}/*.swift` – kezdőlap/zenetár, felismerés, ritmusjavítás, kalibráció, játék, eredmény, beállítások

### Task 7: Ellenőrzés
`scripts/build-app.sh`, demó mód képernyőképekhez, README, független kódátnézés
