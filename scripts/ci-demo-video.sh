#!/bin/bash
# Record the in-app demo in light and dark, without XCUITest.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
ART="$ROOT/artifacts"
DEMO_DERIVED="$ROOT/build/DerivedDataDemo"
xcodebuild \
  -project "$ROOT/OnTheDial.xcodeproj" \
  -scheme OnTheDial \
  -configuration Release \
  -destination "platform=macOS" \
  -derivedDataPath "$DEMO_DERIVED" \
  SWIFT_ACTIVE_COMPILATION_CONDITIONS='$(inherited) DEMO' \
  ENABLE_APP_SANDBOX=NO \
  ENABLE_HARDENED_RUNTIME=NO \
  CODE_SIGN_ENTITLEMENTS="$ROOT/App/OnTheDial.entitlements" \
  CODE_SIGN_IDENTITY="-" \
  CODE_SIGNING_REQUIRED=NO \
  CODE_SIGNING_ALLOWED=YES \
  build
APP="$(find "$DEMO_DERIVED/Build/Products/Release" -maxdepth 2 -name 'OnTheDial.app' -print -quit)"
BIN="$APP/Contents/MacOS/OnTheDial"
mkdir -p "$ART/video" "$ART/screenshots"
rm -rf /tmp/onthedial-screenshots
mkdir -p /tmp/onthedial-screenshots
chmod 777 /tmp/onthedial-screenshots
printf '%s\n' /tmp/onthedial-screenshots > /tmp/onthedial-shots
touch /tmp/onthedial-external-shots
rm -f /tmp/onthedial-shot-request /tmp/onthedial-shot-request.partial

shot_watcher() {
  while true; do
    if [[ -s /tmp/onthedial-shot-request ]]; then
      local name wid rect dest mode
      name="$(sed -n '1p' /tmp/onthedial-shot-request)"
      wid="$(sed -n '2p' /tmp/onthedial-shot-request)"
      rect="$(sed -n '3p' /tmp/onthedial-shot-request)"
      dest="$(sed -n '4p' /tmp/onthedial-shot-request)"
      mode="$(sed -n '5p' /tmp/onthedial-shot-request)"
      rm -f /tmp/onthedial-shot-request
      if [[ "$mode" == "sheet" && "$rect" == *,*,*,* ]]; then
        screencapture -x -o -R "$rect" "$dest" || screencapture -x -o -l"$wid" "$dest"
      else
        screencapture -x -o -l"$wid" "$dest"
      fi
      echo "external shot $name $mode $(wc -c < "$dest" 2>/dev/null || echo 0)"
    fi
    sleep 0.04
  done
}
shot_watcher &
SHOT_WATCHER=$!
trap 'kill "$SHOT_WATCHER" 2>/dev/null || true' EXIT

if [[ ! -x "$BIN" ]]; then
  echo "Demo app is missing at $BIN" >&2
  exit 1
fi
DEMO_STRINGS="$(mktemp)"
/usr/bin/strings "$BIN" > "$DEMO_STRINGS"
if ! grep -F -q 'ONTDEMO_BUILD' "$DEMO_STRINGS"; then
  echo "DEMO build is missing the demo marker" >&2
  exit 1
fi
if ! grep -F -q 'nudgeLeft' "$DEMO_STRINGS"; then
  echo "DEMO build is missing the uitest nudge controls" >&2
  exit 1
fi

defaults write com.apple.dock autohide -bool true || true
killall Dock || true
caffeinate -dimsu -t 3600 >/dev/null 2>&1 &
sleep 1

ffmpeg -hide_banner -f avfoundation -list_devices true -i "" > /tmp/avfoundation-devices.txt 2>&1 || true
SCREEN="$(python3 - << 'PY'
import re
text = open("/tmp/avfoundation-devices.txt", errors="replace").read()
match = re.search(r"\[(\d+)\] Capture screen 0", text)
print(match.group(1) if match else "0")
PY
)"
echo "avfoundation screen device ${SCREEN}"
cat /tmp/avfoundation-devices.txt || true

