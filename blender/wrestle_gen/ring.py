"""Ring and ringside: canvas, skirt, posts, turnbuckle pads, steps, floor mats, barricade and the arena
floor. Ropes move, so they are built in Godot (game/ring/ring_ropes.gd). Sizes come from
game/data/ring_spec.json, which the game's collision also uses.
"""
import math

import numpy as np
from mathutils import Matrix, Vector

from . import artwork
from .solids import MATS, Builder, basis, load_spec, rounded_box

MATS.update({
    "canvas":      dict(color=(0.62, 0.62, 0.61), rough=0.9),
    "apron":       dict(color=(1.0, 1.0, 1.0), rough=0.55),
    "piping":      dict(color=(0.86, 0.05, 0.42), rough=0.38),
    "post":        dict(color=(0.62, 0.64, 0.68), rough=0.30, metal=1.0),
    "steel_dark":  dict(color=(0.20, 0.21, 0.24), rough=0.42, metal=1.0),
    "chrome":      dict(color=(0.80, 0.82, 0.86), rough=0.14, metal=1.0),
    "pad":         dict(color=(0.76, 0.035, 0.38), rough=0.42),
    "pad_print":   dict(color=(1.0, 1.0, 1.0), rough=0.42),
    "pad_seam":    dict(color=(0.88, 0.88, 0.92), rough=0.55),
    "lace":        dict(color=(0.80, 0.80, 0.78), rough=0.85),
    "steps":       dict(color=(0.50, 0.52, 0.56), rough=0.38, metal=1.0),
    "steps_tread": dict(color=(0.40, 0.42, 0.45), rough=0.42, metal=1.0),
    "steps_side":  dict(color=(0.03, 0.05, 0.17), rough=0.42),
    "steps_print": dict(color=(1.0, 1.0, 1.0), rough=0.42),
    "rubber":      dict(color=(0.018, 0.018, 0.020), rough=0.80),
    "floor_mat":   dict(color=(0.030, 0.060, 0.215), rough=0.50),
    "floor_seam":  dict(color=(0.010, 0.012, 0.022), rough=0.9),
    "barricade":   dict(color=(0.022, 0.022, 0.030), rough=0.45),
    "barricade_print": dict(color=(1.0, 1.0, 1.0), rough=0.45),
    "barricade_pad": dict(color=(0.02, 0.36, 0.62), rough=0.42),
    "barricade_frame": dict(color=(0.30, 0.31, 0.34), rough=0.40, metal=1.0),
    "arena_floor": dict(color=(0.050, 0.050, 0.058), rough=0.62),
})

UP = Vector((0, 0, 1))
MATS_TOP = 0.012            # how far the mats round the ring stand out of the floor


def cushion(size, bevel, bulge, cuts=8, both=True):
    """A stuffed block: like rounded_box, with its front (-y) and back (+y) puffed out between the seams."""
    w, d, h = size
    p, n, uv, edge, faces = rounded_box(size, bevel, 4, (cuts, 1, cuts))
    p, n = p.copy(), n.copy()
    x, z = p[:, 0] / (w / 2), p[:, 2] / (h / 2)
    lift = lambda a, b: np.clip(1 - np.abs(a) ** 4, 0, 1) * np.clip(1 - np.abs(b) ** 4, 0, 1)                 # noqa: E731
    e = 1e-3
    side = np.sign(p[:, 1]) * (np.abs(n[:, 1]) > 0.5) * (1.0 if both else p[:, 1] < 0)
    p[:, 1] += side * bulge * lift(x, z)
    n[:, 0] -= side * n[:, 1] * bulge * (lift(x + e, z) - lift(x - e, z)) / (2 * e) / (w / 2)
    n[:, 2] -= side * n[:, 1] * bulge * (lift(x, z + e) - lift(x, z - e)) / (2 * e) / (h / 2)
    n /= np.linalg.norm(n, axis=1, keepdims=True)
    return p, n, uv, edge, faces


