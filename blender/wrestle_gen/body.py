"""Procedural wrestler body, hair and eyes.

The body is one signed-distance shape built from bone-tagged primitives. Its base mesh
is polygonized once; body-type blend shapes are made by projecting that same mesh onto
variant shapes (heavier, more muscular, gut...), so every variant shares topology and
can be mixed freely in Godot.

Per-vertex data consumed by the Godot wrestler shader:
  UV0   = (rest_x * 0.25 + 0.5, rest_z * 0.25)        rest-pose position (front plane)
  UV1   = (limb_t, rest_y * 0.25 + 0.5)               0..1 along arm/leg chain, depth
  Color = (arm, leg, head+neck, torso) region weights (linear float)
"""
import bmesh
import bpy
import numpy as np

from . import rig
from .sdf import (Prim, Shape, _frame, ellipsoid, eye_slot, half_space, polygonize, rbox, round_cone, slab,
                  sphere)

BASE_PARAMS = dict(mass=0.0, muscle=0.4, gut=0.0, kneepads=0.0)
# Blend shape name -> parameter overrides relative to BASE_PARAMS.
BLEND_SHAPES = {
    "heavy": dict(mass=1.0),
    "slim": dict(mass=-1.0),
    "muscle": dict(muscle=1.0),
    "gut": dict(gut=1.0),
    "kneepads": dict(kneepads=1.0),
    "fem": dict(fem=1.0),
    "barefoot": dict(barefoot=1.0),
    # the navel filled in, for a championship belt plate to lie flat over (see build_body)
    "belted": dict(navel=0.0),
}
# Face shapes: one blend shape per feature, built at +1 and driven from -1 to +1 in the game
# (a negative weight runs the same change backwards). They only move the face, so the hair
# still fits; the facial-hair meshes carry the same shapes and follow the jaw, chin and lips.
FACE_SHAPES = {
    "face_jaw": dict(jaw=1.0),          # + wide and square, - narrow and tapered
    "face_chin": dict(chin=1.0),        # + long and jutting, - short
    "face_nose": dict(nose=1.0),        # + big and broad, - small
    "face_brow": dict(brow=1.0),        # + heavy ridge over deep-set eyes, - smooth
    "face_cheeks": dict(cheeks=1.0),    # + full, - gaunt
    "face_eyes": dict(eyes=1.0),        # + wide open, - narrow
    "face_lips": dict(lips=1.0),        # + full, - thin
}
BLEND_SHAPES.update(FACE_SHAPES)
NAVEL_Z = 1.107         # height of the navel (body_shape); "belted" moves nothing further
NAVEL_REACH = 0.03      # than this from it
FACE_FLOOR = 1.6        # the face shapes change nothing below this height

BODY_BOUNDS = ((-0.95, -0.42, -0.03), (0.95, 0.3, 2.0))
ARM_CHAIN = ["upper_arm", "forearm", "hand", "fingers"]
LEG_CHAIN = ["thigh", "shin", "foot", "toe"]


def _t(v):
    return tuple(float(x) for x in v)


def _dir(bone):
    return _t((rig.tail(bone) - rig.head(bone)).normalized())


# ------------------------------------------------------------------ shapes

def _unit(v):
    v = np.asarray(v, np.float64)
    return v / np.linalg.norm(v)


def _surface_y(shape, x, z, front=True):
    """Depth (y) of a shape's surface at (x, z), found by marching in from the front or the back."""
    ys = np.arange(-0.3, 0.3, 0.0005, dtype=np.float32)
    if not front:
        ys = ys[::-1]
    d = shape.eval(np.stack([np.full_like(ys, x), ys, np.full_like(ys, z)], 1))
    return float(ys[np.argmax(d < 0)])


def _hand_frame(side):
    """Wrist position and the hand's axes: along the hand, across it towards the little
    finger, and out of the palm."""
    s = rig.side_sign(side)
    wrist = np.array(rig.head(f"hand.{side}"))
    along = _unit(rig.tail(f"hand.{side}") - rig.head(f"hand.{side}"))
    palm = np.array([-s * 0.64, 0.0, -0.76])
    palm = _unit(palm - along * (along @ palm))
    return wrist, along, np.cross(along, palm) * s, palm


# Fingers from the index to the little finger: (offset across the hand, how far the knuckle
# sits back from the middle one, length, radius, splay in degrees).
FINGERS = [(-0.0345, 0.004, 0.082, 0.0122, -3.0), (-0.0115, 0.0, 0.091, 0.0125, -0.5),
           (0.0115, 0.003, 0.085, 0.012, 2.0), (0.0338, 0.011, 0.068, 0.0108, 5.0)]
# Each finger's three joints: (share of its length, bend towards the palm at rest in degrees).
PHALANGES = [(0.45, 7.0), (0.30, 20.0), (0.25, 32.0)]

EYE = (0.032, -0.0785, 1.79)
EYE_RADIUS = 0.0135


