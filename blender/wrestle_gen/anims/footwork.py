"""Ring movement. Bake feet against a moving floor, then export in place.

The floor travels one stride per loop. Godot matches playback to travel speed
and model height. Support, toe-off and recovery are authored in ankle space so
the support boot moves backwards at a constant speed, even as the knees load.
"""
from dataclasses import dataclass
from math import acos, atan2, cos, degrees, hypot, pi, sin, tau

from .. import rig
from ..poses import Anim, add, merge, sym
from .basic import GUARD_ARMS
from .reactions import CROUCH, DOWN_BACK, SIT_UP


@dataclass(frozen=True)
class Style:
    guard: dict
    # Standing hip height, dip on each breath, lead foot offset and cycle (frames).
    height: float
    dip: float
    lead: float
    frames: int
    # Torso rotation, forward pitch and arm drive at a run, entrance gesture.
    turn: float
    pitch: float
    pump: float
    entrance: dict


def arm(side, lift, swing, bend, twist=-25, curl=93):
    return {f"upper_arm.{side}": {"raise": lift, "swing": swing, "twist": twist},
            f"forearm.{side}": {"bend": bend}, f"fingers.{side}": {"curl": curl}}


# Different guards, centres of gravity and rhythms. The walkout uses a separate
# upper body so the wrestlers can play to the crowd before raising their guard.
STYLES = {
    "thunder_mack": Style(
        merge(arm("L", -34, 55, 96), arm("R", -40, 38, 127)), .923, .034, .15, 48, 13, 20, 35,
        sym(arm("L", -21, 11, 51, -35))),
    "zip_volta": Style(
        merge(arm("L", -25, 58, 80, -25, 55), arm("R", -36, 36, 123)), .922, .071, .18, 28, 19, 27, 44,
        merge(arm("L", -29, 30, 78), arm("R", -34, -5, 57))),
    "bruno_kessler": Style(
        sym(arm("L", -17, 34, 89, -19, 57)), .87, .019, .065, 70, 6, 29, 21,
        sym(arm("L", -23, 6, 29, -10))),
    "quetzal_neon": Style(
        merge(arm("L", -8, 61, 48, -18, 28), arm("R", -19, 30, 102)), .875, .051, .19, 36, 21, 25, 41,
        sym(arm("L", 30, 6, 20, -12, 12))),
    "silas_wren": Style(
        merge(arm("L", -32, 56, 75, -27, 33), arm("R", -41, 43, 109, -24, 42)), .853, .025, .21, 58, 12, 24, 26,
        merge(arm("L", -36, 12, 24), arm("R", -39, 40, 112, -29, 47))),
    "kai_breakwater": Style(
        merge(arm("L", -24, 49, 78, -33, 38), arm("R", -27, 24, 77)), .906, .044, .17, 46, 23, 18, 37,
        merge(arm("L", 17, 30, 86, -49, 23), arm("R", -36, 8, 26))),
    "overclock": Style(
        merge(arm("L", -36, 41, 125), arm("R", -18, 54, 70, -16, 40)), .932, .014, -.13, 62, 4, 15, 25,
        merge(arm("L", -31, 5, 16), arm("R", -24, 25, 88))),
    "nova_reyes": Style(
        merge(arm("L", -34, 46, 118), arm("R", -27, 56, 83)), .925, .055, -.15, 34, 16, 20, 39,
        merge(arm("L", -30, 8, 27), arm("R", 72, 12, 34, -24))),
    "roxy_ravage": Style(
        merge(arm("L", -25, 36, 114), arm("R", -36, 34, 126)), .881, .039, .145, 38, 16, 30, 39,
        merge(arm("L", -25, 0, 25), arm("R", 30, 22, 115, -55))),
    "vesper_crow": Style(
        sym(arm("L", -21, 42, 72, -18, 32)), .946, .012, .07, 86, 6, 14, 22,
        sym(arm("L", -28, -12, 14, -17, 31))),
    "marisol_vega": Style(
        merge(arm("L", -10, 47, 60), arm("R", -33, 35, 119)), .897, .065, .17, 32, 20, 24, 42,
        merge(arm("L", 61, 14, 14), arm("R", 39, 15, 29))),
    "rex_redline": Style(
        merge(arm("L", -30, 48, 98), arm("R", -31, 44, 121)), .914, .04, -.15, 40, 17, 29, 39,
        merge(arm("L", -33, 4, 36), arm("R", 12, 36, 97))),
    "amara_flint": Style(
        sym(arm("L", -15, 36, 106, -22, 83)), .875, .023, .09, 60, 9, 26, 29,
        sym(arm("L", -12, 16, 66))),
    "lucien_frost": Style(
        merge(arm("L", -25, 59, 65, -12, 30), arm("R", -36, 30, 112)), .89, .027, .19, 54, 14, 19, 33,
        merge(arm("L", 14, -5, 20, -12, 12), arm("R", -25, 23, 70))),
    "otis_graves": Style(
        merge(arm("L", -18, 54, 57, -21, 38), arm("R", -37, 25, 103)), .883, .029, .12, 64, 11, 28, 24,
        merge(arm("L", -34, -6, 18, -10, 26), arm("R", -25, 24, 81))),
    "mister_midnight": Style(
        sym(arm("L", -31, 44, 84, -22, 27)), .948, .016, .09, 82, 5, 12, 20,
        sym(arm("L", -13, -10, 28, -12, 14))),
}


