"""Paint for the furniture and the gas pipe of depot 6's annex (#945), set "annex" of bake_depot_props.py.

Everything steel uses the painters of the boilers (depot_heat_paint.py), wood and cloth those of the cellar (cellar_props_kit.py);
here are only the pictures those two lack: decals laid over a face, each a function of (c, rgb). Colours: palette names only.
"""
import numpy as np
from cellar_props_kit import mix, ramp, ss
from cellar_props_shapes import brushed
from depot_heat_paint import brown

YELLOW = ["VARNISH", "WALLPAPER", "SAFETY_YELLOW_FADED", "WALLPAPER_LIGHT"]      # gas: the yellow of the yard's old markings, gone dull
RED = ["SOOT", "BRICK_SOOT", "BRICK_SOOT", "OXIDE_RED"]                          # the fire corner: brown, for the warm torch makes any red glow
SLATE = "COAL FELT_BLACK FELT_GREY"
RUBBER = "COAL TAR CINDER"


def scratches(c, rgb, u, v, r, n, seed, colour="SILICATE"):
    q = np.random.default_rng(seed)
    lines = [[(u + q.uniform(-r, r), v + q.uniform(-r, r)) for _ in range(2)] for _ in range(n)]
    return mix(rgb, colour, c.strokes(lines, 0.004) * (c.fine > 0.35) * 0.6)


def hands(c, rgb, u, v, r):
    """Where a door is grabbed for thirty years."""
    return mix(rgb, "TAR", ss(r, r * 0.25, np.hypot(c.u - u, (c.v - v) * 0.8) + 0.08 * (c.n(0.05, 43) - 0.5)) * 0.55)


def locker(c, rgb):
    """Two narrow doors: the gap, slots to air it, a number, a strip of tape and what is left of a picture."""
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
    rgb = brushed(c, rgb, c.text("3", 0.15, 0.40, 0.075, 0.016, 6, 0.02), "PLASTER", 0.8)
    rgb = brushed(c, rgb, c.text("4", m + 0.14, 0.41, 0.075, 0.016, 7, 0.02), "PLASTER", 0.7)
    pic = c.rect(m + 0.10, 0.62, m + 0.29, 0.88, 0.006)                              # a picture off a calendar, bleached
    sky = ramp(0.35 + 0.5 * (c.n(0.05, 9) - 0.5) + 0.3 * (c.v > 0.77), ["WALLPAPER", "WALLPAPER_LIGHT", "MOSS", "WALLPAPER_DARK"])
    rgb = np.where((pic > 0.5)[..., None], sky, rgb)
    rgb = hands(c, hands(c, rgb, m - 0.05, 0.92, 0.16), m + 0.05, 0.98, 0.13)
    dent = ss(0.13, 0.02, np.hypot(c.u - 0.19, (c.v - 1.34) * 0.8))
    rgb = mix(mix(rgb, "TAR", dent * (c.v < 1.34) * 0.5), "SILICATE", dent * (c.v > 1.36) * 0.35)
    return scratches(c, rgb, m - 0.07, 1.00, 0.08, 9, 17)


def keys(c, rgb):
    """The board by the bunk: two rows of nails with numbers over them, five keys left. A picture only: nothing to take."""
    if c.face != "+z":
        return rgb
    for row, v in enumerate((0.11, 0.29)):
        for i in range(6):
            u = 0.065 + i * (c.w - 0.13) / 5
            n = row * 6 + i + 1
            rgb = brushed(c, rgb, c.text(str(n), u - 0.013 * len(str(n)), v - 0.065, 0.020, 0.0065, n, 0.02), "PLASTER", 0.9)
            rgb = mix(rgb, "COAL", c.disc(u, v, 0.0085))
            if n in (2, 5, 7, 8, 12):                                                # the key hangs from its ring
                a = (-0.10, 0.12, 0.04, -0.06, 0.16)[(2, 5, 7, 8, 12).index(n)]
                P = lambda s, t: (u + s * np.cos(a) - t * np.sin(a), v + s * np.sin(a) + t * np.cos(a))
                shade = [[P(0.006, 0.03), P(0.006, 0.115)]]
                rgb = mix(rgb, "COAL", c.strokes(shade, 0.018) * 0.55)
                metal = "GUARD_BRASS" if n % 2 else "FENCE_GREY"
                rgb = mix(rgb, metal, np.maximum(c.ring(*P(0, 0.022), 0.017, 0.009), c.strokes([[P(0, 0.036), P(0, 0.105)], [P(0, 0.102), P(0.018, 0.102)], [P(0, 0.088), P(0.014, 0.088)]], 0.010)))
    return hands(c, rgb, c.w * 0.62, 0.36, 0.13)


