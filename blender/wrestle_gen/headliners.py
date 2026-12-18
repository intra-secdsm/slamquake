"""Swept hairstyles and accessories for the roster.

Coordinates are in mm in armature rest space. Each style exports one surface.
Vertex colours encode local coordinates (RG) and the finish (B) for Godot.
"""
from math import cos, pi, sin, tau

import bpy
from mathutils import Vector

HAIR, STREAK, BAND, METAL, RUBBER, LENS, JEWEL, RIBBON = range(8)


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
            self.colors.append((u, v, finish / 7, 1))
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
    # Bridge the swept crest to the nape when the tips lift on a head turn.
    for i in range(-5, 6):
        x = i * 13
        hair.lock([(x, -12, 1873), (x, 43, 1940), (x*1.25, 99, 1902),
                   (x*1.4, 133, 1789)], 18, 26)
    # Staggered layers curling outwards at the nape.
    for layer in range(2):
        for i in range(-6, 7):
            x = i * 13
            end = 1570 + 85 * layer + .009 * x*x + 20 * cos(4*i)
            hair.lock([(x * .85, 36, 1858), (x * 1.34, 135 + 24 * layer, 1845),
                       (x * 1.09, 101 + 37 * layer, end + 27), (x * 1.45, 134 + 36 * layer, end)],
                      20, 31, (i + layer) % 4 == 0)
    hair.band((0, 3, 1843), 94, 102, 31, BAND, 1)
    # Two narrow headband ends tied above the nape. The knot is fixed.
    prev = None
    for z, size in [(1818, .02), (1824, .84), (1840, 1), (1856, .84), (1862, .02)]:
        ring = [(Vector((28*size*cos(a), 136+24*size*sin(a), z)), 0, (z-1818)/44)
                for a in (tau*i/16 for i in range(16))]
        prev = hair.row(ring, BAND, prev)
    for side in (-1, 1):
        prev = None
        for i in range(15):
            t = i/14
            centre = Vector((side*(12+74*t), 139+82*t+9*sin(t*pi), 1840-(175+side*30)*t))
            ring = [(centre + Vector((u, v + .45*u*sin(t*5), side*.35*u)), t, (u+15)/30)
                    for u, v in [(-15, -2), (-15, 2), (15, 2), (15, -2)]]
            prev = hair.row(ring, RIBBON, prev)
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


def headguard():
    """Twin straps, a padded headband and vented hard shells over the ears."""
    gear = Style()
    gear.band((0, 10, 1826), 90, 104, 24, RUBBER, -18)
    gear.band((0, 10, 1826), 92, 106, 15, BAND, -18)
    for y in (-21, 38):
        prev = None
        for i in range(33):
            a = pi * (i / 32 - .5)
            ring = []
            for dy, depth in [(-10, -8), (10, -8), (10, 0), (8, 2), (-8, 2), (-10, 0)]:
                r = 86 + depth
                ring.append((Vector((r * sin(a), y + dy, 1799 + (r + 15) * cos(a))), i / 32, dy / 20 + .5))
            prev = gear.row(ring, RUBBER, prev)
    for side in (-1, 1):
        def disk(y, z, radius, profile, finish):
            prev = None
            for x, scale in profile:
                ring = []
                for i in range(32):
                    a = side * tau * i / 32
                    r = radius * scale
                    point = Vector((side * x, y + r * cos(a), z + 1.15 * r * sin(a)))
                    ring.append((point, i / 32, scale))
                prev = gear.row(ring, finish, prev)
        disk(4, 1778, 52, [(64, .72), (83, 1), (98, .94), (100, .01)], RUBBER)
        disk(4, 1778, 45, [(93, 1), (104, .93), (108, .72), (108, .01)], JEWEL)
        disk(4, 1778, 31, [(105, 1), (110, .96), (112, .01)], BAND)
        for i in range(6):
            a = tau * i / 6
            disk(4 + 19 * cos(a), 1778 + 21 * sin(a), 5, [(109, 1), (113, .94), (113, .01)], RUBBER)
    return gear.object("headguard")


