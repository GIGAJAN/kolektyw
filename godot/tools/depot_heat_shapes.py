"""The heating of depot 6's annex (#945), baked by bake_depot_props.py: an upright ELECTRIC boiler (no burner, no flue) with its
three drops, and the pipe run along the outer wall of a room. Placed by scripts/depot6/depot6_annex_props.gd.

Sizes and heights come from data/depot6/halls/warsztaty/buildings.json "ANNEX" -> "heat", the same numbers the game reads, so
bake again after changing them. Origin: on the wall behind (z 0), y 0 = floor top, +z into the room, so +x = WEST on the map.
A boiler has x 0 in its middle; a run has x 0 at the inner face of the room's EAST wall. No pipe ends in the air: drops start
inside the run's pipes and end inside the boiler, runs end `intoWall` inside the walls, the cable's conduit in the ceiling.
Next boilers: a line in BOILERS and one in the data. Next rooms: a line in the data's "runs". Paint: depot_heat_paint.py.
"""
import json, os
import numpy as np
import cellar_props_kit as kit
from cellar_props_kit import MATS, turn, unit
from cellar_props_shapes import gauge
import depot_heat_paint as paint

A = lambda *v: np.array(v, float)
DATA = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "data", "depot6", "halls", "warsztaty", "buildings.json")
MATS.update(boiler_jacket=paint.jacket, boiler_ring=paint.ring, heat_steel=paint.steel, boiler_box=paint.box, boiler_plate=paint.plate, boiler_plinth=paint.plinth, wall_sleeve=paint.sleeve)

BOILERS = {"boiler_a": dict(seed=11, number="К1", needle=-40, lid=(0, 2.5, 1.4))}
R, TOP, SIDES = 0.63, 2.0, 12                                      # jacket radius, height of the bolted joint
FRONT_X, FRONT_Z = 0.50, 1.26                                      # the drops with valves stand in front, either side


def ring_at(S, c, axis, r, w, mat="heat_steel", n=8, **k):
    ax = unit(A(*axis))
    S.tube([A(*c) - ax * w / 2, A(*c) + ax * w / 2], r, n, mat, solid=False, **k)


def valve(S, x, y, z, r, wheel, tilt, tones):
    """A flanged gate valve in an upright pipe with a hand wheel towards the room; it sticks out 0.14 m."""
    S.lathe((x, y + 0.13, z), [(r + 0.022, 0), (r + 0.020, 0.040), (r + 0.004, 0.055), (r + 0.018, 0.13), (r + 0.004, 0.205), (r + 0.020, 0.220), (r + 0.022, 0.26)], 6,
            "heat_steel", axis=(0, -1, 0), tones=paint.GREY, lost=0.10, dens=1.6, joints=[(x, y - 0.13, z)])
    S.tube([(x, y, z + r - 0.01), (x, y, z + 0.085), (x, y, z + 0.135)], [0.030, 0.026, 0.011], 5, "heat_steel", solid=False, dens=1.8, tones=paint.GREY, lost=0.12)
    S.frame((x, y, z + 0.125), tilt)
    S.tube([(wheel * np.cos(a), wheel * np.sin(a), 0) for a in np.arange(8) * 2 * np.pi / 8], 0.0135, 3, "heat_steel", closed=True, tones=tones, grip=0.40, dens=2.2)
    for a in (25, 115):
        S.box((0, 0, 0), (wheel * 2, 0.016, 0.011), "heat_steel", rot=(0, 0, a), skip="-x+x", solid=False, tones=tones, lost=0.05, dens=2.2)
    S.frame()


def elbow(p, q, s, r=0.10):
    """A pipe turning at q on its way from p to s: a cut corner, as low-poly as the rest."""
    p, q, s = A(*p), A(*q), A(*s)
    return [q + unit(p - q) * r, q + unit(s - q) * r]


def bent(pts, r=0.10):
    out = [A(*pts[0])]
    for p, q, s in zip(pts, pts[1:], pts[2:]):
        out += elbow(p, q, s, r)
    return out + [A(*pts[-1])]


