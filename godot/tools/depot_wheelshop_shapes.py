"""The wheelset shop of depot 6's workshops hall (#609): a wheel lathe, a wheel press and two wheelsets, for the set "machines".

Added to that set as later blocks (depot_machines_shapes.machines), so the pieces accepted before stay as they are. Same frame:
origin = the back left corner of the floor box seen by the operator, x along the front, y up, +z towards the operator; all but
flat litter stays inside the box. Axles run along x.
"""
import numpy as np
from cellar_props_kit import Chart, turn, unit
from depot_machines_shapes import A, X, Y, Z, Machine, ears, remesh
import depot_wheelshop_paint as paint

SET_BOX = (2.2, 0.96, 0.96)
GAUGE = 1.44                                                       # between the inner faces of the two wheels
WIDE = 0.13                                                        # a wheel, flange and all


class Shop(Machine):
    """Machine, plus shapes turned round an axle along x."""

    def ring(self, axle, x, r, n):
        a = -np.pi / 2 + 2 * np.pi * np.arange(n + 1) / n             # a corner stands at the very bottom
        return np.array([[x, axle[0] + r * np.sin(q), axle[1] + r * np.cos(q)] for q in a])

    def skin(self, axle, profile, n, tag, inside=False, **o):
        """The outside of a turned part, sharp at every step. profile = (x, radius), x rising."""
        rows, nrm, vs, at = [], [], [], 0.0
        a = -np.pi / 2 + 2 * np.pi * np.arange(n + 1) / n
        for (x0, r0), (x1, r1) in zip(profile, profile[1:]):
            m = unit(A(-(r1 - r0), x1 - x0)) * (-1 if inside else 1)
            row = np.stack([np.full(n + 1, m[0]), m[1] * np.sin(a), m[1] * np.cos(a)], -1)
            rows += [self.ring(axle, x0, r0, n), self.ring(axle, x1, r1, n)]
            nrm += [row, row]
            vs += [at, at + np.hypot(x1 - x0, r1 - r0)]
            at = vs[-1]
        q = self.opts(tag, dict(o))
        part = self.S._part("machine", q)
        ch = Chart(np.array(rows), np.array(nrm), (a - a[0]) * max(r for _, r in profile), np.array(vs), part, "tb", "v")
        ch.face = "skin"
        self.S.charts.append(ch)

    def disc(self, axle, side, profile, n, tag, **o):
        """A turned part seen from its end: rings of (x, radius) from the rim inwards, painted as ONE flat picture, so its pixels stay square."""
        R = profile[0][1]
        right = np.cross(Y, X * side)
        flat = lambda p: A(R + (p - mid) @ right, R - (p[1] - axle[0]))
        mid = A(profile[0][0], *axle)
        at = lambda u, v: mid + right * (u - R) + Y * (R - v)
        rings = [self.ring(axle, x, max(r, 1e-6), n) for x, r in profile]
        q = self.opts(tag, dict(dict(rim=R), **o))
        q["outline"] = [flat(p) for p in rings[0][:-1]]
        part = self.S._part("machine", q)
        ch = Chart(np.array([[at(0, 0), at(2 * R, 0)], [at(0, 2 * R), at(2 * R, 2 * R)]]), np.broadcast_to(X * side, (2, 2, 3)).copy(), A(0, 2 * R), A(0, 2 * R), part, "", "v")
        ch.tris = []
        for (x0, r0), (x1, r1), a, b in zip(profile, profile[1:], rings, rings[1:]):
            t = unit(A(x1 - x0, r1 - r0))
            m = A(-t[1], t[0])
            m = m if m[0] * side > 0 else -m
            def corner(p):
                d = unit(A(0, p[1] - axle[0], p[2] - axle[1]))
                return p, unit(X * m[0] + d * m[1]), flat(p)
            for k in range(n):
                tri = [(a[k], a[k + 1], b[k + 1])] + ([(a[k], b[k + 1], b[k])] if r1 > 1e-3 else [])
                for w in tri:                                         # the point in the middle has no direction of its own
                    ch.tris.append([corner(p) if r1 > 1e-3 or p is not w[2] else (p, X * side, flat(p)) for p in w])
        self.S.charts.append(ch)

    def solid(self, c, half, rx=0.0):
        self.S.solids.append((A(*c), turn(rx=rx), A(*half), self.name))

    def wheel_at(self, axle, x, s, R, n, flange=0.028, rough=False, hub=10, back=2):
        """A solid freight wheel. x = its inner face (flange side), s = which way is out (+1 or -1)."""
        at = lambda d: x + s * d
        prof = [(0.0, R + flange - 0.008), (0.024, R + flange), (0.042, R), (WIDE - 0.006, R - 0.004), (WIDE, R - 0.012)]
        prof = [(at(d), r) for d, r in (prof if not rough else prof[:-1])]
        self.skin(axle, prof[::s], n, "w_tread", dens=self.dens * 0.92)
        rim = R - 0.012 if not rough else R - 0.004
        self.disc(axle, s, [(prof[-1][0], rim), (prof[-1][0], R - 0.075), (at(WIDE - 0.045), R - 0.105), (at(WIDE - 0.018), 0.125)], n, "w_side")
        inner = [(at(0.0), R + flange - 0.008), (at(0.0), R - 0.075), (at(0.040), R - 0.110), (at(0.022), 0.080)]
        self.disc(axle, -s, inner if back == 3 else [inner[0], inner[1], inner[3]], n, "w_in", dens=self.dens * 0.8)
        h = [(at(WIDE - 0.024), 0.128), (at(WIDE + 0.022), 0.120)]
        self.skin(axle, h[::s], hub, "w_hub")
        self.disc(axle, s, [(at(WIDE + 0.022), 0.120), (at(WIDE + 0.022), 0.070)], hub, "w_hub", rim=0.120)
        self.solid((at(0.062), *axle), (0.026, R * 0.92, R * 0.42))
        self.solid((at(0.062), *axle), (0.026, R * 0.42, R * 0.92))
        self.solid((at(0.062), *axle), (0.026, R * 0.68, R * 0.68), 45)

    def wedge(self, x, z, s, wide=0.13, long=0.20, high=0.115, yaw=0.0):
        """A wooden chock, its thick end away from the wheel; s = which way the wheel is (along z)."""
        B = turn(ry=yaw)
        p = lambda dx, y, dz: A(x, 0, z) + B @ A(dx * wide / 2, y, dz * s * long)
        a, b, c, d = p(-1, 0.012, 0), p(1, 0.012, 0), p(1, high, -1), p(-1, high * 0.94, -1)
        e, f = p(1, 0, -1), p(-1, 0, -1)
        self.face([[a, b, c, d]], np.cross(b - a, d - a) * np.sign(np.cross(b - a, d - a)[1]), "wedge", up=unit(d - a))
        self.face([[d, c, e, f]], B @ A(0, 0, -s), "wedge")
        self.face([[b, e, c]], B @ X, "wedge")
        self.face([[a, d, f]], -(B @ X), "wedge")


