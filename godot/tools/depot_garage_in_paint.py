"""Paint for the inside of the lorry garages (#1279), set "garage_in" of bake_depot_props.py: the dead lorry and the walls of the hall.

lorry() knows by c.P (metres on the lorry, x across with 0 in the middle, y up, z 0 at the tail) what sits where: shut lines, louvres, rust
along the seams and low down, runs under it. wall() paints every wall of the hall as one picture by its place in the hall, so nothing repeats
and stains run on round the corners. Colours: palette names only. No make, no badge; the number on the door is invented.
"""
import numpy as np
import cellar_props_kit as kit
import depot_paint
from cellar_props_kit import mix, ramp, ss
from depot_heat_paint import brown, coat
from depot_paint import seg

BODY = ["OIL_GREEN_DARK", "ETERNIT_DARK", "GLASS_BLOCK", "TILE_GREEN_GREY"]       # a blue-green that the years have chalked
DARK = ["GUARD_BOOTS", "COAL", "SOOT", "MUD"]
HUB = (4.80, 0.45)                                                 # z, y of the front axle: rust sits round its arches


# ================================================================ the lorry

def lorry(c, tag="body", **o):
    return PAINTERS[tag](c, c.P[..., 0], c.P[..., 1], c.P[..., 2], **o)


def filth(c, rgb, y, z, dust=1.0, splash=(0.98, 0.50)):
    """Years of dust on whatever lies flat, old mud from below."""
    up = np.clip(c.N[..., 1], 0, 1)
    rgb = mix(rgb, "MORTAR_GREY", ss(0.55, 0.95, up) * ss(0.25, 0.6, c.n(0.22, 701, 3)) * 0.55 * dust)
    return depot_paint.dirt(c, rgb, y, z, up, dust=dust, splash=splash)


def body(c, x, y, z, part="", **_):
    side = np.abs(c.N[..., 0]) > 0.55
    up = np.clip(c.N[..., 1], 0, 1)
    lines = np.full(x.shape, 9.0)
    lost = 0.03 + 0.20 * ss(1.06, 0.62, y) + 0.05 * up
    if part == "side":
        lines = seg(z, y, [(3.34, 1.95), (3.34, 0.80), (3.38, 0.755), (4.00, 0.755), (4.04, 0.80), (4.04, 1.44), (4.02, 1.95)])
        lost = lost + 0.16 * ss(0.10, 0.0, np.abs(y - 0.80)) + 0.12 * ss(0.06, 0.0, np.abs(y - 1.44))
    elif part == "bonnet":
        lines = np.where(side, np.abs(y - 1.065), np.abs(x))
        lost = lost + 0.15 * ss(0.10, 0.0, 5.45 - z) + 0.10 * ss(0.06, 0.0, z - 4.27)
    elif part == "fender":
        d = np.hypot(z - HUB[0], y - HUB[1])
        lost = lost + 0.15 * ss(0.12, 0.0, np.abs(np.abs(x) - 1.05)) + 0.10 * ss(0.56, 0.48, d)
    elif part == "roof":
        lost = lost + 0.14 * ss(0.14, 0.0, 0.75 - np.abs(x)) + 0.16 * ss(0.64, 0.78, c.n(0.30, 702, 3))
    elif part == "post":
        lost = lost + 0.10
    lost = lost + 0.10 * ss(0.03, 0.0, lines)
    rgb = coat(c, BODY, lost, tone=-0.10 + 0.04 * up)
    rgb = mix(rgb, "SILICATE_DARK", ss(0.5, 0.8, c.n(0.38, 703, 3)) * (0.10 + 0.08 * up))                  # sun-dead patches
    if part == "bonnet":                                           # five louvres on each flank
        for q in np.arange(4.50, 5.02, 0.105):
            m = side & (np.abs(z - q) < 0.030) & (y > 1.10) & (y < 1.235)
            rgb = mix(rgb, "COAL", (m & (z - q < 0.012)) * 0.9)
            rgb = mix(rgb, "TILE_GREEN_GREY", (m & (z - q > 0.018)) * 0.5)
    if part == "side":
        hand = (np.abs(z - 3.42) < 0.070) & (np.abs(y - 1.305) < 0.022)
        rgb = mix(rgb, "LEAD_GREY", ss(0.14, 0.04, np.hypot(z - 3.45, y - 1.29)) * (c.fine > 0.35) * 0.55)  # hands wore the paint off
        rgb = mix(rgb, "COAL", hand * 0.8)
        rgb = mix(rgb, "RUST_BRIGHT", ((lines < 0.022) & (np.abs(z - 4.04) < 0.05) & (np.abs(np.abs(y - 1.1) - 0.22) < 0.035)) * 0.7)     # hinges
        if x.mean() > 0:                                           # the garage number, brushed on by hand; u runs from the nose to the tail
            mark = c.text("2-17", 0.42, 0.155, 0.095, 0.020, 7, 0.03) * (c.n(0.03, 704, 2) < 0.66) * (c.n(0.14, 705, 2) < 0.68)
            rgb = mix(rgb, "WHITEWASH_LIGHT", mark * 0.85)
    rgb = mix(rgb, "COAL", ss(0.010, 0.005, lines) * 0.9)
    rgb = mix(rgb, "GLASS_BLOCK", (np.abs(lines - 0.015) < 0.005) * (c.fine > 0.4) * 0.45)
    return filth(c, rgb, y, z)


