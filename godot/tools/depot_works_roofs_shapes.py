"""The roofs of the boiler works, the power station and its control room, the bogie hall (#1177) and the tall chimney of depot 6 (#1175), baked by bake_depot_props.py:

  python godot/tools/bake_depot_props.py - roofs_chimney roofs_kotlarnia roofs_elektrownia roofs_nastElek roofs_halaWoz

Sizes come from data/depot6/works.json, the look from data/depot6/works_roofs.json (which explains every number). Look only: the colliders
are the old flat boxes and the straight cylinder. The game still draws a plain roof under each shape, so no gap here ever shows the sky.

As on the walls (depot_foundry_shapes.py, depot_works_shapes.py) large faces are flat pictures, painted laid out flat, and then given their
real triangles: here those are bent, round the chimney or along a sagging slope. Bricks are the walls' own. Frame of a piece: x and z as on
the map from the point in "shapes", y = metres above the ground. Paint: depot_works_roofs_paint.py.
"""
import json, os
import numpy as np
from cellar_props_kit import MATS, unit
from depot_canteen_shapes import A, UP, Side
import depot_works_roofs_paint as paint
from depot_foundry_paint import Place
from depot_foundry_shapes import COURSE, DENS
from depot_foundry_sides import Sides

MATS["roofs"] = paint.roofs
DATA = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "data", "depot6")
BASE = 20.0                                                        # a slope's picture hangs from here, clear of the ground


def load(name):
    with open(os.path.join(DATA, name + ".json"), encoding="utf8") as f:
        return json.load(f)


class Roofs(Sides):
    def __init__(self, S, part):
        self.d = load("works_roofs")[part]
        self.b = next(b for b in load("works")["BUILDINGS"] if b["id"] == ("elektrownia" if part == "chimney" else part))
        self.SEED = self.d["seed"]
        Sides.__init__(self, S)

    def part(self, tag, dens, **o):
        o["place"] = self.place
        return self.S._part("roofs", dict(dens=dens / 73.0, tag=tag, dirt=0.0, dust=0.0, damp=0.0, **o))

    def tube(self, path, r, n, tag, dens=40, **o):
        return self.S.tube(path, r, n, "roofs", solid=False, place=self.place, dens=dens / 73.0, tag=tag, dirt=0.0, dust=0.0, damp=0.0, **o)

    def open(self, piece, place, bricks=("BRICK", 0.3)):
        """A new piece; its origin's height is the one in "shapes"."""
        at = next(q for q in self.d["shapes"] if q[1] == piece)
        place.look, place.drift = {"bricks": bricks, "soot": 1.0, "damp": 1.0}, self.d["seed"] % 977
        place.words, place.cracks, place.repair = [], [], None
        self.begin(piece, place, 1.0, 0.0, float(at[3]))
        return at

    def turned(self, c, x, y, z, half, tag, skip="", dens=40, **o):
        """A box round c with its own axes x, y, z (unit vectors) and half sizes. skip as in bar()."""
        k = lambda a, b, e: c + x * a * half[0] + y * b * half[1] + z * e * half[2]
        for f, q in (("f", ((-1, 1, 1), (1, 1, 1), (1, -1, 1), (-1, -1, 1))), ("k", ((1, 1, -1), (-1, 1, -1), (-1, -1, -1), (1, -1, -1))), ("l", ((-1, 1, -1), (-1, 1, 1), (-1, -1, 1), (-1, -1, -1))),
                     ("r", ((1, 1, 1), (1, 1, -1), (1, -1, -1), (1, -1, 1))), ("t", ((-1, 1, -1), (1, 1, -1), (1, 1, 1), (-1, 1, 1))), ("b", ((-1, -1, 1), (1, -1, 1), (1, -1, -1), (-1, -1, -1)))):
            if f not in skip:
                n = {"f": z, "k": -z, "l": -x, "r": x, "t": y, "b": -y}[f]
                self.quad(*[k(*v) for v in q], tag, dens, face=n, **o)


# ---------------------------------------------------------------- the chimney

