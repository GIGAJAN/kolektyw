"""Paint for the old water works (#1125), set "water" of bake_depot_props.py. Shapes: depot_water_shapes.py, depot_water_outside.py.

One story on everything: water got out for years. Lime sets under every joint, rust runs DOWN from every bolt and rim, the foot is
green, and the oil paint holds only where it stayed dry. Every stain is laid out over the whole object by c.P (metres on the object,
y up from its floor). Colours: palette names only.
"""
import numpy as np
import cellar_props_kit as kit
from cellar_props_kit import LETTERS, mix, ramp, ss
from depot_heat_paint import GREY, bolt, brown, coat
from depot_paint import runs, seg

BLUE = ["GUARD_OLD_COAT_DARK", "GUARD_OLD_COAT", "PAINT_GREEN_FADED", "TILE_GREEN_GREY"]      # chalked grey-blue oil paint of pipes and vessels
LIME = ["DIRT", "MORTAR_GREY", "WHITEWASH_DARK", "SILICATE_LIGHT"]
SLIME = ["GRASS_DARK", "MOSS", "GRASS_DARK", "MOSS_LIGHT"]


def lime(c, rgb, m, k=0.85):
    """Crust where water dried: m = where (0..1); its edge is ragged, its middle has grains."""
    lie = m + 0.75 * (once(c, 0.09, 201, 3) - 0.5) + 0.25 * (c.fine - 0.5)
    on = lie > 0.5
    rgb = mix(rgb, "WOOD_DARK", ((lie > 0.36) & ~on) * 0.6)        # a brown hem: the water carried rust too
    return mix(rgb, ramp(0.35 + 0.45 * (lie - 0.5) + 0.8 * (once(c, 0.03, 202, 2) - 0.5) + 0.4 * (c.fine - 0.5), LIME), on * k)


def once(c, cell, seed, octaves=2):
    """c.n, kept for the face: dozens of runs down one tank ask for the same noise."""
    kept = c.__dict__.setdefault("kept", {})
    if (cell, seed) not in kept:
        kept[cell, seed] = c.n(cell, seed, octaves)
    return kept[cell, seed]


def streak(c, rgb, across, y, top, length, width, colour="RUST", k=0.8):
    """One run down from a bolt or a rim: across = metres sideways from its middle. It wanders and thins out."""
    wide = width * ss(top - length, top - length * 0.35, y) * (0.6 + 0.8 * once(c, (0.05, 0.12, 0.05), 203))
    return mix(rgb, colour, (np.abs(across + 0.02 * (once(c, (0.3, 0.2, 0.3), 204) - 0.5)) < wide) * (y < top) * (y > top - length) * (c.fine > 0.10) * k)


def green(c, rgb, y, high=0.35, k=0.8):
    m = ss(high, high * 0.25, y + 0.5 * high * (c.n(0.12, 205, 3) - 0.5) * 2)
    return mix(rgb, ramp(0.5 + 0.9 * (c.n(0.05, 206) - 0.5) + 0.3 * (c.fine - 0.5), SLIME), (m * (0.4 + 0.6 * c.fine) > 0.42) * k)


def words(c, rgb, s, right, up, size, width, colour="WHITEWASH_LIGHT", left=0.62):
    """Stencil on any curved face: right, up = metres from the first letter's foot as the reader sees them."""
    d = np.full(right.shape, 9.0)
    for i, ch in enumerate(s):
        for ln in LETTERS[ch]:
            d = np.minimum(d, seg(right, up, [((a + 1.3 * i) * size, b * size) for a, b in ln]))
    return mix(rgb, colour, (d < width) * (0.6 * c.n(0.06, 207, 3) + 0.4 * c.fine < left) * 0.9)


def round_the_shell(a, b):
    return np.abs((a - b + np.pi) % (2 * np.pi) - np.pi)


