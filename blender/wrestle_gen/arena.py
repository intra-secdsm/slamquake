"""The arena around ringside: the stands on all sides with their stairs, rails and LED boards, the entrance
set with a big screen, the ramp down to the aisle, the lighting rig over the ring and the dark hall behind it
all. Dimensions come from ring_spec.json ("arena"). venues.py builds the other tour stops from the same parts.

Blender +Y is Godot -Z: the stage is at +Y here, behind the ring from the hard camera. The crowd
is instanced in Godot (game/arena/crowd.gd) on the same steps. Every lamp is listed in arena.json, from which
game/arena/lamps.gd makes the flares and the beams.

A venue is a few objects, which the game treats differently: "arena" is the house, which the lights over the ring
don't reach; "floor" is what lies and stands round the ring, which they do; "overhead" is what the match camera
climbs over and backs out through, the lights and the roof beams over the ring and the wall behind the camera;
"titantron_screen" and "monitors" show live pictures.
"""
import math

import numpy as np
from mathutils import Matrix, Vector

from .artwork import spot, suite
from .solids import Builder, MATS, basis, load_spec

MATS.update({
    # the stands
    "seat_tier": dict(color=(0.105, 0.105, 0.125), rough=0.75),
    "seat_riser": dict(color=(0.075, 0.075, 0.095), rough=0.75),
    "tier_edge": dict(color=(0.16, 0.16, 0.19), rough=0.45),
    "tier_side": dict(color=(0.030, 0.026, 0.055), rough=0.5),
    "step_edge": dict(color=(0.85, 0.62, 0.06), rough=0.6),
    "rail": dict(color=(0.60, 0.61, 0.64), rough=0.30, metal=1.0),
    # the hall
    "wall": dict(color=(0.050, 0.046, 0.070), rough=0.85),
    "ceiling": dict(color=(0.012, 0.012, 0.018), rough=0.95),
    "doorway": dict(color=(0.004, 0.004, 0.006), rough=1.0),
    "window": dict(color=(0.05, 0.05, 0.05), rough=0.10),
    "drape": dict(color=(0.115, 0.075, 0.215), rough=0.9),
    "girder": dict(color=(0.13, 0.13, 0.155), rough=0.45, metal=0.8),
    "banner": dict(color=(1.0, 1.0, 1.0), rough=0.8),
    "exit_sign": dict(color=(1.0, 1.0, 1.0), rough=0.4),
    # the set
    "stage": dict(color=(0.040, 0.038, 0.055), rough=0.34, metal=0.0),
    "stage_floor": dict(color=(0.022, 0.021, 0.030), rough=0.16),
    "trim": dict(color=(0.70, 0.71, 0.74), rough=0.20, metal=1.0),
    "truss": dict(color=(0.58, 0.59, 0.62), rough=0.34, metal=1.0),
    "logo": dict(color=(0.86, 0.88, 0.94), rough=0.12, metal=1.0),
    "logo_side": dict(color=(0.95, 0.06, 0.48), rough=0.35, emit=(1.0, 0.05, 0.50), emit_strength=0.55),
    "logo_rim": dict(color=(1.0, 0.76, 0.05), rough=0.4, emit=(1.0, 0.70, 0.05), emit_strength=1.7),
    "neon_pink": dict(color=(1.0, 0.17, 0.84), rough=0.4, emit=(1.0, 0.17, 0.84), emit_strength=1.8),
    "neon_cyan": dict(color=(0.0, 0.9, 1.0), rough=0.4, emit=(0.0, 0.9, 1.0), emit_strength=1.8),
    "led_pink": dict(color=(1.0, 0.17, 0.84), rough=0.5, emit=(1.0, 0.17, 0.84), emit_strength=1.6),
    "led_cyan": dict(color=(0.0, 0.9, 1.0), rough=0.5, emit=(0.0, 0.9, 1.0), emit_strength=1.6),
    "led_gold": dict(color=(1.0, 0.8, 0.1), rough=0.5, emit=(1.0, 0.72, 0.08), emit_strength=1.6),
    "led_board": dict(color=(0.01, 0.01, 0.012), rough=0.35),
    "led_meter": dict(color=(0.01, 0.01, 0.012), rough=0.35),
    "screen": dict(color=(0.02, 0.02, 0.02), rough=0.3),
    "fixture": dict(color=(0.022, 0.022, 0.026), rough=0.42),
    "lens": dict(color=(0.75, 0.78, 0.85), rough=0.10, emit=(1.0, 0.95, 0.85), emit_strength=5.0),
    "ramp": dict(color=(0.17, 0.17, 0.19), rough=0.42, metal=0.85),
    "runner": dict(color=(0.030, 0.028, 0.045), rough=0.9),
    "curtain": dict(color=(0.30, 0.010, 0.060), rough=0.8),
    "speaker": dict(color=(0.026, 0.026, 0.030), rough=0.62),
    "speaker_grille": dict(color=(0.16, 0.16, 0.175), rough=0.45, metal=0.7),
    # ringside
    "floor_gloss": dict(color=(0.030, 0.030, 0.042), rough=0.24),
    "desk": dict(color=(0.026, 0.026, 0.034), rough=0.38),
    "desk_top": dict(color=(0.055, 0.055, 0.065), rough=0.22),
    "desk_print": dict(color=(1.0, 1.0, 1.0), rough=0.4),
    "case": dict(color=(0.035, 0.036, 0.042), rough=0.5),
    "case_print": dict(color=(1.0, 1.0, 1.0), rough=0.5),
    "paper": dict(color=(0.80, 0.80, 0.77), rough=0.85),
    "brass": dict(color=(0.86, 0.62, 0.22), rough=0.20, metal=1.0),
    "table_wood": dict(color=(0.38, 0.23, 0.12), rough=0.5),
    "folding_chair": dict(color=(0.50, 0.52, 0.56), rough=0.30, metal=1.0),
})

X, Y, UP = Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1))
PINK, CYAN, WHITE = 0, 1, 2             # a lamp's colour: the venue's two, or warm white


def turned_to(side):
    """The frame of one side of the bowl (0: the hard camera's, 1: +x, 2: round the stage, 3: -x), in which x runs
    along the rows and y towards the ring, so that rows lie at negative y."""
    return Matrix.Rotation(side * math.pi / 2, 4, "Z")


