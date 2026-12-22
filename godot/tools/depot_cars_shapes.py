"""The three dead garage cars of depot 6 (#801), baked by bake_depot_props.py: one invented small 1970s saloon, three fates.

Each car: x 0..1.6 (width), y up, z 0..3.4 (boot at the back wall, bonnet at the garage door). It must stay inside that
box (plus 5 cm): the game keeps one box collider of exactly this size.

The body is a skin of point grids that share their edges: sides with cut-out wheel arches, two lids, the front and rear
panels, and a cabin whose windows are holes with a real inside. `bend` then moves the finished points (dents, a lean), so
seams stay shut, and `finish` smooths the light over neighbouring faces. Paint: depot_cars_paint.py, which reads the points
from BEFORE the bend (Chart.loc), so paint follows the metal.
"""
import numpy as np
from cellar_props_kit import Chart, MATS, turn, unit
import depot_cars_paint as paint

MATS["car"] = paint.car

A = lambda *v: np.array(v, float)
AXLES, HUB_Y, ARCH_R, WHEEL_R = (0.62, 2.72), 0.29, 0.335, 0.29
Z_REAR, Z_FRONT = 0.09, 3.28                                       # where the sides end and the end panels begin
BOOT_HINGE, HOOD_HINGE = 0.61, 2.43
DOOR = (1.53, 2.26)                                                # front door, rear edge and hinge
US = (0.0, 0.07, 0.27, 0.5, 0.73, 0.93, 1.0)                       # columns across the car: lids, roof, windscreens

SPECS = {
    "car_a": dict(paint=("PAINT_GREEN_FADED", "OIL_GREEN_DARK"), hood=2.6, boot=0, door=0, lean=0, flat=(0.055, 0.045, 0.05, 0.06), steer=6,
                  gone=None, rust=0.90, lamps=(1, 0), bumpers=(1, 1), glass=dict(front="glass", rear="glass", l0="glass", l1="half", r0="glass", r1="glass")),
    "car_b": dict(paint=("OXIDE_RED", "BRICK_SOOT"), tone=0.38, film=0.22, hood=0, boot=0, door=4.6, door_side=1, lean=2.4, flat=(0.02, 0.04, 0.045, 0), steer=-9,
                  gone=(1, 1), rust=0.86, lamps=(1, 1), bumpers=(1, 1), glass=dict(front="glass", rear="glass", l0="glass", l1="open", r0="half", r1="glass")),
    "car_c": dict(paint=("WHITEWASH_DARK", "DIRT"), tone=0.42, hood=0, boot=8, door=0, lean=0, flat=(0.05, 0.06, 0.05, 0.05), steer=3,
                  gone=None, rust=0.89, lamps=(0, 1), bumpers=(0, 1), glass=dict(front="open", rear="glass", l0="open", l1="glass", r0="glass", r1="open")),
}


# ---------------------------------------------------------------- the lines of the body

def curve(x, *knots):
    return float(np.interp(x, [k[0] for k in knots], [k[1] for k in knots]))


def crease(z):                                                     # the waist line
    return curve(z, (0.06, 0.64), (0.6, 0.668), (2.4, 0.668), (3.3, 0.635))


def deck_y(z):                                                     # where side meets lid
    return curve(z, (0.06, 0.795), (0.3, 0.845), (0.66, 0.862), (2.36, 0.865), (2.9, 0.826), (3.15, 0.785), (3.3, 0.725))


def tuck(z):                                                       # the plan narrows toward both ends
    return 0.085 * max(0.0, (0.35 - z) / 0.28) ** 2 + 0.125 * max(0.0, (z - 2.85) / 0.45) ** 2


def lid_x(z):                                                      # how far in the side's top edge lies
    return tuck(z) + curve(z, (0.4, 0.165), (0.75, 0.135), (2.3, 0.135), (2.7, 0.165))


def roof_y(z):
    return curve(z, (0.96, 1.285), (1.5, 1.322), (1.98, 1.30))


