"""Paint for the dead bridge crane of the bogie hall (#1177, depot_crane_shapes.py): material `crane`.

Grey paint over red lead, flaked to rust; rivets in rows, rust running down from some of them; years of dust on everything that faces up;
black grease where it turned. The cabin is old loco green. All laid out by the place on the crane, so nothing repeats. Palette names only.
"""
import numpy as np
import cellar_props_kit as kit
from cellar_props_kit import _hash, mix, n3, ramp

GREY = ("CONCRETE_DARK", "CINDER")
GREEN = ("LOCO_GREEN", "LOCO_GREEN")


def num(a, s):
    a = np.floor(a)
    return _hash(a, np.zeros_like(a), np.zeros_like(a), s)


def dust(c, rgb, k=1.0):
    """A grey blanket on top, thin where something slid or dripped."""
    if c.N[..., 1].mean() < 0.6:
        return rgb
    t = 0.6 * c.n(0.5, 301, 3) + 0.4 * c.n(0.06, 302, 2) + 0.2 * (c.fine - 0.5)
    rgb = mix(rgb, ramp(c.fine, ["CINDER", "DIRT", "MORTAR_GREY"]), (t > 0.30) * 0.6 * k)
    return mix(rgb, ramp(c.fine, ["DIRT", "MORTAR_GREY", "SILICATE_DARK"]), (t > 0.52) * 0.6 * k)


def old(c, paint=GREY, amount=0.55, lead=0.5):
    """Flaked paint, red lead showing at the edge of a flake, rust below."""
    t = 0.50 + 0.5 * (c.n(0.9, 311, 3) - 0.5) + 0.35 * (c.n(0.12, 312, 2) - 0.5) + 0.14 * (c.fine - 0.5)
    skin = ramp(t, [paint[1], paint[0], paint[0]])
    hold = 0.5 * c.n((0.8, 0.5, 0.8), 313, 3) + 0.35 * c.n(0.10, 314, 2) + 0.15 * c.fine
    hold = hold + 0.13 * (c.edge < 0.02) + 0.06 * (c.edge < 0.05)
    lim = 0.72 - 0.42 * amount
    bare = hold > lim
    rgb = mix(skin, ramp(0.4 + 0.5 * (c.fine - 0.5), ["OXIDE_RED", "RUST", "RUST"]), (hold > lim - 0.03) * lead)
    rust = ramp(0.5 + 0.9 * (c.n(0.16, 315, 3) - 0.5) + 0.25 * (c.fine - 0.5), ["COAL", "SOOT", "RUST", "RUST", "OXIDE_RED"])
    rgb = mix(rgb, "SOOT", (c.n((0.7, 0.35, 0.7), 316, 3) > 0.58) * 0.4)
    rgb = np.where(bare[..., None], rust, rgb)
    return rgb, bare


def soft_runs(c, rgb, seed, top, along, many=0.66, long=0.5):
    """Rust tongues hanging from the height `top`, each its own length."""
    d = top - (c.P[..., 1])
    a = along
    n = num(a / 0.045, seed)
    reach = long * np.clip(n - many, 0, 1) / (1 - many)
    on = (d > 0) & (d < reach) & (c.fine > 0.12)
    return mix(rgb, ramp(c.fine, ["SOOT", "RUST", "OXIDE_RED"]), on * 0.6)


def rivets(c, rgb, a, b, pitch, seed, r=0.0155, run=True):
    """A row of heads: a = along the row, b = height over the row. Pale above, dark below, some weeping rust."""
    i = np.floor(a / pitch)
    own = num(i, seed)
    u = a - (i + 0.5) * pitch
    d = np.hypot(u, b)
    if run:
        weep = (np.abs(u) < 0.011) & (b < 0) & (b > -0.30 * np.clip(own - 0.45, 0, 1) / 0.55 - 0.02) & (own > 0.45)
        rgb = mix(rgb, ramp(c.fine, ["RUST", "OXIDE_RED", "RUST"]), weep * (c.fine > 0.15) * 0.7)
    gone = (own > 0.965)
    rgb = mix(rgb, "COAL", (np.hypot(u, b + 0.006) < r * 1.35) * 0.75)
    head = (d < r) & ~gone
    rgb = mix(rgb, ramp(0.55 + 0.35 * own + 0.25 * np.sign(b), ["SOOT", "RUST", "CINDER", "LEAD_GREY", "MORTAR_GREY"]), head * 0.95)
    return rgb


