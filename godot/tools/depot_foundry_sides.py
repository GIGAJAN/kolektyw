"""The other walls of depot 6's foundry (#1018): west, south and east, each its own set (its own picture, so one wall can be baked
again without the others). Built from the helpers of depot_foundry_shapes.py; that file explains frames, pictures and depth.

Every wall is modelled as you see it from outside: x = metres from its left end, y up, z out of its face. remesh takes `mid` and
`low` off so that the numbers fit the .bin; shells.json "skins" stands the piece there again ("at") and turns it ("out" = its side).
What happened to a wall (smoke, water, rust): its paint.Place beside it. Map metres of a spot: west z = 109 + x, south
x = -30 - x (hall) and -22 - x (annex), east z = 131 - x (annex) and 138 - x (upper wall, furnace house).
"""
import numpy as np
from cellar_props_kit import MATS
from depot_canteen_shapes import A, UP, rect
import depot_foundry_paint as paint
from depot_foundry_paint import Place
from depot_foundry_shapes import BAYS, COURSE, DENS, EAVE, GLASS, HALF, HW, OUT, PIERS, REACH, Foundry, Window, course, patch

MATS["foundry"] = paint.foundry
CORNICE = (13.7, 14.0)


class Sides(Foundry):
    LEDGES = 2.6

    def begin(self, piece, *place):
        Foundry.begin(self, piece, *place)
        self.solid((0, -50.01, 0), (0.01, -50, 0.01))              # the kit wants every piece to have something that shades it; this is out of reach

    def spots(self, gone, strips):
        """Patches of fallen brick (u, y, width, height, depth); each keeps to the strip of plain wall it lies in: (u0, u1, y0, y1)."""
        out = []
        for u, y, w, h, deep in gone:
            fit = [s for s in strips if s[0] < u < s[1] and s[2] < y - h / 2 and y + h / 2 < s[3]]
            assert fit, "no plain wall round %s" % ((u, y, w, h),)
            lo, hi = max(s[0] for s in fit), min(s[1] for s in fit)
            out.append((patch(self.r, u, y, w, h, lo + 0.03, hi - 0.03), deep))
        return out

    def strips(self, x0, x1, y0, y1, holes):
        """The plain wall of a bay: beside its openings (u0, u1, y0, y1), above and below them."""
        holes = sorted(holes)
        out, x = [], x0
        for a, b, _, _ in holes:
            out.append((x, a, y0, y1))
            x = b
        out.append((x, x1, y0, y1))
        for a, b, c, d in holes:
            out += [(x0, x1, y0, c - 0.12), (x0, x1, d + 0.3, y1)] if len(holes) == 1 else [(a - 0.5, b + 0.5, y0, c - 0.12), (a - 0.5, b + 0.5, d + 0.3, y1)]
        return out

    def plain(self, x0, x1, y0, y1, ws, gone, near=None, outline=None, holes=(), **o):
        """A bay with its windows and patches; the foot goes a little into the ground."""
        bite = lambda w, k: max([0.0] + [q[3] + 0.03 for q in w.notches if q[0] == k])
        openings = [(w.u0 - bite(w, 0), w.u1 + bite(w, 1), w.y0, w.y1 + w.rise) for w in ws] + [(min(p[0] for p in h), max(p[0] for p in h), min(p[1] for p in h), max(p[1] for p in h)) for h, _ in holes]
        caps = self.spots([q for q in gone if x0 < q[0] < x1], self.strips(x0, x1, y0, y1, openings))
        self.bay(outline or rect(x0, x1, y0, y1), (x0 - 1 / 32, x1 + 1 / 32, y0 - 0.0125 if y0 < 0 else y0, y1 + 1 / 32), ws, caps, ws if near is None else near, holes, **o)

    def band(self, a, b, y0, y1, mid, up, low, d=(0.06, 0.12), hidden=()):
        """Two courses of brick from a to b, the upper one further out; up, low = where bricks of them are gone."""
        free = lambda gaps: [(p, q) for p, q in zip([a] + [g[1] for g in gaps], [g[0] for g in gaps] + [b]) if q - p > 0.05]
        for p, q in free(low):
            self.course(p, q, y0, mid, d[0], a, b, hidden)
        for p, q in free(up):
            self.course(p, q, mid, y1 + self.r.uniform(-0.006, 0.006), d[1], a, b, hidden)
        self.solid((a, y0, 0.0), (b, y1, d[1] - 0.01))

    def end(self, u, y0, y1, side, **o):
        """The end of a wall that stops in the open: side -1 = its left end, 1 = its right end."""
        P = [A(u, y1, REACH), A(u, y1, 0), A(u, y0, 0), A(u, y0, REACH)]
        self.quad(*(P if side < 0 else P[::-1]), "worn", DENS, face=(side, 0, 0), **o)

    # -- rain gear
    def gutter(self, runs, r=0.075):
        """Half-round gutters: each run a list of (u, y, out). They sag, tilt outwards and end where a piece came down."""
        ang = np.linspace(0, np.pi, 5)
        for run in runs:
            outer = [[A(u, y - np.sin(a) * r, d - np.cos(a) * r) for u, y, d in run] for a in ang]
            self.sheet(outer, "pipe", (0, -0.7, 0.7), 40)
            for (u, y, d), sg in ((run[0], -1), (run[-1], 1)):       # end plates
                g = lambda k: A(u, y - np.sin(ang[k]) * r, d - np.cos(ang[k]) * r)
                self.quad(g(0), g(4), g(3), g(1), "pipe", 40, face=(sg, 0, 0))
            self.sheet([[p + UP * 0.012 for p in row] for row in outer[::-1]], "flue", (0, 1, 0), 16)

    def pipe(self, pts, r=0.06, hooks=(), bare=()):
        """A downpipe through pts (u, y, out), its hooks still holding it, and hooks with nothing in them."""
        self.tube([self.F.flat(*q) for q in pts], [r + 0.004] + [r] * (len(pts) - 2) + [r + 0.006], 6, "pipe", caps=False)
        self.tube([self.F.flat(*q) for q in pts[::-1][:2]], r - 0.01, 6, "flue", caps=False, dens=20)
        for u, y, t in hooks:
            self.block(self.F, u, y, 0.0, 0.17, 0.035, 0.17, "iron", tilt=t, dens=36)
        for u, y, t in bare:
            self.block(self.F, u, y, 0.0, 0.13, 0.03, 0.07, "iron", tilt=t, dens=36)

    def tie(self, u, y, tilt=0.0):
        """The anchor plate of an iron tie that holds the walls together: a cross of flat bar with its nut."""
        for k in (45, -45):
            self.block(self.F, u, y - 0.03, 0.0, 0.62, 0.06, 0.03 if k > 0 else 0.036, "iron", tilt=k + tilt, dens=40)
        self.block(self.F, u, y - 0.05, 0.03, 0.1, 0.1, 0.05, "iron", tilt=20 + tilt, dens=40)


