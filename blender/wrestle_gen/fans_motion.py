"""How the fans move: clapping, cheering, pumping a fist, holding a sign.

Every movement is a loop, written as a function of its phase (0..1) that says where the hips, trunk,
hands and feet are. Arms and legs find their own bend. `build()` writes the bones of every frame into
crowd_motion.exr, three texels (the rows of a 3 x 4 matrix) for each of BONES across, one frame a row, and
lists the clips in crowd.json. The first frame is repeated after the last, so that the game can blend from
row to row.

Coordinates are the rig's: x to the person's left, y backwards, z up, in metres.
"""
import math

import numpy as np

from . import rig
from .raster import write_exr
from .util import GENERATED, write_json

SIDES = ("L", "R")
BONES = ["hips", "spine", "chest", "neck", "head"] + [f"{b}.{s}" for s in SIDES for b in (
    "clavicle", "upper_arm", "forearm", "hand", "fingers", "tips", "thumb", "thigh", "shin", "foot")] + ["board"]
RATE = 24               # frames a second
UP, AHEAD, BACK = np.array((0, 0, 1.0)), np.array((0, -1.0, 0)), np.array((0, 1.0, 0))
BOARD_LIFT = 0.215      # from the hands to the middle of a sign


def unit(v):
    v = np.asarray(v, float)
    return v / np.linalg.norm(v)


def turn(axis, degrees):
    """Rotation about an axis."""
    x, y, z = unit(axis)
    a = math.radians(degrees)
    k = np.array([[0, -z, y], [z, 0, -x], [-y, x, 0]])
    return np.eye(3) + math.sin(a) * k + (1 - math.cos(a)) * k @ k


def _frame(along, side):
    along = unit(along)
    side = unit(np.asarray(side) - along * (along @ side))
    return np.stack([along, side, np.cross(along, side)], 1)


def _about(point, rotation, move=(0, 0, 0)):
    m = np.eye(4)
    m[:3, :3] = rotation
    m[:3, 3] = np.asarray(point) + move - rotation @ point
    return m


def _at(m, p):
    return m[:3, :3] @ np.asarray(p, float) + m[:3, 3]


def _head(bone):
    return np.array(rig.head(bone))


def _tail(bone):
    return np.array(rig.tail(bone))


def hand_frame(side):
    """The wrist, the way the hand points and the way the palm faces, at rest."""
    s = rig.side_sign(side)
    along = unit(_tail(f"hand.{side}") - _head(f"hand.{side}"))
    palm = np.array((-s * 0.64, 0, -0.76))
    return _head(f"hand.{side}"), along, unit(palm - along * (along @ palm))


def _limb(start, target, first, second, pole, rest_pole):
    """Two bones from `start` to `target`, bent towards `pole`: their rotations and the joint between."""
    a0, a1, b1 = _head(first), _tail(first), _tail(second)
    a, b = np.linalg.norm(a1 - a0), np.linalg.norm(b1 - a1)
    d = target - start
    far = min(max(np.linalg.norm(d), abs(a - b) + 0.02), (a + b) * 0.998)
    d = unit(d)
    p = unit(pole - d * (d @ pole))
    x = (a * a - b * b + far * far) / (2 * far)
    joint = start + d * x + p * math.sqrt(max(a * a - x * x, 0))
    end = start + d * far
    rest = unit(b1 - a0)
    q = unit(rest_pole - rest * (rest @ rest_pole))
    hinge, rest_hinge = np.cross(p, d), np.cross(q, rest)
    one = _frame(joint - start, hinge) @ _frame(a1 - a0, rest_hinge).T
    two = _frame(end - joint, hinge) @ _frame(b1 - a1, rest_hinge).T
    return one, two, joint, end


