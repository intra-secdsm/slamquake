"""Drawing meshes and strokes into texture arrays with numpy, and reading and writing PNG files.

Pictures are (height, width, channels) float arrays. Texture coordinates follow Blender: v = 0 is the
bottom row, so the first row of a picture is v = 1.
"""
import struct
import zlib
from pathlib import Path

import numpy as np


def fill(size, uv, tris, values, chunk=400000):
    """Triangles drawn at their texture coordinates, `values` (N, C) blended between corners.
    Returns the picture and a mask of the texels that were reached."""
    x, y = uv[:, 0] * size, (1 - uv[:, 1]) * size
    out = np.zeros((size, size, values.shape[1]))
    done = np.zeros((size, size), bool)
    for start in range(0, len(tris), chunk):
        a, b, c = tris[start:start + chunk].T
        area = (x[b] - x[a]) * (y[c] - y[a]) - (x[c] - x[a]) * (y[b] - y[a])
        keep = np.abs(area) > 1e-12
        a, b, c, area = a[keep], b[keep], c[keep], area[keep]
        x0 = np.floor(np.minimum(np.minimum(x[a], x[b]), x[c]) - 0.5).astype(int)
        y0 = np.floor(np.minimum(np.minimum(y[a], y[b]), y[c]) - 0.5).astype(int)
        w = np.ceil(np.maximum(np.maximum(x[a], x[b]), x[c]) + 0.5).astype(int) - x0
        h = np.ceil(np.maximum(np.maximum(y[a], y[b]), y[c]) + 0.5).astype(int) - y0
        count = w * h
        tri = np.repeat(np.arange(len(a)), count)
        step = np.arange(count.sum()) - np.repeat(np.cumsum(count) - count, count)
        px, py = x0[tri] + step % w[tri], y0[tri] + step // w[tri]
        a, b, c, area = a[tri], b[tri], c[tri], area[tri]
        cx, cy = px + 0.5, py + 0.5
        wb = ((cx - x[a]) * (y[c] - y[a]) - (x[c] - x[a]) * (cy - y[a])) / area
        wc = ((x[b] - x[a]) * (cy - y[a]) - (cx - x[a]) * (y[b] - y[a])) / area
        wa = 1 - wb - wc
        inside = (wa > -1e-7) & (wb > -1e-7) & (wc > -1e-7) & (px >= 0) & (px < size) & (py >= 0) & (py < size)
        px, py, a, b, c, wa, wb, wc = (v[inside] for v in (px, py, a, b, c, wa, wb, wc))
        out[py, px] = wa[:, None] * values[a] + wb[:, None] * values[b] + wc[:, None] * values[c]
        done[py, px] = True
    return out, done


def bleed(picture, done):
    """The empty texels filled with the average of what is near them, so that filtering and smaller mip
    levels don't pick up the background."""
    picture = picture if picture.ndim == 3 else picture[..., None]
    levels = [(picture * done[..., None], done.astype(np.float64)[..., None])]
    while levels[-1][0].shape[0] > 1:
        c, w = levels[-1]
        n = c.shape[0] // 2
        c, w = (v.reshape(n, 2, n, 2, -1).sum((1, 3)) for v in (c, w))
        levels.append((c / np.maximum(w, 1), np.minimum(w, 1)))
    fill = levels[-1][0]
    for c, w in reversed(levels[:-1]):
        fill = np.where(w > 0, c, fill.repeat(2, 0).repeat(2, 1))
    return fill


def strokes(size, lines, widths, softness=0.7):
    """Tapered strokes drawn over each other: `lines` (S, K, 2) in texture coordinates, `widths` (S, K)
    in texels. Returns coverage 0..1."""
    out = np.zeros((size, size))
    p = lines * size
    p[..., 1] = size - p[..., 1]
    a, b = p[:, :-1].reshape(-1, 2), p[:, 1:].reshape(-1, 2)
    wa, wb = widths[:, :-1].ravel(), widths[:, 1:].ravel()
    pad = np.maximum(wa, wb) + softness + 1
    x0, y0 = np.floor(np.minimum(a, b) - pad[:, None]).astype(int).T
    x1, y1 = np.ceil(np.maximum(a, b) + pad[:, None]).astype(int).T
    w, h = x1 - x0, y1 - y0
    count = w * h
    i = np.repeat(np.arange(len(a)), count)
    step = np.arange(count.sum()) - np.repeat(np.cumsum(count) - count, count)
    px, py = x0[i] + step % w[i], y0[i] + step // w[i]
    d = (b - a)[i]
    q = np.stack([px + 0.5, py + 0.5], 1) - a[i]
    t = np.clip((q * d).sum(1) / np.maximum((d * d).sum(1), 1e-12), 0, 1)
    dist = np.linalg.norm(q - d * t[:, None], axis=1)
    half = (wa[i] + (wb - wa)[i] * t) / 2
    cover = np.clip((half - dist) / softness + 0.5, 0, 1) * np.minimum(1, 2 * half + 0.15)
    ok = (px >= 0) & (px < size) & (py >= 0) & (py < size)
    np.maximum.at(out, (py[ok], px[ok]), cover[ok])
    return out