NATIVE="$(system_profiler SPDisplaysDataType 2>/dev/null | awk '/Resolution:/{print $2"x"$4; exit}')"
echo "display resolution ${NATIVE:-unknown}"

record_one() {
  local appearance="$1"
  local marks="$ART/marks-$appearance"
  rm -rf "$marks"
  mkdir -p "$marks"
  printf '%s\n' "$marks" > /tmp/onthedial-marks
  local raw="$ART/video/raw-$appearance.mp4"
  rm -f "$raw"

  local start
  start="$(python3 -c 'import time; print(f"{time.time():.3f}")')"
  if [[ "$NATIVE" =~ ^[0-9]+x[0-9]+$ ]]; then
    ffmpeg -y -hide_banner -f avfoundation -framerate 30 -video_size "$NATIVE" \
      -i "${SCREEN}:none" \
      -c:v libx264 -pix_fmt yuv420p -movflags +faststart \
      "$raw" > "/tmp/ffmpeg-$appearance.log" 2>&1 &
  else
    ffmpeg -y -hide_banner -f avfoundation -framerate 30 \
      -i "${SCREEN}:none" \
      -c:v libx264 -pix_fmt yuv420p -movflags +faststart \
      "$raw" > "/tmp/ffmpeg-$appearance.log" 2>&1 &
  fi
  local rec=$!
  sleep 0.8
  if ! kill -0 "$rec" 2>/dev/null; then
    echo "ffmpeg capture exited early for $appearance" >&2
    cat "/tmp/ffmpeg-$appearance.log" >&2 || true
    screencapture -v "$raw" >/tmp/screencapture-$appearance.log 2>&1 &
    rec=$!
    sleep 0.8
    if ! kill -0 "$rec" 2>/dev/null; then
      echo "screen recording did not stay up" >&2
      cat "/tmp/ffmpeg-$appearance.log" >&2 || true
      exit 1
    fi
  fi

  set +e
  python3 - "$APP" "$appearance" << 'PY'
import subprocess, sys
app, appearance = sys.argv[1], sys.argv[2]
log = f"/tmp/demo-{appearance}.log"
err = f"/tmp/demo-{appearance}.err"
command = ["open", "-W", "--stdout", log, "--stderr", err, app, "--args", "--demo", "--appearance", appearance, "--seed", "424242", "--win-target", "10"]
try:
    completed = subprocess.run(command, timeout=240)
    sys.stdout.write(open(log, errors="replace").read() if __import__("os").path.exists(log) else "")
    sys.stderr.write(open(err, errors="replace").read() if __import__("os").path.exists(err) else "")
    sys.exit(completed.returncode)
except subprocess.TimeoutExpired:
    print(f"demo {appearance} timed out", file=sys.stderr)
    subprocess.run(["killall", "OnTheDial"], check=False)
    sys.stdout.write(open(log, errors="replace").read() if __import__("os").path.exists(log) else "")
    sys.stderr.write(open(err, errors="replace").read() if __import__("os").path.exists(err) else "")
    sys.exit(124)
PY
  local status=$?
  set -e
  sleep 0.4
  kill -INT "$rec" 2>/dev/null || true
  wait "$rec" 2>/dev/null || true
  if [[ "$status" -ne 0 ]]; then
    echo "demo exited $status" >&2
    exit "$status"
  fi
  if [[ ! -s "$marks/started" || ! -s "$marks/finished" ]]; then
    echo "demo did not write timing marks" >&2
    exit 1
  fi

  local offset length
  offset="$(python3 -c "import pathlib; mark=float(pathlib.Path('$marks/started').read_text().strip()); print(max(0.0, mark-$start-0.25))")"
  length="$(python3 -c "import pathlib; a=float(pathlib.Path('$marks/started').read_text().strip()); b=float(pathlib.Path('$marks/finished').read_text().strip()); print(max(1.0, b-a-1.15))")"
  local out="$ART/video/on-the-dial-gameplay-$appearance.mp4"
  ffmpeg -y -ss "$offset" -t "$length" -i "$raw" -c:v libx264 -pix_fmt yuv420p -movflags +faststart "$out"
  rm -f "$raw"
  echo "trimmed $appearance offset=$offset length=$length"
  ffprobe -v error -show_entries format=duration -show_entries stream=width,height -of default=nw=1 "$out"
}

