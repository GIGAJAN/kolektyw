"""The machines of depot 6's workshops hall (#609), baked by bake_depot_props.py: an engine lathe and a C-frame stamping press.

Origin = the back left corner of the machine's floor box, seen from the operator: x along the front, y up, +z towards the
operator. The game keeps its own box collider, so everything but the flat litter stays inside LATHE_BOX / PRESS_BOX.
Geometry goes to the silhouette; bolts, doors, plates and scales are painted (depot_machines_paint.py), which reads P = metres
on the machine, so a number here and a stain there mean the same spot.
"""
import numpy as np
from cellar_props_kit import Chart, MATS, turn, unit
import depot_machines_paint as paint

MATS["machine"] = paint.machine

A = lambda *v: np.array(v, float)
X, Y, Z = np.eye(3)
LATHE_BOX, PRESS_BOX = (3.0, 1.25, 1.2), (1.6, 2.9, 1.8)
AXIS_Y, AXIS_Z = 1.05, 0.60                                        # the lathe's spindle
CX = 1.56                                                          # middle of its carriage
CRANK_Y, CRANK_Z = 2.15, 1.10                                      # the press's crankshaft and flywheel


def ears(p):
    """Triangles of a simple outline (2D points, any direction)."""
    p = [np.array(q, float) for q in p]
    cross = lambda a, b, c: (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0])
    ids = list(range(len(p)))
    if sum(p[i - 1][0] * p[i][1] - p[i][0] * p[i - 1][1] for i in ids) < 0:
        ids.reverse()
    out = []
    while len(ids) > 3:
        for k in range(len(ids)):
            a, b, c = ids[k - 1], ids[k], ids[(k + 1) % len(ids)]
            if cross(p[a], p[b], p[c]) <= 1e-9:
                continue
            if any(min(cross(p[a], p[b], p[q]), cross(p[b], p[c], p[q]), cross(p[c], p[a], p[q])) >= -1e-9 for q in ids if q not in (a, b, c)):
                continue
            out.append((a, b, c))
            ids.pop(k)
            break
        else:
            raise ValueError("outline crosses itself")
    return out + [tuple(ids)]


class Machine:
    def __init__(self, S, name, dens, seed=None):
        S.piece(name)
        S.frame()
        self.S, self.name, self.dens = S, name, dens
        self.rng = np.random.default_rng(609 + len(name) if seed is None else seed)
        self.fine = 1.0                                               # a factor on every density: how fine this piece is painted
        self.off = 0.0                                                # how far a part has been slid along x: its paint goes with it

    def opts(self, tag, o):
        d = dict(dict(off=self.off, dens=self.dens, tag=tag, name=self.name, dirt=0.55, dust=0.35, damp=0.35), **o)
        return dict(d, dens=d["dens"] * self.fine)

    def face(self, polys, out, tag, up=Y, outline=None, **o):
        """Flat polygons in one plane looking to `out`, painted as one picture (see depot_stops_shapes.Stop.face)."""
        n = unit(A(*out))
        up = up if abs(up @ n) < 0.95 else -Z
        up = unit(up - n * (up @ n))
        right = np.cross(up, n)
        polys = [[A(*p) for p in q] for q in polys]
        flat = lambda q: np.array([[p @ right, -(p @ up)] for p in q])
        lo = np.min([flat(q).min(0) for q in polys], 0)
        w, h = np.max([flat(q).max(0) for q in polys], 0) - lo
        base = n * (polys[0][0] @ n)
        at = lambda u, v: base + right * (lo[0] + u) - up * (lo[1] + v)
        edge = flat([A(*p) for p in outline] if outline is not None else polys[0]) - lo
        part = self.S._part("machine", self.opts(tag, dict(outline=edge, **o)))
        ch = Chart(np.array([[at(0, 0), at(w, 0)], [at(0, h), at(w, h)]]), np.broadcast_to(n, (2, 2, 3)).copy(), A(0, w), A(0, h), part, "", "v")
        ch.tris = [[(q[j], n, flat(q)[j] - lo) for j in (0, i, i + 1)] for q in polys for i in range(1, len(q) - 1)]
        self.S.charts.append(ch)

    def prism(self, pts, axis, lo, hi, tag, cap=None, caps="+-", skip=(), tags=None, rot=None, pivot=(0, 0, 0), **o):
        """An outline pushed along an axis: "x" takes (z, y), "z" takes (x, y). skip = sides nobody sees, tags = {side: tag}."""
        to = (lambda p, h: A(h, p[1], p[0])) if axis == "x" else (lambda p, h: A(p[0], p[1], h))
        B, c0 = np.eye(3) if rot is None else rot if isinstance(rot, np.ndarray) else turn(*rot), A(*pivot)
        mv = lambda p: c0 + B @ (p - c0)
        k = len(pts)
        turnway = np.sign(sum(pts[i - 1][0] * pts[i][1] - pts[i][0] * pts[i - 1][1] for i in range(k)))
        for i in range(k):
            if i in skip:
                continue
            a, b = pts[i], pts[(i + 1) % k]
            n2 = A(b[1] - a[1], a[0] - b[0]) * turnway
            n = B @ (A(0, n2[1], n2[0]) if axis == "x" else A(n2[0], n2[1], 0))
            self.face([[mv(to(a, lo)), mv(to(b, lo)), mv(to(b, hi)), mv(to(a, hi))]], n, (tags or {}).get(i, tag), **o)
        for s, h in (("-", lo), ("+", hi)):
            if s in caps:
                n = B @ ((X if axis == "x" else Z) * (1 if s == "+" else -1))
                self.face([[mv(to(pts[j], h)) for j in t] for t in ears(pts)], n, cap or tag, outline=[mv(to(p, h)) for p in pts], **o)
        q = np.array([to(p, h) for p in pts for h in (lo, hi)])
        self.S.solids.append((mv((q.min(0) + q.max(0)) / 2), B, (q.max(0) - q.min(0)) / 2 * A(1, 0.96, 0.96), self.name))

    def box(self, c, s, tag, rot=(0, 0, 0), skip="", **o):
        self.S.box(c, s, "machine", rot=rot, skip=skip, **self.opts(tag, o))

    def tube(self, path, r, n, tag, caps=True, cap=None, front=False, **o):
        """front = only its far end has a lid: the near one is buried in the machine."""
        q = self.opts(tag, o)
        self.S.tube(path, r, n, "machine", caps=caps, capmat=("machine", {k: v for k, v in self.opts(cap or tag, o).items() if k != "dens"}), **q)
        if front and caps:
            self.S.charts.pop([i for i, c in enumerate(self.S.charts) if getattr(c, "face", "") == "cap0"][-1])

    def sheet(self, pts, tag, back=None, **o):
        """Bent sheet metal, seen from both sides."""
        pts = np.array(pts, float)
        self.S.grid(pts, "machine", **self.opts(tag, dict(o)))
        self.S.grid(pts[:, ::-1], "machine", **self.opts(back or tag, dict(o)))

    # ---- fittings both machines have
    def lever(self, at, angle, length=0.10, out=0.05, knob=True):
        """A gear lever on a front face: boss, bent arm, ball. angle in degrees from +x."""
        at, d = A(*at), A(np.cos(np.radians(angle)), np.sin(np.radians(angle)), 0)
        self.tube([at - Z * 0.01, at + Z * 0.028], 0.030, 5, "boss", front=True, dens=2.2)
        end = at + d * length + Z * out
        self.tube([at + Z * 0.018, end], 0.0095, 3, "rubbed", caps=False)
        if knob:
            self.tube([end - d * 0.014, end + d * 0.026], [0.015, 0.018], 5, "knob", front=True)

    def wheel(self, c, axis, r, tag="wheel", grip=True, turned=20.0, segs=10):
        """A handwheel: ring, three spokes, hub, and a grip that stands off the rim."""
        c, axis = A(*c), unit(A(*axis))
        e = unit(np.cross(axis, Y if abs(axis[1]) < 0.9 else X))
        f = np.cross(axis, e)
        on = lambda a, q: c + (e * np.cos(a) + f * np.sin(a)) * q
        self.S.tube([on(a, r) for a in np.arange(segs) * 2 * np.pi / segs], 0.0125, 3, "machine", closed=True, **self.opts(tag, dict(dens=2.0)))
        for k in range(3):
            a = np.radians(turned + 120 * k)
            self.tube([on(a, 0.01) - axis * 0.012, on(a, r)], 0.0095, 3, tag, caps=False)
        self.tube([c - axis * 0.035, c + axis * 0.014], 0.024, 5, "boss", front=True, dens=2.2)
        if grip:
            g = on(np.radians(turned + 60), r)
            self.tube([g, g + axis * 0.065], [0.014, 0.011], 5, "knob", front=True)

    def crank(self, c, axis, r, turned):
        """The two-armed ball crank of a slide."""
        c, axis = A(*c), unit(A(*axis))
        e = unit(np.cross(axis, Y))
        d = e * np.cos(np.radians(turned)) + np.cross(axis, e) * np.sin(np.radians(turned))
        self.tube([c - axis * 0.055, c - axis * 0.02], 0.031, 8, "dial", front=True, dens=2.4)
        self.tube([c - axis * 0.02, c + axis * 0.012], 0.014, 4, "boss", front=True)
        self.tube([c - d * r, c + d * r], 0.010, 3, "rubbed", caps=False)
        self.tube([c + d * r, c + d * r + axis * 0.055], [0.013, 0.010], 5, "knob", front=True)

    def curl(self, at, length, r, yaw, bend=0.25, drop=None):
        """A curl of swarf: a thin bent skin, its turns are painted. drop = it hangs instead of lying."""
        at = A(*at)
        path = [at]
        a = np.radians(yaw)
        for i in range(3):
            a += self.rng.normal(0, bend) + bend * 0.7
            step = A(np.cos(a), 0, np.sin(a)) * length / 3
            if drop is not None:
                step = A(np.cos(a) * 0.35, -1.0, np.sin(a) * 0.2) * length / 3
            path.append(path[-1] + step)
        self.S.tube(path, [r * 0.7, r, r * 0.95, r * 0.55], 3, "machine", caps=False, solid=False, **self.opts("curl", dict(dens=2.6, dirt=0.2, dust=0.0, damp=0.0)))


# ---------------------------------------------------------------- the lathe

