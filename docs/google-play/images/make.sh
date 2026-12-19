#!/usr/bin/env bash
# Draws the Google Play pictures again. Run the app's tests first: they make android/app/build/shots.
# Usage: make.sh <chrome> <magick>
set -euo pipefail
cd "$(dirname "$0")"
page="file:///$(pwd -W)/store.html"; profile="$(mktemp -d)"
draw() { # name, hash, width, height
  "$CHROME" --headless=new --disable-gpu --no-first-run --user-data-dir="$(cygpath -w "$profile")" --allow-file-access-from-files \
    --hide-scrollbars --force-device-scale-factor=1 --window-size="$3,$4" --virtual-time-budget=4000 \
    --screenshot="$(pwd -W)/$1.png" "$page#$2" >/dev/null 2>&1
  "$MAGICK" "$1.png" -alpha off -strip "PNG24:$1.png"
}
CHROME="$1"; MAGICK="$2"
for n in 1 2 3 4 5 6 7 8; do draw "phone-$n" "$n" 1080 1920; done
draw feature feature 1024 500
"$MAGICK" ../../../progressive/phase-08/WaqarXcodeStarter/App/Assets.xcassets/AppIcon.appiconset/Waqar-AppIcon-1024.png -resize 512x512 -strip PNG32:icon.png
"$MAGICK" identify -format '%f %wx%h %[channels] %b\n' ./*.png
