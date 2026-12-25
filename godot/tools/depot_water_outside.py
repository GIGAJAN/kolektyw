"""The old water works outside the fence (#1125), set "water" of bake_depot_props.py: what stands in the open. The valve on the thick
main, the pipe that goes under the road towards the works, the water tank, and what two decades left in and round the three basins.
Only look: the colliders are in data/depot6/water_station.json. The pieces have the map's axes round the point given there.
"""
import numpy as np
import depot_heat_paint as heat
import depot_water_paint as paint
from cellar_props_kit import MATS, mix, ramp, ss
from cellar_props_shapes import beam
from depot_heat_shapes import A, bent, ring_at
from depot_water_shapes import BLUE, GREY, OXIDE, handwheel, joint, pipe

AXIS, R = 0.25, 0.70                                               # the main: height of its axis, its radius


def half_buried(S, length, seams, wet):
    """The part of the thick pipe that shows over the ground, every joint a proud riveted strap."""
    arc = np.radians(np.linspace(-124, 124, 11))
    S.grid([[(x, AXIS + R * np.cos(a), R * np.sin(a)) for x in np.linspace(0, length, 5)] for a in arc], "water_main", seams=seams, wet=wet, dens=0.95, damp=0.5, dust=0.3)
    for x in seams:
        S.tube([(x - 0.06, AXIS, 0), (x - 0.06, AXIS, 0), (x + 0.06, AXIS, 0), (x + 0.06, AXIS, 0)], [R - 0.01, R + 0.075, R + 0.075, R - 0.01], 20, "water_flange", caps=False, solid=False,
               at=(x, AXIS, 0), axis=0, bolts=26, rr=R + 0.04, size=0.017, tones=GREY, lost=0.26, crust=0.5, dens=0.9)
    S.solids.append((A(length / 2, AXIS, 0), np.eye(3), A(length / 2, 0.62, 0.45), S.name))


def mains(S):
    S.piece("main_east")
    half_buried(S, 7.0, (1.4, 5.7), (1.4, 3.3, 4.0))
    S.piece("main_west")
    half_buried(S, 3.8, (1.9,), (1.9, 0.2))
    S.piece("headwall")                                            # x 0 = the works' side, the pipe comes in at +x
    S.box((0.4, 0.55, 0), (0.78, 1.10, 2.16), "water_poured", skip="-y", j=0.02, marks=((-0.55, 0.85, 0.9), (0.62, 0.8, 0.7)), dens=1.1, damp=0.4)
    S.box((0.4, 1.14, 0.03), (0.86, 0.12, 2.24), "water_poured", skip="-y", j=0.018, rot=(0.6, 0, 0), dens=1.1)
    for z, s, t in ((-0.86, 0.17, 20), (-1.02, 0.11, 55)):          # a corner of the cope came off
        S.box((0.98, s * 0.3, z), (s, s * 0.7, s * 1.3), "water_poured", rot=(8, t, 5), j=0.02, skip="-y", solid=False)
    S.tube([(0.80, AXIS, 0), (0.80, AXIS, 0), (0.86, AXIS, 0), (0.86, AXIS, 0)], [R, R + 0.15, R + 0.12, R], 18, "water_poured", caps=False, solid=False, dens=0.9)


