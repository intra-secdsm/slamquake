"""The human body every wrestler shares: the CC0 sculpts in blender/sources, fitted to the rig.

`load()` reads the male and female sculpts, which share one vertex numbering. `fitted(sex)` moves a
sculpt from its own pose and size into the game's rest pose, so that its joints land exactly on the
rig's: each bone's part is turned, stretched to the bone's length and thickened, and smooth weights
blend the parts together. The head keeps its proportions.

Everything works on the "cage", the sculpt at one subdivision (a vertex for each corner, edge and
face of the original mesh). That is the mesh the game draws; the finer sculpted detail goes into
its normal map (see textures.py).
"""
from functools import cache
from pathlib import Path
from types import SimpleNamespace

import bpy
import numpy as np

from . import rig

SOURCE = Path(__file__).resolve().parents[1] / "sources/human_base.npz"

HEAD_SCALE = 1.03
EYE = np.array((0.0339, -0.0785, 1.79))         # centre of the left eyeball in the game's rest pose
EYE_RADIUS = 0.0124

# The rig's joints inside the male sculpt, in its own space (left side). The female sculpt's are
# found from these by how far the skin around each joint moved between the two.
JOINTS = {
    "hips": (0, 0.0, 0.886), "spine": (0, 0.0, 0.993), "chest": (0, 0.0, 1.152), "neck": (0, 0.004, 1.385),
    "clavicle": (0.027, 0.0, 1.335), "upper_arm": (0.175, 0.003, 1.335), "forearm": (0.270, 0.012, 1.100),
    "hand": (0.371, -0.062, 0.886), "fingers": (0.408, -0.094, 0.803), "thumb": (0.372, -0.093, 0.862),
    "thigh": (0.097, 0.0, 0.886), "shin": (0.140, 0.012, 0.460), "foot": (0.170, 0.058, 0.088),
    "toe": (0.203, -0.055, 0.022), "toe_end": (0.222, -0.135, 0.012),
}
# Each finger from the knuckle to the tip.
FINGERS = {
    "index": ((0.405, -0.124, 0.815), (0.4174, -0.1473, 0.7815), (0.4203, -0.1614, 0.758), (0.4155, -0.1643, 0.7413)),
    "middle": ((0.409, -0.101, 0.803), (0.4297, -0.1255, 0.7642), (0.4313, -0.1356, 0.7377), (0.4287, -0.1428, 0.7178)),
    "ring": ((0.4115, -0.086, 0.799), (0.4302, -0.0987, 0.7579), (0.4274, -0.1069, 0.7312), (0.429, -0.112, 0.7125)),
    "pinky": ((0.407, -0.0665, 0.797), (0.421, -0.0632, 0.7587), (0.4236, -0.0628, 0.7383), (0.4294, -0.0638, 0.7241)),
    "thumb": ((0.372, -0.093, 0.862), (0.3696, -0.1311, 0.8368), (0.3696, -0.1591, 0.8193), (0.3704, -0.1689, 0.8031)),
}
# How much thicker each part gets than the sculpt (which is 1.128 times shorter than the rig):
# (left-right, front-back) for the trunk, all round for the limbs.
GIRTH = {
    "male": dict(hips=(1.13, 1.12), spine=(1.15, 1.13), chest=(1.23, 1.2), neck=(1.26, 1.36), clavicle=1.24, upper_arm=1.33,
                 forearm=1.27, hand=1.12, thigh=1.17, shin=1.17, foot=1.12),
    "female": dict(hips=(1.19, 1.15), spine=(1.13, 1.12), chest=(1.17, 1.15), neck=(1.16, 1.18), clavicle=1.16,
                   upper_arm=1.24, forearm=1.18, hand=1.07, thigh=1.18, shin=1.17, foot=1.06),
}


