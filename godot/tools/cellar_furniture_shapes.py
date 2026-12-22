"""The cellar's second-hand furniture (#659, stage 6): writing bureau, chest of drawers, TV on its cabinet, coat stand, chair,
buckets and the telephone on its shelf. They stand where the clean pack props stood; same rules as in cellar_props_shapes.py.

Each piece is built in its own frame: +x to its right as you face it from behind, +y up, +z = its front. `S.frame` turns it.
"""
import numpy as np
from cellar_props_kit import A, PAL, mix, n3, ramp, ss, turn
from cellar_props_shapes import CREAM, GREEN, GREYP, OXIDE, beam, bottle, newspaper, on_face

BOARD = "WOOD_DARK WOOD VARNISH DIRT STRAW"
CLOTH_KHAKI = "GUARD_BOOTS MUD GUARD_GREEN_DARK GUARD_GREEN DIRT"


# ================================================================ paint shared by the furniture

def chipped(c, rgb, much, seed, foot=0.35, cell=(0.10, 0.26, 0.10)):
    """Veneer lost down to the raw chipboard: from the floor up, from the edges in; a dark lip where it lifts."""
    q = c.n(cell, seed, 3) + foot * ss(0.55, 0.0, c.P[..., 1]) + 0.28 * ss(0.035, 0.0, c.edge)
    m = (q > 1.02 - much).astype(float)
    raw = ramp(0.42 + 0.5 * (c.n(0.018, seed + 1) - 0.5) + 0.45 * (c.fine - 0.5), BOARD.split())
    rgb = mix(rgb, raw, m)
    return mix(rgb, "MUD", np.clip(m - np.roll(m, 2, 0), 0, 1) * 0.8)


def handled(c, rgb, u, v, r=0.12, k=0.7):
    """The dark greasy patch round a handle."""
    return mix(rgb, "MUD", ss(r, 0.0, np.hypot((c.u - u) * 0.8, c.v - v) + 0.07 * (c.n(0.04, 3) - 0.5)) * k)


def scratched(c, rgb, n, colour, seed, long=0.12, wd=0.004):
    q = np.random.default_rng(seed)
    ln = []
    for _ in range(n):
        u, v, a, L = q.uniform(0, c.w), q.uniform(0, c.h), q.normal(0, 0.7), q.uniform(0.3, 1) * long
        ln.append([(u, v), (u + L * np.cos(a), v + L * np.sin(a))])
    return mix(rgb, colour, c.strokes(ln, wd) * (c.fine > 0.25) * 0.65)


def rings(c, rgb, spots, r=0.038):
    """White rings from hot glasses, dark ones from tins."""
    for i, (u, v) in enumerate(spots):
        gap = np.arctan2(c.v - v, c.u - u + 1e-6)
        m = c.ring(u, v, r * (1 + 0.15 * (i % 3)), 0.007) * (np.sin(gap * 1.0 + i * 2) > -0.75)
        rgb = mix(rgb, ("WHITEWASH_DARK", "MUD")[i % 2], m * 0.7)
    return rgb


def gap_lines(c, rgb, d=0.004):
    """The black joint round a door or a drawer front."""
    return mix(rgb, "COAL", (c.edge < d) * 0.8)


def knob(S, x, y, z, mat="stuff", r=0.017, n=7, **o):
    S.lathe((x, y, z), [(r * 0.5, 0), (r * 0.45, 0.010), (r, 0.018), (r * 0.9, 0.028), (r * 0.3, 0.032)], n, mat, axis=(0, 0, 1), dens=2.4, damp=0, dust=0.2, **o)


def leg(S, x, y, z, h, r=0.022, out=(0, 0), **o):
    """A thin turned leg, wider at the top, splayed; a brass cup on its foot."""
    S.tube([(x + out[0], 0.0, z + out[1]), (x + out[0] * 0.7, y - h * 0.72, z + out[1] * 0.7), (x, y, z)], [r * 0.55, r * 0.68, r], 6, "wood", tone="varnish", caps=False, **o)


def book(S, c, s, names, ry=0.0, rz=0.0):
    S.box(c, s, "stuff", names=names, rot=(0, ry, rz), j=0.002, dens=1.8, big=0.7, damp=0, dust=1.0,
          faces={k: ("paper", dict(names="WALLPAPER_DARK WALLPAPER WALLPAPER_LIGHT", folds=0, dust=0.4)) for k in (("+y", "-y") if s[1] > s[0] and s[1] > s[2] else ("+x", "-x"))})


# ================================================================ the bureau

