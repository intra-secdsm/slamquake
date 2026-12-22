"""Garments with a mesh of their own: boots, knee and elbow pads, wristbands (and the shirt of shirt.py).

Each is wrapped round the body: rings of rays find the skin, the hollows are bridged the way leather or
cloth would, and thickness is added on top. The same rings measured on each of physique.py's builds
give the garment's blend shapes, so it always fits. Vertex data is body.py's, so that the painted
designs of a wrestler's gear land in the same place as on the skin, except for
  UV2 = metres round the garment (from the middle of its front, outwards) and along it
  UV3 = (part, finish): see body.PARTS and FINISH
Laces and eyelets keep the height of their row in UV2.y; the shader drops the rows above the boot's top.
"""
from functools import cache

import numpy as np

from . import body, human, physique, rig, shirt
from .physique import ramp, span

FINISH = {"leather": 0, "cloth": 1, "rubber": 2, "cord": 3, "metal": 4, "lining": 5, "collar": 6, "button": 7}
FITTED = ("heavy", "slim", "muscle", "fem")         # the builds that change arms and legs
BOOT_TOP = 0.40                                     # as modelled; blend shapes take it from 0.18 to 0.50
BOOT_HIGH = 0.50
TOPS = {"boot_low": 0.18, "boot_short": 0.34, "boot_tall": 0.45, "boot_high": BOOT_HIGH}       # closest round the calf's bulge
# A shorter or taller shaft lies round another part of the calf, to which these builds add another amount. Such shapes
# hold the difference; the game gives them the product of the two weights.
CROSSED = {f"{build}_{top}": (build, top) for build in ("heavy", "muscle") for top in TOPS}
BOOT_BEND = 0.13                                    # the shaft above this stretches, the foot doesn't


# ------------------------------------------------------------------ measuring the body

@cache
def _left():
    """The left half's faces, without the insides of mouth and nose."""
    m, co = human.load(), physique.base()
    keep = (co[m.faces][:, :, 0] > -1e-4).all(1) & ~m.hidden[m.faces].any(1)
    return m.faces[keep]


@cache
def _tree(shape):
    from mathutils.bvhtree import BVHTree
    co = physique.base() if shape is None else physique.shapes()[shape]
    return BVHTree.FromPolygons(co.tolist(), _left().tolist())


def _hull(points):
    """Convex hull of (N, 2) points, counter-clockwise."""
    p = sorted(map(tuple, points))
    def half(seq):
        out = []
        for q in seq:
            while len(out) > 1 and (out[-1][0] - out[-2][0]) * (q[1] - out[-2][1]) - (out[-1][1] - out[-2][1]) * (q[0] - out[-2][0]) <= 0:
                out.pop()
            out.append(q)
        return out[:-1]
    return np.array(half(p) + half(p[::-1]))


def _reach(hull, angles):
    """How far a convex outline round the origin reaches in each direction."""
    a, b = hull, np.roll(hull, -1, 0)
    d = np.stack([np.cos(angles), np.sin(angles)], 1)
    e = b - a
    cross = lambda p, q: p[..., 0] * q[..., 1] - p[..., 1] * q[..., 0]          # noqa: E731
    den = cross(d[:, None], e[None])
    with np.errstate(divide="ignore", invalid="ignore"):
        t = cross(a[None], e[None]) / den
        s = cross(a[None], d[:, None]) / den
    t = np.where((np.abs(den) > 1e-12) & (s >= -1e-9) & (s <= 1 + 1e-9) & (t > 0), t, np.nan)
    return np.nanmax(t, axis=1)