@cache
def load():
    """The sculpts on the cage: `co[sex]` (N, 3), `faces` (Q, 4), `uv` (Q, 4, 2) and `mirror` (N,), the
    vertex on the other side; `hidden` (N,) marks the insides of the mouth and nose. The first `coarse`
    vertices are the original mesh's own (its faces are `coarse_faces`, lists of corners). `fine` numbers
    each cage vertex in the full sculpt."""
    d = np.load(SOURCE)
    grid, uv = d["grid"].astype(np.int64), d["uv"].astype(np.float64)
    start, size = d["face_start"].astype(np.int64), d["face_size"].astype(np.int64)
    h = grid.shape[1] - 1
    corner = np.stack([grid[:, 0, 0], grid[:, h, 0], grid[:, h, h], grid[:, 0, h]], 1)
    fine, faces = np.unique(corner, return_inverse=True)
    faces = faces.reshape(-1, 4)
    # Catmull-Clark numbering keeps the original vertices first
    coarse = int(grid[:, 0, 0].max()) + 1
    assert (fine[:coarse] == np.arange(coarse)).all()
    face_of = np.repeat(np.arange(len(size)), size)
    nxt = np.arange(len(uv)) + 1
    nxt[start + size - 1] = start
    prev = np.argsort(nxt)
    middle = (np.add.reduceat(uv, start) / size[:, None])[face_of]
    back = np.empty(len(d["male"]), np.int64)
    back[fine] = np.arange(len(fine))
    # a vertex is hidden if all its faces are
    seen = np.zeros(len(fine), bool)
    seen[faces[~d["hidden"][face_of]]] = True
    return SimpleNamespace(
        co={s: d[s][fine].astype(np.float64) for s in ("male", "female")}, faces=faces, coarse=coarse, fine=fine,
        uv=np.stack([uv, (uv + uv[nxt]) / 2, middle, (uv + uv[prev]) / 2], 1), mirror=back[d["mirror"][fine]],
        hidden=~seen, coarse_faces=[faces[s:s + k, 0] for s, k in zip(start, size)],
        eye={s: d[f"eye_{s}"].astype(np.float64) for s in ("male", "female")})


def refine(values):
    """A field on the original mesh's vertices, carried to the whole cage by averaging along edges
    and faces."""
    m = load()
    out = np.zeros((len(m.fine), *values.shape[1:]), values.dtype)
    count = np.zeros(len(m.fine))
    out[:m.coarse] = values[:m.coarse]
    f = m.faces
    ends = np.concatenate([f[:, [0, 1]], f[:, [0, 3]], f[:, [0, 2]]])       # corner to edge middles and face middle
    ends = np.unique(ends, axis=0)
    np.add.at(out, ends[:, 1], values[ends[:, 0]])
    np.add.at(count, ends[:, 1], 1)
    out[m.coarse:] /= count[m.coarse:].reshape(-1, *[1] * (values.ndim - 1))
    return out


@cache
def edges():
    """Every edge of the cage, once."""
    f = load().faces
    e = np.sort(np.concatenate([f[:, [0, 1]], f[:, [1, 2]], f[:, [2, 3]], f[:, [3, 0]]]), 1)
    return np.unique(e, axis=0)


@cache
def _around():
    """The faces on each edge, by its two vertices in order."""
    out = {}
    for i, f in enumerate(load().faces.tolist()):
        for a, b in zip(f, f[1:] + f[:1]):
            out.setdefault((min(a, b), max(a, b)), []).append(i)
    return out


@cache
def _neighbours():
    out = [[] for _ in load().fine]
    for a, b in edges().tolist():
        out[a].append(b)
        out[b].append(a)
    return out


def edge_loop(a, b):
    """The vertices of the edge loop that runs from a to b and straight on, until it closes or ends."""
    faces, near = _around(), _neighbours()
    key = lambda i, j: (min(i, j), max(i, j))                               # noqa: E731
    out = [a, b]
    while len(near[out[-1]]) == 4:
        u, v = out[-2:]
        beside = set(faces[key(u, v)])
        ahead = [w for w in near[v] if w != u and not beside & set(faces[key(v, w)])]
        if len(ahead) != 1 or ahead[0] == a:
            break
        out.append(ahead[0])
    return out


def smooth(values, passes, strength=0.5):
    """Values diffused along the cage's edges; `strength` may vary from vertex to vertex."""
    a, b = edges().T
    n = len(values)
    degree = np.bincount(np.concatenate([a, b]), minlength=n).reshape(-1, *[1] * (values.ndim - 1))
    k = np.broadcast_to(np.asarray(strength, np.float64), (n,)).reshape(degree.shape)
    out = values.astype(np.float64)
    flat = out.reshape(n, -1)
    for _ in range(passes):
        total = np.stack([np.bincount(a, flat[b, c], n) + np.bincount(b, flat[a, c], n) for c in range(flat.shape[1])], 1)
        flat = flat + (k * (total.reshape(out.shape) / degree - flat.reshape(out.shape))).reshape(n, -1)
    return flat.reshape(out.shape)


