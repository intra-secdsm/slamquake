"""The mesh builder behind the ring, the arenas and the props.

Shapes are made with numpy: rounded boxes, turned profiles, bent pipes, plates and draped sheets. Every
one gets its exact smooth normals, texture coordinates in metres (so that game/arena/surface.gdshader can
lay the same steel, cloth or wood over anything) and a colour:
  red    how open the place is (1 = not in a corner)
  green  1 on rounded edges, where paint wears off
  blue   a shade of its own for each piece
Printed pieces also carry the place of their artwork in game/assets/generated/textures/signs.png in a
second set of coordinates.
"""
import json
import math
from contextlib import contextmanager
from functools import cache

import bpy
import numpy as np
from mathutils import Matrix, Vector

from .util import ROOT

# Colour, roughness and glow of every material. game/arena/surfaces.gd adds what it is made of.
MATS = {}


@cache
def load_spec():
    with open(ROOT / "game/data/ring_spec.json") as f:
        return json.load(f)


def _mat(name):
    mat = bpy.data.materials.get(name)
    if mat:
        return mat
    spec = MATS[name]
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = (*spec["color"], 1)
    bsdf.inputs["Roughness"].default_value = spec["rough"]
    bsdf.inputs["Metallic"].default_value = spec.get("metal", 0.0)
    if "emit" in spec:
        bsdf.inputs["Emission Color"].default_value = (*spec["emit"], 1)
        bsdf.inputs["Emission Strength"].default_value = spec.get("emit_strength", 1.0)
    return mat


def basis(x, up=(0, 0, 1)):
    """Rotation whose local x axis points along `x`, with local z as close to `up` as it can be."""
    x = Vector(x).normalized()
    up = Vector(up)
    if abs(x.dot(up)) > 0.999:
        up = Vector((0, 1, 0))
    y = up.cross(x).normalized()
    z = x.cross(y)
    return Matrix((x, y, z)).transposed().to_4x4()


def star(r_out, r_in, points=5, turn=0.0):
    out = []
    for i in range(points * 2):
        a = turn + math.pi / 2 + i * math.pi / points
        r = r_out if i % 2 == 0 else r_in
        out.append((r * math.cos(a), r * math.sin(a)))
    return out


# ------------------------------------------------------------------ shapes about the origin
# Each returns points, normals, coordinates, edge wear and faces (triangles or quads).

def _grid(nu, nv, wrap=False):
    """Quads of an (nu, nv) grid of points, counter-clockwise when u x v points at the viewer."""
    i = np.arange(nu * nv).reshape(nu, nv)
    if wrap:
        i = np.concatenate([i, i[:1]])
    return np.stack([i[:-1, :-1], i[1:, :-1], i[1:, 1:], i[:-1, 1:]], -1).reshape(-1, 4)


# outward axis, and the axes that run across the face and up it
_FACES = (((1, 0, 0), (0, 1, 0), (0, 0, 1)), ((-1, 0, 0), (0, -1, 0), (0, 0, 1)), ((0, 1, 0), (-1, 0, 0), (0, 0, 1)),
          ((0, -1, 0), (1, 0, 0), (0, 0, 1)), ((0, 0, 1), (1, 0, 0), (0, 1, 0)), ((0, 0, -1), (-1, 0, 0), (0, 1, 0)))


