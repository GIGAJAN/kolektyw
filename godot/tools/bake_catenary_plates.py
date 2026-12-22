#!/usr/bin/env python3
"""Bakes the plates of the traction masts of depot 6 (#767): godot/textures/photo/catenary_plates.png, 256 x 256 px, palette colours only.

  python godot/tools/bake_catenary_plates.py      (needs Pillow + numpy, DejaVu Sans fonts)

Cells: four warning plates of 128 x 64 (the same words, each worn in its own way), a triangle stencilled in paint (64 x 64, see-through
round it), sixteen number plates of 64 x 32 with the numbers of data/depot6/catenary.json. Read by shaders/catenary_photo.gdshader, the
cells by scripts/depot6/depot6_catenary.gd. Words: data/catenary.json CATENARY_SIGNS. Moodboard section 3, the traction line.
"""
import json, os, re
import numpy as np
from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
FONT = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"
PAL = {m[0]: tuple(int(m[1][i:i + 2], 16) for i in (0, 2, 4)) for m in re.findall(r'const (\w+) := Color\("#(\w{6})"\)', open(f"{ROOT}/scripts/palette.gd").read())}
rng = np.random.default_rng(767)


def blobs(w, h, cell):
    small = Image.fromarray((rng.random((max(2, h // cell + 2), max(2, w // cell + 2))) * 255).astype("uint8"))
    return np.asarray(small.resize((w, h), Image.BICUBIC)).astype(float) / 255


def wear(im, rust_at, amount):
    """Rust from the bolts and the edge down, dirt in blotches, hard pixels."""
    a = np.array(im)
    h, w = a.shape[:2]
    yy, xx = np.mgrid[0:h, 0:w]
    edge = np.minimum(np.minimum(xx, w - 1 - xx), np.minimum(yy, h - 1 - yy))
    v = blobs(w, h, 9) * 0.55 + blobs(w, h, 3) * 0.45
    r = v + np.exp(-edge / 2.0) * 0.28
    for bx, by in rust_at:
        down = np.where(yy >= by, np.exp(-(yy - by) / (h * 0.4)), 0)
        r += np.exp(-np.abs(xx - bx) / 1.8) * down * 0.5 + np.exp(-np.hypot(xx - bx, yy - by) / 2.5) * 0.4
    dirt = blobs(w, h, 14) * 0.6 + blobs(w, h, 2) * 0.4
    a[dirt > 0.72] = (a[dirt > 0.72] * 0.0 + np.array(PAL["WHITEWASH_DARK"]) * 1.0).astype("uint8")
    a[r > 1.02 - amount] = PAL["RUST_BRIGHT"]
    a[r > 1.12 - amount] = PAL["RUST"]
    for bx, by in rust_at:
        a[by - 1:by + 1, bx - 1:bx + 1] = PAL["STEEL_DARK"]
    return Image.fromarray(a)


def text(d, box, s, size, fill):
    f = ImageFont.truetype(FONT, size)
    d.fontmode = "1"
    l, t, r, b = d.textbbox((0, 0), s, font=f)
    d.text(((box[0] + box[2] - (r - l)) // 2 - l, (box[1] + box[3] - (b - t)) // 2 - t), s, font=f, fill=fill)


def warning(amount):
    im = Image.new("RGB", (128, 64), PAL["TEXT_PAPER"])
    d = ImageDraw.Draw(im)
    d.rectangle([2, 2, 125, 61], outline=PAL["WARNING_RED"], width=5)
    d.polygon([(19, 10), (11, 33), (17, 33), (13, 54), (28, 27), (22, 27), (27, 10)], fill=PAL["WARNING_RED"])
    a, b = json.load(open(f"{ROOT}/data/catenary.json"))["CATENARY_SIGNS"]["warn"]["ru"].split("! ", 1)
    text(d, (30, 9, 122, 33), a + "!", 12, PAL["WARNING_BLACK"])
    text(d, (30, 30, 122, 56), b, 20, PAL["WARNING_BLACK"])
    return wear(im, [(6, 6), (121, 6), (6, 57), (121, 57)], amount)


out = Image.new("RGBA", (256, 256), PAL["CONCRETE"] + (0,))
for i, amount in enumerate([0.10, 0.22, 0.16, 0.30]):
    out.paste(warning(amount), ((i % 2) * 128, (i // 2) * 64))
tri = Image.new("RGBA", (64, 64), PAL["SAFETY_YELLOW_FADED"] + (0,))
d = ImageDraw.Draw(tri)
d.polygon([(32, 3), (61, 57), (3, 57)], fill=PAL["SAFETY_YELLOW_FADED"] + (255,))
d.polygon([(32, 13), (53, 52), (11, 52)], fill=(0, 0, 0, 0))
d.polygon([(34, 21), (25, 38), (31, 38), (28, 50), (39, 34), (33, 34), (37, 21)], fill=PAL["WARNING_BLACK"] + (255,))
a = np.array(tri)
a[(blobs(64, 64, 6) * 0.6 + blobs(64, 64, 2) * 0.4) > 0.62] = 0   # flaked paint: see-through
out.paste(Image.fromarray(a), (0, 128))
nos = [s["no"] for s in json.load(open(f"{ROOT}/data/depot6/catenary.json"))["supports"] if "no" in s]
for i, no in enumerate(nos):
    im = Image.new("RGB", (64, 32), PAL["PAPER"])
    d = ImageDraw.Draw(im)
    d.rectangle([1, 1, 62, 30], outline=PAL["WARNING_BLACK"])
    text(d, (0, 0, 63, 31), str(no), 26, PAL["WARNING_BLACK"])
    x, y = (64 + (i % 3) * 64, 128 + (i // 3) * 32)
    out.paste(wear(im, [(5, 6), (58, 6)], 0.12 + 0.14 * rng.random()), (x, y))
out.save(f"{ROOT}/textures/photo/catenary_plates.png", optimize=True)
print("catenary_plates.png", nos)
