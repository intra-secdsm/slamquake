#!/usr/bin/env bash
# Runs the GUT test suite headlessly. Extra args are passed to GUT (e.g. -gselect=test_smoke).
# Fails if any test fails, and also if a script could not be loaded: GUT skips a test file
# that doesn't parse and still exits 0, so its tests would silently not run.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
GODOT="${GODOT:-godot}"

# Make sure imports/class caches exist (first run on a fresh clone).
"$GODOT" --headless --path "$ROOT/game" --import >/dev/null 2>&1 || true

log="$(mktemp)"
trap 'rm -f "$log"' EXIT
status=0
"$GODOT" --headless --path "$ROOT/game" -s addons/gut/gut_cmdln.gd "$@" 2>&1 | tee "$log" || status=$?

broken='SCRIPT ERROR: Parse Error|Failed to load script "res://'
if grep -qE "$broken" "$log"; then
  {
    echo
    echo "test.sh: a script failed to load, so tests were skipped:"
    grep -E "$broken" -A1 "$log" | grep -oE 'Failed to load script "[^"]+"|res://[^ :)]+\.gd:[0-9]+' | sort -u | sed 's/^/  /'
  } >&2
  exit 1
fi
exit "$status"
