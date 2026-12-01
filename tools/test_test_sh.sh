#!/usr/bin/env bash
# Checks tools/test.sh itself: an asset import that fails stops the run with the importer's
# exit status and log, before any test starts, even with a warm import cache (where the
# tests would otherwise pass against stale imports). A clean import still runs the tests.
#   tools/test_test_sh.sh      (uses $GODOT, default godot; runs the smoke tests once)
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
REAL_GODOT="$(command -v "${GODOT:-godot}")"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
fails=0
check() {   # check <description> <condition...>
  local what="$1"; shift
  if "$@"; then echo "ok    $what"; else echo "FAIL  $what"; fails=$((fails + 1)); fi
}

# A godot that runs as normal, except that the import step can be made to fail.
cat > "$tmp/godot" <<EOF
#!/usr/bin/env bash
for a in "\$@"; do
  if [[ \$a == --import && -n "\${FAIL_IMPORT:-}" ]]; then
    echo "fake importer: res://assets/generated/props.glb failed to import"
    exit 23
  fi
done
exec "$REAL_GODOT" "\$@"
EOF
chmod +x "$tmp/godot"

# warm the import cache first, so the failure below is the only thing wrong
"$REAL_GODOT" --headless --path "$ROOT/game" --import >/dev/null 2>&1

status=0
FAIL_IMPORT=1 GODOT="$tmp/godot" "$ROOT/tools/test.sh" -gselect=test_smoke >"$tmp/out" 2>"$tmp/err" || status=$?
check "a failed import fails the run with the importer's exit status (got $status)" test "$status" -eq 23
check "the importer's log is shown" grep -q "props.glb failed to import" "$tmp/err"
check "and says why no tests ran" grep -q "asset import failed (exit 23)" "$tmp/err"
check "no tests were started" bash -c '! grep -qE "^Totals|Passing Tests" "$0" "$1"' "$tmp/out" "$tmp/err"

status=0
GODOT="$tmp/godot" "$ROOT/tools/test.sh" -gselect=test_smoke >"$tmp/out" 2>&1 || status=$?
check "a clean import runs the tests and passes (got $status)" test "$status" -eq 0
check "the tests did run" grep -q "Passing Tests" "$tmp/out"

[[ $fails -eq 0 ]] && echo "test_test_sh: PASS" || { echo "test_test_sh: FAIL ($fails)"; exit 1; }
