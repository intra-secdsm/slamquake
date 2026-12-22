"""Textures for everything that isn't a wrestler: the ring, the arena and the props.

The tiling ones cover a known size, so that game/arena/surface.gdshader can lay them over any object in
metres. RG is always a normal map and B the material's tone (0.5 = average):
  metal_detail     brushed steel with scratches, A = smudges
  concrete_detail  a cast floor with pits, A = stains
  weave_detail     a plain weave, A = uneven threads
  wood_detail      boards, 8 to a tile, running up the picture, A = how close the gap between two is
  folds_detail     creased cloth, for clothes seen from afar, A = how worn it is
  tread_detail     chequer plate, A = how high the bars stand
  grille_detail    punched steel in front of a loudspeaker, A = 0 in the holes
  brick_detail     a brick wall, B = the shade of each brick, A = 0 in the joints
  sand_detail      sand with footprints blown soft, A = damp patches
ring_canvas belongs to the ring alone, seen from above with the stage at the top:
  RG = normal of the folds and dents in the mat, B = scuffs and stains (1 = clean), A = how open it lies
"""
import numpy as np

from . import raster
from .physique import ramp
from .textures import FOLDER, _cells

METAL_TILE, CONCRETE_TILE, WEAVE_TILE, WOOD_TILE, TREAD_TILE, FOLDS_TILE, GRILLE_TILE, BRICK_TILE, SAND_TILE = 0.5, 1.2, 0.03, 1.0, 0.16, 0.6, 0.06, 1.0, 2.0     # metres one repeat covers
CANVAS = 6.9


def _wrapped_strokes(size, lines, widths, softness=1.0):
    """Strokes that run over the picture's edge come back in on the other side."""
    shifts = [(dx, dy) for dx in (-1, 0, 1) for dy in (-1, 0, 1)]
    lo, hi = lines.min(1), lines.max(1)
    out = np.zeros((size, size))
    for shift in shifts:
        near = ((lo + shift < 1) & (hi + shift > 0)).all(1)
        if near.any():
            out = np.maximum(out, raster.strokes(size, lines[near] + shift, widths[near], softness))
    return out


def _scratches(rng, count, length, angle, spread, bend=0.1, points=8):
    """Random curved lines in texture coordinates: (count, points, 2)."""
    start = rng.random((count, 1, 2))
    a = angle + rng.normal(0, spread, (count, 1)) + np.cumsum(rng.normal(0, bend, (count, points)), 1)
    step = np.stack([np.cos(a), np.sin(a)], -1) * (rng.uniform(0.3, 1.0, (count, 1, 1)) * length / points)
    return start + np.cumsum(step, 1)


def build_metal(size=1024):
    rng = np.random.default_rng(41)
    brush = 0.6 * raster.noise((size, size), (512, 6), 1, 2) + 0.4 * raster.noise((size, size), (256, 3), 2, 3)
    fine = _wrapped_strokes(size, _scratches(rng, 260, 0.16, 0.0, 0.9), rng.uniform(0.6, 1.5, (260, 1)) * np.ones((1, 8)))
    deep = _wrapped_strokes(size, _scratches(rng, 26, 0.30, 0.3, 1.5, 0.05), rng.uniform(1.2, 2.6, (26, 1)) * np.ones((1, 8)))
    height = 0.000045 * brush - 0.00005 * fine - 0.00012 * deep
    smudge = raster.noise((size, size), 5, 3, 6, 0.6)
    tone = np.clip(0.5 + 0.9 * (brush - 0.5) + 0.22 * fine + 0.25 * deep, 0, 1)
    raster.write_png(FOLDER / "metal_detail.png", np.dstack([raster.slopes(height, METAL_TILE), tone, smudge]))


def build_concrete(size=1024):
    rng = np.random.default_rng(42)
    near, _ = _cells(size, 40, 11)
    small, _ = _cells(size, 120, 12)
    pits = np.exp(-0.5 * (near / 0.10) ** 2) * (raster.noise((size, size), 40, 13, 1) > 0.55) + 0.4 * np.exp(-0.5 * (small / 0.16) ** 2)
    trowel = raster.noise((size, size), 7, 14, 6, 0.62)
    cracks = _wrapped_strokes(size, _scratches(rng, 7, 0.7, 0.8, 1.6, 0.35, 26), rng.uniform(0.7, 1.4, (7, 1)) * np.ones((1, 26)))
    height = 0.0011 * trowel - 0.0011 * pits - 0.0010 * cracks
    tone = np.clip(0.5 + 1.1 * (raster.noise((size, size), 24, 15, 5, 0.7) - 0.5) - 0.22 * pits - 0.35 * cracks, 0, 1)
    stain = raster.noise((size, size), 3, 16, 6, 0.55)
    raster.write_png(FOLDER / "concrete_detail.png", np.dstack([raster.slopes(height, CONCRETE_TILE), tone, stain]))


