"""What changes from day to day at the old heat node (#1120), part of the set "node" (depot_node_shapes.py): each piece here swaps with,
or joins, one that always stood there. fire_fresh and cart_empty are painted by fire() and cart() themselves (fresh=, load=).
Everything is quiet: ash without a glow, dark wool on the line, a radio with a dead dial.
"""
import copy
import numpy as np
import depot_heat_paint as paint
import depot_node_camp as camp
import depot_node_paint as own
import depot_node_shapes as shapes
from cellar_props_kit import mix, ramp, ss
from cellar_props_shapes import on_face
from depot_heat_shapes import A, ring_at

ROPE = "MUD WOOD_DARK DIRT"
STEEL = ["FENCE_GREY", "LEAD_GREY", "RUST"]
# The middle of the two trunks at the rope's height, from the point the piece stands on (map 84.64, 80.43), and their half widths there.
# Measured on the grown trees (Depot6HeatNode.grow): they lean, their feet are at (0, 0) and (-0.86, 4.10).
TREES, BARK, HIGH, SAG = ((0.192, 0.059), (-1.219, 4.493)), (0.080, 0.069), 1.75, 0.12


def twin(S, make, rng, **k):
    """The same thing on another day: made from the same dice, so what did not change stays brick by brick where it was."""
    keep, S.rng = S.rng, copy.deepcopy(rng)
    make(S, **k)
    S.rng = keep


class Line:
    """The rope as a ruler: s = metres along it from the first trunk, off = sideways."""

    def __init__(self):
        a, b = (A(t[0], 0, t[1]) for t in TREES)
        self.d = (b - a) / np.linalg.norm(b - a)
        self.n = A(-self.d[2], 0, self.d[0])
        self.a, self.L = a + self.d * BARK[0], np.linalg.norm(b - a) - sum(BARK)

    def y(self, s):
        return HIGH - 4 * SAG * (s / self.L) * (1 - s / self.L)

    def at(self, s, y=None, off=0.0):
        return self.a + self.d * s + self.n * off + A(0, self.y(s) if y is None else y, 0)


def rope(S, ln):
    for t, q in zip(TREES, BARK):                                  # the trunks darken the knots
        S.solids.append((A(t[0], HIGH, t[1]), np.eye(3), A(q, 0.5, q), S.name))
    S.tube([ln.at(s) for s in np.linspace(-0.02, ln.L + 0.02, 11)], 0.0085, 4, "cloth", names=ROPE, caps=False, solid=False, dens=0.7, damp=0)
    for t, q, s, way in ((TREES[0], BARK[0], 0.0, 1), (TREES[1], BARK[1], ln.L, -1)):
        for k, h in enumerate((-0.012, 0.012)):                    # twice round the trunk, a knot, a loose end
            S.tube([(t[0] + (q + 0.012) * np.cos(w), HIGH + h + 0.012 * np.sin(w + 2 * k), t[1] + (q + 0.012) * np.sin(w)) for w in np.arange(7) * 2 * np.pi / 7],
                   0.009, 3, "cloth", closed=True, names=ROPE, solid=False, dens=0.7, damp=0)
        p = ln.at(s + 0.03 * way, HIGH - 0.004)
        S.tube([p - A(0, 0.022, 0), p, p + A(0, 0.020, 0)], [0.010, 0.022, 0.012], 5, "cloth", names=ROPE, solid=False, dens=1.4, damp=0)
        S.tube([p, p - ln.d * 0.01 + ln.n * 0.02 - A(0, 0.07, 0), p + ln.n * 0.012 - A(0, 0.16, 0)], [0.008, 0.007, 0.005], 3, "cloth", names=ROPE, caps=False, solid=False, dens=1.0, damp=0)


