"""Small dead infrastructure that ties depot 6 together (#1147), set "infra" of bake_depot_props.py: a line of wooden poles, a heat
channel, a street pump and the like, all given up long ago. Placed by scripts/depot6/depot6_infra.gd from data/depot6/infra.json, which
also says where the poles stand, how they lean and which wire goes where (read here). Every piece stands round its own 0, 0; x east,
y up, z = the map's z (north). Nothing is straight, nothing is new, nothing is fresh.
"""
import json
import os
import numpy as np
import cellar_props_kit as kit
import depot_infra_hut
import depot_wild_shapes                                           # noqa: F401  (adds the wood "rot")
from cellar_props_kit import A, mix, ramp, ss, unit
from cellar_props_shapes import beam
from depot_wild_shapes import swallowed
from plots_shapes import BLUE, GREEN

HERE_WIRES = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "data", "depot6", "infra_wires.json")
ARM, INS = 0.60, 0.17                                              # half the way between the two insulators, height of one over the arm
IRON = dict(paint=None, amount=0.9, tone=-0.12)


def data():
    path = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "data", "depot6", "infra.json")
    with open(path, encoding="utf8") as f:
        return json.load(f)


def flat(deg):
    a = np.radians(deg)
    return A(np.cos(a), 0, np.sin(a))


def tilt(lean, toward):
    """Frame of something that has gone over by `lean` degrees toward a side of the map."""
    d, a = flat(toward), np.radians(lean)
    k = np.cross(A(0, 1, 0), d)
    K = np.array([[0, -k[2], k[1]], [k[2], 0, -k[0]], [-k[1], k[0], 0]])
    return np.eye(3) + np.sin(a) * K + (1 - np.cos(a)) * K @ K


def across(p):
    """Which way the crossarm points: across the line, always with its + end to the north."""
    d = flat(p["line"] + 90 + p["arm"])
    return d if d[2] > 0 else -d


def tip(p, side):
    """Where a wire is tied, from the pole's foot."""
    return tilt(p["lean"], p["toward"]) @ (A(0, p["h"] - 0.32 + INS, 0) + across(p) * ARM * side)


# ================================================================ paint

def pole_skin(c, rgb):
    """Creosote that has run out at the top and sits black at the foot, long splits, grey weather side, rust below the bolts."""
    y = c.P[..., 1]
    split = c.n((0.022, 1.7, 0.022), 501, 2)
    rgb = mix(rgb, ramp(0.3 + 0.7 * (c.n(0.3, 502, 3) - 0.3) + 0.2 * (c.fine - 0.5), ["LOCUST_POD", "MORTAR_DARK", "DIRT", "SILICATE_DARK"]), 0.55 + 0 * y)
    rgb = mix(rgb, "COAL", ss(0.60, 0.70, split) * 0.85)
    rgb = mix(rgb, "SILICATE_DARK", ss(0.42, 0.30, split) * ss(0.45, 0.75, c.n((0.12, 2.4, 0.12), 503, 2)) * 0.7)
    tar = ss(1.75, 0.75, y + 1.1 * (c.n((0.06, 1.1, 0.06), 504, 3) - 0.45))
    rgb = mix(rgb, ramp(c.n(0.09, 505, 2), ["COAL", "TAR", "CINDER"]), tar * 0.9)
    bolt = ss(0.62, 0.75, c.n((0.05, 3.0, 0.05), 506)) * ss(4.4, 5.8, y)
    return mix(rgb, "RUST", bolt * 0.7)


def old_concrete(c, rgb):
    """Cast long ago: grey-brown and grainy, moss in specks where it lies flat and thicker at the rim, a black foot, a rusty bar bleeding."""
    y = c.P[..., 1]
    up = np.clip(c.N[..., 1], 0, 1)
    big, mid, small = c.n(0.55, 512, 3), c.n(0.11, 511, 2), c.n(0.028, 516, 2)
    t = 0.46 + 0.42 * (big - 0.5) + 0.30 * (small - 0.5) + 0.26 * (c.fine - 0.5)
    rgb = mix(rgb, ramp(t, ["MORTAR_DARK", "CONCRETE_DARK", "SILICATE_DARK", "SILICATE", "CONCRETE"]), 0.72 + 0 * y) * 0.86
    rgb = mix(rgb, ramp(c.fine, ["TAR", "MORTAR_DARK"]), ss(0.70, 0.76, small) * 0.7)
    rgb = mix(rgb, "RUST", ss(0.72, 0.82, c.n((0.05, 2.0, 0.05), 513)) * (1 - up) * 0.6)
    rim = ss(0.10, 0.0, c.edge) * 0.16
    moss = ss(0.60, 0.68, 0.45 * small + 0.30 * mid + 0.30 * big + rim + 0.05 * up + 0.10 * (c.fine - 0.5))
    rgb = mix(rgb, ramp(0.55 * c.fine + 0.6 * (mid - 0.2), ["GRASS_DARK", "MOSS", "GRASS_DULL", "MOSS_LIGHT"]), moss * (0.45 + 0.4 * up))
    return mix(rgb, "MUD", ss(0.13, 0.0, y + 0.10 * (mid - 0.5)) * (1 - 0.55 * up) * 0.7)


