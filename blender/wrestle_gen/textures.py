"""Every texture of the wrestlers' skin and clothes, computed from the body and from noise.

On the body's atlas (UV2; the left half of the body reuses the right half's texels):
  body_normal_m, body_normal_f   what the sculpts have that the game's mesh is too coarse for, with
                                 veins, lip lines and creases added
  body_definition_m, _f          the lines between the muscles of a hard body, as slopes for the shader to add
  body_mask     R = how open the surface is (creases and hollows are dark), G = blood under the skin
                (0.5 = average), B = lips, A = eyebrow hair
  cloth_folds                    the tension folds of tight cloth
  body_mask2    R = hollows (over 0.5) and crests of the muscles, G = short hair on the scalp, B = beard shadow,
                A = greasy skin (forehead and nose)
Tiling, all in metres so that they can be laid over anything:
  skin_detail   RG = normal of pores and fine creases, B = pores, A = blotches
  cloth_detail  RG = normal of a stretch knit, B = its threads, A = wrinkles
  leather_detail RG = normal of a grained leather, B = its creases, A = scuffs
"""
from functools import cache

import numpy as np

from . import human, physique, raster
from .physique import ball, ramp, span
from .util import GENERATED

SIZE = 2048
FOLDER = GENERATED / "textures"
SKIN_TILE, CLOTH_TILE, LEATHER_TILE = 0.08, 0.05, 0.10          # metres that one repeat covers
DEFINITION = 2.2            # how many times over a hard body's muscles stand out in the definition map
STOMACH = np.array((0.0062, -physique.STOMACH))                 # metres the drawn muscles rise, less what the mesh has of them


# ------------------------------------------------------------------ the body's atlas

def _half():
    """The faces of the left half, which the atlas is packed for."""
    m = human.load()
    return np.nonzero(physique.base()[m.faces].mean(1)[:, 0] > 0)[0]


def _frames(p, uv, n):
    """Gradients of the texture coordinates over the surface at each corner of quads: `p` (Q, 4, 3),
    `uv` (Q, 4, 2) and `n` (Q, 4, 3) -> (Q, 4, 3) for u and for v. The game's shader finds the same
    ones from screen derivatives."""
    a, b = np.roll(p, -1, 1) - p, np.roll(p, 1, 1) - p
    ua, ub = np.roll(uv, -1, 1) - uv, np.roll(uv, 1, 1) - uv
    a, b = a - (a * n).sum(-1, keepdims=True) * n, b - (b * n).sum(-1, keepdims=True) * n
    ga, gb = np.cross(b, n), np.cross(n, a)
    det = (a * ga).sum(-1, keepdims=True)
    det = np.where(np.abs(det) < 1e-14, 1e-14, det)
    return (ga * ua[..., :1] + gb * ub[..., :1]) / det, (ga * ua[..., 1:] + gb * ub[..., 1:]) / det


def _bilinear(values, s, t):
    """(Q, 4, C) corner values at a grid of positions inside each quad -> (Q, S, T, C)."""
    a, b, c, d = (values[:, i, None, None] for i in range(4))
    s, t = s[None, :, None, None], t[None, None, :, None]
    return (a * (1 - s) + b * s) * (1 - t) + (d * (1 - s) + c * s) * t


@cache
def _layout():
    """What every bake needs: the packed quads, their corners' positions, coordinates and the size of
    the texture on the body there (texture widths per metre)."""
    m, co = human.load(), physique.base()
    q = _half()
    f = m.faces[q]
    n = human.normals(co)
    gu, gv = _frames(co[f], m.uv[q], n[f])
    scale = np.maximum(np.linalg.norm(gu, axis=-1), np.linalg.norm(gv, axis=-1))
    return q, f, m.uv[q], np.median(scale, 1)


def paint(values):
    """A field on the cage's vertices (N, C), drawn on the atlas."""
    q, f, uv, _ = _layout()
    corner = np.arange(len(q) * 4).reshape(-1, 4)
    tris = np.concatenate([corner[:, [0, 1, 2]], corner[:, [0, 2, 3]]])
    values = values.reshape(len(values), -1)
    return raster.fill(SIZE, uv.reshape(-1, 2), tris, values[f].reshape(-1, values.shape[1]))


@cache
def _metres():
    """The body's rest position and the texture's scale on every texel of the atlas."""
    q, f, uv, scale = _layout()
    corner = np.arange(len(q) * 4).reshape(-1, 4)
    tris = np.concatenate([corner[:, [0, 1, 2]], corner[:, [0, 2, 3]]])
    data = np.concatenate([physique.base()[f].reshape(-1, 3), np.repeat(scale, 4)[:, None], human.normals(physique.base())[f].reshape(-1, 3)], 1)
    return raster.fill(SIZE, uv.reshape(-1, 2), tris, data)


@cache
def _sculpt(sex):
    """The full sculpt's vertices, its quads, and which vertices lie in a grid on each quad of the cage."""
    d = np.load(human.SOURCE)
    grid = d["grid"].astype(np.int64)
    quads = np.stack([grid[:, :-1, :-1], grid[:, 1:, :-1], grid[:, 1:, 1:], grid[:, :-1, 1:]], -1).reshape(-1, 4)
    return d[sex].astype(np.float64), quads, grid


def _on_sculpt(sex, values):
    """A field on the cage's vertices, carried to those of the full sculpt."""
    fine, _, grid = _sculpt(sex)
    s = np.linspace(0, 1, grid.shape[1])
    values = values.reshape(len(values), -1)
    out = np.zeros((len(fine), values.shape[1]))
    out[grid] = _bilinear(values[human.load().faces], s, s)
    return out


