#!/usr/bin/env python3
"""Paints the small pictures of the depot 6 tank wagon and flat wagon (depot6_tank_wagon.gd, depot6_flat_wagon.gd). No photos needed.

  python godot/tools/bake_tank_marks.py          (needs Pillow + numpy; writes textures/photo/, then run Godot with --import)

rolling_planks.png, 512 x 512 px: bare, rained-on planks made from rolling_boards.png the same way.
rolling_white.png, 512 x 512 px: a dull, faded grey-white oil paint in the same four states as the other rolling_*.png (base | pale / dirty |
  peeling), made from rolling_steel.png, so the dents, chips and flakes are the same photo.
tank_marks_<n>.png, 512 x 424 px at 48 px/m = the barrel unrolled, the -x side in the lower half, the +x side in the upper one, both stored
  bottom up, each from under the belly to the crown (4.4 m): oil out of the dome, rust under straps and seams, invented words and numbers.
flat_marks.png, 256 x 32 px at 48 px/m: numbers on the sole bar of the flat wagon.
Palette colours only, hard edges, no emblem, no railway name.
"""
import os
import numpy as np
from PIL import Image
import bake_wagon_marks as M

PAL, OUT, noise = M.PAL, M.OUT, M.noise
PPM = 48.0
W, HALF = 512, 212
GLYPH = dict(M.GLYPH)
GLYPH.update({
    "Н": "10001 10001 10001 11111 10001 10001 10001 10001", "Е": "11111 10000 10000 11110 10000 10000 10000 11111", "Ф": "00100 01110 10101 10101 10101 01110 00100 00100",
    "Т": "11111 00100 00100 00100 00100 00100 00100 00100", "Ь": "10000 10000 10000 11110 10001 10001 10001 11110", "Б": "11111 10000 10000 11110 10001 10001 10001 11110",
    "З": "01110 10001 00001 00110 00001 00001 10001 01110", "И": "10001 10001 10011 10101 11001 10001 10001 10001", "О": "01110 10001 10001 10001 10001 10001 10001 01110",
    "Г": "11111 10000 10000 10000 10000 10000 10000 10000", "П": "11111 10001 10001 10001 10001 10001 10001 10001", "А": "00100 01010 10001 10001 11111 10001 10001 10001",
    "С": "01110 10001 10000 10000 10000 10000 10001 01110", "М": "10001 11011 10101 10101 10001 10001 10001 10001", "У": "10001 10001 10001 01111 00001 00001 10001 01110",
    "Л": "00111 01001 01001 01001 01001 01001 10001 10001", "Р": "11110 10001 10001 11110 10000 10000 10000 10000"})


def write(a, s, x_m, y_m, scale, name, bridge=True):
    """x_m = the first letter from the middle of the picture, y_m = foot above its lower edge. bridge = stencil: a gap in every tall letter."""
    x0 = int(round(a.shape[1] / 2 + x_m * PPM))
    y0 = a.shape[0] - int(round(y_m * PPM)) - 8 * scale
    for i, ch in enumerate(s):
        for r, row in enumerate(GLYPH[ch].split()):
            for c, bit in enumerate(row):
                if bit == "1":
                    a[y0 + r * scale:y0 + (r + 1) * scale, x0 + (i * 6 + c) * scale:x0 + (i * 6 + c + 1) * scale] = PAL[name] + (255,)
        if bridge and scale > 2:
            a[y0 + 4 * scale - 1:y0 + 4 * scale + 1, x0 + i * 6 * scale:x0 + (i * 6 + 5) * scale] = 0


def runs(a, rng, x0, x1, top, reach, thick, names, density=1.0):
    """Drips that start at `top` (px from the upper edge) between the columns x0..x1; `reach` = the longest (px), longer in the middle."""
    n = x1 - x0
    grain = noise(rng, a.shape[0], a.shape[1], 40)
    for _ in range(int(n * density)):
        t = rng.random()
        x = x0 + t * n
        mid = 1.0 - abs(t * 2 - 1) ** 2
        end = top + reach * (0.18 + 0.82 * mid) * (0.25 + 0.75 * rng.random())
        w = thick * (0.6 + 0.8 * rng.random())
        for y in range(int(top), int(min(end, a.shape[0]))):
            f = (y - top) / max(end - top, 1)
            if rng.random() < 0.10:
                x += rng.choice([-1, 1]) * 0.5
            half = max(w * (1 - f * 0.75), 1.0) / 2
            for c in range(int(round(x - half)), int(round(x + half)) + 1):
                if 0 <= c < a.shape[1] and grain[y, c] < 1.10 - 0.55 * f:
                    a[y, c] = PAL[names[0] if grain[y, c] < 0.62 else names[1 + (c + y) % (len(names) - 1)]] + (255,)