def bureau(S):
    """A lacquered "sekretier": two doors below, a writing flap that no longer shuts, pigeon holes full of somebody's papers."""
    r = S.rng
    S.piece("bureau")
    S.frame((3.03, 0, -0.25), (0, 270, 0))
    W, B, F, Y0, Y1 = 0.455, -0.462, 0.005, 0.145, 1.085       # half width, back, front, underside, top
    D, zc = F - B, (F + B) / 2
    v = dict(tone="varnish", photo="rough_wood", size=1.7, wear=0.9, damp=0.8)

    def side(k):
        def f(c, rgb):
            if c.face not in ("+x", "-x"):
                return rgb
            rgb = chipped(c, rgb, 0.24, 400 + k)
            rgb = scratched(c, rgb, 16, "STRAW", 41 + k, 0.2)
            run = ss(0.62, 0.72, c.n((0.05, 0.9, 0.05), 405 + k, 2)) * ss(0.0, 0.25, c.v) * ss(c.h, c.h * 0.4, c.v)
            return mix(rgb, "MUD", run * 0.55)
        return f
    for k, x in ((0, -W + 0.011), (1, W - 0.011)):
        S.box((x, (Y0 + Y1) / 2, zc), (0.022, Y1 - Y0, D), "wood", skip="-y-z", decal=side(k), rot=(0, 0, r.normal(0, 0.25)), **v)

    def top(c, rgb):
        if c.face != "+y":
            return rgb
        rgb = chipped(c, rgb, 0.25, 410, 0)
        rgb = rings(c, rgb, [(0.19, 0.30), (0.27, 0.34), (0.70, 0.36), (0.62, 0.12)])
        burn = np.hypot(c.u - 0.47, (c.v - 0.40) * 1.4)
        rgb = mix(rgb, "COAL", ss(0.07, 0.03, burn + 0.04 * (c.n(0.03, 5) - 0.5)) * 0.85)          # something hot was put down here
        return scratched(c, rgb, 14, "STRAW", 44)
    S.box((0, Y1 + 0.004, zc + 0.004), (2 * W + 0.02, 0.024, D + 0.012), "wood", j=0.003, skip="-y-z", decal=top, **v)
    S.box((0, Y0 + 0.011, zc), (2 * W - 0.04, 0.022, D), "wood", tone="dark", skip="-y-z")
    # the open upper part
    S.box((0, 0.80, zc - 0.01), (2 * W - 0.04, 0.02, D - 0.03), "wood", skip="-z", tone="brown", damp=0)
    S.box((0, 0.94, B + 0.012), (2 * W - 0.04, 0.27, 0.012), "stuff", names="WOOD_DARK WOOD DIRT STRAW", skip="-z-y+y", damp=0, decal=lambda c, rgb: scratched(c, rgb, 8, "WALLPAPER_LIGHT", 3))
    S.box((0.02, 0.945, zc - 0.07), (0.86, 0.013, 0.24), "wood", rot=(0, 0, -1.2), tone="brown", skip="-z", damp=0)
    for x, y, h in ((-0.17, 0.873, 0.135), (0.15, 0.873, 0.125), (0.15, 1.005, 0.12)):
        S.box((x, y, zc - 0.07), (0.013, h, 0.23), "wood", rot=(0, 0, r.normal(0, 1.5)), tone="brown", skip="-z", damp=0)
    for i, (x, h, t, n) in enumerate(((-0.40, 0.115, 0.022, "BRICK_SOOT GUARD_RIBBON OXIDE_RED"), (-0.372, 0.100, 0.028, "GUARD_OLD_COAT_DARK GUARD_OLD_COAT GUARD_OLD_CAP_TOP"), (-0.34, 0.118, 0.018, "MUD WOOD_DARK WOOD"),
                                      (-0.316, 0.105, 0.024, "OIL_GREEN_DARK GAS_BOTTLE_GREEN PAINT_GREEN_FADED"), (-0.262, 0.112, 0.024, "WALLPAPER_DARK WALLPAPER WALLPAPER_LIGHT"))):
        book(S, (x, 0.812 + h / 2, zc - 0.05 + r.normal(0, 0.01)), (t, h, 0.15), n, rz=(0, 0, -2, -4, -19)[i])
    for i in range(5):                                         # bills, tied up and stuffed in
        S.box((-0.02 + r.normal(0, 0.02), 0.817 + 0.014 * i, zc - 0.03 + r.normal(0, 0.012)), (0.20, 0.010, 0.14), "paper", rot=(0, r.normal(0, 7), r.normal(0, 1.5)), dens=1.8, damp=0, skip="-y-z")
    S.box((0.30, 0.875, zc - 0.05), (0.21, 0.125, 0.15), "stuff", names="WOOD_DARK WOOL_DARK WALLPAPER", rot=(0, 6, 0), skip="-y-z", dens=1.5, damp=0,
          decal=on_face("+z", lambda c, rgb: mix(rgb, "TAR", c.text("ЧЕКИ", 0.045, 0.045, 0.026, 0.006, 8) * 0.85)))                                                            # a shoe box
    for i, (x, h) in enumerate(((-0.36, 0.07), (-0.24, 0.045), (0.27, 0.06))):
        S.box((x, 0.955 + h / 2, zc - 0.06), (0.17, h, 0.13), "paper", rot=(0, r.normal(0, 9), 0), dens=1.6, skip="-y-z", damp=0, names="WALLPAPER_DARK WALLPAPER WALLPAPER_LIGHT WALLPAPER_LIGHT")
    S.lathe((0.03, 0.952, zc - 0.04), [(0.032, 0), (0.035, 0.005), (0.035, 0.075), (0.031, 0.075), (0.028, 0.02), (0.004, 0.018)], 8, "metal", paint=GREYP, amount=0.5, dens=2.2, caps=False, damp=0)          # tin of pencils
    for a, b, n in ((-0.012, 0.01, OXIDE), (0.013, 0.006, GREEN), (0.002, -0.012, CREAM)):
        S.tube([(0.03 + a * 0.3, 0.965, zc - 0.04), (0.03 + a * 2.4, 1.068, zc - 0.04 + b * 2)], 0.0045, 4, "metal", paint=n, amount=0.15, dens=2, damp=0)

    # the flap: open for good, one stay replaced by wire
    def flap(c, rgb):
        if c.face == "+y":
            leather = c.rect(0.07, 0.05, c.w - 0.07, c.h - 0.07, 0.006)
            skin = ramp(0.45 + 0.6 * (c.n(0.14, 421, 3) - 0.5) + 0.2 * (c.fine - 0.5), "TAR OIL_GREEN_DARK GAS_BOTTLE_GREEN PAINT_GREEN_FADED".split())
            hole = (c.n(0.07, 422, 3) + 0.25 * ss(0.05, 0, np.abs(c.u - 0.45) - 0.12) * ss(0.1, 0.3, c.v) > 0.80).astype(float)
            rgb = mix(rgb, skin, leather * (1 - hole))
            rgb = mix(rgb, "WOOL_DARK", (c.rect(0.06, 0.04, c.w - 0.06, c.h - 0.06, 0.006) - leather) * 0.8)
            rgb = mix(rgb, "GUARD_ARMBAND", ss(0.055, 0.025, np.hypot(c.u - 0.70, c.v - 0.30) + 0.05 * (c.n(0.025, 9) - 0.5)) * 0.85)       # spilt ink
            rgb = rings(c, rgb, [(0.22, 0.18), (0.30, 0.24), (0.18, 0.34)])
            return scratched(c, rgb, 18, "WALLPAPER_LIGHT", 47)
        if c.face == "+z":
            return chipped(c, rgb, 0.5, 424, 0)
        return rgb
    S.box((0.0, 0.795, 0.235), (2 * W - 0.05, 0.020, 0.455), "wood", rot=(1.6, 0, 0.9), decal=flap, dens=1.25, **dict(v, damp=0))
    S.tube([(-W + 0.035, 1.02, F - 0.02), (-W + 0.035, 0.80, 0.33)], 0.005, 4, "metal", paint=("GUARD_BRASS", "RUST"), amount=0.5, dens=1.8, solid=False)
    S.tube([(W - 0.035, 1.03, F - 0.02), (W - 0.03, 0.905, 0.17), (W - 0.04, 0.80, 0.34)], 0.003, 4, "metal", amount=0.9, dens=1.8, solid=False)
    # left on it: a notebook, a pencil stub, reading glasses in a case, an ashtray
    S.box((-0.12, 0.812, 0.22), (0.17, 0.010, 0.21), "paper", rot=(1.6, 14, 1), dens=2.2, damp=0, folds=0,
          decal=on_face("+y", lambda c, rgb: mix(rgb, "GUARD_ARMBAND", c.strokes([[(0.02, v), (0.02 + w, v + 0.003)] for v, w in ((0.03, 0.10), (0.052, 0.12), (0.075, 0.07), (0.098, 0.11), (0.12, 0.05))], 0.005) * 0.7)))
    S.tube([(0.005, 0.810, 0.17), (0.10, 0.812, 0.205)], 0.0045, 4, "wood", tone="red", dens=2.4, damp=0)
    S.lathe((0.24, 0.800, 0.19), [(0.05, 0), (0.058, 0.006), (0.062, 0.026), (0.054, 0.026), (0.045, 0.010), (0.004, 0.009)], 8, "metal", paint=("GLASS_BLOCK", "GLASS_DIRTY"), amount=0.1, dens=2.2, caps=False, damp=0,
            decal=lambda c, rgb: mix(rgb, "CINDER", ss(0.55, 0.8, c.v / c.h) * 0.9))
    for a in (20, 130, 250):
        S.tube([(0.24 + 0.012 * np.cos(np.radians(a)), 0.813, 0.19 + 0.012 * np.sin(np.radians(a))), (0.24 + 0.056 * np.cos(np.radians(a + 25)), 0.829, 0.19 + 0.056 * np.sin(np.radians(a + 25)))], 0.0045, 4, "paper", names="WALLPAPER WHITEWASH_LIGHT", dens=2.4, folds=0, damp=0)

    # doors below: the left one hangs, the right one has a glass-headed knob from another cupboard
    def door(k):
        def f(c, rgb):
            if c.face != "+z":
                return rgb
            rgb = chipped(c, rgb, 0.30 + 0.05 * k, 430 + k, 0.42)
            u = c.w - 0.045 if k == 0 else 0.045
            rgb = handled(c, rgb, u, 0.20, 0.17)
            if k == 0:
                rgb = mix(rgb, "COAL", np.maximum(c.disc(u, 0.29, 0.007), c.rect(u - 0.003, 0.29, u + 0.003, 0.31)))
                rgb = mix(rgb, "TAR", c.text("ВХ N 7", 0.06, 0.10, 0.028, 0.006, 5) * 0.55)
            else:
                rgb = mix(rgb, "WALLPAPER_LIGHT", c.rect(0.19, 0.10, 0.33, 0.20, 0.008) * (c.n(0.03, 6) < 0.72) * 0.85)            # what is left of a sticker
                rgb = mix(rgb, "OXIDE_RED", c.rect(0.20, 0.115, 0.32, 0.14, 0.004) * (c.n(0.03, 6) < 0.70) * 0.7)
            rgb = scratched(c, rgb, 12, "STRAW", 61 + k)
            return gap_lines(c, rgb)
        return f
    S.box((0, 0.47, F - 0.03), (2 * W - 0.05, 0.62, 0.012), "stuff", names="COAL MUD TAR", skip="-z")
    S.box((-0.219, 0.472, F + 0.004), (0.424, 0.60, 0.020), "wood", rot=(0, -2.2, -1.1), skip="-z", decal=door(0), **v)
    S.box((0.218, 0.476, F + 0.003), (0.424, 0.612, 0.020), "wood", rot=(0, 0.3, 0.4), skip="-z", decal=door(1), **v)
    knob(S, -0.05, 0.575, F + 0.016, "metal", paint=("GUARD_BRASS", "RUST"), amount=0.35)
    knob(S, 0.052, 0.578, F + 0.012, "stuff", r=0.02, names="GLASS_DIRTY GLASS_BLOCK PLASTER")
    # legs: three of its own, two bricks for the fourth
    S.box((0, 0.13, zc), (2 * W - 0.10, 0.04, D - 0.08), "wood", tone="dark", skip="+y")
    leg(S, -W + 0.08, 0.13, F - 0.07, 0.13, out=(-0.03, 0.03))
    leg(S, -W + 0.08, 0.13, B + 0.07, 0.13, out=(-0.03, -0.0))
    leg(S, W - 0.08, 0.13, B + 0.07, 0.13, out=(0.03, -0.0))
    S.box((W - 0.12, 0.034, F - 0.09), (0.25, 0.066, 0.12), "brick", rot=(0, 9, 0), j=0.005, skip="-y")
    S.box((W - 0.13, 0.098, F - 0.10), (0.24, 0.062, 0.115), "brick", rot=(0, -5, 0), j=0.005, skip="-y")
    S.frame()


