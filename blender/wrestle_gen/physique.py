"""How the shared body varies: build, face and expression, as moves of the cage's vertices.

`base()` is the neutral body and `shapes()` returns every blend shape as positions on the same mesh.
Builds start from human.py's fit with different girths, so muscle and fat sit where the sculpt has
them; the rest are soft pushes and turns of a region, blended out smoothly around it. Coordinates are
the rig's: +x the character's left, -y forward, +z up, metres. The body is symmetric, so most regions
are described on the left side and use |x|.
"""
from functools import cache

import numpy as np

from . import human, rig
from .human import EYE, EYE_RADIUS, normals, smooth

# Face shapes: driven from -1 to +1 in the game (a negative weight runs the change backwards).
FACE = ("face_jaw", "face_chin", "face_nose", "face_brow", "face_cheeks", "face_eyes", "face_lips")
BUILDS = ("heavy", "slim", "muscle", "abdominal_definition", "gut", "fem", "belted")
EXPRESSIONS = ("shout", "blink", "frown", "grimace")
FACE_FLOOR = 1.6                                # the face shapes change nothing below this height
NAVEL = np.array((0.0, -0.140, 1.144))
MOUTH = np.array((0.0, -0.1045, 1.7305))        # where the lips meet, on the centre line
CHIN = np.array((0.0, -0.096, 1.694))
JAW_HINGE = np.array((0.0, -0.004, 1.772))
JAW_DROP = np.radians(17)                       # how far "shout" opens the mouth


def ramp(t):
    t = np.clip(t, 0, 1)
    return t * t * (3 - 2 * t)


def ball(co, centre, radii):
    """1 at a centre falling smoothly to about 0.01 at three radii; both sides at once."""
    p = np.abs(co[:, 0]) - abs(centre[0]), co[:, 1] - centre[1], co[:, 2] - centre[2]
    radii = np.broadcast_to(radii, 3)
    return np.exp(-0.5 * sum((a / r) ** 2 for a, r in zip(p, radii)))


def span(v, lo, hi, soft):
    """1 between lo and hi, fading over `soft` outside."""
    return ramp((v - lo) / soft + 1) * ramp((hi - v) / soft + 1)


def _parts():
    """Share of each vertex that belongs to the head, the hands and the feet: what a build leaves alone."""
    column, w = human.pose_weights()
    def total(*names):
        return sum(w[:, i] for n, i in column.items() if n.split(".")[0] in names)
    fingers = [f"{f}_{i}" for f in human.FINGERS for i in (1, 2, 3)]
    return total("head"), total("hand", *fingers), total("foot", "toe")


# ------------------------------------------------------------------ the neutral body

@cache
def base():
    co = _heroic(human.fitted("male"), 1.0)
    return _seat_lids(co)


@cache
def feminine():
    co = _seat_lids(_heroic(human.fitted("female"), 0.45))
    # held close, as by the sports top or singlet that always goes with it
    x, y, z = np.abs(co[:, 0]), co[:, 1], co[:, 2]
    chest = ramp((0.19 - x) / 0.04) * span(z, 1.28, 1.42, 0.05) * ramp((-y - 0.03) / 0.05)
    out = smooth(co, 26, 0.55 * chest)
    return _bridge(out, -1, 1.27, 1.40, 0.04, 0.007)


def _heroic(co, amount):
    """Wrestler proportions: shoulders that climb to a thick neck, and a clean line where the arm
    meets the ribs."""
    x = np.abs(co[:, 0])
    head, _, _ = _parts()
    traps = ball(co, (0.070, 0.030, 1.605), (0.050, 0.05, 0.042)) * (1 - head)
    out = co.copy()
    out[:, 2] += 0.032 * amount * traps
    out[:, 0] += np.sign(co[:, 0]) * 0.004 * amount * traps
    # the fit creases where arm, chest and shoulder blade meet, and behind the neck
    socket = np.maximum(ball(co, (0.185, 0.03, 1.41), (0.045, 0.07, 0.055)), 0.55 * ramp((0.10 - x) / 0.03) * span(co[:, 2], 1.585, 1.64, 0.02) * (1 - head))
    out = smooth(out, 16, 0.5 * np.clip(1.6 * socket, 0, 1))
    nape = np.maximum(ball(co, (0.0, 0.075, 1.545), (0.055, 0.045, 0.055)), ball(co, (0.055, 0.045, 1.610), (0.035, 0.035, 0.035))) * (1 - head)
    out = smooth(out, 60, 0.6 * np.clip(1.5 * nape, 0, 1))
    return _dressed(out)


