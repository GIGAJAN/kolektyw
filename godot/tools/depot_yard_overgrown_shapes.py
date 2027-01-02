"""The overgrown yard between the forge and the boiler works (#1275, look sample), set "yardgrown" of bake_depot_props.py. Placed by
scripts/depot6/depot6_overgrown_yard.gd. So far one piece: the boiler of a steam locomotive nobody collected. It lies along z round its
own 0, 0 (the middle of BOILER in data/depot6/works.json, whose radii and length it fills: the colliders are made from those numbers).
West (-x) is the side you walk past, +z the torn end you can walk into.
Everything on the shell is laid out by th (0 = the crown, + = east) and z, so no stain or plate repeats.
"""
import json
import os
import numpy as np
import cellar_props_kit as kit
from cellar_props_kit import A, Chart, mix, ramp, ss, turn, unit
from cellar_props_shapes import beam
from depot_heat_paint import bolt, coat
from depot_paint import runs
from depot_water_paint import streak, words

with open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "data", "depot6", "works.json"), encoding="utf8") as f:
    BOILER = json.load(f)["BOILER"]
YC, R = BOILER["y"], BOILER["r"]
RI = R - BOILER["t"]
HALF = (BOILER["z"][1] - BOILER["z"][0]) / 2
LAPS = (-0.85, 0.80)                                               # where the three courses of plate overlap
SEAMS = ((-1.22, 1.9), (-0.42, 0.95), (-1.02, 2.3))                # th of the lengthwise joints of each course
BITE = (-1.06, -0.30)                                              # th: the west shoulder of the open end, torn away above head height
VARNISH = ["COAL", "TAR", "CINDER", "GLASS_DIRTY"]                 # black boiler varnish gone grey
RUSTY = ["GUARD_BOOTS", "SOOT", "WOOD_DARK", "RUST", "WOOD_DARK", "RUST", "FLOORBOARDS"]  # brown: a red would glow in the torch


def end_z(th):
    """Where the plate ends at the open side: cut by a torch in short bites, and one piece torn out of the shoulder."""
    jag = 0.035 * np.sin(th * 9.0) + 0.03 * np.sin(th * 23.0 + 1.0)
    return HALF - 0.065 + jag - 0.42 * ss(BITE[0], BITE[0] + 0.22, th) * ss(BITE[1], BITE[1] - 0.25, th)


# ================================================================ paint

def scale(c, k=0.0):
    """Rust that has come up in plates: three sizes of blotch with hard edges, black pits."""
    big, mid, small = c.n(0.55, 501, 3), c.n(0.16, 502, 3), c.n(0.05, 503, 2)
    rgb = ramp(0.48 + k + 0.75 * (big - 0.5) + 0.55 * (mid - 0.5) + 0.35 * (small - 0.5) + 0.20 * (c.fine - 0.5), RUSTY)
    flake = (c.n(0.11, 504, 3) + 0.3 * (big - 0.5) > 0.60).astype(float)
    rgb = mix(rgb, "GUARD_BOOTS", flake * 0.55)                    # where a plate of scale has dropped off
    return mix(rgb, "VARNISH", np.clip(np.roll(flake, 1, 0) - flake, 0, 1) * 0.6)


def rivets(c, rgb, across, along, rows, pitch=0.115, size=0.019):
    """Lines of rivets: across = metres from the joint, along = metres along it. Every head has a lit top and a shadow; some have gone."""
    for i, q in enumerate(rows):
        s = along / pitch + 0.5 * (i % 2)
        k = np.floor(s)
        d = np.hypot(across - q, (s - k - 0.5) * pitch)
        gone = kit._hash(k, k * 0 + i, k * 0 + 3, 77) < 0.06
        lit = np.hypot(across - q, (s - k - 0.5) * pitch) < size * 0.55
        rgb = mix(rgb, "COAL", (d < size * 1.5) * 0.75)
        rgb = mix(rgb, "WOOD_DARK", (d < size) * ~gone * 0.9)
        rgb = mix(rgb, "VARNISH", lit * ~gone * (c.fine > 0.25) * 0.8)
    return rgb


