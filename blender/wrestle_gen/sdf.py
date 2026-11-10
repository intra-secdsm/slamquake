"""Vectorized signed-distance modelling and surface-nets polygonization (numpy only).

Shapes are built from primitives combined with smooth unions/subtractions, then
polygonized on a regular grid (sampled sparsely, near the surface only). Every primitive is tagged with a bone so skin weights
can be derived from the same distances.
"""
import os
from concurrent.futures import ThreadPoolExecutor

import numpy as np

INF = np.float32(1e6)


def _len(v):
    return np.sqrt(np.einsum("...i,...i->...", v, v))


def _frame(axis):
    """Orthonormal 3x3 matrix whose first row is `axis`."""
    x = np.asarray(axis, np.float64)
    x = x / np.linalg.norm(x)
    up = np.array([0.0, 0.0, 1.0]) if abs(x[2]) < 0.9 else np.array([0.0, 1.0, 0.0])
    y = np.cross(up, x)
    y /= np.linalg.norm(y)
    z = np.cross(x, y)
    return np.stack([x, y, z])


# ---------------------------------------------------------------- primitives

def sphere(p, c, r):
    return _len(p - np.asarray(c, np.float32)) - r


def ellipsoid(p, c, radii, axis=None, frame=None):
    """Ellipsoid centred at c. With `axis`, radii[0] lies along that direction; with `frame`
    (three orthonormal rows), each radius lies along its row."""
    q = p - np.asarray(c, np.float32)
    if frame is not None:
        q = q @ np.asarray(frame, np.float32).T
    elif axis is not None:
        q = q @ _frame(axis).T.astype(np.float32)
    r = np.asarray(radii, np.float32)
    k0 = _len(q / r)
    k1 = _len(q / (r * r))
    return k0 * (k0 - 1.0) / np.maximum(k1, 1e-9)


def rbox(p, c, half, r, frame=None):
    """Box with half-sizes `half` (along the rows of `frame`, if given) and edges rounded by r."""
    q = p - np.asarray(c, np.float32)
    if frame is not None:
        q = q @ np.asarray(frame, np.float32).T
    d = np.abs(q) - (np.asarray(half, np.float32) - r)
    return _len(np.maximum(d, 0.0)) + np.minimum(d.max(1), 0.0) - r


def slab(p, a, b, r1, r2, z0, z1, r):
    """A flat slab between heights z0 and z1 whose outline is a tapered capsule from a (radius
    r1) to b (radius r2) in the xy plane; edges rounded by r."""
    flat = np.concatenate([p[:, :2], np.zeros((len(p), 1), np.float32)], 1)
    outline = round_cone(flat, (a[0], a[1], 0.0), (b[0], b[1], 0.0), r1, r2)
    w = np.stack([outline + r, np.abs(p[:, 2] - 0.5 * (z0 + z1)) - 0.5 * (z1 - z0) + r], 1)
    return np.minimum(w.max(1), 0.0) + _len(np.maximum(w, 0.0)) - r


def eye_slot(p, c, half_w, up, down, tilt=0.0, depth=0.0):
    """An almond-shaped opening seen from the front (-y): half_w wide, its lids arching `up`
    and `down` from the corners, turned by `tilt` radians about y. It runs forward from the
    plane y = c.y + depth."""
    dx, dz = p[:, 0] - c[0], p[:, 2] - c[2]
    ct, st = np.cos(tilt), np.sin(tilt)
    u, v = ct * dx + st * dz, ct * dz - st * dx
    arch = 1.0 - (u / half_w) ** 2
    return np.maximum(np.maximum(v - up * arch, -v - down * arch), p[:, 1] - c[1] - depth)


def round_cone(p, a, b, r1, r2):
    """Capsule from a (radius r1) to b (radius r2). After Inigo Quilez."""
    a = np.asarray(a, np.float32)
    ba = np.asarray(b, np.float32) - a
    l2 = float(ba @ ba)
    rr = r1 - r2
    a2 = l2 - rr * rr
    il2 = 1.0 / l2
    pa = p - a
    y = pa @ ba
    z = y - l2
    xv = pa * l2 - y[:, None] * ba
    x2 = np.einsum("ij,ij->i", xv, xv)
    y2 = y * y * l2
    z2 = z * z * l2
    k = np.sign(rr) * rr * rr * x2
    return np.where(
        np.sign(z) * a2 * z2 > k, np.sqrt(x2 + z2) * il2 - r2,
        np.where(np.sign(y) * a2 * y2 < k, np.sqrt(x2 + y2) * il2 - r1,
                 (np.sqrt(np.maximum(x2 * a2 * il2, 0)) + y * rr) * il2 - r1))


