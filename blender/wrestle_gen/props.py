"""Ringside props: a steel folding chair and a folding table with pre-broken pieces."""
import math

from mathutils import Matrix, Vector

from .ring import _Builder, _MATS

_MATS.update({
    "chair_metal": dict(color=(0.62, 0.64, 0.68), rough=0.28, metal=1.0),
    "chair_seat": dict(color=(0.42, 0.44, 0.5), rough=0.45, metal=0.5),
    "chair_rubber": dict(color=(0.02, 0.02, 0.02), rough=0.8),
    "table_top": dict(color=(0.72, 0.58, 0.4), rough=0.65),
    "table_edge": dict(color=(0.3, 0.21, 0.13), rough=0.7),
    "table_break": dict(color=(0.86, 0.76, 0.58), rough=0.9),
    "table_legs": dict(color=(0.2, 0.2, 0.22), rough=0.4, metal=1.0),
})

TABLE_W, TABLE_D, TABLE_H, TOP_T = 1.8, 0.75, 0.74, 0.035
LEG_X, LEG_Y = 0.7, 0.3          # where the table's legs stand


def build_chair():
    """Origin at the floor under the chair's centre; seat faces -Y (forward).

    A tubular frame: each front leg runs up through the seat hinge to the top of the back, each
    rear leg crosses it under the seat, and a hoop joins the two sides over the backrest.
    """
    b = _Builder("chair")
    seat_h, half, tube = 0.46, 0.2, 0.011
    for sx in (-1, 1):
        x = sx * half
        # front leg -> back upright, with the hoop over the top
        b.pipe("chair_metal", [(x, -0.2, 0.012), (x, 0.13, seat_h + 0.01), (x, 0.2, 0.84)], tube)
        # rear leg, set just inside the front one
        xr = sx * (half - 0.026)
        b.pipe("chair_metal", [(xr, 0.23, 0.012), (xr, -0.12, seat_h - 0.03)], tube)
        b.tube("chair_metal", (x - sx * 0.004, 0.03, seat_h - 0.105), (xr + sx * 0.004, 0.03, seat_h - 0.105), 0.007,
               segments=8)
        for y, xx in ((-0.2, x), (0.23, xr)):
            b.cylinder("chair_rubber", (xx, y, 0.0), 0.022, 0.015, segments=10)
    # hoop over the backrest: the two uprights bend into a top bar
    top = [(-half, 0.2, 0.84), (-half + 0.03, 0.208, 0.885), (-half + 0.07, 0.212, 0.9), (half - 0.07, 0.212, 0.9),
           (half - 0.03, 0.208, 0.885), (half, 0.2, 0.84)]
    b.pipe("chair_metal", top, tube)
    # stretchers between the legs
    b.tube("chair_metal", (-half, -0.13, 0.14), (half, -0.13, 0.14), 0.008, segments=8)
    b.tube("chair_metal", (-half + 0.026, 0.165, 0.11), (half - 0.026, 0.165, 0.11), 0.008, segments=8)
    # seat pan with a rolled front edge, and the back panel leaning with the uprights
    b.box("chair_seat", (0, -0.02, seat_h), (2 * half - 0.03, 0.37, 0.022), bevel=0.01, segments=2)
    b.tube("chair_seat", (-half + 0.03, -0.2, seat_h - 0.004), (half - 0.03, -0.2, seat_h - 0.004), 0.012, segments=8)
    lean = math.atan2(0.07, 0.38)
    back = Matrix.Rotation(-lean, 4, "X")
    b.box("chair_seat", (0, 0.178, 0.74), (2 * half - 0.024, 0.016, 0.2), basis=back, bevel=0.007, segments=2)
    return b.finish()


