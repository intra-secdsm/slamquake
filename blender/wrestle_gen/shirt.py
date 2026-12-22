"""The shirt that the referee and the button-up wrestlers wear.

It is cut out of the skin's own mesh along a neckline, a hem and two sleeve ends, taken off the skin by a
finger's width and drawn tight over every hollow. The folds were draped once by a cloth simulation
(sources/drape_shirt.py) and are laid on top. Each point stays tied to its place on the skin, so all the
builds of physique.py fit it too. A collar, buttons and the turned-in sleeve ends are added last.

Vertex data is the body's, except for
  UV2   = metres across the cloth, for the weave
  UV3   = (part, finish): gear.FINISH
  Color = (arm, how deep in a fold it lies, 0, torso)
The shader repeats neckline() and the numbers below to tuck in the skin that the shirt hides.
"""
from functools import cache

import numpy as np

from . import body, human, physique
from .physique import ramp

HEM = 1.050                 # tucked in at the waist
SLEEVE = 0.226              # how far down the arm the sleeves reach
VEE = 1.452                 # where the open neck ends
FITTED = ("heavy", "slim", "muscle", "gut", "fem", "belted")
BUTTONS = [VEE - 0.014 - 0.070 * i for i in range(6)]
LINING = ((-0.0006, 0.0012), (0.0006, 0.0030), (0.016, 0.0040), (0.050, 0.0180))      # turned in at the end of a sleeve: (up it, inwards)
FOLDS = human.SOURCE.with_name("shirt_folds.npz")


def neckline(p):
    """How far a point lies below the edge of the open neck, in height."""
    x, y, z = np.abs(p[:, 0]), p[:, 1], p[:, 2]
    vee = VEE + 1.68 * x + 3.0 * np.maximum(y + 0.045, 0)
    round_ = 1.570 + 0.5 * np.hypot(x, 0.04)
    h = np.clip(0.5 + 0.5 * (round_ - vee) / 0.07, 0, 1)
    return round_ * (1 - h) + vee * h - 0.07 * h * (1 - h) - z


def along_arm(p):
    from .gear import ARM_AXIS, ARM_ROOT
    return (p * (np.sign(p[:, :1]) * (1, 0, 0) + (0, 1, 1)) - ARM_ROOT) @ ARM_AXIS


def _inside(p, arm):
    """Distance from the nearest edge of the shirt, negative outside it."""
    return np.minimum(np.minimum(p[:, 2] - HEM, neckline(p)), np.where(arm > 0.5, SLEEVE - along_arm(p), 1.0))


# ------------------------------------------------------------------ the pattern

@cache
def _skin_tree():
    from mathutils.bvhtree import BVHTree
    f = human.load().faces
    tris = np.concatenate([f[:, [0, 1, 2]], f[:, [0, 2, 3]]])
    return BVHTree.FromPolygons(physique.base().tolist(), tris.tolist()), tris


def _on_skin(points):
    """The nearest places on the neutral skin: (positions, triangles, shares of their corners)."""
    tree, tris = _skin_tree()
    co = physique.base()
    hits = [tree.find_nearest(p) for p in points.tolist()]
    at, tri = np.array([h[0] for h in hits]), tris[[h[2] for h in hits]]
    a, b, c = (co[tri[:, k]] for k in range(3))
    u, v, w = b - a, c - a, at - a
    uu, uv, vv, wu, wv = (np.einsum("ij,ij->i", *pair) for pair in ((u, u), (u, v), (v, v), (w, u), (w, v)))
    d = np.maximum(uu * vv - uv * uv, 1e-18)
    s, t = np.clip((vv * wu - uv * wv) / d, 0, 1), np.clip((uu * wv - uv * wu) / d, 0, 1)
    return at, tri, np.stack([1 - s - t, s, t], 1)


