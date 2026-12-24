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
        new = ramp(0.68 + 0.5 * (groove - 0.25) + 0.30 * (c.mid - 0.5) + 0.2 * (c.fine - 0.5), ["LEAD_GREY", "GUARD_ZIP", "GUARD_CUFF_STEEL", "GUARD_CUFF_STEEL"])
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


def machine(c, tag, name, rim=None, **o):
    """The set's painter, told how big a wheel this face belongs to."""
    c.outline_r = rim
    return dp.machine(c, tag, name, **o)


kit.MATS["machine"] = machine
