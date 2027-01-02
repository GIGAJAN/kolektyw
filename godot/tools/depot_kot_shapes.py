"""The hall of the boiler works (kotlarnia, #1276), set "kot_hall" of bake_depot_props.py: an unfinished boiler drum with a lamp left burning
in it, a loose course, chains for the hoist, plate rolls, a rivet hearth, traces on the floor; also two more lockers (the annex's,
with other numbers) and the painted linings of the small rooms. Placed by scripts/depot6/depot6_power_rooms.gd from power_rooms.json.

A piece looks along +z and backs on to z 0; y 0 = floor top; x runs to the RIGHT of whoever looks at it. Placed facing N, x is east and
z north. Layer "glow" = lit by its own paint; the one real light is hung by scripts/depot6/depot6_kot_lamp.gd.
"""
import numpy as np
import cellar_props_kit as kit
import depot_heat_paint as heat
import depot_kot_paint as own
from cellar_props_shapes import beam, on_face
from depot_annex_shapes import rod, steel
from depot_heat_shapes import A, bent

kit.MATS.update(kot_plate=own.mill, kot_plain=lambda c, **_: np.zeros(c.u.shape + (3,)))
heat.SALT.update(locker_b=5, locker_c=8)                           # the annex's locker, other rust

R, MID, LONG, N = 1.29, (0.0, 1.80), 5.60, 24                      # the drum: radius, its axis over the floor, length, sides
LAPS = (1.87, 3.73)                                                # where a course ends under the next
LAMP = (0.02, 2.20, 2.80)
GAP = (-100.0, -30.0)                                              # the place of the plate that is only tacked on, in the north course
NONE = dict(dirt=0, dust=0, damp=0)


def skin(S, rings, angles, mid, axis="z", inward=False, **o):
    """Part of a round skin: rings = [(metres along, radius)], angles in degrees from the top (axis z) or from +z (axis y)."""
    a = np.radians(np.asarray(angles, float))
    if inward:
        a = a[::-1]
    def p(t, r, q):
        return (mid[0] + r * np.sin(q), mid[1] + r * np.cos(q), t) if axis == "z" else (mid[0] + r * np.sin(q), t, mid[1] + r * np.cos(q))
    rows = rings if axis == "z" else rings[::-1]
    S.grid([[p(t, r, q) for q in a] for t, r in rows], o.pop("mat", "kot_plate"), **o)
    ch = S.charts[-1]
    s = -1.0 if inward else 1.0
    for i in range(len(rows)):
        for k, q in enumerate(a):
            ch.nrm[i, k] = (A(np.sin(q), np.cos(q), 0) if axis == "z" else A(np.sin(q), 0, np.cos(q))) * s


def lip(S, t, r0, r1, angles, mid, axis="z", face=1, **o):
    """The edge of a plate seen end on: a flat ring."""
    a = np.radians(np.asarray(angles, float))
    def p(r, q):
        return (mid[0] + r * np.sin(q), mid[1] + r * np.cos(q), t) if axis == "z" else (mid[0] + r * np.sin(q), t, mid[1] + r * np.cos(q))
    S.grid([[p(r, q) for q in a] for r in ((r1, r0) if face * (1 if axis == "z" else -1) > 0 else (r0, r1))], "kot_plate", **o)
    S.charts[-1].nrm[...] = A(0, 0, face) if axis == "z" else A(0, face, 0)


def points():
    """Every hole of the drum: (angle, metres along, state): h = riveted, x = empty."""
    r, out = np.random.default_rng(1276), []
    step = 5.45
    for z in (LAPS[0] - 0.045, LAPS[0] + 0.045, LAPS[1] - 0.045, LAPS[1] + 0.045, LONG - 0.055):
        for i in range(66):
            a = -180 + step * (i + 0.5 * (abs(z * 20 % 2) < 1))
            if a > 180 or (z > LAPS[1] and GAP[0] - 1 < a < GAP[1] + 1):
                continue
            done = z < 2.0 and not (-75 < a < -20 and i % 3 == 0) or (LAPS[1] - 0.1 < z < LAPS[1] + 0.1 and a > 62)
            out.append((a, z, "h" if done else "x"))
    for a0, z0, z1, done in ((38, 0.10, 1.75, True), (-148, 1.98, 3.62, True), (-22, 1.98, 3.62, False), (GAP[1] + 3, 3.90, 5.45, False), (GAP[0] - 3, 3.90, 5.45, False)):
        for z in np.arange(z0, z1, 0.115):
            out.append((a0, z + r.normal(0, 0.003), "h" if done else "x"))
    return [(np.radians(a), z, s) for a, z, s in out]


