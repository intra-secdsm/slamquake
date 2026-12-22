"""The wrestlers' body, and what sits in its face: eyes, teeth, tongue and lashes.

The body is human.py's mesh with physique.py's blend shapes, bound to the rig. Data per vertex for
the wrestler shader (every garment in gear.py carries the same):
  UV0   = (rest_x * 0.25 + 0.5, rest_z * 0.25)        rest-pose position (front plane)
  UV1   = (limb_t, rest_y * 0.25 + 0.5)               0..1 along arm/leg chain, depth
  UV2   = the skin atlas (see textures.py)
  UV3   = (part, 0)                                   which mesh this is: see PARTS
  Color = (arm, leg, head+neck, torso) region weights (linear float)
Godot reads UV2 and UV3 as CUSTOM0.
"""
from functools import cache

import bpy
import numpy as np

from . import human, physique, rig
from .human import EYE, EYE_RADIUS
from .physique import ramp

ARM_CHAIN = ["upper_arm", "forearm", "hand", "fingers"]
LEG_CHAIN = ["thigh", "shin", "foot", "toe"]
PARTS = {"body": 0, "boots": 1, "kneepads": 2, "elbowpads": 3, "wristbands": 4, "shirt": 5}
MAX_BONES = 4           # bones per vertex in the game

BLEND_SHAPES = [*physique.BUILDS, *physique.FACE, *physique.EXPRESSIONS]


# ------------------------------------------------------------------ meshes

def material(name, color=(0.8, 0.8, 0.8)):
    mat = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    mat.diffuse_color = (*color, 1.0)
    return mat


def make(name, co, faces, armature=None, weights=None, shapes=None, uvs=(), color=None, finish=None):
    """An object from arrays: `weights` {bone: (N,)}, `shapes` {name: (N, 3)}, `uvs` a list of (N, 2)
    or per-corner (L, 2) arrays, `color` (N, 4), and the name of its material."""
    me = bpy.data.meshes.new(name)
    me.from_pydata(np.asarray(co, np.float64).tolist(), [], [list(map(int, f)) for f in faces])
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    me.polygons.foreach_set("use_smooth", np.ones(len(me.polygons), bool))
    loops = np.empty(len(me.loops), np.int64)
    me.loops.foreach_get("vertex_index", loops)
    for i, uv in enumerate(uvs):
        uv = np.asarray(uv, np.float32)
        layer = me.uv_layers.new(name=["UVMap", "Body", "Skin", "Part"][i])
        layer.data.foreach_set("uv", (uv if len(uv) == len(loops) and len(uv) != len(co) else uv[loops]).ravel())
    if color is not None:
        col = me.color_attributes.new("Color", "FLOAT_COLOR", "POINT")
        col.data.foreach_set("color", np.asarray(color, np.float32).ravel())
        me.color_attributes.active_color = col
    if finish:
        me.materials.append(material(finish))
    if weights:
        for bone, w in weights.items():
            if not (w > 0).any():
                continue
            group = ob.vertex_groups.new(name=bone)
            for i in np.nonzero(w > 0)[0].tolist():
                group.add([i], float(w[i]), "REPLACE")
    if shapes:
        ob.shape_key_add(name="Basis", from_mix=False)
        for key, p in shapes.items():
            block = ob.shape_key_add(name=key, from_mix=False)
            block.data.foreach_set("co", np.asarray(p, np.float32).ravel())
            block.value = 0.0
    if armature:
        ob.parent = armature
        ob.modifiers.new("Armature", "ARMATURE").object = armature
    return ob


def rigid(count, bone="head"):
    """Weights of a mesh that moves with one bone."""
    return {bone: np.ones(count)}


# ------------------------------------------------------------------ skinning and paint coordinates

