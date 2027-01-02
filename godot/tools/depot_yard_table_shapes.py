"""What people left in depot 6's overgrown yard (#1275), set "yardthings" of bake_depot_props.py: the slabs of the path, and the table
with the game of dominoes nobody finished. Placed by scripts/depot6/depot6_overgrown_yard.gd; sizes and places come from works.json
(YARD_PATH) and overgrown_yard.json ("table"): the colliders are made from the same numbers. Look only.
"""
import json
import os
import numpy as np
import cellar_props_kit as kit
from cellar_props_kit import A, Chart, mix, ramp, ss
from cellar_props_shapes import beam
from depot_heat_paint import coat

DATA = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "data", "depot6")
with open(os.path.join(DATA, "works.json"), encoding="utf8") as f:
    SLAB = json.load(f)["YARD_PATH"]["size"]
with open(os.path.join(DATA, "overgrown_yard.json"), encoding="utf8") as f:
    YARD = json.load(f)
LOOKS = YARD["slabs"]["looks"]                                     # how many different slabs there are
TOP = YARD["slabs"]["top"]                                         # no corner stands higher than this


# ================================================================ paint

def green(c):
    return ramp(0.45 + 1.0 * (c.n(0.05, 611) - 0.5) + 0.4 * (c.fine - 0.5), ["GRASS_DARK", "MOSS", "GRASS_DARK", "MOSS"])


def slab(c, poly=None, own=0.0, rust_at=None, **_):
    """Cast concrete forty years in the rain: skin worn to the pebbles, soil and moss coming in from the rim and out of the cracks."""
    x, z = c.P[..., 0], c.P[..., 2]
    mid = c.n(0.22, 601, 3, True)
    t = 0.50 + own + 0.34 * (mid - 0.5) + 0.22 * (c.n(0.06, 602, 2, True) - 0.5) + 0.20 * (c.fine - 0.5)
    rgb = ramp(t, ["CONCRETE_DARK", "MORTAR_GREY", "CONCRETE_DARK", "SILICATE_DARK", "MORTAR_GREY", "CONCRETE"])
    if poly is None:                                               # a broken or cast side: dark, wet, earth on it
        return mix(mix(rgb, "MUD", 0.35 + 0.5 * (c.n(0.07, 603) > 0.5)), green(c), (c.n(0.06, 604, 2) > 0.56) * 0.85)
    d = np.full(x.shape, 9.0)
    q = np.asarray(poly)
    for a, b in zip(q, np.roll(q, -1, 0)):
        e = (b - a) / np.linalg.norm(b - a)
        d = np.minimum(d, np.abs((x - a[0]) * e[1] - (z - a[1]) * e[0]))
    worn = c.n(0.17, 605, 3, True) > 0.55                          # where the cement skin is gone: pebbles
    peb = c.n(0.016, 606, 1, True)
    rgb = mix(rgb, "MORTAR_DARK", worn * (peb < 0.42) * 0.55)
    rgb = mix(rgb, "MORTAR_GREY", worn * (peb > 0.62) * 0.45)
    line = np.abs(c.n(0.30, 607, 3, True) - 0.5)                   # hair cracks: thin and never straight
    hair = (line < 0.011) & (c.n(0.5, 608, 1, True) > 0.42)
    rgb = mix(rgb, "TAR", hair * 0.85)
    rgb = mix(rgb, "MORTAR_DARK", ss(0.58, 0.72, c.n(0.45, 609, 3, True)) * 0.40)   # damp that never dries
    if rust_at is not None:                                        # a bar of the mesh has come near the top
        across = np.abs((x - rust_at) + 0.03 * np.sin(z * 7))
        rgb = mix(rgb, "RUST", ss(0.05, 0.0, across + 0.05 * (c.n(0.05, 610) - 0.3)) * 0.7)
        rgb = mix(rgb, "SOOT", (across < 0.006) * (c.n(0.10, 612) > 0.45) * 0.9)
    rim = d + 0.16 * (c.n(0.13, 613, 3, True) - 0.5) + 0.05 * (c.n(0.03, 614, 2) - 0.5)
    rgb = mix(rgb, "MUD", ss(0.13, 0.03, rim) * 0.75)
    moss = (rim < 0.045) & (c.n(0.16, 615, 2, True) > 0.38) | (line < 0.016) & (c.n(0.11, 616, 2, True) > 0.60)
    moss |= c.n(0.12, 617, 3, True) > 0.69
    rgb = mix(rgb, green(c), moss * (0.75 + 0.2 * (c.fine > 0.4)))
    return mix(rgb, "STRAW", ((c.n((0.02, 0.05, 0.09), 618, 2, True) > 0.75) & (c.fine > 0.35)) * 0.5)


