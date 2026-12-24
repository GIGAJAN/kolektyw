"""The furniture of depot 6's annex and the gas pipe to the forge (#945), set "annex" of bake_depot_props.py. Placed by
scripts/depot6/depot6_annex_props.gd from buildings.json "ANNEX" -> "furniture" and "gas" (piece, at, face).

A piece looks along +z and backs on to z 0; y 0 = floor top. x runs to the RIGHT of whoever looks at it: EAST for things on the
south wall (face N), WEST on the north wall (face S). Pipe and cable heights come from the data, so bake again after changing them.
No pipe or cable ends in the air and nothing touches the glass blocks: test/depot6_annex_test.gd checks both.
"""
import json
import numpy as np
import cellar_props_kit as kit
import depot_annex_paint as own
import depot_heat_paint as paint
from cellar_props_kit import turn
from cellar_props_shapes import beam, calendar, gauge, jar, netting, newspaper, on_face, rag, sack, table, ticking, worktop
from depot_heat_shapes import A, DATA, bent, bracket, ring_at, sleeve, valve
from depot_heat_rooms import CREAM, clip

UNDER = -0.20                                                      # a pipe into the floor ends here, inside the slab


def steel(S, c, s, tones=paint.GREY, rot=(0, 0, 0), lost=0.12, **k):
    return S.box(c, s, "heat_steel", rot=rot, tones=tones, lost=lost, **k)


def rod(S, path, r, tones=paint.GREY, n=5, lost=0.12, **k):
    return S.tube(path, r, n, "heat_steel", tones=tones, lost=lost, **{"dens": 1.5, **k})


# ================================================================ the guard's den

def bunk(S):
    """A barracks bed along the wall: x along it, the pillow at -x (north)."""
    L, D = 0.955, 0.80
    tones = paint.BLUE
    for x, h in ((-L, 0.98), (L, 0.76)):                           # the two ends: one bent pipe and a rail
        rod(S, bent([(x, 0, 0.045), (x, h, 0.045), (x, h, D), (x, 0, D)], 0.10), 0.019, tones, 6, 0.16)
        rod(S, [(x, h - 0.26, 0.045), (x, h - 0.26, D)], 0.012, tones, 4)
        for z in (0.28, 0.54):
            rod(S, [(x, h - 0.26, z), (x, h, z)], 0.009, tones, 4, caps=False)
    for z in (0.05, D - 0.005):
        steel(S, (0, 0.40, z), (2 * L, 0.045, 0.030), tones, lost=0.18, skip="-x+x")
    S.box((0.01, 0.485, D / 2 + 0.02), (1.86, 0.13, 0.76), "cloth", j=0.012, skip="-y", names="WOOL_DARK WALLPAPER_DARK WHITEWASH_DARK PLASTER", decal=ticking, dens=1.1, rot=(0, 0.6, 0))
    rows, cols = 6, 9                                              # the blanket: tucked at the wall, hanging unevenly in front
    prof = [(0.06, 0.560), (0.30, 0.568), (0.58, 0.563), (0.795, 0.556), (0.850, 0.50), (0.858, 0.27)]
    g = []
    for i in range(rows):
        z, y = prof[i]
        row = []
        for k in range(cols):
            x = -0.42 + 1.34 * k / (cols - 1)
            fold = 0.020 * np.sin(x * 17 + i * 1.3) * (0.5 if i < 4 else 1) + S.rng.uniform(-0.006, 0.010)
            row.append((x + (0.05 * np.sin(i * 1.7) if k == 0 else 0), y + max(fold, -0.004) if i < 4 else y + (0.05 * np.sin(x * 4 + 1) if i == 5 else 0), z + (fold * 0.6 if i > 3 else 0)))
        g.append(row)
    S.grid(g, "cloth", names="FELT_BLACK FELT_GREY MORTAR_GREY SILICATE_DARK", decal=own.blanket, dens=1.15, weave=0.10)
    S.tube([(-0.44, 0.585, 0.07), (-0.41, 0.59, 0.40), (-0.45, 0.58, 0.79)], [0.035, 0.045, 0.032], 6, "cloth", names="FELT_BLACK FELT_GREY MORTAR_GREY SILICATE_DARK", solid=False, squash=A(1, 0.7, 1), dens=1.2)
    S.tube([(-0.72, 0.60, 0.10), (-0.70, 0.625, 0.17), (-0.71, 0.62, 0.42), (-0.69, 0.62, 0.62), (-0.70, 0.60, 0.69)], [0.06, 0.155, 0.165, 0.155, 0.05], 8, "cloth", solid=False, squash=A(1, 0.40, 1), bump=0.012,
           names="WOOL_DARK WALLPAPER_DARK WHITEWASH_DARK PLASTER", decal=lambda c, rgb: kit.mix(rgb, "WOOD", kit.ss(0.58, 0.66, c.n(0.10, 5, 3)) * 0.5), dens=1.4)


def den_table(S):
    table(S, -0.65, 0.65, 0.05, 0.75, 0.76, 0.055, "brown", n=3, thick=0.040)
    top = 0.762
    # --- hot plate, kettle
    x, z = -0.33, 0.34
    S.box((x, top + 0.040, z), (0.27, 0.060, 0.27), "heat_steel", rot=(0, 7, 0), tones=CREAM, lost=0.22, dens=2.6, decal=own.hotplate, skip="-y", damp=0)
    rod(S, [(x + 0.10, top + 0.035, z + 0.13), (x + 0.105, top + 0.035, z + 0.158)], 0.016, None, 6, dens=2.4, damp=0)
    y = top + 0.073
    S.lathe((x, y, z), [(0.082, 0), (0.094, 0.012), (0.092, 0.075), (0.060, 0.125), (0.052, 0.128), (0.020, 0.138), (0.010, 0.142), (0.017, 0.158), (0.004, 0.168)], 9, "enamel", dens=2.3, damp=0, dust=0.4,
            decal=lambda c, rgb: kit.mix(rgb, "SOOT", kit.ss(0.055, 0.0, c.P[..., 1] - y + 0.05 * (c.n(0.04, 5) - 0.5)) * 0.85) if c.face == "skin" else rgb)
    S.tube([(x + 0.075, y + 0.035, z + 0.03), (x + 0.125, y + 0.075, z + 0.05), (x + 0.150, y + 0.120, z + 0.06)], [0.020, 0.013, 0.010], 6, "enamel", dens=2.3, damp=0)
    rod(S, [(x + 0.055, y + 0.115, z + 0.022), (x + 0.050, y + 0.190, z + 0.020), (x - 0.050, y + 0.190, z - 0.020), (x - 0.055, y + 0.115, z - 0.022)], 0.006, None, 4, dens=2.2, damp=0)
    S.tube([(x - 0.12, top + 0.035, z - 0.10), (x - 0.19, top + 0.012, z - 0.17), (x - 0.22, top + 0.010, 0.10), (x - 0.23, top + 0.05, 0.022), (x - 0.23, 1.11, 0.018), (x - 0.23, 1.14, 0.018)], 0.0065, 4, "stuff", names=own.RUBBER, dens=1.6, damp=0)
    S.box((x - 0.23, 1.16, 0.018), (0.085, 0.085, 0.036), "stuff", names="WALLPAPER_DARK WHITEWASH_DARK PLASTER", dens=2.6, skip="-z", damp=0, rot=(0, 0, 3),
          decal=on_face("+z", lambda c, rgb: kit.mix(rgb, "COAL", c.disc(c.w * 0.35, c.h * 0.42, 0.006) + c.disc(c.w * 0.65, c.h * 0.42, 0.006))))
    # --- mug, bread board with a heel of bread, newspaper
    mx, mz = 0.05, 0.50
    S.lathe((mx, top, mz), [(0.038, 0), (0.041, 0.004), (0.042, 0.085), (0.038, 0.085), (0.036, 0.030), (0.004, 0.028)], 8, "enamel", caps=False, dens=2.8, damp=0, dust=0.3)
    rod(S, [(mx + 0.040, top + 0.070, mz), (mx + 0.068, top + 0.062, mz + 0.006), (mx + 0.066, top + 0.030, mz + 0.006), (mx + 0.040, top + 0.022, mz)], 0.0055, CREAM, 4, dens=2.2, damp=0)
    newspaper(S, 0.36, 0.42, 14, 0.44, top + 0.006)
    S.box((0.40, top + 0.018, 0.17), (0.24, 0.018, 0.15), "wood", rot=(0, -8, 0), tone="dark", dens=1.9, damp=0, skip="-y")
    S.tube([(0.34, top + 0.055, 0.17), (0.355, top + 0.060, 0.172), (0.44, top + 0.058, 0.165), (0.455, top + 0.053, 0.163)], [0.030, 0.042, 0.043, 0.036], 7, "stuff", names="WOOD_DARK VARNISH WALLPAPER_DARK", solid=False, squash=A(1, 0.85, 1), dens=2.2, damp=0,
           capmat=("stuff", dict(names="WALLPAPER_DARK WALLPAPER", grit=0.5)))