# ---------------------------------------------------------------- the two wheelsets on the floor

def wheelset(S, name, seed):
    m = Shop(S, name, 1.9, seed)
    ax, n, R = (0.480, 0.480), 15, 0.452
    for s in (-1, 1):
        m.wheel_at(ax, 1.1 + s * GAUGE / 2, s, R, n, rough=True, hub=9)
    p = lambda *q: [(1.1 + d, *ax) for d in q]
    m.tube(p(-0.74, 0.74), 0.082, 8, "w_axle", caps=False)
    return m, ax, p


def wheelset_a(S):
    """Taken out from under a wagon not long before the end: treads still pale from the rail, hubs packed with grease, chalked as good."""
    m, ax, p = wheelset(S, "wheelset_a", 301)
    for s in (-1, 1):
        m.tube(p(s * 0.85, s * 0.905, s * 0.915, s * 1.095), [0.086, 0.084, 0.066, 0.066], 8, "w_axle", cap="w_end", front=True)
    for x, s, yaw in ((0.313, 1, 4), (0.313, -1, -7), (1.888, 1, -3)):
        m.wedge(x, 0.48 - s * 0.135, s, yaw=yaw)


def wheelset_b(S):
    """Forgotten far longer: rust in plates all over, a bearing box still on one journal, the other wrapped in sacking."""
    m, ax, p = wheelset(S, "wheelset_b", 302)
    m.tube(p(-0.872, -0.905, -1.06, -1.095), [0.120, 0.150, 0.150, 0.112], 9, "w_box", front=True)
    m.tube(p(0.85, 0.905, 0.955, 1.02, 1.085), [0.084, 0.088, 0.105, 0.092, 0.070], 6, "w_rag", cap="w_end", front=True, bump=0.010)
    for x, s, yaw in ((0.313, 1, -9), (1.888, -1, 12)):
        m.wedge(x, 0.48 - s * 0.135, s, yaw=yaw, wide=0.15, high=0.10)