class Rings:
    """Rings of rays round a left limb. Each ring has a centre and two directions, `out` (away from the
    other limb) and `front`; its angles run from the back, over the outer side, to the front and on."""

    def __init__(self, centre, out, front, columns, far=0.16, crowd=0.0):       # `far`: where the rays start, outside any limb
        self.centre, self.out, self.front = (np.asarray(v, np.float64) for v in (centre, out, front))
        self.rows, self.columns, self.far = len(self.centre), columns, far
        # -pi..pi from the front; `crowd` moves columns towards it
        t = (np.arange(columns) / columns) * 2 - 1
        self.angle = np.pi * (t - crowd * np.sin(np.pi * t) / np.pi)
        self.way = self.front[:, None] * np.cos(self.angle)[None, :, None] + self.out[:, None] * np.sin(self.angle)[None, :, None]

    def measure(self, shape=None):
        """Distances to the skin: (rows, columns), with hollows bridged."""
        cast = _tree(shape).ray_cast
        fan = np.radians(np.arange(0, 360, 5.0))
        out = np.empty((self.rows, self.columns))
        for r in range(self.rows):
            c, u, v = self.centre[r], self.front[r], self.out[r]
            hits = []
            for a in fan:
                w = u * np.cos(a) + v * np.sin(a)
                hit = cast((c + w * self.far).tolist(), (-w).tolist(), self.far)
                if hit[0] is not None:
                    d = self.far - hit[3]
                    hits.append((d * np.cos(a), d * np.sin(a)))
            out[r] = _reach(_hull(hits), self.angle)
        return out

    def place(self, radius):
        return self.centre[:, None] + self.way * radius[..., None]


def _ease(v, passes, axis=0, wrap=False):
    """Smoothing along one axis of a grid; the ends stay unless it wraps round."""
    v = np.moveaxis(np.array(v, np.float64), axis, 0)
    for _ in range(passes):
        if wrap:
            v = 0.5 * v + 0.25 * (np.roll(v, 1, 0) + np.roll(v, -1, 0))
        else:
            v[1:-1] = 0.5 * v[1:-1] + 0.25 * (v[:-2] + v[2:])
    return np.moveaxis(v, 0, axis)


def _arc(p):
    """Metres round each ring from its front (angle 0), and along the rows from the first one."""
    step = np.linalg.norm(p - np.roll(p, 1, 1), axis=2)
    front = p.shape[1] // 2
    s = np.cumsum(step, 1)
    s -= s[:, front:front + 1]
    along = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=2).mean(1))])
    return s, np.repeat(along[:, None], p.shape[1], 1), step[:, 0]


# ------------------------------------------------------------------ collecting pieces

