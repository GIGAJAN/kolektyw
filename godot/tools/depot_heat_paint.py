"""Paint for the electric boilers and the wall pipes of depot 6's annex (#945), set "heat" of bake_depot_props.py.

Oil paint over a sheet-metal jacket: chalky green, browned by the damp, chipped round everything people unscrew. Rust only
starts where water sits (seams, bolts, the foot) and runs DOWN from there; lime marks the joints that weep; dust lies on top.
Every stain is laid out over the whole object by c.P (metres on the object, y up from the floor). Colours: palette names only.
"""
import numpy as np
import cellar_props_kit as kit
from cellar_props_kit import mix, ramp, ss
from depot_paint import runs, seg

RUSTS = ["SOOT", "WOOD_DARK", "FLOORBOARDS", "RUST"]
GREEN = ["OIL_GREEN_DARK", "LOCO_GREEN", "OIL_GREEN_LIGHT", "TILE_GREEN_GREY"]
GREY = ["GLASS_DIRTY", "LEAD_GREY", "SILICATE_DARK", "FENCE_GREY"]
BLUE = ["GUARD_OLD_COAT_DARK", "GUARD_OLD_COAT", "GUARD_OLD_COAT", "LEAD_GREY"]
OXIDE = ["BRICK_SOOT", "OXIDE_RED", "OXIDE_RED", "BRICK_DARK"]


SALT = {}                                                          # piece -> number: gives the same shape other stains


def salted(painter):
    """Paints a piece of SALT with its own noise, so a second boiler is not a copy of the first."""
    def paint(c, **o):
        k = SALT.get(c.ch.part["piece"], 0)
        if k:
            plain = c.n
            c.n = lambda cell, seed=0, octaves=2, own=False: plain(cell, seed + k * 997, octaves, own)
        return painter(c, **o)
    return paint


def brown(c, k=0.0):
    return ramp(0.5 + k + 0.8 * (c.n(0.10, 12, 3) - 0.5) + 0.3 * (c.fine - 0.5), RUSTS)


def coat(c, tones, lost, tone=0.0, drip=0.16):
    """Old paint that has let go where `lost` (0..1) says so: a hard ragged edge with a dark lip, rust under it and below it."""
    big, small = c.n(0.42, 11), c.n(0.09, 13, 3)
    rgb = ramp(0.50 + tone + 0.55 * (big - 0.5) + 0.34 * (small - 0.5) + 0.20 * (c.fine - 0.5), tones)
    if tones is GREEN:                                             # chalked: the torch is yellow, a true green would glow in it
        rgb = mix(rgb, "SILICATE_DARK", 0.22 + 0.45 * ss(0.35, 0.75, c.n(0.33, 18, 3)))
    hold = 0.62 * c.n(0.24, 14, 3) + 0.26 * c.n(0.045, 15, 2) + 0.12 * c.fine + lost
    bare = (hold > 0.74).astype(float)
    worn = ((hold > 0.69) & (hold <= 0.74)).astype(float)                                   # the grey undercoat shows first
    if abs(c.N[..., 1]).mean() < 0.6 and drip:
        rgb = mix(rgb, "WOOD_DARK", runs(bare, drip * c.dens * kit.SS, 0.90 + 0.1 * c.n((0.018, 9.0, 0.018), 16)) * 0.55)
    rgb = mix(rgb, "SILICATE_DARK", worn * 0.45)
    rgb = rgb * (1 - bare[..., None]) + brown(c) * bare[..., None]
    lip = np.clip(bare - np.roll(bare, 1, 0), 0, 1)
    return mix(rgb, "GUARD_BOOTS", lip * 0.6)


def bolt(c, rgb, d, lit, size=0.013):
    """A bolt head at distance d: dark seat, dull head, a lit corner."""
    rgb = mix(rgb, "COAL", (d < size * 1.65) * 0.8)
    rgb = mix(rgb, "GUARD_LENS_OFF", (d < size) * 0.95)
    return mix(rgb, "LEAD_GREY", (lit < size * 0.45) * 0.85)


