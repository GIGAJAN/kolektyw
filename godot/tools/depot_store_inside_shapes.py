"""The rooms of the warehouse sklad2 (#1278), set "store_inside" of bake_depot_props.py. First room: the pattern shop on the top floor.
Placed by scripts/depot6/depot6_store_inside.gd from data/depot6/store_inside.json (piece, at, face, angle, floor, solids).

A piece looks along +z; y 0 = floor top; x runs to the RIGHT of whoever looks at it. The five pattern_* pieces are honest foundry patterns
that stand, against a window at night, like people: keep their outline (head 0.20-0.25 m, a neck, shoulders 0.45-0.55 m) and never add a face.
"""
import json
import os
import numpy as np
import cellar_props_kit as kit
import depot_store_inside_paint as own
from cellar_props_kit import mix, unit
from cellar_props_shapes import on_face, table
from depot_heat_shapes import A

kit.MATS.update(store_wood=own.pattern, store_jacket=own.jacket, store_tarp=own.tarp, store_iron=own.iron, store_plain=lambda c, **_: np.zeros(c.u.shape + (3,)))

D = 1.45                                                           # texels: 1.45 x 73 a metre on what one walks up to
K = dict(dens=D, damp=0.4, dust=0.5, dirt=0.6)


def turned(S, profile, n=10, base=(0, 0, 0), axis=(0, 1, 0), **o):
    """A turned part of a pattern: profile = (radius, height)."""
    return S.lathe(base, profile, n, "store_wood", axis=axis, **dict(K, **o))


def flat_pattern(S, c, s, rot=(0, 0, 0), **o):
    return S.box(c, s, "store_wood", rot=rot, split=False, **dict(K, **o))


def stick(S, a, b, r=0.035, **o):
    S.tube([a, b], r, 5, "store_wood", split=False, lam=0.09, seg=1.4, **dict(K, dens=1.1, **o))


# ================================================================ the five

def column(S):
    """P1: a split pattern of a column on its foot flange, 1.8 m. The top flange is the shoulders, the core print over it the head; two
    strickle boards somebody leaned against it hang like arms."""
    S.frame((0, 0, 0), (0, 0, -1.6))
    half = A(1, 1, 0.68)                                           # it is split along its length and its back half is the thinner one
    turned(S, [(0.235, 0), (0.235, 0.045), (0.150, 0.055), (0.130, 0.12)], 12, squash=half, paint=own.RED, lost=0.10)
    turned(S, [(0.130, 0.11), (0.138, 0.55), (0.160, 0.95), (0.196, 1.26), (0.205, 1.35)], 12, squash=half, paint=own.RED, lost=0.02, decal=own.chalk("К-14", 1.14, 0.060, 4))
    turned(S, [(0.250, 1.345), (0.255, 1.395), (0.215, 1.445), (0.110, 1.490), (0.068, 1.515), (0.064, 1.575)], 12, squash=half, paint=own.RED, lost=0.08)
    S.frame((0.0, 1.565, 0.004), (4, 0, 4.5))
    turned(S, [(0.078, 0), (0.100, 0.035), (0.108, 0.115), (0.100, 0.195), (0.070, 0.238)], 10, squash=A(0.94, 1, 1), paint=own.PRINT, lost=0.05, lam=0.05, seg=0.16)
    S.frame()
    for s, top, foot in ((-1, (-0.245, 1.37, 0.045), (-0.315, 0.0, 0.17)), (1, (0.285, 1.33, 0.05), (0.305, 0.0, 0.20))):
        d = A(*top) - A(*foot)
        S.box((A(*top) + A(*foot)) / 2, (0.082, np.linalg.norm(d), 0.030), "store_wood", rot=(np.degrees(np.arctan2(d[2], d[1])), 0, -np.degrees(np.arctan2(d[0], d[1]))), split=False, lam=0.09, seg=0.5,
              names=own.BARE, tone=0.05 * s, **dict(K, dens=1.15))


def stooped(S):
    """P2: a pipe bend on its flange with a wadded jacket thrown over the hump; its black core print hangs forward (+x) out of the collar."""
    turned(S, [(0.20, 0), (0.20, 0.045), (0.105, 0.055), (0.100, 0.10)], 10, paint=own.GREEN, lost=0.12)
    up = lambda pts: [(x, y * 1.10, z) for x, y, z in pts]
    bend = up([(0, 0.09, 0), (0, 0.55, 0), (0.005, 0.92, 0), (0.05, 1.14, 0), (0.15, 1.30, 0), (0.25, 1.375, 0), (0.30, 1.39, 0)])
    S.tube(bend, [0.100, 0.100, 0.100, 0.100, 0.100, 0.085, 0.075], 10, "store_wood", paint=own.GREEN, lost=0.06, decal=own.chalk("27", 0.42, 0.06, 6), **K)
    d = unit(A(0.84, -0.40, 0.10))                                 # the head: bowed
    S.lathe(A(0.285, 1.575, 0), [(0.070, -0.02), (0.100, 0.02), (0.112, 0.10), (0.102, 0.18), (0.068, 0.225)], 10, "store_wood", axis=tuple(d), paint=own.PRINT, lost=0.04, lam=0.05, seg=0.16, **K)
    wide = A(1, 1, 1.28)
    S.tube(up([(0.020, 0.66, 0), (-0.005, 0.72, 0), (-0.015, 0.90, 0), (0.005, 1.08, 0), (0.055, 1.23, 0), (0.135, 1.335, 0), (0.215, 1.395, 0), (0.262, 1.425, 0), (0.300, 1.435, 0)]),
           [0.212, 0.220, 0.200, 0.205, 0.205, 0.180, 0.128, 0.098, 0.118], 12, "store_jacket", caps=False, solid=False, squash=wide, bump=0.016, dens=1.5, damp=0, dust=0.6, layer="cut")
    for s in (-1, 1):                                              # empty sleeves, pulled down by their own weight
        S.tube(up([(0.095, 1.25, s * 0.20), (0.165, 1.12, s * 0.270), (0.215, 0.92, s * 0.285), (0.245, 0.72, s * 0.265), (0.250, 0.60 - 0.05 * s, s * 0.255)]), [0.085, 0.084, 0.072, 0.064, 0.060], 7, "store_jacket", caps=False, solid=False,
               squash=A(1, 1, 0.8), bump=0.010, dens=1.4, damp=0, layer="cut")


