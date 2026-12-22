"""What stands in the cellar (#659 stage 4), as simple shapes with a paint recipe each. World metres: +x east, +z south.

Nothing here has a collider: the boxes the player bumps into are in data/cellar/layout.json, and every shape stays inside
them or within a hand's breadth of a wall. Details (nails, dials, writing) are painted; triangles go to the outline.
"""
import numpy as np
from cellar_props_kit import A, PAL, mix, ramp, ss, turn  # noqa: F401

GREEN, BLUE, GREYP = ("PAINT_GREEN_FADED", "LAMPERIA_GREEN"), ("GUARD_OLD_CAP_TOP", "GUARD_OLD_COAT"), ("FENCE_GREY", "LEAD_GREY")
CREAM, OXIDE = ("WALLPAPER_LIGHT", "WALLPAPER"), ("OXIDE_RED", "BRICK_SOOT")


# ================================================================ a) the tenants' cages

def brushed(c, rgb, m, colour, keep=0.8):
    """Paint put on with a brush by hand: worn through on the grain."""
    worn = c.n((0.02, 0.09, 0.02), 7) * 0.7 + 0.3 * c.fine
    return mix(rgb, colour, m * ss(keep, keep - 0.2, worn) * 0.95)


def plank(S, x, y0, y1, z0, z1, tone, words=(), nails=(0.35, 1.85), lean=0.7, broken=False, **k):
    """An upright board of a front; its corridor side is -x. words: (text, z, y top, size, width, colour, seed), in the same axes."""
    r = S.rng
    w, h = z1 - z0, y1 - y0
    x += r.normal(0, 0.0025)
    if broken:                                                 # snapped off: a long splinter is left standing
        S.box((x, y0 + h / 2, (z0 + z1) / 2), (0.021, h, w), "wood", rot=(r.normal(0, lean), 0, r.normal(0, 1.5)), taper=A(1, 1), skip="-y+y", tone=tone, backs="+x", **k)
        for i in range(3):
            a = z0 + w * (i + 0.5) / 3
            q = r.uniform(0.05, 0.24)
            S.box((x, y0 + h + q / 2 - 0.004, a), (0.017, q, w / 3), "wood", rot=(r.normal(0, 3), 0, r.normal(0, 3)), taper=A(0.4, 0.12), skip="-y", tone="fresh", dirt=0.6)
        return

    def decal(c, rgb):
        if c.face != "-x":
            return rgb
        for t, tz, ty, size, width, colour, seed in words:
            m = c.text(t, tz - z0, y1 - ty, size, width, seed)
            rgb = brushed(c, rgb, m, colour)
            for i in range(3):                                 # it ran before it dried
                q = np.random.default_rng(seed + i)
                a, b = tz + q.uniform(0, size * 1.2 * len(t)), ty - size * q.uniform(0.9, 1.4)
                rgb = brushed(c, rgb, c.strokes([[(a - z0, y1 - b), (a - z0 + 0.002, y1 - b + q.uniform(0.03, 0.12))]], width * 0.4), colour)
        return rgb
    pts = [S.at + S.B @ A(x - 0.011, y0 + n, (z0 + z1) / 2 + s * w * 0.27) for n in nails if n < h for s in (-1, 1)]
    S.box((x, y0 + h / 2, (z0 + z1) / 2), (0.022, h, w), "wood", rot=(r.normal(0, lean), 0, 0), j=0.004, skip="-y", tone=tone, backs="+x",
          nails=pts, decal=decal, **k)


def planks(S, x, y0, y1, z0, z1, tones, w=0.15, ragged=0.03, gap=0.007, gone=(), broken=(), **k):
    r, z, i = S.rng, z0, 0
    while z < z1 - 0.02:
        b = min(z + w * r.uniform(0.7, 1.3), z1)
        if z1 - b < 0.05:
            b = z1
        if i not in gone:
            snap = i in broken
            top = y0 + (y1 - y0) * r.uniform(0.35, 0.6) if snap else y1 - abs(r.normal(0, ragged))
            plank(S, x, y0 + abs(r.normal(0, 0.012)), top, z + gap / 2, b - gap / 2, tones[r.integers(len(tones))], broken=snap, **k)
        z, i = b, i + 1


def beam(S, a, b, t, mat="wood", **k):
    """A bar from a to b, t = (thickness, width)."""
    a, b = A(*a), A(*b)
    d = b - a
    L = np.linalg.norm(d)
    w = d / L
    x = np.cross(w, A(1, 0, 0)) if abs(w[0]) < 0.9 else np.cross(w, A(0, 1, 0))
    x /= np.linalg.norm(x)
    B = np.array([np.cross(w, x), w, x]).T
    if np.linalg.det(B) < 0:
        B[:, 0] *= -1
    return S.box((a + b) / 2, (t[0], L, t[1]), mat, rot=B, **k)


def netting(c, rgb, hole=None, step=0.075, wire=0.0085):
    """Chain-link wire: only the wires are there, the rest is cut away."""
    a = np.abs(((c.u + c.v * 0.92) / step + 0.12 * c.n(0.4, 8)) % 1 - 0.5) * step
    b = np.abs(((c.u - c.v * 0.92) / step + 0.12 * c.n(0.4, 9)) % 1 - 0.5) * step
    m = (np.minimum(a, b) < wire / 2).astype(float)
    m = np.maximum(m, (c.edge < 0.009).astype(float))
    if hole:
        u, v, q = hole
        d = np.hypot(c.u - u, (c.v - v) * 0.8) + 0.07 * (c.n(0.06, 12, 2) - 0.5)
        m = m * (d > q)
    return rgb, m


def net(S, x, y0, y1, z0, z1, hole=None, sag=0.03):
    n = 5
    g = [[(x + sag * np.sin(np.pi * i / 4) * np.sin(np.pi * k / (n - 1)) * S.rng.uniform(0.3, 1), y1 + (y0 - y1) * i / 4, z0 + (z1 - z0) * k / (n - 1)) for k in range(n)] for i in range(5)]
    S.grid(g, "metal", layer="cut", dens=1.7, paint=("ALUMINIUM", "LEAD_GREY"), amount=0.75, dust=0, decal=lambda c, rgb: netting(c, rgb, hole))


def padlock(S, x, y, z, big=1.0, paint=None):
    r = S.rng
    S.box((x + 0.012, y + 0.055, z - 0.02), (0.004, 0.034, 0.15), "metal", rot=(r.normal(0, 3), 0, 0), dens=2.2, amount=0.8, skip="+x")
    a = r.normal(4, 5)
    B = turn(a, 0, 0)
    o = A(x - 0.012, y + 0.055, z)
    S.box(o + B @ A(0, -0.062 * big, 0), (0.024, 0.052 * big, 0.048 * big), "metal", rot=B, dens=3.2, paint=paint, amount=0.45,
          decal=lambda c, rgb: mix(rgb, "COAL", np.maximum(c.disc(c.w / 2, c.h * 0.52, 0.006), c.rect(c.w / 2 - 0.0025, c.h * 0.5, c.w / 2 + 0.0025, c.h * 0.8))) if c.face == "-x" else rgb)
    q = 0.015 * big
    S.tube([o + B @ A(0, p[0] * big, p[1]) for p in ((-0.04, -q), (-0.008, -q), (0.006, -q * 0.5), (0.006, q * 0.5), (-0.008, q), (-0.04, q))], 0.0042 * big, 4, "metal",
           caps=False, dens=2.5, paint=GREYP, amount=0.3)


def hinge(S, x, y, z, way):
    S.box((x - 0.013, y, z + way * 0.15), (0.005, 0.042, 0.32), "metal", rot=(S.rng.normal(0, 1.2), 0, 0), dens=1.6, amount=0.8, skip="+x",
          decal=lambda c, rgb: mix(rgb, "COAL", sum(c.disc(q * c.w, c.h / 2, 0.006) for q in (0.15, 0.5, 0.85))))
    S.tube([(x - 0.012, y - 0.035, z), (x - 0.012, y + 0.035, z)], 0.011, 5, "metal", dens=1.6)