def _dressed(co):
    """The body as tight cloth shows it, where every wrestler wears some: trunks span the hollows
    between the legs and behind the hips."""
    x, z = np.abs(co[:, 0]), co[:, 2]
    under = ramp((0.14 - x) / 0.07) * span(z, 0.88, 1.00, 0.06)
    out = smooth(co, 30, 0.55 * under)
    out = _bridge(out, -1, 0.89, 1.02, 0.05, 0.004)
    return _bridge(out, 1, 0.87, 1.02, 0.05, 0.009)


def _bridge(co, facing, z0, z1, soft, sag):
    """Cloth stretched across the body between its two most prominent points at each height, in front
    (facing -1) or behind (+1): it dips by `sag` on the centre line."""
    step = 0.006
    x, y, z = np.abs(co[:, 0]), facing * co[:, 1], co[:, 2]
    row = np.floor(z / step).astype(int)
    rows = np.arange(int((z0 - soft) / step) - 1, int((z1 + soft) / step) + 2)
    peak, reach = [], []
    for r in rows:
        on = np.nonzero((np.abs(row - r) <= 1) & (x < 0.17) & (y > 0))[0]
        top = on[np.argmax(y[on])]
        peak.append(y[top])
        reach.append(max(x[top], 0.012))
    window = np.hanning(9) / np.hanning(9).sum()
    ease = lambda v: np.convolve(np.pad(v, 4, mode="edge"), window, "same")[4:-4]      # noqa: E731
    at = (rows + 0.5) * step
    peak, reach = np.interp(z, at, ease(np.array(peak))), np.interp(z, at, ease(np.array(reach)))
    inside = np.clip(1 - (x / reach) ** 2, 0, 1)
    lift = np.maximum(peak - sag * inside - y, 0) * ramp(inside / 0.35) * span(z, z0, z1, soft) * ramp(y / 0.02)
    out = co.copy()
    out[:, 1] += facing * lift
    near = ramp((1.25 * reach - x) / 0.03) * span(z, z0, z1, soft) * ramp(y / 0.02)
    return smooth(out, 10, 0.5 * near)


def _seat_lids(co):
    """Eyelids resting on the eyeball: what lies inside it, but faces out, is eased to its surface."""
    out = co.copy()
    n = normals(co)
    for s in (1, -1):
        d = co - EYE * (s, 1, 1)
        r = np.linalg.norm(d, axis=1)
        facing = (n * d).sum(1) / np.maximum(r, 1e-9)
        near = (r < 0.022) & (d[:, 1] < 0.0)
        rest, k = EYE_RADIUS + 0.0007, 0.0012
        lifted = rest + k * np.logaddexp(0, (r - rest) / k)
        w = near * ramp((facing + 0.15) / 0.3) * ramp((0.022 - r) / 0.004)
        out += (w * (lifted - r) / np.maximum(r, 1e-9))[:, None] * d
    return out


# ------------------------------------------------------------------ builds

def _girth(sex="male", **factors):
    """The change in the fitted body when its parts get thicker by the given factors."""
    before = human.GIRTH[sex]
    after = dict(before)
    for part, f in factors.items():
        g = before[part]
        after[part] = tuple(np.multiply(g, f)) if isinstance(g, tuple) else g * f
    human.GIRTH[sex] = after
    try:
        thick = human.fitted.__wrapped__(sex)
    finally:
        human.GIRTH[sex] = before
    return thick - human.fitted(sex)


def _relief(co, passes):
    """The body's forms smaller than a hand: what smoothing takes away."""
    return co - smooth(co, passes, 0.6)


def abdomen(co):
    """1 on the front of the waist, between the chest and the trunks."""
    x, y, z = np.abs(co[:, 0]), co[:, 1], co[:, 2]
    return ramp((0.155 - x) / 0.05) * span(z, 1.04, 1.34, 0.04) * ramp(-(y + 0.01) / 0.05)


# The stomach muscles from the ribs down: the top and bottom of each row, and how far it stands out
ROWS = ((1.340, 1.274, 1.0), (1.274, 1.210, 1.0), (1.210, 1.148, 0.9), (1.148, 1.040, 0.55))
STOMACH = 0.0030            # how far (m) the mesh raises them on the hardest body


def stomach_edge(z):
    """How far the stomach muscles reach to either side at a height."""
    return 0.040 + 0.044 * (1 - (1 - np.clip((z - 1.02) / 0.33, 0, 1)) ** 1.8)