def drum(S):
    P = points()
    full = np.linspace(-180, 180, N + 1)
    most = np.concatenate([np.linspace(GAP[1], 180, 15), np.linspace(180, 360 + GAP[0], 6)[1:]])
    dec = own.drum_out(MID, R, P, [(np.radians(a), z0, z1) for a, z0, z1 in ((38.0, 0, 1.87), (-148.0, 1.87, 3.73), (-22.0, 1.87, 3.73))], (LAPS[0] - 0.09, LAPS[1] + 0.09))
    k = dict(dens=1.25, damp=0, dirt=0.35, dust=0.3, decal=dec)
    skin(S, [(0.0, R), (LAPS[0], R)], full, MID, **k)
    skin(S, [(LAPS[0] - 0.09, R + 0.014), (LAPS[1] + 0.09, R + 0.014)], full, MID, rust=-0.03, **k)
    skin(S, [(LAPS[1], R), (LONG, R)], most, MID, rust=0.03, **k)
    lit = own.drum_in(MID, R, P, LAMP, LAPS)
    g = dict(inward=True, layer="glow", mat="kot_plain", dens=0.95, decal=lit, **NONE)
    skin(S, [(0.03, R - 0.014), (LAPS[1], R - 0.014)], full, MID, **g)
    skin(S, [(LAPS[1], R - 0.014), (LONG, R - 0.014)], most, MID, **g)
    for z, f in ((LAPS[0] - 0.09, -1), (LAPS[1] + 0.09, 1)):
        lip(S, z, R - 0.01, R + 0.014, full, MID, face=f, dens=0.8, damp=0)
    lip(S, LONG, R - 0.060, R, most, MID, face=1, dens=1.2, damp=0, decal=own.rim)
    # --- the plate that waits for its rivets: tacked at the foot, its upper edge off the shell, askew, so the light comes out over it
    rows = []
    for z, top in ((LAPS[1] + 0.13, -41.0), (LONG + 0.06, -53.0)):
        rows.append([(a, z, R + 0.016 + 0.045 * ((a + 104) / 60.0) ** 2) for a in np.linspace(-104, top, 7)])
    for inward in (False, True):
        g2 = [[(MID[0] + r * np.sin(np.radians(a)), MID[1] + r * np.cos(np.radians(a)), z) for a, z, r in (row[::-1] if inward else row)] for row in rows]
        S.grid(g2, "kot_plate", dens=1.25 if not inward else 0.6, damp=0, dirt=0.35, rust=-0.10, decal=(own.tacked(MID, R) if not inward else None))
    for z, a0, a1 in ((4.30, -58, -25), (5.20, -62, -24)):         # strongbacks: flats wedged across the gap
        q = [A(MID[0] + (R + 0.075) * np.sin(np.radians(a)), MID[1] + (R + 0.075) * np.cos(np.radians(a)), z) for a in (a0, (a0 + a1) / 2, a1)]
        for u, v in zip(q, q[1:]):
            S.tube([u, v], 0.032, 4, "heat_steel", solid=False, dens=1.3, damp=0)
        rod(S, [q[1] - A(0.03, 0.05, 0), q[1] + A(-0.05, 0.10, 0.02)], 0.018, None, 5, damp=0, solid=False)
    # --- the south end: the flue plate, set a little in
    holes = [(x, y) for j, y in enumerate(np.arange(-0.60, 0.95, 0.215)) for x in np.arange(-0.86 + 0.107 * (j % 2), 0.95, 0.215) if np.hypot(x, y) < 0.93]
    hole_r = 0.046
    disc(S, 0.03, -1, "kot_plate", dens=1.5, damp=0, dirt=0.35, rust=0.02, decal=own.tube_plate(MID, holes, hole_r))
    disc(S, 0.04, 1, "kot_plain", layer="glow", dens=0.95, decal=own.tube_plate(MID, holes, hole_r, LAMP), **NONE)
    r = np.random.default_rng(46)
    for x, y in holes:                                             # a few tubes' holes are stopped with rag, the lamp shows in the rest
        k_ = r.uniform(0.45, 1.0) / (1 + (np.hypot(x, y - 0.35) / 0.55) ** 2)
        if r.random() < 0.18:
            continue
        spark(S, A(MID[0] + x, MID[1] + y, 0.025), A(-1, 0, 0), A(0, 1, 0), 2 * hole_r * 0.92, 0.80 * k_)
    for a, z, s in P:                                              # and in the rivet holes
        if s == "x" and r.random() > 0.14:
            n, t = A(np.sin(a), np.cos(a), 0), A(np.cos(a), -np.sin(a), 0)
            rr = R + (0.018 if LAPS[0] - 0.09 < z < LAPS[1] + 0.09 else 0.004)
            rr = facet(a, rr) + 0.002
            light = 1.0 / (1 + (np.linalg.norm(A(*MID, z) + n * R - A(*LAMP)) / 1.6) ** 2)
            spark(S, A(*MID, z) + n * rr, t, A(0, 0, -1), 0.044, 0.25 + 0.75 * light)
    # --- the hatch for the dome, on top: one looks down it from the walkways
    top = MID[1] + R
    skin(S, [(top - 0.06, 0.30), (top + 0.075, 0.30)], np.linspace(0, 360, 13), (0.0, 1.35), "y", dens=1.3, damp=0)
    lip(S, top + 0.075, 0.245, 0.30, np.linspace(0, 360, 13), (0.0, 1.35), "y", 1, dens=1.3, damp=0)
    S.tube([(0, top + 0.030, 1.35), (0, top + 0.040, 1.35)], 0.25, 12, "kot_plain", layer="glow", caps=True, solid=False, dens=1.2, decal=lambda c, rgb: kit.ramp(0.16 + 0.25 * (c.n(0.12, 3) - 0.3) + 0.1 * c.fine, own.LIT), **NONE)
    cradles(S)
    lamp(S)


