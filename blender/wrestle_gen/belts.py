"""Slamquake championship belts. Work in millimetres on the unrolled strap.
A single surface per belt carries finish IDs and leather coordinates in vertex colour.
"""
from math import ceil, cos, pi, sin, tau

import bpy

from .solids import star

LEATHER, WELT, THREAD, GOLD, RECESS, ENAMEL, GEM, GLINT, INK = range(9)
R = 165
HALF = pi * R


def oval(x, y, w, h, n=48):
    return [(x + w * cos(tau*i/n), y + h * sin(tau*i/n)) for i in range(n)]


def height(x):
    """Wide at the centre shield, narrower at the hip plates and rear fastening."""
    return 41 + 47 * max(0, 1 - (x/152)**2)**2 + 10 * max(0, 1 - (x/270)**2)


class Belt:
    def __init__(self):
        self.vertices = []
        self.faces = []
        self.colors = []

    def point(self, finish, x, y, d):
        a = x / R
        self.vertices.append(((166+d)*sin(a)*.001, -(129+d)*cos(a)*.001, y*.001))
        self.colors.append((.5 + x/(2.4*HALF), .5 + y/210, finish/8, 1))
        return len(self.vertices)-1

    def strip(self, finish, first, second):
        """Bezel or closed welt between two contours, wound counterclockwise."""
        lo, hi = [[self.point(finish, *p) for p in contour] for contour in (first, second)]
        for i in range(len(lo)):
            self.faces.append((lo[i-1], lo[i], hi[i], hi[i-1]))

    def plate(self, outline, depth, finish, bevel=0, centre=None, peak=0):
        # Concentric rings keep even broad faces curved around the waist.
        cx, cy = centre or tuple(sum(v)/len(v) for v in zip(*outline))
        # A long straight edge in the pattern becomes an arc after rolling.
        if not peak:
            samples = []
            for i, (x, y) in enumerate(outline):
                u, v = outline[i-1]
                steps = max(1, ceil(abs(x-u)/16))
                samples.extend((u+(x-u)*j/steps, v+(y-v)*j/steps) for j in range(steps))
            outline = samples

        def ring(scale, z):
            return [(cx + (x-cx)*scale, cy + (y-cy)*scale, z) for x, y in outline]
        if bevel:
            self.strip(finish, ring(1, depth-bevel), ring(.94, depth))
        scale = .94 if bevel else 1
        if not peak:
            steps = ceil(max(abs(x-cx) for x, y in outline)/14)
            for k in range(steps-1, 0, -1):
                self.strip(finish, ring(scale, depth), ring(k/steps, depth))
                scale = k/steps
        mid = self.point(finish, cx, cy, depth+peak)
        row = [self.point(finish, *p) for p in ring(scale, depth)]
        for i in range(len(row)):
            self.faces.append((mid, row[i-1], row[i]))

    def stud(self, x, y, r, d, finish=GOLD):
        self.plate(oval(x, y, r, r, 8), d, finish, 1.2, peak=1)

    def strap(self):
        # Rounded edges and a double row of individual saddle stitches.
        def contour(side, inset, d):
            return [(x, side*(height(x)-inset), d) for x in
                    [side*HALF*(i/96-1) for i in range(192)]]
        for side in (-1, 1):
            for a, b, mat in [((3, -7), (0, 0), LEATHER), ((0, 0), (2, 3), WELT),
                              ((2, 3), (4, 2), WELT), ((4, 2), (9, 2), LEATHER)]:
                self.strip(mat, contour(side, *b), contour(side, *a))
            for i in range(132):
                x = HALF*(i/66-1)
                line = [(t, side*(height(t)-7)) for t in (x, x+4.8)]
                self.plate([*line, *((u, v+1.25) for u, v in reversed(line))], 2.5, THREAD)
        for d, sign in [(2, 1), (-7, -1)]:
            row = contour(sign, 9 if d > 0 else 3, d)
            # Sample the bend at the hip instead of spanning it with a chord.
            prev = [(x, -y, z) for x, y, z in row]
            for fraction in (-.5, 0, .5, 1):
                line = [(x, fraction*y, z) for x, y, z in row]
                self.strip(LEATHER, prev, line)
                prev = line
        # Overlapping back tab with a rolled edge. Cross the angle seam
        # using continuous coordinates, then fasten the tab with paired snaps.
        # Use vertical seams on the broad flat section so it follows the
        # back without skinny triangles radiating out from the centre.
        prev = None
        for i in range(-11, 12):
            x = HALF + i*9
            h = 36 - 9*max(0, abs(i)-10)
            row = [self.point(LEATHER, x, y, d if abs(i) < 11 else 2) for y, d in
                   [(-h, 2), (3-h, 6), (h-3, 6), (h, 2)]]
            if prev:
                for j in range(3):
                    self.faces.append((prev[j], row[j], row[j+1], prev[j+1]))
            prev = row
        for side in (-1, 1):
            for x in (285, 315, 345, 375, 405, 435, 465, 495):
                for y in (-18, 18):
                    d = 4 if x < 435 else 8
                    self.stud(x*side, y, 6, d)
                    self.plate(oval(x*side, y, 3.4, 3.4, 8), d+1.2, RECESS if x < 435 else GLINT)

    def star(self, x, y, radius, depth):
        for r, z, finish in [(radius, depth, RECESS), (radius*.86, depth+1, GLINT)]:
            self.plate([(x+u, y+v) for u, v in star(r, r*.47)], z, finish, centre=(x, y), peak=r*.17)

    def lettering(self, text, y, width, depth):
        # Convert Blender's built-in type to faces, including the counters of the letters.
        curve = bpy.data.curves.new('inscription', 'FONT')
        curve.body = text
        curve.align_x = 'CENTER'
        curve.align_y = 'CENTER'
        curve.space_character = 1.1
        curve.resolution_u = 3
        ob = bpy.data.objects.new('inscription', curve)
        bpy.context.scene.collection.objects.link(ob)
        bpy.context.view_layer.update()
        mesh = ob.to_mesh()
        coords = [v.co for v in mesh.vertices]
        scale = width/(max(v.x for v in coords)-min(v.x for v in coords))
        mid = (min(v.y for v in coords)+max(v.y for v in coords))*.5
        pts = [self.point(GLINT, v.x*scale, y+(v.y-mid)*scale, depth) for v in coords]
        for poly in mesh.polygons:
            self.faces.append(tuple(pts[i] for i in poly.vertices))
        ob.to_mesh_clear()
        bpy.data.objects.remove(ob, do_unlink=True)
        bpy.data.curves.remove(curve)

    def design(self, tag):
        self.strap()
        for side in (-1, 1):
            for x, size in [(155, 35), (232, 26)]:
                cx = x*side
                for r, d, mat in [(1, 7, GOLD), (.89, 8, RECESS), (.8, 9, GOLD), (.68, 10, ENAMEL)]:
                    self.plate(oval(cx, 0, r*size, r*size*1.21, 8 if tag else 24), d, mat, 4 if r == 1 else 1)
                self.star(cx, 0, size*.64, 11)
                for sy in (-1, 1):
                    self.stud(cx, sy*size, 2.4, 10)
            for x in (112, 198, 268):
                for sy in (-1, 1):
                    self.stud(side*x, sy*28, 3.3, 4)

        # Scalloped World shield and stepped tag octagon.
        half = ([(0, -84), (53, -74), (74, -52), (109, -38), (109, 38),
                 (74, 52), (53, 74), (0, 84)] if tag else
                [(0, -90), (48, -74), (73, -44), (110, -34), (117, 0), (110, 34),
                 (72, 46), (54, 73), (0, 89)])
        outline = half + [(-x, y) for x, y in reversed(half[1:-1])]
        for r, d, mat, bevel in [(1, 8, GOLD, 6), (.92, 8.5, RECESS, 0), (.89, 10, GLINT, 1.6),
                                 (.85, 10.4, GOLD, 0)]:
            self.plate([(x*r, y*r) for x, y in outline], d, mat, bevel, (0, 0))
        # Cut radial V grooves in the annulus behind the centre medallion.
        for i in range(40):
            a = i*tau/40
            for t, u, start, end, mat in [(-.05, 0, 12.8, 10.6, RECESS), (0, .05, 10.6, 12.8, GOLD),
                                          (.05, tau/40-.05, 12.8, 12.8, GOLD)]:
                inner = 44 if not tag else 44 + 11*cos(a)**2
                outer = inner + 9
                pts = [(r*cos(a+b), r*sin(a+b), z) for r, b, z in
                       [(inner, t, start), (outer, t, start), (outer, u, end), (inner, u, end)]]
                self.faces.append(tuple(self.point(mat, *p) for p in pts))
        for side in (-1, 1):
            for j in range(-3, 4):
                x, y = 99 - abs(j)*5, j*9
                points = [(45, y*.78-2), (x, y-3), (x+3, y+3), (44, y*.78+2)]
                self.plate([(side*u, v) for u, v in points[::side]], 11.5, RECESS)
            cx = side*79
            self.plate(oval(cx, 0, 15, 19, 8), 14, GLINT, 3)
            self.plate(oval(cx, 0, 11, 15, 8), 15, GEM, 1, peak=5)
            for sy in (-1, 1):
                self.stud(side*96, sy*22, 3.2, 11)
                self.stud(side*54, sy*45, 3.2, 11)
        for r, d, mat in [(48, 14, GOLD), (45, 15, RECESS), (42, 16, GLINT), (39, 17, ENAMEL)]:
            self.plate(oval(0, 0, r*(1.29 if tag else 1), r), d, mat, 3 if d == 14 else 1)
        if tag:
            for side in (-1, 1):
                self.star(22*side, 0, 22, 18)
        else:
            # Meridians and parallels cut across the blue enamel globe.
            for rx in (16, 29):
                self.strip(GOLD, [(x, y, 17.8) for x, y in oval(0, 0, rx, 37)],
                           [(x, y, 17.8) for x, y in oval(0, 0, rx-1.4, 35)])
            for y in (-17, 0, 17):
                self.plate(oval(0, y, 36 if y == 0 else 32, 1, 12), 17.8, GOLD)
            self.star(0, 0, 33, 18)
        for y, text, width in [(55, "TAG TEAM" if tag else "WORLD", 67 if tag else 55), (-55, "CHAMPION", 74)]:
            for w, h, d, mat in [(49, 12, 15, GOLD), (46, 9, 16, INK)]:
                self.plate([(-w, y), (4-w, y-h), (w-4, y-h), (w, y), (w-4, y+h), (4-w, y+h)],
                           d, mat, 5 if mat == GOLD else 1)
            self.lettering(text, y, width, 17.2)
            self.stud(0, 74 if y > 0 else -74, 4, 12, GEM)

    def mesh(self, name):
        mesh = bpy.data.meshes.new(name)
        mesh.from_pydata(self.vertices, [], self.faces)
        colors = mesh.color_attributes.new(name='finish', type='FLOAT_COLOR', domain='POINT')
        for v, rgba in zip(colors.data, self.colors):
            v.color = rgba
        ob = bpy.data.objects.new(name, mesh)
        bpy.context.scene.collection.objects.link(ob)
        return ob


def build():
    objects = []
    for tag in (False, True):
        belt = Belt()
        belt.design(tag)
        objects.append(belt.mesh('tag_title' if tag else 'world_title'))
    return objects
