"""Paint for the dining hall of the works canteen (#1280), set "canteen_hall" of bake_depot_props.py.

An official hall of the 1970s, twenty years on: dark varnish gone dull, boards bleached and bare where a sill leaked, nets grey with
smoke, cream oil paint on cast iron, pale laminate, a plastic palm faded and dusty. Everything is laid out in metres over the whole piece
(c.P), so no stain repeats. Colours: palette names only. The cast iron is the station bar's (bar_window_paint.iron), turned round.
"""
import copy
import numpy as np
import bar_window_paint as bar
import cellar_props_kit as kit
from cellar_props_kit import A, mix, ramp, ss
from depot_heat_paint import brown

VARNISHED = "MUD WOOD_DARK WOOD_DARK WOOD WOOD VARNISH".split()                  # varnish gone dull; VARNISH_LIGHT over a whole wall glows orange in the torch
BARE = "WOOD_DARK MORTAR_DARK DIRT SILICATE_DARK WHITEWASH_DARK".split()


def grain(c, across, along, number, cell=0.006):
    """Wood grain that runs with the board, another cut of wood in every board."""
    P = np.stack([across / cell + number * 37.0, along / 0.30, np.zeros(across.shape)], -1)
    return 0.6 * kit.n3(P, 1.0, 11, 2) + 0.4 * kit.n3(P * A(0.3, 0.5, 1), 1.0, 12, 2)


def moved(c, aside):
    """The same spot in another stretch of stains (they are laid out in space, and z is not used by these painters)."""
    if not aside:
        return c
    q = copy.copy(c)
    q.P = c.P + A(0, 0, 7.3 * aside)
    return q


# ================================================================ panelling

LACQUER = "MUD WOOD_DARK WOOD_DARK WOOD_DARK WOOD WOOD".split()              # an office brown: one tone over the whole wall, the boards hardly differ
TRIM = "NEAR_BLACK MUD MUD WOOD_DARK WOOD_DARK".split()


