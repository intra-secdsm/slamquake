"""Being hit: recoils, knockdowns, lying down, getting up, groggy."""
from ..poses import Anim, add, merge, mirror, sym
from .basic import STANCE
from .strikes import BLOCK


def _head_hit(name, jab=False):
    # The chin snaps round first. The shoulders follow a few frames later,
    # then the hands come back up as the weight settles over the knees.
    snap = add(STANCE, {"head": {"bend": -18 if jab else -27, "turn": 23, "lean": 7},
                        "neck": {"bend": -8}, "chest": {"bend": -9, "turn": 7},
                        "upper_arm.L": {"raise": 12}, "forearm.R": {"bend": -9}})
    follow = add(STANCE, {"head": {"bend": -9, "turn": 13},
                          "chest": {"bend": -11, "turn": 12 if jab else 21},
                          "spine": {"bend": -5, "lean": 5}, "clavicle.R": {"reach": 7},
                          "upper_arm.L": {"raise": 18, "swing": -13},
                          "forearm.L": {"bend": -16 if jab else -38},
                          "forearm.R": {"bend": -19}})
    catch = add(STANCE, {"head": {"bend": 6, "turn": -5}, "chest": {"turn": 5},
                         "spine": {"bend": 4}, "clavicle.L": {"shrug": 5}})
    keys = [(0.0, STANCE), (0.067, snap), (0.133, follow), (0.233 if jab else 0.3, catch), (0.4, STANCE)]
    return Anim(name, [(t, mirror(pose) if jab else pose) for t, pose in keys])


hit_head = _head_hit("hit_head")
hit_jab = _head_hit("hit_jab", jab=True)

guard_hit = Anim("guard_hit", [
    (0.0, BLOCK),
    (0.067, add(BLOCK, {"chest": {"bend": -9}, "head": {"bend": 6},
                        "clavicle.L": {"reach": -7}, "clavicle.R": {"reach": -5}})),
    (0.167, add(BLOCK, {"spine": {"bend": 4}, "chest": {"turn": 4},
                        "clavicle.L": {"shrug": 4}})),
    (0.3, BLOCK),
])

hit_body = Anim("hit_body", [
    (0.0, STANCE),
    (0.067, add(STANCE, {"hips": {"move": (0, -0.05, 0)}, "spine": {"bend": 14},
                         "chest": {"bend": 5}, "neck": {"bend": -11}})),
    (0.167, add(STANCE, sym({"thigh.L": {"raise": 13}, "shin.L": {"bend": 21},
                             "foot.L": {"flex": 8}, "forearm.L": {"bend": -29}}),
                {"hips": {"move": (0, -0.05, 0)}, "spine": {"bend": 21},
                 "chest": {"bend": 18, "turn": -9}, "head": {"bend": 12}})),
    (0.3, add(STANCE, {"spine": {"bend": 10}, "head": {"bend": 14},
                       "upper_arm.R": {"swing": -18}, "forearm.R": {"bend": -12}})),
    (0.45, STANCE),
])

DOWN_BACK = merge(sym({
    "thigh.L": {"raise": 15, "spread": 10, "twist": 15},
    "shin.L": {"bend": 25},
    "foot.L": {"flex": -20},
    "clavicle.L": {"shrug": 0},
    "upper_arm.L": {"raise": 30, "swing": -10, "twist": 0},
    "forearm.L": {"bend": 25},
    "fingers.L": {"curl": 35},
}), {
    "hips": {"bend": -90},
    "spine": {"bend": 3},
    "head": {"bend": 8, "turn": 10},
})

down = Anim("down", [
    (0.0, DOWN_BACK),
    (1.0, add(DOWN_BACK, {"chest": {"bend": 3}, "head": {"turn": -6}})),
    (2.0, DOWN_BACK),
], loop=True)

RECOIL = add(STANCE, {"head": {"bend": -30}, "chest": {"bend": -20}, "spine": {"bend": -8},
                      "hips": {"bend": -8},
                      "upper_arm.L": {"raise": 45, "swing": -10},
                      "upper_arm.R": {"raise": 45, "swing": -10},
                      "forearm.L": {"bend": -60}, "forearm.R": {"bend": -60}})

FALLING = merge(DOWN_BACK, sym({
    "thigh.L": {"raise": 40},
    "shin.L": {"bend": 35},
    "upper_arm.L": {"raise": 60, "swing": 10},
}), {"hips": {"bend": -55}, "head": {"bend": 20}})


