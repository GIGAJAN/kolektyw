#!/usr/bin/env python3
"""Paints the crowns of the planted poplars round depot 6 (#1098), read by shaders/poplar.gdshader.

  python godot/tools/bake_poplar_sheet.py        (needs Pillow + numpy; the same sheet every time: every random is seeded)

Painted in code from nothing, no photos. textures/photo/poplar_sheet.png, 512 x 1024 px, palette colours only, see-through:
  y 0-511     four whole Lombardy poplars of 128 x 512 px: every branch climbs nearly parallel to the trunk
  y 512-1023  a fifth poplar | a dead one | two brushes of shoots from a sawn-off top, 128 x 256 | fallen leaves 2 x, shoots at the foot 2 x (128 px)
The lowest branches are left out of the pictures: there the tree is real geometry (scripts/depot6/depot6_poplars.gd).
"""
import os, re
import numpy as np
from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
PAL = {m[0]: tuple(int(m[1][i:i + 2], 16) for i in (0, 2, 4)) for m in
       re.findall(r'const (\w+) := Color\("#(\w{6})"\)', open(os.path.join(HERE, "../scripts/palette.gd"), encoding="utf8").read())}
S = 4  # painted this much larger, then made small
W, H = 128, 512
BARK = ["BIRCH_MARK", "ROBINIA_BARK", "CINDER", "LOCUST_POD"]
TWIG = ["ROBINIA_BARK", "CINDER", "LOCUST_POD", "GUARD_MOUSTACHE"]
DEAD = ["CINDER", "GUARD_MOUSTACHE", "CONCRETE_DARK"]
LEAVES = ["LOCUST_POD", "WOOD", "GUARD_MOUSTACHE", "STRAW"]


def canvas(w, h):
    im = Image.new("RGBA", (w * S, h * S), (0, 0, 0, 0))
    return im, ImageDraw.Draw(im)


def small(im, cover):
    """Hard pixels: a pixel is there or it is not, and it is one of the colours that were painted in it."""
    a = np.asarray(im).astype(int)
    h, w = a.shape[0] // S, a.shape[1] // S
    b = a.reshape(h, S, w, S, 4).transpose(0, 2, 1, 3, 4).reshape(h, w, S * S, 4)
    out = np.zeros((h, w, 4), np.uint8)
    solid = b[..., 3] > 0
    for y, x in np.argwhere(solid.mean(2) >= cover):
        c, n = np.unique(b[y, x][solid[y, x]], axis=0, return_counts=True)
        out[y, x] = c[n.argmax()]
    return Image.fromarray(out)


def col(names, t):
    return PAL[names[int(np.clip(t, 0, 0.999) * len(names))]] + (255,)


def stem(d, pts, r0, r1, names, r):
    """One branch through its points, thinner to the end, lit from one side."""
    total = len(pts) - 1
    for i in range(total):
        (x0, y0), (x1, y1) = pts[i], pts[i + 1]
        w = r0 + (r1 - r0) * i / total
        d.line([x0, y0, x1, y1], fill=col(names, r.uniform(0, 0.6)), width=max(2, int(round(w * 2))))
        if w > 2.5:
            d.line([x0 - w * 0.5, y0, x1 - w * 0.5, y1], fill=col(names, r.uniform(0.5, 1)), width=int(w))


def climb(x, y, side, out, up, r, wob=2.5):
    """Points of a branch: leaves the trunk at a slant, then turns up and runs beside it."""
    n = max(4, int(up / 26))
    bend = r.uniform(0.35, 0.6)
    pts, px = [], 0.0
    for i in range(n + 1):
        t = i / n
        pts.append((x + side * out * min(1, t ** bend) + px, y - up * t))
        px += r.normal(0, wob)
    return pts