def tee(S):
    """P3: a narrow three-way pipe with two short branches turned down, like arms that end too early; a pulley blank on top."""
    S.frame((0, 0, 0), (0, 0, 2.2))
    turned(S, [(0.175, 0), (0.175, 0.040), (0.088, 0.050), (0.084, 0.10)], 10, paint=own.BLUE, lost=0.10)
    turned(S, [(0.084, 0.09), (0.088, 0.62), (0.108, 0.98), (0.140, 1.20), (0.146, 1.31), (0.108, 1.395), (0.060, 1.44), (0.054, 1.50)], 10, squash=A(1, 1, 0.82), paint=own.BLUE, lost=0.03, decal=own.chalk("ТР 6", 1.06, 0.05, 9))
    for s in (-1, 1):
        d = unit(A(s * 0.52, -0.85, 0.10))
        a = A(s * 0.105, 1.345, 0)
        L = (0.36, 0.43)[s > 0]
        S.tube([a, a + d * L], [0.062, 0.054], 8, "store_wood", paint=own.BLUE, lost=0.06, split=False, **K)
        S.tube([a + d * L, a + d * (L + 0.035)], 0.083, 8, "store_wood", paint=own.BLUE, lost=0.16, split=False, **K)
        S.tube([a + d * (L + 0.03), a + d * (L + 0.14)], [0.045, 0.040], 7, "store_wood", paint=own.PRINT, lost=0.05, split=False, **K)
    S.frame((0.012, 1.625, 0), (0, 22, -7))                        # the pulley stands on its rim, stuck on the print
    S.tube([(0, 0, -0.050), (0, 0, -0.032), (0, 0, 0.0), (0, 0, 0.032), (0, 0, 0.050)], [0.116, 0.118, 0.104, 0.118, 0.116], 14, "store_wood", split=True, lam=0.05, seg=0.12, decal=hub, **dict(K, dens=1.8))
    S.frame()


def hub(c, rgb):
    """The bore of a pulley blank, off to one side because it was never finished, and the compass rings round it."""
    if not c.face.startswith("cap"):
        return rgb
    d = np.hypot(c.u - c.w * 0.50, c.v - c.h * 0.50)
    rgb = mix(rgb, "WOOD_DARK", ((np.abs(d - 0.045) < 0.0035) | (np.abs(d - 0.088) < 0.0035)) * 0.7)
    return mix(rgb, "TAR", (d < 0.010) * 0.8)


def seated(S):
    """P4: a valve body left on a crate; two pipe bends are leaned on the crate's edge (thigh, knee, shin), two sticks lie from it to them."""
    r = np.random.default_rng(4)
    S.solids.append((A(0, 0.25, -0.02), np.eye(3), A(0.24, 0.24, 0.20), S.name))
    for z, rx in ((-0.235, 0), (0.195, 0)):                        # the crate: slats, gaps, one off
        for i in range(4):
            if (z, i) != (0.195, 1):
                S.box((r.normal(0, 0.004), 0.065 + 0.130 * i, z), (0.56, 0.115, 0.018), "wood", rot=(0, 0, r.normal(0, 0.9)), tone="brown", dens=1.1, damp=0.6, solid=False,
                      decal=on_face("+z", lambda c, rgb, i=i: own.brushed(c, rgb, c.text("ЛИТ. ЦЕХ", 0.06, 0.020, 0.034, 0.009, 3, 0.02), "TAR", 0.8) if i == 2 else rgb))
    for x in (-0.27, 0.27):
        S.box((x, 0.255, -0.02), (0.018, 0.50, 0.41), "wood", tone="brown", dens=0.9, damp=0.6, solid=False)
    S.box((0, 0.525, -0.02), (0.58, 0.022, 0.45), "wood", tone="brown", dens=1.1, damp=0, rot=(0, 0.8, 0))
    b = 0.536
    S.frame((0, b, -0.05), (-3.5, 0, -2.5))
    half = A(1, 1, 0.72)
    turned(S, [(0.185, 0), (0.185, 0.040), (0.140, 0.055), (0.150, 0.18), (0.185, 0.33), (0.225, 0.47), (0.232, 0.52), (0.195, 0.575), (0.100, 0.620), (0.064, 0.645), (0.060, 0.70)], 12, squash=half, paint=own.RED, lost=0.07,
           decal=own.chalk("З-80", 0.88, 0.055, 12))
    S.frame((-0.010, b + 0.690, -0.075), (9, 0, 8))
    turned(S, [(0.072, 0), (0.098, 0.035), (0.106, 0.11), (0.098, 0.185), (0.066, 0.228)], 10, paint=own.PRINT, lost=0.06, lam=0.05, seg=0.16)
    S.frame()
    for s in (-1, 1):
        x, k = s * 0.115, (0.0, 0.07)[s > 0]
        S.tube([(x, b + 0.072, 0.02), (x * 1.1, b + 0.085, 0.27 + k), (x * 1.18, b + 0.060, 0.365 + k), (x * 1.22, b - 0.035, 0.42 + k), (x * 1.24, 0.04, 0.44 + k * 1.3)], [0.072, 0.074, 0.076, 0.072, 0.062], 8, "store_wood", paint=(own.GREEN, own.YELLOW)[s > 0], lost=0.06, split=False, **K)
        S.tube([(x * 1.24, 0.0, 0.44 + k * 1.3), (x * 1.24, 0.04, 0.44 + k * 1.3)], 0.105, 9, "store_wood", paint=(own.GREEN, own.YELLOW)[s > 0], lost=0.15, split=False, **K)
        stick(S, (s * 0.240, b + 0.50, -0.01), (s * 0.155, b + 0.165, 0.31 + k), 0.034, tone=0.06)