def place(c, at):
    P = c.P + at
    return P[..., 0], P[..., 1], P[..., 2]


def web(c, at, look, rows, girder, **_):
    x, y, z = place(c, at)
    rgb, bare = old(c, GREY, look["rust"])
    out = c.N[..., 2].mean()
    if abs(out) < 0.5:
        return rgb
    rgb = soft_runs(c, rgb, 321 + girder, rows[1] - 0.05, x)
    angle = (y < rows[0] + 0.045) | (y > rows[1] - 0.045)         # the angle irons that hold web and flange together
    rgb = mix(rgb, "SOOT", angle * 0.28)
    for k in (rows[0] + 0.045, rows[1] - 0.045):
        rgb = mix(rgb, "COAL", (np.abs(y - k) < 0.007) * 0.75)
    for s in look["splices"]:                                     # plates over the joints of the web
        w = np.abs(x - s)
        rgb = mix(rgb, "MORTAR_DARK", (w < 0.16) * ~angle * 0.35)
        rgb = mix(rgb, "COAL", (np.abs(w - 0.16) < 0.008) * ~angle * 0.7)
        for e in (-0.11, 0.11):
            on = (np.abs(x - s - e) < 0.03) & ~angle
            rgb = np.where(on[..., None], rivets(c, rgb, y, x - s - e, 0.085, 331 + int(s * 9), run=False), rgb)
    rgb = rivets(c, rgb, x, y - rows[0], 0.105, 341 + girder)
    rgb = rivets(c, rgb, x, y - rows[1], 0.105, 351 + girder)
    if (girder == 0) == (out < 0):                                 # the load, by hand and stencil, half gone
        flip = 1 if out > 0 else -1
        u0, v0 = (c.w / 2 + 1.30 if flip < 0 else c.w / 2 - 1.6), c.h / 2 - 0.14
        ink = c.text("5", u0, v0, 0.17, 0.042, 5, 0.0) + c.text("Т", u0 + 0.30, v0, 0.17, 0.042, 6, 0.0)
        left = (c.n(0.07, 361, 2) * 0.6 + c.n(0.3, 362, 2) * 0.4 < 0.60) & ~(bare & (c.fine > 0.35)) & (c.fine > 0.12)
        rgb = mix(rgb, "SILICATE", np.clip(ink, 0, 1) * left * 0.9)
    return rgb


def runweb(c, at, look, ends, **_):
    x, y, z = place(c, at)
    rgb, _b = old(c, GREY, look["rust"] + 0.12)
    rgb = soft_runs(c, rgb, 371 + int(x.mean() > 0), y.max() - 0.01, z, 0.6, 0.3)
    e = np.minimum(z - ends[0], ends[1] - z)                      # fish plates at the joints
    rgb = mix(rgb, "COAL", ((np.abs(e - 0.22) < 0.01) | (e < 0.008)) * 0.8)
    for k in (0.07, 0.16):
        rgb = np.where((np.abs(e - k) < 0.035)[..., None], rivets(c, rgb, y, e - k, 0.1, 375, run=False), rgb)
    return rgb


def flange(c, at, look, rows=None, **_):
    x, y, z = place(c, at)
    rgb, _b = old(c, GREY, look["rust"] + 0.08)
    if c.h > 0.1 or c.w < 0.35:                                     # the wide sides: two rows of heads
        along, across = (x, z) if c.w > 3 and rows else (z, x)
        mid = (across.max() + across.min()) / 2
        wide = across.max() - across.min()
        for s in (-1, 1):
            rgb = np.where((np.sign(across - mid) == s)[..., None], rivets(c, rgb, along, across - mid - s * wide * 0.30, 0.105, 381 + s, run=False), rgb)
    if c.N[..., 1].mean() < -0.5:
        rgb = mix(rgb, "SOOT", (c.n((0.5, 9, 0.5), 383, 3) > 0.55) * 0.4)
    return dust(c, rgb)


