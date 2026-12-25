"""The wood panelling (boazeria) of the station bar (#1123): narrow tongue-and-groove pine on all four walls, once varnished.
cuts() says which board stands where; the shape and the paint both read it, so grooves, warps and the hole always meet. Numbers: data/bar/sample.json "panelling".
"""
import numpy as np
import cellar_props_kit as kit
from cellar_props_kit import A, mix, ramp, ss

SIDES = ("north", "east", "south", "west")
WOODS = ("MUD WOOD_DARK WOOD VARNISH VARNISH_LIGHT STRAW", "MUD WOOD_DARK WOOD WALLPAPER_DARK STRAW WALLPAPER", "TAR WOOD_DARK FLOORBOARDS WOOD VARNISH VARNISH_LIGHT")
#        what happened to single boards: side -> (metres along the wall, what, how far it stands off)
STORY = {"north": ((0.72, "bow", .010), (2.95, "foot", .016), (-1.05, "split", .007), (-2.55, "pale", .003), (-3.35, "foot", .014), (-3.44, "bow", .007), (-4.62, "bow", .012)),
         "east": ((1.70, "gone", 0), (2.90, "split", .009), (0.62, "bow", .012), (3.30, "foot", .014), (4.55, "bow", .010), (5.72, "foot", .012)),
         "west": ((1.42, "pale", .004), (1.95, "bow", .013), (0.75, "foot", .018), (3.05, "bow", .008), (3.72, "gone", 0), (3.82, "foot", .015), (4.95, "split", .010), (6.10, "bow", .012)),
         "south": ((0.20, "foot", .012), (3.83, "bow", .010), (-1.75, "foot", .016), (-4.10, "pale", .004), (-3.62, "bow", .009))}
# Wall by wall the stretches between joints; within one the boards share it out unevenly. A front wall joint at the window and at the door.
SPLIT = {"north": (-2, 1), "east": (3.25,), "south": (-2, 1), "west": (3.25,)}      # where the picture is cut into strips


def cuts(side, cfg):
    """[from, to, what, stands off, own number] for every board of a wall, along x or z."""
    q, (lo, hi), k = cfg["panelling"], cfg["room"]["x" if side in ("north", "south") else "z"], SIDES.index(side)
    r = np.random.default_rng(cfg["seed"] + 40 + k)
    w, d = cfg["window"]["x"], cfg["door"]["x"]
    stops = [lo, *d, w[0], (w[0] + w[1]) / 2, w[1], hi] if side == "south" else [0.0, 2.0, 4.0, *((None, lo, -2.3, 0.0) if lo < 0 else (hi,))]
    out = []
    for a, b in zip(stops, stops[1:]):
        if a is None or b is None:
            continue
        w = r.uniform(.90, 1.10, max(1, round((b - a) / q["board"])))
        e = a + np.concatenate([[0], np.cumsum(w)]) * (b - a) / w.sum()
        out += [[x, y, "", r.uniform(0, .0025), int(r.integers(1 << 20))] for x, y in zip(e, e[1:])]
    out.sort(key=lambda o: o[0])
    for at, what, off in STORY[side]:
        i = next(i for i, o in enumerate(out) if o[0] <= at < o[1])
        if what == "split":                                            # two pieces of one board, one hanging out
            x, y, _, _, n = out[i]
            m = x + (y - x) * .42
            out[i:i + 1] = [[x, m, "split", .001, n], [m, y, "split", off, n]]
        else:
            out[i][2:4] = [what, off]
    return out


def _put(side, V, W, D):
    """(along, y, how far into the room) -> world; and whether 'along' runs to the right as you look at the wall."""
    return {"north": (lambda a, y, d: (a, y, d), True), "east": (lambda a, y, d: (W - d, y, a), True),
            "south": (lambda a, y, d: (a, y, D - d), False), "west": (lambda a, y, d: (V + d, y, a), False)}[side]


