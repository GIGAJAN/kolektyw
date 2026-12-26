"""The outside of the station bar (#1123): shell, eternit roof, canopy, door leaf, yard. Metres and axes of the bar room (bar_shapes.py); numbers: data/bar/outside.json.
A set of its own: with the room's meshes (without its painted night and its shut door) it makes the whole building, which may then be put anywhere as one node.
Walls work as in depot_canteen_shapes.py: a wall is one flat picture, what the render has lost are polygons in it; `real_walls` swaps the flat picture for render, brick
4 cm behind it and the broken edge between. Paint: bar_outside_paint.py.
"""
import numpy as np
import bar_door
import bar_furniture_paint                                              # noqa: F401  (the enamel of the lamp shade)
import bar_outside_paint as paint
import bar_shapes
import bar_window_shapes as front
from cellar_props_kit import A, MATS, Chart, turn, unit
from depot_canteen_shapes import Side, area, ragged, rect, triangles

MATS["outside"] = paint.outside
UP = A(0, 1, 0)
BRICK = -.040                                                         # how deep the brick sits behind the render
FOOT = .36                                                            # the walls' picture begins behind the plinth
PLAIN = dict(dirt=0.0, dust=0.0, damp=0.0)
IRON = dict(dirt=.4, dust=.2, damp=0, solid=False)


def rise(o):
    (z0, z1), w = o["walls"]["z"], o["walls"]
    return (w["front"] - w["back"]) / (z1 - z0)


def wall_top(o, z):
    return o["walls"]["back"] + rise(o) * (z - o["walls"]["z"][0])


def roof_y(o, x, z):
    """The middle of the wave. A bit tired between the walls."""
    k, m = (x + 5.5) / 10, (z + .65) / 7.75
    return wall_top(o, z) + .062 - .016 * np.sin(np.pi * k) * np.sin(np.pi * m) + .008 * np.sin(x * 1.7 + 1)


def sides(cfg):
    o = cfg["outside"]
    (x0, x1), (z0, z1), b, f = o["walls"]["x"], o["walls"]["z"], o["walls"]["back"], o["walls"]["front"]
    F = Side("front", (x0, 0, z1), (1, 0, 0), x1 - x0, (1, 1), FOOT)
    E = Side("east", (x1, 0, z1), (0, 0, -1), z1 - z0, (1, 1), FOOT)
    B = Side("back", (x1, 0, z0), (-1, 0, 0), x1 - x0, (1, 1), FOOT)
    W = Side("west", (x0, 0, z0), (0, 0, 1), z1 - z0, (1, 1), FOOT)
    for s, l, r in ((F, f, f), (E, f, b), (B, b, b), (W, b, f)):
        s.tops, s.gaps, s.split = (l, r), [], []
    d, w, q, v = cfg["door"], cfg["window"], o["back_door"], o["back_window"]
    F.gaps = [(d["x"][0] - x0, d["x"][1] - x0, d["h"])]
    F.openings = [rect(w["x"][0] - x0, w["x"][1] - x0, *w["y"])]
    B.gaps = [(x1 - q["x"][1], x1 - q["x"][0], q["h"])]
    B.openings = [rect(x1 - v["x"][1], x1 - v["x"][0], *v["y"])]
    E.openings, W.openings = [], []
    r = np.random.default_rng(cfg["seed"] + 9)
    #      where the render is gone: a few large pieces, each with its reason (eaves, a leak, a lorry, frost)
    big = {"front": [(.95, 3.02, 1.35, 1.05), (3.36, 3.30, .72, .62)], "east": [(1.75, 2.75, 1.6, 1.15), (4.55, 1.25, 1.35, .95), (3.35, .72, .9, .40)],
           "back": [(4.35, 1.95, 1.35, .95), (8.35, 1.55, 1.0, 1.35), (1.05, 1.0, .85, .7)], "west": [(1.55, 1.75, 1.1, 1.05), (4.05, 2.72, 1.5, .85), (5.35, .95, .8, .6)]}
    for s in (F, E, B, W):
        for u, y, wd, h in big[s.name]:
            p = ragged(r, u, y, wd, h, 15 if wd > 1 else 11)
            p = [(a, max(b, FOOT + .02)) for a, b in p]
            s.holes.append(p)
            s.caps.append((p, BRICK))
        s.holes += s.openings
    for left, right, y0, y1, k in ((W, F, .75, 2.0, .36), (F, E, 1.5, 3.0, .30), (E, B, .6, 1.7, .40), (B, W, 1.9, 2.7, .32), (F, E, .5, .95, .2)):
        for s, end in ((left, 1), (right, 0)):
            ys = y0 + (y1 - y0) * np.array([0, .09, .3, .42, .66, .88, 1]) + np.array([0, 1, 1, 1, 1, 1, 0]) * r.uniform(-.04, .04, 7)
            reach = np.array([0, *(r.permutation([.55, 1.15, .5, .95, .35])), 0]) * k
            e, g = (s.length, -1) if end else (0.0, 1)
            path = [(e + g * q * r.uniform(.8, 1.15), y) for q, y in zip(reach, ys)]
            s.bites.append((end, path))
            s.caps.append((path, BRICK))
    F.split, B.split = [4.7], [4.7]
    return {s.name: s for s in (F, E, B, W)}


def outline(s):
    left = sorted([p for e, path in s.bites if e == 0 for p in path], key=lambda p: -p[1])
    right = sorted([p for e, path in s.bites if e == 1 for p in path], key=lambda p: p[1])
    low = [(0.0, FOOT)]
    for a, b, t in s.gaps:
        low += [(a, FOOT), (a, t), (b, t), (b, FOOT)]
    return low + [(s.length, FOOT)] + right + [(s.length, s.tops[1]), (0.0, s.tops[0])] + left


def wall(name):
    def f(S, cfg):
        s = sides(cfg)[name]
        S.piece("out_" + name)
        cut = [0.0, *s.split, s.length]
        top, seed, S.walls = max(s.tops), None, []
        for i, (a, b) in enumerate(zip(cut, cut[1:])):
            pts = [[s.flat(a, top), s.flat(b, top)], [s.flat(a, FOOT), s.flat(b, FOOT)]]
            p = S.grid(pts, "outside", layer=("west", "east")[i] if name == "front" else "solid", tag="wall", side=s, box=(a, b, FOOT, top), **PLAIN)
            seed = p["seed"] = seed or p["seed"]
            S.charts[-1].face = "strip%d" % i
            S.walls.append((s, a, b, len([1 for w in S.walls if w[4] == p["layer"]]), p["layer"]))
    return f