# ================================================================ the chest of drawers

def chest(S):
    """Four drawers under many coats of white oil paint, now yellow and coming off in scales; no two handles the same."""
    r = S.rng
    S.piece("chest")
    S.frame((-1.2, 0, 3.25), (0, 180.6, 0))
    W, B, F = 0.435, -0.235, 0.205
    p = dict(tone="brown", paint=("WALLPAPER_LIGHT", "WALLPAPER"), photo="rough_wood")

    def flank(c, rgb):
        if c.face not in ("+x", "-x"):
            return rgb
        rgb = scratched(c, rgb, 14, "WOOD_DARK", 71 + (c.face == "+x"), 0.22)
        return mix(rgb, "WOOD", ss(0.58, 0.75, c.n((0.05, 1.2, 0.05), 441, 2)) * 0.45)
    S.box((0, 0.53, (B + F) / 2), (2 * W, 0.84, F - B), "wood", j=0.003, skip="-y-z+y+z", peel=0.46, decal=flank, **p)
    S.box((0, 0.53, F - 0.012), (2 * W - 0.05, 0.83, 0.010), "stuff", names="COAL MUD TAR", skip="-z-y+y")
    for x in (-W + 0.014, W - 0.014):
        S.box((x, 0.53, F), (0.03, 0.84, 0.014), "wood", skip="-z", peel=0.7, **p)
    S.box((0, 0.135, F), (2 * W - 0.05, 0.05, 0.016), "wood", skip="-z", peel=0.75, **p)

    def top(c, rgb):
        if c.face != "+y":
            return rgb
        rgb = rings(c, rgb, [(0.22, 0.20), (0.60, 0.30), (0.68, 0.27)], 0.045)
        rgb = mix(rgb, "TAR", ss(0.62, 0.70, c.n(0.2, 451, 3)) * 0.65)
        return scratched(c, rgb, 16, "WOOD_DARK", 73)
    S.box((0, 0.966, (B + F) / 2 + 0.006), (2 * W + 0.03, 0.030, F - B + 0.03), "wood", j=0.004, skip="-y-z", rot=(0, 0, -0.3), peel=0.5, decal=top, damp=0, dens=1.2, **p)

    def face(k):
        def f(c, rgb):
            if c.face != "+z":
                return rgb
            inn = c.rect(0.035, 0.03, c.w - 0.035, c.h - 0.03, 0.002)
            ed = inn - c.rect(0.043, 0.038, c.w - 0.043, c.h - 0.038, 0.002)
            rgb = mix(rgb, "WOOD_DARK", ed * 0.7)
            for u in (0.20, c.w - 0.20):
                rgb = handled(c, rgb, u, c.h * 0.55, 0.10, 0.75)
            rgb = mix(rgb, "COAL", np.maximum(c.disc(c.w / 2 + 0.004 * k, c.h * 0.36, 0.008), c.rect(c.w / 2 - 0.003 + 0.004 * k, c.h * 0.36, c.w / 2 + 0.003 + 0.004 * k, c.h * 0.36 + 0.022)))
            rgb = scratched(c, rgb, 9, "WOOD_DARK", 80 + k)
            if k == 1:                                         # somebody labelled it once
                rgb = mix(rgb, "WALLPAPER_DARK", c.rect(0.36, 0.05, 0.36 + 0.13, 0.095, 0.004) * 0.9)
                rgb = mix(rgb, "TAR", c.text("ГВОЗДИ", 0.366, 0.06, 0.0145, 0.004, 6, 0.02))
            if k == 3:
                rgb = mix(rgb, "MUD", c.strokes([[(0.62, 0.02), (0.60, 0.09), (0.64, 0.13), (0.61, c.h)]], 0.007) * 0.9)             # split
            return gap_lines(c, rgb)
        return f
    y = 0.165
    out = (0.0, 0.055, 0.004, 0.012)                           # how far each drawer sticks out, bottom to top
    tilt = (0.3, -1.6, 0.5, -0.4)
    for k, h in enumerate((0.225, 0.205, 0.19, 0.165)):
        z = F + 0.006 + out[k]
        S.box((r.normal(0, 0.002), y + h / 2, z), (2 * W - 0.055, h - 0.009, 0.020), "wood", rot=(0, tilt[k] * 0.8, tilt[k] * 0.35), skip="-z", decal=face(k), peel=(0.60, 0.44, 0.34, 0.42)[k], dens=1.15, **p)
        if out[k] > 0.03:
            for x in (-W + 0.045, W - 0.045):
                S.box((x, y + h / 2 - 0.012, z - 0.035), (0.012, h - 0.05, 0.05), "wood", tone="fresh", skip="-z-y")
        for i, x in enumerate((-0.21, 0.21)):
            hy = y + h * 0.47
            if (k, i) == (3, 1):                               # gone: a loop of wire through the holes
                S.tube([(x - 0.03, hy, z + 0.008), (x - 0.027, hy - 0.035, z + 0.028), (x + 0.025, hy - 0.032, z + 0.028), (x + 0.03, hy, z + 0.008)], 0.0028, 4, "metal", dens=2, caps=False, solid=False)
            elif (k, i) == (0, 0):
                pass                                           # gone altogether: the grease patch is left
            elif (k, i) == (2, 0):
                knob(S, x, hy, z + 0.008, "wood", r=0.02, tone="fresh")
            else:                                              # stamped shell handles
                S.box((x, hy + 0.008, z + 0.013), (0.095, 0.034, 0.010), "metal", rot=(0, 0, r.normal(0, 4)), paint=("GUARD_BRASS", "RUST"), amount=0.45, dens=2.4, skip="-z", damp=0)
                S.box((x, hy - 0.010, z + 0.024), (0.080, 0.010, 0.022), "metal", rot=(14, 0, r.normal(0, 4)), paint=("GUARD_BRASS", "RUST"), amount=0.35, dens=2.4, skip="-z", damp=0)
        y += h
    # a sleeve caught in the drawer that does not shut

    def sleeve(c, rgb):
        rgb = mix(rgb, "GUARD_OLD_COAT", ((c.v % 0.036) < 0.015) * 0.85)
        e = np.minimum(c.u, c.w - c.u) + 0.01 * (c.n(0.03, 5, 2, True) - 0.7)
        return rgb, ((e > 0) & (c.h - c.v > 0.03 * c.n(0.02, 6, 1, True))).astype(float)
    S.grid([[(0.08 + 0.10 * k / 3 + 0.012 * np.sin(i), yy, zz + 0.006 * np.sin(k * 2.2 + i)) for k in range(4)] for i, (yy, zz) in enumerate(((0.585, F + 0.035), (0.592, F + 0.066), (0.56, F + 0.083), (0.49, F + 0.080), (0.42, F + 0.078)))],
           "cloth", layer="cut", names="WALLPAPER_DARK WHITEWASH_DARK PLASTER WHITEWASH_LIGHT", dens=1.8, decal=sleeve, damp=0.2)
    S.box((0, 0.105, (B + F) / 2), (2 * W - 0.02, 0.03, F - B - 0.02), "wood", tone="dark", skip="+y")
    for x, z, h in ((-W + 0.05, F - 0.045, 0.11), (W - 0.05, F - 0.045, 0.11), (-W + 0.05, B + 0.04, 0.11), (W - 0.05, B + 0.04, 0.11)):
        S.lathe((x, 0, z), [(0.020, 0), (0.030, 0.03), (0.034, 0.06), (0.022, 0.085), (0.03, h)], 7, "wood", caps=False, peel=0.8, **p)
    # on top: a tin of nails, a candle end in a jar lid, matches
    S.lathe((0.30, 0.981, -0.02), [(0.05, 0), (0.052, 0.004), (0.052, 0.07), (0.047, 0.07), (0.044, 0.045), (0.004, 0.05)], 9, "metal", paint=OXIDE, amount=0.5, dens=2, caps=False, damp=0,
            decal=lambda c, rgb: mix(rgb, "WALLPAPER_LIGHT", c.rect(0.06, c.h * 0.12, 0.17, c.h * 0.4, 0.004) * 0.7))
    S.lathe((-0.24, 0.981, 0.09), [(0.042, 0), (0.044, 0.010), (0.038, 0.011), (0.014, 0.012), (0.013, 0.045), (0.010, 0.052), (0.002, 0.050)], 8, "stuff", names="WALLPAPER_DARK WHITEWASH_DARK WHITEWASH_LIGHT", dens=2.4, caps=False, damp=0)
    S.box((-0.12, 0.990, 0.12), (0.055, 0.016, 0.036), "paper", rot=(0, 34, 0), names="WALLPAPER_DARK WALLPAPER WALLPAPER_LIGHT", folds=0, dens=2.6, damp=0, skip="-y",
          decal=on_face("+y", lambda c, rgb: mix(rgb, "GUARD_RIBBON", c.rect(0.006, 0.006, c.w - 0.006, 0.024) * 0.8)))
    S.frame()