def shell(c, seed=1, number="", r=1.25, seams=(0.85, 2.05, 3.22), belts=(3.10,), weeps=(), primer=None, lost=0.0, sand=False, rubbed=(), **_):
    """A pressure filter, domes and all. th = 0 at the front (-z), + towards +x, which is the reader's left.
    weeps = (angle, height, length) of joints that leaked; primer = (angle, y, half width, half height) somebody began to repaint."""
    x, y, z = c.P[..., 0], c.P[..., 1], c.P[..., 2]
    th = np.arctan2(x, -z)
    arc = lambda a: round_the_shell(th, a) * r
    q = np.random.default_rng(seed)
    wide, small = c.n(0.45, 211 + seed, 3), c.n(0.10, 212, 3)
    side = (y < 3.25) & (y > 0.82)
    seam = np.minimum.reduce([np.abs(y - s) for s in seams])
    course = np.where(y > 2.05, 0.0, 1.0)
    upright = np.minimum(round_the_shell(th, 1.05 + course * 1.3), round_the_shell(th, -2.2 + course * 1.0)) * r
    weld = np.where(side, np.minimum(seam, upright), np.minimum(seam, 9.0))
    bad = 0.24 * ss(1.35, 0.55, y + 0.5 * (wide - 0.5)) + 0.13 * ss(0.05, 0.0, weld) + 0.16 * (wide - 0.5) + 0.10 * ss(3.3, 3.9, y) + lost
    for b in belts:
        bad = bad + 0.12 * ss(0.16, 0.02, np.abs(y - b + 0.05))
    rgb = coat(c, BLUE, bad, 0.05, 0.22)
    if primer:                                                     # brushed over the old paint in wide strokes, then he gave up
        a, h, w, t = primer
        e = np.maximum(arc(a) / w, np.abs(y - h) / t) + 0.55 * (c.n((0.05, 0.6, 0.05), 213) - 0.5)
        rgb = mix(rgb, ramp(0.5 + 0.8 * (c.n((0.04, 0.5, 0.04), 214) - 0.5) + 0.3 * (c.fine - 0.5), ["BRICK_SOOT", "OXIDE_RED", "BRICK_DARK"]), (e < 1) * (small < 0.72) * 0.92)
    rgb = mix(rgb, "TAR", (weld < 0.007) * 0.55)
    rgb = mix(rgb, "TILE_GREEN_GREY", ((weld >= 0.007) & (weld < 0.016) & (c.fine > 0.45)) * 0.45)
    for a, h in rubbed:                                            # hands and boots by the wheels
        rgb = mix(rgb, "TAR", ss(0.28, 0.08, np.hypot(arc(a), y - h) + 0.15 * (small - 0.5)) * 0.45)
    for b in belts:                                                # every bolt of the belt wept its own length
        for i in range(30):
            a = 2 * np.pi * (i + 0.5) / 30
            rgb = streak(c, rgb, arc(a), y, b - 0.03, q.choice((0.15, 0.35, 0.8, 1.7), p=(0.4, 0.3, 0.2, 0.1)) * q.uniform(0.7, 1.2), q.uniform(0.008, 0.02), "FLOORBOARDS" if i % 3 else "WOOD_DARK")
    for i in range(9):                                             # rain of the roof: long pale and dark runs from the crown
        a, ln = q.uniform(-np.pi, np.pi), q.uniform(0.6, 2.4)
        rgb = streak(c, rgb, arc(a), y, 3.3, ln, q.uniform(0.02, 0.05), "SOOT" if i % 2 else "MORTAR_GREY", 0.5)
    for a, h, ln in weeps:
        side_ = arc(a) + 0.10 * (c.n((0.08, 0.5, 0.08), 215) - 0.5)
        fan = 0.05 + 0.16 * ss(h, h - ln, y)
        rgb = mix(rgb, "WOOD_DARK", (side_ < fan * 1.5) * (y < h) * ss(h - ln * 1.1, h - ln * 0.7, y) * (c.fine > 0.2) * 0.7)
        rgb = lime(c, rgb, ss(fan, fan * 0.4, side_) * (y < h) * ss(h - ln, h - ln * 0.8, y))
    if sand:                                                       # the filter's own quartz sand, washed out of the open hole
        m = arc(0.0) + 0.09 * (c.n((0.06, 0.3, 0.06), 216, 2) - 0.5) < 0.13 + 0.16 * ss(1.2, 0.8, y)
        rgb = mix(rgb, ramp(0.5 + 0.7 * (c.fine - 0.5) + 0.5 * (small - 0.5), ["DIRT", "WALLPAPER_DARK", "WALLPAPER"]), m * (y < 1.22) * (c.fine > 0.15) * 0.9)
    if number:
        rgb = words(c, rgb, number, -(th * r) - 0.74, y - 1.22, 0.25, 0.027)
    rgb = mix(rgb, "TAR", ss(0.75, 0.45, y) * 0.35)
    return green(c, rgb, y, 0.55, 0.6)


