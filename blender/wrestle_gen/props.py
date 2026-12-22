"""Ringside props: a steel folding chair, and a folding table with the pieces that it breaks into."""
import math

import numpy as np
from mathutils import Matrix, Vector

from .artwork import SEAT, SIGNS, spot
from .solids import Builder, MATS, _grid

MATS.update({
    "chair_metal": dict(color=(0.60, 0.61, 0.64), rough=0.28, metal=1.0),
    "chair_seat": dict(color=SEAT, rough=0.42),
    "chair_print": dict(color=(1.0, 1.0, 1.0), rough=0.42),
    "chair_rubber": dict(color=(0.025, 0.025, 0.028), rough=0.8),
    "table_top": dict(color=(1.0, 1.0, 1.0), rough=0.34),
    "table_edge": dict(color=(0.030, 0.028, 0.030), rough=0.5),
    "table_under": dict(color=(0.13, 0.085, 0.050), rough=0.85),
    "table_break": dict(color=(0.74, 0.55, 0.33), rough=0.9),
    "table_legs": dict(color=(0.055, 0.055, 0.062), rough=0.38),
})

TABLE_W, TABLE_D, TABLE_H, TOP_T = 1.8, 0.75, 0.74, 0.035
LEG_X, LEG_Y = 0.7, 0.3          # where the table's legs stand
X, Y, UP = Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1))


# ------------------------------------------------------------------ the chair

def _rounded_outline(half_x, half_y, radius, corner=7, along=10):
    """Points round a rectangle with rounded corners, counter-clockwise; the same number for any size. The sides have
    points of their own, so that they can be bent."""
    out = []
    for k, (sx, sy) in enumerate(((1, 1), (-1, 1), (-1, -1), (1, -1))):
        turn = np.linspace(0, math.pi / 2, corner) + k * math.pi / 2
        out.append(np.stack([sx * (half_x - radius) + radius * np.cos(turn), sy * (half_y - radius) + radius * np.sin(turn)], 1))
    share = np.linspace(0, 1, along + 1)[1:-1, None]
    return np.concatenate([p for a, b in zip(out, out[1:] + out[:1]) for p in (a, a[-1] + (b[0] - a[-1]) * share)])


def _pressed(b, mat, place, wide, deep, bend=0.0, radius=0.045, under=True, hole=None):
    """A pan pressed from sheet steel, in the local xy plane of `place`: a rolled rim, a dish inside it, and the edges
    turned under. `bend` curves it across, in 1/metres. Without `under` it ends at its widest, for two that are
    welded back to back. A `hole` (width, height) in the dish leaves room for a print."""
    # (inwards from the edge, height, wear): round the rim and down into the dish
    profile = [(0.0, -0.002, 0.5), (0.0015, 0.004, 0.9), (0.006, 0.0078, 1.0), (0.013, 0.0088, 0.8), (0.024, 0.0088, 0.5), (0.030, 0.0075, 0.5),
               (0.035, 0.0040, 0.2), (0.041, 0.0020, 0.0), (0.050, 0.0014, 0.0)]
    if under:
        profile = [(0.016, -0.0115, 0.3), (0.007, -0.0112, 0.4), (0.002, -0.008, 0.6)] + profile
    outlines = [_rounded_outline(wide / 2 - q, deep / 2 - q, max(radius - q * 0.6, 0.006)) for q, _, _ in profile]
    rings = [np.column_stack([o, np.full(len(o), z), np.full(len(o), worn)]) for o, (_, z, worn) in zip(outlines, profile)]
    # and on to the middle, on both sides
    middle = [0.72, 0.42, 0.16, 0.002]
    inside = [rings[-1] * [t, t, 1, 0] for t in middle]
    if hole:
        o = _rounded_outline(hole[0] / 2, hole[1] / 2, 0.001)
        inside = [np.column_stack([o, np.full(len(o), profile[-1][1]), np.zeros(len(o))])]
    rings = ([rings[0] * [t, t, 1, 0] for t in middle[::-1]] if under else []) + rings + inside
    grid = np.stack(rings, 1)
    grid = np.concatenate([grid, grid[:1]])
    p = grid[..., :3].copy()
    p[..., 2] += bend * p[..., 0] ** 2
    around, inwards = np.gradient(np.concatenate([p[-2:-1], p, p[1:2]]), axis=0)[1:-1], np.gradient(p, axis=1)
    n = np.cross(around, inwards)
    n /= np.maximum(np.linalg.norm(n, axis=-1, keepdims=True), 1e-12)
    flat = p.reshape(-1, 3)
    b.add(mat, (flat, n.reshape(-1, 3), flat[:, :2].copy(), grid[..., 3].ravel(), _grid(*p.shape[:2])), place)