def board(c, width=0.125, gone=-1, top=1.5, h=1.5, windows=(), side=0, aside=0, **_):
    c = moved(c, aside)
    x, y = c.P[..., 0], c.P[..., 1]
    j = np.floor(x / width + 1e-4)
    own = lambda s: kit._hash(j, np.zeros_like(j), np.zeros_like(j), side * 31 + s)
    u = np.clip(x - j * width, 0, width)
    e = np.minimum(u, width - u)
    big, mid, small = c.n(0.55, 21, 3), c.n(0.12, 22, 3), c.n(0.035, 23, 2)
    g = grain(c, u, y, own(1) * 90)
    arch = np.abs(((np.hypot((u - width * (0.3 + 0.4 * own(2))) * 9, (y - own(3) * 1.5) * 0.9) * 9) % 1) - 0.5) * 2       # the arches of a flat-sawn board
    t = 0.60 + 0.07 * (own(4) - 0.5) + 0.20 * (g - 0.5) + 0.05 * (arch - 0.5) + 0.26 * (big - 0.5) + 0.05 * (c.fine - 0.5)
    t = t - 0.16 * ss(0.35, 0.0, y + 0.2 * (mid - 0.5)) - 0.12 * ss(h - 0.22, h, y + 0.1 * (mid - 0.5))
    rgb = ramp(t, LACQUER)
    rgb = mix(rgb, "MORTAR_DARK", 0.16 + 0.34 * ss(0.45, 0.75, c.n(0.30, 27, 3)))                # the shine is gone: a grey bloom in clouds
    # -- where the varnish went: chair backs, shoulders, and the water under every window
    worn = 0.50 * mid + 0.34 * big + 0.16 * small + 0.10 * (own(5) - 0.5)
    worn = worn + 0.09 * ss(0.10, 0.02, np.abs(y - 0.82 - 0.05 * (big - 0.5))) + 0.08 * ss(0.16, 0.03, y)
    for a, b in windows:
        inside = ss(a - 0.10, a + 0.15, x) * ss(b + 0.10, b - 0.15, x)
        worn = worn + inside * (0.10 + 0.16 * ss(0.15, 0.60, y) * (0.5 + c.n((0.07, 0.9, 0.07), 24, 2)))
    thin, bare = worn > 0.675, worn > 0.735
    grey = ramp(0.55 + 0.45 * (g - 0.5) + 0.4 * (mid - 0.5) + 0.12 * (c.fine - 0.5), BARE)
    rgb = mix(rgb, "WALLPAPER_DARK", thin * 0.42)
    rgb = np.where(bare[..., None], grey, rgb)
    rgb = mix(rgb, "MUD", (bare & ~np.roll(bare, 2, 0)) * 0.55)
    wet = ss(0.60, 0.74, c.n((0.020, 0.55, 0.020), 25, 2)) * ss(0.1, 1.2, y)
    rgb = mix(rgb, "WOOD_DARK", wet * 0.40)
    for a, b in windows:                                       # lime that the water left
        rgb = mix(rgb, "WHITEWASH_DARK", ss(a, a + 0.1, x) * ss(b, b - 0.1, x) * ss(0.66, 0.74, c.n((0.028, 0.35, 0.028), 26, 2)) * ss(0.05, 0.5, y) * 0.55)
    # -- knocks of chairs and trolleys
    r, ln = np.random.default_rng(side * 7 + int(c.P[0, 0, 0] * 10)), []
    for _i in range(int(c.w * 5)):
        a, v, n = r.uniform(0, c.w), c.h - r.choice([0.82, 0.80, 0.45, 0.30]) + r.normal(0, 0.03), r.uniform(0.03, 0.13)
        ln.append([(a, v), (a + n, v + r.normal(0, 0.012))])
    k = c.strokes(ln, 0.005) * (c.fine > 0.25)
    rgb = mix(mix(rgb, "STRAW", np.roll(k, 2, 0) * 0.45), "MUD", k * 0.75)
    # -- tongue and groove
    gap = 0.0044                                               # one pixel: a fine line, no gap between the boards
    rgb = mix(rgb, "MUD", (e < gap) * 0.62)
    rgb = mix(rgb, "DIRT", ((u > gap) & (u < gap + 0.005)) * 0.18)
    rgb = mix(rgb, "TAR", ss(0.13 + 0.10 * own(10), 0.06, y + 0.05 * (mid - 0.5)) * 0.72)      # mop water
    if gone >= 0:
        hole = j == gone
        pl = ramp(0.45 + 0.7 * (mid - 0.5) + 0.35 * (small - 0.5) + 0.2 * (c.fine - 0.5), "MORTAR_DARK SILICATE_DARK WHITEWASH_DARK SILICATE_LIGHT".split())
        pl = mix(pl, "SOOT", ss(0.40, 0.0, y) * 0.6 + 0.3 * ss(0.62, 0.75, small))
        for v in (0.22, 0.98):                                 # the laths the boards are screwed to
            q = np.abs(y - v - 0.03 * (u - width / 2)) < 0.026
            pl = np.where(q[..., None], ramp(0.5 + 0.5 * (small - 0.5) + 0.2 * (c.fine - 0.5), ["MUD", "WOOD_DARK", "WOOD", "STRAW"]), pl)
            pl = mix(pl, "COAL", (np.abs(y - v + 0.030) < 0.007) * 0.8)
            pl = mix(pl, "RUST", (np.hypot(u - width / 2, y - v) < 0.008) * 0.9)
        pl = mix(pl, "COAL", np.maximum(ss(0.030, 0.006, u) * 0.9, ss(h - 0.10, h - 0.03, y) * 0.8))
        rgb = np.where(hole[..., None], pl, rgb)
    return mix(rgb, "MUD", ss(0.35, 0.0, x + 0.15 * (big - 0.5)) * 0.35 if not windows else np.zeros(x.shape))


