"""The wrestlers' hair and beards: ribbons that carry painted strands (textures.build_strands).

Most styles grow from the skin: `roots` spreads starting points over the scalp or the jaw, `grow`
lets each one run along a direction field and keeps it off the head and shoulders. The signature
styles are drawn as swept locks (headliners.py, overclock.py), and `Groom.lock` fills every lock with
a bundle of ribbons. The afro is shells over the scalp. Shorn hair is painted on the skin by its shader.

Everything is modelled around the body in its rest pose, in metres, and hangs from the head bone.
Data per vertex for the hair shader, as Godot sees it:
  UV      = the strand sheet (curls: the skin atlas)
  UV2     = (how far along the hair 0..1, how freely it swings)
  CUSTOM0 = (the hair's direction, octahedral)
  COLOR   = (tone, streak, 0 buried .. 1 on top, kind: see KINDS)
"""
from functools import cache

import numpy as np
from mathutils.bvhtree import BVHTree

from . import human, physique
from .body import make
from .physique import ramp
from .textures import STRAND_COLUMNS, _ear, beard, hairline

CENTRE = np.array((0.0, 0.008, 1.80))           # the middle of the skull
KINDS = {"strands": 0.0, "curls": 0.7, "band": 1.0}
THICK, TUFT, LOOSE, WISP, SOLID = (tuple(i for i, k in enumerate(STRAND_COLUMNS) if k == kind)
                                   for kind in ("thick", "tuft", "loose", "wisp", "solid"))
HAIR_STYLES = ["mullet", "mohawk", "flattop", "long", "ponytail", "spiky", "buzz", "afro", "slick"]
FACIAL_HAIR = ["moustache", "goatee", "beard", "horseshoe"]
# The blend shapes that hair follows.
HEAD_SHAPES = ("fem", "heavy", "muscle")
FACE_SHAPES = ("fem", "heavy", *physique.FACE, "shout", "grimace")


def unit(v):
    return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)


# ------------------------------------------------------------------ the skin that hair grows from and lies on

@cache
def _surface(ears):
    co = physique.base()
    if not ears:        # pressed flat against the head
        co = human.smooth(co, 260, np.clip(_ear(co) * 1.2, 0, 0.95))
    return BVHTree.FromPolygons(co.tolist(), human.load().faces.tolist())


def nearest(points, ears=True):
    """The closest points of the skin, its normals there, and how far outside it the points lie."""
    find = _surface(ears).find_nearest
    hits = [find(p) for p in points.reshape(-1, 3).tolist()]
    at = np.array([h[0] for h in hits]).reshape(points.shape)
    n = np.array([h[1] for h in hits]).reshape(points.shape)
    return at, n, ((points - at) * n).sum(-1)


def keep_off(points, gap, ears=True):
    """Points moved out until they clear the skin by `gap`, and the way out."""
    at, n, d = nearest(points, ears)
    low = d < gap
    return np.where(low[..., None], at + n * np.broadcast_to(gap, d.shape)[..., None], points), n


def scalp(p):
    """1 where hair is long enough to comb. The sideburns and the edge over the ears are cropped: the skin paints those."""
    return hairline(p) * (1 - ramp((1.810 - p[:, 2]) / 0.006) * ramp((0.036 - p[:, 1]) / 0.005))


@cache
def _ground(kind):
    """Plenty of random points where hair grows, with the skin's normals."""
    m, co, n = human.load(), physique.base(), human.normals(physique.base())
    mask = {"scalp": scalp, "beard": beard}[kind]
    f = m.faces[(co[m.faces].mean(1)[:, 2] > 1.62)]
    tris = np.concatenate([f[:, [0, 1, 2]], f[:, [0, 2, 3]]])
    a, b, c = (co[tris[:, i]] for i in range(3))
    area = np.linalg.norm(np.cross(b - a, c - a), axis=1) * (mask(co[tris].mean(1)) > 0.02)
    rng = np.random.default_rng(5)
    pick = rng.choice(len(tris), 16000, p=area / area.sum())
    u, v = rng.random((2, len(pick)))
    u, v = np.where(u + v > 1, 1 - u, u), np.where(u + v > 1, 1 - v, v)
    share = np.stack([1 - u - v, u, v], 1)[..., None]
    p, n = (co[tris[pick]] * share).sum(1), unit((n[tris[pick]] * share).sum(1))
    keep = rng.random(len(p)) < mask(p)
    return p[keep], n[keep]


def roots(kind, count, where=None):
    """`count` points spread evenly over the scalp or the beard (where `where(points)` is true)."""
    p, n = _ground(kind)
    if where is not None:
        on = where(p)
        p, n = p[on], n[on]
    chosen, d = [0], np.full(len(p), np.inf)
    for _ in range(min(count, len(p)) - 1):
        d = np.minimum(d, ((p - p[chosen[-1]]) ** 2).sum(1))
        chosen.append(int(d.argmax()))
    return p[chosen], n[chosen]


def _off_the_face(p):
    """Long hair falls beside the face, not over it, and covers the ears."""
    x, y, z = p[..., 0], p[..., 1], p[..., 2]
    front = ramp((0.012 - y) / 0.03) * ramp((1.850 - z) / 0.03) * ramp((z - 1.60) / 0.05)
    reach = 0.074 + 0.010 * ramp((1.80 - z) / 0.06)
    ear = 1 - ((y - 0.012) / 0.040) ** 2 - ((z - 1.768) / 0.048) ** 2
    out = np.maximum(np.maximum(np.abs(x), reach * front), np.where(ear > 0, 0.080 + 0.022 * np.sqrt(np.maximum(ear, 0)), 0))
    return np.stack([np.where(x < 0, -out, out), y, z], -1)


def grow(p, n, flow, length, gap, steps=12, ears=False, stiff=0.55, start=None, guard=False, hold=None):
    """Hair from the roots `p` with skin normals `n`: at every step it turns towards `flow(points, t)`,
    and stays `gap(t)` off the skin; beside the skull it lies no more than `hold` further out than that.
    Returns the paths (N, steps + 1, 3) and the way out along them."""
    step = np.broadcast_to(length, (len(p),))[:, None] / steps
    here = p - n * 0.0015
    aim = unit(flow(p, 0.0) if start is None else start)
    path, ups = [here], [n]
    for i in range(1, steps + 1):
        t = i / steps
        aim = unit(aim * stiff + unit(flow(here, t)) * (1 - stiff))
        there = here + aim * step
        at, up, d = nearest(there, ears)
        most = np.inf if hold is None else gap(t) + hold + np.maximum(1.765 - there[:, 2], 0) * 3
        there = np.where(((d < gap(t)) | (d > most))[:, None], at + up * np.clip(d, gap(t), most)[:, None], there)
        if guard:
            there = _off_the_face(there)
        aim = unit(there - here)
        here = here + aim * step
        path.append(here)
        ups.append(up)
    return np.stack(path, 1), np.stack(ups, 1)