def shell(c, **_):
    x, y, z = c.P[..., 0], c.P[..., 1], c.P[..., 2]
    th = np.arctan2(x, y - YC)
    down = np.abs(th) * R                                          # metres from the crown along the plate
    r = np.random.default_rng(1275)
    wide = c.n(0.7, 511, 3)
    lap = np.minimum.reduce([np.abs(z - q) for q in LAPS])
    # varnish holds on the flanks and under the handrail; the crown, the foot and the joints lost it first
    lost = 0.23 + 0.36 * ss(0.75, 0.1, down) + 0.32 * ss(0.75, 0.25, y) + 0.16 * ss(0.16, 0.03, lap) + 0.5 * (wide - 0.5)
    lost = lost + 0.30 * ss(0.5, 0.05, end_z(th) - z)
    hold = 0.62 * c.n(0.24, 14, 3) + 0.26 * c.n(0.045, 15, 2) + 0.12 * c.fine + lost
    bare = (hold > 0.74).astype(float)
    skin = coat(c, VARNISH, -1.0, 0.10)
    skin = mix(skin, "WOOD_DARK", runs(bare, 0.28 * c.dens * kit.SS, 0.90 + 0.1 * c.n((9.0, 9.0, 0.02), 16)) * 0.8)
    rgb = mix(skin, scale(c), bare)
    rgb = mix(rgb, "GLASS_DIRTY", np.clip(bare - np.roll(bare, 1, 0), 0, 1) * 0.5)
    for i, q in enumerate(LAPS):                                   # girth joints: the plate's edge, two rows of rivets, rust creeping out
        side = 1 if i == 0 else -1                                 # the middle course is the thinner one, under both others
        rgb = mix(rgb, "COAL", (np.abs(z - q) < 0.011) * 0.9)
        rgb = mix(rgb, "VARNISH", (np.abs(z - q + side * 0.018) < 0.008) * (c.fine > 0.3) * 0.7)
        rgb = rivets(c, rgb, (q - z) * side, down, (0.055, 0.125))
    course = (z > LAPS[0]).astype(int) + (z > LAPS[1]).astype(int)
    for k, pair in enumerate(SEAMS):                               # lengthwise joints: a strap with a row of rivets on either side
        for a in pair:
            d = (th - a) * R
            here = course == k
            strap = here & (np.abs(d) < 0.12)
            rgb = mix(rgb, "COAL", (here & (np.abs(np.abs(d) - 0.12) < 0.009)) * 0.85)
            rgb = np.where(strap[..., None], rivets(c, rgb, d, z + 9, (-0.075, 0.075), 0.12), rgb)
    for zz, a in ((-1.95, -1.5), (-1.45, -1.5), (-0.35, -1.62), (0.2, -1.62), (1.25, 1.45), (-1.7, 1.4), (1.5, -1.38)):  # washout plugs, each with its own white run
        d = np.hypot(z - zz, (th - a) * R)
        ln = r.uniform(0.35, 0.8)
        y0 = YC + R * np.cos(a)
        same = np.sign(a) * x > 0
        off = np.where(same, z - zz + 0.10 * (c.n((0.3, 0.16, 0.3), 520, 2) - 0.5) * ss(0.0, 0.25, y0 - y), 9.0)
        rgb = streak(c, rgb, off - 0.02, y, y0, ln, 0.034, "WOOD_DARK", 0.8)
        for k, q in enumerate(r.uniform(-0.03, 0.03, 3)):          # lime water: a few thin threads, each dries out at its own height
            rgb = streak(c, rgb, off - q, y, y0, ln * (1.0, 0.65, 0.35)[k], 0.008, "MORTAR_GREY", 0.6)
        rgb = mix(rgb, "COAL", (d < 0.078) * 0.85)
        rgb = mix(rgb, "LEAD_GREY", (d < 0.058) * (c.fine > 0.2) * 0.65)
        rgb = mix(rgb, "COAL", ((np.abs(z - zz) < 0.02) & (np.abs(th - a) * R < 0.02)) * 1.0)
    for i in range(26):                                            # rain off the crown and from the rivets, all lengths
        zz, west = r.uniform(-2.45, 2.3), r.random() < 0.6
        same = (x < 0) == west
        rgb = streak(c, rgb, np.where(same, z - zz, 9.0), y, r.uniform(1.2, 2.05), r.uniform(0.3, 1.3), r.uniform(0.012, 0.04), ("SOOT", "FLOORBOARDS", "WOOD_DARK", "COAL")[i % 4], 0.7)
    # written off: brushed on in whitewash by one man in a hurry, running at the foot of the letters
    right = z + 0.66
    up = (1.44 - np.abs(th)) * R - 0.03 * right
    west = x < 0
    rgb = words(c, rgb, "СПИСАН", np.where(west, right, -9.0), up, 0.235, 0.027, "WHITEWASH_DARK", 0.55)
    # soot: smokebox end, and round the chimney and the dome
    for zz, q in ((1.55, 0.75), (-0.8, 0.7)):
        rgb = mix(rgb, "SOOT", ss(q, 0.3, np.hypot(z - zz, down) + 0.35 * (c.n(0.2, 512, 3) - 0.5)) * 0.8)
    rgb = mix(rgb, "SOOT", ss(0.95, 0.0, end_z(th) - z + 0.5 * (c.n(0.18, 513, 3) - 0.5)) * 0.62)
    rgb = burnt(c, rgb, end_z(th) - z)
    # the ground takes it back: wet black line, moss from below and in the lap joints, a cushion of it along the crown
    m = c.n(0.14, 514, 3)
    low = ss(0.80, 0.05, y + 0.7 * (m - 0.5))
    rgb = mix(rgb, "MUD", ss(0.55, 0.1, y + 0.4 * (c.n(0.2, 515, 3) - 0.5)) * 0.75)
    crown = ss(0.62, 0.0, down) * ss(0.48, 0.62, c.n(0.3, 516, 3))
    on = (np.maximum(low, crown * 0.95) * (0.45 + 0.55 * c.n(0.05, 517, 2)) + 0.12 * (c.fine - 0.5)) > 0.36
    return mix(rgb, ramp(0.45 + 1.0 * (c.n(0.06, 518) - 0.5) + 0.3 * (c.fine - 0.5), ["GRASS_DARK", "MOSS", "GRASS_DARK", "MOSS"]), on * 0.9)


