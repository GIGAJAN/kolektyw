"""The kitchen, the pantry and the baths of the works canteen (#1280), set "canteen_kitchen" of bake_depot_props.py. Placed by
scripts/depot6/depot6_canteen_rooms.gd from data/depot6/canteen_rooms.json. A piece looks along +z and backs on to z 0 (the face of the
wall); x runs to the RIGHT of whoever looks at it, its origin is under its middle; y 0 = floor top. Kettles and the prep table have their
origin in the middle. Sizes are those of the old flat pieces (scripts/depot6/depot6_strip_parts.gd).
"""
import numpy as np
import cellar_props_kit as kit
import depot_canteen_kitchen_paint as own
import depot_canteen_rest_shapes as rest                            # noqa: F401  (its paints: rest_alu, rest_wood)
import depot_heat_paint as heat
from cellar_props_kit import A
from depot_annex_shapes import full_sack, rod
from depot_canteen_hall_shapes import STEEL, wall_behind
from depot_heat_shapes import bent

kit.MATS.update(kit_tile=own.tile, kit_enamel=own.enamel, kit_cast=own.cast, kit_vat=own.vat, kit_range=own.range_front, kit_hood=own.hood, kit_lime=own.lime, kit_locker=own.lockers)
WET = dict(dust=0, damp=0.6, dirt=0.6)
DRY = dict(dust=0.3, damp=0, dirt=0.5)
SOFT = dict(solid=False, dust=0, damp=0, dirt=0.4)


def pot(S, x, y, z, r, h, lid=True, dens=1.5, **o):
    """An aluminium pot with two ears; without its lid one looks at what boiled dry in it."""
    S.lathe((x, y, z), [(r * 0.94, 0), (r, h * 0.08), (r * 1.01, h), (r * 1.06, h + 0.004), (r * 0.99, h + 0.006)], 10, "rest_alu", soup=not lid, dens=dens, **dict(SOFT, **o))
    for s in (-1, 1):
        S.box((x + s * (r + 0.016), y + h * 0.80, z), (0.036, 0.012, 0.085), "rest_alu", dens=dens, **SOFT)
    if lid:
        S.lathe((x + 0.006, y + h + 0.006, z), [(r * 1.07, 0), (r * 1.05, 0.010), (r * 0.5, 0.030), (0.020, 0.034), (0.016, 0.052), (0.022, 0.060)], 10, "rest_alu", dens=dens, **SOFT)


# ================================================================ kitchen

def kettle(S, name, is_open):
    """A steam kettle of 150 litres on a tiled foot: aluminium shell burnt brown low down, a lid on a hinge, a brass tap over a puddle of lime."""
    S.piece(name)
    S.box((0, 0.15, 0), (1.02, 0.30, 1.02), "kit_tile", skip="-y", dens=1.3, j=0.004, **WET)
    S.lathe((0, 0.30, 0), [(0.475, 0.0), (0.475, 0.035), (0.450, 0.050), (0.455, 0.42), (0.450, 0.775), (0.480, 0.790), (0.480, 0.825), (0.440, 0.830)], 14, "kit_vat", inside=True, dens=1.35, **DRY)
    if is_open:
        S.frame((0, 1.135, -0.420), (-86, 0, 0))
        at = (0, 0.0, 0.445)
    else:
        S.frame((0, 1.130, 0), (0.8, 0, 0))
        at = (0, 0, 0)
    S.lathe(at, [(0.465, 0.0), (0.468, 0.018), (0.440, 0.036), (0.250, 0.082), (0.060, 0.094)], 14, "kit_vat", lid=True, dens=1.25, solid=False, **DRY)
    S.tube([(at[0] - 0.13, 0.060, at[2] + 0.34), (at[0] - 0.12, 0.105, at[2] + 0.36), (at[0] + 0.12, 0.105, at[2] + 0.36), (at[0] + 0.13, 0.060, at[2] + 0.34)], 0.012, 5, "hall_steel", dens=1.6, **SOFT)
    S.frame()
    for x in (-0.16, 0.16):                                        # the hinge
        S.box((x, 1.115, -0.475), (0.05, 0.09, 0.05), "kit_cast", dens=1.4, **SOFT)
    S.tube([(0, 0.44, 0.44), (0, 0.44, 0.495), (0, 0.425, 0.520), (0, 0.370, 0.525)], [0.034, 0.026, 0.026, 0.024], 7, "hall_steel", tone="brass", dens=1.9, **SOFT)
    S.box((0.0, 0.487, 0.500), (0.115, 0.016, 0.020), "hall_steel", rot=(0, 24 if is_open else -8, 0), tone="brass", dens=2.0, **SOFT)
    rod(S, bent([(0.27, 0.62, -0.37), (0.27, 0.62, -0.53), (0.27, 2.10, -0.53)], 0.06), 0.022, heat.GREY, 6, 0.25, solid=False)        # steam in
    S.lathe((0.27, 1.34, -0.53), [(0.040, -0.05), (0.040, -0.02), (0.030, 0.0), (0.040, 0.02), (0.040, 0.05)], 7, "heat_steel", tones=heat.GREY, lost=0.2, dens=1.6, solid=False)
    S.tube([(0.27 + 0.07 * np.cos(a), 1.34 + 0.07 * np.sin(a), -0.435) for a in np.arange(7) * 2 * np.pi / 7], 0.010, 3, "heat_steel", closed=True, tones=["BRICK_SOOT", "OXIDE_RED", "OXIDE_RED"], grip=0.3, dens=2.0)
    S.box((0.27, 1.34, -0.435), (0.14, 0.013, 0.010), "heat_steel", rot=(0, 0, 35), tones=["BRICK_SOOT", "OXIDE_RED"], dens=2.0, solid=False)
    rod(S, [(0.27, 1.34, -0.51), (0.27, 1.34, -0.43)], 0.009, None, 4, solid=False)


