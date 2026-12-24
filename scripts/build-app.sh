#!/bin/bash
# Kiadási fordítás és aláírt alkalmazás összeállítása a build mappába.
set -euo pipefail
cd "$(dirname "$0")/.."

APP=build/BeatMotion.app

swift build -c release --product BeatMotion
BIN="$(swift build -c release --show-bin-path)"

# Az ikon a tárban van; csak akkor készül újra, ha hiányzik vagy a rajzoló változott.
if [[ ! -f Resources/AppIcon.icns || scripts/make-icon.swift -nt Resources/AppIcon.icns ]]; then
    swift scripts/make-icon.swift build/AppIcon.iconset
    iconutil -c icns build/AppIcon.iconset -o Resources/AppIcon.icns
fi

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN/BeatMotion" "$APP/Contents/MacOS/"
cp Resources/Info.plist "$APP/Contents/Info.plist"
cp Resources/AppIcon.icns "$APP/Contents/Resources/"
xattr -cr "$APP"

# Fejlesztői tanúsítvánnyal aláírva a kamera- és hangengedély az újrafordítások után is megmarad.
# A tanúsítvány nevét nem írjuk ki, csak a lenyomatát használjuk.
IDENTITY="$(security find-identity -v -p codesigning 2>/dev/null | awk '/"Apple Development/ { print $2; exit }')"
SIGNED=""
if [[ -n "$IDENTITY" ]]; then
    # 30 mp után feladjuk, ha a kulcskarika párbeszédablaka megakasztaná.
    if perl -e 'alarm 30; exec @ARGV' codesign --force --sign "$IDENTITY" "$APP" >/dev/null 2>&1; then
        SIGNED=1
        echo "Aláírás: Apple Development tanúsítvány."
    else
        echo "A tanúsítványos aláírás nem sikerült (vagy a kulcskarika engedélyre várt)."
    fi
fi
if [[ -z "$SIGNED" ]]; then
    codesign --force --sign - "$APP"
    echo "Aláírás: helyi (ad hoc). Újrafordítás után a macOS újra kérheti az engedélyeket."
fi

codesign --verify --strict "$APP"
echo "Kész: $APP"
