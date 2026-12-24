"""What the whole car park (#861) has beside the sample's things (carpark_shapes.py): the second row of garages, skips, the transformer kiosk, two bare
trees, kerb stones and junk. Every piece round its own 0, 0, metres; data/carpark/site.json says where it stands. Triangles go to the outline, the rest is
painted; every piece is dented, leans and rusts by the seed.
"""
import numpy as np
import cellar_props_kit as kit
import carpark_shapes as sample
import plots_shapes                                                 # noqa: F401  its bark
from carpark_shapes import STEEL, ribbed, tyre
from cellar_props_kit import A, mix, ramp, ss, turn
from cellar_props_shapes import beam, padlock
from plots_shapes import broken_concrete, rust_run

kit.LETTERS["Й"] = kit.LETTERS["И"] + [[(.3, 1.75), (.5, 1.6), (.7, 1.75)]]


def garages_b(S, cfg):
    """The sample's own builder with this row's numbers, from 0, 0 towards -z, the doors looking to +x."""
    q = cfg["garages"]
    c = {"garages": {"x": 0.0, "z0": 0.0, "depth": q["depth"], "row": q["row"]}}
    sample.garages(S, c)
    for p in S.parts:
        p["piece"] = "garages_b"
    S.solids[:] = [s[:3] + ("garages_b",) for s in S.solids]


# ================================================================ skips

def rubbish(c, **_):
    """A heap seen from above: rags, plaster, tins, rotten wood, all under the same wet dirt."""
    a, b = c.n(0.11, 401, 2), c.n(0.05, 402, 1)
    t = 0.42 + 0.6 * (c.n(0.3, 403, 3) - 0.5) + 0.3 * (c.fine - 0.5)
    rgb = ramp(t, "COAL MUD SOOT CINDER DIRT".split())
    for i, (name, lo, hi) in enumerate((("WHITEWASH_DARK", 0.70, 0.76), ("STRAW", 0.62, 0.67), ("OXIDE_RED", 0.79, 0.83), ("SILICATE_DARK", 0.30, 0.35), ("GUARD_OLD_CAP_TOP", 0.22, 0.26), ("RUST_BRIGHT", 0.52, 0.55))):
        rgb = mix(rgb, name, ((a + 0.15 * (b - 0.5) > lo) & (a + 0.15 * (b - 0.5) < hi)) * (0.45 + 0.4 * c.fine))
    return mix(rgb, "NEAR_BLACK", ss(0.36, 0.22, c.n(0.08, 404, 2)) * 0.7)


kit.MATS["rubbish"] = rubbish


