"""Shapes of the bar's front window (#1123): frame, dusty panes, the night behind them, net curtains on a sagging wire and the cast-iron radiator.
Metres of the room, see bar_shapes.py; numbers: data/bar/sample.json "window", "curtain", "radiator". The front wall is the room's far z, you look at it along +z, so x runs to the LEFT.
"""
import numpy as np
import bar_window_paint as paint
from cellar_props_kit import A

FRAME = .06


def opening(cfg, meshes):
    """Takes the holes of the window and of the door out of the front wall and its panelling."""
    w, d, D = cfg["window"], cfg["door"], cfg["room"]["z"][1]
    holes = ((*w["x"], *w["y"]), (*d["x"], -1, d["h"]))
    out = {}
    for key, v in meshes.items():
        keep = []
        for i in range(0, len(v), 3):
            m = sum(q[0] for q in v[i:i + 3]) / 3
            if m[2] < D - .05 or not any(x0 < m[0] < x1 and y0 < m[1] < y1 for x0, x1, y0, y1 in holes):
                keep += v[i:i + 3]
        out[key] = keep
    return out


def window(S, cfg):
    w, D = cfg["window"], cfg["room"]["z"][1]
    (x0, x1), (y0, y1), g = w["x"], w["y"], w["glass"]
    S.piece("window")
    old = dict(tone="grey", paint=("WHITEWASH_DARK", "SILICATE_DARK"), peel=.58, dirt=.7, dust=.6, damp=0, decal=paint.old_paint)
    d, f, cx = .06, FRAME, (x0 + x1) / 2
    mid = (y0 + y1) / 2
    for x in (x0 + f / 2, x1 - f / 2):
        S.box((x, mid, g), (f, y1 - y0, d), "wood", skip="-y+y" + ("-x" if x < cx else "+x"), **old)
    for x, lean in zip(w["mullions"], (.25, -.15, .1)):
        S.box((x, mid, g), (f, y1 - y0 - .01, d), "wood", rot=(0, 0, lean), skip="-y+y", **old)
    for y in (y0 + f / 2 + .01, y1 - f / 2):
        S.box((cx, y, g), (x1 - x0 - .01, f, d), "wood", skip="-x+x" + ("-y" if y < 1 else "+y"), **old)
    t = w["transom"]                                                    # one bar across: tall panes under it, a row of small ones over it
    S.box((cx, t[0], g), (x1 - x0 - .01, t[1], d * .96), "wood", rot=(0, 0, .12), skip="-x+x", **old)
    # the sill board: worn, a corner broken off by a crate
    xs, sill = np.linspace(x1 - .004, x0 + .004, 22), w["sill"]
    lip = [sill[1] + (.018 if i in (2, 3) else 0) + S.rng.normal(0, .0015) for i in range(22)]
    top, bottom = y0 + .004, y0 - .024
    S.grid([[(x, top, sill[0]) for x in xs], [(x, top, z) for x, z in zip(xs, lip)], [(x, bottom, z + .002) for x, z in zip(xs, lip)], [(x, bottom, D) for x in xs]], "wood", **old)
    # the hole in the wall, and a thin casing over its edge
    p = dict(names="WOOD WALLPAPER_DARK WHITEWASH_DARK SILICATE_LIGHT", dirt=.5, dust=0, damp=0, dens=.6)
    a, b = D - .001, D + .20
    S.quad((x0, y1, b), (x0, y1, a), (x0, y0, a), (x0, y0, b), "stuff", hard="", **p)
    S.quad((x1, y1, a), (x1, y1, b), (x1, y0, b), (x1, y0, a), "stuff", hard="", **p)
    S.quad((x0, y1, b), (x1, y1, b), (x1, y1, a), (x0, y1, a), "stuff", hard="", **p)
    for x, lean in ((x0 - .024, .3), (x1 + .024, -.2)):
        S.box((x, mid + .012, D - .009), (.052, y1 - y0 + .06, .018), "wood", rot=(0, 0, lean), skip="+z-y", **old)
    S.box((cx, y1 + .024, D - .010), (x1 - x0 + .10, .052, .018), "wood", rot=(0, 0, .15), skip="+z", **old)
    # the curtain wire between two nails, and the hooks that are left
    c = cfg["curtain"]
    iron = dict(names="COAL SOOT CINDER MORTAR_GREY", dirt=.2, damp=0, solid=False, caps=False)
    a, b = c["wire"]
    S.tube([(x, wire(cfg, x), c["z"]) for x in np.linspace(a, b, 23)], .0040, 4, "stuff", dens=.4, **iron)
    for x in (a, b):
        S.tube([(x, c["y"][1], D - .001), (x, c["y"][1] + .003, c["z"] - .012)], .005, 4, "metal", amount=.8, damp=0, solid=False)
    for s in c["sheets"]:
        for x in hooks(s):
            y = wire(cfg, x)
            S.tube([(x, y + .010, c["z"]), (x + .003, y - .018, c["z"] - .003)], .0042, 3, "stuff", dens=.6, **iron)