@cache
def rounded_box(size, bevel=0.0, segments=2, cuts=(1, 1, 1)):
    half = np.array(size) / 2
    r = min(bevel, half.min() * 0.999)
    k = max(1, (segments + 1) // 2)
    out = []
    total = 0
    for face in _FACES:
        out_, u, v = np.array(face, float)
        lines = []
        for way in (u, v):
            axis = int(np.argmax(np.abs(way)))
            flat = np.linspace(-1, 1, cuts[axis] + 1) * (half[axis] - r)
            bend = np.linspace(0, math.pi / 4, k + 1)[1:] if r > 0 else np.zeros(0)
            at = np.concatenate([np.full(len(bend), flat[0]), flat, np.full(len(bend), flat[-1])])
            lines.append((at, np.concatenate([-bend[::-1], np.zeros(len(flat)), bend])))
        (au, bu), (av, bv) = lines
        au, av = np.meshgrid(au, av, indexing="ij")
        bu, bv = np.meshgrid(bu, bv, indexing="ij")
        n = out_ + np.tan(bu)[..., None] * u + np.tan(bv)[..., None] * v
        n = n / np.linalg.norm(n, axis=-1, keepdims=True)
        deep = np.abs(out_) @ half - r
        p = out_ * deep + au[..., None] * u + av[..., None] * v + r * n
        uv = np.stack([au + r * bu, av + r * bv], -1)
        edge = ((np.abs(bu) + np.abs(bv)) > 1e-6).astype(float)
        out.append((p.reshape(-1, 3), n.reshape(-1, 3), uv.reshape(-1, 2), edge.ravel(), _grid(*au.shape) + total))
        total += au.size
    return tuple(np.concatenate(x) for x in zip(*out))


def turned(profile, segments=20, sharp=math.radians(38), arc=(0.0, math.tau)):
    """A profile of (radius, height) points, going up the outside, turned about z. Corners sharper than `sharp`
    stay crisp."""
    profile = np.asarray(profile, float)
    way = np.diff(profile, axis=0)
    length = np.hypot(*way.T)
    keep = length > 1e-9
    profile = np.concatenate([profile[:1], profile[1:][keep]])
    way, length = way[keep], length[keep]
    way /= length[:, None]
    turn = np.arccos(np.clip((way[1:] * way[:-1]).sum(1), -1, 1))
    cut = [0, *(np.nonzero(turn > sharp)[0] + 1), len(way)]
    a = np.linspace(arc[0], arc[1], segments + 1)
    out, total = [], 0
    for lo, hi in zip(cut, cut[1:]):
        pts, steps = profile[lo:hi + 1], way[lo:hi]
        slope = np.concatenate([steps[:1], (steps[1:] + steps[:-1]), steps[-1:]])
        slope /= np.linalg.norm(slope, axis=1, keepdims=True)
        nr, nz = slope[:, 1], -slope[:, 0]                        # outward from a profile that climbs
        r, z = pts.T
        cos, sin = np.cos(a)[:, None], np.sin(a)[:, None]
        p = np.stack(np.broadcast_arrays(r * cos, r * sin, z), -1)
        n = np.stack(np.broadcast_arrays(nr * cos, nr * sin, nz), -1)
        if np.abs(nz).min() > 0.8:                                # a flat end: straight across
            uv = np.stack([p[..., 0] * np.sign(nz.mean()), p[..., 1]], -1)
        else:
            s = np.concatenate([[0], np.cumsum(length[lo:hi])])
            uv = np.stack(np.broadcast_arrays(a[:, None] * r.max(), s), -1)
        out.append((p.reshape(-1, 3), n.reshape(-1, 3), uv.reshape(-1, 2), np.zeros(p[..., 0].size), _grid(segments + 1, len(pts)) + total))
        total += p[..., 0].size
    return tuple(np.concatenate(x) for x in zip(*out))


def rounded(points, radius, steps=4):
    """A run of points with every corner replaced by an arc."""
    p = [np.asarray(q, float) for q in points]
    out = [p[0]]
    for a, b, c in zip(p, p[1:], p[2:]):
        u, v = a - b, c - b
        lu, lv = np.linalg.norm(u), np.linalg.norm(v)
        u, v = u / lu, v / lv
        half = math.acos(np.clip(u @ v, -1, 1)) / 2
        if half > math.pi / 2 - 0.02:
            out.append(b)
            continue
        cut = min(radius / math.tan(half), 0.45 * lu, 0.45 * lv)
        r = cut * math.tan(half)
        axis = (u + v) / np.linalg.norm(u + v)
        middle = b + axis * (r / math.sin(half))
        start, end = b + u * cut - middle, b + v * cut - middle
        sweep = math.pi - 2 * half
        for k in range(steps + 1):
            t = k / steps
            out.append(middle + (start * math.sin((1 - t) * sweep) + end * math.sin(t * sweep)) / math.sin(sweep))
    out.append(p[-1])
    return np.array(out)


def swept(path, radius, segments=10, close=False, squash=1.0, up=None):
    """A round bar along a path, with flat ends unless the path closes on itself. `radius` may change along it."""
    path = np.asarray(path, float)
    radius = np.broadcast_to(np.asarray(radius, float), (len(path),))
    if close:
        way = np.roll(path, -1, 0) - np.roll(path, 1, 0)
    else:
        way = np.gradient(path, axis=0)
    way /= np.maximum(np.linalg.norm(way, axis=1, keepdims=True), 1e-12)
    # carry one direction along the path without twisting it
    side = np.cross(way[0], up if up is not None else ((0, 0, 1) if abs(way[0][2]) < 0.9 else (0, 1, 0)))
    side /= np.linalg.norm(side)
    sides = []
    for t in way:
        side = side - t * (side @ t)
        side /= np.linalg.norm(side)
        sides.append(side)
    sides = np.array(sides)
    tops = np.cross(sides, way)
    a = np.arange(segments + 1) * math.tau / segments
    n = sides[:, None] * np.cos(a)[None, :, None] + tops[:, None] * np.sin(a)[None, :, None]
    p = path[:, None] + (sides[:, None] * np.cos(a)[None, :, None] + squash * tops[:, None] * np.sin(a)[None, :, None]) * radius[:, None, None]
    s = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(path, axis=0), axis=1))])
    if close:
        p, n = np.concatenate([p, p[:1]]), np.concatenate([n, n[:1]])
        s = np.append(s, s[-1] + np.linalg.norm(path[0] - path[-1]))
    uv = np.stack(np.broadcast_arrays(-a[None] * radius.max(), s[:, None]), -1)
    faces = _grid(*p.shape[:2])
    out = [(p.reshape(-1, 3), n.reshape(-1, 3), uv.reshape(-1, 2), np.zeros(p[..., 0].size), faces)]
    if not close:
        total = p[..., 0].size
        for end, sign in ((0, -1), (-1, 1)):
            ring = p[end, :-1]
            q = np.concatenate([[path[end]], ring])
            i = np.arange(segments)
            fan = np.stack([np.zeros_like(i), 1 + i, 1 + (i + 1) % segments], 1)
            if sign > 0:
                fan = fan[:, ::-1]
            flat = q - path[end]
            out.append((q, np.broadcast_to(way[end] * sign, q.shape), np.stack([-sign * flat @ sides[end], flat @ tops[end]], 1),
                        np.zeros(len(q)), np.concatenate([fan, fan[:, 2:]], 1) + total))
            total += len(q)
    return tuple(np.concatenate(x) for x in zip(*out))