def outside(origins, ways, out):
    """Points `out` over the skin of the skull, seen from points inside it along level or upright rays."""
    ray = _surface(False).ray_cast
    far = origins + unit(ways) * 0.3
    hits = [ray(tuple(p), tuple(-d)) for p, d in zip(far.tolist(), unit(np.asarray(ways)))]
    return np.array([h[0] for h in hits]) + np.array([h[1] for h in hits]) * out


@cache
def _scalp_tree():
    from mathutils.kdtree import KDTree
    p, n = _ground("scalp")
    tree = KDTree(len(p))
    for i, q in enumerate(p.tolist()):
        tree.insert(q, i)
    tree.balance()
    return tree


def over(a, b, steps, gap):
    """The way over the skull from `a` to `b` (either may be many points), `gap` off the skin:
    (..., steps, 3)."""
    a, b = unit(np.asarray(a, np.float64) - CENTRE), unit(np.asarray(b, np.float64) - CENTRE)
    t = np.linspace(0, 1, steps)
    angle = np.arccos(np.clip((a * b).sum(-1), -1, 1))[..., None]
    way = (np.sin((1 - t) * angle)[..., None] * a[..., None, :] + np.sin(t * angle)[..., None] * b[..., None, :]) / np.sin(angle)[..., None]
    at, n, d = nearest(CENTRE + way * 0.105, ears=False)
    return at + n * np.broadcast_to(gap, d.shape)[..., None]


# ------------------------------------------------------------------ the head the locks were first drawn on

# How far its surface lay from CENTRE, in mm: by the angle from straight up (rows) and round from the
# front to the back (columns, every 30 degrees).
OLD_POLAR = (0, 20, 40, 60, 75, 90, 105, 120)
OLD_SKULL = np.array([
    (100, 100, 100, 100, 100, 100, 100), (98, 98, 97, 97, 98, 100, 101), (96, 94, 92, 92, 94, 99, 102),
    (94, 92, 88, 86, 90, 98, 102), (110, 106, 85, 84, 88, 96, 102), (118, 105, 85, 92, 88, 96, 102),
    (142, 115, 89, 89, 88, 96, 102), (134, 126, 98, 105, 92, 98, 102)]) * 0.001


@cache
def _growth():
    """How much further out the skin lies now, at the same angles."""
    polar, around = np.meshgrid(np.radians(OLD_POLAR), np.radians(np.arange(0, 181, 30)), indexing="ij")
    d = np.stack([np.sin(polar) * np.sin(around), -np.sin(polar) * np.cos(around), np.cos(polar)], -1)
    ray = _surface(False).ray_cast
    r = np.array([0.4 - ray(tuple(CENTRE + v * 0.4), tuple(-v))[3] for v in d.reshape(-1, 3)]).reshape(polar.shape)
    k = r / OLD_SKULL
    k[5:, :2] = 1.0         # nose and chin
    return k


def onto_skull(p):
    """Points placed round the old head, in metres, moved to sit the same way on the new one."""
    v = p - CENTRE
    r = np.linalg.norm(v, axis=-1)
    polar = np.degrees(np.arccos(np.clip(v[..., 2] / np.maximum(r, 1e-6), -1, 1)))
    around = np.degrees(np.arctan2(np.abs(v[..., 0]), -v[..., 1])) / 30
    i = np.clip(np.interp(polar, OLD_POLAR, np.arange(len(OLD_POLAR))), 0, len(OLD_POLAR) - 1.001)
    a, b = i.astype(int), np.clip(around, 0, 5.999).astype(int)
    fa, fb = i - a, np.clip(around, 0, 5.999) - b
    at = lambda g: (g[a, b] * (1 - fa) * (1 - fb) + g[a + 1, b] * fa * (1 - fb)             # noqa: E731
                    + g[a, b + 1] * (1 - fa) * fb + g[a + 1, b + 1] * fa * fb)
    # what stands far off the head only shifts a little
    near = np.exp(-np.maximum(r / at(OLD_SKULL) - 1, 0) / 0.8)
    return CENTRE + v * (1 + (at(_growth()) - 1) * near)[..., None]


# ------------------------------------------------------------------ ribbons

def octahedral(d):
    """Directions packed into two numbers in 0..1, in Godot's axes."""
    d = np.stack([d[..., 0], d[..., 2], -d[..., 1]], -1)
    d = d / np.abs(d).sum(-1, keepdims=True)
    x, y = d[..., 0], d[..., 1]
    fold = d[..., 2] < 0
    return np.stack([np.where(fold, (1 - np.abs(y)) * np.where(x >= 0, 1, -1), x),
                     np.where(fold, (1 - np.abs(x)) * np.where(y >= 0, 1, -1), y)], -1) * 0.5 + 0.5


def bezier(points, t):
    a, b, c, d = (np.asarray(q, np.float64)[..., None, :] for q in points)
    t = np.asarray(t)[..., None]
    return (1 - t) ** 3 * a + 3 * (1 - t) ** 2 * t * b + 3 * (1 - t) * t ** 2 * c + t ** 3 * d


