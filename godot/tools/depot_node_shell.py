"""What breaks up the plain box of the old heat node (#1103, round 2): its roof with a broken corner, the vent head, sheet-metal vents,
the pipe on the north wall, the downpipe and its barrel, the canopy over the door. Part of the set "node" (depot_node_shapes.py).
"roof", "vent_head" and "vents" are drawn from the roof slab's south-west corner (map 90.25, 79.75), y = height over the ground, and
then moved half a metre (OFF), so that they count to the same 20 m cell as the rest: one draw call less."""
import numpy as np
import depot_heat_paint as paint
import depot_node_paint as own
from cellar_props_kit import mix, ramp, ss
from cellar_props_shapes import beam
from depot_heat_shapes import A, bent, lagged_bit, ring_at, sleeve, valve
from plots_shapes import rust_run

OFF = (0, 0, -0.5)
RW, RD = 7.5, 5.9                                                  # the slab, 0.25 m over the walls all round
LO, HI = 2.80, 2.97
BRICK = dict(names="GUARD_BOOTS SOOT WOOD_DARK VARNISH DIRT", big=0.8, cell=0.09)


def iron(S, path, r, n=4, tones=None, **k):
    return S.tube(path, r, n, "heat_steel", **{"tones": tones, "lost": 0.15, "caps": False, "solid": False, "dens": 1.3, **k})


def roof(S):
    S.piece("roof")
    r = S.rng
    o = dict(damp=0, dust=0.2, dirt=0.4)
    cx, cz = RW - 0.62, RD - 0.70                                  # the north-east corner broke off along here
    h, y = HI - LO, (HI + LO) / 2
    S.box((cx / 2, y, RD / 2), (cx, h, RD), "node_roof", dens=0.62, **o)
    S.box(((cx + RW) / 2, y, cz / 2), (RW - cx, h, cz), "node_roof", skip="-x", dens=0.62, **o)
    # the break: stumps of concrete of every length, the bars still in them
    for i in range(6):
        t = cx + 0.05 + 0.10 * i
        d = (0.34, 0.20, 0.27, 0.10, 0.16, 0.05)[i]
        S.box((t, y - 0.012 * (i % 2), cz + d / 2 - 0.02), (0.115, h - 0.03 * (i % 3), d + 0.04), "concrete", rot=(r.uniform(-5, 5), r.uniform(-9, 9), 0), j=0.022, damp=0, solid=False)
    for x, L, sag in ((cx + 0.08, 0.62, 0.05), (cx + 0.28, 0.50, 0.22), (cx + 0.47, 0.40, 0.03)):
        iron(S, [(x, y, cz - 0.02), (x + 0.02, y, cz + L * 0.6), (x + 0.05, y - sag, cz + L)], 0.009, 4)
    for z, L, sag in ((cz + 0.22, 0.45, 0.12), (cz + 0.50, 0.36, 0.02)):
        iron(S, [(cx - 0.02, y, z), (cx + L * 0.6, y - sag * 0.3, z), (cx + L, y - sag, z + 0.03)], 0.009, 4)
    # tar paper torn loose along the edge
    for x, z, w, L, face, t in ((1.0, RD, 0.55, 0.22, "n", 12), (2.35, RD, 0.34, 0.36, "n", 24), (4.6, RD, 0.70, 0.17, "n", 8), (0, 1.5, 0.45, 0.30, "w", 20), (0, 4.75, 0.62, 0.20, "w", 10), (3.9, 0, 0.6, 0.25, "s", 14)):
        ry = {"n": 0, "w": -90, "s": 180}[face]
        S.frame((x, HI + 0.004, z), (0, ry, 0))
        pts = [(-w / 2, 0.0, -0.10), (w / 2, 0.0, -0.10)]
        a, b = (-w / 2 + 0.02, -L * 0.75, 0.03 + L * np.sin(np.radians(t))), (w / 2 - 0.05, -L, 0.03 + L * 1.1 * np.sin(np.radians(t)))
        S.quad(*pts, (w / 2, -0.01, 0.02), (-w / 2, -0.01, 0.02), "stuff", names="COAL TAR FELT_GREY", damp=0)
        S.quad((-w / 2, -0.01, 0.02), (w / 2, -0.01, 0.02), b, a, "stuff", names="COAL TAR FELT_GREY", damp=0)
        S.quad(a, b, (w / 2, -0.01, 0.02), (-w / 2, -0.01, 0.02), "stuff", names="COAL TAR", damp=0)      # its back
        S.frame()