@cache
def _muscles(sex):
    """How each vertex of the full sculpt lies over the same body with its muscles smoothed away. The head,
    the hands and the feet have none."""
    fine, quads, _ = _sculpt(sex)
    broad = _on_sculpt(sex, human.smooth(human.load().co[sex], 36, 0.6))
    ends = np.unique(np.sort(np.concatenate([quads[:, [i, (i + 1) % 4]] for i in range(4)]), 1), axis=0)
    a, b = ends.T
    count = np.bincount(ends.ravel(), minlength=len(fine))[:, None]
    for _ in range(40):         # until the cage's own facets are gone
        total = np.stack([np.bincount(a, broad[b, c], len(fine)) + np.bincount(b, broad[a, c], len(fine)) for c in range(3)], 1)
        broad += 0.6 * (total / count - broad)
    head, hands, feet = physique._parts()
    return (fine - broad) * _on_sculpt(sex, (1 - head) * (1 - hands) * (1 - feet))


def _seen(sex, surfaces, field):
    """Surfaces that share the full sculpt's vertices, as seen from the game's mesh: for each the (x, y) of
    its normal in the texture's own directions, on the atlas. Then a field on the same vertices, and which
    texels were reached."""
    m = human.load()
    _, quads, grid = _sculpt(sex)
    k = grid.shape[1]
    q = _half()
    f, uv = m.faces[q], m.uv[q]
    co = m.co[sex]
    n = human.normals(co)[f]
    gu, gv = _frames(co[f], uv, n)
    s = np.linspace(0, 1, k)
    # everything at the sculpt's own vertices inside each quad
    low, gu, gv = (_bilinear(v, s, s) for v in (n, gu, gv))
    low /= np.linalg.norm(low, axis=-1, keepdims=True)
    size = np.maximum(np.linalg.norm(gu, axis=-1), np.linalg.norm(gv, axis=-1))[..., None]
    frame = np.stack([gu / size, gv / size, low], -1)
    local = np.linalg.solve(frame, np.stack([human.normals(co, quads)[grid[q]] for co in surfaces], -1))
    local /= np.linalg.norm(local, axis=-2, keepdims=True)
    local = np.swapaxes(local[..., :2, :], -1, -2).reshape(-1, 2 * len(surfaces))
    at = _bilinear(uv, s, s).reshape(-1, 2)
    index = np.arange(len(q) * k * k).reshape(len(q), k, k)
    cells = np.stack([index[:, :-1, :-1], index[:, 1:, :-1], index[:, 1:, 1:], index[:, :-1, 1:]], -1).reshape(-1, 4)
    tris = np.concatenate([cells[:, [0, 1, 2]], cells[:, [0, 2, 3]]])
    out, done = raster.fill(SIZE, at, tris, np.concatenate([local, field[grid[q]].reshape(-1, 1)], 1))
    return *np.split(out[..., :-1], len(surfaces), 2), out[..., -1], done


def _tilt(skin, height):
    """The (x, y) of the normal that a height in metres on the skin adds, on the atlas. Texels at the edge of a piece
    only look inwards, or its seam would show."""
    h, slopes = skin.picture(height), []
    for axis, step in ((1, -1), (0, 1)):            # to the right and up
        ahead, behind = np.roll(skin.done, step, axis), np.roll(skin.done, -step, axis)
        rise = (np.roll(h, step, axis) - h) * ahead + (h - np.roll(h, -step, axis)) * behind
        slopes.append(rise / np.maximum(ahead.astype(int) + behind, 1))
    return -np.stack(slopes, -1) * SIZE * skin.picture(skin.scale)[..., None]


# ------------------------------------------------------------------ finding places on the body

@cache
def _surface():
    from mathutils.bvhtree import BVHTree
    m, co = human.load(), physique.base()
    f = m.faces[_half()]
    return BVHTree.FromPolygons(co.tolist(), f.tolist())


def snap(points):
    """Points moved to the nearest place on the body's left half."""
    tree = _surface()
    return np.array([tree.find_nearest(p)[0] for p in np.atleast_2d(points).tolist()])


def limb(bone, t, degrees):
    """The skin around a left limb: `t` along the bone, turned from its outer side (0) over the front
    (90) to its inner side (180)."""
    head, tail = (np.array(v) for v in (human.rig.head(f"{bone}.L"), human.rig.tail(f"{bone}.L")))
    axis = (tail - head) / np.linalg.norm(tail - head)
    outer = np.array((0.64, 0.0, 0.76)) if bone in ("upper_arm", "forearm", "hand") else np.array((1.0, 0.0, 0.0))
    outer = outer - axis * (outer @ axis)
    outer /= np.linalg.norm(outer)
    front = np.array((0.0, -1.0, 0.0))
    front = front - axis * (front @ axis) - outer * (front @ outer)
    front /= np.linalg.norm(front)
    a = np.radians(degrees)
    way = outer * np.cos(a) + front * np.sin(a)
    centre = head + (tail - head) * t
    hit = _surface().ray_cast((centre + way * 0.16).tolist(), (-way).tolist(), 0.16)[0]
    return np.array(hit) if hit is not None else snap(centre + way * 0.05)[0]


def curve(points, count=40):
    """A smooth line through points, laid on the skin."""
    p = np.asarray(points, np.float64)
    p = np.concatenate([[2 * p[0] - p[1]], p, [2 * p[-1] - p[-2]]])
    out = []
    n = len(p) - 3
    for x in np.linspace(0, n, count):
        i = min(int(x), n - 1)
        t = x - i
        a, b, c, d = p[i:i + 4]
        out.append(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t ** 2 + (3 * b - a - 3 * c + d) * t ** 3))
    return snap(np.array(out))


def to_atlas(points):
    """Texture coordinates of points on the left half's skin."""
    m, co = human.load(), physique.base()
    q = _half()
    out = []
    for p in np.atleast_2d(points):
        hit, _, i, _ = _surface().find_nearest(p.tolist())
        corner, uv = co[m.faces[q[i]]], m.uv[q[i]]
        # the quad as two triangles
        best = None
        for tri in ((0, 1, 2), (0, 2, 3)):
            a, b, c = corner[list(tri)]
            g = np.stack([b - a, c - a], 1)
            w = np.linalg.lstsq(g, np.array(hit) - a, rcond=None)[0]
            w = np.array([1 - w.sum(), *w])
            if best is None or w.min() > best[0]:
                best = (w.min(), w @ uv[list(tri)])
        out.append(best[1])
    return np.array(out)


