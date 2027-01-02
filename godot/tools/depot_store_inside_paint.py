"""Paint for the rooms of the warehouse sklad2 (#1278), set "store_inside" of bake_depot_props.py. First room: the pattern shop.

A foundry pattern is glued up from short pieces of pine and alder, ring over ring, so that it does not warp; it is made in two halves that
meet on dowels; it is varnished or painted (red for iron, blue for steel, its core prints black) and every casting rubs some paint off.
Everything is placed by c.P (metres on the piece) or by the face's own u, v, never by a tile. Colours: palette names only.
"""
import numpy as np
import cellar_props_kit as kit
from cellar_props_kit import mix, n3, ramp, ss
from cellar_props_shapes import brushed

BARE = ["MUD", "WOOD_DARK", "WOOD", "VARNISH", "VARNISH_LIGHT", "STRAW"]
FRESH = ["WOOD", "VARNISH_LIGHT", "STRAW", "WOOL", "WALLPAPER_LIGHT"]
RED = ["BRICK_SOOT", "OXIDE_RED", "OXIDE_RED", "BRICK_DARK"]
BLUE = ["GUARD_OLD_COAT_DARK", "GUARD_OLD_COAT", "GUARD_OLD_CAP_CROWN", "LEAD_GREY"]
GREEN = ["OIL_GREEN_DARK", "OIL_GREEN_DARK", "LOCO_GREEN", "PAINT_GREEN_FADED"]
YELLOW = ["WALLPAPER_DARK", "WALLPAPER_DARK", "WOOL", "SAFETY_YELLOW_FADED"]
PRINT = ["NEAR_BLACK", "COAL", "TAR", "SOOT"]                       # core prints are black in every foundry
SAWDUST = ["FLOORBOARDS", "WOOD", "WOOL_DARK", "STRAW"]


def cells(c, lam, seg):
    """The glued-up pieces: row, column, distance to the nearest joint (m), and the axes along and across the grain."""
    if c.face == "skin":
        a, b = c.u, c.v
    elif c.face.startswith("cap"):
        a, b, seg = c.u, c.v, 9.0
    else:
        a, b = (c.v, c.u) if c.ch.grain == "v" else (c.u, c.v)
        seg = seg * 3
    row = np.floor(b / lam + 0.12 * np.sin(c.seed % 7))
    fb = b / lam + 0.12 * np.sin(c.seed % 7) - row
    a2 = a + seg * kit._hash(row, row * 0 + 3, row * 0, c.seed % 991)
    column = np.floor(a2 / seg)
    fa = a2 / seg - column
    return row, column, np.minimum(np.minimum(fb, 1 - fb) * lam, np.minimum(fa, 1 - fa) * seg), a, b


def timber(c, lam=0.055, seg=0.24, names=None, tone=0.0):
    """Bare glued wood: every piece its own shade and its own grain, a dark line where two meet."""
    row, column, joint, a, b = cells(c, lam, seg)
    own = kit._hash(row, column, row * 0 + 7, c.seed % 991)
    Q = np.dstack([a / 0.16 + own * 50, b / 0.0075 + own * 90, own * 31])
    t = 0.50 + tone + 0.34 * (own - 0.5) + 0.42 * (n3(Q, 1.0, 5) - 0.5) + 0.22 * (c.n(0.30, 11) - 0.5) + 0.10 * (c.fine - 0.5)
    rgb = ramp(t, names or BARE)
    return mix(rgb, "MUD", (joint < 0.0036) * 0.62)