def flange(c, at, axis=0, bolts=12, rr=0.2, size=0.014, tones=BLUE, lost=0.16, crust=0.0, **_):
    """A bolted joint square to a pipe that runs along `axis`. at = its middle. crust = how much lime hangs under it."""
    a, b = [i for i in range(3) if i != axis]
    if a == 1:
        a, b = b, a                                                # b = up, where there is an up
    pa, pb = c.P[..., a] - at[a], c.P[..., b] - at[b]
    d = np.hypot(pa, pb)
    rgb = coat(c, tones, lost + 0.14 * (c.n(0.2, 221) - 0.5), -0.04, 0.05)
    rgb = mix(rgb, "COAL", (np.abs(c.P[..., axis] - at[axis]) < 0.004) * 0.9)
    for i in range(bolts):
        g = 2 * np.pi * (i + 0.5) / bolts
        ba, bb = rr * np.sin(g), rr * np.cos(g)
        if axis != 1:
            rgb = mix(rgb, "FLOORBOARDS", (np.abs(pa - ba) < size * 0.6) * (pb < bb) * (pb > bb - size * (4 + 2 * (i % 4))) * (c.fine > 0.15) * 0.8)
        rgb = bolt(c, rgb, np.hypot(pa - ba, pb - bb), np.hypot(pa - ba - size * 0.3, pb - bb - size * 0.3), size)
    if crust:
        rgb = lime(c, rgb, crust * ss(0.2 * rr, -rr, pb) if axis != 1 else crust * np.ones_like(d))
    return rgb


def cover(c, at, r=0.33, **_):
    """The lid of a manhole, seen from the front: bolts, a handle's shadow, rust round its rim."""
    rgb = flange(c, at, 2, 12, r - 0.045, 0.019, BLUE, 0.20)
    x, y = c.P[..., 0] - at[0], c.P[..., 1] - at[1]
    d = np.hypot(x, y)
    rgb = mix(rgb, "COAL", (np.abs(d - r * 0.70) < 0.006) * 0.7)
    return mix(rgb, "WOOD_DARK", ss(0.05, -r, y + 0.2 * (c.n(0.06, 222, 3) - 0.5)) * 0.6)


def hole(c, at, **_):
    """What shows in an open manhole: black, and the sand it was filled with, dry and cracked, up to a third."""
    y = c.P[..., 1] - at[1]
    rgb = ramp(0.4 + 0.5 * (c.n(0.08, 223) - 0.5) + 0.3 * (c.fine - 0.5), ["NEAR_BLACK", "COAL", "GUARD_BOOTS"])
    top = -0.07 + 0.09 * (c.n(0.10, 224, 2) - 0.5) + 0.25 * (c.P[..., 0] - at[0])
    return mix(rgb, ramp(0.4 + 0.6 * (c.fine - 0.5) + ss(0.05, -0.12, y - top) * 0.35, ["MUD", "DIRT", "WALLPAPER_DARK", "WALLPAPER"]), (y < top) * 1.0)


def main_pipe(c, seams=(), y0=0.25, r=0.7, wet=(), **_):
    """The thick main in the grass: riveted steel under old tar paint. Runs along x; seams = x of its joints, wet = x where it leaks."""
    x, y, z = c.P[..., 0], c.P[..., 1], c.P[..., 2]
    a = np.arctan2(z, y - y0)                                      # 0 on top, + towards +z
    wide, small = c.n((0.7, 0.35, 0.35), 231, 3), c.n(0.10, 232, 3)
    down = np.abs(a) * r                                           # metres down its flank
    joint = np.minimum.reduce([np.abs(x - s) for s in seams])
    seam = np.where(((x + 0.3) % 3.4) < 1.7, np.abs(a - 0.55), np.abs(a + 0.75)) * r
    rgb = coat(c, ["TAR", "GUARD_LENS_OFF", "LEAD_GREY", "FENCE_GREY"], 0.16 + 0.30 * (wide - 0.5) + 0.14 * ss(0.12, 0.0, np.minimum(joint, seam)), 0.06, 0)
    rgb = mix(rgb, "COAL", (seam < 0.006) * 0.8)
    k = np.round(x / 0.09) * 0.09                                  # rivets: along the lap, and two rows round every joint
    d = np.hypot(x - k, seam - 0.045)
    j = np.round(a * r / 0.10) * 0.10
    d = np.minimum(d, np.hypot(np.abs(joint - 0.17), a * r - j))
    rgb = bolt(c, rgb, d, np.hypot(d, 0.004 + 0.02 * (c.fine < 0.4)), 0.015)
    q = np.random.default_rng(7)
    for i in range(int(4.5 * c.P[..., 0].max())):                  # rust runs round its belly from the laps and the joints
        at, s, top, ln = q.uniform(0, x.max()), q.choice((-1, 1)), q.uniform(0.05, 0.5), q.uniform(0.3, 1.1)
        w = q.uniform(0.012, 0.045)
        m = (np.abs(x - at + 0.05 * (once(c, 0.25, 233) - 0.5)) < w * (1.1 - (down - top) / ln)) * (a * s > 0) * (down > top) * (down < top + ln)
        rgb = mix(rgb, ("RUST", "FLOORBOARDS", "RUST_BRIGHT", "WOOD_DARK")[i % 4], m * (c.fine > 0.12) * 0.75)
    for at in wet:
        e = np.abs(x - at - 0.35 * np.sign(a) * np.sin(at * 7)) / ((0.12 - 0.05 * np.sign(a) * np.cos(at * 5)) + 0.25 * ss(0.2, 1.2, down)) + 0.8 * (c.n((0.08, 0.3, 0.3), 234, 2) - 0.5)
        rgb = lime(c, rgb, ss(1.1, 0.5, e) * ss(0.15, 0.4, down))
    lie = ss(0.30, 0.0, down + 0.25 * (small - 0.5))
    rgb = mix(rgb, ramp(0.5 + 0.8 * (small - 0.5) + 0.4 * (c.fine - 0.5), ["MUD", "MOSS", "DIRT", "GRASS_DARK"]), lie * (small > 0.42) * 0.8)
    return green(c, rgb, y, 0.42)