def steam_main(S):
    """The steam pipe over both kettles, in rags of its old lagging; x 0 = where it comes up through the floor, it leaves into the hall's partition."""
    S.piece("steam_main")
    wall_behind(S)
    rod(S, bent([(0, -0.012, 0.07), (0, 2.10, 0.07), (3.335, 2.085, 0.07)], 0.10), 0.032, heat.GREY, 7, 0.25, dens=1.1)
    for a, b in ((0.35, 0.95), (1.55, 2.15)):
        S.tube([(a, 2.099, 0.07), (a + 0.05, 2.098, 0.07), (b - 0.08, 2.092, 0.07), (b, 2.090, 0.07)], [0.050, 0.066, 0.064, 0.046], 8, "lagging", dens=1.3, bump=0.005, dirt=0.5, dust=0.5, damp=0)
    for x in (0.16, 1.28, 2.55):
        S.box((x, 2.10, 0.022), (0.030, 0.110, 0.044), "kit_cast", dens=1.5, **SOFT)
    S.box((0, 1.20, 0.022), (0.110, 0.030, 0.044), "kit_cast", dens=1.5, **SOFT)


def cooker(S):
    """The long range: white enamel gone at every edge, three oven doors, four black plates, a hood of sheet iron brown with grease, its flue."""
    S.piece("range")
    wall_behind(S)
    S.box((0, 0.045, 0.325), (2.34, 0.09, 0.59), "kit_cast", skip="-y+y-z", dens=1.1, **WET)
    S.box((0, 0.475, 0.345), (2.40, 0.77, 0.67), "kit_enamel", skip="-y+y-z", dens=1.2, faces={"+z": ("kit_range", dict(DRY))}, **DRY)
    S.box((0, 0.875, 0.350), (2.40, 0.036, 0.70), "kit_cast", skip="-y-z", plates=4, dens=1.55, dirt=0.2, dust=0, damp=0)
    for i, x in enumerate((-0.77, 0.0, 0.77)):                     # handles; the last oven door hangs a crack open
        rod(S, [(x - 0.20, 0.690, 0.680), (x - 0.19, 0.690, 0.697), (x + 0.19, 0.690, 0.697), (x + 0.20, 0.690, 0.680)], 0.010, None, 5, grip=0.6, dens=1.6, solid=False)
    S.box((0, 1.25, 0.010), (2.40, 0.70, 0.018), "kit_hood", skip="-z-y", splash=True, dens=1.2, **DRY)
    # --- hood: a lip, three sloping sheets, the dark inside, the flue up to the ceiling
    y0, y1, y2 = 1.94, 2.01, 2.48
    lo, hi = (-1.22, 1.22, 0.74), (-0.36, 0.36, 0.34)
    o = dict(dens=1.1, dirt=0.6, dust=0.2, damp=0)
    S.quad((lo[0], y1, lo[2]), (lo[1], y1, lo[2]), (lo[1], y0, lo[2]), (lo[0], y0, lo[2]), "kit_hood", lip=True, **o)
    S.quad((hi[0], y2, hi[2]), (hi[1], y2, hi[2]), (lo[1], y1, lo[2]), (lo[0], y1, lo[2]), "kit_hood", hard="lr", **o)
    for s in (-1, 1):
        x, t = s * lo[1], s * hi[1]
        p = [(t, y2, 0.0), (t, y2, hi[2]), (x, y1, lo[2]), (x, y1, 0.0)]
        q = [(x, y1, 0.0), (x, y1, lo[2]), (x, y0, lo[2]), (x, y0, 0.0)]
        for f in (p, q):
            S.quad(*((f[1], f[0], f[3], f[2]) if s > 0 else f), "kit_hood", hard="lr", lip=f is q, **o)
    S.quad((lo[0], y0 + 0.012, lo[2]), (lo[1], y0 + 0.012, lo[2]), (lo[1], y0 + 0.012, 0.0), (lo[0], y0 + 0.012, 0.0), "stuff", hard="", names="NEAR_BLACK SOOT TAR", dens=0.6, **DRY)
    S.solids.append((A(0, 2.2, 0.2), np.eye(3), A(0.4, 0.25, 0.2), S.name))
    S.box((0, 3.275, 0.17), (0.38, 1.59, 0.32), "kit_hood", skip="-y+y-z", dens=0.9, flue=True, **DRY)
    S.box((0, 2.60, 0.17), (0.42, 0.05, 0.36), "kit_hood", skip="-z", dens=1.1, lip=True, **DRY)
    # --- what boiled last
    pot(S, -0.80, 0.895, 0.33, 0.185, 0.27)
    pot(S, 0.34, 0.895, 0.40, 0.150, 0.17, lid=False, dens=1.8)
    S.tube([(0.30, 0.93, 0.36), (0.42, 1.10, 0.43), (0.50, 1.22, 0.47)], 0.008, 4, "rest_alu", dens=2, **SOFT)
    S.lathe((0.90, 0.894, 0.32), [(0.120, 0), (0.150, 0.036), (0.142, 0.038)], 10, "kit_cast", pan=True, dens=1.7, **SOFT)
    S.box((0.90, 0.925, 0.545), (0.030, 0.012, 0.17), "kit_cast", rot=(-5, 9, 0), dens=1.6, **SOFT)