def stool(S):
    h = 0.45
    for a, b in ((-0.19, -0.065), (-0.058, 0.06), (0.067, 0.19)):
        S.box((0.004, h - 0.016, (a + b) / 2), (0.37, 0.030, b - a), "wood", j=0.004, tone="varnish", dens=1.5, damp=0, decal=worktop)
    for x in (-1, 1):
        for z in (-1, 1):
            beam(S, (x * 0.175, 0, z * 0.165), (x * 0.135, h - 0.03, z * 0.130), (0.036, 0.036), tone="varnish", skip="-y+y", dens=1.3)
        beam(S, (x * 0.160, 0.17 + 0.03 * x, -0.15), (x * 0.158, 0.17 + 0.03 * x, 0.15), (0.022, 0.030), tone="varnish", dens=1.3, skip="-y+y")
    for z in (-1, 1):
        beam(S, (-0.14, h - 0.065, z * 0.134), (0.14, h - 0.065, z * 0.134), (0.020, 0.060), tone="varnish", dens=1.3, skip="-y+y")


def locker(S):
    S.box((0, 0.91, 0.25), (0.78, 1.70, 0.46), "heat_steel", rot=(0, 0, 0.5), j=0.005, tones=paint.GREEN, lost=0.10, skip="-y-z", dens=1.25, decal=own.locker)
    for x in (-0.35, 0.35):
        for z in (0.06, 0.44):
            steel(S, (x, 0.03, z), (0.045, 0.08, 0.045), None, skip="+y-y")
    for x, y in ((-0.045, 0.90), (0.02, 0.86)):
        rod(S, [(x, y + 0.05, 0.478), (x, y + 0.045, 0.505), (x + 0.004, y - 0.05, 0.505), (x, y - 0.055, 0.478)], 0.007, None, 4, dens=2.2)
    # on top: a parcel tied with string and a helmet nobody wears
    S.box((-0.19, 1.84, 0.24), (0.32, 0.17, 0.27), "stuff", rot=(0, 11, 0), j=0.008, names="WOOD_DARK WOOD STRAW", skip="-y", damp=0, decal=lambda c, rgb: kit.mix(rgb, "WALLPAPER_LIGHT", ((np.abs(c.u - c.w / 2) < 0.006) | (np.abs(c.v - c.h / 2) < 0.006)) * 0.7))
    S.lathe((0.19, 1.765, 0.26), [(0.142, 0), (0.120, 0.016), (0.112, 0.070), (0.080, 0.118), (0.010, 0.138)], 9, "heat_steel", tones=["WOOD", "WALLPAPER_DARK", "SAFETY_YELLOW_FADED"], lost=0.05, dens=1.7, damp=0, solid=False, squash=A(0.9, 1, 1.05))


def den_wall(S):
    """On the wall over the table and beside it: x 0 = x -84.5 on the map."""
    S.box((-0.95, 1.55, 0.014), (0.62, 0.44, 0.022), "wood", rot=(0, 0, 1.4), tone="varnish", dens=2.6, damp=0, skip="-z", decal=own.keys)
    B, w, h = turn(0, 0, -2.2), 0.28, 0.42
    S.quad(*[A(0.32, 1.60, 0.006) + B @ A(a * w / 2, b * h / 2, 0.012 * (b < 0) * (a > 0)) for a, b in ((-1, 1), (1, 1), (1, -1), (-1, -1))], "paper", layer="cut", dens=2.8, damp=0, folds=0, decal=calendar)
    # --- a rail with three hooks; a quilted jacket and a cap on it
    x = 1.60
    S.box((x, 1.80, 0.014), (0.50, 0.085, 0.024), "wood", rot=(0, 0, -0.8), tone="dark", dens=1.8, damp=0, skip="-z")
    for dx in (-0.17, 0.0, 0.17):
        rod(S, [(x + dx, 1.815, 0.02), (x + dx, 1.80, 0.070), (x + dx, 1.835, 0.085)], 0.006, None, 4, dens=2)
    q = dict(names="GUARD_QUILT GUARD_COAT_DARK GUARD_OLD_TROUSERS GUARD_OLD_COAT", damp=0, dens=1.3, weave=0.03)
    cx = x + 0.01
    S.tube([(cx, 1.80, 0.085), (cx + 0.004, 1.755, 0.095), (cx, 1.70, 0.100), (cx - 0.004, 1.45, 0.105), (cx + 0.006, 1.18, 0.110), (cx + 0.012, 0.98, 0.115)], [0.055, 0.090, 0.175, 0.205, 0.215, 0.235], 10, "cloth", solid=False, squash=A(1, 1, 0.42), bump=0.014, caps=False, decal=own.quilt, **q)
    for s in (-1, 1):
        S.tube([(cx + s * 0.155, 1.69, 0.100), (cx + s * 0.205, 1.56, 0.115), (cx + s * 0.222, 1.32, 0.120), (cx + s * (0.215 + 0.01 * s), 1.10, 0.135)], [0.050, 0.064, 0.058, 0.052], 7, "cloth", solid=False, squash=A(1, 1, 0.8), bump=0.007, decal=own.quilt, **q)
    S.tube([(cx - 0.17, 1.86, 0.075), (cx - 0.165, 1.80, 0.085), (cx - 0.16, 1.735, 0.09)], [0.030, 0.088, 0.080], 8, "cloth", names="GUARD_FUR_DARK GUARD_FUR GUARD_COLLAR_FUR", solid=False, squash=A(1, 1, 0.7), bump=0.012, damp=0, dens=1.6)


