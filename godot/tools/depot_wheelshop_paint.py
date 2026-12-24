"""Paint for the wheelset shop of depot 6's workshops (#609): wheel lathe, wheel press and freight wheelsets.

The same machine paint, oil, hands and damp as depot_machines_paint.py (its tables get this file's names); here are only the
numbers of the new machines and what is new: wheels, axles, faceplates, the bright ram. c.P is metres on the piece
(depot_wheelshop_shapes.py). Colours: palette names only.
"""
import numpy as np
import cellar_props_kit as kit
import depot_machines_paint as dp
from cellar_props_kit import mix, n3, ramp, ss
from depot_machines_paint import bare, bolts, brown, ground, lay, line_box, louvres, painted, plate, xy, zy
from depot_paint import seg

# where the axle of each piece runs: (y, z); STATE = what its wheels have been through
AXLE = {"wheelset_a": (0.480, 0.480), "wheelset_b": (0.480, 0.480), "wheel_lathe": (1.700, 0.650), "wheel_press": (1.100, 0.650)}
STATE = {"wheelset_a": "worn", "wheelset_b": "rust", "wheel_lathe": "raw", "wheel_press": "oiled"}

for i, name in enumerate(AXLE):
    dp.SHIFT[name] = (211.7 + 23.9 * i, 8.3 + 4.7 * i, 51.1 + 19.3 * i)
    dp.UNDER[name], dp.HANDS[name], dp.OIL[name], dp.RUSTED[name] = dp.UNDER["lathe"], [], [], 0.0
    dp.TOP[name] = dp.TOP["lathe_c"]
dp.RUSTED["wheelset_b"] = 0.05


# ---------------------------------------------------------------- helpers

def polar(c):
    y0, z0 = AXLE[c.name]
    y, z = c.P[..., 1] - y0, c.P[..., 2] - z0
    return np.hypot(y, z), np.arctan2(y, z), y, z


def spun(c, across, seed, k=5.0):
    """Noise drawn round the axle: `across` metres along the radius, long along the turn."""
    r, a, _, _ = polar(c)
    return n3(np.stack([np.cos(a) * k, np.sin(a) * k, r / across + dp.SHIFT[c.name][0]], -1), 1.0, seed, 2)


def words(a, b, s, at, size, width, seed=1, wob=0.04):
    """Lettering by distance to its strokes, so it can lie on a round skin too. (a, b) = metres right and up, at = top left."""
    g = np.random.default_rng(seed)
    d, x = np.full(a.shape, 9.0), 0.0
    for ch in s:
        for ln in kit.LETTERS[ch]:
            d = np.minimum(d, seg(a, b, [(at[0] + (x + p + g.normal(0, wob)) * size, at[1] - (1.4 - q + g.normal(0, wob)) * size) for p, q in ln]))
        x += 0.6 if ch in " ." else 1.28
    return (d < width / 2).astype(float)


def worn_paint(c, rgb, m, left, col="WHITEWASH_DARK", k=0.85):
    return mix(rgb, col, m * (0.6 * c.nn(0.07, 28, 3) + 0.4 * c.nn(0.02, 29) < left) * k)


def flaking(c, k=0.0):
    """Rust that has lifted in plates: dark hollows, a raised paler lip, no steel left to see."""
    rgb = ramp(0.52 + 0.7 * (c.big - 0.5) + 0.6 * (c.mid - 0.5) + 0.3 * (c.fine - 0.5) + k, ["SOOT", "WOOD_DARK", "FLOORBOARDS", "RUST", "RUST"])
    h = 0.6 * c.nn(0.085, 201, 3) + 0.4 * c.nn(0.028, 202, 2)
    rgb = mix(rgb, ramp(c.spot, ["GUARD_BOOTS", "SOOT", "WOOD_DARK"]), (h > 0.56) * 0.85)
    return mix(rgb, "RUST_BRIGHT", ((h > 0.525) & (h < 0.56)) * (c.fine > 0.35) * 0.45)


def grease(c, rgb, m):
    """Old thick grease: brown-yellow where it is deep, black where grit went into it."""
    g = ramp(0.40 + 0.9 * (c.spot - 0.5) + 0.7 * (c.mid - 0.5) + 0.2 * (c.fine - 0.5), ["COAL", "MUD", "WOOD_DARK", "VARNISH", "VARNISH_LIGHT"])
    return rgb * (1 - m[..., None]) + g * m[..., None]


# ---------------------------------------------------------------- wheels and axles