class Groom:
    """One hairstyle: ribbons gathered from its rows and locks, then built as one mesh."""

    def __init__(self, seed=1):
        self.rng = np.random.default_rng(seed)
        self.pieces = []
        self.count = 0
        self.locks = 0

    def _add(self, co, normal, faces, uv, along, direction, color, root):
        n = len(co)
        self.pieces.append((co, normal, faces + self.count, uv, along, direction, np.broadcast_to(color, (n, 4)), root))
        self.count += n

    def ribbons(self, path, up, half, columns=THICK, tone=None, streak=0.0, depth=1.0, loose=0.4, ends=(0.0, 1.0),
                shape=(0.62, 1.0, 0.72), roll=0.25, bulge=0.32, wave=0.0, flat=False):
        """A ribbon along each path (N, P, 3), its back towards the skin: `up` (N, P, 3) points out.
        `half` is half its width, `ends` the stretch of the strand sheet it shows, `loose` how much it
        swings, `roll` a random twist, `wave` how far it wanders from side to side (metres). `flat` ones
        have no ridge along their middle."""
        rng = self.rng
        count, steps = path.shape[:2]
        full = lambda v: np.broadcast_to(np.asarray(v, np.float64).reshape(-1, 1), (count, steps))      # noqa: E731
        length = np.linalg.norm(np.diff(path, axis=1), axis=2)
        far = np.concatenate([np.zeros((count, 1)), np.cumsum(length, 1)], 1)
        t = far / np.maximum(far[:, -1:], 1e-9)
        tangent = unit(np.gradient(path, axis=1))
        across = unit(np.cross(tangent, up))
        if np.any(wave):
            sway = np.sin(2 * np.pi * (far / 0.085 + rng.random((count, 1)))) * full(wave) * ramp(t / 0.35)
            path = path + across * sway[..., None]
            tangent = unit(np.gradient(path, axis=1))
            across = unit(np.cross(tangent, up))
        out = np.cross(across, tangent)
        turn = rng.normal(0, roll, (count, 1, 1))
        across, out = across * np.cos(turn) + out * np.sin(turn), out * np.cos(turn) - across * np.sin(turn)
        wide = (full(half) * np.interp(t, (0, 0.35, 1), shape))[..., None]
        lanes = 2 if flat else 3
        co = np.stack([path - across * wide, path + out * wide * bulge, path + across * wide][::3 - lanes + 1], 2)
        normal = np.stack([out - across * 0.65, out, out + across * 0.65][::3 - lanes + 1], 2)
        column = rng.choice(columns, count)[:, None, None]
        side = np.where(rng.random(count) < 0.5, -1, 1)[:, None, None] * np.linspace(-0.49, 0.49, lanes)
        first, last = (np.broadcast_to(np.asarray(e, np.float64), (count,))[:, None] for e in ends)
        uv = np.stack([np.broadcast_to((column + 0.5 + side) / len(STRAND_COLUMNS), co.shape[:3]),
                       np.broadcast_to((first + (last - first) * t)[..., None], co.shape[:3])], -1)
        swing = np.clip(full(loose) * (far / 0.24) ** 1.6, 0, 1.3)
        along = np.broadcast_to(np.stack([t, swing], -1)[:, :, None], (*co.shape[:3], 2))
        direction = np.broadcast_to(octahedral(tangent)[:, :, None], (*co.shape[:3], 2))
        tone = np.clip(rng.normal(0.5, 0.17, count), 0, 1) if tone is None else tone
        color = np.stack(np.broadcast_arrays(full(tone), full(streak), np.broadcast_to(depth, (count, steps)) if np.ndim(depth) == 2 else full(depth),
                                             np.zeros((count, steps))), -1)
        color = np.broadcast_to(color[:, :, None], (*co.shape[:3], 4))
        i = np.arange(count * steps * lanes).reshape(count, steps, lanes)
        faces = np.stack([i[:, :-1, :-1], i[:, 1:, :-1], i[:, 1:, 1:], i[:, :-1, 1:]], -1).reshape(-1, 4)
        root = np.broadcast_to(path[:, :1, None], co.shape)
        self._add(*(v.reshape(-1, 3) for v in (co, unit(normal))), faces, *(v.reshape(-1, 2) for v in (uv, along, direction)),
                  color.reshape(-1, 4), root.reshape(-1, 3))

    def lock(self, points, width, depth, streak=False, tail=False, old=True, count=None, loose=None, tone=None):
        """A swept lock: a cubic curve with an elliptical section, `width` across and `depth` deep (half
        sizes), all in mm. `old` ones were drawn round the first game's head. A `tail` stays thick up to
        its end. Outer ribbons lie round the section, one fills the middle and a few hairs stray."""
        rng = self.rng
        self.locks += 1
        t = np.linspace(0, 1, 17)
        line = bezier(np.asarray(points, np.float64) * 0.001, t)
        if old:
            line = onto_skull(line)
        size = (0.44 + 0.6 * np.sin(np.pi * t)) * (1 - t ** 5) if tail else (0.6 + 0.58 * np.sin(np.pi * t)) * (1 - t ** 2)
        at, n, d = nearest(line[:1], ears=False)
        if -0.004 < d[0] < 0.030:       # it starts in the scalp, however the head was fitted
            grows, i, _ = _scalp_tree().find(at[0])
            line = line + (np.array(grows) - _ground("scalp")[1][i] * 0.004 - line[:1]) * ramp(1 - t / 0.35)[:, None]
        clear = 0.45 * size * min(width, depth) * 0.001 + 0.002
        line[2:] = keep_off(line[2:], clear[2:], ears=False)[0]
        # a frame carried along the curve
        tangent = unit(np.gradient(line, axis=0))
        side, sides = np.array((1.0, 0, 0)), []
        for d in tangent:
            up = unit(np.cross(d, side))
            side = np.cross(up, d)
            sides.append((side, up))
        side, up = (np.array(v) for v in zip(*sides))
        ring = count or int(np.clip(round((width + depth) / 5.0), 3, 10))
        angle = 2 * np.pi * (np.arange(ring) + rng.uniform(-0.25, 0.25, ring)) / ring + rng.uniform(0, 6.28)
        u, v = np.append(np.cos(angle) * 0.70, 0.0), np.append(np.sin(angle) * 0.70, 0.0)
        drift = rng.normal(0, 0.10, (2, ring + 1, 1)) * t
        spread = np.maximum(size, 0.03) * 0.001
        path = line + ((u[:, None] + drift[0]) * width * spread)[..., None] * side + ((v[:, None] + drift[1]) * depth * spread)[..., None] * up
        # each ribbon ends a little earlier or later than the lock
        reach = rng.uniform(0.84, 1.0, ring + 1)
        path = np.stack([np.stack([np.interp(t * r, t, q[:, k]) for k in range(3)], 1) for q, r in zip(path, reach)])
        face = unit(u[:, None, None] / width * side + v[:, None, None] / depth * up + np.where(np.arange(ring + 1) == ring, 1, 0)[:, None, None] * up)
        around = 2 * np.pi * np.sqrt((width ** 2 + depth ** 2) / 2) * 0.70 / ring
        half = np.append(np.full(ring, around * 0.78), max(width, depth) * 0.8) * 0.001
        tone = np.clip(rng.normal(0.5, 0.10) + rng.normal(0, 0.10, ring + 1), 0, 1) if tone is None else tone
        shape = np.interp(np.linspace(0, 1, 3), t, size) * (0.95, 0.90, 1.0)
        shape[2] = 0.42 if tail else 0.34
        long = np.linalg.norm(np.diff(line, axis=0), axis=1).sum()
        loose = (0.75 if tail else 0.45) if loose is None else loose
        self.ribbons(path, face, half, THICK, tone, float(streak), np.append(np.ones(ring), 0.45), loose, shape=shape, roll=0.12)
        if tail and rng.random() < 0.3 and long > 0.09:
            a = rng.uniform(0, 2 * np.pi)
            stray = line + (side * np.cos(a) * width + up * np.sin(a) * depth) * 0.001 * (0.72 * size + 0.22 * t)[:, None]
            self.ribbons(stray[None], up[None], np.array([max(width, 8) * 0.0007]), WISP, None, float(streak), 1.0, loose * 1.2, roll=0.6)

    def tubes(self, path, radius, tone=0.5, streak=0.0, sides=7, loose=0.4, turns=3.0, depth=1.0):
        """Solid twisted ropes and plaits along each path (N, P, 3); `radius` in metres, (N, P) or less."""
        count, steps = path.shape[:2]
        far = np.concatenate([np.zeros((count, 1)), np.cumsum(np.linalg.norm(np.diff(path, axis=1), axis=2), 1)], 1)
        t = far / far[:, -1:]
        tangent = unit(np.gradient(path, axis=1))
        side = np.broadcast_to(np.array((1.0, 0, 0)), (count, 3))
        rows = []
        for j in range(steps):
            up = unit(np.cross(tangent[:, j], side))
            side = np.cross(up, tangent[:, j])
            rows.append((side, up))
        side, up = (np.stack([r[k] for r in rows], 1) for k in (0, 1))
        a = np.arange(sides + 1) / sides * 2 * np.pi
        normal = side[:, :, None] * np.cos(a)[:, None] + up[:, :, None] * np.sin(a)[:, None]
        r = np.broadcast_to(radius, (count, steps))[..., None, None]
        co = path[:, :, None] + normal * r
        shape = co.shape[:3]
        uv = np.stack([(SOLID[0] + (np.broadcast_to(np.arange(sides + 1) / sides, shape) * 0.5 + 0.25)) / len(STRAND_COLUMNS),
                       np.broadcast_to((far * turns)[..., None] % 1.0 * 0 + (t * 0.9)[..., None], shape)], -1)
        along = np.broadcast_to(np.stack([t, np.clip(np.reshape(loose, (-1, 1)) * (far / 0.24) ** 1.6, 0, 1.3)], -1)[:, :, None], (*shape, 2))
        # the strands wind round the rope
        wind = unit(tangent[:, :, None] + np.cross(tangent[:, :, None], normal) * 0.9)
        full = lambda v: np.broadcast_to(np.reshape(v, (-1, 1, 1)), shape)                       # noqa: E731
        color = np.stack([full(tone), full(streak), full(depth), np.zeros(shape)], -1)
        i = np.arange(np.prod(shape)).reshape(shape)
        faces = np.stack([i[:, :-1, :-1], i[:, :-1, 1:], i[:, 1:, 1:], i[:, 1:, :-1]], -1).reshape(-1, 4)
        self._add(co.reshape(-1, 3), normal.reshape(-1, 3), faces, uv.reshape(-1, 2), along.reshape(-1, 2),
                  octahedral(wind).reshape(-1, 2), color.reshape(-1, 4), np.broadcast_to(path[:, :1, None], co.shape).reshape(-1, 3))

    def plait(self, line, radius, tone=0.5, streak=0.0, turn=0.021, loose=0.4):
        """A three-strand plait along a line (P, 3), lying flat against the head. `radius` (P,) in metres."""
        far = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(line, axis=0), axis=1))])
        steps = max(8, int(far[-1] / turn * 9))
        s = np.linspace(0, far[-1], steps)
        path = np.stack([np.interp(s, far, line[:, k]) for k in range(3)], 1)
        r = np.interp(s, far, np.broadcast_to(radius, far.shape))[:, None]
        out = nearest(path, ears=False)[1]
        side = unit(np.cross(unit(np.gradient(path, axis=0)), out))
        phase = 2 * np.pi * (s / turn)[None] + np.arange(3)[:, None] * 2 * np.pi / 3
        strands = path + side * (np.sin(phase)[..., None] * r * 0.95) + out * (np.sin(2 * phase)[..., None] * r * 0.42)
        self.tubes(strands, r[:, 0] * 0.74, tone, streak, 6, loose)

    def band(self, centre, axis, radius, height, thick=0.0035):
        """A hair tie: a ring round `axis`."""
        axis = unit(np.asarray(axis, np.float64))
        u = unit(np.cross(axis, (1.0, 0, 0)))
        v = np.cross(axis, u)
        a, b = np.meshgrid(np.arange(20) / 20 * 2 * np.pi, np.arange(8) / 8 * 2 * np.pi, indexing="ij")
        out = u * np.cos(a)[..., None] + v * np.sin(a)[..., None]
        normal = out * np.cos(b)[..., None] + axis * np.sin(b)[..., None]
        co = np.asarray(centre) + out * radius + out * (np.cos(b) * thick)[..., None] + axis * (np.sin(b) * height / 2)[..., None]
        i = np.arange(160).reshape(20, 8)
        j, k = np.roll(i, -1, 0), np.roll(i, -1, 1)
        faces = np.stack([i, k, np.roll(j, -1, 1), j], -1).reshape(-1, 4)
        co = co.reshape(-1, 3)
        # the right way out, whichever way the axis points
        q = co[faces[0]]
        if np.cross(q[1] - q[0], q[2] - q[0]) @ normal.reshape(-1, 3)[faces[0, 0]] < 0:
            faces = faces[:, ::-1]
        zero = np.zeros((160, 2))
        self._add(co, normal.reshape(-1, 3), faces, zero + 0.5, zero, zero + 0.5, np.array((0.5, 0, 1, KINDS["band"])), np.broadcast_to(centre, co.shape))

    # -------------------------------------------------------------- building

    def object(self, name, follows=HEAD_SHAPES):
        co, normal, faces, uv, along, direction, color, root = (np.concatenate([p[i] for p in self.pieces]) for i in range(8))
        down = np.array((1.0, -1.0))                # Godot counts textures from the top, Blender from the bottom
        flip = lambda v: v * down + (0, 1)                                              # noqa: E731
        ob = make(name, co, faces, None, None, _follow(co, root, follows), [flip(uv), flip(along), flip(direction)], color, "hair")
        ob.data.normals_split_custom_set_from_vertices(normal.tolist())
        return ob