def panes(S, cfg):
    w = cfg["window"]
    (x0, x1), (y0, y1), m, h, (ty, th) = w["x"], w["y"], w["mullions"], FRAME / 2, w["transom"]
    S.piece("panes")
    for i, (a, b) in enumerate(((x0 + FRAME, m[0] - h), (m[0] + h, m[1] - h), (m[1] + h, x1 - FRAME))):
        S.quad((b, ty - th / 2, w["glass"]), (a, ty - th / 2, w["glass"]), (a, y0 + FRAME, w["glass"]), (b, y0 + FRAME, w["glass"]), "pane", hard="", pane=i, dirt=0, dust=0, damp=0)
    edges = [x0 + FRAME] + [q for x in m for q in (x - h, x + h)] + [x1 - FRAME]
    for i, (a, b) in enumerate(zip(edges[::2], edges[1::2])):          # the upper row: bare, nobody has reached up there with a cloth
        S.quad((b, y1 - FRAME, w["glass"]), (a, y1 - FRAME, w["glass"]), (a, ty + th / 2, w["glass"]), (b, ty + th / 2, w["glass"]), "pane", hard="", pane=3 + i, dirt=0, dust=0, damp=0)


def night(S, cfg):
    """A painted bow of darkness round the outside, so there is no edge to find from any place at the window."""
    S.piece("night")
    t = np.linspace(np.pi / 2, -np.pi / 2, 13)
    g, (x0, x1) = cfg["window"]["glass"] + .06, cfg["window"]["x"]
    top = cfg["window"]["y"][1]                                        # and a lid of the same black, for whoever looks up from under the window
    S.grid([[((x0 + x1) / 2 + ((x1 - x0) / 2 + 2.85) * np.sin(q), y, g + k * (cfg["window"]["night"] - .06) * np.cos(q)) for q in t] for y, k in ((top + .95, .0), (top + .75, 1), (-.6, 1))], "night", dirt=0, dust=0, damp=0)


# ================================================================ net curtains

def wire(cfg, x):
    """The wire hangs through between its nails."""
    c = cfg["curtain"]
    k = np.clip((x - c["wire"][0]) / (c["wire"][1] - c["wire"][0]), 0, 1)
    return c["y"][1] - c["sag"] * np.sin(np.pi * k)


def hooks(s):
    """Where a sheet still hangs: every 9 cm or so, the lost ones left out."""
    n = int(round((s["x"][1] - s["x"][0]) / .09)) + 1
    return [x for i, x in enumerate(np.linspace(*s["x"], n)) if i not in s["lost"]]


def curtain(S, cfg):
    c = cfg["curtain"]
    S.piece("curtain")
    for k, s in enumerate(c["sheets"]):
        (a, b), hk, r = s["x"], hooks(s), np.random.default_rng(cfg["seed"] + 80 + k)
        n = s["folds"] * 6 + 1
        t = np.linspace(0, 1, n)
        # folds of uneven width: some bunched, some pulled flat
        knots = np.linspace(0, 1, s["folds"] + 1)
        w = np.interp(t, knots, np.concatenate([[0], np.cumsum(r.uniform(.45, 1.6, s["folds"]))]))
        w = w / w[-1]
        deep = np.interp(t, knots, r.uniform(.45, 1.0, s["folds"] + 1))
        rows = []
        for v in np.linspace(0, 1, 10):
            row = []
            for i in range(n):
                x = b + (a - b) * ((1 - v) * (t[i] + w[i]) * .5 + v * w[i])                      # as you look at it: from high x to low x
                lo, hi = max([h for h in hk if h <= x + 1e-6], default=x), min([h for h in hk if h >= x - 1e-6], default=x)
                gap = hi - lo
                drop = .016 + (gap * .42 if gap > .12 else .010) * np.sin(np.pi * (x - lo) / gap) if gap > .001 else .016       # sags where hooks are gone
                top = wire(cfg, x) - drop
                foot = c["y"][0] + s["hem"] + .010 * np.sin(t[i] * 21 + k) + s["lift"] * t[i] ** 3
                amp = c["fold"] * deep[i] * (.35 + .65 * min(1, v * 2.2)) * (.8 + .2 * np.sin(v * 5 + i * .11))
                z = c["z"] + amp * np.sin(2 * np.pi * s["folds"] * t[i] + .5 * np.sin(v * 3 + k))
                pull = s["pull"] * np.exp(-((v - .55) / .20) ** 2)            # drawn aside by hand, always by the same edge
                x = x + pull * (t[i] if s["edge"] == "right" else t[i] - 1)
                row.append((x, top + (foot - top) * v, z))
            rows.append(row)
        S.grid(rows, "net", sheet=k, kind=s["net"], edge=s["edge"], fold=c["fold"], z0=c["z"], dirt=0, dust=0, damp=0)


