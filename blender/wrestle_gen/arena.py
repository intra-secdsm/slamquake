"""The arena around ringside: seating tiers on all sides, the entrance stage with a
titantron screen, the ramp down to the aisle, a lighting truss over the ring and
the dark outer walls. Dimensions come from ring_spec.json ("arena").

Blender +Y is Godot -Z: the stage is at +Y here, behind the ring from the hard camera.
The crowd itself is instanced in Godot (game/arena/crowd.gd) on the same tiers.
"""
import math

from mathutils import Matrix, Vector

from .solids import Builder, MATS, basis, star, load_spec

MATS.update({
    "seat_tier": dict(color=(0.07, 0.07, 0.09), rough=0.8),
    "tier_edge": dict(color=(0.12, 0.1, 0.2), rough=0.6),
    "wall": dict(color=(0.02, 0.02, 0.03), rough=0.9),
    "stage": dict(color=(0.05, 0.05, 0.06), rough=0.35, metal=0.6),
    "stage_floor": dict(color=(0.09, 0.09, 0.11), rough=0.25, metal=0.3),
    "neon_pink": dict(color=(1.0, 0.17, 0.84), rough=0.4, emit=(1.0, 0.17, 0.84), emit_strength=4.0),
    "neon_cyan": dict(color=(0.0, 0.9, 1.0), rough=0.4, emit=(0.0, 0.9, 1.0), emit_strength=4.0),
    "led_pink": dict(color=(1.0, 0.17, 0.84), rough=0.5, emit=(1.0, 0.17, 0.84), emit_strength=1.6),
    "led_cyan": dict(color=(0.0, 0.9, 1.0), rough=0.5, emit=(0.0, 0.9, 1.0), emit_strength=1.6),
    "led_gold": dict(color=(1.0, 0.8, 0.1), rough=0.5, emit=(1.0, 0.8, 0.1), emit_strength=1.6),
    "screen": dict(color=(0.02, 0.02, 0.02), rough=0.3),
    "truss": dict(color=(0.25, 0.25, 0.28), rough=0.35, metal=1.0),
    "fixture": dict(color=(0.03, 0.03, 0.035), rough=0.5),
    "lamp": dict(color=(1.0, 0.95, 0.85), rough=0.2, emit=(1.0, 0.95, 0.85), emit_strength=6.0),
    "ramp": dict(color=(0.06, 0.06, 0.08), rough=0.5, metal=0.4),
    "curtain": dict(color=(0.09, 0.012, 0.03), rough=0.95),
    "speaker": dict(color=(0.025, 0.025, 0.03), rough=0.7),
    "speaker_grille": dict(color=(0.08, 0.08, 0.09), rough=0.45, metal=0.8),
    "rail": dict(color=(0.45, 0.46, 0.5), rough=0.35, metal=1.0),
    "banner_pink": dict(color=(0.55, 0.05, 0.4), rough=0.9, emit=(0.55, 0.05, 0.4), emit_strength=0.25),
    "banner_blue": dict(color=(0.03, 0.2, 0.5), rough=0.9, emit=(0.03, 0.2, 0.5), emit_strength=0.25),
    "banner_art": dict(color=(0.95, 0.85, 0.3), rough=0.8, emit=(0.95, 0.85, 0.3), emit_strength=0.35),
    "desk": dict(color=(0.03, 0.03, 0.04), rough=0.5),
    "desk_top": dict(color=(0.12, 0.12, 0.14), rough=0.3, metal=0.4),
    "monitor": dict(color=(0.1, 0.5, 0.7), rough=0.3, emit=(0.1, 0.5, 0.7), emit_strength=1.2),
    "brass": dict(color=(0.85, 0.62, 0.2), rough=0.25, metal=1.0),
})

UP = Vector((0, 0, 1))


def _side(side):
    """Seating side 0..3 (0: -y, the hard camera's; 1: +x; 2: +y, round the stage; 3: -x) as a
    turn about z and the unit vectors along the rows and out from the ring."""
    ang = side * math.pi / 2
    along = Vector((math.cos(ang), math.sin(ang), 0))
    out = Vector((math.sin(ang), -math.cos(ang), 0))
    return ang, along, out


