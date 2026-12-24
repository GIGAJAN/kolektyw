"""Paint for the lathe and the press of depot 6's workshops (#609): thirty years of machine paint, oil, hands and damp.

Cast iron wears two coats: faded grey-green over an older dark green, chipped to dark steel at edges and wherever hands went
(HANDS). Oil has soaked down from the bearings (OIL) and taken the dust with it. Rust only from the floor up, in chips and on
the bare ground steel. c.P is metres on the machine (depot_machines_shapes.py), so everything sits where it belongs.
Colours: palette names only.
"""
import numpy as np
import cellar_props_kit as kit
from cellar_props_kit import mix, ramp, ss, n3
from depot_paint import runs, seg

SHIFT = {"lathe": (0.0, 0.0, 0.0), "press": (17.3, 4.1, 9.7),      # so no two ever carry the same stain
         "sheetstack": (31.9, 7.3, 2.2), "sheetstack_b": (44.6, 1.7, 13.1)}
TOP = {"lathe": ["GUARD_GREEN_DARK", "GAS_BOTTLE_GREEN", "GAS_BOTTLE_GREEN", "PAINT_GREEN_FADED", "PAINT_GREEN_FADED"],
       "press": ["OIL_GREEN_DARK", "GUARD_GREEN_DARK", "LOCO_GREEN", "GAS_BOTTLE_GREEN", "PAINT_GREEN_FADED"]}
UNDER = {"lathe": ["FLOOR_DARK", "GUARD_GREEN_DARK", "GUARD_GREEN_DARK"], "press": ["FLOOR_DARK", "GRASS_DARK", "GUARD_GREEN_DARK"]}
BARE = ["COAL", "STEEL_DARK", "GUARD_LENS_OFF", "GUARD_ZIP"]
BROWN = ["GUARD_BOOTS", "SOOT", "WOOD_DARK", "FLOORBOARDS", "RUST"]
# (x, y, z, how far): where hands and tools rubbed the paint through
HANDS = {"lathe": [(0.27, 1.04, 0.88, 0.13), (0.52, 1.05, 0.88, 0.14), (0.76, 0.99, 0.88, 0.09), (0.33, 0.72, 0.99, 0.11), (0.71, 0.72, 0.99, 0.11), (1.45, 0.75, 0.96, 0.13),
                   (1.66, 0.76, 0.96, 0.12), (0.80, 1.22, 0.72, 0.16), (2.37, 1.12, 0.60, 0.13), (0.92, 0.75, 0.90, 0.10)],
         "press": [(0.28, 0.95, 1.05, 0.22), (0.87, 0.95, 1.05, 0.22), (0.575, 0.70, 1.30, 0.20), (0.20, 1.55, 1.36, 0.16), (0.95, 1.55, 1.36, 0.14), (0.145, 1.15, 0.72, 0.10)]}
# (x, z, top, half width, length): black oil that came out of a bearing and ran down
OIL = {"lathe": [(0.90, 0.86, 1.03, 0.045, 0.60), (0.27, 0.88, 1.00, 0.020, 0.34), (0.50, 0.88, 1.00, 0.016, 0.22), (0.76, 0.88, 0.97, 0.030, 0.36), (0.33, 0.99, 0.73, 0.018, 0.30),
                 (0.72, 0.99, 0.73, 0.026, 0.44), (1.45, 0.96, 0.73, 0.022, 0.20), (1.62, 0.96, 0.84, 0.030, 0.30), (0.10, 0.60, 1.00, 0.080, 0.62), (0.62, 0.90, 0.60, 0.060, 0.48),
                 (2.50, 0.60, 1.03, 0.040, 0.30)],
       "press": [(0.16, 1.10, 2.06, 0.110, 1.30), (0.99, 1.10, 2.06, 0.110, 1.35), (0.27, 1.37, 1.95, 0.050, 0.60), (0.87, 1.37, 1.95, 0.055, 0.75), (0.575, 1.37, 1.75, 0.090, 0.45),
                 (0.40, 1.52, 0.90, 0.060, 0.12), (0.52, 1.30, 0.78, 0.070, 0.62), (0.66, 1.30, 0.78, 0.030, 0.36), (0.40, 1.43, 1.98, 0.022, 0.50), (0.75, 1.43, 1.98, 0.022, 0.55)]}


def another(spots, seed, size):
    """The same places on another machine: some never leaked or were never touched, others far more."""
    r = np.random.default_rng(seed)
    k = r.uniform(0.55, 1.45, (len(spots), 2))
    keep = r.random(len(spots)) > 0.22
    return [s[:3] + (s[3] * a,) + ((s[4] * b,) if size else ()) for s, (a, b), on in zip(spots, k, keep) if on]


RUSTED = {"lathe_b": 0.015, "lathe_c": 0.060, "press_b": 0.070, "press_c": 0.0}     # how much more the damp has eaten than on the first two
NUMBER = {"lathe": "14", "lathe_b": "11", "lathe_c": "17", "press": "7", "press_b": "4", "press_c": "9"}
CARRIAGE = {"lathe_b": 1.97, "lathe_c": 1.72}
OPEN = ("lathe_b", "press_c")                                        # a door stands ajar: what it covered is a black hole
for i, (new, old) in enumerate((("lathe_b", "lathe"), ("lathe_c", "lathe"), ("press_b", "press"), ("press_c", "press"))):
    SHIFT[new] = (61.3 + 13.7 * i, 3.3 + 5.9 * i, 27.1 + 8.3 * i)
    HANDS[new], OIL[new] = another(HANDS[old], 21 + i, False), another(OIL[old], 31 + i, True)
    UNDER[new] = UNDER[old]
TOP["lathe_b"] = ["GUARD_GREEN_DARK", "GUARD_GREEN_DARK", "GAS_BOTTLE_GREEN", "GAS_BOTTLE_GREEN", "PAINT_GREEN_FADED"]
TOP["lathe_c"] = ["GRASS_DARK", "GUARD_GREEN_DARK", "GAS_BOTTLE_GREEN", "PAINT_GREEN_FADED", "PAINT_GREEN_FADED"]
TOP["press_b"] = ["GUARD_GREEN_DARK", "GUARD_GREEN_DARK", "GAS_BOTTLE_GREEN", "PAINT_GREEN_FADED", "PAINT_GREEN_FADED"]
TOP["press_c"] = ["OIL_GREEN_DARK", "GUARD_GREEN_DARK", "LOCO_GREEN", "GAS_BOTTLE_GREEN", "GAS_BOTTLE_GREEN"]

# the big press: the same paint on a far larger casting, so its blotches are larger too
SCALE = {"press_big": 1.7}
FOOT = {"press_big": (0.24, 1.35)}                                   # the damp climbs higher on it too: how much, how far up
SHIFT["press_big"], RUSTED["press_big"], NUMBER["press_big"] = (120.7, 9.1, 71.3), 0.040, "400 Т"
TOP["press_big"] = ["OIL_GREEN_DARK", "GUARD_GREEN_DARK", "GUARD_GREEN_DARK", "GAS_BOTTLE_GREEN", "PAINT_GREEN_FADED"]
UNDER["press_big"] = UNDER["press"]
HANDS["press_big"] = [(0.62, 1.00, 2.36, 0.22), (1.20, 1.02, 2.12, 0.30), (2.35, 1.02, 2.12, 0.34), (0.86, 1.45, 2.10, 0.26), (2.74, 1.50, 2.10, 0.28), (0.30, 1.50, 2.10, 0.18),
                      (3.36, 1.40, 1.90, 0.22), (1.50, 2.36, 1.92, 0.20), (1.95, 1.90, 0.10, 0.18)]
OIL["press_big"] = [(0.70, 2.10, 3.42, 0.105, 2.55), (0.42, 2.10, 2.92, 0.045, 1.30), (2.92, 2.10, 3.42, 0.120, 2.10), (3.20, 2.10, 3.42, 0.050, 1.10), (1.02, 2.20, 3.64, 0.080, 0.36),
                    (2.58, 2.20, 3.62, 0.110, 0.34), (1.25, 1.92, 3.14, 0.075, 0.62), (2.35, 1.92, 3.14, 0.060, 0.74), (3.24, 1.25, 3.95, 0.140, 0.60), (3.36, 1.86, 3.42, 0.110, 2.30),
                    (0.24, 1.86, 3.42, 0.090, 1.70), (0.24, 0.62, 3.42, 0.080, 2.20), (0.60, 0.38, 3.42, 0.120, 2.00), (3.00, 0.38, 3.30, 0.130, 2.60), (1.35, 2.06, 0.90, 0.090, 0.66),
                    (2.42, 2.06, 0.92, 0.060, 0.48), (1.90, 0.30, 4.20, 0.100, 0.70), (0.95, 0.30, 4.20, 0.060, 0.55)]

# the bench drill: small castings, so finer blotches; it stands on a bench, so the floor's damp has not reached it
SCALE["drill_bench"] = 0.8
SHIFT["drill_bench"], RUSTED["drill_bench"], NUMBER["drill_bench"] = (171.3, 5.6, 33.9), -0.045, "23"
FOOT["drill_bench"] = (0.20, 0.75)
TOP["drill_bench"] = ["GUARD_GREEN_DARK", "GAS_BOTTLE_GREEN", "PAINT_GREEN_FADED", "PAINT_GREEN_FADED"]
UNDER["drill_bench"] = UNDER["lathe"]
HANDS["drill_bench"] = [(0.87, 1.52, 0.40, 0.07), (0.68, 1.55, 0.345, 0.06), (0.90, 1.76, 0.45, 0.06), (0.78, 1.44, 0.53, 0.04), (0.78, 1.07, 0.58, 0.09), (1.78, 0.75, 0.66, 0.12),
                        (1.78, 0.35, 0.66, 0.11), (1.70, 0.55, 0.76, 0.13), (0.08, 0.60, 0.74, 0.12), (1.52, 1.00, 0.36, 0.05)]
OIL["drill_bench"] = [(0.80, 0.545, 1.468, 0.011, 0.07), (0.87, 0.375, 1.50, 0.016, 0.11), (0.69, 0.25, 1.62, 0.016, 0.20), (0.80, 0.66, 0.945, 0.050, 0.06), (0.88, 0.655, 0.945, 0.020, 0.06),
                      (0.70, 0.75, 0.83, 0.060, 0.10), (1.95, 0.65, 0.84, 0.022, 0.45), (1.56, 0.65, 0.84, 0.014, 0.30), (0.08, 0.72, 0.84, 0.030, 0.40)]


def machine(c, tag, name, outline=None, off=0.0, **_):
    if off:
        c.P = c.P - np.array([off, 0.0, 0.0])                       # a part slid along the bed keeps its own plates, bolts and oil
    c.eaten = RUSTED.get(name, 0.0)
    Q = c.P / SCALE.get(name, 1.0) + np.array(SHIFT[name])
    c.nn = lambda cell, seed, o=2: n3(Q, cell, seed, o)
    edge = c.edge
    if outline is not None:
        pts = [tuple(p) for p in outline]
        edge = seg(c.u, c.v, pts + pts[:1])
    elif c.face == "sheet":
        edge = np.minimum(np.minimum(c.u, c.w - c.u), np.minimum(c.v, c.h - c.v))
    c.e, c.name, c.tag = edge, name, tag
    c.big, c.mid, c.spot = c.nn(0.42, 11), c.nn(0.11, 12, 3), c.nn(0.038, 13)
    if tag in SPECIAL:
        rgb = SPECIAL[tag](c)
    else:
        rgb = painted(c)
        if tag in DETAIL:
            rgb = DETAIL[tag](c, rgb)
        rgb = oil(c, hands(c, rgb))
    return settle(c, rgb)


# ---------------------------------------------------------------- layers

def bare(c, k=0.0):
    t = 0.42 + 0.5 * (c.big - 0.5) + 0.5 * (c.mid - 0.5) + 0.3 * (c.fine - 0.5) + k
    return ramp(t, BARE)


def brown(c, k=0.0):
    return ramp(0.48 + 0.75 * (c.mid - 0.5) + 0.35 * (c.spot - 0.5) + 0.25 * (c.fine - 0.5) + k, BROWN)


def lay(under, over, on):
    """Hard edged paint over what is below, with a dark broken lip along its lower edge."""
    rgb = under * (1 - on[..., None]) + over * on[..., None]
    lip = np.clip(on - np.roll(on, 1, 0), 0, 1)
    return mix(rgb, "GUARD_BOOTS", lip * 0.55)


def near(c, spots):
    m = np.zeros(c.u.shape)
    for x, y, z, r in spots:
        d = np.linalg.norm(c.P - np.array([x, y, z]), axis=-1)
        m = np.maximum(m, ss(r, r * 0.25, d))
    return m


