"""Paint for the kitchen and the baths of the works canteen (#1280), set "canteen_kitchen" of bake_depot_props.py.

A kitchen that fed three hundred a day and was last scrubbed years ago: fat cooked brown near the fire, enamel chipped to iron at every
edge, lime and rust under every drip, tiles with black joints and a few lost. Colours: palette names only.
"""
import numpy as np
import cellar_props_kit as kit
from cellar_props_kit import mix, ramp, ss
from depot_heat_paint import brown

GREASE = "MUD WOOD_DARK WOOD VARNISH".split()


def tile(c, own=0, bite=None, **_):
    """The same 15 cm tiles as on the walls, gone grey; every one a little other, joints dark low down, some cracked, some fallen off the mortar."""
    P, s = c.P, 0.15
    y = P[..., 1]
    a = P[..., 0] + 0.053 if np.abs(c.N[..., 2]).mean() > 0.5 else P[..., 2] + 0.007 if np.abs(c.N[..., 0]).mean() > 0.5 else P[..., 0] + 0.053
    b = P[..., 2] + 0.007 if np.abs(c.N[..., 1]).mean() > 0.5 else y
    i, j = np.floor(a / s), np.floor(b / s)
    u, v = a - i * s, b - j * s
    e = np.minimum(np.minimum(u, s - u), np.minimum(v, s - v))
    tag = np.full_like(i, {"+x": 1, "-x": 2, "+z": 3, "-z": 4}.get(c.face, 5))
    rnd = lambda q: kit._hash(i, j, tag, 300 + own * 11 + q)
    big, mid, small = c.n(0.40, 31, 3), c.n(0.07, 32, 3), c.n(0.02, 33, 2)
    rgb = ramp(0.60 + 0.16 * (rnd(0) - 0.5) + 0.35 * (big - 0.5) + 0.12 * (mid - 0.5) + 0.08 * (c.fine - 0.5), "MORTAR_GREY CONCRETE SILICATE_DARK WHITEWASH_DARK SILICATE".split())
    rgb = mix(rgb, "TILE_GREEN_GREY", (rnd(1) > 0.90) * 0.55)       # a few from another batch
    rgb = mix(rgb, "MORTAR_GREY", ss(0.60, 0.74, c.n((0.05, 0.5, 0.05), 34, 2)) * 0.45)           # soap and lime running down
    lost = rnd(2) + 0.35 * (big - 0.5) - 0.16 * ss(0.35, 0.05, y)
    gone = lost < 0.04
    if bite is not None:                                           # round the knocked-off corner they went all together
        gone = gone | (np.hypot((P[..., 2] - bite[0]) * 0.9, y - bite[1]) < 0.13 + 0.10 * (rnd(3) - 0.5))
    crack = (rnd(4) > 0.90) & (np.abs((u - s / 2) * np.cos(rnd(5) * 6.3) + (v - s / 2) * np.sin(rnd(5) * 6.3) + 0.016 * (mid - 0.5)) < 0.0035)
    rgb = mix(rgb, "MUD", crack * 0.8)
    under = ramp(0.45 + 0.6 * (mid - 0.5) + 0.4 * (small - 0.5) + 0.15 * (c.fine - 0.5), "MORTAR_DARK MORTAR_GREY CONCRETE SILICATE_DARK".split())
    under = mix(under, "BRICK_SOOT", (c.n(0.10, 35, 2) > 0.62) * 0.5)
    rgb = np.where(gone[..., None], under, rgb)
    rgb = mix(rgb, "COAL", (gone & ((v > s - 0.012) | (u < 0.008))) * 0.7)
    joint = e < 0.0052
    rgb = mix(rgb, ramp(0.5 * mid + 0.5 * ss(0.1, 1.0, y), ["MUD", "MORTAR_DARK", "MORTAR_GREY"]), (joint & ~gone) * 0.75)
    return mix(rgb, "WOOD", ss(0.28, 0.0, y + 0.16 * (mid - 0.5)) * 0.35)


