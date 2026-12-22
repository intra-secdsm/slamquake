"""The fans in the stands: a dozen dressed people, each in three sizes of mesh, and how they move.

They start from the same CC0 sculpts as the wrestlers (human.py), with everyday proportions. A garment is
the body's own surface taken off the skin, hung from the widest place above, creased and cut along its
hems. Hair is the wrestlers' strands wrapped in one closed surface. Every part is thinned out to a budget of
triangles and gets its normals, weights and shading back from the full mesh.

The game draws thousands of them at once, so they have no skeleton: crowd_motion.exr holds the bones of every
frame of every movement (motion() below), and the crowd shader bends the meshes itself.

Vertex data:
  UV      = place on the face sheet, for heads
  UV2     = (who, 1 for a woman's figure)
  CUSTOM0 = (bone, other bone, share of the other bone, part): PARTS
  Color   = (how open the place is, how deep in a crease, how far down the arm in units of 0.6 m, 1)
"""
from functools import cache

import bpy
import numpy as np

from . import fans_motion, hair, human, physique, raster, rig, textures
from .body import make, skin_weights
from .gear import ARM_AXIS, ARM_ROOT
from .physique import ramp, span
from .textures import cloud

PARTS = ("skin", "head", "hair", "top", "under", "bottom", "shoes", "soles", "cap", "dark", "foam", "trim")
SIZES = ("near", "mid", "far", "tiny")
BONES = fans_motion.BONES

# Triangles for each part in each size.
BUDGET = {"head": (520, 210, 100, 44), "hair": (420, 160, 70, 30), "top": (700, 240, 96, 48), "under": (110, 44, 18, 6),
          "bottom": (480, 170, 70, 36), "skin": (420, 140, 60, 28), "shoes": (190, 60, 24, 12), "cap": (190, 80, 34, 18), "dark": (40, 0, 0, 0),
          "trim": (130, 50, 0, 0), "foam": (260, 120, 60, 30)}


# ------------------------------------------------------------------ surfaces from solids

def net(field, low, cell):
    """The surface where a grid of values changes sign, positive inside: (points, quads)."""
    inside = field > 0
    nx, ny, nz = (n - 1 for n in field.shape)
    corner = {c: (slice(c[0], nx + c[0]), slice(c[1], ny + c[1]), slice(c[2], nz + c[2])) for c in np.ndindex(2, 2, 2)}
    total = sum(inside[s].astype(int) for s in corner.values())
    mixed = (total > 0) & (total < 8)
    number = np.full(mixed.shape, -1)
    number[mixed] = np.arange(mixed.sum())
    at, count = np.zeros((mixed.sum(), 3)), np.zeros(mixed.sum())
    for a in corner:
        for axis in range(3):
            if a[axis]:
                continue
            b = tuple(v + (k == axis) for k, v in enumerate(a))
            fa, fb = field[corner[a]][mixed], field[corner[b]][mixed]
            cross = (fa > 0) != (fb > 0)
            t = np.where(cross, fa / np.where(cross, fa - fb, 1), 0)
            at += (np.array(a) + t[:, None] * np.eye(3)[axis]) * cross[:, None]
            count += cross
    at = (at / count[:, None] + np.stack(np.nonzero(mixed), 1)) * cell + low
    quads = []
    for axis in range(3):
        u, v = (axis + 1) % 3, (axis + 2) % 3
        lo, hi = [slice(1, -1)] * 3, [slice(1, -1)] * 3
        lo[axis], hi[axis] = slice(0, -1), slice(1, None)
        fa, fb = inside[tuple(lo)], inside[tuple(hi)]
        for flip in (False, True):
            i = np.stack(np.nonzero((fa & ~fb) if not flip else (fb & ~fa)), 1)
            i[:, u] += 1
            i[:, v] += 1
            ring = [number[tuple((i - np.eye(3, dtype=int)[u] * a - np.eye(3, dtype=int)[v] * b).T)] for a, b in ((1, 1), (0, 1), (0, 0), (1, 0))]
            quads.append(np.stack(ring if not flip else ring[::-1], 1))
    return at, np.concatenate(quads)


def solid(shape, low, high, cell=0.008):
    """A closed surface from a function giving the distance outside of a shape."""
    low, high = np.array(low, float) - 2 * cell, np.array(high, float) + 2 * cell
    count = np.ceil((high - low) / cell).astype(int) + 1
    grid = np.stack(np.meshgrid(*(low[k] + np.arange(count[k]) * cell for k in range(3)), indexing="ij"), -1)
    return net(-shape(grid.reshape(-1, 3)).reshape(count), low, cell)


def _blur(v, cells):
    """Smooths a grid along its three axes (three passes of a moving average)."""
    for axis in range(3):
        for _ in range(3):
            pad = [(0, 0)] * 3
            pad[axis] = (cells + 1, cells)
            c = np.cumsum(np.pad(v, pad), axis)
            n = v.shape[axis]
            v = (np.take(c, np.arange(2 * cells + 1, 2 * cells + 1 + n), axis) - np.take(c, np.arange(n), axis)) / (2 * cells + 1)
    return v


def block(p, centre, half, r):
    """Distance outside a rounded box."""
    q = np.abs(p - centre) - (np.array(half) - r)
    return np.linalg.norm(np.maximum(q, 0), axis=1) + np.minimum(q.max(1), 0) - r


# ------------------------------------------------------------------ meshes with values on them