def weathered(c, tone="grey", top=True, **k):
    """A plank that has stood outside for years: silver grey, black in the grain, green in the shade and at the ground."""
    rgb = kit.wood(c, tone=tone, **k)
    grain = (c.n((0.008, 0.02, 0.35), 621, 2, True) > 0.66) & (c.ch.grain != "end")
    rgb = mix(rgb, "TAR", grain * 0.6)
    rgb = mix(rgb, "MORTAR_DARK", ss(0.52, 0.70, c.n(0.22, 622, 3)) * 0.5)
    low = ss(0.34, 0.02, c.P[..., 1] + 0.22 * (c.n(0.08, 623) - 0.5))
    on = (c.n(0.07, 624, 3) + 0.30 * low + 0.10 * ss(0.03, 0.0, c.edge) > 0.72)
    return mix(rgb, green(c), on * 0.8)


DOTS = {0: (), 1: ((0, 0),), 2: ((-1, -1), (1, 1)), 3: ((-1, -1), (0, 0), (1, 1)), 4: ((-1, -1), (1, 1), (-1, 1), (1, -1)),
        5: ((-1, -1), (1, 1), (-1, 1), (1, -1), (0, 0)), 6: ((-1, -1), (1, 1), (-1, 1), (1, -1), (-1, 0), (1, 0))}


def bone(c, dots=None, **_):
    """A domino of yellowed plastic, dirt in the dots and along the rim; None = lying on its face."""
    rgb = ramp(0.5 + 0.5 * (c.n(0.02, 631, 2, True) - 0.5) + 0.3 * (c.fine - 0.5), ["WALLPAPER_DARK", "WALLPAPER", "WHITEWASH_DARK", "WALLPAPER_LIGHT"])
    rgb = mix(rgb, "WOOD_DARK", ss(0.004, 0, c.edge) * 0.6)
    rgb = rgb / (1 - 0.62 * np.clip(c.ao * 1.25 - 0.10, 0, 1))[..., None]   # so close to the boards the bake would make them as dark as the wood
    if c.face != "+y" or dots is None:
        return rgb
    rgb = mix(rgb, "WOOD_DARK", (np.abs(c.u - c.w / 2) < 0.0016) * 0.9)
    for k, n in enumerate(dots):
        for a, b in DOTS[n]:
            rgb = mix(rgb, "TAR", (np.hypot(c.u - c.w * (0.25 + 0.5 * k) - b * 0.0097, c.v - c.h / 2 - a * 0.0097) < 0.0042) * 1.0)
    return rgb


def mug(c, **_):
    """Enamel, chipped down to black at the rim and foot."""
    rgb = coat(c, ["GUARD_OLD_COAT", "GUARD_OLD_CAP_TOP", "GUARD_OLD_CAP_TOP"], 0.10 + 0.35 * ss(0.012, 0.0, c.edge), 0.1)
    return mix(rgb, "RUST", (c.n(0.016, 641, 2) > 0.70) * 0.8)


kit.MATS.update(yt_slab=slab, yt_wood=weathered, yt_bone=bone, yt_mug=mug)


# ================================================================ shape

def cut(poly, p, n):
    """The part of a convex outline on the side of the line (p, n) that n points to."""
    out = []
    for a, b in zip(poly, np.roll(poly, -1, 0)):
        da, db = (a - p) @ n, (b - p) @ n
        if da >= 0:
            out.append(a)
        if da * db < 0:
            out.append(a + (b - a) * da / (da - db))
    return np.array(out)


def lump(S, poly, base, tilt, own, rust_at):
    """One piece of a slab: a flat outline laid at height base and a slope (dx, dz), with its broken sides down into the soil."""
    c = poly.mean(0)
    hi = base + max((q - c) @ tilt for q in poly)
    base -= max(0.0, hi - TOP)
    top = np.array([[q[0], base + (q - c) @ tilt, q[1]] for q in poly])
    n = A(-tilt[0], 1.0, -tilt[1])
    n /= np.linalg.norm(n)
    ring = top - A(c[0], base, c[1])
    r = float(np.linalg.norm(ring, axis=1).max())
    x = A(1.0, tilt[0], 0.0) / np.hypot(1.0, tilt[0])
    o = dict(dust=0.2, dirt=0.5, damp=0.25, poly=[tuple(q) for q in poly], own=own, rust_at=rust_at)
    S.charts.append(Chart(np.array([[A(c[0], base, c[1])]]), n[None, None], A(0, 2 * r), A(0, 2 * r), S._part("yt_slab", dict(dens=1.45, **o)), "", "end",
                          dict(c=A(c[0], base, c[1]), x=x, y=np.cross(n, x), r=r, ring=ring)))
    S.charts[-1].face = "cap"
    part = S._part("yt_slab", dict(dens=0.7, own=own - 0.1, dust=0.2))
    for a, b in zip(top, np.roll(top, -1, 0)):
        mid = (a + b) / 2 - A(c[0], 0, c[1])
        if np.cross(b - a, A(0, 1, 0)) @ mid > 0:
            a, b = b, a
        S.quad(a, b, A(b[0], -0.05, b[2]), A(a[0], -0.05, a[2]), "yt_slab", hard="", part=part)