def rail(c, cap=False, foot=False, aside=0, **_):
    """Cap rail, skirting, laths: the same varnish, rubbed through where hands and mops go."""
    c = moved(c, aside)
    x, y = c.P[..., 0], c.P[..., 1]
    up = c.ch.grain != "u" and c.h > c.w
    g = grain(c, c.u if up else c.v, c.v if up else c.u, c.seed % 50)
    mid, small = c.n(0.10, 31, 3), c.n(0.03, 32, 2)
    t = 0.48 + 0.5 * (g - 0.5) + 0.3 * (mid - 0.5) + 0.10 * (c.fine - 0.5)
    rgb = ramp(t, TRIM)
    worn = 0.6 * c.n(0.26, 33, 3) + 0.4 * small + 0.14 * ss(0.012, 0.0, c.edge) + (0.06 if cap else 0.0)
    rgb = np.where((worn > 0.74)[..., None], ramp(0.45 + 0.5 * (g - 0.5) + 0.4 * (small - 0.5), BARE), mix(rgb, "WOOD", (worn > 0.69) * 0.6))
    if cap:
        rgb = mix(rgb, "MORTAR_GREY", ss(0.5, 0.9, c.N[..., 1]) * ss(0.40, 0.70, mid) * 0.45)
        rgb = mix(rgb, "MUD", ss(0.014, 0.004, np.abs(c.v - c.h * 0.62)) * 0.55)                    # dirt in the hollow of the moulding
    if foot:
        rgb = mix(rgb, "TAR", ss(0.055, 0.015, y + 0.03 * (mid - 0.5)) * 0.8)
        rgb = mix(rgb, "STRAW", (c.n((0.05, 0.004, 0.05), 34, 1) > 0.84) * (y > 0.03) * 0.30)        # scuffed by shoes
    return rgb


# ================================================================ net

def net(c, sheet=0, torn=False, z0=0.085, **_):
    big, mid = c.n(0.5, 41, 3), c.n(0.10, 42, 3)
    up, near = c.h - c.v, np.clip((c.P[..., 2] - z0) / 0.03, -1, 1)
    steep = 1 - np.abs(c.N[..., 2])
    t = 0.60 + 0.30 * near + 0.28 * (big - 0.5) + 0.18 * (mid - 0.5) + 0.08 * (c.fine - 0.5) - 0.16 * ss(0.3, 0.8, steep) - 0.15 * ss(0.3, 0.0, c.v)
    rgb = ramp(t, "MORTAR_DARK MORTAR_GREY SILICATE_DARK WHITEWASH_DARK SILICATE_LIGHT".split())
    rgb = mix(rgb, "WALLPAPER_DARK", ss(0.50, 0.78, c.n((0.09, 0.8, 0.09), 43, 2)) * 0.40)
    rgb = mix(rgb, "DIRT", ss(0.40, 0.0, up + 0.24 * (mid - 0.5)) * 0.55)
    return mix(rgb, "MUD", ss(0.06, 0.0, up + 0.05 * (mid - 0.5)) * 0.4)


def net_holes(c, rgb):
    """How solid the net is: thin where it lies flat, thick in folds, hems and flowers; a few moth holes, threads hanging from the torn one."""
    o, up = c.o, c.h - c.v
    steep, mid, small = 1 - np.abs(c.N[..., 2]), c.n(0.10, 42, 3), c.n(0.03, 44, 2)
    t = 0.42 + 0.42 * ss(0.25, 0.80, steep) + 0.34 * bar._lace(c, 0) + 0.16 * (mid - 0.5)
    t = np.where((up < 0.035) | (c.v < 0.040), 1.0, t)
    r = np.random.default_rng(440 + o["sheet"])
    for _ in range(5):
        t = np.where(np.hypot(c.u - r.uniform(0.05, c.w), c.v - r.uniform(0.3, c.h)) + 0.008 * (small - 0.5) < r.uniform(0.006, 0.014), 0, t)
    if o["torn"]:                                              # ripped up from the hem
        tu = c.w * 0.62 + 0.03 * np.sin(c.v * 23)
        t = np.where((np.abs(c.u - tu) < 0.045 * ss(0.60, 0.0, up)) & (up < 0.60) & (small < 0.72), 0, t)
    t = np.where(up < 0.010 + 0.012 * np.abs(np.sin(c.u * np.pi / 0.05)), 0, t)
    i, j = (np.floor(c.u / c.w * c.pw) % 3).astype(int), (np.floor(c.v / c.h * c.ph) % 3).astype(int)
    thread = A(0.05, 0.25, 0.15, 0.30, 0.72, 0.86, 0.20, 0.93, 0.62).reshape(3, 3)[j, i]          # the picture knows only solid and open: a net of pixels
    return rgb, (t > thread).astype(float)


# ================================================================ iron, steel