class Part:
    """A piece of a person: points, polygons, and for each point its bone weights, crease and place on
    the face sheet."""

    def __init__(self, kind, co, faces, weights, crease=None, face=None, arm=None):
        zero = np.zeros(len(co))
        self.kind, self.co, self.faces, self.weights = kind, co, [list(map(int, f)) for f in faces], weights
        self.crease = zero if crease is None else crease
        self.face = np.zeros((len(co), 2)) if face is None else face
        self.arm = zero if arm is None else arm

    def cut(self, field):
        """Only where `field` (one value per point) is positive, cut clean along the edge."""
        new, points, faces = {}, [], []

        def add(i, j, t):
            key = (i, j) if i < j else (j, i)
            if key not in new:
                new[key] = len(points)
                points.append((i, j, t))
            return new[key]

        value = field.tolist()
        for f in self.faces:
            v = [value[i] for i in f]
            if max(v) <= 0:
                continue
            out = []
            for k, i in enumerate(f):
                j, a, b = f[k - 1], v[k - 1], v[k]
                if (a > 0) != (b > 0):
                    out.append(add(j, i, a / (a - b)))
                if b > 0:
                    out.append(add(i, i, 0.0))
            if len(out) > 2:
                faces.append(out)
        i, j, t = (np.array(c) for c in zip(*points))
        # an edge met from its other end has the same point, so the order of its ends doesn't matter
        mix = lambda v: v[i.astype(int)] * (1 - t).reshape(-1, *[1] * (v.ndim - 1)) + v[j.astype(int)] * t.reshape(-1, *[1] * (v.ndim - 1))  # noqa: E731
        return Part(self.kind, mix(self.co), faces, mix(self.weights), mix(self.crease), mix(self.face), mix(self.arm))

    def triangles(self):
        return np.array([(f[0], f[k], f[k + 1]) for f in self.faces for k in range(1, len(f) - 1)])

    def normals(self):
        t = self.triangles()
        n = np.cross(self.co[t[:, 1]] - self.co[t[:, 0]], self.co[t[:, 2]] - self.co[t[:, 0]])
        out = np.stack([sum(np.bincount(t[:, k], n[:, c], len(self.co)) for k in range(3)) for c in range(3)], 1)
        return out / np.maximum(np.linalg.norm(out, axis=1, keepdims=True), 1e-12)

    def thin(self, budget):
        """The part with about `budget` triangles, and the full mesh's normals: (Part, normals)."""
        from mathutils.bvhtree import BVHTree
        tris = self.triangles()
        me = bpy.data.meshes.new("thin")
        me.from_pydata(self.co.tolist(), [], tris.tolist())
        ob = bpy.data.objects.new("thin", me)
        bpy.context.scene.collection.objects.link(ob)
        mod = ob.modifiers.new("thin", "DECIMATE")
        mod.ratio = min(1.0, budget / len(tris))
        mod.use_collapse_triangulate = True
        done = ob.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh()
        co = np.empty(len(done.vertices) * 3)
        done.vertices.foreach_get("co", co)
        co, faces = co.reshape(-1, 3), [list(p.vertices) for p in done.polygons]
        bpy.data.objects.remove(ob)
        bpy.data.meshes.remove(me)
        tree, full = BVHTree.FromPolygons(self.co.tolist(), tris.tolist()), self.normals()
        near = [tree.find_nearest(p) for p in co.tolist()]
        at, tri = np.array([h[0] for h in near]), tris[[h[2] for h in near]]
        a, b, c = (self.co[tri[:, k]] for k in range(3))
        area = np.cross(b - a, c - a)
        size = np.maximum((area ** 2).sum(1), 1e-18)
        s = (np.cross(b - at, c - at) * area).sum(1) / size
        t = (np.cross(c - at, a - at) * area).sum(1) / size
        share = np.clip(np.stack([s, t, 1 - s - t], 1), 0, 1)
        mix = lambda v: (v[tri] * share.reshape(-1, 3, *[1] * (v.ndim - 1))).sum(1)                  # noqa: E731
        n = mix(full)
        n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12)
        # Thin places fold over: turn those faces round again, and keep one where two have become the same.
        # A face at the end of a sleeve may lean away from its shading a little; hair has no such ends.
        f = np.array(faces)
        way, out = np.cross(co[f[:, 1]] - co[f[:, 0]], co[f[:, 2]] - co[f[:, 0]]), n[f].sum(1)
        over = (way * out).sum(1) < (0 if self.kind == "hair" else -0.3) * np.linalg.norm(way, axis=1) * np.linalg.norm(out, axis=1)
        faces = list({tuple(sorted(t)): t for t in np.where(over[:, None], f[:, ::-1], f).tolist()}.values())
        return Part(self.kind, co, faces, mix(self.weights), mix(self.crease), mix(self.face), mix(self.arm)), n


# ------------------------------------------------------------------ the body

NATURAL = {"male": dict(hips=(1.06, 1.05), spine=(1.05, 1.06), chest=(1.07, 1.06), neck=(1.08, 1.10), clavicle=1.08, upper_arm=1.10,
                        forearm=1.10, hand=1.07, thigh=1.08, shin=1.08, foot=1.08),
           "female": dict(hips=(1.10, 1.08), spine=(1.08, 1.08), chest=(1.06, 1.06), neck=(1.06, 1.08), clavicle=1.06, upper_arm=1.08,
                          forearm=1.06, hand=1.02, thigh=1.10, shin=1.08, foot=1.02)}


@cache
def _weights():
    """The skin's weights for the crowd's bones, on the original mesh: (N, bones)."""
    m, w = human.load(), skin_weights()
    out = np.zeros((m.coarse, len(BONES)))
    for name, v in w.items():
        base, dot, side = name.partition(".")
        to = {"toe": "foot", "root": "hips"}.get(base, base)
        if base.endswith(("_2", "_3")):
            to = "thumb" if base.startswith("thumb") else "tips"
        out[:, BONES.index(to + dot + side)] += v[:m.coarse]
    return out


def flesh(sex, girth=(), belly=0.0, head=1.06):
    """A person's body: positions of the original mesh's points."""
    natural = NATURAL[sex]
    keep = human.GIRTH[sex]
    human.GIRTH[sex] = {k: tuple(np.multiply(v, dict(girth).get(k, 1.0))) if isinstance(v, tuple) else v * dict(girth).get(k, 1.0)
                        for k, v in natural.items()}
    try:
        co = human.fitted.__wrapped__(sex)
    finally:
        human.GIRTH[sex] = keep
    co = physique._close(co, 0.80, 0.20)                    # the open eyes are painted on
    if belly:
        co = co + belly * (physique.shapes()["gut"] - physique.base())
    co = co[:human.load().coarse]
    w = _weights()
    joint = np.array(rig.head("head"))
    return co + (w[:, BONES.index("head")] * (head - 1))[:, None] * (co - joint)


def _share(*names):
    w = _weights()
    return sum(w[:, i] for i, b in enumerate(BONES) if b.split(".")[0] in names)


@cache
def _regions():
    """How much of each point is arm and leg, and which faces are the insides of the mouth and nose."""
    m = human.load()
    hidden = np.array([m.hidden[f].all() for f in m.coarse_faces])
    return _share("upper_arm", "forearm", "hand", "fingers", "tips", "thumb"), _share("thigh", "shin", "foot"), hidden


def down_arm(p):
    return (p * (np.sign(p[:, :1]) * (1, 0, 0) + (0, 1, 1)) - ARM_ROOT) @ ARM_AXIS


@cache
def _links():
    """Neighbours on the original mesh."""
    e = np.concatenate([np.stack([f, np.roll(f, -1)], 1) for f in human.load().coarse_faces])
    return np.unique(np.sort(e, 1), axis=0).T


