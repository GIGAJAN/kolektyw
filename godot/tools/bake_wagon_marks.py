#!/usr/bin/env python3
"""Paints the small pictures of the depot 6 passenger coach and open wagon (depot6_coach.gd, depot6_gondola.gd). No photos needed.

  python godot/tools/bake_wagon_marks.py          (needs Pillow + numpy; writes textures/photo/, then run Godot with --import)

coach_windows.png, 256 x 128 px = 4 x 2 windows of 64 px (one window is 1.05 x 0.95 m): what stands behind the glass, in this order:
  curtains tied back | curtains closed | blind half down | one curtain fallen / bare with a berth | cracked | papered over | frosted (toilet)
coach_marks_<variant>.png, open_marks_<variant>.png, 512 x 124 px = 12 x 2.9 m of a side, stored bottom up (Depot6WagonPen.letters):
  invented numbers and a word in chalk. Palette colours only, hard edges, no emblem, no railway name.
"""
import os, re
import numpy as np
from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "textures", "photo")
PAL = {m[0]: tuple(int(m[1][i:i + 2], 16) for i in (0, 2, 4)) for m in
       re.findall(r'const (\w+) := Color\("#([0-9a-fA-F]{6})"\)', open(os.path.join(HERE, "..", "scripts", "palette.gd"), encoding="utf-8").read())}
N = 64


def noise(rng, h, w, cells):
    """Blotches: every value 0..1 about equally common."""
    a = np.zeros((h, w))
    for k, share in ((cells, 0.6), (cells * 3, 0.4)):
        small = Image.fromarray(rng.random((k, k)).astype(np.float32))
        a += share * np.asarray(small.resize((w, h), Image.BICUBIC))
    r = np.empty(a.size)
    r[np.argsort(a.reshape(-1), kind="stable")] = np.linspace(0, 1, a.size)
    return r.reshape(h, w)


# ---- windows
def put(a, mask, name):
    a[mask] = PAL[name]


def pane(rng):
    """Dark compartment behind old dirty glass."""
    a = np.zeros((N, N, 3), np.uint8)
    put(a, np.ones((N, N), bool), "CAB_GLASS")
    y, x = np.mgrid[0:N, 0:N]
    put(a, (y > 44) & (x > 8) & (x < 56), "COAL")                       # the berths and the table below
    put(a, (y > 40) & (y < 43) & (x > 20) & (x < 46), "WOOD_DARK")
    return a, y, x


def dirt(a, rng, amount=1.0):
    y, x = np.mgrid[0:N, 0:N]
    edge = np.minimum(np.minimum(x, N - 1 - x), (N - 1 - y) * 0.7)
    n = noise(rng, N, N, 5) + (rng.random((N, N)) - 0.5) * 0.25
    put(a, n * 9 > edge + 7.5 / amount, "GLASS_DIRTY")
    put(a, n * 7 > edge + 5.6 / amount, "SOOT")
    run = noise(rng, 1, N, 9)[0]
    for c in range(N):                                                   # rain has washed dust down in lanes
        if run[c] > 1.0 - 0.13 * amount:
            top = int(rng.integers(0, 20))
            put(a, (x == c) & (y > top) & (y < top + rng.integers(14, 40)) & (rng.random((N, N)) < 0.7), "GLASS_DIRTY")
    put(a, y < 2, "COAL")


def cloth(a, mask, rng, light, mid, dark, lean=0.0, step=7):
    """A hanging curtain: folds that run down it, a dirty hem."""
    y, x = np.mgrid[0:N, 0:N]
    fold = (x + y * lean + np.round(1.2 * np.sin(y / 9.0))) % step
    put(a, mask, mid)
    put(a, mask & (fold < step * 0.25), light)
    put(a, mask & (fold > step * 0.75), dark)
    n = noise(rng, N, N, 4)
    put(a, mask & (n > 0.86), dark)


