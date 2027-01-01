"""Paint for the control rooms of the power buildings (#1276), set "power_room" of bake_depot_props.py.

A control board of the 1970s left behind in the 1990s: hammered grey-green enamel, gauges gone yellow, lamps dead for good, the power
net drawn over all cabinets in flat lines. Steel, rust and dust come from the boilers' painters (depot_heat_paint.py); here are only the
pictures they lack. Everything on the board is placed by c.P (metres on the whole board), so one line runs on from cabinet to cabinet
and no stain repeats. Colours: palette names only. Every name on a plate is invented.
"""
import numpy as np
import cellar_props_kit as kit
from cellar_props_kit import mix, ramp, ss
from cellar_props_shapes import brushed
from depot_heat_paint import brown, coat
from depot_paint import runs, seg

ENAMEL = ["OIL_GREEN_DARK", "ETERNIT_DARK", "PAINT_GREEN_FADED", "TILE_GREEN_GREY"]
INSIDE = ["GLASS_DIRTY", "ETERNIT_DARK", "ETERNIT", "SILICATE_DARK"]
FACE = ["WALLPAPER_DARK", "WALLPAPER", "WALLPAPER_LIGHT", "PAPER"]      # a dial behind glass nobody wiped for ten years
BAKELITE = "NEAR_BLACK COAL TAR"
NET = {35: "BLUEPRINT", 6: "OXIDE_RED", 0.4: "SAFETY_YELLOW_FADED"}     # one colour a voltage, as such boards are


def enamel(c, lost=0.0, tones=None, screws=(), **_):
    """Hammered enamel: small dimples of light and dark, flaking first along the edges; rust runs from under the screws (points)."""
    edge = ss(0.030, 0.0, c.edge + 0.03 * (c.n(0.05, 201) - 0.4))
    rgb = coat(c, tones or ENAMEL, lost + 0.02 + 0.20 * edge + 0.10 * (c.n(0.7, 202, 2) - 0.5), 0.02)
    dimple = c.n(0.011, 203, 1)
    rgb = mix(mix(rgb, "COAL", (dimple > 0.72) * 0.16), "SILICATE_LIGHT", (dimple < 0.24) * 0.13)
    x, y = c.P[..., 0], c.P[..., 1]
    if c.face == "+z":
        for i, (sx, sy) in enumerate(screws):
            ln = (0.07, 0.18, 0.11, 0.34, 0.05)[(i * 7 + int(abs(sx) * 31)) % 5]
            w = 0.004 + 0.006 * ((i * 3) % 4) / 3
            d = np.abs(x - sx - 0.010 * (c.n((0.03, 0.10, 0.03), 204) - 0.5))
            rgb = mix(rgb, "RUST" if i % 2 else "WOOD_DARK", (d < w * ss(sy - ln, sy, y) + 0.0015) * (y < sy) * (y > sy - ln) * (c.fine > 0.15) * 0.85)
            q = np.hypot(x - sx, y - sy)
            rgb = mix(mix(rgb, "COAL", (q < 0.014) * 0.85), "LEAD_GREY", (q < 0.008) * 0.9)
    return rgb


def dust(c, rgb, y0, y1, k=0.6):
    """Dust comes down a front as a veil, thick above and thin below."""
    y = c.P[..., 1]
    m = ss(y0, y1, y + 0.10 * (c.n(0.12, 211, 3) - 0.5))
    return mix(rgb, "MORTAR_GREY", m * (c.fine < 0.25 + 0.6 * c.n(0.05, 212)) * k)