def enamel(c, drain=None, potatoes=False, rim_dark=False, **_):
    """White enamel: yellowed, chipped black with a rust rim at edges, a brown beard to the drain."""
    big, mid, small = c.n(0.25, 41, 3), c.n(0.06, 42, 3), c.n(0.018, 43, 2)
    if potatoes and c.face.startswith("cap"):
        return ramp(mid, ["NEAR_BLACK", "TAR", "MUD"])
    rgb = ramp(0.60 + 0.45 * (big - 0.5) + 0.15 * (mid - 0.5) + 0.10 * (c.fine - 0.5), "WALLPAPER_DARK SILICATE_DARK WHITEWASH_DARK SILICATE SILICATE_LIGHT".split())
    hold = 0.42 * mid + 0.24 * small + 0.34 * big - 0.05 + 0.24 * ss(0.030, 0.0, c.edge + 0.02 * (mid - 0.5))     # it goes where pans knock: edges, and a few big wounds
    if drain is not None:
        d = np.hypot(c.P[..., 0] - drain[0], c.P[..., 2] - drain[1])
        flat = c.N[..., 1] > 0.5
        rgb = mix(rgb, "WOOD", ss(0.30, 0.02, d + 0.12 * (mid - 0.5)) * 0.65 * flat)
        rgb = mix(rgb, "RUST", ss(0.030, 0.0, np.abs(c.P[..., 0] - drain[0] - 0.02) + 0.03 * (mid - 0.5)) * (c.P[..., 2] < drain[1]) * 0.75)
        rgb = mix(rgb, "NEAR_BLACK", (flat & (d < 0.032)) * 0.95)
        rgb = mix(rgb, "LEAD_GREY", (flat & (np.abs(d - 0.034) < 0.004)) * 0.7)
    if rim_dark:                                                   # the blue-black rim of an enamel bucket
        rgb = mix(rgb, "GUARD_OLD_COAT_DARK", (c.v < 0.016) * 0.95)
    rgb = mix(rgb, "VARNISH", ((hold > 0.60) & (hold <= 0.66)) * 0.55)
    rgb = np.where((hold > 0.66)[..., None], mix(brown(c), "NEAR_BLACK", (hold > 0.72) * 0.75), rgb)
    return mix(rgb, "WOOD", ss(0.62, 0.76, c.n((0.02, 0.4, 0.02), 44, 2)) * (np.abs(c.N[..., 1]) < 0.5) * 0.45)


def range_front(c, **_):
    """Front of the range: three oven doors, the row of switches over them, fat run down and cooked on."""
    rgb = enamel(c)
    mid, small = c.n(0.07, 52, 3), c.n(0.02, 53, 2)
    for k in range(3):
        m = c.w / 2 + (k - 1) * 0.77
        a, b, t, d = m - 0.33, m + 0.33, 0.115, c.h - 0.06
        seam = ((np.abs(c.u - a) < 0.005) | (np.abs(c.u - b) < 0.005)) & (c.v > t) & (c.v < d) | ((np.abs(c.v - t) < 0.005) | (np.abs(c.v - d) < 0.005)) & (c.u > a) & (c.u < b)
        rgb = mix(rgb, "NEAR_BLACK", seam * 0.9)
        inside = (c.u > a) & (c.u < b) & (c.v > t) & (c.v < d)
        rim = np.minimum(np.minimum(c.u - a, b - c.u), np.minimum(c.v - t, d - c.v))
        rgb = mix(rgb, ramp(0.5 + mid - 0.5, GREASE), inside * ss(0.14, 0.0, rim + 0.16 * (mid - 0.5)) * (0.75 if k != 1 else 0.5))
        for q in (-0.15, 0.15):                                    # two switches a door, one knob lost
            r = np.hypot(c.u - m - q, c.v - 0.055)
            lost = k == 2 and q > 0
            rgb = mix(rgb, "MUD", ss(0.055, 0.03, r + 0.02 * (small - 0.5)) * 0.45)
            rgb = mix(rgb, "NEAR_BLACK" if not lost else "RUST", (r < (0.024 if not lost else 0.010)) * 0.92)
            rgb = mix(rgb, "SILICATE_LIGHT", (np.abs(c.u - m - q) < 0.0035) & (c.v < 0.055) & (r < 0.022) & (not lost))
    run = ss(0.58, 0.72, c.n((0.022, 0.5, 0.022), 54, 2)) * ss(0.55, 0.0, c.v)
    rgb = mix(rgb, "WOOD_DARK", run * 0.7)
    return mix(rgb, "SOOT", ss(0.10, 0.0, c.h - c.v + 0.06 * (mid - 0.5)) * 0.6)


