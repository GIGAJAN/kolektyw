"""The inside of the lorry garages (#1279), set "garage_in" of bake_depot_props.py: the dead lorry of bay 2, the painted lining of the whole
hall, oil on the floor. Placed by scripts/depot6/depot6_garage_inside.gd from data/depot6/garage_inside.json.

The lorry: an invented Soviet 2.5-tonner of the 1950s, bonnet, round cab, wooden sides. x across (0 in the middle, the driver's side is +x),
y up, z from the tail (0) to the nose (5.7). Its body sits in a frame that leans to the flat front tyre; the wheels stand on the floor.
"garage_lining" and "garage_stains": x, z from the middle of the hall (map 21.5, 102.78), y from its floor.
"""
import numpy as np
import cellar_props_kit as kit
import depot_garage_in_paint as paint
from cellar_props_kit import turn

kit.MATS.update(lorry=paint.lorry, garage_wall=paint.wall, garage_plain=lambda c, **_: np.zeros(c.u.shape + (3,)))

A = lambda *v: np.array(v, float)
LEAN = dict(at=(0, 0.02, 0), rot=(0.45, 0, -1.3))                  # nose down, towards the flat tyre
FRONT, REAR, R = 4.80, 1.35, 0.44                                  # axles, radius of a wheel
OWN = dict(damp=0, dust=0, dirt=0)                                 # the painters bring their own dirt


def curve(x, *knots):
    return float(np.interp(x, [k[0] for k in knots], [k[1] for k in knots]))


def skin(S, pts, out, tag, dens=1.25, **o):
    """A sheet of points whose face looks along `out`."""
    p = np.array(pts, float)
    n = np.cross(p[-1, 0] - p[0, -1], p[-1, -1] - p[0, 0])
    if n @ A(*out) < 0:
        p = p[:, ::-1]
    return S.grid(p, "lorry", tag=tag, dens=dens, **{**OWN, **o})


def both(f):
    f(1)
    f(-1)


# ================================================================ cab

def half(y):
    return curve(y, (0.72, 0.80), (1.10, 0.84), (1.40, 0.84), (1.93, 0.775), (2.02, 0.73))


def brow(y):                                                       # the line of the windscreen posts
    return curve(y, (1.30, 4.28), (1.40, 4.28), (1.93, 4.07), (2.02, 4.02))


def side_at(z, y):
    tuck = curve(z, (3.10, 0.13), (3.15, 0.055), (3.24, 0.0), (4.6, 0.0))
    return A(half(y) - tuck, y, z)