def s_w_side(c):
    """A wheel from its side: machined rim, dished disc straight from the forge, hub. Each piece in its own state."""
    r, a, y, z = polar(c)
    state, out = STATE[c.name], c.tag == "w_side"
    ray = n3(np.stack([np.cos(a) * 7, np.sin(a) * 7, r * 2.5 + dp.SHIFT[c.name][1]], -1), 1.0, 203, 3)      # what crept out from the hub, along the rays
    if state == "rust":
        rgb = flaking(c, 0.04)
        rgb = mix(rgb, "COAL", ss(0.50, 0.66, ray + 0.35 * ss(0.30, 0.12, r)) * 0.40)
    else:
        rgb = brown(c, {"worn": -0.10, "raw": 0.05, "oiled": -0.16}[state])
        skin = (0.6 * c.nn(0.13, 204, 3) + 0.4 * c.mid < {"worn": 0.56, "raw": 0.42, "oiled": 0.52}[state]).astype(float)
        rgb = lay(rgb, bare(c, -0.14), skin)
        rgb = mix(rgb, "COAL", ss(0.40, 0.62, ray + 0.55 * ss(0.36, 0.12, r)) * 0.80)
        rgb = mix(rgb, "RUST", ss(0.62, 0.72, spun(c, 0.05, 205)) * (c.fine > 0.3) * 0.5)
    rim = float(r.max()) / np.sqrt(2) if c.outline_r is None else c.outline_r
    band = ss(rim - 0.077, rim - 0.071, r)
    if state != "rust":                                               # the rim was cut on a lathe: rings in it, half lost under brown
        g = ground(c, 0.02 if state != "raw" else -0.10, 0.44 if state != "raw" else 0.62)
        g = mix(g, "COAL", (spun(c, 0.007, 206, 1.5) > 0.66) * 0.45)
        rgb = rgb * (1 - 0.9 * band[..., None]) + g * 0.9 * band[..., None]
    rgb = mix(rgb, "COAL", (np.abs(r - rim + 0.077) < 0.005) * 0.75)
    run = ss(0.56, 0.68, c.nn((0.05, 0.6, 0.022), 207, 2)) * (y < -0.07) * ss(-0.42, -0.10, y)            # and down, for all the years it has stood
    rgb = mix(rgb, "COAL" if state != "rust" else "MUD", run * 0.7)
    if state == "worn":
        rgb = grease(c, rgb, ((r + 0.10 * (ray - 0.5) + 0.04 * (c.spot - 0.5) < 0.185)).astype(float) * 0.95)
    if out:                                                           # punched numbers on the rim, a dot of paint
        k = np.round((a - 1.1) / 0.075)
        punch = (np.abs(k) < 5) * (np.abs(r - rim + 0.040) < 0.014) * (np.abs((a - 1.1) - k * 0.075) * r < 0.009) * (kit._hash(k, k, k, 5) > 0.25)
        rgb = mix(rgb, "NEAR_BLACK" if state != "rust" else "SOOT", punch * (c.fine > 0.15) * 0.8)
    if out and state in ("worn", "raw"):
        s = -np.sign(c.N[..., 0].mean())
        if state == "worn":                                          # the foreman's chalk
            m = np.maximum(words(s * z, y, "ГОД", (-0.150, 0.330), 0.080, 0.013, 4, 0.05), words(s * z, y, "7-3", (0.10, -0.12), 0.055, 0.011, 9, 0.06))
        else:
            m = ((np.abs(a - 2.2) < 0.035) | (np.abs(a - 2.32) < 0.02)) * (r > 0.24) * (r < rim)
        rgb = mix(rgb, "WHITEWASH_LIGHT", m * (0.55 * c.nn(0.05, 208, 3) + 0.45 * c.fine < 0.60) * 0.85)
    return rgb


def s_w_tread(c):
    """The running surface and flange. x tells the wheel and how far a tool got."""
    x, state = c.P[..., 0], STATE[c.name]
    r, a, y, z = polar(c)
    if state == "rust":
        rgb = flaking(c, 0.06)
        return mix(rgb, "COAL", (c.nn((0.02, 0.2, 0.2), 209) > 0.66) * 0.45)
    if state == "worn":                                               # still pale from the rail: a polished track, dull at both sides
        t = 0.74 + 0.35 * (c.mid - 0.5) + 0.35 * (c.nn((0.006, 0.7, 0.7), 210) - 0.5) + 0.15 * (c.fine - 0.5)
        rgb = ramp(t, ["STEEL_DARK", "GUARD_LENS_OFF", "LEAD_GREY", "GUARD_ZIP", "GUARD_CUFF_STEEL"])
        mid = 1.1
        off = np.abs(x - mid)                                         # 0.72 inner face, 0.85 outer face
        dull = np.maximum(ss(0.829, 0.842, off), ss(0.748, 0.735, off)) + 0.45 * (c.mid - 0.5)
        rgb = lay(rgb, brown(c, 0.02), (dull > 0.52).astype(float))
        m = (0.6 * c.nn(0.10, 211, 3) + 0.4 * c.spot > 0.60).astype(float)
        rgb = mix(rgb, "RUST", m * (c.fine > 0.2) * 0.65)
        return mix(rgb, "COAL", (c.nn((0.10, 0.02, 0.02), 212) > 0.80) * 0.35)
    rgb = mix(brown(c, 0.08), "COAL", ss(0.52, 0.66, c.nn(0.09, 213, 3)) * 0.6)
    rgb = mix(rgb, "LEAD_GREY", (c.nn((0.006, 0.5, 0.5), 214) > 0.74) * (c.fine > 0.4) * 0.5)
    if c.name == "wheel_lathe":                                       # one band cut bright, a step, then the old brown skin
        cut = (x > 1.452) & (x < 1.497 + 0.003 * np.sin(5 * a))
        groove = np.abs((x / 0.0095) % 1.0 - 0.5)
        new = ramp(0.68 + 0.5 * (groove - 0.25) + 0.30 * (c.mid - 0.5) + 0.2 * (c.fine - 0.5), ["LEAD_GREY", "GUARD_ZIP", "GUARD_ZIP", "GUARD_CUFF_STEEL"])
        bloom = (0.6 * c.nn(0.07, 59, 3) + 0.4 * c.spot > 0.62).astype(float)
        new = mix(new, "RUST", bloom * (c.fine > 0.25) * 0.6)
        rgb = lay(rgb, new, cut.astype(float))
        rgb = mix(rgb, "NEAR_BLACK", (np.abs(x - 1.501) < 0.0035) * 0.85)
    return rgb


def s_w_hub(c):
    r, a, y, z = polar(c)
    state = STATE[c.name]
    rgb = flaking(c) if state == "rust" else mix(brown(c, -0.10), "COAL", ss(0.38, 0.58, c.nn(0.06, 215, 3)) * 0.8)
    if state == "worn":
        rgb = grease(c, rgb, (c.nn(0.07, 216, 2) > 0.36).astype(float) * 0.95)
    if c.name == "wheel_press" and c.P[..., 0].mean() < 2.2:         # squeezed oil round the joint that is moving
        rgb = mix(rgb, "NEAR_BLACK", (c.mid > 0.42) * 0.7)
    return mix(rgb, "GUARD_LENS_OFF", ss(0.010, 0.0, c.e) * (c.fine > 0.4) * 0.5)


