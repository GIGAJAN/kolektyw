"""The leaves of the bogie hall's three gates in depot 6 (#1177), baked by bake_depot_props.py:

  python godot/tools/bake_depot_props.py - works_gates

Ribbed steel sheet in a frame of angle iron, a middle rail, strap hinges, a handle and a lock; numbers and which leaf goes where:
data/depot6/works_gates.json. Look only: the collider stays the plain box. A piece is modelled round the middle of that box: x along the
leaf (-x = the lower coordinate of a shut leaf seen from outside), y up from the box's foot, +z = the outside. It ends where the box ends;
its faces stand out of the box no more than 0.03 m, hinges, handle and lock 0.07 m (checked below and in depot6_works_test.gd).
Paint: depot_works_gates_paint.py.
"""
import json, os
import numpy as np
from cellar_props_kit import A, Chart, MATS, unit
import depot_works_gates_paint as paint

MATS["gates"] = paint.gates
HERE = os.path.dirname(os.path.abspath(__file__))
DENS = 64 / 73.0                                                   # as the wall they hang in
EDGE, RAIL, CREST = 0.042, 0.040, 0.030                            # how far stiles, rails and ribs stand out of the middle
STILE, MID = 0.075, 2.5                                            # width of a stile, height of the middle rail


def load():
    with open(os.path.join(HERE, "..", "data", "depot6", "works_gates.json"), encoding="utf8") as f:
        return json.load(f)