def poured(c, high=1.2, marks=(), **_):
    """Cast concrete that stands in wet earth: boards of the formwork, a crumbled rim, black under the rim, green at the foot."""
    x, y, z = c.P[..., 0], c.P[..., 1], c.P[..., 2]
    wide, small = c.n(0.5, 241, 3), c.n(0.09, 242, 3)
    rgb = ramp(0.50 + 0.55 * (wide - 0.5) + 0.35 * (small - 0.5) + 0.16 * (c.fine - 0.5), ["CONCRETE_DARK", "SILICATE_DARK", "CONCRETE", "CONCRETE_LIGHT"])
    if abs(c.N[..., 1]).mean() < 0.5:
        rgb = mix(rgb, "CONCRETE_DARK", (((y + 0.006 * np.sin(5 * (x + z))) % 0.19) < 0.010) * (small > 0.35) * 0.7)
        q = np.random.default_rng(c.seed)
        across = x if abs(c.N[..., 2]).mean() > 0.5 else z
        for i in range(int(c.w * 7)):
            rgb = streak(c, rgb, across - q.uniform(across.min(), across.max()), y, high, q.uniform(0.2, high), q.uniform(0.02, 0.07), ("SOOT", "TAR", "CONCRETE_LIGHT")[i % 3], 0.5)
    chip = c.edge + 0.05 * (small - 0.5) < 0.012
    rgb = mix(rgb, ramp(c.fine, ["MORTAR_GREY", "CONCRETE_LIGHT", "BALLAST"]), chip * 0.8)
    for px, py, ln in marks:                                       # where the pipe goes in it always wept
        rgb = lime(c, rgb, ss(0.30, 0.1, np.abs(z - px) + 0.15 * (small - 0.5)) * (y < py) * ss(py - ln, py - ln * 0.7, y))
        rgb = streak(c, rgb, z - px - 0.2, y, py, ln, 0.05, "RUST")
    crack = np.abs(z - 0.55 - 0.22 * np.sin(y * 3.1) - 0.16 * (c.n(0.12, 243) - 0.5)) < 0.007
    rgb = mix(rgb, "COAL", crack * (x < 9) * 0.85)
    top = ss(0.4, 0.8, c.N[..., 1])
    rgb = mix(rgb, ramp(c.fine, ["MOSS", "GRASS_DARK", "DIRT"]), top * (small > 0.5) * 0.75)
    return green(c, rgb, y, 0.5)