def painted(c, keep=0.0):
    y = c.P[..., 1]
    wall = np.abs(c.N[..., 1]).mean() < 0.6
    lost = 0.50 * c.nn(0.27, 14, 3) + 0.26 * c.nn(0.075, 15, 2) + 0.16 * c.spot
    lost = 0.86 * lost + 0.20 * ss(0.024, 0.0, c.e) + 0.10 * ss(0.11, 0.0, c.e) + 0.22 * near(c, HANDS[c.name]) + 0.16 * ss(0.30, 0.04, y) - keep + c.eaten
    if c.name in FOOT:
        lost = lost + FOOT[c.name][0] * ss(FOOT[c.name][1], 0.05, y + 0.5 * (c.nn((0.10, 0.6, 0.10), 108) - 0.5))
    steel = bare(c)
    rusty = ((c.mid * 0.6 + c.nn(0.05, 17) * 0.4 + 0.30 * ss(0.55, 0.05, y)) > 0.56 - 1.6 * c.eaten).astype(float)
    steel = steel * (1 - 0.9 * rusty[..., None]) + brown(c) * 0.9 * rusty[..., None]
    old = ramp(0.5 + 0.6 * (c.mid - 0.5) + 0.3 * (c.fine - 0.5), UNDER[c.name])
    t = 0.56 + 0.62 * (c.big - 0.5) + 0.42 * (c.mid - 0.5) + 0.16 * (c.spot - 0.5) + 0.16 * (c.fine - 0.5)
    if wall:                                                       # washed paler in runs, sooty in others
        t = t + 0.34 * (c.nn((0.05, 0.9, 0.05), 18) - 0.5)
    top = ramp(t, TOP[c.name])
    first, second = (lost < 0.60).astype(float), (lost < 0.525).astype(float)
    rgb = lay(steel, old, first)
    rgb = lay(rgb, top, second)
    if wall:
        k = c.dens * kit.SS
        r = runs((lost > 0.63) * rusty, 0.07 * k, 0.85 + 0.15 * c.nn((0.012, 5.0, 0.012), 19))
        rgb = mix(rgb, "RUST", r * (c.fine > 0.2) * 0.55)
    return rgb


def hands(c, rgb):
    m = near(c, HANDS[c.name])
    grease = m * ss(0.30, 0.62, c.nn(0.05, 21, 3) + 0.25 * m)
    rgb = mix(rgb, ramp(c.fine, ["COAL", "TAR", "GUARD_BOOTS"]), grease * 0.62)
    return mix(rgb, "LEAD_GREY", (m > 0.35) * (c.nn((0.05, 0.006, 0.05), 22) > 0.80) * (c.fine > 0.3) * 0.55)


def oil(c, rgb):
    if np.abs(c.N[..., 1]).mean() > 0.6:
        spill = ss(0.62, 0.72, c.nn(0.16, 23, 3)) * (c.N[..., 1].mean() > 0)
        return mix(rgb, "COAL", spill * 0.75)
    x, y, z = c.P[..., 0], c.P[..., 1], c.P[..., 2]
    wob = c.nn((0.06, 0.25, 0.06), 24, 2) - 0.5
    for i, (ox, oz, top, w, ln) in enumerate(OIL[c.name]):
        side = np.hypot(x - ox, z - oz) if np.abs(c.N[..., 0]).mean() < 0.6 else np.where(np.abs(x - ox) < 0.16, np.abs(z - oz), 9.0)
        down = top - y
        narrow = w * (1.0 - 0.55 * np.clip(down / ln, 0, 1)) * (0.75 + 1.1 * (c.nn((0.018, 0.5, 0.018), 25 + i) - 0.2))
        m = (side + 0.05 * wob < narrow) * (down > -w * 0.8) * ss(ln, ln * 0.55, down + 0.25 * ln * (c.nn((0.012, 0.8, 0.012), 45 + i) - 0.5))
        halo = ss(narrow * 2.1 + 0.01, narrow, side + 0.05 * wob) * (down > -w) * ss(ln * 1.1, ln * 0.3, down)
        rgb = mix(rgb, "MUD", halo * 0.42)
        rgb = mix(rgb, ramp(0.35 + 0.9 * (c.spot - 0.5) + 0.3 * (c.fine - 0.5), ["NEAR_BLACK", "COAL", "GUARD_HAT_TOP"]), m * 0.88)
    return rgb


def settle(c, rgb):
    """What came down on it since: dust on everything that looks up, damp and mud from the floor, sides a touch darker below."""
    up, y = c.N[..., 1], c.P[..., 1]
    if c.tag not in ("tray", "swarf", "curl", "benchtop", "dr_table", "dr_foot", "dr_plate"):
        lie = ss(0.45, 0.9, up) * (0.30 + 0.70 * (c.fine < 0.10 + 0.85 * c.nn(0.13, 31, 3)))
        rgb = mix(rgb, ramp(0.5 + 0.8 * (c.mid - 0.5) + 0.3 * (c.fine - 0.5), ["CINDER", "DIRT", "MORTAR_GREY"]), lie * 0.62)
    if c.tag in ("curl", "swarf"):
        return rgb
    rgb = rgb * (0.72 + 0.28 * np.clip(0.6 + 0.8 * up, 0, 1))[..., None]
    low = ss(0.34, 0.03, y + 0.16 * (c.nn(0.13, 32, 3) - 0.5))
    if c.tag not in ("blank", "strip", "crate", "bearer", "sheets"):
        rust = ((0.85 * low + 0.7 * (c.mid - 0.5) + 0.3 * (c.spot - 0.5)) > 0.50 - 2.0 * c.eaten).astype(float)
        rgb = rgb * (1 - 0.72 * rust[..., None]) + brown(c, -0.06) * 0.72 * rust[..., None]
    return mix(rgb, ramp(c.mid, ["MUD", "CINDER"]), ss(0.13, 0.02, y + 0.10 * (c.mid - 0.5)) * 0.55)


# ---------------------------------------------------------------- drawing helpers (a, b = two coordinates of the face, metres)

def line_box(rgb, c, a, b, r, w=0.006, gap="COAL", light="TILE_GREEN_GREY"):
    """The seam of a door or a cover: a dark gap, a pale worn lip inside it."""
    a0, b0, a1, b1 = r
    d = np.maximum(np.maximum(a0 - a, a - a1), np.maximum(b0 - b, b - b1))
    rgb = mix(rgb, light, (np.abs(d + w * 1.3) < w * 0.6) * (c.fine > 0.4) * 0.5)
    rgb = mix(rgb, "FLOORBOARDS", (np.abs(d - 0.004) < w * 1.6) * (c.spot > 0.55) * 0.6)
    return mix(rgb, gap, (np.abs(d) < w) * 0.92)


def bolts(rgb, c, a, b, at, r=0.012, weep=0.4):
    g = np.random.default_rng(len(at) * 7 + int(abs(at[0][0]) * 1000))
    for ba, bb in at:
        da, db = a - ba, b - bb
        if np.abs(da).min() > 0.03 or np.abs(db).min() > 0.03:
            continue
        if g.random() < weep:
            ln = g.uniform(0.05, 0.18)
            rgb = mix(rgb, "RUST", (np.abs(da) < 0.005) * (db < 0) * ss(-ln, -0.3 * ln, db) * 0.8)
        d = np.hypot(da, db)
        rgb = mix(rgb, "COAL", (np.hypot(da, db + r * 0.25) < r * 1.4) * 0.8)
        rgb = mix(rgb, "GUARD_LENS_OFF" if g.random() < 0.7 else "RUST", (d < r) * 0.95)
        rgb = mix(rgb, "GUARD_ZIP", (np.hypot(da + r * 0.3, db - r * 0.35) < r * 0.45) * 0.8)
    return rgb


def plate(rgb, c, a, b, r, rows, seed, dark=False):
    """A screwed-on data plate: dull metal, rows of worn engraving nobody can read any more, rust creeping in from the rim."""
    a0, b0, a1, b1 = r
    d = np.minimum(np.minimum(a - a0, a1 - a), np.minimum(b - b0, b1 - b))
    on = (d > 0).astype(float)
    base = ramp(0.5 + 0.7 * (c.mid - 0.5) + 0.3 * (c.fine - 0.5), ["GUARD_LENS_OFF", "LEAD_GREY", "GUARD_ZIP", "GUARD_TORCH"] if not dark else ["COAL", "STEEL_DARK", "GUARD_LENS_OFF"])
    q = (b1 - b) / (b1 - b0) * rows
    k = np.floor(q)
    cell = np.floor((a - a0) / 0.0075)
    ink = (kit._hash(cell, k, np.zeros_like(k), seed) > 0.36) * (np.abs(q - k - 0.5) < 0.26) * (d > 0.010) * ((a - a0) / (a1 - a0) < 0.55 + 0.4 * kit._hash(k, k, k, seed + 3))
    base = mix(base, "COAL" if not dark else "SILICATE_DARK", ink * (c.fine > 0.2) * 0.85)
    base = mix(base, "COAL", (d < 0.0035) * 0.6)
    eaten = (ss(0.02, 0.0, d) * 0.4 + 0.8 * c.nn(0.035, 27, 3) > 0.72).astype(float)
    base = base * (1 - 0.8 * eaten[..., None]) + brown(c) * 0.8 * eaten[..., None]
    rgb = mix(rgb, "COAL", ((d > -0.005) & (d <= 0)) * 0.8)
    rgb = rgb * (1 - on[..., None]) + base * on[..., None]
    return bolts(rgb, c, a, b, [(a0 + 0.008, b0 + 0.008), (a1 - 0.008, b1 - 0.008), (a0 + 0.008, b1 - 0.008)], 0.004, 0.3)


def louvres(rgb, c, a, b, r, n, up=True):
    a0, b0, a1, b1 = r
    q = (b - b0) / (b1 - b0) * n
    f = q - np.floor(q)
    on = (a > a0) & (a < a1) & (b > b0) & (b < b1)
    rgb = mix(rgb, "COAL", on * (f < 0.36) * 0.9)
    rgb = mix(rgb, "TILE_GREEN_GREY", on * (f > 0.40) * (f < 0.56) * (c.fine > 0.35) * 0.55)
    return mix(rgb, "MUD", on * (f > 0.75) * 0.4)


def stencil(rgb, c, a, b, s, at, size, width, seed, left=0.55, col="WHITEWASH_DARK"):
    """Painted lettering, mostly gone."""
    u, v = float((c.u - a).mean()) + at[0], float((c.v + b).mean()) - at[1]
    m = c.text(s, u, v, size, width, seed, 0.03)
    return mix(rgb, col, m * (0.6 * c.nn(0.07, 28, 3) + 0.4 * c.nn(0.02, 29) < left) * 0.8)


xy = lambda c: (c.P[..., 0], c.P[..., 1])
zy = lambda c: (c.P[..., 2], c.P[..., 1])


# ---------------------------------------------------------------- what is on the painted faces

def d_cabinet(c, rgb):
    if c.N[..., 2].mean() < 0:
        return rgb
    x, y = xy(c)
    rgb = line_box(rgb, c, x, y, (0.21, 0.165, 0.79, 0.555))
    if c.name in OPEN:
        return bolts(hole(rgb, c, x, y, (0.21, 0.165, 0.79, 0.555), 0.34), c, x, y, [(0.19, 0.50), (0.19, 0.22), (0.08, 0.05), (0.93, 0.05), (0.84, 0.50), (0.84, 0.20)], 0.013, 0.6)
    rgb = louvres(rgb, c, x, y, (0.30, 0.21, 0.60, 0.33), 6)
    rgb = mix(rgb, "COAL", (np.hypot(x - 0.735, y - 0.38) < 0.022) * 0.9)
    rgb = mix(rgb, "GUARD_ZIP", (np.abs(x - 0.735) < 0.007) * (np.abs(y - 0.38) < 0.030) * 0.9)
    rgb = stencil(rgb, c, x, y, NUMBER[c.name], (0.33, 0.505), 0.052, 0.013, 5, 0.56)
    return bolts(rgb, c, x, y, [(0.19, 0.50), (0.19, 0.22), (0.08, 0.05), (0.93, 0.05), (0.84, 0.50), (0.84, 0.20)], 0.013, 0.6)


def hole(rgb, c, a, b, r, shelf):
    """The inside of a cabinet by torchlight: black, a shelf edge, rags and cans on it hardly seen."""
    a0, b0, a1, b1 = r
    on = ((a > a0) & (a < a1) & (b > b0) & (b < b1)).astype(float)
    deep = ramp(0.25 + 0.5 * (c.mid - 0.5) + 0.2 * (c.fine - 0.5) + 0.25 * ss(b0 + 0.10, b0, b), ["NEAR_BLACK", "NEAR_BLACK", "COAL", "GUARD_BOOTS"])
    k = np.floor((a - a0) / 0.062)
    tall = 0.02 + 0.075 * kit._hash(k, k * 0, k * 0, 95)
    deep = mix(deep, ramp(0.6 * kit._hash(k, k, k, 96) + 0.4 * c.mid, ["COAL", "GUARD_BOOTS", "SOOT", "FLOORBOARDS"]), (b > shelf) * (b < shelf + tall) * (kit._hash(k, k * 0, k, 97) > 0.3) * 0.75)
    deep = mix(deep, "GUARD_LENS_OFF", (np.abs(b - shelf + 0.006) < 0.006) * 0.8)
    return rgb * (1 - on[..., None]) + deep * on[..., None]


