"""The outside of depot 6's foundry (#1018), baked by bake_depot_props.py. One piece per wall. Here: `front`, the north end with
the gate and the gable, and the helpers every wall is made of; the other walls: depot_foundry_sides.py.

Frame of `front`: x = metres to the right of the hall's corner (map x + 46), y up from the ground, z = metres out of the wall's
face (map z - 140). A .bin holds +-16 m only, so the finished mesh is lowered by LOW; shells.json "skins" stands it at that
height. The game keeps the inner 0.2 m of the wall and the tar roof (its end is at z -0.4); everything outside that is here.
Look only: the colliders are the old flat boxes, so GATE must match them and nothing may reach into it.

Flat faces are pictures (Side.picture of the canteen's kit): bricks that fell out are cells of the brick bond, joined into one
polygon, cut out of the picture's face and drawn again further back. Everything else is ordinary quads. Paint, laid out over the
whole front by position: depot_foundry_paint.py.
"""
import numpy as np
from cellar_props_kit import MATS, PAL
from depot_canteen_shapes import A, UP, Canteen, Side, area, rect, triangles
import depot_foundry_paint as paint
import depot_foundry_windows as real

MATS["foundry"] = paint.foundry

LOW = 9.0
COURSE, HALF = 7 / 64, 1 / 8                                       # one brick course, half a brick: the grid things break along
DENS = 64                                                          # as the neighbours' brick (shaders/wall_photo.gdshaderinc PPM)
GLASS, REACH, THICK = -0.17, -0.2, -0.4                            # the panes; where the game's inner wall begins; the gable's back
EAVE, RIDGE, SPAN = 14.0, 18.5, 8.3                                # the tar roof: from 0.3 m outside the walls up to x 8
GATE = (5.0, 11.0, 6.5)
PIERS = [0.3, 4.4, 11.6, 15.7]                                     # pilasters: centre, all 0.6 wide and 0.25 proud
HW, OUT = 0.3, 0.25
BAYS = [(a + HW, b - HW) for a, b in zip(PIERS, PIERS[1:])]          # the wall between them
BELT, CORNICE = (7.0, 7.3), (13.7, 14.0)
OCULUS = (8.0, 16.0, 1.45, 1.75)


def roof(x):
    return EAVE + (RIDGE - EAVE) * (1 - abs(x - 8) / SPAN)


def course(y):
    """The nearest joint between two courses."""
    return round(y / COURSE) * COURSE


class Window:
    def __init__(self, name, u, w, y0, y1, rise, cols, rows, panes, seed):
        self.name, self.u0, self.u1, self.y0, self.y1, self.rise = name, u - w / 2, u + w / 2, y0, y1, rise
        self.cols, self.rows, self.panes, self.seed = cols, rows, panes, seed
        self.cu = u
        if rise:
            self.r = ((w / 2) ** 2 + rise ** 2) / (2 * rise)         # of the arch
            self.cy, self.half = y1 + rise - self.r, np.arcsin(w / 2 / self.r)
        self.notches = []                                          # bricks gone at its edge: (side 0 left / 1 right, y0, y1, how wide)
        self.fill = None                                           # bricked up to these heights: [(u0, u1, y), ...]
        self.bars = []                                             # its steel as drawn, (u0, u1, y0, y1): depot_foundry_windows.py
        self.lost, self.lone, self.ends, self.tin = (), (), [(-0.1, w + 0.1)], []      # fallen bricks of the arch, bars that hang, what is left of the sill, sheets (see sheets())

    def arc(self, out=0.0, n=8):
        """Points of the arch from left to right."""
        if not self.rise:
            return [(self.u0, self.y1 + out), (self.u1, self.y1 + out)]
        return [(self.cu + (self.r + out) * np.sin(a), self.cy + (self.r + out) * np.cos(a)) for a in np.linspace(-self.half, self.half, n + 1)]

    def top(self, u):
        if not self.rise:
            return self.y1
        return self.cy + np.sqrt(self.r ** 2 - (u - self.cu) ** 2)

    def outline(self):
        """The hole in the wall, counter-clockwise from the lower left."""
        left, right = [[q for q in self.notches if q[0] == k] for k in (0, 1)]
        p = [(self.u0, self.y0), (self.u1, self.y0)]
        for _, a, b, w in sorted(right, key=lambda q: q[1]):
            p += [(self.u1, a), (self.u1 + w, a), (self.u1 + w, b), (self.u1, b)]
        p += self.arc()[::-1]
        for _, a, b, w in sorted(left, key=lambda q: -q[1]):
            p += [(self.u0, b), (self.u0 - w, b), (self.u0 - w, a), (self.u0, a)]
        return tidy(p)


def tidy(p):
    """Without doubled points."""
    return [q for i, q in enumerate(p) if np.hypot(q[0] - p[i - 1][0], q[1] - p[i - 1][1]) > 1e-6]


def windows():
    # panes: one letter each, from the top row down. o whole, c cracked, g smashed, p paper or paint behind it, s sheet over it
    W = Window("west", 2.35, 2.4, 1.5, 12.6, 0.35, 3, 12, "ogo oco goo ogg oop oco ogo ooo sso ssc oog cop", 11)
    C = Window("mid", 8.0, 4.4, 7.8, 12.6, 0.5, 5, 5, "ogocg oggoo cossg oossp googo", 12)
    E = Window("east", 13.65, 2.4, 1.5, 12.6, 0.35, 3, 12, "oog goo oco ogg gog sso ssg ooc goo ooo ooo ooo", 13)
    c = course
    W.notches = [(1, c(3.6), c(4.05), HALF), (1, c(4.05), c(4.25), 2 * HALF), (0, c(9.2), c(9.75), HALF)]
    C.notches = [(1, c(8.0), c(8.45), 2 * HALF), (1, c(8.45), c(8.9), HALF), (0, c(11.3), c(11.65), 2 * HALF)]
    E.notches = [(0, c(6.0), c(6.45), HALF), (1, c(8.6), c(8.95), HALF)]
    W.lost, C.lost, E.lost, W.lone, E.lone = (5,), (1, 6), (2,), (3,), (8,)
    W.ends, C.ends, E.ends = [(-0.1, 1.45), (1.7, 2.5)], [(-0.1, 0.62), (0.85, 3.4), (3.6, 4.5)], [(-0.1, 2.02)]
    W.tin = [(-0.02, 10, -0.05, 1.62, 1.95, 1.5, 2)]
    C.tin = [(1.72, 4, -0.06, 1.86, 2.0, -2.0, 1), (-0.02, 5, 0.1, 0.9, 0.75, 4.0, 3)]
    E.tin = [(-0.01, 7, 0.04, 1.66, 1.75, -1.5, 0)]
    E.fill = [(0.0, 0.42, 4.2), (0.42, 0.98, 4.42), (0.98, 1.5, 3.98), (1.5, 1.8, 3.65), (1.8, 2.4, 4.09)]      # they ran out of bricks
    return [W, C, E]