def cab(S):
    deep = 0.035

    def one(s):
        m = lambda rows: [[q * A(s, 1, 1) for q in r] for r in rows]

        def sheet(rows, tag="body", **o):
            skin(S, m(rows), (s, 0, 0), tag, **o)
            skin(S, m([[q - A(deep, 0, 0) for q in (r[0], r[-1])] for r in (rows[0], rows[-1])]), (-s, 0, 0), "trim", 0.8)
        sheet([[side_at(z, y) for z in (4.28, 4.04, 3.34, 3.24, 3.15, 3.10)] for y in (1.40, 1.10, 0.72)], part="side", dens=1.6)
        sheet([[side_at(min(z, brow(y)), y) for z in (4.28, 3.7, 3.24, 3.15, 3.10)] for y in (2.02, 1.93)], part="side")
        sheet([[side_at(min(z, brow(y)), y) for z in (4.28, 3.7, 3.24, 3.15, 3.10)] for y in (1.46, 1.40)], part="side")
        sheet([[side_at(z, y) for z in (3.40, 3.24, 3.15, 3.10)] for y in (1.93, 1.46)], part="post")
        sheet([[side_at(brow(y) - d, y) for d in (0, 0.07)] for y in (1.93, 1.46)], part="post")
        hole = [side_at(brow(1.93) - 0.07, 1.93), side_at(3.40, 1.93), side_at(3.40, 1.46), side_at(brow(1.46) - 0.07, 1.46)]
        mid = sum(hole) / 4
        for a, b in zip(hole, hole[1:] + hole[:1]):                # the thickness of the door round its window
            skin(S, m([[a, b], [a - A(deep, 0, 0), b - A(deep, 0, 0)]]), (mid - (a + b) / 2) * A(s, 1, 1), "dark", 0.8)
        glass = [[q - A(0.018, 0, 0) for q in (hole[0], hole[1])], [q - A(0.018, 0, 0) for q in (hole[3], hole[2])]]
        if s > 0:                                                  # the driver's is smashed: one sees the lamp through it
            skin(S, m(glass), (s, 0, 0), "trim", 1.4, layer="cut", decal=paint.shards(771))
        else:
            skin(S, m(glass), (s, 0, 0), "pane")
            skin(S, m(glass), (-s, 0, 0), "pane", 0.8)
        # handle, step, the wing mirror's arm
        S.box((s * 0.868, 1.30, 3.43), (0.022, 0.022, 0.12), "lorry", tag="steel", skip="-x" if s > 0 else "+x", dens=1.2, solid=False, **OWN)
        S.box((s * 0.90, 0.53, 3.58), (0.30, 0.035, 1.02), "lorry", tag="steel", rot=(0, 0, 2.5 * s), dens=1.1, **OWN)
        S.box((s * 0.79, 0.64, 3.60), (0.02, 0.22, 0.98), "lorry", tag="dark", dens=0.8, solid=False, **OWN)
        S.tube([(s * 0.84, 1.62, 4.20), (s * 1.02, 1.68, 4.27)], 0.009, 3, "lorry", tag="steel", caps=False, solid=False, **OWN)
        S.box((s * 1.03, 1.70, 4.27), (0.10, 0.15, 0.018), "lorry", tag="steel" if s > 0 else "pane", rot=(0, 12 * s, 0), dens=1.3, solid=False, **OWN)
    both(one)
    # --- back wall with its small window
    w = lambda y: half(y) - 0.13
    skin(S, [[(-w(y), y, 3.10), (0, y, 3.085), (w(y), y, 3.10)] for y in (2.02, 1.93, 1.40, 0.72)], (0, 0, -1), "body", 0.9, part="post")
    skin(S, [[(-w(y), y, 3.13), (w(y), y, 3.13)] for y in (2.02, 1.40, 0.72)], (0, 0, 1), "trim", 0.8)
    skin(S, [[(-0.28, y, 3.078), (0.28, y, 3.078)] for y in (1.84, 1.52)], (0, 0, -1), "pane", 0.8)
    skin(S, [[(-0.28, y, 3.136), (0.28, y, 3.136)] for y in (1.84, 1.52)], (0, 0, 1), "pane", 0.9)
    # --- roof
    rows = []
    for z, k, t in ((3.10, 0.0, 0.13), (3.15, 0.55, 0.055), (3.28, 0.90, 0.0), (3.62, 1.0, 0.0), (3.94, 0.85, 0.0), (4.08, 0.25, 0.0)):
        f = (0.73 - t) / 0.73
        rows.append([A(x * f, 2.02 + (y - 2.02) * k - (0.004 if z > 4 else 0), z) for x, y in ((-0.73, 2.02), (-0.66, 2.085), (-0.38, 2.135), (0, 2.15), (0.38, 2.135), (0.66, 2.085), (0.73, 2.02))])
    skin(S, rows, (0, 1, 0), "body", part="roof")
    skin(S, [[(-0.68, 1.99, z), (0, 2.08, z), (0.68, 1.99, z)] for z in (3.12, 4.05)], (0, -1, 0), "trim", 0.8)
    # --- windscreen: two flat panes in a slight V
    front = lambda x, y: A(x, y, brow(y) + 0.07 * (1 - abs(x) / half(y)))
    for a, b in ((2.02, 1.93), (1.46, 1.30)):
        skin(S, [[front(u * half(y), y) for u in (-1, 0, 1)] for y in (a, b)], (0, 0, 1), "body", part="post")
        skin(S, [[front(u * half(y), y) - A(0, 0, 0.03) for u in (-1, 0, 1)] for y in (a, b)], (0, 0, -1), "trim", 0.8)
    for x0, x1 in ((-1, -0.92), (-0.035, 0.035), (0.92, 1)):
        q = [[front(u * half(y), y) for u in (x0, x1)] for y in (1.93, 1.46)]
        skin(S, q, (0, 0, 1), "body", part="post")
        skin(S, np.array(q) - A(0, 0, 0.03), (0, 0, -1), "trim", 0.8)
    for x0, x1 in ((-0.92, -0.035), (0.035, 0.92)):
        q = np.array([[front(u * half(y), y) for u in (x0, x1)] for y in (1.93, 1.46)]) - A(0, 0, 0.015)
        if x0 > 0:
            skin(S, q, (0, 0, 1), "trim", 1.4, layer="cut", decal=paint.shards(781, 0.05))
        else:
            skin(S, q, (0, 0, 1), "pane")
            skin(S, q, (0, 0, -1), "pane", 0.8)
    both(lambda s: skin(S, [[(s * x, y, 4.28) for x in (0.50, 0.84)] for y in (1.34, 0.72)], (0, 0, 1), "body", part="post"))
    inside(S)