def figure(hips=(0, 0, 0), trunk=(0, 0, 0), chest=(0, 0, 0), head=(0, 0, 0), shrug=(0, 0), hands=None, feet=((0, 0, 0), (0, 0, 0)), knees=0.12, board=None):
    """The bones of one pose as {bone: 4 x 4}. `trunk`, `chest` and `head` are (bend forward, lean to the left,
    turn to the left) in degrees. `hands` is a pair of (wrist, elbow towards, fingers towards, palm towards, curl),
    in the space of the chest at rest, x counted outwards."""
    def bend(v, share=1.0):
        return turn(UP, v[2] * share) @ turn((0, 1, 0), v[1] * share) @ turn((1, 0, 0), v[0] * share)
    m = {}
    m["hips"] = _about(_head("hips"), bend(trunk, 0.35), hips)
    m["spine"] = m["hips"] @ _about(_head("spine"), bend(trunk, 0.65))
    m["chest"] = m["spine"] @ _about(_head("chest"), bend(chest))
    m["neck"] = m["chest"] @ _about(_head("neck"), bend(head, 0.4))
    m["head"] = m["neck"] @ _about(_head("head"), bend(head, 0.6))
    grips = []
    for i, side in enumerate(SIDES):
        s = rig.side_sign(side)
        mirror = np.array((s, 1, 1))
        wrist, pole, along, palm, curl = hands[i]
        wrist, pole, along, palm = (np.asarray(v, float) * mirror for v in (wrist, pole, along, palm))
        c = m[f"clavicle.{side}"] = m["chest"] @ _about(_head(f"clavicle.{side}"), turn((0, -s, 0), shrug[i]))
        spin = m["chest"][:3, :3]
        start = _at(c, _head(f"upper_arm.{side}"))
        one, two, joint, end = _limb(start, _at(m["chest"], wrist), f"upper_arm.{side}", f"forearm.{side}", spin @ pole, BACK)
        _, along0, palm0 = hand_frame(side)
        hand = _frame(spin @ along, spin @ palm) @ _frame(along0, palm0).T
        # the forearm turns part of the way with the hand
        way = unit(end - joint)
        flat = lambda v: unit(v - way * (way @ v))                                          # noqa: E731
        a, b = flat(two @ palm0), flat(hand @ palm0)
        two = turn(way, 0.55 * math.degrees(math.atan2(np.cross(a, b) @ way, a @ b))) @ two
        m[f"upper_arm.{side}"] = _place(start, one, _head(f"upper_arm.{side}"))
        m[f"forearm.{side}"] = _place(joint, two, _head(f"forearm.{side}"))
        h = m[f"hand.{side}"] = _place(end, hand, _head(f"hand.{side}"))
        axis = np.cross(along0, palm0)
        m[f"fingers.{side}"] = h @ _about(_head(f"fingers.{side}"), turn(axis, curl * 0.85))
        knuckle = np.mean([_head(f"{f}_2.{side}") for f in ("index", "middle", "ring", "pinky")], 0)
        m[f"tips.{side}"] = m[f"fingers.{side}"] @ _about(knuckle, turn(axis, curl * 1.05))
        m[f"thumb.{side}"] = h @ _about(_head(f"thumb.{side}"), turn(axis, curl * 0.35))
        grips.append(_at(h, _tail(f"hand.{side}")))
        # legs: the feet stay where they are put
        ankle = _head(f"foot.{side}") + np.asarray(feet[i], float) * mirror
        start = _at(m["hips"], _head(f"thigh.{side}"))
        one, two, joint, end = _limb(start, ankle, f"thigh.{side}", f"shin.{side}", np.array((s * knees, -1, 0)), AHEAD)
        m[f"thigh.{side}"] = _place(start, one, _head(f"thigh.{side}"))
        m[f"shin.{side}"] = _place(joint, two, _head(f"shin.{side}"))
        tip = turn((1, 0, 0), 0 if feet[i][2] <= 0.001 else 24 * min(1, feet[i][2] / 0.06))
        m[f"foot.{side}"] = _place(end, tip, _head(f"foot.{side}"))
    if board:
        across = unit(grips[0] - grips[1])
        up = unit(m["chest"][:3, :3] @ np.asarray(board, float))
        up = unit(up - across * (across @ up))
        spin = np.stack([across, np.cross(up, across), up], 1)
        m["board"] = _place((grips[0] + grips[1]) / 2 + up * BOARD_LIFT, spin, np.zeros(3))
    else:
        m["board"] = np.eye(4)
    return m