def cast(c, plates=0, pan=False, grate=False, rose=False, bare=False, **_):
    """Black iron: grey where it is rubbed, brown where it rusts. plates: a cooker's top; grate: a floor drain; rose: a shower's."""
    big, mid, small = c.n(0.20, 61, 3), c.n(0.05, 62, 3), c.n(0.014, 63, 2)
    names = "STEEL_DARK MORTAR_DARK LEAD_GREY FENCE_GREY" if bare else "NEAR_BLACK COAL CINDER STEEL_DARK"
    rgb = ramp(0.50 + 0.5 * (big - 0.5) + 0.35 * (mid - 0.5) + 0.2 * (c.fine - 0.5), names.split())
    rgb = mix(rgb, "LEAD_GREY", ss(0.008, 0.0, c.edge) * (small > 0.5) * 0.45)
    rgb = np.where((0.6 * mid + 0.4 * small > 0.63)[..., None], brown(c), rgb)
    top = c.face == "+y"
    if plates and top:
        rgb = mix(rgb, "LEAD_GREY", 0.20)
        for k in range(plates):
            m, n, r = (k + 0.5) * c.w / plates, c.h * 0.50, 0.245
            q = np.maximum(np.abs(c.u - m), np.abs(c.v - n) * 1.0)
            rgb = mix(rgb, "NEAR_BLACK", (np.abs(q - r) < 0.008) * 0.95)
            d = np.hypot(c.u - m, c.v - n)
            rgb = mix(rgb, ("RUST", "MORTAR_GREY", "WOOD_DARK", "RUST")[k % 4], (q < r) * ss(0.24, 0.05, d + 0.20 * (mid - 0.5)) * 0.60)
            rgb = mix(rgb, "WOOD_DARK", (q > r) * (q < r + 0.05) * (small > 0.5) * 0.6)
    cap = c.face.startswith("cap")
    if cap:
        d = np.hypot(c.u - c.w / 2, c.v - c.h / 2)
        if grate:
            rgb = ramp(0.5 + 0.8 * (mid - 0.5) + 0.3 * (c.fine - 0.5), ["SOOT", "RUST", "LEAD_GREY"])
            rgb = mix(rgb, "NEAR_BLACK", ((np.abs((c.u / 0.030) % 1 - 0.5) < 0.24) & (d < 0.088) & (np.abs(c.v - c.h / 2) > 0.008)) * 0.97)
            rgb = mix(rgb, "WHITEWASH_DARK", (d > 0.098) * (small > 0.45) * 0.5)
        elif rose:
            ang = np.arctan2(c.v - c.h / 2, c.u - c.w / 2)
            holes = (np.abs(d % 0.018 - 0.009) < 0.004) & (np.abs((ang / 0.52) % 1 - 0.5) < 0.22)
            rgb = mix(mix(rgb, "LEAD_GREY", 0.55), "NEAR_BLACK", holes * 0.9)
            rgb = mix(rgb, "WHITEWASH_DARK", (small > 0.62) * 0.6)
        elif pan:
            rgb = ramp(0.4 + mid - 0.5 + 0.3 * (small - 0.5), ["NEAR_BLACK", "MUD", "WOOD_DARK"])
    return rgb