def lattice(p, seed):
    """Smooth random values 0..1 in space, one cell per unit."""
    i = np.floor(p).astype(np.int64)
    f = p - i
    f = f * f * (3 - 2 * f)
    out = np.zeros(len(p))
    for corner in range(8):
        d = np.array([(corner >> k) & 1 for k in range(3)])
        h = ((i + d) * (73856093, 19349663, 83492791)).sum(1) + seed * 2654435761
        h = (h ^ (h >> 13)) * 1274126177 & 0xffffffff
        h = ((h ^ (h >> 16)) & 0xffff) / 65535.0
        out += h * np.prod(np.where(d == 1, f, 1 - f), axis=1)
    return out


def cloud(p, seed, octaves=3):
    return sum(lattice(p * 2 ** k, seed + k) * 0.5 ** k for k in range(octaves)) / sum(0.5 ** k for k in range(octaves))


class Skin:
    """The atlas's used texels as a list of places on the body, for drawing on."""

    def __init__(self):
        data, self.done = _metres()
        flat = data[self.done]
        self.p, self.scale, self.n = flat[:, :3], flat[:, 3], flat[:, 4:7]
        self.height = np.zeros(len(self.p))

    def picture(self, values, empty=0.0):
        out = np.full((SIZE, SIZE), float(empty))
        out[self.done] = values
        return out

    def distance(self, line, reach):
        """Distance from a line on the skin and how far along it (0..1), for the texels within reach."""
        on = np.nonzero(((self.p > line.min(0) - reach) & (self.p < line.max(0) + reach)).all(1))[0]
        p = self.p[on]
        best, along = np.full(len(on), np.inf), np.zeros(len(on))
        step = np.linalg.norm(np.diff(line, axis=0), axis=1)
        start = np.concatenate([[0], np.cumsum(step)])
        for a, b, s0, ln in zip(line, line[1:], start, step):
            if ln < 1e-9:
                continue
            t = np.clip((p - a) @ (b - a) / ln ** 2, 0, 1)
            d = np.linalg.norm(p - a - t[:, None] * (b - a), axis=1)
            near = d < best
            best[near], along[near] = d[near], (s0 + t[near] * ln) / start[-1]
        return on, best, along

    def ridge(self, points, half, height, ends=0.12):
        """A raised (or, with a negative height, sunken) line on the skin, thinning out at its ends."""
        on, d, along = self.distance(curve(points), 4 * half)
        fade = ramp(along / ends) * ramp((1 - along) / ends) if ends else 1.0
        self.height[on] += height * fade * np.exp(-0.5 * (d / half) ** 2)


# ------------------------------------------------------------------ what is drawn on the skin

def _veins(skin):
    def along(*path):
        return [limb(*p) for p in path]

    fore, up, hand = "forearm", "upper_arm", "hand"
    veins = [
        # over the forearm from the thumb side of the wrist, up the outside of the biceps
        along((fore, 0.98, 60), (fore, 0.80, 72), (fore, 0.62, 98), (fore, 0.42, 112), (fore, 0.22, 122), (fore, 0.04, 128),
              (up, 0.90, 108), (up, 0.72, 84), (up, 0.52, 70), (up, 0.34, 64), (up, 0.18, 72)),
        along((fore, 0.60, 100), (fore, 0.48, 138), (fore, 0.30, 158), (fore, 0.10, 166), (up, 0.92, 150), (up, 0.74, 158)),
        along((fore, 0.42, 112), (fore, 0.34, 92), (fore, 0.22, 70), (fore, 0.10, 62)),
        along((fore, 0.97, -35), (fore, 0.80, -18), (fore, 0.62, 2), (fore, 0.46, 30), (fore, 0.34, 52), (fore, 0.24, 72)),
        along((fore, 0.62, 2), (fore, 0.50, -22), (fore, 0.34, -30), (fore, 0.18, -20)),
        along((fore, 0.93, 170), (fore, 0.75, 178), (fore, 0.55, 168), (fore, 0.34, 158)),
        along((up, 0.52, 70), (up, 0.44, 98), (up, 0.36, 122)),
        # the back of the hand
        along((hand, 0.95, 24), (hand, 0.60, 14), (hand, 0.25, 26), (fore, 0.98, 60)),
        along((hand, 0.98, -8), (hand, 0.62, -10), (hand, 0.30, 4), (hand, 0.02, 10), (fore, 0.92, -10)),
        along((hand, 0.95, -36), (hand, 0.66, -28), (hand, 0.30, -30), (fore, 0.97, -35)),
        along((hand, 0.62, -10), (hand, 0.45, -24), (hand, 0.30, -30)),
        # neck and temple
        [(0.058, -0.006, 1.688), (0.060, -0.018, 1.655), (0.058, -0.030, 1.62), (0.055, -0.040, 1.59)],
        [(0.080, -0.030, 1.800), (0.078, -0.046, 1.818), (0.072, -0.052, 1.836), (0.066, -0.050, 1.856)],
        [(0.078, -0.046, 1.818), (0.080, -0.036, 1.832), (0.074, -0.034, 1.850)],
    ]
    for path in veins:
        small = max(p[2] for p in np.atleast_2d(path)) > 1.6
        skin.ridge(path, 0.0010 if small else 0.0017, 0.00020 if small else 0.00050, 0.18)


