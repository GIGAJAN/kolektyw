"""The heating and the water of depot 6's annex (#945), baked by bake_depot_props.py: upright ELECTRIC boilers (no burner, no
flue) and the pipes along the outer wall of every room. Placed by scripts/depot6/depot6_annex_props.gd.

Sizes and heights come from data/depot6/halls/warsztaty/buildings.json "ANNEX" -> "heat", the same numbers the game reads, so
bake again after changing them. Origin: on the wall behind (z 0), y 0 = floor top, +z into the room, so +x = WEST on the map.
A boiler has x 0 in its middle; a run has x 0 at the inner face of the room's EAST wall. No pipe ends in the air, and NOTHING
touches the glass-block windows (test/depot6_annex_test.gd checks both): the mains hang over the windows, the boilers' header runs
under them, risers stand on the brick between. Next boilers: a line in BOILERS and one in the data. Next rooms: a line in the
data's "runs"; what else stands in a room: ROOMS, depot_heat_rooms.py. Paint: depot_heat_paint.py.
"""
import json, os
import numpy as np
import cellar_props_kit as kit
from cellar_props_kit import MATS, turn, unit
from cellar_props_shapes import gauge
import depot_heat_paint as paint

A = lambda *v: np.array(v, float)
DATA = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "data", "depot6", "halls", "warsztaty", "buildings.json")
MATS.update({n: paint.salted(f) for n, f in dict(boiler_jacket=paint.jacket, boiler_ring=paint.ring, heat_steel=paint.steel, boiler_box=paint.box, boiler_plate=paint.plate,
    boiler_plinth=paint.plinth, wall_sleeve=paint.sleeve, enamel=paint.enamel, motor=paint.motor, heat_lagging=MATS["lagging"]).items()})

# tear = where a sheet of the jacket tore open (angle of the lap, how much higher, width); dents = (angle, height, depth)
BOILERS = {"boiler_a": dict(seed=11, number="К1", needle=-40, lid=(0, 2.5, 1.4), tear=(1.72, 0.0, 0.36)),
           "boiler_b": dict(seed=23, number="К2", needle=-118, lid=(0, 0, 0.6), tear=None, dents=((0.52, 0.86, 0.045), (-1.05, 1.5, 0.03))),
           "boiler_c": dict(seed=37, number="К3", needle=12, lid=(1, 5.0, -2.2), tear=(-0.95, 0.12, 0.25), dents=((-0.52, 0.86, 0.05),))}
paint.SALT.update(boiler_b=1, boiler_c=2)                          # else all three would wear the very same stains
R, TOP, SIDES = 0.63, 2.0, 12                                      # jacket radius, height of the bolted joint
FRONT_X, FRONT_Z, SIDE_X = 0.50, 1.26, 0.76
CABLE_X, CABLE_Z = -0.20, 0.030                                   # return and water come down in front, either side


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


def dented(ch, zc, dents):
    """Knocks the jacket in: every corner near a dent goes towards the boiler's axis."""
    for a, y, depth in dents:
        x, z = ch.pts[..., 0], ch.pts[..., 2] - zc
        far = np.hypot(np.abs((np.arctan2(x, z) - a + np.pi) % (2 * np.pi) - np.pi) * R, ch.pts[..., 1] - y)
        k = 1 - depth * np.clip(1 - far / 0.30, 0, 1) / R
        ch.pts[..., 0], ch.pts[..., 2] = x * k, zc + z * k


