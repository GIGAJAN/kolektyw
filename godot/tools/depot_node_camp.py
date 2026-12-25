"""The clearing before the old heat node (#1103, round 2): his fire place, long cold, the seats round it, firewood, and the one bent
branch that marks the way in. Part of the set "node" (depot_node_shapes.py). 0 = the middle of the clearing, x east, z north."""
import copy
import numpy as np
import depot_heat_paint as paint
from cellar_props_kit import mix, ramp, ss
from cellar_props_shapes import beam
from depot_heat_shapes import A
from plots_shapes import OLD

BRICK = dict(names="GUARD_BOOTS SOOT WOOD_DARK VARNISH DIRT", big=0.8, cell=0.09)
ODD = dict(names="TAR CINDER SILICATE_DARK SILICATE", big=0.7, cell=0.09)      # grey ones off some other ruin
BARK = "GUARD_BOOTS WOOD_DARK MUD COAL"


def brick(S, at, rot=(0, 0, 0), odd=False, half=False, **k):
    S.box(at, (0.13 if half else 0.25, 0.066, 0.12), "stuff", rot=rot, j=0.006, damp=0, **{"dens": 1.0, **(ODD if odd else BRICK), **k})


def stick(S, a, b, r, char=0.0, n=5, **k):
    """A branch, thinner to its far end, its near end burnt over `char` of its length."""
    a, b = np.array(a, float), np.array(b, float)
    mid = (a + b) / 2 + S.rng.normal(0, 0.02, 3) * [1, 0.4, 1]
    burnt = lambda c, rgb: mix(rgb, ramp(c.fine, ["NEAR_BLACK", "COAL", "LEAD_GREY"]), ss(char + 0.06, char - 0.06, c.v / max(c.h, 0.01) + 0.2 * (c.n(0.05, 71) - 0.5)))
    S.tube([a, mid, b], [r, r * 0.85, r * 0.5], n, "stuff", names=BARK, bump=0.003, dens=1.0, damp=0, **{"solid": False, "decal": burnt if char else None, **k})