def tank(c, r=2.1, foot=0.12, top=4.95, spill=0.4, ladder=0.0, **_):
    """The water tank: courses of riveted plate, the overflow's lime down one side, rust from every seam. th as in shell()."""
    x, y, z = c.P[..., 0], c.P[..., 1], c.P[..., 2]
    th = np.arctan2(x, -z)
    arc = lambda a: round_the_shell(th, a) * r
    wide, small = c.n(0.7, 251, 3), c.n(0.11, 252, 3)
    high = (top - foot) / 4
    row = np.clip(np.floor((y - foot) / high), 0, 3)
    dy = np.minimum((y - foot) % high, high - (y - foot) % high)
    step = 2 * np.pi / 6
    dx = np.abs(((th + row * 0.45 * step + step / 2) % step) - step / 2) * r
    seam = np.minimum(dy, dx)
    own = kit._hash(np.floor((th + row * 0.45 * step + step / 2) / step), row, row * 0, 17)                 # every plate rusted at its own pace
    rgb = coat(c, ["GUARD_LENS_OFF", "LEAD_GREY", "FENCE_GREY", "TILE_GREEN_GREY"], 0.10 + 0.22 * (own - 0.5) + 0.32 * (wide - 0.5) + 0.12 * ss(0.10, 0.0, seam) + 0.15 * ss(1.2, 0.2, y), 0.10 * (own - 0.5), 0.3)
    rgb = mix(rgb, "COAL", (seam < 0.007) * 0.85)
    a = th * r
    for off, along, gap in ((dy, a, 0.045), (dx, y, 0.045)):
        k = np.round(along / 0.11) * 0.11
        d = np.hypot(along - k, off - gap)
        rgb = bolt(c, rgb, d, np.hypot(d, 0.012 * (c.fine < 0.5)), 0.013)
    q = np.random.default_rng(23)
    for i in range(64):
        t = foot + high * q.choice((1, 2, 3, 4), p=(0.15, 0.2, 0.25, 0.4))
        rgb = streak(c, rgb, arc(q.uniform(-np.pi, np.pi)), y, t - 0.02, q.choice((0.4, 0.9, 1.8, 3.0), p=(0.35, 0.35, 0.2, 0.1)) * q.uniform(0.7, 1.2), q.uniform(0.012, 0.055), ("RUST", "FLOORBOARDS", "WOOD_DARK", "RUST_BRIGHT")[i % 4])
    for s in (-0.2, 0.2):                                          # under the ladder's bolts
        for t in (2.7, 3.9):
            rgb = streak(c, rgb, (th - ladder) * r - s, y, t, 1.3, 0.035, "RUST")
    d = arc(spill) + 0.25 * (c.n((0.2, 0.9, 0.2), 253, 2) - 0.5)
    w = 0.10 + 0.30 * ss(top, 0.6, y)
    rgb = mix(rgb, "WOOD_DARK", (d < w * 1.5) * (c.fine > 0.2) * ss(top, top - 0.3, y) * 0.65)
    threads = c.n((0.055, 1.3, 0.055), 254, 2)                     # not one ribbon: many threads that split and dry up
    rgb = lime(c, rgb, ss(w * 1.5, w * 0.2, d) * (0.35 + 1.1 * threads) * ss(top, top - 0.2, y), 0.7)
    rgb = mix(rgb, ramp(c.fine, ["MUD", "GRASS_DARK", "MOSS"]), (d < w * 0.7) * (threads < 0.45) * (y < 2.4 + small) * 0.75)
    rgb = mix(rgb, "SOOT", ss(4.2, 4.95, y + 0.5 * (wide - 0.5)) * 0.35)
    return green(c, rgb, y, 0.7)


def tiles(c, step=0.15, names=("WHITEWASH_DARK", "SILICATE_LIGHT", "PLASTER", "WHITEWASH_LIGHT"), gone=0.10, seed=0, **_):
    """White laboratory tiles gone yellow: each its own shade, some fallen off, brown rings where bottles stood."""
    q = c.P + 0.0007
    ax = int(np.argmax(np.abs(c.N).mean((0, 1))))
    a, b = [c.P[..., i] + 0.0371 for i in range(3) if i != ax]
    i, j = np.floor(a / step), np.floor(b / step)
    own, other = kit._hash(i, j, i * 0, 31 + seed), kit._hash(i, j, i * 0, 57 + seed)
    e = np.minimum.reduce([a - i * step, (i + 1) * step - a, b - j * step, (j + 1) * step - b])
    rgb = ramp(0.55 + 0.45 * (own - 0.5) + 0.4 * (c.n(0.2, 261, 3) - 0.5) + 0.12 * (c.fine - 0.5), names)
    rgb = mix(rgb, "WALLPAPER_DARK", ss(0.5, 0.8, c.n(0.25, 262, 3)) * 0.5)
    crack = np.abs((a - i * step) * (0.4 + other) - (b - j * step) * 0.8 + 0.02) < 0.004
    rgb = mix(rgb, "TAR", crack * (own > 0.80) * 0.8)
    bed = ramp(0.5 + 0.8 * (c.n(0.03, 263) - 0.5) + 0.4 * (c.fine - 0.5), ["CONCRETE_DARK", "MORTAR_GREY", "CONCRETE"])
    rgb = np.where((other < gone)[..., None], bed, rgb)
    rgb = mix(rgb, "MORTAR_DARK", (e < 0.006) * 0.85)
    if ax == 1:
        q = np.random.default_rng(5)
        for _ in range(9):
            d = np.hypot(c.P[..., 0] - q.uniform(-1.5, 1.5), c.P[..., 2] - q.uniform(0.1, 0.55))
            rgb = mix(rgb, "WOOD", (np.abs(d - q.uniform(0.035, 0.06)) < 0.006) * (c.n(0.03, 264) > 0.35) * 0.8)
    return mix(rgb, "TAR", ss(0.45, 0.75, c.n(0.12, 265, 3)) * 0.3)