def skip(S, name, paint, own, words, full):
    """A lorry skip: L 3.4 m over the rim, sloping ends, pressed ribs, lugs for the chains."""
    r = np.random.default_rng(8610 + own)
    S.piece(name)
    L, B, W, H = 1.68, 1.12, 0.86, 1.32                             # half length at the rim and at the floor, half width, height
    tin = dict(paint=paint, amount=0.46, damp=1.0, dens=0.9)
    dent = lambda x, y, q: q * np.sin(x * 3.1 + own * 2.3) * np.sin(y * 3.3 + 0.4) + r.normal(0, 0.005)
    F = {}
    for s in (1, -1):
        g = []
        for i in range(5):
            y = H * (1 - i / 4) + 0.05
            half = B + (L - B) * (y / H)
            g.append([(s * half * (2 * k / 8 - 1), y, s * (W + 0.02 + dent(k, y, 0.035) * (0 < i < 4))) for k in range(9)])
        F[s] = g
        S.grid(g, "metal", decal=lambda c, rgb, s=s: ribs(c, rgb, words if s > 0 else (), own), **tin)
        e = []
        for i in range(4):                                         # the sloping ends
            y = H * (1 - i / 3) + 0.05
            half = B + (L - B) * (y / H)
            e.append([(s * (half + 0.01 * np.sin(k + i)), y, -s * W * (2 * k / 4 - 1)) for k in range(5)])
        S.grid(e, "metal", decal=lambda c, rgb: ribs(c, rgb, (), own + 1), **tin)
        inner = [[tuple(A(*p) * A(0.965, 1, 0.95)) for p in row[::-1]] for row in g[:3]]
        S.grid(inner, "metal", amount=0.8, tone=-0.12, dens=0.45)
        S.grid([[tuple(A(*p) * A(0.96, 1, 0.97)) for p in row[::-1]] for row in e[:3]], "metal", amount=0.8, tone=-0.12, dens=0.45)
        beam(S, (-L - 0.03, H + 0.05, s * (W + 0.02)), (L + 0.03, H + 0.05 + r.normal(0, 0.012), s * (W + 0.02)), (0.07, 0.06), "metal", **dict(tin, dens=0.8))
        beam(S, (s * (L + 0.01), H + 0.05, -W), (s * (L + 0.01), H + 0.05, W), (0.07, 0.06), "metal", **dict(tin, dens=0.8))
        for x in (-0.95, 0.95):                                    # lugs
            S.tube([(x, H * 0.62, s * (W + 0.02)), (x, H * 0.62, s * (W + 0.13))], 0.035, 6, "metal", amount=0.8, dens=0.9)
    for x in (-0.7, 0.7):
        S.box((x, 0.035, 0), (0.12, 0.09, 2 * W - 0.1), "metal", amount=0.9, dens=0.5)
    n = (11, 7)
    heap = []
    for i in range(n[1]):
        z = -W * 0.94 + 2 * W * 0.94 * i / (n[1] - 1)
        row = []
        for k in range(n[0]):
            x = (-L + 2 * L * k / (n[0] - 1)) * 0.93
            edge = min(1, 2.2 * min(1 - abs(x) / L, 1.02 - abs(z) / W))
            row.append((x, H * 0.70 + full * edge * (0.7 + 0.5 * np.sin(x * 1.9 + own) * np.cos(z * 2.4 + own)) + r.normal(0, 0.035), z))
        heap.append(row)
    S.grid(heap, "rubbish", dens=0.75, damp=0)
    top = H * 0.70 + full
    for i in range(4):                                             # what sticks out: boards, a pipe, a window frame
        x, z, a = r.uniform(-1.1, 1.1), r.uniform(-0.4, 0.4), r.uniform(0, 6.28)
        d = A(np.cos(a) * 0.8, r.uniform(0.2, 0.6), np.sin(a) * 0.45)
        beam(S, A(x, top - 0.15, z) - d * 0.5, A(x, top + 0.05, z) + d * r.uniform(0.6, 1.0), (0.025, r.choice([0.05, 0.12])), tone=("grey", "brown", "dark")[i % 3], dens=0.8)


def ribs(c, rgb, words, own):
    for i in range(1, int(c.w / 0.42)):
        d = c.u - i * c.w / int(c.w / 0.42 + 1e-6)
        rgb = mix(rgb, "COAL", ss(0.020, 0.006, np.abs(d - 0.03)) * 0.55)
        rgb = rgb * (1 + 0.20 * ss(0.02, 0.005, np.abs(d)))[..., None]
        rgb = rust_run(c, rgb, i * c.w / int(c.w / 0.42 + 1e-6) + 0.02, 0.02, c.r.uniform(0.3, 1.0), 0.03, 0.7)
    for s, u, v, size, colour in words:
        ink = c.text(s, u, v, size, size * 0.20, own + 4)
        rgb = mix(rgb, colour, ink * (0.45 * c.n(0.13, 411, 3) + 0.4 * c.fine < 0.56) * 0.8)
    rgb = mix(rgb, "LEAD_GREY", (c.n((0.6, 0.03, 0.6), 412 + own, 2) > 0.78) * (c.fine > 0.35) * 0.5)              # scraped by the chains
    y = c.P[..., 1]
    return mix(rgb, kit.rust(c, -0.05), ss(0.60, 0.78, c.n(0.12, 413 + own, 3) + 0.4 * ss(0.4, 0.0, y)) * 0.9)