# ================================================================ the radiator

def radiator(S, cfg):
    """Forty-eight cast-iron sections, each a real rib, on two pipes; the riser and its valve stand at the left end as you look at it (high x)."""
    q = cfg["radiator"]
    (x0, x1), (y0, y1), (z0, z1) = q["x"], q["y"], q["z"]
    S.piece("radiator")
    z, d, n = (z0 + z1) / 2, (z1 - z0) / 2, int(round((x1 - x0) / q["section"]))
    step, h = (x1 - x0) / n, y1 - y0
    o = dict(dirt=.35, dust=0, damp=.25, solid=False)
    s = step * .38 / d                                                # ribs are narrow and deep
    for i in range(n):
        x = x0 + step * (i + .5)
        dy, tw = S.rng.normal(0, .0025), S.rng.normal(0, .0015)
        prof = ((0, .40), (.030, .80), (.075, 1.0), (h - .075, 1.0), (h - .026, .84), (h, .38))
        S.tube([(x + tw * (v / h), y0 + v + dy, z) for v, _ in prof], [d * k for _, k in prof], 8, "iron", squash=A(s, 1, 1), x0=x, half=step * .38, cy=(y0, y1), cz=(z0, z1), own=i, bump=.0012, **o)
        ch = S.charts[-3]                                              # a squeezed tube: its normals lean the other way
        nn = ch.nrm / A(s * s, 1, 1)
        ch.nrm = nn / np.linalg.norm(nn, axis=2)[..., None]
    pipe = dict(dirt=.4, dust=0, damp=.25, solid=False, dens=.8)
    lo, hi = y0 + .055, y1 - .055
    for y in (lo, hi):
        S.tube([(x0 + .01, y, z), (x1 + .055, y, z)], .024, 6, "iron", own=90, dirt=.8, dust=0, damp=.3, solid=False, dens=.35)
        S.lathe((x0 - .012, y, z), [(.020, 0), (.028, .004), (.028, .026)], 8, "iron", axis=(1, 0, 0), own=91, **pipe)
    X, Z = q["riser"]
    S.tube([(x1 + .05, hi, z), (X - .03, hi + .004, z), (X, hi + .012, Z)], .0135, 6, "iron", caps=False, own=92, **pipe)
    S.tube([(x1 + .05, lo, z), (X - .03, lo - .004, z), (X, lo - .010, Z)], .0135, 6, "iron", caps=False, own=93, **pipe)
    H = cfg["room"]["h"] + cfg["room"]["rise"] * Z
    S.tube([(X + .004, 0, Z), (X, .7, Z), (X - .004, 1.5, Z), (X + .003, H, Z)], .0165, 7, "iron", caps=False, own=94, dirt=.5, dust=0, damp=.3, solid=False, dens=.55)
    # the valve: a fat brass nut, a stem and a little iron wheel somebody bent
    vx = x1 + .085
    S.tube([(vx - .024, hi, z), (vx + .024, hi, z)], .023, 6, "metal", paint=("GUARD_BRASS", "WALLPAPER_DARK"), amount=.45, damp=0, solid=False)
    S.tube([(vx, hi, z), (vx, hi + .008, z - .058)], .008, 5, "metal", caps=False, amount=.8, damp=0, solid=False)
    S.lathe((vx, hi + .008, z - .056), [(.026, 0), (.030, .005), (.026, .010)], 9, "metal", axis=(.10, .15, -1), paint=("OXIDE_RED", "BRICK_SOOT"), amount=.55, damp=0, solid=False, decal=paint.wheel)
    # a kitchen towel, hung up wet and forgotten
    a, b = q["rag"]
    rows = [(z1 + .010, .47), (z1 + .003, y1 - .06), (z1 - .028, y1 + .005), (z, y1 + .009), (z0 + .035, y1 + .006), (z0 + .006, y1 - .018), (z0 - .012, .53), (z0 - .016, .43), (z0 - .012, .335)]
    xs = np.linspace(b, a, 12)
    g = []
    for i, (zz, yy) in enumerate(rows):
        k = max(0, i - 4) / 4
        g.append([(x + .035 * k * (x - (a + b) / 2) / (b - a) - .02 * k, yy + k * (.028 * np.sin((x - a) * 9) - .05 * (x - a)),
                   zz + .007 * k * np.sin((x - a) * 41 + i * .3) + (.004 * np.sin((x - a) * 65) if 3 <= i <= 5 else 0)) for x in xs])
    S.grid(g, "towel", dirt=.4, dust=0, damp=0)


SETS = dict(window=window, panes=panes, night=night, curtain=curtain, radiator=radiator)