def stomach(co, crisp=False):
    """Height (0..1) of the stomach muscles over the wall they lie in: a long muscle down either side of the
    middle, soft at its outer edge and cut across by tendons into rows, the lowest one long and flat. The mesh,
    with a vertex every 16 mm, can only carry rounded ones; textures.py draws the narrow cuts of `crisp` ones."""
    x, y, z = np.abs(co[:, 0]), co[:, 1], co[:, 2]
    outer = stomach_edge(z)
    across = np.clip((x - 0.0015) / (outer - 0.0015) * 2 - 1, -1, 1)
    up = z - 0.007 * x / outer          # the tendons rise a little outwards
    rows = np.zeros(len(co))
    for top, bottom, stands in ROWS:
        along = np.clip(np.abs((2 * up - top - bottom) / (top - bottom)), 0, 1)
        rows = np.maximum(rows, stands * (1 - (0.78 * along ** 3.4 if crisp else 0.5 * along ** 2)))
    side = np.where(across < 0, 1 - np.abs(across) ** 4, 1 - np.abs(across) ** 3) if crisp else (1 - across ** 2) ** 1.5
    return rows * side * ramp(-(y + 0.01) / 0.05) * ramp((ROWS[0][0] + 0.006 - z) / 0.02) * ramp((z - ROWS[-1][1] + 0.01) / 0.03)


# The muscles of the legs, which the sculpts hardly have, as places on the thigh and the shin: how far down the bone
# (0..1) and the angle round it, in degrees from the front, outwards. First where each is fullest, with its reach both
# ways and its share of the height; then the lines between them, with their share of the depth.
LEGS = {
    "thigh": (((0.44, 60, 0.20, 27, 1.0), (0.40, -1, 0.20, 15, 0.7), (0.76, -46, 0.10, 20, 1.0), (0.73, 40, 0.09, 14, 0.7),
               (0.50, 153, 0.20, 18, 0.8), (0.50, -152, 0.20, 18, 0.8)),
              ((1.0, ((0.16, 15), (0.35, 25), (0.55, 25), (0.75, 16), (0.90, 10))),                     # front | outer
               (1.0, ((0.40, -28), (0.58, -26), (0.75, -17), (0.90, -12))),                            # front | the drop above the knee
               (0.8, ((0.02, 8), (0.15, -22), (0.35, -50), (0.55, -68), (0.75, -84), (0.92, -92))),    # the strap across to the inner knee
               (0.8, ((0.15, 100), (0.50, 106), (0.92, 102))),                                         # outer | back
               (0.6, ((0.32, 180), (0.92, 180))), (0.5, ((0.30, -127), (0.92, -121))))),
    "shin": (((0.26, -147, 0.12, 24, 0.9), (0.23, 149, 0.11, 22, 0.8), (0.52, 122, 0.12, 18, 0.4), (0.54, -118, 0.12, 18, 0.4)),
             ((0.9, ((0.04, 180), (0.20, 181), (0.385, 184))),                                         # between the calf's two heads
              (0.6, ((0.08, -101), (0.24, -104), (0.38, -113), (0.455, -132), (0.465, -152), (0.43, -168), (0.385, -178))),      # their lower edges
              (0.5, ((0.08, 101), (0.22, 104), (0.34, 113), (0.405, 131), (0.415, 150), (0.40, 168), (0.385, 180))))),
}
LEG = 0.0070, 0.0035, 0.0085        # metres the muscles rise, the mesh's lines between them sink, and the drawn ones


def _curve(points, count=48):
    """A smooth curve through points."""
    p = np.array(points, np.float64)
    p = np.concatenate([2 * p[:1] - p[1:2], p, 2 * p[-1:] - p[-2:-1]])
    t = np.linspace(0, len(points) - 1.0001, count)
    i, f = t.astype(int), (t % 1)[:, None]
    a, b, c, d = (p[i + k] for k in range(4))
    return 0.5 * (2 * b + (c - a) * f + (2 * a - 5 * b + 4 * c - d) * f ** 2 + (3 * b - a - 3 * c + d) * f ** 3)