def boiler(S, name, h, zh, zc, cable, seed, number, needle, lid, tear, dents=()):
    """h, zh = heights over the floor and distance from the wall of the header's three pipes, zc = of the boiler's middle,
    cable = height at which the conduit reaches the wall."""
    S.piece(name)
    front = zc + R
    weeps = [((0.42, zc + 0.44), 0.17), ((-0.40, zc + 0.44), 0.10)] + [((sx * 0.36, zc + sz * 0.36), 0.085) for sx in (-1, 1) for sz in (-1, 1)]
    S.box((0, 0.04, 0.77), (1.2, 0.08, 1.22), "boiler_plinth", j=0.012, skip="-y", wet=weeps, dens=1.2, damp=0.5)
    for sx in (-1, 1):
        for sz in (-1, 1):
            S.box((sx * 0.36, 0.25, zc + sz * 0.36), (0.075, 0.36, 0.075), "heat_steel", rot=(S.rng.normal(0, 1), 45, S.rng.normal(0, 1)), skip="-y+y", tones=paint.GREEN, lost=0.22, damp=1.2)
    prof = [(0.03, 2.40), (0.24, 2.375), (0.44, 2.28), (0.575, 2.14), (R, TOP)] + [(R, y) for y in sorted((q[1] for q in dents), reverse=True)] + [(R, 0.42), (0.56, 0.32), (0.28, 0.25)]
    S.tube([(0, y, zc) for _, y in prof], [r for r, _ in prof], SIDES, "boiler_jacket", caps=False, solid=False, dens=1.55, at=zc, seed=seed, number=number, tear=tear, dents=dents, dust=0.3)
    dented(S.charts[-1], zc, dents)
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

    # --- cable: from the box over the shoulder, down behind the header to the wall, where the room's conduit takes over; a tail to the elements
    S.tube([(-0.10, by - 0.20, bz + 0.01), (-0.115, by - 0.29, bz + 0.035), (-0.09, y + 0.16, front + 0.06), (-0.05, y + 0.06, front + 0.06)], 0.017, 5, "heat_steel", caps=False, solid=False, dens=1.8)
    cx = CABLE_X
    S.tube(bent([(cx, by + 0.18, front + 0.035), (cx, TOP + 0.10, front + 0.035), (cx, 2.46, zc + 0.10), (cx, 2.45, 0.42), (cx, 2.235, 0.222), (cx, cable, CABLE_Z), (cx - 0.12, cable, CABLE_Z)], 0.05), 0.016, 5,
           "heat_steel", caps=False, solid=False, dens=1.4, tones=paint.GREY, lost=0.16)
    ring_at(S, (cx, by + 0.245, front + 0.035), (0, 1, 0), 0.030, 0.045, n=6, tones=paint.GREY, lost=0.1, dens=2)

    # --- the connections. Hot water leaves by the side, high up, with its valve in reach; the old outlet on top is blanked off.
    ring_at(S, (0, 2.405, zc), (0, 1, 0), 0.115, 0.035, n=10, tones=paint.GREEN, lost=0.18, dens=1.6)
    s, b, w = h["supply"], h["return"], h["water"]
    sx = -SIDE_X
    S.tube(bent([(-0.50, 1.36, zc), (sx, 1.36, zc), (sx, s, zc), (sx, s, zh["supply"])], 0.09), 0.045, 6, "heat_steel", caps=False, lost=0.05, joints=[(sx, 1.53, zc)])
    ring_at(S, (-R + 0.008, 1.36, zc), (1, 0, 0), 0.088, 0.045, tones=paint.GREEN, lost=0.24, dens=1.6)
    valve(S, sx, 1.68, zc, 0.048, 0.090, (3, 6, 12), paint.OXIDE)
    lagged_bit(S, (sx, 1.90, zc), (sx, s - 0.10, zc), 0.066)
    lagged_bit(S, (sx, s, zc - 0.11), (sx, s, zh["supply"] + 0.10), 0.061)

    fx, fz = FRONT_X, FRONT_Z
    path = bent([(fx, b, zh["return"]), (fx, b, fz), (fx, 0.47, fz), (0.27, 0.45, zc + 0.27)], 0.11)
    S.tube(path, 0.042, 6, "heat_steel", caps=False, lost=0.05, joints=[(fx, 1.52, fz)])
    lagged_bit(S, (fx, b, zh["return"] + 0.10), (fx, b, fz - 0.13), 0.062)
    lagged_bit(S, (fx, b - 0.13, fz), (fx, 1.93, fz), 0.066)
    valve(S, fx, 1.65, fz, 0.046, 0.088, (-3, -5, 31), paint.OXIDE)

    path = bent([(-fx, w, zh["water"]), (-fx, w, fz), (-fx, 0.94, fz), (-0.27, 0.92, zc + 0.27)], 0.075)
    S.tube(path, 0.026, 6, "heat_steel", caps=False, tones=paint.BLUE, lost=0.06, joints=[(-fx, 1.35, fz)])
    valve(S, -fx, 1.50, fz, 0.034, 0.070, (2, 7, 50), paint.BLUE)
    for sx, yy, q in ((1, 0.455, 0.085), (-1, 0.93, 0.060)):           # where they go into the vessel
        d = unit(A(sx, 0, 1))
        ring_at(S, A(0, yy, zc) + d * (R + 0.002), d, q, 0.045, tones=paint.GREEN, lost=0.24, dens=1.6)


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
    S.tube([a + (b - a) * t for t in ts], rr, sides, "heat_lagging", torn=torn or S.rng.uniform(0.18, 0.5), capmat=("stuff", dict(names="SOOT WOOL_DARK WOOL STRAW", grit=0.5)),
           bump=0.004, dust=0.6, decal=mark)


