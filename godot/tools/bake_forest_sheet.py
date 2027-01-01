#!/usr/bin/env python3
"""Paints the one tree sheet of the forest round depot 6 (#746), read by shaders/forest_wall.gdshader.

  python godot/tools/bake_forest_sheet.py        (needs Pillow + numpy; the same sheet every time: every random is seeded)

Painted in code from nothing, no photos. textures/photo/forest_sheet.png, 512 x 512 px, at most 24 palette colours, see-through:
  y   0-383  ten trees of 96 x 192 px: four pines, four bare broadleaved with the last leaves, two dead trunks
  y 384-511  thicket 256 px (closed below, ragged above) | far tree tops 192 x 64 px, lamps under it | pylon 64 px
  x 480-511  weathered concrete of the chimney | dark steel
textures/photo/forest_sheet_day.png is the same sheet and, in the empty place under the far tree tops, undergrowth for daylight (#996):
two shrubs of 80 x 64 px (x 288, 368) | two tufts of 32 x 24 px (x 256). A file of its own, because even an empty corner that gets
painted changes the small mip levels, and with them single pixels of the night at depot 6 and the farm.
textures/photo/forest_sheet_near.png, 1024 x 512 px, is for a wood you can walk up to (#1189, the allotments):
  y   0-383  five of the same trees twice as fine, 192 x 384 px each (NEAR below)
  y 384-511  eight plants of 128 px out of textures/photo/growth_cards.png, the team's own photos (PLANTS below), their feet torn
"""
import os, re
import numpy as np
from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
PAL = {m[0]: tuple(int(m[1][i:i + 2], 16) for i in (0, 2, 4)) for m in
       re.findall(r'const (\w+) := Color\("#(\w{6})"\)', open(os.path.join(HERE, "../scripts/palette.gd"), encoding="utf8").read())}
S = 4  # painted this much larger, then made small
W, H = 96, 192
NEEDLES = ["COAL", "OIL_GREEN_DARK", "GRASS_DARK", "GRASS_DULL", "GUARD_GREEN", "MOSS"]  # dark below, lighter where the sky hits
BARK = ["BIRCH_MARK", "ROBINIA_BARK", "WOOD_DARK", "GUARD_MOUSTACHE"]
PINE_TOP = ["ROBINIA_BARK", "RUST", "VARNISH"]  # the rusty upper trunk of a pine
LEAVES = ["ROBINIA_BARK", "LOCUST_POD", "FLOORBOARDS", "RUST", "WOOD"]  # wet and brown: bright ones read as confetti at night
DAY_TWIGS = ["LOCUST_POD", "WOOD", "GUARD_MOUSTACHE", "STRAW", "CONCRETE_DARK"]  # paler than BARK: in the dull daylight the dark ones round down to pure black
used = ["CONCRETE", "SILICATE_DARK", "CONCRETE_DARK", "SOOT", "STEEL_DARK", "WARNING_RED", "TORCH_BULB"]


def canvas(w, h):
    im = Image.new("RGBA", (w * S, h * S), (0, 0, 0, 0))
    return im, ImageDraw.Draw(im)


def small(im, cover=0.4, S=S):
    """Hard pixels: a pixel is there or it is not, and it is one of the colours that were painted in it. S = 2: twice as fine."""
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


def limb(d, a, b, r0, r1, names, r):
    """A tapered branch, lit from one side, with torn bark."""
    n = max(2, int(np.hypot(b[0] - a[0], b[1] - a[1]) / 3))
    for i in range(n):
        t = i / (n - 1)
        x, y, w = a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, r0 + (r1 - r0) * t
        d.ellipse([x - w, y - w, x + w, y + w], fill=col(names, r.uniform(0, 0.55)))
        if w > 3:
            d.ellipse([x - w, y - w, x - w * 0.1, y + w], fill=col(names, r.uniform(0.45, 1)))


def clump(d, x, y, rx, ry, r):
    """A flat cushion of pine needles: short strokes, light on top, black underneath."""
    for _ in range(int(rx * ry / 5)):
        a, q = r.uniform(0, 2 * np.pi), np.sqrt(r.uniform(0, 1))
        px, py = x + np.cos(a) * q * rx, y + np.sin(a) * q * ry * (0.65 if np.sin(a) > 0 else 1.1)
        lit = 0.42 - (py - y) / ry * 0.4 + r.uniform(-0.25, 0.25)
        l, up = r.uniform(4, 10), r.uniform(-0.9, 0.3)
        d.line([px, py, px + l * np.sign(px - x + 0.01), py + l * up], fill=col(NEEDLES, lit), width=3)