def ease(v, passes, strength=0.5):
    a, b = _links()
    n = len(v)
    degree = np.bincount(np.concatenate([a, b]), minlength=n)[:, None]
    k = np.broadcast_to(np.asarray(strength, float), (n,))[:, None]
    for _ in range(passes):
        v = v + k * (np.stack([np.bincount(a, v[b, c], n) + np.bincount(b, v[a, c], n) for c in range(3)], 1) / degree - v)
    return v


def _normals(co):
    m = human.load()
    return Part("skin", co, m.coarse_faces, None).normals()


def _hang(co, use, top, loose):
    """How far out cloth hangs round the trunk: at each height, the widest place above it."""
    middle = np.array((0.0, 0.012))
    d = co[:, :2] - middle
    r, turn = np.linalg.norm(d, axis=1), np.arctan2(d[:, 0], -d[:, 1])
    columns, rows = 40, np.arange(top, 0.80, -0.02)
    wide = np.zeros((len(rows), columns))
    c = ((turn / (2 * np.pi)) * columns).astype(int) % columns
    k = np.clip(((top - co[:, 2]) / 0.02).astype(int), 0, len(rows) - 1)
    np.maximum.at(wide, (k[use], c[use]), r[use])
    for _ in range(3):          # cells that no point fell into
        wide = np.where(wide > 0, wide, np.maximum(np.maximum(np.roll(wide, 1, 1), np.roll(wide, -1, 1)), np.vstack([wide[:1], wide[:-1]])))
    fall = np.maximum.accumulate(wide, 0)
    fall = wide + (fall - wide) * loose
    for _ in range(4):
        fall = (np.roll(fall, 1, 1) + 2 * fall + np.roll(fall, -1, 1)) / 4
        fall[1:-1] = (fall[:-2] + 2 * fall[1:-1] + fall[2:]) / 4
    x, y = turn / (2 * np.pi) * columns - 0.5, np.clip((top - co[:, 2]) / 0.02 - 0.5, 0, len(rows) - 1.001)
    i, j = np.floor(x).astype(int), np.floor(y).astype(int)
    fx, fy = x - i, y - j
    at = lambda b, a: fall[j + b, (i + a) % columns]                                                 # noqa: E731
    want = (at(0, 0) * (1 - fx) + at(0, 1) * fx) * (1 - fy) + (at(1, 0) * (1 - fx) + at(1, 1) * fx) * fy
    return d / np.maximum(r, 1e-6)[:, None], np.maximum(want - r, 0)


LEG = np.array([rig.head("thigh.L"), rig.head("shin.L"), rig.head("foot.L"), (0.145, 0.02, 0.0)])


def _creases(p, arm, leg, seed, amount):
    """Cloth folds: how far they stand out, 0..1. Down the trunk, round the elbows, knees and ankles."""
    a = np.abs(p[:, 0])
    turn = np.arctan2(p[:, 0], -p[:, 1])
    ridge = lambda v: (1 - np.abs(2 * v - 1)) ** 2                                                    # noqa: E731
    trunk = ridge(cloud(np.stack([turn * 3.4 + p[:, 2] * 3.0 * np.sign(p[:, 0]), p[:, 2] * 5.0, turn * 0], 1) + 40, seed, 2))
    trunk *= 0.35 + 0.65 * ramp((1.32 - p[:, 2]) / 0.28)
    t = down_arm(p)
    sleeve = ridge(cloud(np.stack([t * 17, np.sign(p[:, 0]) * 5 + p[:, 1] * 6, p[:, 2] * 4], 1) + 40, seed + 5, 1))
    sleeve *= 0.45 + 0.55 * np.exp(-((t - 0.30) / 0.09) ** 2) + 0.4 * ramp((t - 0.42) / 0.12)
    legs = ridge(cloud(np.stack([p[:, 2] * 15, a * 7, p[:, 1] * 7 + np.sign(p[:, 0]) * 6], 1) + 40, seed + 9, 1))
    legs *= 0.30 + 0.60 * np.exp(-((p[:, 2] - 0.53) / 0.08) ** 2) + 0.60 * ramp((0.30 - p[:, 2]) / 0.16) + 0.4 * ramp((p[:, 2] - 0.80) / 0.06)
    out = trunk * (1 - arm) * (1 - leg) + sleeve * arm + legs * leg
    return np.clip(out, 0, 1.3) * amount


def garment(kind, co, room, seed, *, loose=0.0, sleeve=None, trousers=None, crease=0.006, top=1.40, soft=10, over=None):
    """The body's surface as cloth: `room` off the skin, hanging `loose`ly from the chest, with sleeves and
    trouser legs at least as wide as the given radii (distances down the arm or heights, and radii). It stays
    outside the garment that it is worn `over`."""
    m = human.load()
    arm, leg, hidden = _regions()
    n = _normals(co)
    q = co + n * room
    out, more = _hang(co, (arm < 0.35) & (co[:, 2] < top) & (leg < 0.95), top, loose)
    trunk = (1 - ramp((arm - 0.1) / 0.5)) * ramp((top - co[:, 2]) / 0.10)
    q[:, :2] += out * (more * trunk)[:, None]
    if sleeve:
        t = down_arm(co)
        mirror = np.stack([np.sign(co[:, 0]), np.ones(len(co)), np.ones(len(co))], 1)
        axis = (ARM_ROOT + np.outer(t, ARM_AXIS)) * mirror
        d = co - axis
        r = np.linalg.norm(d, axis=1)
        grow = np.maximum(np.interp(t, *sleeve) - r - room, 0) * ramp((arm - 0.25) / 0.6)
        q += d / np.maximum(r, 1e-6)[:, None] * grow[:, None]
    if trousers:
        z = co[:, 2]
        line = np.stack([np.interp(z, LEG[::-1, 2], LEG[::-1, k]) for k in range(2)], 1) * np.stack([np.sign(co[:, 0]), np.ones(len(co))], 1)
        d = co[:, :2] - line
        r = np.linalg.norm(d, axis=1)
        grow = np.maximum(np.interp(z, *trousers) - r - room, 0) * ramp((leg - 0.3) / 0.5)
        q[:, :2] += d / np.maximum(r, 1e-6)[:, None] * grow[:, None]
        inner = (leg > 0.3) & (np.abs(q[:, 0]) < 0.006)
        q[inner, 0] = np.where(co[inner, 0] < 0, -0.006, 0.006)
    q = ease(q, soft)
    q += n * np.maximum(0.7 * room - ((q - co) * n).sum(1), 0)[:, None]
    q = ease(q, 2)
    fold = _creases(co, arm, leg, seed, 1.0)
    q += _normals(q) * (crease * (fold - 0.35))[:, None]
    if over is not None:
        q += n * (np.maximum(0.008 - ((q - over.co) * n).sum(1), 0) * ramp((1.06 - co[:, 2]) / 0.06) * (arm < 0.5))[:, None]
    part = Part(kind, q, [f for f, h in zip(m.coarse_faces, hidden) if not h], _weights(), np.clip(1 - fold, 0, 1), arm=np.clip(down_arm(co), 0, 1.2) / 0.6 * ramp((arm - 0.3) / 0.4))
    return part