def plate(c, rgb, x, y, w, h, words, size, seed, keep=0.95):
    """A riveted name plate; (x, y) = its middle on the object."""
    px, py = c.P[..., 0] - x, c.P[..., 1] - y
    tilt = 0.012 * ((seed % 5) - 2)
    py = py - px * tilt
    m = ((np.abs(px) < w / 2) & (np.abs(py) < h / 2)).astype(float)
    bed = ramp(0.55 + 0.9 * (c.n(0.05, 221) - 0.5) + 0.25 * (c.fine - 0.5), ["DIRT", "WHITEWASH_DARK", "PLASTER"])
    rgb = np.where((m > 0.5)[..., None], bed, rgb)
    rgb = mix(rgb, "COAL", m * ((np.abs(px) > w / 2 - 0.005) | (np.abs(py) > h / 2 - 0.005)) * 0.8)
    u0, v0 = at(c, x, y)
    long = size * (len(words) * 1.28 - 0.28)
    rgb = brushed(c, rgb, c.text(words, u0 - long / 2, v0 - size * 0.70, size, size * 0.24, seed, 0.02), "TAR", keep)
    return mix(rgb, "RUST", ((np.abs(np.abs(px) - w / 2 + 0.014) < 0.005) & (np.abs(py) < 0.005)) * 0.9)


def at(c, x, y):
    """(x, y) on the object -> (u, v) on this upright face that looks along +z."""
    return x - c.P[..., 0].min() + c.px / 2, c.P[..., 1].max() - y + c.px / 2


def scale(c, rgb, px, py, r, needle, seed, fan=False, mark="", cracked=False):
    """The face of an instrument: ticks on an arc, a red limit, a dead needle. fan = a square one with its pivot low in the middle."""
    if fan:
        py = py + r * 0.62
    R = r * (1.28 if fan else 0.74)
    span = 42 if fan else 125
    d, a = np.hypot(px, py), np.degrees(np.arctan2(px, py))
    f = ramp(0.62 + 0.8 * (c.n(0.06, 231 + seed) - 0.5) + 0.12 * (c.fine - 0.5), FACE)
    on = np.abs(a) < span
    f = mix(f, "TAR", ((np.abs(d - R) < r * 0.035) & on) * 0.9)
    step = 14 if fan else 25
    f = mix(f, "TAR", ((d > R * (0.86 if fan else 0.72)) & (d < R) & (np.abs(((a + 720 + step / 2) % step) - step / 2) < (1.6 if fan else 4.0)) & on) * 0.95)
    f = mix(f, "OXIDE_RED", ((d > R) & (d < R * 1.10) & (a > span * 0.55) & on) * 0.9)
    w = np.radians(needle)
    along, off = px * np.sin(w) + py * np.cos(w), np.abs(px * np.cos(w) - py * np.sin(w))
    f = mix(f, "NEAR_BLACK", ((along > -r * 0.18) & (along < R * 0.95) & (off < r * 0.045)) | (d < r * 0.12))
    if cracked:
        k = 0.016 * (c.n(0.03, 232, 1) - 0.5)
        f = mix(f, "TAR", ((np.abs(px * 0.6 + py - r * 0.15 + k) < 0.0035) | (np.abs(px - 0.45 * py + r * 0.3 + k) < 0.003)) * 0.9)
    film = ss(0.42, 0.78, c.n(0.07, 233 + seed, 3) + 0.25 * ss(0.3 * r, -r, py))
    return mix(f, ramp(c.fine, ["DIRT", "WOOL_DARK"]), film * 0.55)


def round_gauge(x, y, r, needle, seed, **k):
    def f(c, rgb):
        if c.face != "cap1":
            return rgb
        px, py = c.P[..., 0] - x, c.P[..., 1] - y
        face = scale(c, rgb, px, py, r, needle, seed, **k)
        d = np.hypot(px, py)
        face = mix(face, "NEAR_BLACK", ss(r * 0.10, 0.0, r * 0.86 - d + 0.15 * py) * 0.55)            # the shade of the rim
        return np.where((d < r * 0.86)[..., None], face, rgb)
    return f


def square_gauge(x, y, r, needle, seed, letter="", **k):
    def f(c, rgb):
        if c.face != "+z":
            return rgb
        px, py = c.P[..., 0] - x, c.P[..., 1] - y
        face = scale(c, rgb, px, py, r * 0.84, needle, seed, fan=True, **k)
        if letter:
            face = mix(face, "TAR", c.text(letter, r * 1.35, r * 1.30, r * 0.24, r * 0.07, seed, 0.02) * 0.9)
        inside = np.maximum(np.abs(px), np.abs(py)) < r * 0.84
        low = py < -r * 0.56                                      # the black skirt over the works
        face = np.where(low[..., None], mix(kit.ramp(c.fine, ["COAL", "TAR"]), "LEAD_GREY", (np.hypot(px, py + r * 0.70) < r * 0.07) * 0.9), face)
        return np.where(inside[..., None], face, rgb)
    return f