def pine(seed, bare, lean, thin=1.0, by=S):
    r = np.random.default_rng(seed)
    im, d = canvas(W, H)
    x, y, top = W * S * 0.5, H * S, H * S * 0.05
    pts = []
    while y > top:
        t = 1 - y / (H * S)
        pts.append((x, y, (9.5 - 7.5 * t) * thin))
        x += lean * 5 + r.uniform(-4, 4)
        y -= 26
    for p, q in zip(pts, pts[1:]):
        limb(d, p[:2], q[:2], p[2], q[2], BARK if p[1] > H * S * 0.5 else PINE_TOP, r)
    for _ in range(9):  # dead stubs under the crown
        p = pts[int(r.uniform(0.25, bare) * len(pts))]
        s = r.choice([-1, 1])
        limb(d, p[:2], (p[0] + s * r.uniform(12, 50), p[1] + r.uniform(-10, 16)), 2.6, 1.2, BARK, r)
    crown = [p for p in pts if p[1] < H * S * (1 - bare)]
    order = list(range(len(crown)))
    for i in order:
        t = i / max(1, len(crown) - 1)  # 0 lowest branch, 1 top
        reach = W * S * 0.36 * (0.55 + 0.6 * np.sin(np.pi * min(1, 0.25 + t * 0.8))) * (1 - 0.55 * t)
        for s in (-1, 1):
            if r.uniform() < 0.2 * (1 - t):
                continue  # broken out: pines are never even
            l = reach * r.uniform(0.5, 1.05)
            tip = (crown[i][0] + s * l, crown[i][1] - r.uniform(-6, 30))
            limb(d, crown[i][:2], tip, 4 - 2 * t, 1.5, PINE_TOP, r)
            for k in (0.45, 0.75, 1.0):
                clump(d, crown[i][0] + s * l * k * 0.9, crown[i][1] + (tip[1] - crown[i][1]) * k - 6, l * r.uniform(0.26, 0.42) + 9, r.uniform(13, 22), r)
    clump(d, crown[-1][0], crown[-1][1] + 8, 30, 26, r)
    return small(im, S=by)


def grow(d, a, ang, l, w, depth, r, tips, spread):
    b = (a[0] + np.sin(ang) * l, a[1] - np.cos(ang) * l)
    limb(d, a, b, w, w * 0.72, BARK, r)
    if depth == 0:
        tips.append(b)
        return
    for s in ([-1, 1] if r.uniform() < 0.7 else [-1, 0.2, 1]):
        grow(d, b, ang * 0.72 + s * r.uniform(0.08, spread) + r.normal(0, 0.12), l * r.uniform(0.5, 0.98), max(w * 0.64, 1.7), depth - 1, r, tips, spread)