def _strap(b, mat, a, c, side, wide=0.022, thick=0.003):
    """A flat steel link between two rivets, in the plane of one side of the chair."""
    a, c = Vector(a), Vector(c)
    way = (c - a).normalized()
    turn = np.linspace(-math.pi / 2, math.pi / 2, 7)
    r, long = wide / 2, (c - a).length
    outline = [(long + r * math.cos(t), r * math.sin(t)) for t in turn] + [(-r * math.cos(t), -r * math.sin(t)) for t in turn]
    frame = Matrix((way, (X * side).cross(way), X * side)).transposed().to_4x4()
    b.prism(mat, outline, a, frame, thick, bevel=0.0008)


def _rivet(b, at, side, radius=0.0075):
    b.turn("chair_metal", [(radius, 0.0), (radius, 0.0012), (radius * 0.72, 0.0036), (0.0, 0.0044)], at, tuple(X * side), segments=12)


def build_chair():
    """Origin at the floor under the chair's centre; seat faces -Y (forward).

    One tube runs from each front foot up through the hinge of the seat and over the backrest; the rear legs are a hoop
    that crosses it under the seat. The seat and the back are pressed steel.
    """
    b = Builder("chair")
    seat_h, half, tube = 0.46, 0.2, 0.0115
    knee, top = Vector((0, 0.13, seat_h + 0.01)), Vector((0, 0.205, 0.892))
    b.pipe("chair_metal", [(-half, -0.2, 0.014), (-half, knee.y, knee.z), (-half, top.y, top.z), (half, top.y, top.z), (half, knee.y, knee.z),
                           (half, -0.2, 0.014)], tube, segments=12, bend=0.055, steps=6)
    inner = half - 0.027
    b.pipe("chair_metal", [(-inner, 0.23, 0.014), (-inner, -0.135, seat_h - 0.028), (inner, -0.135, seat_h - 0.028), (inner, 0.23, 0.014)], tube,
           segments=12, bend=0.045, steps=5)
    # braces between the legs, flattened where they are welded on
    front, back = 0.33, 0.29
    b.tube("chair_metal", (-half, -0.2 + front * front, 0.014 + 0.456 * front), (half, -0.2 + front * front, 0.014 + 0.456 * front), 0.008, segments=10)
    b.tube("chair_metal", (-inner, 0.23 - 0.365 * back, 0.014 + 0.418 * back), (inner, 0.23 - 0.365 * back, 0.014 + 0.418 * back), 0.008, segments=10)
    for sx in (-1, 1):
        x, xr = sx * half, sx * inner
        for y, xx, lean in ((-0.2, x, 0.72), (0.23, xr, -0.87)):
            # rubber feet, along the legs
            way = Vector((0, lean, 1)).normalized()
            b.turn("chair_rubber", [(0.0, -0.003), (0.0175, -0.003), (0.0185, 0.002), (0.0165, 0.022), (0.0150, 0.032), (0.0118, 0.034)],
                   Vector((xx, y, 0.006)), tuple(way), segments=14)
        # the link that locks the seat, with a rivet at each end, and the seat's own hinge
        a, c = Vector((sx * (inner + 0.0135), 0.055, seat_h - 0.004)), Vector((sx * (inner + 0.0135), 0.018, seat_h - 0.190))
        _strap(b, "chair_metal", a, c, sx)
        for at in (a, c):
            _rivet(b, at + X * sx * 0.003, sx, 0.0070)
        _rivet(b, Vector((x + sx * tube * 0.9, knee.y, knee.z)), sx, 0.0085)
        # the bracket that carries the seat
        b.box("chair_metal", (sx * (half - 0.0145), 0.035, seat_h - 0.010), (0.004, 0.24, 0.026), bevel=0.0012, segments=1)
    tilt = Matrix.Rotation(math.radians(2.5), 4, "X")
    _pressed(b, "chair_seat", Matrix.Translation((0, -0.02, seat_h + 0.004)) @ tilt, 2 * half - 0.034, 0.385, bend=-0.10)
    # The back leans with the tubes and curves round whoever sits on the chair. Local x runs to the sitter's left
    # and y up; its hollow side faces forward.
    lean = math.atan2(top.y - knee.y, top.z - knee.z)
    up = Vector((0, math.sin(lean), math.cos(lean)))
    middle = Vector((0, knee.y + (0.745 - knee.z) * math.tan(lean) + 0.012, 0.745))
    for facing, x_way in ((-1, X), (1, -X)):
        out = Vector((0, facing * math.cos(lean), -facing * math.sin(lean)))
        frame = Matrix.Translation(middle + out * 0.002) @ Matrix((x_way, up, x_way.cross(up))).transposed().to_4x4()
        # The house's name on it, front and back. It takes the place of the steel, which would show through it from afar,
        # where the engine draws both with fewer points.
        wide, tall = SIGNS["chair"][4:]
        _pressed(b, "chair_seat", frame, 2 * half - 0.026, 0.215, bend=-0.35 * facing, under=False, hole=(wide - 0.006, tall - 0.006))
        s, t = np.meshgrid(np.linspace(0, 1, 11), np.linspace(0, 1, 2), indexing="ij")
        x = (s - 0.5) * wide
        with b.moved(frame):
            b.sheet("chair_print", np.stack([x, (t - 0.5) * tall, 0.0017 - 0.35 * facing * x ** 2], -1), art=spot("chair", s.ravel(), t.ravel()))
    return b.finish()