# ------------------------------------------------------------------ where garments end

def neck(p, front, side=0.086, back=0.060, dip=1.462):
    """Positive outside a round neckline: this far from the middle of the neck, `dip` high in front."""
    y = p[:, 1] - 0.020
    r = (np.hypot(p[:, 0] / side, y / np.where(y < 0, front, back)) - 1) * 0.08
    low = dip + (1.532 - dip) * ramp((p[:, 1] + 0.05) / 0.09) - p[:, 2]
    k = 0.03
    h = np.clip(0.5 + 0.5 * (r - low) / k, 0, 1)
    return np.minimum(low * (1 - h) + r * h + k * h * (1 - h), 1.600 - p[:, 2])


def ends(p, hem, sleeve, collar):
    """The cut of a top: positive inside its hem, sleeve ends and neckline."""
    arm = _regions()[0]
    return np.minimum(np.minimum(p[:, 2] - hem, collar), np.where(arm > 0.5, sleeve - down_arm(p), 1.0))


# ------------------------------------------------------------------ heads

SHEET = ((-0.105, 0.105), (1.668, 1.878))          # the stretch of the face that the sheet shows (x, z)
FACES = ("man", "beard", "woman", "girl")


def _face_place(co, column):
    """Where a head's points lie on the face sheet (faces side by side, the calm ones on top), seen straight from
    the front. The shader leaves the picture out behind the ears."""
    (x0, x1), (z0, z1) = SHEET
    u = np.clip((co[:, 0] - x0) / (x1 - x0), 0.004, 0.996)
    v = np.clip((co[:, 2] - z0) / (z1 - z0), 0.004, 0.996)
    return np.stack([(column + u) / len(FACES), v / 2 + 0.5], 1)


def build_faces(size=256):
    """crowd_faces.png: the faces seen from the front, calm above and shouting below. R = shade, G = lips
    (above the middle) or beard (below it), B = ink (brows, lashes, pupils, the open mouth), A = white."""
    m, base = human.load(), physique.base()
    shapes, shade = physique.shapes(), textures._occlusion()
    f = np.concatenate([m.faces[:, [0, 1, 2]], m.faces[:, [0, 2, 3]]])
    f = f[(base[f][:, :, 2] > 1.62).all(1)]
    (x0, x1), (z0, z1) = SHEET
    fine = size * 3
    place = lambda p: np.stack([(p[:, 0] - x0) / (x1 - x0), (p[:, 2] - z0) / (z1 - z0)], 1)             # noqa: E731
    # an eyeball, and the upper teeth behind the lips
    a, b = (v.ravel() for v in np.meshgrid(np.linspace(-1.35, 1.35, 25), np.linspace(-1.35, 1.35, 25)))
    ball = np.stack([np.sin(a), -np.cos(a) * np.cos(b), np.sin(b) * np.cos(a)], 1) * physique.EYE_RADIUS
    off = np.hypot(ball[:, 0], ball[:, 2]) / physique.EYE_RADIUS
    seen = np.stack([0.9 - 0.45 * ramp((ball[:, 2] / physique.EYE_RADIUS - 0.1) / 0.5), 0 * off, 1 - ramp((off - 0.42) / 0.10), ramp((off - 0.42) / 0.10)], 1)
    i = np.arange(625).reshape(25, 25)
    patch = np.concatenate([np.stack(c, -1).reshape(-1, 3) for c in ((i[:-1, :-1], i[1:, :-1], i[1:, 1:]), (i[:-1, :-1], i[1:, 1:], i[:-1, 1:]))])
    t = np.linspace(-1, 1, 25)
    strip = lambda wide, y, low, high: np.concatenate([np.stack([wide * t, y + 0.014 * t ** 2, np.full(25, z) + 0.0015 * t ** 2], 1) for z in (high, low)])  # noqa: E731
    teeth, tongue = strip(0.0235, -0.0900, 1.7225, 1.7420), strip(0.0190, -0.0800, 1.6900, 1.7120)
    bite = np.concatenate([[(k, k + 25, k + 26), (k, k + 26, k + 1)] for k in range(24)])
    up, _ = physique.lid_margin()
    sheet = np.zeros((2 * size, len(FACES) * size, 4))
    for column, who in enumerate(FACES):
        woman = who in ("woman", "girl")
        for row, mood in enumerate(("calm", "shout")):
            co = shapes["fem"] if woman else base
            if mood == "shout":
                co = co + 0.85 * (shapes["shout"] - base)
            else:                       # a hint of a smile
                corner = np.exp(-0.5 * (((np.abs(co[:, 0]) - 0.026) / 0.009) ** 2 + ((co[:, 2] - 1.729) / 0.010) ** 2)) * (co[:, 1] < -0.05)
                co = co + corner[:, None] * np.stack([np.sign(co[:, 0]) * 0.0020, 0 * corner, 0 * corner + 0.0042], 1)
            n = human.normals(co)
            light = 0.66 + 0.40 * np.clip(n @ (0, -0.50, 0.86), 0, 1)
            lips = np.clip(textures.lip_colour(base), 0, 1)
            hair_ = textures.beard(base) if who == "beard" else 0 * lips
            skin = np.stack([np.clip(shade ** 1.3 * light, 0, 1), lips * (1.0 if woman else 0.60) - hair_ * 0.95, m.hidden.astype(float), 0 * lips], 1)
            points = [co, teeth, tongue, *(ball + human_eye for human_eye in (physique.EYE, physique.EYE * (-1, 1, 1)))]
            values = [skin, np.tile([0.85, 0, 0, 1.0], (50, 1)), np.tile([0.62, 1.0, 0, 0], (50, 1)), seen, seen]
            start = np.cumsum([0] + [len(p) for p in points])
            tris = np.concatenate([f, bite + start[1], bite + start[2], patch + start[3], patch + start[4]])
            points, values = np.concatenate(points), np.concatenate(values)
            order = np.argsort(-points[tris][:, :, 1].mean(1), kind="stable")           # far ones first
            picture, done = raster.fill(fine, place(points), tris[order], values)
            picture = raster.bleed(np.pad(picture, ((0, 1024 - fine), (0, 1024 - fine), (0, 0))), np.pad(done, (0, 1024 - fine)))[:fine, :fine]
            # brows and lashes
            s = np.linspace(0, 1, 14)
            bx, bz, half = textures.brow_line(s)
            # the wrestlers' brows glower; these are open
            bz = bz + (0.0062 if mood == "shout" else 0.0045) * (1 - s) ** 1.5 + (0.0025 if mood == "shout" else 0.0) + (0.0012 if woman else 0)
            brow = np.stack([bx, 0 * bx, bz], 1)
            lash = co[up]
            lines, widths = [], []
            for side in (1, -1):
                lines += [place(brow * (side, 1, 1)), place(lash[np.linspace(0, len(lash) - 1, 14).astype(int)] * (side, 1, 1))]
                texel = fine / (x1 - x0)
                widths += [half * texel * (1.0 if woman else 1.7), np.full(14, texel * (0.0026 if woman else 0.0015))]
            ink = raster.strokes(fine, np.stack(lines), np.stack(widths), 1.5)
            picture[..., 2] = np.maximum(picture[..., 2], ink * 0.92)
            picture[..., 3] *= 1 - ink
            picture[..., 1] = picture[..., 1] * 0.5 + 0.5
            sheet[row * size:(row + 1) * size, column * size:(column + 1) * size] = picture.reshape(size, 3, size, 3, 4).mean((1, 3))
    raster.write_png(textures.FOLDER / "crowd_faces.png", sheet)