class Leaf:
    def __init__(self, S, name, look, size, ribs):
        self.S, self.o, self.W, self.H, self.ribs = S, look, size[0] / 2, size[1], ribs
        self.h = -1 if name.endswith("s") else 1                   # the side its hinges are on
        self.spot = paint.Spot(look, self.h, self.W, self.H)
        S.piece(name)
        self.sheet(1)
        self.sheet(-1)
        self.frame()
        self.straps()
        self.fittings()

    def part(self, tag, dens=1.0):
        return dict(spot=self.spot, tag=tag, dens=DENS * dens, dirt=0.0, dust=0.0, damp=0.0)

    def box(self, x0, x1, y0, y1, z0, z1, tag, skip="", rot=0.0, dens=1.0):
        """Rot = degrees round its own middle, in the plane of the leaf."""
        return self.S.box(((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), (x1 - x0, y1 - y0, z1 - z0), "gates", rot=(0, 0, rot), skip=skip, **self.part(tag, dens))

    def profile(self):
        """Strips of the sheet across, each [x0, z0, x1, z1]: flat, up, rib, down."""
        a, pitch = -self.W + 0.05, (2 * self.W - 0.1) / self.ribs
        flat, slope = pitch * 0.42, 0.028
        pts = [(a, 0.0)]
        for i in range(self.ribs):
            x = a + i * pitch + flat / 2
            pts += [(x, 0.0), (x + slope, CREST), (x + pitch - flat - slope, CREST), (x + pitch - flat, 0.0)]
        pts.append((-a, 0.0))
        return [(*p, *q) for p, q in zip(pts, pts[1:])]

    def sheet(self, side):
        """One picture for the whole sheet, hard edges between its strips. A dent needs two more rows of corners (outside only)."""
        dent = self.o.get("dent") if side > 0 else None
        ys = [self.H - 0.05] + ([dent[1] + dent[2], dent[1]] if dent else []) + [0.05]
        push = lambda x, y: dent[3] * max(0.0, 1 - ((x - dent[0]) / 0.75) ** 2) * (abs(y - dent[1]) < 0.01) if dent else 0.0
        strips = self.profile()
        if side < 0:
            strips = [(c, d, a, b) for a, b, c, d in strips[::-1]]
        us, u, cols = [], 0.0, []
        for x0, z0, x1, z1 in strips:
            cols += [(x0, z0), (x1, z1)]
            us += [u, u + np.hypot(x1 - x0, z1 - z0)]
            u = us[-1]
        pts = np.array([[(x, y, z - push(x, y)) for x, z in cols] for y in ys], float)
        nrm = np.zeros_like(pts)
        for i, y in enumerate(ys):
            a, b = pts[max(i - 1, 0)], pts[min(i + 1, len(ys) - 1)]
            for k, (x0, z0, x1, z1) in enumerate(strips):
                n = unit(A(-(z1 - z0) / (x1 - x0), 0, 1))
                for q in (2 * k, 2 * k + 1):
                    nrm[i, q] = unit(n + A(0, -(b[q][2] - a[q][2]) / (b[q][1] - a[q][1]), 0)) * side
        o = self.part("sheet")
        self.S.charts.append(Chart(pts, nrm, np.array(us), np.array([ys[0] - y for y in ys]), self.S._part("gates", o), "", "v"))
        self.S.charts[-1].face = "out" if side > 0 else "in"

    def frame(self):
        W, H, e = self.W, self.H, self.o.get("edges", "")
        for s in (-1, 1):                                          # the stiles; their outer edges only where they are ever seen
            x0, x1 = sorted((s * W, s * (W - STILE)))
            self.box(x0, x1, 0.0, H, -EDGE, EDGE, "frame", skip=("" if e == "open" else "+y") + ("" if e else "-y" + ("-x" if s < 0 else "+x")))
        a, b = -W + STILE, W - STILE
        self.box(a, b, H - 0.09, H, -RAIL, RAIL, "frame", skip="-x+x" + ("" if e == "open" else "+y"))
        self.box(a, b, 0.0, 0.11, -RAIL, RAIL, "frame", skip="-x+x" + ("" if e else "-y"))
        self.box(a, b, MID - 0.045, MID + 0.045, -RAIL, RAIL, "frame", skip="-x+x")
        for k, (y0, y1) in zip(self.o["brace"], ((0.11, MID - 0.045), (MID + 0.045, H - 0.09))):
            if k:                                                  # a slanting flat bar inside, its ends under the frame
                long, rise = np.hypot(b - a, y1 - y0) - 0.02, np.degrees(np.arctan2(y1 - y0, b - a))
                self.box(-long / 2, long / 2, (y0 + y1) / 2 - 0.028, (y0 + y1) / 2 + 0.028, -0.034, -0.012, "frame", skip="+z-x+x", rot=rise * k * self.h)

    def straps(self):
        """Tapering straps from the jamb, each with a knuckle."""
        for y, long, lean in self.o["straps"]:
            x0, x1 = self.h * (self.W - 0.004), self.h * (self.W - long)
            r, z0, z1 = np.tan(np.radians(lean)) * (x1 - x0), 0.028, 0.054
            top = [(x0, y + 0.045), (x1, y + r + 0.026)]
            low = [(x0, y - 0.045), (x1, y + r - 0.026)]
            if self.h > 0:
                top, low = top[::-1], low[::-1]
            q = lambda p, z: A(p[0], p[1], z)
            o = self.part("strap")
            part = self.S._part("gates", o)
            self.S.quad(q(top[0], z1), q(top[1], z1), q(low[1], z1), q(low[0], z1), "gates", part=part)
            self.S.quad(q(top[0], z0), q(top[1], z0), q(top[1], z1), q(top[0], z1), "gates", part=part)
            self.S.quad(q(low[0], z1), q(low[1], z1), q(low[1], z0), q(low[0], z0), "gates", part=part)
            i = 0 if self.h > 0 else 1
            e = [A(x1, y + r + 0.026, z1), A(x1, y + r + 0.026, z0), A(x1, y + r - 0.026, z0), A(x1, y + r - 0.026, z1)]
            self.S.quad(*(e if i else [e[1], e[0], e[3], e[2]]), "gates", part=part)
            self.S.solids.append((A((x0 + x1) / 2, y + r / 2, 0.041), np.eye(3), A(abs(x1 - x0) / 2, 0.035, 0.013), self.S.name))
            x = self.h * (self.W - 0.03)                           # the knuckle stands on its edge: two faces and the foot
            k = [A(x - 0.028, 0, 0.05), A(x, 0, 0.078), A(x + 0.028, 0, 0.05)]
            up = A(0, 1, 0)
            lo, hi = up * (y - 0.085), up * (y + 0.085)
            for p, s in zip(k, k[1:]):
                self.S.quad(p + hi, s + hi, s + lo, p + lo, "gates", part=part)
            self.S.quad(k[0] + lo, k[1] + lo, k[2] + lo, A(x, y - 0.085, 0.045), "gates", part=part)

    def fittings(self):
        o, m = self.o, -self.h                                     # m = towards where the two leaves meet
        at = lambda a, b: sorted((m * (self.W - a), m * (self.W - b)))
        if o.get("handle"):
            y, lean = o["handle"]
            x0, x1 = at(0.185, 0.155)
            self.box(x0, x1, y - 0.16, y + 0.16, 0.074, 0.096, "handle", skip="-z", rot=lean, dens=1.4)
            for s in (-1, 1):
                d = -np.sin(np.radians(lean)) * s * 0.14
                self.box(x0 + d, x1 + d, y + s * 0.14 - 0.016, y + s * 0.14 + 0.016, 0.02, 0.074, "handle", skip="+z-z", dens=1.4)
        lock, y = o["lock"] or ["", 0.0]
        if lock in ("bolt", "torn"):                          # a plate on the stile and, unless torn off, the bolt and its guide
            self.box(*at(0.012, 0.30), y - 0.06, y + 0.06, 0.030, 0.046, "plate", skip="-z", rot=0.0 if lock == "bolt" else 9.0)
        if lock == "bolt":
            self.box(*at(0.002, 0.36), y - 0.015, y + 0.015, 0.046, 0.070, "handle", skip="-z" + ("+x" if m > 0 else "-x"), dens=1.2)
            self.box(*at(0.20, 0.235), y - 0.035, y + 0.035, 0.046, 0.082, "plate", skip="-z")
        if lock == "staple":                                  # the eye the other leaf's bolt goes into
            self.box(*at(0.012, 0.10), y - 0.05, y + 0.05, 0.030, 0.084, "plate", skip="-z" + ("+x" if m > 0 else "-x"))
        if o.get("patch"):
            x, y, w, h, lean = o["patch"]
            self.box(x - w / 2, x + w / 2, y - h / 2, y + h / 2, 0.026, 0.036, "patch", skip="-z", rot=lean)


def gates(S):
    for of in load().values():
        if isinstance(of, dict):
            for name, look in of["look"].items():
                first = len(S.charts)
                Leaf(S, name, look, of["size"], of["ribs"])
                for c in S.charts[first:]:                         # the limits of the brief, before anything is painted
                    p = c.pts.reshape(-1, 3)
                    lim = 0.1001 if c.part["o"]["tag"] in ("strap", "handle", "plate") else 0.0701
                    assert (np.abs(p[:, 0]) < of["size"][0] / 2 + 1e-3).all() and p[:, 1].min() > -1e-3 and p[:, 1].max() < of["size"][1] + 1e-3 and (np.abs(p[:, 2]) < lim).all(), (name, c.part["o"]["tag"], p.min(0), p.max(0))