def jacket(c, at, seed=1, number="", tear=None, dents=(), **_):
    """The boiler's jacket and domed top, one picture. at = z of the boiler's middle."""
    x, y, z = c.P[..., 0], c.P[..., 1], c.P[..., 2] - at
    th = np.arctan2(x, z)                                          # 0 = the front, + = the viewer's right
    arc = lambda a: np.abs((th - a + np.pi) % (2 * np.pi) - np.pi) * 0.63
    r = np.random.default_rng(seed)
    small, wide = c.n(0.10, 12, 3), c.n(0.30, 17, 3)
    laps = (1.72, -0.95, -2.6)                                     # where the sheets of the jacket overlap
    lap = np.minimum.reduce([arc(a + 0.012 * np.sin(y * 3)) for a in laps])
    wall = (y < 2.0) & (y > 0.44)
    hoop = np.minimum(np.abs(y - 1.02), np.abs(y - 1.94))
    hatch = np.hypot(x, y - 0.62)
    lost = 0.30 * ss(0.66, 0.36, y + 0.35 * (wide - 0.5)) + 0.13 * ss(0.05, 0.0, lap) * wall + 0.12 * ss(0.05, 0.01, hoop)
    lost = lost + 0.20 * ss(0.36, 0.26, hatch) * (z > 0) + 0.12 * ss(2.05, 2.4, y) + 0.17 * (wide - 0.5)
    lost = lost - 0.02
    rgb = coat(c, GREEN, lost)
    # years of hands: round the valves and the box the paint is rubbed smooth, dark with grease
    for a, h in ((0.72, 1.62), (-0.72, 1.45), (0.1, 1.24)):
        q = ss(0.24, 0.06, np.hypot(arc(a), (y - h) * 0.8) + 0.13 * (small - 0.5))
        rgb = mix(rgb, "TAR", q * (0.25 + 0.35 * c.fine))
    # the jacket itself: laps with rivets, two tightened straps
    rgb = mix(rgb, "COAL", (lap < 0.004) * wall * 0.85)
    rgb = mix(rgb, "TILE_GREEN_GREY", ((lap > 0.004) & (lap < 0.009) & (c.fine > 0.35)) * wall * 0.5)
    k = np.round(y / 0.13) * 0.13
    for a in laps:
        d = np.hypot(arc(a + 0.045), y - k)
        rgb = mix(rgb, "COAL", (d < 0.012) * wall * 0.7)
        rgb = mix(rgb, "LEAD_GREY", (np.hypot(arc(a + 0.045), y - k - 0.003) < 0.006) * wall * 0.8)
    strap = np.abs(y - 1.02 - 0.006 * np.sin(th * 3 + 1))
    rgb = mix(rgb, ramp(0.5 + 0.9 * (small - 0.5) + 0.3 * (c.fine - 0.5), ["TAR", "GUARD_LENS_OFF", "LEAD_GREY"]), (strap < 0.022) * 1.0)
    rgb = mix(rgb, "COAL", ((strap >= 0.022) & (y < 1.02) & (strap < 0.031)) * 0.7)
    # one sheet tore off its rivets on the side of the door: rock wool, and the vessel's rust deep in it
    lap_at, lift, wide_open = tear or (1.72, 0.0, 0.0)
    s = (lap_at - th) * 0.63                                       # from the lap towards the front; the tear is widest at y 1.35
    e = np.maximum(s - wide_open * ss(1.04 + lift, 1.24 + lift, y) * ss(1.78 + lift, 1.36 + lift, y) - 0.10 * (c.n(0.08, 21, 3) - 0.5), -s) + 0.105
    hole = (e < 0.105) & (y > 1.05) & (y < 1.94) & (tear is not None)
    wool = ramp(0.50 + 0.9 * (c.n(0.032, 22) - 0.5) + 0.5 * (c.fine - 0.5), ["SOOT", "WOOL_DARK", "WOOL_DARK", "WOOL"])
    rgb = np.where(hole[..., None], wool, rgb)
    rgb = np.where((e < -0.055 + 0.10 * (small - 0.5))[..., None], brown(c, -0.2), rgb)
    rgb = mix(rgb, "COAL", hole * np.clip(ss(0.082, 0.105, e), 0, 1) * 0.75)
    rgb = mix(rgb, "TILE_GREEN_GREY", ((e >= 0.105) & (e < 0.113)) * (tear is not None) * 0.6)                    # bright bent edge of the sheet
    rgb = mix(rgb, "WOOD_DARK", ss(0.14, 0.02, arc(1.50) + 0.08 * (small - 0.5)) * (y < 1.06) * ss(0.7, 1.15, y) * 0.5)
    for a, h, _ in dents:                                          # knocked in: the paint cracked round it, bare in the fold
        d = np.hypot(arc(a), y - h) + 0.10 * (small - 0.5)
        rgb = mix(rgb, "SOOT", ss(0.20, 0.03, d) * 0.45)
        rgb = np.where(((d < 0.030) | ((np.abs(d - 0.145) < 0.008) & (small > 0.45)))[..., None], brown(c), rgb)
    # rust runs from the bolts of the top joint, each its own length
    for i in range(26):
        a, ln, w = r.uniform(-np.pi, np.pi), r.choice((0.12, 0.25, 0.45, 0.8), p=(0.4, 0.3, 0.2, 0.1)) * r.uniform(0.7, 1.3), r.uniform(0.005, 0.013)
        d = arc(a + 0.02 * np.sin(y * 7 + i))
        rgb = mix(rgb, "FLOORBOARDS" if i % 3 else "WOOD_DARK", (d < w * ss(1.97 - ln, 1.9, y) + 0.002) * (y < 1.97) * (y > 1.97 - ln) * (c.fine > 0.12) * 0.8)
    for a, top, ln in ((-0.29, 1.10, 0.5), (0.20, 1.10, 0.3), (0.42, 1.44, 0.55)):              # from the box and the gauge
        d = arc(a) + 0.01 * (small - 0.5)
        rgb = mix(rgb, "WOOD_DARK", (d < 0.013) * (y < top) * ss(top - ln, top - ln * 0.4, y) * (c.fine > 0.15) * 0.75)
    # lime where the return and the water joint weep
    for a, top, w, ln in ((0.76, 0.46, 0.06, 0.4), (-0.76, 0.92, 0.045, 0.42)):
        w = w * ss(top - ln, top, y + 0.10 * (c.n((0.02, 0.3, 0.02), 26) - 0.5))
        d = arc(a) + 0.07 * (c.n((0.035, 0.25, 0.035), 23, 2) - 0.5)
        m = (d < w) * (y < top)
        rgb = mix(rgb, ramp(c.fine, ["CONCRETE", "WHITEWASH_DARK", "PLASTER"]), m * (small > 0.42) * 0.75)
        rgb = mix(rgb, "WOOD_DARK", ((d > w) & (d < w + 0.014)) * (y < top) * (y > top - ln) * 0.7)
    if number:                                                     # brushed on by hand once, half gone
        u = (1.02 * 0.63, 1.60)
        lay = c.text(number, 0, 0, 0.13, 0.026, 5)                 # u of this skin runs right to left: write, then turn over
        su, sv = int((np.argmin(arc(u[0] / 0.63)[0])) - 0.14 / c.px), int(np.argmin(np.abs(y[:, 0] - 1.80)))
        m = np.roll(np.roll(lay[:, ::-1], su - lay.shape[1] + int(0.28 / c.px), 1), sv, 0)
        rgb = mix(rgb, "PLASTER", m * ss(0.66, 0.5, 0.6 * c.n(0.05, 24, 2) + 0.4 * c.fine) * 0.85)
    # soot and dust from above, thrown by nobody, wiped by nobody
    up = ss(0.25, 0.75, c.N[..., 1])
    rgb = mix(rgb, ramp(0.5 + 0.9 * (small - 0.5) + 0.4 * (c.fine - 0.5), ["SOOT", "MORTAR_DARK", "DIRT"]), up * (0.25 + 0.75 * (c.fine < 0.2 + 0.8 * wide)) * 0.8)
    hang = ss(0.50, 0.75, c.n((0.07, 0.8, 0.07), 25)) * ss(1.2, 1.95, y + 0.3 * (wide - 0.5)) * wall
    return mix(rgb, "SOOT", hang * 0.38)