def shape(side):
    def f(S, cfg):
        q, (V, W), (_, D) = cfg["panelling"], cfg["room"]["x"], cfg["room"]["z"]
        put, right = _put(side, V, W, D)
        span = (V, W) if side in ("north", "south") else (0, D)
        S.piece("panel_" + side)
        n = A(*put(0, 0, 1)) - A(*put(0, 0, 0))
        al = A(*put(1, 0, 0)) - A(*put(0, 0, 0))
        rows = [q["h"], .97, cfg["window"]["y"][0], .48, .24, 0.0]
        bs = cuts(side, cfg)
        r = np.random.default_rng(cfg["seed"] + 60 + SIDES.index(side))
        lean = [r.normal(0, .09) for _ in bs]                            # each board catches the light its own way
        for strip in range(len(SPLIT[side]) + 1):
            cols, tilt = [], []
            mine = [i for i, b in enumerate(bs) if np.searchsorted(SPLIT[side], (b[0] + b[1]) / 2) == strip]
            for i in mine if right else mine[::-1]:
                b = bs[i]
                for x in ((b[0], b[1]) if right else (b[1], b[0])):
                    col = []
                    for y in rows:
                        k = np.sin(np.pi * y / q["h"]) if b[2] == "bow" else (1 - y / q["h"]) ** 2 if b[2] in ("foot", "split") else 1.0
                        col.append(put(x, y, .001 if b[2] == "gone" else q["out"] + b[3] * k))
                    cols.append(col)
                    tilt.append(lean[i] * (2.0 if b[2] else 1.0))
            S.grid(np.array(cols).transpose(1, 0, 2), "panel", side=side, bs=bs, h=q["h"], span=span, dirt=.25, dust=0, damp=0)
            nn = n + al * np.array(tilt)[:, None]                        # flat boards with hard steps, not one smooth sheet
            S.charts[-1].nrm = np.broadcast_to(nn / np.linalg.norm(nn, axis=1)[:, None], S.charts[-1].pts.shape).copy()
        # the rail: lengths that never quite met, nailed on by eye
        w, e = cfg["window"]["x"], cfg["door"]["x"]
        runs = {"south": ((e[1] + .066, w[0] - .055), (w[1] + .055, W), (V, e[0] - .066)), "east": ((0.0, 1.90), (1.905, 4.32), (4.326, D)),
                "north": ((0.0, 2.13), (2.135, W), (V, -2.86), (-2.855, -.004)), "west": ((0.0, 2.13), (2.135, 4.70), (4.706, D))}[side]
        for i, (a, b) in enumerate(runs):
            xs = np.linspace(a, b, max(2, int((b - a) / .24)))
            dy = (-.002, .007, -.005, .003)[i] + .004 * np.sin(xs * 2.3 + i) + r.normal(0, .0015, len(xs)) - (.008 * ss(.35, 0, b - xs) if side == "west" and not i else 0)
            prof = ((q["rail"], .0), (q["rail"], q["out"] + .008), (q["rail"] - .012, q["out"] + .013), (q["h"] - .012, q["out"] + .012), (q["h"] - .015, q["out"] - .003))
            g = np.array([[put(x, y + e, d) for x, e in zip(xs, dy)] for y, d in prof])
            S.grid(g if right else g[:, ::-1], "railing", side=side, dirt=.3, dust=.5, damp=0)
    return f


def _along(c, side):
    return c.P[..., 0] if side in ("north", "south") else c.P[..., 2]


def _spot(a, b, a0, b0, ra, rb):
    return np.clip(1 - np.hypot((a - a0) / ra, (b - b0) / rb), 0, 1)


#       where people rub: along, y, half width, half height, how much
RUB = {"north": ((.95, .92, .8, .20, .34), (2.5, .80, .7, .3, .22)), "east": ((2.45, 1.08, .75, .22, .50), (.75, .62, .8, .22, .42), (3.45, .76, .5, .16, .36)),
       "south": ((.2, .8, .4, .2, .30), (3.8, .8, .4, .2, .34), (-1.95, 1.02, .35, .30, .50), (-3.2, .95, .4, .34, .42), (-4.4, .5, .5, .2, .30)),
       "west": ((1.0, .78, .7, .15, .40), (3.9, .80, .8, .18, .50), (5.6, 1.10, .7, .16, .44), (2.4, .45, .5, .2, .34))}


