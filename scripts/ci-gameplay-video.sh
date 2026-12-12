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
ffmpeg -hide_banner -f avfoundation -list_devices true -i "" > /tmp/avfoundation-devices.txt 2>&1 || true
SCREEN="$(python3 - << 'PY'
import re
text = open("/tmp/avfoundation-devices.txt", errors="replace").read()
match = re.search(r"\[(\d+)\] Capture screen 0", text)
print(match.group(1) if match else "1")
PY
)"
echo "capturing avfoundation device ${SCREEN}"
ffmpeg -y -hide_banner -f avfoundation -framerate 30 -capture_cursor 1 \
  -i "${SCREEN}:none" \
  -c:v libx264 -pix_fmt yuv420p -movflags +faststart \
  "$ART/video/raw.mp4" > /tmp/ffmpeg-capture.log 2>&1 &
REC=$!
sleep 1
if ! kill -0 "$REC" 2>/dev/null; then
  echo "ffmpeg capture exited early" >&2
  cat /tmp/ffmpeg-capture.log >&2 || true
fi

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

mkdir -p "$ART/screenshots" "$ART/dark-shots"
cp -R /tmp/onthedial-screenshots/. "$ART/screenshots/" 2>/dev/null || true
if [[ -d "$ART/gameplay.xcresult" ]]; then
  xcrun xcresulttool export attachments \
    --path "$ART/gameplay.xcresult" \
    --output-path "$ART/dark-shots" \
    || xcrun xcresulttool export attachments \
      --legacy \
      --path "$ART/gameplay.xcresult" \
      --output-path "$ART/dark-shots" \
    || true
fi

python3 - << 'PY'
import json, shutil
from pathlib import Path
root = Path("artifacts/dark-shots")
dest_root = Path("artifacts/screenshots")
dest_root.mkdir(parents=True, exist_ok=True)
manifest = root / "manifest.json"
if not manifest.exists():
    print("dark export produced no manifest")
    raise SystemExit(0)
data = json.loads(manifest.read_text())
items = data if isinstance(data, list) else [data]
for item in items:
    for attachment in item.get("attachments", []):
        name = attachment.get("suggestedHumanReadableName") or ""
        src = root / attachment.get("exportedFileName", "")
        if not name or not src.exists():
            continue
        short = name.split("_0_")[0]
        if Path(short).suffix == "":
            short += src.suffix
        dest = dest_root / Path(short).name
        shutil.copy(src, dest)
        print(f"named {dest.name}")
PY

cp -f /tmp/onthedial-screenshots/dark-*.png "$ART/screenshots/" 2>/dev/null || true

if [[ "$STATUS" -eq 0 ]]; then
  for shot in dark-setup dark-look-away dark-psychic-reveal dark-team-guessing dark-opponent-call dark-reveal-score dark-history dark-how-to dark-catch-up dark-win; do
    if [[ ! -s "$ART/screenshots/${shot}.png" ]]; then
      echo "missing ${shot}.png" >&2
      find "$ART/dark-shots" -type f | head -40 >&2 || true
      exit 1
    fi
  done
fi

CHOICE="$(python3 - "$ART" "$START" << 'PY'
import os, subprocess, sys
art, start = sys.argv[1], float(sys.argv[2])
raw = os.path.join(art, "video", "raw.mp4")

def duration(path):
    if not path or not os.path.isfile(path) or os.path.getsize(path) < 1000:
        return 0.0
    out = subprocess.run(
        ["ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "default=nw=1:nk=1", path],
        capture_output=True, text=True,
    )
    try:
        return float(out.stdout.strip() or 0)
    except ValueError:
        return 0.0

best, best_dur = raw, duration(raw)
print(f"raw duration {best_dur:.2f}", file=sys.stderr)
for base in (os.path.join(art, "screenshots"), os.path.join(art, "gameplay.xcresult")):
    if not os.path.isdir(base):
        continue
    for dirpath, _, files in os.walk(base):
        for name in files:
            if not name.endswith(".mp4"):
                continue
            path = os.path.join(dirpath, name)
            if os.path.abspath(path) == os.path.abspath(raw):
                continue
            dur = duration(path)
            print(f"alternate {dur:.2f} {path}", file=sys.stderr)
            if dur > best_dur + 5:
                best, best_dur = path, dur
mode = "capture" if os.path.abspath(best) == os.path.abspath(raw) else "attachment"
print(f"{mode}\n{best}")
PY
)"
START_MODE="$(printf '%s\n' "$CHOICE" | sed -n '1p')"
SOURCE="$(printf '%s\n' "$CHOICE" | sed -n '2p')"
echo "using ${START_MODE} ${SOURCE}"

if [[ ! -s "$SOURCE" ]]; then
  echo "no gameplay video was recorded" >&2
  cat /tmp/ffmpeg-capture.log >&2 || true
  exit 1
fi

OFFSET="0.2"
if [[ "$START_MODE" == "capture" && -f "$ART/marks/started" ]]; then
  OFFSET="$(python3 -c "import pathlib; mark=float(pathlib.Path('$ART/marks/started').read_text().strip()); print(max(0.0, mark-$START-0.4))")"
fi

ffmpeg -y -ss "$OFFSET" -i "$SOURCE" -c:v libx264 -pix_fmt yuv420p -movflags +faststart "$ART/video/gameplay.mp4"
DURATION="$(ffprobe -v error -show_entries format=duration -of default=nw=1:nk=1 "$ART/video/gameplay.mp4")"
echo "$DURATION" | tee "$ART/video/duration.txt"
python3 - << PY
duration=float("${DURATION}" or 0)
print(f"gameplay duration {duration:.1f}s from ${START_MODE}")
if duration < 30:
    raise SystemExit("gameplay video is too short")
PY
exit "$STATUS"
