# Blender asset generators

Headless `bpy` scripts that generate every 3D asset (rig, bodies, attire, ring, arena, props,
animations) and export `.glb` files into `game/assets/generated/`. Added in M1.

`build.py` is the entry point (use `tools/build_assets.sh`); `preview.py` renders clay views of the
wrestler body for shape work. See `docs/ART_PIPELINE.md`.