def pattern(c, paint=None, lost=0.0, lam=0.055, seg=0.24, names=None, split=True, tone=0.0, **_):
    """Painted pattern: old foundry paint chipped to the glued wood at the edges, the two halves' parting line down the front."""
    rgb = timber(c, lam, seg, names, tone)
    if paint:
        big, small = c.n(0.34, 21, 2), c.n(0.06, 22, 2)
        skin = ramp(0.48 + 0.55 * (big - 0.5) + 0.35 * (small - 0.5) + 0.20 * (c.fine - 0.5), paint)
        _, _, joint, a, b = cells(c, lam, seg)
        rim = np.minimum(c.v, c.h - c.v) if c.face == "skin" else c.edge
        gone = 0.60 * c.n(0.19, 23, 3, True) + 0.25 * c.n(0.035, 24, 2, True) + 0.15 * c.fine + lost + 0.26 * ss(0.035, 0.0, rim) + 0.05 * (joint < 0.006)
        on = (gone < 0.66).astype(float)
        rgb = rgb * (1 - on[..., None]) + skin * on[..., None]
        rgb = mix(rgb, "MUD", np.clip(on - np.roll(on, 1, 0), 0, 1) * 0.5)
    else:
        rgb = mix(rgb, "VARNISH", ss(0.45, 0.7, c.n(0.25, 25, 3)) * 0.35)
    if split:
        if c.face == "skin":
            for q in (0.25, 0.75):
                d = np.abs(c.u - q * c.w + 0.0015 * np.sin(c.v * 9))
                rgb = mix(rgb, "NEAR_BLACK", (d < 0.0042) * 0.9)
                rgb = mix(rgb, "STRAW", ((d >= 0.0042) & (d < 0.009) & (c.n(0.05, 26) > 0.5)) * 0.35)
        elif c.face.startswith("cap"):
            rgb = mix(rgb, "NEAR_BLACK", (np.abs((c.P - c.ch.disc["c"])[..., 0]) < 0.004) * 0.9)
    return mix(rgb, "TAR", ss(0.58, 0.72, c.n(0.11, 27, 3)) * 0.30)                      # hands, moulding sand, oil


def chalk(words, y, size=0.055, seed=3, q=0.75, du=0.0, colour="WHITEWASH_LIGHT"):
    """A number chalked on a round skin (q = where round it: 0.75 is the front) with its middle at height y over the piece's floor."""
    def f(c, rgb):
        if c.face not in ("skin", "+z"):
            return rgb
        long = size * (len(words) * 1.28 - 0.28)
        row = np.argmin(np.abs(c.P[:, 0, 1] - y))
        u = (q if c.face == "skin" else 0.5) * c.w + du - long / 2
        flip = c.face == "skin" and c.P[0, 0, 1] < c.P[-1, 0, 1]   # a skin that starts at the floor is painted upside down
        m = c.text(words, u, c.v[row, 0] - size * 0.7, size, size * 0.24, seed, 0.03)
        if flip:
            m = c.text(words, u, c.h - c.v[row, 0] - size * 0.7, size, size * 0.24, seed, 0.03)[::-1]
        return brushed(c, rgb, m, colour, 0.85)
    return f


def jacket(c, **_):
    """A wadded jacket: navy-black cotton gone grey on the folds, quilted in upright rows, wadding out of two tears."""
    folds = c.n((0.11, 0.05, 0.11), 31, 2)
    t = 0.42 + 0.75 * (folds - 0.5) + 0.35 * (c.n(0.3, 32) - 0.5) + 0.18 * (c.fine - 0.5)
    rgb = ramp(t, ["COAL", "WORKER_QUILT", "TAR", "GUARD_OLD_TROUSERS", "FELT_GREY"])
    q = (c.u / 0.062) % 1
    rgb = mix(rgb, "COAL", ((q < 0.13) & ((c.v / 0.022) % 1 < 0.75)) * 0.75)
    rgb = mix(rgb, "LEAD_GREY", ((q > 0.40) & (q < 0.65) & (c.n(0.06, 33) > 0.56)) * 0.30)
    wool = (c.n(0.085, 34, 3, True) > 0.855)
    rgb = mix(rgb, ramp(c.fine, ["MUD", "WALLPAPER_DARK", "WOOL_DARK"]), wool * 0.85)
    rgb = mix(rgb, "MUD", ss(0.03, 0.0, np.minimum(c.v, c.h - c.v)) * 0.55)
    return mix(rgb, "MORTAR_GREY", ss(0.35, 0.9, c.N[..., 1]) * (c.fine > 0.55) * 0.55)                # sawdust and lime on the shoulders