def s_w_axle(c):
    """The axle: black forge skin and brown between the wheels; ground seats; journals grey under old grease."""
    x, state = c.P[..., 0], STATE[c.name]
    if state == "rust":
        rgb = flaking(c, -0.02)
        return mix(rgb, "COAL", ss(0.55, 0.7, c.nn((0.3, 0.05, 0.05), 217, 3)) * 0.5)
    skin = lay(brown(c, 0.0), bare(c, -0.16), (0.55 * c.nn((0.30, 0.10, 0.10), 218, 3) + 0.45 * c.mid < 0.52).astype(float))
    mid = {"wheelset_a": 1.1, "wheel_lathe": 2.3, "wheel_press": 2.8}[c.name]
    seat = (np.abs(x - mid) > 0.70).astype(float)
    shine = ground(c, 0.10, 0.44)
    if c.name == "wheel_press":                                       # scored and pale where the wheel has already come off its seat
        fresh = (x > 1.98) * (x < 2.125)
        shine = mix(shine, "GUARD_CUFF_STEEL", fresh * (c.nn((0.2, 0.008, 0.008), 219) > 0.35) * 0.75)
    rgb = skin * (1 - seat[..., None]) + shine * seat[..., None]
    rgb = mix(rgb, "COAL", (np.abs(np.abs(x - mid) - 0.70) < 0.004) * 0.6)
    end = ss(0.86, 0.90, np.abs(x - mid))
    return grease(c, rgb, end * (c.nn(0.06, 220, 3) > (0.44 if state == "worn" else 0.58)) * 0.92)


def s_w_end(c):
    """The end of an axle: a centre hole, three bolt holes, punched numbers."""
    r, a, y, z = polar(c)
    rgb = flaking(c) if STATE[c.name] == "rust" else ground(c, 0.10, 0.45)
    hole = np.hypot(r - 0.040, ((a / (2 * np.pi / 3)) % 1.0 - 0.5) * 2 * np.pi / 3 * 0.040)
    return mix(rgb, "NEAR_BLACK", ((r < 0.012) | (hole < 0.0085)) * 0.95)


def s_w_rag(c):
    """Sacking tied round a journal against the damp, long since black with it."""
    x = c.P[..., 0]
    r, a, y, z = polar(c)
    turn = ((x + 0.012 * a + 0.010 * (c.spot - 0.5)) / 0.034) % 1.0
    rgb = ramp(0.52 + 0.8 * (c.mid - 0.5) + 0.4 * (c.fine - 0.5) + 0.25 * (turn - 0.5), ["MUD", "WOOD_DARK", "CINDER", "DIRT", "STRAW"])
    rgb = mix(rgb, "COAL", (turn < 0.16) * 0.8)
    rgb = mix(rgb, "TAR", ss(0.52, 0.66, c.nn(0.06, 221, 3)) * 0.7)
    return mix(rgb, "GUARD_ZIP", (np.abs(x - 2.045 - 0.006 * np.sin(3 * a)) < 0.0035) * 0.7)      # a twist of wire


def s_w_box(c):
    """The bearing box nobody took off: a cast housing, its cover on four bolts, one gone."""
    rgb = flaking(c, -0.08)
    r, a, y, z = polar(c)
    if abs(c.N[..., 0].mean()) > 0.7:
        rgb = mix(rgb, "COAL", ((np.abs(r - 0.088) < 0.004) | (np.abs(r - 0.045) < 0.003)) * 0.8)
        for k in range(4):
            d = np.hypot(y - 0.108 * np.sin(np.pi / 4 + k * np.pi / 2), z - 0.108 * np.cos(np.pi / 4 + k * np.pi / 2))
            rgb = mix(rgb, "NEAR_BLACK", (d < 0.017) * 0.85)
            if k != 2:
                rgb = mix(rgb, "FLOORBOARDS", (d < 0.012) * 0.9)
    return rgb


def s_wedge(c):
    rgb = kit.wood(c, "grey" if c.name == "wheelset_b" else "brown", shade=-0.05)
    rgb = mix(rgb, "COAL", ss(0.52, 0.66, c.nn(0.06, 222, 3)) * 0.75)
    return mix(rgb, "MUD", ss(0.05, 0.0, c.P[..., 1]) * 0.6)


WHEELS = dict(w_side=s_w_side, w_in=s_w_side, w_tread=s_w_tread, w_hub=s_w_hub, w_axle=s_w_axle, w_end=s_w_end, w_rag=s_w_rag, w_box=s_w_box, wedge=s_wedge)
dp.SPECIAL.update(WHEELS)


# ---------------------------------------------------------------- the wheel lathe

dp.TOP["wheel_lathe"] = ["GUARD_GREEN_DARK", "GAS_BOTTLE_GREEN", "GAS_BOTTLE_GREEN", "PAINT_GREEN_FADED"]
dp.SCALE["wheel_lathe"], dp.RUSTED["wheel_lathe"], dp.NUMBER["wheel_lathe"] = 1.5, 0.020, "31"
dp.FOOT["wheel_lathe"] = (0.24, 0.85)                                # down in a pit the damp climbs higher
dp.HANDS["wheel_lathe"] = [(0.58, 1.74, 1.15, 0.24), (0.86, 1.72, 1.15, 0.12), (3.80, 1.66, 1.11, 0.17), (4.10, 1.40, 1.11, 0.20), (1.50, 0.95, 1.23, 0.22), (2.78, 0.95, 1.23, 0.20),
                          (0.66, 2.18, 0.86, 0.17), (3.30, 2.06, 1.12, 0.10), (2.25, 0.52, 1.16, 0.26), (3.98, 1.02, 1.21, 0.20)]