# ================================================================ the gate room

def bench(S):
    for i, (a, b) in enumerate(((0.025, 0.16), (0.172, 0.295), (0.310, 0.435))):
        S.box((0.012 * (i - 1), 0.445, (a + b) / 2), (1.29 - 0.03 * (i == 2), 0.034, b - a), "wood", j=0.004, rot=(0, 0, S.rng.normal(0, 0.25)), tone=("brown", "grey", "brown")[i], dens=1.35,
              paint=("PAINT_GREEN_FADED", "LAMPERIA_GREEN"), peel=0.62, decal=worktop)
    for x in (-0.48, 0.49):
        rod(S, bent([(x, 0, 0.045), (x, 0.41, 0.045), (x, 0.41, 0.41), (x, 0, 0.41)], 0.05), 0.017, paint.GREY, 5, 0.2)
        rod(S, [(x, 0.13, 0.045), (x, 0.13, 0.41)], 0.010, paint.GREY, 4)
    rod(S, [(-0.48, 0.13, 0.23), (0.49, 0.13, 0.23)], 0.010, paint.GREY, 4)
    S.box((-0.40, 0.475, 0.21), (0.16, 0.022, 0.24), "paper", rot=(0, 24, 0), dens=1.9, skip="-y", decal=lambda c, rgb: kit.mix(rgb, "CINDER", ((c.v % 0.022 < 0.010) & (c.edge > 0.02)) * 0.5))
    rod(S, [(0.50, 0, 0.20), (0.50, 0.004, 0.20), (0.50, 0.105, 0.20), (0.50, 0.105, 0.20), (0.50, 0.03, 0.20)], [0.038, 0.050, 0.050, 0.046, 0.044], None, 8, dens=1.8, caps=False)          # a tin for the cigarette ends


def fire_board(S):
    S.box((0, 1.45, 0.022), (1.06, 1.08, 0.030), "heat_steel", rot=(0, 0, 0.7), j=0.004, tones=own.RED, lost=0.03, skip="-z", dens=1.5, damp=0.4, decal=own.fire_board)
    for y in (1.02, 1.90):
        S.box((0, y, 0.006), (0.98, 0.07, 0.012), "wood", tone="dark", skip="-z")
    # --- a pointed bucket, the long hook, the axe
    x, y, z = -0.27, 1.50, 0.155
    S.tube([(x, y + 0.13, z), (x, y + 0.12, z), (x + 0.004, y - 0.17, z - 0.03), (x + 0.004, y - 0.18, z - 0.03)], [0.118, 0.120, 0.020, 0.004], 9, "heat_steel", tones=["LEAD_GREY", "FENCE_GREY", "SILICATE_DARK"], lost=0.16, dens=1.7, caps=False)
    S.tube([(x, y + 0.128, z), (x, y + 0.040, z), (x, y + 0.039, z)], [0.112, 0.082, 0.003], 9, "heat_steel", tones=None, dens=1.3, caps=False, solid=False)
    rod(S, bent([(x - 0.115, y + 0.12, z), (x - 0.075, y + 0.235, 0.075), (x + 0.075, y + 0.235, 0.075), (x + 0.115, y + 0.12, z)], 0.03), 0.005, None, 4, dens=2)
    rod(S, [(x, y + 0.245, 0.03), (x, y + 0.232, 0.085), (x, y + 0.26, 0.092)], 0.007, None, 4, dens=2)
    rod(S, [(-0.50, 1.12, 0.075), (0.52, 1.075, 0.075)], 0.017, ["WOOD_DARK", "WOOD", "STRAW"], 6, 0.0, dens=1.6)
    rod(S, [(0.52, 1.075, 0.075), (0.555, 1.073, 0.075), (0.60, 1.071, 0.075)], [0.021, 0.016, 0.003], None, 5, dens=1.8)
    for xx in (-0.36, 0.30):
        rod(S, [(xx, 1.098 - 0.045 * (xx + 0.36), 0.03), (xx, 1.062 - 0.045 * (xx + 0.36), 0.075), (xx, 1.10 - 0.045 * (xx + 0.36), 0.105)], 0.007, None, 4, dens=2)
    beam(S, (0.075, 1.72, 0.070), (0.125, 1.24, 0.070), (0.024, 0.032), tone="varnish", dens=1.7)
    S.box((0.030, 1.685, 0.070), (0.150, 0.075, 0.022), "heat_steel", rot=(0, 0, 6), tones=paint.GREY, lost=0.2, dens=2.3, taper=A(1, 1))
    S.box((-0.062, 1.675, 0.070), (0.045, 0.125, 0.012), "heat_steel", rot=(0, 0, 6), tones=["FENCE_GREY", "SILICATE"], lost=0.1, dens=2.3)
    for xx in (0.055, 0.135):
        rod(S, [(xx, 1.625, 0.03), (xx, 1.620, 0.100)], 0.006, None, 4, dens=2)
    # --- the sand box with its slanted lid, not quite shut
    w, d, lo, hi = 0.94, 0.37, 0.40, 0.50
    for s in (-1, 1):
        a, b, c, e = (s * w / 2, hi, 0.015), (s * w / 2, lo, d), (s * w / 2, 0, d), (s * w / 2, 0, 0.015)
        S.quad(*((a, b, c, e) if s < 0 else (b, a, e, c)), "heat_steel", tones=own.RED, lost=0.12, dens=1.3)
    S.quad((-w / 2, lo, d), (w / 2, lo, d), (w / 2, 0, d), (-w / 2, 0, d), "heat_steel", tones=own.RED, lost=0.10, dens=1.5, decal=own.sandbox)
    S.solids.append((A(0, 0.22, d / 2), np.eye(3), A(w / 2 - 0.01, 0.20, d / 2 - 0.01), S.name))
    S.frame((0, hi + 0.012, 0.02), (17, 0, 1.6))
    S.box((0, 0, 0.195), (w + 0.03, 0.022, 0.40), "heat_steel", tones=own.RED, lost=0.16, dens=1.3, j=0.003)
    S.frame()
    S.grid([[(-0.62 + 0.2 * k + 0.02 * i, 0.012 * (2 - i) * (1 if 0 < k < 4 else 0), 0.37 + 0.06 * i + 0.02 * np.sin(k * 2)) for k in range(5)] for i in range(3)], "stuff", names="MUD DIRT STRAW", grit=0.6, dust=0)


# ================================================================ heating and water: the switchboard, its feed, the workbench