def d_door(c, rgb):
    """A sheet door that stands ajar: outside louvres and a lock, inside bare old paint."""
    if min(c.w, c.h) < 0.05:
        return rgb
    if c.N[..., 2].mean() < 0:
        return mix(rgb, "COAL", 0.45 + 0.25 * (c.mid > 0.5))
    rgb = louvres(rgb, c, c.u, c.h - c.v, (c.w * 0.18, c.h * 0.12, c.w * 0.70, c.h * 0.42), 6)
    rgb = mix(rgb, "COAL", (np.hypot(c.u - c.w * 0.91, c.v - c.h * 0.45) < 0.020) * 0.9)
    return mix(rgb, "COAL", (np.abs(c.e - 0.022) < 0.004) * 0.6)


def d_leg(c, rgb):
    x, y = xy(c)
    rib = np.minimum(np.abs(x - 2.44), np.abs(x - 2.72))            # cast ribs round a sunk middle
    inside = (x > 2.44) & (x < 2.72) & (y > 0.16) & (y < 0.44)
    rgb = rgb * (1 - 0.34 * inside[..., None])
    rgb = mix(rgb, "COAL", ((rib < 0.007) & (y > 0.15) & (y < 0.45)) * 0.7)
    rgb = mix(rgb, "COAL", (np.abs(y - 0.445) < 0.009) * (x > 2.44) * (x < 2.72) * 0.75)
    return bolts(rgb, c, x, y, [(2.29, 0.05), (2.87, 0.05), (2.58, 0.05)], 0.014, 0.7)


def d_headstock(c, rgb):
    x, y = xy(c)
    rgb = plate(rgb, c, x, y, (0.565, 0.905, 0.70, 1.085), 9, 3)     # speeds
    rgb = plate(rgb, c, x, y, (0.165, 0.905, 0.235, 0.955), 3, 8, True)
    for bx, by, on in ((0.835, 1.075, "GUARD_LENS_OFF"), (0.835, 1.035, "OXIDE_RED")):                 # start and stop, dead
        d = np.hypot(x - bx, y - by)
        rgb = mix(rgb, "COAL", (d < 0.019) * 0.95)
        rgb = mix(rgb, on, (d < 0.012) * (c.fine > 0.15) * 0.95)
    for lx, ly in ((0.27, 1.02), (0.50, 1.02), (0.76, 0.99)):        # the scale round each lever
        d, a = np.hypot(x - lx, y - ly), np.degrees(np.arctan2(y - ly, x - lx)) % 360
        rgb = mix(rgb, "SILICATE", (np.abs(d - 0.052) < 0.006) * (a % 36 < 8) * (c.nn(0.03, 26) < 0.58) * 0.75)
        rgb = mix(rgb, "COAL", (d < 0.040) * 0.6)
    rgb = mix(rgb, "COAL", (np.abs(y - 0.893) < 0.004) * 0.8)
    rgb = bolts(rgb, c, x, y, [(0.155, 1.075), (0.155, 0.92), (0.40, 0.92), (0.88, 0.92), (0.40, 1.08)], 0.010, 0.4)
    # the glass that showed the oil level
    d = np.hypot(x - 0.40, y - 0.99)
    rgb = mix(rgb, "GUARD_ZIP", (d < 0.024) * 0.8)
    return mix(rgb, "MUD", (d < 0.017) * 0.95)


def d_feed(c, rgb):
    x, y = xy(c)
    rgb = plate(rgb, c, x, y, (0.435, 0.70, 0.615, 0.83), 7, 13)
    slot = (x > 0.435) & (x < 0.625) & (np.abs(y - 0.68 + 0.02 * (x - 0.5)) < 0.007)
    rgb = mix(rgb, "NEAR_BLACK", slot * 0.95)
    return bolts(rgb, c, x, y, [(0.19, 0.685), (0.19, 0.825), (0.87, 0.685), (0.87, 0.825)], 0.010, 0.5)


def d_cover(c, rgb):
    if c.N[..., 0].mean() > 0:
        return mix(rgb, "COAL", np.full(c.u.shape, 0.6))
    z, y = zy(c)
    inner = c.e - 0.045
    rgb = mix(rgb, "COAL", (np.abs(inner) < 0.004) * 0.65)
    rgb = mix(rgb, "TILE_GREEN_GREY", (np.abs(inner - 0.007) < 0.004) * (c.fine > 0.4) * 0.5)
    rgb = plate(rgb, c, z, y, (0.52, 0.84, 0.68, 0.93), 4, 21)
    rgb = stencil(rgb, c, z, y, "МАСЛО", (0.44, 0.66), 0.055, 0.014, 9, 0.52)
    return bolts(rgb, c, z, y, [(0.35, 0.95), (0.35, 0.45), (0.86, 0.72)], 0.013, 0.7)


def d_apron(c, rgb):
    x, y = xy(c)
    rgb = plate(rgb, c, x, y, (1.655, 0.80, 1.735, 0.835), 2, 33)
    rgb = mix(rgb, "COAL", (np.hypot(x - 1.445, y - 0.745) < 0.045) * 0.7)
    return bolts(rgb, c, x, y, [(1.38, 0.82), (1.74, 0.63), (1.38, 0.63), (1.55, 0.82)], 0.009, 0.4)


def d_side(c, rgb):
    """The big cheek of the press: a casting seam, a rib round the mouth, numbers."""
    z, y = zy(c)
    rib = c.e - 0.060
    rgb = mix(rgb, "COAL", (np.abs(rib) < 0.0055) * 0.65)
    rgb = mix(rgb, "OIL_GREEN_LIGHT", (np.abs(rib - 0.010) < 0.005) * (c.fine > 0.45) * 0.55)
    if c.N[..., 0].mean() < 0:
        rgb = plate(rgb, c, z, y, (0.60, 1.78, 0.79, 1.90), 6, 41)
        rgb = stencil(rgb, c, z, y, "63 Т", (0.50, 0.62), 0.105, 0.026, 4, 0.55)
        rgb = stencil(rgb, c, z, y, "МАСЛО", (0.79, 2.43), 0.052, 0.014, 6, 0.50)
    else:                                                          # under the belts: thrown oil and soot, a scrape at trolley height
        rgb = stencil(rgb, c, z, y, NUMBER[c.name], (0.60, 1.36), 0.15, 0.030, 12, 0.55)
        fling = ss(0.95, 0.10, np.abs(z - 0.58 - 0.12 * (y - 1.2)) * 2.2 + 0.35 * np.abs(y - 1.75))
        rgb = mix(rgb, "COAL", (0.55 * fling + 0.9 * (c.nn((0.05, 0.30, 0.05), 35, 3) - 0.5) + 0.2 * (c.fine - 0.5) > 0.36) * 0.70)
        rub = (np.abs(y - 0.52 - 0.05 * (z - 0.8)) < 0.045) * (c.nn((0.05, 0.007, 0.16), 36, 2) > 0.55)
        rgb = mix(rgb, ramp(c.fine, ["STEEL_DARK", "RUST", "LEAD_GREY"]), rub * 0.8)
    return bolts(rgb, c, z, y, [(0.52, 0.18), (0.88, 0.18), (1.24, 0.18), (0.50, 2.22), (0.50, 1.45), (0.50, 0.95), (1.27, 1.56), (1.27, 2.27)], 0.017, 0.6)


def d_belly(c, rgb):
    if c.N[..., 2].mean() < 0:
        return rgb
    x, y = xy(c)
    rgb = line_box(rgb, c, x, y, (0.40, 0.20, 0.745, 0.56))
    if c.name in OPEN:
        return bolts(hole(rgb, c, x, y, (0.40, 0.20, 0.745, 0.56), 0.33), c, x, y, [(0.575, 0.71), (0.38, 0.60), (0.77, 0.60)], 0.010, 0.6)
    rgb = stencil(rgb, c, x, y, "НЕ", (0.475, 0.485), 0.062, 0.015, 2, 0.57)
    rgb = stencil(rgb, c, x, y, "ЛЕЗТЬ", (0.425, 0.355), 0.043, 0.012, 3, 0.57)
    return bolts(rgb, c, x, y, [(0.42, 0.22), (0.725, 0.22), (0.42, 0.54), (0.725, 0.54), (0.575, 0.71)], 0.010, 0.6)


def d_brow(c, rgb):
    if c.N[..., 2].mean() < 0.5:
        return rgb
    x, y = xy(c)
    rgb = plate(rgb, c, x, y, (0.455, 2.40, 0.68, 2.505), 4, 51)
    return bolts(rgb, c, x, y, [(0.375, 2.54), (0.775, 2.54), (0.375, 2.345), (0.775, 2.345)], 0.012, 0.6)


def d_foot(c, rgb):
    if abs(c.N[..., 1].mean()) > 0.5:
        x, z = c.P[..., 0], c.P[..., 2]
        return bolts(rgb, c, x, z, [(0.145, 0.36), (1.0, 0.36), (0.145, 1.42), (1.0, 1.42)], 0.024, 0.0)
    return rgb


def d_switch(c, rgb):
    if c.N[..., 0].mean() > -0.5:
        return rgb
    z, y = zy(c)
    rgb = line_box(rgb, c, z, y, (0.515, 1.045, 0.725, 1.355), 0.004)
    for by, on in ((1.26, "COAL"), (1.18, "OXIDE_RED")):
        d = np.hypot(z - 0.62, y - by)
        rgb = mix(rgb, "GUARD_ZIP", (d < 0.028) * 0.8)
        rgb = mix(rgb, on, (d < 0.021) * 0.95)
    return plate(rgb, c, z, y, (0.565, 1.085, 0.675, 1.125), 2, 61)


def d_hood(c, rgb):
    """The wheel's guard: rivets along both edges, a warning somebody brushed on, dents gone dark."""
    v = np.abs(c.v - 0.028) if c.tag == "hood_side" else np.minimum(np.abs(c.v - 0.028), np.abs(c.h - 0.028 - c.v))
    step = np.abs((c.u / 0.115) % 1.0 - 0.5) * 0.115
    d = np.hypot(step, v)
    rgb = mix(rgb, "COAL", (d < 0.0135) * 0.8)
    rgb = mix(rgb, "GUARD_ZIP", (d < 0.0075) * 0.85)
    seam = np.abs((c.u + 0.21) % 0.72 - 0.36)                        # the hood is three pieces of sheet
    rgb = mix(rgb, "COAL", (seam < 0.005) * 0.85)
    rgb = mix(rgb, "FLOORBOARDS", (seam < 0.022) * (c.spot > 0.50) * 0.7)
    return rgb


def d_guard(c, rgb):
    """The splash guard: coolant dried in pale runs, chips thrown at it for years, oil spray behind the chuck."""
    x, y = xy(c)
    spray = ss(0.62, 0.10, np.hypot((x - 1.12) * 0.9, y - 1.02)) + 0.5 * ss(0.5, 0.1, np.hypot(x - 1.62, y - 1.0))
    rgb = mix(rgb, "COAL", (spray * 0.75 + 0.75 * (c.nn(0.05, 33, 3) - 0.5) + 0.25 * (c.fine - 0.5) > 0.42) * 0.72)
    dry = ss(0.60, 0.74, c.nn((0.045, 0.7, 0.045), 34)) * ss(1.35, 0.95, y)
    rgb = mix(rgb, "WHITEWASH_DARK", dry * (c.fine > 0.3) * 0.32)
    for sx in (1.62, 2.27):
        rgb = mix(rgb, "COAL", (np.abs(x - sx) < 0.004) * 0.8)
    pts = [(sx + s, sy) for sx in (1.62, 2.27) for s in (-0.03, 0.03) for sy in (0.68, 0.92, 1.16, 1.38)]
    return bolts(rgb, c, x, y, pts, 0.008, 0.5)


def d_bed(c, rgb):
    """The bed's front and back: windows between its ribs, a rack under the way."""
    if abs(c.N[..., 2].mean()) < 0.7 or c.h < 0.05:
        return rgb
    x, y = xy(c)
    k = (x - 0.98) % 0.32
    win = (k > 0.05) & (k < 0.27) & (np.abs(y - 0.72) < 0.028)
    return mix(rgb, "COAL", win * 0.72)


