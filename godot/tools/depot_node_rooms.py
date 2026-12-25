"""Inside the old heat node (#1103), part of the set "node" (depot_node_shapes.py): upstairs, dead for years, and the cellar where the
rival scrap collector lives. y 0 = the floor of that storey. Pieces that back on to a wall look along +z, x to the right of whoever
looks at them is map-west/east as the data turns them; "lining" and "down_pipes" keep the map's axes from the cellar's south-west corner.
"""
import numpy as np
import depot_heat_paint as paint
import depot_node_paint as own
from cellar_props_kit import mix, ramp, ss, turn
from cellar_props_shapes import beam, carton, jar, on_face, ticking
from depot_annex_shapes import full_sack
from depot_heat_shapes import A, bent, lagged_bit, ring_at, sleeve, valve
from depot_node_shapes import iron
from plots_shapes import OLD

RUBBER = "COAL TAR FELT_GREY"
COPPER = "BRICK_SOOT RUST OXIDE_RED RUST_BRIGHT VARNISH_LIGHT"
BOX = "WOOD_DARK WOOD VARNISH WALLPAPER_DARK"


# ================================================================ upstairs

def manifold(S):
    """The dead node on the east wall. x 0 = map z 82.4: the mains come in at -0.2 and +0.4 and go down through the floor."""
    S.piece("manifold")
    y, z = 0.65, 0.32
    for x in (-0.2, 0.4):
        sleeve(S, (x, y, 0), (0, 0, 1), 0.12, 0.5)
        S.tube([(x, y, -0.02), (x, y, z)], 0.10, 8, "heat_steel", caps=False, tones=paint.GREY, lost=0.28)
        S.tube([(x, -0.12, z), (x, 1.40, z)], 0.085, 8, "heat_steel", caps=False, tones=paint.GREY, lost=0.24, joints=[(x, y, z), (x, 1.05, z)])
        ring_at(S, (x, 0.02, z), (0, 1, 0), 0.14, 0.05, n=8, tones=None)
        ring_at(S, (x, 0.42, z), (0, 1, 0), 0.115, 0.035, n=8, tones=None)
        S.tube([(x, 1.45, z), (x, 2.74, z)], 0.055, 7, "heat_steel", caps=False, tones=paint.GREY, lost=0.2)
        lagged_bit(S, (x, 2.15, z), (x, 2.71, z), 0.085, torn=0.6)
        valve(S, x, 1.80, z, 0.058, 0.115, (4, -6 if x < 0 else 9, 20 + 40 * x), paint.OXIDE)
    valve(S, 0.4, 0.98, z, 0.088, 0.135, (6, 0, 75), paint.OXIDE)
    valve(S, -0.2, 0.98, z, 0.088, 0.135, (-3, 4, 12), paint.OXIDE)
    S.lathe((-0.66, 1.42, z), [(0.02, 0), (0.12, 0.03), (0.15, 0.09), (0.15, 1.27), (0.12, 1.33), (0.02, 1.36)], 10, "heat_steel", axis=(1, 0, 0), tones=paint.GREEN, lost=0.2, caps=False, joints=[(-0.2, 1.3, z), (0.4, 1.3, z)])
    for x in (-0.50, 0.62):
        S.box((x, 0.64, z), (0.06, 1.28, 0.06), "heat_steel", tones=None, skip="-y+y")
        S.box((x, 1.30, z / 2), (0.05, 0.05, z), "heat_steel", tones=None, skip="-z")
    for x in (-0.08, 0.10):                                        # thermometer pockets, the glasses long gone
        iron(S, [(x, 1.55, z), (x, 1.66, z + 0.02)], 0.012, 5, caps=True)


def radiators(S):
    """Cast-iron ribs, sorted by height and roped, on two battens: ready to be weighed. x 0..1.0 along the wall."""
    S.piece("radiators")
    for z in (0.16, 0.42):
        beam(S, (-0.04, 0.03, z), (1.06, 0.03, z), (0.06, 0.07), tone="dark", nails=())
    r = S.rng
    for i in range(11):
        x, lean = 0.05 + i * 0.088, 5 + r.normal(0, 1.0)
        S.frame((x, 0.06, 0.29), (0, r.normal(0, 1.5), lean))
        tones = (paint.GREY, None, paint.GREY, ["WALLPAPER_DARK", "WHITEWASH_DARK", "PLASTER"])[i % 4]
        for z in (-0.075, 0.075):
            S.box((0, 0.29, z), (0.052, 0.56, 0.055), "heat_steel", tones=tones, lost=0.3, j=0.003, skip="-y", dens=1.1)
        for y in (0.06, 0.52):
            S.box((0, y, 0), (0.066, 0.075, 0.20), "heat_steel", tones=tones, lost=0.3, skip="-z+z", dens=1.1)
    S.frame()
    S.tube([(-0.03, 0.36, 0.13), (0.96, 0.40, 0.135), (1.02, 0.40, 0.30), (0.96, 0.38, 0.45), (-0.03, 0.34, 0.44), (-0.08, 0.35, 0.29)], 0.009, 4, "cloth", closed=True, names="WOOD_DARK WOOD DIRT", solid=False)