def facet(a, r):
    """Distance to the flat side of the low-poly drum at this angle."""
    w = 2 * np.pi / N
    return r * np.cos(w / 2) / np.cos((a % w) - w / 2)


def disc(S, z, face, mat, **o):
    S.tube([(0, MID[1], z - face * 0.004), (0, MID[1], z)] , R - 0.012, N, mat, solid=False, **o)
    keep = S.charts[-1]                                            # only the cap that looks out
    del S.charts[-3:]
    S.charts.append(keep)


def spark(S, at, right, up, size, k):
    q = size / 2
    S.quad(at - right * q + up * q, at + right * q + up * q, at + right * q - up * q, at - right * q - up * q, "kot_plain", layer="bright", hard="", dens=3.2, decal=own.spark(min(k, 1.0)), **NONE)


def cradles(S):
    """Three sleepers stacked crosswise, wedges hammered in from both sides; the middle one is steel."""
    low = MID[1] - R
    for i, z in enumerate((0.75, 2.80, 4.75)):
        yaw = (1.5, -1.0, 2.2)[i]
        if i == 1:
            S.box((0, 0.10, z), (1.90, 0.20, 0.24), "heat_steel", rot=(0, yaw, 0), tones=heat.OXIDE, lost=0.20, dens=1.1, skip="-y")
            S.box((0, 0.30, z), (1.90, 0.20, 0.16), "heat_steel", rot=(0, yaw, 0), tones=heat.OXIDE, lost=0.16, dens=1.1)
        else:
            for dz in (-0.16, 0.16):
                S.box((0.02, 0.11, z + dz), (2.05 + 0.1 * i * (dz > 0), 0.22, 0.24), "wood", rot=(0, yaw + 3 * dz, 0), j=0.008, tone="dark", dens=1.0, skip="-y")
            S.box((-0.03, 0.33, z), (1.95, 0.21, 0.26), "wood", rot=(0, yaw * 2, 0), j=0.008, tone="grey" if i else "dark", dens=1.1)
        for s in (-1, 1):                                          # the wedges the drum really rests on
            x, a = s * (0.66 + 0.02 * i), np.radians(30)
            y = MID[1] - np.sqrt(R * R - x * x)
            q = [(x - s * 0.24, 0.42), (x + s * 0.17, 0.42), (x + s * 0.17, y + 0.10), (x - s * 0.24, y - 0.135)]
            w = 0.10 + 0.02 * i
            front = [A(u, v, z + w) for u, v in q]
            back = [A(u, v, z - w) for u, v in q]
            f = front if s > 0 else front[::-1]
            b = back[::-1] if s > 0 else back
            S.quad(f[3], f[2], f[1], f[0], "wood", tone="brown", dens=1.1)
            S.quad(b[0], b[1], b[2], b[3], "wood", tone="brown", dens=1.1)
            S.quad(*( [front[2], back[2], back[1], front[1]] if s > 0 else [back[2], front[2], front[1], back[1]]), "wood", tone="brown", dens=1.1)


def lamp(S):
    """An inspection lamp in its wire cage, hung by the hook from an empty hole; its cable runs along the ridge, over the edge and down to the floor."""
    x, y, z = LAMP
    k = dict(names="NEAR_BLACK COAL TAR", dens=1.2, damp=0, solid=False, caps=False)
    S.lathe((x, y + 0.055, z), [(0.026, 0), (0.030, 0.02), (0.024, 0.13), (0.012, 0.16)], 6, "stuff", names="WOOD_DARK TAR COAL", dens=2.0, damp=0, solid=False)
    for a in (0, 60, 120):
        u = A(np.cos(np.radians(a)), 0, np.sin(np.radians(a))) * 0.052
        c = A(x, y, z)
        S.tube([c + u * 0.5 + A(0, 0.06, 0), c + u + A(0, 0.03, 0), c + u * 0.9 - A(0, 0.065, 0), c - A(0, 0.085, 0), c - u * 0.9 - A(0, 0.065, 0), c - u + A(0, 0.03, 0), c - u * 0.5 + A(0, 0.06, 0)], 0.0045, 3, "stuff", **k)
    ceil = MID[1] + R - 0.045
    S.tube([(x, y + 0.20, z), (x - 0.01, ceil - 0.25, z + 0.01), (x, ceil, z + 0.02), (-0.05, ceil - 0.10, z + 0.75), (-0.12, ceil - 0.02, z + 1.5), (-0.20, ceil - 0.14, z + 2.1), (-0.36, ceil - 0.10, LONG - 0.06),
            (-0.44, ceil - 0.14, LONG + 0.04), (-0.47, 1.60, LONG + 0.05), (-0.50, 0.45, LONG + 0.07), (-0.56, 0.05, LONG + 0.10), (-0.70, 0.012, LONG + 0.15)], 0.0105, 4, "stuff", **k)


# ================================================================ the loose course, chains, rolls, hearth