def noise(shape, cells, seed, octaves=4, gain=0.5):
    """Smooth random texture in 0..1 that repeats at its edges, `cells` (down, across) in the first octave."""
    rng = np.random.default_rng(seed)
    cells = (cells, cells) if np.isscalar(cells) else cells
    out, amount, total = np.zeros(shape), 1.0, 0.0
    for o in range(octaves):
        cy, cx = cells[0] << o, cells[1] << o
        if cy > shape[0] or cx > shape[1]:
            break
        grid = rng.random((cy, cx))
        y, x = np.arange(shape[0]) * cy / shape[0], np.arange(shape[1]) * cx / shape[1]
        iy, ix = y.astype(int), x.astype(int)
        fy, fx = y - iy, x - ix
        fy, fx = (fy ** 3 * (fy * (fy * 6 - 15) + 10))[:, None], (fx ** 3 * (fx * (fx * 6 - 15) + 10))[None]
        g = lambda dy, dx: grid[np.ix_((iy + dy) % cy, (ix + dx) % cx)]                 # noqa: E731
        out += amount * ((g(0, 0) * (1 - fx) + g(0, 1) * fx) * (1 - fy) + (g(1, 0) * (1 - fx) + g(1, 1) * fx) * fy)
        total += amount
        amount *= gain
    return out / total


def slopes(height, across):
    """The normal map (x right, y up, both 0..1 around 0.5) of a repeating height field; `across` is the
    picture's width in the height's units."""
    step = across / height.shape[1]
    dx = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) / (2 * step)
    dy = (np.roll(height, 1, 0) - np.roll(height, -1, 0)) / (2 * step)
    n = 1 / np.sqrt(1 + dx ** 2 + dy ** 2)
    return np.stack([-dx * n, -dy * n], -1) * 0.5 + 0.5


# ------------------------------------------------------------------ files

def _chunk(kind, data):
    return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data))


def write_png(path, picture):
    """Save a 0..1 picture with 1 to 4 channels. An existing file is only replaced if it looks different:
    a level or two of rounding between machines is no reason to store it again."""
    path = Path(path)
    data = np.rint(np.clip(picture, 0, 1) * 255).astype(np.uint8)
    data = data[..., None] if data.ndim == 2 else data
    if path.exists():
        old = read_png(path)
        if old is not None and old.shape == data.shape and np.abs(old.astype(int) - data).max() <= 2:
            print(f"unchanged {path.name}")
            return
    h, w, c = data.shape
    rows = data.reshape(h, -1)
    # each row stored as the difference from the one above, which packs far better
    up = np.concatenate([rows[:1], rows[1:] - rows[:-1]])
    raw = np.concatenate([np.full((h, 1), 2, np.uint8), up], 1).tobytes()
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(b"\x89PNG\r\n\x1a\n" + _chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, {1: 0, 2: 4, 3: 2, 4: 6}[c], 0, 0, 0))
                     + _chunk(b"IDAT", zlib.compress(raw, 7)) + _chunk(b"IEND", b""))
    print(f"exported {path.name}")


def write_exr(path, picture):
    """An uncompressed OpenEXR file of half floats from (height, width, 4) values, first row at the top."""
    height, width, _ = picture.shape
    text = lambda s: s.encode() + b"\0"                                                  # noqa: E731
    attribute = lambda name, kind, data: text(name) + text(kind) + struct.pack("<i", len(data)) + data       # noqa: E731
    channels = b"".join(text(c) + struct.pack("<iB3xii", 1, 0, 1, 1) for c in "ABGR") + b"\0"
    box = struct.pack("<4i", 0, 0, width - 1, height - 1)
    head = struct.pack("<ii", 20000630, 2) + attribute("channels", "chlist", channels) + attribute("compression", "compression", b"\0")
    head += attribute("dataWindow", "box2i", box) + attribute("displayWindow", "box2i", box) + attribute("lineOrder", "lineOrder", b"\0")
    head += attribute("pixelAspectRatio", "float", struct.pack("<f", 1)) + attribute("screenWindowCenter", "v2f", struct.pack("<2f", 0, 0))
    head += attribute("screenWindowWidth", "float", struct.pack("<f", 1)) + b"\0"
    lines = picture[..., ::-1].astype("<f2").transpose(0, 2, 1).tobytes()
    size = width * 8
    first = len(head) + 8 * height
    table = b"".join(struct.pack("<Q", first + y * (size + 8)) for y in range(height))
    body = b"".join(struct.pack("<ii", y, size) + lines[y * size:(y + 1) * size] for y in range(height))
    data = head + table + body
    old = path.read_bytes() if path.exists() else b""
    if len(old) == len(data) and old[:first] == data[:first]:
        a, b = (np.frombuffer(v[first:], np.uint8).reshape(height, -1)[:, 8:].copy().view("<f2") for v in (old, data))
        if np.abs(a - b).max() < 0.002:             # rounding between machines
            return
    path.write_bytes(data)
    print(f"exported {path.name}")


def read_png(path):
    """A picture written by write_png, or None if it is anything else (a Git LFS pointer, say)."""
    data = Path(path).read_bytes()
    if data[:8] != b"\x89PNG\r\n\x1a\n":
        return None
    w, h, depth, kind = struct.unpack(">IIBB", data[16:26])
    c = {0: 1, 4: 2, 2: 3, 6: 4}.get(kind)
    if depth != 8 or c is None:
        return None
    pos, packed = 33, b""
    while pos < len(data):
        n, name = struct.unpack(">I4s", data[pos:pos + 8])
        if name == b"IDAT":
            packed += data[pos + 8:pos + 8 + n]
        pos += 12 + n
    raw = np.frombuffer(zlib.decompress(packed), np.uint8).reshape(h, 1 + w * c)
    if (raw[:, 0] != 2).any():
        return None
    return np.cumsum(raw[:, 1:], 0, dtype=np.uint8).reshape(h, w, c)
