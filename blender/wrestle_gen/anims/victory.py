"""Post-bell portraits. Gather, hit the pose on the sustained brass, then
acknowledge the stands and settle without returning to a fighting stance.
"""
from ..poses import Anim, add, merge, sym
from .basic import STANCE
from .strikes import FLEX
from .taunts import (ARM_UP_L, ARM_UP_R, CHARGE, FISTS, HIP_L, HIPS_BOTH, OPEN,
                     POINT, POWERED, ROAR, ROBOT, SHAKA, SKY, THINK, ZAP_FIRE)


def arm(side, lift, elbow, turn=0, swing=0):
    return {f"upper_arm.{side}": {"raise": lift, "swing": swing, "twist": turn},
            f"forearm.{side}": {"bend": elbow}}


# Keep a wide planted base through the whole shot, including the wind-up.
BASE = sym({"thigh.L": {"raise": 10, "spread": 14, "twist": 10},
            "shin.L": {"bend": 14}, "foot.L": {"flex": 4}, "toe.L": {"flex": 0}})
CHEST = {"spine": {"bend": 1}, "chest": {"bend": -9}, "neck": {"bend": 9},
         "head": {"bend": 10}}
WINGS = merge(STANCE, OPEN, sym(arm("L", 54, 12, 12, -12)))
SALUTE = merge(SKY, FISTS, arm("R", 103, 12, -10))
POSES = {
    "thunder_mack": (CHARGE, merge(FLEX, FISTS, arm("R", 93, 10, -48)), 18),
    "zip_volta": (ZAP_FIRE, merge(WINGS, arm("L", 94, 5), arm("R", 18, 8), {"chest": {"lean": 8}}), -25),
    "bruno_kessler": (ROAR, merge(FLEX, FISTS, sym(arm("L", 52, 112, -73))), 14),
    "quetzal_neon": (POWERED, WINGS, -20),
    "silas_wren": (THINK, POINT, 8),
    "kai_breakwater": (HIPS_BOTH, merge(SHAKA, arm("L", 78, 22, -20)), 24),
    "overclock": (CHARGE, merge(ROBOT, ARM_UP_L, ARM_UP_R, FISTS), -32),
    "nova_reyes": (HIPS_BOTH, merge(SKY, arm("R", 106, 5)), 20),
    "roxy_ravage": (SALUTE, merge(FLEX, HIP_L, arm("R", 56, 122, -68), {"chest": {"lean": -8}}), -16),
    "vesper_crow": (THINK, merge(STANCE, OPEN, sym(arm("L", 5, 44, -76, 19))), -12),
    "marisol_vega": (POWERED, merge(WINGS, arm("L", 92, 9), arm("R", 28, 10)), 29),
    "rex_redline": (ROAR, merge(POINT, HIP_L, arm("R", 84, 35, -34)), -17),
    "amara_flint": (FLEX, merge(SALUTE, arm("L", 18, 113, -72)), 18),
    "lucien_frost": (HIPS_BOTH, merge(WINGS, arm("L", -12, 64, -26), arm("R", 16, 8)), -30),
    "otis_graves": (CHARGE, merge(STANCE, OPEN, arm("R", 71, 47, -50), arm("L", -27, 20)), -24),
    "mister_midnight": (THINK, merge(WINGS, sym(arm("L", 24, 18, -60, 12))), 12),
}


def victory(name, gather, pose, glance):
    start = merge(gather, BASE)
    hero = merge(pose, BASE, CHEST)
    # A quick overshoot on the accent, followed by a slower breath.
    return Anim("victory_" + name, [
        (0, start),
        (0.32, add(start, {"chest": {"bend": 7}, "head": {"bend": 8}})),
        (0.71, add(hero, {"chest": {"bend": -4}, "head": {"bend": -15}})),
        (0.95, hero),
        (1.5, add(hero, {"head": {"turn": glance}, "chest": {"turn": glance * .25}})),
        (1.95, add(hero, {"head": {"turn": glance, "bend": 6}})),
        (2.5, add(hero, {"chest": {"bend": -3}})),
        (3.0, hero),
    ])


ALL = [victory(name, *poses) for name, poses in POSES.items()]