def grille(c, x, y, z, **_):
    rgb = ramp(0.3 + 0.6 * (c.n(0.09, 711) - 0.5), ["COAL", "GUARD_BOOTS", "TAR"])
    core = (np.abs((x * 60) % 1 - 0.5) < 0.18) | (np.abs((y * 45) % 1 - 0.5) < 0.14)                          # the radiator behind it
    rgb = mix(rgb, "CINDER", core * 0.45)
    rim = (np.abs(x) > 0.315) | (y > 1.13) | (y < 0.625)
    return np.where(rim[..., None], coat(c, BODY, 0.14), rgb)


def dark(c, x, y, z, **_):
    rgb = ramp(0.40 + 0.7 * (c.n(0.14, 712, 3) - 0.5) + 0.2 * (c.fine - 0.5), DARK)
    return mix(rgb, "RUST", ss(0.58, 0.75, c.n(0.10, 713, 3)) * 0.55)


def steel(c, x, y, z, lost=0.16, **_):
    return filth(c, coat(c, ["COAL", "TAR", "LEAD_GREY", "CINDER"], lost), y, z, 0.8)


def trim(c, x, y, z, **_):
    """The inside of the cab: the same paint, darker with smoke and hands."""
    rgb = coat(c, ["OIL_GREEN_DARK", "FELT_GREY", "ETERNIT_DARK", "PAINT_GREEN_FADED"], 0.06, drip=0)
    rgb = mix(rgb, "SOOT", ss(0.45, 0.75, c.n(0.25, 714, 3)) * 0.5)
    return mix(rgb, "TAR", (np.abs(y - 1.16) < 0.006) * 0.6)


def seat(c, x, y, z, **_):
    rgb = ramp(0.45 + 0.6 * (c.n(0.12, 715, 3) - 0.5) + 0.18 * (c.fine - 0.5), ["TAR", "WOOD_DARK", "WOOD", "DIRT"])
    rgb = mix(rgb, "TAR", (np.abs((x * 9) % 1 - 0.5) < 0.07) * 0.7)
    torn = c.n(0.11, 716, 3) > 0.66
    return mix(rgb, ramp(c.fine, ["STRAW", "WOOL_DARK", "VARNISH_LIGHT"]), torn * 0.9)


def dash(c, x, y, z, **_):
    rgb = coat(c, ["OIL_GREEN_DARK", "FELT_GREY", "ETERNIT_DARK"], 0.05, drip=0)
    for px, r in ((0.38, 0.062), (0.22, 0.035), (0.54, 0.035)):
        d = np.hypot(x - px, y - 1.27)
        rgb = mix(rgb, "WALLPAPER_DARK", (d < r) * 0.85)
        rgb = mix(rgb, "TAR", ((np.abs(d - r) < 0.007) | ((d < r) & (np.abs(x - px - 0.6 * (y - 1.27)) < 0.004))) * 0.9)
    return rgb


def pane(c, x, y, z, **_):
    return depot_paint.glass(c)