def _tiers(b, a):
    """Stepped seating: four sides of a square bowl, with the far side cut away for the stage.
    Each row has a lit nosing; a wall with an LED strip and a handrail fronts the first row."""
    inner, rows, depth, rise = a["stands_inner"], a["rows"], a["row_depth"], a["row_rise"]
    gap = a["stage_half_width"] + 0.5
    for side in range(4):
        ang, along, out = _side(side)

        def spans(half):
            """Runs along this side at the given half-length: split round the stage on side 2."""
            return [(-half, -gap), (gap, half)] if side == 2 else [(-half, half)]

        for r in range(rows):
            d = inner + r * depth
            h = (r + 1) * rise
            for x0, x1 in spans(d + depth):
                mid, length = (x0 + x1) / 2, x1 - x0
                b.box("seat_tier", along * mid + out * (d + depth / 2) + UP * (h / 2), (length, depth, h), rot_z=ang)
                b.box("tier_edge", along * mid + out * d + UP * (h + 0.01), (length, 0.06, 0.03), rot_z=ang)
        # front wall of the stands
        for x0, x1 in spans(inner):
            mid, length = (x0 + x1) / 2, x1 - x0
            face = along * mid + out * (inner - 0.04)
            b.box("stage", face + UP * 0.26, (length, 0.08, 0.52), rot_z=ang)
            b.box("led_cyan" if side % 2 else "led_pink", face - out * 0.045 + UP * 0.3, (length - 0.3, 0.012, 0.05),
                  rot_z=ang)
            rail_z = rise + 0.62
            b.tube("rail", along * x0 + out * (inner - 0.04) + UP * rail_z, along * x1 + out * (inner - 0.04) + UP * rail_z,
                   0.022, segments=8)
            n = max(2, round(length / 1.9))
            for i in range(n + 1):
                p = along * (x0 + length * i / n) + out * (inner - 0.04)
                b.tube("rail", p + UP * 0.5, p + UP * rail_z, 0.016, segments=6)


def _ribbon(b, a):
    """An LED ribbon board round the top of the bowl, and banners hung high over the stands."""
    top = a["rows"] * a["row_rise"]
    far = a["stands_inner"] + a["rows"] * a["row_depth"] + 0.75
    colours = ("led_pink", "led_cyan", "led_gold", "led_cyan")
    for side in range(4):
        ang, along, out = _side(side)
        b.box("stage", out * far + UP * (top + 2.7), (2 * far, 0.12, 0.9), rot_z=ang)
        n = 14
        seg = 2 * far / n
        for i in range(n):
            if side == 2 and abs(-far + (i + 0.5) * seg) < a["screen_half_width"] + 2.0:
                continue                # behind the titantron
            c = along * (-far + (i + 0.5) * seg) + out * (far - 0.07) + UP * (top + 2.7)
            b.box(colours[(i + side) % 4], c, (seg - 0.35, 0.02, 0.5), rot_z=ang)
    # banners over the side stands: a field, a gold star and a bar
    for sx in (-1, 1):
        for i in range(4):
            x, y = sx * (a["stands_inner"] + 5.0), -9.0 + i * 6.0
            z = top + 4.6
            mat = "banner_pink" if (i + (sx > 0)) % 2 else "banner_blue"
            facing = Vector((-sx, 0, 0))
            basis = Matrix((Vector((0, sx, 0)), UP, facing)).transposed().to_4x4()
            b.box(mat, (x, y, z), (2.0, 3.2, 0.03), basis=basis)
            b.tube("rail", (x, y - 1.1, z + 1.62), (x, y + 1.1, z + 1.62), 0.03, segments=8)
            for dy in (-0.9, 0.9):
                b.tube("rail", (x, y + dy, z + 1.62), (x, y + dy, z + 5.0), 0.008, segments=4)
            points = star(0.62, 0.26)
            front = Vector((x, y, z + 0.45)) + facing * 0.02
            for k in range(len(points)):
                (x0, y0), (x1, y1) = points[k], points[(k + 1) % len(points)]
                b.polygon("banner_art", [basis @ Vector(p) + front for p in ((0, 0, 0), (x0, y0, 0), (x1, y1, 0))])
            b.box("banner_art", Vector((x, y, z - 0.95)) + facing * 0.02, (1.4, 0.16, 0.01), basis=basis)