def wheelsets(S):
    wheelset_a(S)
    wheelset_b(S)
    S.remesh = lambda meshes: remesh(S, meshes)


# ---------------------------------------------------------------- the wheel lathe

LATHE_BOX = (4.6, 2.6, 1.3)
WX = 2.30                                                          # middle of the wheelset between its two faceplates


def oval(m, cx, cz, w, d, tag, y=0.004, n=11, **o):
    """A flat ragged patch on the floor."""
    a = 2 * np.pi * np.arange(n) / n
    q = m.rng.uniform(0.70, 1.0, n)
    pts = [A(cx + w / 2 * k * np.cos(t), y, cz + d / 2 * k * np.sin(t)) for t, k in zip(a, q)]
    m.face([[pts[i] for i in t] for t in ears([(p[0], p[2]) for p in pts])], Y, tag, outline=pts, **o)


def nest(m, cx, cz, w, d, high=0.045, n=10):
    """Swarf swept together on the floor."""
    a = np.arange(n + 1) * 2 * np.pi / n
    rim = m.rng.uniform(0.72, 1.2, n)
    rim = np.append(rim, rim[0])
    rows = [[A(cx + w / 2 * k * q * np.cos(t), h, cz + d / 2 * k * q * np.sin(t)) for t, q in zip(a, rim)] for k, h in ((0.02, high), (0.6, high * 0.75), (1.0, 0.001))]
    m.S.grid([row[::-1] for row in rows], "machine", **m.opts("swarf", dict(gain=0.80, dens=1.6, dirt=0.3, dust=0.0, damp=0.0)))


def mound(m, x0, x1, z0, z1, y, high, cols, rows, peaks):
    """Swarf in the trough. peaks = (x, how high, how wide): it lies thickest under a tool."""
    g = []
    for k in range(rows):
        row = []
        for i in range(cols):
            x, z = x0 + (x1 - x0) * i / (cols - 1), z0 + (z1 - z0) * k / (rows - 1)
            h = high * m.rng.uniform(0.3, 1.0) + sum(p * np.exp(-((x - px) / w) ** 2) for px, p, w in peaks) * np.sin(np.pi * (0.18 + 0.72 * k / (rows - 1)))
            row.append(A(x + m.rng.normal(0, 0.02), y + h, z))
        g.append(row)
    m.S.grid(g, "machine", **m.opts("swarf", dict(gain=0.80, dens=1.7, dirt=0.4, dust=0.0, damp=0.0)))


def wheel_lathe(S):
    """Two headstocks face to face on one bed, a wheelset clamped between them, one tread half turned."""
    m = Shop(S, "wheel_lathe", 1.4, 311)
    lathe_bed(m)
    lathe_heads(m)
    ax = paint.AXLE["wheel_lathe"]
    for x0, x1, s in ((1.075, 1.200, 1), (3.400, 3.525, -1)):
        faceplate(m, ax, x0, x1, s)
    for s in (-1, 1):
        m.wheel_at(ax, WX + s * GAUGE / 2, s, 0.520, 16, flange=0.026, rough=True, hub=8)
    p = lambda *q: [(WX + d, *ax) for d in q]
    m.tube(p(-0.74, 0.74), 0.086, 8, "w_axle", caps=False)
    for s in (-1, 1):
        m.tube(p(s * 0.85, s * 0.91, s * 0.92, s * 1.10), [0.088, 0.086, 0.068, 0.068], 8, "w_axle", caps=False)
    tool_post(m, 1.500, True)
    tool_post(m, 2.780, False)
    lathe_fittings(m)
    lathe_swarf(m)


