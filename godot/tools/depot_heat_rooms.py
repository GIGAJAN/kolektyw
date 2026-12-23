"""What the pipes of depot 6's annex feed in each room (#945), part of the set "heat" (depot_heat_shapes.py, same axes): the boilers'
low header and its risers, a radiator and a sink in the guard's den, the water meter and the pump, the way down to the cellar.

X(x) turns a map x into the room's own; every number comes from the data ("ANNEX" -> "heat"). Everything here stays clear of the
glass blocks: under 2.7 m, over 4.5 m, or on the brick between two windows.
"""
import numpy as np
import depot_heat_paint as paint
from depot_heat_shapes import A, CABLE_X, CABLE_Z, bent, bracket, cold, lagged_bit, ring_at, sleeve, valve, wrapped
from cellar_props_shapes import gauge

CREAM = ["SILICATE_DARK", "WHITEWASH_DARK", "PLASTER", "WALLPAPER_DARK"]
FLOOR = -0.08                                                      # pipes that go down end inside the slab


def clip(S, x, y, z, r, tones=None):
    """A pipe held to the wall: a short arm and a strap."""
    S.box((x, y, z / 2), (0.028, 0.028, z), "heat_steel", skip="-z+z", solid=False, dens=1.4)
    ring_at(S, (x, y, z), (0, 1, 0), r, 0.030, n=6, dens=1.4)


def heating(S, k, h, X):
    e, q, f = k["header"], k["risers"], k["floor"]
    y, z, r = {n: v - f for n, v in e["y"].items()}, {n: k["wallZ"] - v for n, v in e["z"].items()}, e["r"]
    span = {n: (X(b), X(a)) for n, (a, b) in e["x"].items()}
    # --- the header under the windows, a blind flange on both ends of each pipe
    for n, arrow in (("supply", "OXIDE_RED"), ("return", "GUARD_OLD_COAT")):
        a, b = span[n]
        wrapped(S, a - 0.03, b + 0.03, y[n], z[n], r[n], arrow, (0.30, 0.71) if n == "supply" else (0.52,))
        for x in (a - 0.045, b + 0.045):
            ring_at(S, (x, y[n], z[n]), (1, 0, 0), r[n] + 0.004, 0.030, lost=0.2, dens=1.6)
    a, b = span["water"]
    cold(S, a - 0.02, b + 0.02, y["water"], z["water"], r["water"], [X(x) for x in e["brackets"]], [a + 0.9, b - 1.3])
    for x in (a - 0.02, b + 0.02):
        ring_at(S, (x, y["water"], z["water"]), (1, 0, 0), r["water"] + 0.008, 0.035, n=6, tones=paint.BLUE, lost=0.2, dens=1.6)
    for x in e["brackets"]:
        on = [(y[n], z[n], r[n]) for n in y if span[n][0] < X(x) < span[n][1]]
        bracket(S, X(x), on, 2.24, 2.565)
    # --- three risers on the pier between two windows; they pass in front of the lower mains
    zp, zr = k["wallZ"] - k["pipeZ"], k["wallZ"] - q["z"]
    for n, bare, wrap in (("supply", 0.045, 0.070), ("return", 0.045, 0.070), ("water", 0.026, 0)):
        x = X(q[n])
        S.tube(bent([(x, h[n], zp), (x, h[n], zr), (x, y[n], zr), (x, y[n], z[n])], 0.09), bare, 6, "heat_steel", caps=False, tones=None if wrap else paint.BLUE, lost=0.05,
               joints=[(x, 3.12, zr)])
        if wrap:
            gap = 3.05 if n == "supply" else 3.62                  # one bare joint each, not at the same height
            lagged_bit(S, (x, h[n] - 0.11, zr), (x, gap + 0.22, zr), wrap, torn=0.4)
            lagged_bit(S, (x, gap, zr), (x, y[n] + 0.12, zr), wrap, torn=0.3, arrow="OXIDE_RED" if n == "supply" else "GUARD_OLD_COAT")
            ring_at(S, (x, gap + 0.11, zr), (0, 1, 0), 0.066, 0.055, n=7, lost=0.2, dens=1.5)
        else:
            ring_at(S, (x, 3.12, zr), (0, 1, 0), 0.040, 0.09, n=6, tones=paint.BLUE, lost=0.2, dens=1.5)
    lo, hi = X(q["water"]) - 0.09, X(q["return"]) + 0.11            # one bar on two arms holds all three
    for yy in (3.42, 4.50):
        S.box(((lo + hi) / 2, yy, zr - 0.085), (hi - lo, 0.045, 0.012), "heat_steel", rot=(0, 0, 0.7 if yy < 4 else -0.4), dens=1.2, solid=False)
        for x in (lo + 0.02, hi - 0.02):
            S.box((x, yy, (zr - 0.09) / 2), (0.040, 0.040, zr - 0.09), "heat_steel", skip="-z", solid=False, dens=1.2)
        for n, rr in (("supply", 0.077), ("return", 0.077), ("water", 0.033)):
            ring_at(S, (X(q[n]), yy, zr), (0, 1, 0), rr, 0.030, n=7, dens=1.4)
    # --- every boiler's conduit runs behind the domes to the pier and up into the ceiling
    top = k["ceiling"] - f + 0.06
    for b, yy, xx in zip(k["boilers"], e["cableY"], q["cables"]):
        yy, a, x = yy - f, X(b["x"]) + CABLE_X - 0.08, X(xx)
        S.tube(bent([(a, yy, CABLE_Z), (x, yy, CABLE_Z), (x, top, CABLE_Z)], 0.05), 0.015, 5, "heat_steel", caps=False, solid=False, dens=1.3, tones=paint.GREY, lost=0.14)
    m, w = X(q["cables"][1]), abs(q["cables"][2] - q["cables"][0]) + 0.09
    for yy in (2.95, 4.05, 4.85, 5.72):
        S.box((m, yy, 0.026), (w, 0.028, 0.050), "heat_steel", skip="-z", rot=(0, 0, S.rng.normal(0, 1.5)), solid=False, dens=1.4)
    for x in (-70.45, -68.35):                                     # two clips along the wall
        S.box((X(x), 2.16, 0.026), (0.030, 0.13, 0.050), "heat_steel", skip="-z", solid=False, dens=1.4)