record_one light
record_one dark

shopt -s nullglob
shots=(/tmp/onthedial-screenshots/*.png)
if [[ ${#shots[@]} -eq 0 ]]; then
  echo "demo did not write screenshots" >&2
  ls -la /tmp/onthedial-screenshots >&2 || true
  exit 1
fi
cp -f "${shots[@]}" "$ART/screenshots/"
shopt -u nullglob

python3 - << 'PY'
import json, struct, subprocess, sys
from pathlib import Path

art = Path("artifacts")
video = art / "video"
shots = art / "screenshots"
names = [
    "setup", "setup-focused", "look-away", "psychic-reveal", "team-guessing", "opponent-call",
    "reveal-score", "history", "how-to", "catch-up", "win", "edge-reveal",
]

def png_size(path):
    data = Path(path).read_bytes()
    if data[12:16] != b"IHDR":
        raise SystemExit(f"{path} is not a png")
    width, height = struct.unpack(">II", data[16:24])
    return width, height

sizes = {}
for name in names:
    for appearance in ("light", "dark"):
        path = shots / f"{appearance}-{name}.png"
        if not path.is_file() or path.stat().st_size < 1000:
            raise SystemExit(f"missing screenshot {path}")
        sizes[(appearance, name)] = png_size(path)
for name in names:
    if sizes[("light", name)] != sizes[("dark", name)]:
        raise SystemExit(f"{name} size differs {sizes[('light', name)]} vs {sizes[('dark', name)]}")
print("screenshot size", sizes[("light", "reveal-score")])

import hashlib
seen = {}
for name in names:
    for appearance in ("light", "dark"):
        path = shots / f"{appearance}-{name}.png"
        digest = hashlib.sha256(path.read_bytes()).hexdigest()
        if digest in seen:
            raise SystemExit(f"{path.name} is byte-identical to {seen[digest]}")
        seen[digest] = path.name
print(f"screenshot hashes {len(seen)} distinct")

def ystats(path):
    raw = subprocess.check_output([
        "ffmpeg", "-v", "error", "-i", str(path),
        "-vf", "crop=iw*4/5:ih*4/5",
        "-f", "rawvideo", "-pix_fmt", "rgb24", "pipe:1",
    ])
    count = len(raw) // 3
    if count == 0:
        return 0, 0
    total = 0
    peak = 0
    for index in range(count):
        r, g, b = raw[index * 3], raw[index * 3 + 1], raw[index * 3 + 2]
        y = 0.2126 * r + 0.7152 * g + 0.0722 * b
        total += y
        if y > peak:
            peak = y
    return total / count, peak

for appearance in ("light", "dark"):
    movie = video / f"on-the-dial-gameplay-{appearance}.mp4"
    probe = json.loads(subprocess.check_output([
        "ffprobe", "-v", "error", "-select_streams", "v:0",
        "-show_entries", "stream=width,height",
        "-show_entries", "format=duration",
        "-of", "json", str(movie),
    ]))
    width = int(probe["streams"][0]["width"])
    height = int(probe["streams"][0]["height"])
    duration = float(probe["format"]["duration"])
    print(f"{appearance} {width}x{height} {duration:.1f}s")
    if not 90 <= duration <= 150:
        raise SystemExit(f"{appearance} duration {duration:.1f}s is outside 90-150")
    ending = Path(f"/tmp/ending-{appearance}.jpg")
    subprocess.check_call([
        "ffmpeg", "-y", "-v", "error", "-sseof", "-0.05", "-i", str(movie),
        "-frames:v", "1", str(ending),
    ])
    end_average, _ = ystats(ending)
    if end_average < 12:
        raise SystemExit(f"{appearance} ends on a black frame (luma {end_average:.1f})")
    print(f"{appearance} ending luma {end_average:.1f}")
    ocr = Path("/tmp/ocr-dialog")
    if not ocr.exists():
        source = Path("/tmp/ocr-dialog.swift")
        source.write_text(
            "import AppKit\nimport Foundation\nimport Vision\n"
            "let url = URL(fileURLWithPath: CommandLine.arguments[1])\n"
            "guard let image = NSImage(contentsOf: url),\n"
            "      let cg = image.cgImage(forProposedRect: nil, context: nil, hints: nil) else {\n"
            "    fputs(\"ocr unreadable\\n\", stderr); exit(2)\n"
            "}\n"
            "let request = VNRecognizeTextRequest()\n"
            "request.recognitionLevel = .fast\n"
            "let handler = VNImageRequestHandler(cgImage: cg)\n"
            "do { try handler.perform([request]) } catch {\n"
            "    fputs(\"ocr failed\\n\", stderr); exit(2)\n"
            "}\n"
            "let text = (request.results ?? []).compactMap { $0.topCandidates(1).first?.string }.joined(separator: \"\\n\")\n"
            "if text.localizedCaseInsensitiveContains(\"would like to record\") {\n"
            "    fputs(text + \"\\n\", stderr); exit(1)\n"
            "}\n"
        )
        subprocess.check_call(["swiftc", "-O", "-o", str(ocr), str(source)])
    samples = [0.4, 1.4, 2.6, max(0.0, duration - 2.6), max(0.0, duration - 1.4), max(0.0, duration - 0.4)]
    sample_dir = Path(f"/tmp/dialog-{appearance}")
    sample_dir.mkdir(exist_ok=True)
    for index, moment in enumerate(samples):
        frame = sample_dir / f"{index}.jpg"
        subprocess.check_call([
            "ffmpeg", "-y", "-v", "error", "-ss", f"{moment:.3f}", "-i", str(movie),
            "-frames:v", "1", str(frame),
        ])
        probe = subprocess.run([str(ocr), str(frame)], capture_output=True, text=True)
        if probe.returncode != 0:
            sys.stderr.write(probe.stderr)
            raise SystemExit(f"{appearance} frame at {moment:.1f}s asks to record the screen")
    print(f"{appearance} recording dialog check clean")
    reference, _ = ystats(shots / f"{appearance}-setup.png")
    frame_dir = Path(f"/tmp/frames-{appearance}")
    frame_dir.mkdir(exist_ok=True)
    for old in frame_dir.glob("*.jpg"):
        old.unlink()
    subprocess.check_call([
        "ffmpeg", "-y", "-v", "error", "-i", str(movie),
        "-vf", "fps=1/2", str(frame_dir / "f-%03d.jpg"),
    ])
    frames = sorted(frame_dir.glob("f-*.jpg"))
    if len(frames) < 40:
        raise SystemExit(f"{appearance} produced only {len(frames)} sample frames")
    dim = []
    for index, frame in enumerate(frames):
        average, peak = ystats(frame)
        ratio = average / reference if reference else 0
        if peak < 170 or ratio < 0.48:
            dim.append(f"{frame.name} y={average:.1f} peak={peak:.0f} ratio={ratio:.2f} ref={reference:.1f}")
    if dim:
        print("\n".join(dim[:12]))
        raise SystemExit(f"{appearance} frames look dimmed ({len(dim)})")
    subprocess.check_call([
        "ffmpeg", "-y", "-v", "error",
        "-start_number", "1", "-i", str(frame_dir / "f-%03d.jpg"),
        "-frames:v", "1",
        "-vf", "tile=8x8:padding=4:color=white",
        str(video / f"contact-{appearance}.jpg"),
    ])
    print(f"{appearance} contact sheet {len(frames)} frames, setup luma {reference:.1f}")
PY

python3 scripts/style_readme_shots.py artifacts/screenshots docs/screenshots
mkdir -p artifacts/readme-screenshots
cp -f docs/screenshots/*.png artifacts/readme-screenshots/
