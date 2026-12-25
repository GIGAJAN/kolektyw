"""The old heat node in the bushes (#1103), set "node" of bake_depot_props.py: what stands outside it. Inside: depot_node_rooms.py.
Placed by scripts/depot6/depot6_heat_node.gd from data/depot6/heat_node.json. Every piece has the map's own axes (x east, y up,
z north) round the point given there; the pieces on walls look along +z and are turned by the data.
The man who lives here is a competitor with habits: things are sorted, tied and hung up, never a heap.
"""
import copy
import numpy as np
import depot_heat_paint as paint
import depot_node_paint as own
from cellar_props_kit import mix, ramp, ss
from cellar_props_shapes import beam
from depot_heat_shapes import A, bent, lagged_bit, ring_at, sleeve
from plots_shapes import BLUE, OLD, rust_run

CRACK = [(1.42, 3.42), (1.36, 3.58), (1.45, 3.72), (1.33, 3.86), (1.40, 4.02)]        # x, z on the cover slab: the steam's way out
LID = (1.1, 3.1)
OLDBRICK = "GUARD_BOOTS SOOT WOOD_DARK VARNISH DIRT"     # dull as the wall under the torch; the clean brick red would glow


def iron(S, path, r, n=4, tones=None, **k):
    return S.tube(path, r, n, "heat_steel", **{"tones": tones, "lost": 0.15, "caps": False, "solid": False, "dens": 1.3, **k})


LOOP = (4.5, 7.0, 2.7)                                             # the expansion loop: up at x, down at x, its height


def mains(S):
    """Two lagged pipes from the wall into the forest, on low concrete feet, over a square expansion loop on a steel frame. Tin in places,
    wool where the tin was worth taking."""
    S.piece("mains")
    y, (up, down, top) = 0.75, LOOP
    #        lagged lengths of the low runs (from, to); stretches that still have their tin; how torn the loop's three sides are
    for z, runs, tins, torn in ((-0.3, ((0.02, 1.75), (2.05, 4.24), (7.26, 9.6)), ((2.2, 3.1), (7.6, 8.9)), (0.50, 0.75, 0.60)),
                                (0.3, ((0.02, 3.35), (3.75, 4.24), (7.26, 9.6)), ((0.25, 0.85), (8.3, 9.2)), (0.72, 0.55, 0.40))):
        S.tube(bent([(-0.05, y, z), (up, y, z), (up, top, z), (down, top, z), (down, y, z), (9.6, y, z)], 0.24), 0.115, 7, "heat_steel", caps=False, tones=paint.GREY, lost=0.35, joints=[(up, 1.6, z), (5.9, top, z)])
        for a, b in runs:
            lagged_bit(S, (a, y, z), (b, y, z), 0.2, torn=S.rng.uniform(0.35, 0.6), sides=7)
        lagged_bit(S, (up, y + 0.24, z), (up, top - 0.24, z), 0.19, torn=torn[0], sides=7)
        lagged_bit(S, (up + 0.24, top, z), (5.75 + z, top, z), 0.2, torn=torn[1], sides=7)
        lagged_bit(S, (6.05 + z, top, z), (down - 0.24, top, z), 0.195, torn=torn[2], sides=7)
        lagged_bit(S, (down, top - 0.24, z), (down, y + 0.24, z), 0.19, torn=0.45, sides=7)
        for a, b in tins:
            x = a
            while x < b - 0.1:                                     # sheet by sheet, each a little proud of the one before
                w = min(0.62, b - x)
                S.tube([(x, y, z), (x + w, y - 0.004, z)], [0.212, 0.205], 8, "metal", caps=False, solid=False, paint=("FENCE_GREY", "LEAD_GREY"), amount=0.42, bump=0.006, dens=0.9,
                       decal=lambda c, rgb: mix(rgb, "TAR", ((c.v < 0.012) | (np.abs(c.v - c.h * 0.5) < 0.004)) * 0.6))
                x += w - 0.03
        ring_at(S, (5.9 + z, top, z), (1, 0, 0), 0.165, 0.05, n=8, lost=0.2)
        ring_at(S, ((1.9, 3.55)[z > 0], y, z), (1, 0, 0), 0.165, 0.05, n=8, lost=0.2)
        for x, yy, L, t in ((up + 0.75, top, 0.55, 5), (5.5 + z, top, 0.34, -9), (up - 0.02, 1.75, 0.42, 12), (down - 0.6, top, 0.42, 3)):   # bandage hanging off
            S.box((x + 0.4 * z, yy - 0.16 - L / 2, z + 0.12), (0.12, L, 0.004), "lagging", rot=(5, 25 * t, t), taper=A(1, 1), torn=0.3, solid=False, damp=0)
        sleeve(S, (0, y, z), (1, 0, 0), 0.2, 0.5)
    for x in (up + 0.36, down - 0.36):                             # the frame: two goalposts, tied lengthwise and across
        for z in (-0.62, 0.62):
            S.box((x, 1.23, z), (0.075, 2.50, 0.075), "heat_steel", tones=None, skip="-y", dens=1.1, rot=(0.6 * np.sign(z), 0, 0.5))
            S.box((x, 0.03, z), (0.26, 0.08, 0.26), "concrete", skip="-y")
        S.box((x, top - 0.25, 0), (0.08, 0.09, 1.42), "heat_steel", tones=None, dens=1.1)
        beam(S, (x, 0.35, -0.62), (x, top - 0.35, 0.62), (0.030, 0.045), mat="heat_steel", tones=None, dens=1.1)
    for z in (-0.62, 0.62):
        S.box(((up + down) / 2, top - 0.32, z), (down - up - 0.72, 0.06, 0.05), "heat_steel", tones=None, dens=1.1, rot=(0, 0, 0.6 * np.sign(z)))
    mossy = lambda c, rgb: mix(rgb, ramp(c.fine, ["GRASS_DARK", "MOSS", "MOSS_LIGHT"]), ss(0.45, 0.0, c.P[..., 1] + 0.5 * (c.n(0.1, 3, 3) - 0.5)) * 0.8)
    for x, t in ((0.95, 1), (3.1, -2), (8.4, -1)):
        S.box((x, 0.24, 0), (0.30, 0.56, 1.02), "concrete", rot=(0, t, t * 0.6), taper=A(0.8, 0.94), j=0.012, skip="-y", decal=mossy)
        for z in (-0.3, 0.3):
            S.box((x, 0.53, z), (0.16, 0.05, 0.30), "heat_steel", tones=None, skip="-y", dens=1.2)