def _stage(b, a, s, *, outdoor=False):
    front, back, hw, sh = a["stage_front"], a["stage_back"], a["stage_half_width"], a["stage_height"]
    sw, sb, st = a["screen_half_width"], a["screen_bottom"], a["screen_top"]
    mid = (front + back) / 2
    # deck: a dark box with a gloss floor, lit along its lip, with LED strips set into the front
    b.box("stage", (0, mid, sh / 2), (2 * hw, back - front, sh))
    b.box("stage_floor", (0, mid, sh + 0.01), (2 * hw - 0.1, back - front - 0.1, 0.02))
    b.box("neon_pink", (0, front - 0.01, sh - 0.05), (2 * hw, 0.04, 0.05))
    aisle = s["aisle_width"]
    for sx in (-1, 1):
        x0, x1 = aisle / 2 + 0.25, hw - 0.2
        for z, mat in ((0.72, "led_cyan"), (0.44, "led_pink"), (0.16, "led_cyan")):
            b.box(mat, (sx * (x0 + x1) / 2, front - 0.012, z), (x1 - x0, 0.02, 0.05))
        # floor strips leading to the top of the ramp
        b.box("led_cyan", (sx * (aisle / 2 + 0.06), mid - 0.4, sh + 0.022), (0.05, back - front - 1.4, 0.006))

    # set wall behind the screen
    y = back - 0.3
    b.box("stage", (0, back - 0.1, (sh + st + 1.2) / 2), (2 * hw, 0.25, st + 1.2 - sh))
    # titantron: bezel, neon outline, and the truss legs that carry it
    b.box("stage", (0, y + 0.12, (sb + st) / 2), (2 * sw + 0.5, 0.2, st - sb + 0.5), bevel=0.04, segments=2)
    for sx in (-1, 1):
        b.box("neon_pink", (sx * (sw + 0.22), y - 0.02, (sb + st) / 2), (0.05, 0.05, st - sb + 0.4))
    b.box("neon_cyan", (0, y - 0.02, st + 0.2), (2 * sw + 0.4, 0.05, 0.05))
    b.box("neon_cyan", (0, y - 0.02, sb - 0.2), (2 * sw + 0.4, 0.05, 0.05))
    for sx in (-1, 1):
        _lattice(b, Vector((sx * (sw + 0.62), y - 0.1, sh)), Vector((sx * (sw + 0.62), y - 0.1, st + 1.0)), 0.3,
                 Vector((1, 0, 0)))
    _lattice(b, Vector((-sw - 0.8, y - 0.1, st + 0.85)), Vector((sw + 0.8, y - 0.1, st + 0.85)), 0.3, UP)
    for i in range(7):
        x = -sw + 0.6 + i * (2 * sw - 1.2) / 6
        _fixture(b, Vector((x, y - 0.1, st + 0.68)), Vector((x * 0.4, front - 3.0, 0.5)))

    # LED columns either side of the screen: stacked bars like a level meter
    for sx in (-1, 1):
        x = sx * (sw + 1.35)
        b.box("stage", (x, y, (sh + st) / 2), (0.5, 0.3, st - sh), bevel=0.02, segments=1)
        n = 16
        for i in range(n):
            z = sh + 0.3 + i * (st - sh - 0.5) / n
            b.box("led_gold" if i >= n - 2 else "led_pink" if i >= n - 6 else "led_cyan", (x, y - 0.155, z + 0.12),
                  (0.36, 0.02, (st - sh - 0.5) / n - 0.1))

    # entrance: a portal under the screen with a curtain hanging in folds
    pw, pt = 1.55, sb - 0.42
    for sx in (-1, 1):
        b.box("truss", (sx * (pw + 0.11), y - 0.06, (sh + pt) / 2), (0.22, 0.26, pt - sh), bevel=0.02, segments=1)
        b.box("neon_cyan", (sx * (pw - 0.015), y - 0.2, (sh + pt) / 2), (0.03, 0.03, pt - sh))
    b.box("truss", (0, y - 0.06, pt + 0.1), (2 * pw + 0.44, 0.26, 0.2), bevel=0.02, segments=1)
    b.box("neon_cyan", (0, y - 0.2, pt - 0.015), (2 * pw, 0.03, 0.03))
    folds = 18
    for i in range(folds):
        x = -pw + (i + 0.5) * 2 * pw / folds
        b.cylinder("curtain", (x, y + 0.02 + 0.03 * (i % 2), sh), pt - sh, pw / folds * 1.15, segments=8)

    # speaker arrays flown either side of the set, curving down towards the floor seats
    for sx in (-1, 1):
        x = sx * (hw - 0.35)
        if outdoor:
            b.box("truss", (x, y + 0.1, st + 0.5), (0.24, 0.25, 2.0))
            b.box("truss", (x, y - 0.15, st + 1.5), (0.24, 0.75, 0.14))
        else:
            b.tube("rail", (x, y - 0.25, st + 1.6), (x, y - 0.25, st + 6.0), 0.012, segments=4)
        tilt = 0.0
        p = Vector((x, y - 0.25, st + 1.3))
        for i in range(7):
            tilt += math.radians(2.5 + 1.5 * i)
            rot = Matrix.Rotation(tilt, 4, "X")
            b.box("speaker", p, (0.85, 0.5, 0.33), basis=rot, bevel=0.02, segments=1)
            b.box("speaker_grille", p + rot @ Vector((0, -0.252, 0)), (0.78, 0.012, 0.27), basis=rot)
            p = p + rot @ Vector((0, 0.0, -0.35))
    # pyro pods on the stage lip
    for sx in (-1, 1):
        for k in range(3):
            b.cylinder("fixture", (sx * (aisle / 2 + 0.7 + k * 1.3), front + 0.35, sh + 0.02), 0.16, 0.09, segments=12,
                       radius2=0.07)

    _ramp(b, a, s)