class Net:
    """Neighbours of the vertices of a quad mesh, for smoothing, and its open edges."""

    def __init__(self, faces, count):
        self.count = count
        e = np.concatenate([faces[:, [k, (k + 1) % 4]] for k in range(4)])
        key, first, times = np.unique(np.sort(e, 1), axis=0, return_index=True, return_counts=True)
        self.a, self.b = key.T
        self.open = e[first[times == 1]]            # in the direction of their face
        self.rim = np.zeros(count, bool)
        self.rim[self.open] = True
        # an edge vertex only follows the edge
        ra, rb = self.rim[self.a], self.rim[self.b]
        self.to = np.concatenate([self.a[~ra | (times == 1)], self.b[~rb | (times == 1)]])
        self.frm = np.concatenate([self.b[~ra | (times == 1)], self.a[~rb | (times == 1)]])
        self.degree = np.maximum(np.bincount(self.to, minlength=count), 1)[:, None]

    def smooth(self, v, passes=1, strength=0.5):
        k = np.broadcast_to(np.asarray(strength, np.float64), (self.count,))[:, None]
        for _ in range(passes):
            mean = np.stack([np.bincount(self.to, v[self.frm, c], self.count) for c in range(v.shape[1])], 1) / self.degree
            v = v + k * (mean - v)
        return v

    def loops(self):
        """The open edges as closed loops of vertices, each the way round its faces go."""
        after = dict(self.open.tolist())
        out = []
        while after:
            start = min(after)
            loop, i = [start], after.pop(start)
            while i != start:
                loop.append(i)
                i = after.pop(i)
            out.append(np.array(loop))
        return out


def _divide(faces, uv, p):
    """Every quad in four."""
    e = np.stack([faces, np.roll(faces, -1, 1)], -1)
    key, back = np.unique(np.sort(e.reshape(-1, 2), 1), axis=0, return_inverse=True)
    n, mid = len(p), len(p) + back.reshape(-1, 4)
    centre = n + len(key) + np.arange(len(faces))
    out = np.concatenate([p, p[key].mean(1), p[faces].mean(1)])
    half, middle = (uv + np.roll(uv, -1, 1)) / 2, uv.mean(1)
    quads, corners = [], []
    for k in range(4):
        j = (k - 1) % 4
        quads.append(np.stack([faces[:, k], mid[:, k], centre, mid[:, j]], 1))
        corners.append(np.stack([uv[:, k], half[:, k], middle, half[:, j]], 1))
    return np.stack(quads, 1).reshape(-1, 4), np.stack(corners, 1).reshape(-1, 4, 2), out


@cache
def pattern():
    """The shirt lying on the neutral skin: (faces, corner UVs, Net, triangles, shares, arm)."""
    m, co = human.load(), physique.base()
    region = body.paint_coordinates(co, body.skin_weights())[2]
    d = _inside(co, region[:, 0])
    keep = (d[m.faces].mean(1) > 0) & ~m.hidden[m.faces].any(1)
    used, faces = np.unique(m.faces[keep], return_inverse=True)
    faces, uv, p, arm = faces.reshape(-1, 4), m.uv[keep] * 1.6, co[used], region[used, 0]
    for level in range(2):
        net = Net(faces, len(p))
        for i in range(12 if level == 0 else 5):
            p = net.smooth(p, 1, np.where(net.rim, 0.5, 0.25))
            rim = np.nonzero(net.rim)[0]
            for _ in range(3):          # the open edges run exactly along the cut
                q, a, e = p[rim], arm[rim], 1e-4
                f = _inside(q, a)
                g = np.stack([(_inside(q + e * axis, a) - f) / e for axis in np.eye(3)], 1)
                p[rim] = _on_skin(q - g * (f / np.maximum((g * g).sum(1), 0.05))[:, None])[0]
        p = _on_skin(p)[0]
        if level == 0:
            faces, uv, both = _divide(faces, uv, np.concatenate([p, arm[:, None]], 1))
            p, arm = both[:, :3], both[:, 3]
    p, tri, share = _on_skin(p)
    return faces, uv, Net(faces, len(p)), tri, share, arm


def _skin(shape):
    """Positions and normals of the skin under each point of the shirt, on one of the builds."""
    co = physique.base() if shape is None else physique.shapes()[shape]
    _, _, _, tri, share, _ = pattern()
    p = (co[tri] * share[..., None]).sum(1)
    n = (human.normals(co)[tri] * share[..., None]).sum(1)
    return p, n / np.linalg.norm(n, axis=1, keepdims=True)


def _reach():
    """How far each point is from the hem and down the sleeve, on the neutral skin."""
    p, _ = _skin(None)
    arm = pattern()[5]
    return p[:, 2] - HEM, np.where(arm > 0.5, along_arm(p), 0.0)