def limit(weights, count=MAX_BONES):
    """(N, B) weights cut down to each vertex's strongest few. They all lose what the strongest of the others
    had: that way a bone fades out before it is dropped, and the skin doesn't tear along a line."""
    others = np.partition(weights, -count - 1, axis=1)[:, -count - 1][:, None]
    out = np.maximum(weights - others, 0)
    return out / out.sum(1, keepdims=True)


@cache
def skin_weights():
    """The cage's weights for the rig's bones: {bone: (N,)}."""
    column, w = human.pose_weights()
    co = physique.base()
    names = list(rig.DEFORM_BONES)
    out = np.zeros((len(co), len(names)))
    for name, i in column.items():
        base, dot, side = name.partition(".")
        if base.endswith("_1"):         # the first finger bones move together
            base = "thumb" if base == "thumb_1" else "fingers"
        out[:, names.index(base + dot + side)] += w[:, i]
    # the face moves as one with the skull, down to the jaw line
    skull = ramp((co[:, 2] - 1.662 - 0.40 * (co[:, 1] + 0.09)) / 0.035)
    skull = np.where(np.abs(co[:, 0]) < 0.12, skull, 0)[:, None]
    out = out * (1 - skull) + np.eye(len(names))[names.index("head")] * skull
    out = limit(out)
    return {n: out[:, i] for i, n in enumerate(names)}


def _chain_t(co, weights, chain):
    """0..1 position along a limb, blended by skin weights."""
    lengths = [(rig.tail(n) - rig.head(n)).length for n in chain]
    acc, total, start = np.zeros(len(co)), np.zeros(len(co)), 0.0
    for n, ln in zip(chain, lengths):
        h, d = np.array(rig.head(n)), np.array(rig.tail(n) - rig.head(n)) / ln
        acc += weights[n] * (start + np.clip((co - h) @ d, 0, ln)) / sum(lengths)
        total += weights[n]
        start += ln
    return np.where(total > 1e-4, acc / np.maximum(total, 1e-4), 0.0)


def paint_coordinates(co, weights):
    """What the wrestler shader paints by: (UV0, UV1, Color) for vertices at rest positions `co`."""
    def total(*names):
        return sum((weights[n] for n in names if n in weights), np.zeros(len(co)))

    full = {n: weights.get(n, np.zeros(len(co))) for n in rig.DEFORM_BONES}
    joints = {s: [n for n in rig.FOLLOWERS if n.endswith(s)] for s in rig.SIDES}
    limb, arms, legs = np.zeros(len(co)), np.zeros(len(co)), np.zeros(len(co))
    for s in rig.SIDES:
        arm = [f"{b}.{s}" for b in ARM_CHAIN]
        # the far finger joints count as fingers
        full[f"fingers.{s}"] = full[f"fingers.{s}"] + total(*joints[s])
        leg = [f"{b}.{s}" for b in LEG_CHAIN]
        for chain in (arm, leg):
            share = np.clip(sum(full[n] for n in chain), 0, 1)
            limb = np.maximum(limb, _chain_t(co, full, chain) * share)
        arms += sum(full[n] for n in arm) + full[f"thumb.{s}"]
        legs += sum(full[n] for n in leg)
    region = np.stack([arms, legs, total("head", "neck"), total("hips", "spine", "chest", "clavicle.L", "clavicle.R")], 1)
    return (np.stack([co[:, 0] * 0.25 + 0.5, co[:, 2] * 0.25], 1), np.stack([limb, co[:, 1] * 0.25 + 0.5], 1), region)


# ------------------------------------------------------------------ builders

def build_body(armature, low=False):
    """The body. A `low` one keeps only the vertices of the original mesh, which come first on the cage: a quarter
    of the faces, with the same seams and the same shape at every vertex."""
    m, co, weights, shapes = human.load(), physique.base(), skin_weights(), physique.shapes()
    uv0, uv1, region = paint_coordinates(co, weights)
    faces, skin, n = m.faces, m.uv.reshape(-1, 2), len(co)
    if low:
        faces, skin, n = m.coarse_faces, m.uv[:, 0], m.coarse
    return make("body", co[:n], faces, armature, {b: w[:n] for b, w in weights.items()}, {k: p[:n] for k, p in shapes.items()},
                [uv0[:n], uv1[:n], skin, np.tile([PARTS["body"], 0], (n, 1))], region[:n], "body")


