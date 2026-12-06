#!/bin/bash
# Record the paced dark-mode match with screencapture, then trim the head.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
ART="$ROOT/artifacts"
mkdir -p "$ART/video" "$ART/screenshots" "$ART/marks"
rm -f "$ART/marks/started" "$ART/marks/finished" "$ART/video/raw.mp4" "$ART/video/gameplay.mp4"
rm -rf "$ART/gameplay.xcresult"
DERIVED="$ROOT/build/DerivedDataUI"

defaults write com.apple.dock autohide -bool true || true
killall Dock || true
sudo /usr/sbin/DevToolsSecurity -enable || true
caffeinate -dimsu -t 3600 >/dev/null 2>&1 &
sleep 1

xcodebuild build-for-testing \
  -project "$ROOT/OnTheDial.xcodeproj" \
  -scheme OnTheDial \
  -destination "platform=macOS" \
  -derivedDataPath "$DERIVED" \
  CODE_SIGN_IDENTITY="-" \
  CODE_SIGNING_ALLOWED=YES \
  ENABLE_HARDENED_RUNTIME=NO

rm -rf /tmp/onthedial-screenshots
mkdir -p /tmp/onthedial-screenshots
chmod 777 /tmp/onthedial-screenshots
printf '%s\n' dark > /tmp/onthedial-appearance
printf '%s\n' paced > /tmp/onthedial-pace
printf '%s\n' /tmp/onthedial-screenshots > /tmp/onthedial-shots
printf '%s\n' "$ART/marks" > /tmp/onthedial-marks
export ONT_APPEARANCE=dark
export ONT_SHOT_DIR=/tmp/onthedial-screenshots
export ONT_MARK_DIR="$ART/marks"

START=$(date +%s)
screencapture -v "$ART/video/raw.mp4" >/tmp/screencapture-onthedial.log 2>&1 &
REC=$!
sleep 1

set +e
xcodebuild test-without-building \
  -project "$ROOT/OnTheDial.xcodeproj" \
  -scheme OnTheDial \
  -destination "platform=macOS" \
  -derivedDataPath "$DERIVED" \
  -only-testing:OnTheDialUITests/GameplayUITests/testScriptedMatch \
  -resultBundlePath "$ART/gameplay.xcresult" \
  -parallel-testing-enabled NO \
  CODE_SIGN_IDENTITY="-" \
  CODE_SIGNING_ALLOWED=YES
STATUS=$?
set -e

sleep 1
kill -INT "$REC" 2>/dev/null || true
wait "$REC" 2>/dev/null || true
sleep 1

mkdir -p "$ART/screenshots"
cp -R /tmp/onthedial-screenshots/. "$ART/screenshots/" 2>/dev/null || true
if [[ -d "$ART/gameplay.xcresult" ]]; then
  xcrun xcresulttool export attachments \
    --path "$ART/gameplay.xcresult" \
    --output-path "$ART/screenshots" \
    || true
fi

if [[ ! -s "$ART/video/raw.mp4" ]]; then
  echo "screencapture did not write a video" >&2
  cat /tmp/screencapture-onthedial.log >&2 || true
  exit 1
fi

OFFSET="0"
if [[ -f "$ART/marks/started" ]]; then
  OFFSET="$(python3 -c "import pathlib; mark=float(pathlib.Path('$ART/marks/started').read_text().strip()); print(max(0.0, mark-$START-0.6))")"
fi

ffmpeg -y -ss "$OFFSET" -i "$ART/video/raw.mp4" -c:v libx264 -pix_fmt yuv420p -movflags +faststart "$ART/video/gameplay.mp4"
ffprobe -v error -show_entries format=duration -of default=nw=1:nk=1 "$ART/video/gameplay.mp4" | tee "$ART/video/duration.txt"
exit "$STATUS"