def sink(S):
    """Two enamelled basins in an iron frame, taps over them, traps under them; a rust beard under every drip."""
    S.piece("sink")
    wall_behind(S)
    top, y0 = 0.88, 0.60
    for s in (-1, 1):
        for z in (0.045, 0.555):
            S.box((s * 0.565, 0.43, z), (0.034, 0.86, 0.034), "heat_steel", tones=heat.GREY, lost=0.25, skip="-y+y", dens=1.1, damp=0.8)
    S.box((0, 0.22, 0.045), (1.10, 0.030, 0.022), "heat_steel", tones=heat.GREY, lost=0.25, skip="-x+x", dens=1.1, damp=0.8)
    edge = [(-0.60, -0.545), (-0.035, 0.035), (0.545, 0.60)]
    e = dict(dust=0, damp=0, dirt=0.35, dens=1.6)
    for a, b in edge:                                              # the rim: three bars across, two along
        S.box(((a + b) / 2, top - 0.02, 0.30), (b - a, 0.045, 0.60), "kit_enamel", skip="-z", solid=False, **e)
    for z0, z1 in ((0.0, 0.085), (0.545, 0.60)):
        for a, b in ((-0.545, -0.035), (0.035, 0.545)):
            S.box(((a + b) / 2, top - 0.02, (z0 + z1) / 2), (b - a, 0.045, z1 - z0), "kit_enamel", skip="-z-x+x", solid=False, **e)
    for k, (a, b) in enumerate(((-0.545, -0.035), (0.035, 0.545))):
        c, f, lo, hi = 0.085, 0.545, y0, top
        m = ((a + b) / 2, 0.30)
        for q in (((a, hi, c), (b, hi, c), (b, lo, c), (a, lo, c)), ((b, hi, f), (a, hi, f), (a, lo, f), (b, lo, f)), ((a, hi, f), (a, hi, c), (a, lo, c), (a, lo, f)), ((b, hi, c), (b, hi, f), (b, lo, f), (b, lo, c)),
                  ((a, lo, c), (b, lo, c), (b, lo, f), (a, lo, f))):
            S.quad(*q, "kit_enamel", hard="", drain=m, **e)
        S.box((m[0], (lo + hi) / 2 - 0.03, 0.315), (b - a + 0.03, hi - lo - 0.02, 0.50), "kit_enamel", skip="+y", solid=False, **dict(e, dens=1.1))
        x = m[0] + 0.03 * k
        S.tube([(x, y0 - 0.02, 0.30), (x, 0.40, 0.30), (x, 0.36, 0.22), (x, 0.42, 0.13), (x, 0.40, 0.05), (x, 0.40, 0.0)], 0.022, 6, "kit_cast", caps=False, dens=1.2, **SOFT)
        rod(S, bent([(x, 0.98, 0.0), (x, 0.98, 0.07), (x, 1.14 if k else 1.10, 0.07), (x, 1.14 if k else 1.10, 0.24), (x, 1.07 if k else 1.03, 0.24)], 0.04), 0.012, None, 6, 0.3, grip=0.5, dens=1.8, solid=False)
        for s in ((-1, 1) if k == 0 else (1,)):                    # one wheel is gone, only its stem is left
            S.lathe((x + s * 0.06, 0.985, 0.03), [(0.010, 0), (0.010, 0.030), (0.026, 0.034), (0.024, 0.050)], 7, "hall_steel", axis=(0, 0, 1), tone="red" if s < 0 else "grey", dens=2, **SOFT)
    for i in range(3):                                             # bowls left to soak
        S.lathe((-0.31 + 0.01 * i, y0 + 0.004 + 0.018 * i, 0.32), [(0.050, 0.0), (0.082, 0.030), (0.092, 0.050), (0.088, 0.052)], 9, "rest_alu", soup=True, caps=i == 2, dens=1.5, **SOFT)
    S.grid([[(0.16 + 0.055 * i, y, z + 0.006 * np.sin(i * 2.1)) for i in range(5)] for y, z in ((0.700, 0.530), (0.905, 0.538), (0.908, 0.585), (0.880, 0.612), (0.66, 0.618))], "cloth", names="CINDER MORTAR_DARK WOOL_DARK SILICATE_DARK", dens=1.6, **SOFT)


