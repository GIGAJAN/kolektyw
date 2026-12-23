"""The first shed you can put up on the allotments (#834) and the ruin that stands there before, as simple shapes with a paint recipe each.

Their own frame: x along the front, y up, +z out of the door; numbers in data/plots/build.json. Paint, boards and tin are the site's.
"shed" is what a radio amateur makes of other people's flats: windows off three houses side by side, doors laid on their edge, a
wardrobe for the back wall and its leaf with the broken mirror for a door, tar paper bent over laths into a round back, an aerial
of a bicycle rim. "ruin" is what was there: a rotten floor frame, two posts, a wall lying in the nettles, and the board with the price.
"""
import numpy as np
import cellar_props_kit as kit
from cellar_props_kit import A, mix, ramp, ss
from cellar_props_shapes import beam, plank, planks, table
from plots_shapes import BLUE, GREEN, GREYP, OLD, felt, rust_run, stalks
from plots_shelter_shapes import WHITE, aged, slab
from plots_sheds_shapes import earth, lean, years

# Polish capitals the kit's hand did not know yet; the rest it writes with the Russian ones of the same shape.
kit.LETTERS.update({"L": [[(.1, 1.4), (.1, 0), (.85, .05)]], "S": [[(.85, 1.2), (.45, 1.4), (.1, 1.05), (.8, .4), (.45, 0), (.05, .2)]],
                    "W": [[(.0, 1.4), (.25, 0), (.5, .9), (.75, 0), (1.0, 1.4)]], "Z": [[(.1, 1.4), (.85, 1.35), (.1, .05), (.9, 0)]], "Y": [[(.05, 1.4), (.45, .7), (.9, 1.4)], [(.45, .7), (.45, 0)]]})
kit.LETTERS["Ł"] = kit.LETTERS["L"] + [[(-.05, .55), (.5, .95)]]
kit.LETTERS["Ó"] = kit.LETTERS["О"] + [[(.4, 1.6), (.7, 1.95)]]
SAME = str.maketrans("ABCEHKMOPT", "АВСЕНКМОРТ")
OLDBRICK = "GUARD_BOOTS SOOT RUST FLOORBOARDS VARNISH DIRT"
DULL = "COAL TAR CINDER"
TINNED = dict(paint=("ALUMINIUM", "LEAD_GREY"), amount=0.45)


def flat_leaf(c, rgb):
    """A white door out of a flat, laid on its edge: sunk panels, handle gone, thumbed grey."""
    if c.face not in ("-x", "+x"):
        return rgb
    for a, b in ((0.12, 0.62), (0.86, 1.50)):
        out, inn = c.rect(a, 0.12, b, c.h - 0.13), c.rect(a + 0.03, 0.15, b - 0.03, c.h - 0.16)
        rgb = mix(rgb, "MORTAR_DARK", (out - inn) * 0.75)
    rgb = mix(rgb, "COAL", c.disc(0.74, c.h * 0.40, 0.022) + c.rect(0.733, c.h * 0.40 + 0.05, 0.747, c.h * 0.40 + 0.09))
    return mix(rgb, "MUD", ss(0.30, 0.0, np.hypot(c.u - 0.74, c.v - c.h * 0.4) + 0.2 * (c.n(0.06, 501) - 0.5)) * 0.6)


def mirror(c, rgb):
    """The inside of a wardrobe door: varnish gone cloudy, an oval mirror with half of it fallen out."""
    if c.face != "+x":
        return rgb
    d = np.hypot((c.u - c.w * 0.50) / 0.27, (c.v - 0.66) / 0.46)
    rgb = mix(rgb, "WOOD_DARK", (d < 1.12) * 0.95)
    shard = c.poly([(0, 0), (c.w, 0), (c.w, 0.50), (0.60, 0.62), (0.50, 0.92), (0.33, 0.70), (0.24, 1.10), (0, 1.2)])
    sky = ramp(0.30 + 0.55 * (c.v < 0.60 - 0.12 * c.u) + 0.5 * (c.n(0.22, 502, 3) - 0.5) + 0.12 * (c.fine - 0.5), "CAB_GLASS GLASS_DIRTY TILE_GREEN_GREY ALUMINIUM".split())
    spots = c.n(0.035, 503, 2) > 0.72
    rgb = np.where(((d < 1.0) & (shard > 0.5))[..., None], mix(sky, "CAB_GLASS", spots * ss(0.4, 1.0, d) * 0.9), rgb)
    rgb = mix(rgb, "WHITEWASH_LIGHT", c.strokes([[(0.20, 0.42), (0.46, 0.60), (0.72, 0.48)], [(0.46, 0.60), (0.50, 0.92)], [(0.46, 0.60), (0.33, 0.70)]], 0.008) * (d < 1.0) * 0.8)
    rgb = mix(rgb, "STRAW", c.strokes([[(0.52, 1.30), (0.60, 1.42), (0.49, 1.52)], [(0.18, 1.35), (0.26, 1.60)]], 0.007) * 0.6)
    return mix(rgb, "MUD", ss(0.35, 0.0, c.h - c.v + 0.3 * (c.n(0.1, 504, 3) - 0.5)) * 0.8)


def crate_ply(c, rgb):
    """The plywood of a crate a television came in, stood on its head since."""
    if c.face not in ("-x", "+x", "+z", "-z"):
        return rgb
    ink = np.maximum(c.text("НЕ КАНТ", 0.06, 0.10, 0.075, 0.016, 5), c.strokes([[(0.16, 0.50), (0.16, 0.30)], [(0.10, 0.37), (0.16, 0.29), (0.22, 0.37)], [(0.34, 0.50), (0.34, 0.30)], [(0.28, 0.37), (0.34, 0.29), (0.40, 0.37)]], 0.018))
    rgb = mix(rgb, "COAL", ink * (c.n(0.04, 505) > 0.36) * 0.75)
    wet = ss(0.5, 0.0, c.v / c.h + 0.6 * (c.n(0.12, 506) - 0.5))
    rgb = mix(rgb, "WOOD_DARK", wet * 0.6)
    lift = ss(0.02, 0, c.edge - 0.06 * c.n((0.05, 0.2, 0.05), 507))
    return mix(rgb, "MUD", lift * 0.7)


def veneer(c, rgb):
    """Wardrobe wood that has stood in the rain: a tide mark, veneer blistered off in strips, bleached at the top."""
    if c.face not in ("-x", "+x"):
        return rgb
    tide = c.h * 0.62 + 0.30 * (c.n(0.25, 495, 3) - 0.5)
    rgb = mix(rgb, "WOOD_DARK", ss(-0.02, 0.10, c.v - tide) * 0.55)
    rgb = mix(rgb, "WALLPAPER_DARK", ss(0.030, 0.0, np.abs(c.v - tide)) * (c.fine > 0.35) * 0.55)
    off = (c.n((0.07, 0.45, 0.07), 496, 3) + 0.14 * ss(0.05, 0, c.edge)) > 0.66
    rgb = np.where(off[..., None], ramp(0.45 + 0.6 * (c.n((0.02, 0.4, 0.02), 497) - 0.5) + 0.2 * (c.fine - 0.5), "MORTAR_DARK DIRT CONCRETE_DARK WHITEWASH_DARK".split()), rgb)
    lip = np.clip(off * 1.0 - np.roll(off * 1.0, 1, 1), 0, 1)
    rgb = mix(rgb, "COAL", lip * 0.7)
    return mix(rgb, "SILICATE_DARK", ss(0.45, 0.0, c.v + 0.3 * (c.n(0.12, 498) - 0.5)) * 0.35)