def lathe(S):
    """The accepted one (#609). The defaults of every part below are its numbers: do not change them."""
    m = Machine(S, "lathe", 1.9)
    pedestals(m)
    bed(m)
    headstock(m)
    carriage(m)
    tailstock(m)
    back(m)
    swarf(m)


def lathe_b(S):
    """Stripped and tidied once: nothing in the chuck but its key, splash guard torn off, carriage run back to the tailstock, cabinet ajar."""
    m = Machine(S, "lathe_b", 1.9, 71)
    pedestals(m, ajar=True)
    bed(m)
    headstock(m, levers=(62, 128, 160), feed=(-110, -62), jaw=0.024, work="key", lid=-3.0)
    carriage(m, cx=1.97, turned=(80, 78, 15), tool=-20)
    tailstock(m, dx=0.23, turned=40)
    back(m, guard="torn", hose=((1.95, 0.53, 0.24), (1.91, 1.14, 0.33), (1.77, 1.155, 0.50), (1.67, 1.09, 0.575)))
    swarf(m, heaps=((1.45, 2.25, 0.72, 1.07, 0.075, 6, 4), (1.05, 1.60, 0.22, 0.50, 0.10, 4, 3)), curls=(((1.86, 0.590, 0.98), 0.22, 0.016, -15), ((1.60, 0.595, 0.90), 0.22, 0.017, 35)),
          hangs=((2.05, 0.590, 1.105),), loose=3, nest=(2.05, 1.36))
    for x, z, y, r in ((1.18, 0.93, 0.535, 0.026), (1.10, 1.00, 0.532, 0.022)):       # bars laid ready in the tray
        m.tube([(x, y, z), (x + 1.05, y + 0.035, z + 0.02)], r, 6, "raw", front=True, dens=1.6)


def lathe_c(S):
    """Left in the damp longest: gear cover gone, guard buckled down over the bed, a short flange in the chuck, much more rust."""
    m = Machine(S, "lathe_c", 1.9, 88)
    pedestals(m)
    bed(m)
    headstock(m, levers=(95, 25, -20), feed=(-80, -125), work="flange", cover=False, lid=0.6)
    carriage(m, cx=1.72, turned=(5, 100, 55), tool=52)
    tailstock(m, dx=0.30, turned=10)
    back(m, guard="buckled", hose=((1.88, 0.53, 0.24), (1.90, 1.12, 0.33), (1.84, 1.17, 0.50), (1.76, 1.12, 0.60)))
    swarf(m, heaps=((1.00, 1.70, 0.76, 1.08, 0.11, 5, 4), (1.70, 2.50, 0.22, 0.46, 0.06, 5, 3)), curls=(((1.05, 0.620, 0.97), 0.24, 0.018, 30),),
          hangs=((1.12, 0.590, 1.105),), loose=2, nest=(1.75, 1.33))


def pedestals(m, ajar=False):
    m.prism([(0.05, 0), (0.97, 0), (0.97, 0.09), (0.92, 0.13), (0.90, 0.62), (0.12, 0.62), (0.10, 0.13), (0.05, 0.09)], "z", 0.26, 0.90, "cast", cap="cabinet", skip=(0, 4))
    m.prism([(2.25, 0), (2.91, 0), (2.91, 0.09), (2.86, 0.13), (2.80, 0.50), (2.36, 0.50), (2.30, 0.13), (2.25, 0.09)], "z", 0.27, 0.89, "cast", cap="leg", skip=(0, 4))
    # chip tray: a pan of thin sheet, its front lip pressed down where people leaned on it
    x0, x1, z0, z1, y0, y1 = 0.91, 2.95, 0.15, 1.08, 0.50, 0.575
    lip = [(x0, z1 + 0.03, y1), (1.42, z1 + 0.04, y1 - 0.022), (1.95, z1 + 0.03, y1 - 0.006), (x1 + 0.02, z1 + 0.03, y1)]
    m.face([[(x0, y0, z0), (x1, y0, z0), (x1, y0, z1), (x0, y0, z1)]], Y, "tray")
    m.face([[(x0, y0 - 0.003, z0), (x1, y0 - 0.003, z0), (x1, y0 - 0.003, z1), (x0, y0 - 0.003, z1)]], -Y, "under", dens=0.7)
    top = [A(x, y, z) for x, z, y in lip]
    foot = [A(p[0], y0, z1) for p in top]
    m.sheet([top, foot], "pan", back="tray_side")
    m.sheet([[A(x1 + 0.02, y1, z1 + 0.03), A(x1 + 0.02, y1, z0)], [A(x1, y0, z1), A(x1, y0, z0)]], "pan", back="tray_side")
    m.box((2.58, 0.56, 0.60), (0.40, 0.125, 0.33), "cast", skip="+y-y")
    if ajar:                                                              # its opening is painted black (paint.OPEN)
        B = turn(ry=-27)
        m.box(A(0.21, 0.36, 0.905) + B @ A(0.29, 0, 0.006), (0.58, 0.39, 0.014), "door", rot=B)


def bed(m):
    ways = [(0.44, 0.62), (0.76, 0.62), (0.76, 0.65), (0.72, 0.67), (0.72, 0.77), (0.78, 0.79), (0.78, 0.835), (0.755, 0.835), (0.73, 0.862), (0.705, 0.835),
            (0.66, 0.835), (0.66, 0.79), (0.54, 0.79), (0.54, 0.845), (0.42, 0.845), (0.42, 0.79), (0.48, 0.77), (0.48, 0.67), (0.44, 0.65)]
    m.prism(ways, "x", 0.88, 2.92, "bed", cap="cast", caps="+", tags={6: "way", 7: "way", 8: "way", 9: "way", 10: "way", 11: "oily", 12: "oily", 13: "way", 0: "under"})
    m.tube([(0.86, 0.715, 0.875), (2.86, 0.715, 0.875)], 0.016, 6, "screw", caps=False, dens=2.2)
    m.tube([(0.86, 0.667, 0.872), (2.86, 0.667, 0.872)], 0.011, 5, "rod", caps=False)
    m.box((2.855, 0.685, 0.835), (0.07, 0.15, 0.12), "cast")


def headstock(m, levers=(118, 62, 200), feed=(-68, -105), jaw=0.0, work="shaft", cover=True, lid=1.7):
    m.prism([(0.34, 0.62), (0.88, 0.62), (0.88, 1.10), (0.845, 1.175), (0.78, 1.212), (0.42, 1.212), (0.36, 1.18), (0.34, 1.12)], "x", 0.13, 0.90, "cast", skip=(0,), tags={1: "hs_front", 2: "hs_brow"})
    m.box((0.52, 1.226, 0.60), (0.68, 0.030, 0.41), "lid", rot=(0, lid, 0), skip="-y")
    if cover:                                                             # the gear cover on its left end hangs a little open
        m.prism([(0.30, 0.30), (0.82, 0.30), (0.90, 0.40), (0.90, 1.00), (0.80, 1.15), (0.44, 1.15), (0.31, 1.02), (0.27, 0.42)], "x", 0.045, 0.125, "cast", cap="cover",
                rot=(0, 2.2, 0), pivot=(0.125, 0, 0.28))
    else:                                                                 # gone: the change gears stand open
        for z, y, r, x in ((0.60, 1.05, 0.088, 0.075), (0.665, 0.822, 0.150, 0.062), (0.560, 0.575, 0.118, 0.078)):
            m.tube([(x + 0.034, y, z), (x, y, z)], r, 11, "gear", cap="gear_face", front=True, dens=1.9)
    # feed box under it, with its numbers plate and two levers
    m.prism([(0.86, 0.635), (0.965, 0.635), (0.995, 0.665), (0.995, 0.845), (0.955, 0.885), (0.86, 0.885)], "x", 0.17, 0.89, "cast", skip=(5,), tags={2: "feed_front"})
    m.lever((0.27, 1.02, 0.88), levers[0])
    m.lever((0.50, 1.02, 0.88), levers[1])
    m.lever((0.76, 0.99, 0.88), levers[2], length=0.035, knob=False)              # broken off
    m.lever((0.33, 0.75, 0.995), feed[0], length=0.085)
    m.lever((0.72, 0.75, 0.995), feed[1], length=0.085)
    # spindle, three-jaw chuck, the shaft somebody never finished
    ax = lambda x: A(x, AXIS_Y, AXIS_Z)
    m.tube([ax(0.88), ax(0.96)], 0.078, 7, "oily", caps=False)
    m.tube([ax(0.95), ax(1.07), ax(1.082)], [0.130, 0.130, 0.119], 14, "chuck", cap="chuck_face", front=True, dens=2.2)
    for k in range(3):
        B = turn(rx=22 + 120 * k)
        r = B @ Y
        m.box(ax(1.108) + r * (0.066 + jaw), (0.058, 0.044, 0.034), "jaw", rot=B, skip="-x", dens=2.2)
        m.box(ax(1.093) + r * (0.106 + jaw), (0.030, 0.040, 0.034), "jaw", rot=B, skip="-x-y", dens=2.2)
    if work == "shaft":
        m.tube([ax(1.083), ax(1.525), ax(1.532)], [0.046, 0.046, 0.037], 8, "raw", caps=False, dens=2.0)
        m.tube([ax(1.532), ax(1.83), ax(1.836), ax(2.062)], [0.0365, 0.0365, 0.028, 0.028], 7, "turned", caps=False, dens=2.0)
    elif work == "flange":
        m.tube([ax(1.083), ax(1.150), ax(1.152), ax(1.205)], [0.046, 0.046, 0.122, 0.122], 9, "raw", caps=False, dens=2.0)
        m.tube([ax(1.200), ax(1.206)], [0.122, 0.119], 9, "turned", cap="blank", front=True, dens=2.0)
        m.tube([ax(1.206), ax(1.265)], 0.055, 6, "turned", front=True, dens=2.0)
    else:                                                                 # the key, left in: every foreman shouted about it
        c = ax(1.012)
        m.tube([c + Y * 0.12, c + Y * 0.275], 0.013, 5, "rubbed", caps=False)
        m.tube([c + A(0.02, 0.268, -0.085), c + A(-0.02, 0.268, 0.085)], 0.010, 5, "rubbed")