def sleeve(c, at, cement, axis=0, **_):
    """Where a pipe goes through a wall or a floor: a steel sleeve in a smear of cement. at = a point of the pipe, axis = the way it runs, cement = how far out the cement begins."""
    a, b = [i for i in range(3) if i != axis]
    d = np.hypot(c.P[..., a] - at[a], c.P[..., b] - at[b])
    t = 0.5 + 0.6 * (c.n(0.06, 71, 3) - 0.5) + 0.3 * (c.fine - 0.5)
    rgb = ramp(t, ["CONCRETE_DARK", "SILICATE_DARK", "MORTAR_GREY", "CONCRETE"])
    rgb = mix(rgb, "WOOD_DARK", (c.n(0.05, 72, 2) > 0.55) * (c.P[..., 1] < at[1]) * 0.7)          # the sleeve has rusted into it
    return np.where((d < cement + 0.006 * (c.fine - 0.5))[..., None], brown(c), rgb)


def ring(c, at, bolts=16, rr=0.61, tones=GREEN, axis="y", mid=(0, 0), size=0.013, chips=0.10, **_):
    """A bolted joint: rust in the seam, bolts on every flat face, some of them weeping."""
    x, y, z = c.P[..., 0], c.P[..., 1], c.P[..., 2] - at
    rgb = coat(c, tones, chips + 0.10 * ss(0.012, 0.0, c.edge), -0.05)
    if axis == "y":
        th = np.arctan2(x, z)
        s = np.round(th / (2 * np.pi) * bolts) * 2 * np.pi / bolts
        d = np.hypot((th - s) * rr, (np.hypot(x, z) - rr) if abs(c.N[..., 1]).mean() > 0.5 else 9.0)
        rgb = mix(rgb, "COAL", (np.abs(y - 2.0) < 0.006) * (abs(c.N[..., 1]) < 0.5) * 0.9)
        return bolt(c, rgb, d, d, size)
    px, py = x - mid[0], y - mid[1]                                # a flange that looks at the room
    if abs(c.N[..., 2]).mean() < 0.6:
        return mix(rgb, "SOOT", ss(0.015, 0.0, c.v) * 0.5)
    for i in range(bolts):
        a = 2 * np.pi * (i + 0.5) / bolts
        bx, by = rr * np.sin(a), rr * np.cos(a)
        if i % 3 != 1:
            ln = 0.05 + 0.03 * (i % 4)
            rgb = mix(rgb, "FLOORBOARDS", (np.abs(px - bx) < 0.006) * (py < by) * (py > by - ln) * (c.fine > 0.15) * 0.85)
        if i == bolts // 2 + 2:                                        # one bolt is gone
            rgb = mix(rgb, "COAL", (np.hypot(px - bx, py - by) < size) * 1.0)
            continue
        rgb = bolt(c, rgb, np.hypot(px - bx, py - by), np.hypot(px - bx - 0.004, py - by - 0.004), size)
    rgb = mix(rgb, "COAL", (np.abs(np.hypot(px, py) - rr * 0.70) < 0.004) * 0.7)
    return mix(rgb, "WOOD_DARK", ss(-0.10, -0.24, py + 0.10 * (c.n(0.06, 12, 3) - 0.5)) * 0.6)