# ================================================================ the TV on its cabinet

def television(S):
    """A valve set that weighs forty kilos, on a little cabinet that was never made for it."""
    r = S.rng
    S.piece("television")
    S.frame((0.98, 0, 3.22), (0, 176, 0))
    v = dict(tone="dark", photo="rough_wood", size=1.5, wear=0.9)
    W, B, F, T = 0.412, -0.205, 0.225, 0.555

    def panels(k):
        def f(c, rgb):
            if c.face in ("+x", "-x", "+z"):
                rgb = chipped(c, rgb, 0.27, 460 + k, 0.45)
                rgb = scratched(c, rgb, 10, "STRAW", 90 + k)
            if k in (1, 2) and c.face == "+z":
                m = c.strokes([[(0.05 + 0.04 * i, 0.04), (0.05 + 0.04 * i, c.h - 0.04)] for i in range(8)], 0.007)       # pressed-in grooves
                rgb = mix(rgb, "COAL", m * 0.6)
                rgb = handled(c, rgb, c.w - 0.03 if k == 1 else 0.03, 0.14, 0.12)
                rgb = gap_lines(c, rgb)
            return rgb
        return f
    S.box((0, 0.325, (B + F) / 2), (2 * W, 0.42, F - B), "wood", j=0.003, skip="-y-z+y+z", decal=panels(0), **v)
    S.box((0, 0.325, F - 0.02), (2 * W - 0.04, 0.42, 0.01), "stuff", names="COAL MUD TAR", skip="-z")
    S.box((-0.200, 0.322, F + 0.002), (0.395, 0.395, 0.018), "wood", rot=(0, 0.4, 0.6), skip="-z", decal=panels(1), **v)
    S.box((0.205, 0.318, F + 0.014), (0.395, 0.395, 0.018), "wood", rot=(0, 5, -1.3), skip="-z", decal=panels(2), **v)
    knob(S, -0.03, 0.375, F + 0.012, "stuff", r=0.015, names="MUD COAL TAR")
    knob(S, 0.045, 0.372, F + 0.008, "stuff", r=0.015, names="MUD COAL TAR")

    def top(c, rgb):
        return rings(c, chipped(c, rgb, 0.3, 465, 0), [(0.08, 0.36), (0.74, 0.35)]) if c.face == "+y" else rgb
    S.box((0, T - 0.012, (B + F) / 2 + 0.006), (2 * W + 0.02, 0.026, F - B + 0.03), "wood", j=0.004, rot=(0, 0, 0.5), skip="-y-z", decal=top, damp=0, **v)
    for x, z in ((-W + 0.06, F - 0.05), (W - 0.06, F - 0.05), (-W + 0.06, B + 0.05), (W - 0.06, B + 0.05)):
        leg(S, x, 0.12, z, 0.12, 0.02, (0.02 if x > 0 else -0.02, 0.0))
    # the set
    S.frame(S.at + S.B @ A(-0.03, 0, 0), (0, 171, 0.5))
    X, Y, H, zf = 0.33, T + 0.005, 0.41, 0.17

    def case(c, rgb):
        if c.face == "+y":
            rgb = rings(c, rgb, [(0.45, 0.20)], 0.055)
            return scratched(c, rgb, 10, "STRAW", 96)
        if c.face in ("+x", "-x"):
            slots = c.rect(c.w * 0.25, 0.08, c.w * 0.8, 0.30) * ((c.v * 42) % 1 < 0.4)
            rgb = mix(rgb, "COAL", slots * 0.85)
            return chipped(c, rgb, 0.18, 470, 0)
        return rgb
    S.box((0, Y + H / 2, 0.0), (2 * X, H, 2 * zf - 0.03), "wood", tone="varnish", photo="rough_wood", size=1.6, wear=0.9, j=0.002, skip="-y+z", decal=case, damp=0, dens=1.2)
    S.box((-0.02, Y + H * 0.45, -zf - 0.025), (0.40, 0.28, 0.08), "stuff", names="COAL TAR SOOT", skip="+z", damp=0)

    def front(c, rgb):
        if c.face != "+z":
            return rgb
        fr = c.rect(0.022, 0.022, c.w - 0.022, c.h - 0.022, 0.001)
        rgb = mix(rgb, "WOOD_DARK", 1 - fr)
        px = c.w - 0.175                                       # the panel right of the screen
        pan = c.rect(px, 0.03, c.w - 0.03, c.h - 0.03)
        rgb = mix(rgb, ramp(0.5 + 0.5 * (c.n(0.07, 5) - 0.5) + 0.25 * (c.fine - 0.5), ["DIRT", "WOOL_DARK", "WHITEWASH_DARK"]), pan)
        cloth = c.rect(px + 0.012, 0.235, c.w - 0.042, c.h - 0.045)
        rgb = mix(rgb, "WOOD_DARK", cloth * 0.9)
        rgb = mix(rgb, "COAL", cloth * (((c.u * 105) % 1) < 0.45) * 0.8)
        for v0 in (0.085, 0.175):
            u0 = px + 0.072
            a = np.arctan2(c.v - v0, c.u - u0)
            d = np.hypot(c.u - u0, c.v - v0)
            rgb = mix(rgb, "MUD", ((d < 0.049) & (d > 0.040) & (np.sin(a * 6) > 0.35)) * 0.85)                             # channel marks
        return mix(rgb, "MUD", ss(0.7, 0.85, c.n(0.06, 8, 2)) * 0.5)
    S.box((0, Y + H / 2, zf - 0.012), (2 * X, H, 0.024), "stuff", names="COAL TAR MUD", skip="-z", dens=1.9, damp=0, dust=0.3, decal=front)
    # the bulging tube, dusty, wiped once with a sleeve, cracked at one corner
    n, sx, sy, cx, cy = 6, 0.215, 0.160, -0.083, Y + H * 0.51

    def glass(c, rgb):
        u, w = c.u / c.w * 2 - 1, c.v / c.h * 2 - 1
        rgb = ramp(0.35 + 0.35 * (1 - np.hypot(u, w) * 0.7) + 0.35 * (c.n(0.12, 481, 3) - 0.5) + 0.1 * (c.fine - 0.5), "COAL CAB_GLASS GLASS_DIRTY FLOOR_DARK ETERNIT_DARK".split())
        wipe = ss(0.16, 0.08, np.abs((w + 0.15) + 0.35 * (u - 0.1) ** 2 - 0.15 * u) * 0.5 + 0.1 * (c.n((0.15, 0.02, 0.15), 7) - 0.5)) * ss(0.85, 0.55, np.abs(u))
        dusty = np.clip(0.55 * (1 - wipe) + 0.35 * ss(0.3, 1.0, w), 0, 1) * (0.55 + 0.6 * (c.n(0.05, 9) - 0.3))
        rgb = mix(rgb, "WHITEWASH_DARK", dusty * 0.5)
        crack = c.strokes([[(c.w, c.h * 0.78), (c.w * 0.86, c.h * 0.70), (c.w * 0.80, c.h * 0.52), (c.w * 0.62, c.h * 0.44)], [(c.w * 0.86, c.h * 0.70), (c.w * 0.72, c.h * 0.80), (c.w * 0.68, c.h)], [(c.w * 0.8, c.h * 0.52), (c.w * 0.9, c.h * 0.36)]], 0.004)
        rgb = mix(rgb, "WHITEWASH_LIGHT", crack * 0.75)
        rgb = mix(rgb, "PLASTER", ss(0.10, 0.04, np.hypot(u + 0.55, (w + 0.6) * 1.2) * 0.5) * 0.45)                         # the room's light on the bulge
        corner = (np.abs(u) ** 5 + np.abs(w) ** 5) > 0.93
        return mix(rgb, "COAL", corner * 1.0)
    S.grid([[(cx + sx * (2 * k / n - 1), cy + sy * (1 - 2 * i / n), zf + 0.001 + 0.034 * (1 - (2 * k / n - 1) ** 2) ** 0.7 * (1 - (2 * i / n - 1) ** 2) ** 0.7) for k in range(n + 1)] for i in range(n + 1)], "stuff", dens=2.0, damp=0, dust=0, decal=glass)
    for s in ((cx, cy + sy + 0.009, 2 * sx + 0.034, 0.018), (cx, cy - sy - 0.009, 2 * sx + 0.034, 0.018), (cx - sx - 0.009, cy, 0.018, 2 * sy + 0.034), (cx + sx + 0.009, cy, 0.018, 2 * sy + 0.034)):
        S.box((s[0], s[1], zf + 0.006), (s[2], s[3], 0.018), "metal", paint=("SILICATE_LIGHT", "WHITEWASH_DARK"), amount=0.4, dens=1.8, skip="-z", damp=0)
    for y0, a in ((0.085, 20), (0.175, -50)):
        S.tube([(X - 0.103, Y + H - y0, zf), (X - 0.103, Y + H - y0, zf + 0.022)], [0.036, 0.031], 9, "stuff", names="COAL TAR CINDER", dens=2.4, damp=0,
               decal=lambda c, rgb, a=a: mix(rgb, "WHITEWASH_LIGHT", c.poly([(c.w / 2 + 0.026 * np.cos(np.radians(a)) + 0.004, c.h / 2 + 0.026 * np.sin(np.radians(a))), (c.w / 2, c.h / 2 - 0.004), (c.w / 2, c.h / 2 + 0.004)])) if c.face == "cap1" else rgb)
    # indoor aerial: a bent coat-hanger wire in a lump of plaster
    S.lathe((0.13, Y + H, -0.02), [(0.045, 0), (0.042, 0.02), (0.018, 0.034), (0.004, 0.036)], 7, "concrete", dens=1.8, damp=0, caps=False)
    S.tube([(0.13, Y + H + 0.03, -0.02), (0.02, Y + H + 0.17, -0.04), (-0.12, Y + H + 0.27, -0.02), (-0.15, Y + H + 0.25, -0.02)], 0.0032, 4, "metal", dens=1.6, solid=False, caps=False)
    S.tube([(0.13, Y + H + 0.03, -0.02), (0.20, Y + H + 0.20, 0.0), (0.24, Y + H + 0.24, 0.0)], 0.0032, 4, "metal", dens=1.6, solid=False, caps=False)
    S.frame()