def half_space(p, normal, offset):
    """Inside where dot(p, normal) > offset."""
    n = np.asarray(normal, np.float32)
    n = n / np.linalg.norm(n)
    return offset - p @ n


def smin(a, b, k):
    if k <= 0:
        return np.minimum(a, b)
    h = np.maximum(k - np.abs(a - b), 0.0) / k
    return np.minimum(a, b) - h * h * k * 0.25


def smax(a, b, k):
    return -smin(-a, -b, k)


# ---------------------------------------------------------------- shape model

class Prim:
    """One primitive. op: 'add' (smooth union), 'sub' (smooth subtract), 'and' (smooth intersect)."""

    def __init__(self, fn, bone=None, k=0.02, op="add", **params):
        self.fn, self.bone, self.k, self.op, self.params = fn, bone, k, op, params

    def eval(self, p):
        return self.fn(p, **self.params)


class Shape:
    def __init__(self, prims):
        self.prims = list(prims)

    def eval(self, p, want_bones=False):
        p = np.asarray(p, np.float32)
        d = np.full(len(p), INF, np.float32)
        bones = {}
        for pr in self.prims:
            di = pr.eval(p).astype(np.float32)
            if pr.op == "add":
                d = smin(d, di, pr.k)
                if want_bones and pr.bone:
                    prev = bones.get(pr.bone)
                    bones[pr.bone] = di if prev is None else np.minimum(prev, di)
            elif pr.op == "sub":
                d = smax(d, -di, pr.k)
            elif pr.op == "and":
                d = smax(d, di, pr.k)
        return (d, bones) if want_bones else d

    def eval_chunked(self, p, chunk=100_000):
        """eval() over a large point set, in chunks spread over the CPU cores (numpy releases
        the GIL in its array kernels). The result does not depend on the chunking."""
        out = np.empty(len(p), np.float32)
        starts = range(0, len(p), chunk)

        def run(i):
            out[i:i + chunk] = self.eval(p[i:i + chunk])

        if len(starts) > 1:
            with ThreadPoolExecutor(max_workers=min(16, os.cpu_count() or 1)) as pool:
                list(pool.map(run, starts))
        else:
            for i in starts:
                run(i)
        return out

    def gradient(self, p, h=1e-3):
        g = np.empty_like(p)
        for i in range(3):
            o = np.zeros(3, np.float32)
            o[i] = h
            g[:, i] = (self.eval(p + o) - self.eval(p - o)) / (2 * h)
        return g

    def project(self, p, iters=3):
        """Move points onto the zero surface along the field gradient."""
        p = p.astype(np.float32).copy()
        for _ in range(iters):
            d = self.eval(p)
            g = self.gradient(p)
            g2 = np.maximum(np.einsum("ij,ij->i", g, g), 1e-8)
            p -= g * (d / g2)[:, None]
        return p


# ---------------------------------------------------------------- meshing

_CORNERS = np.array([(0, 0, 0), (1, 0, 0), (0, 1, 0), (1, 1, 0),
                     (0, 0, 1), (1, 0, 1), (0, 1, 1), (1, 1, 1)])
_EDGES = [(0, 1), (2, 3), (4, 5), (6, 7), (0, 2), (1, 3),
          (4, 6), (5, 7), (0, 4), (1, 5), (2, 6), (3, 7)]