def side(rng, o, s):
    a = np.zeros((HALF, W, 4), np.uint8)
    col = lambda z: int(round(W / 2 + z * PPM))
    # words first: the oil and the rust have run over them since
    for word, z, y, scale, name in o["words"][s]:
        write(a, word, z, y, scale, name)
    worn = noise(rng, HALF, W, 16) * 0.7 + rng.random((HALF, W)) * 0.3
    a[worn > o["keep"]] = 0
    # rust runs down from the straps and the seams, and stands in a thin line on them
    for z in (-4.35, -2.9, -1.45, 1.45, 2.9, 4.35):
        strap = abs(abs(z) - 2.9) > 0.1
        for e in ((-0.055, 0.055) if strap else (0.0,)):
            c = col(z + e)
            runs(a, rng, c - 3, c + 3, rng.integers(20, 60), 150 if strap else 70, 1.5, o["rust"], 0.9 if strap else 0.3)
    # from the bolts of the dome's platform
    for z in (-1.0, 1.0):
        runs(a, rng, col(z) - 6, col(z) + 6, 30, 90, 1.5, o["rust"], 0.4)
    # oil: a sheet of it round the dome, drips that narrow downwards, one old spill beside it
    c = col(o["oil_at"][s])
    runs(a, rng, c - 46, c + 46, 0, 85, 7.0, o["oil"], 0.55)
    runs(a, rng, c - 44, c + 44, 0, 190, 3.0, o["oil"], 0.30)
    runs(a, rng, c - 15, c + 13, 0, 215, 6.0, o["oil"], 0.60)
    runs(a, rng, c + 46, c + 56, 0, 170, 3.0, o["oil"], 0.4)
    return a