def frame(x, y, z):
    """A rotation from its three axes."""
    return Matrix((Vector(x).normalized(), Vector(y).normalized(), Vector(z).normalized())).transposed().to_4x4()


def facing(b, mat, x0, x1, y, z, tall, art=None, **options):
    """An upright rectangle from x0 to x1 that faces the ring in the frame of a side. From there x runs to the left, so
    `art` starts at x1."""
    b.panel(mat, (x1, y, z), -X * (x1 - x0), UP * tall, art=art, **options)


def shaded(low, high):
    """How open a wall lies: `low` at its foot and `high` at its top."""
    return lambda s, t: low + (high - low) * np.sqrt(t)


def tube_run(b, mat, points, radius, segments=8, **options):
    """Straight bars from point to point, with a ball on every corner."""
    for p, q in zip(points, points[1:]):
        b.tube(mat, p, q, radius, segments=segments, ends=False, **options)
    for p in points:
        b.ball(mat, p, radius, segments, **options)


# ------------------------------------------------------------------ lamps

def lamp(b, at, aim, colour=WHITE, size=1.0, beam=0.0, spread=5.0, swing=0.0, power=1.0):
    """List a light: where its lens is, where it points, how big its flare is, how long and wide (degrees) its beam is,
    and how far it swings about."""
    at, d = Vector(at), Vector(aim) - Vector(at)
    if b.frame is not None:
        at, d = b.frame @ at, b.frame.to_3x3() @ d
    d = d.normalized()
    b.lamps.append([round(float(v), 4) for v in (at.x, at.z, -at.y, d.x, d.z, -d.y, colour, size, beam, spread, swing, power)])


def mover(b, hang, aim, up=False, **light):
    """A moving head under `hang` (or standing on it when `up`), pointed at `aim`: base, yoke and a head with a lens."""
    hang, aim, way = Vector(hang), Vector(aim), 1 if up else -1
    if not up:
        b.tube("fixture", hang + UP * 0.02, hang - UP * 0.13, 0.022, segments=8)
        for dx in (-0.05, 0.05):
            b.box("truss", hang + Vector((dx, 0, -0.02)), (0.018, 0.07, 0.10), bevel=0.004, segments=1)
    base = hang + UP * (0.06 if up else -0.17)
    b.box("fixture", base, (0.27, 0.27, 0.11), bevel=0.028, segments=2)
    pivot = base + UP * (way * 0.29)
    d = (aim - pivot).normalized()
    flat = Vector((d.x, d.y, 0))
    flat = flat.normalized() if flat.length > 1e-4 else Vector((0, -1, 0))
    across = Vector((-flat.y, flat.x, 0))
    for e in (-1, 1):
        b.box("fixture", pivot + across * (e * 0.147) - UP * (way * 0.10), (0.036, 0.11, 0.33), basis=basis(across, UP), bevel=0.012, segments=1)
        b.tube("trim", pivot + across * (e * 0.120), pivot + across * (e * 0.174), 0.026, segments=10)
    r = np.array([(0, -0.19), (0.060, -0.19), (0.098, -0.15), (0.104, -0.09), (0.088, -0.088), (0.088, -0.074), (0.104, -0.072), (0.104, -0.046),
                  (0.088, -0.044), (0.088, -0.030), (0.106, -0.028), (0.110, 0.13), (0.126, 0.15), (0.126, 0.215), (0.112, 0.215), (0.110, 0.19)])
    b.turn("fixture", r, base=pivot, axis=tuple(d), segments=16)
    b.turn("lens", [(0.111, 0.185), (0.075, 0.200), (0, 0.206)], base=pivot, axis=tuple(d), segments=16)
    lamp(b, pivot + d * 0.21, aim, **light)


def par(b, hang, aim, **light):
    """A plain can with a flared rim."""
    hang, aim = Vector(hang), Vector(aim)
    pivot = hang - UP * 0.24
    d = (aim - pivot).normalized()
    across = Vector((-d.y, d.x, 0)).normalized()
    for e in (-1, 1):
        b.tube("fixture", hang, pivot + across * (e * 0.125), 0.009, segments=5, ends=False)
    b.turn("fixture", [(0, -0.16), (0.055, -0.16), (0.095, -0.12), (0.110, 0.10), (0.122, 0.11), (0.122, 0.13), (0.104, 0.13), (0.102, 0.08)],
           base=pivot, axis=tuple(d), segments=12)
    b.turn("lens", [(0.103, 0.075), (0.06, 0.09), (0, 0.095)], base=pivot, axis=tuple(d), segments=12)
    lamp(b, pivot + d * 0.10, aim, **light)


def lattice(b, p0, p1, width, side, mat="truss", chord=0.025, web=0.012, bay=None):
    """A box truss from p0 to p1: four chords `width` apart, with a ladder and diagonals on each face. `side` is any
    direction across it."""
    p0, p1 = Vector(p0), Vector(p1)
    axis = (p1 - p0).normalized()
    u = (Vector(side) - axis * axis.dot(Vector(side))).normalized()
    v = axis.cross(u)
    length = (p1 - p0).length
    n = max(1, round(length / (bay or width * 1.5)))
    step = length / n
    h = width / 2
    corners = [u * h + v * h, -u * h + v * h, -u * h - v * h, u * h - v * h]
    for c in corners:
        b.tube(mat, p0 + c, p1 + c, chord, segments=8)
    for i in range(n + 1):
        at = p0 + axis * (i * step)
        for k in range(4):
            b.tube(mat, at + corners[k], at + corners[(k + 1) % 4], web, segments=5, ends=False)
        if i < n:
            nxt = at + axis * step
            for k in range(4):
                a0, a1 = (corners[k], corners[(k + 1) % 4]) if i % 2 else (corners[(k + 1) % 4], corners[k])
                b.tube(mat, at + a0, nxt + a1, web, segments=5, ends=False)


# ------------------------------------------------------------------ the stands

def stairs(a, side, half):
    """Where the stairs cut through a row that reaches `half` metres either way. crowd.gd leaves out the same places."""
    out = []
    for i in range(-8, 8):
        x = (i + 0.5) * a["stairs_every"]
        inner = a["stage_half_width"] + 1.2 if side == 2 else -1.0
        if abs(x) + a["stairs_half"] < half - 0.7 and abs(x) - a["stairs_half"] > inner:
            out.append(x)
    return out