def build_weave(size=512):
    y, x = np.mgrid[0:size, 0:size] / size
    n = 24
    u, v = x * n, y * n
    over = ((np.floor(u) + np.floor(v)) % 2).astype(bool)
    bow = lambda t: np.sqrt(np.clip(1 - (2 * (t % 1) - 1) ** 2, 0, 1))                  # noqa: E731
    warp, weft = bow(u) * (0.45 + 0.55 * np.sin(np.pi * (v % 1))), bow(v) * (0.45 + 0.55 * np.sin(np.pi * (u % 1)))
    thread = np.where(over, np.maximum(warp, 0.42 * bow(v)), np.maximum(weft, 0.42 * bow(u)))
    slub = 0.5 * raster.noise((size, size), (4, n * 2), 21, 2) + 0.5 * raster.noise((size, size), (n * 2, 4), 22, 2)
    tone = np.clip(thread * (0.75 + 0.5 * slub), 0, 1)
    raster.write_png(FOLDER / "weave_detail.png", np.dstack([raster.slopes(0.00022 * thread * (0.7 + 0.6 * slub), WEAVE_TILE), tone, slub]))


def build_wood(size=1024):
    y, x = np.mgrid[0:size, 0:size] / size
    boards = 8
    board = np.floor(x * boards).astype(int)
    rng = np.random.default_rng(43)
    shift, shade = rng.random(boards)[board], rng.uniform(-0.16, 0.16, boards)[board]
    # rings cut lengthwise: contours of a field stretched along the board
    field = raster.noise((size, size), (2, 16), 31, 4, 0.5)
    field = np.where(board % 2, field, field[::-1])
    rings = np.sin(2 * np.pi * (field * 7 + shift * 3 + 0.4 * x * boards))
    pores = raster.noise((size, size), (12, 340), 32, 2)
    gap = np.abs(((x * boards + 0.5) % 1) - 0.5) / boards * WOOD_TILE           # metres from the nearest edge
    groove = np.exp(-0.5 * (gap / 0.0016) ** 2)
    joint = np.abs(((y + shift) % 1) - 0.5) * WOOD_TILE
    groove = np.maximum(groove, np.exp(-0.5 * (joint / 0.0012) ** 2))
    height = 0.00012 * rings - 0.00022 * (pores > 0.62) - 0.0016 * groove
    tone = np.clip(0.5 + 0.13 * rings + shade - 0.20 * ramp((pores - 0.55) / 0.2), 0, 1) * (1 - 0.75 * groove)
    raster.write_png(FOLDER / "wood_detail.png", np.dstack([raster.slopes(height, WOOD_TILE), tone, groove]))


def build_tread(size=512):
    """Raised bars that point each way in turn, bright on top where feet have been."""
    y, x = np.mgrid[0:size, 0:size] / size * TREAD_TILE
    cell = TREAD_TILE / 4
    height = np.zeros((size, size))
    for i in range(-1, 5):
        for j in range(-1, 5):
            a = np.pi / 4 if (i + j) % 2 else -np.pi / 4
            dx, dy = x - (i + 0.5) * cell, y - (j + 0.5) * cell
            u, v = (dx * np.cos(a) + dy * np.sin(a)) / 0.0165, (-dx * np.sin(a) + dy * np.cos(a)) / 0.0042
            height = np.maximum(height, ramp((1 - np.sqrt(u ** 2 + v ** 2 + 0.6 * u ** 4)) / 0.5))
    grit = raster.noise((size, size), 64, 51, 3)
    tone = np.clip(0.36 + 0.42 * height + 0.35 * (grit - 0.5), 0, 1)
    raster.write_png(FOLDER / "tread_detail.png", np.dstack([raster.slopes(0.0010 * height + 0.00006 * grit, TREAD_TILE), tone, height]))


