#!/usr/bin/env python3
"""Draws the reeds, bulrushes and sedge of the angler's pond (#1155): 16 see-through cards, painted stalk by stalk. No photos needed.

  python godot/tools/depot_pond_reeds.py ; godot --headless --path godot --import

Writes materials/depot6_props/pond_reeds.png, laid out like textures/photo/growth_cards.png (4 x 4 cards, hard cut edges), so the same
shader and mesh code draw it. Rows from the top: dead reeds with their plumes, reeds with some dull green left, bulrushes, sedge. Every
stalk is wet and black at its foot, some are snapped. Colours from the palette only. Placed by scripts/depot6/depot6_pond.gd.
"""
import os, sys
sys.dont_write_bytecode = True
import numpy as np
from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from cellar_props_kit import PAL                                 # noqa: E402

OUT = os.path.join(HERE, "..", "materials", "depot6_props", "pond_reeds.png")
T = 128
DEAD = ("WOOL_DARK", "DIRT", "STRAW", "WALLPAPER_DARK", "DIRT", "LOCUST_POD")
GREEN = ("GRASS_DULL", "GRASS_DARK", "MOSS", "GRASS_DULL", "WOOL_DARK", "LOCUST_POD")
HEAD = ("FLOORBOARDS", "WOOD_DARK", "LOCUST_POD")
c = lambda n: tuple(int(round(v * 255)) for v in PAL[n]) + (255,)


def stroke(d, pts, name, w, foot):
    """A stalk or a leaf, its lower end soaked."""
    for a, b in zip(pts, pts[1:]):
        y = (a[1] + b[1]) / 2
        d.line([a, b], fill=c("GUARD_BOOTS" if y > T - foot * 0.5 else "WOOD_DARK" if y > T - foot else name), width=w)


def bent(x, h, lean, sag, n=7):
    """From the foot up: leans over more and more."""
    return [(x + lean * (i / n) ** 1.6, T - h * (i / n) + sag * (i / n) ** 3) for i in range(n + 1)]


def leaf(d, r, p, name, side, L):
    x, y = p
    k = r.uniform(0.3, 0.9)
    stroke(d, [(x, y), (x + side * L * 0.45, y - L * k * 0.6), (x + side * L, y - L * k * 0.6 + L * r.uniform(0.1, 0.5))], name, 2 if r.random() < 0.6 else 1, 6)


def reeds(d, r, names, plume):
    for i in range(15):
        x = 64 + r.normal(0, 21)
        h = r.uniform(62, 120)
        name = names[r.integers(len(names))]
        broken = r.random() < 0.22
        pts = bent(x, h * (0.55 if broken else 1), r.normal(0, 9), 0)
        stroke(d, pts, name, 2, r.uniform(10, 24))
        if broken:                                                 # snapped: the top hangs down beside the stalk
            s = r.choice([-1, 1])
            a = pts[-1]
            stroke(d, [a, (a[0] + s * h * 0.20, a[1] + h * 0.10), (a[0] + s * h * 0.30, a[1] + h * 0.30)], name, 2, 6)
            continue
        for q in pts[2:-1]:
            if r.random() < 0.62:
                leaf(d, r, q, names[r.integers(len(names))], r.choice([-1, 1]), r.uniform(10, 24))
        if plume and r.random() < 0.75:                            # a grey tassel combed to one side by the wind
            a = pts[-1]
            for k in range(16):
                t = k / 15
                u, v = a[0] + 9 * t * t + r.normal(0, 1), a[1] - 2 + 17 * (1 - t) - 8
                d.line([(u, v), (u + r.uniform(1, 6), v + r.uniform(1, 5))], fill=c(("LOCUST_POD", "WOOL_DARK", "MORTAR_DARK")[k % 3]), width=1)


def bulrush(d, r):
    for i in range(22):                                            # long blades first, the heads stand before them
        x = 64 + r.normal(0, 19)
        stroke(d, bent(x, r.uniform(50, 112), r.normal(0, 17), r.uniform(0, 22)), (DEAD + GREEN)[r.integers(12)], 2, r.uniform(10, 22))
    for i in range(int(r.integers(3, 6))):
        x = 64 + r.normal(0, 20)
        pts = bent(x, r.uniform(88, 118), r.normal(0, 7), 0)
        stroke(d, pts, "LOCUST_POD", 2, 16)
        a, b = pts[-1], pts[-2]
        n = np.array(b, float) - np.array(a, float)
        n /= np.linalg.norm(n)
        L = r.uniform(15, 21)
        p, q = np.array(a) + n * 5, np.array(a) + n * (5 + L)
        name = HEAD[i % 3]
        d.line([tuple(p), tuple(q)], fill=c(name), width=6)
        d.line([(p[0] - 1.5, p[1] + 2), (q[0] - 1.5, q[1] - 3)], fill=c("VARNISH"), width=1)
        if r.random() < 0.5:                                       # burst: the wool comes out
            for k in range(14):
                u = p + (q - p) * r.uniform(0.2, 0.9) + r.normal(0, 3.0, 2)
                d.point([tuple(u), (u[0] + 1, u[1])], fill=c(("WOOL_DARK", "WOOL")[k % 2]))


def sedge(d, r, names):
    for i in range(46):
        a = r.normal(0, 0.62)
        h = r.uniform(45, 112)
        x = 64 + r.normal(0, 9)
        n = 7
        pts = [(x + np.sin(a) * h * 0.62 * t, T - h * (t - 0.42 * abs(np.sin(a)) * t ** 2.4 * 1.5)) for t in np.linspace(0, 1, n)]
        stroke(d, pts, names[r.integers(len(names))], 2, r.uniform(12, 26))


def main():
    im = Image.new("RGBA", (4 * T, 4 * T), c("LOCUST_POD")[:3] + (0,))
    r = np.random.default_rng(1155)
    for i in range(16):
        t = Image.new("RGBA", (T, T), c("LOCUST_POD")[:3] + (0,))
        d = ImageDraw.Draw(t)
        row, k = divmod(i, 4)
        if row == 0:
            reeds(d, r, DEAD, True)
        elif row == 1:
            reeds(d, r, GREEN if k % 2 else DEAD[:3] + GREEN[:3], k % 2 == 0)
        elif row == 2:
            bulrush(d, r)
        else:
            sedge(d, r, (DEAD, GREEN, DEAD + GREEN, DEAD)[k])
        a = np.array(t)
        a[:, :1, 3] = a[:, -1:, 3] = a[:1, :, 3] = 0             # no neighbour's stalk at the rim of a card
        im.paste(Image.fromarray(a, "RGBA"), (k * T, row * T))
    im.save(OUT, optimize=True)
    from bake_depot_props import mipmaps_on
    mipmaps_on(OUT)
    print("POND REEDS OK: %.0f%% covered" % (100 * (np.array(im)[..., 3] > 0).mean()))


if __name__ == "__main__":
    main()
