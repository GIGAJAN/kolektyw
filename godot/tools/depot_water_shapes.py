"""The old water works outside the fence (#1125), set "water" of bake_depot_props.py: what stands in the hall and the laboratory.
Outside: depot_water_outside.py. Placed by scripts/depot6/depot6_water_station.gd from data/depot6/water_station.json, which also
keeps the colliders: every piece here stays inside them, or within 0.35 m of one, or over 2.1 m, so nobody walks through a pipe.

Every piece has the map's own axes (x east, y up, z north) round the point given there, y 0 = its floor; the cabinet looks along +z
and is turned by the data. The filters' front is -z: the way along the pumps, under the gantry.
"""
import numpy as np
import depot_heat_paint as heat
import depot_water_paint as paint
from cellar_props_kit import MATS, PAL, mix, ramp, ss, turn, unit
from cellar_props_shapes import gauge
from depot_annex_paint import dial
from depot_heat_shapes import A, bent, ring_at

MATS.update({n: heat.salted(f) for n, f in dict(water_shell=paint.shell, water_flange=paint.flange, water_cover=paint.cover, water_hole=paint.hole, water_main=paint.main_pipe, water_poured=paint.poured,
            water_tank=paint.tank, water_tiles=paint.tiles, water_glass=paint.glassware).items()})
heat.SALT.update(filter_2=3, filter_3=4, filter_4=5, pump_open=6, main_west=7)      # no two of a kind wear the same stains
BLUE, GREY, OXIDE = paint.BLUE, heat.GREY, heat.OXIDE
MAIN_Y, PIPE_Z = 2.25, -1.37                                       # the collecting main: height over the floor, distance in front of a filter's middle


def pipe(S, pts, r, n=7, tones=BLUE, lost=0.10, **k):
    return S.tube(pts, r, n, "heat_steel", **{"tones": tones, "lost": lost, "caps": False, "solid": False, "dens": 1.2, **k})


def joint(S, c, axis, r, R, t=0.045, bolts=8, n=10, size=0.012, **k):
    """A pair of flanges square to `axis` (0 x, 1 y, 2 z) of a pipe r thick."""
    d = np.eye(3)[axis] * t / 2
    c = A(*c)
    S.tube([c - d, c - d, c + d, c + d], [r, R, R, r], n, "water_flange", caps=False, solid=False, at=tuple(c), axis=axis, bolts=bolts, rr=(r + R) / 2, size=size, **{"dens": 1.5, **k})