def fire(S, fresh=False):
    """fresh: burnt last night (#1120): the same ring and tin, a high pale heap in it, black sticks, a log burnt half through. Never a glow."""
    if not fresh:
        S.dice["fire"] = copy.deepcopy(S.rng)
    S.piece("fire_fresh" if fresh else "fire")
    r = S.rng

    def ash(c, rgb):
        d = np.hypot(c.P[..., 0], c.P[..., 2]) + 0.16 * (c.n(0.10, 61, 3) - 0.5)
        rgb = ramp(0.5 + 0.9 * (c.n(0.07, 62, 3) - 0.5) + 0.3 * (c.fine - 0.5), ["LEAD_GREY", "CINDER", "FENCE_GREY", "SILICATE_DARK"])
        rgb = mix(rgb, ramp(c.fine, ["NEAR_BLACK", "COAL", "SOOT"]), ss(0.24, 0.36, d))
        rgb = mix(rgb, "COAL", (c.n(0.022, 63) > 0.68) * 0.9)
        return mix(rgb, ramp(c.fine, ["MUD", "DIRT"]), ss(0.50, 0.60, d))

    def soft(c, rgb):
        """Fluff: pale clots with grey hollows between them, black only in a thin rim and where a coal lies."""
        d = np.hypot(c.P[..., 0], c.P[..., 2]) + 0.10 * (c.n(0.09, 66, 3) - 0.5)
        clot = c.n(0.045, 67, 2)
        rgb = ramp(0.60 + 1.1 * (clot - 0.5) + 0.3 * (c.n(0.16, 68, 2) - 0.5) + 0.25 * (c.fine - 0.5), ["SILICATE_DARK", "WHITEWASH_DARK", "SILICATE_LIGHT", "CONCRETE_LIGHT", "WHITEWASH_LIGHT"])
        rgb = mix(rgb, ramp(c.fine, ["COAL", "SOOT", "CINDER"]), ss(0.38, 0.45, d))
        rgb = mix(rgb, "COAL", (c.n(0.024, 63) > 0.76) * 0.9)
        return mix(rgb, ramp(c.fine, ["MUD", "DIRT"]), ss(0.53, 0.62, d))
    heap = [(0.66, 0.004), (0.46, 0.028), (0.37, 0.075), (0.25, 0.112), (0.12, 0.128), (0.02, 0.120)] if fresh else [(0.66, 0.004), (0.44, 0.022), (0.25, 0.050), (0.02, 0.062)]
    dice = copy.deepcopy(r)                                        # the heap must not move the bricks that come after it
    S.lathe((0, 0, 0), heap, 12, "stuff", names="COAL SOOT", caps=False, decal=soft if fresh else ash, damp=0, dens=1.2, bump=0.012 if fresh else 0.0)
    if fresh:
        r = S.rng = dice
        r.integers(1 << 30)
        r.uniform(0, 0, (4, 13))
    sooty = lambda c, rgb: mix(rgb, ramp(c.fine, ["NEAR_BLACK", "COAL"]), ss(0.55, 0.36, np.hypot(c.P[..., 0], c.P[..., 2]) + 0.2 * (c.n(0.08, 64, 2) - 0.5)) * 0.9)
    for k in range(11):
        if k == 4:                                                 # one kicked out of the ring
            brick(S, (-0.75, 0.034, 0.36), (0, 35, 0), decal=sooty)
            continue
        a = 2 * np.pi * k / 11 + r.normal(0, 0.07)
        q = 0.50 + r.normal(0, 0.025)
        brick(S, (q * np.cos(a), 0.036, q * np.sin(a)), (r.normal(0, 7), 90 - np.degrees(a) + r.normal(0, 14), r.normal(0, 6)), odd=k in (2, 7), half=k in (1, 5, 9), decal=sooty)
    for x, z, s in ((0.62, 0.30, 0.10), (-0.58, -0.36, 0.12), (0.15, -0.66, 0.09)):
        S.box((x, 0.035, z), (s * 1.3, s * 0.8, s), "concrete", rot=(12, 40 * x, 8), j=0.02, skip="-y", damp=0)
    for a, q0, q1, w, ch in ((0.4, 0.10, 0.62, 0.030, 0.45), (1.5, 0.06, 0.44, 0.024, 0.7), (2.7, 0.12, 0.72, 0.027, 0.35), (3.9, 0.05, 0.38, 0.032, 0.9), (5.3, 0.10, 0.52, 0.022, 0.5)):
        stick(S, (q0 * np.cos(a), 0.085, q0 * np.sin(a)), (q1 * np.cos(a + 0.15), 0.075 + 0.05 * (q1 > 0.45), q1 * np.sin(a + 0.15)), w * (0.8 if fresh else 1), 1.3 if fresh else ch, caps=True)
    if fresh:
        half_log(S)
    else:
        leaves(S)
    for z in (-0.13, 0.15):                                        # two bricks on edge, a bit of grating, his tin on it
        S.box((-0.10, 0.105, z), (0.25, 0.12, 0.066), "stuff", rot=(0, 5 - 40 * z, 0), j=0.006, decal=sooty, damp=0, **BRICK)
    for k in range(6):
        S.box((-0.22 + 0.048 * k, 0.171, 0.01), (0.010, 0.010, 0.44), "heat_steel", tones=["COAL", "RUST"], solid=False, dens=1.4)
    for z in (-0.19, 0.21):
        S.box((-0.10, 0.180, z), (0.30, 0.010, 0.012), "heat_steel", tones=["COAL", "RUST"], solid=False, dens=1.4)
    S.frame((-0.10, 0.186, 0.02), (0, 30, 0))
    black = lambda c, rgb: mix(rgb, ramp(c.fine, ["NEAR_BLACK", "COAL"]), ss(0.85, 0.35, c.P[..., 1] / 0.5 + 0.35 * (c.n(0.05, 65, 2) - 0.5)) * 0.9)
    S.lathe((0, 0, 0), [(0.068, 0), (0.070, 0.13), (0.066, 0.13), (0.064, 0.02), (0.01, 0.018)], 10, "metal", caps=False, decal=black, damp=0, dens=1.8)
    S.frame()