def quilt(c, rgb):
    """The padded jacket: stitched in stripes, cotton coming out at the elbow and the hem."""
    if c.face != "skin":
        return rgb
    d = np.abs((c.u + 0.006 * np.sin(c.v * 9)) % 0.052 - 0.026)
    rgb = mix(rgb, "NEAR_BLACK", ss(0.009, 0.0, d) * 0.65)
    rgb = mix(rgb, "FENCE_GREY", ss(0.017, 0.026, d) * (c.fine > 0.45) * 0.16)
    return mix(rgb, "WOOL", (c.n(0.07, 15, 2) > 0.90) * 0.8)


def blanket(c, rgb):
    """Army grey with two dark bands at the foot and a moth hole or two."""
    rgb = mix(rgb, "GUARD_OLD_COAT_DARK", ((np.abs(c.u - c.w + 0.17) < 0.030) | (np.abs(c.u - c.w + 0.25) < 0.012)) * 0.75)
    st = c.n(0.20, 16, 3)
    rgb = mix(rgb, "MUD", (st > 0.62) * 0.35)
    return mix(rgb, "COAL", (c.n(0.035, 17, 1) > 0.93) * 0.8)


def hotplate(c, rgb):
    """The spiral in its groove, cold and grey."""
    if c.face != "+y":
        return rgb
    du, dv = c.u - c.w / 2, c.v - c.h / 2
    d, a = np.hypot(du, dv), np.arctan2(dv, du) / (2 * np.pi)
    rgb = mix(rgb, "SOOT", (d < 0.105) * 0.9)
    rgb = mix(rgb, "FENCE_GREY", ((d > 0.02) & (d < 0.098) & (((d / 0.021 + a) % 1) < 0.42)) * 0.75)
    return mix(rgb, "WOOD_DARK", ss(0.62, 0.72, c.n(0.05, 8, 2)) * 0.6)


def dial(c, rgb, u, v, r, needle, seed=0):
    """An instrument on a panel: a pale round dial behind dusty glass in a black ring."""
    du, dv = c.u - u, v - c.v
    d, a = np.hypot(du, dv), np.degrees(np.arctan2(du, dv))
    f = ramp(0.55 + 0.5 * (c.n(0.03, 3 + seed) - 0.5), ["WALLPAPER_DARK", "WHITEWASH_DARK", "PLASTER"])
    f = mix(f, "TAR", ((d > r * 0.60) & (d < r * 0.80) & (np.abs(((a + 360) % 30) - 15) < 5) & (np.abs(a) < 110)) * 0.9)
    w = np.radians(needle)
    f = mix(f, "OXIDE_RED", ((np.abs(du * np.cos(w) - dv * np.sin(w)) < 0.004) & (du * np.sin(w) + dv * np.cos(w) > -0.01) & (d < r * 0.7)) * 1.0)
    rgb = mix(rgb, "COAL", (d < r) * 0.95)
    f = mix(f, "DIRT", 0.30 + 0.6 * ss(0.40, 0.75, c.n(0.05, 5 + seed, 3)))
    if seed:                                                       # this one's glass is cracked
        f = mix(f, "TAR", (np.abs(du * 0.7 + dv - 0.012 + 0.02 * (c.n(0.03, 4, 1) - 0.5)) < 0.004) * 0.9)
    return np.where((d < r * 0.82)[..., None], f, rgb)