# ------------------------------------------------------------------ the table

def _slabs():
    """The table top as a 3 x 2 grid of slabs with jagged breaks between them. Each is a list of ((x, y), broken): the
    points round it, counter-clockwise, and whether the edge that follows is a break. Neighbours share their breaks."""
    xs = [-TABLE_W / 2, -0.28, 0.33, TABLE_W / 2]
    ys = [-TABLE_D / 2, 0.04, TABLE_D / 2]
    # grid nodes, the inner ones knocked off the straight lines
    node = {(i, j): Vector((xs[i] + (0.05 if (i, j) == (1, 1) else -0.04 if (i, j) == (2, 1) else 0.0), ys[j]))
            for i in range(4) for j in range(3)}

    def edge(a, b):
        """The way from node a up to node b; inner edges zig-zag."""
        if (a[0] == b[0] and a[0] in (0, 3)) or (a[1] == b[1] and a[1] in (0, 2)):
            return [(node[a], False)]
        lo, hi = (a, b) if a < b else (b, a)
        d = node[hi] - node[lo]
        n = Vector((-d.y, d.x)).normalized()
        rng = np.random.default_rng(lo[0] * 7 + lo[1] * 3 + hi[0] * 5 + hi[1])
        count = max(6, int(d.length / 0.045))
        # wood splits along the grain, which runs the table's length: long teeth across it, shallow steps along it
        deep = 0.050 if abs(d.y) > abs(d.x) else 0.016
        t = (np.arange(1, count) + rng.uniform(-0.28, 0.28, count - 1)) / count
        sway = rng.uniform(0.35, 1.0, count - 1) * np.where(np.arange(count - 1) % 2, 1, -1) * deep
        points = [node[lo] + d * float(u) + n * float(v) for u, v in zip(t, sway)]
        return [(node[a], True)] + [(p, True) for p in (points if lo == a else points[::-1])]

    out = []
    for i in range(3):
        for j in range(2):
            corners = [(i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1)]
            out.append([((p.x, p.y), broken) for a, b in zip(corners, corners[1:] + corners[:1]) for p, broken in edge(a, b)])
    return out


def _printed(points):
    """Where places on the table top are in its picture."""
    p = np.asarray(points, float)
    return np.stack([p[:, 0] / TABLE_W + 0.5, p[:, 1] / TABLE_D + 0.5], -1)


def _leg_frame(b, sx):
    """One folding leg assembly: a hoop of tube under the end of the table, feet, and the brace
    that locks it open."""
    x = sx * LEG_X
    top = TABLE_H - TOP_T / 2 - 0.014
    b.pipe("table_legs", [(x, -LEG_Y, 0.014), (x, -LEG_Y, top), (x, LEG_Y, top), (x, LEG_Y, 0.014)], 0.0135, segments=12, bend=0.05, steps=5)
    b.tube("table_legs", (x, -LEG_Y, 0.2), (x, LEG_Y, 0.2), 0.010, segments=10)
    for sy in (-1, 1):
        b.turn("chair_rubber", [(0.0, 0.0), (0.020, 0.0), (0.0205, 0.004), (0.0175, 0.030), (0.0140, 0.033)], (x, sy * LEG_Y, 0.0), segments=14)
        # plates that hold the hinge
        b.box("table_legs", (x, sy * 0.18, top + 0.010), (0.075, 0.045, 0.004), bevel=0.0012, segments=1)
        for dx in (-0.026, 0.026):
            b.turn("chair_metal", [(0.006, 0.0), (0.005, 0.0025), (0.0, 0.0035)], (x + dx, sy * 0.18, top + 0.008), (0, 0, -1), segments=8)
    # a forked brace, and the ring that slides over its joint
    joint = Vector((x - sx * 0.165, 0.0, top - 0.215))
    for sy in (-1, 1):
        b.pipe("table_legs", [(x, sy * 0.10, 0.2), (x - sx * 0.03, sy * 0.10, 0.235), tuple(joint)], 0.0065, segments=8, bend=0.03)
    b.tube("table_legs", tuple(joint), (x - sx * 0.33, 0.0, top), 0.0085, segments=10)
    way = (Vector((x - sx * 0.33, 0.0, top)) - joint).normalized()
    b.tube("chair_metal", tuple(joint - way * 0.012), tuple(joint + way * 0.026), 0.0125, segments=14, rim=0.002)


