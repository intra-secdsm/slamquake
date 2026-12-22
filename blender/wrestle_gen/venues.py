"""The other tour stops: a school gym, a foundry, a beach at dusk and the championship gala. They share the
stands, the ramp, the screen and everything at ringside with the television arena (arena.py)."""
import math

import numpy as np
from mathutils import Matrix, Vector

from . import arena
from .arena import CYAN, PINK, UP, WHITE, X, Y, drapes, facing, frame, lamp, lattice, shaded, turned_to
from .artwork import spot
from .solids import Builder, MATS, star, load_spec

MATS.update({
    # gym
    "gym_block": dict(color=(0.66, 0.62, 0.50), rough=0.62),
    "gym_wood": dict(color=(0.47, 0.26, 0.105), rough=0.34),
    "court": dict(color=(0.60, 0.36, 0.155), rough=0.20),
    "court_line": dict(color=(0.86, 0.86, 0.82), rough=0.30),
    "varsity": dict(color=(0.014, 0.050, 0.235), rough=0.45),
    "paint": dict(color=(0.80, 0.15, 0.02), rough=0.45),
    "backboard": dict(color=(0.84, 0.85, 0.87), rough=0.22),
    "net": dict(color=(0.86, 0.86, 0.82), rough=0.9),
    "valance": dict(color=(0.018, 0.055, 0.29), rough=0.8),
    "roof_deck": dict(color=(0.30, 0.29, 0.27), rough=0.8),
    "joist": dict(color=(0.46, 0.44, 0.39), rough=0.55),
    "duct": dict(color=(0.52, 0.53, 0.55), rough=0.42, metal=0.9),
    "glass_block": dict(color=(0.05, 0.07, 0.10), rough=0.15, emit=(0.30, 0.42, 0.75), emit_strength=0.45),
    "sign_lit": dict(color=(1.0, 1.0, 1.0), rough=0.35),
    "sign": dict(color=(1.0, 1.0, 1.0), rough=0.6),
    # foundry
    "brick": dict(color=(0.300, 0.105, 0.065), rough=0.85),
    "concrete": dict(color=(0.23, 0.22, 0.215), rough=0.85),
    "oxide": dict(color=(0.30, 0.115, 0.050), rough=0.55, metal=0.35),
    "pipe_green": dict(color=(0.055, 0.17, 0.12), rough=0.45),
    "pane": dict(color=(0.03, 0.025, 0.02), rough=0.2, emit=(1.0, 0.36, 0.09), emit_strength=0.75),
    "furnace": dict(color=(1.0, 0.3, 0.05), rough=0.6, emit=(1.0, 0.27, 0.035), emit_strength=2.6),
    "hazard": dict(color=(0.84, 0.54, 0.03), rough=0.5),
    "hazard_black": dict(color=(0.020, 0.019, 0.018), rough=0.5),
    "drum": dict(color=(0.030, 0.095, 0.22), rough=0.4),
    "floor_wet": dict(color=(0.115, 0.105, 0.100), rough=0.42),
    "fan_blade": dict(color=(0.060, 0.055, 0.052), rough=0.5, metal=0.5),
    # beach
    "sand": dict(color=(0.62, 0.43, 0.26), rough=0.95),
    "boardwalk": dict(color=(0.42, 0.29, 0.19), rough=0.7),
    "beach_wood": dict(color=(0.60, 0.50, 0.38), rough=0.7),
    "beach_blue": dict(color=(0.03, 0.36, 0.48), rough=0.55),
    "bark": dict(color=(0.235, 0.150, 0.095), rough=0.85),
    "leaf": dict(color=(0.050, 0.185, 0.050), rough=0.5),
    "leaf_tip": dict(color=(0.135, 0.260, 0.055), rough=0.5),
    "bamboo": dict(color=(0.50, 0.34, 0.14), rough=0.5),
    "flame": dict(color=(1.0, 0.45, 0.08), rough=0.6, emit=(1.0, 0.22, 0.02), emit_strength=1.6),
    "bulb": dict(color=(1.0, 0.85, 0.6), rough=0.2, emit=(1.0, 0.72, 0.36), emit_strength=4.0),
    "water": dict(color=(0.010, 0.085, 0.120), rough=0.10),
    "canopy": dict(color=(0.86, 0.10, 0.12), rough=0.75),
    "canopy_pale": dict(color=(0.86, 0.82, 0.74), rough=0.75),
    # gala
    "gilt": dict(color=(1.0, 0.64, 0.20), rough=0.20, metal=1.0),
    "velvet": dict(color=(0.42, 0.010, 0.050), rough=0.75),
    "carpet": dict(color=(0.36, 0.006, 0.030), rough=0.9),
    "crystal": dict(color=(0.90, 0.92, 1.0), rough=0.05, emit=(1.0, 0.82, 0.55), emit_strength=0.8),
})


def sign(b, name, corner, right, up, mat="sign"):
    """A printed sheet: `corner` is its lower left."""
    u, v = spot(name, np.array([0, 1]), np.array([0, 1])).T
    b.panel(mat, corner, right, up, art=(u[0], v[0], u[1], v[1]))


def board(b, name, middle, wide, tall, frame_mat="trim", mat="sign", deep=0.06):
    """A framed sign that faces +y in the current frame."""
    x, y, z = middle
    b.box(frame_mat, (x, y - deep / 2, z), (wide + 0.08, deep, tall + 0.08), bevel=0.012, segments=2)
    sign(b, name, (x + wide / 2, y + 0.004, z - tall / 2), -X * wide, UP * tall, mat)


def behind_camera(b, over, side):
    """What to build a wall with. The match camera backs out through the one behind it, and the game hides "overhead"
    before it does."""
    return over if side == 0 else b


# ------------------------------------------------------------------ the gym