# ------------------------------------------------------------------------------------------------------------------ west

WEST = Place("W", -46.0, 109.0, top=14.0, shift=40.0,
             smoke=[(11.0, 13.2, 11.2, 1.7, 0.8), (22.6, 25.4, 11.1, 2.3, 0.95), (17.2, 18.4, 11.2, 1.1, 0.6), (22.55, 23.4, 6.2, 1.6, 0.7), (6.5, 7.4, 8.4, 1.2, 0.5)],
             # below the hole in the gutter (19.6..22.6), the broken downpipe (30.1), the ends of the sills, the gaps in the cornice
             runs=[(19.75, 13.7, 7.5, 0.26, 1.0), (20.35, 13.7, 11.8, 0.34, 1.0), (22.35, 13.7, 5.0, 0.22, 1.0), (30.05, 6.6, 6.4, 0.30, 1.0), (29.7, 6.3, 4.4, 0.2, 0.9), (1.15, 13.6, 4.8, 0.2, 0.9), (2.2, 13.5, 2.6, 0.16, 0.8),
                   (8.0, 13.6, 3.4, 0.2, 0.9), (9.9, 13.6, 2.2, 0.16, 0.8), (14.2, 13.6, 6.0, 0.2, 0.9), (26.0, 13.6, 4.2, 0.2, 0.9), (28.6, 13.6, 2.0, 0.18, 0.8),
                   (4.45, 1.9, 1.7, 0.15, 0.9), (7.5, 1.9, 1.5, 0.14, 0.9), (10.5, 1.9, 1.6, 0.14, 0.9), (13.4, 1.9, 1.7, 0.15, 0.9), (16.55, 1.9, 1.2, 0.13, 0.8), (22.5, 1.9, 1.7, 0.15, 0.9), (25.4, 1.9, 1.5, 0.15, 0.9)],
             rust=((30.13, 11.6, 1.0, 0.05), (30.13, 8.9, 1.4, 0.05), (30.12, 3.4, 1.0, 0.05), (30.1, 1.6, 0.8, 0.05), (1.3, 10.4, 1.1, 0.04), (1.3, 5.2, 0.9, 0.05), (15.9, 5.35, 1.6, 0.05), (16.1, 5.35, 1.1, 0.04),
                   (5.0, 1.86, 0.8, 0.05), (11.6, 1.86, 1.0, 0.06), (12.8, 1.86, 0.6, 0.05), (23.4, 1.86, 1.1, 0.06), (24.7, 1.86, 0.7, 0.05), (9.0, 12.7, 1.9, 0.06), (21.0, 12.7, 2.3, 0.07), (27.0, 12.7, 1.6, 0.06), (3.0, 12.7, 1.5, 0.06)))