# ================================================================ the net: lines over the whole board, drawn once in metres on the board

def _breaker(c, rgb, x, y, colour, s=0.024):
    q = np.maximum(np.abs(x), np.abs(y))
    rgb = mix(rgb, "COAL", (q < s + 0.006) * 0.9)
    return mix(rgb, colour, (q < s) * 0.9)


def net(c, rgb, bus, drops, things):
    """bus: (voltage, [points]); drops: the same, thinner; things: (kind, x, y, voltage). Flat enamelled strips, some of them lost."""
    x, y = c.P[..., 0], c.P[..., 1]
    worn = 0.62 * c.n(0.10, 241, 3) + 0.38 * c.fine
    for wide, lines in ((0.014, bus), (0.0075, drops)):
        for v, pts in lines:
            d = seg(x, y, pts)
            rgb = mix(rgb, "COAL", ((d < wide + 0.004) & (d >= wide)) * 0.55)
            tone = kit.col(NET[v]) * (0.82 + 0.36 * c.n(0.06, 242))[..., None]
            m = (d < wide) * (worn < 0.69)
            rgb = rgb * (1 - 0.93 * m[..., None]) + tone * 0.93 * m[..., None]
            rgb = mix(rgb, "MUD", (d < wide) * (worn >= 0.69) * 0.5)                          # the strip fell off: old glue
    for kind, tx, ty, v in things:
        px, py = x - tx, y - ty
        if kind == "gen":
            d = np.hypot(px, py)
            rgb = mix(rgb, "COAL", (d < 0.060) * 0.9)
            rgb = mix(rgb, ramp(c.n(0.05, 243), ["WHITEWASH_DARK", "PLASTER"]), (d < 0.052) * 0.95)
            rgb = mix(rgb, NET[v], (np.abs(d - 0.045) < 0.006) * 0.95)
            rgb = mix(rgb, "TAR", (np.abs(py - 0.018 * np.sin(px * 75)) < 0.0055) * (np.abs(px) < 0.030) * 0.95)
        elif kind == "trans":
            for dy, vv in ((0.024, 35), (-0.024, 6 if v == 35 else 0.4)):
                d = np.hypot(px, py - dy)
                rgb = mix(rgb, "COAL", (np.abs(d - 0.034) < 0.011) * 0.7)
                rgb = mix(rgb, NET[vv], (np.abs(d - 0.034) < 0.0075) * 0.95)
        else:
            rgb = _breaker(c, rgb, px, py, NET[v])
    return rgb


def lamp(c, rgb):
    """A signal lamp that will not light again: dark glass, dust on its upper side."""
    if c.face == "cap1":
        rgb = mix(rgb, "MORTAR_GREY", (c.P[..., 1] > c.P[..., 1].mean() + 0.004) * (c.fine > 0.5) * 0.35)
    return rgb


def switch_seat(c, rgb, x, y, r=0.034):
    """The black rose under a rotary switch, with its marks, and the paint rubbed by fingers round it."""
    px, py = c.P[..., 0] - x, c.P[..., 1] - y
    d, a = np.hypot(px, py), np.degrees(np.arctan2(px, py))
    rgb = mix(rgb, "TAR", ss(r * 2.3, r, d + 0.03 * (c.n(0.03, 251) - 0.5)) * 0.45)
    rgb = mix(rgb, "WHITEWASH_DARK", ((d > r * 1.15) & (d < r * 1.45) & (np.abs(((a + 405) % 90) - 45) < 7) & (py > -0.01)) * 0.8)
    return mix(rgb, "COAL", (d < r) * 0.95)