def porcelain(c, rgb):
    rgb = mix(rgb, "TAR", ss(0.55, 0.72, c.n(0.05, 521, 2)) * 0.75)
    return mix(rgb, "RUST", ss(0.03, 0.0, c.h - c.v) * 0.8)


def flaking(c, rgb):
    """Cast iron painted many times by the same brigade: rust under the shoulder and where the hand and the water went."""
    y = c.P[..., 1]
    rgb = mix(rgb, "SOOT", 0.22 + ss(0.52, 0.70, c.n((0.05, 0.8, 0.05), 531, 2)) * 0.5)
    return mix(rgb, ramp(c.fine, ["RUST", "SOOT", "GUARD_BOOTS"]), ss(0.42, 0.10, y + 0.22 * (c.n(0.08, 532, 3) - 0.5)) * 0.75)


# ================================================================ the line of poles

def insulator(S, at, up, gone=False):
    if not gone:
        prof = [(0.018, 0.06), (0.048, 0.065), (0.040, 0.115), (0.052, 0.122), (0.030, 0.165), (0.034, 0.200), (0.010, 0.215)]
        S.lathe(at, prof, 6, "stuff", axis=up, names="SILICATE_DARK PLASTER WHITEWASH_LIGHT", caps=False, dens=1.3, damp=0, dust=0.6, decal=porcelain, solid=False)
    S.lathe(at, [(0.011, -0.05), (0.011, 0.08)], 4, "metal", axis=up, caps=False, damp=0, solid=False, **IRON)


def head(S, p, arm, y, gone=()):
    """Crossarm, its two flat irons, the insulators; in the frame of the pole."""
    side = unit(np.cross(arm, A(0, 1, 0)))
    m = A(0, y, 0) + side * 0.125
    e = 0.05 * (1 if p["arm"] > 0 else -1)                         # it hangs a little to one side
    beam(S, m - arm * (ARM + 0.13) + A(0, -e, 0), m + arm * (ARM + 0.13) + A(0, e, 0), (0.085, 0.105), tone="grey", j=0.006, damp=0, decal=swallowed(0.35))
    for s in (-1, 1):
        beam(S, m + arm * s * 0.42 + side * 0.05 + A(0, -0.02, 0), A(0, y - 0.42, 0) + side * 0.12, (0.012, 0.045), mat="metal", damp=0, dens=0.8, **IRON)
        if s not in gone:
            insulator(S, m + arm * s * ARM - side * 0.125 * 0 + A(0, 0.05 + s * e, 0), A(0, 1, 0))


def stub(S, p):
    """The concrete stub a rotten foot was tied to, sunk its own way, and two turns of wire round both."""
    S.frame((0, 0, 0), (0, 0, 0))
    S.B = tilt(p["lean"] * 0.45, p["toward"])
    S.box((0.115, 0.42, 0.0), (0.12, 1.36, 0.17), "concrete", j=0.012, skip="-y", dens=0.9, decal=old_concrete)
    S.B = tilt(p["lean"] * 0.8, p["toward"])
    for y in (0.42, 0.88):
        S.box((0.045, y, 0.0), (0.285, 0.045, 0.255), "metal", rot=(0, 0, S.rng.normal(0, 3)), j=0.004, skip="-y", dens=0.8, damp=0.3, **IRON)


def body(S, h0, h1, H, bump=0.006):
    r = lambda y: 0.125 - 0.035 * y / H
    ys = np.linspace(h0, h1, max(3, int(round((h1 - h0) / 1.9)) + 1))
    bow = lambda y: 0.05 * np.sin(np.pi * y / H)
    return [(bow(y), y, 0.4 * bow(y)) for y in ys], [r(y) for y in ys]