def lathe_bed(m):
    out = [(0.05, 0), (1.25, 0), (1.25, 0.10), (1.19, 0.15), (1.19, 0.86), (1.23, 0.89), (1.23, 0.95), (0.10, 0.95), (0.10, 0.12), (0.05, 0.10)]
    for x0, x1 in ((0.05, 1.12), (3.46, 4.55)):
        m.prism(out, "x", x0, x1, "wl_bed", skip=(0,), tags={6: "wl_way", 7: "side_in", 8: "side_in", 9: "side_in"}, dens=1.3)
    m.box((2.29, 0.26, 1.10), (2.34, 0.52, 0.12), "wl_apron", skip="+x-x-y", dens=1.4)                    # the trough's front wall
    m.face([[(1.12, 0.40, 0.30), (3.46, 0.40, 0.30), (3.46, 0.40, 1.06), (1.12, 0.40, 1.06)]], Y, "tray", dens=0.8)
    m.box((2.29, 0.855, 1.115), (2.34, 0.19, 0.23), "wl_beam", skip="+x-x", dens=1.4)                     # the beam the tool posts slide along
    m.box((2.29, 0.50, 0.20), (2.34, 0.90, 0.20), "wl_beam", skip="+x-x-y", dens=1.0)
    m.tube([(1.12, 0.845, 1.247), (3.46, 0.845, 1.247)], 0.020, 6, "screw", caps=False, dens=1.7)


def lathe_heads(m):
    left = [(0.12, 0.95), (1.15, 0.95), (1.15, 1.90), (1.01, 2.16), (0.30, 2.16), (0.12, 1.98)]
    m.prism(left, "x", 0.32, 1.00, "wl_head", cap="wl_cheek", skip=(0,), tags={2: "wl_brow", 3: "wl_top", 4: "wl_brow", 5: "side_in"})
    m.box((0.66, 2.178, 0.62), (0.52, 0.036, 0.46), "wl_lid", rot=(0, 2.4, 0), skip="-y")
    end = [(0.22, 0.95), (1.05, 0.95), (1.05, 1.74), (0.88, 1.93), (0.40, 1.93), (0.22, 1.76)]
    m.prism(end, "x", 0.07, 0.32, "wl_gear", cap="wl_cover", caps="-", skip=(0,), tags={3: "wl_top", 5: "side_in"})
    right = [(0.17, 1.05), (1.11, 1.05), (1.11, 1.78), (0.94, 2.05), (0.36, 2.05), (0.17, 1.80)]
    m.box((3.98, 1.00, 0.655), (1.00, 0.10, 1.13), "slide", skip="-y", dens=1.3)
    m.prism(right, "x", 3.60, 4.34, "wl_head", cap="wl_cheek", skip=(0,), tags={2: "wl_brow", 3: "wl_top", 4: "wl_brow", 5: "side_in"})
    ax = paint.AXLE["wheel_lathe"]
    m.skin(ax, [(1.00, 0.300), (1.03, 0.300), (1.075, 0.235)], 9, "oily", dens=1.2)
    m.skin(ax, [(3.525, 0.215), (3.56, 0.270), (3.60, 0.270)], 9, "oily", dens=1.2)
    m.tube([(4.34, *ax), (4.41, *ax), (4.44, *ax)], [0.250, 0.250, 0.200], 10, "bearing", cap="oily", front=True)
    m.wheel((4.48, *ax), X, 0.200, turned=47)
    # the main motor on top of the left headstock, its belt under a dented hood at the end
    m.box((0.62, 2.215, 0.36), (0.42, 0.07, 0.26), "cast", skip="-y")
    m.tube([(0.40, 2.385, 0.36), (0.86, 2.385, 0.36)], 0.150, 10, "motor", cap="motor_end", front=True, dens=1.6)
    hood = [(0.14, 1.90), (0.62, 1.90), (0.56, 2.42), (0.45, 2.55), (0.27, 2.555), (0.17, 2.44)]
    m.prism(hood, "x", 0.14, 0.31, "wl_hood", skip=(0,), rot=(0, -2.5, 0), pivot=(0.3, 0, 0.36))


def faceplate(m, ax, x0, x1, s):
    """The big round plate that turns the wheelset, four driver dogs bolted to it and biting the wheel's rim."""
    R, n = 0.640, 22
    m.skin(ax, [(x0, R), (x1, R)], n, "wl_rim", dens=1.3)
    front = x1 if s > 0 else x0
    m.disc(ax, s, [(front, R), (front, 0.0)], n, "wl_plate", dens=1.5)
    m.solid(((x0 + x1) / 2, *ax), ((x1 - x0) / 2 * 0.9, R * 0.68, R * 0.68))
    c = A(front, *ax)
    for k in range(4):
        B = turn(rx=(38 if s > 0 else 17) + 90 * k)
        at = lambda dx, up, side=0.0: c + B @ A(s * dx, up, side)
        m.box(at(0.045, 0.455), (0.09, 0.250, 0.125), "wl_dog", rot=B, skip="-x" if s > 0 else "+x")
        if k != (2 if s > 0 else 9):                                  # one jaw has been taken off and never came back
            m.box(at(0.150, 0.485), (0.150, 0.085, 0.075), "jaw", rot=B, skip="-x" if s > 0 else "+x", dens=1.8)