def tiers(b, a, tread="seat_tier", riser="seat_riser", edge="tier_edge", board=True, side_wall="tier_side", neon=True):
    """The stepped floor of the stands: a square bowl, with the far side cut away for the stage. Stairs run up
    through the rows, and a wall with an LED board and a handrail fronts the first."""
    inner, rows, depth, rise = a["stands_inner"], a["rows"], a["row_depth"], a["row_rise"]
    gap = a["stage_half_width"] + 0.5
    sw = a["stairs_half"]
    rail_top = rise + 0.98
    for side in range(4):
        with b.moved(turned_to(side)):
            def spans(half):
                return [(-half, -gap), (gap, half)] if side == 2 else [(-half, half)]

            for r in range(rows):
                d, h = inner + r * depth, (r + 1) * rise
                half = d + depth
                for x0, x1 in spans(half):
                    if r:
                        facing(b, riser, x0, x1, -d, h - rise, rise, open_=shaded(0.35, 0.95))
                    b.panel(tread, (x1, -d, h), -X * (x1 - x0), -Y * depth, nv=3, open_=lambda s, t: 1.0 - 0.6 * t ** 3)
                    b.box(edge, ((x0 + x1) / 2, -d + 0.004, h - 0.018), (x1 - x0, 0.045, 0.045), bevel=0.008, segments=1)
                for x in stairs(a, side, half):
                    # an extra step halfway up, with a bright edge and a lamp in its side
                    b.box(tread, (x, -(d + depth * 0.75), h + rise / 4), (2 * sw, depth / 2, rise / 2), bevel=0.008, segments=1)
                    for y, z in ((-d - 0.030, h + 0.003), (-d - depth / 2 - 0.030, h + rise / 2 + 0.003)):
                        b.box("step_edge", (x, y, z), (2 * sw, 0.055, 0.006))
                    for e in (-1, 1):
                        b.box("led_gold", (x + e * (sw - 0.06), -d + 0.030, h - rise * 0.45), (0.05, 0.012, 0.03), bevel=0.005, segments=1)
                    if r % 3 == 1 and r + 1 < rows:             # a hoop to hold on to
                        q0, q1 = Vector((x, -d - 0.12, h)), Vector((x, -d - 0.12 - depth, h + rise))
                        b.pipe("rail", [q0, q0 + UP * 0.92, q1 + UP * 0.92, q1], 0.021, segments=8, bend=0.10)
            # the wall in front
            for x0, x1 in spans(inner):
                facing(b, "tier_side", x0, x1, -inner + 0.05, 0, rise + 0.10, open_=shaded(0.4, 1.0))
                b.box("trim", ((x0 + x1) / 2, -inner + 0.015, rise + 0.11), (x1 - x0, 0.09, 0.035), bevel=0.010, segments=1)
                if board:
                    along = side * 2 * inner
                    facing(b, "led_board", x0 + 0.06, x1 - 0.06, -inner + 0.054, 0.085, 0.36, art=(-(along + x1) / 0.36, 0.0, -(along + x0) / 0.36, 1.0))
                b.box("trim", ((x0 + x1) / 2, -inner + 0.055, 0.045), (x1 - x0, 0.02, 0.03), bevel=0.006, segments=1)
                n = max(2, round((x1 - x0) / 1.7))
                for i in range(n + 1):
                    x = x0 + 0.05 + (x1 - x0 - 0.10) * i / n
                    b.tube("rail", (x, -inner + 0.01, rise + 0.10), (x, -inner + 0.01, rail_top), 0.018, segments=8, ends=False)
                    b.cylinder("rail", (x, -inner + 0.01, rise + 0.125), 0.012, 0.040, segments=10)
                for z, radius in ((rail_top, 0.027), (rise + 0.55, 0.014)):
                    b.tube("rail", (x0 + 0.02, -inner + 0.01, z), (x1 - 0.02, -inner + 0.01, z), radius, segments=10)
    # the ends of the rows beside the stage, with a light along every step
    for sx in (-1, 1):
        outline, line = [(inner, 0.0)], []
        for r in range(rows):
            d, h = inner + r * depth, (r + 1) * rise
            outline += [(d, h), (d + depth, h)]
            line += [(d, h), (d + depth, h)]
        outline.append((inner + rows * depth, 0.0))
        out = -sx                               # which way the wall faces: towards the stage
        side_frame = frame(Y, UP, X)
        b.prism(side_wall, outline[::-1], (sx * gap + min(out, 0) * 0.06, 0, 0), side_frame, 0.06)
        if neon:
            tube_run(b, "neon_pink" if sx < 0 else "neon_cyan", [(sx * gap + out * 0.075, d, h - 0.10) for d, h in line], 0.020)