def _follow(co, root, shapes):
    """Where the vertices go when the body changes shape: with the skin at their roots, and those that
    lie on the shoulders or the face with the skin under them. Shapes that move nothing are left out."""
    skin = physique.base()
    tree = _corners()
    spots, back = np.unique(np.round(root, 5), axis=0, return_inverse=True)
    at = np.array([tree.find(p)[1] for p in spots.tolist()])[back.ravel()]
    hits = [tree.find(p) for p in co.tolist()]
    here, d = np.array([h[1] for h in hits]), np.array([h[2] for h in hits])
    near = np.exp(-(d / 0.030) ** 2)[:, None]
    out = {}
    for name in shapes:
        move = physique.shapes()[name] - skin
        shift = move[at] * (1 - near) + move[here] * near
        if np.abs(shift).max() > 0.0025 or name in physique.EXPRESSIONS:
            out[name] = co + shift
    return out


@cache
def _corners():
    from mathutils.kdtree import KDTree
    co = physique.base()
    tree = KDTree(len(co))
    for i, p in enumerate(co.tolist()):
        tree.insert(p, i)
    tree.balance()
    return tree


# ------------------------------------------------------------------ styles that grow from the scalp

def _axes(p):
    return p[..., 0], p[..., 1], p[..., 2]


def _way(x, y, z):
    return np.stack(np.broadcast_arrays(x, y, z), -1).astype(np.float64)