class Garment:
    """Pieces of one part on the left side, each given as positions on the neutral body and on the builds. A `low` one
    is for slower hardware."""

    def __init__(self, part, low=False):
        self.part, self.low, self.pieces, self.count = part, low, [], 0

    def add(self, co, shapes, faces, uv, finish):
        """`uv` per vertex (N, 2) or per face corner (F, 4, 2)."""
        co = np.asarray(co, np.float64).reshape(-1, 3)
        shapes = {k: np.asarray(v, np.float64).reshape(-1, 3) for k, v in shapes.items()}
        for name in CROSSED.keys() & shapes.keys():
            build, top = CROSSED[name]
            shapes[name] = shapes[name] - (shapes[build] - co) - (shapes[top] - co)
        faces = np.asarray(faces, np.int64)
        uv = np.asarray(uv, np.float64)
        corner = uv if uv.ndim == 3 else uv[faces]
        self.pieces.append((co, shapes, faces + self.count, corner, FINISH[finish]))
        self.count += len(co)

    def tube(self, make, finish, rows, columns, along=0.0, flip=False):
        """A closed grid of rings: `make(shape)` returns its positions (rows, columns, 3)."""
        if self.low:
            # every other ring and column; the rims stay as sharp as they are
            r = np.unique([0, *range(1, rows - 1, 2), rows - 2, rows - 1]) if rows > 8 else np.arange(rows)
            c, fine = np.arange(0, columns, 2), make
            make = lambda shape: fine(shape)[r][:, c]                              # noqa: E731
            rows, columns = len(r), len(c)
        p = make(None)
        s, t, last = _arc(p)
        i = np.arange(rows * columns).reshape(rows, columns)
        j = np.roll(i, -1, 1)
        faces = np.stack([i[:-1], j[:-1], j[1:], i[1:]], -1).reshape(-1, 4)
        su = np.concatenate([s, (s[:, -1] + last)[:, None]], 1)
        tu = np.concatenate([t, t[:, :1]], 1) + along
        g = np.stack([su, tu], -1)
        corner = np.stack([g[:-1, :-1], g[:-1, 1:], g[1:, 1:], g[1:, :-1]], 2).reshape(-1, 4, 2)
        if not flip:        # as built, the rows run down the limb and the faces look inwards
            faces, corner = faces[:, ::-1], corner[:, ::-1]
        self.add(p, {k: make(k) for k in self.shapes()}, faces, corner, finish)

    def shapes(self):
        return FITTED + ((*TOPS, *CROSSED) if self.part == "boots" else ())

    def build(self, armature, name=None):
        co = np.concatenate([p[0] for p in self.pieces])
        faces = np.concatenate([p[2] for p in self.pieces])
        corner = np.concatenate([p[3] for p in self.pieces]).reshape(-1, 2)
        finish = np.concatenate([np.full(len(p[0]), p[4]) for p in self.pieces])
        shapes = {k: np.concatenate([p[1].get(k, p[0]) for p in self.pieces]) for k in self.shapes()}
        weights = _weights(co)
        # the right side is the mirror image
        n = len(co)
        flip = np.array((-1.0, 1, 1))
        both = lambda v: np.concatenate([v, v * flip])                           # noqa: E731
        swap = lambda b: b[:-1] + {"L": "R", "R": "L"}[b[-1]] if b[-2:] in (".L", ".R") else b      # noqa: E731
        weights = {b: np.concatenate([w, weights.get(swap(b), np.zeros(n))]) for b, w in weights.items()} | {
            swap(b): np.concatenate([weights.get(swap(b), np.zeros(n)), w]) for b, w in weights.items()}
        faces = np.concatenate([faces, faces[:, ::-1] + n])
        corner = np.concatenate([corner, corner.reshape(-1, 4, 2)[:, ::-1].reshape(-1, 2)])
        co = both(co)
        uv0, uv1, region = body.paint_coordinates(co, weights)
        # a garment never fades out at a joint
        arm = self.part in ("elbowpads", "wristbands")
        region = np.zeros_like(region)
        region[:, 0 if arm else 1] = 1.0
        part = np.stack([np.full(2 * n, body.PARTS[self.part]), np.tile(finish, 2)], 1)
        ob = body.make(name or self.part, co, faces, armature, weights, {k: both(v) for k, v in shapes.items()},
                       [uv0, uv1, corner, part], region, self.part)
        return ob


def _weights(co):
    """Skin weights of the nearest skin."""
    m, base, w = human.load(), physique.base(), body.skin_weights()
    tree, faces = _tree(None), _left()
    names = list(w)
    table = np.stack([w[b] for b in names], 1)
    out = np.empty((len(co), len(names)))
    for i, p in enumerate(co.tolist()):
        hit, _, f, _ = tree.find_nearest(p)
        q = faces[f]
        d = np.linalg.norm(base[q] - np.array(hit), axis=1)
        k = 1 / np.maximum(d, 1e-5) ** 2
        out[i] = k @ table[q] / k.sum()
    out = body.limit(out)
    return {b: out[:, i] for i, b in enumerate(names) if (out[:, i] > 0).any()}


def _grid(p, r, c):
    """Positions on a lofted grid (rows, columns, 3) at fractional row and column."""
    rows, columns = p.shape[:2]
    r = np.clip(np.asarray(r, np.float64), 0, rows - 1.001)
    c = np.asarray(c, np.float64) % columns
    i, j = r.astype(int), c.astype(int)
    a, b = (r - i)[..., None], (c - j)[..., None]
    k = (j + 1) % columns
    return (p[i, j] * (1 - a) + p[i + 1, j] * a) * (1 - b) + (p[i, k] * (1 - a) + p[i + 1, k] * a) * b


