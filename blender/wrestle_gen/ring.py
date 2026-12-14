"""Ring and ringside geometry: canvas, apron, posts, turnbuckles, steps, floor mats,
barricade and arena floor. Ropes are dynamic and built in Godot (game/ring/ring_ropes.gd).

Everything is plain geometry with flat materials (no textures): lettering is a block font
built from boxes, logos are polygons.
"""
import json
import math

import bmesh
import bpy
from mathutils import Matrix, Vector

from .util import ROOT


def load_spec():
    with open(ROOT / "game/data/ring_spec.json") as f:
        return json.load(f)


_MATS = {
    "canvas":      dict(color=(0.62, 0.62, 0.61), rough=0.9),
    "canvas_logo": dict(color=(0.85, 0.07, 0.5), rough=0.85),
    "canvas_ring": dict(color=(0.05, 0.55, 0.75), rough=0.85),
    "apron":       dict(color=(0.035, 0.035, 0.05), rough=0.75),
    "apron_trim":  dict(color=(0.9, 0.1, 0.55), rough=0.5, emit=(1.0, 0.12, 0.6), emit_strength=0.8),
    "apron_logo":  dict(color=(0.95, 0.95, 0.97), rough=0.6),
    "apron_accent": dict(color=(0.0, 0.75, 0.9), rough=0.5),
    "post":        dict(color=(0.75, 0.76, 0.8), rough=0.25, metal=1.0),
    "steel_dark":  dict(color=(0.22, 0.23, 0.26), rough=0.4, metal=1.0),
    "pad":         dict(color=(0.75, 0.05, 0.45), rough=0.45),
    "pad_logo":    dict(color=(0.95, 0.95, 0.97), rough=0.5),
    "steps":       dict(color=(0.55, 0.56, 0.6), rough=0.35, metal=1.0),
    "steps_tread": dict(color=(0.3, 0.31, 0.34), rough=0.55, metal=1.0),
    "floor_mat":   dict(color=(0.07, 0.1, 0.3), rough=0.8),
    "floor_seam":  dict(color=(0.02, 0.025, 0.06), rough=0.9),
    "barricade":   dict(color=(0.04, 0.04, 0.05), rough=0.6),
    "barricade_pad": dict(color=(0.1, 0.55, 0.85), rough=0.5),
    "barricade_frame": dict(color=(0.3, 0.31, 0.34), rough=0.4, metal=1.0),
    "arena_floor": dict(color=(0.035, 0.035, 0.04), rough=0.9),
}

# 5x7 block letters for signage.
GLYPHS = {
    "S": (".####", "#....", "#....", ".###.", "....#", "....#", "####."),
    "L": ("#....", "#....", "#....", "#....", "#....", "#....", "#####"),
    "A": (".###.", "#...#", "#...#", "#####", "#...#", "#...#", "#...#"),
    "M": ("#...#", "##.##", "#.#.#", "#.#.#", "#...#", "#...#", "#...#"),
    "Q": (".###.", "#...#", "#...#", "#...#", "#.#.#", "#..#.", ".##.#"),
    "U": ("#...#", "#...#", "#...#", "#...#", "#...#", "#...#", ".###."),
    "K": ("#...#", "#..#.", "#.#..", "##...", "#.#..", "#..#.", "#...#"),
    "E": ("#####", "#....", "#....", "####.", "#....", "#....", "#####"),
    "!": ("..#..", "..#..", "..#..", "..#..", "..#..", ".....", "..#.."),
    " ": (".....",) * 7,
}


def _mat(name):
    mat = bpy.data.materials.get(name)
    if mat:
        return mat
    spec = _MATS[name]
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = (*spec["color"], 1)
    bsdf.inputs["Roughness"].default_value = spec["rough"]
    bsdf.inputs["Metallic"].default_value = spec.get("metal", 0.0)
    if "emit" in spec:
        bsdf.inputs["Emission Color"].default_value = (*spec["emit"], 1)
        bsdf.inputs["Emission Strength"].default_value = spec.get("emit_strength", 1.0)
    return mat