def inside(S):
    box = lambda c, s, tag, **o: S.box(c, s, "lorry", tag=tag, **{**dict(dens=0.95, solid=False), **OWN, **o})
    skin(S, [[(-0.80, 0.80, z), (0.80, 0.80, z)] for z in (3.12, 4.27)], (0, 1, 0), "dark", 0.7)
    skin(S, [[(-0.80, 1.40, 4.24), (0.80, 1.40, 4.24)], [(-0.80, 0.80, 4.22), (0.80, 0.80, 4.22)]], (0, 0, -1), "dark", 0.7)
    box((0, 1.27, 4.17), (1.60, 0.24, 0.16), "dash", skip="+z-x+x", dens=1.2)
    for a, b, lean in ((-0.72, -0.02, 11), (0.02, 0.72, 8)):       # two cushions and two backs, all sagged
        box(((a + b) / 2, 1.05, 3.47), (b - a, 0.16, 0.50), "seat", rot=(3, 0, 1.5), skip="-y-z")
        box(((a + b) / 2, 1.36, 3.235), (b - a - 0.02, 0.50, 0.11), "seat", rot=(-lean, 0, 0), skip="-y-z")
    box((0, 0.89, 3.42), (1.50, 0.18, 0.44), "dark", skip="-y-z-x+x", dens=0.8)
    # --- steering wheel, its column, the gear stick
    c, B = A(0.38, 1.44, 3.92), turn(-52)
    S.tube([c + B @ A(0.20 * np.cos(t), 0.20 * np.sin(t), 0) for t in np.linspace(0, 2 * np.pi, 12)[:-1]], 0.014, 3, "lorry", tag="steel", lost=-0.1, closed=True, solid=False, **OWN)
    for t in (90, 210, 330):
        t = np.radians(t)
        S.tube([c + B @ A(0, 0, 0.02), c + B @ A(0.195 * np.cos(t), 0.195 * np.sin(t), 0)], 0.008, 3, "lorry", tag="steel", caps=False, solid=False, **OWN)
    S.tube([c + B @ A(0, 0, 0.02), c + B @ A(0, 0, -0.03) + A(0, -0.55, 0.30)], 0.020, 5, "lorry", tag="steel", solid=False, **OWN)
    S.tube([(0.03, 0.80, 3.95), (0.02, 1.16, 3.84), (0.02, 1.20, 3.82)], [0.010, 0.010, 0.022], 4, "lorry", tag="steel", solid=False, **OWN)
    # --- an inspection lamp somebody hung from the roof: the bulb itself is drawn by the game, here are its cord, grip and cage
    x, y, z = LAMP
    S.tube([(x + 0.25, 2.03, z - 0.25), (x + 0.10, 2.02, z - 0.08), (x, 1.99, z), (x, y + 0.13, z)], 0.007, 3, "lorry", tag="wheel", mid=dict(c=(x, y, z), w=(0, 1, 0)), caps=False, solid=False, **OWN)
    S.tube([(x, y + 0.14, z), (x, y + 0.045, z)], [0.016, 0.024], 6, "lorry", tag="steel", solid=False, **OWN)
    for i in range(4):
        t = np.pi / 2 * i + 0.4
        u = A(np.cos(t), 0, np.sin(t))
        S.tube([A(x, y + 0.05, z) + u * 0.024, A(x, y + 0.02, z) + u * 0.046, A(x, y - 0.06, z) + u * 0.040, A(x, y - 0.085, z)], 0.0045, 3, "lorry", tag="steel", caps=False, solid=False, **OWN)