def board_door(c, rgb):
    """The switchboard's shut half: instruments, buttons, the lightning, a warning nobody reads."""
    if c.face != "+z":
        return rgb
    for i, u in enumerate((0.14, 0.355)):
        rgb = dial(c, rgb, u, 0.17, 0.082, (-85, 15)[i], i)
        rgb = brushed(c, rgb, c.text("АВ"[i], u - 0.012, 0.262, 0.024, 0.007, i), "TAR", 0.9)
    cu, cv, s = 0.245, 0.62, 0.115
    tri = [(cu, cv - s), (cu + s, cv + s * 0.62), (cu - s * 0.97, cv + s * 0.76)]
    keep = 0.65 * c.n(0.05, 41, 3) + 0.35 * c.fine < 0.56
    rgb = mix(rgb, ramp(0.5 + 0.7 * (c.n(0.05, 42) - 0.5), ["WALLPAPER_DARK", "WALLPAPER", "SAFETY_YELLOW_FADED"]), c.poly(tri) * keep * 0.9)
    rgb = mix(rgb, "TAR", c.strokes([tri + tri[:1]], 0.014) * keep * 0.9)
    rgb = mix(rgb, "OXIDE_RED", c.strokes([[(cu + 0.018, cv - 0.07), (cu - 0.028, cv + 0.016), (cu + 0.022, cv + 0.012), (cu - 0.018, cv + 0.072)]], 0.017) * keep)
    rgb = brushed(c, rgb, c.text("380 В", 0.07, 0.79, 0.058, 0.016, 14, 0.02), "TAR", 0.95)
    for i, (u, n) in enumerate(((0.12, "OXIDE_RED"), (0.24, "LOCO_GREEN"), (0.36, "OXIDE_RED"))):
        rgb = mix(rgb, "COAL", c.disc(u, 1.02, 0.030))
        rgb = mix(rgb, n, c.disc(u - 0.002, 1.016, 0.019))
    rgb = mix(rgb, "COAL", (np.maximum(np.abs(c.u - 0.045), np.abs(c.v - 0.93)) < 0.014) * 1.0)
    rgb = scratches(c, hands(c, rgb, 0.07, 0.95, 0.20), 0.06, 0.94, 0.07, 9, 7)
    for u, v, ln in ((0.03, 0.03, 0.35), (0.44, 0.02, 0.5), (0.20, 0.26, 0.2)):
        rgb = mix(rgb, "WOOD_DARK", (np.abs(c.u - u - 0.02 * (c.n((0.03, 0.12, 0.03), 45) - 0.5)) < 0.009) * (c.v > v) * ss(v + ln, v + ln * 0.5, c.v) * (c.fine > 0.15) * 0.8)
    return rgb


def board_inside(c, rgb):
    """The open half: a slate panel, wires never tidy, and the place where it once burned."""
    if c.face != "+z":
        return rgb
    rgb = mix(rgb, "SILICATE_DARK", ((c.edge < 0.020) & (c.fine > 0.2)) * 0.5)
    r = np.random.default_rng(945)
    for i in range(11):
        a, b = r.uniform(0.06, c.w - 0.06, 2)
        t, m = r.uniform(0.30, 0.42), r.uniform(0.62, 0.86)
        rgb = mix(rgb, ("OXIDE_RED", "COAL", "WHITEWASH_DARK", "GUARD_OLD_CAP_TOP")[i % 4], c.strokes([[(a, t), (a + r.normal(0, 0.015), m - 0.06), (b, m), (b + r.normal(0, 0.012), m + 0.22)]], 0.011) * 0.9)
    rgb = mix(rgb, "WHITEWASH_DARK", c.text("БОЙЛЕР".replace("Й", "И"), 0.05, 1.19, 0.030, 0.008, 4) * (c.fine > 0.2) * 0.8)
    burn = ss(0.24, 0.02, np.hypot(c.u - 0.36, (c.v - 0.98) * 0.7) + 0.14 * (c.n(0.05, 7) - 0.5))
    rgb = mix(rgb, "NEAR_BLACK", burn * 0.95)
    return mix(rgb, "DIRT", ss(c.h - 0.22, c.h, c.v + 0.1 * (c.n(0.06, 5) - 0.5)) * 0.6)      # dust and mouse nest at the bottom