def wrapped(S, a, b, y, z, r, arrow=None, cuts=None):
    """A lagged main from a to b along the wall: whole here, torn there, with a bare joint between two wraps."""
    L = b - a
    n = max(1, int(round(L / 3.4)))
    cuts = [c * L for c in (cuts if cuts is not None else [(i + S.rng.uniform(0.75, 1.2)) / n for i in range(n - 1)])]
    gaps = [S.rng.uniform(0.10, 0.30) for _ in cuts]
    starts, ends = [0.0] + [c + g for c, g in zip(cuts, gaps)], cuts + [L]
    for i, (p, q) in enumerate(zip(starts, ends)):
        lagged_bit(S, (a + p, y, z), (a + q, y, z), r, S.rng.uniform(0.25, 0.55), arrow if i == min(1, len(cuts)) else None, sides=7)
    for c, g in zip(cuts, gaps):
        S.tube([(a + c - 0.06, y, z), (a + c + g + 0.06, y, z)], r * 0.6, 7, "heat_steel", caps=False, solid=False)
        ring_at(S, (a + c + g * 0.5, y, z), (1, 0, 0), r * 0.92, 0.055, n=7, lost=0.2, dens=1.5)


def cold(S, a, b, y, z, r, brackets, unions):
    """Cold water: bare painted pipe, hanging a little between its brackets."""
    xs = sorted([a, b] + [x for x in brackets if a < x < b])
    pts = []
    for p, q in zip(xs, xs[1:]):
        pts += [(p, y, z), ((p + q) / 2, y - 0.006 * (q - p), z)]
    S.tube(pts + [(b, y, z)], r, 7, "heat_steel", caps=False, tones=paint.BLUE, lost=0.04, dust=0.5, joints=[(x, y, z) for x in unions])
    for x in unions:
        ring_at(S, (x, y - 0.004, z), (1, 0, 0), r + 0.014, 0.09, n=6, tones=paint.BLUE, lost=0.2, dens=1.5)


def bracket(S, x, pipes, lo, hi):
    """A flat bar on the wall with an arm and a strap for each pipe: pipes = (height, distance from the wall, radius)."""
    S.box((x, (lo + hi) / 2, 0.012), (0.055, hi - lo, 0.022), "heat_steel", rot=(0, 0, S.rng.normal(0, 0.5)), skip="-z", dens=1.2)
    for y, z, r in pipes:
        S.box((x, y - r - 0.010, (z + r + 0.05) / 2), (0.045, 0.020, z + r + 0.05), "heat_steel", rot=(S.rng.normal(0, 0.8), 0, 0), skip="-z", dens=1.2)
        q = r + 0.006
        S.tube([(x, y - q, z + q * 0.95), (x, y + q * 0.55, z + q), (x, y + q * 1.12, z)], 0.009, 3, "heat_steel", caps=False, solid=False, dens=1.2)


