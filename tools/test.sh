#!/usr/bin/env bash
# Runs the GUT test suite headlessly. Extra args are passed to GUT (e.g. -gselect=test_smoke).
# Fails if any test fails, and also if a script could not be loaded: GUT skips a test file
# that doesn't parse and still exits 0, so its tests would silently not run.
# Fails before any test runs if the asset import does: with a warm cache the tests could
# otherwise pass against stale imports. tools/test_test_sh.sh checks this script.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
GODOT="${GODOT:-godot}"

log="$(mktemp)"
import_log="$(mktemp)"
trap 'rm -f "$log" "$import_log"' EXIT

# Make sure imports/class caches exist and are current (and on a fresh clone, that they exist).
import_status=0
"$GODOT" --headless --path "$ROOT/game" --import >"$import_log" 2>&1 || import_status=$?
if [[ $import_status -ne 0 ]]; then
  {
    cat "$import_log"
    echo
    echo "test.sh: the asset import failed (exit $import_status), so no tests were run"
  } >&2
  exit "$import_status"
fi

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