def switchboard(S, f, g):
    w, h, d = 1.08, 1.90, 0.33
    t = 0.022
    for x in (-w / 2 + t / 2, 0.0, w / 2 - t / 2):
        steel(S, (x, h / 2 + 0.03, d / 2 + 0.005), (t, h - 0.06, d - 0.01), paint.GREY, skip="-y+y-z", dens=1.2)
    steel(S, (0, h - 0.012, d / 2 + 0.005), (w + 0.02, 0.026, d + 0.01), paint.GREY, skip="-z", dens=1.2)
    steel(S, (0, 0.055, d / 2 + 0.005), (w, 0.11, d - 0.02), paint.GREY, skip="-z-y", dens=1.2, lost=0.24)
    # --- the right half is shut, its lower corner bent out
    S.box((w / 4 + 0.002, h / 2 + 0.045, d + 0.006), (w / 2 - 0.02, h - 0.14, 0.018), "heat_steel", rot=(0.4, 0.8, 0.5), tones=paint.GREY, lost=0.10, skip="-z", dens=1.7, decal=own.board_door)
    rod(S, [(0.045, 0.99, d + 0.01), (0.045, 0.99, d + 0.045), (0.050, 0.90, d + 0.047)], 0.009, None, 5, dens=2.2)
    # --- the left half has lost its door: only the hinges are left
    x0, x1, zp = -w / 2 + t, -t / 2, 0.10
    S.quad((x0, h - 0.03, zp), (x1, h - 0.03, zp), (x1, 0.11, zp), (x0, 0.11, zp), "stuff", names=own.SLATE, dens=1.7, damp=0.5, decal=lambda c, rgb: own.board_inside(_front(c), rgb))
    S.solids.append((A((x0 + x1) / 2, h / 2, 0.05), np.eye(3), A(0.26, 0.9, 0.045), S.name))
    for y in (0.45, 1.50):
        rod(S, [(x0 - 0.012, y - 0.04, d + 0.008), (x0 - 0.012, y + 0.04, d + 0.008)], 0.012, None, 5, dens=2)
    for x, a in ((-0.40, 2), (-0.205, -3)):
        S.box((x, 1.665, zp + 0.055), (0.145, 0.20, 0.105), "stuff", rot=(0, 0, a), names=own.RUBBER, dens=2.7, taper=A(0.92, 0.9), decal=own.meter, skip="-z")
    for i in range(6):                                             # porcelain fuses: one is out, one burned
        x = -0.485 + 0.080 * i
        if i != 4:
            S.tube([(x, 1.335, zp), (x, 1.335, zp + 0.040), (x, 1.335, zp + 0.070)], [0.031, 0.029, 0.016], 6, "stuff", names="WALLPAPER_DARK WHITEWASH_DARK PLASTER", dens=2.3, bias=0.1 if i == 3 else 0.55)
    for x, a in ((-0.40, 32), (-0.18, -38)):                       # two knife switches, one thrown, one open
        S.box((x, 0.72, zp + 0.018), (0.17, 0.26, 0.036), "stuff", names="COAL TAR CINDER", dens=2.0, skip="-z")
        S.frame((x, 0.66, zp + 0.05), (a, 0, 0))
        for dx in (-0.050, 0, 0.050):
            S.box((dx, 0.075, 0), (0.014, 0.15, 0.007), "heat_steel", tones=["RUST", "VARNISH", "COPPER_DARK"], lost=0, dens=2.4, skip="-y")
        S.box((0, 0.155, 0.004), (0.14, 0.026, 0.026), "stuff", names=own.RUBBER, dens=2.4)
        S.frame()
    # --- three conduits up into the ceiling, all on one bar now and then
    top = g["ceiling"] - f + 0.10
    xs = (0.13, 0.24, 0.36)
    for i, x in enumerate(xs):
        rod(S, bent([(x, h - 0.02, 0.17), (x, h + 0.16 + 0.05 * i, 0.17), (x + 0.03, h + 0.32 + 0.05 * i, 0.045), (x + 0.03, top, 0.045)], 0.05), 0.016, paint.GREY, 5, 0.14, dens=1.2, caps=False, solid=False)
        ring_at(S, (x, h + 0.012, 0.17), (0, 1, 0), 0.027, 0.035, n=6, tones=paint.GREY, lost=0.1, dens=1.8)
    for y in (2.75, 3.75, 4.75, 5.55):
        S.box((0.273, y, 0.031), (0.34, 0.030, 0.058), "heat_steel", skip="-z", rot=(0, 0, S.rng.normal(0, 1.4)), solid=False, dens=1.3)
    ring_at(S, (g["feedIn"], h + 0.012, 0.17), (0, 1, 0), 0.040, 0.040, n=6, tones=paint.GREY, lost=0.1, dens=1.8)


def _front(c):
    c.face = "+z"                                                  # a single quad has no face name; the decals ask for the front
    return c


def feed(S, f, g, X):
    """The mains cable: out of the south wall (the instrument room is behind it), west through the partition, down into the board."""
    y, x0, xb, z = g["feedY"] - f, X(g["feedX"]), X(g["boardX"] + g["feedIn"]), 0.045
    rod(S, bent([(x0, y, -0.12), (x0, y, z), (xb, y, z), (xb, 2.30, z), (xb, 2.12, 0.17), (xb, 1.86, 0.17)], 0.07), 0.024, ["COAL", "TAR", "CINDER", "LEAD_GREY"], 6, 0.0, dens=1.1, caps=False)
    sleeve(S, (x0, y, 0), (0, 0, 1), 0.024, 0.3)
    for x, d in ((X(g["wallX"] + 0.1), 1), (X(g["wallX"] - 0.1), -1)):
        sleeve(S, (x, y, z), (d, 0, 0), 0.024, z)
    n = int((x0 - xb) / 0.75)
    for i in range(n):
        x = xb + 0.35 + (x0 - xb - 0.6) * i / (n - 1) + S.rng.uniform(-0.05, 0.05)
        if abs(x - X(g["wallX"])) > 0.25:
            S.box((x, y, 0.036), (0.026, 0.075, 0.072), "heat_steel", skip="-z", solid=False, dens=1.3)
    for yy in (3.7, 3.05, 2.5):
        S.box((xb, yy, 0.036), (0.075, 0.026, 0.072), "heat_steel", skip="-z", solid=False, dens=1.3)


