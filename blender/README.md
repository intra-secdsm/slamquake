# Blender asset generators

Headless `bpy` scripts that generate every 3D asset (rig, bodies, garments, hair, ring, arenas, crowd, props,
animations) and every texture, and export them into `game/assets/generated/`.

`build.py` is the entry point (use `tools/build_assets.sh`); `preview.py` renders clay views of the
wrestler body for shape work. `sources/` holds the CC0 sculpts that the bodies start from.
See `docs/ART_PIPELINE.md`.