def clip(poly, a, b):
    """The part of a polygon of (point, normal, (u, y)) between u = a and u = b."""
    for lim, sg in ((a, 1), (b, -1)):
        out = []
        for p, q in zip(poly, poly[1:] + poly[:1]):
            dp, dq = (p[2][0] - lim) * sg, (q[2][0] - lim) * sg
            if dp >= -1e-9:
                out.append(p)
            if dp * dq < -1e-15:
                k = dp / (dp - dq)
                out.append((p[0] + (q[0] - p[0]) * k, p[1], (p[2][0] + (q[2][0] - p[2][0]) * k, p[2][1] + (q[2][1] - p[2][1]) * k)))
        poly = out
        if len(poly) < 3:
            return []
    return poly


def real_walls(S, name, meshes):
    """After painting: every flat picture is read for where the paint landed, then the real wall is drawn with it."""
    out = {k: [] for k in meshes}
    for s, a, b, i, layer in S.walls:
        key = (name, layer)
        got = meshes[key][i * 6:i * 6 + 6]
        M = np.linalg.lstsq(np.array([[(p - s.start) @ s.right, p[1], 1.0] for p, _, _ in got]), np.array([uv for _, _, uv in got]), rcond=None)[0]

        def emit(tri):
            q = clip(tri, a, b)
            for k in range(1, len(q) - 1):
                t = [q[0], q[k], q[k + 1]]
                g = np.cross(t[1][0] - t[0][0], t[2][0] - t[0][0])
                if np.linalg.norm(g) < 1e-7:
                    continue
                t = [(p, n, tuple(np.clip(np.array([c[0], c[1], 1.0]) @ M, 0, 1))) for p, n, c in t]
                out[key].extend(t if g @ t[0][1] < 0 else [t[0], t[2], t[1]])
        for t in triangles(outline(s), s.holes):
            emit([(s.at(u, y), s.out, (u, y)) for u, y in t])
        for cap, d in s.caps:
            for t in triangles(cap):
                emit([(s.at(u, y, d), s.out, (u, y)) for u, y in t])
            loop = cap if area(cap) > 0 else cap[::-1]
            for p, q in zip(loop, loop[1:] + loop[:1]):
                if min(abs((p[0] + q[0]) / 2), abs((p[0] + q[0]) / 2 - s.length)) < 1e-6:
                    continue
                t = unit(A(q[0] - p[0], q[1] - p[1]))                       # the broken edge, from the render down to the brick
                inn = (-t[1], t[0])
                n = unit(s.right * inn[0] + UP * inn[1])
                pi, qi = (p[0] + inn[0] * .03, p[1] + inn[1] * .03), (q[0] + inn[0] * .03, q[1] + inn[1] * .03)
                P, Q, R, V = (s.at(*p), n, p), (s.at(*q), n, q), (s.at(*q, d), n, qi), (s.at(*p, d), n, pi)
                emit([P, Q, R])
                emit([P, R, V])
    return out


# ================================================================ what the dark corners are made of

def solids(cfg, name):
    o = cfg["outside"]
    (x0, x1), (z0, z1), w, d = o["walls"]["x"], o["walls"]["z"], cfg["window"], cfg["door"]
    I, tilt = np.eye(3), np.degrees(np.arctan(rise(o)))
    box = lambda a, b, c, e, f, g: (A((a + b) / 2, (c + e) / 2, (f + g) / 2), I, A(b - a, e - c, g - f) / 2)
    b, m = .05, (z0 + z1) / 2                                            # b: brick lies this deep
    out = [box(x0 + b, x0 + .2, 0, 2.8, z0, z1), box(x1 - .2, x1 - b, 0, 2.8, z0, z1), box(x0, x1, 0, 2.8, z0 + .13, z0 + .2),
           box(x0, d["x"][0], 0, 4, z1 - .2, z1 - b), box(*d["x"], d["h"], 4, z1 - .2, z1 - b), box(d["x"][1], w["x"][0], 0, 4, z1 - .2, z1 - b), box(w["x"][1], x1, 0, 4, z1 - .2, z1 - b),
           box(*w["x"], 0, w["y"][0], z1 - .2, z1 - b), box(*w["x"], w["y"][1], 4, z1 - .2, z1 - b)]
    if name != "out_roof":
        out.append((A((x0 + x1) / 2, wall_top(o, m) + .13, m), turn(-tilt, 0, 0), A(x1 - x0 + .6, .16, z1 - z0 + .85) / 2))
    if name in ("out_front", "out_ground", "out_door"):
        c = o["canopy"]
        k = np.degrees(np.arctan((c["y"][0] - c["y"][1]) / c["out"]))
        out.append((A(sum(c["x"]) / 2, sum(c["y"]) / 2 + .05, z1 + c["out"] / 2), turn(k, 0, 0), A(c["x"][1] - c["x"][0], .06, c["out"]) / 2))
    if name in ("out_front", "out_ground", "out_back", "out_east"):
        q, r, g, n = o["bench"], o["barrel"], o["crates"], o["bin"]
        out += [box(q["at"][0] - q["size"][0] / 2, q["at"][0] + q["size"][0] / 2, .30, q["h"], q["at"][1] - .16, q["at"][1] + .16),
                box(r["at"][0] - .25, r["at"][0] + .25, 0, r["h"], r["at"][1] - .25, r["at"][1] + .25), box(n["at"][0] - .21, n["at"][0] + .21, 0, n["h"], n["at"][1] - .21, n["at"][1] + .21),
                box(g["at"][0] - .29, g["at"][0] + .29, 0, .9, g["at"][1] - .23, g["at"][1] + .23)]
    return out


# ================================================================ plinth, sills, rafters, gutter, the back door and window