def valve(S):
    """The big gate valve, x z 0 = over the main's axis, y 0 = the ground. Its spindle leans towards the step, so does the wheel (0.8 m)."""
    S.piece("valve")
    for x in (-0.37, 0.37):
        S.tube([(x - 0.045, AXIS, 0), (x - 0.045, AXIS, 0), (x + 0.045, AXIS, 0), (x + 0.045, AXIS, 0)], [R, R + 0.14, R + 0.14, R], 20, "water_flange", caps=False, solid=False,
               at=(x, AXIS, 0), axis=0, bolts=20, rr=R + 0.075, size=0.024, crust=0.8, lost=0.2, dens=1.0)
    S.tube([(-0.33, AXIS, 0), (-0.22, AXIS, 0), (0.22, AXIS, 0), (0.33, AXIS, 0)], [R + 0.01, R + 0.07, R + 0.07, R + 0.01], 20, "heat_steel", caps=False, solid=False, tones=BLUE, lost=0.16, dens=1.0,
           joints=[(0, AXIS + R, -0.2)])
    S.solids.append((A(0, AXIS, 0), np.eye(3), A(0.3, 0.66, 0.5), "valve"))
    lean = (-22, 0, 1.5)
    S.frame((0, 0.88, -0.06), lean)
    S.tube([(0, 0, 0), (0, 0.10, 0), (0, 0.10, 0), (0, 0.15, 0), (0, 0.15, 0)], [0.24, 0.23, 0.30, 0.30, 0.10], 12, "heat_steel", caps=False, solid=False, tones=BLUE, lost=0.2, dens=1.5)
    for a in np.radians(np.arange(8) * 45 + 10):                   # these bolts are big enough to be real
        S.tube([(0.26 * np.cos(a), 0.14, 0.26 * np.sin(a)), (0.26 * np.cos(a), 0.185, 0.26 * np.sin(a))], 0.021, 5, "heat_steel", solid=False, tones=None, dens=2)
    for s in (-1, 1):                                              # the yoke
        beam(S, (s * 0.13, 0.14, 0), (s * 0.055, 0.40, 0), (0.055, 0.035), mat="heat_steel", tones=BLUE, lost=0.2, dens=1.6)
    S.box((0, 0.41, 0), (0.17, 0.06, 0.09), "heat_steel", tones=BLUE, lost=0.25, dens=1.6)
    pipe(S, [(0, 0.14, 0), (0, 0.56, 0)], 0.026, 7, None, caps=True, grip=0.3, dens=1.8)
    S.frame()
    B = S_turn(lean)
    c = A(0, 0.88, -0.06) + B @ A(0, 0.485, 0)
    handwheel(S, c, 0.385, (68, 0, 0), OXIDE, 6, 0.023, 18)
    S.box((-0.02, 1.02, -0.325), (0.20, 0.13, 0.006), "metal", paint=("WHITEWASH_DARK", "SILICATE_DARK"), amount=0.4, rot=(38, 180, 3), dens=2.6, solid=False, skip="-z",
          decal=lambda c, rgb: mix(rgb, "TAR", c.text("ЗАКР.", 0.025, 0.022, 0.024, 0.007, 4, 0.02) * 0.9) if c.face == "+z" else rgb)
    # the step you stand on to reach it
    S.box((0, 0.145, -1.25), (1.4, 0.30, 0.90), "water_poured", skip="-y", j=0.018, high=0.3, dens=1.0, damp=0.5)


def S_turn(rot):
    from cellar_props_kit import turn
    return turn(*rot)