def hole(c, rgb, x, y, r):
    """Where an instrument was pulled out: a round dark hole, bright scratches, the clean ring it sat on, its four screw holes."""
    px, py = c.P[..., 0] - x, c.P[..., 1] - y
    d = np.hypot(px, py) + 0.006 * (c.n(0.03, 261) - 0.5)
    rgb = mix(rgb, "TILE_GREEN_GREY", ((d < r * 1.20) & (c.fine > 0.2)) * 0.65)
    rgb = mix(rgb, "COAL", (np.hypot(np.abs(px) - r * 0.78, np.abs(py) - r * 0.78) < 0.007) * 1.0)
    rgb = mix(rgb, "LEAD_GREY", ((d < r + 0.006) & (c.fine > 0.3)) * 0.8)
    return mix(rgb, "NEAR_BLACK", (d < r) * 1.0)


def vents(c, rgb, x, y, w, n=5):
    px, py = np.abs(c.P[..., 0] - x), c.P[..., 1] - y
    for i in range(n):
        q = py + 0.030 * i
        rgb = mix(mix(rgb, "NEAR_BLACK", ((px < w / 2) & (np.abs(q) < 0.007)) * 0.95), "SILICATE", ((px < w / 2) & (np.abs(q + 0.011) < 0.003)) * 0.35)
    return mix(rgb, "TAR", ss(0.05, 0.0, py) * ss(-0.03 * n - 0.10, -0.03 * n, py) * (px < w / 2 + 0.02) * 0.25)


def lock(c, rgb, x, y):
    px, py = c.P[..., 0] - x, c.P[..., 1] - y
    d = np.hypot(px, py)
    rgb = mix(rgb, "TAR", ss(0.13, 0.03, d + 0.07 * (c.n(0.04, 271) - 0.5)) * 0.55)
    rgb = mix(rgb, "LEAD_GREY", (d < 0.017) * 0.95)
    return mix(rgb, "NEAR_BLACK", ((np.abs(px) < 0.004) & (np.abs(py) < 0.010)) * 1.0)


def danger(c, rgb, x, y, s):
    """A hand-cut lightning sign, half scraped off."""
    u, v = at(c, x, y)
    tri = [(u, v - s), (u + s, v + s * 0.62), (u - s * 0.97, v + s * 0.72)]
    keep = 0.65 * c.n(0.05, 41, 3) + 0.35 * c.fine < 0.57
    rgb = mix(rgb, ramp(0.5 + 0.7 * (c.n(0.05, 42) - 0.5), ["WALLPAPER_DARK", "WALLPAPER", "SAFETY_YELLOW_FADED"]), c.poly(tri) * keep * 0.9)
    rgb = mix(rgb, "TAR", c.strokes([tri + tri[:1]], s * 0.12) * keep * 0.9)
    k = s / 0.115
    return mix(rgb, "OXIDE_RED", c.strokes([[(u + 0.018 * k, v - 0.07 * k), (u - 0.028 * k, v + 0.016 * k), (u + 0.022 * k, v + 0.012 * k), (u - 0.018 * k, v + 0.072 * k)]], 0.017 * k) * keep)


def taped(c, rgb, x, y, w, h, seed):
    """A typed sheet stuck on with tape, curled and brown."""
    px, py = c.P[..., 0] - x, c.P[..., 1] - y
    px, py = px + py * 0.06, py - px * 0.06
    m = (np.abs(px) < w / 2) & (np.abs(py) < h / 2) & ~((px > w * 0.22) & (py < -h * 0.5 + (px - w * 0.22) * 0.9))
    f = ramp(0.65 + 0.7 * (c.n(0.06, 281 + seed) - 0.5), FACE)
    f = mix(f, "CINDER", (((py / 0.017) % 1 < 0.42) & (np.abs(px) < w * 0.40) & (np.abs(py) < h * 0.40) & (c.n((0.016, 9, 9), 282 + seed, 1) > 0.32)) * 0.65)
    rgb = np.where(m[..., None], f, rgb)
    return mix(rgb, "WALLPAPER_DARK", ((np.abs(px) < 0.028) & (np.abs(py - h / 2) < 0.012)) * 0.9)