def poles(S, cfg):
    for p in cfg["poles"]:
        S.piece(p["id"])
        H, arm = p["h"], across(p)
        stub(S, p)
        S.B = tilt(p["lean"], p["toward"])
        top = p.get("snapped", H)
        path, rad = body(S, -0.12 if "snapped" in p else 0.10, top, H)
        S.tube([A(*q) + A(-0.065, 0, 0) for q in path], rad, 7, "wood", tone="dark", bump=0.007, dens=0.8, decal=pole_skin)
        if "snapped" not in p:
            S.frame((0, 0, 0))
            S.B = tilt(p["lean"], p["toward"])
            head(S, p, arm, H - 0.32)
            if p.get("lamp"):
                lamp(S, H)
            continue
        for k in range(6):                                         # long splinters are left standing, one side torn lower
            a = k * np.pi / 3 + 0.3
            L = (0.46, 0.20, 0.10, 0.28, 0.15, 0.34)[k]
            q = A(np.cos(a) * 0.06 - 0.02, top - 0.05 + L / 2, np.sin(a) * 0.06 + 0.03)
            S.box(q, (0.075, L, 0.045), "wood", rot=(S.rng.normal(0, 5), 30 * k, S.rng.normal(0, 5)), taper=A(0.35, 0.3), j=0.006, skip="-y", tone="old", damp=0, dens=1.2, solid=False)
        # what came down: lies in the grass with its crossarm, sunk a hand deep
        S.piece(p["id"] + "_top")
        x, z, ang = p["fallen"]
        d = flat(ang)
        L = H - top
        S.frame((0, 0.055, 0))
        S.tube([A(0, 0.03, 0), d * L * 0.5 + A(0, 0.0, 0), d * L], [0.105, 0.098, 0.088], 7, "wood", tone="dark", bump=0.007, dens=0.8, shade=0.14, decal=lambda c, rgb: swallowed(0.4)(c, grey_wood(c, rgb)))
        for k in range(5):
            a = k * 2 * np.pi / 5
            q = unit(np.cross(d, A(0, 1, 0))) * np.cos(a) * 0.055 + A(0, np.sin(a) * 0.05 + 0.03, 0)
            beam(S, q + d * 0.05, q * 0.8 - d * (0.12 + 0.09 * (k * 2 % 5)), (0.045, 0.05), tone="old", j=0.008, solid=False)
        arm2 = unit(np.cross(d, A(0, 1, 0)))
        m = d * (L - 0.32)
        beam(S, m - arm2 * 0.70 + A(0, 0.02, 0), m + arm2 * 0.66 + A(0, 0.14, 0), (0.085, 0.10), tone="dark", j=0.008, decal=swallowed(0.7))
        insulator(S, m + arm2 * ARM + A(0, 0.13, 0), d)
        S.frame()


def grey_wood(c, rgb):
    split = c.n((0.03, 0.03, 0.03), 541, 2)
    rgb = mix(rgb, ramp(0.62 + 0.8 * (c.n(0.3, 542, 3) - 0.45) + 0.2 * (c.fine - 0.5), ["LOCUST_POD", "MORTAR_DARK", "DIRT", "SILICATE_DARK", "WHITEWASH_DARK"]), 0.75 + 0 * split)
    return mix(rgb, "COAL", ss(0.62, 0.72, split) * 0.6)


def lamp(S, H):
    """A tin shade on a bent pipe, looking at the garages. The bulb was gone before the wire was."""
    y = H - 1.15
    S.tube([(0, y, -0.10), (0.02, y + 0.22, -0.42), (0.02, y + 0.20, -0.72), (0.02, y + 0.08, -0.78)], 0.017, 5, "metal", caps=False, damp=0, **IRON)
    prof = [(0.045, 0.14), (0.05, 0.07), (0.17, 0.005), (0.185, -0.02)]
    q = (0.02, y - 0.04, -0.79)
    ax = unit(A(0.12, 1, 0.16))
    S.lathe(q, prof[::-1], 9, "metal", axis=ax, caps=False, paint=GREEN, amount=0.72, damp=0, dens=1.3, bump=0.006)
    S.lathe(q, [(0.03, 0.12), (0.045, 0.06), (0.16, 0.002), (0.18, -0.02)], 9, "stuff", axis=ax, caps=False, names="SOOT MORTAR_DARK WHITEWASH_DARK", damp=0, dens=1.0, solid=False,
            decal=lambda c, rgb: mix(rgb, "RUST", ss(0.45, 0.6, c.n(0.06, 551, 3)) * 0.9))
    c0 = S.charts[-1]                                              # seen from below: turn the inner skin round
    c0.nrm = -c0.nrm
    S.box(A(*q) + A(0, 0.05, 0), (0.05, 0.08, 0.05), "stuff", names="COAL SOOT TAR", damp=0, solid=False)


# ================================================================ wires

def thread(S, pts):
    S.tube(pts, 0.0125, 3, "stuff", names="COAL TAR SOOT RUST", caps=False, solid=False, dens=0.16, damp=0, dust=0)


def wires(S, cfg):
    P = {p["id"]: p for p in cfg["poles"]}
    K = {h[0]: h for h in cfg["hooks"]}

    def end(name, side):
        if name in P:
            p = P[name]
            return A(p["x"], 0, p["z"]) + tip(p, side)
        h = K[name]
        return A(h[1], h[2], h[3]) + (A(0.27, 0.06, 0.22 * side) if h[0] == "wall" else A(0, 1.02, 0.0))
    S.frame()                                                      # the last pole leaves its lean behind
    mids = []
    for i, (a, sa, b, sb, sag) in enumerate(cfg["wires"]):
        S.piece("wire%d" % i)
        p, q = end(a, sa), end(b, sb)
        m = A((p[0] + q[0]) / 2, 0, (p[2] + q[2]) / 2)             # the script stands it here
        mids.append([round(float(m[0]), 3), round(float(m[2]), 3)])
        m = A(mids[-1][0], 0, mids[-1][1])
        n = max(3, int(round(np.linalg.norm(q - p) / 1.5)))
        thread(S, [p + (q - p) * t - A(0, 4 * sag * t * (1 - t), 0) - m for t in np.linspace(0, 1, n + 1)])
    with open(HERE_WIRES, "w", encoding="utf8", newline="") as f:
        f.write('{ "_comment": "Written by tools/depot_infra_shapes.py, never by hand: x, z of the middle of each wire of infra.json.",\n  "mid": %s }\n' % json.dumps(mids))
    for i, (a, side, pts) in enumerate(cfg["torn"]):
        S.piece("torn%d" % i)
        pts = [tip(P[a], side)] + [A(*q) for q in pts]
        thread(S, pts)