def gambit():
    """A deep side part with silver temples and a rolled front."""
    hair = Style()
    for i in range(14):
        y = -62 + i * 10
        peak = 1914 - .008 * y*y + (7 if i < 4 else 0)
        hair.lock([(-46, y, 1840), (-57, y - 33, peak + 17),
                   (72, y - 21, peak + 7), (80, y + 25, 1809)], 20, 19, i in (2, 9))
        hair.lock([(-44, y, 1844), (-62, y - 7, peak - 38),
                   (-88, y + 5, 1856), (-77, y + 30, 1792)], 13, 11, i % 4 == 0)
    for side in (-1, 1):
        for i in range(5):
            z = 1800 + 9 * i
            hair.lock([(side * 56, -31, z + 6), (side * 93, -20, z + 27),
                       (side * 89, 73, z - 10), (side * 31, 109, 1754 + 9 * i)], 12, 14, i < 2)
    # Lower wave over the hairline, and a short taper down the nape.
    for i in range(9):
        z = 1831 + i * 4
        hair.lock([(-44, -54, z), (-13, -96, z + 41 + i * 2), (67, -84, z + i * 3),
                   (72, -21, z - 19)], 14, 17, i == 4)
    for i in range(-5, 6):
        x = 13 * i
        hair.lock([(x * .75, 27, 1869), (x * 1.1, 72, 1927 - .01 * x*x),
                   (x * 1.26, 128, 1867 - .01 * x*x), (x, 109 - .006 * x*x, 1761)], 14, 15)
    return hair.object("gambit")


def breaker():
    """Sun-bleached waves with a loose centre part and layered ends."""
    hair = Style()
    for side in (-1, 1):
        for i in range(12):
            y = -61 + 12 * i
            end = 1712 + 76 * cos(i * .35) + 25 * sin(i * 4)
            hair.lock([(side * 5, y, 1857), (side * 32, y - 57, 1985 - .009 * y*y),
                       (side * 138, y + 13, 1850), (side * (89 + 29 * cos(i * 3)), y + 35, end)],
                      20, 27, i % 3 == 1, tail=True)
        for i in range(7):
            x = side * (i * 13 + 4)
            z = 1582 + 44 * sin(i * 4)
            hair.lock([(x * .7, 50, 1856), (x * 1.34, 163, 1931 - i * 9),
                       (x * .88, 82, 1640), (x * 1.72, 175 - 10 * i, z)], 26, 32, i % 4 == 0, tail=True)
        for i in range(4):
            hair.lock([(side * 8, -57, 1856), (side * 29, -146 + 12 * i, 1936),
                       (side * 91, -67, 1856), (side * (68 + i * 12), -63 + i * 13, 1772 - i * 9)],
                      13, 19, i == 2)
    for i in range(6):
        hair.lock([(-8, -51, 1866), (23, -125 + i * 9, 1934 - i * 6),
                   (88, -86, 1870 - i * 16), (68 - 8 * i, -62 - i * 9, 1785 + i * 6)],
                  16, 19, i == 4)
    for i in range(5):
        hair.lock([(-3, -58, 1861), (-41, -95, 1893 - 6 * i),
                   (-71, -75, 1840 - 5 * i), (-76 - i * 4, -37, 1752 + i * 12)],
                  14, 18, i == 3)
    return hair.object("breaker")


def stringy():
    """A ragged part, narrow clumps over the ears and loose, uneven ends."""
    hair = Style()
    for side in (-1, 1):
        for i in range(19):
            y = -63 + 7 * i
            part = 9 + 5 * sin(i * 2)
            peak = 1971 - .009 * y*y + 9 * sin(i * 3 + side)
            hair.lock([(part, y, 1865), (side * 54, y - 30, peak),
                       (side * 123, y + 5, 1860), (side * 92, y + 8, 1740 + 17 * sin(i))],
                      12, 12, tail=True)
            # Start inside the crown so the long strands can bend separately.
            x = side * (96 + 7 * cos(4 * i))
            hair.lock([(side * 72, y, 1851), (x * 1.36, y - 9, 1808),
                       (x * .87, y + 18, 1684), (x + side * 27 * sin(i * 5), y + 23 * cos(i),
                                                1603 + 51 * sin(i * 2 + side))],
                      7 + i % 4, 8, tail=True)
        # Loose outer strands bridge the part and break up the layers.
        for i in range(9):
            y = -56 + i * 15
            hair.lock([(side * 28, y, 1882), (side * 142, y - 41, 1928 - i * 3),
                       (side * (96 + 28 * sin(i)), y + 34, 1752), (side * (114 + 17 * cos(i)),
                                                               y - 8, 1637 + 59 * sin(i * 5 + side))],
                      6, 7, tail=True)
        for i in range(13):
            x = side * (4 + i * 7)
            hair.lock([(x * .62, 27, 1875), (x, 155 - i * 3, 1950 - i * 6 + 14 * sin(i)),
                       (x * 1.2, 114 + 17 * sin(i * 2), 1670), (x * 1.33 + 14 * sin(i), 145 + 25 * cos(i),
                                             1556 + 53 * sin(i * 4 + side))],
                      10, 15, tail=True)
        for i in range(5):
            hair.lock([(9, -57, 1866), (side * (14 + i * 9), -121, 1936 - i * 7),
                       (side * (73 + i * 8), -99, 1812), (side * (54 + 12 * i), -89 + i * 6,
                                                        1770 - 30 * i + 17 * side)],
                      5 + i, 7, tail=True)
    hair.lock([(8, -53, 1860), (-21, -112, 1916), (21, -127, 1852), (-9, -132, 1798)], 5, 6)
    return hair.object("stringy")


