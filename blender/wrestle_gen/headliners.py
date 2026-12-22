"""Swept hairstyles and accessories for the roster.

Coordinates are in mm in armature rest space, drawn round the first game's head and carried over to
the new one by hair.onto_skull. The locks of a style fill a hair.Groom, which the `hair` target
builds. What it wears in them (bands, ties, studs) and the visors and guards export one surface each
in headliners.glb, with local coordinates (RG) and the finish (B) in their vertex colours for Godot.
"""
from math import cos, pi, radians, sin, tau

import bpy
import numpy as np
from mathutils import Vector

from . import hair as strands

BAND, METAL, RUBBER, LENS, JEWEL, RIBBON = range(2, 8)


class Style:
    def __init__(self, seed=1):
        self.groom = strands.Groom(seed)
        self.fitted = []            # which vertices were made for the new head
        self.vertices = []
        self.faces = []
        self.colors = []

    def row(self, points, finish, previous=None, fitted=False):
        """Stitch a closed section to the previous one. A `fitted` one was made for the new head."""
        start = len(self.vertices)
        for i, (point, u, v) in enumerate(points):
            self.vertices.append(point * .001)
            self.fitted.append(fitted)
            self.colors.append((u, v, finish / 7, 1))
            if previous is not None:
                j = (i + 1) % len(points)
                self.faces.append((previous + i, previous + j, start + j, start + i))
        return start

    def lock(self, points, width, depth, streak=False, tail=False):
        """A lock of hair along a cubic curve (hair.Groom.lock)."""
        self.groom.lock(points, width, depth, streak, tail)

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

    def headband(self, height, tall, finish, dip=0, thick=5.0, gap=0.5):
        """A band that lies on the head all round, `tall` mm high: at `height` over the ears, `dip` lower at
        the front and higher at the back."""
        a = np.arange(72) / 72 * tau
        way = np.stack([np.sin(a), -np.cos(a), 0 * a], 1)
        rows = [(gap, -.44), (gap + .7 * thick, -.5), (gap + thick, -.36), (gap + 1.08 * thick, 0), (gap + thick, .36), (gap + .7 * thick, .5), (gap, .44)]
        previous = None
        for out, v in rows + rows[:1]:
            z = height - dip * np.cos(a) + tall * v
            axis = np.stack([0 * z, 0 * z + .012, z * .001], 1)
            ring = strands.outside(axis, way, out * .001) * 1000
            previous = self.row([(Vector(p), abs(sin(b / 2)), v + .5) for p, b in zip(ring, a)], finish, previous, True)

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
        """The solid parts as an object, or None."""
        if not self.vertices:
            return None
        mesh = bpy.data.meshes.new(name)
        co = np.array(self.vertices)
        co = np.where(np.array(self.fitted)[:, None], co, strands.onto_skull(co))
        mesh.from_pydata(co.tolist(), [], self.faces)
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
    hair.headband(1843, 30, BAND, 3, 6, 2)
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
    return hair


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
    return hair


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
    # Everything else is pulled tight from the hairline and the nape into the high hair tie.
    strands.pull(hair.groom, 380, strands.onto_skull(np.array((0, .066, 1.900))), .027, streaks=.05)
    for side in (-1, 1):
        # Short swoops cross the hairline and taper down in front of the ears.
        for i in range(4):
            hair.lock([(side * 2, -42, 1850), (side * 76, -97 + i * 14, 1912 - i * 5),
                       (side * 98, -29, 1824), (side * (71 + 5*i), -47 + i * 6, 1746 + 18*i)],
                      11, 16, i == 1)
        hair.stud(side)
    hair.band((0, 65, 1902), 37, 41, 45, BAND)
    for z in (1886, 1918):
        hair.band((0, 65, z), 39, 43, 6, JEWEL)
    return hair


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
    frame.headband(1813, 15, RUBBER, 2, 4)
    for side in (-1, 1):
        frame.band((side * 95, -4, 1814), 11, 14, 15, METAL)
    return frame