def carriage(m, cx=CX, turned=(35, 33, 80), tool=28):
    m.off = cx - CX
    m.box((cx, 0.884, 0.60), (0.36, 0.048, 0.47), "slide", skip="-y")
    m.prism([(0.79, 0.60), (0.93, 0.585), (0.96, 0.61), (0.96, 0.845), (0.935, 0.872), (0.79, 0.872)], "x", cx - 0.20, cx + 0.20, "cast", skip=(5,), tags={2: "apron", 4: "slide"})
    m.box((cx, 0.930, 0.635), (0.15, 0.046, 0.55), "slide", skip="-y")
    m.crank((cx, 0.930, 0.972), Z, 0.062, turned[0])
    m.wheel((cx - 0.115, 0.745, 1.012), Z, 0.088, turned=turned[1])
    m.lever((cx + 0.045, 0.775, 0.96), 74, length=0.085)
    m.lever((cx + 0.14, 0.70, 0.96), -60, length=0.075)
    B = turn(ry=tool)
    c = A(cx + 0.005, 0.976, 0.725)
    m.box(c, (0.092, 0.046, 0.235), "slide", rot=B, skip="-y")
    m.crank(c + B @ A(0, 0, 0.182), B @ Z, 0.048, turned[2])
    post = A(cx - 0.01, 1.030, 0.722)
    m.box(post, (0.105, 0.066, 0.105), "post", rot=(0, 9, 0), skip="-y", dens=2.2)
    m.box(post + A(-0.040, 0.013, -0.042), (0.018, 0.018, 0.105), "bit", rot=(0, 9, 0), dens=2.4)
    for dx, dz in ((-0.034, -0.03), (-0.034, 0.03), (0.034, 0.0)):
        m.tube([post + A(dx, 0.03, dz), post + A(dx, 0.054, dz)], 0.0095, 4, "rubbed", front=True)
    m.tube([post + A(0, 0.03, 0), post + A(0, 0.072, 0)], 0.016, 5, "boss", front=True)
    m.tube([post + A(0, 0.065, 0), post + A(0.065, 0.10, 0.055)], 0.009, 3, "rubbed", caps=False)
    m.off = 0.0


def tailstock(m, dx=0.0, turned=75):
    m.off = dx
    ax = lambda x: A(x + dx, AXIS_Y, AXIS_Z)
    m.box((2.37 + dx, 0.888, 0.60), (0.34, 0.075, 0.35), "cast", skip="-y")
    m.prism([(0.46, 0.925), (0.74, 0.925), (0.705, 0.965), (0.675, 1.005), (0.675, 1.085), (0.635, 1.125), (0.565, 1.125), (0.525, 1.085), (0.525, 1.005), (0.495, 0.965)],
            "x", 2.23 + dx, 2.51 + dx, "cast", skip=(0,))
    m.tube([ax(2.048), ax(2.10), ax(2.104), ax(2.24)], [0.003, 0.021, 0.031, 0.031], 6, "quill", caps=False, dens=2.0)
    m.tube([ax(2.50), ax(2.60)], [0.045, 0.024], 6, "oily", caps=False)
    m.wheel(ax(2.625), X, 0.100, turned=turned)
    m.tube([(2.33 + dx, 1.115, 0.60), (2.33 + dx, 1.145, 0.60)], 0.020, 5, "boss", front=True)
    m.tube([(2.33 + dx, 1.137, 0.60), (2.275 + dx, 1.205, 0.675)], 0.0095, 3, "rubbed", caps=False)
    m.tube([(2.279 + dx, 1.199, 0.669), (2.262 + dx, 1.222, 0.692)], [0.017, 0.012], 5, "knob", front=True)
    m.off = 0.0


def back(m, guard="dented", hose=((1.88, 0.53, 0.24), (1.84, 1.17, 0.33), (1.70, 1.185, 0.50), (1.60, 1.12, 0.575))):
    """Splash guard: one bent sheet on two posts, dented, its lower right corner torn loose. The motor sits low behind the cabinet."""
    r = np.random.default_rng(31)
    xs = np.linspace(0.98, 2.86, 7)
    rows = []
    for y, z in ((1.425, 0.205), (1.475, 0.135), (1.02, 0.125), (0.56, 0.165)):
        row = [A(x + r.normal(0, 0.004), y + r.normal(0, 0.006), z + r.normal(0, 0.008)) for x in xs]
        rows.append(row)
    if guard == "dented":
        rows[2][3] += A(0, 0, -0.045)
        rows[2][4] += A(0, 0, -0.030)
        rows[0][5] += A(0, -0.020, 0.012)
        rows[1][5] += A(0, -0.016, 0)
        rows[3][6] += A(-0.01, 0.045, 0.085)
    elif guard == "buckled":                                              # something heavy came down on its far end
        for i, down, out in ((3, 0.015, 0.01), (4, 0.10, 0.06), (5, 0.27, 0.14), (6, 0.33, 0.10)):
            rows[0][i] += A(-0.02, -down * 1.12, out * 1.5)
            rows[1][i] += A(-0.02, -down, out)
            rows[2][i] += A(0.0, -down * 0.45, -out * 0.35)
        rows[3][0] += A(0.02, 0.05, 0.05)
    else:                                                                 # torn off along the screws: a ragged strip stays
        rows = [[A(p[0], h, p[2] + 0.012 * k) for k, (p, h) in enumerate(zip(rows[2], (0.93, 0.84, 0.87, 0.71, 0.66, 0.73, 0.64)))], rows[3]]
    m.sheet(rows, "guard", back="guard_back", dens=1.5)
    for x in (1.30, 2.55):
        m.box((x, 0.98, 0.062), (0.045, 0.92, 0.024), "cast", rot=(0, 0, 0.5), dens=1.2)
    m.tube([(0.22, 0.31, 0.148), (0.60, 0.31, 0.148)], 0.112, 9, "motor", cap="motor_end")
    m.box((0.41, 0.10, 0.148), (0.26, 0.20, 0.17), "cast", skip="+y-y", dens=1.2)
    # coolant hose: up from the tray, over the carriage to the tool
    m.tube(hose, [0.013] + [0.012] * (len(hose) - 2) + [0.008], 4, "hose", caps=False, dens=2.0)


def swarf(m, heaps=((1.03, 2.02, 0.74, 1.08, 0.095, 6, 4), (1.10, 1.95, 0.20, 0.46, 0.08, 5, 3)),
          curls=(((1.16, 0.605, 0.95), 0.20, 0.017, 10), ((1.42, 0.600, 1.00), 0.24, 0.015, -25), ((1.70, 0.605, 0.93), 0.20, 0.018, 40)),
          hangs=((1.30, 0.585, 1.105), (1.45, 1.015, 0.655)), loose=4, nest=(1.42, 1.34)):
    r = m.rng
    def heap(x0, x1, z0, z1, y, high, cols, rows):
        g = []
        for k in range(rows):
            row = []
            for i in range(cols):
                e = min(i, cols - 1 - i, k, rows - 1 - k)
                row.append(A(x0 + (x1 - x0) * i / (cols - 1) + r.normal(0, 0.015), y - 0.012 if e == 0 else y + high * r.uniform(0.55, 1.0), z0 + (z1 - z0) * k / (rows - 1) + r.normal(0, 0.008)))
            g.append(row)
        m.S.grid(g, "machine", **m.opts("swarf", dict(dens=2.4, dirt=0.3, dust=0.0, damp=0.0)))
    for x0, x1, z0, z1, high, cols, rows in heaps:
        heap(x0, x1, z0, z1, 0.50, high, cols, rows)
    for at, ln, q, yaw in curls:
        m.curl(at, ln, q, yaw)
    for at, ln, q, yaw in zip(hangs, (0.30, 0.20), (0.014, 0.012), (20, 170)):    # over the lip, down to the floor; still on the tool
        m.curl(at, ln, q, yaw, drop=True)
    for i in range(loose):                                                       # kicked about where he stood
        m.curl((r.uniform(1.0, 2.35), 0.016, r.uniform(1.16, 1.68)), r.uniform(0.12, 0.26), r.uniform(0.012, 0.018), r.uniform(0, 360))
    ang = np.arange(12) * np.pi / 5.5                                         # swept aside once: a ragged round nest
    rim = [r.uniform(0.75, 1.25) for _ in range(11)]
    rim.append(rim[0])
    nest = [[A(nest[0] + 0.30 * k * q * np.cos(a), h, nest[1] + 0.14 * k * q * np.sin(a)) for a, q in zip(ang, rim)] for k, h in ((0.02, 0.045), (0.6, 0.034), (1.0, 0.001))]
    m.S.grid([row[::-1] for row in nest], "machine", **m.opts("swarf", dict(dens=2.0, dirt=0.3, dust=0.0, damp=0.0)))


# ---------------------------------------------------------------- the press

def press(S):
    """The accepted one (#609). The defaults of every part below are its numbers: do not change them."""
    m = Machine(S, "press", 1.45)
    frame(m)
    drive(m)
    tooling(m)
    flywheel(m)
    controls(m)
    offcuts(m)


def press_b(S):
    """No guard: the whole flywheel shows. No die either, somebody propped the ram with a timber; the rustiest of them."""
    m = Machine(S, "press_b", 1.45, 75)
    frame(m)
    drive(m)
    m.box((0.575, 0.845, 1.235), (0.84, 0.115, 0.56), "table", dens=1.7)
    m.box((0.60, 1.108, 1.31), (0.10, 0.415, 0.12), "bearer", rot=(0, 14, 1.5), skip="-y+y", dens=1.9)
    m.tube([(0.30, 0.925, 1.20), (0.44, 0.925, 1.43)], 0.017, 5, "rubbed")                         # a bar he levered with
    flywheel(m, hood=None, turned=41)
    controls(m, treadle=2.0, tilt=-1.6)
    offcuts(m, crate=True, cups=((0.34, 2.02), (1.42, 1.90), (1.06, 2.22)), strips=((0.30, 2.05, -24, 0.80, 0.002, 0.20), (1.92, 1.05, 96, 0.72, 0.003, 0.20), (0.98, 2.16, 6, 0.55, 0.010, 0.20)))