def hooks(S, cfg):
    S.piece("hook_wall")
    S.box((0.02, 0, 0), (0.03, 0.30, 0.09), "metal", damp=0, **IRON)
    beam(S, (0, 0, 0), (0.30, 0, 0), (0.035, 0.035), mat="metal", damp=0, **IRON)
    beam(S, (0.27, 0, -0.26), (0.27, 0.0, 0.26), (0.03, 0.045), mat="metal", damp=0, **IRON)
    for s in (-1, 1):
        insulator(S, A(0.27, -0.10, 0.22 * s), A(0, 1, 0))
    S.piece("hook_roof")
    S.tube([(0, -0.03, 0), (0.02, 0.92, 0)], 0.024, 5, "metal", damp=0, **IRON)
    S.box((0, 0.01, 0), (0.22, 0.02, 0.22), "metal", rot=(0, 12, 3), damp=0, **IRON)
    insulator(S, A(0.02, 0.86, 0), A(0, 1, 0))


# ================================================================ the pump

def pump(S):
    """A street standpipe of cast iron on a pad that broke in three: the brigade cut the water off, the lever hangs."""
    r = S.rng
    S.piece("pump")
    cast = dict(paint=BLUE, amount=0.62, chips=0.6, decal=flaking, dens=1.3)
    # the pad, three pieces of it, each sunk its own way, a gutter toward the mud
    for pts, y, rx, rz in ((((-0.62, -0.55), (0.02, -0.60), (0.10, 0.05), (-0.60, 0.12)), 0.075, 1.5, -2.5),
                           (((0.06, -0.60), (0.66, -0.50), (0.60, 0.42), (0.14, 0.05)), 0.045, -2.0, -5.0),
                           (((-0.60, 0.17), (0.11, 0.10), (0.57, 0.47), (0.40, 0.60), (-0.52, 0.62)), 0.055, 4.0, 1.0)):
        S.frame((0, y, 0), (rx, 0, rz))
        slab(S, pts, 0.12)
    S.frame()
    S.B = tilt(4.0, 250)
    S.lathe((0, 0.03, 0), [(0.150, 0.0), (0.150, 0.05), (0.110, 0.075), (0.092, 0.12), (0.086, 0.62), (0.105, 0.635), (0.105, 0.675), (0.096, 0.69), (0.100, 0.90), (0.118, 0.915), (0.112, 0.955), (0.072, 1.005), (0.022, 1.025)], 10, "metal", **cast)
    S.tube([(0.07, 0.80, 0), (0.17, 0.815, 0), (0.235, 0.78, 0), (0.25, 0.70, 0)], [0.040, 0.034, 0.032, 0.036], 7, "metal", capmat=("stuff", dict(names="COAL SOOT COAL", dust=0)), **cast)
    S.box((-0.02, 0.995, 0.0), (0.07, 0.10, 0.075), "metal", rot=(0, 0, 8), j=0.004, **cast)      # the fork the lever sits in
    beam(S, (0.02, 1.02, 0.0), (-0.20, 0.955, 0.02), (0.030, 0.038), mat="metal", j=0.003, damp=0, **IRON)
    beam(S, (-0.19, 0.96, 0.02), (-0.30, 0.66, 0.035), (0.030, 0.034), mat="metal", j=0.003, damp=0, **IRON)
    S.frame((0.46, 0.115, -0.60), (84, 38, 0))                       # a pail with its bottom gone, lying where it rolled
    pail = dict(paint=None, amount=0.9, tone=-0.02, dens=1.4)
    S.lathe((0, -0.12, 0), [(0.095, 0.0), (0.100, 0.02), (0.128, 0.25), (0.137, 0.256), (0.134, 0.268)], 9, "metal", caps=False, bump=0.010, **pail)
    S.lathe((0, -0.12, 0), [(0.090, 0.004), (0.124, 0.262)], 9, "metal", caps=False, solid=False, **dict(pail, tone=-0.35))
    S.charts[-1].nrm = -S.charts[-1].nrm
    S.frame()


def slab(S, pts, thick, y=0.0):
    """A broken piece of a slab: any convex outline seen from above, its broken sides showing."""
    q = [A(x, y, z) for x, z in pts]
    c = sum(q) / len(q)
    if np.cross(q[1] - q[0], q[2] - q[1])[1] > 0:                  # the way round that makes the outside the outside
        q = q[::-1]
    if len(q) == 4:
        S.quad(q[0], q[1], q[2], q[3], "concrete", hard="lrtb", decal=old_concrete)
    else:
        for i in range(1, len(q) - 1, 2):
            S.quad(q[0], q[i], q[i + 1], q[min(i + 2, len(q) - 1)], "concrete", hard="", decal=old_concrete)
    for a, b in zip(q, q[1:] + q[:1]):
        d = A(0, -thick, 0) + 0.02 * unit(c - (a + b) / 2)
        S.quad(b, a, a + d, b + d, "concrete", hard="t", decal=old_concrete, dens=0.8)


