"""Paint for the outside of depot 6's canteen (#804): one material, `canteen`, laid out over the whole building.

Every face knows where on the building it is (c.P, metres), so the dirt runs on from wall to wall and round the corners: damp
and mud climb from the ground, water has run wherever a gutter or a downpipe is gone and under the ends of the sills, soot
lies round the chimney, moss low on the north side. A wall's picture also gets its own polygons (`side`), so brick shows
exactly where the shape has lost its plaster. Under it all calm silicate brick like the neighbours' (#714).
Colours: palette names only. Shared helpers: depot_paint.py.
"""
import numpy as np
from PIL import Image, ImageFilter
import cellar_props_kit as kit
import depot_paint
from cellar_props_kit import _hash, mix, ramp, ss

BRICK_W, BRICK_H = 0.30, 0.10                                      # as large as the neighbours' bricks
# where water runs down each wall: u, from y, length, width, strength (gutter gaps, lost downpipes, chipped cornice)
RUNS = {"west": [(3.45, 4.3, 3.4, 0.26, 1.0), (4.1, 4.3, 2.4, 0.18, 0.9), (3.8, 4.3, 1.5, 0.10, 0.8), (8.6, 4.2, 3.9, 0.20, 1.0), (0.3, 2.62, 2.6, 0.17, 1.0), (1.2, 4.3, 1.7, 0.12, 0.7), (6.05, 4.3, 1.1, 0.12, 0.6)],
        "bath": [(5.55, 2.95, 2.9, 0.18, 1.0), (0.12, 4.3, 3.0, 0.15, 0.9), (2.5, 4.3, 1.9, 0.12, 0.6), (3.4, 4.3, 2.8, 0.16, 0.8)],
        "north": [(1.7, 4.3, 3.0, 0.22, 0.9), (4.0, 4.3, 1.8, 0.14, 0.7), (5.45, 4.3, 3.6, 0.2, 0.9), (6.85, 4.3, 2.4, 0.14, 0.7)],
        "east": [(2.5, 4.3, 1.6, 0.3, 0.8), (6.0, 4.3, 3.8, 0.3, 1.0), (8.4, 4.3, 3.4, 0.24, 0.9), (12.2, 4.3, 1.9, 0.25, 0.7), (14.85, 4.3, 3.9, 0.18, 1.0)],
        "south": [(1.3, 4.3, 2.6, 0.2, 0.8), (4.0, 4.3, 3.3, 0.18, 0.9)], "step": [(0.8, 4.3, 2.8, 0.16, 0.8)]}


def along(c):
    """Metres along a face, whichever way it looks: brick courses meet at the corners."""
    n = np.abs(c.N).mean((0, 1))
    return c.P[..., 2] if n[0] > n[2] else c.P[..., 0]


def bricks(c, h, y, tone=0.0, joint=0.017, soldier=None):
    """Grey silicate brick in hard pixels. Returns the colours and where the joints are."""
    row = np.floor(y / BRICK_H)
    x = h / BRICK_W + 0.5 * (row % 2)
    col = np.floor(x)
    fx, fy = (x - col) * BRICK_W, (y / BRICK_H - row) * BRICK_H
    if soldier is not None:                                        # bricks on end over an opening
        x2 = h / BRICK_H
        fx, fy = np.where(soldier, (x2 - np.floor(x2)) * BRICK_H, fx), np.where(soldier, 0.05, fy)
        col, row = np.where(soldier, np.floor(x2) + 700, col), np.where(soldier, 3, row)
    own = _hash(col, row, np.zeros_like(col), 804)
    chip = 0.010 * (_hash(col, row, np.ones_like(col), 11) > 0.7)
    mortar = (fx < joint + chip * (c.fine > 0.4)) | (fy < joint)
    t = 0.50 + 0.42 * (own - 0.5) + 0.30 * (c.n(0.5, 201) - 0.5) + 0.22 * (c.n(0.05, 202, 1) - 0.5) + 0.05 * c.photo("painted_brick", 1.6) + 0.14 * (c.fine - 0.5) + tone
    rgb = ramp(t, "MORTAR_DARK SILICATE_DARK MORTAR_GREY SILICATE SILICATE WHITEWASH_DARK SILICATE_LIGHT".split())
    rgb = mix(rgb, "BRICK_SOOT", (own > 0.965) * 0.35)             # a few that were fired too long
    m = ramp(0.45 + 0.6 * (c.n(0.12, 203) - 0.5) + 0.3 * (c.fine - 0.5), ["TAR", "MORTAR_DARK", "CONCRETE_DARK"])
    rgb = rgb * (1 - 0.18 * ((fy < joint + 0.012) & ~mortar))[..., None]
    return np.where(mortar[..., None], m, rgb), mortar