def cover(S):
    """The lid of the old heat chamber: the cellar's roof east of the house, on purpose bare."""
    S.piece("cover")
    S.box((1.05, -0.01, 2.3), (2.1, 0.08, 4.6), "node_cover", skip="-y-x", gap=CRACK, lid=LID, dens=0.9, damp=0, dust=0.2)
    x, z = LID
    S.lathe((x, 0.02, z), [(0.43, 0.0), (0.42, 0.022), (0.365, 0.024), (0.36, 0.010)], 14, "metal", caps=False, solid=False, damp=0)
    S.lathe((x, 0.02, z), [(0.355, 0.0), (0.350, 0.020), (0.02, 0.026)], 14, "metal", caps=False, solid=False, damp=0, decal=own.lid, dens=1.4)
    for s in (-1, 1):
        iron(S, [(x + s * 0.18, 0.04, z - 0.05), (x + s * 0.19, 0.065, z), (x + s * 0.18, 0.04, z + 0.05)], 0.008, 3)
    r = S.rng
    for (a, b), t in zip(CRACK[1:4], (12, 60, 100)):              # the edge of the crack crumbled
        S.box((a + 0.09, 0.045, b), (0.09, 0.035, 0.06), "concrete", rot=(r.uniform(-9, 9), t, 6), j=0.012, skip="-y", solid=False, damp=0)


