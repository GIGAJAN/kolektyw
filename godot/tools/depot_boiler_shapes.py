"""The outside of depot 6's boiler works (kotlarnia, #1175), baked by bake_depot_props.py. So far one wall, the look sample: `north`,
the stepped gable over the gate. Built from the foundry's helpers (depot_foundry_shapes.py explains frames, pictures and depth).

Frame of `north`: x = metres to the right of the corner (map x + 14), y up from the ground, z = metres out of the wall's face (map
z - 100). A .bin holds +-16 m only, so the finished mesh is lowered by LOW; shells.json "skins" stands it at that height.
The sizes of windows, gate and steps are those of data/depot6/works.json (the colliders come from there): test/depot6_works_test.gd
compares them. The game keeps the inner 0.2 m of the wall and the gate's leaves (depot6_works.gd); everything outside that is here.
Keep free: the pipes' collar (x 0.8..1.95, y 4.4..4.96) and everything from 0.7 m out at 4.5..7 m (the pipe walkway).
"""
from cellar_props_kit import MATS
from depot_canteen_shapes import A, UP, rect
import depot_boiler_paint as paint
from depot_foundry_paint import Place
from depot_foundry_shapes import COURSE, DENS, GLASS, HALF, OUT, REACH, THICK, Window, course, tidy
from depot_foundry_sides import Sides

MATS["boiler"] = paint.boiler

LOW = 8.0
WIDE = 11.0
GATE = (3.5, 7.5, 4.2)
STEPS = [(0.0, 1.2, 14.0), (1.2, 2.5, 14.7), (2.5, 4.1, 15.3), (4.1, 6.9, 16.0), (6.9, 8.5, 15.3), (8.5, 9.8, 14.7), (9.8, 11.0, 14.0)]
PROUD = 0.004                                                      # the brick stands this much over the game's strip behind it: no two faces in one plane
PIERS = [0.3, 10.65]
PIER_TOP = 12.9
BELT = (5.5, 5.75)

SMOKE = [(3.4, 7.6, 4.5, 3.4, 1.0), (1.75, 2.6, 10.6, 1.7, 0.9), (4.7, 6.1, 13.8, 1.9, 1.0), (8.4, 9.3, 10.4, 1.3, 0.75), (7.9, 8.5, 8.4, 0.9, 0.6)]
# water: x, from y, length, width, strength. Under the joints and gaps of the coping, the sills' ends, the belt, the pier heads
RUNS = [(1.25, 13.9, 5.2, 0.24, 1.0), (2.55, 14.6, 3.2, 0.2, 0.9), (3.6, 15.2, 2.0, 0.26, 0.9), (4.15, 15.2, 4.2, 0.2, 1.0), (6.85, 15.2, 2.6, 0.18, 0.9), (7.6, 15.2, 5.6, 0.34, 1.0), (8.55, 14.6, 2.4, 0.2, 0.9),
        (9.2, 14.6, 3.6, 0.2, 0.8), (9.85, 13.9, 6.6, 0.26, 1.0), (4.5, 10.95, 1.5, 0.15, 0.9), (6.5, 10.95, 2.3, 0.17, 1.0), (1.6, 6.55, 1.1, 0.15, 0.9), (3.2, 6.55, 2.6, 0.17, 1.0), (7.8, 6.55, 1.9, 0.15, 0.9),
        (9.4, 6.55, 3.2, 0.18, 1.0), (0.75, 12.8, 6.8, 0.2, 1.0), (10.25, 12.8, 3.8, 0.18, 0.9), (2.9, 5.5, 3.9, 0.2, 0.9), (8.35, 5.5, 4.6, 0.24, 1.0)]
RUST = ((1.95, 6.5, 1.1, 0.05), (2.7, 6.5, 0.7, 0.05), (8.3, 6.5, 1.3, 0.06), (4.95, 10.9, 0.9, 0.05), (6.2, 10.9, 1.2, 0.06), (0.95, 4.42, 1.9, 0.06), (1.75, 4.42, 1.3, 0.05), (2.95, 4.25, 1.6, 0.05), (9.75, 8.9, 1.5, 0.05),
        (3.9, 4.25, 0.1, 0.05))
def skyline(u):
    """The top of the brick over u, for the soot that hangs under the coping."""
    import numpy as np
    return np.select([(u >= a) & (u < b) for a, b, _ in STEPS], [y for _, _, y in STEPS], 14.0)


NORTH = Place("N", 100.0, -14.0, top=16.0, slope=skyline, smoke=SMOKE, runs=RUNS, rust=RUST, shift=520.0)


