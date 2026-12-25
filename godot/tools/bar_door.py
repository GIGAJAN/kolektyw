"""The front door of the station bar (#1123): sagging planks in old blue paint, a sheet of tin nailed over what the boots broke, wired glass, a bolt; and the mat before it.
It stands in the front wall (the room's far z; you look along +z, so x runs to the LEFT) and does not open in the sample. Numbers: data/bar/sample.json "door".
"""
import numpy as np
import bar_paint
import cellar_props_kit as kit
from cellar_props_kit import A, mix, ramp, ss

BLUE = ("GUARD_OLD_CAP_TOP", "BUM_BEANIE_B")
IRON = dict(amount=.7, damp=0, solid=False)


def door(S, cfg):
    from bar_shapes import leaf                                        # (bar_shapes lists this file's set)
    d, D = cfg["door"], cfg["room"]["z"][1]
    (x0, x1), h, z = d["x"], d["h"], D + d["back"]
    S.piece("door")
    old = dict(tone="grey", paint=BLUE, peel=.52, dirt=.7, dust=.4, damp=.4)
    # the hole in the wall, its casing and the threshold everybody trips over
    p = dict(names="WOOD WALLPAPER_DARK WHITEWASH_DARK SILICATE_LIGHT", dirt=.7, dust=0, damp=.3, dens=.6)
    a, b = D - .001, z + .02
    S.quad((x0, h, b), (x0, h, a), (x0, 0, a), (x0, 0, b), "stuff", hard="", **p)
    S.quad((x1, h, a), (x1, h, b), (x1, 0, b), (x1, 0, a), "stuff", hard="", **p)
    S.quad((x0, h, b), (x1, h, b), (x1, h, a), (x0, h, a), "stuff", hard="", **p)
    for x, lean in ((x0 - .030, .25), (x1 + .030, -.35)):
        S.box((x, h / 2 + .012, D - .010), (.064, h + .02, .020), "wood", rot=(0, 0, lean), skip="+z-y", **old)
    S.box(((x0 + x1) / 2, h + .034, D - .011), (x1 - x0 + .15, .066, .021), "wood", rot=(0, 0, -.5), skip="+z", **old)
    S.box(((x0 + x1) / 2, .010, D + .015), (x1 - x0 - .004, .026, .11), "wood", tone="dark", skip="-y-x+x+z", dirt=.5, damp=.3)
    # the leaf hangs from its right side as you look at it and has dropped on the other
    S.frame((x0 + .008, .016, z), (0, 0, -.45))
    inner_face(S, x1 - x0 - .016, h - .030, (d["pane"][0] - x0, d["pane"][1] - x0, d["pane"][2], d["pane"][3]))
    S.frame()
    leaf(S, (-2.62, 1.265, z - .006), (-1, 0, 0), (0, -1, 0), .25, .15, bar_paint.card((("НЕ ХЛОПАТЬ", .016, .026, .0165), ("ВИТЯ СПИТ", .028, .084, .0150)), "GUARD_ARMBAND", "WALLPAPER WALLPAPER_LIGHT PAPER"), .012, -4)
    # the mat: a bit of ribbed rubber, one corner always turned up
    x, zz, mw, md, ry = d["mat"]
    S.piece("mat")
    S.frame((x, 0, zz), (0, ry, 0))
    g = []
    for v in np.linspace(-.5, .5, 5):
        row = []
        for u in np.linspace(-.5, .5, 8):
            lift = .055 * max(0, -u - v - .62) / .38 + .004 * np.sin(u * 17 + v * 9)
            row.append((u * mw + .02 * max(0, -u - v - .62), .012 + lift, v * md))
        g.append(row)
    S.grid(g, "mat", dirt=.3, dust=.6, damp=0)
    loop = g[-1] + [q[-1] for q in g[-2::-1]] + g[0][-2::-1] + [q[0] for q in g[1:]]
    S.grid([loop, [(a, max(b - .016, 0), c) for a, b, c in loop]], "stuff", names="COAL SOOT CINDER", dens=.5, dirt=.3, damp=0)
    S.frame()