def plaster(c, h, y, tone=0.0):
    """Cement render under many coats of limewash: the coats came off in flakes, never in the same place twice."""
    big, mid = c.n(1.3, 211, 3), c.n(0.33, 212, 3)
    t = 0.50 + 0.50 * (big - 0.5) + 0.30 * (mid - 0.5) + 0.05 * c.photo("worn_plaster_wall", 4.6) + 0.12 * (c.fine - 0.5) + tone
    wash = ramp(t, "SILICATE_DARK MORTAR_GREY SILICATE WHITEWASH_DARK WHITEWASH_DARK SILICATE_LIGHT PLASTER".split())
    bare = ramp(t + 0.12, "CONCRETE_DARK SILICATE_DARK MORTAR_GREY FENCE_GREY SILICATE".split())
    flake = 0.55 * c.n(0.75, 213, 2) + 0.45 * c.n((0.13, 0.10, 0.13), 214, 3)
    gone = (flake > 0.60).astype(float)
    rgb = mix(wash, "PLASTER", ((flake > 0.58) & (flake <= 0.60)) * 0.30)              # the curling edge of the last coat
    rgb = rgb * (1 - gone[..., None]) + bare * gone[..., None]
    lip = np.clip(gone - np.roll(gone, 1, 0), 0, 1)
    return mix(rgb, "MORTAR_DARK", lip * 0.6)


def foot(c, rgb, y, strength=1.0):
    """What the ground gives a wall: mud thrown up by rain, damp above it with a salt line, moss, most of it on the north."""
    P = c.P
    north = float(np.clip(c.N[..., 2].mean(), 0, 1)) + 0.45 * ss(11.5, 15.0, P[..., 2]) * (np.abs(c.N[..., 0]) > 0.5)
    rise = 0.85 + 1.25 * (c.n((1.1, 9.0, 1.1), 221, 2) - 0.5) + 0.35 * north + 0.30 * (c.n(0.13, 222, 3) - 0.5)
    wet = ss(rise + 0.20, rise - 0.35, y) * strength
    rgb = mix(rgb, ramp(0.5 + 0.8 * (c.n(0.10, 223, 3) - 0.5) + 0.3 * (c.fine - 0.5), ["TAR", "CINDER", "DIRT", "CONCRETE_DARK"]), wet * 0.52)
    salt = np.exp(-((y - rise - 0.10) / 0.035) ** 2) * (c.n(0.05, 224, 2) > 0.48)
    rgb = mix(rgb, "PLASTER", salt * 0.30 * strength)
    splash = ss(0.55, 0.06, y - 0.45 * (c.n(0.09, 225, 3) - 0.5))
    rgb = mix(rgb, ramp(0.5 + 0.9 * (c.n(0.06, 226, 2) - 0.5) + 0.3 * (c.fine - 0.5), ["MUD", "TAR", "DIRT"]), splash * 0.75 * strength)
    grow = c.n(0.11, 227, 3) + 0.33 * north - 0.30 * ss(0.15, 1.3, y)
    moss = (grow > 0.80) * ss(1.7, 0.5, y)
    return mix(rgb, ramp(0.3 + c.n(0.04, 228, 2) - 0.4 + 0.5 * c.fine, ["GRASS_DARK", "MOSS", "MOSS", "MOSS_LIGHT"]), moss * 0.72)


def eaves(c, rgb, y, top=4.2):
    """Thin dark rain streaks that begin under the cornice and die out at their own heights."""
    s = c.n((0.06, 7.0, 0.06), 231, 2)
    reach = 0.5 + 2.2 * c.n((0.22, 50.0, 0.22), 232, 2)
    k = ss(0.52, 0.72, s) * ss(top - reach, top, y)
    rgb = mix(rgb, ramp(c.fine, ["TAR", "MORTAR_DARK"]), k * 0.62)
    return mix(rgb, "MORTAR_DARK", ss(top - 0.45, top, y - 0.3 * (c.n(0.2, 233) - 0.5)) * 0.35)


def run(c, rgb, u, y, u0, y0, length, width, k):
    """Water that has come down the same way for years: dark, green in the middle, its sides ragged."""
    a = np.clip((y0 - y) / length, 0, 1)
    wob = 0.10 * (c.n((9.0, 0.45, 9.0), 241 + int(u0 * 7), 2) - 0.5)
    w = width * (0.45 + 1.0 * np.sqrt(a)) * (0.65 + 0.7 * c.n((0.05, 0.8, 0.05), 242, 2))
    inside = ss(w, w * 0.55, np.abs(u - u0 - wob) + 0.05 * (c.fine - 0.5))
    m = inside * (0.62 + 0.38 * (c.n((0.07, 0.5, 0.07), 246, 3) > 0.45)) * (y < y0 + 0.02) * ss(1.0, 0.45, a + 0.45 * (c.n((0.09, 0.5, 0.09), 243, 3) - 0.5)) * k
    rgb = mix(rgb, ramp(0.5 + 0.8 * (c.n(0.08, 244, 2) - 0.5) + 0.35 * (c.fine - 0.5), ["TAR", "SOOT", "CINDER"]), m * 0.68)
    core = ss(w * 0.45, w * 0.1, np.abs(u - u0 - wob)) * m * (c.n(0.05, 245, 2) > 0.45)
    return mix(rgb, "MOSS", core * ss(2.6, 0.9, y) * 0.55)