def d_crown(c, rgb):
    """The big press's crown from the front: what it can press, a data plate, the seams of its cast ribs."""
    x, y = xy(c)
    for q in (0.62, 1.42, 2.18, 2.96):
        rgb = mix(rgb, "COAL", (np.abs(x - q) < 0.006) * 0.75)
        rgb = mix(rgb, "OIL_GREEN_LIGHT", (np.abs(x - q - 0.012) < 0.006) * (c.fine > 0.45) * 0.45)
    rgb = mix(rgb, "COAL", (np.abs(y - 3.53) < 0.007) * 0.8)
    rgb = stencil(rgb, c, x, y, NUMBER[c.name], (1.475, 4.10), 0.118, 0.032, 4, 0.55)
    rgb = plate(rgb, c, x, y, (1.60, 3.60, 2.00, 3.80), 6, 71)
    return bolts(rgb, c, x, y, [(q + d, h) for q in (0.62, 1.42, 2.18, 2.96) for d in (-0.05, 0.06) for h in (3.60, 3.86, 4.14)], 0.017, 0.6)


def d_crown_back(c, rgb):
    """Its back, towards the balcony: a lid held by bolts, one gone, soot where the motor breathed."""
    x, y = xy(c)
    rgb = line_box(rgb, c, x, y, (0.55, 3.56, 1.10, 4.10), 0.008)
    rgb = line_box(rgb, c, x, y, (1.50, 3.56, 2.35, 4.10), 0.008)
    rgb = louvres(rgb, c, x, y, (1.62, 3.66, 2.23, 3.94), 7)
    rgb = mix(rgb, "COAL", ss(0.62, 0.15, np.hypot(x - 2.84, y - 3.50) + 0.5 * (c.nn(0.12, 98, 3) - 0.5)) * 0.65)
    return bolts(rgb, c, x, y, [(q, h) for q in (0.50, 1.15, 1.45, 2.40, 3.12) for h in (3.60, 3.83, 4.06)], 0.017, 0.7)


def d_crown_end(c, rgb):
    z, y = zy(c)
    rgb = mix(rgb, "COAL", (np.abs(c.e - 0.075) < 0.006) * 0.65)
    return bolts(rgb, c, z, y, [(q, h) for q in (0.50, 0.95, 1.55, 2.00) for h in (3.52, 4.16)], 0.017, 0.7)


def d_deck(c, rgb):
    """The top, seen from the balcony: chequered plate under dust, black oil round the gear, a path trodden from the ladder."""
    x, z = c.P[..., 0], c.P[..., 2]
    chk = ((x + z) / 0.060 % 1.0 < 0.30) & ((x - z) / 0.120 % 1.0 < 0.55)
    rgb = mix(rgb, "GUARD_ZIP", chk * (c.mid > 0.42) * 0.45)
    rgb = mix(rgb, "COAL", (ss(0.95, 0.30, np.hypot((x - 1.10) * 0.8, z - 1.35)) + 0.9 * (c.nn(0.16, 99, 3) - 0.5) > 0.50) * 0.80)
    for q in (0.88, 2.78):
        rgb = mix(rgb, "COAL", (np.abs(x - q) < 0.007) * 0.85)
    return mix(rgb, "RUST", ss(0.58, 0.70, c.nn(0.20, 100, 3)) * (c.fine > 0.25) * 0.55)


def d_post_big(c, rgb):
    """A column: hand-hole lids, a weld seam all the way up, scrapes at the height of a trolley."""
    if abs(c.N[..., 0].mean()) > 0.5:
        a, b = zy(c)
        mid = 0.62 if a.mean() < 1.2 else 1.86
    else:
        a, b = xy(c)
        mid = 0.55 if a.mean() < 1.8 else 3.05
    front = c.N[..., 2].mean() > 0.5 and c.P[..., 2].mean() > 1.5
    rgb = mix(rgb, "COAL", (np.abs(b - 1.24 - 0.004 * np.sin(a * 40)) < 0.007) * 0.7)
    rgb = mix(rgb, "COAL", (np.abs(b - 2.60) < 0.006) * 0.6)
    if front:
        rgb = line_box(rgb, c, a, b, (mid - 0.17, 0.42, mid + 0.17, 0.98), 0.007)
        rgb = bolts(rgb, c, a, b, [(mid + s * 0.215, h) for s in (-1, 1) for h in (0.46, 0.94)] + [(mid + 0.02, 0.92)], 0.013, 0.6)
    rgb = bolts(rgb, c, a, b, [(mid + s * 0.20, h) for s in (-1, 1) for h in (1.36, 2.50, 2.72, 3.34)], 0.019, 0.65)
    rub = (np.abs(b - 0.70 - 0.06 * (a - mid)) < 0.06) * (c.nn((0.16, 0.007, 0.16), 101, 2) > 0.56)
    return mix(rgb, ramp(c.fine, ["STEEL_DARK", "RUST", "LEAD_GREY"]), rub * 0.8)


def d_bed_big(c, rgb):
    """Under the table: two doors to the cushion cylinders, one louvred."""
    if abs(c.N[..., 2].mean()) < 0.5:
        return rgb
    x, y = xy(c)
    rgb = line_box(rgb, c, x, y, (0.96, 0.22, 1.74, 0.82), 0.008)
    rgb = line_box(rgb, c, x, y, (1.86, 0.22, 2.64, 0.82), 0.008)
    rgb = louvres(rgb, c, x, y, (2.00, 0.30, 2.50, 0.52), 7)
    for q in (1.67, 1.93):
        rgb = mix(rgb, "COAL", (np.hypot(x - q, y - 0.55) < 0.024) * 0.9)
        rgb = mix(rgb, "GUARD_ZIP", (np.abs(x - q) < 0.007) * (np.abs(y - 0.55) < 0.034) * 0.9)
    return bolts(rgb, c, x, y, [(q, h) for q in (0.90, 1.80, 2.70) for h in (0.24, 0.52, 0.80)], 0.013, 0.6)


def d_ram_big(c, rgb):
    """The slide: a cast rib frame, a plate, the pointer and scale of its height."""
    if abs(c.N[..., 2].mean()) < 0.5:
        return mix(rgb, "COAL", ss(0.35, 0.60, c.nn(0.14, 102, 3)) * 0.75)
    x, y = xy(c)
    for a0, a1 in ((1.05, 1.52), (1.60, 2.00), (2.08, 2.55)):
        r = (a0, 2.46, a1, 3.00)
        inn = ((x > r[0]) & (x < r[2]) & (y > r[1]) & (y < r[3])).astype(float)
        rgb = rgb * (1 - 0.26 * inn[..., None])
        rgb = line_box(rgb, c, x, y, r, 0.008)
    rgb = plate(rgb, c, x, y, (1.67, 2.66, 1.93, 2.84), 5, 77)
    tick = (np.abs(x - 2.61) < 0.020 + 0.012 * (np.floor(y / 0.04) % 5 == 0)) & (y / 0.04 % 1.0 < 0.24)
    rgb = mix(rgb, "SILICATE", tick * (c.nn(0.05, 103) < 0.60) * 0.75)
    return bolts(rgb, c, x, y, [(q, h) for q in (1.00, 1.56, 2.04, 2.52) for h in (2.39, 3.07)], 0.016, 0.6)


def d_cab_big(c, rgb):
    """The switch cabinet on its back: a door, a dead meter, one lamp glass."""
    if c.N[..., 2].mean() > -0.5:
        return rgb
    x, y = xy(c)
    rgb = line_box(rgb, c, x, y, (1.10, 1.28, 1.94, 2.62), 0.007)
    rgb = louvres(rgb, c, x, y, (1.24, 1.36, 1.80, 1.62), 8)
    rgb = plate(rgb, c, x, y, (1.38, 2.34, 1.66, 2.46), 3, 79)
    d = np.hypot(x - 1.30, y - 2.18)
    rgb = mix(rgb, "COAL", (d < 0.060) * 0.9)
    rgb = mix(rgb, "MORTAR_GREY", (d < 0.046) * (c.fine > 0.2) * 0.7)
    rgb = mix(rgb, "NEAR_BLACK", (np.abs((x - 1.30) - 0.5 * (y - 2.15)) < 0.005) * (d < 0.046) * (y > 2.15) * 0.9)
    rgb = mix(rgb, "COAL", (np.hypot(x - 1.70, y - 2.18) < 0.030) * 0.9)
    return bolts(rgb, c, x, y, [(1.08, 1.30), (1.08, 2.60), (1.96, 1.30), (1.96, 2.60)], 0.012, 0.7)


def d_desk(c, rgb):
    if c.N[..., 1].mean() < 0.5:
        return rgb
    rgb = plate(rgb, c, c.u, c.h - c.v, (0.185, 0.045, 0.275, 0.105), 3, 83)
    return mix(rgb, "COAL", (np.abs(c.e - 0.014) < 0.003) * 0.7)


DETAIL = dict(crown=d_crown, crown_back=d_crown_back, crown_end=d_crown_end, deck=d_deck, post_big=d_post_big, bed_big=d_bed_big, ram_big=d_ram_big, cab_big=d_cab_big, desk=d_desk, door=d_door, cabinet=d_cabinet, leg=d_leg, hs_front=d_headstock, feed_front=d_feed, cover=d_cover, apron=d_apron, side=d_side, belly=d_belly, brow=d_brow, foot=d_foot,
              switch=d_switch, hood=d_hood, hood_side=d_hood, guard=d_guard, bed=d_bed)


# ---------------------------------------------------------------- bare metal and the rest

def ground(c, k=0.0, rust=0.5):
    """Ground and scraped steel gone dull: a film of brown over grey, oil in the middle of it."""
    grain = c.nn((0.30, 0.008, 0.008), 51) if c.w > c.h else c.nn((0.008, 0.008, 0.30), 51)
    t = 0.52 + 0.45 * (c.mid - 0.5) + 0.30 * (grain - 0.5) + 0.25 * (c.fine - 0.5) + k
    rgb = ramp(t, ["STEEL_DARK", "GUARD_LENS_OFF", "LEAD_GREY", "GUARD_ZIP", "GUARD_TORCH"])
    m = (0.55 * c.nn(0.16, 52, 3) + 0.30 * c.nn(0.035, 53) + 0.15 * c.fine > 1.0 - rust - 1.3 * c.eaten).astype(float)
    rgb = rgb * (1 - 0.85 * m[..., None]) + brown(c) * 0.85 * m[..., None]
    rgb = mix(rgb, "COAL", ss(0.52, 0.74, c.nn((0.09, 0.05, 0.09), 54, 3) + 0.22 * (c.spot - 0.5)) * (0.35 + 0.35 * (c.fine > 0.35)))
    return mix(rgb, "GUARD_ZIP", ss(0.007, 0.002, c.e) * (c.mid > 0.45) * (c.fine > 0.3) * 0.6)


def s_way(c):
    rgb = ground(c, 0.06, 0.47)
    x = c.P[..., 0]
    slid = ss(0.42, 0.28, np.abs(x - CARRIAGE.get(c.name, 1.56)))    # where the carriage last ran it is still smooth
    return mix(rgb, "GUARD_ZIP", slid * (c.nn((0.4, 0.01, 0.01), 55) > 0.52) * 0.45)


def s_slide(c):
    rgb = ground(c, -0.02, 0.45)
    if c.N[..., 1].mean() > 0.6:                                     # oily grit and chips in the corners
        rgb = mix(rgb, "COAL", ss(0.42, 0.60, c.nn(0.07, 56, 3)) * 0.7)
        rgb = mix(rgb, "LEAD_GREY", (c.nn(0.012, 57, 1) > 0.80) * 0.6)
    return rgb


def s_oily(c):
    t = 0.42 + 0.8 * (c.mid - 0.5) + 0.3 * (c.spot - 0.5) + 0.25 * (c.fine - 0.5)
    rgb = ramp(t, ["NEAR_BLACK", "COAL", "GUARD_BOOTS", "GUARD_HAT_TOP", "GUARD_LENS_OFF"])
    return mix(rgb, "LEAD_GREY", ss(0.006, 0.0, c.e) * (c.fine > 0.4) * 0.5)


def s_chuck(c):
    rgb = ground(c, 0.02, 0.44)
    x = c.P[..., 0]
    for q in (0.978, 1.045):
        rgb = mix(rgb, "COAL", (np.abs(x - q) < 0.0035) * 0.8)
    a = np.arctan2(c.P[..., 1] - 1.05, c.P[..., 2] - 0.60)
    key = np.hypot(((a - 0.4) % (2 * np.pi / 3) - np.pi / 3) * 0.13, x - 1.012)
    rgb = mix(rgb, "NEAR_BLACK", (key < 0.013) * 0.95)
    return mix(rgb, "GUARD_ZIP", (np.abs(key - 0.0155) < 0.0025) * 0.6)


def s_chuck_face(c):
    rgb = ground(c, 0.04, 0.45)
    y, z = c.P[..., 1] - 1.05, c.P[..., 2] - 0.60
    r = np.hypot(y, z)
    for k in range(3):                                               # the slots the jaws run in
        a = np.radians(22 + 120 * k)
        d = np.abs(-y * np.sin(a) + z * np.cos(a))
        rgb = mix(rgb, "NEAR_BLACK", (d < 0.021) * (y * np.cos(a) + z * np.sin(a) > 0) * 0.85)
    rgb = mix(rgb, "COAL", ((r < 0.052) | (np.abs(r - 0.088) < 0.003)) * 0.8)
    return mix(rgb, "NEAR_BLACK", ss(0.045, 0.075, r) * ss(0.105, 0.080, r) * (c.mid > 0.5) * 0.5)


