"""Drape the shirt over the neutral body once, and keep its folds.

    blender -b --factory-startup --python-exit-code 1 -P blender/sources/drape_shirt.py

Run it again only when the pattern in wrestle_gen/shirt.py or the neutral body changes. A cloth simulation
isn't exactly repeatable between machines, so its result is kept in shirt_folds.npz, and builds read that.
"""
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

import bpy  # noqa: E402
import numpy as np  # noqa: E402

from wrestle_gen import human, physique, shirt  # noqa: E402
from wrestle_gen.physique import ramp  # noqa: E402

FRAMES = 55
SLACK = 0.075               # how much longer the cloth is than the shape it starts from; less over the shoulders


def mesh(name, co, faces):
    data = bpy.data.meshes.new(name)
    data.from_pydata(co.tolist(), [], faces.tolist())
    ob = bpy.data.objects.new(name, data)
    bpy.context.scene.collection.objects.link(ob)
    return ob


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    m = human.load()
    skin = mesh("skin", physique.base(), m.faces[~m.hidden[m.faces].any(1)])
    skin.modifiers.new("Collision", "COLLISION")
    skin.collision.thickness_outer = 0.004
    skin.collision.thickness_inner = 0.02
    skin.collision.cloth_friction = 12.0

    faces, _, net, _, _, _ = shirt.pattern()
    start = shirt.drape(None)
    cloth = mesh("shirt", start, faces)
    up, _ = shirt._reach()
    pin = cloth.vertex_groups.new(name="pin")
    neck = np.zeros(net.count)
    for loop in net.loops():
        if start[loop, 2].mean() > 1.5:
            neck[loop] = 1.0
    neck = np.minimum(net.smooth(neck[:, None], 6)[:, 0] * 3, 1)
    hold = np.maximum(neck, 1 - ramp((up - 0.006) / 0.012))
    for i, w in enumerate(hold.tolist()):
        if w > 0.01:
            pin.add([i], w, "REPLACE")
    mod = cloth.modifiers.new("Cloth", "CLOTH")
    s = mod.settings
    s.quality = 7
    s.mass = 0.25
    s.air_damping = 2.0
    s.tension_stiffness = s.compression_stiffness = 14.0
    s.shear_stiffness = 6.0
    s.bending_stiffness = 0.35
    s.tension_damping = s.compression_damping = s.shear_damping = 8.0
    s.vertex_group_mass = "pin"
    s.pin_stiffness = 1.0
    fit = cloth.vertex_groups.new(name="fit")
    z = shirt._skin(None)[0][:, 2]
    for i, w in enumerate(np.maximum(neck, ramp((z - 1.30) / 0.17) * 0.85).tolist()):
        fit.add([i], w, "REPLACE")
    s.vertex_group_shrink = "fit"
    s.shrink_min, s.shrink_max = -SLACK, 0.0
    c = mod.collision_settings
    c.collision_quality = 3
    c.distance_min = 0.003
    c.use_self_collision = False
    mod.point_cache.frame_end = FRAMES
    scene = bpy.context.scene
    scene.frame_start, scene.frame_end = 1, FRAMES
    for frame in range(1, FRAMES + 1):
        scene.frame_set(frame)
    done = cloth.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh()
    end = np.empty(net.count * 3)
    done.vertices.foreach_get("co", end)
    end = end.reshape(-1, 3)
    folds = net.smooth(end - start, 4, 0.5)          # contact with the skin leaves it pitted
    print("folds: mean %.1f mm, largest %.1f mm" % (np.linalg.norm(folds, axis=1).mean() * 1000, np.linalg.norm(folds, axis=1).max() * 1000))
    np.savez_compressed(shirt.FOLDS, folds=folds.astype(np.float32))

    # how far round the chest the cloth reaches in each direction: the stripes of the shader follow this
    at = end[(end[:, 2] > 1.24) & (end[:, 2] < 1.32) & (np.abs(end[:, 0]) < 0.24)]
    turn = np.arctan2(at[:, 0], -at[:, 1] - 0.01)
    bins = np.linspace(-np.pi, np.pi, 73)
    reach = np.array([np.hypot(*(at[(turn >= a) & (turn < b)][:, :2] + (0, 0.01)).T).mean() for a, b in zip(bins, bins[1:])])
    mid = (bins[1:] + bins[:-1]) / 2
    x, y = reach * np.sin(mid), -reach * np.cos(mid)
    along = np.concatenate([[0], np.cumsum(np.hypot(np.diff(x), np.diff(y)))])
    along -= np.interp(0, mid, along)
    terms = np.stack([mid, np.sin(mid), np.sin(2 * mid), np.sin(3 * mid), np.sin(4 * mid)], 1)
    print("across = angle, sin, sin 2, sin 3, sin 4:", np.linalg.lstsq(terms, along, rcond=None)[0].round(4))


main()