def _rings(rows, columns, closed=True, base=0):
    """Quads between consecutive rows of a grid of vertices."""
    out = []
    for r in range(rows - 1):
        for c in range(columns if closed else columns - 1):
            d = (c + 1) % columns
            out.append((base + r * columns + c, base + r * columns + d, base + (r + 1) * columns + d, base + (r + 1) * columns + c))
    return out


def build_eyes(armature):
    """Two eyeballs with a raised cornea. UV0 = position across the eye from its axis (+-1 at the rim,
    seen from the front; x outwards), UV1 = (angle from the axis / 90 degrees, 1 on the left eye)."""
    angles = np.radians([2.5, 6, 10, 15, 20, 24, 28, 31, 34, 38, 44, 52, 62, 74, 88, 104, 122, 142, 165])
    around = np.linspace(0, 2 * np.pi, 33)[:-1]
    a, t = np.meshgrid(angles, around, indexing="ij")
    ball = np.stack([np.sin(a) * np.cos(t), -np.cos(a), np.sin(a) * np.sin(t)], -1).reshape(-1, 3)
    edge = np.radians(31)
    bulge = np.where(a < edge, 0.0009 * (np.cos(np.pi / 2 * a / edge)) ** 1.0, 0).reshape(-1, 1)
    faces = _rings(len(angles), len(around))
    # closed in front and behind, or the game's coarser versions open a hole in the pupil
    count = len(ball)
    ball = np.concatenate([ball, [(0, -1, 0), (0, 1, 0)]])
    bulge = np.concatenate([bulge, [[0.0009], [0]]])
    a = np.concatenate([a.ravel(), [0, np.pi]])
    n = len(around)
    faces += [(count, (i + 1) % n, i) for i in range(n)] + [(count + 1, count - n + i, count - n + (i + 1) % n) for i in range(n)]
    co, uv0, uv1, quads = [], [], [], []
    for s in (1, -1):
        base = sum(map(len, co))
        co.append(EYE * (s, 1, 1) + ball * (EYE_RADIUS + bulge))
        uv0.append(np.stack([0.5 + 0.5 * s * ball[:, 0], 0.5 + 0.5 * ball[:, 2]], 1))
        uv1.append(np.stack([np.degrees(a.ravel()) / 90, np.full(len(ball), float(s > 0))], 1))
        quads += [tuple(base + i for i in f[::-1]) for f in faces]
    co = np.concatenate(co)
    return make("eyes", co, quads, armature, rigid(len(co)), None, [np.concatenate(uv0), np.concatenate(uv1)], None, "eyes")


# Crown widths and heights from the middle outwards, in millimetres.
UPPER_TEETH = ((8.6, 10.0), (6.8, 8.8), (7.8, 9.8), (7.0, 8.0), (6.8, 7.4), (9.8, 6.8), (9.4, 6.4))
LOWER_TEETH = ((5.5, 8.6), (6.0, 8.8), (7.0, 9.6), (7.1, 8.2), (7.2, 7.6), (10.6, 6.8), (10.0, 6.4))
TOOTH, GUM, TONGUE = 0.0, 0.5, 1.0