def tarpaper(c):
    """Three widths of tar paper laid across the round back and lapped: calm and nearly black, dust in the laps, moss, a lighter patch."""
    x, z = c.P[..., 0], c.P[..., 2]
    t = 0.42 + 0.45 * (c.n(0.45, 71, 3) - 0.5) + 0.16 * (c.fine - 0.5)
    rgb = ramp(t, "COAL FELT_BLACK TAR FELT_GREY".split())
    wob = 0.04 * (c.n(0.3, 73) - 0.5)
    for i, at in enumerate((-0.86, 0.02, 0.95)):
        d = z - at + wob + 0.03 * x * (-1) ** i
        rgb = mix(rgb, "COAL", ss(0.022, 0.006, np.abs(d)) * 0.95)
        rgb = mix(rgb, "CINDER", ss(0.05, 0.02, np.abs(d - 0.045)) * 0.8)
        rgb = mix(rgb, ramp(c.fine, ["GRASS_DULL", "MOSS"]), ss(0.10, 0.0, np.abs(d)) * (c.n(0.10, 74 + i, 3) > 0.60) * 0.8)
    rgb = mix(rgb, "CINDER", ((np.abs(x - 0.42) < 0.24 + wob) & (np.abs(z + 0.42) < 0.26 + wob)) * 0.75)
    rgb = mix(rgb, "MORTAR_DARK", ss(0.62, 0.80, c.n((0.5, 0.5, 0.07), 75, 2)) * 0.35)
    rgb = mix(rgb, ramp(c.fine, ["MUD", "WOOD_DARK", "WOOL_DARK"]), (c.n(0.06, 76, 2) > 0.76) * 0.8)
    edge = np.minimum(np.minimum(c.u, c.w - c.u), np.minimum(c.v, c.h - c.v))
    return rgb, (edge + 0.10 * (c.n(0.10, 77, 3) - 0.66) > 0).astype(float)


def pane(kind, own):
    """One pane. Seen through, except where there is dirt, a crack, a run of rain; or what was put there instead of glass."""
    def f(c, rgb):
        dirt = 0.09 * c.n(0.06, 510 + own, 3) + 0.05 * c.n(0.2, 511 + own)
        rim = np.minimum(np.minimum(c.u, c.w - c.u), (c.h - c.v) * 0.55) < dirt
        run = c.n((0.02, 0.6, 0.02), 512 + own) > 0.80
        one = np.ones_like(c.u)
        if kind == "white":                                    # whitewashed, scratched with a finger
            rgb = ramp(0.55 + 0.5 * (c.n((0.03, 0.3, 0.03), 513 + own) - 0.5) + 0.2 * (c.fine - 0.5), "SILICATE_DARK WHITEWASH_DARK WHITEWASH_LIGHT".split())
            hole = c.strokes([[(c.w * 0.2, c.h * 0.7), (c.w * 0.45, c.h * 0.5), (c.w * 0.7, c.h * 0.62)]], 0.03) + (c.n(0.05, 514 + own) > 0.80)
            return rgb, one - np.clip(hole, 0, 1)
        if kind == "green":                                    # ribbed glass off a corridor
            rgb = ramp(0.45 + 0.35 * np.sin(c.u * 160) + 0.3 * (c.n(0.1, 515) - 0.5), "CAB_GLASS TILE_GREEN_GREY GLASS_BLOCK".split())
            return rgb, ((np.floor(c.u * 50) + np.floor(c.v * 50)) % 2 > 0).astype(float) * 0.9 + rim * 1.0
        if kind == "paper":                                    # a newspaper pasted over the hole
            rgb = ramp(0.55 + 0.5 * (c.n(0.14, 516 + own, 3) - 0.5), "WOOL_DARK WALLPAPER_DARK WALLPAPER".split())
            rgb = mix(rgb, "TAR", ((c.v % 0.030) < 0.011) * (c.fine > 0.35) * (np.abs(c.u % 0.13 - 0.065) < 0.055) * 0.8)
            return rgb, (c.n(0.08, 517 + own, 2) < 0.80).astype(float)
        crack = c.strokes([[(0, c.h * 0.35), (c.w * 0.55, c.h * 0.5), (c.w, c.h * 0.25)], [(c.w * 0.55, c.h * 0.5), (c.w * 0.4, c.h)]], 0.008) if kind == "cracked" else 0 * c.u
        rgb = ramp(0.35 + 0.6 * (c.n(0.07, 518 + own) - 0.3), "MUD GLASS_DIRTY TILE_GREEN_GREY SILICATE_DARK".split())
        glint = np.abs(c.u + c.v * 0.8 - c.w * 0.75) < 0.018
        rgb = mix(mix(rgb, "WHITEWASH_DARK", (crack > 0.3) * 0.9), "SILICATE_LIGHT", glint * 0.7)
        return rgb, np.clip(rim * 1.0 + run * (c.fine > 0.4) + (crack > 0.3) + glint * (c.fine > 0.3), 0, 1)
    return f


def window(S, w, h, bars, panes, paint=WHITE, tone="grey", t=0.052):
    """A sash stood in the frame it is given (local -x outside, z along it): bars = splits (axis, share, from, to), panes = (z0, z1, y0, y1, kind)."""
    o = dict(paint=paint, peel=0.58, tone=tone, j=0.003, dens=1.1)
    for a, b in (((0, 0, 0), (0, h, 0)), ((0, 0, w), (0, h, w)), ((0, 0.022, 0), (0, 0.022, w)), ((0, h - 0.022, 0), (0, h - 0.022, w))):
        beam(S, a, b, (t * 0.8, t), **o)
    for ax, k, lo, hi in bars:
        p, q = ((0, lo * h, k * w), (0, hi * h, k * w)) if ax == "y" else ((0, k * h, lo * w), (0, k * h, hi * w))
        beam(S, p, q, (0.030, 0.036), **o)
    for i, (z0, z1, y0, y1, kind) in enumerate(panes):
        S.quad((-0.004, y1 * h, z0 * w), (-0.004, y1 * h, z1 * w), (-0.004, y0 * h, z1 * w), (-0.004, y0 * h, z0 * w), "stuff", hard="", layer="cut", names="CAB_GLASS GLASS_DIRTY", dens=1.25, dust=0, damp=0, dirt=0.3, decal=pane(kind, 7 * i + int(w * 100)))


def chassis(S, at, ry, own, case=False):
    """A radio with its case off: a tinned tray, valves, a transformer, the tuning drum. case = one still in its box, without a face."""
    r = np.random.default_rng(own)
    S.frame(at, (0, ry, 0))
    if case:
        S.box((0, 0.125, 0), (0.42, 0.25, 0.20), "wood", tone="varnish", paint=("VARNISH_LIGHT", "VARNISH"), peel=0.42, j=0.004, dens=1.3, damp=0, skip="-y",
              decal=lambda c, rgb: mix(mix(rgb, "COAL", c.rect(0.03, 0.03, 0.26, c.h - 0.04) * 0.95), "COAX_CREAM", c.rect(0.285, 0.06, c.w - 0.025, 0.15) * (c.fine > 0.2) * 0.9) if c.face == "+z" else rgb)
        S.tube([(-0.065, 0.125, 0.100), (-0.065, 0.125, 0.085)], [0.075, 0.05], 9, "stuff", names="COAL WOOD_DARK WOOL_DARK", dens=1.4, damp=0)
        return
    S.box((0, 0.028, 0), (0.33, 0.056, 0.17), "metal", j=0.003, dens=1.2, damp=0, skip="-y", decal=lambda c, rgb: mix(rgb, "COAL", sum(c.disc(u, v, 0.012) for u in (0.05, 0.12, 0.21, 0.28) for v in (0.05, 0.12))) if c.face == "+y" else mix(rgb, "RUST", (c.n(0.05, own) > 0.6) * 0.5), **TINNED)
    S.box((-0.105, 0.095, -0.02), (0.085, 0.075, 0.075), "stuff", names="COAL SOOT RUST", dens=1.4, damp=0)
    S.box((-0.105, 0.095, -0.02), (0.050, 0.080, 0.092), "stuff", names="SOOT GUARD_BOOTS WOOD_DARK", dens=1.2, damp=0)
    for i in range(3):
        x, z, h = -0.02 + 0.065 * i, r.uniform(-0.045, 0.02), r.uniform(0.07, 0.105)
        S.tube([(x, 0.056, z), (x + 0.004, 0.056 + h * 0.8, z), (x + 0.005, 0.056 + h, z)], [0.019, 0.019, 0.008], 6, "stuff", names="CAB_GLASS GLASS_DIRTY SILICATE_LIGHT" if i % 2 else "COAL LEAD_GREY ALUMINIUM", dens=1.5, damp=0, dust=0.3)
    S.tube([(0.115, 0.115, 0.060), (0.115, 0.115, 0.075)], 0.052, 9, "stuff", names="COAX_CREAM WALLPAPER_DARK WOOL_DARK", dens=1.5, damp=0)
    x = 0.17
    S.tube([(x, 0.03, 0.05), (x + 0.05, 0.02 - 0.05 * r.random(), 0.09), (x + 0.02, -0.06, 0.11)], 0.006, 3, "stuff", names=("COAL TAR", "RUST GUARD_BOOTS")[own % 2], caps=False, dens=0.9)