class West(Sides):
    SEED = 1019

    def make(self):
        self.begin("west", WEST, 31.0, 15.5, 7.0)
        P = [3.0, 9.0, 15.0, 21.0, 27.0]
        c = course
        # panes: o whole, c cracked, g smashed, p paper or paint behind it, s sheet over it
        a = Window("w1", 6.0, 3.0, 2.0, 11.0, 0.35, 3, 10, "ooo opo coo oog ooo poo ppo opo ooc ooo", 31)
        b = Window("w2", 12.0, 3.0, 2.0, 11.0, 0.35, 3, 10, "ggo ogo oco ssg ssp ssc goo oog ogg gco", 32)
        d = Window("w3", 18.0, 3.0, 2.0, 11.0, 0.35, 3, 10, "ogo ooc cop goo ooo oog ooo ooo ooo ooo", 33)
        e = Window("w4", 24.0, 3.0, 2.0, 11.0, 0.35, 3, 10, "ggg cgg ogo gog ooc gpp gcp oss gss ogc", 34)
        a.notches = [(0, c(4.7), c(5.1), HALF)]
        b.notches = [(1, c(7.5), c(8.2), HALF), (0, c(2.6), c(3.0), 2 * HALF), (0, c(3.0), c(3.5), HALF)]
        d.notches = [(0, c(8.9), c(9.3), HALF)]
        e.notches = [(1, c(2.1), c(2.6), 2 * HALF), (1, c(2.6), c(3.3), HALF), (0, c(9.6), c(10.1), 2 * HALF), (1, c(6.6), c(6.9), HALF)]
        a.lost, b.lost, d.lost, e.lost = (), (2, 3), (6,), (0, 4, 5)
        b.lone, e.lone = (7,), (2, 5)
        a.ends, b.ends, d.ends, e.ends = [(-0.1, 3.1)], [(-0.1, 0.5), (0.8, 2.3)], [(-0.1, 1.9), (2.2, 3.1)], [(0.3, 1.3), (1.75, 2.75)]
        b.tin = [(-0.03, 6, -0.03, 2.05, 2.75, -1.2, 1)]
        e.tin = [(0.97, 9, -0.12, 2.0, 1.75, 2.5, 3)]
        d.fill = [(0.0, 0.5, 5.35), (0.5, 1.25, 5.6), (1.25, 1.75, 5.25), (1.75, 2.25, 4.7), (2.25, 3.0, 4.35)]
        self.windows = W = [a, b, d, e]
        gone = [(1.5, 0.7, 1.7, 0.8, -0.06), (0.55, 12.4, 0.9, 1.1, -0.06), (8.1, 6.5, 0.55, 1.2, -0.05), (7.2, 12.5, 1.2, 0.5, -0.05),
                (12.4, 0.75, 2.0, 0.75, -0.06), (18.7, 0.8, 1.2, 0.5, -0.05), (18.4, 12.6, 1.5, 0.6, -0.05),
                (20.15, 6.9, 0.7, 2.3, -0.07), (20.1, 11.3, 0.7, 1.3, -0.06), (25.1, 12.5, 1.1, 0.55, -0.05), (26.1, 4.1, 0.6, 0.8, -0.05), (29.4, 4.6, 1.6, 1.5, -0.07), (30.0, 0.75, 1.3, 0.9, -0.06)]
        edge = [0.0] + [v for p in P for v in (p - HW, p + HW)] + [31.0]
        bays = list(zip(edge[::2], edge[1::2]))
        for i, (x0, x1) in enumerate(bays):
            ws = [w for w in W if x0 < w.u0 < x1]
            self.plain(x0, x1, -0.05, EAVE, ws, gone, W)
            up, low = [([(1.0, 1.5)], [(1.05, 1.3)]), ([(3.4, 3.7), (7.7, 8.25)], []), ([(9.6, 10.1), (13.9, 14.5)], [(9.7, 9.95)]), ([(19.5, 20.7)], [(19.8, 20.7), (17.2, 17.5)]), ([(21.3, 22.6), (25.8, 26.2)], [(21.3, 21.9)]), ([(28.4, 28.9)], [(30.1, 30.5)])][i]
            self.band(x0, x1, *CORNICE, 13.83, up, low, hidden=edge[1:-1])
        for w in W:
            self.window(w)
        for i, spots in enumerate(([(1, 0.6, 4), (0, 6.1, 3), (1, 12.0, 4)], [(0, 0.35, 5), (1, 3.9, 6)], [(1, 1.0, 3), (1, 10.2, 5)], [(0, 0.8, 7), (1, 2.4, 3)],
                                   [(1, 0.4, 6), (0, 4.2, 4), (0, 11.5, 3)])):
            self.pilaster(i, P[i], EAVE, spots)
        for x, y, t in ((1.35, 12.75, 4), (28.9, 7.35, 3)):
            self.tie(x, y, t)
        y = 13.93                                                  # the gutter hangs from the eave; one piece came down, its neighbours droop
        self.gutter([[(0.0, y, 0.37), (5.0, y - 0.03, 0.38), (10.0, y + 0.01, 0.37), (15.0, y - 0.04, 0.38), (18.0, y - 0.10, 0.40), (19.6, y - 0.34, 0.45)],
                     [(22.6, y - 0.24, 0.44), (24.2, y - 0.07, 0.39), (27.5, y - 0.02, 0.37), (31.0, y - 0.05, 0.37)]])
        u = 30.1
        self.pipe([(u, 13.9, 0.37), (u, 13.62, 0.36), (u + 0.02, 13.2, 0.13), (u + 0.02, 9.6, 0.11), (u - 0.02, 7.3, 0.11), (u - 0.22, 6.5, 0.26)], hooks=((u, 11.6, 3), (u, 8.9, -5)), bare=((u, 3.4, 10), (u - 0.02, 1.6, -8)))
        for y, t in ((10.4, 6), (5.2, -14)):                       # and where another one was stolen long ago
            self.block(self.F, 1.3, y, 0.0, 0.13, 0.03, 0.07, "iron", tilt=t, dens=36)