@cache
def _locks(style):
    """A wrestler's hairstyle as one closed surface, in the game's rest pose: (points, quads)."""
    from . import headliners
    from mathutils.bvhtree import BVHTree
    groom = {**hair.GROWN, **headliners.LOCKS, "short": _short, "bob": _bob, "perm": _perm}[style]()
    q = np.concatenate([p[0] for p in groom.pieces])[np.concatenate([p[2] for p in groom.pieces])]
    dots = np.concatenate([(q[:, 0] * (1 - s) + q[:, 1] * s) * (1 - t) + (q[:, 3] * (1 - s) + q[:, 2] * s) * t
                           for s in np.linspace(0, 1, 4) for t in np.linspace(0, 1, 4)])
    cell = 0.0055
    low = dots.min(0) - 6 * cell
    shape = np.ceil((dots.max(0) + 6 * cell - low) / cell).astype(int) + 1
    count = np.zeros(shape)
    i = np.round((dots - low) / cell).astype(int)
    np.add.at(count, tuple(i.T), 1.0)
    thick = _blur(np.minimum(count, 1.5), 1)
    co, faces = net(thick - 0.30, low, cell)
    m = human.load()
    skull = BVHTree.FromPolygons(physique.base().tolist(), m.faces.tolist())
    near = [skull.find_nearest(p) for p in co.tolist()]
    out = ((co - np.array([h[0] for h in near])) * np.array([h[1] for h in near])).sum(1)
    keep = (out[faces] > 0.0015).any(1)
    used, faces = np.unique(faces[keep], return_inverse=True)
    faces = faces.reshape(-1, 4)
    co = co[used]
    for _ in range(3):
        e = np.concatenate([faces[:, [k, (k + 1) % 4]] for k in range(4)])
        total = np.stack([np.bincount(e[:, 0], co[e[:, 1], c], len(co)) + np.bincount(e[:, 1], co[e[:, 0], c], len(co)) for c in range(3)], 1)
        degree = np.bincount(e.ravel(), minlength=len(co))[:, None]
        co = co * 0.5 + total / degree * 0.5
    return co, faces


def _grown(count, length, flow, gap, seed, steps=9, where=None, **options):
    g = hair.Groom(seed)
    p, n = hair.roots("scalp", count, where)
    path, up = hair.grow(p, n, flow, length(p) if callable(length) else length, gap, steps=steps, **options)
    g.ribbons(path, up, np.full(len(p), 0.011), hair.THICK)
    return g


def _short():
    """An everyday cut with a side parting."""
    flow = lambda q, t: hair._way(np.where(q[:, 0] > 0.030, 0.9, -1.2) * ramp((q[:, 2] - 1.83) / 0.03), 0.35, -0.5 - 0.6 * ramp((1.85 - q[:, 2]) / 0.04))  # noqa: E731
    lift = lambda p: 0.012 + 0.022 * ramp((p[:, 2] - 1.81) / 0.06)                                    # noqa: E731
    return _grown(420, lift, flow, lambda t: 0.001 + 0.007 * np.sin(np.pi * min(1, t / 0.8)), 21)


def _bob():
    """Chin-length, tucked in at the ends, with a fringe."""
    flow = lambda q, t: hair._way(q[:, 0] * 9 * (1 - t) * (1 - ramp((-q[:, 1] - 0.05) / 0.02)), 0.10 - 0.45 * (q[:, 1] < -0.055), -1.0)   # noqa: E731
    length = lambda p: np.where(p[:, 1] < -0.040, 0.050, 0.120 + 0.95 * (p[:, 2] - 1.76))             # noqa: E731
    return _grown(560, length, flow, lambda t: 0.007 + 0.024 * np.sin(np.pi * min(1, t / 0.9)), 22, steps=12, ears=True, guard=True, hold=0.004)


def _perm():
    """Big, soft and curly, down to the shoulders."""
    g = hair.Groom(23)
    middle = hair.CENTRE + (0, 0.022, -0.028)
    rng = np.random.default_rng(23)
    way = rng.normal(0, 1, (2600, 3))
    way /= np.linalg.norm(way, axis=1, keepdims=True)
    r = np.array((0.150, 0.142, 0.158)) * (0.93 + 0.12 * rng.random((2600, 1)))
    p = middle + way * r
    face = (p[:, 1] < -0.022) & (p[:, 2] < 1.868) & (np.abs(p[:, 0]) < 0.105)
    p = p[~face & (p[:, 2] > 1.655)]
    side = np.cross(p - middle, (0, 0, 1.0))
    side /= np.linalg.norm(side, axis=1, keepdims=True)
    path = p[:, None] + side[:, None] * np.linspace(-0.012, 0.012, 3)[None, :, None]
    up = np.broadcast_to((p - middle)[:, None] / 0.15, path.shape)
    g.ribbons(path, up, np.full(len(p), 0.012), hair.THICK)
    inner = middle + (p - middle) * 0.86
    g.ribbons(inner[:, None] + side[:, None] * np.linspace(-0.012, 0.012, 3)[None, :, None], up, np.full(len(p), 0.012), hair.THICK)
    return g


@cache
def _curls():
    """A round head of tight curls."""
    d = hair.CENTRE + (0, 0.010, 0.014)

    def shape(p):
        ball = (np.linalg.norm((p - d) / (0.112, 0.124, 0.118), axis=1) - 1) * 0.115 - 0.010 * (cloud(p * 42, 5, 1) - 0.5)
        line = np.interp(p[:, 1], (-0.085, -0.045, -0.010, 0.030, 0.075), (1.862, 1.838, 1.782, 1.752, 1.712))
        return np.maximum(ball, line - p[:, 2])
    return solid(shape, d - 0.135, d + 0.135)