def arch(cfg):
    e, c, W = cfg["eaves"], cfg["crown"], cfg["size"][0]
    return lambda x: e + (c - e) * (1 - np.clip(np.abs(2 * np.asarray(x) / W), 0, 1.25) ** 2.1)


def shed(S, cfg):
    r = S.rng
    W, D = cfg["size"]
    Y = arch(cfg)
    d0, d1 = cfg["door"]["x"]
    age = years(W, D, [])
    F = lambda x, z, ry, y=0.0, rx=0.0, rz=0.0: S.frame((x, y, z), (rx, ry, rz))
    S.piece("all")
    n0 = len(S.parts)

    # corner posts off a crate, the frame of the way in
    F(0, 0, 0)
    for x, z in ((-1, 1), (1, 1), (1, -1), (-1, -1)):
        beam(S, (x * (W / 2 - 0.03), -0.04, z * (D / 2 - 0.03)), (x * (W / 2 - 0.03) + r.normal(0, 0.02), cfg["eaves"], z * (D / 2 - 0.03)), (0.09, 0.09), tone="dark", nails=())
    for x in (d0 - 0.05, d1 + 0.05):
        beam(S, (x, 0, D / 2 - 0.01), (x + 0.012, Y(x) - 0.05, D / 2 - 0.02), (0.075, 0.095), tone="grey", paint=WHITE, peel=0.62, nails=())

    # left, the weather side: boards behind tar paper under laths, the paper hangs off in the front corner
    F(-W / 2, 0, 0)
    planks(S, 0, 0.02, cfg["eaves"] + 0.02, -D / 2, D / 2 + 0.02, OLD, w=0.21, ragged=0.04, gap=0.012, back=0.6, gone=(9,), dens=0.85)

    def paper(c, rgb):
        rgb, keep = tarpaper(c)
        rgb = mix(rgb, "SILICATE_DARK", ss(0.62, 0.8, c.n((0.05, 1.6, 0.05), 521, 2)) * 0.35)
        z, y = c.P[..., 2], c.P[..., 1]
        tear = (D / 2 - z) * 0.9 + y * 0.75 - 1.15 + 0.35 * (c.n(0.13, 522, 3) - 0.5)
        return rgb, keep * (tear > 0) * (c.n(0.10, 523, 2) < 0.86)
    g = [[(-0.030 - 0.018 * np.sin(1.7 * k + i) - 0.05 * (i == 4) * (k % 2), 2.08 - 2.02 * i / 5, -D / 2 - 0.04 + (D + 0.02) * k / 6) for k in range(7)] for i in range(6)]
    S.grid(g, "stuff", layer="cut", names="TAR", dens=0.72, dust=0.4, decal=paper)
    for z, y0 in ((-1.42, 0.05), (-0.78, 0.10), (0.02, 0.04), (0.66, 0.55), (1.35, 1.22)):
        beam(S, (-0.050, y0, z), (-0.050, 2.05 + r.normal(0, 0.03), z + r.normal(0, 0.03)), (0.018, 0.045), tone=OLD[r.integers(6)], dens=0.9)
    beam(S, (-0.066, 0.90, 0.30), (-0.066, 0.66, D / 2 + 0.12), (0.022, 0.14), tone="newer")

    # back: the wardrobe the door came from, two of its sides and the ply back; a kitchen cupboard's blue side; boards over them
    F(0, -D / 2, -90)
    slab(S, -W / 2 - 0.02, -0.72, 1.86, tone="varnish", paint=("VARNISH_LIGHT", "VARNISH"), peel=0.42, lean=1.0, dens=0.9, decal=veneer)
    slab(S, -0.70, 0.12, 1.78, tone="newer", lean=-1.0, x=0.012, dens=0.9, decal=crate_ply)
    slab(S, 0.15, 0.70, 1.92, tone="varnish", paint=("VARNISH", "WOOD_DARK"), peel=0.42, lean=0.8, x=-0.006, dens=0.9, decal=veneer)
    slab(S, 0.72, W / 2 + 0.03, 1.66, tone="grey", paint=BLUE, peel=0.55, lean=-0.6, dens=0.9, decal=lambda c, rgb: mix(rgb, "COAL", c.disc(0.09, c.h * 0.45, 0.02) + (np.abs(c.v - c.h * 0.52) < 0.006)) if c.face == "-x" else rgb)
    for a, b, y in ((-W / 2, -0.40, 1.80), (-0.40, 0.45, 1.74), (0.45, W / 2, 1.60)):
        k = max(1, int((b - a) / 0.28))
        for i in range(k):
            z0, z1 = a + (b - a) * i / k, a + (b - a) * (i + 1) / k
            plank(S, 0.016, y, min(Y(z0), Y(z1)) + 0.02, z0 + 0.004, z1 - 0.006, OLD[r.integers(6)], lean=0.5)
    beam(S, (-0.030, 1.02, -W / 2 - 0.06), (-0.030, 0.93, W / 2 + 0.10), (0.022, 0.10), tone="grey")

    # right, towards the path: two doors on their edge, and over them the windows of three flats; the holes stopped with what there was
    F(W / 2, 0, 180)                                           # from here z runs away from the door
    for a, b, h, tilt, p in ((-D / 2 - 0.03, 0.02, 0.86, 0.8, ("WHITEWASH_DARK", "SILICATE_DARK")), (0.05, D / 2 + 0.05, 0.90, -1.2, ("COAX_CREAM", "WALLPAPER_DARK"))):
        S.box((0.0, 0.05 + h / 2, (a + b) / 2), (0.040, h, b - a), "wood", rot=(tilt, 0, 1.5), j=0.006, tone="grey", paint=p, peel=0.30, back=0.7, backs="+x", dens=1.15, decal=flat_leaf)
    kinds = [([("y", 0.52, 0, 1), ("z", 0.66, 0.52, 1)], [(0, 0.52, 0, 1, "clear"), (0.52, 1, 0, 0.66, "cracked"), (0.52, 1, 0.66, 1, "white")]),
             ([("z", 0.62, 0, 1), ("y", 0.45, 0.62, 1)], [(0, 1, 0, 0.62, "clear"), (0, 0.45, 0.62, 1, "green"), (0.45, 1, 0.62, 1, "paper")]),
             ([("y", 0.34, 0, 1), ("y", 0.68, 0, 1)], [(0, 0.34, 0, 1, "green"), (0.34, 0.68, 0, 1, "clear")])]
    for i, (z0, z1, y0, y1) in enumerate(cfg["windows"]["side"]):
        w = z1 - z0
        S.frame((W / 2 + 0.004 * i, y0, z1), ((1.4, -1.0, 0.7)[i], 180, (0.8, -0.6, 1.2)[i]))
        window(S, w, y1 - y0, *kinds[i], paint=(WHITE, GREEN, ("COAX_CREAM", "WALLPAPER_DARK"))[i])
        if i == 2:                                             # one pane of it is a sheet of plywood nailed on from outside
            S.box((-0.034, (y1 - y0) / 2 + 0.01, w * 0.845), (0.010, y1 - y0 + 0.07, w * 0.36), "wood", rot=(-3.5, 0, 1.0), j=0.006, tone="newer", dens=1.1, decal=crate_ply)
    F(W / 2, 0, 180)
    for z0, z1, y0, tone in ((-D / 2, -0.98, 1.72, "old"), (-0.98, -0.40, 1.74, "newer"), (-0.36, 0.10, 1.95, "dark"), (0.10, 0.47, 1.93, "old"), (0.50, 1.02, 1.83, "grey"), (1.02, D / 2, 1.84, "dark")):
        plank(S, 0.004, y0, cfg["eaves"] + 0.02, z0, z1, tone, lean=0.6, nails=())
    beam(S, (-0.004, 0.90, -1.44), (-0.004, 1.90, -1.50), (0.03, 0.10), tone="old")
    beam(S, (-0.012, 0.92, -0.39), (-0.004, 1.78, -0.38), (0.03, 0.09), tone="grey")
    beam(S, (-0.010, 0.92, 0.47), (-0.004, 1.95, 0.475), (0.03, 0.075), tone="old")
    beam(S, (-0.004, 0.93, 1.50), (-0.004, 1.90, 1.54), (0.03, 0.13), tone="brown")
    beam(S, (-0.045, 0.955, -D / 2 - 0.02), (-0.045, 0.925, D / 2 - 0.06), (0.07, 0.045), tone="grey", paint=WHITE, peel=0.7)   # one long sill

    # front: a tall kitchen window with its little top light, boards of a floor round it, a sideboard's doors under it
    x0, x1, y0, y1 = cfg["windows"]["front"]
    F(0, D / 2, 90)
    planks(S, 0, 0.02, 2.36, d1 + 0.09, x0 - 0.02, ("brown", "old"), w=0.12, ragged=0.03, back=0.6, paint=("VARNISH_LIGHT", "VARNISH"), peel=0.70)
    planks(S, 0, 0.02, 2.14, x1 + 0.02, W / 2 + 0.03, OLD, w=0.15, ragged=0.03, back=0.6)

    def cupboard(c, rgb):
        if c.face not in ("-x", "+x"):
            return rgb
        rgb = mix(rgb, "COAL", (np.abs(c.u - c.w * 0.52) < 0.006) * 0.95)
        for a, b in ((0.05, c.w * 0.52 - 0.05), (c.w * 0.52 + 0.05, c.w - 0.05)):
            rgb = mix(rgb, "WOOD_DARK", (c.rect(a, 0.08, b, c.h - 0.10) - c.rect(a + 0.02, 0.10, b - 0.02, c.h - 0.12)) * 0.8)
        return mix(rgb, "GUARD_BRASS", c.disc(c.w * 0.52 - 0.035, c.h * 0.36, 0.014))
    S.box((0.0, 0.44, (x0 + x1) / 2), (0.034, 0.80, x1 - x0 + 0.03), "wood", rot=(-1.0, 0, 1.0), j=0.005, tone="varnish", paint=("VARNISH_LIGHT", "VARNISH"), peel=0.46, back=0.7, backs="+x", decal=lambda c, rgb: cupboard(c, veneer(c, rgb)))
    S.frame((x0, y0, D / 2 + 0.004), (-1.2, 90, -0.8))
    window(S, x1 - x0, y1 - y0, [("z", 0.70, 0, 1), ("y", 0.55, 0.70, 1), ("y", 0.40, 0, 0.70)], [(0, 0.40, 0, 0.70, "white"), (0.40, 1, 0, 0.70, "cracked"), (0, 0.55, 0.70, 1, "clear"), (0.55, 1, 0.70, 1, "green")], paint=GREEN)
    F(0, D / 2, 90)
    plank(S, 0.006, y1 + 0.03, 2.56, x0 - 0.02, 0.62, "newer", lean=0.5)
    plank(S, 0.0, y1 + 0.03, 2.38, 0.63, x1 + 0.04, "grey", lean=0.5)
    beam(S, (-0.022, cfg["door"]["h"] + 0.10, d0 - 0.18), (-0.022, cfg["door"]["h"] + 0.065, d1 + 0.22), (0.030, 0.15), tone="newer")
    for z0, z1, tone in ((-1.18, -0.86, "old"), (-0.85, -0.50, "dark"), (-0.49, -0.02, "grey")):
        plank(S, 0.0, 2.10, float(min(Y(z0), Y(z1))) + 0.01, z0, z1, tone, lean=0.4)
    beam(S, (-0.022, 0.47, d1 + 0.05), (-0.022, 0.52, W / 2 + 0.08), (0.018, 0.075), tone="dark")

    # the door: a wardrobe's leaf, open for good, its mirror to whoever comes
    S.frame((d0 - 0.04, 0.03, D / 2 + 0.05), (1.6, -55, -1.8))
    S.box((0, 0.98, 0.475), (0.030, 1.90, 0.93), "wood", tone="varnish", paint=("VARNISH_LIGHT", "VARNISH"), peel=0.40, j=0.007, dens=1.25, back=0.75, backs="-x", decal=lambda c, rgb: mirror(c, veneer(c, rgb)))
    for y in (0.30, 1.62):
        S.tube([(0.0, y - 0.05, -0.012), (0.0, y + 0.05, -0.012)], 0.014, 5, "metal", dens=1.4)
    S.tube([(0.018, 1.02, 0.86), (0.050, 1.02, 0.86), (0.050, 0.94, 0.86), (0.018, 0.94, 0.86)], 0.008, 4, "metal", dens=1.5, **TINNED)

    # the round back: laths bent over from wall to wall, boards on them, tar paper, bricks that hold it down
    F(0, 0, 0)
    ov = 0.19
    half = W / 2 + ov
    Yo = lambda x: float(Y(x)) - 0.25 * max(0, abs(x) - W / 2)
    for z in (-D / 2 + 0.12, -0.55, 0.50, D / 2 - 0.12):
        S.tube([(x, float(Y(x)) - 0.045, z + 0.03 * np.sin(3 * x + z)) for x in np.linspace(-W / 2, W / 2, 7)], 0.024, 4, "wood", tone="brown", caps=False, dens=0.7)

    def lining(c, rgb):
        rgb = mix(rgb, "COAL", (np.abs((c.u / 0.19 + 0.10 * c.n(0.5, 531)) % 1 - 0.5) > 0.455) * 0.95)
        own = np.modf(np.abs(np.sin(np.floor(c.u / 0.19 + 0.5) * 17.3) * 43.7))[0]
        return mix(rgb, "SOOT", (own * 0.35 + 0.5 * (c.n(0.3, 532, 3) > 0.62))[...] * 0.7)
    xs = np.linspace(-half, half, 11)
    S.grid([[(x, Yo(x) + 0.004, z) for x in xs[::-1]] for z in np.linspace(-D / 2 - 0.12, D / 2 + 0.14, 4)], "wood", tone="old", dens=0.5, damp=0, decal=lining)
    g = []
    for i, z in enumerate(np.linspace(-D / 2 - 0.20, D / 2 + 0.26, 10)):
        row = []
        for k, x in enumerate(np.linspace(-half - 0.05, half + 0.05, 14)):
            y = Yo(x) + 0.040 + abs(r.normal(0, 0.010)) + 0.018 * np.sin(2.2 * z + 0.7 * k) * (abs(x) < 1.0)
            y -= (0.07 + 0.05 * np.sin(1.9 * i + k)) * (k in (0, 13)) + (0.045 + 0.05 * np.sin(1.3 * k)) * (i in (0, 9))
            row.append((x + 0.02 * np.sin(1.7 * i) * (k in (0, 13)), y, z))
        g.append(row)
    S.grid(g, "stuff", layer="cut", names="TAR", dens=0.72, dust=0.4, decal=lambda c, rgb: tarpaper(c))
    for x, z0, z1 in ((-0.98, -1.72, 1.62), (-0.10, -1.55, 1.78), (0.86, -1.76, 1.30)):        # laths along it
        y = Yo(x) + 0.085
        beam(S, (x, y, z0), (x + r.normal(0, 0.05), y + 0.01, z1), (0.024, 0.055), tone=("grey", "dark", "old")[int(x + 2)], nails=())
    for x, z in ((-1.05, 1.30), (-1.12, 0.30), (-0.88, -0.86), (-0.30, 1.52), (0.18, -1.42), (0.28, 0.62), (0.94, 1.18), (1.08, -0.30), (0.92, -1.36)):
        y = Yo(x)
        s = np.degrees(np.arctan2(float(Yo(x + 0.05)) - float(Yo(x - 0.05)), 0.1))
        F(x, z, 0, y + 0.115, 0, s)
        S.box((0, 0, 0), (0.25, 0.10, 0.12), "stuff", names=OLDBRICK, rot=(0, r.uniform(-70, 70), 0), j=0.009, dens=0.9)
    F(0, 0, 0)
    for z, drop, k in ((0.98, 0.46, 1), (-0.92, 0.62, 1), (0.15, 0.55, -1)):                   # and two on a wire over the edge
        x = k * (half + 0.06)
        S.tube([(k * 0.7, Yo(0.7) + 0.07, z), (k * W / 2, Yo(W / 2) + 0.07, z), (x, Yo(half) + 0.03, z), (x + 0.01 * k, Yo(half) - drop, z)], 0.006, 3, "metal", caps=False, dens=0.6)
        S.box((x + 0.01 * k, Yo(half) - drop - 0.09, z), (0.115, 0.24, 0.12), "stuff", names=OLDBRICK, rot=(4, 20, 5), j=0.010, dens=0.9)
    aged(S, n0, age)
    walls = len(S.parts)

    # the aerial: a birch pole, a bicycle rim wired to its head, the wire down to the roof and in by the window
    px, pz = -W / 2 - 0.32, -D / 2 - 0.36
    F(0, 0, 0)

    def birch(c, rgb):
        rgb = ramp(0.6 + 0.6 * (c.n(0.12, 541, 2) - 0.5), "SILICATE_DARK WHITEWASH_DARK WHITEWASH_LIGHT".split())
        rgb = mix(rgb, "COAL", (c.n((0.06, 0.018, 0.06), 542) > 0.72) * 0.9)
        return mix(rgb, "MUD", ss(0.6, 0.1, c.P[..., 1]) * 0.8)
    S.tube([(px, -0.05, pz), (px + 0.04, 1.6, pz + 0.03), (px - 0.03, 2.9, pz), (px + 0.09, 4.05, pz + 0.04)], [0.058, 0.052, 0.042, 0.030], 6, "bark", bump=0.004, dens=0.8, decal=birch)
    for y in (1.0, 1.9):
        S.tube([(px + 0.05, y, pz - 0.05), (px + 0.06, y + 0.02, pz + 0.06), (-W / 2 + 0.02, y, -D / 2 + 0.02)], 0.008, 3, "metal", caps=False, dens=0.7)
    c0 = A(px + 0.10, 3.86, pz + 0.07)
    B = kit.turn(8, 38, 6)
    rim = lambda a, q: c0 + B @ A(0, q * np.sin(a), q * np.cos(a))
    S.tube([rim(a, 0.38) for a in np.arange(14) * np.pi / 7], 0.022, 4, "metal", closed=True, dens=1.0, **TINNED)
    for k in range(5):
        a = np.pi * k / 5 + 0.2
        S.tube([rim(a, 0.37), rim(a + np.pi, 0.37)], 0.009, 3, "metal", caps=False, dens=0.6)
    roof = A(0.62, Yo(0.62) + 0.42, 1.05)
    F(0.62, 1.05, 0, Yo(0.62))
    beam(S, (0, 0.02, 0), (0.05, 0.46, 0.02), (0.035, 0.045), tone="dark", nails=())
    F(0, 0, 0)
    a, b = A(px + 0.09, 4.00, pz + 0.05), roof + A(0.05, 0.02, 0.02)
    line = [a + (b - a) * k - A(0, 0.42 * 4 * k * (1 - k), 0) for k in np.linspace(0, 1, 9)]
    S.tube(line, 0.014, 3, "metal", caps=False, dens=0.5, paint=("COAL", "TAR"), amount=0.2)
    for p in (line[1], line[7]):                               # porcelain eggs
        S.tube([p - A(0.05, 0.0, 0.0), p, p + A(0.05, 0.0, 0.0)], [0.012, 0.028, 0.012], 6, "stuff", names="SILICATE_DARK WHITEWASH_DARK WHITEWASH_LIGHT", dens=1.2)
    S.tube([b, (W / 2 + 0.05, 2.28, 1.02), (W / 2 + 0.07, 1.90, 0.80), (W / 2 + 0.03, 1.74, 0.36), (W / 2 - 0.10, 1.70, 0.30)], 0.007, 3, "stuff", names=DULL, caps=False, dens=0.7)

    # ---- inside
    bx, bz = cfg["bench"]["at"]
    top = cfg["bench"]["top"]
    L, T = cfg["bench"]["size"]

    def litter(c, rgb):                                        # solder drips, snipped wires, a scrap of lino
        x, z = c.P[..., 0], c.P[..., 2]
        lino = (np.abs(x + 0.10 + 0.08 * z) < 0.62 + 0.06 * (c.n(0.10, 551) - 0.5)) & (np.abs(z - 0.15) < 1.05 + 0.10 * (c.n(0.12, 552) - 0.5)) & (c.n(0.17, 553, 2) < 0.70)
        chk = (np.floor((x + 5) / 0.17) + np.floor((z + 5) / 0.17)) % 2
        rgb = np.where(lino[..., None], mix(ramp(0.45 + 0.35 * (c.n(0.2, 554, 3) - 0.5) + 0.3 * chk + 0.1 * (c.fine - 0.5), "GUARD_BOOTS RUST WOOD_DARK DIRT WOOL_DARK".split()), "COAL", (c.n(0.08, 557, 2) > 0.68) * 0.6), rgb)
        near = ss(0.9, 0.2, np.abs(x - bx + 0.5))
        rgb = mix(rgb, "ALUMINIUM", (c.n(0.020, 555, 1) > 0.93) * near * 0.8)
        return mix(rgb, "COPPER_DARK", (np.abs(np.sin(c.u * 50 + 14 * c.n(0.1, 556))) < 0.03) * (c.n(0.05, 558) > 0.6) * near * 0.9)
    earth(S, W, D, 0.70, 559, litter, 9)
    beam(S, (d0 - 0.02, 0.040, D / 2 + 0.24), (d1 + 0.10, 0.046, D / 2 + 0.31), (0.028, 0.26), tone="dark", nails=(), skip="-x")

    S.frame((bx, 0, bz), (0, -90, 0))                          # as in the cellar: x along the table, z towards him
    table(S, -L / 2, L / 2, -T / 2, T / 2, top, 0.060, "varnish", "x", 4, 0.045, low=0.20)
    q = lambda x, y, z: (x - 1.20, y, z + 4.13)

    def tracks(own, w, h):
        def f(c, rgb):
            if c.face != "+y":
                return rgb
            r2 = np.random.default_rng(own)
            lines = [[(u, v), (u + r2.uniform(-0.08, 0.08), v), (u + r2.uniform(-0.08, 0.08), v + r2.uniform(-0.07, 0.07))] for u, v in r2.uniform((0.02, 0.02), (w, h), (16, 2))]
            rgb = mix(rgb, "COPPER_DARK", c.strokes(lines, 0.005) * 0.85)
            return mix(rgb, "SILICATE_LIGHT", sum(c.disc(a, b, 0.005) for a, b in r2.uniform((0.02, 0.02), (w, h), (18, 2))))
        return f
    board = "OIL_GREEN_DARK CIRCUIT_GREEN LAMPERIA_GREEN"
    S.box(q(1.10, 0.853, -4.05), (0.28, 0.010, 0.20), "stuff", rot=(0, 6, 0), names=board, dens=2.0, damp=0, decal=tracks(12, 0.26, 0.18))
    for a, b, s in ((1.18, -4.09, 0.05), (1.13, -4.01, 0.05), (1.03, -4.08, 0.045)):
        S.box(q(a, 0.866, b), (s, 0.016, 0.03), "stuff", rot=(0, 6, 0), names=DULL, dens=1.5, damp=0)
    for a, b, k in ((1.06, -3.99, 0.012), (1.21, -4.02, 0.009)):
        S.tube([q(a, 0.858, b), q(a, 0.888, b)], k, 6, "metal", paint=GREYP, amount=0.2, dens=2)
    for a, inside in ((0.99, "TAR SOOT CINDER"), (0.87, "LEAD_GREY ALUMINIUM SILICATE_LIGHT"), (0.75, "WALLPAPER_DARK GUARD_BRASS WOOD_DARK")):    # tins with sorted bits
        S.lathe(q(a, 0.845, -4.33), [(0.046, 0), (0.05, 0.004), (0.05, 0.05), (0.046, 0.05), (0.044, 0.036)], 8, "metal", caps=False, paint=("ALUMINIUM", "LEAD_GREY"), amount=0.45, dens=1.6)
        S.tube([q(a, 0.875, -4.33), q(a, 0.880, -4.33)], 0.045, 8, "stuff", names=inside, cell=0.02, grit=0.8, dens=2, damp=0)
    c1 = A(*q(1.15, 1.13, -4.10))                              # the magnifier on its arm
    S.tube([c1 + 0.085 * A(np.cos(a), 0.12 * np.cos(a), np.sin(a)) for a in np.arange(10) * np.pi / 5], 0.011, 4, "stuff", closed=True, names=DULL, dens=1.5)
    S.tube([q(1.23, 1.14, -4.14), q(1.42, 1.22, -4.25), q(1.60, 1.18, -4.33)], 0.0085, 4, "metal", dens=1.4, caps=False)
    S.tube([q(1.61, 0.86, -4.33), q(1.61, 1.19, -4.33)], 0.0085, 4, "metal", dens=1.4)
    S.lathe(q(1.61, 0.845, -4.33), [(0.062, 0), (0.062, 0.018), (0.02, 0.03)], 8, "metal", dens=1.5, paint=("CINDER", "COAL"), amount=0.4)
    S.box(q(1.44, 0.857, -3.95), (0.10, 0.022, 0.08), "metal", dens=1.6, paint=GREYP, amount=0.5)
    S.tube([q(1.56, 0.875, -4.03), q(1.44, 0.882, -4.02), q(1.39, 0.890, -4.015), q(1.31, 0.895, -4.01)], [0.016, 0.015, 0.007, 0.005], 6, "stuff", names="COAL GUARD_GREEN GAS_BOTTLE_GREEN", dens=1.8)
    S.tube([q(1.56, 0.875, -4.03), q(1.70, 0.86, -4.0), q(1.85, 0.853, -4.1), q(1.90, 0.62, -4.2), q(1.66, 0.42, -4.2)], 0.006, 3, "stuff", names=DULL, dens=1.0, caps=False)
    chassis(S, tuple(A(bx, top, bz) + kit.turn(0, -90, 0) @ A(-0.53, 0, 0.09)), -72, 5)
    # under it the battery the lamp burns from
    S.frame((bx + 0.02, 0.215, bz - 0.20), (0, -80, 0))
    S.box((0, 0.10, 0), (0.30, 0.20, 0.17), "stuff", names=DULL, dens=1.4, j=0.003, damp=0, decal=lambda c, rgb: mix(mix(rgb, "WHITEWASH_DARK", (c.n(0.03, 561) > 0.70) * (c.v < 0.05) * 0.8), "WHITEWASH_DARK", c.text("6СТ 60", 0.03, 0.05, 0.030, 0.008, 3) * 0.8) if c.face in ("+z", "-z") else rgb)
    for x, k in ((-0.11, "COPPER_DARK"), (0.11, "SILICATE_DARK")):
        S.tube([(x, 0.20, 0.04), (x, 0.225, 0.04)], 0.014, 6, "stuff", names="LEAD_GREY " + k, dens=2, damp=0)

    # the lamp: a tin can with a car bulb in it, on its own wire from the battery
    lx, ly, lz = cfg["lamp"]["at"]
    ly += 0.05                                                 # the light itself burns at the mouth of the can
    F(lx, lz, 0, ly, 0, 7)
    S.lathe((0, -0.03, 0), [(0.066, 0), (0.064, 0.02), (0.062, 0.115), (0.056, 0.125), (0.012, 0.128)], 9, "metal", paint=("ALUMINIUM", "LEAD_GREY"), amount=0.5, dens=1.8, caps=False, damp=0)
    S.lathe((0, -0.028, 0), [(0.062, 0.0), (0.059, 0.115), (0.010, 0.118)][::-1], 9, "stuff", names="WALLPAPER_DARK PAPER WHITEWASH_LIGHT", caps=False, dens=1.0, damp=0)
    F(0, 0, 0)
    S.tube([(lx, ly + 0.09, lz), (lx - 0.02, ly + 0.40, lz), (lx + 0.02, float(Y(lx)) - 0.05, lz + 0.02)], 0.007, 3, "stuff", names=DULL, caps=False, dens=0.8)
    S.tube([(lx, ly + 0.42, lz), (0.95, 2.03, -0.70), (1.20, 1.90, -1.02), (1.21, 0.90, -1.04), (1.20, 0.45, -1.00), (bx + 0.02, 0.44, bz - 0.30)], 0.007, 3, "stuff", names=DULL, caps=False, dens=0.8)
    S.piece("glow")
    F(lx, lz, 0, ly, 0, 7)
    S.lathe((0, -0.025, 0), [(0.004, 0), (0.024, 0.012), (0.028, 0.034), (0.014, 0.062)], 8, "stuff", caps=False, names="PAPER TEXT_PAPER", dens=2.2, dust=0, dirt=0, damp=0)
    S.piece("all")

    # the shelf of gutted sets on the back wall
    zz = -D / 2 + 0.04
    F(0, 0, 0)
    for y, x0, x1, tip in ((1.16, -1.16, 0.38, 0.010), (1.55, -1.10, 0.30, -0.020)):
        beam(S, (x0, y - tip, zz + 0.13), (x1, y + tip, zz + 0.13), (0.24, 0.026), tone=("brown", "old")[y > 1.3], nails=(), damp=0, dens=0.9)
        for x in (x0 + 0.14, x1 - 0.16):
            beam(S, (x, y - 0.24, zz + 0.01), (x, y - 0.02, zz + 0.20), (0.022, 0.035), tone="dark", nails=())
    chassis(S, (-0.92, 1.18, zz + 0.13), 6, 21)
    chassis(S, (-0.48, 1.175, zz + 0.13), -9, 22, case=True)
    chassis(S, (0.10, 1.18, zz + 0.12), 172, 24)
    chassis(S, (-0.78, 1.575, zz + 0.12), -5, 25, case=True)
    chassis(S, (-0.26, 1.565, zz + 0.12), 12, 27)
    F(0.10, zz + 0.13, 0, 1.575, 0, 0)                         # a loudspeaker out of one of them
    S.lathe((0, 0.0, 0.0), [(0.085, 0), (0.082, 0.012), (0.040, 0.055), (0.036, 0.085)], 9, "stuff", names="COAL SOOT WOOL_DARK", axis=(0.05, 0.5, 1), dens=1.4, damp=0)

    # a crate of valves stood on their feet in rows, some with the silver top
    F(-0.88, -1.26, 5, 0.03)
    for z in (-0.17, 0.17):
        for i in range(3):
            beam(S, (-0.235, 0.055 + 0.118 * i, z), (0.235, 0.055 + 0.118 * i + r.normal(0, 0.005), z), (0.104, 0.013), tone=("brown", "old", "grey")[(i + (z > 0)) % 3], damp=0, decal=(lambda c, rgb: mix(rgb, "COAL", c.text("6П14П", 0.10, 0.03, 0.040, 0.009, 4) * 0.8) if c.face == "+z" else rgb) if (i == 1 and z > 0) else None)
    for x in (-0.232, 0.232):
        for i in range(3):
            beam(S, (x, 0.055 + 0.118 * i, -0.165), (x, 0.055 + 0.118 * i, 0.165), (0.013, 0.104), tone=("grey", "brown")[i % 2], damp=0)
    S.box((0, 0.27, 0), (0.45, 0.012, 0.32), "stuff", names="COAL WOOD_DARK STRAW", skip="-y", dens=1.0, cell=0.04, damp=0)
    for i in range(5):
        for k in range(3):
            if (i, k) in ((3, 0), (1, 2)):
                continue
            x, z = -0.17 + 0.083 * i + r.normal(0, 0.006), -0.10 + 0.098 * k
            h, t = r.uniform(0.10, 0.14), r.normal(0, 0.016)
            S.tube([(x, 0.275, z), (x + t, 0.275 + h * 0.82, z), (x + t, 0.275 + h, z)], [0.024, 0.024, 0.009], 5, "stuff", names=("CAB_GLASS GLASS_DIRTY SILICATE_LIGHT", "COAL LEAD_GREY ALUMINIUM", "CAB_GLASS TILE_GREEN_GREY WHITEWASH_LIGHT")[(i + k) % 3], dens=1.1, damp=0, dust=0.3, solid=False)

    # a television without its back by the door, screen to the wall: the tube's neck and coils look at you
    F(0.92, 1.12, 196, 0.035)

    def telly(c, rgb):
        if c.face == "+z":                                     # the open back: dark, wires, a board
            inn = c.rect(0.025, 0.025, c.w - 0.025, c.h - 0.03)
            rgb = mix(rgb, "NEAR_BLACK", inn * 1.0)
            rgb = np.where(((c.rect(0.05, 0.24, 0.20, 0.39)) > 0.5)[..., None], ramp(c.fine, board.split()), rgb)
            w = c.strokes([[(0.10, 0.30), (0.2, 0.10), (0.36, 0.14)], [(0.40, 0.36), (0.30, 0.30), (0.44, 0.10)], [(0.16, 0.36), (0.34, 0.38)]], 0.008)
            return mix(rgb, "RUST", w * 0.9)
        return rgb
    S.box((0, 0.22, 0), (0.49, 0.42, 0.40), "wood", tone="varnish", paint=("VARNISH_LIGHT", "VARNISH"), peel=0.44, j=0.005, dens=1.2, skip="-y", damp=0.3, decal=telly)
    S.lathe((0.02, 0.24, 0.16), [(0.150, 0.0), (0.090, 0.07), (0.036, 0.12), (0.026, 0.21), (0.020, 0.215)], 9, "stuff", axis=(0, 0, 1), names="COAL CAB_GLASS GLASS_DIRTY", dens=1.1, damp=0)
    S.lathe((0.02, 0.24, 0.235), [(0.062, 0), (0.066, 0.02), (0.050, 0.05)], 8, "stuff", axis=(0, 0, 1), names="COPPER_DARK VARNISH COPPER_DARK", dens=1.4, damp=0)

    # on the felt wall inside: two circuit diagrams, thumbed; a coil of wire on a nail
    def scheme(own):
        def f(c, rgb):
            r2 = np.random.default_rng(own)
            lines = []
            for _ in range(9):
                u, v = r2.uniform(0.04, c.w - 0.08), r2.uniform(0.05, c.h - 0.10)
                lines += [[(u, v), (u + 0.07, v), (u + 0.07, v + 0.06)], [(u, v), (u, v + r2.uniform(0.03, 0.09))]]
            rgb = mix(rgb, "TAR", c.strokes(lines, 0.008) * 0.85)
            rgb = mix(rgb, "WOOL_DARK", ss(0.55, 0.8, c.n(0.10, own, 3)) * 0.6)
            return rgb, (np.minimum(np.minimum(c.u, c.w - c.u), np.minimum(c.v, c.h - c.v)) + 0.03 * (c.n(0.05, own + 1, 2) - 0.6) > 0).astype(float)
        return f
    F(-W / 2 + 0.05, 0, 0)
    for z, y, w, h, tilt, own in ((-0.62, 1.42, 0.46, 0.34, 3, 571), (0.02, 1.35, 0.32, 0.44, -4, 573)):
        S.frame((-W / 2 + 0.05, y, z), (tilt, 0, 0))
        S.grid([[(0.012 * np.sin(2 * k + i) + 0.03 * (i == 2) * (k == 2), h / 2 - h * i / 2, w / 2 - w * k / 2) for k in range(3)] for i in range(3)], "stuff", layer="cut", names="WALLPAPER_DARK COAX_CREAM PAPER", dens=1.6, damp=0, decal=scheme(own))
    S.frame((-W / 2 + 0.07, 1.50, 0.62), (0, 0, 0))
    for t in range(3):
        k = 0.13 * (1 - 0.1 * t)
        S.tube([(0.012 * t, -k + k * np.sin(a), k * 0.85 * np.cos(a)) for a in np.arange(8) * np.pi / 4], 0.009, 3, "stuff", closed=True, names=("RUST COPPER_DARK", DULL, "WHITEWASH_DARK SILICATE_DARK")[t], dens=0.9)
    S.frame()

    # pushed back and to the side by the wind, the round back sunk in the middle
    def push(x, y, z):
        k = np.clip(y, 0, None) / 2.3
        up = ss(2.0, 2.35, y)
        return 0.055 * k + 0.030 * k * np.sin(1.9 * z + 0.6), -0.085 * up * np.exp(-((z + 0.35) / 0.8) ** 2) * np.exp(-(x / 0.9) ** 2) + 0.030 * up * np.sin(1.6 * z + 2.0 * x), -0.065 * k + 0.020 * k * np.sin(2.3 * x)
    lean(S, n0, walls, push)