def _ramp(b, a, s):
    """A smooth ramp from the stage lip down to the arena floor, kerbs with running lights along
    it and chevrons on its deck pointing at the ring; then a runner along the aisle."""
    front, sh, ramp_end = a["stage_front"], a["stage_height"], a["ramp_end"]
    aisle = s["aisle_width"]
    length = front - ramp_end
    slope = math.atan2(sh, length)
    # side view (y towards the ring is local x): a wedge
    basis = Matrix((Vector((0, -1, 0)), UP, Vector((1, 0, 0)))).transposed().to_4x4()
    b.prism("ramp", [(0, 0), (length, 0), (0, sh)], (-aisle / 2, front, 0), basis, aisle)
    down = Vector((0, -math.cos(slope), -math.sin(slope)))       # down the slope
    normal = Vector((0, -math.sin(slope), math.cos(slope)))
    top = Vector((0, front, sh))
    run = length / math.cos(slope)
    deck = Matrix((Vector((1, 0, 0)), -down, normal)).transposed().to_4x4()
    for sx in (-1, 1):
        edge = top + Vector((sx * (aisle / 2 + 0.05), 0, 0))
        b.box("stage", edge + down * (run / 2) + normal * 0.03, (0.1, run, 0.12), basis=deck)
        b.box("neon_cyan", edge + down * (run / 2) + normal * 0.1 - Vector((sx * 0.02, 0, 0)), (0.04, run - 0.1, 0.03),
              basis=deck)
    for k in range(5):
        c = top + down * (0.45 + k * 0.68) + normal * 0.004
        for sx in (-1, 1):
            # one arm of a chevron: a slanted bar from the centre line out and back up the slope
            pts = [(0.0, -0.22), (sx * 0.75, 0.16), (sx * 0.75, 0.3), (0.0, -0.08)]
            if sx < 0:
                pts.reverse()
            b.prism("led_pink" if k % 2 else "led_cyan", pts, c, deck, 0.004)
    # aisle runner from the foot of the ramp to the ringside mats
    inner = s["canvas_half"] + s["floor_mat_width"]
    b.box("ramp", (0, (ramp_end + inner) / 2, 0.006), (aisle, ramp_end - inner, 0.012))
    for sx in (-1, 1):
        b.box("led_cyan", (sx * (aisle / 2 - 0.04), (ramp_end + inner) / 2, 0.013), (0.03, ramp_end - inner - 0.1, 0.004))