LAMP = (0.34, 1.72, 3.66)                                          # where the bulb hangs (on the leaning body): see "bulb" in garage_inside.json


# ================================================================ bonnet, fenders, what is under them

def nose(S):
    cross = ((1, 0), (1, 0.55), (0.93, 0.82), (0.68, 0.955), (0, 1), (-0.68, 0.955), (-0.93, 0.82), (-1, 0.55), (-1, 0))
    secs = ((4.27, 0.60, 1.44), (4.62, 0.565, 1.43), (5.00, 0.51, 1.40), (5.24, 0.46, 1.36), (5.37, 0.42, 1.29), (5.43, 0.37, 1.19))
    skin(S, [[A(fx * w, 0.88 + (h - 0.88) * fy, z) for fx, fy in cross] for z, w, h in secs], (0, 1, 0), "body", 1.5, part="bonnet")
    top = [A(fx * 0.37, 0.88 + 0.31 * fy, 5.43) for fx, fy in cross]
    skin(S, [top, [q * A(1, 0, 1) + A(0, 0.56, 0) for q in top]], (0, 0, 1), "grille", 1.9)
    for i, y in enumerate((0.66, 0.74, 0.82, 0.90, 0.98, 1.06)):   # the bars of the grille, one of them hanging
        if i != 4:
            S.box((0, y - 0.01 * (i == 2), 5.447), (0.63, 0.028, 0.030), "lorry", tag="body", rot=(0, 0, 3.2 if i == 2 else 0), skip="-z-x+x", dens=1.3, solid=False, **OWN)
    S.box((0, 0.84, 5.452), (0.030, 0.52, 0.030), "lorry", tag="body", skip="-z-y", dens=1.3, solid=False, **OWN)
    arc = [(5.53, 0.60), (5.525, 0.80), (5.42, 0.99), (5.18, 1.10), (4.84, 1.125), (4.52, 1.06), (4.28, 0.90), (4.12, 0.69), (4.02, 0.545)]
    c = A(4.80, 0.50)

    def one(s):
        def row(x, d):
            out = []
            for q in arc:
                n = (A(*q) - c) / np.linalg.norm(A(*q) - c)
                p = A(*q) - n * d
                out.append(A(s * x, p[1], p[0]))
            return out
        rows = [(0.36, -0.02), (0.70, -0.025), (0.92, 0.0), (1.02, 0.04), (1.05, 0.10), (1.05, 0.17)]
        up = (s * 0.5, 1, 0.1)
        skin(S, [row(*q) for q in rows], up, "body", 1.5, part="fender")
        skin(S, [row(x, d + 0.02) for x, d in (rows[0], rows[2], rows[5])], (-s * 0.5, -1, -0.1), "dark", 0.7)
        skin(S, [[(s * 0.40, y, z) for z in (5.42, 4.28)] for y in (1.02, 0.52)], (s, 0, 0), "dark", 0.7)
        # headlamps: one blind, one gone
        ok = s > 0
        mid = (s * 0.72, 0.93, 5.52)
        S.tube([(mid[0], mid[1], 5.38), (mid[0], mid[1], 5.54), (mid[0], mid[1], 5.565 if ok else 5.545)], [0.085, 0.125, 0.112], 10, "lorry", tag="lamp", ok=ok, mid=mid, dens=1.8, solid=False, **OWN)
    both(one)
    for x, w, a in ((-0.475, 0.97, 0.0), (0.475, 0.98, -4.5)):     # the bumper, its driver's half pushed in
        B = turn(0, -a, 0)
        S.box(A(0, 0.56, 5.655) + B @ A(x, 0, 0) + A(0, 0, -0.01), (w, 0.16, 0.05), "lorry", tag="steel", rot=(0, -a, 0), lost=0.22, dens=1.5, **OWN)
    for s in (-1, 1):
        S.box((s * 0.42, 0.60, 5.53), (0.08, 0.10, 0.22), "lorry", tag="steel", skip="-z+z", solid=False, **OWN)