def _normal(p, r, c):
    e = 0.35
    du = _grid(p, r, np.asarray(c) + e) - _grid(p, r, np.asarray(c) - e)
    dv = _grid(p, np.asarray(r) + e, c) - _grid(p, np.asarray(r) - e, c)
    n = np.cross(dv, du)
    return n / np.linalg.norm(n, axis=-1, keepdims=True)


def _tube_along(path, up, wide, thick, sides=6):
    """A flattened cord along a path (P, 3), `up` its flat side's normal: (P * sides, 3) and faces."""
    path = np.asarray(path)
    along = np.gradient(path, axis=0)
    along /= np.linalg.norm(along, axis=1, keepdims=True)
    side = np.cross(up, along)
    side /= np.linalg.norm(side, axis=1, keepdims=True)
    top = np.cross(along, side)
    a = np.arange(sides) / sides * 2 * np.pi + (np.pi / 2 if sides % 2 else 0)
    p = path[:, None] + side[:, None] * (wide * np.cos(a))[None, :, None] + top[:, None] * (thick * np.sin(a))[None, :, None]
    i = np.arange(len(path) * sides).reshape(len(path), sides)
    j = np.roll(i, -1, 1)
    return p.reshape(-1, 3), np.stack([i[:-1], j[:-1], j[1:], i[1:]], -1).reshape(-1, 4)


# ------------------------------------------------------------------ boots

# The boot's front and back lines (y, z) below the shaft, ring by ring from the ankle to the toes.
INSTEP = ((-0.034, 0.128), (-0.040, 0.117), (-0.047, 0.107), (-0.055, 0.098), (-0.064, 0.090), (-0.075, 0.083), (-0.088, 0.076),
          (-0.102, 0.069), (-0.116, 0.062), (-0.130, 0.056), (-0.144, 0.050), (-0.157, 0.045), (-0.168, 0.040))
HEEL = ((0.069, 0.122), (0.072, 0.104), (0.076, 0.084), (0.077, 0.062), (0.074, 0.038), (0.062, 0.012), (0.036, -0.002),
        (0.004, -0.002), (-0.030, -0.002), (-0.064, -0.002), (-0.098, -0.002), (-0.130, -0.002), (-0.156, -0.002))
SHAFT_ROWS, BOOT_COLUMNS = 20, 44
TOE_TIP, TOE_ROWS = -0.2035, 7
SOLE = 0.017                    # the upper stands on it


def _shaft_lines(z):
    """Where the shaft's middle lies at a height: (x, y front, y back)."""
    at = (0.12, 0.18, 0.25, 0.32, 0.40, 0.50)
    return (np.interp(z, at, (0.143, 0.144, 0.144, 0.141, 0.140, 0.132)), np.interp(z, at, (-0.031, -0.017, -0.019, -0.028, -0.040, -0.060)),
            np.interp(z, at, (0.065, 0.072, 0.082, 0.092, 0.096, 0.062)))


@cache
def _boot_rings(top):
    f = np.linspace(1, 0, SHAFT_ROWS)
    z = BOOT_BEND + 0.004 + f * (top - BOOT_BEND - 0.004)
    x, front, back = _shaft_lines(z)
    F = np.concatenate([np.stack([front, z], 1), INSTEP])
    B = np.concatenate([np.stack([back, z], 1), HEEL])
    mid = (F + B) / 2
    cx = np.concatenate([x, np.interp(mid[SHAFT_ROWS:, 0], (-0.162, -0.12, -0.06, 0.0, 0.03), (0.165, 0.168, 0.162, 0.150, 0.144))])
    way = F - B
    way /= np.linalg.norm(way, axis=1, keepdims=True)
    rows = len(F)
    centre = np.stack([cx, mid[:, 0], mid[:, 1]], 1)
    front3 = np.stack([np.zeros(rows), way[:, 0], way[:, 1]], 1)
    return Rings(centre, np.tile((1.0, 0, 0), (rows, 1)), front3, BOOT_COLUMNS, crowd=0.38)


