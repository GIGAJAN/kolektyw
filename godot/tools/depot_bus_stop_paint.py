"""Paint for the old bus stop by the station (#1152), set "bus_stop" of bake_depot_props.py. Shapes: depot_bus_stop_shapes.py.

One story: the roof leaks at its broken corner, so the damp comes from above, the mosaic let go there first, and rust runs down from
every bar the concrete no longer covers. Every stain is laid out over the whole stop by c.P: x to the right as you look from the road,
y up from the ground, z from the back towards the road (metres). Colours: palette names only.
"""
import numpy as np
import cellar_props_kit as kit
from cellar_props_kit import _hash, mix, n3, ramp, ss
from depot_paint import seg
from depot_water_paint import green, lime, streak

kit.LETTERS.setdefault("Й", kit.LETTERS["И"] + [[(.3, 1.75), (.5, 1.6), (.72, 1.75)]])
kit.LETTERS.setdefault("№", [[(0, 0), (.05, 1.4), (.55, 0), (.6, 1.4)], [(.75, .9), (.95, .9), (.95, .5), (.75, .5), (.75, .9)], [(.72, .25), (1, .25)]])
kit.LETTERS.setdefault("Λ", [[(.05, 0), (.48, 1.4), (.92, 0)]])         # a pointed Л: the kit's own reads as Д on a worn plate
CAST = ["CONCRETE_DARK", "SILICATE_DARK", "CONCRETE", "CONCRETE_LIGHT"]
BLUE = ["GUARD_OLD_COAT", "GUARD_OLD_CAP_CROWN", "GUARD_OLD_CAP_TOP", "LEAD_GREY"]
CREAM = ["WHITEWASH_DARK", "SILICATE_LIGHT", "PLASTER"]
LEAF = ("VARNISH", "WOOD", "DIRT", "WALLPAPER_DARK", "WOOD_DARK", "FLOORBOARDS", "RUST_BRIGHT")
TOP = 2.35                                                         # underside of the roof
LEAK = 4.9                                                         # x of the broken roof corner: that end is the wettest


def cast(c, tone=0.0):
    t = 0.50 + tone + 0.55 * (c.n(0.55, 401, 3) - 0.5) + 0.35 * (c.n(0.09, 402, 3) - 0.5) + 0.16 * (c.fine - 0.5)
    rgb = ramp(t, CAST)
    return mix(rgb, "CONCRETE_DARK", (c.n(0.022, 403, 1) > 0.80) * 0.55)                    # air holes of the casting


def spall(c, rgb, a, b, at, size, bars=(), drop=0.5):
    """The cover came off: a ragged hollow, the bars in it, rust running down. a, b = metres across and up; bars = offsets of the upright ones."""
    d = np.hypot((a - at[0]) / size[0], (b - at[1]) / size[1]) + 0.9 * (c.n(0.07, 411, 3) - 0.5)
    rgb = mix(rgb, "CONCRETE_LIGHT", ((d > 0.94) & (d < 1.10)) * 0.55)
    hole = d < 0.96
    rgb = np.where(hole[..., None], ramp(0.45 + 0.8 * (c.n(0.03, 412, 2) - 0.5) + 0.5 * (c.fine - 0.5), ["MORTAR_DARK", "CONCRETE_DARK", "BALLAST", "MORTAR_GREY"]), rgb)
    rgb = mix(rgb, "TAR", hole * (d > 0.74) * (b > at[1]) * 0.6)     # its upper lip throws a shade
    for q in bars:
        line = np.abs(a - at[0] - q - 0.02 * np.sin(b * 9 + q * 40))
        rgb = mix(rgb, ramp(c.fine, ["WOOD_DARK", "RUST", "RUST_BRIGHT"]), (line < 0.009) * hole)
        rgb = mix(rgb, "COAL", (np.abs(line - 0.013) < 0.004) * hole * 0.6)
        if drop:
            rgb = streak(c, rgb, a - at[0] - q, b, at[1] - size[1] * 0.4, drop * (0.7 + 6 * abs(q)), 0.035, "RUST", 0.75)
    for q in (0.25, -0.35):
        rgb = mix(rgb, "RUST", (np.abs(b - at[1] - q * size[1]) < 0.008) * hole)
    return rgb


def weather(c, rgb, across, runs=14, seed=1, wet=1.0):
    """Upright faces: damp from under the roof, long runs, moss at the foot; most at the leaking end."""
    x, y = c.P[..., 0], c.P[..., 1]
    near = 0.45 + 0.75 * ss(1.6, 0.0, np.abs(x - LEAK))
    hang = (TOP - y) + 0.75 * (c.n((0.16, 0.8, 0.16), 421, 3) - 0.5)
    rgb = mix(rgb, ramp(c.fine, ["TAR", "SOOT", "CINDER"]), ss(0.62 * near, 0.0, hang) * 0.62 * wet)
    q = np.random.default_rng(seed)
    lo, hi = across.min(), across.max()
    for i in range(runs):
        at, ln = q.uniform(lo, hi), q.uniform(0.35, 1.7)
        rgb = streak(c, rgb, across - at, y, TOP, ln, q.uniform(0.012, 0.05), ("SOOT", "TAR", "WHITEWASH_DARK", "WOOD_DARK")[i % 4], 0.5 * wet)
    return green(c, rgb, y - 0.1, 0.36, 0.65)