def tank(S):
    S.piece("tank")
    R_, side = 2.05, 0.62                                          # the ladder looks to the way round the laboratory: th from -z towards +x
    ladder = -side
    S.tube([(0, 4.95, 0), (0, 0.10, 0)], R_, 18, "water_tank", caps=False, solid=False, dens=0.85, spill=-1.35, ladder=ladder, damp=0.6)
    for a in (0, 30, 60):
        S.solids.append((A(0, 2.4, 0), np.array([[np.cos(np.radians(a)), 0, np.sin(np.radians(a))], [0, 1, 0], [-np.sin(np.radians(a)), 0, np.cos(np.radians(a))]]), A(1.45, 2.4, 1.45), "tank"))
    S.tube([(0, 0.0, 0), (0, 0.13, 0), (0, 0.13, 0)], [R_ + 0.10, R_ + 0.08, R_ - 0.02], 18, "water_poured", caps=False, solid=False, high=0.2, dens=0.8)
    S.tube([(0, 4.90, 0), (0, 4.99, 0), (0, 4.99, 0), (0, 5.22, 0), (0, 5.22, 0)], [R_ + 0.07, R_ + 0.07, R_ + 0.03, 0.35, 0.02], 18, "heat_steel", caps=False, solid=False, tones=GREY, lost=0.22, dens=0.6)
    out = lambda a, r, y: (r * np.sin(a), y, -r * np.cos(a))
    a = ladder
    for s in (-0.2, 0.2):                                          # the ladder: its lower half was carried off
        t = a + s / R_
        pipe(S, [out(t, R_ + 0.02, 4.80), out(t, R_ + 0.15, 4.80), out(t, R_ + 0.15, 2.45 + 0.35 * (s > 0)), out(t + (0.05 if s > 0 else 0), R_ + 0.13, 2.30 + 0.38 * (s > 0))], 0.020, 5, None, lost=0.3)
    for i in range(7):
        y = 2.85 + 0.29 * i
        if i != 1:
            pipe(S, [out(a - 0.2 / R_, R_ + 0.15, y), out(a + 0.2 / R_, R_ + 0.15, y - 0.004 * i)], 0.012, 4, None)
    q = -1.35                                                      # the overflow, a short spout over the lime it left
    pipe(S, [out(q, R_ - 0.05, 4.72), out(q, R_ + 0.14, 4.72), out(q, R_ + 0.17, 4.62)], 0.055, 7, GREY, 0.3)
    b = -0.10                                                      # the float's scale and its wire
    S.frame(out(b, R_ + 0.035, 3.3), (0, 180 - np.degrees(b), 0.8))
    S.box((0, 0, 0), (0.17, 2.6, 0.02), "wood", tone="grey", paint=("WHITEWASH_LIGHT", "WHITEWASH_DARK"), peel=0.45, skip="-z", dens=1.5,
          decal=lambda c, rgb: _scale(c, rgb))
    S.box((0.03, -0.62, 0.02), (0.16, 0.05, 0.02), "heat_steel", tones=OXIDE, rot=(0, 0, 9), dens=2, skip="-z")
    S.frame()
    pipe(S, [out(b + 0.03, R_ + 0.05, 5.0), out(b + 0.02, R_ + 0.07, 2.72)], 0.005, 3, None)
    pipe(S, bent([out(-0.95, R_ - 0.05, 0.55), out(-0.95, R_ + 0.22, 0.55), out(-0.95, R_ + 0.22, 0.0)], 0.10), 0.08, 8, BLUE, 0.2, joints=[out(-0.95, R_, 0.55)])
    ring_at(S, out(-0.95, R_ + 0.02, 0.55), out(-0.95, 1, 0), 0.15, 0.04, n=10, tones=BLUE, lost=0.25)


def _scale(c, rgb):
    if c.face != "+z":
        return rgb
    up = c.h - c.v
    rgb = mix(rgb, "TAR", ((up % 0.1) < 0.012) * (c.u < c.w * np.where((up % 0.5) < 0.012, 0.75, 0.4)) * (c.fine > 0.15) * 0.85)
    for i in range(1, 6):
        rgb = mix(rgb, "OXIDE_RED", c.text(str(i), c.w * 0.5, c.h - 0.5 * i - 0.005, 0.055, 0.014, i) * 0.85)
    return rgb


# ================================================================ the basins: x 0 = 50, z 0 = 147.75, y 0 = the ground; water at 0.15, rim at 0.6
CELLS = ((-9.5, -3.5), (-3.0, 3.0), (3.5, 9.5))
Z0, Z1, RIM, WATER = -4.25, 4.25, 0.6, 0.15


def sheet(S, tl, tr, br, bl, what, dens=1.0, **k):
    """A cut-out: `what` paints it and says where it is not there."""
    S.quad(tl, tr, br, bl, "stuff", hard="lrtb", layer="cut", names="MUD DIRT", damp=0, dirt=0.35, dust=0, dens=dens, decal=lambda c, rgb: what(c, **k))


def on_wall(S, a, b, y0, y1, off, **k):
    """A stain on an upright wall from a to b (x, z), seen from the side its left-to-right makes it look at."""
    a, b = A(a[0], 0, a[1]), A(b[0], 0, b[1])
    n = np.cross(A(0, 1, 0), (b - a) / np.linalg.norm(b - a)) * -off
    p, q = a + n, b + n
    sheet(S, (p[0], y1, p[2]), (q[0], y1, q[2]), (q[0], y0, q[2]), (p[0], y0, p[2]), paint.slime, high=y1 - y0, **k)