def _arc(b, mat, middle, radius, start, end, wide, z, steps=32):
    a = np.linspace(start, end, steps + 1)
    s = np.array([radius - wide / 2, radius + wide / 2])
    p = np.stack(np.broadcast_arrays(middle[0] + s[:, None] * np.cos(a), middle[1] + s[:, None] * np.sin(a), z), -1)
    b.sheet(mat, p)


def _school_stage(b, a, s):
    front, back, h, hw = a["stage_front"], a["stage_back"], a["stage_height"], a["stage_half_width"]
    sw, sb, st = a["screen_half_width"], a["screen_bottom"], a["screen_top"]
    b.box("varsity", (0, (front + back) / 2, h / 2 - 0.03), (2 * hw, back - front, h - 0.06), bevel=0.01, segments=1)
    b.box("gym_wood", (0, (front + back) / 2 - 0.02, h - 0.03), (2 * hw + 0.10, back - front + 0.10, 0.06), bevel=0.012, segments=2)
    for sx in (-1, 1):
        x = sx * 3.68
        sign(b, "welcome", (x - 2.2, front - 0.02, 0.20), X * 4.4, UP * 0.69)
        for e in (-2.12, 2.12):
            for z in (0.22, 0.86):
                b.box("court_line", (x + e, front - 0.022, z), (0.14, 0.004, 0.05), basis=Matrix.Rotation(0.6 * sx * e, 4, "Y"))
    # a wooden arch with curtains gathered at both sides and a valance on top
    top = st + 1.0
    for sx in (-1, 1):
        b.box("gym_wood", (sx * (hw + 0.12), back - 0.6, (h + top) / 2), (0.50, 0.55, top - h), bevel=0.03, segments=2)
        x0, x1 = sorted((sx * (sw + 0.25), sx * (hw - 0.05)))
        drapes(b, "valance", x0, x1, back - 0.35, h, top - 0.2, 8, 0.10)
    b.box("gym_wood", (0, back - 0.6, top + 0.12), (2 * hw + 0.9, 0.65, 0.42), bevel=0.04, segments=2)
    b.box("paint", (0, back - 0.93, top + 0.12), (2 * hw + 0.5, 0.02, 0.10), bevel=0.004, segments=1)
    drapes(b, "valance", -hw, hw, back - 0.72, top - 0.85, top - 0.05, 34, 0.07)
    b.panel("doorway", (-hw, back - 0.05, h), X * 2 * hw, UP * (top - h))
    # the screen stands in a plain frame, on trestles that hide behind a cloth
    y = back - 0.3
    b.box("fixture", (0, y + 0.12, (sb + st) / 2), (2 * sw + 0.24, 0.2, st - sb + 0.24), bevel=0.03, segments=2)
    drapes(b, "valance", -sw, sw, y + 0.05, h, sb - 0.1, 26, 0.05)
    for sx in (-1, 1):
        b.tube("fixture", (sx * (sw - 0.2), y + 0.05, h), (sx * (sw - 0.2), y + 0.05, sb), 0.035, segments=8)
    for i in range(6):
        x = (i - 2.5) * 1.9
        arena.par(b, (x, back - 1.15, top + 0.02), (x * 0.6, front - 3.0, 1.0), colour=(PINK, CYAN)[i % 2], size=0.9, power=0.8)
    b.tube("fixture", (-hw, back - 1.15, top + 0.04), (hw, back - 1.15, top + 0.04), 0.025, segments=8)
    arena.ramp(b, a, s, deck="gym_wood", side="varsity")


def _highbay(b, at):
    at = Vector(at)
    b.tube("fixture", at + UP * 0.42, at + UP * 1.6, 0.012, segments=5, ends=False)
    b.turn("joist", [(0.07, 0.42), (0.09, 0.30), (0.13, 0.26), (0.30, 0.10), (0.38, 0.0), (0.385, -0.02), (0.36, -0.02), (0.27, 0.09), (0.10, 0.22)][::-1], base=at, segments=20)
    b.turn("lens", [(0.0, 0.02), (0.20, 0.03), (0.33, 0.035)], base=at, segments=16)
    b.ball("lens", at + UP * 0.05, 0.12, 10)
    lamp(b, at, at - UP, colour=WHITE, size=1.6, power=0.75)


def _hoop(b):
    """A backboard on its struts, facing the ring from behind the seats."""
    p = Vector((0, -11.9, 5.0))
    for e in (-0.55, 0.55):
        b.tube("fixture", p + X * e - Y * 0.05, p + X * e + UP * 5.6 - Y * 2.4, 0.045, segments=8)
        b.tube("fixture", p + X * e - UP * 0.4 - Y * 0.05, p + X * e * 1.6 + UP * 2.2 - Y * 4.0, 0.030, segments=8)
    b.box("backboard", p, (1.83, 0.05, 1.22), bevel=0.016, segments=2)
    for z, w, h, mat in ((0.0, 1.83, 1.22, "paint"), (-0.16, 0.61, 0.46, "paint")):
        for e in (-1, 1):
            b.box(mat, p + Vector((e * (w / 2 - 0.028), 0.027, z)), (0.050, 0.004, h - 0.01))
            b.box(mat, p + Vector((0, 0.027, z + e * (h / 2 - 0.028))), (w - 0.01, 0.004, 0.050))
    b.box("varsity", p - UP * 0.63, (1.86, 0.09, 0.07), bevel=0.03, segments=2)
    rim = p + Vector((0, 0.15 + 0.2285, -0.42))
    b.box("paint", p + Vector((0, 0.09, -0.44)), (0.20, 0.16, 0.12), bevel=0.02, segments=1)
    ring = lambda r, z: [rim + Vector((r * math.cos(t), r * math.sin(t), z)) for t in np.arange(24) * math.tau / 24]             # noqa: E731
    b.sweep("paint", ring(0.2285, 0), 0.010, 8, close=True)
    for i in range(12):
        for way in (-1, 1):
            pts = []
            for k in range(5):
                t, r = i * math.tau / 12 + way * k * 0.13, (0.225, 0.185, 0.150, 0.128, 0.120)[k]
                pts.append(rim + Vector((r * math.cos(t), r * math.sin(t), -0.10 * k - 0.004)))
            b.sweep("net", pts, 0.0045, 4)