def outside(c, side=False, **_):
    """The outer faces: panels cast with gravel in their skin, joints pointed by hand, steel plates that tie them."""
    x, y, z = c.P[..., 0], c.P[..., 1], c.P[..., 2]
    a = z if side else x
    rgb = cast(c, -0.02)
    i, j = np.floor(a / 0.027 + 0.6 * c.n(0.05, 431)), np.floor(y / 0.027 + 0.6 * c.n(0.05, 432))
    own = _hash(i, j, i * 0, 43)
    keep = c.n(0.30, 433, 3) < 0.66                                # where the skin with the gravel still holds
    rgb = mix(rgb, ramp((own * 7) % 1, ["CONCRETE_DARK", "BALLAST", "CONCRETE_LIGHT", "SILICATE", "SILICATE_LIGHT", "DIRT"]), keep * (own > 0.42) * 0.62)
    seams = (0.36,) if side else (2.2, 3.6)
    for k, s in enumerate(seams):
        d = np.abs(a - s + 0.012 * (c.n(0.10, 434) - 0.5))
        rgb = mix(rgb, ramp(c.fine, ["MORTAR_GREY", "CONCRETE_DARK"]), (d < 0.030 + 0.02 * (c.n(0.06, 435) - 0.5)) * 0.8)
        rgb = mix(rgb, "COAL", (d < 0.006) * (c.n(0.2, 436) > 0.38) * 0.9)
        for h in (0.62, 1.86):                                     # the welded tie plates
            on = (np.abs(a - s) < 0.075) & (np.abs(y - h - 0.02 * k) < 0.045)
            rgb = np.where(on[..., None], ramp(0.5 + 0.8 * (c.n(0.04, 438) - 0.5) + 0.4 * (c.fine - 0.5), ["SOOT", "WOOD_DARK", "RUST", "FLOORBOARDS"]), rgb)
            t = np.random.default_rng(int(s * 100 + h * 10))
            for q in (-0.05, 0.0, 0.055):
                rgb = streak(c, rgb, a - s - q - t.uniform(-0.02, 0.02), y, h - 0.03, t.uniform(0.15, 0.95), t.uniform(0.008, 0.028), ("RUST", "WOOD_DARK", "FLOORBOARDS")[t.integers(3)], 0.7)
    if side and x.mean() > 3:
        rgb = spall(c, rgb, a, y, (1.72, 1.62), (0.17, 0.26), (0.02, 0.09), 0.9)
    elif not side:
        rgb = spall(c, rgb, a, y, (4.55, 1.98), (0.30, 0.17), (-0.13, 0.05, 0.17), 0.8)
        rgb = spall(c, rgb, a, y, (1.25, 0.40), (0.20, 0.13), (-0.05, 0.09), 0.2)
        crack = np.abs(a - 2.95 - 0.22 * np.sin(y * 2.6) - 0.20 * (c.n(0.14, 437, 3) - 0.5)) < 0.006
        rgb = mix(rgb, "COAL", crack * (y < 1.75) * 0.9)
    return weather(c, rgb, a, 16 if not side else 7, 5)


def coat(c, tones, lost, under):
    """Oil paint or whitewash on concrete: it goes in ragged flakes with a pale torn rim and a dark shade under it."""
    rgb = ramp(0.52 + 0.55 * (c.n(0.40, 441) - 0.5) + 0.35 * (c.n(0.08, 442, 3) - 0.5) + 0.18 * (c.fine - 0.5), tones)
    hold = 0.62 * c.n(0.26, 443, 3) + 0.26 * c.n(0.05, 444, 2) + 0.12 * c.fine + lost
    bare = hold > 0.64
    rgb = mix(rgb, "SILICATE_LIGHT", ((hold > 0.61) & ~bare) * 0.45)
    lip = np.clip(bare.astype(float) - np.roll(bare.astype(float), 1, 0), 0, 1)
    return mix(np.where(bare[..., None], under, rgb), "TAR", lip * 0.5)


def painted(c, lost=0.0):
    """Inside faces: dull blue oil paint to shoulder height, whitewash over it, a crooked line between."""
    y = c.P[..., 1]
    under = cast(c, 0.02)
    low = coat(c, BLUE, lost + 0.10 * ss(0.7, 0.2, y), under)
    high = coat(c, CREAM, lost + 0.02, under)
    line = 1.32 + 0.012 * np.sin(c.P[..., 0] * 2 + c.P[..., 2] * 3.1)
    rgb = np.where((y < line)[..., None], low, high)
    return mix(rgb, "GUARD_OLD_COAT_DARK", (np.abs(y - line) < 0.011) * (c.n(0.09, 445, 2) < 0.62) * 0.8)


