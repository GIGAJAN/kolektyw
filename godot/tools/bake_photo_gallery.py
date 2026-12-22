#!/usr/bin/env python3
"""Bakes the pictures of the depot 6 foreman's gallery and glass booth (#608, #648), laid on by shaders/gallery_photo.gdshader.

  python godot/tools/bake_photo_gallery.py <photo folder> [<preview folder>] [<name>]     (needs Pillow + numpy)

<photo folder>: a copy of the private repo kolektyw-moodboard (ZNTK/). NEVER put raw photos into this public repo, only the small results.
Only our own photos, cropped away from writing and people:
  grating  zntk-14  the steel grate on the littered floor, straightened and taken apart into single openings (one bar x one rod)
  cabinet  zntk-12  the bare plate of the machine; zntk-05 the grey end wall of a wagon (no lettering in the crop)
  wood     zntk-12  the brown cupboard door behind the machine; zntk-11 the side of the brown desk
  paper    zntk-14  the trodden blank sheets on the floor (blurred lumps and folds only, nothing readable)
The green paint, bare steel, rust and oil are not baked again: hall_paint_*.png, rolling_steel / _black / _rust.png are used as they are.
gallery_<name>.png, 512 x 512 px = four pictures of 256 px (4 m at 64 px/m), closed on all sides: the SAME surface as
first | second / third | fourth state of wear. At most 24 palette colours each. Everything big is laid out by the shader.
"""
import os, sys
import numpy as np
from PIL import Image
import bake_photo_tex as B
import bake_photo_rolling as R
from bake_photo_tex import load, resize, lum, quad, blur

SEED, N = 6080, 256
BAR, ROD = 4, 16                                                          # px: one bar and the gap beside it, one rod and the gap below it


def openings(root):
    """The grate as a list of rows of single openings, ROD x BAR px each, brightness 0..1."""
    p = lum(load(root, "ZNTK/zntk-14-smieci-kratka.jpg"))[..., None].repeat(3, 2)
    a = quad(p, (1010, 1068), (1448, 1098), (1448, 1496), (962, 1496), 1320, 1200)
    nb, nr, big = 22, 4, 40
    a = lum(quad(a, (59, 162), (1272, 201), (1270, 1077), (55, 928), nb * big, nr * big * 4))
    a = a / blur(a, 150) * a.mean()                                       # the flash
    bars, rods = [], []
    for i in range(nb + 1):                                               # where each bar really is: the brightest spot near its place
        x = np.arange(max(0, i * big - 12), min(a.shape[1], i * big + 13))
        bars.append(x[np.argmax(np.convolve(np.pad(a[:, x].mean(0), 5, "edge"), np.ones(11), "valid"))])
    for i in range(nr + 1):
        y = np.arange(max(0, i * big * 4 - 14), min(a.shape[0], i * big * 4 + 15))
        rods.append(y[np.argmax(np.convolve(np.pad(a[y].mean(1), 4, "edge"), np.ones(9), "valid"))])
    out = []
    for r in range(nr):
        row = []
        for b in range(nb):
            x0, x1 = bars[b] - 8, bars[b + 1] - 8
            y0, y1 = rods[r] - 8, rods[r + 1] - 8
            if x0 < 0 or y0 < 0:
                continue
            row.append(resize(a[y0:y1, x0:x1], BAR, ROD))
        if row:
            out.append(row)
    return out