def west(S):
    West(S).build()


# ------------------------------------------------------------------------------------------------------------------ south

def shed(u):
    """The top of the annex's roof slab at its south end: 9.0 m 0.3 m outside the low wall, 9.8 m at the hall."""
    return 9.0 + (u + 0.3) * 0.8 / 8.3


SLAB = 0.25
SOUTH = Place("S", 109.0, -30.0, turn=63.0, top=18.5, slope=paint.gable, shift=80.0,
              smoke=[(7.2, 9.5, 12.9, 1.0, 0.75), (13.2, 14.8, 13.0, 0.8, 0.6), (7.4, 9.3, 17.4, 1.2, 0.8), (6.5, 7.6, 9.0, 1.7, 0.7), (8.6, 9.5, 5.6, 1.5, 0.65)],
              runs=[(15.1, 13.6, 9.5, 0.36, 1.0), (14.95, 13.6, 5.0, 0.2, 0.9), (11.05, 13.6, 5.0, 0.2, 0.9), (10.2, 13.6, 2.4, 0.2, 0.8), (5.4, 13.6, 7.0, 0.22, 1.0), (6.0, 13.6, 2.0, 0.16, 0.8), (3.0, 13.6, 0.8, 0.25, 0.8), (0.9, 13.6, 4.6, 0.16, 0.9),
                    (1.25, 1.45, 1.3, 0.14, 0.9), (3.5, 1.45, 1.4, 0.15, 0.9), (6.6, 1.45, 1.4, 0.15, 0.9), (9.4, 1.45, 1.4, 0.14, 0.9), (12.5, 1.45, 1.2, 0.13, 0.9), (14.8, 1.45, 1.4, 0.15, 0.9), (3.4, 15.5, 1.2, 0.2, 0.9), (12.3, 15.6, 1.5, 0.22, 0.9), (8.1, 14.2, 0.5, 0.3, 0.7)],
              rust=((1.05, 12.4, 1.6, 0.05), (5.3, 12.4, 2.0, 0.06), (11.0, 12.4, 1.3, 0.05), (7.1, 1.38, 0.9, 0.06), (8.6, 1.38, 0.7, 0.05), (13.4, 1.38, 0.8, 0.05), (2.1, 1.38, 0.6, 0.05)))
ANNEX_S = Place("S", 109.0, -22.0, turn=63.0, top=9.4, slope=shed, shift=120.0,
                smoke=[(3.4, 4.7, 7.2, 1.1, 0.7)], runs=[(0.45, 8.7, 6.0, 0.25, 1.0), (6.6, 9.3, 3.2, 0.2, 0.9), (3.2, 1.45, 1.3, 0.14, 0.9), (4.8, 1.45, 1.3, 0.14, 0.9)],
                rust=((1.7, 6.0, 1.3, 0.05), (4.3, 1.38, 0.8, 0.05)))