def reel(S):
    """An empty cable drum lying on its side; the cable went long ago, and not by itself."""
    S.piece("reel")
    r = S.rng

    def disc(c, rgb):
        if c.face == "skin":
            return rgb
        k = (c.P[..., 0] / 0.115) % 1
        rgb = rgb * np.where(k < 0.07, 0.35, 1.0)[..., None]
        d = np.hypot(c.P[..., 0], c.P[..., 2])
        rgb = mix(rgb, "TAR", (d < 0.045) * 1.0)
        rgb = mix(rgb, "RUST", sum(np.hypot(c.P[..., 0] - 0.19 * np.cos(a), c.P[..., 2] - 0.19 * np.sin(a)) < 0.014 for a in (0.4, 2.5, 4.6)) * 0.9)
        return mix(rgb, "TAR", own.kit.ss(0.55, 0.7, c.n(0.2, 5, 3)) * 0.4)
    for y in (0.03, 0.43):
        S.lathe((0, y - 0.022, 0), [(0.33, 0), (0.33, 0.044)], 12, "wood", tone="brown", decal=disc, dens=1.1)
    S.lathe((0, 0.05, 0), [(0.16, 0), (0.16, 0.36)], 9, "wood", tone="dark", caps=False)
    S.tube([(0.14, 0.12, 0.10), (0.24, 0.07, 0.20), (0.30, 0.061, 0.08), (0.37, 0.02, -0.02), (0.46, 0.012, 0.05)], 0.010, 4, "stuff", names=RUBBER)


def sacks(S):
    S.piece("sacks")
    for x, z, h, t in ((0.02, 0.24, 0.62, 4), (0.44, 0.28, 0.54, -5), (0.24, 0.62, 0.40, 3)):
        full_sack(S, (x, h / 2, z), (0.40, h, 0.36))
        S.solids.append((A(x, h * 0.4, z), np.eye(3), A(0.11, h * 0.35, 0.10), "sacks"))


def hatch(S):
    """The two steel lids of the stairwell, folded up against the north wall and hooked there. x 0..3.9 along the wall."""
    S.piece("hatch")

    def plate(c, rgb):
        if c.face not in ("+z", "-z"):
            return rgb
        u, v = c.u * 0.707 + c.v * 0.707, c.u * 0.707 - c.v * 0.707
        tear = ((u % 0.075) < 0.042) & ((v % 0.075) < 0.014) | ((v % 0.075) > 0.040) & ((u % 0.075) > 0.055)     # chequer plate
        rgb = np.clip(rgb * np.where(tear, 1.10, 0.92)[..., None], 0, 1)
        rgb = mix(rgb, "DIRT", ss(0.5, 0.15, np.abs(c.u / c.w - 0.5) + 0.3 * (c.n(0.15, 6, 3) - 0.5)) * 0.35)
        return mix(rgb, "TAR", (c.edge < 0.02) * 0.5)
    for i, (x, w, t) in enumerate(((0.98, 1.90, 5.0), (2.93, 1.88, 3.8))):
        S.frame((x, 0.01, 0.125), (-t, 0, 0.5 * (-1) ** i))
        S.box((0, 0.57, 0), (w, 1.14, 0.010), "metal", paint=("LEAD_GREY", "GLASS_DIRTY"), amount=0.42 + 0.12 * i, decal=plate, j=0.004, dens=0.95)
        for xx in (-w / 2 + 0.2, w / 2 - 0.2):
            iron(S, [(xx - 0.06, 0.02, 0.0), (xx + 0.06, 0.02, 0.0)], 0.016, 5, caps=True)
        iron(S, [(-0.07, 1.02, 0.005), (-0.07, 1.02, 0.045), (0.07, 1.02, 0.045), (0.07, 1.02, 0.005)], 0.008, 4)
    S.frame()


