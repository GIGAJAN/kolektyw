"""The aerial and the two loudspeaker horns on the roof of the dispatcher's house of depot 6 (#1273), baked by bake_depot_props.py:

  python godot/tools/bake_depot_props.py - works_dyspoz_mast

Where they stand and how high: data/depot6/works.json "mast"; the rest: works_garage.json "roofs" "dyspoz" "mast". Look only, they have no colliders.
One mast of three steel tubes, each thinner, four cross bars none of them quite level, three guy wires tied down to the roof, the feeder clipped
to it. Frame: as the roofs' (depot_works_roofs_shapes.py), from the foot of the mast.
"""
import numpy as np
from cellar_props_kit import mix, ramp, unit
from depot_canteen_shapes import A, UP
import depot_works_garage_paint as paint
import depot_works_garage_shapes as garage
import depot_works_roofs_shapes as roofs


def steel(c, **_):
    """Once grey paint, now mostly the dull brown of the gates, soot on top."""
    n = lambda cell, seed, octaves=2: c.n(cell, seed, octaves)
    skin = ramp(0.45 + 0.9 * (n((0.2, 0.5, 0.2), 71, 2) - 0.5) + 0.2 * (c.fine - 0.5), ["STEEL_DARK", "CINDER", "LEAD_GREY"])
    return mix(paint.rusty(c, n, 0.06), skin, (n((0.10, 0.35, 0.10), 72, 3) > 0.53) * 0.85)


def horn(c, inside=False, **_):
    """Grey enamel gone chalky, rust eating in from the rim, dirt run down; inside it is dark."""
    n = lambda cell, seed, octaves=2: c.n(cell, seed, octaves)
    rgb = ramp(0.5 + 0.8 * (n((0.16, 0.10, 0.16), 81, 3) - 0.5) + 0.2 * (c.fine - 0.5), ["CONCRETE_DARK", "LEAD_GREY", "FENCE_GREY", "WHITEWASH_DARK"])
    rgb = mix(rgb, paint.rusty(c, n), (n((0.09, 0.09, 0.09), 82, 3) > 0.55) * 0.9)
    rgb = mix(rgb, "SOOT", (n((0.04, 0.30, 0.04), 83, 2) > 0.58) * 0.45)
    return mix(rgb, "COAL", np.full(c.u.shape, 0.5)) if inside else rgb


roofs.paint.TAGS.update(mast_steel=steel, mast_horn=horn)
LENGTHS = ((0.0, 0.056), (3.2, 0.056), (3.2, 0.042), (6.3, 0.042), (6.3, 0.026))      # height over the roof, radius; the last tube goes up to the top
FLARE = ((0.0, 0.05), (0.35, 0.075), (0.65, 0.125), (0.86, 0.19), (1.0, 0.25))      # along a horn, its radius
SIDES = 10