def covered(S):
    """P5: a tall pattern under a canvas tied round with a rope: a head, shoulders, a waist; on one side the canvas has slid off."""
    S.frame((0, 0, 0), (0, 0, 1.2))
    turned(S, [(0.21, 0), (0.21, 0.045), (0.130, 0.055), (0.125, 0.5), (0.135, 1.0), (0.165, 1.30), (0.070, 1.38)], 10, paint=own.YELLOW, lost=0.03, solid=False, decal=own.chalk("9", 0.55, 0.09, 2, du=0.07))
    S.frame()
    # height, half width, half depth, middle x
    rings = [(1.720, 0.020, 0.020, 0.020), (1.712, 0.082, 0.080, 0.020), (1.655, 0.118, 0.112, 0.020), (1.560, 0.122, 0.116, 0.018), (1.485, 0.092, 0.098, 0.012), (1.445, 0.100, 0.102, 0.005), (1.405, 0.205, 0.135, 0),
             (1.330, 0.262, 0.172, 0), (1.18, 0.272, 0.185, 0), (1.02, 0.222, 0.172, 0), (0.97, 0.205, 0.168, 0), (0.90, 0.232, 0.185, 0), (0.62, 0.285, 0.225, -0.01), (0.30, 0.320, 0.260, -0.02)]
    n, r = 25, np.random.default_rng(5)
    th = np.linspace(0, 1, n)
    jig = r.uniform(-1, 1, n)
    jig[-1] = jig[0]
    pts = []
    for y, rx, rz, x in rings:
        low = np.clip((1.45 - y) / 1.1, 0, 1)
        slit = 0.02 + 0.30 * np.clip((1.02 - y) / 0.7, 0, 1)       # the opening, front and a little to the right
        a = -np.pi / 2 + 0.55 + 2 * np.pi * (slit / 2 + (1 - slit) * th)
        fold = 1 + (0.02 + 0.13 * low) * np.cos(9 * 2 * np.pi * th + 0.5 * jig) + 0.03 * jig * low
        hem = np.where(y < 0.4, 0.24 * np.sin(2.3 * np.pi * th) + 0.05 * jig, 0)
        y *= 1.045
        pts.append(np.stack([x + rx * fold * np.cos(a), np.maximum(y - hem * (1 if y < 0.4 else 0), 0.012), -rz * fold * np.sin(a)], 1))
    S.grid(pts, "store_tarp", layer="cut", dens=1.3, damp=0.5, dust=0.4)
    ring = [(0.212 * np.cos(a), 1.016 + 0.012 * np.sin(a * 2), 0.176 * np.sin(a)) for a in np.linspace(0, 2 * np.pi, 13)[:-1]]
    S.tube(ring, 0.012, 4, "stuff", closed=True, names="WOOL_DARK STRAW WOOL", dens=1.0, damp=0, solid=False)
    S.tube([(0.10, 1.01, 0.168), (0.115, 0.90, 0.205), (0.105, 0.73, 0.235)], [0.012, 0.011, 0.014], 4, "stuff", names="WOOL_DARK STRAW WOOL", dens=1.0, damp=0, solid=False)


# ================================================================ work

TOP = 0.86