# ================================================================ inside the open cabinet

def insides(c, rgb):
    """The back panel: looms of wire between the rows, the paper tags gone brown, soot over the relay that burned."""
    if abs(c.N[..., 2]).mean() < 0.5:
        return mix(rgb, "COAL", ss(0.45, 0.10, c.P[..., 2]) * 0.55)
    x, y = c.P[..., 0], c.P[..., 1]
    u, v = lambda q: at(c, q, 0)[0], lambda q: at(c, 0, q)[1]
    lo, hi = x.min(), x.max()
    r = np.random.default_rng(1276)
    for i in range(34):
        a, b = r.uniform(lo + 0.06, hi - 0.06, 2)
        t = r.choice((1.72, 1.36, 1.00))
        m = t - 0.19 + r.normal(0, 0.016)
        colour = ("OXIDE_RED", "WHITEWASH_DARK", "COAL", "WALLPAPER", "GUARD_OLD_CAP_TOP")[i % 5]
        rgb = mix(rgb, colour, c.strokes([[(u(a), v(t)), (u(a), v(m)), (u(b), v(m)), (u(b), v(m - 0.17))]], 0.008) * 0.85)
    for y0 in (0.60, 0.42):                                        # rows of clamps
        rgb = mix(rgb, ramp(((x * 32) % 1 < 0.72).astype(float), ["COAL", "WALLPAPER_DARK"]), ((np.abs(y - y0) < 0.030) & (x > lo + 0.05) & (x < hi - 0.05)) * 0.95)
        rgb = mix(rgb, "GUARD_BRASS", ((np.abs(y - y0) < 0.007) & ((x * 32) % 1 > 0.25) & ((x * 32) % 1 < 0.48) & (x > lo + 0.05) & (x < hi - 0.05)) * 0.9)
    burn = ss(0.36, 0.04, np.hypot(x - lo - 0.66, (y - 1.42) * 0.6) + 0.16 * (c.n(0.06, 7) - 0.5))
    return mix(rgb, "NEAR_BLACK", burn * 0.9)


def relay(seed, burnt=False):
    def f(c, rgb):
        if c.face != "+z":
            return rgb
        win = c.rect(0.014, 0.016, c.w - 0.014, c.h * 0.66, 0.002)
        works = ramp(0.45 + 0.5 * (c.n(0.03, 291 + seed) - 0.5) + 0.2 * (c.fine - 0.5), ["NEAR_BLACK", "COAL", "TAR", "GLASS_DIRTY"])
        coil = c.rect(c.w * 0.20, c.h * 0.34, c.w * 0.62, c.h * 0.60)                                    # a wound coil, dull with age, and the contacts over it
        works = mix(works, ramp(((c.v / 0.010) % 1 < 0.55) * 0.6 + 0.3 * c.fine, ["MUD", "WOOD_DARK", "RUST"]), coil * 0.95)
        works = mix(works, "LEAD_GREY", c.strokes([[(c.w * (0.26 + 0.16 * j), c.h * 0.09), (c.w * (0.26 + 0.16 * j), c.h * 0.29)] for j in range(4)], 0.007) * 0.9)
        rgb = np.where((win > 0.5)[..., None], works, rgb)
        rgb = mix(rgb, "WHITEWASH_LIGHT", c.strokes([[(c.w * 0.25, c.h * 0.10), (c.w * 0.42, c.h * 0.58)]], 0.006) * 0.5)
        rgb = mix(rgb, "WALLPAPER_LIGHT", c.rect(c.w * 0.2, c.h * 0.75, c.w * 0.8, c.h * 0.9, 0.002) * 0.85)
        return mix(rgb, "NEAR_BLACK", (0.55 + 0.45 * c.fine) * 0.95) if burnt else mix(rgb, "DIRT", ss(0.45, 0.75, c.n(0.05, 292 + seed, 2)) * 0.5)
    return f