def door_leaf(S):
    """The steel door, torn off its hinges and stood against the wall beside its hole. The padlock hangs open on the staple."""
    S.piece("door_leaf")

    def sheet(c, rgb):
        if c.face not in ("-x", "+x"):
            return rgb
        for u, v in ((0.04, 0.30), (0.04, 1.72), (0.90, 1.0)):
            rgb = rust_run(c, rgb, u * c.w if u < 1 else u, v, 0.45, 0.03)
        dent = np.hypot(c.u - c.w * 0.62, (c.v - 1.45) * 0.7)
        rgb = rgb * (1 - 0.35 * np.exp(-((dent - 0.16) / 0.03) ** 2))[..., None]
        rgb = mix(rgb, "TAR", ((np.abs(c.u - 0.07) < 0.006) | (np.abs(c.u - c.w + 0.07) < 0.006) | (np.abs(c.v - 0.07) < 0.006) | (np.abs(c.v - 1.02) < 0.005)) * 0.55)
        return mix(rgb, ramp(c.fine, ["MUD", "MOSS"]), ss(0.30, 0.0, c.h - c.v + 0.3 * (c.n(0.09, 8, 3) - 0.5)) * 0.8)
    S.frame((-0.345, 0.0, 0.0), (0, 0, -9.3))
    S.box((0, 1.03, 0), (0.035, 2.06, 0.98), "metal", paint=("PAINT_GREEN_FADED", "OIL_GREEN_DARK"), amount=0.46, j=0.008, decal=sheet)
    for y in (0.30, 1.74):                                         # the hinges, with a piece of the frame still on
        iron(S, [(-0.01, y - 0.06, -0.50), (-0.01, y + 0.06, -0.50)], 0.018, 5, caps=True)
        S.box((-0.005, y + 0.02, -0.545), (0.012, 0.11, 0.07), "heat_steel", tones=None, rot=(0, 0, 14), dens=1.4)
    S.box((-0.026, 1.05, 0.40), (0.014, 0.045, 0.20), "heat_steel", tones=None, dens=1.6)
    iron(S, [(-0.03, 1.02, 0.45), (-0.055, 1.0, 0.45), (-0.055, 0.965, 0.452), (-0.04, 0.945, 0.455)], 0.006, 4, tones=paint.GREY)
    S.box((-0.05, 0.905, 0.462), (0.030, 0.065, 0.060), "heat_steel", tones=["VARNISH", "GUARD_BRASS"], rot=(14, 0, 0), lost=0.1, dens=2.4)
    S.frame()


def window(S):
    """Greenhouse foil and boards over the south window, one slit left to look out of. x 0..1.2, the wall's face at z 0."""
    S.piece("window")

    def foil(c, rgb):
        fold = c.n((0.06, 0.4, 0.06), 331, 2)
        rgb = ramp(0.2 + 0.9 * (fold - 0.3) + 0.2 * (c.fine - 0.5), ["CINDER", "ETERNIT_DARK", "TILE_GREEN_GREY", "ETERNIT_LIGHT"])
        rgb = mix(rgb, "MUD", ss(0.45, 0.75, c.n(0.15, 332, 3)) * 0.7)
        return mix(rgb, "NEAR_BLACK", c.poly([(c.w * 0.12, c.h * 0.42), (c.w * 0.30, c.h * 0.50), (c.w * 0.16, c.h * 0.66)]))      # torn: dark behind it
    S.grid([[(1.24 - 1.28 * k / 5, 2.03 - 0.86 * i / 3, 0.06 + 0.015 * np.sin(2 * k + i)) for k in range(6)] for i in range(4)], "stuff", names="TILE_GREEN_GREY", decal=foil)
    for y, w, a, b, t in ((1.97, 0.16, -0.12, 1.31, 0.02), (1.81, 0.14, -0.08, 1.36, -0.015), (1.545, 0.19, -0.15, 1.28, 0.03), (1.365, 0.15, -0.10, 1.33, 0.0), (1.22, 0.13, -0.05, 1.29, -0.02)):
        beam(S, (a, y - t, -0.022 - 0.01 * (y > 1.9)), (b, y + t, -0.022), (0.024, w), tone=OLD[int(S.rng.integers(len(OLD)))], nails=((a + 0.1, y, -0.036), (b - 0.1, y, -0.036)), j=0.004)
    beam(S, (0.86, 1.12, -0.045), (0.80, 2.08, -0.050), (0.022, 0.10), tone="grey", nails=((0.85, 1.25, -0.06), (0.81, 1.95, -0.06)))


