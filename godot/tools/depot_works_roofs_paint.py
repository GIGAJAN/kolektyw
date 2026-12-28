"""Paint for the roofs of the works buildings and the tall chimney of depot 6 (#1175, depot_works_roofs_shapes.py): material `roofs`.

Roofs use the same photo pictures as every other roof of the depot (shaders/roof_wear.gdshader: textures/photo/roof_tar and rolling_*, 40 px a
metre, four states each), but laid out once over the whole roof: rows of sheets, repairs, puddles and the chimney's soot each lie in one place.
The chimney's bricks are the works walls' (depot_works_paint.py). Edges are hard, no blends. Colours: palette names only.
"""
import os
import numpy as np
from PIL import Image
import cellar_props_kit as kit
import depot_foundry_paint as F
import depot_works_paint as W
from cellar_props_kit import _hash, mix, ramp, ss

PPM = 40.0
_pics = {}


def photo(name, state, px, py):
    """Pixels of a roof picture; state per pixel: tar 0 weathered 1 pale 2 fresh or sooty 3 mossy, sheets 0 kept 1 pale 2 dirty 3 worst."""
    if name not in _pics:
        a = np.asarray(Image.open(os.path.join(F.HERE, "..", "textures", "photo", name + ".png")).convert("RGB"), float) / 255
        h = a.shape[0] // 2
        _pics[name] = np.stack([a[:h, :h], a[:h, h:], a[h:, :h], a[h:, h:]])
    q = _pics[name]
    return q[state, np.floor(py).astype(int) % q.shape[1], np.floor(px).astype(int) % q.shape[2]]


def h2(a, b, s):
    return _hash(np.floor(a), np.floor(b), np.zeros_like(a), s)


def sooty(c, rgb, black):
    """Soot in hard steps, its edges broken by the grain."""
    g = 0.25 * (c.fine - 0.5)
    rgb = mix(rgb, "SOOT", (black + g > 0.25) * 0.45)
    rgb = mix(rgb, "TAR", (black + g > 0.5) * 0.45)
    return mix(rgb, "COAL", (black + g > 0.75) * 0.5)


# ---------------------------------------------------------------- the chimney

def shaft(c, box=None, lying=0, **o):
    """Brick, black over the top quarter; outside the rain has run down from every hoop."""
    at = c.o["place"]
    y = c.P[..., 1]
    if box is None or lying:
        rgb = W.own_bricks(c, F.worn(c, 0.3))
    else:
        t = 2 * np.pi * c.P[..., 0] / box[1]                       # noise goes round with the wall: no seam in soot and stains
        r = box[1] / 2 / np.pi
        ring = np.stack([np.cos(t) * r + at.drift, y, np.sin(t) * r + at.drift * 0.7], -1)
        c.n = lambda cell, seed=0, octaves=2: kit.n3(ring, cell, seed, octaves)
        rgb = F.foundry(c, "works_wall", box=box, place=at, **o)
    out = y > at.outside
    smut = 0.6 * c.n((0.8, 3.0, 0.8), 803, 3) + 0.4 * c.n((0.12, 1.6, 0.12), 804, 2)        # as red and as dark as the walls round it
    rgb = mix(rgb, "MORTAR_DARK", np.full(y.shape, 0.24))
    rgb = mix(rgb, "BRICK_SOOT", (smut > 0.42) * np.where(out, 0.42, 0.25))
    rgb = mix(rgb, "SOOT", (smut > 0.60) * np.where(out, 0.40, 0.2))
    lick = 0.55 * (c.n((0.35, 2.6, 0.35), 801, 3) - 0.5) + 0.35 * (c.n((0.07, 1.1, 0.07), 802, 2) - 0.5)
    black = np.clip((y - at.soot[0]) / (at.soot[1] - at.soot[0]), 0, 1) * 0.95 + lick * 1.1
    rgb = sooty(c, rgb, np.where(out, black, 0.0) * (y > at.soot[0] - 3))
    for k in at.hoops:                                             # rust and damp under each hoop, longer in some places
        d = k - 0.04 - y
        long = 0.25 + 2.6 * np.clip(c.n((0.16, 9, 0.16), 811 + int(k * 7), 2) - 0.42, 0, 1)
        run = (d > 0) & (d < long) & (c.n((0.05, 0.8, 0.05), 812, 2) > 0.5)
        rgb = mix(rgb, ramp(c.fine, ["RUST", "OXIDE_RED", "SOOT"]), run * np.where(out, 0.55, 0.3))
    old = np.abs(y - at.mark) < 0.075                              # where the hoop sat before it slipped: clean brick between two rusty lines
    left = c.n((0.3, 9, 0.3), 813, 2) > 0.42
    rgb = mix(rgb, "RUST", (np.abs(np.abs(y - at.mark) - 0.07) < 0.02) * left * (c.fine > 0.3) * 0.7)
    rgb = mix(rgb, "BRICK_LIGHT", old * left * 0.12)
    wash = out & (y < at.soot[0] + 1.5) & (c.n((0.12, 5.0, 0.12), 821, 3) > 0.66)     # lime washed out of the joints
    rgb = mix(rgb, "MORTAR_GREY", wash * (c.fine > 0.25) * 0.3)
    if lying > 0:
        rgb = mix(rgb, "MOSS", (c.n(0.12, 822, 2) > 0.62) * 0.5)
    return rgb * (0.7 if lying < 0 else 1.0)