def _fall(name, descent, leg_lift):
    # Same landing cue, bounce and recovery window for every knockdown.
    contact = merge(DOWN_BACK, sym({"upper_arm.L": {"raise": 56}, "forearm.L": {"bend": 9},
                                    "thigh.L": {"raise": leg_lift}}), {"head": {"bend": 15}})
    rebound = add(contact, {"chest": {"bend": 7}, "neck": {"bend": 8},
                            "thigh.L": {"raise": 10}, "shin.R": {"bend": 12}})
    return Anim(name, [(0.0, STANCE), *descent, (0.5, contact), (0.6, rebound),
                       (0.8, DOWN_BACK)], events={"impact": 0.5})


knockdown = _fall("knockdown", [(0.12, RECOIL), (0.38, FALLING)], 30)

# The shoulder catches one side first. The knees buckle before the back lands.
fall_tackle = _fall("fall_tackle", [
    (0.1, add(STANCE, {"chest": {"turn": 20, "bend": -15}, "neck": {"bend": -14},
                       "upper_arm.L": {"raise": 28}, "forearm.L": {"bend": -48}})),
    (0.233, merge(FALLING, {"hips": {"bend": -17}, "spine": {"bend": 10, "turn": 9},
                            "thigh.L": {"raise": 59}, "shin.L": {"bend": 79},
                            "thigh.R": {"raise": 71}, "shin.R": {"bend": 83},
                            "upper_arm.R": {"raise": 5, "swing": 38}})),
    (0.4, merge(FALLING, {"chest": {"turn": 6}, "thigh.R": {"raise": 58},
                          "upper_arm.L": {"swing": -12}})),
], 24)

# A dropkick lifts both feet. The heels swing past the hips as the arms spread.
fall_dropkick = _fall("fall_dropkick", [
    (0.1, merge(RECOIL, {"hips": {"bend": -14}, "neck": {"bend": 8}}), {"air": 0.055}),
    (0.233, merge(FALLING, {"hips": {"bend": -36}, "thigh.L": {"raise": 24},
                            "thigh.R": {"raise": 13}, "shin.R": {"bend": 18},
                            "upper_arm.R": {"raise": 85}}), {"air": 0.19}),
    (0.4, merge(FALLING, {"hips": {"bend": -74}, "thigh.L": {"raise": 51},
                          "shin.L": {"bend": 21}, "upper_arm.L": {"raise": 82}}), {"air": 0.21}),
], 46)

SIT_UP = merge(sym({
    "thigh.L": {"raise": 70, "spread": 12, "twist": 10},
    "shin.L": {"bend": 110},
    "foot.L": {"flex": 10},
    "upper_arm.L": {"raise": -30, "swing": -35, "twist": 0},
    "forearm.L": {"bend": 10},
    "fingers.L": {"curl": 10},
}), {"hips": {"bend": -40}, "spine": {"bend": 20}, "chest": {"bend": 15}, "head": {"bend": 5}})

CROUCH = merge(sym({
    "thigh.L": {"raise": 105, "spread": 10, "twist": 10},
    "shin.L": {"bend": 125},
    "foot.L": {"flex": 22},
    "upper_arm.L": {"raise": -30, "swing": 40, "twist": -10},
    "forearm.L": {"bend": 40},
    "fingers.L": {"curl": 60},
}), {"hips": {"bend": 15}, "spine": {"bend": 25}, "chest": {"bend": 10}, "head": {"bend": -20}})

getup = Anim("getup", [
    (0.0, DOWN_BACK),
    (0.4, SIT_UP),
    (0.8, CROUCH),
    (1.2, STANCE),
])

GROGGY = merge(STANCE, sym({
    "upper_arm.L": {"raise": -40, "swing": 10, "twist": 0},
    "forearm.L": {"bend": 30},
    "fingers.L": {"curl": 40},
    "thigh.L": {"raise": 12},
    "shin.L": {"bend": 22},
}), {"spine": {"bend": 18}, "chest": {"bend": 12}, "head": {"bend": 20}})

groggy = Anim("groggy", [
    (0.0, add(GROGGY, {"hips": {"lean": 6}, "head": {"lean": -8}})),
    (0.8, add(GROGGY, {"hips": {"lean": -6}, "head": {"lean": 8}})),
    (1.6, add(GROGGY, {"hips": {"lean": 6}, "head": {"lean": -8}})),
], loop=True)

ALL = [hit_head, hit_jab, guard_hit, hit_body, down, knockdown, fall_tackle, fall_dropkick, getup, groggy]