def skips(S, cfg):
    skip(S, "skipa", ("GUARD_OLD_CAP_TOP", "GUARD_OLD_COAT"), 1, (("ЖЭК 7", 0.9, 0.42, 0.17, "WHITEWASH_DARK"),), 0.42)
    skip(S, "skipb", ("VARNISH_LIGHT", "RUST"), 5, (("НЕ ЖЕЧЬ", 0.7, 0.30, 0.14, "TEXT_PAPER"),), 0.22)


# ================================================================ the transformer kiosk

def kiosk(S, cfg):
    """A tin transformer kiosk on a concrete foot: two pairs of doors, louvres, a hand-painted warning, insulators on the roof. Its doors look to +z."""
    r = S.rng
    S.piece("kiosk")
    W, D, H, B = 2.5, 2.05, 2.35, 0.30
    tin = dict(paint=("SILICATE", "LEAD_GREY"), amount=0.36, dens=0.95)
    S.box((0, B / 2 - 0.05, 0), (W + 0.22, B + 0.1, D + 0.22), "concrete", j=0.02, dens=0.75, skip="-y", decal=broken_concrete)

    def louvre(c, rgb, u0, v0, u1, v1, step=0.055):
        m = (c.u > u0) & (c.u < u1) & (c.v > v0) & (c.v < v1)
        f = (c.v - v0) % step
        rgb = mix(rgb, "NEAR_BLACK", m * (f > step * 0.55) * 0.85)
        rgb = mix(rgb, "WHITEWASH_DARK", m * (f < step * 0.14) * 0.4)
        return mix(rgb, kit.rust(c), (np.abs(np.maximum(np.abs(c.u - (u0 + u1) / 2) - (u1 - u0) / 2, np.abs(c.v - (v0 + v1) / 2) - (v1 - v0) / 2)) < 0.012) * 0.8)

    def front(c, rgb):
        for q in (0.04, 0.5, 0.96):
            rgb = mix(rgb, "COAL", ss(0.012, 0.004, np.abs(c.u - q * c.w + 0.01 * (q == 0.5) * np.sin(c.v * 3))) * 0.9)
        for q in (0.05, 0.94):
            rgb = mix(rgb, "COAL", ss(0.010, 0.004, np.abs(c.v - q * c.h)) * 0.8)
        for u in (0.07, 0.93):
            for v in (0.18, 0.80):
                rgb = mix(rust_run(c, rgb, u * c.w, v * c.h, 0.5, 0.03), "TAR", c.rect(u * c.w - 0.02, v * c.h - 0.06, u * c.w + 0.02, v * c.h + 0.06) * 0.8)
        rgb = louvre(c, rgb, 0.18, 1.55, 0.95, 1.95)
        sign = c.rect(1.50, 0.42, 2.16, 0.98, 0.01)
        rgb = mix(rgb, ramp(0.5 + 0.7 * (c.n(0.2, 421, 3) - 0.5), ["WOOL_DARK", "SAFETY_YELLOW_FADED", "WOOL"]), sign * 0.85)
        ink = np.maximum(c.text("НЕ ВЛЕЗАЙ", 1.55, 0.76, 0.050, 0.010, 3), c.text("УБЬЕТ", 1.64, 0.87, 0.062, 0.013, 4))
        ink = np.maximum(ink, c.strokes([[(1.86, 0.45), (1.79, 0.58), (1.86, 0.58), (1.79, 0.72)]], 0.022))
        return mix(rgb, "BRICK_SOOT", ink * (0.5 * c.n(0.1, 422, 3) + 0.3 * c.fine < 0.55) * 0.95)

    def side(c, rgb):
        rgb = louvre(c, rgb, 0.45, 0.35, 1.45, 0.80)
        for i in range(int(c.w / 0.3)):
            rgb = rust_run(c, rgb, c.r.uniform(0.05, c.w - 0.05), 0.02, c.r.uniform(0.3, 1.4), 0.03, 0.7)
        ink = c.text("ТП 318", 0.30, 1.05, 0.13, 0.022, 9)
        return mix(rgb, "OIL_GREEN_DARK", ink * (0.45 * c.n(0.12, 423, 3) + 0.4 * c.fine < 0.55) * 0.75)
    wob = lambda k, i: 0.014 * np.sin(k * 2.3 + i * 1.7)
    for a, w, d, f in ((0, W, D, front), (90, D, W, side), (-90, D, W, ribbed(("SILICATE", "LEAD_GREY"), 0.32, 7)), (180, W, D, ribbed(("SILICATE", "LEAD_GREY"), 0.32, 3))):
        S.frame((0, 0, 0), (0, a, 0))
        S.grid([[(-w / 2 + w * k / 5, B + H * (1 - i / 4), d / 2 + wob(k + a, i) * (0 < i < 4) * (0 < k < 5)) for k in range(6)] for i in range(5)], "metal", decal=f, **(tin if a in (0, 90) else dict(tin, dens=0.6)))
    S.frame()
    S.box((0.02, B + 1.02, D / 2 + 0.035), (0.05, 0.22, 0.05), "metal", rot=(0, 0, 9), amount=0.7, dens=1.2, skip="-z")
    S.frame((0.0, B + 0.86, D / 2 + 0.05), (0, -90, 0))
    padlock(S, 0, 0, 0, 1.6, paint=("BRASS_DARK", "LEAD_GREY"))
    S.frame()
    y = B + H
    rf = [[(-W / 2 - 0.14 + (W + 0.28) * k / 4, y + 0.02 + 0.20 * (1 - abs(i - 2) / 2) + 0.012 * np.sin(k * 2 + i), -D / 2 - 0.14 + (D + 0.28) * i / 4) for k in range(5)] for i in range(5)]
    S.grid(rf, "metal", paint=STEEL, amount=0.72, dens=0.5)
    S.grid([[tuple(A(*p) - A(0, 0.05, 0)) for p in row[::-1]] for row in rf], "metal", amount=0.9, dens=0.25)
    for s in (0, 4):
        S.grid([rf[s] if s else rf[s][::-1], [tuple(A(*p) - A(0, 0.07, 0)) for p in (rf[s] if s else rf[s][::-1])]], "metal", paint=STEEL, amount=0.7, dens=0.8)
    beam(S, (-0.75, y + 0.42, -0.15), (0.75, y + 0.44, -0.15), (0.05, 0.05), "metal", amount=0.8, dens=0.7)
    for x in (-0.68, 0.0, 0.66):                                   # brown porcelain, one chipped
        S.lathe((x, y + 0.45, -0.15), [(0.02, 0), (0.05, 0.02), (0.03, 0.05), (0.055, 0.08), (0.03, 0.11), (0.045 if x else 0.02, 0.15), (0.01, 0.17)], 7, "stuff", names="COAL BRICK_SOOT VARNISH VARNISH_LIGHT", dens=1.1)
    for x in (-0.7, 0.7):
        beam(S, (x, y + 0.10, -0.15), (x, y + 0.43, -0.15), (0.04, 0.04), "metal", amount=0.8, dens=0.7)
    S.tube([(1.12, 0.05, -0.75), (1.12 + 0.2, 0.4, -0.75), (W / 2 + 0.05, 1.2, -0.74), (W / 2 + 0.05, 2.3, -0.75)], 0.045, 6, "metal", amount=0.8, tone=-0.1, dens=0.6)


