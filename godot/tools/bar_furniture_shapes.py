"""Furniture of the station bar (#1123): five canteen tables, ten chairs of three kinds, the few things guests left, the fridge, the coat rack and the enamel shade.
World metres of the room, see bar_shapes.py; which piece stands where, how askew and of what kind: data/bar/sample.json. One shape per kind; the wear is painted
piece by piece (bar_furniture_paint.py). A chair is built looking along +z with its feet round (0, 0).
"""
import numpy as np
import bar_furniture_paint as paint
from cellar_props_kit import A

STEEL = dict(paint=("LEAD_GREY", "SOOT"), amount=.42, dirt=.5, dust=.4, damp=.6, solid=False)
UNDER = dict(names="MUD WOOD_DARK FLOORBOARDS WOOD", dirt=.5, dust=0, damp=0, dens=.35)
SHORT = 2                                                               # the table with one leg too short


def rim(g):
    """Round the edge of a sheet: front, right side, back, left side (its last row lies at the front)."""
    return g[-1] + [r[-1] for r in g[-2::-1]] + g[0][-2::-1] + [r[0] for r in g[1:]]


def slab(S, g, thick, mat, under=True, **o):
    """A bent board: its upper face, its edge and, coarser, its under side."""
    S.grid(g, mat, **o)
    loop = rim(g)
    low = lambda p: A(*p) - A(0, thick, 0)
    S.grid([loop, [low(p) for p in loop]], mat, edge=True, **dict(o, dens=.7))
    if under:
        a, b, c, d = (low(p) for p in (g[0][-1], g[0][0], g[-1][0], g[-1][-1]))
        S.quad(a, b, c, d, mat, hard="", edge=True, **dict(o, dens=.35))


# ================================================================ tables

def tables(S, cfg):
    top, half = cfg["furniture"]["table"][1], cfg["furniture"]["table"][0] / 2
    for i, t in enumerate(cfg["tables"]):
        S.piece("tables")
        x, z = t["at"]
        S.frame((x, 0, z), (0, t["turn"], 0))
        cloth = t["top"] == "oilcloth"
        corners = ((-1, -1), (1, -1), (1, 1), (-1, 1))
        if t["legs"] == "steel":
            for n, (a, b) in enumerate(corners):
                foot, head = A(a * .315, 0, b * .315), A(a * .275, top - .03, b * .275)
                bent = A(.012, 0, -.010) if (i, n) in ((0, 2), (3, 1)) else 0          # somebody fell over it
                S.tube([foot, (foot + head) / 2 + bent, head], .0135, 5, "metal", caps=False, **STEEL)
            for a, b, w, d in ((0, -.27, .54, .018), (0, .27, .54, .018), (-.27, 0, .018, .54), (.27, 0, .018, .54)):
                S.box((a, top - .045, b), (w, .032, d), "metal", skip="+y", dens=.6, **STEEL)
        else:
            w = dict(tone="dark" if i == SHORT else "brown", paint=None if i == SHORT else ("WALLPAPER", "WOOD"), peel=.75, dirt=.6, dust=0, damp=.7, solid=False)
            for n, (a, b) in enumerate(corners):
                S.tube([(a * .29, .012 if i == SHORT and n == 2 else 0, b * .29), (a * .285, top - .03, b * .285)], [.026, .034], 4, "wood", **w)
            for a, b, c, d in ((0, -.285, .54, .022), (0, .285, .54, .022), (-.285, 0, .022, .54), (.285, 0, .022, .54)):
                S.box((a, top - .068, b), (c, .082, d), "wood", skip="+y", dens=.8, **w)
        S.solids.append((A(x, top - .012, z), np.eye(3), A(half - .01, .010, half - .01), S.name))
        e = half - .004 * cloth
        if cloth:                                                      # hangs over all round, in folds at the corners
            q = (-.47, -.415, -.357, -.26, -.17, -.085, 0, .085, .17, .26, .357, .415, .47)
            g = []
            for v in q:
                row = []
                for u in q:
                    a, b = max(abs(u) - .357, 0), max(abs(v) - .357, 0)
                    d = max(a, b) + .35 * min(a, b)
                    wave = .016 * np.sin((u if b > a else v) * 27 + i) * d / .11
                    row.append((np.clip(u, -.357, .357) + np.sign(u) * (a * .16 + wave * (a > 0)), top + .004 - d * .98 + .0012 * np.sin(u * 31 + v * 19), np.clip(v, -.357, .357) + np.sign(v) * (b * .16 + wave * (b > 0))))
                g.append(row)
            S.grid(g, "oilcloth", own=i, dirt=.25, dust=0, damp=0)
        else:
            g = [[(u * e, top - (.004 if abs(u) + abs(v) > 1.9 else 0), v * e) for u in (-1, 0, 1)] for v in (-1, 0, 1)]
            slab(S, g, .024, "tabletop", under=False, kind=t["top"], own=i, dirt=.25, dust=.25, damp=0)
        S.quad((e - .002, top - .024, -e + .002), (-e + .002, top - .024, -e + .002), (-e + .002, top - .024, e - .002), (e - .002, top - .024, e - .002), "stuff", hard="", **UNDER)
        if i == SHORT:                                                  # a newspaper folded under the short leg
            S.box((.292, .006, .290), (.105, .012, .072), "stuff", rot=(0, 24, 0), names="WALLPAPER_DARK WALLPAPER WALLPAPER_LIGHT PAPER", skip="-y", dirt=.4, dust=0, damp=.2, solid=False, dens=1.6, decal=paint.wad)
    S.frame()


