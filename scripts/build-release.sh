#!/bin/bash
# Build a Release OnTheDial.app. Ad-hoc signed by default.
# If exactly one Apple Development identity is installed, re-sign with its hash.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
OUT="${1:-"$ROOT/dist"}"
cd "$ROOT"

if ! command -v xcodegen >/dev/null 2>&1; then
  echo "xcodegen is not installed. Install it with: brew install xcodegen" >&2
  exit 1
fi

xcodegen generate --spec "$ROOT/project.yml"

DERIVED="$ROOT/build/DerivedDataRelease"
xcodebuild \
  -project "$ROOT/OnTheDial.xcodeproj" \
  -scheme OnTheDial \
  -configuration Release \
  -destination "platform=macOS" \
  -derivedDataPath "$DERIVED" \
  CODE_SIGN_IDENTITY="-" \
  CODE_SIGNING_REQUIRED=NO \
  CODE_SIGNING_ALLOWED=YES \
  ENABLE_HARDENED_RUNTIME=NO \
  build

APP_SRC="$(find "$DERIVED/Build/Products/Release" -maxdepth 2 -name "OnTheDial.app" -print -quit)"
if [[ -z "$APP_SRC" ]]; then
  echo "Release app was not produced." >&2
  exit 1
fi

mkdir -p "$OUT"
rm -rf "$OUT/OnTheDial.app"
cp -R "$APP_SRC" "$OUT/OnTheDial.app"

sign_app() {
  local app="$1"
  codesign --force --sign - "$app"
  local hashes
  hashes="$(security find-identity -v -p codesigning 2>/dev/null | sed -n 's/^[[:space:]]*[0-9][0-9]*) \([0-9A-Fa-f]\{40\}\) "Apple Development:.*"/\1/p' || true)"
  local count
  count="$(printf '%s\n' "$hashes" | sed '/^$/d' | wc -l | tr -d ' ')"
  if [[ "$count" == "1" ]]; then
    local hash
    hash="$(printf '%s\n' "$hashes" | sed '/^$/d' | head -n 1)"
    codesign --force --sign "$hash" "$app"
    echo "Re-signed with the only Apple Development identity."
  else
    echo "Ad-hoc signed. Apple Development identities found: ${count}."
  fi
}

sign_app "$OUT/OnTheDial.app"
echo "Built $OUT/OnTheDial.app"