def leaf_inside(c, rgb):
    """The back of the door: a wiring diagram glued on, one corner torn away."""
    if c.face != "-z":
        return rgb
    m = c.rect(0.07, 0.24, c.w - 0.06, 0.80, 0.004) * (1 - c.poly([(c.w, 0.52), (c.w, 0.85), (0.20, 0.85)]))
    f = ramp(0.62 + 0.7 * (c.n(0.08, 301) - 0.5), FACE)
    r, lines = np.random.default_rng(12), []
    for _ in range(16):
        a, b = 0.10 + 0.04 * r.integers(0, 7), 0.28 + 0.04 * r.integers(0, 12)
        lines.append([(a, b), (a + 0.04 * r.integers(1, 4), b), (a + 0.04 * r.integers(1, 4), b + 0.04 * r.integers(1, 4))])
    f = mix(f, "GUARD_OLD_COAT_DARK", c.strokes(lines, 0.006) * 0.85)
    return np.where((m > 0.5)[..., None], f, rgb)


# ================================================================ the desk

def slope(c, rgb):
    """The sloping top of the desk: seats of the switches, two strips of the net, plates, and the place the hands wore bright."""
    if c.face != "+y":
        return rgb
    x = c.P[..., 0]
    X = lambda q: c.u - c.w / 2 - q
    for q, v0, k in ((-0.52, 0.045, 35), (0.50, 0.045, 6)):
        line = (np.abs(c.v - 0.215) < 0.006) & (np.abs(X(q)) < 0.40)
        for s in range(-3, 4):
            line = line | ((np.abs(X(q + 0.115 * s)) < 0.0045) & (c.v > 0.215) & (c.v < 0.285))
        rgb = mix(rgb, NET[k], line * (0.6 * c.n(0.08, 311) + 0.4 * c.fine < 0.66) * 0.95)
    for i in range(14):
        q = -0.865 + 0.115 * i + (0.235 if i > 6 else 0)
        rgb = mix(rgb, "COAL", (np.hypot(X(q), c.v - 0.305) < 0.027) * 0.95)
        rgb = mix(rgb, "WHITEWASH_DARK", ((np.abs(X(q)) < 0.030) & (np.abs(c.v - 0.362) < 0.009) & (c.n(0.04, 312) > 0.25)) * 0.85)
    wear = ss(0.10, 0.0, np.abs(c.v - 0.40)) * c.n(0.14, 313, 2)
    rgb = mix(rgb, "TAR", wear * 0.55)
    tea = np.hypot(X(0.06), (c.v - 0.12))                          # a glass stood here every night shift
    rgb = mix(rgb, "WOOD_DARK", (np.abs(tea - 0.040) < 0.005) * 0.8)
    return mix(rgb, "MORTAR_GREY", ss(0.35, 0.65, c.n(0.18, 314, 3)) * (c.fine < 0.5) * 0.55)


def desk_back(c, rgb):
    """What the board sees of the desk: sheets with louvres, a stencilled number, boot marks along the foot."""
    x, y = c.P[..., 0], c.P[..., 1]
    for q in (-0.345, 0.345):
        rgb = mix(rgb, "COAL", (np.abs(x - q) < 0.005) * 0.9)
    for q in (-0.68, 0.69):
        rgb = vents(c, rgb, q, 0.60, 0.34)
    u = lambda q: c.P[..., 0].max() - q                            # seen from behind: u runs against x
    rgb = brushed(c, rgb, c.text("ПУ-2", u(0.20), 0.20, 0.075, 0.019, 5, 0.02), "TEXT_PAPER", 0.72)
    r = np.random.default_rng(4)
    for _ in range(9):
        a, b = r.uniform(0.1, c.w - 0.2), r.uniform(0.12, 0.30)
        rgb = mix(rgb, "COAL", c.strokes([[(a, c.h - b), (a + r.uniform(0.04, 0.14), c.h - b + r.normal(0, 0.02))]], 0.012) * (c.fine > 0.35) * 0.6)
    return mix(rgb, "MUD", ss(0.22, 0.02, y + 0.14 * (c.n(0.10, 321, 3) - 0.5)) * 0.6)