# ================================================================ chairs

def back(S, i, y0, y1, zs, half, **o):
    """The curved back rest: hollow towards the sitter. zs = z at its lower and upper edge."""
    us = np.linspace(-1, 1, 6)
    f = lambda u, k: A(u * half * (1 - .06 * k), y0 + (y1 - y0) * k - .012 * u ** 4 * (k > .5), zs[0] + (zs[1] - zs[0]) * k + .016 - .036 * np.cos(u * np.pi / 2))
    a = [[f(u, k) for u in us] for k in (1, 0)]
    off = A(0, 0, -.010)
    b = [[p + off for p in r] for r in a]
    S.grid(a, "plyseat", side="front", own=i, **o)
    S.grid([r[::-1] for r in b], "plyseat", side="behind", own=i, **o)
    o = dict(o, side="edge", own=i)
    S.grid([b[0], a[0]], "plyseat", **o)
    S.grid([a[1], b[1]], "plyseat", **o)
    S.grid([[b[k][0], a[k][0]] for k in (0, 1)], "plyseat", **o)
    S.grid([[a[k][-1], b[k][-1]] for k in (0, 1)], "plyseat", **o)


def steel_chair(S, i, kind, h):
    k = dict(STEEL, caps=False, dens=.8)
    for s in (-1, 1):
        b = S.rng.uniform(-.006, .006)
        S.tube([(s * .196, 0, -.218), (s * .182, h * .5, -.196 + b), (s * .172, h - .012, -.180), (s * .172, .60, -.190), (s * .167, .84, -.232)], .0112, 5, "metal", **dict(k, caps=True))
        S.tube([(s * .196, 0, .190), (s * .182, h - .06, .160), (s * .178, h - .024, .130), (s * .173, h - .020, -.178)], .0112, 5, "metal", **k)
    for z in (.135, -.120):
        S.tube([(-.178, h - .022, z), (.178, h - .022, z)], .009, 4, "metal", **k)
    g = []
    for v in np.linspace(-1, 1, 5):
        row = []
        for u in np.linspace(-1, 1, 5):
            cut = .030 * (abs(u) == 1) * (abs(v) == 1)                      # round corners
            if kind == "ply":
                y = h - .006 * np.cos(u * 1.5) * np.cos(v * 1.5) - .016 * max(v - .4, 0) / .6 + .006 * max(-v - .4, 0)
            else:
                y = h - .020 + .030 * np.cos(u * 1.40) ** .5 * np.cos(v * 1.40) ** .5
            row.append((u * (.210 - .012 * (1 - v) / 2 - cut), y, .008 + v * (.202 - cut)))
        g.append(row)
    slab(S, g, .011 if kind == "ply" else .026, "plyseat" if kind == "ply" else "vinyl", own=i, dirt=.35, dust=.25, damp=0)
    back(S, i, .625, .825, (-.184, -.222), .188, dirt=.35, dust=.2, damp=0)