def _cross(a, b, c):
    return (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0])


def ears(outline):
    """Triangles of a simple polygon (counter-clockwise), always cut in the same order."""
    p = [tuple(map(float, q)) for q in outline]
    left, out = list(range(len(p))), []
    while len(left) > 3:
        best = None
        for k in range(len(left)):
            a, b, c = left[k - 1], left[k], left[(k + 1) % len(left)]
            area = _cross(p[a], p[b], p[c])
            if area <= 1e-14:
                continue
            if any(q not in (a, b, c) and p[q] not in (p[a], p[b], p[c]) and _cross(p[a], p[b], p[q]) >= 0
                   and _cross(p[b], p[c], p[q]) >= 0 and _cross(p[c], p[a], p[q]) >= 0 for q in left):
                continue
            long = max(math.dist(p[a], p[b]), math.dist(p[b], p[c]), math.dist(p[c], p[a]))
            quality = round(area / long ** 2, 6)
            if best is None or quality > best[0]:
                best = (quality, k)
        if best is None:                    # only slivers are left
            break
        k = best[1]
        out.append((left[k - 1], left[k], left[(k + 1) % len(left)]))
        del left[k]
    if len(left) == 3:
        out.append(tuple(left))
    return out


def keyhole(outer, holes):
    """One outline that runs into each hole and back out, so that it can be cut into triangles."""
    loop = [tuple(map(float, p)) for p in outer]
    for hole in sorted(holes, key=lambda h: -max(p[0] for p in h)):
        hole = [tuple(map(float, p)) for p in hole]
        if sum(_cross((0, 0), a, b) for a, b in zip(hole, hole[1:] + hole[:1])) > 0:
            hole.reverse()                  # holes run the other way round
        i, j = min(((i, j) for i in range(len(loop)) for j in range(len(hole))), key=lambda k: math.dist(loop[k[0]], hole[k[1]]))
        loop = loop[:i + 1] + hole[j:] + hole[:j + 1] + loop[i:]
    return loop