def _whole_table():
    t = Builder("table")
    z1 = TABLE_H + TOP_T / 2
    half_x, half_y = TABLE_W / 2 - 0.004, TABLE_D / 2 - 0.004
    t.box("table_edge", (0, 0, TABLE_H), (TABLE_W, TABLE_D, TOP_T), bevel=0.007, segments=3)
    t.panel("table_top", (-half_x + 0.004, -half_y + 0.004, z1 + 0.0006), X * 2 * (half_x - 0.004), Y * 2 * (half_y - 0.004), nu=2, nv=2,
            art=(0.0045, 0.011, 0.9955, 0.989))
    t.panel("table_under", (-half_x + 0.01, half_y - 0.01, TABLE_H - TOP_T / 2 - 0.0006), X * 2 * (half_x - 0.01), -Y * 2 * (half_y - 0.01), open_=0.5)
    # a steel frame under it
    for sy in (-1, 1):
        t.box("table_legs", (0, sy * (TABLE_D / 2 - 0.045), TABLE_H - TOP_T / 2 - 0.017), (TABLE_W - 0.12, 0.022, 0.034), bevel=0.003, segments=1)
    for sx in (-1, 1):
        t.box("table_legs", (sx * (TABLE_W / 2 - 0.07), 0, TABLE_H - TOP_T / 2 - 0.017), (0.022, TABLE_D - 0.11, 0.034), bevel=0.003, segments=1)
        _leg_frame(t, sx)
    return t


def _slab(n, outline):
    """One broken piece of the top: the printed skin, a pale core whose fibres stick out of the break, and what is left
    of the edging."""
    p = Builder(f"table_piece_{n}")
    rng = np.random.default_rng(40 + n)
    z0, z1 = TABLE_H - TOP_T / 2, TABLE_H + TOP_T / 2
    points = [q for q, _ in outline]
    p.prism("table_break", points, (0, 0, z0 + 0.001), Matrix.Identity(4), TOP_T - 0.002)
    skin = [Vector((*q, z1)) for q in points]
    p.polygon("table_top", skin, art=_printed(points))
    p.polygon("table_under", [Vector((*q, z0)) for q in points], flip=True, open_=0.7)
    for (a, broken), (c, _) in zip(outline, outline[1:] + outline[:1]):
        a, c = Vector(a), Vector(c)
        way = c - a
        out = Vector((way.y, -way.x)).normalized()
        if not broken:
            mid = (a + c) / 2
            size = (way.length, 0.006, TOP_T) if abs(way.x) > abs(way.y) else (0.006, way.length, TOP_T)
            p.box("table_edge", (mid.x, mid.y, TABLE_H), size, bevel=0.0025, segments=2)
            continue
        # splinters along the grain
        for _ in range(3):
            at = a + way * float(rng.uniform(0.1, 0.9))
            grain = Vector((1.0 if out.x > 0 else -1.0, float(rng.uniform(-0.16, 0.16)))).normalized()
            if grain.dot(out) < 0.15:
                continue
            long, wide = float(rng.uniform(0.012, 0.050)), float(rng.uniform(0.0020, 0.0045))
            side = Vector((-grain.y, grain.x)) * wide
            root = at - grain * 0.012
            low = float(rng.uniform(0.003, TOP_T - 0.010))
            p.prism("table_break", [tuple(root - side), tuple(at + grain * long), tuple(root + side)], (0, 0, z0 + low), Matrix.Identity(4),
                    float(rng.uniform(0.002, 0.006)))
    return p


def build_table():
    """The table, and the 'table_piece_N' that take its place when someone goes through it: the top snaps into six jagged
    slabs, and the two leg assemblies come away."""
    objs = [_whole_table().finish()]
    pieces = [_slab(n, outline) for n, outline in enumerate(_slabs())]
    for sx in (-1, 1):
        p = Builder(f"table_piece_{len(pieces)}")
        _leg_frame(p, sx)
        pieces.append(p)
    for p in pieces:
        ob = p.finish()
        # each piece pivots around its own centre so physics spins it naturally
        _origin_to_center(ob)
        objs.append(ob)
    return objs


def _origin_to_center(ob):
    me = ob.data
    if not me.vertices:
        return
    centre = sum((v.co for v in me.vertices), Vector()) / len(me.vertices)
    for v in me.vertices:
        v.co -= centre
    ob.location = centre


def build_props():
    return [build_chair()] + build_table()