def polygonize(shape, bmin, bmax, h, block=4):
    """Naive surface nets on a sparse lattice. Returns (verts Nx3, quads Mx4).

    The field is sampled on a coarse lattice (`block` cells of size h per side) first; only
    blocks that can hold the surface are sampled at h, so a fine mesh costs time and memory in
    proportion to its area rather than to the volume of its bounding box.
    """
    bmin = np.asarray(bmin, np.float64)
    big = h * block
    nc = np.maximum(np.ceil((np.asarray(bmax, np.float64) - bmin) / big).astype(np.int64), 1)

    # coarse pass: a block can hold the surface if its corners change sign, or if one of them
    # is closer to the surface than the furthest point of the block is from a corner (with a
    # margin for the primitives whose distances are approximate)
    grid = np.stack(np.meshgrid(*[np.arange(n + 1) for n in nc], indexing="ij"), -1).reshape(-1, 3)
    coarse = shape.eval_chunked((bmin + grid * big).astype(np.float32)).reshape(nc + 1)
    near = np.zeros(nc, bool)
    any_in = np.zeros(nc, bool)
    all_in = np.ones(nc, bool)
    for i, j, k in _CORNERS:
        c = coarse[i:nc[0] + i, j:nc[1] + j, k:nc[2] + k]
        near |= np.abs(c) < 1.3 * big
        any_in |= c < 0
        all_in &= c < 0
    blocks = np.argwhere(near | (any_in & ~all_in))

    # fine cells of those blocks, and the lattice nodes at their corners
    off = np.stack(np.meshgrid(*[np.arange(block)] * 3, indexing="ij"), -1).reshape(-1, 3)
    cells = (blocks[:, None, :] * block + off[None]).reshape(-1, 3)
    n1, n2 = int(nc[1] * block + 2), int(nc[2] * block + 2)

    def key(ijk):
        return (ijk[:, 0] * n1 + ijk[:, 1]) * n2 + ijk[:, 2]

    corner_keys = [key(cells + c) for c in _CORNERS]
    node_keys = np.unique(np.concatenate(corner_keys))
    nodes = np.stack([node_keys // (n1 * n2), node_keys // n2 % n1, node_keys % n2], 1)
    F = shape.eval_chunked((bmin + nodes * h).astype(np.float32))
    vals = [F[np.searchsorted(node_keys, ck)] for ck in corner_keys]
    del corner_keys, nodes, F

    any_in = np.zeros(len(cells), bool)
    all_in = np.ones(len(cells), bool)
    for v in vals:
        any_in |= v < 0
        all_in &= v < 0
    active = any_in & ~all_in
    cells = cells[active]
    vals = [v[active] for v in vals]
    order = np.argsort(key(cells), kind="stable")
    cells = cells[order]
    vals = [v[order] for v in vals]
    cell_keys = key(cells)

    # one vertex per surface cell: the mean of its edge crossings
    acc = np.zeros((len(cells), 3), np.float64)
    cnt = np.zeros(len(cells), np.float64)
    for a, b in _EDGES:
        va, vb = vals[a], vals[b]
        cross = (va < 0) != (vb < 0)
        t = np.where(cross, va / np.where(cross, va - vb, 1.0), 0.0)
        pt = _CORNERS[a] + t[:, None] * (_CORNERS[b] - _CORNERS[a])
        acc[cross] += pt[cross]
        cnt[cross] += 1
    verts = (bmin + (cells + acc / cnt[:, None]) * h).astype(np.float32)

    # one quad per lattice edge that crosses the surface, joining the four cells around it.
    # Every such edge starts at the lowest corner of some surface cell.
    quads = []
    missing = 0
    for axis in range(3):
        u, v = (axis + 1) % 3, (axis + 2) % 3
        crossing = (vals[0] < 0) != (vals[(1, 2, 4)[axis]] < 0)
        base = cells[crossing]
        flip = vals[0][crossing] < 0

        def cell(du, dv):
            c = base.copy()
            c[:, u] -= du
            c[:, v] -= dv
            k = key(c)
            idx = np.minimum(np.searchsorted(cell_keys, k), len(cell_keys) - 1)
            return np.where(cell_keys[idx] == k, idx, -1)

        # wound so that the faces look out of the shape
        q = np.stack([cell(1, 0), cell(0, 0), cell(0, 1), cell(1, 1)], 1)
        q[flip] = q[flip][:, ::-1]
        ok = (q >= 0).all(1)
        missing += int((~ok).sum())
        quads.append(q[ok])
    if missing:
        print(f"polygonize: {missing} faces at the edge of the sampled volume were dropped")
    return verts, np.concatenate(quads)
