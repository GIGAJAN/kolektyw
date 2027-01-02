"""The courtyard of depot 6's warehouse (works building `sklad2`, #1272), baked by bake_depot_props.py:

  python godot/tools/bake_depot_props.py - magazyn_yard

Ramp with a steel edge and steps, grated gate between brick pillars, hoist beam with its hook, tin canopy, the leaves of the hatches and of the
door on the ramp. Look only: each shape keeps inside the box that is its collider (test/depot6_magazyn_test.gd), only the canopy's rods and
small iron on the leaves stand out. Sizes: works.json; the look: magazyn_yard.json. Paint: depot_magazyn_yard_paint.py.

Frame of the pieces ramp, gate, hoist and canopy: x and z as on the map from the foot of the wall in the middle of the yard, y = metres above
the ground. A leaf has the frame of depot_works_gates_shapes.py, whose iron it shares.
"""
import json, os
import numpy as np
from cellar_props_kit import A, MATS
import depot_works_gates_shapes as G
import depot_magazyn_yard_paint as paint

MATS["mag_yard"], MATS["mag_leaf"] = paint.yard, paint.leaf
DATA = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "data", "depot6")
DENS = 64 / 73.0
FACE, SHEET, CREST = 0.030, 0.018, 0.022                           # a leaf: its frame, its boards, the ribs of a steel one (from the middle)


def load(name):
    with open(os.path.join(DATA, name + ".json"), encoding="utf8") as f:
        return json.load(f)


class Leaf(G.Leaf):
    def __init__(self, S, name, look):
        self.S, self.o, self.W, self.H, self.ribs = S, look, look["size"][0] / 2, look["size"][1], look.get("ribs", 0)
        self.h, self.mid = look["hinge"], look["size"][1] * 0.5
        self.spot = G.paint.Spot(look, self.h, self.W, self.H)
        first = len(S.charts)
        S.piece(name)
        for side in (1, -1):
            self.sheet(side) if self.ribs else self.boards(side)
        self.frame()
        self.straps()
        self.fittings()
        for c in S.charts[first:]:
            c.part["mat"] = "mag_leaf"

    def profile(self):
        """As the parent's, with lower ribs: they stay inside the collider."""
        a, pitch = -self.W + 0.05, (2 * self.W - 0.1) / self.ribs
        pts = [(a, 0.0)]
        for i in range(self.ribs):
            x = a + i * pitch + pitch * 0.21
            pts += [(x, 0.0), (x + 0.022, CREST), (x + pitch * 0.58 - 0.022, CREST), (x + pitch * 0.58, 0.0)]
        pts.append((-a, 0.0))
        return [(*p, *q) for p, q in zip(pts, pts[1:])]

    def boards(self, side):
        a, z = side * (self.W - 0.05), side * SHEET
        t, b = self.H - 0.05, 0.05
        self.S.quad(A(-a, t, z), A(a, t, z), A(a, b, z), A(-a, b, z), "gates", **self.part("sheet"))
        self.S.charts[-1].face = "out" if side > 0 else "in"

    def frame(self):
        W, H, M, e = self.W, self.H, self.mid, self.o.get("edges", "")
        for s in (-1, 1):
            x0, x1 = sorted((s * W, s * (W - 0.07)))
            self.box(x0, x1, 0.0, H, -FACE, FACE, "frame", skip=("" if e == "open" else "+y") + ("" if e else "-y" + ("-x" if s < 0 else "+x")))
        a, b = -W + 0.07, W - 0.07
        self.box(a, b, H - 0.08, H, -FACE, FACE, "frame", skip="-x+x" + ("" if e == "open" else "+y"))
        self.box(a, b, 0.0, 0.09, -FACE, FACE, "frame", skip="-x+x" + ("" if e else "-y"))
        self.box(a, b, M - 0.04, M + 0.04, -FACE, FACE, "frame", skip="-x+x")
        for y0, y1 in ((0.09, M - 0.04), (M + 0.04, H - 0.08)):    # slanting flat bars inside
            long, rise = np.hypot(b - a, y1 - y0) - 0.03, np.degrees(np.arctan2(y1 - y0, b - a))
            self.box(-long / 2, long / 2, (y0 + y1) / 2 - 0.026, (y0 + y1) / 2 + 0.026, -0.028, -0.010, "frame", skip="+z-x+x", rot=rise * self.o["brace"] * self.h)