dp.OIL["wheel_lathe"] = [(0.96, 1.08, 1.86, 0.085, 1.50), (0.50, 1.15, 1.72, 0.030, 0.62), (0.68, 1.15, 1.72, 0.024, 0.38), (0.86, 1.15, 1.70, 0.040, 0.90), (0.36, 1.12, 1.10, 0.060, 1.05),
                        (3.64, 1.10, 1.72, 0.070, 1.40), (3.80, 1.11, 1.60, 0.024, 0.50), (4.10, 1.11, 1.38, 0.045, 0.85), (4.28, 1.12, 1.30, 0.035, 0.60), (1.50, 1.22, 0.93, 0.110, 0.50),
                        (2.78, 1.22, 0.93, 0.070, 0.42), (0.20, 0.64, 1.80, 0.110, 1.50), (2.20, 1.16, 0.50, 0.080, 0.42), (3.10, 1.16, 0.50, 0.050, 0.34)]


def front_only(f):
    """Drawn only on the side that looks at the operator."""
    return lambda c, rgb: f(c, rgb, *xy(c)) if c.N[..., 2].mean() > 0.7 and c.h > 0.05 else rgb


@front_only
def d_wl_bed(c, rgb, x, y):
    """The bed's front: two cast windows, lids over them, anchor bolts."""
    left = x.mean() < 2
    if y.mean() > 0.86 or y.mean() < 0.12:
        return rgb
    r = (0.24, 0.27, 0.94, 0.74) if left else (3.68, 0.30, 4.34, 0.72)
    rgb = line_box(rgb, c, x, y, r, 0.008)
    if left:
        rgb = louvres(rgb, c, x, y, (0.36, 0.34, 0.80, 0.54), 7)
    else:                                                             # its lid is gone: a black hole with something in it
        inn = ((x > r[0]) & (x < r[2]) & (y > r[1]) & (y < r[3])).astype(float)
        dark = ramp(0.3 + 0.7 * (c.mid - 0.5), ["NEAR_BLACK", "COAL", "GUARD_BOOTS"])
        dark = mix(dark, "STEEL_DARK", ((np.abs(y - 0.40 - 0.1 * (x - 4.0)) < 0.018) | (np.hypot(x - 3.95, y - 0.52) < 0.075)) * 0.6)
        rgb = rgb * (1 - inn[..., None]) + dark * inn[..., None]
    return bolts(rgb, c, x, y, [(q, h) for q in (r[0] - 0.06, (r[0] + r[2]) / 2, r[2] + 0.055) for h in (r[1] - 0.05, r[3] + 0.05)], 0.016, 0.65)


@front_only
def d_wl_apron(c, rgb, x, y):
    for q in (1.70, 2.34, 2.95):
        rgb = mix(rgb, "COAL", (np.abs(x - q) < 0.007) * 0.8)
        rgb = mix(rgb, "TILE_GREEN_GREY", (np.abs(x - q - 0.013) < 0.006) * (c.fine > 0.45) * 0.4)
    m = words(x, y, "НЕ ЛЕЗТЬ", (2.40, 0.38), 0.062, 0.019, 11, 0.03)
    rgb = worn_paint(c, rgb, m, 0.52)
    return bolts(rgb, c, x, y, [(q + d, h) for q in (1.70, 2.34, 2.95) for d in (-0.06, 0.07) for h in (0.08, 0.45)], 0.014, 0.7)


def d_wl_beam(c, rgb):
    """The beam the tool posts run on: scraped bright on top where they went, black elsewhere."""
    if c.N[..., 1].mean() > 0.6:
        return dp.SPECIAL["way"](c)
    if c.N[..., 1].mean() < -0.6 or c.N[..., 2].mean() < 0.5:
        return mix(rgb, "COAL", ss(0.3, 0.6, c.mid) * 0.7)
    x, y = xy(c)
    if c.P[..., 2].mean() < 0.6:                                      # the far one, behind the wheels: everything they threw off
        return mix(rgb, "COAL", (0.55 * ss(1.0, 0.15, np.abs(x - 2.1)) + 1.1 * (c.nn(0.14, 243, 3) - 0.5) + 0.35 * ss(0.8, 0.5, y) > 0.42) * 0.85)
    tick = (((x - 1.15) / 0.05) % 1.0 < 0.14) & (y > 0.915 - 0.014 * (np.floor((x - 1.15) / 0.05) % 5 == 0))
    return mix(rgb, "SILICATE", tick * (c.nn(0.06, 231) < 0.58) * 0.75)


@front_only
def d_wl_head(c, rgb, x, y):
    if x.mean() < 2:
        rgb = line_box(rgb, c, x, y, (0.38, 1.02, 0.94, 1.52), 0.007)
        rgb = worn_paint(c, rgb, words(x, y, "31", (0.44, 1.46), 0.085, 0.024, 3), 0.55)
        rgb = plate(rgb, c, x, y, (0.70, 1.33, 0.89, 1.46), 6, 91)
        rgb = plate(rgb, c, x, y, (0.42, 1.80, 0.76, 1.87), 2, 92, True)
        glass, hinge = (0.40, 1.60), [(0.36, 1.12), (0.36, 1.42), (0.96, 1.27)]
    else:
        rgb = line_box(rgb, c, x, y, (3.94, 1.14, 4.29, 1.66), 0.007)
        rgb = plate(rgb, c, x, y, (3.70, 1.30, 3.88, 1.42), 5, 93)
        rgb = worn_paint(c, rgb, words(x, y, "МАСЛО", (3.71, 1.23), 0.034, 0.012, 8), 0.60)
        glass, hinge = (3.72, 1.52), [(3.64, 1.12), (4.30, 1.72), (3.64, 1.72)]
    d = np.hypot(x - glass[0], y - glass[1])                          # an oil glass nobody can see through
    rgb = mix(rgb, "COAL", (d < 0.036) * 0.95)
    rgb = mix(rgb, "VARNISH", (d < 0.024) * (y < glass[1] + 0.002) * 0.7)
    rgb = mix(rgb, "LEAD_GREY", (np.abs(d - 0.031) < 0.004) * (c.fine > 0.3) * 0.7)
    return bolts(rgb, c, x, y, hinge, 0.014, 0.7)