def concourse(b, a, colours=("led_pink", "led_cyan")):
    """Above the last row: a walkway with doors and exit signs, an LED board all the way round, and rows of windows."""
    inner, rows, depth, rise = a["stands_inner"], a["rows"], a["row_depth"], a["row_rise"]
    top, back = rows * rise, inner + rows * depth
    far = back + 1.6
    for side in range(4):
        with b.moved(turned_to(side)):
            b.panel("seat_tier", (far, -back, top), -X * 2 * far, -Y * (far - back))
            facing(b, "wall", -far, far, -far, top, 2.5, open_=shaded(0.35, 1.0))
            doors = stairs(a, side, back)
            for x in doors:
                facing(b, "doorway", x - 0.85, x + 0.85, -far + 0.02, top, 2.05)
                for e in (-1, 1):
                    b.box("trim", (x + e * 0.88, -far + 0.03, top + 1.04), (0.07, 0.05, 2.08), bevel=0.01, segments=1)
                b.box("trim", (x, -far + 0.03, top + 2.09), (1.83, 0.05, 0.07), bevel=0.01, segments=1)
                u, v = spot("exit", np.array([0, 1]), np.array([0, 1])).T
                b.box("fixture", (x, -far + 0.16, top + 2.31), (0.62, 0.10, 0.28), bevel=0.012, segments=1)
                facing(b, "exit_sign", x - 0.29, x + 0.29, -far + 0.216, top + 2.185, 0.25, art=(u[0], v[0], u[1], v[1]))
            # the board
            z = top + 2.55
            b.box("stage", (0, -far + 0.10, z + 0.55), (2 * far, 0.24, 1.10), bevel=0.02, segments=1)
            along = side * 2 * far
            facing(b, "led_board", -far + 0.3, far - 0.3, -far + 0.225, z + 0.16, 0.78, art=(-(along + far - 0.3) / 0.78, 0.0, -(along - far + 0.3) / 0.78, 1.0))
            for dz, mat in ((0.07, colours[0]), (1.03, colours[1])):
                b.box(mat, (0, -far + 0.228, z + dz), (2 * far - 0.6, 0.012, 0.035))
            # boxes for those who can afford them, some with the lights on
            z += 1.25
            facing(b, "wall", -far, far, -far - 0.02, z, 2.2)
            n = int((2 * far - 3) / 2.1)
            for i in range(n):
                x = (i - (n - 1) / 2) * 2.1
                facing(b, "window", x - 0.88, x + 0.88, -far, z + 0.35, 1.05, art=suite((i * 5 + side * 3 + i // 8) % 8))
                b.box("trim", (x, -far + 0.03, z + 0.33), (1.90, 0.06, 0.05), bevel=0.008, segments=1)
                for dx in (-0.93, 0.0):
                    b.box("tier_edge", (x + dx, -far + 0.02, z + 0.88), (0.05, 0.05, 1.12), bevel=0.008, segments=1)


def hall(b, a, height):
    """The walls and roof, with girders across."""
    far = a["stands_inner"] + a["rows"] * a["row_depth"] + 1.62
    for side in range(4):
        with b.moved(turned_to(side)):
            facing(b, "wall", -far, far, -far - 0.03, 0, height)
    b.panel("ceiling", (-far, far, height), X * 2 * far, -Y * 2 * far)
    for y in (-14.0, -7.0, 0.0, 7.0, 14.0):
        if abs(y) < far - 1:
            lattice(b, (-far, y, height - 0.9), (far, y, height - 0.9), 0.95, UP, "girder", 0.05, 0.024)


def lamp_bars(b, a, z, back=3.4, sides=(1, 2, 3), power=1.0):
    """Bars of cans over the stands, looking down at the ring."""
    d = a["stands_inner"] + a["rows"] * a["row_depth"] - back
    for side in sides:
        with b.moved(turned_to(side)):
            half = d - 2.0
            for x0, x1 in ([(-half, -7.2), (7.2, half)] if side == 2 else [(-half, half)]):
                for z_, r in ((z, 0.030), (z - 0.42, 0.024)):
                    b.tube("girder", (x0, -d, z_), (x1, -d, z_), r, segments=8)
                n = max(1, round((x1 - x0) / 1.25))
                for i in range(n + 1):
                    x = x0 + 0.2 + (x1 - x0 - 0.4) * i / n
                    b.tube("girder", (x, -d, z), (x, -d, z - 0.42), 0.012, segments=5, ends=False)
                    par(b, (x, -d, z - 0.44), (x * 0.35, 0, 1.5), colour=(WHITE, PINK, WHITE, CYAN)[i % 4], size=0.85 if i % 2 else 1.15, power=power)
                for x in (x0 + 0.5, x1 - 0.5):
                    b.tube("rail", (x, -d, z), (x, -d, z + 6), 0.012, segments=5, ends=False)


def banners(b, places):
    """Printed cloth hung from a bar. `places` = (sign, middle of the bar, the way it faces, width, height)."""
    for sign, at, face, wide, tall in places:
        at, face = Vector(at), Vector(face)
        right = UP.cross(face).normalized()
        for turn in (1, -1):
            r, f = right * turn, face * turn
            s, t = np.meshgrid(np.linspace(0, 1, 13), np.linspace(0, 1, 9), indexing="ij")
            wave = 0.030 * np.sin(s * 9.0 + at.x + at.y) * (0.25 + 0.75 * (1 - t))
            p = np.array(at) + (s[..., None] - 0.5) * wide * np.array(r) - (1 - t[..., None]) * tall * np.array(UP) + (wave * turn + 0.004)[..., None] * np.array(f)
            if turn < 0:
                p = np.array(at) + (s[..., None] - 0.5) * wide * np.array(r) - (1 - t[..., None]) * tall * np.array(UP) + (0.004 - wave[::-1])[..., None] * np.array(f)
            b.sheet("banner", p, uv=np.stack([s * wide, t * tall], -1), art=spot(sign, s.ravel(), t.ravel()))
        b.tube("rail", at - right * (wide / 2 + 0.08), at + right * (wide / 2 + 0.08), 0.026, segments=8)
        b.tube("rail", at - right * (wide / 2 + 0.02) - UP * tall, at + right * (wide / 2 + 0.02) - UP * tall, 0.018, segments=8)
        for e in (-0.42, 0.42):
            b.tube("rail", at + right * (e * wide), at + right * (e * wide) + UP * 5, 0.007, segments=4, ends=False)


def drapes(b, mat, x0, x1, y, z0, z1, folds, deep=0.09, art=None):
    """Cloth in folds across the set, facing the ring (-y)."""
    n = folds * 8
    s, t = np.meshgrid(np.linspace(0, 1, n + 1), np.linspace(0, 1, 9), indexing="ij")
    phase = s * folds * math.tau
    lean = 1.0 + 0.35 * (1 - t)
    depth = deep * lean * (np.sin(phase) + 0.25 * np.sin(2 * phase + 1.0 + 2.0 * np.sin(s * 11)))
    p = np.stack([x0 + (x1 - x0) * s + 0.25 * deep * np.sin(2 * phase) * lean, y - depth, z0 + (z1 - z0) * t], -1)
    hidden = np.clip(0.62 + 0.38 * depth / (1.2 * deep), 0.12, 1.0)
    options = {} if art is None else {"art": np.stack([art[0] + (art[1] - art[0]) * s, t], -1).reshape(-1, 2)}
    b.sheet(mat, p, open_=hidden.ravel(), **options)


# ------------------------------------------------------------------ the set

def stage(b, a, s, outdoor=False):
    """The entrance set: a gloss deck fronted by LED boards, the big screen in its frame between two truss towers,
    the name in lights on top, a curtained doorway underneath, level meters and loudspeakers."""
    front, back, hw, sh = a["stage_front"], a["stage_back"], a["stage_half_width"], a["stage_height"]
    sw, sb, st = a["screen_half_width"], a["screen_bottom"], a["screen_top"]
    mid, aisle, y = (front + back) / 2, s["aisle_width"], back - 0.3
    # deck
    b.box("stage", (0, mid, sh / 2 - 0.02), (2 * hw, back - front, sh - 0.04), bevel=0.02, segments=1)
    b.box("stage_floor", (0, mid, sh - 0.02), (2 * hw + 0.06, back - front + 0.06, 0.04), bevel=0.012, segments=2)
    b.tube("neon_pink", (-hw, front - 0.045, sh - 0.075), (hw, front - 0.045, sh - 0.075), 0.022, segments=10)
    for sx in (-1, 1):
        x0, x1 = sorted((sx * (aisle / 2 + 0.22), sx * (hw - 0.12)))
        b.box("trim", ((x0 + x1) / 2, front - 0.012, 0.545), (x1 - x0 + 0.10, 0.045, 0.70), bevel=0.012, segments=2)
        b.panel("led_board", (x0, front - 0.037, 0.245), X * (x1 - x0), UP * 0.60, art=((x0 + 40) / 0.60, 0.0, (x1 + 40) / 0.60, 1.0))
        b.tube("neon_cyan", (x0, front - 0.03, 0.10), (x1, front - 0.03, 0.10), 0.016, segments=8)
        # lines of light in the floor that lead to the top of the ramp
        b.box("led_cyan", (sx * (aisle / 2 + 0.06), mid - 0.4, sh + 0.002), (0.045, back - front - 1.4, 0.006))
        b.box("led_pink", (sx * (hw - 0.35), mid - 0.1, sh + 0.002), (0.045, back - front - 0.8, 0.006))
    # the wall behind it all
    top = st + 1.55
    b.box("stage", (0, back + 0.02, (sh + top) / 2), (2 * hw, 0.2, top - sh))
    for sx in (-1, 1):
        x0, x1 = sorted((sx * (sw + 0.30), sx * (hw + 0.55)))
        drapes(b, "drape", x0, x1, back - 0.16, sh, top, 7, 0.05, art=(0, 2))
    # the big screen
    b.box("trim", (0, y + 0.14, (sb + st) / 2), (2 * sw + 0.46, 0.24, st - sb + 0.46), bevel=0.05, segments=3)
    b.box("stage", (0, y + 0.08, (sb + st) / 2), (2 * sw + 0.30, 0.22, st - sb + 0.30), bevel=0.02, segments=1)
    for sx in (-1, 1):
        x = sx * (sw + 0.095)
        b.tube("neon_pink", (x, y - 0.05, sb - 0.07), (x, y - 0.05, st + 0.07), 0.030, segments=12)
    for z in (sb - 0.095, st + 0.095):
        b.tube("neon_cyan", (-sw - 0.06, y - 0.05, z), (sw + 0.06, y - 0.05, z), 0.030, segments=12)
    # towers, and a bridge over the screen
    bridge = st + 0.72
    for sx in (-1, 1):
        x = sx * (sw + 0.52)
        lattice(b, (x, y - 0.12, sh), (x, y - 0.12, bridge + 0.17), 0.32, X)
        b.box("truss", (x, y - 0.12, sh + 0.02), (0.46, 0.46, 0.04), bevel=0.006, segments=1)
    lattice(b, (-sw - 0.68, y - 0.12, bridge), (sw + 0.68, y - 0.12, bridge), 0.32, UP)
    for sx in (-1, 1):
        for i in range(3):
            x = sx * (3.02 + 0.80 * i)
            mover(b, (x, y - 0.24, bridge - 0.16), (x * 1.6 - sx * 3.0, -2.0, 0.6 + i * 0.6), colour=(CYAN, PINK, WHITE)[i], size=1.5, beam=17.0,
                  spread=3.2, swing=1.0)
    # the name in lights
    face, arch = y - 0.36, lambda t: 0.84 + 0.30 * np.abs(t) ** 1.7                           # noqa: E731
    z = bridge + 0.10
    b.text("logo_rim", "SLAMQUAKE!", (0, face + 0.02, z), X, UP, 0.86, 0.05, width=5.05, grow=0.060, arch=arch)
    b.text("logo_side", "SLAMQUAKE!", (0, face - 0.03, z), X, UP, 0.86, 0.10, width=5.05, grow=0.012, arch=arch)
    b.text("logo", "SLAMQUAKE!", (0, face - 0.13, z), X, UP, 0.86, 0.06, width=5.05, bevel=0.035, arch=arch)
    for x in (-1.9, 0.0, 1.9):
        b.tube("fixture", (x, face, z - 0.1), (x, y - 0.12, bridge), 0.03, segments=8, ends=False)
    # level meters on both sides
    for sx in (-1, 1):
        x = sx * (sw + 1.36)
        b.box("trim", (x, y, (sh + st) / 2 + 0.05), (0.60, 0.20, st - sh + 0.1), bevel=0.03, segments=2)
        b.panel("led_meter", (x - 0.24, y - 0.104, sh + 0.14), X * 0.48, UP * (st - sh - 0.14), art=(0.0 if sx < 0 else 2.0, 0.0, 1.0 if sx < 0 else 3.0, 1.0))
    # the doorway
    pw, pt = 1.50, sb - 0.34
    for sx in (-1, 1):
        b.box("trim", (sx * (pw + 0.17), y - 0.10, (sh + pt) / 2 + 0.1), (0.32, 0.34, pt - sh + 0.2), bevel=0.035, segments=3)
        b.tube("neon_cyan", (sx * (pw + 0.03), y - 0.27, sh + 0.02), (sx * (pw + 0.03), y - 0.27, pt), 0.022, segments=10)
        b.tube("neon_pink", (sx * (pw + 0.30), y - 0.27, sh + 0.02), (sx * (pw + 0.30), y - 0.27, pt + 0.12), 0.016, segments=10)
    b.box("trim", (0, y - 0.10, pt + 0.10), (2 * pw + 0.66, 0.34, 0.20), bevel=0.035, segments=3)
    b.tube("neon_cyan", (-pw - 0.03, y - 0.27, pt), (pw + 0.03, y - 0.27, pt), 0.022, segments=10)
    b.panel("doorway", (-pw, y + 0.13, sh), X * 2 * pw, UP * (pt - sh))
    for x0, x1 in ((-pw, 0.03), (-0.03, pw)):
        drapes(b, "curtain", x0, x1, y + 0.02 + (0.03 if x0 < 0 else 0.0), sh + 0.02, pt, 7, 0.055)
    # loudspeakers, flown on both sides and curving down towards the seats
    for sx in (-1, 1):
        x = sx * (hw - 0.02)
        if outdoor:
            lattice(b, (x, y + 0.05, sh), (x, y + 0.05, st + 1.8), 0.34, X)
            b.box("truss", (x, y - 0.35, st + 1.72), (0.30, 1.1, 0.16), bevel=0.01, segments=1)
        else:
            for dx in (-0.3, 0.3):
                b.tube("rail", (x + dx, y - 0.55, st + 1.45), (x + dx, y - 0.55, st + 6.0), 0.012, segments=5, ends=False)
        b.box("truss", (x, y - 0.55, st + 1.43), (0.92, 0.40, 0.08), bevel=0.01, segments=1)
        tilt, p = 0.0, Vector((x, y - 0.55, st + 1.20))
        for i in range(8):
            tilt += math.radians(1.5 + 1.4 * i)
            rot = Matrix.Rotation(tilt, 4, "X")
            b.box("speaker", p, (0.90, 0.52, 0.315), basis=rot, bevel=0.022, segments=2)
            b.box("speaker_grille", p + rot @ Vector((0, -0.262, 0)), (0.82, 0.02, 0.245), basis=rot, bevel=0.008, segments=1)
            for e in (-1, 1):
                b.box("trim", p + rot @ Vector((e * 0.456, 0.0, 0)), (0.012, 0.30, 0.06), basis=rot, bevel=0.003, segments=1)
            p = p + rot @ Vector((0, 0.0, -0.330))
    # flash pots along the lip, and heads that shoot up from the floor
    for sx in (-1, 1):
        for k in range(3):
            at = (sx * (aisle / 2 + 0.7 + k * 1.3), front + 0.35, sh)
            b.turn("fixture", [(0, 0), (0.17, 0), (0.17, 0.025), (0.12, 0.03), (0.105, 0.11), (0.080, 0.11), (0.075, 0.05), (0, 0.05)], base=at, segments=16)
        for k in range(2):
            x = sx * (3.0 + 1.55 * k)
            mover(b, (x, back - 1.05 - 0.2 * k, sh), (x * (1.9 + 0.5 * k), front - 1.5, 14.0), up=True, colour=(PINK, CYAN)[k], size=1.1, beam=13.0,
                  spread=2.4, swing=0.7)
    ramp(b, a, s)
    cases(b, a, s)


def ramp(b, a, s, deck="ramp", side="stage"):
    """Steel plates down to the arena floor, with arrows of light set in them that point at the ring and a lit kerb on
    both sides; then a runner along the aisle."""
    front, sh, end = a["stage_front"], a["stage_height"], a["ramp_end"]
    aisle = s["aisle_width"]
    length = front - end
    slope = math.atan2(sh, length)
    b.prism(side, [(0, 0), (length, 0), (0, sh)], (-aisle / 2, front, 0), frame(-Y, UP, X), aisle)
    down = Vector((0, -math.cos(slope), -math.sin(slope)))
    normal = Vector((0, -math.sin(slope), math.cos(slope)))
    top, run = Vector((0, front, sh)), length / math.cos(slope)
    plane = frame(X, -down, normal)
    plates = 5
    for i in range(plates):
        c = top + down * (run * (i + 0.5) / plates) + normal * 0.004
        b.box(deck, c, (aisle - 0.02, run / plates - 0.012, 0.018), basis=plane, bevel=0.004, segments=1)
        for ex in (-1, 1):
            for ey in (-1, 1):
                b.box("trim", c + X * (ex * (aisle / 2 - 0.10)) + down * (ey * (run / plates / 2 - 0.07)) + normal * 0.010, (0.034, 0.034, 0.006), basis=plane,
                      bevel=0.002, segments=1)
    for sx in (-1, 1):
        edge = top + X * (sx * (aisle / 2 + 0.06))
        b.box(side, edge + down * (run / 2) + normal * 0.03, (0.12, run, 0.13), basis=plane, bevel=0.02, segments=2)
        b.tube("neon_cyan", edge + normal * 0.110 + down * 0.05, edge + normal * 0.110 + down * (run - 0.05), 0.022, segments=10)
        b.tube("led_pink", edge + X * (sx * 0.066) + normal * 0.02 + down * 0.05, edge + X * (sx * 0.066) + normal * 0.02 + down * (run - 0.05), 0.012, segments=8)
    for k in range(5):
        c = top + down * (0.42 + k * 0.68) + normal * 0.012
        for sx in (-1, 1):
            arm = [(0.0, -0.22), (sx * 0.80, 0.18), (sx * 0.80, 0.30), (0.0, -0.10)]
            b.prism("led_pink" if k % 2 else "led_cyan", arm[::sx], c, plane, 0.006)
    inner = s["canvas_half"] + s["floor_mat_width"]
    b.box("runner", (0, (end + inner) / 2, 0.010), (aisle, end - inner, 0.020), bevel=0.006, segments=1)
    for sx in (-1, 1):
        b.box("led_cyan", (sx * (aisle / 2 - 0.05), (end + inner) / 2, 0.022), (0.03, end - inner - 0.1, 0.006))


def cases(b, a, s):
    """Road cases left beside the ramp."""
    front, aisle = a["stage_front"], s["aisle_width"]
    for x, y, size, turn in ((-3.3, front - 0.62, (1.15, 0.62, 0.72), 0.06), (-4.75, front - 0.66, (0.72, 0.62, 0.95), -0.10), (3.5, front - 0.64, (1.15, 0.62, 0.72), -0.05),
                             (4.95, front - 0.70, (0.92, 0.62, 0.60), 0.13)):
        w, d, h = size
        with b.moved(Matrix.Translation((x, y, 0)) @ Matrix.Rotation(turn, 4, "Z")):
            b.box("case", (0, 0, 0.12 + h / 2), size, bevel=0.012, segments=1)
            for ex in (-1, 1):
                for ey in (-1, 1):
                    b.box("trim", (ex * w / 2, ey * d / 2, 0.12 + h / 2), (0.034, 0.034, h + 0.012), bevel=0.008, segments=1)
                    b.cylinder("fixture", (ex * (w / 2 - 0.12), ey * (d / 2 - 0.12), 0.0), 0.11, 0.045, segments=10)
                for ez in (-1, 1):
                    b.box("trim", (0, ex * d / 2, 0.12 + h / 2 + ez * h / 2), (w, 0.034, 0.034), bevel=0.008, segments=1)
                    b.box("trim", (ex * w / 2, 0, 0.12 + h / 2 + ez * h / 2), (0.034, d, 0.034), bevel=0.008, segments=1)
            b.box("trim", (0, 0, 0.12 + h * 0.66), (w + 0.010, d + 0.010, 0.030), bevel=0.004, segments=1)
            u, v = spot("steps", np.array([0, 1]), np.array([0, 1])).T
            wide = min(0.72, w - 0.18)
            b.panel("case_print", (-wide / 2, -d / 2 - 0.004, 0.12 + h * 0.33 - wide * 0.16), X * wide, UP * wide * 0.32, art=(u[0], v[0], u[1], v[1]))


def screen(a):
    """The big screen's surface, its own object so that Godot can put a live picture on it."""
    sw, sb, st = a["screen_half_width"], a["screen_bottom"], a["screen_top"]
    b = Builder("titantron_screen")
    b.box("screen", (0, a["stage_back"] - 0.3 - 0.03, (sb + st) / 2), (2 * sw, 0.02, st - sb))
    return b.finish()


# ------------------------------------------------------------------ over the ring

def rig(b, a, beams=True):
    """The lights over the ring: a square of box truss on corner blocks, hung from the roof. What hangs here goes into an
    object of its own, "overhead", which the game hides while the camera looks down from above it."""
    th, half, w = a["truss_height"], a["truss_half"], 0.38
    for e in (-1, 1):
        lattice(b, (e * half, -half + w / 2, th), (e * half, half - w / 2, th), w, UP)
        lattice(b, (-half + w / 2, e * half, th), (half - w / 2, e * half, th), w, UP)
        for f in (-1, 1):
            c = Vector((e * half, f * half, th))
            b.box("truss", c, (w + 0.06, w + 0.06, w + 0.06), bevel=0.02, segments=2)
            b.box("fixture", c + UP * 0.5, (0.22, 0.28, 0.36), bevel=0.04, segments=2)
            b.tube("rail", c + UP * (w / 2), c + UP * 12, 0.012, segments=5, ends=False)
    for i in range(6):
        p = -half + 0.9 + i * (2 * half - 1.8) / 5
        for e in (-1, 1):
            for k, (x, y) in enumerate(((e * half, p), (p, e * half))):
                mover(b, (x, y, th - w / 2), (x * 0.25, y * 0.25, 1.2), colour=(WHITE, WHITE, PINK if (i + k) % 2 else CYAN)[i % 3], size=1.1,
                      beam=7.0 if beams else 0.0, spread=6.0, swing=0.0, power=0.8)


# ------------------------------------------------------------------ ringside

def chair(b, at, turn):
    """A steel folding chair facing +x before it is turned."""
    with b.moved(Matrix.Translation(at) @ Matrix.Rotation(turn, 4, "Z")):
        for e in (-1, 1):
            b.pipe("folding_chair", [(0.22, e * 0.20, 0.01), (-0.11, e * 0.20, 0.47), (-0.21, e * 0.20, 0.86)], 0.012, segments=8)
            b.tube("folding_chair", (-0.22, e * 0.175, 0.01), (0.14, e * 0.175, 0.43), 0.012, segments=8)
        b.box("desk", (0.03, 0, 0.455), (0.38, 0.38, 0.045), bevel=0.018, segments=2)
        b.box("desk", (-0.175, 0, 0.74), (0.036, 0.37, 0.22), basis=Matrix.Rotation(-0.24, 4, "Y"), bevel=0.014, segments=2)


def ringside(b, s, a):
    """Outside the barricade: the commentary desk on one side and the timekeeper's table, with the bell, on the other.
    Returns where the monitors stand, for the screens."""
    x = (s["barricade_half"] + a["stands_inner"]) / 2 + 0.1
    screens = []
    with b.moved(Matrix.Translation((-x, 1.4, 0))):
        b.box("desk", (0, 0, 0.37), (0.75, 2.60, 0.74), bevel=0.02, segments=2)
        b.box("desk_top", (0, 0, 0.765), (0.86, 2.74, 0.045), bevel=0.014, segments=3)
        for z in (0.03, 0.725):
            b.box("trim", (0.385, 0, z), (0.02, 2.62, 0.035), bevel=0.006, segments=1)
        u, v = spot("desk", np.array([0, 1]), np.array([0, 1])).T
        b.panel("desk_print", (0.380, -1.27, 0.075), Y * 2.54, UP * 0.60, art=(u[0], v[0], u[1], v[1]))
        b.tube("neon_pink", (0.40, -1.29, 0.70), (0.40, 1.29, 0.70), 0.010, segments=8)
        for dy in (-0.80, 0.0, 0.80):
            with b.moved(Matrix.Translation((0.14, dy, 0.79))):
                b.box("fixture", (0, 0, 0.012), (0.20, 0.30, 0.022), bevel=0.008, segments=1)
                b.box("fixture", (0.03, 0, 0.09), (0.03, 0.07, 0.16), bevel=0.008, segments=1)
                tilt = Matrix.Rotation(math.radians(-14), 4, "Y")
                b.box("fixture", (0.02, 0, 0.225), (0.045, 0.50, 0.32), basis=tilt, bevel=0.012, segments=2)
                screens.append(b.frame @ Matrix.Translation((0.02, 0, 0.225)) @ tilt @ Matrix.Translation((-0.0245, 0, 0)))
        for dy in (-0.42, 0.36):
            b.box("paper", (-0.18, dy, 0.791), (0.21, 0.30, 0.004), rot_z=dy)
            # a headset
            b.pipe("fixture", [(-0.06, dy - 0.24, 0.80), (-0.06, dy - 0.24, 0.93), (-0.06, dy - 0.08, 0.93), (-0.06, dy - 0.08, 0.80)], 0.010, segments=8, bend=0.06)
            for e in (-0.24, -0.08):
                b.tube("fixture", (-0.06, dy + e - 0.018, 0.822), (-0.06, dy + e + 0.018, 0.822), 0.034, segments=12)
            b.cylinder("paper", (-0.27, dy + 0.27, 0.788), 0.095, 0.036, segments=14, radius2=0.042)
        for dy in (-0.75, 0.0, 0.75):
            chair(b, (-0.72, dy, 0), 0.0)
    with b.moved(Matrix.Translation((x, -1.6, 0))):
        b.box("desk", (0, 0, 0.36), (0.60, 1.30, 0.72), bevel=0.02, segments=2)
        b.box("desk_top", (0, 0, 0.74), (0.70, 1.42, 0.04), bevel=0.012, segments=3)
        b.box("trim", (-0.31, 0, 0.03), (0.02, 1.32, 0.035), bevel=0.006, segments=1)
        u, v = spot("steps", np.array([0, 1]), np.array([0, 1])).T
        b.panel("desk_print", (-0.305, 0.52, 0.22), -Y * 1.04, UP * 0.33, art=(u[0], v[0], u[1], v[1]))
        # the bell on its block, and the hammer
        b.box("table_wood", (0, 0.25, 0.79), (0.34, 0.34, 0.06), bevel=0.012, segments=2)
        b.turn("brass", [(0.118, 0.0), (0.128, 0.004), (0.126, 0.018), (0.108, 0.034), (0.092, 0.058), (0.062, 0.078), (0.026, 0.088), (0, 0.090)], base=(0, 0.25, 0.835),
               segments=28)
        b.cylinder("trim", (0, 0.25, 0.82), 0.12, 0.012, segments=10)
        b.ball("trim", (0, 0.25, 0.945), 0.018, 10)
        b.tube("table_wood", (0.03, -0.10, 0.778), (0.0, -0.40, 0.778), 0.014, segments=10)
        b.tube("trim", (-0.045, -0.43, 0.784), (0.045, -0.43, 0.784), 0.026, segments=12)
        b.box("paper", (0.16, -0.05, 0.763), (0.21, 0.30, 0.004), rot_z=0.2)
        chair(b, (0.72, 0, 0), math.pi)
        chair(b, (0.72, 0.62, 0), math.pi + 0.2)
    for sx, sy in ((-1, -1), (1, 1)):
        camera(b, (sx * 7.15, sy * 7.3 if sy < 0 else 5.2, 0), (0, 0, 1.6))
    return screens


def camera(b, at, aim):
    """A studio camera on its pedestal."""
    at, d = Vector(at), Vector(aim) - Vector(at)
    turn = math.atan2(d.y, d.x)
    with b.moved(Matrix.Translation(at) @ Matrix.Rotation(turn, 4, "Z")):
        for k in range(3):
            a = k * math.tau / 3
            foot = Vector((math.cos(a) * 0.42, math.sin(a) * 0.42, 0.07))
            b.tube("fixture", (0, 0, 0.16), foot, 0.030, segments=8)
            b.cylinder("fixture", foot - UP * 0.07, 0.08, 0.055, segments=12)
        b.cylinder("fixture", (0, 0, 0.12), 0.62, 0.085, segments=16, rim=0.02)
        b.cylinder("trim", (0, 0, 0.74), 0.44, 0.050, segments=14)
        b.box("fixture", (0, 0, 1.22), (0.28, 0.20, 0.10), bevel=0.02, segments=2)
        b.box("fixture", (-0.06, 0, 1.44), (0.62, 0.26, 0.32), bevel=0.035, segments=2)
        b.tube("fixture", (0.25, 0, 1.44), (0.62, 0, 1.44), 0.105, segments=16, rim=0.01)
        b.tube("fixture", (0.62, 0, 1.44), (0.76, 0, 1.44), 0.105, segments=16, radius2=0.135)
        b.turn("doorway", [(0.128, 0.0), (0.06, 0.012), (0, 0.016)], base=(0.752, 0, 1.44), axis=(1, 0, 0), segments=16)
        b.box("fixture", (-0.16, 0, 1.72), (0.30, 0.20, 0.18), bevel=0.03, segments=2)
        b.box("led_pink", (0.22, 0, 1.63), (0.05, 0.07, 0.035), bevel=0.012, segments=1)
        for e in (-1, 1):
            b.pipe("trim", [(-0.05, e * 0.12, 1.26), (-0.30, e * 0.20, 1.22), (-0.72, e * 0.24, 1.10)], 0.013, segments=8)
            b.tube("fixture", (-0.66, e * 0.233, 1.118), (-0.80, e * 0.247, 1.076), 0.020, segments=8)


def monitors(places):
    """The pictures on the commentators' monitors: one object, each showing a whole screen."""
    b = Builder("monitors")
    for m in places:
        with b.moved(m):
            b.panel("screen", (0, 0.225, -0.133), -Y * 0.45, UP * 0.266, art=(0, 0, 1, 1))
    return b.finish()


def floor(b, a, mat, art=None):
    """What the hall's floor is covered with, from the ring to the stands and the stage."""
    r = a["stands_inner"] + 0.05
    b.panel(mat, (-r, -r, 0.004), X * 2 * r, Y * 2 * r, nu=8, nv=8, art=art)
    b.panel(mat, (-a["stage_half_width"] - 0.5, r, 0.004), X * (2 * a["stage_half_width"] + 1.0), Y * (a["stage_back"] + 1.2 - r), nu=4, nv=2,
            art=None if art is None else (0.5 - 0.5 * (a["stage_half_width"] + 0.5) / r, 1.0, 0.5 + 0.5 * (a["stage_half_width"] + 0.5) / r, 1.4))


def build_arena():
    """The television arena: the objects, and its lamps."""
    s = load_spec()
    a = s["arena"]
    b, over, ground = Builder("arena"), Builder("overhead"), Builder("floor")
    top = a["rows"] * a["row_rise"]
    floor(ground, a, "floor_gloss")
    tiers(b, a)
    concourse(b, a)
    hall(b, a, top + 10.5)
    stage(b, a, s)
    rig(over, a)
    lamp_bars(b, a, top + 5.6)
    far = a["stands_inner"] + a["rows"] * a["row_depth"]
    names = ("banner_pink", "banner_blue", "banner_gold")
    places = [(names[(i + (sx > 0)) % 3], (sx * (far - 5.6), -9.0 + i * 6.0, top + 6.6), (-sx, 0, 0), 2.0, 3.2) for sx in (-1, 1) for i in range(4)]
    places += [(names[(i + (sx > 0)) % 3], (sx * (8.0 + 3.1 * i), far - 5.0, top + 6.4), (0, -1, 0), 2.0, 3.2) for sx in (-1, 1) for i in range(3)]
    banners(b, places)
    pictures = monitors(ringside(ground, s, a))
    return [b.finish(), over.finish(), ground.finish(), screen(a), pictures], b.lamps + over.lamps
