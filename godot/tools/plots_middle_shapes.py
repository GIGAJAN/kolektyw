"""What fills the middle of the allotment garden (#949): broken fences, bean tripods, cabbage stumps, a barrow, a bench, window frames, a
toppled scarecrow, bricks, tyres, a whitewashed trunk, tall dry grass. Paint, boards and wire are those of plots_site_shapes.py (#828).

Every piece is built round its own 0, 0 (the ground is y = 0); data/plots/site.json says where it stands.
"""
import numpy as np
from cellar_props_kit import A, mix, ramp, ss
from cellar_props_shapes import beam
from plots_shapes import BLUE, GREEN, GREYP, OLD, broken_concrete, rust_run, split
from plots_site_shapes import WIRE, vine, wire_paint

WHITE = ("WHITEWASH_LIGHT", "WHITEWASH_DARK")
SACK = "SOOT MUD WOOD_DARK DIRT WOOL_DARK WHITEWASH_DARK"


def ragged(c, rgb, holes=0.80, hem=0.30, own=0):
    """Cloth or foil torn along its lower edge, with holes."""
    low = c.v < c.h - 0.03 - hem * c.n((0.08, 9, 0.08), 301 + own)
    return mix(rgb, "MUD", ss(0.45, 0.8, c.n(0.16, 302 + own, 3)) * 0.55), (low & (c.n(0.08, 303 + own, 2) < holes)).astype(float)


def pales(S, L, n, gone, snapped, paint, rails=(0.32, 0.98)):
    """One section of a paling fence standing in the frame it is given: two rails, uneven pales, some snapped, some gone."""
    r = S.rng
    for y in rails:
        beam(S, (-L / 2 - 0.06, y + r.normal(0, 0.02), 0.03), (L / 2 + 0.05, y + r.normal(0, 0.04), 0.03), (0.035, 0.065), tone="dark", j=0.004)
    for i in range(n):
        if i in gone:
            continue
        x = -L / 2 + L * (i + 0.5) / n + r.normal(0, 0.012)
        h = r.uniform(0.35, 0.8) if i in snapped else 1.32 + r.normal(0, 0.05)
        own = dict(paint=paint, peel=r.uniform(0.45, 0.75)) if r.random() < 0.7 else {}
        beam(S, (x, r.uniform(-0.02, 0.05), 0), (x + r.normal(0, 0.03), h, r.normal(0, 0.012)), (0.018, r.uniform(0.075, 0.105)), tone=OLD[r.integers(6)], nails=(), j=0.004, back=0.6, backs="-z", **own)