def inside(c, left=False, **_):
    y, z = c.P[..., 1], c.P[..., 2]
    rgb = painted(c, 0.0 if left else 0.05)
    if left:                                                       # somebody had a nail and a lot of time
        for i, (word, u, v, s) in enumerate((("ВИТЯ", 0.26, 1.10, 0.105), ("ЖДАΛ ТУТ", 0.24, 1.29, 0.095))):
            cut = c.text(word, u, v, s, 0.014, 11 + i, 0.035)
            rgb = mix(rgb, "SILICATE_LIGHT", cut * (c.fine > 0.12) * 0.95)
        tally = [[(0.30 + 0.035 * k, 1.50), (0.305 + 0.035 * k, 1.60)] for k in range(5)] + [[(0.27, 1.58), (0.47, 1.52)]]
        rgb = mix(rgb, "SILICATE_LIGHT", c.strokes(tally, 0.010) * 0.85)
        rgb = spall(c, rgb, z, y, (1.80, 0.42), (0.13, 0.20), (0.03,), 0.15)
    else:
        rgb = spall(c, rgb, z, y, (1.76, 1.66), (0.15, 0.24), (0.03, 0.09), 0.9)
    rgb = mix(rgb, "SOOT", ss(0.55, 0.75, c.n(0.18, 451, 3)) * ss(0.35, 0.0, np.abs(y - 1.05)) * 0.35)   # shoulders
    return weather(c, rgb, z, 7, 21 + left)


# ---------------------------------------------------------------- the mosaic
STEP, MX, MY, COLS, ROWS = 0.04, 1.03, 0.62, 94, 38                # tile, left foot of the picture, how many


def _picture(X, Y):
    """Colour name index per tile. X, Y = metres in the picture. A bus drives to the sun; it never got there."""
    names = ["PLASTER", "SILICATE_LIGHT", "GUARD_OLD_CAP_TOP", "GUARD_OLD_COAT", "BRICK", "BRICK_LIGHT", "MORTAR_DARK", "TAR", "WHITEWASH_LIGHT", "BRICK_DARK", "WALLPAPER", "BRICK_RED"]
    k = {n: i for i, n in enumerate(names)}
    W, H = COLS * STEP, ROWS * STEP
    out = np.where(n3(np.dstack([X, Y, X * 0]), 0.35, 461, 2) > 0.55, k["SILICATE_LIGHT"], k["PLASTER"])
    sx, sy = 2.92, 0.74
    r, th = np.hypot(X - sx, Y - sy), np.arctan2(Y - sy, X - sx)
    out = np.where((r < 0.86) & (r > 0.50) & (np.floor(th / (np.pi / 9)) % 2 == 0), k["WALLPAPER"], out)
    out = np.where(r < 0.43, k["BRICK"], out)
    out = np.where(r < 0.27, k["BRICK_RED"], out)
    out = np.where(Y < 0.62 + 0.15 * np.sin(X * 1.9 + 0.3), k["GUARD_OLD_CAP_TOP"], out)
    out = np.where(Y < 0.44 + 0.10 * np.sin(X * 2.3 + 2.6), k["GUARD_OLD_COAT"], out)
    out = np.where(Y < 0.32, k["MORTAR_DARK"], out)
    out = np.where((Y > 0.24) & (Y < 0.28) & ((X % 0.32) < 0.16), k["WHITEWASH_LIGHT"], out)
    wave = Y + 0.035 * np.sin(X * 14)
    out = np.where(Y < 0.20, np.where((wave % 0.12) < 0.05, k["PLASTER"], k["GUARD_OLD_CAP_TOP"]), out)
    for bx, by in ((0.55, 1.22), (0.86, 1.08), (2.02, 1.26)):      # birds
        d = np.abs(X - bx)
        out = np.where((d < 0.13) & (np.abs(Y - by - 0.55 * d) < 0.024), k["GUARD_OLD_COAT"], out)
    x0, x1, y0, y1 = 0.60, 2.08, 0.36, 1.00
    body = (X > x0) & (X < x1) & (Y > y0) & (Y < y1) & ~((Y > y1 - 0.05) & ((X < x0 + 0.05) | (X > x1 - 0.09)))
    out = np.where(body, k["BRICK"], out)
    out = np.where(body & (Y < 0.44), k["BRICK_DARK"], out)
    out = np.where(body & (Y > 0.56) & (Y < 0.60), k["WHITEWASH_LIGHT"], out)
    pane = (X - x0 - 0.06) % 0.24
    glass = body & (Y > 0.70) & (Y < 0.91) & (pane > 0.03) & (X > x0 + 0.06) & (X < x1 - 0.05)
    out = np.where(glass, k["WHITEWASH_LIGHT"], out)
    out = np.where(glass & (np.abs(pane - 0.135) < 0.045) & (Y < 0.83), k["GUARD_OLD_COAT"], out)       # everybody had a seat
    for wx in (0.94, 1.76):
        q = np.hypot(X - wx, Y - 0.38)
        out = np.where(q < 0.125, k["TAR"], out)
        out = np.where(q < 0.05, k["PLASTER"], out)
    out = np.where((X > x1 - 0.07) & (X < x1) & (Y > 0.46) & (Y < 0.53), k["WALLPAPER"], out)
    rim = np.minimum.reduce([X, W - X, Y, H - Y])
    out = np.where(rim < 0.08, k["GUARD_OLD_CAP_TOP"], out)
    out = np.where((rim < 0.04) & (np.floor((X + Y) / STEP) % 4 == 0), k["BRICK"], out)
    return names, out