def _screen(a):
    """The titantron's display surface, its own object so Godot can put a live texture on it."""
    sw, sb, st = a["screen_half_width"], a["screen_bottom"], a["screen_top"]
    b = Builder("titantron_screen")
    b.box("screen", (0, a["stage_back"] - 0.3 - 0.03, (sb + st) / 2), (2 * sw, 0.02, st - sb))
    return b.finish()


def _lattice(b, p0, p1, width, side, bay=None):
    """A box truss from p0 to p1: four chords `width` apart, with a ladder and diagonals on each
    face. `side` is any direction across the truss."""
    p0, p1 = Vector(p0), Vector(p1)
    axis = (p1 - p0).normalized()
    u = (Vector(side) - axis * axis.dot(Vector(side))).normalized()
    v = axis.cross(u)
    length = (p1 - p0).length
    n = max(1, round(length / (bay or width * 1.6)))
    step = length / n
    h = width / 2
    corners = [u * h + v * h, -u * h + v * h, -u * h - v * h, u * h - v * h]
    for c in corners:
        b.tube("truss", p0 + c, p1 + c, 0.024, segments=6)
    for i in range(n + 1):
        at = p0 + axis * (i * step)
        for k in range(4):
            b.tube("truss", at + corners[k], at + corners[(k + 1) % 4], 0.012, segments=5)
        if i < n:
            nxt = at + axis * step
            for k in range(4):
                a0, a1 = (corners[k], corners[(k + 1) % 4]) if i % 2 else (corners[(k + 1) % 4], corners[k])
                b.tube("truss", at + a0, nxt + a1, 0.012, segments=5)


def _fixture(b, hang, aim):
    """A moving-head light clamped under `hang` and pointed at `aim`: clamp, base, yoke and a
    head with a glowing lens."""
    hang, aim = Vector(hang), Vector(aim)
    base = hang + Vector((0, 0, -0.16))
    b.tube("fixture", hang, base, 0.02, segments=6)
    b.box("fixture", base + Vector((0, 0, -0.04)), (0.24, 0.24, 0.09), bevel=0.015, segments=1)
    pivot = base + Vector((0, 0, -0.3))
    d = (aim - pivot).normalized()
    flat = Vector((d.x, d.y, 0))
    flat = flat.normalized() if flat.length > 1e-4 else Vector((0, -1, 0))
    across = Vector((-flat.y, flat.x, 0))
    for e in (-1, 1):
        b.box("fixture", pivot + across * (e * 0.135) + Vector((0, 0, 0.1)), (0.035, 0.1, 0.3),
              basis=basis(across, UP), bevel=0.01, segments=1)
    b.tube("fixture", pivot - d * 0.13, pivot + d * 0.12, 0.105, segments=12)
    b.tube("fixture", pivot + d * 0.12, pivot + d * 0.19, 0.105, segments=12, radius2=0.12)
    b.tube("lamp", pivot + d * 0.19, pivot + d * 0.2, 0.108, segments=12)


def _truss(b, a):
    """The lighting rig over the ring: a square of box truss on corner blocks, hung from the
    roof, carrying moving lights that point into the ring."""
    th, half = a["truss_height"], a["truss_half"]
    w = 0.36
    for sx in (-1, 1):
        _lattice(b, (sx * half, -half + w / 2, th), (sx * half, half - w / 2, th), w, UP)
        _lattice(b, (-half + w / 2, sx * half, th), (half - w / 2, sx * half, th), w, UP)
    for sx in (-1, 1):
        for sy in (-1, 1):
            c = Vector((sx * half, sy * half, th))
            b.box("truss", c, (w + 0.06, w + 0.06, w + 0.06), bevel=0.02, segments=1)
            # chain hoist and the cable up into the dark
            b.box("fixture", c + Vector((0, 0, 0.5)), (0.2, 0.26, 0.34), bevel=0.03, segments=1)
            b.tube("rail", c + Vector((0, 0, w / 2)), c + Vector((0, 0, 12)), 0.012, segments=5)
    for i in range(6):
        p = -half + 0.9 + i * (2 * half - 1.8) / 5
        for sx in (-1, 1):
            for (x, y) in ((sx * half, p), (p, sx * half)):
                _fixture(b, Vector((x, y, th - w / 2)), Vector((x * 0.25, y * 0.25, 1.2)))


