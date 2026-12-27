"""The jetty of the angler's pond in depot 6 (#1155), his place at its end and what was thrown into the water, set "pond" of
bake_depot_props.py. Where: "things" in data/depot6/pond.json; the bottom under them: pond_ground.json. Placed by
scripts/depot6/depot6_pond.gd. Every piece stands round its own 0, 0 and is turned by its degrees (the jetty
runs along its own x), but y is the map's: 0 = the flat ground, the water
lies at -0.3. The top of the deck keeps to the collider (0.14) within 3 cm. Nothing here is worth carrying off.
"""
import json
import os
import numpy as np
from cellar_props_kit import A, mix, ramp, ss
from cellar_props_shapes import beam
from depot_infra_shapes import IRON, flat, grey_wood, tarred, tilt
from depot_wild_shapes import swallowed

DATA = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "data", "depot6")
WATER = -0.3
TOP = 0.14


def load(name):
    with open(os.path.join(DATA, name + ".json"), encoding="utf8") as f:
        return json.load(f)


class Bottom:
    """How high the ground lies under a point of a piece."""
    def __init__(self, at):
        g = load("pond_ground")
        self.h, self.x, self.z, self.cell = np.array(g["h"]), g["x0"] - at[0], g["z0"] - at[1], g["cell"]
        a = np.radians(at[2])                                      # turned as Depot6Pond.dress turns it: its own z looks along (sin, cos)
        self.s, self.c = np.sin(a), np.cos(a)

    def __call__(self, x, z):
        x, z = x * self.c + z * self.s, z * self.c - x * self.s
        i, j = int(round((x - self.x) / self.cell)), int(round((z - self.z) / self.cell))
        ok = 0 <= j < self.h.shape[0] and 0 <= i < self.h.shape[1]
        return float(self.h[j, i]) if ok else 0.0


def drowned(more=None, low=0.0):
    """What stands in the pond: black and slimy under the water and a hand above it, a pale line where the water stood in summer.
    low = how much closer to the water that line lies."""
    def f(c, rgb):
        if more:
            rgb = more(c, rgb)
        y = c.P[..., 1] + low + 0.10 * (c.n(0.07, 701, 2) - 0.5)
        rgb = mix(rgb, ramp(c.fine, ["COAL", "GUARD_BOOTS", "MUD"]), ss(-0.05, -0.17, y) * 0.9)
        rgb = mix(rgb, ramp(c.fine, ["GRASS_DARK", "MOSS", "GRASS_DULL"]), ss(-0.02, -0.14, y) * ss(0.50, 0.64, c.n(0.06, 702, 2)) * 0.75)
        return mix(rgb, ramp(c.fine, ["WOOL_DARK", "SILICATE_DARK"]), np.exp(-((y + 0.035) / 0.012) ** 2) * ss(0.35, 0.6, c.n(0.09, 703, 2)) * 0.6)
    return f


def trodden(c, rgb):
    """Boards grey from the weather, polished brown where he walks, mud carried on from the bank, green along the edges."""
    split = c.n((0.022, 0.05, 0.42), 710, 2)                      # the boards lie across: their splits run along z
    rgb = mix(rgb, ramp(0.60 + 0.8 * (c.n((0.12, 0.1, 0.6), 715, 3) - 0.45) + 0.2 * (c.fine - 0.5), ["LOCUST_POD", "MORTAR_DARK", "DIRT", "SILICATE_DARK", "WHITEWASH_DARK"]), 0.70 + 0 * split)
    rgb = mix(rgb, "COAL", ss(0.69, 0.76, split) * 0.6)
    x, z = c.P[..., 0], c.P[..., 2]
    up = ss(0.4, 0.9, c.N[..., 1])
    walk = up * ss(0.46, 0.18, np.abs(z) + 0.25 * (c.n(0.25, 711, 2) - 0.5))
    rgb = mix(rgb, ramp(0.5 + 0.8 * (c.n((0.05, 0.05, 0.4), 712, 2) - 0.5), ["WOOD_DARK", "WOOD", "DIRT"]), walk * 0.55)
    rgb = mix(rgb, ramp(c.fine, ["MUD", "GUARD_BOOTS", "WOOD_DARK"]), up * ss(2.6, 0.3, x + 1.6 * (c.n(0.2, 713, 3) - 0.5)) * 0.75)
    return mix(rgb, ramp(c.fine, ["GRASS_DARK", "MOSS", "GRASS_DULL"]), ss(0.40, 0.62, np.abs(z)) * ss(0.50, 0.62, c.n(0.08, 714, 3)) * 0.7)


