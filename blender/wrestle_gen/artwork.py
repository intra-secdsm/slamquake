"""Printed artwork: the game's lettering, its logo and star emblem, and everything they are printed on.

Shapes are outlines in metres. Each one is drawn from its exact distance field, so edges, outlines and
bevels stay crisp at any size.
"""
import math

import numpy as np

from . import raster
from .physique import ramp
from .textures import FOLDER

INK = (0.020, 0.018, 0.055)
MIDNIGHT = (0.030, 0.036, 0.120)
PINK = (1.00, 0.10, 0.55)
CYAN = (0.05, 0.80, 0.95)
YELLOW = (1.00, 0.80, 0.08)
PAPER = (0.96, 0.96, 0.98)

# Heavy capitals, 100 units tall: a list of outlines each, holes included.
_SLIT = [(27, 24), (27, 76), (43, 76), (43, 24)]
_RING = [(12, 0), (0, 12), (0, 88), (12, 100), (58, 100), (70, 88), (70, 12), (58, 0)]
GLYPHS = {
    "A": [[(0, 0), (19, 100), (53, 100), (72, 0), (45, 0), (42, 17), (30, 17), (27, 0)], [(32.5, 38), (39.5, 38), (37, 72), (35, 72)]],
    "B": [[(0, 0), (0, 100), (52, 100), (64, 89), (64, 62), (55, 52), (66, 42), (66, 11), (54, 0)],
          [(26, 22), (26, 41), (40, 41), (40, 22)], [(26, 60), (26, 79), (39, 79), (39, 60)]],
    "C": [[(12, 0), (0, 12), (0, 88), (12, 100), (62, 100), (62, 76), (27, 76), (27, 24), (62, 24), (62, 0)]],
    "D": [[(0, 0), (0, 100), (52, 100), (68, 85), (68, 15), (52, 0)], [(27, 23), (27, 77), (42, 77), (42, 23)]],
    "E": [[(0, 0), (0, 100), (58, 100), (58, 77), (27, 77), (27, 62), (52, 62), (52, 40), (27, 40), (27, 23), (58, 23), (58, 0)]],
    "F": [[(0, 0), (0, 100), (58, 100), (58, 77), (27, 77), (27, 60), (52, 60), (52, 37), (27, 37), (27, 0)]],
    "G": [[(12, 0), (0, 12), (0, 88), (12, 100), (64, 100), (64, 76), (27, 76), (27, 24), (40, 24), (40, 36), (33, 36),
           (33, 57), (66, 57), (66, 0)]],
    "H": [[(0, 0), (0, 100), (27, 100), (27, 62), (43, 62), (43, 100), (70, 100), (70, 0), (43, 0), (43, 38), (27, 38), (27, 0)]],
    "I": [[(0, 0), (0, 100), (28, 100), (28, 0)]],
    "J": [[(0, 12), (0, 36), (24, 36), (24, 24), (33, 24), (33, 100), (60, 100), (60, 12), (48, 0), (12, 0)]],
    "K": [[(0, 0), (0, 100), (27, 100), (27, 66), (45, 100), (75, 100), (50, 55), (77, 0), (47, 0), (27, 41)]],
    "L": [[(0, 0), (0, 100), (27, 100), (27, 24), (58, 24), (58, 0)]],
    "M": [[(0, 0), (0, 100), (27, 100), (43, 58), (59, 100), (86, 100), (86, 0), (60, 0), (60, 50), (48, 20), (38, 20), (26, 50), (26, 0)]],
    "N": [[(0, 0), (0, 100), (27, 100), (46, 50), (46, 100), (72, 100), (72, 0), (46, 0), (26, 50), (26, 0)]],
    "O": [_RING, _SLIT],
    "P": [[(0, 0), (0, 100), (54, 100), (66, 88), (66, 44), (54, 32), (27, 32), (27, 0)], [(27, 54), (27, 78), (40, 78), (40, 54)]],
    "Q": [[(12, 0), (0, 12), (0, 88), (12, 100), (58, 100), (70, 88), (70, 14), (84, -12), (58, -12), (52, 0)], _SLIT],
    "R": [[(0, 0), (0, 100), (54, 100), (66, 88), (66, 50), (56, 40), (71, 0), (43, 0), (31, 34), (27, 34), (27, 0)],
          [(27, 55), (27, 78), (40, 78), (40, 55)]],
    "S": [[(0, 0), (0, 24), (37, 24), (37, 39), (12, 39), (0, 51), (0, 88), (12, 100), (64, 100), (64, 76), (27, 76), (27, 62),
           (52, 62), (64, 50), (64, 12), (52, 0)]],
    "T": [[(19, 0), (19, 76), (0, 76), (0, 100), (66, 100), (66, 76), (47, 76), (47, 0)]],
    "U": [[(12, 0), (0, 12), (0, 100), (27, 100), (27, 24), (43, 24), (43, 100), (70, 100), (70, 12), (58, 0)]],
    "V": [[(20, 0), (0, 100), (28, 100), (36, 40), (44, 100), (72, 100), (52, 0)]],
    "W": [[(14, 0), (0, 100), (26, 100), (31, 44), (40, 84), (58, 84), (67, 44), (72, 100), (98, 100), (84, 0), (58, 0), (49, 40), (40, 0)]],
    "X": [[(0, 0), (21, 51), (2, 100), (31, 100), (37, 76), (43, 100), (72, 100), (53, 51), (74, 0), (45, 0), (37, 27), (29, 0)]],
    "Y": [[(22, 0), (22, 40), (0, 100), (28, 100), (36, 66), (44, 100), (72, 100), (50, 40), (50, 0)]],
    "Z": [[(0, 0), (0, 22), (30, 76), (2, 76), (2, 100), (62, 100), (62, 79), (32, 24), (62, 24), (62, 0)]],
    "0": [_RING, _SLIT],
    "1": [[(12, 0), (12, 68), (0, 60), (0, 82), (20, 100), (40, 100), (40, 0)]],
    "2": [[(0, 0), (0, 38), (12, 50), (37, 60), (37, 77), (27, 77), (27, 66), (2, 66), (2, 88), (14, 100), (52, 100), (64, 88),
           (64, 56), (54, 45), (28, 34), (28, 24), (64, 24), (64, 0)]],
    "3": [[(12, 0), (0, 12), (0, 34), (26, 34), (26, 23), (38, 23), (38, 40), (18, 40), (18, 60), (38, 60), (38, 77), (26, 77),
           (26, 66), (2, 66), (2, 88), (14, 100), (52, 100), (64, 88), (64, 60), (54, 50), (65, 40), (65, 12), (53, 0)]],
    "4": [[(38, 0), (38, 17), (0, 17), (0, 38), (28, 100), (56, 100), (29, 39), (38, 39), (38, 58), (64, 58), (64, 39), (72, 39),
           (72, 17), (64, 17), (64, 0)]],
    "5": [[(12, 0), (0, 12), (0, 34), (26, 34), (26, 23), (38, 23), (38, 43), (0, 43), (4, 100), (62, 100), (62, 77), (28, 77),
           (27, 65), (52, 65), (64, 53), (64, 12), (52, 0)]],
    "6": [[(12, 0), (0, 12), (0, 88), (12, 100), (60, 100), (60, 77), (27, 77), (27, 62), (54, 62), (66, 50), (66, 12), (54, 0)],
          [(27, 23), (27, 41), (40, 41), (40, 23)]],
    "7": [[(10, 0), (34, 76), (0, 76), (0, 100), (62, 100), (62, 78), (38, 0)]],
    "8": [[(12, 0), (0, 12), (0, 41), (9, 51), (1, 61), (1, 88), (13, 100), (55, 100), (67, 88), (67, 61), (59, 51), (68, 41), (68, 12), (56, 0)],
          [(27, 21), (27, 40), (41, 40), (41, 21)], [(27, 61), (27, 79), (41, 79), (41, 61)]],
    "9": [[(6, 0), (6, 23), (39, 23), (39, 38), (12, 38), (0, 50), (0, 88), (12, 100), (54, 100), (66, 88), (66, 12), (54, 0)],
          [(26, 59), (26, 77), (39, 77), (39, 59)]],
    "!": [[(2, 100), (30, 100), (24, 33), (8, 33)], [(4, 0), (4, 23), (28, 23), (28, 0)]],
    "?": [[(20, 33), (20, 48), (38, 60), (38, 77), (27, 77), (27, 66), (2, 66), (2, 88), (14, 100), (52, 100), (64, 88), (64, 57), (46, 42), (46, 33)],
          [(20, 0), (20, 23), (46, 23), (46, 0)]],
    "'": [[(4, 100), (26, 100), (20, 66), (10, 66)]],
    ".": [[(0, 0), (0, 24), (24, 24), (24, 0)]],
    "-": [[(0, 38), (0, 62), (34, 62), (34, 38)]],
    "#": [[(8, 0), (11, 22), (0, 22), (0, 42), (14, 42), (16, 58), (3, 58), (3, 78), (19, 78), (22, 100), (42, 100), (39, 78), (49, 78),
           (52, 100), (72, 100), (69, 78), (80, 78), (80, 58), (66, 58), (64, 42), (77, 42), (77, 22), (61, 22), (58, 0), (38, 0),
           (41, 22), (31, 22), (28, 0)], [(34, 42), (44, 42), (46, 58), (36, 58)]],
}
SPACE = 34