def burnt(c, rgb, d):
    """The torch's edge: blue-black beside the cut, drops of slag, clean-ish steel long since brown on the very lip."""
    rgb = mix(rgb, "COAL", ss(0.13, 0.03, d + 0.08 * (c.n(0.05, 519, 2) - 0.5)) * 0.8)
    return mix(rgb, "VARNISH", (d < 0.022) * (c.fine > 0.3) * 0.75)


def inside(c, **_):
    x, y, z = c.P[..., 0], c.P[..., 1], c.P[..., 2]
    th = np.arctan2(x, y - YC)
    rgb = mix(scale(c, -0.10), "SOOT", ss(0.35, 0.62, c.n(0.4, 521, 3)) * 0.75)
    for q in LAPS:
        rgb = mix(rgb, "COAL", (np.abs(z - q) < 0.012) * 0.9)
        rgb = rivets(c, rgb, z - q, np.abs(th) * RI, (-0.06, 0.06))
    level = 0.62 + 0.05 * (c.n(0.2, 522, 2) - 0.5)                 # lime up to where the water used to stand for years after
    rgb = mix(rgb, "MORTAR_GREY", ((np.abs(y - level) < 0.02) + (np.abs(y - level + 0.12) < 0.01)) * (c.n(0.12, 523) > 0.45) * 0.55)
    rgb = mix(rgb, "MUD", ss(0.5, 0.1, y) * 0.8)
    rgb = burnt(c, rgb, end_z(th) - z)
    return rgb * (0.30 + 0.70 * ss(-0.6, 2.4, z))[..., None]       # no light gets to the far end


