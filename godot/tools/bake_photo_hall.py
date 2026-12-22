#!/usr/bin/env python3
"""Bakes the photo surfaces inside the depot 6 wagon hall (#698), laid on by shaders/hall_*_photo.gdshader.

  python godot/tools/bake_photo_hall.py <photo folder> [<preview folder>] [<name>]     (needs Pillow + numpy)

<photo folder>: a copy of the private repo kolektyw-moodboard (ZNTK/) plus cc0/<name>/<name>.jpg. NEVER put raw photos into this repo.
Our own photos (cropped away from graffiti, writing and people):
  plaster  zntk-08  dirty distemper of a workshop wall
  paint    zntk-11  green oil paint (lamperia) of a control room
  masks    zntk-04  the peeled wall of the real wagon hall = the shapes of fallen paint and plaster; zntk-03 = its wet, oily floor
CC0 colour maps, 1K, https://polyhaven.com/a/<name> (our only floor photo is a steep view, too coarse for close up):
  garage_floor, concrete_floor_worn_02 (concrete), hangar_concrete_floor (soaked with oil), concrete_wall_006, concrete_wall_007 (cast walls)
hall_<surface>_<state>.png, 512 x 512 px = 8 x 8 m at 64 px/m: the SAME surface in several states of wear. The shader picks one state per
hard pixel, so every pixel stays a palette colour. Everything big (stains, soot, peeling) is the shader's job: here it would repeat.
hall_masks.png = numbers, not colours: R peeling, G puddles and oil, B fine pits; each spread evenly over 0..1.
"""
import os, sys
import numpy as np
from PIL import Image
import bake_photo_tex as B
import bake_photo_station as P
from bake_photo_tex import load, resize, blur, lum, flatten, quad, mix, grade, sharpen
from bake_photo_wall import seamless, evenly

N, SEED = 512, 6980
GREYS = ("ASPHALT CINDER CONCRETE CONCRETE_DARK FELT_BLACK FELT_GREY FENCE_GREY MORTAR_DARK MORTAR_GREY MUD NEAR_BLACK PANEL_DARK "
    "ROBINIA_BARK SILICATE SILICATE_DARK SOOT TAR WOOD_DARK OIL_GREEN_DARK RUST WOOD FLOORBOARDS").split()
PALE = GREYS + "WHITEWASH_DARK PLASTER ETERNIT ETERNIT_DARK CONCRETE_LIGHT".split()
GREENS = ("LAMPERIA_PALE TILE_GREEN_GREY PAINT_GREEN_FADED ETERNIT ETERNIT_LIGHT ETERNIT_DARK OIL_GREEN_LIGHT GUARD_GREEN "
    "CINDER FELT_GREY FLOOR_DARK ASPHALT CONCRETE_DARK SOOT").split()


def calm(a, r=36, contrast=1.0, limit=0.10):
    """Detail only, closed on all four sides: no lump bigger than half a metre may stay, it would come back every 8 m."""
    a = np.dstack([seamless(a[..., i], N, (0, 1)) for i in range(3)])
    d = np.dstack([a[..., i] - blur(np.pad(a[..., i], r * 2, mode="wrap"), r)[r * 2:-r * 2, r * 2:-r * 2] for i in range(3)])
    g = lum(d)[..., None]
    k = 0.030 / max(g.std(), 1e-4) * contrast                             # the same strength of detail for every photo
    return np.clip(g * k, -limit, limit) + (d - g) * min(k, 2.0) * 0.7


def tn(rng, n):
    """Soft noise, n lumps each way, closed on all sides."""
    g = np.pad(rng.random((n, n)), 3, mode="wrap")
    c = N // n
    return resize(g, (n + 6) * c, (n + 6) * c, Image.BICUBIC)[3 * c:-3 * c, 3 * c:-3 * c]


def floor(root, pal, rng):
    one = calm(load(root, "cc0/garage_floor/garage_floor.jpg"), contrast=0.9)
    two = calm(load(root, "cc0/concrete_floor_worn_02/concrete_floor_worn_02.jpg"), contrast=1.0)
    oil = calm(load(root, "cc0/hangar_concrete_floor/hangar_concrete_floor.jpg"), contrast=0.8)
    d = one * 0.6 + np.roll(two, 173, 1) * 0.75
    fine = tn(rng, 128) - 0.5
    pits = (tn(rng, 128) > 0.93)[..., None]                               # aggregate that has come out of the skin
    d = np.where(pits, d - 0.05, d)
    t = lambda n, k: pal[n] * k
    return {
        "dry": t("CONCRETE", 0.76) + d * 1.15,
        "base": t("CONCRETE_DARK", 0.98) + d,
        "grime": t("CINDER", 1.0) * 0.55 + t("MUD", 1.0) * 0.45 + d * 0.8 + fine[..., None] * 0.02,
        "oil": t("SOOT", 0.7) + t("MUD", 0.32) + d * 0.35 + oil * 0.5,
        "soak": t("TAR", 0.75) + oil * 0.55,
    }, GREYS