def pot_shelf(S):
    """A steel rack of canteen pots: the biggest below, ladles on hooks, one shelf gives way."""
    S.piece("pot_shelf")
    wall_behind(S)
    w, d = 0.485, 0.325
    for s in (-1, 1):
        for z in (0.028, d):
            S.box((s * w, 0.95, z), (0.026, 1.90, 0.026), "heat_steel", rot=(0, 0, 0.25 * s), tones=heat.GREY, lost=0.22, skip="-y", dens=1.1)
    for i, (y, tip) in enumerate(((0.16, 0.0), (0.66, -0.6), (1.16, 1.4), (1.62, 0.3))):
        S.box((0, y, 0.177), (0.975, 0.022, 0.320), "heat_steel", rot=(0, 0, tip), tones=heat.GREY, lost=0.24, dens=1.15)
    pot(S, -0.24, 0.175, 0.18, 0.140, 0.33, dens=1.3)
    pot(S, 0.20, 0.175, 0.18, 0.140, 0.25, lid=False, dens=1.3)
    for i in range(3):
        S.lathe((-0.25 + 0.008 * i, 0.675 + 0.055 * i, 0.18), [(0.110, 0), (0.135, 0.09), (0.140, 0.094), (0.134, 0.096)], 10, "rest_alu", soup=True, caps=i == 2, dens=1.1, **SOFT)
    pot(S, 0.22, 0.668, 0.18, 0.125, 0.16, dens=1.3)
    for i, x in enumerate((-0.33, -0.27, -0.20)):                  # lids stood on edge against the wall
        S.lathe((x, 1.300, 0.17), [(0.125, 0), (0.123, 0.008), (0.05, 0.024), (0.012, 0.026), (0.016, 0.042)], 10, "rest_alu", axis=(1, 0.18 + 0.05 * i, 0), dens=1.1, **SOFT)
    pot(S, 0.23, 1.178, 0.18, 0.110, 0.13, lid=False, dens=1.4)
    S.box((-0.18, 1.73, 0.18), (0.36, 0.20, 0.24), "stuff", rot=(0, -5, 0.3), j=0.006, names="WOOD_DARK WOOD STRAW", skip="-y", dens=1.2, **SOFT)
    for x, n in ((0.10, 0.28), (0.21, 0.34), (0.33, 0.30)):        # ladles
        S.tube([(x, 1.605, d + 0.018), (x + 0.004, 1.58, d + 0.026), (x + 0.008, 1.60 - n, d + 0.016)], 0.0055, 4, "rest_alu", dens=1.6, **SOFT)
        S.lathe((x + 0.008, 1.575 - n, d + 0.016), [(0.018, 0), (0.036, 0.018), (0.040, 0.040)], 8, "rest_alu", soup=True, dens=1.6, **SOFT)