def spread(known, values, passes=400):
    """Values given at some vertices, carried evenly over the skin to all the others."""
    known = np.asarray(known)
    out = np.where(known.reshape(-1, *[1] * (values.ndim - 1)), values, 0.0)
    a, b = edges().T
    degree = np.bincount(np.concatenate([a, b]), minlength=len(known))
    # only the vertices between the known ones need work
    free = np.nonzero(~known)[0]
    row = np.full(len(known), -1)
    row[free] = np.arange(len(free))
    ends = np.concatenate([np.stack([a, b], 1), np.stack([b, a], 1)])
    ends = ends[row[ends[:, 0]] >= 0]
    to, frm = row[ends[:, 0]], ends[:, 1]
    flat, before = out.reshape(len(out), -1), None
    for i in range(passes):
        mean = np.stack([np.bincount(to, flat[frm, c], len(free)) for c in range(flat.shape[1])], 1) / degree[free, None]
        # over-relaxed, so that it settles in a few hundred passes
        step = 0.0 if before is None else 0.93 * (flat[free] - before)
        before = flat[free].copy()
        flat[free] = mean + step * (i < passes - 60)
    return flat.reshape(out.shape)


def normals(co, faces=None):
    f = load().faces if faces is None else faces
    n = np.cross(co[f[:, 2]] - co[f[:, 0]], co[f[:, 3]] - co[f[:, 1]])
    out = np.stack([sum(np.bincount(f[:, k], n[:, c], len(co)) for k in range(4)) for c in range(3)], 1)
    return out / np.maximum(np.linalg.norm(out, axis=1, keepdims=True), 1e-12)


# ------------------------------------------------------------------ joints and weights

def _flip(p):
    return np.asarray(p, np.float64) * (-1, 1, 1)


@cache
def joints(sex):
    """Every joint of the sculpt by name, with .L and .R, plus each finger's as <finger>_0 to _3."""
    m = load()
    left = dict(JOINTS)
    for finger, line in FINGERS.items():
        left.update({f"{finger}_{i}": p for i, p in enumerate(line)})
    eye = m.eye[sex][0, :3]
    out = {}
    for name, p in left.items():
        p = np.array(p, np.float64)
        if sex == "female":
            near = np.exp(-0.5 * ((m.co["male"] - p) ** 2).sum(1) / 0.03 ** 2)
            p = p + near @ (m.co["female"] - m.co["male"]) / near.sum()
        if name in ("hips", "spine", "chest", "neck"):
            out[name] = p * (0, 1, 1)
        else:
            out[f"{name}.L"], out[f"{name}.R"] = p, _flip(p)
    # the rig's head joint, seen from the eyes
    out["head"] = np.array([0, *(eye + (np.array(rig.head("head")) - EYE) / HEAD_SCALE)[1:]])
    out["crown"] = np.array([0, *(eye + (np.array(rig.tail("head")) - EYE) / HEAD_SCALE)[1:]])
    return out


# The next joint along from each bone's own, in the sculpt.
_CHILD = {"hips": "spine", "spine": "chest", "chest": "neck", "neck": "head", "head": "crown", "clavicle": "upper_arm",
          "upper_arm": "forearm", "forearm": "hand", "hand": "fingers", "thigh": "shin", "shin": "foot", "foot": "toe",
          "toe": "toe_end"}


def _bones(sex):
    """The sculpt's bones as {name: (head, tail)}, with a chain for each finger."""
    j = joints(sex)
    out = {}
    for bone, child in _CHILD.items():
        for side in (("",) if bone in j else (".L", ".R")):
            out[bone + side] = (j[bone + side], j[child + side] if child + side in j else j[child])
    for finger in FINGERS:
        for side in (".L", ".R"):
            for i in range(3):
                out[f"{finger}_{i + 1}{side}"] = (j[f"{finger}_{i}{side}"], j[f"{finger}_{i + 1}{side}"])
    return out