def _arch(z0, z1):
    """The curve just inside the lips and cheeks at these heights: distance from the middle -> (x, y)."""
    co = physique.base()
    p = co[physique.mouth() & (co[:, 2] > z0) & (co[:, 2] < z1) & (co[:, 1] < -0.030)]
    centre = -0.046
    angle, r = np.arctan2(np.abs(p[:, 0]), centre - p[:, 1]), np.hypot(p[:, 0], p[:, 1] - centre)
    grid = np.radians(np.arange(0, 106, 7.0))
    wall = np.array([r[np.abs(angle - g) < np.radians(8)].min() for g in grid])
    wall = np.interp(np.linspace(0, grid[-1], 400), grid, wall)
    t = np.linspace(0, grid[-1], 400)
    line = np.stack([wall * np.sin(t), centre - wall * np.cos(t)], 1)
    # ease the kinks out of it
    for _ in range(300):
        line[1:-1] = (line[:-2] + line[2:]) / 2
    s = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(line, axis=0), axis=1))])
    return lambda d: np.array([np.interp(d, s, line[:, 0]), np.interp(d, s, line[:, 1])])


def build_mouth(armature):
    """Teeth, gums and tongue. Colour R = kind (TOOTH, GUM, TONGUE), G = how far back it lies."""
    co, faces, color, lower = [], [], [], []

    def add(points, columns, kind, jaw, closed=True):
        base = sum(map(len, co))
        points = np.asarray(points, np.float64).reshape(-1, 3)
        co.append(points)
        faces.extend(_rings(len(points) // columns, columns, closed, base))
        color.append(np.stack([np.full(len(points), kind), ramp((points[:, 1] + 0.094) / 0.045), np.zeros(len(points)), np.ones(len(points))], 1))
        lower.append(np.full(len(points), float(jaw)))

    bite = physique.MOUTH[2] - 0.0006
    for jaw, teeth, inset, z0, z1 in ((0, UPPER_TEETH, 0.0014, 1.7325, 1.745), (1, LOWER_TEETH, 0.0036, 1.718, 1.7295)):
        arch = _arch(z0, z1)
        up = -1 if jaw else 1                       # from the biting edge towards the gum
        for side in (1, -1):
            d = 0.0
            for i, (w, h) in enumerate(teeth):
                w, h = w * 0.001, h * 0.001
                a, b = arch(d), arch(d + w)
                along = (b - a) / np.linalg.norm(b - a)
                out = np.array([along[1], -along[0]])
                out = out if out[1] < 0 or i > 4 else -out
                mid = (a + b) / 2 - out * (inset + 0.0030)
                thick = 0.0030 + 0.0012 * min(i, 5)
                edge = bite - (0.0012 if not jaw else -0.0002) * (1 if i < 3 else 0.4)
                rows = []
                # a rounded block, thinner at the biting edge in front
                for v in np.linspace(-np.pi / 2, np.pi / 2, 8):
                    for u in np.linspace(0, 2 * np.pi, 13)[:-1]:
                        sp = lambda q, e: np.sign(q) * np.abs(q) ** e         # noqa: E731
                        x = sp(np.cos(v), 0.35) * sp(np.cos(u), 0.55)
                        y = sp(np.cos(v), 0.35) * sp(np.sin(u), 0.75)
                        zz = sp(np.sin(v), 0.65)
                        taper = 1 - 0.16 * ramp((zz + 0.2) / 1.2)
                        blade = 1 - (0.45 if i < 3 else 0.12) * ramp((0.3 - zz) / 1.3)
                        p = mid + along * x * w * 0.492 * taper + out * y * thick * blade
                        rows.append((side * p[0], p[1], edge + up * (zz + 1) / 2 * (h + 0.003)))
                add(rows if side * up > 0 else rows[::1], 12, TOOTH, jaw)
                d += w
        # the gum: a rounded ridge that the teeth stand in
        ridge = []
        reach = sum(w for w, _ in teeth) * 0.001 + 0.003
        root = bite + up * 0.0125
        for d in np.linspace(-reach, reach, 41):
            p, q = arch(abs(d)), arch(abs(d) + 0.001)
            along = (q - p) / np.linalg.norm(q - p)
            out = np.array([along[1], -along[0]])
            mid = p - out * (inset + 0.0034)
            for u in np.linspace(0, 2 * np.pi, 11)[:-1]:
                q = mid + out * 0.0050 * np.cos(u)
                ridge.append((np.sign(d) * q[0] if d else 0.0, q[1], root + 0.0055 * np.sin(u)))
        add(ridge, 10, GUM, jaw)
    tongue = []
    for t in np.linspace(0, 1, 13):
        y = -0.024 - 0.0555 * np.sin(t * np.pi / 2)
        half = 0.0185 * np.sqrt(max(1 - max(t - 0.35, 0) ** 2 / 0.65 ** 2, 0)) + 0.0004
        top = 1.7185 - 0.004 * t ** 2
        for u in np.linspace(0, 2 * np.pi, 17)[:-1]:
            x, h = np.cos(u), np.sin(u)
            groove = 0.0016 * np.exp(-(x / 0.18) ** 2) * (h > 0) * (1 - t ** 2)
            tongue.append((half * x, y, top - 0.0062 + 0.0062 * h * np.sqrt(max(1 - t ** 4, 0.01)) - groove))
    add(tongue, 16, TONGUE, 1)

    co, jaw = np.concatenate(co), np.concatenate(lower)
    seam = np.concatenate(physique.lip_seam())
    seam = seam[np.abs(physique.base()[seam, 0]) < 0.015]
    move = (physique.shapes()["fem"] - physique.base())[seam].mean(0) * (0, 1, 1)
    shapes = {"fem": co * (0.90, 1, 1) + move, "shout": physique._swing(co, jaw, physique.JAW_DROP)}
    ob = make("mouth", co, faces, armature, rigid(len(co)), shapes, [np.stack([co[:, 0] * 8 + 0.5, co[:, 2] * 8], 1)], np.concatenate(color), "mouth")
    _outwards(ob)
    return ob


def _outwards(ob):
    """Every loose part's faces turned to face out."""
    import bmesh
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(ob.data)
    bm.free()


LASHES = (58, 34)       # above and below one eye
LASH_POINTS = 5


def _lash_line(co, upper, low=False):
    """The lashes along one pair of lids of a body at `co`, as tapered strips, and a dark line along their
    roots: (positions, faces, distance from the root 0..1). A `low` set is only the line, a bolder one on the edge
    of the `low` body's lid: single hairs turn into dots without antialiasing."""
    line = np.asarray(physique.lid_margin()[0 if upper else 1])
    if low:
        line = line[line < human.load().coarse]
    p = co[line] - EYE
    s = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))])
    s /= s[-1]
    rng = np.random.default_rng(3 if upper else 4)
    count = 0 if low else LASHES[0 if upper else 1]
    at = lambda t: np.stack([np.interp(t, s, p[:, k]) for k in range(3)], 1)         # noqa: E731
    lo, hi = (0.13, 0.985) if upper else (0.26, 0.97)
    t = lo + (hi - lo) * (np.arange(count) + rng.uniform(0.1, 0.9, count)) / count
    root = at(t)
    out = root / np.linalg.norm(root, axis=1, keepdims=True)
    # "up" slides over the eyeball, away from the opening
    up = np.stack([np.zeros(count), out[:, 2], -out[:, 1]], 1) * (1 if upper else -1)
    up /= np.linalg.norm(up, axis=1, keepdims=True)
    along = np.array((1.0, 0, 0)) - out * out[:, :1]
    along /= np.linalg.norm(along, axis=1, keepdims=True)
    sweep = along * ((t - 0.38) * 1.0 + rng.normal(0, 0.10, count))[:, None]
    length = (0.0066 if upper else 0.0032) * (0.45 + 0.55 * ramp((t - 0.1) / 0.45)) * (1 - 0.25 * ramp((t - 0.9) / 0.1)) * rng.uniform(0.75, 1.1, count)
    v = np.linspace(0, 1, LASH_POINTS)[None, :, None]
    lift = up[:, None] * (0.10 * v + 0.66 * v ** 2) + out[:, None] * (0.98 * v - 0.30 * v ** 2) + sweep[:, None] * v * 0.8
    middle = root[:, None] + out[:, None] * 0.0002 + lift * length[:, None, None]
    half = (0.00021 if upper else 0.00013) * (1 - 0.88 * v ** 1.4)
    hairs = np.stack([middle - along[:, None] * half, middle + along[:, None] * half], 2).reshape(-1, 3)
    i = np.arange(count * LASH_POINTS * 2).reshape(count, LASH_POINTS, 2)
    faces = np.stack([i[:, :-1, 0], i[:, :-1, 1], i[:, 1:, 1], i[:, 1:, 0]], -1).reshape(-1, 4)
    depth = np.repeat(np.tile(np.linspace(0, 1, LASH_POINTS), count), 2)
    # their roots run together in a line along the rim
    e = np.linspace(lo, hi, 26)
    edge = at(e)
    out = edge / np.linalg.norm(edge, axis=1, keepdims=True)
    up = np.stack([np.zeros(26), out[:, 2], -out[:, 1]], 1) * (1 if upper else -1)
    wide = (0.00052 if upper else 0.00024) * (2.2 if low else 1.0) * np.sin(np.pi * (0.06 + 0.92 * np.linspace(0, 1, 26))) ** 0.6
    strip = np.concatenate([edge + out * 0.00022 + up * (w * wide)[:, None] for w in ((-0.8, 0.4) if low else (-0.35, 1.0))])
    j = len(hairs) + np.arange(26)
    faces = np.concatenate([faces, np.stack([j[:-1], j[1:], j[1:] + 26, j[:-1] + 26], -1)])
    return np.concatenate([hairs, strip]) + EYE, faces, np.concatenate([depth, np.zeros(52)])


