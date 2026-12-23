"""The buffer stops of depot 6 (#899), baked by bake_depot_props.py: one stop built of rolled steel, worn in three ways.

Origin = the end of the track on the ground: x across the track (0 = its middle), y up, +z towards the track. Two H-section
uprights, an old rail as a slanted strut behind each, a channel beam with its open side to the back, two round buffers.
Everything stays inside x +-1.20, y 0.08..1.53, z -0.60..0.45; the game keeps its own box collider.

A face is a flat picture (its bounding rectangle), so noise and stripes never bend with the shape; `remesh` then swaps the
picture's plain quad for the real outline, with `bend` (a sagging beam, a dent, a knocked-back end) moving the points only.
Paint: depot_stops_paint.py.
"""
import numpy as np
from cellar_props_kit import Chart, MATS, unit
import depot_stops_paint as paint

MATS["stop"] = paint.stop

A = lambda *v: np.array(v, float)
X, Y, Z = np.eye(3)
POST_X, POST_W, POST_TOP, FOOT = 0.76, 0.20, 1.50, 0.08
POST_Z = (-0.36, -0.16)
FLANGE, WEB = 0.03, 0.04
STRUT_TOP, STRUT_BACK, STRUT_T = 1.25, -0.60, 0.12
RAIL = [(0.06, 0), (0.06, 0.016), (0.012, 0.034), (0.012, 0.082), (0.034, 0.090), (0.034, 0.12)]   # half an old rail, foot first
BEAM_X, BEAM_Y, BEAM_Z, CUT = 1.20, (1.12, 1.50), -0.16, 0.10
LIP_X, PLATE, LIP = 1.04, 0.026, 0.03                              # where the flanges' cut corners begin; web and flange thickness
BUF_X, BUF_Y = 0.875, 1.32

# mids: where the beam's points stand; sag, dent (x, depth) and tip (side, depth) in metres
SPECS = {
    "stop_a": dict(mids=(-0.28, 0.30), sag=0.014, dent=(0.30, 0.012), tip=(0, 0)),
    "stop_b": dict(mids=(-0.34, 0.08), sag=0.005, dent=(-0.34, 0.030), tip=(1, 0.035)),
    "stop_c": dict(mids=(-0.05, 0.42), sag=0.022, dent=(-0.05, 0.018), tip=(-1, 0.045)),
}