def steel(c, tones=None, lost=0.0, foot=None, grip=0.0, joints=(), **_):
    """Pipes, valves, brackets: painted (tones) or bare. joints = world points that weep. grip = how far hands rubbed it bright."""
    if tones is None:
        rgb = brown(c, -0.05)
        rgb = mix(rgb, "GUARD_LENS_OFF", (c.n(0.07, 31, 2) > 0.55) * 0.55)
        rgb = mix(rgb, "LEAD_GREY", ss(0.006, 0.0, c.edge) * (c.fine > 0.5) * 0.6)
    else:
        rgb = coat(c, tones, lost + 0.10 * ss(0.010, 0.0, c.edge) - 0.05 * c.N[..., 1])
    if grip:
        rgb = mix(rgb, ramp(c.fine, ["GUARD_LENS_OFF", "LEAD_GREY", "SILICATE_DARK"]), (0.6 * c.n(0.03, 32) + 0.4 * c.fine < grip) * 0.8)
        rgb = mix(rgb, "TAR", (c.n(0.05, 33) > 0.6) * 0.5)
    for q in joints:
        d = np.linalg.norm(c.P - np.array(q), axis=-1) + 0.05 * (c.n(0.03, 34) - 0.5)
        rgb = mix(rgb, brown(c, -0.1), (d < 0.09) * 0.9)
        rgb = mix(rgb, "WHITEWASH_DARK", ((d > 0.05) & (d < 0.10)) * (c.n(0.03, 35, 2) > 0.56) * (c.fine > 0.3) * 0.45)
    up = ss(0.35, 0.8, c.N[..., 1])
    return mix(rgb, ramp(c.fine, ["SOOT", "MORTAR_DARK", "DIRT"]), up * (c.fine < 0.25 + 0.7 * c.n(0.12, 36, 2)) * 0.7)