def mosaic(c, **_):
    x, y = c.P[..., 0], c.P[..., 1]
    rgb = painted(c, 0.02)
    i, j = np.floor((x - MX) / STEP), np.floor((y - MY) / STEP)
    X, Y = (i + 0.5) * STEP, (j + 0.5) * STEP
    there = (i >= 0) & (i < COLS) & (j >= 0) & (j < ROWS)
    fu, fv = (x - MX) / STEP - i, (y - MY) / STEP - j
    own, other = _hash(i, j, i * 0, 463), _hash(i, j, i * 0, 467)
    # the bed it was stuck to: mortar with the print of every tile still in it
    bed = ramp(0.45 + 0.8 * (c.n(0.12, 462, 3) - 0.5) + 0.35 * (c.fine - 0.5), ["MORTAR_DARK", "CONCRETE_DARK", "CONCRETE_DARK", "MORTAR_GREY"])
    bed = mix(bed, "SILICATE", ((fu < 0.22) | (fv < 0.22)) * (c.n(0.25, 464) > 0.35) * 0.45)
    names, which = _picture(X, Y)
    pal = np.array([kit.PAL[n] for n in names])
    tile = pal[which] * (0.70 + 0.26 * own)[..., None]
    tile = mix(tile, "SILICATE_DARK", 0.10 + 0.28 * c.n(0.3, 465, 2))             # thirty winters of dust
    tile = mix(tile, "WHITEWASH_LIGHT", (fu > 0.2) * (fu < 0.45) * (fv > 0.75) * (own > 0.6) * 0.30)
    tile = np.where(((fu < 0.20) | (fv < 0.20))[..., None], ramp(c.fine, ["MORTAR_DARK", "CONCRETE_DARK"]), tile)
    # what fell: whole fields of it, first under the leak, then the front of the bus, then where backs lean
    P = np.dstack([X, Y, X * 0])
    gone = 0.62 * n3(P, 0.42, 468, 3) + 0.16 * other + 0.10 * n3(P, 0.12, 469, 2)
    gone = gone + 0.42 * ss(1.25, 0.2, np.hypot((X - 3.75) * 0.8, Y - 1.5)) + 0.45 * ss(0.44, 0.16, np.hypot((X - 2.12) * 0.9, Y - 0.62))
    gone = gone + 0.10 * ss(0.30, 0.05, Y) - 0.22 * ss(0.85, 0.45, np.hypot((X - 1.15) * 0.8, Y - 0.70)) - 0.10 * ss(0.5, 0.3, np.hypot(X - 2.92, Y - 0.74))
    lost = gone > 0.525
    pic = np.where(lost[..., None], bed, tile)
    deep = lost & (gone + 0.35 * (c.n(0.10, 470, 3) - 0.5) > 0.83)               # here the bed came away too
    pic = np.where(deep[..., None], cast(c, -0.08), pic)
    up = np.clip(np.roll(~lost & there, 2, 0) & lost, 0, 1)
    pic = mix(pic, "TAR", up * 0.6)                                               # the tiles above throw a thin shade
    rgb = np.where(there[..., None], pic, rgb)
    edge = np.minimum.reduce([x - MX, MX + COLS * STEP - x, y - MY, MY + ROWS * STEP - y])
    rgb = mix(rgb, "MORTAR_GREY", ((edge < 0) & (edge > -0.022)) * 0.8)
    for h, k in ((1.02, 0.45), (0.85, 0.25)):                                     # greasy where heads and backs rested
        for s in (2.35, 3.65):
            rgb = mix(rgb, "SOOT", ss(0.26, 0.05, np.hypot((x - s) * 0.9, y - h) + 0.2 * (c.n(0.08, 471, 3) - 0.5)) * k)
    rgb = weather(c, rgb, x, 13, 33)
    return lime(c, rgb, ss(0.30, 0.10, np.abs(x - 4.35 - 0.10 * np.sin(y * 4)) + 0.25 * (c.n((0.05, 0.5, 0.05), 472, 2) - 0.5)) * ss(0.9, 1.5, y) * 0.9, 0.55)


# ---------------------------------------------------------------- slab and roof
def leaves(c, rgb, spots, seed):
    """Fallen leaves: spots = (x, z, spread, how many)."""
    x, z = c.P[..., 0], c.P[..., 2]
    q = np.random.default_rng(seed)
    for px, pz, wide, count in spots:
        for i in range(count):
            u, v = px + q.normal(0, wide), pz + q.normal(0, wide * 0.6)
            a, ln = q.uniform(0, np.pi), q.uniform(0.024, 0.048)
            s, t = (x - u) * np.cos(a) + (z - v) * np.sin(a), -(x - u) * np.sin(a) + (z - v) * np.cos(a)
            shade = (np.abs(s - 0.006) / ln + np.abs(t - 0.008) / (ln * 0.6)) < 1.15
            rgb = mix(rgb, "MUD", shade * 0.6)
            m = (np.abs(s) / ln + np.abs(t) / (ln * 0.6)) < 1
            tone = kit.PAL[LEAF[q.integers(len(LEAF))]] * q.uniform(0.85, 1.3)
            rgb = np.where(m[..., None], tone * (0.85 + 0.3 * c.fine[..., None]), rgb)
            rgb = mix(rgb, "WOOD_DARK", m * (np.abs(t) < 0.004) * 0.5)
    return rgb