def _past_ear(q, down):
    """How steeply hair that is combed back falls: by `down`, but level until it has passed the top of the ear."""
    level = ramp((0.038 - q[:, 1]) / 0.012) * ramp((1.824 - q[:, 2]) / 0.018)
    return down * (1 - level) + 0.12 * level


def _slick():
    """Combed straight back, with some height at the front."""
    g = Groom(11)
    p, n = roots("scalp", 460)
    x, y, z = _axes(p)
    layer = np.clip(ramp((0.09 - y) / 0.17) + g.rng.normal(0, 0.12, len(p)), 0, 1)
    height = 0.013 * np.exp(-((y + 0.066) / 0.034) ** 2) * ramp((0.074 - np.abs(x)) / 0.03)

    def flow(q, t):
        x, y, z = _axes(q)
        side = ramp((np.abs(x) - 0.045) / 0.03)
        return _way(-2.6 * x * (1 - side), 1.0, _past_ear(q, -0.10 - 0.42 * side) - 2.2 * ramp((y - 0.045) / 0.05))
    gap = lambda t: 0.0016 + 0.009 * layer * ramp(t / 0.25) + height * np.sin(np.pi * min(1, t / 0.75)) ** 0.8      # noqa: E731
    path, up = grow(p, n, flow, 0.055 + 0.095 * ramp((z - 1.755) / 0.10) + 0.02 * layer, gap)
    g.ribbons(path, up, g.rng.uniform(0.0080, 0.0115, len(p)), THICK + LOOSE[:1], depth=0.45 + 0.55 * layer, loose=0.15)
    return g


def _long():
    """Parted in the middle and falling past the shoulders."""
    g = Groom(12)
    rows = [parting(side) for side in (-1, 1)]          # closes the gap along the middle of the crown
    p, n = (np.concatenate([a, *(r[i][r[0][:, 2] > 1.835] for r in rows)]) for i, a in enumerate(roots("scalp", 560)))
    x, y, z = _axes(p)
    s = np.where(x < 0, -1.0, 1.0)
    layer = np.clip(ramp((z - 1.74) / 0.15) + g.rng.normal(0, 0.12, len(p)), 0, 1)

    def flow(q, t):
        x, y, z = _axes(q)
        top = ramp((z - 1.850) / 0.040)
        out = ramp((np.abs(x) - 0.070) / 0.02) * (1 - top)
        return _way(s * (1.7 * top - 0.55 * out), 0.22 * top - 0.45 * ramp((y - 0.09) / 0.03), -1.0 + 0.4 * top)
    gap = lambda t: 0.0020 + 0.010 * layer * ramp(t / 0.2) + 0.003 * t                    # noqa: E731
    length = 0.245 + 1.05 * (z - 1.74) + 0.055 * ramp((0.05 - np.abs(x)) / 0.05) + g.rng.normal(0, 0.018, len(p))
    path, up = grow(p, n, flow, length, gap, steps=15, ears=True, guard=True, stiff=0.35, hold=0.004)
    first = 0.10 * ramp((0.022 - np.abs(x)) / 0.012)        # painted strands thin out over 5 % of their length at the root: too much here
    g.ribbons(path, up, g.rng.uniform(0.0105, 0.0150, len(p)), THICK + LOOSE, depth=0.35 + 0.65 * layer, loose=0.8, ends=(first, 1.0), wave=0.0035)
    return g


