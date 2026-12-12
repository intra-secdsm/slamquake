"""Quetzal Neón's rigid mask crest. Dimensions in mm in the shared head's rest pose.

One surface. Vertex RGB weights the dyed plumes, metal edging and inset rubies
respectively, so the mask and its crest can be recoloured together in Godot.
"""
from math import cos, pi, sin

import bpy
from mathutils import Vector

INK = (0, 0, 0)
GOLD = (0, 1, 0)
JADE = (1, 0, 0)
RUBY = (0, 0, 1)


class Crest:
    def __init__(self):
        self.verts = []
        self.faces = []
        self.colors = []
        self.uvs = []

    def strip(self, a, b, colors, uv=None):
        """Join two closed sections with one material per facet."""
        start = len(self.verts)
        self.verts.extend(a)
        self.verts.extend(b)
        n = len(a)
        for i, color in enumerate(colors):
            j = (i + 1) % n
            self.faces.append((start + i, start + j, start + j + n, start + i + n))
            self.colors.extend([(*color, 1)] * 4)
            if uv:
                self.uvs.extend([uv[0][i], uv[0][j], uv[1][j], uv[1][i]])
            else:
                self.uvs.extend([(0, 0)] * 4)

    def plume(self, root, control, tip, normal, width, dye):
        """Bent, folded vane with a gold spine and notches cut into the trailing edge."""
        a, b, c = map(Vector, (root, control, tip))
        prev = None
        for t, breadth, cut in [
            (0, .22, 1), (.22, .78, 1), (.41, 1, 1), (.46, 1, .58), (.48, 1, 1),
            (.62, .96, 1), (.66, .91, .62), (.67, .90, 1), (.83, .60, 1), (1, .007, 1)
        ]:
            centre = a.lerp(b, t).lerp(b.lerp(c, t), t)
            along = (b - a).lerp(c - b, t).normalized()
            across = along.cross(Vector(normal)).normalized()
            up = across.cross(along)
            size = width * breadth
            profile = [(-cut, 0), (-.06, .24), (.06, .24), (.78, .055), (.85, .04),
                       (1, 0), (.98, -.10), (.05, -.23), (-.05, -.23), (-cut, -.10)]
            section = [centre + size * (across * u + up * v) for u, v in profile]
            coords = [(0.5 + u * 0.5, t) for u, v in profile]
            if prev:
                shade = tuple(v * .64 for v in dye)
                self.strip(prev, section, [shade, GOLD, dye, INK, GOLD, INK, dye, GOLD, shade, INK],
                           (prev_coords, coords))
            prev, prev_coords = section, coords

    def mirror(self):
        """Reflect the side fan with the same notch positions, reversing face winding."""
        offset = len(self.verts)
        self.verts += [Vector((-x, y, z)) for x, y, z in self.verts]
        self.faces += [tuple(v + offset for v in reversed(face)) for face in self.faces]
        self.colors *= 2  # constant across each face
        self.uvs += [uv for i in range(0, len(self.uvs), 4) for uv in reversed(self.uvs[i:i+4])]

    def beak(self):
        """A short, ridged bridge curving over the nose and tucked into the cheeks."""
        prev = None
        for z, width, depth in [(1814, 4, 99), (1796, 10, 114), (1773, 17, 133), (1761, 22, 141),
                                (1752, 22, 144), (1744, 16, 145), (1732, .1, 141)]:
            section = [Vector((width * u, -92 - (depth - 92) * v, z)) for u, v in [
                (1, 0), (.87, .57), (.13, .96), (0, 1), (-.13, .96), (-.87, .57), (-1, 0)]]
            if prev:
                edge = (0, .48, 0) if z > 1752 else INK
                self.strip(prev, section, [edge, GOLD, (0, .7, 0), (0, .7, 0), GOLD, edge, INK])
            prev = section

    def jewel(self, base, normal, rx, ry, sides):
        """Stepped bezel surrounding a faceted stone. Bottom ring sinks into the mask."""
        n = Vector(normal).normalized()
        x = Vector((0, 0, 1)).cross(n).normalized()
        y = n.cross(x)
        prev = None
        for depth, r, color in [
            (-18, .88, INK), (2, 1, INK), (5, .90, GOLD), (5, .73, GOLD), (4, .68, INK),
            (4, .56, JADE), (7, .48, GOLD), (7, .39, GOLD), (10, .25, RUBY), (11, .001, RUBY)
        ]:
            ring = [Vector(base) + n * depth + r * (x * rx * cos(i * 2*pi/sides) + y * ry * sin(i * 2*pi/sides))
                    for i in range(sides)]
            if prev:
                self.strip(prev, ring, [color] * sides)
            prev = ring

    def mesh(self):
        mesh = bpy.data.meshes.new("plumes")
        mesh.from_pydata([v * .001 for v in self.verts], [], self.faces)
        colors = mesh.color_attributes.new(name="dyes", type="FLOAT_COLOR", domain="CORNER")
        for vertex, color in zip(colors.data, self.colors):
            vertex.color = color
        uv = mesh.uv_layers.new(name="vane")
        for loop, pair in zip(uv.data, self.uvs):
            loop.uv = pair
        mesh.update()
        ob = bpy.data.objects.new("plumes", mesh)
        bpy.context.scene.collection.objects.link(ob)
        return ob


def build_crest():
    crest = Crest()
    # Fan from behind the ear, with the tips swept back clear of the arms.
    tips = [(145, 110, 1960), (159, 139, 1908), (157, 158, 1848), (143, 156, 1790), (125, 125, 1736)]
    for i, tip in enumerate(tips):
        crest.plume((79, 2, 1780), (108 + 4*i, 73, 1840 - 20*i), tip,
                    (1, -.74, .06), 21 - i, JADE if i != 3 else RUBY)
    crest.jewel((92, 7, 1776), (1, -.21, 0), 31, 37, 16)
    crest.plume((9, -72, 1847), (63, -44, 1920), (83, 55, 1962), (.35, -1, .6), 20, JADE)
    crest.mirror()
    crest.plume((0, -77, 1840), (0, -48, 1948), (0, 80, 1995), (0, -1, .6), 28, JADE)
    crest.jewel((0, -88, 1848), (0, -1, .41), 21, 35, 4)
    crest.beak()
    return [crest.mesh()]