def broad(seed, leaves, spread, trunk=0.24, by=S):
    r = np.random.default_rng(seed)
    im, d = canvas(W * 3, H * 2)
    tips = []
    for off, w in ((0, 11), (r.uniform(-34, 34), 7)):  # trees of a thicket often stand in pairs
        grow(d, (W * S * 1.5 + off, H * S * 2), r.uniform(-0.1, 0.1) + off * 0.004, H * S * trunk, w, 6, r, tips, spread)
    for x, y in tips:
        for _ in range(int(leaves * 9)):
            px, py = x + r.normal(0, 12), y + r.normal(0, 11)
            d.rectangle([px, py, px + r.uniform(3, 7), py + r.uniform(3, 6)], fill=col(LEAVES, r.beta(1.6, 2.4)))
    im = im.crop(im.getbbox())  # whatever way it grew, the whole crown fits the tile
    k = min(W * S / im.width, H * S / im.height)
    im = im.resize((int(im.width * k), int(im.height * k)), Image.NEAREST)
    fit, _ = canvas(W, H)
    fit.paste(im, ((W * S - im.width) // 2, H * S - im.height))
    return small(fit, 0.3, by)


def dead(seed, snapped, by=S):
    r = np.random.default_rng(seed)
    im, d = canvas(W, H)
    x, y = W * S * 0.5, H * S
    end = H * S * snapped
    while y > end:
        t = (H * S - y) / (H * S - end)
        nx, ny = x + r.uniform(-7, 8), y - 30
        limb(d, (x, y), (nx, ny), 10 - 5 * t, 10 - 5 * t, BARK + ["CINDER"], r)
        if t > 0.3 and r.uniform() < 0.75:
            s = r.choice([-1, 1])
            l = r.uniform(30, 130) * (1.1 - t * 0.6)
            mid = (nx + s * l * 0.6, ny - l * r.uniform(-0.1, 0.5))
            limb(d, (nx, ny), mid, 4, 2.6, BARK, r)
            limb(d, mid, (nx + s * l, mid[1] + r.uniform(-30, 26)), 2.4, 1.5, BARK, r)
        x, y = nx, ny
    for k in range(3):  # the splintered end
        limb(d, (x + k * 4 - 4, y), (x + k * 6 - 8, y - r.uniform(10, 34)), 3, 1, BARK, r)
    return small(im, S=by)


def thicket(w, h, seed):
    """Dense young wood: closed and nearly black below, twigs and last leaves above, never a straight top."""
    r = np.random.default_rng(seed)
    im, d = canvas(w, h)
    xs = np.arange(w * S)
    top = h * S * (0.42 + 0.1 * np.sin(xs / 61.0 + 1) + 0.07 * np.sin(xs / 23.0) + 0.05 * np.sin(xs / 9.0))
    for x in range(0, w * S, 2):
        d.line([x, top[x] + r.uniform(0, 26), x, h * S], fill=PAL["BIRCH_MARK" if r.uniform() < 0.6 else "COAL"] + (255,), width=2)
    for _ in range(130):  # thin trunks standing in the dark
        x = r.uniform(0, w * S)
        y1 = top[int(x)] - r.uniform(-60, h * S * 0.24)
        limb(d, (x, h * S), (x + r.uniform(-24, 24), max(y1, 4)), r.uniform(2.5, 5), 2.2, BARK[:3], r)
    for _ in range(3000):  # needles and leaves, more of them towards the top
        x = r.uniform(0, w * S - 8)
        y = top[int(x)] + abs(r.normal(0, h * S * 0.22)) - 26
        lit = 1 - (y - top[int(x)]) / (h * S * 0.55)
        names, t = (LEAVES, r.beta(1.4, 3) * lit) if r.uniform() < 0.3 else (NEEDLES, r.uniform(0, 0.75) * lit)
        if y < h * S - 6:
            d.line([x, y, x + r.uniform(4, 13), y - r.uniform(-4, 7)], fill=col(names, t), width=4)
    return small(im, 0.45)


def shrub(w, h, seed, open_):
    """One plant of undergrowth seen close and by day: many stems out of one tangled foot, thin at both ends, a ragged foot, no straight side."""
    r = np.random.default_rng(seed)
    im, d = canvas(w, h)
    cw, ch = w * S, h * S
    ph = r.uniform(0, 6, 3)
    tall = lambda x: ch * (0.12 + 0.8 * np.clip(1 - abs(x / cw * 2 - 1) ** 1.7, 0, 1) * (0.72 + 0.18 * np.sin(x / 37.0 + ph[0]) + 0.1 * np.sin(x / 14.0 + ph[1])))
    foot = lambda x: ch - 3 - 13 * (0.5 + 0.5 * np.sin(x / 19.0 + ph[2])) - r.uniform(0, 9)
    for back in (True, False):  # the dark inside first, the lit twigs in front of it
        for _ in range(int((80 if back else 62) * open_)):
            x = cw * (0.5 + 0.36 * r.uniform(-1, 1) * r.uniform(0.35, 1) ** 0.5)
            top = tall(x) * r.uniform(0.35, 0.8 if back else 1.0)
            y0 = foot(x)
            x1 = np.clip(x + (x - cw / 2) * r.uniform(0, 0.35) + r.uniform(-26, 26), 8, cw - 8)
            names = ["WOOD_DARK", "LOCUST_POD", "WOOD"] if back else DAY_TWIGS
            limb(d, (x, y0), (x1, y0 - top), r.uniform(2.5, 5), 1.8, names, r)
            for _ in range(3):
                t = r.uniform(0.35, 0.95)
                bx, by = x + (x1 - x) * t, y0 - top * t
                limb(d, (bx, by), (np.clip(bx + r.uniform(-34, 34), 4, cw - 4), by - r.uniform(4, 34)), 2.2, 1.5, names, r)
    for _ in range(int(520 * open_)):  # withered leaves, thicker towards the ground
        x = cw * (0.5 + 0.46 * r.uniform(-1, 1) * r.uniform(0.2, 1) ** 0.5)
        up = tall(x) * r.beta(1.0, 2.0) * (1 - abs(x / cw * 2 - 1) ** 3)
        y = foot(x) - up
        t = 0.15 + 0.5 * up / ch + r.uniform(-0.15, 0.35)
        d.ellipse([x, y - 5, x + r.uniform(5, 12), y + r.uniform(0, 4)], fill=col(["GUARD_GREEN", "MOSS"] if r.uniform() < 0.3 else ["RUST", "WOOD", "GUARD_MOUSTACHE", "STRAW"], t))
    return small(im, 0.42)


def tuft(w, h, seed):
    """Dead grass and bracken lying over to both sides; stands in front of the shrubs and hides where they meet the ground."""
    r = np.random.default_rng(seed)
    im, d = canvas(w, h)
    cw, ch = w * S, h * S
    for i in range(90):
        x = cw * (0.5 + 0.3 * r.uniform(-1, 1) * r.uniform(0, 1) ** 0.5)
        y, l = ch - r.uniform(1, 9) - 14 * abs(x / cw * 2 - 1), ch * r.uniform(0.3, 0.95) * (1 - abs(x / cw * 2 - 1) * 0.6)
        lean = (x - cw / 2) * 0.75 + r.uniform(-18, 18)
        c = col(["LOCUST_POD", "GRASS_DULL", "WOOD", "GUARD_MOUSTACHE", "STRAW"], i / 90 * 0.8 + r.uniform(0, 0.2))
        d.line([x, y, x + lean * 0.4, y - l * 0.65, np.clip(x + lean, 3, cw - 3), y - l * r.uniform(0.75, 1)], fill=c, width=4)
    return small(im, 0.36)


def far_line(w, h, seed):
    """Tree tops kilometres away: only an outline."""
    r = np.random.default_rng(seed)
    im, d = canvas(w, h)
    x = 0.0
    while x < w * S:
        t = h * S * (0.42 + 0.16 * np.sin(x / 90.0) + r.uniform(-0.13, 0.13))
        b = r.uniform(7, 20)
        d.polygon([(x - b, h * S), (x - b * 0.7, t + b * 1.6), (x + r.uniform(-3, 3), t), (x + b * 0.8, t + b * 1.4), (x + b, h * S)], fill=PAL["BIRCH_MARK"] + (255,))
        x += r.uniform(5, 14)
    d.rectangle([0, h * S * 0.72, w * S, h * S], fill=PAL["BIRCH_MARK"] + (255,))
    return small(im)


def pylon(w, h):
    im, d = canvas(w, h)
    c, n = w * S / 2, PAL["STEEL_DARK"] + (255,)
    at = lambda t: (6 + (w * S * 0.24) * (1 - t) ** 1.5, h * S * (1 - t))  # half width and height at share t
    ts = [0, 0.2, 0.37, 0.51, 0.62, 0.72, 0.81, 0.9, 1.0]
    for a, b in zip(ts, ts[1:]):
        (wa, ya), (wb, yb) = at(a), at(b)
        for s in (-1, 1):
            d.line([c + s * wa, ya, c + s * wb, yb], fill=n, width=6)
            d.line([c + s * wa, ya, c - s * wb, yb], fill=n, width=4)
        d.line([c - wb, yb, c + wb, yb], fill=n, width=4)
    for t, arm in ((0.68, 0.34), (0.8, 0.46), (0.92, 0.3)):
        y = h * S * (1 - t)
        for s in (-1, 1):
            d.line([c, y, c + s * w * S * arm, y], fill=n, width=6)
            d.line([c, y - 18, c + s * w * S * arm, y], fill=n, width=4)
            d.line([c + s * w * S * arm, y, c + s * w * S * arm, y + 16], fill=n, width=5)
    return small(im, 0.3)


def column(w, h, seed, names):
    """One weathered pillar seen from the side: rings of the casting, streaks that run down, soot at the top."""
    r = np.random.default_rng(seed)
    a = np.zeros((h, w, 4), np.uint8)
    streak = r.uniform(0, 1, w)
    for y in range(h):
        for x in range(w):
            t = 0.75 - 0.5 * abs(x / w - 0.35) + 0.3 * (streak[x] - 0.5) + r.uniform(-0.12, 0.12) - 0.8 * max(0, 0.16 - y / h) / 0.16
            if y % 24 == 0:
                t -= 0.3
            a[y, x] = col(names, t)
    return Image.fromarray(a)


PLANTS = [(0, 0), (0, 1), (0, 3), (3, 1), (2, 2), (2, 3), (1, 2), (3, 0)]  # row, column in growth_cards.png: 3 bare bushes, tangle, 2 dead grasses, dock, tangle


def near_sheet():
    out = Image.new("RGBA", (1024, 512), (0, 0, 0, 0))
    trees = [pine(24, 0.62, -0.3, by=2), pine(35, 0.42, 0.1, 1.15, by=2), dead(5, 0.3, by=2), broad(61, 0.35, 0.5, by=2), broad(83, 0.12, 0.38, 0.28, by=2)]
    for i, t in enumerate(trees):
        out.paste(t, (i * W * 2, 0))
    cards = Image.open(os.path.join(HERE, "../textures/photo/growth_cards.png")).convert("RGBA")
    r = np.random.default_rng(1189)
    for i, (row, k) in enumerate(PLANTS):
        a = np.array(cards.crop((k * 128, row * 128, k * 128 + 128, row * 128 + 128)))
        x = np.arange(128)
        # no straight foot: blades end at different heights, more so at the sides
        foot = 2 + 9 * np.abs(x / 63.5 - 1) ** 2 + 3 * (1 + np.sin(x / 5.0 + i)) + np.repeat(r.uniform(0, 6, 43), 3)[:128]
        a[(127 - np.arange(128))[:, None] < foot[None, :], 3] = 0
        a[a[..., 3] == 0] = 0
        out.paste(Image.fromarray(a), (i * 128, 384))
    a = np.asarray(out)
    print("near sheet, colours:", len(np.unique(a[a[..., 3] > 0][:, :3], axis=0)))
    for i in range(5):  # where the stem stands, for STEMS in scripts/outdoor/dark_edge.gd: height share, middle, width in shares of the tile
        print(i, [(t, round(float(q.mean()) / 192, 3), round(len(q) / 192, 3)) for t in (0.0, 0.1, 0.2, 0.3, 0.4) for q in [np.flatnonzero(a[383 - int(t * 383), i * 192:i * 192 + 192, 3])]])
    out.save(os.path.join(HERE, "../textures/photo/forest_sheet_near.png"), optimize=True)


def main():
    out = Image.new("RGBA", (512, 512), (0, 0, 0, 0))
    trees = [pine(11, 0.5, 0.15), pine(24, 0.62, -0.3), pine(35, 0.42, 0.1, 1.15), pine(48, 0.7, 0.35, 0.8), dead(5, 0.3),
             broad(61, 0.35, 0.5), broad(72, 0.8, 0.42, 0.27), broad(83, 0.12, 0.38, 0.28), broad(97, 1.3, 0.6, 0.2), dead(9, 0.12)]
    for i, t in enumerate(trees):
        out.paste(t, (i % 5 * W, i // 5 * H))
    out.paste(thicket(256, 128, 7), (0, 384))
    out.paste(far_line(192, 64, 8), (256, 384))
    ImageDraw.Draw(out).rectangle([256, 448, 271, 463], fill=PAL["WARNING_RED"] + (255,))
    ImageDraw.Draw(out).rectangle([272, 448, 287, 463], fill=PAL["TORCH_BULB"] + (255,))
    out.paste(pylon(64, 128), (448, 384))
    out.paste(column(16, 384, 3, ["SOOT", "CONCRETE_DARK", "SILICATE_DARK", "CONCRETE"]), (480, 0))
    out.paste(column(16, 384, 4, ["SOOT", "STEEL_DARK"]), (496, 0))
    a = np.asarray(out)
    print("colours:", len(np.unique(a[a[..., 3] > 0][:, :3], axis=0)))
    out.save(os.path.join(HERE, "../textures/photo/forest_sheet.png"), optimize=True)
    out.paste(shrub(80, 64, 21, 1.0), (288, 448))
    out.paste(shrub(80, 64, 34, 0.75), (368, 448))
    out.paste(tuft(32, 24, 5), (256, 464))
    out.paste(tuft(32, 24, 6), (256, 488))
    out.save(os.path.join(HERE, "../textures/photo/forest_sheet_day.png"), optimize=True)
    near_sheet()


main()