@cache
def drape(shape):
    """The shirt without its folds."""
    net = pattern()[2]
    p, n = _skin(shape)
    up, s = _reach()
    wide = ramp((s - 0.04) / 0.16)
    room = 0.0065 + 0.0085 * wide * (1 - 0.6 * n[:, 2])         # sleeves are wide, and hang
    tuck = ramp(up / 0.024)
    room = room * tuck - 0.004 * (1 - tuck)
    q = p + n * room[:, None]
    for i in range(120):
        q = net.smooth(q, 1, np.where(net.rim, 0.0, 0.5))
        q += n * np.maximum(room - ((q - p) * n).sum(1), 0)[:, None]
    q = net.smooth(q, 3, np.where(net.rim, 0.0, 0.5))
    return q


# ------------------------------------------------------------------ what is sewn on

def _collar(q, faces, loop):
    """The turned-down collar: (columns, rows, 3) from its stand to the underside of its leaf."""
    from mathutils.bvhtree import BVHTree
    cloth = BVHTree.FromPolygons(q.tolist(), faces.tolist())
    n = human.normals(q, faces)
    line, normal = q[loop], n[loop]
    # evenly spaced places from the bottom of the open neck, up the left side, round and down again
    at = np.linspace(0, len(loop), 85)[2:-2]
    i, f = np.floor(at).astype(int), (at % 1)[:, None]
    pick = lambda v: v[i % len(loop)] * (1 - f) + v[(i + 1) % len(loop)] * f            # noqa: E731
    for _ in range(6):
        line = line * 0.5 + (np.roll(line, 1, 0) + np.roll(line, -1, 0)) * 0.25
        normal = normal * 0.5 + (np.roll(normal, 1, 0) + np.roll(normal, -1, 0)) * 0.25
    ahead = np.roll(line, -2, 0) - np.roll(line, 2, 0)
    # the corner at the bottom would turn the ends of the collar
    e, up, ahead = pick(line), pick(normal), pick(ahead)
    out = np.cross(ahead, up)
    out /= np.linalg.norm(out, axis=1, keepdims=True)
    out *= np.sign((out * (e - (0, 0, 1.75))).sum(1))[:, None]          # away from the neck
    for _ in range(10):
        out[1:-1] = out[1:-1] * 0.5 + (out[:-2] + out[2:]) * 0.25
    out /= np.linalg.norm(out, axis=1, keepdims=True)
    t = np.linspace(0, 1, len(at))
    side = np.minimum(t, 1 - t) * 2                             # 0 at the open ends, 1 at the back
    stand = 0.026 * ramp((side - 0.06) / 0.45)
    leaf = 0.064 - 0.024 * ramp(side / 0.9)
    lift = np.array((0, 0, 1.0))
    top = e - out * (0.35 * stand)[:, None] + lift * stand[:, None] + up * 0.003
    rows = [e + up * -0.002 + out * 0.004, e + up * 0.0015, top - out * 0.0012, top + lift * 0.0022 + out * 0.0018, top + out * 0.0050 - lift * 0.0002]

    def lay(reach, height):
        r = e + out * reach[:, None]
        hits = [cloth.find_nearest(v) for v in r.tolist()]
        return np.array([h[0] for h in hits]) + np.array([h[1] for h in hits]) * np.asarray(height).reshape(-1, 1)

    for k in np.linspace(0.22, 1, 8):
        belly = 0.0040 + 0.5 * stand * (1 - k) ** 2 + 0.0035 * np.sin(np.pi * k) * ramp(side / 0.3) + 0.0016 * (1 - ramp(side / 0.35)) * k
        rows.append(lay(leaf * k, belly))
    rows += [lay(leaf - 0.0004, 0.0024 + 0 * leaf), lay(leaf - 0.0030, 0.0016 + 0 * leaf), lay(leaf * 0.55, 0.0016 + 0 * leaf)]
    return np.stack(rows, 1)


def _grid(i):
    """The faces between the vertices of a grid (rows, columns)."""
    return np.stack([i[:-1, :-1], i[:-1, 1:], i[1:, 1:], i[1:, :-1]], -1).reshape(-1, 4)


