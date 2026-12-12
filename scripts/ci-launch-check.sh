#!/bin/bash
# Launch the Release app and require exactly one real window that is not blank.
set -euo pipefail
APP="${1:?path to OnTheDial.app}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
OUT="$ROOT/artifacts/launch"
mkdir -p "$OUT"
rm -f "$OUT"/*.png "$OUT"/launch.txt

open "$APP" --args --seed 7 --appearance light
PID=""
for _ in 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15; do
  PID="$(pgrep -n -f "${APP}/Contents/MacOS/OnTheDial" || true)"
  if [[ -n "$PID" ]]; then
    break
  fi
  sleep 1
done
if [[ -z "$PID" ]]; then
  echo "app did not launch" | tee "$OUT/launch.txt"
  exit 1
fi
trap 'kill "$PID" 2>/dev/null || true' EXIT
sleep 2

swiftc -O -o /tmp/onthedial-launch-check "$ROOT/scripts/launch-check.swift"
INFO="$(/tmp/onthedial-launch-check windows "$PID")"
printf '%s\n' "$INFO" | tee "$OUT/launch.txt"
WID="$(printf '%s\n' "$INFO" | awk '/^window-id /{print $2}')"
if [[ -z "$WID" ]]; then
  echo "no window id" | tee -a "$OUT/launch.txt"
  kill "$PID" 2>/dev/null || true
  exit 1
fi
screencapture -x -o -l"$WID" "$OUT/release-launch.png"
/tmp/onthedial-launch-check image "$OUT/release-launch.png" | tee -a "$OUT/launch.txt"
kill "$PID" 2>/dev/null || true