def heat(co, faces, bones):
    """Blender's automatic bone weights, as (names, (N, B) weights)."""
    me = bpy.data.meshes.new("heat")
    me.from_pydata(co.tolist(), [], [list(map(int, f)) for f in faces])
    ob = bpy.data.objects.new("heat", me)
    arm = bpy.data.armatures.new("heat")
    ab = bpy.data.objects.new("heat_rig", arm)
    for o in (ob, ab):
        bpy.context.scene.collection.objects.link(o)
    bpy.ops.object.select_all(action="DESELECT")
    bpy.context.view_layer.objects.active = ab
    bpy.ops.object.mode_set(mode="EDIT")
    for name, (h, t) in bones.items():
        b = arm.edit_bones.new(name)
        b.head, b.tail = h, t
    bpy.ops.object.mode_set(mode="OBJECT")
    ob.select_set(True)
    ab.select_set(True)
    bpy.ops.object.parent_set(type="ARMATURE_AUTO")
    names = list(bones)
    index = {g.index: names.index(g.name) for g in ob.vertex_groups}
    w = np.zeros((len(co), len(names)))
    for v in me.vertices:
        for g in v.groups:
            w[v.index, index[g.group]] = g.weight
    bpy.data.objects.remove(ob)
    bpy.data.objects.remove(ab)
    bpy.data.meshes.remove(me)
    bpy.data.armatures.remove(arm)
    total = w.sum(1, keepdims=True)
    assert (total > 0).all(), f"{int((total == 0).sum())} vertices got no bone"
    return names, w / total


@cache
def pose_weights():
    """Weights of the sculpt's own bones, on the cage: ({bone: column}, (N, B))."""
    m = load()
    names, w = heat(m.co["male"][:m.coarse], m.coarse_faces, _bones("male"))
    w = refine(w)
    # even out the two sides
    column = {n: i for i, n in enumerate(names)}
    swap = [column[n[:-1] + ("R" if n[-1] == "L" else "L")] if n[-2:-1] == "." else i for i, n in enumerate(names)]
    w = (w + w[m.mirror][:, swap]) / 2
    return column, w


# ------------------------------------------------------------------ fitting

def _unit(v):
    return v / np.linalg.norm(v)


def _turn(a, b):
    """The smallest rotation from direction a to direction b."""
    a, b = _unit(a), _unit(b)
    v, c = np.cross(a, b), a @ b
    k = np.array([[0, -v[2], v[1]], [v[2], 0, -v[0]], [-v[1], v[0], 0]])
    return np.eye(3) + k + k @ k / (1 + c)


def _frame(along, side):
    """Axes from a direction and roughly sideways."""
    x = _unit(along)
    z = _unit(np.cross(x, side))
    return np.stack([x, np.cross(z, x), z], 1)


def _maps(sex):
    """An affine map (matrix, offset) for every bone of the sculpt, onto the rig."""
    src, girth, j = _bones(sex), GIRTH[sex], joints(sex)
    out = {}
    for name, (h, t) in src.items():
        base, _, side = name.partition(".")
        finger = base.split("_")[0] in FINGERS
        if finger or base == "hand":
            continue
        rh, rt = np.array(rig.head(name)), np.array(rig.tail(name))
        if base == "head":
            matrix = np.eye(3) * HEAD_SCALE
        else:
            a, g = _unit(t - h), girth["foot" if base == "toe" else base]
            stretch = np.linalg.norm(rt - rh) / np.linalg.norm(t - h)
            wide = np.diag((*g, 1.0)) if isinstance(g, tuple) else np.eye(3) * g
            # scale across the bone by its girth and along it by the rig's length
            across = np.eye(3) - np.outer(a, a)
            matrix = _turn(t - h, rt - rh) @ (across @ wide @ across + stretch * np.outer(a, a))
        out[name] = (matrix, rh - matrix @ h)
    for side in ("L", "R"):
        # the hand keeps its shape: turned as a whole, by the line of the knuckles, and scaled evenly
        h, t = src[f"hand.{side}"]
        rh, rt = np.array(rig.head(f"hand.{side}")), np.array(rig.tail(f"hand.{side}"))
        s = rig.side_sign(side)
        knuckles = j[f"pinky_0.{side}"] - j[f"index_0.{side}"]
        across = np.cross(rt - rh, (-s * 0.64, 0.0, -0.76)) * s
        matrix = _frame(rt - rh, across) @ _frame(t - h, knuckles).T * girth["hand"]
        out[f"hand.{side}"] = (matrix, rh - matrix @ h)
        for finger in FINGERS:
            for i in range(1, 4):
                out[f"{finger}_{i}.{side}"] = out[f"hand.{side}"]
    return out


@cache
def fitted(sex):
    """A sculpt's cage in the rig's rest pose, both sides even."""
    m = load()
    column, w = pose_weights()
    co, out = m.co[sex], np.zeros_like(m.co[sex])
    for name, (matrix, offset) in _maps(sex).items():
        k = w[:, column[name]]
        on = k > 0
        out[on] += k[on, None] * (co[on] @ matrix.T + offset)
    return (out + _flip(out[m.mirror])) / 2