def tubeplate(c, **_):
    """The plate the fire tubes were rolled into: what makes it a locomotive's boiler. Most of the tubes went for scrap first."""
    x, y = c.P[..., 0], c.P[..., 1] - YC
    rgb = mix(scale(c, 0.02), "SOOT", ss(0.4, 0.6, c.n(0.3, 531, 3)) * 0.5)
    rgb = mix(rgb, "VARNISH", ss(0.5, 0.62, c.n(0.2, 532, 3)) * 0.5)
    def hole(rgb, cx, cy, q, inx):
        d, lit = np.hypot(x - cx, y - cy), np.hypot(x - cx, y - cy + q * 0.25)
        rgb = mix(rgb, "MORTAR_GREY", inx * (d < q * 1.32) * (c.fine > 0.25) * 0.75)
        return mix(rgb, "COAL", inx * (d < q) * 1.0)
    p = 0.125
    row = np.round(y / (p * 0.866))
    cy = row * p * 0.866
    cx = (np.round(x / p - 0.5 * (row % 2)) + 0.5 * (row % 2)) * p
    rgb = hole(rgb, cx, cy, 0.040, (np.hypot(cx, cy) < RI - 0.13) & (cy < 0.16))
    for i, (yy, n) in enumerate(((0.30, 5), (0.52, 4))):
        for k in range(n):
            rgb = hole(rgb, (k - (n - 1) / 2) * 0.27, yy, 0.085, 1.0)
    for k in range(5):
        rgb = bolt(c, rgb, np.hypot(x - (k - 2) * 0.17, y - 0.78), np.hypot(x - (k - 2) * 0.17, y - 0.79), 0.022)
    rgb = mix(rgb, "MUD", ss(0.55, 0.2, y + YC) * 0.7)
    return rgb * 0.95


def head(c, **_):
    """The blind end: riveted rim, an oval lid with one bolt left."""
    x, y = c.P[..., 0], c.P[..., 1] - YC
    d, a = np.hypot(x, y), np.arctan2(x, y)
    rgb = mix(scale(c), "CINDER", (c.n(0.3, 541, 3) > 0.55) * 0.6)
    rgb = rivets(c, rgb, d, a * 1.0, (0.93, 1.00), 0.115)
    o = np.hypot(x / 0.24, (y - 0.25) / 0.17)
    rgb = mix(rgb, "COAL", (np.abs(o - 1) < 0.10) * 0.9)
    rgb = mix(rgb, "VARNISH", (np.abs(o - 0.86) < 0.05) * (c.fine > 0.3) * 0.5)
    rgb = bolt(c, rgb, np.hypot(x, y - 0.25), np.hypot(x - 0.01, y - 0.27), 0.035)
    rgb = streak(c, rgb, x - 0.05, y, 0.1, 0.8, 0.05, "FLOORBOARDS", 0.7)
    rgb = mix(rgb, "MUD", ss(0.6, 0.15, y + YC) * 0.8)
    return mix(rgb, ramp(c.fine, ["GRASS_DARK", "MOSS"]), (ss(0.9, 0.1, y + YC) * c.n(0.08, 542, 3) > 0.34) * 0.85)