def rail(c, at, look, **_):
    """The head once shone, now brown; black grease in its corners."""
    rgb = kit.rust(c, 0.03)
    if c.N[..., 1].mean() > 0.6:
        run = np.minimum(c.v, c.h - c.v) if c.ch.grain == "u" else np.minimum(c.u, c.w - c.u)
        rgb = mix(rgb, ramp(c.fine, ["LEAD_GREY", "MORTAR_GREY"]), (run > 0.014) * (c.n((0.4, 1, 0.4), 391, 3) > 0.42) * 0.55)
        return dust(c, rgb, 0.45)
    return mix(rgb, "COAL", (c.n(0.3, 392, 2) > 0.45) * 0.55)


def plate(c, at, look, **_):
    x, y, z = place(c, at)
    rgb, _b = old(c, GREY, look["rust"] + 0.1)
    if min(c.w, c.h) > 0.06:
        q = np.minimum(np.minimum(c.u, c.w - c.u), 9)
        for v in (0.045, c.h - 0.045):
            d = np.hypot(q - min(0.04, c.w / 2), c.v - v)
            rgb = mix(rgb, "COAL", (d < 0.02) * 0.7)
            rgb = mix(rgb, ramp(c.fine, ["RUST", "CINDER", "LEAD_GREY"]), (d < 0.014) * 0.9)
    rgb = soft_runs(c, rgb, 401, y.max() - 0.03, x + z, 0.55, 0.25)
    return dust(c, rgb)


def side(c, at, look, **_):
    """Channels of the carriages and the trolley: paint, and grease thrown by the wheels at their ends."""
    x, y, z = place(c, at)
    rgb, _b = old(c, GREY, look["rust"])
    if c.w > 1:
        rgb = rivets(c, rgb, c.u, (c.h / 2 - c.v) - c.h * 0.28, 0.14, 411)
        e = np.minimum(c.u, c.w - c.u)
        rgb = mix(rgb, "COAL", (e + 0.35 * (c.n(0.1, 412, 3) - 0.5) < 0.20) * 0.7)
    rgb = soft_runs(c, rgb, 413, y.max() - 0.02, x + z, 0.6, 0.22)
    return dust(c, rgb)


def grease(c, at, look, k=0.75, **_):
    rgb = mix(kit.rust(c, -0.1), ramp(c.n(0.05, 421, 2), ["COAL", "TAR", "SOOT"]), (c.n(0.09, 422, 3) > 1 - k) * 0.9)
    shine = (c.n((0.05, 0.02, 0.05), 423, 1) > 0.80) & (c.fine > 0.5)
    return dust(c, mix(rgb, "LEAD_GREY", shine * 0.4), 0.5)


def greasy(c, at, look, **_):
    return grease(c, at, look, 0.5)


def wheel(c, at, look, **_):
    if c.ch.disc:                                                  # a cast disc: hub, five ribs, rim
        q = c.ch.disc["r"]
        a, b = c.u - q, c.v - q
        d = np.hypot(a, b) / q
        spoke = np.abs(((np.arctan2(b, a) * 5 / 2 / np.pi) % 1) - 0.5) < 0.10 + 0.05 / np.maximum(d, 0.2)
        rgb = mix(kit.rust(c, -0.1), "SOOT", np.full(d.shape, 0.45))
        rgb = mix(rgb, "COAL", ((d > 0.36) & (d < 0.78) & ~spoke) * 0.72)
        rgb = mix(rgb, "COAL", (c.n(0.05, 431, 2) + 0.5 * (0.5 - d) > 0.56) * 0.75)
        return mix(rgb, "LEAD_GREY", (d > 0.88) * (c.n(0.04, 432, 1) > 0.5) * 0.45)
    return mix(grease(c, at, look, 0.45), "LEAD_GREY", (c.n((0.08, 0.02, 0.08), 433, 2) > 0.66) * 0.4)