def _on_head(kind, co, faces, scale):
    """Something modelled on the wrestlers' head, on a person's bigger one."""
    joint = np.array(rig.head("head"))
    w = np.zeros((len(co), len(BONES)))
    # long hair follows the shoulders
    low = ramp((1.665 - co[:, 2]) / 0.12)
    w[:, BONES.index("head")], w[:, BONES.index("chest")] = 1 - 0.8 * low, 0.8 * low
    return Part(kind, joint + (co - joint) * scale, faces, w)


def _cap(scale, backwards):
    """A baseball cap: crown, band and a curved peak."""
    c = np.array((0, 0.010, 1.812))

    def shape(p):
        q = p - c
        crown = (np.linalg.norm(q / (0.090, 0.108, 0.106), axis=1) - 1) * 0.09
        crown = np.maximum(crown, -(q[:, 2] - 0.012 - 0.10 * np.minimum(q[:, 1], 0) * 0))
        front = np.array((0, -0.112, 0.016))
        r = np.linalg.norm((q[:, :2] - front[:2]) / (0.080, 0.082), axis=1)
        sheet = np.abs(q[:, 2] - (0.024 - 3.4 * q[:, 0] ** 2 - 0.10 * np.maximum(-q[:, 1] - 0.10, 0))) - 0.0055
        peak = np.maximum(np.maximum((r - 1) * 0.08, sheet), q[:, 1] + 0.082)
        return np.minimum(crown, peak)
    co, faces = solid(shape, c - (0.10, 0.20, 0.02), c + (0.10, 0.12, 0.11), 0.0065)
    if backwards:
        co = (co - c) * (-1, -1, 1) + c
    return _on_head("cap", co, faces, scale)


def _shades(scale):
    """Dark glasses: two lenses, a bridge and the arms."""
    def shape(p):
        a = np.stack([np.abs(p[:, 0]), p[:, 1], p[:, 2]], 1)
        y = -0.103 + 5.5 * np.maximum(a[:, 0] - 0.02, 0) ** 2
        lens = np.maximum((np.linalg.norm((a[:, [0, 2]] - (0.035, 1.790)) / (0.029, 0.021), axis=1) - 1) * 0.02, np.abs(p[:, 1] - y) - 0.0045)
        bar = np.maximum(np.maximum(a[:, 0] - 0.070, np.abs(p[:, 2] - 1.800) - 0.0045), np.abs(p[:, 1] - y) - 0.0045)
        side = np.maximum(np.maximum(np.abs(a[:, 0] - 0.0745) - 0.0045, np.abs(p[:, 2] - 1.800) - 0.0045), np.maximum(-0.092 - p[:, 1], p[:, 1] - 0.0))
        return np.minimum(np.minimum(lens, bar), side)
    co, faces = solid(shape, (-0.085, -0.115, 1.76), (0.085, 0.005, 1.82), 0.0045)
    return _on_head("dark", co, faces, scale)


def foam_finger():
    """A giant foam hand with one finger up, worn on the right hand."""
    def shape(p):
        palm = block(p, (0, 0, 0.17), (0.125, 0.060, 0.125), 0.050)
        finger = block(p, (-0.060, 0, 0.40), (0.050, 0.050, 0.170), 0.046)
        rest = np.min([block(p, (x, 0.004, 0.292), (0.036, 0.060, 0.050), 0.034) for x in (0.022, 0.088)], 0)
        u = p - (-0.150, 0, 0.180)
        thumb = block(np.stack([u[:, 0] * 0.88 + u[:, 2] * 0.47, u[:, 1], u[:, 2] * 0.88 - u[:, 0] * 0.47], 1), (0, 0, 0), (0.038, 0.048, 0.085), 0.036)
        k = 0.02
        out = palm
        for d in (finger, thumb):
            h = np.clip(0.5 + 0.5 * (out - d) / k, 0, 1)
            out = out * (1 - h) + d * h - k * h * (1 - h)
        return np.minimum(out, rest + 0.002)
    co, faces = solid(shape, (-0.23, -0.065, 0.02), (0.13, 0.07, 0.575), 0.010)
    wrist, along, palm = fans_motion.hand_frame("R")
    side = np.cross(along, palm)
    turn = np.stack([side, -palm, along], 1)
    w = np.zeros((len(co), len(BONES)))
    w[:, BONES.index("hand.R")] = 1
    part = Part("foam", wrist + (co - (0, 0, 0.03)) @ turn.T, faces, w)
    part.face = np.stack([co[:, 0], co[:, 2]], 1)
    # which side a point is on, for the print
    part.crease = 0.5 + 0.5 * np.clip(-co[:, 1] / 0.045, -1, 1)
    return part


# ------------------------------------------------------------------ people

TEE = ((0.0, 0.10, 0.25), (0.070, 0.082, 0.084))
LONG = ((0.0, 0.10, 0.30, 0.48, 0.545, 0.58), (0.072, 0.080, 0.070, 0.066, 0.056, 0.038))
JEANS = ((0.0, 0.10, 0.30, 0.52, 0.80), (0.074, 0.074, 0.080, 0.086, 0.095))
BAGGY = ((0.0, 0.10, 0.30, 0.52, 0.80), (0.090, 0.092, 0.098, 0.102, 0.106))
SHORTS = ((0.45, 0.55, 0.80), (0.128, 0.118, 0.105))
LEGGINGS = ((0.0, 0.10), (0.045, 0.045))