def vent_head(S):
    """The raised vent of the old pump room: a second, smaller box on the roof."""
    S.piece("vent_head")
    x0, x1, z0, z1, top = 4.25, 6.65, 1.15, 3.55, 3.78
    S.box(((x0 + x1) / 2, (HI + top) / 2, (z0 + z1) / 2), (x1 - x0, top - HI, z1 - z0), "node_brick", skip="-y+y", top=top, damp=0, dirt=0.3, dust=0)
    S.box(((x0 + x1) / 2 + 0.02, top + 0.06, (z0 + z1) / 2), (x1 - x0 + 0.24, 0.12, z1 - z0 + 0.22), "node_roof", rot=(0, 0.8, 0.5), j=0.012, size=(9, 9), dens=0.8, damp=0, dirt=0.4)
    r = S.rng

    def louvre(w, h, n, hang):
        S.box((0, h / 2, 0.006), (w, h, 0.012), "stuff", names="NEAR_BLACK COAL", skip="-z", damp=0, solid=False, rim=0)
        for y in (0.0, h):
            S.box((0, y, 0.035), (w + 0.10, 0.05, 0.07), "heat_steel", tones=None, skip="-z", dens=1.2)
        for x in (-w / 2, w / 2):
            S.box((x, h / 2, 0.035), (0.05, h, 0.07), "heat_steel", tones=None, skip="-z", dens=1.2)
        for i in range(n):
            y = h * (i + 0.5) / n
            if i == hang:                                          # one rivet left
                S.box((0.05, y - 0.13, 0.082), (w * 0.92, 0.085, 0.006), "heat_steel", rot=(12, 0, -21), tones=paint.GREY, lost=0.3, decal=own.slats, solid=False)
                continue
            S.box((0, y, 0.038), (w - 0.05, h / n * 1.05, 0.006), "heat_steel", rot=(-38 + r.normal(0, 3), 0, r.normal(0, 0.8)), tones=paint.GREY, lost=0.26, decal=own.slats, solid=False)
    S.frame(((x0 + x1) / 2 - 0.15, HI + 0.17, z1), (0, 0, 0))
    louvre(1.35, 0.50, 5, 3)
    S.frame((x0, HI + 0.17, (z0 + z1) / 2 + 0.2), (0, -90, 0))
    louvre(1.10, 0.50, 5, 9)
    S.frame()


def vents(S):
    """Two sheet-metal vents on the west half, one bent by a branch, and his own mend of the roof: a sheet of tin under a tyre and bricks."""
    S.piece("vents")

    def seams(c, rgb):
        rgb = mix(rgb, "TAR", ((c.v % 0.30) < 0.012) * 0.6)
        return rust_run(c, rgb, c.w * 0.3, 0.02, 0.5, 0.05)
    tin = dict(paint=("FENCE_GREY", "LEAD_GREY"), amount=0.55, damp=0, decal=seams)

    def cap(at, rot, q):
        S.frame(at, rot)
        for a in (0.5, 2.6, 4.7):
            iron(S, [(q * np.cos(a), -0.02, q * np.sin(a)), (q * 1.15 * np.cos(a), 0.10, q * 1.15 * np.sin(a))], 0.007, 3)
        S.lathe((0, 0.09, 0), [(q * 1.75, 0), (q * 1.70, 0.012), (0.01, q * 0.95)], 9, "metal", caps=False, solid=False, **tin)
        S.lathe((0, 0.09, 0), [(0.01, 0.004), (q * 1.72, 0.0)], 9, "stuff", names="NEAR_BLACK COAL", caps=False, solid=False, damp=0)
        S.frame()
    S.tube([(1.55, HI - 0.02, 1.75), (1.55, 3.48, 1.75)], 0.135, 9, "metal", caps=False, **tin)
    cap((1.55, 3.48, 1.75), (0, 0, 0), 0.135)
    S.tube([(2.95, HI - 0.02, 4.45), (2.95, 3.16, 4.45), (3.09, 3.36, 4.50)], 0.095, 8, "metal", caps=False, bump=0.006, **tin)
    cap((3.09, 3.36, 4.50), (12, 0, -34), 0.095)
    for x, z, q in ((1.55, 1.75, 0.22), (2.95, 4.45, 0.17)):       # tar round the foot
        S.lathe((x, HI - 0.01, z), [(q, 0), (q * 0.72, 0.05)], 9, "stuff", names="COAL TAR", caps=False, solid=False, damp=0)
    g = [[(0.12 + 1.35 * k / 8, HI + 0.045 + 0.016 * (-1) ** k + (0.10 if (i, k) == (3, 0) else 0.03 * (i == 3)), 4.35 + 1.42 * i / 3) for k in range(9)] for i in range(4)][::-1]
    S.grid([row[::-1] for row in g], "metal", paint=("PAINT_GREEN_FADED", "LAMPERIA_GREEN"), amount=0.66, dens=0.9, damp=0, back=0.7)
    S.frame((0.72, HI + 0.06, 5.18), (2, 20, 0))
    S.lathe((0, 0, 0), [(0.19, 0.10), (0.20, 0.02), (0.27, 0.0), (0.32, 0.04), (0.33, 0.09), (0.32, 0.15), (0.27, 0.185), (0.20, 0.17), (0.19, 0.10)], 11, "stuff", caps=False, names="COAL TAR FELT_GREY", damp=0,
            decal=lambda c, rgb: mix(rgb, ramp(c.fine, ["MUD", "MOSS"]), ss(0.55, 0.75, c.n(0.10, 461, 2)) * 0.7))
    S.frame()
    for x, z, t in ((0.28, 5.55, 8), (1.25, 5.52, -14), (1.22, 4.62, 30)):
        S.box((x, HI + 0.105, z), (0.25, 0.066, 0.12), "stuff", rot=(0, t, 0), j=0.006, damp=0, **BRICK)