class Chimney(Roofs):
    def make(self):
        d, c = self.d, self.b["chimney"]
        self.h, self.r0, self.n = float(c["h"]), float(c["r"]), d["sides"]
        self.joints = [y for i, y in enumerate(d["hoops"]) if i != d["slipped"][0]]
        crown = d["crown"]
        split = min(self.joints, key=lambda y: abs(y - d["foot"]))
        ys = [0.0] + self.joints + [crown[0][0]]
        for piece, lo, hi in (("low", 0.0, split), ("high", split, self.h)):
            p = Place("N", 0.0, 0.0, foot=0.0, top=self.h)
            p.soot, p.outside = d["soot"], d["foot"]
            i, down, tilt, to = d["slipped"]
            p.mark = d["hoops"][i]
            p.hoops = d["hoops"]
            p.smoke, p.runs, p.rust = [], [], []
            self.open(piece, p, d["bricks"])
            for a, b in zip(ys, ys[1:]):
                if a >= lo - 1e-6 and b <= hi + 1e-6:
                    self.drum(a, b, self.radius(a), self.radius(b), "shaft")
            for k, y in enumerate(d["hoops"]):
                if lo - (piece == "high") * 1e-6 <= y < hi if piece == "high" else y < hi - 1e-6:
                    self.hoop(y - (down if k == i else 0.0), tilt if k == i else self.r.uniform(-0.5, 0.5), to, k)
            if piece == "high":
                self.crown(crown)
                self.rungs()

    def radius(self, y):
        return self.r0 + (self.d["rTop"] - self.r0) * y / self.h

    def way(self, t):
        """The direction at t radians: 0 = east, a quarter turn = south."""
        return A(np.cos(t), 0, -np.sin(t))

    def ring(self, r):
        """Length of a picture that goes round: whole bricks, or its two ends would not meet."""
        return max(1, round(2 * np.pi * r / 0.25)) * 0.25

    def turn(self, k):
        return np.radians(self.d["seam"]) + 2 * np.pi * k / self.n

    def drum(self, y0, y1, r0, r1, tag, tops=None, inward=False):
        """The skin of a round; tops = its own height for every side."""
        W, s = self.ring((r0 + r1) / 2), -1 if inward else 1

        def mesh(emit):
            for k in range(self.n):
                t, e = (self.turn(k), self.turn(k + 1)), y1 if tops is None else tops[k]
                q = []
                for a, y in ((0, y0), (1, y0), (1, e), (0, e)):
                    n = unit(self.way(t[a]) + UP * (r0 - r1) / (y1 - y0)) * s
                    q.append((self.way(t[a]) * (r0 + (r1 - r0) * (y - y0) / (y1 - y0)) + UP * y, n, ((k + a) * W / self.n, y)))
                emit(q[:3])
                emit([q[0], q[2], q[3]])
        self.face(self.F, (0.0, W, y0, y1), tag, mesh, dens=DENS if tag == "shaft" else 24)

    def flat(self, y, r0, r1, up, tag="shaft", tops=None):
        """A flat ring from r0 to the wider r1."""
        W = self.ring(r1)

        def mesh(emit):
            for k in range(self.n):
                e = y if tops is None else tops[k]
                q = [(self.way(self.turn(k + a)) * r + UP * e, UP * up, ((k + a) * W / self.n, y + r - r0)) for a, r in ((0, r0), (1, r0), (1, r1), (0, r1))]
                emit(q[:3])
                emit([q[0], q[2], q[3]])
        self.face(self.F, (0.0, W, y, y + r1 - r0), tag, mesh, lying=up)

    def hoop(self, y, tilt, to, k):
        h, out = self.d["hoop"]
        r, a = self.radius(y), np.radians(tilt)
        ax = unit(UP * np.cos(a) + self.way(np.radians(to)) * np.sin(a))
        prof = [(r - 0.02, -h / 2), (r + out, -h / 2), (r + out, h / 2)] + ([(r - 0.02, h / 2)] if abs(tilt) > 1 else [])      # nobody sees the top of the others
        self.tube([UP * y + ax * v for _, v in prof], [q for q, _ in prof], self.n, "hoop", caps=False)
        t = self.turn(0) + 2.4 * k                                 # where its two ends are bolted together
        n, x = self.way(t), self.way(t + np.pi / 2)
        lie = y - np.sin(a) * (n @ self.way(np.radians(to))) * r
        self.turned(n * (r + out + 0.03) + UP * lie, x, UP, n, (0.09, h / 2 + 0.015, 0.045), "hoop", "k")

    def crown(self, rings):
        base, before = self.radius(rings[0][0]), self.radius(rings[0][0])
        wall = self.d["wall"]
        for i, (y0, y1, out) in enumerate(rings):
            r = base + out
            if r > before:
                self.flat(y0, before, r, -1)
            else:
                self.flat(y0, r, before, 1)
            if i + 1 < len(rings):
                self.drum(y0, y1, r, r, "shaft")
            before = r
        # the rim: whole courses gone here and there; inside it is black
        tops = [y1 - n * COURSE for n in self.d["rim"]]
        self.drum(y0, y1, r, r, "shaft", tops)
        self.flat(y1, r - wall, r, 1, tops=tops)
        low = y0 - 0.4
        self.drum(low, y1, r - wall, r - wall, "flue", tops, inward=True)
        for k in range(self.n):
            a, b = tops[k - 1], tops[k]
            w = self.way(self.turn(k))
            if abs(a - b) > 1e-6:
                side = unit(np.cross(w, UP)) * (1 if a > b else -1)
                side = side if side @ (self.way(self.turn(k + 0.5)) - w) * (1 if a > b else -1) > 0 else -side
                self.quad(w * (r - wall) + UP * max(a, b), w * r + UP * max(a, b), w * r + UP * min(a, b), w * (r - wall) + UP * min(a, b), "shaft", DENS, face=side)
        s = (r - wall)
        for q in ((0, 5, 10), (0, 10, 15)):                        # the dark bottom; more than the hole, it is behind the bricks
            p = [self.way(self.turn(k)) * s * 1.35 + UP * (low + 0.02) for k in (*q, )]
            self.quad(p[0], p[1], p[2], p[2] * 0.999 + p[0] * 0.001, "flue", 12, face=UP)

    def rungs(self):
        g, t = self.d["rungs"], np.radians(self.d["rungs"]["at"])
        n, x, y, i = self.way(t), self.way(t - np.pi / 2), float(g["from"]), 0
        while y < g["to"]:
            r = self.radius(y)
            for a, b, out in self.d["crown"]:
                if a - 0.03 < y < b + 0.03:
                    r = max(r, self.radius(self.d["crown"][0][0]) + out)
            if i not in g["gone"]:
                j = lambda k: self.r.uniform(-k, k)
                sag, reach = (0.1, 0.62) if i in g["bent"] else (0.0, 1.0)
                p = [n * (r - 0.03) - x * g["w"] / 2, n * (r + g["out"]) - x * (g["w"] / 2 + j(0.01)) + UP * j(0.012), n * (r + g["out"] * reach) + x * (g["w"] / 2 + j(0.01)) - UP * (sag + j(0.012)), n * (r - 0.03) + x * g["w"] / 2]
                self.tube([q + UP * y for q in p], g["r"], 3, "rung", caps=False, dens=32)
            y, i = y + g["every"], i + 1


# ---------------------------------------------------------------- the boiler works: a sagging roof of old sheets

