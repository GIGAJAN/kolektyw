"""What stands dead along the way through the wagon graveyard of depot 6 (#1154), set "infra_north" of bake_depot_props.py: a water crane
for steam engines, two more poles of the old line, the spot where somebody cut up the side of a wagon, a pump trolley thrown off the
rails, a cold fire drum with a bench. A set of its own, so the picture of the set "infra" (#1147) stays as it is. Placed by
scripts/depot6/depot6_infra.gd from "north" in data/depot6/infra.json, which also says how the poles lean and where the wires go.
Every piece stands round its own 0, 0; x east, y up, z = the map's z (north). None of it works, and none of it is worth carrying off.
"""
import json
import os
import numpy as np
import depot_infra_shapes as old
from cellar_props_kit import A, mix, ramp, ss, unit
from cellar_props_shapes import beam
from depot_infra_shapes import IRON, clod, grey_wood, old_concrete, slab, tilt
from depot_wild_shapes import swallowed
from plots_shapes import BLUE

WIRES = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "data", "depot6", "infra_north_wires.json")
BLACK = ("SOOT", "TAR")                                            # tar varnish, as on the tank wagons
RED = ("OXIDE_RED", "BRICK_SOOT")


def settle(S, make, sink):
    """Lays something down so that its lowest corner is `sink` m under the ground."""
    c0, s0 = len(S.charts), len(S.solids)
    make()
    down = min(float(c.pts[..., 1].min()) for c in S.charts[c0:]) + sink
    for c in S.charts[c0:]:
        c.pts = c.pts - A(0, down, 0)
        if c.disc:
            c.disc = dict(c.disc, c=c.disc["c"] - A(0, down, 0))
    S.solids[s0:] = [(q - A(0, down, 0), b, h, n) for q, b, h, n in S.solids[s0:]]


def patchy(k=0.5):
    """Tar varnish over cast iron: whole under the rims, gone in plates where the water ran, a green foot."""
    def f(c, rgb):
        y = c.P[..., 1]
        rgb = mix(rgb, ramp(c.fine, ["RUST", "GUARD_BOOTS", "SOOT"]), ss(0.50, 0.62, c.n((0.10, 0.9, 0.10), 611, 3)) * k)
        rgb = mix(rgb, "RUST_BRIGHT", ss(0.70, 0.80, c.n((0.05, 1.2, 0.05), 612, 2)) * 0.35)
        return mix(rgb, ramp(c.fine, ["GRASS_DARK", "MOSS"]), ss(0.42, 0.05, y + 0.25 * (c.n(0.09, 613, 2) - 0.5)) * ss(0.45, 0.6, c.n(0.05, 614, 2)) * 0.7)
    return f


# ================================================================ the water crane