def _mullet():
    """Feathered on top, cropped over the ears and long down the neck."""
    g = Groom(13)
    front = lambda q: (q[:, 2] > 1.805) & (q[:, 1] < 0.045)                               # noqa: E731
    p, n = roots("scalp", 330, front)
    x, y, z = _axes(p)
    layer = np.clip(ramp((z - 1.81) / 0.08) + g.rng.normal(0, 0.15, len(p)), 0, 1)
    height = 0.024 * np.exp(-((y + 0.060) / 0.040) ** 2) * ramp((0.080 - np.abs(x)) / 0.03) + 0.006
    flow = lambda q, t: _way(-1.2 * q[:, 0], 1.0, 0.55 - 1.5 * t - 1.6 * ramp((q[:, 1] - 0.05) / 0.05))       # noqa: E731
    path, up = grow(p, n, flow, 0.058 + 0.034 * layer, lambda t: 0.002 + 0.007 * layer * t + height * np.sin(np.pi * min(1, t / 0.8)) ** 0.8, steps=9,
                    start=unit(n * 0.6 + _way(0, 0.30, 0.55)))
    g.ribbons(path, up, g.rng.uniform(0.0070, 0.0105, len(p)), THICK + LOOSE, depth=0.40 + 0.60 * layer, loose=0.2, roll=0.35, wave=0.002)
    p, n = roots("scalp", 260, lambda q: ~front(q))
    x, y, z = _axes(p)
    layer = np.clip(ramp((z - 1.72) / 0.14) + g.rng.normal(0, 0.12, len(p)), 0, 1)
    long = ramp((y - 0.006) / 0.022)
    flow = lambda q, t: _way(1.6 * q[:, 0] * (1 - t), 0.45 * (1 - t) ** 2 + 0.05, -1.0)     # noqa: E731
    path, up = grow(p, n, flow, 0.026 + long * (0.175 + 0.75 * (z - 1.70) + g.rng.normal(0, 0.016, len(p))),
                    lambda t: 0.002 + 0.013 * layer * ramp(t / 0.3) + 0.006 * t, steps=13)
    g.ribbons(path, up, np.where(long > 0.5, g.rng.uniform(0.0100, 0.0140, len(p)), 0.007), THICK + LOOSE, depth=0.35 + 0.65 * layer, loose=0.7, wave=0.004)
    return g


TIE = np.array((0.0, 0.112, 1.868))


def parting(side, count=64, beside=0.0024):
    """Roots in a row along the middle of the head, from the hairline to the nape, on one side of a parting."""
    a = np.linspace(np.radians(-88), np.radians(118), count)
    way = np.stack([np.full(count, side * 0.02), np.sin(a), np.cos(a)], 1)
    p, n, _ = nearest(outside(np.tile(CENTRE, (count, 1)), way, 0.0), ears=False)
    p = p * (0, 1, 1) + (side * beside, 0, 0)
    on = hairline(p) > 0.35
    return p[on], n[on]


def pull(g, count, knot, width=0.0105, where=None, streaks=0.0, row=None):
    """Hair drawn tight over the head from every root into a tie at `knot`, `width` across. `row` adds roots, as
    from parting()."""
    p, n = roots("scalp", count, where)
    if row is not None:
        p, n = np.concatenate([p, row[0]]), np.concatenate([n, row[1]])
    t = np.linspace(0, 1, 12)
    angle = np.arccos(np.clip(unit(p - CENTRE) @ unit(knot - CENTRE), -1, 1))[:, None]
    path = over(p, knot, 12, 0.0018 + 0.0062 * t * ramp((angle - 0.2) / 0.7))
    up = nearest(path, ears=False)[1]
    end = g.rng.uniform(0, 2 * np.pi, len(p))
    axis = unit(knot - CENTRE)
    u = unit(np.cross(axis, (1.0, 0, 0)))
    into = knot + (u * np.cos(end)[:, None] + np.cross(axis, u) * np.sin(end)[:, None]) * width
    path = path + (into - path[:, -1])[:, None] * ramp((t - 0.70) / 0.30)[:, None]
    path[:, 0] -= n * 0.0015
    g.ribbons(path, up, g.rng.uniform(0.0075, 0.0105, len(p)), THICK, streak=(g.rng.random(len(p)) < streaks).astype(float),
              depth=0.55 + 0.45 * g.rng.random(len(p)), loose=0.0, shape=(0.8, 1.0, 0.5))


def comb_sides(g, count=210, streaks=0.0, top=1.862):
    """Short sides and nape combed back flat, below a style that covers the top."""
    p, n = roots("scalp", count, lambda q: q[:, 2] < top)
    x, y, z = _axes(p)
    layer = np.clip(ramp((0.09 - y) / 0.17) * 0.7 + ramp((z - 1.74) / 0.12) * 0.3 + g.rng.normal(0, 0.10, len(p)), 0, 1)
    flow = lambda q, t: _way(0, 1.0, _past_ear(q, -0.30) - 2.6 * ramp((q[:, 1] - 0.05) / 0.04))         # noqa: E731
    path, up = grow(p, n, flow, 0.030 + 0.045 * ramp((z - 1.73) / 0.08), lambda t: 0.0012 + 0.0052 * layer * ramp(t / 0.3), steps=8, hold=0.002)
    g.ribbons(path, up, g.rng.uniform(0.0065, 0.0095, len(p)), THICK, streak=(g.rng.random(len(p)) < streaks).astype(float),
              depth=0.45 + 0.55 * layer, loose=0.0, roll=0.12)


def _ponytail():
    """Pulled tight into a tie high on the back of the head."""
    g = Groom(14)
    pull(g, 420, TIE)
    m = TIE * 1000
    for i in range(9):
        a = 2 * np.pi * i / 9
        x, y = np.cos(a), np.sin(a)
        g.lock([m + (6 * x, -4, 6 * y), m + (22 * x, 66 + 8 * y, 34 + 20 * y), m + (30 * x, 112 + 26 * y, -90),
                m + (15 * x, 84 + 26 * y, -262 - 22 * np.sin(5 * a))], 13, 14, tail=True, old=False, loose=1.0)
    g.band(TIE + (0, 0.004, 0.001), (0, 1, 0.12), 0.0125, 0.014)
    return g


def _spiky():
    """Gelled spikes all over."""
    g = Groom(15)
    p, n = roots("scalp", 190, lambda q: (q[:, 2] > 1.775) | (q[:, 1] > 0.03))
    top = ramp((p[:, 2] - 1.77) / 0.11)
    aim = unit(n + _way(0, -0.10, 0.45) * top[:, None] + g.rng.normal(0, 0.13, n.shape))
    long = 0.022 + 0.040 * top + g.rng.uniform(-0.004, 0.008, len(p))
    t = np.linspace(0, 1, 7)[None, :, None]
    path = (p - n * 0.003)[:, None] + aim[:, None] * (long[:, None, None] * t) + (n * 0.006)[:, None] * np.sin(np.pi * t)
    first = unit(np.cross(aim, g.rng.normal(0, 1, aim.shape)))
    second = np.cross(aim, first)
    for a in (0, np.pi / 3, 2 * np.pi / 3):
        up = np.broadcast_to((first * np.cos(a) + second * np.sin(a))[:, None], path.shape)
        g.ribbons(path, up, 0.0070 + 0.0020 * top, THICK, loose=0.0, shape=(1.0, 0.66, 0.05), roll=0.0,
                  depth=0.30 + 0.70 * np.linspace(0, 1, 7) * np.ones((len(p), 1)))
    return g


