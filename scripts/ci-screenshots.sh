#!/bin/bash
# Fast light-mode pass of the scripted match. Saves real window screenshots.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
mkdir -p "$ROOT/artifacts/screenshots" "$ROOT/artifacts/marks-light"
rm -rf "$ROOT/artifacts/light.xcresult"
DERIVED="$ROOT/build/DerivedDataUI"

rm -rf /tmp/onthedial-screenshots
mkdir -p /tmp/onthedial-screenshots "$ROOT/artifacts/screenshots"
chmod 777 /tmp/onthedial-screenshots
printf '%s\n' light > /tmp/onthedial-appearance
printf '%s\n' fast > /tmp/onthedial-pace
printf '%s\n' /tmp/onthedial-screenshots > /tmp/onthedial-shots
printf '%s\n' "$ROOT/artifacts/marks-light" > /tmp/onthedial-marks
export ONT_APPEARANCE=light ONT_PACE=fast
export ONT_SHOT_DIR=/tmp/onthedial-screenshots
export ONT_MARK_DIR="$ROOT/artifacts/marks-light"

sudo /usr/sbin/DevToolsSecurity -enable || true
caffeinate -dimsu -t 3600 >/dev/null 2>&1 &

set +e
xcodebuild test \
  -project "$ROOT/OnTheDial.xcodeproj" \
  -scheme OnTheDial \
  -configuration Debug \
  -destination "platform=macOS" \
  -derivedDataPath "$DERIVED" \
  -only-testing:OnTheDialUITests/GameplayUITests/testScriptedMatch \
  -resultBundlePath "$ROOT/artifacts/light.xcresult" \
  -parallel-testing-enabled NO \
  CODE_SIGN_IDENTITY="-" \
  CODE_SIGNING_ALLOWED=YES \
  ENABLE_HARDENED_RUNTIME=NO
STATUS=$?
mkdir -p "$ROOT/artifacts/screenshots"
cp -R /tmp/onthedial-screenshots/. "$ROOT/artifacts/screenshots/" 2>/dev/null || true
if [[ -d "$ROOT/artifacts/light.xcresult" ]]; then
  xcrun xcresulttool export attachments \
    --path "$ROOT/artifacts/light.xcresult" \
    --output-path "$ROOT/artifacts/screenshots" \
    || xcrun xcresulttool export attachments \
      --legacy \
      --path "$ROOT/artifacts/light.xcresult" \
      --output-path "$ROOT/artifacts/screenshots" \
    || true
fi
python3 - << 'PY'
import json, shutil
from pathlib import Path
root = Path("artifacts/screenshots")
manifest = root / "manifest.json"
if not manifest.exists():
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
        dest = root / Path(short).name
        if src.resolve() != dest.resolve():
            shutil.copy(src, dest)
            print(f"named {dest.name}")
PY
cp -f /tmp/onthedial-screenshots/light-*.png /tmp/onthedial-screenshots/dark-*.png "$ROOT/artifacts/screenshots/" 2>/dev/null || true
find "$ROOT/artifacts/screenshots" -type f \( -name 'light-*.png' -o -name 'dark-*.png' \) | head -50
python3 - << 'PY'
import os
from pathlib import Path
root = Path("artifacts/screenshots")
if root.exists():
    for path in root.rglob("*"):
        if any(ch in path.name for ch in '"<>:|?*'):
            path.unlink()
            print("removed illegal artifact name", path.name)
PY
exit "$STATUS"