def crane(S):
    """A cast column with a swinging spout: it once filled the tenders. The spout stopped a little short of the track, its canvas sleeve in rags."""
    S.piece("crane")
    cast = dict(paint=BLACK, amount=0.55, chips=0.7, decal=patchy(), dens=0.95, damp=0.2)
    S.frame((0, 0.02, 0), (0.8, 0, -1.2))
    slab(S, ((-0.52, -0.44), (0.50, -0.47), (0.54, 0.30), (-0.46, 0.36)), 0.14, 0.03)
    S.frame()
    S.B = tilt(1.6, 150)
    prof = [(0.27, 0.02), (0.27, 0.07), (0.185, 0.10), (0.170, 0.16), (0.160, 0.55), (0.178, 0.57), (0.178, 0.62), (0.150, 0.64), (0.128, 1.95), (0.150, 1.98), (0.150, 2.05), (0.125, 2.08),
            (0.125, 2.42), (0.165, 2.46), (0.170, 2.66), (0.140, 2.72), (0.120, 2.95), (0.055, 3.04), (0.020, 3.12)]
    S.lathe((0, 0, 0), prof, 12, "metal", bump=0.004, **cast)
    for k in range(6):                                             # the bolts of the foot
        a = k * np.pi / 3 + 0.2
        S.box((0.235 * np.cos(a), 0.085, 0.235 * np.sin(a)), (0.045, 0.04, 0.045), "metal", rot=(0, 30 * k, 0), damp=0, skip="-y", solid=False, **IRON)
    out = unit(A(-0.24, 0, 1))                                     # it was left swung a little aside
    up = A(0, 1, 0)
    S.tube([out * 0.10 + up * 2.58, out * 0.55 + up * 2.60, out * 1.25 + up * 2.63, out * 1.62 + up * 2.62, out * 1.80 + up * 2.52, out * 1.86 + up * 2.30], [0.105, 0.092, 0.088, 0.088, 0.090, 0.095], 9, "metal",
           bump=0.003, capmat=("stuff", dict(names="COAL SOOT TAR", dust=0)), **cast)
    S.tube([out * 0.52 + up * 2.60, out * 0.57 + up * 2.602], 0.128, 9, "metal", **cast)                           # a flange
    S.tube([out * 1.852 + up * 2.33, out * 1.858 + up * 2.30], 0.120, 9, "metal", **cast)
    for a, b in ((up * 3.00, out * 1.30 + up * 2.72), (-out * 0.02 + up * 3.00, -out * 0.52 + up * 2.62)):          # tie rod, and the arm of the weight
        beam(S, a, b, (0.028, 0.028), mat="metal", damp=0, dens=0.8, **IRON)
    S.lathe(-out * 0.52 + up * 2.44, [(0.10, 0.0), (0.115, 0.03), (0.115, 0.19), (0.09, 0.22)], 8, "metal", bump=0.004, **cast)
    for i, (s, L, w) in enumerate(((0.07, 0.42, 0.09), (-0.05, 0.24, 0.11), (0.00, 0.55, 0.06))):                   # what is left of the sleeve
        side = np.cross(out, up)
        q = out * (1.86 + s * 0.8) + side * (0.075 * (i - 1)) + up * (2.30 - L / 2)
        S.box(q, (w, L, 0.012), "stuff", rot=(6 * (i - 1), 25 * i, 5 - 4 * i), j=0.018, names="SOOT MORTAR_DARK WOOL_DARK DIRT", dens=1.0, damp=0, solid=False)
    x, z = (out * 1.66)[[0, 2]]                                    # the chain it was pulled round by
    y = 2.52
    for k in range(13):
        S.box((x + 0.006 * np.sin(k), y - 0.05 - 0.074 * k, z), (0.034, 0.078, 0.010), "metal", rot=(0, 90 * (k % 2) + 8 * k, 3 * np.sin(k * 1.7)), damp=0, dens=1.0, solid=False, **IRON)
    S.tube([(x - 0.07, y - 1.07, z), (x, y - 1.03, z), (x + 0.07, y - 1.07, z), (x, y - 1.13, z)], 0.010, 4, "metal", closed=True, damp=0, solid=False, **IRON)
    # the valve on its south side, the wheel with a piece broken out
    S.tube([(0.0, 0.92, -0.12), (0.0, 0.92, -0.27)], 0.045, 7, "metal", **cast)
    ring = [(0.15 * np.cos(a), 0.92 + 0.15 * np.sin(a), -0.30) for a in np.radians(np.linspace(70, 350, 9))]
    S.tube(ring, 0.013, 5, "metal", damp=0, solid=False, **IRON)
    for a in np.radians((95, 215, 335)):
        beam(S, (0, 0.92, -0.29), (0.15 * np.cos(a), 0.92 + 0.15 * np.sin(a), -0.30), (0.014, 0.022), mat="metal", damp=0, **IRON)
    S.frame()


# ================================================================ poles and their wires

def line(S, cfg):
    old.poles(S, cfg["north"])
    S.frame()                                                      # the last pole leaves its lean behind
    P = {p["id"]: p for p in cfg["poles"] + cfg["north"]["poles"]}
    mids = []
    for i, (a, sa, b, sb, sag) in enumerate(cfg["north"]["wires"]):
        S.piece("north_wire%d" % i)
        p, q = (A(P[n]["x"], 0, P[n]["z"]) + old.tip(P[n], s) for n, s in ((a, sa), (b, sb)))
        mids.append([round(float(p[0] + q[0]) / 2, 3), round(float(p[2] + q[2]) / 2, 3)])
        m = A(mids[-1][0], 0, mids[-1][1])
        n = max(3, int(round(np.linalg.norm(q - p) / 1.5)))
        old.thread(S, [p + (q - p) * t - A(0, 4 * sag * t * (1 - t), 0) - m for t in np.linspace(0, 1, n + 1)])
    with open(WIRES, "w", encoding="utf8", newline="") as f:
        f.write('{ "_comment": "Written by tools/depot_infra_north_shapes.py, never by hand: x, z of the middle of each wire of infra.json north.",\n  "mid": %s }\n' % json.dumps(mids))
    for i, (a, side, pts) in enumerate(cfg["north"]["torn"]):
        S.piece("north_torn%d" % i)
        old.thread(S, [old.tip(P[a], side)] + [A(*q) for q in pts])