def tool_post(m, cx, cutting):
    m.box((cx, 0.985, 1.115), (0.36, 0.07, 0.33), "slide", skip="-y", dens=1.6)
    m.box((cx, 1.065, 1.135), (0.21, 0.09, 0.30), "slide", rot=(0, 0 if cutting else 5, 0), skip="-y", dens=1.6)
    B = turn(ry=0 if cutting else -14)
    c = A(cx, 0, 1.175)
    m.box(c + Y * 1.225, (0.165, 0.23, 0.185), "post", rot=B, skip="-y", dens=2.0)
    if cutting:
        m.box((cx - 0.012, 1.357, 1.150), (0.040, 0.034, 0.215), "bit", dens=2.4)
    else:
        m.box(c + A(0.0, 1.357, 0.0), (0.040, 0.034, 0.200), "bit", rot=B, dens=2.4)
    m.box(c + Y * 1.390, (0.155, 0.032, 0.150), "post", rot=B, dens=2.0)
    for dx in (-0.05, 0.05):
        m.tube([c + B @ A(dx, 1.40, 0.03), c + B @ A(dx, 1.432, 0.03)], 0.014, 5, "boss", front=True, dens=2.0)
    m.crank((cx + 0.245, 1.060, 1.150), X, 0.075, 40 if cutting else 110)
    m.lever((cx - 0.10, 0.985, 1.262), 115 if cutting else 60, length=0.09, out=0.004)


def lathe_fittings(m):
    m.lever((0.50, 1.74, 1.15), 118, length=0.13)
    m.lever((0.68, 1.74, 1.15), 70, length=0.13)
    m.lever((0.86, 1.74, 1.15), 200, length=0.04, knob=False)              # broken off
    m.lever((3.80, 1.62, 1.11), 100, length=0.13)
    m.wheel((4.10, 1.40, 1.165), Z, 0.110, turned=11)
    for x, z in ((0.45, 0.93), (0.90, 0.93), (4.22, 0.86)):  # eyes to lift it by
        y = 2.155 if x < 2 else 2.045
        m.tube([(x - 0.035, y, z), (x - 0.03, y + 0.06, z), (x + 0.03, y + 0.06, z), (x + 0.035, y, z)], 0.011, 4, "rubbed", caps=False)
    # a dead lamp on a bent neck, looking at the tread nobody turns
    m.tube([(0.93, 2.14, 1.02), (0.96, 2.42, 1.06), (1.18, 2.50, 1.10), (1.36, 2.40, 1.12)], 0.012, 4, "hose", caps=False)
    m.tube([(1.345, 2.435, 1.119), (1.375, 2.37, 1.122), (1.43, 2.29, 1.126)], [0.026, 0.040, 0.095], 8, "wl_shade", cap="under", front=True, dens=1.9)
    # the push buttons hang from an arm, turned away from everybody
    m.tube([(3.75, 2.04, 0.80), (3.72, 2.46, 0.86), (3.40, 2.52, 1.04), (3.30, 2.50, 1.09)], 0.018, 5, "rubbed", caps=False)
    m.tube([(3.31, 2.50, 1.085), (3.29, 2.36, 1.10), (3.30, 2.23, 1.10)], 0.009, 3, "hose", caps=False)
    m.box((3.30, 2.08, 1.10), (0.135, 0.31, 0.095), "wl_buttons", rot=(0, 17, 3), dens=2.2)
    # oil pipes over the front of the right headstock, one hanging loose
    m.tube([(3.68, 2.02, 0.965), (3.68, 1.80, 1.13), (3.68, 1.20, 1.13), (3.62, 1.08, 1.14)], 0.010, 4, "rod", caps=False)
    m.tube([(4.27, 1.96, 1.00), (4.27, 1.78, 1.13), (4.28, 1.55, 1.13), (4.33, 1.42, 1.20), (4.31, 1.30, 1.25)], 0.010, 4, "rod", caps=False)
    m.tube([(0.13, 1.60, 1.09), (0.13, 0.98, 1.09), (0.17, 0.30, 1.225), (0.24, 0.02, 1.235)], 0.017, 5, "hose", caps=False)