def sleeve(S, at, d, r, room):
    """Where a pipe leaves the room: a steel sleeve in a smear of cement. d = into the room, room = space from the pipe's middle to the next surface."""
    at, d = A(*at), A(*d)
    q = r + 0.024
    big = min(q + 0.040, max(room - 0.005, q + 0.006))
    S.tube([at - d * 0.01, at + d * 0.012, at + d * 0.05, at + d * 0.05], [big, q + 0.004, q, r * 0.8], 8, "wall_sleeve", caps=False, solid=False, bump=0.008, dens=1.5,
           at=tuple(at), axis=int(np.argmax(np.abs(d))), cement=q + 0.012)


def run(S, q, k, h):
    """Three pipes along a room's outer wall, through its side walls. ends = where a pipe of this room stops short of a wall
    because it turns off (map x: [from, to] pairs)."""
    S.piece(q["piece"])
    x0, x1 = q["x"]
    length, r, zp, into = x1 - x0, k["pipeR"], k["wallZ"] - k["pipeZ"], k["intoWall"]
    brackets = [x1 - x for x in q["brackets"]]
    span = {n: [(x1 - b, x1 - a) for a, b in q.get("ends", {}).get(n, [[x0 - into, x1 + into]])] for n in h}
    old = q["piece"] == "run_ogrzewanie"                           # the accepted sample keeps its tears where they were
    for key, cuts, arrow in (("supply", (0.31, 0.62), "OXIDE_RED"), ("return", (0.17, 0.48, 0.80), "GUARD_OLD_COAT")):
        for a, b in span[key]:
            wrapped(S, a, b, h[key], zp, r[key], arrow, cuts if old else None)
    rags = ((2.15, "supply", 0.20), (5.55, "return", 0.26), (7.95, "supply", 0.15)) if old else \
        [(S.rng.uniform(0.4, length - 0.4), n, S.rng.uniform(0.12, 0.28)) for n in ("return", "supply")[: 1 + int(length > 6)]]
    for x, key, L in rags:                                         # torn bandage hanging from the lagging
        if not any(abs(x - v) < 0.12 for v in brackets) and any(a + 0.2 < x < b - 0.2 for a, b in span[key]):
            S.box((x, h[key] - r[key] - L / 2 + 0.015, zp + 0.055), (0.085, L, 0.004), "lagging", rot=(S.rng.uniform(-9, -3), S.rng.uniform(-20, 20), S.rng.uniform(-7, 7)), taper=A(1, 1), torn=0.2, solid=False)
    for a, b in span["water"]:
        cold(S, a, b, h["water"], zp, r["water"], brackets, [a + (b - a) * t for t in ((0.24, 0.57, 0.86) if old else (0.30, 0.74) if b - a > 3 else ())])
    for x in brackets:
        on = [(h[n], zp, r[n]) for n in h if any(a <= x <= b for a, b in span[n])]
        bracket(S, x, on, min(y - e for y, _, e in on) - q.get("below", 0.12), h["supply"] + 0.10)
    for key in h:
        for x, d in ((0.0, 1), (length, -1)):
            if any(a < x < b for a, b in span[key]):
                sleeve(S, (x, h[key], zp), (d, 0, 0), r[key], zp)


def heat(S):
    import depot_heat_rooms as rooms
    k = json.load(open(DATA, encoding="utf8"))["ANNEX"]["heat"]
    up = lambda q: {n: v - k["floor"] for n, v in q.items()}
    off = lambda q: {n: k["wallZ"] - v for n, v in q.items()}
    h, head = up(k["pipeY"]), k["header"]
    for i, b in enumerate(k["boilers"]):
        boiler(S, b["piece"], up(head["y"]), off(head["z"]), k["wallZ"] - k["boilerZ"], head["cableY"][i] - k["floor"], **BOILERS[b["piece"]])
    for q in k["runs"]:
        run(S, q, k, h)
        if q["room"] in rooms.ROOMS:
            rooms.ROOMS[q["room"]](S, k, h, lambda x: q["x"][1] - x)