def ring(S):
    r, h = R - 0.005, 1.20
    pts = [(np.radians(-180 + 5.45 * i), y, "x") for y in (0.06, h - 0.06) for i in range(66)] + [(np.radians(a), y, "h" if y < 0.75 else "x") for a in (127.5, 136.0) for y in np.arange(0.17, 1.08, 0.115)]
    a = np.linspace(-180, 180, N + 1)
    m = (0.0, 0.0)
    S.frame(rot=(0.0, 0, 0))
    skin(S, [(0.0, r), (h, r)], a, m, "y", dens=1.3, damp=0.3, dirt=0.5, rust=0.02, decal=own.ring_out(m, R, pts, h))
    skin(S, [(0.0, r - 0.016), (h, r - 0.016)], a, m, "y", inward=True, dens=1.0, damp=0.6, rust=0.05, decal=own.ring_in(m, R, pts, h))
    lip(S, h, r - 0.016, r, a, m, "y", 1, dens=1.5, damp=0, decal=own.rim)
    S.tube([(0, 0.004, 0), (0, 0.012, 0)], r - 0.02, N, "kot_plate", solid=False, dens=0.9, decal=own.sump)
    keep = S.charts[-1]
    del S.charts[-3:]
    S.charts.append(keep)
    S.solids += [(A(s * 1.0, 0.6, 0), np.eye(3), A(0.02, 0.5, 0.6), S.name) for s in (-1, 1)]
    # a length of pipe and a plank somebody stood on, left inside
    S.box((0.35, 0.50, -0.30), (0.20, 0.035, 1.75), "wood", rot=(-27, 24, 3), tone="grey", dens=1.0, j=0.004)
    rod(S, [(-0.75, 0.03, 0.30), (-0.05, 0.03, 0.72)], 0.028, None, 6, damp=0.5)


def strip(S, a, b, w, turn):
    """One see-through strip from a down to b."""
    a, b = A(*a), A(*b)
    d = kit.unit(b - a)
    side = kit.unit(np.cross(d, A(np.sin(turn), 0, np.cos(turn))))
    for k in (0, 1):
        s = side if k == 0 else kit.unit(np.cross(d, side))
        S.quad(a + s * w / 2, a - s * w / 2, b - s * w / 2, b + s * w / 2, "kot_plate", layer="cut", hard="", dens=2.0, damp=0, dirt=0.3, dust=0, decal=own.links(float(k)))


def chains(S):
    """On the hoist's hook (its block ends 6.1 m over the floor): a ring, two chains, a clamp for plates on each, one hitched up higher."""
    y = 6.13
    S.tube([(0.085 * np.cos(a), y - 0.06 + 0.11 * np.sin(a), 0) for a in np.arange(8) * 2 * np.pi / 8], 0.017, 5, "heat_steel", closed=True, tones=None, dens=1.6, damp=0, solid=False)
    for s, low, turn in ((-1, 2.86, 0.4), (1, 3.34, 1.1)):
        at = A(s * 0.20, low, 0.05 * s)
        strip(S, (s * 0.03, y - 0.14, 0), at, 0.060, turn)
        S.frame(at, (0, 35 * s, 2.5 * s))
        S.tube([(0.05 * np.cos(a), -0.02 + 0.06 * np.sin(a), 0) for a in np.arange(6) * np.pi / 3], 0.011, 4, "heat_steel", closed=True, tones=None, dens=1.6, damp=0, solid=False)
        t = heat.GREY
        S.box((0, -0.18, 0), (0.17, 0.22, 0.050), "heat_steel", tones=t, lost=0.14, dens=1.9, damp=0, solid=False, taper=A(0.55, 0.8), decal=on_face("+z", lambda c, rgb: own.brushed(c, rgb, c.text("2 Т", 0.045, 0.10, 0.036, 0.009, 3, 0.03), "WHITEWASH_DARK", 0.8)))
        for x in (-0.062, 0.062):
            S.box((x, -0.35, 0), (0.045, 0.14, 0.050), "heat_steel", tones=t, lost=0.24, dens=1.9, damp=0, solid=False, skip="+y")
        rod(S, [(0.062, -0.33, 0.0), (0.16, -0.27, 0.0), (0.20, -0.16, 0.0)], 0.011, None, 4, dens=1.8, damp=0, solid=False)
        S.frame()
    strip(S, (0.0, y - 0.14, 0.03), (0.03, 4.55, 0.06), 0.060, 2.0)                                       # the slack end of the hand chain