def s_raw(c):
    rgb = brown(c, -0.02)
    return mix(rgb, "COAL", ss(0.50, 0.64, c.nn(0.05, 58, 3)) * 0.75)


def s_turned(c):
    """The part he had finished: fine tool marks, a rust bloom on it since."""
    groove = np.abs((c.P[..., 0] / 0.0085) % 1.0 - 0.5)
    t = 0.60 + 0.35 * (groove - 0.25) + 0.45 * (c.mid - 0.5) + 0.2 * (c.fine - 0.5)
    rgb = ramp(t, ["STEEL_DARK", "LEAD_GREY", "GUARD_ZIP", "GUARD_CUFF_STEEL"])
    m = (0.6 * c.nn(0.07, 59, 3) + 0.4 * c.spot > 0.55).astype(float)
    rgb = rgb * (1 - 0.7 * m[..., None]) + brown(c, 0.1) * 0.7 * m[..., None]
    return mix(rgb, "COAL", (np.abs(c.P[..., 0] - 1.833) < 0.005) * 0.6)


def s_screw(c):
    t = np.abs(((c.P[..., 0] + c.u * 0.12) / 0.017) % 1.0 - 0.5) * 2
    rgb = ramp(0.15 + 0.7 * t + 0.4 * (c.mid - 0.5) + 0.2 * (c.fine - 0.5), ["NEAR_BLACK", "COAL", "GUARD_LENS_OFF", "LEAD_GREY"])
    m = (c.nn((0.25, 0.1, 0.1), 60, 3) > 0.55).astype(float)
    return rgb * (1 - 0.6 * m[..., None]) + brown(c) * 0.6 * m[..., None]


def s_thread(c):
    t = np.abs(((c.P[..., 1] + c.u * 0.05) / 0.020) % 1.0 - 0.5) * 2
    return ramp(0.10 + 0.75 * t + 0.4 * (c.mid - 0.5), ["NEAR_BLACK", "COAL", "GUARD_BOOTS", "GUARD_LENS_OFF"])


def s_rubbed(c):
    """Bare handles: dark where nobody holds them, pale where a palm slid."""
    rgb = ground(c, 0.10, 0.42)
    return mix(rgb, "COAL", ss(0.45, 0.65, c.nn(0.06, 61, 3)) * 0.6)


def s_wheel(c):
    rgb = ground(c, 0.12, 0.40)
    return mix(rgb, ramp(c.fine, ["COAL", "GUARD_HAT_TOP"]), ss(0.40, 0.58, c.nn(0.05, 62, 3)) * 0.65)


def s_knob(c):
    t = 0.45 + 0.7 * (c.mid - 0.5) + 0.4 * (c.fine - 0.5)
    return mix(ramp(t, ["NEAR_BLACK", "GUARD_BATON", "GUARD_BATON_GRIP"]), "LEAD_GREY", (c.spot > 0.72) * 0.35)


def s_boss(c):
    rgb = ground(c, -0.10, 0.45)
    return mix(rgb, "COAL", ss(0.35, 0.60, c.nn(0.04, 63, 2)) * 0.55)


def s_dial(c):
    rgb = ground(c, 0.10, 0.36)
    if c.face == "skin":
        rgb = mix(rgb, "COAL", ((c.u / 0.0095) % 1.0 < 0.34) * (c.v > c.h * 0.35) * 0.75)
    return rgb


def s_tray(c):
    """Under the machine: a black paste of oil, coolant and fine chips, thickest under the chuck."""
    x = c.P[..., 0]
    t = 0.40 + 0.7 * (c.mid - 0.5) + 0.35 * (c.spot - 0.5) + 0.30 * (c.fine - 0.5)
    rgb = ramp(t, ["NEAR_BLACK", "COAL", "MUD", "SOOT", "CINDER"])
    glint = (c.nn(0.010, 64, 1) > 0.76) * (c.nn(0.18, 65) + 0.35 * ss(1.4, 0.4, np.abs(x - 1.5)) > 0.55)
    rgb = mix(rgb, ramp(c.fine, ["GUARD_LENS_OFF", "GUARD_ZIP", "RUST"]), glint * 0.75)
    return mix(rgb, "RUST", ss(0.60, 0.72, c.nn(0.10, 66, 3)) * (c.fine > 0.3) * 0.5)


def s_swarf(c):
    """A nest of curled chips: hundreds of little arcs, dull steel, blue-black and brown, over a black bottom."""
    rgb = ramp(0.35 + 0.8 * (c.mid - 0.5) + 0.3 * (c.fine - 0.5), ["NEAR_BLACK", "COAL", "MUD", "SOOT"])
    r = np.random.default_rng(c.seed)
    n = int(c.w * c.h * 1500)
    for k, (tone, width) in enumerate((("SOOT", 0.007), ("RUST", 0.006), ("STEEL_DARK", 0.007), ("LEAD_GREY", 0.005), ("FLOORBOARDS", 0.005), ("GUARD_ZIP", 0.004), ("GUARD_CUFF_STEEL", 0.003))):
        lines = []
        for _ in range(max(6, int(n / 7 * (0.35 if k == 6 else 1.0)))):
            u, v, q, a0, ln = r.uniform(0, c.w), r.uniform(0, c.h), r.uniform(0.008, 0.026), r.uniform(0, 6.3), r.uniform(1.5, 5.5)
            du, dv = r.normal(0, 0.012, 2)
            lines.append([(u + du * i + q * np.cos(a0 + ln * i / 7), v + dv * i + 0.6 * q * np.sin(a0 + ln * i / 7)) for i in range(8)])
        rgb = mix(rgb, tone, c.strokes(lines, width) * 0.9)
    return rgb


def s_curl(c):
    """One long chip: the turns of its spiral, light on their backs and black between."""
    turnn = (c.v / 0.0165 + c.u / max(c.w, 1e-6)) % 1.0
    lit = ss(0.0, 0.35, turnn) * ss(0.78, 0.50, turnn)
    rgb = ramp(lit * (0.75 + 0.4 * (c.mid - 0.5)) + 0.12 * (c.fine - 0.5), ["COAL", "GUARD_BOOTS", "STEEL_DARK", "GUARD_LENS_OFF", "LEAD_GREY"])
    return mix(rgb, "RUST", (c.nn(0.06, 67, 2) > 0.48) * lit * 0.65)


def s_hose(c):
    rgb = ramp(0.45 + 0.6 * (c.mid - 0.5) + 0.3 * (c.fine - 0.5), ["COAL", "GUARD_BOOTS", "TAR", "CINDER"])
    return mix(rgb, "CINDER", ((c.v / 0.022) % 1.0 < 0.3) * 0.45)


def s_motor(c):
    rgb = painted(c)
    ring = np.abs(np.arctan2(c.P[..., 1] - c.P[..., 1].mean(), c.P[..., 2] - c.P[..., 2].mean()))
    fin = (c.u / 0.034) % 1.0
    mid = (c.v > c.h * 0.16) & (c.v < c.h * 0.86)
    rgb = mix(rgb, "COAL", mid * (fin < 0.45) * 0.72)
    return mix(rgb, "COAL", (np.abs(c.v - c.h * 0.16) < 0.005) * 0.8 + 0 * ring)


def s_motor_end(c):
    rgb = painted(c)
    r = np.hypot(c.u - c.w / 2, c.v - c.h / 2)
    return mix(rgb, "COAL", ((np.abs(r - c.w * 0.38) < 0.004) | ((r < c.w * 0.30) & ((c.v / 0.017) % 1.0 < 0.45))) * 0.8)


def s_bearing(c):
    rgb = oil(c, painted(c, -0.03))
    return mix(rgb, "COAL", ss(0.30, 0.62, c.nn(0.07, 68, 3) + 0.10) * 0.72)


def s_hub(c):
    rgb = s_bearing(c)
    r = np.hypot(c.u - c.w / 2, c.v - c.h / 2)
    rgb = mix(rgb, "COAL", (np.abs(r - 0.078) < 0.004) * 0.8)
    a = np.arctan2(c.v - c.h / 2, c.u - c.w / 2)
    six = np.hypot(r - 0.094, ((a / (np.pi / 3)) % 1.0 - 0.5) * np.pi / 3 * 0.094)
    return mix(rgb, "GUARD_ZIP", (six < 0.010) * 0.8)


def s_brake(c):
    """A band of old lining on a steel drum."""
    rgb = ground(c, -0.05, 0.46)
    v = np.abs(c.v - c.h / 2)
    rgb = mix(rgb, ramp(0.5 + 0.8 * (c.mid - 0.5), ["COAL", "GUARD_BOOTS", "SOOT", "WOOD_DARK"]), (v < c.h * 0.36) * 0.9)
    return rgb


def s_brake_face(c):
    rgb = ground(c, -0.05, 0.47)
    r = np.hypot(c.u - c.w / 2, c.v - c.h / 2)
    rgb = mix(rgb, "COAL", ((np.abs(r - 0.165) < 0.005) | (np.abs(r - 0.085) < 0.006)) * 0.8)
    rgb = mix(rgb, "COAL", ss(0.10, 0.05, r + 0.05 * (c.mid - 0.5)) * 0.75)
    a = np.arctan2(c.v - c.h / 2, c.u - c.w / 2)
    six = np.hypot(r - 0.125, ((a / (np.pi / 2) + 0.15) % 1.0 - 0.5) * np.pi / 2 * 0.125)
    return mix(rgb, "NEAR_BLACK", (six < 0.016) * 0.9)


def s_rim(c):
    """The flywheel's side: paint thrown off by oil, a pale rubbed band at the very edge."""
    rgb = oil(c, painted(c, -0.02))
    rgb = mix(rgb, "COAL", (np.abs(c.v - c.h * 0.80) < 0.004) * 0.7)
    rgb = mix(rgb, "LEAD_GREY", ss(0.018, 0.006, c.v) * (c.spot > 0.42) * 0.7)
    return mix(rgb, "COAL", ss(0.52, 0.66, c.nn((0.10, 0.10, 0.10), 69, 3)) * 0.65)


def s_rim_top(c):
    """Where the belts ran it is polished black, the rest has rusted."""
    rgb = ground(c, -0.04, 0.55)
    x = c.P[..., 0]
    return mix(rgb, ramp(c.fine, ["COAL", "GUARD_LENS_OFF"]), ss(0.042, 0.030, np.abs(x - 1.16)) * 0.85)


def s_ram(c):
    """The slide: painted front with a plate, bare greased flanks."""
    if c.N[..., 2].mean() > 0.5:
        x, y = xy(c)
        rgb = painted(c, -0.02)
        rgb = line_box(rgb, c, x, y, (0.475, 1.385, 0.675, 1.60), 0.004)
        rgb = stencil(rgb, c, x, y, "РУКИ", (0.492, 1.525), 0.033, 0.010, 14, 0.62)
        rgb = bolts(rgb, c, x, y, [(0.462, 1.345), (0.688, 1.345), (0.462, 1.675), (0.688, 1.675)], 0.012, 0.6)
        return oil(c, hands(c, rgb))
    return mix(ground(c, 0.0, 0.36), "COAL", ss(0.30, 0.55, c.nn(0.09, 70, 3)) * 0.8)


def s_gib(c):
    rgb = oil(c, painted(c, -0.02))
    if c.N[..., 2].mean() > 0.5:
        x, y = xy(c)
        cx = float(x.mean())
        rgb = bolts(rgb, c, x, y, [(cx, q) for q in (1.45, 1.58, 1.71, 1.84, 1.96)], 0.014, 0.7)
    return rgb


def s_strap(c):
    rgb = s_oily(c)
    return mix(rgb, "LEAD_GREY", (c.nn(0.06, 71, 3) > 0.62) * (c.fine > 0.3) * 0.5)


def s_table(c):
    """The bolster: T-slots, a rubbed steel top, dirt packed in the slots."""
    rgb = ground(c, 0.02, 0.45)
    x, z = c.P[..., 0], c.P[..., 2]
    if c.N[..., 1].mean() > 0.5:
        for q in (0.24, 0.90):
            rgb = mix(rgb, "NEAR_BLACK", (np.abs(x - q) < 0.013) * 0.9)
        rgb = mix(rgb, "LEAD_GREY", (c.nn((0.006, 0.2, 0.12), 72) > 0.80) * (c.fine > 0.3) * 0.6)
    elif c.N[..., 2].mean() > 0.5:
        y = c.P[..., 1]
        for q in (0.24, 0.90):
            t = (np.abs(x - q) < 0.013) | ((np.abs(x - q) < 0.027) & (np.abs(y - 0.862) < 0.012))
            rgb = mix(rgb, "NEAR_BLACK", (t & (y > 0.85)) * 0.95)
        rgb = oil(c, hands(c, rgb))
    return rgb