def hook(S, ln, s, turn=1):
    """A bit of wire bent into an S over the rope. Its lower bend is 0.075 under it."""
    y = ln.y(s)
    S.tube([ln.at(s, y - 0.020, -0.016 * turn), ln.at(s, y + 0.014, -0.008 * turn), ln.at(s + 0.004, y + 0.013, 0.010 * turn), ln.at(s + 0.006, y - 0.035, 0.006 * turn),
            ln.at(s + 0.006, y - 0.075, 0.0), ln.at(s + 0.004, y - 0.070, 0.020 * turn), ln.at(s + 0.002, y - 0.050, 0.022 * turn)],
           0.0036, 3, "heat_steel", tones=STEEL, lost=0.2, caps=False, solid=False, dens=1.6)


def limp(S, ln, rows, names, decal, waves, seed, off=0.0, thick=0.014, sides=(1, -1), weave=0.05, k=7, dens=1.0):
    """Cloth hanging down: rows = (y, from s, to s, sag of its middle). Two skins a little apart, so it has a body from the side too."""
    for side in sides:
        g = []
        for i, (y, s0, s1, sag) in enumerate(rows):
            f = i / (len(rows) - 1)
            row = []
            for u in np.linspace(0, 1, k):
                fold = 0.022 * f ** 0.6 * np.sin(waves * np.pi * u + seed + 0.8 * f) + 0.010 * np.sin(3 * f + seed)
                row.append(ln.at(s0 + (s1 - s0) * u, y - sag * np.sin(np.pi * u), off + fold + side * thick * np.sin(np.pi * u) ** 0.5))
            g.append(row)
        S.grid(g, "cloth", layer="cut", names=names, weave=weave, damp=0, dust=0.3, dirt=0.6, dens=dens, decal=decal, solid=False)


def wet(c, rgb):
    """Dark in the depths of the folds and where the water gathered: at the lower edge."""
    rgb = mix(rgb, "MUD", ss(0.52, 0.30, c.n((0.045, 0.6, 0.045), 501, 2)) * 0.55)
    return mix(rgb, "MUD", ss(0.55, 1.05, c.v / c.h + 0.35 * (c.n(0.08, 502) - 0.5)) * 0.6)


def torn(c, by=0.018):
    return c.v < c.h - by * c.n((0.035, 9, 0.035), 503)


def shirt(S, ln, s):
    """A work shirt on two wires through its shoulders."""
    top = ln.y(s) - 0.066
    names = "CAB_GLASS GUARD_COAT GUARD_OLD_COAT_DARK GUARD_OLD_COAT_DARK LEAD_GREY"

    def body(c, rgb):
        u, x = c.u / c.w, c.u - c.w / 2
        rgb = wet(c, rgb)
        rgb = mix(rgb, "TAR", ((np.abs(x) < 0.005) | ((np.abs(np.abs(x) - 0.11) < 0.045) & (np.abs(c.v - 0.17) < 0.005))) * 0.75)      # the front edge, two pockets
        for v in (0.10, 0.21, 0.33, 0.55):                         # one button is missing
            rgb = mix(rgb, "SILICATE_DARK", c.disc(c.w / 2 + 0.013, v, 0.007) * 0.8)
        rgb = mix(rgb, ramp(c.fine, ["WOOD_DARK", "CINDER"]), c.rect(c.w * 0.68, 0.43, c.w * 0.68 + 0.10, 0.54, 0.006) * 0.8)            # a patch
        neck = np.hypot(x, c.v * 1.25) < 0.062
        rgb = mix(rgb, "CINDER", (np.hypot(x, c.v * 1.25) < 0.088) * 0.7)
        rgb = mix(rgb, "NEAR_BLACK", ss(0.030, 0.0, c.w / 2 - np.abs(x)) * ss(0.08, 0.16, c.v) * 0.6)                                  # under the arms
        tail = c.v < c.h - 0.085 * (np.abs(x) / (c.w / 2)) ** 3
        return rgb, (torn(c) & tail & ~neck).astype(float)
    limp(S, ln, [(top, s - 0.165, s + 0.165, 0.035), (top - 0.045, s - 0.225, s + 0.225, 0.0), (top - 0.20, s - 0.200, s + 0.200, 0.0), (top - 0.42, s - 0.195, s + 0.19, 0.0), (top - 0.68, s - 0.20, s + 0.21, 0.0)],
         names, body, 4, 0.6)

    def arm(c, rgb):
        rgb = mix(wet(c, rgb), "TAR", (np.abs(c.v - c.h + 0.065) < 0.005) * 0.7)
        return rgb, torn(c, 0.012).astype(float)
    for side, drop, w in ((-1, 0.60, 0.058), (1, 0.55, 0.062)):    # the sleeves hang empty beside it
        rows = [(top - 0.03 - y, s + side * m - q, s + side * m + q, 0) for y, m, q in ((0, 0.205, w * 0.55), (0.08, 0.240, w), (0.32, 0.292, w * 0.88), (drop, 0.312, w * 0.72))]
        limp(S, ln, rows, names, arm, 1.5, 2.0 + side, off=0.014 * side, thick=0.018, k=4)
    for x, t in ((-0.14, 1), (0.13, -1)):
        hook(S, ln, s + x, t)