def post(S, x, z, top, foot, r, lean, toward):
    """A round post driven in by hand: crooked, its head split and beaten broad."""
    S.frame((x, 0, z))
    S.B = tilt(lean, toward)
    m = (foot + top) / 2
    S.tube([(0, foot, 0), (0.02, m, -0.012), (0, top - 0.03, 0.01), (0, top, 0.012)], [r * 0.95, r, r * 0.93, r * 1.06], 7, "wood", tone="dark", bump=0.007, dens=0.75, decal=drowned(grey_wood),
           capmat=("stuff", dict(names="COAL WOOD_DARK MORTAR_DARK DIRT", decal=lambda c, rgb: mix(rgb, "COAL", ss(0.6, 0.68, c.n(0.03, 721, 2))))))
    S.frame()


def jetty(S, at):
    r = S.rng
    ground = Bottom(at)
    S.piece("jetty")
    # what carries it: two rows of posts, cross-pieces, sleepers along
    for x, side, top, lean, toward in ((1.25, -1, 0.10, 4, 250), (1.20, 1, 0.36, 7, 70), (3.10, -1, 0.42, 6, 285), (3.25, 1, 0.09, 3, 100), (4.75, -1, 0.10, 5, 230), (4.70, 1, 0.55, 9, 60), (6.12, -1, 0.30, 8, 300), (6.02, 1, 0.11, 6, 40)):
        z = side * r.uniform(0.70, 0.75)
        post(S, x, z, top, ground(x, z) - 0.25, r.uniform(0.060, 0.080), lean, toward)
    for x in (1.23, 3.18, 4.73, 6.02):
        beam(S, (x, -0.085, -0.80), (x + r.normal(0, 0.05), -0.085, 0.80), (0.11, 0.12), tone="dark", j=0.008, decal=drowned())
    for z in (-0.40, 0.38):
        for a, b, dz in ((0.9, 3.35, 0.02), (3.12, 4.95, -0.03), (4.70, 6.15, 0.04)):
            beam(S, (a, 0.028, z), (b, 0.028, z + dz), (0.12, 0.17), tone="dark", j=0.008, skip="", decal=drowned(tarred))
    # the first metre is three sleepers trodden into the bank
    for k, x in enumerate((0.13, 0.42, 0.72)):
        S.box((x, 0.045 + 0.008 * k, r.normal(0, 0.03)), (0.24, 0.17, 1.38 + 0.10 * (k % 2)), "wood", rot=(r.normal(0, 0.5), r.normal(0, 2.5), r.normal(0, 1.0)), j=0.008, skip="-y", tone="dark", decal=lambda c, rgb: trodden(c, tarred(c, rgb)))
    # boards across, no two alike; one is missing, one is snapped, the far end has sunk toward the south
    x, k = 0.88, 0
    while x < 6.24:
        w = min(r.uniform(0.115, 0.235), 6.31 - x)
        if w < 0.07:
            break
        far = ss(4.6, 6.3, np.array(x))
        y = TOP - 0.018 + r.uniform(-0.007, 0.006) - 0.012 * far
        tone = ("grey", "old", "grey", "dark", "brown", "grey", "old")[int(r.integers(7))]
        L0, L1 = -r.uniform(0.60, 0.80), r.uniform(0.60, 0.78)
        look = dict(tone=tone, j=0.005, dens=1.0, damp=0.12, dust=0.15, decal=trodden)
        if k == 15:                                                # gone: you look down at the black water
            x += w * 0.85
        elif k == 21:                                              # snapped, one half left
            S.box((x + w / 2, y, (L0 - 0.05) / 2 - 0.02), (w - 0.012, 0.034, -L0 - 0.08), "wood", rot=(1.0, 2, 0), taper=None, **look)
        else:
            S.box((x + w / 2, y, (L0 + L1) / 2), (w - 0.012, 0.034, L1 - L0), "wood", rot=(0.9 * far + r.normal(0, 0.35), r.normal(0, 1.5), r.normal(0, 0.7)), **look)
        x += w + r.uniform(0.0, 0.016)
        k += 1
    # the last board hangs over the edge by one nail; a half-rotten one lies along the side as a kerb
    S.box((6.41, -0.005, 0.10), (0.15, 0.032, 1.15), "wood", rot=(9, 7, -24), j=0.006, tone="grey", decal=drowned(grey_wood))
    beam(S, (3.5, 0.135, 0.71), (5.55, 0.115, 0.76), (0.05, 0.09), tone="old", j=0.007, decal=grey_wood)
    S.piece("posts")                                               # it was longer once
    g = Bottom(load("pond")["things"]["posts"])
    post(S, -0.05, 0.62, 0.02, g(0, 0.6) - 0.25, 0.068, 11, 25)
    post(S, 0.10, -0.60, -0.13, g(0, -0.6) - 0.25, 0.075, 6, 200)