def s_die(c):
    rgb = ground(c, 0.03, 0.43)
    if c.N[..., 2].mean() > 0.5:
        x, y = xy(c)
        rgb = bolts(rgb, c, x, y, [(float(x.min()) + 0.05, float(y.mean())), (float(x.max()) - 0.05, float(y.mean()))], 0.011, 0.5)
    return mix(rgb, "COAL", ss(0.50, 0.66, c.nn(0.08, 73, 3)) * 0.6)


def s_pillar(c):
    rgb = ground(c, 0.16, 0.36)
    return mix(rgb, "COAL", ss(1.10, 1.20, c.P[..., 1]) * 0.6)


def s_bit(c):
    return ground(c, 0.08, 0.40)


def s_belt(c):
    rgb = ramp(0.45 + 0.6 * (c.mid - 0.5) + 0.35 * (c.fine - 0.5), ["NEAR_BLACK", "GUARD_BATON", "GUARD_BATON_GRIP", "CINDER"])
    a = np.minimum(c.u, c.w - c.u) if c.w < c.h else np.minimum(c.v, c.h - c.v)
    mid = (c.w if c.w < c.h else c.h) / 2
    rgb = mix(rgb, "NEAR_BLACK", (np.abs(a - mid) < 0.006) * 0.95)             # two belts side by side
    return mix(rgb, "CINDER", (c.nn(0.012, 74, 1) > 0.80) * (a < 0.006) * 0.7)  # frayed


def s_blank(c):
    """A pressed cup: dull sheet steel, freckled with rust, a drawn ring."""
    rgb = ground(c, 0.10, 0.47)
    if c.ch.disc:
        r = np.hypot(c.u - c.w / 2, c.v - c.h / 2)
        q = c.w / 2
        rgb = mix(rgb, "COAL", ((np.abs(r - q * 0.72) < 0.0035) | (r < q * 0.16)) * 0.75)
        rgb = mix(rgb, "GUARD_CUFF_STEEL", (np.abs(r - q * 0.80) < 0.003) * (c.fine > 0.4) * 0.5)
    return rgb


def s_blankbed(c):
    """What is seen between the cups in the box: more of them, in the dark."""
    rgb = ramp(0.4 + 0.6 * (c.mid - 0.5), ["NEAR_BLACK", "COAL", "MUD"])
    r = np.random.default_rng(5)
    for _ in range(26):
        u, v, q, k = r.uniform(0, c.w), r.uniform(0, c.h), r.uniform(0.055, 0.075), r.uniform(0.55, 1.0)
        d = np.hypot(c.u - u, (c.v - v) / k)
        on = (d < q).astype(float)
        skin = ramp(0.45 + 0.6 * (c.spot - 0.5) + r.normal(0, 0.12) + 0.2 * (c.fine - 0.5), ["STEEL_DARK", "RUST", "LEAD_GREY", "GUARD_ZIP"])
        rgb = rgb * (1 - on[..., None]) + skin * on[..., None]
        rgb = mix(rgb, "NEAR_BLACK", ((np.abs(d - q) < 0.005) | (np.abs(d - q * 0.7) < 0.003)) * 0.8)
    return rgb


def s_strip(c):
    """Punched strip: a row of round holes with thin bridges, the floor's dark showing through."""
    rgb = ground(c, 0.22, 0.47)
    along, across, wide = (c.u, c.v, c.h) if c.w > c.h else (c.v, c.u, c.w)
    step = 0.168
    d = np.hypot((along + 0.05) % step - step / 2, across - wide * 0.48)
    rgb = mix(rgb, "GUARD_ZIP", (np.abs(d - 0.0815) < 0.0045) * 0.8)
    return rgb * (d >= 0.077)[..., None] + ramp(0.5 + 0.5 * (c.mid - 0.5) + 0.3 * (c.fine - 0.5), ["NEAR_BLACK", "COAL", "MUD"]) * (d < 0.077)[..., None]


def s_crate(c):
    rgb = kit.wood(c, "dark")
    rgb = mix(rgb, "COAL", ss(0.52, 0.66, c.nn(0.12, 75, 3)) * 0.6)
    a = c.v if c.w > c.h else c.u
    return mix(rgb, "NEAR_BLACK", (np.abs(a - 0.145) < 0.006) * 0.9)


def s_pedal(c):
    rgb = ground(c, 0.06, 0.50)
    if c.N[..., 1].mean() > 0.5:                                     # chequered plate, worn smooth where the boot was
        x, z = c.P[..., 0], c.P[..., 2]
        chk = ((x + z) / 0.034 % 1.0 < 0.30) & ((x - z) / 0.068 % 1.0 < 0.55)
        worn = ss(0.20, 0.08, np.abs(x - 0.66))
        rgb = mix(rgb, "GUARD_ZIP", chk * (1 - worn) * 0.6)
        rgb = mix(rgb, "GUARD_ZIP", worn * (c.spot > 0.40) * 0.65)
    return rgb


def s_inside(c):
    """Faces turned inward: old paint under soot and oil."""
    rgb = oil(c, painted(c, 0.02))
    return mix(rgb, ramp(c.fine, ["COAL", "MUD"]), 0.30 + 0.40 * ss(0.35, 0.65, c.nn(0.2, 76, 3)))


def s_tray_side(c):
    return mix(painted(c, -0.05), "COAL", ss(0.35, 0.60, c.nn(0.09, 77, 3)) * 0.8)


def s_post(c):
    rgb = ground(c, 0.02, 0.42)
    if abs(c.N[..., 1].mean()) < 0.5:                                # the slot the bit is clamped in
        rgb = mix(rgb, "NEAR_BLACK", (np.abs(c.v - c.h * 0.36) < 0.010) * 0.9)
    return rgb


def s_gear(c):
    """Teeth round a change gear: pale worn flanks, black grease between."""
    t = np.abs((c.u / 0.021) % 1.0 - 0.5) * 2
    return ramp(0.10 + 0.75 * t + 0.35 * (c.mid - 0.5), ["NEAR_BLACK", "COAL", "GUARD_BOOTS", "GUARD_LENS_OFF"])


def s_gear_face(c):
    rgb = ground(c, -0.10, 0.52)
    r, a, q = np.hypot(c.u - c.w / 2, c.v - c.h / 2), np.arctan2(c.v - c.h / 2, c.u - c.w / 2), c.w / 2
    tooth = (a * q / 0.021) % 1.0 < 0.5
    rgb = mix(rgb, "NEAR_BLACK", (r > q - 0.013) * tooth * 0.95)
    rgb = mix(rgb, "COAL", (np.abs(r - q + 0.020) < 0.004) * 0.7)
    web = (r > 0.040) & (r < q - 0.032) & (np.abs(((a / (2 * np.pi) * 5) % 1.0) - 0.5) < 0.36)
    rgb = mix(rgb, "NEAR_BLACK", web * 0.85)                         # the holes cast in its web
    return mix(rgb, "COAL", ss(0.45, 0.62, c.nn(0.05, 94, 3)) * 0.65)


def s_gear_big(c):
    """The bull gear: heavy teeth, five cast windows, grease thrown over the web."""
    rgb = ground(c, -0.10, 0.50)
    r, a, q = np.hypot(c.u - c.w / 2, c.v - c.h / 2), np.arctan2(c.v - c.h / 2, c.u - c.w / 2), c.w / 2
    rgb = mix(rgb, "NEAR_BLACK", (r > q - 0.035) * ((a / (2 * np.pi) * 60) % 1.0 < 0.5) * 0.95)
    rgb = mix(rgb, "COAL", ((np.abs(r - q + 0.050) < 0.006) | (np.abs(r - 0.13) < 0.008)) * 0.75)
    web = (r > 0.19) & (r < q - 0.10) & (np.abs(((a / (2 * np.pi) * 5) % 1.0) - 0.5) < 0.34)
    rgb = mix(rgb, "NEAR_BLACK", web * 0.88)
    return mix(rgb, "COAL", ss(0.42, 0.60, c.nn(0.10, 94, 3)) * 0.70)


def s_cap_big(c):
    """A lid over an eccentric: a ring of bolts, oil from its lower lip."""
    rgb = oil(c, painted(c, -0.01))
    r, a = np.hypot(c.u - c.w / 2, c.v - c.h / 2), np.arctan2(c.v - c.h / 2, c.u - c.w / 2)
    q = c.w / 2
    rgb = mix(rgb, "COAL", ((np.abs(r - q * 0.62) < 0.006) | (r < 0.030)) * 0.75)
    b = np.hypot(r - q * 0.80, ((a / (np.pi / 4)) % 1.0 - 0.5) * np.pi / 4 * q * 0.80)
    rgb = mix(rgb, "COAL", (b < 0.024) * 0.8)
    rgb = mix(rgb, "GUARD_LENS_OFF", (b < 0.017) * 0.9)
    return mix(rgb, "COAL", ss(0.02, 0.10, c.v - c.h / 2 - 0.05 + 0.10 * (c.mid - 0.5)) * (np.abs(c.u - c.w / 2) < 0.07) * 0.75)


def s_rim_big(c):
    rgb = ground(c, -0.04, 0.55)
    return mix(rgb, ramp(c.fine, ["COAL", "GUARD_LENS_OFF"]), ss(0.050, 0.036, np.abs(c.P[..., 0] - 3.365)) * 0.85)


def s_gib_big(c):
    """The guides: grease gone hard, a bright line where the ram still rubbed."""
    rgb = mix(ground(c, 0.0, 0.36), "COAL", ss(0.26, 0.52, c.nn((0.05, 0.40, 0.05), 104, 3)) * 0.85)
    if abs(c.N[..., 2].mean()) > 0.5:
        rgb = bolts(rgb, c, c.P[..., 0], c.P[..., 1], [(float(c.P[..., 0].mean()), h) for h in (1.90, 2.20, 2.50, 2.80, 3.10)], 0.016, 0.6)
    return rgb


def s_bolster(c):
    """The table: long T-slots, a rubbed top, oil and scale packed in the slots."""
    rgb = ground(c, 0.02, 0.44)
    x, y = c.P[..., 0], c.P[..., 1]
    slots = (0.98, 1.38, 1.80, 2.22, 2.62)
    if abs(c.N[..., 0].mean()) < 0.5:
        for q in slots:
            t = np.abs(x - q) < 0.016
            if abs(c.N[..., 1].mean()) < 0.5:
                t = (t | ((np.abs(x - q) < 0.034) & (np.abs(y - 1.012) < 0.016))) & (y > 0.996)
            rgb = mix(rgb, "NEAR_BLACK", t * 0.95)
    return oil(c, hands(c, rgb))


def s_die_big(c):
    """Die blocks: ground steel gone brown, lifting holes, clamps at the corners."""
    rgb = ground(c, 0.03, 0.42)
    if abs(c.N[..., 2].mean()) > 0.5 and c.h > 0.15:
        x, y = xy(c)
        lo, hi, mid = float(x.min()), float(x.max()), float(y.mean())
        for q in (lo + 0.28, hi - 0.28):
            rgb = mix(rgb, "NEAR_BLACK", (np.hypot(x - q, y - mid) < 0.030) * 0.92)
        rgb = bolts(rgb, c, x, y, [(lo + 0.07, mid - 0.04), (hi - 0.07, mid - 0.04), ((lo + hi) / 2, mid)], 0.017, 0.6)
    return mix(rgb, "COAL", ss(0.48, 0.64, c.nn(0.14, 105, 3)) * 0.65)


def s_panel(c):
    """The panel they never finished: pale where the steel was stretched, scored down the walls, rust blooming on the flat."""
    x, z = c.P[..., 0], c.P[..., 2]
    rgb = ground(c, 0.12, 0.47)
    high = ss(1.42, 1.48, c.P[..., 1])
    rgb = mix(rgb, "GUARD_ZIP", ss(0.25, 0.75, high) * ss(1.0, 0.8, high) * (c.fine > 0.25) * 0.65)
    scored = (c.nn((0.010, 0.25, 0.25), 106) > 0.72) * (high > 0.05) * (high < 0.95)
    rgb = mix(rgb, "COAL", scored * 0.55)
    bloom = c.nn(0.20, 107, 3)
    rgb = mix(rgb, "RUST", (bloom > 0.60) * (c.fine > 0.2) * 0.55)
    return mix(rgb, "MUD", (np.abs(bloom - 0.60) < 0.015) * 0.6)


def s_button(c):
    """Two dead push buttons, worn pale in the middle by thumbs."""
    red = c.P[..., 0].mean() > 0.62
    rgb = ramp(0.45 + 0.6 * (c.spot - 0.5) + 0.4 * (c.fine - 0.5), ["GUARD_BOOTS", "OXIDE_RED", "OXIDE_RED"] if red else ["NEAR_BLACK", "COAL", "GUARD_BATON_GRIP"])
    return mix(rgb, "LEAD_GREY", (c.spot > 0.70) * 0.4)


# ---------------------------------------------------------------- sheet metal