def workbench(S):
    table(S, -0.83, 0.83, 0.03, 0.49, 0.80, 0.075, "dark", n=3, thick=0.055, low=0.20)
    top = 0.803
    S.box((0.02, 1.52, 0.013), (1.32, 0.62, 0.020), "wood", rot=(0, 0, -0.7), tone="brown", dens=1.7, damp=0, skip="-z", decal=own.tool_board)
    # --- a vice
    x, z, t = 0.58, 0.36, paint.BLUE
    steel(S, (x, top + 0.045, z - 0.03), (0.11, 0.09, 0.14), t, skip="-y", dens=1.9, damp=0)
    for dz, tilt in ((-0.02, 0), (0.075, 0)):
        steel(S, (x, top + 0.115, z + dz), (0.145, 0.060, 0.034), t, lost=0.2, dens=2.2, damp=0)
    rod(S, [(x, top + 0.070, z + 0.04), (x, top + 0.070, z + 0.175)], 0.014, None, 6, dens=2)
    rod(S, [(x - 0.075, top + 0.095, z + 0.165), (x + 0.075, top + 0.045, z + 0.165)], 0.006, None, 4, dens=2)
    # --- an open tool box, a coil of tow, an elbow being mended, a tin of grease
    c, q = A(-0.42, top, 0.22), turn(0, 9, 0)
    P = lambda a, b, d: c + q @ A(a, b, d)
    for a, b, s in ((0, -0.095, (0.40, 0.13, 0.010)), (0, 0.095, (0.40, 0.13, 0.010)), (-0.197, 0, (0.010, 0.13, 0.19)), (0.197, 0, (0.010, 0.13, 0.19))):
        steel(S, P(a, 0.066, b), s, paint.GREEN, q, lost=0.14, dens=1.7, damp=0, skip="-y")
    S.box(P(0, 0.055, 0), (0.38, 0.05, 0.18), "stuff", rot=q, names="COAL WOOD_DARK LEAD_GREY", cell=0.05, k=1.0, big=1.0, dens=2.2, skip="-y-x+x-z+z", damp=0)
    rod(S, [P(-0.20, 0.10, 0), P(-0.17, 0.21, 0.02), P(0.17, 0.21, 0.02), P(0.20, 0.10, 0)], 0.008, None, 4, dens=2)
    rod(S, [P(-0.13, 0.085, -0.04), P(0.15, 0.135, 0.05)], 0.011, None, 5, dens=2.2)
    rod(S, bent([(0.02, top + 0.032, 0.30), (0.17, top + 0.032, 0.25), (0.23, top + 0.032, 0.38)], 0.045), 0.030, paint.BLUE, 6, 0.2, dens=1.7, damp=0)
    S.tube([(0.02 + 0.06 * np.cos(a), top + 0.022, 0.13 + 0.05 * np.sin(a)) for a in np.arange(7) * 2 * np.pi / 7], 0.021, 4, "stuff", closed=True, names="WOOL_DARK WOOL STRAW", grit=0.7, dens=1.8, damp=0)
    can(S, (0.28, top, 0.14), 0.045, 0.085, paint.GREEN, open_=True)
    # --- under it: bits of pipe and a tap box
    for i, (z0, y0, L, r) in enumerate(((0.12, 0.245, 1.15, 0.030), (0.20, 0.240, 0.95, 0.024), (0.155, 0.287, 0.80, 0.020))):
        rod(S, [(-0.62 + 0.05 * i, y0, z0), (-0.62 + 0.05 * i + L, y0, z0 + 0.03)], r, (None, paint.BLUE, None)[i], 6, 0.2, dens=1.2)
    S.box((0.52, 0.31, 0.28), (0.34, 0.18, 0.26), "wood", rot=(0, -6, 0), tone="grey", dens=1.2, j=0.004, skip="-y", decal=on_face("+z", lambda c, rgb: own.brushed(c, rgb, c.text("ДУ 25", 0.05, 0.05, 0.045, 0.011, 4), "TAR", 0.85)))


def can(S, c, r, h, tones, open_=False, words=None):
    x, y, z = c
    prof = [(r, 0), (r, h * 0.96), (r * 1.04, h)] + ([(r * 0.9, h * 0.98), (0.003, h * 0.72)] if open_ else [(r * 0.9, h * 0.985), (0.003, h * 0.98)])
    S.lathe((x, y, z), prof, 7, "heat_steel", tones=tones, lost=0.12, dens=1.9, damp=0, caps=False, decal=words)


# ================================================================ gas

def pipe(S, pts, r, corner=0.09, joints=(), **k):
    S.tube(bent(pts, corner), r, 7, "heat_steel", caps=False, tones=own.YELLOW, joints=joints, **{"lost": 0.05, "dens": 1.25, "dust": 0.6, **k})


def union(S, c, axis, r):
    ring_at(S, c, axis, r + 0.014, 0.085, n=7, tones=own.YELLOW, lost=0.20, dens=1.6)


def mesh(S, tl, tr, br, bl, **k):
    """Chain link in an angle-iron frame, a little slack in it."""
    tl, tr, br, bl = A(*tl), A(*tr), A(*br), A(*bl)
    n = kit.unit(np.cross(bl - tl, tr - tl))
    g = [[(tl + (tr - tl) * a) * (1 - b) + (bl + (br - bl) * a) * b + n * 0.018 * np.sin(np.pi * a) * np.sin(np.pi * b) for a in (0, 0.5, 1)] for b in (0, 0.5, 1)]
    S.grid(g, "heat_steel", layer="cut", dens=1.9, tones=paint.GREY, lost=0.16, dust=0, decal=lambda c, rgb: netting(c, rgb, step=0.070, wire=0.010), **k)