def body_shape(mass=0.0, muscle=0.4, gut=0.0, kneepads=0.0, fem=0.0, barefoot=0.0, navel=1.0,
               jaw=0.0, chin=0.0, nose=0.0, brow=0.0, cheeks=0.0, eyes=0.0, lips=0.0):
    """fem 0..1 morphs to a feminine build on the same skeleton: narrower shoulders and
    ribcage, slimmer neck and arms, a defined waist above wider hips, fuller thighs and
    glutes, a bust, smaller hands and feet, and a feminine face: a narrow jaw and small chin,
    a smooth brow, a small nose, fuller lips and cheeks, and larger eyes tilted up at the outer
    corners. barefoot 0..1 swaps the wrestling boots for bare feet. navel 0 leaves the navel
    out (a gut fills it in anyway). jaw, chin, nose, brow,
    cheeks, eyes and lips (-1..1) vary the face from one wrestler to the next (FACE_SHAPES)."""
    mt = 1 + (0.22 if mass > 0 else 0.15) * mass   # torso girth
    ml = 1 + (0.17 if mass > 0 else 0.14) * mass   # limb girth
    mu = 0.55 + 0.75 * muscle                      # muscle bulk
    fs = 1 - 0.12 * fem                            # shoulder, ribcage and upper back width
    fg = 1 - 0.14 * fem                            # neck and arm girth
    fx = 1 - 0.08 * fem                            # hands and feet
    # how sharply the muscles are cut: lean and muscular bodies are, heavy and soft ones aren't
    cut = float(np.clip(0.45 + 0.75 * muscle - 0.9 * max(mass, 0.0) - gut - 0.3 * fem, 0.0, 1.3))
    boot = 1.0 - barefoot
    V = rig.Vector
    P = []

    def add(fn, bone, k=0.03, **kw):
        P.append(Prim(fn, bone, k, **kw))

    def sub(fn, bone, k=0.01, **kw):
        P.append(Prim(fn, bone, k, op="sub", **kw))

    def front(x, z):
        return _surface_y(Shape(P), x, z)

    def back(x, z):
        return _surface_y(Shape(P), x, z, front=False)

    # ---------------------------------------------------------------- torso masses
    add(ellipsoid, "hips", 0.04, c=(0, 0.015, 1.00),
        radii=((0.158 + 0.037 * fem) * mt, (0.12 + 0.008 * fem) * mt, 0.125))
    add(ellipsoid, "spine", 0.05, c=(0, 0.005, 1.16),
        radii=(0.148 * mt * (1 - 0.17 * fem), 0.108 * mt * (1 - 0.06 * fem), 0.15))
    # the flanks: a man's waist runs almost straight down into the hips
    add(ellipsoid, "spine", 0.05, c=(0, 0.008, 1.085),
        radii=(0.153 * mt * (1 - 0.2 * fem), 0.104 * mt * (1 - 0.1 * fem), 0.11))
    add(ellipsoid, "chest", 0.05, c=(0, 0.0, 1.36), radii=(0.18 * mt * fs, 0.125 * mt * fs, 0.17))
    add(ellipsoid, "chest", 0.04, c=(0, 0.005, 1.465),
        radii=((0.2 * mt + 0.02 * muscle) * fs, 0.115 * mt, 0.10))
    add(ellipsoid, "spine", 0.05, c=(0, -0.075 * mt, 1.22), radii=(0.10 * fs, 0.04, 0.13))
    if gut > 0:
        add(ellipsoid, "spine", 0.07, c=(0, -0.05 - 0.06 * gut, 1.14),
            radii=(0.15 + 0.03 * gut, 0.08 + 0.07 * gut, 0.13 + 0.04 * gut))
    add(round_cone, "neck", 0.04, a=(0, 0.018, 1.49), b=(0, 0.006, 1.71),
        r1=0.078 * (1 + 0.3 * muscle) * ml * (1 - 0.2 * fem), r2=0.063 * ml * (1 - 0.17 * fem))

    for s in (1.0, -1.0):
        side = "L" if s > 0 else "R"
        # glutes, lats, the shoulder girdle and the slope of the traps up to the neck
        add(ellipsoid, "hips", 0.035, c=(s * (0.078 + 0.01 * fem), 0.072 + 0.008 * fem, 0.935),
            radii=((0.086 + 0.012 * fem) * ml, (0.078 + 0.014 * fem) * mt, 0.097 + 0.01 * fem))
        add(round_cone, "chest", 0.04, a=(s * 0.15 * mt * fs, 0.04, 1.42), b=(s * 0.105 * mt, 0.05, 1.17),
            r1=0.062 * (0.5 + 0.5 * mu) * fs, r2=0.03)
        add(ellipsoid, "chest", 0.04, c=(s * 0.135 * mt * fs, 0.01, 1.37), radii=(0.05 * fs, 0.085 * fs, 0.1))
        add(ellipsoid, f"clavicle.{side}", 0.05, c=(s * 0.07, 0.035, 1.53),
            radii=(0.10 * mu * fg, 0.06 * mu * fg, 0.06 * mu * fg))
        add(round_cone, f"clavicle.{side}", 0.035, a=(s * 0.05, 0.035, 1.585), b=(s * 0.165 * fs, 0.04, 1.54),
            r1=0.036 * (0.7 + 0.5 * mu) * fg, r2=0.034 * (0.7 + 0.5 * mu) * fg)
        # shoulder blades and the flanks above the hips
        add(ellipsoid, "chest", 0.035, c=(s * 0.098 * fs, 0.088 * mt, 1.425),
            radii=(0.062 * fs, 0.03 * mu, 0.07))

    # ---------------------------------------------------------------- chest and stomach
    for s in (1.0, -1.0):
        side = "L" if s > 0 else "R"
        # Blend broadly across the sternum to keep the centre smooth at full muscle.
        add(ellipsoid, "chest", 0.020, c=(s * 0.09 * fs, -0.086 * mt - 0.003 * cut * (1 - fem), 1.416),
            radii=(0.1 * mu * fs, 0.05 * mu, 0.07 * mu), frame=_frame((1.0, 0.12 * s, 0.2 * s)))
        add(round_cone, "chest", 0.03, a=(s * 0.10 * fs, -0.07 * mt, 1.44), b=(s * 0.185 * fs, -0.012, 1.485),
            r1=0.05 * mu, r2=0.036 * mu)
        if fem > 0:
            # bust: a teardrop from the upper chest to a fuller lower curve, rising out
            # of the chest as fem grows
            add(round_cone, "chest", 0.05, a=(s * 0.07, -0.02 - 0.03 * fem, 1.45),
                b=(s * 0.085, -0.04 - 0.055 * fem, 1.36), r1=0.04, r2=0.05)
        # collarbone
        add(round_cone, f"clavicle.{side}", 0.014,
            a=(s * 0.022, -0.066 * mt, 1.512), b=(s * 0.165 * fs, -0.022, 1.538), r1=0.0105, r2=0.0095)
    if cut > 0.05:
        # six-pack: four rows of blocks standing a little out of the stomach wall
        for i, (z, rz) in enumerate(((1.300, 0.027), (1.242, 0.027), (1.184, 0.027), (1.117, 0.036))):
            for s in (1.0, -1.0):
                x, rx, ry = s * (0.036 - 0.002 * i), 0.034 - 0.002 * i, 0.012
                add(ellipsoid, "spine", 0.016, c=(x, front(x, z) + ry * (1.0 - 0.58 * cut), z), radii=(rx, ry, rz))
        # Obliques sweep inwards from the lower ribs towards the waist.
        for s in (1.0, -1.0):
            x = s * 0.092 * fs
            add(ellipsoid, "spine", 0.018, c=(x, front(x, 1.226) + 0.016 - 0.007 * cut, 1.226),
                radii=(0.082, 0.018, 0.024), axis=(s * 0.25, 0, 1))
        # the furrow down the spine
        zs = (1.06, 1.14, 1.22, 1.30, 1.38, 1.46, 1.52)
        pts = [(0.0, back(0, z) + 0.0125, z) for z in zs]
        for a, b in zip(pts, pts[1:]):
            sub(round_cone, "spine" if b[2] <= 1.30 else "chest", 0.03, a=a, b=b,
                r1=0.016 + 0.004 * cut, r2=0.016 + 0.004 * cut)
    if gut < 0.5 and navel > 0.5:
        sub(sphere, "spine", 0.008, c=(0, front(0, NAVEL_Z) - 0.002, NAVEL_Z), r=0.0065)

    # ---------------------------------------------------------------- neck
    for s in (1.0, -1.0):
        # the strap muscles from behind the ears down to the collarbones
        add(round_cone, "neck", 0.02, a=(s * 0.016, -0.058 * (0.9 + 0.1 * mt), 1.525),
            b=(s * 0.066, 0.012, 1.70), r1=0.017 * fg, r2=0.015 * fg)
    if fem < 1.0:
        add(ellipsoid, "neck", 0.015, c=(0, front(0, 1.612) + 0.009 + 0.004 * fem, 1.612), radii=(0.01, 0.011, 0.016))

    # ---------------------------------------------------------------- head
    # The skull stays the same for everyone (the hair is built on it); the face is what varies.
    add(ellipsoid, "head", 0.03, c=(0, 0.012, 1.80), radii=(0.083, 0.098, 0.10))
    add(ellipsoid, "head", 0.03, c=(0, -0.035, 1.745),
        radii=(0.066 - 0.011 * fem + 0.003 * cheeks, 0.07 - 0.002 * fem, 0.08 - 0.004 * fem))
    # chin and muzzle
    chin_y, chin_z = -0.087 + 0.003 * fem - 0.005 * chin, 1.686 + 0.005 * fem - 0.006 * chin
    add(ellipsoid, "head", 0.018, c=(0, chin_y, chin_z),
        radii=(0.029 - 0.012 * fem + 0.004 * jaw + 0.002 * chin, 0.021 - 0.004 * fem + 0.004 * chin,
               0.022 - 0.005 * fem + 0.005 * chin))
    add(ellipsoid, "head", 0.02, c=(0, -0.078 + 0.003 * fem, 1.730), radii=(0.034 - 0.004 * fem, 0.022, 0.024 - 0.002 * fem))
    # the bridge between the brows, and a rounder forehead on a feminine face
    add(ellipsoid, "head", 0.02, c=(0, -0.089 + 0.009 * fem - 0.003 * brow, 1.810 - 0.001 * brow),
        radii=(0.02, 0.016 - 0.003 * fem + 0.002 * brow, 0.015))
    if fem > 0:
        add(ellipsoid, "head", 0.03, c=(0, -0.072, 1.826), radii=(0.056, 0.012 + 0.008 * fem, 0.02))
    for s in (1.0, -1.0):
        # jaw: from under the ear to the chin, and the cheek over it
        jr = 0.0165 - 0.0065 * fem + 0.003 * jaw
        add(round_cone, "head", 0.02, a=(s * (0.054 - 0.016 * fem + 0.007 * jaw), 0.004, 1.722 + 0.005 * fem - 0.004 * jaw),
            b=(s * (0.024 - 0.009 * fem + 0.006 * jaw), chin_y + 0.011, chin_z - 0.004), r1=jr, r2=jr)
        add(ellipsoid, "head", 0.025, c=(s * (0.04 - 0.006 * fem + 0.004 * jaw), -0.036, 1.716 + 0.004 * fem),
            radii=(0.025 - 0.005 * fem + 0.003 * jaw + 0.003 * cheeks, 0.04, 0.025 - 0.004 * fem + 0.002 * jaw))
        # cheekbone, and the flesh of the cheek under it
        add(ellipsoid, "head", 0.02, c=(s * 0.049, -0.069, 1.762 + 0.003 * fem),
            radii=(0.026 + 0.001 * fem - 0.002 * cheeks, 0.02 + 0.002 * fem, 0.018 + 0.002 * fem))
        add(ellipsoid, "head", 0.022, c=(s * (0.043 - 0.002 * fem), -0.064 - 0.002 * fem, 1.741),
            radii=(0.02 + 0.006 * fem + 0.007 * cheeks, 0.017 + 0.006 * fem + 0.007 * cheeks, 0.021 + 0.004 * cheeks))
        # brow bone: an arch from the bridge of the nose out to the temple, under the painted brow
        arch = [(s * 0.006, -0.091, 1.8095, 0.0095), (s * 0.034, -0.0885, 1.8175, 0.0105),
                (s * 0.062, -0.071, 1.810, 0.008)]
        by, bz, br = 0.012 * fem - 0.0035 * brow, 0.003 * fem - 0.002 * brow, -0.005 * fem + 0.0025 * brow
        for (x0, y0, z0, r0), (x1, y1, z1, r1) in zip(arch, arch[1:]):
            add(round_cone, "head", 0.022, a=(x0, y0 + by, z0 + bz), b=(x1, y1 + by, z1 + bz), r1=r0 + br, r2=r1 + br)
    # nose: bridge, tip, wings and nostrils
    nf = 1 - 0.22 * fem + 0.16 * nose
    tip_y, tip_z = -0.1165 * (0.6 + 0.4 * nf) - 0.002, 1.7575 + 0.0025 * fem - 0.0015 * nose
    add(round_cone, "head", 0.012, a=(0, -0.093 + 0.003 * fem - 0.002 * nose, 1.800), b=(0, tip_y + 0.003, tip_z + 0.0065),
        r1=0.0085 - 0.002 * fem + 0.002 * nose, r2=0.0105 * nf)
    add(sphere, "head", 0.008, c=(0, tip_y, tip_z), r=0.0118 * nf)
    for s in (1.0, -1.0):
        add(ellipsoid, "head", 0.006, c=(s * 0.0142 * nf, -0.1025, tip_z - 0.003), radii=(0.0092 * nf, 0.0115, 0.0082 * nf))
        sub(ellipsoid, "head", 0.003, c=(s * 0.0075 * nf, -0.109, tip_z - 0.01), radii=(0.0042 * nf, 0.0075, 0.0036))
    # lips, parted along the line the shader paints (it dips at the corners)
    lf = 1 + 0.7 * fem + 0.35 * lips
    add(ellipsoid, "head", 0.006, c=(0, -0.0975 - 0.002 * (lf - 1), 1.7318 + 0.0008 * (lf - 1)),
        radii=(0.022, 0.0085, 0.0048 * lf))
    add(ellipsoid, "head", 0.006, c=(0, -0.0962 - 0.0025 * (lf - 1), 1.7222 - 0.0008 * (lf - 1)),
        radii=(0.019, 0.009, 0.0056 * lf))
    mouth = Shape(P)
    for s in (1.0, -1.0):
        line = [(s * x, 1.7275 - 0.006 * (x / 0.024) ** 2) for x in (0.0, 0.009, 0.018, 0.027)]
        pts = [(x, _surface_y(mouth, x, z) - 0.0012, z) for x, z in line]
        for a, b in zip(pts, pts[1:]):
            sub(round_cone, "head", 0.003, a=a, b=b, r1=0.0021, r2=0.0021)
    for s in (1.0, -1.0):
        # eyes: a hollow under the brow, lids round the eyeball and the opening between them
        ex, ey, ez = s * EYE[0], EYE[1], EYE[2]
        sub(ellipsoid, None, 0.014, c=(s * 0.034, -0.104 - 0.004 * fem + 0.0015 * brow, 1.7915),
            radii=(0.023, 0.016, 0.0145))
        add(sphere, "head", 0.005, c=(ex, ey, ez), r=EYE_RADIUS + 0.0019)
        sub(eye_slot, None, 0.0025, c=(ex, ey, ez), half_w=0.0138, up=0.0066 + 0.0022 * fem + 0.0013 * eyes,
            down=0.0055 + 0.0012 * fem + 0.001 * eyes, tilt=s * (0.06 + 0.1 * fem))
        # ears: a shell tilted out from the head, hollowed, with a lobe
        ear = _frame((s * 0.94, 0.34, 0.0))
        add(ellipsoid, "head", 0.008, c=(s * 0.0865, 0.010, 1.775), radii=(0.0075, 0.0185, 0.031), frame=ear)
        sub(ellipsoid, "head", 0.006, c=(s * 0.094, 0.006, 1.777), radii=(0.0075, 0.0105, 0.019), frame=ear)
        add(sphere, "head", 0.005, c=(s * 0.0835, 0.0005, 1.7485), r=0.0078)
        add(sphere, "head", 0.004, c=(s * 0.0838, -0.0085, 1.772), r=0.0048)

    for side in rig.SIDES:
        s = rig.side_sign(side)
        b = lambda name: f"{name}.{side}"  # noqa: E731

        # ------------------------------------------------------------ arm
        sh, el = rig.head(b("upper_arm")), rig.tail(b("upper_arm"))
        wr = rig.tail(b("forearm"))
        ua, fa = _dir(b("upper_arm")), _dir(b("forearm"))
        top = V((s * 0.643, 0, 0.766))      # the outside of the arm (it hangs at 40 degrees)
        # deltoid: a cap over the joint running down to a point on the outside of the arm
        add(ellipsoid, b("upper_arm"), 0.03 - 0.009 * cut, c=_t(sh + V((s * 0.022, 0, -0.016))),
            radii=(0.08 * mu * ml * fg, 0.085 * mu * fg, 0.08 * mu * fg))
        add(round_cone, b("upper_arm"), 0.016, a=_t(sh + top * 0.02), b=_t(rig.lerp(b("upper_arm"), 0.52) + top * 0.026),
            r1=0.068 * mu * fg, r2=0.026 * mu * fg)
        add(round_cone, b("upper_arm"), 0.03, a=_t(sh), b=_t(el),
            r1=0.058 * ml * fg, r2=0.045 * ml * fg)
        # biceps in front, triceps behind
        add(ellipsoid, b("upper_arm"), 0.018,
            c=_t(rig.lerp(b("upper_arm"), 0.56) + V((0, -0.024 - 0.006 * cut, 0)) - top * 0.004),
            radii=(0.092, 0.049 * mu * fg, 0.05 * mu * fg), axis=ua)
        add(ellipsoid, b("upper_arm"), 0.018,
            c=_t(rig.lerp(b("upper_arm"), 0.44) + V((0, 0.027, 0)) - top * 0.004),
            radii=(0.105, 0.046 * mu * fg, 0.05 * mu * fg), axis=ua)
        add(sphere, b("forearm"), 0.02, c=_t(el + V((0, 0.02, 0))), r=0.03 * ml * fg)
        # forearm: thick below the elbow, flattening to the wrist
        add(round_cone, b("forearm"), 0.03, a=_t(el), b=_t(wr),
            r1=0.046 * ml * fg, r2=0.031 * ml * fg)
        add(ellipsoid, b("forearm"), 0.02, c=_t(rig.lerp(b("forearm"), 0.27) + top * 0.012 + V((0, -0.008, 0))),
            radii=(0.095, 0.04 * mu * fg, 0.042 * mu * fg), axis=fa)
        add(ellipsoid, b("forearm"), 0.02, c=_t(rig.lerp(b("forearm"), 0.3) - top * 0.014 + V((0, 0.006, 0))),
            radii=(0.10, 0.04 * mu * fg, 0.038 * mu * fg), axis=fa)

        # ------------------------------------------------------------ hand
        wrist, along, across, palm = _hand_frame(side)
        hand = np.stack([along, across, palm])

        def at(u, v, q):
            return _t(wrist + along * u * fx + across * v * fx + palm * q * fx)

        add(ellipsoid, b("forearm"), 0.02, c=at(-0.012, 0, 0), radii=(0.04, 0.034 * ml, 0.025 * ml), frame=hand)
        add(rbox, b("hand"), 0.012, c=at(0.054, 0.0, 0.0), half=(0.05 * fx, 0.047 * fx, 0.0165 * fx),
            r=0.014 * fx, frame=hand)
        # heel of the hand and the pad at the base of the thumb
        add(ellipsoid, b("hand"), 0.012, c=at(0.03, 0.022, 0.009), radii=(0.03 * fx, 0.02 * fx, 0.012 * fx), frame=hand)
        add(ellipsoid, b("hand"), 0.012, c=at(0.034, -0.026, 0.01), radii=(0.034 * fx, 0.021 * fx, 0.016 * fx),
            frame=hand)
        th0, th1 = np.array(rig.head(b("thumb"))), np.array(rig.tail(b("thumb")))
        th0 = wrist + (th0 - wrist) * fx
        th1 = wrist + (th1 - wrist) * fx
        mid = th0 + (th1 - th0) * 0.62
        tip = th1 + (th1 - th0) * 0.16 + palm * 0.006 * fx
        add(round_cone, b("thumb"), 0.006, a=_t(th0), b=_t(mid), r1=0.0145 * fx, r2=0.013 * fx)
        add(round_cone, b("thumb"), 0.005, a=_t(mid), b=_t(tip), r1=0.013 * fx, r2=0.0115 * fx)
        for v, setback, length, r, splay in FINGERS:
            p0 = np.array(at(0.1 - setback, v, 0.0))
            # a knuckle on the back of the hand
            add(sphere, b("hand"), 0.008, c=_t(p0 - palm * 0.004 * fx), r=0.0125 * fx)
            fan = np.radians(splay)
            fwd = along * np.cos(fan) + across * np.sin(fan)
            for i, (share, bend) in enumerate(PHALANGES):
                a = np.radians(bend)
                p1 = p0 + (fwd * np.cos(a) + palm * np.sin(a)) * length * share * fx
                r0, r1 = r * (1 - 0.07 * i) * fx, r * (1 - 0.07 * (i + 1)) * fx
                add(round_cone, b("fingers"), 0.0035 if i == 0 else 0.0025, a=_t(p0), b=_t(p1), r1=r0, r2=r1)
                p0 = p1

        # ------------------------------------------------------------ leg
        hp, kn, an = rig.head(b("thigh")), rig.tail(b("thigh")), rig.tail(b("shin"))
        th, sn = _dir(b("thigh")), _dir(b("shin"))
        # fem widens the hips from the outside, keeping the gap between the thighs
        add(round_cone, b("thigh"), 0.03, a=_t(hp + V((s * 0.012 * fem, 0, 0))), b=_t(kn),
            r1=(0.10 + 0.008 * fem) * ml, r2=(0.06 - 0.004 * fem) * ml)
        # quads: the outer sweep, the middle and the teardrop above the knee; hamstrings behind
        add(ellipsoid, b("thigh"), 0.03,
            c=_t(rig.lerp(b("thigh"), 0.45) + V((0, -0.03, 0))),
            radii=(0.2, 0.065 * mu * ml, 0.06 * mu), axis=th)
        add(ellipsoid, b("thigh"), 0.022,
            c=_t(rig.lerp(b("thigh"), 0.47) + V((s * 0.042 * ml, -0.012, 0))),
            radii=(0.17, 0.05 * mu * ml, 0.056 * mu), axis=th)
        add(ellipsoid, b("thigh"), 0.018,
            c=_t(rig.lerp(b("thigh"), 0.8) + V((-s * 0.03 * ml, -0.026, 0))),
            radii=(0.075, 0.04 * mu * ml, 0.04 * mu), axis=th)
        add(ellipsoid, b("thigh"), 0.04,
            c=_t(rig.lerp(b("thigh"), 0.22) + V((-s * 0.028, 0.0, 0))),
            radii=(0.11, 0.05 * ml, 0.07 * ml), axis=th)
        add(ellipsoid, b("thigh"), 0.04,
            c=_t(rig.lerp(b("thigh"), 0.5) + V((0, 0.03, 0))),
            radii=(0.18, (0.06 + 0.006 * fem) * ml, 0.05 * mu), axis=th)
        # knee and kneecap
        add(ellipsoid, b("shin"), 0.04, c=_t(kn + V((0, -0.006, 0))),
            radii=(0.05 * ml * (1 - 0.06 * fem), 0.053 * ml * (1 - 0.06 * fem), 0.06))
        add(ellipsoid, b("shin"), 0.018, c=_t(kn + V((0, -0.05 * ml, 0.004))),
            radii=(0.03, 0.017, 0.036))
        if kneepads > 0:
            add(ellipsoid, b("shin"), 0.015, c=_t(kn + V((0, -0.022, 0.005))),
                radii=(0.08, 0.072 * ml, 0.06), axis=sn)
        add(round_cone, b("shin"), 0.03, a=_t(kn), b=_t(an),
            r1=0.054 * ml * (1 - 0.06 * fem), r2=0.043 * fx)
        # calf: two heads, the inner one lower
        add(ellipsoid, b("shin"), 0.02,
            c=_t(rig.lerp(b("shin"), 0.25) + V((s * 0.017, 0.036, 0))),
            radii=(0.115, 0.04 * ml, 0.05 * (0.5 + 0.5 * mu)), axis=sn)
        add(ellipsoid, b("shin"), 0.02,
            c=_t(rig.lerp(b("shin"), 0.29) + V((-s * 0.019, 0.034, 0))),
            radii=(0.125, 0.04 * ml, 0.05 * (0.5 + 0.5 * mu)), axis=sn)

        # ------------------------------------------------------------ boot, or a bare foot
        ball = rig.tail(b("foot"))
        toe = rig.tail(b("toe"))
        heel = V((an.x, 0.04, 0.0))
        grow = 0.004 * boot                 # leather over the foot
        # shaft / ankle
        add(round_cone, b("shin"), 0.012 + 0.02 * barefoot, a=_t(rig.lerp(b("shin"), 0.4)),
            b=_t(an + V((0, 0, -0.02))), r1=(0.047 + 0.012 * boot) * fx, r2=(0.044 + 0.014 * boot) * fx)
        if barefoot > 0:
            for dx in (0.034, -0.03):       # ankle bones
                add(sphere, b("shin"), 0.012, c=_t(an + V((s * dx * fx, 0.004, 0.0))), r=0.017 * fx * barefoot)

        def low(p, r):
            """A point lowered so that a part of radius r, shrunk by fx, still rests on the floor."""
            return _t(V(p) - V((0, 0, r * (1 - fx))))

        # heel, instep and toes
        add(sphere, b("foot"), 0.03, c=(heel.x, 0.036, (0.046 + grow) * fx), r=(0.046 + grow) * fx)
        add(round_cone, b("foot"), 0.03, a=low(an + V((0, -0.012, -0.03)), 0.05),
            b=low(ball + V((0, 0, 0.004 + grow)), 0.04), r1=(0.05 + grow) * fx, r2=(0.04 + grow) * fx)
        add(ellipsoid, b("foot"), 0.02, c=low((ball.x, ball.y + 0.012, 0.03 + grow), 0.03),
            radii=((0.049 + grow) * fx, 0.05 * fx, (0.03 + grow) * fx))
        add(round_cone, b("toe"), 0.02, a=low(ball + V((0, 0, grow - 0.003)), 0.036),
            b=low(toe + V((0, 0.004, 0.004 * boot + 0.001)), 0.03),
            r1=(0.036 + grow) * fx, r2=(0.027 + 0.006 * boot) * fx)
        add(ellipsoid, b("toe"), 0.012, c=low((toe.x - s * 0.002, toe.y + 0.02, 0.026 + grow), 0.026),
            radii=((0.043 + grow) * fx, 0.04 * fx, (0.023 + grow) * fx))
        if boot > 0:
            # the sole: a welt standing out round the boot
            w = 0.006 * boot
            add(slab, b("foot"), 0.004, a=(heel.x, 0.036), b=(ball.x, ball.y), r1=(0.043 + w) * fx,
                r2=(0.05 + w) * fx, z0=-0.01, z1=0.019 * boot, r=0.004)
            add(slab, b("toe"), 0.004, a=(ball.x, ball.y), b=(toe.x - s * 0.002, toe.y + 0.022),
                r1=(0.05 + w) * fx, r2=(0.043 + w) * fx, z0=-0.01, z1=0.019 * boot, r=0.004)

    # flat soles
    P.append(Prim(half_space, None, 0.004, op="and", normal=(0, 0, 1), offset=0.0))
    return Shape(P)