def shards(seed, keep=0.035):
    """A smashed pane: see-through but for teeth of dirty glass left in the rubber."""
    def f(c, rgb):
        e = np.minimum(np.minimum(c.u, c.w - c.u), np.minimum(c.v, (c.h - c.v) * 0.55))
        n = 0.60 * c.n((0.035, 0.16, 0.035), seed, 1) + 0.40 * c.n(0.11, seed + 1, 2)
        rgb = ramp(0.5 + 0.8 * (c.n(0.05, seed + 2) - 0.5) + 0.3 * (c.fine - 0.5), ["COAL", "FELT_GREY", "ETERNIT_DARK"])
        rgb = mix(rgb, "COAL", (e < 0.008) * 0.9)
        return rgb, ((e < 0.010) | (e < keep * ss(0.42, 0.52, n) + 0.60 * np.maximum(n - 0.66, 0))).astype(float)
    return f


def wheel(c, x, y, z, mid, rim=0.255, **_):
    """Tyre, steel rim with its holes and nuts; mid = the wheel's middle, axis = along which it turns."""
    q = c.P - np.array(mid["c"])
    w = np.array(mid["w"], float)
    along = q @ w
    flat = q - along[..., None] * w
    r = np.sqrt((flat ** 2).sum(-1))
    e = np.cross(w, [0, 1, 0] if abs(w[1]) < 0.9 else [0, 0, 1])
    e = e / np.linalg.norm(e)
    a = np.arctan2(flat @ np.cross(w, e), flat @ e)
    rgb = ramp(0.48 + 0.6 * (c.n(0.07, 721, 3) - 0.5) + 0.25 * (c.fine - 0.5), ["COAL", "TAR", "SOOT", "CINDER"])
    tread = r > 0.405
    rgb = mix(rgb, "COAL", tread * (((a * 26 / np.pi + np.sign(along) * 0.3) % 1) < 0.34) * 0.9)
    rgb = mix(rgb, "CINDER", (np.abs(r - 0.345) < 0.006) * 0.8)
    crack = (np.abs(c.n(0.06, 722, 2) - 0.5) < 0.02) & (r > 0.28) & ~tread
    rgb = mix(rgb, "MORTAR_DARK", crack * 0.8)
    if c.face.startswith("cap"):
        m = coat(c, ["OIL_GREEN_DARK", "FELT_GREY", "ETERNIT_DARK", "PAINT_GREEN_FADED"], 0.17, drip=0)
        m = mix(m, "COAL", ((np.abs(r - 0.175) < 0.030) & (np.abs((a / np.pi * 3) % 1 - 0.5) < 0.22)) * 0.95)
        m = mix(m, "TAR", (np.abs(r - 0.225) < 0.010) * 0.85)
        nut = np.hypot(r - 0.105, 0.105 * (((a / np.pi * 3 + 0.5) % 1) - 0.5) * np.pi / 3)
        m = mix(mix(m, "COAL", (nut < 0.019) * 0.8), "RUST_BRIGHT", (nut < 0.012) * 0.9)
        rgb = np.where((r < rim)[..., None], m, rgb)
    rgb = mix(rgb, "DIRT", ss(0.50, 0.75, c.n(0.08, 723, 3)) * 0.45)
    return filth(c, rgb, y, z, splash=(0.34, 0.08))


def lamp(c, x, y, z, mid, ok=True, **_):
    dx, dy = x - mid[0], y - mid[1]
    r = np.hypot(dx, dy)
    rim = coat(c, ["LEAD_GREY", "SILICATE_DARK", "SILICATE"], 0.20, drip=0)
    if not c.face.startswith("cap"):
        return rim
    if ok:
        q = ramp(0.45 + 0.12 * np.sin(dx * 380) + 0.6 * (c.n(0.05, 731) - 0.5) - 1.6 * dy, ["GLASS_DIRTY", "SILICATE_DARK", "WHITEWASH_DARK"])
        q = mix(q, "DIRT", ss(0.45, 0.72, c.n(0.06, 732, 3) + 0.25 * ss(0.02, -0.08, dy)) * 0.7)
        q = mix(q, "COAL", (np.abs(dx * 0.7 + dy - 0.02 + 0.03 * (c.n(0.03, 733) - 0.5)) < 0.004) * 0.9)
    else:
        q = mix(brown(c), "COAL", ss(0.10, 0.03, r) * 0.9)
        q = mix(q, "COPPER_DARK", (np.hypot(dx - 0.02, dy + 0.03) < 0.014) * 0.8)
    return np.where((r < 0.098)[..., None], q, rim)


