"""Small dead infrastructure that ties depot 6 together (#1147), set "infra" of bake_depot_props.py: a line of wooden poles, a heat
channel, a street pump and the like, all given up long ago. Placed by scripts/depot6/depot6_infra.gd from data/depot6/infra.json, which
also says where the poles stand, how they lean and which wire goes where (read here). Every piece stands round its own 0, 0; x east,
y up, z = the map's z (north). Nothing is straight, nothing is new, nothing is fresh.
"""
import json
import os
import numpy as np
import cellar_props_kit as kit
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
    """Cast long ago: moss on what lies flat, black foot, pits with gravel in them, one rusty bar bleeding through."""
    y = c.P[..., 1]
    up = np.clip(c.N[..., 1], 0, 1)
    rgb = rgb * (0.80 + 0.12 * up)[..., None]
    rgb = mix(rgb, ramp(c.n(0.035, 511), ["TAR", "DIRT", "SILICATE_DARK"]), ss(0.64, 0.70, c.n(0.11, 512, 3)) * 0.8)
    rgb = mix(rgb, "RUST", ss(0.70, 0.80, c.n((0.05, 2.0, 0.05), 513)) * (1 - up) * 0.7)
    rgb = mix(rgb, ramp(c.fine, ["GRASS_DARK", "MOSS", "MOSS", "GRASS_DULL"]), ss(0.50, 0.62, c.n(0.13, 514, 3) + 0.12 * up) * (0.35 + 0.5 * up))
    return mix(rgb, "MUD", ss(0.16, 0.0, y + 0.10 * (c.n(0.10, 515, 2) - 0.5)) * 0.7)


def porcelain(c, rgb):
    rgb = mix(rgb, "TAR", ss(0.55, 0.72, c.n(0.05, 521, 2)) * 0.75)
    return mix(rgb, "RUST", ss(0.03, 0.0, c.h - c.v) * 0.8)


def flaking(c, rgb):
    """Cast iron painted many times by the same brigade: rust under the shoulder and where the hand and the water went."""
    y = c.P[..., 1]
    rgb = mix(rgb, "SOOT", ss(0.58, 0.72, c.n((0.05, 0.8, 0.05), 531, 2)) * 0.55)
    return mix(rgb, ramp(c.fine, ["RUST", "SOOT", "OXIDE_RED"]), ss(0.42, 0.10, y + 0.22 * (c.n(0.08, 532, 3) - 0.5)) * 0.75)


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
        S.tube([A(0, 0.03, 0), d * L * 0.5 + A(0, 0.0, 0), d * L], [0.105, 0.098, 0.088], 7, "wood", tone="dark", bump=0.007, dens=0.8, decal=lambda c, rgb: swallowed(0.75)(c, grey_wood(c, rgb)))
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
    rgb = mix(rgb, ramp(0.35 + 0.8 * (c.n(0.3, 542, 3) - 0.4), ["LOCUST_POD", "MORTAR_DARK", "DIRT", "SILICATE_DARK"]), 0.6 + 0 * split)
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


def infra(S):
    cfg = data()
    poles(S, cfg)
    wires(S, cfg)
    hooks(S, cfg)
    pump(S)
    for name in {c.part["piece"] for c in S.charts} - {s[3] for s in S.solids}:   # the bake asks every piece for its solid parts
        S.solids.append((A(0, -9, 0), np.eye(3), A(0.01, 0.01, 0.01), name))