HAIR_FRONT = dict(normal=(0, 1, 0.8), offset=float(np.dot(np.array([0, 1, 0.8]) / np.linalg.norm([0, 1, 0.8]),
                                                         [0, -0.07, 1.85])))


def _sdf(p, shape, grow=0.0):
    """A whole Shape used as one primitive, grown outwards by `grow` metres."""
    return shape.eval(p) - grow


def _head(**face):
    """The bare head and neck (with the given face shape). Short hair and facial hair are layers
    on its skin. Only the neck changes with build, so this takes the heaviest one: the swelling
    neck stays under the hair."""
    big = body_shape(**{**BASE_PARAMS, "mass": 1.0, "muscle": 1.0, **face})
    return Shape([p for p in big.prims if p.bone in ("head", "neck")])


def _layer(head, thickness):
    """Hair lying on the skin; it fills the head too, which the cuts after it close off."""
    return Prim(_sdf, "head", shape=head, grow=thickness)


def _combed(p, shape, grow, pole, aim, lines, depth, across=(1, 0, 0)):
    """A layer `grow` thick on `shape` with `lines` comb grooves `depth` deep. They run back from
    where the line from `pole` along `aim` leaves the face and fade out as they gather at `pole`.
    `across` is any direction not along `aim`."""
    a = np.asarray(aim, np.float32) / np.linalg.norm(aim)
    across = np.asarray(across, np.float32)
    q = p - np.asarray(pole, np.float32)
    u, v = q @ across, q @ np.cross(a, across)
    fade = np.clip((np.hypot(u, v) - 0.015) / 0.04, 0, 1)
    return shape.eval(p) - grow + depth * fade * 0.5 * (1 - np.cos(np.arctan2(u, v) * lines))