def _mohawk():
    """A tall stiff crest from the hairline to the nape."""
    g = Groom(16)
    angle = np.radians(np.linspace(-47, 118, 34))           # from the front hairline over the crown
    for row in (-1, 0, 1):
        a = angle + g.rng.normal(0, 0.02, len(angle))
        way = _way(0.0 * a, np.sin(a), np.cos(a))
        p, n = (v[:, 0] if v.ndim == 3 else v for v in keep_off(CENTRE + way * 0.10 + (0.012 * row, 0, 0), 0.0, ears=False))
        at, n, d = nearest(CENTRE + way * 0.125 + (0.0125 * row, 0, 0), ears=False)
        tall = (0.094 - 0.030 * ramp((a - 0.6) / 1.2) - 0.016 * ramp((-0.35 - a) / 0.4)) * (1 - 0.12 * abs(row)) * g.rng.uniform(0.88, 1.06, len(a))
        lean = unit(way + _way(0.12 * row, 0.16, 0.0) + g.rng.normal(0, 0.03, (len(a), 3)))
        t = np.linspace(0, 1, 8)[None, :, None]
        path = (at - n * 0.004)[:, None] + lean[:, None] * tall[:, None, None] * t + _way(0, 0.012, 0) * t ** 2
        for facing in (_way(1.0, 0, 0), np.cross(way, (1.0, 0, 0))):
            up = np.broadcast_to(facing if facing.ndim == 2 else facing[None], (len(a), 3))[:, None]
            g.ribbons(path + g.rng.normal(0, 0.0018, (len(a), 1, 3)), np.broadcast_to(up, path.shape), g.rng.uniform(0.0095, 0.0135, len(a)), THICK,
                      depth=0.55 + 0.45 * t[0, :, 0] * np.ones((len(a), 1)), loose=0.12, shape=(1.0, 1.0, 0.8), roll=0.45)
    return g


def rim(count, where):
    """Roots in a row along the lower edge of the part of the scalp where `where(points)` is true."""
    around, down = np.meshgrid(np.linspace(0, 2 * np.pi, count, endpoint=False), np.radians(np.arange(20, 110, 0.5)), indexing="ij")
    way = np.stack([np.sin(down) * np.sin(around), -np.sin(down) * np.cos(around), np.cos(down)], -1)
    p, n, _ = nearest(CENTRE + way * 0.105, ears=False)
    on = where(p.reshape(-1, 3)).reshape(down.shape)
    last = np.where(on.all(1), down.shape[1], on.argmin(1)) - 1             # the first gap, coming down from the crown
    pick = np.arange(count), np.maximum(last, 0)
    return p[pick], n[pick]


def _flattop():
    """Straight up and cut level."""
    g = Groom(17)
    top = lambda q: (q[:, 2] > 1.832) & (hairline(q) > 0.85)                # noqa: E731
    p, n = (np.concatenate(v) for v in zip(roots("scalp", 760, top), rim(150, top)))
    x, y, z = _axes(p)
    lean = unit(_way(1.1 * x * ramp((np.abs(x) - 0.03) / 0.04), 0.5 * (y - 0.01), 1.0))
    level = 1.938 - 0.12 * (y + 0.02) * (y > -0.02) + g.rng.normal(0, 0.0012, len(p))
    long = np.maximum(level - z, 0.008) / lean[:, 2]
    t = np.linspace(0, 1, 6)[None, :, None]
    path = (p - n * 0.003)[:, None] + lean[:, None] * (long + 0.003)[:, None, None] * t
    a = g.rng.uniform(0, 2 * np.pi, len(p))
    edge = ramp((np.hypot(x / 0.078, (y - 0.01) / 0.095) - 0.62) / 0.25)[:, None]          # the outside faces outwards
    up = unit(_way(np.cos(a), np.sin(a), 0) * (1 - edge) + unit(_way(x / 0.078, (y - 0.01) / 0.095, 0)) * edge)
    g.ribbons(path, np.broadcast_to(up[:, None], path.shape), g.rng.uniform(0.0062, 0.0088, len(p)), THICK, loose=0.0, roll=0.2,
              depth=0.35 + 0.65 * np.linspace(0, 1, 6) * np.ones((len(p), 1)), ends=(0.05, 0.62), shape=(1, 1, 1), flat=True)
    return g


# ------------------------------------------------------------------ beards

def _tash(p):
    """1 between nose and mouth, out to the corners."""
    x, y, z = _axes(p)
    x = np.abs(x)
    return (z > 1.7365 - 0.10 * np.maximum(x - 0.018, 0)) & (x < 0.0385) & (z < 1.7520 - 0.22 * np.maximum(x - 0.018, 0))


def _whiskers(seed, count, where, length, flow, lift, half=0.0042, layer=None):
    g = Groom(seed)
    _whisk(g, count, where, length, flow, lift, half, layer)
    return g


def _whisk(g, count, where, length, flow, lift, half=0.0042, layer=None):
    p, n = roots("beard", count, where)
    layer = np.clip((g.rng.random(len(p)) if layer is None else layer(p)) + g.rng.normal(0, 0.12, len(p)), 0, 1)
    long = length(p) * g.rng.uniform(0.82, 1.15, len(p))
    path, up = grow(p, n, flow, long, lambda t: 0.0008 + lift * (0.25 + 0.75 * layer) * t ** 0.8, steps=5, start=n * 0.5 + unit(flow(p, 0.0)))
    g.ribbons(path, up, g.rng.uniform(0.9, 1.4, len(p)) * half, TUFT, depth=0.45 + 0.55 * layer, loose=0.0, shape=(0.9, 1.0, 0.8), roll=0.25, flat=True)


def _down(q, t):
    """The way a beard lies: down the cheeks, forward and together under the chin."""
    x, y, z = _axes(q)
    chin = ramp((0.045 - np.abs(x)) / 0.03) * ramp((1.722 - z) / 0.02)
    return _way(-3.0 * x * chin * t, -0.10 - 0.45 * chin * (1 - t), -1.0)