class Mast(garage.Roof):
    def make(self):
        d, of, t = self.d["mast"], self.b["mast"], float(roofs.load("works")["roofT"])
        x, z = of["at"]
        self.open("mast", roofs.Place("N", 0.0, 0.0, foot=0.0, top=float(of["h"]) + 1))
        self.r = np.random.default_rng(d["seed"])
        self.y0 = self.b["h"] + t
        self.p = lambda mx, h, mz: A(mx - x, h, mz - z)
        self.aerial(d, x, z, float(of["h"]))
        self.horns(d, *of["horns"])

    def foot(self, x, z, w):
        self.turned(self.p(x, self.y0 + 0.03, z), A(1, 0, 0), UP, A(0, 0, 1), (w, 0.02, w), "mast_steel", "b")

    def aerial(self, d, x, z, top):
        r, y0, p = self.r, self.y0, self.p
        line = [(y0 + h, q) for h, q in LENGTHS] + [(top, 0.02)]
        self.tube([p(x, h, z) for h, _ in line], [q for _, q in line], 6, "mast_steel")
        self.foot(x, z, 0.16)
        for h in (LENGTHS[1][0], LENGTHS[3][0], d["guy_at"] - y0):                     # sleeves where the tubes meet, the ring of the guys
            self.tube([p(x, y0 + h - 0.07, z), p(x, y0 + h + 0.07, z)], 0.07, 6, "mast_steel")
        for down, half, tilt, turn in d["bars"]:
            a, e = np.radians(tilt), np.radians(turn)
            way, mid = A(np.cos(a) * np.cos(e), np.sin(a), np.cos(a) * np.sin(e)), p(x, top - down, z + 0.03)
            bent = UP * r.uniform(-0.09, 0.03)                                          # one end has met a crow or the ice
            self.tube([mid - way * half * r.uniform(0.92, 1.0), mid + way * half * 0.55, mid + way * half + bent], 0.013, 4, "mast_steel")
            self.turned(mid - A(0, 0, 0.02), way, UP, A(0, 0, 1), (0.05, 0.035, 0.03), "mast_steel")
        for gx, gz in d["guys"]:
            a, b = p(x, d["guy_at"], z), p(gx, y0 + 0.06, gz)
            at = lambda k, sag=0.10: a + (b - a) * k - UP * sag * 4 * k * (1 - k)
            a = a + unit((b - a) * A(1, 0, 1)) * 0.06
            self.tube([at(k) for k in (0, 0.33, 0.67, 1)], 0.010, 3, "mast_steel", dens=24, caps=False)
            self.tube([at(0.955), at(0.985)], 0.022, 4, "mast_steel")                    # its turnbuckle
            self.foot(gx, gz, 0.07)
        hs = np.linspace(y0 + 0.05, top - 0.8, 9)
        off = [0.075 + (0.03 if i % 2 else 0.0) * r.random() for i in range(len(hs))]
        line = [p(x + o * 0.5 - 0.006 * i, h, z - o + 0.004 * i) for i, (h, o) in enumerate(zip(hs, off))]
        self.tube([line[0] + A(0.5, -0.02, -0.35), line[0] + A(0.2, -0.02, -0.1)] + line, 0.011, 3, "flue", dens=24, caps=False)

    def horns(self, d, x, z):
        y0, p = self.y0, self.p
        self.foot(x, z, 0.12)
        self.tube([p(x, y0 + 0.02, z), p(x, y0 + 1.4, z)], 0.034, 6, "mast_steel")
        for k, (sx, sz) in enumerate(((0.33, -0.12), (0.1, -0.38))):                     # two struts against the wind
            self.tube([p(x, y0 + 0.75, z), p(x + sx, y0 + 0.03, z + sz)], 0.014, 4, "mast_steel")
        self.turned(p(x + 0.05, y0 + 0.55, z - 0.05), A(1, 0, 0), UP, A(0, 0, 1), (0.05, 0.09, 0.05), "mast_horn")      # where the cables meet
        for k, (turn, down, long) in enumerate(d["horns"]):
            a, e = np.radians(turn), np.radians(down)
            way = A(np.sin(a) * np.cos(e), -np.sin(e), np.cos(a) * np.cos(e))
            c = p(x, y0 + 1.24 - 0.10 * k, z) + way * 0.16
            side = unit(np.cross(UP, way))
            up = np.cross(way, side)
            self.tube([c - way * 0.11, c - way * 0.10, c + way * 0.02], [0.045, 0.072, 0.072], 8, "mast_horn")             # the driver behind
            self.turned(c - way * 0.08 - up * 0.02, side, up, way, (0.022, 0.05, 0.085), "mast_steel")
            self.tube([c + way * long * s for s, _ in FLARE], [q for _, q in FLARE], SIDES, "mast_horn", caps=False)
            self.tube([c + way * long * 0.985, c + way * (long + 0.012)], 0.262, SIDES, "mast_steel", caps=False)          # rolled rim
            on = lambda s, q, i: c + way * long * s + (side * np.cos(2 * np.pi * i / SIDES) + up * np.sin(2 * np.pi * i / SIDES)) * q
            rings = ((1.02, 0.262), (0.985, 0.235), (0.62, 0.105), (0.30, 0.06))
            for (s, q), (s1, q1) in zip(rings, rings[1:]):
                for i in range(SIDES):
                    f = (way * 0.7 - (on(s, q, i + 0.5) - c - way * long * s) / q)
                    self.quad(on(s, q, i), on(s, q, i + 1), on(s1, q1, i + 1), on(s1, q1, i), "mast_horn", 40, face=f, inside=True)
            self.tube([c + way * long * 0.3, c + way * long * 0.72, c + way * long * 0.8], [0.03, 0.055, 0.03], 8, "mast_horn")  # the inner cone


def mast(S):
    Mast(S, garage.HOUSE).build()
