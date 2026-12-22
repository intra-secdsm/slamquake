"""Clay renders of the generated wrestlers, for judging their shape without the game.

    blender -b --factory-startup -P blender/preview.py -- <out_dir> [views...] [--low]
        [--hair=mullet] [--facial=beard] [--gear=boots,kneepads] [--samples=24] [--w=900] [--ht=1100] [shape=value ...]

Views: front, back, side, three (three-quarter), face, profile, face3, hand, palm, hand_side, torso, torso_back, legs,
feet (default: all). shape=value sets a blend shape (BLEND_SHAPES in wrestle_gen/body.py): muscle=1, fem=1, blink=0.5.
--gear alone puts on every garment, and --low shows the lighter meshes that Low graphics use.
Renders with Cycles so it needs no display. The body stands in its rest pose, in trunks and a top.
"""
import sys
import time
from pathlib import Path

import bpy
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))

from wrestle_gen import body, gear, hair, rig  # noqa: E402
from wrestle_gen.util import reset_scene  # noqa: E402

# view: (camera position, look-at target, orthographic height in metres)
VIEWS = {
    "front": ((0, -6, 1.0), (0, 0, 1.0), 2.1),
    "back": ((0, 6, 1.0), (0, 0, 1.0), 2.1),
    "side": ((6, 0, 1.0), (0, 0, 1.0), 2.1),
    "three": ((3.2, -5, 1.6), (0, 0, 1.0), 2.1),
    "face": ((0, -3, 1.78), (0, 0, 1.775), 0.36),
    "profile": ((3, -0.02, 1.78), (0, -0.02, 1.775), 0.36),
    "face3": ((1.6, -2.6, 1.82), (0, -0.03, 1.775), 0.36),
    "hand": ((2.0, -0.01, 2.61), (0.72, -0.01, 1.09), 0.3),
    "palm": ((-0.56, -0.01, -0.43), (0.72, -0.01, 1.09), 0.3),
    "hand_side": ((0.9, -2.0, 1.3), (0.72, -0.01, 1.09), 0.3),
    "torso": ((0.9, -4, 1.45), (0, 0, 1.28), 0.95),
    "torso_back": ((-0.9, 4, 1.45), (0, 0, 1.28), 0.95),
    "legs": ((1.0, -4, 0.7), (0, 0, 0.52), 1.15),
    "feet": ((1.2, -1.6, 0.9), (0.14, -0.04, 0.1), 0.45),
}
CLAY = {"skin": ((0.62, 0.5, 0.42), 0.55), "clothes": ((0.10, 0.12, 0.20), 0.6), "eyes": ((0.9, 0.9, 0.9), 0.2),
        "gear": ((0.30, 0.10, 0.12), 0.45), "hair": ((0.12, 0.09, 0.07), 0.5)}


def _look_at(ob, target):
    d = Vector(target) - ob.location
    ob.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()


def _clay(name):
    color, rough = CLAY[name]
    mat = bpy.data.materials.new(f"clay_{name}")
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = (*color, 1)
    bsdf.inputs["Roughness"].default_value = rough
    return mat


def _dressed(center):
    """The game paints clothes on the skin; here a plain pair of trunks and a top stand in for them."""
    x, _, z = center
    return abs(x) < 0.30 and (0.80 < z < 1.08 or (abs(x) < 0.20 and 1.20 < z < 1.46))


def main(argv):
    out = Path(argv[0])
    flags = {a.split("=")[0]: a.split("=", 1)[1] if "=" in a else "" for a in argv[1:] if a.startswith("--")}
    shapes = {a.split("=")[0]: float(a.split("=")[1]) for a in argv[1:] if "=" in a and not a.startswith("--")}
    views = [a for a in argv[1:] if "=" not in a and not a.startswith("--")] or list(VIEWS)
    unknown = [n for n in shapes if n not in body.BLEND_SHAPES] + [v for v in views if v not in VIEWS]
    if unknown:
        sys.exit(f"[preview] unknown: {', '.join(unknown)}\nshapes: {', '.join(body.BLEND_SHAPES)}\nviews: {', '.join(VIEWS)}")
    low = "--low" in flags

    reset_scene()
    start = time.time()
    mats = {name: _clay(name) for name in CLAY}
    armature = rig.build_armature()
    skin = body.build_body(armature, low)
    parts = [(skin, "skin"), (body.build_eyes(armature), "eyes"), (body.build_lashes(armature, low), "hair")]
    if "--gear" in flags:
        worn = flags["--gear"].split(",") if flags["--gear"] else None
        for ob in gear.build(armature, low):
            if worn is None or ob.name in worn:
                parts.append((ob, "gear"))
            else:
                bpy.data.objects.remove(ob)
    grown = [name for name in (flags.get("--hair"), flags.get("--facial") and f"facial_{flags['--facial']}") if name]
    if grown:
        parts += [(ob, "hair") for ob in hair.build(grown)]
    for ob, kind in parts:
        ob.data.materials.clear()
        ob.data.materials.append(mats[kind])
        ob.data.polygons.foreach_set("material_index", [0] * len(ob.data.polygons))
        for name, value in shapes.items():
            if ob.data.shape_keys and name in ob.data.shape_keys.key_blocks:
                ob.data.shape_keys.key_blocks[name].slider_min = -1.0       # the face shapes run both ways
                ob.data.shape_keys.key_blocks[name].value = value
    skin.data.materials.append(mats["clothes"])
    for p in skin.data.polygons:
        p.material_index = int(_dressed(p.center))
    faces = sum(len(ob.data.polygons) for ob, _ in parts)
    print(f"[preview] built {len(parts)} meshes in {time.time() - start:.1f}s: {faces} faces")

    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.samples = int(flags.get("--samples", 24))
    scene.cycles.use_denoising = True
    scene.render.resolution_x = int(flags.get("--w", 900))
    scene.render.resolution_y = int(flags.get("--ht", 1100))
    scene.view_settings.view_transform = "Standard"
    world = bpy.data.worlds.new("w")
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs[0].default_value = (0.09, 0.1, 0.12, 1)
    world.node_tree.nodes["Background"].inputs[1].default_value = 0.35
    scene.world = world
    for name, loc, energy, size in (("key", (-2, -5, 4.0), 420, 2.5), ("fill", (4.5, -3, 1.5), 70, 5.0),
                                    ("rim", (2, 5, 4), 300, 3.0), ("under", (-3, 4, 0.3), 50, 4.0)):
        light = bpy.data.lights.new(name, "AREA")
        light.energy, light.size = energy, size
        lo = bpy.data.objects.new(name, light)
        lo.location = loc
        scene.collection.objects.link(lo)
        _look_at(lo, (0, 0, 1.2))

    cam = bpy.data.cameras.new("cam")
    cam.type = "ORTHO"
    co = bpy.data.objects.new("cam", cam)
    scene.collection.objects.link(co)
    scene.camera = co
    out.mkdir(parents=True, exist_ok=True)
    for v in views:
        loc, target, height = VIEWS[v]
        co.location = loc
        _look_at(co, target)
        cam.ortho_scale = height * max(1.0, scene.render.resolution_x / scene.render.resolution_y)
        scene.render.filepath = str(out / f"{v}.png")
        bpy.ops.render.render(write_still=True)
    print(f"[preview] wrote {len(views)} views to {out}")


main(sys.argv[sys.argv.index("--") + 1:])