def alone(S):
    """The kit wants at least one solid in a piece to look for dark corners; stains and leaves have none: one far under the ground."""
    S.solids.append((A(0, -50, 0), np.eye(3), A(0.1, 0.1, 0.1), S.name))


def walls(S):
    S.piece("basin_walls")
    alone(S)
    for x0, x1 in CELLS:                                           # inside: each wall as its viewer sees it, left to right
        for a, b in (((x0, Z0), (x1, Z0)), ((x1, Z0), (x1, Z1)), ((x1, Z1), (x0, Z1)), ((x0, Z1), (x0, Z0))):
            on_wall(S, b, a, WATER - 0.03, RIM, -0.006, dens=0.75)
    lo, hi = -4.75, 4.75
    for a, b in (((0, lo), (-10, lo)), ((10, lo), (0, lo)), ((-10, lo), (-10, hi)), ((10, hi), (10, lo)), ((-10, hi), (0, hi)), ((0, hi), (10, hi))):
        on_wall(S, b, a, 0.0, RIM, -0.006, foot=True, dens=0.75)


def litter(S):
    S.piece("basin_litter")
    alone(S)
    y = RIM + 0.006
    #        x0, x1, z0, z1 on the rims, how thick
    spots = ((-6.6, -3.1, -4.73, -4.27, 0.5), (-10.0 + 0.03, -9.53, 1.6, 4.7, 0.8), (-3.48, -3.02, -2.2, -4.7, 0.6), (-1.8, 2.0, 4.28, 4.72, 0.9), (3.02, 3.48, 1.4, 4.7, 0.9),
             (9.52, 9.97, 1.5, 4.7, 1.0), (4.6, 7.8, -4.73, -4.27, 0.5), (3.02, 3.48, -4.6, -2.6, 0.7))
    for i, (x0, x1, z0, z1, t) in enumerate(spots):
        z0, z1 = min(z0, z1), max(z0, z1)
        sheet(S, (x0, y, z0), (x1, y, z0), (x1, y, z1), (x0, y, z1), paint.litter, own=i, thick=t, dens=1.0)
    # sedge and reed out of the silt in the corners without steps, and at the foot of the walls outside
    r = np.random.default_rng(41)
    places = [(-3.75, 3.95, 1.25), (-9.2, 3.9, 0.9), (-3.85, -3.9, 1.0), (2.7, 3.85, 1.15), (2.65, -3.95, 0.8), (3.9, 3.8, 1.3), (9.15, 3.9, 1.0), (3.85, -3.95, 1.2),
              (-10.2, 2.9, 0.8), (-6.2, -5.0, 0.7), (1.6, -4.95, 0.75), (-10.2, -2.6, 0.65)]
    for i, (x, z, h) in enumerate(places):
        wet = abs(x) < 9.6 and abs(z) < 4.3
        y0 = -0.02 if not wet else WATER - 0.10
        for k in range(2):
            a = r.uniform(0, np.pi) + k * np.pi / 2
            d = A(np.cos(a), 0, np.sin(a)) * h * 0.36
            p = A(x + r.uniform(-0.1, 0.1), 0, z + r.uniform(-0.1, 0.1))
            tilt = A(r.uniform(-0.08, 0.08), 0, r.uniform(-0.08, 0.08))
            tl, tr = p - d + tilt + A(0, y0 + h, 0), p + d + tilt + A(0, y0 + h, 0)
            sheet(S, tl, tr, p + d + A(0, y0, 0), p - d + A(0, y0, 0), paint.weed, own=2 * i + k, reed=wet and h > 0.9, dens=1.1)