# ================================================================ where a wagon side was cut up

def plate(own, text=""):
    """A piece of a wagon side: flat red paint going to rust, its rim burnt blue-black by the torch and crusted with slag, half grown over."""
    def f(c, rgb):
        if c.face not in ("+y", "-y"):
            return mix(rgb, ramp(c.fine, ["COAL", "RUST", "GUARD_BOOTS"]), 0.8)
        if text:
            mark = c.text(text, c.w * 0.10, c.h * 0.30, 0.26, 0.055, own, 0.01)
            rgb = mix(rgb, ramp(c.fine, ["WHITEWASH_DARK", "SILICATE_DARK"]), mark * (c.n(0.06, 620 + own, 3) < 0.56) * 0.9)
        rim = c.edge + 0.05 * (c.n(0.05, 621 + own, 2) - 0.5)
        rgb = mix(rgb, ramp(c.fine, ["RUST", "GUARD_BOOTS", "BRICK_SOOT"]), ss(0.13, 0.07, rim) * 0.75)
        rgb = mix(rgb, ramp(c.fine, ["COAL", "TAR", "LEAD_GREY"]), ss(0.040, 0.026, rim) * 0.9)
        lie = ss(0.52, 0.66, c.n(0.30, 622 + own, 4))
        rgb = mix(rgb, ramp(c.fine, ["MUD", "RUST", "SOOT", "MORTAR_DARK"]), lie * 0.75)
        return mix(rgb, ramp(c.fine, ["GRASS_DARK", "MOSS", "GRASS_DULL"]), ss(0.60, 0.70, c.n(0.09, 623 + own, 3) - 0.5 * ss(0.02, 0.22, c.edge) * 0.4) * 0.7)
    return f