class Yard:
    def __init__(self, S):
        self.S, self.o = S, load("magazyn_yard")
        b = next(b for b in load("works")["BUILDINGS"] if b["id"] == "sklad2")
        self.r = np.random.default_rng(self.o["seed"])
        q = b["ramp"]["rect"]
        self.x0, self.z0 = q[0], (q[2] + q[3]) / 2
        self.ramp(b["ramp"])
        self.gate(b["yardGate"])
        self.hoist(b["hoist"])
        self.canopy(b["canopies"][0])

    def part(self, tag, dens=1.0, **o):
        return dict(tag=tag, dens=DENS * dens, dirt=0.0, dust=0.0, damp=0.0, **o)

    def box(self, x0, x1, y0, y1, z0, z1, tag, skip="", rot=(0, 0, 0), dens=1.0, **o):
        return self.S.box(((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), (x1 - x0, y1 - y0, z1 - z0), "mag_yard", rot=rot, skip=skip, **self.part(tag, dens, **o))

    def quad(self, a, b, c, d, tag, **o):
        return self.S.quad(A(*a), A(*b), A(*c), A(*d), "mag_yard", **self.part(tag, **o))

    # ------------------------------------------------ the ramp

    def ramp(self, d):
        S, r = self.S, self.r
        S.piece("ramp")
        X, Y = d["rect"][1] - self.x0, d["y"]
        Z0, Z1 = d["rect"][2] - self.z0, d["rect"][3] - self.z0
        sx, zs = d["steps"]["rect"][1] - self.x0, d["steps"]["rect"][3] - self.z0          # the steps: how far out, where they end
        g0, g1 = self.o["ramp"]["gap"]
        top, lip, w = Y - 0.004, Y - 0.10, X - 0.10
        self.quad((0, top, Z0), (w, top, Z0), (w, top, Z1), (0, top, Z1), "deck", gap=(g0, g1))
        self.quad((X - 0.015, lip, Z1), (X - 0.015, lip, zs), (X - 0.015, 0, zs), (X - 0.015, 0, Z1), "front", gap=(g0, g1))
        cuts = [Z0] + self.o["ramp"]["joints"] + [Z1]
        lengths = []
        for a, b in zip(cuts, cuts[1:]):                           # lengths of angle iron; one piece is torn off
            lengths += [q for q in ((a, min(b, g0)), (max(a, g1), b)) if q[1] - q[0] > 0.1] if a < g1 and b > g0 else [(a, b)]
        for i, (a, b) in enumerate(lengths):
            end = 0.006
            self.box(w, X, lip, Y, a + (end if a > Z0 else 0), b - (end if b < Z1 else 0), "edge", skip="-x-y", dens=1.3)
        n = 6                                                      # there the concrete crumbled
        zz = np.linspace(g1, g0, n + 1)
        back = [(w, top, z) for z in zz]
        mid = [(w + r.uniform(0.01, 0.04), Y - r.uniform(0.03, 0.07), z) for z in zz]
        low = [(X - 0.015, lip, z) for z in zz]
        S.grid([back, mid, low], "mag_yard", **self.part("broken"))
        # the steps, their noses knocked off here and there
        n = 9
        t = (sx - X) / n
        tops = [Y * (i + 0.5) / n for i in range(n)]
        zz = np.linspace(zs, Z0, 5)
        for i, y in enumerate(tops):
            x = sx - i * t
            chip = np.where(r.random(5) < 0.45, r.uniform(0.3, 1.0, 5), 0.0)
            chip[0] *= 0.4
            nose = [(x - 0.035 * k, y - 0.030 * k, z) for k, z in zip(chip, zz)]
            S.grid([nose, [(x, tops[i - 1] if i else 0.0, z) for z in zz]], "mag_yard", **self.part("riser", step=(x, y)))
            S.grid([[(x - t, y, z) for z in zz], nose], "mag_yard", **self.part("tread", step=(x, y)))
            self.quad((x - t, y, zs), (x, y, zs), (x, 0, zs), (x - t, 0, zs), "side")
        self.quad((X - 0.002, lip, zs), (X - 0.002, lip, Z0), (X - 0.002, tops[-2], Z0), (X - 0.002, tops[-2], zs), "side")

    # ------------------------------------------------ the gate

    def gate(self, d):
        x, h = d["x"] - self.x0, d["h"]
        self.S.piece("gate")
        half = (d["gap"][1] - d["gap"][0]) / 2
        far = (d["z"][1] - d["z"][0]) / 2
        for s, k in ((-1, "s"), (1, "n")):
            z0, z1 = sorted((s * half, s * (half + 0.3)))
            self.box(x - 0.338, x - 0.062, 0.0, h + 0.10, z0 + 0.012, z1 - 0.012, "pillar", skip="-y+y")
            self.box(x - 0.35, x - 0.05, h + 0.10, h + 0.2, z0, z1, "cap", skip="")
            a, b = sorted((s * (half + 0.3), s * far))
            self.grate("z", a, b, h, x - 0.2, "fix_" + k)
            self.grate("x", x - 0.35 - d["leaf"], x - 0.35, h, s * (half + 0.15), "leaf_" + k)

    def grate(self, axis, a0, a1, h, c, name):
        """Square bars between flat rails; a leaf also has a stout frame, a slanting brace and a lock plate."""
        o, leaf = self.o["gate"], name.startswith("leaf")
        gone, bent = o["gone"].get(name, []), dict(map(tuple, o["bent"].get(name, [])))

        def bar(p0, p1, y0, y1, t, skip, lean=0.0, tag="iron"):
            ends = "-x+x" if axis == "x" else "-z+z"
            skip = {"ends": ends, "": ""}.get(skip, skip)
            if axis == "x":
                self.box(p0, p1, y0, y1, c - t, c + t, tag, skip=skip, rot=(0, 0, lean), dens=1.15)
            else:
                self.box(c - t, c + t, y0, y1, p0, p1, tag, skip=skip, rot=(lean, 0, 0), dens=1.15)
        for y in (0.12, 1.24, h - 0.17):
            bar(a0, a1, y, y + 0.045, 0.021, "ends")
        edge = 0.045 if leaf else 0.0
        if leaf:
            for p in (a0, a1 - edge):
                bar(p, p + edge, 0.05, h - 0.02, 0.026, "-y")
            long, rise = np.hypot(a1 - a0 - 0.09, 1.07), np.degrees(np.arctan2(1.07, a1 - a0 - 0.09))
            m = (a0 + a1) / 2
            bar(m - long / 2, m + long / 2, 0.70 - 0.02, 0.70 + 0.02, 0.012, "ends", rise)
            bar(a0 + edge, a0 + 0.20, 1.02, 1.24, 0.028, "")       # the lock's box
        n = max(1, round((a1 - a0 - 2 * edge) / o["step"]))
        for i in range(1 if leaf else 0, n if leaf else n + 1):
            if i in gone:
                continue
            p = a0 + edge + 0.012 + (a1 - a0 - 2 * edge - 0.024) * i / n
            top = h - 0.002 - 0.03 * self.r.random()
            bar(p - 0.011, p + 0.011, 0.05, top - (0.01 if i in bent else 0.0), 0.011, "-y", bent.get(i, 0.0))

    # ------------------------------------------------ hoist and canopy

    def hoist(self, d):
        S, z, y = self.S, d["z"] - self.z0, d["y"]
        S.piece("hoist")
        out = d["out"]
        for y0, y1, w in ((y, y + 0.028, 0.1), (y + 0.212, y + 0.24, 0.1)):
            self.box(0, out, y0, y1, z - w, z + w, "beam", skip="-x")
        self.box(0, out - 0.01, y + 0.028, y + 0.212, z - 0.014, z + 0.014, "beam", skip="-x-y+y")
        x = out - 0.25
        for s in (-1, 1):                                          # the trolley's cheeks with a wheel on the lower flange
            self.box(x - 0.09, x + 0.09, y + 0.03, y + 0.14, z + s * 0.055 - 0.02, z + s * 0.055 + 0.02, "forged", skip="-y", dens=1.3)
        self.box(x - 0.05, x + 0.05, y - 0.07, y, z - 0.05, z + 0.05, "forged", skip="+y", dens=1.3)
        n, top, low = 9, y - 0.06, y - 0.90
        long = (top - low) / n
        for i in range(n):                                         # links, each turned a quarter from the last
            m = top - long * (i + 0.5)
            a, b = (0.032, 0.010) if i % 2 else (0.010, 0.032)
            self.box(x - a, x + a, m - long * 0.60, m + long * 0.60, z - b, z + b, "forged", skip="-y+y", dens=1.3)
        self.box(x - 0.05, x + 0.05, low - 0.07, low + 0.01, z - 0.045, z + 0.045, "forged", dens=1.3)
        bow = [(x + 0.0, low - 0.06, z)] + [(x + 0.074 * np.sin(t), low - 0.158 - 0.074 * np.cos(t) * 1.0, z) for t in np.radians([150, 100, 50, 0, -50, -95])]
        S.tube(bow, [0.017, 0.016, 0.017, 0.018, 0.018, 0.016, 0.006], 5, "mag_yard", caps=False, **self.part("forged", 1.4))

    def canopy(self, d):
        S, r = self.S, self.r
        S.piece("canopy")
        z0, z1, y, out = d["a"][0] - self.z0, d["a"][1] - self.z0, d["y"], d["out"]
        n = 2 * round((z1 - z0) / self.o["canopy"]["pitch"])
        zz = np.linspace(z0 + 0.004, z1 - 0.004, n + 1)
        wave = np.where(np.arange(n + 1) % 2, 0.011, -0.011)
        sag = self.o["canopy"]["sag"]
        rows = [(0.0, y + 0.122, 0.0), (out * 0.52, y + 0.088 - sag, 0.3), (out - 0.004, y + 0.046, 1.0)]
        slack = 0.010 * np.cumsum(r.uniform(-1, 1, n + 1))
        slack = np.clip(slack - np.linspace(slack[0], slack[-1], n + 1), -0.012, 0.030)
        slack[-3:] += [0.01, 0.02, 0.03]                           # one corner the wind has got under
        pts = np.array([[(x, h + w + k * s, z) for z, w, s in zip(zz, wave, slack)] for x, h, k in rows])
        for side, q in ((1, pts[:, ::-1].transpose(1, 0, 2)), (-1, pts.transpose(1, 0, 2) - A(0, 0.004, 0))):
            S.grid(q, "mag_yard", **self.part("tin", under=side < 0))
        self.box(out - 0.10, out - 0.06, y + 0.002, y + 0.020, z0 + 0.02, z1 - 0.02, "iron", dens=1.2)
        for z in (z0 + 0.15, z1 - 0.15):                           # a bar under each side, a rod from its tip up to the wall, low enough under the sills
            long = np.hypot(out - 0.08, 0.06)
            self.S.box(((out - 0.08) / 2, y + 0.044, z), (long, 0.018, 0.036), "mag_yard", rot=(0, 0, -np.degrees(np.arcsin(0.06 / long))), skip="-x", **self.part("iron", 1.2))
            S.tube([(out - 0.09, y + 0.03, z), (0.07, y + 1.22, z)], 0.013, 4, "mag_yard", caps=False, **self.part("iron", 1.4))
            self.box(0.0, 0.085, y + 1.14, y + 1.30, z - 0.05, z + 0.05, "iron", dens=1.2, skip="-x")


def yard(S):
    Yard(S)
    for name, look in load("magazyn_yard")["leaves"].items():
        first = len(S.charts)
        Leaf(S, name, look)
        p = np.concatenate([c.pts.reshape(-1, 3) for c in S.charts[first:]])
        assert abs(p[:, 0]).max() < look["size"][0] / 2 + 1e-3 and p[:, 1].min() > -1e-3 and p[:, 1].max() < look["size"][1] + 1e-3 and abs(p[:, 2]).max() < 0.1001, (name, p.min(0), p.max(0))