def _gym(b, over, ground, a):
    far = 16.0
    ground.panel("court", (-far, -far, 0.003), X * 2 * far, Y * 2 * far, nu=8, nv=8)
    z = 0.006
    for e in (-1, 1):
        ground.box("court_line", (0, e * 8.0, z), (16.05, 0.05, 0.002))
        ground.box("court_line", (e * 8.0, 0, z), (0.05, 16.05, 0.002))
        for f in (-1, 1):
            ground.box("varsity", (e * 6.6, f * 2.45, z), (2.8, 0.05, 0.002))
        _arc(ground, "court_line", (e * 7.6, 0), 6.7, (math.pi if e > 0 else 0) - 1.35, (math.pi if e > 0 else 0) + 1.35, 0.05, z + 0.001)
        ground.box("varsity", (0, e * 8.25, z - 0.001), (16.6, 0.42, 0.002))
        ground.box("varsity", (e * 8.25, 0, z - 0.001), (0.42, 16.6, 0.002))
    names = ("gym_a", "gym_c", "gym_b")
    for side in range(4):
        wall = behind_camera(b, over, side)
        with wall.moved(turned_to(side)):
            facing(wall, "gym_block", -far, far, -far, 0, 12, nv=4, open_=shaded(0.55, 1.0))
            facing(wall, "gym_wood", -far, far, -far + 0.04, 0.15, 2.25)
            wall.box("varsity", (0, -far + 0.03, 0.075), (2 * far, 0.05, 0.15))
            wall.box("gym_wood", (0, -far + 0.05, 2.43), (2 * far, 0.09, 0.07), bevel=0.015, segments=1)
            for h, tall, mat in ((3.05, 0.95, "varsity"), (3.66, 0.12, "paint"), (2.72, 0.05, "paint")):
                facing(wall, mat, -far, far, -far + (0.024 if mat == "paint" else 0.012), h - tall / 2, tall)
            # windows of glass blocks high up
            for x in (-12.6, -8.4, -4.2, 0.0, 4.2, 8.4, 12.6):
                for i in range(7):
                    for k in range(4):
                        wall.box("glass_block", (x + (i - 3) * 0.44, -far + 0.01, 9.45 + k * 0.44), (0.41, 0.06, 0.41), bevel=0.03, segments=1)
                wall.box("gym_block", (x, -far + 0.06, 9.12), (3.5, 0.20, 0.12), bevel=0.02, segments=1)
            hung = (-13.4, -11.2, -9.0, 8.75, 11.2, 13.65) if side == 2 else (-12.5, -9.5, -6.5, 6.5, 9.5, 12.5)
            arena.banners(wall, [(names[(i + side) % 3], (x, -far + 0.10, 8.70), (0, 1, 0), 1.5, 2.4) for i, x in enumerate(hung) if not (side == 2 and x == 11.2)])
            if side == 2:
                board(wall, "scoreboard", (11.2, -far + 0.14, 7.5), 3.2, 1.44, mat="sign_lit", deep=0.14)
            if side % 2:
                _hoop(wall)
                for x in (-3.4, 3.4):                 # climbing bars
                    for e in (-0.45, 0.45):
                        wall.box("gym_wood", (x + e, -far + 0.16, 1.9), (0.05, 0.16, 3.6), bevel=0.01, segments=1)
                    for k in range(14):
                        wall.tube("gym_wood", (x - 0.45, -far + 0.20, 0.35 + 0.245 * k), (x + 0.45, -far + 0.20, 0.35 + 0.245 * k), 0.019, segments=8)
            for x in ((-6.6, 6.6) if side != 2 else ()):
                for e in (-0.47, 0.47):
                    wall.box("varsity", (x + e, -far + 0.09, 1.08), (0.92, 0.06, 2.14), bevel=0.01, segments=1)
                    wall.tube("trim", (x + e - 0.34, -far + 0.17, 1.03), (x + e + 0.34, -far + 0.17, 1.03), 0.020, segments=8)
                wall.box("fixture", (x, -far + 0.12, 2.62), (0.62, 0.10, 0.28), bevel=0.012, segments=1)
                sign(wall, "exit", (x + 0.29, -far + 0.174, 2.495), -X * 0.58, UP * 0.25, "exit_sign")
    b.panel("roof_deck", (-far, far, 12), X * 2 * far, -Y * 2 * far)
    for x in range(-12, 13, 4):
        lattice(over, (x, -far, 11.35), (x, far, 11.35), 0.72, X, "joist", 0.040, 0.018, bay=1.3)
    for x in (-10, -5, 0, 5, 10):
        for y in (-10, -3.4, 3.4, 10):
            _highbay(over, (x, y, 9.3))
    for sx in (-1, 1):
        x = sx * 13.6
        b.tube("duct", (x, -far, 10.2), (x, far, 10.2), 0.42, segments=20)
        for i in range(13):
            y = -14.5 + 2.4 * i
            b.tube("duct", (x, y - 0.03, 10.2), (x, y + 0.03, 10.2), 0.435, segments=20)
        for y in (-9, -3, 3, 9):
            b.box("duct", (x - sx * 0.40, y, 10.05), (0.12, 0.7, 0.30), bevel=0.02, segments=1)


# ------------------------------------------------------------------ the foundry

def _hazard(b, x0, x1, y, z, tall):
    """A black and yellow edge on something that faces +y."""
    b.panel("hazard_black", (x1, y, z), -X * (x1 - x0), UP * tall)
    n = int((x1 - x0) / (2.2 * tall))
    step = (x1 - x0) / n
    for i in range(n):
        x = x1 - i * step
        lean = tall * 0.8
        b.polygon("hazard", [(x - 0.1 * step, y + 0.003, z), (x - 0.6 * step, y + 0.003, z), (x - min(0.6 * step + lean, step), y + 0.003, z + tall),
                             (x - min(0.1 * step + lean, 0.5 * step), y + 0.003, z + tall)])