def _top_outlines():
    """The table top as a 3 x 2 grid of slabs with jagged breaks between them: outlines of
    (x, y) points, counter-clockwise. Neighbours share the points of the break between them."""
    xs = [-TABLE_W / 2, -0.28, 0.33, TABLE_W / 2]
    ys = [-TABLE_D / 2, 0.04, TABLE_D / 2]
    # grid nodes, the inner ones knocked off the straight lines
    node = {(i, j): Vector((xs[i] + (0.05 if (i, j) == (1, 1) else -0.04 if (i, j) == (2, 1) else 0.0), ys[j]))
            for i in range(4) for j in range(3)}

    def edge(a, b):
        """Points from node a to node b; inner edges zig-zag."""
        pa, pb = node[a], node[b]
        boundary = (a[0] == b[0] and a[0] in (0, 3)) or (a[1] == b[1] and a[1] in (0, 2))
        if boundary:
            return [pa]
        lo, hi = (a, b) if a < b else (b, a)
        d = node[hi] - node[lo]
        n = Vector((-d.y, d.x)).normalized()
        seed = lo[0] * 7 + lo[1] * 3 + hi[0] * 5 + hi[1]
        pts = [node[lo] + d * t + n * (0.028 * (1 if (seed + k) % 2 else -1) * (0.6 + 0.4 * ((seed * 3 + k) % 3) / 2))
               for k, t in enumerate((0.22, 0.45, 0.7))]
        return [pa] + (pts if lo == a else pts[::-1])

    out = []
    for i in range(3):
        for j in range(2):
            corners = [(i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1)]
            pts = []
            for a, b in zip(corners, corners[1:] + corners[:1]):
                pts += edge(a, b)
            out.append([(p.x, p.y) for p in pts])
    return out


def _leg_frame(b, sx):
    """One folding leg assembly: a U of tube under the end of the table, feet, and the brace
    that locks it open."""
    x = sx * LEG_X
    top = TABLE_H - TOP_T / 2 - 0.012
    b.pipe("table_legs", [(x, -LEG_Y, 0.01), (x, -LEG_Y, top), (x, LEG_Y, top), (x, LEG_Y, 0.01)], 0.013)
    b.tube("table_legs", (x, -LEG_Y, 0.2), (x, LEG_Y, 0.2), 0.01, segments=8)
    for sy in (-1, 1):
        b.cylinder("chair_rubber", (x, sy * LEG_Y, 0.0), 0.02, 0.017, segments=10)
    b.pipe("table_legs", [(x, 0.0, 0.2), (x - sx * 0.3, 0.0, top)], 0.008, segments=8)


def build_table():
    """Intact table plus 'table_piece_N' fragments laid out in the same place."""
    objs = []
    flat = Matrix.Identity(4)
    z0 = TABLE_H - TOP_T / 2
    t = _Builder("table")
    t.box("table_top", (0, 0, TABLE_H), (TABLE_W - 0.012, TABLE_D - 0.012, TOP_T), bevel=0.006, segments=2)
    # edge banding and the steel rails under the top
    t.box("table_edge", (0, 0, TABLE_H - 0.002), (TABLE_W, TABLE_D, TOP_T - 0.012), bevel=0.008, segments=2)
    for sy in (-1, 1):
        t.box("table_legs", (0, sy * (TABLE_D / 2 - 0.06), z0 - 0.02), (TABLE_W - 0.2, 0.03, 0.03))
    for sx in (-1, 1):
        _leg_frame(t, sx)
    objs.append(t.finish())

    # fragments: the top snaps into six jagged slabs, and the two leg assemblies come away
    n = 0
    for outline in _top_outlines():
        p = _Builder(f"table_piece_{n}")
        p.prism("table_top", outline, (0, 0, z0), flat, TOP_T)
        # pale splintered wood shows on the underside
        p.prism("table_break", [(x * 0.985, y * 0.985) for x, y in outline], (0, 0, z0 - 0.004), flat, 0.004)
        objs.append(p.finish())
        n += 1
    for sx in (-1, 1):
        p = _Builder(f"table_piece_{n}")
        _leg_frame(p, sx)
        objs.append(p.finish())
        n += 1
    # each piece pivots around its own centre so physics spins it naturally
    for ob in objs[1:]:
        _origin_to_center(ob)
    return objs


def _origin_to_center(ob):
    me = ob.data
    if not me.vertices:
        return
    centre = sum((v.co for v in me.vertices), Vector()) / len(me.vertices)
    for v in me.vertices:
        v.co -= centre
    ob.location = centre


def build_props():
    return [build_chair()] + build_table()
