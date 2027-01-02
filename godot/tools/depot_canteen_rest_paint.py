"""Paint for the rest of the canteen's dining hall (#1280), set "canteen_rest": see depot_canteen_hall_paint.py for the walls, chairs and palms.

Two worlds: everything in the room is twenty years old, except one table, which is clean. Colours: palette names only.
"""
import numpy as np
import cellar_props_kit as kit
from cellar_props_kit import mix, ramp, ss
from depot_canteen_hall_paint import BARE, grain
from depot_heat_paint import brown


def wood(c, ledge=False, **_):
    """Planks painted brown once: the ledge is rubbed to grey wood by trays, sticky rings on it, the paint left at the ends."""
    u, v = (c.v, c.u) if c.ch.grain != "u" else (c.u, c.v)
    g = grain(c, v, u, c.seed % 50)
    big, mid, small = c.n(0.30, 21, 3), c.n(0.07, 22, 3), c.n(0.022, 23, 2)
    rgb = ramp(0.50 + 0.5 * (g - 0.5) + 0.25 * (big - 0.5) + 0.10 * (c.fine - 0.5), "MUD WOOD_DARK WOOD_DARK WOOD WOOD".split())
    worn = 0.45 * big + 0.35 * mid + 0.20 * small + 0.16 * ss(0.014, 0.0, c.edge)
    if ledge:
        worn = worn + 0.24 * ss(1.0, 0.35, np.abs(c.P[..., 0])) * (c.N[..., 1] > 0.5) + 0.10 * (c.face == "+z")
    rgb = mix(rgb, "WOOD", ((worn > 0.60) & (worn <= 0.66)) * 0.6)
    rgb = np.where((worn > 0.66)[..., None], ramp(0.52 + 0.55 * (g - 0.5) + 0.35 * (mid - 0.5) + 0.12 * (c.fine - 0.5), BARE), rgb)
    if ledge and c.face == "+y":
        r = np.random.default_rng(c.seed % 991)
        for i in range(8):
            a, b, k = r.uniform(0, c.w), r.uniform(0, c.h), r.uniform(0.034, 0.05)
            rgb = mix(rgb, ("MUD", "WOOD_DARK")[i % 2], (np.abs(np.hypot(c.u - a, c.v - b) - k) < 0.0045) * (small > 0.4) * 0.6)
        ln = [[(a, b), (a + r.normal(0, 0.05), b + r.uniform(0.03, 0.12))] for a, b in zip(r.uniform(0, c.w, 22), r.uniform(-0.05, c.h, 22))]
        rgb = mix(rgb, "MUD", c.strokes(ln, 0.004) * 0.55)
    return mix(rgb, "MUD", ss(0.010, 0.0, c.edge + 0.008 * (small - 0.4)) * 0.35)


LINES = (("ЩИ", "12"), ("КАША", "9"), ("КОТЛЕТА", ""), ("ЧАЙ", "3"))


def menu(c, **_):
    big, mid, small = c.n(0.35, 21, 3), c.n(0.08, 22, 3), c.n(0.02, 23, 2)
    rgb = ramp(0.45 + 0.5 * (big - 0.5) + 0.25 * (mid - 0.5) + 0.12 * (c.fine - 0.5), "NEAR_BLACK STEEL_DARK OIL_GREEN_DARK CINDER".split())
    wipe = c.n((0.50, 0.035, 1), 24, 2)                            # grey arcs of a wet rag
    rgb = mix(rgb, "MORTAR_GREY", ss(0.50, 0.78, wipe) * 0.34 + ss(0.55, 0.8, big) * 0.16)
    keep = (0.5 * small + 0.5 * c.fine) > 0.34
    chalk = c.text("МЕНЮ", c.w * 0.36, 0.028, 0.068, 0.015, 3, 0.02)
    rgb = mix(rgb, "SILICATE_LIGHT", chalk * keep * 0.95)
    for i, (word, price) in enumerate(LINES):
        u, v = (0.07 + 0.015 * (i % 2), 0.168 + 0.100 * i)
        rgb = mix(rgb, "SILICATE_LIGHT", c.text(word, u, v, 0.050, 0.0115, 10 + i, 0.02) * keep * (0.95 - 0.06 * i))
        if price:
            rgb = mix(rgb, "SILICATE_LIGHT", c.text(price + " К", c.w * 0.60, v, 0.050, 0.0115, 20 + i, 0.02) * keep * 0.9)
    v = 0.168 + 0.100 * 2
    rgb = mix(rgb, "SILICATE_LIGHT", c.text("НЕТ", c.w * 0.59, v - 0.008, 0.056, 0.0135, 31, 0.04) * 0.95)
    rgb = mix(rgb, "WHITEWASH_LIGHT", c.strokes([[(0.06, v + 0.042), (0.55, v + 0.030)]], 0.011) * keep)   # crossed out
    rgb = mix(rgb, "MORTAR_GREY", c.text("ХЛЕБ 1 К", c.w * 0.78, 0.20, 0.026, 0.006, 40, 0.04) * 0.40)     # a ghost of an older day
    rgb = mix(rgb, "SILICATE_DARK", ss(0.06, 0.0, c.h - c.v + 0.03 * (mid - 0.5)) * 0.4)                      # dust that fell to the foot
    return mix(rgb, "MUD", ss(0.02, 0.0, np.minimum(np.minimum(c.u, c.w - c.u), c.v)) * 0.6)