def _drum(b, at, mat="drum", lid=True):
    ribs = [(0, 0), (0.285, 0), (0.292, 0.02), (0.284, 0.04), (0.284, 0.28), (0.294, 0.295), (0.284, 0.31), (0.284, 0.56), (0.294, 0.575), (0.284, 0.59),
            (0.284, 0.84), (0.294, 0.86), (0.284, 0.88)]
    b.turn(mat, ribs + ([(0.270, 0.872), (0, 0.868)] if lid else [(0.268, 0.88), (0.262, 0.60)]), base=at, segments=24)


def _burner(b, at):
    """A drum with a fire in it."""
    at = Vector(at)
    _drum(b, at, "oxide", lid=False)
    b.cylinder("furnace", at + UP * 0.62, 0.02, 0.262, segments=16)
    for k in range(7):
        a, r = k * 2.4, 0.05 + 0.024 * k
        tall = 0.80 - 0.055 * k
        b.turn("flame", [(0.0, 0.0), (0.075, 0.08), (0.092, 0.20), (0.060, 0.42 * tall / 0.8 + 0.06), (0.0, tall)], base=at + Vector((r * math.cos(a), r * math.sin(a), 0.62)), segments=8)
    lamp(b, at + UP * 0.95, at + UP * 5, colour=3, size=1.6, power=1.0)


def _fan_housing(b, x, z, r):
    """An extractor in the wall with the furnace glowing behind it. Its blades are an object of their own."""
    b.turn("fixture", [(r + 0.30, 0.0), (r + 0.34, 0.06), (r + 0.34, 0.30), (r + 0.24, 0.42), (r + 0.06, 0.42), (r, 0.36), (r, 0.0)],
           base=(x, -15.96, z), axis=(0, 1, 0), segments=36)
    t = np.linspace(0, math.tau, 37)
    p = np.stack([np.stack([x - k * r * np.cos(t), np.full_like(t, -15.90), z + k * r * np.sin(t)], -1) for k in (0.02, 1.0)])
    b.sheet("furnace", p)
    for k in range(3):
        a = k * math.tau / 3 + math.pi / 2
        b.tube("fixture", (x, -15.62, z), (x + (r + 0.1) * math.cos(a), -15.62, z + (r + 0.1) * math.sin(a)), 0.035, segments=8)
    b.tube("fixture", (x, -15.90, z), (x, -15.50, z), 0.20, segments=16, rim=0.02)
    lamp(b, (x, -15.4, z), (x * 0.2, 0, 1.0), colour=PINK, size=2.2, beam=13.0, spread=8.0, power=0.8)


def _blades(name, x, z, r):
    b = Builder(name)
    for k in range(5):
        a0 = k * math.tau / 5
        s, t = np.meshgrid(np.linspace(0, 1, 9), np.linspace(0, 1, 5), indexing="ij")
        radius, spread = 0.18 + (r - 0.26) * s, (0.30 + 0.34 * np.sin(s * 2.6)) * (t - 0.5)
        a = a0 + spread * 1.5
        tilt = (t - 0.5) * 0.34 * (1.1 - 0.5 * s)
        for flip in (1, -1):
            p = np.stack([radius * np.cos(a), radius * np.sin(a), tilt + 0.006 * flip], -1)
            b.sheet("fan_blade", p if flip > 0 else p[:, ::-1])
    b.cylinder("fan_blade", (0, 0, -0.12), 0.24, 0.22, segments=20, rim=0.03)
    ob = b.finish()
    # it turns about its own local z, which points at the ring
    ob.matrix_world = turned_to(2) @ Matrix.Translation((x, -15.78, z)) @ frame(-X, UP, Y)
    return ob