def _ear_gaps(k=0.008):
    """Cut the hair back around both ears."""
    return [Prim(ellipsoid, None, k, op="sub", c=(s * 0.088, 0.008, 1.772), radii=(0.03, 0.034, 0.044))
            for s in (1, -1)]


def _scalp_point(polar, azimuth, depth=1.0):
    """Point on the skull: polar degrees from the crown, azimuth degrees round from the face
    towards the left ear. `depth` < 1 sinks it into the head."""
    t, f = np.radians(polar), np.radians(azimuth)
    d = np.array([np.sin(t) * np.sin(f), -np.sin(t) * np.cos(f), np.cos(t)])
    return np.array([0, 0.012, 1.80]) + d * np.array([0.083, 0.098, 0.10]) * depth, d


# Gelled spikes: (polar, azimuth, length) on the top of the head. They stand up, fan out a
# little and sweep back.
SPIKES = [(0, 0, 0.07), (26, 0, 0.064), (26, 72, 0.068), (26, 144, 0.062), (26, 216, 0.066), (26, 288, 0.068),
          (50, 35, 0.054), (50, 105, 0.058), (50, 180, 0.052), (50, 255, 0.058), (50, 325, 0.054),
          (70, 140, 0.04), (70, 220, 0.04)]


def _spikes():
    P = []
    for polar, azimuth, length in SPIKES:
        base, d = _scalp_point(polar, azimuth, 0.7)
        tip, _ = _scalp_point(polar, azimuth)
        lean = d * (0.6, 0.6, 0) + np.array([0, 0.25, 1.0])
        P.append(Prim(round_cone, "head", 0.014, a=_t(base), b=_t(tip + lean / np.linalg.norm(lean) * length),
                      r1=0.032, r2=0.006))
    return P


