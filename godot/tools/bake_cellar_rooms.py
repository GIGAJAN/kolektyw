#!/usr/bin/env python3
"""Bakes the other cellar surfaces (#659): walls, floors and ceilings as whole pictures, in the style of the den's west wall.

  python godot/tools/bake_cellar_rooms.py <photo folder> [<preview folder>] [<picture> ...]     (needs Pillow + numpy)

Writes godot/materials/cellar/<picture>.png and the materials (.tres) that lay them on the boxes of data/cellar/layout.json.
<photo folder>: see bake_cellar_wall.py (own/ and cc0/). RAW PHOTOS NEVER GO INTO THIS PUBLIC REPO. More CC0 photos from
Poly Haven (https://polyhaven.com/a/<name>, 1K colour maps): concrete_wall_007, concrete_layers_02 = board-marked concrete,
painted_brick = chipped paint on brick, garage_floor, damaged_concrete_floor, dirty_concrete, concrete_floor_damaged_01 = screed.
A room's walls are one long strip, left to right as you turn round in it, so stains run on round the corners.
"""
import os, sys
sys.dont_write_bytecode = True
import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import bake_cellar_wall as cw                      # noqa: E402  (its canvas() sets UU, YY, PPM... for all helpers)
from bake_cellar_wall import PAL, blur, detail, load, lum, mix, noise, polyline, put, resize, shift, ss, strokes  # noqa: E402

OUT_DIR = os.path.join(HERE, "..", "materials", "cellar")
PPM = 512 / 7.0                                    # final px per metre of every wall, as on the west wall
PLAN_PPM = 48.0                                    # floors and ceilings
GREENS = cw.USE
GREY = ("CONCRETE CONCRETE_DARK CONCRETE_LIGHT MORTAR_DARK MORTAR_GREY WHITEWASH_LIGHT WHITEWASH_DARK SILICATE SILICATE_DARK "
        "SILICATE_LIGHT SOOT TAR CINDER RUST DIRT WOOD WOOD_DARK MUD FLOOR_DARK WOOL_DARK FENCE_GREY OXIDE_RED COAL "
        "PLASTER DITCH_WATER CONCRETE_MOSSY").split()
BLUES = GREY + "GUARD_OLD_COAT GUARD_OLD_COAT_DARK GUARD_OLD_CAP_CROWN GUARD_OLD_CAP_TOP PHONE_GREY TILE_GREEN_GREY".split()
BRICKS = GREY + "BRICK BRICK_RED BRICK_DARK BRICK_SOOT".split()


# ---------------------------------------------------------------- photos

class Photos:
    def __init__(self, root):
        room = load(root, "own/zntk-11-pokoj-zielone-sciany.jpg")
        green = room[..., 1] - (room[..., 0] + room[..., 2]) / 2
        self.peel = [1 - ss(0.05, 0.11, green[340:900, 1392:1632]), 1 - ss(0.05, 0.11, green[330:980, 1716:1944])]
        ov = detail(lum(load(root, "own/zntk-08-czerwony-piasek-pokoj.jpg")), 130)
        self.white = [(ov[5:270, 260:1490], 3.9), (ov[150:420, 300:1480], 3.9)]
        fallen = load(root, "cc0/worn_plaster_wall.jpg")
        fall = ss(0.085, 0.13, blur(fallen[..., 0] - fallen[..., 2], 2))
        self.fall = [fall[:, :630], fall[:520, 60:640], fall[480:, :620], fall[:, 770:]]
        self.bare = [(detail(lum(fallen), 60)[:, :630], 1.15)]
        red = load(root, "cc0/peeling_painted_wall.jpg")
        self.oil = [(detail(lum(red), 25), 2.3)]
        self.oil_peel = 1 - ss(0.08, 0.16, red[..., 0] - red[..., 1])
        one = lambda n, r, m: [(detail(lum(load(root, "cc0/%s.jpg" % n)), r), m)]
        self.mould = one("worn_mossy_plasterwall", 90, 2.6)
        self.boards = one("concrete_wall_007", 70, 2.3) + one("concrete_layers_02", 90, 2.2)
        self.chips = one("painted_brick", 60, 2.0)
        self.screed = one("garage_floor", 80, 2.4) + one("damaged_concrete_floor", 90, 2.6) + one("dirty_concrete", 80, 3.0)
        self.patches = one("concrete_floor_damaged_01", 200, 5.0)


def quilt(srcs, cell=1.5, turn=False):
    """One photo detail over the whole picture without a repeat: random cut-outs, turned and scaled, melting into each other."""
    out = np.zeros_like(cw.UU)
    r = cw.rng
    for y in np.arange(cw.HIGH_M + cell * 0.6, -cell * 0.2, -cell * 0.8):
        for u in np.arange(-cell * 0.5, cw.LEN_M, cell * 0.85):
            src, m = srcs[r.integers(len(srcs))]
            k = src.shape[1] / m * r.uniform(0.85, 1.15)       # photo px per metre
            w = int(min(cell * 1.6 * k, src.shape[1] * 0.95))
            h = int(min(cell * 1.6 * k, src.shape[0] * 0.95))
            x0, y0 = r.integers(0, src.shape[1] - w), r.integers(0, src.shape[0] - h)
            s = src[y0:y0 + h, x0:x0 + w]
            if r.random() < 0.5:
                s = s[::-1]
            if turn and r.random() < 0.5:
                s = s.T
            out = put(out, s, u + r.normal(0, 0.12), y + r.normal(0, 0.12), s.shape[1] / k, flip=bool(r.random() < 0.5), how=None, edge=0.35)
    return out


def flat(name):
    return np.broadcast_to(PAL[name], cw.UU.shape + (3,)).copy()