def slabs(S):
    r = np.random.default_rng(1276)
    w, l = SLAB[0] / 2, SLAB[1] / 2
    for i in range(LOOKS):
        S.piece("slab%d" % i)
        S.frame()
        S.solids.append((A(0, -1, 0), np.eye(3), A(w, 0.1, l), S.name))    # the bake wants something that can shade: the soil
        poly = np.array([(-w, -l), (w, -l), (w, l), (-w, l)]) * 1.0 + r.uniform(-0.02, 0.0, (4, 2)) * np.array([(-1, -1), (1, -1), (1, 1), (-1, 1)])
        for k in range(1 + int(i % 3 == 1)):                       # knocked-off corners
            s = np.array([r.choice((-1, 1)), r.choice((-1, 1))]) * 1.0
            n = -s * np.array([1.0, r.uniform(0.7, 1.5)])
            n /= np.linalg.norm(n)
            poly = cut(poly, s * np.array([w, l]) + n * r.uniform(0.05, 0.14), n)
        parts = [poly]
        for k in range((1, 2, 0, 1, 2, 1)[i % 6]):                 # broken across, and the larger piece perhaps once more
            parts.sort(key=lambda q: -np.ptp(q[:, 0]) * np.ptp(q[:, 1]))
            big = parts.pop(0)
            a = r.uniform(0, np.pi) if k else r.normal(0.0, 0.45)
            n = np.array([np.cos(a), np.sin(a)])
            p = big.mean(0) + n * r.uniform(-0.16, 0.16)
            parts += [cut(big, p + n * 0.012, n), cut(big, p - n * 0.012, -n)]
        lean = r.normal(0, 0.022, 2)
        for k, q in enumerate(parts):
            lump(S, q, r.uniform(0.060, 0.092) - 0.008 * k, lean + r.normal(0, 0.018, 2) * (len(parts) > 1), r.normal(0, 0.06), r.uniform(-0.3, 0.3) if i % 4 == 3 and k == 0 else None)


def spot(S, x, z, y, ry=0.0):
    S.frame((x, y, z), (0, ry, 0))


#       across the table (x), along it (z), turned, dots (None = face down). z = the length of the table.
CHAIN = ((-0.03, -0.255, 90, (6, 4)), (-0.03, -0.190, 90, (4, 4)), (-0.028, -0.125, 90, (4, 1)), (-0.026, -0.060, 90, (1, 3)), (0.018, -0.030, 0, (3, 5)),
         (0.040, 0.016, 90, (5, 5)), (0.043, 0.081, 90, (5, 2)), (0.040, 0.146, 88, (2, 6)), (0.046, 0.212, 93, (6, 0)))
HANDS = ((-0.25, -0.34, 84), (-0.255, -0.30, 97), (-0.245, -0.262, 90), (-0.24, 0.30, 95), (-0.25, 0.34, 80), (0.25, -0.30, 92), (0.245, -0.262, 86), (0.25, -0.225, 99),
         (0.25, 0.37, 88), (0.262, 0.41, 75))