class Pitched(Roofs):
    LIP = 0.05                                                     # how far the sheets reach over the board of the eave

    def make(self):
        d, q = self.d, self.b["roofs"][0]
        x0, x1, z0, z1 = q["rect"]
        at = next(s for s in d["shapes"] if s[1] == "roof")
        self.mid, self.half = (x0 + x1) / 2, (x1 - x0) / 2
        t = float(load("works")["roofT"])
        self.eave, self.ridge = q["y"] + t, q["ridge"] + t
        self.z0, self.long = z0 - 0.02 - at[4], z1 - z0 + 0.04       # a little into both gables
        self.k = (self.ridge - self.eave) / self.half              # how steep
        self.cos = 1 / np.hypot(1, self.k)
        self.deep = self.half / self.cos
        self.cols = round(self.long / d["sheet"][0])
        self.w, self.rows = self.long / self.cols, d["sheet"][1]
        self.v = [self.deep * i / self.rows for i in range(self.rows + 1)]
        self.open("roof", Place("N", 0.0, 0.0, foot=0.0, top=16.0))
        for s in (-1, 1):
            self.slope(s, {-1: "W", 1: "E"}[s], at)
        self.cap()
        self.beside_the_wall(at)
        self.west_eave()

    def height(self, u, v):
        """How far the roof has sunk at u metres from the south gable, v down the slope."""
        t, (a, b) = np.clip(u / self.long, 0, 1), self.d["sag"]
        f = 1 - 0.85 * v / self.deep
        between = 0.5 - 0.5 * np.cos(2 * np.pi * u / 2.9 + 0.6 * np.sin(u * 0.7))
        return -a * f * np.sin(np.pi * t ** 1.25) - b * between * (0.35 + 0.65 * f) * min(1.0, 4 * t, 4 * (1 - t))

    def at(self, s, u, v, up=0.0):
        """A point of the slope s (-1 west, 1 east); up = metres off it."""
        return A(s * (v * self.cos + up * self.k * self.cos), self.ridge - v * self.cos * self.k + self.height(u, v) + up * self.cos, self.z0 + u)

    def slope(self, s, name, at):
        d, w, n = self.d, self.w, unit(A(s * self.k, 1, 0))
        end = self.deep + (self.LIP if s < 0 else 0.10) / self.cos
        mine = lambda key: [q[1:] for q in d[key] if q[0] == name]
        holes = [(i * w, (i + many) * w, self.v[r], self.v[r + 1]) for i, r, many in mine("gone")]
        us = sorted({round(k * w, 6) for k in range(0, self.cols + 1, 3)} | {round(v, 6) for h in holes for v in h[:2]})
        vs = self.v[:-1] + [end]
        lifted = mine("lifted")
        sx, sz, reach = d["soot"]
        soot = (sz - at[4] - self.z0, s * (sx - self.mid) / self.cos, reach)
        o = dict(sheet=w, rows=self.v, rusty=mine("rusty"), tar=mine("tar"), soot=soot, name=name)
        P = lambda u, v, up=0.0, m=n: (self.at(s, u, v, up), m, (u, BASE - v))

        def four(emit, *q):
            emit([q[0], q[1], q[2]])
            emit([q[0], q[2], q[3]])

        def mesh(emit):
            for a, b in zip(us, us[1:]):
                for c, e in zip(vs, vs[1:]):
                    if not any(a >= h[0] - 1e-6 and b <= h[1] + 1e-6 and c >= h[2] - 1e-6 and c < h[3] - 1e-6 for h in holes):
                        four(emit, P(a, c), P(b, c), P(b, e), P(a, e))
            for i, r, high in lifted:                              # a sheet the wind got under: its lower corner stands up
                a, b, c, e = i * w, (i + 1) * w, vs[r], vs[r + 1]
                for up, m in ((0.0, n), (-0.006, -n)):
                    four(emit, P(a, c, 0.015 + up, m), P(b, c, 0.015 + up, m), P(b, e, high + up, m), P(a, e, 0.03 + up, m))
        self.face(self.F, (0.0, self.long, BASE - end, BASE), "sheets", mesh, dens=40, **o)
        for a, b, c, e in holes:                                   # what lies under a sheet that is gone
            y = 10.0 + a % 1

            def under(emit, a=a, b=b, c=c, e=e, y=y):
                D = -0.035
                Q = lambda u, v, up, m: (self.at(s, u, v, up), m, (u - a, y + e - v))
                four(emit, Q(a, c, D, n), Q(b, c, D, n), Q(b, e, D, n), Q(a, e, D, n))
                down, along = unit(A(s, -self.k, 0)), A(0, 0, 1)
                for p, q, m in (((a, c), (b, c), down), ((b, e), (a, e), -down), ((a, e), (a, c), along), ((b, c), (b, e), -along)):
                    four(emit, Q(*p, 0, m), Q(*q, 0, m), Q(*q, D, m), Q(*p, D, m))
            self.face(self.F, (0.0, b - a, y, y + e - c), "laths", under, dens=48)
        # the edge of the sheets at the eave, bent down; from below you see the under side of the last strip
        first = 0.0 if s < 0 else 93.02 - at[4] - self.z0           # further south the taller wall of the power station stands there
        run = [first] + [u for u in us if u > first + 0.3]
        out, y0 = A(s, 0, 0), 5.0
        drop = {u: self.r.uniform(0.045, 0.085) for u in run}
        x = lambda u, v: self.at(s, u, v)

        def lip(emit):
            for a, b in zip(run, run[1:]):
                q = [(x(a, end), a, .1), (x(b, end), b, .1), (x(b, end) - UP * drop[b], b, 0), (x(a, end) - UP * drop[a], a, 0)]
                four(emit, *[(p, out, (u - first, y0 + v)) for p, u, v in q])
                back = [(x(a, end) - UP * drop[a], a, 0), (x(b, end) - UP * drop[b], b, 0), (x(b, end - 0.14) - UP * 0.02, b, .1), (x(a, end - 0.14) - UP * 0.02, a, .1)]
                four(emit, *[(p, -UP, (u - first, y0 + v)) for p, u, v in back])
            for u, m in ((run[0], -1), (run[-1], 1)):              # its two ends
                p, i = x(u, end), x(u, end - 0.14)
                four(emit, *[(g, A(0, 0, m), (abs(u - first - k), y0 + v)) for g, k, v in ((p, 0, .1), (p - UP * drop[u], 0, 0), (i - UP * 0.06, .1, 0), (i, .1, .1))])
        self.face(self.F, (0.0, self.long - first, y0, y0 + 0.1), "lip", lip, dens=40)
        if s > 0:
            z = self.z0 + first
            self.bar((self.half + 0.001, 12.975, z), (self.half + 0.05, 13.2, self.z0 + self.long - 0.05), "fascia", "kt", dens=40)

    def cap(self):
        """The folded tin on the ridge; a piece of it is gone and the end beside the gap stands up."""
        g0, g1 = self.d["cap_gone"]
        for a, b in ((0.0, g0), (g1, self.long)):
            us = np.linspace(a, b, max(2, int((b - a) / 1.7)))
            up = [0.035 + (0.07 if abs(u - g1) < 0.01 else 0.0) + self.r.uniform(-0.008, 0.012) for u in us]
            for s in (-1, 1):
                top = [self.at(s, u, 0.0) + UP * h for u, h in zip(us, up)]
                low = [self.at(s, u, 0.21) + UP * (0.012 + (h - 0.035) * 0.8) for u, h in zip(us, up)]
                self.sheet([top, low], "cap", unit(A(s, 1, 0)), 40)
                if b > g1 + 0.1:
                    self.sheet([top, low], "cap", -unit(A(s, 1, 0)), 12)

    def beside_the_wall(self, at):
        """Tar paper turned up against the power station's wall."""
        us = np.linspace(0.0, 93.0 - at[4] - self.z0, 9)
        x = self.half - 0.02
        foot = [self.at(1, u, self.deep - 0.3) + UP * 0.012 for u in us]
        bend = [A(x - 0.02, self.at(1, u, self.deep)[1] + 0.05, self.z0 + u) for u in us]
        top = [A(x, self.eave + 0.24 + self.r.uniform(-0.03, 0.03), self.z0 + u) for u in us]
        self.sheet([top, bend], "strip", (-1, 0, 0), 40)
        self.sheet([bend, foot], "strip", (0, 1, 0), 40)

    def west_eave(self):
        """Seen from the yard: x = metres from the middle of the wall to the right (north), z = out of the wall."""
        g, y = self.d["gutter"], self.eave - 0.25
        at = self.open("eave", Place("W", 0.0, 0.0, foot=0.0, top=16.0))
        a, b = self.z0 + 0.02, self.z0 + self.long - 0.02
        over = at[2] - (self.mid - self.half)                        # how far the eave stands out of the wall
        n = 8                                                      # boards, each with its own small tilt
        us = np.linspace(a, b, n + 1)
        for p, q in zip(us, us[1:]):
            h = self.r.uniform(-0.012, 0.012)
            self.bar((p, y + 0.012, 0.0), (q - 0.012, y + 0.2 + h, over - 0.03 + self.r.uniform(-0.006, 0.006)), "fascia", "t", dens=40)
        u, k = a + 0.25, 0
        while u < b - 0.1:                                         # the rafters' ends
            self.bar((u - 0.05, y - 0.11, 0.0), (u + 0.05, y + 0.014, over - 0.07 + self.r.uniform(-0.03, 0.01)), "rafter", "kt", dens=40)
            u += 0.94
        r = g["r"]
        z = over + self.LIP + r - 0.035
        runs = []
        for p, q, hang0, hang1 in g["runs"]:
            p, q = p - at[4], q - at[4]
            pts = []
            for u in np.linspace(p, q, max(4, int((q - p) / 1.6))):
                e = max(0.0, 1 - (u - p) / 3.2) ** 2 * hang0 + max(0.0, 1 - (q - u) / 3.2) ** 2 * hang1
                pts.append((u, y + 0.115 - e - 0.012 * np.sin(u * 2.1), z + e * 0.25))
            runs.append(pts)
        self.gutter(runs, r)
        u = a + 0.5
        while u < b:
            held = any(p[0][0] < u < p[-1][0] for p in runs)
            if not held or self.r.random() < 0.85:
                t = 0.0 if held else self.r.uniform(-14, 14)
                self.block(self.F, u, y + 0.015, over - 0.03, 0.03, 0.018, 2 * r + 0.07, "iron", tilt=t, dens=32, skip="t")
                self.block(self.F, u, y + 0.1, over - 0.03, 0.032, 0.17, 0.012, "iron", tilt=t, dens=32)
            u += g["hooks"]