def side_point(z, row, low):
    """row 0..5: sill, belly, waist line, step above it, shoulder, lid edge."""
    c, d = crease(z), deck_y(z)
    y = [low, low + 0.42 * (c - low), c, c + 0.016, c + 0.72 * (d - c), d][row]
    if row < 3:
        x = curve(y, (0.2, 0.095), (0.3, 0.056), (0.45, 0.04), (0.66, 0.03))
        for zc in AXLES:                                           # the arch lip stands out a little
            r = np.hypot(z - zc, y - HUB_Y)
            x -= 0.016 * max(0.0, 1 - abs(r - ARCH_R) / 0.05)
    else:
        x = [0, 0, 0, 0.043, 0.066][row] if row < 5 else lid_x(z) - tuck(z)
    t = tuck(z)
    under = 0.05 * min(1.0, max(0.0, (0.45 - y) / 0.14))            # nose and tail curl in below the bumpers
    if z > 3.2 or z < 0.12:
        z += under * (-1 if z > 1 else 1)
    return A(x + t, y, z)


def arch(zc, n=7):
    a = np.radians(np.linspace(191, -11, n))
    return [(zc + ARCH_R * np.cos(t), HUB_Y + ARCH_R * np.sin(t)) for t in a]


def sill(z):
    return curve(z, (0.06, 0.32), (0.25, 0.25), (0.4, 0.225), (3.0, 0.225), (3.15, 0.25), (3.3, 0.31))


# ---------------------------------------------------------------- one car