def gas_room(S, f, g, X, k):
    """The gas comes up here: x 0 = the riser, east is -x. A cage of mesh round everything that can be turned."""
    r, y1, zw, zr = g["r"], g["y"] - f, 0.115, g["wallZ"] - g["riserZ"]
    east = X(g["partition"])
    pipe(S, [(0, UNDER, zr), (0, 2.13, zr), (0, 2.30, zw), (0, y1, zw), (east, y1, zw)], r, joints=[(0, 0.10, zr), (0, 0.80, zr), (0, 1.62, zr), (0, 3.3, zw)])
    sleeve(S, (0, 0, zr), (0, 1, 0), r, 0.4)
    sleeve(S, (east + 0.1, y1, zw), (1, 0, 0), r, zw)
    valve(S, 0, 0.62, zr, 0.052, 0.088, (4, -5, 24), paint.OXIDE)
    # --- the regulator: a flat drum on its side with the spring's bonnet in front, a thin pipe back to the line
    ry, zf = 1.16, zr + 0.06
    S.tube([(0, ry, zr - 0.085), (0, ry, zr - 0.060), (0, ry, zr + 0.020), (0, ry, zr + 0.020), (0, ry, zr + 0.042), (0, ry, zr + 0.042), (0, ry, zr + 0.085)], [0.07, 0.132, 0.140, 0.158, 0.158, 0.140, 0.055], 12, "heat_steel", tones=paint.GREY, lost=0.10, dens=1.7,
           joints=[(0.02, ry - 0.16, zr)])
    S.tube([(0, ry, zr + 0.08), (0, ry, zr + 0.185), (0, ry, zr + 0.195), (0, ry, zr + 0.225)], [0.042, 0.040, 0.022, 0.020], 7, "heat_steel", tones=paint.GREY, lost=0.18, dens=2)
    for y in (ry - 0.185, ry + 0.185):
        ring_at(S, (0, y, zr), (0, 1, 0), r + 0.032, 0.035, n=8, tones=own.YELLOW, lost=0.22, dens=1.8)
    rod(S, bent([(0.10, ry + 0.09, zr + 0.01), (0.19, ry + 0.09, zr + 0.01), (0.19, 1.60, zr), (0, 1.60, zr)], 0.04), 0.009, ["VARNISH", "GUARD_BRASS"], 4, 0.05, dens=1.7)
    gauge(S, (-0.17, 1.66, zr + 0.055), 25, 0.066, tilt=(-4, -6, -5), cracked=True)
    rod(S, bent([(0, 1.515, zr), (-0.17, 1.515, zr + 0.055), (-0.17, 1.60, zr + 0.055)], 0.03), 0.010, None, 5, dens=1.8)
    # --- up the brick and along over the window
    for y in (2.75, 3.75, 4.55):
        clip(S, 0, y, zw, r + 0.006)
    union(S, (0, 3.30, zw), (0, 1, 0), r)
    for x in (-0.75, -2.35, -3.9):
        bracket(S, x, [(y1, zw, r)], y1 - 0.10, y1 + 0.09)
    union(S, (-2.0, y1, zw), (1, 0, 0), r)
    # --- the cage. Posts stand clear of the partition by the thickness of a hand
    xl, xr, zc, h = -0.485, 0.470, 1.085, 1.89
    t = 0.038
    for x, z in ((xl, zc), (xr, zc), (xl, 0.03)):
        steel(S, (x, h / 2, z), (t, h, t), paint.GREY, lost=0.16, skip="-y", dens=1.2)
    for y in (0.07, h - t / 2):
        steel(S, (0, y, zc), (xr - xl, t * 0.9, t * 0.7), paint.GREY, skip="-x+x", dens=1.2)
        steel(S, (xl, y, zc / 2), (t * 0.7, t * 0.9, zc - 0.05), paint.GREY, skip="-z+z", dens=1.2)
    mesh(S, (xl, h - 0.03, 0.04), (xl, h - 0.03, zc), (xl, 0.09, zc), (xl, 0.09, 0.04))
    mesh(S, (xl, h - 0.005, 0.02), (xr, h - 0.005, 0.02), (xr, h - 0.005, zc), (xl, h - 0.005, zc))
    d0, d1, zd = -0.24, 0.44, zc + 0.016                           # the leaf; the strip beside it is fixed
    steel(S, (d0 - 0.028, h / 2, zc), (0.030, h - 0.1, 0.030), paint.GREY, skip="-y+y", dens=1.2)
    mesh(S, (xl, h - 0.04, zc), (d0 - 0.03, h - 0.04, zc), (d0 - 0.03, 0.09, zc), (xl, 0.09, zc))
    S.frame((d1, 0.11, zd), (0, 0, 0.9))                           # it has sagged on its hinges
    w, q = d1 - d0, 1.70
    for x in (-w + 0.015, -0.015):
        steel(S, (x, q / 2, 0), (0.030, q, 0.028), own.YELLOW, lost=0.14, dens=1.4)
    for y in (0.015, 0.86, q - 0.015):
        steel(S, (-w / 2, y, 0), (w - 0.04, 0.030, 0.024), own.YELLOW, lost=0.14, skip="-x+x", dens=1.4)
    mesh(S, (-w + 0.02, q - 0.02, 0), (-0.02, q - 0.02, 0), (-0.02, 0.02, 0), (-w + 0.02, 0.02, 0))
    S.box((-w / 2 - 0.02, 1.24, 0.024), (0.36, 0.25, 0.004), "heat_steel", rot=(0, 0, -2.5), tones=paint.GREY, dens=2.5, skip="-z", decal=own.sign(("ГАЗ", "НЕ КУРИ"), size=0.036), damp=0.3)
    S.frame()
    for y in (0.40, 1.52):
        rod(S, [(d1 + 0.012, y, zd), (d1 + 0.012, y + 0.09, zd)], 0.014, None, 5, dens=1.8)
    lock(S, d0 - 0.004, 0.98, zd + 0.022)


def lock(S, x, y, z):
    """A padlock through two eyes."""
    S.box((x, y, z - 0.004), (0.100, 0.032, 0.006), "heat_steel", rot=(0, 0, 3), dens=2.2)
    rod(S, [(x - 0.016, y - 0.045, z + 0.012), (x - 0.016, y - 0.010, z + 0.012), (x, y + 0.008, z + 0.012), (x + 0.016, y - 0.010, z + 0.012), (x + 0.016, y - 0.045, z + 0.012)], 0.0048, ["LEAD_GREY", "FENCE_GREY"], 4, 0.0, dens=2.4)
    S.box((x + 0.002, y - 0.070, z + 0.013), (0.058, 0.056, 0.026), "heat_steel", rot=(0, 0, 7), tones=["VARNISH", "GUARD_BRASS"], lost=0.06, dens=2.8, decal=on_face("+z", lambda c, rgb: kit.mix(rgb, "COAL", c.disc(c.w / 2, c.h * 0.5, 0.006))))


def cylinders(S):
    for x, z, h, tones, text, lean in ((0.20, 0.17, 1.38, paint.BLUE, "КИСЛ", 1.0), (-0.17, 0.18, 1.30, own.RED, "ПРОПАН", -1.4)):
        S.frame((x, 0, z), (0, 20 if x > 0 else -35, lean))
        S.lathe((0, 0, 0), [(0.100, 0), (0.112, 0.012), (0.112, h - 0.22), (0.100, h - 0.14), (0.060, h - 0.075), (0.036, h - 0.06), (0.036, h - 0.035)], 10, "heat_steel", tones=tones, lost=0.06, dens=1.4, decal=own.bottle_words(text))
        S.lathe((0, h - 0.04, 0), [(0.044, 0), (0.046, 0.01), (0.044, 0.10), (0.030, 0.125)], 7, "heat_steel", tones=paint.GREY if x > 0 else own.RED, lost=0.18, dens=1.8)
        S.frame()
    for y, dip in ((0.98, 0.03), (0.42, 0.04)):                    # two chains, hook to hook
        S.tube([(-0.36, y + 0.04, -0.03), (-0.345, y + 0.03, 0.05), (-0.30, y, 0.22), (-0.19, y - dip, 0.315), (0.02, y - dip * 1.5, 0.315), (0.20, y - dip, 0.305), (0.325, y, 0.20), (0.345, y + 0.03, 0.05), (0.36, y + 0.04, -0.03)], 0.0095, 4, "heat_steel", caps=False, dens=2.0, decal=own.chain, solid=False)
        for x in (-0.352, 0.352):
            S.box((x, y + 0.036, 0.010), (0.070, 0.070, 0.014), "heat_steel", rot=(0, 0, 8), skip="-z", dens=2)


def gas_store(S, f, g, M):
    """Through the store: along the outer wall, across under the ceiling on rods, out through the end wall. Map axes (+x east)."""
    r, y = g["r"], g["y"] - f
    zw = g["wallZ"] - 0.115
    p = lambda x, z: tuple(M(x, z, y))
    a, b, z2 = g["partition"], g["turnX"], g["outZ"]
    pipe(S, [p(a, zw), p(b, zw), p(b, z2), p(g["endX"], z2)], r, joints=[p(-46.6, zw), p(b, 97.4)], dens=1.15)
    sleeve(S, p(a + 0.1, zw), (1, 0, 0), r, 0.115)
    sleeve(S, p(g["endX"] - 0.2, z2), (-1, 0, 0), r, 0.4)
    union(S, p(-46.6, zw), (1, 0, 0), r)
    union(S, p(b, 97.4), (0, 0, 1), r)
    top = g["ceiling"] - f + 0.06
    for x, z, along in ((-49.0, zw, 0), (-46.0, zw, 0), (-44.1, zw, 0), (b, 98.7, 2), (b, 96.75, 2)):      # hanging rods: a strap under the pipe, a nut on the ceiling
        c = M(x, z, y)
        q = A(*c)
        side = A(0, 0, 1) if along == 0 else A(1, 0, 0)
        for s in (-1, 1):
            rod(S, [q + side * s * (r + 0.012) + A(0, -r * 0.6, 0), A(q[0], top, q[2]) + side * s * (r + 0.012)], 0.006, None, 4, dens=1.1, caps=False, solid=False)
        S.tube([q + side * -(r + 0.012) + A(0, -r * 0.5, 0), q + A(0, -r - 0.010, 0), q + side * (r + 0.012) + A(0, -r * 0.5, 0)], 0.012, 4, "heat_steel", dens=1.4, solid=False)
        S.box((q[0], g["ceiling"] - f - 0.012, q[2]), (0.10 if along == 2 else 0.15, 0.022, 0.15 if along == 0 else 0.10), "heat_steel", skip="+y", dens=1.3, solid=False, tones=paint.GREY)