def rolls(S):
    g = heat.GREEN
    S.box((0, 0.06, 0.58), (2.94, 0.12, 1.02), "heat_steel", tones=heat.GREY, lost=0.16, dens=1.0, skip="-y")
    for x in (-1.30, 0.92):                                        # two cast frames
        S.box((x, 0.54, 0.58), (0.21, 0.86, 0.86), "heat_steel", tones=g, lost=0.08, dens=1.4, taper=A(1, 0.80), skip="-y+y", decal=own.housing)
        S.box((x, 1.12, 0.58), (0.20, 0.30, 0.52), "heat_steel", tones=g, lost=0.10, dens=1.4, skip="-y", decal=own.housing)
        S.tube([(x, 1.26, 0.58), (x, 1.37, 0.58)], 0.032, 6, "heat_steel", tones=None, dens=1.6, damp=0, solid=False)
        yaw = 20 if x < 0 else 47
        S.tube([(x + 0.13 * np.cos(a), 1.385 + (0.012 if x < 0 else 0) * np.cos(a), 0.58 + 0.13 * np.sin(a)) for a in np.arange(10) * 2 * np.pi / 10], 0.014, 4, "heat_steel", closed=True, tones=heat.BLUE, grip=0.35, dens=2, damp=0, solid=False)
        for q in (yaw, yaw + 90):
            S.box((x, 1.385, 0.58), (0.25, 0.012, 0.020), "heat_steel", rot=(0, q, 0), tones=heat.BLUE, dens=1.8, damp=0, solid=False, skip="-x+x")
    for y, z, r in ((0.755, 0.40, 0.125), (0.755, 0.76, 0.125), (1.075, 0.58, 0.155)):                       # the three rolls
        S.tube([(-1.44, y, z), (-1.20, y, z), (-1.19, y, z), (0.81, y, z), (0.82, y, z), (1.02, y, z)], [0.055, 0.055, r, r, 0.055, 0.055], 12, "heat_steel", tones=None, dens=1.3, damp=0, decal=own.roll)
    # --- the plate half way: flat behind, already round in front
    prof = [(0.07, 0.945), (0.30, 0.915), (0.58, 0.905)] + [(0.58 + 0.66 * np.sin(a), 0.905 + 0.66 * (1 - np.cos(a))) for a in np.radians((14, 28, 42, 55, 66))]
    for up in (1, -1):
        g2 = [[(x, y + 0.006 * up + 0.012 * (x + 0.25) * (i > 5), z) for x in ((-1.08, -0.2, 0.68) if up < 0 else (0.68, -0.2, -1.08))] for i, (z, y) in enumerate(prof)]
        S.grid(g2, "kot_plate", dens=1.2, damp=0, dirt=0.5, rust=-0.12, decal=own.bent_plate if up < 0 else None)
    # --- the drive: a case over the wheels, a motor on its foot, a switch
    S.box((1.24, 0.60, 0.58), (0.40, 0.96, 0.74), "heat_steel", tones=g, lost=0.06, dens=1.5, taper=A(1, 0.85), skip="-y-x", decal=own.gearbox)
    S.tube([(0.35, 0.33, 0.56), (0.78, 0.33, 0.56)], [0.155, 0.155], 10, "heat_steel", tones=heat.GREY, lost=0.10, dens=1.3)
    S.box((0.57, 0.15, 0.56), (0.34, 0.08, 0.34), "heat_steel", tones=heat.GREY, dens=1.0, skip="-y")
    rod(S, [(-1.14, 0.20, 0.96), (0.80, 0.20, 0.96)], 0.024, heat.GREY, 5, damp=0.4)                          # the treadle that stops it, kicked down at one end
    S.box((-1.30, 0.66, 1.035), (0.11, 0.19, 0.055), "heat_steel", tones=heat.GREY, lost=0.10, dens=2.4, damp=0, skip="-z", decal=own.buttons)
    S.tube([(-1.27, 0.56, 1.03), (-1.26, 0.30, 1.04), (-1.20, 0.14, 1.06), (-0.95, 0.128, 1.03)], 0.011, 4, "stuff", names="NEAR_BLACK COAL TAR", dens=1.3, damp=0, solid=False, caps=False)