def prep_table(S):
    """Zinc top on a steel frame: a board hacked hollow, a cleaver, a mincer clamped to the edge; below a bucket of potatoes that sprouted."""
    S.piece("prep_table")
    top, hx, hz = 0.85, 0.70, 0.40
    S.box((0, top - 0.018, 0), (2 * hx, 0.036, 2 * hz), "rest_alu", j=0.003, dens=1.7, tray=False, **dict(STEEL, solid=True))
    for s in (-1, 1):
        for q in (-1, 1):
            S.box((s * (hx - 0.05), (top - 0.036) / 2, q * (hz - 0.05)), (0.040, top - 0.036, 0.040), "heat_steel", rot=(0, 0, 0.4 * s * q), tones=heat.GREY, lost=0.22, skip="-y+y", dens=1.1, damp=0.6)
        S.box((0, top - 0.070, s * (hz - 0.05)), (2 * hx - 0.14, 0.060, 0.020), "heat_steel", tones=heat.GREY, lost=0.20, skip="-x+x", dens=1.1)
    for i, (a, b) in enumerate(((-0.33, -0.12), (-0.105, 0.10), (0.12, 0.33))):                 # the boards of the lower shelf
        S.box((0.01 * i, 0.20, (a + b) / 2), (2 * hx - 0.12, 0.022, b - a), "rest_wood", rot=(0, 0.3 * i, 0), dens=1.1, damp=0.4)
    S.box((-0.22, top + 0.016, 0.05), (0.52, 0.032, 0.32), "rest_wood", rot=(0, 9, 0), ledge=True, skip="-y", dens=2.0, **DRY)
    S.box((-0.16, top + 0.040, 0.10), (0.19, 0.016, 0.075), "rest_alu", rot=(0, -28, 0), dens=2.0, **SOFT)
    S.tube([(-0.075, top + 0.042, 0.145), (0.035, top + 0.042, 0.205)], 0.013, 5, "rest_wood", dens=2.0, **SOFT)
    x, z = 0.50, 0.25                                              # the mincer
    S.box((x, top + 0.040, z + 0.10), (0.050, 0.16, 0.05), "kit_cast", bare=True, dens=1.9, **SOFT)
    S.lathe((x, top + 0.155, z - 0.02), [(0.036, 0), (0.042, 0.03), (0.042, 0.13), (0.052, 0.135), (0.052, 0.155)], 9, "kit_cast", axis=(0, 0, 1), bare=True, dens=1.9, **SOFT)
    S.lathe((x, top + 0.185, z + 0.03), [(0.024, 0), (0.030, 0.05), (0.062, 0.10), (0.064, 0.108)], 9, "kit_cast", bare=True, pan=True, dens=1.9, **SOFT)
    rod(S, [(x, top + 0.155, z - 0.02), (x, top + 0.155, z - 0.075), (x + 0.085, top + 0.085, z - 0.085), (x + 0.085, top + 0.085, z - 0.155)], 0.009, None, 5, 0.1, grip=0.5, dens=2, solid=False)
    S.lathe((0.36, 0.211, 0.0), [(0.110, 0), (0.114, 0.010), (0.148, 0.255), (0.154, 0.260), (0.146, 0.262)], 11, "kit_enamel", potatoes=True, rim_dark=True, dens=1.6, **SOFT)
    r = np.random.default_rng(5)
    for i in range(6):
        a = i * 1.05
        S.lathe((0.36 + 0.075 * np.cos(a) * (i > 0), 0.455 + r.uniform(-0.008, 0.012), 0.075 * np.sin(a) * (i > 0)), [(0.022, 0), (0.042, 0.022), (0.040, 0.046), (0.014, 0.062)], 6, "stuff", names="MUD WOOD_DARK DIRT STRAW", dens=1.5, **SOFT)
    pot(S, -0.35, 0.212, 0.02, 0.165, 0.24, dens=1.2)