def bench(S):
    """2.4 m along x, 0.8 deep, one works at +z: a wooden front vise, a half-made pattern, tools where they were laid down."""
    table(S, -1.2, 1.2, 0.0, 0.8, TOP, 0.085, "brown", n=4, thick=0.055, low=0.24, dens=1.15)
    t = TOP + 0.002
    # --- the vise: a wooden jaw on a wooden screw
    S.box((-0.78, TOP - 0.125, 0.870), (0.42, 0.27, 0.060), "store_wood", rot=(0, 1.5, 0.8), split=False, lam=0.14, seg=0.6, **K)
    S.tube([(-0.78, TOP - 0.15, 0.78), (-0.78, TOP - 0.15, 1.00)], [0.030, 0.036], 7, "store_wood", split=False, seg=0.5, **K)
    S.tube([(-0.93, TOP - 0.07, 0.975), (-0.63, TOP - 0.23, 0.975)], 0.013, 5, "store_wood", split=False, seg=0.6, solid=False, **K)
    S.box((-0.78, TOP + 0.060, 0.815), (0.30, 0.20, 0.034), "store_wood", rot=(-4, 0, 3), split=False, names=own.FRESH, lam=0.10, seg=0.5, **K)     # what it still holds
    # --- a half pipe with its flanges, glued up, not painted yet
    S.frame((0.10, t, 0.30), (0, 7, 0))
    n = 7
    for x0, x1, r in ((-0.36, 0.36, 0.095), (-0.395, -0.35, 0.150), (0.35, 0.395, 0.150), (-0.50, -0.39, 0.060)):
        a = np.linspace(np.pi, 0, n)
        ring = lambda x: [(x, r * np.sin(q), -r * np.cos(q)) for q in a]
        S.grid([ring(x0), ring(x1)], "store_wood", split=False, names=own.FRESH if r > 0.07 else None, paint=own.PRINT if r < 0.07 else None, lam=0.06, seg=0.05, **K)
        for x, s in ((x0, -1), (x1, 1)):
            q = ring(x)
            for i in range(0, n - 1, 2):
                j = min(i + 2, n - 1)
                mid, c = ((A(*q[i]) + A(*q[j])) / 2), A(x, 0, 0)
                corner = (q[i], q[i + 1], q[j], tuple(c))
                S.quad(*((corner[1], corner[0], corner[3], corner[2]) if s > 0 else corner), "store_wood", hard="", split=False, names=own.FRESH, **K)
    S.solids.append((A(0, 0.06, 0), np.eye(3), A(0.38, 0.06, 0.09), S.name))
    S.frame()
    # --- the plane: body, horn, iron
    S.frame((0.66, t, 0.52), (0, -24, 0))
    S.box((0, 0.034, 0), (0.25, 0.064, 0.062), "store_wood", split=False, lam=0.2, seg=0.9, **dict(K, dens=1.7))
    S.box((0.015, 0.090, 0), (0.008, 0.085, 0.042), "store_iron", rot=(0, 0, 28), dens=1.5, damp=0, solid=False)
    S.tube([(-0.085, 0.06, 0), (-0.092, 0.105, 0), (-0.110, 0.130, 0)], [0.014, 0.017, 0.011], 5, "store_wood", split=False, dens=1.5, damp=0, solid=False)
    S.frame()
    # --- three chisels and a gouge, one rolled away
    for i, (x, z, a, L) in enumerate(((-0.34, 0.60, 74, 0.13), (-0.25, 0.585, 81, 0.15), (-0.165, 0.60, 69, 0.11), (0.30, 0.66, 12, 0.14))):
        S.frame((x, t + 0.013, z), (0, a, 0))
        S.tube([(-0.115, 0, 0), (-0.06, 0.002, 0), (0, 0, 0)], [0.013, 0.016, 0.010], 5, "store_wood", split=False, paint=(None, own.RED, None, own.YELLOW)[i], lost=0.1, dens=1.7, damp=0, solid=False)
        S.box((L / 2, -0.004, 0), (L, 0.005, 0.014 + 0.004 * i), "store_iron", dens=1.5, damp=0, skip="-x-y", solid=False)
    S.frame()
    # --- the glue pot: a tin in a tin, glue run down its side, the brush left in it
    S.lathe((0.92, t, 0.25), [(0.070, 0), (0.078, 0.01), (0.080, 0.105), (0.084, 0.112), (0.070, 0.112), (0.066, 0.075), (0.003, 0.073)], 9, "store_iron", caps=False, dens=1.8, damp=0, decal=glue)
    S.tube([(0.94, t + 0.08, 0.26), (1.02, t + 0.27, 0.22)], [0.009, 0.011], 5, "store_wood", split=False, dens=1.6, damp=0, solid=False)
    # --- the drawing under a small weight
    S.frame((-0.60, t + 0.003, 0.34), (0, -6, 0))
    w, h = 0.29, 0.20
    S.quad((-w, 0, -h), (w, 0.012, -h), (w, 0, h), (-w, 0.0, h), "paper", dens=1.9, damp=0, dust=0.3, dirt=0.4, decal=own.drawing)
    S.frame()
    S.lathe((-0.80, t, 0.22), [(0.036, 0), (0.038, 0.045), (0.030, 0.052), (0.012, 0.056), (0.012, 0.066), (0.020, 0.078), (0.014, 0.086)], 8, "store_iron", dens=1.8, damp=0)
    # --- under it, on the low shelf: offcuts and a small flange pattern
    for x, z, a, s in ((-0.55, 0.40, 12, (0.42, 0.06, 0.11)), (-0.50, 0.30, -5, (0.55, 0.04, 0.09)), (0.20, 0.42, 30, (0.30, 0.09, 0.12))):
        flat_pattern(S, (x, 0.255 + s[1] / 2, z), s, (0, a, 0), names=own.FRESH if a > 20 else None, dens=1.0)
    turned(S, [(0.15, 0), (0.15, 0.035), (0.075, 0.045), (0.070, 0.12)], 10, base=(0.72, 0.256, 0.38), paint=own.RED, lost=0.1, dens=1.1)
    # --- shavings that curled off the plane; sawdust under the vise
    r = np.random.default_rng(78)
    spots = [(r.uniform(-0.1, 1.0), t + 0.004, r.uniform(0.45, 0.72)) for _ in range(5)] + [(r.normal(-0.2, 0.75), 0.012, r.uniform(0.82, 1.45)) for _ in range(15)]
    for x, y, z in spots:
        curl(S, x, y, z, r)
    pts = [[(-0.75 + q * np.cos(a) * 1.3, 0.010 + 0.075 * (1 - q / 0.24) ** 1.4 if q < 0.24 else 0.0, 0.97 + q * np.sin(a)) for a in np.linspace(0, 2 * np.pi, 11)] for q in (0.001, 0.07, 0.15, 0.24)]
    S.grid(pts, "stuff", names=" ".join(own.SAWDUST), cell=0.05, grit=0.5, dens=1.3, damp=0, dust=0, dirt=0.4)


def glue(c, rgb):
    if c.face != "skin":
        return rgb
    run = (c.n((0.03, 0.30, 0.03), 91, 2) > 0.56) & (c.P[..., 1] > TOP + 0.03)
    return mix(rgb, kit.ramp(c.fine, ["VARNISH", "VARNISH_LIGHT"]), run * 0.85)