class Car:
    def __init__(self, S, name):
        S.piece(name)
        S.frame()
        self.S, self.name, self.k, self.first = S, name, SPECS[name], len(S.charts)
        self.r = np.random.default_rng(8010 + ord(name[-1]))
        S.solids.append((A(0.8, 0.31, 1.7), np.eye(3), A(0.62, 0.06, 1.5), name))         # the floor pan darkens what stands under it
        self.body = []                                             # charts that lean and dent with the body

    def skin(self, pts, out, tag, dens=1.5, body=True, move=None, **o):
        """A grid of points painted as `tag`. out: the way it faces, or ("from" / "to", a point)."""
        p = np.array(pts, float)
        g = p if move is None else p @ move[1].T + move[0]
        n = np.cross(g[-1, 0] - g[0, -1], g[-1, -1] - g[0, 0])
        if isinstance(out[0], str):
            i, k = p.shape[0] // 2 - 1, 0
            n = np.cross(g[i + 1, k] - g[i, k + 1], g[i + 1, k + 1] - g[i, k])
            out = ((g[i, k] + g[i + 1, k + 1]) / 2 - A(*out[1])) * (1 if out[0] == "from" else -1)
        s = 1.0 if n @ np.asarray(out, float) > 0 else -1.0
        us = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(p, axis=1), axis=2).mean(0))])
        vs = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=2).mean(1))])
        part = self.S._part("car", dict(dens=dens, tag=tag, spec=self.k, name=self.name, dirt=0.0, dust=0.0, **o))
        ch = Chart(g, np.zeros_like(p), us, vs, part, "", "v")
        ch.loc, ch.sign = p, s
        self.S.charts.append(ch)
        if body:
            self.body.append(ch)
        return ch

    def both(self, f):
        """Left and right: f(mirror, sign); mirror turns points of the x = 0 side into this side's."""
        f(lambda p: np.array(p, float), -1)
        f(lambda p: np.array(p, float) * A(-1, 1, 1) + A(1.6, 0, 0), 1)

    # -- body
    def sides(self):
        a0, a1 = arch(AXLES[0]), arch(AXLES[1])
        flat = lambda *zs: [(z, sill(z)) for z in zs]
        rear = flat(Z_REAR, 0.18) + a0 + flat(DOOR[0])
        front = flat(DOOR[1]) + a1 + flat(3.15, Z_FRONT)
        door = flat(DOOR[0], DOOR[1])

        def one(m, s):
            grid = lambda cols: m([[side_point(z, r, low) for z, low in cols] for r in range(5, -1, -1)])
            self.skin(grid(rear), (s, 0, 0), "side")
            self.skin(grid(front), (s, 0, 0), "side")
            mv = self.door_move(s)
            self.skin(grid(door), (s, 0, 0), "side", move=mv)
            for zc in AXLES:                                       # the dark well behind each arch
                pts = arch(zc)
                rim = [side_point(z, 0, y) for z, y in pts]
                deep = [A(0.29, y, z) for z, y in pts]
                self.skin(m([rim, deep]), ("to", m([[0.15, HUB_Y, zc]])[0]), "well", 0.6)
                self.skin(m([[A(0.29, HUB_Y + ARCH_R, zc - ARCH_R), A(0.29, HUB_Y + ARCH_R, zc + ARCH_R)], [A(0.29, 0.2, zc - ARCH_R), A(0.29, 0.2, zc + ARCH_R)]]), (s, 0, 0), "well", 0.6)
            lo, hi = side_point(1.2, 0, 0.225), 0.86               # inside skins of the body, seen through the windows
            if mv is None:
                self.skin(m([[A(0.11, hi, 0.7), A(0.11, hi, 2.36)], [A(0.11, 0.24, 0.7), A(0.11, 0.24, 2.36)]]), (-s, 0, 0), "trim", 0.8)
            else:
                for z0, z1 in ((0.7, DOOR[0]), (DOOR[1], 2.36)):
                    self.skin(m([[A(0.11, hi, z0), A(0.11, hi, z1)], [A(0.11, 0.24, z0), A(0.11, 0.24, z1)]]), (-s, 0, 0), "trim", 0.8)
                rows = [side_point(DOOR[0], r, sill(DOOR[0])) for r in range(5, -1, -1)]
                inner = [A(0.115 if r < 5 else 0.16, p[1], p[2]) for r, p in zip(range(5, -1, -1), rows)]
                self.skin(m([[p, q] for p, q in zip(rows, inner)]), (0, 0, -1), "jamb", 1.2, move=mv)              # the door's edge
                self.skin(m([[p, q] for p, q in zip(rows, inner)]), (0, 0, 1), "jamb", 1.2)                       # the post it left
                far = [A(q[0], q[1], DOOR[1]) for q in inner]
                self.skin(m([[p, q] for p, q in zip(inner, far)]), (-s, 0, 0), "trim", 0.8, move=mv)
        self.both(one)
        self.skin([[(0.1, 0.23, 3.2), (1.5, 0.23, 3.2)], [(0.1, 0.23, 0.15), (1.5, 0.23, 0.15)]], (0, -1, 0), "well", 0.3)
        self.skin([[(0.1, 0.26, 0.7), (1.5, 0.26, 0.7)], [(0.1, 0.26, 2.4), (1.5, 0.26, 2.4)]], (0, 1, 0), "trim", 0.6)

    def door_move(self, s):
        if not self.k["door"] or s != self.k.get("door_side", -1):
            return None
        R, h = turn(0, self.k["door"] * -s, 0), A(0.8 + s * 0.75, 0, DOOR[1])
        return h - R @ h, R

    def deck(self, u, z, crown):
        e = lid_x(z)
        t = 2 * u - 1
        return A(e + u * (1.6 - 2 * e), deck_y(z) + crown * (1 - abs(t) ** 2.4) + 0.008 * (abs(t) < 0.5), z)

    def lids(self):
        ends = lambda u: 0.045 * (1 - (2 * u - 1) ** 2)
        zf, zb = lambda u: Z_FRONT + ends(u), lambda u: Z_REAR - ends(u)
        hood = [[self.deck(u, HOOD_HINGE, 0.03) for u in US], [self.deck(u, 2.86, 0.034) for u in US],
                [self.deck(u, 3.12, 0.03) for u in US], [self.deck(u, Z_FRONT, 0.02) * A(1, 1, 0) + A(0, 0, zf(u)) for u in US]]
        boot = [[self.deck(u, Z_REAR, 0.02) * A(1, 1, 0) + A(0, 0, zb(u)) for u in US], [self.deck(u, 0.3, 0.026) for u in US],
                [self.deck(u, BOOT_HINGE, 0.02) for u in US]]
        self.skin([[self.deck(u, 2.35, 0.03) + A(0, 0.004, 0) for u in US], hood[0]], (0, 1, 0), "top")               # scuttle
        self.skin([boot[2], [self.deck(u, 0.67, 0.02) + A(0, 0.004, 0) for u in US]], (0, 1, 0), "top")
        for lid, zh, a in ((hood, HOOD_HINGE, -self.k["hood"]), (boot, BOOT_HINGE, self.k["boot"])):
            mv = None
            if a:
                h = A(0.8, deck_y(zh), zh)
                R = turn(a, 0, 1.1)
                mv = (h - R @ h, R)
            self.skin(lid, (0, 1, 0), "lid", move=mv)
            if a:                                                  # an open lid has a folded rim, and a dark hole under it
                ed = [q[0] for q in lid] + list(lid[-1][1:-1]) + [q[-1] for q in lid[::-1]] if a < 0 else \
                     [q[0] for q in lid[::-1]] + list(lid[0][1:-1]) + [q[-1] for q in lid]
                self.skin([ed, [p + A((0.8 - p[0]) * 0.01, -0.03, 0) for p in ed]], ("from", (0.8, 0.8, 5 if a > 0 else -3)), "rim", move=mv)
                zs = sorted((zh, 3.18 if a < 0 else 0.17))
                self.skin([[(0.2, 0.69, zs[0]), (1.4, 0.69, zs[0])], [(0.2, 0.69, zs[1]), (1.4, 0.69, zs[1])]], (0, 1, 0), "well", 0.6)
        for lid_edge, z, f, s, tag in ((hood[-1], Z_FRONT, zf, 1, "nose"), (boot[0], Z_REAR, zb, -1, "tail")):
            c, d = crease(z), deck_y(z)
            rows = []
            for r in range(4, -1, -1):                             # the end panel: its outer columns are the side's own edge
                p = side_point(z, r, sill(z))
                rows.append([A(p[0] + u * (1.6 - 2 * p[0]), p[1], f(u) + p[2] - z + (0.01 if r == 2 else 0) * s * (0 < u < 1)) for u in US])
            rows.insert(0, lid_edge)
            if s < 0:
                self.skin(rows, (0, 0, s), tag)
                continue
            self.skin(rows[:4], (0, 0, 1), tag)                    # nose: grille mouth between the belly row and the waist line
            self.skin(rows[4:], (0, 0, 1), tag)
            self.skin([rows[3][:3], rows[4][:3]], (0, 0, 1), tag)
            self.skin([rows[3][4:], rows[4][4:]], (0, 0, 1), tag)
            back = lambda q: [p - A(0, 0, 0.045) for p in q]
            t, b = rows[3][2:5], rows[4][2:5]
            self.skin([back(t), back(b)], (0, 0, 1), "grille")
            self.skin([t, back(t)], (0, -1, 0), "rim")
            self.skin([back(b), b], (0, 1, 0), "rim")
            for i, o in ((0, 1), (2, -1)):
                self.skin([[t[i], back(t)[i]], [b[i], back(b)[i]]], (o, 0, 0), "rim")

    # -- cabin
    def frame(self, cols, rows, holes, out, tag, move=None, pane=(), off=None, deep=0.03):
        """A sheet with window holes. cols x rows of points P[r][c]; holes: (row, col0, col1). Panes stand `deep` behind."""
        P = np.array(rows, float)
        R, C = len(P) - 1, cols - 1
        inn = -unit(A(*out)) * deep if off is None else off
        solid = np.ones((R, C), bool)
        for r, a, b in holes:
            solid[r, a:b] = False
        done = np.zeros_like(solid)
        for r in range(R):                                         # solid cells joined into as few grids as we can
            for c in range(C):
                if done[r, c] or not solid[r, c]:
                    continue
                e = c
                while e < C and solid[r, e] and not done[r, e]:
                    e += 1
                f = r + 1
                while f < R and solid[f, c:e].all() and not done[f, c:e].any():
                    f += 1
                done[r:f, c:e] = True
                self.skin(P[r:f + 1, c:e + 1], out, tag, move=move)
        for (r, a, b), kind in zip(holes, pane):
            hole = P[r:r + 2, a:b + 1]
            q = hole + inn
            ring = [hole[0, i] for i in range(b - a + 1)] + [hole[1, i] for i in range(b - a, -1, -1)] + [hole[0, 0]]
            self.skin([ring, [p + inn for p in ring]], ("to", (hole.mean((0, 1)) if move is None else move[0] + move[1] @ hole.mean((0, 1)))), "rubber", 1.0, move=move)
            mid = hole.mean((0, 1)) + inn
            if kind == "half":                                     # wound half down
                q = np.array([q[0] * 0.52 + q[1] * 0.48, q[1]])
            if kind != "open":
                self.skin(q, out, "glass", 1.3, move=move, mid=tuple(mid), kind=kind)
        return P

    def cabin(self):
        T = (1.0, 0.92, 0.08, 0.0)                                 # rows: header, window top, window foot, waist

        def post(zb, zt, t):
            return A(0.135 + 0.10 * t, deck_y(zb) * (1 - t) + roof_y(zt) * t, zb * (1 - t) + zt * t)

        def one(m, s):
            g = self.k["glass"]
            side = "l" if s < 0 else "r"
            grid = lambda ps: m([[post(zb, zt, t) for zb, zt in ps] for t in T])
            quarter = [(0.66, 0.96), (0.97, 1.11), (1.485, 1.485), DOOR[:1] * 2]
            door = [DOOR[:1] * 2, (1.58, 1.58), (2.195, 1.865), (2.26, 1.92)]
            self.frame(4, grid(quarter), [(1, 1, 2)], (s, 0, 0), "post", pane=[g[side + "0"]])
            mv = self.door_move(s)
            self.frame(4, grid(door), [(1, 1, 2)], (s, 0, 0), "post", pane=[g[side + "1"]], move=mv)
            self.skin(grid([(2.26, 1.92), (2.36, 1.98)]), (s, 0, 0), "post")
            for ps, v in ((quarter[:2], None), (quarter[2:], None), (door[:2], mv), (door[2:], mv)):                 # the posts' inner faces
                q = grid(ps)[[0, 3]] + A(-s * 0.03, 0, 0)
                self.skin(q, (-s, 0, 0), "trim", 0.8, move=v)
            if mv is not None:
                self.skin(m([[post(DOOR[0], DOOR[0], t), post(DOOR[0], DOOR[0], t) + A(0.03, 0, 0)] for t in (1, 0)]), (0, 0, -1), "jamb", move=mv)
            zs = (0.96, 1.16, 1.5, 1.8, 1.98)                      # the rain gutter over the doors
            e = [A(0.232, roof_y(z) + 0.005, z) for z in zs]
            self.skin(m([[p for p in e], [p + A(-0.022, 0.002, 0) for p in e], [p + A(-0.018, -0.02, 0) for p in e]]), (s, 0.6, 0), "gutter")
        self.both(one)

        def across(z, y, x0, up, push):
            return [A(x0 + u * (1.6 - 2 * x0), y + up * (1 - abs(2 * u - 1) ** 2.4), z + push * (1 - (2 * u - 1) ** 2)) for u in US]
        zs = (0.96, 1.16, 1.5, 1.8, 1.98)
        roof = [across(z, roof_y(z), 0.235, c, p) for z, c, p in zip(zs, (0.03, 0.055, 0.066, 0.055, 0.03), (-0.03, 0, 0, 0, 0.03))]
        self.skin(roof, (0, 1, 0), "roof")
        self.skin(np.array(roof)[::2] - A(0, 0.022, 0), (0, -1, 0), "trim", 0.7)
        for z0, z1, top, push, name, o in ((2.36, 1.98, roof[-1], 0.03, "front", (0, 0.75, 1)), (0.66, 0.96, roof[0], -0.03, "rear", (0, 0.75, -1))):
            foot = [self.deck(u, z0, 0.03 if z0 > 1 else 0.02) * A(0, 1, 0) + A(0.135 + u * 1.33, 0, z0 + push * (1 - (2 * u - 1) ** 2)) for u in US]
            P = [[a * t + b * (1 - t) for a, b in zip(top, foot)] for t in (1, 0.92, 0.09, 0)]
            self.frame(len(US), P, [(1, 1, 5)], o, "post", pane=[self.k["glass"][name]], off=A(0, -0.02, -0.02 if z0 > 1 else 0.02))

    def inside(self):
        def slab(q, th, tag):                                      # a cushion: front face, top and ends, bulging
            q = np.array(q, float)
            self.skin(q, unit(np.cross(q[1, 0] - q[0, 0], q[0, 1] - q[0, 0])) * th[1], tag, 0.8)
        for x0, tilt in ((0.24, 0.0), (0.88, 0.05)):
            x1, xm = x0 + 0.48, x0 + 0.24
            top, foot = 1.02 - tilt, 0.52
            prof = [(foot, 1.60), (foot + 0.25, 1.545), (top - 0.03, 1.49 - tilt), (top, 1.44 - tilt), (top - 0.05, 1.40 - tilt), (foot, 1.47)]
            self.skin([[A(x0 + 0.05 * (y > top - 0.02), y, z), A(x1 - 0.05 * (y > top - 0.02), y, z)] for y, z in prof],
                      ("from", (xm, 0.7, 1.5)), "seat", 0.9)
            for x, s in ((x0, -1), (x1, 1)):
                self.skin([[(x, top - 0.05, 1.40 - tilt), (x, top - 0.03, 1.49 - tilt)], [(x, foot, 1.47), (x, foot, 1.60)]], (s, 0, 0), "seat", 0.8)
            self.skin([[(x0, 0.53, 1.54), (x1, 0.53, 1.54)], [(x0, 0.55, 2.0), (x1, 0.55, 2.0)], [(x0, 0.36, 2.04), (x1, 0.36, 2.04)]], (0, 1, 0.3), "seat", 0.8)
        self.skin([[(0.16, 0.93, 0.80), (1.44, 0.93, 0.80)], [(0.16, 0.92, 0.88), (1.44, 0.92, 0.88)], [(0.16, 0.54, 0.98), (1.44, 0.54, 0.98)],
                   [(0.16, 0.52, 1.36), (1.44, 0.52, 1.36)]], (0, 1, 1), "seat", 0.7)
        self.skin([[(0.15, 0.885, 2.33), (1.45, 0.885, 2.33)], [(0.15, 0.90, 2.12), (1.45, 0.90, 2.12)], [(0.15, 0.70, 2.10), (1.45, 0.70, 2.10)]], (0, 1, -1), "dash", 0.8)
        R, c = turn(-28), A(1.12, 0.93, 1.98)                      # the wheel: a thin ring on its spokes
        ring = lambda r, d: [c + R @ A(r * np.cos(a), r * np.sin(a), d) for a in np.linspace(0, 2 * np.pi, 10)]
        self.skin([ring(0.165, 0), ring(0.178, -0.014), ring(0.178, 0.012), ring(0.165, 0)][:3], ("from", c), "tyre", 0.6)
        self.skin([[c + R @ A(-0.165, 0.018, 0), c + R @ A(0.165, 0.018, 0)], [c + R @ A(-0.165, -0.018, 0), c + R @ A(0.165, -0.018, 0)]], (0, 0.3, -1), "tyre", 0.6)

    # -- things bolted on
    def turned(self, c, axis, up, profile, n, tag, body=True, **o):
        """Turned shape round an axis: profile = (radius, height), its last ring usually radius 0."""
        w = unit(A(*axis))
        x = unit(np.cross(A(*up), w))
        y = np.cross(w, x)
        a = np.linspace(0, 2 * np.pi, n + 1)
        return self.skin([[A(*c) + (x * np.cos(t) + y * np.sin(t)) * r + w * h for t in a] for r, h in profile],
                         ("from", A(*c) - w * 0.4), tag, body=body, mid=tuple(c), axis=tuple(w), up=tuple(np.cross(w, x)), **o)

    def lamps(self):
        for i, (x, ok) in enumerate(zip((0.28, 1.32), self.k["lamps"])):
            c = A(x, 0.548, 3.316)
            self.turned(c, (0, 0, 1), (0, 1, 0), [(0.106, -0.05), (0.097, 0.026), (0.079, 0.012 if ok else 0.004), (0.0, 0.026 if ok else 0.001)], 10,
                        "lamp" if ok else "socket", dens=1.7)
        for x in (0.29, 1.31):                                     # tail lamps: tall boxes with a rounded lens
            zz, w = 0.052, 0.055
            for tag, pts, o in (("tail_lamp", [[(x - w, y, zz + 0.03), (x - w + 0.012, y, zz - 0.035), (x + w - 0.012, y, zz - 0.035), (x + w, y, zz + 0.03)] for y in (0.63, 0.49)], (0, 0, -1)),
                                ("tail_lamp", [[(x - w, 0.63, zz + 0.03), (x + w, 0.63, zz + 0.03)], [(x - w + 0.012, 0.63, zz - 0.035), (x + w - 0.012, 0.63, zz - 0.035)]], (0, 1, 0))):
                self.skin(pts, o, tag)
        for s, on in ((1, self.k["bumpers"][0]), (-1, self.k["bumpers"][1])):
            z0 = 3.4 if s > 0 else -0.005
            if not on:                                             # stripped: two bent brackets stay behind
                for x, dx in ((0.42, 0.02), (1.17, -0.03)):
                    self.skin([[(x + dx * i, y, 3.29 + 0.05 * i) for i in (0, 1)] + [(x + dx + 0.05, y - 0.012, 3.34)] for y in (0.45, 0.405)], (-1, 0, 0.8), "steel")
                    self.skin([[(x, 0.45, 3.29), (x + 0.05, 0.45, 3.29)], [(x + dx, 0.45, 3.34), (x + dx + 0.05, 0.438, 3.34)]], (0, 1, 0), "steel")
                continue
            plan = [(0.03, 0.30), (0.055, 0.125), (0.16, 0.035), (0.45, 0.004), (0.8, -0.004), (1.15, 0.004), (1.44, 0.035), (1.545, 0.125), (1.57, 0.30)]
            sag = self.r.uniform(-0.014, 0.014)
            path = [(A(x, 0.44 + sag * (x - 0.8), z0 - s * d), unit(A((x - 0.8) * (abs(x - 0.8) > 0.7) * 1.2, 0, s * (abs(x - 0.8) < 0.74)))) for x, d in plan]
            prof = [(0.055, -0.05), (0.044, 0.012), (-0.04, 0.016), (-0.055, -0.045)]
            self.skin([[p + A(0, y, 0) + n * d for p, n in path] for y, d in prof], (0, 0, s), "bumper", 1.3)

    def wheels(self):
        for iz, z in enumerate(AXLES):
            for ix, s in ((0, -1), (1, 1)):
                x0 = 0.8 + s * 0.715
                if self.k["gone"] == (ix, iz):
                    self.brake(x0, z, s)
                    continue
                flat = self.k["flat"][iz * 2 + ix]
                yaw = self.k["steer"] if iz else self.r.uniform(-1, 1)
                R = turn(0, yaw, self.r.uniform(-2, 2))
                c = A(x0, WHEEL_R - flat, z)
                a0 = self.r.uniform(0, 6)
                prof = [(0.284, -0.155), (0.29, -0.035), (0.262, 0.0), (0.176, -0.004), (0.166, -0.045), (0.0, -0.022)]
                ch = self.turned(c, (s, 0, 0), (0, np.cos(a0), np.sin(a0)), prof, 10, "tyre_hub", body=False, dens=1.6, cap=self.r.random() < 0.6)
                p = (ch.pts - c) @ R.T + c
                low = np.maximum(0.03 - p[..., 1], 0) / 0.05       # a flat tyre spreads on the floor
                p[..., 1] = np.maximum(p[..., 1], 0.002)
                p[..., 0] += s * np.minimum(low, 1.5) * 0.012 * (p[..., 0] * s > x0 * s - 0.08)
                p[..., 0] = np.clip(p[..., 0], -0.03, 1.63)
                ch.pts = p

    def brake(self, x0, z, s):
        self.turned((x0 - s * 0.10, 0.262, z), (s, 0, 0), (0, 1, 0), [(0.15, -0.06), (0.15, 0.015), (0.075, 0.025), (0.07, 0.07), (0.0, 0.074)], 8, "drum", dens=1.4)
        y = 0.0
        for i, (dx, dz, yaw) in enumerate(((0, 0, 4), (0.015, 0.01, -9), (-0.01, -0.01, 80))):         # and what it stands on
            self.S.box((x0 - s * 0.10 + dx, y + 0.0325, z + dz), (0.25 if i < 2 else 0.23, 0.065, 0.12), "brick", rot=(0, yaw + 90, self.r.uniform(-1.5, 1.5)),
                       j=0.004, skip="-y", dirt=0.6, dens=1.5)
            self.S.charts[-1].part["o"]["damp"] = 0.6
            y += 0.064

    # -- last touches
    def bend(self, p, loc):
        """What years did to the body: every panel a little out of true, the crushed roof, the lean on a missing wheel."""
        q = p.copy()
        wob = lambda f, a: a * np.sin(p[..., 2] * f + a * 900 + ord(self.name[-1])) * np.sin(p[..., 1] * 5 + p[..., 0] * 3 + f)
        q[..., 0] += wob(3.1, 0.006)
        q[..., 1] += wob(2.3, 0.005)
        x, y, z = p[..., 0], p[..., 1], p[..., 2]
        dent = lambda cx, cz, wx, wz, d: d * np.exp(-((x - cx) / wx) ** 2 - ((z - cz) / wz) ** 2)
        if self.name == "car_c":
            k = np.clip((y - 0.9) / 0.4, 0, 1)
            q[..., 1] -= k * (dent(0.60, 1.62, 0.44, 0.34, 0.19) + 0.02)
            q[..., 0] += k * dent(0.2, 1.7, 0.3, 0.4, 0.03)
            low = np.clip((y - 0.3) / 0.2, 0, 1) * np.clip((0.85 - y) / 0.2, 0, 1)
            q[..., 0] += low * (x < 0.3) * 0.035 * np.exp(-((z - 1.9) / 0.25) ** 2)
        elif self.name == "car_a":                                 # somebody backed into its wing
            low = np.clip((y - 0.35) / 0.2, 0, 1)
            q[..., 0] -= low * (x > 1.3) * 0.03 * np.exp(-((z - 3.12) / 0.16) ** 2)
            q[..., 1] -= (z > 2.9) * (y > 0.65) * dent(1.3, 3.2, 0.3, 0.2, 0.02)
        if self.k["lean"]:
            R, h = turn(0.7, 0, -self.k["lean"]), A(0.3, 0.3, 0.62)
            q = (q - h) @ R.T + h
        return q

    def finish(self):
        for ch in self.body:
            ch.pts = self.bend(ch.pts, ch.loc)
        mine = [c for c in self.S.charts[self.first:] if hasattr(c, "loc")]
        meet, own = {}, []                                         # smooth light: faces that meet within 50 degrees share a normal
        key = lambda p: tuple(np.round(p / 0.002).astype(int))
        for ch in mine:
            P = ch.pts
            ref = np.zeros_like(P)
            faces = {}
            for i in range(P.shape[0] - 1):
                for k in range(P.shape[1] - 1):
                    n = np.cross(P[i + 1, k] - P[i, k + 1], P[i + 1, k + 1] - P[i, k]) * ch.sign
                    for a, b in ((i, k), (i + 1, k), (i, k + 1), (i + 1, k + 1)):
                        meet.setdefault(key(P[a, b]), []).append(n)
                        faces.setdefault((a, b), []).append(n)
            for ab, ns in faces.items():
                ref[ab] = unit(np.sum([unit(n) for n in ns], 0))   # each face counts once, so a sharp fold still faces both ways
            own.append((ref, faces))
        for ch, (ref, faces) in zip(mine, own):
            ch.nrm = np.zeros_like(ref)
            for ab in np.ndindex(ref.shape[:2]):
                ns = [n for n in meet[key(ch.pts[ab])] if n @ ref[ab] > 0.64 * np.linalg.norm(n)]
                n = unit(np.sum(ns, 0)) if ns else ref[ab]
                ch.nrm[ab] = n if all(f @ n >= 0 for f in faces[ab]) else ref[ab]


def cars(S):
    for name in SPECS:
        c = Car(S, name)
        c.sides()
        c.lids()
        c.cabin()
        c.inside()
        c.lamps()
        c.wheels()
        c.finish()