def inner_face(S, w, t, pane):
    """The side of the leaf that looks into the room, w x t metres, hinges at x 0; z 0 = its boards, everything else stands out towards -z. pane = the glass: x, x, y, y."""
    old = dict(tone="grey", paint=BLUE, peel=.52, dirt=.7, dust=.4, damp=.4)
    S.quad((w, t, 0), (0, t, 0), (0, 0, 0), (w, 0, 0), "boards", hard="", tones=("grey", "brown"), width=.13, rails=(.12, 1.05, 1.92), paint=BLUE, peel=.46, dirt=.6, dust=0, damp=.5, decal=leaf_wear)
    S.box((w / 2 + .006, .50, -.004), (w - .05, .80, .006), "metal", rot=(0, 0, .8), paint=("LEAD_GREY", "CINDER"), amount=.52, dirt=.5, dust=0, damp=.4, skip="+z", decal=tin)
    # the glass: a dark hole with wire in it, four laths round it
    l, r, lo, hi = pane
    S.quad((r, hi, -.003), (l, hi, -.003), (l, lo, -.003), (r, lo, -.003), "wired", hard="lrtb", dirt=0, dust=0, damp=0)
    for c, s, q in (((l - .016, (lo + hi) / 2), (.036, hi - lo + .06), .4), ((r + .016, (lo + hi) / 2), (.036, hi - lo + .06), -.5), (((l + r) / 2, hi + .016), (r - l + .02, .036), .3), (((l + r) / 2, lo - .016), (r - l + .02, .036), -.2)):
        S.box((*c, -.010), (*s, .020), "wood", rot=(0, 0, q), skip="+z", **old)
    # bolt, pull and hinges
    S.tube([(w - .33, 1.135, -.020), (w + .004, 1.135, -.020)], .0105, 6, "metal", paint=("ALUMINIUM", "LEAD_GREY"), **dict(IRON, amount=.35))
    S.tube([(w - .20, 1.135, -.020), (w - .20, 1.128, -.062)], .008, 5, "metal", paint=("ALUMINIUM", "LEAD_GREY"), **dict(IRON, amount=.35))
    for x in (w - .29, w - .06):
        S.box((x, 1.135, -.012), (.034, .062, .030), "metal", rot=(0, 0, 3 if x < w - .1 else -4), skip="+z", **IRON)
    S.tube([(w - .075, .86, -.002), (w - .075, .865, -.052), (w - .078, .99, -.055), (w - .075, 1.00, -.002)], .009, 6, "metal", caps=False, paint=("GUARD_BRASS", "WALLPAPER_DARK"), amount=.35, damp=0, solid=False)
    for y in (.26, 1.74):
        S.box((.10, y, -.005), (.20, .036, .006), "metal", skip="+z", **IRON)
        S.tube([(.004, y - .045, -.010), (.004, y + .045, -.010)], .010, 6, "metal", **IRON)


def leaf_wear(c, rgb):
    """Grease round the pull and the bolt, bare wood where shoulders push, boot marks under them."""
    u, y = c.w - c.u, c.h - c.v                                          # u from the hinges
    mid = c.n(.10, 601, 3)
    hand = np.maximum(bar_paint.spot(u, y, c.w - .10, 1.02, .22, .34), .8 * bar_paint.spot(u, y, .45, 1.30, .45, .16))
    rgb = mix(rgb, "MUD", ss(.05, .7, hand + .4 * (mid - .5)) * .50)
    rgb = mix(rgb, "DIRT", (hand + .8 * (mid - .5) > .60) * .25)
    r = np.random.default_rng(17)
    ln = [[(c.w - a, c.h - b), (c.w - a - L, c.h - b + q)] for a, b, L, q in zip(r.uniform(.1, .8, 26), r.uniform(.92, 1.9, 26), r.uniform(.03, .14, 26), r.normal(0, .03, 26))]
    rgb = mix(rgb, "SOOT", c.strokes(ln, .005) * .7)
    return mix(rgb, "COAL", ss(.02, .0, np.minimum(c.u, c.w - c.u)) * .8)