def hearth(S):
    """Origin in the middle of its box, 0.7 x 0.7 x 0.95."""
    y = 0.66
    S.lathe((0, y - 0.09, 0), [(0.10, 0), (0.29, 0.035), (0.315, 0.13), (0.330, 0.135), (0.305, 0.125)], 12, "heat_steel", tones=None, dens=1.5, damp=0, caps=False)
    S.lathe((0, y, 0), [(0.300, 0), (0.24, 0.012), (0.12, 0.045), (0.02, 0.055)], 10, "kot_plate", dens=1.7, damp=0, dirt=0.3, solid=False, caps=False, decal=own.ash)
    for a in (30, 150, 270):                                       # angle-iron legs, one bent
        u = A(np.cos(np.radians(a)), 0, np.sin(np.radians(a)))
        rod(S, [u * 0.24 + A(0, y - 0.05, 0), u * (0.25 if a != 150 else 0.29) + A(0, 0.30, 0), u * 0.315], 0.019, None, 4, damp=1)
    S.tube([(0.24 * np.cos(a), 0.22, 0.24 * np.sin(a)) for a in np.radians((30, 150, 270))], 0.010, 4, "heat_steel", closed=True, tones=None, dens=1.3, solid=False)
    # the shield against the wind, round the back
    for inward in (False, True):
        skin(S, [(y + 0.03, 0.325 if not inward else 0.322), (y + 0.285, 0.345 if not inward else 0.342)], np.linspace(115, 245, 7), (0, 0), "y", inward=inward, dens=1.4, damp=0, rust=0.06,
             decal=lambda c, rgb: kit.mix(rgb, "NEAR_BLACK", kit.ss(0.10, 0.28, c.P[..., 1] - y + 0.1 * (c.n(0.08, 5) - 0.5)) * 0.6))
    # the blower under the pan: a snail of sheet, its crank, the pipe up to the grate
    c = A(0.10, 0.37, 0.02)
    S.tube([c - A(0.045, 0, 0), c + A(0.045, 0, 0)], 0.145, 12, "heat_steel", tones=heat.GREEN, lost=0.10, dens=1.7, damp=0.5)
    S.tube([c + A(-0.01, 0.06, -0.12), A(0.02, 0.50, -0.07), A(0, y - 0.06, 0)], [0.05, 0.05, 0.06], 6, "heat_steel", tones=None, dens=1.3, damp=0, caps=False, solid=False)
    k = c + A(0.055, 0, 0)
    rod(S, [k, k + A(0.055, 0, 0), k + A(0.060, -0.07, 0.10), k + A(0.115, -0.07, 0.10)], 0.010, None, 4, damp=0, dens=1.9, solid=False)
    S.tube([k + A(0.065, -0.07, 0.10), k + A(0.13, -0.07, 0.10)], 0.017, 5, "wood", tone="varnish", dens=2, damp=0, solid=False)
    # tongs across the pan, their jaws in the ash
    t = y + 0.065
    for s in (-1, 1):
        S.tube([(-0.34, t + 0.075, 0.10 + 0.045 * s), (-0.10, t + 0.03, 0.02 + 0.010 * s), (-0.03, t + 0.02, 0.0 - 0.012 * s), (0.10, t - 0.005, -0.03 - 0.004 * s)], 0.0085, 4, "heat_steel", tones=None, dens=1.8, damp=0, solid=False)
    # a tin of rivets by the leg, two that missed it
    S.tube([(-0.22, 0, 0.20), (-0.22, 0.13, 0.20)], [0.085, 0.088], 9, "heat_steel", tones=["WALLPAPER_DARK", "LEAD_GREY", "FENCE_GREY"], lost=0.18, dens=2.0, damp=0.6, decal=own.tin_top)
    for x, z, a in ((0.05, 0.25, 20), (-0.06, 0.29, 110)):
        d = A(np.cos(np.radians(a)), 0, np.sin(np.radians(a)))
        S.tube([A(x, 0.016, z), A(x, 0.016, z) + d * 0.014, A(x, 0.012, z) + d * 0.015, A(x, 0.012, z) + d * 0.075], [0.016, 0.018, 0.010, 0.010], 5, "heat_steel", tones=None, dens=2, damp=0.3, solid=False)


# ================================================================ flat things: no colliders. x, z = metres from the hall's south-west corner (map -13.6, 76.4)

MIDDLE = (5.1, 11.6)                                               # the piece's origin: the .bin holds 16 m either way, the hall is 23 m long