def drum(c, at, look, **_):
    """Rope laid turn by turn, black with grease, dust on its upper side."""
    if c.ch.disc:
        return grease(c, at, look, 0.55)
    x, y, z = place(c, at)
    w = x / 0.027
    lay = (w % 1)
    rgb = ramp(0.35 + 0.4 * (1 - np.abs(lay - 0.5) * 2) + 0.3 * (num(w, 441) - 0.5) + 0.2 * (c.fine - 0.5), ["COAL", "TAR", "SOOT", "CINDER", "LEAD_GREY"])
    rgb = mix(rgb, "RUST", (c.n((0.05, 0.12, 0.12), 442, 3) > 0.60) * 0.55)
    end = np.minimum(x - x.min(), x.max() - x)
    rgb = np.where((end < 0.034)[..., None], kit.rust(c, -0.05), rgb)
    return mix(rgb, ramp(c.fine, ["DIRT", "MORTAR_GREY"]), (c.N[..., 1] > 0.55) * (c.n(0.05, 443, 2) > 0.35) * 0.5)


def rope(c, at, look, **_):
    x, y, z = place(c, at)
    lay = ((y * 30 + c.u * 60) % 1) < 0.4
    rgb = ramp(0.45 + 0.5 * (c.n((1, 0.4, 1), 451, 2) - 0.5) + 0.3 * (c.fine - 0.5), ["TAR", "SOOT", "CINDER", "LEAD_GREY"])
    return mix(rgb, "COAL", lay * 0.6)


def case(c, at, look, **_):
    """Cast casings: old grey-green, oil creeping from the split."""
    rgb, _b = old(c, ("PAINT_GREEN_FADED", "LEAD_GREY"), 0.35)
    if abs(c.N[..., 1].mean()) < 0.6:
        oil = c.v + 0.30 * (c.n((0.05, 0.4, 0.05), 461, 3) - 0.5) < c.h * 0.42
        rgb = mix(rgb, "COAL", oil * 0.72)
    for p in (0.035, c.w - 0.035):
        rgb = mix(rgb, "COAL", (np.hypot(c.u - p, (c.v % 0.13) - 0.065) < 0.013) * 0.8)
    return dust(c, rgb)


def motor(c, at, look, **_):
    """Ribs along the barrel, soot round the brushes, a pale plate that nobody can read."""
    x, y, z = place(c, at)
    rgb, _b = old(c, ("PAINT_GREEN_FADED", "LEAD_GREY"), 0.42)
    if c.ch.disc:
        r = c.ch.disc["r"]
        return mix(rgb * 0.7, "COAL", (np.hypot(c.u - r, c.v - r) < r * 0.55) * 0.7)
    mid = (x > x.min() + 0.06) & (x < x.max() - 0.09)
    rgb = mix(rgb, "COAL", mid * ((c.u / 0.036) % 1 < 0.34) * 0.75)
    rgb = mix(rgb, "COAL", ((x > x.max() - 0.15) & (c.n(0.05, 471, 2) > 0.4)) * 0.7)
    return mix(rgb, ramp(c.fine, ["DIRT", "MORTAR_GREY"]), (c.N[..., 1] > 0.6) * (c.n(0.06, 472, 2) > 0.3) * 0.55)


def cupboard(c, at, look, **_):
    rgb, _b = old(c, ("PAINT_GREEN_FADED", "LEAD_GREY"), 0.4)
    e = np.abs(np.minimum(np.minimum(c.u, c.w - c.u), np.minimum(c.v, c.h - c.v)) - 0.03) < 0.006
    rgb = mix(rgb, "COAL", e * 0.7)
    slots = (np.abs(c.v - c.h * 0.7) < 0.05) & ((c.v / 0.025) % 1 < 0.45) & (c.u > c.w * 0.25) & (c.u < c.w * 0.75)
    return dust(c, mix(rgb, "COAL", slots * 0.85))


def cheek(c, at, look, **_):
    """The block's plates, once striped black and grey so people saw it coming."""
    x, y, z = place(c, at)
    rgb, _b = old(c, ("MORTAR_GREY", "MORTAR_DARK"), 0.42, 0.3)
    band = ((x + y) / 0.11 % 1 < 0.5) & (c.n(0.05, 481, 2) < 0.62)
    rgb = mix(rgb, "COAL", band * 0.6)
    d = np.hypot(c.u - c.w / 2, c.v - c.h * 0.36)
    rgb = mix(rgb, "COAL", (d + 0.06 * (c.n(0.04, 482, 2) - 0.5) < 0.065) * 0.85)
    return soft_runs(c, rgb, 483, y.max() - 0.12, x, 0.5, 0.25)