def tarp(c, **_):
    """Canvas over a pattern: dark in the folds, bleached on their backs, old water rings, dust on top, a stitched hem."""
    turn = (c.u / c.w)
    fold = np.sin(turn * 2 * np.pi * 9 + 1.5 * c.n(0.25, 41)) * ss(1.5, 0.8, c.P[..., 1])
    t = 0.48 + 0.22 * fold + 0.50 * (c.n(0.32, 42, 3) - 0.5) + 0.20 * (c.fine - 0.5) + 0.04 * np.sin(c.v * 400)
    rgb = ramp(t, ["COAL", "TAR", "FLOOR_DARK", "GRASS_DULL", "GUARD_GREEN_DARK"])
    ring = c.n(0.5, 43, 2)
    rgb = mix(rgb, "WALLPAPER_DARK", (np.abs(ring - 0.60) < 0.010) * 0.55)
    rgb = mix(rgb, "MUD", ss(0.62, 0.8, ring) * 0.35)
    rgb = mix(rgb, "COAL", (np.abs(c.h - c.v - 0.035) < 0.004) * ((c.u / 0.03) % 1 < 0.6) * 0.7)
    return mix(rgb, ramp(c.fine, ["MORTAR_GREY", "WOOL"]), ss(0.25, 0.85, c.N[..., 1]) * (c.n(0.05, 44) > 0.45) * 0.38)


def iron(c, **_):
    return mix(kit.metal(c, amount=0.8), "LEAD_GREY", ss(0.55, 0.75, c.n(0.07, 51, 2, True)) * 0.35)


def drawing(c, rgb):
    """A blueprint of a flanged pipe, sun-bleached along one side, a cup ring, its corners gone."""
    if c.face not in ("+y", "quad"):
        return rgb
    rgb = ramp(0.45 + 0.7 * (c.n(0.10, 61, 3) - 0.5) + 0.35 * (c.u / c.w - 0.5) + 0.12 * (c.fine - 0.5), ["GUARD_OLD_COAT_DARK", "GUARD_OLD_COAT", "GUARD_OLD_CAP_TOP", "BLUEPRINT"])
    w, h = c.w, c.h
    R = lambda a, b, d, e: [(a * w, b * h), (d * w, b * h), (d * w, e * h), (a * w, e * h), (a * w, b * h)]
    lines = [R(.04, .06, .96, .94), R(.64, .76, .96, .94), R(.16, .30, .21, .66), R(.55, .30, .60, .66), R(.21, .38, .55, .58), [(.10 * w, .48 * h), (.68 * w, .48 * h)], [(.16 * w, .74 * h), (.60 * w, .74 * h)]]
    ring = [(w * .80 + .055 * np.cos(a), h * .38 + .055 * np.sin(a)) for a in np.linspace(0, 6.3, 20)]
    rgb = mix(rgb, "WHITEWASH_DARK", c.strokes(lines + [ring, [(x * .5 + w * .40, y * .5 + h * .19) for x, y in ring]], 0.0055) * (c.fine > 0.12) * 0.85)
    rgb = mix(rgb, "WOOD_DARK", (np.abs(np.hypot(c.u - w * .36, c.v - h * .82) - 0.04) < 0.004) * 0.7)
    for q in (0.34, 0.67):
        rgb = mix(rgb, "WHITEWASH_DARK", (np.abs(c.u - q * w) < 0.004) * 0.5)
    return rgb


# ================================================================ the room: one picture for each wall, one for the floor

def _opening(a, y, windows):
    """Distance to the nearest arched window (m, 0 inside it). windows = middle along the wall; 1.2 wide, sill 0.6, arch from 1.5 to 2.1."""
    d = np.full(y.shape, 9.0)
    for m in windows:
        x = np.abs(a - m)
        low = np.hypot(np.maximum(x - 0.6, 0), np.maximum(np.maximum(0.6 - y, y - 1.5), 0))
        d = np.minimum(d, np.where(y > 1.5, np.maximum(np.hypot(x, y - 1.5) - 0.6, 0), low))
    return d