def cloth(c, top=False, hx=0.6, hz=0.4, **_):
    """White linen, clean, ironed in eight: sharp creases, a thin red stripe round it."""
    x, y, z = (c.P[..., i] for i in range(3))
    mid = c.n(0.10, 22, 3)
    weave = 0.5 + 0.5 * np.sin(c.u / c.w * c.pw * np.pi) * np.sin(c.v / c.h * c.ph * np.pi)
    rgb = ramp(0.66 + 0.16 * (c.n(0.30, 21, 2) - 0.5) + 0.14 * (mid - 0.5) + 0.06 * (c.fine - 0.5) + 0.05 * (weave - 0.5), "WHITEWASH_DARK SILICATE_LIGHT WHITEWASH_LIGHT WALLPAPER_LIGHT".split())
    for d in (np.abs(x), np.abs(x - 0.30), np.abs(x + 0.30), np.abs(z)):
        rgb = mix(mix(rgb, "SILICATE_DARK", (d < 0.0045) * 0.55), "WHITEWASH_LIGHT", ((d >= 0.0045) & (d < 0.010)) * 0.6)
    if top:
        e = np.minimum(hx - np.abs(x), hz - np.abs(z))
        line = (np.abs(e - 0.050) < 0.006) | (np.abs(e - 0.068) < 0.003)
    else:
        down = c.v / c.h
        line = (np.abs(down - 0.80) < 0.035) | (np.abs(down - 0.90) < 0.018)
        fold = c.N[..., 0] * np.sign(x) * (np.abs(x) > np.abs(z) * hx / hz) + c.N[..., 2] * np.sign(z) * (np.abs(x) <= np.abs(z) * hx / hz)
        rgb = mix(rgb, "SILICATE_DARK", ss(0.99, 0.90, fold) * 0.45 + 0.20 * down)
    return mix(rgb, "OXIDE_RED", line * (0.72 + 0.2 * (weave - 0.5)))


def china(c, cx=0.0, cz=0.0, empty=False, **_):
    """A white plate with a blue-grey line; in it red soup with fat on top."""
    d = np.hypot(c.P[..., 0] - cx, c.P[..., 2] - cz)
    rgb = ramp(0.62 + 0.3 * (c.n(0.05, 31) - 0.5) + 0.12 * (c.fine - 0.5) + 0.25 * c.N[..., 1], "SILICATE_DARK SILICATE_LIGHT WHITEWASH_LIGHT".split())
    rgb = mix(rgb, "BLUEPRINT", (np.abs(d - 0.108) < 0.0035) * 0.8 + (np.abs(d - 0.099) < 0.0022) * 0.6)
    if c.face == "cap1":                                           # the hollow: a shaded step inside the rim
        rgb = mix(rgb, "SILICATE_DARK", ss(0.094, 0.088, d) * 0.45)
    if c.face == "cap1" and not empty:
        plate = rgb
        mid, small = c.n(0.030, 32, 2), c.n(0.010, 33, 2)
        rgb = ramp(0.55 + 0.6 * (mid - 0.5) + 0.3 * (small - 0.5), "BRICK_DARK OXIDE_RED OXIDE_RED BRICK_RED".split())
        rgb = mix(rgb, "VARNISH_LIGHT", (small > 0.70) * 0.7)
        rgb = mix(rgb, "MOSS", (c.n(0.008, 34, 1) > 0.86) * 0.8)
        q = np.hypot(c.P[..., 0] - cx - 0.02, (c.P[..., 2] - cz - 0.015) * 1.3)
        rgb = np.where((d < 0.083 + 0.003 * (small - 0.5))[..., None], rgb, plate)
        rgb = mix(rgb, "WHITEWASH_LIGHT", (q + 0.008 * (small - 0.5) < 0.019) * 0.95)
    return rgb