def poplar(seed, wide, belly, dead=False):
    """wide = half the crown as a share of the tile, belly = height share where it is widest."""
    r = np.random.default_rng(seed)
    im, d = canvas(W, H)
    cx, foot, high = W * S / 2, H * S, H * S * 0.985
    half = lambda t: W * S * wide * (np.sin(np.pi * 0.5 * min(1, max(t, 0) / belly)) ** 0.7 if t < belly else (1 - ((t - belly) / (1 - belly)) ** 2.3) + 0.03)
    holes = [(r.uniform(0.25, 0.8), r.choice([-1, 1]), r.uniform(0.03, 0.06)) for _ in range(3)]  # where a branch broke out
    trunk = [(cx + r.normal(0, 3), foot - high * t) for t in np.linspace(0.12, 0.99, 24)]
    twigs = []
    for k in range(34 if dead else 92):
        t0 = 0.13 + (0.55 if dead else 0.8) * (k + r.uniform(0, 1)) / (34 if dead else 92)
        side = r.choice([-1, 1])
        t1 = min(0.995, t0 + r.uniform(0.1, 0.3) * (1.1 - t0 * 0.6))
        if any(abs(t1 - a) < b and side == s for a, s, b in holes):
            continue
        out = half(t1) * r.uniform(0.15, 1.0) ** 0.8
        up = (t1 - t0) * high * (r.uniform(0.3, 0.8) if dead else 1)
        pts = climb(cx, foot - high * t0, side, out, up, r)
        stem(d, pts, 6.5 * (1.15 - t0), 1.6, DEAD if dead else BARK, r)
        twigs.append((pts, side))
    stem(d, trunk[:18] if dead else trunk, 13, 3 if dead else 1.5, DEAD if dead else BARK, r)
    if dead:
        for pts, side in twigs[::3]:
            x, y = pts[len(pts) // 2]
            stem(d, climb(x, y, side, r.uniform(8, 30), r.uniform(20, 70), r), 2.4, 1.2, DEAD, r)
        return small(im, 0.36)
    for pts, side in twigs:  # fine twigs, all of them upright as well
        for _ in range(7):
            x, y = pts[int(r.uniform(0.25, 1) * (len(pts) - 1))]
            t = 1 - (y / foot)
            if t > 0.93:
                continue
            up = r.uniform(40, 130)
            room = half(min(0.99, t + up / high)) - abs(x - cx)
            stem(d, climb(x, y, r.choice([-1, 1]) if room > 6 else -np.sign(x - cx), min(r.uniform(4, 34), abs(room) + 6), up, r, 1.5), 2.0, 1.2, TWIG, r)
    for _ in range(26):  # the few leaves nobody shook off: near the top
        t = r.uniform(0.7, 0.97)
        x, y = cx + r.uniform(-0.9, 0.9) * half(t), foot - high * t
        d.rectangle([x, y, x + r.uniform(5, 8), y + r.uniform(4, 7)], fill=col(LEAVES, r.uniform(0, 1)))
    return small(im, 0.36)


def brush(w, h, seed, n, spread, names):
    """Shoots straight up from one spot: a sawn-off top or the foot of a trunk."""
    r = np.random.default_rng(seed)
    im, d = canvas(w, h)
    cx = w * S / 2
    for _ in range(n):
        x = cx + r.uniform(-1, 1) * w * S * 0.11
        q = r.uniform(-1, 1)
        up = h * S * r.uniform(0.45, 0.97) * (1 - 0.35 * abs(q))
        pts = climb(x, h * S, np.sign(q), abs(q) * w * S * spread, up, r, 1.2)
        stem(d, pts, 3.4, 1.3, names, r)
        for _ in range(3):
            px, py = pts[int(r.uniform(0.3, 0.9) * (len(pts) - 1))]
            stem(d, climb(px, py, r.choice([-1, 1]), r.uniform(4, 16), min(r.uniform(20, 80), py - 4), r, 1), 1.8, 1.2, TWIG, r)
    return small(im, 0.34)


def litter(seed):
    """Fallen leaves on the ground, thick by the trunk and thinner outwards."""
    r = np.random.default_rng(seed)
    im, d = canvas(128, 128)
    for _ in range(620):
        a, q = r.uniform(0, 2 * np.pi), r.uniform(0, 1) ** 0.8
        q *= 0.8 + 0.2 * np.sin(a * 3 + seed)
        x, y, s = 256 + np.cos(a) * q * 246, 256 + np.sin(a) * q * 246, r.uniform(4, 9)
        d.polygon([(x - s, y), (x, y - s * r.uniform(0.5, 1)), (x + s, y), (x, y + s)], fill=col(["ROBINIA_BARK", "LOCUST_POD", "WOOD", "GUARD_MOUSTACHE"], r.beta(1.5, 2)))
    return small(im, 0.45)


def main():
    out = Image.new("RGBA", (512, 1024), (0, 0, 0, 0))
    for i, t in enumerate([poplar(101, 0.40, 0.42), poplar(214, 0.33, 0.5), poplar(327, 0.43, 0.36), poplar(438, 0.37, 0.58), poplar(541, 0.41, 0.47), poplar(655, 0.36, 0.45, True)]):
        out.paste(t, (i % 4 * W, i // 4 * H))
    out.paste(brush(128, 256, 71, 34, 0.3, BARK), (256, 512))
    out.paste(brush(128, 256, 82, 26, 0.36, BARK), (256, 768))
    out.paste(litter(1), (384, 512))
    out.paste(litter(2), (384, 640))
    out.paste(brush(128, 128, 93, 20, 0.36, TWIG), (384, 768))
    out.paste(brush(128, 128, 94, 13, 0.42, TWIG), (384, 896))
    a = np.asarray(out)
    print("colours:", len(np.unique(a[a[..., 3] > 0][:, :3], axis=0)))
    out.save(os.path.join(HERE, "../textures/photo/poplar_sheet.png"), optimize=True)


if __name__ == "__main__":
    main()