def wrecks(S, cfg):
    """The long and the thin: fences, the barrow, the bench, the roll of wire, the scarecrow, window frames, foil."""
    r = S.rng
    # three sections of paling: one flat in the mud, one leaning on its posts, one broken in the middle
    S.piece("palea")
    S.frame((0, 0.07, 0.62), (-87, 3, 1.5))
    pales(S, 2.5, 15, (4, 11), (7, 12), GREEN)
    S.frame()
    beam(S, (1.18, -0.05, 0.60), (1.30, 0.52, 0.66), (0.08, 0.09), tone="dark", j=0.008)
    S.piece("paleb")
    S.frame((0, 0, 0), (-24, 0, 2.5))
    pales(S, 2.4, 14, (3, 9), (10,), BLUE)
    S.frame()
    for x, z, h in ((-1.16, 0.02, 1.22), (1.14, 0.06, 0.66)):
        beam(S, (x, -0.05, z), (x + r.normal(0, 0.04), h, z - 0.34 * h), (0.085, 0.09), tone="dark", j=0.008)
    S.piece("palec")
    S.frame((-0.55, 0, 0), (7, 4, -6))
    pales(S, 1.25, 8, (2,), (6,), WHITE)
    S.frame((0.72, 0.10, 0.34), (-66, -14, 4))
    pales(S, 1.15, 7, (5,), (0, 1), WHITE)
    S.frame()
    beam(S, (-1.18, -0.05, 0.05), (-1.27, 1.30, 0.12), (0.09, 0.09), tone="dark", j=0.008)

    # the barrow: over on its side, one handle in the air, the tub rusted through
    S.piece("barrow")
    S.frame((0, 0.36, 0), (0, 0, 66))
    rust = dict(paint=GREEN, amount=0.88)

    def tub(c, rgb):
        rgb = mix(rgb, "COAL", ss(0.60, 0.72, c.n(0.11, 311, 3)) * 0.6)
        return rgb, (c.n(0.10, 312, 3) + 0.10 * ss(0.10, 0.0, c.edge) < 0.71).astype(float)
    top, low = [(-0.30, 0.42), (0.30, 0.42), (0.36, -0.46), (-0.36, -0.46)], [(-0.19, 0.24), (0.19, 0.24), (0.21, -0.30), (-0.21, -0.30)]
    for i in range(4):
        a, b, c, d = top[i], top[(i + 1) % 4], low[(i + 1) % 4], low[i]
        S.grid([[A(p[0] + (q[0] - p[0]) * k / 3, y, p[1] + (q[1] - p[1]) * k / 3) + r.normal(0, 0.008, 3) for k in range(4)] for p, q, y in ((a, b, 0.27), ((A(*a) + A(*d)) / 2, (A(*b) + A(*c)) / 2, 0.14), (d, c, 0.0))], "metal", layer="cut", decal=tub, dirt=0.6, **rust)
    S.grid([[(-0.2 + 0.4 * k / 2, 0.0 + r.normal(0, 0.006), 0.25 - 0.55 * i / 2) for k in range(3)] for i in range(3)], "metal", layer="cut", decal=tub, dirt=0.6, **rust)
    S.tube([(x, 0.275, z) for x, z in top], 0.012, 4, "metal", closed=True, **rust)
    for s in (-1, 1):
        S.tube([(s * 0.05, -0.10, 0.62), (s * 0.20, -0.03, 0.22), (s * 0.24, -0.02, -0.40), (s * 0.29, 0.20, -0.95 - 0.06 * s)], 0.016, 5, "metal", **rust)
        S.tube([(s * 0.22, -0.02, -0.28), (s * 0.25, -0.27, -0.34 + 0.1 * (s > 0))], 0.014, 4, "metal", **rust)
    wheel = [(0, -0.10 + 0.17 * np.cos(a), 0.62 + 0.17 * np.sin(a)) for a in np.linspace(0, 2 * np.pi, 11)[:-1]]
    S.tube(wheel, 0.032, 5, "stuff", closed=True, names="COAL TAR CINDER")
    for a in (0.3, 1.35, 2.4):
        q = A(0, 0.15 * np.cos(a), 0.15 * np.sin(a))
        S.tube([A(0, -0.10, 0.62) - q, A(0, -0.10, 0.62) + q], 0.009, 3, "metal", caps=False)

    # the bench by the well: two logs and a board, one log has rolled over
    S.piece("bench")
    S.frame()
    S.tube([(-0.55, -0.04, 0.02), (-0.56, 0.36, 0)], [0.14, 0.125], 8, "bark", bump=0.010, capmat=("wood", dict(tone="grey")))
    S.tube([(0.52, 0.11, -0.24), (0.66, 0.12, 0.20)], [0.12, 0.13], 8, "bark", bump=0.010, capmat=("wood", dict(tone="brown")))
    beam(S, (-0.86, 0.405, -0.09), (0.86, 0.250, -0.05), (0.040, 0.15), tone="grey", paint=GREEN, peel=0.72, j=0.006)
    beam(S, (-0.80, 0.400, 0.075), (0.30, 0.300, 0.10), (0.038, 0.14), tone="old", j=0.006)

    # a roll of wire mesh, let go and sprung open
    S.piece("roll")
    ang = np.linspace(0, 2 * np.pi * 2.35, 26)
    S.grid([[(-0.62 + 1.24 * k / 5 + 0.05 * np.sin(a * 0.4), 0.29 + (0.13 + 0.011 * a) * np.sin(a) * (0.93 + 0.07 * np.cos(k)), (0.13 + 0.011 * a) * np.cos(a) + 0.03 * np.sin(k * 1.3)) for k in range(6)] for a in ang],
           "metal", paint=("CONCRETE", "LEAD_GREY"), amount=0.62, decal=wire_paint(None, 77), **dict(WIRE, dens=1.0))
    S.tube([(0.10, 0.02, 0.33), (0.12, 0.30, 0.42), (0.11, 0.58, 0.20), (0.10, 0.55, -0.20)], 0.007, 3, "metal", caps=False, amount=0.8)

    # the scarecrow: the pole has gone at the foot, one arm still props him up; a coat, a sack for a head
    S.piece("scarecrow")
    S.frame((0, 0.02, 0.45), (-58, 0, 7))
    beam(S, (0, -0.10, 0), (0.02, 1.62, 0), (0.045, 0.05), tone="grey")
    beam(S, (-0.70, 1.30, 0.02), (0.66, 1.18, 0.03), (0.035, 0.045), tone="old")
    coat = dict(layer="cut", names="GUARD_BOOTS SOOT CINDER WOOD_DARK DIRT", dens=0.95, dirt=0.6)
    for s, zz in ((1, 0.09), (-1, -0.05)):
        S.grid([[(-0.27 + 0.54 * k / 5 * (1 + 0.10 * i), 1.30 - 0.03 * abs(k - 2.5) - 0.15 * i, zz + 0.035 * np.sin(2.2 * k + i) * (0.4 + i / 5)) for k in range(6)] for i in range(6)], "cloth", decal=lambda c, rgb, s=s: ragged(c, rgb, 0.82, 0.24, s + 1), **coat)
    for s, x1, y1 in ((-1, -0.64, 1.30), (1, 0.60, 1.20)):
        S.grid([[(x1 * k / 4, 1.31 + (y1 - 1.25) * k / 4 - i * (0.17 + 0.03 * np.sin(k * 2)), 0.055 - 0.04 * abs(i - 1)) for k in range(5)] for i in range(3)], "cloth", decal=lambda c, rgb, s=s: ragged(c, rgb, 0.84, 0.10, s + 5), **coat)

    def face(c, rgb):
        rgb = mix(rgb, "SOOT", ss(0.55, 0.75, c.n(0.07, 321, 2)) * 0.6)
        return mix(rgb, "COAL", (c.v > c.h * 0.40) * (np.abs(np.sin(c.u * 26)) < 0.22) * (c.v < c.h * 0.47) * 0.8)
    S.lathe((0.02, 1.34, 0.02), [(0.055, 0), (0.115, 0.08), (0.125, 0.17), (0.095, 0.26), (0.02, 0.31)], 8, "cloth", names=SACK, bump=0.014, decal=face)
    S.tube([(0.07 * np.cos(a), 1.36 + 0.01 * np.sin(3 * a), 0.02 + 0.07 * np.sin(a)) for a in np.linspace(0, 6.28, 8)[:-1]], 0.010, 3, "stuff", closed=True, names="WOOL_DARK WOOD")

    # window frames, stacked and slid: whitewashed, a few panes left
    S.piece("frames")
    def pane(c, rgb):
        crack = c.strokes([[(0, c.h * 0.3), (c.w * 0.5, c.h * 0.45), (c.w, c.h * 0.2)], [(c.w * 0.5, c.h * 0.45), (c.w * 0.35, c.h)]], 0.008)
        gone = c.poly([(c.w * 0.5, c.h * 0.45), (c.w, c.h * 0.2), (c.w, c.h), (c.w * 0.35, c.h)]) if c.seed % 3 else 0
        return mix(rgb, "SILICATE", crack * 0.8), 1.0 - np.maximum(gone * np.ones_like(c.u), 0)

    def sash(at, rot, w, h, glass):
        S.frame(at, rot)
        o = dict(paint=WHITE, peel=0.62, tone="grey", j=0.003, back=0.5, backs="-z")
        for a, b in (((-w / 2, 0, 0), (-w / 2, h, 0)), ((w / 2, 0, 0), (w / 2, h, 0)), ((-w / 2, 0.02, 0), (w / 2, 0.02, 0)), ((-w / 2, h - 0.02, 0), (w / 2, h - 0.02, 0)), ((0.03, 0, 0), (0.03, h, 0)), ((-w / 2, h * 0.64, 0), (0.03, h * 0.64, 0))):
            beam(S, a, b, (0.042, 0.055), **o)
        for x0, x1, y0, y1 in glass:
            S.quad((x0 * w, y1 * h, 0), (x1 * w, y1 * h, 0), (x1 * w, y0 * h, 0), (x0 * w, y0 * h, 0), "stuff", hard="", layer="cut", names="CAB_GLASS GLASS_DIRTY ETERNIT_DARK", dens=0.7, big=0.8, decal=pane)
    sash((0, 0.05, 0.55), (-88, 4, 0), 0.95, 1.25, ((0.02, 0.48, 0.02, 0.98),))
    sash((0.10, 0.11, 0.48), (-86, -9, 0), 0.92, 1.20, ((-0.48, 0.02, 0.02, 0.62),))
    sash((-0.05, 0.17, 0.50), (-85, 13, 0), 0.95, 1.25, ())
    sash((0.16, 0.02, 0.72), (-33, 7, 5), 0.90, 1.15, ((-0.48, 0.02, 0.66, 0.96), (0.02, 0.48, 0.04, 0.96)))
    S.frame()

    # a sheet of old greenhouse foil, caught on the laths and trailing in the mud: pale, it catches the moon
    S.piece("foil")
    line = [(-0.10, 1.80), (0.55, 1.62), (1.10, 1.22), (1.27, 0.66), (1.34, 0.16), (1.75, 0.04), (2.25, 0.03)]

    def foil(c, rgb):
        fold = c.n((0.06, 0.5, 0.06), 331, 2)
        rgb = ramp(0.30 + 0.85 * (fold - 0.3) + 0.2 * (c.fine - 0.5), "ETERNIT_DARK TILE_GREEN_GREY ETERNIT_LIGHT CONCRETE_LIGHT WHITEWASH_LIGHT".split())
        rgb = mix(rgb, "MUD", ss(0.52, 0.80, c.n(0.22, 332, 3) + 0.25 * ss(0.4, 0.0, c.P[..., 1])) * 0.75)
        tear = c.n((0.12, 0.7, 0.12), 333, 3) + 0.22 * c.v / c.h
        return rgb, ((tear < 0.74) & (np.minimum(c.u, c.w - c.u) > 0.12 * c.n(0.12, 334, 2))).astype(float)
    S.grid([[(x + 0.05 * np.sin(1.3 * k + i), max(y + 0.05 * np.sin(1.9 * k + 0.8 * i) * (y > 0.1), 0.02), -0.62 + 1.25 * k / 6 * (1 - 0.05 * i) + 0.03 * np.sin(i * 2)) for k in range(7)] for i, (x, y) in enumerate(line)],
           "stuff", layer="cut", names="TILE_GREEN_GREY", dens=0.85, decal=foil, dirt=0.4, damp=0.3)