def legs(co, crisp=False):
    """How far (m) the muscles of the legs stand out at each point, and (0..1) how deep it lies in a line between two
    of them. As with the stomach, the narrow lines are for textures.py."""
    height, lines = np.zeros(len(co)), np.zeros(len(co))
    for bone, (bellies, paths) in LEGS.items():
        a, b = np.array(rig.head(f"{bone}.L")), np.array(rig.tail(f"{bone}.L"))
        p = np.stack([np.abs(co[:, 0]), co[:, 1], co[:, 2]], 1) - a
        t = p @ (b - a) / ((b - a) @ (b - a))
        away = p - t[:, None] * (b - a)
        r = np.linalg.norm(away, axis=1)
        on = np.nonzero((r < 0.20) & (t > 0) & (t < 1))[0]
        t, r, angle = t[on], r[on], np.degrees(np.arctan2(away[on, 0], -away[on, 1]))
        around = lambda to: (angle - to + 180) % 360 - 180                                          # noqa: E731
        belly = sum(k * np.exp(-0.5 * (((t - at) / long) ** 2 + (around(to) / wide) ** 2)) for at, to, long, wide, k in bellies)
        line = np.zeros(len(on))
        for deep, path in paths:
            way = _curve(path)
            middle = way[:, 1].mean()
            turn = around(middle) + middle
            # the distance over the skin, which is unrolled round the bone
            near, share = np.full(len(on), 1.0), np.zeros(len(on))
            for i, (c, d) in enumerate(zip(way, way[1:])):
                e = np.stack([np.full(len(on), (d[0] - c[0]) * np.linalg.norm(b - a)), np.radians(d[1] - c[1]) * r])
                q = np.stack([(t - c[0]) * np.linalg.norm(b - a), np.radians(turn - c[1]) * r])
                f = np.clip((q * e).sum(0) / (e * e).sum(0), 0, 1)
                far = np.hypot(*(q - f * e))
                share = np.where(far < near, (i + f) / (len(way) - 1), share)
                near = np.minimum(near, far)
            # two bellies meet in a V; the mesh gets a round valley
            sunk = np.exp(-np.hypot(near, 0.0012) / 0.0110) if crisp else np.exp(-0.5 * (near / 0.0120) ** 2)
            line = np.maximum(line, deep * ramp(share / 0.16) * ramp((1 - share) / 0.12) * sunk)
        here = ramp((0.20 - r) / 0.04) * ramp(t / 0.10) * ramp((1 - t) / 0.10)
        height[on] += (LEG[0] * belly - LEG[2 if crisp else 1] * line) * here
        lines[on] += line * here
    return height, lines


def _bellies(co, **limbs):
    """The change when the muscles of the limbs fill out between their joints: the skin moves away from the
    bone, by `amount` of its distance at `peak` (0..1 along the bone) and less towards either end. `lean` puts
    more of it on the front (-1) or the back (1)."""
    column, w = human.pose_weights()
    out = np.zeros_like(co)
    for bone, (amount, peak, before, after, lean) in limbs.items():
        for side in rig.SIDES:
            a, b = np.array(rig.head(f"{bone}.{side}")), np.array(rig.tail(f"{bone}.{side}"))
            t = (co - a) @ (b - a) / ((b - a) @ (b - a))
            away = co - a - t[:, None] * (b - a)
            k = np.exp(-0.5 * ((t - peak) / np.where(t < peak, before, after)) ** 2) * w[:, column[f"{bone}.{side}"]]
            k *= 1 + lean * away[:, 1] / np.maximum(np.linalg.norm(away, axis=1), 1e-9)
            out += (amount * k)[:, None] * away
    return out


def _shoulders(co, n, caps, traps, lats):
    """The change when the shoulders grow, each part by that many metres: round caps on the arms, the slope up
    to the neck, and the sides of the back, which make the waist look narrow."""
    head = _parts()[0]
    out = (caps * ball(co, (0.255, 0.030, 1.505), (0.050, 0.060, 0.060)))[:, None] * n
    out += (lats * ball(co, (0.185, 0.060, 1.375), (0.045, 0.060, 0.075)))[:, None] * n * (1.0, 0.7, 0.0)
    out[:, 2] += traps * ball(co, (0.085, 0.035, 1.595), (0.055, 0.055, 0.050)) * (1 - head)
    return out