def wall(c, side, windows, end):
    """Limewash over dark brick, a dull oil-paint dado, all of it let go by patches as large as a man; grime from the floor, soot under
    the ceiling, rain marks under every sill. It frays out at `end` (m along the wall), where the bare shop goes on."""
    y = c.P[..., 1]
    a = c.P[..., 0] if side == "S" else c.P[..., 2]
    big, mid, small = c.n(1.1, 71, 3), c.n(0.24, 72, 3), c.n(0.05, 73, 2)
    # --- the brick under everything: one course 77 mm
    row = np.floor(y / 0.077)
    x = a + 0.13 * (row % 2)
    brick = np.floor(x / 0.26)
    own = kit._hash(row, brick, row * 0, 1278)
    rgb = ramp(0.42 + 0.50 * (own - 0.5) + 0.35 * (mid - 0.5) + 0.2 * (c.fine - 0.5), ["TAR", "SOOT", "BRICK_SOOT", "BRICK_SOOT"])
    rgb = mix(rgb, "MORTAR_DARK", ((y / 0.077) % 1 < 0.17) | ((x / 0.26) % 1 < 0.05))
    # --- limewash, coat over coat; a dado of oil paint to 1.35 m
    lime = ramp(0.45 + 0.60 * (big - 0.5) + 0.40 * (mid - 0.5) + 0.14 * (c.fine - 0.5), ["CONCRETE_DARK", "SILICATE_DARK", "WHITEWASH_DARK", "SILICATE_LIGHT"])
    line = 1.35 + 0.012 * np.sin(a * 1.7) + 0.014 * (c.n(0.12, 74) - 0.5)
    oil = ramp(0.46 + 0.50 * (big - 0.5) + 0.35 * (mid - 0.5) + 0.15 * (c.fine - 0.5), ["OIL_GREEN_DARK", "GUARD_GREEN", "ETERNIT_DARK", "PAINT_GREEN_FADED"])
    gone = 0.62 * c.n((0.75, 0.55, 0.75), 75, 3) + 0.26 * mid + 0.12 * small + 0.10 * ss(0.5, 0.0, y)
    near = _opening(a, y, windows)
    gone = gone + 0.16 * ss(0.30, 0.0, near)
    coat = gone < 0.585
    rgb = np.where(coat[..., None], np.where((y < line)[..., None], oil, lime), rgb)
    thin = coat & (gone > 0.555) & (y < line)                      # under the oil paint the lime shows first
    rgb = mix(rgb, "SILICATE_DARK", thin * 0.8)
    rgb = mix(rgb, "LAMPERIA_LINE", (np.abs(y - line) < 0.013) * coat * (small < 0.7) * 0.85)
    rgb = mix(rgb, "TAR", (coat & ~np.roll(coat, -2, 0)) * 0.55)
    # --- what happened to the whole wall
    for m in windows:                                              # rain came in over each sill
        k = ss(0.55, 0.1, np.abs(a - m + 0.10 * np.sin(m * 7))) * (y < 0.6) * ss(0.35, 0.65, c.n((0.07, 2.5, 0.07), 76, 2))
        rgb = mix(rgb, "MUD", k * 0.60)
    rgb = mix(rgb, "TAR", ss(0.55, 0.0, y + 0.5 * (mid - 0.5)) * 0.60)
    rgb = mix(rgb, "SOOT", ss(2.1, 3.4, y + 1.0 * (big - 0.5)) * 0.72)
    wet = c.n((0.13, 4.0, 0.13), 77, 2)
    rgb = mix(rgb, "WOOD_DARK", ss(0.66, 0.76, wet) * ss(1.2, 3.2, y) * (c.fine > 0.2) * 0.45)
    fray = ss(0.0, 1.5, end - a + 1.3 * (c.n(0.7, 78, 3) - 0.5))
    return rgb, ((near > 0.0) & (fray > 0.05 + 0.9 * small)).astype(float)