def boiler(S, name, h, zc, zp, seed, number, needle, lid):
    """h = heights of the three wall pipes over the floor, zc = middle of the boiler, zp = of the pipes, both from the wall."""
    S.piece(name)
    front = zc + R
    weeps = [((0.42, zc + 0.44), 0.17), ((-0.40, zc + 0.44), 0.10)] + [((sx * 0.36, zc + sz * 0.36), 0.085) for sx in (-1, 1) for sz in (-1, 1)]
    S.box((0, 0.04, 0.77), (1.2, 0.08, 1.22), "boiler_plinth", j=0.012, skip="-y", wet=weeps, dens=1.2, damp=0.5)
    for sx in (-1, 1):
        for sz in (-1, 1):
            S.box((sx * 0.36, 0.25, zc + sz * 0.36), (0.075, 0.36, 0.075), "heat_steel", rot=(S.rng.normal(0, 1), 45, S.rng.normal(0, 1)), skip="-y+y", tones=paint.GREEN, lost=0.22, damp=1.2)
    prof = [(0.03, 2.40), (0.24, 2.375), (0.44, 2.28), (0.575, 2.14), (R, TOP), (R, 0.42), (0.56, 0.32), (0.28, 0.25)]
    S.tube([(0, y, zc) for _, y in prof], [r for r, _ in prof], SIDES, "boiler_jacket", caps=False, solid=False, dens=1.55, at=zc, seed=seed, number=number, dust=0.3)
    for a in (0, 30, 60):                                          # the dark corners round it: a tube's own box would swallow the drops
        S.solids.append((A(0, 1.17, zc), turn(0, a, 0), A(R * 0.66, 0.82, R * 0.66), name))
    S.tube([(0, TOP + 0.028, zc), (0, TOP + 0.028, zc), (0, TOP - 0.028, zc), (0, TOP - 0.028, zc)], [R - 0.03, R + 0.022, R + 0.022, R - 0.01], SIDES, "boiler_ring", caps=False, solid=False, dens=1.8, at=zc, bolts=24, rr=R - 0.002)
    for s in (-1, 1):                                              # lifting eyes
        S.box((s * 0.40, 2.335, zc - 0.10), (0.012, 0.13, 0.09), "heat_steel", rot=(0, 0, -s * 4), taper=A(1, 0.5), skip="-y", solid=False, tones=paint.GREEN, lost=0.12)

    # --- the hatch with the heating elements, the terminal box, the plate, the gauge
    y = 0.62
    S.tube([(0, y, front - 0.16), (0, y, front + 0.02)], 0.20, 12, "heat_steel", caps=False, dens=1.4, tones=paint.GREEN, lost=0.16)
    S.tube([(0, y, front + 0.012), (0, y, front + 0.045)], 0.255, 12, "boiler_ring", dens=2.0, at=zc, axis="z", mid=(0, y), bolts=12, rr=0.222, size=0.0145, chips=0.05)
    S.box((-0.02, y + 0.01, front + 0.062), (0.17, 0.13, 0.05), "boiler_box", rot=(0, 0, -3), skip="-z", dens=2.0)
    bx, by, bz = -0.06, 1.32, front + 0.020
    S.box((bx, by, bz), (0.36, 0.44, 0.115), "boiler_box", rot=(0, 0, 0.6), skip="-z+z", dens=2.0)
    S.box((bx + 0.002, by - 0.002, bz + 0.064), (0.372, 0.452, 0.014), "boiler_box", rot=lid, skip="-z", lid=True, dens=2.3, solid=False)
    S.box((0.02, 1.80, front - 0.004), (0.26, 0.15, 0.022), "boiler_plate", rot=(0, 0, -1.6), skip="-z", dens=2.8, solid=False)
    gx = 0.265
    S.tube([(gx, 1.44, front - 0.10), (gx, 1.44, front + 0.012), (gx, 1.47, front + 0.030), (gx, 1.56, front + 0.030)], 0.012, 5, "heat_steel", caps=False, solid=False, dens=1.8, tones=paint.GREY, lost=0.1)
    gauge(S, (gx, 1.625, front + 0.030), needle, 0.075, tilt=(-3, 5, 6), cracked=True)

    # --- cable: from the box over the shoulder to the wall, up behind the pipes and into the ceiling; a tail to the elements
    ceiling = max(h.values()) + 0.45
    S.tube([(-0.10, by - 0.20, bz + 0.01), (-0.115, by - 0.29, bz + 0.035), (-0.09, y + 0.16, front + 0.06), (-0.05, y + 0.06, front + 0.06)], 0.017, 5, "heat_steel", caps=False, solid=False, dens=1.8)
    cx = -0.20
    S.tube(bent([(cx, by + 0.18, front + 0.035), (cx, TOP + 0.10, front + 0.035), (cx - 0.02, 2.55, zc + 0.10), (cx - 0.03, 2.66, 0.035), (cx - 0.03, ceiling, 0.035)], 0.09), 0.019, 5, "heat_steel", caps=False, solid=False, dens=1.4, tones=paint.GREY, lost=0.16)
    ring_at(S, (cx, by + 0.245, front + 0.035), (0, 1, 0), 0.030, 0.045, n=6, tones=paint.GREY, lost=0.1, dens=2)
    for yy in (3.05, 4.05):
        S.box((cx - 0.03, yy, 0.030), (0.10, 0.028, 0.058), "heat_steel", skip="-z", solid=False)

    # --- the drops. Hot water leaves by the top; the cooled water and the cold water come in from the front corners.
    s, b, w = h["supply"], h["return"], h["water"]
    path = bent([(0, s, zp), (0, s, 0.47), (0, 3.32, 0.47), (0, 3.18, zc), (0, 2.33, zc)], 0.11)
    S.tube(path, 0.045, 6, "heat_steel", caps=False, lost=0.05, joints=[(0, 2.42, zc)])
    lagged_bit(S, (0, s - 0.13, 0.47), (0, 3.47, 0.47), 0.077)
    valve(S, 0, 2.70, zc, 0.052, 0.095, (3, 6, 12), paint.OXIDE)
    ring_at(S, (0, 2.405, zc), (0, 1, 0), 0.115, 0.035, n=10, tones=paint.GREEN, lost=0.18, dens=1.6)

    fx, fz = FRONT_X, FRONT_Z
    path = bent([(fx, b, zp), (fx, b, 0.42), (fx, 2.79, 0.42), (fx, 2.76, fz), (fx, 0.47, fz), (0.27, 0.45, zc + 0.27)], 0.11)
    S.tube(path, 0.042, 6, "heat_steel", caps=False, lost=0.05, joints=[(fx, 1.52, fz)])
    lagged_bit(S, (fx, b - 0.13, 0.42), (fx, 4.05, 0.42), 0.074)
    lagged_bit(S, (fx, 3.72, 0.42), (fx, 2.94, 0.42), 0.072)
    lagged_bit(S, (fx, 2.785, 0.58), (fx, 2.765, 1.10), 0.072)
    lagged_bit(S, (fx, 2.60, fz), (fx, 1.98, fz), 0.070)
    valve(S, fx, 1.65, fz, 0.046, 0.088, (-3, -5, 31), paint.OXIDE)

    path = bent([(-fx, w, zp), (-fx, w, 0.36), (-fx, 2.70, 0.36), (-fx, 2.68, fz), (-fx, 0.94, fz), (-0.27, 0.92, zc + 0.27)], 0.075)
    S.tube(path, 0.027, 6, "heat_steel", caps=False, tones=paint.BLUE, lost=0.06, joints=[(-fx, 1.35, fz)])
    valve(S, -fx, 1.50, fz, 0.034, 0.070, (2, 7, 50), paint.BLUE)
    for sx, yy, q in ((1, 0.455, 0.085), (-1, 0.93, 0.060)):           # where they go into the vessel
        d = unit(A(sx, 0, 1))
        ring_at(S, A(0, yy, zc) + d * (R + 0.002), d, q, 0.045, tones=paint.GREEN, lost=0.24, dens=1.6)
    for sx, yy, q in ((1, 3.86, 0.42), (-1, 3.60, 0.36)):   # held to the wall
        S.box((sx * fx, yy, q / 2), (0.030, 0.030, q), "heat_steel", skip="-z+z", solid=False)
        ring_at(S, (sx * fx, yy, q), (0, 1, 0), 0.052 if sx > 0 else 0.034, 0.030, n=5, dens=1.4)