# ================================================================ the heat channel

EARTH = "MUD GRASS_DARK GRASS_DULL DIRT STRAW"


def clod(S, x, z, L, W, h, seed=1):
    """Earth that has crept over something, grass on it: low, lumpy, its rim under the ground."""
    n = 6
    r = np.random.default_rng(seed)
    g = []
    for i in range(n):
        row = []
        for k in range(n):
            u, v = i / (n - 1) * 2 - 1, k / (n - 1) * 2 - 1
            q = max(0.0, 1 - np.hypot(u, v) ** 1.6)
            j = 0.06 * (q > 0)
            row.append(A(x + v * L / 2 + r.normal(0, j), -0.03 + (h + 0.03) * q * r.uniform(0.7, 1.05), z + u * W / 2 + r.normal(0, j)))
        g.append(row)
    S.grid(g, "stuff", names=EARTH, big=0.9, grit=0.6, cell=0.10, rim=0, dust=0, damp=0.15, dens=0.8, dirt=0.3)


def channel(S, cfg):
    """Cast troughs with lids, laid end to end from the water tower to the station and sunk since, each its own way; two lagged pipes."""
    r = S.rng
    for i, e in enumerate(cfg["channel"]):
        S.piece("channel%d" % i)
        L, sink = e["len"], e["sink"]                              # sink = how far the west and the east end have gone down
        S.frame((0, -(sink[0] + sink[1]) / 2, 0), (e.get("roll", 0), 0, np.degrees(np.arctan2(sink[0] - sink[1], L))))
        old = dict(decal=old_concrete, dens=0.85)
        for s in (-1, 1):
            S.box((0, 0.05, s * 0.45), (L, 0.24, 0.09), "concrete", j=0.012, skip="-y", rot=(s * r.uniform(0, 4), 0, 0), **old)
        for s, q in ((-1, 0.0), (1, 0.12)):                        # flow and return: the return one hangs lower, stripped more
            pts = [(-L / 2 - 0.02, 0.085 - q * 0.1, s * 0.17), (r.uniform(-0.3, 0.3), 0.07 - q * 0.1, s * 0.18 + r.normal(0, 0.02)), (L / 2 + 0.02, 0.085, s * 0.17)]
            S.tube(pts, 0.072 - q * 0.12, 8, "lagging", torn=0.45 + q * 2, bump=0.006, dens=0.9, damp=0.3, dust=0.5)
        S.quad((-L / 2, 0.03, -0.41), (L / 2, 0.03, -0.41), (L / 2, 0.03, 0.41), (-L / 2, 0.03, 0.41), "stuff", names="COAL MUD SOOT CINDER DIRT", hard="", dens=0.5, dust=0, damp=0)
        n = len(e["lids"])
        w = L / n
        for k, kind in enumerate(e["lids"]):
            x = -L / 2 + w * (k + 0.5)
            y = 0.196
            if kind == "ok":
                S.box((x + r.normal(0, 0.012), y + abs(r.normal(0, 0.006)), r.normal(0, 0.015)), (w - 0.025, 0.052, 1.03), "concrete", rot=(r.normal(0, 1.3), r.normal(0, 1.8), r.normal(0, 1.3)), j=0.008, skip="-y", **old)
            elif kind == "slid":
                S.box((x + 0.06, y - 0.045, 0.40), (w - 0.03, 0.052, 1.03), "concrete", rot=(11, 9, 2), j=0.008, **old)
            elif kind == "broken":                                 # snapped in the middle, both halves hang into the trough
                S.box((x, y - 0.045, -0.275), (w - 0.03, 0.05, 0.50), "concrete", rot=(17, 2, 0), j=0.014, **old)
                S.box((x + 0.03, y - 0.07, 0.30), (w - 0.05, 0.05, 0.42), "concrete", rot=(-24, -5, 3), j=0.016, **old)
            else:                                                  # gone: rags of the lagging hang over the pipe
                for _ in range(2):
                    q = A(x + r.uniform(-0.15, 0.15), 0.13, r.choice([-1, 1]) * 0.17)
                    S.box(q, (r.uniform(0.10, 0.2), 0.012, r.uniform(0.16, 0.24)), "stuff", rot=(r.uniform(-25, 25), r.uniform(0, 60), r.uniform(-15, 15)), j=0.02, names="COAL SOOT WOOD_DARK WOOL_DARK", dens=1.1, damp=0, solid=False)
        S.frame()
        for c in e.get("earth", []):
            clod(S, *c, seed=i * 7 + len(S.charts))