def patch(r, u, y, w, h, lo, hi):
    """Bricks that fell out round (u, y), between lo and hi: whole courses, each a bit longer or shorter than the next. One polygon."""
    lo, hi = int(np.ceil(lo / HALF)), int(np.floor(hi / HALF))
    n = max(2, int(round(h / COURSE)))
    j0, rows, mid = int(round((y - h / 2) / COURSE)), [], u / HALF
    for i in range(n):
        t = (i + 0.5) / n * 2 - 1
        half = max(0.5, w / HALF / 2 * np.sqrt(1 - 0.85 * t * t) * r.uniform(0.6, 1.15))
        c = mid + r.uniform(-0.8, 0.8)
        a, b = int(round(c - half)), int(round(c + half))
        a = min(max(a, lo), hi - 1)
        b = min(max(b, a + 1), hi)
        if rows:                                                   # it must hang together
            a, b = min(a, rows[-1][1] - 1), max(b, rows[-1][0] + 1)
        rows.append((a, b))
    p = []
    for i, (_, b) in enumerate(rows):
        p += [(b, i), (b, i + 1)]
    for i, (a, _) in reversed(list(enumerate(rows))):
        p += [(a, i + 1), (a, i)]
    out = [(q * HALF, (j + j0) * COURSE) for q, j in p]
    return [q for i, q in enumerate(out) if not straight(out[i - 1], q, out[(i + 1) % len(out)])]


def straight(a, b, c):
    return abs((b[0] - a[0]) * (c[1] - b[1]) - (b[1] - a[1]) * (c[0] - b[0])) < 1e-9


def more(old, new):
    """What the corner bite `new` (a, b) takes beyond the bite `old`: rectangles (a0, a1, b0, b1)."""
    (a1, b1), (a2, b2) = old, new
    out = []
    if a2 > a1 + 1e-6 and b2 > 1e-6:
        out.append((a1 if b1 > 1e-6 else 0.0, a2, 0.0, b2))
    if b2 > b1 + 1e-6 and min(a1, a2) > 1e-6 and b1 > 1e-6:
        out.append((0.0, min(a1, a2), b1, b2))
    return out