def hoop(c, **_):
    return mix(kit.rust(c, 0.02), "COAL", (c.n((0.25, 0.1, 0.25), 831, 2) > 0.62) * 0.5)


# ---------------------------------------------------------------- the sheets of the boiler works

def sheets(c, box, sheet, rows, rusty, tar, soot, name, **_):
    u, v = c.u, c.v
    px, py = np.floor(u * PPM), np.floor(v * PPM)
    i = np.floor(u / sheet)
    r = np.clip(np.searchsorted(rows, v, "right") - 1, 0, len(rows) - 2).astype(float)
    top = np.array(rows)[r.astype(int)]
    s = 851 + ord(name)
    own, own2 = h2(i, r, s), h2(i, r, s + 1)
    fu = u - i * sheet
    wide = 0.55 * c.n(1.9, 852, 3) + 0.45 * c.n((0.25, 1.2, 0.25), 853, 3)
    # every sheet its own piece of the picture, most of them black with dirt, some worn paler
    ox, oy = px + np.floor(own * 200), py + np.floor(own2 * 200)
    k = wide + 0.30 * (own - 0.5) + 0.05 * (c.fine - 0.5)
    pick = np.select([k > 0.66, k > 0.52], [3, 0], 2)
    rgb = photo("rolling_steel", pick, ox, oy) * (0.72 + 0.20 * own2)[..., None]
    rgb = np.where(((own > 0.88) & (own2 > 0.35))[..., None], photo("rolling_red", np.where(k > 0.6, 3, 2), ox, oy) * 0.66, rgb)       # a few still have their red lead
    for a, b, many, high in rusty:
        on = (i >= a) & (i < a + many) & (r >= b) & (r < b + high)
        rgb = np.where(on[..., None], photo("rolling_rust", np.where(wide > 0.62, 0, np.where(wide > 0.36, 1, 2)), ox, oy) * (0.8 + 0.2 * own2)[..., None], rgb)
    # laps and seams: the edge of the upper sheet, its shadow, rust below it; the standing seams never quite straight
    d = v - top - 0.012 * np.sin(u * 5 + own * 6)
    below = (r > 0) & (d < 0.10 + 0.9 * np.clip(c.n((0.06, 9, 9), 861, 2) - 0.5, 0, 1))
    rgb = mix(rgb, ramp(c.fine, ["RUST", "OXIDE_RED", "RUST"]), below * (c.n((0.05, 0.3, 0.05), 862, 2) > 0.42) * 0.6)
    rgb = mix(rgb, "COAL", ((r > 0) & (d >= 0) & (d < 0.026)) * 0.85)
    rgb = mix(rgb, "LEAD_GREY", ((r < len(rows) - 2) & (np.array(rows)[r.astype(int) + 1] - v < 0.026)) * (c.n(0.2, 863, 2) > 0.5) * 0.55)
    lean = 0.025 * np.round(1.4 * np.sin(v * 1.3 + i * 2.1))
    e = np.minimum(np.abs(fu - lean), np.abs(fu - sheet - lean))
    seam = (e < 0.026) & (c.n((9, 0.5, 9), 864, 2) + 0.4 * (own - 0.5) < 0.72)
    rgb = mix(rgb, ramp(0.35 + 0.5 * (c.fine - 0.5) + 0.5 * (wide - 0.5), ["CINDER", "LEAD_GREY", "MORTAR_GREY"]), seam * 0.75)
    rgb = mix(rgb, "COAL", (np.abs(fu - lean - 0.0385) < 0.0125) * 0.7)
    nail = (np.hypot((fu - 0.18) % 0.17 - 0.085, d - 0.06) < 0.016) & (r > 0)
    rgb = mix(rgb, "RUST_BRIGHT", nail * 0.6)
    # repairs in tar paper, nailed over several sheets, black glue along the edge
    for a, b, many, high in tar:
        x0, x1, y0, y1 = a * sheet - 0.12, (a + many) * sheet + 0.17, rows[b] + 0.2, rows[min(b + high, len(rows) - 1)] - 0.12
        q = np.minimum(np.minimum(u - x0, x1 - u), np.minimum(v - y0, y1 - v)) + 0.09 * (c.n(0.22, 865 + a, 3) - 0.5)
        lay = photo("roof_tar", np.where(wide > 0.74, 1, np.where(wide > 0.46, 0, 2)), px + a * 31, py + a * 17)
        lap = np.abs((v - y0) - 0.95 - 0.02 * np.sin(u * 3)) < 0.03
        rgb = np.where((q > 0)[..., None], lay * np.where(lap, 0.55, 1.0)[..., None], rgb)
        rgb = mix(rgb, "COAL", ((q > -0.02) & (q < 0.05)) * 0.7)
        rgb = mix(rgb, "RUST_BRIGHT", ((np.abs(q - 0.075) < 0.014) & ((u + v) % 0.22 < 0.028)) * 0.7)
    foot = (box[3] - box[2]) - v
    moss = c.n(0.16, 866, 3) - 0.10 * np.clip(foot, 0, 3) + 0.18 * ((r > 0) & (d < 0.12))
    rgb = mix(rgb, ramp(0.2 + 0.6 * c.fine, ["GRASS_DARK", "MOSS", "MOSS_LIGHT"]), (moss > 0.62) * (c.fine > 0.2) * 0.7)
    far = np.hypot(u - soot[0], v - soot[1]) / soot[2]
    return sooty(c, rgb, 1.05 - far + 0.7 * (c.n((0.7, 1.3, 0.7), 867, 3) - 0.5))