def floor(c, rgb, bench, fw, fd):
    """Old boards along x over the concrete, each its own length, sawdust where the work was: round the bench, drifted along the walls.
    bench = (x0, x1, z0, z1). The deck runs out at x fw and z fd, board by board."""
    x, z = c.P[..., 0], c.P[..., 2]
    wide = 0.165
    row = np.floor(z / wide + 0.25 * np.sin(z * 0.9))
    fz = z / wide + 0.25 * np.sin(z * 0.9) - row
    h = lambda k: kit._hash(row, row * 0 + k, row * 0, 1279)
    long = 2.6 + 1.2 * h(1)
    q = (x + 4 * h(2)) / long
    col, fx = np.floor(q), q - np.floor(q)
    own = kit._hash(row, col, row * 0 + 5, 1280)
    Q = np.dstack([x / 0.30 + own * 40, z / 0.010, own * 23])
    t = 0.50 + 0.42 * (own - 0.5) + 0.35 * (n3(Q, 1.0, 81) - 0.5) + 0.35 * (c.n(1.2, 82, 2) - 0.5) + 0.12 * (c.fine - 0.5)
    rgb = ramp(t, ["TAR", "WOOD_DARK", "CINDER", "DIRT", "SILICATE_DARK"])
    ends = np.minimum(fx, 1 - fx) * long
    rgb = mix(rgb, "NEAR_BLACK", ((np.minimum(fz, 1 - fz) < 0.045 + 0.03 * own) | (ends < 0.010)) * 0.85)
    rgb = mix(rgb, "RUST", ((np.abs(ends - 0.05) < 0.013) & (np.abs(np.abs(fz - 0.5) - 0.25) < 0.07)) * 0.8)
    rgb = mix(rgb, "TAR", ss(0.60, 0.72, c.n(0.65, 83, 3)) * 0.60)                                    # glue, oil
    walk = ss(0.9, 0.2, np.abs(x - 3.4 - 0.25 * np.sin(z)))                                         # the way from the stairs
    rgb = mix(rgb, "MUD", walk * (c.n(0.2, 84, 3) > 0.45) * 0.35)
    bx, bz = np.maximum(np.maximum(bench[0] - x, x - bench[1]), 0), np.maximum(np.maximum(bench[2] - z, z - bench[3]), 0)
    dust = 0.8 * ss(0.95, 0.0, np.hypot(bx, bz) + 1.9 * (c.n(0.45, 85, 3) - 0.42)) + 0.45 * ss(0.5, 0.0, np.minimum(x, z) + 0.5 * (c.n(0.3, 86, 3) - 0.5))
    dust = np.clip(dust, 0, 1) * (1 - 0.5 * walk)
    chips = (c.n((0.05, 1, 0.022), 87, 1) > 0.80) * (dust > 0.30)
    rgb = mix(rgb, ramp(0.45 + 0.6 * (c.n(0.07, 88) - 0.5) + 0.5 * (c.fine - 0.5), SAWDUST), (0.55 * c.fine + 0.45 * c.n(0.08, 89, 2) < dust * 0.80) * 0.72)
    rgb = mix(rgb, "STRAW", chips * (c.fine > 0.3) * 0.8)
    keep = (x < fw - 1.5 * h(3) ** 2) & (row * wide < fd - 0.25) & (kit._hash(row, col, row * 0 + 9, 1281) > 0.035)
    return rgb, keep.astype(float)


# ================================================================ the ceiling and the moonlight (the pieces stand on the room's middle; x, z below = metres from its south-west corner)

LEAKS = ((11.9, 7.4, 1.5), (1.3, 4.2, 1.1), (15.4, 17.9, 1.3))      # where the roof lets the rain in: x, z, radius