def wooden_chair(S, i, h):
    w = dict(tone=("varnish", "brown")[i % 2], dirt=.5, dust=.2, damp=.6, solid=False, dens=.9)
    for s in (-1, 1):
        S.tube([(s * .180, 0, .175), (s * .176, h - .02, .170)], [.019, .025], 4, "wood", caps=False, **w)
        S.tube([(s * .180, 0, -.215), (s * .176, h - .02, -.180), (s * .176, .845, -.240)], [.019, .025, .018], 4, "wood", **w)
        S.box((s * .176, h - .050, -.005), (.018, .052, .33), "wood", skip="+y", **w)
        S.tube([(s * .180, .16 + .02 * s, .175), (s * .180, .17 + .015 * s, -.200)], .0105, 4, "wood", caps=False, **w)
    for z in (.172, -.182):
        S.box((0, h - .050, z), (.335, .052, .018), "wood", skip="+y", **w)
    for y, z, t, q in ((.795, -.232, .078, .8), (.655, -.208, .046, -1.6)):         # one slat has worked loose
        S.box((0, y, z), (.345, t, .014), "wood", rot=(9, 0, q), decal=paint.slat, **w)
    S.box((0, h - .012, .004), (.420, .024, .415), "plank", rot=(0, 0, S.rng.normal(0, .3)), own=i, skip="-y", dirt=.35, dust=.25, damp=0)
    if i % 2:                                                          # the leg that broke: a splint of lath and two bindings of wire
        S.box((.180, .215, .203), (.028, .235, .009), "wood", rot=(-1, 0, 3), tone="fresh", solid=False, dirt=.4, damp=.2)
        for y in (.135, .285):
            S.tube([(.180, y - .022, .182), (.180, y + .022, .182)], .036, 6, "stuff", names="COAL SOOT LEAD_GREY ALUMINIUM", caps=False, solid=False, decal=paint.wire, dens=1.6, dirt=.1, dust=0, damp=0)


def chairs(S, cfg):
    f = cfg["furniture"]
    for i, q in enumerate(cfg["chairs"]):
        S.piece("chairs")
        ry = q["ry"] + 180 + q["turn"]
        if "up" in q:                                                   # put up for the night, the back hanging down outside the table
            t = cfg["tables"][q["table"]]["at"]
            S.frame((t[0] + q["up"][0], f["table"][1] + f["seat"] + .007, t[1] + q["up"][1]), (1.2 if i else 0, ry, 180 + (.8 if i else -.6)))
        else:
            S.frame((q["x"], 0, q["z"]), (0, ry, 0))
            S.solids.append((A(q["x"], f["seat"] - .012, q["z"]), np.eye(3), A(.17, .012, .17), S.name))
        if q["kind"] == "wood":
            wooden_chair(S, i, f["seat"])
        else:
            steel_chair(S, i, q["kind"], f["seat"])
    S.frame()


# ================================================================ what the guests left

DOMINO, NEWS = 3, 4                                                    # the tables with the last game and with the newspaper
GLASSES = ((.235, -.115, .026), (-.245, .155, .012))                    # on the domino table: x, z from its middle, how much is left
#        the line of the last game: x, z, along x?, dots
CHAIN = ((-.215, -.060, 1, 6, 4), (-.165, -.060, 1, 4, 4), (-.115, -.060, 1, 4, 1), (-.077, -.049, 0, 1, 3), (-.077, .001, 0, 3, 5), (-.041, .015, 1, 5, 5), (.009, .015, 1, 5, 2), (.059, .013, 1, 2, 6), (.112, .020, 1, 6, 0))
REST = ((.060, .235, 14, None), (.115, .250, -8, None), (.172, .238, 30, (2, 3)), (-.150, -.245, 5, None), (-.098, -.252, -12, None), (-.040, -.243, 3, (1, 1)))


def on_table(S, cfg, i, x=0.0, z=0.0, ry=0.0):
    t = cfg["tables"][i]
    S.frame((t["at"][0], cfg["furniture"]["table"][1] + (.005 if t["top"] == "oilcloth" else .001), t["at"][1]), (0, t["turn"], 0))
    S.frame(S.at + S.B @ A(x, 0, z), (0, t["turn"] + ry, 0))