def laths(c, box, **_):
    """The dark boards under a lost sheet, wet and a little apart."""
    y = c.v
    n = np.floor(y / 0.17)
    f = y - n * 0.17
    t = 0.36 + 0.35 * (h2(n, n * 0, 871) - 0.5) + 0.45 * (c.n((0.6, 0.03, 0.03), 872, 3) - 0.5) + 0.15 * (c.fine - 0.5)
    rgb = ramp(t, ["COAL", "TAR", "SOOT", "WOOD_DARK", "MORTAR_DARK"])
    rgb = mix(rgb, "COAL", (f < 0.024) * 0.9)
    return mix(rgb, "TAR", (np.minimum(y, np.minimum(c.u, c.w - c.u)) < 0.07) * 0.6)


def tin(c, amount=0.5, **_):
    """Old zinc-coated sheet at the edges: dull, eaten by rust from below."""
    t = 0.45 + 0.6 * (c.n(0.35, 881, 3) - 0.5) + 0.2 * (c.fine - 0.5)
    rgb = ramp(t, ["TAR", "CINDER", "LEAD_GREY", "MORTAR_GREY"])
    bad = 0.6 * c.n(0.5, 882, 3) + 0.4 * c.n(0.06, 883, 2) > 1 - amount
    return np.where(bad[..., None], kit.rust(c, 0.02), rgb)


def cap(c, **_):
    x = c.u % 1.42
    return mix(tin(c, 0.52) * 0.85, "COAL", (x < 0.03) * 0.8)


def fascia(c, **_):
    """Unpainted boards under the eave, green-black where the gutter leaked."""
    along = c.P[..., 0] if c.N[..., 2].mean() ** 2 + c.N[..., 1].mean() ** 2 > 0.5 else c.P[..., 2]
    t = 0.40 + 0.5 * (c.n((0.9, 0.02, 0.05), 891, 3) - 0.5) + 0.3 * (c.n(0.8, 892, 2) - 0.5) + 0.15 * (c.fine - 0.5)
    rgb = ramp(t, ["TAR", "SOOT", "MORTAR_DARK", "DIRT", "SILICATE_DARK"])
    rgb = mix(rgb, "COAL", (np.abs((along + 40) % 2.9 - 1.4) < 0.015) * 0.8)
    rgb = mix(rgb, "GRASS_DARK", (c.n((0.5, 0.2, 0.5), 893, 3) > 0.6) * 0.5)
    return rgb * (0.62 if c.N[..., 1].mean() < -0.5 else 1.0)