# who: (sex, body, face, hair, clothes)
PEOPLE = {
    "tee": dict(sex="male", face="man", hair="mullet", top="tee", legs=JEANS),
    "cap": dict(sex="male", face="beard", hair="short", top="tee", legs=JEANS, cap="front", belly=0.9,
                girth=dict(hips=1.17, spine=1.27, chest=1.15, neck=1.18, clavicle=1.08, upper_arm=1.20, forearm=1.10, thigh=1.16, shin=1.08)),
    "hoodie": dict(sex="male", face="man", hair="short", top="hoodie", legs=BAGGY, girth=dict(spine=0.95, chest=0.95, upper_arm=0.93)),
    "tank": dict(sex="male", face="beard", hair="flattop", top="tank", legs=SHORTS, shades=True,
                 girth=dict(upper_arm=1.16, clavicle=1.08, chest=1.07, forearm=1.08)),
    "flannel": dict(sex="male", face="beard", hair="slick", top="open", legs=JEANS, belly=0.45, girth=dict(spine=1.10, hips=1.06)),
    "varsity": dict(sex="male", face="man", hair="afro", top="varsity", legs=BAGGY),
    "ponytail": dict(sex="female", face="woman", hair="ponytail", top="tee", legs=LEGGINGS),
    "perm": dict(sex="female", face="woman", hair="perm", top="sweat", legs=LEGGINGS),
    "denim": dict(sex="female", face="woman", hair="long", top="open", legs=JEANS),
    "bob": dict(sex="female", face="woman", hair="bob", top="tee", legs=JEANS, belly=0.3,
                girth=dict(hips=1.14, spine=1.20, chest=1.12, upper_arm=1.18, thigh=1.12)),
    "boy": dict(sex="male", face="girl", hair="short", top="tee", legs=SHORTS, cap="back", head=1.32,
                girth=dict(upper_arm=0.80, forearm=0.84, chest=0.88, neck=0.76, clavicle=0.86, thigh=0.90, shin=0.90, spine=0.97)),
    "girl": dict(sex="female", face="girl", hair="ponytail", top="hoodie", legs=LEGGINGS, head=1.34,
                 girth=dict(upper_arm=0.86, forearm=0.90, chest=0.88, neck=0.84, clavicle=0.88, thigh=0.88, shin=0.90)),
}


@cache
def _shoes():
    """Trainers, on a flat sole."""
    def shape(p):
        t = (0.082 - p[:, 1]) / 0.300                       # 0 at the heel, 1 at the toe
        wide = np.interp(t, (0, 0.05, 0.15, 0.38, 0.70, 0.90, 1), (0.014, 0.030, 0.038, 0.037, 0.050, 0.042, 0.012))
        tall = np.interp(t, (0, 0.05, 0.15, 0.30, 0.45, 0.70, 0.90, 1), (0.060, 0.110, 0.128, 0.128, 0.098, 0.066, 0.054, 0.028))
        x = np.abs(p[:, 0]) - 0.142 - 0.010 * t
        section = (np.abs(x / wide) ** 2.6 + np.abs(np.maximum(p[:, 2], 0) / tall) ** 2.6) ** (1 / 2.6) - 1
        welt = np.where(p[:, 2] < 0.026, 0.004, 0.0)
        return np.maximum(np.maximum(section * 0.035 - welt, -p[:, 2]), np.maximum(-t, t - 1) * 0.3)
    co, faces = solid(shape, (-0.21, -0.225, 0.0), (0.21, 0.09, 0.13), 0.0085)
    w = np.zeros((len(co), len(BONES)))
    left = co[:, 0] > 0
    w[left, BONES.index("foot.L")] = w[~left, BONES.index("foot.R")] = 1
    return co, faces, w


def person(name):
    """The parts of one person at full size."""
    who = PEOPLE[name]
    head = who.get("head", 1.13 if who["sex"] == "male" else 1.12)
    co = flesh(who["sex"], who.get("girth", ()), who.get("belly", 0.0), head)
    seed = list(PEOPLE).index(name) * 20 + 3
    m = human.load()
    arm, leg, hidden = _regions()
    seen = [f for f, h in zip(m.coarse_faces, hidden) if not h]
    raw = (co - np.array(rig.head("head"))) / head + np.array(rig.head("head"))
    face = _face_place(np.where(_share("head")[:, None] > 0.5, raw, co), FACES.index(who["face"]))
    skin = Part("skin", co, seen, _weights(), face=face)
    t = down_arm(co)
    out = []

    # legs
    legs = who["legs"]
    tight = legs is LEGGINGS
    trousers = garment("bottom", co, 0.006 if tight else 0.011, seed + 2, trousers=legs, crease=0.003 if tight else 0.017, soft=4 if tight else 8)
    waist = 0.955 - co[:, 2]
    hem = 0.50 if legs is SHORTS else 0.085 if tight else 0.035
    out.append(trousers.cut(np.minimum(np.minimum(waist, co[:, 2] - hem), 0.3 - arm)))
    if legs is SHORTS:
        out.append(skin.cut(np.minimum(0.54 - co[:, 2], co[:, 2] - 0.10)))
    out.append(Part("shoes", *_shoes()))

    # tops
    kind = who["top"]
    crew = neck(co, 0.094)
    if kind in ("tee", "tank"):
        fit = 0.35 if who["sex"] == "female" else 0.85
        if kind == "tank":
            straps = 0.128 + 0.9 * np.maximum(1.42 - co[:, 2], 0) - np.abs(co[:, 0])
            cut, sleeve_end = np.minimum(np.minimum(co[:, 2] - 0.93, neck(co, 0.110, 0.084, 0.080, 1.415)), np.minimum(straps, 0.4 - arm)), -1.0
        else:
            cut, sleeve_end = ends(co, 0.905, 0.235, crew), 0.235
        top = garment("top", co, 0.012, seed, loose=fit, sleeve=TEE, crease=0.013, over=trousers)
        out.append(top.cut(cut))
        if kind == "tank":
            out.append(skin.cut(np.minimum(np.minimum(np.where(arm > 0.5, 1.0, co[:, 2] - 1.20), 1.60 - co[:, 2]), 0.016 - cut)))
    elif kind in ("sweat", "hoodie", "varsity"):
        sleeve_end = 0.572
        top = garment("top", co, 0.019, seed, loose=0.85, sleeve=LONG, crease=0.018, soft=16, over=trousers)
        out.append(top.cut(ends(co, 0.925, sleeve_end, crew)))
        if kind == "hoodie":
            out.append(_hood())
    else:
        sleeve_end = 0.565
        under = garment("under", co, 0.010, seed + 1, loose=0.5, crease=0.004, over=trousers)
        out.append(under.cut(np.minimum(np.minimum(co[:, 2] - 0.92, crew), np.minimum(0.105 - np.abs(co[:, 0]), -0.01 - co[:, 1]))))
        top = garment("top", co, 0.021, seed, loose=0.9, sleeve=LONG, crease=0.017, soft=14, over=trousers)
        opening = np.where(co[:, 1] < 0.0, np.abs(co[:, 0]) - 0.040 - 0.035 * ramp((co[:, 2] - 1.15) / 0.3), 1.0)
        out.append(top.cut(np.minimum(ends(co, 0.90, sleeve_end, neck(co, 0.100, 0.088, 0.062, 1.44)), opening)))
        out.append(_open_collar())

    # skin: arms from inside the sleeves, and the head down to inside the collar
    if sleeve_end > 0:
        out.append(skin.cut(np.where(arm > 0.5, t - sleeve_end + 0.035, -1.0)))
    skin.kind = "head"
    out.append(skin.cut(np.minimum(np.where(co[:, 2] > 1.42, 0.022 - neck(co, 0.094), -0.1), 0.5 - arm)) if kind != "tank" else skin.cut(np.minimum(co[:, 2] - 1.58, 0.5 - arm)))

    if who["hair"] == "afro":
        out.append(_on_head("hair", *_curls(), head))
    elif who["hair"]:
        locks = _on_head("hair", *_locks(who["hair"]), head)
        if who.get("cap"):          # only what shows below the cap
            locks = locks.cut(1.830 * head - 1.66 * (head - 1) - locks.co[:, 2])
        out.append(locks)
    if who.get("cap"):
        out.append(_cap(head, who["cap"] == "back"))
    if who.get("shades"):
        out.append(_shades(head))
    return out