def _builds():
    co = base()
    n = normals(co)
    head, hands, feet = _parts()
    x, y, z = np.abs(co[:, 0]), co[:, 1], co[:, 2]
    body = (1 - head) * (1 - hands) * (1 - feet)
    wall = abdomen(co)
    pelvis = span(z, 0.86, 1.12, 0.07) * (x < 0.30)
    out = {}

    # muscle: a hero's shoulders, chest and limbs over a narrow waist, with the sculpt's own muscles standing out further
    grow = _girth(upper_arm=1.14, forearm=1.06, clavicle=1.20, chest=(1.18, 1.13), spine=(0.93, 0.96), hips=(0.95, 0.97),
                  neck=(1.17, 1.14), thigh=1.07, shin=1.03)
    grow += _bellies(co, upper_arm=(0.18, 0.50, 0.22, 0.20, 0.0), forearm=(0.20, 0.20, 0.16, 0.26, 0.0),
                     thigh=(0.15, 0.46, 0.20, 0.20, -0.35), shin=(0.13, 0.28, 0.14, 0.18, 0.9))
    grow += _shoulders(co, n, 0.017, 0.016, 0.024)
    grow += legs(co)[0][:, None] * n
    # The chest swells as a whole. Its edge is finer than the mesh, so the definition map draws that.
    front = ramp((0.03 - y) / 0.07)
    chest = front * span(z, 1.31, 1.55, 0.04) * ramp((0.23 - x) / 0.05)
    grow += ((0.70 - 0.52 * chest) * body * (1 - wall) * (1 - 0.85 * pelvis))[:, None] * _relief(co, 60)
    swell = ramp((1.12 - np.hypot((x - 0.100) / 0.092, (z - 1.425) / 0.086)) / 0.75) * front
    grow += (0.011 * swell)[:, None] * n
    slope = np.maximum(ball(co, (0.065, 0.02, 1.61), (0.06, 0.07, 0.055)), ball(co, (0.0, 0.07, 1.55), (0.07, 0.05, 0.08)))
    out["muscle"] = co + smooth(smooth(grow, 2), 50, 0.7 * np.clip(1.4 * slope, 0, 1))

    # the stomach on its own, so that a belly can cover it without shrinking the shoulders
    out["abdominal_definition"] = co + (STOMACH * wall * stomach(co))[:, None] * n

    # heavy: a strongman. The trunk is thick and soft, fullest at the waist and hips; the shoulders, arms and legs
    # are as big and stay hard.
    grow = _girth(hips=(1.17, 1.18), spine=(1.40, 1.44), chest=(1.24, 1.22), neck=(1.22, 1.18), clavicle=1.24, upper_arm=1.18,
                  forearm=1.10, thigh=1.14, shin=1.08)
    grow += _bellies(co, upper_arm=(0.14, 0.48, 0.24, 0.20, 0.0), forearm=(0.15, 0.20, 0.16, 0.26, 0.0),
                     thigh=(0.09, 0.46, 0.20, 0.20, -0.3), shin=(0.09, 0.28, 0.14, 0.18, 0.9))
    grow += _shoulders(co, n, 0.014, 0.010, 0.010)
    column, w = human.pose_weights()
    trunk = np.clip(sum(w[:, column[b]] for b in ("hips", "spine", "chest", "neck")), 0, 1)
    grow += (body * (0.45 - 1.0 * trunk))[:, None] * _relief(co, 40)
    out["heavy"] = co + smooth(grow, 4)

    grow = _girth(hips=(0.93, 0.92), spine=(0.90, 0.90), chest=(0.90, 0.89), neck=(0.86, 0.88), clavicle=0.9, upper_arm=0.84,
                  forearm=0.88, thigh=0.88, shin=0.9)
    out["slim"] = co + smooth(grow, 3)

    out["gut"] = _gut(co)
    out["fem"] = feminine()
    # the navel filled in, for a championship belt plate to lie flat over
    dimple = ramp(1.6 - np.linalg.norm((co - NAVEL) / (0.019, 0.03, 0.019), axis=1))
    flat = smooth(co, 60, dimple * 0.9)
    out["belted"] = co + (flat - co) * dimple[:, None] - (0.0015 * dimple)[:, None] * (0, 1, 0)
    return out


def _gut(co):
    """A belly: the front of the waist swells into a ball that hangs a little over the waistband."""
    x, y, z = co.T
    centre, radii = np.array((0.0, 0.02, 1.155)), np.array((0.205, 0.27, 0.205))
    d = (co - centre) / radii
    reach = np.linalg.norm(d[:, [0, 2]], axis=1)
    front = ramp((0.075 - y) / 0.13)
    w = front * ramp((1.16 - reach) / 0.62)
    ball_y = centre[1] - radii[1] * np.sqrt(np.clip(1 - np.minimum(reach, 0.98) ** 2, 0, 1))
    p = co.copy()
    p[:, 1] += w * (np.minimum(ball_y, y) - y)
    p[:, 0] += x * 0.13 * w * ramp((0.17 - np.abs(x)) / 0.08 + 0.4)
    p[:, 2] -= 0.016 * w
    # love handles round the sides
    side = span(z, 1.06, 1.17, 0.07) * ramp((np.abs(x) - 0.07) / 0.05) * ramp((0.30 - np.abs(x)) / 0.05) * ramp((0.14 - y) / 0.08)
    p[:, 0] += np.sign(x) * 0.022 * side
    return co + smooth(p - co, 10)