def strip(c, **_):
    n = c.n(0.5, 896, 3)
    return mix(photo("roof_tar", np.where(n > 0.62, 0, 2), c.u * PPM, c.v * PPM), "MOSS", (c.n(0.14, 897, 3) > 0.66) * 0.6)


# ---------------------------------------------------------------- the flat roof of the power station

def tar(c, box, patches, puddles, vents, soot, **_):
    """Rolls of tar paper from end to end: u across them, z along them. z grows upwards in the picture."""
    u, z = c.u, box[3] - c.v - (box[2])
    px, py = np.floor(u * PPM), np.floor(z * PPM)
    n1, n2 = c.n(2.6, 901, 3), c.n(0.5, 902, 3)
    a = u + 0.10 * np.sin(z * 0.45) + 0.05 * np.sin(z * 1.3 + 2)
    i = np.floor(a / 0.98)
    fa = a - i * 0.98
    roll = 5.3 + 3.0 * h2(i, i * 0, 903)                           # every roll ends somewhere else
    j = np.floor((z + 7 * h2(i, i * 0, 904)) / roll)
    fz = (z + 7 * h2(i, i * 0, 904)) - j * roll
    own = h2(i, j, 905)
    k = 0.6 * n1 + 0.4 * n2 + 0.30 * (own - 0.5) + 0.05 * (c.fine - 0.5)
    ox, oy = px + np.floor(own * 251), py + np.floor(h2(i, j, 906) * 251)
    rgb = photo("roof_tar", np.select([k > 0.63, k < 0.40], [1, 2], 0), ox, oy) * (0.88 + 0.24 * own)[..., None]
    glue = 0.035 + 0.05 * c.n((9, 0.25, 0.25), 907, 2) * (c.n((9, 1.1, 1.1), 908, 2) > 0.45)
    for f, g in ((fa, glue), (fz, 0.05)):
        rgb = mix(rgb, "COAL", (f < g) * 0.75)
        rgb = mix(rgb, "MORTAR_GREY", ((f >= g) & (f < g + 0.05)) * (c.fine > 0.45) * 0.35)
    blister = c.n(0.33, 909, 1)                                    # blisters: a pale crown, a dark foot
    rgb = mix(rgb, "MORTAR_GREY", (blister > 0.955) * (c.fine > 0.4) * 0.3)
    rgb = mix(rgb, "COAL", ((blister > 0.935) & (blister <= 0.955)) * 0.45)
    for x, y, r in puddles:                                        # dried up: silt inside, a pale rim for every time it shrank
        d = np.hypot(u - x, (z - y) * 0.8) / r + 0.55 * (c.n(0.9, 911, 3) - 0.5) + 0.10 * (n2 - 0.5)
        rgb = mix(rgb, ramp(0.5 + 0.9 * (c.n(0.10, 912, 2) - 0.5) + 0.3 * (c.fine - 0.5), ["CINDER", "DIRT", "MORTAR_GREY"]), (d < 0.93) * (c.fine > 0.15) * 0.42)
        for q, w, m in ((0.95, 0.035, 0.6), (0.72, 0.025, 0.45), (0.46, 0.02, 0.35)):
            rgb = mix(rgb, "SILICATE_DARK", (np.abs(d - q) < w) * (c.fine > 0.2) * m)
        rgb = mix(rgb, "MOSS", (d < 0.40) * (c.n(0.10, 913, 2) > 0.55) * 0.6)
    for m, (x, y, w, l, turn, fresh) in enumerate(patches):
        t = np.radians(turn)
        p, q = (u - x) * np.cos(t) + (z - y) * np.sin(t), (z - y) * np.cos(t) - (u - x) * np.sin(t)
        e = np.minimum(w / 2 - np.abs(p), l / 2 - np.abs(q)) + 0.07 * (c.n(0.2, 921 + m, 3) - 0.5)
        torn = (p > w * 0.28) & (q > l * 0.26) & (m % 2 == 0)      # a corner has come off
        e = np.where(torn, -1.0, e)
        lay = photo("roof_tar", np.where(k > 0.62 + 0.3 * fresh, 1, np.where(k < 0.25 + 0.5 * fresh, 2, 0)), px + 60 * m, py + 91 * m)
        rgb = np.where((e > 0)[..., None], lay * (0.95 - 0.12 * fresh), rgb)
        rgb = mix(rgb, "COAL", ((e > -0.05 - 0.04 * n2) & (e < 0.04)) * 0.75)
    for x, y in vents:
        d = np.hypot(u - x, z - y) + 0.25 * (n2 - 0.5)
        rgb = mix(rgb, "COAL", (d < 0.42) * 0.65)
        rgb = mix(rgb, "RUST", ((d >= 0.42) & (d < 0.6)) * (c.fine > 0.4) * 0.5)
    e = np.minimum(np.minimum(u, c.w - u), np.minimum(z, c.h - z)) # along the edge water stands: moss, and rust off the flashing
    rgb = mix(rgb, "RUST", (e < 0.55 + 0.7 * (c.n(0.25, 931, 2) - 0.5)) * (c.fine > 0.35) * 0.4)
    rgb = mix(rgb, ramp(0.2 + 0.6 * c.fine, ["GRASS_DARK", "MOSS", "MOSS_LIGHT"]), (c.n(0.22, 932, 3) - 0.16 * np.clip(e, 0, 3) > 0.52) * (c.fine > 0.2) * 0.75)
    x, y, r, wx, wz = soot                                         # the wind carries the soot one way, thin tongues of it further
    du, dz = u - x, z - y
    down, side = du * wx + dz * wz, dz * wx - du * wz
    far = np.hypot(np.where(down > 0, down * 0.52, down * 1.5), side * 1.05) / r
    return sooty(c, rgb, 1.15 - far + 0.75 * (c.n(0.9, 941, 3) - 0.5) + 0.25 * (n2 - 0.5))