class South(Sides):
    SEED = 1020

    def make(self):
        c = course
        self.begin("south", SOUTH, 16.0, 8.0, 9.0)
        a = Window("s1", 2.35, 2.4, 1.5, 12.6, 0.35, 3, 12, "oco ooo pop ogo oop coo ooo goo oog ooo ooo ooo", 41)
        m = Window("s2", 8.0, 3.0, 1.5, 12.6, 0.35, 3, 12, "gog ggo oco ogg oog gco ogg ssg ssg cgo gog ggc", 42)
        e = Window("s3", 13.65, 2.4, 1.5, 12.6, 0.35, 3, 12, "ogo ooc oso oog ppo cpo ogo oog oco ogo goo occ", 43)
        a.notches = [(1, c(5.8), c(6.2), HALF)]
        m.notches = [(0, c(1.6), c(2.2), 2 * HALF), (0, c(2.2), c(2.75), HALF), (1, c(7.6), c(8.3), HALF)]
        e.notches = [(1, c(3.0), c(3.6), HALF)]
        a.lost, m.lost, e.lost = (6,), (0, 3, 4), ()
        m.lone, e.lone = (2, 9), (5,)
        a.ends, m.ends, e.ends = [(-0.1, 1.0), (1.3, 2.5)], [(0.2, 1.1), (2.0, 3.1)], [(-0.1, 2.5)]
        a.fill = [(0.0, 0.7, 5.0), (0.7, 1.6, 5.35), (1.6, 2.1, 5.1), (2.1, 2.4, 4.8)]
        m.tin = [(-0.02, 9, -0.06, 2.05, 1.95, 2.0, 0)]
        e.tin = [(0.72, 3, 0.06, 0.95, 0.8, -5.0, 3)]
        self.windows = W = [a, m, e]
        gone = [(0.9, 3.4, 0.45, 0.8, -0.04), (3.85, 9.3, 0.35, 1.0, -0.05), (5.5, 4.0, 0.9, 1.4, -0.06), (10.5, 0.75, 1.3, 0.9, -0.06), (10.6, 6.9, 0.7, 0.6, -0.04), (15.12, 7.4, 0.4, 2.2, -0.07), (15.1, 10.9, 0.4, 0.8, -0.05)]
        for (x0, x1), up, low in zip(BAYS, ([(2.7, 3.4)], [(5.2, 6.2), (9.9, 10.5)], [(14.6, 15.4), (12.6, 12.9)]), ([], [(5.4, 5.9)], [(14.8, 15.4)])):
            self.plain(x0, x1, -0.05, EAVE, [w for w in W if x0 < w.u0 < x1], gone, W)
            self.band(x0, x1, *CORNICE, 13.83, up, low, hidden=(x0, x1))
        for w in W:
            self.window(w)
        lost = [(2.85, 3.95, 0.04, 0.12), (7.35, 8.0, 0.16, 0.05), (8.0, 8.55, 0.03, 0.12), (12.0, 13.1, 0.08, 0.03), (14.2, 14.75, 0.05, 0.14)]
        gable = [(patch(self.r, *q[:4], 0.7, 15.3), q[4]) for q in [(3.35, 15.0, 1.3, 0.8, -0.06), (12.4, 14.85, 1.5, 0.95, -0.06), (6.0, 16.45, 0.7, 0.5, -0.04), (10.2, 15.2, 0.8, 1.1, -0.05)]]
        self.gable(gable, lost, [0.6, 1.2, 2.0, 4.1, 4.7, 5.6, 6.4, 6.9, 9.0, 9.7, 10.4, 11.3, 11.9, 13.6, 15.1, 15.4], (1, 6, 7), ((0, 2), (2, 2), (1, 0)))
        for i, spots in enumerate(([(1, 0.6, 4), (0, 10.4, 4)], [(0, 0.4, 4), (1, 4.6, 6), (0, 12.2, 3)], [(1, 0.3, 3), (0, 7.5, 5), (1, 14.0, 4)], [(1, 0.5, 9), (0, 3.7, 3), (1, 6.8, 5), (0, 12.6, 4)])):
            self.pier(i, PIERS[i], spots, stump=3)
        for u, y, t in ((1.05, 12.95, 5), (11.0, 12.95, 9)):
            self.tie(u, y, t)

        self.begin("south_annex", ANNEX_S, 8.0, 4.0, 0.0)
        w = Window("s4", 4.0, 1.8, 1.5, 7.0, 0.35, 3, 6, "ogo gco ssg ssg cgo ogo", 44)
        w.notches, w.lost, w.ends = [(1, c(1.9), c(2.4), HALF)], (1, 2), [(-0.1, 0.9)]
        w.tin = [(-0.02, 4, -0.05, 1.3, 1.9, 1.5, 2)]
        top = [(8.0, shed(8.0) - SLAB), (0.0, shed(0.0) - SLAB)]
        self.plain(0.0, 8.0, -0.05, 9.6, [w], [(1.2, 0.7, 1.4, 0.7, -0.05), (0.7, 7.6, 0.8, 1.1, -0.06), (6.6, 4.3, 0.8, 1.6, -0.06)], outline=[(0.0, -0.05), (8.0, -0.05)] + top)
        self.window(w)
        self.tie(1.7, 6.3, -7)


def south(S):
    South(S).build()


# ------------------------------------------------------------------------------------------------------------------ east

ANNEX_E = Place("E", -22.0, 131.0, turn=109.0, top=9.0, shift=160.0, hot=(-2.0, 11.0, 7.0, 0.95),
                smoke=[(9.2, 10.4, 7.2, 1.0, 0.7), (5.9, 7.0, 2.4, 1.6, 0.6), (16.0, 16.8, 5.0, 1.2, 0.6)],
                runs=[(21.4, 8.6, 5.5, 0.24, 1.0), (14.2, 8.6, 6.2, 0.22, 1.0), (12.0, 8.6, 2.8, 0.18, 0.9), (4.9, 8.6, 1.4, 0.2, 0.8), (7.9, 8.6, 5.0, 0.24, 1.0), (2.7, 1.45, 1.3, 0.14, 0.9), (4.3, 1.45, 1.3, 0.14, 0.9), (9.2, 1.45, 1.3, 0.14, 0.9), (10.8, 1.45, 1.3, 0.14, 0.9), (15.2, 1.45, 1.3, 0.14, 0.9), (16.8, 1.45, 1.3, 0.14, 0.9)],
                rust=((5.72, 2.3, 1.6, 0.06), (7.1, 2.3, 1.2, 0.05), (7.6, 6.3, 1.4, 0.05), (21.3, 5.0, 1.2, 0.05), (21.3, 2.2, 0.9, 0.05), (10.3, 1.38, 0.8, 0.05), (16.2, 1.38, 0.7, 0.05)))
