"""Swept hairstyles and accessories for Mack, Zip and Nova.

Coordinates are in mm in armature rest space. Each style exports one surface.
Vertex colours encode local coordinates (RG) and the finish (B) for Godot.
"""
from math import cos, pi, sin, tau

import bpy
from mathutils import Vector

HAIR, STREAK, BAND, METAL, RUBBER, LENS, JEWEL = range(7)


class Style:
    def __init__(self):
        self.vertices = []
        self.faces = []
        self.colors = []

    def row(self, points, finish, previous=None):
        """Stitch a closed section to the previous one."""
        start = len(self.vertices)
        for i, (point, u, v) in enumerate(points):
            self.vertices.append(point * .001)
            self.colors.append((u, v, finish / 6, 1))
            if previous is not None:
                j = (i + 1) % len(points)
                self.faces.append((previous + i, previous + j, start + j, start + i))
        return start

    def lock(self, points, width, depth, streak=False, tail=False):
        """Cubic sweep with an elliptical section, carrying the frame along the curl."""
        a, b, c, d = map(Vector, points)
        previous = None
        across = Vector((1, 0, 0))
        for step in range(11):
            t = step / 10
            ab, bc, cd = a.lerp(b, t), b.lerp(c, t), c.lerp(d, t)
            left, right = ab.lerp(bc, t), bc.lerp(cd, t)
            center = left.lerp(right, t)
            axis = (right - left).normalized()
            up = axis.cross(across).normalized()
            across = up.cross(axis)
            size = .005 + (.6 + .58 * sin(pi * t)) * (1 - t**2)
            if tail:
                # Keep the gathered tail thick until the ends turn outwards.
                size = .01 + (.44 + .6 * sin(pi * t)) * (1 - t**5)
            ring = []
            for i in range(10):
                angle = tau * i / 10
                v = center + size * (width * cos(angle) * across + depth * sin(angle) * up)
                ring.append((v, t, .5 + .5 * cos(angle)))
            previous = self.row(ring, STREAK if streak else HAIR, previous)

    def band(self, center, rx, ry, height, finish, dip=0):
        """A closed band with a rolled edge, dipping at the middle of the forehead."""
        previous = None
        for scale, v in [(.88, 0), (.98, 0), (1, .09), (1, .91), (.98, 1), (.88, 1), (.88, 0)]:
            ring = []
            for i in range(64):
                a = tau * i / 64
                co = Vector((scale * rx * sin(a), -scale * ry * cos(a), height * (v - .5) - dip * cos(a)))
                ring.append((Vector(center) + co, abs(sin(a / 2)), v))
            previous = self.row(ring, finish, previous)

    def stud(self, side):
        """Bevelled star ear studs aligned to the ear lobes."""
        prev = None
        for depth, scale in [(83, .64), (91, 1), (95, .81), (97, .01)]:
            ring = []
            for i in range(10):
                angle = side * tau * i / 10
                r = scale * (13 if i % 2 == 0 else 6.7)
                ring.append((Vector((side * depth, -r * sin(angle), 1744 + r * cos(angle))), 0, 0))
            prev = self.row(ring, JEWEL, prev)

    def object(self, name):
        mesh = bpy.data.meshes.new(name)
        mesh.from_pydata(self.vertices, [], self.faces)
        colors = mesh.color_attributes.new(name="finish", type="FLOAT_COLOR", domain="POINT")
        for v, rgba in zip(colors.data, self.colors):
            v.color = rgba
        for f in mesh.polygons:
            f.use_smooth = True
        mesh.set_sharp_from_angle(angle=1.15)
        ob = bpy.data.objects.new(name, mesh)
        bpy.context.scene.collection.objects.link(ob)
        return ob


def tempest():
    hair = Style()
    # High, brushed-back forelock and a second row curling out at the temples.
    for row in range(2):
        for i in range(-5, 6):
            x = i * 13
            y = -62 + row * 44
            z = 1842 - .001 * x*x
            peak = 1950 - .009 * x*x + 9 * sin(i * 4 + row)
            hair.lock([(x, y, z), (x - 9, y - 26, peak), (x * 1.35, y + 36, peak + 19),
                       (x * 1.31 + 16, y + 141, peak - 70)], 17, 27, i in (-3, 2))
    # Staggered layers curling outwards at the nape.
    for layer in range(2):
        for i in range(-6, 7):
            x = i * 13
            end = 1570 + 85 * layer + .009 * x*x + 20 * cos(4*i)
            hair.lock([(x * .85, 36, 1858), (x * 1.34, 135 + 24 * layer, 1845),
                       (x * 1.09, 101 + 37 * layer, end + 27), (x * 1.45, 134 + 36 * layer, end)],
                      20, 31, (i + layer) % 4 == 0)
    hair.band((0, 3, 1843), 94, 102, 31, BAND, 1)
    return hair.object("tempest")