def vat(c, lid=False, inside=False, **_):
    """A kettle's aluminium: brushed round and round, dented dull, fat and smoke cooked on from below, pale runs of what boiled over."""
    if c.face.startswith("cap") and inside:                        # the bottom of the open one: a brown tide, a skin of something
        d = np.hypot(c.u - c.w / 2, c.v - c.h / 2)
        mid = c.n(0.06, 72, 3)
        rgb = ramp(0.35 + 0.9 * (mid - 0.5) + 0.2 * (c.fine - 0.5), ["NEAR_BLACK", "MUD", "WOOD_DARK", "WOOD"])
        rgb = mix(rgb, "NEAR_BLACK", ss(0.28, 0.40, d) * 0.8)
        return mix(rgb, "LEAD_GREY", (d > 0.425) * 0.8)
    big, mid, small = c.n(0.35, 71, 3), c.n(0.08, 72, 3), c.n(0.02, 73, 2)
    brush = c.n((0.30, 0.004, 0.30), 74, 1)
    rgb = ramp(0.58 + 0.45 * (big - 0.5) + 0.20 * (mid - 0.5) + (0.0 if lid else 0.10) * (brush - 0.5) + 0.10 * (c.fine - 0.5), "CINDER MORTAR_GREY CONCRETE SILICATE_DARK ALUMINIUM".split())
    y = c.P[..., 1]
    if not lid:
        burnt = ss(0.78, 0.34, y + 0.30 * (mid - 0.5) + 0.25 * (big - 0.5))
        rgb = mix(rgb, ramp(0.5 + mid - 0.5 + 0.2 * (c.fine - 0.5), ["SOOT"] + GREASE[:3]), burnt * 0.80)
        run = ss(0.55, 0.70, c.n((0.035, 0.7, 0.035), 75, 2)) * ss(0.5, 1.05, y)
        rgb = mix(rgb, "STRAW", run * 0.50)
        rgb = mix(rgb, "MUD", (np.abs(y - 1.092) < 0.010) * 0.7)
    else:
        rgb = mix(rgb, ramp(mid, GREASE), ss(0.52, 0.72, 0.5 * big + 0.5 * mid) * 0.5)
    return mix(rgb, "MUD", (small > 0.78) * 0.4)


def hood(c, lip=False, splash=False, flue=False, **_):
    """Sheet iron painted grey, a film of fat on it with dust stuck in, thick and brown along the lip, drops hanging from it."""
    big, mid, small = c.n(0.40, 81, 3), c.n(0.08, 82, 3), c.n(0.02, 83, 2)
    rgb = ramp(0.55 + 0.45 * (big - 0.5) + 0.2 * (mid - 0.5) + 0.12 * (c.fine - 0.5), "CINDER MORTAR_DARK MORTAR_GREY TILE_GREEN_GREY".split())
    y = c.P[..., 1]
    low = ss(0.45, 0.0, y - 0.92 + 0.25 * (mid - 0.5)) if splash else ss(0.55, 0.0, y - 1.95 + 0.35 * (mid - 0.5)) if not flue else ss(0.8, 0.0, y - 2.5 + 0.5 * (mid - 0.5))
    rgb = mix(rgb, ramp(0.5 + mid - 0.5 + 0.25 * (c.fine - 0.5), GREASE), low * (0.72 if lip or splash or flue else 0.50))
    run = ss(0.60, 0.72, c.n((0.018, 0.6, 0.05), 84, 2))
    rgb = mix(rgb, "MUD", run * (0.55 if lip or splash else 0.22))
    hold = 0.6 * mid + 0.4 * small + 0.12 * ss(0.012, 0.0, c.edge)
    rgb = np.where((hold > 0.70)[..., None], brown(c), rgb)
    if flue or not lip:                                            # folded seams
        rgb = mix(rgb, "COAL", (np.abs((y + 0.02) % 0.52 - 0.26) < 0.004) * 0.6)
    return rgb