def chassis(S):
    box = lambda c, s, tag="steel", **o: S.box(c, s, "lorry", tag=tag, **{**dict(dens=0.9), **OWN, **o})
    for s in (-1, 1):
        box((s * 0.42, 0.66, 2.80), (0.08, 0.16, 5.40), skip="-z+z", dens=0.8)
        box((s * 0.55, 0.53, REAR), (0.07, 0.10, 1.15), rot=(0, 0, 0), dens=0.8)     # springs
        box((s * 0.55, 0.50, FRONT), (0.06, 0.07, 1.00), dens=0.8)
    for z in (0.12, 2.2, 3.0):
        box((0, 0.66, z), (0.80, 0.12, 0.08), skip="-x+x")
    S.tube([(0, 0.62, 4.20), (0, 0.60, 3.0), (0, 0.48, 1.55)], 0.035, 5, "lorry", tag="steel", caps=False, **OWN)
    S.tube([(-0.62, 0.50, 2.52), (-0.62, 0.50, 3.02)], 0.17, 8, "lorry", tag="steel", lost=0.22, **OWN)      # the tank
    box((0, 0.80, 3.60), (1.56, 0.04, 1.0), "dark", skip="+y", dens=0.6)


def bed(S):
    wood = lambda c, s, **o: S.box(c, s, "wood", **{**dict(dens=0.95, tone="grey", j=0.004, dust=0.8, damp=0.5), **o})
    old = ("PAINT_GREEN_FADED", "OIL_GREEN_DARK")
    for z in (0.25, 0.95, 1.65, 2.35, 2.88):
        wood((0, 0.90, z), (2.10, 0.10, 0.09), tone="dark", skip="+y", dens=0.8)
    for s in (-1, 1):
        wood((s * 0.42, 0.79, 1.5), (0.09, 0.12, 2.9), tone="dark", skip="+y", dens=0.8)
    for i, x in enumerate((-0.825, -0.275, 0.275, 0.825)):
        wood((x, 0.975, 1.49), (0.543, 0.045, 2.92), skip="" if i in (0, 3) else "-x+x", dens=0.8, seed=i)
    r = np.random.default_rng(5)
    for i, y in enumerate((1.085, 1.26, 1.435)):
        for s in (-1, 1):
            if s > 0 and i == 2:                                   # the top board of the driver's side has broken off, a stump is left
                wood((1.10, y - 0.01, 2.50), (0.035, 0.160, 0.90), paint=old, peel=0.45, rot=(1.2, 0, 0))
                continue
            wood((s * 1.10, y, 1.49), (0.035, 0.166, 2.94), paint=None if (s, i) == (1, 1) else old, peel=0.36 - 0.08 * i,      # one board was replaced and never painted
                  rot=(r.normal(0, 0.25), 0, r.normal(0, 1.0)))
        wood((0, y, 0.03), (2.16, 0.166, 0.035), paint=old, peel=0.42, rot=(0, 0, r.normal(0, 0.5)))
    for i, y in enumerate((1.085, 1.26, 1.435, 1.61)):
        wood((0, y, 2.97), (2.16, 0.168, 0.035), paint=old, peel=0.30, rot=(0, 0, r.normal(0, 0.3)))
    for s in (-1, 1):                                              # steel straps and hooks
        for z in (0.30, 1.49, 2.62):
            S.box((s * 1.124, 1.20, z), (0.012, 0.62, 0.055), "lorry", tag="steel", lost=0.25, skip="-x" if s > 0 else "+x", dens=1.1, solid=False, **OWN)
        S.box((s * 0.88, 0.80, 0.03), (0.15, 0.10, 0.05), "lorry", tag="steel", lost=0.2, dens=1.4, solid=False, **OWN)
    for s, z in ((-1, 2.94), (1, 2.94)):
        S.box((s * 0.80, 1.36, z), (0.05, 0.72, 0.03), "lorry", tag="steel", lost=0.22, skip="-y", solid=False, **OWN)