# ------------------------------------------------------------------ outlines

def star(outer, inner, points=5, at=(0.0, 0.0), turn=0.0):
    a = turn + math.pi / 2 + np.arange(points * 2) * math.pi / points
    r = np.where(np.arange(points * 2) % 2 == 0, outer, inner)
    return np.stack([at[0] + r * np.cos(a), at[1] + r * np.sin(a)], 1)


def bolt(length, width, at=(0.0, 0.0), turn=0.0, flip=1):
    """A lightning bolt pointing down before it is turned."""
    p = np.array([(-0.10, 0.50), (0.42, 0.50), (0.14, 0.12), (0.46, 0.12), (-0.30, -0.50), (-0.06, -0.06), (-0.40, -0.06)])
    p = p * [width * flip, length]
    c, s = math.cos(turn), math.sin(turn)
    return p @ np.array([[c, s], [-s, c]]) + at


def spread(text, gap=7):
    """Each letter's outlines and how far along the line it stands, in units; the last entry is the width."""
    out, x = [], 0.0
    for ch in text:
        if ch == " ":
            x += SPACE
            continue
        loops = [np.array(loop, float) for loop in GLYPHS[ch]]
        out.append((loops, x))
        x += max(loop[:, 0].max() for loop in loops) + gap
    return out, x - gap


def lettering(text, height, at=(0.0, 0.0), slant=0.0, gap=7, grow=None, width=None):
    """Outlines of a line of text centred on `at`: a list of letters, each a list of loops. `grow` maps the
    place along the line (-1..1) to a factor on the letters' height."""
    letters, total = spread(text, gap)
    sx = height / 100 if width is None else width / total
    out = []
    for loops, x in letters:
        mine = []
        for loop in loops:
            p = (loop + [x - total / 2, -50]) * [sx, height / 100]
            if grow:
                p[:, 1] *= grow(p[:, 0] / (total * sx / 2))
            p[:, 0] += slant * p[:, 1]
            mine.append(p + at)
        out.append(mine)
    return out


def around(text, height, radius, middle, at=(0.0, 0.0), gap=10, inward=False):
    """Lettering on a circle, centred on the angle `middle`; `inward` puts its feet outside (for the bottom half)."""
    letters, total = spread(text, gap)
    k = height / 100
    out = []
    for loops, x in letters:
        mine = []
        for loop in loops:
            fine = np.concatenate([a + (b - a) * np.linspace(0, 1, 7)[:-1, None] for a, b in zip(loop, np.roll(loop, -1, 0))])
            along, up = (fine[:, 0] + x - total / 2) * k, (fine[:, 1] - 50) * k
            r = radius - up if inward else radius + up
            a = middle + along / radius if inward else middle - along / radius
            mine.append(np.stack([at[0] + r * np.cos(a), at[1] + r * np.sin(a)], 1))
        out.append(mine)
    return out


def distance(x, y, loops):
    """Signed distance to outlines: negative inside, with holes by the even-odd rule."""
    best = np.full(x.shape, np.inf)
    inside = np.zeros(x.shape, bool)
    for loop in loops:
        for (ax, ay), (bx, by) in zip(loop, np.roll(loop, -1, 0)):
            ex, ey = bx - ax, by - ay
            length = ex * ex + ey * ey
            if length < 1e-18:
                continue
            wx, wy = x - ax, y - ay
            t = np.clip((wx * ex + wy * ey) / length, 0, 1)
            best = np.minimum(best, (wx - ex * t) ** 2 + (wy - ey * t) ** 2)
            if ay != by:
                inside ^= ((ay <= y) != (by <= y)) & (wx < wy * (ex / ey))
    d = np.sqrt(best)
    return np.where(inside, -d, d)


def sides(letter, drop):
    """The faces that an outline leaves behind when it is pushed back along `drop`: (corners, direction out)."""
    out = []
    for k, loop in enumerate(letter):
        area = 0.5 * np.sum(loop[:, 0] * np.roll(loop[:, 1], -1) - np.roll(loop[:, 0], -1) * loop[:, 1])
        turn = np.sign(area) * (1 if k == 0 or not _encloses(letter[0], loop[0]) else -1)
        for a, b in zip(loop, np.roll(loop, -1, 0)):
            n = np.array([b[1] - a[1], a[0] - b[0]]) * turn
            n = n / max(np.hypot(*n), 1e-12)
            if n @ drop > 1e-9:
                out.append((np.array([a, b, b + drop, a + drop]), n))
    return out


def _encloses(loop, point):
    return distance(np.array([point[0]]), np.array([point[1]]), [loop])[0] < 0


# ------------------------------------------------------------------ a picture

