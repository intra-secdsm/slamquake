"""Extract the CC0 human sculpts that the wrestlers are built from into human_base.npz.

Only needed to refresh the source data: human_base.npz is committed (Git LFS), and
tools/build_assets.sh reads that. See README.md here for where the .blend comes from.

    blender -b --factory-startup --disable-autoexec -P blender/sources/extract_human.py -- \\
        human_base_meshes_bundle.blend

The bundle's realistic male and female bodies are the same mesh with its faces and vertices
numbered differently. This walks both face graphs together, so that one numbering serves both
and the difference between them is a clean morph.

A Catmull-Clark mesh subdivided n times is a grid of (2^(n-1) + 1)^2 points in each corner of each
original face. human_base.npz stores (C corners, V vertices at level 3):
  face_start, face_size   the original faces, as runs of corners
  hidden    (F,)          faces inside the mouth and nostrils
  uv        (C, 2)        texture coordinates in one 0..1 atlas (see _atlas): the two halves of the
                          body share it, and the head gets twice the resolution
  grid      (C, 5, 5)     vertex numbers: [0, 0] is the corner, [i, 0] runs along the edge to the
                          next corner as far as its middle, [0, j] along the edge to the previous
                          one, and [4, 4] is the middle of the face
  mirror    (V,)          the vertex on the other side of the body
  male, female  (V, 3)    metres, feet on the floor, facing -Y
  eye_male, eye_female    (left centre, right centre, radius) of the eyeballs, in rows
"""
import sys
from collections import deque
from pathlib import Path

import bpy
import numpy as np

OUT = Path(__file__).resolve().parent / "human_base.npz"
LEVEL = 3
HALF = 2 ** (LEVEL - 1)         # quads along a corner's grid


def _loops(me):
    lv = np.empty(len(me.loops), np.int64)
    me.loops.foreach_get("vertex_index", lv)
    size = np.array([len(p.vertices) for p in me.polygons], np.int64)
    start = np.array([p.loop_start for p in me.polygons], np.int64)
    return lv, start, size


def _grids(lv, start, size, quads):
    """The (C, HALF + 1, HALF + 1) vertex numbers of a subdivided mesh, a grid for each corner.

    Each original face's quads are walked from its corners by the edges they share, so nothing
    depends on the order Blender lists them in."""
    out = np.empty((len(lv), HALF + 1, HALF + 1), np.int64)
    at = 0
    for s, k in zip(start, size):
        block = quads[at:at + k * HALF * HALF].tolist()
        at += len(block)
        edge = {(q[i], q[(i + 1) % 4]): (q, i) for q in block for i in range(4)}
        first = {q[i]: (q, i) for q in block for i in range(4)}

        def turned(q, i):
            return q[i:] + q[:i]

        for c in range(k):
            row = turned(*first[int(lv[s + c])])        # corners at [i, j], [i+1, j], [i+1, j+1], [i, j+1]
            for j in range(HALF):
                cell = row
                for i in range(HALF):
                    out[s + c, i, j], out[s + c, i + 1, j], out[s + c, i + 1, j + 1], out[s + c, i, j + 1] = cell
                    if i + 1 < HALF:
                        q, n = edge[(cell[2], cell[1])]
                        cell = turned(q, (n + 1) % 4)
                if j + 1 < HALF:
                    row = turned(*edge[(row[3], row[2])])
    assert at == len(quads)
    assert len(np.unique(out)) == quads.max() + 1, "the corner grids miss some vertices"
    return out