def sheet(S, pts, tag, look=None, smooth=True, **k):
    """A grid of points painted by the outside's own paint; look = the way it faces."""
    p = S.grid(pts, "outside", tag=tag, **PLAIN, **k)
    if look is not None:
        ch = S.charts[-1]
        if (ch.nrm * A(*look)).sum() < 0:
            ch.nrm = -ch.nrm
    return p


def trim(S, cfg):
    o, ws, r = cfg["outside"], sides(cfg), S.rng
    (x0, x1), (z0, z1) = o["walls"]["x"], o["walls"]["z"]
    S.piece("out_trim")
    # plinth: tarred, knocked off in places
    chips = {"front": [(1.2, 1.55), (5.6, 6.3)], "east": [(2.4, 2.8), (5.2, 5.9)], "back": [(3.3, 3.8), (7.9, 8.3)], "west": [(1.9, 2.5), (4.6, 4.9)]}
    for s in ws.values():
        ends = [0.0] + [q for a, b, _ in s.gaps for q in (a, b)] + [s.length]
        for a, b in zip(ends[::2], ends[1::2]):
            near = [c for c in chips[s.name] if a + .1 < c[0] and c[1] < b - .1]
            us = [u for u in np.linspace(a, b, max(2, int((b - a) / .55) + 1)) if not any(p - .1 < u < q + .1 for p, q in near)]
            us = sorted(us + [q for p, e in near for q in (p - .02, p, e, e + .02)])
            gone = lambda u: any(p - 1e-6 <= u <= e + 1e-6 for p, e in near)
            wob = {u: r.uniform(-.018, .015) if a < u < b else 0.0 for u in us}
            out = lambda u: .016 if gone(u) else .052 + wob[u] * .3
            up = lambda u: .43 + wob[u] - (.09 if gone(u) else 0)
            sheet(S, [[s.at(u, up(u) + .035, -.002) for u in us], [s.at(u, up(u), out(u)) for u in us], [s.at(u, .16, out(u) if not gone(u) else .045) for u in us], [s.at(u, -.03, .058) for u in us]], "plinth", s.out, dens=.85, side=s)
            for u, look in ((a, -s.right), (b, s.right)):
                if 1e-6 < u < s.length - 1e-6:                             # its end beside a door
                    q = [[s.flat(u, .465, -.002), s.flat(u, .43, .052)], [s.flat(u, -.03, -.002), s.flat(u, -.03, .058)]]
                    sheet(S, q if look is not s.right else [row[::-1] for row in q], "plinth", look, dens=.6, side=s)
    # rafters: sawn ends under the eaves, and the board the front sheets lie on
    grey = dict(tone="grey", dirt=.6, dust=0, damp=0, solid=False)
    tilt = -np.degrees(np.arctan(rise(o)))
    for i, x in enumerate(np.linspace(x0 + .12, x1 - .12, 10)):
        for a, b in ((z1 - .02, z1 + .30 + r.uniform(-.05, .02)), (z0 - .34 + r.uniform(-.02, .05), z0 + .02)):
            m = (a + b) / 2
            S.box((x + r.uniform(-.03, .03), wall_top(o, m) - .055 + r.uniform(-.006, .006), m), (.07, .11, (b - a) / np.cos(np.radians(tilt))), "wood", rot=(tilt, r.uniform(-1.5, 1.5), 0), skip="+z" if b < z0 + .1 else "-z", dens=.8, **grey)
    for z, a, b in ((z1 + .24, x0 - .27, -.62), (z1 + .235, -.60, x1 + .28), (z0 - .27, x0 - .27, x1 + .26)):
        S.box(((a + b) / 2, wall_top(o, z) + .018, z), (b - a, .035, .10), "wood", rot=(tilt, 0, r.uniform(-.1, .1)), dens=.6, **grey)
    deck = [[A(x, wall_top(o, z) + .012, z) for x in (x0, x1)] for z in (z0, z1)]                  # nothing to see through a crack but black
    sheet(S, deck, "dark", (0, 1, 0), dens=.12)
    # zinc under the shop window, trodden on when they washed it, years ago
    w = cfg["window"]
    xs = np.linspace(w["x"][0] - .05, w["x"][1] + .05, 17)
    dip = lambda x: -.022 * np.exp(-((x - .55) / .22) ** 2) - .012 * np.exp(-((x - 2.9) / .3) ** 2)
    y = w["y"][0]
    sheet(S, [[(np.clip(x, *w["x"]), y + .016, z1 - .065) for x in xs], [(x, y + .006 + dip(x), z1 + .055) for x in xs], [(x, y - .036 + dip(x), z1 + .060 + .3 * dip(x)) for x in xs]], "zinc", (0, 1, .6), dens=1.0)
    # the back door: tin on a frame, a hasp and a lock nobody has the key to
    B, (a, b, h), back = ws["back"], ws["back"].gaps[0], -.115
    rev = lambda p, look: sheet(S, p, "reveal", look, dens=.8)
    rev([[B.flat(a, h, back), B.flat(a, h, 0)], [B.flat(a, 0, back), B.flat(a, 0, 0)]], B.right)
    rev([[B.flat(b, h, 0), B.flat(b, h, back)], [B.flat(b, 0, 0), B.flat(b, 0, back)]], -B.right)
    rev([[B.flat(a, h, back), B.flat(b, h, back)], [B.flat(a, h, 0), B.flat(b, h, 0)]], -UP)
    n = 6
    dent = lambda u, v: back + .02 - .018 * np.exp(-((u - a - .55) ** 2 + (v - .75) ** 2) / .03) - .012 * np.exp(-((u - a - .28) ** 2 + (v - .35) ** 2) / .02)
    sheet(S, [[B.flat(u, v, dent(u, v)) for u in np.linspace(a + .03, b - .03, n + 1)] for v in np.linspace(h - .03, .03, 9)], "back_door", B.out, dens=1.35)
    old = dict(paint=("CINDER", "SOOT"), amount=.75, **IRON)
    def bar(u, v, d, wd, hh, t, turned=0.0, **k):
        S.box(B.flat(u, v, d), (wd, hh, t), "metal", rot=(0, 180, turned), skip="-z", **dict(old, **k))
    bar(a + .02, h / 2, back + .03, .045, h, .06), bar(b - .02, h / 2, back + .03, .045, h, .06), bar((a + b) / 2, h - .02, back + .03, b - a, .045, .06), bar((a + b) / 2, .02, back + .02, b - a, .04, .10)
    for v in (.35, 1.05, 1.70):
        bar(a + .10, v, back + .03, .18, .04, .012)
    bar(b - .13, 1.02, back + .035, .24, .035, .012, 3)
    bar(b - .10, .955, back + .055, .062, .075, .030, -7, paint=("GUARD_BRASS", "WALLPAPER_DARK"), amount=.4)
    S.tube([B.flat(b - .12, .985, back + .055), B.flat(b - .118, 1.03, back + .055), B.flat(b - .082, 1.032, back + .055), B.flat(b - .08, .985, back + .055)], .006, 4, "metal", caps=False, amount=.5, **IRON)
    # the little back window: painted over from inside, five bars
    (u0, v0), _, (u1, v1), _ = B.openings[0]
    for p, look in (([[B.flat(u0, v1, -.14), B.flat(u0, v1)], [B.flat(u0, v0, -.14), B.flat(u0, v0)]], B.right), ([[B.flat(u1, v1), B.flat(u1, v1, -.14)], [B.flat(u1, v0), B.flat(u1, v0, -.14)]], -B.right),
                    ([[B.flat(u0, v1, -.14), B.flat(u1, v1, -.14)], [B.flat(u0, v1), B.flat(u1, v1)]], -UP), ([[B.flat(u0, v0), B.flat(u1, v0)], [B.flat(u0, v0, -.14), B.flat(u1, v0, -.14)]], UP)):
        rev(p, look)
    sheet(S, [[B.flat(u0, v1, -.13), B.flat(u1, v1, -.13)], [B.flat(u0, v0, -.13), B.flat(u1, v0, -.13)]], "pane", B.out, dens=1.4)
    for i, u in enumerate(np.linspace(u0 + .09, u1 - .09, 5)):
        S.tube([B.flat(u, v0, -.045), B.flat(u + (.035 if i == 3 else 0), (v0 + v1) / 2, -.045 + (.03 if i == 3 else 0)), B.flat(u, v1, -.045)], .009, 5, "metal", caps=False, amount=.8, **IRON)
    S.tube([B.flat(u0, v0 + .17, -.05), B.flat(u1, v0 + .175, -.05)], .008, 4, "metal", caps=False, amount=.8, **IRON)
    # half a gutter of thin zinc: sags, is bent out where a ladder leant on it, and ends in the air over the barrel
    line = [(-5.42, 2.690, 0), (-3.9, 2.660, 0), (-2.9, 2.625, .05), (-2.35, 2.580, .07), (-1.6, 2.640, 0), (.2, 2.640, 0), (1.9, 2.600, 0), (2.9, 2.545, .02), (3.45, 2.44, .03), (3.74, 2.28, .02)]
    rows = []
    for q in np.linspace(0, np.pi, 6):
        tw = np.linspace(0, .5, len(line)) ** 2
        rows.append([(x + .03 * np.sin(q) * (i > 7), yy - .065 * np.sin(q + t), z0 - .53 - d - .065 * np.cos(q + t)) for i, ((x, yy, d), t) in enumerate(zip(line, tw))])
    S.grid(rows, "outside", tag="gutter", layer="cut", dens=.8, **PLAIN)
    for x, yy, d in line[1:8]:
        S.tube([(x + .1, wall_top(o, z0 - .25) + .03, z0 - .25), (x + .1, yy + .03, z0 - .46 - d), (x + .1, yy - .072, z0 - .53 - d), (x + .1, yy + .01, z0 - .605 - d)], .006, 3, "metal", caps=False, amount=.8, dens=.6, **IRON)


