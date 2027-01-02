"""The roofs and the head of the lift shaft of depot 6's warehouse (works building `sklad2`, #1272), one set:

  python godot/tools/bake_depot_props.py - roofs_sklad2
  python godot/tools/depot_foundry_windows.py                      (only when the shaft's window changed)

The shaft is a small brick tower: its four walls are made like the warehouse's own (depot_magazyn_shapes.py), one piece each, and stand in the
game as such (shells.json "skins"). The roofs are tar paper that laps over the edge of the slab, turned up where a wall stands on it; their pieces
are placed by works_roofs.json "sklad2", which has the numbers. Look only, scripts/depot6/depot6_magazyn_roofs.gd keeps the old colliders.
Frame of a roof piece: x and z as on the map from the point in "shapes", y up from the under side of the slab. Paint: depot_magazyn_roofs_paint.py.
"""
import numpy as np
import depot_magazyn_roofs_paint as paint                          # noqa: F401  (registers its painters)
from depot_canteen_shapes import A, UP, Side
from depot_foundry_paint import Place
from depot_foundry_shapes import DENS, GLASS
from depot_foundry_sides import Sides
from depot_magazyn_shapes import DEPTH, LEG, Magazyn
from depot_works_roofs_shapes import BASE, Flat, Roofs
from depot_works_shapes import Works, load

SLAB = 0.255                                                       # top of the tar paper over the under side of the slab (works.json roofT)


def shaft_walls(b):
    """The shaft's walls in the shape of works.json "walls"."""
    q = next(r for r in b["roofs"] if r["kind"] == "shaft")
    x0, x1, z0, z1 = q["rect"]
    side, at, sill, w, h = q["window"]
    out = [{"side": s, "c": c, "a": a, "y": [q["y"], q["to"] - load("works")["roofT"]]} for s, c, a in (("E", x1, [z0, z1]), ("W", x0, [z0, z1]), ("S", z0, [x0, x1]), ("N", z1, [x0, x1]))]
    next(o for o in out if o["side"] == side)["windows"] = [{"at": at, "sill": sill, "w": w, "h": h}]
    return out


class Shaft(Magazyn):
    """Four walls, one after the other, each a piece shaft_<side>."""
    tar = False

    def __init__(self, S):
        house = next(b for b in load("works")["BUILDINGS"] if b["id"] == "sklad2")
        self.d = load("works_roofs")["sklad2"]
        own = self.d["shaft"]
        self.walls = shaft_walls(house)
        self.building = dict(house, walls=self.walls, h=self.walls[0]["y"][1])
        self.look = dict(load("works_looks")["sklad2"], belt=None, **own)
        self.mates = [(w, None) for w in self.walls]
        self.lid = -0.004
        self.SEED = [self.look["seed"], 15]
        Sides.__init__(self, S)

    def make(self):
        for w in self.walls:
            self.w, self.key = w, "%s%g" % (w["side"], w["c"])
            Works.make(self)

    def begin(self, piece, *place):
        Magazyn.begin(self, "shaft_" + self.w["side"].lower() if piece == "wall" else piece, *place)

    def post_round(self, u):
        return False                                               # no corner piers up here

    def part(self, tag, dens, **o):
        return Roofs.part(self, tag, dens, **o) if self.tar else Magazyn.part(self, tag, dens, **o)

    def tube(self, *a, **o):
        return Roofs.tube(self, *a, **o) if self.tar else Magazyn.tube(self, *a, **o)

    def soldiers(self, w):
        """Its window is straight on top: the beam of bricks on end of the hatches."""
        a, b, d, o = w.u0 - LEG, w.u1 + LEG, DEPTH + 0.01, dict(win=w)
        self.bar((a, w.y1, 0.0), (b, w.y1 + LEG, d), "mag_beam", "k", **o)
        self.quad(A(w.u0, w.y1, 0), A(w.u1, w.y1, 0), A(w.u1, w.y1, GLASS), A(w.u0, w.y1, GLASS), "mag_beam", DENS, face=-UP, **o)
        self.solid((a, w.y1, 0.0), (b, w.y1 + LEG, d))