def _place(at, rotation, rest):
    m = np.eye(4)
    m[:3, :3] = rotation
    m[:3, 3] = at - rotation @ rest
    return m


# ------------------------------------------------------------------ hands
# (wrist, elbow towards, fingers towards, palm towards, curl)

def hanging(sway=0.0, curl=38):
    return ((0.275, -0.035 + sway, 0.945), (0.35, 1, 0), (0.02, -0.14, -1), (-1, -0.12, 0), curl)


def raised(x=0.30, y=-0.06, z=2.03, curl=8, tilt=0.18):
    return ((x, y, z), (1, -0.35, 0.1), (tilt, -0.05, 1), (-0.15, -1, 0), curl)


def fist(x, y, z):
    return ((x, y, z), (1, -0.1, -0.35), (0.05, 0.10, 1), (-0.35, -1, 0), 100)


def wave(p, count=1, shift=0.0):
    return math.sin(2 * math.pi * (count * p + shift))


def beat(p, count=1, shift=0.0):
    """Bounces up from 0 to 1 and back, `count` times a loop."""
    return abs(math.sin(math.pi * (count * p + shift)))


# ------------------------------------------------------------------ movements

def idle(p):
    s = wave(p)
    return figure(hips=(0.022 * s, 0, -0.006 * s * s), trunk=(1, -1.8 * s, 0), chest=(2 + 0.7 * wave(p, 2), 1.6 * s, 3 * wave(p, 1, 0.1)),
                  head=(5 + 2 * wave(p, 2, 0.2), -2 * s, 13 * wave(p, 1, 0.18)), shrug=(-8, -8), hands=(hanging(0.012 * s), hanging(-0.012 * s)), knees=0.25)


def folded(p):
    s, b = wave(p), 0.7 * wave(p, 2)
    left = ((-0.050, -0.205, 1.262), (0.7, 0.15, -1), (-1, 0.22, 0.16), (0.1, 1, 0.1), 28)
    right = ((-0.045, -0.236, 1.222), (0.7, 0.15, -1), (-1, 0.45, 0.22), (0.1, 1, 0.1), 34)
    return figure(hips=(-0.026 + 0.012 * s, 0, -0.004), trunk=(-1, 2.0, 0), chest=(1 + b, -1.5, 2 * s), head=(6 + 1.5 * s, 3 * s, 9 * wave(p, 1, 0.3)),
                  shrug=(-3 + b, -3 + b), hands=(left, right), knees=0.3)


def akimbo(p):
    s = wave(p)
    hand = ((0.205, -0.005, 1.085), (1, 0.55, 0.1), (-0.35, -0.75, -0.50), (-0.75, 0.35, -0.1), 42)
    return figure(hips=(0.026 + 0.010 * s, 0, -0.005), trunk=(-1, -2.2, 0), chest=(1 + 0.7 * wave(p, 2), 1.8, -4 + 3 * s),
                  head=(4 + 3 * wave(p, 2, 0.1), 2 * s, -5 + 12 * wave(p, 1, 0.3)), shrug=(-3, -3), hands=(hand, hand), knees=0.3)


def rail(p):
    """Leaning on the seat in front."""
    s = wave(p)
    hand = ((0.150, -0.330, 1.120), (0.9, 0.5, -0.6), (-0.65, -0.72, -0.12), (0.1, -0.15, -1), 40)
    return figure(hips=(0.010 * s, 0.035, -0.012), trunk=(12, 0.6 * s, 0), chest=(6 + 0.8 * wave(p, 2), 0, 3 * s), head=(-6 + 2 * s, 2 * s, 12 * wave(p, 1, 0.2)),
                  shrug=(1, 1), hands=(hand, hand), knees=0.2)


def _clapping(p, count, y, z, rise, along, elbow):
    apart = beat(p, count) ** 0.8
    return tuple(((0.026 + 0.105 * apart, y + 0.014 * k, z + rise * apart), elbow, along, (-1, 0, 0), 10) for k in (0, 1))