def butts(c, rgb, spots, seed):
    x, z = c.P[..., 0], c.P[..., 2]
    q = np.random.default_rng(seed)
    for px, pz, wide, count in spots:
        for _ in range(count):
            u, v, a = px + q.normal(0, wide), pz + q.normal(0, wide), q.uniform(0, np.pi)
            s, t = (x - u) * np.cos(a) + (z - v) * np.sin(a), -(x - u) * np.sin(a) + (z - v) * np.cos(a)
            rgb = mix(rgb, "MUD", (np.abs(s) < 0.026) * (np.abs(t - 0.006) < 0.008) * 0.7)
            rgb = mix(rgb, "WHITEWASH_LIGHT", (np.abs(s) < 0.024) * (np.abs(t) < 0.0065) * 0.95)
            rgb = mix(rgb, "VARNISH_LIGHT", (s > 0.004) * (s < 0.024) * (np.abs(t) < 0.0065) * 0.95)
    return rgb


def floor(c, **_):
    """The slab: trodden smooth in front of the bench, washed out to its gravel where the roof drips, dead leaves blown into the corners."""
    x, z = c.P[..., 0], c.P[..., 2]
    wide, small = c.n(0.6, 481, 3), c.n(0.07, 482, 3)
    rgb = cast(c, -0.10)
    rgb = mix(rgb, ramp(c.fine, ["DIRT", "CINDER", "MUD"]), ss(0.45, 0.75, wide) * 0.55)
    tread = ss(1.2, 0.3, np.hypot((x - 2.9) * 0.55, (z - 1.45) * 1.2) + 0.5 * (small - 0.5))
    rgb = mix(rgb, "CONCRETE", tread * 0.40)
    drip = np.abs(z - 2.36 - 0.03 * (c.n(0.2, 483) - 0.5))         # under the roof's front edge
    stones = ramp((_hash(np.floor(x / 0.021), np.floor(z / 0.021), x * 0, 48) * 5) % 1, ["BALLAST", "CONCRETE_LIGHT", "SILICATE_DARK", "MUD", "SILICATE_LIGHT"])
    worn = (drip < 0.02 + 0.10 * c.n(0.16, 486, 3) - 0.04 * (small < 0.4)) & (c.n(0.4, 489) > 0.36) & (x > 0.5) & (x < 5.3)
    rgb = np.where(worn[..., None], 0.5 * stones + 0.5 * rgb, rgb)
    wet = ss(0.75, 0.25, np.hypot((x - 4.75) * 0.9, (z - 2.05) * 1.3) + 0.6 * (small - 0.5))
    rgb = mix(rgb, "TAR", wet * 0.65)                                # what comes through the broken corner
    for line, k in (([(0.0, 1.35), (0.9, 1.22), (1.9, 1.40), (2.7, 1.28), (3.4, 1.62), (3.9, 2.6)], 0.008), ([(2.7, 1.28), (2.95, 0.75), (2.85, 0.35)], 0.006), ([(4.95, 0.9), (5.4, 0.72)], 0.007)):
        d = seg(x + 0.09 * (c.n(0.09, 484, 3) - 0.5), z + 0.09 * (c.n(0.09, 485, 3) - 0.5), line)
        rgb = mix(rgb, ramp(c.fine, ["MOSS", "GRASS_DARK", "MUD"]), (d < 0.035) * (small > 0.55) * 0.8)
        rgb = mix(rgb, "COAL", (d < k) * 0.95)
    rim = np.minimum.reduce([x, 5.4 - x, 2.6 - z, z]) + 0.12 * (small - 0.5)
    rgb = mix(rgb, ramp(c.fine, ["MOSS", "MUD", "GRASS_DARK", "DIRT"]), (rim < 0.07) * 0.8)
    q = np.random.default_rng(9)
    for _ in range(26):                                             # spat-out gum and oil
        rgb = mix(rgb, "TAR", (np.hypot(x - q.uniform(1, 4.8), z - q.uniform(0.9, 2.5)) < q.uniform(0.008, 0.022)) * 0.6)
    rgb = leaves(c, rgb, ((1.12, 0.52, 0.16, 46), (1.25, 0.9, 0.22, 16), (4.70, 0.50, 0.13, 22), (3.0, 0.45, 0.8, 18), (5.2, 1.2, 0.25, 14), (0.7, 0.9, 0.3, 12), (2.6, 1.9, 1.2, 10)), 71)
    return butts(c, rgb, ((0.42, 1.02, 0.17, 13), (2.2, 1.12, 0.18, 9), (3.5, 1.18, 0.22, 8), (1.15, 0.75, 0.10, 5)), 73)


def slab_edge(c, **_):
    y = c.P[..., 1]
    rgb = cast(c, -0.12)
    rgb = mix(rgb, ramp(c.fine, ["BALLAST", "CONCRETE_LIGHT", "MORTAR_GREY"]), (c.n(0.06, 487, 3) > 0.60) * 0.7)
    return mix(rgb, ramp(c.fine, ["MUD", "MOSS", "DIRT"]), ss(0.07, 0.03, y + 0.06 * (c.n(0.08, 488, 3) - 0.5)) * 0.85)