def _puffs(centre, radii, count, r, rise):
    """Round curls spread evenly over an ellipsoid (a Fibonacci spiral), each rising `rise` above it."""
    P = []
    for i in range(count):
        z = 1 - 2 * (i + 0.5) / count
        a = i * np.pi * (3 - np.sqrt(5))
        d = np.array([np.sqrt(1 - z * z) * np.cos(a), np.sqrt(1 - z * z) * np.sin(a), z])
        c = np.asarray(centre) + d * (np.asarray(radii) - (r - rise))
        P.append(Prim(sphere, "head", 0.012, c=_t(c), r=r))
    return P


def _strands(prims, lines, depth, pole=(0, 0.03, 1.80), aim=(0, 0, 1), across=(1, 0, 0)):
    """A hair shape with strands combed into it: grooves fanning out round the line from `pole`
    along `aim` (straight up from the crown, they run down the sides and any hanging length)."""
    return [Prim(_combed, "head", 0.0, shape=Shape(prims), grow=0.0, pole=pole, aim=aim, lines=lines, depth=depth,
                 across=across)]


def hair_shape(style):
    P = []
    scalp = dict(c=(0, 0.016, 1.805), radii=(0.091, 0.106, 0.106))
    if style == "mullet":
        # short and brushed up on top, long and full down the back of the neck
        P += _strands([Prim(ellipsoid, "head", **scalp),
                       Prim(ellipsoid, "head", 0.03, c=(0, -0.012, 1.895), radii=(0.07, 0.075, 0.028)),
                       Prim(half_space, None, 0.012, op="and", **HAIR_FRONT),
                       *_ear_gaps(0.012),
                       Prim(half_space, None, 0.01, op="and", normal=(0, 0, 1), offset=1.75),
                       Prim(round_cone, "head", 0.04, a=(0, 0.06, 1.79), b=(0, 0.088, 1.6), r1=0.078, r2=0.07),
                       Prim(round_cone, "head", 0.03, a=(0, 0.088, 1.6), b=(0, 0.082, 1.545), r1=0.07, r2=0.045)],
                      34, 0.0028)
    elif style == "mohawk":
        # a tall fan of stiffened hair, its strands spreading from the scalp
        P += _strands([Prim(ellipsoid, "head", c=(0, 0.02, 1.87), radii=(0.02, 0.118, 0.082)),
                       Prim(half_space, None, 0.01, op="and", normal=(0, 0, 1), offset=1.80)],
                      30, 0.0055, pole=(0, 0.02, 1.78), aim=(1, 0, 0), across=(0, 1, 0))
    elif style == "flattop":
        P += _strands([Prim(ellipsoid, "head", c=(0, 0.012, 1.83), radii=(0.094, 0.108, 0.115)),
                       Prim(half_space, None, 0.008, op="and", normal=(0, 0, -1), offset=-1.95),
                       Prim(half_space, None, 0.01, op="and", **HAIR_FRONT),
                       *_ear_gaps(0.01),
                       Prim(half_space, None, 0.01, op="and", normal=(0, 0, 1), offset=1.76)],
                      44, 0.002)
    elif style == "long":
        # parted at the crown and hanging past the shoulders in three heavy falls
        Q = [Prim(ellipsoid, "head", **scalp),
             Prim(ellipsoid, "head", 0.03, c=(0, 0.0, 1.9), radii=(0.075, 0.085, 0.022)),
             Prim(half_space, None, 0.01, op="and", **HAIR_FRONT),
             Prim(half_space, None, 0.01, op="and", normal=(0, 0, 1), offset=1.74)]
        for s in (1, -1):
            Q.append(Prim(round_cone, "head", 0.04, a=(s * 0.072, 0.03, 1.79),
                          b=(s * 0.09, 0.062, 1.52), r1=0.042, r2=0.046))
            Q.append(Prim(round_cone, "head", 0.03, a=(s * 0.09, 0.062, 1.52),
                          b=(s * 0.086, 0.066, 1.47), r1=0.046, r2=0.026))
        Q.append(Prim(round_cone, "head", 0.04, a=(0, 0.07, 1.79), b=(0, 0.092, 1.50), r1=0.072, r2=0.072))
        Q.append(Prim(round_cone, "head", 0.03, a=(0, 0.092, 1.50), b=(0, 0.09, 1.44), r1=0.072, r2=0.04))
        P += _strands(Q, 36, 0.003)
    elif style == "ponytail":
        # pulled back tight, gathered at the back of the head, then a thick tail
        P += [Prim(_combed, "head", shape=_head(), grow=0.005, pole=(0, 0.11, 1.815), aim=(0, -1, 0.05),
                   lines=36, depth=0.0012),
              Prim(half_space, None, 0.006, op="and", **HAIR_FRONT),
              *_ear_gaps(),
              Prim(half_space, None, 0.006, op="and", normal=(0, 0, 1), offset=1.735),
              Prim(ellipsoid, "head", 0.02, c=(0, 0.11, 1.815), radii=(0.036, 0.028, 0.032)),
              Prim(round_cone, "head", 0.025, a=(0, 0.13, 1.805), b=(0, 0.158, 1.70), r1=0.03, r2=0.034),
              Prim(round_cone, "head", 0.025, a=(0, 0.158, 1.70), b=(0, 0.152, 1.615), r1=0.034, r2=0.016)]
    elif style == "spiky":
        P += [_layer(_head(), 0.007), *_spikes(),
              Prim(half_space, None, 0.006, op="and", **HAIR_FRONT),
              *_ear_gaps(),
              Prim(half_space, None, 0.006, op="and", normal=(0, 0, 1), offset=1.74)]
    elif style == "buzz":
        P += [_layer(_head(), 0.0035),
              Prim(half_space, None, 0.003, op="and", **HAIR_FRONT),
              *_ear_gaps(0.004),
              # nape rounded off at the corners
              *[Prim(ellipsoid, None, 0.004, op="sub", c=(s * 0.085, 0.075, 1.705), radii=(0.05, 0.05, 0.05))
                for s in (1, -1)],
              Prim(half_space, None, 0.003, op="and", normal=(0, 0, 1), offset=1.73)]
    elif style == "afro":
        centre, radii = (0, 0.035, 1.88), (0.15, 0.15, 0.128)
        P += [_layer(_head(), 0.006),
              Prim(ellipsoid, "head", 0.04, c=centre, radii=radii),
              *_puffs(centre, radii, 64, 0.042, 0.01),
              Prim(half_space, None, 0.03, op="and", **HAIR_FRONT),
              # the bottom edge covers the ears and drops towards the nape
              Prim(half_space, None, 0.02, op="and", normal=(0, 0.5, 1), offset=1.745 / np.hypot(0.5, 1))]
    elif style == "slick":
        # combed straight back from a little lift behind the hairline
        top = Shape([_layer(_head(), 0.006),
                     Prim(ellipsoid, "head", 0.035, c=(0, 0.02, 1.87), radii=(0.066, 0.08, 0.038))])
        P += [Prim(_combed, "head", shape=top, grow=0.0, pole=(0, 0.09, 1.71), aim=(0, -0.904, 0.428),
                   lines=30, depth=0.0015),
              Prim(half_space, None, 0.006, op="and", **HAIR_FRONT),
              *_ear_gaps(),
              # tapering to a point at the nape
              *[Prim(ellipsoid, None, 0.012, op="sub", c=(s * 0.088, 0.08, 1.70), radii=(0.055, 0.06, 0.085))
                for s in (1, -1)],
              Prim(half_space, None, 0.006, op="and", normal=(0, 0, 1), offset=1.70)]
    else:
        raise ValueError(style)
    return Shape(P)


