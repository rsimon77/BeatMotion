# BeatMotion

**English** | [Magyar](README.hu.md)

A collection of four camera-controlled motion games for the Mac and a TV, for one or two players. The Mac's camera
watches the players, and they play with their hands, feet and whole body. No controller is needed.

| Game | What you do |
| --- | --- |
| [BeatMotion](#beatmotion-the-dance-game) | Dance to any YouTube link or music file; the game finds the beat by itself |
| [Bubble Diver](#bubble-diver-buborékbúvár) (*Buborékbúvár*) | Plug the leaks in a glass dome at the bottom of the sea |
| [Fruit Storm](#fruit-storm-gyümölcsvihar) (*Gyümölcsvihar*) | Slice flying fruit by hand and kick the rolling ones |
| [Foam Parade](#foam-parade-habparádé) (*Habparádé*) | Wash the windows of a tall building from a hanging platform |

The in-game interface is in Hungarian. In this document, button names are given in Hungarian with an English translation.

Written in Swift 6 with SwiftPM, for macOS 15 and later, with no external dependencies. The graphics are drawn in code,
and the three mini-games also generate their own music and sound effects.

## Build and run

You need an Apple Silicon Mac with macOS 15 or later and Xcode (Swift 6).

```sh
./scripts/build-app.sh
open build/BeatMotion.app
```

Start the game from the finished `.app`, not with `swift run`, because of the camera and audio permissions.

Run the tests with:

```sh
swift test
```

If the Mac has an "Apple Development" certificate, the script signs with it, so permissions survive a rebuild.
Otherwise it uses a local (ad hoc) signature, and macOS may ask for permission again.

A five-second musical intro plays at launch; any key or click skips it. The game picker comes next.

## Permissions and privacy

- **Camera:** used to recognise movements and draw the players' silhouettes. The image exists only in memory; it is
  never written to disk or sent over the network.
- **System audio recording:** used only with YouTube music, to detect the beat. The audio is never saved.

The games store only names, settings, the song list, scores and measured numbers, locally, under `~/Library/Application Support`.

If you denied a permission by accident, open System Settings → Privacy & Security → Camera, or Screen & System Audio
Recording, and then restart the game.

## Setting up at the TV

- Connect the Mac to the TV over HDMI and switch the TV to **game mode**; otherwise the picture lags.
- Keep the MacBook open below or beside the TV, with its camera facing the players.
- Stand about **2–3.5 metres** away, visible from head to toe. If your feet are not visible, the dance game uses only
  upper-body moves.
- Light should come from the front or above. A window or lamp behind you makes recognition harder.
- Stand still for about a second and a half during calibration. With two players, be in the picture at the same time;
  the player on the left is the first player.
- If the scoring regularly judges your moves as late, adjust the picture delay in the settings (default: 50 ms).
- Jumps can be turned off for evening play.

## BeatMotion, the dance game

Paste a YouTube link or add a music file. The game finds the beat, and the camera checks whether you make the moves in
time. One player is gold and the other green, each with their own score and combo. A YouTube link with a timestamp
(`t=98s`) starts from that point.

**Difficulty.** There are three levels: easy, medium and hard. The level you choose stays for the whole song by default.
Automatic level changes can be turned on in the settings: you then move up after 27 of the last 36 moves succeed.

**Moves.** There are 29 moves: stomps, hops, jumps, steps, squats, side kicks, punches, claps, raised and spread arms,
leans and combinations. Each song gets its own dance figures, and replaying it does not repeat the same dance.

**The track.** Shapes come towards you at the place where your body part has to be:

- Round shapes are for hands, square ones for feet, and the large double ring for the upper body.
- Cyan is always left and pink is always right. Gloves and shoes are marked B (*bal*, left) and J (*jobb*, right).
- Long obstacles also rush in: a wall on one side (stand on the other), walls on both sides (stand in the middle), a low
  block (straddle it), a beam (squat) and a floor strip (keep your foot on it). Captions and arrows explain the first few.
- Now and then a silly shape such as a duck, doughnut or octopus arrives; hitting it earns 500 bonus points.

**Following the music.** Every dance opens with a light tunnel and a 32-beat warm-up. With YouTube music the game then
listens live: the moves and the speed of the track follow calm parts and choruses, and low drum hits tend to bring foot
moves while snares bring hand moves. Boombox speakers beside the road pulse with the beat, at most three times a second,
and only gently when macOS "Reduce motion" is on.

**Places.** The road visits a different location every half minute: a Paris street, a moonlit city, a candy land, a
crystal cave, an underwater world, a canyon, a space station and randomly generated neon worlds. Winter and Christmas
songs get a snowy world.

**Preparing a song.** The *Előkészítés* (Prepare) button makes the game listen to a YouTube clip once, quietly, or analyse
a local file in a few seconds. It then knows in advance where the chorus comes, and for YouTube clips it also picks a
location that suits the colours of the video. Songs can be played without preparation too.

**Camera and video panels.** The **K** key toggles the camera image and the **V** key the music video. Movements are still
tracked when the camera image is hidden.

**Hand trial.** *Kézpróba* in the settings takes a minute and measures how well the camera recognises the dance moves.

### How the beat is detected

The program looks for sudden rises in energy (drums, bass, new notes), measures how often they repeat to get the tempo,
and then locates the individual beats.

- **Local files** are analysed directly.
- **YouTube** audio cannot be extracted, so the app listens to what the Mac is playing, for roughly 10–25 seconds, and
  keeps listening during play. If the tempo changes, the moves follow within a few seconds and the score is kept. Nothing
  else should be playing on the Mac.
- What it learns is saved with the song, so tempo changes are in the right place next time.

If the result is uncertain, the app says so. You can halve or double the tempo, or tap the beat with the space bar (at
least 8 taps).

## Bubble Diver (*Buborékbúvár*)

You stand in a glass dome deep under the sea. Put your hands or feet on the leaks until they seal. There are three waves,
three difficulty levels and a shared score for one or two players.

If you miss a leak, water pours in, and if the dome fills up, both players lose. In the second and third waves a large
animal swims into the glass, and the crack has to be sealed together. Sometimes a funny creature peeks out of a leak;
touching it earns 200 points. Outside the dome, schools of fish, dolphins and a whale swim by.

Still to come: a tutorial, more locations, hand-operated buttons and joining mid-game.

## Fruit Storm (*Gyümölcsvihar*)

Slice the flying fruit with your hands, kick the rolling melons and coconuts, and do not touch the cactus. There are three
waves, three difficulty levels and a shared score for one or two players. A giant melon arrives near the end of each wave:
two players must hit it together, and a single player must hit it three times.

There are five animated 3D locations: a beach, a jungle waterfall, an orchard, snowy mountains and a moon base. You can
also ask for a surprise.

## Foam Parade (*Habparádé*)

Cover the dirty window in foam with a sponge in each hand, then pull it clean strip by strip with the squeegee. The room
behind the glass gradually appears. You climb four floors from morning to evening, with different rooms each time: a
bakery, a living room, an aquarium, a toy shop, a museum and a rehearsal room.

- When the sponge dries out, step on the **pedal** by your feet. The bottom of the window can also be scrubbed with a foot.
- Rub off mud, peel stickers from the corner and sweep away cobwebs. Shoo the pigeon before it leaves a spot.
- Squat when the **wind** comes. Finish a clean window with one big two-handed pull, and the platform rises.
- Each player has their own window; time and score are shared. You cannot lose, only earn fewer stars.

## Camera trials and personal adjustment

Each of the three mini-games has a *Kamerapróba* (Camera trial) that checks how well the camera sees you.

In Fruit Storm and Foam Parade, *Egyéni igazítás* (Personal adjustment) remembers how far each player can reach, how fast
they react and which moves suit them, and adapts the tasks. This is a handful of numbers stored locally, and it can be
deleted with *Profilok törlése* (Delete profiles) in Fruit Storm.

## Project layout

| Target | Contents |
| --- | --- |
| `BeatCore` | Shared rules and calculations, without UI |
| `MotionKit` | Shared camera, sound and display code |
| `SolidKit` | Shared 3D drawing for Fruit Storm and Foam Parade |
| `BubbleCore`, `FruitCore`, `FoamCore` | Testable rules of each mini-game |
| `BubbleDiver`, `FruitStorm`, `FoamParade` | Views, drawing and sound of each mini-game |
| `BeatMotion` | The app itself, the game picker and the dance game |

The design documents and plans are in `docs/superpowers`, in Hungarian.

`scripts/demo-video.sh` renders a 30-second demo video of each game into `build/demo`. It opens no window and uses no
camera: two simulated players play by the real rules to original music. It needs `ffmpeg`.

## Known limitations

- Beat detection can settle on half or double the tempo, and is uncertain with music that has no clear rhythm, starts
  slowly or changes a lot.
- Some YouTube videos cannot be played in other apps because the uploader does not allow it.
- During YouTube ads the track usually stops and waits; try this on your own setup.
- Camera tolerances still need more testing in front of a TV. Poor light, loose clothing or one player covering the other
  can affect recognition. In the dance game, a move you make while out of sight is skipped, not counted as a mistake.
- Players are tracked by position, without face recognition, so they can be swapped if one hides the other for long.

## About YouTube

Videos play in the official YouTube player, in an always visible and uncovered panel. When the video is turned off, the
music continues and the player stays in the corner at 200×200 points, as YouTube's rules require.

Listening to the played audio is a **grey area** under YouTube's terms of service: the audio is neither saved nor shared,
but the terms do not explicitly allow it either. The project was made for private home use. To be on the safe side, play
with local music files.