def meter(c, rgb):
    if c.face != "+z":
        return rgb
    rgb = mix(rgb, "WHITEWASH_DARK", c.rect(0.025, 0.040, c.w - 0.025, 0.078))
    rgb = mix(rgb, "COAL", c.text("04713", 0.032, 0.046, 0.014, 0.005, 5, 0.02))
    rgb = mix(rgb, "WHITEWASH_DARK", c.rect(0.04, 0.105, c.w - 0.04, 0.114))
    return mix(rgb, "SILICATE", c.rect(0.010, 0.012, 0.019, c.h * 0.7, 0.003) * 0.4)


def fire_board(c, rgb):
    """The red board: what should hang here is outlined in white, half of it is gone."""
    if c.face != "+z":
        return rgb
    rgb = mix(rgb, "PLASTER", ((np.abs(c.edge - 0.035) < 0.009) & (0.6 * c.n(0.06, 5) + 0.4 * c.fine < 0.55)) * 0.75)
    rgb = brushed(c, rgb, c.text("ПОЖ.ЩИТ", 0.18, 0.075, 0.075, 0.018, 21, 0.02), "PLASTER", 0.82)
    out = [[(0.86, 0.30), (0.86, 0.78)], [(0.80, 0.78), (0.92, 0.78), (0.91, 0.98), (0.86, 1.03), (0.81, 0.98), (0.80, 0.78)], [(0.82, 0.30), (0.90, 0.30)]]
    rgb = brushed(c, rgb, c.strokes(out, 0.012), "PLASTER", 0.62)                     # the shovel somebody borrowed
    for u, v in ((0.28, 0.36), (0.86, 0.36), (0.55, 0.42)):
        rgb = mix(rgb, "WOOD_DARK", (np.abs(c.u - u) < 0.010) * (c.v > v) * ss(v + 0.30, v + 0.1, c.v) * (c.fine > 0.2) * 0.7)
    return rgb


def sandbox(c, rgb):
    if c.face == "+z":
        rgb = brushed(c, rgb, c.text("ПЕСОК", 0.17, 0.10, 0.085, 0.020, 31, 0.03), "PLASTER", 0.80)
    return rgb


def tool_board(c, rgb):
    """The plumber's board: every tool has its painted shadow, and most of the tools are only that."""
    if c.face != "+z":
        return rgb
    def spanner(u, v, L, w):
        return np.maximum(c.strokes([[(u, v + 0.04), (u, v + L - 0.03)]], w), np.maximum(c.ring(u, v + L, w * 1.2, w * 0.8), c.strokes([[(u - w * 1.1, v), (u - w * 0.9, v + 0.035), (u, v + 0.045), (u + w * 0.9, v + 0.035), (u + w * 1.1, v)]], w * 0.8)))
    for i, L in enumerate((0.32, 0.28, 0.24, 0.20, 0.17)):
        m = spanner(0.12 + 0.105 * i, 0.10, L, 0.019 - 0.0015 * i)
        if i in (0, 3):                                                              # these two are still here
            rgb = mix(rgb, "COAL", np.roll(np.roll(m, 3, 0), 3, 1) * 0.6)
            rgb = mix(rgb, ramp(c.fine * 0.6 + 0.4 * c.n(0.05, 6), ["WOOD_DARK", "LEAD_GREY", "FENCE_GREY"]), m)
        else:
            rgb = brushed(c, rgb, m, "SILICATE", 0.80)
    saw = c.strokes([[(0.72, 0.16), (1.14, 0.16)], [(0.72, 0.16), (0.72, 0.26)], [(1.14, 0.16), (1.14, 0.26)]], 0.014)
    rgb = mix(rgb, "COAL", np.roll(saw, 4, 0) * 0.6)
    rgb = mix(mix(rgb, "LEAD_GREY", saw), "FENCE_GREY", c.strokes([[(0.70, 0.26), (1.17, 0.265)]], 0.008))
    rgb = mix(rgb, "VARNISH", c.strokes([[(1.18, 0.24), (1.25, 0.33)]], 0.032))
    rgb = brushed(c, rgb, np.maximum(c.strokes([[(0.80, 0.46), (1.18, 0.46)]], 0.022), c.rect(1.12, 0.40, 1.19, 0.52)), "SILICATE", 0.80)
    return mix(rgb, "TAR", ss(0.60, 0.72, c.n(0.16, 12, 3)) * 0.25)