def s_oxide(c):
    """Black rolling skin on a sheet, flaking off in patches, water marks with a rust edge, a chalk number."""
    t = 0.45 + 0.7 * (c.big - 0.5) + 0.4 * (c.mid - 0.5) + 0.2 * (c.fine - 0.5)
    rgb = ramp(t, ["COAL", "STEEL_DARK", "GUARD_LENS_OFF", "STEEL_DARK"])
    lost = 0.60 * c.nn(0.24, 81, 3) + 0.25 * c.mid + 0.15 * c.spot + 0.16 * ss(0.05, 0.0, c.e)
    rgb = lay(brown(c, 0.08), rgb, (lost < 0.56).astype(float))
    pool = c.nn(0.38, 82, 3)
    rgb = mix(rgb, "FLOORBOARDS", (np.abs(pool - 0.62) < 0.012) * (c.fine > 0.25) * 0.75)
    rgb = mix(rgb, "MUD", (pool > 0.62) * 0.35)
    rgb = mix(rgb, "LEAD_GREY", (c.nn((0.30, 0.02, 0.006), 83) > 0.86) * (c.fine > 0.4) * 0.45)       # dragged over one another
    return chalk(c, rgb)


def s_sheettop(c):
    """The same sheet after years without its black skin: rust, darker where water stood."""
    rgb = brown(c, 0.10 + 0.5 * (c.big - 0.5))
    left = (0.65 * c.nn(0.30, 84, 3) + 0.35 * c.mid > 0.60).astype(float)
    rgb = lay(rgb, ramp(0.4 + 0.6 * (c.mid - 0.5) + 0.2 * (c.fine - 0.5), ["COAL", "STEEL_DARK", "GUARD_LENS_OFF"]), left)
    pool = c.nn(0.34, 85, 3)
    rgb = mix(rgb, "WOOD_DARK", (pool > 0.60) * 0.45)
    rgb = mix(rgb, "COAL", (np.abs(pool - 0.60) < 0.010) * 0.5)
    return chalk(c, rgb)


def chalk(c, rgb):
    if c.face == "sheet" and c.N[..., 1].mean() > 0.5:
        m = c.text("25", c.w * 0.60, c.h * 0.52, 0.085, 0.010, 3, 0.06)
        rgb = mix(rgb, "WHITEWASH_DARK", m * (0.6 * c.nn(0.05, 86, 3) + 0.4 * c.fine < 0.52) * 0.75)
    return rgb


def s_sheets(c):
    """A pack seen from its side: every sheet a line of its own, some black, some rusted, dark gaps where two do not lie flat."""
    if c.N[..., 1].mean() > 0.5:
        return s_oxide(c) if c.name == "sheetstack" else s_sheettop(c)
    y = c.P[..., 1] + 0.004 * (c.nn((0.5, 9.0, 0.5), 87) - 0.5)
    k = np.floor(y / 0.0115)
    f = y / 0.0115 - k
    own = kit._hash(k, k * 0 + c.seed % 97, k * 0, 88)
    along = c.nn((0.16, 0.012, 0.16), 89, 3)
    rusty = (0.55 * own + 0.45 * along + (0.10 if c.name != "sheetstack" else 0.0) > 0.50).astype(float)
    rgb = ramp(0.30 + 0.5 * own + 0.35 * (c.mid - 0.5) + 0.25 * (c.fine - 0.5), ["NEAR_BLACK", "COAL", "STEEL_DARK", "GUARD_LENS_OFF"])
    rgb = rgb * (1 - 0.85 * rusty[..., None]) + brown(c, 0.35 * (own - 0.5)) * 0.85 * rusty[..., None]
    rgb = mix(rgb, "NEAR_BLACK", (f < 0.24 + 0.30 * (kit._hash(k, k, k, 90) > 0.72)) * 0.85)
    rgb = mix(rgb, "GUARD_ZIP", (f > 0.80) * (along > 0.60) * (c.fine > 0.45) * 0.55)
    return mix(rgb, "RUST", ss(0.62, 0.78, c.nn((0.035, 0.8, 0.035), 91)) * (c.fine > 0.25) * 0.55)       # rust washed down over all of them


def s_bearer(c):
    rgb = kit.wood(c, "dark")
    rgb = mix(rgb, "COAL", ss(0.50, 0.66, c.nn(0.10, 92, 3)) * 0.65)
    return mix(rgb, "RUST", ss(0.45, 0.62, c.nn((0.05, 0.4, 0.05), 93)) * (c.P[..., 1] > 0.045) * 0.40)


# ---------------------------------------------------------------- the bench drill (drill_bench in depot_machines_shapes.py: DX 0.78, spindle z 0.445, cabinet x 1.42..2.13)

DRAWERS = ((0.665, 0.825), (0.460, 0.635), (0.275, 0.430), (0.095, 0.245))       # bottom and top of each, the second one is pulled out


def ring(rgb, c, a, b, r, w, col, k=0.8):
    return mix(rgb, col, (np.abs(np.hypot(a, b) - r) < w) * k)


def d_drawers(c, rgb):
    """Four drawer fronts on the cabinet; the second is out, so its place is a black hole."""
    if c.N[..., 2].mean() < 0.5:
        return rgb
    x, y = xy(c)
    for i, (lo, hi) in enumerate(DRAWERS):
        r = (1.455, lo, 2.095, hi)
        if i == 1:
            on = ((x > r[0]) & (x < r[2]) & (y > lo) & (y < hi)).astype(float)
            rgb = rgb * (1 - on[..., None]) + ramp(0.2 + 0.5 * (c.mid - 0.5), ["NEAR_BLACK", "NEAR_BLACK", "COAL"]) * on[..., None]
        rgb = line_box(rgb, c, x, y, r, 0.005)
        if i != 1:                                                  # grease of forty years round the handle
            rgb = mix(rgb, "COAL", ss(0.15, 0.04, np.hypot((x - 1.775) * 0.8, y - (lo + hi) / 2 + 0.01) + 0.05 * (c.mid - 0.5)) * 0.62)
    rgb = stencil(rgb, c, x, y, NUMBER[c.name], (1.50, 0.395), 0.045, 0.012, 9, 0.56)
    return bolts(rgb, c, x, y, [(1.438, 0.80), (1.438, 0.14), (2.113, 0.80), (2.113, 0.45), (2.113, 0.14)], 0.008, 0.6)


def d_drawer(c, rgb):
    if min(c.w, c.h) < 0.05 or c.N[..., 2].mean() < 0:
        return rgb
    rgb = mix(rgb, "COAL", ss(0.13, 0.03, np.hypot((c.u - c.w * 0.45) * 0.8, c.v - c.h * 0.5)) * 0.6)
    return bolts(rgb, c, c.u, c.h - c.v, [(c.w * 0.45 + 0.065, c.h * 0.56), (0.02, 0.02), (c.w - 0.02, 0.02)], 0.007, 0.9)


def d_base(c, rgb):
    """The drill's foot: four big nuts, a slot along each side, oil round the column."""
    if c.N[..., 1].mean() < 0.5:
        return rgb
    x, z = c.P[..., 0] - 0.78, c.P[..., 2]
    rgb = mix(rgb, "NEAR_BLACK", (np.abs(np.abs(x) - 0.075) < 0.008) * (np.abs(z - 0.47) < 0.12) * 0.9)
    rgb = mix(rgb, "COAL", ss(0.17, 0.10, np.hypot(x, z - 0.215) + 0.06 * (c.mid - 0.5)) * 0.8)
    rgb = mix(rgb, ramp(c.fine, ["GUARD_BOOTS", "MUD"]), ss(0.44, 0.58, c.nn(0.085, 140, 3)) * 0.72)                       # cutting oil and dust gone to a crust
    rgb = mix(rgb, "NEAR_BLACK", (np.abs(c.nn(0.085, 140, 3) - 0.50) < 0.012) * 0.45)
    return bolts(rgb, c, x, z, [(-0.135, 0.14), (0.135, 0.14), (-0.135, 0.57), (0.135, 0.57)], 0.016, 0.0)


def d_head(c, rgb):
    """Front of the head: the speed plate, a screw at each corner."""
    x, y = xy(c)
    if c.N[..., 2].mean() < 0.9:
        return rgb
    rgb = plate(rgb, c, x, y, (0.735, 1.520, 0.838, 1.610), 6, 71)
    return bolts(rgb, c, x, y, [(0.704, 1.632), (0.856, 1.632), (0.704, 1.495), (0.856, 1.495)], 0.007, 0.7)


def d_cheek(c, rgb):
    """Its sides: a sunk panel with a casting seam, the depth scale round the feed hub."""
    z, y = zy(c)
    rgb = mix(rgb, "COAL", (np.abs(c.e - 0.022) < 0.0035) * 0.7)
    rgb = mix(rgb, "TILE_GREEN_GREY", (np.abs(c.e - 0.028) < 0.0025) * (c.fine > 0.45) * 0.5)
    if c.N[..., 0].mean() > 0:
        d, a = np.hypot(z - 0.395, y - 1.520), np.degrees(np.arctan2(y - 1.520, z - 0.395)) % 360
        rgb = mix(rgb, "COAL", ss(0.062, 0.045, d + 0.02 * (c.mid - 0.5)) * 0.6)
        rgb = mix(rgb, "SILICATE", (np.abs(d - 0.060) < 0.0055) * (a % 24 < 7) * (c.nn(0.03, 26) < 0.62) * 0.75)
        rgb = plate(rgb, c, z, y, (0.195, 1.545, 0.290, 1.605), 3, 73, True)
    return bolts(rgb, c, z, y, [(0.160, 1.440), (0.160, 1.625), (0.500, 1.625), (0.310, 1.425)], 0.008, 0.7)


def d_lid(c, rgb):
    """The belt cover: spot welds and a seam; its top scraped where things were put on it."""
    rgb = mix(rgb, "LEAD_GREY", ss(0.007, 0.001, c.e) * (c.spot > 0.38) * 0.7)
    if np.abs(c.N[..., 1]).mean() < 0.5:
        return rgb
    if c.N[..., 1].mean() < 0:
        return mix(rgb, "COAL", 0.55 + 0.3 * (c.mid > 0.5))
    a, b = c.u - c.w * 0.5, c.v - c.h * 0.5
    rgb = mix(rgb, "COAL", (np.abs(c.e - 0.020) < 0.003) * 0.65)
    rgb = mix(rgb, "COAL", ss(0.075, 0.045, np.hypot(a + 0.03, (b - 0.10) * 0.7) + 0.03 * (c.mid - 0.5)) * 0.45)      # a dent, dirt lying in it
    return mix(rgb, "GUARD_ZIP", (c.nn((0.006, 0.2, 0.10), 121) > 0.80) * (c.fine > 0.3) * 0.6)


def d_well(c, rgb):
    """Under the cover: black fluff and grease, the belt between its two pulleys."""
    if c.N[..., 1].mean() < 0:
        return mix(rgb, "COAL", np.full(c.u.shape, 0.45))
    x, z = c.P[..., 0] - 0.78, c.P[..., 2]
    rgb = ramp(0.35 + 0.7 * (c.mid - 0.5) + 0.3 * (c.fine - 0.5), ["NEAR_BLACK", "COAL", "MUD", "SOOT"])
    half = 0.050 + (0.072 - 0.050) * np.clip((z - 0.150) / 0.295, 0, 1)
    rgb = mix(rgb, "GUARD_BATON_GRIP", (np.abs(np.abs(x) - half - 0.004) < 0.007) * (z > 0.15) * (z < 0.445) * 0.95)
    return mix(rgb, "GUARD_ZIP", ss(0.008, 0.002, c.e) * (c.spot > 0.4) * 0.7)


def d_dswitch(c, rgb):
    if c.N[..., 0].mean() > -0.5:
        return rgb
    z, y = zy(c)
    for by, on in ((1.585, "COAL"), (1.535, "OXIDE_RED")):
        d = np.hypot(z - 0.345, y - by)
        rgb = mix(rgb, "GUARD_ZIP", (d < 0.018) * 0.8)
        rgb = mix(rgb, on, (d < 0.013) * 0.95)
    return mix(rgb, "COAL", (np.abs(c.e - 0.006) < 0.002) * 0.7)


DETAIL.update(drawers=d_drawers, drawer=d_drawer, dr_foot=d_base, dr_head=d_head, dr_cheek=d_cheek, dr_lid=d_lid, dr_lidtop=d_lid, dr_well=d_well, dr_switch=d_dswitch)