# ================================================================ coat stand, chair, buckets

def coat_stand(S):
    """Bentwood, mended with tape, a quilted work jacket and a cap left on it."""
    r = S.rng
    S.piece("coat_stand")
    S.frame((-2.15, 0, 3.2), (0.7, 24, -1.1))
    w = dict(tone="varnish", photo="rough_wood", dens=1.2)
    S.lathe((0, 0.16, 0), [(0.030, 0), (0.032, 0.05), (0.024, 0.09), (0.027, 0.35), (0.023, 0.95), (0.030, 1.18), (0.021, 1.24), (0.024, 1.46), (0.034, 1.49), (0.030, 1.53), (0.012, 1.56), (0.005, 1.585)], 7, "wood", caps=False,
            decal=lambda c, rgb: mix(scratched(c, rgb, 20, "STRAW", 101, 0.09), "TAR", ((c.v > 0.72) & (c.v < 0.80 + 0.01 * np.sin(c.u * 60))) * 0.9), **w)
    for i in range(4):                                         # feet
        a = np.radians(90 * i + 8)
        d = A(np.cos(a), 0, np.sin(a))
        S.tube([d * 0.02 + A(0, 0.40, 0), d * 0.06 + A(0, 0.27, 0), d * 0.15 + A(0, 0.13, 0), d * 0.255 + A(0, 0.055 if i != 2 else 0.05, 0), d * 0.275 + A(0, 0.012, 0)], [0.012, 0.015, 0.016, 0.015, 0.012], 5, "wood", **w)
    S.tube([(0.135 * np.cos(t), 0.150, 0.135 * np.sin(t)) for t in np.arange(12) * np.pi / 6], 0.009, 4, "wood", closed=True, **w)
    for i in range(6):                                         # hooks, one snapped off
        a = np.radians(60 * i + 15)
        d = A(np.cos(a), 0, np.sin(a))
        q = [d * 0.022 + A(0, 1.40, 0), d * 0.10 + A(0, 1.445, 0), d * 0.185 + A(0, 1.53, 0), d * 0.215 + A(0, 1.615, 0), d * 0.185 + A(0, 1.655, 0)]
        S.tube(q[:3] if i == 4 else q, [0.010, 0.010, 0.009] + ([] if i == 4 else [0.008, 0.011]), 5, "wood", capmat=("wood", dict(tone="fresh")) if i == 4 else None, **w)
    # the jacket: quilted cotton, a torn pocket with the wadding out; hangs by its loop from one hook
    a = np.radians(315)
    hx, hz = 0.155 * np.cos(a), 0.155 * np.sin(a)
    S.frame(S.at + S.B @ A(hx, 0, hz), (0, 24 - 315 + 90, 2.5))

    def jacket(c, rgb):
        if c.face != "skin":
            return rgb
        q = (c.u / c.w * 22) % 1
        rgb = mix(rgb, "GUARD_BOOTS", ss(0.16, 0.05, np.abs(q - 0.5)) * ss(0.10, 0.2, c.v) * 0.75)         # rows of stitching
        rgb = mix(rgb, "DIRT", ss(0.25, 0.5, np.abs(q - 0.5)) * (c.n(0.06, 5) > 0.55) * 0.4)
        torn = (c.n(0.05, 491, 2) > 0.83) * ss(0.2, 0.3, c.v)
        rgb = mix(rgb, "WALLPAPER_LIGHT", torn * 0.8)
        greasy = ss(0.55, 0.75, c.n(0.18, 493, 3))
        return mix(rgb, "COAL", greasy * 0.45)
    prof = [(0.142, 0.80), (0.150, 0.83), (0.142, 1.00), (0.132, 1.16), (0.140, 1.32), (0.125, 1.41), (0.075, 1.455), (0.045, 1.47), (0.052, 1.50)]
    S.tube([(0.006 * np.sin(y * 9), y, 0.012 * np.sin(y * 5)) for _, y in reversed(prof)], [q for q, _ in reversed(prof)], 10, "cloth", squash=A(1, 1, 0.52), bump=0.014, names=CLOTH_KHAKI, dens=1.35, damp=0, decal=jacket, capmat=("stuff", dict(names="COAL MUD")))
    for s in (-1, 1):
        S.tube([(s * 0.115, 1.405, 0.0), (s * 0.158, 1.30, 0.012), (s * 0.166, 1.10, 0.02 + 0.01 * s), (s * 0.160, 0.92, 0.035), (s * 0.158, 0.845, 0.04)], [0.036, 0.050, 0.047, 0.042, 0.043], 7, "cloth", names=CLOTH_KHAKI, bump=0.008, squash=A(0.8, 1, 1), dens=1.35, damp=0,
               decal=jacket, capmat=("stuff", dict(names="COAL MUD")))
    S.frame((-2.15, 0, 3.2), (0.7, 24, -1.1))
    # a fur cap pulled over the top, one ear flap down
    S.lathe((0.004, 1.665, 0.006), [(0.088, 0), (0.098, 0.03), (0.092, 0.07), (0.060, 0.115), (0.004, 0.125)], 9, "cloth", bump=0.008, names="GUARD_BOOTS GUARD_HAT_TOP GUARD_FUR_DARK GUARD_FUR", dens=1.7, damp=0, capmat=("stuff", dict(names="COAL MUD")), axis=(0.10, 1, 0.06))
    S.box((0.092, 1.655, 0.01), (0.022, 0.115, 0.085), "cloth", rot=(4, 0, 9), names="GUARD_BOOTS GUARD_HAT_TOP GUARD_FUR_DARK GUARD_FUR", j=0.006, dens=1.7, damp=0)
    S.frame()