def traces(S):
    S.frame((-MIDDLE[0], 0, -MIDDLE[1]))
    on_map = lambda f: lambda x, z: f(x + MIDDLE[0], z + MIDDLE[1])
    def q(x0, x1, z0, z1, decal, y=0.004, dens=0.7):
        S.quad((x0, y, z0), (x1, y, z0), (x1, y, z1), (x0, y, z1), "kot_plain", layer="cut", hard="", dens=dens, decal=decal, **NONE)
    rust, oil = ["RUST", "WOOD_DARK", "MUD", "TAR"], ["NEAR_BLACK", "TAR", "SOOT", "CINDER"]
    q(3.4, 7.2, 3.9, 10.6, own.soot(rust, 611, 0.62), 0.003, 0.55)                                        # scale that fell off the drum for years
    q(2.0, 4.1, 9.9, 12.0, own.soot(oil, 621, 0.72), 0.004)                                                # soot round the hearth
    q(2.5, 5.6, 13.9, 17.2, own.soot(rust, 631, 0.70), 0.004, 0.55)                                       # a rusty ring of water round the loose course
    q(0.2, 2.3, 13.3, 16.7, own.soot(oil, 641, 0.74), 0.003)                                              # oil under the rolls
    q(4.3, 6.6, 10.05, 11.3, own.crumbs(["NEAR_BLACK", "COAL", "CINDER", "RUST"], 651, 0.14), 0.006, 1.0)     # slag where plates were cut
    q(5.9, 7.4, 15.0, 16.9, own.crumbs(["NEAR_BLACK", "COAL", "RUST"], 661), 0.006, 1.0)
    for i, (x, z, s) in enumerate(((4.85, 10.42, 0.5), (6.15, 10.75, 0.7), (2.35, 11.55, 0.55), (6.55, 16.2, 0.6))):
        q(x - s / 2, x + s / 2, z - s / 2, z + s / 2, own.soot(["NEAR_BLACK", "SOOT", "RUST"], 671 + 10 * i, 0.55), 0.007 + 0.001 * i, 1.1)          # burnt by the torch
    def layout(x, z):                                              # a template for an end plate, struck with a nail and a string
        d = np.hypot(x - 2.1, z - 18.9)
        m = (np.abs(d - 1.30) < 0.009) | (np.abs(d - 1.16) < 0.006)
        m |= ((np.abs(x - 2.1) < 0.007) | (np.abs(z - 18.9) < 0.007)) & (d < 1.5)
        a = np.arctan2(z - 18.9, x - 2.1)
        m |= (np.abs(d - 1.23) < 0.035) & (np.abs((a * 1.23 + 9) % 0.15 - 0.075) < 0.008) & (a > -1.2)
        return m | own.words(x, z, "R 1300", (2.24, 19.05), 0.095, 0.017, 12) | own.words(x, z, "К-7", (1.35, 18.15), 0.15, 0.020, 13)
    q(0.55, 3.65, 17.35, 20.45, own.chalk_floor(on_map(layout), 681), 0.006, 1.0)
    def rows(x, z):
        m = np.zeros(x.shape, bool)
        for i in range(4):
            m |= (np.abs(x - 7.35 - 0.21 * i - 0.02 * (z - 9.3)) < 0.008) & (z > 9.1 + 0.1 * (i % 2)) & (z < 9.75)
        return m | (np.abs(z - 9.45 - 0.45 * (x - 7.65)) < 0.008) & (x > 7.2) & (x < 8.15)
    q(7.0, 8.3, 8.9, 9.9, own.chalk_floor(on_map(rows), 691), 0.006, 1.2)                                            # somebody counted something: four and one across
    cuts = ([(0, .1), (.9, 0), (1, .35), (.55, .5), (.2, .9), (.05, .7)], [(0, .3), (.5, 0), (1, .25), (.95, .6), (.4, .55), (.1, 1)], [(.02, 0), (.3, .05), (1, .8), (.9, 1), (.1, .25)], [(0, 0), (.45, .1), (.5, .5), (1, .6), (.9, 1), (0, .9)])
    for i, (x, z, w, d, a) in enumerate(((5.1, 11.0, 0.62, 0.40, 20), (6.35, 10.3, 0.45, 0.45, -50), (2.95, 9.75, 0.55, 0.22, 75), (6.1, 16.55, 0.60, 0.42, 130), (2.7, 13.35, 0.40, 0.34, 10), (7.5, 16.0, 0.5, 0.24, -28), (4.6, 17.5, 0.48, 0.40, 200))):
        B, y = kit.turn(0, a, 0), 0.010 + 0.0012 * i
        S.quad(*[B @ A(s * w / 2, 0.012 * (s + e > 1), e * d / 2) + A(x, y, z) for s, e in ((-1, -1), (1, -1), (1, 1), (-1, 1))], "kot_plain", layer="cut", hard="", dens=1.5, damp=0, dirt=0.4, dust=0.6, decal=own.cut_out(cuts[i % 4]))
    # --- the lamp's cable goes on from the drum to a socket box low on the west wall
    k = dict(names="NEAR_BLACK COAL TAR", dens=1.0, damp=0, dirt=0.3, solid=False, caps=False)
    S.tube([(4.60, 0.012, 10.15), (4.42, 0.011, 10.06), (3.70, 0.011, 10.16), (2.90, 0.011, 9.86), (2.20, 0.011, 9.88), (1.40, 0.011, 9.66), (0.75, 0.011, 9.78), (0.16, 0.011, 9.64), (0.045, 0.05, 9.62), (0.030, 0.30, 9.60), (0.030, 0.62, 9.60)], 0.0105, 4, "stuff", **k)
    S.box((0.030, 0.68, 9.60), (0.060, 0.13, 0.11), "heat_steel", rot=(2.0, 0, 0), tones=heat.GREY, lost=0.10, dens=2.2, damp=0, skip="-x", solid=False, decal=on_face("+x", lambda c, rgb: kit.mix(rgb, "NEAR_BLACK", c.disc(c.w * 0.5, c.h * 0.42, 0.022) * 0.9)))


# ================================================================ two more lockers (annex "locker"), same size

def locker_b(S):
    S.box((0, 0.91, 0.25), (0.78, 1.70, 0.46), "heat_steel", rot=(0, 0, -0.4), j=0.005, tones=heat.GREEN, lost=0.03, skip="-y-z", dens=1.25, decal=own.locker(1, "5", "6", tape=True, card="ЛАПТЕВ"))
    for x in (-0.35, 0.35):
        for z in (0.06, 0.44):
            steel(S, (x, 0.03, z), (0.045, 0.08, 0.045), None, skip="+y-y")
    for x, y in ((-0.050, 0.88), (0.025, 0.90)):
        rod(S, [(x, y + 0.05, 0.478), (x, y + 0.045, 0.505), (x + 0.004, y - 0.05, 0.505), (x, y - 0.055, 0.478)], 0.007, None, 4, dens=2.2)
    # on top: felt boots rolled in a rag, a tin
    S.tube([(-0.28, 1.83, 0.16), (-0.24, 1.835, 0.20), (0.02, 1.835, 0.30), (0.07, 1.83, 0.32)], [0.045, 0.075, 0.070, 0.040], 7, "cloth", names="FELT_BLACK FELT_GREY MORTAR_GREY", solid=False, bump=0.008, dens=1.5, damp=0, squash=A(1, 0.85, 1))
    S.tube([(0.24, 1.76, 0.24), (0.24, 1.885, 0.24)], 0.058, 8, "heat_steel", tones=["BRICK_SOOT", "OXIDE_RED", "WALLPAPER_DARK"], lost=0.10, dens=2.2, damp=0, solid=False)