def curl(S, x, y, z, r):
    """One shaving: a strip of four faces rolled up."""
    R, w, a0 = r.uniform(0.018, 0.042), r.uniform(0.008, 0.018), r.uniform(0, 6.3)
    S.frame((x, y + R * 0.6, z), (0, r.uniform(0, 360), 0))
    ring = [(R * (1 - 0.09 * i) * np.cos(a0 + i * 1.25), R * (1 - 0.09 * i) * 0.6 * np.sin(a0 + i * 1.25)) for i in range(5)]
    S.grid([[(a, b, -w) for a, b in ring], [(a, b, w) for a, b in ring]], "stuff", names="VARNISH_LIGHT STRAW WOOL WALLPAPER_LIGHT", layer="cut", dens=1.2, damp=0, dust=0, dirt=0)
    S.frame()


def toothed(S, r, thick, teeth, hub_r, spokes, mat, half=False, **o):
    """A gear pattern round z, its back at z 0: a toothed rim, a web with spokes of wood, a hub. half = only its upper half."""
    span = np.pi if half else 2 * np.pi
    n = teeth // 2 if half else teeth
    ring = []
    for i in range(n):
        for f, q in ((0.00, r), (0.42, r), (0.52, r * 0.915), (0.90, r * 0.915)):
            ring.append((span * (i + f) / n, q))
    ring.append((span, r))
    P = lambda a, q, z: (q * np.cos(a), q * np.sin(a), z)
    inner = r * 0.76
    k = dict(split=False, **dict(K, **o))
    S.grid([[P(a, q, thick) for a, q in ring], [P(a, q, 0) for a, q in ring]], mat, hard_teeth=True, **k)
    S.grid([[P(a, inner, thick) for a, _ in ring], [P(a, q, thick) for a, q in ring]], mat, lam=0.05, seg=0.24, **k)
    S.grid([[P(a, inner, thick * 0.35) for a in np.linspace(0, span, 19)], [P(a, inner, thick) for a in np.linspace(0, span, 19)]], mat, **k)
    S.grid([[P(a, hub_r * 0.5, thick * 0.4) for a in np.linspace(0, span, 19)], [P(a, inner, thick * 0.4) for a in np.linspace(0, span, 19)]], mat, lam=0.11, seg=9, **dict(k, tone=-0.10))
    for i in range(spokes):
        a = span * (i + 0.5) / spokes
        mid = (inner + hub_r) / 2
        S.box((mid * np.cos(a), mid * np.sin(a), thick * 0.62), (inner - hub_r + 0.02, r * 0.13, thick * 0.46), mat, rot=(0, 0, np.degrees(a)), skip="-z-x+x", solid=False, **k)
    if not half:
        S.tube([(0, 0, 0), (0, 0, thick * 1.35)], hub_r, 12, mat, solid=False, **dict(k, decal=bore))


def bore(c, rgb):
    if c.face != "cap1":
        return rgb
    d = np.hypot(c.u - c.w / 2, c.v - c.h / 2)
    return mix(rgb, "NEAR_BLACK", (d < c.w * 0.21) * 1.0)


def big_gear(S):
    """Leaning on the wall behind it (z 0): 1.16 m across, its foot 0.24 m out."""
    R = 0.58
    tilt = np.degrees(np.arcsin(0.21 / (2 * R)))
    S.frame((0, R * np.cos(np.radians(tilt)) + 0.012, 0.135), (-tilt, 0, 11))
    toothed(S, R, 0.105, 26, 0.115, 6, "store_wood", paint=own.RED, lost=0.07, dens=1.2)
    S.solids.append((A(0, R, 0.10), np.eye(3), A(0.30, 0.45, 0.02), S.name))
    S.frame()


def rack(S):
    """A home-made wooden rack, 4.8 m long (x -2.4 .. 2.4), 0.66 deep, backs on to the wall; open at the back, so the window shows through."""
    r = np.random.default_rng(95)
    W, H, DEEP = 2.4, 1.98, 0.64
    for i, x in enumerate((-2.36, -0.80, 0.80, 2.36)):
        for z in (0.07, DEEP - 0.04):
            S.box((x, H / 2, z), (0.07, H + 0.03 * (i % 2), 0.07), "wood", rot=(r.normal(0, 0.3), 0, r.normal(0, 0.5)), tone="brown", dens=0.9, skip="-y")
    levels = (0.16, 0.66, 1.14, 1.60)
    for k, y in enumerate(levels):
        for a, b in ((-2.40, -0.02), (-0.01, 2.40)):
            for z in (0.19, 0.48):
                S.box(((a + b) / 2, y, z + r.normal(0, 0.004)), (b - a, 0.030, 0.285), "wood", rot=(0, 0, r.normal(0, 0.25)), j=0.003, tone=("brown", "dark")[(k + int(a > -1)) % 2], dens=0.85, skip="-z" if z > 0.3 else "")
        S.box((0, y - 0.045, DEEP - 0.01), (4.74, 0.055, 0.022), "wood", tone="dark", dens=0.9, solid=False)
    top = lambda k: levels[k] + 0.016
    k = dict(dens=1.2)
    # --- bottom: the heavy ones
    gear_on(S, -1.85, top(0), 0.20, 0.23, 14, own.RED, 1)
    gear_on(S, -1.25, top(0), 0.26, 0.21, 12, own.BLUE, 2)
    core_box(S, 0.05, top(0), 0.33, 0.80, 0.26, 0.40, 4, own.GREEN)
    core_box(S, 1.55, top(0), 0.32, 0.62, 0.34, 0.42, -6, None)
    # --- second: bends and flanges
    elbow(S, -1.95, top(1), 0.34, 0.075, 15, own.GREEN)
    elbow(S, -1.45, top(1), 0.30, 0.065, -25, own.YELLOW)
    turned(S, [(0.15, 0), (0.15, 0.03), (0.08, 0.04), (0.075, 0.16), (0.13, 0.17), (0.13, 0.20)], 9, base=(-0.45, top(1), 0.34), paint=own.RED, lost=0.08, **k)
    turned(S, [(0.115, 0), (0.115, 0.03), (0.06, 0.04), (0.055, 0.28), (0.04, 0.34)], 9, base=(0.02, top(1), 0.30), paint=own.BLUE, lost=0.08, **k)
    core_box(S, 1.20, top(1), 0.34, 0.52, 0.16, 0.34, 9, own.RED)
    core_box(S, 1.22, top(1) + 0.162, 0.34, 0.44, 0.12, 0.30, -4, None)
    elbow(S, 1.98, top(1), 0.33, 0.07, 70, own.RED)
    # --- third: small ones, a place where something was taken
    gear_on(S, -1.90, top(2), 0.27, 0.17, 12, None, 3)
    core_box(S, -1.22, top(2), 0.33, 0.46, 0.15, 0.30, -8, own.BLUE)
    turned(S, [(0.10, 0), (0.10, 0.03), (0.05, 0.04), (0.05, 0.15), (0.085, 0.16), (0.085, 0.19)], 8, base=(0.55, top(2), 0.36), paint=own.YELLOW, lost=0.08, **k)
    turned(S, [(0.09, 0), (0.12, 0.06), (0.12, 0.14), (0.05, 0.19), (0.045, 0.27)], 9, base=(1.25, top(2), 0.33), paint=own.RED, lost=0.05, **k)
    turned(S, [(0.08, 0), (0.11, 0.05), (0.11, 0.12), (0.05, 0.16), (0.045, 0.22)], 9, base=(1.58, top(2), 0.28), paint=own.GREEN, lost=0.05, **k)
    # --- top: long templates and a box
    for i, (x, z, a, L) in enumerate(((-1.5, 0.22, 2, 1.5), (-1.4, 0.34, -3, 1.3), (-1.55, 0.45, 1, 1.1))):
        flat_pattern(S, (x, top(3) + 0.016, z), (L, 0.030, 0.09), (0, a, 0), lam=0.1, seg=0.6, dens=0.9)
    core_box(S, 0.35, top(3), 0.34, 0.55, 0.20, 0.36, 5, own.YELLOW)
    elbow(S, 1.75, top(3), 0.32, 0.08, -10, own.BLUE)