def heaps(S, cfg):
    """The low and the heavy: bricks, rubble, tyres, the stump and the trunk that lay on it."""
    r = S.rng
    S.piece("bricks")                                          # the corner of a neat stack, the rest slid off
    for lay in range(4):
        for i in range(4 - (lay > 1) - (lay > 2)):
            for k in range(2):
                if lay == 3 and k:
                    continue
                pale = r.random() < 0.3
                S.box((-0.42 + 0.265 * i + 0.1 * (lay % 2) + r.normal(0, 0.012), 0.055 + 0.118 * lay, -0.16 + 0.14 * k + r.normal(0, 0.01)), (0.25, 0.115, 0.12), "concrete" if pale else "brick", rot=(0, r.normal(0, 4), 0), j=0.007, skip="-y", dens=0.8, back=0.6, backs="-x+x")
    for i in range(9):
        S.box((r.uniform(0.0, 0.85), 0.045 + 0.05 * (i % 3 == 0), r.uniform(-0.1, 0.62)), (0.25 * (0.55 if i % 4 == 1 else 1), 0.115, 0.12), "brick", rot=(r.normal(0, 9), r.uniform(0, 180), r.normal(0, 9)), j=0.009, dens=0.8, skip="-y")

    S.piece("rubble")                                          # broken whitewashed plaster and concrete: pale lumps
    for i in range(15):
        q = r.uniform(0.09, 0.30) * (1.25 if i < 4 else 1)
        a, d = r.uniform(0, 2 * np.pi), abs(r.normal(0, 0.30)) + 0.05 * i / 15
        S.box((d * np.cos(a) * 1.3, 0.03 + 0.12 * max(0, 0.5 - d) + 0.2 * q, d * np.sin(a)), (q, q * r.uniform(0.4, 0.7), q * r.uniform(0.6, 1.0)), "concrete", rot=(r.normal(0, 16), r.uniform(0, 180), r.normal(0, 16)), j=q * 0.16, skip="-y",
              gain=1.15 if i % 3 else 0.8, dirt=0.5, damp=0.5, decal=lambda c, rgb: mix(rgb, ramp(c.fine, ["WHITEWASH_DARK", "WHITEWASH_LIGHT"]), ss(0.42, 0.55, c.n(0.10, 341, 2)) * 0.75))
    beam(S, (-0.5, 0.05, 0.25), (0.35, 0.22, -0.1), (0.02, 0.09), tone="grey", j=0.006)
    S.tube([(0.1, 0.05, 0.1), (0.35, 0.30, 0.15), (0.62, 0.33, 0.35)], 0.009, 3, "metal", caps=False)

    def tyre(y, white, tilt=(0, 0, 0), at=(0, 0)):
        S.frame((at[0], y, at[1]), tilt)

        def tread(c, rgb):
            rgb = rgb * (1 - 0.4 * (np.sin(c.u * 70) > 0.3) * (np.abs(c.v - c.h * 0.46) < 0.09))[..., None]
            if white:                                          # painted by hand once, for the flowers
                rgb = mix(rgb, ramp(c.fine, ["WHITEWASH_DARK", "WHITEWASH_LIGHT"]), (c.n(0.09, 351, 3) + 0.25 * ss(0.15, 0.0, c.v) < 0.56) * 0.92)
            return mix(rgb, "MUD", ss(0.5, 0.75, c.n(0.12, 352, 2)) * 0.7)
        S.lathe((0, 0, 0), [(0.27, 0.0), (0.33, 0.03), (0.345, 0.09), (0.33, 0.15), (0.27, 0.185), (0.205, 0.17), (0.20, 0.10)], 12, "stuff", caps=False, names="COAL TAR FELT_GREY", bump=0.006, decal=tread, dirt=0.6)
        S.lathe((0, 0.09, 0), [(0.21, 0.0), (0.205, 0.045)], 10, "stuff", names="COAL GUARD_BOOTS MUD", capmat=("stuff", dict(names="COAL GUARD_BOOTS MUD WOOD_DARK", dust=0)))
        S.frame()

    def stalk(n, y, spread):
        for i in range(n):
            a = r.uniform(0, 6.28)
            p = A(np.cos(a), 0, np.sin(a)) * spread * r.random() + A(0, y, 0)
            S.tube([p, p + A(r.normal(0, 0.05), 0.16, r.normal(0, 0.05)), p + A(r.normal(0, 0.14), r.uniform(0.22, 0.42), r.normal(0, 0.14))], [0.010, 0.008, 0.005], 3, "wood", tone=("brown", "grey")[i % 2], caps=False, dens=0.6)
    S.piece("tyrea")
    tyre(0, True, (2, 0, -3))
    stalk(6, 0.12, 0.13)
    S.piece("tyreb")
    tyre(0, False)
    tyre(0.17, True, (5, 40, 6), (0.07, -0.05))
    stalk(4, 0.28, 0.12)

    S.piece("stump")
    S.tube([(0, -0.06, 0), (0.01, 0.06, 0), (0.0, 0.34, 0.01)], [0.32, 0.22, 0.19], 9, "bark", bump=0.022, dead=0.7, capmat=("wood", dict(tone="grey")))
    for i in range(4):                                         # where it tore instead of being sawn
        S.box((-0.11 + 0.03 * i, 0.40, 0.09 - 0.05 * i), (0.045, r.uniform(0.12, 0.24), 0.03), "wood", rot=(r.normal(0, 9), 20, r.normal(0, 9)), taper=A(0.3, 0.3), tone="brown")
    for a in (0.4, 2.3, 4.1):
        S.tube([A(np.cos(a), 0, np.sin(a)) * 0.20 + A(0, 0.07, 0), A(np.cos(a), 0, np.sin(a)) * 0.52 + A(0, -0.02, 0)], [0.07, 0.03], 5, "bark", caps=False, bump=0.01)

    S.piece("trunk")                                           # its foot is still whitewashed, as every fruit tree here once was
    path = [(-1.55, 0.20, 0.02), (-1.45, 0.17, 0.0), (-0.75, 0.165, 0.04), (0.10, 0.20, -0.03), (0.95, 0.30, 0.06), (1.55, 0.28, 0.02)]

    def lime(c, rgb):
        on = (c.v < 1.12 + 0.10 * (c.n(0.06, 361, 2) - 0.5)) & (c.n(0.10, 362, 3) + 0.12 * ss(0.8, 1.12, c.v) < 0.61)
        return mix(split(c, rgb) * 1.1, ramp(0.55 + 0.6 * (c.n(0.07, 363, 2) - 0.5) + 0.25 * (c.fine - 0.5), "SILICATE WHITEWASH_DARK PLASTER WHITEWASH_LIGHT".split()), on * 0.95)
    S.tube(path, [0.17, 0.165, 0.145, 0.13, 0.10, 0.06], 8, "bark", bump=0.014, decal=lime, dirt=0.4, damp=0.3, capmat=("wood", dict(tone="brown")))
    for p, q, w in (((0.1, 0.24, 0), (0.45, 0.85, 0.30), 0.05), ((0.6, 0.30, 0.02), (1.15, 0.72, -0.52), 0.045), ((0.95, 0.30, 0.06), (1.65, 0.62, 0.5), 0.045), ((-0.2, 0.2, 0.02), (-0.05, 0.05, 0.7), 0.04)):
        p, q = A(*p), A(*q)
        m = (p + q) / 2 + r.normal(0, 0.05, 3)
        S.tube([p, m, q], [w, w * 0.75, w * 0.35], 5, "bark", caps=False, bump=0.006)
        for _ in range(3):
            d = (q - m) + r.normal(0, 0.28, 3)
            S.tube([m, m + d * 0.6, m + d + r.normal(0, 0.08, 3)], [w * 0.4, w * 0.3, 0.006], 3, "bark", caps=False, dens=0.5, solid=False)