def ceiling(c, rgb, joists, girders, part="boards"):
    """Boards along z on joists along x, limewashed once, brown-black with the smoke of the glue stove by the bench. Big calm patches only:
    nothing as small as a fleck, because a pale fleck on a dark ceiling reads as a star. part = boards, joist or girder."""
    x, z = c.P[..., 0] + 8.6, c.P[..., 2] + 10.6
    big, mid = c.n(1.9, 171, 3), c.n((0.30, 0.30, 0.75), 172, 3)
    if part == "boards":
        row = np.floor(x / 0.175)
        fx = x / 0.175 - row
        q = (z + 5 * kit._hash(row, row * 0 + 1, row * 0, 1282)) / 4.3
        ends = np.minimum(q - np.floor(q), 1 - q + np.floor(q)) * 4.3
        own = kit._hash(row, np.floor(q), row * 0 + 2, 1283)
        joint = (np.minimum(fx, 1 - fx) < 0.085) | (ends < 0.02)
        grain = n3(np.dstack([x / 0.035, own * 30, z / 0.9]), 1.0, 173, 2)
    else:
        own, joint = np.full(x.shape, kit._hash(np.array([c.seed % 97]), np.array([3]), np.array([5]), 1284)[0]), np.zeros(x.shape, bool)
        along, across = (x, z) if part == "joist" else (z, x)
        grain = n3(np.dstack([along / 0.9, c.P[..., 1] / 0.03, across / 0.03]), 1.0, 174, 2)
    wood = ramp(0.44 + 0.34 * (own - 0.5) + 0.34 * (grain - 0.5) + 0.3 * (mid - 0.5), ["NEAR_BLACK", "TAR", "SOOT", "WOOD_DARK", "CINDER"])
    lime = ramp(0.50 + 0.60 * (big - 0.5) + 0.22 * (own - 0.5) + 0.28 * (mid - 0.5), ["CINDER", "MORTAR_DARK", "CONCRETE_DARK", "SILICATE_DARK"])
    gone = 0.66 * c.n((0.9, 0.9, 1.7), 175, 2) + 0.34 * mid + 0.10 * (own - 0.5) + (0.0 if part == "boards" else 0.06)
    rgb = np.where((gone < 0.56)[..., None], lime, wood)
    for lx, lz, r in LEAKS:                                        # brown water rings, the lime gone in the middle
        d = np.hypot(x - lx, (z - lz) * 0.8) / r + 0.9 * (c.n(0.55, 176, 2) - 0.5)
        rgb = mix(rgb, "WOOD_DARK", ss(1.0, 0.75, d) * 0.65)
        rgb = mix(rgb, "TAR", ss(0.6, 0.3, d) * 0.55)
        rgb = mix(rgb, "GUARD_BOOTS", (np.abs(d - 0.93) < 0.06) * 0.6)
    smoke = ss(4.6, 0.6, np.hypot(x - 6.4, z - 5.2) + 2.2 * (big - 0.5))
    rgb = mix(rgb, "SOOT", 0.20 + 0.62 * smoke)
    rim = np.minimum(np.minimum(x, 17.2 - x), np.minimum(z, 21.2 - z))
    rgb = mix(rgb, "TAR", ss(0.7, 0.0, rim + 0.5 * (mid - 0.5)) * 0.55)
    if part == "boards":
        rgb = mix(rgb, "NEAR_BLACK", joint * 0.55)
        for a, half in [(z - j, 0.07) for j in joists] + [(x - g, 0.11) for g in girders]:
            rgb = mix(rgb, "NEAR_BLACK", ss(half + 0.13, half, np.abs(a)) * 0.55)   # the shade beside a beam
    elif part == "joist":
        for g in girders:
            rgb = mix(rgb, "NEAR_BLACK", ss(0.24, 0.11, np.abs(x - g)) * 0.5)
    return mix(rgb, "NEAR_BLACK", (np.abs(c.N[..., 1]) < 0.5) * 0.35)


def sky(c, rgb, win):
    """The night sky behind one window, painted as light (layer "moon" is added to what is there): one bank of cloud runs on behind all of
    them, whole panes dimmer than the empty ones, nothing where a pane is tin or paper. win = a record of works_windows.json."""
    a, y = (c.P[..., 0] - 87.0, c.P[..., 1] + 8.6) if win["side"] in "SN" else (c.P[..., 2] + 120.0, c.P[..., 1] + 8.6)
    u = (a - win["at"]) * win["dir"]
    t = 0.62 + 1.1 * (c.n((1.5, 0.34, 1.5), 181, 2) - 0.5) + 0.10 * (y - 10.0)
    half = win["w"] / 2
    col = np.clip(((u + half) / win["w"] * win["cols"]).astype(int), 0, win["cols"] - 1)
    row = np.clip(((win["y1"] - y) / (win["y1"] - win["y0"]) * win["rows"]).astype(int), 0, win["rows"] - 1)
    row = np.where(y > win["y1"], 0, row)
    pane = np.array([list(r) for r in win["panes"].split(" ")])[row, col]
    rgb = ramp(t - 0.22 * (pane != "o"), ["MORTAR_GREY", "WHITEWASH_DARK", "SILICATE_LIGHT", "WHITEWASH_LIGHT"])
    inside = (np.abs(u) < half) & ((y <= win["y1"]) | (np.hypot(u, y - win["y1"]) < half))
    return rgb, (inside & (pane != "s") & (pane != "p")).astype(float)


def wash(c, rgb, windows):
    """What that sky leaves on the wall: a weak pool round and under every window, down to the floor. Light to be added, black = none."""
    x, y = c.P[..., 0] + 8.6, c.P[..., 1]
    near = _opening(x, y, windows)
    k = ss(0.95, 0.0, near)
    for m in windows:
        k = np.maximum(k, 0.85 * ss(1.15, 0.25, np.abs(x - m)) * (y < 0.7) * ss(-0.35, 0.5, y))
    k = k * (0.72 + 0.9 * (c.n(0.45, 182, 3) - 0.5))
    return ramp(k, ["NEAR_BLACK", "FELT_GREY", "CONCRETE_DARK", "MORTAR_GREY"]), ((near > 0) & (k > 0.06)).astype(float)