@cache
def _boot_skin(shape, top):
    """The boot's upper from its top edge to the tip of the toes: (rows, columns, 3)."""
    rings = _boot_rings(top)
    calf = rings.measure(shape)
    r = _ease(calf, 3)
    r = _ease(r, 2, 1, True)
    a = np.abs(rings.angle)
    row = np.arange(rings.rows)[:, None]
    # smoothing takes off the fullest part of a calf, which has to go through the top
    r = np.maximum(r, calf - 0.001 - 0.004 * ramp((row - 3) / 4))
    foot = np.clip((row - SHAFT_ROWS) / (rings.rows - SHAFT_ROWS), 0, 1)
    # leather, a padded roll at the top, and room above the toes
    thick = 0.0054 + 0.0036 * np.exp(-0.5 * ((row - 1.6) / 1.1) ** 2)
    thick = thick + 0.0180 * ramp((foot - 0.30) / 0.70) * np.cos(np.clip(a, 0, np.pi / 2)) ** 1.2
    # it creases where the ankle bends
    bend = np.exp(-0.5 * ((row - SHAFT_ROWS - 1.2) / 3.4) ** 2) * ramp((1.9 - a) / 1.0)
    thick = thick + 0.0026 * bend * np.cos(2.2 * (row - SHAFT_ROWS) + 0.8 * np.sin(1.7 * rings.angle))
    p = rings.place(r + thick)
    p[..., 2] = np.maximum(p[..., 2], SOLE - 0.002)
    # the toe box closes in a rounded nose
    last = p[-1]
    centre = np.array((0.163, last[0, 1], 0.034))
    tip = np.array((0.158, TOE_TIP, 0.031))
    depth = last[:, 1].mean() - TOE_TIP
    out = [p]
    for t in np.linspace(0, 1, TOE_ROWS + 1)[1:]:
        k = np.sin(t * np.pi / 2 * 0.985)
        s = max(1 - k ** 2.6, 0.0) ** (1 / 2.4)
        c = centre + (tip - centre) * t ** 2
        q = c + (last - centre) * s
        q[:, 1] = last[:, 1].mean() - depth * k
        out.append(np.maximum(q, (-9, -9, SOLE - 0.002))[None])
    p = np.concatenate(out)
    return _ease(p, 1)


def _fit(shape):
    """The build and the height that a boot's blend shape stands for, None where it has neither."""
    return CROSSED.get(shape) or ((None, shape) if shape in TOPS else (shape, None))


def _boots(low):
    g = Garment("boots", low)

    def upper(shape):
        build, top = _fit(shape)
        return _boot_skin(build, TOPS.get(top, BOOT_TOP))

    def collar(shape):
        """The top edge turned over and down the inside."""
        p = upper(shape)[:4]
        middle = p.mean(1, keepdims=True)
        inwards = middle - p
        inwards /= np.linalg.norm(inwards, axis=2, keepdims=True)
        q = np.stack([p[0], p[0] + inwards[0] * 0.0022 + (0, 0, 0.0016), p[0] + inwards[0] * 0.0050 + (0, 0, 0.0004), p[2] + inwards[2] * 0.0065, p[3] + inwards[3] * 0.0066])
        return q

    p = upper(None)
    g.tube(upper, "leather", *p.shape[:2])
    g.tube(collar, "lining", 5, BOOT_COLUMNS, flip=True)
    _sole(g, upper)
    _laces(g, upper)
    return g


def _outline(p, columns=64):
    """The sole's edge in plan: the upper's outline near the ground, (columns, 2), from the heel round."""
    low = p[p[..., 2] < 0.040][:, :2]
    middle = np.array((0.158, -0.062))
    a = np.arange(columns) / columns * 2 * np.pi
    r = _reach(_hull(low - middle), a)
    # drawn in at the arch, more on the inner side
    d = np.stack([np.cos(a), np.sin(a)], 1)
    q = middle + d * r[:, None]
    waist = np.exp(-0.5 * ((q[:, 1] + 0.012) / 0.030) ** 2)
    q[:, 0] += waist * np.where(d[:, 0] < 0, 0.0065, -0.0035) * np.abs(d[:, 0])
    return q, d