def trousers(S, ln, s):
    """Quilted work trousers, hung by the waist."""
    top, names = ln.y(s) - 0.066, "MUD SOOT BUM_TROUSERS CINDER"

    def quilt(c, rgb):
        rgb = mix(rgb, "NEAR_BLACK", (((c.u + 0.004 * np.sin(c.v * 30)) % 0.042) < 0.006) * 0.55)
        rgb = mix(rgb, "DIRT", ss(0.60, 0.74, c.n(0.07, 511, 2)) * 0.45)
        return rgb

    def seat(c, rgb):
        rgb = mix(wet(c, quilt(c, rgb)), "TAR", ((np.abs(c.v - 0.045) < 0.005) | ((np.abs(c.u - c.w / 2) < 0.005) & (c.v < 0.2))) * 0.8)
        return mix(rgb, "WOOL_DARK", c.disc(c.w / 2 + 0.02, 0.022, 0.008) * 0.8), np.ones_like(c.u)

    def leg(c, rgb):
        rgb = wet(c, quilt(c, rgb))
        knee = c.rect(c.w * 0.18, 0.16, c.w * 0.82, 0.30, 0.008)
        rgb = mix(rgb, ramp(c.fine, ["WOOD_DARK", "CINDER", "DIRT"]), knee * 0.6)
        return rgb, torn(c, 0.015).astype(float)
    limp(S, ln, [(top, s - 0.185, s + 0.185, 0.022), (top - 0.10, s - 0.20, s + 0.20, 0.008), (top - 0.25, s - 0.21, s + 0.21, 0)], names, seat, 3, 1.4, thick=0.020)
    for a, b, a2, b2, low, t in ((-0.21, -0.002, -0.200, -0.035, 0.775, 0.3), (0.002, 0.21, 0.020, 0.190, 0.790, 2.2)):
        limp(S, ln, [(top - 0.24, s + a, s + b, 0), ((top - 0.24 + low) / 2, s + (a + a2) / 2 - 0.006, s + (b + b2) / 2, 0), (low, s + a2, s + b2, 0)], names, leg, 1.6, t, thick=0.022, k=4)
    for x, t in ((-0.15, -1), (0.145, 1)):
        hook(S, ln, s + x, t)


def over(S, ln, s, w, front, back, names, decal, seed, slip=0.0):
    """A strip of cloth thrown over the rope: one sheet, up one side and down the other. slip = how much lower one corner hangs."""
    g = []
    ys = [(1, front), (1, front * 0.45), (1, 0.05), (0, -0.012), (-1, 0.05), (-1, back * 0.5), (-1, back)]
    for side, drop in ys:
        g.append([ln.at(s + w * (u - 0.5) * (1 - 0.10 * drop), ln.y(s + w * (u - 0.5)) - drop - slip * u * (drop / front),
                        side * (0.013 + 0.05 * drop) + 0.014 * np.sin(5 * u + seed + 4 * drop) * min(drop * 6, 1)) for u in np.linspace(0, 1, 5)])
    S.grid(g, "cloth", layer="cut", names=names, weave=0.07, damp=0, dust=0.3, dirt=0.6, dens=1.0, decal=decal, solid=False)