def windows():
    sheet = Image.new("RGB", (N * 4, N * 2))
    white = ("WHITEWASH_DARK", "SILICATE_DARK", "CONCRETE_DARK")
    straw = ("STRAW", "DIRT", "LOCUST_POD")
    for k in range(8):
        rng = np.random.default_rng(5200 + k)
        a, y, x = pane(rng)
        if k == 0:
            wide = np.where(y < 40, 21 - np.maximum(y - 14, 0) * 0.45, 9.5 + (y - 40) * 0.30)
            cloth(a, (x < wide) & (y > 3), rng, *white)
            cloth(a, (N - 1 - x < wide - 2) & (y > 3) & (y < 61), rng, *white)
            put(a, (y >= 38) & (y <= 40) & ((x < 10) | (x > 54)), "DIRT")
        elif k == 1:
            slit = 33 + np.round(np.sin(y / 11.0) * 1.6 + (y > 40) * (y - 40) * 0.12)
            cloth(a, (np.abs(x - slit) > 1.5) & (y > 3) & (y < 60), rng, *straw)
        elif k == 2:
            put(a, y < 37, "DIRT")
            put(a, (y < 37) & (noise(rng, N, N, 4) > 0.62), "WOOD")
            put(a, (y < 37) & ((x == 21) | (x == 43)), "WOOD_DARK")
            put(a, (y >= 37) & (y < 40), "WOOD_DARK")
            put(a, (y >= 40) & (y < 46) & (x == 32), "DIRT")
        elif k == 3:
            cloth(a, (x < 24 + (y > 30) * (y - 30) * 0.2) & (y > 3) & (y < 58), rng, *white)
            rod = 5 + (x - 24) * 0.62
            cloth(a, (x > 27) & (y > rod) & (y < rod + 11 + 5 * np.sin(x / 4.0)), rng, *white, lean=0.5)
            put(a, (x > 20) & (np.abs(y - rod) < 0.8), "CONCRETE_DARK")
        elif k == 4:
            put(a, (y > 23) & (y < 27) & (x > 5) & (x < 30), "WOOD_DARK")
            put(a, (y > 19) & (y < 24) & (x > 6) & (x < 27), "CONCRETE_DARK")   # a rolled mattress on the upper berth
            put(a, (y > 20) & (y < 23) & (x > 12) & (x < 15), "SOOT")
        elif k == 5:
            img = Image.fromarray(a)
            d = ImageDraw.Draw(img)
            c = (39, 27)
            for i in range(11):
                t = 2 * np.pi * i / 11 + rng.uniform(-0.2, 0.2)
                r = rng.uniform(10, 34)
                m = (c[0] + np.cos(t) * r * 0.5 + rng.uniform(-2, 2), c[1] + np.sin(t) * r * 0.5 + rng.uniform(-2, 2))
                d.line([c, m, (c[0] + np.cos(t) * r, c[1] + np.sin(t) * r)], fill=PAL["TILE_GREEN_GREY" if i % 3 else "CONCRETE_LIGHT"])
            d.polygon([(36, 24), (41, 22), (44, 27), (40, 32), (36, 30)], fill=PAL["COAL"])
            a = np.array(img)
        elif k == 6:
            for j, (x0, y0, x1, y1, tone) in enumerate([(2, 18, 30, 63, "DIRT"), (26, 24, 62, 63, "CINDER"), (18, 14, 45, 34, "WALLPAPER_DARK")]):
                m = (x >= x0) & (x < x1) & (y >= y0 + ((x * 7 + j) % 5 == 0)) & (y < y1)
                put(a, m, tone)
                put(a, m & ((y - y0) % 4 == 2) & ((x - x0) > 2) & ((x1 - x) > 3) & ((x - x0) % 13 != 0) & (rng.random((N, N)) < 0.75), "WOOD_DARK" if tone != "CINDER" else "SOOT")
                put(a, m & (noise(rng, N, N, 5) > 0.72), "LOCUST_POD")
                put(a, m & ((x == x1 - 1) | (y == y0)), "WOOD_DARK")
        else:
            put(a, np.ones((N, N), bool), "SILICATE_DARK")
            n = noise(rng, N, N, 6)
            put(a, n > 0.62, "TILE_GREEN_GREY")
            put(a, (n < 0.25) | (y > 54 + 6 * noise(rng, N, N, 3)), "CONCRETE_DARK")
            put(a, (y < 20) & (n < 0.55), "CONCRETE_DARK")
        dirt(a, rng, 0.8 if k in (1, 2, 6) else 1.15)
        sheet.paste(Image.fromarray(a), (k % 4 * N, k // 4 * N))
    return sheet


# ---- lettering
W, H, PPM = 512, 124, 512 / 12.0
GLYPH = {"0": "01110 10001 10001 10001 10001 10001 10001 01110", "1": "00100 01100 00100 00100 00100 00100 00100 01110", "2": "01110 10001 00001 00010 00100 01000 10000 11111",
         "3": "01110 10001 00001 00110 00001 00001 10001 01110", "4": "00010 00110 01010 10010 11111 00010 00010 00010", "5": "11111 10000 11110 00001 00001 00001 10001 01110",
         "6": "00110 01000 10000 11110 10001 10001 10001 01110", "7": "11111 00001 00001 00010 00100 00100 00100 00100", "8": "01110 10001 10001 01110 10001 10001 10001 01110",
         "9": "01110 10001 10001 10001 01111 00001 00010 01100", "т": "00000 00000 11111 00100 00100 00100 00100 00100", ",": "00000 00000 00000 00000 00000 00000 00100 01000",
         "м": "00000 00000 10001 11011 10101 10001 10001 10001", " ": "00000 " * 8}


def text(a, s, x_m, y_m, scale, name):
    """x_m from the middle of the side to the first letter, y_m = foot above the rail head."""
    x0 = int(round((x_m + 6.0) * PPM))
    y0 = H - int(round((y_m - 1.3) * PPM)) - 8 * scale
    for i, ch in enumerate(s):
        for r, row in enumerate(GLYPH[ch].split()):
            for c, bit in enumerate(row):
                if bit == "1":
                    a[y0 + r * scale:y0 + (r + 1) * scale, x0 + (i * 6 + c) * scale:x0 + (i * 6 + c + 1) * scale] = PAL[name] + (255,)


def chalk(a, strokes, x_m, y_m, size, name):
    img = Image.fromarray(a)
    d = ImageDraw.Draw(img)
    for s in strokes:
        d.line([((x_m + 6.0 + p[0] * size) * PPM, H - (y_m - 1.3 + p[1] * size) * PPM) for p in s], fill=PAL[name] + (255,), width=1)
    return np.array(img)


LOM = [[(0, 0), (0.25, 1), (0.5, 0.95), (0.55, 0.05)], [(0.8, 0.1), (0.75, 0.8), (1.1, 0.95), (1.3, 0.5), (1.1, 0.05), (0.8, 0.1)],
       [(1.5, 0), (1.6, 1), (1.85, 0.4), (2.1, 1.05), (2.2, 0)]]   # "ЛОМ": scrap
CROSS = [[(0, 0), (0.6, 1)], [(0.05, 0.95), (0.6, 0.05)]]


def worn(a, seed, keep):
    rng = np.random.default_rng(seed)
    n = noise(rng, H, W, 14) * 0.7 + rng.random((H, W)) * 0.3
    a[n > keep] = 0
    return Image.fromarray(a).transpose(Image.FLIP_TOP_BOTTOM)


def main():
    windows().save(os.path.join(OUT, "coach_windows.png"))
    for v, number in enumerate(["022 10456", "037 21893", "041 15270"], 1):
        a = np.zeros((H, W, 4), np.uint8)
        text(a, number, [-0.7, -4.0, 1.0][v - 1], 3.19, 1, "SAFETY_YELLOW_FADED")
        worn(a, 60 + v, 0.80).save(os.path.join(OUT, "coach_marks_%d.png" % v))
    for v, (n1, n2) in enumerate([("6374", "1829"), ("6420", "5517")], 1):
        a = np.zeros((H, W, 4), np.uint8)
        text(a, n1, -4.62, 2.18, 2, "WHITEWASH_DARK")
        text(a, n2, -3.02, 2.18, 2, "WHITEWASH_DARK")
        text(a, "69,5т", -4.55, 1.56, 1, "WHITEWASH_DARK")
        text(a, "73м", -2.95, 1.56, 1, "WHITEWASH_DARK")
        text(a, n2, 3.6, 1.50, 1, "WHITEWASH_DARK")
        a = chalk(a, LOM if v == 1 else CROSS, 2.0 if v == 1 else 0.45, 1.75, 0.42, "WHITEWASH_LIGHT")
        worn(a, 70 + v, 0.82).save(os.path.join(OUT, "open_marks_%d.png" % v))


if __name__ == "__main__":
    main()
