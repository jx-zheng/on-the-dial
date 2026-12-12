#!/bin/bash
# Confirm the macOS icon set has every size, and that iconutil can build an icns from it.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SET="$ROOT/App/Assets.xcassets/AppIcon.appiconset"
APP="${1:-}"

expect() {
  local file="$1" width="$2" height="$3"
  local path="$SET/$file"
  if [[ ! -s "$path" ]]; then
    echo "missing $file" >&2
    exit 1
  fi
  local got
  got="$(sips -g pixelWidth -g pixelHeight "$path" | awk '/pixelWidth/ {w=$2} /pixelHeight/ {h=$2} END {print w "x" h}')"
  if [[ "$got" != "${width}x${height}" ]]; then
    echo "$file is $got, expected ${width}x${height}" >&2
    exit 1
  fi
  echo "$file $got"
}

expect icon_16x16.png 16 16
expect icon_16x16@2x.png 32 32
expect icon_32x32.png 32 32
expect icon_32x32@2x.png 64 64
expect icon_128x128.png 128 128
expect icon_128x128@2x.png 256 256
expect icon_256x256.png 256 256
expect icon_256x256@2x.png 512 512
expect icon_512x512.png 512 512
expect icon_512x512@2x.png 1024 1024

WORK="$(mktemp -d)"
ICONSET="$WORK/AppIcon.iconset"
mkdir -p "$ICONSET"
cp "$SET/icon_16x16.png" "$ICONSET/icon_16x16.png"
cp "$SET/icon_16x16@2x.png" "$ICONSET/icon_16x16@2x.png"
cp "$SET/icon_32x32.png" "$ICONSET/icon_32x32.png"
cp "$SET/icon_32x32@2x.png" "$ICONSET/icon_32x32@2x.png"
cp "$SET/icon_128x128.png" "$ICONSET/icon_128x128.png"
cp "$SET/icon_128x128@2x.png" "$ICONSET/icon_128x128@2x.png"
cp "$SET/icon_256x256.png" "$ICONSET/icon_256x256.png"
cp "$SET/icon_256x256@2x.png" "$ICONSET/icon_256x256@2x.png"
cp "$SET/icon_512x512.png" "$ICONSET/icon_512x512.png"
cp "$SET/icon_512x512@2x.png" "$ICONSET/icon_512x512@2x.png"
iconutil -c icns "$ICONSET" -o "$WORK/AppIcon.icns"
rm -rf "$WORK/extracted.iconset"
iconutil -c iconset "$WORK/AppIcon.icns" -o "$WORK/extracted.iconset"
count="$(find "$WORK/extracted.iconset" -name '*.png' | wc -l | tr -d ' ')"
if [[ "$count" -lt 10 ]]; then
  echo "icns expanded to $count pngs, expected 10" >&2
  find "$WORK/extracted.iconset" -type f >&2
  exit 1
fi
echo "iconutil icns holds $count sizes"
find "$WORK/extracted.iconset" -name '*.png' -print | sort | while read -r png; do
  sips -g pixelWidth -g pixelHeight "$png" | awk -v name="$(basename "$png")" '/pixelWidth/ {w=$2} /pixelHeight/ {h=$2} END {print name, w "x" h}'
done

if [[ -n "$APP" && -d "$APP" ]]; then
  car="$APP/Contents/Resources/Assets.car"
  if [[ ! -s "$car" ]]; then
    echo "built app has no Assets.car" >&2
    exit 1
  fi
  echo "built app Assets.car $(wc -c < "$car") bytes"
  if command -v assetutil >/dev/null; then
    assetutil --info "$car" | awk '/"Name" : "AppIcon"|pixelWidth|Idiom/ {print}'
  fi
fi
echo "icon set check passed"