HAIR_STYLES = ["mullet", "mohawk", "flattop", "long", "ponytail", "spiky", "buzz", "afro", "slick"]

# Facial hair. The shader paints the mouth line at z ~1.7275 between x = +-0.026; it stays clear.
# Strokes are (x, z, radius) points on one side of the face, seen from the front.
MOUSTACHE = [(0.0, 1.7392, 0.0068), (0.012, 1.7385, 0.0068), (0.022, 1.7357, 0.0064),
             (0.030, 1.731, 0.0056), (0.036, 1.724, 0.0045)]


def _on_face(head, x, z):
    """The point of the face at (x, z), found by marching in from the front."""
    ys = np.arange(-0.2, 0.05, 0.0005, dtype=np.float32)
    d = head.eval(np.stack([np.full_like(ys, x), ys, np.full_like(ys, z)], 1))
    return (x, float(ys[np.argmax(d < 0)]), z)


def _stroke(head, points, k=0.004):
    """Capsules laid over the face through `points`, on both sides."""
    P = []
    for s in (1, -1):
        c = [_on_face(head, s * x, z) for x, z, _ in points]
        P += [Prim(round_cone, "head", k, a=c[i], b=c[i + 1], r1=points[i][2], r2=points[i + 1][2])
              for i in range(len(points) - 1)]
    return P


def facial_hair_shape(style, **face):
    """Facial hair lying on a head with the given face shape (see FACE_SHAPES)."""
    head = _head(**face)
    # the chin's own parts go where the chin goes
    cy, cz = -0.005 * face.get("chin", 0.0), -0.006 * face.get("chin", 0.0)
    P = []
    if style == "moustache":
        P += _stroke(head, MOUSTACHE)
    elif style == "goatee":
        # chin patch with a point, joined to a lighter moustache round the mouth
        P += [_layer(head, 0.0055),
              Prim(ellipsoid, None, 0.006, op="and", c=(0, -0.1 + cy, 1.684 + cz), radii=(0.027, 0.04, 0.028)),
              Prim(round_cone, "head", 0.01, a=(0, -0.097 + cy, 1.672 + cz), b=(0, -0.094 + cy, 1.652 + cz),
                   r1=0.008, r2=0.005)]
        P += _stroke(head, [(x, z, r * 0.8) for x, z, r in MOUSTACHE[:-1]])
        P += _stroke(head, [(0.031, 1.731, 0.0048), (0.033, 1.718, 0.0046), (0.027, 1.704, 0.005)])
    elif style == "beard":
        cheeks = Shape([Prim(half_space, None, 0.0, normal=(s * 0.85, 0, -1), offset=-1.715 / np.hypot(0.85, 1))
                        for s in (1, -1)])
        P += [_layer(head, 0.007),
              # below a line from the mouth corners up to the sideburns, in front of the ears
              Prim(_sdf, None, 0.008, op="and", shape=cheeks),
              Prim(half_space, None, 0.008, op="and", normal=(0, -1, -0.32), offset=-0.5476 / np.hypot(1, 0.32)),
              Prim(half_space, None, 0.008, op="and", normal=(0, -0.333, 1), offset=(1.685 + cz) / np.hypot(0.333, 1)),
              Prim(ellipsoid, None, 0.006, op="sub", c=(0, -0.105, 1.7245), radii=(0.03, 0.03, 0.0105)),
              Prim(ellipsoid, "head", 0.02, c=(0, -0.088 + cy, 1.674 + cz),
                   radii=(0.038 + 0.004 * face.get("jaw", 0.0), 0.028, 0.025))]
        P += _stroke(head, MOUSTACHE)
    elif style == "horseshoe":
        # a heavy moustache whose ends run down past the chin
        P += _stroke(head, MOUSTACHE[:-1])
        P += _stroke(head, [(0.031, 1.731, 0.006), (0.034, 1.716, 0.0058), (0.034, 1.700, 0.0055),
                            (0.032, 1.684, 0.0052)])
        for s in (1, -1):
            end = _on_face(head, s * 0.032, 1.684)
            P.append(Prim(round_cone, "head", 0.004, a=end, b=(end[0], end[1] - 0.003, 1.664 + cz), r1=0.0052, r2=0.0045))
    else:
        raise ValueError(style)
    return Shape(P)


FACIAL_HAIR = ["moustache", "goatee", "beard", "horseshoe"]

# ------------------------------------------------------------------ meshing helpers

def _mesh_from_shape(name, shape, bmin, bmax, h, target_tris, detail=None):
    """Polygonize a shape on an h grid and decimate it to about target_tris triangles.

    `detail` = (mask function of vertex positions, triangle count) gives the masked part of the
    mesh (a face, the hands) its own budget on top of target_tris, so that the decimator doesn't
    spend those triangles wherever the surface happens to curve most.
    """
    verts, quads = polygonize(shape, bmin, bmax, h)
    me = bpy.data.meshes.new(name)
    me.vertices.add(len(verts))
    me.vertices.foreach_set("co", verts.ravel())
    me.loops.add(len(quads) * 4)
    me.loops.foreach_set("vertex_index", quads.ravel())
    me.polygons.add(len(quads))
    me.polygons.foreach_set("loop_start", np.arange(0, len(quads) * 4, 4))
    me.polygons.foreach_set("loop_total", np.full(len(quads), 4))
    me.update(calc_edges=True)
    me.validate()
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)

    if detail is None:
        _decimate(ob, target_tris)
    else:
        # one part at a time, the other held still
        mask, detail_tris = detail
        _decimate(ob, target_tris, keep=mask)
        _decimate(ob, detail_tris, keep=lambda co: ~mask(co))
    me = ob.data

    # snap decimated vertices back onto the exact surface
    co = _get_co(me)
    _set_co(me, shape.project(co, iters=2))
    for poly in me.polygons:
        poly.use_smooth = True
    me.update()
    return ob


def _triangles(me, vertex_mask=None):
    """Triangle count of a mesh of triangles and quads; with a mask, of the faces that have a
    masked vertex."""
    total = np.empty(len(me.polygons), np.int64)
    me.polygons.foreach_get("loop_total", total)
    if vertex_mask is None:
        return int((total - 2).sum())
    loops = np.empty(len(me.loops), np.int64)
    me.loops.foreach_get("vertex_index", loops)
    start = np.empty(len(me.polygons), np.int64)
    me.polygons.foreach_get("loop_start", start)
    hit = np.logical_or.reduceat(vertex_mask[loops], start)
    return int((total - 2)[hit].sum())


def _decimate(ob, target_tris, keep=None):
    """Collapse-decimate a mesh object down to target_tris triangles. With `keep` (a mask
    function of vertex positions), the masked vertices stay as they are and target_tris counts
    the rest of the mesh."""
    me = ob.data
    tris = _triangles(me)
    kept = 0
    if keep is not None:
        frozen = keep(_get_co(me))
        kept = _triangles(me, frozen)
        group = ob.vertex_groups.new(name="decimate")
        group.add(np.nonzero(~frozen)[0].tolist(), 1.0, "REPLACE")
        group.add(np.nonzero(frozen)[0].tolist(), 0.0, "REPLACE")
    if tris - kept > target_tris:
        mod = ob.modifiers.new("decimate", "DECIMATE")
        mod.ratio = (target_tris + kept) / tris
        if keep is not None:
            mod.vertex_group = "decimate"
            mod.vertex_group_factor = 1000.0
        dg = bpy.context.evaluated_depsgraph_get()
        new_me = bpy.data.meshes.new_from_object(ob.evaluated_get(dg))
        ob.modifiers.clear()
        ob.data = new_me
        bpy.data.meshes.remove(me)
    if keep is not None:
        ob.vertex_groups.remove(ob.vertex_groups["decimate"])