def headguard():
    """Twin straps, a padded headband and vented hard shells over the ears."""
    gear = Style()
    gear.headband(1826, 25, RUBBER, -18, 7)
    gear.headband(1826, 15, BAND, -18, 9)
    a = np.linspace(-pi / 2, pi / 2, 41)
    way = np.stack([np.sin(a), 0 * a, np.cos(a)], 1)
    for y in (-21, 38):
        section = [strands.outside(np.broadcast_to((0, (y + dy) * .001, 1.795), way.shape), way, out * .001) * 1000
                   for dy, out in [(-10, .5), (10, .5), (10, 7), (8, 9), (-8, 9), (-10, 7)]]
        prev = None
        for i in range(41):
            prev = gear.row([(Vector(edge[i]), i / 40, j % 3 / 2) for j, edge in enumerate(section)], RUBBER, prev, True)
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
    return gear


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
    strands.comb_sides(hair.groom, 230, .12)        # silver at the temples
    # Lower wave over the hairline, and a short taper down the nape.
    for i in range(9):
        z = 1831 + i * 4
        hair.lock([(-44, -54, z), (-13, -96, z + 41 + i * 2), (67, -84, z + i * 3),
                   (72, -21, z - 19)], 14, 17, i == 4)
    for i in range(-5, 6):
        x = 13 * i
        hair.lock([(x * .75, 27, 1869), (x * 1.1, 72, 1927 - .01 * x*x),
                   (x * 1.26, 128, 1867 - .01 * x*x), (x, 109 - .006 * x*x, 1761)], 14, 15)
    return hair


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
    return hair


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
    return hair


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
    return hair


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
                      14, 20, tail=True)
        # The silver temple locks carry the swept front down over the ears.
        for i in range(5):
            hair.lock([(side * 45, -55, 1854), (side * 94, -80, 1915 - i * 9),
                       (side * 98, -54 + i * 13, 1844), (side * 86, -32 + i * 9, 1763)],
                      11, 15, i == 0, tail=True)
    return hair


def rosette():
    """Two coiled buns wrapped in gold, with curled cheek pieces."""
    hair = Style()
    for side in (-1, 1):
        # parted down the middle, each half drawn into its bun
        strands.pull(hair.groom, 210, strands.onto_skull(np.array((side * .080, .021, 1.872))), .020,
                     lambda q, side=side: q[:, 0] * side > .006, row=strands.parting(side))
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
    return hair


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
    # The front edge: small locks all along the hairline, from temple to temple, swept up into the wave.
    edge = strands.rim(180, lambda q: strands.hairline(q) > .6)[0] * 1000
    edge = edge[(edge[:, 1] < -8) & (edge[:, 2] > 1828)]
    for k, (x, y, z) in enumerate(edge[np.argsort(edge[:, 0])][::2]):
        rise = 1 - .45 * (abs(x) / 80) ** 2
        streak = -44 < x < -27
        hair.groom.lock([(x, y, z), (x * 1.20, y - 62 * rise, z + 34 * rise), (x * 1.22, y - 30 * rise, z + 92 * rise),
                         (x * 1.02 + 6, y + 34, z + 62 * rise)], 8, 10, streak, old=False, loose=.15)
    strands.comb_sides(hair.groom, 330, top=1.915)
    return hair


def crucible():
    """Cornrows into a high spray of twisted copper ropes."""
    hair = Style(41)
    knot = np.array((0, .046, 1.905))
    # Plaits all round the hairline, drawn together under the bronze cuff at the crown.
    for i in range(17):
        a = radians(-150 + 300 * i / 16)
        z = 1.858 - .070 * abs(sin(a / 2)) ** 1.6
        hair.groom.plait(strands.over((.09 * sin(a), .008 - .10 * cos(a), z), knot, 24, .003),
                         np.interp(np.linspace(0, 1, 24), (0, .15, .85, 1), (.0035, .0062, .0052, .0030)), streak=float(i % 5 == 2), loose=0)
    hair.band((0, 42, 1908), 34, 34, 22, METAL)
    t = np.linspace(0, 1, 30)
    for i in range(16):
        a = tau * i / 16
        x, y = cos(a), sin(a)
        r = 12 + 104 * t
        line = np.stack([r * x, 42 + r * y + 88 * t, 1893 + 118 * np.sin(t * pi) - (78 + 56 * cos(4 * a)) * t * t], 1)
        ahead = strands.unit(np.gradient(line, axis=0))
        across = strands.unit(np.cross(ahead, (x, y, .3)))
        up = np.cross(across, ahead)
        twist = 11 * pi * t[:, None] + np.array((0, pi)).reshape(2, 1, 1) + a
        ropes = line + 4.4 * (np.cos(twist) * across + np.sin(twist) * up) * (1 - .55 * t[:, None] ** 6)
        hair.groom.tubes(strands.onto_skull(ropes * .001), .0056 * (1 - .75 * t ** 9), .5 + .12 * sin(5 * i), float(i % 4 == 1), 8, .9)
        # a few loose hairs at the end of each rope
        hair.lock([line[-4], line[-3], line[-2] - (0, 0, 6), line[-1] - (0, 0, 26)], 5, 5, i % 4 == 1)
    return hair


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
    return hair


def eclipse():
    """A pair of ridged crescents cradling a faceted jewel on the forehead."""
    crown = Style()
    crown.headband(1842, 13, JEWEL, 4, 5)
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
    return crown


STYLES = {f.__name__: f for f in (tempest, dynamo, flare, visor, headguard, gambit, breaker, riot, eclipse, stringy, raven,
                                  rosette, hotrod, crucible, glacier)}
LOCKS = {name: (lambda make=make: make().groom) for name, make in STYLES.items() if name not in ("visor", "headguard", "eclipse")}


def build():
    return [ob for ob in (make().object(name) for name, make in STYLES.items()) if ob]
