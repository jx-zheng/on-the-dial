#!/bin/bash
# Sample idle CPU, RSS, phys_footprint, and leaks for the Release app.
set -euo pipefail
APP="${1:?path to OnTheDial.app}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
OUT="$ROOT/artifacts/perf"
mkdir -p "$OUT"
PERF="$OUT/perf.txt"

open "$APP" --args --seed 7 --appearance light
PID=""
for _ in 1 2 3 4 5 6 7 8 9 10 11 12; do
  PID="$(pgrep -n -f "OnTheDial.app/Contents/MacOS/OnTheDial" || true)"
  if [[ -n "$PID" ]]; then
    break
  fi
  sleep 1
done
if [[ -z "$PID" ]]; then
  echo "app did not launch" | tee "$PERF"
  exit 1
fi

sleep 3
CPU_FILE="$OUT/cpu-samples.txt"
: > "$CPU_FILE"
RSS_LAST=""
for _ in $(seq 1 60); do
  LINE="$(ps -p "$PID" -o %cpu=,rss= || true)"
  echo "$LINE" >> "$CPU_FILE"
  RSS_LAST="$(echo "$LINE" | awk '{print $2}')"
  sleep 1
done

python3 - "$CPU_FILE" "$RSS_LAST" "$PID" << 'PY' > "$OUT/summary.txt"
import sys
path, rss, pid = sys.argv[1:]
rows = []
for line in open(path):
    parts = line.split()
    if len(parts) >= 2:
        rows.append((float(parts[0]), int(parts[1])))
tail = rows[10:] or rows
avg = sum(c for c, _ in tail) / len(tail)
peak = max(c for c, _ in rows)
rss_kb = rows[-1][1] if rows else int(rss or 0)
print(f"pid {pid}")
print(f"idle_cpu_avg_last_50s {avg:.2f}")
print(f"idle_cpu_peak {peak:.2f}")
print(f"rss_kb {rss_kb}")
print(f"rss_mb {rss_kb/1024:.1f}")
PY

FOOT=""
if command -v footprint >/dev/null 2>&1; then
  footprint --noCategories "$PID" > "$OUT/footprint.txt" 2>&1 || footprint "$PID" > "$OUT/footprint.txt" 2>&1 || true
  FOOT="$(sed -n 's/.*phys_footprint:[[:space:]]*//p; s/.*Physical footprint:[[:space:]]*//p' "$OUT/footprint.txt" | head -n 1)"
fi

LEAKS_STATUS="not-run"
if command -v leaks >/dev/null 2>&1; then
  set +e
  leaks --quiet "$PID" > "$OUT/leaks.txt" 2>&1
  LEAKS_CODE=$?
  set -e
  if [[ "$LEAKS_CODE" -eq 0 ]]; then
    LEAKS_STATUS="clean"
  else
    LEAKS_STATUS="reported exit ${LEAKS_CODE}"
    head -n 30 "$OUT/leaks.txt" >&2 || true
  fi
fi

{
  echo "On the Dial idle sample"
  cat "$OUT/summary.txt"
  echo "phys_footprint ${FOOT:-unknown}"
  echo "leaks ${LEAKS_STATUS}"
} > "$PERF"

kill "$PID" >/dev/null 2>&1 || true
cat "$PERF"