class Stop:
    def __init__(self, S, name):
        S.piece(name)
        S.frame()
        self.S, self.name, self.k = S, name, SPECS[name]
        self.xs = [-BEAM_X, -BEAM_X + CUT, -POST_X, *self.k["mids"], POST_X, BEAM_X - CUT, BEAM_X]

    def solid(self, lo, hi):
        lo, hi = A(*lo), A(*hi)
        self.S.solids.append(((lo + hi) / 2, np.eye(3), (hi - lo) / 2, self.name))

    def bend(self, p):
        """Only the beam gives: it hangs between the posts, a wagon pushed it in, one free end is knocked back."""
        q, k = np.array(p, float), self.k
        near = max(0.0, 1 - (p[0] / POST_X) ** 2)
        front = 1 + p[2] / -BEAM_Z                                 # the back edges stay against the posts
        q[1] -= k["sag"] * near
        q[2] -= k["dent"][1] * near * front * np.exp(-((p[0] - k["dent"][0]) / 0.3) ** 2)
        q[2] -= k["tip"][1] * max(0.0, (p[0] * k["tip"][0] - (BEAM_X - CUT)) / CUT)
        return q

    def face(self, polys, out, tag, up=Y, dens=1.4, bend=False, outline=None, normal=None, **o):
        """Convex polygons lying in one plane that looks to `out`, painted as one picture. up = what is up in it."""
        n = unit(A(*out))
        up = unit(up - n * (up @ n))
        right = np.cross(up, n)
        polys = [[A(*p) for p in q] for q in polys]
        flat = lambda q: np.array([[p @ right, -(p @ up)] for p in q])
        lo = np.min([flat(q).min(0) for q in polys], 0)
        w, h = np.max([flat(q).max(0) for q in polys], 0) - lo
        base = n * (polys[0][0] @ n)
        at = lambda u, v: base + right * (lo[0] + u) - up * (lo[1] + v)
        part = self.S._part("stop", dict(dens=dens, tag=tag, name=self.name, dirt=0.35, dust=0.35, damp=0.0,
                                         outline=flat(outline if outline is not None else polys[0]) - lo, **o))
        ch = Chart(np.array([[at(0, 0), at(w, 0)], [at(0, h), at(w, h)]]), np.broadcast_to(n, (2, 2, 3)).copy(), A(0, w), A(0, h), part, "", "v")
        ch.tris = []
        for q in polys:
            uv = flat(q) - lo
            pts = [self.bend(p) if bend else p for p in q]
            nn = [normal(p) if normal else n for p in q]
            for i in range(1, len(q) - 1):
                ch.tris.append([(pts[j], nn[j], uv[j]) for j in (0, i, i + 1)])
        self.S.charts.append(ch)

    def strip(self, cols, out, tag, **o):
        """Quads between neighbouring columns (each two points), one picture."""
        self.face([[a[0], b[0], b[1], a[1]] for a, b in zip(cols, cols[1:])], out, tag, outline=[c[0] for c in cols] + [c[1] for c in cols[::-1]], **o)

    def plate(self, tri, axis, thick, tag="gusset"):
        """A triangular plate (corner first): both faces and its long edge."""
        a, b, c = [A(*p) for p in tri]
        d = axis * thick / 2
        self.face([[a + d, b + d, c + d]], axis, tag)
        self.face([[a - d, b - d, c - d]], -axis, tag)
        n = np.cross(axis, c - b)
        self.face([[b + d, c + d, c - d, b - d]], n if n @ (b - a) > 0 else -n, tag, up=b - c)

    def uprights(self):
        z0, z1 = POST_Z
        w, t = POST_W / 2, WEB / 2
        for s in (-1, 1):
            x = POST_X * s
            wall = lambda xa, za, xb, zb, out, top=POST_TOP, **o: self.face(
                [[(x + xa, top, za), (x + xb, top, zb), (x + xb, FOOT, zb), (x + xa, FOOT, za)]], out, "post", **o)
            wall(-w, z1, w, z1, Z, top=BEAM_Y[0] + 0.02)               # above that the beam covers it
            wall(-w, z0, w, z0, -Z)
            for m in (-1, 1):
                wall(m * w, z1, m * w, z1 - FLANGE, X * m)
                wall(m * w, z0, m * w, z0 + FLANGE, X * m)
                wall(m * t, z1 - FLANGE, m * w, z1 - FLANGE, -Z, dens=1.0, deep=True)
                wall(m * t, z0 + FLANGE, m * w, z0 + FLANGE, Z, dens=1.0, deep=True)
                wall(m * t, z0 + FLANGE, m * t, z1 - FLANGE, X * m, deep=True)
            rect = lambda a, b, c, d: [(x + a, POST_TOP, c), (x + b, POST_TOP, c), (x + b, POST_TOP, d), (x + a, POST_TOP, d)]
            self.face([rect(-w, w, z1 - FLANGE, z1), rect(-t, t, z0 + FLANGE, z1 - FLANGE), rect(-w, w, z0, z0 + FLANGE)], Y, "post", up=-Z,
                      outline=rect(-w, w, z0, z1))
            for a, b in ((z1 - FLANGE, z1), (z0, z0 + FLANGE)):
                self.solid((x - w, FOOT, a), (x + w, POST_TOP, b))
            self.solid((x - t, FOOT, z0), (x + t, POST_TOP, z1))

    def struts(self):
        """Rails, head to the back, their upper ends cut to lie flat against the uprights."""
        z0, lean = POST_Z[0], (POST_Z[0] - STRUT_BACK) / (STRUT_TOP - FOOT)
        along = unit(A(0, 1, lean))
        ring = RAIL + [(-x, s) for x, s in RAIL[::-1]]
        for s in (-1, 1):
            def end(p, top):
                x, d = p
                gap = STRUT_T - d
                y = STRUT_TOP - gap / lean if top else FOOT
                return A(POST_X * s + x, y, z0 - lean * (STRUT_TOP - y) + gap)
            for a, b in zip(ring, ring[1:] + ring[:1]):
                q = [end(a, 1), end(b, 1), end(b, 0), end(a, 0)]
                n = np.cross(along, end(b, 0) - end(a, 0))
                side = A(b[1] - a[1], 0, b[0] - a[0])              # the outline runs with its inside always on the same hand
                self.face([q], n if n @ side > 0 else -n, "strut", up=along)
            c = A(POST_X * s, 0.5, z0 - lean * (STRUT_TOP - 0.5) + STRUT_T / 2)
            B = np.array([X, along, np.cross(X, along)]).T
            self.S.solids.append((c, B, A(0.03, 0.42, 0.05), self.name))

    def beam(self):
        y0, y1 = BEAM_Y
        rise = lambda x: 0.11 if abs(abs(x) - BEAM_X) < 1e-6 else 0.0    # the cut corners
        def slope(p):                                              # the light follows the dent
            t = self.bend(p + X * 0.03) - self.bend(p - X * 0.03)
            return unit(A(-t[2], 0, t[0]))
        cols = lambda z: [((x, y1 - rise(x), z), (x, y0 + rise(x), z)) for x in self.xs]
        self.strip(cols(0), Z, "front", bend=True, normal=slope, dens=1.5)
        self.strip(cols(-PLATE), -Z, "back", bend=True, dens=1.1)
        for s in (-1, 1):                                          # the plate's own edge past the flanges
            a, b = (BEAM_X - CUT) * s, BEAM_X * s
            loop = [(a, y1), (b, y1 - 0.11), (b, y0 + 0.11), (a, y0)]
            for (xa, ya), (xb, yb) in zip(loop, loop[1:]):
                self.face([[(xa, ya, 0), (xb, yb, 0), (xb, yb, -PLATE), (xa, ya, -PLATE)]], ((ya - yb) * s, (xb - xa) * s, 0), "rim",
                          up=A(xa - xb, ya - yb, 0), bend=True)
        xf = [-(BEAM_X - CUT), -LIP_X, *self.xs[2:-2], LIP_X, BEAM_X - CUT]
        depth = lambda x: BEAM_Z + 0.06 if abs(x) > LIP_X + 1e-6 else BEAM_Z
        for y, m in ((y1, 1), (y0, -1)):
            self.strip([((x, y, 0), (x, y, depth(x))) for x in xf], Y * m, "flange", up=-Z * m, bend=True)
            inner = y - m * LIP
            self.strip([((x, inner, -PLATE), (x, inner, depth(x))) for x in xf], -Y * m, "flange", up=Z * m, bend=True, dens=1.0)
            self.strip([((x, y, BEAM_Z), (x, inner, BEAM_Z)) for x in xf[1:-1]], -Z, "lip", bend=True)
            for s in (-1, 1):
                e, l = (BEAM_X - CUT) * s, LIP_X * s
                self.face([[(e, y, BEAM_Z + 0.06), (l, y, BEAM_Z), (l, inner, BEAM_Z), (e, inner, BEAM_Z + 0.06)]], (0.06 * s, 0, -0.06), "lip")
                self.face([[(e, y, -PLATE), (e, y, BEAM_Z + 0.06), (e, inner, BEAM_Z + 0.06), (e, inner, -PLATE)]], X * s, "lip")
            self.solid((-1.1, min(y, inner), BEAM_Z), (1.1, max(y, inner), 0))
        self.solid((-BEAM_X, y0, -PLATE), (BEAM_X, y1, 0))

    def gussets(self):
        y0, z = BEAM_Y[0], POST_Z[1]
        for s in (-1, 1):
            x = POST_X * s
            self.plate([(x, y0, z), (x, y0, -0.02), (x, y0 - 0.22, z)], X, 0.022)                    # under the beam, reaching forward
            zz, inn, outw = z - 0.008, x - s * POST_W / 2, x + s * POST_W / 2
            self.plate([(inn, y0 + 0.028, zz), (inn - s * 0.22, y0 + 0.028, zz), (inn, y0 - 0.20, zz)], Z, 0.016)
            self.plate([(outw, y0 + 0.028, zz), (outw + s * 0.16, y0 + 0.028, zz), (outw, y0 - 0.16, zz)], Z, 0.016)

    def buffers(self):
        for s in (-1, 1):
            c = A(BUF_X * s, BUF_Y, 0)
            skin = lambda r, z0, z1, n, tag, dens=1.4: self.S.tube([c + Z * z0, c + Z * z1], r, n, "stop", caps=False, dens=dens, tag=tag, name=self.name,
                                                                  mid=tuple(c), dirt=0.35, dust=0.35, damp=0.0)
            ring = lambda r, z, n: [c + A(r * np.cos(a), r * np.sin(a), z) for a in np.arange(n) * 2 * np.pi / n]
            fan = lambda r, z, n: [[c + Z * z, p, q] for p, q in zip(ring(r, z, n), np.roll(ring(r, z, n), -1, 0))]
            skin(0.14, 0.0, 0.08, 10, "collar")
            self.face(fan(0.14, 0.08, 10), Z, "collar_face", outline=ring(0.14, 0.08, 10), mid=tuple(c))
            skin(0.09, 0.08, 0.38, 8, "shank")
            skin(0.21, 0.38, 0.428, 14, "disc_rim")
            self.face(fan(0.21, 0.38, 14), -Z, "disc_back", outline=ring(0.21, 0.38, 14), mid=tuple(c), dens=1.1)
            out, mid, top = ring(0.21, 0.428, 14), ring(0.13, 0.443, 14), c + Z * 0.45
            dome = []
            for i in range(14):
                k = (i + 1) % 14
                dome += [[top, mid[i], mid[k]], [mid[i], out[i], out[k], mid[k]]]
            self.face(dome, Z, "disc", outline=out, mid=tuple(c), normal=lambda p: unit((p - c) * A(1, 1, 0) * 1.5 + Z * 0.8), dens=1.7)