def cast(root, pal, rng):
    a = calm(flatten(load(root, "cc0/concrete_wall_006/concrete_wall_006.jpg"), 120, 0.2), contrast=1.0)
    b = calm(flatten(load(root, "cc0/concrete_wall_007/concrete_wall_007.jpg"), 120, 0.2), contrast=1.0)
    d = a * 0.6 + np.roll(b, 211, 0) * 0.7
    # shuttering boards, 12 cm, lying: a thin raised seam, every board a touch different
    y = np.arange(N)
    seam = (y % 8 == 0)[:, None] * (tn(rng, 32) > 0.42)
    board = np.repeat(rng.random(N // 8), 8)[:, None] - 0.5
    d = d + (board * 0.035 - seam * 0.05)[..., None]
    holes = (tn(rng, 128) > 0.94)[..., None]
    d = np.where(holes, d - 0.07, d)
    t = lambda n, k: pal[n] * k
    return {
        "pale": t("WHITEWASH_DARK", 0.55) + t("CONCRETE", 0.32) + d,
        "base": t("CONCRETE_DARK", 1.12) + d,
        "grime": t("CINDER", 0.6) + t("MUD", 0.45) + d * 0.85,
        "soot": t("SOOT", 0.85) + t("MUD", 0.2) + d * 0.6,
        "wet": t("TAR", 0.75) + t("OIL_GREEN_DARK", 0.10) + d * 0.4,
    }, PALE


def plaster(root, pal, rng):
    p = load(root, "ZNTK/zntk-08-czerwony-piasek-pokoj.jpg")
    a = calm(p[20:350, 950:1480], 14, 0.9)                           # the bare wall right of the pillar
    b = calm(p[60:350, 300:680][:, ::-1], 14, 0.9)
    d = a * 0.8 + np.roll(b, 190, 0) * 0.6
    t = lambda n, k: pal[n] * k
    tan = pal["WHITEWASH_DARK"] * 0.5 + pal["WOOD"] * 0.25 + pal["CONCRETE"] * 0.25    # zntk-04: distemper gone brown with smoke
    return {
        "pale": t("PLASTER", 0.36) + t("CONCRETE", 0.40) + d,
        "base": tan * 0.86 + d * 1.1,
        "grime": tan * 0.45 + t("CINDER", 0.42) + d,
        "soot": t("SOOT", 0.8) + t("MUD", 0.28) + d * 0.7,
        "damp": t("MUD", 0.75) + t("CINDER", 0.18) + t("OIL_GREEN_DARK", 0.12) + d * 0.9,
    }, PALE


def paint(root, pal, rng):
    room = load(root, "ZNTK/zntk-11-pokoj-zielone-sciany.jpg")
    a = flatten(quad(room, (170, 480), (330, 470), (350, 760), (170, 760), 256, 256), 30, 0.0)
    d = calm(a, 14, 0.45, 0.05)
    p = calm(load(root, "ZNTK/zntk-08-czerwony-piasek-pokoj.jpg")[20:350, 950:1480], 14, 0.7)   # uneven plaster under the paint
    d = d * 0.7 + lum(p)[..., None] * 0.8
    chips = (tn(rng, 128) > 0.95)[..., None]
    t = lambda n, k: pal[n] * k
    c = pal["LAMPERIA_PALE"]
    return {
        "clean": np.where(chips, c * 0.55, c * 0.80 + d),
        "worn": np.where(chips, c * 0.45, c * 0.52 + t("CONCRETE_DARK", 0.18) + d),
        "dirty": c * 0.24 + t("MUD", 0.55) + d * 0.8,
    }, GREENS


def masks(root):
    wall = lum(load(root, "ZNTK/zntk-04-wozki-wagonowe.jpg")[10:360, 20:590])
    wall[190:300, 55:125] = blur(wall, 25)[190:300, 55:125]               # a hook in the wall, not a shape of the wear
    peel = seamless(blur(wall, 1) - 0.75 * blur(wall, 60), N, (0, 1))
    # the wet floor of the hall straightened: a trapezium of 2.6 x 4 m
    f = lum(quad(load(root, "ZNTK/zntk-03-hala-wagony.jpg"), (690, 1060), (1230, 1060), (1330, 1490), (520, 1490), 520, 640))
    wet = 1 - f
    wet = seamless(blur(wet, 2) - 0.8 * blur(wet, 90), N, (0, 1))
    g = lum(load(root, "cc0/concrete_floor_worn_02/concrete_floor_worn_02.jpg"))
    pits = seamless(g - blur(g, 5), N, (0, 1))
    return np.dstack([evenly(peel), evenly(wet), evenly(pits + np.random.default_rng(SEED).normal(size=(N, N)) * pits.std() * 0.4)])


def main():
    root, prev = sys.argv[1], sys.argv[2] if len(sys.argv) > 2 else ""
    only = sys.argv[3] if len(sys.argv) > 3 else ""
    pal = B.read_palette()
    allowed = {tuple((v * 255 + 0.5).astype(int)) for v in pal.values()}
    for name, make in (("floor", floor), ("cast", cast), ("plaster", plaster), ("paint", paint)):
        if only not in ("", name):
            continue
        states, colours = make(root, pal, np.random.default_rng(SEED))
        shown = []
        for s, a in states.items():
            px, _ = P.cut(a, pal, [c for c in colours if c in pal])
            path = os.path.join(B.OUT, "hall_%s_%s.png" % (name, s))
            Image.fromarray(px).save(path)
            got = {tuple(c) for c in np.asarray(Image.open(path)).reshape(-1, 3).tolist()}
            print("hall_%s_%-6s colours %2d  outside the palette %d  brightness %.0f" % (name, s, len(got), len(got - allowed), lum(px.astype(float)).mean()))
            assert len(got) <= B.MAX_COLOURS and got <= allowed
            shown.append(px[:320, :256])
        if prev:
            Image.fromarray(np.hstack(shown)).save(os.path.join(prev, "hall_%s.png" % name))
    if only in ("", "masks"):
        m = (masks(root) * 255 + 0.5).astype(np.uint8)
        Image.fromarray(m).save(os.path.join(B.OUT, "hall_masks.png"))
        if prev:
            Image.fromarray(np.hstack([m[..., i] for i in range(3)])).save(os.path.join(prev, "hall_masks.png"))


if __name__ == "__main__":
    main()