# ================================================================ the roof

def wave(o, x):
    return o["roof"]["deep"] * np.cos(2 * np.pi * (x + 5.5) / o["roof"]["wave"])


def roof(S, cfg):
    """Four rows of ten sheets, each lapping the one below and one wave of its neighbour. None lies quite square; one cracked across and half of it slid down."""
    o, r = cfg["outside"], S.rng
    p, (z0, z1), sl = o["roof"]["wave"], o["walls"]["z"], rise(o)
    low, high, n = z0 - o["roof"]["back"], z1 + o["roof"]["front"], 4
    pitch, long, tilt = (high - low - .16) / n, (high - low - .16) / n + .16, -np.degrees(np.arctan(sl))
    S.piece("out_roof")

    def one(row, col, part=None, dz=0.0, skew=0.0):
        waves = 7 if col == 9 else 8
        a = -5.5 + col * 7 * p
        xs = a + np.arange(waves * 4 + 1) * p / 4
        za = low + row * pitch + dz
        pts = []
        for v in (1.0, .5, 0.0):                                       # from its upper edge down
            z = za + long * v
            line = []
            for x in xs:
                side = .010 if x < a + p * .9 and col else 0.0              # its first wave lies on the neighbour's last
                y = roof_y(o, x, z) + wave(o, x) + side + (.024 * (1 - v) if row else 0) + .004 * row
                line.append((x + skew * (z - za), y, z + .008 * np.sin(x * 40 + row)))
            pts.append(line)
        S.grid(pts, "outside", tag="eternit", decal=paint.cut, layer="cut", row=row, col=col, part=part, dens=1.0, **PLAIN)
        S.charts[-1].face = "sheet%d_%d%s" % (row, col, part or "")
    for row in range(n):
        for col in range(10):
            dz = r.normal(0, .014) if row in (0, n - 1) else r.normal(0, .02)
            if (row, col) == (1, 6):
                one(row, col, "a", dz, 0)
                one(row, col, "b", dz - .13, -.020)
            else:
                one(row, col, None, dz - (.075 if (row, col) in ((0, 2), (2, 8)) else 0), r.normal(0, .004))
    for i in range(10):                                                # the hooks along the street edge, seen against the sky
        x = -5.5 + p * (3.5 + 7 * i) - p * .5
        y, z = roof_y(o, x, high - .11) + o["roof"]["deep"], high - .11
        S.tube([(x, y - .012, z), (x + .003, y + .020, z)], [.016, .008], 5, "metal", amount=.95, dens=1.2, **IRON)
    # tar paper over a leak, a brick and a tyre to keep it there
    cx, cz = -2.25, 3.35
    g = []
    for i, z in enumerate(np.linspace(cz + .62, cz - .58, 7)):
        g.append([(x + .05 * np.sin(i * 1.3), roof_y(o, x, z) + .062 + .010 * np.sin(x * 9 + i) + (.10 if (i, k) == (0, 7) else .045 if (i, k) in ((0, 6), (1, 7)) else 0) - (.02 if i == 6 else 0), z + .03 * np.sin(k * 2.1))
                  for k, x in enumerate(np.linspace(cx - .78, cx + .74, 8))])
    S.grid(g, "outside", tag="felt", decal=paint.cut, layer="cut", dens=1.0, **PLAIN)
    S.frame((cx - .28, roof_y(o, cx - .28, cz + .12) + .080, cz + .12), (tilt + 1, 20, 0))
    S.lathe((0, 0, 0), [(.20, .10), (.205, .02), (.27, .0), (.33, .03), (.345, .09), (.33, .15), (.27, .185), (.205, .17), (.20, .10)], 12, "stuff", caps=False, names="COAL TAR FELT_GREY", bump=.006, dens=1.0, dirt=.3, dust=.6, damp=0)
    S.frame()
    for x, z, ry in ((cx + .52, cz - .34, 24), (cx + .30, cz - .42, 71), (3.1, .9, 10)):
        S.box((x, roof_y(o, x, z) + (.13 if x < 0 else .085), z), (.25, .12, .065 if ry == 71 else .12), "outside", rot=(tilt, ry, 0), j=.006, dens=1.0, tag="loose", **PLAIN)
    # the stovepipe: a square of tin round its foot, three wires' worth of lean, a cap
    x, z = o["stovepipe"]["at"]
    y = roof_y(o, x, z)
    S.grid([[(x + a, roof_y(o, x + a, z + b) + .052 - (.03 if abs(b) > .3 else 0), z + b) for a in (-.27, -.1, .1, .25)] for b in (.33, .1, -.1, -.31)], "metal", layer="cut", amount=.85, dens=1.0, **IRON)
    top = o["stovepipe"]["up"]
    at = lambda h: A(x - .045 * h, y + h, z + .03 * h)
    S.tube([at(-.05), at(.06), at(.38), at(.40), at(.42), at(top)], [.078, .076, .075, .084, .075, .074], 10, "outside", tag="flue", caps=False, dens=1.2, solid=False, **PLAIN)
    S.tube([at(top + .05), at(top + .06), at(top + .15)], [.150, .152, .008], 10, "outside", tag="flue", caps=False, dens=1.0, solid=False, **PLAIN)
    S.tube([at(top + .06), at(top + .05)], [.01, .150], 10, "outside", tag="flue", caps=False, dens=.5, solid=False, **PLAIN)
    for q in (.3, 2.4, 4.5):
        d = A(np.cos(q), 0, np.sin(q)) * .072
        S.tube([at(top - .06) + d, at(top + .07) + d * 1.5], .005, 3, "metal", caps=False, amount=.9, dens=.6, **IRON)