def journal(c, rgb):
    """A page of the shift sheet: columns of readings that stop halfway."""
    r, lines = np.random.default_rng(9), []
    v = 0.05
    while v < c.h * 0.62:
        lines += [[(a * c.w, v), ((a + 0.11) * c.w, v)] for a in np.arange(0.08, 0.88, 0.16) if r.random() < 0.85]
        v += 0.020
    rgb = mix(rgb, "GUARD_OLD_COAT_DARK", c.strokes(lines, 0.007) * 0.8)
    rgb = mix(rgb, "CINDER", c.strokes([[(0.03 * c.w, 0.030), (0.97 * c.w, 0.030)]] + [[(a * c.w, 0.03), (a * c.w, c.h * 0.95)] for a in (0.22, 0.38, 0.54, 0.70)], 0.004) * 0.5)
    return rgb


# ================================================================ table, clock, traces, walls

def phone_dial(c, rgb):
    if c.face != "cap1":
        return rgb
    dx, dy = c.u - c.w / 2, c.v - c.h / 2
    d, a = np.hypot(dx, dy), np.degrees(np.arctan2(dx, dy)) + 180
    rgb = ramp(0.5 + 0.7 * (c.n(0.03, 331) - 0.5), ["CINDER", "LEAD_GREY", "SILICATE_DARK"])
    rgb = mix(rgb, "NEAR_BLACK", ((np.abs(d - 0.034) < 0.0068) & (np.abs((a % 30) - 15) < 9) & (a > 30)) * 1.0)
    return mix(rgb, "WHITEWASH_DARK", (d < 0.014) * 0.9)


def holder(c, rgb):
    """A tea glass in its metal holder: pressed leaves on the tin, dried tea in the glass above it."""
    if c.face != "skin":
        return rgb
    up = c.P[..., 1] - c.P[..., 1].min()
    tin = ramp(0.45 + 1.1 * (c.n(0.013, 341, 1) - 0.5) + 0.2 * (c.fine - 0.5), ["COAL", "LEAD_GREY", "SILICATE", "SILICATE_LIGHT"])
    glass = ramp(0.45 + 0.6 * (c.n(0.03, 342) - 0.5), ["WOOD_DARK", "GLASS_DIRTY", "GLASS_BLOCK"])
    glass = mix(glass, "WOOD_DARK", (np.abs(up - 0.085) < 0.005) * 0.9)
    return np.where((up < 0.068)[..., None], tin, glass)


def clock_face(r, cy):
    def f(c, rgb):
        if c.face != "cap1":
            return rgb
        x, y = c.P[..., 0], c.P[..., 1] - cy
        d, a = np.hypot(x, y), np.degrees(np.arctan2(x, y)) % 360
        face = ramp(0.68 + 0.6 * (c.n(0.10, 351, 3) - 0.5) + 0.10 * (c.fine - 0.5), ["WALLPAPER", "WALLPAPER_LIGHT", "PLASTER", "WHITEWASH_LIGHT"])
        big = np.abs(((a + 15) % 30) - 15) < np.where((a + 15) % 90 < 30, 4.5, 2.6)
        face = mix(face, "TAR", ((d > r * 0.66) & (d < r * 0.84) & big) * 0.95)
        face = mix(face, "TAR", ((d > r * 0.79) & (d < r * 0.84) & (np.abs(((a + 3) % 6) - 3) < 1.0)) * 0.8)
        face = mix(face, "WALLPAPER_DARK", ss(r * 0.25, 0.0, r * 0.88 - d + 0.05 * (c.n(0.05, 352) - 0.5)) * 0.6)        # dirt creeps in from the rim
        face = mix(face, "WOOD_DARK", (np.abs(x - 0.05) < 0.007) * (y < -0.04) * (c.fine > 0.3) * 0.5)
        return np.where((d < r * 0.90)[..., None], face, rgb)
    return f


def ragged(c, k=0.03, seed=361):
    """1 inside a torn edge, 0 outside."""
    return (c.edge + k * (c.n(0.05, seed, 2, True) - 0.45) * 2 > 0).astype(float)