def bottle_words(text, colour="PLASTER"):
    def f(c, rgb):
        if c.face == "skin":
            rgb = brushed(c, rgb, c.text(text, c.w * 0.10, c.h * 0.42, 0.055, 0.014, 3), colour, 0.75)
        return rgb
    return f


def chain(c, rgb):
    """Links painted on a thin bar: light on the turned ones, black between."""
    k = (c.v / 0.034) % 2
    return mix(mix(rgb, "NEAR_BLACK", (np.abs(k % 1 - 0.5) > 0.38) * 0.85), "FENCE_GREY", ((k < 1) & (c.fine > 0.3)) * 0.4)


def sign(words, colour="OXIDE_RED", size=0.06):
    def f(c, rgb):
        if c.face != "+z":
            return rgb
        rgb = mix(rgb, ramp(0.5 + 0.7 * (c.n(0.05, 42) - 0.5) + 0.2 * (c.fine - 0.5), ["WALLPAPER_DARK", "WALLPAPER_LIGHT", "PLASTER"]), (0.6 * c.n(0.06, 6, 3) + 0.4 * c.fine + 0.5 * ss(0.02, 0, c.edge) < 0.66) * 0.95)
        for i, w in enumerate(words):
            rgb = brushed(c, rgb, c.text(w, 0.030, 0.028 + i * size * 1.75, size, size * 0.24, 5 + i, 0.02), colour, 0.95)
        return mix(rgb, brown(c), (sum(c.disc(a, b, 0.010) for a in (0.015, c.w - 0.015) for b in (0.015, c.h - 0.015))) * 0.9)
    return f


def twigs(c, rgb):
    """Birch twigs or bristles: thin dark lines along it, worn short and dirty at the end."""
    if c.face == "+y":
        return rgb
    rgb = mix(rgb, "COAL", (c.n((0.012, 0.5, 0.012), 61, 1) > 0.58) * 0.7)
    return mix(rgb, "MUD", ss(0.6, 1.0, c.v / c.h) * 0.6)


def sacking(under):
    """An old sack: folds run down from the tie, a seam, a darned patch, damp climbing from the floor."""
    def f(c, rgb):
        rgb = under(c, rgb) if under else rgb
        if c.face != "skin":
            return rgb
        fold = c.n((0.045, 0.40, 0.045), 71, 2)
        rgb = mix(rgb, "MUD", ss(0.52, 0.66, fold) * 0.60)
        rgb = mix(rgb, "WALLPAPER_DARK", ss(0.36, 0.26, fold) * 0.45)
        st = c.n(0.16, 72, 3)
        rgb = mix(rgb, "SOOT", ss(0.56, 0.64, st) * 0.55)
        for u in (0.22, 0.58, 0.88):                                                 # a patch, stitched on by hand
            a, b = u * c.w, (0.30 + 0.35 * u) * c.h
            box = c.rect(a, b, a + 0.13, b + 0.12, 0.012)
            rgb = mix(rgb, "MORTAR_DARK", box * 0.65)
            edge = box - c.rect(a + 0.012, b + 0.012, a + 0.118, b + 0.108, 0.012)
            rgb = mix(rgb, "STRAW", np.clip(edge, 0, 1) * (((c.u + c.v) * 60) % 1 < 0.5) * 0.8)
        return mix(rgb, "TAR", ss(0.30, 0.02, c.P[..., 1] + 0.16 * (c.n(0.07, 73, 3) - 0.5)) * 0.7)
    return f