def riot():
    """Side-swept pink quills over a shaved temple and studded ear cuffs."""
    hair = Style()
    for layer in range(3):
        for i in range(13):
            y = -61 + i * 12
            x = 18 + 28 * layer
            peak = 2004 - .011 * y*y - layer * 34 + 18 * sin(i * 3)
            hair.lock([(-40 + layer * 32, y, 1840 - .005 * y*y),
                       (x - 82, y - 12, peak - 49), (x + 2, y - 20, peak + 6),
                       (x + 63 + 18 * sin(i * 4), y + i * 6, peak - 7)],
                      21, 20, (i + layer) % 5 == 1)
    for i in range(6):
        hair.lock([(-36, -49 + i * 8, 1840), (12, -130 + i * 12, 1937),
                   (88 + i * 5, -98 + i * 11, 1842), (72 + i * 7, -66 + i * 8, 1776 - i * 19)],
                  16, 19, i == 1, tail=True)
    for side in (-1, 1):
        for i in range(3):
            hair.band((side * (85 + i), 0, 1747 + 14 * i), 12, 19, 7, JEWEL)
    return hair.object("riot")


def raven():
    """A widow's peak swept back into a long mantle with two silver temples."""
    hair = Style()
    for i in range(-7, 8):
        x = 10 * i
        peak = 1951 - .011 * x*x
        hair.lock([(x, -89 + .006 * x*x, 1831 + abs(i) * 4),
                   (x * 1.2, -96, peak), (x * 1.54, 95, peak), (x * 1.38, 112, 1762)],
                  16, 24, abs(i) == 6, tail=True)
        hair.lock([(x, 36, 1857), (x * 1.6, 148, 1905), (x * 1.4, 134, 1642),
                   (x * 1.84, 158 + 11 * cos(i), 1492 + 43 * sin(i * 4))], 19, 26, tail=True)
    for side in (-1, 1):
        for i in range(9):
            y = -64 + 14 * i
            hair.lock([(side * 59, y, 1857), (side * 138, y + 18, 1812),
                       (side * 83, y + 47, 1670), (side * (134 + 13 * cos(i)), y + 74, 1549 + 36 * sin(i))],
                      14, 20, i == 1, tail=True)
        # The silver temple locks carry the swept front down over the ears.
        for i in range(5):
            hair.lock([(side * 45, -55, 1854), (side * 94, -80, 1915 - i * 9),
                       (side * 98, -54 + i * 13, 1844), (side * 86, -32 + i * 9, 1763)],
                      11, 15, i == 1, tail=True)
    return hair.object("raven")


def rosette():
    """Two coiled buns wrapped in gold, with curled cheek pieces."""
    hair = Style()
    for side in (-1, 1):
        for i in range(13):
            y = -70 + 12 * i
            hair.lock([(0, y, 1850), (side * 18, y * 1.6, 1911),
                       (side * 89, y * .9, 1893), (side * 89, 24, 1877)], 17, 23)
        for i in range(16):
            a = tau * i / 16
            center = Vector((side * 99, 21, 1907))
            radial = Vector((cos(a), sin(a), 0))
            curl = Vector((-sin(a), cos(a), 0))
            hair.lock([center - Vector((0, 0, 49)), center + radial * 70 - Vector((0, 0, 39)),
                       center + radial * 69 + curl * 42 + Vector((0, 0, 65)),
                       center + Vector((0, 0, 58))], 15, 17, i % 5 == 0, tail=True)
        hair.band((side * 96, 21, 1874), 54, 55, 11, METAL)
        for i in range(3):
            hair.lock([(side * 49, -54, 1853), (side * 126, -106, 1846 - i * 8),
                       (side * 56, -85, 1742), (side * 115, -63 + 11 * i, 1735 - 22 * i)], 10, 14)
        hair.stud(side)
    return hair.object("rosette")


