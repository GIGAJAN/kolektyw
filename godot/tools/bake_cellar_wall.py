#!/usr/bin/env python3
"""Bakes the den's west wall (#659): godot/materials/cellar/den_wall_west.png, ONE picture for the whole 7 x 2.4 m wall.

  python godot/tools/bake_cellar_wall.py <photo folder> [<preview.png>]        (needs Pillow + numpy)
The other cellar surfaces are baked by bake_cellar_rooms.py, which uses the helpers in this file.

<photo folder> holds own/ and cc0/. RAW PHOTOS NEVER GO INTO THIS PUBLIC REPO, only the small baked result.
  own/ (our private moodboard repo, ZNTK/): zntk-11-pokoj-zielone-sciany.jpg = real peeled green oil paint,
       zntk-08-czerwony-piasek-pokoj.jpg = old whitewash with stains
  cc0/ (Poly Haven, licence CC0, 1K colour maps, https://polyhaven.com/a/<name>): worn_plaster_wall = fallen plaster,
       peeling_painted_wall = cracked oil paint, worn_mossy_plasterwall = damp and mould, plastered_wall_04 = calm cement
Layout: u = metres from the SOUTH corner (left when you look at the wall), y = metres above the floor; z = 3.5 - u.
Everything is placed by what stands there: soot at the stove flue, water under the slot windows, damp in the north corner.
"""
import os, re, sys
import numpy as np
from PIL import Image, ImageDraw, ImageOps

MAX_COLOURS, DITHER = 28, 0.008
WINDOWS = [(0.3, 1.3), (3.0, 4.0)]   # u of the two slots, y 1.75..2.2
FLUE_U = 2.27
HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "materials", "cellar", "den_wall_west.png")
USE = ("CONCRETE CONCRETE_DARK CONCRETE_LIGHT MORTAR_DARK MORTAR_GREY PLASTER WHITEWASH_LIGHT WHITEWASH_DARK SILICATE "
       "SILICATE_DARK SILICATE_LIGHT GAS_BOTTLE_GREEN GUARD_GREEN GUARD_GREEN_DARK LAMPERIA_GREEN LAMPERIA_LINE "
       "OIL_GREEN_DARK OIL_GREEN_LIGHT PAINT_GREEN_FADED SOOT TAR CINDER RUST RUST_BRIGHT DIRT WOOD WOOD_DARK MUD "
       "TILE_GREEN_GREY FLOOR_DARK WOOL_DARK FENCE_GREY").split()


def canvas(w, h, len_m, seed, scale=4):
    """Start a new picture of w x h px, len_m metres wide: every helper below draws on the picture started last."""
    global W, H, S, LEN_M, PPM, HIGH_M, rng, UU, YY, EDGE_N
    W, H, S, LEN_M = w, h, scale, len_m
    PPM = W * S / LEN_M
    HIGH_M = H * S / PPM
    rng = np.random.default_rng(seed)
    UU, YY = np.meshgrid((np.arange(W * S) + 0.5) / PPM, HIGH_M - (np.arange(H * S) + 0.5) / PPM)
    EDGE_N = noise(0.12, 0.12, 3)


def palette():
    src = open(os.path.join(HERE, "..", "scripts", "palette.gd"), encoding="utf8").read()
    return {n: np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)]) / 255
            for n, h in re.findall(r'const (\w+) := Color\("#([0-9a-f]{6})"\)', src)}


PAL = palette()


def load(root, rel):
    return np.asarray(ImageOps.exif_transpose(Image.open(os.path.join(root, rel))).convert("RGB"), float) / 255


def lum(a):
    return a @ np.array([0.299, 0.587, 0.114])


def resize(a, w, h, how=Image.BICUBIC):
    if a.ndim == 3:
        return np.dstack([resize(a[..., i], w, h, how) for i in range(3)])
    return np.asarray(Image.fromarray(a.astype(np.float32)).resize((max(1, int(w)), max(1, int(h))), how), float)