# ================================================================ trees

def bare_tree(S, name, seed, high, lean):
    """A street poplar nobody prunes any more: a crooked trunk, lopped stumps low down, thin limbs going up."""
    r = np.random.default_rng(seed)
    S.piece(name)
    unit = kit.unit

    def limb(p, d, L, q, depth):
        n = (6, 4, 3)[depth]
        path, dd = [p], unit(d)
        for i in range(n - 1):
            dd = unit(dd + r.normal(0, 0.26, 3) * A(1, 0.5, 1) + A(0, 0.16, 0))
            path.append(path[-1] + dd * L / (n - 1))
        rr = np.linspace(q, q * 0.35, n)
        S.tube(path, np.maximum(rr, 0.006), (5, 4, 3)[depth], "bark", caps=False, dens=(0.6, 0.42, 0.3)[depth], bump=q * 0.10, solid=depth < 1)
        if depth == 2:
            return
        for i in range((5, 4)[depth]):
            k = r.uniform(0.25, 1.0) * (n - 1)
            a = min(int(k), n - 2)
            side = unit(np.cross(dd, r.normal(0, 1, 3)))
            limb(path[a] + (path[a + 1] - path[a]) * (k - a), unit(dd * 0.7 + side * 0.75 + A(0, 0.3, 0)), L * r.uniform(0.42, 0.62), np.interp(k, range(n), rr) * 0.60, depth + 1)
    trunk = [A(0, -0.1, 0), A(0.02, 0.15, 0.01)]
    for i in range(5):
        trunk.append(trunk[-1] + A(lean[0] + r.normal(0, 0.06), high / 5, lean[1] + r.normal(0, 0.06)))
    q = np.array([0.30, 0.215, 0.19, 0.175, 0.15, 0.12, 0.08])
    S.tube(trunk, q, 8, "bark", caps=False, bump=0.02, dens=0.8, dead=0.8,
           decal=lambda c, rgb: mix(rgb, "WHITEWASH_DARK", (c.P[..., 1] < 1.15 + 0.06 * np.sin(c.u * 9)) * (0.55 * c.n(0.14, 431, 3) + 0.4 * c.fine < 0.50) * 0.75))      # whitewashed once
    for i, k in enumerate((2, 3, 4, 4, 5, 5, 6, 6)):
        a = i * 2.4 + r.normal(0, 0.4)
        out = 0.95 - 0.10 * k
        limb(trunk[k] + A(0, r.uniform(-0.3, 0.1), 0), A(np.cos(a) * out, 0.75, np.sin(a) * out), high * r.uniform(0.34, 0.5), q[k] * 0.55, 0 if k < 6 else 1)
    for k, a in ((2, 1.1), (3, 4.0)):                              # where limbs were sawn off
        d = A(np.cos(a), 0.45, np.sin(a))
        S.tube([trunk[k], trunk[k] + d * 0.34], [0.085, 0.07], 6, "bark", capmat=("wood", dict(tone="brown")), dens=0.8)