def press_c(S):
    """Robbed: no motor and no belts, the guard slipped down off its brackets, a sheet still clamped in the die, the lower door ajar."""
    m = Machine(S, "press_c", 1.45, 93)
    frame(m, ajar=True)
    drive(m, motor=False)
    m.box((0.575, 0.845, 1.235), (0.84, 0.115, 0.56), "table", dens=1.7)
    m.box((0.575, 0.968, 1.255), (0.60, 0.132, 0.36), "die", skip="-y", dens=1.9)
    m.box((0.575, 1.186, 1.255), (0.56, 0.270, 0.34), "die", dens=1.9)
    us, bow = (0.13, 0.34, 0.66, 0.95, 1.20), (-0.055, 0.0, 0.0, -0.025, -0.11)
    m.sheet([[A(x, 1.042 + b * k + e, z) for x, b in zip(us, bow)] for z, k, e in ((1.09, 0.7, 0.0), (1.42, 1.0, 0.0), (1.63, 1.2, -0.045))], "oxide", back="sheettop", dens=1.6)
    flywheel(m, hood="slipped", turned=3)
    controls(m, treadle=10.5, tilt=0.4)
    m.box((1.33, 0.085, 1.26), (0.40, 0.17, 0.62), "sheets", rot=(0, 3.5, 0), skip="-y", dens=1.7)              # blanks cut ready beside it
    m.box((1.325, 0.187, 1.24), (0.40, 0.034, 0.60), "sheets", rot=(0, -5, 0), skip="-y", dens=1.7)
    offcuts(m, crate=False, cups=((0.86, 1.96), (0.16, 2.16)), strips=((1.32, 2.14, 32, 0.70, 0.003, 0.20), (-0.30, 1.40, 82, 0.60, 0.003, 0.20)))


def frame(m, ajar=False):
    # two cast side plates, each one big C with its mouth to the operator
    c = [(0.42, 0.09), (1.34, 0.09), (1.34, 0.70), (1.22, 0.79), (0.99, 0.79), (0.89, 0.89), (0.87, 1.36), (0.97, 1.47), (1.37, 1.47), (1.37, 2.33), (1.22, 2.56), (0.72, 2.62), (0.42, 2.34)]
    for x0, x1, a, b in ((0.20, 0.35, "side_in", "side"), (0.80, 0.95, "side", "side_in")):
        m.prism(c, "x", x0, x1, "cast", caps="", skip=(0,), dens=1.45)
        for x, n, tag in ((x1, X, a if x1 < 0.5 else a), (x0, -X, b)):
            m.face([[A(x, c[j][1], c[j][0]) for j in t] for t in ears(c)], n, tag, outline=[A(x, p[1], p[0]) for p in c], dens=1.0 if tag == "side_in" else 1.45)
    m.box((0.575, 0.05, 0.89), (0.97, 0.10, 1.20), "foot", skip="-y")
    m.box((0.575, 0.44, 1.27), (0.45, 0.70, 0.05), "belly", skip="+x-x-y")
    m.box((0.575, 1.30, 0.48), (0.45, 2.42, 0.05), "spine", skip="+x-x-y", dens=1.0)
    m.box((0.575, 2.44, 1.265), (0.45, 0.26, 0.05), "brow", rot=(-16, 0, 0), skip="+x-x")
    m.box((0.575, 2.585, 0.94), (0.46, 0.03, 0.50), "lid", rot=(4, 0, 0), skip="-y")
    if ajar:                                                              # its opening is painted black (paint.OPEN)
        B = turn(ry=-48)
        m.box(A(0.40, 0.38, 1.300) + B @ A(0.1725, 0, 0.006), (0.345, 0.36, 0.014), "door", rot=B)


def drive(m, motor=True):
    z, y = CRANK_Z, CRANK_Y
    m.tube([(0.05, y, z), (1.31, y, z)], 0.066, 9, "oily")
    for x0, x1 in ((0.12, 0.205), (0.945, 1.035)):
        m.tube([(x0, y, z), (x1, y, z)], [0.165, 0.175] if x0 < 0.5 else [0.175, 0.165], 12, "bearing")
    m.tube([(0.035, y, z), (0.105, y, z)], 0.205, 14, "brake", cap="brake_face")
    m.tube([(0.47, y - 0.03, z + 0.03), (0.68, y - 0.03, z + 0.03)], 0.185, 12, "strap")
    m.prism([(0.485, 1.86), (0.665, 1.86), (0.645, 2.08), (0.505, 2.08)], "z", 1.17, 1.29, "strap", skip=(0, 2))
    m.tube([(0.575, 1.70, 1.23), (0.575, 1.88, 1.23)], 0.050, 9, "thread", caps=False, dens=2.0)
    m.tube([(0.575, 1.775, 1.23), (0.575, 1.825, 1.23)], 0.086, 6, "boss")
    for x in (0.392, 0.758):
        m.box((x, 1.70, 1.375), (0.084, 0.62, 0.13), "gib", skip="-z")
    m.box((0.575, 1.515, 1.335), (0.275, 0.40, 0.20), "ram")
    # motor on a shelf behind, two belts up to the wheel
    m.box((0.62, 1.54, 0.27), (0.56, 0.035, 0.34), "cast", dens=1.0)
    if not motor:                                                         # the shelf, its slots, and the cable they cut
        m.tube([(0.36, 1.30, 0.50), (0.42, 1.575, 0.42), (0.60, 1.572, 0.34), (0.74, 1.568, 0.40)], 0.012, 4, "hose", caps=False)
        return
    m.tube([(0.42, 1.70, 0.25), (0.84, 1.70, 0.25)], 0.128, 12, "motor", cap="motor_end", dens=1.3)
    m.tube([(0.84, 1.70, 0.25), (1.10, 1.70, 0.25)], 0.024, 6, "oily", caps=False)
    m.tube([(1.10, 1.70, 0.25), (1.22, 1.70, 0.25)], 0.074, 10, "oily")
    belts(m, A(0.25, 1.70), A(z, y), 0.076, 0.503, 1.125, 1.195)


def belts(m, c1, c2, r1, r2, x0, x1):
    """Two flat runs round a small and a large pulley; c = (z, y)."""
    d = c2 - c1
    a, f = np.arctan2(d[1], d[0]), np.arcsin((r2 - r1) / np.hypot(*d))
    for ang in (a + np.pi / 2 + f, a - np.pi / 2 - f):
        n = A(np.cos(ang), np.sin(ang))
        p, q = c1 + n * r1, c2 + n * r2
        quad = lambda o: [(x0, p[1] + n[1] * o, p[0] + n[0] * o), (x1, p[1] + n[1] * o, p[0] + n[0] * o), (x1, q[1] + n[1] * o, q[0] + n[0] * o), (x0, q[1] + n[1] * o, q[0] + n[0] * o)]
        m.face([quad(0.004)], (0, n[1], n[0]), "belt")
        m.face([quad(-0.004)], (0, -n[1], -n[0]), "belt")


def tooling(m):
    m.box((0.575, 0.845, 1.235), (0.84, 0.115, 0.56), "table", rot=(0, 0, 0), dens=1.7)
    m.box((0.575, 0.934, 1.265), (0.50, 0.064, 0.33), "die", skip="-y", dens=1.9)
    m.box((0.575, 0.995, 1.285), (0.22, 0.06, 0.20), "die", skip="-y", dens=1.9)
    m.box((0.575, 1.282, 1.265), (0.48, 0.066, 0.31), "die", dens=1.9)
    m.tube([(0.575, 1.10, 1.285), (0.575, 1.25, 1.285)], 0.066, 10, "bit", dens=1.9)
    for x in (0.375, 0.775):
        m.tube([(x, 0.96, 1.17), (x, 1.255, 1.17)], 0.020, 7, "pillar", caps=False, dens=1.9)
        m.tube([(x, 1.205, 1.17), (x, 1.252, 1.17)], 0.034, 7, "boss")
    m.tube([(0.578, 1.025, 1.29), (0.578, 1.036, 1.29)], 0.078, 10, "blank", dens=2.0)       # the last one, never taken out
    m.sheet([[A(0.80, 0.905, 1.16), A(1.02, 0.925, 1.13), A(1.08, 0.885, 1.12)], [A(0.80, 0.905, 1.36), A(1.03, 0.92, 1.35), A(1.09, 0.875, 1.35)]], "strip", dens=1.9)


def flywheel(m, hood="kicked", turned=17):
    z, y, r = CRANK_Z, CRANK_Y, 0.50
    n = 20
    ring = lambda x, q, k=n: [A(x, y + q * np.sin(a), z + q * np.cos(a)) for a in np.linspace(0, 2 * np.pi, k + 1)]
    x0, x1 = 1.09, 1.235
    o = m.opts("rim", dict(dens=1.1))
    grid = lambda a, b, tag="rim", dens=1.3: m.S.grid([a, b], "machine", **m.opts(tag, dict(dens=dens)))
    m.tube([(x0, y, z), (x1, y, z)], r, n, "rim_top", caps=False, dens=1.0)
    grid(ring(x1, r)[::-1], ring(x1, r - 0.105)[::-1])
    grid(ring(x0, r), ring(x0, r - 0.105), dens=0.8)
    grid(ring(x1, r - 0.105)[::-1], ring(x0, r - 0.105)[::-1], dens=0.8)
    m.tube([(x0 - 0.02, y, z), (x1 + 0.04, y, z)], 0.115, 11, "bearing", cap="hub")
    for k in range(5):
        B = turn(rx=turned + 72 * k)
        m.box(A((x0 + x1) / 2, y, z) + B @ Y * 0.25, (0.05, 0.32, 0.085), "spoke", rot=B, skip="+y-y")
    # the guard: a riveted sheet hood over the front and the top, kicked in, open below
    g = np.random.default_rng(12)
    ang = np.radians(np.linspace(-38, 158, 14) - (47 if hood == "slipped" else 0))
    rr = 0.60 + g.normal(0, 0.006, 14)
    rr[2] -= 0.050
    rr[3] -= 0.028
    rr[8] -= 0.022
    if hood == "slipped":
        rr[10:] += (-0.02, 0.0, -0.03, -0.055)
    at = lambda x, q, a: A(x, y + q * np.sin(a), z + q * np.cos(a))
    side = [1.345 + g.normal(0, 0.005) - (0.035 if i in (2, 3) else 0.0) for i in range(14)]
    outer = [at(x, q, a) for x, q, a in zip(side, rr, ang)]
    if hood:
        m.sheet([[at(1.045, q, a) for q, a in zip(rr, ang)], outer], "hood", back="hood_in", dens=1.3)
        m.sheet([outer, [at(x + 0.004, 0.345 + g.normal(0, 0.004), a) for x, a in zip(side, ang)]], "hood_side", back="hood_in", dens=1.5)
    for a in {"kicked": (0.15, 1.25, 2.55), "slipped": (0.15,)}.get(hood, ()):
        p = at(1.03, 0.52, a)
        m.box((0.99, p[1], p[2]), (0.11, 0.045, 0.045), "cast", rot=(-np.degrees(a), 0, 0), skip="-x")