def gear_on(S, x, y, z, r, teeth, paint, seed):
    """Half a gear standing on its parting face."""
    S.frame((x, y + 0.004, z), (-6 + 3 * seed, (8, -6, 14)[seed - 1], 0))
    toothed(S, r, 0.085, teeth, r * 0.3, 3, "store_wood", half=True, paint=paint, lost=0.08, dens=1.2)
    S.frame()


def elbow(S, x, y, z, r, a, paint):
    """A quarter bend lying on its side on the shelf, flanges and core prints at both ends."""
    S.frame((x, y + r * 1.45, z), (0, a, 0))
    L = 0.20
    path = [(-L, 0, -L * 0.5), (-L * 0.35, 0, -L * 0.5), (L * 0.2, 0, -L * 0.28), (L * 0.42, 0, L * 0.25), (L * 0.42, 0, L * 0.75)]
    S.tube(path, r, 8, "store_wood", paint=paint, lost=0.05, **dict(K, dens=1.2))
    for p, d in ((A(*path[0]), A(-1, 0, 0)), (A(*path[-1]), A(0, 0, 1))):
        S.tube([p, p + d * 0.028], r * 1.42, 9, "store_wood", paint=paint, lost=0.14, **dict(K, dens=1.2))
        S.tube([p + d * 0.02, p + d * 0.085], r * 0.62, 7, "store_wood", paint=own.PRINT, lost=0.06, split=False, **dict(K, dens=1.2))
    S.frame()


def core_box(S, x, y, z, w, h, d, a, paint):
    """A core box: two halves of a block clamped on dowels, the hollow of the core open at its end and along its front."""
    S.frame((x, y, z), (0, a, 0))
    def front(c, rgb):
        if c.face != "+z":
            return rgb
        rgb = mix(rgb, "NEAR_BLACK", (np.abs(c.v - c.h * 0.5) < 0.005) * 0.9)
        m = np.hypot(c.u - c.w * 0.5, c.v - c.h * 0.5) < c.h * 0.24
        rgb = mix(rgb, "COAL", m * 0.95)
        rgb = mix(rgb, "VARNISH", (m & (c.v > c.h * 0.62)) * 0.5)
        for q in (0.1, 0.9):
            rgb = mix(rgb, "STRAW", (np.hypot(c.u - c.w * q, c.v - c.h * 0.25) < 0.013) * 0.8)
        words = "%d" % (int(abs(x) * 100) % 90 + 7)
        return own.brushed(c, rgb, c.text(words, c.w * 0.72, c.h * 0.60, 0.035, 0.010, int(w * 100), 0.03), "WHITEWASH_LIGHT", 0.85)
    flat_pattern(S, (0, h / 2, 0), (w, h, d), lam=0.085, seg=0.3, paint=paint, lost=0.05, dens=1.2, skip="-y", decal=front)
    S.frame()


# ================================================================ flat things: no colliders. x, z = metres from a room's south-west corner; the pieces stand on the room's middle

HERE = os.path.dirname(os.path.abspath(__file__))
with open(os.path.join(HERE, "../data/depot6/works.json"), encoding="utf8") as _f:
    HOUSE = next(b for b in json.load(_f)["BUILDINGS"] if b["id"] == "sklad2")