def _button(q, faces, z):
    """A small round button with a raised rim, lying on the cloth in the middle of the chest."""
    from mathutils.bvhtree import BVHTree
    hit, n, _, _ = BVHTree.FromPolygons(q.tolist(), faces.tolist()).ray_cast((0.0, -0.6, z), (0.0, 1.0, 0.0))
    n = np.array(n) * (0, 1, 1)
    n = n / np.linalg.norm(n)
    up = np.array((0, 0, 1.0)) - n * n[2]
    up /= np.linalg.norm(up)
    a = np.linspace(0, 2 * np.pi, 19)[:-1]
    ring = np.cos(a)[:, None] * np.array((1.0, 0, 0)) + np.sin(a)[:, None] * up
    rows = [(5.6, 0.0), (5.8, 1.4), (5.3, 2.5), (4.5, 2.6), (3.9, 2.0), (2.0, 1.9), (0.05, 1.9)]
    return np.concatenate([np.array(hit) + ring * r * 0.001 + n * h * 0.001 for r, h in rows])


def build(armature, low=False):
    """The shirt. A `low` one leaves out the vertices of the last division, and half of what is sewn on."""
    from mathutils.kdtree import KDTree
    from .gear import ARM_AXIS, FINISH
    faces, uv, net, tri, share, arm = pattern()
    count = net.count
    folds = np.load(FOLDS)["folds"].astype(np.float64)
    assert len(folds) == count, "the pattern of the shirt changed: run blender/sources/drape_shirt.py again"
    loops = net.loops()
    start = _skin(None)[0]
    neck = next(k for k in loops if start[k, 2].mean() > 1.5)
    ends = [k for k in loops if (np.abs(start[k, 0]) > 0.25).all()]
    # the neck starts at its lowest point and goes up the left side
    neck = np.roll(neck, -int(np.argmin(start[neck, 2])))
    if start[neck[3], 0] < 0:
        neck = np.roll(neck[::-1], 1)
    stretch = {"gut": 0.55, "heavy": 0.35, "muscle": 0.25}

    def whole(shape):
        """All positions on one build: cloth, sleeve ends, collar, buttons."""
        p, n = _skin(shape)
        # a tight fit pulls the folds out of the belly
        flat = 1 - stretch.get(shape, 0) * physique.ball(start, (0, -0.10, 1.17), (0.20, 0.14, 0.17))
        q = drape(shape) + folds * flat[:, None]
        q += n * np.maximum(0.0035 * ramp(_reach()[0] / 0.03) - 0.004 * (1 - ramp(_reach()[0] / 0.02)) - ((q - p) * n).sum(1), 0)[:, None]
        cloth = human.normals(q, faces)
        parts = [q]
        for loop in ends:
            sign = np.sign(start[loop[0], 0])
            axis = ARM_AXIS * (sign, 1, 1)
            for back, inward in LINING:
                parts.append(q[loop] - axis * back - cloth[loop] * inward)
        parts.append(_collar(q, faces, neck).transpose(1, 0, 2).reshape(-1, 3))
        parts += [_button(q, faces, z) for z in BUTTONS]
        return parts

    base = whole(None)
    quads, corners, finish = [faces], [uv], [np.full(count, FINISH["cloth"])]
    if low:
        # _divide() starts each of its four faces with a corner of the one they came from
        quads, corners = [faces.reshape(-1, 4, 4)[:, :, 0]], [uv.reshape(-1, 4, 4, 2)[:, :, 0]]
    at = count
    weights = body.skin_weights()
    names = list(weights)
    table = (np.stack([weights[b] for b in names], 1)[tri] * share[..., None]).sum(1)
    tables = [table]
    depth = net.smooth(np.clip(-(folds * human.normals(base[0], faces)).sum(1) / 0.007 + 0.25, 0, 1)[:, None], 1)[:, 0]
    deep = [depth]
    part = 1
    for loop in ends:
        k = len(loop)
        rows = [loop, *(np.arange(k) + at + r * k for r in range(len(LINING)))]
        kept = np.isin(loop, quads[0])
        for r, (a, b) in enumerate(zip(rows, rows[1:])):
            a, b = a[kept], b[kept]
            quads.append(np.stack([a, b, np.roll(b, -1), np.roll(a, -1)], 1))
            around = np.linspace(0, 0.4, len(a) + 1)
            near, far = np.full(len(a), 0.004 * r), np.full(len(a), 0.004 * (r + 1))
            corners.append(np.stack([np.stack([around[:-1], near], 1), np.stack([around[:-1], far], 1),
                                     np.stack([around[1:], far], 1), np.stack([around[1:], near], 1)], 1))
            finish.append(np.full(k, FINISH["cloth"]))
            tables.append(table[loop])
            deep.append(np.full(k, min(0.3 + 0.35 * r, 1.0)))
            part += 1
        at += len(LINING) * k
    cloth = KDTree(count)
    for i, v in enumerate(base[0].tolist()):
        cloth.insert(v, i)
    cloth.balance()
    rows, columns = len(base[part]) // 81, 81
    collar = base[part].reshape(rows, columns, 3)
    every = 2 if low else 1
    f = _grid((np.arange(rows * columns).reshape(rows, columns) + at)[:, ::every])[:, ::-1]
    across = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(collar, axis=0), axis=2).mean(1))])
    along = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(collar[8], axis=0), axis=1))])
    g = np.stack(np.meshgrid(along[::every], across), -1)
    f_uv = np.stack([g[:-1, :-1], g[:-1, 1:], g[1:, 1:], g[1:, :-1]], 2).reshape(-1, 4, 2)[:, ::-1]
    quads.append(f)
    corners.append(f_uv)
    finish.append(np.full(rows * columns, FINISH["collar"]))
    lies = np.array([cloth.find(v)[1] for v in collar.reshape(-1, 3).tolist()]).reshape(rows, columns)
    lies[:5] = lies[1]              # the stand moves with the edge it is sewn to
    pull = table[lies.ravel()].reshape(rows, columns, -1)
    for _ in range(3):
        pull[:, 1:-1] = pull[:, 1:-1] * 0.5 + (pull[:, :-2] + pull[:, 2:]) * 0.25
        pull[5:-1] = pull[5:-1] * 0.5 + (pull[4:-2] + pull[6:]) * 0.25
    tables.append(pull.reshape(rows * columns, -1))
    deep.append(np.repeat(np.where(np.arange(rows) < 2, 0.6, np.where(np.arange(rows) > rows - 3, 0.9, 0.0)), columns))
    at += rows * columns
    for z, b in zip(BUTTONS, base[part + 1:]):
        rows = len(b) // 18
        i = np.arange(rows * 18).reshape(rows, 18) + at
        if low:
            i = i[1::2, ::3]
        f = np.stack([i[:-1], np.roll(i, -1, 1)[:-1], np.roll(i, -1, 1)[1:], i[1:]], -1).reshape(-1, 4)
        quads.append(f)
        corners.append(((b[f - at] - (0, 0, z))[..., [0, 2]]))
        finish.append(np.full(len(b), FINISH["button"]))
        near = int(np.argmin(np.linalg.norm(start - (0, start[np.abs(start[:, 0]) < 0.01, 1].min(), z), axis=1)))
        tables.append(np.tile(table[near], (len(b), 1)))
        deep.append(np.zeros(len(b)))
        at += len(b)

    co = np.concatenate(base)
    table = body.limit(np.concatenate(tables))
    weights = {b: table[:, i] for i, b in enumerate(names) if (table[:, i] > 0).any()}
    uv0, uv1, region = body.paint_coordinates(co, weights)
    region[:, 1], region[:, 2] = np.concatenate(deep), 0.0
    part = np.stack([np.full(len(co), body.PARTS["shirt"]), np.concatenate(finish)], 1)
    shapes = {s: np.concatenate(whole(s)) for s in FITTED}
    quads, kept = np.concatenate(quads), np.arange(len(co))
    if low:
        kept, quads = np.unique(quads, return_inverse=True)
        quads = quads.reshape(-1, 4)
    return body.make("shirt", co[kept], quads, armature, {b: w[kept] for b, w in weights.items()}, {s: p[kept] for s, p in shapes.items()},
                     [uv0[kept], uv1[kept], np.concatenate(corners).reshape(-1, 2), part[kept]], region[kept], "shirt")