def _creases(skin):
    """Folds that a living face and hand have."""
    line = skin.ridge
    line([(0.0205, -0.092, 1.7620), (0.0262, -0.088, 1.7520), (0.0318, -0.083, 1.7420), (0.0370, -0.076, 1.7310)], 0.0016, -0.00042, 0.25)      # nose to mouth
    line([(0.0370, -0.076, 1.7290), (0.0385, -0.074, 1.7200), (0.0375, -0.074, 1.7110)], 0.0014, -0.00022, 0.3)
    line([(0.0220, -0.082, 1.7795), (0.0300, -0.083, 1.7755), (0.0390, -0.080, 1.7755), (0.0460, -0.074, 1.7790)], 0.0015, -0.00028, 0.3)      # under the eye
    line([(0.0170, -0.092, 1.7830), (0.0230, -0.088, 1.7770), (0.0300, -0.084, 1.7710)], 0.0013, -0.00014, 0.35)
    for a, b, c in (((0.0530, 1.7905), (0.0590, 1.7930), (0.0650, 1.7965)), ((0.0535, 1.7880), (0.0600, 1.7880), (0.0665, 1.7890)),
                    ((0.0530, 1.7855), (0.0590, 1.7830), (0.0650, 1.7805))):                          # crow's feet
        line([(x, -0.070, z) for x, z in (a, b, c)], 0.0007, -0.00016, 0.3)
    for z, bend in ((1.8290, 0.0022), (1.8385, 0.0026), (1.8475, 0.0030)):                               # forehead
        line([(0.0, -0.100, z), (0.018, -0.098, z + bend), (0.036, -0.090, z + 0.4 * bend), (0.050, -0.080, z - bend)], 0.0013, -0.00007, 0.25)
    line([(0.0042, -0.103, 1.8060), (0.0052, -0.103, 1.8130), (0.0044, -0.102, 1.8210)], 0.0012, -0.00016, 0.3)                          # between the brows
    line([(0.0, -0.097, 1.7115), (0.012, -0.095, 1.7105), (0.022, -0.090, 1.7075)], 0.0022, -0.00030, 0.2)                               # over the chin
    for z in (1.640, 1.618):                                                                              # round the neck
        line([(0.0, -0.045, z), (0.030, -0.040, z + 0.004), (0.055, -0.010, z + 0.014)], 0.0017, -0.00016, 0.35)
    # the lips' own fine lines
    x, y, z = np.abs(skin.p[:, 0]), skin.p[:, 1], skin.p[:, 2]
    lips = lip_colour(skin.p)
    on = np.nonzero(lips > 0.02)[0]
    q = skin.p[on]
    phase = cloud(q * (900, 160, 220), 5, 2)
    skin.height[on] += lips[on] * 0.00022 * (np.abs(2 * phase - 1) - 0.5)
    # finger joints and knuckles: short folds across the back of each finger
    for finger, joints in human.rig.FINGER_JOINTS.items():
        chain = [np.array(human.rig.head("thumb.L"))] if finger == "thumb" else []
        chain += [np.array(j) for j in joints]
        for a, b in zip(chain, chain[1:]):
            axis = (b - a) / np.linalg.norm(b - a)
            near = np.nonzero(np.linalg.norm(skin.p - a, axis=1) < 0.015)[0]
            d = skin.p[near] - a
            t = d @ axis
            back = ramp((skin.n[near] @ np.array((0.64, 0.0, 0.76)) + 0.2) / 0.5)
            wave = np.cos(t / 0.0021 * 2 * np.pi + 1.6 * cloud(skin.p[near] * 260, 9, 2))
            skin.height[near] -= 0.00013 * back * (0.5 + 0.5 * wave) * np.exp(-0.5 * (t / 0.0042) ** 2)
    # loose skin over the elbow and the kneecap
    for centre, r in ((limb("forearm", 0.02, -45), 0.030), (limb("shin", 0.0, 90), 0.045)):
        near = np.nonzero(np.linalg.norm(skin.p - centre, axis=1) < 4 * r)[0]
        w = np.exp(-0.5 * (np.linalg.norm(skin.p[near] - centre, axis=1) / r) ** 2)
        skin.height[near] -= 0.00024 * w * np.abs(2 * cloud(skin.p[near] * (60, 60, 190), 13, 3) - 1) ** 0.6


def lip_colour(p):
    """1 on the red of the lips."""
    x, y, z = np.abs(p[:, 0]), p[:, 1], p[:, 2]
    reach = np.clip(x / 0.0325, 0, 1)
    seam = 1.7289 - 0.0024 * reach ** 2 + 0.0008 * reach ** 6
    bow = 0.0098 + 0.0016 * np.exp(-((x - 0.0065) / 0.0045) ** 2) - 0.0012 * np.exp(-(x / 0.003) ** 2)
    top = seam + bow * (1 - reach ** 2.1) ** 0.9
    low = seam - 0.0098 * (1 - reach ** 2.6) ** 0.75
    d = np.minimum(top - z, z - low)
    return ramp((d + 0.0012) / 0.0022) * (y < -0.070) * (x < 0.033)


def _occlusion():
    """How much of the sky each of the cage's vertices sees, up to a hand's width away."""
    m, co = human.load(), physique.base()
    from mathutils.bvhtree import BVHTree
    tree = BVHTree.FromPolygons(co.tolist(), m.faces.tolist())
    n = human.normals(co)
    count = 40
    i = np.arange(count) + 0.5
    r, a = np.sqrt(i / count), i * 2.399963
    rays = np.stack([r * np.cos(a), r * np.sin(a), np.sqrt(1 - r ** 2)], 1)
    left = np.nonzero(co[:, 0] > -1e-6)[0]
    side = np.where(np.abs(n[left, 2:3]) < 0.9, [[0, 0, 1.0]], [[1.0, 0, 0]])
    tx = np.cross(side, n[left])
    tx /= np.linalg.norm(tx, axis=1, keepdims=True)
    ty = np.cross(n[left], tx)
    reach = 0.11
    open_ = np.ones(len(co))
    start = co[left] + n[left] * 0.0007
    way = rays[:, 0][None, :, None] * tx[:, None] + rays[:, 1][None, :, None] * ty[:, None] + rays[:, 2][None, :, None] * n[left][:, None]
    cast = tree.ray_cast
    for v, s, ds in zip(left.tolist(), start.tolist(), way.tolist()):
        lost = 0.0
        for d in ds:
            hit = cast(s, d, reach)[3]
            if hit is not None:
                lost += 1 - (hit / reach) ** 1.5
        open_[v] = 1 - lost / count
    open_ = np.minimum(open_, open_[m.mirror])
    return human.smooth(open_, 2)