def build_lashes(armature, low=False):
    """Eyelashes, hair by hair, that follow the lids. UV0 = (0, root to tip), UV1.x = 1 on the upper lids."""
    lids = (True,) if low else (True, False)

    def both(co):
        parts = [_lash_line(co, upper, low)[0] for upper in lids]
        return np.concatenate([q * (s, 1, 1) for s in (1, -1) for q in parts])

    pieces = [_lash_line(physique.base(), upper, low) for upper in lids]
    faces, depth, kind, base = [], [], [], 0
    for s in (1, -1):
        for upper, (p, f, d) in zip((1.0, 0.0), pieces):
            faces.append((f if s > 0 else f[:, ::-1]) + base)
            depth.append(d)
            kind.append(np.full(len(p), upper))
            base += len(p)
    faces, depth, kind = np.concatenate(faces), np.concatenate(depth), np.concatenate(kind)
    co = both(physique.base())
    shapes = {k: both(p) for k, p in physique.shapes().items() if k in ("fem", "face_brow", "face_eyes", "blink", "frown", "grimace")}
    # a feminine face wears them longer: every strip grows from its root
    long = shapes["fem"]
    root = long.copy()
    start = 0
    for s in range(2):
        for p, f, d in pieces:
            hairs = (len(p) - 52) // (2 * LASH_POINTS)
            strips = long[start:start + hairs * 2 * LASH_POINTS].reshape(hairs, LASH_POINTS, 2, 3)
            root[start:start + hairs * 2 * LASH_POINTS] = np.broadcast_to(strips[:, :1].mean(2, keepdims=True), strips.shape).reshape(-1, 3)
            start += len(p)
    shapes["fem"] = root + (long - root) * np.where(kind > 0, 1.45, 1.1)[:, None]
    uv0, uv1 = np.stack([np.zeros(len(co)), depth], 1), np.stack([kind, np.zeros(len(co))], 1)
    return make("lashes", co, faces, armature, rigid(len(co)), shapes, [uv0, uv1], None, "lashes")