def lathe_swarf(m):
    mound(m, 1.14, 3.44, 0.32, 1.04, 0.42, 0.13, 9, 4, ((1.52, 0.34, 0.30), (2.9, 0.16, 0.35)))
    # it has spilled over the front wall under the first tool, down to the floor
    r = m.rng
    fall = ((0.605, 1.035, 1.22, 2.16), (0.620, 1.170, 1.18, 2.22), (0.40, 1.235, 1.27, 2.02), (0.17, 1.250, 1.33, 1.88), (0.0, 1.285, 1.34, 1.95))     # y, z, from x, to x
    rows = []
    for j, (y, z, x0, x1) in enumerate(fall):
        ragged = j in (2, 3)
        rows.append([A(x + r.normal(0, 0.018), max(0.0, y + (r.normal(0, 0.035) if ragged else 0.0)), 1.215 + 0.03 * (j == 4) if j > 1 and i in (0, 5) else min(z + r.uniform(-0.03, 0.02), 1.29))
                     for i, x in enumerate(np.linspace(x0, x1, 6))])
    m.S.grid(rows, "machine", **m.opts("swarf", dict(gain=0.80, dens=1.7, dirt=0.3, dust=0.0, damp=0.0)))
    m.curl((1.500, 1.345, 1.045), 0.42, 0.017, 100, drop=True)
    m.curl((1.72, 0.62, 1.225), 0.42, 0.020, 150, drop=True)
    m.curl((2.02, 0.60, 1.225), 0.36, 0.017, 100, drop=True)
    oval(m, 1.75, 1.58, 1.75, 0.62, "wl_oil", n=12)
    oval(m, 3.95, 1.43, 0.80, 0.34, "wl_oil", y=0.003, n=9)
    nest(m, 1.62, 1.50, 0.95, 0.40)
    nest(m, 2.95, 1.52, 0.55, 0.32, 0.036)
    for x, z, ln, q, yaw in ((2.25, 1.44, 0.34, 0.019, 15), (2.55, 1.72, 0.30, 0.018, -30), (3.42, 1.50, 0.24, 0.016, 70)):
        m.curl((x, 0.021, z), ln, q, yaw)


def lathe_block(S):
    wheel_lathe(S)
    S.remesh = lambda meshes: remesh(S, meshes)


# ---------------------------------------------------------------- the wheel press

PRESS_BOX = (4.6, 2.1, 1.3)
PX = 2.80                                                          # middle of the axle that is being pushed out
BARS = [(y, z) for y in (0.36, 1.86) for z in (0.17, 1.13)]


def wheel_press(S):
    """A horizontal press: a big cylinder pushes the axle, a yoke on the tie bars holds the wheel back. It stopped half way."""
    m = Shop(S, "wheel_press", 1.4, 321)
    press_frame(m)
    press_cylinder(m)
    press_work(m)
    press_pump(m)
    press_fittings(m)


def press_frame(m):
    # two uprights, cast, wider at the foot; the right one is a little taller
    left = [(0.03, 0), (1.27, 0), (1.27, 0.12), (1.22, 0.20), (1.22, 1.90), (1.08, 2.05), (0.22, 2.05), (0.08, 1.90), (0.08, 0.20), (0.03, 0.12)]
    m.prism(left, "x", 0.98, 1.34, "wp_post", cap="wp_side", skip=(0,), tags={4: "wp_top", 5: "wp_top", 6: "wp_top"}, dens=1.5)
    right = [(0.03, 0), (1.27, 0), (1.27, 0.12), (1.22, 0.20), (1.22, 1.55), (1.22, 1.96), (1.12, 2.08), (0.18, 2.08), (0.08, 1.96), (0.08, 0.20), (0.03, 0.12)]
    m.prism(right, "x", 3.98, 4.40, "wp_post", cap="wp_side", skip=(0,), tags={5: "wp_top", 6: "wp_top", 7: "wp_top"}, dens=1.5)
    for y, z in BARS:
        m.tube([(1.34, y, z), (3.98, y, z)], 0.078, 8, "wp_bar", caps=False, dens=1.2 if z > 0.6 else 1.0)
        for x, s in ((0.98, -1), (4.40, 1)):                          # big nuts on the ends
            if (x, y, z) == (0.98, 0.36, 0.17):                       # behind the tank, against the wall
                continue
            m.tube([(x, y, z), (x + s * 0.085, y, z)], 0.128, 6, "wp_nut", front=True, dens=1.5)
            m.tube([(x + s * 0.080, y, z), (x + s * 0.150, y, z)], 0.074, 6, "thread", cap="boss", front=True, dens=1.5)
    for z in (0.30, 1.00):                                            # two channels on the floor tie the feet together
        m.box((2.66, 0.055, z), (2.64, 0.11, 0.13), "wp_skid", skip="+x-x-y", dens=1.0)