def felt(c, **_):
    """Tar paper on the roof: three lengths, lapped, patched once, moss along the laps."""
    x, z = c.P[..., 0], c.P[..., 2]
    small = c.n(0.08, 491, 3)
    rgb = ramp(0.45 + 0.8 * (c.n(0.5, 492, 3) - 0.5) + 0.4 * (small - 0.5) + 0.25 * (c.fine - 0.5), ["FELT_BLACK", "TAR", "FELT_GREY", "CINDER"])
    for s in (0.82, 1.66):
        d = z - s - 0.012 * np.sin(x * 3) - 0.03 * (c.n(0.3, 493) - 0.5)
        rgb = mix(rgb, "COAL", (np.abs(d) < 0.014) * 0.9)
        rgb = mix(rgb, ramp(c.fine, ["MOSS", "MOSS_LIGHT", "GRASS_DARK"]), (d < 0) * (d > -0.16) * (small > 0.56) * 0.85)
    patch = (np.abs(x - 3.7 + 0.1 * z) < 0.36) & (np.abs(z - 1.2 - 0.06 * x + 0.2) < 0.26)
    rgb = np.where(patch[..., None], ramp(0.3 + 0.5 * small, ["COAL", "FELT_BLACK", "TAR"]), rgb)
    return leaves(c, rgb, ((1.6, 0.4, 0.4, 24), (4.2, 1.4, 0.5, 18), (2.6, 1.8, 0.7, 14)), 77)


def roof_edge(c, **_):
    """The slab's rim: tar paper folded over it, torn off here and there, the drip and the rust under it."""
    x, y, z = c.P[..., 0], c.P[..., 1], c.P[..., 2]
    a = x + z
    rgb = cast(c, -0.04)
    q = np.random.default_rng(17)
    for i in range(34):
        rgb = streak(c, rgb, a - q.uniform(0, 7.6), y, 2.50, q.uniform(0.06, 0.2), q.uniform(0.01, 0.05), ("RUST", "TAR", "SOOT", "WHITEWASH_DARK")[i % 4], 0.7)
    fold = 2.455 + 0.05 * (c.n((0.22, 0.1, 0.22), 495, 3) - 0.5) * 2 + 0.11 * ss(0.60, 0.74, c.n((0.45, 1, 0.45), 496, 2) + 0.35 * (c.n(0.045, 494, 2) - 0.5))
    rgb = mix(rgb, "COAL", (np.abs(y - fold) < 0.010) * 0.85)
    tar = ramp(0.45 + 0.7 * (c.n(0.07, 497, 3) - 0.5) + 0.3 * (c.fine - 0.5), ["FELT_BLACK", "TAR", "FELT_GREY"])
    rgb = np.where((y > fold)[..., None], tar, rgb)
    broken = np.hypot(x - 5.25, z - 2.35) + 0.12 * (c.n(0.06, 498, 3) - 0.5) < 0.42
    raw = ramp(0.5 + 0.8 * (c.n(0.03, 499) - 0.5) + 0.4 * (c.fine - 0.5), ["CONCRETE_DARK", "MORTAR_GREY", "CONCRETE_LIGHT", "BALLAST"])
    rgb = np.where(broken[..., None], raw, rgb)
    return mix(rgb, "RUST", broken * (np.abs(y - 2.43) < 0.014) * 0.9)


def ceiling(c, **_):
    x, z = c.P[..., 0], c.P[..., 2]
    small = c.n(0.08, 501, 3)
    rgb = cast(c, -0.10)
    rgb = mix(rgb, "TAR", (((x + 0.004 * np.sin(z * 9)) % 0.21) < 0.010) * (small > 0.35) * 0.6)       # boards of the formwork
    rgb = mix(rgb, "SOOT", ss(0.7, 0.1, np.hypot(x - 2.9, z - 1.0) * 0.6 + 0.4 * (small - 0.5)) * 0.55)  # smokers
    for px, pz, r in ((4.35, 1.2, 0.55), (1.7, 1.9, 0.35), (3.1, 2.1, 0.28)):
        d = np.hypot(x - px, z - pz) / r + 0.8 * (c.n(0.18, 502, 3) - 0.5)
        rgb = mix(rgb, "WOOD_DARK", (d < 1) * 0.35)
        rgb = mix(rgb, "WHITEWASH_DARK", (np.abs(d - 1) < 0.07) * (c.fine > 0.25) * 0.7)
    rgb = spall(c, rgb, x, z, (4.62, 1.92), (0.46, 0.30), (-0.30, -0.10, 0.10, 0.30), 0)
    return spall(c, rgb, x, z, (1.35, 1.35), (0.24, 0.15), (-0.08, 0.10), 0)


# ---------------------------------------------------------------- small things
def lump(c, **_):
    """Feet of the bench, the foot of the post, the raw front edges of the walls."""
    rgb = cast(c, -0.05)
    chip = c.edge + 0.06 * (c.n(0.07, 511, 3) - 0.5) < 0.012
    rgb = mix(rgb, ramp(c.fine, ["MORTAR_GREY", "CONCRETE_LIGHT", "BALLAST"]), chip * 0.8)
    return green(c, rgb, c.P[..., 1] - 0.1, 0.20, 0.6)