def box(c, lid=False, **_):
    """The grey terminal box; on the lid a hand-cut lightning sign, a square lock and the scratches round it."""
    rgb = coat(c, GREY, 0.06 + 0.24 * ss(0.030, 0.0, c.edge + 0.03 * (c.n(0.05, 44) - 0.4)), 0.0, 0.10)
    if lid and c.face == "+z":
        cu, cv, s = c.w * 0.44, c.h * 0.33, 0.070
        tri = [(cu, cv - s), (cu + s, cv + s * 0.62), (cu - s * 0.97, cv + s * 0.76)]
        sign = c.poly(tri)
        keep = 0.65 * c.n(0.05, 41, 3) + 0.35 * c.fine < 0.53
        rgb = mix(rgb, ramp(0.5 + 0.5 * (c.n(0.05, 42) - 0.5) + 0.3 * (c.fine - 0.5), ["WALLPAPER_DARK", "WOOL_DARK", "WALLPAPER_DARK", "WALLPAPER"]), sign * keep * 0.85)
        rgb = mix(rgb, "TAR", c.strokes([tri + tri[:1]], 0.010) * keep * 0.9)
        rgb = mix(rgb, "OXIDE_RED", c.strokes([[(cu + 0.012, cv - 0.045), (cu - 0.018, cv + 0.012), (cu + 0.014, cv + 0.008), (cu - 0.012, cv + 0.048)]], 0.011) * keep)
        lu, lv = c.w * 0.88, c.h * 0.60
        d = np.hypot(c.u - lu, c.v - lv)
        rgb = mix(rgb, "TAR", ss(0.09, 0.03, d + 0.05 * (c.n(0.03, 43) - 0.5)) * 0.55)
        q = np.random.default_rng(7)
        lines = [[(lu + q.uniform(-0.05, 0.03), lv + q.uniform(-0.05, 0.05)) for _ in range(2)] for _ in range(9)]
        rgb = mix(rgb, "SILICATE", c.strokes(lines, 0.003) * (c.fine > 0.35) * 0.7)
        rgb = mix(rgb, "COAL", (np.maximum(np.abs(c.u - lu), np.abs(c.v - lv)) < 0.012) * 1.0)
        for u, v, ln in ((0.07, 0.03, 0.30), (0.10, 0.03, 0.17), (0.29, 0.02, 0.24)):            # rust off the hinge side and the top edge
            rgb = mix(rgb, "WOOD_DARK", (np.abs(c.u - u - 0.012 * (c.n((0.03, 0.12, 0.03), 45) - 0.5)) < 0.007) * (c.v > v) * ss(v + ln, v + ln * 0.5, c.v) * (c.fine > 0.15) * 0.8)
        rgb = mix(rgb, "MORTAR_DARK", ss(0.30, 0.44, c.v + 0.12 * (c.n(0.10, 46, 3) - 0.5)) * 0.5)
    return rgb


def plate(c, **_):
    """The maker's plate: dull tin with stamped lines nobody can read any more."""
    rgb = ramp(0.45 + 0.6 * (c.n(0.07, 51, 3) - 0.5) + 0.25 * (c.fine - 0.5), ["LEAD_GREY", "FENCE_GREY", "CONCRETE", "WHITEWASH_DARK"])
    if c.face != "+z":
        return rgb
    r = np.random.default_rng(c.seed)
    lines, v = [], 0.026
    for row in range(6):
        u = 0.020 if row else 0.06
        while u < c.w - (0.03 if row else 0.06):
            n = r.uniform(0.008, 0.032)
            lines.append([(u, v), (min(u + n, c.w - 0.02), v + r.normal(0, 0.001))])
            u += n + r.uniform(0.006, 0.012)
        v += 0.019 if row else 0.026
    left = 0.6 * c.n(0.04, 52, 2) + 0.4 * c.fine < 0.60
    rgb = mix(rgb, "TAR", c.strokes(lines, 0.007) * left * 0.85)
    rgb = mix(rgb, "TAR", (np.abs(c.edge - 0.009) < 0.002) * left * 0.6)
    for cu in (0.012, c.w - 0.012):
        for cv in (0.012, c.h - 0.012):
            rgb = mix(rgb, "WOOD_DARK", (np.abs(c.u - cu) < 0.006) * (c.v > cv) * (c.v < cv + 0.05) * 0.7)
            rgb = mix(rgb, "COAL", (np.hypot(c.u - cu, c.v - cv) < 0.006) * 1.0)
    brush = c.n(0.05, 53, 3) > 0.66
    return mix(rgb, "LOCO_GREEN", brush * (c.fine > 0.2) * 0.8)                                  # somebody painted over its corner


