"""The roofs of the works canteen and its baths in depot 6 (#1274): tar paper in rolls, patched, turned up under the tin that the walls' shapes
fold over the edge (depot_stolowka_shapes.py roof_edge); on the canteen the kitchen's brick chimney.

  python godot/tools/bake_depot_props.py - roofs_stolowka roofs_laznia

Look only. Sizes: data/depot6/works.json; look: data/depot6/works_roofs.json "stolowka", "laznia". Frame and helpers: depot_works_roofs_shapes.py.
"""
import numpy as np
import depot_canteen_paint as canteen
import depot_works_roofs_paint as paint
from depot_canteen_shapes import A, UP
from depot_foundry_paint import Place
from depot_stolowka_shapes import HANG
from depot_works_roofs_shapes import BASE, Flat, load

LIP = HANG - 0.13                                                  # the tar paper ends here outside the wall, 1 cm under the tin


def stack(c, top, **_):
    return canteen.chimney(c, top)


def ceiling(c, **_):
    """Dark and dry like the plain ceiling it carries on: no moss indoors."""
    return paint.photo("roof_tar", 2, c.u * paint.PPM, c.v * paint.PPM) * 0.85


paint.TAGS.update(stack=stack, ceiling=ceiling)


class Tarred(Flat):
    def make(self):
        d = self.d
        x0, x1, z0, z1 = self.b["rect"]
        at = self.open("roof", Place("N", 0.0, 0.0, foot=0.0, top=8.0))
        self.c = A(at[2], 0, at[4])
        self.under = self.b["h"]
        self.y = self.under + load("works")["roofT"] + 0.005
        # where the plain roof does not reach this wall a higher house stands: no edge there, the tar paper is turned up against it
        self.against = "higher" in d
        self.x = (x0 - LIP, x1 + LIP)
        self.z = (z0 if self.against else z0 - LIP, z1 + LIP)
        self.top(at)
        for x, z, h, tilt, hat in d["vents"]:
            self.vent(A(x, 0, z) - self.c, h, tilt, hat)
        if self.against:
            self.upturn()
            self.close(x0, x1, z0)
        if "stack" in d:
            self.stack(**d["stack"])

    def lie(self, x, z):
        """Height at a place measured from the piece's middle: hollows where water stands, a welt up to the tin at the free edges."""
        x, z = x + self.c[0], z + self.c[2]
        e = min(x - self.x[0], self.x[1] - x, self.z[1] - z, 9.0 if self.against else z - self.z[0])
        if e < 0.01:
            return self.y + 0.022
        k = min(1.0, max(0.0, e - 0.2) / 1.2)
        return self.y + self.d["dip"] * k * (0.5 + 0.35 * np.sin(x * 0.9 + 1.0) * np.cos(z * 0.7) + 0.15 * np.sin(z * 1.9 + x))

    def top(self, at):
        d, (x0, x1), (z0, z1) = self.d, self.x, self.z
        rows = lambda a, b, n, first: np.concatenate([[a] if first else [], np.linspace(a + 0.2 * first, b - 0.2, n), [b]])
        xs, zs = rows(x0, x1, 5, True), rows(z0, z1, max(4, round((z1 - z0) / 2.6)), not self.against)
        P = lambda x, z: (A(x, self.lie(x - self.c[0], z - self.c[2]), z) - self.c, UP, (x - x0, BASE + z - z0))
        mid = lambda x, z: (x - x0, z - z0)

        def mesh(emit):
            for a, b in zip(xs, xs[1:]):
                for e, f in zip(zs, zs[1:]):
                    emit([P(a, e), P(b, e), P(b, f)])
                    emit([P(a, e), P(b, f), P(a, f)])
        s = d["soot"]
        self.face(self.F, (0.0, x1 - x0, BASE, BASE + z1 - z0), "tar", mesh, dens=40, patches=[(*mid(*q[:2]), *q[2:]) for q in d["patches"]], puddles=[(*mid(*q[:2]), q[2]) for q in d["puddles"]],
                  vents=[mid(*q[:2]) for q in d["vents"]], soot=(*mid(*s["at"]), s["r"], *s["wind"]))

    def upturn(self):
        """Tar paper turned up the higher house's wall."""
        us = np.linspace(self.x[0], self.x[1], 7)
        high = [self.r.uniform(0.15, 0.24) for _ in us]
        row = lambda out, up: [A(u, self.y + (h if up is None else up), self.z[0] + out) - self.c for u, h in zip(us, high)]
        self.sheet([row(0.012, None), row(0.03, 0.05)], "strip", (0, 0, 1), 40)
        self.sheet([row(0.03, 0.05), row(0.25, self.d["dip"] + 0.004)], "strip", (0, 1, 0.3), 40)

    def close(self, x0, x1, z0):
        """The plain ceiling begins z = higher + 5 cm (works.json "roofs", INSET): the strip from the wall to it, seen from below."""
        y, z1 = self.under - 0.002, self.d["higher"] + 0.07
        P = lambda x, z: A(x, y, z) - self.c
        self.quad(P(x0, z1), P(x1, z1), P(x1, z0), P(x0, z0), "ceiling", 40, face=-UP)

    def stack(self, at, half, top, fallen):
        """The kitchen's chimney: a square shaft, a crown one brick out with a corner gone, tar paper drawn up round its foot."""
        x, z = at[0] - self.c[0], at[1] - self.c[2]
        y0, y1, o = self.y - 0.02, top - 0.24, dict(top=top)
        c = lambda q, y, k=1.0: A(x + q[0] * half * k, y, z + q[1] * half * k)
        ring = [(-1, -1), (-1, 1), (1, 1), (1, -1)]
        crown = [top - (fallen[1] if i == fallen[0] else 0.0) for i in range(4)]
        for i in range(4):
            a, b, ha, hb = ring[i], ring[(i + 1) % 4], crown[i], crown[(i + 1) % 4]
            out = A(a[0] + b[0], 0, a[1] + b[1]) / 2
            self.sheet([[c(a, y1), c(b, y1)], [c(a, y0), c(b, y0)]], "stack", out, 52, **o)
            self.sheet([[c(a, y1, 1.16), c(b, y1, 1.16)], [c(a, y1), c(b, y1)]], "stack", -UP, 40, **o)
            self.sheet([[c(a, ha, 1.16), c(b, hb, 1.16)], [c(a, y1, 1.16), c(b, y1, 1.16)]], "stack", out, 52, **o)
            self.sheet([[c(a, ha, 1.16), c(b, hb, 1.16)], [c(a, ha, 0.55), c(b, hb, 0.55)]], "stack", UP, 40, **o)
            self.sheet([[c(a, ha, 0.55), c(b, hb, 0.55)], [c(a, y1 - 0.1, 0.5), c(b, y1 - 0.1, 0.5)]], "flue", -out, 20)
            up = [self.y + self.r.uniform(0.14, 0.24) for _ in range(2)]
            self.sheet([[c(a, up[0], 1.03), c(b, up[1], 1.03)], [c(a, self.y + 0.05, 1.06), c(b, self.y + 0.05, 1.06)]], "strip", out, 40)
            self.sheet([[c(a, self.y + 0.05, 1.06), c(b, self.y + 0.05, 1.06)], [c(a, self.y + 0.032, 1.55), c(b, self.y + 0.032, 1.55)]], "strip", UP, 40)
        self.quad(c((-1, -1), y1 - 0.1, 0.5), c((1, -1), y1 - 0.1, 0.5), c((1, 1), y1 - 0.1, 0.5), c((-1, 1), y1 - 0.1, 0.5), "flue", 10, face=UP)


def stolowka(S):
    Tarred(S, "stolowka").build()


def laznia(S):
    Tarred(S, "laznia").build()
