"""Career champions' finishers, both entered from the front collar tie."""
from ..poses import Paired, at, merge, sym
from .basic import STANCE
from .grapples import D_TIEUP, TIEUP
from .reactions import DOWN_BACK, GROGGY
from .strikes import LARIAT_ARM
from .suplexes import SNAP_DIP_A, SNAP_HOOK_D, SNAP_LAND_A, SNAP_FALL_A, TUCKED, SLAP_D

# Roxy pushes off, winds up tight and opens the right arm on the final quarter turn.
LOAD = merge(STANCE, sym({"thigh.L": {"raise": 38}, "shin.L": {"bend": 52},
                           "forearm.L": {"bend": 108}, "fingers.L": {"curl": 80}}),
             {"spine": {"bend": 16}, "chest": {"turn": -28}})
SPIN = merge(LOAD, {"thigh.R": {"raise": 55}, "shin.R": {"bend": 96},
                    "thigh.L": {"raise": 8}, "shin.L": {"bend": 16}, "head": {"turn": 38}})
SWEEP = merge(STANCE, LARIAT_ARM, {"upper_arm.R": {"swing": 54}, "chest": {"turn": 18},
                                   "upper_arm.L": {"swing": -28}, "forearm.L": {"bend": 20}})
RECOIL = merge(SLAP_D, {"hips": {"bend": -38}, "neck": {"bend": -24},
                        "thigh.L": {"raise": 62}, "upper_arm.R": {"raise": 110}})
riot_spiral = Paired("riot_spiral", [
    (0.0, TIEUP, D_TIEUP),
    (0.23, at(LOAD, -0.13), at(GROGGY, 1.04, turn=180)),
    (0.39, at(SPIN, -0.08, 0.08, 85), at(GROGGY, 1.12, turn=180)),
    (0.52, at(SPIN, 0.07, 0.14, 180), at(STANCE, 1.12, turn=180)),
    (0.67, at(merge(SPIN, LARIAT_ARM), 0.25, 0.19, -82), at(STANCE, 1.09, turn=180), {"air_a": .08}),
    (0.8, at(SWEEP, 0.47, 0.24), at(STANCE, 1.04, turn=180), {"air_a": .04}),
    (0.94, at(merge(SWEEP, {"spine": {"bend": 22}}), 0.64, 0.27, 52),
     at(RECOIL, 1.28, turn=180), {"air_d": .38}),
    (1.12, at(LOAD, 0.68, 0.28, 65), at(merge(SLAP_D, sym({"thigh.L": {"raise": 72}})), 1.7, turn=180)),
    (1.32, at(LOAD, 0.68, 0.28, 36), at(SLAP_D, 1.75, turn=180)),
    (1.69, at(STANCE, 0.62), at(DOWN_BACK, 1.75, turn=180)),
], events={"impact": 0.8})

# Midnight suspends his opponent like a clock hand at twelve, points up,
# then takes both bodies over backwards in one accelerating arc.
HOLD = merge(STANCE, sym({"thigh.L": {"raise": 9, "spread": 14}, "shin.L": {"bend": 16}}),
             {"chest": {"bend": -8}, "head": {"bend": -26},
              "upper_arm.L": {"raise": 22, "swing": 76}, "forearm.L": {"bend": 110},
              "upper_arm.R": {"raise": 88, "swing": 62}, "forearm.R": {"bend": 45}})
TWELVE = merge(HOLD, {"upper_arm.R": {"raise": 132, "swing": 5}, "forearm.R": {"bend": 7}})
INVERTED = merge(TUCKED, {"hips": {"bend": 180}, "neck": {"bend": 12}})
last_chime = Paired("last_chime", [
    (0.0, TIEUP, D_TIEUP),
    (0.32, SNAP_DIP_A, at(SNAP_HOOK_D, .88, .23, 180)),
    (0.54, HOLD, at(merge(TUCKED, {"hips": {"bend": 115}}), .81, .26, 180), {"air_d": 1.12}),
    (0.79, HOLD, at(INVERTED, .19, .29, 180), {"air_d": 1.22}),
    (1.06, TWELVE, at(INVERTED, .19, .29, 180), {"air_d": 1.22}),
    (1.31, TWELVE, at(INVERTED, .19, .29, 180), {"air_d": 1.22}),
    (1.48, merge(HOLD, {"hips": {"bend": -24}}),
     at(merge(INVERTED, {"hips": {"bend": 199}}), -.48, .29, 180), {"air_d": 1.13}),
    (1.65, SNAP_FALL_A, at(merge(TUCKED, {"hips": {"bend": 234}}), -1.46, .29, 180), {"air_d": .72}),
    (1.76, SNAP_LAND_A, at(SLAP_D, -2.02, .29, 180)),
    (1.9, merge(SNAP_LAND_A, {"neck": {"bend": 21}}), at(SLAP_D, -2.07, .29, 180), {"air_d": .07}),
    (2.32, DOWN_BACK, at(DOWN_BACK, -2.07, .29, 180)),
], events={"impact": 1.76})

ALL = riot_spiral.anims() + last_chime.anims()