def plinth(c, wet=(), **_):
    """The concrete step: cast rough, dark with damp, a rusty ring round each foot, lime under what drips."""
    small = c.n(0.09, 61, 3)
    t = 0.45 + 0.5 * (c.n(0.25, 62) - 0.5) + 0.35 * (small - 0.5) + 0.2 * (c.fine - 0.5)
    rgb = ramp(t, ["CINDER", "CONCRETE_DARK", "SILICATE_DARK", "MORTAR_GREY"])
    rgb = mix(rgb, "CONCRETE", ss(0.02, 0.0, c.edge + 0.02 * (small - 0.4)) * 0.45)
    for q, r in wet:
        d = np.hypot(c.P[..., 0] - q[0], c.P[..., 2] - q[1]) + 0.12 * (small - 0.5)
        rgb = mix(rgb, "TAR", ss(r, r * 0.5, d) * 0.6)
        rgb = mix(rgb, "WOOD_DARK", ss(r * 0.75, r * 0.3, d) * 0.6)
        rgb = mix(rgb, "WHITEWASH_DARK", ((np.abs(d - r) < 0.010) & (c.fine > 0.3)) * 0.6)
    return rgb


def enamel(c, tap=None, drain=None, **_):
    """The sink: white enamel gone yellow, knocked off black at the rims, rust under the tap (tap, drain = points)."""
    small = c.n(0.06, 81, 3)
    rgb = ramp(0.55 + 0.6 * (c.n(0.20, 82) - 0.5) + 0.35 * (small - 0.5) + 0.15 * (c.fine - 0.5), ["SILICATE_DARK", "WHITEWASH_DARK", "PLASTER", "WHITEWASH_LIGHT"])
    hold = 0.6 * small + 0.25 * c.fine + 0.34 * ss(0.030, 0.0, c.edge)
    if tap is not None:                                            # what drips runs from under the tap to the drain
        p, a, b = c.P, np.array(tap), np.array(drain)
        t = np.clip(((p - a) @ (b - a)) / ((b - a) @ (b - a)), 0, 1)
        d = np.linalg.norm((p - (a + t[..., None] * (b - a)))[..., [0, 2]], axis=-1) + 0.05 * (small - 0.5)
        rgb = mix(rgb, "WOOD_DARK", ss(0.075, 0.03, d) * 0.65)
        rgb = mix(rgb, "RUST", (d < 0.026) * (c.fine > 0.2) * 0.75)
        rgb = mix(rgb, "COAL", (np.hypot(p[..., 0] - b[0], p[..., 2] - b[2]) < 0.028) * (c.N[..., 1] > 0.5) * 1.0)
    else:
        rgb = mix(rgb, "WOOD_DARK", runs((hold > 0.70).astype(float), 0.16 * c.dens * kit.SS, 0.9 + 0.1 * small) * 0.6)
    rgb = np.where((hold > 0.66)[..., None], brown(c, 0.05), rgb)
    return np.where((hold > 0.71)[..., None], ramp(c.fine, ["COAL", "GUARD_LENS_OFF"]), rgb)


def motor(c, axis_at, **_):
    """The pump's motor: cooling ribs along it are drawn, oil and dust between them. axis_at = (y, z) of its shaft."""
    rgb = coat(c, GREEN, 0.10 + 0.10 * ss(0.012, 0.0, c.edge), -0.06)
    if c.face == "skin":
        a = np.degrees(np.arctan2(c.P[..., 1] - axis_at[0], c.P[..., 2] - axis_at[1])) % 15
        rgb = mix(rgb, "COAL", (a < 6) * 0.72)
        rgb = mix(rgb, "TILE_GREEN_GREY", ((a > 13) & (c.fine > 0.35)) * 0.5)
    else:
        d = np.hypot(c.P[..., 1] - axis_at[0], c.P[..., 2] - axis_at[1])
        rgb = mix(rgb, "COAL", ((d < 0.09) & (np.abs((d * 1000) % 22 - 11) < 5)) * 0.8)          # the slots of the fan's cover
    return mix(rgb, "TAR", (c.n(0.07, 91, 2) > 0.62) * 0.5)