def gas_roof(S, f, g, M):
    """Out of the end wall and along it over the flat roof of the social room, on two stands. Weather: more rust."""
    r, y = g["r"], g["y"] - f
    p = lambda x, z: tuple(M(x, z, y))
    x = g["outX"]
    pipe(S, [p(g["endX"], g["outZ"]), p(x, g["outZ"]), p(x, g["forgeZ"])], r, joints=[p(x, 94.6), p(x, 91.55), p(x, 96.05)], lost=0.12, corner=0.08, dens=1.4)
    sleeve(S, p(g["endX"] + 0.2, g["outZ"]), (1, 0, 0), r, 0.4)
    sleeve(S, p(x, g["forgeZ"] + 0.2), (0, 0, 1), r, 0.22)
    union(S, p(x, 93.55), (0, 0, 1), r)
    ring_at(S, p(x, 95.35), (0, 0, 1), r + 0.034, 0.036, n=8, tones=own.YELLOW, lost=0.3, dens=1.8)
    ring_at(S, p(x, 95.31), (0, 0, 1), r + 0.034, 0.036, n=8, tones=own.YELLOW, lost=0.3, dens=1.8)
    roof = g["roofY"] - f
    for z, lean in ((94.6, 2.2), (92.4, -1.5)):
        c = M(x, z, roof)
        S.box((c[0], roof + 0.045, c[2]), (0.26, 0.11, 0.30), "boiler_plinth", rot=(0, 5 * lean, 0), j=0.010, skip="-y", dens=1.5, damp=0)
        for s in (-1, 1):
            beam(S, (c[0] + s * 0.085, roof + 0.09, c[2]), (c[0] + s * 0.068, y - r - 0.012, c[2] + 0.004 * lean), (0.032, 0.032), "heat_steel", tones=paint.GREY, lost=0.30, skip="-y+y", dens=1.5)
        steel(S, (c[0], y - r - 0.018, c[2]), (0.20, 0.028, 0.050), paint.GREY, (0, 0, lean), lost=0.3, dens=1.6)
        q = r + 0.008
        S.tube([(c[0] - q, y - r, c[2]), (c[0] - q, y + 0.01, c[2]), (c[0], y + q, c[2]), (c[0] + q, y + 0.01, c[2]), (c[0] + q, y - r, c[2])], 0.007, 4, "heat_steel", dens=1.5, caps=False, solid=False)


def gas_forge(S, f, g):
    """The forge's end: through the north wall, down the corner to a cock and into the floor. x 0 = the pipe, z 0 = the wall."""
    r, y, z = g["r"], g["y"] - f, 0.13
    pipe(S, [(0, y, -0.25), (0, y, z), (0, UNDER, z)], r, joints=[(0, 1.55, z), (0, 0.10, z), (0, 3.1, z)])
    sleeve(S, (0, y, 0), (0, 0, 1), r, 0.25)
    sleeve(S, (0, 0, z), (0, 1, 0), r, 0.13)
    valve(S, 0, g["cockY"] - f, z, 0.052, 0.085, (3, 6, 15), paint.OXIDE)
    union(S, (0, 3.1, z), (0, 1, 0), r)
    for yy in (0.55, 2.05, 3.8):
        clip(S, 0, yy, z, r + 0.006)
    gauge(S, (-0.15, 1.80, z + 0.03), -70, 0.060, tilt=(-3, -8, 5))
    rod(S, bent([(0, 1.665, z), (-0.15, 1.665, z + 0.03), (-0.15, 1.745, z + 0.03)], 0.03), 0.010, None, 5, dens=1.8)
    S.box((0.0, 2.36, z + r + 0.012), (0.30, 0.13, 0.004), "heat_steel", rot=(0, 0, 3.5), tones=paint.GREY, dens=2.5, skip="-z", decal=own.sign(("ГАЗ",), size=0.050), damp=0)


# ================================================================ the store

def shelf(S):
    W, D = 1.0, 0.44
    ys = (0.16, 0.70, 1.22, 1.72)
    for x in (-W + 0.02, W - 0.02):
        for z in (0.03, D + 0.02):
            steel(S, (x + S.rng.normal(0, 0.004), 0.95, z), (0.036, 1.90, 0.036), paint.GREEN, (0, 0, 0.3), lost=0.16, skip="-y", dens=1.1)
    for i, y in enumerate(ys):
        steel(S, (0, y, 0.025 + D / 2), (2 * W - 0.03, 0.028, D), paint.GREEN, (0.4 * (i - 1), 0, (-0.3, 0.5, -0.2, 0.3)[i]), lost=0.14, j=0.003, dens=1.05)
    at = [y + 0.016 for y in ys]
    # top: jars and a carton; middle: tins, one knocked over; low: rags and boxes; bottom: a crate, a canister
    for x, z, q in ((-0.80, 0.22, 0), (-0.66, 0.30, 3), (0.62, 0.26, 2)):
        jar(S, (x, at[2] + 0.008, z), q, 1.7, 0.20)
    S.box((-0.25, at[2] + 0.115, 0.23), (0.42, 0.22, 0.30), "stuff", names="WOOD_DARK WOOD STRAW", rot=(0, 6, 1), j=0.008, skip="-y", decal=on_face("+z", lambda c, rgb: own.brushed(c, kit.mix(rgb, "WALLPAPER_LIGHT", c.rect(c.w * 0.45, 0, c.w * 0.45 + 0.05, 0.09, 0.004) * 0.6), c.text("БОЛТЫ", 0.05, 0.10, 0.042, 0.010, 8), "TAR", 0.85)))
    S.box((0.26, at[2] + 0.075, 0.22), (0.30, 0.14, 0.26), "stuff", names="MUD WOOD_DARK WOOD", rot=(0, -9, 0), j=0.006, skip="-y")
    for i, (x, z, r, h, t) in enumerate(((-0.82, 0.26, 0.085, 0.20, own.RED), (-0.61, 0.20, 0.075, 0.17, paint.GREEN), (-0.44, 0.31, 0.052, 0.11, CREAM), (0.30, 0.24, 0.090, 0.22, paint.BLUE))):
        can(S, (x, at[1], z), r, h, t, open_=i == 2, words=(lambda c, rgb: own.brushed(c, rgb, c.text("СУРИК", c.w * 0.05, 0.05, 0.030, 0.008, 4), "PLASTER", 0.85)) if i == 0 else None)
    S.tube([(-0.15, at[1] + 0.054, 0.24), (0.02, at[1] + 0.054, 0.30)], 0.052, 7, "heat_steel", tones=own.YELLOW, lost=0.16, dens=1.9, damp=0)
    S.box((0.68, at[1] + 0.11, 0.25), (0.36, 0.21, 0.30), "wood", rot=(0, 7, 0), tone="grey", j=0.004, dens=1.3, skip="-y")
    S.box((-0.55, at[0] + 0.14, 0.25), (0.66, 0.27, 0.34), "wood", rot=(0, -3, 0), tone="brown", j=0.005, dens=1.2, skip="-y", decal=on_face("+z", lambda c, rgb: own.brushed(c, rgb, c.text("КРАНЫ", 0.08, 0.09, 0.060, 0.014, 11), "TAR", 0.80)))
    cloth = dict(names="MUD WOOD_DARK WOOL_DARK STRAW", dens=1.4)
    S.grid([[(0.02 + 0.13 * k + 0.02 * i, y + S.rng.uniform(-0.02, 0.03), z) for k in range(5)] for i, (y, z) in enumerate(((at[0] + 0.02, 0.06), (at[0] + 0.15, 0.16), (at[0] + 0.17, 0.32), (at[0] + 0.06, 0.45), (at[0] - 0.12, 0.475)))], "cloth", decal=lambda c, rgb: rag(c, rgb)[0], **cloth)
    steel(S, (0.79, at[0] + 0.17, 0.26), (0.17, 0.32, 0.27), paint.GREEN, (0, 4, 0), lost=0.16, j=0.006, dens=1.4, skip="-y", decal=lambda c, rgb: kit.mix(rgb, "COAL", c.strokes([[(0.03, 0.06), (c.w - 0.03, c.h - 0.04)], [(0.03, c.h - 0.04), (c.w - 0.03, 0.06)]], 0.010) * 0.5) if c.face in "+x-x" else rgb)
    rod(S, [(0.79, at[0] + 0.33, 0.19), (0.79, at[0] + 0.375, 0.21), (0.79, at[0] + 0.375, 0.31), (0.79, at[0] + 0.33, 0.33)], 0.009, paint.GREEN, 4)