def tall(c, rgb):
    """High dry grass gone pale, a few blades bent over, thick at the foot."""
    r = np.random.default_rng(c.seed)
    lines, heads = [], []
    for i in range(30):
        x0, lean = c.w * r.uniform(0.20, 0.80), r.normal(0, 0.16)
        H = c.h * r.uniform(0.45, 0.98)
        ln = [(x0 + lean * H * k ** 1.8, c.h - H * k) for k in np.linspace(0, 1, 7)]
        if r.random() < 0.25:
            s = np.sign(lean)
            ln = ln[:5] + [(ln[4][0] + s * 0.09, ln[4][1] + 0.03), (ln[4][0] + s * 0.16, ln[4][1] + 0.15)]
        lines.append(ln)
        heads += [ln[-1], ((ln[-1][0] + ln[-2][0]) / 2, (ln[-1][1] + ln[-2][1]) / 2)] if r.random() < 0.5 else []
    m = c.strokes(lines, 0.015)
    for u, v in heads:
        m = np.maximum(m, c.disc(u, v, 0.013))
    foot = (c.v > c.h - 0.16 + 0.22 * c.n((0.03, 9, 0.03), 371)) & (np.abs(c.u - c.w / 2) < c.w * 0.34)
    t = 0.35 + 0.6 * (c.n(0.09, 372, 2) - 0.5) + 0.3 * (c.fine - 0.5) + 0.40 * (1 - c.v / c.h)
    return ramp(t, "MUD WOOD_DARK WOOL_DARK STRAW WOOL WALLPAPER_LIGHT".split()), np.maximum(m, foot * 1.0)