def tea(c, **_):
    """A washed faceted glass, full of tea."""
    if c.face.startswith("cap"):
        return ramp(0.5 + 0.5 * (c.n(0.02, 36) - 0.5) + 0.2 * (c.fine - 0.5), ["WOOD_DARK", "VARNISH", "VARNISH_LIGHT"])
    face = np.abs((c.u / c.w * 8) % 1 - 0.5) * 2
    y = c.P[..., 1]
    rgb = ramp(0.30 + 0.5 * face + 0.15 * (c.fine - 0.5), ["WOOD_DARK", "VARNISH", "VARNISH_LIGHT"])
    return mix(rgb, "SILICATE_LIGHT", (y > 0.085) * 0.75 + ((y > 0.070) & (y < 0.074)) * 0.35 + (y < 0.014) * 0.5 + (face > 0.9) * 0.25)


def crust(c, rgb):
    """Rye bread: a dark rim round the slice."""
    return mix(rgb, "WOOD_DARK", ss(0.010, 0.004, c.edge) * 0.85)


def alu(c, soup=False, tray=False, clean=False, **_):
    """Canteen aluminium: grey, dull, scratched all ways, dark where fingers and the sink never reach."""
    big, mid, small = c.n(0.12, 41, 3), c.n(0.035, 42, 2), c.n(0.012, 43, 2)
    rgb = ramp(0.56 + 0.40 * (big - 0.5) + 0.14 * (mid - 0.5) + 0.06 * (c.fine - 0.5), "CINDER MORTAR_DARK MORTAR_GREY CONCRETE SILICATE_DARK ALUMINIUM".split())
    if clean:
        return mix(rgb, "ALUMINIUM_LIGHT", 0.45)
    r = np.random.default_rng(c.seed % 997)
    ln = []
    for _ in range(int(8 + 60 * c.w * c.h)):
        a, b, n, w = r.uniform(0, c.w), r.uniform(0, c.h), r.uniform(0.02, 0.09), r.uniform(0, 6.3)
        ln.append([(a, b), (a + n * np.cos(w), b + n * np.sin(w))])
    rgb = mix(rgb, "STEEL_DARK", c.strokes(ln, 0.003) * (c.fine > 0.3) * 0.32)
    rgb = mix(rgb, "MUD", ss(0.55, 0.80, mid * 0.3 + big * 0.7) * 0.55)
    if tray and c.face == "+y":
        rgb = mix(rgb, "STEEL_DARK", (np.abs(c.edge - 0.022) < 0.004) * 0.7)
        rgb = mix(rgb, "WOOD", (np.abs(np.hypot(c.u - 0.13, c.v - 0.17) - 0.05) < 0.005) * 0.6)
    if soup and c.face == "cap1":                                  # dried on
        inside = ramp(0.5 + 0.8 * (small - 0.5) + 0.3 * (c.fine - 0.5), ["MUD", "WOOD_DARK", "WOOD", "DIRT"])
        rim = c.w / 2 - np.hypot(c.u - c.w / 2, c.v - c.h / 2)
        rgb = np.where((rim > 0.040 + 0.02 * (mid - 0.5))[..., None], inside, mix(rgb, "STEEL_DARK", ss(0.006, 0.03, rim) * 0.6))
    return mix(rgb, brown(c), ((0.5 * big + 0.5 * small) > 0.74) * 0.5)