def pantry_sacks(S):
    """Two sacks in the corner behind the shelf's end: one upright, one slumped against it."""
    S.piece("pantry_sacks")
    full_sack(S, (0.0, 0.27, -0.22), (0.46, 0.54, 0.38))
    S.frame((-0.42, 0.085, -0.20), (0, 0, -11))
    full_sack(S, (0, 0.20, 0), (0.42, 0.40, 0.36))
    S.frame()
    S.solids.append((A(0, 0.25, -0.22), np.eye(3), A(0.10, 0.15, 0.08), S.name))


# ================================================================ baths

HOT, COLD = 2.42, 2.30                                             # two pipes along the wall
RED = ["BRICK_SOOT", "OXIDE_RED", "OXIDE_RED", "BRICK_RED"]


def mains(S, x0, x1, brackets):
    for y, tones in ((HOT, heat.GREY), (COLD, heat.GREEN)):
        rod(S, [(x0, y, 0.060), (x1, y - 0.004, 0.060)], 0.021, tones, 6, 0.30, caps=False, dens=1.1)
    for x in brackets:
        S.box((x, (HOT + COLD) / 2, 0.018), (0.032, 0.22, 0.034), "kit_cast", skip="-z", dens=1.4, **SOFT)


def shower_pipes(S):
    """Hot and cold along the south wall, 5.2 m from its west end; both come up out of the floor there, each with its wheel."""
    S.piece("shower_pipes")
    wall_behind(S)
    mains(S, 0.115, 5.14, (0.42, 1.25, 2.35, 3.45, 4.55))
    for x, y, tones, wheel in ((0.115, HOT, heat.GREY, RED), (0.215, COLD, heat.GREEN, heat.BLUE)):
        rod(S, [(x, -0.012, 0.060), (x, y, 0.060)], 0.021, tones, 6, 0.30, dens=1.1)
        v = 1.06 if x < 0.2 else 1.22
        S.lathe((x, v - 0.05, 0.060), [(0.036, 0), (0.036, 0.02), (0.028, 0.03), (0.028, 0.07), (0.036, 0.08), (0.036, 0.10)], 7, "heat_steel", tones=heat.GREY, lost=0.3, joints=[(x, v - 0.06, 0.06)], dens=1.7, solid=False)
        S.lathe((x, v, 0.085), [(0.009, 0), (0.009, 0.045), (0.052, 0.048), (0.050, 0.062)], 8, "heat_steel", axis=(0, 0, 1), tones=wheel, lost=0.2, grip=0.3, dens=2, solid=False)


def shower(S, name, rose=True, wheels=(1, 1), lean=0.0, k=0):
    S.piece(name)
    wall_behind(S)
    y = 1.14
    for s, top, tones in ((-1, HOT, heat.GREY), (1, COLD, heat.GREEN)):
        rod(S, [(s * 0.075, top, 0.060), (s * 0.075, y, 0.060)], 0.0125, tones, 5, 0.32, caps=False, dens=1.2, solid=False)
    S.tube([(-0.105, y, 0.060), (0.105, y, 0.060)], 0.024, 7, "hall_steel", tone="brass", dens=1.8, **SOFT)
    for s, on in zip((-1, 1), wheels):
        S.lathe((s * 0.075, y, 0.075), [(0.010, 0), (0.010, 0.040)] + ([(0.032, 0.042), (0.030, 0.058)] if on else [(0.006, 0.044)]), 7, "hall_steel", axis=(0, 0, 1), tone="red" if s < 0 else "grey", dens=2.2, **SOFT)
    arm = bent([(0, y, 0.060), (0, 2.06, 0.060), (lean * 0.3, 2.10, 0.36)], 0.07)
    rod(S, arm, 0.0125, heat.GREY, 6, 0.34, dens=1.3, solid=False)
    end = arm[-1]
    if rose:
        S.lathe(tuple(end), [(0.016, -0.02), (0.018, 0.020), (0.078, 0.060), (0.080, 0.072), (0.072, 0.075)], 10, "kit_cast", axis=(lean, -0.94, 0.30), rose=True, dens=2.0, **SOFT)
    else:                                                          # the rose is gone: a rag is tied round the pipe's end
        S.tube([tuple(end + A(0, 0.01, -0.07)), tuple(end + A(0, -0.004, -0.03)), tuple(end + A(0.004, -0.05, -0.02)), tuple(end + A(0.0, -0.17, -0.01))], [0.018, 0.027, 0.020, 0.030], 6, "cloth", names="CINDER MORTAR_DARK WOOL_DARK WHITEWASH_DARK", dens=1.6, bump=0.005, **SOFT)
    S.quad((-0.36, 1.13, 0.0135), (0.36, 1.13, 0.0135), (0.36, 0.01, 0.0135), (-0.36, 0.01, 0.0135), "kit_lime", layer="cut", hard="", decal=own.runs, own=k, dens=1.3, **SOFT)
    S.lathe((0.02 * k, 0.0, 0.46), [(0.120, 0.0), (0.118, 0.010), (0.110, 0.012)], 10, "kit_cast", grate=True, dens=2.0, solid=False, dirt=0, dust=0, damp=0)