def tin(c, rgb):
    """Nailed on crooked, kicked ever since."""
    if c.face != "-z":
        return rgb
    mid = c.n(.12, 611, 3)
    r = np.random.default_rng(23)
    for _ in range(9):                                                  # dents: a dark hollow with one bright lip
        u, v, q = r.uniform(.08, c.w - .08), c.h - abs(r.normal(.10, .16)), r.uniform(.025, .06)
        d = np.hypot(c.u - u, (c.v - v) * 1.3) / q
        rgb = mix(rgb, "SOOT", ss(1, .2, d) * .55)
        rgb = mix(rgb, "ALUMINIUM", (np.abs(d - 1) < .14) * (c.v < v) * .45)
    ln = [[(u, c.h - v), (u + r.normal(0, .08), c.h - v + r.normal(0, .02))] for u, v in zip(r.uniform(.05, c.w - .05, 40), np.abs(r.normal(.16, .12, 40)))]
    rgb = mix(rgb, "COAL", c.strokes(ln, .007) * (c.fine > .25) * .7)
    rgb = mix(rgb, "MUD", ss(.35, .0, c.h - c.v + .2 * (mid - .5)) * .6)
    near = np.minimum(np.minimum(c.u, c.w - c.u), np.minimum(c.v, c.h - c.v))
    k = np.where((near == c.u) | (near == c.w - c.u), c.v, c.u) % .118
    nail = np.hypot(k - .05, near - .018)
    rgb = mix(rgb, "RUST_BRIGHT", ss(.018, .008, nail) * .7)
    return mix(rgb, "TAR", (nail < .0065) * .95)


def wired(c, **_):
    """Wired glass with the night behind it: greasy, cracked across, a hand print's worth wiped clean."""
    mid, small = c.n(.09, 621, 3), c.n(.025, 622, 2)
    e = np.minimum(np.minimum(c.u, c.w - c.u), np.minimum(c.v, c.h - c.v))
    t = .22 + .55 * (mid - .5) + .20 * (small - .5) + .10 * (c.fine - .5) + .5 * ss(.09, 0, e + .06 * (mid - .5)) + .16 * ss(.5, 1, c.v / c.h)
    rgb = ramp(t, "NEAR_BLACK COAL CAB_GLASS GLASS_DIRTY WOOD_DARK WALLPAPER_DARK".split())
    s = .036
    a, b = (c.u + c.v) % s, (c.u - c.v) % s                               # diamonds of wire
    rgb = mix(rgb, "MORTAR_GREY", ((a < .0042) | (b < .0042)) * (.35 + .4 * mid))
    gl = np.abs(c.u - .10 - .35 * c.v) < .022                              # one flat streak of the lamp
    rgb = mix(rgb, "GLASS_DIRTY", gl * .5)
    r = np.random.default_rng(29)
    at, q, L = (.02, c.h * .30), -.25, []
    for _ in range(12):
        L.append(at)
        q += r.normal(0, .35)
        at = (at[0] + .045 * np.cos(q * .6), at[1] + .045 * np.sin(q))
    ck = c.strokes([L, [L[5], (L[5][0] + .04, L[5][1] + .10), (L[5][0] + .03, L[5][1] + .20)]], .006)
    return mix(rgb, "WHITEWASH_DARK", ck * .85)


def mat(c, **_):
    big, mid = c.n(.25, 631, 3), c.n(.06, 632, 3)
    rib = np.abs((c.v % .030) / .030 - .5) * 2
    t = .32 + .30 * rib + .5 * (mid - .5) + .15 * (c.fine - .5)
    rgb = ramp(t, "NEAR_BLACK COAL SOOT CINDER MORTAR_DARK".split())
    feet = np.maximum(bar_paint.spot(c.u, c.v, c.w * .36, c.h * .5, .17, .20), bar_paint.spot(c.u, c.v, c.w * .66, c.h * .55, .17, .20))
    rgb = mix(rgb, "DIRT", ss(.0, .8, feet + .7 * (mid - .5)) * (.35 + .5 * (1 - rib)))
    rgb = mix(rgb, "WOOD_DARK", (feet > .55) * (mid > .5) * .7)             # trodden through to its canvas
    return mix(rgb, "WALLPAPER_DARK", ss(.62, .8, big) * (1 - rib) * .5)


kit.MATS.update(wired=wired, mat=mat)
SETS = dict(door=door)