def litter(S, cfg):
    from bar_shapes import leaf                                        # (bar_shapes lists this file's sets)
    S.piece("litter")
    tile = lambda dots: S.box((0, .004, 0), (.047, .008, .0235), "domino", dots=dots, skip="-y", solid=False, dirt=.1, dust=0, damp=0)
    for x, z, flat, a, b in CHAIN:                                       # the last game of dominoes, never finished
        on_table(S, cfg, DOMINO, x, z, S.rng.normal(0, 2.0) + (0 if flat else -90))
        tile((a, b))
    for x, z, ry, dots in REST:                                          # the hands they held: face down, or thrown down
        on_table(S, cfg, DOMINO, x, z, ry)
        tile(dots)
    for x, z, left in GLASSES:
        on_table(S, cfg, DOMINO, x, z)
        S.lathe((0, .008, 0), [(.0268, 0), (.0300, left)], 10, "stuff", names="RUST VARNISH VARNISH_LIGHT", dirt=0, dust=0, damp=0, solid=False)
    # a pressed-glass ashtray, full
    on_table(S, cfg, DOMINO, .245, .080)
    S.lathe((0, 0, 0), [(.046, 0), (.054, .005), (.059, .027), (.053, .028), (.044, .008)], 9, "stuff", names="MUD RUST VARNISH VARNISH_LIGHT", caps=False, decal=paint.pressed, dirt=.2, dust=.2, damp=0, solid=False)
    S.lathe((0, .008, 0), [(.050, 0), (.030, .008), (.008, .012)], 8, "stuff", decal=paint.bar.ash, damp=0, solid=False)
    r = np.random.default_rng(71)
    for i in range(8):
        t, e = r.uniform(0, 6.28), r.uniform(.004, .040)
        d = A(np.cos(t), r.uniform(.05, .5), np.sin(t))
        p = A(e * np.cos(t), .020, e * np.sin(t))
        S.tube([p, p + d / np.linalg.norm(d) * .034], .0042, 4, "stuff", decal=paint.bar.butt, damp=0, dirt=.2, solid=False)
    # a newspaper, folded to the small ads, somebody's pencil ring round one of them
    on_table(S, cfg, NEWS, -.115, .030, 97)
    S.box((.002, .005, 0), (.202, .009, .284), "stuff", names="WALLPAPER_DARK WALLPAPER WALLPAPER_LIGHT WHITEWASH_LIGHT", skip="-y+y", solid=False, dirt=.2, dust=0, damp=0, decal=paint.pages)
    leaf(S, (0, .012, 0), (1, 0, 0), (0, 0, 1), .206, .288, paint.news, .012, 0, 4, dens=1.5)
    # the cap of a taxi driver who went out for a minute
    on_table(S, cfg, NEWS, .185, -.150, -28)
    tw = dict(names="GUARD_CAP_CROWN BUM_CAP GUARD_FUR_DARK GUARD_FUR", dirt=.25, dust=.4, damp=0, solid=False)
    S.lathe((0, 0, 0), [(.088, .000), (.093, .024), (.112, .034), (.120, .050), (.108, .070), (.060, .084), (.010, .087)], 12, "stuff", axis=(.05, 1, -.07), bump=.006, decal=paint.tweed, **tw)
    S.lathe((-.006, .088, .006), [(.010, 0), (.007, .006)], 6, "stuff", **tw)
    q = np.radians(np.linspace(-62, 62, 7))
    g = [[A(e * np.sin(a) * (1.0 if e < .1 else .92), y + (.012 - .020 * np.cos(a) ** 2) * (e > .1), e * np.cos(a)) for a in q] for e, y in ((.086, .016), (.178, .012))]
    tw["names"] = "NEAR_BLACK GUARD_PATCH COAL SOOT"
    S.grid(g, "stuff", decal=paint.peak, **tw)
    S.grid([[p - A(0, .003, 0) for p in row[::-1]] for row in g], "stuff", decal=paint.peak, dens=.6, **tw)
    S.frame()


# ================================================================ by the walls

