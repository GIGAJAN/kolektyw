"""The shapes of the station bar sample (#1123), in world metres: x to the right as you look at the back wall, y up, z towards you.
Numbers: data/bar/sample.json. Triangles go to the outline (sagging shelf, dents, bottles); boards, nails, rings and words are painted (bar_paint.py).
"""
import numpy as np
import bar_paint as paint
import bar_panelling
import bar_window_shapes as front
import bar_door
import bar_furniture_shapes as furniture
import bar_neon
from cellar_props_kit import A, turn

DARK = dict(tone="dark", dirt=0.6, damp=0.4)


def ceiling_at(cfg, z):
    """The ceiling rises with the roof, from the back wall (z 0) to the street."""
    return cfg["room"]["h"] + cfg["room"]["rise"] * z


def solids(cfg):
    """Everything big, as boxes: it darkens the corners of whatever stands or hangs beside it."""
    (V, W), (_, D) = cfg["room"]["x"], cfg["room"]["z"]
    H, tilt = ceiling_at(cfg, D), np.degrees(np.arctan(cfg["room"]["rise"]))
    lid = (A((V + W) / 2, ceiling_at(cfg, D / 2) + .15 / np.cos(np.radians(tilt)), D / 2), turn(-tilt, 0, 0), A(W - V, .3, D * 1.06) / 2)
    c, s, q, w, d = cfg["counter"], cfg["shelf"], cfg["stool"], cfg["window"], cfg["door"]
    I = np.eye(3)
    box = lambda x0, x1, y0, y1, z0, z1: (A((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), I, A(x1 - x0, y1 - y0, z1 - z0) / 2)
    return [box(V - .3, V, 0, H, 0, D), box(W, W + .3, 0, H, 0, D), box(V, W, 0, H, -.3, 0), lid,
            box(V, d["x"][0], 0, H, D, D + .2), box(*d["x"], d["h"], H, D, D + .2), box(d["x"][1], w["x"][0], 0, H, D, D + .2), box(w["x"][1], W, 0, H, D, D + .2), box(*w["x"], 0, w["y"][0], D, D + .2), box(*w["x"], w["y"][1], H, D, D + .2),
            box(*cfg["fridge"]["x"], 0, cfg["fridge"]["h"] - .04, *cfg["fridge"]["z"]), box(*cfg["partition"]["x"], 0, cfg["partition"]["h"], *cfg["partition"]["z"]),
            box(*cfg["radiator"]["x"], *cfg["radiator"]["y"], cfg["radiator"]["z"][0] + .02, cfg["radiator"]["z"][1]),
            box(c["x"][0], c["x"][1], 0, 1.0, c["z"][0] + .03, c["z"][1] - .04), box(s["x"][0], s["x"][1], s["y"] - .03, s["y"] - .005, 0, s["depth"]),
            box(W - .08, W, cfg["phone"]["y"] - .13, cfg["phone"]["y"] + .13, cfg["phone"]["z"] - .10, cfg["phone"]["z"] + .10),
            box(q["at"][0] - .15, q["at"][0] + .15, q["h"] - .06, q["h"] - .04, q["at"][1] - .15, q["at"][1] + .15)]


# ================================================================ the room

ROOM = dict(dirt=0.25, dust=0.0, damp=0.0)


def sheets(S, strips, rows, put, mat, layers=None, **o):
    """One big face in several strips, so the picture can be filled; the paint goes by the place in the room and runs on over the joints.
    strips = the places along the face, left to right as you look at it, per strip; rows = the places down it."""
    seed = None
    for i, cols in enumerate(strips):
        p = S.grid([[put(a, v) for a in cols] for v in rows], mat, layer=layers[i] if layers else "solid", **ROOM, **o)
        seed = p["seed"] = seed or p["seed"]
        S.charts[-1].face = "strip%d" % i                                # its own fine grain


def north(S, cfg):                                                   # the whitewash goes down to just behind the rail
    S.piece("north")
    y, H, (V, W) = cfg["panelling"]["h"], cfg["room"]["h"], cfg["room"]["x"]
    sheets(S, ((V, -2), (-2, 1), (1, W)), (H, y), lambda a, v: (a, v, 0), "wall", side="north", line=y, span=cfg["room"]["x"])


def east(S, cfg):
    S.piece("east")
    y, W, D = cfg["panelling"]["h"], cfg["room"]["x"][1], cfg["room"]["z"][1]
    sheets(S, ((0, 3.25), (3.25, D)), (None, y), lambda a, v: (W, v or ceiling_at(cfg, a), a), "wall", side="east", line=y, span=cfg["room"]["z"], rise=cfg["room"]["rise"])


def south(S, cfg):                                                   # front.opening() takes the window and the door out
    S.piece("south")
    y, H, D, (V, W), w, d = cfg["panelling"]["h"], ceiling_at(cfg, cfg["room"]["z"][1]), cfg["room"]["z"][1], cfg["room"]["x"], cfg["window"], cfg["door"]
    sheets(S, ((W, w["x"][1], 1), (1, w["x"][0], -2), (-2, d["x"][1], d["x"][0], V)), (H, w["y"][1], d["h"], y), lambda a, v: (a, v, D), "wall", side="south", line=y, span=cfg["room"]["x"], top=H)


def west(S, cfg):
    S.piece("west")
    y, V, D = cfg["panelling"]["h"], cfg["room"]["x"][0], cfg["room"]["z"][1]
    sheets(S, ((D, 3.25), (3.25, 0)), (None, y), lambda a, v: (V, v or ceiling_at(cfg, a), a), "wall", side="west", line=y, span=cfg["room"]["z"], rise=cfg["room"]["rise"])


HALVES = dict(strips=((-5, -.5), (-.5, 4)), layers=("west", "east"))        # two pictures of one surface, painted together


def floor(S, cfg):
    S.piece("floor")
    sheets(S, rows=cfg["room"]["z"], put=lambda a, v: (a, 0, v), mat="lino", cfg=cfg, **HALVES)


def ceiling(S, cfg):
    S.piece("ceiling")
    z = cfg["room"]["z"]
    sheets(S, rows=z[::-1], put=lambda a, v: (a, ceiling_at(cfg, v), v), mat="ceiling", lamps=[cfg[k]["at"][::2] for k in ("bulb", "lamp")], **HALVES)


# ================================================================ the counter

def dents(x, z):
    """How far the tin is knocked in at x, z (metres, 0 or less)."""
    d = 0.0
    for a, b, q, k in ((0.86, 1.36, .09, .007), (1.30, 1.08, .13, .005), (2.05, 1.32, .10, .009), (2.60, 1.10, .15, .006), (0.45, 1.05, .12, .005), (2.93, 1.38, .08, .010)):
        d -= k * np.exp(-(((x - a) ** 2 + (z - b) ** 2) / q ** 2))
    return d


def top(S, cfg):
    """Two sheets of tin, bent down over the edges; the right one lies over the left."""
    c = cfg["counter"]
    (x0, x1), (z0, z1), h = c["x"], c["z"], c["h"]
    S.piece("top")
    prof = [(z0 + .004, h - .045), (z0, h - .006), (z0 + .010, h), *[(z, h) for z in np.linspace(z0 + .09, z1 - .06, 6)], (z1 - .018, h - .001), (z1 - .005, h - .007), (z1, h - .020), (z1 - .003, h - .045), (z1 - .008, h - .072)]
    for a, b, up in ((x0, 1.72, -.0015), (1.70, x1, .0015)):
        xs = list(np.linspace(a, b, 15))
        g = []
        for i, (z, y) in enumerate(prof):
            row = []
            for x in xs:
                flat = 1.0 if 2 <= i <= 9 else 0.4 if i == 10 else 0.0
                dz = 0.004 * np.sin(x * 9.0) + 0.006 * np.sin(x * 23) if i > 11 else 0.0       # the hammered edge waves
                row.append((x, y + up + flat * dents(x, z), z + dz * (i - 11) / 2))
            for e, k in ((0, a == x0), (-1, b == x1)):                                       # folded down at the ends too
                if k:
                    p = row[e]
                    q = (p[0], min(p[1], h - .05), p[2])
                    row = [q] + row if e == 0 else row + [q]
            g.append(row)
        S.grid(g, "tin", dirt=0.25, dust=0.25, damp=0.0)


def counter(S, cfg):
    c = cfg["counter"]
    (x0, x1), (z0, z1), h = c["x"], c["z"], c["h"]
    S.piece("counter")
    a, b, f, r = x0 + .03, x1 - .03, z1 - .04, z0 + .03
    lid = h - .012
    S.box(((x0 + x1) / 2, lid - .024, (z0 + z1) / 2), (x1 - x0 - .024, .046, z1 - z0 - .026), "wood", skip="+y", tone="dark", dens=.8, backs="-y-z", back=.5)
    fo = dict(tones=("brown", "dark", "varnish"), width=.135, rails=(.24, .86), paint=("VARNISH", "BRICK_SOOT"), peel=.62, dirt=.75, damp=.6)
    S.quad((a, lid, f), (b, lid, f), (b, 0, f), (a, 0, f), "boards", hard="", decal=paint.front, **fo)
    S.quad((b, lid, f), (b, lid, r), (b, 0, r), (b, 0, f), "boards", hard="", **fo)
    S.quad((a, lid, r), (a, lid, f), (a, 0, f), (a, 0, r), "boards", hard="", dens=.4, **fo)
    # one board has come loose and stands off, one is a newer plank nailed over a hole
    S.box((2.02, .565, f + .010), (.118, .72, .016), "wood", rot=(1.0, 0, .9), tone="grey", skip="-z", nails=((1.99, .87, f + .019), (2.05, .86, f + .019), (2.01, .26, f + .019)), dirt=.7, damp=.4)
    S.box((.61, .60, f + .012), (.128, .66, .014), "wood", rot=(-1.1, 0, -.6), tone="brown", skip="-z", nails=((.60, .88, f + .020),), dirt=.7, damp=.4)
    # kick board: chipped along the top, a piece broken out
    r2 = S.rng
    for p, q, top_h in ((a, 1.47, .150), (1.515, b, .142)):
        n = int((q - p) / .075)
        xs = np.linspace(p, q, n)
        hs = [top_h - max(0.0, r2.normal(-.004, .016)) - (.055 if p > 1 and 1 <= i <= 2 else 0) - (.045 if p < 1 and i > n - 3 else 0) for i in range(n)]
        t = f + .022
        S.grid([[(x, y, t) for x, y in zip(xs, hs)], [(x, .004, t + .003) for x in xs]], "wood", tone="dark", decal=paint.kick, dirt=.7, damp=.5)
        S.grid([[(x, y, f) for x, y in zip(xs, hs)], [(x, y, t) for x, y in zip(xs, hs)]], "wood", tone="brown", dirt=.5, damp=.4)
    # the barman's side: open, with a shelf
    k = dict(DARK, dens=.42)
    S.quad((b, lid - .045, f - .02), (a, lid - .045, f - .02), (a, 0, f - .02), (b, 0, f - .02), "boards", hard="", tones=("dark",), rails=(.5,), dirt=.6, damp=.4, dens=.42)
    S.box(((a + b) / 2, .055, (f + r) / 2 - .01), (b - a, .02, f - r - .03), "wood", skip="-y+z-x+x", **k)
    S.box(((a + b) / 2 + .01, .50, (f + r) / 2 + .02), (b - a - .02, .022, f - r - .08), "wood", rot=(0, 0, -.5), skip="+z-x+x", **k)
    for x in (a + .012, 1.13, 2.12, b - .012):
        S.box((x, lid / 2 - .02, (f + r) / 2 - .01), (.024, lid - .05, f - r - .025), "wood", skip="-y+y+z", **k)


# ================================================================ glass

BEER = ((.030, 0), (.0325, .008), (.0325, .130), (.027, .160), (.0150, .192), (.0130, .226), (.0155, .228), (.0150, .240))
VODKA = ((.034, 0), (.0365, .010), (.0365, .165), (.030, .195), (.0140, .218), (.0135, .258), (.0160, .260), (.0155, .275))
WINE = ((.034, 0), (.0370, .010), (.0370, .180), (.030, .208), (.0160, .235), (.0145, .285), (.0170, .287), (.0165, .305))
FLAT = ((.040, 0), (.0430, .010), (.0430, .100), (.036, .125), (.0150, .145), (.0140, .185), (.0170, .187), (.0160, .200))
KINDS = {"beer": (BEER, "brown", (.045, .108, "WALLPAPER_LIGHT", "GUARD_RIBBON"), "ПРИВАЛ"), "beer2": (BEER, "green", (.040, .105, "PAPER", "OIL_GREEN_DARK"), "СТЕПЬ"),
         "vodka": (VODKA, "clear", (.040, .120, "WHITEWASH_LIGHT", "GUARD_ARMBAND"), "ТИХАЯ"), "vodka2": (VODKA, "clear", None, ""), "wine": (WINE, "green", (.050, .130, "WALLPAPER_LIGHT", "BRICK_SOOT"), "ПОРТ"),
         "cognac": (FLAT, "brown", (.030, .085, "PAPER", "BRICK_SOOT"), "ВЕЧЕР"), "bare": (BEER, "brown", None, "")}
#        x, kind, z, turned, lean
SHELF = ((.47, "beer", .12, 20, 0), (.545, "beer", .15, -30, 1), (.63, "vodka", .11, 8, 0), (.735, "beer2", .14, 0, -1.5), (.80, "bare", .09, 0, 0), (.99, "wine", .13, -14, 1), (1.09, "wine", .11, 25, 0),
         (1.20, "vodka2", .14, 0, 0), (1.46, "cognac", .12, 5, 0), (1.58, "vodka", .13, -22, 2), (1.665, "beer", .10, 35, 0), (1.95, "beer2", .15, 12, 0), (2.03, "beer", .11, -5, -1),
         (2.36, "vodka", .12, 14, 0), (2.45, "bare", .15, 0, 0), (2.535, "wine", .11, 0, 3), (2.68, "beer", .13, -40, 0))
UNDER = ((.45, "bare", .515, 1.14), (.53, "beer", .515, 1.20), (.60, "beer2", .515, 1.12), (1.45, "vodka", .505, 1.18), (2.45, "bare", .072, 1.15), (2.54, "beer", .072, 1.22), (2.50, "beer2", .072, 1.08))
#        x, z, upside down, something left in it
GLASSES = ((.70, 1.20, 0, 1), (1.243, 1.281, 0, 1), (1.96, 1.12, 0, 0), (2.84, 1.01, 1, 0), (2.925, 1.04, 1, 0), (2.88, .955, 1, 0))


def shelf_y(cfg, x):
    q = cfg["shelf"]
    k = (x - q["x"][0]) / (q["x"][1] - q["x"][0])
    return q["y"] - q["sag"] * np.sin(np.pi * np.clip(k, 0, 1)) ** 0.8


def bottle(S, kind, at, ry=0.0, lean=0.0, lying=False):
    prof, colour, label, words = KINDS[kind]
    S.frame(at, (0, ry, 90 if lying else lean))
    S.lathe((0, 0, 0), prof, 8, "glass", kind=colour, label=label, words=words, dusty=.8, solid=False, dirt=0.15, damp=0)
    S.frame()


def bottles(S, cfg, clear=False):
    S.piece("glass" if clear else "bottles")
    pick = lambda k: (KINDS[k][1] == "clear") == clear
    for x, kind, z, ry, lean in SHELF:
        if pick(kind):
            bottle(S, kind, (x, shelf_y(cfg, x) + .001, z), ry, lean)
    for x, kind, y, z in UNDER:
        if pick(kind):
            bottle(S, kind, (x, y, z), S.rng.uniform(150, 210), S.rng.normal(0, 1))
    if not clear:                                                  # one has rolled over
        bottle(S, "bare", (1.42, shelf_y(cfg, 1.3) + .034, .20), 7, 0, True)


def glass(S, cfg):
    bottles(S, cfg, True)
    for i, (x, z, over, _) in enumerate(GLASSES):                  # the faceted glass every canteen had
        prof = [(.0265, 0), (.0275, .006), (.0345, .078), (.0355, .082), (.0365, .102), (.0345, .102)]
        if over:
            prof = [(q, .102 - h) for q, h in prof[::-1]]
        y = cfg["counter"]["h"] + dents(x, z) + (.006 if i == 1 else .001)
        S.frame((x, y, z), (S.rng.normal(0, .5), S.rng.uniform(0, 40), 0))
        S.lathe((0, 0, 0), prof, 10, "glass", kind="clear", facets=10, dusty=.25, caps=False, solid=False, dirt=.1, damp=0)
        S.frame()
    for x, z, _ in furniture.GLASSES:                               # two more, left on the domino table
        furniture.on_table(S, cfg, furniture.DOMINO, x, z, x * 90)
        S.lathe((0, 0, 0), [(.0265, 0), (.0275, .006), (.0345, .078), (.0355, .082), (.0365, .102), (.0345, .102)], 10, "glass", kind="clear", facets=10, dusty=.35, caps=False, solid=False, dirt=.1, damp=0)
        S.frame()


# ================================================================ small things

def things(S, cfg):
    q, h = cfg["shelf"], cfg["counter"]["h"]
    (a, b), d = q["x"], q["depth"]
    S.piece("things")
    xs = np.linspace(a, b, 13)
    y = [shelf_y(cfg, x) for x in xs]
    w = dict(tone="brown", dirt=.6, damp=0, dens=.42)
    S.grid([[(x, v, .002) for x, v in zip(xs, y)], [(x, v, d) for x, v in zip(xs, y)]], "wood", **w)
    S.grid([[(x, v, d) for x, v in zip(xs, y)], [(x, v - .026, d) for x, v in zip(xs, y)]], "wood", **w)
    S.grid([[(x, v - .026, d) for x, v in zip(xs, y)], [(x, v - .026, .002) for x, v in zip(xs, y)]], "wood", dens=.3, tone="dark", dirt=.6, damp=0)
    for x, s in ((a, -1), (b, 1)):
        p = [(x, q["y"], d * (s < 0)), (x, q["y"], d * (s > 0)), (x, q["y"] - .026, d * (s > 0)), (x, q["y"] - .026, d * (s < 0))]
        S.quad(*([p[1], p[0], p[3], p[2]]), "wood", **w)
    for x, dy in ((a + .17, 0), (1.52, .002), (b - .22, -.004)):    # angle irons; the middle one gave way
        v = shelf_y(cfg, x) - .027
        S.box((x, v - .004, .115), (.026, .006, .21), "metal", rot=(1.5, 0, 0), amount=.7, damp=0)
        S.box((x, v - .10, .005), (.026, .19, .007), "metal", rot=(0, 0, 2), amount=.7, damp=0, skip="-z")
        S.tube([(x, v - .012, .17), (x, v - .14, .008)], .005, 4, "metal", caps=False, amount=.8, damp=0, dens=.6)
    # the ashtray: a tin can, full
    ax, az = 1.60, 1.20
    y0 = h + dents(ax, az)
    S.lathe((ax, y0, az), [(.043, 0), (.045, .003), (.045, .043), (.047, .046), (.0445, .047)], 11, "metal", caps=False, decal=paint.can, paint=("ALUMINIUM", "LEAD_GREY"), amount=.35, damp=0, bump=.0015, solid=False)
    S.lathe((ax, y0 + .034, az), [(.0445, 0), (.030, .006), (.010, .011)], 9, "stuff", decal=paint.ash, damp=0, solid=False)
    r = np.random.default_rng(31)

    def butt(p, d, L=.034, **o):
        d = d / np.linalg.norm(d)
        S.tube([p, p + d * L], .0042, 5, "stuff", decal=paint.butt, damp=0, dirt=.2, solid=False, **o)
    for i in range(13):
        t, e = r.uniform(0, 6.28), r.uniform(.006, .034)
        butt(A(ax + e * np.cos(t), y0 + .036 + r.uniform(0, .010), az + e * np.sin(t)), A(np.cos(t + r.normal(0, .8)), r.uniform(.1, 1.1), np.sin(t + r.normal(0, .8))))
    for x, z in ((1.505, 1.245), (1.69, 1.27), (.83, 1.385), (2.10, 1.24)):
        t = r.uniform(0, 6.28)
        butt(A(x, h + .006 + dents(x, z), z), A(np.cos(t), 0, np.sin(t)))
    for _ in range(17):                                            # swept against the kick board, never away
        x, z, t = r.uniform(.35, 3.0), 1.445 + abs(r.normal(0, .07)), r.uniform(0, 6.28)
        butt(A(x, .006, z), A(np.cos(t), 0, np.sin(t) * .5), dens=.6)
    # what is left in two of the glasses
    for x, z, _, left in GLASSES:
        if left:
            S.lathe((x, h + dents(x, z) + .008, z), [(.0268, 0), (.0285, .014)], 10, "stuff", names="RUST VARNISH VARNISH_LIGHT", dirt=0, dust=0, damp=0, solid=False)
    # pencil stub on a string, the string on a nail
    S.tube([(2.500, h + .019, 1.235), (2.560, h + .016, 1.170)], .0042, 6, "stuff", names="GUARD_RIBBON BRICK_SOOT BRICK_RED", dirt=.2, damp=0, solid=False)
    S.tube([(2.560, h + .016, 1.170), (2.572, h + .0155, 1.157)], [.0040, .0008], 6, "stuff", names="PAPER STRAW WALLPAPER_LIGHT", caps=False, dirt=0, damp=0, solid=False)
    S.tube([(2.503, h + .019, 1.232), (2.53, h + .005, 1.262), (2.61, h + .004, 1.24), (2.66, h + .004, 1.30), (2.62, h + .004, 1.36), (2.67, h + .005, 1.42), (2.675, h - .012, 1.4525), (2.676, h - .04, 1.449)],
           .0018, 3, "stuff", names="WOOD_DARK STRAW WALLPAPER_LIGHT", caps=False, dirt=.2, damp=0, solid=False)
    # bulb holder on its cloth-covered wire; the wire goes along the ceiling to the wall
    x, by, z = cfg["bulb"]["at"]
    H = ceiling_at(cfg, z)
    S.piece("lamp")
    S.tube([(x + .012, H, z - .01), (x + .004, H - .2, z), (x, by + .10, z)], .0045, 4, "stuff", names="COAL SOOT WOOD_DARK", caps=False, dirt=.2, damp=0, solid=False)
    S.lathe((x, by + .035, z), [(.019, 0), (.021, .012), (.021, .045), (.013, .062), (.006, .07)], 8, "stuff", names="COAL SOOT CINDER", dirt=.2, damp=0, solid=False)
    S.lathe((x + .012, H - .022, z - .01), [(.045, .022), (.043, .010), (.02, 0)][::-1], 8, "stuff", names="WOOD WALLPAPER_DARK WALLPAPER", dirt=.4, damp=0, solid=False)
    way = [(x + .03, H - .012, z - .03)] + [(x + (3.985 - x) * k, H - .012 - .030 * abs(np.sin(k * np.pi * 3)), z - .03 - .02 * k + .012 * np.sin(k * 14)) for k in np.linspace(.12, 1, 9)]
    S.tube(way, .005, 4, "stuff", names="COAL SOOT WOOD_DARK", caps=False, dirt=.2, damp=0, solid=False, dens=.35)
    # the stool
    S.piece("stool")
    (sx, sz), sh, sr = cfg["stool"]["at"], cfg["stool"]["h"], cfg["stool"]["r"]
    S.lathe((sx, sh, sz), [(.150, -.058), (sr - .004, -.050), (sr, -.030), (sr - .008, -.010), (sr - .045, -.003), (.05, -.001), (.004, .000)], 14, "stuff", names="SOOT BRICK_SOOT OXIDE_RED", decal=paint.seat, damp=0, dirt=.6, gain=.85, solid=False, dens=1.15)
    legs = []
    for i in range(4):
        t = np.radians(45 + 90 * i)
        foot, head = A(sx + .185 * np.cos(t), 0, sz + .185 * np.sin(t)), A(sx + .115 * np.cos(t), sh - .055, sz + .115 * np.sin(t))
        if i == 1:
            foot = foot + A(-.018, 0, .022)                          # one leg was bent and bent back
        S.tube([foot, (foot + head) / 2 + (A(-.008, 0, .010) if i == 1 else 0), head], .0115, 6, "metal", paint=("LEAD_GREY", "SOOT"), amount=.55, dirt=.6, damp=.6, solid=False, dens=.75)
        legs.append((foot, head))
    ring = [f + (e - f) * (.26 / (sh - .055)) for f, e in legs]
    for i in range(4):
        S.tube([ring[i], ring[(i + 1) % 4] + A(0, .004 * (i - 1), 0)], .008, 5, "metal", caps=False, paint=("ALUMINIUM", "LEAD_GREY"), amount=.4, dirt=.4, damp=.3, solid=False, dens=.75)


def phone(S, cfg):
    """A wall telephone of black bakelite. Built facing you (its own x to the right, z out of the wall), then turned onto the east wall."""
    q = cfg["phone"]
    S.piece("phone")
    F = lambda *rot: S.frame((cfg["room"]["x"][1], q["y"], q["z"]), (0, -90, 0))
    F()
    bk = dict(names="COAL CABLE_BLACK SOOT CINDER", dirt=.35, dust=.6, damp=0, big=.4, bias=.50, gain=1.35)
    S.box((0, 0, .010), (.225, .30, .020), "wood", rot=(0, 0, -1.2), tone="brown", gain=.7, skip="-z", dirt=.5, damp=0)
    lo, hi, w, up, dn = .034, .072, .096, .128, -.128
    a, b, c2, d = (-w, up, lo + .012), (w, up, lo + .012), (w, dn, hi), (-w, dn, hi)          # the front slopes out towards the bottom
    S.quad(a, b, c2, d, "stuff", decal=paint.phone_front, **bk)
    S.quad((-w, up, .02), (w, up, .02), b, a, "stuff", decal=paint.bakelite, **bk)
    S.quad((w, up, lo + .012), (w, up, .02), (w, dn, .02), (w, dn, hi), "stuff", decal=paint.bakelite, **bk)
    S.quad((-w, up, .02), (-w, up, lo + .012), (-w, dn, hi), (-w, dn, .02), "stuff", decal=paint.bakelite, **bk)
    S.quad(d, c2, (w, dn, .02), (-w, dn, .02), "stuff", **bk)
    n = A(0, .102, .995)
    m = A(.006, .022, .0565)
    S.lathe(m, [(.056, 0), (.056, .008), (.052, .012)], 14, "stuff", axis=n, decal=paint.dial, solid=False, **bk)
    # handset, hung a little askew on its hook on the left
    S.box((-.128, .055, .030), (.05, .016, .045), "metal", paint=("ALUMINIUM", "LEAD_GREY"), amount=.3, damp=0, skip="-x")
    S.frame(A(4, q["y"], q["z"]) + turn(0, -90, 0) @ A(-.135, .0, .052), (0, -90, 3.5))
    S.tube([(0, -.10, .004), (0, -.06, .016), (0, 0, .022), (0, .06, .016), (0, .10, .004)], [.014, .012, .0125, .012, .014], 7, "stuff", decal=paint.bakelite, solid=False, **bk)
    for y in (-.108, .108):
        S.tube([(0, y, -.024), (0, y, -.012), (0, y, .010), (0, y, .018)], [.027, .030, .024, .012], 9, "stuff", decal=paint.bakelite, solid=False, **bk)
    F()
    path = [(-.133 + .15 * k - .02 * np.sin(k * 3.1), -.125 - .26 * np.sin(np.pi * k ** .8) + .012 * k, .045 + .012 * np.sin(k * 9)) for k in np.linspace(0, 1, 13)]
    S.tube(path, .0062, 5, "stuff", caps=False, decal=paint.coil, solid=False, **bk)
    H = ceiling_at(cfg, q["z"]) - q["y"]
    S.tube([(.05, .15, .010), (.055, .30, .008), (.040, .55, .009), (.046, .80, .007), (.043, H, .008)], .0042, 4, "stuff", names="WALLPAPER_DARK WALLPAPER WALLPAPER_LIGHT", caps=False, dirt=.5, damp=0, solid=False, dens=.5)
    for y in (.42, .86):
        S.box((.045, y, .008), (.022, .007, .012), "metal", rot=(0, 0, 14), amount=.8, damp=0, skip="-z")
    S.frame()


# ================================================================ paper

def leaf(S, at, right, down, w, h, decal, curl=0.0, tilt=0.0, n=4, dens=1.0, **o):
    """A sheet of paper w x h round `at`; right and down as its reader sees it; its corners curl off what it lies on."""
    R, D = A(*right), A(*down)
    N = np.cross(D, R)
    t = np.radians(tilt)
    R, D = R * np.cos(t) + D * np.sin(t), D * np.cos(t) - R * np.sin(t)
    g = []
    for i in range(n):
        row = []
        for k in range(n):
            u, v = k / (n - 1) - .5, i / (n - 1) - .5
            lift = curl * ((abs(u) + abs(v)) ** 4 * (1 if (i, k) != (0, 0) else .2) * (.45 if v < 0 else 1.0) + .10 * np.sin(u * 7 + v * 4) ** 2)
            row.append(A(*at) + R * u * w + D * v * h + N * lift)
        g.append(row)
    return S.grid(g, "stuff", decal=decal, dens=dens, dirt=.35, dust=0, damp=0, **o)


def papers(S, cfg):
    h, W = cfg["counter"]["h"], cfg["room"]["x"][1]
    S.piece("papers")
    X, Z, UP = (1, 0, 0), (0, 0, 1), (0, -1, 0)
    leaf(S, (3.27, 1.62, .006), X, UP, .40, .55, paint.prices, .030, 1.6)
    leaf(S, (.98, 1.19, .033), X, UP, .29, .21, paint.drawing, .022, -3.5)
    leaf(S, (1.24, h + .004, 1.215), X, Z, .21, .297, paint.letter, .010, -9.0)
    # the notebook of debts, open, turned to whoever wants to know
    t, w, d = 11.0, .42, .29
    at = A(2.31, h + .004, 1.17)
    S.frame(at, (0, t, 0))
    S.box((0, .0025, 0), (w + .016, .005, d + .014), "stuff", names="COAL BRICK_SOOT RUST", dirt=.3, damp=0, dens=.5, skip="-y", solid=False)
    us = np.linspace(-1, 1, 11)
    page = [(u * w / 2, .006 + .013 * (abs(u) ** .45) * (1 - .55 * abs(u) ** 2.2) * (1.0 if u < 0 else .8)) for u in us]
    S.grid([[(x, y + (.010 if e < 0 and i > 9 else 0), e * d / 2) for i, (x, y) in enumerate(page)] for e in (-1, 0, 1)], "stuff", decal=paint.debts, dirt=.25, dust=0, damp=0)
    S.grid([[(x, y, d / 2) for x, y in page], [(x, .005, d / 2) for x, y in page]], "stuff", names="WALLPAPER_DARK WALLPAPER WALLPAPER_LIGHT", dirt=.3, damp=0, dens=.5)
    S.frame()
    # round the telephone: right = +z on the east wall
    y, z = cfg["phone"]["y"], cfg["phone"]["z"]
    taxi = "GUARD_ARMBAND"
    leaf(S, (W - .005, y + .10, z + .33), Z, UP, .22, .17, paint.card((("ТАКСИ", .024, .020, .0275), ("2-14-07", .024, .076, .0205)), "GUARD_RIBBON", strips=8), .016, 3.0, layer="cut")
    for dy, dz, tl, w, hh, lines, ink, names in (
            (.29, -.27, -5, .15, .090, (("САНЯ ТАКСИ", .012, .016, .0105), ("3-40-12", .018, .046, .0150)), taxi, "WALLPAPER_LIGHT WHITEWASH_LIGHT TEXT_PAPER"),
            (.345, .13, 4, .14, .085, (("ПОДВЕЗУ", .012, .013, .0135), ("5-77-31", .014, .043, .0140)), "SOOT", "WALLPAPER WALLPAPER_LIGHT PAPER"),
            (.16, -.33, 7, .13, .080, (("ВОКЗАЛ", .012, .012, .0135), ("ВИТЯ 4-08", .012, .044, .0095)), "BRICK_SOOT", "STRAW WALLPAPER WALLPAPER_LIGHT"),
            (.27, .52, -8, .14, .085, (("НОЧЬЮ ТОЖЕ", .010, .014, .0100), ("2-90-66", .016, .042, .0140)), taxi, "WHITEWASH_DARK WHITEWASH_LIGHT TEXT_PAPER"),
            (-.02, -.28, 12, .13, .080, (("ТАКСИ", .014, .014, .0165), ("6-13-50", .016, .046, .0115)), "SOOT", "WALLPAPER_DARK WALLPAPER WALLPAPER_LIGHT")):
        leaf(S, (W - .005, y + dy, z + dz), Z, UP, w, hh, paint.card(lines, ink, names), .012, tl, 3)
    S.quad((W - .0025, y + .50, z - .75), (W - .0025, y + .50, z + .75), (W - .0025, y - .35, z + .75), (W - .0025, y - .35, z - .75), "stuff", hard="", decal=paint.pencil, layer="cut", dens=.45, dirt=0, dust=0, damp=0)


SETS = dict(north=north, east=east, south=south, west=west, floor=floor, ceiling=ceiling, top=top, counter=counter, bottles=bottles, glass=glass, things=things, phone=phone, papers=papers,
            **{"panel_" + k: bar_panelling.shape(k) for k in bar_panelling.SIDES}, **front.SETS, **bar_neon.SETS, **bar_door.SETS, **furniture.SETS)