def well(S):
    """One concrete ring, sunk to one side, boards rotting over it. No iron lid: those are worth money and this is not."""
    r = S.rng
    S.piece("well")
    S.frame((0, 0, 0))
    S.B = tilt(5.0, 210)
    S.tube([(0, y, 0) for y in (-0.10, 0.02, 0.46, 0.475)] , [0.505, 0.50, 0.497, 0.485], 14, "concrete", caps=False, decal=old_concrete, bump=0.004)
    rim = lambda q, y: [A(q * np.cos(a), y, q * np.sin(a)) for a in np.linspace(0, 2 * np.pi, 15)]
    S.grid([rim(0.405, 0.472), rim(0.485, 0.475)], "concrete", decal=old_concrete)
    S.grid([rim(0.400, 0.10), rim(0.405, 0.472)], "stuff", names="COAL TAR SOOT CONCRETE_DARK", dens=0.6)
    S.quad((-0.40, 0.10, -0.40), (0.40, 0.10, -0.40), (0.40, 0.10, 0.40), (-0.40, 0.10, 0.40), "stuff", names="COAL COAL DITCH_WATER COAL", hard="", dens=0.5, dust=0)
    for z, L, x, ang, rz, w in ((-0.36, 0.72, 0.02, 4, 0, 0.17), (-0.17, 1.06, -0.03, -3, 1, 0.18), (0.24, 1.10, 0.05, 6, -1, 0.19), (0.40, 0.66, -0.06, -8, 2, 0.13)):
        S.box((x, 0.493 + r.uniform(0, 0.01), z), (L, 0.030, w), "wood", rot=(r.normal(0, 2), ang, rz), j=0.010, tone="rot", damp=0, dens=1.1, decal=swallowed(0.8))
    S.box((-0.30, 0.42, 0.03), (0.46, 0.028, 0.16), "wood", rot=(4, 8, -19), j=0.012, tone="rot", damp=0, dens=1.1, decal=swallowed(0.7))   # broke when somebody trod on it
    S.box((0.13, 0.52, 0.05), (0.09, 0.028, 0.95), "wood", rot=(0, 14, 0), j=0.010, tone="old", damp=0, dens=1.1, decal=swallowed(0.5))
    S.frame()


# ================================================================ sleepers put to use

def tarred(c, rgb):
    """An old sleeper: creosote gone grey on top, black below, the pale print of a rail plate with its bolt holes near each end."""
    rgb = mix(rgb, ramp(0.35 + 0.7 * (c.n(0.10, 561, 3) - 0.4) + 0.25 * (c.fine - 0.5), "TAR SOOT CINDER MORTAR_DARK DIRT".split()), 0.6 * ss(0.75, 0.35, c.n(0.3, 562, 3)))
    if c.ch.grain == "u" and c.w > 1.5:
        for u in (0.40, c.w - 0.44):
            rgb = mix(rgb, "RUST", c.rect(u - 0.12, 0.02, u + 0.12, c.h - 0.02, 0.035) * ss(0.35, 0.65, c.n(0.06, 563, 2)) * 0.45)
            rgb = mix(rgb, "COAL", sum(c.disc(u + s, c.h * q, 0.014) for s, q in ((-0.07, 0.3), (0.07, 0.7))))
        crack = [[(c.w * a, c.h * b), (c.w * (a + 0.2), c.h * (b + 0.06)), (c.w * (a + 0.38), c.h * (b - 0.03))] for a, b in ((0.05, 0.45), (0.5, 0.6))]
        rgb = mix(rgb, "COAL", c.strokes(crack, 0.010) * 0.9)
    return swallowed(0.42)(c, rgb)


def crossing(S):
    S.piece("crossing")
    r = S.rng
    for k, (x, z, ry, y) in enumerate(((-0.41, 0.05, 1.5, 0.045), (-0.13, -0.07, -1.0, 0.040), (0.43, 0.02, -3.0, 0.036))):    # the third of four is gone
        S.box((x, y, z), (0.245, 0.15, 2.72), "wood", rot=(r.normal(0, 0.4), ry, r.normal(0, 1.5)), j=0.014, skip="-y", tone="dark", damp=0.2, decal=tarred)
    beam(S, (0.02, 0.02, 0.9), (0.27, 0.03, 0.62), (0.05, 0.11), tone="rot", decal=swallowed(0.8))       # what is left of it


def steps(S, cfg):
    r = S.rng
    for i, (x, z, ry, roll, L) in enumerate(cfg["steps"]):
        S.piece("step%d" % i)
        S.frame((0, 0.0, 0), (0, ry, roll))
        S.tube([(-L / 2, -0.012, 0), (0, r.uniform(-0.01, 0.0), 0), (L / 2, -0.012, 0)], [0.092, 0.098, 0.088], 7, "wood", tone="dark", bump=0.008, damp=0, decal=lambda c, rgb: swallowed(0.65)(c, grey_wood(c, rgb)))
        beam(S, (L * 0.36, -0.2, 0.12), (L * 0.36 + 0.02, 0.085 - 0.05 * (i % 2), 0.13), (0.05, 0.05), tone="rot", damp=0, decal=swallowed(0.4))      # the peg that holds it
        S.frame()