def divider(S, name, broken):
    """A tiled brick wall 0.10 thick, 0.80 deep, 1.70 high; the broken one lost the top of its front corner and two courses of tiles."""
    S.piece(name)
    wall_behind(S)
    o = dict(WET, dens=1.5)
    if not broken:
        S.box((0, 0.84, 0.40), (0.100, 1.68, 0.80), "kit_tile", skip="-y-z+y", own=1, **o)
        S.box((0, 1.692, 0.402), (0.112, 0.024, 0.812), "kit_enamel", skip="-z", dens=1.7, dirt=0.4, dust=0.2, damp=0)
    else:
        S.box((0, 0.71, 0.40), (0.100, 1.42, 0.80), "kit_tile", skip="-y-z", own=2, bite=(0.66, 1.42), **o)
        S.box((0, 1.55, 0.29), (0.100, 0.27, 0.58), "kit_tile", skip="-y-z+y", own=2, bite=(0.58, 1.68), **o)
        S.box((0, 1.692, 0.285), (0.112, 0.024, 0.570), "kit_enamel", skip="-z", rot=(0.6, 0, 0), dens=1.7, dirt=0.4, dust=0.2, damp=0)
        S.box((0.005, 1.455, 0.650), (0.092, 0.075, 0.115), "stuff", names="BRICK_SOOT MORTAR_DARK CONCRETE_DARK", rot=(0, 12, 0), j=0.008, dens=1.5, dirt=0.5, dust=0.3, damp=0, solid=False)


def duckboard(S):
    """A wooden grating to stand on, black between the slats; one slat is broken out."""
    S.piece("duckboard")
    S.solids.append((A(0, -0.02, 0), np.eye(3), A(0.6, 0.02, 0.4), S.name))
    for x in (-0.42, 0.02, 0.43):
        S.box((x, 0.014, 0), (0.055, 0.026, 0.60), "rest_wood", skip="-y", dens=1.3, damp=0, dust=0, dirt=0.8)
    for i in range(7):
        z = -0.27 + 0.09 * i
        a, b = (-0.53, 0.10) if i == 4 else (-0.53, 0.53)
        S.box(((a + b) / 2, 0.037, z + S.rng.normal(0, 0.003)), (b - a, 0.020, 0.064), "rest_wood", rot=(0, S.rng.normal(0, 0.8), 0), ledge=True, skip="-y", dens=1.6, damp=0, dust=0, dirt=0.5)


def hook_rail(S):
    """Over the bench: a board with hooks, a grey towel, a dry birch whisk; under it, on the floor, somebody's rubber slippers."""
    S.piece("hook_rail")
    wall_behind(S)
    S.box((0, 1.62, 0.011), (1.24, 0.115, 0.022), "rest_wood", rot=(0, 0, 0.7), skip="-z", dens=1.7, **DRY)
    for i in range(6):
        x = -0.52 + 0.208 * i
        if i == 3:
            continue                                               # torn out with its screws
        S.tube([(x, 1.640, 0.020), (x, 1.632, 0.060), (x, 1.655, 0.075)], 0.006, 4, "hall_steel", dens=2, **SOFT)
    f = np.linspace(0, 1, 7)
    S.grid([[(-0.315 + (t - 0.5) * w + 0.0, y, 0.050 + 0.016 * np.sin(t * 15 + y * 2)) for t in f] for y, w in ((1.640, 0.03), (1.56, 0.13), (1.30, 0.24), (1.02, 0.27))], "cloth", names="MORTAR_DARK WOOL_DARK SILICATE_DARK WHITEWASH_DARK", dens=1.6, decal=own.towel, **SOFT)
    S.grid([[(-0.315 - (t - 0.5) * w, y, 0.046 + 0.016 * np.sin((1 - t) * 15 + y * 2)) for t in f] for y, w in ((1.640, 0.03), (1.56, 0.13), (1.30, 0.24), (1.02, 0.27))], "cloth", names="MORTAR_DARK WOOL_DARK SILICATE_DARK WHITEWASH_DARK", dens=0.7, **SOFT)
    S.tube([(0.520, 1.62, 0.070), (0.522, 1.48, 0.062), (0.524, 1.40, 0.062), (0.53, 1.22, 0.070), (0.535, 1.08, 0.072)], [0.014, 0.020, 0.030, 0.075, 0.050], 8, "stuff", names="MUD WOOD_DARK MOSS WOOD", grit=0.7, bump=0.012, squash=A(1, 1, 0.6), dens=1.7, **SOFT)
    for x, z, a in ((0.30, 0.56, 14), (0.43, 0.60, -9)):
        S.box((x, 0.012, z), (0.095, 0.022, 0.265), "stuff", rot=(0, a, 0), names="TAR CINDER GUARD_OLD_COAT LEAD_GREY", skip="-y", dens=1.8, **SOFT)
        S.box((x, 0.046, z + 0.045), (0.102, 0.052, 0.085), "stuff", rot=(0, a, 0), names="TAR CINDER GUARD_OLD_COAT LEAD_GREY", skip="-y", taper=A(0.82, 0.6), dens=1.8, **SOFT)