def _blood(skin):
    """Where the skin is redder (over 0.5) or paler."""
    p, n = skin.p, skin.n
    x, y, z = p.T
    b = np.full(len(p), 0.5)

    def add(centre, radii, amount):
        d = (p - centre) / radii
        b[:] += amount * np.exp(-0.5 * (d * d).sum(1))

    add((0.050, -0.075, 1.757), (0.016, 0.022, 0.013), 0.20)        # cheeks
    add((0.0, -0.118, 1.762), (0.012, 0.012, 0.010), 0.26)          # nose
    add((0.018, -0.098, 1.757), (0.007, 0.012, 0.008), 0.20)
    add((0.034, -0.088, 1.790), (0.018, 0.014, 0.010), 0.10)        # eyelids
    add((0.0, -0.100, 1.693), (0.018, 0.02, 0.012), 0.06)
    add((0.020, -0.090, 1.850), (0.05, 0.03, 0.025), -0.07)         # forehead
    add((0.030, -0.080, 1.700), (0.035, 0.03, 0.020), -0.07)
    b += 0.34 * ramp((x - 0.083) / 0.010) * span(z, 1.735, 1.805, 0.01) * (x < 0.12)       # ears
    add((0.0, -0.09, 1.49), (0.12, 0.06, 0.05), 0.10)               # below the collar bones
    add((0.17, 0.02, 1.55), (0.07, 0.06, 0.03), 0.10)               # shoulders
    add(limb("forearm", 0.0, -45), (0.03, 0.03, 0.03), 0.20)        # elbow
    add(limb("shin", 0.02, 90), (0.045, 0.04, 0.045), 0.16)         # knee
    add(limb("upper_arm", 0.55, 190), (0.07, 0.05, 0.07), -0.12)    # inner arm
    for finger, joints in human.rig.FINGER_JOINTS.items():
        for j, amount in zip(joints, (0.16, 0.14, 0.24)):
            add(j, (0.011,) * 3, amount)
    palm = ramp((x - 0.655) / 0.03) * ramp((n @ np.array((-0.64, 0, -0.76)) - 0.1) / 0.5)
    b += 0.16 * palm
    b += 0.14 * ramp((0.05 - z) / 0.04)
    # broken up at two sizes: the larger patches worked out on the mesh, so that no seam shows
    patches = paint(cloud(np.abs(physique.base()) * 26 + 7, 21))[0][..., 0][skin.done]
    return b + 0.24 * (patches - 0.5) + 0.16 * (raster.noise((SIZE, SIZE), 64, 25, 3)[skin.done] - 0.5)


def brow_line(t):
    """Middle of the left eyebrow (x, z) from its inner end (0) to the tail (1), and its half-width."""
    t = np.asarray(t, np.float64)
    x = 0.0105 + 0.0485 * t
    z = 1.8085 + 0.0118 * np.sin(np.clip(t / 0.66, 0, 1) * np.pi / 2) ** 1.3 - 0.0125 * np.clip((t - 0.58) / 0.42, 0, 1) ** 1.6
    half = 0.0050 * (0.74 + 0.26 * ramp(t / 0.2)) * (1 - 0.66 * ramp((t - 0.50) / 0.50))
    return x, z, half


def _front(x, z):
    """Places on the front of the face at (x, z)."""
    tree = _surface()
    out = []
    for a, b in np.stack([x, z], 1).tolist():
        hit = tree.ray_cast((max(a, 1e-4), -0.3, b), (0, 1, 0), 0.4)[0]
        out.append(hit)
    return np.array(out)


def _brows():
    """Eyebrows, hair by hair."""
    rng = np.random.default_rng(7)
    lines, widths = [], []
    count = 760
    t = (np.arange(count) + rng.random(count)) / count
    t = t ** 0.9
    x, z, half = brow_line(t)
    v = rng.uniform(-1, 1, count)
    root_x, root_z = x + rng.normal(0, 0.0006, count), z + v * half - 0.0008
    # hairs stand up at the inner end and lie back along the line further out; both edges lean in
    angle = np.radians(78 - 72 * ramp(t / 0.42) - 26 * ramp((t - 0.55) / 0.45)) - 0.35 * v * ramp(t / 0.3) + rng.normal(0, 0.14, count)
    length = (0.0052 + 0.0030 * ramp(t / 0.4) - 0.0022 * ramp((t - 0.7) / 0.3)) * rng.uniform(0.75, 1.2, count)
    steps = np.linspace(0, 1, 4)
    bend = -0.35 * ramp(t / 0.3)
    px = root_x[:, None] + length[:, None] * steps * np.cos(angle[:, None] + bend[:, None] * steps)
    pz = root_z[:, None] + length[:, None] * steps * np.sin(angle[:, None] + bend[:, None] * steps)
    uv = to_atlas(_front(px.ravel(), pz.ravel())).reshape(count, 4, 2)
    ok = np.linalg.norm(np.diff(uv, axis=1), axis=2).max(1) < 0.02
    width = np.array([1.25, 1.2, 1.0, 0.45]) * rng.uniform(0.8, 1.25, (count, 1))
    return raster.strokes(SIZE, uv[ok], width[ok])


def _ear(p):
    """1 on the ear."""
    x, y, z = np.abs(p[:, 0]), p[:, 1], p[:, 2]
    return ramp((x - 0.0745) / 0.003) * ramp((y + 0.0085) / 0.003) * ramp((0.036 - y) / 0.004) * span(z, 1.738, 1.799, 0.003)