def d_wl_cheek(c, rgb):
    z, y = zy(c)
    rgb = mix(rgb, "COAL", (np.abs(c.e - 0.055) < 0.005) * 0.6)
    r = np.hypot(z - 0.65, y - 1.70)
    rgb = mix(rgb, "COAL", ss(0.72, 0.30, r + 0.5 * (c.nn(0.12, 232, 3) - 0.5)) * 0.8)           # thrown off by the plate
    return bolts(rgb, c, z, y, [(q, h) for q in (0.24, 1.04) for h in (1.12, 1.80)], 0.016, 0.7)


def d_wl_cover(c, rgb):
    z, y = zy(c)
    rgb = line_box(rgb, c, z, y, (0.34, 1.10, 0.93, 1.72), 0.008)
    rgb = worn_paint(c, rgb, words(z, y, "РУКИ", (0.41, 1.58), 0.085, 0.022, 6), 0.55)
    return bolts(rgb, c, z, y, [(q, h) for q in (0.30, 0.97) for h in (1.06, 1.42, 1.76)], 0.014, 0.6)


def d_wl_top(c, rgb):
    """The top, seen from the aisle and the gallery: seams of its covers, oil that stands round the bearings, rust where drips land."""
    x, z = c.P[..., 0], c.P[..., 2]
    ends = (1.00, 3.60)
    for q in (0.58, 3.98):
        rgb = mix(rgb, "COAL", (np.abs(x - q) < 0.006) * 0.8)
    near = np.minimum(np.abs(x - ends[0]), np.abs(x - ends[1]))
    rgb = mix(rgb, "COAL", (ss(0.34, 0.02, near) + 0.9 * (c.nn(0.13, 233, 3) - 0.5) > 0.52) * 0.82)
    drip = c.nn(0.17, 234, 3)
    rgb = mix(rgb, "RUST", (drip > 0.62) * (c.fine > 0.25) * 0.6)
    rgb = mix(rgb, "GUARD_BOOTS", (np.abs(drip - 0.62) < 0.012) * 0.6)
    return bolts(rgb, c, x, z, [(q, h) for q in (0.38, 0.52, 0.64, 0.94, 3.66, 3.92, 4.04, 4.28) for h in (0.42, 0.90)], 0.015, 0.0)


def d_wl_buttons(c, rgb):
    if c.face != "+z":
        return rgb
    for k, (h, col) in enumerate(((0.055, "NEAR_BLACK"), (0.115, "NEAR_BLACK"), (0.175, "GUARD_BATON_GRIP"), (0.245, "OXIDE_RED"))):
        d = np.hypot(c.u - c.w / 2, c.v - h)
        rgb = mix(rgb, "COAL", (d < 0.026) * 0.9)
        rgb = mix(rgb, col, (d < 0.018 + 0.004 * (k == 3)) * (c.fine > 0.12) * 0.95)
    return mix(rgb, "LEAD_GREY", (np.abs(c.e - 0.010) < 0.0025) * (c.fine > 0.4) * 0.5)


def s_wl_plate(c):
    """A faceplate: ground steel gone brown, turning rings, eight T-slots full of black grease, bolt holes."""
    r, a, y, z = polar(c)
    rgb = ground(c, 0.03, 0.50)
    rgb = mix(rgb, "COAL", (spun(c, 0.010, 236, 1.2) > 0.68) * 0.5)
    k = a / (np.pi / 4)
    d = np.abs(np.sin((k - np.round(k)) * np.pi / 4)) * r
    slot = (r > 0.200) & (r < 0.600)
    rgb = mix(rgb, "GUARD_ZIP", slot * (np.abs(d - 0.020) < 0.004) * (c.fine > 0.35) * 0.6)
    rgb = mix(rgb, "NEAR_BLACK", slot * (d < 0.015) * 0.95)
    rgb = mix(rgb, "COAL", ((np.abs(r - 0.160) < 0.005) | (np.abs(r - 0.615) < 0.004)) * 0.8)
    h = np.hypot(r - 0.33, (k - 0.5 - np.round(k - 0.5)) * np.pi / 4 * r)
    rgb = mix(rgb, "NEAR_BLACK", (h < 0.017) * 0.9)
    ray = n3(np.stack([np.cos(a) * 6, np.sin(a) * 6, r * 2.0], -1), 1.0, 237, 3)
    rgb = mix(rgb, "COAL", ss(0.46, 0.64, ray + 0.35 * ss(0.40, 0.12, r)) * 0.75)
    return mix(rgb, "RUST", ss(0.58, 0.72, c.nn(0.12, 238, 3)) * (c.fine > 0.2) * 0.6)


def s_wl_rim(c):
    """Its rim: a band that was once painted in warning bars, knocked bright along the edges."""
    r, a, y, z = polar(c)
    rgb = ground(c, -0.05, 0.50)
    bar = ((a * 10 / np.pi + (c.P[..., 0] % 1.0) * 3) % 1.0 < 0.5) * (c.nn(0.09, 239, 3) < 0.50)
    rgb = mix(rgb, "WHITEWASH_DARK", bar * 0.75)
    rgb = mix(rgb, "COAL", ss(0.46, 0.62, c.nn(0.10, 240, 3)) * 0.75)
    return mix(rgb, "GUARD_ZIP", ss(0.016, 0.006, np.minimum(c.v, c.h - c.v)) * (c.fine > 0.35) * 0.6)


def s_wl_dog(c):
    rgb = ground(c, -0.06, 0.52)
    if abs(c.N[..., 0].mean()) > 0.8:
        d = np.abs(c.u - c.w / 2) if c.h > c.w else np.abs(c.v - c.h / 2)
        rgb = mix(rgb, "NEAR_BLACK", (d < 0.013) * 0.8)
        long = np.minimum(c.u, c.w - c.u) if c.w > c.h else np.minimum(c.v, c.h - c.v)
        q = np.hypot(d, long - 0.045)                                 # its two bolts
        rgb = mix(rgb, "COAL", (q < 0.034) * 0.9)
        rgb = mix(rgb, ramp(c.spot, ["GUARD_LENS_OFF", "LEAD_GREY"]), (q < 0.024) * 0.9)
    return mix(rgb, "COAL", ss(0.42, 0.60, c.nn(0.06, 241, 3)) * 0.75)