# ================================================================ over and beside the door

def porch(S, cfg):
    o, r = cfg["outside"], S.rng
    c, z1 = o["canopy"], o["walls"]["z"][1]
    (x0, x1), (y0, y1), p = c["x"], c["y"], .16
    mid, ask = (x0 + x1) / 2, np.tan(np.radians(c["askew"]))
    top = lambda x, z: y0 + (y1 - y0) * (z - z1) / c["out"] + (x - mid) * ask
    S.piece("out_canopy")
    xs = np.linspace(x0, x1, 41)
    g = [[(x, top(x, z) + .020 + .019 * np.cos(2 * np.pi * (x - x0) / p) - (.012 if k == 1 else 0), z + .025 * (x - mid) * (k > 0)) for x in xs] for k, z in enumerate((z1 + .004, z1 + c["out"] * .5, z1 + c["out"]))]
    S.grid(g, "outside", tag="eternit", decal=paint.cut, layer="cut", row=9, col=0, part="canopy", dens=1.0, **PLAIN)
    old = dict(paint=("LEAD_GREY", "SOOT"), amount=.72, **IRON)
    flat = lambda a, b, w=.034, t=.009: S.tube([a, b], [w / 2, w / 2], 4, "metal", squash=None, **old)
    for x, bend in ((x0 + .16, .0), (x1 - .15, .035)):                     # one of them took a knock
        arm = [A(x, top(x, z1) - .012, z1), A(x, top(x, z1 + .88) - .014, z1 + .88)]
        S.tube(arm, .014, 4, "metal", **old)
        S.tube([A(x, 2.13, z1 + .004), A(x + bend, 2.17, z1 + .16), A(x + bend * 1.3, 2.30, z1 + .52), A(x, top(x, z1 + .80) - .02, z1 + .80)], .013, 4, "metal", caps=False, **old)
        for y in (2.13, top(x, z1) - .03):
            S.box((x, y, z1 + .006), (.05, .10, .010), "metal", rot=(0, 0, 4), skip="-z", **old)
    for z in (z1 + .45, z1 + .86):
        S.tube([(x0 + .05, top(x0 + .05, z) - .006, z), (x1 - .04, top(x1 - .04, z) - .006, z)], .013, 4, "metal", **old)
    # the lamp: a chipped enamel shade on a bit of pipe, half a cage under it; its wire goes back along the bar to a box on the wall
    lx, ly, lz = o["lamp"]["at"]
    k = .70
    S.frame((lx, ly, lz), (2.5, 0, -4.0))
    S.lathe((0, 0, 0), [(q * k, v * k) for q, v in ((.192, -.034), (.194, -.028), (.180, -.010), (.104, .078), (.050, .110), (.044, .150), (.020, .168))], 14, "enamel", part="shade", caps=False, dirt=.5, dust=.6, damp=0, solid=False, dens=1.3)
    ring = lambda q, v: [(q * k * np.cos(a), v * k, -q * k * np.sin(a)) for a in np.linspace(0, 2 * np.pi, 15)]
    S.grid([ring(q, v) for q, v in ((.030, .100), (.100, .072), (.186, -.030))], "enamel", part="inside", layer="lit", dirt=0, dust=0, damp=0)
    for a in (.3, 1.35, 2.4):
        d = A(np.cos(a), 0, np.sin(a))
        way = [d * .118 + A(0, -.018, 0), d * .100 + A(0, -.060, 0), d * .045 + A(0, -.092, 0), d * -.045 + A(0, -.092, 0), d * -.100 + A(0, -.060, 0), d * -.118 + A(0, -.018, 0)]
        S.tube(way if a < 2 else way[:4], .0035, 3, "metal", caps=False, amount=.8, dens=.7, **IRON)     # the third wire has rusted through
    S.frame()
    cord = dict(names="NEAR_BLACK COAL SOOT", dirt=.2, dust=.2, damp=0, solid=False, caps=False, dens=.6)
    S.tube([(lx, ly + .11, lz), (lx + .005, top(lx, lz) - .010, lz)], .009, 5, "metal", amount=.8, **IRON)
    S.tube([(lx, ly + .13, lz + .005), (lx + .02, top(lx, lz) - .02, lz - .02), (lx + .03, top(lx, z1 + .25) - .06, z1 + .25), (lx + .10, 2.60, z1 + .03), (lx + .10, 2.50, z1 + .02)], .0055, 4, "stuff", **cord)
    S.box((lx + .10, 2.455, z1 + .022), (.095, .095, .045), "metal", rot=(0, 0, 5), skip="-z", paint=("LEAD_GREY", "CINDER"), amount=.4, **IRON)
    S.tube([(lx + .14, 2.44, z1 + .02), (lx + .42, 2.40, z1 + .012), (lx + .55, 2.47, z1 + .012), (lx + .56, 3.2, z1 + .012), (lx + .54, 3.92, z1 + .012)], .0055, 4, "stuff", **cord)
    # opening hours
    b = o["board"]
    S.piece("out_board")
    S.frame((*b["at"], z1 + .012), (0, 0, b["turn"]))
    w, h = b["size"]
    S.box((0, 0, 0), (w, h, .020), "wood", tone="grey", skip="-z", paint=("WHITEWASH_LIGHT", "WHITEWASH_DARK"), peel=.06, dirt=.35, dust=0, damp=0, dens=2.2, decal=paint.hours(b["lines"]), solid=False)
    S.frame()