def _walls(b, a):
    far = a["stands_inner"] + a["rows"] * a["row_depth"] + 1.0
    hgt = a["rows"] * a["row_rise"] + 8
    for side in range(4):
        ang = side * math.pi / 2
        x, y = -math.sin(ang) * far, math.cos(ang) * far
        b.box("wall", (x, y, hgt / 2), (2 * far + 1, 0.4, hgt), rot_z=ang)


def _ringside(b, s, a):
    """Outside the barricade: the commentary desk on one side and the timekeeper's table, with
    the ring bell, on the other."""
    x = (s["barricade_half"] + a["stands_inner"]) / 2 + 0.1
    # commentary desk: monitors facing the commentators, who sit with their backs to the stands
    c = Vector((-x, 1.4, 0))
    b.box("desk", c + UP * 0.37, (0.75, 2.6, 0.74), bevel=0.02, segments=1)
    b.box("desk_top", c + UP * 0.755, (0.85, 2.7, 0.03), bevel=0.01, segments=1)
    b.box("led_pink", c + Vector((0.38, 0, 0.42)), (0.012, 2.3, 0.05))
    for dy in (-0.75, 0.0, 0.75):
        m = c + Vector((0.12, dy, 0.77))
        b.box("fixture", m + UP * 0.02, (0.2, 0.3, 0.03))
        tilt = Matrix.Rotation(math.radians(-18), 4, "Y")
        b.box("fixture", m + UP * 0.2, (0.03, 0.5, 0.33), basis=tilt, bevel=0.008, segments=1)
        b.box("monitor", m + UP * 0.2 + tilt @ Vector((-0.017, 0, 0)), (0.004, 0.45, 0.28), basis=tilt)
    for dy in (-0.75, 0.75):
        _seat(b, c + Vector((-0.75, dy, 0)), 0.0)
    # timekeeper's table and the bell on its block
    c = Vector((x, -1.6, 0))
    b.box("desk", c + UP * 0.36, (0.6, 1.3, 0.72), bevel=0.02, segments=1)
    b.box("desk_top", c + UP * 0.735, (0.68, 1.4, 0.03), bevel=0.01, segments=1)
    b.box("table_wood", c + Vector((0, 0.25, 0.775)), (0.3, 0.3, 0.05), bevel=0.008, segments=1)
    b.cylinder("brass", c + Vector((0, 0.25, 0.8)), 0.035, 0.115, segments=20, radius2=0.085)
    b.ball("brass", c + Vector((0, 0.25, 0.835)), 0.085, segments=14)
    b.cylinder("fixture", c + Vector((0, 0.25, 0.9)), 0.03, 0.016, segments=8)
    b.tube("table_wood", c + Vector((0.0, -0.12, 0.765)), c + Vector((0.0, -0.4, 0.765)), 0.014, segments=8)
    b.box("fixture", c + Vector((0.0, -0.44, 0.775)), (0.07, 0.06, 0.045), bevel=0.01, segments=1)
    _seat(b, c + Vector((0.7, 0, 0)), math.pi)


def _seat(b, at, turn):
    """A plain chair facing +x (turned by `turn` about z)."""
    rot = Matrix.Rotation(turn, 4, "Z")
    b.box("fixture", at + rot @ Vector((0, 0, 0.45)), (0.42, 0.42, 0.04), basis=rot, bevel=0.01, segments=1)
    b.box("fixture", at + rot @ Vector((-0.2, 0, 0.72)), (0.04, 0.42, 0.34), basis=rot, bevel=0.01, segments=1)
    for dx in (-0.18, 0.18):
        for dy in (-0.18, 0.18):
            b.tube("rail", at + rot @ Vector((dx, dy, 0)), at + rot @ Vector((dx, dy, 0.44)), 0.012, segments=5)


MATS["table_wood"] = dict(color=(0.4, 0.26, 0.14), rough=0.6)


def build_arena():
    s = load_spec()
    a = s["arena"]
    b = Builder("arena")
    _tiers(b, a)
    _ribbon(b, a)
    _stage(b, a, s)
    _truss(b, a)
    _walls(b, a)
    _ringside(b, s, a)
    return [b.finish(), _screen(a)]