# ------------------------------------------------------------------ face shapes

def _face_shapes():
    co = base()
    head, _, _ = _parts()
    n = normals(co)
    x, y, z = np.abs(co[:, 0]), co[:, 1], co[:, 2]
    side = np.sign(co[:, 0])
    top = ramp((z - FACE_FLOOR - 0.004) / 0.05)          # the neck stays put
    zero = np.zeros(len(co))

    def move(dx=zero, dy=zero, dz=zero, soften=3):
        d = np.stack([side * dx, dy, dz], 1)
        return co + smooth(d, soften) * (top * ramp((z - FACE_FLOOR) / 0.004))[:, None]

    out = {}
    # wide and square, or narrow and tapered: the corner of the jaw under the ear moves most
    corner = ball(co, (0.062, -0.022, 1.694), (0.026, 0.042, 0.026))
    body = ball(co, (0.040, -0.062, 1.682), (0.022, 0.03, 0.018))
    out["face_jaw"] = move(dx=0.0085 * corner + 0.0055 * body, dz=-0.0045 * corner - 0.001 * body, dy=-0.001 * body)
    # long and jutting, or short
    chin = ball(co, CHIN, (0.026, 0.024, 0.020)) * (1 - ramp((z - MOUTH[2] + 0.010) / 0.012))
    out["face_chin"] = move(dy=-0.0070 * chin, dz=-0.0062 * chin, dx=0.10 * x * chin)
    # big and broad, or small
    nose = ball(co, (0.0, -0.110, 1.7585), (0.017, 0.020, 0.018)) * ramp((-y - 0.082) / 0.016)
    bridge = ball(co, (0.0, -0.100, 1.782), (0.010, 0.012, 0.016))
    out["face_nose"] = move(dx=0.30 * x * nose + 0.18 * x * bridge, dy=-0.0062 * nose - 0.0030 * bridge, dz=-0.0024 * nose, soften=2)
    # a heavy ridge over deep-set eyes, or a smooth forehead
    ridge = np.maximum(ball(co, (0.024, -0.098, 1.811), (0.019, 0.018, 0.0105)), ball(co, (0.047, -0.086, 1.811), (0.014, 0.018, 0.0105)))
    out["face_brow"] = move(dy=-0.0054 * ridge, dz=-0.0034 * ridge, soften=6)
    # full, or gaunt under the cheekbones
    cheek = ball(co, (0.050, -0.066, 1.722), (0.019, 0.028, 0.021))
    full = (0.0072 * cheek)[:, None] * n
    out["face_cheeks"] = co + smooth(full, 3) * top[:, None]
    # wide open, or narrow
    out["face_eyes"] = _close(co, -0.24, -0.10)
    # full, or thin
    lips = ball(co, (0.0, -0.100, MOUTH[2]), (0.0165, 0.012, 0.0072)) * ramp((-y - 0.078) / 0.012)
    out["face_lips"] = move(dy=-0.0030 * lips, dz=0.34 * (z - MOUTH[2]) * lips, soften=1)
    return out


# ------------------------------------------------------------------ expressions

def _eye_frame(co):
    """Positions from the nearer eyeball's centre, x measured outwards."""
    d = co - EYE * np.stack([np.where(co[:, 0] < 0, -1.0, 1.0), np.ones(len(co)), np.ones(len(co))], 1)
    d[:, 0] *= np.where(co[:, 0] < 0, -1.0, 1.0)
    return d