# ================================================================ the angler's place

def quilted(c, rgb):
    """A padded work jacket: seams a hand apart, greasy dark where it is sat on, wadding out of a tear."""
    if c.face not in ("sheet", "+y"):
        return rgb
    seam = np.abs(((c.u + 0.01 * np.sin(c.v * 40)) / 0.042) % 1 - 0.5)
    rgb = mix(rgb, "COAL", ss(0.36, 0.46, seam) * 0.75)
    rgb = mix(rgb, ramp(c.fine, ["SOOT", "GUARD_BOOTS"]), ss(0.13, 0.03, np.hypot(c.u - c.w * 0.5, c.v - c.h * 0.55)) * 0.5)
    tear = ss(0.022, 0.014, np.hypot((c.u - c.w * 0.80) * 0.8, c.v - c.h * 0.30) + 0.012 * (c.n(0.015, 731) - 0.5))
    return mix(rgb, ramp(c.fine, ["WOOL_DARK", "WOOL"]), tear)


def seat(S):
    """An upturned crate with his padded jacket folded on it, a bucket, a jar of worms, the ends of a few nights' cigarettes."""
    r = S.rng
    y0 = TOP - 0.005
    S.piece("seat")
    S.frame((0, y0, -0.06), (0, 7, 0))
    W, H, D = 0.37, 0.27, 0.30
    old = dict(j=0.003, dens=1.5, damp=0.5, dust=0.2)
    for sx in (-1, 1):
        for sz in (-1, 1):
            S.box((sx * (W / 2 - 0.018), H / 2, sz * (D / 2 - 0.018)), (0.034, H - 0.02, 0.034), "wood", tone="dark", skip="-y+y", **old)
    for k, y in enumerate((0.045, 0.135, 0.222)):
        for s in (-1, 1):
            if (k, s) != (1, -1):                                  # a slat is kicked out on the water side
                S.box((r.normal(0, 0.004), y, s * D / 2), (W, 0.070, 0.012), "wood", rot=(0, 0, r.normal(0, 1.2)), tone=("grey", "dark", "old")[k], nails=(), **old)
            S.box((s * W / 2, y, 0), (0.012, 0.070, D), "wood", rot=(r.normal(0, 1.2), 0, 0), tone=("old", "grey", "dark")[k], **old)
    for z in (-0.10, 0.0, 0.10):
        S.box((0, H, z), (W + 0.012, 0.012, 0.092), "wood", rot=(0, r.normal(0, 1), 0), tone="grey", **old)
    coat = dict(names="GUARD_COAT_DARK GUARD_COAT SOOT GUARD_GREEN_DARK MUD", dens=1.6, damp=0, dust=0.25)
    for lay, (w, d, y, a) in enumerate(((0.37, 0.31, 0.012, 3), (0.35, 0.27, 0.052, -5))):                          # folded once, not neatly
        S.frame((0.005, y0 + H, -0.06), (0, 7 + a, 0))
        n = 7
        g = []
        for i in range(n):
            row = []
            for q in range(n):
                u, v = q / (n - 1) * 2 - 1, i / (n - 1) * 2 - 1
                lip = max(abs(u), abs(v)) ** 6
                row.append(A(u * w / 2 * (1 - 0.05 * v * v), y + 0.040 * (1 - lip) - 0.010 * np.exp(-(u * u + v * v) * 3) - 0.016 * lip + r.normal(0, 0.0025), v * d / 2 * (1 - 0.06 * u * u)))
            g.append(row)
        S.grid(g, "cloth", decal=quilted, **coat)
    S.box((0.19, -0.055, 0.03), (0.045, 0.19, 0.105), "cloth", rot=(4, 0, 7), j=0.008, taper=A(1.1, 1.0), **coat)   # a sleeve hangs down
    # the bucket: zinc gone dull, one side kicked in, a finger of black water in it
    S.frame((0.44, y0, -0.02), (2, 50, -2))
    zinc = dict(paint=("LEAD_GREY", "SILICATE_DARK"), amount=0.62, chips=0.8, dens=1.4, damp=0.7)
    prof = [(0.092, 0.0), (0.095, 0.012), (0.118, 0.13), (0.131, 0.235), (0.137, 0.240), (0.134, 0.250)]
    n0 = len(S.charts)
    S.lathe((0, 0, 0), prof, 10, "metal", caps=False, **zinc)
    S.lathe((0, 0, 0), [(0.088, 0.01), (0.128, 0.245)], 10, "metal", caps=False, solid=False, **dict(zinc, amount=0.45))
    S.charts[-1].nrm = -S.charts[-1].nrm
    S.lathe((0, 0.085, 0), [(0.104, 0.0), (0.104, 0.002)], 10, "stuff", names="NEAR_BLACK COAL DITCH_WATER", dust=0, solid=False)
    for c in S.charts[n0:n0 + 2]:                                  # the dent
        p = c.pts - S.at
        d = np.hypot(p[..., 0] - 0.05, p[..., 2] + 0.11) + 0.6 * np.abs(p[..., 1] - 0.17)
        c.pts = c.pts - (p * A(1, 0, 1)) * (0.32 * ss(0.15, 0.02, d))[..., None]
    arc = [(0.134 * np.cos(a), 0.238 - 0.055 * np.sin(a), 0.134 * 0.2 + 0.125 * np.sin(a)) for a in np.linspace(0, np.pi, 6)]
    S.tube(arc, 0.0055, 4, "metal", caps=False, solid=False, damp=0, dens=1.0, **IRON)                                  # the bail lies on the rim
    # worms in earth, in a jam jar
    S.frame((-0.30, y0, 0.10), (0, 0, 0))
    def glass(c, rgb):
        if c.face != "skin":
            return rgb
        lvl = c.h * 0.42 + 0.008 * np.sin(c.u * 50)
        earth = ramp(c.n(0.012, 741, 2, True), ["COAL", "MUD", "WOOD_DARK", "MUD", "GUARD_SKIN_DRIED_SHADE"])
        rgb = np.where((c.v > lvl)[..., None], earth, ramp(c.fine, ["GLASS_DIRTY", "OIL_GREEN_DARK", "FLOOR_DARK"]))
        return mix(rgb, "WHITEWASH_DARK", c.rect(c.w * 0.10, c.h * 0.12, c.w * 0.15, c.h * 0.8, 0.004) * 0.6)
    S.lathe((0, 0, 0), [(0.040, 0), (0.043, 0.012), (0.043, 0.092), (0.034, 0.105), (0.035, 0.122)], 8, "stuff", names="GLASS_DIRTY FLOOR_DARK", dens=2.0, decal=glass, damp=0, dust=0.3,
            capmat=("stuff", dict(names="COAL MUD", dust=0)))
    S.frame((-0.36, y0 + 0.004, 0.20), (0, 25, 4))                  # its lid beside it
    S.lathe((0, 0, 0), [(0.036, 0), (0.036, 0.009)], 8, "metal", damp=0, dens=1.6, solid=False, **IRON)
    S.frame()
    for i in range(7):                                             # butts, trodden flat, all in front of the crate
        q, a = A(r.uniform(-0.28, 0.34), y0 + 0.006, r.uniform(0.17, 0.40)), r.uniform(0, 180)
        d = flat(a) * 0.017
        beam(S, q - d, q + d, (0.007, 0.011), mat="stuff", names="PAPER WALLPAPER_LIGHT WOOL" if i % 3 else "VARNISH_LIGHT WOOL_DARK", solid=False, damp=0.3, dust=0, dens=1.4)