def _sideways(q, t):
    """The way a moustache is combed: out from the middle, and down past the corners of the mouth."""
    x = q[:, 0]
    return _way(np.where(x < 0, -1.0, 1.0) * (0.95 - 0.35 * t), 0.10, -0.42 - 26.0 * np.maximum(np.abs(x) - 0.018, 0) - 0.25 * t)


def _moustache():
    return _whiskers(21, 210, _tash, lambda p: 0.016 + 0.32 * np.abs(p[:, 0]), _sideways, 0.0075, 0.0040, lambda p: ramp((p[:, 2] - 1.737) / 0.012))


def _horseshoe():
    """A moustache whose ends run straight down past the mouth to the jaw, the cheeks and chin clean."""
    g = _moustache()
    bar = lambda p: (np.abs(np.abs(p[:, 0]) - 0.0335) < 0.0060) & (p[:, 2] < 1.742) & (p[:, 2] > 1.688)       # noqa: E731
    _whisk(g, 150, bar, lambda p: np.full(len(p), 0.018), lambda q, t: _way(-14.0 * (q[:, 0] - np.where(q[:, 0] < 0, -0.0335, 0.0335)), -0.05, -1.0),
           0.0055, 0.0034, lambda p: ramp((p[:, 2] - 1.67) / 0.06))
    return g


def _goatee():
    g = _whiskers(22, 150, _tash, lambda p: 0.013 + 0.22 * np.abs(p[:, 0]), _sideways, 0.0055, 0.0038, lambda p: ramp((p[:, 2] - 1.737) / 0.012))
    chin = lambda p: ((np.abs(p[:, 0]) < 0.0285) & (p[:, 2] < 1.7165)) | (                 # noqa: E731
        (np.abs(np.abs(p[:, 0]) - 0.0350) < 0.0060) & (p[:, 2] < 1.742) & (p[:, 2] > 1.690))
    _whisk(g, 330, chin, lambda p: 0.017 + 0.036 * ramp((0.030 - np.abs(p[:, 0])) / 0.022) * ramp((1.714 - p[:, 2]) / 0.016), _down, 0.0085, 0.0046,
           lambda p: ramp((p[:, 2] - 1.665) / 0.05))
    return g


def _full_beard():
    g = _whiskers(23, 190, _tash, lambda p: 0.015 + 0.30 * np.abs(p[:, 0]), _sideways, 0.0070, 0.0040, lambda p: ramp((p[:, 2] - 1.737) / 0.012))

    def length(p):
        x, y, z = _axes(p)
        front = ramp((0.012 - y) / 0.06)
        return 0.010 + 0.016 * ramp((1.77 - z) / 0.03) + 0.030 * front * ramp((1.722 - z) / 0.03)
    _whisk(g, 760, lambda p: ~_tash(p), length, _down, 0.0095, 0.0052, lambda p: ramp((p[:, 2] - 1.665) / 0.10))
    return g


# ------------------------------------------------------------------ curls

def _shells(name, kind, layers, rise):
    """Shells over the scalp, close together: the hair shader cuts each into the tips of short hairs or
    into curls. `rise(h, points, normals)` says how far each vertex lies out at height h (0..1), which goes
    into COLOR.b; COLOR.r is how thickly hair grows there."""
    m, skin, n = human.load(), physique.base(), human.normals(physique.base())
    grows = scalp(skin)
    keep = np.nonzero((grows[m.faces] > 0.02).any(1) & (skin[m.faces][:, :, 2] > 1.66).all(1))[0]
    used, faces = np.unique(m.faces[keep], return_inverse=True)
    faces, count = faces.reshape(-1, 4), len(used)
    height = np.arange(1, layers + 1) / layers
    moves = [rise(h, skin[used], n[used]) for h in height]
    co, fem = (np.concatenate([s[used] + r for r in moves]) for s in (skin, physique.shapes()["fem"]))
    # the pattern repeats over the skin, the same in every shell
    uv = np.concatenate([m.uv[keep].reshape(-1, 2)] * layers)
    zero = np.zeros((len(co), 2))
    color = np.stack([np.tile(grows[used], layers), np.zeros(len(co)), height.repeat(count), np.full(len(co), KINDS[kind])], 1)
    ob = make(name, co, np.concatenate([faces + i * count for i in range(layers)]), None, None, {"fem": fem},
              [uv, zero, zero + 0.5], color, "hair")
    out = [unit(n[used] * 0.4 + unit(q - CENTRE)) if kind == "curls" else n[used] for q in np.split(co, layers)]
    ob.data.normals_split_custom_set_from_vertices(np.concatenate(out).tolist())
    return ob


def build_afro():
    """A round cloud of tight curls."""
    middle = CENTRE + (0, 0.006, 0.010)

    def rise(h, p, n):
        way = unit(p - middle)
        ball = 1 / np.linalg.norm(way / np.array((0.133, 0.146, 0.146)), axis=1)
        far = np.maximum(ball - np.linalg.norm(p - middle, axis=1), 0.012)
        # short at the hairline, so that it rounds off into the face and neck
        full = ramp((p[:, 2] - 1.700 + 0.35 * np.maximum(-p[:, 1] - 0.045, 0)) / 0.115) * ramp((p[:, 1] + 0.094) / 0.035)
        return unit(way + 0.5 * n) * (h ** 0.85 * far * (0.22 + 0.78 * full))[:, None]
    return _shells("afro", "curls", 14, rise)


# ------------------------------------------------------------------ building

GROWN = {"slick": _slick, "long": _long, "mullet": _mullet, "ponytail": _ponytail, "spiky": _spiky, "mohawk": _mohawk,
         "flattop": _flattop}
BEARDS = {"moustache": _moustache, "horseshoe": _horseshoe, "goatee": _goatee, "beard": _full_beard}


def build(only=()):
    """Every hairstyle as an object of its name, and "facial_<style>" for the beards."""
    from . import headliners, overclock
    styles = {**GROWN, **headliners.LOCKS, "surge": overclock.surge}
    out = [make().object(name) for name, make in styles.items() if not only or name in only]
    out += [make().object(f"facial_{name}", FACE_SHAPES) for name, make in BEARDS.items() if not only or f"facial_{name}" in only]
    return out + ([build_afro()] if not only or "afro" in only else [])