def rag(stripe=None, holes=True):
    def f(c, rgb):
        low = np.abs(c.v / c.h - 0.55) * 2
        rgb = mix(rgb, "MUD", ss(0.52, 0.30, c.n((0.05, 0.6, 0.05), 521, 2)) * 0.5)
        rgb = mix(rgb, "MUD", ss(0.6, 1.1, low + 0.4 * (c.n(0.07, 522) - 0.5)) * 0.6)
        rgb = mix(rgb, "TAR", ss(0.68, 0.76, c.n(0.06, 523, 2, True)) * 0.6)
        if stripe:
            rgb = mix(rgb, stripe, sum((np.abs(c.v - x) < 0.010).astype(float) for x in (0.06, 0.09, c.h - 0.08)) * (c.n(0.03, 524) > 0.3) * 0.6)
        ends = 0.016 * c.n((0.03, 9, 0.03), 525)
        keep = (c.v > ends) & (c.v < c.h - ends)
        return rgb, (keep & ~((c.n(0.05, 526, 1, True) > 0.90) & holes)).astype(float)
    return f


def lines(S):
    ln = Line()
    S.piece("line_empty")
    rope(S, ln)
    hook(S, ln, 1.72)
    hook(S, ln, 2.66, -1)
    S.piece("line_clothes")
    rope(S, ln)
    over(S, ln, 1.28, 0.34, 0.56, 0.44, "SOOT CINDER CONCRETE_DARK", rag("WOOD_DARK"), 0.4, 0.03)
    shirt(S, ln, 1.92)
    trousers(S, ln, 2.58)
    over(S, ln, 3.02, 0.24, 0.40, 0.33, "MUD SOOT CINDER", rag(), 1.9, -0.03)
    over(S, ln, 3.31, 0.22, 0.34, 0.42, "SOOT WOOD_DARK CINDER", rag(), 3.3, 0.04)


STEP = 0.042 * 4.9                                                 # one group of five with its gap, as own.tally() sets them


def tallies(S):
    """The days since the last full row, over the workbench. 0 = the lower left corner of a group, z 0 = the wall."""
    for name, n, seed in [("tally_%d" % n, n, 11) for n in range(1, 6)] + [("tally_5b", 5, 12), ("tally_5c", 5, 13)]:
        S.piece(name)
        S.solids.append((A(0, 0, -1), np.eye(3), A(0.1, 0.1, 0.1), name))      # the kit wants something solid in every piece; this shades nothing
        chalk(S, -0.032, 0.160, 0.155, -0.025, (n,), 0.032, 0.025, seed)


def chalk(S, x0, y1, x1, y0, rows, u, v, seed):
    S.quad((x0, y1, 0), (x1, y1, 0), (x1, y0, 0), (x0, y0, 0), "stuff", layer="cut", names="WHITEWASH_LIGHT", dens=1.3, damp=0, dust=0, dirt=0.2, hard="",
           decal=lambda c, rgb: (rgb, (own.tally(c, rgb * 0, u, v, rows, own=seed).max(-1) > 0.33).astype(float)))