def hotrod():
    """Rolled pompadour with a projecting wave over tight sides."""
    hair = Style()
    for i in range(-6, 7):
        x = i * 11
        crest = 1993 - .013 * x*x
        hair.lock([(x, -70, 1845), (x * 1.27, -205, crest - 32),
                   (x * 1.12 + 25, -43, crest + 15), (x * .68, 96, 1867)],
                  16, 32, i in (-4, -3), tail=True)
        hair.lock([(x, -24, 1858), (x * 1.36, -18, 1940 - .009 * x*x),
                   (x, 97, 1930), (x * .87, 114, 1796)], 16, 22)
    for side in (-1, 1):
        for i in range(5):
            z = 1812 + 12 * i
            hair.lock([(side * 61, -49, z), (side * 112, -60, z + 23),
                       (side * 108, 76, z), (side * 38, 110, z - 43)], 11, 13)
    return hair.object("hotrod")


def crucible():
    """Cornrows into a high spray of twisted copper ropes."""
    hair = Style()
    for i in range(-6, 7):
        x = i * 12
        hair.lock([(x, -76 + i*i, 1848), (x * 1.4, -102, 1908 - i*i),
                   (x * 1.2, 13, 1917), (x * .3, 46, 1910)], 11, 16)
    # Gather the roots into the bronze cuff at the crown.
    for i in range(-5, 6):
        x = i * 13
        hair.lock([(x, 47, 1823), (x, 122, 1841), (x, 96, 1888),
                   (x * .34, 42, 1922)], 16, 19, tail=True)
    hair.band((0, 42, 1912), 48, 48, 21, METAL)
    for i in range(15):
        a = tau * i / 15
        x, y = cos(a), sin(a)
        for strand in (-1, 1):
            prev = None
            for j in range(25):
                t = j / 24
                r = 25 + 94 * t
                twist = 7 * pi * t + a
                center = Vector((r*x + strand*4*cos(twist), 42 + r*y + 88*t + strand*4*sin(twist),
                                 1893 + 118*sin(t*pi) - (78 + 56*cos(4*a))*t*t))
                # Keep the cross section perpendicular to the arch on the way down.
                tangent = Vector((94*x, 94*y + 88, 118*pi*cos(t*pi) - 78 - 56*cos(4*a))).normalized()
                across = Vector((-y, x, 0))
                up = tangent.cross(across).normalized()
                across = up.cross(tangent)
                size = 8.5 * (1 - t**12) + .1
                ring = [(center + size * (cos(b)*across + sin(b)*up), t, .5 + .5*cos(b))
                        for b in (tau*k/8 for k in range(8))]
                prev = hair.row(ring, STREAK if i % 4 == 1 else HAIR, prev)
    return hair.object("crucible")


def glacier():
    """A high asymmetric sweep with a long icy fringe and shaved sides."""
    hair = Style()
    for i in range(16):
        y = -61 + 10 * i
        hair.lock([(-56, y, 1843), (-36, y - 52, 1998 - .009*y*y),
                   (83, y - 25, 1964), (113 + 11*sin(i), y + 23, 1804 + 51*sin(i * 4))],
                  16, 20, i % 5 == 2, tail=True)
    for i in range(6):
        hair.lock([(-55, -52, 1848), (-10, -135, 1936 - i*9),
                   (74, -106, 1871 - i*8), (61 + 9*i, -90 + i*10, 1762 + i*7)],
                  13, 18, i == 1)
    hair.stud(-1)
    return hair.object("glacier")


def eclipse():
    """A pair of ridged crescents cradling a faceted jewel on the forehead."""
    crown = Style()
    crown.band((0, 12, 1842), 84, 97, 13, JEWEL, 4)
    for side in (-1, 1):
        prev = None
        for i in range(29):
            t = i / 28
            a = 2.38 * t
            x = 82 * sin(a)
            z = 1828 + 66 * (1 - cos(a))
            y = -106 + 56 * sin(a * .82)**2
            r = .04 + (.45 + .74 * sin(pi * t)) * (1 - t**3)
            ring = []
            for u, v in [(0, -11), (17, -2), (14, 7), (-14, 7), (-17, -2)]:
                point = Vector((side * x + u * r * sin(a), y + v * r, z - side * u * r * cos(a)))
                ring.append((point, t, (u + 17) / 34))
            prev = crown.row(ring, JEWEL, prev)
    prev = None
    for y, size in [(-93, .76), (-110, 1), (-118, .74), (-125, .02)]:
        ring = [(Vector((x * size, y, 1852 + z * size)), 0, size)
                for x, z in [(16, 0), (0, 32), (-16, 0), (0, -32)]]
        prev = crown.row(ring, METAL, prev)
    return crown.object("eclipse")


def build():
    return [tempest(), dynamo(), flare(), visor(), headguard(), gambit(), breaker(), riot(), eclipse(), stringy(),
            raven(), rosette(), hotrod(), crucible(), glacier()]