def windows():
    # panes: one letter each, from the top row down. o whole, c cracked, g smashed, p papered, s sheet over it
    c = course
    a = Window("k_n1", 2.4, 1.5, 6.6, 10.05, 0.75, 3, 6, "ogo goc ogg oco ooo pco", 1175)
    m = Window("k_n2", 5.5, 1.9, 11.0, 13.05, 0.95, 4, 4, "ogco oggo cooo oogp", 1176)
    b = Window("k_n3", 8.6, 1.5, 6.6, 10.05, 0.75, 3, 6, "oco ooo pog cgo sso ssg", 1177)
    a.notches = [(1, c(6.9), c(7.35), HALF), (0, c(9.0), c(9.35), HALF)]
    m.notches = [(0, c(11.2), c(11.55), 2 * HALF), (0, c(11.55), c(11.9), HALF)]
    b.notches = [(0, c(7.9), c(8.35), 2 * HALF), (0, c(8.35), c(8.6), HALF), (1, c(6.75), c(7.1), HALF)]
    a.lost, m.lost, b.lost = (5,), (2, 3), (0,)
    a.lone = (3,)
    a.ends, m.ends, b.ends = [(-0.12, 1.62)], [(-0.12, 0.85), (1.1, 2.02)], [(-0.12, 0.5), (0.78, 1.62)]
    b.tin = [(-0.02, 6, -0.05, 1.05, 1.2, 2.5, 2)]
    return [a, m, b]