def iron(c, **o):
    """The bar's radiator stands at the far wall of its room: the same paint with front and back changed over."""
    q = copy.copy(c)
    q.P, q.N = c.P * A(1, 1, -1), c.N * A(1, 1, -1)
    rgb = bar.iron(q, **dict(o, cz=(-o["cz"][1], -o["cz"][0])))
    rgb = mix(rgb, "WALLPAPER_DARK", 0.30 + 0.35 * ss(0.4, 0.7, c.n(0.16, 55, 3)))
    return mix(rgb, "MUD", ss(0.26, 0.05, c.P[..., 1]) * 0.35 + ss(0.3, 0.9, c.N[..., 1]) * 0.25)


def steel(c, tone="grey", foot=False, screws=(), **_):
    big, mid, small = c.n(0.30, 51, 3), c.n(0.06, 52, 3), c.n(0.018, 53, 2)
    names = {"grey": "CINDER ETERNIT_DARK MORTAR_DARK MORTAR_GREY CONCRETE", "brass": "TAR WOOD_DARK WOOD WOOD STRAW", "red": "MUD BRICK_SOOT OXIDE_RED OXIDE_RED",
             "band": "CINDER MORTAR_DARK LEAD_GREY SILICATE_DARK SILICATE", "tin": "CINDER MORTAR_GREY LEAD_GREY SILICATE_DARK SILICATE"}[tone].split()
    rgb = ramp(0.55 + 0.5 * (big - 0.5) + 0.35 * (mid - 0.5) + 0.16 * (c.fine - 0.5), names)
    hold = 0.55 * mid + 0.30 * small + 0.15 * c.fine + 0.10 * ss(0.006, 0.0, c.edge) + (0.16 * ss(0.14, 0.0, c.P[..., 1]) if foot else 0.0)
    rgb = mix(rgb, "COAL", ((hold > 0.60) & (hold <= 0.65)) * 0.5)
    rgb = np.where((hold > 0.65)[..., None], brown(c), rgb)
    for sx, sy in screws:
        d = np.hypot(c.P[..., 0] - sx, c.P[..., 1] - sy)
        rgb = mix(mix(rgb, "COAL", (d < 0.011) * 0.9), "LEAD_GREY", (d < 0.006) * 0.8)
    return rgb


# ================================================================ furniture

def laminate(c, own=0, **_):
    """Pale laminate with a dull speckle: cleaned ten thousand times in the middle of each place, rings, cuts, one corner broken to the chipboard."""
    x, z = c.P[..., 0], c.P[..., 2]
    big, mid, small = c.n(0.40, 61 + own, 3), c.n(0.09, 62, 3), c.n(0.022, 63, 2)
    rgb = ramp(0.60 + 0.5 * (big - 0.5) + 0.3 * (mid - 0.5) + 0.12 * (c.fine - 0.5), "DIRT WALLPAPER_DARK SILICATE_DARK WHITEWASH_DARK SILICATE_LIGHT".split())
    rgb = mix(rgb, "WALLPAPER_DARK", (c.n((0.011, 0.011, 0.030), 64, 1) > 0.74) * 0.45)
    for s, q in ((-1, 0.28), (-1, -0.28), (1, 0.30), (1, -0.26)):                                # four places, rubbed to the brown paper underneath
        d = np.hypot((x - q) / 0.20, (z - s * 0.27) / 0.10) + 0.9 * (mid - 0.5) + 0.5 * (small - 0.5)
        rgb = mix(rgb, "STRAW", ss(1.0, 0.5, d) * 0.45)
        rgb = mix(rgb, "WOOD", (d < 0.30) * 0.65)
    r = np.random.default_rng(640 + own)
    for i in range(9):                                         # glasses
        a, b, k = r.uniform(-0.5, 0.5), r.uniform(-0.33, 0.33), r.uniform(0.032, 0.045)
        ang = np.arctan2(z - b, x - a)
        rgb = mix(rgb, ("WOOD", "VARNISH", "MUD")[i % 3], (np.abs(np.hypot(x - a, z - b) - k) < 0.0035) * (np.sin(ang + i) > -0.55) * 0.65)
    q = np.hypot((x - 0.24) / 0.15, (z + 0.07) / 0.09) + 0.55 * (mid - 0.5)                      # soup, never wiped
    rgb = mix(mix(rgb, "WOOD", (q < 0.9) * 0.30), "WOOD_DARK", (np.abs(q - 0.9) < 0.07) * 0.6)
    ln = []
    for _ in range(34):
        a, b, n, w = r.uniform(0, c.w), r.uniform(0, c.h), r.uniform(0.03, 0.16), r.uniform(0, 6.3)
        ln.append([(a, b), (a + n * np.cos(w), b + n * np.sin(w))])
    rgb = mix(rgb, "MUD", c.strokes(ln, 0.0034) * (c.fine > 0.3) * 0.6)
    for a, b in ((-0.11, 0.30), (0.44, -0.31), (0.47, 0.12)):  # cigarettes
        rgb = mix(rgb, "SOOT", ss(0.016, 0.008, np.hypot((x - a) * 0.5, z - b)) * 0.9)
    edge = np.minimum(0.60 - np.abs(x), 0.40 - np.abs(z))
    rgb = mix(rgb, "MUD", ss(0.020, 0.0, edge + 0.02 * (mid - 0.5)) * 0.6)
    chip = np.hypot(x - 0.60, z - 0.33) + 0.05 * (mid - 0.5) + 0.03 * (small - 0.5) < 0.085
    rgb = np.where(chip[..., None], ramp(0.5 + 0.9 * (small - 0.5) + 0.5 * (c.fine - 0.5), ["WOOD_DARK", "WOOD", "STRAW", "VARNISH_LIGHT"]), rgb)
    return mix(rgb, "COAL", (chip & ~np.roll(chip, 2, 0)) * 0.6)