class Tops(Shaft):
    """The shaft and the four roofs."""
    vent, turned = Flat.vent, Roofs.turned

    def make(self):
        Shaft.make(self)
        self.tar = True
        for name, q in self.d["tops"].items():
            self.roof(name, q)

    def roof(self, name, q):
        at = next(s for s in self.d["shapes"] if s[1] == name)
        x0, x1, z0, z1 = q["walls"]                                # the faces of the walls under it
        self.c, self.q, self.y = A(at[2], 0, at[4]), q, SLAB
        place = Place("N", 0.0, 0.0, foot=0.0, top=3.0)
        place.look, place.drift, place.words, place.cracks, place.repair = {"bricks": ["BRICK", 0.3], "soot": 1.0, "damp": 1.0}, 0.0, [], [], None
        self.begin(name, place, 1.0, 0.0, 0.0)
        self.at = A(at[2], at[3], at[4])
        butt = q.get("butt")                                       # the west end runs up against the taller house
        over = q["over"]
        self.R = (x0 - (0.0 if butt else over), x1 + over, z0 - over, z1 + over)
        self.paper(q)
        mid = A((x0 + x1) / 2, 0, (z0 + z1) / 2) - self.c
        X, Z = (x1 - x0) / 2, (z1 - z0) / 2
        for side, m, right, half in (("N", A(0, 0, Z), A(1, 0, 0), X), ("S", A(0, 0, -Z), A(-1, 0, 0), X), ("E", A(X, 0, 0), A(0, 0, -1), Z), ("W", A(-X, 0, 0), A(0, 0, 1), Z)):
            if side == "W" and butt:
                continue
            self.eave(Side(side, mid + m, right, half, (0, 0)), half, over, -half - 0.02 if butt and side == "N" else None, half + 0.02 if butt and side == "S" else None)
        if butt:
            self.turn_up([(x0, z1 + over - 0.02), (x0, z0 - over + 0.02)])
        if "hole" in q:
            a, b, c, e = q["hole"]
            self.turn_up([(a, c), (a, e), (b, e), (b, c), (a, c)], ring=True)
        for x, z, h, tilt, hat in q.get("vents", []):
            self.vent(A(x, 0, z) - self.c, h, tilt, hat)

    def lie(self, x, z):
        """Height of the paper at a spot of the piece: shallow hollows, flat along every edge and round the shaft."""
        x, z = x + self.c[0], z + self.c[2]
        a, b, c, d = self.R
        e = min(1.0, (x - a) / 1.2, (b - x) / 1.2, (z - c) / 1.2, (d - z) / 1.2)
        if "hole" in self.q:
            h = self.q["hole"]
            e = min(e, max(h[0] - x, x - h[1], h[2] - z, z - h[3]) / 1.2)
        return self.y + self.q["dip"] * max(0.0, e) * (0.5 + 0.35 * np.sin(x * 0.9 + 1.0) * np.cos(z * 0.7) + 0.15 * np.sin(z * 1.9 + x))

    def paper(self, q):
        a, b, c, d = self.R
        h = q.get("hole")
        line = lambda lo, hi, cuts: sorted({lo, hi, *cuts} | {float(v) for v in np.linspace(lo, hi, max(3, round((hi - lo) / 2.6) + 1)) if all(abs(v - k) > 0.7 for k in cuts)})
        xs, zs = line(a, b, h[:2] if h else []), line(c, d, h[2:] if h else [])
        P = lambda x, z: (A(x - self.c[0], self.lie(x - self.c[0], z - self.c[2]), z - self.c[2]), UP, (x - self.c[0], BASE + z - c))

        tris = []                                                  # made now: mesh() is called after the last roof, when self.c is another's
        for p, r in zip(xs, xs[1:]):
            for e, f in zip(zs, zs[1:]):
                if not (h and h[0] < (p + r) / 2 < h[1] and h[2] < (e + f) / 2 < h[3]):
                    tris += [[P(p, e), P(r, e), P(r, f)], [P(p, e), P(r, f), P(p, f)]]

        def mesh(emit):
            for t in tris:
                emit(t)
        mid = lambda x, z: (x - a, z - c)
        self.face(self.F, (a - self.c[0], b - self.c[0], BASE, BASE + d - c), "mag_tar", mesh, dens=40, patches=[(*mid(*k[:2]), *k[2:]) for k in q["patches"]],
                  puddles=[(*mid(*k[:2]), k[2]) for k in q["puddles"]], vents=[mid(*k[:2]) for k in q.get("vents", [])], rim=[h[0] - a, h[1] - a, h[2] - c, h[3] - c] if h else None,
                  butt=bool(q.get("butt")), drift=self.at)

    def eave(self, F, half, over, a, b):
        """The raw edge of the slab and the tar paper folded down over it. a, b: where it stops instead of going round the corner."""
        r, k = self.r, over - 0.3
        inner = list(np.linspace(-half, half, max(2, round(half / 1.1)) + 1)[1:-1])
        edge = [(min(0.2, over - 0.1), -0.002), (0.305 + k, -0.002), (0.305 + k, 0.13)]
        fold = [(0.31 + k, 0.085), (0.336 + k, 0.08), (0.342 + k, 0.258), (0.318 + k, 0.284), (-0.14, 0.266)]

        def row(p, wob=0.0, out=0.0):
            us = [-half - p[0] if a is None else a] + inner + [half + p[0] if b is None else b]
            return [F.flat(u, p[1] + (r.uniform(-wob, wob) if 0 < i < len(us) - 1 else 0), p[0] + (r.uniform(0, out) if 0 < i < len(us) - 1 else 0)) for i, u in enumerate(us)]
        for tag, pts, dens in (("slab", edge, 40), ("mag_fold", fold, 40)):
            hem = [(0.0, 0.0)] * len(pts) if tag == "slab" else [(0, 0), (0.022, 0.012), (0.004, 0.004), (0.004, 0), (0, 0)]
            rows = [row(p, *w) for p, w in zip(pts, hem)]
            for i, (p, q) in enumerate(zip(pts, pts[1:])):
                n = F.out * (q[1] - p[1]) - UP * (q[0] - p[0])
                self.sheet([rows[i + 1], rows[i]], tag, n, dens if i else 24)
        for u, s in ((a, -1), (b, 1)):                             # the end beside the taller house stands out past its corner
            if u is None:
                continue
            for q in ([(0.0, 0.25), (0.305 + k, 0.25), (0.305 + k, -0.002), (0.0, -0.002)], [(0.305 + k, 0.25), fold[2], fold[1], fold[0]], [(0.0, 0.266), fold[3], fold[2], (0.0, 0.25)]):
                self.quad(*[F.flat(u, y, d) for d, y in q], "slab", 40, face=F.right * s)

    def turn_up(self, line, ring=False):
        """Tar paper turned up against a wall that stands on the roof, black with bitumen; the wall lies to the right of the way (seen from above)."""
        gap, r = 0.025, self.r
        pts, outs = [], []
        corners = [A(x, 0, z) - self.c for x, z in line]
        ways = [(q - p) / np.linalg.norm(q - p) for p, q in zip(corners, corners[1:])]
        away = [A(-t[2], 0, t[0]) * -1.0 for t in ways]
        mid = np.mean(corners[:-1], 0) if ring else corners[0] - A(1, 0, 0)
        for i, (p, q) in enumerate(zip(corners, corners[1:])):
            o = away[i] if (p - mid) @ away[i] > 0 else -away[i]
            pair = [o, o]
            if ring:                                               # mitred round the shaft's corners
                near = [away[(i - 1) % len(ways)], away[(i + 1) % len(ways)]]
                sign = 1.0 if o @ away[i] > 0 else -1.0
                pair = [o + near[0] * sign, o + near[1] * sign]
            n = max(2, round(np.linalg.norm(q - p) / 1.1))
            row = [(p + (q - p) * k / n, pair[0] if k == 0 else pair[1] if k == n else o) for k in range(n + 1)]
            high = [self.y + (0.27 if k in (0, n) else 0.25 + r.uniform(-0.035, 0.035)) for k in range(n + 1)]
            low = lambda s, d, up: s[0] + s[1] * d + UP * (max(self.y, self.lie(s[0][0] + s[1][0] * d, s[0][2] + s[1][2] * d)) + up)
            self.sheet([[s[0] + s[1] * 0.002 + UP * h for s, h in zip(row, high)], [s[0] + s[1] * gap + UP * (h - 0.01) for s, h in zip(row, high)]], "mag_fold", UP + o * 0.3, 40)
            self.sheet([[s[0] + s[1] * gap + UP * (h - 0.01) for s, h in zip(row, high)], [low(s, gap + 0.03, 0.06) for s in row]], "mag_fold", o, 40)
            self.sheet([[low(s, gap + 0.03, 0.06) for s in row], [low(s, 0.22, 0.008) for s in row]], "mag_fold", UP + o * 0.3, 40)
            for a, b in zip(row, row[1:]):
                e = np.array([a[0], b[0]])
                self.solid(e.min(0) - np.abs(o) * 0.02 + UP * self.y, e.max(0) + np.abs(o) * 0.02 + UP * (self.y + 0.25))


def sklad2(S):
    w = Tops(S)
    w.build()


def windows():
    """The shaft for works_windows.json: only its walls, no roofs."""
    import cellar_props_kit as kit
    w = Shaft(kit.Set(0))
    w.build()
    return w