def chair(S):
    """A kitchen chair: seat in torn oilcloth with the stuffing out, one stretcher replaced by a stick and wire."""
    r = S.rng
    S.piece("chair")
    S.frame((-0.6, 0, 0.6), (0, 215, 0))
    w = dict(tone="varnish", paint=("WALLPAPER_LIGHT", "WALLPAPER"), photo="rough_wood", peel=0.86, dens=1.25)
    for s in (-1, 1):
        S.tube([(s * 0.205, 0, 0.185), (s * 0.190, 0.25, 0.180), (s * 0.182, 0.45, 0.172)], [0.013, 0.017, 0.020], 5, "wood", caps=False, **w)
        S.tube([(s * 0.195, 0, -0.205), (s * 0.182, 0.25, -0.190), (s * 0.178, 0.47, -0.180), (s * 0.186, 0.72, -0.196), (s * 0.192 + (0.006 if s > 0 else 0), 0.945 - (0.012 if s > 0 else 0), -0.225)], [0.013, 0.017, 0.019, 0.016, 0.013], 5, "wood", **w)
    for y, z0, z1 in ((0.415, 0.172, 0.172), (0.415, -0.18, -0.18)):
        S.box((0, y, z0), (0.345, 0.055, 0.02), "wood", rot=(0, 0, r.normal(0, 0.5)), **w)
    for s in (-1, 1):
        S.box((s * 0.182, 0.415, -0.004), (0.02, 0.055, 0.335), "wood", **w)
        S.tube([(s * 0.192, 0.19 + 0.012 * s, 0.178), (s * 0.186, 0.20 + 0.02 * s, -0.192)], 0.0095, 5, "wood", caps=False, **w)
    S.tube([(-0.20, 0.265, 0.180), (0.0, 0.262, 0.186), (0.205, 0.248, 0.180)], 0.0085, 5, "wood", tone="grey", dens=1.3)
    for s in (-1, 1):
        S.tube([(s * 0.193, 0.255 - 0.012 + 0.012 * k, 0.180) for k in range(3)], 0.0235, 6, "metal", caps=False, dens=1.8, solid=False)

    def seat(c, rgb):
        if c.face != "+y":
            return mix(rgb, "TAR", (c.v > c.h * 0.8) * 0.5)
        P = A(c.w * 0.60, c.h * 0.52)
        d = np.hypot((c.u - P[0]) * 0.8, c.v - P[1]) + 0.10 * (c.n(0.05, 501, 3) - 0.5)
        crack = c.strokes([[tuple(P), (c.w * 0.86, c.h * 0.36), (c.w * 0.97, c.h * 0.42)], [tuple(P), (c.w * 0.30, c.h * 0.70), (c.w * 0.12, c.h * 0.66)], [tuple(P), (c.w * 0.55, c.h * 0.12)]], 0.007)
        foam = ramp(0.5 + 0.8 * (c.n(0.02, 502) - 0.5) + 0.3 * (c.fine - 0.5), "WOOD WOOL_DARK WOOL WALLPAPER_LIGHT".split())
        rgb = mix(rgb, "TAR", ss(0.6, 0.75, c.n(0.1, 503, 2)) * 0.5)
        rgb = mix(rgb, foam, np.maximum(d < 0.062, crack > 0.5).astype(float))
        rgb = mix(rgb, "COAL", ((d >= 0.062) & (d < 0.071)) * 0.8)
        return mix(rgb, "GUARD_BRASS", (((c.u + c.v) % 0.045 < 0.010) & (c.edge > 0.008) & (c.edge < 0.018)) * 0.8)
    S.box((0, 0.462, -0.002), (0.415, 0.040, 0.395), "stuff", names="BRICK_SOOT GUARD_LIP OXIDE_RED BRICK_RED", j=0.006, dens=1.8, damp=0, dust=0.6, skip="-y", decal=seat, taper=A(0.95, 0.95))
    for y, h, z in ((0.885, 0.085, -0.218), (0.70, 0.050, -0.197)):
        g = [[(x, y + s * h / 2 + (0.012 * np.cos(x * 7) if y > 0.8 else 0) - 0.02 * x, z - 0.030 * np.cos(x / 0.19 * np.pi / 2)) for x in np.linspace(-0.185, 0.19, 6)] for s in (1, -1)]
        S.grid([[A(*p) + A(0, 0, 0.007) for p in q] for q in g], "wood", decal=lambda c, rgb: scratched(c, rgb, 8, "WOOD_DARK", 110), **w)
        S.grid([[A(*p) - A(0, 0, 0.007) for p in reversed(q)] for q in g], "wood", decal=lambda c, rgb: scratched(c, rgb, 8, "WOOD_DARK", 111), **w)
        S.grid([[A(*p) + A(0, 0, e) for p in g[0]] for e in (-0.007, 0.007)], "wood", **w)
    S.frame()


