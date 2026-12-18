#!/usr/bin/env python3
"""Makes the Android launcher icons from the boot splash (the box art).

    python3 tools/android_icons.py

Writes game/platform/android/: icon_192.png (legacy icon), and the adaptive icon layers
icon_foreground_432.png / icon_background_432.png. Android masks adaptive icons to the
launcher's shape and shows roughly the middle 2/3 of the foreground, so the crop is centred
on the masked wrestler's head and the background is the splash colour.
"""
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
SPLASH = ROOT / "game/ui/splash.png"
OUT = ROOT / "game/platform/android"
BG = (10, 0, 20)          # boot_splash/bg_color in project.godot
HEAD = (418, 404)         # the masked wrestler's face in the 800x788 splash


def crop(im: Image.Image, centre: tuple[int, int], size: int) -> Image.Image:
    x, y = centre
    return im.crop((x - size // 2, y - size // 2, x + size // 2, y + size // 2))


def main() -> None:
    im = Image.open(SPLASH).convert("RGB")
    OUT.mkdir(parents=True, exist_ok=True)
    crop(im, HEAD, 300).resize((192, 192), Image.LANCZOS).save(OUT / "icon_192.png")
    # adaptive: 432 px canvas whose visible middle (~288 px) matches the legacy icon
    crop(im, HEAD, 450).resize((432, 432), Image.LANCZOS).save(OUT / "icon_foreground_432.png")
    Image.new("RGB", (432, 432), BG).save(OUT / "icon_background_432.png")


if __name__ == "__main__":
    main()
