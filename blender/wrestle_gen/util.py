import json
from pathlib import Path

import bpy

ROOT = Path(__file__).resolve().parents[2]
GENERATED = ROOT / "game/assets/generated"


def reset_scene(fps=30):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.render.fps = fps


def triangulate(ob):
    """Fixed-method triangulation; the exporter's own triangle order varies run to run."""
    import bmesh
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    bmesh.ops.triangulate(bm, faces=bm.faces, quad_method="FIXED", ngon_method="EAR_CLIP")
    bm.to_mesh(ob.data)
    bm.free()


def export_glb(path, objects, animations=False, morph_normals=True):
    for ob in objects:
        if ob.type == "MESH":
            triangulate(ob)
    bpy.ops.object.select_all(action="DESELECT")
    for ob in objects:
        ob.select_set(True)
    path.parent.mkdir(parents=True, exist_ok=True)
    tmp = path.with_suffix(".tmp.glb")
    bpy.ops.export_scene.gltf(
        filepath=str(tmp),
        export_format="GLB",
        use_selection=True,
        export_yup=True,
        export_apply=False,
        export_materials="EXPORT",
        export_image_format="NONE",
        export_vertex_color="ACTIVE",
        export_all_vertex_colors=False,
        export_skins=True,
        export_morph=True,
        export_morph_normal=morph_normals,
        export_try_sparse_sk=False,  # sparse index order is not deterministic
        export_animations=animations,
        export_animation_mode="ACTIONS",
        export_force_sampling=True,
        export_optimize_animation_size=False,
        export_optimize_animation_keep_anim_armature=False,     # no tracks for what never moves
        export_def_bones=False,
        export_leaf_bone=False,
    )
    if path.exists() and _unchanged(path, tmp):
        tmp.unlink()
        print(f"unchanged {path.relative_to(ROOT)}")
    else:
        tmp.replace(path)
        print(f"exported {path.relative_to(ROOT)}")


def _unchanged(old, new):
    """glb_equivalent, for an existing file that may not be a GLB at all (a Git LFS pointer in
    a checkout without LFS, a truncated file): such a file is simply replaced."""
    import struct
    try:
        return glb_equivalent(old, new)
    except (ValueError, KeyError, IndexError, struct.error) as err:
        print(f"replacing {old.relative_to(ROOT)}: it is not a readable GLB ({type(err).__name__})")
        return False


def _read_glb(path):
    import struct
    data = path.read_bytes()
    json_len = struct.unpack("<I", data[12:16])[0]
    return json.loads(data[20:20 + json_len]), data[20 + json_len + 8:]


_GLTF_DTYPES = {5120: "i1", 5121: "u1", 5122: "<i2", 5123: "<u2", 5125: "<u4", 5126: "<f4"}
_GLTF_WIDTHS = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}
# Blender's normals come out a little differently run to run on flat fans of triangles.
_NORMAL_TOLERANCE = 2e-3


def _accessor(gltf, binary, index):
    """An accessor's data as an (N, width) array."""
    import numpy as np
    acc = gltf["accessors"][index]
    view = gltf["bufferViews"][acc["bufferView"]]
    width = _GLTF_WIDTHS[acc["type"]]
    start = view.get("byteOffset", 0) + acc.get("byteOffset", 0)
    return np.frombuffer(binary, _GLTF_DTYPES[acc["componentType"]], acc["count"] * width, start).reshape(-1, width)


def _triangle_soup(gltf, binary, prim):
    """A primitive as per-corner data that doesn't depend on how its vertices and triangles are
    numbered: {attribute: (triangles, 3, width)}, each triangle turned (never flipped) to start
    at its smallest position and the triangles sorted by their positions."""
    import numpy as np
    index = _accessor(gltf, binary, prim["indices"]).reshape(-1, 3).astype(np.int64)
    names = {name: acc for name, acc in prim["attributes"].items()}
    for t, target in enumerate(prim.get("targets", [])):
        names.update({f"{name}#{t}": acc for name, acc in target.items()})
    pos = _accessor(gltf, binary, prim["attributes"]["POSITION"])[index]            # (T, 3, 3)
    # the rotation that puts the lexicographically smallest corner first
    first = np.zeros(len(index), np.int64)
    for k in (1, 2):
        a, b = pos[np.arange(len(index)), k], pos[np.arange(len(index)), first]
        less = np.zeros(len(index), bool)
        equal = np.ones(len(index), bool)
        for c in range(3):
            less |= equal & (a[:, c] < b[:, c])
            equal &= a[:, c] == b[:, c]
        first = np.where(less, k, first)
    index = np.take_along_axis(index, (first[:, None] + np.arange(3)[None]) % 3, 1)
    pos = _accessor(gltf, binary, prim["attributes"]["POSITION"])[index].reshape(len(index), 9)
    order = np.lexsort(pos.T[::-1])
    return {name: _accessor(gltf, binary, acc)[index[order]] for name, acc in sorted(names.items())}


def glb_equivalent(a, b):
    """True if two GLBs hold the same meshes, give or take how their vertices and triangles are
    numbered and a rounding error in their normals.

    Blender's exporter numbers the same vertices and triangles differently from run to run;
    treating that as unchanged keeps regenerated assets stable in Git LFS. A reversed winding,
    a moved vertex or a changed weight is a real change and is kept.
    """
    import numpy as np
    ja, ba = _read_glb(a)
    jb, bb = _read_glb(b)
    if ja != jb:
        return False
    meshed = set()      # buffer views compared as geometry
    for mesh in ja.get("meshes", []):
        for prim in mesh["primitives"]:
            if "indices" not in prim or prim.get("mode", 4) != 4:
                continue
            sa, sb = _triangle_soup(ja, ba, prim), _triangle_soup(jb, bb, prim)
            for name in sa:
                if name.split("#")[0] == "NORMAL":
                    if not np.allclose(sa[name], sb[name], rtol=0, atol=_NORMAL_TOLERANCE):
                        return False
                elif not np.array_equal(sa[name], sb[name]):
                    return False
            accessors = [prim["indices"], *prim["attributes"].values()]
            accessors += [acc for target in prim.get("targets", []) for acc in target.values()]
            meshed.update(ja["accessors"][i]["bufferView"] for i in accessors)
    for i, view in enumerate(ja["bufferViews"]):
        off, n = view.get("byteOffset", 0), view["byteLength"]
        if i not in meshed and ba[off:off + n] != bb[off:off + n]:
            return False
    return True


def write_json(path, data):
    path.parent.mkdir(parents=True, exist_ok=True)
    with open(path, "w") as f:
        json.dump(data, f, indent=2, sort_keys=True)
        f.write("\n")
    print(f"wrote {path.relative_to(ROOT)}")
