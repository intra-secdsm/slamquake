"""Tour stops. Keep the broadcast screen, aisle, deck and ringside footprint shared."""
import math

from mathutils import Matrix, Vector

from . import arena
from .arena import UP, _side
from .ring import _Builder, _MATS, _star, load_spec

_MATS.update({
    "plaster": dict(color=(0.65, 0.61, 0.49), rough=0.93),
    "varsity": dict(color=(0.06, 0.19, 0.46), rough=0.75),
    "paint": dict(color=(0.96, 0.22, 0.04), rough=0.6),
    "concrete": dict(color=(0.21, 0.19, 0.18), rough=0.96),
    "oxide": dict(color=(0.42, 0.14, 0.05), rough=0.52, metal=0.45),
    "bark": dict(color=(0.28, 0.11, 0.055), rough=0.85),
    "leaf": dict(color=(0.025, 0.32, 0.17), rough=0.65),
    "leaf_tip": dict(color=(0.11, 0.51, 0.16), rough=0.72),
    "gilt": dict(color=(1, 0.59, 0.09), rough=0.25, metal=0.69,
                 emit=(1, 0.42, 0.04), emit_strength=0.42),
    "velvet": dict(color=(0.32, 0.008, 0.055), rough=0.87,
                   emit=(0.42, 0.01, 0.055), emit_strength=0.28),
})


def _school_stage(b, a, s):
    front, back, height = a["stage_front"], a["stage_back"], a["stage_height"]
    b.box("table_wood", (0, (front + back) / 2, height / 2), (12, back - front, height))
    b.box("varsity", (0, front - 0.02, height / 2), (11.9, 0.04, height - 0.22))
    for sign in (-1, 1):
        for i in range(3):
            b.box("led_pink" if i == 1 else "plaster", (sign * (4.9 + i * 0.29), front - 0.06, height / 2),
                  (0.14, 0.04, 0.73), basis=Matrix.Rotation(sign * 0.32, 4, 'Y'))
    for i in range(66):
        b.cylinder("varsity", (i * 0.18 - 5.85, back + 0.27 + 0.08 * (i % 2), height), 7.1, 0.12, 8)
    b.box("table_wood", (0, back, 8.26), (12.2, 1, 0.28))
    b.box("fixture", (0, back - 0.14, 5.25), (8.84, 0.3, 5.14))
    for x in (-5, 0, 5):
        b.box("lamp", (x, back - 0.53, 8.22), (1.6, 0.1, 0.1))
    arena._ramp(b, a, s)


def _gym(b):
    for side in range(4):
        ang, along, out = _side(side)
        wall = out * 16
        b.box("plaster", wall + UP * 6, (32.4, 0.35, 12), rot_z=ang)
        for z, h, mat in [(1.2, 2.4, "table_wood"), (3, 1.2, "varsity"), (3.85, 0.18, "paint"),
                          (8.5, 0.3, "varsity")]:
            b.box(mat, wall - out * 0.2 + UP * z, (32, 0.08, h), rot_z=ang)
        for x in (-13, -10, -7, 7, 10, 13):
            p = wall - out * 0.3 + along * x + UP * 8
            b.box("varsity", p - UP * 1.35, (1.85, 0.05, 2.7), rot_z=ang)
            for z in (0.2, 2.35, 2.5):
                b.box("banner_art", p - out * 0.04 - UP * z, (1.82, 0.04, 0.08), rot_z=ang)
            b.polygon("banner_art", [p - out * 0.05 + along * u + UP * (v - 1.25)
                                     for u, v in _star(0.75, 0.34)], flip=True)
        if side % 2:
            # Suspended backboards, rims and tapered nets above the bleachers.
            p = out * 12 + UP * 5
            for x in (-0.55, 0.55):
                b.tube("varsity", p + along * x, p + along * x + UP * 7, 0.06)
            b.box("plaster", p, (2.35, 0.1, 1.5), rot_z=ang)
            for w, h, z in [(0.88, 0.67, -0.14), (0.75, 0.54, -0.14)]:
                b.box("paint" if w > 0.8 else "plaster", p + UP * z - out * (1 - w) * 0.6, (w, 0.03, h), rot_z=ang)
            hoop = p - UP * 0.48 - out * 0.32
            for i in range(12):
                v, w = (_side(j / 3)[1] for j in (i, i + 1))
                b.tube("paint", hoop + v * 0.27, hoop + w * 0.27, 0.028, 6)
                b.tube("plaster", hoop + v * 0.27, hoop + w * 0.16 - UP * 0.46, 0.009, 5)
    b.box("plaster", (0, 0, 12), (32, 32, 0.2))
    for x in range(-12, 13, 4):
        b.box("varsity", (x, 0, 11.4), (0.2, 32, 0.9))
        for y in range(-12, 13, 6):
            b.box("fixture", (x, y, 10.86), (0.52, 3.2, 0.16))
            for dx in (-0.14, 0.14):
                b.box("lamp", (x + dx, y, 10.75), (0.08, 3, 0.09))