def _foundry(b, over, ground, a):
    far = 16.0
    arena.floor(ground, a, "floor_wet")
    for side in range(4):
        wall = behind_camera(b, over, side)
        with wall.moved(turned_to(side)):
            facing(wall, "brick", -far, far, -far, 0, 12, nv=4, open_=shaded(0.4, 1.0))
            wall.box("concrete", (0, -far + 0.06, 0.6), (2 * far, 0.16, 1.2), bevel=0.02, segments=1)
            wall.box("concrete", (0, -far + 0.05, 6.15), (2 * far, 0.22, 0.30), bevel=0.02, segments=1)
            for x in range(-14, 15, 4):
                # rolled steel columns
                for dy in (0.0, 0.34):
                    wall.box("oxide", (x, -far + 0.22 + dy, 6), (0.40, 0.035, 12), bevel=0.006, segments=1)
                wall.box("oxide", (x, -far + 0.39, 6), (0.03, 0.32, 12))
                if side == 2 and abs(x) < 7:
                    continue
                wall.tube("neon_pink", (x, -far + 0.62, 6.6), (x, -far + 0.62, 9.6), 0.028, segments=10)
                for z in (6.5, 9.7):
                    wall.box("fixture", (x, -far + 0.60, z), (0.10, 0.10, 0.16), bevel=0.02, segments=1)
            # factory windows, some panes lit from the yard outside
            for x in range(-12, 13, 4):
                if side == 2 and abs(x) in (8, 12, 4, 0):
                    continue
                for i in range(6):
                    for k in range(5):
                        facing(wall, "pane", x + 1.40 - (i + 1) * 0.46, x + 1.36 - i * 0.46, -far + 0.03, 6.85 + k * 0.56, 0.52)
                for i in range(7):
                    wall.box("fixture", (x - 1.38 + i * 0.46, -far + 0.045, 8.24), (0.035, 0.05, 2.86))
                for k in range(6):
                    wall.box("fixture", (x, -far + 0.045, 6.83 + k * 0.56), (2.80, 0.05, 0.035))
            # pipes along the wall, with their flanges
            for z, r, mat in ((3.9, 0.20, "pipe_green"), (4.45, 0.13, "oxide"), (4.85, 0.075, "trim"), (10.4, 0.26, "duct")):
                wall.tube(mat, (-far, -far + 0.95, z), (far, -far + 0.95, z), r, segments=16)
                for x in np.arange(-15, 16, 3.0):
                    wall.tube(mat, (x - 0.05, -far + 0.95, z), (x + 0.05, -far + 0.95, z), r + 0.045, segments=16, rim=0.008)
        with b.moved(turned_to(side)):
            # lamps on cords over the stands, but none between the match camera and the ring
            for x in (-9.0, -4.5, 0.0, 4.5, 9.0):
                if side in (0, 2) and abs(x) < 6:
                    continue
                p = Vector((x, -10.4, 7.4))
                b.tube("fixture", p + UP * 0.30, p + UP * 5, 0.014, segments=5, ends=False)
                b.turn("pipe_green", [(0.33, -0.10), (0.10, 0.03), (0.0, 0.05)], base=p, segments=20)
                b.turn("pipe_green", [(0.34, -0.10), (0.345, -0.08), (0.12, 0.08), (0.06, 0.10), (0.06, 0.30), (0, 0.32)], base=p, segments=20)
                b.ball("lens", p - UP * 0.04, 0.075, 12)
                lamp(b, p - UP * 0.10, p - UP * 5, colour=WHITE, size=1.1, beam=5.2, spread=24.0, power=0.5)
            if side != 2:
                _hazard(b, -a["stands_inner"], a["stands_inner"], -a["stands_inner"] + 0.056, 0.10, 0.34)
            else:
                for sx in (-1, 1):
                    x0, x1 = sorted((sx * 6.5, sx * a["stands_inner"]))
                    _hazard(b, x0, x1, -a["stands_inner"] + 0.056, 0.10, 0.34)
                board(b, "pit", (-8.2, -13.9, 5.3), 1.8, 1.2)
                board(b, "pit", (8.2, -13.9, 5.3), 1.8, 1.2)
                for x in (-8.2, 8.2):
                    for e in (-0.7, 0.7):
                        b.tube("rail", (x + e, -13.93, 5.9), (x + e, -13.93, 12), 0.010, segments=4, ends=False)
                for x in (-11.4, 11.4):
                    _fan_housing(b, x, 8.0, 1.55)
            if side % 2:
                arena.banners(b, [("rules", (0.0 if side == 1 else 1.5, -13.6, 7.2), (0, 1, 0), 2.9, 1.2)])
    for x, y in ((-7.4, 5.6), (7.7, -5.2), (7.3, 6.9)):
        with ground.moved(Matrix.Translation((x, y, 0))):
            _drum(ground, (0, 0, 0.0))
            _drum(ground, (0.62, 0.1, 0.0), "oxide")
            if x < 0:
                _drum(ground, (0.30, 0.52, 0.0), "hazard")
    for sx in (-1, 1):
        _burner(b, (sx * 2.05, a["stage_front"] - 0.75, 0))
    for sx in (-1, 1):
        with b.moved(turned_to(1 if sx > 0 else 3)):
            for x in (-6.2, 6.2):
                board(b, "danger", (x, -a["stands_inner"] + 0.10, 0.82), 0.8, 0.6)
    b.panel("ceiling", (-far, far, 12), X * 2 * far, -Y * 2 * far)
    for y in (-12.0, -6.0, 0.0, 6.0, 12.0):
        lattice(over, (-far, y, 11.4), (far, y, 11.4), 0.85, UP, "oxide", 0.055, 0.026)
    # a hoist nobody has used for years
    b.box("hazard", (-9.5, 2.0, 10.7), (0.7, 0.9, 0.55), bevel=0.05, segments=2)
    b.tube("fixture", (-9.5, 2.0, 10.4), (-9.5, 2.0, 8.5), 0.014, segments=6)
    b.pipe("hazard", [(-9.5, 2.0, 8.5), (-9.5, 2.0, 8.2), (-9.35, 2.0, 8.0), (-9.45, 2.0, 7.85), (-9.62, 2.0, 7.95)], 0.045, segments=10, bend=0.10)


# ------------------------------------------------------------------ the beach