def printed(b, mat, print_mat, shape, sign, place, width, height, middle=0.0, back=False, **options):
    """A shape whose front face carries a sign `width` x `height` metres (and its `back` too); the rest is `mat`."""
    p, n, uv, edge, faces = shape
    lo, hi = -width / 2, width / 2
    ahead = (n[faces][:, :, 1].mean(1) < -0.75) | (back & (n[faces][:, :, 1].mean(1) > 0.75))
    inside = (np.abs(p[faces][:, :, 0]).max(1) < width / 2 + 1e-4) & (np.abs(p[faces][:, :, 2] - middle).max(1) < height / 2 + 1e-4)
    shown = ahead & inside
    u = (np.where(n[:, 1] < 0, p[:, 0], -p[:, 0]) - lo) / (hi - lo)
    art = artwork.spot(sign, u, (p[:, 2] - middle) / height + 0.5)
    b.add(mat, (p, n, uv, edge, faces[~shown]), place, **options)
    b.add(print_mat, (p, n, uv, edge, faces[shown]), place, art=art, **options)


# ------------------------------------------------------------------ the ring

def _canvas(b, s):
    """The cloth over the mat, pulled round its edge. The top is a fine grid, because it sinks under a landing."""
    ch, mh, ct = s["canvas_half"], s["mat_height"], s["canvas_thickness"]
    p, n, uv, edge, faces = rounded_box((2 * ch, 2 * ch, ct), 0.045, 6, (95, 95, 1))
    faces = faces[n[faces][:, :, 2].mean(1) > -0.9]             # nobody sees it from below
    b.add("canvas", (p, n, uv, edge, faces), Matrix.Translation((0, 0, mh - ct / 2)))


def _round_square(half, corner, per_side, per_corner=6):
    """Points along a square with rounded corners, counter-clockwise from the middle of the -y side: position, the
    way out, the side (0..3) and the distance along that side from its middle."""
    out = []
    flat = half - corner
    for side in range(4):
        a = side * math.pi / 2
        along, away = np.array([math.cos(a), math.sin(a)]), np.array([math.sin(a), -math.cos(a)])
        for t in np.linspace(-flat, flat, per_side):
            out.append((along * t + away * half, away, side, t))
        middle = along * flat + away * flat
        for t in np.linspace(0, math.pi / 2, per_corner + 2)[1:-1]:
            way = away * math.cos(t) + along * math.sin(t)
            out.append((middle + way * corner, way, side, flat + corner * t))
    return [np.array(v) for v in zip(*out)]


def _skirt(b, s):
    """The printed cloth that hangs from the edge of the ring to the mats."""
    ch, mh, ct = s["canvas_half"], s["mat_height"], s["canvas_thickness"]
    top, foot, half = mh - ct + 0.02, MATS_TOP + 0.002, ch - 0.040
    at, away, side, along = _round_square(half, 0.07, 130)
    at, away, side, along = (np.concatenate([v, v[:1]]) for v in (at, away, side, along))
    run = side * 2 * half + along
    run[-1] = run[0] + 8 * half
    level = np.linspace(0, 1, 13) ** 0.85                                   # 0 at the foot
    turn = run / (8 * half) * math.tau                                      # whole waves only, so that the ends meet
    wave = 0.50 * np.sin(40 * turn + 0.9 * np.sin(8 * turn)) + 0.27 * np.sin(63 * turn + 1.0) + 0.23 * np.sin(12 * turn + 2.0)
    loose = (1 - level) ** 1.25
    push = 0.004 + 0.022 * loose[None] * (0.55 + wave[:, None]) - 0.005 * (level ** 6)[None] * np.cos(60 * turn)[:, None]
    z = np.broadcast_to(foot + (top - foot) * level, push.shape)
    p = np.concatenate([at[:, None] + away[:, None] * push[..., None], z[..., None]], -1)
    wide, tall = artwork.APRON
    u = np.clip(along / wide + 0.5, 0.004, 0.996)
    art = np.stack(np.broadcast_arrays(u[:, None], np.clip((z - z.min()) / tall, 0, 1)), -1).copy()
    # each side is its own piece, so that the print can start again at the corner
    for k in range(4):
        i = np.nonzero(side[:-1] == k)[0]
        i = np.append(i, i[-1] + 1)
        a = art[i].copy()
        a[-1, :, 0] = 0.996
        b.sheet("apron", p[i], np.stack(np.broadcast_arrays(run[i][:, None], z[i]), -1), art=a.reshape(-1, 2), shade=0.5)
    # a cord where the canvas is laced to it
    q, way, _, _ = _round_square(ch - 0.012, 0.045, 24, 5)
    b.sweep("piping", np.column_stack([q + way * 0.006, np.full(len(q), mh - ct - 0.004)]), 0.013, 8, close=True)