def _hood():
    """A hood lying on the shoulders."""
    def shape(p):
        q = p - (0, 0.022, 1.535)
        turn = np.arctan2(q[:, 0], q[:, 1])
        back = ramp((np.cos(turn) + 0.55) / 1.2)
        ring = np.stack([np.sin(turn) * 0.098, np.cos(turn) * 0.088, 0.012 - 0.055 * (1 - back)], 1)
        d = q - ring
        d[:, 2] += 0.030 * back
        return np.linalg.norm(d / np.stack([0.026 + 0.016 * back] * 2 + [0.026 + 0.030 * back], 1), axis=1) * 0.03 - 0.03
    co, faces = solid(shape, (-0.16, -0.12, 1.42), (0.16, 0.17, 1.62), 0.0095)
    w = np.zeros((len(co), len(BONES)))
    w[:, BONES.index("chest")] = 1
    return Part("trim", co, faces, w)


def _open_collar():
    """The turned-down collar of an open shirt or jacket."""
    turn = np.radians(np.linspace(-148, 148, 21))
    front = ramp((np.abs(turn) - 1.2) / 1.2)
    ring = lambda r, z: np.stack([np.sin(turn) * (0.080 + r), 0.022 + np.cos(turn) * (0.066 + 0.016 * front + r), 1.545 + z - 0.075 * front], 1)   # noqa: E731
    rows = [ring(-0.002, -0.010), ring(0.004, 0.024), ring(0.012, 0.028), ring(0.034, -0.012 - 0.018 * front), ring(0.030, -0.016 - 0.018 * front), ring(0.010, 0.016)]
    co = np.concatenate(rows)
    i = np.arange(len(co)).reshape(len(rows), -1)
    faces = np.stack([i[:-1, :-1], i[:-1, 1:], i[1:, 1:], i[1:, :-1]], -1).reshape(-1, 4)
    w = np.zeros((len(co), len(BONES)))
    w[:, BONES.index("chest")] = 1
    return Part("trim", co, faces, w)


# ------------------------------------------------------------------ shading and building

RAYS = 36


def _open(co, n, tree, reach=0.22):
    """How much of its sky each point sees."""
    i = np.arange(RAYS) + 0.5
    r, a = np.sqrt(i / RAYS), i * 2.399963
    side = np.where(np.abs(n[:, 2:3]) < 0.9, [[0, 0, 1.0]], [[1.0, 0, 0]])
    tx = np.cross(side, n)
    tx /= np.linalg.norm(tx, axis=1, keepdims=True)
    ty = np.cross(n, tx)
    way = (r * np.cos(a))[None, :, None] * tx[:, None] + (r * np.sin(a))[None, :, None] * ty[:, None] + np.sqrt(1 - r ** 2)[None, :, None] * n[:, None]
    out = np.ones(len(co))
    for v, (s, ways) in enumerate(zip((co + n * 0.006).tolist(), way.tolist())):
        lost = 0.0
        for d in ways:
            hit = tree.ray_cast(s, d, reach)[3]
            if hit is not None:
                lost += 1 - hit / reach
        out[v] = 1 - lost / RAYS
    return out


def _object(name, parts, normals, tree, who, woman):
    co = np.concatenate([p.co for p in parts])
    base = np.cumsum([0] + [len(p.co) for p in parts])
    faces = [[i + b for i in f] for p, b in zip(parts, base) for f in p.faces]
    n = np.concatenate(normals)
    w = np.concatenate([p.weights for p in parts])
    order = np.argsort(-w, 1)[:, :2]
    pair = np.take_along_axis(w, order, 1)
    share = pair[:, 1] / np.maximum(pair.sum(1), 1e-9)
    # small shares only cost time
    share = np.where(share < 0.02, 0, share)
    part = np.concatenate([np.full(len(p.co), PARTS.index(p.kind)) for p in parts])
    face = np.concatenate([p.face for p in parts])
    open_ = _open(co, n, tree) if tree else np.ones(len(co))
    # the face sheet has its own shading, finer than these few points could carry
    open_ = np.where((part == PARTS.index("head")) & (co[:, 2] > 1.68), np.maximum(open_, 0.86), open_)
    color = np.stack([open_, np.concatenate([p.crease for p in parts]),
                      np.concatenate([p.arm for p in parts]).clip(0, 1), np.ones(len(co))], 1)
    flip = lambda v: np.stack([v[:, 0], 1 - v[:, 1]], 1)            # Godot counts them from the top    # noqa: E731
    ob = make(name, co, faces, uvs=[face, flip(np.tile([who, woman], (len(co), 1)).astype(float)), flip(order.astype(float)), flip(np.stack([share, part], 1))],
              color=color, finish="fan")
    ob.data.normals_split_custom_set_from_vertices(n.tolist())
    return ob


def build(only=()):
    """`fan_<who>_<size>` for everybody, and the foam finger."""
    from mathutils.bvhtree import BVHTree
    out = []
    for i, name in enumerate(PEOPLE):
        if only and name not in only:
            continue
        parts = person(name)
        base = np.cumsum([0] + [len(p.co) for p in parts])
        tree = BVHTree.FromPolygons(np.concatenate([p.co for p in parts]).tolist(), np.concatenate([p.triangles() + b for p, b in zip(parts, base)]).tolist())
        skins = sum(p.kind == "skin" for p in parts)
        for k, size in enumerate(SIZES):
            thin = [p.thin(BUDGET[p.kind][k] / (skins ** 0.5 if p.kind == "skin" else 1)) for p in parts if BUDGET[p.kind][k]]
            out.append(_object(f"fan_{name}_{size}", [t[0] for t in thin], [t[1] for t in thin], tree, i, float(PEOPLE[name]["sex"] == "female")))
    foam = foam_finger()
    for k, size in enumerate(SIZES):
        part, n = foam.thin(BUDGET["foam"][k])
        out.append(_object(f"foam_finger_{size}", [part], [n], None, 0, 0.0))
    return out