def blur(a, r):
    r = max(1, int(r))
    for _ in range(2):
        for ax in (0, 1):
            pad = [(0, 0), (0, 0)]
            pad[ax] = (r + 1, r)
            c = np.cumsum(np.pad(a, pad, "edge"), ax)
            n = a.shape[ax]
            a = (np.take(c, np.arange(2 * r + 1, 2 * r + 1 + n), ax) - np.take(c, np.arange(n), ax)) / (2 * r + 1)
    return a


def ss(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0), 0, 1)
    return t * t * (3 - 2 * t)


def noise(cu, cy, octaves=1):
    """Smooth noise 0..1; cu, cy = cell size in metres."""
    out, amp, tot = 0, 1.0, 0
    for o in range(octaves):
        a, b = max(cu / 2 ** o * PPM, 2), max(cy / 2 ** o * PPM, 2)
        g = rng.random((int(H * S / b) + 4, int(W * S / a) + 4))
        out = out + amp * resize(g, g.shape[1] * a, g.shape[0] * b)[int(b):, int(a):][:H * S, :W * S]
        tot, amp = tot + amp, amp * 0.55
    return np.clip(out / tot, 0, 1)


def detail(l, r):
    """The photo's own light taken out: brightness against its surroundings, about -0.3 .. 0.3."""
    lo = blur(l, r)
    return (l - lo) / np.maximum(lo, 0.08)


def put(field, src, u0, y_top, width_m, flip=False, how=np.maximum, edge=0.18):
    """Lay one photo field on the wall once; its border dissolves in noise, so no straight cut shows."""
    w = int(width_m * PPM)
    h = int(src.shape[0] * w / src.shape[1])
    s = resize(src[:, ::-1] if flip else src, w, h)
    x0, y0 = int(u0 * PPM), int((HIGH_M - y_top) * PPM)
    xa, ya, xb, yb = max(x0, 0), max(y0, 0), min(x0 + w, W * S), min(y0 + h, H * S)
    if xb <= xa or yb <= ya:
        return field
    s = s[ya - y0:yb - y0, xa - x0:xb - x0]
    uu, yy = UU[ya:yb, xa:xb], YY[ya:yb, xa:xb]
    d = np.minimum(np.minimum(uu - u0, u0 + width_m - uu), np.minimum(y_top - yy, yy - (y_top - h / PPM)))
    fade = ss(0, edge, d - EDGE_N[ya:yb, xa:xb] * edge)
    field[ya:yb, xa:xb] = how(field[ya:yb, xa:xb], s * fade) if how is not None else field[ya:yb, xa:xb] * (1 - fade) + s * fade
    return field


def mix(a, colour, t):
    c = np.array(PAL[colour]) if isinstance(colour, str) else colour
    return a * (1 - t[..., None]) + c * t[..., None]


def shift(a, dy, dx):
    return np.roll(np.roll(a, dy, 0), dx, 1)


def polyline(points, jitter, width, seed):
    """A crack: a line through (u, y) points that wanders, with a thinner branch now and then. 0..1 picture."""
    r = np.random.default_rng(seed)
    im = Image.new("L", (W * S, H * S), 0)
    d = ImageDraw.Draw(im)
    p = []
    for (a, b), (c, e) in zip(points, points[1:]):
        n = max(2, int(np.hypot(c - a, e - b) / 0.045))
        p += [(a + (c - a) * i / n + r.normal(0, jitter), b + (e - b) * i / n + r.normal(0, jitter)) for i in range(n)]
    p.append(points[-1])
    px = [(u * PPM, (HIGH_M - y) * PPM) for u, y in p]
    for i in range(len(px) - 1):
        d.line([px[i], px[i + 1]], fill=255, width=max(2, int(width * PPM * r.uniform(0.45, 1.25) * (1 - 0.55 * i / len(px)))))
        if r.random() < 0.09:
            q, ang = px[i], r.uniform(0, 6.28)
            for _ in range(r.integers(2, 6)):
                ang += r.normal(0, 0.5)
                q2 = (q[0] + np.cos(ang) * 0.05 * PPM, q[1] + np.sin(ang) * 0.05 * PPM)
                d.line([q, q2], fill=190, width=3)
                q = q2
    return np.asarray(im, float) / 255