# ================================================================ wheels

def wheel(S, c, w, out, wide=0.20, n=12, flat=0.0, dens=1.3, back=False):
    """A tyre on its rim; w = its axis, outwards. flat: how much of it has gone down (c is then that much lower, and its foot bulges)."""
    c, w = A(*c), kit.unit(A(*w))
    o = dict(tag="wheel", mid=dict(c=tuple(c), w=tuple(w)), **OWN)
    first = len(S.charts)
    h = wide / 2
    S.tube([c + w * d for d in (h, h * 0.96, h * 0.72, -h * 0.72, -h)], [0.262, 0.385, R, R, 0.30], n, "lorry", caps=False, dens=dens, **o)
    rim = len(S.charts)
    if out or back:
        S.tube([c + w * d for d in (-h * 0.5, h - 0.014)], [0.268, 0.268], n, "lorry", dens=dens, solid=False, **o)
        S.charts[rim:] = [ch for ch in S.charts[rim:] if ch.face == "cap1" or (back and ch.face == "cap0")]       # the discs only
    if out:
        S.tube([c + w * d for d in (h - 0.02, h + 0.045)], [0.085, 0.055], 6, "lorry", tag="steel", lost=0.2, dens=dens, solid=False, **OWN)
    if flat:
        for ch in S.charts[first:first + 1]:
            p = ch.pts
            squash = np.clip((0.16 - p[..., 1]) / 0.20, 0, 1)
            p[..., 0] += np.sign(p[..., 0] - c[0]) * squash * 0.040
            p[..., 1] = np.maximum(p[..., 1], 0.004)


def wheels(S):
    down = 0.055
    S.tube([(-0.72, R, FRONT), (0.72, R - 0.03, FRONT)], 0.045, 5, "lorry", tag="steel", solid=False, **OWN)
    S.tube([(-0.72, R, REAR), (0.60, R - 0.01, REAR)], 0.065, 6, "lorry", tag="steel", solid=False, **OWN)
    S.lathe((0, R - 0.02, REAR - 0.17), [(0.08, 0), (0.19, 0.10), (0.19, 0.22), (0.08, 0.34)], 8, "lorry", axis=(0, 0, 1), tag="steel", **OWN)
    wheel(S, (0.83, R - down, FRONT), (1, 0, 0), True, flat=down, back=True)
    wheel(S, (-0.83, R, FRONT), (-1, 0, 0), True)
    wheel(S, (-0.94, R, REAR), (-1, 0, 0), True)
    wheel(S, (-0.70, R, REAR), (-1, 0, 0), False, n=8, dens=0.8)
    # --- both rear wheels of the driver's side are off: a bare drum over a crib of sleepers
    y = R - 0.01
    S.tube([(x, y, REAR) for x in (0.56, 0.74, 0.755)], [0.205, 0.205, 0.19], 12, "lorry", tag="steel", lost=0.26, dens=1.5, **OWN)
    S.tube([(0.75, y, REAR), (0.85, y, REAR), (0.86, y, REAR)], [0.075, 0.07, 0.05], 6, "lorry", tag="steel", lost=0.1, dens=1.5, solid=False, **OWN)
    for i in range(5):
        t = 2 * np.pi * i / 5 + 0.3
        q = A(0.75, y + 0.125 * np.sin(t), REAR + 0.125 * np.cos(t))
        S.tube([q, q + A(0.035, 0, 0)], 0.012, 3, "lorry", tag="steel", lost=0.1, dens=1.2, solid=False, **OWN)
    log = lambda c, s, a: S.box(c, s, "wood", tone="dark", rot=(0, a, 0), j=0.008, dens=1.0, skip="")
    log((0.66, 0.056, REAR - 0.20), (0.56, 0.112, 0.15), 3)
    log((0.66, 0.056, REAR + 0.20), (0.58, 0.112, 0.16), -4)
    log((0.58, 0.168, REAR + 0.01), (0.17, 0.112, 0.60), 5)
    log((0.50, 0.300, REAR), (0.16, 0.150, 0.34), -3)
    # --- one of them lies beside it, half on a board
    S.box((1.26, 0.03, REAR - 0.30), (0.50, 0.055, 0.14), "wood", tone="grey", rot=(0, 24, 0), j=0.004, dens=1.0)
    wheel(S, (1.42, 0.135, REAR + 0.02), (0.05, 0.985, 0.13), False, wide=0.19, n=12, back=True)