def _basis(x, up=(0, 0, 1)):
    """Rotation whose local x axis points along `x`, with local z as close to `up` as it can be."""
    x = Vector(x).normalized()
    up = Vector(up)
    if abs(x.dot(up)) > 0.999:
        up = Vector((0, 1, 0))
    y = up.cross(x).normalized()
    z = x.cross(y)
    return Matrix((x, y, z)).transposed().to_4x4()


class _Builder:
    """Accumulates boxes, tubes and flat shapes per material into one mesh object."""

    def __init__(self, name):
        self.name = name
        self.bm = bmesh.new()
        self.mats = []

    def _mat_index(self, mat):
        if mat not in self.mats:
            self.mats.append(mat)
        return self.mats.index(mat)

    def _tag(self, geom, mat, bevel=0.0, segments=3):
        faces = [g for g in geom if isinstance(g, bmesh.types.BMFace)]
        idx = self._mat_index(mat)
        for f in faces:
            f.material_index = idx
        if bevel > 0:
            edges = list(dict.fromkeys(e for f in faces for e in f.edges))
            res = bmesh.ops.bevel(self.bm, geom=edges, offset=bevel, segments=segments, affect="EDGES",
                                  profile=0.5)
            for f in res["faces"]:      # the new faces would otherwise take the first material
                f.material_index = idx

    def _faces_of(self, verts):
        return list(dict.fromkeys(f for v in verts for f in v.link_faces))

    def box(self, mat, center, size, rot_z=0.0, bevel=0.0, basis=None, segments=3):
        """A box; `basis` (a rotation matrix) replaces the turn about z."""
        rot = basis if basis is not None else Matrix.Rotation(rot_z, 4, "Z")
        m = Matrix.Translation(center) @ rot @ Matrix.Diagonal((*size, 1))
        res = bmesh.ops.create_cube(self.bm, size=1.0, matrix=m)
        self._tag(self._faces_of(res["verts"]), mat, bevel, segments)

    # Round caps are triangle fans, not n-gons: Blender triangulates a regular n-gon differently
    # from run to run, which would make the exported file churn.
    def cylinder(self, mat, base, height, radius, segments=20, radius2=None):
        m = Matrix.Translation(Vector(base) + Vector((0, 0, height / 2)))
        res = bmesh.ops.create_cone(self.bm, cap_ends=True, cap_tris=True, segments=segments, radius1=radius,
                                    radius2=radius if radius2 is None else radius2, depth=height, matrix=m)
        self._tag(self._faces_of(res["verts"]), mat)

    def tube(self, mat, a, b, radius, segments=12, radius2=None):
        """A capped cylinder from a to b."""
        a, b = Vector(a), Vector(b)
        m = Matrix.Translation((a + b) / 2) @ _basis(b - a) @ Matrix.Rotation(math.pi / 2, 4, "Y")
        res = bmesh.ops.create_cone(self.bm, cap_ends=True, cap_tris=True, segments=segments, radius1=radius,
                                    radius2=radius if radius2 is None else radius2, depth=(b - a).length, matrix=m)
        self._tag(self._faces_of(res["verts"]), mat)

    def pipe(self, mat, points, radius, segments=10):
        """Tubes through a run of points, with a ball at each bend."""
        for a, b in zip(points, points[1:]):
            self.tube(mat, a, b, radius, segments)
        for p in points[1:-1]:
            self.ball(mat, p, radius, segments)

    def ball(self, mat, center, radius, segments=12):
        res = bmesh.ops.create_uvsphere(self.bm, u_segments=segments, v_segments=max(4, segments // 2),
                                        radius=radius, matrix=Matrix.Translation(center))
        self._tag(self._faces_of(res["verts"]), mat)

    def polygon(self, mat, points, flip=False):
        """A flat face through `points` (counter-clockwise seen from its front)."""
        verts = [self.bm.verts.new(p) for p in (reversed(points) if flip else points)]
        face = self.bm.faces.new(verts)
        face.material_index = self._mat_index(mat)
        return face

    def prism(self, mat, outline, origin, basis, depth, bevel=0.0):
        """`outline` (2D points, counter-clockwise) in the local xy plane of `basis` at `origin`,
        extruded `depth` along local z."""
        m = Matrix.Translation(origin) @ basis
        lo = [self.bm.verts.new(m @ Vector((x, y, 0.0))) for x, y in outline]
        hi = [self.bm.verts.new(m @ Vector((x, y, depth))) for x, y in outline]
        faces = [self.bm.faces.new(list(reversed(lo))), self.bm.faces.new(hi)]
        n = len(outline)
        for i in range(n):
            j = (i + 1) % n
            faces.append(self.bm.faces.new((lo[i], lo[j], hi[j], hi[i])))
        self._tag(faces, mat, bevel)

    def text(self, mat, string, center, right, up, height, depth=0.01, slant=0.12):
        """Block lettering centred on `center`, running along `right`, `height` tall and standing
        `depth` out of the surface it lies on."""
        right, up = Vector(right).normalized(), Vector(up).normalized()
        normal = right.cross(up)
        px = height / 7.0
        advance = 6.0 * px
        width = advance * len(string) - px
        basis = Matrix((right, up, normal)).transposed().to_4x4()
        for i, ch in enumerate(string):
            rows = GLYPHS[ch]
            for r, row in enumerate(rows):
                c = 0
                while c < 5:
                    if row[c] != "#":
                        c += 1
                        continue
                    run = c
                    while run < 5 and row[run] == "#":
                        run += 1
                    y = (3.0 - r) * px
                    x = -width / 2 + i * advance + (c + run) / 2 * px + slant * y
                    self.box(mat, Vector(center) + right * x + up * y + normal * (depth / 2),
                             ((run - c) * px, px, depth), basis=basis)
                    c = run

    def finish(self, smooth_angle=math.radians(35)):
        me = bpy.data.meshes.new(self.name)
        self.bm.to_mesh(me)
        self.bm.free()
        for m in self.mats:
            me.materials.append(_mat(m))
        ob = bpy.data.objects.new(self.name, me)
        bpy.context.scene.collection.objects.link(ob)
        for p in me.polygons:
            p.use_smooth = True
        me.set_sharp_from_angle(angle=smooth_angle)
        return ob


def _star(r_out, r_in, points=5, turn=0.0):
    out = []
    for i in range(points * 2):
        a = turn + math.pi / 2 + i * math.pi / points
        r = r_out if i % 2 == 0 else r_in
        out.append((r * math.cos(a), r * math.sin(a)))
    return out


def _canvas_logo(b, z):
    """A star in a ring, painted on the middle of the canvas."""
    star = _star(0.95, 0.4)
    for i in range(len(star)):          # a fan of triangles: the star is not convex
        (x0, y0), (x1, y1) = star[i], star[(i + 1) % len(star)]
        b.polygon("canvas_logo", [(0, 0, z), (x0, y0, z), (x1, y1, z)])
    n = 72
    for r0, r1, mat in ((1.28, 1.42, "canvas_ring"), (1.5, 1.54, "canvas_logo")):
        for i in range(n):
            a0, a1 = i * math.tau / n, (i + 1) * math.tau / n
            b.polygon(mat, [(r0 * math.cos(a0), r0 * math.sin(a0), z), (r1 * math.cos(a0), r1 * math.sin(a0), z),
                            (r1 * math.cos(a1), r1 * math.sin(a1), z), (r0 * math.cos(a1), r0 * math.sin(a1), z)])


def _apron(b, s):
    """The skirt under the canvas: fabric panels between seams, lettering and chevrons on each side."""
    ch, mh, ct = s["canvas_half"], s["mat_height"], s["canvas_thickness"]
    top = mh - ct
    half = ch - 0.03
    b.box("apron", (0, 0, top / 2), (2 * half, 2 * half, top))
    b.box("apron_trim", (0, 0, top - 0.035), (2 * half + 0.012, 2 * half + 0.012, 0.05))
    b.box("steel_dark", (0, 0, 0.04), (2 * half + 0.016, 2 * half + 0.016, 0.08))
    for side in range(4):
        ang = side * math.pi / 2
        right = Vector((math.cos(ang), math.sin(ang), 0))
        out = Vector((math.sin(ang), -math.cos(ang), 0))
        face = out * half
        up = Vector((0, 0, 1))
        mid = (0.08 + top - 0.06) / 2
        b.text("apron_logo", "SLAMQUAKE!", face + up * mid, right, up, 0.42, depth=0.012)
        basis = Matrix((right, up, out)).transposed().to_4x4()
        for sx in (-1, 1):
            # seams between the fabric panels
            for x in (1.78, 2.9):
                b.box("steel_dark", face + right * (sx * x) + up * (top / 2 + 0.02) + out * 0.003,
                      (0.012, top - 0.2, 0.008), basis=basis)
            # three chevrons pointing at the lettering
            for k in range(3):
                x0 = sx * (2.06 + 0.24 * k)
                tip = -sx * 0.16
                pts = [(x0, -0.3), (x0 + sx * 0.11, -0.3), (x0 + sx * 0.11 + tip, 0.0), (x0 + sx * 0.11, 0.3),
                       (x0, 0.3), (x0 + tip, 0.0)]
                if sx < 0:
                    pts.reverse()
                b.prism("apron_accent" if k != 1 else "apron_trim", pts, face + up * mid, basis, 0.01)


def _corner(b, s, sx, sy):
    """A ring post with its base plate and cap, and three padded turnbuckles."""
    ph, mh = s["post_half"], s["mat_height"]
    r = s["post_radius"]
    top = mh + s["post_top"]
    post = Vector((sx * ph, sy * ph, 0))
    inward = Vector((-sx, -sy, 0)).normalized()
    across = Vector((-inward.y, inward.x, 0))
    rot = math.atan2(inward.y, inward.x) + math.pi / 2
    b.box("steel_dark", post + Vector((0, 0, 0.015)), (0.34, 0.34, 0.03), rot_z=rot, bevel=0.006, segments=1)
    for dx in (-1, 1):
        for dy in (-1, 1):
            b.cylinder("post", post + across * (0.12 * dx) + inward * (0.12 * dy) + Vector((0, 0, 0.03)),
                       0.018, 0.016, segments=6)
    b.cylinder("steel_dark", post + Vector((0, 0, 0.03)), 0.12, r + 0.018, segments=20)
    b.cylinder("post", post, top, r, segments=24)
    b.cylinder("steel_dark", post + Vector((0, 0, top)), 0.03, r + 0.012, segments=24)
    b.ball("post", post + Vector((0, 0, top + 0.03)), r * 0.9, segments=16)
    pw, pd, phh = s["pad_size"]
    for h in s["rope_heights"]:
        z = mh + h
        c = post + inward * s["pad_inset"] + Vector((0, 0, z))
        # collar on the post, the turnbuckle's barrel and hooks, and the ring the ropes tie to
        b.cylinder("steel_dark", post + Vector((0, 0, z - 0.035)), 0.07, r + 0.012, segments=20)
        b.tube("post", post + Vector((0, 0, z)) + inward * r, c + inward * 0.02, 0.016, segments=10)
        b.tube("steel_dark", post + Vector((0, 0, z)) + inward * (r + 0.015), post + Vector((0, 0, z)) + inward * 0.11,
               0.026, segments=10)
        # pad: a soft block wrapped round the turnbuckle, facing the middle of the ring
        b.box("pad", c + inward * 0.015, (pw + 0.04, pd, phh + 0.035), rot_z=rot, bevel=0.05, segments=4)
        # stitched band round its middle and a star on its face
        b.box("pad_logo", c + inward * 0.015, (pw + 0.046, pd * 0.16, phh + 0.041), rot_z=rot, bevel=0.012,
              segments=2)
        face = c + inward * (0.015 + pd / 2 + 0.001)
        basis = Matrix((across, Vector((0, 0, 1)), inward)).transposed().to_4x4()
        star = _star(0.05, 0.021)
        for i in range(len(star)):
            (x0, y0), (x1, y1) = star[i], star[(i + 1) % len(star)]
            b.polygon("pad_logo", [basis @ Vector(p) + face for p in ((0, 0, 0), (x0, y0, 0), (x1, y1, 0))])


def _steps(s):
    """Steel steps on two opposite corners: plate treads with dark grip inserts, closed sides
    with hand slots, standing on a skid frame."""
    b = _Builder("steps")
    ch, ph, mh, sw = s["canvas_half"], s["post_half"], s["mat_height"], s["steps_width"]
    run = 0.36
    for sx in (-1, 1):
        y = -sx * (ph - 0.75)
        out = Vector((sx, 0, 0))
        along = Vector((0, 1, 0))
        up = Vector((0, 0, 1))
        for i in range(3):
            h = mh * (i + 1) / 3
            depth = run * (3 - i)
            x = sx * (ch + depth / 2)
            # each tier is a steel box; the tread on top has a grip insert and a rolled front lip
            b.box("steps", (x, y, h / 2), (depth - 0.004, sw, h), bevel=0.012, segments=2)
            tread_x = sx * (ch + depth - run / 2)
            b.box("steps_tread", (tread_x, y, h + 0.003), (run - 0.07, sw - 0.1, 0.008), bevel=0.003, segments=1)
            for k in range(5):
                b.box("steps", (tread_x - sx * (run / 2 - 0.07) + sx * k * 0.055, y, h + 0.008), (0.012, sw - 0.14, 0.006))
            b.tube("steps", Vector((sx * (ch + depth), y - sw / 2 + 0.01, h - 0.012)),
                   Vector((sx * (ch + depth), y + sw / 2 - 0.01, h - 0.012)), 0.014, segments=8)
            # riser: a recessed dark panel
            b.box("steps_tread", (sx * (ch + depth + 0.001), y, h - mh / 6 - 0.01), (0.006, sw - 0.12, mh / 3 - 0.09))
        for side in (-1, 1):
            # hand slots in the side plates of the bottom tier, framed, and a skid under each side
            face = Vector((sx * (ch + run * 1.5), y + side * (sw / 2 + 0.001), mh / 6))
            basis = Matrix((out, up, along * side)).transposed().to_4x4()
            b.box("steps_tread", face, (0.3, 0.07, 0.004), basis=basis, bevel=0.0015, segments=1)
            b.box("steel_dark", (sx * (ch + run * 1.5), y + side * (sw / 2 - 0.02), 0.012), (run * 3 + 0.03, 0.06, 0.024),
                  bevel=0.006, segments=1)
    return b.finish()


def _floor_mats(b, s):
    """Padded mats round the ring, laid as tiles with dark seams between them."""
    ch, fw = s["canvas_half"], s["floor_mat_width"]
    outer = ch + fw
    b.box("floor_seam", (0, 0, 0.008), (2 * outer, 2 * outer, 0.016))
    n = 6
    tile = 2 * outer / n
    for i in range(n):
        for j in range(n):
            x, y = -outer + (i + 0.5) * tile, -outer + (j + 0.5) * tile
            if max(abs(x), abs(y)) < ch - tile / 2 + 0.01:
                continue                 # under the ring
            b.box("floor_mat", (x, y, 0.018), (tile - 0.012, tile - 0.012, 0.03), bevel=0.008, segments=2)


def _barricade(b, s):
    """Padded crowd barricade round ringside, in sections on steel feet, open at the aisle (+y)."""
    bh, bhalf, aisle = s["barricade_height"], s["barricade_half"], s["aisle_width"]
    runs = []    # (start, end) of each straight run of barricade
    for sx in (-1, 1):
        runs.append((Vector((sx * bhalf, -bhalf, 0)), Vector((sx * bhalf, bhalf, 0))))
    runs.append((Vector((-bhalf, -bhalf, 0)), Vector((bhalf, -bhalf, 0))))
    for sx in (-1, 1):
        runs.append((Vector((sx * aisle / 2, bhalf, 0)), Vector((sx * bhalf, bhalf, 0))))
    for a, c in runs:
        length = (c - a).length
        d = (c - a) / length
        n = max(1, round(length / 2.0))
        seg = length / n
        ang = math.atan2(d.y, d.x)
        normal = Vector((-d.y, d.x, 0))
        for i in range(n):
            m = a + d * (i + 0.5) * seg
            # padded panel between the two faces of a steel frame, a soft rail on top
            b.box("barricade", m + Vector((0, 0, bh / 2 + 0.03)), (seg - 0.03, 0.1, bh - 0.06), rot_z=ang, bevel=0.018,
                  segments=2)
            b.box("barricade_frame", m + Vector((0, 0, 0.04)), (seg - 0.02, 0.07, 0.08), rot_z=ang)
            b.box("barricade_pad", m + Vector((0, 0, bh + 0.035)), (seg - 0.02, 0.17, 0.09), rot_z=ang, bevel=0.035,
                  segments=3)
            for side in (-1, 1):
                b.box("barricade_pad", m + normal * (side * 0.052) + Vector((0, 0, bh * 0.56)), (seg - 0.2, 0.006, 0.05),
                      rot_z=ang)
            for e in (-1, 1):
                foot = m + d * (e * (seg / 2 - 0.12))
                b.box("barricade_frame", foot + Vector((0, 0, 0.012)), (0.08, 0.5, 0.024), rot_z=ang, bevel=0.006,
                      segments=1)
        # a post where runs meet or end
        for p in (a, c):
            b.cylinder("barricade_frame", p, bh + 0.06, 0.045, segments=10)


def build_ring():
    s = load_spec()
    ch, mh = s["canvas_half"], s["mat_height"]
    ct = s["canvas_thickness"]
    objs = []

    ring = _Builder("ring")
    ring.box("canvas", (0, 0, mh - ct / 2), (2 * ch, 2 * ch, ct), bevel=0.035)
    # Keep the bevel and underside rigid. The cloth and both layers of ink
    # need similar vertex spacing so they flex together on a landing.
    top = max(ring.bm.faces, key=lambda f: f.calc_center_median().z)
    bmesh.ops.subdivide_edges(ring.bm, edges=list(top.edges), cuts=95, use_grid_fill=True)
    _canvas_logo(ring, mh + 0.002)
    ink = [e for e in ring.bm.edges if e.link_faces[0].material_index != ring.mats.index("canvas")]
    stars = [e for e in ink if len(e.link_faces[0].verts) == 3]
    arcs = [e for e in ink if len(e.link_faces[0].verts) == 4]
    bmesh.ops.subdivide_edges(ring.bm, edges=stars, cuts=15, use_grid_fill=True)
    bmesh.ops.subdivide_edges(ring.bm, edges=arcs, cuts=2, use_grid_fill=True)
    _apron(ring, s)
    for sx in (-1, 1):
        for sy in (-1, 1):
            _corner(ring, s, sx, sy)
    objs.append(ring.finish())
    objs.append(_steps(s))

    floor = _Builder("ringside")
    _floor_mats(floor, s)
    floor.box("arena_floor", (0, 0, -0.05), (60, 60, 0.1))
    _barricade(floor, s)
    objs.append(floor.finish())
    return objs