# ---------------------------------------------------------------- the power station: flat, under a cast cornice

class Flat(Roofs):
    def make(self):
        d = self.d
        x0, x1, z0, z1 = self.b["rect"]
        at = self.open("roof", Place("N", 0.0, 0.0, foot=0.0, top=18.5))
        self.c = A(at[2], 0, at[4])
        self.hx, self.hz = (x1 - x0) / 2, (z1 - z0) / 2
        self.y = self.b["h"] + load("works")["roofT"] + 0.005
        self.top(at)
        #            name: middle of the wall seen from outside, to the right, half its length, map metres along it at u
        self.sides4 = {"N": (A(0, 0, self.hz), A(1, 0, 0), self.hx), "S": (A(0, 0, -self.hz), A(-1, 0, 0), self.hx), "E": (A(self.hx, 0, 0), A(0, 0, -1), self.hz), "W": (A(-self.hx, 0, 0), A(0, 0, 1), self.hz)}
        for name, (mid, right, half) in self.sides4.items():
            self.edge4(name, Side(name, mid, right, half, (0, 0)), half)
        c = self.b["chimney"]
        k = load("works_roofs")["chimney"]
        r = c["r"] + (k["rTop"] - c["r"]) * self.y / c["h"]
        p = A(c["at"][0], 0, c["at"][1]) - self.c
        self.tube([p + UP * (self.y + 0.002), p + UP * (self.y + 0.06), p + UP * (self.y + 0.3)], [r + 0.42, r + 0.2, r + 0.02], k["sides"], "collar", caps=False)
        for x, z, h, tilt, hat in d["vents"]:
            self.vent(A(x, 0, z) - self.c, h, tilt, hat)

    def lie(self, x, z):
        """Height of the roof: hollows where the water stood."""
        k = self.d["dip"]
        e = min(1.0, (self.hx + 0.28 - abs(x)) / 1.2, (self.hz + 0.28 - abs(z)) / 1.2)
        return self.y + k * max(0.0, e) * (0.5 + 0.35 * np.sin(x * 0.9 + 1.0) * np.cos(z * 0.7) + 0.15 * np.sin(z * 1.9 + x))

    def top(self, at):
        d, X, Z = self.d, self.hx + 0.28, self.hz + 0.28
        xs, zs = np.linspace(-X, X, 7), np.linspace(-Z, Z, 10)
        P = lambda x, z: (A(x, self.lie(x, z), z), UP, (x + X, BASE + z + Z))
        mid = lambda x, z: (x - at[2] + X, z - at[4] + Z)          # map metres -> the picture's

        def mesh(emit):
            for a, b in zip(xs, xs[1:]):
                for e, f in zip(zs, zs[1:]):
                    emit([P(a, e), P(b, e), P(b, f)])
                    emit([P(a, e), P(b, f), P(a, f)])
        c = self.b["chimney"]["at"]
        self.face(self.F, (0.0, 2 * X, BASE, BASE + 2 * Z), "tar", mesh, dens=40, patches=[(*mid(*q[:2]), *q[2:]) for q in d["patches"]], puddles=[(*mid(*q[:2]), q[2]) for q in d["puddles"]],
                  vents=[mid(*q[:2]) for q in d["vents"]], soot=(*mid(*c), d["soot"]["r"], *d["soot"]["wind"]))

    def along(self, name, m):
        """Map metres along a wall -> metres to the right of its middle, seen from outside."""
        return {"N": m - self.c[0], "S": self.c[0] - m, "E": self.c[2] - m, "W": m - self.c[2]}[name]

    def edge4(self, name, F, half, stop=(None, None)):
        """One side of the cornice. Every line of its profile runs on to the mitre at both corners, or to `stop` (metres from the middle)."""
        d, r = self.d, self.r
        cast = np.linspace(-1, 1, 6)[1:-1] * half
        wob = {(i, k): (r.uniform(-0.005, 0.005), r.uniform(-0.005, 0.005)) for i in range(len(d["cornice"])) for k in range(4)}

        def line(i, p, inner, a=None, b=None, push=lambda u: 0.0, still=False):
            out, y = p
            ends = [-half - out if a is None else a] + list(inner) + [half + out if b is None else b]
            pts = []
            for k, u in enumerate(ends):
                j = wob.get((i, k - 1), (0, 0)) if 0 < k < len(ends) - 1 and not still else (0, 0)
                pts.append(F.flat(u, y + j[1] - push(u), out + j[0]))
            return pts

        def profile(points, tag, inner, dens, a=None, b=None, push=lambda u: 0.0, still=False, last=0):
            rows = [line(i, p, inner, a, b, push if i < len(points) - 1 else lambda u: 0.0, still) for i, p in enumerate(points)]
            for i, (p, q) in enumerate(zip(points, points[1:])):
                across = A(q[0] - p[0], q[1] - p[1])
                n = F.out * across[1] - UP * across[0]
                self.sheet([rows[i + 1], rows[i]], tag, n, dens if i < len(points) - 1 - last else 24, step=i)
        profile(d["cornice"], "cast", cast, 48, *stop, last=1)
        gaps = sorted(tuple(sorted((self.along(name, a), self.along(name, b)))) for s, a, b in d["tin_gone"] if s == name)
        bent = [(self.along(name, m), k) for s, m, k in d["tin_bent"] if s == name]
        push = lambda u: sum(k for m, k in bent if abs(u - m) < 1e-6)
        edges = [None] + [v for g in gaps for v in g] + [None]
        for a, b in zip(edges[::2], edges[1::2]):
            a, b = stop[0] if a is None else a, stop[1] if b is None else b
            lo, hi = -half if a is None else a, half if b is None else b
            inner = sorted([u for u in np.linspace(-half, half, 5)[1:-1] if lo + 0.5 < u < hi - 0.5 and all(abs(u - m) > 0.8 for m, _ in bent)] + [m + k for m, _ in bent for k in (-0.35, 0, 0.35) if lo < m < hi])
            profile(d["tin"], "flashing", inner, 40, a, b, push, still=True)
        if "dentils" not in d:
            return
        w, y0, y1, out, every = d["dentils"]
        long = half + 0.25
        n = round((2 * long - w) / every)
        for i in range(n + 1):
            u = -long + w / 2 + (2 * long - w) * i / n
            chip = 0.07 if r.random() < 0.05 else 0.0
            tilt = r.uniform(-1.5, 1.5)
            self.dentil(F, u, w, y0 + chip, y1, 0.28, out + r.uniform(-0.008, 0.006), tilt)

    def dentil(self, F, u, w, y0, y1, d0, d1, tilt):
        k = np.tan(np.radians(tilt)) * (y1 - y0) / 2
        P = lambda x, y, d: F.flat(u + x * w / 2 + (k if y == y0 else -k), y, d)
        self.quad(P(-1, y1, d1), P(1, y1, d1), P(1, y0, d1), P(-1, y0, d1), "dentil", 48, face=F.out)
        self.quad(P(-1, y1, d0), P(-1, y1, d1), P(-1, y0, d1), P(-1, y0, d0), "dentil", 32, face=-F.right)
        self.quad(P(1, y1, d1), P(1, y1, d0), P(1, y0, d0), P(1, y0, d1), "dentil", 32, face=F.right)
        self.quad(P(-1, y0, d1), P(1, y0, d1), P(1, y0, d0), P(-1, y0, d0), "dentil", 24, face=-UP)

    def vent(self, p, h, tilt, hat):
        y, a = self.lie(p[0], p[2]) - 0.01, np.radians(tilt)
        ax = unit(A(np.sin(a), np.cos(a), 0.3 * np.sin(a)))
        at = lambda v: p + UP * y + ax * v
        self.tube([at(0), at(0.05), at(0.06), at(h)], [0.27, 0.16, 0.13, 0.13], 8, "vent", caps=False)
        self.tube([at(h), at(h - 0.12)], [0.125, 0.12], 8, "flue", caps=False, dens=16)
        self.quad(at(h - 0.06) + A(-.12, 0, -.12), at(h - 0.06) + A(.12, 0, -.12), at(h - 0.06) + A(.12, 0, .12), at(h - 0.06) + A(-.12, 0, .12), "flue", 16, face=UP)
        if hat:
            self.tube([at(h + 0.09), at(h + 0.2)], [0.27, 0.02], 8, "vent", caps=False)
            self.tube([at(h + 0.09), at(h + 0.088)], [0.27, 0.02], 8, "flue", caps=False, dens=16)
            for k in (-1, 1):
                self.turned(at(h + 0.04) + A(k * 0.12, 0, 0), A(1, 0, 0), ax, A(0, 0, 1), (0.012, 0.08, 0.015), "iron", "tb", 24)