def cutter(S):
    r = S.rng
    S.piece("cutter")
    skin = dict(paint=RED, amount=0.50, damp=0.2, dust=0.15)
    for z, L in ((-0.42, 1.9), (0.44, 1.7)):                       # laid on two sleepers, as one does so that the torch has air under it
        S.box((-0.25, 0.045, z), (L, 0.15, 0.23), "wood", rot=(0, r.normal(0, 4), 0), j=0.012, skip="-y", tone="dark", damp=0.2, decal=old.tarred)
    y = 0.13
    for i, (x, z, w, d, a, rx, rz, text) in enumerate(((-0.45, 0.02, 1.25, 1.42, 6, 0.5, -1.0, ""), (0.05, -0.10, 1.10, 1.30, -14, -1.5, 1.5, "57"), (-0.52, 0.12, 0.86, 1.18, 21, 1.5, 2.0, ""), (-0.30, -0.12, 0.92, 0.74, -33, -2.0, 1.0, "3"))):
        S.frame((x, y, z), (rx, a, rz))
        S.box((0, 0, 0), (w, 0.016, d), "metal", j=0.022, decal=plate(i, text), dens=0.9, **skin)
        if i in (0, 2):                                            # a rib is still riveted to it, cut off with the plate
            beam(S, (w * 0.22, 0.035, -d / 2 + 0.03), (w * 0.24, 0.035, d / 2 - 0.05), (0.055, 0.075), mat="metal", damp=0, dens=0.8, **IRON)
        y += 0.045 if i % 2 else 0.085
    S.frame((1.12, 0.05, 0.55), (-7, 38, 4))                       # one lies where it dropped, a corner in the ground
    S.box((0, 0, 0), (1.05, 0.016, 0.92), "metal", j=0.03, decal=plate(7, "0"), dens=0.9, **skin)
    S.frame()
    for x, z, a, L in ((0.95, -0.72, 20, 0.62), (1.25, -0.45, 75, 0.45), (-1.35, -0.75, -35, 0.55)):                 # narrow strips
        d = old.flat(a) * L / 2
        beam(S, A(x, 0.02, z) - d, A(x, 0.035, z) + d, (0.014, 0.09), mat="metal", j=0.012, damp=0, solid=False, **IRON)
    # two bottles, long empty: the necks are off, one has its foot cut away, both have sunk where they lie
    for (x, z, a, L, paint, cut) in ((-1.42, 0.42, 72, 1.30, BLUE, False), (0.15, 1.22, -12, 0.98, ("WHITEWASH_DARK", "SILICATE_DARK"), True)):
        S.frame((x, 0.055, z), (0, a, -1.5))
        q = 0.108
        prof = [(q, 0.0), (q, L * 0.5), (q, L - 0.17), (q * 0.90, L - 0.09), (q * 0.55, L - 0.025), (0.036, L), (0.036, L + 0.035)]
        S.lathe((-L / 2, 0, 0), prof, 9, "metal", axis=(1, 0, 0), paint=paint, amount=0.80, bump=0.003, damp=0.3, dens=0.95, decal=lambda c, rgb: swallowed(0.55)(c, rgb),
                capmat=("stuff", dict(names="COAL SOOT TAR" if cut else "SOOT GUARD_BOOTS RUST", dust=0)))
    S.frame()
    hose = dict(names="COAL TAR SOOT WOOL_DARK", caps=True, solid=False, dens=0.7, damp=0.2)
    for pts in (((-1.17, -0.22), (-1.08, -0.62), (-1.35, -0.98), (-1.02, -1.18), (-0.62, -1.02)), ((-0.46, -0.98), (-0.08, -0.86), (0.22, -1.05), (0.55, -0.98)), ((0.67, 1.12), (0.95, 1.22), (1.12, 1.45))):    # perished: in three pieces
        S.tube([(x, 0.014 + 0.004 * (k % 2), z) for k, (x, z) in enumerate(pts)], 0.015, 5, "stuff", **hose)
    clod(S, -1.55, 0.62, 0.9, 0.5, 0.10, 31)
    clod(S, 1.62, 0.72, 0.8, 0.7, 0.09, 32)


# ================================================================ the pump trolley