def north_pipe(S):
    """The branch for the garages: out of the wall high in the east, over the glass blocks, down in the west and into the ground.
    x 0 = map 90.5, z 0 = the wall's face, +z away from it."""
    S.piece("north_pipe")
    y, z, q, down = 2.52, 0.20, 0.062, 0.72
    path = bent([(6.3, y, -0.05), (6.3, y, z), (down, y - 0.05, z), (down, -0.1, z)], 0.13)
    S.tube(path, q, 7, "heat_steel", caps=False, tones=None, joints=[(3.6, y, z), (down, 1.2, z)])
    sleeve(S, (6.3, y, 0), (0, 0, 1), 0.075, 0.4)
    at = lambda x: y - 0.05 * (6.3 - x) / (6.3 - down)
    for a, b, torn in ((6.12, 4.62, 0.35), (4.42, 3.72, 0.55), (3.42, 0.92, 0.45)):     # lagged, but for two places where it has gone
        lagged_bit(S, (b, at(b), z), (a, at(a), z), 0.112, torn=torn, sides=7)
    lagged_bit(S, (down, 2.28, z), (down, 1.52, z), 0.112, torn=0.5, sides=7)
    lagged_bit(S, (down, 0.62, z), (down, 0.04, z), 0.108, torn=0.7, sides=7)
    for x, L, t in ((3.95, 0.34, 6), (4.75, 0.20, -8), (2.1, 0.26, 4)):
        S.box((x, at(x) - 0.10 - L / 2, z + 0.05), (0.075, L, 0.004), "lagging", rot=(-5, t * 3, t), taper=A(1, 1), torn=0.3, solid=False, damp=0)
    ring_at(S, (3.57, at(3.57), z), (1, 0, 0), 0.105, 0.03, n=8)
    ring_at(S, (3.51, at(3.51), z), (1, 0, 0), 0.105, 0.03, n=8, tones=paint.GREY, lost=0.3)
    valve(S, down, 1.10, z, 0.066, 0.125, (5, -8, 25), paint.OXIDE)
    for x in (5.35, 3.18, 1.30):                                   # brackets out of angle iron
        S.box((x, at(x) - 0.135, 0.16), (0.045, 0.028, 0.33), "heat_steel", tones=None, dens=1.4)
        beam(S, (x, at(x) - 0.42, 0.01), (x, at(x) - 0.15, 0.29), (0.022, 0.022), mat="heat_steel", tones=None, dens=1.4)
        ring_at(S, (x, at(x), z), (1, 0, 0), 0.120, 0.035, n=8)
    S.box((down, 1.86, 0.06), (0.05, 0.04, 0.16), "heat_steel", tones=None, dens=1.4)