def grown(S, cfg):
    """What was grown here and what grows now: bean tripods, cabbage stumps, tall grass."""
    r = S.rng
    for i, (n, gone) in enumerate(((5, (3,)), (4, (0,)))):
        S.piece("tripod%d" % i)
        tip = A(0.05 - 0.1 * i, 1.92, 0.02)
        for k in range(n):
            a = 2 * np.pi * k / n + r.normal(0, 0.15)
            d = A(np.cos(a), 0, np.sin(a))
            if k in gone:                                      # this one has come loose
                S.tube([d * 0.5 + A(0, 0.03, 0), d * 1.3 + A(0.2, 0.04, 0.1), d * 2.2 + A(0.3, 0.02, 0.3)], [0.017, 0.015, 0.010], 4, "wood", tone="dark", caps=False, dens=0.6)
                continue
            foot, end = d * r.uniform(0.44, 0.58) + A(0, -0.03, 0), tip - d * r.uniform(0.05, 0.14) + A(0, r.uniform(0.08, 0.40), 0)
            S.tube([foot, (foot + end) / 2 + r.normal(0, 0.025, 3) * A(1, 0, 1), end], [0.018, 0.016, 0.010], 4, "wood", tone=("grey", "dark", "brown", "grey", "old")[k], caps=False, dens=0.6)
            if k != 1:
                q = np.cross(d, A(0, 1, 0)) * 0.19
                S.quad(end * 0.92 + foot * 0.08 - q, end * 0.92 + foot * 0.08 + q, foot + q, foot - q, "stuff", hard="", layer="cut", names="STRAW", dens=0.75, dust=0, dirt=0.5, decal=vine)
        S.tube([tip + A(np.cos(a), 0.12 * np.sin(2 * a), np.sin(a)) * 0.05 for a in np.linspace(0, 6.28, 7)[:-1]], 0.012, 3, "stuff", closed=True, names="WOOL_DARK STRAW")
    for i in range(4):                                         # cut stumps; the leaves left on them have gone to rags
        S.piece("cabbage%d" % i)
        h = (0.17, 0.24, 0.12, 0.20)[i]
        lean = A(r.normal(0, 0.05), h, r.normal(0, 0.05))
        S.tube([(0, -0.03, 0), lean * 0.6, lean], [0.026, 0.021, 0.030], 5, "bark", dens=0.8, bump=0.004, capmat=("wood", dict(tone="grey")))

        def torn(c, rgb):
            q = np.hypot((c.u - c.w / 2) / c.w * 2.1, (c.v - c.h / 2) / c.h * 2.0)
            rgb = ramp(0.45 + 0.7 * (c.n(0.05, 381, 2) - 0.5) + 0.3 * (c.fine - 0.5), "MUD WOOD_DARK WOOL_DARK STRAW ETERNIT_DARK LICHEN".split())
            rgb = mix(rgb, "WOOL", (np.abs(c.u - c.w / 2) < 0.009) * 0.7)
            return rgb, (q + 0.8 * (c.n(0.05, 382, 2) - 0.5) < 0.88).astype(float)
        for k in range((4, 3, 5, 2)[i]):
            a = k * 2.2 + r.normal(0, 0.3)
            d, n2 = A(np.cos(a), 0, np.sin(a)), A(-np.sin(a), 0, np.cos(a)) * r.uniform(0.07, 0.11)
            p, L = lean * r.uniform(0.5, 0.95), r.uniform(0.15, 0.25)
            m, e = p + d * L * 0.55 + A(0, 0.05, 0), A(p[0], 0.015, p[2]) + d * L * 1.15
            S.grid([[p - n2 * 0.5, p + n2 * 0.5], [m - n2, m + n2], [e - n2 * 0.8, e + n2 * 0.8]], "stuff", layer="cut", names="STRAW", dens=1.0, dust=0, dirt=0.5, damp=0.5, decal=torn)
    for i in range(5):
        S.piece("tall%d" % i)
        h, w = r.uniform(0.85, 1.25), r.uniform(0.65, 0.85)
        for a in (r.uniform(-15, 15), r.uniform(70, 105)):
            d, t = A(np.cos(np.radians(a)), 0, np.sin(np.radians(a))) * w / 2, A(r.normal(0, 0.07), h, r.normal(0, 0.07))
            S.quad(t - d, t + d, d + A(0, -0.02, 0), -d + A(0, -0.02, 0), "stuff", hard="", layer="cut", names="STRAW", dens=0.95, dust=0, dirt=0.4, damp=0.4, decal=tall)


SETS = {"wrecks": wrecks, "heaps": heaps, "grown": grown}