def lip(col, m, light, dark, mid):
    """Edge of a fallen patch: pale curled rim above, shadow below."""
    px = cw.S
    col = mix(col, "WHITEWASH_LIGHT", np.clip(shift(m, -px, 0) - m, 0, 1) * light * ss(0.4, 0.6, mid))
    return mix(col, "TAR", np.clip(m - shift(m, px, px // 2), 0, 1) * dark)


def curve(pairs):
    """A value along the wall from (u, value) pairs."""
    us, vs = zip(*pairs)
    return np.interp(cw.UU[0], us, vs)


# ---------------------------------------------------------------- hand lettering: strokes on a 1 x 1.4 letter cell

LETTERS = {
    "0": [[(.5, 1.4), (.1, 1.1), (.1, .3), (.5, 0), (.9, .3), (.9, 1.1), (.5, 1.4)]], "1": [[(.2, 1.1), (.55, 1.4), (.55, 0)]],
    "2": [[(.1, 1.1), (.45, 1.4), (.85, 1.1), (.1, 0), (.95, .03)]], "3": [[(.1, 1.35), (.85, 1.4), (.4, .8), (.9, .5), (.6, 0), (.1, .1)]],
    "4": [[(.7, 0), (.7, 1.4), (.05, .45), (.95, .45)]], "5": [[(.85, 1.4), (.2, 1.4), (.15, .8), (.7, .85), (.9, .4), (.55, 0), (.1, .1)]],
    "6": [[(.8, 1.4), (.25, .8), (.1, .35), (.5, 0), (.9, .35), (.55, .75), (.15, .5)]], "7": [[(.1, 1.4), (.9, 1.4), (.4, 0)]],
    "8": [[(.5, .75), (.15, 1.1), (.5, 1.4), (.85, 1.1), (.5, .75), (.1, .35), (.5, 0), (.9, .35), (.5, .75)]],
    "9": [[(.85, .95), (.45, .7), (.1, 1.05), (.5, 1.4), (.9, 1.05), (.7, 0)]], "-": [[(.15, .65), (.8, .7)]], ".": [[(.3, 0), (.42, .06)]],
    "Э": [[(.1, 1.25), (.5, 1.4), (.9, 1.0), (.9, .4), (.5, 0), (.1, .15)], [(.35, .7), (.9, .7)]],
    "Л": [[(.05, 0), (.25, .2), (.35, 1.4), (.9, 1.4), (.9, 0)]], "Щ": [[(.05, 1.4), (.05, 0), (.95, 0), (1.05, -.25)], [(.45, 1.4), (.45, 0)], [(.85, 1.4), (.85, 0)]],
    "И": [[(.1, 1.4), (.1, 0), (.9, 1.4), (.9, 0)]], "Т": [[(.05, 1.4), (.95, 1.4)], [(.5, 1.4), (.5, 0)]],
    "К": [[(.1, 1.4), (.1, 0)], [(.85, 1.4), (.12, .7), (.9, 0)]], "В": [[(.1, 0), (.1, 1.4), (.65, 1.35), (.7, .85), (.12, .75), (.8, .6), (.8, .1), (.1, 0)]],
    "Ж": [[(.5, 1.4), (.5, 0)], [(.05, 1.4), (.5, .7), (.05, 0)], [(.95, 1.4), (.5, .7), (.95, 0)]],
    "Е": [[(.85, 1.4), (.1, 1.4), (.1, 0), (.9, 0)], [(.1, .72), (.7, .72)]], "О": [[(.5, 1.4), (.1, 1.0), (.1, .4), (.5, 0), (.9, .4), (.9, 1.0), (.5, 1.4)]],
    "Н": [[(.1, 1.4), (.1, 0)], [(.9, 1.4), (.9, 0)], [(.1, .7), (.9, .7)]], "Р": [[(.1, 0), (.1, 1.4), (.75, 1.35), (.85, 1.0), (.65, .7), (.1, .65)]],
    "С": [[(.9, 1.2), (.5, 1.4), (.1, 1.0), (.1, .4), (.5, 0), (.9, .2)]], "У": [[(.1, 1.4), (.5, .6)], [(.9, 1.4), (.35, 0), (.1, .05)]], "А": [[(.05, 0), (.5, 1.4), (.95, 0)], [(.22, .5), (.78, .5)]],
    "П": [[(.1, 0), (.1, 1.4), (.9, 1.4), (.9, 0)]], "З": [[(.1, 1.3), (.6, 1.4), (.8, 1.05), (.4, .75), (.9, .4), (.5, 0), (.1, .1)]],
    ">": [[(0, .7), (1.5, .7)], [(1.0, 1.1), (1.5, .7), (1.0, .3)]], " ": [],
}


def write(text, u, y, size, width, seed, stencil=False):
    """Text by hand (every stroke a bit off) or as a stencil (a bridge cut through each letter). 0..1 picture."""
    r = np.random.default_rng(seed)
    lines, x = [], 0.0
    tilt = r.normal(0, 0.02)
    j = 0.012 if stencil else 0.05
    cuts = np.ones_like(cw.UU)
    for ch in text:
        for ln in LETTERS[ch]:
            lines.append([(u + (x + a + r.normal(0, j)) * size, y + (b + r.normal(0, j)) * size + (x + a) * size * tilt) for a, b in ln])
        if stencil and ch not in " .->":
            cuts[(np.abs(cw.UU - (u + (x + 0.48) * size)) < size * 0.05) & (np.abs(cw.YY - y - size * 0.7) < size)] = 0
        x += 0.6 if ch in " ." else 1.28 + (0.6 if ch == ">" else 0)
    return strokes(lines, width) * cuts


# ---------------------------------------------------------------- dirt that every kind of wall shares

def runs(col, spots, mid, colours=("WOOD", "WOOD_DARK", "CINDER", "SOOT")):
    """Dirty water: (u0, u1, y it starts at, how many, longest m). Thin wandering lines, never a ruler."""
    for k, (a, b, y0, n, long_m) in enumerate(spots):
        r = np.random.default_rng(170 + k + int(a * 10))
        for _ in range(n):
            u0, ln, wd = r.uniform(a, b), r.uniform(0.15, 1) * long_m, r.uniform(0.006, 0.022)
            ia, ib = max(int((u0 - 0.2) * cw.PPM), 0), min(int((u0 + 0.2) * cw.PPM), cw.UU.shape[1])
            if ib - ia < 4:
                continue
            v = np.arange(cw.HIGH_M + 1, -1, -0.07)
            wob = np.interp(-cw.YY[:, :1], -v, np.cumsum(r.normal(0, 0.007, len(v)))) + u0
            t = (y0 - abs(r.normal(0, 0.07)) - cw.YY[:, ia:ib]) / ln
            thick = wd * (1.5 - np.clip(t, 0, 1)) * np.interp(-cw.YY[:, :1], -v, r.uniform(0.5, 1.4, len(v)))
            s = ss(1.0, 0.5, np.abs(cw.UU[:, ia:ib] - wob) / thick) * (t > 0) * (1 - ss(0.35, 1, t + 0.35 * (mid[:, ia:ib] - 0.5)))
            col[:, ia:ib] = mix(col[:, ia:ib], colours[r.integers(len(colours))], s * r.uniform(0.4, 0.8))
        pool = ss(a - 0.15, a + 0.1, cw.UU) * ss(b + 0.15, b - 0.1, cw.UU) * ss(y0 + 0.02, y0 - 0.2, cw.YY + 0.5 * (mid - 0.5)) * ss(y0 - 0.7 * long_m, y0 - 0.1, cw.YY + 0.5 * (mid - 0.5))
        col = mix(col, "CINDER", pool * 0.35)
    return col


def foot(col, damp_h, yr, mid, dm, corner, mouldy=0.75):
    """Rising damp: dark wet foot, a pale salt line at its edge, black mould in wet places."""
    tide = np.maximum(damp_h[None, :] * 1.45 * (0.55 + 0.9 * noise(0.6, 0.5, 4)) + 0.10 * (mid - 0.5), 0.03)
    wet = 1 - ss(0.55, 1.0, yr / tide)
    col = col * (1 - np.array([0.30, 0.27, 0.28]) * wet[..., None])
    col = mix(col, "WHITEWASH_LIGHT", np.exp(-((yr / tide - 1.04) / 0.05) ** 2) * ss(0.4, 0.65, mid) * 0.3)
    col = col * (1 - np.array([0.24, 0.20, 0.25]) * corner[..., None])
    return mix(col, "SOOT", ss(0.12, 0.3, -dm) * np.clip(corner * 1.1 + wet * 0.55, 0, 1) * mouldy)


def blobs(spots, mid):
    """Soft dirty patches (u, y, radius u, radius y, strength), broken up by noise."""
    m = np.zeros_like(cw.UU)
    for u, y, ru, ry, k in spots:
        m = np.maximum(m, k * ss(1.1, 0.0, np.hypot((cw.UU - u) / ru, (cw.YY - y) / ry) * 0.62 + 1.1 * (mid - 0.5)))
    return m


def cracks(col, spots, seed=0):
    m = np.zeros_like(cw.UU)
    for i, (pts, w) in enumerate(spots):
        m = np.maximum(m, polyline(pts, 0.011, w, seed + i))
    col = mix(col, "WHITEWASH_LIGHT", np.clip(shift(m, cw.S, cw.S // 2) - m, 0, 1) * 0.25)
    return mix(col, "SOOT", m * 0.9)


def scratches(col, n, y0, y1, colour, seed):
    r = np.random.default_rng(seed)
    ln = [[(u, y), (u + r.uniform(-0.25, 0.25), y + r.uniform(-0.07, 0.05))] for u, y in zip(r.uniform(0, cw.LEN_M, n), r.uniform(y0, y1, n))]
    return mix(col, colour, strokes(ln, 0.008) * 0.5)


# ---------------------------------------------------------------- the three kinds of wall

def oil_wall(ph, sp):
    """Oil-paint dado under whitewash, on plaster, on cement: the west wall's recipe with another story in `sp`."""
    UU, YY, S = cw.UU, cw.YY, cw.S
    r = cw.rng
    ground = curve(sp.get("ground", [(0, 0), (1, 0)]))           # the floor line (stairs climb)
    yr = YY - ground[None, :]
    big, mid, fine = noise(1.3, 0.9, 3), noise(0.35, 0.3, 3), noise(0.03, 0.03, 2)
    down = noise(0.05, 0.9, 2)
    dw, dc, do, dm = quilt(ph.white, 1.9), quilt(ph.bare, 0.9), quilt(ph.oil), quilt(ph.mould)

    bare = mix(flat("CONCRETE_DARK"), "CONCRETE", ss(0.3, 0.75, mid)) * (1 + 0.9 * dc + 0.25 * (fine - 0.5))[..., None]
    putty = mix(flat("SILICATE"), "WHITEWASH_DARK", ss(0.35, 0.7, big)) * (1 + 0.5 * dw + 0.16 * (fine - 0.5))[..., None]
    white = mix(flat("PLASTER"), "WHITEWASH_DARK", ss(0.42, 0.8, big) * 0.8)
    white = mix(white, "WHITEWASH_LIGHT", ss(0.55, 0.85, mid) * 0.35)
    white = white * (1 + 1.25 * dw - 0.07 * ss(0.5, 0.9, down) + 0.08 * (fine - 0.5))[..., None]
    stain = noise(0.7, 0.45, 3) + 0.2 * ss(cw.HIGH_M - 0.5, cw.HIGH_M, YY)
    white = mix(white, "WOOL_DARK", ss(0.62, 0.72, stain) * 0.34)
    white = mix(white, "WOOD", np.exp(-((stain - 0.63) / 0.016) ** 2) * 0.32 * ss(0.5, 0.68, mid))
    main, faded, second, edge = sp.get("paint", ("LAMPERIA_GREEN", "PAINT_GREEN_FADED", "GAS_BOTTLE_GREEN", "LAMPERIA_LINE"))
    oilp = mix(flat(main), faded, sp.get("faded", 0.22) + ss(0.4, 0.8, mid) * 0.4)
    oilp = mix(oilp, second, 0.3 + 0.5 * ss(0.47, 0.5, big * 0.6 + mid * 0.25 + 0.075))
    oilp = oilp * (1.06 + 1.5 * do + 0.16 * (down - 0.5) + 0.08 * (fine - 0.5))[..., None]

    top = curve(sp["top"]) + 0.05 * (noise(0.9, 9)[0] - 0.5) + 0.05 * (noise(0.16, 9)[0] - 0.5) + 0.03 * (noise(0.03, 9)[0] - 0.5)
    has = (YY < top[None, :])
    for a, b in sp.get("no_paint", []):                          # the paint simply stops here, a crooked upright edge
        has &= ~((UU > a + 0.04 * (noise(9, 0.2)[:, :1] - 0.5)) & (UU < b))
    line = ((YY < top + 0.008) & (YY > top - 0.03 - 0.02 * mid) & (mid > 0.36) & has).astype(float)

    damp_h = 0.16 + 0.17 * noise(0.8, 9, 2)[0] + curve(sp.get("damp", [(0, 0), (1, 0)]))
    calm = noise(1.15, 0.6, 2) - sp.get("hold", 0.17) * ss(0.35, 1.0, yr) * (YY < top + 0.02)
    peel, fallen = np.zeros_like(UU), np.zeros_like(UU)
    for u in np.arange(-0.3, cw.LEN_M, 0.75):
        src = (ph.peel + [ph.oil_peel])[r.integers(3)]
        w = r.uniform(0.5, 0.8) if src.shape[1] < 500 else 1.8
        peel = put(peel, src[::-1] if r.random() < 0.4 else src, u + r.uniform(-0.25, 0.25), r.uniform(1.0, 1.5) + np.interp(u, UU[0], ground), w, flip=bool(r.random() < 0.5), edge=0.08)
    for u in np.arange(-0.4, cw.LEN_M, 1.1):
        for y in (0.9, 2.0, 3.2):
            if y < cw.HIGH_M + 0.2:
                src = ph.fall[r.integers(4)]
                fallen = put(fallen, src[::-1] if r.random() < 0.5 else src, u + r.uniform(-0.3, 0.3), y + r.uniform(0, 0.7), src.shape[1] / 560 * r.uniform(0.85, 1.2), flip=bool(r.random() < 0.5), edge=0.1)
    rag, foot_t = noise(0.2, 0.13, 4), yr / damp_h[None, :]
    peel = np.maximum(peel, ss(0.47, 0.5, rag * 0.75 + 0.42 * (1 - ss(0, 1.0, foot_t)) + 0.06))
    peel = ((peel > 0.5) & ((calm > 0.42) | (yr < damp_h[None, :] * 0.9)) & has).astype(float)
    fallen = np.maximum(fallen, ss(0.5, 0.53, rag * 0.8 + 0.4 * (1 - ss(0, 0.55, foot_t))))
    fallen = (fallen > 0.5) & ((calm > 0.5 + sp.get("firm", 0.0)) | (yr < damp_h[None, :] * 0.6))
    for u0, u1, y0, y1 in sp.get("keep", []):
        fallen &= ~((UU > u0) & (UU < u1) & (YY > y0) & (YY < y1))
    fallen = fallen.astype(float)

    # where something hung for years: cleaner inside, a dirty outline, nail holes on top
    for u0, u1, y0, y1 in sp.get("ghosts", []):
        tilt = 0.012 * (UU - u0)
        d = np.minimum(np.minimum(UU - u0, u1 - UU), np.minimum(YY - y0 - tilt, y1 + tilt - YY)) + 0.02 * (mid - 0.5)
        inside = ss(-0.004, 0.006, d)[..., None]
        white = white * (1 + 0.07 * inside)
        oilp = oilp * (1 + 0.12 * inside)
        white = mix(white, "CINDER", ss(-0.10, -0.005, d) * (d < 0) * 0.35)
    col = np.where(has[..., None], oilp, white)
    col = mix(col, edge, line * 0.75)
    col = mix(col, putty, peel)
    col = mix(col, bare, fallen)
    col = lip(lip(col, peel, 0.18, 0.5, mid), fallen, 0.25, 0.62, mid)
    # a cable once ran here: a chiselled channel, crumbled edges, half filled with cement
    for pts in sp.get("channels", []):
        ch = strokes([pts], 0.045)
        ch = (blur(ch, 5) + 0.5 * (mid - 0.5) > 0.42).astype(float)
        col = mix(col, "PLASTER_GROOVE", ch * (0.55 + 0.35 * (fine > 0.45)))
        col = lip(col, ch, 0.35, 0.3, mid)
    col = cracks(col, sp.get("cracks", []), 300)
    corner = np.clip(curve(sp.get("corner", [(0, 0), (1, 0)]))[None, :] * (0.4 + 1.2 * big) * (0.45 + 0.55 * (1 - ss(0.5, 2.0, yr))), 0, 1)
    col = foot(col, damp_h, yr, mid, dm, corner)
    col = runs(col, sp.get("runs", []), mid)
    col = mix(col, "SOOT", np.clip(blobs(sp.get("soot", []), mid * 0.6 + 0.3), 0, 0.85))
    col = mix(col, "MUD", np.clip(blobs(sp.get("grease", []), mid), 0, 0.6))
    # shoes, brooms, furniture legs along the bottom
    kick = ss(0.32, 0.1, yr + 0.2 * (rag - 0.5)) * ss(0.45, 0.6, noise(0.12, 0.05, 2))
    col = mix(col, "TAR", kick * 0.3)
    col = scratches(col, int(cw.LEN_M * 3), 0.35, 1.35, "TILE_GREEN_GREY", 5)
    for m, colour, k in sp.get("marks", lambda: [])():
        col = mix(col, colour, m * (k * (0.6 + 0.4 * (fine > 0.42))))
    for u, y in sp.get("nails", []):
        d = np.hypot(UU - u, YY - y)
        col = mix(col, "TAR", (d < 0.011).astype(float))
        col = mix(col, "WOOD", ((np.abs(UU - u) < 0.008) & (YY < y) & (YY > y - 0.12)) * 0.5)
    return col


def finish_wall(col, sp, mid, big, fine, yr, dm):
    """Damp, cracks, water, soot, hands and lettering for the bare walls (concrete, brick)."""
    damp_h = 0.10 + 0.16 * noise(0.8, 9, 2)[0] + curve(sp.get("damp", [(0, 0), (1, 0)]))
    corner = np.clip(curve(sp.get("corner", [(0, 0), (1, 0)]))[None, :] * (0.35 + 1.3 * big) * (0.5 + 0.5 * (1 - ss(0.6, 2.2, yr))), 0, 1)
    col = cracks(col, sp.get("cracks", []), 500)
    for m, colour, k in sp.get("marks", lambda: [])():           # under the dirt: it was painted long ago
        col = mix(col, colour, m * (k * ss(0.12, 0.36, 0.6 * mid + 0.4 * fine)))
    col = foot(col, damp_h, yr, mid, dm, corner, 0.85)
    slime = ss(0.55, 0.8, noise(0.3, 0.5, 3) + 0.5 * corner - 0.25) * corner
    col = mix(col, "DITCH_WATER", slime * 0.45)
    col = runs(col, sp.get("runs", []), mid, sp.get("run_colours", ("WOOD", "WOOD_DARK", "CINDER", "SOOT", "RUST")))
    col = mix(col, "SOOT", np.clip(blobs(sp.get("soot", []), mid * 0.6 + 0.3), 0, 0.85))
    col = mix(col, "MUD", np.clip(blobs(sp.get("grease", []), mid), 0, 0.6))
    kick = ss(0.35, 0.05, yr + 0.25 * (mid - 0.5))
    return mix(col, "TAR", kick * 0.3)


def concrete_wall(ph, sp):
    """Raw panel concrete: the marks of the shuttering boards, cement-smeared joints between panels, chips, water."""
    UU, YY = cw.UU, cw.YY
    r = cw.rng
    big, mid, fine = noise(1.5, 1.0, 3), noise(0.35, 0.3, 3), noise(0.03, 0.03, 2)
    down = noise(0.06, 0.9, 2)
    d, dm, dc = quilt(ph.boards, 1.6), quilt(ph.mould), quilt(ph.bare, 0.9)
    col = mix(flat("CONCRETE"), "CONCRETE_DARK", ss(0.35, 0.8, big) * 0.65)
    col = mix(col, "SILICATE_LIGHT", ss(0.55, 0.85, mid) * 0.3)
    joints = [0.0] + sorted(sp["joints"]) + [cw.LEN_M]
    tone, seam = np.ones_like(UU), np.zeros_like(UU)
    for a, b in zip(joints, joints[1:]):                         # every panel was cast in its own form
        m = (UU >= a) & (UU < b)
        y, k = r.uniform(-0.1, 0.05), 1 + r.normal(0, 0.05)
        while y < cw.HIGH_M:
            h = r.uniform(0.13, 0.24)
            wob = 0.006 * np.sin(UU * r.uniform(1, 3) + r.uniform(0, 6))
            band = m & (YY >= y + wob) & (YY < y + h + wob)
            tone[band] = k + r.normal(0, 0.035)
            seam = np.maximum(seam, m * ss(0.009, 0.004, np.abs(YY - y - wob)) * ss(0.35, 0.6, noise(0.5, 0.1, 2)) * r.uniform(0.3, 0.9))
            y += h
    col = col * (tone * (1 + 1.25 * d - 0.10 * ss(0.5, 0.9, down) + 0.12 * (fine - 0.5)))[..., None]
    col = mix(col, "MORTAR_DARK", seam * 0.6)
    jm, smear = np.zeros_like(UU), np.zeros_like(UU)
    for j in joints[1:-1]:
        x = j + 0.02 * (noise(9, 0.25)[:, :1] - 0.5)
        jm = np.maximum(jm, ss(0.011, 0.006, np.abs(UU - x)))
        smear = np.maximum(smear, (np.abs(UU - x) < 0.03 + 0.10 * noise(0.2, 0.12, 2) * ss(0.35, 0.6, noise(9, 0.4, 2)[:, :1])).astype(float))
    col = mix(col, "CONCRETE_LIGHT", smear * (0.45 + 0.25 * (fine - 0.5)))
    col = lip(col, smear, 0.0, 0.25, mid)
    chips = np.zeros_like(UU)                                    # knocked-off surface, gravel showing
    for u in np.arange(0, cw.LEN_M, 1.3):
        src = ph.fall[r.integers(4)]
        chips = put(chips, src[::-1] if r.random() < 0.5 else src, u + r.uniform(-0.4, 0.4), r.uniform(0.7, cw.HIGH_M + 0.2), src.shape[1] / 700 * r.uniform(0.8, 1.2), flip=bool(r.random() < 0.5), edge=0.1)
    rag = noise(0.22, 0.14, 4)
    chips = np.maximum(chips, ss(0.5, 0.53, rag + 0.32 * (1 - ss(0, 0.28, YY)) - 0.17))
    chips = ((chips > 0.5) & (noise(1.1, 0.6, 2) > sp.get("firm", 0.56) - 0.12 * ss(0.4, 0, YY))).astype(float)
    grit = mix(flat("CONCRETE_DARK"), "SILICATE", ss(0.45, 0.6, noise(0.025, 0.025))) * (0.95 + 0.9 * dc)[..., None]
    col = lip(mix(col, grit, chips), chips, 0.25, 0.6, mid)
    lime = ss(0.55, 0.75, noise(0.10, 0.7, 3)) * ss(0.45, 0.7, noise(0.9, 0.8, 2))   # white lime washed out of the concrete
    col = mix(col, "WHITEWASH_LIGHT", lime * 0.4)
    return finish_wall(col, sp, mid, big, fine, YY, dm)


def brick_wall(ph, sp):
    """Old brick laid course by course (no photo tile), whitewashed long ago; the wash holds in the joints longest."""
    UU, YY = cw.UU, cw.YY
    r = cw.rng
    big, mid, fine = noise(1.4, 0.9, 3), noise(0.3, 0.25, 3), noise(0.03, 0.03, 2)
    d, dm = quilt(ph.chips, 1.2), quilt(ph.mould)
    rows, course = int(cw.HIGH_M / 0.078) + 2, 0.078
    yy = YY + 0.012 * (noise(2.5, 9)[:1, :] - 0.5)
    row = np.floor(yy / course).astype(int)
    fy = yy / course - row
    shiftu = (np.arange(rows + 2) % 2) * 0.13 + r.normal(0, 0.012, rows + 2)
    x = UU + shiftu[row]
    blen = np.where((row % 5) == 0, 0.13, 0.262)                 # every fifth course shows the brick ends
    bi = np.floor(x / blen).astype(int)
    fx = x / blen - bi
    gap = np.minimum(np.minimum(fx, 1 - fx) * blen, np.minimum(fy, 1 - fy) * course) + 0.006 * (mid - 0.5) + 0.004 * (fine - 0.5)
    joint = ss(0.009, 0.004, gap)
    table = r.random((rows + 2, int(cw.LEN_M / 0.13) + 6))
    t = table[row, bi]
    names = ("BRICK_RED", "BRICK", "BRICK_DARK", "BRICK_DARK", "BRICK_SOOT", "BRICK_DARK")
    cols = np.array([PAL[n] for n in names])
    col = cols[(t * len(names)).astype(int)] * (0.74 + 0.3 * ((t * 37) % 1 - 0.5) + 0.9 * d + 0.2 * (fine - 0.5))[..., None]
    col = mix(col, "MORTAR_DARK", joint * 0.85)
    # some faces have spalled off: dark hollow bricks
    gone = (((t * 91) % 1) < 0.035 + 0.10 * ss(0.6, 0.1, YY)) & (gap > 0.004)
    col = mix(col, "BRICK_SOOT", gone * 0.75)
    col = lip(col, gone.astype(float), 0.0, 0.6, mid)
    wash = 0.55 * noise(0.9, 0.7, 3) + 0.30 * mid + 0.15 * ((t * 53) % 1) + 0.10 * ss(0.3, 1.6, YY) + 0.10 * joint + 0.22 * d
    w = ss(0.50, 0.56, wash + sp.get("wash", 0.0)) * (~gone)
    lime = mix(flat("PLASTER"), "WHITEWASH_DARK", ss(0.35, 0.8, big)) * (0.95 + 0.45 * d - 0.16 * joint + 0.12 * (fine - 0.5))[..., None]
    col = mix(col, lime, w * 0.9)
    col = mix(col, "WHITEWASH_DARK", (1 - w) * ss(0.36, 0.5, wash) * 0.35 * (fine > 0.4))
    salt = ss(0.45, 0.62, noise(0.35, 0.22, 4)) * np.exp(-((YY - 0.42 - 0.25 * (big - 0.5)) / 0.24) ** 2)
    col = mix(col, "WHITEWASH_LIGHT", np.clip(salt * (0.5 + 0.5 * (fine > 0.45)), 0, 1) * 0.75)
    return finish_wall(col, sp, mid, big, fine, YY, dm)


# ---------------------------------------------------------------- pictures

def wall_canvas(len_m, high_px=176, seed=1):
    cw.canvas(int(round(len_m * PPM)), high_px, int(round(len_m * PPM)) / PPM, seed)


def den_south(ph):                                               # u = 3.5 - x: fridge 1.5, TV 2.5, metal shelf 3.6, chest + map 4.7, coats 5.6
    wall_canvas(7.0, seed=1201)
    return oil_wall(ph, {
        "top": [(0, 1.47), (7, 1.45)], "damp": [(0, 0.28), (1.0, 0.05), (5.8, 0.0), (7, 0.12)], "corner": [(0, 0.8), (1.2, 0)],
        "ghosts": [(2.02, 2.92, 1.42, 2.08)], "nails": [(2.2, 2.12), (2.76, 2.13), (6.45, 1.86)],
        "channels": [[(1.18, 2.42), (1.2, 2.0), (1.16, 1.72), (1.19, 1.38)]],
        "cracks": [([(0.0, 2.05), (0.5, 2.12), (0.95, 1.9), (1.7, 2.02), (1.95, 2.42)], 0.015), ([(6.1, 2.42), (6.2, 1.9), (6.05, 1.5), (6.22, 1.0), (6.15, 0.5)], 0.014)],
        "runs": [(3.15, 3.55, 2.42, 6, 0.9)],
        "soot": [(7.1, 2.3, 1.0, 0.6, 0.55)],
        "grease": [(5.55, 1.2, 0.35, 0.35, 0.55), (3.95, 1.0, 0.25, 0.3, 0.4)], "hold": 0.2,
        "marks": lambda: [(write("12.3.94", 6.35, 1.6, 0.05, 0.012, 3), "TAR", 0.75)],
    })


def den_north(ph):                                               # u = x + 3.5: bed 0.1..2, steel bench, cabinet, locker 5.3
    wall_canvas(7.0, seed=1302)
    r = np.random.default_rng(8)
    splash = [[(u, y), (u + r.normal(0, 0.012), y - r.uniform(0.01, 0.10))] for u, y in zip(r.normal(2.95, 0.4, 34), r.normal(1.2, 0.17, 34))]
    return oil_wall(ph, {
        "top": [(0, 1.41), (7, 1.46)], "damp": [(0, 0.5), (1.4, 0.12), (4, 0), (6.2, 0.05), (7, 0.2)], "corner": [(0, 0.95), (1.6, 0.1), (6.3, 0), (7, 0.5)],
        "nails": [(1.35, 1.72), (4.6, 1.95)], "ghosts": [(0.75, 1.42, 1.5, 1.98)],
        "cracks": [([(2.1, 2.42), (2.25, 2.1), (2.0, 1.75), (2.2, 1.45), (2.05, 1.2)], 0.014), ([(4.2, 1.95), (4.9, 1.82), (5.6, 1.98), (6.3, 1.8), (7.0, 1.9)], 0.015)],
        "runs": [(0.05, 0.5, 2.42, 7, 1.3), (6.5, 6.95, 2.42, 5, 0.8)],
        "grease": [(0.75, 0.72, 0.6, 0.17, 0.65), (1.5, 0.68, 0.35, 0.14, 0.5), (3.0, 1.05, 0.7, 0.2, 0.5)],
        "marks": lambda: [(strokes(splash, 0.016), "TAR", 0.7)],
    })


def den_east(ph):                                                # u = z + 3.5: bench + notice board 1.9, phone 3.25, door 3.8..4.8, wardrobe 6.1
    wall_canvas(7.0, seed=1403)
    return oil_wall(ph, {
        "top": [(0, 1.45), (7, 1.46)], "damp": [(0, 0.2), (0.8, 0), (6.3, 0), (7, 0.25)], "corner": [(0, 0.5), (0.9, 0), (6.2, 0), (7, 0.7)],
        "ghosts": [(5.05, 5.42, 1.52, 1.98)], "nails": [(5.23, 2.03), (0.62, 1.78)],
        "channels": [[(3.42, 2.42), (3.40, 2.1), (3.43, 1.62)]],
        "cracks": [([(4.8, 2.0), (5.0, 2.2), (4.95, 2.42)], 0.016), ([(3.8, 2.0), (3.62, 2.16), (3.1, 2.22), (2.6, 2.42)], 0.014)],
        "runs": [(6.55, 6.95, 2.42, 5, 1.0)],
        "soot": [(4.3, 2.5, 0.9, 0.35, 0.4)],
        "grease": [(3.68, 1.12, 0.17, 0.35, 0.85), (4.93, 1.08, 0.2, 0.4, 0.95), (3.0, 1.3, 0.3, 0.15, 0.4), (1.9, 1.0, 0.7, 0.15, 0.45)], "hold": 0.15,
        "keep": [(2.45, 3.4, 1.5, 1.95)],
        "marks": lambda: [(write("3-05-41", 2.55, 1.72, 0.055, 0.012, 11), "TAR", 0.8), (write("ЖЭК 2-14", 2.62, 1.57, 0.05, 0.012, 12), "TAR", 0.7)],
    })


def heat_node(ph):
    """Strip: west 0..4.5 (z -3.8 to -8.3), north 4.5..11.5 (x -3.5 to 3.5), east 11.5..16 (z -8.3 to -3.8), south 16..23."""
    wall_canvas(23.0, seed=2101)
    pipe_a, pipe_b = 2.4, 1.6                                    # u where pipe a enters the west wall; pipe b runs under y 1.72 along the north one
    return brick_wall(ph, {
        "damp": [(0, 0.05), (3.8, 0.25), (4.5, 0.45), (7, 0.2), (11.5, 0.35), (13, 0.1), (16, 0.05), (23, 0.05)],
        "corner": [(0, 0.2), (3.2, 0.1), (4.5, 0.9), (6, 0.2), (10.4, 0.2), (11.5, 0.7), (13, 0), (22, 0), (23, 0.3)],
        "run_colours": ("RUST", "RUST", "WOOD", "WOOD_DARK", "SOOT"),
        "runs": [(pipe_a - 0.12, pipe_a + 0.14, 2.0, 12, 1.8), (4.5, 5.6, pipe_b, 14, 1.4), (6.9, 7.5, pipe_b, 9, 1.2), (8.9, 9.2, pipe_b, 7, 1.5), (10.3, 11.4, pipe_b, 9, 1.0),
                 (13.55, 13.75, 2.0, 6, 0.6), (18.2, 18.6, 2.4, 5, 0.9)],
        "cracks": [([(5.8, 2.4), (5.9, 2.0), (6.3, 1.7), (6.4, 1.2), (6.8, 0.9)], 0.02), ([(20.8, 2.4), (20.6, 1.8), (20.9, 1.2), (20.7, 0.6)], 0.016)],
        "grease": [(18.3, 0.95, 0.9, 0.18, 0.5), (20.6, 0.95, 0.8, 0.18, 0.45)],
    })


def corridor(ph):
    """Strip: west wall 0..17 (z 6 to -11), north end 17..18.6, east wall 18.6..22.8 (z -11 to -6.8)."""
    wall_canvas(22.8, seed=3101)
    pipe = [(a, b, 2.02, n, l) for a, b, n, l in ((1.9, 2.3, 5, 0.8), (4.95, 5.2, 7, 1.5), (6.9, 7.8, 8, 0.7), (8.3, 8.5, 6, 1.7), (10.95, 11.35, 6, 1.0), (12.6, 13.6, 12, 1.4), (13.9, 16.9, 26, 1.5))]
    return concrete_wall(ph, {
        "joints": [3.2, 5.68, 8.85, 11.52, 14.3, 17.0, 18.6, 20.9],
        "damp": [(0, 0.0), (9, 0.05), (12.5, 0.12), (14.4, 0.4), (17, 0.85), (18.6, 0.85), (20.6, 0.55), (22.8, 0.2)],
        "corner": [(0, 0.1), (11, 0.05), (14, 0.45), (17, 1.0), (18.6, 1.0), (21, 0.5), (22.8, 0.15)],
        "runs": pipe + [(17.1, 18.5, 2.25, 14, 1.8), (18.8, 20.2, 2.25, 14, 1.5), (21.2, 21.9, 2.25, 6, 0.9)],
        "cracks": [([(4.7, 2.0), (4.45, 2.15), (4.2, 2.4)], 0.016), ([(5.7, 2.0), (6.0, 1.7), (6.2, 1.2), (6.05, 0.7), (6.3, 0.0)], 0.018),
                   ([(12.5, 2.0), (12.9, 2.2), (13.0, 2.4)], 0.016), ([(15.2, 2.4), (15.0, 1.8), (15.5, 1.2), (15.3, 0.6), (15.6, 0)], 0.022)],
        "grease": [(1.95, 1.1, 0.2, 0.35, 0.5), (4.62, 1.1, 0.2, 0.4, 0.8), (5.85, 1.1, 0.2, 0.4, 0.7), (7.6, 0.95, 1.2, 0.12, 0.4), (9.9, 1.0, 1.0, 0.12, 0.35)],
        "marks": lambda: [(write("ЭЛ. ЩИТ", 1.95, 1.42, 0.125, 0.026, 21, True), "OXIDE_RED", 0.9), (write("КЛ. 1-6", 6.55, 1.45, 0.14, 0.022, 22), "TAR", 0.75),
                          (write("Т. УЗЕЛ >", 9.85, 1.42, 0.12, 0.024, 23, True), "OXIDE_RED", 0.8)],
    })


def niche(ph):
    """Strip: south 0..2 (x 3.8 to 1.8), west 2..4 (z 5.8 to 3.8), north 4..6 (x 1.8 to 3.8)."""
    wall_canvas(6.0, seed=3202)
    return concrete_wall(ph, {
        "joints": [2.0, 4.0], "firm": 0.5, "damp": [(0, 0.05), (6, 0.05)], "corner": [(0, 0), (2, 0.4), (4, 0.3), (6, 0)],
        "soot": [(3.0, 1.55, 0.45, 0.4, 0.75), (3.05, 2.1, 0.35, 0.4, 0.5)], "grease": [(5.7, 1.1, 0.2, 0.35, 0.5)],
        "cracks": [([(3.4, 2.4), (3.5, 1.9), (3.35, 1.5)], 0.02), ([(2.6, 2.4), (2.62, 1.7)], 0.03)],
        "marks": lambda: [(write("380 В", 3.42, 1.35, 0.10, 0.02, 31, True), "OXIDE_RED", 0.9), (write("НЕ ВКЛ.", 4.5, 1.4, 0.10, 0.018, 32), "TAR", 0.7)],
    })


def cages(ph):
    """Strip round the tenants' cages: north 0..2.8 (x 5.4 to 8.2), east 2.8..13.6 (z -6.8 to 4), south 13.6..16.4 (x 8.2 to 5.4)."""
    wall_canvas(16.4, seed=3303)
    return concrete_wall(ph, {
        "joints": [2.8, 5.95, 8.7, 11.6, 13.6], "damp": [(0, 0.35), (2.8, 0.4), (5, 0.15), (16.4, 0.05)], "corner": [(0, 0.4), (2.8, 0.8), (4.5, 0.2), (13.6, 0.4), (16.4, 0)],
        "runs": [(3.0, 3.6, 2.2, 8, 1.4), (7.2, 7.6, 2.2, 6, 1.2), (12.8, 13.5, 2.2, 7, 1.0)],
        "cracks": [([(7.0, 2.4), (7.2, 1.6), (6.9, 0.9), (7.1, 0)], 0.018)],
    })


def steps(ph):
    """The fronts of the steps, one above the other: u = z 4.4 to 6, y 0 to 1.4."""
    cw.canvas(117, 104, 1.6, 3505)
    UU, YY = cw.UU, cw.YY
    mid, fine = noise(0.25, 0.12, 3), noise(0.03, 0.03, 2)
    col = mix(flat("CONCRETE_DARK"), "CONCRETE", ss(0.35, 0.7, mid)) * (1 + 1.1 * quilt(ph.screed, 0.8) + 0.2 * (fine - 0.5))[..., None]
    f = (YY / 0.175) % 1.0
    col = mix(col, "MORTAR_DARK", ss(0.35, 0.0, f + 0.5 * (mid - 0.5)) * 0.8)                              # dirt in the corner below
    nose = ((f > 0.80 - 0.45 * ss(0.5, 0.75, noise(0.14, 0.4, 3))) & (noise(0.12, 0.3, 2) > 0.48)).astype(float)
    walked = np.exp(-((UU - 0.8) / 0.42) ** 2)
    col = mix(col, "CONCRETE_LIGHT", nose * (0.25 + 0.35 * walked))                                        # knocked and rubbed edges
    col = lip(col, nose, 0.0, 0.5, mid)
    return mix(col, "TAR", ss(0.5, 0.7, noise(0.10, 0.05, 2)) * walked * ss(0.75, 0.3, f) * 0.35)          # shoe scuffs


def stairs_shaft(ph):
    """Strip: north 0..3.2 (x 5.4 to 8.6), east 3.2..4.8 (z 4.4 to 6), south 4.8..9.6 (x 8.6 to 3.8), head wall 9.6..11.2 (z 6 to 4.4)."""
    wall_canvas(11.2, 272, seed=3404)
    ground = [(0, 0), (0.05, 0.1), (1.96, 1.4), (6.04, 1.4), (7.95, 0.1), (8.0, 0), (11.2, 0)]
    return oil_wall(ph, {
        "ground": ground, "top": [(u, y + 1.42) for u, y in ground], "no_paint": [(8.55, 11.3)],
        "faded": 0.68, "paint": ("GUARD_OLD_CAP_TOP", "TILE_GREEN_GREY", "GUARD_OLD_CAP_CROWN", "GUARD_OLD_COAT_DARK"),
        "damp": [(0, 0.1), (3.2, 0.0), (8, 0.05), (9.6, 0.1), (11.2, 0.1)], "corner": [(0, 0.1), (3.0, 0), (3.2, 0.3), (4.8, 0.35), (5.2, 0), (9.4, 0.2), (11.2, 0.1)],
        "cracks": [([(0.0, 2.3), (0.4, 2.5), (0.5, 3.0), (0.9, 3.3), (1.0, 3.72)], 0.018), ([(6.4, 3.72), (6.6, 3.2), (6.4, 2.7), (6.7, 2.2), (6.6, 1.6)], 0.016), ([(9.6, 2.9), (10.3, 3.0), (11.2, 2.8)], 0.016)],
        "runs": [(2.6, 3.1, 3.7, 6, 1.2), (4.85, 5.4, 3.7, 8, 1.5), (9.9, 10.4, 3.7, 6, 1.0)],
        "grease": [(0.6, 1.55, 0.5, 0.16, 0.5), (1.5, 2.1, 0.5, 0.16, 0.55), (2.6, 2.4, 0.5, 0.18, 0.5), (3.3, 2.45, 0.2, 0.4, 0.8), (4.75, 2.45, 0.2, 0.4, 0.7), (6.0, 2.4, 0.6, 0.16, 0.45), (7.0, 1.75, 0.6, 0.16, 0.5)],
        "hold": 0.14,
        "keep": [(5.2, 6.3, 2.9, 3.3)],
        "marks": lambda: [(write("ВЕРА 7-12", 5.3, 2.98, 0.075, 0.014, 41), "TAR", 0.75)],
    })


# Floors and ceilings are drawn as one plan of the whole basement, 12.7 x 17.6 m from its north-west corner.
X0, Z0, PLAN_W, PLAN_H = -3.8, -11.3, 12.7, 17.6
ROOMS = [(-3.5, -3.5, 3.5, 3.5), (-3.5, -8.3, 3.5, -3.8), (3.8, -11.0, 5.4, 6.0), (5.5, -6.8, 8.2, 4.0), (1.8, 3.8, 3.8, 5.8), (5.4, 4.4, 8.6, 6.0)]
DOORS = [(3.3, 0.3, 4.0, 1.3), (3.3, -6.5, 4.0, -5.5), (5.2, -2.9, 5.7, -1.85), (3.6, 4.2, 4.0, 5.4), (5.2, 4.4, 5.6, 6.0)]


def plan_canvas(seed):
    cw.canvas(int(round(PLAN_W * PLAN_PPM)), int(round(PLAN_H * PLAN_PPM)), int(round(PLAN_W * PLAN_PPM)) / PLAN_PPM, seed, 3)
    return cw.UU + X0, cw.HIGH_M - cw.YY + Z0


def at(*pts):
    """World (x, z) points for polyline(), strokes() and blobs()."""
    return [(x - X0, cw.HIGH_M - (z - Z0)) for x, z in pts]


def to_wall(X, Z):
    """Metres to the nearest wall inside the rooms; a doorway counts as open floor."""
    d = np.zeros_like(X)
    for a, b, c, e in ROOMS:
        d = np.maximum(d, np.minimum(np.minimum(X - a, c - X), np.minimum(Z - b, e - Z)))
    for a, b, c, e in DOORS:
        d = np.where((X > a) & (X < c) & (Z > b) & (Z < e), np.maximum(d, np.minimum(Z - b, e - Z)), d)
    return d


def to_path(X, Z, pts):
    d = np.full_like(X, 99.0)
    for (a, b), (c, e) in zip(pts, pts[1:]):
        t = np.clip(((X - a) * (c - a) + (Z - b) * (e - b)) / ((c - a) ** 2 + (e - b) ** 2), 0, 1)
        d = np.minimum(d, np.hypot(X - a - t * (c - a), Z - b - t * (e - b)))
    return d


def spot(X, Z, x, z, r, wob):
    return np.hypot(X - x, Z - z) / r + wob


def floors(ph):
    X, Z = plan_canvas(4101)
    big, mid, fine = noise(1.6, 1.6, 3), noise(0.35, 0.35, 3), noise(0.035, 0.035, 2)
    warp = 0.9 * (mid - 0.5) + 0.5 * (big - 0.5)
    d, old = quilt(ph.screed, 1.7, True), quilt(ph.patches, 3.2, True)
    col = mix(flat("CONCRETE_DARK"), "CONCRETE", ss(0.3, 0.75, big) * 0.55)
    col = mix(col, "DIRT", ss(0.5, 0.8, mid) * 0.25)
    col = col * (1 + 1.2 * d + 0.55 * old + 0.16 * (fine - 0.5))[..., None]
    # screed poured in pieces: each field a shade off, crooked seams between
    seam = np.zeros_like(X)
    for pts in ([(-3.5, 0.35), (0.4, 0.28), (3.6, 0.42)], [(0.35, -3.5), (0.42, 0.3)], [(-0.9, 0.3), (-1.0, 3.5)], [(-3.5, -6.0), (3.5, -6.1)], [(0.9, -8.3), (0.8, -3.8)],
                [(3.8, 2.6), (5.4, 2.55)], [(3.8, -1.0), (5.4, -1.1)], [(3.8, -4.7), (5.4, -4.6)], [(3.8, -7.4), (5.4, -7.5)], [(5.4, -11), (5.45, 6)], [(3.65, -11), (3.65, 6)]):
        seam = np.maximum(seam, polyline(at(*pts), 0.008, 0.02, int(abs(pts[0][1] * 100)) + 3))
    for a, b, c, e, k in ((-3.5, -3.5, 0.4, 0.3, 0.96), (0.4, -3.5, 3.6, 0.35, 1.06), (-3.5, 0.3, -0.95, 3.5, 0.93), (3.7, -1.0, 5.4, 2.6, 1.05), (3.7, -7.4, 5.4, -4.65, 0.95), (-3.5, -8.3, 0.85, -6.05, 0.93)):
        col = np.where(((X > a) & (X < c) & (Z > b) & (Z < e))[..., None], col * k, col)
    col = mix(col, "SOOT", seam * (0.35 + 0.5 * mid))
    # a trench for a new pipe, cut and filled with other cement: node door to the den's north wall
    tr = ((np.abs(X - 1.95 - 0.05 * (noise(9, 0.3)[:, :1] - 0.5)) < 0.17) & (Z < -3.9)).astype(float)
    col = mix(col, "SILICATE", tr * 0.45)
    col = lip(col, tr, 0.0, 0.5, mid)
    # broken-up spots down to the gravel
    brk = np.zeros_like(X)
    for x, z, rad in ((2.9, 1.9, 0.38), (-0.4, -2.6, 0.45), (4.3, -4.0, 0.45), (4.9, -6.6, 0.6), (4.6, 2.2, 0.35), (-2.0, -7.2, 0.6), (1.6, 2.4, 0.3), (6.9, -2.2, 0.5), (4.1, -8.0, 0.5), (2.7, 4.7, 0.35)):
        brk = np.maximum(brk, (spot(X, Z, x, z, rad, 1.5 * (noise(0.16, 0.16, 3) - 0.5) + warp) < 0.8).astype(float))
    grit = mix(flat("MORTAR_DARK"), "SILICATE", ss(0.45, 0.8, noise(0.05, 0.05, 3)) * 0.7) * (1 + 0.8 * d)[..., None]
    col = lip(mix(col, grit, brk * 0.8), brk, 0.1, 0.6, mid)
    cr = np.zeros_like(X)
    for i, pts in enumerate(([(-3.5, -1.2), (-1.5, -0.6), (0.6, -1.5), (1.8, -0.9), (3.5, -1.4)], [(0.1, 3.5), (0.5, 2.2), (0.2, 1.4), (0.9, 0.4)], [(4.0, 4.3), (4.7, 3.0), (4.4, 1.7), (5.2, 0.6)],
                             [(3.8, -3.1), (4.6, -3.7), (5.4, -3.4)], [(-3.5, -5.0), (-1.4, -5.6), (-0.2, -7.0), (0.3, -8.3)], [(4.2, -5.3), (4.6, -6.6), (4.4, -8.4)], [(5.5, 1.5), (7.0, 0.9), (8.2, 1.4)])):
        cr = np.maximum(cr, polyline(at(*pts), 0.013, 0.022, 60 + i))
    col = mix(col, "SOOT", cr * 0.9)
    # dirt swept to the walls, a pale walked path between: stairs, corridor, den door, stove, benches; less to the node
    wall = to_wall(X, Z)
    col = mix(col, "MUD", ss(0.55, 0.03, wall + 0.45 * (mid - 0.5)) * 0.62)
    main = to_path(X, Z, [(8.4, 5.2), (5.0, 5.2), (4.65, 4.4), (4.62, 1.3), (4.1, 0.8), (2.4, 0.75), (0.4, 0.5), (-1.2, 1.1)])
    side = np.minimum(to_path(X, Z, [(4.62, 1.2), (4.6, -5.4), (3.9, -6.0), (1.6, -5.4), (-0.8, -5.0)]), np.minimum(to_path(X, Z, [(2.2, 0.7), (2.3, -1.6)]), to_path(X, Z, [(0.3, 0.4), (0.0, -1.7), (-1.0, -2.1)])))
    walked = np.maximum(ss(0.62, 0.12, main + 0.55 * warp), 0.6 * ss(0.5, 0.1, side + 0.55 * warp))
    col = mix(col, "CONCRETE_LIGHT", walked * (0.34 + 0.25 * (mid - 0.5)))
    for x, z, k in ((2.95, 0.8, 0.5), (4.6, 4.9, 0.3), (3.65, -6.0, 0.4)):                                  # tracked mud on the sills
        col = mix(col, "MUD", ss(1.1, 0.2, spot(X, Z, x, z, 0.55, 1.4 * warp)) * k * ss(0.4, 0.65, mid))
    # the stove: scorched floor, ash raked out in front, coal dust
    col = mix(col, "SOOT", ss(1.15, 0.25, spot(X, Z, -2.5, 1.25, 1.35, 0.9 * warp)) * 0.75)
    ash = ss(1.0, 0.35, spot(X, Z, -1.75, 1.3, 0.75, 1.5 * warp)) * ss(0.35, 0.6, 0.6 * mid + 0.4 * noise(0.08, 0.08, 2))
    col = mix(col, "SILICATE_LIGHT", ash * 0.55)
    bits = (noise(0.03, 0.03) > 0.80) & (spot(X, Z, -2.1, 1.7, 1.5, warp) < 0.9)
    col = mix(col, "COAL", bits * 0.8)
    # oil: anvil, strip bench, steel bench, electronics
    for x, z, rad, k in ((-2.3, 0.1, 0.55, 0.75), (2.5, -1.7, 0.6, 0.6), (-0.5, -2.7, 0.5, 0.65), (-0.1, -2.35, 0.2, 0.8), (1.3, 1.9, 0.22, 0.6), (1.4, -4.9, 0.35, 0.5), (4.9, 1.9, 0.3, 0.6), (4.3, -2.3, 0.25, 0.55)):
        s = spot(X, Z, x, z, rad, 1.3 * warp)
        col = mix(col, "TAR", ss(0.95, 0.7, s) * k)
        col = mix(col, "WOOD_DARK", np.exp(-((s - 0.98) / 0.06) ** 2) * 0.35)
    for x, z in cw.rng.uniform((-3, -3), (3, 3), (45, 2)):                                                   # drips
        col = mix(col, "TAR", (np.hypot(X - x, Z - z) < cw.rng.uniform(0.012, 0.04)) * 0.6)
    # water: under the pipes in the node, and more and more of it toward the flooded end of the corridor
    north = ss(-3.8, -9.0, Z) * (X > 3.6) * (X < 5.6)
    lake = ss(0.62, 0.70, 0.24 * north + 0.75 * noise(0.7, 0.8, 4) + 0.08 * ss(4.9, 3.9, X) * north)
    for x, z, rad in ((-2.6, -6.3, 0.6), (-3.0, -7.8, 0.7), (0.9, -7.9, 0.55), (2.6, -7.8, 0.4), (7.8, -6.2, 0.7), (4.2, 0.0, 0.35)):
        lake = np.maximum(lake, ss(0.98, 0.86, spot(X, Z, x, z, rad, 1.4 * warp)))
    rim = np.clip(ss(0.0, 0.5, blur(lake, 9)) - lake, 0, 1)
    col = mix(col, "WOOL_DARK", rim * 0.30)
    col = mix(col * (1 - 0.30 * lake[..., None]), "DITCH_WATER", lake * (0.22 + 0.25 * ss(0.3, 0.7, big)))
    col = mix(col, "WHITEWASH_DARK", np.clip(shift(lake, 4, 3) - lake, 0, 1) * 0.3)
    return col


def ceilings(ph):
    """Hollow-core slabs on bare joints, whitewashed; seen from below, drawn as a plan like the floor."""
    X, Z = plan_canvas(4202)
    r = np.random.default_rng(9)
    big, mid, fine = noise(1.6, 1.6, 3), noise(0.35, 0.35, 3), noise(0.035, 0.035, 2)
    warp = 0.9 * (mid - 0.5) + 0.5 * (big - 0.5)
    d, dw, dm = quilt(ph.boards, 1.7, True), quilt(ph.white, 1.8, True), quilt(ph.mould, 1.5, True)
    col = mix(flat("SILICATE_LIGHT"), "CONCRETE", ss(0.3, 0.75, big) * 0.8)
    col = col * (1 + 0.8 * dw + 0.5 * d + 0.10 * (fine - 0.5))[..., None]
    joint, tone = np.zeros_like(X), np.ones_like(X)
    slabs = [((-3.5, -3.5, 3.5, 3.5), "z", [-2.42, -1.21, 0.02, 1.2, 2.41]), ((-3.5, -8.3, 3.5, -3.8), "x", [-2.3, -1.12, 0.08, 1.3, 2.5]),
             ((3.8, -11.0, 5.4, 6.0), "z", [-9.8, -8.0, -6.8, -5.0, -3.2, -2.0, -0.2, 1.6, 2.8, 4.6]), ((5.5, -6.8, 8.2, 4.0), "z", [-5.6, -4.4, -2.6, -0.8, 0.4, 2.2]),
             ((1.8, 3.8, 3.8, 5.8), "z", [4.9]), ((5.4, 4.4, 8.6, 6.0), "x", [6.6, 7.8])]
    for (a, b, c, e), axis, cuts in slabs:
        room = (X > a - 0.1) & (X < c + 0.1) & (Z > b - 0.1) & (Z < e + 0.1)
        v, w = (Z, X) if axis == "z" else (X, Z)
        edges = [-99] + cuts + [99]
        for p, q in zip(edges, edges[1:]):
            tone = np.where(room & (v >= p) & (v < q), 1 + r.normal(0, 0.055), tone)
        for q in cuts:
            wob = 0.012 * np.sin(w * 2.1 + q * 9) + 0.02 * (mid - 0.5)
            joint = np.maximum(joint, room * ss(0.022, 0.010, np.abs(v - q - wob)))
            out = room * (np.abs(v - q - wob) < 0.03 + 0.13 * ss(0.5, 0.8, noise(0.28, 0.28, 3)))            # mortar smeared out and fallen away
            col = mix(col, "MORTAR_GREY", out * 0.4)
            col = lip(col, out.astype(float), 0.15, 0.3, mid)
    col = col * tone[..., None]
    col = mix(col, "TAR", joint * 0.85)
    # whitewash curling off, most of all where it is wet
    flake = ss(0.60, 0.62, noise(0.24, 0.24, 4) * 0.7 + 0.45 * big) * (noise(1.0, 1.0, 2) > 0.47)
    col = lip(mix(col, "CONCRETE_DARK", flake * 0.55), flake, 0.3, 0.45, mid)
    # rings left by leaks: each one dried several times
    for x, z, rad in ((2.6, 2.6, 0.75), (-3.0, -2.9, 0.9), (0.6, -2.9, 0.5), (4.5, -8.6, 1.3), (4.9, -6.2, 0.9), (4.3, 1.0, 0.55), (-2.4, -7.6, 1.1), (1.2, -7.6, 0.7), (2.8, -4.6, 0.6), (7.9, 5.2, 0.6), (7.0, -5.8, 0.9), (7.4, 3.0, 0.7), (2.6, 4.5, 0.6)):
        s = spot(X, Z, x, z, rad, 0.75 * warp)
        col = mix(col, "WOOL_DARK", ss(1.0, 0.75, s) * 0.38)
        for k, t in ((1.0, 0.6), (0.72, 0.3)):
            col = mix(col, "WOOD", np.exp(-((s - k) / 0.035) ** 2) * t * ss(0.3, 0.6, 0.5 * big + 0.5 * noise(0.3, 0.3, 2)))
        col = mix(col, "SOOT", ss(0.12, 0.3, -dm) * ss(0.9, 0.4, s) * 0.55)
    wet = ss(-5.5, -10.5, Z + 1.4 * (big - 0.5)) * (X > 3.6) * (X < 5.6)
    col = col * (1 - 0.35 * wet[..., None])
    col = mix(col, "SOOT", ss(0.10, 0.28, -dm) * wet * 0.7)
    # soot: a black cloud over the stove and its pipe, drawn toward the middle of the room; small ones over the bulbs
    s = np.hypot((X + 2.7 - 0.25 * (X + 2.7)) / 1.7, (Z - 1.25) / 1.45) + 0.9 * warp
    col = mix(col, "SOOT", ss(1.15, 0.05, s) * 0.88)
    col = mix(col, "SOOT", ss(3.2, 0.8, np.hypot(X + 2.4, Z - 1.2) + 1.6 * warp) * (Z > -3.55) * (X < 3.6) * 0.35)
    for x, z in ((0.0, 0.0), (7.2, 5.2), (4.7, -1.2), (0.5, -5.4), (4.7, -7.6), (4.7, 3.0)):
        col = mix(col, "CINDER", ss(1.0, 0.1, spot(X, Z, x, z, 0.4, 0.8 * warp)) * 0.45)
    corner = ss(0.35, 0.02, to_wall(X, Z) + 0.35 * (mid - 0.5))
    col = mix(col, "CINDER", corner * 0.4)
    return col


def cross_wall(ph):
    """The wall between the corridor and the rooms, seen from the rooms: heat node, end of the wall between, den, niche.
    z -8.3 to 5.8. Put together from the finished pictures, so it matches the walls it meets."""
    px = lambda m: int(round(m * PPM))
    out = np.zeros((176, px(14.1), 3), np.uint8)
    pic = lambda n: np.asarray(Image.open(os.path.join(OUT_DIR, n + ".png")).convert("RGB"))
    node, den, ni = pic("heat_node"), pic("den_wall_east"), pic("fuse_niche")
    out[:, :px(4.8)] = np.pad(node[:, px(11.5):px(16.0)], ((0, 0), (0, px(4.8) - (px(16.0) - px(11.5))), (0, 0)), "edge")
    out[:, px(4.8):px(4.8) + 512] = den
    rest = out.shape[1] - px(4.8) - 512
    end = ni[:, px(4.0):]
    out[:, -rest:] = np.pad(end, ((0, 0), (0, max(rest - end.shape[1], 0)), (0, 0)), "edge")[:, :rest]   # only door jambs show here
    return out


PICTURES = {"heat_node": (heat_node, BRICKS, 1.0), "corridor": (corridor, GREY, 0.95), "fuse_niche": (niche, GREY, 1.05), "cages": (cages, GREY, 1.0),
            "stairs_shaft": (stairs_shaft, BLUES, 0.90),
            "den_wall_south": (den_south, GREENS, 1.10), "den_wall_north": (den_north, GREENS, 1.14), "den_wall_east": (den_east, GREENS, 1.12), "cross_wall": (cross_wall, None, 1.0),
            "steps": (steps, GREY, 1.0), "floors": (floors, GREY, 1.2), "ceilings": (ceilings, GREY, 0.95)}


# ---------------------------------------------------------------- materials: which picture lies on which face
# face: (picture, world x or z of the wall's left end, metres into the picture there, plane, picture width m, height m)

H1, L7, H2 = 176 / PPM, 7.0, 272 / PPM
CROSS_W = ("cross_wall", -8.3, 0, 3.5, 14.1, H1)
HEAD, CEIL = ("stairs_shaft", 6.0, 9.6, 5.4, 11.2, H2), ("ceilings", X0, Z0, PLAN_W, PLAN_H)
# (Boxes that end flush in the corridor's west wall, x = 3.8, carry the corridor picture on that end too: COR_W.)
COR_W, COR_S, COR_E = ("corridor", 6.0, 0, 3.8, 22.8, H1), ("corridor", 3.8, 17.0, -11.0, 22.8, H1), ("corridor", -11.0, 18.6, 5.4, 22.8, H1)
MATERIALS = {
    "den_wall_west": ("The den's west wall", {"e": ("den_wall_west", 3.5, 0, -3.5, L7, H1)}),
    "den_wall_south": ("The den's south wall; behind it the fuse niche", {"n": ("den_wall_south", 3.5, 0, 3.5, L7, H1), "s": ("fuse_niche", 1.8, 4.0, 3.8, 6.0, H1), "e": COR_W}),
    "den_wall_north": ("The den's north wall; behind it the heat node", {"s": ("den_wall_north", -3.5, 0, -3.5, L7, H1), "n": ("heat_node", 3.5, 16.0, -3.8, 23.0, H1), "e": COR_W}),
    "cross_wall": ("The wall between the corridor and the den, the heat node and the niche", {"w": CROSS_W, "e": COR_W}),
    "node_wall_west": ("The heat node's west wall", {"e": ("heat_node", -3.8, 0, -3.5, 23.0, H1)}),
    "node_wall_north": ("The heat node's north wall", {"s": ("heat_node", -3.5, 4.5, -8.3, 23.0, H1), "e": COR_W}),
    "corridor_end": ("The corridor's flooded north end", {"s": COR_S}),
    "corridor_east": ("The corridor's east wall north of the cages", {"w": COR_E, "s": ("cages", 5.4, 0, -6.8, 16.4, H1)}),
    "cages_east": ("The outer wall behind the cages", {"w": ("cages", -6.8, 2.8, 8.2, 16.4, H1)}),
    "shaft_north": ("Stair shaft, north wall; behind it the last cage", {"s": ("stairs_shaft", 5.4, 0, 4.4, 11.2, H2), "n": ("cages", 8.2, 13.6, 4.0, 16.4, H1)}),
    "shaft_east": ("Stair shaft, the wall with the yard door", {"w": ("stairs_shaft", 4.4, 3.2, 8.6, 11.2, H2)}),
    "shaft_south": ("Stair shaft, south wall, on into the corridor's south end", {"n": ("stairs_shaft", 8.6, 4.8, 6.0, 11.2, H2)}),
    "shaft_head": ("Above the foot of the stairs", {"e": HEAD}),
    "niche_west": ("Fuse niche, west wall", {"e": ("fuse_niche", 5.8, 2.0, 1.8, 6.0, H1)}),
    "niche_south": ("Fuse niche, south wall", {"n": ("fuse_niche", 3.8, 0, 5.8, 6.0, H1), "e": COR_W}),
    "floor": ("All floors, the stair treads and the step fronts", {"up": ("floors", X0, Z0, PLAN_W, PLAN_H), "w": ("steps", 4.4, 0, 5.4, 1.6, 104 / (117 / 1.6))}),
    "ceiling": ("The ceilings", {"down": CEIL}),
    "ceiling_corridor": ("The corridor's ceiling; its end shows above the foot of the stairs", {"down": CEIL, "e": HEAD}),
    "ceiling_niche": ("The niche's ceiling; its end shows in the corridor's wall", {"down": CEIL, "e": COR_W}),
}


def write_materials():
    for name, (what, faces) in MATERIALS.items():
        pics = sorted({f[0] for f in faces.values()})
        t = '[gd_resource type="ShaderMaterial" format=3]\n\n[ext_resource type="Shader" path="res://shaders/cellar_wall.gdshader" id="1_sh"]\n'
        for i, p in enumerate(pics):
            t += '[ext_resource type="Texture2D" path="res://materials/cellar/%s.png" id="%d_tex"]\n' % (p, i + 2)
        t += "\n; %s (#659). Written by tools/bake_cellar_rooms.py, never by hand.\n[resource]\n" % what
        t += 'shader = ExtResource("1_sh")\n'
        for f, v in faces.items():
            t += 'shader_parameter/tex_%s = ExtResource("%d_tex")\n' % (f, pics.index(v[0]) + 2)
            if f in ("up", "down"):
                t += "shader_parameter/plan_%s = Vector4(%s)\n" % (f, ", ".join("%.6g" % x for x in v[1:]))
            else:
                t += "shader_parameter/at_%s = Vector3(%.6g, %.6g, %.6g)\nshader_parameter/size_%s = Vector2(%.6g, %.6g)\n" % (f, v[1], v[2], v[3], f, v[4], v[5])
        t += "shader_parameter/roughness = 0.9\nshader_parameter/specular = 0.2\n"
        with open(os.path.join(OUT_DIR, name + ".tres"), "w", encoding="utf8", newline="\n") as f:
            f.write(t)


def main():
    ph = Photos(sys.argv[1])
    want = sys.argv[3:] or list(PICTURES)
    for name in want:
        paint, use, lift = PICTURES[name]
        out = paint(ph)
        if use:
            out, _ = cw.finish(out, lift, use)
        im = cw.save(out, os.path.join(OUT_DIR, name + ".png"))
        if len(sys.argv) > 2:
            im.resize((im.width * 3, im.height * 3), Image.NEAREST).save(os.path.join(sys.argv[2], name + ".png"))
    write_materials()


if __name__ == "__main__":
    main()