def build_folds(size=512):
    """Soft creases that cross and fork, every hand's width or so."""
    a, b = raster.noise((size, size), 3, 71, 2), raster.noise((size, size), 3, 72, 2)
    y, x = np.mgrid[0:size, 0:size]
    height = np.zeros((size, size))
    for k, (cells, amount) in enumerate((((5, 2), 1.0), ((3, 8), 0.8), ((9, 5), 0.4))):
        n = raster.noise((size, size), cells, 73 + k, 1)
        # the creases wander
        n = n[(y + (a * 150 - 75)).astype(int) % size, (x + (b * 150 - 75)).astype(int) % size]
        for axis in (0, 1):
            n = (np.roll(n, 1, axis) + n + np.roll(n, -1, axis)) / 3
        # broad, soft rolls rather than sharp veins, deeper in some places than in others
        roll = 1 - np.abs(2 * n - 1)
        height += amount * (roll * roll * (3 - 2 * roll)) ** 2 * (0.25 + 0.75 * raster.noise((size, size), 4, 90 + k, 2)) * 1.4
    height /= 2.1
    for axis in (0, 1, 0, 1):
        height = (np.roll(height, 2, axis) + np.roll(height, 1, axis) + height + np.roll(height, -1, axis) + np.roll(height, -2, axis)) / 5
    tone = np.clip(0.18 + 1.05 * height, 0, 1)
    raster.write_png(FOLDER / "folds_detail.png", np.dstack([raster.slopes(0.030 * height, FOLDS_TILE), tone, raster.noise((size, size), 6, 79, 4)]))


def build_grille(size=256):
    y, x = np.mgrid[0:size, 0:size] / size * 8
    x = x + 0.5 * (np.floor(y) % 2)
    far = np.hypot(x % 1 - 0.5, y % 1 - 0.5)
    steel = ramp((far - 0.33) / 0.10)
    raster.write_png(FOLDER / "grille_detail.png", np.dstack([raster.slopes(0.0012 * steel, GRILLE_TILE), 0.08 + 0.62 * steel, steel]))


def build_bricks(size=1024):
    """Fourteen courses of four bricks to a metre."""
    rng = np.random.default_rng(45)
    y, x = np.mgrid[0:size, 0:size] / size
    row = np.floor(y * 14).astype(int)
    u = x * 4 + 0.5 * (row % 2)
    brick = np.floor(u).astype(int) % 4 + row * 4
    shade = rng.uniform(-0.13, 0.13, 56)[brick]
    warp = (raster.noise((size, size), 48, 81, 3) - 0.5) * 0.006
    dx, dy = np.minimum(u % 1, 1 - u % 1) * 0.25 + warp, np.minimum(y * 14 % 1, 1 - y * 14 % 1) / 14 + warp
    face = ramp((np.minimum(dx, dy) - 0.0042) / 0.0045)
    grit = raster.noise((size, size), 160, 82, 3)
    height = 0.006 * face + 0.0016 * grit * face + 0.0010 * raster.noise((size, size), 30, 83, 3)
    tone = np.clip(0.5 + shade + 0.30 * (grit - 0.5) - 0.25 * (1 - face), 0, 1)
    raster.write_png(FOLDER / "brick_detail.png", np.dstack([raster.slopes(height, BRICK_TILE), tone, face]))


def build_sand(size=1024):
    rng = np.random.default_rng(46)
    y, x = np.mgrid[0:size, 0:size] / size
    drift = raster.noise((size, size), (7, 4), 91, 4)
    ripples = np.sin(2 * np.pi * (14 * y + 1.6 * raster.noise((size, size), 5, 92, 3) + 2 * x)) * ramp((drift - 0.45) / 0.3)
    prints = np.zeros((size, size))
    for cx, cy, a in zip(rng.random(46), rng.random(46), rng.uniform(0, np.pi, 46)):
        dx, dy = (x - cx + 0.5) % 1 - 0.5, (y - cy + 0.5) % 1 - 0.5
        u, v = (dx * np.cos(a) + dy * np.sin(a)) / 0.062, (-dx * np.sin(a) + dy * np.cos(a)) / 0.024
        r = np.sqrt(u ** 2 + v ** 2)
        prints += -np.exp(-r ** 4) + 0.5 * np.exp(-((r - 1.25) / 0.25) ** 2)
    grain = raster.noise((size, size), 300, 93, 2)
    height = 0.035 * drift + 0.004 * ripples + 0.014 * np.clip(prints, -1, 0.6) + 0.0012 * grain
    tone = np.clip(0.5 + 0.55 * (grain - 0.5) + 0.35 * (drift - 0.5) + 0.12 * np.clip(prints, -1, 1), 0, 1)
    raster.write_png(FOLDER / "sand_detail.png", np.dstack([raster.slopes(height, SAND_TILE), tone, raster.noise((size, size), 3, 94, 5)]))