def fridge(S, cfg):
    q = cfg["fridge"]
    (x0, x1), (z0, z1), h = q["x"], q["z"], q["h"]
    S.piece("fridge")
    en = dict(dirt=.45, dust=.5, damp=.6)
    f, w, r = z1 - .036, (x1 - x0) / 2, .062                              # the body; its door stands before it
    m = (x0 + x1) / 2
    plan = [(-w, z0)] + [(-w + r - r * np.cos(a), f - r + r * np.sin(a)) for a in np.linspace(0, np.pi / 2, 4)] + [(w - r + r * np.sin(a), f - r + r * np.cos(a)) for a in np.linspace(0, np.pi / 2, 4)] + [(w, z0)]
    rows = []
    for y, e in ((h, .30), (h - .001, .13), (h - .012, .060), (h - .038, .022), (h - .082, .003), (h - .13, 0), (.75, 0), (.10, 0)):
        rows.append([(m + x * (w - e) / w, y, z - e * (z - z0) / (f - z0)) for x, z in plan])
    S.grid(rows, "enamel", part="body", box=(x0, x1, h), dens=.8, **en)
    S.box((m, .05, (z0 + f) / 2 - .02), (2 * w - .07, .10, f - z0 - .05), "stuff", names="COAL SOOT CINDER", skip="+y-y-z", dens=.5, dirt=.7, damp=.5)
    a, b, lo, hi = x0 + .016, x1 - .016, .135, h - .105
    us = np.linspace(-1, 1, 7)
    d = lambda u, y: ((a + b) / 2 + u * (b - a) / 2 * (1 - .05 * (y > hi - .02)) + .004 * (y - lo), y - .016 * u ** 4 * (y > hi - .02), z1 - .003 - .014 * u ** 4 - .006 * (y > hi - .02))
    g = [[d(u, y) for u in us] for y in (hi, hi - .07, (lo + hi) / 2, lo)]
    S.grid(g, "enamel", part="door", box=(a, b, h), **en)
    loop = rim(g)[::-1]
    S.grid([loop, [(p[0], p[1], f - .004) for p in loop]], "stuff", names="MUD SOOT WALLPAPER_DARK SILICATE_LIGHT", dens=.5, dirt=.5, damp=.3)
    # the pull: a fat chromed lever, like a tram's
    S.box((b - .062, .985, z1 + .004), (.034, .060, .026), "metal", paint=("ALUMINIUM", "LEAD_GREY"), amount=.3, damp=0, skip="-z", solid=False)
    S.tube([(b - .062, 1.005, z1 + .018), (b - .064, .93, z1 + .036), (b - .060, .84, z1 + .030)], [.013, .014, .009], 6, "metal", paint=("ALUMINIUM_LIGHT", "ALUMINIUM"), amount=.22, damp=0, solid=False)
    p = cfg["partition"]
    (x0, x1), (z0, z1), h = p["x"], p["z"], p["h"]
    S.piece("partition")
    fo = dict(tones=("brown", "dark", "varnish"), width=.12, rails=(.24, .86), paint=("VARNISH", "BRICK_SOOT"), peel=.62, dirt=.75, damp=.6)
    y = h - .022
    S.quad((x0, y, z0), (x0, y, z1), (x0, 0, z1), (x0, 0, z0), "boards", hard="", dens=.8, **fo)
    S.quad((x0, y, z1), (x1, y, z1), (x1, 0, z1), (x0, 0, z1), "boards", hard="", dens=.8, **fo)
    S.quad((x1, y, z1), (x1, y, z0), (x1, 0, z0), (x1, 0, z1), "boards", hard="", dens=.4, **fo)
    S.box(((x0 + x1) / 2 - .003, h - .012, (z0 + z1) / 2), (x1 - x0 + .018, .024, z1 - z0 + .01), "wood", rot=(.5, 0, 0), tone="varnish", skip="-y", dirt=.5, damp=0)
    S.solids.append((A((x0 + x1) / 2, h / 2, (z0 + z1) / 2), np.eye(3), A((x1 - x0) / 2 - .01, h / 2 - .03, (z1 - z0) / 2 - .01), S.name))