def fallen(S):
    """What came off the ceiling and blew in at the door. Two sheets of litter and some lumps, in the map's axes, x 0..6.2, z 0..4.6."""
    S.piece("fallen")
    for x, z, w, d, t in ((1.2, 1.7, 2.3, 2.0, 12), (4.1, 1.2, 2.5, 1.7, -8), (5.2, 3.3, 1.4, 1.2, 30)):
        B = turn(0, t, 0)
        q = [A(x, 0.012, z) + B @ A(a * w / 2, 0, b * d / 2) for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
        S.quad(*q, "stuff", layer="cut", names="DIRT", decal=own.litter, damp=0, dust=0, dirt=0.3)
    r = S.rng
    for x, z, s in ((4.2, 1.25, 0.20), (4.45, 1.05, 0.13), (3.9, 0.95, 0.16), (4.05, 1.55, 0.09), (1.5, 1.2, 0.10), (3.3, 0.62, 0.12), (4.7, 1.45, 0.08), (5.35, 3.0, 0.11)):
        S.box((x, 0.020, z), (s, 0.036, s * r.uniform(0.6, 1.0)), "stuff", names="MORTAR_DARK MORTAR_GREY PLASTER WHITEWASH_LIGHT", rot=(r.uniform(-7, 7), r.uniform(0, 90), r.uniform(-7, 7)), j=s * 0.10, skip="-y", taper=A(0.8, 0.75), damp=0)


def curtain(S):
    """The army blanket over the hole in the east wall, pushed to the wall side. x 0 = middle of the hole (north = +x)."""
    S.piece("curtain")
    iron(S, [(-0.62, 1.47, 0.03), (0.60, 1.45, 0.03)], 0.005, 3)
    n = 9
    g = [[(0.60 - (0.32 - 0.12 * np.sin(np.pi * min(i / 4, 1))) * k / (n - 1), 1.45 - 1.36 * i / 5, 0.055 + 0.035 * (-1) ** k * (0.6 + 0.1 * i)) for k in range(n)] for i in range(6)]

    def hung(c, rgb):
        rgb = mix(rgb, "WHITEWASH_DARK", ((np.abs(c.v - 0.15) < 0.018) | (np.abs(c.v - 0.22) < 0.008)) * 0.5)
        return mix(rgb, "MUD", ss(0.5, 0.0, c.P[..., 1] + 0.4 * (c.n(0.1, 431) - 0.5)) * 0.8), (c.v < c.h - 0.10 * c.n((0.05, 9, 0.05), 432)).astype(float)
    S.grid(g, "cloth", layer="cut", names="GUARD_OLD_COAT_DARK CINDER LEAD_GREY CONCRETE_DARK", weave=0.05, decal=hung)
    S.box((0.61, 1.45, 0.02), (0.02, 0.02, 0.05), "heat_steel", tones=None, dens=2)


def upstairs(S):
    for f in (manifold, radiators, reel, sacks, hatch, fallen, curtain):
        f(S)


# ================================================================ the cellar

W, H, D = 4.0, 2.2, 4.3                                            # inside, from the south-west corner (map 95.45, 80.55)
STAIR_X, STAIR_Z = 0.45, 3.25                                      # the stair comes in beside this corner


def lining(S):
    S.piece("lining")
    e = 0.012
    o = dict(size=(W, H, D), dens=0.62, damp=0, dust=0, dirt=0)
    q = lambda *p, what: S.quad(*[A(*v) for v in p], "node_cell", hard="", what=what, **o)
    q((e, H, STAIR_Z), (e, H, 0), (e, 0, 0), (e, 0, STAIR_Z), what="wall")
    q((0, H, e), (W, H, e), (W, 0, e), (0, 0, e), what="wall")
    q((W - e, H, 0), (W - e, H, D), (W - e, 0, D), (W - e, 0, 0), what="wall")
    q((W, H, D - e), (STAIR_X, H, D - e), (STAIR_X, 0, D - e), (W, 0, D - e), what="wall")
    q((0, e, 0), (W, e, 0), (W, e, D), (0, e, D), what="floor")
    t = H - 0.004
    q((0, t, STAIR_Z), (W, t, STAIR_Z), (W, t, 0), (0, t, 0), what="ceiling")
    q((STAIR_X, t, D), (W, t, D), (W, t, STAIR_Z), (STAIR_X, t, STAIR_Z), what="ceiling")
    for c, s in (((3.65, 0.4, 2.95), (0.35, 0.4, 0.8)), ((0.3, 0.4, 1.25), (0.28, 0.4, 0.95)), ((2.85, 0.1, 0.42), (0.95, 0.12, 0.40)), ((2.9, 0.8, 4.1), (0.95, 0.8, 0.15))):
        S.solids.append((A(*c), np.eye(3), A(*s), "lining"))       # what stands against the walls darkens them


def down_pipes(S):
    """The two pipes from upstairs: under the ceiling to the exchanger, the only warm thing for a kilometre."""
    S.piece("down_pipes")
    for path, r in ((((1.35, 2.35, 1.65), (1.35, 2.03, 1.65), (3.76, 2.03, 1.65), (3.76, 2.03, 2.45), (3.76, 0.74, 2.45)), 0.050),
                    (((1.35, 2.35, 2.25), (1.35, 2.03, 2.25), (3.46, 2.03, 2.25), (3.46, 2.03, 3.35), (3.66, 2.03, 3.35), (3.66, 0.74, 3.35)), 0.050)):
        p = [A(*v) for v in path]
        S.tube(bent(p, 0.09), r, 7, "heat_steel", caps=False, tones=None, joints=[(p[-1][0], 1.1, p[-1][2])])
        for a, b in zip(p[1:], p[2:]):
            L = np.linalg.norm(b - a)
            if L > 0.6:
                d = (b - a) / L
                lagged_bit(S, a + d * 0.13, b - d * (0.13 if b[1] > 1 else 0.38), 0.082, torn=0.35, sides=7)
        ring_at(S, (p[0][0], 2.17, p[0][2]), (0, 1, 0), 0.10, 0.05, n=8)
    for x, z0, z1 in ((2.4, 1.55, 2.35),):                         # a strap from the ceiling
        for z in (z0 + 0.1, z1 - 0.1):
            S.box((x, 2.07, z), (0.03, 0.24, 0.006), "heat_steel", tones=None, solid=False)
        S.box((x, 1.94, (z0 + z1) / 2), (0.035, 0.012, z1 - z0), "heat_steel", tones=None, solid=False)


def boots(S, x, y, z, ry, lie=0):
    S.frame((x, y, z), (0, ry, lie))
    S.box((0, 0.040, 0.05), (0.088, 0.075, 0.25), "stuff", names=RUBBER, j=0.006, taper=A(0.85, 0.88), dens=1.3, damp=0)
    S.lathe((0, 0.065, -0.025), [(0.048, 0), (0.050, 0.10), (0.056, 0.19)], 7, "stuff", names=RUBBER, squash=A(0.9, 1, 1.1), bump=0.005, dens=1.2, damp=0, capmat=("stuff", dict(names="NEAR_BLACK COAL")))
    S.frame()


def exchanger(S):
    """A squat heat exchanger on two saddles; x 0 = its middle. His boots (their own piece) dry on it, beside a newspaper."""
    S.piece("exchanger")
    y, z = 0.46, 0.38
    for x in (-0.52, 0.52):
        S.box((x, 0.12, z), (0.16, 0.24, 0.56), "concrete", skip="-y", j=0.008)
    S.lathe((-0.86, y, z), [(0.10, 0), (0.22, 0.05), (0.25, 0.14)], 12, "heat_steel", axis=(1, 0, 0), tones=paint.GREEN, lost=0.24, caps=False)
    S.lathe((-0.74, y, z), [(0.33, 0), (0.33, 0.035), (0.29, 0.036), (0.29, 0.06), (0.33, 0.061), (0.33, 0.095)], 12, "heat_steel", axis=(1, 0, 0), tones=None, dens=1.3)
    S.tube([(-0.65, y, z), (0.0, y, z), (0.70, y, z)], [0.265, 0.27, 0.265], 12, "heat_lagging", torn=0.42, caps=False, bump=0.006, solid=True)
    S.lathe((0.70, y, z), [(0.24, 0), (0.24, 0.05), (0.17, 0.12), (0.03, 0.15)], 12, "heat_steel", axis=(1, 0, 0), tones=paint.GREEN, lost=0.24, caps=False)
    for a in np.arange(8) * np.pi / 4:                             # bolts of the flange
        S.box((-0.755, y + 0.29 * np.sin(a), z + 0.29 * np.cos(a)), (0.03, 0.03, 0.03), "heat_steel", tones=None, solid=False, skip="+x")
    S.tube(bent([(0.05, y - 0.2, z + 0.12), (0.05, y - 0.2, z + 0.33), (0.05, -0.05, z + 0.33)], 0.05), 0.022, 6, "heat_steel", caps=False, tones=None)
    S.piece("boots")                                               # they are not always here (#1120): a piece of its own, 0 = between the soles
    boots(S, -0.08, 0, -0.01, 12)
    boots(S, 0.08, 0, 0.01, -8)
    S.piece("exchanger")
    S.box((0.33, y + 0.276, z), (0.26, 0.014, 0.34), "cloth", names="WOOL_DARK CINDER WHITEWASH_DARK", j=0.006, solid=False, decal=lambda c, rgb: mix(rgb, "OXIDE_RED", ((c.v % 0.07) < 0.012) * 0.6))


def bed(S):
    """Pallets, a hand's width of cardboard, a striped mattress, one good blanket tucked in; the coat rolled for a pillow. x 0..2 with the
    head at 2, z 0 = the wall."""
    S.piece("bed")
    r = S.rng
    for i in range(7):
        beam(S, (0.02, 0.105, 0.07 + 0.115 * i), (1.98, 0.105 + r.normal(0, 0.003), 0.07 + 0.115 * i + r.normal(0, 0.006)), (0.02, 0.095), tone=OLD[i % 6], nails=((0.05, 0.116, 0.07 + 0.115 * i), (1.95, 0.116, 0.07 + 0.115 * i)))
    for x in (0.05, 1.0, 1.95):
        S.box((x, 0.048, 0.42), (0.09, 0.094, 0.78), "wood", tone="dark", skip="-y")
    y = 0.117
    for i, (w, d, t) in enumerate(((1.92, 0.80, 0.4), (1.86, 0.78, -0.8), (1.90, 0.76, 0.6))):
        S.box((0.98, y + 0.008 + 0.016 * i, 0.43 + 0.008 * i), (w, 0.014, d), "stuff", names=BOX, rot=(0, t, 0), j=0.004, dens=0.9, damp=0, decal=carton if i == 2 else None, solid=i == 0)
    us, vs = np.linspace(0, 1, 9), np.linspace(0, 1, 5)
    top = lambda u, v: 0.258 + 0.010 * np.sin(8 * u + 3 * v) - 0.022 * np.sin(np.pi * u) * np.sin(np.pi * v) - 0.030 * (v in (0, 1)) - 0.02 * (u in (0, 1))
    S.grid([[(0.06 + 1.84 * u, top(u, v), 0.06 + 0.72 * v) for u in us] for v in vs], "cloth", names="SILICATE_DARK WHITEWASH_DARK PLASTER", weave=0.03, decal=ticking, damp=0)
    S.grid([[(0.06 + 1.84 * u, h, 0.785 + 0.012 * (h < 0.2)) for u in us] for h in (0.235, 0.165)], "cloth", names="SILICATE_DARK WHITEWASH_DARK PLASTER", weave=0.03, decal=ticking, damp=0)
    S.grid([[(0.055 - 0.01 * (h < 0.2), h, 0.06 + 0.725 * v) for v in vs] for h in (0.235, 0.165)], "cloth", names="SILICATE_DARK WHITEWASH_DARK", weave=0.03, damp=0)
    S.solids.append((A(0.98, 0.20, 0.42), np.eye(3), A(0.90, 0.04, 0.34), "bed"))

    def army(c, rgb):
        rgb = mix(rgb, "TAR", ((np.abs(c.u - 0.10) < 0.020) | (np.abs(c.u - 0.16) < 0.008)) * 0.75)
        rgb = mix(rgb, "SOOT", ss(0.60, 0.78, c.n(0.13, 491, 3)) * 0.5)
        patch = c.rect(c.w * 0.62, c.h * 0.50, c.w * 0.62 + 0.17, c.h * 0.50 + 0.15, 0.004)
        rgb = mix(rgb, ramp(c.fine, ["WOOL_DARK", "WALLPAPER_DARK"]), patch * 0.85)
        rim = np.abs(c.rect(c.w * 0.62 - 0.012, c.h * 0.50 - 0.012, c.w * 0.62 + 0.182, c.h * 0.50 + 0.162, 0.004) - patch) > 0.5
        return mix(rgb, "WOOL", rim * ((c.u + c.v) % 0.03 < 0.014) * 0.8)
    g = []
    for v in (0, 0.2, 0.4, 0.6, 0.78, 0.80, 0.9, 1.0):             # folded back square at the pillow, tucked at the foot, hanging in front
        z, yy = (0.055 + 0.75 * v / 0.78, None) if v <= 0.78 else (0.815 + 0.010 * (v > 0.85), 0.262 - 0.62 * (v - 0.78))
        g.append([(0.04 + 1.34 * u, (0.285 + 0.012 * np.sin(6 * u + 4 * v) - 0.012 * np.sin(np.pi * u) + 0.022 * (u > 0.9) if yy is None else yy + 0.008 * np.sin(9 * u)), z + (0.010 * np.sin(12 * u) if yy else 0)) for u in us])
    S.grid(g, "cloth", names="GUARD_OLD_COAT_DARK CINDER LEAD_GREY CONCRETE_DARK", weave=0.05, decal=army, damp=0, dust=0.3)
    S.tube([(1.72, 0.315, 0.13), (1.71, 0.33, 0.28), (1.72, 0.325, 0.50), (1.73, 0.315, 0.68)], [0.062, 0.078, 0.080, 0.060], 9, "cloth", names="GUARD_BOOTS WOOD_DARK MUD WOOD", squash=A(1.3, 0.75, 1), bump=0.008, damp=0,
           decal=lambda c, rgb: mix(rgb, "TAR", (np.abs(((c.u * 9 + c.v * 2) % 1) - 0.5) < 0.05) * 0.7))
    for z in (0.25, 0.55):
        ring_at(S, (1.72, 0.322, z), (0, 0.05, 1), 0.092, 0.016, mat="cloth", names="TAR COAL")


def tin(S, c, r, h, names, open_=False):
    prof = [(r, 0), (r, h)] + ([(r * 0.92, h), (r * 0.90, h * 0.45), (0.003, h * 0.42)] if open_ else [(r * 0.9, h - 0.004), (0.003, h - 0.006)])
    S.lathe(c, prof, 8, "stuff", names=names, caps=False, dens=2.0, damp=0, dust=0.4, decal=lambda c, rgb: mix(rgb, "RUST", ss(0.62, 0.74, c.n(0.04, 5, 2)) * 0.8))


def table(S):
    """A crate by the bed's foot: pot, mug, the tin he had half of, and the lamp, out. x and z 0 = its middle."""
    S.piece("table")
    slat = lambda c, rgb: mix(rgb, "TAR", ((c.v % 0.085) < 0.010) * 0.95) if c.face in ("+x", "-x", "+z", "-z") else mix(rgb, "TAR", ((c.v % 0.09) < 0.007) * 0.9)
    S.box((0, 0.20, 0), (0.42, 0.40, 0.42), "wood", tone="brown", rot=(0, 5, 0), j=0.005, skip="-y", decal=slat, dens=1.3)
    t = 0.402
    S.lathe((-0.10, t, -0.08), [(0.085, 0), (0.095, 0.012), (0.095, 0.115), (0.100, 0.118), (0.090, 0.116), (0.086, 0.05), (0.004, 0.045)], 10, "enamel", caps=False, dens=2.0, damp=0,
            decal=lambda c, rgb: mix(rgb, "SOOT", ss(0.10, 0.02, c.P[..., 1] - t + 0.05 * (c.n(0.03, 7) - 0.5)) * 0.95))
    for s in (-1, 1):
        iron(S, [(-0.10 + s * 0.095, t + 0.095, -0.10), (-0.10 + s * 0.120, t + 0.095, -0.08), (-0.10 + s * 0.095, t + 0.095, -0.06)], 0.005, 3)
    tin(S, (0.02, t, 0.13), 0.040, 0.055, "LEAD_GREY ALUMINIUM SILICATE_LIGHT", True)
    iron(S, [(0.02, t + 0.03, 0.13), (0.06, t + 0.12, 0.17)], 0.004, 3, tones=["LEAD_GREY", "ALUMINIUM"])        # the spoon still in it
    S.lathe((-0.13, t, 0.12), [(0.036, 0), (0.040, 0.004), (0.041, 0.08), (0.037, 0.08), (0.035, 0.03), (0.004, 0.028)], 8, "enamel", caps=False, dens=2.4, damp=0)
    iron(S, [(-0.170, t + 0.066, 0.12), (-0.197, t + 0.055, 0.12), (-0.170, t + 0.022, 0.12)], 0.005, 4)
    x, z = 0.13, -0.06                                             # the lamp: soot on the glass, no flame
    S.lathe((x, t, z), [(0.062, 0), (0.064, 0.012), (0.030, 0.026), (0.028, 0.034), (0.060, 0.048), (0.066, 0.075), (0.050, 0.102), (0.026, 0.112), (0.030, 0.128), (0.034, 0.136)], 9, "metal", paint=("GUARD_BRASS", "WALLPAPER_DARK"), amount=0.35, dens=1.9, damp=0, caps=False)
    S.lathe((x, t + 0.134, z), [(0.030, 0), (0.043, 0.030), (0.040, 0.060), (0.026, 0.095), (0.022, 0.165), (0.020, 0.166), (0.002, 0.150)], 9, "stuff", caps=False, names="CINDER GLASS_DIRTY ETERNIT_DARK", dens=2.0, damp=0,
            decal=lambda c, rgb: mix(rgb, "SOOT", ss(0.55, 0.15, c.v / c.h + 0.4 * (c.n(0.03, 9) - 0.5)) * 0.9))


def bench(S):
    """A door on two crates: the workshop and the till. The scale, the knife, pliers, cable ends half stripped; tools on nails; the
    tally in chalk. x -1..1 along the wall, z 0 = the wall."""
    S.piece("bench")
    r = S.rng
    t = 0.76
    for x, p in ((-0.68, None), (0.70, ("PAINT_GREEN_FADED", "OIL_GREEN_DARK"))):
        S.box((x, 0.355, 0.30), (0.44, 0.71, 0.46), "wood", tone="brown" if p else "grey", paint=p, peel=0.6, j=0.006, skip="-y", rot=(0, 3 * np.sign(x), 0), dens=1.0,
              decal=lambda c, rgb: mix(rgb, "TAR", (((c.v % 0.142) < 0.010) | (np.abs(c.u - 0.05) < 0.003)) * 0.95))

    def flat_door(c, rgb):                                         # lying down: its panels, the lock's hole, cuts and burns of the work
        if c.face != "+y":
            return rgb
        u, v = c.u / c.w, c.v / c.h
        for a, b in ((0.07, 0.42), (0.50, 0.93)):
            inside = (u > a) & (u < b) & (v > 0.20) & (v < 0.80)
            rim = inside & ~((u > a + 0.018) & (u < b - 0.018) & (v > 0.26) & (v < 0.74))
            rgb = mix(rgb, "TAR", rim * 0.6)
        rgb = mix(rgb, "COAL", c.disc(c.w * 0.46, c.h * 0.90, 0.016))
        rgb = mix(rgb, "WOOD_DARK", ss(0.62, 0.45, np.hypot((u - 0.45) * 2.2, v - 0.75) + 0.4 * (c.n(0.12, 5, 3) - 0.5)) * 0.65)
        q = np.random.default_rng(12)
        cuts = [[(q.uniform(0.6, 1.2), q.uniform(0.28, 0.55)) for _ in range(2)] for _ in range(12)]
        return mix(rgb, "STRAW", c.strokes(cuts, 0.005) * 0.55)
    S.box((0, t - 0.022, 0.305), (1.98, 0.042, 0.60), "wood", tone="varnish", paint=("WHITEWASH_LIGHT", "WHITEWASH_DARK"), peel=0.68, j=0.004, decal=flat_door, dens=1.25, damp=0)

    # the balance: two pans on a beam, brass gone dull, and its row of weights
    x, z = -0.55, 0.27
    S.box((x, t + 0.016, z), (0.42, 0.032, 0.17), "wood", tone="dark", skip="-y", dens=1.6, damp=0)
    S.tube([(x, t + 0.03, z), (x, t + 0.24, z)], [0.020, 0.010], 6, "metal", paint=("GUARD_BRASS", "WALLPAPER_DARK"), amount=0.3, dens=1.8, damp=0)
    S.box((x, t + 0.235, z), (0.40, 0.018, 0.012), "heat_steel", rot=(0, 0, 4), tones=paint.GREY, dens=1.8, damp=0)
    for s in (-1, 1):
        e = A(x + s * 0.19, t + 0.235 + s * 0.013, z)
        for k in (0.4, 2.5, 4.6):
            iron(S, [e, e + A(0.075 * np.cos(k), -0.15, 0.075 * np.sin(k))], 0.0022, 3, dens=1)
        S.lathe(e + A(0, -0.168, 0), [(0.02, 0), (0.070, 0.006), (0.085, 0.022), (0.078, 0.020), (0.004, 0.010)], 10, "metal", caps=False, paint=("GUARD_BRASS", "WALLPAPER_DARK"), amount=0.35, dens=1.8, damp=0, solid=False)
    for i, q in enumerate((0.026, 0.021, 0.017, 0.013)):
        S.lathe((x + 0.29 + 0.062 * i, t, z + 0.02), [(q, 0), (q, q * 2.0), (q * 0.45, q * 2.3), (q * 0.6, q * 2.9), (0.002, q * 3)], 7, "heat_steel", caps=False, tones=paint.GREY, lost=0.1, dens=2.2, damp=0)
    for i in range(6):                                             # stripped ends on the left pan
        a = r.uniform(0, 3)
        S.tube([(x - 0.19 - 0.05 * np.cos(a), t + 0.075, z - 0.05 * np.sin(a)), (x - 0.19 + 0.05 * np.cos(a), t + 0.083, z + 0.05 * np.sin(a))], 0.0055, 3, "stuff", names=COPPER, bias=0.7, dens=2, caps=False, damp=0, solid=False)

    # knife, pliers, the cable he was at, the black skins in a tin, the bright ends in a box
    S.frame((0.06, t + 0.006, 0.42), (0, 25, 0))
    S.box((0, 0.006, 0), (0.12, 0.018, 0.026), "wood", tone="dark", dens=2.2, damp=0)
    S.box((0.125, 0.004, 0), (0.13, 0.004, 0.022), "heat_steel", tones=["LEAD_GREY", "FENCE_GREY", "ALUMINIUM"], lost=0.05, dens=2.2, damp=0)
    S.frame((0.30, t + 0.008, 0.44), (0, -35, 0))
    for s in (-1, 1):
        S.tube([(0.075, 0, s * 0.004), (0.02, 0, -s * 0.012), (-0.05, 0, -s * 0.030), (-0.12, 0, -s * 0.020)], [0.009, 0.012, 0.009, 0.007], 5, "stuff" if s > 0 else "heat_steel", dens=2, damp=0, **(dict(names="BRICK_SOOT OXIDE_RED BRICK_RED") if s > 0 else dict(tones=None)))
    S.frame()
    for i in range(5):
        z0 = 0.20 + 0.026 * i
        S.tube([(0.02 + 0.02 * i, t + 0.012, z0), (0.22, t + 0.014, z0 + 0.012 * np.sin(i)), (0.42 - 0.03 * i, t + 0.012, z0 + 0.01)], 0.011, 5, "stuff", names=RUBBER, dens=1.6, damp=0, caps=False)
        S.tube([(0.42 - 0.03 * i, t + 0.012, z0 + 0.01), (0.50 - 0.03 * i, t + 0.013, z0 + 0.014)], 0.0065, 4, "stuff", names=COPPER, bias=0.75, dens=2, damp=0)
    S.box((0.78, t + 0.045, 0.24), (0.26, 0.09, 0.20), "stuff", names=BOX, rot=(0, -7, 0), j=0.004, skip="-y+y", dens=1.5, damp=0, decal=carton)
    S.grid([[(0.67 + 0.22 * k / 4, t + 0.065 + 0.018 * np.sin(3 * k + 2 * i), 0.155 + 0.17 * i / 3) for k in range(5)] for i in range(4)], "stuff", names=COPPER, cell=0.02, k=0.9, big=0.9, bias=0.55, dens=1.8, damp=0, dirt=0.4)
    tin(S, (0.60, t, 0.50), 0.05, 0.11, "OIL_GREEN_DARK MOSS PAINT_GREEN_FADED", True)

    # above: a board with the tools hung in order of size, and a painted outline where one is missing
    S.box((0.10, 1.40, 0.016), (1.30, 0.40, 0.022), "wood", tone="grey", paint=("WHITEWASH_DARK", "SILICATE_DARK"), peel=0.30, skip="-z", dens=1.1, damp=0,
          decal=on_face("+z", lambda c, rgb: mix(mix(rgb, "TAR", (np.abs(c.v - 0.20) < 0.004) * 0.9), "TAR", c.strokes([[(1.12, 0.10), (1.12, 0.30), (1.16, 0.30), (1.16, 0.10), (1.20, 0.06), (1.08, 0.06), (1.12, 0.10)]], 0.008) * 0.8)))
    for i, L in enumerate((0.34, 0.29, 0.25, 0.21, 0.17)):         # spanners
        x = -0.44 + 0.105 * i
        S.box((x, 1.54 - L / 2, 0.036), (0.020, L, 0.008), "heat_steel", rot=(0, 0, r.normal(0, 1.5)), tones=None, dens=2)
        for y in (1.54, 1.54 - L):
            ring_at(S, (x, y, 0.036), (0, 0, 1), 0.024, 0.012, n=6, dens=2)
    x = 0.20                                                       # hammer, hacksaw
    S.tube([(x, 1.27, 0.045), (x + 0.004, 1.55, 0.045)], 0.012, 5, "wood", tone="brown", dens=1.8)
    S.box((x + 0.004, 1.545, 0.045), (0.12, 0.034, 0.034), "heat_steel", tones=None, dens=2)
    iron(S, [(0.34, 1.37, 0.04), (0.34, 1.52, 0.04), (0.60, 1.52, 0.04), (0.60, 1.37, 0.04)], 0.007, 4, tones=paint.OXIDE)
    S.box((0.47, 1.372, 0.04), (0.27, 0.014, 0.003), "heat_steel", tones=paint.GREY, solid=False, dens=2)
    S.tube([(0.345, 1.36, 0.04), (0.335, 1.26, 0.04)], [0.013, 0.016], 5, "wood", tone="dark", dens=1.8)
    # the tally: chalk straight on the concrete, over the board
    # one full row; the row under it grows by a stroke a day (depot_node_traces.py, tally_1..5, first group at x -0.90, y 1.665)
    S.quad((-0.95, 2.02, 0.022), (-0.05, 2.02, 0.022), (-0.05, 1.835, 0.022), (-0.95, 1.835, 0.022), "stuff", layer="cut", names="WHITEWASH_LIGHT", dens=1.3, damp=0, dust=0, dirt=0.2, hard="",
           decal=lambda c, rgb: (rgb, (own.tally(c, rgb * 0, 0.05, 0.03, (20,)).max(-1) > 0.33).astype(float)))


def shelf(S):
    """Sorted scrap on planks along the north wall: every kind has its place. x -0.95..0.95, z 0 = the wall. All of it is tied down."""
    S.piece("shelf")
    r = S.rng
    for x in (-0.92, 0.0, 0.92):
        beam(S, (x, 0, 0.36), (x + r.normal(0, 0.006), 1.62, 0.355), (0.045, 0.045), tone="dark", nails=())
        beam(S, (x, 0, 0.03), (x, 1.62, 0.03), (0.045, 0.045), tone="dark", nails=())
    for y, p in ((0.30, None), (0.82, ("OXIDE_RED", "BRICK_SOOT")), (1.34, None)):
        for z in (0.10, 0.285):
            beam(S, (-0.95, y + r.normal(0, 0.004), z), (0.95, y + r.normal(0, 0.006), z), (0.028, 0.175), tone=OLD[int(r.integers(6))], paint=p, peel=0.6, nails=((-0.92, y + 0.015, z), (0.92, y + 0.015, z)), damp=0)
    coil = lambda c, R, n, th, names, tilt=0: [S.tube([(c[0] + R * (1 + 0.05 * np.sin(3 * i)) * np.cos(a), c[1] + th * (1 + 1.8 * i) + 0.01 * np.sin(a + i), c[2] + R * 0.62 * np.sin(a)) for a in np.arange(9) * 2 * np.pi / 9], th, 4, "stuff", closed=True, names=names, dens=1.3, damp=0) for i in range(n)]
    coil((-0.62, 0.315, 0.19), 0.20, 4, 0.019, "COAL SOOT TAR CINDER")                             # burnt cable
    coil((-0.12, 0.315, 0.19), 0.15, 3, 0.013, RUBBER)
    for i in range(4):                                             # motors, biggest first
        q = 0.092 - 0.012 * i
        x = 0.25 + 0.20 * i
        S.lathe((x, 0.318 + q, 0.05), [(q * 0.6, 0), (q, 0.03), (q, 0.20), (q * 0.6, 0.24)], 8, "heat_steel", axis=(0, 0, 1), tones=(paint.GREEN, paint.GREY, None, paint.BLUE)[i], lost=0.2, dens=1.4, damp=0,
                decal=lambda c, rgb: mix(rgb, "TAR", ((c.u % 0.035) < 0.010) * 0.6) if c.face == "skin" else rgb)
        iron(S, [(x, 0.318 + q, 0.28), (x, 0.318 + q, 0.34)], 0.011, 5, tones=paint.GREY, caps=True)
    y = 0.836
    for i, (names, w) in enumerate(((COPPER, 0.30), ("LEAD_GREY ALUMINIUM SILICATE_LIGHT", 0.32), ("WALLPAPER_DARK VARNISH_LIGHT GUARD_BRASS", 0.24), ("GUARD_BOOTS RUST OXIDE_RED", 0.34))):
        x = -0.72 + 0.46 * i                                       # crates: copper, aluminium, brass, iron
        S.box((x, y + 0.085, 0.19), (w, 0.17, 0.27), "wood", tone=("brown", "grey", "dark", "brown")[i], rot=(0, r.normal(0, 2.5), 0), j=0.004, skip="-y+y", dens=1.3, damp=0, decal=lambda c, rgb: mix(rgb, "TAR", (np.abs(c.v - 0.085) < 0.005) * 0.95))
        S.grid([[(x - w / 2 + 0.01 + (w - 0.02) * k / 4, y + 0.135 + 0.022 * np.sin(4 * k + 3 * j + i) + 0.025 * (0 < k < 4) * (0 < j < 3), 0.06 + 0.26 * j / 3) for k in range(5)] for j in range(4)], "stuff", names=names, cell=0.025, k=1.0, big=1.0, dens=1.5, damp=0, dirt=0.5)
    y = 1.356
    for i, x in enumerate((-0.84, -0.73, -0.63, -0.52)):
        jar(S, (x, y, 0.17 + 0.03 * (i % 2)), 2 + i % 3, dens=1.5)
    for i, x in enumerate((-0.30, -0.18, -0.05)):
        tin(S, (x, y, 0.18), 0.050, 0.10 + 0.02 * (i % 2), ("OXIDE_RED BRICK_RED RUST", "LEAD_GREY SILICATE_DARK FENCE_GREY", "OIL_GREEN_DARK LOCO_GREEN MOSS")[i], i == 1)
    for i in range(5):                                             # bus bars tied in a bundle
        S.box((0.50, y + 0.012 + 0.012 * i, 0.19 + r.normal(0, 0.008)), (0.72 - 0.03 * i, 0.010, 0.05), "heat_steel", tones=["LEAD_GREY", "SILICATE_DARK", "ALUMINIUM"], lost=0.08, dens=1.4, damp=0)
    for x in (0.28, 0.72):
        ring_at(S, (x, y + 0.036, 0.19), (1, 0, 0), 0.048, 0.016, mat="cloth", names="WOOD_DARK WOOD", n=6)
    S.tube([(-0.95, 1.12, 0.385), (0.0, 1.06, 0.395), (0.95, 1.12, 0.385)], 0.006, 4, "cloth", names="WOOD WOOL_DARK DIRT", solid=False)
    S.tube([(-0.95, 0.62, 0.385), (0.0, 0.57, 0.395), (0.95, 0.62, 0.385)], 0.006, 4, "cloth", names="WOOD WOOL_DARK DIRT", solid=False)


def mat(S):
    """Cardboard laid on the swept floor where he puts his feet down in the morning. x, z 0 = its middle."""
    S.piece("mat")

    def worn(c, rgb):
        rgb = carton(c, rgb) if c.face == "+y" else rgb
        rgb = mix(rgb, "MUD", ss(0.62, 0.1, np.hypot(c.u / c.w - 0.5, c.v / c.h - 0.5)) * 0.35)
        return mix(rgb, "TAR", ((np.abs(c.u - c.w * 0.33) < 0.004) | (np.abs(c.u - c.w * 0.67) < 0.004)) * 0.6)
    S.box((0, 0.018, 0), (1.25, 0.010, 0.62), "stuff", names=BOX, big=0.25, k=0.2, bias=0.72, rot=(0, 4, 0), j=0.006, skip="-y", decal=worn, dens=1.0, damp=0, dirt=0.25, dust=0.3)
    S.box((-0.36, 0.027, 0.12), (0.62, 0.010, 0.50), "stuff", names=BOX, big=0.25, k=0.2, bias=0.72, rot=(0, -9, 0), j=0.006, skip="-y", decal=worn, dens=1.0, damp=0, dirt=0.25, dust=0.3)


def cellar(S):
    for f in (lining, down_pipes, exchanger, bed, table, bench, shelf, mat):
        f(S)