def clap(p):
    b = beat(p, 12)
    return figure(hips=(0.018 * wave(p), 0, -0.010 * beat(p, 6)), trunk=(3, -1.4 * wave(p), 0), chest=(3 + 1.2 * b, 1.2 * wave(p), 4 * wave(p, 1, 0.2)),
                  head=(1 + 3 * wave(p, 6), 3 * wave(p), 9 * wave(p, 1, 0.3)), shrug=(-2, -2),
                  hands=_clapping(p, 12, -0.315, 1.345, 0.018, (-0.05, -0.62, 0.78), (0.75, 0.25, -1)), knees=0.2)


def clap_high(p):
    b = beat(p, 8)
    return figure(hips=(0.03 * wave(p, 2), 0, -0.030 * b), trunk=(-2, -2.5 * wave(p, 2), 0), chest=(-4, 2 * wave(p, 2), 3 * wave(p)),
                  head=(-6 + 3 * b, 3 * wave(p, 2), 8 * wave(p)), shrug=(24, 24),
                  hands=_clapping(p, 8, -0.135, 1.965, 0.0, (0.0, -0.12, 1), (1, -0.45, 0.1)), knees=0.2)


def cheer(p):
    b = beat(p, 6)
    a = 0.045 * wave(p, 3)
    return figure(hips=(0.035 * wave(p, 3), 0, -0.045 * b), trunk=(-3, -3 * wave(p, 3), 0), chest=(-6, 3 * wave(p, 3), 5 * wave(p)),
                  head=(-9 + 4 * b, 4 * wave(p, 3), 9 * wave(p)), shrug=(24, 24),
                  hands=(raised(0.335 + a, z=1.985 + 0.05 * wave(p, 6)), raised(0.335 - a, z=1.985 - 0.05 * wave(p, 6))), knees=0.2)


def pump(p):
    b = 0.5 - 0.5 * math.cos(2 * math.pi * 6 * p)
    return figure(hips=(-0.012, 0, -0.028 * (1 - b)), trunk=(2, 3 * b, 0), chest=(2 - 6 * b, 4 * b, 10 - 14 * b), head=(2 - 7 * b, -3 * b, 6 * wave(p)),
                  shrug=(-4, 6 + 18 * b), hands=(((0.235, -0.205, 1.175), (0.8, 0.6, -0.8), (-0.3, -0.75, 0.55), (-0.8, 0.1, 0.5), 96),
                                                fist(0.235 - 0.035 * b, -0.215 + 0.12 * b, 1.60 + 0.43 * b)), knees=0.25)


def roof(p):
    """Both palms push up at the ceiling."""
    b = 0.5 - 0.5 * math.cos(2 * math.pi * 6 * p)
    hand = ((0.270 - 0.02 * b, -0.10, 1.76 + 0.22 * b), (1, -0.2, -0.5), (0.55, 0.50, 0.25), (0, -0.1, 1), 6)
    return figure(hips=(0.025 * wave(p, 3), 0, -0.040 * (1 - b)), trunk=(1, -2 * wave(p, 3), 0), chest=(-1 - 3 * b, 2 * wave(p, 3), 0),
                  head=(4 - 9 * b, 3 * wave(p, 3), 7 * wave(p)), shrug=(12 + 12 * b, 12 + 12 * b), hands=(hand, hand), knees=0.35)


def shout(p):
    """Hands round the mouth."""
    b = 0.5 - 0.5 * math.cos(2 * math.pi * 3 * p)
    hand = ((0.088, -0.165, 1.640), (0.9, -0.1, -0.7), (-0.10, -0.42, 0.9), (-0.86, 0.10, 0.1), 26)
    return figure(hips=(0.010 * wave(p), 0.02, -0.015 * b), trunk=(5 + 5 * b, 0, 0), chest=(4 + 4 * b, 1.5 * wave(p), 5 * wave(p)), head=(-8 - 5 * b, 0, 7 * wave(p, 1, 0.1)),
                  shrug=(10, 10), hands=(hand, hand), knees=0.2)


