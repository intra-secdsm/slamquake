"""Generate all game assets headlessly.

    blender -b --factory-startup -P blender/build.py -- [targets...] [--quick]

Targets: wrestler, crest, overclock, headliners, belts, ring, props, arena (default: all).
--quick uses coarse meshes for fast iteration.
Prefer tools/build_assets.sh, which wraps this.
"""
import sys
import time
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

from wrestle_gen import anims, arena, belts, body, headliners, overclock, poses, props, quetzal, rig, ring, venues  # noqa: E402
from wrestle_gen.util import GENERATED, export_glb, reset_scene, write_json  # noqa: E402


def build_wrestler(quick):
    reset_scene()
    armature = rig.build_armature()
    objs = [armature, body.build_body(armature, quick)]
    objs += [body.build_hair(armature, style, quick) for style in body.HAIR_STYLES]
    objs += [body.build_facial_hair(armature, style, quick) for style in body.FACIAL_HAIR]
    objs.append(body.build_eyes(armature))

    manifest = {"blend_shapes": list(body.BLEND_SHAPES) + ["abdominal_definition", "shout"], "hair_styles": body.HAIR_STYLES,
                "facial_hair": body.FACIAL_HAIR, "animations": {}}
    for anim in anims.all_anims():
        poses.bake(armature, anim)
        manifest["animations"][anim.name] = {
            "loop": anim.loop, "length": anim.length, "events": anim.events,
            "root_start": poses.root_info(anim.keys[0][1]),
            "root_end": poses.root_info(anim.keys[-1][1])}
        if anim.stride is not None:
            manifest["animations"][anim.name]["stride"] = anim.stride
    export_glb(GENERATED / "wrestler.glb", objs, animations=True)
    write_json(GENERATED / "wrestler.json", manifest)


def build_crest(quick):
    reset_scene()
    export_glb(GENERATED / "quetzal_crest.glb", quetzal.build_crest())


def build_overclock(quick):
    reset_scene()
    export_glb(GENERATED / "overclock.glb", [overclock.optic(), overclock.surge()])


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


def build_arena(quick):
    reset_scene()
    export_glb(GENERATED / "arena.glb", arena.build_arena())
    for venue in ring.load_spec()["arena"]["venue_rows"]:
        reset_scene()
        export_glb(GENERATED / f"arena_{venue}.glb", venues.build(venue))


TARGETS = {"wrestler": build_wrestler, "crest": build_crest,
           "overclock": build_overclock, "headliners": build_headliners,
           "belts": build_belts, "ring": build_ring, "props": build_props, "arena": build_arena}


def main(argv):
    quick = "--quick" in argv
    targets = [a for a in argv if not a.startswith("--")] or list(TARGETS)
    for t in targets:
        start = time.time()
        TARGETS[t](quick)
        print(f"[build] {t} done in {time.time() - start:.1f}s")


main(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [])