def rod(S):
    """A hazel stick with the bark on, laid in a forked twig, a length of line, half a bottle cork for a float. Left in, as if for a minute."""
    y0 = TOP - 0.005
    S.piece("rod")
    bark = dict(names="GUARD_BOOTS LOCUST_POD WOOD_DARK MORTAR_DARK DIRT", cell=0.05, damp=0, dust=0.1, dens=0.9)
    fork = A(1.32, y0 + 0.30, 0.02)
    S.tube([(1.34, y0 - 0.22, 0.05), (1.33, y0 + 0.05, 0.035), fork - A(0, 0.055, 0)], [0.013, 0.012, 0.012], 5, "stuff", **bark)   # wedged between two boards
    for s in (-1, 1):
        S.tube([fork - A(0, 0.065, 0), fork + A(0.0, -0.01, 0.028 * s), fork + A(0.01, 0.06, 0.040 * s)], [0.010, 0.008, 0.006], 4, "stuff", **bark)
    butt = A(0.02, y0 + 0.018, -0.03)
    d = (fork - A(0, 0.018, 0)) - butt
    tip = butt + d * 2.55 + A(0, -0.10, 0.10)
    pts = [butt, butt + d * 0.55 + A(0, 0.006, 0.010), butt + d, butt + d * 1.6 + A(0, -0.010, 0.02), butt + d * 2.1 + A(0, -0.045, 0.055), tip]
    S.tube(pts, [0.015, 0.0135, 0.0115, 0.009, 0.0065, 0.004], 5, "stuff", **bark)
    f = A(tip[0] + 0.62, WATER, tip[2] + 0.12)
    line = [tip + (f - tip) * t - A(0, 0.38 * 4 * t * (1 - t) * 0.55, 0) for t in np.linspace(0, 1, 6)]
    line = [A(p[0], max(p[1], WATER + 0.004), p[2]) for p in line]
    S.tube(line, 0.0035, 3, "stuff", names="WOOL_DARK MORTAR_GREY", caps=False, solid=False, damp=0, dust=0, dens=0.4)
    S.frame(f, (10, 0, 14))
    S.lathe((0, -0.012, 0), [(0.008, -0.02), (0.021, 0.0), (0.023, 0.022), (0.012, 0.036)], 6, "stuff", names="VARNISH_LIGHT WOOL", damp=0, dust=0, dirt=0.2, dens=1.6)
    S.tube([(0, 0.02, 0), (0, 0.10, 0)], 0.005, 4, "stuff", names="PLASTER WHITEWASH_LIGHT", damp=0, dust=0, dirt=0.2, dens=1.4, solid=False)
    S.frame()


