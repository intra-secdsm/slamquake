"""Overclock's right optic, in millimetres in the shared rest pose, and his swept hair."""
from math import cos, pi, sin

import bpy
from mathutils import Matrix, Vector

from . import hair as strands
from .ring import _Builder

# Vertex colour channels select brushed metal, light strip and lens glass.
BLACK = (0, 0, 0)
STEEL = (1, 0, 0)
GRAPHITE = (.18, 0, 0)
LIGHT = (0, 1, 0)
GLASS = (0, 0, 1)


def optic():
    b = _Builder("optic")
    # Local XY faces out of the eye socket, with the hinge wrapping back to the ear.
    front = Matrix.Rotation(pi / 2, 4, "X")
    side = Matrix.Rotation(-pi / 2, 4, "Z") @ front
    face = [(-38, -10), (-18, -32), (8, -32), (24, -15), (24, 17), (11, 30), (-30, 30), (-38, 21)]
    b.prism(BLACK, face, (-34, -73, 1792), front, 32, bevel=3)
    b.prism(STEEL, face, (-34, -102, 1792), front, 6, bevel=2)
    temple = [(-47, -16), (-29, -25), (34, -25), (57, -8), (57, 20), (46, 29), (-33, 29), (-47, 12)]
    b.prism(GRAPHITE, temple, (-55, -30, 1790), side, 30, bevel=4)
    b.prism(STEEL, temple, (-83, -30, 1790), side, 5, bevel=2)
    b.box(BLACK, (-88, -51, 1792), (6, 54, 27), bevel=2)
    for i in range(4):
        b.box(LIGHT, (-91, -69 + i * 11, 1792), (1, 5, 16), bevel=.4)
    for z in (1773, 1810):
        b.pipe(GRAPHITE, [(-68, -102, z), (-80, -96, z), (-85, -78, z), (-86, -46, z)], 4)
    # Stepped bezels, two concentric luminous rings and recessed fasteners.
    for origin, axis, radius in [((-34, -106, 1792), (0, -1, 0), 26), ((-94, 4, 1780), (-1, 0, 0), 32)]:
        centre, n = Vector(origin), Vector(axis)
        u, v = Vector((0, 0, 1)), n.cross(Vector((0, 0, 1)))
        for depth, end, scale, mat in [
            (-15, 3, 1, BLACK), (3, 6, .93, STEEL), (6, 8, .78, GRAPHITE),
            (8, 9, .70, LIGHT), (9, 11, .61, BLACK), (11, 12, .47, STEEL),
            (12, 13, .40, GLASS), (13, 14, .21, LIGHT)
        ]:
            b.tube(mat, centre + n * depth, centre + n * end, radius * scale, segments=32)
        for i in range(8):
            angle = i * pi / 4
            p = centre + radius * .855 * (cos(angle) * u + sin(angle) * v)
            b.tube(BLACK, p + n * 5, p + n * 6.5, 1.4, segments=6)
    # Pack the material IDs into one surface, recoloured by the wearer's paint palette.
    mesh = bpy.data.meshes.new(b.name)
    b.bm.to_mesh(mesh)
    b.bm.free()
    colors = mesh.color_attributes.new(name="finish", type="FLOAT_COLOR", domain="CORNER")
    for f in mesh.polygons:
        for i in f.loop_indices:
            colors.data[i].color = (*b.mats[f.material_index], 1)
        f.material_index = 0
    return object_from_mesh(mesh)


def object_from_mesh(mesh):
    ob = bpy.data.objects.new(mesh.name, mesh)
    bpy.context.scene.collection.objects.link(ob)
    mesh.transform(Matrix.Scale(.001, 4))
    return ob


def surge():
    """Layered, swept locks with violet streaks (built by the `hair` target)."""
    groom = strands.Groom(31)
    for row in range(6):
        for i in range(-4, 5):
            x = i * 19 + (row % 2) * 5
            depth = -65 + row * 30
            root = Vector((x * .84, depth, 1850 - .006 * x*x - .003 * depth*depth))
            height = 142 - abs(i) * 14 - row * 11 + 17 * sin(i * 17 + row * 7)
            tip = root + Vector((x * .42 + 19 * sin(row + i), 22 + 11 * row, height))
            bend = root.lerp(tip, .48) + Vector((x * .16, -38 + 7 * sin(i * 7), 25))
            groom.lock([root, root.lerp(bend, 2 / 3), tip.lerp(bend, 2 / 3), tip], 18, 18, abs(i) == 3 and row % 2 == 0)
    return groom