PAINTERS = dict(body=body, grille=grille, dark=dark, steel=steel, trim=trim, seat=seat, dash=dash, pane=pane, wheel=wheel, lamp=lamp)


# ================================================================ the walls of the hall. P: x, z from its middle, y from the floor

TOP = 5.4                                                          # the ceiling over the floor
BAYS = [(z - 102.78, str(i + 1)) for i, z in enumerate((95.3, 100.4, 105.5, 110.6))]
# where the plaster has come off down to the brick: wall, along, y, half width, half height
BRICK = [("E", -4.15, 3.95, 0.80, 0.62), ("E", -0.35, 0.45, 0.95, 0.60), ("E", 5.35, 3.60, 0.70, 1.05), ("E", -9.0, 1.2, 0.55, 0.9), ("E", 9.1, 0.5, 0.9, 0.7),
         ("S", -1.15, 2.95, 0.75, 0.50), ("S", 1.45, 0.40, 0.85, 0.50), ("S", 3.3, 4.3, 0.5, 0.6), ("N", 0.9, 3.9, 0.95, 0.7), ("N", -2.9, 0.5, 0.7, 0.8),
         ("W", -5.0, 3.05, 0.42, 1.0), ("W", 0.17, 1.3, 0.55, 0.9), ("W", 5.3, 4.2, 0.9, 0.5), ("W", -9.6, 4.4, 0.5, 0.6)]
# water from the roof: wall, along, how far down, half width
LEAKS = [("E", -3.9, 3.6, 0.55), ("E", -1.2, 1.9, 0.22), ("E", 1.1, 4.4, 0.34), ("E", 5.5, 4.9, 0.65), ("E", 8.6, 2.3, 0.3), ("E", -8.1, 3.0, 0.35), ("S", -3.3, 4.4, 0.4),
         ("S", 0.55, 2.0, 0.30), ("S", 3.1, 4.9, 0.45), ("N", 1.0, 4.0, 0.6), ("N", -1.6, 2.2, 0.25), ("W", -5.0, 4.0, 0.4), ("W", 5.2, 2.6, 0.6), ("W", 0.2, 3.1, 0.35)]

# cracks: wall, along, from, to (height), lean
CRACKS = [("E", -6.1, 1.9, 5.4, 0.25), ("E", 2.4, 0.3, 3.2, -0.35), ("E", 7.4, 2.4, 5.0, 0.3), ("S", -2.4, 2.1, 4.2, -0.4), ("N", 2.3, 1.0, 5.4, 0.2), ("W", 2.7, 3.5, 5.3, 0.3)]


def bricks(c, a, y):
    """Courses laid by their place on the wall, each brick its own tone, the joints washed out."""
    bw, bh = 0.27, 0.088
    row = np.floor(y / bh)
    u = a / bw + 0.5 * (row % 2)
    col = np.floor(u)
    own = kit._hash(col, row, np.zeros_like(col), 77)
    fu, fv = (u - col) * bw, (y / bh - row) * bh
    rgb = ramp(0.20 + 0.55 * own + 0.35 * (c.n(0.06, 741, 2) - 0.5) + 0.15 * (c.fine - 0.5), ["BRICK_SOOT", "BRICK_DARK", "BRICK_DARK", "OXIDE_RED", "BRICK_RED"])
    rgb = mix(rgb, "CINDER", 0.16 + 0.45 * ss(0.45, 0.75, c.n(0.35, 744, 3)))                                # soot and dust on the brick
    joint = (fu < 0.020) | (fv < 0.019)
    rgb = np.where(joint[..., None], ramp(0.5 + c.n(0.10, 742) - 0.5, ["TAR", "MORTAR_DARK", "MORTAR_GREY"]), rgb)
    return mix(rgb, "SILICATE", ss(0.60, 0.72, c.n(0.16, 743, 3)) * 0.55)                                    # render still stuck on