def full_sack(S, c, s):
    n, m = len(S.solids), len(S.parts)
    sack(S, c, s)
    for q in S.parts[m:]:                                          # the cellar's sacks, but ten years on a wet floor
        q["o"].update(names="TAR WOOD_DARK WOOD DIRT WALLPAPER_DARK", weave=0.12, decal=own.sacking(q["o"].get("decal")))
    del S.solids[n:]                                               # its own shadow box is fatter than its shoulders and would blacken it


def brooms(S):
    """The corner of whoever sweeps here. x 0 = x -43.7."""
    stick = ["WOOD_DARK", "WOOD", "STRAW"]
    # --- a besom, head up; a yard brush; a mop: all leaning on the wall, none of them the same way
    S.tube([(-0.95, 0.0, 0.30), (-0.93, 0.90, 0.13)], 0.015, 5, "wood", tone="brown", dens=1.4)
    S.tube([(-0.93, 0.86, 0.137), (-0.929, 0.98, 0.120), (-0.927, 1.18, 0.105), (-0.920, 1.42, 0.110)], [0.022, 0.036, 0.075, 0.120], 8, "stuff", names="WOOD_DARK WOOD VARNISH", grit=0.6, bump=0.014, solid=False, squash=A(1, 1, 0.75), dens=1.8, decal=own.twigs, damp=0)
    rod(S, [(-0.66, 0.10, 0.25), (-0.72, 1.45, 0.03)], 0.014, stick, 5, 0.0)
    S.box((-0.655, 0.115, 0.255), (0.36, 0.045, 0.070), "wood", rot=(8, 8, 2), tone="dark", dens=1.6)
    S.box((-0.655, 0.050, 0.265), (0.34, 0.100, 0.062), "stuff", rot=(8, 8, 2), names="MUD WOOD_DARK WOOL_DARK", taper=A(0.96, 0.8), dens=1.9, decal=own.twigs, skip="+y-y")
    # --- a bucket with the mop in it
    x, z = -0.26, 0.29
    S.lathe((x, 0, z), [(0.105, 0), (0.108, 0.012), (0.145, 0.27), (0.152, 0.278), (0.142, 0.272), (0.118, 0.10), (0.003, 0.09)], 10, "heat_steel", tones=["LEAD_GREY", "FENCE_GREY", "SILICATE", "CONCRETE"], lost=0.10, dens=1.6, caps=False)
    rod(S, bent([(x - 0.148, 0.262, z), (x - 0.12, 0.17, z + 0.115), (x + 0.12, 0.17, z + 0.115), (x + 0.148, 0.262, z)], 0.04), 0.005, None, 4, dens=2, solid=False)
    rod(S, [(x + 0.02, 0.13, z + 0.02), (x - 0.05, 1.38, 0.03)], 0.014, stick, 5, 0.0)
    S.tube([(x + 0.012, 0.34, z - 0.02), (x + 0.014, 0.28, z - 0.01), (x + 0.02, 0.12, z + 0.01)], [0.025, 0.085, 0.105], 8, "cloth", names="MUD CINDER WOOL_DARK SILICATE_DARK", bump=0.016, dens=1.6, decal=own.twigs)
    # --- two sacks, one leaning on the other
    full_sack(S, (0.36, 0.31, 0.28), (0.50, 0.62, 0.42))
    S.frame((0.84, 0, 0.27), (0, 0, 7))
    full_sack(S, (0, 0.265, 0), (0.44, 0.52, 0.40))
    S.frame()
    S.grid([[(0.10 + 0.14 * k, 0.010 * (1 - abs(i - 1)) * (0 < k < 4) + 0.001, 0.46 + 0.045 * i + 0.012 * np.sin(k * 2.2)) for k in range(5)] for i in range(3)], "stuff", names="CONCRETE_DARK SILICATE_DARK CONCRETE", grit=0.6, dust=0)     # what leaked out of it


def annex(S):
    n = json.load(open(DATA, encoding="utf8"))["ANNEX"]
    f, gas, el = n["heat"]["floor"], n["gas"], n["furniture"]["power"]
    at = {q["piece"]: q["at"] for q in n["furniture"]["items"] + gas["items"]}
    east = lambda p: lambda x: x - at[p][0]                        # map x -> the piece's own x, for things that look north
    west = lambda p: lambda x: at[p][0] - x
    flat = lambda p: lambda x, z, y: A(x - at[p][0], y, z - at[p][1])
    for name, make in dict(bunk=bunk, den_table=den_table, stool=stool, locker=locker, den_wall=den_wall, bench=bench, fire_board=fire_board,
                           switchboard=lambda s: switchboard(s, f, el), feed=lambda s: feed(s, f, el, east("feed")), workbench=workbench,
                           gas_room=lambda s: gas_room(s, f, gas, west("gas_room"), n), cylinders=cylinders, gas_store=lambda s: gas_store(s, f, gas, flat("gas_store")),
                           gas_roof=lambda s: gas_roof(s, f, gas, flat("gas_roof")), gas_forge=lambda s: gas_forge(s, f, gas), shelf=shelf, brooms=brooms).items():
        S.piece(name)
        S.frame()
        make(S)