def fitting(c, at=(0, 0), ring=0.0, count=14, soot=0.5, **_):
    """Dome, chimney, valve: turned parts on the crown. at = x, z of the middle; ring = radius of the bolts round it."""
    x, y, z = c.P[..., 0] - at[0], c.P[..., 1], c.P[..., 2] - at[1]
    rgb = coat(c, VARNISH, 0.20 + 0.5 * (c.n(0.25, 551, 3) - 0.5), 0.12)
    bare = c.n(0.17, 552, 3) + 0.18 * ss(0.5, 0.9, c.N[..., 1])
    rgb = mix(rgb, scale(c, 0.05), bare > 0.53)
    for i in range(count if ring else 0):
        g = 2 * np.pi * (i + 0.5) / count
        d = np.hypot(x - ring * np.sin(g), z - ring * np.cos(g))
        rgb = bolt(c, rgb, d, np.hypot(x - ring * np.sin(g) + 0.008, z - ring * np.cos(g)), 0.021)
        rgb = mix(rgb, "WOOD_DARK", (np.abs(np.arctan2(x, z) - (g if g < np.pi else g - 2 * np.pi)) < 0.05) * (np.abs(c.N[..., 1]) < 0.5) * (c.fine > 0.2) * 0.7)
    rgb = mix(rgb, "SOOT", ss(0.3, 0.7, c.n(0.2, 553, 3)) * soot)
    on = ss(0.5, 0.95, c.N[..., 1]) * c.n(0.10, 554, 3) > 0.50
    return mix(rgb, ramp(c.fine, ["GRASS_DARK", "MOSS"]), on * 0.85)


def earth(c, dark=1.0, **_):
    """Soil washed and blown up against it: mud, moss, straw, flakes of its own rust."""
    z = c.P[..., 2]
    rgb = ramp(0.45 + 0.9 * (c.n(0.18, 561, 3) - 0.5) + 0.5 * (c.n(0.05, 562) - 0.5) + 0.3 * (c.fine - 0.5), ["TAR", "MUD", "MUD", "DIRT"])
    rgb = mix(rgb, ramp(c.fine, ["GRASS_DARK", "MOSS", "GRASS_DARK"]), (c.n(0.13, 563, 3) > (0.50 if dark == 1.0 else 0.72)) * 0.85)
    rgb = mix(rgb, "RUST", (c.n(0.045, 564, 2) > 0.68) * 0.75)
    rgb = mix(rgb, "STRAW", ((c.n((0.02, 0.05, 0.12), 565, 2) > 0.72) & (c.fine > 0.3)) * 0.45)
    return rgb if dark == 1.0 else rgb * (0.22 + 0.68 * ss(-0.8, 2.4, z))[..., None]


kit.MATS.update(lb_shell=shell, lb_inside=inside, lb_plate=tubeplate, lb_head=head, lb_fit=fitting, lb_earth=earth)


# ================================================================ shape

