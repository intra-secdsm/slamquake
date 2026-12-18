#!/usr/bin/env bash
# Repeatable GPU captures for comparing wrestler builds. Run after Godot import.
# tools/character_shots.sh build/characters-before
set -euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
out="$(realpath -m "${1:?pass an output directory}")"
mkdir -p "$out"
driver=()
if [[ -n "${WAYLAND_DISPLAY:-}" || ( -z "${DISPLAY:-}" && -S "${XDG_RUNTIME_DIR:-/run/user/$(id -u)}/wayland-0" ) ]]; then
  export WAYLAND_DISPLAY="${WAYLAND_DISPLAY:-wayland-0}"
  driver=(--display-driver wayland)
fi

capture() {
  local name="$1" scene="$2" frames="$3"
  shift 3
  local tmp="$out/$name.pending.png"
  rm -f "$tmp"
  "${GODOT:-godot}" --path "$root/game" "${driver[@]}" --audio-driver Dummy \
    --fixed-fps 60 --resolution 1600x900 -- --scene="res://dev/$scene.tscn" \
    --screenshot="$tmp" --frames="$frames" "$@"
  mv "$tmp" "$out/$name.png"
}

capture abdomen look_lineup 15 --ring=0 --cam=torso '--looks=default;mass=1;gut=1|default;gut=1'
capture victory look_lineup 15 --ring=0 --cam=torso '--looks=thunder_mack|bruno_kessler' --anim=victory_bruno_kessler@1.06
capture guard look_lineup 15 --ring=0 --cam=torso '--looks=nova_reyes|kai_breakwater' --turn=35
capture stride look_lineup 15 --ring=0 '--looks=default;mass=-1|bruno_kessler' --turn=65 --anim=run@0.15
capture grapple env_shots 300 --setup=move --move=suplex --at=0.62
capture finisher env_shots 300 --setup=move --move=thunder_bomb --at=0.78
capture entrance env_shots 255 --setup=entrance