def west_side(S):
    """The door's canopy, step, dead lamp and gutted fuse box; the odd brick in the narrow window; the downpipe with its barrel.
    x 0 = the west wall's face (map 90.5), z 0 = map 82.0, the south jamb of the door; -x = out."""
    S.piece("west_side")
    r = S.rng
    under = lambda c, rgb: mix(mix(rgb, "TAR", ss(0.55, 0.7, c.n((0.05, 4, 0.05), 231)) * 0.6), ramp(c.fine, ["MOSS", "GRASS_DARK"]), (c.face == "+y") * ss(0.42, 0.6, c.n(0.12, 232, 3)) * 0.8)
    S.box((-0.34, 2.40, 0.50), (0.72, 0.10, 1.50), "concrete", rot=(0, 0, 1.2), j=0.010, decal=under, damp=0)
    for z in (-0.11, 1.12):
        S.box((-0.012, 2.10, z), (0.022, 0.50, 0.05), "heat_steel", tones=None, dens=1.4)
        S.box((-0.29, 2.335, z), (0.56, 0.022, 0.05), "heat_steel", tones=None, dens=1.4)
        beam(S, (-0.02, 1.88, z), (-0.52, 2.32, z), (0.022, 0.035), mat="heat_steel", tones=None, dens=1.4)
    iron(S, [(-0.67, 2.40, -0.1), (-0.76, 2.41, -0.08), (-0.80, 2.36, -0.06)], 0.008, 4)

    def worn(c, rgb):
        mid = ss(0.42, 0.10, np.abs(c.P[..., 2] - 0.5) + 0.2 * (c.n(0.1, 233, 2) - 0.5))
        return mix(rgb, "SILICATE_LIGHT", mid * (c.face == "+y") * 0.45)
    S.box((-0.21, 0.07, 0.50), (0.44, 0.11, 1.16), "concrete", rot=(0, 1.5, -1), j=0.012, skip="-y", taper=A(0.94, 0.97), decal=worn)
    # the lamp by the door: a cage, the glass black, no bulb
    x, y, z = -0.13, 1.98, -0.42
    S.box((-0.02, y + 0.06, z), (0.04, 0.14, 0.12), "heat_steel", tones=paint.GREY, lost=0.3, dens=1.6)
    iron(S, [(-0.03, y + 0.08, z), (x, y + 0.08, z), (x, y + 0.05, z)], 0.014, 5)
    S.lathe((x, y, z), [(0.030, 0.06), (0.055, 0.04), (0.052, 0.0)], 8, "heat_steel", caps=False, tones=paint.GREEN, lost=0.3, dens=1.6)
    S.lathe((x, y - 0.13, z), [(0.012, 0), (0.036, 0.03), (0.042, 0.10), (0.040, 0.13)], 7, "stuff", names="NEAR_BLACK COAL SOOT GLASS_DIRTY", caps=False, dens=1.8, damp=0)
    for a in (0.3, 1.87, 3.44, 5.0):
        iron(S, [(x + 0.056 * np.cos(a), y + 0.01, z + 0.056 * np.sin(a)), (x + 0.058 * np.cos(a), y - 0.10, z + 0.058 * np.sin(a)), (x, y - 0.155, z)], 0.0045, 3)
    # the fuse box: its door hangs, the copper went first
    fz, fy = -0.45, 1.32
    S.box((-0.012, fy, fz), (0.012, 0.42, 0.30), "stuff", names="NEAR_BLACK COAL SOOT", damp=0, skip="+x", solid=False, rim=0)
    for dy, dz, sy, sz in ((0.21, 0, 0.02, 0.32), (-0.21, 0, 0.02, 0.32), (0, 0.15, 0.42, 0.02), (0, -0.15, 0.42, 0.02)):
        S.box((-0.065, fy + dy, fz + dz), (0.13, sy, sz), "heat_steel", tones=paint.GREY, lost=0.28, dens=1.6)
    S.frame((-0.125, fy + 0.20, fz - 0.16), (0, 62, 3))
    S.box((0, -0.205, 0.15), (0.010, 0.41, 0.30), "heat_steel", tones=paint.GREY, lost=0.3, dens=1.6, solid=False)
    S.frame()
    for i in range(3):
        S.box((-0.040, fy + 0.10, fz - 0.08 + 0.08 * i), (0.045, 0.09, 0.05), "enamel", dens=2.2, damp=0)
    for i, (dz, L) in enumerate(((-0.09, 0.24), (-0.03, 0.40), (0.04, 0.17), (0.09, 0.31))):
        S.tube([(-0.05, fy + 0.04, fz + dz), (-0.10, fy - 0.06, fz + dz * 1.1), (-0.13 - 0.02 * i, fy - 0.10 - L * 0.5, fz + dz * 1.3), (-0.09, fy - 0.10 - L, fz + dz * 1.5)], 0.0075, 4, "stuff", names=("COAL TAR", "BRICK_SOOT BRICK_DARK", "COAL SOOT", "OIL_GREEN_DARK MOSS")[i], caps=False, solid=False, dens=1.6, damp=0)
    iron(S, [(-0.06, fy + 0.20, fz), (-0.05, fy + 0.62, fz + 0.02), (-0.03, 1.98, -0.42)], 0.011, 5)
    # the narrow window (map z 80.5..81.3, y 1.1..2.1), walled up with what there was until the bricks ran out
    y = 1.105
    for k in range(7):
        a = -1.50 + 0.06 * (k % 2)
        end = -0.70 if k < 4 else (-0.92, -1.05, -1.28)[k - 4]
        while a < end - 0.05:
            w = min(r.choice([0.25, 0.25, 0.13, 0.19]), end - a)
            S.box((0.085 + r.normal(0, 0.012), y + 0.036, a + w / 2), (0.12, 0.068, w - 0.012), "stuff", j=0.006, skip="+x", solid=False, damp=0, dens=1.1,
                  **(BRICK if r.random() < 0.62 else dict(names="TAR CINDER SILICATE_DARK SILICATE", big=0.7, cell=0.09)))
            a += w
        S.box((0.10, y + 0.036, (-1.5 + end) / 2), (0.085, 0.080, end + 1.5), "stuff", names="TAR MORTAR_DARK MORTAR_GREY", skip="+x", solid=False, damp=0)
        y += 0.077
    # the downpipe: the lower half went for scrap (not by him: he would have taken all of it)
    dz = 3.17
    tin = dict(paint=("LEAD_GREY", "GLASS_DIRTY"), amount=0.6, damp=0)
    S.tube([(-0.16, 2.80, dz), (-0.10, 2.62, dz), (-0.09, 2.45, dz), (-0.09, 1.62, dz), (-0.10, 1.50, dz + 0.01)], [0.075, 0.055, 0.052, 0.052, 0.045], 7, "metal", caps=False, bump=0.004, **tin)
    for y in (2.40, 1.75):
        ring_at(S, (-0.09, y, dz), (0, 1, 0), 0.062, 0.03, n=7)
        S.box((-0.03, y, dz), (0.07, 0.025, 0.03), "heat_steel", tones=None, dens=1.4)

    def drum(c, rgb):
        if c.face == "cap1":
            return mix(ramp(c.fine, ["NEAR_BLACK", "COAL", "MUD"]), "GRASS_DARK", ss(0.6, 0.7, c.n(0.08, 241, 2)) * 0.6)
        rgb = rust_run(c, rgb, c.w * 0.3, 0.1, 0.6, 0.06)
        return mix(rgb, ramp(c.fine, ["MUD", "MOSS"]), ss(0.30, 0.0, c.P[..., 1] + 0.3 * (c.n(0.1, 242, 3) - 0.5)) * 0.8)
    S.frame((-0.40, 0.05, dz + 0.02), (2.5, 0, 1.5))
    S.lathe((0, 0, 0), [(0.28, 0), (0.285, 0.27), (0.300, 0.285), (0.285, 0.30), (0.285, 0.56), (0.300, 0.575), (0.285, 0.59), (0.285, 0.86), (0.295, 0.875), (0.262, 0.872), (0.258, 0.80)], 12, "metal", paint=("PAINT_GREEN_FADED", "OIL_GREEN_DARK"), amount=0.72, bump=0.006, decal=drum)
    S.frame()


def rag(S):
    """The rag stuffed into one missing glass block. 0 = the block's middle, on the glass plane."""
    S.piece("rag")
    S.tube([(0, 0, -0.10), (0, 0, 0.0), (0.005, -0.004, 0.055), (0.0, 0.01, 0.075)], [0.098, 0.103, 0.075, 0.020], 8, "cloth", names="MUD WOOL_DARK WOOD DIRT WOOL", bump=0.016, dens=1.6, damp=0)
    S.box((0.02, -0.14, 0.045), (0.10, 0.16, 0.006), "cloth", names="MUD WOOL_DARK WOOD DIRT", rot=(-10, 0, 8), taper=A(1.1, 1), j=0.008, solid=False, damp=0)


def shell(S):
    plain = S.frame
    S.frame = lambda at=(0, 0, 0), rot=(0, 0, 0): plain(np.add(at, OFF), rot)
    for f in (roof, vent_head, vents):
        S.frame()
        f(S)
    S.frame = plain
    S.frame()
    for f in (north_pipe, west_side, rag):
        f(S)