# ---------------------------------------------------------------- its control room: low, a stepped concrete eave on the two free sides

class Leaning(Flat):
    """A flat roof against higher neighbours: the eave only goes along the free sides (N and E), the tar paper is turned up the walls of the others."""
    def make(self):
        d = self.d
        x0, x1, z0, z1 = self.b["rect"]
        at = self.open("roof", Place("N", 0.0, 0.0, foot=0.0, top=12.0))
        self.c = A(at[2], 0, at[4])
        X, Z = (x1 - x0) / 2, (z1 - z0) / 2
        self.y = self.b["h"] + load("works")["roofT"] + 0.005
        self.out = d["tin"][3][0] - 0.02                           # the tin laps over the edge of the tar paper
        self.top(at)
        #   side: middle of the wall, to the right seen from outside, half its length, where it stops (None = goes round the corner)
        for name, mid, right, half, stop in (("N", A(0, 0, Z), A(1, 0, 0), X, (-X - d["butt"][0], None)), ("E", A(X, 0, 0), A(0, 0, -1), Z, (None, Z + d["butt"][1]))):
            F = Side(name, mid, right, half, (0, 0))
            self.edge4(name, F, half, stop)
        self.end(Side("N", A(0, 0, Z), A(1, 0, 0), X, (0, 0)), -X - d["butt"][0])
        self.upturn(X, Z)

    def lie(self, x, z):
        """Height of the roof: it falls a little to the free corner, less than the tin stands up, with hollows between."""
        X, Z = (self.b["rect"][1] - self.b["rect"][0]) / 2, (self.b["rect"][3] - self.b["rect"][2]) / 2
        e = np.clip(min(X + self.out - x, Z + self.out - z, x + X, z + Z) / 1.2, 0, 1)
        return self.y + self.d["dip"] * e * (0.6 + 0.4 * np.sin(x * 1.1 + 1.0) * np.cos(z * 0.9))

    def top(self, at):
        d = self.d
        x0, x1, z0, z1 = self.b["rect"]
        w, h = x1 - x0 + self.out, z1 - z0 + self.out
        xs, zs = np.linspace(0, w, 5), np.linspace(0, h, 5)
        P = lambda u, v: (lambda x, z: (A(x, self.lie(x, z), z), UP, (u, BASE + v)))(u + x0 - at[2], v + z0 - at[4])
        mid = lambda x, z: (x - x0, z - z0)

        def mesh(emit):
            for a, b in zip(xs, xs[1:]):
                for e, f in zip(zs, zs[1:]):
                    emit([P(a, e), P(b, e), P(b, f)])
                    emit([P(a, e), P(b, f), P(a, f)])
        s = d["soot"]
        self.face(self.F, (0.0, w, BASE, BASE + h), "tar", mesh, dens=40, patches=[(*mid(*q[:2]), *q[2:]) for q in d["patches"]], puddles=[(*mid(*q[:2]), q[2]) for q in d["puddles"]],
                  vents=[], soot=(*mid(*s["at"]), s["r"], *s["wind"]))

    def end(self, F, u):
        """The end of the eave beside the neighbour's pier: what stands out further than the pier is shut."""
        for q in self.d["end"]:
            self.quad(*[F.flat(u, y, out) for out, y in q], "cast", 40, face=-F.right)

    def upturn(self, X, Z):
        """Tar paper turned up against the higher walls, round what stands out of them."""
        gap, r = 0.02, self.r
        line = [A(x - self.c[0], 0, z - self.c[2]) for x, z in self.d["upturn"]]
        for p, q in zip(line, line[1:]):
            long = np.linalg.norm(q - p)
            n = max(1, round(long / 1.4))
            t = (q - p) / long
            inn = A(-t[2], 0, t[0])                                # the walls lie to the right of the way: from north to south, then east
            pts = [p + (q - p) * i / n + inn * gap for i in range(n + 1)]
            high = [self.y + 0.22 + r.uniform(-0.025, 0.025) for _ in pts]
            low = lambda k: A(k[0], max(self.y + 0.004, self.lie(k[0], k[2]) + 0.004), k[2])
            self.sheet([[k + UP * h for k, h in zip(pts, high)], [low(k) + UP * 0.05 for k in pts]], "strip", inn, 40)
            self.sheet([[low(k) + UP * 0.05 for k in pts], [low(k + inn * 0.2) + UP * 0.008 for k in pts]], "strip", UP + inn * 0.3, 40)