def _match(a, b, seed, mirrored=False):
    """Corner of mesh `b` for every corner of mesh `a` (each as (lv, start, size)), walking across
    shared edges from a pair of corners known to match; None if the meshes disagree. `mirrored`
    pairs faces that run the other way round, as on the two sides of a body."""
    def tables(mesh):
        lv, start, size = mesh
        nxt = np.arange(len(lv)) + 1
        nxt[start + size - 1] = start
        edge = {(int(lv[c]), int(lv[nxt[c]])): c for c in range(len(lv))}
        return lv, nxt, edge

    la, na, ea = tables(a)
    lb, nb, eb = tables(b)
    step = np.argsort(nb) if mirrored else nb
    to = np.full(len(la), -1, np.int64)
    queue = deque([seed])
    while queue:
        ca, cb = queue.popleft()
        if to[ca] >= 0:
            if to[ca] != cb:
                return None
            continue
        x, y = ca, cb
        while True:                                     # the whole face
            to[x] = y
            here, there = int(lb[y]), int(lb[step[y]])
            ta = ea.get((int(la[na[x]]), int(la[x])))
            tb = eb.get((here, there) if mirrored else (there, here))
            if (ta is None) != (tb is None):
                return None
            if ta is not None and to[ta] < 0:
                queue.append((ta, nb[tb] if mirrored else tb))
            x, y = na[x], step[y]
            if x == ca:
                break
        if y != cb:
            return None                                 # faces of different sizes
    return to


def _mirror(co, mesh):
    """The corner on the other side of the body for every corner."""
    lv = mesh[0]
    flipped = co[lv] * (-1, 1, 1)
    for c in range(0, len(lv), 97):
        for seed in np.nonzero(((co[lv] - flipped[c]) ** 2).sum(1) < 1e-6)[0]:
            found = _match(mesh, mesh, (c, int(seed)), mirrored=True)
            if found is not None and (found >= 0).all() and (found[found] == np.arange(len(lv))).all():
                return found
    raise AssertionError("the two sides of the body don't share a topology")


# Texture resolution of the parts, relative to the body, by the UDIM tile they come in.
TILE_SCALE = {(0, 0): 2.0, (1, 0): 0.7, (2, 0): 1.35}       # head, insides of the mouth and nose, hand
HIDDEN = ((1, 0), (1, 2))
ATLAS_MARGIN = 0.005


def _tiles(uv, mesh):
    """The UDIM tile each face is textured in: (part along, side of the body and front or back)."""
    _, start, size = mesh
    return np.floor(np.add.reduceat(uv, start) / size[:, None]).astype(int)


def _atlas(uv, mesh, other):
    """One 0..1 texture layout. The right half of the body is packed; the left half reuses it."""
    lv, start, size = mesh
    tile = _tiles(uv, mesh)
    right = np.nonzero((tile[:, 1] < 2))[0]
    corners = np.concatenate([np.arange(start[f], start[f] + size[f]) for f in right])
    scale = np.array([TILE_SCALE.get(tuple(t), 1.0) for t in tile[right]])
    local = (uv[corners] - np.repeat(tile[right], size[right], 0)) * np.repeat(scale, size[right])[:, None]

    me = bpy.data.meshes.new("atlas")
    verts, index = np.unique(lv[corners], return_inverse=True)
    ends = np.cumsum(size[right])
    me.from_pydata([(float(v), 0.0, 0.0) for v in verts], [],
                   [index[e - k:e].tolist() for e, k in zip(ends, size[right])])
    layer = me.uv_layers.new(name="UVMap")
    layer.data.foreach_set("uv", local.astype(np.float32).ravel())
    ob = bpy.data.objects.new("atlas", me)
    bpy.context.scene.collection.objects.link(ob)
    bpy.context.view_layer.objects.active = ob
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.select_all(action="SELECT")
    bpy.ops.uv.pack_islands(rotate=True, scale=True, merge_overlap=False, margin_method="FRACTION",
                            margin=ATLAS_MARGIN, shape_method="CONCAVE")
    bpy.ops.object.mode_set(mode="OBJECT")
    packed = np.empty(len(corners) * 2, np.float32)
    me.uv_layers[0].data.foreach_get("uv", packed)
    out = np.full_like(uv, np.nan)
    out[corners] = packed.reshape(-1, 2)
    left = np.isnan(out[:, 0])
    out[left] = out[other[left]]
    assert np.isfinite(out).all() and out.min() >= 0 and out.max() <= 1
    x, y = out[corners].T
    area = 0.0
    for e, k in zip(ends, size[right]):
        a, b = x[e - k:e], y[e - k:e]
        area += abs(a @ np.roll(b, -1) - b @ np.roll(a, -1)) / 2
    print(f"atlas: {area:.0%} of the texture is used")
    return out