def _sole(g, upper):
    columns = 32 if g.low else 64

    def make(shape):
        q, d = _outline(upper(shape), columns)
        arch = np.exp(-0.5 * ((q[:, 1] + 0.004) / 0.021) ** 2)
        rows = []
        for out, z, lift in ((-0.0035, 0.0265, 0), (0.0012, 0.0255, 0), (0.0036, 0.0235, 0), (0.0040, 0.0195, 0), (0.0030, 0.0180, 0),
                             (0.0036, 0.0165, 0.2), (0.0038, 0.0060, 0.9), (0.0022, 0.0010, 1), (-0.0010, 0.0, 1)):
            rows.append(np.column_stack([q + d * out, z + lift * 0.0085 * arch]))
        # underneath, strips from side to side: every point heads for the middle of the foot
        edge = rows[-1]
        middle = (edge + edge[(columns // 2 - np.arange(columns)) % columns]) / 2
        rows += [edge + (middle - edge) * f for f in (0.35, 0.7, 1.0)]
        return np.stack(rows)

    p = make(None)
    s, t, last = _arc(p)
    rows = len(p)
    i = np.arange(rows * columns).reshape(rows, columns)
    j = np.roll(i, -1, 1)
    faces = np.stack([i[:-1], i[1:], j[1:], j[:-1]], -1).reshape(-1, 4)
    # round the edge in metres; underneath, the plan
    plan = p[..., :2] * (1, -1)
    edge = np.stack([np.concatenate([s, (s[:, -1] + last)[:, None]], 1), np.repeat(p[:, :1, 2] * -1, columns + 1, 1)], -1)
    corner = np.stack([edge[:-1, :-1], edge[1:, :-1], edge[1:, 1:], edge[:-1, 1:]], 2).reshape(-1, 4, 2)
    under = np.repeat(np.arange(rows - 1) >= 8, columns)
    corner[under] = plan.reshape(-1, 2)[faces[under]] + (0, 2)
    g.add(p, {k: make(k) for k in FITTED}, faces, corner, "rubber")


def _laces(g, upper):
    """Eyelets either side of the tongue and the cord that crosses between them. The rows stay where they
    are when the shaft changes height; the shader leaves out those above it."""
    front = BOOT_COLUMNS // 2
    half = 0.0165

    def from_toe(q):
        """How far each row of a boot lies from its toes, along the front."""
        step = np.linalg.norm(np.diff(q[:, front], axis=0), axis=1)
        return np.concatenate([np.cumsum(step[::-1])[::-1], [0]])

    high = _boot_skin(None, BOOT_HIGH)
    total = from_toe(high)
    first = np.interp(0.116, -high[SHAFT_ROWS:, front, 1], total[SHAFT_ROWS:])
    stops = np.arange(first, total[0] - 0.022, 0.0195)
    rows_of = lambda q, d: np.interp(-np.asarray(d), -from_toe(q), np.arange(len(q)))          # noqa: E731
    row = np.arange(len(stops), dtype=float)
    # the rows that the boot as modelled doesn't reach lie where the highest one has them
    above = stops > from_toe(upper(None))[0] - 0.004

    def surface(shape, r, metres, lift):
        """Points on the leather: `r` counts rows of eyelets, `metres` runs round from the middle."""
        d = np.interp(r, row, stops)
        tall = np.interp(r, row, above.astype(float)) > 0
        out, normal = np.empty((len(r), 3)), np.empty((len(r), 3))
        for on, q in ((~tall, upper(shape)), (tall, _boot_skin(_fit(shape)[0], BOOT_HIGH))):
            if not on.any():
                continue
            i = np.clip(rows_of(q, d[on]), 0, len(q) - 1.001)
            k = i.astype(int)
            f = (i - k)[:, None]
            s = _arc(q)[0]
            line = s[k] * (1 - f) + s[k + 1] * f
            c = np.array([np.interp(x, a, np.arange(BOOT_COLUMNS)) for x, a in zip(np.broadcast_to(metres, r.shape)[on], line)])
            normal[on] = _normal(q, i, c)
            out[on] = _grid(q, i, c) + normal[on] * np.broadcast_to(lift, r.shape)[on][:, None]
        return out, normal

    height = surface(None, row, 0.0, 0.0)[0][:, 2]
    # most of a boot's triangles are in here
    sides = 6 if g.low else 10
    rim = np.arange(sides) / sides * 2 * np.pi
    profile = ((0.0036, 0.0002), (0.0021, 0.0011)) if g.low else ((0.0036, 0.0002), (0.0031, 0.0011), (0.0019, 0.0010), (0.0016, 0.0))
    for k in range(len(row)):
        r = np.full(1, row[k])
        for side in (-1, 1):
            def eyelet(shape):
                c, n = surface(shape, r, side * (half + 0.0045), 0.0003)
                u = np.cross(n[0], (1.0, 0, 0))
                u /= np.linalg.norm(u)
                v = np.cross(n[0], u)
                rings = [c[0] + n[0] * h + (u * np.cos(rim)[:, None] + v * np.sin(rim)[:, None]) * w
                         for w, h in profile]
                return np.stack(rings)
            q = eyelet(None)
            i = np.arange(len(profile) * sides).reshape(-1, sides)
            j = np.roll(i, -1, 1)
            faces = np.stack([i[:-1], j[:-1], j[1:], i[1:]], -1).reshape(-1, 4)
            uv = np.stack([np.tile(rim, (len(profile), 1)), np.full(i.shape, height[k])], -1).reshape(-1, 2)
            g.add(q, {s: eyelet(s) for s in g.shapes()}, faces, uv, "metal")
        if k + 1 == len(row):
            continue
        for side in (-1, 1):
            t, round_ = np.linspace(0, 1, 5 if g.low else 9), 3 if g.low else 6

            def cord(shape):
                over = 0.0022 if side > 0 else 0.0004
                lift = 0.0018 + (0.0012 + over) * np.sin(np.pi * t) ** 2 - 0.0016 * (ramp(1 - t / 0.10) + ramp(1 - (1 - t) / 0.10))
                c, n = surface(shape, k + t, side * (half + 0.0045) * (1 - 2 * t), lift)
                return _tube_along(c, n, 0.0024, 0.0011, round_)
            q, faces = cord(None)
            uv = np.stack([np.repeat(t * 0.040, round_), np.full(len(q), height[k + 1])], 1)
            g.add(q, {s: cord(s)[0] for s in g.shapes()}, faces, uv, "cord")


# ------------------------------------------------------------------ pads and bands

def _sleeve(part, rings, thick, low):
    """A stretch sleeve: `thick(row 0..1, angle)` in metres over the skin, hemmed and closed at both ends."""
    g = Garment(part, low)
    rows = rings.rows

    def outside(shape):
        r = _ease(_ease(rings.measure(shape), 2), 2, 1, True)
        t = np.linspace(0, 1, rows)[:, None]
        # both ends turn in to the skin
        end = np.minimum(np.arange(rows), np.arange(rows)[::-1])[:, None]
        return rings.place(r + np.where(end == 0, 0.0004, thick(t, rings.angle[None])))

    g.tube(outside, "cloth", rows, rings.columns)
    return g


def _hems(t, edge, width=0.055):
    """Rolled hems near both ends of a sleeve."""
    d = np.minimum(t, 1 - t)
    return edge * np.exp(-0.5 * ((d - width) / (0.55 * width)) ** 2) + edge * 0.4 * ramp(1 - d / (0.6 * width)) * ramp(d / 0.01)


def _kneepads(low):
    z = np.concatenate([[0.6205], np.linspace(0.6195, 0.4625, 21), [0.4615]])
    at = (0.45, 0.50, 0.54, 0.60, 0.63)
    x = np.interp(z, at, (0.139, 0.132, 0.123, 0.114, 0.112))
    y = np.interp(z, at, (0.022, 0.001, -0.011, -0.026, -0.030))
    n = len(z)
    rings = Rings(np.stack([x, y, z], 1), np.tile((1.0, 0, 0), (n, 1)), np.tile((0, -1.0, 0), (n, 1)), 40, crowd=0.25)

    def thick(t, a):
        h = (0.5 - t) * 0.157
        # the foam cushion in front: a rounded block with a dished middle
        w = 1 - ramp((((np.abs(a) / 1.12) ** 4 + (np.abs(h) / 0.066) ** 4) ** 0.25 - 0.55) / 0.45)
        cushion = 0.0125 * w * (1 - 0.16 * np.exp(-0.5 * ((a / 0.42) ** 2 + (h / 0.026) ** 2)))
        # and folds behind the knee
        back = ramp((np.abs(a) - 1.9) / 0.6) * np.exp(-0.5 * (h / 0.034) ** 2)
        fold = 0.0026 * back * np.cos(h / 0.0165 * 2 * np.pi / 2 + 0.9 * np.cos(3 * a))
        return 0.0052 + cushion + fold + _hems(t, 0.0022)

    return _sleeve("kneepads", rings, thick, low)


ARM_AXIS = np.array((0.7648, -0.0476, -0.6424))
ARM_ROOT = np.array((0.21, 0.03, 1.52))


def _arm_rings(s, columns):
    """Rings round the left arm at distances from the shoulder joint."""
    a, b, c = (np.array(rig.head(f"{n}.L")) for n in ("upper_arm", "forearm", "hand"))
    d = np.array([(q - ARM_ROOT) @ ARM_AXIS for q in (a, b, c)])
    centre = np.stack([np.interp(s, d, (a[k], b[k], c[k])) for k in range(3)], 1)
    past = np.maximum(s - d[2], 0)[:, None]
    centre += past * ARM_AXIS
    n = len(s)
    out = np.array((0.6424, 0.0, 0.7648))
    front = np.cross(ARM_AXIS, out)
    front *= -np.sign(front[1])
    return Rings(centre, np.tile(out, (n, 1)), np.tile(front, (n, 1)), columns)


def _elbowpads(low):
    s = np.concatenate([[0.2475], np.linspace(0.2485, 0.3815, 17), [0.3825]])
    rings = _arm_rings(s, 32)

    def thick(t, a):
        h = (t - 0.5) * 0.133
        # the cushion sits over the point of the elbow, at the back
        off = np.abs(np.angle(np.exp(1j * (a - np.radians(150)))))
        w = 1 - ramp((((off / 1.15) ** 4 + (np.abs(h) / 0.054) ** 4) ** 0.25 - 0.45) / 0.55)
        inner = ramp((1.0 - np.abs(np.angle(np.exp(1j * (a - np.radians(-30)))))) / 0.5) * np.exp(-0.5 * (h / 0.026) ** 2)
        fold = 0.0020 * inner * np.cos(h / 0.0125 * np.pi + 0.8 * np.cos(2 * a))
        return 0.0070 + 0.0080 * w + fold + _hems(t, 0.0026)

    return _sleeve("elbowpads", rings, thick, low)


def _wristbands(low, lo, hi):
    count = max(int((hi - lo) / 0.0068), 8)
    s = np.concatenate([[lo - 0.0008], np.linspace(lo, hi, count), [hi + 0.0008]])
    rings = _arm_rings(s, 28)
    size = hi - lo

    def thick(t, a):
        return 0.0044 + _hems(t, 0.0016, 0.007 / size)

    return _sleeve("wristbands", rings, thick, low)


def build(armature, low=False):
    """Every garment. `guards` and `cuffs` replace the wristbands of the designs that reach further up the
    forearm."""
    return [_boots(low).build(armature), _kneepads(low).build(armature), _elbowpads(low).build(armature),
            _wristbands(low, 0.508, 0.578).build(armature), _wristbands(low, 0.452, 0.590).build(armature, "guards"),
            _wristbands(low, 0.417, 0.580).build(armature, "cuffs"), shirt.build(armature, low)]