def build_canvas(size=2048):
    """The mat of the ring: pulled tight and laced down round its edge, dented and scuffed in the middle."""
    rng = np.random.default_rng(44)
    y, x = np.mgrid[0:size, 0:size] + 0.5
    x, y = (x / size - 0.5) * CANVAS, (0.5 - y / size) * CANVAS
    ax, ay = np.abs(x), np.abs(y)
    edge = CANVAS / 2 - np.maximum(ax, ay)
    along = np.where(ax > ay, y, x)
    # folds run in from the lacing, and out of each corner
    pull = raster.noise((size, size), 8, 1, 3)
    lace = np.sin(2 * np.pi * along / 0.23 + 5 * pull) + 0.6 * np.sin(2 * np.pi * along / 0.107 + 9 * pull)
    height = 0.0011 * lace * np.exp(-edge / 0.16) * ramp((edge - 0.02) / 0.10)
    corner = np.hypot(CANVAS / 2 - 0.45 - ax, CANVAS / 2 - 0.45 - ay)
    fan = np.arctan2(CANVAS / 2 - 0.45 - ay, CANVAS / 2 - 0.45 - ax)
    height += 0.0016 * np.sin(fan * 19 + 3 * pull) * np.exp(-corner / 0.65) * ramp(corner / 0.25)
    # long soft ripples in the cloth, and the foam below giving way
    drift = raster.noise((size, size), 5, 2, 3)
    height += 0.0011 * (1 - np.abs(2 * raster.noise((size, size), (9, 5), 3, 3) - 1)) ** 3 + 0.004 * (drift - 0.5)
    # where boots and backs have landed
    count = 520
    px, py = (np.clip(rng.normal(0, 1.35, count), -3, 3) for _ in range(2))
    dent = np.zeros_like(x)
    for cx, cy, r, d in zip(px, py, rng.uniform(0.03, 0.10, count), rng.uniform(0.2, 1.0, count)):
        i, j = int((cx / CANVAS + 0.5) * size), int((0.5 - cy / CANVAS) * size)
        w = int(3 * r / CANVAS * size) + 1
        box = np.s_[max(j - w, 0):j + w, max(i - w, 0):i + w]
        dent[box] += d * np.exp(-0.5 * ((x[box] - cx) ** 2 + (y[box] - cy) ** 2) / r ** 2)
    height -= 0.0012 * np.minimum(dent, 2.0)
    normal = raster.slopes(height, CANVAS)
    # rubber off the boots, in short curved drags, and sweat dried into the middle
    n = 900
    lines = _scratches(rng, n, 0.035, 0.0, 9.0, 0.30, 9)
    lines += np.clip(rng.normal(0.5, 0.20, (n, 1, 2)), 0.04, 0.96) - lines[:, :1]
    wide = rng.uniform(1.0, 5.0, (n, 1)) * np.sin(np.linspace(0.2, np.pi - 0.2, 9))[None]
    faint = rng.random(n)
    scuff = np.zeros((size, size))
    for lo, amount in ((0.0, 0.16), (0.5, 0.30), (0.85, 0.55)):
        k = (faint >= lo) & (faint < {0.0: 0.5, 0.5: 0.85, 0.85: 1.1}[lo])
        scuff = np.maximum(scuff, amount * raster.strokes(size, lines[k], wide[k], 1.6))
    streaky = raster.noise((size, size), 170, 5, 2)
    scuff *= 0.45 + 0.9 * streaky
    grime = ramp((raster.noise((size, size), 6, 6, 6, 0.6) - 0.44) / 0.30) * (0.35 + 0.65 * np.exp(-(x ** 2 + y ** 2) / 5.0))
    clean = np.clip(1 - scuff - 0.20 * grime - 0.10 * raster.noise((size, size), 60, 7, 3), 0, 1)
    open_ = 1 - 0.55 * np.exp(-np.maximum(edge - 0.10, 0) / 0.10) - 0.35 * np.exp(-corner / 0.35)
    raster.write_png(FOLDER / "ring_canvas.png", np.dstack([normal, clean, np.clip(open_, 0, 1)]))


JOBS = (build_metal, build_concrete, build_weave, build_wood, build_tread, build_folds, build_grille, build_bricks, build_sand, build_canvas)