def cast(c, step=0, **_):
    """The cornice: grey cast concrete, pale on its edges, black runs down every step, chipped to the gravel here and there."""
    t = 0.5 + 0.5 * (c.n((1.1, 0.3, 1.1), 950, 3) - 0.5) + 0.25 * (c.n(0.12, 957, 2) - 0.5) + 0.16 * (c.fine - 0.5)
    rgb = ramp(t, ["MORTAR_DARK", "CONCRETE_DARK", "SILICATE_DARK", "MORTAR_GREY"])
    if c.N[..., 1].mean() < -0.5:
        return mix(rgb * 0.62, "SOOT", (c.n(0.4, 951, 2) > 0.5) * 0.4)
    rgb = mix(rgb, "TAR", (c.n((0.16, 0.9, 0.16), 952, 3) > 0.66) * 0.45)
    edge = np.minimum(c.v, c.h - c.v)
    chip = (c.n(0.7, 953, 2) > 0.62) & (c.n(0.07, 958, 2) - 3.0 * edge > 0.42)          # broken edges, in groups
    rgb = mix(rgb, ramp(c.n(0.03, 954, 1), ["MORTAR_DARK", "SILICATE_DARK", "SILICATE"]), chip * 0.7)
    rgb = mix(rgb, "SILICATE", (c.v < 0.025) * (c.n(0.8, 955, 2) > 0.45) * 0.3)
    joint = np.abs((c.u + 0.4) % 2.35 - 1.1) < 0.012               # cast in lengths
    rgb = mix(rgb, "TAR", joint * 0.8)
    rust = c.n((0.10, 1.2, 0.10), 956, 2) > 0.72
    return mix(rgb, ramp(c.fine, ["RUST", "OXIDE_RED"]), rust * 0.45)


def flashing(c, **_):
    x = c.u % 1.9
    return mix(tin(c, 0.55), "COAL", (x < 0.028) * 0.7)


def dentil(c, **_):
    return W.tooth(c)


TAGS = dict(shaft=shaft, hoop=hoop, rung=hoop, iron=hoop, sheets=sheets, laths=laths, lip=cap, cap=cap, fascia=fascia, rafter=fascia, strip=strip, collar=strip, tar=tar, cast=cast, flashing=flashing,
            dentil=dentil, vent=tin, flue=F.flue, pipe=F.pipe)


def roofs(c, tag, **o):
    return TAGS[tag](c, **{k: v for k, v in o.items() if k not in ("place",)})