def _get_co(me):
    co = np.empty(len(me.vertices) * 3, np.float32)
    me.vertices.foreach_get("co", co)
    return co.reshape(-1, 3)


def _set_co(me, co):
    me.vertices.foreach_set("co", np.ascontiguousarray(co, np.float32).ravel())


def _normals(me):
    n = np.empty(len(me.vertices) * 3, np.float32)
    me.vertices.foreach_get("normal", n)
    return n.reshape(-1, 3)


def _set_weights(ob, weights):
    """weights: dict bone -> (N,) array."""
    for bone, w in weights.items():
        vg = ob.vertex_groups.new(name=bone)
        idx = np.nonzero(w > 0.005)[0]
        for i in idx:
            vg.add([int(i)], float(w[i]), "REPLACE")


# How far each bone's pull reaches past its own flesh (metres). The shoulder gets a wide, soft
# blend so that the chest and the deltoid stretch into each other when an arm comes up;
# everywhere else bones meet in a tight joint.
SKIN_REACH = {"upper_arm": 0.026, "clavicle": 0.02, "chest": 0.02}


def _smooth_field(me, values, strength, passes):
    """Diffuse a per-vertex field over mesh edges, pinning unmasked vertices."""
    edges = np.empty(len(me.edges) * 2, np.int32)
    me.edges.foreach_get("vertices", edges)
    src, dst = edges.reshape(-1, 2).T
    degree = np.maximum(np.bincount(edges, minlength=len(values)), 1)[:, None]
    for _ in range(passes):
        neighbours = np.zeros_like(values)
        np.add.at(neighbours, src, values[dst])
        np.add.at(neighbours, dst, values[src])
        values += strength[:, None] * (neighbours / degree - values)


def _skin_weights(me, co, dists, sigma=0.012, max_influences=4):
    names = list(dists)
    D = np.stack([dists[n] for n in names], 1)            # (N, B)
    dmin = D.min(1, keepdims=True)
    reach = np.array([SKIN_REACH.get(n.split(".")[0], sigma) for n in names], np.float32)
    W = np.exp(-(D - dmin) / reach)
    W /= W.sum(1, keepdims=True)

    # Blend along the mesh, never through the gap between a limb and the
    # torso. Smooth the broad shoulder socket more than the hinge joints.
    mirrored = co.copy()
    mirrored[:, 0] = np.abs(co[:, 0])
    strength = np.zeros(len(co), np.float32)
    for bone, radius, amount in (("upper_arm", .20, .86), ("forearm", .11, .32),
                                 ("hand", .065, .16), ("shin", .13, .28)):
        distance = np.linalg.norm(mirrored - np.array(rig.head(bone + ".L")), axis=1)
        strength = np.maximum(strength, amount * np.clip(2 - 2 * distance / radius, 0, 1))
    _smooth_field(me, W, strength, 12)
    if W.shape[1] > max_influences:
        cut = np.partition(W, -max_influences, axis=1)[:, -max_influences][:, None]
        W = np.where(W >= cut, W, 0)
    W /= W.sum(1, keepdims=True)
    return {n: W[:, i] for i, n in enumerate(names)}


def _prewarp(co, weights, params):
    """Base vertices moved rigidly to where a body variant has the same part, as a starting
    point for settling them on its surface: fem scales the hands about the wrists, which moves
    the fingertips further than a finger is thick."""
    fem = params.get("fem", 0.0)
    p = co.copy()
    if params.get("gut"):
        # The relaxed abdomen intersects the centre of the large gut ellipsoid.
        # Start on its front side so adjacent vertices project in the same direction.
        x, y, z = co.T
        # Spread the sides before projection too. A narrow forward-only
        # push sends a whole strip of the flank to the same point.
        waist = np.clip(1 - ((z - 1.14) / 0.215)**2, 0, 1)**2
        front = np.clip((0.055 - y) / 0.155, 0, 1)
        belly = waist * front * np.clip((0.22 - np.abs(x)) / 0.06, 0, 1)
        p[:, 0] += 0.32 * x * belly
        p[:, 1] -= 0.145 * belly
    if not fem:
        return p
    for side in rig.SIDES:
        w = sum(weights.get(f"{b}.{side}", 0.0) for b in ("hand", "fingers", "thumb"))
        wrist = np.array(rig.head(f"hand.{side}"), np.float32)
        p += (np.clip(w, 0, 1) * -0.08 * fem)[:, None] * (co - wrist)
    return p


def _chain_t(co, weights, chain_names):
    """0..1 position along a limb chain, blended by skin weights."""
    lengths = [(rig.tail(n) - rig.head(n)).length for n in chain_names]
    total = sum(lengths)
    acc = np.zeros(len(co), np.float32)
    wsum = np.zeros(len(co), np.float32)
    start = 0.0
    for n, ln in zip(chain_names, lengths):
        if n in weights:
            h = np.array(rig.head(n), np.float32)
            d = np.array(rig.tail(n) - rig.head(n), np.float32) / ln
            proj = np.clip((co - h) @ d, 0, ln)
            acc += weights[n] * (start + proj) / total
            wsum += weights[n]
        start += ln
    return np.where(wsum > 1e-4, acc / np.maximum(wsum, 1e-4), 0.0)


def _write_attributes(me, co, weights):
    def wsum(names):
        return sum((weights[n] for n in names if n in weights), np.zeros(len(co), np.float32))

    arms = [f"{b}.{s}" for s in rig.SIDES for b in ARM_CHAIN + ["thumb"]]
    legs = [f"{b}.{s}" for s in rig.SIDES for b in LEG_CHAIN]
    region = np.stack([wsum(arms), wsum(legs), wsum(["head", "neck"]),
                       wsum(["hips", "spine", "chest", "clavicle.L", "clavicle.R"])], 1)
    col = me.color_attributes.new("Color", "FLOAT_COLOR", "POINT")
    col.data.foreach_set("color", region.astype(np.float32).ravel())
    me.color_attributes.active_color = col

    limb = np.zeros(len(co), np.float32)
    for s in rig.SIDES:
        for chain in (ARM_CHAIN, LEG_CHAIN):
            names = [f"{b}.{s}" for b in chain]
            t = _chain_t(co, weights, names)
            limb = np.maximum(limb, t * np.clip(wsum(names), 0, 1))

    uv0 = np.stack([co[:, 0] * 0.25 + 0.5, co[:, 2] * 0.25], 1)
    uv1 = np.stack([limb, co[:, 1] * 0.25 + 0.5], 1)
    loops = np.empty(len(me.loops), np.int64)
    me.loops.foreach_get("vertex_index", loops)
    for name, uv in (("UVMap", uv0), ("Body", uv1)):
        layer = me.uv_layers.new(name=name)
        layer.data.foreach_set("uv", uv[loops].astype(np.float32).ravel())


def _material(name, color):
    mat = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    mat.diffuse_color = (*color, 1.0)
    return mat


def _bind(ob, armature):
    ob.parent = armature
    mod = ob.modifiers.new("Armature", "ARMATURE")
    mod.object = armature


# ------------------------------------------------------------------ builders

def _fine_parts(co):
    """The parts of the body that are looked at closely: the head and the hands (rest pose)."""
    return (co[:, 2] > 1.635) | (np.abs(co[:, 0]) > 0.648)