def bench_and_can(S, cfg):
    o, r = cfg["outside"], S.rng
    (x, z), (L, D), h = o["bench"]["at"], o["bench"]["size"], o["bench"]["h"]
    S.piece("out_bench")
    seat = dict(tone="grey", dirt=.5, dust=0, damp=.2, paint=bar_door.BLUE, peel=.80, decal=paint.sat_on)
    S.box((x - .01, h - .018, z - D / 4 - .003), (L, .036, D / 2 - .012), "wood", rot=(0, .4, .3), j=.004, **seat)
    S.box((x + .02, h - .021, z + D / 4 + .003), (L - .07, .036, D / 2 - .012), "wood", rot=(1.2, -.5, -.25), j=.004, **dict(seat, tone="brown", paint=None, decal=None))
    for u, tw in ((-.52, 3), (.50, -5)):                                # legs: whatever bricks fell off the wall
        for k in range(3):
            for q in (-.075, .075):
                if k % 2 == 0:
                    S.box((x + u, .065 + k * .134, z + q), (.25, .125, .115), "outside", rot=(0, tw + r.uniform(-4, 4), 0), j=.005, tag="loose", **PLAIN)
                else:
                    S.box((x + u + q * .85, .065 + k * .134, z), (.115, .125, .25), "outside", rot=(0, tw + r.uniform(-4, 4), 0), j=.005, tag="loose", **PLAIN)
    # a big tin that once held herring, full of butts; more of them round it
    cx, cz = o["can"]["at"]
    S.lathe((cx, 0, cz), [(.098, 0), (.102, .006), (.102, .070), (.105, .075), (.102, .080), (.101, .165), (.105, .170), (.100, .171)], 12, "metal", caps=False, paint=("ALUMINIUM", "LEAD_GREY"), amount=.42, bump=.004, decal=paint.herring, **IRON)
    S.lathe((cx, .125, cz), [(.100, 0), (.06, .010), (.02, .018)], 9, "stuff", names="SOOT CINDER MORTAR_GREY WHITEWASH_DARK", dirt=.2, dust=0, damp=0, solid=False)
    for i in range(24):
        t, e, inside = r.uniform(0, 6.28), r.uniform(.01, .075), i < 13
        p = A(cx + e * np.cos(t), .138 + r.uniform(0, .02), cz + e * np.sin(t)) if inside else A(cx + r.normal(.05, .22), .007, cz + abs(r.normal(.05, .13)))
        d = unit(A(np.cos(t + r.normal(0, .8)), r.uniform(.1, 1.0) if inside else 0, np.sin(t + r.normal(0, .8))))
        S.tube([p, p + d * .036], .0048, 4, "stuff", names="WALLPAPER_LIGHT TEXT_PAPER WHITEWASH_LIGHT STRAW", dirt=.2, damp=0, solid=False)


# ================================================================ the leaf that opens, and the hole it hangs in