@cache
def _hairline():
    """The edge of the hair round the head, from the forehead (0 degrees) to the nape (180): angles, heights and slope.
    A sideburn comes down in front of the ear, which spans 79 to 101 degrees, and the rest follows the ear's outline."""
    at = np.linspace(0, 180, 361)
    z = np.interp(at, *zip((0, 1.8650), (14, 1.8655), (26, 1.8690), (36, 1.8670), (44, 1.8560), (50, 1.8400), (56, 1.8240),
                           (60, 1.8130), (62.5, 1.8000), (64.5, 1.7790), (66, 1.7735), (76, 1.7720), (78, 1.7770), (80, 1.7920),
                           (84, 1.7960), (89, 1.7980), (93, 1.7960), (96, 1.7920), (99, 1.7850), (101, 1.7780), (103, 1.7660),
                           (105, 1.7550), (108, 1.7470), (113, 1.7410), (121, 1.7330), (132, 1.7240), (146, 1.7150),
                           (162, 1.7090), (180, 1.7060)))
    soft = np.exp(-0.5 * (np.arange(-12, 13) / 3.2) ** 2)               # rounds the corners off
    z = np.convolve(np.concatenate([z[12:0:-1], z, z[-2:-14:-1]]), soft / soft.sum(), "valid")
    return at, z, np.gradient(z, at * 0.00139)                          # metres round the head per degree


def hairline(p):
    """1 where hair grows on the scalp, with a natural hairline: sideburns in front of the ears, a rounded nape."""
    x, y, z = np.abs(p[:, 0]), p[:, 1], p[:, 2]
    around = np.degrees(np.arctan2(x, -(y - 0.01)))
    at, line, slope = _hairline()
    far = (z - np.interp(around, at, line)) / np.sqrt(1 + np.interp(around, at, slope) ** 2)
    head = (x < 0.13) & (z > 1.69)
    out = np.where(head & (far >= 0.012), 1.0, 0.0)
    on = np.nonzero(head & (np.abs(far) < 0.012))[0]
    out[on] = ramp((far[on] + 0.004 * (cloud(p[on] * 160, 31, 2) - 0.5)) / 0.0075)
    return out


def beard(p):
    """1 where a beard would grow: jaw, chin, upper lip and the lower cheeks."""
    x, y, z = np.abs(p[:, 0]), p[:, 1], p[:, 2]
    top = np.interp(x, (0, 0.012, 0.024, 0.036, 0.050, 0.064, 0.080), (1.7495, 1.7500, 1.7480, 1.7300, 1.7330, 1.7520, 1.7800))
    under = np.interp(y, (-0.09, -0.05, -0.02, 0.01), (1.672, 1.655, 1.668, 1.700))
    w = ramp((top - z) / 0.007) * ramp((z - under) / 0.012) * ramp((0.012 - y) / 0.012)
    w *= (1 - ramp((lip_colour(p) - 0.05) / 0.4)) * (1 - _ear(p))
    # bare patches either side of the tuft under the lip
    w *= 1 - 0.75 * np.exp(-0.5 * (((x - 0.016) / 0.006) ** 2 + ((z - 1.713) / 0.005) ** 2))
    return w


def _folds(skin):
    """Tension folds of tight cloth, as height 0..1: across the hip crease, behind the knee, at the ankle,
    at the waist and running into the armpit."""
    p = skin.p
    x, y, z = np.abs(p[:, 0]), p[:, 1], p[:, 2]
    out = np.zeros(len(p))
    for w, across, spacing, seed in (
            (0.9 * np.exp(-0.5 * (((z - 0.90 - 0.75 * (x - 0.05)) / 0.030) ** 2)) * ramp((0.02 - y) / 0.06), (0.35, 0, 1), 0.020, 51),
            (0.7 * np.exp(-0.5 * ((z - 0.855) / 0.028) ** 2) * ramp((y - 0.01) / 0.05), (0, 0, 1), 0.019, 53),
            (0.9 * np.exp(-0.5 * ((z - 0.545) / 0.045) ** 2) * ramp((y + 0.005) / 0.03), (0, 0, 1), 0.017, 55),
            (0.45 * np.exp(-0.5 * ((z - 0.545) / 0.06) ** 2) * ramp((-y) / 0.03), (0.3, 0, 1), 0.024, 57),
            (0.8 * span(z, 0.10, 0.17, 0.05), (0, 0.2, 1), 0.018, 59),
            (0.55 * np.exp(-0.5 * ((z - 1.12) / 0.05) ** 2) * ramp((x - 0.05) / 0.07) * (x < 0.3), (0.25, 0, 1), 0.024, 61),
            (0.6 * np.exp(-0.5 * (np.linalg.norm(p - (0.17, -0.06, 1.42), axis=1) / 0.05) ** 2), (-0.5, 0, 1), 0.020, 63)):
        on = np.nonzero(w > 0.02)[0]
        d = np.asarray(across, np.float64)
        d /= np.linalg.norm(d)
        # long, branching ridges: noise squeezed along one direction
        long = p[on] - (p[on] @ d)[:, None] * d
        q = long / (5.5 * spacing) + ((p[on] @ d) / spacing)[:, None] * d
        ridge = 1 - np.abs(2 * cloud(q, seed, 2) - 1) / 0.55
        out[on] = np.maximum(out[on], w[on] * np.clip(ridge, 0, 1) ** 1.6)
    return np.clip(out, 0, 1)


def _nails(p, n):
    """1 on the finger nails."""
    out = np.zeros(len(p))
    for joints in human.rig.FINGER_JOINTS.values():
        a, b = np.array(joints[1]), np.array(joints[2])
        axis = (b - a) / np.linalg.norm(b - a)
        near = np.nonzero(np.linalg.norm(p - b, axis=1) < 0.02)[0]
        d = p[near] - a
        t = d @ axis / np.linalg.norm(b - a)
        back = n[near] @ np.array((0.64, 0.0, 0.76))
        out[near] = np.maximum(out[near], ramp((t - 0.52) / 0.08) * ramp((1.12 - t) / 0.08) * ramp((back - 0.62) / 0.12))
    return out