def press_cylinder(m):
    ax = paint.AXLE["wheel_press"]
    m.skin(ax, [(0.14, 0.360), (0.20, 0.395), (0.32, 0.395), (0.32, 0.345), (0.86, 0.345), (0.86, 0.400), (0.98, 0.400)], 15, "wp_cyl", dens=1.6)
    m.disc(ax, -1, [(0.14, 0.360), (0.14, 0.150), (0.08, 0.130), (0.08, 0.0)], 15, "wp_cap")
    m.solid((0.56, *ax), (0.40, 0.25, 0.25))
    m.skin(ax, [(1.34, 0.300), (1.40, 0.300), (1.43, 0.265)], 12, "wp_gland")
    m.disc(ax, 1, [(1.43, 0.265), (1.43, 0.150)], 12, "wp_gland", rim=0.265)
    m.skin(ax, [(1.42, 0.165), (1.665, 0.165)], 12, "wp_ram", dens=2.0)
    m.skin(ax, [(1.660, 0.112), (1.735, 0.112)], 8, "die")
    m.disc(ax, 1, [(1.665, 0.165), (1.665, 0.080)], 12, "wp_ram", rim=0.165)


def press_work(m):
    ax = paint.AXLE["wheel_press"]
    out = 0.150                                                       # how far the left wheel has come off its seat
    m.wheel_at(ax, PX - GAUGE / 2 - out, -1, 0.475, 16, rough=True, hub=8)
    m.wheel_at(ax, PX + GAUGE / 2, 1, 0.475, 16, rough=True, hub=8)
    p = lambda *q: [(PX + d, *ax) for d in q]
    m.tube(p(-0.88, -0.70, -0.695, 0.74), [0.094, 0.094, 0.082, 0.082], 8, "w_axle", caps=False)
    m.tube(p(-0.85, -0.93, -0.935, -1.075), [0.088, 0.086, 0.068, 0.068], 8, "w_axle", caps=False)
    m.tube(p(0.85, 0.91, 0.92, 1.09), [0.088, 0.086, 0.068, 0.068], 8, "w_axle", cap="w_end", front=True)
    # the yoke: two cheeks straddling the axle behind the left wheel, hung on the upper bars
    x = PX - GAUGE / 2 - out + 0.036
    for z in (0.40, 0.90):
        m.box((x, 1.31, z), (0.062, 1.00, 0.22), "wp_yoke", skip="", dens=1.5)
    m.box((x, 1.885, 0.65), (0.15, 0.20, 1.14), "wp_yoke", rot=(0, 0, 0.8), dens=1.5)
    # the stop on the right upright the axle would come up against
    m.box((3.955, 1.10, 0.65), (0.06, 0.46, 0.46), "die", rot=(0, 0, 0), skip="+x", dens=1.5)
    # a trolley on the bars and its sling still hold the axle; packing under the right wheel
    c = PX + 0.20
    m.box((c, 1.970, 0.65), (0.17, 0.070, 1.20), "wp_yoke", rot=(0, 3, 0), dens=1.5)
    m.tube([(c, 2.00, 0.65), (c, 2.045, 0.65)], 0.055, 6, "boss", front=True)
    m.tube([(c, 1.94, 0.65), (c, 1.62, 0.65)], 0.024, 5, "thread", caps=False)
    m.box((c, 1.585, 0.65), (0.055, 0.075, 0.23), "strap", dens=1.6)
    for s in (-1, 1):
        for x0, x1 in ((c - 0.035, c + 0.035),):
            pts = [(1.60, 0.108), (1.12, 0.108), (1.045, 0.072), (1.012, 0.0)]
            rows = [[A(x, y, 0.65 + s * d) for y, d in pts] for x in (x0, x1)]
            m.sheet(rows if s > 0 else rows[::-1], "strap", dens=1.6)
    for i, (y, h, w, yaw) in enumerate(((0.18, 0.13, 0.62, 3), (0.305, 0.12, 0.58, -4), (0.425, 0.12, 0.54, 2), (0.545, 0.12, 0.50, -6))):
        m.box((PX + 0.79, y, 0.65), (0.21, h, w), "bearer", rot=(0, yaw, 0), skip="-y", dens=1.3)


