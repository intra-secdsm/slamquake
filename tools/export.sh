#!/usr/bin/env bash
# Exports standalone builds into build/ (git-ignored).
#   tools/export.sh [Linux|Windows ...]     default: Linux
# Fails if Godot fails; a build is only replaced by a successful export of this run.
#
# The builds carry their shaders ready compiled (shader_baker in game/export_presets.cfg, game/fx/shader_list.tres), which
# makes the first start seconds shorter. Godot can only do that with a renderer, so not with --headless: this uses the
# display of the session (a window may show up for a few seconds), or a virtual one where there is none (xvfb-run).
# Without either it still exports; the game then compiles its shaders on the player's machine, and a warning says so.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
GODOT="${GODOT:-godot}"
presets=("$@")
[[ ${#presets[@]} -eq 0 ]] && presets=(Linux)

log="$(mktemp)"
settings="$(mktemp)"
cp -p "$ROOT/game/project.godot" "$settings"
finish() {
  # with a display Godot may save project.godot in its own way as it opens the project: put ours back
  cmp -s "$settings" "$ROOT/game/project.godot" || cp -p "$settings" "$ROOT/game/project.godot"
  rm -f "$log" "$settings"
}
trap finish EXIT

session="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"
if [[ -z "${DISPLAY:-}${WAYLAND_DISPLAY:-}" && -S "$session/wayland-0" ]]; then
  export XDG_RUNTIME_DIR="$session" WAYLAND_DISPLAY=wayland-0
fi
if [[ -n "${WAYLAND_DISPLAY:-}" ]]; then
  export_with=("$GODOT" --display-driver wayland --audio-driver Dummy)
elif [[ -n "${DISPLAY:-}" ]]; then
  export_with=("$GODOT" --display-driver x11 --audio-driver Dummy)
elif command -v xvfb-run >/dev/null; then
  export_with=(xvfb-run --auto-servernum "$GODOT" --display-driver x11 --audio-driver Dummy)
else
  export_with=("$GODOT" --headless)
fi

if ! "$GODOT" --headless --path "$ROOT/game" --import >"$log" 2>&1; then
  cat "$log" >&2
  echo "export: Godot import failed" >&2
  exit 1
fi
export_it() {
  status=0
  "${export_with[@]}" --path "$ROOT/game" --export-release "$p" "$stage/$(basename "$out")" >"$log" 2>&1 || status=$?
}
for p in "${presets[@]}"; do
  case "$p" in
    Linux) out="$ROOT/build/linux/slamquake.x86_64" ;;
    Windows) out="$ROOT/build/windows/slamquake.exe" ;;
    *) echo "unknown preset $p" >&2; exit 1 ;;
  esac
  mkdir -p "$(dirname "$out")"
  # export into a scratch dir next to the final file, then swap it in, so an old build
  # never passes for a new one
  stage="$(mktemp -d "$(dirname "$out")/.export.XXXXXX")"
  # Godot skips every scene and resource it has converted before, and with them their shaders: those changed since, and
  # all of them when the export before was for another system. Make it start afresh.
  rm -rf "$ROOT/game/.godot/exported"
  export_it
  if [[ ! -s "$stage/$(basename "$out")" ]] && grep -q 'Unable to create DisplayServer' "$log"; then
    export_with=("$GODOT" --headless)          # DISPLAY or WAYLAND_DISPLAY is set, but nobody answers there
    export_it
  fi
  if [[ $status -ne 0 || ! -s "$stage/$(basename "$out")" ]]; then
    tail -n 40 "$log" >&2
    rm -rf "$stage"
    echo "export: $p failed (exit $status); the previous build was left untouched" >&2
    exit 1
  fi
  grep -E 'ERROR|error' "$log" || true
  mv -f "$stage"/* "$(dirname "$out")/"   # the binary and any companion files (console wrapper)
  rm -rf "$stage"
  ls -lh "$out"
  shaders="$(find "$ROOT/game/.godot/exported" -path '*/shader_baker/*' -name '*.cache' | wc -l)"
  if [[ $shaders -gt 0 ]]; then
    echo "export: $p has $shaders shaders ready compiled"
  else
    echo "export: WARNING: $p has no compiled shaders, so its first start takes seconds longer. Compiling them takes a" \
      "display and a Vulkan driver: export in a desktop session, or install xvfb and mesa-vulkan-drivers" \
      "(${export_with[*]} found no renderer)" >&2
  fi
done