def lagged_bit(S, a, b, r, torn=None, arrow=None, sides=6):
    """One wrapped length: fat and thin by turns, its ends tied down. arrow = the fitter's mark for the flow, a palette name."""
    a, b = A(*a), A(*b)
    L = np.linalg.norm(b - a)
    n = max(1, int(L / 0.95))
    ts = [0.0, 0.05 / L] + [(i + S.rng.uniform(0.35, 0.65)) / n for i in range(n)] + [1 - 0.05 / L, 1.0]
    rr = [r * 0.80] + [r * S.rng.uniform(0.92, 1.0) for _ in range(n + 2)] + [r * 0.78]

    def mark(c, rgb):
        if arrow and c.face == "skin":
            u, v = c.w * 0.30, c.h * 0.5
            m = c.strokes([[(u, v - 0.2), (u, v + 0.2)], [(u - 0.04, v + 0.12), (u, v + 0.21), (u + 0.04, v + 0.12)]], 0.022)
            rgb = kit.mix(rgb, arrow, m * (0.7 * c.n((0.02, 0.09, 0.02), 7) + 0.3 * c.fine < 0.6) * 0.9)
        return rgb
    S.tube([a + (b - a) * t for t in ts], rr, sides, "lagging", torn=torn or S.rng.uniform(0.18, 0.5), capmat=("stuff", dict(names="SOOT WOOL_DARK WOOL STRAW", grit=0.5)),
           bump=0.004, dust=0.6, decal=mark)