def _corner(b, s, sx, sy):
    """A post with its cap, and three turnbuckles under laced pads."""
    ph, mh, r = s["post_half"], s["mat_height"], s["post_radius"]
    top = mh + s["post_top"]
    post = Vector((sx * ph, sy * ph, 0))
    inward = Vector((-sx, -sy, 0)).normalized()
    across = Vector((-inward.y, inward.x, 0))
    b.turn("post", [(r, mh - 0.08), (r, top - 0.03), (r - 0.004, top - 0.02)], post, segments=28)
    # a rubber boot seals the hole that the post comes through
    b.turn("rubber", [(r + 0.055, mh - 0.02), (r + 0.052, mh + 0.004), (r + 0.030, mh + 0.012), (r + 0.012, mh + 0.030), (r + 0.004, mh + 0.050),
                      (r - 0.002, mh + 0.052)], post, segments=28)
    # the cap: a turned chrome dome over a collar
    a = np.linspace(0, math.pi / 2, 9)
    b.turn("steel_dark", [(r - 0.002, top - 0.050), (r + 0.012, top - 0.044), (r + 0.014, top - 0.014), (r + 0.008, top - 0.006), (0.02, top - 0.006)],
           post, segments=28)
    b.turn("chrome", [*((0.004 + (r + 0.002) * math.cos(t), top - 0.008 + 0.055 * math.sin(t)) for t in a[:-1]), (0.0, top + 0.047)], post, segments=28)
    pw, pd, tall = s["pad_size"]
    wide, deep, tall = pw + 0.052, 0.180, tall + 0.062
    front = s["pad_inset"] + 0.165                       # from the middle of the post to the pad's face
    turn = basis(across)                                 # local -y looks into the ring
    for h in s["rope_heights"]:
        z = mh + h
        hub = post + UP * z
        # clamp round the post, with its bolts, and the threaded rod into the pad
        b.turn("steel_dark", [(r - 0.001, z - 0.038), (r + 0.013, z - 0.036), (r + 0.013, z + 0.036), (r - 0.001, z + 0.038)], post, segments=28)
        for e in (-1, 1):
            b.box("steel_dark", hub + across * (e * (r + 0.024)), (0.040, 0.030, 0.052), basis=turn, bevel=0.005, segments=2)
            b.tube("chrome", hub + across * (e * (r + 0.026)) - inward * 0.026, hub + across * (e * (r + 0.026)) + inward * 0.026, 0.0075, 6)
        b.tube("chrome", hub + inward * r, hub + inward * (front - deep + 0.02), 0.012, 10)
        b.tube("steel_dark", hub + inward * (r + 0.006), hub + inward * (r + 0.030), 0.024, 6, rim=0.003)
        # the pad: stuffed vinyl with a star on its face, corded along both seams and laced behind
        c = hub + inward * (front - deep / 2)
        place = Matrix.Translation(c) @ turn
        w, _, tall_in = wide - 2 * 0.034, deep, tall - 2 * 0.034
        printed(b, "pad", "pad_print", cushion((wide, deep, tall), 0.034, 0.012, 6), "pad", place, w, tall_in, shade=0.5)
        for y, thick in ((-deep / 2 + 0.030, 0.0042), (deep / 2 - 0.030, 0.0042)):
            loop = _seam(wide / 2 + 0.0005, tall / 2 + 0.0005, 0.030, y)
            b.sweep("pad_seam", [place @ Vector(q) for q in loop], thick, 6, close=True)
        for k in range(4):
            x0, x1 = -wide / 2 + 0.05 + k * (wide - 0.1) / 4, -wide / 2 + 0.05 + (k + 1) * (wide - 0.1) / 4
            y = deep / 2 + 0.010
            for z0, z1 in ((-tall * 0.28, tall * 0.28), (tall * 0.28, -tall * 0.28)):
                b.tube("lace", place @ Vector((x0, y, z0)), place @ Vector((x1, y, z1)), 0.0032, 5, ends=False)


