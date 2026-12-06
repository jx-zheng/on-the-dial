#!/bin/bash
# Fast light-mode pass of the scripted match. Saves real window screenshots.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
mkdir -p "$ROOT/artifacts/screenshots" "$ROOT/artifacts/marks-light"
rm -rf "$ROOT/artifacts/light.xcresult"
DERIVED="$ROOT/build/DerivedDataUI"

printf '%s\n' light > /tmp/onthedial-appearance
printf '%s\n' fast > /tmp/onthedial-pace
printf '%s\n' "$ROOT/artifacts/screenshots" > /tmp/onthedial-shots
printf '%s\n' "$ROOT/artifacts/marks-light" > /tmp/onthedial-marks
export ONT_APPEARANCE=light ONT_PACE=fast
export ONT_SHOT_DIR="$ROOT/artifacts/screenshots"
export ONT_MARK_DIR="$ROOT/artifacts/marks-light"

sudo /usr/sbin/DevToolsSecurity -enable || true
caffeinate -dimsu -t 3600 >/dev/null 2>&1 &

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
  CODE_SIGNING_REQUIRED=NO \
  CODE_SIGNING_ALLOWED=YES \
  ENABLE_HARDENED_RUNTIME=NO
