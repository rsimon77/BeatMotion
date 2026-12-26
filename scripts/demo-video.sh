#!/bin/bash
# 30 másodperces demóvideók a build/demo mappába, ablak és kamera nélkül. Kell hozzá az ffmpeg.
# Használat: scripts/demo-video.sh [dance|dive|fruit|foam]…   Kész program megadható: BIN=…/BeatMotion
set -euo pipefail
cd "$(dirname "$0")/.."

if [[ -z "${BIN:-}" ]]; then
    swift build -c release --product BeatMotion
    BIN="$(swift build -c release --show-bin-path)/BeatMotion"
fi
OUT=build/demo
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
mkdir -p "$OUT"

PARTS=3 FRAMES=900
for game in "${@:-dance dive fruit foam}"; do for game in $game; do
    size=$((FRAMES / PARTS)) pids=()
    : > "$TMP/$game.txt"
    for ((p = 0; p < PARTS; p++)); do
        "$BIN" --demo-video "$game" $((p * size)) $size |
            ffmpeg -v error -y -f rawvideo -pix_fmt rgb0 -s 1920x1080 -r 30 -i - \
                -vf "scale=out_color_matrix=bt709:out_range=tv,format=yuv420p" -colorspace bt709 -color_primaries bt709 -color_trc bt709 \
                -c:v libx264 -preset medium -crf 22 "$TMP/$game-$p.mp4" &
        pids+=($!)
        echo "file '$TMP/$game-$p.mp4'" >> "$TMP/$game.txt"
    done
    for pid in "${pids[@]}"; do wait "$pid"; done
    "$BIN" --demo-sound "$game" "$TMP/$game.wav"
    name=BeatMotion-demo; [[ "$game" == dive ]] && name=Buborekbuvar-demo
    [[ "$game" == fruit ]] && name=Gyumolcsvihar-demo
    [[ "$game" == foam ]] && name=Habparade-demo
    ffmpeg -v error -y -f concat -safe 0 -i "$TMP/$game.txt" -i "$TMP/$game.wav" -c:v copy -c:a aac -b:a 192k -t 30 \
        -movflags +faststart "$OUT/$name.mp4"
    echo "Kész: $OUT/$name.mp4"
done; done