def bench(S):
    """A sleeper on two stumps of brick, and what is left at the foot of it by somebody who sat here looking at the trains."""
    r = S.rng
    S.piece("bench")
    for x in (-0.62, 0.60):
        for k in range(5):
            for s in (-1, 1):
                a = (x + 0.063 * s, -0.115 + 0.075 * k, r.normal(0, 0.006)) if k % 2 else (x, -0.115 + 0.075 * k, 0.064 * s)
                S.box(A(*a) + A(r.normal(0, 0.006), 0, 0), (0.12, 0.066, 0.25) if k % 2 else (0.25, 0.066, 0.12), "brick", rot=(0, r.normal(0, 2.5), 0), j=0.004, skip="-y", dens=0.9, damp=0.5, decal=lambda c, rgb: mix(rgb * 0.82, "MOSS", ss(0.62, 0.7, c.n(0.06, 571, 2)) * 0.6))
    S.box((0, 0.300 + 0.0, 0), (1.92, 0.15, 0.245), "wood", rot=(1.5, 1.0, 1.2), j=0.012, tone="dark", damp=0, decal=tarred)
    S.piece("butts")                                               # on its own spot, so it follows the slope
    S.frame((0, 0, 0), (0, 0, -3.5))
    S.lathe((0.16, -0.02, 0.02), [(0.042, 0), (0.042, 0.088), (0.038, 0.088), (0.034, 0.02), (0.003, 0.018)], 8, "metal", axis=(0.12, 1, 0.1), caps=False, amount=0.95, dens=1.8, damp=0.4)
    for i, (x, z, a) in enumerate(((0.0, -0.03, 20), (0.07, 0.08, 75), (-0.07, 0.04, -30), (-0.40, 0.01, 50), (0.26, 0.11, 10))):
        S.box((x, 0.004, z), (0.034, 0.010, 0.010), "stuff", rot=(0, a, 0), names="WALLPAPER_LIGHT PAPER WHITEWASH_DARK" if i % 2 else "WOOL_DARK WALLPAPER PAPER", dens=2.0, damp=0, dirt=0.4, solid=False)
    S.frame()


def post(S):
    """A picket post of the line: concrete, whitewash coming off in shells, the number painted by hand on both sides."""
    S.piece("post")
    S.frame()
    S.B = tilt(4.0, 235)

    def skin(c, rgb):
        rgb = old_concrete(c, rgb)
        y = c.P[..., 1]
        hold = 0.65 * c.n(0.10, 581, 3) + 0.35 * c.n(0.03, 582, 2) + 0.35 * ss(0.45, 0.10, y) + 0.10 * ss(0.02, 0, c.edge)
        plate = (c.u > c.w * 0.12) & (c.u < c.w * 0.88) & (c.v > 0.09) & (c.v < 0.31) & (c.face in ("+x", "-x"))
        on = (hold - 0.16 * plate < 0.60).astype(float) * (y > 0.12)
        rgb = mix(rgb, ramp(0.5 + 0.7 * (c.n(0.12, 583, 2) - 0.5) + 0.25 * (c.fine - 0.5), ["WHITEWASH_DARK", "SILICATE_LIGHT", "WHITEWASH_LIGHT"]), on)
        rgb = mix(rgb, "TAR", np.clip(on - np.roll(on, 2, 0), 0, 1) * 0.6)
        if c.face in ("+x", "-x"):
            mark = c.text("7", c.w * 0.27, 0.125, 0.10, 0.024, 4, 0.01)
            rgb = mix(rgb, "COAL", mark * (c.n(0.03, 584, 2) < 0.72) * 0.95)
        return rgb
    S.box((0, 0.44, 0), (0.15, 1.12, 0.19), "concrete", j=0.006, skip="-y", decal=skin, dens=1.3)
    S.box((0, 1.025, 0), (0.15, 0.055, 0.19), "concrete", taper=A(0.45, 0.6), j=0.004, skip="-y", decal=skin, dens=1.3)
    S.frame()


# ================================================================ where the garage men played