def controls(m, treadle=7.5, tilt=1.4):
    # switch box and the pull rod on the left, treadle in front
    m.box((0.145, 1.20, 0.62), (0.11, 0.34, 0.24), "switch", rot=(0, 0, 0), skip="+x", dens=1.7)
    m.tube([(0.15, 1.03, 0.62), (0.155, 0.60, 0.60), (0.13, 0.10, 0.52)], 0.014, 5, "hose", caps=False)
    m.tube([(0.085, 0.22, 1.36), (0.075, y_brake(), 1.27)], 0.012, 5, "rod", caps=False)
    m.box((0.075, 2.05, 1.265), (0.03, 0.11, 0.055), "boss", rot=(8, 0, 0))
    for x in (0.115, 1.035):
        m.box((x, 0.185, 1.45), (0.032, 0.055, 0.56), "rubbed", rot=(treadle, 0, 0))
    m.box((0.575, 0.150, 1.70), (0.95, 0.024, 0.135), "pedal", rot=(9, 0, tilt), dens=1.8)


def y_brake():
    return CRANK_Y - 0.12


def offcuts(m, crate=True, cups=((0.20, 1.93), (0.44, 2.10), (0.62, 1.98), (1.30, 1.98), (-0.16, 1.62)),
            strips=((0.55, 2.22, 14, 0.85, 0.002, 0.20), (1.18, 2.10, -52, 0.62, 0.010, 0.20), (-0.28, 1.95, 68, 0.70, 0.003, 0.20), (1.90, 1.35, 78, 0.80, 0.003, 0.20))):
    r = m.rng
    # an open box for the pressed blanks, under the wheel
    x0, x1, z0, z1, h = 1.11, 1.55, 0.92, 1.58, 0.30
    for z, k in ((z0, 1), (z1, -1)) if crate else ():
        m.box(((x0 + x1) / 2, h / 2 + 0.01, z), (x1 - x0, h - 0.02 * (k > 0), 0.025), "crate", rot=(0, 0, 0.6 * k), skip="-y")
    for x, dy in ((x0 + 0.012, 0.0), (x1 - 0.012, -0.05)) if crate else ():
        m.box((x, h / 2 + dy / 2 + 0.01, (z0 + z1) / 2), (0.022, h + dy, z1 - z0), "crate", skip="-y")
    if crate:
        m.face([[(x0, 0.13, z0), (x1, 0.13, z0), (x1, 0.13, z1), (x0, 0.13, z1)]], Y, "blankbed", dens=2.0)
    def cup(at, q=0.075, high=0.028, rot=(0, 0, 0), n=9):
        n_ = turn(*rot) @ Y
        at = A(*at)
        m.S.tube([at, at + n_ * high], [q, q * 0.93], n, "machine", solid=False, capmat=("machine", {k: v for k, v in m.opts("blank", {}).items() if k != "dens"}), **m.opts("blank", dict(dens=2.0, dirt=0.3, dust=0.1, damp=0.0)))
        m.S.charts.pop(-2)                                                       # nobody turns them over
    for at, rot in (((1.23, 0.15, 1.05), (12, 0, 5)), ((1.40, 0.16, 1.14), (-14, 0, -12)), ((1.26, 0.17, 1.24), (30, 0, 20)), ((1.42, 0.15, 1.34), (5, 0, -28)), ((1.25, 0.15, 1.44), (-22, 0, 8))) if crate else ():
        cup(at, rot=rot)
    for x, z in cups:
        cup((x, 0.0, z), rot=(0, r.uniform(0, 360), 0), high=0.022)
    # what is left of the strip when the discs are punched out: lies about, curled at the ends
    def strip(cx, cz, yaw, ln, y, wd=0.20):
        B = turn(ry=yaw)
        cols = np.linspace(-ln / 2, ln / 2, 6)
        lift = [0.030, 0.006, 0.004, 0.010, 0.005, 0.034]
        rows = [[A(cx, y, cz) + B @ A(u, l * g, v) for u, l in zip(cols, lift)] for v, g in ((-wd / 2, 1.0), (wd / 2, 0.55))]
        m.S.grid(rows, "machine", **m.opts("strip", dict(dens=1.9, dirt=0.3, dust=0.1, damp=0.0)))
    for s in strips:
        strip(*s)


def corners_of(ch):
    """How many corners the kit wrote for a picture (it leaves out triangles without any area)."""
    if ch.disc:
        c, ring = ch.disc["c"], [ch.disc["c"] + q for q in ch.disc["ring"]]
        tris = [(c, a, b) for a, b in zip(ring, ring[1:] + ring[:1])]
    else:
        p = ch.pts
        tris = [t for i in range(p.shape[0] - 1) for k in range(p.shape[1] - 1)
                for t in ((p[i, k], p[i, k + 1], p[i + 1, k + 1]), (p[i, k], p[i + 1, k + 1], p[i + 1, k]))]
    return 3 * sum(np.linalg.norm(np.cross(b - a, d - a)) >= 1e-10 for a, b, d in tris)


def remesh(S, meshes):
    """As in depot_stops_shapes: the real outline in place of a picture's plain quad. This set also has lids (discs)."""
    for key in meshes:
        old, new, i = meshes[key], [], 0
        for ch in [c for c in S.charts if (c.part["piece"], c.part["layer"]) == key]:
            size = corners_of(ch)
            block, i = old[i:i + size], i + size
            if not hasattr(ch, "tris"):
                new += block
                continue
            right, down = unit(ch.pts[0, 1] - ch.pts[0, 0]), unit(ch.pts[1, 0] - ch.pts[0, 0])
            at = np.array([[(p - ch.pts[0, 0]) @ right, (p - ch.pts[0, 0]) @ down, 1.0] for p, _, _ in block])
            fit = np.linalg.lstsq(at, np.array([t for _, _, t in block]), rcond=None)[0]
            for tri in ch.tris:
                a, b, d = [(p, n, tuple(A(uv[0], uv[1], 1.0) @ fit)) for p, n, uv in tri]
                g = np.cross(b[0] - a[0], d[0] - a[0])
                if np.linalg.norm(g) > 1e-9:
                    new += (a, b, d) if g @ a[1] < 0 else (a, d, b)                              # Godot: clockwise is the front
        assert i == len(old), "%s: %d corners left over" % (key, len(old) - i)
        meshes[key] = new


# ---------------------------------------------------------------- the big press

BIG_BOX = (3.6, 4.8, 2.5)


def press_big(S):
    """A straight-side deep-drawing press for wagon panels: bed, two columns with windows, crown on top, a wide ram stopped part way."""
    m = Machine(S, "press_big", 1.25, 201)
    m.fine = 0.90
    big_frame(m)
    big_ram(m)
    big_top(m)
    big_fittings(m)


def big_frame(m):
    m.box((1.80, 0.06, 1.25), (3.36, 0.12, 2.04), "foot", skip="-y")
    m.box((1.80, 0.52, 1.25), (1.92, 0.82, 1.62), "bed_big", skip="+x-x+y-y", dens=1.35)
    m.box((1.80, 1.00, 1.25), (1.98, 0.17, 1.74), "bolster", skip="-y", dens=1.4)
    for x in (0.55, 3.05):                                                # each column: two posts, a web between them with an open window
        for z in (0.62, 1.86):
            m.box((x, 1.79, z), (0.62, 3.36, 0.48), "post_big", skip="+y-y", dens=1.3 if z > 1 else 1.1)
        m.box((x, 0.72, 1.24), (0.50, 1.20, 0.78), "cast", skip="+z-z-y")
        m.box((x, 2.99, 1.24), (0.50, 0.96, 0.78), "cast", skip="+z-z+y")
        for z in (0.98, 1.50):                                            # the tie rods that hold it all together, seen through the window
            m.tube([(x, 1.31, z), (x, 2.52, z)], 0.052, 6, "oily", caps=False, dens=1.2)
            m.tube([(x, 4.38, z), (x, 4.52, z)], 0.125, 6, "boss", front=True, dens=1.6)
            m.tube([(x, 4.51, z), (x, 4.67, z)], 0.062, 6, "thread", cap="boss", front=True, dens=1.6)
    for x in (0.895, 2.705):                                              # guides the ram slides in, black with grease
        m.box((x, 2.62, 1.90), (0.09, 1.72, 0.26), "gib_big", skip="+y", dens=1.3)
        m.box((x, 2.62, 0.58), (0.09, 1.72, 0.26), "gib_big", skip="+y-y", dens=1.0)
    crown = [(0.30, 3.45), (2.20, 3.45), (2.20, 4.24), (2.04, 4.40), (0.46, 4.40), (0.30, 4.24)]
    m.prism(crown, "x", 0.16, 3.24, "crown_side", cap="crown_end", tags={0: "under", 1: "crown", 2: "cast", 3: "deck", 4: "cast", 5: "crown_back"}, dens=1.3)
    for x, r in ((1.02, 0.285), (2.58, 0.285)):                           # lids over the two eccentrics
        m.tube([(x, 3.86, 2.19), (x, 3.86, 2.262), (x, 3.86, 2.285)], [r, r, r - 0.035], 14, "bearing", cap="cap_big", front=True, dens=1.5)


def big_ram(m):
    m.box((1.80, 2.74, 1.24), (1.70, 0.80, 1.36), "ram_big", skip="", dens=1.35)
    for x in (1.25, 2.35):
        m.tube([(x, 3.12, 1.25), (x, 3.47, 1.25)], 0.125, 8, "thread", caps=False, dens=1.2)
        m.tube([(x, 3.13, 1.25), (x, 3.22, 1.25)], 0.205, 6, "boss", dens=1.3)
    m.box((1.78, 2.205, 1.24), (1.52, 0.27, 1.06), "die_big", skip="+y", dens=1.4)
    m.box((1.78, 2.035, 1.24), (1.22, 0.08, 0.78), "die_big", skip="+y", dens=1.3)
    m.box((1.80, 1.195, 1.24), (1.62, 0.22, 1.16), "die_big", skip="-y", dens=1.4)
    # the panel: drawn half way over the punch, its flange wrinkled, one corner hanging out to the front
    r = np.random.default_rng(17)
    us, vs = np.array([0.0, 0.10, 0.19, 0.36, 0.55, 0.74, 0.86, 1.0]), np.array([0.0, 0.16, 0.30, 0.55, 0.76, 0.86, 1.0])
    rows = []
    for v in vs:
        row = []
        for u in us:
            inside = 0.15 < u < 0.90 and 0.22 < v < 0.82
            y = 1.50 + r.normal(0, 0.006) if inside else 1.335 + r.normal(0, 0.014)
            if v == 1.0:
                y -= 0.03 + 0.09 * max(0.0, u - 0.6)
            row.append(A(0.93 + 1.74 * u + r.normal(0, 0.006), y, 0.60 + 1.42 * v + r.normal(0, 0.006) + 0.05 * u * (v == 1.0)))
        rows.append(row)
    m.sheet(rows, "panel", back="sheettop", dens=1.5, dust=0.2)