def inset(outline, by):
    """An outline moved in by `by` all round (counter-clockwise; corners stay corners)."""
    p = np.asarray(outline, float)
    before, after = p - np.roll(p, 1, 0), np.roll(p, -1, 0) - p
    before /= np.linalg.norm(before, axis=1, keepdims=True)
    after /= np.linalg.norm(after, axis=1, keepdims=True)
    n0, n1 = np.stack([-before[:, 1], before[:, 0]], 1), np.stack([-after[:, 1], after[:, 0]], 1)
    n = n0 + n1
    return p + n * (by / np.maximum((n * n0).sum(1), 0.25))[:, None]


# ------------------------------------------------------------------ the builder

class Builder:
    """Collects shapes, by material, into one mesh object. `lamps` lists the lights among them, for the game to
    switch on (see arena.lamp)."""

    def __init__(self, name):
        self.name = name
        self.parts = {}
        self.pieces = 0
        self.lamps = []
        self.frame = None

    @contextmanager
    def moved(self, frame):
        """Everything added inside is moved by `frame` (a 4x4 matrix) on top of its own place."""
        before = self.frame
        self.frame = frame if before is None else before @ frame
        try:
            yield self
        finally:
            self.frame = before

    def add(self, mat, shape, place=None, art=None, shade=None, open_=None, uv_turn=False):
        """A shape (points, normals, coordinates, wear, faces) put in its `place` (a 4x4 matrix)."""
        p, n, uv, edge, faces = shape
        if self.frame is not None:
            place = self.frame if place is None else self.frame @ place
        if place is not None:
            m = np.array(place)
            rot = m[:3, :3]
            p = p @ rot.T + m[:3, 3]
            flat = np.linalg.inv(rot)
            n = n @ flat
            n = n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12)
        self.pieces += 1
        k = self.pieces
        shift = np.array([(k * 0.6180339887) % 1.0, (k * 0.7548776662) % 1.0]) * 7.0
        uv = (uv[:, ::-1] * [1, -1] if uv_turn else uv) + shift
        colour = np.empty((len(p), 4))
        colour[:, 0] = 1.0 if open_ is None else open_
        colour[:, 1] = edge
        colour[:, 2] = (k * 0.5698402910) % 1.0 if shade is None else shade
        colour[:, 3] = 1.0
        self.parts.setdefault(mat, []).append((p, n, uv, np.zeros((len(p), 2)) if art is None else art, colour, faces))

    def box(self, mat, center, size, rot_z=0.0, bevel=0.0, basis=None, segments=3, cuts=(1, 1, 1), **options):
        """A box; `basis` (a rotation matrix) replaces the turn about z."""
        rot = basis if basis is not None else Matrix.Rotation(rot_z, 4, "Z")
        shape = rounded_box(tuple(float(abs(v)) for v in size), float(bevel), segments, tuple(cuts))
        self.add(mat, shape, Matrix.Translation(center) @ rot, **options)

    def turn(self, mat, profile, base=(0, 0, 0), axis=(0, 0, 1), segments=20, **options):
        """A (radius, height) profile turned about an axis through `base`."""
        m = Matrix.Translation(base) @ (basis(axis) @ Matrix.Rotation(math.pi / 2, 4, "Y") if tuple(axis) != (0, 0, 1) else Matrix.Identity(4))
        self.add(mat, turned(profile, segments), m, **options)

    def cylinder(self, mat, base, height, radius, segments=20, radius2=None, rim=0.0, **options):
        self.turn(mat, _drum(radius, radius if radius2 is None else radius2, height, rim), base, segments=segments, **options)

    def tube(self, mat, a, b, radius, segments=12, radius2=None, rim=0.0, ends=True, **options):
        """A cylinder from a to b, capped unless its `ends` are hidden."""
        a, b = Vector(a), Vector(b)
        profile = _drum(radius, radius if radius2 is None else radius2, (b - a).length, rim)
        self.turn(mat, profile if ends else profile[1:-1], a, tuple(b - a), segments, **options)

    def pipe(self, mat, points, radius, segments=10, bend=None, steps=4, **options):
        """A bent bar through a run of points."""
        path = rounded([tuple(p) for p in points], (bend or 3.0 * radius), steps) if len(points) > 2 else np.array([tuple(p) for p in points], float)
        self.add(mat, swept(path, radius, segments), **options)

    def sweep(self, mat, path, radius, segments=10, **options):
        keys = {k: options.pop(k) for k in ("close", "squash", "up") if k in options}
        self.add(mat, swept(np.array([tuple(p) for p in path], float), radius, segments, **keys), **options)

    def ball(self, mat, center, radius, segments=12, **options):
        a = np.linspace(-math.pi / 2, math.pi / 2, max(4, segments // 2) + 1)
        self.turn(mat, np.stack([np.cos(a), np.sin(a)], 1) * radius, center, segments=segments, **options)

    def sheet(self, mat, points, uv=None, wrap=False, **options):
        """A bent sheet through a grid of points (across, up, 3) seen from the side where across x up points at you."""
        p = np.asarray(points, float)
        q = np.concatenate([p[-2:-1], p, p[1:2]]) if wrap else p
        du, dv = np.gradient(q, axis=0), np.gradient(q, axis=1)
        if wrap:
            du, dv = du[1:-1], dv[1:-1]
        n = np.cross(du, dv)
        n /= np.maximum(np.linalg.norm(n, axis=-1, keepdims=True), 1e-12)
        if uv is None:
            along = lambda d, axis: np.cumsum(np.concatenate([np.zeros_like(np.take(d, [0], axis)), d], axis), axis)       # noqa: E731
            uv = np.stack([along(np.linalg.norm(np.diff(p, axis=0), axis=-1), 0), along(np.linalg.norm(np.diff(p, axis=1), axis=-1), 1)], -1)
        self.add(mat, (p.reshape(-1, 3), n.reshape(-1, 3), np.asarray(uv, float).reshape(-1, 2), np.zeros(p[..., 0].size), _grid(*p.shape[:2])), **options)

    def panel(self, mat, corner, across, up, nu=1, nv=1, art=None, open_=None, **options):
        """A flat rectangle seen from the side where across x up points at you. `art` = (u0, v0, u1, v1) is its place in
        the second coordinates, and `open_` a number or a function of the place (0..1, 0..1) on it."""
        o, u, v = (np.array(tuple(x), float) for x in (corner, across, up))
        s, t = np.meshgrid(np.linspace(0, 1, nu + 1), np.linspace(0, 1, nv + 1), indexing="ij")
        n = np.cross(u, v)
        uv = np.stack([s * np.linalg.norm(u), t * np.linalg.norm(v)], -1).reshape(-1, 2)
        if art is not None:
            art = np.stack([art[0] + s * (art[2] - art[0]), art[1] + t * (art[3] - art[1])], -1).reshape(-1, 2)
        p = (o + s[..., None] * u + t[..., None] * v).reshape(-1, 3)
        self.add(mat, (p, np.broadcast_to(n / np.linalg.norm(n), p.shape), uv, np.zeros(len(p)), _grid(nu + 1, nv + 1)), art=art,
                 open_=open_(s, t).ravel() if callable(open_) else open_, **options)

    def polygon(self, mat, points, flip=False, **options):
        """A flat face through `points` (counter-clockwise seen from its front)."""
        p = np.array([tuple(q) for q in (reversed(points) if flip else points)], float)
        n = sum(np.cross(p[i] - p[0], p[i + 1] - p[0]) for i in range(1, len(p) - 1))
        n /= max(np.linalg.norm(n), 1e-12)
        frame = np.array(basis(Vector(n)))[:3, :3]
        flat = (p - p[0]) @ frame[:, 1:]
        faces = [(a, b, c, c) for a, b, c in ears(flat)]
        self.add(mat, (p, np.broadcast_to(n, p.shape), flat, np.zeros(len(p)), np.array(faces, int).reshape(-1, 4)), **options)

    def prism(self, mat, outline, origin, basis, depth, bevel=0.0, holes=(), **options):
        """`outline` (2D points, counter-clockwise) in the local xy plane of `basis` at `origin`, pushed out `depth`
        along local z. `bevel` cuts the front edge."""
        place = Matrix.Translation(origin) @ basis
        loops = [np.asarray(outline, float)] + [np.asarray(h, float)[::1 if _area(h) < 0 else -1] for h in holes]
        fronts = [inset(loop, bevel) for loop in loops] if bevel else loops
        shapes = []
        for rims, z, sign in ((loops, 0.0, -1), (fronts, depth, 1)):
            cap = keyhole(rims[0], rims[1:]) if holes else rims[0].tolist()
            tris, q = np.array(ears(cap), int).reshape(-1, 3)[:, ::sign], np.array(cap, float)
            shapes.append((np.column_stack([q, np.full(len(q), z)]), np.tile([0.0, 0.0, sign], (len(q), 1)), q * [sign, 1], np.zeros(len(q)),
                           np.concatenate([tris, tris[:, 2:]], 1)))
        for loop, front in zip(loops, fronts):
            for lo, z0, hi, z1 in [(loop, 0.0, loop, depth - bevel)] + ([(loop, depth - bevel, front, depth)] if bevel else []):
                along = 0.0
                for i in range(len(lo)):
                    j = (i + 1) % len(lo)
                    q = np.array([(*lo[i], z0), (*lo[j], z0), (*hi[j], z1), (*hi[i], z1)])
                    n = np.cross(q[1] - q[0], q[3] - q[0])
                    wide = math.dist(lo[i], lo[j])
                    if wide < 1e-9 or z1 - z0 < 1e-9:
                        continue
                    shapes.append((q, np.tile(n / np.linalg.norm(n), (4, 1)), np.array([(along, z0), (along + wide, z0), (along + wide, z1), (along, z1)]),
                                   np.full(4, 1.0 if z0 > 0 else 0.0), np.array([[0, 1, 2, 3]])))
                    along += wide
        total, out = 0, []
        for p, n, uv, edge, faces in shapes:
            out.append((p, n, uv, edge, faces + total))
            total += len(p)
        self.add(mat, tuple(np.concatenate(x) for x in zip(*out)), place, **options)

    def text(self, mat, string, center, right, up, height, depth=0.01, slant=0.12, bevel=0.0, width=None, grow=0.0, arch=None):
        """Raised capitals centred on `center`, running along `right`. `grow` makes them that much fatter all round, for an
        outline behind others; `arch` maps the place along the line (-1..1) to a factor on their height."""
        from .artwork import lettering
        right, up = Vector(right).normalized(), Vector(up).normalized()
        frame = Matrix((right, up, right.cross(up))).transposed().to_4x4()
        for letter in lettering(string, height, slant=slant, width=width, grow=arch):
            loops = [loop if _area(loop) > 0 else loop[::-1] for loop in letter]
            if grow:
                loops = [inset(loop, -grow if k == 0 or not _within(loops[0], loops[k][0]) else grow) for k, loop in enumerate(loops)]
            if len(loops) > 1 and not _within(loops[0], loops[1][0]):       # separate pieces, as in "!"
                for loop in loops:
                    self.prism(mat, loop, center, frame, depth, bevel)
            else:
                self.prism(mat, loops[0], center, frame, depth, bevel, holes=loops[1:])

    def finish(self, paint=None):
        """The mesh object. `paint` turns each material into a vertex colour instead, on one surface."""
        names = list(self.parts)
        verts, normals, uv, art, colour, tris, index = [], [], [], [], [], [], []
        total = 0
        for k, name in enumerate(names):
            for p, n, t, a, c, f in self.parts[name]:
                f = np.asarray(f, int)
                f = np.concatenate([f[:, [0, 1, 2]], f[:, [0, 2, 3]]])
                q = p[f]
                size = np.linalg.norm(np.cross(q[:, 1] - q[:, 0], q[:, 2] - q[:, 0]), axis=1)
                f = f[size > 1e-10]
                verts.append(p), normals.append(n), uv.append(t), art.append(a)
                colour.append(np.tile([*paint(name), 1.0], (len(p), 1)) if paint else c)
                tris.append(f + total)
                index.append(np.full(len(f), 0 if paint else k))
                total += len(p)
        verts, normals, uv, art, colour, tris, index = (np.concatenate(x) for x in (verts, normals, uv, art, colour, tris, index))
        me = bpy.data.meshes.new(self.name)
        me.vertices.add(len(verts))
        me.vertices.foreach_set("co", verts.astype(np.float32).ravel())
        me.loops.add(len(tris) * 3)
        me.loops.foreach_set("vertex_index", tris.astype(np.int32).ravel())
        me.polygons.add(len(tris))
        me.polygons.foreach_set("loop_start", np.arange(len(tris), dtype=np.int32) * 3)
        me.polygons.foreach_set("material_index", index.astype(np.int32))
        me.polygons.foreach_set("use_smooth", np.ones(len(tris), bool))
        for name in () if paint else names:
            me.materials.append(_mat(name))
        corner = tris.ravel()
        layers = [("UVMap", uv)] + ([("Print", art)] if art.any() else [])
        for name, data in layers:
            me.uv_layers.new(name=name).data.foreach_set("uv", data[corner].astype(np.float32).ravel())
        tint = me.color_attributes.new("Color", "FLOAT_COLOR", "POINT")
        tint.data.foreach_set("color", colour.astype(np.float32).ravel())
        me.color_attributes.active_color = tint
        me.update(calc_edges=True)
        me.normals_split_custom_set_from_vertices(normals.astype(np.float32).tolist())
        ob = bpy.data.objects.new(self.name, me)
        bpy.context.scene.collection.objects.link(ob)
        return ob


def _area(loop):
    p = np.asarray(loop, float)
    q = np.roll(p, -1, 0)
    return 0.5 * float(np.sum(p[:, 0] * q[:, 1] - q[:, 0] * p[:, 1]))


def _within(loop, point):
    x, y = point
    inside = False
    for (ax, ay), (bx, by) in zip(loop, np.roll(loop, -1, 0)):
        if (ay <= y) != (by <= y) and x < ax + (y - ay) / (by - ay) * (bx - ax):
            inside = not inside
    return inside


def _drum(r0, r1, height, rim=0.0):
    """The profile of a capped cylinder or cone, its rims rounded by `rim`."""
    if not rim:
        return [(0, 0), (r0, 0), (r1, height), (0, height)]
    a = np.linspace(0, math.pi / 2, 4)
    low = [(r0 - rim + rim * math.sin(t), rim - rim * math.cos(t)) for t in a]
    high = [(r1 - rim + rim * math.cos(t), height - rim + rim * math.sin(t)) for t in a]
    return [(0, 0), *low, *high, (0, height)]