@cache
def lid_margin():
    """The edge loop along the rims of the left eye's lids: (upper, lower) vertices, each from the inner
    corner to the outer one."""
    co = human.fitted("male")
    n, d = normals(co), _eye_frame(co)
    r = np.linalg.norm(d, axis=1)
    a, b = human.edges().T
    # start at the lower lid's middle, on the edge along x that faces neither out nor in
    side = np.abs((n * d).sum(1) / np.maximum(r, 1e-9))
    mid = (d[a] + d[b]) / 2
    along = np.abs(d[a, 0] - d[b, 0]) / np.linalg.norm(d[a] - d[b], axis=1)
    ok = (co[a, 0] > 0) & (co[b, 0] > 0) & (r[a] < 0.0165) & (mid[:, 2] < 0) & (np.abs(mid[:, 0]) < 0.003) & (along > 0.8) & (mid[:, 1] < -0.006)
    pick = np.nonzero(ok)[0]
    pick = pick[np.argmin((side[a] + side[b])[pick])]
    loop = np.array(human.edge_loop(int(a[pick]), int(b[pick])))
    i, o = np.argmin(d[loop, 0]), np.argmax(d[loop, 0])
    loop = np.roll(loop, -i)
    o = (o - i) % len(loop)
    one, two = loop[:o + 1], np.concatenate([loop[o:], loop[:1]])[::-1]
    return (one, two) if d[one, 2].mean() > d[two, 2].mean() else (two, one)


def _lid_angles(co):
    """The angle above straight ahead of every vertex, seen from the eyeball's centre."""
    d = _eye_frame(co)
    return np.arctan2(d[:, 2], -d[:, 1])


def _close(co, upper, lower):
    """The eyelids turned about the eyeball so that the opening closes by these shares from above and
    below (negative opens it wider)."""
    up, low = lid_margin()
    d, angle, mirror = _eye_frame(co), _lid_angles(co), human.load().mirror
    x = d[:, 0]
    turn, known = np.zeros(len(co)), np.ones(len(co), bool)
    r = np.linalg.norm(d, axis=1)
    known[(r < 0.0215) & (d[:, 1] < 0.004) & (d[:, 2] < 0.0165) & (d[:, 2] > -0.0125)] = False
    for line, other, share, sign in ((up, low, upper, -1), (low, up, lower, 1)):
        gap = np.maximum(sign * (np.interp(x[line], x[other], angle[other]) - angle[line]), 0)
        for v in (line, mirror[line]):
            turn[v], known[v] = sign * share * gap, True
    turn = human.spread(known, turn)
    c, s = np.cos(turn), np.sin(turn)
    out = co.copy()
    out[:, 1] = co[:, 1] - d[:, 1] + d[:, 1] * c + d[:, 2] * s
    out[:, 2] = co[:, 2] - d[:, 2] + d[:, 2] * c - d[:, 1] * s
    return out


@cache
def mouth():
    """The vertices inside the mouth: the largest of the hidden pockets (the others are the nostrils)."""
    hidden = human.load().hidden
    e = human.edges()
    e = e[hidden[e].all(1)]
    label = np.where(hidden, np.arange(len(hidden)), -1)
    while True:
        low = np.minimum(label[e[:, 0]], label[e[:, 1]])
        before = label.copy()
        np.minimum.at(label, e[:, 0], low)
        np.minimum.at(label, e[:, 1], low)
        if (label == before).all():
            break
    names, count = np.unique(label[hidden], return_counts=True)
    return label == names[np.argmax(count)]


@cache
def lip_seam():
    """The vertices along which the lips meet: (upper, lower), both sides, each from right to left."""
    m, co = human.load(), human.fitted("male")
    e = human.edges()
    e = np.concatenate([e, e[:, ::-1]])
    rim = np.unique(e[~m.hidden[e[:, 0]] & m.hidden[e[:, 1]], 0])
    rim = rim[(co[rim, 2] < 1.748) & (co[rim, 1] < -0.05)]
    up = normals(co)[rim, 2] < 0
    return tuple(v[np.argsort(co[v, 0])] for v in (rim[up], rim[~up]))


@cache
def jaw():
    """How far each vertex swings with the lower jaw: spread over the skin from the chin and the lower lip,
    which move, and from the upper lip, the cheekbones and the throat, which don't."""
    co = base()
    n = normals(co)
    x, y, z = np.abs(co[:, 0]), co[:, 1], co[:, 2]
    inside, hidden = mouth(), human.load().hidden
    w, known = np.zeros(len(co)), np.zeros(len(co), bool)

    def hold(where, value):
        w[where], known[where] = value, True

    skin = ~hidden
    hold(skin & (z > 1.752) | (y > 0.012) | (z < 1.625) | (hidden & ~inside), 0.0)
    hold(skin & (z > 1.746) & (x < 0.022) & (y < -0.05), 0.0)
    hold(skin & (z < 1.716 + 0.10 * np.minimum(y + 0.09, 0)) & (z > 1.668 + 0.10 * (y + 0.09)) & (x < 0.034) & (y < -0.055), 1.0)
    hold(inside & (n[:, 2] > 0.55) & (z < 1.727), 1.0)
    hold(inside & (n[:, 2] < -0.55) & (y > -0.092), 0.0)
    upper, lower = lip_seam()
    reach = x[lower].max()
    for line, top in ((upper, False), (lower, True)):
        middle = np.sqrt(np.clip(1 - (x[line] / reach) ** 2, 0, 1))         # 1 in the middle, 0 at the corners
        hold(line, 0.42 + 0.58 * middle ** 0.8 if top else 0.42 * (1 - middle) ** 1.3)
    return human.spread(known, w)