def big_top(m):
    # the bull gear under a sheet cover somebody pulled half off
    y, z = 4.13, 1.25
    m.tube([(0.92, y, z), (1.16, y, z)], 0.525, 20, "gear", cap="gear_big", dens=1.2)
    m.tube([(0.86, 4.40, 1.86), (1.13, 4.40, 1.86)], 0.150, 9, "gear", cap="gear_face", dens=1.4)
    r = np.random.default_rng(23)
    ang = np.radians(np.linspace(24, 156, 9))
    xs = (1.05, 1.52, 2.05, 2.62)
    q = 0.625 + r.normal(0, 0.006, (4, 9))
    q[1, 5:7] -= 0.050
    q[2, 5:8] -= (0.085, 0.120, 0.060)                                    # dented from behind, where a hook swung into it
    q[3, 6] -= 0.030
    skew = lambda i: 0.05 * (i == 0) * np.linspace(0, 1, 9)
    arch = [[A(x + s, y + p * np.sin(a), z + p * np.cos(a)) for p, a, s in zip(q[i], ang, skew(i))] for i, x in enumerate(xs)]
    m.sheet(arch, "hood", back="hood_in", dens=1.3)
    m.sheet([arch[3], [A(2.63, 4.340, p[2]) for p in arch[3]]], "hood_side", back="hood_in", dens=1.3)
    # flywheel on the right end, its hood kicked open at the bottom
    y, z, R = 4.02, 1.25, 0.60
    x0, x1 = 3.30, 3.43
    ring = lambda x, p, k=20: [A(x, y + p * np.sin(a), z + p * np.cos(a)) for a in np.linspace(0, 2 * np.pi, k + 1)]
    grid = lambda a, b, dens: m.S.grid([a, b], "machine", **m.opts("rim", dict(dens=dens)))
    m.tube([(x0, y, z), (x1, y, z)], R, 20, "rim_big", caps=False, dens=1.0)
    grid(ring(x1, R)[::-1], ring(x1, R - 0.13)[::-1], 1.3)
    grid(ring(x0, R), ring(x0, R - 0.13), 0.8)
    grid(ring(x1, R - 0.13)[::-1], ring(x0, R - 0.13)[::-1], 0.8)
    m.tube([(3.22, y, z), (3.50, y, z)], 0.135, 10, "bearing", cap="hub", front=True, dens=1.3)
    for k in range(6):
        B = turn(rx=9 + 60 * k)
        m.box(A(3.365, y, z) + B @ Y * 0.30, (0.05, 0.36, 0.10), "spoke", rot=B, skip="+y-y")
    ang = np.radians(np.linspace(-8, 188, 13))
    rr = 0.685 + r.normal(0, 0.007, 13)
    rr[2:4] -= (0.045, 0.030)
    rr[8] -= 0.035
    side = [3.565 + r.normal(0, 0.006) - (0.05 if i in (2, 3) else 0.0) for i in range(13)]
    at = lambda x, p, a: A(x, y + p * np.sin(a), z + p * np.cos(a))
    outer = [at(x, p, a) for x, p, a in zip(side, rr, ang)]
    m.sheet([[at(3.245, p, a) for p, a in zip(rr, ang)], outer], "hood", back="hood_in", dens=1.3)
    m.sheet([outer, [at(x + 0.004, 0.40 + r.normal(0, 0.006), a) for x, a in zip(side, ang)]], "hood_side", back="hood_in", dens=1.4)
    # motor behind, on a bracket under the crown
    m.box((2.86, 3.165, 0.195), (0.72, 0.045, 0.37), "cast", skip="+z", dens=1.1)
    for x in (2.58, 3.14):
        m.box((x, 3.03, 0.27), (0.05, 0.25, 0.22), "cast", rot=(0, 0, 0), skip="+y+z", dens=1.1)
    m.tube([(2.54, 3.350, 0.185), (3.14, 3.350, 0.185)], 0.165, 12, "motor", cap="motor_end", dens=1.3)
    m.tube([(3.13, 3.350, 0.185), (3.32, 3.350, 0.185)], 0.030, 5, "oily", caps=False)
    m.tube([(3.31, 3.350, 0.185), (3.42, 3.350, 0.185)], 0.090, 9, "oily")
    belts(m, A(0.185, 3.350), A(z, y), 0.093, R + 0.004, 3.325, 3.405)


def big_fittings(m):
    # switch cabinet on the back, its conduit going up into the crown
    m.box((1.52, 1.95, 0.225), (0.92, 1.42, 0.25), "cab_big", skip="+z", dens=1.4)
    m.box((1.80, 1.80, 0.375), (1.86, 1.70, 0.05), "back_big", skip="+x-x-y", dens=1.0)
    m.tube([(1.24, 2.64, 0.22), (1.24, 3.05, 0.20), (1.30, 3.62, 0.25), (1.30, 3.80, 0.32)], 0.026, 5, "hose", caps=False)
    m.tube([(1.86, 2.64, 0.22), (1.92, 3.02, 0.17), (2.30, 3.32, 0.16), (2.56, 3.33, 0.17)], 0.018, 4, "hose", caps=False)
    # ladder: from above a man's reach to the crown
    for z in (0.52, 0.90):
        m.box((0.105, 3.43, z), (0.045, 2.30, 0.022), "rubbed", rot=(0, 0, 0.3), dens=1.2)
        for y in (2.55, 4.05):
            m.box((0.17, y, z), (0.13, 0.05, 0.022), "cast", skip="+x-x")
    for i, y in enumerate(np.arange(2.46, 4.5, 0.29)):
        sag = 0.030 if i == 2 else 0.0                                    # one rung trodden through
        m.tube([(0.105, y, 0.52), (0.105, y - sag, 0.71), (0.105, y, 0.90)], 0.0135, 4, "rubbed", caps=False)
    # grease pipes down the front of a column, one torn off
    m.tube([(0.36, 3.45, 2.125), (0.36, 1.75, 2.125), (0.42, 1.62, 2.125), (0.78, 1.60, 2.125)], 0.013, 4, "rod", caps=False)
    m.tube([(0.44, 3.45, 2.125), (0.44, 2.62, 2.125), (0.40, 2.45, 2.20), (0.47, 2.30, 2.28)], 0.013, 4, "rod", caps=False)
    m.box((0.40, 2.95, 2.112), (0.17, 0.045, 0.026), "cast", skip="-z")
    # control pedestal: a post, a slanted desk with two buttons under collars
    m.box((0.62, 0.035, 2.33), (0.30, 0.07, 0.26), "cast", skip="-y", dens=1.6)
    m.box((0.62, 0.44, 2.33), (0.115, 0.78, 0.115), "cast", rot=(0, 0, 1.2), skip="+y-y", dens=1.6)
    B = turn(rx=24)
    c = A(0.615, 0.925, 2.32)
    m.box(c, (0.46, 0.17, 0.235), "desk", rot=B, dens=2.0)
    for x in (-0.145, 0.145):
        p = c + B @ A(x, 0.083, 0.02)
        m.tube([p, p + B @ Y * 0.030], 0.044, 8, "boss", front=True, dens=2.2)
        m.tube([p + B @ Y * 0.028, p + B @ Y * 0.052], [0.030, 0.026], 7, "button", front=True, dens=2.4)
    m.tube([(0.62, 0.86, 2.22), (0.70, 0.55, 2.19), (0.78, 0.14, 2.17)], 0.016, 5, "hose", caps=False)
    # a cut-off strip and a trimmed corner on the floor before it
    B = turn(ry=9)
    for cx, cz, w, d, lift in ((1.95, 2.66, 1.35, 0.17, 0.034), (2.85, 2.62, 0.42, 0.33, 0.020)):
        us = np.linspace(-w / 2, w / 2, 5)
        up = (lift, 0.004, 0.008, 0.004, lift * 0.8)
        m.S.grid([[A(cx, 0.002, cz) + B @ A(u, l * k, v) for u, l in zip(us, up)] for v, k in ((-d / 2, 1.0), (d / 2, 0.5))], "machine",
                 **m.opts("sheettop", dict(dens=1.6, dirt=0.3, dust=0.1, damp=0.0)))


# ---------------------------------------------------------------- sheet metal on bearers

STACK_BOX = (2.0, 0.6, 1.0)