def wall(c, side="E", **_):
    P = c.P
    y = P[..., 1]
    a = P[..., 2] if side in "EW" else P[..., 0]
    huge, big, mid, small = c.n(2.3, 751, 3), c.n(0.8, 752, 3), c.n(0.20, 753, 3), c.n(0.05, 754, 2)
    line = 1.52 + 0.012 * np.sin(a * 1.7) + 0.014 * (c.n(0.10, 755) - 0.5)
    lime = ramp(0.36 + 0.62 * (huge - 0.5) + 0.45 * (big - 0.5) + 0.25 * (mid - 0.5) + 0.10 * (c.fine - 0.5), ["MORTAR_DARK", "SILICATE_DARK", "WHITEWASH_DARK", "SILICATE_LIGHT", "PLASTER"])
    lime = mix(lime, "WALLPAPER_LIGHT", ss(0.50, 0.75, c.n(1.4, 756, 3)) * 0.35)                               # smoke and years made it yellow
    oil = ramp(0.46 + 0.45 * (huge - 0.5) + 0.45 * (big - 0.5) + 0.30 * (mid - 0.5) + 0.14 * (c.fine - 0.5), ["OIL_GREEN_DARK", "GUARD_GREEN", "PAINT_GREEN_FADED", "TILE_GREEN_GREY"])
    low = y < line
    rgb = np.where(low[..., None], oil, lime)
    rgb = mix(rgb, "LAMPERIA_LINE", (np.abs(y - line) < 0.016) * (small < 0.70) * 0.9)
    # --- a coat that let go: the render under it
    leak, tide = np.zeros(y.shape), np.zeros(y.shape)
    for s, at, down, half in LEAKS:
        if s != side:
            continue
        t = (TOP - y) / down
        wob = 0.35 * (c.n((0.35, 1.0, 0.35), 757, 3) - 0.5) + 0.10 * (c.n((0.05, 1.2, 0.05), 758, 2) - 0.5)
        d = np.abs(a - at + 1.5 * wob) / (half * (0.35 + 0.95 * np.clip(1 - t, 0, 1) ** 1.6) + 1e-6)
        m = ss(1.15, 0.55, d + 0.5 * (mid - 0.5)) * ss(1.05, 0.80, t + 0.45 * (c.n((0.09, 1.5, 0.09), 759, 2) - 0.5))
        leak = np.maximum(leak, m)
        tide = np.maximum(tide, ((m > 0.05) & (m < 0.45)).astype(float))
    gone = 0.52 * c.n(0.62, 761, 3) + 0.30 * mid + 0.18 * small + 0.10 * leak + 0.06 * low + 0.10 * ss(0.5, 0.0, y)
    bare = gone > 0.645
    render = ramp(0.48 + 0.6 * (big - 0.5) + 0.35 * (small - 0.5) + 0.18 * (c.fine - 0.5), ["CONCRETE_DARK", "MORTAR_GREY", "SILICATE", "CONCRETE"])
    rgb = np.where(bare[..., None], render, rgb)
    # --- and here the render went too
    deep = np.full(y.shape, 9.0)
    for s, at, h, ra, rh in BRICK:
        if s == side:
            deep = np.minimum(deep, np.hypot((a - at) / ra, (y - h) / rh))
    deep = deep + 1.75 * (c.n(0.60, 762, 3) - 0.5) + 0.55 * (mid - 0.5) + 0.12 * (small - 0.5)
    hole, rim = deep < 0.86, (deep >= 0.86) & (deep < 1.02)
    rgb = np.where(rim[..., None], render, rgb)
    rgb = np.where(hole[..., None], bricks(c, a, y), rgb)
    for m, k in ((bare | rim, 0.45), (hole, 0.85)):                # the broken edge: shade under it, light on its lower lip
        rgb = mix(rgb, "TAR", (m & ~np.roll(m, 4, 0)) * k)
        rgb = mix(rgb, "WHITEWASH_LIGHT", (~m & np.roll(m, 3, 0)) * 0.35)
    # --- hands, tyres, water, smoke
    film = ss(0.44, 0.70, 0.6 * c.n((1.3, 2.2, 1.3), 771, 3) + 0.4 * big)                                      # dust that stuck to the damp: whole clouds of it
    rgb = mix(rgb, "CINDER", film * 0.42)
    if side == "E":
        for at, word in BAYS:
            size = 0.46
            ink = c.text(word, a_to_u(c, at) - size / 2 + 0.03, TOP - 3.35, size, 0.085, 11 + ord(word), 0.03)
            ink = np.maximum(ink, 0) * (c.n(0.05, 763, 2) < 0.72) * ~hole
            rgb = mix(rgb, "OXIDE_RED", ink * 0.85)
            below = (np.abs(a - at - 0.05) < 0.20) & (y < 2.75) & (y > 2.15) & (c.n((0.016, 2.0, 0.016), 764, 1) > 0.80)
            rgb = mix(rgb, "OXIDE_RED", below * ss(2.15, 2.7, y) * 0.5)                                       # the brush was too wet
            puff = np.hypot((a - at + 0.75) / 0.95, (y - 0.75) / 0.85) + 0.9 * (big - 0.5) + 0.35 * (mid - 0.5)  # exhausts blew here for thirty years
            rgb = mix(rgb, "SOOT", ss(1.0, 0.35, puff) * 0.72)
            rub = (np.abs(y - 0.92 - 0.03 * np.sin(a * 5)) < 0.035) & (np.abs(a - at - 0.1) < 1.05) & (c.n((0.3, 0.02, 0.3), 765, 2) > 0.45)
            rgb = mix(rgb, "TAR", rub * 0.75)                                                                 # tailboards
    rgb = mix(rgb, "WOOD_DARK", leak * (0.42 + 0.35 * ss(0.45, 0.7, c.n((0.09, 1.1, 0.09), 766, 3))))
    rgb = mix(rgb, "WALLPAPER_DARK", tide * 0.45)
    rgb = mix(rgb, "MOSS", leak * ss(0.60, 0.72, mid) * ss(1.6, 0.3, y) * 0.5)
    rgb = mix(rgb, "TAR", ss(0.60, 0.02, y + 0.55 * (big - 0.5) + 0.25 * (mid - 0.5)) * 0.72)
    rgb = mix(rgb, "MUD", ((c.n((0.05, 0.05, 0.05), 767, 1) > 0.80) & (y < 0.9 * c.n(0.5, 768) + 0.15)) * 0.55)  # splashes
    rgb = mix(rgb, "SOOT", ss(3.3, 5.4, y + 1.3 * (huge - 0.5) + 0.5 * (big - 0.5)) * 0.78)
    warp = 0.55 * (c.n(0.9, 769, 3) - 0.5) + 0.08 * (c.n(0.12, 770, 2) - 0.5)                                  # a few settling cracks, each in its own place
    crack = np.zeros(y.shape, bool)
    for s, at, y0, y1, lean in CRACKS:
        if s == side:
            crack |= (np.abs(a - at - lean * (y - y0) + warp) < 0.013) & (y > y0) & (y < y1) & ~hole
    rgb = mix(rgb, "TAR", crack * 0.75)
    corner = np.minimum(3.6 - np.abs(P[..., 0]) if side in "SN" else 9.82 - np.abs(P[..., 2]), 9)
    return mix(rgb, "TAR", ss(0.50, 0.0, corner + 0.25 * (mid - 0.5)) * 0.45)


def a_to_u(c, at):
    """Place along an east wall quad -> u on it (u runs to larger z)."""
    return at - c.P[..., 2].min()


# ================================================================ oil on the floor

def stain(names, seed, reach=0.72):
    def f(c, rgb):
        du, dv = (c.u / c.w - 0.5) * 2, (c.v / c.h - 0.5) * 2
        q = np.hypot(du, dv) + 0.95 * (c.n(0.30, seed, 3) - 0.5) + 0.25 * (c.n(0.05, seed + 1, 2) - 0.5)
        q = np.where(np.maximum(np.abs(du), np.abs(dv)) > 0.97, 9.0, q)
        rgb = ramp(0.45 + 0.9 * (c.n(0.10, seed + 2, 3) - 0.5) + 0.3 * (c.fine - 0.5), names)
        return mix(rgb, names[0], (q < reach - 0.25) * 0.5), ((q < reach) & ((q < reach - 0.2) | (c.n(0.03, seed + 3, 1) < 0.66))).astype(float)
    return f