# ================================================================ what stood there

def nettle(c, rgb):
    """A clump of nettles going black with the first frosts: upright stems, toothed leaves in pairs."""
    r = np.random.default_rng(c.seed)
    m, tone = np.zeros_like(c.u), np.zeros_like(c.u)
    for i in range(7):
        x0, bend = c.w * r.uniform(0.16, 0.84), r.normal(0, 0.10)
        H = c.h * r.uniform(0.55, 0.98)
        pt = lambda k: (x0 + bend * k ** 2, c.h - H * k)
        s = c.strokes([[pt(k) for k in np.linspace(0, 1, 5)]], 0.015)
        m = np.maximum(m, s)
        for k in np.linspace(0.22, 1.0, 8):
            u, v = pt(k)
            q = 0.085 * (1.15 - 0.7 * k) * r.uniform(0.8, 1.2)
            for w in (-1, 1):
                d = np.abs(c.u - (u + w * q * 0.6)) / (q * 0.75) + np.abs(c.v - (v + 0.35 * (c.u - u) * w)) / (q * 0.33)
                hit = d < 1.0 + 0.35 * (c.fine - 0.5)
                m = np.maximum(m, hit)
                tone = np.where(hit, r.random(), tone)
    foot = (c.v > c.h - 0.07 - 0.10 * c.n((0.03, 9, 0.03), 581)) & (np.abs(c.u - c.w / 2) < c.w * 0.40)
    return ramp(0.15 + 0.62 * tone + 0.25 * (1 - c.v / c.h) + 0.2 * (c.fine - 0.5), "COAL GRASS_DARK GRASS_DARK MOSS GRASS_DULL".split()), np.maximum(m, foot * 1.0)