def hole_edge(S):
    """What makes the straight gap in the east wall a hole somebody knocked: courses torn off at different lengths, and the bricks he
    laid aside, in a row. x 0 = the wall's outer face, z 0 = the middle of the gap."""
    S.piece("hole_edge")
    r = S.rng
    sooty = lambda c, rgb: mix(mix(rgb, "BRICK_SOOT", ss(0.45, 0.75, c.n(0.10, 81, 2)) * 0.6), "MORTAR_DARK", ((c.P[..., 1] % 0.075) < 0.010) * (c.n(0.05, 82) > 0.35) * 0.8)
    for side in (-1, 1):
        y = 0.0
        while y < 1.34:
            h = 0.075 * int(r.integers(1, 3))
            out = r.choice([0.02, 0.05, 0.09, 0.13]) + 0.05 * (y > 1.05)
            S.box((-0.2 + r.normal(0, 0.012), y + h / 2, side * (0.5 - out / 2 + 0.02)), (0.40 - r.uniform(0, 0.06), h - 0.008, out + 0.04), "stuff", names=OLDBRICK, big=0.8, cell=0.09, j=0.008, skip="-z" if side < 0 else "+z", decal=sooty, dens=1.1, solid=False)
            y += h
    z = -0.40
    while z < 0.40:
        w, d = r.uniform(0.11, 0.24), r.choice([0.03, 0.075, 0.11, 0.05])
        S.box((-0.2, 1.36 - d / 2, z + w / 2), (0.38, d + 0.03, w - 0.01), "stuff", names=OLDBRICK, big=0.8, cell=0.09, j=0.008, skip="+y", decal=sooty, dens=1.1, solid=False)
        z += w
    for x, y, q, t in ((0.16, 0.06, 0.66, 4), (0.17, 0.06, 0.81, -6), (0.16, 0.13, 0.735, 9), (0.42, 0.06, 0.72, 70), (0.55, 0.05, 0.40, 25)):
        S.box((x, y, q), (0.25, 0.066, 0.12), "stuff", names=OLDBRICK, big=0.8, cell=0.09, rot=(0, t, 0), j=0.006, skip="-y")


def wheel(S, x, r, spokes, tyre, tones, thin):
    S.tube([(x, r + (r - thin) * np.cos(a), (r - thin) * np.sin(a)) for a in np.arange(12) * np.pi / 6], thin, 4, "stuff", closed=True, names=tyre, dens=1.1)
    S.tube([(x, r + (r - 2.2 * thin) * np.cos(a), (r - 2.2 * thin) * np.sin(a)) for a in np.arange(12) * np.pi / 6], thin * 0.55, 3, "heat_steel", closed=True, tones=tones, lost=0.3)
    for k in range(spokes):
        S.box((x, r, 0), (0.007, 2 * (r - 2 * thin), 0.009), "heat_steel", rot=(180.0 * k / spokes + 7, 0, 0), skip="+y-y", tones=tones, lost=0.3, solid=False)
    ring_at(S, (x, r, 0), (1, 0, 0), 0.035, 0.07, n=6)


def cart(S, load=True):
    """His handcart: like ours, but one wheel comes off a pram, so it stands crooked, and the boards were whatever was painted.
    The load is roped down under a tarpaulin: his, not for taking. load=False: the day it is unloaded, the tarpaulin folded in a corner (#1120)."""
    if load:
        S.dice["cart"] = copy.deepcopy(S.rng)
    S.piece("cart" if load else "cart_empty")
    wheel(S, 0.42, 0.28, 4, "COAL TAR FELT_GREY", None, 0.022)
    wheel(S, -0.42, 0.21, 7, "CINDER WOOL_DARK WHITEWASH_DARK", ["LEAD_GREY", "FENCE_GREY"], 0.013)
    S.frame((0, 0.245, 0), (0, 0, 4.8))
    iron(S, [(-0.43, 0, 0), (0.43, 0, 0)], 0.017, 5)
    for x in (-0.27, 0.27):
        S.box((x, 0.075, 0), (0.035, 0.055, 1.15), "heat_steel", tones=None)
        iron(S, [(x, 0.05, 0.50), (x * 1.02, -0.225 - 0.02 * np.sign(x), 0.53)], 0.015, 4)
    paints = [BLUE, None, ("OXIDE_RED", "BRICK_SOOT"), ("WHITEWASH_LIGHT", "WHITEWASH_DARK"), None]
    for i, p in enumerate(paints):
        beam(S, (-0.27 + 0.135 * i, 0.115, -0.58 + 0.03 * (i % 2)), (-0.27 + 0.135 * i, 0.115 + 0.004 * i, 0.56 - 0.02 * i), (0.125, 0.022), tone=("grey", "brown", "dark")[i % 3], paint=p, peel=0.45, j=0.003)
    for x, p in ((-0.335, ("PAINT_GREEN_FADED", "OIL_GREEN_DARK")), (0.335, BLUE)):
        beam(S, (x, 0.19, -0.56), (x, 0.20, 0.55), (0.018, 0.14), tone="grey", paint=p, peel=0.5)
    iron(S, bent([(-0.25, 0.09, 0.55), (-0.25, 0.42, 1.02), (0.25, 0.42, 1.02), (0.25, 0.09, 0.55)], 0.07), 0.015, 5)
    S.tube([(-0.13, 0.42, 1.02), (0.13, 0.42, 1.02)], 0.024, 6, "cloth", names="COAL SOOT CINDER", solid=False)
    if not load:
        folded_tarp(S)
        S.frame()
        return
    g = [[(-0.35 + 0.70 * k / 7, 0.13 + (0.27 + 0.05 * np.sin(3 * k + 2 * i)) * np.sin(np.pi * k / 7) ** 0.5 * np.sin(np.pi * (0.08 + 0.84 * i / 6)) ** 0.5 + (0.06 if k in (0, 7) else 0), -0.50 + 0.98 * i / 6) for k in range(8)] for i in range(7)]

    def tarp(c, rgb):
        fold = c.n((0.05, 0.10, 0.5), 401, 2)
        rgb = mix(rgb, "PAINT_GREEN_FADED", ss(0.60, 0.74, fold) * 0.6)
        rgb = mix(rgb, "TAR", ss(0.42, 0.30, fold) * 0.6)
        return mix(rgb, "WOOL", sum((np.abs(c.v - k * c.h) < 0.011).astype(float) for k in (0.25, 0.70)) * (((c.u * 40) % 1) < 0.7) * 0.9)
    S.grid(g, "cloth", names="OIL_GREEN_DARK GRASS_DARK LAMPERIA_LINE GUARD_GREEN", weave=0.03, decal=tarp, damp=0)
    S.frame()