def radio(S):
    """A pocket transistor in the brown leather case it was sold in, one corner held by tape; a wire for an aerial goes up to the tool
    board. 0 = under its middle, z+ = its front. The dial is dead."""
    S.piece("radio")
    w, h, d = 0.215, 0.135, 0.050

    def front(c, rgb):
        rgb = mix(rgb, "TAR", (np.abs(c.edge - 0.007) < 0.0022) * (((c.u + c.v) % 0.014) < 0.009) * 0.9)                                # the seam
        dots = np.hypot((c.u % 0.0171) - 0.0085, (c.v % 0.0171) - 0.0085) < 0.0062
        grille = c.rect(0.018, 0.028, 0.118, 0.116)
        rgb = mix(rgb, "NEAR_BLACK", grille * dots * 0.95)
        rgb = mix(rgb, "WALLPAPER_DARK", c.rect(0.128, 0.022, 0.200, 0.062) * 0.85)                                                      # a dull brass rim, the dial in it
        rgb = mix(rgb, ramp(c.fine, ["CAB_GLASS", "GLASS_DIRTY"]), c.rect(0.132, 0.026, 0.196, 0.058))
        ticks = ((c.u % 0.009) < 0.0026) & (np.abs(c.v - 0.036) < 0.004) | (np.abs(c.v - 0.047) < 0.0014)
        rgb = mix(rgb, "WHITEWASH_DARK", c.rect(0.136, 0.029, 0.192, 0.055) * ticks * 0.7)
        rgb = mix(rgb, "OXIDE_RED", c.rect(0.171, 0.028, 0.1735, 0.056) * 0.9)
        rgb = mix(rgb, "VARNISH_LIGHT", ss(0.62, 0.72, c.n(0.03, 531, 2)) * ss(0.030, 0.0, c.edge) * 0.8)                                 # rubbed corners
        return tape(c, rgb)

    def tape(c, rgb):
        P = c.P
        x, y = P[..., 0], P[..., 1]
        k = (x * 0.94 - y * 0.34 < -0.085 + 0.002 * np.sin(y * 300)) & (x * 0.94 - y * 0.34 > -0.114)
        return mix(rgb, ramp(c.fine, ["FELT_GREY", "CINDER", "LEAD_GREY"]), k * 0.95)

    def case(c, rgb):
        rgb = mix(rgb, "WOOD_DARK", ss(0.5, 0.75, c.n(0.04, 532, 2)) * 0.6)
        if c.face == "+z":
            return front(c, rgb)
        if c.face == "+y":
            rgb = mix(rgb, "TAR", (np.abs(c.v - c.h * 0.42) < 0.0025) * 0.9)                                                              # the flap
        return tape(c, mix(rgb, "VARNISH_LIGHT", ss(0.007, 0.0, c.edge) * (c.n(0.02, 533) > 0.45) * 0.6))
    lean = (-7, 6, 0)                                              # against the wall, not quite square to it
    S.frame((0, 0.001, 0), lean)
    S.box((0, h / 2, 0), (w, h, d), "stuff", names="GUARD_BOOTS MUD WOOD_DARK WOOD", big=0.6, cell=0.05, j=0.002, dens=2.4, damp=0, dust=0.4, decal=case, taper=A(0.985, 0.90))
    for x, r in ((0.050, 0.013), (0.083, 0.010)):                  # volume and tuning, ribbed
        S.lathe((x, 0.036, d / 2 - 0.002), [(r, 0), (r, 0.010), (r * 0.7, 0.013)], 7, "stuff", axis=(0, 0, 1), names="COAL TAR FENCE_GREY", dens=2.4, damp=0, solid=False)
    S.tube([(-w / 2 + 0.004, h - 0.012, 0), (-0.085, h + 0.028, 0.012), (-0.01, h + 0.040, 0.026), (0.07, h + 0.020, 0.018), (w / 2 - 0.004, h - 0.014, 0)], 0.0065, 4, "stuff",
           names="GUARD_BOOTS WOOD_DARK VARNISH", squash=A(1, 0.6, 1), caps=False, dens=2.0, damp=0, solid=False)
    S.frame()
    S.tube([(0.085, h - 0.01, -0.010), (0.098, h + 0.07, -0.036), (0.066, 0.29, -0.052), (0.040, 0.39, -0.050), (0.022, 0.462, -0.052), (0.004, 0.478, -0.046), (-0.004, 0.462, -0.045)],
           0.0032, 3, "stuff", names="COPPER_DARK RUST VARNISH", caps=False, dens=1.6, damp=0, solid=False)
    S.box((0.018, 0.466, -0.052), (0.008, 0.008, 0.022), "heat_steel", tones=None, rot=(-12, 0, 0), dens=2, solid=False)                    # the nail it is wound on


def traces(S):
    twin(S, camp.fire, S.dice["fire"], fresh=True)
    twin(S, shapes.cart, S.dice["cart"], load=False)
    lines(S)
    tallies(S)
    radio(S)