def remesh(S, meshes):
    """The kit made a plain quad of every picture: put the real outline in its place (tubes are kept as they are)."""
    for key in meshes:
        old, new, i = meshes[key], [], 0
        for ch in [c for c in S.charts if (c.part["piece"], c.part["layer"]) == key]:
            size = 6 * (ch.pts.shape[0] - 1) * (ch.pts.shape[1] - 1)
            block, i = old[i:i + size], i + size
            if not hasattr(ch, "tris"):
                new += block
                continue
            right, down = ch.pts[0, 1] - ch.pts[0, 0], ch.pts[1, 0] - ch.pts[0, 0]
            at = np.array([[(p - ch.pts[0, 0]) @ unit(right), (p - ch.pts[0, 0]) @ unit(down), 1.0] for p, _, _ in block])
            fit = np.linalg.lstsq(at, np.array([t for _, _, t in block]), rcond=None)[0]
            for tri in ch.tris:
                a, b, d = [(p, n, tuple(A(uv[0], uv[1], 1.0) @ fit)) for p, n, uv in tri]
                g = np.cross(b[0] - a[0], d[0] - a[0])
                if np.linalg.norm(g) > 1e-9:
                    new += (a, b, d) if g @ (a[1] + b[1] + d[1]) < 0 else (a, d, b)              # Godot: clockwise is the front
        assert i == len(old), "%s: %d corners left over" % (key, len(old) - i)
        meshes[key] = new


def stops(S):
    for name in SPECS:
        s = Stop(S, name)
        s.uprights()
        s.struts()
        s.beam()
        s.gussets()
        s.buffers()
    S.remesh = lambda meshes: remesh(S, meshes)