def folded_tarp(S):
    """Folded in eight, the rope coiled on it. In the cart's own tilted frame, over the pram wheel."""
    x, z, top = -0.145, -0.355, 0.134
    tones = dict(names="GRASS_DARK TAR OIL_GREEN_DARK GRASS_DARK GUARD_GREEN_DARK", weave=0.03, damp=0, dens=1.3)

    def layers(c, rgb):
        if c.face == "+y":
            rgb = mix(rgb, "PAINT_GREEN_FADED", ss(0.58, 0.74, c.n((0.05, 0.1, 0.12), 401, 2)) * 0.6)
            rgb = mix(rgb, "TAR", (np.abs(c.v - c.h * 0.52 - 0.012 * np.sin(c.u * 9)) < 0.005) * 0.6)
            return mix(rgb, "WOOL", (np.abs(c.u - c.w * 0.86) < 0.009) * (((c.v * 40) % 1) < 0.7) * 0.8)
        return mix(rgb, "NEAR_BLACK", (((c.v + 0.004 * np.sin(c.u * 25)) % 0.017) < 0.006) * 0.8)
    for i, (w, h, d, t) in enumerate(((0.36, 0.045, 0.36, 3), (0.345, 0.042, 0.335, -4), (0.33, 0.036, 0.34, 1))):
        S.box((x + 0.006 * i, top + h / 2, z - 0.005 * i), (w, h, d), "cloth", rot=(0, t, (-1.2, 1.5, 2.0)[i]), j=0.007, taper=A(0.95, 0.95), skip="-y", decal=layers, **tones)
        top += h - 0.002
    for i, (q, dx) in enumerate(((0.105, 0.0), (0.098, 0.010), (0.088, -0.006))):
        S.tube([(x + dx + q * np.cos(a), top + 0.010 + 0.015 * i + 0.004 * np.sin(2 * a + i), z + q * 0.86 * np.sin(a)) for a in np.arange(9) * 2 * np.pi / 9], 0.0095, 4, "cloth", closed=True, names="WOOD WOOL_DARK DIRT", solid=False, damp=0)
    S.tube([(x + 0.09, top + 0.03, z + 0.03), (x + 0.16, top + 0.004, z + 0.10), (x + 0.21, 0.150, z + 0.20), (x + 0.30, 0.146, z + 0.24), (x + 0.35, 0.147, z + 0.36)], 0.0085, 4, "cloth", names="WOOD WOOL_DARK DIRT", caps=False, solid=False, damp=0)


def node(S):
    S.dice = {}                                                    # the dice of the pieces that have a twin (depot_node_traces.py)
    import depot_node_camp as camp
    import depot_node_rooms as rooms
    import depot_node_shell as outer
    import depot_node_traces as days
    for f in (mains, cover, door_leaf, window, hole_edge, cart):
        f(S)
    outer.shell(S)
    camp.camp(S)
    rooms.upstairs(S)
    rooms.cellar(S)
    days.traces(S)                                                 # last, so that nothing above it changes its dice
