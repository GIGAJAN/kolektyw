"""Paint for the bogie hall's gate leaves (#1177, depot_works_gates_shapes.py): material `gates`.

A leaf is one surface: every stain is laid out by its place on the leaf (x from its middle, y from its foot), so it runs on from the sheet
over rails and straps. Old green oil paint over red lead over rust; what is left of it is given as a share (data/depot6/works_gates.json).
Rust runs down from bare spots, bolts and hinges, damp and mud climb from the ground, hands wore the paint off round the handle.
Edges are hard, no blends. Colours: palette names only.
"""
import numpy as np
import cellar_props_kit as kit
from cellar_props_kit import _hash, mix, ramp, ss
from depot_paint import runs


class Spot:
    """What the paint has to know of one leaf."""
    def __init__(self, look, hinge, half, high):
        self.look, self.hinge, self.half, self.high = look, hinge, half, high
        self.seed = look["seed"]
        self.hand = (-hinge * (half - 0.17), look["handle"][0] if look.get("handle") else 1.35)
        self.bolts = []                                            # heads on the straps: x, y, how far the rust has run
        r = np.random.default_rng(self.seed)
        for y, long, lean in look["straps"]:
            for d in (0.16, long * 0.55, long - 0.07):
                self.bolts.append((hinge * (half - d), y - np.tan(np.radians(lean)) * d * hinge, r.uniform(0.15, 1.1)))
        self.limit = {}
        q = np.stack([r.uniform(-half, half, 20000), r.uniform(0, high, 20000), np.zeros(20000)], -1)
        for side in (1, -1):                                       # a share of the paint, whatever the noise makes of this leaf
            f = self.wear(q, side)
            share = look["rust"][0 if side > 0 else 1]
            self.limit[side] = [np.quantile(f, 1 - min(0.985, share + more)) for more in (0.0, 0.10)]

    def n(self, P, cell, seed, octaves=2, side=1):
        return kit.n3(P * np.array([1, 1, 0.0]) + np.array([self.seed * 0.37, 0.0, 3.7 * side]), cell, seed, octaves)

    def wear(self, P, side):
        """How ready the paint is to fall off, place by place."""
        x, y = P[..., 0], P[..., 1]
        f = 0.60 * self.n(P, (0.62, 0.95, 1), 11, 3, side) + 0.20 * self.n(P, (0.09, 0.22, 1), 12, 2, side) + 0.10 * self.n(P, (0.035, 0.05, 1), 13, 1, side)
        f = f + 0.22 * ss(1.25, 0.0, y + 0.8 * (self.n(P, (0.3, 9, 1), 14, 2, side) - 0.5))                      # wet feet
        f = f + 0.10 * ss(0.5, 0.0, self.high - y) + 0.10 * ss(0.10, 0.0, self.half - np.abs(x))
        f = f + (0.24 if side > 0 else 0.12) * ss(0.42, 0.06, np.hypot(x - self.hand[0], (y - self.hand[1]) * 0.6))
        for bx, by, _ in self.bolts:
            f = f + 0.10 * ss(0.14, 0.02, np.hypot(x - bx, y - by))
        return f


def rusty(c, n, deep=0.0):
    """Old rust is not one brown: clouds of it, long drips, black scale."""
    t = 0.52 - deep + 1.05 * (n((0.45, 0.8, 1), 21, 3) - 0.5) + 0.40 * (n((0.05, 0.55, 1), 22, 2) - 0.5) + 0.28 * (n((0.05, 0.06, 1), 23, 2) - 0.5) + 0.20 * (c.fine - 0.5)
    rgb = ramp(t, ["COAL", "SOOT", "BRICK_SOOT", "RUST", "RUST", "OXIDE_RED"])
    scale = n((0.16, 0.30, 1), 24, 3)
    rgb = mix(rgb, "SOOT", (scale > 0.63) * 0.62)
    return mix(rgb, "VARNISH", ((scale < 0.27) & (c.fine > 0.3)) * 0.45)