# ================================================================ in the water

def crusted(c, rgb):
    """Rust in thick scales, dried mud in the hollows: pale enough for a torch to find it on black water."""
    rgb = mix(rgb, ramp(c.n(0.05, 751, 3), ["RUST", "RUST_BRIGHT", "OXIDE_RED", "RUST_BRIGHT"]), 0.55 + 0 * c.u)
    return mix(rgb, ramp(c.fine, ["DIRT", "MORTAR_DARK"]), ss(0.55, 0.68, c.n(0.08, 752, 2)) * 0.6)


def wreck(S, things):
    r = S.rng
    S.piece("rim")                                                 # off some lorry, stuck on edge in the mud
    g = Bottom(things["rim"])
    R = 0.29
    S.frame((0, -0.20, 0), (0, 0, 0))
    ax = tilt(10, 75) @ A(0.35, 0.16, 1.0)
    ax /= np.linalg.norm(ax)
    S.lathe((0, 0, 0), [(R * 0.80, -0.085), (R, -0.095), (R * 0.99, -0.080), (R * 0.84, -0.066), (R * 0.82, 0.055), (R * 0.98, 0.070), (R, 0.085), (R * 0.80, 0.076)], 14, "metal", axis=ax, caps=False, bump=0.004, damp=0.1, dirt=0.4, decal=drowned(crusted, 0.13), **IRON)
    n0 = len(S.charts)
    S.lathe((0, 0, 0), [(R * 0.79, -0.085), (R * 0.79, 0.076)], 14, "metal", axis=ax, caps=False, solid=False, damp=0.3, decal=drowned(), **IRON)
    S.charts[n0].nrm = -S.charts[n0].nrm
    def holes(c, rgb):
        rad = np.hypot(c.u - c.w / 2, c.v - c.h / 2)
        ang = np.arctan2(c.v - c.h / 2, c.u - c.w / 2)
        slot = ss(0.030, 0.022, np.hypot(rad - 0.155, (((ang / (np.pi / 3)) % 1) - 0.5) * 0.155))
        rgb = mix(rgb, "COAL", ss(0.062, 0.056, rad))
        return mix(drowned(crusted, 0.13)(c, rgb), "COAL", slot)
    for s in (-1, 1):
        S.lathe(ax * (0.012 + 0.010 * s), [(R * 0.80, -0.001 * s), (R * 0.80, 0.001 * s)] if s > 0 else [(R * 0.80, -0.001), (R * 0.80, 0.001)], 14, "metal", axis=ax, damp=0.1, dirt=0.4, solid=False, decal=holes, **IRON)
    S.frame()

    S.piece("bed")                                                 # the head of an iron bedstead, bent, leaning back
    foot = Bottom(things["bed"])(0, 0) - 0.12
    S.B = tilt(9, 80)
    bar = dict(paint=("WHITEWASH_DARK", "PAINT_GREEN_FADED"), amount=0.45, chips=0.9, damp=0.1, dirt=0.6, decal=drowned(None, 0.12))
    a, b, h = -0.43, 0.42, 0.34
    S.tube([(a, foot, 0), (a, 0.05, 0.01), (a + 0.02, h - 0.10, 0), (a + 0.12, h, -0.01), (-0.02, h + 0.05, -0.03), (b - 0.14, h - 0.02, 0.0), (b - 0.01, h - 0.15, 0.03), (b, -0.05, 0.02), (b + 0.02, foot, 0)], 0.017, 6, "metal", **bar)
    S.tube([(a, -0.02, 0.01), (0.0, -0.05, -0.02), (b, -0.03, 0.02)], 0.013, 5, "metal", **bar)
    for k, (x, bend) in enumerate(((-0.25, 0.01), (-0.09, 0.05), (0.08, -0.02), (0.25, 0.02))):
        if k == 2:                                                 # one bar has come loose at the bottom
            S.tube([(x, h + 0.03, -0.03), (x + 0.03, 0.17, 0.06), (x + 0.10, 0.03, 0.14)], 0.010, 4, "metal", solid=False, damp=0.2, **IRON)
            continue
        S.tube([(x, h + 0.03, -0.025), (x + bend, 0.15, 0.02), (x, -0.04, -0.01)], 0.010, 4, "metal", solid=False, damp=0.2, **IRON)
    for x in (a, b):
        beam(S, (x, 0.0, 0.01), (x, 0.09, 0.012), (0.035, 0.05), mat="metal", damp=0, **IRON)
    S.frame()

    S.piece("sleeper")                                             # one end on the bottom, the other just out of the water
    lo = Bottom(things["sleeper"])(-1.2, 0)
    beam(S, (-1.25, lo + 0.02, -0.06), (0.98, -0.20, 0.10), (0.16, 0.235), tone="dark", j=0.012, decal=drowned(lambda c, rgb: swallowed(0.35)(c, tarred(c, rgb)), 0.10))


def pond(S):
    d = load("pond")
    jetty(S, d["things"]["jetty"])
    seat(S)
    rod(S)
    wreck(S, d["things"])
    for part in S.parts:                                           # no cellar mould out here
        if part["mat"] in ("wood",):
            part["o"]["damp"] = min(part["o"].get("damp", 0.12), 0.12)
    for name in {c.part["piece"] for c in S.charts} - {s[3] for s in S.solids}:
        S.solids.append((A(0, -9, 0), np.eye(3), A(0.01, 0.01, 0.01), name))