def door(S, cfg):
    """Both are baked where they stand when the door is shut. The scene hangs out_leaf on its hinge (scripts/bar/bar_door.gd)."""
    o, d, D = cfg["outside"], cfg["door"], cfg["room"]["z"][1]
    (x0, x1), h, z1, z = d["x"], d["h"], o["walls"]["z"][1], o["door"]["z"]
    S.piece("out_door")
    old = dict(tone="grey", paint=bar_door.BLUE, peel=.52, dirt=.7, dust=.4, damp=.4)
    a, b = D - .001, z1
    for x, p, look in ((x0, (b, a), (1, 0, 0)), (x1, (a, b), (-1, 0, 0))):
        sheet(S, [[(x, h, p[0]), (x, h, p[1])], [(x, 0, p[0]), (x, 0, p[1])]], "reveal", look, dens=1.0)
    sheet(S, [[(x0, h, b), (x1, h, b)], [(x0, h, a), (x1, h, a)]], "reveal", (0, -1, 0), dens=1.0)
    for x, lean in ((x0 - .030, .25), (x1 + .030, -.35)):                  # the casing inside, as in the room's own door
        S.box((x, h / 2 + .012, D - .010), (.064, h + .02, .020), "wood", rot=(0, 0, lean), skip="+z-y", **old)
    S.box(((x0 + x1) / 2, h + .034, D - .011), (x1 - x0 + .15, .066, .021), "wood", rot=(0, 0, -.5), skip="+z", **old)
    S.box(((x0 + x1) / 2, .006, (D + z1) / 2), (x1 - x0 - .004, .030, z1 - D + .10), "wood", tone="dark", skip="-y-x+x", dirt=.6, dust=.3, damp=.3, dens=1.2)      # threshold, worn hollow
    for x in (x0 + .014, x1 - .014):                                      # the frame the leaf shuts into
        S.box((x, h / 2, z), (.028, h, .09), "wood", skip="-y+y" + ("-x" if x < -2.5 else "+x"), **old)
    S.box(((x0 + x1) / 2, h - .014, z), (x1 - x0 - .05, .028, .09), "wood", skip="-x+x+y", **old)
    # the leaf: hinge at x0; swing_door.gd turns it round (x0 + 0.057, z), its thickness 0.05
    S.piece("out_leaf")
    left, foot, w, t, k = x0 + .057, .030, x1 - x0 - .057 - .034, h - .034 - .030, .025
    S.frame((left, foot, z - k))
    bar_door.inner_face(S, w, t, (.19, w - .19, 1.38, 1.82))
    S.frame((left, foot, z + k))
    S.quad((0, t, 0), (w, t, 0), (w, 0, 0), (0, 0, 0), "boards", hard="", tones=("grey", "brown"), width=.13, rails=(.12, 1.05, 1.92), paint=bar_door.BLUE, peel=.54, dirt=.7, dust=0, damp=.8, decal=paint.kicked)
    S.quad((.19, 1.82, .003), (w - .19, 1.82, .003), (w - .19, 1.38, .003), (.19, 1.38, .003), "wired", hard="lrtb", dirt=0, dust=0, damp=0)
    for c, s, q in (((.174, 1.60), (.036, .50), -.5), ((w - .174, 1.60), (.036, .50), .6), ((w / 2, 1.836), (w - .36, .036), .4), ((w / 2, 1.364), (w - .36, .036), -.8)):
        S.box((*c, .010), (*s, .020), "wood", rot=(0, 0, q), skip="-z", **old)
    S.tube([(w - .075, .86, .002), (w - .075, .865, .055), (w - .078, 1.02, .058), (w - .075, 1.03, .002)], .010, 6, "metal", caps=False, paint=("ALUMINIUM", "LEAD_GREY"), amount=.5, damp=0, solid=False)
    S.box((w - .070, 1.16, .006), (.060, .13, .012), "metal", rot=(0, 0, 2), skip="-z", **IRON)
    S.box((w / 2 - .01, .16, .005), (w - .04, .25, .008), "metal", rot=(0, 0, -.6), skip="-z", paint=("LEAD_GREY", "CINDER"), amount=.68, dirt=.6, dust=0, damp=.4)
    S.frame((left, foot, z))
    for p, q in ((((w, t, k), (w, t, -k)), ((w, 0, k), (w, 0, -k))), (((0, t, -k), (0, t, k)), ((0, 0, -k), (0, 0, k))), (((0, t, -k), (w, t, -k)), ((0, t, k), (w, t, k))), (((0, 0, k), (w, 0, k)), ((0, 0, -k), (w, 0, -k)))):
        S.quad(p[0], p[1], q[1], q[0], "wood", tone="grey", dirt=.7, dust=0, damp=.3, dens=.7)
    S.frame()


# ================================================================ the yard behind

