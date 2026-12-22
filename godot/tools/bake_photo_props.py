#!/usr/bin/env python3
"""Bakes the pictures of the props in the depot 6 halls (#499, #648), laid on by shaders/prop_photo.gdshader.

  python godot/tools/bake_photo_props.py <photo folder> [<preview folder>] [<name>]     (needs Pillow + numpy)

<photo folder>: a copy of the private repo kolektyw-moodboard (ZNTK/). NEVER put raw photos into this public repo, only the small results.
Only our own photos, cropped away from writing, graffiti and people:
  tank   zntk-04  the bare skin of the rusty red tank between the bars of its cage (drums)
  brown  zntk-14  the brown slotted steel of the shelf frames (shelves, benches, trolleys)
  junk   zntk-14  the trodden litter on the floor | zntk-14 the sheet with square holes | zntk-16 the dusty grey rail | zntk-16 dirty green glass
Everything else the props wear exists already: rolling_*.png (bake_photo_rolling.py), gallery_cabinet / gallery_wood.png (bake_photo_gallery.py).
props_<name>.png, 512 x 512 px = four pictures of 256 px (4 m at 64 px/m), closed on all sides. tank and brown: the SAME surface as
base | pale / dirty | rusting through. At most 24 palette colours each. Where it is dirty, rusty or rubbed is laid out by the shader.
props_marks.png = our own invented stencils (OLEJ, SMAR...), 64 x 16 px a word: white where there is paint, nothing else.
"""
import os, sys
import numpy as np
from PIL import Image
import bake_photo_tex as B
import bake_photo_rolling as R
from bake_photo_tex import load, resize, lum, quad

SEED, N = 4990, 256
MARKS = ["OLEJ", "SMAR", "NIE", "PALIĆ", "PIASEK", "SPAWANIE", "5T", "6 BAR"]   # the order the shader counts them in
GLYPHS = {   # 5 px high, one string per row
    "O": "### #.# #.# #.# ###", "L": "#.. #.. #.. #.. ###", "E": "### #.. ##. #.. ###", "J": "..# ..# ..# #.# ###", "S": "### #.. ### ..# ###",
    "M": "#...# ##.## #.#.# #...# #...#", "A": "### #.# ### #.# #.#", "R": "##. #.# ##. #.# #.#", "N": "#..# ##.# #.## #..# #..#", "I": "### .#. .#. .#. ###",
    "P": "### #.# ### #.. #..", "Ć": "..# ### #.. #.. ###", "K": "#.# #.# ##. #.# #.#", "W": "#...# #...# #.#.# ##.## #...#", "5": "### #.. ##. ..# ##.",
    "T": "### .#. .#. .#. .#.", "6": "### #.. ### #.# ###", "B": "##. #.# ##. #.# ##.", " ": "... ... ... ... ..."}


def rust_of():
    return np.asarray(Image.open(os.path.join(B.OUT, "rolling_rust.png")).convert("RGB"), float) / 255


def chips(rng):
    """Where paint is gone: the peeled wall of zntk-04 (hall_masks.png), so the edges are a photo's too."""
    m = np.asarray(Image.open(os.path.join(B.OUT, "hall_masks.png")), float)[..., 0] / 255
    a = np.maximum(m[:N, :N], np.roll(m[N:, :N][::-1], 70, 1) * 0.97) + 0.05 * rng.normal(size=(N, N))
    return a > np.quantile(a, 0.52)


def family(d, dirt, rng, base, pale, dirty, contrast):
    one = R.paint(d, base, contrast, 0.3)
    bare = chips(rng)
    four = np.where(bare[..., None], rust_of()[:N, N:], one * 0.92)
    four[np.roll(bare, 1, 0) & ~bare] *= 0.7                              # the edge of the paint throws a shadow
    return [one, R.paint(d * 0.9 + dirt * 0.4, pale, contrast, 0.3), R.paint(d * 0.5 + dirt * 0.8, dirty, contrast * 0.8, 0.2), four]


def dirt_of(root, rng):
    return R.sew(rng, N, [(R.crop(root, "own/zntk-06-wagon-badania.jpg", (60, 190, 1900, 262), 0.75, 12), 2),
                          (R.crop(root, "own/zntk-04-wozki-wagonowe.jpg", (1050, 905, 1500, 965), 0.8, 12), 2)], 300, 22, 70, False)


def tank(root, rng, pal):
    c = lambda box, s=0.75: R.crop(root, "own/zntk-04-wozki-wagonowe.jpg", box, s, 12)
    d = R.sew(rng, N, [(c((511, 580, 574, 624)), 3), (c((592, 577, 676, 624)), 2), (c((690, 580, 753, 624)), 2), (c((591, 635, 676, 668)), 2)], 1100, 18, 46, False)
    t = lambda **k: sum(pal[n] * w for n, w in k.items())
    return family(np.clip(d, -2.2, 1.7), dirt_of(root, rng), rng, t(BRICK_SOOT=0.55, OXIDE_RED=0.14, SOOT=0.31), t(BRICK_SOOT=0.40, GUARD_SKIN_DRIED_SHADE=0.35, CINDER=0.25),
                  t(SOOT=0.60, BRICK_SOOT=0.35), 0.024), R.BROWNS + ["OXIDE_RED", "BUM_BEANIE_A", "TAR", "FELT_BLACK", "GUARD_BROW", "GUARD_SKIN_DRIED_SHADE", "FELT_GREY"]