def wall_edge(c, bites=(), **_):
    """The front end of a side wall; bites = (y, half height): there the corner is off and the bars show."""
    y = c.P[..., 1]
    rgb = lump(c)
    for h, t in bites:
        d = np.abs(y - h) / t + 0.5 * (c.n(0.05, 513, 3) - 0.5)
        raw = ramp(0.5 + 0.8 * (c.n(0.03, 514) - 0.5) + 0.4 * (c.fine - 0.5), ["MORTAR_DARK", "CONCRETE_DARK", "MORTAR_GREY", "BALLAST"])
        rgb = np.where((d < 1)[..., None], raw, rgb)
        rgb = streak(c, rgb, c.u - c.w * 0.55, y, h - t * 0.3, 0.60, 0.022, "RUST", 0.7)
        rgb = streak(c, rgb, c.u - c.w * 0.25, y, h - t * 0.5, 0.95, 0.012, "WOOD_DARK", 0.7)
    return mix(rgb, "SOOT", ss(2.0, 2.35, y + 0.4 * (c.n(0.1, 515, 3) - 0.5)) * 0.6)


def sat_on(c, rgb):
    """Bench boards: the paint is gone where people sat, the wood there is dark and smooth."""
    x = c.P[..., 0]
    small = c.n((0.12, 0.03, 0.03), 521, 3)
    if c.face in ("+y", "+z"):
        seat = np.maximum(ss(0.52, 0.22, np.abs(x - 2.45) + 0.5 * (small - 0.5)), ss(0.50, 0.20, np.abs(x - 3.70) + 0.5 * (small - 0.5)))
        rgb = mix(rgb, ramp(0.5 + 0.8 * (small - 0.5) + 0.2 * (c.fine - 0.5), ["WOOD_DARK", "WOOD", "VARNISH", "DIRT"]), (seat > 0.45) * 0.9)
        rgb = mix(rgb, "WALLPAPER_DARK", (seat > 0.8) * (small > 0.6) * 0.5)
    for f in (1.92, 4.28):                                          # the bolts over the feet
        d = np.hypot(x - f, c.P[..., 2] - np.round((c.P[..., 2] - 0.42) / 0.11) * 0.11 - 0.42)
        if c.face == "+y":
            rgb = mix(rgb, "RUST", (d < 0.030) * (c.fine > 0.3) * 0.7)
            rgb = mix(rgb, "COAL", (d < 0.012) * 0.9)
    return rgb


def _enamel(c, tones, lost, bolts):
    """Painted tin plate: chips at the rim, rust out of its bolts."""
    base = ramp(0.55 + 0.5 * (c.n(0.18, 531, 3) - 0.5) + 0.2 * (c.fine - 0.5), tones)
    hold = 0.6 * c.n(0.10, 532, 3) + 0.25 * c.n(0.03, 533) + 0.15 * c.fine + 0.30 * ss(0.05, 0.0, c.edge) + lost
    rgb = np.where((hold > 0.70)[..., None], kit.rust(c), base)
    rgb = mix(rgb, "WOOD_DARK", ((hold > 0.66) & (hold <= 0.70)) * 0.6)
    for u, v, ln in bolts:
        m = (np.abs(c.u - u + 0.012 * (c.n(0.05, 534) - 0.5)) < 0.013) * (c.v > v) * (c.v < v + ln)
        rgb = mix(rgb, "RUST", m * (c.fine > 0.1) * 0.8)
        rgb = mix(rgb, "COAL", c.disc(u, v, 0.012) * 0.9)
    return rgb


def _worn(c, rgb, mask, colour="TAR", k=0.92, left=0.64):
    return mix(rgb, colour, mask * (0.65 * c.n(0.05, 535, 3) + 0.35 * c.fine < left) * k)


def nameplate(c, **_):
    if c.face != "+z":
        return kit.rust(c, -0.05)
    rgb = _enamel(c, ["WHITEWASH_DARK", "SILICATE_LIGHT", "PLASTER"], -0.07, ((0.05, 0.05, 0.2), (c.w - 0.06, 0.05, 0.22), (c.w * 0.52, 0.03, 0.10)))
    return _worn(c, rgb, c.text("ТИХИЙ ΛОГ", 0.115, 0.056, 0.116, 0.024, 3, 0.02), left=0.78)


def flag(c, back=False, **_):
    """The plate on the post: a big A as every bus stop had, and two routes, one of them struck out."""
    if back:
        return _enamel(c, ["LEAD_GREY", "FENCE_GREY", "SILICATE"], 0.12, ((c.w * 0.5, 0.1, 0.3),))
    rgb = _enamel(c, ["WALLPAPER_DARK", "WALLPAPER", "WALLPAPER", "WALLPAPER_LIGHT"], 0.04, ((c.w * 0.5, 0.025, 0.12), (c.w * 0.5, c.h - 0.03, 0.03)))
    rgb = _worn(c, rgb, np.maximum(c.edge < 0.014, 0) * (c.edge > 0.006))
    rgb = _worn(c, rgb, c.text("А", c.w * 0.27, 0.045, 0.19, 0.034, 2, 0.01))
    rgb = _worn(c, rgb, c.text("АВТОБУС", 0.042, 0.345, 0.040, 0.0095, 5, 0.02))
    rgb = _worn(c, rgb, c.text("№ 3", 0.05, 0.425, 0.045, 0.011, 6, 0.03))
    rgb = _worn(c, rgb, c.text("№ 7", 0.245, 0.425, 0.045, 0.011, 7, 0.03))
    return mix(rgb, "BRICK_DARK", c.strokes([[(0.235, 0.485), (0.385, 0.425)], [(0.24, 0.43), (0.38, 0.49)]], 0.010) * 0.9)