def s_wl_oil(c):
    """Oil on the floor of the pit: black in the middle, a brown edge of dust that soaked it up."""
    c.tag = "curl"                                                    # no dust or rust on top: settle() passes loose chips by
    t = 0.30 + 0.8 * (c.mid - 0.5) + 0.25 * (c.fine - 0.5)
    rgb = ramp(t, ["NEAR_BLACK", "NEAR_BLACK", "COAL", "GUARD_HAT_TOP"])
    glint = (c.nn(0.011, 242, 1) > 0.80) * (c.mid > 0.45)
    rgb = mix(rgb, ramp(c.fine, ["GUARD_LENS_OFF", "RUST"]), glint * 0.6)
    return mix(rgb, ramp(c.spot, ["COAL", "MUD", "CINDER"]), ss(0.075, 0.02, c.e + 0.06 * (c.spot - 0.5)) * 0.9)


dp.DETAIL.update(wl_bed=d_wl_bed, wl_apron=d_wl_apron, wl_beam=d_wl_beam, wl_head=d_wl_head, wl_cheek=d_wl_cheek, wl_cover=d_wl_cover, wl_top=d_wl_top, wl_lid=d_wl_top,
                 wl_brow=lambda c, rgb: bolts(rgb, c, c.P[..., 0], c.P[..., 1], [(q, float(c.P[..., 1].mean())) for q in (0.40, 0.92, 3.68, 4.26)], 0.015, 0.6), wl_buttons=d_wl_buttons)
dp.SPECIAL.update(wl_way=dp.s_way, wl_plate=s_wl_plate, wl_rim=s_wl_rim, wl_dog=s_wl_dog, wl_oil=s_wl_oil)
dp.CARRIAGE["wheel_lathe"] = 1.95


# ---------------------------------------------------------------- the wheel press

dp.TOP["wheel_press"] = ["OIL_GREEN_DARK", "GRASS_DARK", "GUARD_GREEN_DARK", "GAS_BOTTLE_GREEN", "PAINT_GREEN_FADED"]
dp.UNDER["wheel_press"] = dp.UNDER["press"]
dp.SCALE["wheel_press"], dp.RUSTED["wheel_press"] = 1.4, 0.035
dp.FOOT["wheel_press"] = (0.22, 0.60)
dp.HANDS["wheel_press"] = [(1.16, 1.05, 1.22, 0.22), (1.76, 0.90, 1.25, 0.16), (4.19, 1.20, 1.22, 0.24), (0.66, 0.72, 1.12, 0.12), (0.40, 0.55, 1.12, 0.14), (2.14, 1.10, 1.01, 0.20),
                          (2.14, 1.80, 1.20, 0.12), (4.40, 1.30, 0.80, 0.24)]
dp.OIL["wheel_press"] = [(1.05, 1.22, 1.78, 0.034, 1.05), (1.34, 0.65, 0.86, 0.170, 0.80), (0.92, 1.00, 1.05, 0.100, 0.60), (0.32, 0.95, 1.00, 0.070, 0.42), (0.66, 1.12, 0.56, 0.060, 0.46),
                        (0.40, 1.12, 0.56, 0.035, 0.30), (0.98, 0.17, 1.78, 0.050, 1.10), (4.40, 1.13, 1.76, 0.050, 0.95), (4.40, 0.30, 1.76, 0.040, 1.10), (4.355, 1.22, 1.78, 0.026, 0.95),
                        (1.75, 1.26, 0.86, 0.060, 0.70), (0.08, 0.66, 1.00, 0.120, 0.60)]


@front_only
def d_wp_post(c, rgb, x, y):
    """The edge of an upright, towards the aisle: what it can press, a plate, the seams of the casting."""
    if c.P[..., 2].mean() < 1.2 or c.h < 0.5:
        return rgb
    mid = 1.16 if x.mean() < 2 else 4.19
    if mid > 2:
        rgb = worn_paint(c, rgb, words(x, y, "300 Т", (mid - 0.165, 1.44), 0.058, 0.018, 21, 0.03), 0.57, k=0.9)
        rgb = plate(rgb, c, x, y, (mid - 0.11, 1.08, mid + 0.11, 1.22), 5, 95)
    else:
        rgb = plate(rgb, c, x, y, (mid - 0.12, 1.36, mid + 0.10, 1.50), 6, 96)
        rgb = line_box(rgb, c, x, y, (mid - 0.12, 0.36, mid + 0.12, 0.74), 0.007)
    rgb = mix(rgb, "COAL", (np.abs(y - 0.92) < 0.006) * 0.6)
    return bolts(rgb, c, x, y, [(mid + s * 0.145, h) for s in (-1, 1) for h in (0.30, 0.98, 1.66)], 0.016, 0.7)


def d_wp_side(c, rgb):
    """The broad face of an upright: a rib round it, oil from the gland; on the outside of the right one the big stencil."""
    z, y = zy(c)
    x = c.P[..., 0].mean()
    rgb = mix(rgb, "COAL", (np.abs(c.e - 0.085) < 0.006) * 0.7)
    rgb = mix(rgb, "TILE_GREEN_GREY", (np.abs(c.e - 0.098) < 0.006) * (c.fine > 0.45) * 0.4)
    if x > 4.3:
        rgb = worn_paint(c, rgb, words(1.3 - z, y, "300 Т", (0.29, 1.50), 0.120, 0.034, 22, 0.03), 0.57, k=0.9)
        rgb = line_box(rgb, c, z, y, (0.38, 0.52, 0.92, 1.02), 0.008)
        rgb = bolts(rgb, c, z, y, [(0.34, 0.48), (0.96, 0.48), (0.96, 1.06), (0.34, 1.06)], 0.015, 0.8)
    r = np.hypot(z - 0.65, y - 1.10)
    if 1.2 < x < 2:
        rgb = mix(rgb, "COAL", (ss(0.55, 0.27, r) + 0.8 * (c.nn(0.10, 251, 3) - 0.5) > 0.50) * 0.8)
    return rgb