def hook(c, at, look, **_):
    """Forged: dark brown, worn bright inside the bowl where the slings lay."""
    x, y, z = place(c, at)
    rgb = mix(kit.rust(c, -0.02), "TAR", (c.n(0.07, 491, 2) > 0.62) * 0.55)
    bowl = np.hypot(x - look["hookAt"][0], y - look["hookAt"][1])
    inside = (bowl < 0.088) & (y < look["hookAt"][1] + 0.02)
    return mix(rgb, ramp(c.fine, ["LEAD_GREY", "MORTAR_GREY"]), inside * (c.n(0.03, 492, 2) > 0.3) * 0.6)


def green(c, at, look, side="", inner="", **_):
    """The cabin's sheets: loco green, flaked in scales, rusted through along the floor; pale and sooty inside."""
    x, y, z = place(c, at)
    rgb, _b = old(c, ("LOCO_GREEN", "PAINT_GREEN_FADED"), look["cabinRust"], 0.25)
    fade = c.n(0.4, 501, 3) > 0.62
    rgb = mix(rgb, "PAINT_GREEN_FADED", fade * 0.35)
    if c.w < 0.2:
        return soft_runs(c, rgb, 502, y.max(), x + z, 0.7, 0.5)
    if c.face == inner:
        rgb = mix(rgb, "SOOT", 0.35 + 0.3 * (c.n(0.3, 503, 2) > 0.5))
        return rgb
    low = y - y.min()
    rgb = np.where((low + 0.3 * (c.n(0.08, 504, 3) - 0.5) < 0.06)[..., None], kit.rust(c, 0.0), rgb)
    rgb = rivets(c, rgb, c.u, (c.h - 0.035) - c.v, 0.125, 505 + ord(side or "A"), 0.011)
    rgb = rivets(c, rgb, c.u, 0.035 - c.v, 0.125, 515 + ord(side or "A"), 0.011)
    if side == "S":                                                # the door the driver used: black where hands and boots went
        for u in (c.w * 0.18, c.w * 0.80):
            rgb = mix(rgb, "COAL", (np.abs(c.u - u) < 0.008) * 0.85)
        hand = np.hypot(c.u - c.w * 0.28, (c.v - 0.10) * 0.8) + 0.10 * (c.n(0.05, 506, 2) - 0.5)
        rgb = mix(rgb, "SOOT", (hand < 0.10) * 0.6)
        rgb = mix(rgb, "COAL", ((np.abs(c.u - c.w * 0.26) < 0.055) & (np.abs(c.v - 0.10) < 0.010)) * 0.95)
    return rgb


