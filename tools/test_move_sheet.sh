#!/usr/bin/env bash
# Checks tools/move_sheet.sh: when a frame can't be captured, every tile on the sheet still
# carries its own time. A stand-in godot "captures" t=0 (red) and t=1 (blue) and fails t=0.5;
# the sheet must then be two tiles, red labelled t=0 and blue labelled t=1. grid.py draws
# each label on a black box 9 px per character wide, which is how the labels are told apart.
# Needs python3 with Pillow (as move_sheet.sh does); no graphical session or real godot.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

cat > "$tmp/godot" <<'EOF'
#!/usr/bin/env bash
out=""; at=""
for a in "$@"; do
  case "$a" in
    --screenshot=*) out="${a#--screenshot=}" ;;
    --at=*) at="${a#--at=}" ;;
  esac
done
case "$at" in
  0) color=red ;;
  1) color=blue ;;
  *) echo "capture failed at t=$at" >&2; exit 1 ;;
esac
python3 -c 'import sys; from PIL import Image; Image.new("RGB", (1600, 900), sys.argv[2]).save(sys.argv[1])' "$out" "$color"
EOF
chmod +x "$tmp/godot"

GODOT="$tmp/godot" "$ROOT/tools/move_sheet.sh" "$tmp/sheet.png" big_boot 0,0.5,1 >/dev/null 2>"$tmp/err"
grep -q "no frame at t=0.5" "$tmp/err" || { echo "FAIL  the missing frame wasn't reported"; exit 1; }

python3 - "$tmp/sheet.png" <<'EOF'
import sys
from PIL import Image

sheet = Image.open(sys.argv[1]).convert("RGB")
tiles = 2
w, h = sheet.width // tiles, sheet.height
fails = 0


def check(what, ok):
    global fails
    print(("ok    " if ok else "FAIL  ") + what)
    fails += 0 if ok else 1


def label_width(x0):
    # the black box's top row, above the text: count black pixels from the tile's corner
    n = 0
    while x0 + n < sheet.width and sheet.getpixel((x0 + n, 1)) == (0, 0, 0):
        n += 1
    return n


check("two tiles for the two frames captured (sheet %dx%d)" % sheet.size, sheet.width == 2 * 540)
for i, (color, label) in enumerate([((255, 0, 0), "t=0"), ((0, 0, 255), "t=1")]):
    centre = sheet.getpixel((i * w + w // 2, h // 2))
    check("tile %d is the %s frame (%s)" % (i + 1, label, centre), centre == color)
    got = label_width(i * w)
    check("tile %d is labelled %s (label box %d px, want %d)" % (i + 1, label, got, 9 * len(label) + 11),
          got == 9 * len(label) + 11)
print("test_move_sheet: " + ("PASS" if fails == 0 else "FAIL (%d)" % fails))
sys.exit(1 if fails else 0)
EOF