ROOMS = {r["id"]: r for r in HOUSE["rooms"]}
WINGS = ("mag_zejscie", "mag_waga", "mag_szatnia", "mag_biuro", "mag_lakiernia")
SOUTH = (1.4, 4.1, 6.9, 9.7, 12.5, 15.2)                            # middles of the pattern shop's south windows
ROOM_X, ROOM_Z, ROOF = 17.2, 21.2, 3.38                             # the three big floors; ROOF is just under the roof's own ceiling (3.4)
SHAFT = (7.8, 11.4, 13.8, 17.4)                                    # the lift shaft goes up through them
STAIRS, TOWER = (-0.1, 2.72, 15.14, 21.3), (7.6, 11.6, 13.6, 17.6)   # the stairwell and the shaft with their walls
JOISTS = [0.55 + 1.255 * i + 0.03 * (i % 3) for i in range(17)]    # middles along z
GIRDERS = (4.4, 13.4)                                              # middles along x
MIDDLE = (-ROOM_X / 2, 0, -ROOM_Z / 2)                             # a baked point reaches 16 m from its origin at most
BENCHES = ((5.4, 7.8, 5.6, 6.9), (11.0, 13.4, 8.2, 9.6))           # where there is sawdust in the pattern shop


def size_of(rid):
    (x0, x1, z0, z1), (y0, y1) = ROOMS[rid]["rect"], ROOMS[rid]["y"]
    return x1 - x0, z1 - z0, y1 - y0


def faces_of(rid):
    """The room's walls: (runs along, c, from, to, which way it looks). The big floors go round the stairwell and the lift shaft."""
    w, d, _ = size_of(rid)
    if w < 17:
        return [("x", 0, 0, w, 1), ("z", w, 0, d, -1), ("x", d, 0, w, -1), ("z", 0, 0, d, 1)]
    x, n = STAIRS[1], STAIRS[2]
    a, b, s, e = TOWER
    return [("x", 0, 0, w, 1), ("z", w, 0, d, -1), ("x", d, x, w, -1), ("z", 0, 0, n, 1), ("z", x, n, d, 1), ("x", n, 0, x, -1),
            ("z", a, s, e, -1), ("z", b, s, e, 1), ("x", s, a, b, -1), ("x", e, a, b, 1)]


def holes_of(rid, axis, c, a0, a1):
    """Windows, gates and doors in that face, out of works.json: (middle, foot, top, half width, round-headed) in the room's own metres."""
    (x0, _, z0, _), (y0, y1) = ROOMS[rid]["rect"], ROOMS[rid]["y"]
    along, across = (x0, z0) if axis == "x" else (z0, x0)
    out = []
    for q in HOUSE["walls"] + HOUSE["parts"]:
        if (q.get("axis") or ("x" if q["side"] in "SN" else "z")) != axis or abs(q["c"] - across - c) > (0.45 if "side" in q else 0.13):
            continue
        for o in q.get("windows", []):
            out.append((o["at"] - along, o["sill"] - y0, o["sill"] + o["h"] - y0, o["w"] / 2, True))
        for o in q.get("openings", []):
            out.append((o["at"] - along, o["y"] - y0, o["y"] + o["top"] - y0, o["w"] / 2 + 0.02, False))
    return [h for h in out if h[2] > 0.1 and h[1] < y1 - y0 - 0.1 and a0 - h[3] < h[0] < a1 + h[3]]


def lining(S, rid, dens=0.60):
    w, d, tall = size_of(rid)
    mid, e, top = (w / 2, d / 2), 0.010, tall - (0.01 if rid == "mag_modelarnia" else 0.03)
    S.frame((-mid[0], 0, -mid[1]))
    if rid == "mag_modelarnia":                                    # the rack darkens the wall behind it
        S.solids.append((S.at + A(0.33, 1.0, 5.2), np.eye(3), A(0.25, 0.95, 2.3), S.name))
    for i, (axis, c, a0, a1, s) in enumerate(faces_of(rid)):
        holes = holes_of(rid, axis, c, a0, a1)
        P = (lambda a, y: (a, y, c + e * s)) if axis == "x" else (lambda a, y: (c + e * s, y, a))
        l, r = (a0, a1) if (axis == "x") == (s > 0) else (a1, a0)  # left and right as seen from the room
        S.quad(P(l, top), P(r, top), P(r, 0), P(l, 0), "store_plain", layer="cut", hard="", dens=dens, damp=0, dust=0, dirt=0,
               decal=lambda c, rgb, i=i, axis=axis, holes=holes: own.wall(c, axis, holes, own.LOOKS[rid], mid, top + 0.01, i))


def deck(S):
    S.frame(MIDDLE)
    w, d = ROOM_X - 0.02, ROOM_Z - 0.02
    S.quad((0.02, 0.008, 0.02), (w, 0.008, 0.02), (w, 0.008, d), (0.02, 0.008, d), "store_plain", layer="cut", hard="", dens=0.60, damp=0, dust=0, dirt=0,
           decal=lambda c, rgb: own.floor(c, rgb, BENCHES, ROOM_X, ROOM_Z, (STAIRS, TOWER)))


def less(lo, hi, cuts):
    """What is left of lo..hi without the cuts."""
    out = [(lo, hi)]
    for a, b in cuts:
        out = [q for x, y in out for q in ((x, min(y, a)), (max(x, b), y)) if q[1] - q[0] > 0.05]
    return out