def den(S, k, h, X):
    f, zp = k["floor"], k["wallZ"] - k["pipeZ"]
    # --- the radiator: cast-iron sections on two hooks, fed from its east end
    q = k["radiator"]
    x0, x1, y0, y1, z = X(q["x"][1]), X(q["x"][0]), q["y"][0] - f, q["y"][1] - f, k["wallZ"] - q["z"]
    n = 10
    p = (x1 - x0) / n
    for i in range(n):
        x, lean = x0 + p * (i + 0.5), S.rng.normal(0, 0.002)
        S.tube([(x, y0, z), (x, y0 + 0.055, z), (x + lean, (y0 + y1) / 2, z), (x + lean, y1 - 0.055, z), (x + lean, y1, z)], [0.040, 0.074, 0.066, 0.074, 0.040], 8, "heat_steel", squash=A(0.62, 1, 1),
               solid=False, tones=CREAM, lost=0.15, dens=1.25, damp=1.2)
    S.solids.append((A((x0 + x1) / 2, (y0 + y1) / 2, z), np.eye(3), A((x1 - x0) / 2, (y1 - y0) / 2 - 0.05, 0.03), S.name))
    hot, back = y1 - 0.075, y0 + 0.075
    for y in (hot, back):
        S.tube([(x0 - 0.01, y, z), (x1 + 0.012, y, z)], 0.030, 6, "heat_steel", solid=False, tones=CREAM, lost=0.2, dens=1.2)
    for x in (x0 + p * 2, x1 - p * 2):
        S.box((x, back - 0.045, z / 2 + 0.02), (0.022, 0.022, z + 0.04), "heat_steel", skip="-z", solid=False)
    for m, y, tilt in (("supply", hot, 8), ("return", back, -4)):
        x = X(q[m])
        S.tube(bent([(x, h[m], zp), (x, h[m], 0.40), (x, 4.62, 0.40), (x, 4.47, z), (x, y, z), (x0 - 0.02, y, z)], 0.08), 0.034, 6, "heat_steel", caps=False, tones=CREAM, lost=0.10, damp=0.8)
        lagged_bit(S, (x, h[m] - 0.10, 0.40), (x, 4.70, 0.40), 0.060)
        for yy in (4.25, 2.55, 1.45) if m == "supply" else (4.10, 2.40, 0.95):
            clip(S, x, yy, z, 0.042)
        ring_at(S, (x0 - 0.06, y, z), (1, 0, 0), 0.046, 0.045, n=6, tones=CREAM, lost=0.25, dens=1.6)
    valve(S, X(q["supply"]), 1.12, z, 0.036, 0.060, (4, -6, 20), paint.OXIDE)
    # --- the sink
    q = k["sink"]
    a, b = X(q["x"][1]), X(q["x"][0])
    x, rim, zb, zf = X(q["drop"]), q["rim"] - f, k["wallZ"] - q["z"][1], k["wallZ"] - q["z"][0]
    tap, drain = (x, rim, 0.16), (x, rim - 0.17, 0.20)
    R = lambda y, i, j: [A(a + i, y, zb + j), A(b - i, y, zb + j), A(b - i, y, zf - j), A(a + i, y, zf - j)]
    outer, edge, inner, low, under = R(rim - 0.035, 0, 0), R(rim, 0.004, 0.004), R(rim - 0.006, 0.040, 0.040), R(rim - 0.17, 0.085, 0.075), R(rim - 0.20, 0.070, 0.055)
    part = None
    for up, dn, o in ((edge, outer, {}), (outer, under, {}), (inner, edge, dict(tap=tap, drain=drain)), (low, inner, dict(tap=tap, drain=drain))):
        for i in range(4):
            j = (i + 1) % 4
            S.quad(up[j], up[i], dn[i], dn[j], "enamel", hard="tb", dens=1.7, dust=0.4, **o)
    S.quad(low[0], low[1], low[2], low[3], "enamel", hard="", dens=1.7, tap=tap, drain=drain, dust=0.4)
    S.quad(under[3], under[2], under[1], under[0], "enamel", hard="", dens=1.0)
    S.box((x, rim + 0.10, 0.010), (b - a - 0.02, 0.20, 0.016), "enamel", skip="-z", dens=1.6, rot=(0, 0, 0.8))   # the splash plate
    S.solids.append((A(x, rim - 0.10, 0.20), np.eye(3), A(0.24, 0.07, 0.13), S.name))
    for xx in (a + 0.09, b - 0.09):
        S.box((xx, rim - 0.225, 0.13), (0.026, 0.026, 0.26), "heat_steel", skip="-z", rot=(-4, 0, 0), solid=False, dens=1.4)
    # water: from the main straight to the wall (the west window begins 0.3 m off it), a tap over the basin
    ty = rim + 0.24
    S.tube(bent([(x, h["water"], zp), (x, h["water"] - 0.13, zp), (x, h["water"] - 0.30, 0.050), (x, ty, 0.050), (x, ty, 0.105)], 0.05), 0.019, 6, "heat_steel", caps=False, tones=paint.BLUE, lost=0.08)
    for yy in (4.60, 2.62, 1.55):
        clip(S, x, yy, 0.050, 0.026)
    S.tube(bent([(x, ty, 0.09), (x, ty, 0.215), (x, ty - 0.075, 0.225)], 0.03), [0.021, 0.019, 0.013, 0.013, 0.014][:4], 6, "heat_steel", lost=0.2, tones=["BRICK_SOOT", "GUARD_BRASS", "GUARD_BRASS", "WOOL_DARK"], dens=2.4)
    S.tube([(x, ty, 0.135), (x, ty + 0.055, 0.135)], 0.011, 5, "heat_steel", tones=["BRICK_SOOT", "GUARD_BRASS"], dens=2.2)
    S.box((x, ty + 0.060, 0.135), (0.085, 0.015, 0.018), "heat_steel", rot=(0, 25, 3), tones=paint.OXIDE, lost=0.1, dens=2.4)
    # waste: a bent trap, then into the floor
    S.tube(bent([(x, rim - 0.19, 0.20), (x, 0.36, 0.20), (x - 0.12, 0.36, 0.20), (x - 0.12, 0.47, 0.20), (x - 0.21, 0.47, 0.20), (x - 0.21, FLOOR, 0.20)], 0.045), 0.026, 6, "heat_steel", caps=False, tones=paint.GREY, lost=0.18, damp=1.3)
    ring_at(S, (x, rim - 0.215, 0.20), (0, 1, 0), 0.040, 0.030, n=7, tones=paint.GREY, lost=0.2)
    sleeve(S, (x - 0.21, 0, 0.20), (0, 1, 0), 0.026, 0.2)