def handwheel(S, c, r, tilt, tones=OXIDE, spokes=4, thick=0.013, n=10):
    """A wheel in the plane across its own z; tilt turns that z."""
    S.frame(c, tilt)
    S.tube([(r * np.cos(a), r * np.sin(a), 0) for a in np.arange(n) * 2 * np.pi / n], thick, 4, "heat_steel", closed=True, tones=tones, lost=0.12, grip=0.35, dens=2.0)
    for i in range(spokes // 2):
        S.box((0, 0, 0), (2 * r, thick * 1.5, thick), "heat_steel", rot=(0, 0, 25 + 180.0 * i / (spokes // 2)), skip="-x+x", solid=False, tones=tones, lost=0.1, dens=2.0)
    S.tube([(0, 0, -thick * 2), (0, 0, thick * 2)], thick * 2.2, 6, "heat_steel", solid=False, tones=tones, lost=0.3, dens=2.0)
    S.frame()


def gate(S, x, y, z, r, wheel=0.12, tilt=(0, 0, 0), tones=OXIDE, crust=0.0):
    """A flanged gate valve in an upright pipe, its wheel towards -z. wheel=0: somebody took it, the bare spindle is left."""
    S.lathe((x, y - 0.10, z), [(r + 0.004, 0), (r + 0.022, 0.05), (r + 0.026, 0.10), (r + 0.022, 0.15), (r + 0.004, 0.20)], 7, "heat_steel", tones=GREY, lost=0.10, dens=1.5, caps=False, solid=False, joints=[(x, y - 0.12, z)])
    for s in (-1, 1):
        joint(S, (x, y + s * 0.115, z), 1, r, r + 0.045, 0.035, 6, 8, 0.010, crust=crust * (s < 0))
    pipe(S, [(x, y, z - r + 0.01), (x, y, z - r - 0.05)], [0.045, 0.034], 6, GREY)
    pipe(S, [(x, y, z - r - 0.04), (x, y, z - r - (0.075 if wheel else 0.10))], 0.012, 5, None, caps=True, dens=2)
    if wheel:
        handwheel(S, (x, y, z - r - 0.07), wheel, tilt, tones)


FILTERS = {                                                        # weeps: (angle from the front, height, length)
    "filter_1": dict(seed=1, number="1", weeps=((0.42, 1.30, 1.1), (-0.10, 1.12, 0.6)), wheels=(0.12, 0.10, 0.12), needle=-120),
    "filter_2": dict(seed=2, number="2", lost=0.07, primer=(-0.62, 2.55, 0.62, 0.75), weeps=((-0.45, 2.9, 0.9),), wheels=(0.12, 0.0, 0.12), needle=-60),
    "filter_3": dict(seed=3, number="3", lost=0.02, sand=True, weeps=((0.95, 1.1, 0.8),), wheels=(0.12, 0.10, 0.0), needle=None),
    "filter_4": dict(seed=4, number="4", lost=-0.05, primer=(0.9, 1.5, 0.3, 0.35), weeps=((0.05, 3.05, 1.9), (0.5, 1.2, 0.9)), wheels=(0.0, 0.10, 0.12), needle=20)}


def filter_(S, name, seed, number, weeps, wheels, needle, primer=None, lost=0.0, sand=False):
    S.piece(name)
    R, r = 1.25, S.rng
    prof = [(0.15, 4.02), (0.55, 3.94), (0.93, 3.74), (1.16, 3.48), (R, 3.22), (R, 0.86), (1.16, 0.64), (0.90, 0.47), (0.50, 0.36), (0.12, 0.33)]
    S.tube([(0, y, 0) for _, y in prof], [q for q, _ in prof], 16, "water_shell", caps=False, solid=False, dens=0.88, damp=0.6, dust=0.5,
           seed=seed, number=number, weeps=weeps, primer=primer, lost=lost, sand=sand, rubbed=((0.45, 1.45), (-0.45, 1.75), (0.0, 1.0)))
    for a in (0, 30, 60):
        S.solids.append((A(0, 2.1, 0), turn(0, a, 0), A(R * 0.68, 1.45, R * 0.68), name))
    S.tube([(0, 3.135, 0), (0, 3.135, 0), (0, 3.065, 0), (0, 3.065, 0)], [R - 0.01, R + 0.05, R + 0.05, R - 0.01], 16, "water_flange", caps=False, solid=False, dens=1.0,
           at=(0, 3.1, 0), axis=1, bolts=30, rr=R + 0.024, size=0.017)
    for sx in (-1, 1):
        for sz in (-1, 1):
            x, z = sx * 0.80, sz * 0.80
            S.box((x, 0.50, z), (0.15, 1.0, 0.13), "heat_steel", rot=(0, 45 * sx * sz, 0), skip="-y", tones=BLUE, lost=0.26, damp=1.3)
            S.box((x * 1.03, 0.02, z * 1.03), (0.30, 0.04, 0.28), "heat_steel", rot=(0, 45 * sx * sz, 0), skip="-y", tones=None)
    # the manhole
    y, z0 = 1.42, -1.19
    S.tube([(0, y, z0), (0, y, z0 - 0.155)], 0.255, 12, "heat_steel", caps=False, solid=False, tones=BLUE, lost=0.22, dens=1.3)
    if sand:
        S.tube([(0, y, z0 - 0.155), (0, y, z0 - 0.155), (0, y, z0 - 0.115), (0, y, z0 - 0.115)], [0.24, 0.325, 0.325, 0.255], 12, "water_flange", caps=False, solid=False, dens=1.7,
               at=(0, y, z0 - 0.135), axis=2, bolts=12, rr=0.287, size=0.016)
        S.tube([(0, y, z0 - 0.05), (0, y, z0 - 0.105)], 0.245, 12, "water_hole", solid=False, at=(0, y), dens=1.3, damp=0)
        S.frame((0.05, 0.80, z0 - 0.125), (-3, 0, 17))              # the lid, down on its last bolt
        S.tube([(0, 0, 0.022), (0, 0, -0.022)], 0.325, 12, "water_flange", solid=False, dens=1.6, at=(0.05, 0.80, 0), axis=2, bolts=12, rr=0.285, size=0.012, lost=0.24)
        pipe(S, [(-0.09, 0, -0.02), (-0.08, 0, -0.07), (0.08, 0, -0.07), (0.09, 0, -0.02)], 0.011, 4, dens=2)
        S.frame()
        sand_heap(S)
    else:
        S.tube([(0, y, z0 - 0.145), (0, y, z0 - 0.195)], 0.325, 12, "water_cover", solid=False, dens=1.6, at=(0, y, z0 - 0.17))
        pipe(S, [(-0.09, y, z0 - 0.19), (-0.08, y, z0 - 0.24), (0.08, y, z0 - 0.24), (0.09, y, z0 - 0.19)], 0.011, 4, dens=2)
    # raw water goes up in front to the crown, clean water comes out of the foot, both hang on the main behind the gantry
    pz, rr = PIPE_Z, 0.068
    up = bent([(-0.55, MAIN_Y, pz), (-0.55, 4.13, pz), (-0.10, 4.13, -0.10), (0, 4.13, 0)], 0.16)
    pipe(S, up[:-1] + [(-0.04, 4.12, -0.04), (0, 4.0, 0)], rr, joints=[(-0.55, 3.35, pz)])
    joint(S, (0, 4.03, 0), 1, rr, 0.17, 0.05, 8, 10, 0.013)
    gate(S, -0.55, 3.52, pz, rr, wheels[0], (0, 0, 10))
    pipe(S, bent([(0.55, MAIN_Y, pz), (0.55, 0.50, pz), (0.38, 0.50, -0.72)], 0.13), rr, joints=[(0.55, 1.05, pz)])
    joint(S, (0.55, 0.88, pz), 1, rr, 0.115, 0.045, 6, 9, 0.011, crust=0.7)
    gate(S, 0.55, 1.62, pz, rr, wheels[1], (0, 0, 31), crust=0.6)
    pipe(S, bent([(-0.55, 1.05, -1.05), (-0.55, 1.05, pz), (-0.55, 0.0, pz)], 0.09), 0.042, 6, lost=0.2)           # the wash water, into the floor
    gate(S, -0.55, 0.62, pz, 0.042, wheels[2] * 0.85, (0, 0, 52), heat.BLUE, 0.8)
    # the gauges: a dial, a glass on two cocks
    if needle is not None:
        pipe(S, [(0.19, 1.80, -1.20), (0.19, 1.80, -1.30), (0.19, 1.86, -1.31)], 0.011, 4, dens=2)
        gauge(S, (0.19, 1.98, -1.31), needle, 0.085, tilt=(2, 180, -5), cracked=seed % 2 == 0)
    gx, gz = 1.02, -0.80
    pipe(S, [(gx, 1.18, gz), (gx, 2.02, gz)], 0.017, 5, ["GLASS_DIRTY", "GLASS_DIRTY", "TILE_GREEN_GREY"], 0.0, dens=1.6)
    for yy in (1.20, 2.00):
        S.box((gx - 0.03, yy, gz + 0.025), (0.05, 0.07, 0.13), "heat_steel", rot=(0, -52, 0), tones=GREY, solid=False, dens=2)


def sand_heap(S):
    pts = []
    for i in range(6):                                             # from the filter's foot out to the floor, along +x -> -x
        row = []
        for k in range(8):
            x, t = 0.62 - 1.24 * k / 7, i / 5
            h = 0.20 * np.sin(np.pi * k / 7) ** 0.8 * (1 - t) ** 1.3 * (1 + 0.3 * np.sin(3 * k + i))
            row.append((x * (1.0 - 0.35 * t) + 0.05, 0.004 + h, -0.92 - 0.62 * t - 0.06 * np.sin(np.pi * k / 7)))
        pts.append(row)

    def grains(c, rgb):
        rgb = ramp(0.5 + 0.6 * (c.fine - 0.5) + 0.8 * (c.n(0.09, 225, 3) - 0.5), ["MUD", "DIRT", "WALLPAPER_DARK", "WALLPAPER"])
        return rgb, (np.minimum(np.minimum(c.u, c.w - c.u), c.h - c.v) + 0.12 * (c.n(0.05, 226) - 0.5) > 0.035).astype(float)
    S.grid(pts, "stuff", names="DIRT", decal=grains, layer="cut", damp=0, dirt=0.4)


def pipes(S):
    """The collecting main in front of the four filters, from the thick main's blank end by the west wall. x 0 = 75, z 0 = its axis."""
    S.piece("pipes")
    S.solids.append((A(0, MAIN_Y, 0), np.eye(3), A(7.3, 0.08, 0.08), "pipes"))
    y, x0, x1, back = MAIN_Y, -7.6, 7.3, 2.67                      # west wall's inner face; the end; the thick main's z
    xs = (-6.35, -2.85, 0.65, 4.15)                                # between the filters' own pipes
    r, wx = 0.105, x0 + 0.20
    pipe(S, bent([(wx, 0.55, back), (wx, y, back), (wx, y, 0), (xs[0], y, 0)], 0.22), r, 8, joints=[(wx, 1.4, back), (wx, y, 1.2)], dens=1.0)
    for a, b in zip(xs, xs[1:] + (x1,)):
        pipe(S, [(a, y, 0), ((a + b) / 2, y - 0.012, 0), (b, y, 0)], r, 8, joints=[(a, y, 0), ((a + b) / 2, y, 0)], dens=1.0, lost=0.14)
    for x in xs:
        joint(S, (x, y, 0), 0, r, 0.155, 0.06, 8, 10, 0.013, crust=0.6)
    joint(S, (x1, y, 0), 0, 0.01, 0.155, 0.05, 8, 10, 0.013)
    joint(S, (wx, 1.25, back), 1, r, 0.165, 0.06, 8, 10, 0.013, crust=0.5)
    # the thick main ends in the wall behind a blank flange as wide as itself
    S.tube([(x0, 0.15, back), (x0 + 0.06, 0.15, back), (x0 + 0.06, 0.15, back), (x0 + 0.13, 0.15, back), (x0 + 0.13, 0.15, back)], [0.78, 0.78, 0.86, 0.86, 0.02], 18, "water_flange",
           caps=False, solid=False, at=(x0 + 0.1, 0.15, back), axis=0, bolts=20, rr=0.79, size=0.024, dens=1.0, crust=0.7)
    S.tube([(wx - 0.12, 0.42, back), (wx, 0.46, back), (wx, 0.58, back)], [0.16, 0.15, 0.13], 8, "heat_steel", caps=False, solid=False, tones=BLUE, lost=0.2)
    for x in (-5.2, -1.4, 2.3):                                    # hung from the gantry's edge
        S.box((x, y + 0.27, -0.13), (0.045, 0.42, 0.012), "heat_steel", rot=(14, 0, 0), tones=None, solid=False)
        ring_at(S, (x, y, 0), (1, 0, 0), r + 0.012, 0.045, n=8, tones=None)


def pump(S, name, open_box=False, seed=0):
    """An electric motor and a centrifugal pump on one base. Its pipe goes up and back into the wall (z -0.95), the other down."""
    S.piece(name)
    y, yb = 0.52, 0.17
    S.box((0, yb / 2, 0), (1.94, yb, 0.80), "water_poured", skip="-y", j=0.012, high=0.2, dens=0.9)
    for z in (-0.17, 0.17):
        S.box((-0.05, yb + 0.04, z), (1.62, 0.08, 0.07), "heat_steel", tones=GREY, lost=0.22, skip="-y")
    # motor
    S.tube([(-0.86, y, 0), (-0.80, y, 0), (-0.80, y, 0), (-0.13, y, 0), (-0.10, y, 0)], [0.19, 0.205, 0.225, 0.225, 0.13], 12, "motor", axis_at=(y, 0.0), dens=1.6)
    for x in (-0.68, -0.26):
        S.box((x, yb + 0.12, 0), (0.09, 0.14, 0.40), "heat_steel", tones=heat.GREEN, lost=0.15, skip="-y")
    S.box((-0.46, y + 0.25, 0.06), (0.20, 0.12, 0.17), "boiler_box", rot=(8, 0, 0), dens=2, skip="-y")
    if open_box:                                                   # the lid hangs by one screw; the cable was worth taking
        S.box((-0.40, y + 0.18, 0.205), (0.20, 0.17, 0.010), "boiler_box", rot=(14, 0, 38), lid=True, dens=2, solid=False)
        for i in range(3):
            pipe(S, [(-0.50 + 0.04 * i, y + 0.29, 0.14), (-0.51 + 0.04 * i, y + 0.31, 0.19), (-0.53 + 0.06 * i, y + 0.27, 0.23)], 0.006, 3, ["COAL", "TAR", ("OXIDE_RED", "WALLPAPER_DARK", "TAR")[i]], 0, dens=2.4)
    else:
        S.box((-0.46, y + 0.317, 0.052), (0.215, 0.012, 0.185), "boiler_box", rot=(8, 0, 0), dens=2, solid=False)
        pipe(S, [(-0.56, y + 0.26, 0.06), (-0.66, y + 0.27, 0.10), (-0.72, y + 0.05, 0.26), (-0.73, yb, 0.30), (-0.80, 0.02, 0.41)], 0.014, 5, ["COAL", "TAR", "CINDER"], 0)
    # coupling: under a bent guard, or bare
    pipe(S, [(-0.12, y, 0), (0.26, y, 0)], 0.032, 6, None)
    if open_box:
        S.tube([(0.0, y, 0), (0.0, y, 0), (0.12, y, 0), (0.12, y, 0)], [0.03, 0.10, 0.10, 0.03], 10, "water_flange", caps=False, at=(0.06, y, 0), axis=0, bolts=6, rr=0.075, size=0.013, dens=2, solid=False)
    else:
        S.grid([[(x, y + 0.02 + 0.17 * np.cos(a), 0.17 * np.sin(a)) for x in (-0.09, 0.05, 0.20)] for a in np.radians([-100, -60, -20, 20, 60, 100])], "metal", paint=("SAFETY_YELLOW_FADED", "WOOL_DARK"), amount=0.55, dens=1.5)
    # pump
    S.tube([(0.24, y, 0), (0.30, y, 0), (0.36, y, 0), (0.52, y, 0), (0.58, y, 0), (0.62, y, 0)], [0.10, 0.20, 0.265, 0.265, 0.20, 0.10], 14, "heat_steel", tones=BLUE, lost=0.17, dens=1.4, caps=False, joints=[(0.44, y + 0.25, -0.1)])
    S.box((0.44, yb + 0.12, 0), (0.16, 0.16, 0.36), "heat_steel", tones=BLUE, lost=0.22, skip="-y")
    pipe(S, bent([(0.60, y, 0), (0.86, y, 0), (0.86, 0.0, 0)], 0.10), 0.085, 8, joints=[(0.70, y, 0)])
    joint(S, (0.70, y, 0), 0, 0.085, 0.135, 0.05, 8, 10, 0.012, crust=0.8)
    pipe(S, bent([(0.44, y + 0.16, -0.10), (0.44, 1.34, -0.10), (0.44, 1.34, -0.96)], 0.13), 0.068, 8, joints=[(0.44, 0.88, -0.10)])
    joint(S, (0.44, 0.80, -0.10), 1, 0.068, 0.115, 0.045, 6, 9, 0.011, crust=0.6)
    joint(S, (0.44, 1.34, -0.93), 2, 0.068, 0.125, 0.04, 6, 9, 0.012)
    gate_to_room(S, 0.44, 1.06, -0.10, 0.068, 0.0 if open_box else 0.11, seed)


def gate_to_room(S, x, y, z, r, wheel, turned):
    """gate(), but its wheel looks along +z."""
    S.lathe((x, y - 0.10, z), [(r + 0.004, 0), (r + 0.026, 0.10), (r + 0.004, 0.20)], 7, "heat_steel", tones=GREY, lost=0.10, dens=1.5, caps=False, solid=False)
    for s in (-1, 1):
        joint(S, (x, y + s * 0.115, z), 1, r, r + 0.045, 0.035, 6, 8, 0.010)
    pipe(S, [(x, y, z + r - 0.01), (x, y, z + r + 0.06), (x, y, z + r + 0.11)], [0.045, 0.030, 0.012], 6, GREY, caps=True)
    if wheel:
        handwheel(S, (x, y, z + r + 0.10), wheel, (3, 0, 17 + turned * 40), OXIDE)


# ================================================================ the laboratory

def flask(S, x, y, z, h, dreg, level, tilt=(0, 0, 0), kind="cone"):
    S.frame((x, y, z), tilt)
    w = h * (0.36 if kind == "cone" else 0.33)
    prof = [(w * 0.94, 0), (w, 0.02), (w * 0.34, h * 0.66), (w * 0.32, h * 0.95), (w * 0.42, h)] if kind == "cone" else \
           [(w * 0.4, 0.0), (w * 0.95, h * 0.16), (w, h * 0.32), (w * 0.6, h * 0.55), (w * 0.28, h * 0.64), (w * 0.26, h * 0.96), (w * 0.36, h)]
    S.lathe((0, 0, 0), prof, 9, "water_glass", dreg=dreg, level=level, dens=2.2, damp=0, dirt=0.3)
    S.frame()


def reagent(S, x, y, z, h=0.20, brown=True, label=True, tilt=(0, 0, 0), dens=2.2):
    """A chemist's bottle: brown glass, a ground stopper, a label nobody can read."""
    S.frame((x, y, z), tilt)
    w = h * 0.23

    def tag(c, rgb):
        if c.face != "skin":
            return rgb
        rgb = mix(rgb, "WHITEWASH_LIGHT", (np.abs(c.u / c.w - 0.52) < 0.025) * (c.v > 0.02) * 0.6)
        if not label:
            return rgb
        at = 0.25 * c.w                                            # towards +z
        for u0 in (at, at + c.w * 0.0):
            m = c.rect(c.w * 0.60, c.h * 0.20, c.w * 0.90, c.h * 0.48, 0.004)
            rgb = mix(rgb, ramp(c.fine, ["WALLPAPER", "PAPER"]), m * 0.95)
            rgb = mix(rgb, "TAR", c.strokes([[(c.w * 0.65, c.h * k), (c.w * 0.84, c.h * k)] for k in (0.27, 0.34, 0.41)], 0.005) * 0.7)
        return rgb
    names = "MUD FLOORBOARDS WOOD VARNISH" if brown else "GLASS_DIRTY ETERNIT_DARK TILE_GREEN_GREY"
    S.lathe((0, 0, 0), [(w * 0.95, 0), (w, 0.01), (w, h * 0.62), (w * 0.42, h * 0.76), (w * 0.42, h * 0.86), (w * 0.62, h * 0.87), (w * 0.55, h)], 8, "stuff", names=names, decal=tag, dens=dens, damp=0, dirt=0.4)
    S.frame()


def lab_table(S):
    """The bench under the south wall, 3.2 m: tiled top on tiled piers, one cupboard door open, a sink; what the last shift left on it."""
    S.piece("lab_table")
    top = 0.80
    S.box((0, top - 0.035, 0.325), (3.2, 0.07, 0.65), "water_tiles", skip="-z-y", dens=1.3, damp=0, dirt=0.6, dust=0.7)
    for x, w in ((-1.53, 0.14), (-0.46, 0.14), (0.60, 0.14), (1.53, 0.14)):
        S.box((x, (top - 0.07) / 2, 0.30), (w, top - 0.07, 0.60), "water_tiles", skip="-z-y+y", dens=1.0, seed=int(10 * x))
    S.box((0, 0.36, 0.05), (3.0, 0.72, 0.04), "stuff", names="SOOT TAR CINDER", skip="-z-y+y-x+x", dens=0.6)

    def door(c, rgb):
        rgb = mix(rgb, "TAR", (np.abs(c.edge - 0.05) < 0.005) * 0.6)
        return mix(rgb, "TAR", ss(0.12, 0.03, np.hypot(c.u - c.w * 0.86, c.v - 0.18) + 0.06 * (c.n(0.03, 266) - 0.5)) * 0.6)
    for x, w, a in ((-1.225, 0.46, 0), (-0.76, 0.45, 2.5), (-0.155, 0.45, 0), (0.30, 0.45, 0)):
        S.box((x, 0.40, 0.575 + 0.01 * a), (w, 0.62, 0.022), "metal", paint=("SILICATE_LIGHT", "WHITEWASH_DARK"), amount=0.33, rot=(0, -a, 0.5 * a), skip="-z", decal=door, dens=1.4)
        pipe(S, [(x + w * 0.36, 0.55, 0.585), (x + w * 0.36, 0.56, 0.615), (x + w * 0.36, 0.64, 0.615), (x + w * 0.36, 0.65, 0.585)], 0.006, 3, GREY, dens=2)
    # the open bay under the sink: its drain, a canister
    pipe(S, bent([(1.08, 0.72, 0.30), (1.08, 0.42, 0.30), (1.08, 0.42, 0.10), (1.08, 0.0, 0.10)], 0.05), 0.026, 6)
    S.box((0.86, 0.16, 0.33), (0.20, 0.32, 0.30), "metal", paint=("PAINT_GREEN_FADED", "OIL_GREEN_DARK"), amount=0.5, rot=(0, 12, 0), skip="-y")
    # sink: a white rim round the dark
    S.box((1.08, top + 0.008, 0.33), (0.58, 0.035, 0.46), "enamel", skip="-y", dens=1.6, damp=0, decal=lambda c, rgb: np.where(((c.edge > 0.045) & (c.face == "+y"))[..., None], mix(ramp(0.4 + 0.7 * (c.n(0.08, 267) - 0.5) + 0.4 * (c.fine - 0.5), ["NEAR_BLACK", "GUARD_BOOTS", "MUD", "WOOD_DARK"]), "WHITEWASH_DARK", (c.edge < 0.075) * (c.fine > 0.3) * 0.6), rgb))
    pipe(S, bent([(1.08, top, 0.06), (1.08, top + 0.30, 0.06), (1.08, top + 0.30, 0.26), (1.08, top + 0.22, 0.26)], 0.04), 0.013, 6, ["WHITEWASH_DARK", "FENCE_GREY", "LEAD_GREY"], 0.1, dens=2)
    handwheel(S, (1.08, top + 0.16, 0.10), 0.032, (0, 0, 20), OXIDE, 4, 0.007, 6)
    # what stands on it
    t = top + 0.001
    flask(S, -1.18, t, 0.24, 0.23, "WOOD", 0.30)
    flask(S, -0.98, t, 0.36, 0.17, "MOSS", 0.22)
    flask(S, -0.62, t + 0.056, 0.47, 0.19, "WOOL_DARK", 0.2, tilt=(0, 25, 88))
    for i, a in enumerate((90, 210, 330)):                         # a round flask in a ring on a tripod
        pipe(S, [(-0.30 + 0.09 * np.cos(np.radians(a)), t, 0.25 + 0.09 * np.sin(np.radians(a))), (-0.30 + 0.06 * np.cos(np.radians(a)), t + 0.17, 0.25 + 0.06 * np.sin(np.radians(a)))], 0.006, 3, None, dens=2)
    S.tube([(-0.30 + 0.065 * np.cos(a), t + 0.17, 0.25 + 0.065 * np.sin(a)) for a in np.arange(8) * np.pi / 4], 0.006, 3, "heat_steel", closed=True, tones=None, dens=2)
    flask(S, -0.30, t + 0.145, 0.25, 0.22, "RUST", 0.38, kind="round")
    for x, z, h, b in ((-1.42, 0.14, 0.25, True), (-1.32, 0.33, 0.19, True), (-1.44, 0.42, 0.17, False), (0.04, 0.13, 0.24, True), (0.17, 0.17, 0.20, True)):
        reagent(S, x, t, z, h, b)
    reagent(S, 0.52, t + 0.046, 0.14, 0.2, True, tilt=(90, 0, 70))
    rack(S, 0.42, t, 0.38)
    S.frame((-0.02, t, 0.43), (0, 11, 0))
    S.box((0, 0.012, 0), (0.42, 0.024, 0.29), "paper", skip="-y", decal=paint.logbook, dens=2.4, damp=0, dirt=0.4)
    S.tube([(0.10, 0.031, 0.02), (0.17, 0.031, 0.11)], 0.005, 4, "stuff", names="OXIDE_RED BRICK_SOOT", dens=2, solid=False)
    S.frame()
    # the notes over the bench: fallen askew
    S.box((-0.72, 1.55, 0.008), (0.30, 0.21, 0.004), "paper", rot=(0, 0, 4), skip="-z", dens=2.0, damp=0, decal=_limits)


def _limits(c, rgb):
    """A typed table: taste, smell, iron, the sum. Invented, half washed out."""
    if c.face != "+z":
        return rgb
    rgb = mix(rgb, "TAR", c.text("ВОДА", 0.03, 0.018, 0.026, 0.007, 2, 0.02) * 0.85)
    v, lines, q = 0.075, [], np.random.default_rng(8)
    while v < c.h - 0.02:
        lines += [[(0.02, v), (0.02 + q.uniform(0.05, 0.11), v)], [(0.17, v), (0.20, v)], [(0.23, v), (0.23 + q.uniform(0.02, 0.045), v)]]
        v += 0.017
    rgb = mix(rgb, "TAR", c.strokes(lines, 0.0055) * (c.n(0.03, 268) > 0.3) * 0.7)
    return mix(rgb, "WOOD", ss(0.55, 0.62, c.n(0.10, 269)) * 0.45)


def rack(S, x, y, z):
    S.frame((x, y, z), (0, -8, 0))
    for yy, h in ((0.010, 0.02), (0.085, 0.012)):
        S.box((0, yy, 0), (0.30, h, 0.07), "wood", tone="brown", dens=2, damp=0)
    for s in (-1, 1):
        S.box((s * 0.145, 0.05, 0), (0.014, 0.10, 0.07), "wood", tone="brown", dens=2, damp=0)
    for i, q in enumerate((-0.115, -0.07, -0.02, 0.07, 0.115)):    # one is missing
        S.tube([(q, 0.018, 0), (q + 0.002 * i, 0.155, 0.003 * (i - 2))], 0.0105, 5, "water_glass", dreg=("RUST", "WOOL", "MOSS", "WOOD", "WOOL_DARK")[i], level=(0.5, 0.3, 0.42, 0.65, 0.2)[i], names=("ETERNIT_DARK", "TILE_GREEN_GREY", "GLASS_BLOCK"), dens=2.4, damp=0, solid=False)
    S.frame()


def lab_cabinet(S):
    """A white steel cabinet, 2 m: left two doors with dusty panes; on the right the glass is out and the shelves can be seen."""
    S.piece("lab_cabinet")
    W, H, D = 1.96, 1.76, 0.40
    white = dict(paint=("SILICATE_LIGHT", "WHITEWASH_DARK"), amount=0.33)
    S.box((0, H / 2 + 0.04, 0.01), (W, H - 0.04, 0.02), "metal", skip="-z", dens=0.8, **white)
    for x in (-W / 2, W / 2):
        S.box((x, H / 2 + 0.04, D / 2), (0.025, H - 0.06, D), "metal", skip="-z", **white)
    for y in (0.08, H):
        S.box((0, y, D / 2), (W + 0.02, 0.035, D + 0.01), "metal", skip="-z", **white)
    for x in (-0.92, 0.92):
        for z in (0.05, 0.36):
            S.box((x, 0.03, z), (0.04, 0.07, 0.04), "metal", skip="-y+y", **white)
    S.box((0, H / 2, D / 2), (0.022, H - 0.10, D - 0.03), "metal", skip="-y+y-z", dens=0.8, **white)
    shelves = (0.10, 0.52, 0.94, 1.36)
    for y in shelves[1:]:
        S.box((0.49, y, D / 2 - 0.02), (0.95, 0.014, D - 0.08), "metal", skip="-z-x+x", dens=0.9, **white)
    q = np.random.default_rng(11)

    def pane(c, rgb):
        """A closed door: frame, and behind dust the shelves with what is left on them."""
        if c.face != "+z":
            return rgb
        g = ramp(0.35 + 0.5 * (c.n(0.2, 274) - 0.5) + 0.15 * (c.fine - 0.5), ["NEAR_BLACK", "GUARD_BOOTS", "TAR", "CINDER"])
        r = np.random.default_rng(int(c.seed % 1000))
        for y in shelves:
            v = c.h - (y - 0.10)
            u = 0.10
            while u < c.w - 0.12:
                w, h = r.uniform(0.05, 0.11), r.uniform(0.12, 0.27)
                if r.random() < 0.68:
                    k = ("WOOD_DARK", "FLOORBOARDS", "GLASS_DIRTY", "TILE_GREEN_GREY", "WALLPAPER_DARK")[r.integers(5)]
                    g = mix(g, k, c.rect(u, v - h * 0.7, u + w, v, 0.003) * 0.75 + c.rect(u + w * 0.3, v - h, u + w * 0.7, v - h * 0.7) * 0.75)
                    g = mix(g, "WALLPAPER", c.rect(u + w * 0.15, v - h * 0.5, u + w * 0.85, v - h * 0.2, 0.004) * 0.6)
                u += w + r.uniform(0.01, 0.07)
            g = mix(g, "SILICATE_DARK", c.rect(0, v, c.w, v + 0.014) * 0.7)
        film = ss(0.35, 0.8, c.n(0.16, 275, 3) + 0.4 * ss(0.16, 0.04, c.edge))
        g = mix(g, ramp(c.fine, ["ETERNIT_DARK", "FENCE_GREY", "SILICATE_DARK"]), film * 0.6)
        g = mix(g, "SILICATE", ((np.abs(c.u + 0.6 * c.v - 0.55) < 0.02) | (np.abs(c.u + 0.6 * c.v - 0.63) < 0.006)) * 0.35)
        inside = (c.edge > 0.05) & (np.abs(c.v - c.h * 0.62) > 0.02)
        rgb = np.where(inside[..., None], g, rgb)
        rgb = mix(rgb, "COAL", ((c.edge > 0.045) & (c.edge < 0.055)) * 0.8)
        return mix(rgb, "TAR", ss(0.10, 0.03, np.hypot(c.u - c.w * (0.93 if r.random() < 2 else 0), c.v - c.h * 0.5) + 0.05 * (c.n(0.03, 276) - 0.5)) * 0.6)
    for x in (-0.735, -0.250):
        S.box((x, H / 2 + 0.04, D + 0.012), (0.475, H - 0.08, 0.022), "metal", skip="-z", decal=pane, dens=1.5, **white)
        S.box((x + 0.20, H / 2 + 0.04, D + 0.032), (0.014, 0.11, 0.018), "heat_steel", tones=GREY, dens=2, skip="-z")
    for x, a in ((0.250, 0), (0.735, 1.2)):                        # frames without glass; one hangs a little open
        S.frame((x, H / 2 + 0.04, D + 0.012 + 0.012 * a), (0, 1.5 * a, 0.5 * a))
        for s in (-1, 1):
            S.box((s * 0.212, 0, 0), (0.048, H - 0.08, 0.022), "metal", skip="-z", **white)
            S.box((0, s * (H / 2 - 0.066), 0), (0.376, 0.05, 0.022), "metal", skip="-z-x+x", **white)
        S.box((0, -0.2, 0), (0.376, 0.036, 0.020), "metal", skip="-x+x-z", **white)
        S.frame()
    S.quad((0.045, 0.72, D + 0.012), (0.17, 0.60, D + 0.012), (0.10, 0.42, D + 0.012), (0.045, 0.40, D + 0.012), "water_glass", level=0, dens=2)       # what is left of a pane
    for y in shelves:
        x = 0.10
        while x < 0.90:
            if q.random() < 0.55:
                h = q.uniform(0.15, 0.25)
                reagent(S, x, y + 0.008, D / 2 + q.uniform(-0.08, 0.08), h, q.random() < 0.7, dens=1.6)
            x += q.uniform(0.11, 0.21)
    S.box((0.66, shelves[2] + 0.065, 0.22), (0.26, 0.11, 0.20), "stuff", names="WALLPAPER_DARK WALLPAPER DIRT", rot=(0, 9, 0), skip="-y", damp=0, dens=1.5)
    for i in range(4):                                             # folders on top
        S.box((-0.5 + 0.01 * i, H + 0.035 + 0.03 * i, 0.2), (0.33 - 0.02 * i, 0.028, 0.24), "paper", names="WOOD_DARK DIRT WALLPAPER_DARK WALLPAPER", rot=(0, (6, -4, 11, 2)[i], 0), skip="-y", damp=0)


def water(S):
    import depot_water_outside as out
    for name, k in FILTERS.items():
        filter_(S, name, **k)
    pipes(S)
    pump(S, "pump")
    pump(S, "pump_open", open_box=True, seed=1)
    lab_table(S)
    lab_cabinet(S)
    out.outside(S)