# Planar two-link IK. Include the small knee bend present in the rest skeleton.
_THIGH = rig.tail("thigh.L") - rig.head("thigh.L")
_SHIN = rig.tail("shin.L") - rig.head("shin.L")
_A, _B = hypot(_THIGH.y, _THIGH.z), hypot(_SHIN.y, _SHIN.z)
_REST_A = atan2(-_THIGH.y, -_THIGH.z)
_REST_B = atan2(-_SHIN.y, -_SHIN.z)


def _leg(side, hip, forward, ankle, toe_angle):
    down = hip - ankle
    angle = (_A**2 + _B**2 - forward**2 - down**2) / (2 * _A * _B)
    knee = pi - acos(min(1, max(-1, angle)))
    thigh = atan2(forward, down) + atan2(_B * sin(knee), _A + _B * cos(knee))
    lift = degrees(thigh - _REST_A)
    bend = degrees(knee - (_REST_A - _REST_B))
    return {f"thigh.{side}": {"raise": lift}, f"shin.{side}": {"bend": bend},
            f"foot.{side}": {"flex": bend - lift + toe_angle}}


def _lower(hip, left, right):
    return merge({"hips": {"move": (0, 0, hip - rig.head("thigh.L").z)}},
                 _leg("L", hip, *left), _leg("R", hip, *right))


def _idle(name, style, tired=False):
    keys = []
    for i in range(9):
        phase = i * tau / 8
        rock = sin(phase)
        load = .5 - .5 * cos(2 * phase)
        hip = style.height - style.dip * load
        lead = style.lead
        legs = _lower(hip, (lead, .1, 0), (-lead, .1, 0))
        reach = style.turn * (1 if lead > 0 else -1)
        bend = 13 + 6 * load + (17 if tired else 0)
        chest = -reach + style.turn * .35 * rock
        body = {"spine": {"bend": bend * .6, "lean": style.turn * .28 * rock},
                "chest": {"bend": bend * .4, "turn": chest},
                "neck": {"bend": -bend * .4}, "head": {"turn": -chest * .8, "bend": -bend * .44},
                "clavicle.L": {"shrug": 3 + 5 * load, "reach": 6 + 5 * rock},
                "clavicle.R": {"shrug": 3 + 5 * load, "reach": 6 - 5 * rock}}
        if tired:
            body["head"]["bend"] = 3 + load * 11
        hands = merge(GUARD_ARMS, style.guard)
        arms = add(hands, {"forearm.L": {"bend": 6 * rock}, "forearm.R": {"bend": -6 * rock}})
        keys.append((round(i * style.frames / 8) / 30, merge(legs, arms, body)))
    return Anim(name, keys, loop=True, ground=False)