def dynamo():
    hair = Style()
    # Fan from forehead to nape, short outside rows framing a tall centre ridge.
    for row in (-1, 0, 1):
        for i in range(14):
            angle = -.98 + i * .216
            axis = Vector((0, sin(angle), cos(angle)))
            root = Vector((row * 12, 12, 1804)) + 82 * axis
            tip = root + (77 + 35 * cos(angle) + 10 * sin(i * 3.5) - 46 * abs(row)) * axis
            tip += Vector((13 * row + 6 * sin(i * 3), 39, 18))
            hair.lock([root, root + axis * 50, tip - Vector((0, 42, 16)), tip], 11, 20, row != 0)
    return hair.object("dynamo")


def flare():
    hair = Style()
    # A fountain of individual curls tied high on the crown.
    for i in range(30):
        a = tau * i / 30
        x, y = cos(a), sin(a)
        end = 1678 + 35 * sin(3*a) - 20 * y
        hair.lock([(x * 15, 65 + y * 16, 1905), (x * 68, 91 + y * 46, 2038 + y * 37),
                   (x * 62, 150 + y * 40, 1780), (x * 62 + 21 * sin(2*a), 186 + 39 * y, end)],
                  21, 24, i % 6 == 1, tail=True)
    # Pull the front locks tight from the temples into the high hair tie.
    for i in range(-6, 7):
        x = i * 12
        hair.lock([(x * .82, -52 + .008 * x*x, 1825 - .005 * x*x),
                   (x * 1.38, -86 + .008 * x*x, 1890 - .004 * x*x),
                   (x * .66, 22, 1921), (x * .34, 72, 1909)], 12, 15)
    for side in (-1, 1):
        # Short swoops cross the hairline and taper down in front of the ears.
        for i in range(4):
            hair.lock([(side * 2, -42, 1850), (side * 76, -97 + i * 14, 1912 - i * 5),
                       (side * 98, -29, 1824), (side * (71 + 5*i), -47 + i * 6, 1746 + 18*i)],
                      11, 16, i == 1)
        for i in range(5):
            hair.lock([(side * 64, -31 + i * 14, 1796), (side * 104, -30 + i * 15, 1854),
                       (side * 77, 60 + i * 6, 1888), (side * 14, 65, 1909)], 13, 10)
        hair.stud(side)
    hair.band((0, 65, 1902), 37, 41, 45, BAND)
    for z in (1886, 1918):
        hair.band((0, 65, z), 39, 43, 6, JEWEL)
    return hair.object("flare")


def visor():
    # A curved shield in a stepped frame. Rings run around its cross section,
    # progressing from the left temple to the right in the wearer's coordinates.
    frame = Style()
    for finish, offset, height in [(RUBBER, 0, 28), (METAL, 3, 25), (LENS, 6, 21)]:
        prev = None
        for i in range(41):
            a = (20 - i) * .076
            half = height - 11 * max(1 - abs(a) / .25, 0) - 10 * max(abs(a) - .8, 0)
            z = 1797 + 14 * abs(a)
            ring = []
            for depth, v in [(-10, -1), (-2, -1), (0, -.87), (0, .87), (-2, 1), (-10, 1)]:
                x = (98 + offset + depth) * sin(a)
                y = -(115 + offset + depth) * cos(a)
                ring.append((Vector((x, y, z + v * half)), i / 40, .5 + v * .5))
            prev = frame.row(ring, finish, prev)
    frame.band((0, 13, 1812), 96, 112, 16, RUBBER)
    for side in (-1, 1):
        frame.band((side * 95, -4, 1814), 11, 14, 15, METAL)
    return frame.object("visor")


def build():
    return [tempest(), dynamo(), flare(), visor()]