def water(S, k, h, X):
    q, f, z = k["water"], k["floor"], k["wallZ"] - k["pipeZ"]
    y, top, r = q["y"] - f, h["water"], k["pipeR"]["water"]
    d, u, m, (px0, px1) = X(q["down"]), X(q["up"]), X(q["meter"]), (X(q["pump"][1]), X(q["pump"][0]))
    axis, v = 0.45, px1 - 0.24                                     # the pump's shaft, and the middle of its casing
    pipe = dict(caps=False, tones=paint.BLUE, lost=0.06)
    # --- down the brick, through the meter, under the window, down into the pump's mouth
    S.tube(bent([(d + 0.12, top, z), (d, top, z), (d, y, z), (px1 + 0.13, y, z), (px1 + 0.13, axis, z), (v, axis, z)], 0.075), r, 7, "heat_steel", joints=[(d, 2.2, z), (m + 0.13, y, z), (m - 0.13, y, z)], **pipe)
    # --- up out of the casing, on to the next brick and back to the main
    S.tube(bent([(v, axis, z), (v, y, z), (u, y, z), (u, top, z), (u - 0.12, top, z)], 0.075), r, 7, "heat_steel", joints=[(v, 0.80, z), (u, 2.4, z)], **pipe)
    for x, yy in ((d, 2.2), (u, 2.4), (d, 3.7), (u, 3.9)):
        ring_at(S, (x, yy, z), (0, 1, 0), r + 0.014, 0.09, n=6, tones=paint.BLUE, lost=0.2, dens=1.5)
    for x, yy in ((d, 4.45), (d, 2.75), (d, 1.95), (u, 4.45), (u, 2.95), (u, 1.45)):
        clip(S, x, yy, z, r + 0.007)
    valve(S, d, 1.50, z, 0.042, 0.080, (3, 5, 25), paint.OXIDE)
    for x in (m + 0.62 - 1.05, u + 0.35):                          # arms under the level pipe
        S.box((x, y - 0.20, 0.012), (0.050, 0.34, 0.022), "heat_steel", skip="-z", dens=1.2, rot=(0, 0, S.rng.normal(0, 1)))
        S.box((x, y - r - 0.010, 0.14), (0.040, 0.020, 0.28), "heat_steel", skip="-z", dens=1.2, solid=False)
    # --- the meter: a cast body between two unions, its dial tipped towards who reads it
    brass = ["SOOT", "BRICK_SOOT", "WOOL_DARK", "GUARD_LENS_OFF", "WOOL_DARK"]
    for s in (-1, 1):
        ring_at(S, (m + s * 0.125, y, z), (1, 0, 0), r + 0.020, 0.050, n=6, tones=brass, lost=0.10, dens=2.0)
    S.tube([(m - 0.105, y, z), (m - 0.055, y, z), (m + 0.055, y, z), (m + 0.105, y, z)], [0.045, 0.074, 0.074, 0.045], 8, "heat_steel", caps=False, tones=brass, lost=0.10, dens=2.0)
    gauge(S, (m, y + 0.075, z + 0.055), 65, 0.068, tilt=(-38, 0, 4))
    S.box((m, y + 0.170, z - 0.022), (0.125, 0.010, 0.125), "heat_steel", rot=(-112, 6, 0), tones=brass, lost=0.12, dens=2.0, solid=False)    # its lid, left open
    # --- the pump on its concrete foot
    S.box(((px0 + px1) / 2, 0.10, z + 0.02), (px1 - px0, 0.20, 0.36), "boiler_plinth", j=0.012, skip="-y", wet=[((v, z + 0.05), 0.16), ((px0 + 0.3, z + 0.1), 0.09)], dens=1.2, damp=0.6)
    S.tube([(v + 0.075, axis, z), (v + 0.055, axis, z), (v - 0.050, axis, z), (v - 0.070, axis, z)], [0.115, 0.158, 0.158, 0.110], 10, "heat_steel", tones=paint.GREEN, lost=0.14, dens=1.6, joints=[(v, axis - 0.15, z + 0.05)])
    for c, ax in (((v + 0.105, axis, z), (1, 0, 0)), ((v, axis + 0.175, z), (0, 1, 0))):
        ring_at(S, c, ax, r + 0.030, 0.035, n=8, tones=paint.GREEN, lost=0.22, dens=1.8)
    S.tube([(v - 0.06, axis, z), (v - 0.17, axis, z)], 0.055, 7, "heat_steel", caps=False, tones=paint.GREY, lost=0.3, dens=1.6)
    me = px0 + 0.09
    S.tube([(v - 0.15, axis, z), (v - 0.165, axis, z), (me + 0.03, axis, z), (me, axis, z)], [0.105, 0.128, 0.128, 0.100], 10, "motor", dens=1.7, axis_at=(axis, z))
    for x in (v, v - 0.24, me + 0.10):                             # feet
        S.box((x, 0.255, z), (0.060, 0.13, 0.20), "heat_steel", skip="-y+y", taper=A(1, 0.7), tones=paint.GREEN, lost=0.24, dens=1.5)
    # its cable: a box on the motor, a conduit to the wall, up beside the pipe into the ceiling
    bx = me + 0.17
    S.box((bx, axis + 0.150, z), (0.120, 0.075, 0.110), "boiler_box", skip="-y", dens=2.0, rot=(0, 3, 0))
    S.tube(bent([(bx, axis + 0.15, z - 0.04), (bx, axis + 0.15, CABLE_Z), (u + 0.24, axis + 0.15, CABLE_Z), (u + 0.24, k["ceiling"] - f + 0.06, CABLE_Z)], 0.05), 0.014, 5, "heat_steel", caps=False, solid=False, dens=1.3, tones=paint.GREY, lost=0.14)
    for yy in (1.7, 3.1, 4.5):
        S.box((u + 0.24, yy, 0.024), (0.070, 0.024, 0.046), "heat_steel", skip="-z", solid=False, dens=1.4)