def leaf(S, w, h, tones, words=(), z_brace=True, n=6, **k):
    """A door of boards in its own frame: hinges at z = 0, it runs to z = -w, the corridor side is -x."""
    r = S.rng
    zs = np.concatenate([[0], np.sort(np.linspace(0, w, n + 1)[1:-1] + r.normal(0, 0.012, n - 1)), [w]])
    for a, b in zip(zs, zs[1:]):
        plank(S, 0, abs(r.normal(0, 0.008)), h - abs(r.normal(0, 0.012)), -b + 0.003, -a - 0.003, tones[r.integers(len(tones))], words=words, lean=0.15, nails=(0.28, 0.32, h - 0.3, h - 0.26), **k)
    if z_brace:
        for y in (0.30, h - 0.28):
            beam(S, (0.024, y, -w + 0.02), (0.024, y + 0.01, -0.02), (0.022, 0.10), tone="brown", nails=())
        beam(S, (0.026, 0.36, -w + 0.06), (0.026, h - 0.34, -0.08), (0.02, 0.09), tone="brown")


def sack(S, c, s, seed_tie=True):
    x, y, z = c
    p = [(0.55, 0), (0.92, 0.06), (1.0, 0.32), (0.93, 0.62), (0.62, 0.86), (0.2, 0.97)]
    S.tube([(x + S.rng.normal(0, 0.01), y - s[1] / 2 + b * s[1], z) for _, b in p], [a * s[0] / 2 for a, _ in p], 9, "cloth", names="WOOD WOOL_DARK WALLPAPER_DARK WALLPAPER WALLPAPER_LIGHT", squash=A(1, 1, s[2] / s[0]), bump=0.022,
           decal=lambda c, rgb: brushed(c, rgb, c.text("50 К", c.w * 0.28, c.h * 0.42, 0.07, 0.014, 5), "TAR", 0.7) if c.face == "skin" else rgb)
    S.tube([(x, y + s[1] * 0.45, z), (x + 0.02, y + s[1] * 0.5 + 0.03, z + 0.01), (x + 0.03, y + s[1] * 0.5 + 0.06, z + 0.02)], [0.03, 0.02, 0.045], 6, "cloth", bump=0.008)


def bottle(S, c, tilt=(0, 0, 0), names="OIL_GREEN_DARK GAS_BOTTLE_GREEN LAMPERIA_GREEN", h=0.25, label=True):
    S.frame(c, tilt)
    k = h / 0.25
    S.lathe((0, 0, 0), [(0.032 * k, 0), (0.034 * k, 0.02 * k), (0.034 * k, 0.14 * k), (0.013 * k, 0.19 * k), (0.012 * k, 0.24 * k), (0.015 * k, 0.25 * k)], 7, "stuff", names=names, dens=2.2, big=0.3,
            decal=lambda c, rgb: mix(mix(rgb, "WALLPAPER", c.rect(0.02, 0.13 * k, 0.17, 0.20 * k, 0.008) * label), "WHITEWASH_LIGHT", c.rect(c.w * 0.86, 0.05, c.w * 0.9, 0.2, 0.004) * 0.7) if c.face == "skin" else rgb)
    S.frame()