def _seam(half_w, half_h, corner, y, steps=5):
    """A rounded rectangle in the plane at depth y."""
    out = []
    for sx, sz, a0 in ((1, 1, 0.0), (-1, 1, 0.5), (-1, -1, 1.0), (1, -1, 1.5)):
        for k in range(steps + 1):
            a = (a0 + 0.5 * k / steps) * math.pi
            out.append((sx * (half_w - corner) + corner * math.cos(a), y, sz * (half_h - corner) + corner * math.sin(a)))
    return out


# ------------------------------------------------------------------ ringside

def _steps(s):
    """Welded steel steps on two opposite corners: chequer plate treads between solid sides, on rubber feet."""
    b = Builder("steps")
    ch, ph, mh, wide = s["canvas_half"], s["post_half"], s["mat_height"], s["steps_width"]
    run, rise = 0.36, mh / 3
    for sx in (-1, 1):
        # x runs out from the ring, y across the flight
        out_way, across = Vector((sx, 0, 0)), Vector((0, sx, 0))
        foot = Vector((sx * ch, -sx * (ph - 0.75), 0))
        rot = basis(out_way)

        def at(x, y, z):
            return foot + out_way * x + across * y + UP * z

        for i in range(3):
            h, out = rise * (i + 1), run * (3 - i)
            # tread, its rolled nose, and the riser under it
            b.box("steps_tread", at(out - run / 2 - 0.012, 0, h - 0.010), (run + 0.024, wide - 0.02, 0.020), basis=rot, bevel=0.004, segments=2)
            b.tube("steps", at(out - 0.006, -wide / 2 + 0.012, h - 0.014), at(out - 0.006, wide / 2 - 0.012, h - 0.014), 0.0155, 12)
            b.box("steps", at(out - 0.022, 0, h - rise / 2 - 0.014), (0.012, wide - 0.04, rise - 0.028), basis=rot)
            b.box("steps_side", at(out - 0.0145, 0, h - rise / 2 - 0.012), (0.006, wide - 0.16, rise - 0.11), basis=rot, bevel=0.002, segments=1)
            for e in (-1, 1):
                for z in (-1, 1):
                    b.ball("steps", at(out - 0.013, e * (wide / 2 - 0.055), h - rise / 2 - 0.012 + z * (rise / 2 - 0.045)), 0.0075, 8)
        # the sides, cut to the flight in one piece, with a grab hole
        outline = [(0.004, 0.030), (3 * run - 0.012, 0.030)]
        for i in range(3):
            h, out = rise * (i + 1), run * (3 - i)
            outline += [(out - 0.012, h - 0.024), (out - run - 0.012 if i < 2 else 0.004, h - 0.024)]
        hole = [(x + run * 1.35, z + rise * 0.62) for x, _, z in _seam(0.085, 0.024, 0.022, 0.0, 4)]
        for e in (-1, 1):
            face = Matrix((out_way * -e, UP, across * e)).transposed().to_4x4()
            pts, cut = (outline, hole) if e < 0 else ([(-x, z) for x, z in reversed(outline)], [(-x, z) for x, z in reversed(hole)])
            b.prism("steps_side", pts, at(0, e * (wide / 2 - 0.010), 0), face, 0.010, 0.002, holes=[cut])
            b.box("steps", at(run * 1.5, e * (wide / 2 + 0.002), 0.050), (run * 3 - 0.02, 0.006, 0.040), basis=rot, bevel=0.002, segments=1)
            sign = Matrix.Translation(at(run * 0.98, e * (wide / 2 + 0.0012), rise * 1.52)) @ rot @ Matrix.Rotation(0 if e < 0 else math.pi, 4, "Z")
            printed(b, "steps_side", "steps_print", rounded_box((0.62, 0.0024, 0.198), 0.0), "steps", sign, 0.62, 0.198)
            for x in (0.10, run * 3 - 0.10):
                b.box("rubber", at(x, e * (wide / 2 - 0.05), 0.016), (0.09, 0.07, 0.032), basis=rot, bevel=0.006, segments=2)
    return b.finish()