def press_pump(m):
    # oil tank under the cylinder, motor and pump on its front edge
    m.box((0.49, 0.30, 0.62), (0.84, 0.50, 1.00), "wp_tank", skip="-y", dens=1.6)
    m.box((0.49, 0.03, 0.62), (0.70, 0.06, 0.86), "cast", skip="-y+y", dens=1.0)
    m.tube([(0.12, 0.685, 1.02), (0.46, 0.685, 1.02)], 0.125, 9, "motor", cap="motor_end", dens=1.7)
    m.box((0.29, 0.565, 1.02), (0.24, 0.05, 0.20), "cast", skip="-y")
    m.tube([(0.46, 0.685, 1.02), (0.55, 0.685, 1.02)], 0.055, 6, "oily", caps=False)
    m.box((0.655, 0.670, 1.02), (0.21, 0.24, 0.20), "wp_pump", rot=(0, 0, 0), skip="-y", dens=1.8)
    pipe = lambda pts, r, n=6: m.tube(pts, r, n, "wp_pipe", caps=False, dens=1.6)
    pipe([(0.655, 0.78, 1.02), (0.655, 0.93, 1.115), (0.60, 1.22, 1.13), (0.42, 1.40, 1.02), (0.26, 1.39, 0.86)], 0.026)
    pipe([(0.72, 0.68, 1.12), (0.90, 0.68, 1.235), (1.55, 0.66, 1.235), (1.76, 0.74, 1.18)], 0.021)
    pipe([(0.10, 0.50, 0.30), (0.055, 0.80, 0.32), (0.10, 1.04, 0.42)], 0.030)
    m.tube([(0.78, 0.545, 0.90), (0.78, 0.60, 0.90)], 0.055, 7, "boss", front=True, dens=1.8)


def press_fittings(m):
    # the gauge on a bent pipe: glass gone, its needle hanging
    m.tube([(0.60, 1.38, 0.84), (0.60, 1.58, 0.93), (0.61, 1.64, 1.00)], 0.014, 5, "wp_pipe", caps=False)
    m.tube([(0.612, 1.735, 0.965), (0.605, 1.725, 1.050), (0.605, 1.725, 1.065)], [0.125, 0.128, 0.118], 14, "boss", cap="wp_gauge", dens=2.2)
    # lever stand on the floor before it
    m.box((1.76, 0.030, 1.17), (0.32, 0.06, 0.24), "cast", skip="-y")
    m.box((1.76, 0.42, 1.17), (0.13, 0.74, 0.12), "wp_stand", rot=(0, 0, 1.5), skip="+y-y")
    m.box((1.75, 0.86, 1.17), (0.33, 0.21, 0.19), "wp_valve", rot=(0, 2, 1.5), dens=2.1)
    for x, lean, ln in ((1.66, 0.09, 0.30), (1.76, -0.13, 0.28), (1.85, 0.02, 0.12)):
        end = A(x + lean, 0.96 + ln, 1.21)
        m.tube([(x, 0.95, 1.17), end], 0.0115, 4, "rubbed", caps=ln < 0.2)
        if ln > 0.2:
            m.tube([end - Y * 0.012, end + Y * 0.035], [0.021, 0.025], 6, "knob", dens=2.2)
    # bits left on the floor under it: an oil pool, a bar, a ring that came off an axle
    oval(m, 1.72, 0.72, 0.80, 0.42, "wl_oil", n=10)
    oval(m, 0.60, 1.44, 1.00, 0.40, "wl_oil", y=0.003, n=9)
    m.tube([(2.45, 0.022, 0.78), (3.18, 0.022, 0.60)], 0.021, 6, "raw", dens=1.4)
    ring = [A(2.42 + 0.115 * np.cos(q), 0.024, 1.17 + 0.115 * np.sin(q)) for q in np.arange(8) * np.pi / 4]
    m.S.tube(ring, 0.022, 3, "machine", closed=True, **m.opts("raw", dict(dens=1.6)))


def press_block(S):
    wheel_press(S)
    S.remesh = lambda meshes: remesh(S, meshes)


LATER = [wheelsets, lathe_block, press_block]                                                # append only, as in depot_machines_shapes.machines