def bucket(S, c, ry, paint, what, handle):
    """Sheet pail, dented, a rolled rim, a bail hanging down; `what` is in it."""
    S.frame(c, (0, ry, 0))
    lvl = 0.20 if what == "coal" else 0.235

    def skin(c, rgb):
        if c.face != "skin":
            return rgb
        seam = (np.abs(c.u - c.w * 0.31) < 0.004)
        rgb = mix(rgb, "TAR", seam * 0.6)
        rgb = mix(rgb, "TAR", (np.abs(c.v - c.h * 0.32) < 0.0035) * 0.5)
        if what != "coal":
            for i, (u, v, q) in enumerate(((0.2, 0.7, 0.045), (0.55, 0.25, 0.03), (0.75, 0.62, 0.055), (0.42, 0.5, 0.02))):          # enamel knocked off in black shells
                d = np.hypot(c.u - u * c.w, c.v - v * c.h) + 0.03 * (c.n(0.03, 5 + i) - 0.5)
                rgb = mix(rgb, "COAL", (d < q) * 0.9)
                rgb = mix(rgb, "RUST_BRIGHT", (d < q * 0.55) * 0.7)
        return rgb
    k = dict(paint=paint, amount=0.5 if what == "coal" else 0.22, dens=1.5)
    S.lathe((0, 0, 0), [(0.105, 0.0), (0.108, 0.012), (0.115, 0.05), (0.143, 0.20), (0.158, 0.288), (0.167, 0.292), (0.167, 0.302), (0.156, 0.300)], 12, "metal", bump=0.004, caps=False, decal=skin, chips=0.3, **k)
    S.lathe((0, 0, 0), [(0.156, 0.300), (0.150, 0.27), (0.137, lvl)], 12, "metal", caps=False, solid=False, dust=0, tone=-0.1, chips=0, decal=lambda c, rgb: mix(rgb, "MUD", ss(0.35, 0.8, c.v / c.h + 0.6 * (c.n(0.05, 7) - 0.5)) * 0.8), **k)
    ring = lambda q, y, j: [(q * np.cos(t), y + S.rng.uniform(-j, j), q * np.sin(t)) for t in np.arange(13) * np.pi / 6]
    if what == "coal":
        g = [ring(q, lvl + 0.055 * (1 - q / 0.14), 0.010 if q < 0.13 else 0) for q in (0.139, 0.10, 0.055, 0.004)]
        for h in g:
            h[-1] = h[0]
        S.grid(g, "stuff", names="COAL FELT_BLACK TAR CINDER", big=0.9, grit=0.5, cell=0.04, dens=1.8, damp=0, dust=0.15)
        for i in range(7):
            a, q = S.rng.uniform(0, 6.3), S.rng.uniform(0.01, 0.09)
            S.box((q * np.cos(a), lvl + 0.06 * (1 - q / 0.14) + 0.012, q * np.sin(a)), (0.05, 0.035, 0.042), "stuff", names="COAL FELT_BLACK TAR CINDER", rot=tuple(S.rng.uniform(-60, 60, 3)), j=0.008, dens=1.7, damp=0, dust=0.15)
    else:                                                      # slops with a skin on them and a rag over the rim
        S.grid([ring(q, lvl, 0) for q in (0.144, 0.07, 0.004)], "stuff", names="COAL DITCH_WATER MUD", dens=1.8, damp=0, dust=0, decal=lambda c, rgb: mix(rgb, "WOOL_DARK", (c.n(0.05, 513, 3) > 0.62) * 0.6))

        def hem(c, rgb):
            rgb = mix(rgb, "TAR", ss(0.55, 0.75, c.n(0.06, 7, 2, True)) * 0.6)
            rgb = mix(rgb, "OXIDE_RED", (np.abs(c.v - c.h * 0.84) < 0.008) * 0.7)
            return rgb, ((np.minimum(c.u, c.w - c.u) > 0.008 * c.n(0.02, 4, 1, True)) & (c.v < c.h - 0.03 * c.n(0.02, 6, 1, True))).astype(float)
        S.grid([[(q * np.cos(t), y, q * np.sin(t)) for t in np.radians((-32, -18, -2, 14))] for q, y in ((0.112, 0.243), (0.138, 0.300), (0.163, 0.315), (0.180, 0.297), (0.176, 0.22), (0.165, 0.13))], "cloth", layer="cut",
               names="WOOD_DARK WOOL_DARK WHITEWASH_DARK PLASTER", dens=1.7, damp=0.3, decal=hem)
    for s in (-1, 1):
        S.box((0, 0.272, s * 0.158), (0.034, 0.040, 0.010), "metal", rot=(s * -9, 0, 0), dens=2, amount=0.8, solid=False)
    b = np.radians(handle)
    S.tube([(0.168 * np.sin(t) * np.cos(b) * 1.03, 0.280 - 0.168 * np.sin(t) * np.sin(b), 0.168 * np.cos(t)) for t in np.linspace(0, np.pi, 9)], 0.0035, 4, "metal", dens=1.8, caps=False, solid=False)
    S.tube([(0.168 * np.sin(t) * np.cos(b) * 1.03, 0.280 - 0.168 * np.sin(t) * np.sin(b), 0.168 * np.cos(t)) for t in (1.3, 1.57, 1.84)], 0.011, 6, "wood", tone="grey", dens=2, solid=False)
    S.frame()


# ================================================================ the telephone (phone_station.gd shows its own plain one only where a place has none)

