"""The outside of depot 6's canteen (#804), baked by bake_depot_props.py: one shape for the whole building, porch and roof included.

Frame: origin = the corner x0, z0 of the building's rectangle on the map (18, 58), x and z run like the map's, y up. The game
draws the inner 0.2 m of the walls and the flat roof slab (y 4.5..4.75) itself; this shape is everything outside that. Look
only: the colliders are the old flat boxes and the porch boxes of shells.json, so OPENINGS and PORCH below must match them.

A wall is one flat picture (Side.picture). What the plaster has lost, its niches and openings are polygons in that picture's
own metres; `remesh` swaps the picture's plain quad for real plaster, brick set back behind it and the broken edge between.
Everything else (cornice, plinth, roof, windows, gutters) is ordinary quads and point grids. Paint: depot_canteen_paint.py.
"""
import numpy as np
from cellar_props_kit import Chart, MATS, unit
import depot_canteen_paint as paint

MATS["canteen"] = paint.canteen

A = lambda *v: np.array(v, float)
UP = A(0, 1, 0)
SKIN, BRICK = 0.015, -0.022                                        # how far plaster and brick stand out of the wall's face
GLASS, REACH = -0.17, -0.2                                         # the pane; where the game's own inner wall begins
COURSE1, COURSE2, FASCIA = 0.07, 0.12, 0.09                        # the cornice, two brick courses and the board above
C0, C1, C2 = 4.18, 4.34, 4.62
PLINTH = 0.11
MARGIN = 0.06                                                      # the picture is a bit larger than its wall
SPLIT = 6.0                                                        # z where the baths' lower roof meets the main one
GABLE = 14.75                                                      # the north end wall stands above the roof from here on


# ---------------------------------------------------------------- the walls, seen from outside, going round to the right

class Side:
    """u = metres to the right along the wall, y up, d = metres out of the wall's face."""

    def __init__(self, name, start, right, length, turns, y0=0.5):
        self.name, self.start, self.right, self.length = name, A(*start), A(*right), length
        self.out, self.turns, self.y0 = np.cross(UP, A(*right)) * -1.0, turns, y0      # turns: +1 the corner sticks out, -1 it goes in
        self.windows, self.niches, self.holes, self.caps, self.bites = [], [], [], [], []

    def at(self, u, y, d=0.0):
        if u <= 1e-6:                                              # at a corner both walls move out together
            u -= d * self.turns[0]
        elif u >= self.length - 1e-6:
            u += d * self.turns[1]
        return self.start + self.right * u + UP * y + self.out * d

    def flat(self, u, y, d=0.0):
        return self.start + self.right * u + UP * y + self.out * d


def sides():
    W = Side("west", (0, 0, 6), (0, 0, 1), 9.0, (1, 1), 0.0)
    N = Side("north", (0, 0, 15), (1, 0, 0), 7.0, (1, 1))
    E = Side("east", (7, 0, 15), (0, 0, -1), 15.0, (1, 1))
    S = Side("south", (7, 0, 0), (-1, 0, 0), 5.5, (1, 1))
    B = Side("bath", (1.5, 0, 0), (0, 0, 1), 6.0, (1, -1))
    T = Side("step", (1.5, 0, 6), (-1, 0, 0), 1.5, (-1, 1))
    W.windows = [(2.5, "cracked"), (6.5, "panes")]
    N.windows = [(2.0, "boards"), (5.0, "panes")]
    E.windows = [(2.5, "panes"), (6.5, "tin"), (12.0, "cracked")]
    S.windows = [(2.75, "tin")]
    B.windows = [(3.0, "gone")]
    #            u0, u1, y0, y1, depth
    W.niches = [(7.55, 8.4, 0.5, 2.15, -0.10)]                     # a door bricked up long ago
    B.niches = [(4.35, 5.15, 1.1, 2.1, -0.09)]
    N.niches = [(3.3, 3.7, 3.0, 3.3, -0.12)]                       # an air brick
    E.niches = [(8.7, 9.6, 1.1, 2.1, -0.09)]
    return [W, N, E, S, B, T]


DOOR = (3.9, 5.1, 0.0, 2.2)                                        # on the west wall
WINDOW = (0.45, 1.1, 2.1)                                          # half its width, sill, top
PORCH = dict(x=(-1.6, -1.4), z=(9.35, 9.55, 11.45, 11.65), gap=(9.9, 11.1), top=2.5, lintel=2.2)


# ---------------------------------------------------------------- polygons

def area(p):
    p = np.asarray(p, float)
    q = np.roll(p, -1, 0)
    return ((p[:, 0] * q[:, 1] - q[:, 0] * p[:, 1]).sum()) / 2


def triangles(outer, holes=()):
    """Ear clipping; every hole is first joined to the outline by a cut. Returns triples of points (u, y), counter-clockwise."""
    p = [tuple(q) for q in (outer if area(outer) > 0 else outer[::-1])]
    cross = lambda a, b, c: (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0])

    def cuts(a, b, c, d):
        return cross(a, b, c) * cross(a, b, d) < -1e-12 and cross(c, d, a) * cross(c, d, b) < -1e-12
    rest = [[tuple(q) for q in (h if area(h) < 0 else h[::-1])] for h in holes]
    rest.sort(key=lambda h: -max(q[0] for q in h))
    for n, h in enumerate(rest):
        i = max(range(len(h)), key=lambda k: h[k][0])
        walls = [(p[k], p[(k + 1) % len(p)]) for k in range(len(p))] + [(g[k], g[(k + 1) % len(g)]) for g in rest[n:] for k in range(len(g))]
        for k in sorted(range(len(p)), key=lambda k: np.hypot(p[k][0] - h[i][0], p[k][1] - h[i][1])):
            a, b, c = p[k - 1], p[k], p[(k + 1) % len(p)]
            inside = (cross(a, b, h[i]) > 0 and cross(b, c, h[i]) > 0) if cross(a, b, c) > 0 else not (cross(a, b, h[i]) <= 0 and cross(b, c, h[i]) <= 0)
            if inside and not any(cuts(p[k], h[i], s, t) for s, t in walls):
                p = p[:k + 1] + h[i:] + h[:i + 1] + p[k:]
                break
        else:
            raise ValueError("no cut to the hole at %s" % (h[i],))
    out = []
    while len(p) > 3:
        best = None
        for k in range(len(p)):
            a, b, c = p[k - 1], p[k], p[(k + 1) % len(p)]
            s = cross(a, b, c)
            if s <= 1e-12:
                if abs(s) <= 1e-12:                                # a spike or a point on a straight line
                    best = (9, k, False)
                    break
                continue
            if any(cross(a, b, q) >= 0 and cross(b, c, q) >= 0 and cross(c, a, q) >= 0 for q in p if q not in (a, b, c)):
                continue
            longest = max(np.hypot(a[0] - b[0], a[1] - b[1]), np.hypot(c[0] - b[0], c[1] - b[1]), np.hypot(a[0] - c[0], a[1] - c[1]))
            if best is None or s / longest > best[0]:
                best = (s / longest, k, True)                      # the fattest ear, so few long slivers
        if best is None:
            raise ValueError("no ear left, %d points" % len(p))
        _, k, real = best
        if real:
            out.append((p[k - 1], p[k], p[(k + 1) % len(p)]))
        p.pop(k)
    if len(p) == 3 and cross(*p) > 1e-12:
        out.append(tuple(p))
    return out