def table(S):
    t, r = YARD["table"], np.random.default_rng(1277)
    o = A((t["top"][0] + t["top"][1]) / 2, 0, (t["top"][2] + t["top"][3]) / 2)
    hx, hz, hy = (t["top"][1] - t["top"][0]) / 2, (t["top"][3] - t["top"][2]) / 2, t["y"]
    S.piece("table")
    S.frame()
    xs = np.linspace(-hx, hx, 5)
    for i, (a, b) in enumerate(zip(xs, xs[1:])):                   # four boards on two trestles dug in, none of them straight any more
        short = (0.0, 0.03, 0.0, 0.15)[i]
        z0, z1 = -hz + r.uniform(0, 0.02), hz - short - r.uniform(0, 0.02)
        pts = [S.at + A((a + b) / 2 + s * 0.05, hy, q) for q in (-0.55, 0.55) for s in (-1, 1)]
        S.box(((a + b) / 2, hy - 0.018 - 0.004 * (i % 2), (z0 + z1) / 2), (b - a - 0.008, 0.034, z1 - z0), "yt_wood", rot=(r.normal(0, 0.25), r.normal(0, 0.2), r.normal(0, 0.9)), dens=1.9, nails=pts, tone=("brown", "dark", "brown", "brown")[i], shade=-0.10)   # thumbed dark by elbows and grease
        if short > 0.1:                                                # its end rotted off: splinters
            for k in range(3):
                q = r.uniform(0.05, 0.13)
                S.box((a + (b - a) * (k + 0.5) / 3, hy - 0.02, z1 + q / 2 - 0.003), ((b - a) / 3.4, 0.024, q), "yt_wood", rot=(r.normal(0, 2), r.normal(0, 3), 0), dens=1.2, tone="brown", solid=False)
    for z in (-0.55, 0.55):
        beam(S, (-hx + 0.03, hy - 0.075, z), (hx - 0.03, hy - 0.072, z + 0.01), (0.07, 0.06), mat="yt_wood", tone="dark")
        for sx in (-1, 1):
            beam(S, (sx * (hx - 0.09), -0.05, z + r.normal(0, 0.015)), (sx * (hx - 0.10), hy - 0.10, z), (0.085, 0.085), mat="yt_wood", tone="dark")
    beam(S, (0.0, 0.30, -0.54), (0.02, hy - 0.10, 0.30), (0.03, 0.08), mat="yt_wood", tone="dark")
    for side, b in enumerate(t["benches"]):                        # a bench of two boards on two stumps; the outer one leans
        cx, by = (b[0] + b[1]) / 2 - o[0], t["seat"]
        bx, bz = (b[1] - b[0]) / 2, (b[3] - b[2]) / 2
        for k, sx in enumerate((-1, 1)):
            cut_z = 0.10 if (side, k) == (0, 0) else 0.0
            S.box((cx + sx * bx / 2, by - 0.022 - 0.005 * k, -cut_z / 2), (bx - 0.006, 0.040, 2 * bz - cut_z), "yt_wood", rot=(r.normal(0, 0.3), 0, r.normal(0, 1.2)), dens=1.7, tone=("grey", "brown")[(side + k) % 2 * (side == 0)],
                  nails=[S.at + A(cx + sx * bx / 2, by, q) for q in (-0.48, 0.48)])
        for z in (-0.48, 0.48):
            S.tube([(cx, -0.05, z), (cx + r.normal(0, 0.006), by - 0.046, z)], [0.115, 0.102], 8, "yt_wood", tone="dark", dens=1.0, bump=0.01)
    size = (0.066, 0.013, 0.033)                                  # a little larger than life, or the hard pixels swallow them
    for x, z, ry, dots in CHAIN:
        spot(S, x * 1.1, z * 1.138, hy, ry + r.normal(0, 1.6))
        S.box((0, size[1] / 2, 0), size, "yt_bone", dots=dots, skip="-y", solid=False, dens=5.0, dirt=0.1, dust=0, damp=0)
    for x, z, ry in HANDS:                                         # four hands, left lying on their faces
        spot(S, x, z * 1.12, hy, ry)
        S.box((0, size[1] / 2, 0), size, "yt_bone", skip="-y", solid=False, dens=3.0, dirt=0.2, dust=0, damp=0)
    S.frame((0.16, hy, 0.02), (0, 35, 0))                          # the mug: rain water and leaves in it by now
    S.lathe((0, 0, 0), [(0.038, 0.0), (0.040, 0.012), (0.040, 0.078), (0.043, 0.084), (0.038, 0.083), (0.037, 0.058)], 10, "yt_mug", capmat=("stuff", dict(names="COAL TAR MUD")), dens=2.4, solid=False, dust=0, damp=0)
    S.tube([(0.038, 0.068, 0), (0.064, 0.064, 0), (0.066, 0.030, 0), (0.039, 0.018, 0)], 0.005, 4, "yt_mug", caps=False, dens=1.6, solid=False, dust=0, damp=0)
    S.frame((-0.17, hy, 0.10), (0, 0, 0))                          # a tin lid with butts in it
    S.lathe((0, 0, 0), [(0.046, 0.0), (0.048, 0.014), (0.044, 0.014), (0.043, 0.005)], 10, "metal", capmat=("stuff", dict(names="COAL CINDER MORTAR_GREY")), dens=1.8, solid=False, amount=0.8)
    for a in (0.3, 2.0, 2.7):
        S.tube([(0.02 * np.cos(a), 0.008, 0.02 * np.sin(a)), (0.05 * np.cos(a + 0.4), 0.018, 0.05 * np.sin(a + 0.4))], 0.004, 4, "stuff", names="WHITEWASH_DARK STRAW WOOD", dens=1.2, solid=False)
    S.frame()


def yardthings(S):
    slabs(S)
    table(S)