def d_wp_top(c, rgb):
    if c.N[..., 1].mean() < 0.9:
        return rgb
    x, z = c.P[..., 0], c.P[..., 2]
    mid = 1.16 if x.mean() < 2 else 4.19
    d = np.hypot(x - mid, z - 0.65)
    rgb = mix(rgb, "NEAR_BLACK", (d < 0.030) * 0.9)                   # the hole for a lifting eye
    pool = c.nn(0.15, 252, 3)
    rgb = mix(rgb, "RUST", (pool > 0.58) * (c.fine > 0.25) * 0.65)
    return mix(rgb, "COAL", (np.abs(pool - 0.58) < 0.015) * 0.6)


def d_wp_cyl(c, rgb):
    """The cylinder: flanges with their bolts, a casting seam, a data plate at the front."""
    r, a, y, z = polar(c)
    x = c.P[..., 0]
    for q in (0.32, 0.86):
        rgb = mix(rgb, "COAL", (np.abs(x - q - (0.012 if q < 0.5 else -0.012)) < 0.010) * 0.8)
    b = np.hypot(np.where(x < 0.6, x - 0.26, x - 0.92), ((a / (np.pi / 6)) % 1.0 - 0.5) * np.pi / 6 * r)
    rgb = mix(rgb, "COAL", (b < 0.028) * 0.85)
    rgb = mix(rgb, "GUARD_LENS_OFF", (b < 0.019) * 0.9)
    rgb = mix(rgb, "RUST", ss(0.56, 0.68, c.nn((0.02, 0.4, 0.4), 253, 2)) * (y < 0.2) * (np.abs(x - 0.59) < 0.27) * 0.45)
    front = z > 0.2
    rgb = plate(rgb, c, np.where(front, x, 9.0), y, (0.47, 0.02, 0.69, 0.16), 5, 97)
    return worn_paint(c, rgb, words(np.where(front, x, 9.0), y, "300 Т", (0.42, -0.06), 0.052, 0.017, 23, 0.03) * front, 0.50)


def s_wp_cap(c):
    r, a, y, z = polar(c)
    rgb = dp.oil(c, painted(c))
    rgb = mix(rgb, "COAL", ((np.abs(r - 0.225) < 0.005) | (np.abs(r - 0.140) < 0.006)) * 0.8)
    b = np.hypot(r - 0.29, ((a / (np.pi / 5)) % 1.0 - 0.5) * np.pi / 5 * 0.29)
    rgb = mix(rgb, "COAL", (b < 0.030) * 0.85)
    rgb = mix(rgb, "GUARD_LENS_OFF", (b < 0.020) * 0.9)
    run = (np.abs(z + 0.02 + 0.05 * (c.mid - 0.5)) < 0.075) * (y < -0.02)
    return mix(rgb, "COAL", run * 0.8)


def s_wp_bar(c):
    """A tie bar: grey steel under old grease, dust stuck on top, a clean stretch where the yoke was dragged."""
    x = c.P[..., 0]
    rgb = ground(c, -0.02, 0.50)
    slid = ss(0.62, 0.40, np.abs(x - 2.28)) * (c.nn((0.5, 0.012, 0.012), 254) > 0.45)
    rgb = mix(rgb, "GUARD_ZIP", slid * 0.55)
    return mix(rgb, "COAL", ss(0.44, 0.60, c.nn((0.30, 0.07, 0.07), 255, 3)) * (1 - 0.7 * slid) * 0.75)


def s_wp_nut(c):
    rgb = brown(c, -0.05)
    rgb = mix(rgb, "COAL", ss(0.42, 0.60, c.nn(0.07, 256, 3)) * 0.8)
    return mix(rgb, "LEAD_GREY", ss(0.014, 0.004, np.minimum(c.v, c.h - c.v)) * (c.fine > 0.4) * 0.6) if c.face == "skin" else rgb


def s_wp_ram(c):
    """The ram: the one bright thing on it, wiped by its seal; spots of rust and a ring of old oil since."""
    x = c.P[..., 0]
    t = 0.66 + 0.30 * (c.mid - 0.5) + 0.35 * (c.nn((0.4, 0.010, 0.010), 257) - 0.5) + 0.15 * (c.fine - 0.5)
    rgb = ramp(t, ["GUARD_LENS_OFF", "LEAD_GREY", "GUARD_ZIP", "GUARD_ZIP", "GUARD_CUFF_STEEL"])
    spots = 0.6 * c.nn(0.055, 258, 3) + 0.4 * c.spot
    rgb = mix(rgb, "RUST", (spots > 0.64) * (c.fine > 0.15) * 0.8)
    rgb = mix(rgb, "GUARD_BOOTS", (spots > 0.72) * 0.7)
    rgb = mix(rgb, "NEAR_BLACK", ss(1.470, 1.435, x + 0.03 * (c.mid - 0.5)) * 0.85)
    return mix(rgb, "COAL", ss(0.50, 0.66, c.nn(0.08, 259, 2)) * (c.N[..., 1] < -0.2) * 0.7)


def s_wp_gland(c):
    rgb = dp.s_oily(c)
    if c.face == "skin":
        return rgb
    r, a, y, z = polar(c)
    b = np.hypot(r - 0.215, ((a / (np.pi / 4)) % 1.0 - 0.5) * np.pi / 4 * 0.215)
    rgb = mix(rgb, "NEAR_BLACK", (b < 0.027) * 0.8)
    return mix(rgb, "LEAD_GREY", (b < 0.018) * (c.fine > 0.2) * 0.8)