def point(p):
    """Telling the referee what they just missed."""
    b = beat(p, 5)
    return figure(hips=(-0.02, -0.01, -0.012 * b), trunk=(6, 1.5, 0), chest=(5 + 3 * b, 1, 14 - 3 * b), head=(-4 - 3 * b, 2, -10 + 3 * wave(p)),
                  shrug=(-4, 9), hands=(((0.215, -0.02, 1.095), (1, 0.5, 0), (-0.4, -0.7, -0.5), (-0.75, 0.35, -0.1), 45),
                                       ((0.140, -0.485, 1.505 + 0.05 * b), (0.9, 0.2, -0.7), (0.0, -1, 0.05 + 0.2 * b), (-0.35, 0, -1), 14)), knees=0.3)


def hands_on_head(p):
    s = wave(p)
    hand = ((0.150, -0.055, 1.880), (1, -0.55, 0.0), (-0.62, 0.30, 0.58), (-0.75, 0.25, -0.55), 22)
    return figure(hips=(0.012 * s, 0.02, -0.055), trunk=(9, 1.4 * s, 0), chest=(6 + 0.8 * wave(p, 2), 0, 3 * s), head=(2 + 2 * s, 3 * s, 5 * wave(p, 1, 0.2)),
                  shrug=(16, 16), hands=(hand, hand), knees=0.3)


def hands_on_mouth(p):
    s = wave(p)
    left = ((0.072, -0.165, 1.618), (0.8, -0.1, -0.9), (-0.72, 0.02, 0.62), (0.05, 1, 0.1), 16)
    right = ((0.066, -0.182, 1.606), (0.8, -0.1, -0.9), (-0.74, 0.02, 0.60), (0.05, 1, 0.1), 16)
    return figure(hips=(0.010 * s, 0.01, -0.070), trunk=(11, 1.2 * s, 0), chest=(8 + wave(p, 2), 0, 2 * s), head=(-2 + 2 * s, 2 * s, 4 * wave(p, 1, 0.2)),
                  shrug=(13, 13), hands=(left, right), knees=0.25)


def _leap(p, count):
    """Height of the hips and lift of the feet for `count` jumps."""
    c = (count * p) % 1.0
    air = max(0.0, math.sin(math.pi * (c - 0.30) / 0.55)) if 0.30 < c < 0.85 else 0.0
    dip = 0.5 - 0.5 * math.cos(2 * math.pi * min(1.0, c / 0.30)) if c < 0.30 else (0.6 * math.sin(math.pi * (c - 0.85) / 0.15) if c > 0.85 else 0.0)
    return 0.17 * air - 0.085 * dip, 0.17 * air


def leap(p):
    z, lift = _leap(p, 3)
    a = 0.05 * wave(p, 3)
    foot = (0.01, 0.03 * lift / 0.17, lift)
    return figure(hips=(0, 0, z), trunk=(-2, 0, 0), chest=(-7, 2 * wave(p), 6 * wave(p)), head=(-10, 0, 8 * wave(p)), shrug=(26, 26),
                  hands=(fist(0.300 + a, -0.075, 1.99), fist(0.300 - a, -0.075, 2.01)), feet=(foot, foot), knees=0.3)


def leap_open(p):
    z, lift = _leap(p, 3)
    foot = (0.02, 0.05 * lift / 0.17, lift)
    reach = 0.5 - 0.5 * math.cos(2 * math.pi * 3 * p)
    return figure(hips=(0, 0, z), trunk=(-3, 2 * wave(p), 0), chest=(-8, 0, -5 * wave(p)), head=(-11, 2 * wave(p), 0), shrug=(26, 26),
                  hands=(raised(0.36, z=1.90 + 0.12 * reach), raised(0.36, z=1.90 + 0.12 * reach)), feet=(foot, foot), knees=0.35)