def glassware(c, dreg="WOOL_DARK", level=0.4, names=("GLASS_DIRTY", "ETERNIT_DARK", "TILE_GREEN_GREY"), **_):
    """Dusty glass with what dried in it: a dark body, one pale glint, a crust up to where the water once stood."""
    rgb = ramp(0.5 + 0.7 * (c.n(0.05, 271, 2) - 0.5) + 0.3 * (c.fine - 0.5), names)
    if c.face != "skin":
        return rgb
    v = c.v / c.h                                                  # skins are drawn from the bottom up
    rgb = mix(rgb, dreg, (v < level + 0.05 * (c.n(0.04, 272) - 0.5)) * 0.75)
    rgb = mix(rgb, "WHITEWASH_DARK", (np.abs(v - level) < 0.025) * 0.7)
    for u in (0.18, 0.66):
        rgb = mix(rgb, "WHITEWASH_LIGHT", (np.abs(c.u / c.w - u) < 0.03) * (v > 0.12) * (v < 0.85) * (c.fine > 0.2) * 0.75)
    return mix(rgb, "DIRT", ss(0.5, 0.8, c.n(0.05, 273)) * 0.4)


def logbook(c, rgb):
    """The log of the works, open: ruled columns in faded ink, the last pages empty."""
    if c.face != "+y":
        return mix(rgb, "WALLPAPER_DARK", ((c.v % 0.006) < 0.003) * 0.6)
    q = np.random.default_rng(3)
    lines, v = [], 0.045
    while v < c.h - 0.03:
        for a, b in ((0.04, 0.44), (0.54, 0.96)):
            if b < 0.5 or v < c.h * 0.42:
                for u in np.arange(a, b - 0.05, 0.09):
                    if q.random() < 0.85:
                        lines.append([(u * c.w, v), ((u + q.uniform(0.03, 0.075)) * c.w, v + q.normal(0, 0.002))])
        v += 0.020
    rgb = mix(rgb, "GUARD_OLD_COAT_DARK", c.strokes(lines, 0.006) * 0.85)
    rule = [[(u * c.w, 0.02), (u * c.w, c.h - 0.02)] for u in (0.15, 0.30, 0.65, 0.80)]
    rgb = mix(rgb, "OXIDE_RED", c.strokes(rule, 0.004) * 0.5)
    rgb = mix(rgb, "TAR", (np.abs(c.u - c.w / 2) < 0.006) * 0.8)
    return mix(rgb, "WOOD", (np.abs(np.hypot(c.u - c.w * 0.78, c.v - c.h * 0.7) - 0.045) < 0.005) * 0.7)


def staff(c, rgb):
    """The gauge staff in the middle basin: black and white tenths with figures, worn off where the water stands."""
    if c.face != "+x":
        return rgb
    up = c.h - c.v
    rgb = ramp(0.6 + 0.5 * (c.n(0.05, 281) - 0.5) + 0.2 * (c.fine - 0.5), ["WHITEWASH_DARK", "PLASTER", "WHITEWASH_LIGHT"])
    k = np.floor(up / 0.05)
    rgb = mix(rgb, "TAR", ((k % 2 == 0) & (c.u < c.w * (0.62 - 0.25 * (k % 4 == 0)))) * 0.9)
    for i in range(1, 5):
        rgb = mix(rgb, "OXIDE_RED", c.text(str(i), c.w * 0.62, c.h - i * 0.3 - 0.06, 0.05, 0.014, i))
    wet = ss(0.80, 0.66, up + 0.1 * (c.n(0.05, 282) - 0.5))
    rgb = mix(rgb, ramp(c.fine, SLIME), wet * 0.8)
    return np.where((c.n(0.07, 283, 3) + 0.25 * wet > 0.72)[..., None], ramp(c.fine, ["WOOD_DARK", "TAR", "RUST"]), rgb)