def newspaper(S, x, z, ry, s=0.4, y=0.004):
    def ink(c, rgb):
        rows = ((c.v % 0.022) < 0.011) & (c.n((0.012, 9, 0.012), 6, 1) > 0.3) & (c.edge > 0.02) & (np.abs(c.u - c.w / 2) > 0.01)
        rgb = mix(rgb, "CINDER", rows * 0.55)
        rgb = mix(rgb, "TAR", c.text("ВЕСТИ", 0.05, 0.02, 0.045, 0.012, 3))
        return mix(rgb, "MORTAR_DARK", c.rect(c.w * 0.55, 0.11, c.w * 0.9, 0.2, 0.004) * 0.7), (c.edge + 0.03 * (c.n(0.04, 4, 2, True) - 0.45) > 0).astype(float)
    B = turn(0, ry, 0)
    q = [B @ A(a * s / 2, 0, b * s * 0.36) + A(x, y + S.rng.uniform(0, 0.012), z) for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
    S.quad(*q, "paper", layer="cut", dens=1.8, damp=0.5, decal=ink)


def cages(S):
    r = S.rng
    FX = 5.411                                                 # middle of the boards; the wall the player feels is x 5.4 .. 5.5
    ends = [-6.8, -5.0, -3.2, -1.4, 0.4, 2.2, 4.0]
    S.piece("cage_frame")
    for i, z in enumerate(ends):
        z = min(max(z, -6.76), 3.96)
        S.box((5.458, 1.15, z), (0.07, 2.3, 0.075), "wood", rot=(r.normal(0, 0.3), 0, 0), j=0.004, skip="+y-y", tone="dark")

    S.box((5.489, 2.35, -1.4), (0.014, 0.34, 10.8), "concrete", skip="+y+x", j=0.0, dust=0)   # the edge of the ceiling slab over the fronts

    # 1: grey boards to the ceiling, oxide-red number, owner written in chalk
    S.piece("cage_1")
    for y in (0.35, 1.9):
        beam(S, (5.446, y, -6.76), (5.446, y + 0.02, -5.0), (0.045, 0.09), tone="dark")
    planks(S, FX, 0, 2.29, -6.8, -6.05, ["grey", "grey", "dark"], broken=())
    planks(S, FX, 1.98, 2.29, -6.05, -5.17, ["grey", "brown"], nails=(0.06,))
    planks(S, FX, 0, 2.29, -5.17, -5.0, ["grey"])
    S.frame((FX - 0.006, 0.05, -5.18), (0.9, 0, 0))
    leaf(S, 0.86, 1.9, ["grey", "dark", "grey", "brown"], words=[("1", -0.56, 1.63, 0.2, 0.035, "OXIDE_RED", 11), ("КВ 9", -0.66, 1.2, 0.055, 0.010, "WHITEWASH_DARK", 12)])
    S.frame()
    hinge(S, FX, 0.36, -5.18, -1); hinge(S, FX, 1.66, -5.18, -1)
    padlock(S, FX - 0.02, 1.02, -6.06)

    # 2: boards below, chain-link above, a hole somebody pushed in it
    S.piece("cage_2")
    for y in (0.3, 1.12):
        beam(S, (5.446, y, -5.0), (5.446, y - 0.015, -3.2), (0.045, 0.09), tone="brown")
    beam(S, (5.432, 1.19, -5.0), (5.432, 1.18, -3.2), (0.07, 0.05), tone="grey")
    beam(S, (5.44, 2.26, -5.0), (5.44, 2.26, -3.2), (0.06, 0.07), tone="dark")
    planks(S, FX, 0, 1.17, -5.0, -4.02, ["brown", "varnish", "grey"], nails=(0.3, 1.1), w=0.13, ragged=0.01)
    net(S, 5.438, 1.2, 2.24, -4.98, -4.02, hole=(0.62, 0.72, 0.15))
    for z in (-4.0, -3.22):
        S.box((5.432, 1.13, z), (0.06, 2.24, 0.05), "wood", tone="dark", skip="+y-y")
    S.frame((FX - 0.004, 0.04, -3.25), (-0.7, 0, 0))
    for y in (0.03, 1.13, 1.88):
        beam(S, (0.0, y, -0.73), (0.0, y, 0), (0.03, 0.07), tone="grey")
    for z in (-0.70, -0.03):
        beam(S, (0.002, 0, z), (0.002, 1.92, z), (0.03, 0.06), tone="grey")
    planks(S, 0.004, 0.05, 1.12, -0.68, -0.05, ["brown", "fresh"], nails=(0.05, 1.0), words=[("2", -0.52, 0.93, 0.24, 0.04, "WHITEWASH_LIGHT", 21)], w=0.12)
    net(S, 0.008, 1.15, 1.86, -0.68, -0.05, sag=0.012)
    S.frame()
    hinge(S, FX, 0.45, -3.25, -1); hinge(S, FX, 1.72, -3.25, -1)
    padlock(S, FX - 0.02, 1.13, -3.97, 1.15, GREYP)
    # its owner's things, seen through the wire
    for x in (7.55, 8.1):
        for z in (-4.85, -3.35):
            S.box((x, 0.9, z), (0.045, 1.8, 0.045), "wood", tone="dark", skip="+y-y", dens=0.6)
    for y in (0.5, 1.1, 1.7):
        S.box((7.82, y, -4.1), (0.62, 0.03, 1.6), "wood", tone="brown", skip="+x", dens=0.6, j=0.006)
    for i in range(9):
        z = -4.75 + i * 0.16 + r.normal(0, 0.02)
        jar(S, (7.62 + r.uniform(0, 0.12), 1.115 if i % 2 else 1.715, z), r.integers(5), 0.6)
    S.box((7.8, 0.68, -4.5), (0.42, 0.32, 0.5), "stuff", names="WOOD_DARK WOOD STRAW", rot=(0, 9, 0), dens=0.6, decal=carton)
    S.box((7.75, 0.63, -3.75), (0.4, 0.22, 0.42), "stuff", names="WOOD_DARK WOOD STRAW", rot=(0, -14, 0), dens=0.6, decal=carton)
    sack(S, (7.2, 0.2, -3.6), (0.5, 0.42, 0.45))

    # 3: broken open
    S.piece("cage_3")
    planks(S, FX, 0, 2.29, -3.2, -2.9, ["grey", "dark"], broken=(1,), w=0.12)
    planks(S, FX, 0, 2.29, -1.85, -1.4, ["grey", "brown", "dark"], broken=(0,), w=0.13)
    beam(S, (5.40, 2.08, -3.2), (5.405, 2.05, -1.42), (0.03, 0.12), tone="dark")
    planks(S, FX + 0.02, 2.03, 2.29, -2.9, -1.85, ["grey", "dark"], gone=(3,), nails=(0.05,), ragged=0.02)
    S.box((5.448, 1.0, -2.87), (0.05, 2.0, 0.06), "wood", tone="dark", skip="-y", nails=[(5.42, y, -2.87) for y in (0.95, 1.0, 1.04)])
    S.box((5.448, 1.0, -1.88), (0.05, 2.0, 0.06), "wood", tone="dark", skip="-y")
    S.box((5.418, 1.02, -2.86), (0.005, 0.035, 0.12), "metal", rot=(38, 14, 0), dens=2.2)   # the hasp, torn half off
    S.frame((5.52, 0.03, -1.905), (0, -87, 0))
    S.B = S.B @ turn(3.4, 0, 0)
    leaf(S, 0.96, 1.88, ["grey", "brown", "dark"], words=[("3", -0.62, 1.62, 0.23, 0.038, "WHITEWASH_LIGHT", 31), ("ВОР", -0.80, 0.98, 0.10, 0.012, "TAR", 33)])
    S.frame()
    hinge(S, 5.49, 1.62, -1.88, 0)

    S.piece("cage_3_junk")
    sack(S, (7.375, 0.19, -2.59), (0.5, 0.38, 0.43)); sack(S, (7.675, 0.17, -1.99), (0.45, 0.34, 0.38)); sack(S, (7.175, 0.21, -2.09), (0.56, 0.42, 0.48))
    q = [(8.07, 0.33 + 0.26 * np.sin(a), -2.86 + 0.26 * np.cos(a)) for a in np.linspace(0, 2 * np.pi, 13)[:-1]]
    q = [(8.13 - 0.18 * (y / 0.6), y, z) for _, y, z in q]
    S.tube(q, 0.075, 6, "stuff", closed=True, names="COAL FELT_BLACK TAR CINDER", decal=lambda c, rgb: mix(rgb, "COAL", (((c.v + 0.02 * np.sin(c.u * 90)) % 0.055) < 0.014) * 0.7))
    S.box((6.95, 0.15, -3.0), (0.42, 0.3, 0.3), "stuff", names="WOOD_DARK WOOD STRAW", rot=(0, 6, 0), skip="-y", decal=carton)
    S.box((6.80, 0.31, -2.86), (0.2, 0.004, 0.16), "stuff", names="WOOD_DARK WOOD STRAW", rot=(38, 6, 12))
    for i, (x, y, z, ry, rz, L) in enumerate(((6.15, 0.012, -3.04, 88, 0, 0.9), (6.0, 0.035, -2.98, 80, 0, 0.55), (5.95, 0.015, -1.66, 97, 0, 0.5))):
        S.box((x, y, z), (0.12, 0.022, L), "wood", rot=(0, ry, rz), tone=("grey", "fresh", "dark")[i], j=0.01, skip="-y")
    for i in range(2):                                         # old skis, one shorter: it broke
        a, b = A(8.05 - i * 0.12, 0, -1.55 - i * 0.03), A(8.16 - i * 0.05, (1.95, 1.45)[i], -1.47)
        beam(S, a, b, (0.012, 0.065), tone="red", paint=("GUARD_OLD_CAP_CROWN", "GUARD_OLD_COAT") if i else None)
    S.tube([(6.45, 0.0, -3.0), (6.42, 1.35, -3.08)], [0.075, 0.07], 8, "stuff", names="BRICK_SOOT OXIDE_RED VARNISH WOOD", bump=0.006,
           decal=lambda c, rgb: mix(rgb, "STRAW", ((np.abs((c.u * 9) % 1 - 0.5) + np.abs((c.v * 7) % 1 - 0.5)) < 0.22) * 0.5))
    S.lathe((7.0, 0.42, -2.12), [(0.10, 0), (0.13, 0.02), (0.15, 0.13), (0.165, 0.135), (0.145, 0.13), (0.11, 0.02), (0.01, 0.018)], 10, "metal", caps=False, axis=(0.15, 1, 0.1), paint=("WHITEWASH_LIGHT", "PLASTER"), amount=0.35)
    S.frame((7.75, 0.0, -1.62), (0, 30, 84))                   # a stool with a leg gone
    S.box((0, 0.42, 0), (0.34, 0.035, 0.34), "wood", tone="brown", paint=GREEN, peel=0.6)
    for a, b in ((-1, -1), (1, -1), (1, 1)):
        S.box((a * 0.13, 0.21, b * 0.13), (0.035, 0.4, 0.035), "wood", tone="brown", paint=GREEN, peel=0.55)
    S.frame()
    bottle(S, (6.62, 0.0, -1.58)); bottle(S, (6.74, 0.0, -1.53), names="GUARD_BOOTS FLOORBOARDS VARNISH"); bottle(S, (6.5, 0.034, -1.62), (0, 40, 90), label=False)
    newspaper(S, 6.35, -2.0, 24); newspaper(S, 6.9, -2.62, -50, 0.34)

    # 4: painted green once, with a Z of new wood on the door
    S.piece("cage_4")
    for y in (0.35, 1.9):
        beam(S, (5.446, y, -1.4), (5.446, y, 0.4), (0.045, 0.09), tone="brown")
    planks(S, FX, 0, 2.29, -1.4, -0.62, ["grey", "brown"], paint=GREEN, peel=0.42)
    planks(S, FX, 1.97, 2.29, -0.62, 0.22, ["brown"], paint=GREEN, peel=0.4, nails=(0.06,))
    planks(S, FX, 0, 2.29, 0.22, 0.4, ["brown"], paint=GREEN, peel=0.5)
    S.frame((FX - 0.004, 0.05, 0.215), (-1.1, 0, 0))
    leaf(S, 0.82, 1.88, ["brown"], paint=GREEN, peel=0.46, z_brace=False, words=[("4", -0.60, 1.66, 0.25, 0.042, "WHITEWASH_LIGHT", 44)])
    for y in (0.30, 1.16):
        beam(S, (-0.021, y, -0.79), (-0.021, y + 0.03, -0.03), (0.02, 0.095), tone="fresh", nails=[S.at + S.B @ A(-0.032, y + 0.015, z) for z in (-0.72, -0.45, -0.1)])
    beam(S, (-0.021, 0.36, -0.74), (-0.021, 1.12, -0.09), (0.018, 0.085), tone="fresh")
    S.frame()
    padlock(S, FX - 0.02, 1.0, -0.64, 0.9)

    # 5: put together from what there was: a flat's front door, tin, plywood
    S.piece("cage_5")
    planks(S, FX, 0, 2.29, 0.4, 0.62, ["dark"])
    S.box((FX, 1.0, 1.02), (0.034, 1.97, 0.78), "wood", rot=(0.8, 0, 0), tone="varnish", skip="-y", backs="+x", photo="rough_wood", wear=0.5, decal=flat_door)
    beam(S, (5.40, 2.04, 0.42), (5.40, 2.06, 2.18), (0.03, 0.11), tone="grey")
    planks(S, FX + 0.01, 1.98, 2.29, 0.62, 1.44, ["dark", "grey"], nails=(0.2,))
    S.box((FX, 0.62, 1.82), (0.012, 1.22, 0.76), "metal", rot=(-0.6, 0, 0), j=0.008, paint=BLUE, amount=0.62, backs="+x", skip="-y", decal=tin)
    S.box((FX - 0.004, 1.66, 1.83), (0.012, 1.0, 0.75), "wood", rot=(1.1, 0, 0), j=0.006, tone="fresh", photo="rough_wood", size=2.0, backs="+x", shade=-0.12, decal=ply)
    S.box((5.446, 1.15, 1.44), (0.05, 2.3, 0.06), "wood", tone="dark", skip="+y-y")
    padlock(S, FX - 0.025, 1.08, 1.40, 1.2)

    # 6: a welded frame with netting, hung with rags from inside
    S.piece("cage_6")
    for z in (2.24, 3.0, 3.06, 3.9):
        S.box((5.425, 1.14, z), (0.034, 2.26, 0.034), "metal", skip="+y-y", rot=(0.4 if z == 3.06 else 0, 0, 0))
    for y in (0.05, 1.05, 2.24):
        for a, b in ((2.24, 3.0), (3.06, 3.9)):
            S.box((5.425, y + r.normal(0, 0.006), (a + b) / 2), (0.034, 0.034, b - a), "metal")
    net(S, 5.43, 0.06, 2.24, 2.25, 3.0, sag=0.035); net(S, 5.43, 0.06, 2.24, 3.07, 3.9, hole=(0.2, 1.95, 0.17))
    S.box((5.405, 1.28, 3.42), (0.004, 0.26, 0.36), "metal", rot=(5, 0, 0), dens=1.6, paint=CREAM, amount=0.35, skip="+x",
          decal=lambda c, rgb: brushed(c, rgb, c.text("6", 0.11, 0.035, 0.13, 0.024, 61), "TAR", 0.9) if c.face == "-x" else rgb)
    padlock(S, 5.405, 1.05, 3.0, 1.0, GREYP)
    n = 7
    S.grid([[(5.50 + 0.025 * np.sin(k * 2.1 + i) + 0.01 * i, 2.1 - i * 0.24 - 0.05 * np.sin(k * 1.3) * (i == 0) - (0.1 * r.random() if i == 6 else 0), 2.3 + k * 0.11) for k in range(n)] for i in range(7)],
           "cloth", layer="cut", names="GUARD_OLD_CAP_CROWN GUARD_OLD_COAT GUARD_OLD_CAP_TOP PHONE_GREY", decal=rag)
    S.box((7.6, 0.45, 3.7), (0.9, 0.9, 0.2), "cloth", names="WOOD_DARK WALLPAPER_DARK WALLPAPER WALLPAPER_LIGHT", rot=(-14, 0, 0), dens=0.6, j=0.02, decal=ticking)
    S.box((7.3, 0.2, 2.6), (0.55, 0.4, 0.4), "wood", rot=(0, 12, 0), tone="brown", dens=0.7)

    # the walls between the cages: boards seen from both sides
    for i, z in enumerate((-5.0, -3.2, -1.4, 0.4, 2.2)):
        S.piece("cage_wall_%d" % (i + 1))
        near = i in (1, 2)                                     # the two walls of the open cage
        tones = (("grey", "dark"), ("grey", "brown", "dark"), ("brown", "grey", "dark"), ("dark", "grey"), ("grey", "dark"))[i]
        S.box((6.85, 1.1, z), (2.7, 2.2, 0.03), "boards", tones=tones, width=0.16, rails=(0.4, 1.8), skip="+y-y-x+x", dens=1.0 if near else 0.6, paint=GREEN if i == 2 else None, peel=0.75)
        if near:
            s = 1 if i == 1 else -1
            for y in (0.4, 1.8):
                S.box((6.85, y, z + s * 0.028), (2.7, 0.09, 0.03), "wood", tone="dark", j=0.004)
            for x in (6.3, 7.4):
                S.box((x, 1.1 + r.normal(0, 0.02), z + s * 0.024), (0.14, 2.1, 0.02), "wood", rot=(0, 0, r.normal(0, 1.5)), tone="grey", skip="-y")

    # the den's own door, swung back against the corridor wall
    S.piece("den_door")
    S.frame((3.835, 0.02, 1.32), (0, 0, 0))
    S.B = S.B @ np.diag([-1.0, 1.0, -1.0])                      # its good side looks into the corridor
    leaf(S, 0.96, 1.95, ["brown", "varnish"], paint=OXIDE, peel=0.62, words=[("СТУЧИ", -0.86, 1.52, 0.10, 0.017, "WHITEWASH_LIGHT", 71)], z_brace=False)
    for y in (0.32, 1.6):
        beam(S, (-0.02, y, -0.93), (-0.02, y - 0.012, -0.03), (0.02, 0.10), tone="brown", paint=OXIDE, peel=0.6)
    S.box((-0.035, 1.02, -0.88), (0.03, 0.16, 0.022), "metal", dens=2.0, amount=0.7)
    S.frame()


def carton(c, rgb):
    """A cardboard box: flaps with old tape, a stamp, a wet foot."""
    rgb = mix(rgb, "WALLPAPER_LIGHT", c.rect(0, c.h * 0.44, c.w, c.h * 0.44 + 0.05, 0.004) * 0.6 if c.face in ("+y",) else c.rect(c.w * 0.45, 0, c.w * 0.45 + 0.05, 0.08, 0.004) * 0.6)
    if c.face in ("+z", "-z", "-x"):
        rgb = mix(rgb, "TAR", c.text("НЕ КАНТ", 0.03, 0.09, 0.035, 0.007, 8) * 0.7)
    return mix(rgb, "MUD", (c.edge < 0.006) * 0.5)


def flat_door(c, rgb):
    """The front door of somebody's flat, sawn to fit: two sunk panels, a number plate's ghost, a peephole, the number 5."""
    if c.face not in ("-x", "+x"):
        return rgb
    for v0, v1 in ((0.16, 0.86), (1.08, 1.82)):
        out, inn = c.rect(0.11, v0, c.w - 0.11, v1), c.rect(0.135, v0 + 0.025, c.w - 0.135, v1 - 0.025)
        rgb = mix(rgb, "MUD", (out - inn) * 0.75)
        rgb = mix(rgb, "VARNISH_LIGHT", (c.rect(0.11, v1 - 0.012, c.w - 0.11, v1) + c.rect(c.w - 0.12, v0, c.w - 0.11, v1)) * 0.6)
    if c.face == "-x":
        rgb = mix(rgb, "VARNISH_LIGHT", c.rect(0.30, 0.90, 0.46, 0.99, 0.004) * 0.55)
        rgb = mix(rgb, "COAL", c.disc(c.w / 2 + 0.01, 0.62, 0.012) + c.disc(0.70, 0.99, 0.02))
        rgb = brushed(c, rgb, c.text("5", 0.25, 0.25, 0.25, 0.04, 52), "WHITEWASH_LIGHT")
        hand = ss(0.24, 0.0, np.hypot((c.u - 0.68) * 1.4, c.v - 1.0) + 0.1 * (c.n(0.05, 3) - 0.5))
        rgb = mix(rgb, "MUD", hand * 0.6)                      # forty years of hands
        r = np.random.default_rng(5)
        rgb = mix(rgb, "STRAW", c.strokes([[(a, b), (a + r.normal(0, 0.05), b + r.uniform(0.05, 0.25))] for a, b in zip(r.uniform(0.1, 0.7, 14), r.uniform(1.3, 1.8, 14))], 0.006) * 0.6)
    return rgb


def tin(c, rgb):
    """Sheet tin off something else: a pressed cross, half a stencil, screws."""
    if c.face not in ("-x", "+x"):
        return rgb
    m = c.strokes([[(0.04, 0.04), (c.w - 0.04, c.h - 0.04)], [(0.04, c.h - 0.04), (c.w - 0.04, 0.04)]], 0.02)
    rgb = mix(rgb, "TAR", m * 0.45)
    rgb = mix(rgb, "SILICATE_LIGHT", c.strokes([[(0.055, 0.04), (c.w - 0.025, c.h - 0.04)], [(0.055, c.h - 0.04), (c.w - 0.025, 0.04)]], 0.008) * 0.4)
    if c.face == "-x":
        rgb = brushed(c, rgb, c.text("ОПАСНО", -0.12, 0.22, 0.13, 0.022, 9, 0.012), "WHITEWASH_DARK", 0.7)
    return mix(rgb, "COAL", sum(c.disc(a, b, 0.009) for a in (0.02, c.w / 2, c.w - 0.02) for b in (0.02, c.h * 0.5, c.h - 0.02)))


def ply(c, rgb):
    """Plywood off a parcel crate: peeled outer skin along the edge, a line of stencil."""
    if c.face not in ("-x", "+x"):
        return rgb
    skin = ss(0.02, -0.01, c.edge - 0.09 * c.n((0.05, 0.2, 0.05), 6))
    rgb = mix(rgb, "WOOD_DARK", skin * 0.6)
    if c.face == "-x":
        rgb = brushed(c, rgb, c.text("ВЕРХ", 0.12, 0.62, 0.12, 0.02, 13, 0.01), "TAR", 0.75)
        rgb = brushed(c, rgb, c.strokes([[(0.36, 0.55), (0.35, 0.22)], [(0.27, 0.33), (0.35, 0.2), (0.44, 0.34)]], 0.022), "TAR", 0.75)
    return mix(rgb, "TAR", sum(c.disc(a, b, 0.008) for a in (0.025, c.w - 0.025) for b in np.linspace(0.03, c.h - 0.04, 6)))


def rag(c, rgb):
    rgb = mix(rgb, "OXIDE_RED", ((np.abs(c.v - c.h * 0.85) < 0.02) | (np.abs(c.v - c.h * 0.78) < 0.007)) * 0.8)
    e = np.minimum(np.minimum(c.u, c.w - c.u), c.h - c.v)
    hole = c.n(0.12, 14, 2) > 0.80
    return rgb, ((e + 0.05 * (c.n(0.03, 15, 2) - 0.6) > 0) & ~hole).astype(float)


def ticking(c, rgb):
    """A striped mattress with old stains."""
    rgb = mix(rgb, "GUARD_OLD_COAT", ((c.u % 0.085) < 0.022) * 0.55)
    st = c.n(0.22, 16, 3, True)
    rgb = mix(rgb, "WOOD", (st > 0.60) * 0.35)
    return mix(rgb, "WOOD_DARK", np.exp(-((st - 0.60) / 0.015) ** 2) * 0.5)


FOODS = ("MOSS GAS_BOTTLE_GREEN MOSS_LIGHT", "BRICK_SOOT BRICK_DARK GUARD_RIBBON", "VARNISH VARNISH_LIGHT WALLPAPER_DARK", "WOOD_DARK MOSS WALLPAPER_DARK", "GUARD_BOOTS BRICK_SOOT WOOD_DARK")


def jar(S, c, kind, dens=1.7, h=0.17):
    """A preserving jar: cucumbers, tomatoes, compote... behind dusty glass, a tin lid, paper tied on some."""
    r = S.rng
    q = h * r.uniform(0.8, 1.1)
    tint = 0.045 * r.uniform(0.9, 1.05)
    s = int(r.integers(1000))

    def inside(c, rgb):
        if c.face != "skin":
            return rgb
        lumps = c.n(0.026, s, 1, True)
        rgb = mix(rgb, "COAL", ss(0.42, 0.2, lumps) * 0.6)
        level = c.h * 0.24
        rgb = np.where((c.v < level)[..., None], PAL["GLASS_DIRTY"] * (0.8 + 0.5 * c.fine[..., None]), rgb)
        rgb = mix(rgb, "WHITEWASH_LIGHT", (np.abs(c.v - level) < 0.004) * 0.35)
        rgb = mix(rgb, "WHITEWASH_LIGHT", c.rect(c.w * 0.07, c.h * 0.2, c.w * 0.11, c.h * 0.85, 0.005) * 0.55 + c.rect(c.w * 0.6, c.h * 0.25, c.w * 0.63, c.h * 0.7, 0.006) * 0.4)
        if s % 3 == 0:
            rgb = mix(rgb, "WALLPAPER_LIGHT", c.rect(c.w * 0.22, c.h * 0.4, c.w * 0.47, c.h * 0.72, 0.005) * 0.9)
            rgb = mix(rgb, "TAR", c.strokes([[(c.w * 0.25, c.h * 0.5), (c.w * 0.44, c.h * 0.49)], [(c.w * 0.25, c.h * 0.6), (c.w * 0.38, c.h * 0.61)]], 0.006) * 0.7)
        return mix(rgb, "CINDER", ss(0.35, 0.75, c.n(0.05, 77)) * 0.4)
    S.lathe(c, [(tint * 0.92, 0), (tint, 0.012), (tint, q * 0.78), (tint * 0.78, q * 0.9), (tint * 0.78, q)], 8, "stuff", names=FOODS[int(kind) % 5], dens=dens, decal=inside, caps=False, dust=0.3)
    if s % 4 == 1:
        S.lathe(A(*c) + A(0, q * 0.9, 0), [(tint * 1.0, 0), (tint * 0.84, q * 0.11), (0.01, q * 0.13)], 8, "paper", dens=dens, caps=False)
    else:
        S.lathe(A(*c) + A(0, q - 0.004, 0), [(tint * 0.84, 0), (tint * 0.84, 0.012), (0.008, 0.015)], 8, "metal", dens=dens, caps=False, paint=("GUARD_BRASS", "WALLPAPER_DARK"), amount=0.55)


# ================================================================ b) pipes, heat node, rubble, fuse board

FLUFF = "SOOT WOOL_DARK WOOL STRAW"


def lagged(S, path, r, spans, bare=0.6, torn=0.35, arrow=None):
    """A pipe with lagging: wrapped lengths like bandages, the bare rusty pipe in the gaps between them."""
    path = np.array(path, float)
    a, b = path[0], path[1]
    L = np.linalg.norm(b - a)
    d = (b - a) / L
    for p, q in zip([0] + [e for _, e in spans], [e for e, _ in spans] + [L]):       # bare iron only where you can see it
        if q - p > 0.01:
            S.tube([a + d * max(p - 0.12, 0), a + d * min(q + 0.12, L)], r * bare, 7, "metal", caps=False, solid=False, amount=0.8)
    for k, (p, q) in enumerate(spans):
        n = max(3, int((q - p) / 0.45))
        ts = np.linspace(p, q, n + 1)
        rr = np.array([r * S.rng.uniform(0.90, 1.0) for _ in ts])
        rr[0], rr[-1] = r * 0.88, r * 0.86

        def mark(c, rgb, k=k):
            if arrow and k in arrow and c.face == "skin":      # which way the water goes, painted by the fitter
                v = c.h * 0.5
                u = c.w * arrow[k][1]
                rgb = brushed(c, rgb, c.strokes([[(u, v - 0.2), (u, v + 0.2)], [(u - 0.04, v + 0.12), (u, v + 0.21), (u + 0.04, v + 0.12)]], 0.022), arrow[k][0], 0.85)
            return rgb
        S.tube([a + d * t for t in ts], rr, 8, "lagging", torn=torn * S.rng.uniform(0.6, 1.5), capmat=("stuff", dict(names=FLUFF, grit=0.5)), bump=0.004, decal=mark, dust=0.6)


def collar(S, c, axis, r, w=0.05, n=8, paint=None):
    ax = A(*axis) / np.linalg.norm(axis)
    S.tube([A(*c) - ax * w / 2, A(*c) + ax * w / 2], r, n, "metal", paint=paint, amount=0.7, dens=1.3,
           decal=lambda q, rgb: mix(rgb, "TAR", sum(q.disc(q.w / 2 + 0.78 * q.w / 2 * np.cos(t), q.h / 2 + 0.78 * q.h / 2 * np.sin(t), 0.011) for t in np.arange(6) * np.pi / 3)) if q.face != "skin" else mix(rgb, "COAL", (np.abs(q.v - q.h / 2) < 0.004) * 1.0))


def valve(S, c, paint, r=0.085, tilt=(0, 0, 0), wheel=True):
    """A gate valve in an upright pipe: bellied body, spindle toward the room, hand wheel."""
    x, y, z = c
    S.lathe((x, y - 0.14, z), [(0.07, 0), (0.07, 0.025), (0.05, 0.035), (0.075, 0.09), (0.078, 0.17), (0.05, 0.24), (0.07, 0.25), (0.07, 0.275)], 8, "metal", paint=paint, amount=0.6, dens=1.3)
    S.tube([(x, y, z + 0.05), (x, y, z + 0.09), (x, y, z + 0.1), (x, y, z + 0.2)], [0.045, 0.04, 0.014, 0.012], 6, "metal", dens=1.5, paint=paint, amount=0.7)
    if not wheel:
        return
    S.frame((x, y, z + 0.19), tilt)
    S.tube([(r * np.cos(a), r * np.sin(a), 0) for a in np.arange(10) * np.pi / 5], 0.011, 5, "metal", closed=True, paint=paint, amount=0.4, dens=2.0)
    for a in (20, 80, 140):
        q = np.radians(a)
        beam(S, (-r * np.cos(q), -r * np.sin(q), 0), (r * np.cos(q), r * np.sin(q), 0.002), (0.010, 0.014), "metal", paint=paint, amount=0.4, dens=2.0)
    S.frame()


def gauge(S, c, needle, r=0.07, tilt=(0, 0, 0), cracked=False):
    x, y, z = c
    S.tube([(x, y - r - 0.08, z), (x, y - r + 0.01, z)], 0.012, 5, "metal", dens=2.0, paint=("GUARD_BRASS", "RUST"), amount=0.5)

    def face(q, rgb):
        if q.face != "cap1":
            return rgb
        l = (q.P - S_at) @ B
        px, py = l[..., 0], l[..., 1]
        d, a = np.hypot(px, py), np.degrees(np.arctan2(px, py))
        t = 0.55 + 0.5 * (q.n(0.04, 3, 2, True) - 0.5) + 0.15 * (q.fine - 0.5)
        f = ramp(t, ["WALLPAPER_DARK", "WHITEWASH_DARK", "WHITEWASH_LIGHT", "WHITEWASH_LIGHT"])
        f = mix(f, "TAR", ((d > r * 0.60) & (d < r * 0.80) & (np.abs(((a + 360) % 27) - 13.5) < 3.4) & (np.abs(a) < 138)) * 0.9)
        f = mix(f, "OXIDE_RED", (d > r * 0.60) & (d < r * 0.70) & (a > 70) & (a < 135))
        w = np.radians(needle)
        along, off = px * np.sin(w) + py * np.cos(w), np.abs(px * np.cos(w) - py * np.sin(w))
        f = mix(f, "COAL", ((along > -0.018) & (along < r * 0.66) & (off < 0.0035)) | (d < 0.007))
        if cracked:
            f = mix(f, "TAR", (np.abs(px * 0.6 + py - 0.01 + 0.012 * (q.n(0.02, 4, 1, True) - 0.5)) < 0.0022) | (np.abs(px - 0.4 * py) < 0.0018))
        f = mix(f, "CINDER", ss(0.45, 0.75, q.n(0.05, 6, 2, True)) * 0.5)
        return np.where((d < r * 0.84)[..., None], f, rgb)
    B, S_at = turn(*tilt), A(x, y, z)
    S.frame((x, y, z), tilt)
    S.tube([(0, 0, -0.02), (0, 0, 0.022)], r, 10, "metal", paint=("LEAD_GREY", "STEEL_DARK"), amount=0.35, dens=2.6, decal=face, dirt=0.5)
    S.frame()


def tag(S, c, text, ry=0.0, rz=4.0, colour="TAR"):
    """A tin label on wire."""
    x, y, z = c
    w = 0.05 + 0.074 * len(text)
    S.box((x, y, z), (w, 0.12, 0.003), "metal", rot=(0, ry, rz), dens=2.6, paint=CREAM, amount=0.35,
          decal=lambda q, rgb: brushed(q, rgb, q.text(text, 0.03, 0.022, 0.054, 0.010, len(text), 0.02), colour, 0.95) if q.face == "+z" else rgb)
    S.tube([(x, y + 0.05, z), (x, y + 0.12, z - 0.01)], 0.004, 3, "metal", dens=1.5, caps=False)


def debris(c, rgb):
    """The heap: plaster dust, brick crumbs, cement, laid by where it fell."""
    ph = c.photo("rubble", 1.0)
    t = 0.45 + 0.17 * ph + 0.3 * (c.n(0.18, 201, 3) - 0.5) + 0.2 * (c.fine - 0.5)
    grey = ramp(t, "TAR MORTAR_DARK CONCRETE_DARK SILICATE_DARK SILICATE CONCRETE_LIGHT".split())
    red = ramp(t, "SOOT BRICK_SOOT BRICK_DARK OXIDE_RED BRICK_RED".split())
    m = ((c.n(0.035, 202, 1) * 0.62 + c.n(0.3, 203) * 0.55) > 0.72).astype(float)
    return grey * (1 - m[..., None]) + red * m[..., None]


def heap_y(x, z):
    """Height of the rubble heap at the flooded end; it stays inside the blocks of the layout."""
    k = np.clip((-8.47 - z) / 1.0, 0, 1) ** 0.8 * ss(-10.6, -9.5, z)
    side = 0.72 + 0.28 * np.sin((x - 3.8) * 2.1 + 0.6) + 0.12 * np.sin(x * 9 + z * 5)
    return 1.0 * k * side + 0.06 * np.sin(x * 23 + z * 17) * k


def pipes(S):
    r = S.rng
    # ---- corridor
    S.piece("corridor_pipes")
    zs = [-11.0, -7.9, -5.05, -2.2, 0.75, 3.6, 6.0]
    for a, b in zip(zs, zs[1:]):
        S.tube([(4.02 + r.normal(0, 0.002), 2.14, a), (4.02, 2.14 - 0.006, (a + b) / 2), (4.02, 2.14, b)], 0.046, 7, "metal", caps=False, paint=GREEN, amount=0.62)
        collar(S, (4.02, 2.14, b if b < 6 else 5.95), (0, 0, 1), 0.062, 0.07)
    spans = [(0, 2.35), (2.75, 5.5), (5.85, 9.7), (10.35, 13.2), (13.32, 15.25)]
    lagged(S, [(4.24, 2.11, -11.0), (4.24, 2.11, 4.3)], 0.09, spans, torn=0.42, arrow={2: ("OXIDE_RED", 0.42), 3: ("GUARD_OLD_COAT", 0.40)})
    S.tube([(4.24, 2.11, 4.28), (4.23, 2.11, 4.37), (4.16, 2.11, 4.43), (4.05, 2.11, 4.45), (3.78, 2.11, 4.45)], 0.055, 7, "metal", caps=False, amount=0.8)
    for z in (-10.2, -7.3, -4.4, -1.6, 0.9, 3.3):
        z += r.normal(0, 0.15)
        S.box((4.13, 2.285, z), (0.36, 0.02, 0.045), "metal", skip="+y")
        for x, q in ((4.02, 0.05), (4.24, 0.088)):
            S.tube([(x + (q + 0.006) * np.sin(t), (2.14 if x < 4.1 else 2.11) + (q + 0.006) * np.cos(t), z) for t in np.radians((70, 120, 180, 240, 290))], 0.007, 4, "metal", caps=False, solid=False)
            for s in (-1, 1):
                S.box((x + s * (q + 0.004), 2.21, z), (0.006, 0.15, 0.03), "metal", solid=False)

    def torn_strip(c, rgb):
        e = np.minimum(c.u, c.w - c.u) - 0.03 * c.n(0.03, 5, 2, True) * (0.3 + c.v / c.h)
        return rgb, ((e > 0) & (c.h - c.v > 0.05 * c.n(0.02, 6, 1, True))).astype(float)
    for z, x0, L in ((-5.33, 4.17, 0.13), (-0.75, 4.31, 0.13), (-0.98, 4.18, 0.10), (2.02, 4.30, 0.10)):      # bandage ends hang down, never below 1.95
        S.grid([[(x0 + 0.012 * np.sin(i * 1.7 + k), 2.075 - L * i / 3, z + 0.09 * k) for k in range(2)] for i in range(4)], "lagging", layer="cut", torn=0.1, decal=torn_strip)
    # ---- heat node: the big pipe across the room, and the works on the north wall
    S.piece("node_pipe_across")
    lagged(S, [(-3.5, 2.09, -6.2), (4.2, 2.09, -6.2)], 0.11, [(0, 1.85), (2.2, 4.55), (4.95, 7.0), (7.28, 7.7)], torn=0.5, arrow={1: ("OXIDE_RED", 0.42)})
    for x in (-2.5, 0.0, 2.4):
        for s in (-1, 1):
            S.box((x, 2.27, -6.2 + s * 0.112), (0.035, 0.28, 0.006), "metal", rot=(s * 2, 0, 0), solid=False)
        S.tube([(x, 2.09 + 0.111 * np.cos(t), -6.2 + 0.111 * np.sin(t)) for t in np.radians((90, 135, 180, 225, 270))], 0.006, 4, "metal", caps=False, solid=False)
    S.piece("node_works")
    Z = -8.1
    lagged(S, [(-3.5, 1.72, Z), (3.5, 1.72, Z)], 0.11, [(0, 0.62), (1.15, 2.05), (2.55, 3.75), (4.25, 5.05), (5.55, 6.1), (6.72, 7.0)], torn=0.62, arrow={2: ("OXIDE_RED", 0.42)})
    S.tube([(-2.78, 0.40, Z), (1.95, 0.42, Z)], 0.07, 8, "metal", paint=BLUE, amount=0.55)
    for x in (-2.0, -0.35, 1.2):
        collar(S, (x, 0.41, Z), (1, 0, 0), 0.112, 0.055, 9, BLUE)
        S.box((x + 0.25, 0.16, Z), (0.12, 0.34, 0.14), "brick", j=0.012, skip="-y")
    risers = [(-2.6, 0.05, GREEN), (-1.15, 0.045, OXIDE), (0.5, 0.045, BLUE), (1.8, 0.05, OXIDE)]
    for x, q, p in risers:
        S.tube([(x, 0.42, Z), (x + 0.006, 1.0, Z), (x, 1.70, Z)], q, 7, "metal", caps=False, paint=p, amount=0.55)
        collar(S, (x, 1.52, Z), (0, 1, 0), q + 0.035, 0.05, 8, p)
        collar(S, (x, 0.60, Z), (0, 1, 0), q + 0.035, 0.05, 8, p)
    S.lathe((-2.6, 0.62, Z), [(0.05, 0), (0.13, 0.05), (0.145, 0.09), (0.145, 0.50), (0.13, 0.55), (0.05, 0.6)], 10, "metal", paint=GREYP, amount=0.6)     # mud trap
    valve(S, (-1.15, 1.08, Z), OXIDE, 0.10, (4, -6, 0))
    valve(S, (0.5, 1.18, Z), BLUE, 0.085, (-3, 5, 12))
    valve(S, (1.8, 0.98, Z), OXIDE, 0.10, (0, 8, 30), wheel=False)                                     # somebody took the wheel for scrap
    gauge(S, (-1.15, 1.98, -8.08), -62, tilt=(6, 0, 7))
    gauge(S, (0.5, 1.97, -8.07), 28, 0.062, tilt=(4, -4, -5), cracked=True)
    gauge(S, (-0.35, 0.66, -8.06), 96, 0.055, tilt=(-14, 0, 3))
    tag(S, (-1.08, 0.80, -8.03), "Т1", 3, 5, "OXIDE_RED"); tag(S, (0.6, 0.84, -8.03), "Т2", -4, -7, "GUARD_OLD_COAT"); tag(S, (2.35, 1.48, -7.985), "НЕ КРУТИ", 0, -3)
    S.tube([(2.9, 0, Z), (2.9, 1.2, Z), (2.9, 2.42, Z)], [0.095, 0.10, 0.095], 9, "lagging", torn=0.5)                                                        # the main, floor to ceiling
    collar(S, (2.9, 0.75, Z), (0, 1, 0), 0.14, 0.07, 10, GREYP); collar(S, (2.9, 0.83, Z), (0, 1, 0), 0.14, 0.05, 10, GREYP)
    S.lathe((0.5, 0, -7.93), [(0.055, 0), (0.06, 0.01), (0.06, 0.13), (0.066, 0.14), (0.055, 0.135), (0.05, 0.03), (0.005, 0.03)], 8, "metal", caps=False, paint=CREAM, amount=0.6)   # a tin under the drip
    for x, z, q in ((-1.9, -8.12, 0.11), (1.45, -8.15, 0.09), (2.55, -8.12, 0.12)):               # wool that fell off
        S.tube([(x - q, 0.02, z), (x, 0.045, z + 0.01), (x + q, 0.02, z + 0.02)], [q * 0.4, q * 0.6, q * 0.3], 6, "stuff", names=FLUFF, grit=0.5, bump=0.02)
    # ---- the caved-in, flooded end
    S.piece("rubble")
    xs, zz = np.linspace(3.8, 5.4, 15), np.concatenate([np.linspace(-10.5, -9.6, 5), np.linspace(-9.42, -8.46, 9)])
    S.grid([[(x + (r.normal(0, 0.012) if 3.85 < x < 5.35 else 0), max(heap_y(x, z) + r.normal(0, 0.035), 0.0 if z < -8.5 else -0.01), z) for x in xs] for z in zz], "concrete", decal=debris, dust=0.4, damp=0.5)
    for i in range(62):
        x, z = r.uniform(3.88, 5.32), r.uniform(-9.55, -8.55)
        y = heap_y(x, z)
        if i % 5 in (2, 4):
            q = r.uniform(0.12, 0.34)
            S.box((x, y + 0.03, z), (q, q * r.uniform(0.35, 0.7), q * r.uniform(0.6, 1.1)), "concrete", rot=tuple(r.uniform(-50, 50, 3)), j=0.034, damp=0.4)
        else:
            whole = r.random() < 0.6
            S.box((x, y + 0.025, z), (0.25 if whole else r.uniform(0.08, 0.17), 0.065, 0.12), "brick", rot=(r.uniform(-28, 28), r.uniform(0, 180), r.uniform(-28, 28)), j=0.007, damp=0.4)
    S.box((4.42, 0.74, -9.12), (0.95, 0.11, 0.8), "concrete", rot=(33, 14, -11), j=0.05)                # a piece of the ceiling slab, its iron sticking out
    for a in (-0.15, 0.02, 0.17):
        b = turn(33, 14, -11)
        p = A(4.42, 0.74, -9.12) + b @ A(0.45, 0, a)
        S.tube([p, p + b @ A(0.12, 0.01, 0), p + b @ A(0.22, -0.06 + a * 0.3, 0.03)], 0.008, 4, "metal", solid=False)
    beam(S, (4.0, 0.12, -8.62), (4.35, 1.32, -9.5), (0.05, 0.12), tone="dark"); beam(S, (5.25, 0.25, -8.60), (4.95, 1.12, -9.55), (0.04, 0.09), tone="grey")
    for x, z in ((3.92, -8.36), (5.28, -8.30), (5.18, -8.41)):
        S.box((x, 0.034, z), (0.25, 0.065, 0.12), "brick", rot=(0, r.uniform(0, 180), r.uniform(-4, 4)), j=0.006)

    def scum(c, rgb):
        m = c.n((0.25, 1, 0.4), 211, 3)
        rgb = mix(rgb, "MOSS", (c.n(0.05, 212) > 0.6) * 0.5)
        return rgb, (m > 0.60).astype(float)
    S.quad((3.8, 0.048, -11.0), (5.4, 0.048, -11.0), (5.4, 0.048, -9.9), (3.8, 0.048, -9.9), "stuff", layer="cut", names="MUD DITCH_WATER WOOD_DARK DIRT", decal=scum, damp=0.2, dust=0.0)
    S.box((4.4, 0.05, -10.7), (0.13, 0.024, 0.7), "wood", rot=(0, 52, 0), tone="dark", damp=0.5, skip="-y")
    # ---- fuse board on the soot stain of the niche's west wall; +x is its front
    S.piece("fuse_board")
    fuse_board(S)


def fuse_board(S):
    X, Y, Q = 1.8, 1.32, 4.8                                   # wall, middle height, middle z; seen from the room +z is on the left

    def inside(c, rgb):
        if c.face != "+x":
            return rgb
        rgb = mix(rgb, "STEEL_DARK", c.rect(0.02, 0.02, c.w - 0.02, c.h - 0.02) * 0.7)
        rgb = mix(rgb, "FELT_GREY", c.rect(0.05, 0.06, c.w - 0.06, 0.76, 0.003) * 0.9)               # the slate panel
        r = np.random.default_rng(380)
        for i in range(9):                                     # wires, never tidy
            a, b = r.uniform(0.08, 0.56), r.uniform(0.08, 0.56)
            mid = r.uniform(0.3, 0.5)
            rgb = mix(rgb, ("OXIDE_RED", "COAL", "WHITEWASH_DARK")[i % 3], c.strokes([[(a, 0.32), (a + r.normal(0, 0.02), mid), (b, mid + 0.05), (b + r.normal(0, 0.015), 0.72)]], 0.008) * 0.95)
        rgb = mix(rgb, "WHITEWASH_LIGHT", c.text("КВ 1-20", 0.08, 0.035, 0.026, 0.006, 4) * 0.8)
        burn = ss(0.16, 0.0, np.hypot(c.u - 0.45, (c.v - 0.55) * 0.8) + 0.12 * (c.n(0.05, 7) - 0.5))
        return mix(rgb, "COAL", burn * 0.95)
    S.box((X + 0.05, Y, Q), (0.10, 0.82, 0.66), "metal", paint=GREYP, amount=0.5, skip="-x", decal=inside, dens=1.5)
    for (dy, dz, sy, sz) in ((0.40, 0, 0.03, 0.68), (-0.40, 0, 0.03, 0.68), (0, 0.325, 0.80, 0.03), (0, -0.325, 0.80, 0.03)):
        S.box((X + 0.085, Y + dy, Q + dz), (0.17, sy, sz), "metal", paint=GREYP, amount=0.55, skip="-x", dens=1.2)

    def meter(c, rgb):
        if c.face != "+x":
            return rgb
        win = c.rect(0.03, 0.045, c.w - 0.03, 0.08)
        rgb = mix(rgb, "WHITEWASH_DARK", win)
        rgb = mix(rgb, "COAL", c.text("04713", 0.034, 0.05, 0.013, 0.004, int(c.P[0, 0, 2] * 100), 0.02))
        rgb = mix(rgb, "WHITEWASH_DARK", c.rect(0.045, 0.11, c.w - 0.045, 0.118))
        return mix(rgb, "SILICATE_LIGHT", c.rect(0.012, 0.012, 0.02, c.h * 0.7, 0.003) * 0.4)
    for z, a in ((4.95, 2), (4.77, -3)):
        S.box((X + 0.13, Y + 0.24, z), (0.09, 0.19, 0.14), "stuff", rot=(a, 0, 0), names="COAL TAR CINDER", dens=3.0, taper=A(0.9, 0.9), decal=meter, skip="-x")
    for i in range(6):                                         # plug fuses; one is missing, one is a nail
        z, y = 5.02 - 0.085 * i, Y - 0.06
        if i != 3:
            S.tube([(X + 0.10, y, z), (X + 0.135, y, z), (X + 0.14, y, z), (X + 0.165, y, z)], [0.032, 0.03, 0.02, 0.018], 7, "stuff", names="WALLPAPER_DARK WHITEWASH_DARK WHITEWASH_LIGHT", dens=2.4,
                   bias=0.6 if i != 4 else 0.1)
    S.box((X + 0.11, Y - 0.24, 4.72), (0.04, 0.17, 0.20), "stuff", names="COAL TAR CINDER", dens=2.2, skip="-x")      # knife switch
    for dz in (-0.05, 0.0, 0.05):
        beam(S, (X + 0.13, Y - 0.29, 4.72 + dz), (X + 0.20, Y - 0.17, 4.72 + dz), (0.006, 0.014), "metal", paint=("COPPER_DARK", "RUST"), amount=0.3, dens=2.5)
    beam(S, (X + 0.205, Y - 0.16, 4.63), (X + 0.205, Y - 0.16, 4.81), (0.02, 0.03), "stuff", names="COAL TAR CINDER", dens=2.2)

    def lid(c, rgb):
        if c.face == "-x":
            bolt = c.poly([(0.34, 0.14), (0.24, 0.37), (0.31, 0.37), (0.25, 0.56), (0.42, 0.31), (0.34, 0.31), (0.42, 0.14)])
            rgb = brushed(c, rgb, bolt, "OXIDE_RED", 0.95)
            rgb = brushed(c, rgb, c.text("НЕ ЛЕЗЬ", 0.10, 0.62, 0.052, 0.013, 14, 0.03), "TAR", 0.95)
        return rgb
    S.frame((X + 0.17, Y, Q + 0.34), (0, 0, 0))                # the lid hangs open on its left edge, one hinge gone
    S.B = turn(0, -163, 0) @ turn(-3.5, 0, 0)
    S.box((0, 0, -0.31), (0.012, 0.79, 0.62), "metal", paint=GREYP, amount=0.42, dens=1.5, decal=lid, j=0.004)
    S.frame()
    for z, w in ((5.03, 0.02), (4.88, 0.035), (4.62, -0.03)):  # cables in from the ceiling
        S.tube([(X + 0.05, Y + 0.41, z), (X + 0.03 + abs(w), Y + 0.55, z + w), (X + 0.02, 2.1, z + w * 2)], 0.013, 5, "stuff", names="COAL TAR CINDER", caps=False, dens=1.3)
    S.tube([(X + 0.10, Y - 0.41, 4.94), (X + 0.13, Y - 0.6, 4.95), (X + 0.10, Y - 0.8, 4.99), (X + 0.15, Y - 0.9, 5.05)], 0.011, 5, "stuff", names="COAL TAR CINDER", dens=1.5)
    S.tube([(X + 0.15, Y - 0.9, 5.05), (X + 0.175, Y - 0.94, 5.07)], 0.005, 4, "metal", paint=("COPPER_DARK", "COPPER_DARK"), amount=0.1, dens=2)


def den(S):
    pass
