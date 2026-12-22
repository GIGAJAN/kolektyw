#!/usr/bin/env python3
"""Bakes the pictures of the other depot 6 buildings (#714): grey sand-lime brick, tar paper roofs, old boards.

  python godot/tools/bake_photo_buildings.py <photo folder> [<preview folder>]     (needs Pillow + numpy)

<photo folder>: a copy of the private repo kolektyw-moodboard (ZNTK/, osiedle/) plus cc0/<name>/<name>.jpg. NEVER put the raw photos
into this public repo. Our own photos first:
  bricks  osiedle-07  the pale sand-lime wall on the right: real bricks cut out one by one and laid again
  boards  osiedle-04  the black board sheds
  tar     osiedle-01  the felt roof of the garage row; zntk-13 the dirt of a workshop floor
CC0 (1K colour maps, https://polyhaven.com/a/<name>): tarred_gravel, worn_asphalt (tar paper), weathered_plank_siding (boards).
  wall_grey_<state>.png  like wall_brick_* (bake_photo_wall.py): 512 x 504 px = 8 x 7.9 m, the SAME bricks in eight states
  roof_tar.png           512 px = 2 x 2 pictures of 4 m (64 px/m): weathered, pale and dry, dark and fresh, mossy
  shed_boards.png        512 px = 2 x 2 pictures of 4 m, upright boards: base, pale, dirty, bleached at the foot
"""
import os, sys
import numpy as np
from PIL import Image
import bake_photo_tex as B
import bake_photo_station as P
import bake_photo_wall as W
import bake_photo_rolling as R
from bake_photo_tex import lum, mix

SEED = 7140
GREYS = ("SILICATE SILICATE_DARK CONCRETE CONCRETE_DARK ETERNIT ETERNIT_DARK FENCE_GREY FELT_GREY FELT_BLACK MORTAR_GREY MORTAR_DARK CINDER "
         "ASPHALT SOOT MUD LEAD_GREY WHITEWASH_DARK RUST BRICK_SOOT ROBINIA_BARK CONCRETE_MOSSY MOSS OIL_GREEN_DARK GUARD_GREEN_DARK GUARD_GREEN GUARD_FUR").split()
TARS = "TAR FELT_BLACK FELT_GREY ASPHALT CINDER SOOT MORTAR_DARK STEEL_DARK PANEL_DARK CONCRETE_DARK LEAD_GREY ETERNIT_DARK MUD COAL MOSS GUARD_GREEN_DARK OIL_GREEN_DARK MOSS_LIGHT GRASS_DARK CONCRETE_MOSSY".split()
WOODS = "WOOD_DARK MUD SOOT CINDER MORTAR_DARK FELT_BLACK FELT_GREY TAR ROBINIA_BARK LOCUST_POD FLOORBOARDS GUARD_BROW ASPHALT CONCRETE_DARK SILICATE_DARK GUARD_FUR MOSS PANEL_DARK".split()


def grey(root, pal, allowed):
    """Sand-lime brick: paler than red brick but dull, so it does not shine in the moon; dirt in the joints, green at the foot."""
    rng = np.random.default_rng(SEED)
    rows = P.photo_bricks(root, (0, 250, 1010, 1262), 23)
    rows = [r for r in rows if len(r) > 6]
    a, joint = W.lay(rng, rows)
    d = a - a.reshape(-1, 3)[joint.reshape(-1) < 1].mean(0)
    base = 0.38 * pal["SILICATE"] + 0.62 * pal["SILICATE_DARK"]
    g = np.clip(lum(d)[..., None], -0.12, 0.05)
    a = base + g * 0.9 + (d - g) * 0.35
    fine, spots = W.tnoise(rng, 128, 126), W.tnoise(rng, 64, 63)
    one = np.zeros(joint.shape)                                           # every brick its own tone, some much darker: a different batch
    flat = np.where(joint < 1, 1, 0)
    for y in range(W.JOINT, W.H, W.COURSE):
        x = 0
        tone = 0.0
        for x in range(W.W):
            if flat[y, x] == 0:
                u = rng.random()
                tone = (-0.085 if u < 0.07 else 0.035 if u > 0.9 else 0.0) + rng.normal() * 0.012
            one[y:y + W.FACE, x] = tone
    a = a + one[..., None] * (1 - joint[..., None])
    mortar = np.where((spots * 0.6 + fine * 0.4 > 0.55)[..., None], pal["MORTAR_DARK"], pal["CONCRETE_DARK"] * 0.5 + pal["CINDER"] * 0.5)
    keep = np.where(W.tnoise(rng, 102, 126) > 0.8, 0.55, 0.9)
    a = np.where(joint[..., None] > 0, a * (1 - keep[..., None]) + mortar * keep[..., None], a)
    for _ in range(34):                                                   # frost has blown the face off some bricks
        x, c, n = int(rng.integers(0, W.W)), int(rng.integers(0, W.COURSES)), int(rng.integers(6, 15))
        y, cols = c * W.COURSE + W.JOINT, (np.arange(n) + x) % W.W
        a[y:y + W.FACE - 1, cols] = a[y:y + W.FACE - 1, cols] * 0.5 + pal["MUD"] * 0.22
        a[y + W.FACE - 1, cols] *= 1.12
    up = joint * 0.12 + (spots - 0.5) * 0.3 + (fine - 0.5) * 0.25
    out = [a]
    for k in (0.24, 0.46, 0.68):
        out.append(mix(a, pal["SOOT"] * 0.75 + pal["MUD"] * 0.25, np.clip(k + up * 0.45, 0, 0.92)))
    for k in (0.36, 0.62):                                                # damp: brown and green, moss in the joints
        s = mix(a * (1 - 0.35 * k), pal["MUD"] * 0.5 + pal["GUARD_GREEN_DARK"] * 0.5, np.clip(k + up * 0.6, 0, 0.9))
        out.append(mix(s, pal["MOSS"] * 0.6 + pal["CINDER"] * 0.4, np.clip(joint * (spots > 0.42) * k * 1.1 + (spots * 0.5 + fine * 0.5 > 0.66) * k * 0.7, 0, 0.8)))
    for k in (0.30, 0.55):
        s = mix(a, pal["CONCRETE_DARK"], joint * k)
        out.append(mix(s, pal["SILICATE"] * 0.8 + pal["CONCRETE_DARK"] * 0.2, np.clip((k + (fine - 0.5) * 0.25) * (1 - 0.6 * joint), 0, 0.7)))
    colours = [n for n in GREYS if n in pal]
    px = np.vstack([P.cut(s, pal, colours)[0] for s in out])
    for i, s in enumerate(W.STATES):
        path = os.path.join(B.OUT, "wall_grey_%s.png" % s)
        Image.fromarray(px[i * W.H:(i + 1) * W.H]).save(path)
        got = {tuple(c) for c in np.asarray(Image.open(path)).reshape(-1, 3).tolist()}
        light = lum(np.asarray(Image.open(path), float))
        print("wall_grey_%-6s colours %d  outside the palette %d  joints %.0f, faces %.0f" % (s, len(got), len(got - allowed), light[joint > 0].mean(), light[joint < 1].mean()))
        assert len(got) <= B.MAX_COLOURS and got <= allowed
    return px