def lime(c, **_):
    """What the water left under a mixer."""
    mid = c.n(0.05, 91, 3)
    return ramp(0.5 + 0.9 * (mid - 0.5) + 0.2 * (c.fine - 0.5), "RUST WOOD DIRT WHITEWASH_DARK SILICATE_LIGHT".split())


def runs(c, rgb):
    """Cut to streaks: rust in the middle, lime round it, dots of it where drops splash at the foot."""
    k = c.o.get("own", 0)
    x, y = c.u - c.w / 2, c.v / c.h
    streak = kit.n3(np.stack([c.u / 0.022, c.v / 0.55, np.full(c.u.shape, 9.0 + 5 * k)], -1), 1.0, 92, 2)
    wide = np.exp(-(x / (0.07 + 0.16 * y)) ** 2)
    on = (streak * 0.62 + 0.38 * wide > 0.62 + 0.10 * y) | ((c.fine > 0.985 - 0.06 * ss(0.75, 1.0, y)) & (wide > 0.35))
    rgb = mix(rgb, "RUST", np.exp(-((x - 0.02) / 0.028) ** 2) * 0.8)
    return rgb, on.astype(float)


def towel(c, rgb):
    """Waffle cloth with two stripes at its hem."""
    up = c.h - c.v
    return mix(rgb, "GUARD_OLD_COAT", ((np.abs(up - 0.05) < 0.008) | (np.abs(up - 0.08) < 0.004)) * 0.6)


def lockers(c, numbers=(1, 2), aside=0, **_):
    """The annex's locker with other numbers and its own rust: four of one picture in a row would show."""
    import copy
    import depot_annex_paint as annex
    import depot_heat_paint as heat
    q = copy.copy(c)
    q.P = c.P + np.array([3.7 * aside, 0.0, 5.3 * aside])
    rgb = heat.steel(q, tones=heat.GREEN, lost=0.07 + 0.02 * aside)
    if c.face != "+z":
        return rgb
    m = c.w / 2 - 0.012
    rgb = mix(rgb, "COAL", ((np.abs(c.u - m) < 0.006) | (np.abs(c.v - 0.04) < 0.005) | (np.abs(c.v - c.h + 0.07) < 0.005)) * 0.95)
    for u0 in (0.10, m + 0.10):
        for v0 in (0.16, c.h - 0.36):
            for i in range(4):
                v = v0 + 0.036 * i
                rgb = mix(rgb, "COAL", c.rect(u0, v, u0 + 0.20, v + 0.013) * 0.95)
                rgb = mix(rgb, "SILICATE", c.rect(u0, v + 0.013, u0 + 0.20, v + 0.020) * 0.5)
    for k, u in enumerate((0.15, m + 0.14)):
        rgb = annex.brushed(c, rgb, c.text(str(numbers[k]), u, 0.40 + 0.01 * k, 0.075, 0.016, 6 + numbers[k], 0.02), "PLASTER", 0.8)
    if aside == 1:                                                 # a name on a strip of plaster
        rgb = mix(rgb, "WALLPAPER", c.rect(0.10, 0.60, 0.31, 0.655, 0.005) * 0.9)
        rgb = mix(rgb, "TAR", c.text("ИВАНОВ", 0.115, 0.610, 0.024, 0.006, 4, 0.04) * 0.8)
    if aside == 2:                                                 # forced once with a bar
        rgb = mix(rgb, "COAL", ss(0.055, 0.01, np.hypot(c.u - m, (c.v - 0.95) * 0.45)) * 0.85)
        rgb = mix(rgb, "LEAD_GREY", ss(0.012, 0.0, np.abs(np.hypot(c.u - m, (c.v - 0.95) * 0.45) - 0.06)) * 0.5)
    return annex.hands(c, annex.hands(c, rgb, m - 0.05, 0.92, 0.16), m + 0.05, 0.98, 0.13)