def sway(p):
    """Arms high, from side to side."""
    s = wave(p, 2)
    hand = lambda k: ((0.225 + 0.115 * s * k, -0.055, 1.995 - 0.03 * s * k), (1, -0.35, 0.1), (0.35 * s * k, -0.05, 1), (-0.1, -1, 0), 8)   # noqa: E731
    return figure(hips=(0.040 * s, 0, -0.030 * beat(p, 4)), trunk=(-3, 4 * s, 0), chest=(-6, 5 * s, 0), head=(-8, 5 * s, 4 * wave(p)), shrug=(24, 24),
                  hands=(hand(1), hand(-1)), knees=0.2)


def _sign(z, y, tilt, **rest):
    hand = ((0.250, y, z), (0.8, 0.2, -1), (-0.30, -0.35, 0.85), (-0.9, 0.1, 0.1), 72)
    return figure(hands=(hand, hand), board=tilt, **rest)


def sign_low(p):
    s = wave(p)
    return _sign(1.285 + 0.012 * wave(p, 2), -0.300, (0, 0.10, 1), hips=(0.020 * s, 0, 0), trunk=(1, -1.5 * s, 0), chest=(1, 1.2 * s, 4 * wave(p, 1, 0.2)),
                 head=(3, 0, 11 * wave(p, 1, 0.3)), shrug=(-3, -3))


def sign_high(p):
    b = 0.5 - 0.5 * math.cos(2 * math.pi * 5 * p)
    return _sign(1.880 + 0.085 * b, -0.150, (0, 0.04 + 0.06 * b, 1), hips=(0.025 * wave(p), 0, -0.030 * (1 - b)), trunk=(-2, -2 * wave(p), 0),
                 chest=(-4, 3 * wave(p), 4 * wave(p)), head=(-6, 0, 7 * wave(p, 1, 0.2)), shrug=(24, 24))


def sign_down(p):
    s = wave(p)
    return _sign(1.060, -0.285, (0, -0.35, 1), hips=(0.01 * s, 0.02, -0.06), trunk=(9, s, 0), chest=(8, 0, 2 * s), head=(-4 + 2 * s, 2 * s, 3 * s), shrug=(-3, -3))


# name: (seconds, movement). The groups are what the crowd shader picks from.
GROUPS = {
    "calm": {"idle": (5.0, idle), "folded": (5.6, folded), "akimbo": (5.2, akimbo), "rail": (6.0, rail)},
    "lively": {"clap": (3.6, clap), "cheer": (3.0, cheer), "pump": (3.4, pump), "clap_high": (3.2, clap_high), "roof": (3.2, roof), "shout": (3.6, shout),
               "point": (3.4, point)},
    "gasp": {"hands_on_head": (3.0, hands_on_head), "hands_on_mouth": (3.0, hands_on_mouth)},
    "roar": {"leap": (1.9, leap), "leap_open": (1.8, leap_open)},
    "title": {"sway": (2.8, sway), "cheer_on": (2.4, cheer)},
    "sign": {"sign_low": (4.4, sign_low), "sign_high": (3.0, sign_high), "sign_down": (3.0, sign_down)},
}


def frames(name, seconds, move):
    """(frames + 1, bones, 3, 4) in Godot's axes."""
    count = round(seconds * RATE)
    axes = np.array([[1, 0, 0], [0, 0, 1], [0, -1, 0]], float)
    out = np.empty((count + 1, len(BONES), 3, 4))
    for i in range(count):
        m = move(i / count)
        for k, bone in enumerate(BONES):
            out[i, k, :, :3] = axes @ m[bone][:3, :3] @ axes.T
            out[i, k, :, 3] = axes @ m[bone][:3, 3]
    out[count] = out[0]
    return out


def build():
    rows, clips, groups, start = [], [], {}, 0
    for group, moves in GROUPS.items():
        groups[group] = [len(clips), len(moves)]
        for name, (seconds, move) in moves.items():
            f = frames(name, seconds, move)
            clips.append({"name": name, "start": start, "frames": len(f) - 1, "seconds": seconds})
            rows.append(f.reshape(len(f), -1, 4))
            start += len(f)
    write_exr(GENERATED / "textures/crowd_motion.exr", np.concatenate(rows))
    write_json(GENERATED / "crowd.json", {"bones": BONES, "clips": clips, "groups": groups})