def coats(S, cfg):
    """The rack on the west wall and the one jacket nobody came back for. Built facing you, then turned onto the wall."""
    q = cfg["coats"]
    S.piece("coats")
    at, L = A(cfg["room"]["x"][0], q["y"], q["z"]), q["long"]
    S.frame(at, (0, 90, 0))
    S.box((0, 0, .012), (L, .110, .022), "wood", rot=(0, 0, -1.3), tone="varnish", skip="-z", dirt=.5, dust=.6, damp=0, decal=paint.rack)
    iron = dict(paint=("LEAD_GREY", "SOOT"), amount=.4, damp=0, solid=False)
    xs = [u - L / 2 for u in q["hooks"]]
    for i, x in enumerate(xs):
        y = -.0225 * x
        S.tube([(x, y + .030, .022), (x, y + .045, .060), (x + .002, y + .062, .078)], .0052, 5, "metal", **iron)
        S.tube([(x, y + .012, .022), (x, y - .030, .040), (x, y - .030, .064), (x + (.010 if i == 3 else 0), y - .006, .074)], .0050, 5, "metal", **iron)
        S.box((x, y + .008, .024), (.024, .060, .004), "metal", skip="-z", **iron)
    # the jacket hangs by its loop, one shoulder lower, all its weight in the folds
    S.frame(at + A(0, .045, -xs[q["jacket"]]), (0, 90, 0))
    cl = dict(dirt=.35, dust=.3, damp=0)
    prof = ((-.02, .055, .060), (-.055, .100, .072), (-.105, .165, .080), (-.17, .198, .088), (-.28, .195, .100), (-.40, .190, .096), (-.52, .200, .086), (-.63, .212, .078), (-.70, .218, .070))
    us = np.linspace(-1, 1, 13)
    g = []
    for k, (y, w, d) in enumerate(prof):
        dn = min(k / 4, 1)
        g.append([(u * w + .012 * dn * np.sin(k * .9), y - .030 * abs(u) ** 1.5 * (k < 4) - .016 * u * (k > 1), .010 + d * np.cos(u * np.pi / 2 * .97) ** .55 + dn * .013 * np.sin(u * 8.5 + k * .35) * (1 - u * u)) for u in us])
    S.grid(g, "jacket", **cl)
    for s, sw in ((-1, .02), (1, -.015)):
        S.tube([(s * .135, -.135, .060), (s * .205, -.23, .074), (s * .232, -.42, .070), (s * (.226 + sw), -.60, .082), (s * (.222 + sw), -.665, .080)], [.050, .060, .054, .048, .040], 7, "jacket", sleeve=True, caps=False, bump=.006, solid=False, **cl)
        S.tube([(s * (.222 + sw), -.655, .080), (s * (.222 + sw), -.700, .078)], .038, 7, "stuff", names="COAL SOOT CINDER", dirt=.2, damp=0, solid=False)
    S.tube([(-.085, -.075, .058), (-.060, -.020, .085), (0, -.045, .110), (.060, -.022, .085), (.085, -.078, .058)], [.012, .024, .020, .024, .012], 6, "stuff", names="COAL SOOT CINDER MORTAR_DARK", dirt=.3, dust=.5, damp=0, solid=False)
    S.frame()


def shade(S, cfg):
    """An enamel shade from some workshop, hung over the tables. Its inside glows by itself: the light starts below it."""
    x, y, z = cfg["lamp"]["at"]
    H, b = lambda q: cfg["room"]["h"] + cfg["room"]["rise"] * q, cfg["bulb"]["at"]
    S.piece("shade")
    S.frame((x, y, z), (3.0, 0, -2.0))
    S.lathe((0, 0, 0), [(.192, -.034), (.194, -.028), (.180, -.010), (.104, .078), (.050, .110), (.044, .150), (.020, .168)], 14, "enamel", part="shade", caps=False, dirt=.5, dust=.9, damp=0, solid=False)
    ring = lambda q, v: [(q * np.cos(a), v, -q * np.sin(a)) for a in np.linspace(0, 2 * np.pi, 15)]
    S.grid([[p for p in ring(q, v)] for q, v in ((.030, .100), (.100, .072), (.186, -.030))], "enamel", part="inside", layer="lit", dirt=0, dust=0, damp=0)
    S.frame()
    cord = dict(names="COAL SOOT WOOD_DARK", caps=False, dirt=.2, damp=0, solid=False, dens=.35)
    S.tube([(x, y + .16, z), (x + .005, H(z) - .10, z + .004), (x + .02, H(z) - .004, z)], .0048, 4, "stuff", **cord)
    way = [(x + .02 + (b[0] - .02 - x) * k, H(z + (b[2] - z) * k) - .014 - .034 * abs(np.sin(k * np.pi * 4)), z + (b[2] - z) * k + .02 * np.sin(k * 11)) for k in np.linspace(0, 1, 17)]
    S.tube(way, .0048, 3, "stuff", **cord)


def hall(S, cfg):
    fridge(S, cfg)
    coats(S, cfg)
    shade(S, cfg)


SETS = dict(tables=tables, chairs=chairs, litter=litter, hall=hall)