def lorry(S):
    S.frame(**LEAN)
    for f in (cab, nose, chassis, bed):
        f(S)
    S.frame()
    wheels(S)


# ================================================================ walls and floor

def lining(S):
    e, top = 0.012, paint.TOP
    X, Z0, Z1 = 3.6, 92.96 - 102.78, 112.6 - 102.78
    def q(side, a, b, y0=0.0, y1=top):
        """From a to b as one reads it from inside the hall."""
        p = {"E": lambda t, y: (X - e, y, t), "W": lambda t, y: (-X + e, y, t), "S": lambda t, y: (t, y, Z0 + e), "N": lambda t, y: (t, y, Z1 - e)}[side]
        S.quad(p(a, y1), p(b, y1), p(b, y0), p(a, y0), "garage_wall", hard="", side=side, dens=0.62, **OWN)
    q("E", Z0, Z1)
    q("N", X, -X)
    gaps = [(x - 21.5 - 0.55, x - 21.5 + 0.55) for x in (19.2, 24.0)]
    for a, b in zip([-X] + [g[1] for g in gaps], [g[0] for g in gaps] + [X]):
        q("S", a, b)
    for a, b in gaps:
        q("S", a, b, 2.1)
    gaps = [(z - 102.78 - 1.9, z - 102.78 + 1.9) for z in (95.3, 100.4, 105.5, 110.6)]
    for a, b in zip([Z0] + [g[1] for g in gaps], [g[0] for g in gaps] + [Z1]):
        q("W", b, a)
    for a, b in gaps:
        q("W", b, a, 3.5)


def stains(S):
    oil, old = ["TAR", "GUARD_BOOTS", "SOOT", "WOOD_DARK"], ["MUD", "CINDER", "WOOD_DARK", "DIRT"]
    for i, (x, z, w, d, names, reach) in enumerate((
            (19.35, 100.35, 2.0, 1.5, oil, 0.74), (21.2, 100.5, 1.5, 1.0, old, 0.70), (22.4, 101.9, 1.2, 1.1, oil, 0.70), (24.25, 101.4, 0.7, 1.2, old, 0.66),
            (19.0, 102.6, 1.7, 1.2, old, 0.62), (20.9, 103.2, 0.9, 0.8, oil, 0.66))):
        x, z, y = x - 21.5, z - 102.78, 0.003 + 0.001 * i
        S.quad((x - w / 2, y, z - d / 2), (x + w / 2, y, z - d / 2), (x + w / 2, y, z + d / 2), (x - w / 2, y, z + d / 2), "garage_plain", layer="cut", hard="", dens=0.62, decal=paint.stain(names, 801 + 10 * i, reach), **OWN)


def garage_in(S):
    for name, make in (("lorry", lorry), ("garage_lining", lining), ("garage_stains", stains)):
        S.piece(name)
        S.frame()
        make(S)
        if not any(q[3] == name for q in S.solids):                # the bake asks every piece what shades it; a flat one shades nothing
            S.solids.append((A(0, 50, 0), np.eye(3), A(0.01, 0.01, 0.01), name))