def locker_c(S):
    """Its left door stands a hand's width of nothing: 5 cm ajar."""
    S.box((0, 0.91, 0.24), (0.78, 1.70, 0.44), "heat_steel", rot=(0, 0, 0.3), j=0.003, tones=heat.GREEN, lost=0.13, skip="-y-z", dens=1.25, decal=on_face("+z", lambda c, rgb: kit.mix(rgb, "NEAR_BLACK", (c.u < c.w / 2) * 0.96)))
    S.box((0.190, 0.915, 0.470), (0.375, 1.575, 0.018), "heat_steel", rot=(0, 0, 0.3), tones=heat.GREEN, lost=0.15, skip="-z", dens=1.35, solid=False, decal=own.locker(2, "7", "8", leaves=(1,), pic=False))
    S.frame((-0.378, 0.91, 0.468), (0, -7.0, -0.6))
    S.box((0.186, 0, 0.0), (0.372, 1.575, 0.018), "heat_steel", tones=heat.GREEN, lost=0.11, dens=1.35, solid=False, decal=own.locker(3, "7", "8", leaves=(0,), pic=True))
    rod(S, [(0.335, 0.04, 0.008), (0.335, 0.035, 0.030), (0.338, -0.06, 0.030), (0.335, -0.065, 0.008)], 0.007, None, 4, dens=2.2, solid=False)
    S.frame()
    for x in (-0.35, 0.35):
        for z in (0.06, 0.42):
            steel(S, (x, 0.03, z), (0.045, 0.08, 0.045), None, skip="+y-y")
    rod(S, [(0.045, 0.93, 0.478), (0.045, 0.925, 0.505), (0.049, 0.83, 0.505), (0.045, 0.825, 0.478)], 0.007, None, 4, dens=2.2)
    S.box((0.10, 1.80, 0.23), (0.40, 0.075, 0.29), "stuff", rot=(0, -13, 0), j=0.008, names="WOOD_DARK WOOD WALLPAPER_DARK", skip="-y", dens=1.5, damp=0, decal=lambda c, rgb: kit.mix(rgb, "WALLPAPER_LIGHT", (np.abs(c.u - c.w * 0.3) < 0.02) * 0.7))


# ================================================================ the small rooms' walls

def room_walls(seed, w, d, door, things=()):
    """Paint on all four walls of a room w x d m; door = (from, to) along the west wall, up to 2.2 m: kept free."""
    def f(S):
        e, top = 0.008, 2.79
        k = dict(hard="", dens=0.66, **NONE)
        for c, half in things:
            S.solids.append((A(*c), np.eye(3), A(*half), S.name))
        def q(pts, side, n):
            S.quad(*pts, "kot_plain", decal=own.lining(side, seed + 0.31 * n), **k)
        q([(0, top, e), (w, top, e), (w, 0, e), (0, 0, e)], "S", 0)
        q([(w - e, top, 0), (w - e, top, d), (w - e, 0, d), (w - e, 0, 0)], "E", 1)
        q([(w, top, d - e), (0, top, d - e), (0, 0, d - e), (w, 0, d - e)], "N", 2)
        a, b, lintel = door[0] - 0.02, door[1] + 0.02, 2.22
        for z0, z1, y0, y1 in ((0, a, 0, top), (b, d, 0, top), (a, b, lintel, top)):
            q([(e, y1, z1), (e, y1, z0), (e, y0, z0), (e, y0, z1)], "W", 3)
    return f


def outside_walls(S):
    """The same partitions from the hall: their west face with its three doors and the south one. x, z from the corner (map -6.16, 91.14)."""
    e, top = 0.008, 2.79
    k = dict(hard="", dens=0.66, **NONE)
    doors = [(z - 91.14 - 0.57, z - 91.14 + 0.57) for z in (92.6, 95.4, 98.2)]
    ends = [0.0] + [v for d in doors for v in d] + [99.58 - 91.14]
    for z0, z1, y0 in [(ends[i], ends[i + 1], 0.0) for i in range(0, 8, 2)] + [(a, b, 2.22) for a, b in doors]:
        S.quad((-e, top, z0), (-e, top, z1), (-e, y0, z1), (-e, y0, z0), "kot_plain", decal=own.lining("E", 12.0), **k)
    S.quad((2.74, top, -e), (-e, top, -e), (-e, 0, -e), (2.74, 0, -e), "kot_plain", decal=own.lining("N", 12.4), **k)


def kot_hall(S):
    for name, make in dict(boiler_drum=drum, boiler_ring=ring, hoist_chains=chains, plate_rolls=rolls, rivet_hearth=hearth, kot_traces=traces, locker_b=locker_b, locker_c=locker_c, kot_partitions=outside_walls,
                           kot_szatnia_walls=room_walls(3, 2.64, 2.68, (0.79, 1.89), (((2.40, 0.95, 1.30), (0.24, 0.95, 1.2)),)),
                           kot_majster_walls=room_walls(8, 2.64, 2.74, (0.79, 1.89), (((2.04, 0.95, 0.27), (0.38, 0.95, 0.24)),))).items():
        S.piece(name)
        S.frame()
        make(S)
        if not any(q[3] == name for q in S.solids):                # the bake asks every piece what shades it; a flat one shades nothing
            S.solids.append((A(0, 50, 0), np.eye(3), A(0.01, 0.01, 0.01), name))