# One foot over a full cycle, starting at contact. Ankle positions are
# (forward, up, toe pitch). Roll off the toe, fold the heel, then reach ahead.
_WALK = [(.34 - .064 * i, .1, 0) for i in range(11)] + [
    (-.36, .142, -10), (-.407, .193, -25), (-.424, .231, -39), (-.396, .258, -51),
    (-.326, .276, -55), (-.22, .262, -48), (-.088, .233, -36), (.042, .192, -22),
    (.164, .159, -9), (.277, .138, 3), (.357, .134, 12), (.394, .128, 15), (.386, .114, 9)]
_RUN = [(.328 - .164 * i, .1, 0) for i in range(5)] + [
    (-.458, .203, -28), (-.557, .352, -53), (-.590, .485, -68), (-.531, .554, -76),
    (-.433, .565, -78), (-.310, .531, -75), (-.185, .454, -66), (-.071, .389, -53),
    (.050, .349, -39), (.163, .337, -28), (.279, .337, -16), (.392, .329, 0),
    (.455, .291, 7), (.455, .235, 12), (.418, .171, 11)]


def _step(name, style, mode):
    running = mode == "run"
    feet = _RUN if running else _WALK
    n = len(feet)
    keys = []
    for i in range(n + 1):
        phase = tau * i / n
        swing = cos(phase)
        if running:
            # Load slightly before mid-stance. With equal neighbouring knee
            # angles Godot drops the compression key, making the boot slide.
            hip = .895 - .091 * cos(2 * (phase - .18 * pi))
            pitch = style.pitch + 3 * sin(phase * 2)
            arms = merge(arm("L", -39, 17 - style.pump * swing, 89 - 18 * swing),
                         arm("R", -39, 17 + style.pump * swing, 89 + 18 * swing))
        else:
            hip = .862 + .063 * sin(phase + .05)**2
            if mode == "entrance":
                pitch = 2 + 2 * cos(phase * 2)
                arms = merge(sym(arm("L", -32, 5, 26)), style.entrance)
                drive = .46 * style.pump
            else:
                pitch = 14 + 3 * cos(phase * 2)
                arms = merge(GUARD_ARMS, style.guard)
                drive = 6
            arms = add(arms, {"upper_arm.L": {"swing": -drive * swing},
                              "upper_arm.R": {"swing": drive * swing}})
        legs = _lower(hip, feet[i % n], feet[(i + n // 2) % n])
        turn = style.turn * swing
        torso = {"spine": {"bend": pitch * .65, "lean": 3 * sin(phase)},
                 "chest": {"bend": pitch * .35, "turn": turn},
                 "neck": {"bend": -pitch * .4},
                 "head": {"bend": -pitch * .51, "turn": -turn * .8}}
        keys.append((i / 30, merge(legs, torso, arms)))
    stride = (feet[0][0] - feet[1][0]) * n
    return Anim(f"{mode}_{name}", keys, loop=True, ground=False, stride=round(stride, 4))


# A low guard and a hand-assisted rise for the last stretch of a match.
TIRED = Style(merge(arm("L", -36, 22, 81, -26, 48), arm("R", -32, 15, 47, -18, 32)),
              .891, .043, .12, 54, 10, 0, 0, {})
idle_tired = _idle("idle_tired", TIRED, True)
getup_tired = Anim("getup_tired", [
    (0, DOWN_BACK),
    (.20, add(DOWN_BACK, {"chest": {"bend": 22}, "head": {"bend": 18}, "spine": {"turn": 14}})),
    (.47, merge(SIT_UP, {"spine": {"turn": 20, "lean": 13}, "head": {"bend": 16},
                         "upper_arm.R": {"swing": 31}, "forearm.R": {"bend": 59}})),
    (.8, add(CROUCH, {"chest": {"turn": 16}, "head": {"bend": 17}, "upper_arm.L": {"swing": -13}})),
    (1.03, add(CROUCH, {"thigh.L": {"raise": -38}, "thigh.R": {"raise": -38},
                         "shin.L": {"bend": -48}, "shin.R": {"bend": -48}, "head": {"bend": 16}})),
    (1.2, idle_tired.keys[0][1]),
])

ALL = [idle_tired, getup_tired]
for _name, _style in STYLES.items():
    ALL.append(_idle("idle_" + _name, _style))
    ALL.extend(_step(_name, _style, mode) for mode in ("walk", "run", "entrance"))