def locker(S, name, numbers, aside):
    """Two narrow lockers like the annex's, at the same place in their frame."""
    S.piece(name)
    wall_behind(S)
    S.box((0, 0.91, 0.25), (0.78, 1.70, 0.46), "kit_locker", rot=(0, 0, (0.5, -0.4, 0.2)[aside - 1]), j=0.005, numbers=numbers, aside=aside, skip="-y-z", dens=1.25)
    for x in (-0.35, 0.35):
        for z in (0.06, 0.44):
            S.box((x, 0.03, z), (0.045, 0.08, 0.045), "heat_steel", tones=heat.GREY, lost=0.2, skip="+y-y")
    for x, y in ((-0.045, 0.90), (0.02, 0.86))[:1 if aside == 2 else 2]:
        rod(S, [(x, y + 0.05, 0.478), (x, y + 0.045, 0.505), (x + 0.004, y - 0.05, 0.505), (x, y - 0.055, 0.478)], 0.007, None, 4, dens=2.2)
    if aside == 1:                                                 # boots on top, nobody's
        for x, a in ((-0.20, 8), (-0.08, -12)):
            S.tube([(x, 1.765, 0.24), (x, 1.90, 0.235), (x + 0.03, 1.985, 0.21)], [0.046, 0.044, 0.036], 7, "stuff", names="NEAR_BLACK TAR GUARD_BOOTS CINDER", bump=0.006, dens=1.5, **SOFT)
            S.box((x, 1.79, 0.32), (0.080, 0.060, 0.17), "stuff", rot=(0, a, 0), names="NEAR_BLACK TAR GUARD_BOOTS CINDER", taper=A(0.8, 0.8), skip="-y", dens=1.5, **SOFT)
    if aside == 3:
        S.box((0.10, 1.785, 0.25), (0.44, 0.045, 0.30), "paper", rot=(0, -7, 0), j=0.006, skip="-y", dens=1.5, dirt=0.7, dust=1, damp=0)


def washtub(S):
    """A zinc basin, upside down on the bench to dry since who knows when. Feet at y 0 = the bench."""
    S.piece("washtub")
    S.lathe((0, 0, 0), [(0.212, 0.0), (0.216, 0.012), (0.200, 0.016), (0.155, 0.125), (0.148, 0.130)], 12, "rest_alu", tray=True, dens=1.7, dust=0.5, damp=0, dirt=0.4)


def kitchen(S):
    kettle(S, "kettle_a", False)
    kettle(S, "kettle_b", True)
    steam_main(S)
    cooker(S)
    sink(S)
    pot_shelf(S)
    prep_table(S)
    pantry_sacks(S)
    shower_pipes(S)
    shower(S, "shower_a", k=0, lean=0.05)
    shower(S, "shower_b", rose=False, wheels=(1, 0), k=1)
    shower(S, "shower_c", wheels=(0, 1), lean=-0.16, k=2)
    shower(S, "shower_east", lean=0.02, k=3)
    mains(S, -1.74, 0.13, (-1.45, -0.55))
    divider(S, "divider_a", False)
    divider(S, "divider_b", True)
    duckboard(S)
    hook_rail(S)
    washtub(S)
    for i, name in enumerate(("locker_b", "locker_c", "locker_d")):
        locker(S, name, ((1, 2), (5, 6), (7, 8))[i], i + 1)
