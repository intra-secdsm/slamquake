"""Signature variations on the shared throws. Reuse the entry and recovery
so root travel and the transition back to locomotion agree with the base move.
"""
from ..poses import Paired, at, merge, sym
from .power_moves import (piledriver, powerslam, neckbreaker, PD_LIFT_A, PD_INVERTED_D,
                          PS_CARRY_A, PS_CARRY_D, NB_LOCK_A, NB_FACELOCK_D, NB_SIDE)
from .suplexes import snap_suplex, gutwrench, SNAP_LIFT_A, TUCKED, GUT_LIFT_A, GUT_HELD_D


def variation(name, move, start, stop, keys):
    """Replace the interval between two keys and shift the landing and recovery together."""
    delay = keys[-1][0] - move.keys[stop][0]
    recovery = [(t + delay, *pose) for t, *pose in move.keys[stop + 1:]]
    return Paired(name, move.keys[:start] + keys + recovery,
                  events={"impact": move.events["impact"] + delay})


# Vesper freezes the inverted lift, looks up, then takes a short hop into the drop.
toll = variation("death_knell", piledriver, 4, 4, [
    (1.24, merge(PD_LIFT_A, {"head": {"bend": -25}}), at(PD_INVERTED_D, .30, turn=180), {"air_d": .55}),
    (1.47, merge(PD_LIFT_A, sym({"thigh.L": {"raise": 34}, "shin.L": {"bend": 50}})),
     at(PD_INVERTED_D, .32, turn=180), {"air_d": .42}),
    (1.68, PD_LIFT_A, at(PD_INVERTED_D, .34, turn=180), {"air_a": .16, "air_d": .74}),
])

# Marisol vaults over the locked shoulder with both feet off the canvas.
bloom = variation("full_bloom", neckbreaker, 3, 3, [
    (.58, at(merge(NB_LOCK_A, {"upper_arm.R": {"raise": 103}}), .32, NB_SIDE, 180),
     at(NB_FACELOCK_D, .8, turn=180)),
    (.77, at(merge(NB_LOCK_A, sym({"thigh.L": {"raise": 76}, "shin.L": {"bend": 23}})), .35, NB_SIDE, 180),
     at(NB_FACELOCK_D, .8, turn=180), {"air_a": .52, "air_d": .09}),
    (.94, *neckbreaker.keys[3][1:]),
])

# Rex dips twice like a revving motor before the snap.
clutch = variation("overdrive", snap_suplex, 3, 3, [
    (.46, *snap_suplex.keys[1][1:]),
    (.60, *snap_suplex.keys[2][1:]),
    (.78, merge(SNAP_LIFT_A, {"head": {"bend": -19}}),
     at(merge(TUCKED, {"hips": {"bend": 125}}), .66, .24, 180), {"air_d": 1.12, "air_a": .12}),
])

# Amara turns broadside to display the catch, squares up and lunges.
foundry = variation("hammer_fall", powerslam, 4, 4, [
    (.94, at(PS_CARRY_A, .11, turn=48), at(PS_CARRY_D, .47, .22, -42), {"air_d": 1.0}),
    (1.21, *powerslam.keys[4][1:]),
    (1.36, *powerslam.keys[4][1:3], {"air_a": .17, "air_d": 1.15}),
])

# Lucien rocks his captive to one side, then arches into a gutwrench.
ice = variation("cold_front", gutwrench, 4, 4, [
    (.98, merge(GUT_LIFT_A, {"chest": {"lean": 17}}),
     at(GUT_HELD_D, .42, -.18, 160), {"air_d": 1.08}),
    (1.24, *gutwrench.keys[4][1:]),
])

ALL = [clip for move in (toll, bloom, clutch, foundry, ice) for clip in move.anims()]