def ruin(S, cfg):
    r = S.rng
    W, D = cfg["size"]
    age = years(W, D, [])
    F = lambda x, z, ry, y=0.0, rx=0.0, rz=0.0: S.frame((x, y, z), (rx, ry, rz))
    S.piece("all")
    n0 = len(S.parts)
    F(0, 0, 0)

    def rotten(c, rgb):
        hole = c.n((0.10, 0.10, 0.10), 591, 3)
        rgb = mix(rgb, ramp(c.fine, ["COAL", "GUARD_BOOTS", "WOOD_DARK"]), ss(0.55, 0.66, hole) * 0.9)
        return mix(rgb, ramp(c.fine, ["MOSS", "GRASS_DULL"]), ss(0.58, 0.7, c.n(0.12, 592, 3)) * (c.N[..., 1] > 0.3) * 0.8)
    o = dict(tone="dark", decal=rotten, nails=(), skip="-y")
    # the floor frame: sills sunk each to its own depth, one snapped, joists, what is left of the floor
    beam(S, (-W / 2, 0.06, -D / 2), (-W / 2 + 0.06, 0.09, D / 2), (0.13, 0.13), j=0.012, **o)
    beam(S, (W / 2, 0.03, -D / 2), (W / 2 - 0.02, 0.07, 0.25), (0.13, 0.13), j=0.012, **o)
    beam(S, (W / 2 + 0.06, 0.02, 0.42), (W / 2 + 0.22, 0.05, D / 2 - 0.05), (0.13, 0.13), j=0.014, **o)
    beam(S, (-W / 2 - 0.06, 0.09, D / 2), (0.55, 0.03, D / 2 + 0.04), (0.13, 0.12), j=0.012, **o)
    beam(S, (-W / 2, 0.05, -D / 2), (W / 2, 0.08, -D / 2 + 0.03), (0.13, 0.13), j=0.012, **o)
    for x, t in ((-0.62, 0.02), (0.08, -0.03), (0.70, 0.05)):
        beam(S, (x, 0.05 + t, -D / 2 + 0.05), (x + 0.09, 0.03, D / 2 - (0.05 if t > 0 else 1.1)), (0.08, 0.09), j=0.010, **o)
    for z0, L, x, a in ((-1.38, 2.3, -0.10, 2), (-1.20, 1.5, -0.45, -3), (-0.98, 2.1, 0.10, 1), (-0.72, 0.9, 0.62, 7), (-0.55, 1.2, -0.62, -6), (0.10, 0.8, -0.80, 12)):
        F(x, z0, a, 0.115 + r.normal(0, 0.01), r.normal(0, 3), r.normal(0, 1.5))
        S.box((0, 0, 0), (L, 0.024, r.uniform(0.13, 0.19)), "wood", tone=("dark", "old", "brown")[r.integers(3)], j=0.010, decal=rotten, dens=0.9, skip="-y")

    # two corner posts, a stub of a rail still on one
    F(0, 0, 0)
    beam(S, (-W / 2 + 0.06, 0.02, D / 2 - 0.10), (-W / 2 + 0.34, 1.86, D / 2 - 0.34), (0.14, 0.14), tone="grey", j=0.012, nails=())
    beam(S, (W / 2 - 0.02, 0.02, -D / 2 + 0.06), (W / 2 - 0.36, 1.42, -D / 2 + 0.30), (0.15, 0.14), tone="old", j=0.014, nails=())
    beam(S, (-W / 2 + 0.30, 1.52, D / 2 - 0.36), (-W / 2 + 0.52, 1.34, 0.42), (0.05, 0.10), tone="dark", j=0.008)
    S.tube([(-W / 2 + 0.33, 1.80, D / 2 - 0.30), (-W / 2 + 0.44, 1.40, D / 2 - 0.10), (-W / 2 + 0.40, 0.96, D / 2 - 0.16)], 0.007, 3, "metal", caps=False, dens=0.7)

    # a whole wall that fell inwards and lies half over the frame: boards on two rails, some gone, a hole where a window was
    S.frame((-1.05, 0.30, -0.55), (4, 96, -76))
    planks(S, 0, 0.0, 1.82, -0.85, 0.95, OLD, w=0.17, ragged=0.07, gap=0.012, gone=(4,), broken=(2, 7), paint=GREEN, peel=0.68)
    for y in (0.34, 1.42):
        beam(S, (0.040, y, -0.90), (0.040, y + 0.04, 0.98), (0.045, 0.08), tone="dark", nails=())
    # a rag of tar paper caught on it, a sash with one pane, bricks of the footing
    F(0.32, 0.62, 24, 0.16)
    S.grid([[(-0.62 + 1.2 * k / 5, 0.05 * np.sin(1.9 * k + i) + 0.05 * (i == 1), -0.45 + 0.9 * i / 3) for k in range(6)] for i in range(4)][::-1], "stuff", layer="cut", names="TAR", dens=0.75, dust=0.5, decal=lambda c, rgb: felt(c))
    S.frame((1.30, 0.10, 0.80), (0, -78, 62))
    window(S, 0.80, 0.94, [("y", 0.5, 0, 1), ("z", 0.64, 0.5, 1)], [(0, 0.5, 0, 1, "cracked"), (0.5, 1, 0.64, 1, "white")])
    for x, z in ((-1.34, -1.70), (-1.20, 1.72), (1.36, -1.52), (1.10, -1.76), (-0.40, 1.80), (0.30, 0.95)):
        S.frame((x, 0.04, z), (r.normal(0, 9), r.uniform(0, 180), r.normal(0, 9)))
        S.box((0, 0, 0), (0.25, 0.115, 0.12), "stuff", names=OLDBRICK, j=0.010, dens=0.8, skip="-y")
    aged(S, n0, age)

    # nettles: they stand where people lived; thick in the corners and up through the floor
    F(0, 0, 0)
    spots = [(-1.30, -1.35), (-1.42, -0.30), (-1.36, 0.62), (-0.95, -1.78), (0.10, -1.72), (0.92, -1.80), (1.50, -1.00), (1.46, -0.10), (0.40, 0.18), (-0.10, 1.12), (0.92, 0.42), (-1.52, 1.62), (1.52, 1.30), (0.55, -0.35), (-0.52, 1.92)]
    for i, (x, z) in enumerate(spots):
        x, z = x + r.normal(0, 0.06), z + r.normal(0, 0.06)
        w, h = r.uniform(0.60, 0.90), r.uniform(0.75, 1.30) * (0.55 if z > 1.7 else 1)
        a = r.uniform(0, 90)
        for b in (a, a + 80 + r.uniform(0, 20)):
            d = A(np.cos(np.radians(b)), 0, np.sin(np.radians(b))) * w / 2
            t = A(r.normal(0, 0.06), h, r.normal(0, 0.06))
            p = A(x, -0.02, z)
            S.quad(p - d + t, p + d + t, p + d, p - d, "stuff", hard="", layer="cut", names="GRASS_DARK", dens=0.85, dust=0, dirt=0.3, damp=0.3, decal=nettle)
    for x, z in ((1.62, 0.55), (-1.62, 0.15), (-0.45, -1.95)):
        d = A(0.27, 0, 0.05)
        p, t = A(x, -0.02, z), A(r.normal(0, 0.05), 1.1, 0)
        S.quad(p - d + t, p + d + t, p + d, p - d, "stuff", hard="", layer="cut", names="STRAW", dens=0.9, dust=0, dirt=0.5, decal=stalks("umbel"))

    # the board: planks on a stake, the price in whitewash with a wide brush, the promise under it
    b = cfg["ruin"]["board"]
    bw, bh = b["size"]
    at = A(b["at"][0], 0, b["at"][1])
    S.frame(at, (-2.5, b["ry"], 0))
    S.tube([(-0.05, -0.05, -0.06), (0.02, 0.9, -0.055), (0.0, b["h"] + 0.10, -0.05)], [0.050, 0.045, 0.040], 6, "bark", bump=0.005, dens=0.9)
    beam(S, (0.50, 0.0, -0.42), (0.10, 1.30, -0.075), (0.035, 0.07), tone="dark", nails=())
    words = [w.upper().translate(SAME) for w in cfg["board"]]
    sizes = (0.122, 0.128, 0.090, 0.084, 0.082)
    tops = (0.050, 0.268, 0.488, 0.708, 0.888)

    def brush(c, rgb):
        if c.face != "+z":
            return rgb
        rgb = rgb * (1 - 0.35 * ss(0.5, 0.8, c.n((0.05, 2.0, 0.05), 595)))[..., None]
        for v in (0.255, 0.475, 0.690, 0.875):                 # the joints between the planks
            rgb = mix(rgb, "NEAR_BLACK", ss(0.012, 0.004, np.abs(c.v - v - 0.006 * np.sin(4 * c.u + v * 9))))
        for i, (w, s, v) in enumerate(zip(words, sizes, tops)):
            wide = sum(0.6 if ch in " ." else 1.28 for ch in w) * s
            ink = c.text(w, max(0.04, (c.w - wide) / 2 + (-0.05, 0.03, 0.0, -0.10, 0.02)[i]), v, s, s * 0.235, 31 + i, 0.03)
            worn = 0.55 * c.n(0.09, 596 + i, 3) + 0.35 * c.fine < 0.70
            rgb = mix(rgb, "WHITEWASH_LIGHT" if i < 3 else "WHITEWASH_DARK", ink * worn * 0.95)
        for u in (0.40 * c.w, 0.60 * c.w):
            for v in (0.13, 0.36, 0.58, 0.79, 1.02):
                rgb = mix(rust_run(c, rgb, u, v, 0.10, 0.012), "TAR", c.disc(u, v, 0.011))
        return mix(rgb, "MUD", (c.fine > 0.72) * ss(0.30, 0.0, c.h - c.v) * 0.8)
    S.frame(at + A(0, b["h"] - bh / 2, 0.0), (-2.5, b["ry"], -2.0))
    S.box((0, 0, 0), (bw, bh, 0.030), "wood", tone="dark", shade=-0.12, j=0.014, dens=1.7, back=0.35, backs="-z+x-x+y-y", decal=brush, dirt=0.3)
    S.frame()


SETS = {"shed": shed, "ruin": ruin}