def _read(sex, objects):
    ob = objects[f"GEO-body_{sex}_realistic"]
    bpy.context.scene.collection.objects.link(ob)
    mod = next(m for m in ob.modifiers if m.type == "MULTIRES")
    mod.levels = mod.render_levels = LEVEL
    me = ob.data
    mesh = _loops(me)
    uv = np.empty(len(me.loops) * 2, np.float32)
    me.uv_layers[0].data.foreach_get("uv", uv)
    ev = ob.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh()
    co = np.empty(len(ev.vertices) * 3, np.float32)
    ev.vertices.foreach_get("co", co)
    quads = np.empty(len(ev.loops), np.int32)
    ev.loops.foreach_get("vertex_index", quads)
    eyes = []
    for side in "LR":
        eye = objects[f"GEO-body_{sex}_realistic.eye.{side}"]
        bpy.context.scene.collection.objects.link(eye)
        bpy.context.view_layer.update()
        p = np.array([(eye.matrix_world @ v.co)[:] for v in eye.data.vertices]) - np.array(ob.matrix_world.translation)
        eyes.append((*((p.min(0) + p.max(0)) / 2), float(np.ptp(p[:, 0]) / 2)))
    return dict(mesh=mesh, uv=uv.reshape(-1, 2), co=co.reshape(-1, 3), eyes=np.array(eyes, np.float32),
                grid=_grids(*mesh, quads.reshape(-1, 4).astype(np.int64)))


def main(blend):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    with bpy.data.libraries.load(blend, link=False) as (src, dst):
        dst.objects = [n for n in src.objects if n.startswith(("GEO-body_male_realistic", "GEO-body_female_realistic"))]
    objects = {o.name: o for o in dst.objects}
    male, female = _read("male", objects), _read("female", objects)

    # corners at the same place in the (nearly shared) texture layout seed the walk
    near = {}
    for c, k in enumerate(map(tuple, np.round(female["uv"] * 2048).astype(int))):
        near.setdefault(k, []).append(c)
    to = np.full(len(male["uv"]), -1, np.int64)
    for c in range(len(to)):
        if to[c] >= 0:
            continue
        for seed in near.get(tuple(np.round(male["uv"][c] * 2048).astype(int)), []):
            found = _match(male["mesh"], female["mesh"], (c, seed))
            if found is not None:
                to = np.where(found >= 0, found, to)
                break
    assert (to >= 0).all() and len(set(to.tolist())) == len(to), "the two bodies don't share a topology"

    co = np.empty_like(male["co"])
    co[male["grid"]] = female["co"][female["grid"][to]]
    assert np.allclose(co[male["grid"]], female["co"][female["grid"][to]]), "grids disagree where they meet"
    lv, start, size = male["mesh"]
    other = _mirror(male["co"], male["mesh"])
    mirror = np.empty(len(co), np.int64)
    mirror[male["grid"]] = male["grid"][other].transpose(0, 2, 1)
    assert (mirror[mirror] == np.arange(len(co))).all()
    for name, p in (("male", male["co"]), ("female", co)):
        off = np.linalg.norm(p[mirror] * (-1, 1, 1) - p, axis=1)
        print(f"{name}: left and right differ by {off.mean() * 1e3:.2f} mm on average, {off.max() * 1e3:.1f} mm at most")
    tile = _tiles(male["uv"], male["mesh"])
    hidden = np.any([(tile == t).all(1) for t in HIDDEN], 0)
    np.savez_compressed(OUT, hidden=hidden, face_start=start.astype(np.int32), face_size=size.astype(np.int8),
                        uv=_atlas(male["uv"], male["mesh"], other), grid=male["grid"].astype(np.int32),
                        mirror=mirror.astype(np.int32), male=male["co"], female=co,
                        eye_male=male["eyes"], eye_female=female["eyes"])
    print(f"wrote {OUT.name}: {len(size)} faces, {len(lv)} corners, {len(co)} vertices, "
          f"{OUT.stat().st_size / 1e6:.1f} MB; corners numbered alike in both: {(to == np.arange(len(to))).mean():.0%}")


main(sys.argv[sys.argv.index("--") + 1])