UPPER = Place("E", -29.8, 138.0, turn=110.0, foot=9.0, top=14.0, shift=200.0, hot=(4.0, 13.0, 9.0, 1.0),
              smoke=[(12.0, 14.0, 13.1, 0.8, 0.9), (18.4, 19.4, 13.1, 0.7, 0.7)],
              runs=[(9.6, 13.7, 3.6, 0.2, 1.0), (16.2, 13.7, 4.0, 0.24, 1.0), (22.2, 13.7, 3.0, 0.2, 0.9), (27.7, 13.7, 3.8, 0.26, 1.0), (12.0, 10.3, 1.0, 0.14, 0.9), (14.0, 10.3, 1.0, 0.14, 0.9), (18.0, 10.3, 0.9, 0.14, 0.9), (20.0, 10.3, 0.9, 0.14, 0.9), (24.0, 10.3, 0.9, 0.14, 0.9), (26.0, 10.3, 0.9, 0.14, 0.9)],
              rust=((12.6, 10.25, 0.6, 0.05), (19.5, 10.25, 0.6, 0.05), (25.3, 10.25, 0.6, 0.05), (16.0, 12.3, 1.2, 0.05)))
SHORT = Place("E", -30.0, 140.0, turn=110.0, top=14.0, shift=240.0, runs=[(1.0, 13.6, 6.0, 0.3, 1.0), (1.6, 13.6, 2.5, 0.2, 0.8)])
STEP = Place("S", 130.8, -24.0, turn=101.0, foot=9.0, top=11.0, shift=280.0, hot=(1.5, 11.5, 3.0, 0.9))
MELT_E = Place("E", -24.0, 138.0, turn=114.0, top=11.0, shift=320.0, hot=(4.8, 12.0, 6.5, 1.0), runs=[(5.6, 10.8, 6.5, 0.28, 1.0), (6.3, 10.8, 3.6, 0.2, 0.9), (1.2, 10.8, 4.0, 0.2, 0.9)], rust=((2.4, 8.1, 1.6, 0.06), (5.0, 8.1, 1.1, 0.05)))
MELT_N = Place("N", 138.0, -30.0, top=11.0, shift=360.0, hot=(4.5, 12.5, 6.0, 0.9), runs=[(0.5, 10.8, 5.0, 0.24, 1.0), (3.6, 10.8, 2.6, 0.2, 0.9)], rust=((3.0, 8.3, 1.4, 0.06),))
ANNEX_N = Place("N", 131.0, -24.0, top=8.95, shift=400.0, hot=(0.0, 10.0, 4.5, 0.9), runs=[(0.3, 8.7, 6.0, 0.3, 1.0)])
LANTERN = Place("W", -39.5, 112.0, top=18.9, shift=440.0)
DOOR = (5.8, 7.0, 2.2)