def ply(c, own=0, front=False, edge=False, rest=False, **_):
    x, y, z = (c.P[..., i] for i in range(3))
    mid, small = c.n(0.08, 71 + own, 3), c.n(0.022, 72, 2)
    if edge:                                                   # five sheets of veneer
        return mix(ramp(0.5 + 0.7 * (mid - 0.5) + 0.2 * (c.fine - 0.5), ["WOOD_DARK", "WOOD", "STRAW"]), "MUD", ((c.v / max(c.h, 1e-6) * 5) % 2 < 1) * 0.5)
    g = grain(c, c.v if rest else c.u, c.u if rest else c.v, c.seed % 40, 0.008)
    rgb = ramp(0.62 + 0.45 * (g - 0.5) + 0.3 * (c.n(0.3, 73) - 0.5) + 0.10 * (c.fine - 0.5), "MUD WOOD_DARK WOOD_DARK WOOD WOOD DIRT".split())
    if front:
        d = np.hypot(c.u / c.w - 0.5, (c.v / c.h - 0.5) * 0.9)                                  # sat off in the middle, chipped at the rim
        worn = 0.55 * mid + 0.25 * small + (0.34, 0.34, 0.16, 0.22)[own] * ss(0.50, 0.10, d - (0, 0, 0.25, 0.1)[own] * (c.u / c.w - 0.4)) + 0.12 * ss(0.018, 0.0, np.minimum(np.minimum(c.u, c.w - c.u), np.minimum(c.v, c.h - c.v)))
        rgb = mix(rgb, "WALLPAPER_DARK", (worn > 0.60) * 0.40)
        rgb = np.where((worn > 0.67)[..., None], ramp(0.60 + 0.5 * (g - 0.5) + 0.3 * (small - 0.5), ["WOOD_DARK", "MORTAR_DARK", "DIRT", "SILICATE_DARK"]), rgb)
        if own == 2:                                           # darker varnish, a name cut in with a nail
            rgb = mix(rgb, "WOOD_DARK", 0.45)
            if rest:
                rgb = mix(rgb, "STRAW", c.text("ВИТЯ", c.w * 0.30, c.h * 0.42, 0.030, 0.006, 12, 0.10) * 0.75)
        elif own == 3:                                         # one corner burnt by an iron stove, a pale ring
            rgb = mix(rgb, "SOOT", ss(0.34, 0.12, np.hypot(c.u / c.w - 0.95, c.v / c.h - (0.1 if rest else 0.85)) + 0.3 * (mid - 0.5)) * 0.85)
        for u, v in ((0.12, 0.28), (0.88, 0.28), (0.12, 0.72), (0.88, 0.72)):
            lost = own == 1 and rest and u < 0.5
            q = np.hypot(c.u - u * c.w, c.v - v * c.h)
            rgb = mix(mix(rgb, "COAL", (q < 0.010) * 0.85), "COAL" if lost else "LEAD_GREY", (q < 0.005) * 0.9)
            rgb = mix(rgb, "RUST", ss(0.006, 0.002, np.abs(c.u - u * c.w)) * (c.v > v * c.h) * ss(0.045, 0, c.v - v * c.h) * 0.5)
        if own == 1 and not rest:                              # the top veneer came off in a strip
            torn = (np.abs(c.u - 0.30 * c.w - 0.02 * np.sin(c.v * 30)) < 0.030 + 0.02 * (small - 0.5)) & (c.v > c.h * 0.45)
            rgb = np.where(torn[..., None], ramp(0.5 + 0.8 * (small - 0.5) + 0.4 * (c.fine - 0.5), ["MUD", "WOOD_DARK", "WOOD"]), rgb)
            rgb = mix(rgb, "STRAW", (torn & ~np.roll(torn, 2, 1)) * 0.6)
    return rgb