def phone(S):
    """A black bakelite set on a crooked shelf, numbers scribbled on the wall and on a scrap of paper."""
    r = S.rng
    S.piece("phone")
    S.frame((3.34, 1.35, -0.25), (0, 270, 0))
    S.box((0, 0, -0.004), (0.60, 0.026, 0.296), "wood", tone="brown", j=0.003, rot=(0.5, 0, -0.9), dens=1.7, damp=0, skip="-z",
          decal=lambda c, rgb: scratched(c, rings(c, rgb, [(0.52, 0.20), (0.08, 0.10)], 0.036), 14, "STRAW", 121) if c.face == "+y" else rgb)
    for x, a in ((-0.22, 2.5), (0.21, -4)):                    # brackets sawn by eye
        S.box((x, -0.085, -0.045), (0.028, 0.145, 0.20), "wood", tone="dark", rot=(0, 0, a), taper=A(1, 1), dens=1.5, damp=0, skip="+y-z", nails=())
        S.tube([(x + 0.02, -0.018, 0.02), (x + 0.02, 0.016, 0.02)], 0.005, 5, "metal", dens=2, solid=False)
    S.frame(S.at + S.B @ A(-0.08, 0.012, 0.0), (0, 270 + 7, 0))
    bk = dict(names="GUARD_BOOTS COAL GUARD_BOOTS TAR SOOT CINDER", dens=2.6, damp=0, dust=0.8, rim=0.8, big=0.35)

    def bakelite(c, rgb):
        """Scuffed dull where the hands go, brown burn marks, a crack glued up."""
        scuff = c.photo("rusty_metal_sheet", 0.6)
        rgb = mix(rgb, "MORTAR_DARK", ss(0.7, 1.6, scuff) * 0.6)
        rgb = mix(rgb, "WOOD_DARK", ss(0.6, 0.8, c.n(0.05, 521, 2)) * 0.55)
        rgb = scratched(c, rgb, 7, "FENCE_GREY", 130 + len(c.face), 0.05, 0.003)
        if c.face == "+x":
            rgb = mix(rgb, "WALLPAPER_DARK", c.strokes([[(0.03, 0.0), (0.05, 0.02), (0.045, 0.045), (0.07, c.h)]], 0.005) * 0.9)
        return rgb
    # body: a low box with a sloping front, built as rings from the foot up
    prof = [(0.122, 0.112, 0.0, 0.006), (0.122, 0.112, 0.0, 0.028), (0.108, 0.094, -0.008, 0.058), (0.094, 0.060, -0.030, 0.098), (0.088, 0.052, -0.034, 0.106)]
    q = [[A(sx * a, y, z + sz * b) for sx, sz in ((-1, 1), (1, 1), (1, -1), (-1, -1))] for a, b, z, y in prof]
    for lo, hi in zip(q, q[1:]):
        for i, f in enumerate(("+z", "+x", "-z", "-x")):
            if f == "-z":
                continue
            k = (i + 1) % 4
            S.quad(hi[i], hi[k], lo[k], lo[i], "stuff", decal=bakelite, **dict(bk))
            S.charts[-1].face = f
    S.quad(q[-1][3], q[-1][2], q[-1][1], q[-1][0], "stuff", decal=bakelite, **dict(bk))
    S.charts[-1].face = "+y"
    S.solids.append((S.at + S.B @ A(0, 0.05, 0), S.B, A(0.10, 0.048, 0.08)))
    # the dial lies on the slope
    p0 = (q[2][0] + q[2][1] + q[3][0] + q[3][1]) / 4
    e = q[3][0] - q[2][0]
    e = A(0, e[1], e[2])
    n = np.cross(A(1, 0, 0), e)
    n = n / np.linalg.norm(n)
    n = n if n[2] > 0 else -n
    up = e / np.linalg.norm(e)
    dial_c = p0 - up * 0.004

    def dial(c, rgb):
        if not c.face.startswith("cap1"):
            return rgb
        w = c.P - np.median(c.P.reshape(-1, 3), 0)
        a, b = w @ (S0 @ A(1, 0, 0)), w @ (S0 @ up)
        d, t = np.hypot(a, b), np.degrees(np.arctan2(b, a))
        rgb = mix(rgb, "WALLPAPER_DARK", ss(0.55, 0.8, c.n(0.02, 7, 2)) * 0.6)
        for i in range(10):                                    # finger holes; the 1 is top right, they run anticlockwise
            g = np.radians(62 + 27.5 * i)
            h = np.hypot(a - 0.043 * np.cos(g), b - 0.043 * np.sin(g))
            rgb = mix(rgb, "WOOD", (h < 0.0118) * (0.35 + 0.5 * (h > 0.0085)))
            rgb = mix(rgb, "COAL", (h < 0.0080) * 0.92)
        rgb = mix(rgb, "MUD", (np.abs(d - 0.0275) < 0.0015) * 0.6)
        lab = (d < 0.019)
        rgb = mix(rgb, "WALLPAPER", lab * 0.8)
        rgb = mix(rgb, "GUARD_ARMBAND", lab * (np.abs(b - 0.002) < 0.002) * (np.abs(a) < 0.012))
        stop = (np.abs(t + 28) < 4) & (d > 0.030)
        return mix(rgb, "LEAD_GREY", stop * 0.95)
    S0 = S.B.copy()
    S.tube([dial_c - n * 0.002, dial_c + n * 0.004, dial_c + n * 0.011], [0.066, 0.066, 0.061], 14, "stuff", names="WALLPAPER_DARK WALLPAPER_LIGHT WHITEWASH_LIGHT TEXT_PAPER", dens=4.2, damp=0, dust=0.4, decal=dial, big=0.35, bias=0.66, solid=False)
    # cradle prongs and the handset, put down askew
    for x in (-0.052, 0.052):
        S.box((x, 0.114, -0.034), (0.020, 0.024, 0.062), "stuff", taper=A(0.8, 0.9), decal=bakelite, skip="-y", **bk)
    B = turn(0, 5, 1.5)
    o = A(0.003, 0.140, -0.034)
    pt = lambda x, y, z=0.0: tuple(o + B @ A(x, y, z))
    S.tube([pt(-0.075, 0.002), pt(-0.05, 0.012), pt(0.0, 0.017), pt(0.05, 0.012), pt(0.075, 0.002)], [0.013, 0.0145, 0.0155, 0.0145, 0.013], 7, "stuff", decal=bakelite, caps=False, **bk)
    for s in (-1, 1):
        S.tube([pt(s * 0.083, 0.020), pt(s * 0.088, 0.010), pt(s * 0.093, -0.012), pt(s * 0.096, -0.026)], [0.010, 0.024, 0.029, 0.027], 9, "stuff", decal=bakelite, **bk)
    # the cloth cord hangs over the shelf's edge in a loop and comes back to the set
    coil = [A(-0.095, 0.112, -0.034), A(-0.135, 0.05, 0.02), A(-0.165, 0.02, 0.09), A(-0.170, 0.005, 0.148), A(-0.165, -0.09, 0.160), A(-0.13, -0.16, 0.155), A(-0.085, -0.13, 0.156), A(-0.075, -0.03, 0.158), A(-0.080, 0.012, 0.140), A(-0.075, 0.014, 0.105)]
    path = []
    for a, b in zip(coil, coil[1:]):
        for t in np.linspace(0, 1, 4)[:-1]:
            path.append(a * (1 - t) + b * t + r.normal(0, 0.0022, 3))
    S.tube(path + [coil[-1]], 0.0062, 4, "stuff", names="GUARD_BOOTS MUD WOOD_DARK WOOL_DARK", dens=2.4, damp=0, dust=0.2, solid=False,
           decal=lambda c, rgb: mix(rgb, "COAL", (((c.v + c.u * 0.6) % 0.022) < 0.009) * 0.8))
    S.frame((3.34, 1.35, -0.25), (0, 270, 0))
    # the line: stapled up the wall
    S.tube([(-0.02, 0.03, -0.10), (0.06, 0.02, -0.135), (0.10, 0.10, -0.152), (0.09, 0.42, -0.155), (0.12, 0.70, -0.155), (0.11, 1.05, -0.155)], 0.0045, 4, "stuff", names="WALLPAPER_DARK WHITEWASH_DARK CINDER", dens=1.6, caps=False, damp=0, solid=False)
    for x, y in ((0.093, 0.25), (0.108, 0.58), (0.114, 0.90)):
        S.box((x, y, -0.152), (0.022, 0.007, 0.010), "metal", rot=(0, 0, r.normal(0, 12)), dens=2, solid=False)
    # numbers on a scrap, weighed down with a nut, a pencil on a string
    S.box((0.20, 0.016, 0.03), (0.13, 0.004, 0.17), "paper", rot=(0, -13, -0.9), dens=3.0, damp=0, skip="-y", folds=1, decal=on_face("+y", lambda c, rgb: mix(mix(rgb, "GUARD_ARMBAND", np.maximum(c.text("3-05-41", 0.012, 0.03, 0.0105, 0.003, 3, 0.03), c.text("2-17", 0.02, 0.09, 0.011, 0.003, 4, 0.03))), "OXIDE_RED", c.strokes([[(0.01, 0.055), (0.105, 0.052)]], 0.003))))
    S.tube([(0.235, 0.014, 0.075), (0.235, 0.028, 0.075)], 0.016, 6, "metal", dens=2.6, damp=0)
    S.tube([(0.10, 0.020, 0.10), (0.215, 0.018, 0.125)], 0.0042, 5, "wood", tone="red", dens=2.6, damp=0, capmat=("wood", dict(tone="fresh")))
    S.tube([(0.10, 0.020, 0.10), (0.11, 0.013, 0.148), (0.13, -0.05, 0.152), (0.18, -0.09, 0.150), (0.235, -0.05, 0.148), (0.26, 0.0, 0.147)], 0.0022, 4, "cloth", names="WOOL_DARK WALLPAPER WHITEWASH_DARK", dens=1.6, caps=False, damp=0, solid=False)
    S.frame()


def flood_debris(S):
    """What floats or lies in the shallow water at the caved-in end (the water itself: bake_cellar_water.py). Look only."""
    S.piece("flood_debris")
    beam(S, (3.98, 0.020, -7.95), (4.62, 0.026, -8.27), (0.022, 0.11), tone="dark", damp=0.4, nails=())
    S.box((5.17, 0.030, -7.86), (0.25, 0.062, 0.12), "brick", rot=(3, 28, 5), j=0.006, damp=0.3)
    bottle(S, (4.92, 0.030, -8.12), (90, 63, 0))
    newspaper(S, 4.30, -7.83, 24, 0.30, 0.017)


def furniture(S):
    bureau(S)
    chest(S)
    television(S)
    coat_stand(S)
    chair(S)
    S.piece("bucket_coal")
    bucket(S, (3.2, 0, -3.1), 25, GREYP, "coal", 62)
    S.piece("bucket_slops")
    bucket(S, (-1.85, 0, 2.95), 130, ("WHITEWASH_LIGHT", "WHITEWASH_DARK"), "slops", 58)
    phone(S)
    flood_debris(S)