def s_benchtop(c):
    """Steel plate on a bench: hammer pits, saw cuts at the edge, rings left by tins, black oil soaked out from under the drill, chips trodden in."""
    rgb = ground(c, -0.08, 0.46)
    if c.N[..., 1].mean() < 0.5:
        return rgb
    x, z = c.P[..., 0], c.P[..., 2]
    lie = ss(0.42, 0.62, c.nn(0.17, 139, 3) + 0.30 * ss(0.45, 1.05, np.abs(x - 0.95)) + 0.12 * ss(0.30, 0.05, z)) * (c.fine < 0.75)       # dust only where nothing was moved about
    rgb = mix(rgb, ramp(c.mid, ["CINDER", "DIRT"]), lie * 0.55)
    rgb = mix(rgb, "GUARD_BOOTS", ss(0.45, 0.62, c.nn(0.21, 122, 3)) * 0.55)
    rgb = mix(rgb, "GUARD_TORCH", (c.nn((0.16, 0.2, 0.006), 123) > 0.82) * (c.fine > 0.3) * ss(0.40, 0.60, c.nn(0.3, 124)) * 0.6)      # dragged over
    rgb = mix(rgb, "COAL", (c.nn(0.013, 125, 1) > 0.84) * 0.7)                                                                          # punch and hammer pits
    for q, ln in ((0.41, 0.05), (0.455, 0.03), (1.33, 0.06), (1.40, 0.035), (2.02, 0.045)):
        rgb = mix(rgb, "NEAR_BLACK", (np.abs(x - q - 0.1 * (z - 0.79)) < 0.003) * (z > 0.79 - ln) * 0.9)
    for cx, cz, r in ((1.40, 0.52, 0.062), (1.47, 0.47, 0.062), (0.24, 0.42, 0.048), (2.03, 0.17, 0.085)):
        rgb = mix(rgb, "NEAR_BLACK", (np.abs(np.hypot(x - cx, z - cz) - r) < 0.004) * (c.nn(0.05, 126) > 0.42) * 0.75)
    pool = np.minimum(np.hypot((x - 0.80) * 0.62, z - 0.45), np.hypot(x - 1.52, z - 0.36) + 0.10) + 0.16 * (c.nn(0.13, 127, 3) - 0.5)
    rgb = mix(rgb, "MUD", ss(0.31, 0.26, pool) * 0.55)
    rgb = mix(rgb, ramp(c.fine, ["NEAR_BLACK", "COAL"]), ss(0.250, 0.232, pool) * 0.84)
    glint = (c.nn(0.009, 128, 1) > 0.80) * ss(0.42, 0.16, np.hypot((x - 0.80) * 0.7, z - 0.52))
    return mix(rgb, ramp(c.fine, ["LEAD_GREY", "RUST", "GUARD_CUFF_STEEL"]), glint * 0.85)


def s_benchedge(c):
    """The front of the plate: rounded over and rubbed bright by sleeves, a rusted angle iron under it."""
    x, y = xy(c)
    rgb = ground(c, 0.10, 0.44)
    rgb = mix(rgb, "GUARD_CUFF_STEEL", (y > 0.880) * (c.nn((0.16, 0.02, 0.02), 129) > 0.52) * (c.fine > 0.35) * 0.40)
    rgb = mix(rgb, "NEAR_BLACK", (np.abs(y - 0.872) < 0.003) * 0.85)
    rgb = mix(rgb, "COAL", (y < 0.872) * ss(0.48, 0.70, c.nn((0.17, 0.3, 0.05), 130, 3)) * 0.65)
    return bolts(rgb, c, x, y, [(q, 0.853) for q in (0.12, 0.55, 0.98, 1.41, 1.84, 2.12)], 0.008, 0.6)


def s_shelf(c):
    rgb = s_bearer(c)
    a = c.P[..., 2] if np.abs(c.N[..., 1]).mean() > 0.5 else c.P[..., 0] * 0 + 9
    return mix(rgb, "NEAR_BLACK", (np.abs(a - 0.29) < 0.005) * 0.9 + (np.abs(a - 0.48) < 0.004) * 0.9)


def s_column(c):
    """The ground column: bright where the head and the table slid, brown between, a rack down its back."""
    y = c.P[..., 1]
    rgb = ground(c, 0.26, 0.34)
    slid = ss(0.10, 0.03, np.abs(y - 1.20)) + ss(0.05, 0.01, np.abs(y - 1.36))
    rgb = mix(rgb, "GUARD_CUFF_STEEL", np.clip(slid, 0, 1) * (c.nn((0.012, 0.35, 0.012), 131) > 0.48) * 0.6)
    rgb = mix(rgb, "COAL", ss(0.50, 0.66, c.nn((0.03, 0.12, 0.03), 132, 3)) * 0.40)
    rack = c.P[..., 2] < 0.182
    return mix(rgb, "NEAR_BLACK", rack * ((y / 0.0125) % 1.0 < 0.45) * 0.85)


def s_dtable(c):
    """The little table: slots, scars where the bit went through the work, grey dust in the oil."""
    rgb = ground(c, -0.04, 0.40)
    if c.N[..., 1].mean() < 0.5:
        return ground(c, 0.24, 0.34)                                  # its rim is what the torch catches first
    a, b = c.u - c.w / 2, c.v - c.h / 2
    rgb = mix(rgb, "NEAR_BLACK", ((np.abs(np.abs(a) - np.abs(b)) < 0.009) & (np.hypot(a, b) > 0.055) & (np.hypot(a, b) < 0.150)) * 0.9)
    for q, w in ((0.0, 0.010), (0.035, 0.006), (-0.05, 0.005)):
        rgb = mix(rgb, "NEAR_BLACK", (np.hypot(a - q, b - q * 0.6) < w) * 0.95)
    return mix(rgb, "COAL", ss(0.42, 0.60, c.nn(0.06, 133, 3)) * 0.7)


def s_dplate(c):
    """Flat bar marked out and drilled: finished holes with a bright burr, one only begun, a scribed line through them."""
    rgb = ground(c, 0.16, 0.42)
    if c.N[..., 1].mean() < 0.5:
        return rgb
    a, b = (c.u - c.w / 2, c.v - c.h / 2) if c.w < c.h else (c.v - c.h / 2, c.u - c.w / 2)
    ln, r = max(c.w, c.h), min(c.w, c.h) * 0.13
    rgb = mix(rgb, "GUARD_CUFF_STEEL", (np.abs(a) < 0.0016) * (c.fine > 0.2) * 0.8)
    for i, q in enumerate((-0.36, -0.19, 0.17, 0.36)):
        rgb = mix(rgb, "GUARD_CUFF_STEEL", (np.abs(np.hypot(a, b - q * ln) - r * 1.12) < r * 0.24) * 0.85)
        rgb = mix(rgb, "NEAR_BLACK", (np.hypot(a, b - q * ln) < r) * 0.97)
    return mix(rgb, "COAL", ss(0.055, 0.02, np.hypot(a, b) + 0.03 * (c.mid - 0.5)) * 0.6)


def s_vice(c):
    rgb = ground(c, 0.0, 0.42)
    left = (0.6 * c.mid + 0.4 * c.spot > 0.47).astype(float)
    rgb = lay(rgb, ramp(0.5 + 0.7 * (c.mid - 0.5) + 0.3 * (c.fine - 0.5), ["GRASS_DARK", "GUARD_GREEN_DARK", "GAS_BOTTLE_GREEN"]), left * (c.e > 0.005))
    if c.N[..., 1].mean() > 0.5:
        rgb = mix(rgb, "GUARD_CUFF_STEEL", ss(0.010, 0.003, c.e) * (c.fine > 0.25) * 0.55)
    return mix(rgb, "COAL", ss(0.45, 0.62, c.nn(0.05, 134, 3)) * 0.6)


def s_dquill(c):
    return mix(ground(c, 0.20, 0.36), "COAL", ((c.P[..., 1] / 0.010) % 1.0 < 0.30) * 0.6)


def s_dchuck(c):
    """The three-jaw chuck: a knurled sleeve, a toothed ring for the key, rubbed bright by hands."""
    rgb = ground(c, 0.32, 0.26)
    y = c.P[..., 1]
    if c.ch.disc:
        return mix(rgb, "NEAR_BLACK", np.full(c.u.shape, 0.7))
    rgb = mix(rgb, "STEEL_DARK", ((c.u / 0.0085) % 1.0 < 0.42) * (y > 1.268) * (y < 1.300) * 0.7)
    rgb = mix(rgb, "NEAR_BLACK", ((c.u / 0.0150) % 1.0 < 0.40) * (y > 1.232) * (y < 1.250) * 0.8)
    rgb = mix(rgb, "NEAR_BLACK", (np.abs(y - 1.259) < 0.003) * 0.9)
    return mix(rgb, "GUARD_CUFF_STEEL", (np.abs(y - 1.263) < 0.002) * (c.fine > 0.3) * 0.7)


def s_dpulley(c):
    rgb = ground(c, 0.04, 0.42)
    if c.ch.disc:
        r = np.hypot(c.u - c.w / 2, c.v - c.h / 2)
        rgb = mix(rgb, "NEAR_BLACK", (r < 0.014) * 0.9)
    return mix(rgb, "COAL", ss(0.40, 0.62, c.nn(0.04, 135, 2)) * 0.7)


def s_twist(c):
    """A twist drill: a plain shank, then two flutes winding round it."""
    rgb = ground(c, 0.16, 0.40)
    if c.ch.disc:
        return rgb
    turnn = (c.v / 0.030 + 2.0 * c.u / max(c.w, 1e-6)) % 1.0
    fluted = c.v > c.h * (0.38 if c.h > 0.10 else 0.0)
    rgb = mix(rgb, "NEAR_BLACK", fluted * (turnn < 0.48) * 0.85)
    return mix(rgb, "GUARD_CUFF_STEEL", fluted * (turnn > 0.60) * (turnn < 0.85) * (c.fine > 0.2) * 0.6)


def s_tin(c):
    """An old food tin: rusted from its seams, a little dull metal left, oil down one side."""
    rgb = ground(c, 0.06, 0.30)
    m = (0.6 * c.nn(0.07, 136, 3) + 0.25 * c.spot + 0.15 * c.fine + 0.25 * ss(0.022, 0.0, np.minimum(c.v, c.h - c.v)) > 0.50).astype(float)
    rgb = rgb * (1 - 0.85 * m[..., None]) + brown(c, 0.12) * 0.85 * m[..., None]
    rgb = mix(rgb, "COAL", (np.abs((c.v / c.h * 5.0) % 1.0 - 0.5) < 0.10) * 0.45)
    return mix(rgb, "NEAR_BLACK", ss(0.55, 0.68, c.nn((0.03, 0.4, 0.03), 137, 2)) * 0.75)


def s_tin_top(c):
    r = np.hypot(c.u - c.w / 2, c.v - c.h / 2)
    rgb = ramp(0.3 + 0.6 * (c.mid - 0.5), ["NEAR_BLACK", "COAL", "MUD"])
    return mix(rgb, "LEAD_GREY", (r > c.w * 0.44) * (c.spot > 0.35) * 0.7)


def s_oilcan(c):
    rgb = painted(c, -0.02)
    y = c.P[..., 1]
    rgb = mix(rgb, "COAL", (np.abs(y - 0.993) < 0.003) * 0.8)
    m = (c.nn((0.025, 0.35, 0.025), 138, 2) > 0.52) * ss(0.90, 0.98, y)
    return mix(rgb, "NEAR_BLACK", m * 0.85)


SPECIAL = dict(gear_big=s_gear_big, cap_big=s_cap_big, rim_big=s_rim_big, gib_big=s_gib_big, bolster=s_bolster, die_big=s_die_big, panel=s_panel, button=s_button, back_big=s_inside, gear=s_gear, gear_face=s_gear_face, sheets=s_sheets, oxide=s_oxide, sheettop=s_sheettop, bearer=s_bearer, way=s_way, slide=s_slide, oily=s_oily, chuck=s_chuck, chuck_face=s_chuck_face, jaw=s_bit, raw=s_raw, turned=s_turned, screw=s_screw, thread=s_thread, rod=s_rubbed,
               rubbed=s_rubbed, wheel=s_wheel, knob=s_knob, boss=s_boss, dial=s_dial, tray=s_tray, swarf=s_swarf, curl=s_curl, hose=s_hose, motor=s_motor, motor_end=s_motor_end,
               bearing=s_bearing, hub=s_hub, brake=s_brake, brake_face=s_brake_face, rim=s_rim, rim_top=s_rim_top, spoke=s_rim, ram=s_ram, gib=s_gib, strap=s_strap, table=s_table,
               die=s_die, pillar=s_pillar, bit=s_bit, belt=s_belt, blank=s_blank, blankbed=s_blankbed, strip=s_strip, crate=s_crate, pedal=s_pedal, side_in=s_inside, spine=s_inside,
               under=s_inside, hood_in=s_inside, guard_back=s_inside, tray_side=s_tray_side, quill=s_pillar, post=s_post)
SPECIAL.update(benchtop=s_benchtop, benchedge=s_benchedge, shelf=s_shelf, drawer_in=s_inside, column=s_column, dr_table=s_dtable, dr_plate=s_dplate, vice=s_vice, dr_quill=s_dquill, dr_chuck=s_dchuck,
               dr_pulley=s_dpulley, twist=s_twist, tin=s_tin, tin_top=s_tin_top, oilcan=s_oilcan)