def build_body_maps():
    skin = Skin()
    _creases(skin)
    _veins(skin)
    hollow = 1 - np.clip(-skin.height / 0.0005, 0, 0.35)
    # skin is never quite even
    texture = raster.noise((SIZE, SIZE), 128, 71, 3)[skin.done]
    skin.height += 0.00010 * (texture - 0.5) * 0.85 / np.maximum(skin.scale, 0.5)
    brows = _brows()
    skin.height += 0.00018 * brows[skin.done]
    added = _tilt(skin, skin.height)
    # the stomach and the legs are drawn from their shapes: the sculpts' are plain, and the mesh is too coarse for more
    stomach = np.stack([physique.stomach(skin.p, crisp) for crisp in (True, False)])
    wall = _on_sculpt("male", physique.abdomen(physique.base()))
    leg, between = physique.legs(skin.p, True)
    drawn = STOMACH @ stomach + leg - physique.legs(skin.p)[0]
    blocks = _tilt(skin, drawn)
    hollows = {}
    for sex in ("male", "female"):
        fine, muscles = _sculpt(sex)[0], _muscles(sex) * (1 - 0.85 * wall)
        depth = -(muscles * human.normals(fine, _sculpt(sex)[1])).sum(1)
        xy, cut, hollows[sex], done = _seen(sex, (fine, fine + DEFINITION * muscles), depth)
        plain, cut = (v / np.sqrt(np.maximum(1 - (v * v).sum(-1, keepdims=True), 0.05)) for v in (xy, cut))
        lines = cut - plain + blocks
        lines = np.clip(lines, -0.98, 0.98)
        lines = raster.bleed(lines, done).reshape(SIZE // 2, 2, SIZE // 2, 2, 2).mean((1, 3))
        raster.write_png(FOLDER / f"body_definition_{sex[0]}.png", np.concatenate([lines * 0.5 + 0.5, np.ones((SIZE // 2, SIZE // 2, 1))], 2))
        xy = np.clip(xy, -0.6, 0.6) + added * (1.0 if sex == "male" else 0.45)
        long = np.linalg.norm(xy, axis=-1, keepdims=True)
        xy *= np.minimum(1, 0.9 / np.maximum(long, 1e-9))
        raster.write_png(FOLDER / f"body_normal_{sex[0]}.png", np.concatenate([raster.bleed(xy, done) * 0.5 + 0.5, np.ones((SIZE, SIZE, 1))], 2))

    p, n = skin.p, skin.n
    open_, _ = paint(_occlusion())
    red = np.clip(_blood(skin), 0, 1)
    red += 0.12 * _nails(p, n)
    channels = (open_[skin.done][:, 0] * hollow, red, lip_colour(p), None)
    mask = np.stack([skin.picture(c) if c is not None else brows for c in channels], -1)
    raster.write_png(FOLDER / "body_mask.png", raster.bleed(mask, skin.done))
    grease = np.clip(ball(p, (0, -0.10, 1.845), (0.034, 0.03, 0.020)) + ball(p, (0, -0.115, 1.765), (0.012, 0.03, 0.016)) + 0.5 * ball(p, (0, -0.1, 1.693), (0.014, 0.02, 0.010))
                     + 0.8 * _nails(p, n), 0, 1)
    lie = raster.bleed(np.clip(_tilt(skin, 0.0045 * _folds(skin)), -0.8, 0.8), skin.done)
    raster.write_png(FOLDER / "cloth_folds.png", np.concatenate([lie * 0.5 + 0.5, np.ones((SIZE, SIZE, 1))], 2)[::2, ::2])
    relief = np.tanh(raster.bleed(hollows["male"], hollows["male"] != 0)[..., 0][skin.done] / 0.0045)
    relief *= 1 - 0.65 * ball(p, limb("shin", 0.0, 0), (0.07, 0.12, 0.05))       # light alone shows the kneecap
    wall = physique.abdomen(p)
    within = ramp((physique.stomach_edge(p[:, 2]) - 0.002 - np.abs(p[:, 0])) / 0.016)
    relief = 0.5 + 0.5 * np.clip(relief * (1 - 0.6 * wall) + wall * within * (0.6 - stomach[0]) + 0.6 * between ** 2, -1, 1)
    second = np.stack([skin.picture(c) for c in (relief, hairline(p), beard(p), grease)], -1)
    raster.write_png(FOLDER / "body_mask2.png", raster.bleed(second, skin.done))


# ------------------------------------------------------------------ tiling materials

def _cells(size, count, seed):
    """Distances to the nearest and second nearest of `count` x `count` scattered points, in cells."""
    rng = np.random.default_rng(seed)
    pts = rng.random((count, count, 2)) * 0.86 + 0.07
    y, x = np.mgrid[0:size, 0:size] * (count / size)
    iy, ix = y.astype(int), x.astype(int)
    first, second = np.full((size, size), 9.0), np.full((size, size), 9.0)
    for dy in (-1, 0, 1):
        for dx in (-1, 0, 1):
            q = pts[(iy + dy) % count, (ix + dx) % count]
            d = np.hypot(ix + dx + q[..., 0] - x, iy + dy + q[..., 1] - y)
            second = np.minimum(second, np.maximum(d, first))
            first = np.minimum(first, d)
    return first, second


def build_tiles(size=1024):
    # skin: fine creases meeting in a net, pores, and slow swells
    a, b = _cells(size, 72, 1)
    net = np.clip((b - a) / 0.16, 0, 1)
    c, d = _cells(size, 34, 2)
    net2 = np.clip((d - c) / 0.09, 0, 1)
    pore = np.exp(-0.5 * (_cells(size, 58, 3)[0] / 0.11) ** 2)
    swell = raster.noise((size, size), 10, 4, 4)
    height = 0.000030 * net + 0.000030 * net2 - 0.000050 * pore + 0.00026 * (swell - 0.5)
    blotch = raster.noise((size, size), 5, 5, 5)
    raster.write_png(FOLDER / "skin_detail.png", np.dstack([raster.slopes(height, SKIN_TILE), pore, blotch]))
    # stretch knit: columns of small loops
    y, x = np.mgrid[0:size, 0:size] / size
    n = 64
    col, row = x * n, y * n * 1.25
    loop = np.abs(np.sin(np.pi * (row + 0.55 * np.abs(2 * (col % 1) - 1))))
    thread = (0.35 + 0.65 * loop) * np.sqrt(np.clip(1 - (2 * (col % 1) - 1) ** 2, 0, 1))
    wrinkle = 1 - np.abs(2 * raster.noise((size, size), (4, 3), 6, 5) - 1)
    raster.write_png(FOLDER / "cloth_detail.png", np.dstack([raster.slopes(0.00011 * thread, CLOTH_TILE), thread, wrinkle ** 2]))
    # leather: pebbled grain with longer creases
    a, b = _cells(size, 46, 7)
    c, d = _cells(size, 110, 8)
    warp = raster.noise((size, size), 6, 9, 5)
    crease = np.clip(np.abs(warp - 0.5) / 0.035, 0, 1)
    grain = 0.6 * np.clip((b - a) / 0.32, 0, 1) ** 0.6 + 0.25 * np.clip((d - c) / 0.4, 0, 1)
    scuff = raster.noise((size, size), 9, 10, 6)
    raster.write_png(FOLDER / "leather_detail.png", np.dstack([raster.slopes(0.00016 * grain + 0.00010 * crease, LEATHER_TILE), 0.5 * crease + 0.5 * grain, scuff]))


# The strand sheet's columns: what each ribbon of hair (hair.py) can carry. Roots at the top.
STRAND_COLUMNS = ("thick", "thick", "thick", "tuft", "loose", "loose", "wisp", "solid")


def _strand_column(kind, rng, rows, width):
    """Strands drawn over each other from back to front: (rows, width, 4) with each one's tone, how far
    forward it lies, which side of the strand this is, and coverage."""
    count, half, spread, first, clump, wave = {     # thickness and spread in half widths of the ribbon
        "thick": (190, 0.024, 0.93, 0.66, 0.40, 0.05), "loose": (86, 0.022, 0.90, 0.42, 0.28, 0.10),
        "tuft": (120, 0.026, 0.92, 0.45, 0.55, 0.10),
        "wisp": (13, 0.016, 0.80, 0.40, 0.10, 0.24), "solid": (210, 0.030, 1.00, 1.10, 0.0, 0.03)}[kind]
    v = ((np.arange(rows) + 0.5) / rows)[:, None]
    x = ((np.arange(width) + 0.5) / width * 2 - 1)[None]
    out = np.zeros((rows, width, 4))
    for depth in np.sort(rng.random(count)):
        root, end = rng.uniform(-spread, spread), first + (1.0 - first) * rng.random() ** 0.7
        bend = wave * (np.sin(2 * np.pi * (v * rng.uniform(0.6, 1.6) + rng.random())) * v + rng.normal(0, 0.4) * v ** 2)
        middle = root * (1 - clump * rng.uniform(0.5, 1.0) * v ** 1.6) + bend
        # strands lie in small clumps of much the same shade
        tone = np.full_like(v, np.clip(0.5 + 0.22 * np.sin(root * 9 + 3 * depth) + rng.normal(0, 0.24), 0, 1))
        thick = np.full_like(v, half)
        if kind == "tuft":          # short whiskers fan out from a point and close to another
            middle = middle * (0.30 + 0.70 * ramp(v / 0.45))
        if kind != "solid":         # roots start unevenly, so that hairlines stay soft
            start = (0.30 if kind == "tuft" else 0.13) * rng.random()
            thick = half * rng.uniform(0.65, 1.35) * np.clip((end - v) / 0.22, 0, 1) ** 0.55 * ramp((v - start) / 0.05)
        for shift in ((-2.0, 0.0, 2.0) if kind == "solid" else (0.0,)):
            across = (x - middle - shift) / np.maximum(thick, 1e-6)
            cover = np.clip((thick - np.abs(x - middle - shift)) * width / 2 + 0.5, 0, 1) * (thick > 1e-4)
            mine = np.stack([np.broadcast_to(tone, cover.shape), np.full(cover.shape, depth),
                             np.clip(across, -1, 1) * 0.5 + 0.5, np.ones(cover.shape)], -1)
            out = out * (1 - cover[..., None]) + mine * cover[..., None]
    return out


def build_strands(size=2048):
    """The painted strands that every ribbon of hair shows: tone, depth, side and coverage."""
    rng = np.random.default_rng(12)
    sheet = np.concatenate([_strand_column(kind, rng, size // 2, size // len(STRAND_COLUMNS)) for kind in STRAND_COLUMNS], 1)
    done = sheet[..., 3] > 0.02
    colour = np.where(done[..., None], sheet[..., :3] / np.maximum(sheet[..., 3:], 1e-6), 0)
    # the empty texels take their colour from the strands above and below
    colour = np.concatenate([raster.bleed(half, on) for half, on in zip(np.split(colour, 2, 1), np.split(done, 2, 1))], 1)
    raster.write_png(FOLDER / "hair_strands.png", np.dstack([colour, sheet[..., 3]]))


def build():
    from concurrent.futures import ThreadPoolExecutor

    from . import artwork, surfaces
    physique.base()         # Blender's own tools only work on the main thread
    with ThreadPoolExecutor(4) as pool:         # independent of each other, and numpy lets threads run
        for job in [pool.submit(f) for f in (build_strands, build_tiles, build_body_maps, *surfaces.JOBS, *artwork.JOBS)]:
            job.result()
