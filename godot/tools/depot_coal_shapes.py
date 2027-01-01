"""The coal heap in the bunker by the power station (#1177), set "coal_heap" of bake_depot_props.py: one lumpy skin with loose lumps on it,
a shovel, and coal dust on the bunker's own walls. Numbers: data/depot6/works_walks.json "coal" > "look" (metres of the map):
inside = the bunker; rim = how high the coal leans on the walls; belt = the hollow under the conveyor (half its width, how far under the
belt, never higher than, slope of the sides); face = the end people dig from (crest = its top edge, slope above toeAt metres, toe below).
The colliders are "heap" in the same file and know nothing of this shape. The bake prints the volume and the tonnes.
"""
import json, os
import numpy as np
import cellar_props_kit as kit
import depot_coal_paint as paint
from cellar_props_kit import A, n3, turn, unit

HERE = os.path.dirname(os.path.abspath(__file__))
WALKS = os.path.join(HERE, "..", "data", "depot6", "works_walks.json")
TOP = 3.1                                                          # no lump stands higher
TAN = lambda deg: np.tan(np.radians(deg))


class Heap:
    def __init__(self, S, d):
        self.S, self.q, self.d = S, d["coal"]["look"], d
        self.r = np.random.default_rng(self.q["seed"])
        self.o = A(self.q["shape"][2], 0, self.q["shape"][3])

    def noise(self, x, z, cell, seed):
        """-1..1, smooth."""
        x, z = np.broadcast_arrays(np.asarray(x, float), np.asarray(z, float))
        return 2 * n3(np.stack([x, np.zeros_like(x), z], -1), cell, self.q["seed"] + seed, 2) - 1

    def height(self, x, z, rough=True):
        """Every surface the coal could have slid to; the lowest one wins."""
        q = self.q
        x0, x1, z0, z1 = q["inside"]
        x, z = np.asarray(x, float), np.asarray(z, float)
        lo, hi = q["rim"]
        rim = (lo + hi) / 2 + (hi - lo) * 0.75 * self.noise(x, z, 1.5, 1)
        rim = np.clip(rim, lo, hi)
        t = TAN(q["slope"])
        side = np.minimum(np.minimum(z - z0, z1 - z), x - x0)
        h = rim + side * t * (1 + 0.16 * self.noise(x, z, 1.2, 2))
        crown = q["top"] - 0.24 * (0.5 + 0.5 * self.noise(x, z, 0.9, 3)) - 0.16 * np.abs(z - 71.6)
        h = np.minimum(h, crown)
        c, b = self.d["conveyor"], q["belt"]                       # the hollow under the belt
        belt = c["y"][0] + (z - c["z"][0]) * (c["y"][1] - c["y"][0]) / (c["z"][1] - c["z"][0])
        out = np.abs(x - np.mean(c["x"])) - b["half"] - 0.1 * self.noise(x, z, 0.7, 4)
        h = np.minimum(h, np.minimum(belt - b["under"], b["most"]) + np.maximum(out, 0) * TAN(b["slope"]))
        f = q["face"]                                              # where it is dug away: steep above, loose below
        crest = f["crest"] + f["wave"] * self.noise(x * 0, z, 1.1, 5)
        steep = q["top"] - (x - crest) * TAN(f["slope"])
        loose = f["toeAt"] - (x - crest - (q["top"] - f["toeAt"]) / TAN(f["slope"])) * TAN(f["toe"])
        h = np.minimum(h, np.maximum(steep, loose))
        if rough:
            bump = self.noise(x, z, 0.42, 6)
            h = h + q["rough"] * np.where(h < crown - 0.05, bump, 0.6 * bump)
            dug = np.clip((x - crest + 0.1) / 0.5, 0, 1) * np.clip(h / 0.5, 0, 1)
            h = h + f["rough"] * dug * (self.noise(x, z, (0.5, 1, 0.75), 7) + 0.5 * self.noise(x, z, 0.3, 8))
            edge = np.minimum(np.minimum(z - z0, z1 - z), x - x0) < 0.06
            h = np.where(edge, np.minimum(h, hi), h)               # never over the walls
            under = np.abs(x - np.mean(c["x"])) < 0.95
            h = np.where(under, np.minimum(h, belt - 0.26 - 0.08), h)
        return np.minimum(h, q["top"] + 0.03)

    def body(self):
        x0, x1, z0, z1 = self.q["inside"]
        n, m = self.q["cells"]
        xs, zs = np.linspace(x0, self.q["face"]["end"] + 0.15, n + 1), np.linspace(z0, z1, m + 1)
        X, Z = np.meshgrid(xs, zs)
        j = lambda s, k: k * self.r.uniform(-1, 1, X.shape)
        X[:, 1:-1] += j(X, 0.30 * (xs[1] - xs[0]))[:, 1:-1]
        Z[1:-1] += j(Z, 0.28 * (zs[1] - zs[0]))[1:-1]
        Y = self.height(X, Z)
        Y = np.where(Y < 0.03, -0.14, Y)
        Y[:, -1] = -0.14
        X[:, 0] -= 0.02                                            # a little into the walls: no gap
        Z[0] -= 0.02
        Z[-1] += 0.02
        self.X, self.Y, self.Z = X, Y, Z
        self.S.grid(np.stack([X, Y, Z], -1) - self.o, "coal", dens=0.95, tag="heap", at=self.o, look=self.q, dust=0.0, damp=0.0, dirt=0.3)

    def skin(self, x, z):
        """Height of the real triangles at a point (height() is rounder than they are)."""
        X, Y, Z = self.X, self.Y, self.Z
        for i in range(X.shape[0] - 1):
            for k in range(X.shape[1] - 1):
                for t in (((i, k), (i, k + 1), (i + 1, k + 1)), ((i, k), (i + 1, k + 1), (i + 1, k))):
                    a, b, c = [(X[w], Z[w], Y[w]) for w in t]
                    d = (b[1] - c[1]) * (a[0] - c[0]) + (c[0] - b[0]) * (a[1] - c[1])
                    u = ((b[1] - c[1]) * (x - c[0]) + (c[0] - b[0]) * (z - c[1])) / d
                    v = ((c[1] - a[1]) * (x - c[0]) + (a[0] - c[0]) * (z - c[1])) / d
                    if u >= 0 and v >= 0 and u + v <= 1:
                        return u * a[2] + v * b[2] + (1 - u - v) * c[2]
        return 0.0

    def lump(self, x, z, s, sink=0.3, fresh=0.5):
        y = np.mean([max(self.skin(x + p * s, z + q * s), 0.0) for p, q in ((0, 0), (0.35, 0), (-0.35, 0), (0, 0.35), (0, -0.35))]) + s * (0.42 - sink)
        a = A(1.0, self.r.uniform(0.55, 0.85), self.r.uniform(0.6, 0.95)) * s
        y = min(y, TOP - 0.02 - np.linalg.norm(a) * 0.5)
        self.S.box(A(x, y, z) - self.o, a, "coal", rot=(self.r.uniform(-28, 28), self.r.uniform(0, 360), self.r.uniform(-28, 28)), j=0.17 * s, taper=self.r.uniform(0.55, 0.9), skip="-y",
                   dens=1.0, tag="lump", at=self.o, fresh=fresh, tone=self.r.uniform(-1, 1), look=self.q, dust=0.0, damp=0.0, dirt=0.3)

    def lumps(self):
        q, r = self.q["lumps"], self.r
        x0, x1, z0, z1 = self.q["inside"]
        lo, hi = q["size"]
        size = lambda: lo + (hi - lo) * r.random() ** 2.2
        for _ in range(q["toe"]):                                  # rolled off
            z, s = r.uniform(z0 + 0.3, z1 - 0.3), size() * 1.05
            line = np.linspace(6.0, 8.0, 60)
            foot = line[np.argmax(self.height(line, np.full(60, z)) < 0.05)]
            self.lump(min(foot + r.uniform(-0.25, 0.35), x1 - 0.95 * s), z, s, 0.12, 0.8)
        for _ in range(q["face"]):
            self.lump(r.uniform(5.3, 6.7), r.uniform(z0 + 0.35, z1 - 0.35), size(), 0.25, 1.0)
        n = 0
        while n < q["crown"]:                                      # what breaks the outline
            x, z = r.uniform(x0 + 0.4, 5.2), 71.5 + r.normal(0, 0.75)
            if 0.2 < x < 3.8 or abs(z - 71.5) > 1.8:
                continue
            self.lump(x, z, size(), 0.3, 0.25)
            n += 1

    def shovel(self):
        x, z = self.q["shovel"]
        y = float(self.height(x, z, False))
        up = unit(A(0.34, 1.0, -0.20))                             # leans back towards the road
        foot = A(x, y - 0.17, z) - self.o
        side = unit(np.cross(up, A(0, 0, 1)))
        flat = unit(np.cross(side, up))
        ring = lambda h, w, bow: [foot + up * h + side * w * k + flat * bow * (1 - abs(k)) for k in (-1, -0.45, 0.45, 1)]
        rows = [ring(0.36, 0.105, 0.03), ring(0.30, 0.125, 0.035), ring(0.0, 0.12, 0.02)]
        self.S.grid(rows, "coal", tag="blade", dens=1.6, dust=0, damp=0, dirt=0.3)
        self.S.grid([k[::-1] for k in rows], "coal", tag="blade", dens=1.6, dust=0, damp=0, dirt=0.3)
        self.S.tube([foot + up * 0.24 + flat * 0.03, foot + up * 0.44 + flat * 0.01], [0.026, 0.022], 5, "coal", caps=False, tag="blade", dens=1.3, dust=0, damp=0, dirt=0.3)
        self.S.tube([foot + up * 0.40 + flat * 0.01, foot + up * 0.95 + side * 0.012, foot + up * 1.52], [0.018, 0.018, 0.016], 5, "coal", tag="handle", dens=1.6, dust=0, damp=0, dirt=0.3)

    def walls(self):
        """Where the coal once lay higher: dust on the inside of the walls, seen at the dug end."""
        x0, x1, z0, z1 = self.q["inside"]
        a, b = 4.6, 7.97
        for z, l, r in ((z0 + 0.008, a, b), (z1 - 0.008, b, a)):
            self.S.quad(A(l, 1.985, z) - self.o, A(r, 1.985, z) - self.o, A(r, 0.0, z) - self.o, A(l, 0.0, z) - self.o, "coal", layer="cut", dens=0.55, tag="stain",
                        at=self.o, dust=0, damp=0, dirt=0, decal=paint.stain(self.o))

    def remesh(self, meshes):
        """Broken coal has flat faces; what lies under the ground goes."""
        for key, m in meshes.items():
            if key[1] != "solid":
                continue
            out = []
            for i in range(0, len(m), 3):
                p = [A(*m[i + k][0]) for k in range(3)]
                if max(v[1] for v in p) < 0.0:
                    continue
                g = unit(np.cross(p[2] - p[0], p[1] - p[0]))
                out += [(p[k], unit(0.75 * g + 0.25 * A(*m[i + k][1])), m[i + k][2]) for k in range(3)]
            m[:] = out

    def report(self):
        x = np.linspace(self.q["inside"][0], self.q["inside"][1], 400)
        X, Y, Z = self.X, self.Y, self.Z
        vol = 0.0
        for i in range(X.shape[0] - 1):                            # prisms under the real triangles
            for k in range(X.shape[1] - 1):
                for t in (((i, k), (i, k + 1), (i + 1, k + 1)), ((i, k), (i + 1, k + 1), (i + 1, k))):
                    a, b, c = [A(X[w], max(Y[w], 0), Z[w]) for w in t]
                    vol += abs((b[0] - a[0]) * (c[2] - a[2]) - (c[0] - a[0]) * (b[2] - a[2])) / 2 * (a[1] + b[1] + c[1]) / 3
        t = self.q["tonnesPerM3"]
        edge = np.concatenate([Y[0], Y[-1], Y[:, 0]])
        top = edge[np.concatenate([X[0], X[-1], X[:, 0]]) < 0]
        under = (X > 1.3) & (X < 2.7) & (Z > 69.5)
        c = self.d["conveyor"]
        belt = c["y"][0] + (Z - c["z"][0]) * (c["y"][1] - c["y"][0]) / (c["z"][1] - c["z"][0])
        print("COAL HEAP: %.1f m3, %.0f-%.0f t, skin up to %.2f m, on the walls %.2f-%.2f m, %.2f m or more under the belt, coal at x 6.9: %.2f m"
              % (vol, vol * t[0], vol * t[1], Y.max(), top.min(), top.max(), (belt - Y)[under].min(), self.height(np.full(50, 6.9), np.linspace(69.4, 73.6, 50)).max()))


def coal_heap(S):
    d = json.load(open(WALKS, encoding="utf8"))
    kit.MATS["coal"] = paint.coal
    S.piece("heap")
    h = Heap(S, d)
    h.body()
    h.lumps()
    h.shovel()
    h.walls()
    h.report()
    S.remesh = h.remesh