def build_body(armature, quick=False):
    base = body_shape(**BASE_PARAMS)
    if quick:
        ob = _mesh_from_shape("body", base, *BODY_BOUNDS, 0.012, 9000)
    else:
        ob = _mesh_from_shape("body", base, *BODY_BOUNDS, 0.0025, 30000, detail=(_fine_parts, 26000))
    me = ob.data
    co = _get_co(me)

    _, dists = base.eval(co, want_bones=True)
    weights = _skin_weights(me, co, dists)
    _set_weights(ob, weights)
    _write_attributes(me, co, weights)
    me.materials.append(_material("body", (0.8, 0.55, 0.42)))

    # blend shapes: each vertex settles onto the variant surface along that surface's own field
    # lines. These never cross, so creases in the base (between muscles, fingers, lips) can't
    # fold over each other the way they do when vertices travel along their own normals.
    ob.shape_key_add(name="Basis", from_mix=False)
    face = co[:, 2] > FACE_FLOOR
    navel_area = (np.abs(co[:, 0]) < NAVEL_REACH) & (np.abs(co[:, 2] - NAVEL_Z) < NAVEL_REACH) & (co[:, 1] < -0.03)
    for key, overrides in BLEND_SHAPES.items():
        variant = body_shape(**{**BASE_PARAMS, **overrides})
        if key in FACE_SHAPES:
            # nothing below the jaw moves
            p = co.copy()
            p[face] = variant.project(co[face], iters=6)
        elif key == "belted":
            # only the navel moves: the rest of the body would pick up rounding noise
            p = co.copy()
            p[navel_area] = variant.project(co[navel_area], iters=8)
        else:
            p = variant.project(_prewarp(co, weights, overrides), iters=8)
        if key in ("muscle", "heavy", "slim", "fem"):
            # The inside of the armpit closes as the deltoid grows. Projection
            # alone pulls adjoining points to opposite walls of that crease.
            # Smooth only the displacement so the original topology survives.
            x, y, z = co.T
            distance = np.sqrt((np.abs(x) - 0.204)**2 + y**2 + (z - 1.425)**2)
            socket = np.clip((0.178 - distance) / 0.075, 0, 1)
            delta = p - co
            _smooth_field(me, delta, 0.8 * socket, 28)
            p = co + delta
        if key == "muscle":
            # Split the abdominal ridges from the rest of the muscles. A
            # large belly can cover them without reducing shoulder or arm size.
            x, y, z = co.T
            abdomen = np.clip((0.162 - np.abs(x)) / 0.05, 0, 1)
            abdomen *= np.clip((0.176 - np.abs(z - 1.18)) / 0.048, 0, 1)
            abdomen *= np.clip(-y / 0.06, 0, 1)
            ridges = (p - co) * abdomen[:, None]
            sk = ob.shape_key_add(name="abdominal_definition", from_mix=False)
            sk.data.foreach_set("co", (co + ridges).astype(np.float32).ravel())
            p -= ridges
        if key == "gut":
            # Keep the central patch on the convex front of the belly. A
            # second projection along the navel normals would leave a dimple.
            x, y, z = co.T
            radius2 = (x / 0.15)**2 + ((z - 1.14) / 0.17)**2
            centre = np.clip((0.74 - radius2) / 0.45, 0, 1) * np.clip(-y / 0.06, 0, 1)
            front = -0.11 - 0.15 * np.sqrt(np.maximum(0, 1 - radius2))
            rounded = np.stack([1.2 * x, front, z], 1)
            p += (centre * centre * (3 - 2 * centre))[:, None] * (rounded - p)
        if key == "heavy":
            # Gut already smooths out the abdominal grooves. Heavy must add
            # girth without subtracting those grooves a second time.
            x, y, z = co.T
            waist = np.clip((0.19 - np.abs(x)) / 0.05, 0, 1)
            waist *= np.clip((0.20 - np.abs(z - 1.155)) / 0.075, 0, 1)
            waist *= np.clip(-y / 0.065, 0, 1)
            wider = co * np.array([1.22, 1.22, 1.0], np.float32)
            p += waist[:, None] * (wider - p)
        sk = ob.shape_key_add(name=key, from_mix=False)
        sk.data.foreach_set("co", p.astype(np.float32).ravel())

    _jaw_shape(ob, co)
    _bind(ob, armature)
    return ob


def _jaw_shape(ob, co):
    """Drop the lower lip and chin together. Fade to zero at the ears and throat."""
    x, y, z = co.T
    def ramp(t):
        t = np.clip(t, 0, 1)
        return t*t*(3-2*t)

    line = 1.7275 - .006 * np.minimum(1, (x/.024)**2)
    amount = ramp((line + .003 - z)/.013) * ramp((z-1.625)/.054)
    amount *= ramp((-y-.004)/.073) * ramp((.088-abs(x))/.052)
    p = co.copy()
    p[:, 2] -= .016 * amount
    p[:, 1] += .004 * amount
    ob.shape_key_add(name="shout", from_mix=False).data.foreach_set("co", p.ravel())


def build_hair(armature, style, quick=False):
    ob = _hair_mesh(armature, f"hair_{style}", hair_shape(style), (-0.2, -0.15, 1.38), (0.2, 0.24, 2.03),
                    0.008 if quick else 0.003, 2500 if quick else 8000)
    if style in ("long", "mullet", "ponytail"):
        # Red gives the free length of the lock. Keep the scalp fixed.
        x, y, z = _get_co(ob.data).T
        root, tip = {"long": (1.78, 1.43), "mullet": (1.77, 1.51), "ponytail": (1.81, 1.60)}[style]
        weight = np.clip((root-z)/(root-tip), 0, 1) * np.clip((y+.02)/.07, 0, 1)
        data = np.ones((len(x), 4), np.float32)
        data[:, 0] = weight
        col = ob.data.color_attributes.new("length", "FLOAT_COLOR", "POINT")
        col.data.foreach_set("color", data.ravel())
        ob.data.color_attributes.active_color = col
    return ob


def build_facial_hair(armature, style, quick=False):
    """Facial hair, with the face shapes of the body so that it stays on the face it is worn on."""
    ob = _hair_mesh(armature, f"facial_{style}", facial_hair_shape(style), (-0.12, -0.17, 1.58),
                    (0.12, 0.05, 1.82), 0.005 if quick else 0.003, 1200 if quick else 2500)
    co = _get_co(ob.data)
    ob.shape_key_add(name="Basis", from_mix=False)
    for key, face in FACE_SHAPES.items():
        p = facial_hair_shape(style, **face).project(co, iters=6)
        ob.shape_key_add(name=key, from_mix=False).data.foreach_set("co", p.astype(np.float32).ravel())
    _jaw_shape(ob, co)
    return ob


def _hair_mesh(armature, name, shape, bmin, bmax, h, target_tris):
    """A mesh in the hair material, skinned entirely to the head."""
    ob = _mesh_from_shape(name, shape, bmin, bmax, h, target_tris)
    me = ob.data
    _set_weights(ob, {"head": np.ones(len(me.vertices), np.float32)})
    # Store strand coordinates before skinning, jaw morphs and follow-through.
    # Wrap the sides towards the nape without a seam across the face.
    x, y, z = _get_co(me).T
    strand = x * (1.0 + 3.0 * y)
    uv = np.stack([0.5 + strand, z - 1.25], 1)
    loops = np.empty(len(me.loops), np.int64)
    me.loops.foreach_get("vertex_index", loops)
    layer = me.uv_layers.new(name="UVMap")
    layer.data.foreach_set("uv", uv[loops].astype(np.float32).ravel())
    me.materials.append(_material("hair", (0.15, 0.1, 0.06)))
    _bind(ob, armature)
    return ob


def build_eyes(armature):
    """Two eyeballs facing forward. Color R = angle from the eye's forward axis / 90 deg."""
    me = bpy.data.meshes.new("eyes")
    bm = bmesh.new()
    from mathutils import Matrix
    for side in rig.SIDES:
        s = rig.side_sign(side)
        m = Matrix.Translation((s * EYE[0], EYE[1], EYE[2])) @ Matrix.Rotation(np.pi / 2, 4, "X")
        bmesh.ops.create_uvsphere(bm, u_segments=24, v_segments=16, radius=EYE_RADIUS, matrix=m)
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new("eyes", me)
    bpy.context.scene.collection.objects.link(ob)

    # Point colors (corner colors export in a non-deterministic order).
    co = _get_co(me)
    centre = np.array([EYE], np.float32) * np.where(co[:, :1] > 0, 1, [[-1, 1, 1]])
    local = co - centre
    fwd = -local[:, 1] / np.maximum(np.linalg.norm(local, axis=1), 1e-6)
    data = np.zeros((len(co), 4), np.float32)
    data[:, 0] = np.degrees(np.arccos(np.clip(fwd, -1, 1))) / 90.0
    # Vertical lid coordinate, independent of the animated head orientation.
    data[:, 1] = .5 + local[:, 2] / (2 * EYE_RADIUS)
    data[:, 3] = 1
    col = me.color_attributes.new("Color", "FLOAT_COLOR", "POINT")
    col.data.foreach_set("color", data.ravel())
    for poly in me.polygons:
        poly.use_smooth = True
    me.color_attributes.active_color = col
    _set_weights(ob, {"head": np.ones(len(me.vertices), np.float32)})
    me.materials.append(_material("eyes", (1, 1, 1)))
    _bind(ob, armature)
    return ob
