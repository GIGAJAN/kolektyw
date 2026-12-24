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


LATER = [wheelsets]                                                # append only, as in depot_machines_shapes.machines