def half_log(S):
    """Laid across the ring and burnt from the middle on: bark and a pale sawn end on one side, a thin cracked black stump on the other."""
    def burnt(c, rgb):
        k = ss(0.40, 0.56, c.v / c.h + 0.25 * (c.n(0.05, 75) - 0.5))
        crack = (((c.v + 0.010 * np.sin(c.u * 40)) % 0.045) < 0.007) | (((c.u + 0.008 * np.sin(c.v * 30)) % 0.038) < 0.006)
        black = mix(ramp(c.fine, ["NEAR_BLACK", "COAL", "TAR"]), ramp(c.fine, ["CINDER", "WHITEWASH_DARK"]), crack * (c.n(0.04, 76) > 0.35) * 0.8)
        return mix(rgb, black, k)
    keep, S.rng = S.rng, np.random.default_rng(1120)
    S.tube([(0.40, 0.118, -0.62), (0.36, 0.135, -0.30), (0.31, 0.142, 0.00), (0.25, 0.138, 0.26), (0.22, 0.128, 0.44)], [0.058, 0.056, 0.050, 0.036, 0.018], 7, "stuff", names=BARK, bump=0.006, dens=1.2, damp=0,
           decal=burnt, capmat=("wood", dict(tone="brown")))
    S.rng = keep


def leaves(S):
    """Nobody lit it lately: a few dead leaves have blown on to the ash."""
    keep, S.rng = S.rng, np.random.default_rng(1103)
    for x, z, s, t in ((0.20, 0.17, 0.040, 20), (0.31, -0.10, 0.034, 80), (0.12, -0.24, 0.042, 140), (0.24, 0.02, 0.030, 200), (-0.33, 0.24, 0.038, 300), (0.05, 0.33, 0.034, 45)):
        y = 0.075 - 0.10 * np.hypot(x, z)
        c, q = s * np.cos(np.radians(t)), s * np.sin(np.radians(t))
        S.quad((x - c, y, z - q), (x + q * 0.6, y + 0.014, z - c * 0.6), (x + c, y + 0.004, z + q), (x - q * 0.6, y + 0.010, z + c * 0.6), "stuff", names="WOOD_DARK VARNISH DIRT WALLPAPER_DARK", hard="", dens=1.6, damp=0, dust=0,
               decal=lambda c, rgb: mix(rgb, "MUD", (np.abs(c.u / c.w - c.v / c.h) < 0.10) * 0.8))
    S.rng = keep


def benches(S):
    """Loose bricks and what lay about: a plank, half a door, a slumped one. Seats at about 0.40 m."""
    S.piece("benches")
    r = S.rng

    def stack(x, z, yaw, rows, lean=0.0, odd=0.25):
        """Two bricks a course, laid crosswise in turn. Nothing holds them but their weight."""
        c, s = np.cos(np.radians(yaw)), np.sin(np.radians(yaw))
        for k in range(rows):
            for q in (-0.064, 0.064):
                t = yaw + 90 * (k % 2) + r.normal(0, 4)
                u, v = ((0, q) if k % 2 == 0 else (q, 0))
                u += lean * k + r.normal(0, 0.007)
                brick(S, (x + u * c + v * s, 0.034 + 0.069 * k, z - u * s + v * c), (0, t, 0), odd=r.random() < odd, skip="-y")

    worn = lambda c, rgb: mix(rgb, "WOOL", ss(0.30, 0.05, np.abs(c.u / c.w - 0.5)) * (c.n(0.05, 72) > 0.4) * 0.25)
    # west of the fire: a scaffold plank on two stacks
    stack(-1.35, -0.72, 3, 5)
    stack(-1.32, 0.42, -5, 5)
    beam(S, (-1.36, 0.372, -0.98), (-1.31, 0.378, 0.70), (0.27, 0.045), tone=OLD[0], nails=((-1.38, 0.40, -0.85), (-1.28, 0.40, -0.84)), j=0.005)
    # south of it: half of an inside door, its paint in flakes, the hinge still on
    stack(-0.62, -1.55, 90, 5)
    stack(0.45, -1.50, 84, 5)
    S.box((-0.08, 0.372, -1.52), (1.55, 0.040, 0.36), "metal", rot=(0, 1.8, 0.4), paint=("WHITEWASH_LIGHT", "WHITEWASH_DARK"), amount=0.55, j=0.004, damp=0,
          decal=lambda c, rgb: mix(mix(rgb, ramp(c.n((0.4, 0.03, 0.03), 73, 2), ["WOOD_DARK", "WOOD", "MUD"]), ss(0.50, 0.56, c.n(0.10, 74, 3)) * 0.95), "TAR", (np.abs(c.v - c.h * 0.30) < 0.006) * 0.7))
    S.box((0.55, 0.397, -1.36), (0.09, 0.008, 0.05), "heat_steel", tones=None, solid=False, dens=1.6)
    # north-west: the third one gave way, the board lies with one end on the ground
    stack(-0.98, 1.38, 40, 5, lean=0.012)
    for x, z, y, t, k in ((-0.18, 1.72, 0.036, 20, 0), (-0.02, 1.62, 0.036, 75, 1), (-0.22, 1.56, 0.060, 48, 0), (0.12, 1.80, 0.036, -20, 0), (-0.10, 1.92, 0.034, 5, 1), (-0.36, 1.86, 0.034, 60, 0)):
        brick(S, (x, y, z), (r.normal(0, 9), t, r.normal(0, 9)), odd=bool(k))
    beam(S, (-1.17, 0.385, 1.27), (0.13, 0.09, 1.70), (0.035, 0.22), tone=OLD[1], j=0.005)
    # eaten empty: tins without a label, one squashed
    for x, z, rot, h in ((-0.86, -0.52, (0, 0, 0), 0.10), (-0.95, -0.40, (90, 30, 0), 0.10), (0.88, -1.22, (0, 40, 0), 0.05), (-0.62, 1.02, (88, -50, 0), 0.10)):
        S.frame((x, 0.0 if rot[0] == 0 else 0.036, z), rot)
        S.lathe((0, 0, 0), [(0.036, 0), (0.037, h), (0.033, h), (0.032, 0.012), (0.004, 0.010)], 8, "heat_steel", caps=False, tones=paint.GREY, lost=0.35, damp=0, dens=1.6, solid=False)
    S.frame()