class Boiler(Sides):
    SEED = 1175

    def make(self):
        self.begin("north", NORTH, WIDE, 0.0, LOW)
        self.north()

    def part(self, tag, dens, **o):
        o["place"] = self.place
        return self.S._part("boiler", dict(dens=dens / 73.0, tag=tag, dirt=0.0, dust=0.0, damp=0.0, **o))

    def tube(self, path, r, n, tag, dens=44, **o):
        return self.S.tube(path, r, n, "boiler", solid=False, place=self.place, dens=dens / 73.0, tag=tag, dirt=0.0, dust=0.0, damp=0.0, **o)

    def north(self):
        self.windows = W = windows()
        c = course
        gate = Window("gate", 5.5, GATE[1] - GATE[0], -0.05, GATE[2], 0.0, 1, 1, "o", 0)      # only its hole and the bricks gone beside it
        gate.notches = [(0, c(0.45), c(0.8), HALF), (0, c(0.8), c(1.25), 2 * HALF), (0, c(2.5), c(2.85), HALF), (1, c(0.75), c(1.1), HALF), (1, c(1.6), c(2.3), 2 * HALF), (1, c(2.3), c(2.6), HALF)]
        top = [(b, y + PROUD) for a, b, y in STEPS]
        line = [(0.0, STEPS[0][2] + PROUD)]
        for (a, b, y), (p, q, v) in zip(STEPS, STEPS[1:]):         # the risers too stand a hair out of the strip behind
            e = b - PROUD if v > y else b + PROUD
            line += [(e, y + PROUD), (e, v + PROUD)]
        line.append(top[-1])
        self.line = line
        outline = [(0.0, -0.07), (WIDE, -0.07)] + line[::-1]
        # bricks gone: x, y, width, height, depth. Rain through the lost coping, frost at the foot, the walkway's old brackets
        gone = [(7.55, 14.72, 1.0, 0.75, -0.06), (1.55, 13.55, 1.0, 0.55, -0.05), (9.75, 12.6, 0.8, 1.0, -0.06), (3.8, 12.3, 0.5, 0.8, -0.04), (7.2, 12.0, 0.55, 0.35, -0.04), (1.05, 8.0, 0.55, 1.3, -0.05),
                (9.95, 7.3, 0.6, 0.5, -0.04), (2.35, 5.05, 0.5, 0.45, -0.05), (9.2, 3.3, 1.2, 0.8, -0.06), (1.7, 0.75, 1.3, 0.8, -0.06), (2.85, 2.55, 0.4, 0.6, -0.04), (9.1, 0.62, 0.8, 0.45, -0.05), (4.05, 9.95, 0.5, 0.45, -0.045)]
        strips = [(0.62, 1.4, 5.9, 13.9), (3.42, 7.58, 6.0, 10.6), (9.6, 10.32, 5.9, 13.9), (0.62, 3.1, 0.15, 4.35), (2.0, 3.2, 4.3, 5.45), (7.9, 10.32, 0.15, 5.45), (0.62, 4.0, 11.2, 13.95), (6.85, 10.32, 11.2, 13.95), (7.0, 8.4, 13.5, 15.25), (2.6, 4.2, 11.2, 15.2)]
        self.bay(outline, (-1 / 32, WIDE + 1 / 32, -0.125, 16.0625), W + [gate], self.spots(gone, strips), W, tag2="north")
        self.gateway(gate)
        for w in W:
            self.window(w)
        for i, spots in enumerate(([(1, 0.45, 5), (0, 2.1, 7), (1, 6.4, 3), (0, 9.7, 4), (1, 12.2, 4)], [(0, 1.0, 3), (1, 3.2, 4), (0, 5.95, 8), (0, 11.1, 3), (1, 12.5, 3)])):
            self.pilaster(i, PIERS[i], PIER_TOP, spots)
            self.head(i, PIERS[i])
        self.edges()
        self.coping()
        self.teeth()
        for a, b, up, low in ((0.6, 3.6, [(1.9, 2.3)], []), (4.35, 10.35, [(5.05, 5.6), (8.1, 8.75)], [(5.2, 5.5), (8.3, 8.5), (9.9, 10.1)])):
            self.band(a, b, *BELT, BELT[0] + 0.12, up, low, (0.05, 0.1), hidden=(0.6, 10.35))
        for u, y, t in ((9.98, 9.35, 8),):
            self.tie(u, y, t)

    def gateway(self, w):
        """The sides of the gate up to where the game's strip begins, and a cast concrete beam over it: its skin has burst off the iron."""
        g0, g1, top = GATE
        for k, u in ((0, g0), (1, g1)):
            y, cuts = -0.05, sorted([q for q in w.notches if q[0] == k], key=lambda q: q[1])
            for a, b, f in [s for q in cuts for s in ((None, q[1], 0.0), (q[1], q[2], -0.07))] + [(None, top, 0.0)]:
                if b - y > 1e-6:
                    P = [A(u, b, REACH), A(u, b, f), A(u, y, f), A(u, y, REACH)]
                    self.quad(*(P if k else P[::-1]), "jamb", DENS, face=(1 - 2 * k, 0, 0))
                y = b
        a, b, h = g0 - 0.3, g1 + 0.3, 0.42
        self.bar((a, top, 0.0), (b, top + h, 0.045), "lintel", "kb", dens=56)
        self.quad(A(a, top, 0.045), A(b, top, 0.045), A(b, top, REACH), A(a, top, REACH), "lintel", 40, face=(0, -1, 0))
        self.solid((a, top, 0.0), (b, top + h, 0.045))
        for x0, x1, y, t in ((4.05, 5.2, top + 0.05, 0.6), (6.3, 6.95, top + 0.06, -2.2)):      # the bare iron
            self.block(self.F, (x0 + x1) / 2, y, 0.045, x1 - x0, 0.022, 0.018, "iron", tilt=t, dens=32)

    def head(self, i, x):
        """A concrete slab on the pier, sloped to shed the rain; the west one has lost a corner."""
        a, b, y, z = x - 0.33, x + 0.33, PIER_TOP, OUT + 0.03
        if i == 1:
            b = WIDE - 0.01
        c = b if i else b - 0.2
        self.quad(A(a, y + 0.1, z), A(c, y + 0.1, z), A(c, y - 0.004, z), A(a, y - 0.004, z), "coping", 48)
        self.quad(A(a, y + 0.26, 0), A(c, y + 0.26, 0), A(c, y + 0.1, z), A(a, y + 0.1, z), "coping", 48, face=(0, 1, 0.6))
        self.quad(A(a, y - 0.004, z), A(c, y - 0.004, z), A(c, y - 0.004, 0), A(a, y - 0.004, 0), "coping", 32, face=(0, -1, 0))
        for u, s in ((a, -1), (c, 1)):
            P = [A(u, y + 0.26, 0), A(u, y + 0.1, z), A(u, y - 0.004, z), A(u, y - 0.004, 0)]
            self.sheet([[P[0], P[1]], [P[3], P[2]]], "coping", (s, 0, 0), 40)
        self.quad(A(x - 0.3, y - 0.002, 0), A(x + 0.3, y - 0.002, 0), A(x + 0.3, y - 0.002, OUT), A(x - 0.3, y - 0.002, OUT), "bed", 40, face=UP)
        self.solid((a, y, 0.0), (c, y + 0.2, z))

    def edges(self):
        """Both ends of the wall (the walls round the corner are still the old boxes, they stop where this begins), the risers of the steps
        and their tops, as thick as the whole wall."""
        for u, s in ((0.0, -1), (WIDE, 1)):
            for y0, y1, back, d in ((-0.07, 13.0, REACH, 0.0), (13.0, 14.0 + PROUD, THICK, PROUD)):
                P = [A(u + s * d, y1, back), A(u + s * d, y1, 0), A(u + s * d, y0, 0), A(u + s * d, y0, back)]
                self.quad(*(P if s < 0 else P[::-1]), "worn", DENS, face=(s, 0, 0))
        for p, q in zip(self.line, self.line[1:]):
            if abs(p[0] - q[0]) < 1e-6:                            # a riser: looks away from the middle
                s = -1 if p[0] < WIDE / 2 else 1
                lo, hi = sorted((p[1], q[1]))
                P = [A(p[0], hi, THICK), A(p[0], hi, 0), A(p[0], lo, 0), A(p[0], lo, THICK)]
                self.quad(*(P if s < 0 else P[::-1]), "worn", DENS, face=(s, 0, 0))
            else:
                self.quad(A(p[0], p[1], THICK), A(q[0], q[1], THICK), A(q[0], q[1], 0), A(p[0], p[1], 0), "bed", DENS, face=UP)

    def coping(self):
        """Cast slabs on the steps. Each has its own fate: whole, cracked in two, a corner off, slid forward and tipping, gone."""
        lap, back, t = 0.09, THICK - 0.06, 0.13
        #        from, to, higher at its right end, out, x of the slab's fate
        slabs = [(-0.08, 1.19, 0.0, lap, 0.0), (1.13, 2.02, 0.012, lap, 0.0), (2.05, 2.49, -0.03, lap + 0.05, 0.0), (2.42, 4.09, 0.01, lap, 0.0), (4.02, 5.33, 0.0, lap, 0.0), (5.36, 6.97, 0.018, lap - 0.015, 0.0),
                 (6.91, 7.32, -0.012, lap, 0.0), (8.51, 9.35, -0.02, lap, 0.0), (9.38, 9.88, 0.05, lap + 0.09, 0.05), (9.81, WIDE + 0.08, -0.006, lap, 0.0)]
        for a, b, tilt, z, lift in slabs:
            m = (a + b) / 2
            y = next(v for p, q, v in STEPS if p <= m < q) + PROUD + 0.002
            ya, yb = y + max(0.0, -tilt), y + max(0.0, tilt)
            k = 0.03                                               # the top falls to the front
            f = lambda u, v, d: A(u, v, d)
            self.quad(f(a, ya + t - k, z), f(b, yb + t - k, z), f(b, yb, z), f(a, ya, z), "coping", 52)
            self.quad(f(a, ya + t, back), f(b, yb + t, back), f(b, yb + t - k, z), f(a, ya + t - k, z), "coping", 40, face=UP)
            self.quad(f(b, yb + t, back), f(a, ya + t, back), f(a, ya, back), f(b, yb, back), "coping", 32, face=(0, 0, -1))
            self.quad(f(a, ya, z), f(b, yb, z), f(b, yb, back), f(a, ya, back), "coping", 32, face=(0, -1, 0))
            for u, v, s in ((a, ya, -1), (b, yb, 1)):
                P = [f(u, v + t, back), f(u, v + t - k, z), f(u, v, z), f(u, v, back)]
                self.quad(*(P if s < 0 else P[::-1]), "coping", 40, face=(s, 0, 0))
            self.solid((a, y, 0.0), (b, y + t, z))
        for u, w, h in ((7.52, 0.24, 0.07), (7.98, 0.115, 0.07), (8.28, 0.2, 0.14)):      # where one is gone: bricks still stuck in the mortar
            y = STEPS[4][2] + PROUD
            self.bar((u - w / 2, y, -0.3), (u + w / 2, y + h, -0.02), "bed", "b")

    def teeth(self):
        """Under every step a row of bricks set out like teeth, some fallen. Nothing like it on the foundry."""
        gaps = {2, 9, 10, 17, 18, 19, 26, 33}
        n = 0
        for a, b, y in STEPS:
            u = a + 0.14 if a > 0 else 0.08
            y1 = course(y - 0.24)
            while u + 0.125 < b - 0.02:
                if n not in gaps:
                    h = 2 * COURSE if n % 11 != 4 else COURSE       # one broken in half
                    self.bar((u, y1 - h, 0.0), (u + 0.125, y1, 0.07), "tooth", "kb")
                    self.quad(A(u, y1 - h, 0.07), A(u + 0.125, y1 - h, 0.07), A(u + 0.125, y1 - h, 0), A(u, y1 - h, 0), "under", 32, face=(0, -1, 0))
                n += 1
                u += 0.27
            self.solid((a, y1 - 0.2, 0.0), (b, y1, 0.05))


def boiler(S):
    Boiler(S).build()