def wreck(S):
    """What fell in: a plank off the footbridge, the sludge scraper's beam, the gauge staff, the feed pipes that dried up."""
    S.piece("basin_wreck")
    wet = lambda c, rgb: green(c, rgb)

    def green(c, rgb):
        y = c.P[..., 1]
        rgb = mix(rgb, "DITCH_WATER", ss(WATER + 0.16, WATER + 0.02, y + 0.08 * (c.n(0.06, 311) - 0.5)) * 0.8)
        return mix(rgb, ramp(c.fine, paint.SLIME), (np.abs(y - WATER - 0.05) < 0.05) * (c.n(0.05, 312) > 0.45) * 0.8)
    beam(S, (-7.7, 0.655, 4.62), (-6.75, -0.10, 2.35), (0.045, 0.21), tone="grey", j=0.006, damp=0, decal=wet, nails=((-7.6, 0.68, 4.4),))
    beam(S, (-0.2, 0.19, 3.65), (1.9, 0.155, 3.15), (0.035, 0.17), tone="dark", j=0.006, damp=0, decal=wet)                   # another one afloat
    # the scraper: a riveted beam on two wheels, off its rail, one end under
    a, b = A(3.75, 0.47, 3.45), A(9.25, 0.10, 3.10)
    d = (b - a) / np.linalg.norm(b - a)

    def rivets(c, rgb):
        t = (c.P - a) @ d
        k = np.round(t / 0.16) * 0.16
        up = (c.P - a - t[..., None] * d)[..., 1]
        dd = np.hypot(t - k, np.abs(up) - 0.07)
        rgb = heat.bolt(c, rgb, dd, np.hypot(dd, 0.01 * (c.fine < 0.5)), 0.013)
        for i in range(12):
            at = 0.3 + i * 0.45
            rgb = mix(rgb, ("RUST_BRIGHT", "FLOORBOARDS")[i % 2], (np.abs(t - at) < 0.03) * (up < 0.05) * (c.fine > 0.2) * 0.7)
        return green(c, rgb)
    beam(S, a, b, (0.22, 0.05), mat="heat_steel", tones=OXIDE, lost=0.28, decal=rivets, damp=0, dens=1.2)
    for s in (-1, 1):
        beam(S, a + A(0, 0.105 * s, 0), b + A(0, 0.105 * s, 0), (0.022, 0.15), mat="heat_steel", tones=None, decal=rivets, damp=0, dens=1.0)
    for i, t in enumerate((0.7, 1.75, 2.8, 3.85, 4.9)):              # its wooden blades; one is gone
        if i != 2:
            p = a + d * t
            beam(S, p + A(0, -0.02, -0.06), p + A(0.05, -0.50, -0.22 - 0.05 * i), (0.035, 0.42), tone="dark", damp=0, decal=wet, j=0.006)
    for p in (a + d * 0.10, b - d * 0.12):
        S.tube([p + A(-0.03, 0.02, -0.10), p + A(0.03, 0.02, -0.10)], 0.15, 12, "heat_steel", tones=GREY, lost=0.35, damp=0, dens=1.6)
    pipe(S, [a + A(0.4, 0.10, 0.04), a + A(0.9, -0.05, 0.10), a + A(1.35, -0.09, 0.12), a + A(1.7, -0.33, 0.16)], 0.016, 4, None, damp=0)            # its chain
    # the staff, screwed to the middle basin's west wall
    S.frame((-2.975, 0.28, -1.55), (4, 0, 1.2))
    S.box((0, 0, 0), (0.03, 1.45, 0.16), "wood", tone="grey", decal=paint.staff, damp=0, dens=2.2)
    for y in (0.12, 0.28):
        S.box((0.0, y, 0), (0.045, 0.03, 0.20), "heat_steel", tones=None, damp=0, dens=2)
    S.frame()
    for x in (-6.4, 0.9, 5.2):                                     # feed pipes through the south wall
        pipe(S, [(x, 0.41, Z0 - 0.02), (x, 0.41, Z0 + 0.24)], 0.085, 8, None, damp=0)
        pipe(S, [(x, 0.41, Z0 + 0.23), (x, 0.41, Z0 + 0.12)], 0.070, 8, ["NEAR_BLACK", "COAL", "GUARD_BOOTS"], 0, damp=0, caps=True)
        ring_at(S, (x, 0.41, Z0 + 0.225), (0, 0, 1), 0.115, 0.03, n=10, tones=None, damp=0)


def outside(S):
    mains(S)
    valve(S)
    tank(S)
    walls(S)
    litter(S)
    wreck(S)