def rect(u0, u1, y0, y1):
    return [(u0, y0), (u1, y0), (u1, y1), (u0, y1)]


def ragged(r, u, y, w, h, n=11):
    """A piece of fallen plaster: an uneven blob, w x h metres. Corners sharp, no two sides alike."""
    a = np.sort((np.arange(n) + r.uniform(-0.3, 0.3, n)) / n * 2 * np.pi)
    k = r.uniform(0.62, 1.10, n)
    k[r.permutation(n)[:max(1, n // 5)]] *= 0.55
    return [(u + w / 2 * q * np.cos(t), y + h / 2 * q * np.sin(t)) for t, q in zip(a, k)]


# ---------------------------------------------------------------- what is missing where

def wear_walls(all_sides, r):
    W, N, E, S, B, T = all_sides
    #               u, y, width, height of what fell off: a few large ones, each with its reason (the eaves, a leak, a knock)
    big = {"west": [(1.35, 3.3, 1.75, 1.05), (0.95, 1.0, 0.95, 0.5), (6.75, 3.05, 1.0, 0.72)],
           "north": [(1.05, 2.95, 1.25, 1.05), (3.5, 1.25, 0.85, 0.95), (5.9, 3.25, 1.35, 0.9)],
           "east": [(1.0, 3.2, 1.5, 0.95), (4.5, 1.7, 1.3, 1.35), (8.0, 3.3, 1.3, 0.8), (10.7, 2.0, 1.0, 1.7), (13.6, 1.2, 1.2, 0.7)],
           "south": [(1.0, 2.9, 1.1, 1.3), (4.5, 1.6, 0.9, 1.4)],
           "bath": [(1.15, 2.95, 1.55, 1.35), (3.75, 3.4, 1.15, 0.65), (1.5, 0.95, 0.9, 0.42)],
           "step": [(0.75, 2.75, 0.7, 1.35)]}
    corner = {("west", 0): "bl", ("west", 1): "tr", ("north", 1): "tl", ("east", 0): "br", ("east", 2): "tl", ("bath", 0): "br", ("south", 0): "tl"}  # of which window
    for s in all_sides:
        for u, y, w, h in big[s.name]:
            p = ragged(r, u, y, w, h, 15 if w > 1.0 else 11)
            s.holes.append(p)
            s.caps.append((p, BRICK))
        for i, (u, _) in enumerate(s.windows):
            hole = rect(u - WINDOW[0], u + WINDOW[0], WINDOW[1], WINDOW[2])
            if (s.name, i) in corner:
                k = {"bl": 0, "br": 1, "tr": 2, "tl": 3}[corner[s.name, i]]
                (cu, cy), e, f = hole[k], 1 if k in (1, 2) else -1, 1 if k > 1 else -1
                a, b = r.uniform(0.32, 0.5), r.uniform(0.3, 0.45)  # how far it eats along the window, how far away from it
                path = [(cu - e * a, cy), (cu - e * a * 0.8, cy + f * b * 0.55), (cu - e * a * 0.2, cy + f * b), (cu + e * b * 0.5, cy + f * b * 0.7),
                        (cu + e * b, cy - f * a * 0.1), (cu + e * b * 0.6, cy - f * a * 0.7), (cu, cy - f * a)]
                hole, cap = splice(hole, k, path)
                s.caps.append((cap, BRICK))
            s.holes.append(hole)
        for u0, u1, y0, y1, d in s.niches:
            s.holes.append(rect(u0, u1, y0, y1))
            s.caps.append((rect(u0, u1, y0, y1), d))
    # corners knocked off: the same heights on both walls that meet there. (wall, wall, y from, y to, how far in)
    for left, right, y0, y1, k in ((W, N, 0.75, 1.95, 0.34), (W, N, 3.0, 3.75, 0.26), (T, W, 1.7, 2.75, 0.3), (T, W, 0.6, 1.1, 0.2), (N, E, 1.2, 2.3, 0.35), (S, B, 2.0, 3.3, 0.4), (E, S, 0.7, 1.7, 0.3)):
        for s, end in ((left, 1), (right, 0)):
            ys = y0 + (y1 - y0) * np.array([0, 0.09, 0.3, 0.42, 0.66, 0.88, 1]) + np.array([0, 1, 1, 1, 1, 1, 0]) * r.uniform(-0.04, 0.04, 7)
            reach = np.array([0, *(r.permutation([0.55, 1.15, 0.5, 0.95, 0.35])), 0]) * k      # each wall lost its own shape
            e = s.length if end else 0.0
            sg = -1 if end else 1
            path = [(e + sg * q * r.uniform(0.8, 1.15), y) for q, y in zip(reach, ys)]
            s.bites.append((end, path))
            s.caps.append((path, BRICK))


def splice(hole, k, path):
    """Puts `path` in place of the hole's corner k, whichever way round it fits. Returns (hole, brick polygon)."""
    corner, before = hole[k], hole[k - 1]
    d = [np.hypot(q[0] - before[0], q[1] - before[1]) + (0 if on_line(before, corner, q) else 9) for q in (path[0], path[-1])]
    path = path if d[0] < d[1] else path[::-1]
    return hole[:k] + path + hole[k + 1:], path + [corner]


def on_line(a, b, q):
    return abs((b[0] - a[0]) * (q[1] - a[1]) - (b[1] - a[1]) * (q[0] - a[0])) < 1e-6


# ---------------------------------------------------------------- roof heights

def west_eave(z):
    return float(np.interp(z, (5.8, 7.2, 9.0, 10.6, 12.2, 13.6, 14.8), (5.16, 5.10, 4.93, 4.85, 4.88, 5.03, 5.16)))


def main_roof(x, z):
    ridge = np.interp(z, (6, 10, 15), (5.28, 5.10, 5.26))
    east = np.interp(z, (6, 9, 12, 15), (4.96, 4.88, 4.9, 5.0))
    return float(np.interp(x, (0, 3.8, 7), (west_eave(z), ridge, east)))


def bath_roof(x, z):
    west = np.interp(z, (0, 1.4, 3.4, 5, 6), (4.93, 4.88, 4.83, 4.85, 4.90))
    east = np.interp(z, (0, 3, 6), (4.86, 4.83, 4.88))
    return float(np.interp(x, (1.5, 4.3, 7), (west, 4.96 - 0.05 * np.sin(z / 6 * np.pi), east)))


def eave(s, u):
    """The top of the cornice: just under the roof."""
    p = s.flat(u, 0)
    return (main_roof if p[2] >= SPLIT - 0.001 and s.name not in ("bath",) else bath_roof)(p[0], p[2]) - 0.02


# ---------------------------------------------------------------- building it

class Canteen:
    def __init__(self, S):
        S.piece("canteen")
        S.frame()
        self.S, self.r = S, np.random.default_rng(804)
        self.sides = sides()
        wear_walls(self.sides, self.r)
        self.pictures = []                                         # (chart, function that gives its triangles); always the first charts

    def build(self):
        self.walls()
        self.porch()
        self.cornice()
        self.plinth()
        self.window_all()
        self.roof()
        self.gutters()
        pics = [ch for ch, _ in self.pictures]                     # first, remesh counts on it
        self.S.charts = pics + [c for c in self.S.charts if not any(c is p for p in pics)]
        self.S.remesh = self.remesh

    def part(self, tag, dens, **o):
        return self.S._part("canteen", dict(dens=dens / 73.0, tag=tag, dirt=0.0, dust=0.0, damp=0.0, **o))

    def sheet(self, pts, tag, out, dens=48, smooth=True, **o):
        """A grid of points facing `out` (one direction for all of it)."""
        p = np.array(pts, float)
        n = np.zeros_like(p)
        for i in range(p.shape[0] - 1):
            for k in range(p.shape[1] - 1):
                q = np.cross(p[i + 1, k] - p[i, k + 1], p[i + 1, k + 1] - p[i, k])
                q = q * (1 if q @ np.asarray(out, float) > 0 else -1)
                for a, b in ((i, k), (i + 1, k), (i, k + 1), (i + 1, k + 1)):
                    n[a, b] += q
        for ab in np.ndindex(p.shape[:2]):
            n[ab] = unit(n[ab]) if np.linalg.norm(n[ab]) > 1e-9 else unit(np.asarray(out, float))
        us = np.concatenate([[0], np.cumsum(np.maximum(np.linalg.norm(np.diff(p, axis=1), axis=2).mean(0), 1e-3))])
        vs = np.concatenate([[0], np.cumsum(np.maximum(np.linalg.norm(np.diff(p, axis=0), axis=2).mean(1), 1e-3))])
        ch = Chart(p, n, us, vs, self.part(tag, dens, **o), "", "v")
        self.S.charts.append(ch)
        return ch

    def quad(self, tl, tr, br, bl, tag, dens=48, face=None, **o):
        """Corners as seen from its front; face = the way it looks, when that is easier to say."""
        return self.sheet([[tl, tr], [bl, br]], tag, np.cross(A(*bl) - A(*tl), A(*tr) - A(*tl)) if face is None else face, dens, **o)

    def solid(self, lo, hi):
        """Only darkens what is next to it."""
        lo, hi = A(*lo), A(*hi)
        lo, hi = np.minimum(lo, hi), np.maximum(lo, hi)
        self.S.solids.append(((lo + hi) / 2, np.eye(3), (hi - lo) / 2, "canteen"))

    def block(self, s, u, y, d, w, h, t, tag, tilt=0.0, back=False, j=0.0, dens=48, skip="", **o):
        """A board or bar on wall s: centre u, y; its back at depth d, t thick, turned by `tilt` degrees in the wall's plane."""
        a = np.radians(tilt)
        k = {}
        for x in (-1, 1):
            for v in (-1, 1):
                for q in (0, 1):
                    px, py = x * w / 2, v * h / 2
                    jit = self.r.uniform(-j, j, 3)
                    k[x, v, q] = s.flat(u + px * np.cos(a) - py * np.sin(a) + jit[0], y + px * np.sin(a) + py * np.cos(a) + jit[1], d + q * t + jit[2] * q)
        faces = {"f": ((-1, 1, 1), (1, 1, 1), (1, -1, 1), (-1, -1, 1)), "l": ((-1, 1, 0), (-1, 1, 1), (-1, -1, 1), (-1, -1, 0)), "r": ((1, 1, 1), (1, 1, 0), (1, -1, 0), (1, -1, 1)),
                 "t": ((-1, 1, 0), (1, 1, 0), (1, 1, 1), (-1, 1, 1)), "b": ((-1, -1, 1), (1, -1, 1), (1, -1, 0), (-1, -1, 0))}
        for f, q in faces.items():
            if f not in skip:
                self.quad(*[k[i] for i in q], tag, dens, **o)

    # -- walls
    def picture(self, s, y0, y1, dens, tag="wall", d=SKIN, u0=None, u1=None, **o):
        u0, u1 = -MARGIN if u0 is None else u0, s.length + MARGIN if u1 is None else u1
        ch = self.quad(s.flat(u0, y1, d), s.flat(u1, y1, d), s.flat(u1, y0, d), s.flat(u0, y0, d), tag, dens, side=s, box=(u0, u1, y0, y1), **o)
        return ch

    def walls(self):
        for s in self.sides:
            top = 4.3
            ch = self.picture(s, s.y0 - 0.02, top + 0.02, {"west": 60, "bath": 56, "step": 56, "north": 56}.get(s.name, 46))
            left = [p for e, path in s.bites if e == 0 for p in path[::-1]]
            right = [p for e, path in s.bites if e == 1 for p in path]
            left.sort(key=lambda p: -p[1])
            right.sort(key=lambda p: p[1])
            low = [(0.0, s.y0), (s.length, s.y0)]
            if s.name == "west":                                   # the door is a notch in the lower edge
                a, b, _, t = DOOR
                low = [(0.0, 0.0), (a, 0.0), (a, t), (b, t), (b, 0.0), (s.length, 0.0)]
            outline = low + right + [(s.length, top), (0.0, top)] + left
            self.pictures.append((ch, lambda f, s=s, outline=outline: self.wall_mesh(f, s, outline)))

    def wall_mesh(self, emit, s, outline):
        n = s.out
        for t in triangles(outline, s.holes):
            emit([(s.at(u, y, SKIN), n, (u, y)) for u, y in t])
        for cap, d in s.caps:
            for t in triangles(cap):
                emit([(s.at(u, y, d), n, (u, y)) for u, y in t])
            loop = cap if area(cap) > 0 else cap[::-1]
            for (a, b) in zip(loop, loop[1:] + loop[:1]):
                mid = ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2)
                if min(abs(mid[0]), abs(mid[0] - s.length)) < 1e-6 or self.on_window(s, a, b):
                    continue
                self.rim(emit, s, a, b, d)
        for hole in s.holes:                                       # the plaster's own edge round the windows
            loop = hole if area(hole) > 0 else hole[::-1]
            for (a, b) in zip(loop, loop[1:] + loop[:1]):
                if self.on_window(s, a, b):
                    self.rim(emit, s, a, b, BRICK)

    def on_window(self, s, a, b):
        for u, _ in s.windows:
            for p, q in ((rect(u - WINDOW[0], u + WINDOW[0], WINDOW[1], WINDOW[2])[k - 1], rect(u - WINDOW[0], u + WINDOW[0], WINDOW[1], WINDOW[2])[k]) for k in range(4)):
                if on_line(p, q, a) and on_line(p, q, b) and abs(a[0] - u) <= WINDOW[0] + 1e-6 and abs(b[0] - u) <= WINDOW[0] + 1e-6:
                    return True
        return False

    def rim(self, emit, s, a, b, d):
        """The broken edge along a-b, from the plaster down to depth d. a-b runs counter-clockwise round the hole."""
        t = unit(A(b[0] - a[0], b[1] - a[1]))
        inn = (-t[1], t[0])
        n = unit(s.right * inn[0] + UP * inn[1])
        k = 0.03
        ua, ub = (a[0] + inn[0] * k, a[1] + inn[1] * k), (b[0] + inn[0] * k, b[1] + inn[1] * k)
        P, Q, R, V = (s.at(*a, SKIN), n, a), (s.at(*b, SKIN), n, b), (s.at(*b, d), n, ub), (s.at(*a, d), n, ua)
        emit([P, Q, R])
        emit([P, R, V])

    # -- cornice, plinth
    def stations(self, s, u0, u1, step, chips):
        """u values along a wall; each chip (u from, u to) gets a doubled station, so its ends are steep."""
        us = {round(float(u), 3) for u in np.linspace(u0, u1, max(2, int(round((u1 - u0) / step)) + 1))}
        us = {u for u in us if not any(a - 0.12 < u < b + 0.12 for a, b in chips) or u in (round(u0, 3), round(u1, 3))}
        for a, b in chips:
            us |= {a - 0.02, a, b, b + 0.02}
        return sorted(us)

    def cornice(self):
        chips = {"west": ([(0.9, 1.5), (3.05, 4.15), (5.9, 6.25), (8.0, 8.35)], [(1.0, 1.35), (3.2, 3.75)]), "north": ([(1.3, 2.2), (5.2, 5.6)], [(1.5, 2.0), (3.6, 4.3)]),
                 "east": ([(2.0, 3.1), (7.4, 7.9), (11.6, 12.8)], [(5.0, 5.6)]), "south": ([(0.9, 1.7), (3.8, 4.2)], [(1.0, 1.4)]),
                 "bath": ([(0.6, 1.1), (2.3, 3.6)], [(2.6, 3.3)]), "step": ([(0.6, 1.0)], [])}
        for s in self.sides:
            up, low = chips[s.name]
            span = [(0.0, s.length)]
            if s.name == "east":
                span = [(0.0, 9.0), (9.0, 15.0)]                   # two roofs, two heights
            for a, b in span:
                us = self.stations(s, a, b, 0.95, [c for c in up + low if a < c[0] < b])
                lost2 = lambda u: any(p - 1e-6 <= u <= q + 1e-6 for p, q in up)
                lost1 = lambda u: any(p - 1e-6 <= u <= q + 1e-6 for p, q in low)
                w = {u: self.r.uniform(-0.012, 0.012) if a < u < b else 0.0 for u in us}
                d1 = lambda u: 0.02 if lost1(u) else COURSE1 + w[u] * 0.5
                d2 = lambda u: COURSE2 if s.name == "north" else COURSE1 - 0.004 if lost2(u) else COURSE2 + w[u]
                y0 = lambda u: C0 + w[u]
                self.sheet([[s.at(u, y0(u), d1(u)) for u in us], [s.at(u, y0(u), 0.0) for u in us]], "under", (0, -1, 0), 30, side=s)
                self.sheet([[s.at(u, C1, d1(u)) for u in us], [s.at(u, y0(u), d1(u)) for u in us]], "cornice", s.out, 52, side=s)
                self.sheet([[s.at(u, C1, d2(u)) for u in us], [s.at(u, C1, min(d1(u), d2(u))) for u in us]], "under", (0, -1, 0), 30, side=s)
                if s.name == "north":
                    continue                                       # the end wall takes over from here
                lo, hi = (GABLE - 6.0 if s.name == "west" else None), (15 - GABLE if s.name == "east" and a == 0 else None)
                vs = [u for u in us if (lo is None or u < lo) and (hi is None or u > hi)]
                vs = vs + [lo] if lo is not None else [hi] + vs if hi is not None else vs
                w[vs[-1]], w[vs[0]] = w.get(vs[-1], 0.0), w.get(vs[0], 0.0)
                self.sheet([[s.at(u, C2 - 0.03, d2(u)) for u in vs], [s.at(u, C1, d2(u)) for u in vs]], "cornice", s.out, 52, side=s)
                self.sheet([[s.at(u, eave_of(s, u, a), FASCIA) for u in vs], [s.at(u, C2, FASCIA) for u in vs], [s.at(u, C2 - 0.03, d2(u)) for u in vs]], "fascia", s.out + UP * 0.3, 44, side=s)
            self.solid(s.flat(0, C0, 0.0), s.flat(s.length, 5.0, 0.14))

    def plinth(self):
        for s in self.sides:
            spans = [(0.0, s.length)]
            if s.name == "west":
                spans = [(0.0, 3.35), (5.65, 9.0)]                 # the porch stands between
            for a, b in spans:
                chips = [c for c in {"west": [(1.6, 2.1), (6.9, 7.2)], "north": [(2.7, 3.5)], "bath": [(0.8, 1.2), (4.9, 5.3)], "east": [(3.0, 3.6), (9.2, 9.7)], "south": [(1.6, 2.1)]}.get(s.name, []) if a < c[0] < b]
                us = self.stations(s, a, b, 1.0, chips)
                gone = lambda u: any(p - 1e-6 <= u <= q + 1e-6 for p, q in chips)
                w = {u: self.r.uniform(-0.035, 0.03) if a < u < b else 0.0 for u in us}
                out = lambda u: 0.045 if gone(u) else PLINTH + w[u] * 0.2
                top = lambda u: 0.565 + w[u] - (0.13 if gone(u) else 0)
                self.sheet([[s.at(u, top(u), out(u)) for u in us], [s.at(u, 0.22, out(u)) for u in us], [s.at(u, -0.05, PLINTH + 0.005) for u in us]], "plinth", s.out, 52, side=s)
                self.sheet([[s.at(u, 0.64 + w[u] * 0.6, SKIN) for u in us], [s.at(u, top(u), out(u)) for u in us]], "plinth_top", s.out + UP, 40, side=s)
            self.solid(s.flat(0, 0, 0.0), s.flat(s.length, 0.58, 0.10))

    # -- windows
    def window_all(self):
        for s in self.sides:
            for i, (u, kind) in enumerate(s.windows):
                self.window(s, u, kind)
        W = self.sides[0]                                          # the door's sides and the underside of its lintel
        a, b, _, t = DOOR
        self.quad(W.flat(a, t, REACH), W.flat(a, t, SKIN), W.flat(a, 0, SKIN), W.flat(a, 0, REACH), "jamb", 52, face=W.right)
        self.quad(W.flat(b, t, SKIN), W.flat(b, t, REACH), W.flat(b, 0, REACH), W.flat(b, 0, SKIN), "jamb", 52, face=-W.right)
        self.quad(W.flat(a, t, REACH), W.flat(b, t, REACH), W.flat(b, t, SKIN), W.flat(a, t, SKIN), "jamb", 40, face=-UP)

    def window(self, s, u, kind):
        w, y0, y1 = WINDOW
        a, b, D = u - w, u + w, GLASS
        for q, face in ((((a, y1, D), (a, y1, BRICK), (a, y0, BRICK), (a, y0, D)), s.right), (((b, y1, BRICK), (b, y1, D), (b, y0, D), (b, y0, BRICK)), -s.right),
                        (((a, y1, D), (b, y1, D), (b, y1, BRICK), (a, y1, BRICK)), -UP), (((a, y0, D), (b, y0, D), (b, y0, BRICK), (a, y0, BRICK)), UP)):
            self.quad(*[s.flat(*p) for p in q], "reveal", 48, face=face, win=(u, y0, y1))
        self.quad(s.flat(a, y1, D), s.flat(b, y1, D), s.flat(b, y0, D), s.flat(a, y0, D), "glass", 72, win=(u, y0, y1), kind=kind, side=s)
        f, o = 0.06, dict(dens=56, win=(u, y0, y1))                # frame: four bars, an upright and a bar for the small top pane
        hang = 2.2 if kind == "gone" else 0.0
        self.block(s, u - w + f / 2, 1.6, D, f, 1.0, 0.05, "frame", skip="tbl", **o)
        self.block(s, u + w - f / 2, 1.6, D, f, 1.0, 0.05, "frame", skip="tbr", **o)
        self.block(s, u, y0 + f / 2, D, 2 * w - 2 * f, f, 0.05, "frame", skip="blr", **o)
        self.block(s, u, y1 - f / 2, D, 2 * w - 2 * f, f, 0.05, "frame", skip="tlr", **o)
        if kind != "tin":
            self.block(s, u + 0.02, 1.6 - (0.09 if hang else 0), D, 0.05, 0.88 - (0.2 if hang else 0), 0.045, "frame", tilt=hang, skip="tb" if not hang else "", **o)
            self.block(s, u - 0.21, 1.78, D, 0.4, 0.042, 0.04, "frame", skip="lr", **o)
            if kind != "gone":
                self.block(s, u + 0.22, 1.78, D, 0.36, 0.042, 0.04, "frame", skip="lr", **o)
        if kind == "boards":
            for y, tilt, x, n in ((1.27, 2.0, 0.0, 1.0), (1.5, -3.5, 0.03, 1.06), (1.76, 1.2, -0.02, 0.98), (1.98, -9.0, 0.05, 0.86)):
                self.block(s, u + x, y, SKIN, n, 0.165, 0.026, "board", tilt=tilt, j=0.006, dens=60)
        if kind == "tin":                                          # a sheet nailed over it, one corner bent away
            xs, ys = np.linspace(-0.5, 0.49, 4), (2.14, 1.75, 1.4, 1.13)
            d = np.full((4, 4), SKIN + 0.012) + self.r.uniform(0, 0.012, (4, 4))
            d[3, 0], d[2, 0], d[3, 1] = 0.058, 0.04, 0.036
            g = [[s.flat(u + x + (0.03 if i == 3 and k == 0 else 0), y + (0.07 if i == 3 and k == 0 else 0) + 0.02 * x, d[i, k]) for k, x in enumerate(xs)] for i, y in enumerate(ys)]
            self.sheet(g, "tin", s.out, 60, win=(u, y0, y1))
            ed = [g[0][0], g[1][0], g[2][0], g[3][0], g[3][1], g[3][2], g[3][3], g[2][3], g[1][3], g[0][3], g[0][0]]
            self.sheet([ed, [p - s.out * 0.03 for p in ed]], "tin_edge", UP * -1, 30)
        # sill: a slab of concrete, never straight; one of them broken off half way
        half = 0.52
        lo, hi = u - half, u + half
        if s.name == "west" and kind == "cracked":
            hi = u + 0.16
        tip = [self.r.uniform(-0.014, 0.008) for _ in range(2)]
        D0, D1 = GLASS + 0.04, 0.058
        top = [[s.flat(a if lo < a else lo, y0 + 0.012, D0), s.flat(min(b, hi), y0 + 0.012, D0)], [s.flat(lo, y0 + 0.004, 0.0), s.flat(hi, y0 + 0.004, 0.0)], [s.flat(lo, y0 - 0.012 + tip[0], D1), s.flat(hi, y0 - 0.012 + tip[1], D1)]]
        self.sheet(top, "sill", UP, 60, win=(u, y0, y1))
        f0, f1 = top[2]
        dn = UP * 0.075
        self.quad(f0, f1, f1 - dn, f0 - dn, "sill", 60, win=(u, y0, y1))
        self.quad(s.flat(lo, y0 + 0.004, 0), f0, f0 - dn, s.flat(lo, y0 - 0.075, 0), "sill", 60, win=(u, y0, y1))
        self.quad(f1, s.flat(hi, y0 + 0.004, 0), s.flat(hi, y0 - 0.075, 0), f1 - dn, "sill", 60, win=(u, y0, y1))
        self.quad(f0 - dn, f1 - dn, s.flat(hi, y0 - 0.075, 0), s.flat(lo, y0 - 0.075, 0), "under", 30, side=s)
        self.solid(s.flat(lo, y0 - 0.08, 0), s.flat(hi, y0, 0.06))

    # -- roof
    def roof(self):
        r = self.r
        # each sheet: heights, its inner columns and rows, which edges hang over, and how it is torn there
        zs = [5.88, 6.05, 7.0, 7.9, 8.8, 9.4, 9.7, 10.5, 11.4, 12.2, 12.5, 13.3, 14.1, GABLE]
        over = lambda: r.uniform(0.17, 0.28)
        west, wild = [over() for _ in zs], {4: (0.12, 0.0), 5: (0.29, 0.11), 6: (0.27, 0.13), 7: (0.13, 0.0), 10: (0.29, 0.10), 9: (0.15, -0.01)}
        self.slab_of_paper(main_roof, [0, 1.3, 2.6, 3.8, 5.4, 7], zs, west, [over() for _ in zs], wild, south=None)
        zb = [0.0, 0.05, 1.0, 1.9, 2.4, 3.2, 4.0, 4.9, 5.93]
        west = [over() for _ in zb]
        self.slab_of_paper(bath_roof, [1.5, 2.8, 4.3, 5.6, 7], zb, west, [over() for _ in zb], {3: (0.12, 0.0), 4: (0.28, 0.12), 5: (0.26, 0.05)}, south=0.2)
        T = [(x, main_roof(x, 6.0)) for x in (1.38, 2.6, 3.8, 5.4, 7.1)]                   # the step between the two roofs
        self.sheet([[A(x, h - 0.005, 5.93) for x, h in T], [A(x, 4.7, 5.93) for x, h in T]], "upstand", (0, 0, -1), 40)
        self.gable()
        self.chimney(1.55, 8.35)
        self.pipe_vent(1.5, 12.0)
        self.box_vent(2.75, 2.5)
        for x, z, a in ((2.7, 10.2, 20), (4.6, 7.4, -35), (3.6, 4.4, 10)):                 # somebody weighed the paper down with bricks
            h = (main_roof if z > 6 else bath_roof)(x, z)
            self.S.box((x, h + 0.035, z), (0.25, 0.09, 0.13), "canteen", rot=(0, a, 0), skip="-y", solid=False, tag="loose", dens=40 / 73.0, dirt=0.0, dust=0.0, damp=0.0)

    def slab_of_paper(self, H, xs, zs, west, east, wild, south):
        rows, lipw, lipe = [], [], []
        for i, z in enumerate(zs):
            zz = z - (south if south and i == 0 else 0.0)
            lift = wild.get(i, (west[i], -0.045))
            hw, he = H(xs[0], z), H(xs[-1], z)
            drop = 0.05 if south and i == 0 else 0.0
            bump = [0.0 if k in (0, len(xs) - 1) or i in (0, len(zs) - 1) else self.r.uniform(-0.025, 0.025) for k in range(len(xs))]
            a = A(xs[0] - lift[0], max(hw + lift[1] - drop, 4.775), zz)
            b = A(xs[-1] + east[i], max(he - 0.05 - drop, 4.775), zz)
            rows.append([a, A(xs[0] - 0.09, hw - drop, zz)] + [A(x, H(x, z) + q - drop, zz) for x, q in zip(xs[1:-1], bump[1:-1])] + [A(xs[-1] + 0.09, he - drop, zz), b])
            lipw.append((a, A(xs[0] - 0.085, hw - 0.022, max(zz, zs[0]))))
            lipe.append((b, A(xs[-1] + 0.085, he - 0.022, max(zz, zs[0]))))
        self.sheet(rows, "roof", UP, 40)
        dn = UP * 0.018                                            # the paper has a thickness you see from below
        for lip, out in ((lipw, -1), (lipe, 1)):
            edge = [p for p, _ in lip]
            self.sheet([edge, [p - dn for p in edge]], "paper_edge", (out, 0.1, 0), 44)
            self.sheet([[p - dn for p in edge], [q for _, q in lip]], "paper_under", (0, -1, 0), 32)
        edge = rows[0]                                             # the south end, over the step or over the end wall
        self.sheet([edge, [p - dn for p in edge]], "paper_edge", (0, 0.1, -1), 44)
        z1 = zs[0] + 0.05 if south else zs[0] + 0.06
        self.sheet([[p - dn for p in edge], [A(p[0], p[1] - 0.0, -0.085 if south else z1) for p in edge]], "paper_under", (0, -1, 0), 32)

    def gable(self):
        """The north end wall stands above the roof in steps, its bricks falling off one by one."""
        top = [(-0.12, 5.23), (0.12, 5.23), (0.12, 5.34), (1.0, 5.35), (1.0, 5.43), (1.75, 5.43), (1.78, 5.36), (2.05, 5.36), (2.08, 5.63), (3.55, 5.65), (3.55, 5.55), (3.8, 5.55), (3.82, 5.45),
               (4.35, 5.45), (4.38, 5.62), (4.75, 5.62), (4.78, 5.40), (5.75, 5.38), (5.78, 5.22), (6.3, 5.22), (6.33, 5.10), (6.7, 5.10), (6.72, 4.99), (7.12, 4.97)]
        N = self.sides[1]
        poly = [(-0.12, C1), (7.12, C1)] + top[::-1]
        ch = self.picture(N, C1 - 0.02, 5.7, 52, "gable", COURSE2, -0.16, 7.16)

        def mesh(emit):
            tris = triangles(poly)
            for t in tris:
                emit([(N.flat(u, y, COURSE2), N.out, (u, y)) for u, y in t])
                emit([(N.flat(u, y, GABLE - 15), -N.out, (u, y)) for u, y in t])
        self.pictures.append((ch, mesh))
        line = [(-0.12, C1)] + top + [(7.12, C1)]
        for a, b in zip(line, line[1:]):
            f = lambda p, d: N.flat(p[0], p[1], d)
            self.quad(f(a, GABLE - 15), f(b, GABLE - 15), f(b, COURSE2), f(a, COURSE2), "gable_top", 44)

    def chimney(self, x, z):
        w, y0, y1 = 0.29, 4.8, 5.98
        c = lambda sx, sz, y, k=1.0: A(x + sx * w * k, y, z + sz * w * k)
        ring = [(-1, -1), (-1, 1), (1, 1), (1, -1)]
        for i in range(4):
            a, b = ring[i], ring[(i + 1) % 4]
            out = A(a[0] + b[0], 0, a[1] + b[1])
            self.sheet([[c(*a, y1), c(*b, y1)], [c(*a, y0), c(*b, y0)]], "chimney", out, 52, top=y1)
            k = 1.2
            self.sheet([[c(*a, y1, k), c(*b, y1, k)], [c(*a, y1), c(*b, y1)]], "chimney", (0, -1, 0), 40, top=y1)
            h = {0: (6.2, 6.2), 1: (6.2, 6.2), 2: (6.2, 6.03), 3: (6.03, 6.2)}[i]           # one corner of the crown has fallen
            self.sheet([[c(*a, h[0], k), c(*b, h[1], k)], [c(*a, y1, k), c(*b, y1, k)]], "chimney", out, 52, top=y1)
            self.sheet([[c(*a, h[0], k), c(*b, h[1], k)], [c(*a, h[0], 0.55), c(*b, h[1], 0.55)]], "chimney", UP, 40, top=y1)
            self.sheet([[c(*a, h[0], 0.55), c(*b, h[1], 0.55)], [c(*a, y1 - 0.1, 0.5), c(*b, y1 - 0.1, 0.5)]], "flue", -out, 20)
        self.sheet([[c(-1, -1, y1 - 0.1, 0.5), c(1, -1, y1 - 0.1, 0.5)], [c(-1, 1, y1 - 0.1, 0.5), c(1, 1, y1 - 0.1, 0.5)]], "flue", UP, 10)
        self.solid((x - w, 4.6, z - w), (x + w, y1, z + w))

    def tube(self, path, r, n, tag, dens=44, **o):
        return self.S.tube(path, r, n, "canteen", solid=False, dens=dens / 73.0, tag=tag, dirt=0.0, dust=0.0, damp=0.0, **o)

    def pipe_vent(self, x, z):
        h = main_roof(x, z)
        lean = A(-0.05, 0, 0.09)
        at = lambda y: A(x, h, z) + UP * y + lean * y
        self.tube([at(-0.1), at(0.45), at(0.78)], 0.125, 8, "vent", caps=False)
        self.tube([at(0.80), at(0.83), at(0.99)], [0.24, 0.235, 0.01], 8, "vent", caps=False)
        self.tube([at(0.83), at(0.80)], [0.02, 0.24], 8, "flue", caps=False, dens=20)
        for a in (0.4, 2.5, 4.6):
            d = A(np.cos(a), 0, np.sin(a)) * 0.12
            self.tube([at(0.70) + d, at(0.84) + d * 1.25], 0.012, 3, "vent", caps=False)
        self.solid(at(-0.2) - A(0.12, 0, 0.12), at(0.7) + A(0.12, 0, 0.12))

    def box_vent(self, x, z):
        h = bath_roof(x, z)
        S, o = self.S, dict(solid=False, dirt=0.0, dust=0.0, damp=0.0)
        S.box((x, h + 0.22, z), (0.5, 0.56, 0.42), "canteen", rot=(2, 7, -3), skip="-y+y", tag="louvre", dens=52 / 73.0, **o)
        S.box((x - 0.02, h + 0.54, z), (0.72, 0.035, 0.62), "canteen", rot=(4, 7, -9), tag="vent", dens=44 / 73.0, **o)
        self.solid((x - 0.25, h - 0.2, z - 0.21), (x + 0.25, h + 0.5, z + 0.21))

    # -- gutters: half pipes of thin sheet, sagging, with a piece gone
    def gutters(self):
        W, _, E, _, B, _ = self.sides
        runs = [(W, [(0.12, 4.70), (1.2, 4.68), (2.3, 4.66), (3.15, 4.60)], 0.0), (W, [(4.35, 4.60), (5.6, 4.62), (6.9, 4.56), (7.9, 4.44), (8.55, 4.20)], 0.35),
                (B, [(0.35, 4.66), (1.7, 4.60), (3.0, 4.63), (4.3, 4.62), (5.75, 4.55)], 0.0), (E, [(0.6, 4.62), (3.0, 4.55), (5.4, 4.6)], 0.0), (E, [(10.0, 4.6), (12.0, 4.53), (14.6, 4.6)], 0.2)]
        for s, line, twist in runs:
            r = 0.068
            rows_o, rows_i = [], []
            n = 5 if s.name != "east" else 4
            for t in range(n):
                a = np.pi * t / (n - 1)
                row_o, row_i = [], []
                for i, (u, y) in enumerate(line):
                    q = a + twist * i / (len(line) - 1)
                    dd, dy = 0.215 - r * np.cos(q) + 0.05 * twist * i / len(line), -r * np.sin(q)
                    row_o.append(s.flat(u, y + dy, dd))
                    row_i.append(s.flat(u, y + dy * 0.93, 0.215 + (dd - 0.215) * 0.93))
                rows_o.append(row_o)
                rows_i.append(row_i)
            self.around(rows_o, "gutter", [s.flat(u, y, 0.215) for u, y in line], 1)
            self.around(rows_i, "gutter_in", [s.flat(u, y, 0.215) for u, y in line], -1)
            for i, (u, y) in enumerate(line[:-1]):                 # the hooks it hangs on
                self.block(s, u + 0.25, y + 0.02, 0.09, 0.03, 0.02, 0.2, "iron", skip="lr", dens=30)
        # downpipes: an offset under the gutter, then along the wall, torn off above head height
        for s, u, y, low, kick in ((W, 0.3, 4.68, 2.62, 0.0), (B, 5.55, 4.54, 2.95, 0.05)):
            p = [s.flat(u, y - 0.03, 0.215), s.flat(u, y - 0.16, 0.20), s.flat(u, y - 0.42, 0.085), s.flat(u, 3.5, 0.075), s.flat(u + kick, low, 0.08 + kick)]
            self.tube(p, [0.05, 0.045, 0.045, 0.045, 0.047], 6, "gutter", caps=False)
            self.tube(p[::-1][:2], 0.041, 6, "flue", caps=False, dens=20)
            for yy in (3.9, 3.1):
                self.block(s, u + 0.01, yy, 0.0, 0.13, 0.03, 0.125, "iron", skip="", dens=36)
            self.block(s, u, 1.35, 0.0, 0.1, 0.03, 0.055, "iron", tilt=8, dens=36)            # and the hooks of the piece that is gone
            self.block(s, u + 0.01, 2.15, 0.0, 0.1, 0.03, 0.05, "iron", tilt=-14, dens=36)

    def around(self, rows, tag, axis, sign):
        """A sheet bent round a line: it faces away from the line (sign 1) or towards it."""
        p = np.array(rows, float)
        us = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(p, axis=1), axis=2).mean(0))])
        vs = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=2).mean(1))])
        n = p - np.array(axis)[None]
        n = n / np.linalg.norm(n, axis=2)[..., None] * sign
        self.S.charts.append(Chart(p, n, us, vs, self.part(tag, 44), "", "v"))

    # -- the porch
    def porch(self):
        (x0, x1), (z0, z1, z2, z3), (g0, g1), top, lin = PORCH["x"], PORCH["z"], PORCH["gap"], PORCH["top"], PORCH["lintel"]
        F = Side("porch_front", (x0, 0, z0), (0, 0, 1), z3 - z0, (0, 0), 0.0)
        I = Side("porch_back", (x1, 0, z2), (0, 0, -1), z2 - z1, (0, 0), 0.0)
        SO = Side("porch_south", (-0.0, 0, z0), (-1, 0, 0), 1.6, (0, 0), 0.0)
        NO = Side("porch_north", (x0, 0, z3), (1, 0, 0), 1.6, (0, 0), 0.0)
        SI = Side("porch_south_in", (x1, 0, z1), (1, 0, 0), 1.4, (0, 0), 0.0)
        NI = Side("porch_north_in", (0.0, 0, z2), (-1, 0, 0), 1.4, (0, 0), 0.0)
        # what fell out: bricks (deep) and whitewash is only paint. Corner bites run through both outer faces
        F.niches = [(0.12, 0.42, 1.5, 1.6, -0.06), (1.95, 2.25, 0.7, 0.9, -0.05)]
        SO.niches = [(0.5, 0.8, 1.3, 1.5, -0.06), (0.95, 1.25, 1.2, 1.3, -0.05)]
        NO.niches = [(0.45, 0.75, 0.9, 1.1, -0.06), (0.9, 1.2, 1.9, 2.0, -0.05)]
        for s in (F, I, SO, NO, SI, NI):
            for u0, u1, y0, y1, d in s.niches:
                s.holes.append(rect(u0, u1, y0, y1))
                s.caps.append((rect(u0, u1, y0, y1), d))
            ch = self.picture(s, -0.02, top + 0.02, 60, "porch", 0.0, -0.02, s.length + 0.02)
            low = [(0.0, 0.0), (s.length, 0.0)]
            if s in (F, I):
                a, b = (g0 - z0, g1 - z0) if s is F else (z2 - g1, z2 - g0)
                low = [(0.0, 0.0), (a, 0.0), (a, lin), (b, lin), (b, 0.0), (s.length, 0.0)]
            outline = low + [(s.length, top), (0.0, top)]

            def mesh(emit, s=s, outline=outline):
                for t in triangles(outline, s.holes):
                    emit([(s.flat(u, y), s.out, (u, y)) for u, y in t])
                for cap, d in s.caps:
                    for t in triangles(cap):
                        emit([(s.flat(u, y, d), s.out, (u, y)) for u, y in t])
                    for a, b in zip(cap, cap[1:] + cap[:1]):
                        t = unit(A(b[0] - a[0], b[1] - a[1]))
                        inn = (-t[1], t[0])
                        n = s.right * inn[0] + UP * inn[1]
                        P, Q, R, V = [(s.flat(*p, e), n, (p[0] + inn[0] * k, p[1] + inn[1] * k)) for p, e, k in ((a, 0, 0), (b, 0, 0), (b, d, 0.03), (a, d, 0.03))]
                        emit([P, Q, R])
                        emit([P, R, V])
            self.pictures.append((ch, mesh))
        self.quad((x0, lin, g0), (x1, lin, g0), (x1, 0, g0), (x0, 0, g0), "porch_jamb", 60)
        self.quad((x1, lin, g1), (x0, lin, g1), (x0, 0, g1), (x1, 0, g1), "porch_jamb", 60)
        self.quad((x0, lin, g0), (x0, lin, g1), (x1, lin, g1), (x1, lin, g0), "beam", 40)
        self.block(F, 1.15, 2.302, 0.0, 1.62, 0.17, 0.028, "beam", tilt=-0.5, j=0.004, dens=60)       # a concrete lintel
        self.quad((x1, 0.018, z1), (0.0, 0.018, z1), (0.0, 0.018, z2), (x1, 0.018, z2), "slab", 52)
        self.quad((x0 - 0.05, 0.018, g0), (x1, 0.018, g0), (x1, 0.018, g1), (x0 - 0.05, 0.018, g1), "slab", 52)
        # roof: tar paper on boards, tired in the middle; clear height inside never under 2.45
        xs, zs = (-1.86, -1.6, -1.05, -0.5, 0.0), (9.17, 9.4, 9.95, 10.5, 11.05, 11.6, 11.84)
        sag = lambda x, z: 2.60 + 0.045 * (x + 1.7) - 0.045 * np.exp(-((x + 0.95) / 0.5) ** 2 - ((z - 10.4) / 0.7) ** 2)
        up = [[A(x + (self.r.uniform(-0.03, 0.03) if i == 0 else 0), sag(x, z) - (0.05 if i == 0 or k in (0, 6) else 0) + (0.09 if (i, k) in ((0, 1), (0, 0)) else 0), z + (self.r.uniform(-0.04, 0.02) * (1 if k == 0 else -1) if k in (0, 6) else 0))
               for i, x in enumerate(xs)] for k, z in enumerate(zs)]
        self.sheet(up, "roof", UP, 44)
        under = [[A(max(p[0], -1.7) if i == 0 else p[0], min(2.5, p[1] - 0.075), np.clip(p[2], 9.25, 11.75)) for i, p in enumerate(row)] for row in up]
        self.sheet(under, "boards_under", (0, -1, 0), 44)
        for tops, lows, out in (([row[0] for row in up], [row[0] for row in under], (-1, 0, 0)), (up[0], under[0], (0, 0, -1)), (up[-1], under[-1], (0, 0, 1))):
            self.sheet([tops, [p - UP * 0.02 for p in tops], lows], "paper_edge", out, 44)
        self.quad((0.0, 2.80, 9.22), (0.0, 2.80, 11.78), (-0.09, 2.665, 11.78), (-0.09, 2.665, 9.22), "paper_edge", 44)         # the strip that once sealed it to the wall
        self.solid((x0, 0, z0), (0, top, z1))
        self.solid((x0, 0, z2), (0, top, z3))
        self.solid((x0, 0, z0), (x1, top, g0))
        self.solid((x0, 0, g1), (x1, top, z3))
        self.solid((-1.7, top, 9.25), (0, 2.6, 11.75))

    # -- the pictures' real triangles
    def remesh(self, meshes):
        """Called after painting. The pictures are the first charts, six corners each: read where the paint landed, then draw
        the real thing with it."""
        m = meshes["canteen", "solid"]
        new = []
        for i, (ch, mesh) in enumerate(self.pictures):
            got = m[i * 6:i * 6 + 6]
            s = ch.part["o"]["side"]
            local = np.array([[(p - s.start) @ s.right, p[1], 1.0] for p, _, _ in got])
            M = np.linalg.lstsq(local, np.array([uv for _, _, uv in got]), rcond=None)[0]

            def emit(tri, M=M):
                (p, n, _), (q, _, _), (r, _, _) = tri
                g = np.cross(q - p, r - p)
                if np.linalg.norm(g) < 1e-9:
                    return
                v = [(a, b, tuple(np.array([c[0], c[1], 1.0]) @ M)) for a, b, c in tri]
                new.extend(v if g @ n < 0 else [v[0], v[2], v[1]])  # Godot: clockwise is the front
            mesh(emit)
        meshes["canteen", "solid"] = new + m[len(self.pictures) * 6:]


def eave_of(s, u, a):
    """Height of the eave; on the east wall the station at the joint belongs to the roof of its own stretch."""
    if s.name == "east" and a > 0:
        z = 15 - u
        return bath_roof(7, z) - 0.02
    return eave(s, u)


def canteen(S):
    Canteen(S).build()