def _foundry(b):
    for side in range(4):
        ang, along, out = _side(side)
        wall = out * 16
        b.box("concrete", wall + UP * 6, (32.4, 0.4, 12), rot_z=ang)
        for z in (4, 4.5, 9):
            p = out * 15.3 + UP * z
            b.tube("oxide", p - along * 15.5, p + along * 15.5, 0.19)
            for x in range(-15, 16, 3):
                c = p + along * x
                b.tube("rail", c - along * 0.08, c + along * 0.08, 0.24)
        for x in range(-14, 15, 4):
            p = out * 14.6 + along * x
            if side == 2 and abs(x) < 6:
                continue
            b.box("truss", p + UP * 6, (0.48, 0.46, 12), rot_z=ang)
            b.box("neon_pink", p + UP * 6 - out * 0.24, (0.1, 0.05, 3.8), rot_z=ang)
            if x < 14 and (side != 2 or x >= 6 or x <= -10):
                for sign in (-1, 1):
                    c = p + along * 2 + UP * 6.7
                    v = along * 1.9 + UP * (sign * 1.9)
                    b.tube("truss", c - v, c + v, 0.11, 6)
        for x in (-9, -5, 0, 5, 9):
            p = out * 10 + along * x + UP * (8 if x else 9.6)
            b.tube("fixture", p, p + UP * 4, 0.035)
            b.cylinder("oxide", p, 0.52, 0.6, radius2=0.18)
            b.cylinder("led_gold", p - UP * 0.03, 0.08, 0.49)
    b.box("wall", (0, 0, 12), (32, 32, 0.4))
    for sign in (-1, 1):
        b.box("fixture", (sign * 5.45, 13.65, 4.6), (1.14, 0.25, 7))
        for i in range(14):
            b.box("led_gold", (sign * 5.45, 13.5, 1.6 + 0.46 * i), (1.04, 0.08, 0.18),
                  basis=Matrix.Rotation(sign * 0.34, 4, 'Y'))


def _palm(b, base, height, lean):
    def trunk(t):
        return base + UP * (t * height) + lean * (t * t)
    for i in range(14):
        b.tube("bark", trunk(i / 14), trunk((i + 1) / 14), 0.29 - i * 0.009, 8, 0.25 - i * 0.009)
    for j in range(12):
        _, along, out = _side(j * 1.528 + height)
        reach = 3.6 if j % 2 else 2.6
        def spine(t):
            return trunk(1) + out * (reach * t) + UP * (t * (3.7 - (3.1 + j % 2 * 1.9) * t))
        for i in range(8):
            p, q = spine(i / 8), spine((i + 1) / 8)
            b.tube("leaf", p, q, 0.048, 5)
            for sign in (-1, 1):
                tip = q + (along * sign - UP * 0.48 + out * 0.75) * (0.66 * math.sin((i + 1) * 0.36))
                for flip in (True, False):
                    b.polygon("leaf_tip" if j % 3 == 0 else "leaf", [p, q, tip], flip)


def _coast(b):
    for side in range(4):
        _, along, out = _side(side)
        for x in (-1, 1):
            _palm(b, out * 14.6 + along * (x * 8), 7.25 + x * 0.85, along * x * 1.3)
            _palm(b, out * 15.2 + along * (x * 12), 5.8, -along * x * 0.8)
            p = out * 13.6 + along * (x * 6.65)
            b.tube("bark", p, p + UP * 6.4, 0.08)
            for i in range(16):
                t = i / 16
                c = p + along * (x * i * 0.48) + UP * (6.4 - 4.4 * t * (1 - t))
                end = c + along * x * 0.47 + UP * ((2 * t - 1) * 0.275)
                b.tube("rail", c, end, 0.018, 5)
                for flip in (True, False):
                    b.polygon(("led_pink", "led_gold", "led_cyan")[i % 3],
                              [c, end, (c + end) / 2 - UP * 0.63], flip)


def _gala(b):
    front = Matrix.Rotation(math.pi / 2, 4, 'X')
    for sign in (-1, 1):
        for i in range(6):
            x, y, h = sign * (6.8 + 0.85 * i), 15.1 + i * 0.56, 12.5 - i * 0.88
            # Suspend the wings above the highest fans underneath each flute.
            bottom = 5.65 + i * 0.31
            mid = (bottom + h) / 2
            b.box("velvet", (x, y, mid), (0.88, 0.48, h - bottom))
            for dx in (-0.37, 0.37):
                b.box("gilt", (x + dx, y - 0.28, mid), (0.11, 0.12, h - bottom))
            b.box("neon_pink", (x, y - 0.32, mid), (0.075, 0.06, h - bottom))
            b.prism("led_gold", _star(0.54, 0.23), (x, y - 0.46, h), front, 0.13)
        for i in range(3):
            b.tube("gilt", (0, 14.5, 11.9 - i * 0.4), (sign * 6.45, 14.5, 9.1 - i * 0.4), 0.12)
    for i in range(-2, 3):
        r = 1.66 if not i else 0.85
        p = Vector((i * 2.16, 14, 10.8 - abs(i) * 0.69))
        b.prism("gilt", _star(r, r * 0.5), p, front, 0.25)
        b.prism("led_gold", _star(r * 0.75, r * 0.35), p - Vector((0, 0.2, 0)), front, 0.1)


def build(venue):
    s = load_spec()
    a = dict(s["arena"], rows=s["arena"]["venue_rows"][venue])
    b = _Builder("arena")
    arena._tiers(b, a)
    if venue == "gym":
        _school_stage(b, a, s)
    else:
        arena._stage(b, a, s, outdoor=venue == "beach")
    if venue not in ("gym", "beach"):
        arena._truss(b, a)
    if venue == "spectacular":
        arena._walls(b, a)
        arena._ribbon(b, a)
    {"gym": _gym, "underground": _foundry, "beach": _coast, "spectacular": _gala}[venue](b)
    arena._ringside(b, s, a)
    return [b.finish(), arena._screen(a)]