# ---------------------------------------------------------------- cut-outs (layer "cut"): the picture's alpha is the shape

def drowned(c, y, tide):
    """Concrete that stood under water: green-black slime in runs, brown sediment on it, worn thin in a few places."""
    small, long = c.n(0.07, 294, 3), c.n((0.10, 0.55, 0.10), 295, 3)
    rgb = ramp(0.45 + 0.8 * (long - 0.5) + 0.5 * (small - 0.5) + 0.2 * (c.fine - 0.5), ["COAL", "DITCH_WATER", "GRASS_DARK", "GRASS_DARK", "MOSS"])
    rgb = mix(rgb, "WOOD_DARK", ss(0.35, 0.0, y + 0.25 * (small - 0.5)) * 0.8)
    rgb = mix(rgb, ramp(c.fine, ["SOOT", "CINDER", "DIRT"]), (long > 0.68) * (c.fine > 0.3) * 0.6)
    return rgb, (y + 0.05 * (small - 0.5) < tide) & ~((small > 0.80) & (y > 0.2))


def under(c, **_):
    """The steps below the old water line. y 0 = the basin's floor."""
    rgb, on = drowned(c, c.P[..., 1], 9.0)
    return rgb, on.astype(float)


def slime(c, high=0.45, foot=False, tide=0.0, **_):
    """The band the water left on the basin's walls: slime just over it, a broken line of lime where it stood in good years, runs
    from the rim. tide = how high over the sheet's foot the water used to stand. foot: the same wall from outside, green from the ground up. Everything between is the concrete itself."""
    y = high - tide - c.v
    wide, small = c.n((0.7, 0.4, 0.7), 291, 3), c.n(0.07, 292, 3)
    rgb = ramp(0.5 + 0.9 * (small - 0.5) + 0.3 * (c.fine - 0.5), ["MUD", "GRASS_DARK", "MOSS", "MOSS_LIGHT"] if foot else ["DITCH_WATER", "MUD", "GRASS_DARK", "MOSS"])
    reach = (0.06 + 0.42 * wide ** 2) if foot else (0.05 + 0.16 * wide)
    on = y + 0.10 * (small - 0.5) + 0.03 * (c.fine - 0.5) < reach
    if tide:
        deep, there = drowned(c, high - c.v, tide)
        rgb = np.where((y < 0.0)[..., None], deep, rgb)
        on = np.where(y < 0.0, there, on)
    if not foot:
        line = np.abs(y - 0.215 - 0.06 * (wide - 0.5) - 0.05 * (small - 0.5)) < 0.006 + 0.03 * ss(0.5, 0.85, wide)
        line = line & (c.n(0.16, 293, 3) > 0.50) & (c.fine > 0.2)
        rgb = np.where((line & ~on)[..., None], ramp(c.fine * 0.8, LIME), rgb)
        edge = (y > -0.02) & (y < 0.02 + 0.055 * small) & (c.fine > 0.35) & (c.n(0.12, 297, 2) > 0.27)        # scum dried on right at the surface: this is what a torch finds
        rgb = np.where(edge[..., None], ramp(0.7 * small + 0.3 * c.fine, ["WOOL_DARK", "WHITEWASH_DARK", "SILICATE_LIGHT"]), rgb)
        on = on | line | edge
    q = np.random.default_rng(c.seed)
    for i in range(int(c.w * 1.6)):                                # rust of the reinforcement, damp from the rim
        u, ln, w = q.uniform(0, c.w), q.uniform(0.1, (high - tide) * 0.95), q.uniform(0.008, 0.035)
        m = (np.abs(c.u - u - 0.02 * (small - 0.5)) < w * (1 - 0.6 * c.v / ln)) & (c.v < ln) & (c.fine > 0.2)
        rgb = np.where((m & ~on)[..., None], kit.PAL[("RUST", "MUD", "FLOORBOARDS", "TAR")[i % 4]], rgb)
        on = on | m
    return rgb, on.astype(float)