def trees(S, cfg):
    bare_tree(S, "treea", 8611, 4.6, (0.05, 0.03))
    bare_tree(S, "treeb", 8617, 3.7, (-0.08, 0.04))


# ================================================================ kerb stones

KERBS = 9


def kerb(S, cfg):
    """Nine stones 1 m long, x 0..1, their face to +z, the top 14 cm over the asphalt; no two the same. One is broken, one lies on its side."""
    r = S.rng
    for i in range(KERBS):
        S.piece("kerb%d" % i)
        o = dict(j=0.012, dens=0.95, skip="-y",
                 decal=lambda c, rgb, i=i: mix(mix(rgb, "WHITEWASH_DARK", (0.6 * c.n(0.09, 441 + i, 3) + 0.35 * c.fine < 0.44) * (i % 2) * 0.75), "MOSS", ss(0.62, 0.75, c.n(0.07, 442, 3)) * 0.5))
        if i == 7:                                                 # broken in two, a gap between
            S.box((0.21, -0.05, 0), (0.42, 0.34, 0.15), "concrete", rot=(3, 4, -5), **o)
            S.box((0.76, -0.04, 0.02), (0.40, 0.34, 0.15), "concrete", rot=(-2, -7, 3), **o)
        elif i == 8:
            S.box((0.52, 0.05, 0.36), (0.98, 0.24, 0.15), "concrete", rot=(74, 11, 0), **o)
        else:
            S.box((0.5, -0.03 - 0.05 * (i == 4) + r.normal(0, 0.006), r.normal(0, 0.01)), (0.98, 0.34, 0.15), "concrete", rot=(r.normal(0, 2.5), r.normal(0, 1.0), r.normal(0, 0.9)), **o)


# ================================================================ junk