def drum(S):
    S.piece("drum")
    r = S.rng

    def round_(c, rgb):
        """The boards of a flange, its three bolts, the ring the cable wore, bottle rings on top."""
        if c.face.startswith("cap"):
            q = (c.u + 0.01 * (c.n(0.2, 591) - 0.5)) / 0.155
            k = np.floor(q)
            tone = 0.80 + 0.34 * kit._hash(k, k * 0, k * 0, 11)
            rgb = rgb * tone[..., None]
            rgb = mix(rgb, "COAL", ((q % 1) < 0.055) * 0.9)
            for a in (0.4, 2.5, 4.6):
                rgb = mix(rgb, "RUST", ss(0.034, 0.018, np.hypot(c.u - c.w / 2 - 0.2 * np.cos(a), c.v - c.h / 2 - 0.2 * np.sin(a))) * 0.9)
            rgb = mix(rgb, "COAL", c.disc(c.w / 2, c.h / 2, 0.048))
            for a, b in ((0.31, 0.62), (0.68, 0.36), (0.60, 0.72)):
                rgb = mix(rgb, "TAR", c.ring(a * c.w, b * c.h, 0.036, 0.008) * (c.fine > 0.35) * 0.6)
            return mix(rgb, "MORTAR_DARK", ss(0.5, 0.75, 0.6 * c.n(0.16, 592, 3) + 0.4 * c.n(0.03, 594, 2)) * 0.4)
        return rgb
    S.B = tilt(2.2, 300)
    wood = dict(tone="old", decal=round_, damp=0.25)
    S.lathe((0, 0.0, 0), [(0.58, -0.02), (0.585, 0.055)], 16, "wood", dens=0.8, **wood)
    S.lathe((0, 0.05, 0), [(0.27, 0), (0.27, 0.51)], 10, "wood", tone="grey", caps=False, dens=0.8,
            decal=lambda c, rgb: mix(rgb, "COAL", (((c.u / 0.14) % 1) < 0.08) * 0.85))
    S.lathe((0, 0.56, 0), [(0.585, 0), (0.58, 0.058)], 16, "wood", **wood)
    t = 0.619
    bone = dict(names="STRAW PAPER SILICATE_LIGHT", dens=2.6, damp=0, dust=0.5, solid=False)

    def pips(own):
        def f(c, rgb):
            if c.face != "+y":
                return mix(rgb, "WOOL_DARK", 0.4 + 0 * c.u)
            q = np.random.default_rng(own)
            rgb = mix(rgb, "SOOT", (np.abs(c.u - c.w / 2) < 0.0022).astype(float))
            for h in (0.25, 0.75):
                for a, b in (((-.12, -.25), (.12, .25), (0, 0), (.12, -.25), (-.12, .25))[:int(q.integers(0, 6))]):
                    rgb = mix(rgb, "COAL", c.disc((h + a) * c.w, (0.5 + b) * c.h, 0.0035))
            return rgb
        return f
    x, z, d = -0.27, 0.10, 0.0                                     # a game nobody finished: the row bends as such rows do
    for i, turn_ in enumerate((0, 0, 0, 90, 0, 0, -90, 0)):
        d += turn_
        k = A(np.cos(np.radians(d)), 0, np.sin(np.radians(d)))
        x, z = x + k[0] * 0.030, z + k[2] * 0.030
        S.box((x, t + 0.006, z), (0.056, 0.012, 0.028), "stuff", rot=(0, -d + r.normal(0, 5), 0), decal=pips(i), **bone)
        x, z = x + k[0] * 0.030, z + k[2] * 0.030
    for i, (a, b, c_) in enumerate(((0.33, -0.20, 40), (0.37, -0.14, 65), (0.30, -0.27, 15), (-0.34, -0.22, 100))):
        S.box((a, t + 0.006, b), (0.056, 0.012, 0.028), "stuff", rot=(0, c_, 0), decal=pips(20 + i), **bone)
    S.lathe((0.12, t, 0.30), [(0.034, 0), (0.036, 0.02), (0.036, 0.145), (0.014, 0.195), (0.013, 0.245), (0.016, 0.25)], 7, "stuff", names="OIL_GREEN_DARK GAS_BOTTLE_GREEN MOSS", dens=1.8, big=0.3, damp=0, dust=1.6, caps=False,
            decal=lambda c, rgb: mix(rgb, "MORTAR_DARK", 0.35 + 0.4 * ss(0.4, 0.7, c.n(0.05, 593, 2))))
    S.frame()
    slat = lambda c, rgb: swallowed(0.3)(c, mix(rgb, "COAL", ((c.v % 0.105) < 0.014) * 0.95)) if c.face not in ("+y", "-y") else swallowed(0.3)(c, mix(rgb, "COAL", ((c.v % 0.088) < 0.008) * 0.9))
    for i, (sz, rot, y) in enumerate((((0.42, 0.36, 0.34), (2, 0, -3), 0.165), ((0.50, 0.30, 0.36), (0, 0, 4), 0.135), ((0.40, 0.36, 0.40), (0, 0, 84), 0.175))):
        S.piece("crate%d" % i)
        S.box((0, y, 0), sz, "wood", rot=rot, tone=("grey", "old", "rot")[i], j=0.012, skip="-y" if i < 2 else "", decal=slat, damp=0.6)
        for s in (-1, 1):
            beam(S, (s * sz[0] * 0.44, 0.02, 0.5 * sz[2] + 0.008), (s * sz[0] * 0.44, y * 2 - 0.01, 0.5 * sz[2] + 0.010), (0.016, 0.05), tone="rot") if i < 2 else None


def infra(S):
    cfg = data()
    poles(S, cfg)
    wires(S, cfg)
    hooks(S, cfg)
    pump(S)
    channel(S, cfg)
    well(S)
    crossing(S)
    steps(S, cfg)
    bench(S)
    post(S)
    drum(S)
    depot_infra_hut.site(S, cfg)
    for part in S.parts:                                            # grime() was made for a wet cellar: near the floor its mould turns everything into camouflage
        if part["mat"] in ("concrete", "wood"):
            part["o"]["damp"] = min(part["o"].get("damp", 0.12), 0.12)
    for name in {c.part["piece"] for c in S.charts} - {s[3] for s in S.solids}:   # the bake asks every piece for its solid parts
        S.solids.append((A(0, -9, 0), np.eye(3), A(0.01, 0.01, 0.01), name))