def stain(names, seed, reach=0.72):
    """A flat patch on the floor: hard ragged rim, holes in it, darker where it dried last."""
    def f(c, rgb):
        du, dv = (c.u / c.w - 0.5) * 2, (c.v / c.h - 0.5) * 2
        q = np.hypot(du, dv) + 0.95 * (c.n(0.30, seed, 3) - 0.5) + 0.25 * (c.n(0.05, seed + 1, 2) - 0.5)
        q = np.where(np.maximum(np.abs(du), np.abs(dv)) > 0.97, 9.0, q)
        rgb = ramp(0.45 + 0.9 * (c.n(0.10, seed + 2, 3) - 0.5) + 0.3 * (c.fine - 0.5), names)
        rgb = mix(rgb, names[0], (q > reach - 0.08) * 0.6)
        return rgb, ((q < reach) & (c.n(0.022, seed + 3, 1) < 0.80)).astype(float)
    return f


def wall(c, side="S", windows=(), **_):
    """The inner face of one whole wall: dirty green oil paint up to about 1.5 m, a brush line, worn whitewash over it, both coming off
    down to the concrete behind (see-through there). windows = (a0, a1, y0, y1) along the wall: the paint has let go round every frame,
    it never comes nearer than 0.3 m to it."""
    P = c.P
    y = P[..., 1]
    a = P[..., 0] if side in "SN" else P[..., 2]
    big, mid, small = c.n(0.8, 371, 3), c.n(0.20, 372, 3), c.n(0.05, 373, 2)
    line = 1.50 + 0.010 * np.sin(a * 2.1) + 0.012 * (c.n(0.10, 374) - 0.5)
    oil = ramp(0.48 + 0.55 * (big - 0.5) + 0.35 * (mid - 0.5) + 0.15 * (c.fine - 0.5), ["OIL_GREEN_DARK", "GUARD_GREEN", "PAINT_GREEN_FADED", "TILE_GREEN_GREY"])
    lime = ramp(0.40 + 0.75 * (big - 0.5) + 0.35 * (mid - 0.5) + 0.12 * (c.fine - 0.5), ["SILICATE_DARK", "WHITEWASH_DARK", "SILICATE_LIGHT", "PLASTER"])
    rgb = np.where((y < line)[..., None], oil, lime)
    rgb = mix(rgb, "LAMPERIA_LINE", (np.abs(y - line) < 0.014) * (small < 0.72) * 0.9)
    rgb = mix(rgb, "TAR", ss(0.45, 0.02, y + 0.35 * (mid - 0.5)) * 0.65)                                  # mops and boots
    top = ss(2.5, 3.3, y + 0.7 * (big - 0.5))
    rgb = mix(rgb, "SOOT", top * 0.55)
    wet = c.n((0.10, 3.5, 0.10), 375, 2)
    rgb = mix(rgb, "WOOD_DARK", ss(0.66, 0.74, wet) * ss(0.8, 3.0, y) * (c.fine > 0.2) * 0.55)
    crack = np.abs(c.n(0.9, 376, 2) - 0.5)
    rgb = mix(rgb, "TAR", (crack < 0.0028) * 0.8)
    gone = 0.60 * c.n(0.42, 377, 3) + 0.28 * mid + 0.12 * small + 0.16 * ss(0.66, 0.74, wet)              # how ready it is to fall
    near = np.full(y.shape, 9.0)
    for a0, a1, y0, y1 in windows:
        near = np.minimum(near, np.hypot(np.maximum(np.maximum(a0 - a, a - a1), 0), np.maximum(np.maximum(y0 - y, y - y1), 0)))
    gone = gone + 0.45 * ss(0.62, 0.32, near)
    keep = (gone < 0.68) & (near > 0.315 + 0.30 * np.maximum(c.n(0.30, 378, 3) - 0.42, 0))
    lip = keep & ~np.roll(keep, 3, 0)
    rgb = mix(rgb, "SILICATE_LIGHT", lip * 0.30)
    return mix(rgb, "TAR", (keep & ~np.roll(keep, -3, 0)) * 0.6), keep.astype(float)