def leaf(c, s, side, tag):
    look, P = s.look, c.P
    x, y = P[..., 0], P[..., 1]
    n = lambda cell, seed, octaves=2: s.n(P, cell, seed, octaves, side)
    out = side > 0
    frame = tag == "frame"
    rust = rusty(c, n, 0.10 if frame else 0.0)
    # the paint left: dull green, chalky and washed out in streaks where the sun and rain had it, brushed on in strokes
    t = 0.38 + 0.30 * look["fade"] * out + 0.75 * (n((0.8, 1.4, 1), 31, 3) - 0.5) + 0.35 * (n((0.05, 1.1, 1), 32, 2) - 0.5) + 0.14 * (c.fine - 0.5)
    skin = ramp(t, ["GRASS_DARK", "OIL_GREEN_DARK", "GAS_BOTTLE_GREEN", "LOCO_GREEN", "GAS_BOTTLE_GREEN", "TILE_GREEN_GREY"])
    skin = mix(skin, "CINDER", (n((0.5, 0.35, 1), 30, 3) > 0.50) * 0.22)
    grime = n((0.10, 1.5, 1), 33, 3) + 0.25 * (n((0.9, 0.7, 1), 34, 2) - 0.5)
    skin = mix(skin, "TAR", ((grime > 0.56) * 0.34 + (grime > 0.68) * 0.28) * (1.0 if out else 0.7))
    f = s.wear(P, side) + (0.07 if frame else 0.0)
    if tag == "sheet":                                             # the ribs' edges are bare first
        crest = ss(0.012, 0.0, np.abs(np.abs(P[..., 2]) - 0.030)) * (np.abs(c.N[..., 2]) > 0.9)
        brow = np.zeros(x.shape)
        brow[:, 2:-2] = np.abs(crest[:, 4:] - crest[:, :-4])
        f = f + 0.07 * (brow > 0.5)
    a, b = s.limit[side]
    bare = (f > a).astype(float)
    primer = (f > b) & (f <= a) & (n((0.05, 0.08, 1), 35, 2) > 0.42)
    down = np.abs(c.N[..., 1]).mean() < 0.5
    if down and c.h > 0.3:
        run = runs(bare, (0.30 if out else 0.12) * c.dens * kit.SS, 0.93 + 0.07 * n((0.022, 9, 1), 36, 1))
        run = run * (n((0.03, 1.2, 1), 37, 2) > 0.44) + 0.12 * (c.fine - 0.5)
        skin = mix(skin, ramp(c.fine, ["RUST", "OXIDE_RED"]), (run > 0.22) * 0.42 + (run > 0.55) * 0.3)
    skin = mix(skin, ramp(c.fine, ["BRICK_DARK", "OXIDE_RED"]), primer * 0.85)
    rgb = mix(rust, skin, 1 - bare)
    if down and c.h > 0.1:                                         # the torn edge of the paint: a shadow below it, a pale curl above
        rim = np.clip(bare - np.roll(bare, 2, 0), 0, 1)
        rgb = mix(rgb, "SOOT", rim * 0.65)
        curl = np.clip(bare - np.roll(bare, -2, 0), 0, 1) * (n((0.08, 0.08, 1), 38, 1) > 0.5)
        rgb = mix(rgb, "TILE_GREEN_GREY", np.roll(curl, 2, 0) * (1 - bare) * 0.28)
    if tag == "sheet":
        rib = np.abs(c.N[..., 0]) > 0.3
        rgb = mix(rgb, "TAR", rib * (0.34 + 0.2 * (n((0.1, 0.4, 1), 39) > 0.55)))
        low = (np.abs(c.N[..., 0]) < 0.3) & ((np.abs(P[..., 2]) < 0.012) == out)                 # dirt lies in the grooves, beside the rib
        near = np.zeros(x.shape)
        for k in (2, 3, 4):
            near[:, k:] = np.maximum(near[:, k:], rib[:, :-k])
            near[:, :-k] = np.maximum(near[:, :-k], rib[:, k:])
        rgb = mix(rgb, "SOOT", near * low * (n((0.04, 0.35, 1), 40, 2) > 0.38) * 0.5)
    # water off the straps and bolts
    if out:
        for i, (bx, by, far) in enumerate(s.bolts):
            d = by - 0.03 - y
            w = 0.014 + 0.012 * n((9, 0.18, 1), 41 + i, 2)
            tear = (d > 0) & (d < far) & (np.abs(x - bx - 0.012 * np.sin(y * 7 + i)) < w * (1.15 - d / far))
            rgb = mix(rgb, ramp(c.fine, ["RUST", "OXIDE_RED", "RUST_BRIGHT"]), tear * 0.72)
        for i, (sy, long, _) in enumerate(look["straps"]):
            d = sy - 0.04 - y
            under = (np.abs(x) > s.half - long) & (x * s.hinge > 0) & (d > 0) & (d < 0.06 + 1.0 * np.clip(n((0.05, 9, 1), 51 + i, 2) - 0.5, 0, 1))
            rgb = mix(rgb, "RUST", under * 0.6)
    # hands: black grease round the handle and the lock, metal rubbed through in the middle
    hx, hy = s.hand
    reach = np.hypot(x - hx, (y - hy) * 0.62) + 0.16 * (n((0.10, 0.12, 1), 61, 3) - 0.5)
    rgb = mix(rgb, "TAR", ((reach < 0.20) * 0.36 + (reach < 0.12) * 0.3) * look["grease"])
    rgb = mix(rgb, "LEAD_GREY", (reach < 0.075) * (c.fine > 0.55) * 0.35)
    if tag == "sheet" and look.get("scrapes") and out:             # carts and barrows
        r = np.random.default_rng(s.seed + 5)
        for _ in range(look["scrapes"]):
            x0, y0, long, lean = r.uniform(-0.7, 0.4), r.uniform(0.55, 1.35), r.uniform(0.15, 0.7), r.uniform(-0.12, 0.12)
            cut = (np.abs(y - y0 - lean * (x - x0)) < 0.009) & (x > x0) & (x < x0 + long) & (np.abs(c.N[..., 0]) < 0.3) & (np.abs(P[..., 2]) > 0.012)
            rgb = mix(rgb, ramp(c.fine, ["RUST", "CINDER"]), cut * 0.7)
    if not out:                                                    # inside: soot and dust of the workshop in place of rain
        film = n((1.1, 1.6, 1), 71, 3)
        rgb = mix(rgb, "SOOT", ((film > 0.45) * 0.24 + (film > 0.62) * 0.26))
    # the ground: splashed mud, damp eating upwards in tongues, a little moss
    wet = y - 0.75 * n((0.16, 9, 1), 81, 3) - 0.25 * (n((0.07, 0.12, 1), 82, 2) - 0.5)
    rgb = mix(rgb, ramp(c.fine, ["MUD", "SOOT", "TAR"]), (wet < 0.14) * 0.34 + (wet < -0.08) * 0.34)
    rgb = mix(rgb, ramp(c.fine, ["DIRT", "CINDER"]), ((y < 0.55) & (n((0.035, 0.04, 1), 83, 1) > 0.60 + 0.5 * y)) * 0.55)
    if out:
        rgb = mix(rgb, ramp(0.2 + 0.6 * c.fine, ["GRASS_DARK", "MOSS", "MOSS_LIGHT"]), ((y < 0.30) & (n((0.11, 0.10, 1), 84, 3) > 0.60) & (c.fine > 0.25)) * 0.6)
    if frame:                                                      # angle iron, darker than the sheet, its edges knocked bare
        rgb = mix(rgb, "TAR", np.full(x.shape, 0.48))
        rgb = mix(rgb, ramp(c.fine, ["RUST_BRIGHT", "LEAD_GREY"]), (c.edge < 0.010) * (n((0.07, 0.10, 1), 85, 2) > 0.60) * 0.5)
    return rgb