def trolley(S):
    """Two men and a lever, twelve kilometres an hour. It lies on its side, one wheel gone, boards rotted out of the deck."""
    S.piece("trolley")
    r = S.rng
    iron = dict(paint=BLACK, amount=0.75, damp=0.1)

    def make():
        S.frame((0, 0, 0), (-104, 14, 0))
        for z in (-0.50, 0.50):                                    # the frame under the deck
            beam(S, (-0.98, -0.02, z), (0.98, -0.02, z), (0.09, 0.12), tone="dark", j=0.006, damp=0, decal=swallowed(0.4))
        for x in (-0.92, 0.0, 0.92):
            beam(S, (x, -0.03, -0.56), (x, -0.03, 0.56), (0.09, 0.09), tone="dark", j=0.006, damp=0, decal=swallowed(0.4))
        for k in range(12):
            if k in (3, 7, 8):                                     # three boards are gone
                continue
            x = -0.90 + 0.164 * k
            cut = r.uniform(0.0, 0.30) if k in (2, 9) else 0.0
            S.box((x, 0.055, -cut / 2), (0.150, 0.032, 1.24 - cut), "wood", rot=(0, r.normal(0, 0.8), 0), j=0.007, tone=("rot", "dark", "old")[k % 3], damp=0, dust=0.1, dens=0.95, decal=lambda c, rgb: swallowed(0.35)(c, mix(grey_wood(c, rgb), ramp(c.n((0.05, 0.05, 0.6), 631, 2), ["TAR", "WOOD_DARK", "MORTAR_DARK"]), 0.55)))
        for i, x in enumerate((-0.62, 0.62)):
            S.tube([(x, -0.17, -0.80), (x, -0.17, 0.80)], 0.028, 6, "metal", **iron)
            for z in (-0.46, 0.46):
                S.box((x, -0.12, z), (0.15, 0.13, 0.09), "metal", j=0.004, dens=0.8, **iron)
            for z in (-0.76, 0.76):
                if i == 1 and z > 0:                               # taken long ago
                    continue
                s = np.sign(z)
                S.lathe((x, -0.17, z - s * 0.055), [(0.05, -0.03), (0.055, -0.03), (0.235, 0.0), (0.262, 0.005), (0.262, 0.028), (0.225, 0.032), (0.220, 0.090), (0.195, 0.090), (0.180, 0.045), (0.06, 0.05), (0.055, 0.09)], 14, "metal", axis=(0, 0, s), dens=0.9, **iron)
        for z in (-0.20, 0.20):                                    # the frame of the lever
            for x in (-0.30, 0.30):
                beam(S, (x, 0.06, z), (x * 0.18, 0.90, z * 0.55), (0.045, 0.055), mat="metal", damp=0, dens=0.8, **IRON)
        S.tube([(0, 0.90, -0.17), (0, 0.90, 0.17)], 0.030, 6, "metal", damp=0, **IRON)
        a, b = A(-0.80, 1.13, 0), A(0.76, 0.69, 0)
        beam(S, a, b, (0.05, 0.065), mat="metal", damp=0, **IRON)
        for q in (a, b):
            S.tube([q - A(0, 0, 0.36), q + A(0, 0, 0.36)], 0.021, 6, "wood", tone="dark", damp=0, dust=0.1)
        beam(S, (0.28, 0.80, 0), (0.52, 0.05, 0), (0.030, 0.040), mat="metal", damp=0, **IRON)                       # the rod down to the crank
        S.frame()
    settle(S, make, 0.07)
    for x, z, a, L in ((0.70, 0.98, 25, 0.95), (-0.95, 0.80, -50, 0.55)):                                              # the missing boards
        d = old.flat(a) * L / 2
        beam(S, A(x, 0.02, z) - d, A(x, 0.03, z) + d, (0.030, 0.14), tone="rot", j=0.012, damp=0, solid=False, decal=swallowed(0.8))


# ================================================================ a cold fire