def window(cfg):
    """One side of the cabin's glazing as a single picture: bars, panes dull with dirt, some smashed to the putty.
    cfg = [panes across, panes down, which are out (row * across + column), which are only cracked]."""
    across, down, out, cracked = cfg

    def f(c, rgb):
        w, h, bar = c.w, c.h, 0.016
        fr = 0.035
        u, v = (c.u - fr) / (w - 2 * fr) * across, (c.v - fr) / (h - 2 * fr) * down
        i, j = np.clip(np.floor(u), 0, across - 1), np.clip(np.floor(v), 0, down - 1)
        du = np.abs(u - np.round(u)) * (w - 2 * fr) / across
        dv = np.abs(v - np.round(v)) * (h - 2 * fr) / down
        solid = (du < bar / 2 + 0.003) | (dv < bar / 2 + 0.003) | (u < 0) | (v < 0) | (u > across) | (v > down)
        frame, _b = old(c, ("LOCO_GREEN", "PAINT_GREEN_FADED"), 0.55, 0.25)
        k = j * across + i
        t = 0.45 + 0.6 * (c.n(0.22, 521, 3) - 0.5) + 0.35 * (c.v / h - 0.5) + 0.16 * (c.fine - 0.5) + 0.12 * (_hash(i, j, j * 0, 522) - 0.5)
        glass = ramp(t, ["COAL", "TAR", "TAR", "GLASS_DIRTY", "CINDER"])
        glass = mix(glass, "CINDER", (c.n((0.025, 0.5, 0.025), 523, 2) > 0.76) * 0.4)
        edge = np.minimum(du, dv)
        glass = mix(glass, "DIRT", (edge < 0.025) * (c.fine > 0.35) * 0.45)
        alpha = np.ones(c.u.shape)
        cu, cv = (u - i - 0.5), (v - j - 0.5)
        ang = np.arctan2(cv, cu)
        for n in out:                                              # shards left in the putty
            on = k == n
            teeth = 0.34 + 0.13 * np.sign(np.sin(ang * (5 + n % 3) + n)) * _hash(np.floor(ang * 2.2 + n), i, j, 524) + 0.05 * np.sin(ang * 9 + n)
            hole = np.maximum(np.abs(cu), np.abs(cv)) < teeth
            alpha = np.where(on & hole, 0.0, alpha)
            glass = mix(glass, "SILICATE_DARK", (on & ~hole & (np.maximum(np.abs(cu), np.abs(cv)) < teeth + 0.05)) * 0.7)
        for n in cracked:
            a = (k == n) & (np.abs(((ang * 1.1 + n + 0.5 * np.hypot(cu, cv)) % 1.0) - 0.5) < 0.05)
            glass = mix(glass, "SILICATE_DARK", a * (c.fine > 0.3) * 0.28)
        return np.where(solid[..., None], frame, glass), np.where(solid, 1.0, alpha)
    return f


def roof(c, at, look, **_):
    rgb, _b = old(c, ("LOCO_GREEN", "PAINT_GREEN_FADED"), 0.6, 0.25)
    return dust(c, rgb, 1.1)


def floor(c, at, look, **_):
    x, y, z = place(c, at)
    rgb, _b = old(c, GREY, 0.75)
    if c.N[..., 1].mean() < -0.5:                                  # from below: two ribs and the damp between
        for u in (c.w * 0.3, c.w * 0.72):
            rgb = mix(rgb, "COAL", (np.abs(np.abs(c.u - u) - 0.03) < 0.007) * 0.8)
        return mix(rgb, "TAR", (c.n(0.25, 531, 3) > 0.58) * 0.5)
    return dust(c, rgb)


def inside(c, at, look, **_):
    return mix(old(c, GREY, 0.5)[0], "SOOT", np.full(c.u.shape, 0.3))


def column(c, at, look, **_):
    rgb = mix(old(c, ("PAINT_GREEN_FADED", "LEAD_GREY"), 0.35)[0], "SOOT", np.full(c.u.shape, 0.2))
    return mix(rgb, "COAL", (np.abs(c.v - 0.1) < 0.01) * 0.8) if not c.ch.disc else dust(c, rgb)


def seat(c, at, look, **_):
    """Oilcloth gone hard, split, its stuffing showing."""
    t = 0.45 + 0.6 * (c.n(0.08, 541, 3) - 0.5) + 0.2 * (c.fine - 0.5)
    rgb = ramp(t, ["COAL", "SOOT", "WOOD_DARK", "RUST"])
    return dust(c, mix(rgb, ramp(c.fine, ["DIRT", "WOOD", "MORTAR_GREY"]), (c.n((0.14, 0.05, 0.03), 542, 3) > 0.70) * 0.8), 0.6)


def knob(c, at, look, **_):
    return ramp(0.4 + 0.4 * (c.fine - 0.5), ["COAL", "TAR", "SOOT"])


TAGS = dict(web=web, runweb=runweb, flange=flange, rail=rail, plate=plate, side=side, grease=grease, greasy=greasy, wheel=wheel, drum=drum, rope=rope,
            case=case, motor=motor, cupboard=cupboard, cheek=cheek, hook=hook, green=green, roof=roof, floor=floor, inside=inside, column=column, seat=seat, knob=knob,
            bar=plate, pane=lambda c, **_: np.zeros(c.u.shape + (3,)))


def crane(c, tag, **o):
    return TAGS[tag](c, **o)