def tar(root, pal, allowed):
    rng = np.random.default_rng(SEED + 1)
    n = 256
    felt = R.sew(rng, n, [(R.scan(root, "tarred_gravel", 2.0, 64, 12), 2), (R.scan(root, "worn_asphalt", 3.0, 64, 12), 2),
                          (R.crop(root, "own/osiedle-01-podworko-cegla-bloki.jpg", (940, 858, 1200, 925), 0.9, 12), 2),
                          (R.crop(root, "own/zntk-13-gruz-na-podlodze.jpg", (240, 1120, 680, 1430), 0.6, 12), 1)], 260, 24, 80)
    lumps = B.lum(np.dstack([W.evenly(R.wblur(rng.normal(size=(n, n)), 3))] * 3))
    fine = W.evenly(R.wblur(rng.normal(size=(n, n)), 1) + 0.25 * lum(felt))
    base = R.paint(felt, R.colour(pal, {"FELT_GREY": 0.5, "ASPHALT": 0.5}), 0.026)
    pale = R.paint(felt, R.colour(pal, {"ASPHALT": 0.5, "CONCRETE_DARK": 0.5}), 0.030)
    dark = R.paint(felt * 0.6, R.colour(pal, {"TAR": 0.6, "FELT_BLACK": 0.4}), 0.020)
    t = np.clip((0.55 * lumps + 0.45 * fine - 0.30) * 5, 0, 1)
    green = np.where((fine > 0.90)[..., None], pal["MOSS_LIGHT"] * 0.5 + pal["MOSS"] * 0.5, np.where((fine > 0.50)[..., None], pal["MOSS"], pal["GUARD_GREEN_DARK"]))
    moss = base * 0.8 * (1 - t[..., None]) + green * t[..., None]
    a = np.vstack([np.hstack([base, pale]), np.hstack([dark, moss])])
    return R.save("roof_tar", a, pal, [c for c in TARS if c in pal], allowed)


def boards(root, pal, allowed):
    rng = np.random.default_rng(SEED + 2)
    n = 256
    own = "own/osiedle-04-koszary-szopy.jpg"
    shed = R.sew(rng, n, [(R.crop(root, own, (30, 866, 500, 955), 0.75, 12), 3), (R.crop(root, own, (1050, 870, 1420, 955), 0.75, 12), 3)], 320, 26, 66, False)
    grain = np.rot90(R.scan(root, "weathered_plank_siding", 1.57, 64, 8, n / 100.48))
    d = shed * 0.7 + grain[:n, :n] * 0.6
    base = R.paint(d, R.colour(pal, {"WOOD_DARK": 0.75, "SOOT": 0.25}), 0.030, 0.35)
    pale = R.paint(d, R.colour(pal, {"FLOORBOARDS": 0.35, "FELT_GREY": 0.35, "WOOD_DARK": 0.3}), 0.034, 0.3)
    dirty = R.paint(d, R.colour(pal, {"SOOT": 0.6, "MUD": 0.4}), 0.022, 0.3)
    foot = R.paint(d, R.colour(pal, {"CONCRETE_DARK": 0.45, "SILICATE_DARK": 0.2, "WOOD_DARK": 0.35}), 0.036, 0.3)
    a = np.vstack([np.hstack([base, pale]), np.hstack([dirty, foot])])
    return R.save("shed_boards", a, pal, [c for c in WOODS if c in pal], allowed)


def main():
    root, prev = sys.argv[1], sys.argv[2] if len(sys.argv) > 2 else ""
    pal = B.read_palette()
    allowed = {tuple((v * 255 + 0.5).astype(int)) for v in pal.values()}
    px = grey(root, pal, allowed)
    t, b = tar(root, pal, allowed), boards(root, pal, allowed)
    if prev:
        sheet = np.hstack([px[i * W.H:i * W.H + 252, :240] for i in range(8)])
        Image.fromarray(sheet).save(os.path.join(prev, "grey_states.png"))
        Image.fromarray(np.hstack([t, b])).save(os.path.join(prev, "roof_boards.png"))


if __name__ == "__main__":
    main()