def weed(c, own=0, reed=True, drowned=0.0, **_):
    """Dead sedge and reed out of the silt: stalks bent by last winter, one or two still with their heads."""
    q = np.random.default_rng(100 + own)
    rgb, on = np.zeros(c.u.shape + (3,)), np.zeros(c.u.shape)
    for i in range(24):
        u, lean, high = c.w * q.uniform(0.2, 0.8), q.normal(0, 0.22), c.h * q.uniform(0.35, 0.97)
        t = np.clip((c.h - c.v) / high, 0, 1)
        mid = u + lean * c.w * t ** 2 + (0.16 * c.w * np.sign(lean) * np.clip(t - 0.75, 0, 1) if i % 3 == 0 else 0)
        m = (np.abs(c.u - mid) < 0.0095 * (1.25 - t)) & (c.h - c.v < high)
        rgb = np.where(m[..., None], ramp(0.15 + 0.7 * t + 0.4 * (c.fine - 0.5), [("MUD", "DIRT", "STRAW"), ("GRASS_DARK", "WOOL_DARK", "WOOL"), ("MUD", "MOSS", "DIRT")][i % 3]), rgb)
        on = np.maximum(on, m)
        if reed and i % 8 == 0:                                    # a reed mace
            m = (np.abs(c.u - mid) < 0.020) & (np.abs(c.h - c.v - high * 0.88) < 0.07)
            rgb = np.where(m[..., None], ramp(c.fine, ["WOOD_DARK", "VARNISH"]), rgb)
            on = np.maximum(on, m)
    if drowned:                                                    # black and matted as far up as the water stood
        rgb = mix(rgb, "DITCH_WATER", ss(drowned, drowned - 0.12, c.h - c.v + 0.1 * (c.fine - 0.5)) * 0.75)
    return rgb, on


def outlet(c, r=0.42, **_):
    """The mouth of the big main in the wall of the last basin: black, a rusted collar round it, slime hanging over the sill."""
    u, v = c.u - c.w / 2, c.v - c.h * 0.50
    small = c.n(0.06, 296, 3)
    d = np.maximum(np.abs(u) * 0.98, np.hypot(u, np.minimum(v, 0.0)))    # arched above, straight sides, open to the floor
    rgb = ramp(0.35 + 0.5 * (small - 0.5) + 0.2 * (c.fine - 0.5), ["NEAR_BLACK", "NEAR_BLACK", "COAL"])
    rgb = mix(rgb, ramp(c.fine, ["GUARD_BOOTS", "MUD", "DITCH_WATER"]), ss(c.h * 0.30, c.h * 0.48, v + 0.08 * small) * 0.8)
    rust = ramp(0.5 + 0.9 * (small - 0.5) + 0.3 * (c.fine - 0.5), ["SOOT", "WOOD_DARK", "RUST", "RUST_BRIGHT"])
    rgb = np.where((d > r)[..., None], rust, rgb)
    rgb = mix(rgb, "COAL", (np.abs(d - r) < 0.012) * 0.9)
    ang = np.arctan2(u, -v)
    k = np.round(ang / 0.42) * 0.42
    rgb = bolt(c, rgb, np.hypot(u - (r + 0.05) * np.sin(k), v + (r + 0.05) * np.cos(k)) + 9 * (v > 0), np.hypot(u - (r + 0.05) * np.sin(k), v + (r + 0.05) * np.cos(k)) + 9 * (v > 0), 0.018)
    return rgb, (d + 0.03 * (small - 0.5) < r + 0.10).astype(float)


def litter(c, own=0, thick=0.5, **_):
    """Dead leaves, moss and crumbs on the rim, drifted together, thin at the ends."""
    q = np.random.default_rng(300 + own)
    small = c.n(0.06, 301 + own, 3)
    drift = ss(0.5, 0.15, np.abs(c.u / c.w - 0.5)) if c.w > c.h else ss(0.5, 0.15, np.abs(c.v / c.h - 0.5))
    on = (small > 0.86 - 0.42 * drift * thick) & (c.edge > 0.02)
    rgb = ramp(0.5 + 0.9 * (c.n(0.04, 302) - 0.5) + 0.4 * (c.fine - 0.5), ["MUD", "MOSS", "DIRT", "GRASS_DARK"])
    for i in range(int(60 * c.w * c.h * (0.5 + thick))):
        u, v, a, L = q.uniform(0.04, c.w - 0.04), q.uniform(0.04, c.h - 0.04), q.uniform(0, np.pi), q.uniform(0.022, 0.045)
        s, t = (c.u - u) * np.cos(a) + (c.v - v) * np.sin(a), -(c.u - u) * np.sin(a) + (c.v - v) * np.cos(a)
        m = np.abs(s) / L + np.abs(t) / (L * 0.55) < 1
        rgb = np.where(m[..., None], kit.PAL[("VARNISH", "WOOD", "DIRT", "WALLPAPER_DARK", "WOOD_DARK", "FLOORBOARDS")[i % 6]] * (0.75 + 0.4 * c.fine[..., None]), rgb)
        on = on | m
    return rgb, on.astype(float)