def yard(S, cfg):
    o, r = cfg["outside"], S.rng
    # the barrel under the gutter that does not reach it
    q = o["barrel"]
    (x, z), R, h = q["at"], q["r"], q["h"]
    S.piece("out_barrel")
    S.frame((x, 0, z), (0, 0, -1.2))
    prof = [(R * .97, 0), (R, .012), (R * .985, .03)] + [(R * k, v) for v, k in ((.27, .985), (.285, 1.03), (.30, .985), (.56, .985), (.575, 1.03), (.59, .985), (h - .02, .985))] + [(R * 1.01, h - .008), (R * .985, h), (R * .95, h - .01), (R * .95, .70)]
    S.tube([(0, v, 0) for _, v in prof], [k for k, _ in prof], 14, "outside", tag="barrel", caps=False, bump=.010, dens=1.0, solid=False, **PLAIN)
    S.lathe((0, .70, 0), [(R * .955, 0), (.002, .001)], 12, "stuff", names="NEAR_BLACK COAL CAB_GLASS", caps=False, dirt=0, dust=.2, damp=0, solid=False, dens=.8)
    S.frame()
    # crates of empties
    q = o["crates"]
    x, z = q["at"]
    S.piece("out_crates")
    slat = dict(tone="grey", shade=-.16, dirt=.7, dust=.1, damp=.6, solid=False, dens=.85, gain=.80)
    for i, (dx, dz, ry, y) in enumerate(((0, 0, 3, 0), (.02, .01, -4, .305), (-.02, -.01, 9, .61))):
        S.frame((x + dx, y, z + dz), (0, ry, 0))
        w, d, h = .54, .38, .29
        S.box((0, .018, 0), (w, .018, d), "wood", **slat)
        for sx in (-1, 1):
            for sz in (-1, 1):
                S.box((sx * (w / 2 - .018), h / 2, sz * (d / 2 - .018)), (.03, h, .03), "wood", skip="-y", **slat)
        for v in (.075, .215):
            for sg in (-1, 1):
                if (i, v, sg) != (1, .215, -1):                              # one slat kicked out
                    S.box((0, v + r.normal(0, .004), sg * d / 2), (w + .02, .085, .012), "wood", rot=(0, 0, r.normal(0, .6)), **slat)
                S.box((sg * w / 2, v, 0), (.012, .085, d), "wood", rot=(r.normal(0, .6), 0, 0), **slat)
        for a in range(4):
            for b in range(3):
                if r.random() < (.75 if i == 2 else .5 if i == 1 and b == 0 else 0):
                    kind = ("beer", "bare", "beer2", "vodka")[r.integers(4)]
                    prof, colour, _, _ = bar_shapes.KINDS[kind]
                    S.lathe((-.19 + a * .125, .03, -.11 + b * .11), [p for k, p in enumerate(prof) if k not in (1, 6)], 6, "glass", axis=(r.normal(0, .05), 1, r.normal(0, .05)), kind="brown" if colour == "clear" else colour, dusty=.9, solid=False, dirt=.3, damp=0, dens=.9)
    S.frame()
    for bx, bz, ry in ((x + .55, z - .22, 30), (x + .47, z + .12, 110), (x - .52, z - .30, -20)):
        S.frame((bx, .034, bz), (0, ry, 90))
        S.lathe((0, 0, 0), [p for k, p in enumerate(bar_shapes.BEER) if k not in (1, 6)], 6, "glass", kind="brown", dusty=.9, solid=False, dirt=.4, damp=0, dens=.9)
    S.frame()
    # the bin: a dustman hit it with his lorry
    q = o["bin"]
    (x, z), R, h = q["at"], q["r"], q["h"]
    S.piece("out_bin")
    S.frame((x, 0, z), (0, 20, 2.0))
    ys = [0, .02, .10, .24, .36, .50, .62, h - .06, h - .03, h - .05]
    n = 14
    g = []
    for v in ys[::-1]:
        row = []
        for a in np.linspace(0, 2 * np.pi, n + 1):
            k = R * (.86 + .14 * v / h) + (.012 if h - .045 < v < h - .02 else 0) - .075 * np.exp(-((np.cos(a - 4.2) - 1) / .22) ** 2 - ((v - .42) / .17) ** 2)
            row.append((k * np.cos(a), v, -k * np.sin(a)))
        g.append(row)
    sheet(S, g, "bin", dens=1.0)
    ch = S.charts[-1]
    ch.nrm = ch.nrm * np.sign((ch.nrm * (ch.pts - A(x, 0, z)) * A(1, 0, 1)).sum())
    S.frame((x + .03, h - .015, z - .02), (7, 0, -11))
    S.lathe((0, 0, 0), [(R + .03, -.035), (R + .034, 0), (R * .8, .045), (R * .3, .075), (.004, .080)], 14, "outside", tag="bin", caps=False, dens=1.0, solid=False, **PLAIN)
    S.tube([(-.07, .068, 0), (-.06, .115, 0), (.06, .118, 0), (.07, .070, 0)], .008, 5, "metal", caps=False, amount=.7, **IRON)
    S.frame()
    # what blew against the wall, and the bricks and render lying where they fell
    S.piece("out_litter")
    for u, zz, k in ((-4.75, 6.95, 1.0), (-4.5, 7.12, .7), (-4.95, 7.2, .5), (3.95, 6.98, .8), (4.45, 5.0, .9), (4.55, 4.7, .6), (4.42, 2.1, 1.0), (4.6, 2.4, .6), (-5.5, 1.5, .9), (-5.42, 1.85, .6), (-5.45, 3.9, .8), (1.0, -.45, .7), (-4.6, -.42, .8)):
        S.box((u, .035 * k, zz), (.20 * k, .075 * k, .13 * k), "outside", rot=(r.uniform(-8, 8), r.uniform(0, 180), r.uniform(-12, 12)), j=.02 * k, tag="rubble", solid=False, dens=.9, **PLAIN)


# ================================================================ the ground, and the end of the world

def ground(S, cfg):
    """Four tiles of one picture; the house's own floor is left out (`hole`)."""
    o = cfg["outside"]
    (x0, x1), (z0, z1), g = o["walls"]["x"], o["walls"]["z"], o["ground"]
    S.piece("out_ground")
    mx, mz, seed = sum(g["x"]) / 2, sum(g["z"]) / 2, None
    hx, hz = (x0 + .1, x1 - .1), (z0 + .1, z1 - .1)
    for i, (xs, zs) in enumerate((((g["x"][0], hx[0], mx), (g["z"][0], hz[0], mz)), ((mx, hx[1], g["x"][1]), (g["z"][0], hz[0], mz)), ((g["x"][0], hx[0], mx), (mz, hz[1], g["z"][1])), ((mx, hx[1], g["x"][1]), (mz, hz[1], g["z"][1])))):
        p = S.grid([[(x, 0, z) for x in xs] for z in zs], "outside", layer="abcd"[i], tag="ground", cfg=cfg, gain=1.35, **PLAIN)
        seed = p["seed"] = seed or p["seed"]
        S.charts[-1].face = "strip%d" % i


def hole(cfg, meshes):
    (x0, x1), (z0, z1) = cfg["outside"]["walls"]["x"], cfg["outside"]["walls"]["z"]
    out = {}
    for key, v in meshes.items():
        keep = []
        for i in range(0, len(v), 3):
            m = sum(q[0] for q in v[i:i + 3]) / 3
            if not (x0 < m[0] < x1 and z0 < m[2] < z1):
                keep += v[i:i + 3]
        out[key] = keep
    return out


def edge(S, cfg):
    """Bushes, poles and a dead fence, black on nearly black: there is no going further."""
    g = cfg["outside"]["ground"]
    (x0, x1), (z0, z1), h = g["x"], g["z"], g["edge"]
    S.piece("out_edge")
    for i, (a, b) in enumerate((((x0, z0), (x1, z0)), ((x1, z0), (x1, z1)), ((x1, z1), (x0, z1)), ((x0, z1), (x0, z0)))):
        S.grid([[(a[0], y, a[1]), (b[0], y, b[1])] for y in (h, -.05)], "outside", layer="cut", tag="edge", decal=paint.cut, own=i, **PLAIN)


SETS = dict(out_front=wall("front"), out_back=wall("back"), out_east=wall("east"), out_west=wall("west"), out_trim=trim, out_roof=roof, out_canopy=porch, out_bench=bench_and_can, out_door=door, out_yard=yard, out_ground=ground, out_edge=edge)
