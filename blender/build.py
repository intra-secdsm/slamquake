"""Generate all game assets headlessly.

    blender -b --factory-startup -P blender/build.py -- [targets...] [--quick]

Targets: wrestler, body, hair, textures, crest, overclock, headliners, belts, ring, props, crowd, arena (default: all).
--quick uses coarse meshes for fast iteration.
Prefer tools/build_assets.sh, which wraps this.
"""
import json
import sys
import time
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

from wrestle_gen import anims, arena, belts, body, crowd, fans_motion, gear, hair, headliners, overclock, poses, props, quetzal, rig, ring, textures, venues  # noqa: E402
from wrestle_gen.util import GENERATED, export_glb, reset_scene, write_json  # noqa: E402


def build_wrestler(quick):
    """The skeleton and every animation (the slow part). The meshes are build_body's."""
    reset_scene()
    armature = rig.build_armature()
    manifest = {"blend_shapes": body.BLEND_SHAPES, "hair_styles": hair.HAIR_STYLES, "facial_hair": hair.FACIAL_HAIR, "animations": {}}
    for anim in anims.all_anims():
        poses.bake(armature, anim)
        manifest["animations"][anim.name] = {
            "loop": anim.loop, "length": anim.length, "events": anim.events,
            "root_start": poses.root_info(anim.keys[0][1]),
            "root_end": poses.root_info(anim.keys[-1][1])}
        if anim.stride is not None:
            manifest["animations"][anim.name]["stride"] = anim.stride
    export_glb(GENERATED / "wrestler.glb", [armature], animations=True)
    write_json(GENERATED / "wrestler.json", manifest)


def build_body(quick):
    """Everything a wrestler wears on that skeleton: body, face and garments. Low graphics get a file of their own."""
    for name, low in (("wrestler_body", False), ("wrestler_body_low", True)):
        reset_scene()
        armature = rig.build_armature()
        objs = [armature, body.build_body(armature, low), body.build_eyes(armature), body.build_mouth(armature), body.build_lashes(armature, low)]
        objs += gear.build(armature, low)
        export_glb(GENERATED / f"{name}.glb", objs)


def build_hair(quick):
    """Hair and beards, which hang from the head bone."""
    reset_scene()
    export_glb(GENERATED / "hair.glb", hair.build(), morph_normals=False)


def build_textures(quick):
    reset_scene()
    textures.build()


def build_crest(quick):
    reset_scene()
    export_glb(GENERATED / "quetzal_crest.glb", quetzal.build_crest())


def build_overclock(quick):
    reset_scene()
    export_glb(GENERATED / "overclock.glb", [overclock.optic()])


def build_headliners(quick):
    reset_scene()
    export_glb(GENERATED / "headliners.glb", headliners.build())


def build_belts(quick):
    reset_scene()
    export_glb(GENERATED / "belts.glb", belts.build())


def build_ring(quick):
    reset_scene()
    export_glb(GENERATED / "ring.glb", ring.build_ring())


def build_props(quick):
    reset_scene()
    export_glb(GENERATED / "props.glb", props.build_props())


def build_crowd(quick):
    """The fans in the stands, their faces and the way they move."""
    reset_scene()
    fans_motion.build()
    crowd.build_faces()
    export_glb(GENERATED / "crowd.glb", crowd.build())


def build_arena(quick):
    """The five venues, and arena.json with the lamps of each: place, direction, colour (the venue's two or white),
    size of the flare, length and width of the beam, swing and brightness."""
    lamps = {}
    for venue in ("tv", *ring.load_spec()["arena"]["venue_rows"]):
        reset_scene()
        objects, lamps[venue] = arena.build_arena() if venue == "tv" else venues.build(venue)
        export_glb(GENERATED / ("arena.glb" if venue == "tv" else f"arena_{venue}.glb"), objects)
    rows = [f'  "{venue}": [\n' + ",\n".join("    " + json.dumps(v) for v in lamps[venue]) + "\n  ]" for venue in sorted(lamps)]
    (GENERATED / "arena.json").write_text("{\n" + ",\n".join(rows) + "\n}\n")
    print("wrote arena.json")


TARGETS = {"wrestler": build_wrestler, "body": build_body, "hair": build_hair, "textures": build_textures, "crest": build_crest,
           "overclock": build_overclock, "headliners": build_headliners,
           "belts": build_belts, "ring": build_ring, "props": build_props, "crowd": build_crowd, "arena": build_arena}


def main(argv):
    quick = "--quick" in argv
    targets = [a for a in argv if not a.startswith("--")] or list(TARGETS)
    for t in targets:
        start = time.time()
        TARGETS[t](quick)
        print(f"[build] {t} done in {time.time() - start:.1f}s")


main(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [])