def strokes(lines, width):
    im = Image.new("L", (W * S, H * S), 0)
    d = ImageDraw.Draw(im)
    for ln in lines:
        d.line([(u * PPM, (HIGH_M - y) * PPM) for u, y in ln], fill=255, width=int(width * PPM), joint="curve")
    return np.asarray(im, float) / 255


def oklab(a):
    c = np.where(a <= 0.04045, a / 12.92, ((np.maximum(a, 0) + 0.055) / 1.055) ** 2.4)
    lms = c @ np.array([[0.4122214708, 0.2119034982, 0.0883024619], [0.5363325363, 0.6806995451, 0.2817188376],
                        [0.0514459929, 0.1073969566, 0.6299787005]])
    return np.cbrt(lms) @ np.array([[0.2104542553, 1.9779984951, 0.0259040371], [0.7936177850, -2.4285922050, 0.7827717662],
                                    [-0.0040720468, 0.4505937099, -0.8086757660]])


def palette_cut(a, use=None, dither=DITHER):
    use = use or USE
    cols = np.array([PAL[n] for n in use])
    b = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) / 15 - 0.5
    lab = oklab(np.clip(a, 0, 1))
    lab[..., 0] += np.tile(b, (H // 4 + 1, W // 4 + 1))[:H, :W] * 2 * dither
    flat, d = lab.reshape(-1, 3), np.empty((W * H, len(cols)))
    for i, c in enumerate(oklab(cols)):
        d[:, i] = ((flat - c) ** 2 * np.array([1, 2.0, 2.0])).sum(1)
    best, chosen = np.full(len(d), 9.0), []
    for _ in range(min(MAX_COLOURS, len(use))):
        i = int(np.argmin(np.minimum(d, best[:, None]).sum(0)))
        if i in chosen:
            break
        chosen.append(i)
        best = np.minimum(best, d[:, i])
    pick = np.array(chosen)[np.argmin(d[:, chosen], 1)]
    used = [use[i] for i in np.unique(pick)]
    return (cols[pick].reshape(H, W, 3) * 255 + 0.5).astype(np.uint8), used


def paint(root):
    canvas(512, 176, 7.0, 659)
    z = np.zeros((H * S, W * S))
    room = load(root, "own/zntk-11-pokoj-zielone-sciany.jpg")
    green = room[..., 1] - (room[..., 0] + room[..., 2]) / 2
    peel_a = 1 - ss(0.05, 0.11, green[340:900, 1392:1632])     # between the machine and the pipes
    peel_b = 1 - ss(0.05, 0.11, green[330:980, 1716:1944])     # right of the pipes
    ov = load(root, "own/zntk-08-czerwony-piasek-pokoj.jpg")
    ww = detail(lum(ov), 130)
    white_1, white_2 = ww[5:270, 260:1490], ww[150:420, 300:1480]
    fallen = load(root, "cc0/worn_plaster_wall.jpg")
    fl = lum(fallen)
    warm = blur(fallen[..., 0] - fallen[..., 2], 2)
    fall = ss(0.085, 0.13, warm)
    fall[:, 640:760] = 0                                       # the wooden post in that photo
    oil = lum(load(root, "cc0/peeling_painted_wall.jpg"))
    oil_d = detail(oil, 25)
    red = load(root, "cc0/peeling_painted_wall.jpg")
    oil_peel = 1 - ss(0.08, 0.16, red[..., 0] - red[..., 1])
    mould = detail(lum(load(root, "cc0/worn_mossy_plasterwall.jpg")), 90)
    cement = detail(lum(load(root, "cc0/plastered_wall_04.jpg")), 60)
    fdet = detail(fl, 60)

    # --- brightness detail of each layer, laid over the whole wall
    dw = put(z.copy(), white_1, -0.15, 2.55, 3.9, how=None)
    dw = put(dw, white_2, 3.35, 2.5, 3.9, flip=True, how=None, edge=0.4)
    dc = put(z.copy(), fdet, -0.1, 2.5, 2.5, how=None)
    dc = put(dc, fdet[::-1], 2.2, 2.6, 2.7, how=None, edge=0.4)
    dc = put(dc, fdet, 4.6, 2.7, 2.9, flip=True, how=None, edge=0.4)
    do = put(z.copy(), oil_d, -0.2, 1.75, 2.3, how=None)
    do = put(do, oil_d[::-1], 1.9, 1.8, 2.6, flip=True, how=None, edge=0.4)
    do = put(do, oil_d, 4.25, 2.1, 2.95, flip=True, how=None, edge=0.4)
    dm = put(z.copy(), mould, 4.3, 2.5, 2.9, how=None, edge=0.5)
    dm = put(dm, mould, -0.4, 1.2, 2.4, flip=True, how=None, edge=0.5)
    dm = put(dm, mould[::-1], 1.7, 1.3, 2.9, how=None, edge=0.5)

    big, mid, fine = noise(1.3, 0.9, 3), noise(0.35, 0.3, 3), noise(0.03, 0.03, 2)
    down = noise(0.05, 0.9, 2)                                 # vertical runs

    # --- bare cement under everything
    bare = mix(np.broadcast_to(PAL["CONCRETE_DARK"], (H * S, W * S, 3)).copy(), "CONCRETE", ss(0.3, 0.75, mid))
    bare = bare * (1 + 0.9 * dc + 0.25 * (fine - 0.5))[..., None]
    # --- the older coat: pale putty and distemper, seen where only the green paint came off
    putty = mix(np.broadcast_to(PAL["SILICATE"], (H * S, W * S, 3)).copy(), "WHITEWASH_DARK", ss(0.35, 0.7, big))
    putty = putty * (1 + 0.5 * dw + 0.16 * (fine - 0.5))[..., None]
    # --- whitewash
    white = mix(np.broadcast_to(PAL["PLASTER"], (H * S, W * S, 3)).copy(), "WHITEWASH_DARK", ss(0.42, 0.8, big) * 0.8)
    white = mix(white, "WHITEWASH_LIGHT", ss(0.55, 0.85, mid) * 0.35)
    white = white * (1 + 1.25 * dw - 0.07 * ss(0.5, 0.9, down) + 0.08 * (fine - 0.5))[..., None]
    stain_n = noise(0.7, 0.45, 3) + 0.25 * ss(1.9, 2.4, YY) + 0.1 * ss(4.5, 7.0, UU)
    white = mix(white, "WOOL_DARK", ss(0.62, 0.72, stain_n) * 0.34)
    white = mix(white, "WOOD", np.exp(-((stain_n - 0.63) / 0.016) ** 2) * 0.32 * ss(0.5, 0.68, mid))
    # --- oil paint, two repaintings that never matched
    second = ss(0.47, 0.5, big * 0.6 + mid * 0.25 + 0.15 * ss(2.5, 5.0, UU))
    oilp = mix(np.broadcast_to(PAL["LAMPERIA_GREEN"], (H * S, W * S, 3)).copy(), "PAINT_GREEN_FADED", 0.22 + ss(0.4, 0.8, mid) * 0.4)
    oilp = mix(oilp, "GAS_BOTTLE_GREEN", 0.3 + second * 0.5)
    oilp = oilp * (1.06 + 1.5 * do + 0.16 * (down - 0.5) + 0.08 * (fine - 0.5))[..., None]

    # --- where the green ends: a hand-held brush, no ruler; sags, two bites and a few runs
    top = 1.45 + 0.05 * (noise(0.9, 9)[0] - 0.5) + 0.05 * (noise(0.16, 9)[0] - 0.5) + 0.03 * (noise(0.03, 9)[0] - 0.5)
    top = top - 0.045 * ss(4.2, 6.8, UU[0])
    has_green = (YY < top[None, :]).astype(float)
    line = ((YY < top + 0.008) & (YY > top - 0.03 - 0.02 * mid) & (mid > 0.36)).astype(float)

    # --- what fell off: real shapes from the photos, each used once per spot, turned and scaled differently
    peel = z.copy()
    for src, u, y, w, f in ((peel_a, 0.0, 1.30, 0.62, False), (peel_b, 1.32, 1.36, 0.52, True), (peel_a, 2.62, 1.22, 0.66, True),
                            (peel_b, 3.35, 1.28, 0.60, False), (peel_a, 5.55, 1.38, 0.74, False), (peel_b, 6.25, 1.10, 0.66, True)):
        peel = put(peel, src, u, y, w, flip=f, edge=0.07)
    peel = put(peel, oil_peel, 0.35, 1.7, 1.9, flip=True, edge=0.1)
    peel = put(peel, oil_peel, 4.1, 1.45, 1.8, edge=0.1)
    # low down the damp lifts it everywhere, most of all in the north corner
    damp_h = 0.16 + 0.17 * noise(0.8, 9, 2)[0] + 0.5 * ss(5.4, 7.0, UU[0]) ** 1.5 + 0.10 * ss(0.6, 0.0, UU[0])
    rag = noise(0.2, 0.13, 4)
    peel = np.maximum(peel, ss(0.47, 0.5, rag * 0.75 + 0.42 * (1 - ss(0, 1.0, YY / damp_h[None, :])) + 0.06))
    # (most paint still holds: without this the dado breaks into even patches and reads as camouflage)
    calm = noise(1.15, 0.6, 2) - 0.17 * ss(0.35, 1.0, YY) * (YY < top + 0.02)
    peel = ((peel > 0.5) & ((calm > 0.42) | (YY < damp_h[None, :] * 0.9))).astype(float)
    fallen_m = z.copy()                                        # plaster gone to the cement
    fallen_m = put(fallen_m, fall, -0.25, 1.2, 1.9, edge=0.1)
    fallen_m = put(fallen_m, fall[::-1], 4.9, 2.62, 2.5, flip=True, edge=0.1)
    fallen_m = put(fallen_m, fall[:620], 2.3, 2.62, 1.9, flip=True, edge=0.1)
    keep = ss(0.40, 0.46, noise(0.6, 0.5, 2))
    fallen_m = fallen_m * np.where(YY > top + 0.05, keep, 1)
    fallen_m = np.maximum(fallen_m, ss(0.5, 0.53, rag * 0.8 + 0.4 * (1 - ss(0, 0.55, YY / damp_h[None, :]))))
    chalk_spot = (np.abs(UU - 1.70) < 0.27) & (np.abs(YY - 1.58) < 0.13)   # the number stays readable
    fallen_m = ((fallen_m > 0.5) & ~chalk_spot & ((calm > 0.5) | (YY < damp_h[None, :] * 0.6))).astype(float)

    col = white * (1 - has_green[..., None]) + oilp * has_green[..., None]
    col = mix(col, "LAMPERIA_LINE", line * 0.75)
    gone = np.where(YY < top, peel, 0)
    col = mix(col, putty, gone)
    col = mix(col, bare, fallen_m)
    # the lip of every flake: a pale curled edge above, its shadow under it (1 final px each)
    px = S
    for m, light, dark in ((gone, 0.18, 0.5), (fallen_m, 0.25, 0.62)):
        col = mix(col, "WHITEWASH_LIGHT", np.clip(shift(m, -px, 0) - m, 0, 1) * light * ss(0.4, 0.6, mid))
        col = mix(col, "TAR", np.clip(m - shift(m, px, px // 2), 0, 1) * dark)

    # --- cracks, starting at the window corners like real settling cracks
    crack = np.zeros_like(z)
    for i, (pts, w) in enumerate((([(3.0, 1.75), (2.86, 1.45), (2.95, 1.1), (2.74, 0.7), (2.8, 0.3), (2.7, 0.0)], 0.016),
                                  ([(4.0, 2.2), (4.5, 2.27), (5.1, 2.13), (5.8, 2.17), (6.4, 1.98), (7.0, 2.03)], 0.018),
                                  ([(1.3, 1.75), (1.5, 1.55), (1.62, 1.2), (1.58, 0.9)], 0.012),
                                  ([(0.3, 2.2), (0.14, 2.3), (0.0, 2.36)], 0.012))):
        crack = np.maximum(crack, polyline(pts, 0.011, w, 40 + i))
    col = mix(col, "WHITEWASH_LIGHT", np.clip(shift(crack, px, px // 2) - crack, 0, 1) * 0.3)
    col = mix(col, "SOOT", crack * 0.92)

    # --- damp: a dark wet foot with a tide line, black mould creeping up the north corner
    tide = damp_h[None, :] * 1.45 + 0.12 * (mid - 0.5)
    wet = 1 - ss(0.55, 1.0, YY / tide)
    col = col * (1 - np.array([0.30, 0.27, 0.28]) * wet[..., None])
    salt = np.exp(-((YY / tide - 1.04) / 0.05) ** 2) * ss(0.35, 0.6, mid)
    col = mix(col, "WHITEWASH_LIGHT", salt * 0.35)
    corner = ss(5.3, 7.0, UU + 0.8 * (big - 0.5)) * (0.45 + 0.55 * (1 - ss(0.5, 2.0, YY)))
    corner = np.maximum(corner, 0.6 * ss(0.5, 0.0, UU + 0.3 * (mid - 0.5)) * (1 - ss(0.2, 1.3, YY)))
    col = col * (1 - np.array([0.22, 0.19, 0.24]) * corner[..., None])
    spots = ss(0.12, 0.3, -dm) * np.clip(corner * 1.2 + wet * 0.55, 0, 1)
    col = mix(col, "SOOT", spots * 0.75)

    # --- water that ran in at the slot windows; rust from the bars
    for k, (a, b) in enumerate(WINDOWS):
        r = np.random.default_rng(70 + k)
        under = ss(a - 0.12, a + 0.05, UU) * ss(b + 0.12, b - 0.05, UU)
        sheet = under * ss(0.45, 0.75, noise(0.06, 2.0, 2)) * ss(0.7 + 0.6 * noise(0.12, 9)[0], 1.75, YY) * (YY < 1.76)
        col = mix(col, "CINDER", sheet * 0.35)
        pool = under * ss(1.30, 1.76, YY + 0.35 * (mid - 0.5) + 0.15 * (down - 0.5)) * (YY < 1.77)
        col = mix(col, "WOOD", pool * 0.5)
        for _ in range(11):
            u0 = r.choice([a + 0.03, b - 0.04, r.uniform(a, b), r.uniform(a, b)]) + r.normal(0, 0.02)
            ln, wd = r.uniform(0.2, 1.25), r.uniform(0.007, 0.022)
            wob = u0 + 0.10 * (noise(9, 0.4)[:, :1] - 0.5) + 0.03 * (noise(9, 0.07)[:, :1] - 0.5)
            t = (1.76 - YY) / ln
            s = ss(1.0, 0.5, np.abs(UU - wob) / (wd * (1.5 - np.clip(t, 0, 1)) * (0.6 + 0.8 * noise(9, 0.12)[:, :1]))) * (t > 0) * (1 - ss(0.35, 1, t + 0.35 * (mid - 0.5)))
            col = mix(col, ("RUST", "RUST_BRIGHT", "WOOD_DARK", "SOOT")[r.integers(0, 4)], s * r.uniform(0.5, 0.85))

    # --- soot: rises from the stove's back, fans out under the ceiling, thickest where the flue meets the wall
    lean = FLUE_U + 0.10 * (YY - 1.2)
    fan = 0.16 + 0.75 * np.clip((YY - 0.9) / 1.5, 0, 1) ** 1.6
    d = np.abs(UU - lean + 0.22 * (big - 0.5)) / fan
    soot = (1 - ss(0.25, 1.35, d + 0.9 * (mid - 0.5) + 0.35 * (EDGE_N - 0.5))) * ss(0.7, 2.1, YY + 0.4 * (mid - 0.5))
    ceil_s = ss(2.05, 2.42, YY + 0.22 * (mid - 0.5)) * (1 - ss(0.6, 2.4, np.abs(UU - FLUE_U)))
    soot = np.clip(np.maximum(soot * 0.86, ceil_s * 0.7) * (0.88 + 0.24 * down), 0, 0.88)
    col = mix(col, "SOOT", soot)
    scorch = np.exp(-(((UU - 2.27) / 0.42) ** 2 + ((YY - 0.75) / 0.36) ** 2)) * (0.55 + 0.6 * (mid - 0.3))
    col = mix(col, "WOOD_DARK", np.clip(scorch, 0, 1) * 0.55)

    # --- hands: greasy dark band where people sit on the bed and pass the anvil; scratches; tally; a flat number
    grease = np.exp(-((YY - 0.85) / 0.2) ** 2) * ss(5.9, 6.2, UU) * ss(6.9, 6.6, UU) * ss(0.35, 0.7, mid)
    grease = np.maximum(grease, np.exp(-((YY - 1.15) / 0.16) ** 2) * ss(2.7, 2.9, UU) * ss(3.7, 3.4, UU) * ss(0.4, 0.7, mid))
    col = mix(col, "MUD", grease * 0.35)
    r = np.random.default_rng(5)
    tally, u = [], 5.98
    for g in range(3):
        n = 4 if g < 2 else 2
        for i in range(n):
            tally.append([(u + i * 0.036 + r.normal(0, 0.005), 1.24 + r.normal(0, 0.01)), (u + i * 0.036 + r.normal(0, 0.007), 1.10 + r.normal(0, 0.012))])
        if n == 4:
            tally.append([(u - 0.03, 1.13 + r.normal(0, 0.01)), (u + 0.14, 1.215 + r.normal(0, 0.01))])
        u += 0.21
    col = mix(col, "WHITEWASH_LIGHT", strokes(tally, 0.014) * (0.55 + 0.4 * (fine > 0.4)))
    scr = [[(u0, y0), (u0 + r.uniform(-0.25, 0.25), y0 + r.uniform(-0.07, 0.05))]
           for u0, y0 in zip(r.uniform(0.1, 6.9, 16), r.uniform(0.35, 1.35, 16))]
    col = mix(col, "TILE_GREEN_GREY", strokes(scr, 0.008) * 0.55)
    # "кв 37" by hand in charcoal, right of window 2: whose storage cage this once was
    cu, cy, k = 1.50, 1.50, 0.15
    glyphs = [[(0, 0.75), (0.02, 0)], [(0.4, 0.72), (0.04, 0.36), (0.45, -0.03)],
              [(0.65, 0.7), (0.66, 0.0), (0.95, 0.03), (1.0, 0.25), (0.68, 0.36), (0.95, 0.45), (0.92, 0.66), (0.65, 0.7)],
              [(1.45, 0.98), (1.85, 1.02), (1.6, 0.6), (1.9, 0.38), (1.8, 0.02), (1.42, 0.05)],
              [(2.1, 1.0), (2.62, 1.06), (2.28, -0.08)], [(2.2, 0.5), (2.55, 0.55)]]
    chalk = strokes([[(cu + x * k, cy + y * k + x * 0.008) for x, y in g] for g in glyphs], 0.016)
    col = mix(col, "TAR", chalk * (0.45 + 0.5 * (fine > 0.42)))
    return col


def finish(col, lift=1.0, use=None):
    """Shrink to the final pixels, sharpen a little, cut to palette colours."""
    small = resize(np.clip(col, 0, 1), W, H, Image.BOX)
    small = small * lift                                       # the den is dark: a little lift, or the stove light shows nothing
    l = lum(small)
    small = np.clip(small * (1 + 0.55 * (l - blur(l, 1)) / np.maximum(l, 0.1))[..., None], 0, 1)
    return palette_cut(small, use)


def save(out, path):
    im = Image.fromarray(out)
    im.quantize(256, dither=0).save(path, optimize=True)
    n = len(np.unique(np.asarray(Image.open(path).convert("RGB")).reshape(-1, 3), axis=0))
    print("CELLAR WALL OK: %s %dx%d px, %d colours, %d bytes, mean brightness %.2f" % (os.path.basename(path), im.width, im.height, n, os.path.getsize(path), lum(out / 255.0).mean()))
    return im


def main():
    out, used = finish(paint(sys.argv[1]), 1.10)
    # The rust runs under the windows are brown, not orange-red: under the stove light that read as blood.
    red = (np.array([PAL["RUST_BRIGHT"]]) * 255 + 0.5).astype(np.uint8)
    out[(out == red).all(2)] = (PAL["WOOD"] * 255 + 0.5).astype(np.uint8)
    im = save(out, OUT)
    print(" ".join(used))
    if len(sys.argv) > 2:
        im.resize((W * 4, H * 4), Image.NEAREST).save(sys.argv[2])


if __name__ == "__main__":
    main()