def strap(c, s):
    """Forged iron that never held its paint, bolts through it: a pale top, a dark foot."""
    x, y = c.P[..., 0], c.P[..., 1]
    n = lambda cell, seed, octaves=2: s.n(c.P, cell, seed, octaves, 1)
    rgb = mix(rusty(c, n, 0.16), "TAR", np.full(x.shape, 0.42))
    rgb = mix(rgb, "LOCO_GREEN", (n((0.07, 0.05, 1), 91, 2) > 0.60 + 0.3 * s.look["rust"][0]) * 0.7)
    rgb = mix(rgb, "RUST_BRIGHT", (c.edge < 0.010) * (c.fine > 0.35) * 0.35)
    if c.N[..., 2].mean() > 0.9:
        for bx, by, _ in s.bolts:
            d = np.hypot(x - bx, y - by)
            rgb = mix(rgb, "COAL", (np.hypot(x - bx, y - by + 0.006) < 0.023) * 0.7)
            rgb = mix(rgb, ramp(c.fine, ["RUST_BRIGHT", "LEAD_GREY"]), (d < 0.016) * 0.75)
    return rgb


def iron(c, s, rubbed):
    n = lambda cell, seed, octaves=2: s.n(c.P, cell, seed, octaves, 1)
    rgb = rusty(c, n, 0.12)
    worn = ss(0.016, 0.0, c.edge) * 0.6 + 0.7 * n((0.03, 0.06, 1), 95, 2)
    return mix(rgb, ramp(c.fine, ["CINDER", "LEAD_GREY"]), (worn > 0.64 - 0.06 * rubbed) * (0.35 + 0.2 * rubbed))


def patch(c, s):
    """Another sheet, welded on later: never painted, a lumpy black seam round it."""
    n = lambda cell, seed, octaves=2: s.n(c.P, cell, seed, octaves, 1)
    rgb = rusty(c, n, -0.02)
    rgb = mix(rgb, ramp(c.fine, ["CINDER", "LEAD_GREY"]), (n((0.22, 0.16, 1), 97, 3) > 0.56) * 0.5)
    return mix(rgb, "COAL", (c.edge < 0.013 + 0.014 * n((0.03, 0.03, 1), 98, 1)) * 0.65)


def gates(c, tag, spot, **_):
    if tag in ("sheet", "frame"):
        side = 1 if c.face == "out" else -1 if c.face == "in" else -1 if c.N[..., 2].mean() < -0.5 else 1
        return leaf(c, spot, side, tag)
    return {"strap": lambda: strap(c, spot), "handle": lambda: iron(c, spot, 1), "plate": lambda: iron(c, spot, 0), "patch": lambda: patch(c, spot)}[tag]()