class Sheet:
    """A picture `width` x `height` metres, centred on the origin. `rgb` is what is printed and `ink` where."""

    def __init__(self, width, height, columns, rows, colour=None):
        self.columns, self.rows = columns, rows
        self.px = width / columns
        x = ((np.arange(columns) + 0.5) / columns - 0.5) * width
        y = (0.5 - (np.arange(rows) + 0.5) / rows) * height
        self.x, self.y = np.meshgrid(x, y)
        self.rgb = np.zeros((rows, columns, 3))
        self.ink = np.zeros((rows, columns))
        if colour is not None:
            self.rgb[:] = colour
            self.ink[:] = 1.0

    def window(self, loops, margin):
        """The part of the picture that `loops` and a margin round them can reach."""
        p = np.concatenate(loops)
        near = (self.x[0] > p[:, 0].min() - margin) & (self.x[0] < p[:, 0].max() + margin)
        level = (self.y[:, 0] > p[:, 1].min() - margin) & (self.y[:, 0] < p[:, 1].max() + margin)
        if not near.any() or not level.any():
            return None
        i, j = np.nonzero(level)[0], np.nonzero(near)[0]
        return np.s_[i[0]:i[-1] + 1, j[0]:j[-1] + 1]

    def cover(self, d):
        return np.clip(0.5 - d / (1.2 * self.px), 0, 1)

    def paint(self, at, mask, colour):
        """Lay a colour over what is there, which may be nothing yet."""
        below = self.ink[at] * (1 - mask)
        ink = mask + below
        share = mask / np.maximum(ink, 1e-9)
        self.rgb[at] += (np.asarray(colour) - self.rgb[at]) * share[..., None]
        self.ink[at] = ink

    def ring(self, inner, outer, colour):
        r = np.hypot(self.x, self.y)
        self.paint(np.s_[:, :], self.cover(np.maximum(r - outer, inner - r)), colour)

    def shape(self, loops, colour, grow=0.0, hollow=None):
        """Fill outlines, `grow` metres larger; `hollow` keeps only a rim that wide inside the edge."""
        at = self.window(loops, abs(grow) + 3 * self.px)
        if at is None:
            return
        d = distance(self.x[at], self.y[at], loops) - grow
        mask = self.cover(d)
        if hollow:
            mask = mask * (1 - self.cover(d + hollow))
        self.paint(at, mask, colour)

    def glow(self, loops, colour, reach, strength=1.0):
        at = self.window(loops, 4 * reach)
        if at is None:
            return
        d = np.maximum(distance(self.x[at], self.y[at], loops), 0)
        self.rgb[at] += np.asarray(colour) * (strength * np.exp(-d / reach))[..., None]

    def arc(self, seed, start, end, jag, width, colour, forks=3, steps=5):
        """A spark that jumps from one point to another, with forks: a white core in coloured light."""
        rng = np.random.default_rng(seed)
        lines = [(np.array([start, end], float), width)]
        for k in range(forks):
            lines.append((None, width * 0.55))
        main = None
        for line, w in lines:
            if line is None:
                k = rng.integers(len(main) // 5, len(main) * 4 // 5)
                way = (np.array(end, float) - start) * rng.uniform(0.15, 0.35)
                a = rng.choice([-1, 1]) * rng.uniform(0.5, 1.0)
                way = np.array([way[0] * math.cos(a) - way[1] * math.sin(a), way[0] * math.sin(a) + way[1] * math.cos(a)])
                line = np.array([main[k], main[k] + way])
            size = jag * np.linalg.norm(line[-1] - line[0])
            for _ in range(steps):
                mid = (line[1:] + line[:-1]) / 2 + rng.normal(0, size, (len(line) - 1, 2)) * 0.5
                line = np.insert(line, np.arange(1, len(line)), mid, 0)
                size *= 0.52
            if main is None:
                main = line
            at = self.window([line], 9 * w)
            if at is None:
                continue
            x, y = self.x[at], self.y[at]
            best = np.full(x.shape, np.inf)
            n = len(line) - 1
            for i, ((ax, ay), (bx, by)) in enumerate(zip(line, line[1:])):
                ex, ey = bx - ax, by - ay
                t = np.clip(((x - ax) * ex + (y - ay) * ey) / max(ex * ex + ey * ey, 1e-12), 0, 1)
                thin = 1 - 0.75 * (i + t) / n
                best = np.minimum(best, np.hypot(x - ax - ex * t, y - ay - ey * t) / thin)
            light = np.exp(-best / (2.4 * w))
            self.rgb[at] += np.asarray(colour) * (0.75 * light)[..., None]
            core = np.clip((w - best) / (0.7 * w), 0, 1)
            self.paint(at, core, (0.92, 0.98, 1.0))


# ------------------------------------------------------------------ the logo

_CHROME = np.array([(0.00, 0.20, 0.22, 0.38), (0.10, 0.42, 0.47, 0.64), (0.30, 0.74, 0.79, 0.90), (0.455, 1.00, 1.00, 1.00),
                    (0.47, 0.07, 0.08, 0.15), (0.56, 0.24, 0.26, 0.37), (0.76, 0.62, 0.67, 0.79), (1.00, 0.95, 0.97, 1.00)])


_FIRE = np.array([(0.00, 0.93, 0.25, 0.02), (0.35, 1.00, 0.50, 0.02), (0.70, 1.00, 0.80, 0.06), (1.00, 1.00, 0.97, 0.45)])


def chrome(level):
    """Polished lettering that mirrors a pale sky over a dark horizon; `level` is 0 at its feet and 1 at the top."""
    return np.stack([np.interp(level, _CHROME[:, 0], _CHROME[:, i]) for i in (1, 2, 3)], -1)


def fire(level):
    return np.stack([np.interp(level, _FIRE[:, 0], _FIRE[:, i]) for i in (1, 2, 3)], -1)


def block(sheet, letters, drop, colour, outlines=()):
    """The sides of letters that stand out towards the viewer, after any number of (width, colour) outlines."""
    boxes = []
    for letter in letters:
        faces = sides(letter, drop)
        at = sheet.window([p + s for p in letter for s in (0 * drop, drop)], max([w for w, _ in outlines], default=0) + 3 * sheet.px)
        if at is None:
            continue
        x, y = sheet.x[at], sheet.y[at]
        d = np.minimum.reduce([distance(x, y, letter), distance(x, y, [p + drop for p in letter])] + [distance(x, y, [f]) for f, _ in faces])
        boxes.append((letter, at, faces, d))
    for width, tint in outlines:
        for _, at, _, d in boxes:
            sheet.paint(at, sheet.cover(d - width), tint)
    for _, _, faces, _ in boxes:
        for face, n in faces:
            sheet.shape([face], np.asarray(colour) * (0.62 + 0.38 * float(n @ (-0.96, 0.28))), grow=0.35 * sheet.px)
    return boxes


def logo(sheet, letters, height, depth=0.16, rim=YELLOW, side=PINK, face=chrome):
    """Bevelled chrome capitals standing on coloured blocks, with a bright line round the lot."""
    drop = np.array([-0.55, -1.0]) * depth * height
    bevel, line = 0.050 * height, 0.030 * height
    for letter, at, _, _ in block(sheet, letters, drop, side, ((3.4 * line, INK), (2.3 * line, rim), (1.0 * line, INK))):
        x, y = sheet.x[at], sheet.y[at]
        d = distance(x, y, letter)
        sheet.paint(at, sheet.cover(d - 0.5 * line), INK)
        ys = np.concatenate(letter)[:, 1]
        level = (y - ys.min()) / (ys.max() - ys.min())
        # each edge of the bevel catches the light by the way it faces
        gy, gx = np.gradient(d, -sheet.px, sheet.px)
        lit = (-0.50 * gx + 0.87 * gy) / np.maximum(np.hypot(gx, gy), 1e-6)
        wobble = 0.012 * np.sin(x / height * 21) + 0.010 * np.sin(x / height * 47 + 1.0)
        front = face(np.clip(level + wobble, 0, 1))
        edge = np.where(lit > 0, 0.62 + 0.38 * lit, 0.44 + 0.34 * lit)[..., None] * np.array([0.97, 0.98, 1.05])
        edge = edge if face is chrome else np.clip(front * (0.55 + 0.9 * edge), 0, 1)
        rise = np.clip((d + bevel) / sheet.px + 0.5, 0, 1)[..., None]
        sheet.paint(at, sheet.cover(d), front * (1 - rise) + np.clip(edge, 0, 1) * rise)


def wordmark(sheet, width, at=(0.0, 0.0), **options):
    """SLAMQUAKE!, taller towards both ends, as on the box."""
    total = spread("SLAMQUAKE!")[1]
    height = width / total * 100 * 1.12
    letters = lettering("SLAMQUAKE!", height, at, slant=0.10, width=width, grow=lambda t: 0.86 + 0.26 * np.abs(t) ** 1.7)
    logo(sheet, letters, height, **options)
    return height


def facets(sheet, outer, inner, at, light, dark, turn=0.0, points=5):
    """A star cut like a gem: every point has a light and a dark side."""
    p = star(outer, inner, points, at, turn)
    middle = np.array(at, float)
    for i in range(len(p)):
        a, b = p[i], p[(i + 1) % len(p)]
        way = (a + b) / 2 - middle
        lit = 0.5 + 0.5 * (-0.5 * way[0] + 0.85 * way[1]) / np.hypot(*way)
        tone = np.asarray(dark) + (np.asarray(light) - dark) * (0.25 + 0.75 * lit if i % 2 else 0.55 * lit)
        sheet.shape([np.array([middle, a, b])], tone, grow=0.4 * sheet.px)


# ------------------------------------------------------------------ prints

def ring_print(size=2048):
    """The middle of the canvas, 3.3 m across: flat inks, read from the hard camera."""
    s = Sheet(3.3, 3.3, size, size)
    band_in, band_out = 1.155, 1.445
    navy, pink, cyan = (0.045, 0.055, 0.20), (0.86, 0.055, 0.36), (0.03, 0.46, 0.66)
    # rays behind the star
    x, y = s.x, s.y
    r, a = np.hypot(x, y), np.arctan2(y, x)
    ray = np.clip(0.5 + np.sin(a * 30) * r / 30 / s.px, 0, 1) * np.clip((band_in - r) / s.px, 0, 1) * ramp((r - 0.25) / 0.5)
    s.paint(np.s_[:, :], 0.34 * ray, cyan)
    s.ring(band_in, band_out, navy)
    s.ring(1.53, 1.585, pink)
    s.ring(band_in - 0.055, band_in - 0.022, pink)
    for text, middle, inward in (("SUPLEX SPECTACULAR!", math.pi / 2, False), ("BIG MUSCLES. BIGGER EGOS.", -math.pi / 2, True)):
        for letter in around(text, 0.155, (band_in + band_out) / 2, middle, gap=13, inward=inward):
            s.shape(letter, (0.90, 0.91, 0.95))
    for side in (0.0, math.pi):
        s.shape([star(0.085, 0.036, at=(1.30 * math.cos(side), 1.30 * math.sin(side)))], (1.0, 0.74, 0.10))
    p = star(1.02, 0.43)
    s.shape([p], navy, grow=0.050)
    facets(s, 1.02, 0.43, (0, 0), (0.97, 0.12, 0.46), (0.50, 0.02, 0.24))
    # the name across it
    letters = lettering("SLAMQUAKE!", 0.46, (0, -0.03), slant=0.10, width=2.06, grow=lambda t: 0.84 + 0.34 * np.abs(t) ** 1.7)
    block(s, letters, np.array([-0.030, -0.052]), (0.03, 0.50, 0.74), ((0.040, navy),))
    for letter in letters:
        s.shape(letter, navy, grow=0.007)
        s.shape(letter, (0.95, 0.96, 0.98))
    raster.write_png(FOLDER / "ring_print.png", np.dstack([raster.bleed(s.rgb, s.ink > 0.02), s.ink]))


APRON = (6.96, 0.97)


def apron_print(columns=4096, rows=576):
    """One side of the ring's skirt."""
    w, h = APRON
    s = Sheet(w, h, columns, rows, MIDNIGHT)
    x, y = s.x, s.y
    # purple light behind the name, with rays out of it
    a = np.arctan2(y * 2.2, x)
    r = np.hypot(x / 2.6, y / 0.75)
    light = np.exp(-r ** 2 * 0.75)
    s.rgb += light[..., None] * np.array([0.23, 0.02, 0.34])
    rays = ramp((np.sin(a * 17 + 0.6 * np.sin(a * 5)) - 0.10) / 0.5) * np.exp(-np.abs(np.hypot(x, y * 2.2) - 1.9) / 1.3)
    s.rgb += rays[..., None] * np.array([0.10, 0.02, 0.20])
    s.rgb *= (0.72 + 0.28 * ramp((y + h / 2) / h))[..., None]
    # half-tone dots fade in towards the corners
    cell = 0.026
    u, v = (x + y) / (cell * math.sqrt(2)), (x - y) / (cell * math.sqrt(2))
    dot = np.hypot(u - np.rint(u), v - np.rint(v)) * cell
    grow = 0.45 * cell * ramp((np.abs(x) - 1.7) / 1.9)
    s.paint(np.s_[:, :], 0.55 * s.cover(dot - grow), (0.10, 0.13, 0.42))
    for k, (x0, y0, x1, y1) in enumerate([(-2.05, 0.02, -3.40, 0.30), (-2.1, -0.10, -3.35, -0.33), (2.1, 0.08, 3.38, 0.27),
                                          (2.05, -0.08, 3.42, -0.31), (-1.2, 0.33, 0.9, 0.42), (1.3, -0.38, -0.7, -0.43)]):
        s.arc(100 + k, (x0, y0), (x1, y1), 0.10, 0.0052, (0.10, 0.42, 1.0))
    # chevrons pointing at the name from both ends, and a star beyond them
    for sx in (-1, 1):
        for k, colour in enumerate((CYAN, PINK, CYAN)):
            x0 = sx * (2.30 + 0.20 * k)
            tip = -sx * 0.17
            p = np.array([(x0, -0.30), (x0 + sx * 0.10, -0.30), (x0 + sx * 0.10 + tip, 0), (x0 + sx * 0.10, 0.30), (x0, 0.30), (x0 + tip, 0)])
            s.shape([p], INK, grow=0.016)
            s.shape([p], colour)
        s.shape([star(0.29, 0.122, at=(sx * 3.06, -0.01))], INK, grow=0.030)
        s.shape([star(0.29, 0.122, at=(sx * 3.06, -0.01))], YELLOW, grow=0.013)
        facets(s, 0.275, 0.116, (sx * 3.06, -0.01), (1.0, 0.24, 0.62), (0.52, 0.0, 0.30))
    wordmark(s, 3.55, (0.02, 0.045), depth=0.15)
    # a printed border top and bottom
    for edge in (-1, 1):
        d = np.abs(y - edge * (h / 2 - 0.040)) - 0.0085
        s.paint(np.s_[:, :], s.cover(d), PINK if edge > 0 else CYAN)
    raster.write_png(FOLDER / "apron_print.png", np.clip(s.rgb, 0, 1))


# Where each sign lies in signs.png: pixels from the left and the top, size, and its size in metres.
SIGNS = {
    "barrier_a": (0, 0, 1016, 404, 1.96, 0.78), "barrier_b": (1032, 0, 1016, 404, 1.96, 0.78),
    "desk": (0, 420, 1016, 240, 2.54, 0.60), "pad": (1032, 420, 336, 256, 0.252, 0.192), "steps": (1384, 420, 500, 160, 0.90, 0.288),
    "exit": (1384, 596, 256, 112, 0.64, 0.28),
    "banner_pink": (0, 728, 400, 640, 2.0, 3.2), "banner_blue": (416, 728, 400, 640, 2.0, 3.2), "banner_gold": (832, 728, 400, 640, 2.0, 3.2),
    # the other tour stops
    "gala": (1248, 728, 400, 640, 2.0, 3.2), "pit": (1664, 728, 384, 256, 1.8, 1.2), "danger": (1664, 1000, 256, 192, 0.8, 0.6),
    "rules": (1664, 1208, 384, 160, 2.4, 1.0), "gym_a": (0, 1384, 304, 486, 1.5, 2.4), "gym_b": (320, 1384, 304, 486, 1.5, 2.4),
    "gym_c": (640, 1384, 304, 486, 1.5, 2.4), "scoreboard": (960, 1384, 640, 288, 3.2, 1.44), "welcome": (960, 1688, 1072, 168, 4.4, 0.69),
    "bash": (1616, 1384, 432, 288, 2.4, 1.6), "surf_a": (0, 1888, 640, 144, 2.2, 0.495), "surf_b": (656, 1888, 640, 144, 2.2, 0.495),
    # on the back of the folding chair
    "chair": (1312, 1888, 344, 148, 0.264, 0.114),
}
SIGNS_SIZE = 2048
SEAT = (0.075, 0.085, 0.115)    # the folding chair's paint, as light


def spot(name, u, v):
    """Coordinates in signs.png of a place on a sign: `u` and `v` run 0..1 from its lower left corner."""
    x, y, w, h = SIGNS[name][:4]
    return np.stack([(x + np.asarray(u, float) * w) / SIGNS_SIZE, 1 - (y + (1 - np.asarray(v, float)) * h) / SIGNS_SIZE], -1)


def _sign(name, colour=None):
    _, _, w, h, wide, tall = SIGNS[name]
    return Sheet(wide, tall, w, h, colour)


def _night(s, strength=1.0):
    """The midnight field behind most signs: purple light in the middle, half-tone dots at the ends."""
    w, h = s.x.max(), s.y.max()
    s.rgb += (np.exp(-((s.x / w) ** 2 * 2.2 + (s.y / h) ** 2 * 0.9)) * strength)[..., None] * np.array([0.20, 0.02, 0.30])
    cell = h * 0.055
    u, v = (s.x + s.y) / (cell * math.sqrt(2)), (s.x - s.y) / (cell * math.sqrt(2))
    dot = np.hypot(u - np.rint(u), v - np.rint(v)) * cell
    s.paint(np.s_[:, :], 0.5 * s.cover(dot - 0.45 * cell * ramp((np.abs(s.x) / w - 0.55) / 0.5)), (0.10, 0.13, 0.42))


def _borders(s, margin, thick, top=PINK, bottom=CYAN):
    for edge, colour in ((1, top), (-1, bottom)):
        s.paint(np.s_[:, :], s.cover(np.abs(s.y - edge * (s.y.max() - margin)) - thick / 2), colour)


def _barrier_a():
    s = _sign("barrier_a", MIDNIGHT)
    _night(s)
    s.arc(7, (-0.90, 0.20), (-0.30, 0.31), 0.13, 0.004, (0.10, 0.42, 1.0))
    s.arc(8, (0.92, -0.22), (0.25, -0.31), 0.13, 0.004, (0.10, 0.42, 1.0))
    wordmark(s, 1.62, (0.01, 0.02))
    _borders(s, 0.030, 0.012)
    return s


def _barrier_b():
    s = _sign("barrier_b", MIDNIGHT)
    _night(s, 0.6)
    for sx in (-1, 1):
        at = (sx * 0.80, 0.0)
        s.shape([star(0.155, 0.065, at=at)], YELLOW, grow=0.012)
        facets(s, 0.150, 0.063, at, (1.0, 0.24, 0.62), (0.52, 0.0, 0.30))
    for text, y, size in (("SUPLEX", 0.155, 0.235), ("SPECTACULAR!", -0.125, 0.200)):
        logo(s, lettering(text, size, (0.0, y), slant=0.16), size, depth=0.13, rim=(0.55, 0.10, 0.85), side=(0.42, 0.05, 0.62), face=fire)
    _borders(s, 0.030, 0.012)
    return s


def _pad():
    s = _sign("pad", (0.80, 0.035, 0.40))
    s.rgb *= (0.86 + 0.20 * ramp((s.y + 0.096) / 0.19))[..., None]
    s.shape([star(0.074, 0.031, at=(0, -0.004))], INK, grow=0.0075)
    s.shape([star(0.074, 0.031, at=(0, -0.004))], PAPER, grow=0.0035)
    facets(s, 0.070, 0.029, (0, -0.004), (1.0, 0.99, 1.0), (0.60, 0.62, 0.80))
    return s


def _desk():
    s = _sign("desk", MIDNIGHT)
    _night(s, 0.8)
    # a sound level running behind the name
    rng = np.random.default_rng(3)
    for i, x in enumerate(np.arange(-1.22, 1.23, 0.035)):
        tall = 0.05 + 0.20 * abs(math.sin(i * 0.53) * math.sin(i * 0.19 + 1)) * rng.uniform(0.6, 1.0)
        box = np.array([(x - 0.011, -tall), (x + 0.011, -tall), (x + 0.011, tall), (x - 0.011, tall)])
        s.shape([box], np.array(CYAN) * 0.55 if i % 3 else np.array(PINK) * 0.55)
    wordmark(s, 1.72, (0.01, 0.015))
    _borders(s, 0.022, 0.010)
    return s


def _steps():
    s = _sign("steps", (0.028, 0.045, 0.16))
    letters = lettering("SLAMQUAKE!", 0.115, (0.085, 0.0), slant=0.12, width=0.62)
    for letter in letters:
        s.shape(letter, (0.82, 0.84, 0.90))
    s.shape([star(0.085, 0.036, at=(-0.36, -0.004))], (0.93, 0.10, 0.46))
    return s


def _chair():
    """Stencilled on the pressed steel, and half worn off by the backs that have met it."""
    paint = np.where(np.array(SEAT) < 0.0031308, np.array(SEAT) * 12.92, 1.055 * np.array(SEAT) ** (1 / 2.4) - 0.055)       # as in a picture
    s = _sign("chair", paint)
    white = (0.86, 0.87, 0.90)
    _write(s, (("SLAMQUAKE!", 0.034, 0.012, 0.232),), white, 0.12)
    s.shape([np.array([(-0.116, -0.021), (0.116, -0.021), (0.116, -0.0175), (-0.116, -0.0175)])], PINK)
    _write(s, (("PLEASE REMAIN SEATED", 0.0125, -0.035, 0.200),), white)
    y, x = s.y.shape
    scratched = raster.noise((y, x), (10, 24), 71, 5, 0.70)
    s.rgb += (paint - s.rgb) * ramp((scratched - 0.62) / 0.08)[..., None]
    return s


def _exit():
    s = _sign("exit", (0.02, 0.30, 0.12))
    for letter in lettering("EXIT", 0.150, (-0.075, 0.0), gap=12):
        s.shape(letter, (0.85, 1.0, 0.90))
    s.shape([np.array([(0.165, 0.070), (0.165, -0.070), (0.275, 0.0)])], (0.85, 1.0, 0.90))
    return s


def _banner(name, field, dark, star_light, star_dark, rim):
    s = _sign(name, field)
    s.rgb += (np.asarray(dark) - field) * ramp((0.5 - s.y) / 3.0)[..., None]
    a, r = np.arctan2(s.y - 0.35, s.x), np.hypot(s.x, s.y - 0.35)
    s.paint(np.s_[:, :], 0.30 * np.clip(0.5 + np.sin(a * 16) * r / 16 / s.px, 0, 1) * ramp((r - 0.2) / 0.6), dark)
    s.shape([star(0.84, 0.35, at=(0, 0.35))], INK, grow=0.075)
    s.shape([star(0.84, 0.35, at=(0, 0.35))], rim, grow=0.040)
    facets(s, 0.82, 0.342, (0, 0.35), star_light, star_dark)
    wordmark(s, 1.72, (0.0, -0.78), rim=rim)
    for y, tall in ((-1.30, 0.045), (-1.40, 0.02)):
        s.paint(np.s_[:, :], s.cover(np.abs(s.y - y) - tall / 2), rim)
    s.paint(np.s_[:, :], s.cover(np.minimum(1.0 - np.abs(s.x), 1.6 - np.abs(s.y)) - 0.045), rim)
    return s


def _write(s, lines, colour, slant=0.0, **options):
    """Lines of plain lettering: (text, height, middle, width)."""
    for text, tall, y, wide in lines:
        for letter in lettering(text, tall, (0, y), slant=slant, width=wide):
            s.shape(letter, colour, **options)


def _by_hand(s, text, tall, width, y, colours, seed, shake=0.05):
    """Painted letter by letter, none of them quite level."""
    rng = np.random.default_rng(seed)
    for k, letter in enumerate(lettering(text, tall, (0, y), width=width)):
        middle = np.concatenate(letter).mean(0)
        a, lift, grow = rng.normal(0, shake), rng.normal(0, 0.04) * tall, rng.uniform(0.93, 1.07)
        spin = np.array([[math.cos(a), math.sin(a)], [-math.sin(a), math.cos(a)]]) * grow
        s.shape([(p - middle) @ spin + middle + (0, lift) for p in letter], colours[k % len(colours)])


def _school(name, field, line, words, top):
    """A felt banner from a school gym."""
    s = _sign(name, field)
    edge = np.minimum(0.75 - np.abs(s.x), 1.2 - np.abs(s.y))
    s.paint(np.s_[:, :], s.cover(np.abs(edge - 0.075) - 0.018), line)
    top(s, line)
    _write(s, words, line)
    return s


def _scoreboard():
    s = _sign("scoreboard", (0.012, 0.014, 0.020))
    white, amber = (0.75, 0.76, 0.74), (1.0, 0.42, 0.03)
    s.paint(np.s_[:, :], s.cover(np.abs(np.minimum(1.6 - np.abs(s.x), 0.72 - np.abs(s.y)) - 0.05) - 0.010), white)
    for x, name, score in ((-1.02, "MULES", "21"), (1.02, "GUEST", "19")):
        for letter in lettering(name, 0.17, (x, 0.48), width=0.72):
            s.shape(letter, white)
        s.shape([np.array([(x - 0.40, -0.52), (x + 0.40, -0.52), (x + 0.40, 0.30), (x - 0.40, 0.30)])], (0.03, 0.03, 0.035))
        for letter in lettering(score, 0.62, (x, -0.11), gap=16, width=0.62):
            s.glow(letter, amber, 0.030, 0.5)
            s.shape(letter, amber)
    for letter in lettering("SHOW", 0.13, (0, 0.50), width=0.42):
        s.shape(letter, white)
    for text, x, wide in (("8", -0.255, 0.17), ("05", 0.145, 0.40)):
        for letter in lettering(text, 0.32, (x, 0.18), gap=14, width=wide):
            s.glow(letter, amber, 0.025, 0.5)
            s.shape(letter, amber)
    for y in (0.10, 0.26):
        s.shape([star(0.028, 0.026, 6, (-0.115, y))], amber)
    _write(s, (("ROUND", 0.10, -0.22, 0.42),), white)
    for k in range(5):
        s.shape([star(0.038, 0.036, 8, (-0.24 + 0.12 * k, -0.42))], amber if k < 3 else (0.10, 0.05, 0.03))
    return s


def _welcome():
    s = _sign("welcome", (0.86, 0.84, 0.76))
    _by_hand(s, "WELCOME WRESTLING FANS!", 0.40, 4.0, 0.0, ((0.02, 0.09, 0.38), (0.02, 0.09, 0.38), (0.85, 0.16, 0.02)), 5)
    for x in (-2.09, 2.09):
        s.shape([star(0.085, 0.036, at=(x, 0.0))], (0.85, 0.16, 0.02))
    return s


def _stripes(s, inside, colour, step):
    s.paint(np.s_[:, :], np.clip(0.5 + (np.abs(((s.x + s.y) / step) % 1 - 0.5) - 0.25) * step / s.px, 0, 1) * inside, colour)


def _pit():
    s = _sign("pit", (0.80, 0.50, 0.03))
    black = (0.018, 0.016, 0.014)
    edge = np.minimum(0.9 - np.abs(s.x), 0.6 - np.abs(s.y))
    _stripes(s, s.cover(edge - 0.13), black, 0.17)
    s.paint(np.s_[:, :], s.cover(np.abs(edge - 0.145) - 0.010), black)
    _write(s, (("THE", 0.20, 0.27, 0.42), ("PIT", 0.50, -0.12, 1.15)), black)
    return s


def _danger():
    s = _sign("danger", (0.85, 0.83, 0.78))
    s.shape([np.array([(-0.37, 0.04), (0.37, 0.04), (0.37, 0.27), (-0.37, 0.27)])], (0.72, 0.02, 0.02))
    _write(s, (("DANGER!", 0.15, 0.155, 0.62),), PAPER)
    _write(s, (("FLYING", 0.115, -0.06, 0.48), ("BODIES", 0.115, -0.20, 0.48)), (0.02, 0.02, 0.02))
    return s


def _rules():
    """A bed sheet and a spray can."""
    s = _sign("rules", (0.56, 0.53, 0.46))
    red = (0.60, 0.015, 0.02)
    letters = lettering("NO RULES!", 0.60, (0.0, 0.04), width=2.05)
    rng = np.random.default_rng(12)
    for letter in letters:
        s.glow(letter, (-0.25, -0.40, -0.36), 0.030, 0.5)
        s.shape(letter, red, grow=0.012)
        foot = np.concatenate(letter)
        for x in rng.uniform(foot[:, 0].min() + 0.03, foot[:, 0].max() - 0.03, 2):
            long = rng.uniform(0.05, 0.22)
            s.shape([np.array([(x - 0.007, -0.27), (x + 0.007, -0.27), (x + 0.005, -0.26 - long), (x - 0.005, -0.26 - long)])], red)
    return s


def _bash():
    s = _sign("bash", (1.0, 0.45, 0.06))
    up = ramp((s.y + 0.8) / 1.6)[..., None]
    s.rgb[:] = np.array([0.95, 0.10, 0.32]) * (1 - up) + np.array([1.0, 0.62, 0.08]) * up
    r = np.hypot(s.x, s.y - 0.02)
    bars = np.clip((np.abs((s.y * 9) % 1 - 0.5) - 0.5 * np.clip((0.15 - s.y) / 0.9, 0, 0.6)) / (9 * s.px) + 0.5, 0, 1)
    s.paint(np.s_[:, :], s.cover(r - 0.62) * np.where(s.y < 0.15, bars, 1), (1.0, 0.90, 0.32))
    for text, y, size, wide in (("BEACH", 0.27, 0.46, 1.70), ("BASH!", -0.28, 0.52, 1.85)):
        logo(s, lettering(text, size, (0.02, y), slant=0.12, width=wide), size, depth=0.14, rim=(0.10, 0.75, 0.85), side=(0.01, 0.22, 0.42),
             face=lambda level: np.array([0.86, 0.94, 1.0]) + np.array([0.14, 0.06, -0.06]) * level[..., None])
    s.paint(np.s_[:, :], s.cover(np.abs(np.minimum(1.2 - np.abs(s.x), 0.8 - np.abs(s.y)) - 0.045) - 0.014), PAPER)
    return s


def _surfboard(name, field, stripes, emblem):
    s = _sign(name, field)
    for y0, y1, colour in stripes:
        s.shape([np.array([(-1.2, y0), (1.2, y0 + 0.05), (1.2, y1 + 0.05), (-1.2, y1)])], colour)
    emblem(s)
    return s


def _gala():
    s = _sign("gala", (0.38, 0.008, 0.030))
    gold = (1.0, 0.70, 0.14)
    s.rgb += (np.array([0.10, 0.0, 0.02]) - (0.38, 0.008, 0.030)) * ramp((0.9 - s.y) / 3.0)[..., None]
    a, r = np.arctan2(s.y - 0.55, s.x), np.hypot(s.x, s.y - 0.55)
    s.paint(np.s_[:, :], 0.28 * np.clip(0.5 + np.sin(a * 18) * r / 18 / s.px, 0, 1) * ramp((r - 0.2) / 0.6), (0.95, 0.30, 0.05))
    s.ring(0.0, 0.0, gold)
    middle = np.hypot(s.x, s.y - 0.55)
    s.paint(np.s_[:, :], s.cover(np.abs(middle - 0.68) - 0.030), gold)
    s.paint(np.s_[:, :], s.cover(np.abs(middle - 0.60) - 0.010), gold)
    s.shape([crown(0.86, (0, 0.55))], INK, grow=0.035)
    s.shape([crown(0.86, (0, 0.55))], gold)
    for x in (-0.26, 0.0, 0.26):
        s.shape([star(0.070, 0.030, at=(x, 0.40))], (0.75, 0.02, 0.06))
    for text, y, size, wide in (("CHAMPIONSHIP", -0.62, 0.30, 1.72), ("NIGHT", -1.00, 0.36, 1.05)):
        logo(s, lettering(text, size, (0.02, y), slant=0.08, width=wide), size, depth=0.12, rim=(0.75, 0.02, 0.06), side=(0.45, 0.12, 0.0), face=fire)
    s.paint(np.s_[:, :], s.cover(np.abs(np.minimum(1.0 - np.abs(s.x), 1.6 - np.abs(s.y)) - 0.060) - 0.018), gold)
    return s


def signs():
    """Everything else that is printed, on one sheet."""
    atlas = np.zeros((SIGNS_SIZE, SIGNS_SIZE, 3))
    done = np.zeros((SIGNS_SIZE, SIGNS_SIZE), bool)
    made = {"barrier_a": _barrier_a(), "barrier_b": _barrier_b(), "pad": _pad(), "desk": _desk(), "steps": _steps(), "exit": _exit(), "chair": _chair(),
            "banner_pink": _banner("banner_pink", (0.62, 0.02, 0.33), (0.22, 0.0, 0.22), (1.0, 0.98, 1.0), (0.45, 0.47, 0.72), YELLOW),
            "banner_blue": _banner("banner_blue", (0.02, 0.20, 0.52), (0.01, 0.03, 0.22), (1.0, 0.24, 0.62), (0.52, 0.0, 0.30), (0.10, 0.85, 1.0)),
            "banner_gold": _banner("banner_gold", (0.16, 0.03, 0.30), (0.04, 0.01, 0.12), (1.0, 0.86, 0.25), (0.62, 0.30, 0.02), PINK),
            "gala": _gala(), "pit": _pit(), "danger": _danger(), "rules": _rules(), "scoreboard": _scoreboard(), "welcome": _welcome(), "bash": _bash(),
            "gym_a": _school("gym_a", (0.012, 0.045, 0.21), (0.95, 0.62, 0.08), (("DISTRICT", 0.20, 0.22, 1.10), ("CHAMPS", 0.24, -0.10, 1.10), ("1987", 0.38, -0.58, 0.95)),
                             lambda s, c: s.shape([star(0.27, 0.112, at=(0, 0.70))], c)),
            "gym_b": _school("gym_b", (0.72, 0.13, 0.015), (0.93, 0.90, 0.80), (("STATE", 0.27, 0.20, 1.00), ("FINALS", 0.24, -0.14, 1.10), ("1989", 0.38, -0.60, 0.95)),
                             lambda s, c: s.shape([crown(0.44, (0, 0.70))], c)),
            "gym_c": _school("gym_c", (0.86, 0.82, 0.68), (0.012, 0.045, 0.21), (("HOME", 0.27, 0.18, 0.95), ("OF THE", 0.13, -0.09, 0.62), ("MULES", 0.38, -0.46, 1.16)),
                             lambda s, c: s.paint(np.s_[:, :], s.cover(np.maximum(np.abs(np.hypot(s.x, (s.y - 0.74) * 0.92) - 0.20) - 0.048, 0.60 - s.y)), c)),
            "surf_a": _surfboard("surf_a", (0.95, 0.90, 0.78), ((-0.10, -0.02, (0.02, 0.55, 0.70)), (0.0, 0.06, (0.98, 0.45, 0.05)), (0.08, 0.12, (0.90, 0.06, 0.32))),
                                 lambda s: s.shape([bolt(0.62, 0.40, (0.42, 0.0), 1.45)], (0.02, 0.04, 0.18), grow=0.01)),
            "surf_b": _surfboard("surf_b", (0.03, 0.42, 0.62), ((-0.16, -0.12, PAPER), (0.10, 0.14, PAPER)),
                                 lambda s: (s.shape([star(0.19, 0.08, at=(0.45, 0.02))], PAPER, grow=0.014), facets(s, 0.19, 0.08, (0.45, 0.02), (1.0, 0.80, 0.10), (0.90, 0.25, 0.02))))}
    for name, sheet in made.items():
        x, y, w, h = SIGNS[name][:4]
        atlas[y:y + h, x:x + w] = np.clip(sheet.rgb, 0, 1)
        done[y:y + h, x:x + w] = True
    raster.write_png(FOLDER / "signs.png", raster.bleed(atlas, done))


TABLE = (1.80, 0.75)        # metres


def table_print(columns=2048, rows=856):
    """The top of the ringside table: walnut laminate, the house's star, and a warning along both sides that nobody has
    ever heeded."""
    s = Sheet(*TABLE, columns, rows, (0.0, 0.0, 0.0))
    # Rings cut lengthwise: contours of a field that is stretched along the table, over a finer grain
    field = raster.noise((rows, columns), (5, 2), 81, 4, 0.5)
    rings = np.sin(2 * math.pi * (field * 9 + s.y * 2.2))
    fine = raster.noise((rows, columns), (150, 6), 82, 3)
    tone = np.clip(0.5 + 0.20 * rings + 0.55 * (fine - 0.5) + 0.35 * (raster.noise((rows, columns), (3, 3), 83, 3) - 0.5), 0, 1)[..., None]
    s.rgb = np.array((0.36, 0.205, 0.115)) * (1 - tone) + np.array((0.66, 0.43, 0.255)) * tone
    wood = s.rgb.copy()
    # the emblem, with the name running out of it on both sides
    band = np.abs(s.y) - 0.150
    s.paint(np.s_[:, :], s.cover(band - 0.016), YELLOW)
    s.paint(np.s_[:, :], s.cover(band), (0.085, 0.045, 0.20))
    s.ring(0.0, 0.232, INK)
    s.ring(0.0, 0.220, YELLOW)
    s.ring(0.0, 0.204, (0.72, 0.03, 0.36))
    facets(s, 0.190, 0.078, (0.0, -0.004), (1.0, 0.98, 1.0), (0.52, 0.50, 0.74))
    for side in (-1, 1):
        for letter in lettering("SLAM" if side < 0 else "QUAKE!", 0.165, (side * 0.550, 0.0), slant=0.10, width=0.56):
            s.shape(letter, PINK, grow=0.013)
            s.shape(letter, PAPER)
    # one line for each side of the table
    for way in (1, -1):
        for letter in lettering("NOT RATED FOR SUPLEXES", 0.058, (0.0, -0.262), slant=0.0, width=1.12):
            s.shape([p * way for p in letter], (0.95, 0.92, 0.84))
    # Trays, elbows and one or two wrestlers have been over it
    lost = ramp((raster.noise((rows, columns), (14, 30), 84, 5, 0.72) - 0.655) / 0.06)[..., None]
    s.rgb += (wood - s.rgb) * 0.85 * lost
    raster.write_png(FOLDER / "table_print.png", np.clip(s.rgb, 0, 1))


# ------------------------------------------------------------------ what the fans wear and hold up

def heart(size, at=(0.0, 0.0)):
    t = np.linspace(0, 2 * math.pi, 40, endpoint=False)
    x, y = 16 * np.sin(t) ** 3, 13 * np.cos(t) - 5 * np.cos(2 * t) - 2 * np.cos(3 * t) - np.cos(4 * t)
    return np.stack([x, y + 2], 1) * size / 32 + at


def crown(size, at=(0.0, 0.0)):
    p = [(-0.50, -0.30), (0.50, -0.30), (0.56, 0.26), (0.27, 0.00), (0.0, 0.40), (-0.27, 0.00), (-0.56, 0.26)]
    return np.array(p) * size + at


SHIRTS = 4                  # designs across and down the sheet
SHIRT = 0.34                # metres that each one covers


def _shirt(k, size):
    s = Sheet(SHIRT, SHIRT, size, size)
    lines = lambda *rows, **o: [logo(s, lettering(t, h, (0.0, y), slant=0.10, width=w), h, **o) for t, h, w, y in rows]      # noqa: E731
    if k == 0:
        s.ring(0.128, 0.150, PINK)
        s.shape([star(0.135, 0.056, at=(0, -0.008))], INK, grow=0.012)
        facets(s, 0.130, 0.054, (0, -0.008), (1.0, 0.92, 0.35), (0.80, 0.36, 0.02))
    elif k == 1:
        wordmark(s, 0.300)
    elif k == 2:
        s.ring(0.0, 0.135, (0.10, 0.18, 0.62))
        s.ring(0.135, 0.150, PAPER)
        s.shape([bolt(0.270, 0.165, turn=-0.12)], INK, grow=0.010)
        s.shape([bolt(0.270, 0.165, turn=-0.12)], YELLOW)
    elif k == 3:
        lines(("SUPLEX", 0.090, 0.250, 0.052), ("SPECTACULAR!", 0.070, 0.300, -0.052), face=fire, rim=(0.55, 0.10, 0.85), side=(0.42, 0.05, 0.62))
    elif k == 4:
        s.shape([crown(0.250, (0, 0.005))], INK, grow=0.010)
        s.shape([crown(0.250, (0, 0.005))], (1.0, 0.72, 0.08))
        for x in (-0.075, 0.0, 0.075):
            s.shape([star(0.020, 0.009, at=(x, -0.040))], PINK)
    elif k == 5:
        lines(("#1", 0.190, 0.260, 0.0), rim=PAPER, side=(0.80, 0.03, 0.05))
    elif k == 6:
        s.shape([heart(0.270)], PAPER, grow=0.010)
        s.shape([heart(0.270)], (0.92, 0.05, 0.30))
        for letter in lettering("SLAM", 0.070, (0, 0.010), width=0.185):
            s.shape(letter, PAPER)
    elif k == 7:
        s.shape([star(0.168, 0.105, 13)], INK, grow=0.004)
        s.shape([star(0.158, 0.098, 13)], YELLOW)
        s.shape([star(0.128, 0.078, 13, turn=0.24)], (0.98, 0.30, 0.04))
        for letter in lettering("SLAM!", 0.092, (0.0, 0.0), slant=0.12, width=0.215):
            s.shape(letter, INK, grow=0.010)
            s.shape(letter, PAPER)
    elif k == 8:
        r, level = np.hypot(s.x, s.y), (s.y + 0.14) / 0.28
        cut = np.where(s.y < 0.03, np.clip((np.abs((s.y * 32) % 1.0 - 0.5) - 0.5 * np.clip((0.03 - s.y) / 0.20, 0, 0.62)) / (32 * s.px) + 0.5, 0, 1), 1.0)
        s.paint(np.s_[:, :], s.cover(r - 0.140) * cut, np.stack([0.98 + 0 * level, 0.12 + 0.66 * level, 0.55 - 0.42 * level], -1))
    elif k == 9:
        lines(("BODY", 0.105, 0.230, 0.060), ("SLAM", 0.105, 0.230, -0.060), rim=CYAN, side=(0.05, 0.20, 0.60))
    elif k == 10:
        rng = np.random.default_rng(10)
        for i in range(9):
            at = np.array([(i % 3 - 1) * 0.105, (i // 3 - 1) * 0.105]) + rng.normal(0, 0.010, 2)
            colour = (PINK, CYAN, YELLOW, (0.35, 0.95, 0.25))[i % 4]
            if i % 3 == 0:
                s.shape([star(0.046, 0.023, 3, at, rng.uniform(0, 6))], colour, hollow=0.012)
            elif i % 3 == 1:
                x = np.linspace(-0.050, 0.050, 9)
                up = np.where(np.arange(9) % 2, 0.016, -0.016)
                s.shape([np.concatenate([np.stack([x, up + 0.007], 1), np.stack([x, up - 0.007], 1)[::-1]]) + at], colour)
            else:
                s.shape([star(0.036, 0.036 * 0.924, 8, at)], colour, hollow=0.013)
    elif k == 11:
        s.ring(0.105, 0.150, (0.75, 0.02, 0.05))
        s.ring(0.0, 0.105, PAPER)
        for letter in lettering("Q!", 0.135, (0.008, 0.0), slant=0.08):
            s.shape(letter, INK)
    elif k == 12:
        lines(("BIG", 0.100, 0.170, 0.062), ("BOOT!", 0.110, 0.260, -0.060), face=fire, rim=INK, side=(0.55, 0.02, 0.02))
    elif k == 13:
        for i, colour in enumerate((PINK, YELLOW, CYAN)):
            y = 0.050 - 0.050 * i
            s.shape([np.array([(-0.165, y - 0.075), (0.165, y + 0.055), (0.165, y + 0.085), (-0.165, y - 0.045)])], colour)
        s.shape([star(0.090, 0.038, at=(0.045, 0.010))], INK, grow=0.010)
        facets(s, 0.088, 0.036, (0.045, 0.010), (1.0, 1.0, 1.0), (0.55, 0.58, 0.75))
    elif k == 14:
        lines(("1-2-3!", 0.120, 0.290, 0.020), rim=(0.35, 0.95, 0.25), side=(0.02, 0.35, 0.10))
        s.shape([np.array([(-0.140, -0.090), (0.140, -0.075), (0.140, -0.062), (-0.140, -0.072)])], (0.35, 0.95, 0.25))
    else:
        s.shape([star(0.150, 0.090, 8)], (0.05, 0.62, 0.72))
        s.shape([star(0.120, 0.072, 8, turn=0.39)], PAPER)
        for letter in lettering("KO!", 0.110, (0.0, 0.0), slant=0.10, width=0.165):
            s.shape(letter, (0.80, 0.03, 0.05))
    return s


def shirt_prints(cell=256):
    """The designs on the fans' shirts."""
    atlas = np.zeros((cell * SHIRTS, cell * SHIRTS, 4))
    for k in range(SHIRTS ** 2):
        s = _shirt(k, cell)
        y, x = k // SHIRTS * cell, k % SHIRTS * cell
        atlas[y:y + cell, x:x + cell] = np.dstack([np.clip(raster.bleed(s.rgb, s.ink > 0.02), 0, 1), s.ink])
    raster.write_png(FOLDER / "crowd_prints.png", atlas)


# Hand-lettered placards: lines of text, those in the second colour marked with *, and what is drawn beside them.
PLACARDS = (
    ("SLAM HIM!",), ("MORE", "*SUPLEXES!"), ("*HI MOM!",), ("#1 FAN",), ("*DING", "DING!"), ("1-2-3!",), ("PIN", "*HIM!"), ("BIGGER", "*EGOS!"),
    ("SHAKE", "*THE RING!"), ("*TAG", "ME IN!"), ("I", "SUPLEXES", "heart"), ("BOO!",), ("*WOW!",), ("LOUDER!",), ("MY FIRST", "*MATCH!"),
    ("ROW 5", "*ROCKS!"), ("BODY SLAM", "*ME!"), ("I SKIPPED", "*WORK!"), ("*SIGN", "HERE"), ("OOF!",), ("*QUAKE!",), ("BIG", "*BOOT!"),
    ("star",), ("crown",), ("bolts",), ("*GET UP!",), ("TURN", "*AROUND!"), ("SUPLEX", "*O'CLOCK"),
)
PLACARD_SHEET = (4, 7)


def placards(wide=256, tall=146):
    """Red marks the lettering, green what is done in the second colour."""
    columns, rows = PLACARD_SHEET
    atlas = np.zeros((1024, 1024, 3))
    rng = np.random.default_rng(1990)
    ink, second = (1.0, 0.0, 0.0), (0.0, 1.0, 0.0)
    for k, text in enumerate(PLACARDS):
        s = Sheet(0.77, 0.77 * tall / wide, wide, tall, (0.0, 0.0, 0.0))
        words = [t for t in text if t not in ("heart", "star", "crown", "bolts")]
        for i, line in enumerate(words):
            size = (0.250, 0.165)[len(words) - 1]
            y = 0.0 if len(words) == 1 else (0.098, -0.095)[i]
            clean = line.strip("*")
            wide_ = min(0.66, spread(clean)[1] * size / 100 * 1.05)
            if k == 10 and i == 0:
                letters = lettering(clean, size, (-0.13, y))
            else:
                letters = lettering(clean, size, (0, y), width=wide_)
            for letter in letters:
                middle = np.concatenate(letter).mean(0)
                a, lift, grow = rng.normal(0, 0.050), rng.normal(0, 0.006), rng.uniform(0.92, 1.08)
                spin = np.array([[math.cos(a), math.sin(a)], [-math.sin(a), math.cos(a)]]) * grow
                s.shape([(p - middle) @ spin + middle + (0, lift) for p in letter], second if line.startswith("*") else ink)
        if "heart" in text:
            s.shape([heart(0.150, (0.06, 0.100))], second)
        if "star" in text:
            s.shape([star(0.190, 0.080, at=(0, -0.012))], ink)
            for sx in (-1, 1):
                s.shape([star(0.085, 0.036, at=(sx * 0.265, -0.02))], second)
        if "crown" in text:
            s.shape([crown(0.360, (0, -0.02))], ink)
            for x in (-0.11, 0.0, 0.11):
                s.shape([star(0.026, 0.011, at=(x, -0.085))], second)
        if "bolts" in text:
            for sx in (-1, 1):
                s.shape([bolt(0.340, 0.220, (sx * 0.16, 0), 0.0, sx)], ink if sx < 0 else second)
        if k % 3 == 0 and len(words) == 1:          # underlined with a marker
            x = np.linspace(-0.30, 0.30, 9)
            y = -0.170 + 0.006 * np.sin(x * 14 + k)
            s.shape([np.concatenate([np.stack([x, y + 0.007], 1), np.stack([x, y - 0.007], 1)[::-1]])], second if not words[0].startswith("*") else ink)
        y, x = k // columns * tall, k % columns * wide
        atlas[y:y + tall, x:x + wide] = np.clip(s.rgb, 0, 1)
    raster.write_png(FOLDER / "crowd_signs.png", atlas)


MESSAGES = ("SLAMQUAKE!", "SUPLEX SPECTACULAR!", "MAKE SOME NOISE!", "BIG MUSCLES. BIGGER EGOS.", "SHAKE THE RING!")
BOARD = (4096, 64)          # one repeat of the message


def boards():
    """What runs round the LED boards: the messages, with stars and bolts between them, and it joins up at the ends."""
    columns, rows = BOARD
    s = Sheet(columns / rows, 1.0, columns, rows, (0.0, 0.0, 0.0))
    widths = [spread(m)[1] * 0.0070 for m in MESSAGES]
    gap = (columns / rows - sum(widths)) / len(MESSAGES)
    x = -columns / rows / 2 + gap / 2
    for k, (message, wide) in enumerate(zip(MESSAGES, widths)):
        for letter in lettering(message, 0.66, (x + wide / 2, 0.0), slant=0.10, width=wide):
            s.shape(letter, (1.0, 1.0, 1.0))
        x += wide + gap
        for dx in (-1.35, 0.0, 1.35):
            at = (x - gap / 2 + dx, 0.0)
            if at[0] > columns / rows / 2:
                at = (at[0] - columns / rows, 0.0)
            s.shape([star(0.38, 0.16, at=at) if (k + (dx != 0)) % 2 else bolt(0.86, 0.62, at)], (1.0, 1.0, 1.0))
    raster.write_png(FOLDER / "boards.png", s.rgb)


# ------------------------------------------------------------------ behind the windows above the stands

SUITES = (4, 2)             # rooms across and down
SUITE = (1.76, 1.05)        # metres that each window shows


def _guest(s, x, tall, wide, seed):
    """Someone at the glass, dark against the light of the room."""
    rng = np.random.default_rng(seed)
    round_ = np.linspace(0, 2 * math.pi, 24, endpoint=False)
    turn = rng.uniform(-0.02, 0.02)
    dark = np.array((0.050, 0.026, 0.040)) * rng.uniform(0.7, 1.5) + rng.uniform(0, 0.03, 3)
    shoulders = [(-0.20, 0.0), (-0.175, 0.055), (-0.075, 0.085), (-0.045, 0.14), (0.045, 0.14), (0.075, 0.085), (0.175, 0.055), (0.20, 0.0),
                 (0.185, -0.9), (-0.185, -0.9)]
    s.shape([np.array(shoulders) * (wide, 1.0) + (x, tall - 0.29)], dark, grow=0.012)
    head = np.stack([np.cos(round_) * 0.074, np.sin(round_) * 0.096], -1) + (x + turn, tall - 0.10)
    s.shape([head], dark)
    hair = rng.random()
    if hair < 0.4:                      # long hair
        s.shape([np.stack([np.cos(round_) * 0.098, np.sin(round_) * 0.135], -1) + (x + turn, tall - 0.125)], dark)
    elif hair < 0.6:                    # a cap
        s.shape([np.array([(-0.08, 0.0), (0.12, 0.0), (0.12, 0.022), (0.07, 0.07), (-0.05, 0.075)]) * (rng.choice([-1, 1]), 1) + (x + turn, tall - 0.075)], dark)
    if rng.random() < 0.45:             # an arm up, cheering or with a drink
        e = rng.choice([-1, 1])
        s.shape([np.array([(0.16, -0.06), (0.24, 0.02), (0.22, 0.27), (0.165, 0.27), (0.17, 0.06), (0.10, 0.03)][::e]) * (e * wide, 1.0) + (x, tall - 0.25)], dark, grow=0.008)


def _suite(k, columns, rows):
    rng = np.random.default_rng(70 + k)
    wide, tall = SUITE
    if k in (2, 5):                     # nobody bought this one: dark glass with the hall's glow on it
        s = Sheet(wide, tall, columns, rows, (0.010, 0.009, 0.022))
        s.rgb += (np.array((0.035, 0.020, 0.075)) * np.exp(-np.abs(s.x + 0.5 * s.y - 0.1) * 3.0)[..., None])
        return s
    wall = np.array([(0.80, 0.40, 0.15), (0.66, 0.36, 0.20), (0.74, 0.33, 0.17), (0.50, 0.38, 0.42)][k % 4])
    s = Sheet(wide, tall, columns, rows, wall * 0.42)
    # light runs down the back wall from lamps in the ceiling
    for x in np.linspace(-0.66, 0.66, 4) + rng.uniform(-0.05, 0.05):
        down = np.clip((0.40 - s.y) / 0.9, 0, 1)
        s.rgb += (wall * 1.15)[None, None] * (np.exp(-((s.x - x) / (0.07 + 0.20 * down)) ** 2) * np.exp(-down * 2.0) * (s.y < 0.40))[..., None]
    s.paint(np.s_[:, :], s.cover(0.40 - s.y), wall * 0.16)
    round_ = np.linspace(0, 2 * math.pi, 16, endpoint=False)
    for x in np.linspace(-0.66, 0.66, 4):
        s.shape([np.stack([np.cos(round_) * 0.05, np.sin(round_) * 0.016], -1) + (x, 0.425)], (1.0, 0.86, 0.62))
    side = rng.choice([-1, 1])
    if k % 2:                           # the match on a set of their own
        at = np.array((side * 0.52, 0.16))
        s.shape([np.array([(-0.21, -0.13), (0.21, -0.13), (0.21, 0.13), (-0.21, 0.13)]) + at], (0.02, 0.02, 0.03), grow=0.014)
        s.shape([np.array([(-0.21, -0.13), (0.21, -0.13), (0.21, 0.13), (-0.21, 0.13)]) + at], (0.22, 0.50, 0.85))
        s.shape([np.array([(-0.21, -0.13), (0.21, -0.13), (0.12, -0.02), (-0.12, -0.02)]) + at], (0.75, 0.80, 0.92))
    else:                               # a bar with bottles
        s.shape([np.array([(-0.30, -0.012), (0.30, -0.012), (0.30, 0.012), (-0.30, 0.012)]) + (side * 0.46, 0.05)], (0.10, 0.04, 0.02))
        for x in np.linspace(-0.26, 0.26, 9):
            glass = [(0.10, 0.32, 0.10), (0.55, 0.22, 0.03), (0.70, 0.62, 0.45), (0.45, 0.04, 0.05)][rng.integers(4)]
            h = rng.uniform(0.09, 0.14)
            s.shape([np.array([(-0.018, 0), (0.018, 0), (0.018, h * 0.65), (0.007, h * 0.8), (0.007, h), (-0.007, h), (-0.007, h * 0.8), (-0.018, h * 0.65)]) + (side * 0.46 + x, 0.062)], glass)
    n = rng.integers(3, 6)
    for i in rng.permutation(n):
        _guest(s, (i - (n - 1) / 2) * 1.5 / n + rng.uniform(-0.07, 0.07), rng.uniform(-0.02, 0.24), rng.uniform(0.9, 1.2), 900 + 10 * k + int(i))
    s.paint(np.s_[:, :], s.cover(s.y + 0.44), (0.05, 0.022, 0.018))      # the counter they lean on
    s.paint(np.s_[:, :], s.cover(np.abs(s.y + 0.435) - 0.006), (0.62, 0.34, 0.16))
    return s


def suites(columns=256, rows=152):
    """What goes on behind the windows above the stands: guests, a bar, and rooms that are not let."""
    across, down = SUITES
    sheet = np.zeros((down * rows, across * columns, 3))
    for k in range(across * down):
        i, j = k % across, k // across
        sheet[j * rows:(j + 1) * rows, i * columns:(i + 1) * columns] = np.clip(_suite(k, columns, rows).rgb, 0, 1)
    raster.write_png(FOLDER / "suites.png", sheet)


def suite(k):
    """Where window `k` is on that sheet, as `art` of a panel."""
    across, down = SUITES
    i, j = k % across, k // across % down
    return ((i + 0.01) / across, 1 - (j + 0.99) / down, (i + 0.99) / across, 1 - (j + 0.01) / down)


JOBS = (ring_print, apron_print, signs, table_print, shirt_prints, placards, boards, suites)