def store(S, k, h, X):
    """All three turn to the outer wall and go down into the cellar. Close to the wall: the east window begins 0.2 m off it."""
    zp, zw = k["wallZ"] - k["pipeZ"], 0.052
    for n, r, tones in (("supply", 0.045, None), ("return", 0.045, None), ("water", 0.030, paint.BLUE)):
        x = X(k["cellarDrop"][n])
        gap = {"supply": 1.62, "return": 2.05, "water": 1.25}[n]
        S.tube(bent([(x + 0.30, h[n], zp), (x, h[n], zp), (x, h[n], zw), (x, FLOOR, zw)], 0.065), r, 7, "heat_steel", caps=False, tones=tones, lost=0.05, joints=[(x, gap, zw), (x, 0.06, zw)])
        ring_at(S, (x, gap, zw), (0, 1, 0), r + 0.004, 0.085, n=7, tones=tones, lost=0.25, dens=1.6)
        sleeve(S, (x, 0, zw), (0, 1, 0), r, zw)
    a, b = X(k["cellarDrop"]["supply"]) - 0.06, X(k["cellarDrop"]["water"]) + 0.09
    for yy in (0.62, 2.42, 4.62):                                  # one flat strap over all three
        S.box(((a + b) / 2, yy, zw + 0.0475), (b - a, 0.040, 0.004), "heat_steel", skip="-z", solid=False, dens=1.4, rot=(0, 0, S.rng.normal(0, 0.5)))


ROOMS = {"ogrzewanie": heating, "kanciapa": den, "woda": water, "skladzik": store}