def _leaflets(b, mat, root, tip, shade):
    """Rows of narrow blades, seen from both sides: (N, 3) roots and tips, with the way across each one."""
    across = np.cross(tip - root, [0, 0, 1.0])
    across /= np.maximum(np.linalg.norm(across, axis=1, keepdims=True), 1e-9)
    mid = root + 0.40 * (tip - root) + [0, 0, 0.012]
    p = np.stack([root, mid + across * 0.030, tip, mid - across * 0.030], 1)
    n = np.cross(across, tip - root)
    n = n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9) * np.sign(n[:, 2:] + 1e-9)
    n = n + [0, 0, 0.6]
    n = np.repeat((n / np.linalg.norm(n, axis=1, keepdims=True))[:, None], 4, 1)
    i = np.arange(len(p))[:, None] * 4
    uv = np.tile(np.array([(0, 0), (0.04, 0.2), (0, 0.5), (-0.04, 0.2)]), (len(p), 1))
    for faces, normal in ((i + [0, 1, 2, 3], n), (i + [0, 3, 2, 1], n)):
        b.add(mat, (p.reshape(-1, 3), normal.reshape(-1, 3), uv, np.zeros(p.size // 3), faces), shade=shade, open_=np.tile([0.45, 0.85, 1.0, 0.85], len(p)))


def _palm(b, base, height, lean, seed):
    rng = np.random.default_rng(seed)
    base, lean = np.array(tuple(base)), np.array(tuple(lean))
    t = np.linspace(0, 1, 34)
    path = base + np.array([0, 0, height]) * t[:, None] + lean * (t ** 1.8)[:, None]
    r = 0.21 - 0.085 * t + 0.10 * np.exp(-t * 14) + 0.012 * (np.arange(34) % 2)
    b.sweep("bark", path, r, 10)
    crown = path[-1]
    for k in range(5):
        a = rng.uniform(0, math.tau)
        b.ball("bark", crown + [0.17 * math.cos(a), 0.17 * math.sin(a), -0.12], 0.105, 10)
    fronds = 15
    for j in range(fronds):
        a = j * 2.39996 + rng.uniform(-0.15, 0.15)
        rise = 1.0 - 1.15 * (j / fronds)                 # the young ones stand up, the old ones hang
        reach = rng.uniform(2.3, 3.0) * (0.78 + 0.22 * math.cos(rise))
        s = np.linspace(0, 1, 23)
        out = np.stack([np.cos(a) * np.ones(23), np.sin(a) * np.ones(23), np.zeros(23)], 1)
        spine = crown + out * (reach * (s - 0.10 * s ** 2))[:, None] + np.array([0, 0, 1.0]) * ((1.7 * rise + 0.35) * s - (1.55 + 0.5 * (1 - rise)) * s ** 2)[:, None] * 0.9
        b.sweep("leaf", spine, np.linspace(0.026, 0.006, 23), 5)
        way = np.gradient(spine, axis=0)
        way /= np.linalg.norm(way, axis=1, keepdims=True)
        side = np.cross(way, [0, 0, 1.0])
        side /= np.linalg.norm(side, axis=1, keepdims=True)
        long = 0.62 * np.sin(np.clip(s * 1.06 + 0.10, 0, 1) * math.pi) ** 0.7 + 0.08
        for sign_ in (-1, 1):
            jitter = rng.normal(0, 0.05, (23, 3))
            tip = spine + (side * sign_ + way * 0.75 + [0, 0, -0.55] + jitter) * long[:, None]
            _leaflets(b, "leaf_tip" if j % 4 == 0 else "leaf", spine[1:], tip[1:], rng.random())


def _torch(b, at):
    at = Vector(at)
    b.tube("bamboo", at, at + UP * 1.95, 0.026, segments=10)
    for z in (0.5, 1.0, 1.5):
        b.tube("bamboo", at + UP * z, at + UP * (z + 0.02), 0.031, segments=10)
    b.turn("bamboo", [(0.02, 1.85), (0.05, 1.95), (0.085, 2.15), (0.092, 2.18), (0.075, 2.17), (0, 2.12)], base=at, segments=12)
    b.turn("flame", [(0.0, 2.10), (0.066, 2.16), (0.086, 2.26), (0.056, 2.44), (0.0, 2.72)], base=at, segments=12)
    lamp(b, at + UP * 2.32, at + UP * 9, colour=3, size=0.9, power=1.0)


def _surfboard(b, name, at, turn, lean):
    """Stuck upright in the sand, with its picture on both sides."""
    with b.moved(Matrix.Translation(at) @ Matrix.Rotation(turn, 4, "Z") @ Matrix.Rotation(lean, 4, "Y")):
        s, t = np.meshgrid(np.linspace(0, 1, 25), np.linspace(-1, 1, 9), indexing="ij")
        half = 0.27 * np.sin(np.clip(s * 0.93 + 0.05, 0, 1) ** 0.72 * math.pi) ** 0.55 + 0.004
        thick = 0.034 * np.sqrt(np.clip(1 - t ** 2, 0, 1)) * np.sin(np.clip(s * 0.96 + 0.02, 0, 1) * math.pi) ** 0.4
        for f in (-1, 1):
            p = np.stack([t * half * -f, f * thick + 0.05 * (s - 0.5) ** 2, -0.15 + 2.2 * s], -1)
            u, v = s, 0.5 + 0.5 * (t * half / 0.27) * -f * 0.98
            b.sheet("sign", p[:, ::-1], uv=np.stack([p[:, ::-1, 0], p[:, ::-1, 2]], -1), art=spot(name, u[:, ::-1].ravel(), v[:, ::-1].ravel()))


def _parasol(b, at, tilt, turn):
    with b.moved(Matrix.Translation(at) @ Matrix.Rotation(turn, 4, "Z") @ Matrix.Rotation(tilt, 4, "X")):
        b.tube("beach_wood", (0, 0, 0), (0, 0, 2.45), 0.022, segments=8)
        for k in range(8):
            a = np.linspace(k, k + 1, 5) * math.tau / 8
            r = np.linspace(0.02, 1.25, 7)
            z = 2.45 - 0.42 * (r / 1.25) ** 1.7
            for f in (1, -1):
                p = np.stack([r[:, None] * np.cos(a)[None], r[:, None] * np.sin(a)[None], np.repeat((z + 0.004 * f)[:, None], 5, 1)], -1)
                b.sheet("canopy" if k % 2 else "canopy_pale", p if f > 0 else p[:, ::-1])


def _coast(b, ground, a):
    r = 60.0
    # sand all round, falling away to the sea behind the stage and far off on the other sides
    s, t = np.meshgrid(np.linspace(-1, 1, 41), np.linspace(-1, 1, 41), indexing="ij")
    x, y = s * r, t * r
    away = np.hypot(x, y)
    z = 0.35 * np.sin(x * 0.23 + 1) * np.sin(y * 0.19) * np.clip((away - 14) / 10, 0, 1) - 1.6 * np.clip((y - 24) / 14, 0, 1) - 0.004
    z -= 1.6 * np.clip((np.maximum(np.abs(x), -y) - 42) / 14, 0, 1)
    b.sheet("sand", np.stack([x, y, z], -1), uv=np.stack([x, y], -1))
    arena.floor(ground, a, "boardwalk")
    b.panel("water", (-600, -600, -0.75), X * 1200, Y * 1500)
    colours = ("led_pink", "led_gold", "led_cyan")
    for side in range(4):
        with b.moved(turned_to(side)):
            for sx in (-1, 1):
                _palm(b, (sx * 8.2, -14.4, 0), 6.7 + sx * 0.7 + 0.3 * side, (sx * 1.6, -0.3, 0), 100 + side * 4 + sx)
                _palm(b, (sx * 12.6, -15.6, 0), 5.4 + 0.4 * side, (-sx * 0.9, 0.5, 0), 200 + side * 4 + sx)
                # a line of flags and one of bulbs from pole to pole
                p = Vector((sx * 6.95, -13.4, 0))
                b.tube("beach_wood", p, p + UP * 6.3, 0.055, segments=10)
                q = p + X * (sx * 7.4)
                b.tube("beach_wood", q, q + UP * 6.3, 0.055, segments=10)
                span = 22
                line = [p + X * (sx * 7.4 * i / span) + UP * (6.2 - 4.6 * (i / span) * (1 - i / span)) for i in range(span + 1)]
                b.sweep("fixture", line, 0.010, 5)
                for i in range(span):
                    c, d = line[i], line[i + 1]
                    for flip in (True, False):
                        b.polygon(colours[i % 3], [c + (d - c) * 0.12, d - (d - c) * 0.12, (c + d) / 2 - UP * 0.36], flip)
                bulbs = [p + X * (sx * 7.4 * i / 12) + UP * (5.7 - 3.6 * (i / 12) * (1 - i / 12)) + Y * 0.25 for i in range(13)]
                b.sweep("fixture", bulbs, 0.008, 5)
                for c in bulbs[1:-1]:
                    b.ball("bulb", c - UP * 0.07, 0.042, 8)
                    lamp(b, c - UP * 0.07, c - UP + Y, colour=WHITE, size=0.32, power=0.7)
            for i, x in enumerate((-10.6, -3.6, 4.4, 10.2)):
                if side != 2:
                    _parasol(b, (x, -13.6 - 0.4 * (i % 2), 0), 0.10 * (-1) ** i, i * 1.3)
    for sx in (-1, 1):
        for y in (6.6, 9.2):
            _torch(b, (sx * 1.75, y, 0))
        _torch(b, (sx * 7.9, -7.9, 0))
        _surfboard(b, "surf_a", (sx * 3.1, a["stage_front"] - 0.55, 0), 0.25 * sx, 0.05)
        _surfboard(b, "surf_b", (sx * 3.9, a["stage_front"] - 0.70, 0), -0.18 * sx, -0.07 * sx)
        _surfboard(b, "surf_a" if sx < 0 else "surf_b", (sx * 4.75, a["stage_front"] - 0.55, 0), 0.05, 0.04 * sx)
        with b.moved(turned_to(2)):
            board(b, "bash", (sx * 8.05, -13.2, 5.45), 2.4, 1.6, "beach_wood", "sign_lit")       # over the fans' heads
            for e in (-0.9, 0.9):
                b.tube("beach_wood", (sx * 8.05 + e, -13.3, 0), (sx * 8.05 + e, -13.3, 6.3), 0.06, segments=8)
    # a lifeguard's hut
    with b.moved(Matrix.Translation((-14.5, 17.5, 0)) @ Matrix.Rotation(0.5, 4, "Z")):
        for ex in (-1, 1):
            for ey in (-1, 1):
                b.tube("beach_wood", (ex * 1.25, ey * 1.05, -0.4), (ex * 0.95, ey * 0.8, 2.0), 0.07, segments=8)
        b.box("beach_wood", (0, 0, 2.05), (2.9, 2.4, 0.12), bevel=0.02, segments=1)
        b.box("beach_blue", (0, 0.1, 3.0), (1.9, 1.5, 1.8), bevel=0.02, segments=1)
        b.box("doorway", (0, -0.66, 3.15), (1.3, 0.04, 0.8))
        b.box("canopy", (0, 0.05, 4.05), (2.5, 2.3, 0.14), bevel=0.03, segments=1)
        for e in (-1.4, 1.4):
            b.tube("beach_wood", (e, -1.15, 2.1), (e, -1.15, 2.9), 0.03, segments=8)
        b.tube("beach_wood", (-1.4, -1.15, 2.88), (1.4, -1.15, 2.88), 0.03, segments=8)


# ------------------------------------------------------------------ the gala

def _chandelier(b, at, r):
    at = Vector(at)
    b.tube("gilt", at + UP * 0.9, at + UP * 6, 0.018, segments=6, ends=False)
    b.turn("gilt", [(0, -0.95), (0.06, -0.90), (0.10, -0.75), (0.05, -0.55), (0.04, 0.0), (0.09, 0.20), (0.05, 0.45), (0.03, 0.9)], base=at, segments=14)
    for k, (radius, z, n) in enumerate(((r, 0.0, 16), (r * 0.66, 0.42, 10), (r * 0.36, 0.78, 6))):
        ring = [at + Vector((radius * math.cos(t), radius * math.sin(t), z)) for t in np.arange(32) * math.tau / 32]
        b.sweep("gilt", ring, 0.024, 8, close=True)
        for i in range(n):
            t = i * math.tau / n
            p = at + Vector((radius * math.cos(t), radius * math.sin(t), z))
            b.tube("gilt", p, p + UP * 0.10, 0.020, segments=8)
            b.turn("bulb", [(0, 0.10), (0.026, 0.12), (0.030, 0.16), (0.016, 0.22), (0, 0.26)], base=p, segments=8)
            b.turn("crystal", [(0, -0.26), (0.022, -0.20), (0.012, -0.05), (0, -0.03)], base=p, segments=6)
            if i % 2 == 0:
                lamp(b, p + UP * 0.17, p + UP * 0.17 - UP + Vector((math.cos(t), math.sin(t), 0)) * 2, colour=WHITE, size=0.42, power=0.7)
        for i in range(4):
            t = i * math.tau / 4 + k * 0.4
            b.tube("gilt", at + UP * (z + 0.30), at + Vector((radius * math.cos(t), radius * math.sin(t), z)), 0.013, segments=6)


def _marquee(b, points, z_off, size):
    """Bulbs in a row."""
    for p in points:
        b.ball("bulb", Vector(p) + z_off, 0.045, 8)
        lamp(b, Vector(p) + z_off, Vector(p) + z_off * 9 - Y, colour=WHITE, size=size, power=0.6)


def _gala(b, a, s):
    ahead = frame(X, UP, -Y)
    # fluted wings of velvet and gold beside the screen, over the heads of the crowd
    for sx in (-1, 1):
        for i in range(6):
            x, y, top = sx * (7.05 + 0.92 * i), 15.1 + 0.56 * i, 12.6 - 0.80 * i
            low = 5.75 + 0.33 * i
            drapes(b, "velvet", x - 0.44, x + 0.44, y, low, top, 4, 0.075, art=(i, i + 1))
            b.box("velvet", (x, y + 0.20, (low + top) / 2), (0.90, 0.10, top - low))
            for e in (-0.46, 0.46):
                b.box("gilt", (x + e, y - 0.10, (low + top) / 2), (0.075, 0.16, top - low + 0.1), bevel=0.02, segments=2)
            for z in (low - 0.03, top + 0.02):
                b.box("gilt", (x, y - 0.06, z), (1.02, 0.30, 0.12), bevel=0.03, segments=2)
            b.prism("gilt", star(0.50, 0.21), (x, y - 0.24, top + 0.42), ahead, 0.10, 0.035)
        for i in range(3):
            pts = [Vector((sx * 6.45 * t, 14.45 - 0.03 * i, 11.75 - 0.34 * i - 2.5 * t ** 1.5)) for t in np.linspace(0, 1, 15)]
            b.sweep("gilt" if i != 1 else "neon_pink", pts, 0.075 if i != 1 else 0.035, 10)
    # stars over the screen, the middle one ringed with bulbs
    for i in range(-2, 3):
        r = 1.50 if not i else 0.80
        p = Vector((i * 2.15, 14.05, 11.15 - abs(i) * 0.72))
        b.prism("gilt", star(r, r * 0.42), p, ahead, 0.22, 0.06)
        b.prism("led_gold", star(r * 0.66, r * 0.28), p - Y * 0.21, ahead, 0.06, 0.02)
        outline = [Vector((q[0], 0, q[1])) for q in star(r * 0.86, r * 0.35)]
        n = 3 if not i else 2
        _marquee(b, [p + outline[k] + (outline[(k + 1) % 10] - outline[k]) * (j / n) for k in range(10) for j in range(n)], -Y * 0.24, 0.30)
    for x, y, z, r in ((-11.5, 5.0, 12.6, 1.45), (11.5, 5.0, 12.6, 1.45), (-11.5, -6.0, 12.6, 1.45), (11.5, -6.0, 12.6, 1.45)):
        _chandelier(b, (x, y, z), r)
    # a red carpet with gold posts and velvet ropes
    aisle, end = s["aisle_width"], a["ramp_end"]
    inner = s["canvas_half"] + s["floor_mat_width"]
    b.box("carpet", (0, (end + inner) / 2, 0.024), (aisle - 0.24, end - inner, 0.012), bevel=0.004, segments=1)
    posts = [inner + 0.35, (inner + end) / 2 + 0.1, end - 0.25]
    for sx in (-1, 1):
        x = sx * (aisle / 2 + 0.28)
        for y in posts:
            b.turn("gilt", [(0, 0), (0.17, 0), (0.17, 0.018), (0.06, 0.045), (0.026, 0.06), (0.026, 0.86), (0.042, 0.88), (0.042, 0.90), (0.026, 0.92), (0.050, 0.97), (0.040, 1.02),
                            (0, 1.04)], base=(x, y, 0), segments=18)
        for y0, y1 in zip(posts, posts[1:]):
            b.sweep("velvet", [(x, y0 + (y1 - y0) * t, 0.90 - 0.62 * t * (1 - t)) for t in np.linspace(0, 1, 11)], 0.022, 8)


def build(venue):
    """The objects of a venue, and its lamps."""
    s = load_spec()
    a = dict(s["arena"], rows=s["arena"]["venue_rows"][venue])
    b, over, ground = Builder("arena"), Builder("overhead"), Builder("floor")
    more = []
    top, far = a["rows"] * a["row_rise"], a["stands_inner"] + a["rows"] * a["row_depth"]
    if venue == "gym":
        arena.tiers(b, a, "gym_wood", "varsity", "trim", board=False, side_wall="varsity", neon=False)
        _school_stage(b, a, s)
        _gym(b, over, ground, a)
    elif venue == "underground":
        arena.tiers(b, a, "concrete", "concrete", "oxide", board=False, side_wall="oxide")
        arena.stage(b, a, s)
        arena.rig(over, a)
        _foundry(b, over, ground, a)
        more = [_blades(f"fan_blades_{i}", x, 8.0, 1.55) for i, x in enumerate((-11.4, 11.4))]
    elif venue == "beach":
        arena.tiers(b, a, "beach_wood", "beach_blue", "beach_wood", side_wall="beach_blue")
        arena.stage(b, a, s, outdoor=True)
        _coast(b, ground, a)
    else:
        arena.floor(ground, a, "floor_gloss")
        arena.tiers(b, a)
        arena.concourse(b, a)
        arena.hall(b, a, top + 9.5)
        arena.stage(b, a, s)
        arena.rig(over, a)
        arena.lamp_bars(b, a, top + 5.6)
        _gala(b, a, s)
        names = ("gala", "banner_gold")
        arena.banners(b, [(names[(i + (sx > 0)) % 2], (sx * (far - 7.0), -10.0 + i * 5.0, top + 6.4), (-sx, 0, 0), 2.0, 3.2) for sx in (-1, 1) for i in range(5)])
    pictures = arena.monitors(arena.ringside(ground, s, a))
    if over.parts:
        more.append(over.finish())
    return [b.finish(), ground.finish(), arena.screen(a), pictures, *more], b.lamps + over.lamps