def crack(c, rgb, start, angle, length, seed, box):
    r = np.random.default_rng(seed)
    p, ln = np.array(start, float), []
    for _ in range(int(length / 0.12)):
        ln.append((p[0] - box[0], box[3] - p[1]))
        angle += r.normal(0, 0.45) * (1 if r.random() < 0.5 else 0.4)
        p = p + 0.12 * np.array([np.cos(angle), np.sin(angle)])
    rgb = mix(rgb, "TAR", c.strokes([ln], 0.014) * 0.85)
    return mix(rgb, "PLASTER", c.strokes([[(a + 0.016, b + 0.016) for a, b in ln]], 0.010) * 0.18)


def spread(m, px):
    return np.asarray(Image.fromarray((m * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(2 * px + 1)), float) / 255


def shape(c, box, poly):
    return (c.poly([(u - box[0], box[3] - y) for u, y in poly]) > 0.5).astype(float)


# ---------------------------------------------------------------- walls

def wall(c, side, box, **_):
    u, y = box[0] + c.u, box[3] - c.v
    h = along(c)
    rgb = plaster(c, h, y)
    if side.name == "west":
        rgb = sign(c, rgb, u, y, box)
    for u0, _k in side.windows:                                    # a whiter band round each window, as was the custom
        d = np.maximum(np.abs(u - u0) - 0.45, np.abs(y - 1.6) - 0.5)
        band = (d < 0.13) & (c.n(0.10, 251, 3) < 0.66)
        rgb = mix(rgb, ramp(0.5 + 0.9 * (c.n(0.2, 252, 3) - 0.5) + 0.2 * (c.fine - 0.5), ["WHITEWASH_DARK", "PLASTER", "WHITEWASH_LIGHT"]), band * 0.62)
        rgb = mix(rgb, "MORTAR_DARK", ((d > 0.13) & (d < 0.145)) * 0.45)
    for k, (u0, _k) in enumerate(side.windows):
        rgb = crack(c, rgb, (u0 + 0.45, 2.1), 1.1, 1.3, 7 * k + len(side.name), box)
        rgb = crack(c, rgb, (u0 - 0.43, 1.02), -2.0, 0.8, 7 * k + 3 + len(side.name), box)
    lintel = np.zeros(u.shape, bool)
    for u0, _k in side.windows + [((a + b) / 2, 0) for a, b, _y0, t, _d in side.niches if abs(t - 2.1) < 0.06]:
        lintel |= (np.abs(u - u0) < 0.62) & (y > 2.1) & (y < 2.33)
    stone, _m = bricks(c, h, y, tone=-0.13, soldier=lintel)
    px = max(1, int(round(0.02 / c.px)))
    lost = np.zeros(u.shape)
    for poly, d in side.caps:
        m = shape(c, box, poly)
        if d < -0.05:                                              # a niche: filled in later with whatever there was
            fill = blocked(c, u, y, poly)
            stone = stone * (1 - m[..., None]) + fill * m[..., None]
        lost = np.maximum(lost, m)
    near = np.clip(spread(lost, 2 * px) - lost, 0, 1)              # plaster round a hole is cracked loose and paler where it broke
    rgb = mix(rgb, "PLASTER", near * (c.n(0.07, 256, 2) > 0.42) * 0.34)
    rgb = mix(rgb, "MORTAR_DARK", np.clip(spread(lost, 5 * px) - spread(lost, 4 * px), 0, 1) * (c.n(0.09, 253, 2) > 0.52) * 0.55)
    rgb = rgb * (1 - lost[..., None]) + stone * lost[..., None]
    crumbs = lost * (c.n(0.06, 254, 2) > 0.73) * (c.n(0.4, 255) > 0.45)                  # render still stuck to the brick
    rgb = mix(rgb, ramp(c.fine, ["SILICATE_DARK", "WHITEWASH_DARK"]), crumbs * 0.8)
    for u0, _k in side.windows:
        for x, w in ((-0.5, 0.075), (0.47, 0.095), (0.12, 0.05)):  # off the ends of the sill
            rgb = run(c, rgb, u, y, u0 + x, 1.03, 0.55 + 0.4 * abs(x), w, 0.85)
    rgb = eaves(c, rgb, y)
    for q in RUNS[side.name]:
        rgb = run(c, rgb, u, y, *q)
    if side.name == "west":                                        # rust from the hooks of the lost downpipe
        for yy in (3.9, 3.1, 2.15, 1.35):
            rgb = mix(rgb, "RUST", ss(0.05, 0.01, np.abs(u - 0.31) + 0.02 * c.fine) * (y < yy) * ss(yy - 0.5, yy, y) * 0.7)
    rgb = foot(c, rgb, y)
    shade = np.clip(lost - np.roll(lost, 3 * px, 0), 0, 1)          # the upper edge of a hole throws a shadow into it
    return mix(rgb, "COAL", shade * 0.42)


def blocked(c, u, y, poly):
    """An opening bricked up: other bricks, sloppy joints, laid by somebody in a hurry."""
    row = np.floor((y + 0.012 * np.sin(u * 7)) / 0.085)
    x = u / 0.24 + 0.5 * (row % 2) + 0.17 * _hash(row, row * 0, row * 0, 5)
    col = np.floor(x)
    own = _hash(col, row, col * 0, 63)
    joint = ((x - col) * 0.24 < 0.022) | ((y + 0.012 * np.sin(u * 7)) / 0.085 - row < 0.24)
    t = 0.5 + 0.5 * (own - 0.5) + 0.35 * (c.n(0.08, 261, 2) - 0.5) + 0.15 * (c.fine - 0.5)
    rgb = ramp(t, ["SOOT", "BRICK_SOOT", "BRICK_SOOT", "BRICK_DARK"])
    grey = ramp(t, ["SILICATE_DARK", "SILICATE", "WHITEWASH_DARK"])
    rgb = np.where((own > 0.36)[..., None], grey, rgb)
    rgb = np.where(joint[..., None], ramp(0.5 + 0.7 * (c.n(0.07, 262, 2) - 0.5) + 0.3 * (c.fine - 0.5), ["MORTAR_DARK", "CONCRETE_DARK", "MORTAR_GREY"]), rgb)
    a = np.array(poly)
    d = np.minimum(np.minimum(u - a[:, 0].min(), a[:, 0].max() - u), a[:, 1].max() - y)
    rgb = mix(rgb, "WHITEWASH_DARK", (c.n(0.16, 263, 3) > 0.50) * 0.68)                  # limewashed over once
    return mix(rgb, "TAR", ss(0.10, 0.0, d) * 0.55)


def sign(c, rgb, u, y, box):
    """СТОЛОВАЯ, painted by hand over the porch, mostly washed away."""
    size = 0.27
    ink = c.text("СТОЛОВАЯ", 3.02 - box[0], box[3] - 3.62, size, 0.062, seed=4, wob=0.015)
    hold = (c.n(0.08, 271, 3) < 0.64) & (c.n(0.35, 272) < 0.80)
    return mix(rgb, ramp(0.4 + c.n(0.08, 273) - 0.5 + 0.3 * c.fine, ["BRICK_SOOT", "OXIDE_RED", "BRICK_DARK"]), ink * hold * 0.8)


def porch(c, side, box, **_):
    """The porch came later: bare brick, limewashed once."""
    u, y = box[0] + c.u, box[3] - c.v
    inner = side.name.endswith(("_in", "back"))
    rgb, joint = bricks(c, along(c) + 0.11, y, tone=-0.03)
    wash = 0.6 * c.n(0.55, 281, 3) + 0.4 * c.n(0.07, 282, 3) - (0.10 if inner else 0.0) + 0.12 * joint
    rgb = mix(rgb, ramp(0.5 + 0.9 * (c.n(0.25, 283, 3) - 0.5) + 0.2 * (c.fine - 0.5), ["SILICATE", "WHITEWASH_DARK", "SILICATE_LIGHT", "PLASTER"]), (wash < 0.50) * 0.78)
    for poly, _d in side.caps:
        rgb = mix(rgb, ramp(c.fine, ["TAR", "MORTAR_DARK", "CINDER"]), shape(c, box, poly) * 0.8)
    if side.name in ("porch_front", "porch_back"):                 # where shoulders and hands go past
        d = np.minimum(np.abs(u - 0.55), np.abs(u - 1.75))
        rgb = mix(rgb, "TAR", ss(0.22, 0.02, d + 0.12 * (c.n(0.08, 284, 2) - 0.5)) * np.exp(-((y - 1.15) / 0.45) ** 2) * 0.42)
    rgb = eaves(c, rgb, y, 2.5)
    if not inner:
        for k, x in enumerate((0.25, 1.3, 2.1)):
            rgb = run(c, rgb, u, y, x + 0.07 * k, 2.5, 1.5 - 0.3 * k, 0.11, 0.8)
    return foot(c, rgb, y * 1.15 + (0.12 if inner else 0.0), 0.95)


# ---------------------------------------------------------------- the smaller parts

def cornice(c, **_):
    P = c.P
    h, y = along(c), P[..., 1]
    rgb, _m = bricks(c, h + 0.09, y, tone=-0.02)
    wash = 0.6 * c.n(0.5, 291, 3) + 0.4 * c.n(0.06, 292, 2)
    rgb = mix(rgb, ramp(0.5 + 0.9 * (c.n(0.2, 293, 3) - 0.5) + 0.2 * (c.fine - 0.5), ["SILICATE_DARK", "SILICATE", "WHITEWASH_DARK"]), (wash < 0.50) * 0.85)
    deep = 0.0
    if "side" in c.o:
        s = c.o["side"]
        deep = ss(0.085, 0.07, ((P - s.start) @ s.out)) * (y > 4.35)                     # where the bricks fell out
    rgb = mix(rgb, "MORTAR_DARK", np.asarray(deep) * 0.5)
    k = ss(0.45, 0.7, c.n((0.09, 3.0, 0.09), 294, 2))
    rgb = mix(rgb, ramp(c.fine, ["TAR", "SOOT"]), k * 0.60)
    rgb = chimney_soot(c, rgb)
    return mix(rgb, "MOSS", (c.n(0.09, 295, 3) > 0.70) * 0.5)


def fascia(c, **_):
    """A tin apron and an old board under the paper."""
    h, y = along(c), c.P[..., 1]
    board = kit.ramp(0.45 + 0.5 * (c.n((0.7, 0.04, 0.7), 301, 3) - 0.5) + 0.35 * (c.n(0.4, 302) - 0.5) + 0.15 * (c.fine - 0.5), "TAR MORTAR_DARK DIRT SILICATE_DARK WHITEWASH_DARK".split())
    piece = np.floor(h / 1.83 + 0.2)
    seam = (h / 1.83 + 0.2 - piece) * 1.83
    rust = kit.rust(c, 0.10 * (_hash(piece, piece * 0, piece * 0, 9) - 0.5))
    tin = (_hash(piece, piece * 0, piece * 0, 31) > 0.5)[..., None]
    rgb = np.where(tin, rust, board)
    rgb = mix(rgb, "COAL", (seam < 0.022) * 0.85)
    rgb = mix(rgb, "TAR", ss(0.5, 0.72, c.n((0.05, 2.0, 0.05), 303, 2)) * 0.6)
    drip = ss(4.95, 4.6, y) * 0.35
    return mix(rgb, "SOOT", drip)


def plinth(c, tag, **_):
    h, y = along(c), c.P[..., 1]
    t = 0.45 + 0.6 * (c.n(0.6, 311, 3) - 0.5) + 0.3 * (c.n(0.09, 312, 3) - 0.5) + 0.06 * c.photo("damaged_concrete_floor", 2.3) + 0.16 * (c.fine - 0.5)
    rgb = ramp(t, "TAR CONCRETE_DARK SILICATE_DARK MORTAR_GREY CONCRETE".split())
    tarred = c.n(0.8, 313, 2) + 0.35 * (c.n(0.08, 314, 3) - 0.5) - 0.5 * ss(0.28, 0.55, y)
    rgb = mix(rgb, ramp(c.fine, ["COAL", "TAR"]), (tarred > 0.36) * 0.62)                 # what is left of the black tar coat
    rgb = mix(rgb, "TAR", (np.abs(((h + 0.02 * np.sin(y * 21)) / 2.31) % 1 - 0.5) < 0.005) * 0.8)
    if "side" in c.o:
        s = c.o["side"]
        d = (c.P - s.start) @ s.out
        rgb = mix(rgb, bricks(c, h, y)[0], ss(0.085, 0.07, d) * (tag == "plinth") * (y > 0.24) * 0.85)
    if tag == "plinth_top":
        rgb = mix(rgb, ramp(c.fine, ["DIRT", "MORTAR_GREY"]), (c.n(0.1, 315, 3) > 0.45) * 0.5)
    return foot(c, rgb, y, 0.9)


def under(c, **_):
    return ramp(0.35 + 0.5 * (c.n(0.2, 321) - 0.5) + 0.3 * (c.fine - 0.5), ["COAL", "TAR", "MORTAR_DARK", "CONCRETE_DARK"])


def reveal(c, win, **_):
    y = c.P[..., 1]
    rgb = plaster(c, along(c), y, tone=0.05)
    n = c.N[..., 1].mean()
    rgb = mix(rgb, "MORTAR_DARK", (c.n(0.08, 331, 3) > 0.63) * 0.7)
    rgb = mix(rgb, ramp(c.fine, ["TAR", "MUD"]), ss(win[1] + 0.3, win[1], y + 0.1 * (c.n(0.05, 332) - 0.5)) * 0.7 * (abs(n) < 0.5))
    return rgb * (0.55 if n < -0.5 else 0.8)


def jamb(c, **_):
    y = c.P[..., 1]
    rgb = plaster(c, along(c), y)
    worn = (c.n(0.12, 341, 3) > 0.52)
    rgb = np.where(worn[..., None], bricks(c, c.P[..., 0] + 0.1, y)[0], rgb)
    rgb = mix(rgb, "TAR", np.exp(-((y - 1.1) / 0.35) ** 2) * (0.3 + 0.4 * c.n(0.1, 342)))   # hands
    return foot(c, rgb, y) * (0.6 if c.N[..., 1].mean() < -0.5 else 0.9)


def glass(c, win, kind, side, **_):
    """Opaque: the old wall stands right behind it."""
    u = c.P @ side.right - side.start @ side.right - win[0]
    y = c.P[..., 1]
    c.seed = 3 if kind in ("cracked", "gone") else 4               # depot_paint cracks every third pane
    rgb = depot_paint.glass(c) * 0.78
    hole = np.zeros(u.shape)
    if kind == "gone":                                             # half of it knocked out, a rag and ply behind
        r = np.random.default_rng(5)
        a = np.sort(r.uniform(0, 2 * np.pi, 13))
        q = r.uniform(0.13, 0.36, 13)
        hole = c.poly([(0.66 + s * np.cos(t), 0.55 + 1.15 * s * np.sin(t)) for t, s in zip(a, q)])
    if kind == "cracked":
        hole = c.poly([(0.52, 0.30), (0.71, 0.26), (0.78, 0.40), (0.66, 0.47), (0.60, 0.62), (0.53, 0.50)])
    rgb = mix(rgb, "SILICATE_LIGHT", np.clip(spread(hole, 2) - hole, 0, 1) * 0.55)
    rgb = mix(rgb, "COAL", hole * 0.96)
    if kind == "gone":
        rgb = mix(rgb, ramp(0.4 + c.n((0.4, 0.05, 0.4), 351) - 0.5 + 0.2 * c.fine, ["MUD", "WOOD_DARK", "DIRT"]), hole * (y < 1.42 + 0.1 * np.sin(u * 9)) * 0.7)
    if kind == "panes":                                            # newspaper pasted over one pane from inside
        rgb = mix(rgb, ramp(0.5 + 0.7 * (c.n(0.1, 352) - 0.5) + 0.3 * (c.fine - 0.5), ["DIRT", "WALLPAPER_DARK", "WALLPAPER"]), ((u < -0.02) & (y < 1.76)) * (c.n(0.09, 353, 2) < 0.62) * 0.55)
    e = np.minimum(np.minimum(c.u, c.w - c.u), np.minimum(c.v, c.h - c.v))
    return mix(rgb, "COAL", ss(0.16, 0.06, np.minimum(e, c.v * 0.7)) * 0.55)


def frame(c, win, **_):
    y = c.P[..., 1]
    t = 0.5 + 0.6 * (c.n(0.12, 361, 3) - 0.5) + 0.2 * (c.fine - 0.5)
    rgb = ramp(t, ["OIL_GREEN_DARK", "PAINT_GREEN_FADED", "PAINT_GREEN_FADED", "WHITEWASH_DARK"])
    bare = c.n((0.05, 0.12, 0.05), 362, 3) + 0.2 * ss(win[1] + 0.3, win[1], y) > 0.56
    rgb = np.where(bare[..., None], ramp(t, ["TAR", "WOOD_DARK", "DIRT", "SILICATE_DARK"]), rgb)
    return mix(rgb, "TAR", ss(win[1] + 0.12, win[1], y) * 0.5)


def board(c, **_):
    rgb = kit.wood(c, tone="grey", shade=-0.05)
    for a in (0.07, c.w - 0.07):
        for b in (0.05, c.h - 0.04):
            rgb = mix(rgb, "RUST", ss(0.014, 0.004, np.abs(c.u - a)) * (c.v > b) * ss(b + 0.09, b, c.v) * 0.7)
            rgb = mix(rgb, "COAL", (np.hypot(c.u - a, c.v - b) < 0.011) * 1.0)
    return rgb


def tin(c, tag, **_):
    """Zinc sheet nailed over a window; rust comes down from every nail."""
    if tag == "tin_edge":
        return kit.rust(c, -0.1)
    t = 0.45 + 0.6 * (c.n(0.3, 371, 3) - 0.5) + 0.06 * c.photo("rusty_metal_sheet", 1.2) + 0.16 * (c.fine - 0.5)
    rgb = ramp(t, ["SILICATE_DARK", "LEAD_GREY", "MORTAR_GREY", "ETERNIT"])
    pts = [(a, b) for b in (0.04, c.h - 0.05) for a in np.linspace(0.05, c.w - 0.05, 5)] + [(0.04, c.h * 0.5), (c.w - 0.04, c.h * 0.45)]
    bare = np.maximum(ss(0.55, 0.64, 0.6 * c.n(0.25, 372, 3) + 0.4 * c.n(0.05, 373, 2) + 0.25 * ss(0.35, 0.0, c.h - c.v)), 0)
    for a, b in pts:
        bare = np.maximum(bare, np.hypot(c.u - a, c.v - b) < 0.02 + 0.012 * c.fine)
    run_ = depot_paint.runs(bare, 0.11 * c.dens * kit.SS, 0.93 + 0.07 * c.n((0.02, 9.0, 0.02), 374))
    rgb = mix(rgb, "RUST", run_ * 0.65)
    rgb = rgb * (1 - bare[..., None]) + kit.rust(c, 0.05) * bare[..., None]
    rgb = mix(rgb, "MORTAR_DARK", (np.abs(c.u - c.w * 0.62 - 0.02 * np.sin(c.v * 5)) < 0.008) * 0.6)                        # an old fold
    for a, b in pts:
        rgb = mix(rgb, "COAL", (np.hypot(c.u - a, c.v - b) < 0.010) * 0.9)
    return rgb


def sill(c, win, **_):
    t = 0.55 + 0.6 * (c.n(0.15, 381, 3) - 0.5) + 0.2 * (c.fine - 0.5)
    rgb = ramp(t, "CONCRETE_DARK SILICATE_DARK CONCRETE WHITEWASH_DARK SILICATE_LIGHT".split())
    rgb = mix(rgb, "TAR", ss(0.48, 0.7, c.n((0.05, 0.4, 0.05), 382, 2)) * (0.7 if abs(c.N[..., 1].mean()) < 0.5 else 0.35))
    return mix(rgb, "MOSS", (c.n(0.07, 383, 2) > 0.72) * 0.55)


def chimney_soot(c, rgb):
    d = np.hypot(c.P[..., 0] - 1.55, c.P[..., 2] - 8.35)
    return mix(rgb, "COAL", ss(1.9, 0.25, d + 0.8 * (c.n(0.3, 391, 3) - 0.5)) * 0.60)


def roof(c, tag="roof", **_):
    """Tar paper in uneven strips across the building, lapped and patched, gone grey, moss where it stays wet."""
    P = c.P
    x, y, z = P[..., 0], P[..., 1], P[..., 2]
    q = z + 0.05 * (c.n((0.5, 9.0, 0.5), 401) - 0.5)
    strip = np.floor(q / 0.92)
    s = q / 0.92 - strip
    own = _hash(strip, strip * 0, strip * 0, 17)
    t = 0.40 + 0.30 * (own - 0.5) + 0.65 * (c.n(1.1, 402, 3) - 0.5) + 0.25 * (c.n(0.09, 403, 2) - 0.5) + 0.2 * (c.fine - 0.5)
    rgb = ramp(t, ["FELT_BLACK", "TAR", "FELT_GREY", "FELT_GREY", "CONCRETE_DARK"])
    rgb = mix(rgb, "COAL", (s < 0.03) * 0.85)
    rgb = mix(rgb, "FENCE_GREY", ((s > 0.03) & (s < 0.09)) * (c.fine > 0.4) * 0.35)
    for a, b, w, d in ((1.0, 11.0, 0.9, 0.6), (4.8, 9.0, 1.2, 0.8), (3.0, 13.4, 0.7, 0.9), (5.4, 2.4, 1.1, 0.7), (2.2, 4.4, 0.6, 0.8)):
        m = (np.abs(x - a) < w / 2) & (np.abs(z - b - 0.08 * (x - a)) < d / 2)
        rgb = mix(rgb, ramp(c.fine, ["COAL", "FELT_BLACK"]), m * 0.7)
        rgb = mix(rgb, "COAL", (np.maximum(np.abs(x - a) - w / 2, np.abs(z - b - 0.08 * (x - a)) - d / 2) < 0.03) * ~m * 0.6)
    edge = np.minimum(np.abs(x), np.abs(7 - x)) if x.mean() > 0 else np.full(x.shape, 0.4)
    grow = c.n(0.22, 404, 3) + 0.30 * ss(0.9, 0.0, edge) + 0.18 * ss(9, 14.5, z)
    rgb = mix(rgb, ramp(c.fine * 0.6 + 0.6 * c.n(0.04, 405) - 0.1, ["GRASS_DARK", "MOSS", "MOSS_LIGHT"]), (grow > 0.76) * 0.7)
    return chimney_soot(c, rgb)


def paper_edge(c, tag, **_):
    rgb = ramp(0.45 + 0.6 * (c.n(0.12, 411, 3) - 0.5) + 0.3 * (c.fine - 0.5), ["COAL", "FELT_BLACK", "TAR", "FELT_GREY"])
    if tag == "paper_under":
        return rgb * 0.8
    return mix(rgb, "FENCE_GREY", (c.n(0.06, 412, 2) > 0.66) * 0.4)


def gable(c, box, side, **_):
    u, y = box[0] + c.u, box[3] - c.v
    rgb, _m = bricks(c, along(c) + 0.07, y - 0.02, tone=0.0)
    wash = 0.6 * c.n(0.6, 421, 3) + 0.4 * c.n(0.07, 422, 2)
    rgb = mix(rgb, ramp(0.5 + 0.8 * (c.n(0.3, 423, 3) - 0.5), ["SILICATE_DARK", "SILICATE", "WHITEWASH_DARK"]), (wash < 0.44) * 0.75)
    rgb = mix(rgb, ramp(c.fine, ["TAR", "SOOT"]), ss(0.44, 0.75, 0.55 * c.n((0.16, 1.1, 0.16), 424, 3) + 0.45 * c.n(0.45, 426, 3)) * 0.75)
    return mix(rgb, "MOSS", (c.n(0.10, 425, 3) > 0.66) * 0.55)


def gable_top(c, **_):
    rgb = ramp(0.45 + 0.7 * (c.n(0.12, 431, 3) - 0.5) + 0.25 * (c.fine - 0.5), ["TAR", "MORTAR_DARK", "SILICATE_DARK", "SILICATE"])
    return mix(rgb, "MOSS", (c.n(0.08, 432, 3) > 0.58) * 0.65)


def chimney(c, top, **_):
    """Dark red brick, furred with soot from the top down; lime mortar has leaked out of it."""
    h, y = along(c), c.P[..., 1]
    row = np.floor(y / 0.082)
    x = h / 0.235 + 0.5 * (row % 2)
    own = _hash(np.floor(x), row, row * 0, 77)
    joint = ((x % 1) * 0.235 < 0.018) | ((y / 0.082) % 1 < 0.22)
    t = 0.45 + 0.6 * (own - 0.5) + 0.3 * (c.n(0.07, 441, 2) - 0.5) + 0.2 * (c.fine - 0.5)
    rgb = np.where(joint[..., None], ramp(0.3 + 0.5 * c.fine, ["SOOT", "MORTAR_DARK"]), ramp(t, ["BRICK_SOOT", "BRICK_DARK", "BRICK_DARK", "BRICK_RED"]))
    rgb = mix(rgb, "MORTAR_GREY", (c.n((0.06, 0.5, 0.06), 442, 2) > 0.70) * 0.5)
    return mix(rgb, "COAL", ss(top - 0.75, top + 0.1, y + 0.35 * (c.n(0.12, 443, 3) - 0.5)) * 0.72)


def flue(c, **_):
    return ramp(0.3 + 0.4 * (c.fine - 0.5), ["COAL", "GUARD_BOOTS", "TAR"])


def metal(c, tag, **_):
    """Zinc sheet: gutters, vents. Rust from below and at the joints."""
    if tag == "iron":
        return kit.rust(c, -0.05)
    y = c.P[..., 1]
    t = 0.45 + 0.7 * (c.n(0.25, 451, 3) - 0.5) + 0.18 * (c.fine - 0.5)
    rgb = ramp(t, ["CONCRETE_DARK", "LEAD_GREY", "MORTAR_GREY", "ETERNIT"])
    hold = 0.6 * c.n(0.3, 452, 3) + 0.4 * c.n(0.05, 453, 2) + (0.10 if tag == "gutter_in" else 0.0)
    bare = (hold > 0.50).astype(float)
    if tag == "louvre":                                            # slats
        k = (c.v % 0.075) < 0.028
        bars = k & (c.u > 0.06) & (c.u < c.w - 0.06) & (c.v > 0.07)
        rgb = mix(rgb, "COAL", bars * 0.9)
    rgb = rgb * (1 - bare[..., None]) + kit.rust(c, 0.04) * bare[..., None]
    seam = along(c) if tag.startswith("gutter") else y
    rgb = mix(rgb, "TAR", (((seam + 0.3) % 1.37) < 0.02) * 0.7)
    if tag == "gutter_in":
        rgb = mix(rgb, ramp(c.fine, ["MUD", "MOSS"]), (c.n(0.12, 454, 3) > 0.45) * 0.7)
    return chimney_soot(c, rgb) if tag == "vent" else rgb


def beam(c, **_):
    return mix(kit.concrete(c), ramp(c.fine, ["TAR", "MORTAR_DARK"]), ss(0.42, 0.7, c.n((0.09, 0.6, 0.09), 461, 2)) * 0.6)


def slab(c, **_):
    x, z = c.P[..., 0], c.P[..., 2]
    t = 0.42 + 0.6 * (c.n(0.4, 471, 3) - 0.5) + 0.25 * (c.n(0.06, 472, 2) - 0.5) + 0.07 * c.photo("damaged_concrete_floor", 1.9) + 0.15 * (c.fine - 0.5)
    rgb = ramp(t, ["TAR", "CONCRETE_DARK", "SILICATE_DARK", "MORTAR_GREY"])
    rgb = mix(rgb, ramp(c.fine, ["MUD", "DIRT"]), ss(0.15, 0.7, np.abs(z - 10.5) + 0.4 * (c.n(0.12, 473, 3) - 0.5)) * 0.75)    # swept clean only where people walk
    return mix(rgb, "TAR", (np.abs(z - 10.1 - 0.12 * np.sin(x * 5 + 1) - 0.1 * x) < 0.009) * 0.85)


def boards_under(c, **_):
    z = c.P[..., 2]
    k = np.floor(z / 0.17)
    t = 0.38 + 0.4 * (_hash(k, k * 0, k * 0, 3) - 0.5) + 0.4 * (c.n((0.6, 0.6, 0.03), 481, 2) - 0.5) + 0.2 * (c.fine - 0.5)
    rgb = ramp(t, ["COAL", "TAR", "WOOD_DARK", "DIRT"])
    rgb = mix(rgb, "SILICATE_DARK", (c.n(0.12, 482, 3) > 0.72) * 0.4)                    # mould
    return mix(rgb, "COAL", (z / 0.17 - k < 0.09) * 0.95)


def loose(c, **_):
    return mix(kit.brick(c), "TAR", np.full(c.u.shape, 0.25))


PAINTERS = dict(wall=wall, porch=porch, cornice=cornice, fascia=fascia, plinth=plinth, plinth_top=plinth, under=under, reveal=reveal, jamb=jamb, porch_jamb=jamb,
                glass=glass, frame=frame, board=board, tin=tin, tin_edge=tin, sill=sill, roof=roof, upstand=paper_edge, paper_edge=paper_edge, paper_under=paper_edge,
                gable=gable, gable_top=gable_top, chimney=chimney, flue=flue, vent=metal, louvre=metal, gutter=metal, gutter_in=metal, iron=metal, beam=beam, slab=slab,
                boards_under=boards_under, loose=loose)


def canteen(c, tag="wall", **o):
    if tag not in ("wall", "gable", "porch", "glass", "reveal", "frame", "sill"):
        o.pop("side", None), o.pop("box", None), o.pop("win", None)
    return PAINTERS[tag](c, tag=tag, **o)