def half(S, side, radius, cols, mat, out, dens, n=15):
    """One half of a round skin, from the crown (row 0) to the lowest line: down in the picture is down on the boiler, so rust runs right.
    cols = z of every column as a function of th; radius = one per column; out = +1 seen from outside, -1 from inside."""
    th = side * np.linspace(0, np.pi, n)
    d = np.stack([np.sin(th), np.cos(th)], 1)
    pts, nrm = np.zeros((n, len(cols), 3)), np.zeros((n, len(cols), 3))
    for k, (z, q) in enumerate(zip(cols, radius)):
        pts[:, k] = np.stack([d[:, 0] * q, YC + d[:, 1] * q, z(th) if callable(z) else np.full(n, z)], 1)
        nrm[:, k] = np.stack([d[:, 0], d[:, 1], 0 * th], 1) * out
    us = pts[n // 2, :, 2] - pts[n // 2, 0, 2]
    us = np.maximum.accumulate(us + np.arange(len(us)) * 1e-4)
    S.charts.append(Chart(pts, nrm, us, np.abs(th) * R, S._part(mat, dict(dens=dens)), "", "v"))
    S.charts[-1].face = "skin"


def disc(S, z, q, out, mat, dens, n=28, **o):
    a = np.linspace(0, 2 * np.pi, n + 1)[:-1]
    c0 = A(0, YC, z)
    ring = np.stack([np.sin(a) * q, np.cos(a) * q, 0 * a], 1)
    S.charts.append(Chart(np.array([[c0]]), np.array([[A(0, 0, out)]]), A(0, 2 * q), A(0, 2 * q), S._part(mat, dict(dens=dens, **o)), "", "end", dict(c=c0, x=A(1, 0, 0), y=A(0, 1, 0), r=q, ring=ring)))
    S.charts[-1].face = "cap"


def boiler(S):
    r = S.rng
    S.piece("boiler")
    S.frame()
    lo = R - 0.022
    cols = (-HALF, LAPS[0], LAPS[0], LAPS[1], LAPS[1], 1.95, end_z)
    for side in (-1, 1):
        half(S, side, (R, R, lo, lo, R, R, R), cols, "lb_shell", 1, 1.34)
        half(S, side, (RI, RI, RI), (-HALF + 0.14, 1.0, end_z), "lb_inside", -1, 0.75)
    th = np.linspace(-np.pi, np.pi, 29)                            # the thickness of the plate: torn end and blind end
    for z, out in ((end_z(th), 1), (np.full(29, -HALF), -1)):
        pts = np.array([[A(np.sin(a) * q, YC + np.cos(a) * q, zz) for a, zz in zip(th, z)] for q in (R, RI)])
        S.charts.append(Chart(pts, np.broadcast_to(A(0, 0, out), pts.shape).copy(), (th + np.pi) * R, A(0, R - RI), S._part("lb_fit", dict(dens=0.8, soot=0.3)), "tb", "u"))
    disc(S, -HALF + 0.09, RI + 0.01, -1, "lb_head", 0.95)
    disc(S, -HALF + 0.15, RI + 0.01, 1, "lb_plate", 1.1)
    for x, y, ln in ((-0.3125, 0.325, 0.24), (0.25, 0.108, 0.12), (0.4375, -0.325, 0.30), (-0.5625, -0.108, 0.16)):   # a few tubes the saw left
        S.tube([(x, YC + y, -HALF + 0.14), (x + r.normal(0, 0.01), YC + y - 0.03 * ln / 0.2, -HALF + 0.14 + ln)], 0.041, 6, "lb_fit", dens=0.6, gain=0.5, solid=False)
    # the piece of plate torn out of the shoulder is still hanging on, rolled up and back
    g = []
    for i, a in enumerate(np.linspace(-0.92, -0.46, 4)):
        d = A(np.sin(a), np.cos(a), 0)
        row = []
        for t in np.linspace(0, 1, 5):
            lift = 0.20 * t ** 1.5 * (0.55 + 0.45 * i / 3)
            row.append(A(0, YC, 0) + d * (R + 0.005 + lift) + A(0, 0, end_z(a) - 0.03 + 0.30 * np.sin(1.9 * t) * (0.8 + 0.07 * i)))
        g.append(row)
    g = np.array(g)
    for k in (1, -1):
        S.grid(g if k == 1 else g[:, ::-1] - A(0, 0.012, 0), "lb_fit", dens=0.9, soot=0.7)
    # dome: a broad foot, a neck, its flange; the lid has been prised off and put back crooked
    top = YC + R
    fit = dict(dens=0.95, solid=False)
    S.lathe((0, 0, -0.80), [(0.53, top - 0.14), (0.47, top - 0.02), (0.40, top + 0.05), (0.39, top + 0.19), (0.47, top + 0.20), (0.47, top + 0.245)], 14, "lb_fit", capmat=("lb_fit", dict(at=(0, -0.80), ring=0.43)), at=(0, -0.80), **fit)
    S.frame((0.05, top + 0.265, -0.74), (5.0, 0, -6.0))
    S.lathe((0, 0, 0), [(0.455, 0.0), (0.455, 0.035), (0.37, 0.06), (0.29, 0.15), (0.13, 0.20), (0.02, 0.205)], 14, "lb_fit", at=(0.05, -0.74), ring=0.415, count=12, **fit)
    S.frame()
    # chimney: the saddle and a stump, sawn off on a slant
    S.tube([(0, top - 0.14, 1.52), (0, top - 0.02, 1.52), (0, top + 0.06, 1.52), (0.01, top + 0.30, 1.50), (0.02, top + 0.36, 1.49)], [0.44, 0.34, 0.265, 0.25, 0.262], 12, "lb_fit", capmat=("stuff", dict(names="COAL COAL SOOT")), at=(0, 1.52), ring=0.39, count=10, soot=0.9, **fit)
    # two safety valves: one whole, of the other just the seat; a length of pipe bent when it was torn away
    S.lathe((-0.10, 0, 0.18), [(0.10, top - 0.05), (0.10, top + 0.03), (0.055, top + 0.04), (0.055, top + 0.20), (0.075, top + 0.21), (0.05, top + 0.26)], 8, "lb_fit", **fit)
    S.lathe((0.14, 0, 0.18), [(0.10, top - 0.05), (0.10, top + 0.03)], 8, "lb_fit", **fit)
    S.tube([(0.30, top - 0.12, -1.75), (0.31, top + 0.08, -1.74), (0.25, top + 0.17, -1.66), (0.10, top + 0.20, -1.52)], 0.042, 6, "lb_fit", dens=0.8, solid=False)
    # the handrail along the west flank: bent, its front end come off its last post and hanging
    at = lambda z, a, off: A(np.sin(a) * (R + off), YC + np.cos(a) * (R + off), z)
    S.tube([at(-2.25, -0.80, 0.075), at(-1.40, -0.80, 0.075), at(-0.70, -0.82, 0.06), at(0.10, -0.79, 0.085), at(0.60, -0.84, 0.07), at(1.25, -1.02, 0.03)], 0.021, 5, "lb_fit", soot=0.1, gain=1.25, dens=0.6, solid=False)
    for z in (-2.10, -0.95, 0.15, 1.30):
        S.tube([at(z, -0.80, -0.01), at(z, -0.80, 0.09)], 0.026, 4, "lb_fit", dens=0.5, solid=False)
    # earth banked up along the foot, and the silt inside
    zs = np.linspace(-HALF - 0.10, HALF - 0.12, 12)
    for side in (-1, 1):
        g = []
        for i, z in enumerate(zs):
            k = np.sin(np.pi * np.clip(i / 11, 0.04, 0.96)) ** 0.4
            h = (0.13 + 0.10 * r.random()) * k
            q = np.sqrt(R * R - (YC - h) ** 2)
            g.append([A(side * (q - 0.03), h + 0.01, z), A(side * (q + 0.13 * k), h * 0.62, z + r.normal(0, 0.02)), A(side * (q + (0.34 + 0.16 * r.random()) * k), -0.02, z)])
        S.grid(g if side < 0 else [row[::-1] for row in g], "lb_earth", dens=0.9, dust=0)
    g = [[A(x, 0.015 + 0.07 * (x / 0.55) ** 2 + 0.03 * r.random() - 0.06 * (i == 7), z + 0.10 * np.sin(5 * x)) for x in np.linspace(-0.60, 0.60, 5)] for i, z in enumerate(np.linspace(-HALF + 0.16, HALF - 0.12, 8))]
    S.grid(g[::-1], "lb_earth", dens=0.7, dust=0, dark=0.5)
    beam(S, (-0.28, 0.06, -1.5), (0.34, 0.10, -0.9), (0.03, 0.12), tone="dark", gain=0.4)      # a board in the dark


def yardgrown(S):
    boiler(S)
    up = [c for c in S.charts if getattr(c, "face", "") == "sheet"]
    for c in up:                                                   # sheets of earth look at the sky, whichever way they were laid out
        if c.part["mat"] == "lb_earth" and c.nrm[..., 1].mean() < 0:
            c.nrm = -c.nrm