def _floor_mats(b, s):
    """Vinyl mats round the ring, laid edge to edge. Whoever is outside stands on the arena's floor at 0, so the mats
    reach below it and only their tops stand out: thicker ones would swallow boots and the pieces of a broken table."""
    ch, outer = s["canvas_half"], s["canvas_half"] + s["floor_mat_width"]
    b.box("floor_seam", (0, 0, 0.0), (2 * outer - 0.02, 2 * outer - 0.02, 0.012))
    n = 6
    tile = 2 * outer / n
    rng = np.random.default_rng(9)
    for i in range(n):
        for j in range(n):
            x, y = -outer + (i + 0.5) * tile, -outer + (j + 0.5) * tile
            if max(abs(x), abs(y)) < ch - tile / 2 + 0.01:
                continue                 # under the ring
            tilt = Matrix.Rotation(rng.normal(0, 0.0012), 4, "Z")
            b.box("floor_mat", (x, y, MATS_TOP - 0.0165 + rng.uniform(-0.0008, 0.0008)), (tile - 0.007, tile - 0.007, 0.033), basis=tilt, bevel=0.011, segments=4,
                  cuts=(4, 4, 1))


def _barricade(b, s):
    """Padded crowd barriers round ringside, on steel frames, open at the aisle (+y)."""
    bh, far, aisle = s["barricade_height"], s["barricade_half"], s["aisle_width"]
    runs = [(Vector((-far, -far, 0)), Vector((far, -far, 0))), (Vector((far, -far, 0)), Vector((far, far, 0))),
            (Vector((-far, far, 0)), Vector((-far, -far, 0))), (Vector((far, far, 0)), Vector((aisle / 2, far, 0))),
            (Vector((-aisle / 2, far, 0)), Vector((-far, far, 0)))]
    count = 0
    for a, c in runs:
        length = (c - a).length
        d = (c - a) / length
        n = max(1, round(length / 2.0))
        seg = length / n
        away = Vector((d.y, -d.x, 0))                   # towards the crowd
        turn = basis(d)
        for i in range(n):
            m = a + d * (i + 0.5) * seg
            count += 1
            place = Matrix.Translation(m + UP * 0.545) @ turn
            wide, tall = seg - 0.030, 0.86
            printed(b, "barricade", "barricade_print", cushion((wide, 0.092, tall), 0.024, 0.010, 10), "barrier_a" if count % 2 else "barrier_b",
                    place, wide - 0.048, tall - 0.048, back=True, shade=0.5)
            # a soft roll along the top, stitched every half metre
            z = bh + 0.012
            b.box("barricade_pad", m + UP * z, (seg - 0.016, 0.150, 0.105), basis=turn, bevel=0.046, segments=6)
            for k in range(1, 4):
                q = m + d * (seg * (k / 4 - 0.5)) + UP * z
                b.sweep("pad_seam", [q + turn @ Vector((0, y, w)) for y, w in _ring_of(0.0755, 0.053, 0.046)], 0.0022, 5, close=True)
            # frame: a rail along the floor, uprights and splayed feet
            b.box("barricade_frame", m + UP * 0.075, (seg - 0.05, 0.045, 0.045), basis=turn, bevel=0.006, segments=2)
            for e in (-1, 1):
                foot = m + d * (e * (seg / 2 - 0.16))
                b.pipe("barricade_frame", [foot + away * 0.30 + UP * 0.016, foot + away * 0.24 + UP * 0.020, foot + away * 0.055 + UP * 0.115,
                                           foot - away * 0.055 + UP * 0.115, foot - away * 0.24 + UP * 0.020, foot - away * 0.30 + UP * 0.016], 0.0165, 8,
                       bend=0.05, steps=3)
                for side in (-1, 1):
                    b.box("rubber", foot + away * (side * 0.29) + UP * 0.010, (0.055, 0.07, 0.020), basis=turn, bevel=0.005, segments=2)
        for p in (a, c):
            b.cylinder("barricade_frame", p, bh + 0.02, 0.030, segments=12, rim=0.004)


def _ring_of(half_w, half_h, corner, steps=3):
    return [(p[0], p[2]) for p in _seam(half_w, half_h, corner, 0.0, steps)]


def build_ring():
    s = load_spec()
    ring = Builder("ring")
    _canvas(ring, s)
    _skirt(ring, s)
    for sx in (-1, 1):
        for sy in (-1, 1):
            _corner(ring, s, sx, sy)
    floor = Builder("ringside")
    _floor_mats(floor, s)
    floor.box("arena_floor", (0, 0, -0.05), (60, 60, 0.1))
    _barricade(floor, s)
    return [ring.finish(), _steps(s), floor.finish()]