def junk(S, cfg):
    r = S.rng
    S.piece("washer")                                              # a round washing machine, its wringer gone
    S.lathe((0, 0.06, 0), [(0.25, 0), (0.27, 0.03), (0.275, 0.40), (0.268, 0.72), (0.285, 0.75)], 12, "metal", paint=("PLASTER", "SILICATE"), amount=0.40, dens=1.0, bump=0.006,
            decal=lambda c, rgb: mix(rgb, "OXIDE_RED", (np.abs(c.v - 0.30) < 0.012) * (c.fine < 0.6) * 0.6), capmat=("stuff", dict(names="NEAR_BLACK COAL SOOT")))
    for a in (0.4, 2.5, 4.6):
        beam(S, (0.24 * np.cos(a), 0, 0.24 * np.sin(a)), (0.22 * np.cos(a), 0.1, 0.22 * np.sin(a)), (0.03, 0.03), "metal", amount=0.8, dens=0.8)
    S.lathe((0.36, 0.0, 0.26), [(0.16, 0), (0.165, 0.03), (0.0, 0.07)], 10, "metal", paint=("PLASTER", "SILICATE"), amount=0.5, dens=1.0, axis=(0.25, 1, 0.1))
    S.piece("engine")
    S.box((0, 0.27, 0), (0.62, 0.34, 0.32), "metal", rot=(4, 0, -7), j=0.02, amount=0.75, tone=-0.14, dens=1.1)
    S.box((0.02, 0.47, 0), (0.52, 0.09, 0.22), "metal", rot=(4, 0, -7), j=0.012, paint=("LEAD_GREY", "TAR"), amount=0.5, dens=1.1)
    S.tube([(-0.36, 0.22, 0), (-0.42, 0.21, 0)], [0.15, 0.14], 10, "metal", amount=0.8, dens=1.0)
    for x in (-0.16, 0.0, 0.16):
        S.tube([(x, 0.40, 0.14), (x + 0.01, 0.36, 0.26), (x + 0.05, 0.18, 0.30)], 0.028, 6, "metal", amount=0.95, dens=0.8)
    S.box((0, 0.05, 0.02), (0.5, 0.10, 0.44), "wood", rot=(0, 7, 0), tone="dark", dens=0.7)
    S.piece("boxes")
    S.box((0, 0.26, 0), (0.62, 0.52, 0.48), "wood", rot=(0, 6, 0), j=0.012, tone="brown", dens=0.9, skip="-y", decal=lambda c, rgb: mix(rgb, "COAL", ss(0.010, 0.003, np.abs(c.v % 0.13 - 0.065)) * 0.8))
    S.box((0.06, 0.70, 0.02), (0.46, 0.36, 0.40), "stuff", rot=(0, -16, 3), j=0.015, names="WOOD_DARK WOOD WOOL_DARK STRAW", dens=0.9, skip="-y",
          decal=lambda c, rgb: mix(rgb, "WOOD_DARK", (np.abs(c.u - c.w / 2) < 0.02) * 0.6))
    S.box((-0.40, 0.12, 0.30), (0.30, 0.24, 0.26), "stuff", rot=(0, 33, 0), j=0.01, names="WOOD_DARK WOOD WOOL_DARK", dens=0.9, skip="-y")
    S.piece("doors")                                               # three car doors leaning in a stack
    for i, (paint, x, a) in enumerate(((("OXIDE_RED", "BRICK_SOOT"), 0.0, 19), (("GUARD_OLD_CAP_TOP", "GUARD_OLD_COAT"), 0.05, 24), (("PLASTER", "SILICATE_DARK"), -0.06, 31))):
        S.frame((x - 0.45, 0.0, 0.13 * i), (-a, 0, r.normal(0, 3)))
        ring = [(0.0, 0.02), (0.02, 0.62), (0.16, 1.02), (0.70, 1.04), (0.92, 0.62), (0.90, 0.04)]
        low = [[(0.02 + 0.88 * k / 5, 0.62 * (1 - j / 3) + 0.02, 0.03 * np.sin(np.pi * j / 3) + r.normal(0, 0.004)) for k in range(6)] for j in range(4)]
        S.grid(low, "metal", paint=paint, amount=0.45, dens=1.0)
        S.grid([[(p[0], p[1], p[2] - 0.05) for p in row[::-1]] for row in low], "metal", amount=0.8, tone=-0.15, dens=0.5)
        S.tube([(x_, y_, -0.02) for x_, y_ in ring[1:5]], 0.018, 5, "metal", paint=paint, amount=0.6, dens=0.8, caps=False)
    S.frame()
    S.piece("pallets")
    for k in range(3):
        y = 0.145 * k
        S.frame((0.03 * k, y, 0.02 * k), (0, (0, 5, -8)[k], 0))
        for z in (-0.36, 0, 0.36):
            S.box((0, 0.05, z), (1.14, 0.09, 0.08), "wood", tone="dark", dens=0.5, j=0.006)
        for i in range(6):
            if (k, i) not in ((2, 3), (1, 5)):
                S.box((-0.50 + 0.2 * i, 0.107, 0), (0.12, 0.022, 0.80), "wood", tone=("grey", "brown")[(i + k) % 2], rot=(0, r.normal(0, 1.5), 0), j=0.004, dens=0.75 if k == 2 else 0.4, skip="-y" if k == 2 else "-y+y")
    S.frame()
    S.piece("drum")
    S.lathe((0, 0, 0), [(0.285, 0), (0.29, 0.02), (0.283, 0.28), (0.297, 0.30), (0.283, 0.32), (0.283, 0.58), (0.297, 0.60), (0.283, 0.62), (0.29, 0.87)], 11, "metal", paint=("GUARD_OLD_COAT", "GUARD_OLD_COAT_DARK"), amount=0.62, dens=0.8, bump=0.006,
            capmat=("stuff", dict(names="NEAR_BLACK COAL SOOT RUST")))
    S.piece("tyres")
    for k, (x, z, y, ax) in enumerate(((0, 0, 0.10, (0.02, 1, 0)), (0.05, 0.03, 0.29, (0, 1, 0.05)), (-0.03, 0.05, 0.48, (0.05, 1, -0.05)), (0.62, 0.18, 0.12, (0.1, 1, 0.06)), (0.40, -0.44, 0.29, (0.5, 0.45, 1.0)), (-0.52, 0.42, 0.10, (0, 1, 0.03)))):
        tyre(S, (x, y, z), ax, 0.29 + 0.02 * (k % 2), 0.55, n=10)
    S.piece("wheel")
    tyre(S, (0, 0.10, 0), (0.06, 1, 0.03), 0.29, 0.8)
    S.lathe((0, 0.05, 0), [(0.17, 0), (0.165, 0.06), (0.09, 0.05), (0.0, 0.08)], 9, "metal", paint=STEEL, amount=0.6, dens=1.1)
    S.piece("bricks")
    for k in range(11):
        S.box((r.normal(0, 0.30), 0.03 + 0.06 * (k > 7), r.normal(0, 0.24)), (0.25 if k % 4 else 0.13, 0.065, 0.12), "brick", rot=(r.normal(0, 4), r.uniform(0, 180), r.normal(0, 4)), j=0.006, dens=0.75, skip="-y")
    S.piece("crate")
    for s in (-1, 1):
        for y in (0.05, 0.15, 0.24):
            S.box((0, y, s * 0.16), (0.50, 0.07, 0.012), "wood", tone="grey", dens=0.8, rot=(0, 0, r.normal(0, 1.5)))
            S.box((s * 0.25, y, 0), (0.012, 0.07, 0.32), "wood", tone="brown", dens=0.8, rot=(r.normal(0, 1.5), 0, 0))
    S.box((0, 0.015, 0), (0.48, 0.012, 0.30), "wood", tone="dark", dens=0.6, skip="-y")
    for k in range(5):                                             # empty bottles left in it
        S.lathe((-0.17 + 0.09 * k, 0.02, 0.05 * (-1) ** k), [(0.032, 0), (0.033, 0.17), (0.013, 0.22), (0.013, 0.27)], 6, "stuff", names="COAL OIL_GREEN_DARK GAS_BOTTLE_GREEN" if k % 2 else "COAL RUST VARNISH", dens=0.9)


SETS = dict(garages_b=garages_b, skips=skips, kiosk=kiosk, trees=trees, kerb=kerb, junk=junk)