class Foundry(Canteen):
    """The canteen's helpers (quad, sheet, block, tube, picture), other walls."""
    SEED = 1018
    LEDGES = 99.0

    def __init__(self, S):                                         # on purpose not the canteen's own: that one makes its walls
        S.frame()
        self.S, self.r, self.pictures = S, np.random.default_rng(self.SEED), []
        self.round = []                                            # (its Place, middle, radius, bars, smashed panes) of the round windows
        self.glazed = []                                           # (piece, its Place, Window) of every window you can look through
        self.place, self.shift = None, {}                          # how the wall being made lies on the map (paint.Place); piece -> what remesh takes off (x, y)

    def build(self):
        PAL.update(paint.BORROWED)                                 # taken back in remesh, the other sets must not see them
        self.make()
        pics = [ch for ch, _ in self.pictures]                     # first, remesh counts on it
        self.S.charts = pics + [c for c in self.S.charts if not any(c is p for p in pics)]
        self.S.remesh = self.remesh

    def make(self):
        self.begin("front", paint.FRONT, 16.0, 0.0, LOW)
        self.front()

    def begin(self, piece, place, length, mid, low):
        """From here on everything belongs to this wall."""
        self.S.piece(piece)
        self.place, self.shift[piece] = place, A(mid, low, 0)
        self.F = Side(piece, (0, 0, 0), (1, 0, 0), length, (0, 0), 0.0)

    # -- the canteen's helpers with our own names and material
    def part(self, tag, dens, **o):
        o["place"] = self.place
        return self.S._part("foundry", dict(dens=dens / 73.0, tag=tag, dirt=0.0, dust=0.0, damp=0.0, **o))

    def tube(self, path, r, n, tag, dens=44, **o):
        return self.S.tube(path, r, n, "foundry", solid=False, place=self.place, dens=dens / 73.0, tag=tag, dirt=0.0, dust=0.0, damp=0.0, **o)

    def solid(self, lo, hi):
        lo, hi = np.minimum(A(*lo), A(*hi)), np.maximum(A(*lo), A(*hi))
        self.S.solids.append(((lo + hi) / 2, np.eye(3), (hi - lo) / 2, self.S.name))

    def face(self, s, box, tag, mesh, d=0.0, dens=DENS, **o):
        """A picture box = (u0, u1, y0, y1) of side s and the function that draws its real triangles. A brick picture begins and
        ends on whole texels of the neighbours' bricks: then every painted pixel is one of theirs."""
        if dens == DENS:
            box = [f(v * DENS + g) / DENS for v, f, g in zip(box, (np.floor, np.ceil, np.floor, np.ceil), (1e-6, -1e-6, 1e-6, -1e-6))]
        ch = self.picture(s, box[2], box[3], dens, tag, d, box[0], box[1], **o)
        self.pictures.append((ch, mesh))

    def bar(self, lo, hi, tag, skip="", dens=DENS, **o):
        """A straight box, one quad per side. skip: l r t b f k (back)."""
        (x0, y0, z0), (x1, y1, z1) = lo, hi
        for k, q, n in (("f", ((x0, y1, z1), (x1, y1, z1), (x1, y0, z1), (x0, y0, z1)), (0, 0, 1)), ("k", ((x1, y1, z0), (x0, y1, z0), (x0, y0, z0), (x1, y0, z0)), (0, 0, -1)),
                        ("l", ((x0, y1, z0), (x0, y1, z1), (x0, y0, z1), (x0, y0, z0)), (-1, 0, 0)), ("r", ((x1, y1, z1), (x1, y1, z0), (x1, y0, z0), (x1, y0, z1)), (1, 0, 0)),
                        ("t", ((x0, y1, z0), (x1, y1, z0), (x1, y1, z1), (x0, y1, z1)), (0, 1, 0)), ("b", ((x0, y0, z1), (x1, y0, z1), (x1, y0, z0), (x0, y0, z0)), (0, -1, 0))):
            if k not in skip:
                self.quad(*q, tag, dens, face=n, **o)

    # -- a flat face with bricks missing
    def plate(self, emit, s, outline, holes, caps, d=0.0):
        """outline minus holes at depth d; every cap (polygon, depth) again further back, with the broken edge between."""
        for t in triangles(outline, holes):
            emit([(s.flat(u, y, d), s.out, (u, y)) for u, y in t])
        for poly, deep in caps:
            for t in triangles(poly):
                emit([(s.flat(u, y, deep), s.out, (u, y)) for u, y in t])
            loop = poly if area(poly) > 0 else poly[::-1]
            for a, b in zip(loop, loop[1:] + loop[:1]):
                if b[0] - a[0] > 1e-6 and a[1] > self.LEDGES:      # its floor, too high for anyone to look down on
                    continue
                self.edge(emit, s, a, b, d, deep)

    def edge(self, emit, s, a, b, d, deep):
        """The side of a hole along a-b (counter-clockwise round it), painted with the bricks next to it folded inwards."""
        if np.hypot(b[0] - a[0], b[1] - a[1]) < 1e-6:
            return
        t = A(b[0] - a[0], b[1] - a[1]) / np.hypot(b[0] - a[0], b[1] - a[1])
        inn = (-t[1], t[0])
        n, k = s.right * inn[0] + UP * inn[1], -(d - deep)
        P, Q, R, V = [(s.flat(*p, e), n, (p[0] + inn[0] * q, p[1] + inn[1] * q)) for p, e, q in ((a, d, 0), (b, d, 0), (b, deep, k), (a, deep, k))]
        emit([P, Q, R])
        emit([P, R, V])

    # ------------------------------------------------------------ the north front
    def front(self):
        F = self.F
        self.windows = windows()
        r, W = self.r, self.windows
        # where bricks are gone: x, y, width, height, how deep. Each with its reason: rain off a broken cornice, splashes, carts
        gone = [(1.85, 0.66, 1.6, 0.85, -0.06), (3.82, 5.55, 0.36, 0.9, -0.04), (0.88, 10.9, 0.30, 0.75, -0.04), (3.83, 11.2, 0.30, 0.5, -0.05), (2.9, 13.42, 0.9, 0.3, -0.04),
                (5.22, 9.6, 0.9, 1.9, -0.06), (10.78, 12.55, 0.72, 0.95, -0.05), (10.78, 10.1, 0.5, 0.45, -0.035), (5.5, 13.35, 0.7, 0.42, -0.05),
                (13.0, 0.75, 0.85, 0.42, -0.04), (14.5, 0.5, 1.1, 0.7, -0.06), (12.2, 9.55, 0.36, 1.2, -0.055), (15.12, 4.9, 0.32, 0.55, -0.04)]
        gable = [(2.2, 14.62, 1.1, 0.5, -0.05), (5.6, 15.3, 1.0, 1.3, -0.06), (13.2, 14.75, 1.7, 0.7, -0.06), (10.35, 14.75, 1.0, 0.5, -0.04), (9.95, 17.0, 0.55, 0.42, -0.05)]
        gable = [(patch(r, *q[:4], 0.7, 15.3), q[4]) for q in gable]

        def beside(u, y, w, h, deep):                              # a patch keeps to its strip of wall between pilaster and window
            k = [i for i, b in enumerate(BAYS) if b[0] < u < b[1]][0]
            lo, hi = BAYS[k][0] + 0.03, BAYS[k][1] - 0.03
            if y + h / 2 > W[k].y0 - 0.15 and y - h / 2 < W[k].y1 + W[k].rise:
                lo, hi = (lo, W[k].u0 - 0.03) if u < W[k].u0 else (W[k].u1 + 0.03, hi)
            return patch(r, u, y, w, h, lo, hi), deep
        gone = [beside(*q) for q in gone]
        for (x0, x1), y0, w in zip(BAYS, (-0.05, 6.8, -0.05), W):
            caps = [c for c in gone if x0 < c[0][0][0] < x1]
            self.bay(rect(x0, x1, y0, EAVE), (x0 - 1 / 32, x1 + 1 / 32, y0 - 0.0125 if y0 < 0 else y0, EAVE + 1 / 32), [w], caps, W)
        self.jambs()
        for w in W:
            self.window(w)
        self.gable(gable, [(1.55, 2.45, 0.10, 0.03), (6.05, 6.5, 0.06, 0.14), (8.55, 9.75, 0.03, 0.05), (12.55, 13.05, 0.16, 0.05), (13.05, 13.9, 0.03, 0.02)],
                   [0.6, 1.1, 3.0, 3.7, 4.1, 4.7, 5.4, 7.0, 7.5, 8.0, 8.35, 10.3, 10.9, 11.3, 11.9, 12.25, 14.4, 15.0, 15.4], (4, 9), ((1, 2), (2, 1), (0, 0)))
        # broken corners: side (0 left, 1 right), y from, courses. The two at the gate are the worst, the other two unlike each other
        for i, spots in enumerate(([(0, 0.45, 5), (1, 2.3, 3), (0, 8.2, 4), (1, 12.4, 2), (0, 13.9, 2)], [(1, 0.35, 6), (0, 0.9, 3), (1, 2.6, 4), (1, 6.0, 3), (0, 10.3, 5), (1, 14.3, 3)],
                                   [(0, 0.55, 8), (0, 3.1, 2), (1, 5.4, 4), (0, 9.1, 3), (1, 13.1, 4)], [(1, 1.2, 6), (0, 4.4, 2), (1, 11.0, 7)])):
            self.pier(i, PIERS[i], spots)
        self.trim()
        self.lintel()
        self.downpipe()

    def bay(self, outline, box, ws, caps, near, holes=(), **o):
        """A stretch of flat wall in one picture: the windows ws cut out of it, bricks gone (caps). near = every window that may drip on
        it; holes = other openings [(polygon, how deep its sides go)], open at the back."""
        F = self.F
        lo, hi = min(p[0] for p in outline), max(p[0] for p in outline)
        side = [(q, rect(w.u0 - q[3], w.u0, q[1], q[2]) if q[0] == 0 else rect(w.u1, w.u1 + q[3], q[1], q[2])) for w in ws for q in w.notches]
        assert all(lo < u < hi and box[2] < y < box[3] for c, _ in caps for u, y in c), "a hole leaves its wall"

        def mesh(emit):
            self.plate(emit, F, outline, [w.outline() for w in ws] + [c for c, _ in caps] + [h for h, _ in holes], caps)
            for h, deep in holes:
                for a, b in zip(h, h[1:] + h[:1]):
                    self.edge(emit, F, a, b, 0.0, deep)
            for q, poly in side:                                   # half bricks gone at the edge of the opening: back, top, bottom, end
                for t in triangles(poly):
                    emit([(F.flat(u, y, -0.07), F.out, (u, y)) for u, y in t])
                for k in {0: (3, 0, 2), 1: (0, 1, 2)}[q[0]]:
                    self.edge(emit, F, poly[k], poly[(k + 1) % 4], 0.0, -0.07)
        self.face(F, box, "wall", mesh, caps=caps + [(p, -0.07) for _, p in side], windows=near, **o)

    def jambs(self):
        """The bricks beside the gate, knocked out where carts and waggons have caught them."""
        F = self.F
        g0, g1, top = GATE
        bites = {0: [(0.55, 1.1, 1), (1.1, 1.32, 2), (2.95, 3.4, 1), (5.4, 5.62, 1)], 1: [(0.33, 0.66, 1), (0.98, 1.65, 2), (1.65, 1.97, 1), (4.05, 4.5, 1)]}
        for k, (a, b) in enumerate(((4.7, g0), (g1, 11.3))):
            e, sg = (g0, -1) if k == 0 else (g1, 1)                # the free edge and the way into the brick
            cuts = [(course(y0), course(y1), n * HALF * 0.95) for y0, y1, n in bites[k]]
            path = [(e, -0.05)]
            for y0, y1, w in cuts:
                path += [(e, y0), (e + sg * w, y0), (e + sg * w, y1), (e, y1)]
            path = tidy(path + [(e, top)])
            far = a if k == 0 else b
            outline = [(far, -0.05)] + path + [(far, top)]

            def mesh(emit, outline=outline, path=path, k=k):
                self.plate(emit, F, outline if area(outline) > 0 else outline[::-1], [], [])
                line = path if k == 1 else path[::-1]              # the opening lies to the left of the walk
                for p, q in zip(line, line[1:]):
                    self.edge(emit, F, p, q, 0.0, REACH)
            self.face(F, (a - 1 / 32, b + 1 / 32, -0.0625, top + 1 / 32), "wall", mesh, caps=[], windows=[], jamb=(e, sg))

    # -- one window: reveal, brick arch, glass, steel bars, sill, sheets
    def lath(self, w, u0, u1, y0, y1, d, skip, **o):
        """A bar of the window's steel, its back in the plane of the glass; the game draws the half that shows in the hall."""
        w.bars.append((u0, u1, y0, y1))
        self.bar((u0, y0, GLASS), (u1, y1, GLASS + d), "steel", skip, **o)

    def window(self, w):
        F, D = self.F, GLASS
        self.glazed.append((self.S.name, self.place, w))
        o = dict(win=w)
        for k, u in ((0, w.u0), (1, w.u1)):                        # where bricks are gone the reveal begins deeper
            cuts = sorted([q for q in w.notches if q[0] == k], key=lambda q: q[1])
            ys, front, y = [], [], w.y0
            for _, a, b, _w in cuts:
                ys += [(y, a), (a, b)]
                front += [0.0, -0.07]
                y = b
            ys, front = ys + [(y, w.y1)], front + [0.0]
            s = Side("reveal", (u, 0, D), (0, 0, 1), -D, (0, 0)) if k == 1 else Side("reveal", (u, 0, 0), (0, 0, -1), -D, (0, 0))
            # k 1: the right side of the hole looks left (-x); seen from there z runs to the right

            def mesh(emit, s=s, ys=ys, front=front, k=k):
                for (a, b), f in zip(ys, front):
                    if b - a > 1e-6:
                        r = rect(0.0, f - D, a, b) if k == 1 else rect(-f, -D, a, b)
                        for t in ((r[0], r[1], r[2]), (r[0], r[2], r[3])):
                            emit([(s.flat(*p), s.out, p) for p in t])
            self.face(s, (0.0, -D, w.y0, w.y1), "reveal", mesh, **o)
        if w.rise:
            self.arch(w)
        else:
            self.soldiers(w)
        # glass: one picture, every pane its own story. Only the papered panes stay in the shape, the rest is real glass in the game
        self.quad(A(w.u0, w.y1 + w.rise, D), A(w.u1, w.y1 + w.rise, D), A(w.u1, w.y0, D), A(w.u0, w.y0, D), "glass", 52, **o)
        cw, rh = (w.u1 - w.u0) / w.cols, (w.y1 - w.y0) / w.rows
        low = max([q[2] for q in w.fill]) if w.fill else w.y0
        w.bricked = min([q[2] for q in w.fill]) if w.fill else w.y0
        b = dict(dens=48, win=w)
        for i in range(1, w.cols):
            u = w.u0 + i * cw
            self.lath(w, u - 0.022, u + 0.022, min(low, w.bricked - 0.05 if w.fill else low), w.top(u), 0.045, "ktb", **b)
        for u, sk in ((w.u0, "l"), (w.u1 - 0.05, "r")):
            self.lath(w, u, u + 0.05, w.y0, w.y1, 0.05, "ktb" + sk, **b)
        self.lath(w, w.u0, w.u1, w.y0, w.y0 + 0.06, 0.05, "kblr", **b)
        lone = w.lone                                              # a bar that rusted through and hangs
        for k in range(1, w.rows):
            y = w.y0 + k * rh
            if w.fill and y < w.bricked:
                continue
            big = 0.04 if k % 4 == 0 else 0.022
            if k in lone:
                self.block(F, w.u0 + cw * 0.5, y - 0.10, D + 0.01, cw * 0.98, 0.044, 0.04, "steel", tilt=-13, **b)
                self.lath(w, w.u0 + cw, w.u1, y - big, y + big, 0.045, "klr", **b)
            else:
                self.lath(w, w.u0, w.u1, y - big, y + big, 0.05 if k % 4 == 0 else 0.04, "klr", **b)
        if w.fill:
            self.infill(w)
        self.sheets(w, cw, rh)
        # sill: bricks laid flat and sloping, some gone
        ends = w.ends
        y = w.y0
        self.sheet([[A(w.u0, y + 0.012, D), A(w.u1, y + 0.012, D)], [A(w.u0, y + 0.002, 0.0), A(w.u1, y + 0.002, 0.0)]], "sill", UP, DENS, **o)
        for a, c in ends:
            a, c = w.u0 + a, w.u0 + c
            t = [self.r.uniform(-0.012, 0.004) for _ in range(2)]
            P = [A(a, y + 0.002, 0.0), A(c, y + 0.002, 0.0), A(c, y - 0.022 + t[1], 0.1), A(a, y - 0.022 + t[0], 0.1)]
            dn = UP * 0.1
            self.sheet([[P[0], P[1]], [P[3], P[2]]], "sill", UP, DENS, **o)
            self.quad(P[3], P[2], P[2] - dn, P[3] - dn, "sill", DENS, **o)
            self.quad(P[0], P[3], P[3] - dn, P[0] - dn, "sill", DENS, face=(-1, 0, 0), **o)
            self.quad(P[2], P[1], P[1] - dn, P[2] - dn, "sill", DENS, face=(1, 0, 0), **o)
            self.quad(P[3] - dn, P[2] - dn, P[1] - dn, P[0] - dn, "under", 32, face=(0, -1, 0))
            self.solid((a, y - 0.12, 0.0), (c, y, 0.1))

    def arch(self, w):
        F, D, o = self.F, GLASS, dict(win=w)
        # the arch: bricks on end, 5 cm proud, a few fallen
        arc, lost = w.arc(), w.lost
        line = [(arc[i + k], 0.0 if i in lost else 0.05) for i in range(8) for k in (0, 1)]
        self.sheet([[A(*q, D) for q, _ in line], [A(*q, z) for q, z in line]], "soffit", (0, -1, 0), DENS, **o)
        up = w.arc(0.25)
        box = (up[0][0] - 1 / 32, up[-1][0] + 1 / 32, w.y1 - 0.02, w.cy + w.r + 0.28)

        def arch(emit):
            for i in range(8):
                if i in lost:
                    continue
                q = [arc[i], arc[i + 1], up[i + 1], up[i]]
                for t in ((q[0], q[1], q[2]), (q[0], q[2], q[3])):
                    emit([(F.flat(*p, 0.05), F.out, p) for p in t])
                self.fold(emit, up[i], up[i + 1], 0.05)            # its top, then its broken ends
                if i == 0 or i - 1 in lost:
                    self.fold(emit, arc[i], up[i], 0.05)
                if i == 7 or i + 1 in lost:
                    self.fold(emit, up[i + 1], arc[i + 1], 0.05)
        self.face(F, box, "arch", arch, 0.05, **o)
    def soldiers(self, w):
        """A straight opening: a course of bricks on end over it, two courses high; w.lost = bricks of it that fell."""
        D, o = GLASS, dict(win=w)
        self.quad(A(w.u0, w.y1, 0), A(w.u1, w.y1, 0), A(w.u1, w.y1, D), A(w.u0, w.y1, D), "soffit", DENS, face=(0, -1, 0), **o)
        a, b, y0, y1, n = w.u0 - 0.125, w.u1 + 0.125, w.y1, w.y1 + 0.25, COURSE
        cuts = sorted(w.lost)
        for p, q in zip([-1] + cuts, cuts + [int(round((b - a) / n))]):
            u0, u1 = a + (p + 1) * n, min(a + q * n, b)
            if u1 - u0 > 0.01:
                self.bar((u0, y0, 0.0), (u1, y1, 0.04), "soldier", "k", **o)

    def fold(self, emit, a, b, d):
        """The side of something that stands d out of the wall, along a-b of its outline (clockwise round it)."""
        F = self.F
        t = A(b[0] - a[0], b[1] - a[1]) / np.hypot(b[0] - a[0], b[1] - a[1])
        out = (-t[1], t[0])
        n = F.right * out[0] + UP * out[1]
        P, Q, R, V = [(F.flat(*p, e), n, (p[0] - out[0] * k, p[1] - out[1] * k)) for p, e, k in ((a, d, 0), (b, d, 0), (b, 0.0, d), (a, 0.0, d))]
        emit([P, Q, R])
        emit([P, R, V])

    def infill(self, w):
        """The lower part bricked up from outside, 7 cm back, with whatever bricks there were."""
        F, d = self.F, -0.07
        top = []
        for a, b, y in w.fill:
            top += [(w.u0 + a, course(y)), (w.u0 + b, course(y))]
        outline = [(w.u0, w.y0), (w.u1, w.y0)] + top[::-1]

        def mesh(emit):
            self.plate(emit, F, tidy(outline), [], [], d)
            for a, b in zip(top, top[1:]):
                if np.hypot(b[0] - a[0], b[1] - a[1]) > 1e-6:
                    P = [(F.flat(*a, d), a), (F.flat(*b, d), b), (F.flat(*b, GLASS), b), (F.flat(*a, GLASS), a)]
                    t = A(b[0] - a[0], b[1] - a[1])
                    n = (F.right * -t[1] + UP * t[0]) / np.linalg.norm(t)
                    for q in ((0, 1, 2), (0, 2, 3)):
                        emit([(P[i][0], n, (P[i][1][0], P[i][1][1] - (0.1 if i > 1 else 0.0))) for i in q])
        self.face(F, (w.u0, w.u1, w.y0, max(y for _, _, y in w.fill) + 0.06), "infill", mesh, d, win=w)

    def sheets(self, w, cw, rh):
        """Tin nailed over broken panes: x, y of its lower left corner, (as the lower edge of a row of panes and metres from it), size, tilt, which corner has come away."""
        y = lambda k: w.y0 + (w.rows - k) * rh                     # the lower edge of row k - 1, counted from the top
        for u, row, dy, a, b, tilt, corner in w.tin:
            v = y(row) + dy
            c, s = np.cos(np.radians(tilt)), np.sin(np.radians(tilt))
            n = 4
            g = []
            for i in range(n):
                row = []
                for k in range(n):
                    p, q = a * k / (n - 1), b * (1 - i / (n - 1))
                    far = {0: (p / a, q / b), 1: (1 - p / a, q / b), 2: (1 - p / a, 1 - q / b), 3: (p / a, 1 - q / b)}[corner]
                    curl = max(0.0, 1 - sum(far) * 1.35)           # 1 at the loose corner
                    row.append(A(w.u0 + u + p * c - q * s, v + p * s + q * c, GLASS + 0.055 + self.r.uniform(0, 0.014) + 0.20 * curl ** 1.6))
                g.append(row)
            self.sheet(g, "tin", (0, 0, 1), 56, win=w)
            ed = g[0] + [g[1][-1], g[2][-1]] + g[3][::-1] + [g[2][0], g[1][0], g[0][0]]
            self.sheet([ed, [p - A(0, 0, 0.025) for p in ed]], "tin_edge", (0, -1, 0), 24)

    # -- gable
    def skyline(self, lost, xs):
        """The top of the brick over the roof, left to right. Never below the slope, so no night shows under it.
        lost = the missing chunks: x from, x to, what is left of the parapet at both ends (m over the slope); xs = where it bends."""
        r = self.r
        keep = lambda x: 0.36 + 0.06 * np.sin(x * 2.1 + 1) + r.uniform(-0.03, 0.03)
        pts = [(x, roof(x) + keep(x)) for x in xs if not any(a <= x <= b for a, b, _, _ in lost)]
        ends = [v for a, b, _, _ in lost for v in (a, b)]
        for a, b, ha, hb in lost:
            n = max(1, int(round((b - a) / 0.42)))
            cut = np.linspace(a, b, n + 1)
            for p, q in zip(cut, cut[1:]):                         # steps, as bricks come off: flat on each stretch
                t = (p - a) / (b - a)
                y = max(roof(p), roof(q)) + ha + (hb - ha) * t
                pts += [(p + 1e-4, y), (q - 1e-4, y)]
            pts += [(v, roof(v) + keep(v)) for v in (a, b) if ends.count(v) == 1]
        assert all(y >= roof(x) + 0.015 for x, y in pts), "the gable dips under the roof"
        return sorted(pts)

    def gable(self, gone, lost, xs, fallen, smashed):
        """fallen = bricks gone from the ring of the round window, smashed = its panes (column, row from below) without glass."""
        F = self.F
        line = self.skyline(lost, xs)
        line = [(0.0, roof(0.0) + 0.3)] + line + [(16.0, roof(16.0) + 0.3)]
        self.line = line
        cx, cy, r0, r1 = OCULUS
        ang = np.linspace(0, 2 * np.pi, 13)[:-1]
        ring = lambda r: [(cx + r * np.cos(a), cy + r * np.sin(a)) for a in ang]
        outline = [(0.0, EAVE), (16.0, EAVE)] + line[::-1]

        def mesh(emit):
            self.plate(emit, F, outline, [ring(r0)] + [c for c, _ in gone], gone)
            for a, b in zip(line, line[1:]):                       # the top of the wall and its back, down to under the roof
                if b[0] - a[0] > 1e-3:
                    back = [a, b, (b[0], roof(b[0]) - 0.08), (a[0], roof(a[0]) - 0.08)]
                    for t in ((0, 1, 2), (0, 2, 3)):
                        emit([(F.flat(*back[i], THICK), -F.out, back[i]) for i in t])
                t = A(b[0] - a[0], b[1] - a[1])
                n = (F.right * -t[1] + UP * t[0]) / np.linalg.norm(t)
                P = [(a, 0.0, 0.0), (b, 0.0, 0.0), (b, THICK, 0.3), (a, THICK, 0.3)]
                for q in ((0, 1, 2), (0, 2, 3)):
                    emit([(F.flat(*P[i][0], P[i][1]), n, (P[i][0][0], P[i][0][1] - P[i][2])) for i in q])
        self.face(F, (-1 / 32, 16 + 1 / 32, EAVE - 1 / 32, 19.0), "wall", mesh, caps=gone, windows=[])
        # the raking band: two courses of brick 0.1 proud along both slopes, off wherever the parapet has gone
        whole, x = [], 0.6
        for a, b, _, _ in lost + [(4.1, 4.7, 0, 0), (11.3, 11.9, 0, 0), (15.4, 16, 0, 0)]:
            whole.append((a, b))
        cuts, spans = sorted(whole), []
        for a, b in cuts:
            if a - x > 0.1:
                spans.append((x, a))
            x = b
        for a, b in spans:
            for p, q in ([(a, 8.0), (8.0, b)] if a < 8.0 < b else [(a, b)]):
                y = lambda u, k: roof(u) + k
                f = [(p, y(p, 0.02)), (q, y(q, 0.02)), (q, y(q, -0.26)), (p, y(p, -0.26))]
                self.quad(*[A(*v, 0.1) for v in f], "rake", DENS, face=(0, 0, 1))
                self.quad(A(*f[3], 0.1), A(*f[2], 0.1), A(*f[2], 0.0), A(*f[3], 0.0), "under", 32, face=(0, -1, 0))
                self.quad(A(*f[0], 0.0), A(*f[1], 0.0), A(*f[1], 0.1), A(*f[0], 0.1), "rake", 40, face=UP)
                if p in [v for _, v in cuts]:
                    self.quad(A(*f[0], 0.0), A(*f[0], 0.1), A(*f[3], 0.1), A(*f[3], 0.0), "rake", DENS, face=(-1, 0, 0))
                if q in [v for v, _ in cuts]:
                    self.quad(A(*f[1], 0.1), A(*f[1], 0.0), A(*f[2], 0.0), A(*f[2], 0.1), "rake", DENS, face=(1, 0, 0))
        # the round window: a deep brick ring, dirty glass, a steel cross
        o = dict(dens=52, oculus=OCULUS)
        ins, out = ring(r0), ring(r1)
        for i in range(12):
            j = (i + 1) % 12
            a = (ang[i] + np.pi / 12)
            d = A(np.cos(a), np.sin(a), 0)
            z = 0.0 if i in fallen else 0.06
            self.quad(A(*ins[i], z), A(*ins[j], z), A(*ins[j], GLASS), A(*ins[i], GLASS), "soffit", 48, face=-d)
        ring_box = (cx - r1 - 1 / 32, cx + r1 + 1 / 32, cy - r1 - 1 / 32, cy + r1 + 1 / 32)

        def band(emit):
            for i in range(12):
                if i in fallen:
                    continue
                j = (i + 1) % 12
                q = [ins[i], out[i], out[j], ins[j]]
                for t in ((0, 1, 2), (0, 2, 3)):
                    emit([(F.flat(*q[k], 0.06), F.out, q[k]) for k in t])
                self.fold(emit, out[j], out[i], 0.06)
                if (i - 1) % 12 in fallen:
                    self.fold(emit, out[i], ins[i], 0.06)
                if j in fallen:
                    self.fold(emit, ins[j], out[j], 0.06)
        self.face(F, ring_box, "ring", band, 0.06, oculus=OCULUS)

        # its picture stays, so that no other picture moves, but nothing is drawn with it: the glass is real (depot_foundry_windows.py)
        self.face(F, (cx - r0, cx + r0, cy - r0, cy + r0), "round_glass", lambda emit: None, GLASS, 52, oculus=OCULUS, smashed=smashed)
        bars = []
        for u in (-0.48, 0.48):
            h = np.sqrt(r0 ** 2 - u * u) * 0.985
            self.bar((cx + u - 0.025, cy - h, GLASS), (cx + u + 0.025, cy + h, GLASS + 0.045), "steel", "ktb", dens=48)
            self.bar((cx - h, cy + u - 0.025, GLASS), (cx + h, cy + u + 0.025, GLASS + 0.04), "steel", "klr", dens=48)
            bars += [(u - 0.025, u + 0.025, -h, h), (-h, h, u - 0.025, u + 0.025)]
        self.round.append((self.place, (cx, cy), r0, bars, smashed))

    # -- pilasters, with bricks out of their corners
    def pier(self, i, x, spots, stump=2):
        corner = i in (0, 3)
        top = 15.0 if corner else 17.05
        self.pilaster(i, x, top, spots)
        # over the eave it is a pier of its own, as thick as the gable, with a pinnacle
        low = EAVE if corner else min(roof(x - HW), roof(x + HW)) - 0.1
        self.bar((x - HW, low, THICK), (x + HW, top, 0.0), "pier_top", "ftb")
        self.pinnacle(i, x, top, stump)

    def pilaster(self, i, x, top, spots):
        """spots = its broken corners: (0 left / 1 right, y from, courses)."""
        F, r = self.F, self.r
        rows = {0: {}, 1: {}}
        for k, y, n in spots:
            j0 = int(round(y / COURSE))
            for j in range(n):
                edge = j in (0, n - 1)
                a, b = (r.integers(1, 3), 1) if edge else (r.integers(2, 4), r.integers(1, 3))
                rows[k][j0 + j] = (a * 0.105, b * 0.085)           # b at most 0.17: the wall ends behind must stay covered
        steps = {k: self.runs(rows[k], top) for k in rows}         # [(y0, y1, a, b)] from the ground to the top
        X = {0: x - HW, 1: x + HW}
        left, right = [], []
        for y0, y1, a, _ in steps[0]:
            left += [(X[0] + a, y0), (X[0] + a, y1)]
        for y0, y1, a, _ in steps[1]:
            right += [(X[1] - a, y0), (X[1] - a, y1)]
        outline = tidy(right + left[::-1])

        def mesh(emit):
            self.plate(emit, F, outline, [], [], OUT)
            for k, sg in ((0, 1), (1, -1)):
                was = (0.0, 0.0)
                inn = A(sg, 0, 0)                                  # from this corner into the pilaster
                for y0, y1, a, b in steps[k] + [(top, top, 0.0, 0.0)]:
                    for rects, up in ((more(was, (a, b)), 1.0), (more((a, b), was), -1.0)):     # the floor of a gap; bricks still over one
                        for a0, a1, b0, b1 in rects:
                            q = [(X[k] + sg * p, z) for p, z in ((a0, b0), (a1, b0), (a1, b1), (a0, b1))]
                            for t in ((0, 1, 2), (0, 2, 3)):
                                emit([(F.flat(q[v][0], y0, OUT - q[v][1]), UP * up, (q[v][0], y0 - up * q[v][1])) for v in t])
                    if a > 0:
                        p = [(X[k], y0), (X[k] + sg * a, y0), (X[k] + sg * a, y1), (X[k], y1)]
                        for t in ((0, 1, 2), (0, 2, 3)):
                            emit([(F.flat(*p[v], OUT - b), F.out, p[v]) for v in t])
                            e = [(y0, 0.0), (y0, b), (y1, b), (y1, 0.0)]
                            emit([(F.flat(X[k] + sg * a, e[v][0], OUT - e[v][1]), -inn, (X[k] + sg * (a + e[v][1]), e[v][0])) for v in t])
                    was = (a, b)
        self.face(F, (X[0] - 1 / 64, X[1] + 1 / 64, -0.0625, top), "pier", mesh, OUT, pier=i, caps=[(rect(min(X[k], X[k] + g * a), max(X[k], X[k] + g * a), y0, y1), 0) for k, g in ((0, 1), (1, -1)) for y0, y1, a, _ in steps[k] if a > 0], windows=[])
        for k in (0, 1):
            s = Side("pier_side", (X[0], 0, 0), (0, 0, 1), OUT, (0, 0)) if k == 0 else Side("pier_side", (X[1], 0, OUT), (0, 0, -1), OUT, (0, 0))
            pts = []
            for y0, y1, _, b in steps[k]:
                pts += [((OUT - b) if k == 0 else b, y0), ((OUT - b) if k == 0 else b, y1)]
            far = 0.0 if k == 0 else OUT
            poly = tidy([(far, -0.05)] + pts + [(far, top)])

            def flank(emit, s=s, poly=poly):
                for t in triangles(poly):
                    emit([(s.flat(*p), s.out, p) for p in t])
            self.face(s, (0.0, OUT, -0.0625, top), "pier", flank, pier=i, caps=[], windows=[])
        self.solid((X[0], 0, 0.0), (X[1], top, OUT - 0.01))

    def runs(self, rows, top):
        """[(y0, y1, a, b)] from the ground up; stretches of whole corner have a = b = 0."""
        out, y = [], -0.05
        for j in sorted(rows):
            y0, y1 = j * COURSE, min((j + 1) * COURSE, top)
            if y0 > y + 1e-6:
                out.append((y, y0, 0.0, 0.0))
            out.append((y0, y1, *rows[j]))
            y = y1
        if top > y + 1e-6:
            out.append((y, top, 0.0, 0.0))
        return out

    def pinnacle(self, i, x, top, stump):
        z = (OUT + THICK) / 2
        lo, hi = (x - 0.4, THICK - 0.07), (x + 0.4, OUT + 0.07)
        o = dict(pier=i)
        y1, tip = top + 0.26, top + 0.62
        if i == stump:                                             # broken: half the cap is gone, a stump of brick stands out of it
            self.bar((lo[0], top, lo[1]), (x + 0.02, y1 - 0.04, hi[1]), "cap", "", **o)
            self.bar((x - 0.34, y1 - 0.04, lo[1] + 0.1), (x - 0.12, y1 + 0.12, hi[1] - 0.16), "cap", "b", **o)
            self.bar((x + 0.02, top, lo[1] + 0.12), (x + 0.24, top + 0.11, hi[1] - 0.1), "cap", "lb", **o)
            self.quad(A(x, top, THICK), A(x + HW, top, THICK), A(x + HW, top, OUT), A(x, top, OUT), "cap", face=UP, **o)
            return
        lean = [(0.0, 0.0), (0.03, -0.02), (-0.03, -0.01), (-0.02, 0.03)][i]
        self.bar((lo[0], top, lo[1]), (hi[0], y1, hi[1]), "cap", "t", **o)
        c = [A(lo[0], y1, lo[1]), A(hi[0], y1, lo[1]), A(hi[0], y1, hi[1]), A(lo[0], y1, hi[1])]
        p = [A(x + lean[0] + sx * 0.09, tip - (0.09 if i == 3 and sx > 0 else 0.0), z + lean[1] + sz * 0.09) for sx, sz in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
        for a in range(4):
            b = (a + 1) % 4
            m = (c[a] + c[b]) / 2 - A(x, y1, z)
            self.quad(p[a], p[b], c[b], c[a], "cap", face=m + UP * 0.6, **o)
        self.quad(p[0], p[1], p[2], p[3], "cap", face=UP, **o)

    # -- belt and cornice: two courses each, the upper one further out, bricks gone here and there
    def trim(self):
        r = self.r
        W, _, E = self.windows
        free = lambda a, b, gaps: [(p, q) for p, q in zip([a] + [g[1] for g in gaps], [g[0] for g in gaps] + [b]) if q - p > 0.05]
        #          from, to, gaps in the upper course, gaps in the lower one
        bays = {BELT: [(0.6, W.u0, [], []), (W.u1, 4.1, [(3.86, 4.1)], []), (4.7, 11.3, [(5.5, 6.35), (9.1, 9.35)], [(5.75, 6.1), (8.2, 8.7)]), (11.9, E.u0, [], [(11.9, 12.1)]), (E.u1, 15.4, [(14.85, 15.1)], [])],
                CORNICE: [(0.6, 4.1, [(1.35, 2.3), (3.5, 3.72)], [(1.6, 2.0)]), (4.7, 11.3, [(4.95, 5.2), (6.4, 7.85), (10.4, 10.75)], [(6.9, 7.6), (9.0, 9.4)]), (11.9, 15.4, [(12.3, 12.7), (13.6, 14.2)], [(13.7, 14.0)])]}
        for (y0, y1), parts in bays.items():
            mid = y0 + 0.13
            for a, b, up, low in parts:
                for p, q in free(a, b, low):
                    self.course(p, q, y0, mid, 0.06, a, b)
                for p, q in free(a, b, up):
                    self.course(p, q, mid, y1 + r.uniform(-0.006, 0.006), 0.12, a, b)
                self.solid((a, y0, 0.0), (b, y1, 0.11))

    def course(self, u0, u1, y0, y1, d, a, b, hidden=(0.6, 4.7, 11.9, 4.1, 11.3, 15.4)):
        """Bricks u0..u1 of a course that runs from a to b; its ends show only where it is broken or stops at a window, not at `hidden` (a pilaster)."""
        self.bar((u0, y0, 0.0), (u1, y1, d), "trim", "kb" + ("l" if u0 <= a + 1e-6 and a in hidden else "") + ("r" if u1 >= b - 1e-6 and b in hidden else ""))
        self.quad(A(u0, y0, d), A(u1, y0, d), A(u1, y0, 0), A(u0, y0, 0), "under", 32, face=(0, -1, 0))

    # -- the steel beam over the gate: an I on its side view, between the two pilasters
    def lintel(self):
        a, b, y0, y1 = 4.7, 11.3, GATE[2], 6.8
        o = dict(dens=52)
        self.quad(A(a, y1, -0.08), A(b, y1, -0.08), A(b, y0, -0.08), A(a, y0, -0.08), "beam", face=(0, 0, 1), **o)
        for p, q, d in ((y0, y0 + 0.035, 0.09), (y1 - 0.035, y1, 0.09)):
            self.quad(A(a, q, d), A(b, q, d), A(b, p, d), A(a, p, d), "beam", face=(0, 0, 1), **o)
            self.quad(A(a, q, -0.08), A(b, q, -0.08), A(b, q, d), A(a, q, d), "beam", face=UP, **o)
            self.quad(A(a, p, d), A(b, p, d), A(b, p, REACH if p == y0 else -0.08), A(a, p, REACH if p == y0 else -0.08), "beam", face=(0, -1, 0), **o)
        for u in (5.3, 8.0, 10.7):                                 # stiffeners between the flanges
            self.bar((u - 0.012, y0 + 0.035, -0.08), (u + 0.012, y1 - 0.035, 0.075), "beam", "ktb", **o)
        self.solid((a, y1 - 0.03, 0.0), (b, y1, 0.09))
        self.solid((a, y0, 0.0), (b, y0 + 0.03, 0.09))

    # -- a downpipe from the gutter behind the corner, torn off and bent at the bottom
    def downpipe(self):
        F, u = self.F, 15.13
        p = [(u + 0.05, 13.55, 0.0), (u + 0.02, 13.4, 0.17), (u, 13.1, 0.19), (u, 9.4, 0.10), (u - 0.02, 5.9, 0.10), (u - 0.1, 4.75, 0.15), (u - 0.34, 4.2, 0.27)]
        self.tube([F.flat(*q) for q in p], [0.062, 0.062, 0.06, 0.06, 0.06, 0.057, 0.066], 6, "pipe", caps=False)
        self.tube([F.flat(*q) for q in p[::-1][:2]], 0.05, 6, "flue", caps=False, dens=20)
        for y, t in ((12.4, 4), (9.4, -3), (6.6, 9)):              # hooks; two more where the lost piece hung
            self.block(F, u, y, 0.0, 0.17, 0.035, 0.17, "iron", tilt=t, dens=36)
        for y, t in ((3.2, -12), (1.75, 7)):
            self.block(F, u + 0.02, y, 0.0, 0.13, 0.03, 0.07, "iron", tilt=t, dens=36)

    # -- the pictures' real triangles
    def remesh(self, meshes):
        """Called after painting (bake_depot_props.py). The pictures are the first charts, six corners each: read where the paint
        landed, draw the real thing with it. Then each piece moves by its shift."""
        for k in paint.BORROWED:
            del PAL[k]
        for piece, off in self.shift.items():
            pics = [p for p in self.pictures if p[0].part["piece"] == piece]
            m = meshes[piece, "solid"]
            new = []
            for i, (ch, mesh) in enumerate(pics):
                got, s = m[i * 6:i * 6 + 6], ch.part["o"]["side"]
                local = np.array([[(p - s.start) @ s.right, p[1], 1.0] for p, _, _ in got])
                M = np.linalg.lstsq(local, np.array([uv for _, _, uv in got]), rcond=None)[0]

                def emit(tri, M=M):
                    (p, n, _), (q, _, _), (v, _, _) = tri
                    g = np.cross(q - p, v - p)
                    if np.linalg.norm(g) < 1e-9:
                        return
                    t = [(a, b, tuple(np.array([c[0], c[1], 1.0]) @ M)) for a, b, c in tri]
                    new.extend(t if g @ n < 0 else [t[0], t[2], t[1]])  # Godot: clockwise is the front
                mesh(emit)
            done = [(p - off, n, uv) for p, n, uv in new + m[len(pics) * 6:]]
            meshes[piece, "solid"] = real.clear(done, [w for q, _, w in self.glazed if q == piece], off)


def foundry(S):
    Foundry(S).build()
