#!/usr/bin/env bash
# Installs and runs the Android TV build on a Google TV box (or any Android device) over adb.
# Setup on the box and the first connection: docs/ANDROID_TV.md.
#
#   tools/android.sh pair <ip:port> <code>   pair with the box (Wireless debugging > Pair device)
#   tools/android.sh connect <ip:port>       connect to it (the port shown on Wireless debugging)
#   tools/android.sh info                    model, chip, Android version, RAM, GPU, screen
#   tools/android.sh install                 install build/android/slamquake.apk (tools/export.sh "Android TV")
#   tools/android.sh run [-- game args...]  start the game, e.g. -- --scene=res://dev/env_shots.tscn
#   tools/android.sh bench [SECONDS] [-- game args...]
#                                            CPU vs CPU singles match (entrance included) on screen, then
#                                            print the frame rate and where the time goes (default 60 s;
#                                            the game quits afterwards), e.g. -- --scale3d=0.33
#   tools/android.sh log                     follow the game's log
#   tools/android.sh stop                    close the game
# With more than one device connected, set ANDROID_SERIAL=<ip:port> to choose.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SDK="${ANDROID_HOME:-$HOME/Android/Sdk}"
ADB="$SDK/platform-tools/adb"
PKG="io.github.intra_secdsm.slamquake"
ACTIVITY="$PKG/com.godot.game.GodotAppLauncher"
APK="$ROOT/build/android/slamquake.apk"

[[ -x "$ADB" ]] || { echo "android: no adb at $ADB (see docs/ANDROID_TV.md)" >&2; exit 1; }

# where the game looks for one-shot game arguments (DevTools.ANDROID_ARGS_FILE): a release
# build ignores arguments passed with the launch intent. Engine arguments (renderer and so
# on) can't be passed at all; they come from project.godot.
ARGS_FILE="/sdcard/Android/data/$PKG/files/dev_args.txt"

# Starts the game with these game arguments (the ones after -- on a desktop command line).
start() {
  "$ADB" shell am force-stop "$PKG"
  "$ADB" shell rm -f "$ARGS_FILE"
  if [[ $# -gt 0 ]]; then
    "$ADB" shell mkdir -p "${ARGS_FILE%/*}"
    printf '%s\n' "$@" | "$ADB" shell "cat > $ARGS_FILE"
  fi
  "$ADB" shell am start -n "$ACTIVITY" >/dev/null
}

cmd="${1:-}"; shift || true
case "$cmd" in
  pair)    "$ADB" pair "$@" ;;
  connect) "$ADB" connect "$@" ;;
  info)
    p() { "$ADB" shell getprop "$1" | tr -d '\r'; }
    echo "device:   $(p ro.product.manufacturer) $(p ro.product.model) ($(p ro.product.device))"
    echo "chip:     $(p ro.soc.manufacturer) $(p ro.soc.model) / $(p ro.board.platform)"
    echo "android:  $(p ro.build.version.release) (API $(p ro.build.version.sdk))"
    echo "abis:     $(p ro.product.cpu.abilist)"
    echo "ram:      $("$ADB" shell grep MemTotal /proc/meminfo | tr -s ' ' | tr -d '\r')"
    echo "gpu:      $("$ADB" shell dumpsys SurfaceFlinger | grep -m1 GLES | tr -d '\r')"
    echo "vulkan:   $(p ro.hardware.vulkan) $("$ADB" shell pm list features | grep -m1 vulkan.version | tr -d '\r')"
    echo "screen:   $("$ADB" shell wm size | tr -d '\r')"
    ;;
  install)
    [[ -s "$APK" ]] || { echo "android: no $APK; run tools/export.sh \"Android TV\" first" >&2; exit 1; }
    "$ADB" install -r "$APK"
    ;;
  run|bench)
    if [[ "$cmd" == run ]]; then
      [[ "${1:-}" == "--" ]] && shift
      start "$@"
      echo "started; tools/android.sh log to follow its output"
    else
      seconds=60
      [[ $# -gt 0 && "$1" != "--" ]] && { seconds="$1"; shift; }
      [[ "${1:-}" == "--" ]] && shift
      "$ADB" logcat -c
      start --scene=res://dev/soak.tscn --mode=singles --fps="$seconds" "$@"
      echo "benchmarking for ${seconds}s (plus loading)..."
      # the summary is the "FPS <rate>  frame avg ..." line; the game quits right after it
      # (process substitution, not a pipe: grep stopping early would fail a pipefail pipeline)
      grep -q -m1 -E '^FPS [0-9.]+ +frame avg' \
        < <(timeout "$((seconds + 120))" "$ADB" logcat -v raw -s godot:I) || {
          echo "android: no frame-rate summary; check tools/android.sh log" >&2; exit 1; }
      sleep 1
      "$ADB" logcat -d -v raw -s godot:I | grep -E '^FPS|ERROR' || true
    fi
    ;;
  log)  exec "$ADB" logcat -v brief -s godot:V ;;
  stop) "$ADB" shell am force-stop "$PKG" ;;
  *) sed -n '2,/^set -euo/p' "$0" | sed '$d; s/^# \{0,1\}//' >&2; exit 1 ;;
esac