class East(Sides):
    SEED = 1021

    def make(self):
        self.annex()
        self.upper()
        self.furnace_house()
        self.lantern()

    def annex(self):
        c, top = course, 8.77                                      # the wall goes up to the underside of the roof slab
        self.begin("annex_east", ANNEX_E, 22.0, 11.0, 0.0)
        P = [1.0, 13.0, 19.0]
        a = Window("e1", 3.5, 1.8, 1.5, 7.0, 0.35, 3, 6, "ooo opo coo oog pop ogo", 51)
        b = Window("e2", 10.0, 1.8, 1.5, 7.0, 0.35, 3, 6, "gog ogc ggo oog cog ogg", 52)
        d = Window("e3", 16.0, 1.8, 1.5, 7.0, 0.35, 3, 6, "oco goo ooo ooo ooo ooo", 53)
        a.notches, b.notches, d.notches = [(1, c(6.2), c(6.6), HALF)], [(0, c(1.6), c(2.1), 2 * HALF), (1, c(4.6), c(5.2), HALF)], [(0, c(5.7), c(6.0), HALF)]
        a.lost, b.lost, d.lost = (), (4, 5), (0,)
        b.lone = (3,)
        a.ends, b.ends, d.ends = [(-0.1, 1.9)], [(0.7, 1.9)], [(-0.1, 0.6), (0.95, 1.9)]
        d.fill = [(0.0, 0.6, 4.9), (0.6, 1.2, 4.55), (1.2, 1.8, 4.75)]
        a.tin = [(0.55, 5, -0.04, 1.28, 0.98, -2.5, 1)]
        self.windows = W = [a, b, d]
        door = [(DOOR[0], -0.05), (DOOR[1], -0.05), (DOOR[1], DOOR[2]), (DOOR[0], DOOR[2])]
        gone = [(7.9, 2.2, 0.9, 1.1, -0.06), (7.8, 7.5, 1.6, 0.8, -0.06), (11.9, 0.7, 1.1, 0.8, -0.06), (14.2, 3.0, 0.9, 1.3, -0.06), (18.0, 7.7, 0.8, 0.8, -0.05), (20.9, 1.0, 1.2, 1.3, -0.07), ]
        edge = [0.0] + [v for p in P for v in (p - HW, p + HW)] + [22.0]
        for i, (x0, x1) in enumerate(zip(edge[::2], edge[1::2])):
            ws = [w for w in W if x0 < w.u0 < x1]
            if x0 < DOOR[0] < x1:                                  # the door is a notch in the lower edge
                near = [(w.u0 - 0.28, w.u1 + 0.28, w.y0, w.y1 + w.rise) for w in ws] + [(door[0][0], door[1][0], 0.2, DOOR[2])]
                caps = self.spots([q for q in gone if x0 < q[0] < x1], self.strips(x0, x1, -0.05, top, near))
                outline = [(x0, -0.05), door[0], door[3], door[2], door[1], (x1, -0.05), (x1, top), (x0, top)]
                self.bay(outline, (x0 - 1 / 32, x1 + 1 / 32, -0.0625, top + 1 / 32), ws, caps, W)
            else:
                self.plain(x0, x1, -0.05, top, ws, gone, W)
            up, low = [([], []), ([(4.4, 5.5), (9.8, 10.2)], [(4.7, 5.2)]), ([(13.9, 14.8)], []), ([(20.4, 20.7)], [(21.4, 22.0)])][i]
            self.band(x0, x1, 8.48, 8.72, 8.6, up, low, (0.04, 0.09), hidden=edge[1:-1])
        for w in W:
            self.window(w)
        for i, spots in enumerate(([(1, 0.5, 5), (0, 5.2, 3)], [(0, 0.4, 7), (1, 3.3, 3), (0, 6.6, 4)], [(1, 1.3, 4), (0, 4.4, 3)])):
            self.pilaster(i, P[i], 8.74, spots)
        # the door: sides of worn brick, a rusty rail for a lintel, a step
        x0, x1, h = DOOR
        for u, s in ((x0, 1), (x1, -1)):
            P4 = [A(u, h, 0), A(u, h, REACH), A(u, 0, REACH), A(u, 0, 0)]
            self.quad(*(P4 if s > 0 else P4[::-1]), "worn", DENS, face=(s, 0, 0), more=0.3)
        self.quad(A(x0, h, 0), A(x1, h, 0), A(x1, h, REACH), A(x0, h, REACH), "iron", 48, face=(0, -1, 0))
        self.bar((x0 - 0.22, h, 0.0), (x1 + 0.2, h + 0.1, 0.05), "iron", "k", dens=48)
        self.tie(7.6, 6.6, 6)
        y = 8.86                                                   # gutter: hangs by one hook at the furnace end, gone beyond the door
        self.gutter([[(0.3, y - 0.55, 0.47), (1.6, y - 0.22, 0.42), (3.4, y - 0.04, 0.38), (7.0, y - 0.03, 0.38)], [(12.6, y - 0.16, 0.42), (14.0, y, 0.37), (18.0, y - 0.03, 0.38), (22.0, y - 0.01, 0.37)]])
        u = 21.3
        self.pipe([(u, y - 0.02, 0.37), (u, 8.4, 0.3), (u, 8.0, 0.12), (u, 5.3, 0.11), (u + 0.03, 3.4, 0.12), (u + 0.1, 2.6, 0.2)], hooks=((u, 7.2, 4), (u, 5.0, -3)), bare=((u, 2.2, 9), (u, 0.9, -12)))

    def upper(self):
        """The hall's wall over the lower roofs. Its lowest part lies under those roofs and closes them."""
        c = course
        self.begin("upper", UPPER, 29.0, 14.5, 11.0)
        a = Window("u1", 13.0, 2.4, 10.4, 13.0, 0.0, 3, 3, "ggo cgg ogs", 61)
        b = Window("u2", 19.0, 2.4, 10.4, 13.0, 0.0, 3, 3, "ogc sso sso", 62)
        d = Window("u3", 25.0, 2.4, 10.4, 13.0, 0.0, 3, 3, "ooc pog ogo", 63)
        a.notches, d.notches = [(1, c(10.5), c(11.0), 2 * HALF), (1, c(11.0), c(11.4), HALF)], [(0, c(12.0), c(12.5), HALF)]
        a.lost, b.lost, d.lost = (5, 6, 7, 8), (17,), (11, 12)
        a.lone = (1,)
        a.ends, b.ends, d.ends = [(0.6, 1.6)], [(-0.1, 2.5)], [(-0.1, 0.9), (1.2, 2.5)]
        a.tin = [(1.55, 3, -0.04, 0.95, 0.95, 4.0, 1)]
        b.tin = [(-0.03, 3, -0.05, 1.7, 1.85, -1.5, 2)]
        self.windows = W = [a, b, d]
        gone = [(2.6, 12.2, 1.3, 0.8, -0.06), (16.2, 12.5, 1.0, 1.4, -0.06), (27.7, 12.6, 1.1, 1.0, -0.06)]
        outline = [(0.0, 11.0), (7.0, 11.0), (7.0, 9.0), (29.0, 9.0), (29.0, EAVE), (0.0, EAVE)]
        self.plain(0.0, 29.0, 9.0, EAVE, W, gone, outline=outline)
        self.quad(A(7.0, 9.0, 0), A(29.0, 9.0, 0), A(29.0, 9.0, REACH), A(7.0, 9.0, REACH), "under", 24, face=(0, -1, 0))
        self.end(0.0, 11.0, EAVE, -1)
        self.end(29.0, 9.0, EAVE, 1)
        self.band(0.0, 29.0, *CORNICE, 13.83, [(2.9, 3.6), (9.4, 10.6), (15.9, 16.6), (22.0, 22.3), (27.4, 28.4)], [(9.8, 10.3), (27.7, 28.1)], (0.04, 0.08))
        for w in W:
            self.window(w)
        self.begin("short", SHORT, 2.0, 1.0, 7.0)
        self.plain(0.0, 2.0, -0.05, EAVE, [], [(1.0, 0.7, 1.0, 0.8, -0.05), ])
        self.band(0.0, 2.0, *CORNICE, 13.83, [(0.6, 1.0)], [], (0.06, 0.1))
        self.begin("step", STEP, 5.8, 2.9, 0.0)
        self.plain(0.0, 5.8, 9.0, 11.0, [], [(3.6, 10.4, 1.0, 0.5, -0.05)])
        self.quad(A(0, 9.0, 0), A(5.8, 9.0, 0), A(5.8, 9.0, REACH), A(0, 9.0, REACH), "under", 24, face=(0, -1, 0))
        self.end(0.0, 9.0, 11.0, -1)

    def furnace_house(self):
        self.begin("melt_east", MELT_E, 7.0, 3.5, 0.0)
        self.plain(0.0, 7.0, -0.05, 11.0, [], [(1.3, 0.7, 1.2, 0.7, -0.05), (5.7, 9.4, 1.5, 1.2, -0.07), (4.6, 4.6, 1.0, 1.3, -0.06), ])
        self.band(0.0, 7.0, 10.66, 10.92, 10.79, [(4.9, 6.1)], [(5.3, 5.8)], (0.05, 0.1))
        self.tie(2.4, 8.4, 5)
        self.tie(5.0, 8.4, -9)
        self.begin("melt_north", MELT_N, 6.0, 3.0, 0.0)
        self.plain(0.0, 6.0, -0.05, 11.0, [], [(0.9, 3.0, 1.1, 1.5, -0.06), (4.4, 7.8, 1.0, 0.7, -0.05), (1.3, 9.7, 1.4, 0.8, -0.06)])
        self.band(0.0, 6.0, 10.66, 10.92, 10.79, [(0.5, 1.9)], [(0.8, 1.4)], (0.05, 0.1))
        self.tie(3.0, 8.6, 7)
        self.begin("annex_north", ANNEX_N, 2.0, 1.0, 0.0)
        top = lambda u: shed(2.0 - u) - SLAB
        self.plain(0.0, 2.0, -0.05, 9.05, [], [(1.1, 0.8, 0.9, 0.9, -0.05)], outline=[(0.0, -0.05), (2.0, -0.05), (2.0, top(2.0)), (0.0, top(0.0))])

    def lantern(self):
        """The glazed box on the ridge: two long sides and one end (used twice). Its lowest part is under the tar roof."""
        for name, panes, tin, seed in (("lantern_west", "oogoocgosooogpoogsoggocoo ocoogooossogooopogssgoogo", [(17.96, 2, 0.05, 2.1, 1.05, 2.0, 1), (7.9, 2, -0.02, 2.0, 0.8, -3.0, 3)], 71),
                                       ("lantern_east", "ggoocoogoosoopoogocogooog cogooggossooogoogsooogogo", [(9.95, 2, 0.02, 2.05, 1.1, -2.0, 0)], 72)):
            self.begin(name, LANTERN, 25.0, 12.5, 10.0)
            self.glazing(Window(name, 12.5, 25.0, 17.55, 18.9, 0.0, 25, 2, panes, seed), 5, tin)
        self.begin("lantern_end", LANTERN, 3.0, 1.5, 10.0)
        self.glazing(Window("lantern_end", 1.5, 3.0, 17.55, 18.9, 0.0, 3, 2, "ogo gco", 73), 9, [])

    def glazing(self, w, every, tin):
        o = dict(win=w)
        L, y0, y1, mid = w.u1, w.y0, w.y1, (w.y0 + w.y1) / 2
        self.quad(A(0, y1, 0), A(L, y1, 0), A(L, y0, 0), A(0, y0, 0), "glass", 48, **o)
        for i in range(w.cols + 1):
            u = min(max(i * L / w.cols, 0.03), L - 0.03)
            post = i % every == 0 or i == w.cols
            self.bar((u - (0.04 if post else 0.02), 17.3, 0.0), (u + (0.04 if post else 0.02), y1, 0.06 if post else 0.02), "steel", "ktb" if post else "ktblr", dens=40)
        self.bar((0, mid - 0.02, 0.0), (L, mid + 0.02, 0.03), "steel", "klrb", dens=40)
        self.bar((0, 17.3, 0.0), (L, y0 + 0.05, 0.04), "tin_edge", "kblr", dens=32)
        w.tin = tin
        self.S.frame((0, 0, -GLASS))                               # sheets() hangs them before a pane that lies GLASS deep
        self.sheets(w, L / w.cols, (y1 - y0) / w.rows)
        self.S.frame()


def east(S):
    East(S).build()