def sheetstack(S, name="sheetstack", seed=41, high=0.530, black=True):
    """Two packs of sheets on timber, the upper one pushed askew: a step along the front where sheets have been taken, loose bent ones on top."""
    m = Machine(S, name, 1.35)
    r = np.random.default_rng(seed)
    for x in (0.24, 1.02, 1.74):
        m.box((x + r.normal(0, 0.02), 0.050, 0.50), (0.105, 0.10, 0.96), "bearer", rot=(0, r.normal(0, 1.4), 0), skip="-y", dens=1.3)
    def pack(y0, y1, z0, z1, yaw, x0=0.05, x1=1.95):
        m.box(((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), (x1 - x0, y1 - y0, z1 - z0), "sheets", rot=(0, yaw, 0), skip="-y")
    a = 0.10 + (high - 0.16) * 0.52
    pack(0.100, a, 0.045, 0.955, 0.25)
    pack(a, a + 0.034, 0.055, 0.925, -0.9, 0.07, 1.94)
    m.box((1.0, a + 0.052, 0.44), (1.70, 0.036, 0.07), "bearer", rot=(0, 1.5, 0), skip="-y+y", dens=1.3)      # a lath between the packs
    b = high - 0.062
    pack(a + 0.070, b - 0.028, 0.045, 0.77, 0.6, 0.06, 1.90)          # the step: sheets are gone from the front of this pack
    pack(b - 0.028, b, 0.060, 0.725, -1.1, 0.10, 1.93)
    # loose ones: fanned out, corners bent up or hanging over the step
    def loose(cx, cz, w, d, yaw, y, bends):
        B = turn(ry=yaw)
        us, vs = np.array([-0.5, -0.30, 0.22, 0.38, 0.5]) * w, np.array([-0.5, -0.1, 0.28, 0.5]) * d
        rows = []
        for v in vs:
            row = []
            for u in us:
                q = A(cx, y, cz) + B @ A(u, 0, v)
                for bu, bv, lift, reach in bends:
                    k = max(0.0, 1.0 - np.hypot((u / w - bu) * 1.7, v / d - bv) / reach)
                    q = q + Y * lift * k
                row.append(q)
            rows.append(row)
        m.sheet(rows, "oxide" if black else "sheettop", back="sheettop", dust=0.2)
    loose(0.97, 0.43, 1.72, 0.74, 1.6, b + 0.004, [(0.5, 0.5, 0.055, 0.45), (-0.5, 0.5, -0.05, 0.35)])
    black = not black
    loose(1.05, 0.49, 1.55, 0.72, -3.4, b + 0.010, [(-0.5, 0.5, 0.115, 0.50), (0.5, 0.5, -0.050, 0.40), (0.5, -0.5, 0.060, 0.45)])


# ---------------------------------------------------------------- the bench drill

DRILL_BOX = (2.2, 1.9, 0.8)
TOP_Y = 0.900                                                      # the bench top
DX, COL_Z, SP_Z = 0.78, 0.215, 0.445                               # the drill stands left of the middle: its column and its spindle
CAB = (1.42, 2.13, 0.06, 0.650)                                    # drawer cabinet: x0, x1, z0, z1
LAY = turn(rx=-90)                                                 # lays an outline (x, -z) down, to be pushed up along y


def drill_bench(S):
    """A bench drill bolted to a steel-topped bench: belt cover sprung open, the bit still over a half-drilled plate, one drawer hanging out."""
    m = Machine(S, "drill_bench", 1.75, 307)
    m.fine = 0.92
    bench(m)
    drawers(m)
    under_bench(m)
    drill_stand(m)
    drill_head(m)
    drill_work(m)
    bench_litter(m)


def slab(m, outline, y0, y1, tag, tilt=np.eye(3), pivot=(0, 0, 0), **o):
    """An outline seen from above, (x, z), as a slab lying between y0 and y1, tilted round `pivot`."""
    px, py, pz = pivot
    m.prism([(x, py - (z - pz)) for x, z in outline], "z", pz + y0 - py, pz + y1 - py, tag, rot=tilt @ LAY, pivot=pivot, **o)


def bench(m):
    x0, x1, z0, z1 = 0.0, 2.2, 0.0, 0.790
    m.box((1.1, 0.871, z1 / 2), (2.2, 0.058, z1), "benchtop", skip="-y+z", dens=1.75)
    # its front edge is beaten down in two places, so it is a strip and not a straight side
    xs, low = (x0, 0.34, 0.62, 1.02, 1.36, 1.70, x1), (0.0, 0.0, 0.010, 0.003, 0.014, 0.0, 0.004)
    m.S.grid([[A(x, TOP_Y, z1) for x in xs], [A(x, TOP_Y - 0.012 - d, z1 + 0.008) for x, d in zip(xs, low)], [A(x, 0.836 + 0.5 * d, z1 + 0.005) for x, d in zip(xs, low)]],
             "machine", **m.opts("benchedge", dict(dens=1.9)))
    m.face([[(x0, 0.842, z0), (x1, 0.842, z0), (x1, 0.842, z1), (x0, 0.842, z1)]], -Y, "under", dens=0.6)
    for z, lean in ((0.70, 0.5), (0.08, -0.4)):                             # two legs on the left, the drawers carry the right
        m.box((0.075, 0.42, z), (0.085, 0.845, 0.085), "legs", rot=(0, 0, lean), skip="+y-y", dens=1.35)
        m.box((0.085, 0.012, z), (0.15, 0.024, 0.13), "legs", skip="-y", dens=1.35)
    m.box((0.075, 0.30, 0.39), (0.05, 0.06, 0.54), "legs", skip="+z-z", dens=1.35)
    m.box((0.76, 0.795, 0.745), (1.32, 0.080, 0.045), "legs", skip="+y+x-x", dens=1.35)
    m.box((0.76, 0.60, 0.05), (1.32, 0.075, 0.035), "legs", rot=(0, 0, 0.8), skip="+x-x", dens=1.35)


def drawers(m):
    x0, x1, z0, z1 = CAB
    mid = (x0 + x1) / 2
    m.box((mid, 0.455, (z0 + z1) / 2), (x1 - x0, 0.770, z1 - z0), "drawers", skip="+y-y", dens=1.9, backs="-z", back=0.5)
    m.box((mid, 0.035, (z0 + z1) / 2 - 0.01), (x1 - x0 - 0.05, 0.07, z1 - z0 - 0.05), "legs", skip="+y-y", dens=1.35)
    B = turn(rx=5.0, ry=-5.5)                                               # off its runner: nose down and askew
    c = A(mid + 0.004, 0.545, 0.750)
    at = lambda *v: c + B @ A(*v)
    w, h, d = 0.600, 0.150, 0.150
    m.box(at(0, 0, 0), (w, h + 0.012, 0.018), "drawer", rot=B, dens=2.0)
    for s in (-1, 1):
        m.box(at(s * (w / 2 - 0.02), -0.012, -d / 2 - 0.01), (0.014, h - 0.03, d), "drawer_in", rot=B, skip="+z-z-y")
    m.box(at(0, -0.055, -d / 2 - 0.01), (w - 0.05, 0.012, d), "drawer_in", rot=B, skip="+z-z+x-x")
    bar = lambda pts: m.S.tube(pts, 0.0075, 3, "machine", caps=False, **m.opts("rubbed", {}))
    for y, dx, bent in ((0.755, 0.0, 0.0), (0.352, 0.0, 0.004), (0.180, 0.02, 0.009)):   # bent-rod handles; the open drawer's own hangs by one end
        q = A(mid + dx, y, z1)
        bar([q + A(-0.065, 0, 0), q + A(-0.055, -0.004, 0.032), q + A(0.055, -0.004 - 0.5 * bent, 0.032), q + A(0.065, -bent, 0)])
    bar([at(-0.065, 0.01, 0.008), at(-0.058, -0.015, 0.024), at(-0.030, -0.060, 0.020)])


def under_bench(m):
    m.box((0.735, 0.232, 0.385), (1.35, 0.026, 0.60), "shelf", rot=(0, 0, -0.6), dens=1.15)
    # a crate of rusted castings, a flat tin, plates: only shapes in the dark
    B = turn(ry=7)
    m.box((0.40, 0.335, 0.40), (0.42, 0.185, 0.30), "crate", rot=B, skip="-y+y", dens=1.4)
    m.face([[A(0.40, 0.385, 0.40) + B @ A(x, 0, z) for x, z in ((-0.2, -0.14), (0.2, -0.14), (0.2, 0.14), (-0.2, 0.14))]], Y, "blankbed", dens=1.5)
    m.tube([(0.36, 0.38, 0.42), (0.53, 0.47, 0.37)], 0.055, 7, "raw", cap="blank", front=True, dens=1.6)
    m.tube([(0.95, 0.238, 0.44), (0.95, 0.405, 0.445)], 0.082, 8, "tin", cap="tin_top", front=True, dens=1.9)
    m.box((1.20, 0.285, 0.41), (0.24, 0.085, 0.36), "sheets", rot=(0, -9, 0), skip="-y", dens=1.5)


def drill_stand(m):
    y = TOP_Y
    foot = [(DX - 0.165, 0.10), (DX + 0.165, 0.10), (DX + 0.165, 0.60), (DX + 0.115, 0.655), (DX - 0.115, 0.655), (DX - 0.165, 0.60)]
    slab(m, foot, y, y + 0.050, "dr_base", caps="+", cap="dr_foot", dens=2.3)
    m.tube([(DX, y + 0.045, COL_Z), (DX, y + 0.075, COL_Z), (DX, y + 0.150, COL_Z)], [0.092, 0.080, 0.062], 9, "cast", caps=False, dens=2.1)
    m.tube([(DX, y + 0.14, COL_Z), (DX, 1.42, COL_Z)], 0.048, 9, "column", caps=False, dens=2.4)
    # the table on its arm, swung a little off the spindle and sagging
    B = turn(ry=5, rz=-0.8)
    p = lambda *v: A(DX, 1.075, COL_Z) + B @ A(*v)
    m.tube([p(0, -0.055, 0), p(0, 0.050, 0)], 0.072, 9, "cast", dens=2.1)
    m.box(p(0, -0.020, 0.115), (0.075, 0.050, 0.15), "cast", rot=B, skip="+z-z", dens=2.1)
    m.box(p(0, 0.012, 0.232), (0.320, 0.034, 0.270), "dr_table", rot=B, dens=2.5)
    m.tube([p(-0.055, 0.0, 0.03), p(-0.090, 0.0, 0.045)], 0.013, 5, "boss", front=True)              # its clamp
    m.tube([p(-0.082, -0.055, 0.045), p(-0.086, 0.065, 0.040)], 0.0075, 4, "rubbed")


def drill_head(m):
    # the casting from the side (z, y): its chin slants up to the front
    side = [(0.125, 1.400), (0.350, 1.385), (0.520, 1.430), (0.545, 1.480), (0.545, 1.640), (0.520, 1.660), (0.125, 1.660)]
    m.prism(side, "x", DX - 0.088, DX + 0.088, "dr_head", cap="dr_cheek", skip=(5,), dens=2.5)
    m.tube([(DX, 1.408, COL_Z), (DX, 1.350, COL_Z)], [0.066, 0.060], 9, "cast", front=True, dens=2.1)
    # belt case: a tray, two stepped pulleys, and a lid somebody forced and never shut again
    case = [(DX - 0.125, 0.12), (DX - 0.085, 0.045), (DX + 0.085, 0.045), (DX + 0.125, 0.12), (DX + 0.125, 0.47), (DX + 0.085, 0.555), (DX - 0.085, 0.555), (DX - 0.125, 0.47)]
    slab(m, case, 1.655, 1.718, "dr_case", cap="dr_well", dens=2.4)
    for z, r in ((SP_Z, 0.072), (0.150, 0.050)):
        m.tube([(DX, 1.712, z), (DX, 1.734, z), (DX, 1.735, z), (DX, 1.752, z)], [r, r, r * 0.66, r * 0.66], 8, "dr_pulley", front=True, dens=2.2)
    grown = [(DX + (x - DX) * 1.03, 0.30 + (z - 0.30) * 1.02) for x, z in case]
    slab(m, grown, 1.722, 1.782, "dr_lid", tilt=turn(rx=-2.5, rz=14.5), pivot=(DX - 0.125, 1.722, 0.30), cap="dr_lidtop", dens=2.4)
    # the motor hangs upright behind, with its box and cable
    mx, mz = DX - 0.028, 0.100                                             # a little to the left: seen past the head from the front
    m.tube([(mx, 1.365, mz), (mx, 1.385, mz), (mx, 1.625, mz), (mx, 1.654, mz)], [0.062, 0.091, 0.091, 0.068], 10, "motor", cap="motor_end", dens=1.9)
    m.box((DX - 0.126, 1.53, 0.105), (0.060, 0.095, 0.080), "cast", skip="+x")
    m.tube([(DX - 0.132, 1.485, 0.105), (DX - 0.165, 1.30, 0.095), (DX - 0.135, 1.05, 0.120), (DX - 0.20, 0.915, 0.080), (DX - 0.42, 0.910, 0.030)], 0.0095, 4, "hose", caps=False)
    m.box((DX - 0.104, 1.555, 0.345), (0.034, 0.125, 0.080), "dr_switch", skip="+x", dens=2.5)
    # quill, chuck, and the bit that stayed in
    ax = lambda y: A(DX, y, SP_Z)
    m.tube([ax(1.425), ax(1.372)], 0.040, 9, "cast", caps=False, dens=2.2)
    m.tube([ax(1.375), ax(1.325), ax(1.322), ax(1.302)], [0.028, 0.028, 0.017, 0.017], 8, "dr_quill", caps=False, dens=2.6)
    m.tube([ax(1.312), ax(1.304), ax(1.262), ax(1.258), ax(1.226), ax(1.206)], [0.024, 0.040, 0.040, 0.036, 0.036, 0.018], 9, "dr_chuck", front=True, dens=2.9)
    m.tube([ax(1.215), ax(1.150), ax(1.143)], [0.0085, 0.0085, 0.002], 5, "twist", caps=False, dens=3.2)
    # depth rod with its nut
    rx, rz = DX - 0.058, SP_Z + 0.075
    m.tube([(rx, 1.455, rz), (rx, 1.310, rz)], 0.0065, 4, "thread", dens=2.6)
    m.tube([(rx, 1.350, rz), (rx, 1.336, rz)], 0.014, 6, "boss")
    m.box((DX - 0.034, 1.335, SP_Z + 0.045), (0.070, 0.016, 0.030), "rubbed", rot=(0, 38, 0), dens=2.4)
    # feed: a hub on the right cheek, three spokes standing off it like an umbrella
    hub = A(DX + 0.088, 1.520, 0.395)
    m.tube([hub, hub + X * 0.026, hub + X * 0.060], [0.046, 0.042, 0.026], 9, "dial", cap="boss", front=True, dens=2.4)
    for k, deg in enumerate((68, 188, 308)):
        d = unit(A(0.30, np.sin(np.radians(deg)), -np.cos(np.radians(deg))))
        a = hub + X * 0.040
        b = a + d * 0.200
        m.tube([a, b], 0.0105, 4, "rubbed", caps=False)
        if k != 1:                                                          # one ball is gone, only its thread is left
            m.tube([b - d * 0.012, b + d * 0.010, b + d * 0.030], [0.015, 0.025, 0.016], 6, "knob", front=True)


def drill_work(m):
    """The machine vice and the plate he was half through."""
    B = turn(ry=-81, rz=-0.8)                                               # its screw to the front, the plate lying across
    p = lambda *v: A(DX + 0.012, 1.104, SP_Z + 0.004) + B @ A(*v)
    for at, size in (((0.010, 0.010, 0), (0.220, 0.020, 0.100)), ((-0.066, 0.042, 0), (0.044, 0.056, 0.108)), ((0.050, 0.041, 0), (0.034, 0.050, 0.104)), ((0.108, 0.033, 0), (0.022, 0.038, 0.080))):
        m.box(p(*at), size, "vice", rot=B, skip="-y", dens=2.6)
    m.tube([p(0.060, 0.034, 0), p(0.172, 0.034, 0)], 0.0095, 5, "rubbed", front=True, dens=2.6)
    m.tube([p(0.163, 0.078, 0.046), p(0.166, -0.008, -0.042)], 0.0070, 4, "rubbed")
    m.box(p(-0.006, 0.0330, 0.006), (0.080, 0.014, 0.250), "dr_plate", rot=B, skip="-y", dens=3.0)


def bit_at(m, at, yaw, ln, r):
    """A loose twist drill lying on something."""
    d = turn(ry=yaw) @ X
    a = A(*at) + Y * r
    m.tube([a, a + d * ln * 0.93, a + d * ln], [r, r, r * 0.25], 4, "twist", dens=2.8)


def heap_at(m, cx, cz, w, d, y, high, cols=5, rows=4):
    """Drill swarf: a low ragged pile of short curls, its rim sunk into what it lies on."""
    r, g = m.rng, []
    for k in range(rows):
        row = []
        for i in range(cols):
            a, b = 2 * i / (cols - 1) - 1, 2 * k / (rows - 1) - 1
            q = 1.0 / max(1.0, np.hypot(a, b) * 0.92)
            rim = max(abs(a), abs(b)) > 0.99
            row.append(A(cx + a * q * w / 2 + r.normal(0, w * 0.03), y - 0.003 if rim else y + high * r.uniform(0.6, 1.0), cz + b * q * d / 2 + r.normal(0, d * 0.03)))
        g.append(row)
    m.S.grid(g, "machine", **m.opts("swarf", dict(dens=2.4, dirt=0.3, dust=0.0, damp=0.0)))


def bench_litter(m):
    y = TOP_Y
    heap_at(m, DX + 0.27, 0.50, 0.30, 0.34, y, 0.035)
    heap_at(m, DX - 0.245, 0.60, 0.20, 0.22, y, 0.022, 4, 4)
    heap_at(m, DX + 0.02, 0.60, 0.20, 0.09, y + 0.050, 0.016, 4, 3)
    # oil can: a squat tin with a long bent spout
    c = A(1.52, y, 0.33)
    m.tube([c, c + Y * 0.095, c + Y * 0.150, c + Y * 0.165], [0.062, 0.062, 0.022, 0.017], 9, "oilcan", caps=False, dens=2.3)
    m.tube([c + Y * 0.160, c + A(0.040, 0.225, 0.045), c + A(0.095, 0.300, 0.105)], [0.010, 0.007, 0.004], 5, "rubbed", caps=False, dens=2.3)
    # a tin of bits, some standing in it, and those he had tried lying about
    t = A(0.315, y, 0.24)
    m.tube([t, t + Y * 0.120], 0.048, 9, "tin", cap="tin_top", front=True, dens=2.2)
    for dx, dz, lx, lz, ln, r in ((0.014, 0.010, 0.05, 0.03, 0.215, 0.009), (-0.020, 0.006, -0.07, 0.02, 0.190, 0.007), (0.002, -0.022, 0.02, -0.06, 0.235, 0.0075), (0.024, -0.014, 0.09, -0.02, 0.170, 0.006)):
        m.tube([t + A(dx, 0.085, dz), t + A(dx + lx, ln, dz + lz)], [r, r * 0.9], 4, "twist", front=True, dens=2.8)
    for x, z, yaw, ln, r in ((1.17, 0.33, -24, 0.185, 0.0095), (1.21, 0.42, 11, 0.150, 0.0075), (0.13, 0.56, 33, 0.20, 0.0105), (1.27, 0.23, 62, 0.120, 0.006)):
        bit_at(m, (x, y, z), yaw, ln, r)
    # plates waiting their turn
    for i, (x, z, yaw) in enumerate(((1.86, 0.40, 4), (1.865, 0.405, -7), (1.85, 0.395, 11))):
        m.box((x, y + 0.007 + 0.0142 * i, z), (0.24, 0.014, 0.17), "dr_plate", rot=(0, yaw, 0), skip="-y", dens=2.1)
    # on the floor before it: swept swarf, a bit that rolled off, two long curls
    r = m.rng
    ang = np.arange(10) * np.pi / 4.5
    rim = [r.uniform(0.75, 1.25) for _ in range(9)]
    rim.append(rim[0])
    nest = [[A(0.98 + 0.27 * k * q * np.cos(a), h, 0.99 + 0.13 * k * q * np.sin(a)) for a, q in zip(ang, rim)] for k, h in ((0.02, 0.040), (0.6, 0.030), (1.0, 0.001))]
    m.S.grid([row[::-1] for row in nest], "machine", **m.opts("swarf", dict(dens=2.0, dirt=0.3, dust=0.0, damp=0.0)))
    bit_at(m, (0.50, 0.002, 1.02), -35, 0.20, 0.0105)
    m.curl((1.32, 0.014, 0.93), 0.20, 0.013, 20)
    m.curl((0.60, 0.014, 0.90), 0.15, 0.011, 160)


# ---------------------------------------------------------------- the set

def machines(S):
    """The two pieces a person accepted come first, alone: same order, same seeds, so their paint never changes. Everything later is
    a set of its own whose picture is put beside or under theirs (bake_depot_props.py)."""
    lathe(S)
    press(S)
    S.remesh = lambda meshes: remesh(S, meshes)
    from depot_wheelshop_shapes import LATER                            # here, for that file is built on this one
    S.later = [more, big, bench_drill] + LATER                          # append only: each keeps its corner of the picture


def big(S):
    press_big(S)
    S.remesh = lambda meshes: remesh(S, meshes)


def bench_drill(S):
    drill_bench(S)
    S.remesh = lambda meshes: remesh(S, meshes)


def more(S):
    lathe_b(S)
    lathe_c(S)
    press_b(S)
    press_c(S)
    sheetstack(S)
    sheetstack(S, "sheetstack_b", 58, 0.47, False)
    S.remesh = lambda meshes: remesh(S, meshes)