def glass(c, own=0, **_):
    """A faceted glass nobody washed: a dull grey-green thing, brown where the tea dried in."""
    if c.face.startswith("cap"):                               # looking in from above
        return ramp(0.5 + 0.6 * (c.n(0.02, 83) - 0.5) + 0.2 * (c.fine - 0.5), ["NEAR_BLACK", "MUD", "WOOD_DARK"])
    y = c.P[..., 1]
    face = np.abs((c.u / c.w * 8) % 1 - 0.5) * 2
    rgb = ramp(0.35 + 0.45 * face + 0.3 * (c.n(0.03, 81) - 0.5) + 0.15 * (c.fine - 0.5), "ETERNIT_DARK TILE_GREEN_GREY GLASS_BLOCK SILICATE_LIGHT".split())
    line = 0.050 if own == 0 else 0.018
    rgb = mix(rgb, "VARNISH", (y < line + 0.006 * (c.n(0.02, 82) - 0.5)) * 0.65)
    return mix(rgb, "WOOD_DARK", (np.abs(y - line) < 0.003) * 0.8)


def ash(c, rgb):
    """The hollow of an ashtray: black, grey flakes, two ends."""
    if not c.face.startswith("cap"):
        return rgb
    rgb = ramp(c.n(0.012, 84, 2), ["NEAR_BLACK", "SOOT", "CINDER", "SILICATE_DARK"])
    for u, v, s in ((0.030, 0.045, 1), (0.068, 0.060, -1)):
        rgb = mix(rgb, "WHITEWASH_LIGHT", ((np.abs(c.u - u - s * (c.v - v) * 0.5) < 0.005) & (np.abs(c.v - v) < 0.014)) * 0.9)
    return rgb


# ================================================================ the palm

def pot(c, **_):
    """A plastic tub that was cream once: bleached on the side of the window, a split down from the rim, a tide line of watering a plastic plant."""
    x, y, z = (c.P[..., i] for i in range(3))
    big, mid, small = c.n(0.22, 91, 3), c.n(0.05, 92, 3), c.n(0.018, 93, 2)
    rgb = ramp(0.50 + 0.5 * (big - 0.5) + 0.30 * (mid - 0.5) + 0.12 * (c.fine - 0.5) + 0.25 * np.clip(x / 0.2, -0.5, 1), "WOOD DIRT WALLPAPER_DARK WHITEWASH_DARK PLASTER SILICATE_LIGHT".split())
    rgb = mix(rgb, "MUD", (np.abs((y - 0.19) % 0.050 - 0.025) < 0.005) * (y < 0.31) * 0.45)       # ribs pressed in the plastic
    rgb = mix(rgb, "WHITEWASH_DARK", ss(0.60, 0.72, mid * 0.6 + big * 0.4) * 0.40)
    rgb = mix(rgb, "WHITEWASH_DARK", (np.abs(y - 0.10 - 0.05 * (mid - 0.5)) < 0.006) * (small > 0.4) * 0.5)
    ang = np.arctan2(x, z)
    rgb = mix(rgb, "NEAR_BLACK", (np.abs(ang - 0.55 - 0.10 * np.sin(y * 45)) < 0.022) * (y > 0.16) * 0.9)
    return rgb