def fire(S):
    """Half an oil drum somebody burned sleepers in, cold for years, and half the bench of a third-class carriage on bricks."""
    r = S.rng
    S.piece("fire")
    S.frame((0.45, 0, 0.10))
    S.B = tilt(5.0, 40)
    H, q = 0.60, 0.285

    def burnt(c, rgb):
        y = c.P[..., 1]
        if c.face != "skin":
            return rgb
        rgb = mix(rgb, ramp(c.fine + 0.4 * (c.n(0.10, 641, 3) - 0.5), ["BRICK_SOOT", "RUST", "GUARD_BOOTS", "SOOT"]), 0.55)
        rgb = mix(rgb, ramp(c.fine, ["COAL", "SOOT", "TAR"]), ss(0.30, 0.52, y + 0.35 * (c.n((0.14, 0.5, 0.14), 642, 3) - 0.5)) * 0.85)
        for k in range(8):                                         # air holes knocked through with a pick
            u, v = (k + 0.5 + 0.2 * np.sin(k * 5.0)) / 8 * c.w, c.h - 0.13 - 0.05 * (k % 2)
            hole = np.hypot((c.u - u) * (1.0 + 0.4 * (k % 3)), c.v - v)
            rgb = mix(rgb, "COAL", ss(0.034, 0.026, hole))
            rgb = mix(rgb, "RUST_BRIGHT", ss(0.050, 0.038, hole) * ss(0.028, 0.036, hole) * 0.5)
        return rgb
    S.lathe((0, -0.02, 0), [(q, 0), (q, 0.28), (q * 1.045, 0.30), (q, 0.32), (q, H - 0.02), (q * 1.01, H)], 13, "metal", paint=None, amount=0.9, caps=False, bump=0.012, dens=1.1, damp=0.2, decal=burnt)
    S.lathe((0, -0.02, 0), [(q * 0.97, 0.34), (q * 0.98, H)], 13, "stuff", names="COAL SOOT GUARD_BOOTS RUST", caps=False, solid=False, dust=0, damp=0)
    S.charts[-1].nrm = -S.charts[-1].nrm
    g = [[A(0.93 * q * u * np.sqrt(1 - v * v / 2), 0.36 + 0.05 * (1 - u * u - v * v) + r.normal(0, 0.008), 0.93 * q * v * np.sqrt(1 - u * u / 2)) for u in np.linspace(-1, 1, 5)] for v in np.linspace(-1, 1, 5)]
    S.grid(g, "stuff", names="SOOT MORTAR_DARK SILICATE_DARK LEAD_GREY", dust=0, damp=0)
    for a, b in (((-0.12, 0.38, -0.10), (0.20, 0.70, 0.16)), ((0.10, 0.39, -0.12), (-0.06, 0.62, 0.22)), ((-0.18, 0.39, 0.08), (0.12, 0.42, -0.02))):   # ends that never burned
        beam(S, a, b, (0.05, 0.06), tone="dark", j=0.008, damp=0, decal=lambda c, rgb: mix(rgb, ramp(c.fine, ["COAL", "SOOT", "LEAD_GREY"]), ss(0.62, 0.50, c.P[..., 1]) * 0.95))
    # the bench: slats on two bent irons, its back torn off, one end on bricks because the iron leg stayed in the wagon
    S.frame((-0.55, 0, -0.42), (0, 32, 0))
    for k in range(5):
        if k == 3:
            continue
        L = 1.36 if k != 4 else 0.92
        S.box((-0.68 + L / 2 + r.normal(0, 0.01), 0.415 - 0.010 * abs(k - 1.5), -0.17 + 0.088 * k), (L, 0.024, 0.076), "wood", rot=(0, r.normal(0, 0.7), 1.0 if k != 4 else 2.5), j=0.004, tone="brown", damp=0, dust=0.1, dens=1.1,
              decal=lambda c, rgb: swallowed(0.25)(c, mix(rgb, ramp(c.fine, ["MORTAR_DARK", "SILICATE_DARK"]), ss(0.44, 0.58, c.n((0.22, 0.05, 0.05), 651, 3)) * 0.8)))
    for x in (-0.50, 0.46):
        beam(S, (x, 0.385, -0.20), (x, 0.385, 0.20), (0.035, 0.05), mat="metal", damp=0, **IRON)
    for z in (-0.17, 0.17):
        beam(S, (-0.50, -0.05, z * 1.25), (-0.50, 0.38, z), (0.035, 0.05), mat="metal", damp=0, **IRON)
    beam(S, (-0.50, 0.38, -0.20), (-0.53, 0.66, -0.30), (0.035, 0.05), mat="metal", damp=0, **IRON)                      # where the back was
    for k in range(5):
        for s in (-1, 1):
            S.box((0.46 + r.normal(0, 0.012) + (0.064 * s if k % 2 else 0), -0.01 + 0.075 * k, r.normal(0, 0.012) + (0 if k % 2 else 0.064 * s)), (0.12, 0.066, 0.25) if k % 2 else (0.25, 0.066, 0.12), "brick", rot=(0, r.normal(0, 4), 0), j=0.004, skip="-y",
                  dens=0.9, damp=0.4, decal=lambda c, rgb: mix(rgb * 0.82, "MOSS", ss(0.62, 0.7, c.n(0.06, 652, 2)) * 0.6))
    S.frame()
    for x, z, a in ((0.98, -0.34, 30), (0.05, 0.62, -70), (0.82, 0.55, 110)):                                            # charred ends round it
        d = old.flat(a) * r.uniform(0.10, 0.17)
        beam(S, A(x, 0.018, z) - d, A(x, 0.03, z) + d, (0.045, 0.05), tone="dark", j=0.010, damp=0, solid=False, decal=lambda c, rgb: mix(rgb, "COAL", ss(0.35, 0.6, c.n(0.08, 653, 2)) * 0.9))


def north(S):
    cfg = old.data()
    crane(S)
    line(S, cfg)
    cutter(S)
    trolley(S)
    fire(S)
    for part in S.parts:                                           # as in the set "infra": no cellar mould out here
        if part["mat"] in ("concrete", "wood"):
            part["o"]["damp"] = min(part["o"].get("damp", 0.12), 0.12)
    for name in {c.part["piece"] for c in S.charts} - {s[3] for s in S.solids}:
        S.solids.append((A(0, -9, 0), np.eye(3), A(0.01, 0.01, 0.01), name))
