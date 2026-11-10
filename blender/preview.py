"""Clay renders of the generated wrestler body, for judging its shape without the game.

    blender -b --factory-startup -P blender/preview.py -- <out_dir> [views...] [--quick]
        [--h=0.004] [--tris=60000] [--hair=mullet] [--facial=beard] [key=value ...]

Views: front, back, side, three (three-quarter), face, profile, hand, torso, legs (default: all).
key=value pairs are body parameters (mass, muscle, gut, kneepads, fem, barefoot), e.g. muscle=1.
Renders with Cycles so it needs no display. The mesh is unposed (rest A-pose).
"""
import math
import sys
import time
from pathlib import Path

import bpy
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))

from wrestle_gen import body, rig  # noqa: E402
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


def _look_at(ob, target):
    d = Vector(target) - ob.location
    ob.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()


def main(argv):
    out = Path(argv[0])
    flags = {a.split("=")[0]: a.split("=")[1] if "=" in a else "1" for a in argv[1:] if a.startswith("--")}
    params = {a.split("=")[0]: float(a.split("=")[1]) for a in argv[1:] if "=" in a and not a.startswith("--")}
    views = [a for a in argv[1:] if "=" not in a and not a.startswith("--")] or list(VIEWS)
    quick = "--quick" in flags
    h = float(flags.get("--h", 0.012 if quick else 0.004))
    tris = int(flags.get("--tris", 12000 if quick else 60000))

    reset_scene()
    start = time.time()
    shape = body.body_shape(**{**body.BASE_PARAMS, **params})
    regions = {"head": ((-0.14, -0.16, 1.5), (0.14, 0.14, 1.93)), "hand": ((0.6, -0.12, 0.95), (0.86, 0.08, 1.2)),
               "feet": ((0.0, -0.3, -0.03), (0.3, 0.14, 0.35)), "torso": ((-0.4, -0.25, 0.85), (0.4, 0.25, 1.72))}
    bounds = regions[flags["--region"]] if "--region" in flags else body.BODY_BOUNDS
    ob = body._mesh_from_shape("body", shape, *bounds, h, tris)
    objs = [ob]
    armature = rig.build_armature()
    objs.append(body.build_eyes(armature))
    if "--hair" in flags:
        objs.append(body.build_hair(armature, flags["--hair"], quick))
    if "--facial" in flags:
        objs.append(body.build_facial_hair(armature, flags["--facial"], quick))
    print(f"[preview] meshed in {time.time() - start:.1f}s: {len(ob.data.polygons)} faces")

    def clay(name, color, rough):
        mat = bpy.data.materials.new(name)
        mat.use_nodes = True
        bsdf = mat.node_tree.nodes["Principled BSDF"]
        bsdf.inputs["Base Color"].default_value = (*color, 1)
        bsdf.inputs["Roughness"].default_value = rough
        return mat

    mats = {"body": clay("clay", (0.62, 0.5, 0.42), 0.55), "eyes": clay("eye", (0.9, 0.9, 0.9), 0.2),
            "hair": clay("hairclay", (0.12, 0.09, 0.07), 0.5)}
    for o in objs:
        kind = "body" if o.name == "body" else "eyes" if o.name == "eyes" else "hair"
        o.data.materials.clear()
        o.data.materials.append(mats[kind])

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
_ = math