def grating(root, rng, pal):
    lib = openings(root)
    g = np.zeros((N, N))
    for r in range(N // ROD):                                             # runs of openings as they lie in the photo
        b = 0
        while b < N // BAR:
            row = lib[rng.integers(len(lib))]
            k, n = int(rng.integers(len(row))), int(rng.integers(3, 9))
            for cell in row[k:k + n]:
                if b < N // BAR:
                    g[r * ROD:(r + 1) * ROD, b * BAR:(b + 1) * BAR] = cell
                    b += 1
    lo, hi = np.percentile(g, 8), np.percentile(g, 92)
    g = np.clip((g - lo) / (hi - lo), -0.15, 1.1)
    steel = g > 0.42                                                      # bar or rod, else the hole
    rust = np.asarray(Image.open(os.path.join(B.OUT, "rolling_rust.png")).convert("RGB"), float) / 255
    t = lambda **k: sum(pal[n] * w for n, w in k.items())
    shade = lambda c, k: np.array(c) * (1 + (g - 0.8) * k)[..., None]
    hole = lambda c: np.array(c) * (0.85 + g * 0.9)[..., None]
    soft = (blur(np.pad(rng.random((N, N)), 24, "wrap"), 3)[24:-24, 24:-24] - 0.5)[..., None]
    pick = lambda a, b: np.where(steel[..., None], a, b)
    a = [pick(shade(t(CONCRETE_DARK=0.95, LEAD_GREY=0.35), 0.7) + soft * 0.10, hole(t(TAR=0.42))),                        # rubbed by boots
         pick(shade(t(FELT_GREY=1.00, MORTAR_DARK=0.45), 0.6) + soft * 0.10, hole(t(TAR=0.38))),                          # plain
         pick(shade(t(SOOT=0.90, MUD=0.80), 0.5) + soft * 0.08, hole(t(TAR=0.36, MUD=0.08))),                             # oil and trodden dirt
         pick(rust[:N, N:] * (1.00 + g * 0.22)[..., None], hole(t(TAR=0.36, BRICK_SOOT=0.06)))]                           # rusty
    return a, R.GREYS + R.BROWNS + ["NEAR_BLACK", "COAL"]


def cabinet(root, rng, pal):
    plate = load(root, "ZNTK/zntk-12-maszyna-pulpit.jpg")
    wagon = load(root, "ZNTK/zntk-05-wagon-tyl.jpg")
    d = R.sew(rng, N, [(R.detail(plate[862:930, 1030:1150], 10), 3), (R.detail(plate[965:1040, 960:1080], 10), 2),
                       (R.detail(resize(wagon[590:890, 875:1050], 105, 180), 14), 4)], 900, 24, 80, False)
    d = np.clip(d, -2.0, 1.6)
    rust = np.asarray(Image.open(os.path.join(B.OUT, "rolling_rust.png")).convert("RGB"), float) / 255
    t = lambda **k: sum(pal[n] * w for n, w in k.items())
    grey = t(FENCE_GREY=0.34, PAINT_GREEN_FADED=0.32)
    chip = np.asarray(Image.open(os.path.join(B.OUT, "hall_masks.png")), float)[:N, :N, 0] / 255    # peeled wall of zntk-04
    chip = np.minimum(chip, np.roll(chip[::-1], 90, 1)) + 0.04 * rng.normal(size=(N, N))
    bare = chip > 0.55
    one = R.paint(d, grey, 0.013, 0.3)
    four = np.where(bare[..., None], rust[:N, N:] * 0.9, one * 0.88)
    edge = np.roll(bare, 1, 0) & ~bare
    four[edge] *= 0.7
    return [one, R.paint(d, grey * 1.14, 0.015, 0.3), R.paint(d, grey * 0.42 + t(MUD=0.40), 0.015, 0.2), four], \
        "FENCE_GREY PAINT_GREEN_FADED CONCRETE_DARK SILICATE_DARK ETERNIT_DARK FELT_GREY CINDER ASPHALT SOOT MUD FLOOR_DARK OIL_GREEN_DARK STEEL_DARK RUST BRICK_SOOT BRICK_DARK".split()


def wood(root, rng, pal):
    door = load(root, "ZNTK/zntk-12-maszyna-pulpit.jpg")[50:350, 1475:1750]
    desk = load(root, "ZNTK/zntk-11-pokoj-zielone-sciany.jpg")[1010:1200, 1725:1765]
    along = lambda a: np.apply_along_axis(lambda v: np.convolve(np.pad(v, 6, "wrap"), np.ones(13) / 13, "valid"), 0, a)
    veneer = R.sew(rng, N, [(R.detail(door, 9), 3), (R.detail(desk, 9), 1)], 800, 30, 90, False)
    grain = along(veneer)                                                 # the veneer runs upright, as in the photo
    d = np.clip(veneer * 0.4 + grain / lum(grain).std() * 0.8, -2.2, 1.6)
    old = np.asarray(Image.open(os.path.join(B.OUT, "rolling_boards.png")).convert("RGB"), float) / 255
    bare = np.rot90(R.detail(old[N:, N:], 10))                                      # flaked old boards
    t = lambda **k: sum(pal[n] * w for n, w in k.items())
    brown = t(WOOD=0.55, WOOD_DARK=0.50)
    return [R.paint(d, brown, 0.021, 0.15), R.paint(d * 0.8 + bare * 0.5, t(WOOD=0.75, GUARD_MOUSTACHE=0.25), 0.026, 0.15),
            R.paint(d * 0.7, t(ROBINIA_BARK=0.45, SOOT=0.45), 0.018, 0.15), R.paint(d * 0.6 + bare * 0.7, t(CINDER=0.55, WOOD=0.40), 0.026, 0.15)], \
        "WOOD WOOD_DARK ROBINIA_BARK LOCUST_POD FLOORBOARDS GUARD_MOUSTACHE GUARD_BROW SOOT MUD TAR CINDER MORTAR_DARK FELT_GREY".split()


def paper(root, rng, pal):
    p = load(root, "ZNTK/zntk-14-smieci-kratka.jpg")
    one = quad(p, (1115, 322), (1296, 280), (1306, 380), (1140, 425), 128, 72)
    two = quad(p, (1330, 40), (1590, 30), (1580, 100), (1310, 118), 128, 64)
    three = quad(p, (1075, 815), (1350, 975), (1325, 1000), (1030, 850), 128, 40)
    soft = lambda a: blur(a, 1)                                           # print, if any, is gone at this size
    d = R.sew(rng, N, [(R.detail(soft(one), 22), 3), (R.detail(soft(two), 22), 3), (R.detail(soft(three), 18), 1)], 500, 36, 72)
    d = np.clip(d, -2.4, 1.1)
    t = lambda **k: sum(pal[n] * w for n, w in k.items())
    return [R.paint(d, t(PAPER=0.40, MORTAR_GREY=0.28), 0.026, 0.3), R.paint(d, t(WALLPAPER=0.50, MORTAR_GREY=0.30), 0.028, 0.3),
            R.paint(d, t(PAPER=0.30, MUD=0.50), 0.028, 0.3), R.paint(d, t(MORTAR_GREY=0.45, WALLPAPER_DARK=0.40), 0.026, 0.3)], \
        "WALLPAPER WALLPAPER_DARK MORTAR_GREY WOOL WOOL_DARK STRAW SILICATE_DARK CONCRETE_DARK CINDER GUARD_BROW MUD SOOT DIRT PLASTER WHITEWASH_DARK GUARD_FUR GUARD_MOUSTACHE".split()


def main():
    root, prev = sys.argv[1], sys.argv[2] if len(sys.argv) > 2 else ""
    only = sys.argv[3] if len(sys.argv) > 3 else ""
    pal = B.read_palette()
    allowed = {tuple((v * 255 + 0.5).astype(int)) for v in pal.values()}
    shown = []
    for i, make in enumerate((grating, cabinet, wood, paper)):
        if only not in ("", make.__name__):
            continue
        a, colours = make(root, np.random.default_rng(SEED + i), pal)
        shown.append(R.save("gallery_" + make.__name__, np.clip(np.vstack([np.hstack(a[:2]), np.hstack(a[2:])]), 0, 1), pal, [c for c in colours if c in pal], allowed))
    if prev:
        Image.fromarray(np.hstack(shown)).save(os.path.join(prev, "gallery.png"))


if __name__ == "__main__":
    main()