def panel(c, side="north", bs=(), h=1.2, span=(0, 4), **_):
    a, y, k = _along(c, side), c.P[..., 1], SIDES.index(side)
    edges = np.array([b[0] for b in bs[1:]])
    i = np.searchsorted(edges, a, "right")
    lo, hi = np.array([b[0] for b in bs])[i], np.array([b[1] for b in bs])[i]
    num = np.array([b[4] for b in bs])
    own = lambda s: np.array([np.random.default_rng([n, s]).random() for n in num])[i]
    what = np.array([b[2] for b in bs])[i]
    big, mid, small = c.n(.55, 201 + k, 3), c.n(.12, 211 + k, 3), c.n(.035, 221 + k, 2)
    # grain: every board its own cut of wood
    px = c.dens * kit.SS
    ph = np.zeros(a.shape)
    pick = (own(1) * 3).astype(int)
    for j, name in enumerate(("old_planks_02", "worn_planks", "rough_wood")):
        q = kit.PH.get(name, "l", .9, c.dens)
        m = pick == j
        ph[m] = q[((y * px).astype(int) + (own(2) * 4096).astype(int))[m] % q.shape[0], ((a * px).astype(int) + (own(3) * 4096).astype(int))[m] % q.shape[1]]
    ph = np.clip(ph, -1.8, 1.8)
    t = .60 + .34 * (own(4) - .5) + .12 * ph + .26 * (big - .5) + .10 * (c.fine - .5)
    # knots: pine is full of them
    ring = np.zeros(a.shape)
    for s in range(3):
        cy, cx, z = own(10 + s) * h * (1.5 if s else 1.0), lo + (hi - lo) * (.25 + .5 * own(20 + s)), .007 + .008 * own(30 + s)
        d = np.hypot((a - cx) / z, (y - cy) / (z * 1.5))
        ring = np.maximum(ring, np.maximum(ss(1.0, .7, d), .45 * ss(.5, 0, np.abs(d - 1.7))))
    # smoke and hands: thick and brown under the rail, black at the floor
    t = t - .20 * ss(.80, 1.20, y + .25 * (mid - .5)) - .24 * ss(.30, .0, y + .2 * (mid - .5))
    names = (own(5) * 3).astype(int)
    rgb = np.zeros(a.shape + (3,))
    for j, w in enumerate(WOODS):
        rgb = np.where((names == j)[..., None], ramp(t, w.split()), rgb)
    rgb = mix(rgb, "MUD", ring * .72)
    tar = ss(.60, .76, c.n((.03, .5, .03), 231 + k, 2)) * ss(.2, 1.1, y)                      # tar ran down here too
    rgb = mix(rgb, "WOOD_DARK", tar * .45)
    # varnish gone: grey wood
    worn = .54 * mid + .34 * big + .10 * (small - .5) + .10 * (own(6) - .5) + .035 * ph + .10 * ss(.10, .02, y)
    for x, v, ra, rb, q in RUB[side]:
        worn = worn + q * _spot(a, y, x, v, ra, rb) ** .7
    old = what != "pale"
    grey = ramp(.52 + .16 * ph + .5 * (mid - .5) + .16 * (c.fine - .5) + .25 * (own(7) - .5), "WOOD_DARK MORTAR_DARK DIRT SILICATE_DARK WHITEWASH_DARK WHITEWASH_DARK".split())
    thin, bare = (worn > .60) & old, (worn > .685) & old
    rgb = mix(rgb, "WALLPAPER_DARK", thin * .45)
    rgb = np.where(bare[..., None], grey, rgb)
    rgb = mix(rgb, "MUD", (bare & ~np.roll(bare, 2, 0)) * .55)              # the lip of what is left of the varnish
    # a new board nobody varnished
    pale = ramp(.55 + .15 * ph + .3 * (mid - .5) + .12 * (c.fine - .5), "VARNISH_LIGHT STRAW WALLPAPER WALLPAPER_LIGHT PAPER".split())
    pale = mix(mix(pale, "VARNISH", ring * .7), "MUD", ss(.35, 0, y) * .5)
    rgb = np.where(old[..., None], rgb, pale)
    rgb = np.where((~old & (y < .034))[..., None], kit.col("COAL"), rgb)     # and cut too short
    # the hole: plaster nobody painted, three laths the boards were nailed to
    hole = what == "gone"
    pl = ramp(.42 + .7 * (mid - .5) + .35 * (small - .5) + .2 * (c.fine - .5), "MORTAR_DARK SILICATE_DARK WHITEWASH_DARK SILICATE_LIGHT".split())
    pl = mix(pl, "SOOT", ss(.35, 0, y) * .7 + .3 * ss(.62, .75, small))
    for v in (.13, .63, 1.13):
        q = np.abs(y - v - .02 * (a - lo)) < .021
        pl = np.where(q[..., None], ramp(.5 + .25 * ph + .2 * (c.fine - .5), ["MUD", "WOOD_DARK", "WOOD"]), pl)
        pl = mix(pl, "COAL", (np.abs(y - v + .024) < .006) * .8)
    j = np.minimum(a - lo, hi - a)
    pl = mix(pl, "COAL", np.maximum(ss(.026, .006, j) * .9, ss(1.12, 1.19, y) * .8))        # deep in the shadow of its neighbours
    rgb = np.where(hole[..., None], pl, rgb)
    # tongue and groove: a black joint, a chamfer that takes the light on one side
    gap = .0034 + .0022 * own(8)
    rgb = mix(rgb, "VARNISH_LIGHT", ((a - lo > gap) & (a - lo < gap + .006) & ~hole) * .38)
    rgb = mix(rgb, "MUD", ((hi - a > gap) & (hi - a < gap + .006) & ~hole) * .55)
    rgb = np.where(((j < gap) & ~hole)[..., None], kit.col("COAL"), rgb)
    # nails, no two in line
    for s, v in enumerate((.13, .63, 1.13)):
        nx, ny = (lo + hi) / 2 + .018 * (own(40 + s) - .5) * 2, v + .016 * (own(50 + s) - .5) * 2
        out = own(60 + s) < .12                                        # pulled out: only the hole and its stain
        d = np.hypot(a - nx, y - ny)
        run = ss(.010, .002, np.abs(a - nx)) * (y < ny) * ss(.05 + .10 * own(70 + s), 0, ny - y) * ~hole
        rgb = mix(rgb, "TAR", run * .55)
        rgb = mix(rgb, "COAL", (d < .0062) * ~hole * .95)
        rgb = mix(rgb, "RUST_BRIGHT", (np.hypot(a - nx + .001, y - ny - .002) < .003) * ~hole * ~out * .8)
    # knocks: chair backs, crates, a knife
    r = np.random.default_rng(500 + k)
    a0, y0, sg = a[0, 0], y[0, 0], 1 if a[0, -1] > a[0, 0] else -1
    ln = []
    for x, v, L in zip(r.uniform(.05, 3.9, 46), r.choice([.76, .80, .42, .62, 1.0], 46) + r.normal(0, .05, 46), r.uniform(.03, .17, 46)):
        ln.append([((x - a0) * sg, y0 - v), ((x + L - a0) * sg, y0 - v - r.normal(0, .015))])
    if span[1] - span[0] > 4:                                         # the longer walls got as many more, elsewhere
        m = int((span[1] - span[0] - 4) * 11)
        for x, v, L in zip(r.uniform(*((4, span[1]) if span[0] == 0 else (span[0], 0)), m), r.choice([.76, .80, .42, .62, 1.0], m) + r.normal(0, .05, m), r.uniform(.03, .17, m)):
            ln.append([((x - a0) * sg, y0 - v), ((x + L - a0) * sg, y0 - v - r.normal(0, .015))])
    kn = c.strokes(ln, .006) * (c.fine > .25) * (j > gap) * ~hole
    rgb = mix(rgb, "DIRT", np.roll(kn, 2, 0) * .55)
    rgb = mix(rgb, "MUD", kn * .8)
    # mop water: black rot climbing the end grain, higher in some boards
    rot = ss(.03 + .13 * own(9), .0, y - .05 * (mid - .5)) * old * ~hole
    rgb = mix(rgb, "TAR", rot * .85)
    rgb = mix(rgb, "WHITEWASH_DARK", (np.abs(y - .05 - .13 * own(9) - .05 * (mid - .5)) < .006) * (small > .5) * old * ~hole * .4)
    if side == "north":                                              # what the barman spilt and leant on
        rgb = mix(rgb, "MUD", ss(.1, .8, _spot(a, y, .95, .95, .9, .5) + .4 * (mid - .5)) * .45)
    corner = np.minimum(a - span[0], span[1] - a)
    return mix(rgb, "MUD", ss(.40, 0, corner + .2 * (big - .5)) * .40)


def railing(c, side="north", **_):
    a, k = _along(c, side), SIDES.index(side)
    mid = c.n(.10, 241 + k, 3)
    t = .50 + .55 * (mid - .5) + .10 * c.photo("rough_wood", .8) + .14 * (c.fine - .5)
    rgb = ramp(t, "MUD WOOD_DARK VARNISH VARNISH_LIGHT RUST_BRIGHT".split())
    grey = (c.n(.16, 251 + k, 3) > .62)
    rgb = np.where(grey[..., None], ramp(t, "WOOD_DARK DIRT SILICATE_DARK WHITEWASH_DARK".split()), rgb)
    near = np.abs((a + .05) % .46 - .1)
    rgb = mix(rgb, "COAL", (np.hypot(near, c.v - c.h * .52) < .006) * .9)
    return mix(rgb, "COAL", ss(.010, .0, c.h - c.v) * .6)


kit.MATS.update(panel=panel, railing=railing)