def litter(c, rgb):
    """Dry earth with what people put out in it."""
    if not c.face.startswith("cap"):
        return rgb
    r = np.random.default_rng(95)
    for i in range(14):
        a, q, w = r.uniform(0, 6.3), r.uniform(0.07, 0.18), r.uniform(0, 3.1)
        dx, dy = c.u - c.w / 2 - q * np.cos(a), c.v - c.h / 2 - q * np.sin(a)
        al, ac = dx * np.cos(w) + dy * np.sin(w), np.abs(dy * np.cos(w) - dx * np.sin(w))
        rgb = mix(rgb, "WHITEWASH_LIGHT", ((ac < 0.005) & (np.abs(al) < 0.016)) * 0.9)
        rgb = mix(rgb, "VARNISH_LIGHT", ((ac < 0.005) & (al > 0.004) & (al < 0.016)) * 0.9)
    return rgb


RING = 0.075                                                       # from one ring of the trunk to the next


def trunk(c, **_):
    """Plastic made to look like the stumps of old leaves, ring over ring."""
    q = (c.P[..., 1] - 0.372) / RING % 1
    fib = c.n((0.006, 0.05, 0.006), 96, 2)
    rgb = ramp(0.45 + 0.6 * (fib - 0.5) + 0.3 * (q - 0.5) + 0.2 * (c.fine - 0.5), "WOOD_DARK WOOD DIRT STRAW WALLPAPER_DARK".split())
    rgb = mix(rgb, "MUD", (q < 0.24) * 0.85)
    return mix(rgb, "MORTAR_GREY", ss(0.55, 0.75, c.n(0.07, 97, 3)) * 0.4)


def frond(c, own=0, **_):
    """Plastic that was green: bleached by the window, grey with dust on top, brown tips."""
    o = np.random.default_rng(980 + own).random(3)
    s, side = c.v / c.h, np.abs(c.u / c.w - 0.5) * 2
    mid, small = c.n(0.06, 98, 3), c.n(0.02, 99, 2)
    rgb = ramp(0.48 + 0.25 * (o[0] - 0.5) + 0.35 * (mid - 0.5) + 0.25 * (small - 0.5) + 0.12 * (c.fine - 0.5) + 0.10 * side, "GUARD_GREEN GAS_BOTTLE_GREEN MOSS PAINT_GREEN_FADED MOSS_LIGHT CONCRETE_MOSSY".split())
    rgb = mix(rgb, "OIL_GREEN_DARK", (np.abs(c.u - c.w / 2) < 0.006) * 0.6)
    rgb = mix(rgb, "STRAW", ss(0.55, 0.95, side + 0.5 * (mid - 0.5)) * 0.45 + ss(0.84, 1.0, s + 0.1 * (mid - 0.5)) * 0.5)
    if own == 12:                                              # the broken one went dry and brown-grey
        rgb = mix(rgb, "WOOL_DARK", 0.30 + 0.30 * ss(0.3, 0.7, s))
    dust = ss(0.38, 0.62, c.n(0.10, 100, 3)) * (0.4 + 0.6 * (c.fine < 0.7)) * (0.45 + 0.35 * o[1])
    return mix(rgb, ramp(c.fine, ["DIRT", "MORTAR_GREY", "SILICATE_DARK"]), dust)


def leaflets(c, rgb):
    """Cut out: narrow leaflets on both sides of a stalk, some of them lost."""
    own, pitch = c.o["own"], 0.062
    x, s = c.u - c.w / 2, c.v / c.h
    q, half = np.abs(x), c.w / 2
    k = (c.v - 0.75 * q) / pitch + (x > 0) * 0.5
    n, f = np.floor(k), k - np.floor(k)
    rnd = kit._hash(n, (x > 0).astype(float), np.zeros_like(n), 77 + own)
    reach = half * (0.78 + 0.22 * rnd) * np.clip(np.sin(np.pi * np.clip(0.10 + 0.88 * s, 0, 1)), 0, 1) ** 0.55
    on = (np.abs(f - 0.5) < 0.47 * np.clip(1.15 - (q / np.maximum(reach, 1e-3)) ** 2.2, 0, 1)) & (q < reach) & (rnd > 0.05) & (s > 0.06)
    stalk = q < 0.0065 * (1.3 - 0.6 * s)
    return mix(rgb, "MUD", stalk * 0.35), (on | stalk).astype(float)