def boarding(S, rid, roof, joists, girders, holes, joist=0.13, girder=0.31, dens=0.46):
    """Boards, joists along x and girders along z under the slab `roof` metres up: the slab's own ceiling is tar paper, right only from above.
    holes = (x0, x1, z0, z1) left open. Nobody can touch it."""
    w, d, _ = size_of(rid)
    S.frame((-w / 2, 0, -d / 2))
    k = dict(hard="", dens=dens, damp=0, dust=0, dirt=0)
    look = dict(own.ROOFS[rid], size=(w, d))
    paint = lambda part: lambda c, rgb: own.ceiling(c, rgb, joists, girders, part, look)
    rows = sorted({0.0, d} | {min(max(z, 0.0), d) for h in holes for z in h[2:]})
    for z0, z1 in zip(rows, rows[1:]):
        for x0, x1 in less(0, w, [h[:2] for h in holes if h[2] < (z0 + z1) / 2 < h[3]]):
            S.quad((x0, roof, z1), (x1, roof, z1), (x1, roof, z0), (x0, roof, z0), "store_plain", decal=paint("boards"), **k)
    def beam(x0, x1, z0, z1, y, part):                             # an under side and two long flanks
        S.quad((x0, y, z1), (x1, y, z1), (x1, y, z0), (x0, y, z0), "store_plain", decal=paint(part), **k)
        if part == "joist":
            S.quad((x1, roof, z0), (x0, roof, z0), (x0, y, z0), (x1, y, z0), "store_plain", decal=paint(part), **k)
            S.quad((x0, roof, z1), (x1, roof, z1), (x1, y, z1), (x0, y, z1), "store_plain", decal=paint(part), **k)
        else:
            S.quad((x0, roof, z0), (x0, roof, z1), (x0, y, z1), (x0, y, z0), "store_plain", decal=paint(part), **k)
            S.quad((x1, roof, z1), (x1, roof, z0), (x1, y, z0), (x1, y, z1), "store_plain", decal=paint(part), **k)
    for z in joists:
        for x0, x1 in less(0, w, [h[:2] for h in holes if h[2] - 0.07 < z < h[3] + 0.07]):
            beam(x0, x1, z - 0.07, z + 0.07, roof - joist, "joist")
    for x in girders:
        beam(x - 0.11, x + 0.11, 0, d, roof - girder, "girder")


def ceiling(S):
    boarding(S, "mag_modelarnia", ROOF, JOISTS, GIRDERS, (SHAFT,))


def over(rid):
    """The ceiling of any other room; in the halls the beams stay over the racks (3.15 m)."""
    def make(S):
        w, d, tall = size_of(rid)
        if w > 17:
            s = (0.35, 0.80)[rid == "mag_hala1"]
            boarding(S, rid, tall - 0.02, [s + 1.58 * i + 0.03 * (i % 3) for i in range(13)], ((3.9, 12.6), (5.2, 14.1))[rid == "mag_hala1"], (STAIRS, TOWER), 0.10, 0.22, 0.42)
        else:
            boarding(S, rid, tall - 0.02, [0.5 + 1.4 * i for i in range(4)], (), (), 0.14, 0, 0.42)
    return make


def moonlight(S):
    """Layer "moon" (store_inside_moon.tres, by hand: unlit, added to the picture): a pale sheet right behind the glass of every window of
    this floor, and the weak pool it leaves on the south wall. Seen only from the room; it lights nothing, so nobody is lit by it."""
    S.frame(MIDDLE)
    k = dict(layer="moon", hard="", damp=0, dust=0, dirt=0)
    with open(os.path.join(HERE, "../data/depot6/works_windows.json"), encoding="utf8") as f:
        every = json.load(f)
    deep = 0.4 - every["glass"] + 0.01                             # from the room's face of the wall to just behind the glass
    for w in every["windows"]:
        if w["id"] != "sklad2" or w["y0"] < 8.6 or w["y0"] > 12:
            continue
        m, h = w["at"] - (-95.6 if w["side"] in "SN" else 109.4), w["w"] / 2
        lo, hi = w["y0"] - 8.6, w["y1"] + w["rise"] - 8.6
        P = {"S": lambda a, y: (m + a, y, -deep), "N": lambda a, y: (m - a, y, ROOM_Z + deep),
             "W": lambda a, y: (-deep, y, m - a), "E": lambda a, y: (ROOM_X + deep, y, m + a)}[w["side"]]
        S.quad(P(-h, hi), P(h, hi), P(h, lo), P(-h, lo), "store_plain", decal=lambda c, rgb, w=w: own.sky(c, rgb, w), dens=0.5, **k)
    S.quad((0, 2.9, 0.018), (ROOM_X, 2.9, 0.018), (ROOM_X, 0, 0.018), (0, 0, 0.018), "store_plain", decal=lambda c, rgb: own.wash(c, rgb, SOUTH), dens=0.55, **k)


def pieces(S, made):
    for name, make in made.items():
        S.piece(name)
        S.frame()
        make(S)
        if not any(q[3] == name for q in S.solids):                # the bake asks every piece what shades it; a flat one shades nothing
            S.solids.append((A(0, 50, 0), np.eye(3), A(0.01, 0.01, 0.01), name))


def walls(S):
    pieces(S, dict(pattern_shop_walls=lambda S: lining(S, "mag_modelarnia"), pattern_shop_floor=deck))


def halls(S):
    for rid in ("mag_hala", "mag_hala1"):
        pieces(S, {rid + "_walls": lambda S: lining(S, rid, 0.55), rid + "_ceiling": over(rid)})


def wings(S):
    for rid in WINGS:
        pieces(S, {rid + "_walls": lambda S: lining(S, rid, 0.55), rid + "_ceiling": over(rid)})


def store_inside(S):
    pieces(S, dict(pattern_column=column, pattern_stooped=stooped, pattern_tee=tee, pattern_seated=seated, pattern_covered=covered, pattern_bench=bench, pattern_rack=rack, pattern_gear=big_gear))
    S.rng.integers(1 << 30, size=3)                                # the walls and the floor were here: the accepted ceiling keeps its grain
    pieces(S, dict(pattern_shop_ceiling=ceiling, pattern_shop_moon=moonlight))
    S.later = [walls, halls, wings]                                # each a block of its own beside it: the pieces above stay as they are