def run(S, name, length, h, r, zp, into, brackets):
    """Three pipes along a room's outer wall, through both its side walls. The wrap is whole here and torn there."""
    S.piece(name)
    a, b = -into, length + into
    for key, cuts in (("supply", (0.31, 0.62)), ("return", (0.17, 0.48, 0.80))):
        y, L = h[key], b - a
        cuts = [c * L for c in cuts]
        edges = [0.0] + cuts + [L]
        gaps = [S.rng.uniform(0.10, 0.30) for _ in cuts] + [0.0]
        spans = [(edges[i] + (0.0 if i == 0 else gaps[i - 1]), edges[i + 1]) for i in range(len(edges) - 1)]
        for i, (p, q) in enumerate(spans):
            lagged_bit(S, (a + p, y, zp), (a + q, y, zp), r[key], S.rng.uniform(0.25, 0.55), ("OXIDE_RED" if key == "supply" else "GUARD_OLD_COAT") if i == 1 else None, sides=7)
        for i, c in enumerate(cuts):                               # the bare pipe between two wraps, and its joint
            S.tube([(a + c - 0.06, y, zp), (a + c + gaps[i] + 0.06, y, zp)], r[key] * 0.6, 7, "heat_steel", caps=False, solid=False)
            ring_at(S, (a + c + gaps[i] * 0.5, y, zp), (1, 0, 0), r[key] * 0.92, 0.055, n=7, lost=0.2, dens=1.5)
    # torn bandage hanging from the lagging
    for x, key, L in ((2.15, "supply", 0.20), (5.55, "return", 0.26), (7.95, "supply", 0.15)):
        if x < length:
            S.box((x, h[key] - r[key] - L / 2 + 0.015, zp + 0.055), (0.085, L, 0.004), "lagging", rot=(S.rng.uniform(-9, -3), S.rng.uniform(-20, 20), S.rng.uniform(-7, 7)), taper=A(1, 1), torn=0.2, solid=False)
    # cold water: bare painted pipe, hanging a little between its brackets
    xs = sorted([a, b] + [x for x in brackets])
    pts = []
    for p, q in zip(xs, xs[1:]):
        pts += [(p, h["water"], zp), ((p + q) / 2, h["water"] - 0.006 * (q - p), zp)]
    unions = [length * 0.24, length * 0.57, length * 0.86]
    S.tube(pts + [(b, h["water"], zp)], r["water"], 7, "heat_steel", caps=False, tones=paint.BLUE, lost=0.04, dust=0.5, joints=[(x, h["water"], zp) for x in unions])
    for x in unions:
        ring_at(S, (x, h["water"] - 0.004, zp), (1, 0, 0), r["water"] + 0.014, 0.09, n=6, tones=paint.BLUE, lost=0.2, dens=1.5)
    lo, hi = h["water"] - r["water"] - 0.12, h["supply"] + 0.10
    for x in brackets:
        S.box((x, (lo + hi) / 2, 0.012), (0.055, hi - lo, 0.022), "heat_steel", rot=(0, 0, S.rng.normal(0, 0.5)), skip="-z", dens=1.2)
        for key in h:
            y = h[key] - r[key] - 0.010
            S.box((x, y, (zp + r[key] + 0.05) / 2), (0.045, 0.020, zp + r[key] + 0.05), "heat_steel", rot=(S.rng.normal(0, 0.8), 0, 0), skip="-z", dens=1.2)
            q = r[key] + 0.006
            S.tube([(x, h[key] - q, zp + q * 0.95), (x, h[key] + q * 0.55, zp + q), (x, h[key] + q * 1.12, zp)], 0.009, 3, "heat_steel", caps=False, solid=False, dens=1.2)
    # a sleeve in each wall, set in a smear of cement
    for key in h:
        for x, d in ((0.0, 1), (length, -1)):
            q = r[key] + 0.024
            big = min(q + 0.040, zp - 0.005)
            S.tube([(x - d * 0.01, h[key], zp), (x + d * 0.012, h[key], zp), (x + d * 0.05, h[key], zp), (x + d * 0.05, h[key], zp)], [big, q + 0.004, q, r[key] * 0.8], 8,
                   "wall_sleeve", caps=False, solid=False, bump=0.008, dens=1.5, at=(h[key], zp), cement=q + 0.012)


def heat(S):
    d = json.load(open(DATA, encoding="utf8"))["ANNEX"]
    k = d["heat"]
    zp, zc = k["wallZ"] - k["pipeZ"], k["wallZ"] - k["boilerZ"]
    h = {n: k["pipeY"][n] - k["floor"] for n in ("supply", "return", "water")}
    for name, o in BOILERS.items():
        boiler(S, name, h, zc, zp, **o)
    for q in k["runs"]:
        x0, x1 = q["x"]
        run(S, q["piece"], x1 - x0, h, k["pipeR"], zp, k["intoWall"], [x1 - x for x in q["brackets"]])