def post(c, **_):
    y = c.P[..., 1]
    rgb = kit.metal(c, paint=("WHITEWASH_DARK", "SILICATE_DARK"), amount=0.45)
    band = np.floor((y + 0.05) / 0.42) % 2 == 0
    rgb = mix(rgb, "TAR", band * (c.n(0.05, 541, 3) < 0.6) * 0.75)
    return mix(rgb, "RUST", ss(0.4, 0.12, y) * 0.6)


def bin_skin(c, inner=False, **_):
    y = c.P[..., 1]
    if inner:
        return mix(kit.rust(c, -0.15), "NEAR_BLACK", ss(0.75, 0.45, y) * 0.9)
    rgb = kit.metal(c, paint=("PAINT_GREEN_FADED", "GAS_BOTTLE_GREEN"), amount=0.42)
    a = np.arctan2(c.P[..., 2] - 0.6, c.P[..., 0] - 0.35)
    for i in range(7):
        rgb = streak(c, rgb, (a - (-2.6 + 0.85 * i)) * 0.18, y, 0.74, 0.18 + 0.09 * (i * 5 % 4), 0.02, "RUST", 0.8)
    rgb = mix(rgb, "COAL", (np.abs(y - 0.24) < 0.008) * 0.6)
    return mix(rgb, "SOOT", ss(0.66, 0.78, y + 0.15 * (c.n(0.05, 543) - 0.5)) * 0.7)          # butts put out on its rim


def rubbish(c, **_):
    x, z = c.P[..., 0], c.P[..., 2]
    rgb = ramp(0.4 + 0.9 * (c.n(0.04, 551, 2) - 0.5) + 0.4 * (c.fine - 0.5), ["COAL", "MUD", "WOOD_DARK", "DIRT"])
    rgb = mix(rgb, ramp(c.fine, ["WALLPAPER_DARK", "PAPER"]), (np.abs(x - 0.31) + np.abs(z - 0.57) * 0.8 < 0.055) * 0.85)
    rgb = leaves(c, rgb, ((0.38, 0.64, 0.06, 7),), 81)
    return butts(c, rgb, ((0.35, 0.6, 0.06, 7),), 83)


def board(c, **_):
    """The timetable: tin sheet on the wall, a yellow paper on it, every bus struck out and one honest line under them."""
    if c.face != "+z":
        return kit.wood(c, "dark")
    rgb = _enamel(c, ["GUARD_OLD_COAT", "GUARD_OLD_CAP_CROWN", "GUARD_OLD_CAP_TOP"], 0.02, ((0.03, 0.03, 0.2), (c.w - 0.03, 0.03, 0.3)))
    x0, y0, x1, y1 = 0.045, 0.13, c.w - 0.05, c.h - 0.05
    rgb = _worn(c, rgb, c.text("РАСПИСАНИЕ", 0.062, 0.042, 0.040, 0.0095, 8, 0.02), "WHITEWASH_LIGHT")
    paper = c.rect(x0, y0, x1, y1, 0.004) * (1 - c.poly([(x1 + 0.02, y1 + 0.02), (x1 - 0.17, y1 + 0.02), (x1 - 0.10, y1 - 0.06), (x1 + 0.02, y1 - 0.13)]))
    rgb = np.where((paper > 0.5)[..., None], kit.paper(c, "WALLPAPER_DARK WALLPAPER WALLPAPER_LIGHT WALLPAPER_LIGHT"), rgb)
    ink = np.zeros(c.u.shape)
    rows = ("3  6.45  9.20", "3  12.10", "7  14.35", "3  17.50  21.05")
    for i, row in enumerate(rows):
        ink = np.maximum(ink, c.text(row, x0 + 0.03, y0 + 0.045 + 0.072 * i, 0.0235, 0.0065, 30 + i, 0.02))
    ink = np.maximum(ink, c.strokes([[(x0 + 0.062, y0 + 0.02), (x0 + 0.066, y0 + 0.32)]], 0.004))
    rgb = _worn(c, rgb, ink * paper, "GUARD_OLD_COAT_DARK")
    strike = c.strokes([[(x0 + 0.025, y0 + 0.068 + 0.072 * i), (x0 + 0.20 + 0.10 * (i % 3 != 1), y0 + 0.056 + 0.072 * i)] for i in range(4)], 0.006)
    rgb = mix(rgb, "BRICK_DARK", strike * paper * 0.9)
    rgb = mix(rgb, "BRICK_DARK", c.text("АВТОБУСА", x0 + 0.03, y0 + 0.345, 0.036, 0.0085, 41, 0.05) * paper * 0.95)
    rgb = mix(rgb, "BRICK_DARK", c.text("НЕТ", x0 + 0.10, y0 + 0.42, 0.042, 0.0095, 42, 0.05) * paper * 0.95)
    return mix(rgb, "WOOD", ss(0.6, 0.8, c.n(0.10, 561, 3)) * 0.45)