def white():
    """The steel paint with other colours: the brown of the flakes stays, everything grey turns into old whitewash tones."""
    src = np.asarray(Image.open(os.path.join(OUT, "rolling_steel.png")).convert("RGB")).astype(float)
    out = src.astype(np.uint8).copy()
    states = [("SILICATE_DARK", "FENCE_GREY", "SILICATE", "WHITEWASH_DARK"), ("SILICATE", "WHITEWASH_DARK", "WHITEWASH_DARK", "SILICATE_LIGHT"),
              ("CONCRETE_DARK", "ETERNIT_DARK", "SILICATE_DARK", "FENCE_GREY"), ("SILICATE_DARK", "SILICATE", "SILICATE", "WHITEWASH_DARK")]
    rng = np.random.default_rng(907)
    for k, tones in enumerate(states):
        ys, xs = slice(k // 2 * 256, k // 2 * 256 + 256), slice(k % 2 * 256, k % 2 * 256 + 256)
        p = src[ys, xs]
        l = p @ (0.3, 0.59, 0.11)
        blot = np.tile(noise(rng, 128, 128, 5), (2, 2))
        v = (l - l.mean()) / l.std() * 0.55 + (blot - 0.5) * 0.9
        # hard pixels: an ordered pattern breaks the steps between the tones
        y, x = np.mgrid[:256, :256]
        v += (((x + 2 * y) % 4) / 4.0 - 0.375) * 0.22
        want = np.searchsorted([-0.62, 0.0, 0.62], v)
        q = np.array([PAL[t] for t in tones], np.uint8)[want]
        rust = (p[..., 0] - p[..., 2] > 34) if k == 3 else np.zeros((256, 256), bool)
        edge = rust ^ np.roll(rust, 1, 0) if k == 3 else rust
        q[rust] = p[rust]
        q[edge & ~rust] = PAL["SOOT"]
        out[ys, xs] = q
    Image.fromarray(out).save(os.path.join(OUT, "rolling_white.png"), optimize=True)


def planks():
    """Boards nobody has painted since they were nailed down: the grain and the splits of rolling_boards.png in wet, dried and muddy greys."""
    src = np.asarray(Image.open(os.path.join(OUT, "rolling_boards.png")).convert("RGB")).astype(float)
    out = np.zeros(src.shape, np.uint8)
    states = [("WOOD_DARK", "MORTAR_DARK", "GUARD_MOUSTACHE", "GUARD_MOUSTACHE"), ("GUARD_MOUSTACHE", "CONCRETE_DARK", "SILICATE_DARK", "SILICATE_DARK"),
              ("SOOT", "WOOD_DARK", "WOOD_DARK", "MORTAR_DARK"), ("MORTAR_DARK", "GUARD_MOUSTACHE", "SILICATE_DARK", "WOOD")]
    rng = np.random.default_rng(911)
    for k, tones in enumerate(states):
        ys, xs = slice(k // 2 * 256, k // 2 * 256 + 256), slice(k % 2 * 256, k % 2 * 256 + 256)
        l = src[ys, xs] @ (0.3, 0.59, 0.11)
        v = (l - l.mean()) / l.std() * 0.75 + (np.tile(noise(rng, 128, 128, 4), (2, 2)) - 0.5) * 0.6
        y, x = np.mgrid[:256, :256]
        v += (((x + 2 * y) % 4) / 4.0 - 0.375) * 0.2
        q = np.array([PAL[t] for t in tones], np.uint8)[np.searchsorted([-0.6, 0.05, 0.75], v)]
        q[v < -1.7] = PAL["SOOT"]          # splits
        out[ys, xs] = q
    Image.fromarray(out).save(os.path.join(OUT, "rolling_planks.png"), optimize=True)


OILY = ["COAL", "FELT_BLACK", "MUD"]
TANKS = {
    1: {"seed": 411, "keep": 0.86, "oil": OILY, "rust": ["RUST", "BRICK_SOOT", "BRICK_DARK"], "oil_at": [0.0, -0.12],
        "words": [[("НЕФТЬ", -4.16, 1.90, 4, "WHITEWASH_DARK"), ("748 1829", 1.72, 2.36, 2, "WHITEWASH_DARK"), ("60т", 1.76, 1.92, 1, "WHITEWASH_DARK"), ("22,8т", 2.55, 1.92, 1, "WHITEWASH_DARK")],
                  [("НЕФТЬ", 1.72, 1.90, 4, "WHITEWASH_DARK"), ("748 1829", -4.12, 2.36, 2, "WHITEWASH_DARK"), ("60т", -4.08, 1.92, 1, "WHITEWASH_DARK")]]},
    2: {"seed": 422, "keep": 0.88, "oil": ["SOOT", "MUD", "FELT_BLACK"], "rust": ["RUST", "RUST_BRIGHT", "BRICK_SOOT"], "oil_at": [0.05, 0.0],
        "words": [[("БЕНЗИН", -4.22, 2.12, 3, "TAR"), ("ОГНЕОПАСНО", -4.20, 1.66, 2, "BRICK_DARK"), ("726 5043", 1.72, 2.36, 2, "TAR"), ("60т", 1.76, 1.92, 1, "TAR")],
                  [("БЕНЗИН", 1.76, 2.12, 3, "TAR"), ("ОГНЕОПАСНО", 1.74, 1.66, 2, "BRICK_DARK"), ("726 5043", -4.12, 2.36, 2, "TAR")]]},
    3: {"seed": 433, "keep": 0.60, "oil": OILY, "rust": ["RUST", "BRICK_SOOT", "BRICK_DARK"], "oil_at": [0.0, 0.1],
        "words": [[("МАЗУТ", -4.16, 1.90, 4, "SILICATE_DARK"), ("731 660", 1.72, 2.36, 2, "SILICATE_DARK")], [("МАЗУТ", 1.72, 1.90, 4, "SILICATE_DARK")]]},
}


def main():
    white()
    planks()
    for n, o in TANKS.items():
        rng = np.random.default_rng(o["seed"])
        both = np.concatenate([np.flipud(side(rng, o, 0)), np.flipud(side(rng, o, 1))])
        both[:, 0] = both[:, -1] = 0       # the edge is what lies outside the picture
        both[0] = both[-1] = 0
        Image.fromarray(both).save(os.path.join(OUT, "tank_marks_%d.png" % n), optimize=True)
    a = np.zeros((32, 256, 4), np.uint8)
    write(a, "940 3716", -1.69, 0.22, 2, "WHITEWASH_DARK")
    write(a, "60т", 0.98, 0.33, 1, "WHITEWASH_DARK")
    write(a, "21,0т", 1.55, 0.33, 1, "WHITEWASH_DARK")
    rng = np.random.default_rng(97)
    a[noise(rng, 32, 256, 12) * 0.6 + rng.random((32, 256)) * 0.4 > 0.88] = 0
    Image.fromarray(np.flipud(a).copy()).save(os.path.join(OUT, "flat_marks.png"), optimize=True)


if __name__ == "__main__":
    main()