def _swing(co, w, angle):
    """A turn of the jaw about its hinge, by `w` of the angle."""
    a = angle * w
    d = co - JAW_HINGE
    out = co.copy()
    out[:, 1] = JAW_HINGE[1] + d[:, 1] * np.cos(a) - d[:, 2] * np.sin(a)
    out[:, 2] = JAW_HINGE[2] + d[:, 1] * np.sin(a) + d[:, 2] * np.cos(a)
    return out


@cache
def lips_apart():
    """The lips drawn back from each other and from the teeth, spread over the skin round the mouth."""
    co = base()
    x, y, z, side = np.abs(co[:, 0]), co[:, 1], co[:, 2], np.sign(co[:, 0])
    upper, lower = lip_seam()
    reach = x[lower].max()
    m = np.zeros_like(co)
    known = (z > 1.778) | (y > -0.030) | (z < 1.690) | (human.load().hidden & (~mouth() | (y > -0.088)))
    for line, open_by in ((upper, 0.0088), (lower, -0.0082)):
        t = x[line] / reach
        middle = np.sqrt(np.clip(1 - t ** 2, 0, 1)) ** 0.7
        m[line] = np.stack([side[line] * 0.0068 * t, 0.0050 * t ** 2 + 0.0006, open_by * middle + 0.0026 * t ** 2], 1)
        known[line] = True
    return human.spread(known, m)


def _expressions():
    co = base()
    x, y, z = np.abs(co[:, 0]), co[:, 1], co[:, 2]
    side = np.sign(co[:, 0])
    out = {}
    w = jaw()
    p = _swing(co, w, JAW_DROP)
    # the upper lip lifts off the teeth and the corners draw in
    p[:, 2] += 0.60 * lips_apart()[:, 2] * (1 - w)
    p[:, 0] -= side * 0.0025 * ball(co, (0.028, -0.086, MOUTH[2] - 0.003), (0.008, 0.014, 0.010))
    out["shout"] = p

    # blink: the upper lid slides down over the eyeball to meet the lower one, which rises a touch
    out["blink"] = _close(co, 0.93, 0.07)

    # frown: the brows come down and together, and the skin between them bunches up
    inner = ball(co, (0.015, -0.100, 1.813), (0.010, 0.014, 0.011))
    outer = ball(co, (0.042, -0.090, 1.816), (0.014, 0.016, 0.010))
    d = _eye_frame(co)
    lids = (np.linalg.norm(d, axis=1) < 0.0165) & (d[:, 1] < 0)
    m = np.stack([-side * 0.0032 * inner, -0.0022 * inner, -0.0062 * inner - 0.0022 * outer], 1)
    m[lids] *= 0.25
    m[:, 2] += 0.0016 * ball(co, (0.016, -0.100, 1.752), (0.007, 0.010, 0.008))
    out["frown"] = co + smooth(m, 2)

    # grimace: the lips peel back from clenched teeth, the cheeks bunch up and the eyes narrow
    m = lips_apart().copy()
    cheek = ball(co, (0.040, -0.082, 1.752), (0.015, 0.02, 0.013))
    m += np.stack([side * 0.0012 * cheek, -0.0034 * cheek, 0.0026 * cheek], 1)
    m[:, 2] += 0.0014 * ball(co, (0.015, -0.104, 1.756), (0.007, 0.010, 0.008))
    m += 0.55 * (out["frown"] - co)
    out["grimace"] = _close(co, 0.22, 0.26) + smooth(m, 2)
    return out


@cache
def shapes():
    """Every blend shape's positions, by name, in the order the game's model lists them."""
    out = {**_builds(), **_face_shapes(), **_expressions()}
    m = human.load().mirror
    return {k: (out[k] + human._flip(out[k][m])) / 2 for k in (*BUILDS, *FACE, *EXPRESSIONS)}