def brown(root, rng, pal):
    p = load(root, "ZNTK/zntk-14-smieci-kratka.jpg")
    one = quad(p, (292, 822), (660, 1040), (640, 1046), (262, 826), 150, 24)       # the wide clean leg of the angle iron
    two = quad(p, (752, 880), (790, 880), (776, 1190), (728, 1190), 30, 170)       # the upright post
    d = R.sew(rng, N, [(R.detail(one, 9), 1), (R.detail(two, 9), 3)], 1400, 14, 44, False)
    t = lambda **k: sum(pal[n] * w for n, w in k.items())
    return family(np.clip(d, -2.2, 1.7), dirt_of(root, rng), rng, t(ROBINIA_BARK=0.55, CINDER=0.35), t(GUARD_BROW=0.60, CINDER=0.40), t(SOOT=0.55, ROBINIA_BARK=0.35),
                  0.020), R.BROWNS + ["GUARD_BROW", "FELT_GREY", "TAR", "FELT_BLACK", "WOOD_DARK", "ASPHALT"]


def junk(root, rng, pal):
    p, q = load(root, "ZNTK/zntk-14-smieci-kratka.jpg"), load(root, "ZNTK/zntk-16-butelka.jpg")
    litter = R.sew(rng, N, [(R.detail(resize(p[430:740, 1060:1500], 176, 124), 16), 3), (R.detail(resize(p[60:300, 1180:1500], 128, 96), 16), 1)], 700, 24, 70)
    g = lum(quad(p, (152, 1277), (444, 1276), (424, 1492), (134, 1492), 11 * 40, 6 * 40))     # 11 x 6 square holes
    g = resize(g / B.blur(g, 60), 11 * 4, 6 * 4)
    g = np.tile(g, (N // 24 + 1, N // 44 + 1))[:N, :N]
    g = np.clip((g - np.percentile(g, 10)) / (np.percentile(g, 85) - np.percentile(g, 10)), 0, 1.1)[..., None]
    plate = R.sew(rng, N, [(R.detail(resize(q[1590:1625, 120:620], 300, 21), 9), 2), (R.detail(resize(q[1555:1600, 400:660], 156, 27), 9), 2)], 1600, 14, 40, False)
    glass = R.sew(rng, N, [(R.detail(resize(q[1570:1625, 770:1000], 150, 36), 12), 2)], 1400, 14, 50, False)
    t = lambda **k: sum(pal[n] * w for n, w in k.items())
    return [R.paint(np.clip(litter, -2, 1.5), t(CINDER=0.55, SOOT=0.35), 0.034, 0.5), t(FELT_GREY=0.75, CINDER=0.2) * g + t(TAR=0.45) * (1 - g),
            R.paint(np.clip(plate, -2, 1.5), t(FELT_GREY=0.65, ASPHALT=0.30), 0.020, 0.3), R.paint(np.clip(glass, -2, 1.6), t(OIL_GREEN_DARK=0.6, GUARD_GREEN_DARK=0.4), 0.022, 0.4)], \
        R.GREYS + "NEAR_BLACK COAL OIL_GREEN_DARK GUARD_GREEN_DARK GUARD_GREEN MUD BRICK_SOOT GUARD_BROW ROBINIA_BARK PANEL_DARK".split()


def marks(prev):
    a = np.zeros((64, 128), np.uint8)
    for i, word in enumerate(MARKS):
        rows = [" ".join(GLYPHS[c].split()[r].replace(" ", "") for c in word).replace(" ", ".") for r in range(5)]
        k = 2 if len(word) <= 5 else 1                                    # short words in fat letters, every dot 2 x 2 px
        px = np.array([[c == "#" for c in r] for r in rows], np.uint8).repeat(k, 0).repeat(k, 1) * 255
        h, w = px.shape
        y, x = i // 2 * 16 + (16 - h) // 2, i % 2 * 64 + (64 - w) // 2
        a[y:y + h, x:x + w] = px
    Image.fromarray(a).save(os.path.join(B.OUT, "props_marks.png"), optimize=True)
    if prev:
        Image.fromarray(a).resize((1024, 512), 0).save(os.path.join(prev, "props_marks.png"))


def main():
    root, prev = sys.argv[1], sys.argv[2] if len(sys.argv) > 2 else ""
    only = sys.argv[3] if len(sys.argv) > 3 else ""
    pal = B.read_palette()
    allowed = {tuple((v * 255 + 0.5).astype(int)) for v in pal.values()}
    shown = []
    for i, make in enumerate((tank, brown, junk)):
        if only not in ("", make.__name__):
            continue
        a, colours = make(root, np.random.default_rng(SEED + i), pal)
        shown.append(R.save("props_" + make.__name__, np.clip(np.vstack([np.hstack(a[:2]), np.hstack(a[2:])]), 0, 1), pal, [c for c in colours if c in pal], allowed))
    marks(prev)
    if prev and shown:
        Image.fromarray(np.hstack(shown)).save(os.path.join(prev, "props.png"))


if __name__ == "__main__":
    main()