def firewood(S):
    """Broken branches, sorted by thickness, the longest under his foot next."""
    S.piece("firewood")
    r = S.rng
    for k in range(9):
        row, i = (0, k) if k < 5 else (1, k - 5)
        z = (i - (4, 3)[row] / 2) * 0.085
        L = r.uniform(0.32, 0.55)
        stick(S, (-L + r.normal(0, 0.05), 0.035 + 0.062 * row, z), (L + r.normal(0, 0.05), 0.04 + 0.062 * row + r.uniform(0, 0.03), z + r.normal(0, 0.05)), r.uniform(0.022, 0.036), n=4, caps=True, solid=True)
    for t in (0.6, 2.1, 2.6):
        stick(S, (0.55, 0.03, 0.30), (0.55 + 0.5 * np.cos(t), 0.05, 0.30 + 0.5 * np.sin(t)), 0.013, n=4)


def hint(S):
    """At the way in: a young branch bent aside and tied down with a scrap of rag. 0 = its foot."""
    S.piece("hint")
    S.tube([(0, -0.02, 0), (0.02, 0.55, -0.03), (-0.05, 1.0, -0.12), (-0.28, 1.22, -0.30), (-0.62, 1.16, -0.44)], [0.022, 0.018, 0.015, 0.012, 0.007], 5, "stuff", names=BARK, caps=False, damp=0)
    for a, b in (((-0.05, 1.0, -0.12), (0.05, 1.45, -0.05)), ((-0.28, 1.22, -0.30), (-0.42, 1.52, -0.28)), ((-0.40, 1.21, -0.36), (-0.55, 0.92, -0.30)), ((0.01, 0.7, -0.05), (0.22, 0.98, 0.02))):
        stick(S, a, b, 0.008, n=3)
    S.tube([(-0.12, 1.08, -0.18), (-0.155, 1.11, -0.205)], 0.021, 5, "cloth", names="MUD WOOL_DARK DIRT", caps=False, dens=1.8, damp=0)
    for w, L, t, x in ((0.055, 0.22, 7, -0.12), (0.04, 0.15, -14, -0.15)):
        S.box((x, 1.08 - L / 2, -0.16), (w, L, 0.004), "cloth", names="MUD WOOL_DARK DIRT", rot=(6, 35, t), taper=A(0.7, 1), j=0.004, solid=False, dens=1.8, damp=0)


def camp(S):
    for f in (fire, benches, firewood, hint):
        f(S)