# ---------------------------------------------------------------- the bogie hall: a low arch under felt with four tin vents, and its annex's flat roof

class Arched(Flat):
    """Top and under side follow the plain slab's straight pieces (depot6_works_roofs.gd _arch, ARCH_N): the walls were baked to meet those."""
    N = 8
    IN = 0.05                                                      # the under side ends this far in the walls, where the plain ceiling begins (INSET)

    def make(self):
        self.q = next(r for r in self.b["roofs"] if r["kind"] == "arch")
        self.t = float(load("works")["roofT"])
        at = self.open("arch", Place("N", 0.0, 0.0, foot=0.0, top=10.0))
        self.c = A(at[2], 0, at[4])
        x0, x1, z0, z1 = self.q["rect"]
        half, rise = (x1 - x0) / 2, self.q["top"] - self.t - self.q["y"]
        rad = (half * half + rise * rise) / (2 * rise)
        mid = (x0 + x1) / 2
        self.X = np.linspace(x0, x1, self.N + 1)
        self.Y = self.q["y"] + np.sqrt(np.maximum(0, rad * rad - (self.X - mid) ** 2)) - (rad - rise)     # the under side, map metres
        self.S_ = np.concatenate([[0], np.cumsum(np.hypot(np.diff(self.X), np.diff(self.Y)))])             # metres over the arch from the west eave
        self.R = [unit(A(x - mid, y - (self.q["y"] + rise - rad), 0)) for x, y in zip(self.X, self.Y)]
        self.Z = np.linspace(z0, z1, self.d["lengths"] + 1)
        dip = self.d["dip"]
        self.H = np.array([[0.0 if i in (0, self.N) or k in (0, len(self.Z) - 1) else self.r.uniform(-dip, dip * 0.5) for k in range(len(self.Z))] for i in range(self.N + 1)])
        self.skin()
        self.edges(x0, x1, z0, z1)
        for v in self.d["vents"]:
            self.vent_box(v)
        self.annex()

    def under(self, x):
        return float(np.interp(x, self.X, self.Y))

    def top_at(self, x, z):
        return self.under(x) + self.t + float(np.interp(z, self.Z, [np.interp(x, self.X, self.H[:, k]) for k in range(len(self.Z))]))

    def p(self, x, y, z):
        return A(x, y, z) - self.c

    def over(self, x):
        return float(np.interp(x, self.X, self.S_))

    def skin(self):
        d, X, Z, z0 = self.d, self.X, self.Z, self.Z[0]
        c = self.c                                                 # kept: mesh() runs after the annex has moved it
        p = lambda x, y, z: A(x, y, z) - c
        P = lambda i, k: (p(X[i], self.Y[i] + self.t + self.H[i, k], Z[k]), self.R[i], (Z[k] - z0, BASE + self.S_[i]))
        spot = lambda x, z: (z - z0, self.over(x))
        vents = [(v["z"] - z0, *v["runs"]) for v in d["vents"]]

        def mesh(emit):
            for i in range(self.N):
                for k in range(len(Z) - 1):
                    a, b, e, f = P(i, k), P(i, k + 1), P(i + 1, k + 1), P(i + 1, k)
                    for t in (((a, b, e), (a, e, f)) if (i + k) % 2 else ((a, b, f), (b, e, f))):
                        emit(t)
            for x0, x1, z, side, high in d["lifted"]:              # the edge of a strip curls up
                xs = np.linspace(x0, x1, 4)
                up = [0.004, high, high * 0.6, 0.004]
                line = lambda w, h: [(p(x, self.top_at(x, z + w * side) + h * u + 0.003, z + w * side), (z + w * side - z0, BASE + self.over(x))) for x, u in zip(xs, up)]
                low, top = line(-0.30, 0.0), line(0.0, 1.0)
                n = unit(A(0, 1, -0.25 * side))
                for a, b, e, f in zip(low, low[1:], top[1:], top):
                    for m in (n, -n):
                        emit([(q, m, uv) for q, uv in (a, b, e)])
                        emit([(q, m, uv) for q, uv in (a, e, f)])
        s = d["soot"]
        self.face(self.F, (0.0, Z[-1] - z0, BASE, BASE + self.S_[-1]), "felt", mesh, dens=40, patches=[(*spot(*q[:2]), *q[2:]) for q in d["patches"]], sheets=[(*spot(*q[:2]), *q[2:]) for q in d["sheets"]],
                  torn=[(*spot(*q[:2]), *q[2:]) for q in d["torn"]], lifted=[(z - z0, self.over(a), self.over(b), side) for a, b, z, side, _ in d["lifted"]], vents=vents,
                  soot=(*spot(s["at"][0], self.Z[-1]), s["r"], *s["wind"]), eave=d["eave"])

    def edges(self, x0, x1, z0, z1):
        """The slab's raw edge, its under side out to the walls, and the tin over both, mitred at the corners."""
        wx0, wx1, wz0, wz1 = self.b["rects"][0]
        t, r, X = self.t, self.r, list(self.X)
        zs = np.linspace(z0, z1, 15)
        bent = {(s, m): k for s, m, k in self.d["tin_bent"]}
        for s, x, n in (("W", x0, -1), ("E", x1, 1)):
            i = wx0 + self.IN if n < 0 else wx1 - self.IN
            y = self.q["y"]
            self.sheet([[self.p(x, y + t, z) for z in (z0, z1)], [self.p(x, y, z) for z in (z0, z1)]], "slab", (n, 0, 0), 40)
            self.sheet([[self.p(x, y, z) for z in (wz0 + self.IN, wz1 - self.IN)], [self.p(i, self.under(i), z) for z in (wz0 + self.IN, wz1 - self.IN)]], "slab", (0, -1, 0), 40)
            line = sorted(list(zs) + [m + k for q, m in bent if q == s for k in (-0.4, 0, 0.4)])
            self.drip([(A(x, 0, z), A(n, 0, 0), A(0, 0, -1 if k == 0 else 1 if k == len(line) - 1 else 0), 0.0 if k in (0, len(line) - 1) else r.uniform(-0.012, 0.012), bent.get((s, z), 0.0)) for k, z in enumerate(line)])
        for s, z, n, i in (("S", z0, -1, wz0 + self.IN), ("N", z1, 1, wz1 - self.IN)):
            self.sheet([[self.p(x, self.under(x) + t, z) for x in X], [self.p(x, self.under(x), z) for x in X]], "slab", (0, 0, n), 40)
            self.sheet([[self.p(x, self.under(x), z) for x in X], [self.p(x, self.under(x), i) for x in X]], "slab", (0, -1, 0), 40)
            line = sorted(X + [m for q, m in bent if q == s])
            self.drip([(A(x, 0, z), A(0, 0, n), A(-1 if k == 0 else 1 if k == len(line) - 1 else 0, 0, 0), 0.0 if k in (0, len(line) - 1) else r.uniform(-0.01, 0.01), bent.get((s, x), 0.0)) for k, x in enumerate(line)])
        for s, m, wide, drop in self.d["rags"]:                    # felt torn loose at the edge hangs down over the tin
            n = {"W": A(-1, 0, 0), "E": A(1, 0, 0), "S": A(0, 0, -1), "N": A(0, 0, 1)}[s]
            along = A(0, 0, 1) if s in "WE" else A(1, 0, 0)
            foot = A({"W": x0, "E": x1}.get(s, m), 0, {"S": z0, "N": z1}.get(s, m))
            row = lambda half, out, up, skew=0.0: [(lambda q: A(q[0], self.under(np.clip(q[0], x0, x1)) + t + up, q[2]) - self.c)(foot + along * (k * half + skew) + n * out) for k in (-1, 1)]
            rows = [row(wide / 2, -0.35, 0.02), row(wide / 2, 0.045, 0.026), row(wide * 0.36, 0.07, -drop * 0.6, 0.04), row(wide * 0.12, 0.055, -drop, wide * 0.16)]
            self.sheet(rows, "strip", n + UP * 0.4, 40)
            self.sheet(rows[1:], "strip", -n, 20)

    def drip(self, line):
        """Tin folded over the edge: line = (foot point, out, out along it at a corner, its wobble, how far it is bent down)."""
        def row(out, up, free=0.0, sink=0.0):
            pts = []
            for q, n, e, j, b in line:
                g = q + (n + e) * (out + free * (abs(j) + b * 0.5))
                x = np.clip(g[0], self.X[0], self.X[-1])
                pts.append(A(g[0], self.under(x) + self.t + up + free * j - sink * b, g[2]) - self.c)
            return pts
        n = line[0][1]
        rows = [row(-0.13, 0.012), row(0.03, 0.016, 0.0, 0.3), row(0.038, -0.07, 1.0, 1.0), row(0.0, -0.062, 0.4, 1.0)]
        self.sheet(rows[:2], "drip", UP, 40)
        self.sheet(rows[1:3], "drip", n, 48)
        self.sheet(rows[2:], "drip", -UP, 24)

    def vent_box(self, v):
        """A tin box on the ridge: louvres to the yard and to the road, plain panels to the ends, a hat on four legs, a skirt on the felt."""
        x, z, r = (self.X[0] + self.X[-1]) / 2, float(v["z"]), self.r
        o = dict(rusty=v["rusty"])
        y = self.top_at(x, z)                                      # the ridge; the sides go down into the felt
        low, top, w = y - 0.09, y + 0.66, 0.6
        for sx in (-1, 1):
            for sz in (-1, 1):                                     # corner posts
                a, b = sorted((x + sx * w, x + sx * (w - 0.08))), sorted((z + sz * w, z + sz * (w - 0.08)))
                self.bar(self.p(a[0], low, b[0]), self.p(a[1], top, b[1]), "duct", "tb" + ("k" if sz > 0 else "f"), dens=40, **o)
        for s in (-1, 1):
            n, along = A(s, 0, 0), A(0, 0, 1)
            P = lambda u, h, out: self.p(x + s * out, h, z + u)
            g = w - 0.08
            dark = v["dark"] == ("W" if s < 0 else "E")
            self.quad(P(-g, top, w - 0.09), P(g, top, w - 0.09), P(g, low, w - 0.09), P(-g, low, w - 0.09), "hole", 20, face=n)
            self.quad(P(-g, y + 0.17, w - 0.015), P(g, y + 0.17, w - 0.015), P(g, low, w - 0.015), P(-g, low, w - 0.015), "duct", 40, face=n, **o)
            self.quad(P(-g, top, w - 0.01), P(g, top, w - 0.01), P(g, top - 0.07, w - 0.01), P(-g, top - 0.07, w - 0.01), "duct", 40, face=n, **o)
            for k in range(4):                                     # the slats; one may be gone, one may hang
                if [("W" if s < 0 else "E"), k] in v["gone"]:
                    continue
                h = top - 0.07 - k * 0.105
                hang = 0.07 if [("W" if s < 0 else "E"), k] in v["hangs"] else 0.0
                q = P(-g, h, w - 0.085), P(g, h - hang, w - 0.085), P(g, h - 0.10 - hang, w - 0.005), P(-g, h - 0.10, w - 0.005)
                self.quad(*q, "duct", 40, face=n + UP * 0.6, dark=0.7 if dark else 0.0, **o)
                self.quad(*q, "hole", 16, face=-n - UP * 0.6)
            m = A(0, 0, s)
            Q = lambda u, h: self.p(x + u, h, z + s * (w - 0.02))
            dark = v["dark"] == ("S" if s < 0 else "N")
            self.quad(Q(-g, top), Q(g, top), Q(g, low), Q(-g, low), "duct", 40, face=m, dark=0.85 if dark else 0.0, **o)
        self.quad(self.p(x - w, top, z - w), self.p(x + w, top, z - w), self.p(x + w, top, z + w), self.p(x - w, top, z + w), "hole", 16, face=UP)
        a = [(x - w + 0.01, z - w + 0.01), (x + w - 0.01, z - w + 0.01), (x + w - 0.01, z + w - 0.01), (x - w + 0.01, z + w - 0.01)]      # the skirt, four flat pieces of sheet
        b = [(x + np.sign(p[0] - x) * 0.84, z + np.sign(p[1] - z) * 0.84) for p in a]
        for k in range(4):
            j = (k + 1) % 4
            hi = [self.p(q[0], self.top_at(*q) + 0.13, q[1]) for q in (a[k], a[j])]
            lo = [self.p(q[0], self.top_at(*q) + 0.014, q[1]) for q in (b[k], b[j])]
            if k % 2:                                              # seen from the sides the roof is straight, from the ends it has its ridge in the middle
                self.sheet([hi, lo], "duct", UP, 40, rusty=v["rusty"] + 0.08)
            else:
                zz = [a[k][1], b[k][1]]
                self.sheet([[hi[0], self.p(x, self.top_at(x, zz[0]) + 0.13, zz[0]), hi[1]], [lo[0], self.p(x, self.top_at(x, zz[1]) + 0.014, zz[1]), lo[1]]], "duct", UP, 40, rusty=v["rusty"] + 0.08)
        # the hat: a low pyramid with a rim
        tilt, lean, turn, half, drop = v["cap"]
        t, l, a = np.radians((tilt, lean, turn))
        up = unit(A(np.sin(t), 1.0, np.sin(l)))
        ex = unit(np.cross(up, A(-np.sin(a), 0, np.cos(a))))
        ez = np.cross(ex, up)
        mid = self.p(x, y + 0.75 - drop, z)
        K = lambda i, j, h, k=1.0: mid + (ex * i + ez * j) * half * k + up * h
        ring = [(-1, -1), (1, -1), (1, 1), (-1, 1)]
        for k in range(4):
            p, q = ring[k], ring[(k + 1) % 4]
            n = ex * (p[0] + q[0]) / 2 + ez * (p[1] + q[1]) / 2
            self.sheet([[K(0, 0, 0.115, 0) - ex * 1e-3, K(0, 0, 0.115, 0) + ex * 1e-3], [K(*p, 0.045), K(*q, 0.045)]], "duct", up, 40, **o)
            self.quad(K(*p, 0.045), K(*q, 0.045), K(*q, 0.0), K(*p, 0.0), "duct", 40, face=n, **o)
            foot = self.p(x + p[0] * 0.54, top - 0.02, z + p[1] * 0.54)      # its legs
            self.tube([foot, mid + (ex * p[0] + ez * p[1]) * 0.56 + up * 0.03], 0.022, 3, "duct", caps=False, dens=32)
        self.quad(K(-1, -1, 0), K(1, -1, 0), K(1, 1, 0), K(-1, 1, 0), "duct", 24, face=-up, dark=0.6, **o)

    def annex(self):
        """Flat, its edge like the arch's: the slab's raw edge under folded tin on the three free sides, turned up against the hall."""
        q = next(r for r in self.b["roofs"] if r["kind"] == "flat")
        x0, x1, z0, z1 = q["rect"]
        wall = self.b["rects"][1]
        self.d = dict(self.d["annex"], shapes=self.d["shapes"], seed=self.d["seed"] + 411)
        at = self.open("annex", Place("N", 0.0, 0.0, foot=0.0, top=5.0))
        self.c = A(at[2], 0, at[4])
        self.y = q["y"] + self.t + 0.002
        xs, zs = np.linspace(x0 + 0.02, x1 - 0.02, 6), np.linspace(z0, z1 - 0.02, 5)
        W, H = xs[-1] - xs[0], zs[-1] - zs[0]
        self.flat_y = lambda x, z: self.y + self.d["dip"] * min(1.0, min(x - xs[0], xs[-1] - x, zs[-1] - z) / 1.2) * np.sin(x * 1.3 + 0.6) * np.cos(z * 0.9 + 0.5)
        P = lambda x, z: (self.p(x, self.flat_y(x, z), z), UP, (x - xs[0], BASE + z - zs[0]))
        spot = lambda x, z: (x - xs[0], z - zs[0])

        def mesh(emit):
            for a, b in zip(xs, xs[1:]):
                for e, f in zip(zs, zs[1:]):
                    emit([P(a, e), P(b, e), P(b, f)])
                    emit([P(a, e), P(b, f), P(a, f)])
        s = self.d["soot"]
        self.face(self.F, (0.0, W, BASE, BASE + H), "tar", mesh, dens=40, patches=[(*spot(*k[:2]), *k[2:]) for k in self.d["patches"]], puddles=[(*spot(*k[:2]), k[2]) for k in self.d["puddles"]],
                  vents=[], soot=(*spot(*s["at"]), s["r"], *s["wind"]))
        hx, hz = (wall[1] - wall[0]) / 2, (wall[3] - wall[2]) / 2
        mid = self.p((wall[0] + wall[1]) / 2, 0, (wall[2] + wall[3]) / 2)
        for name, m, right, half, stop in (("N", A(0, 0, hz), A(1, 0, 0), hx, (None, None)), ("W", A(-hx, 0, 0), A(0, 0, 1), hz, (-hz, None)), ("E", A(hx, 0, 0), A(0, 0, -1), hz, (None, hz))):
            F = Side(name, mid + m, right, half, (0, 0))
            self.edge4(name, F, half, stop)
            if name == "W":                                        # west of the hall's corner this end is free
                out, y = self.d["cornice"][1]
                self.quad(*[F.flat(-hz, h, e) for e, h in ((0, self.y), (out, self.y), (out, y), (0, y))], "cast", 40, face=-F.right)
        us = np.linspace(wall[0] + 0.02, wall[1] - 0.02, 6)        # the felt turned up against the hall
        high = [self.r.uniform(0.15, 0.22) for _ in us]
        row = lambda out, up: [self.p(u, (self.y if up is None else self.flat_y(u, z0 + out)) + (h if up is None else up), z0 + out) for u, h in zip(us, high)]
        self.sheet([row(0.012, None), row(0.03, 0.04)], "strip", (0, 0, 1), 40)
        self.sheet([row(0.03, 0.04), row(0.24, 0.008)], "strip", (0, 1, 0.3), 40)


def chimney(S):
    Chimney(S, "chimney").build()


def kotlarnia(S):
    Pitched(S, "kotlarnia").build()


def elektrownia(S):
    Flat(S, "elektrownia").build()


def nastElek(S):
    Leaning(S, "nastElek").build()


def halaWoz(S):
    Arched(S, "halaWoz").build()