def s_wp_yoke(c):
    """Thick flame-cut plate: ripples along its edges, a brown skin, bright where wheels were dragged over it."""
    rgb = mix(brown(c, -0.04), "COAL", ss(0.44, 0.60, c.nn(0.12, 260, 3)) * 0.75)
    rgb = mix(rgb, "STEEL_DARK", ss(0.50, 0.62, c.nn(0.20, 261, 2)) * 0.6)
    if min(c.w, c.h) < 0.12:
        s = c.v if c.h > c.w else c.u
        rgb = mix(rgb, "NEAR_BLACK", ((s / 0.013) % 1.0 < 0.35) * (c.mid > 0.4) * 0.5)
    return mix(rgb, "GUARD_ZIP", (c.nn((0.05, 0.012, 0.25), 262) > 0.76) * (c.fine > 0.35) * 0.5)


@front_only
def d_wp_tank(c, rgb, x, y):
    rgb = line_box(rgb, c, x, y, (0.16, 0.13, 0.52, 0.48), 0.007)
    rgb = bolts(rgb, c, x, y, [(q, h) for q in (0.19, 0.34, 0.49) for h in (0.16, 0.45)], 0.012, 0.7)
    g = (np.abs(x - 0.80) < 0.020) & (y > 0.18) & (y < 0.47)          # its level glass, empty but for a black inch
    rgb = mix(rgb, "COAL", (np.abs(x - 0.80) < 0.032) * (y > 0.16) * (y < 0.49) * 0.85)
    rgb = mix(rgb, ramp(0.5 + c.mid - 0.5, ["CINDER", "SILICATE_DARK"]), g * (y > 0.225) * 0.85)
    return worn_paint(c, rgb, words(x, y, "МАСЛО", (0.545, 0.36), 0.032, 0.011, 24), 0.58)


@front_only
def d_wp_pump(c, rgb, x, y):
    d = np.hypot(x - 0.655, y - 0.675)
    rgb = mix(rgb, "COAL", ((np.abs(d - 0.070) < 0.005) | (d < 0.018)) * 0.85)
    return bolts(rgb, c, x, y, [(0.655 + s * 0.080, 0.675 + t * 0.085) for s in (-1, 1) for t in (-1, 1)], 0.012, 0.9)


def s_wp_pipe(c):
    rgb = mix(brown(c, -0.02), "COAL", ss(0.40, 0.58, c.nn(0.07, 263, 3)) * 0.8)
    for q in (0.10, 0.52, 0.90):                                      # unions
        rgb = mix(rgb, "LEAD_GREY", (np.abs(c.v - q * c.h) < 0.016) * (c.fine > 0.2) * 0.7)
        rgb = mix(rgb, "NEAR_BLACK", (np.abs(np.abs(c.v - q * c.h) - 0.019) < 0.004) * 0.8)
    return rgb


def s_wp_gauge(c):
    """A dead gauge: a yellowed face, marks round it, half its glass left as a grey film, the needle hanging off its pin."""
    x, y = c.w / 2 - c.u, c.v - c.h / 2                              # a lid's picture starts at the bottom of the tube
    r, a = np.hypot(x, y), np.arctan2(y, x)
    rgb = ramp(0.55 + 0.7 * (c.mid - 0.5) + 0.2 * (c.fine - 0.5), ["CINDER", "SILICATE_DARK", "WHITEWASH_DARK", "WHITEWASH_DARK"])
    k = (a + np.pi / 4) / (np.pi / 12)
    on = np.abs(((np.degrees(a) - 90) + 180) % 360 - 180) < 136
    rgb = mix(rgb, "NEAR_BLACK", on * (np.abs(k - np.round(k)) * np.pi / 12 * r < 0.0036) * (r > 0.066 - 0.012 * (np.round(k) % 3 == 0)) * (r < 0.088) * 0.9)
    rgb = mix(rgb, "OXIDE_RED", (np.abs(a + 0.35) < 0.30) * (np.abs(r - 0.093) < 0.005) * 0.8)
    rgb = mix(rgb, "NEAR_BLACK", (seg(x, y, [(0.0, 0.0), (-0.018, -0.070)]) < 0.0045) * 0.95)
    rgb = mix(rgb, "COAL", ((r < 0.011) | (r > 0.102)) * 0.9)
    film = (y - 0.5 * x + 0.02 * np.sin(x * 90) > 0.012).astype(float)
    rgb = mix(rgb, "CINDER", film * 0.45)
    rgb = mix(rgb, "SILICATE_LIGHT", (np.abs(y - 0.5 * x + 0.02 * np.sin(x * 90) - 0.012) < 0.0035) * (r < 0.10) * 0.7)
    return mix(rgb, "RUST", ss(0.55, 0.70, c.nn(0.03, 264, 3) + 0.3 * ss(0.07, 0.11, r)) * 0.6)


def d_wp_valve(c, rgb):
    if c.N[..., 2].mean() < 0.7:
        return rgb
    x, y = xy(c)
    rgb = bolts(rgb, c, x, y, [(1.62, 0.79), (1.88, 0.79), (1.62, 0.93), (1.88, 0.93)], 0.011, 0.8)
    return plate(rgb, c, x, y, (1.68, 0.83, 1.82, 0.90), 2, 98, True)


dp.DETAIL.update(wp_post=d_wp_post, wp_side=d_wp_side, wp_top=d_wp_top, wp_cyl=d_wp_cyl, wp_tank=d_wp_tank, wp_pump=d_wp_pump, wp_valve=d_wp_valve)
dp.SPECIAL.update(wp_cap=s_wp_cap, wp_bar=s_wp_bar, wp_nut=s_wp_nut, wp_ram=s_wp_ram, wp_gland=s_wp_gland, wp_yoke=s_wp_yoke, wp_pipe=s_wp_pipe, wp_gauge=s_wp_gauge)


def machine(c, tag, name, rim=None, **o):
    """The set's painter, told how big a wheel this face belongs to."""
    c.outline_r = rim
    return dp.machine(c, tag, name, **o)


kit.MATS["machine"] = machine
