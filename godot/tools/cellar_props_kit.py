"""The kit behind bake_cellar_props.py (#659): simple shapes, one unwrapped picture per face, and the paint on them.

Every face of every prop gets its OWN place in the atlas (nothing is shared, nothing repeats) and is painted texel by
texel by where it is in the cellar: dirt climbs from the floor, damp grows toward the flooded end, soot gathers round the
stove, corners between parts go dark, edges wear pale. Units are metres, world axes: +x east, +y up, +z south.
"""
import os, sys
import numpy as np
from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from bake_cellar_wall import PAL, blur, load, lum, oklab, resize, ss  # noqa: E402
from bake_cellar_rooms import LETTERS as WALL_LETTERS                  # noqa: E402

LETTERS = dict(WALL_LETTERS, **{
    "Х": [[(.05, 1.4), (.9, 0)], [(.9, 1.4), (.1, 0)]], "Ч": [[(.1, 1.4), (.1, .8), (.85, .7)], [(.85, 1.4), (.85, 0)]], "Г": [[(.1, 0), (.1, 1.4), (.85, 1.35)]],
    "М": [[(.05, 0), (.1, 1.4), (.5, .6), (.9, 1.4), (.95, 0)]], "Д": [[(0, -.2), (0, .1), (1, .1), (1, -.2)], [(.15, .1), (.4, 1.4), (.85, 1.4), (.85, .1)]],
    "Б": [[(.85, 1.4), (.1, 1.4), (.1, 0), (.8, .05), (.85, .6), (.12, .75)]], "Я": [[(.05, 0), (.4, .65), (.1, 1.0), (.4, 1.4), (.85, 1.4), (.85, 0)], [(.4, .65), (.85, .65)]],
    "Ь": [[(.1, 1.4), (.1, 0), (.7, .05), (.75, .6), (.12, .7)]], "Ы": [[(.05, 1.4), (.05, 0), (.5, .05), (.55, .6), (.07, .7)], [(.9, 1.4), (.9, 0)]],
    "Ю": [[(0, 0), (0, 1.4)], [(0, .7), (.35, .7)], [(.65, 1.4), (.35, 1.0), (.35, .4), (.65, 0), (.95, .4), (.95, 1.0), (.65, 1.4)]],
    "J": [[(.75, 1.4), (.75, .2), (.4, 0), (.1, .25)]], "U": [[(.1, 1.4), (.1, .15), (.5, 0), (.85, .15), (.85, 1.4)]], "N": [[(.1, 0), (.1, 1.4), (.85, 0), (.85, 1.4)]],
    "R": [[(.1, 0), (.1, 1.4), (.8, 1.2), (.75, .8), (.1, .7), (.85, 0)]], "G": [[(.85, 1.2), (.4, 1.4), (.1, .7), (.4, 0), (.85, .2), (.85, .65), (.5, .65)]],
    "D": [[(.1, 0), (.1, 1.4), (.6, 1.3), (.85, .7), (.6, .1), (.1, 0)]], "I": [[(.4, 0), (.4, 1.4)]],
    "Ц": [[(.05, 1.4), (.05, 0), (.9, 0), (1.0, -.25)], [(.8, 1.4), (.8, 0)]],
    "/": [[(.1, -.1), (.8, 1.5)]], ":": [[(.3, .3), (.35, .36)], [(.3, 1.0), (.35, 1.06)]], "+": [[(.1, .7), (.9, .7)], [(.5, 1.1), (.5, .3)]]})

SS = 2                       # painted at twice the size, then shrunk
PPM = 73.0                   # texels per metre, as on the cellar walls
A = lambda *v: np.array(v, float)


def unit(v):
    return v / max(np.linalg.norm(v), 1e-9)


def turn(rx=0.0, ry=0.0, rz=0.0):
    """Rotation matrix (degrees), Godot's order: y, then x, then z."""
    a, b, c = np.radians([rx, ry, rz])
    X = np.array([[1, 0, 0], [0, np.cos(a), -np.sin(a)], [0, np.sin(a), np.cos(a)]])
    Y = np.array([[np.cos(b), 0, np.sin(b)], [0, 1, 0], [-np.sin(b), 0, np.cos(b)]])
    Z = np.array([[np.cos(c), -np.sin(c), 0], [np.sin(c), np.cos(c), 0], [0, 0, 1]])
    return Y @ X @ Z


# ---------------------------------------------------------------- shapes

class Chart:
    """One face (or one unrolled skin): a grid of points, rows running down the picture, with its size in metres."""

    def __init__(self, pts, nrm, us, vs, part, hard, grain="v", disc=None):
        self.pts, self.nrm, self.us, self.vs = pts, nrm, us, vs
        self.part, self.hard, self.grain, self.disc = part, hard, grain, disc   # hard = which edges are real edges: l, r, t, b


class Set:
    """All shapes of one atlas. `piece(name)` starts a new prop: one mesh in the game."""

    def __init__(self, seed):
        self.charts, self.solids, self.parts, self.name = [], [], [], ""
        self.rng = np.random.default_rng(seed)
        self.at, self.B = A(0, 0, 0), np.eye(3)                # the frame shapes are given in (a door hung askew...)

    def frame(self, at=(0, 0, 0), rot=(0, 0, 0)):
        self.at, self.B = A(*at), turn(*rot)

    def piece(self, name):
        self.name = name

    def _part(self, mat, o):
        p = dict(piece=self.name, mat=mat, dens=o.pop("dens", 1.0) * PPM, layer=o.pop("layer", "solid"), seed=int(self.rng.integers(1 << 30)), o=o)
        p["back"], p["backs"] = o.pop("back", 0.5), o.pop("backs", "")
        self.parts.append(p)
        return p

    def quad(self, tl, tr, br, bl, mat, hard="lrtb", grain="v", part=None, **o):
        part = part or self._part(mat, o)
        g = self.at + np.array([[tl, tr], [bl, br]], float) @ self.B.T
        n = unit(np.cross(g[1, 0] - g[0, 0], g[0, 1] - g[0, 0]))
        w = (np.linalg.norm(g[0, 1] - g[0, 0]) + np.linalg.norm(g[1, 1] - g[1, 0])) / 2
        h = (np.linalg.norm(g[1, 0] - g[0, 0]) + np.linalg.norm(g[1, 1] - g[0, 1])) / 2
        self.charts.append(Chart(g, np.broadcast_to(n, g.shape).copy(), A(0, w), A(0, h), part, hard, grain))
        return part

    def box(self, c, s, mat, rot=(0, 0, 0), j=0.0, skip="", solid=True, faces=None, taper=None, **o):
        """Box round c. j = metres each corner is out of true. skip: faces nobody can see, e.g. "-y+x". faces: other
        materials for single faces. backs: faces painted with coarser pixels (`back`), where nobody comes close."""
        c, s = A(*c), A(*s)
        B = rot if isinstance(rot, np.ndarray) else turn(*rot)
        part = self._part(mat, o)
        k = {}
        for x in (-1, 1):
            for y in (-1, 1):
                for z in (-1, 1):
                    p = A(x, y, z) * s / 2
                    if taper is not None and y > 0:
                        p[[0, 2]] *= taper
                    k[x, y, z] = c + B @ (p + self.rng.uniform(-j, j, 3))
        axis = int(np.argmax(s))
        #        tl, tr, br, bl seen from outside; the axes that run along u and v
        F = {"+x": ((1, 1, 1), (1, 1, -1), (1, -1, -1), (1, -1, 1), 2, 1), "-x": ((-1, 1, -1), (-1, 1, 1), (-1, -1, 1), (-1, -1, -1), 2, 1),
             "+z": ((-1, 1, 1), (1, 1, 1), (1, -1, 1), (-1, -1, 1), 0, 1), "-z": ((1, 1, -1), (-1, 1, -1), (-1, -1, -1), (1, -1, -1), 0, 1),
             "+y": ((-1, 1, -1), (1, 1, -1), (1, 1, 1), (-1, 1, 1), 0, 2), "-y": ((-1, -1, 1), (1, -1, 1), (1, -1, -1), (-1, -1, -1), 0, 2)}
        for name, (a, b, d, e, au, av) in F.items():
            if name in skip:
                continue
            p = part
            if faces and name in faces:
                m2, o2 = faces[name]
                p = self._part(m2, dict(dens=part["dens"] / PPM, **o2))
            self.quad(k[a], k[b], k[d], k[e], mat, grain="u" if axis == au else "v" if axis == av else "end", part=p)
            self.charts[-1].face = name
        if solid:
            self.solids.append((self.at + self.B @ c, self.B @ B, s / 2, self.name))
        return part

    def tube(self, path, r, n, mat, caps=True, closed=False, flat=False, capmat=None, solid=True, squash=None, bump=0.0, **o):
        """A skin round a path: pipes, legs, barrels, bottles (r = one radius per point), rings (closed)."""
        path = self.at + np.array(path, float) @ self.B.T
        m = len(path)
        r = np.broadcast_to(np.array(r, float), (m,)).copy()
        part = self._part(mat, o)
        nxt, prv = np.roll(path, -1, 0), np.roll(path, 1, 0)
        t = nxt - prv
        if not closed:
            t[0], t[-1] = path[1] - path[0], path[-1] - path[-2]
        for i in range(m):                                     # repeated points (a step in the radius) take the overall direction
            if np.linalg.norm(t[i]) < 1e-6:
                t[i] = path[-1] - path[0]
        t = np.array([unit(x) for x in t])
        e = unit(np.cross(t[0], A(0, 0, 1) if abs(t[0][2]) < 0.9 else A(0, 1, 0)))
        rings, norms, v = [], [], [0.0]
        ang = np.linspace(0, 2 * np.pi, n + 1)
        idx = list(range(m)) + ([0] if closed else [])
        for q, i in enumerate(idx):
            e = unit(e - t[i] * (e @ t[i]))
            f = np.cross(t[i], e)
            d = np.cos(ang)[:, None] * e + np.sin(ang)[:, None] * f
            if squash is not None:
                d = d * squash
            if q:
                p0 = idx[q - 1]
                v.append(v[-1] + max(np.hypot(np.linalg.norm(path[i] - path[p0]), r[i] - r[p0]), 1e-4))
            slope = 0.0
            if not closed:
                a, b = max(i - 1, 0), min(i + 1, m - 1)
                slope = np.arctan2(r[a] - r[b], max(np.linalg.norm(path[b] - path[a]), 1e-4))
            dent = self.rng.uniform(-bump, bump, n + 1)
            dent[-1] = dent[0]
            rings.append(path[i] + d * (r[i] + dent * min(1, r[i] / 0.05))[:, None])
            nn = d * np.cos(slope) + t[i] * np.sin(slope)
            norms.append(nn / np.linalg.norm(nn, axis=1)[:, None])
        pts, nrm = np.array(rings), np.array(norms)
        us = ang * r.max() * 1.0
        self.charts.append(Chart(pts, nrm, us, np.array(v), part, "" if closed else "tb", "v"))
        self.charts[-1].face = "skin"
        if caps and not closed:
            for i, sgn in ((0, -1), (m - 1, 1)):
                if r[i] < 0.004:
                    continue
                cp = part if capmat is None else self._part(capmat[0], dict(dens=part["dens"] / PPM, **capmat[1]))
                c0 = path[i]
                ring = pts[i][:-1] - c0
                x, y = unit(ring[0]), unit(np.cross(t[i], ring[0]))
                self.charts.append(Chart(np.array([[c0]]), np.array([[t[i] * sgn]]), A(0, 2 * r[i]), A(0, 2 * r[i]), cp, "", "end",
                                         dict(c=c0, x=x, y=y, r=r[i], ring=ring)))
                self.charts[-1].face = "cap0" if sgn < 0 else "cap1"
        if solid and not closed:
            for a, b, ra, rb in zip(path, path[1:], r, r[1:]):
                L = np.linalg.norm(b - a)
                if L > 0.02 and max(ra, rb) > 0.012:
                    w = unit(b - a)
                    x = unit(np.cross(w, A(0, 0, 1) if abs(w[2]) < 0.9 else A(0, 1, 0)))
                    self.solids.append(((a + b) / 2, np.array([x, w, np.cross(x, w)]).T, A(max(ra, rb) * 0.9, L / 2, max(ra, rb) * 0.9), self.name))
        return part

    def lathe(self, base, profile, n, mat, axis=(0, 1, 0), **o):
        """Turned shape: profile = (radius, height) from the bottom up."""
        ax = unit(A(*axis))
        return self.tube([A(*base) + ax * h for _, h in profile], [q for q, _ in profile], n, mat, **o)

    def grid(self, pts, mat, **o):
        """A bumpy sheet: pts[row][column]."""
        pts = self.at + np.array(pts, float) @ self.B.T
        part = self._part(mat, o)
        du, dv = np.gradient(pts, axis=1), np.gradient(pts, axis=0)
        n = np.cross(dv, du)
        n /= np.maximum(np.linalg.norm(n, axis=2), 1e-9)[..., None]
        us = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(pts, axis=1), axis=2).mean(0))])
        vs = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(pts, axis=0), axis=2).mean(1))])
        self.charts.append(Chart(pts, n, us, vs, part, "", "v"))
        self.charts[-1].face = "sheet"
        return part


# ---------------------------------------------------------------- noise and photos

def _hash(x, y, z, s):
    h = (x.astype(np.int64) * 374761393 + y.astype(np.int64) * 668265263 + z.astype(np.int64) * 2147483647 + s * 1274126177) & 0xFFFFFFFF
    h = ((h ^ (h >> 13)) * 1274126177) & 0xFFFFFFFF
    return ((h ^ (h >> 16)) & 0xFFFFFF) / float(0xFFFFFF)


def n3(P, cell, seed=0, octaves=2):
    """Smooth noise 0..1 in space, so stains run on from face to face. cell: metres, or one number per axis."""
    out, amp, tot = 0.0, 1.0, 0.0
    Q = P / np.asarray(cell, float)
    for o in range(octaves):
        i = np.floor(Q)
        f = Q - i
        f = f * f * (3 - 2 * f)
        x, y, z = i[..., 0], i[..., 1], i[..., 2]
        v = 0
        for dx in (0, 1):
            wx = f[..., 0] if dx else 1 - f[..., 0]
            for dy in (0, 1):
                wy = f[..., 1] if dy else 1 - f[..., 1]
                for dz in (0, 1):
                    v = v + wx * wy * (f[..., 2] if dz else 1 - f[..., 2]) * _hash(x + dx, y + dy, z + dz, seed + o * 17)
        out, tot, amp, Q = out + amp * v, tot + amp, amp * 0.55, Q * 2.03
    return np.clip((out / tot - 0.5) * 1.35 + 0.5, 0, 1)


class Photos:
    """CC0 photos (Poly Haven), used only as grey detail or as a mask: the colours always come from the palette."""

    def __init__(self, root):
        self.root, self.raw, self.cut = root, {}, {}

    @staticmethod
    def _noise(name):
        """Stand-in when there are no photos (root "-"): seeded blotches and grain, its own for every photo name."""
        r = np.random.default_rng(hash_name(name))
        a = 0.0
        for cells, k in ((8, 0.3), (32, 0.3), (128, 0.2), (512, 0.2)):
            a = a + k * np.dstack([resize(r.random((cells, cells)), 512, 512) for _ in range(3)])
        return np.clip(a, 0, 1)

    def get(self, name, kind, size_m, dens):
        key = (name, kind, size_m, round(dens))
        if key not in self.cut:
            if (name, kind) not in self.raw:
                a = self._noise(name) if self.root == "-" else load(self.root, name + ".jpg")
                if a.shape[0] > 1024:
                    a = resize(a, 1024 * a.shape[1] / a.shape[0], 1024)
                if kind == "l":                               # brightness against its surroundings
                    l = lum(a)
                    lo = blur(l, 60)
                    d = (l - lo) / np.maximum(lo, 0.08)
                    d = d / max(d.std(), 1e-6)
                elif kind == "rb":                            # how red against blue: rust, or bare wood under blue paint
                    d = blur(a[..., 0] - a[..., 2], 1)
                    d = np.argsort(np.argsort(d[::4, ::4].ravel())).reshape(d[::4, ::4].shape) / (d[::4, ::4].size - 1.0)
                self.raw[name, kind] = d
            d = self.raw[name, kind]
            if name == "wood_peeling_paint_weathered":        # its grain lies down; ours stands up
                d = d.T
            n = max(int(size_m * dens * SS), 8)
            self.cut[key] = resize(d, n, int(n * d.shape[0] / d.shape[1]), Image.BOX if n < d.shape[1] else Image.BICUBIC)
        return self.cut[key]


PH = None                    # set by the bake


# ---------------------------------------------------------------- what the paint knows about one face

class Ctx:
    def __init__(self, ch, solids):
        p = ch.part
        self.ch, self.o, self.seed, self.dens, self.face = ch, p["o"], p["seed"], p["dens"], getattr(ch, "face", "quad")
        self.r = np.random.default_rng(p["seed"] ^ (abs(hash_name(self.face)) & 0xFFFF))
        self.w, self.h = float(ch.us[-1]), float(ch.vs[-1])
        d = self.dens * (p["back"] if self.face in p["backs"] else 1.0)
        self.pw, self.ph = max(int(round(self.w * d)), 2), max(int(round(self.h * d)), 2)
        W, H = self.pw * SS, self.ph * SS
        u, v = (np.arange(W) + 0.5) / W * self.w, (np.arange(H) + 0.5) / H * self.h
        self.u, self.v = np.meshgrid(u, v)
        self.px = self.w / W
        if ch.disc:
            q = ch.disc
            self.P = q["c"] + (self.u - q["r"])[..., None] * q["x"] + (q["r"] - self.v)[..., None] * q["y"]
            self.N = np.broadcast_to(ch.nrm[0, 0], self.P.shape)
            self.edge = np.maximum(q["r"] - np.hypot(self.u - q["r"], self.v - q["r"]), 0)
        else:
            i, fi = self._cell(ch.us, u)
            k, fk = self._cell(ch.vs, v)
            f, g = fi[None, :, None], fk[:, None, None]
            mixp = lambda a: (a[k][:, i] * (1 - f) + a[k][:, i + 1] * f) * (1 - g) + (a[k + 1][:, i] * (1 - f) + a[k + 1][:, i + 1] * f) * g
            self.P, self.N = mixp(ch.pts), mixp(ch.nrm)
            e = np.full(self.u.shape, 9.0)
            for c, x in (("l", self.u), ("r", self.w - self.u), ("t", self.v), ("b", self.h - self.v)):
                if c in ch.hard:
                    e = np.minimum(e, x)
            self.edge = e
        self.P = self.P + self.r.normal(0, 1e-5, 3)
        self.ao = self._shade(solids)
        self.fine = self.r.random(self.u.shape)

    @staticmethod
    def _cell(xs, x):
        i = np.clip(np.searchsorted(xs, x, "right") - 1, 0, len(xs) - 2)
        return i, np.clip((x - xs[i]) / np.maximum(xs[i + 1] - xs[i], 1e-9), 0, 1)

    def _shade(self, solids):
        """How boxed in each spot is by the parts, walls and floor round it: 0 open .. 1 shut in."""
        P, N = self.P, self.N
        H, W = P.shape[:2]
        ys = np.unique(np.linspace(0, H - 1, max(2, min(H, H // 5 + 2))).astype(int))
        xs = np.unique(np.linspace(0, W - 1, max(2, min(W, W // 5 + 2))).astype(int))
        p, n = P[np.ix_(ys, xs)].reshape(-1, 3), N[np.ix_(ys, xs)].reshape(-1, 3)
        lo, hi = p.min(0) - 0.24, p.max(0) + 0.24
        C, B, S, R = solids
        near = np.nonzero(((C + R > lo) & (C - R < hi)).all(1))[0]
        occ = np.zeros(len(p))
        wt = 0.0
        for d in DIRS:
            for dist, k in ((0.035, 1.0), (0.09, 0.8), (0.2, 0.55)):
                dd = d if d @ n[0] > 0 else -d
                q = p + n * 0.006 + (dd * 0.8 + n * 0.45) * dist
                hit = q[:, 1] < 0
                for i in near:
                    l = (q - C[i]) @ B[i]
                    hit |= (np.abs(l) < S[i]).all(1)
                occ += hit * k
                wt += k
        occ = (occ / wt).reshape(len(ys), len(xs))
        return np.clip(resize(occ, W, H, Image.BILINEAR), 0, 1)

    # -- fields
    def n(self, cell, seed=0, octaves=2, own=False):
        return n3(self.P, cell, seed + (self.seed % 9973 if own else 0), octaves)

    def photo(self, name, size_m, kind="l", along=True):
        """A photo cut-out at a random spot for this part; along: its up-down direction follows the grain."""
        a = PH.get(name, kind, size_m, self.dens)
        ou, ov = np.random.default_rng(self.seed).integers(0, 4096, 2)
        gx, gy = (self.u, self.v) if (self.ch.grain != "u" or not along) else (self.v, self.u)
        k = self.dens * SS
        return a[((gy * k).astype(int) + ov) % a.shape[0], ((gx * k).astype(int) + ou) % a.shape[1]]

    def strokes(self, lines, width):
        im = Image.new("L", (self.u.shape[1], self.u.shape[0]), 0)
        d = ImageDraw.Draw(im)
        for ln in lines:
            d.line([(u / self.px, v / self.h * self.u.shape[0]) for u, v in ln], fill=255, width=max(1, int(round(width / self.px))), joint="curve")
        return np.asarray(im, float) / 255

    def poly(self, pts):
        im = Image.new("L", (self.u.shape[1], self.u.shape[0]), 0)
        ImageDraw.Draw(im).polygon([(u / self.px, v / self.h * self.u.shape[0]) for u, v in pts], fill=255)
        return np.asarray(im, float) / 255

    def rect(self, u0, v0, u1, v1, rough=0.0):
        e = (self.n(0.03, 5, 2, True) - 0.5) * 2 * rough
        return ((self.u > u0 + e) & (self.u < u1 + e) & (self.v > v0 + e) & (self.v < v1 + e)).astype(float)

    def ring(self, u, v, r, wd):
        return (np.abs(np.hypot(self.u - u, self.v - v) - r) < wd / 2).astype(float)

    def disc(self, u, v, r):
        return (np.hypot(self.u - u, self.v - v) < r).astype(float)

    def text(self, s, u, v, size, width, seed=0, wob=0.05):
        """By hand: every stroke a bit off. (u, v) = top left; size = letter width."""
        r = np.random.default_rng(seed)
        lines, x = [], 0.0
        tilt = r.normal(0, 0.035)
        for ch in s:
            hop = r.normal(0, 0.05)
            for ln in LETTERS[ch]:
                lines.append([(u + (x + a + r.normal(0, wob)) * size, v + (1.4 - b + hop + r.normal(0, wob)) * size + x * size * tilt) for a, b in ln])
            x += 0.6 if ch in " ." else 1.28
        return self.strokes(lines, width)


def hash_name(s):
    return sum((i + 7) * ord(c) for i, c in enumerate(s))


DIRS = [unit(A(*d)) for d in ((1, 0.3, 0.2), (-0.4, 1, 0.3), (0.2, -0.3, 1), (-1, -0.4, 0.6), (0.6, 0.8, -0.7), (0.1, -1, -0.3))]


# ---------------------------------------------------------------- paint

def col(c):
    return PAL[c] if isinstance(c, str) else np.asarray(c, float)


def mix(a, colour, t):
    return a * (1 - np.clip(t, 0, 1)[..., None]) + col(colour) * np.clip(t, 0, 1)[..., None]


def ramp(t, names):
    c = np.array([PAL[n] for n in names])
    x = np.clip(t, 0, 1) * (len(c) - 1)
    i = np.minimum(x.astype(int), len(c) - 2)
    f = (x - i)[..., None]
    return c[i] * (1 - f) + c[i + 1] * f


WOODS = {"grey": "TAR MORTAR_DARK DIRT SILICATE_DARK WHITEWASH_DARK SILICATE_LIGHT", "brown": "TAR WOOD_DARK WOOD VARNISH DIRT STRAW",
         "dark": "MUD TAR WOOD_DARK FLOORBOARDS WOOD VARNISH", "fresh": "WOOD_DARK WOOD VARNISH_LIGHT STRAW WALLPAPER_LIGHT",
         "red": "MUD BRICK_SOOT OXIDE_RED VARNISH BRICK_RED", "varnish": "MUD WOOD_DARK VARNISH VARNISH VARNISH_LIGHT"}
RUSTS = "GUARD_BOOTS SOOT RUST OXIDE_RED RUST_BRIGHT"
WOOD_PHOTOS = ("old_planks_02", "weathered_planks", "wood_planks_dirt", "worn_planks", "wood_planks_grey", "rough_wood")


def nails_on(c, rgb, nails, run=0.12):
    """Rusty nail heads and the brown runs under them. nails: world points."""
    down = np.abs(c.N[..., 1]).mean() < 0.5
    for i, q in enumerate(nails):
        d = c.P - A(*q)
        if np.abs(d).max(axis=2).min() > 0.02:
            continue
        side = np.sqrt((d[..., [0, 2]] ** 2).sum(-1))
        if down:
            ln = run * (0.4 + 1.2 * _hash(A(i), A(3), A(1), c.seed % 997)[0])
            m = ss(0.017, 0.004, side + 0.008 * (c.fine - 0.5)) * (d[..., 1] < 0) * ss(-ln, 0, d[..., 1])
            rgb = mix(rgb, "RUST", m * 0.75)
        rgb = mix(rgb, "TAR", (np.linalg.norm(d, axis=-1) < 0.009).astype(float))
    return rgb


def wood(c, tone="grey", photo=None, size=1.1, paint=None, peel=0.4, nails=(), shade=0.0, wear=1.0, end=None, **_):
    name = photo or WOOD_PHOTOS[c.seed % len(WOOD_PHOTOS)]
    own = np.random.default_rng(c.seed).normal(0, 0.055)      # each board its own tone
    big = c.n(0.45, 11)
    if c.ch.grain == "end":
        cu, cv = c.w * 0.4, c.h * 1.3
        rings = np.sin(np.hypot(c.u - cu, c.v - cv) * 260 + 5 * big) * 0.5 + 0.5
        t = 0.40 + 0.16 * rings + 0.2 * (c.fine - 0.5) + own
    else:
        t = 0.44 + own + 0.155 * c.photo(name, size) + 0.34 * (big - 0.5) + 0.10 * (c.fine - 0.5)
    t = t + shade
    rgb = ramp(t, WOODS[tone].split())
    worn = ss(0.020, 0.0, c.edge + 0.02 * (c.n(0.05, 3) - 0.35)) * wear
    if paint:
        light, dark = paint
        skin = ramp(0.45 + 0.5 * (big - 0.5) + 0.09 * c.photo(name, size) + 0.1 * (c.fine - 0.5), [dark, light, light])
        lost = c.photo("wood_peeling_paint_weathered", 1.2, "rb")
        hold = lost * 0.75 + 0.5 * c.n(0.25, 21) - 0.12 + 0.35 * worn + 0.3 * ss(0.5, 0.0, c.P[..., 1])
        on = (hold < 1.02 - peel).astype(float)
        rgb = mix(rgb, skin, on)
        lip = np.clip(on - np.roll(on, 1, 0), 0, 1)
        rgb = mix(rgb, "TAR", lip * 0.45)
    else:
        rgb = mix(rgb, WOODS[tone].split()[-1], worn * 0.55)
    return nails_on(c, rgb, nails)


def boards(c, tones=("grey",), width=0.15, rails=(0.3, 1.9), paint=None, peel=0.5, **k):
    """A plank wall painted as one picture: every board its own cut of wood, black gaps between, nails at the rails."""
    r = np.random.default_rng(c.seed)
    x, cuts = 0.0, []
    while x < c.w:
        w = width * r.uniform(0.62, 1.3)
        cuts.append((x, min(x + w, c.w)))
        x += w
    rgb = np.zeros(c.u.shape + (3,))
    for i, (a, b) in enumerate(cuts):
        lean = r.normal(0, 0.005)
        g = 0.0022 + abs(r.normal(0, 0.003))
        uu = c.u + lean * (c.v / c.h - 0.5) * 2
        m = (uu >= a) & (uu < b)
        if not m.any():
            continue
        name = WOOD_PHOTOS[r.integers(len(WOOD_PHOTOS))]
        ph = PH.get(name, "l", 1.1, c.dens)
        ou, ov = r.integers(0, 4096, 2)
        k2 = c.dens * SS
        t = 0.42 + r.normal(0, 0.085) + 0.155 * ph[((c.v[m] * k2).astype(int) + ov) % ph.shape[0], ((uu[m] * k2).astype(int) + ou) % ph.shape[1]]
        t = t + 0.32 * (n3(c.P[m], 0.45, 11) - 0.5) + 0.1 * (c.fine[m] - 0.5)
        tone = WOODS[tones[r.integers(len(tones))]].split()
        q = ramp(t, tone)
        if paint and r.random() < 0.8:
            lost = PH.get("wood_peeling_paint_weathered", "rb", 1.2, c.dens)[((c.v[m] * k2).astype(int) + ov) % int(1.2 * k2), ((uu[m] * k2).astype(int) + ou) % int(1.2 * k2)]
            on = (lost * 0.75 + 0.5 * n3(c.P[m], 0.25, 21) - 0.12 < 1.02 - peel)
            q[on] = ramp(t + 0.05, [paint[1], paint[0], paint[0]])[on]
        e = np.minimum(uu[m] - a, b - uu[m])
        q = np.where((e < g)[:, None], PAL["COAL"], q)
        q = np.where(((e >= g) & (e < g + 0.007) & (c.fine[m] > 0.35))[:, None], q * 0.72, q)
        rgb[m] = q
    pts = [(a + b) / 2 + s * (b - a) * 0.25 for a, b in cuts for s in (-1, 1)]
    for rv in rails:
        for u in pts:
            u, v = u + r.normal(0, 0.006), c.h - rv + r.normal(0, 0.012)
            d = np.hypot(c.u - u, c.v - v)
            rgb = mix(rgb, "RUST", ss(0.012, 0.003, np.abs(c.u - u)) * (c.v > v) * ss(v + r.uniform(0.04, 0.2), v, c.v) * 0.6)
            rgb = mix(rgb, "TAR", (d < 0.008).astype(float))
    return rgb


def rust(c, k=0.0):
    t = 0.46 + 0.15 * c.photo("rusty_metal_05", 1.0) + 0.45 * (c.n(0.22, 31) - 0.5) + 0.14 * (c.fine - 0.5) + k
    return ramp(t, RUSTS.split())


def metal(c, paint=None, amount=0.45, tone=0.0, chips=1.0, photo="rusty_metal_04", **_):
    """paint = (light, dark) palette names, or None for bare rusty steel. amount: how much rust shows, 0..1."""
    r = rust(c, tone)
    if paint is None:
        return mix(r, "LEAD_GREY", ss(0.012, 0.0, c.edge) * (c.fine > 0.45) * 0.5 * chips)
    light, dark = paint
    big = c.n(0.35, 41)
    skin = ramp(0.5 + 0.55 * (big - 0.5) + 0.07 * c.photo("rusty_metal_sheet", 1.3) + 0.14 * (c.fine - 0.5) + tone, [dark, light, light])
    hold = 0.62 * c.photo(photo, 1.1, "rb") + 0.62 * c.n(0.3, 43, 3) - 0.12
    hold = hold + chips * 0.42 * ss(0.022, 0.0, c.edge) + 0.22 * ss(0.35, 0.0, c.P[..., 1])
    on = (hold < 1.0 - amount * 0.8).astype(float)
    down = np.abs(c.N[..., 1]).mean() < 0.5
    if down:                                                   # rust runs down from every bare spot
        bare, run = 1 - on, np.zeros_like(on)
        keep = np.exp(-1.0 / (0.05 * c.dens * SS)) * (0.9 + 0.1 * c.n((0.02, 9.0, 0.02), 47))
        for y in range(1, bare.shape[0]):
            run[y] = np.maximum(run[y - 1], bare[y - 1]) * keep[y]
        skin = mix(skin, "RUST", run * 0.5)
    rgb = mix(r, skin, on)
    rim = np.clip(on - np.roll(on, 1, 0), 0, 1)
    return mix(rgb, "GUARD_BOOTS", rim * 0.55)


def stuff(c, names="TAR SOOT CINDER", k=0.5, big=0.5, grit=0.22, cell=0.12, bias=0.5, rim=0.35, **_):
    """Anything plain (rubber, cloth, plastic, cardboard): blotches in two sizes and grit, pale rubbed edges."""
    names = names.split()
    t = bias + big * (c.n(cell, 51, 2, True) - 0.5) + k * 0.4 * (c.n(cell * 0.25, 52, 1, True) - 0.5) + grit * (c.fine - 0.5)
    return mix(ramp(t, names), names[-1], ss(0.012, 0, c.edge) * rim)


GETINAX = "FLOORBOARDS WALLPAPER_DARK VARNISH_LIGHT"            # the board of the work view (scripts/bench_art.gd), dusty brown, never green


def getinax(w, h, own, thick=0.0035):
    """Decal: a gutted circuit board from above, w x h metres. Tarnished tracks along the grid, the pale print where chips sat, a
    scorched patch, dull solder. thick = a track: no thinner than a pixel of the picture it lands on."""
    def f(c, rgb):
        if c.face != "+y":
            return mix(rgb, "MUD", 0.5)
        r = np.random.default_rng(own)
        rgb = mix(rgb, "MUD", ss(0.55, 0.8, c.n(0.07, 53, 2, True)) * 0.55)
        lines = []
        for _ in range(15):                                    # along the board, one step aside, on
            u, v, d = r.uniform(0.02, w * 0.7), r.uniform(0.02, h - 0.02), r.uniform(0.04, 0.10)
            lines.append([(u, v), (u + d, v), (u + d, v + r.choice([-1, 1]) * r.uniform(0.02, 0.05))])
        rgb = mix(rgb, "RUST_BRIGHT", c.strokes(lines, thick) * 0.6)
        for u, v, a, b in ((0.10, 0.20, 0.30, 0.42), (0.55, 0.12, 0.80, 0.36), (0.42, 0.60, 0.72, 0.86)):
            box = [(u * w, v * h), (a * w, v * h), (a * w, b * h), (u * w, b * h), (u * w, v * h)]
            rgb = mix(rgb, "WALLPAPER", c.strokes([box], thick * 0.8) * 0.75)
        burnt = np.hypot(c.u - 0.24 * w, (c.v - 0.70 * h) * 1.3)
        rgb = mix(rgb, "SOOT", ss(0.034, 0.012, burnt + 0.02 * (c.n(0.03, 54, 2, True) - 0.5)) * 0.85)
        for a, b in zip(r.uniform(0.02, w - 0.01, 24), r.uniform(0.02, h - 0.01, 24)):
            rgb = mix(rgb, "CONCRETE", c.disc(a, b, thick * 0.85))
        for a, b in ((0.012, 0.012), (w - 0.012, h - 0.012), (0.012, h - 0.012)):
            rgb = mix(rgb, "TAR", c.disc(a, b, 0.0045))
        return rgb
    return f


def cloth(c, names="MUD WOOD_DARK WOOD DIRT STRAW", weave=0.06, **_):
    """Sacking and rags: a coarse weave, folds, damp patches."""
    w = np.sin(c.u * c.dens * np.pi * 0.97) * np.sin(c.v * c.dens * np.pi * 0.97)
    folds = c.n((0.16, 0.05, 0.16), 61, 2, True)
    t = 0.5 + weave * w + 0.5 * (folds - 0.5) + 0.35 * (c.n(0.3, 62) - 0.5) + 0.16 * (c.fine - 0.5)
    return ramp(t, names.split())


def paper(c, names="WALLPAPER_DARK WALLPAPER WALLPAPER_LIGHT PAPER", folds=2, **_):
    t = 0.72 + 0.35 * (c.n(0.12, 71, 3, True) - 0.5) + 0.1 * (c.fine - 0.5)
    t = t - 0.45 * ss(0.025, 0.0, c.edge + 0.02 * (c.n(0.03, 72, 2, True) - 0.5))
    stain = c.n(0.1, 73, 2, True)
    t = t - 0.25 * np.exp(-((stain - 0.66) / 0.02) ** 2) - 0.12 * (stain > 0.66)
    for i in range(folds):
        x = c.r.uniform(0.2, 0.8)
        d = (c.u - x * c.w) if i % 2 == 0 else (c.v - x * c.h)
        t = t - 0.16 * (np.abs(d) < c.px * 1.2) + 0.08 * (np.abs(d - c.px * 2) < c.px)
    return ramp(t, names.split())


def concrete(c, **_):
    t = 0.45 + 0.13 * c.photo("damaged_concrete_floor", 1.4) + 0.5 * (c.n(0.2, 81) - 0.5) + 0.12 * (c.fine - 0.5)
    return mix(ramp(t, "TAR CONCRETE_DARK SILICATE_DARK CONCRETE CONCRETE_LIGHT".split()), "CONCRETE_LIGHT", ss(0.015, 0, c.edge) * 0.3)


def brick(c, **_):
    own = np.random.default_rng(c.seed).normal(0, 0.12)
    t = 0.5 + own + 0.1 * c.photo("painted_brick", 1.0) + 0.45 * (c.n(0.08, 82, 2, True) - 0.5) + 0.2 * (c.fine - 0.5)
    rgb = ramp(t, "BRICK_SOOT BRICK_DARK OXIDE_RED BRICK_RED BRICK_LIGHT".split())
    lime = ss(0.58, 0.72, c.n(0.07, 83, 2, True))               # old mortar still stuck on
    return mix(rgb, ramp(c.fine, ["MORTAR_GREY", "SILICATE"]), lime * 0.9)


def lagging(c, tin=False, torn=0.3, **_):
    """Pipe lagging: whitewashed bandage wound round mineral wool, torn open in places down to the wool and the rust."""
    turns = (c.v + c.u * 0.22) / 0.13
    wind = turns - np.floor(turns)
    rnd = _hash(np.floor(turns), np.zeros_like(turns), np.zeros_like(turns), c.seed % 997)
    big = c.n(0.5, 91)
    t = 0.55 + 0.2 * (rnd - 0.5) + 0.5 * (big - 0.5) + 0.05 * c.photo("worn_plaster_wall", 1.4, along=False) + 0.12 * (c.fine - 0.5)
    t = t + 0.18 * (wind > 0.88) - 0.35 * (wind < 0.09)
    rgb = ramp(t, "CINDER SILICATE_DARK WHITEWASH_DARK PLASTER WHITEWASH_LIGHT".split())
    under = c.N[..., 1]                                        # dirt lies on top, water drips from below
    rgb = mix(rgb, "CINDER", ss(0.2, 0.9, under) * 0.55)
    rgb = mix(rgb, "WOOD", ss(0.55, 0.75, c.n(0.4, 92, 3)) * 0.55)
    hole = 0.65 * c.n((0.22, 0.12, 0.22), 93, 3) + 0.35 * c.n(0.8, 94) + 0.14 * (wind < 0.2)
    lim = 0.80 - torn * 0.5
    wool = (hole > lim).astype(float)
    fluff = ramp(0.45 + 0.7 * (c.n(0.035, 95) - 0.5) + 0.5 * (c.fine - 0.5), "SOOT WOOL_DARK WOOL_DARK WOOL STRAW".split())
    rgb = mix(rgb, fluff, wool)
    rgb = mix(rgb, "TAR", np.clip(wool - np.roll(wool, 2, 0), 0, 1) * 0.8)
    deep = (hole > lim + 0.09).astype(float)
    return mix(rgb, rust(c, -0.08), deep)


def grime(c, rgb, dirt=1.0, dust=1.0, damp=1.0, place=True):
    """The dirt every prop shares, laid out over the cellar and not over the prop. place=False: for props modelled round
    their own origin (#801): y is the height above their floor, and the cellar's stairs, wet corridor and stove are off."""
    P, N = c.P, c.N
    x, y, z = P[..., 0], P[..., 1], P[..., 2]
    h = np.where((x > 7.3) & (z > 4.4), y - 1.4, y) if place else y
    mid = n3(P, 0.28, 101, 3)
    north = ss(-3.5, -9.5, z) * (x > 3.7) if place else 0.0     # the corridor gets wetter toward the flooded end
    foot = ss(0.30 + 0.5 * north, 0.0, h - 0.35 * (mid - 0.45)) * damp
    rgb = rgb * (1 - 0.52 * foot[..., None] * dirt)
    rgb = mix(rgb, "MUD", ss(0.12, 0.0, h - 0.12 * (mid - 0.4)) * 0.6 * dirt * damp)
    tide = np.exp(-((h - 0.35 * (mid - 0.45) - 0.31 - 0.5 * north) / 0.012) ** 2)
    rgb = mix(rgb, "WHITEWASH_DARK", tide * ss(0.45, 0.6, n3(P, 0.12, 102)) * 0.35 * dirt * damp)
    mould = ss(0.60, 0.74, n3(P, 0.09, 103, 3)) * np.clip(foot + 0.5 * north, 0, 1)
    rgb = mix(rgb, "TAR", mould * 0.6 * dirt)
    blot = ss(0.58, 0.8, n3(P, 0.6, 104, 3))
    rgb = rgb * (1 - 0.28 * blot[..., None] * dirt)
    top = ss(0.55, 0.9, N[..., 1])
    rgb = mix(rgb, "MORTAR_GREY", top * ss(0.42, 0.7, n3(P, 0.16, 105, 3)) * 0.5 * dust)
    if place:
        fire = ss(1.5, 0.1, np.linalg.norm(P - A(-2.75, 1.3, 1.2), axis=-1))
        rgb = mix(rgb, "SOOT", fire * (0.35 + 0.5 * mid) * 0.75)
    a = np.clip(c.ao * 1.25 - 0.10, 0, 1)
    rgb = rgb * (1 - 0.62 * a[..., None])
    return mix(rgb, "TAR", a * ss(0.4, 0.7, mid) * 0.35)


MATS = dict(wood=wood, boards=boards, metal=metal, stuff=stuff, cloth=cloth, paper=paper, concrete=concrete, brick=brick, lagging=lagging)


# ---------------------------------------------------------------- bake: pack, paint, cut to the palette

def pack(sizes, width):
    """Shelves, tallest first. Returns places and the height used."""
    order = sorted(range(len(sizes)), key=lambda i: (-sizes[i][1], -sizes[i][0]))
    at, shelves, y = [None] * len(sizes), [], 0
    for i in order:
        w, h = sizes[i][0] + 2, sizes[i][1] + 2
        for s in shelves:
            if s[1] + w <= width and h <= s[2]:
                at[i] = (s[1] + 1, s[0] + 1)
                s[1] += w
                break
        else:
            at[i] = (1, y + 1)
            shelves.append([y, w, h])
            y += h
    return at, y


NOT_USED = "FIRE CORD_ORANGE WARNING_RED GOOD_GREEN BRASS TORCH_BULB FLASHLIGHT SODIUM_LAMP MERCURY_LAMP DAYLIGHT_COLD GUARD_LENS".split()


def to_palette(rgb, dither=0.010):
    names = [n for n in PAL if n not in NOT_USED and not n.startswith(("EYE_", "GUARD_SKIN", "GUARD_NOSE", "GUARD_GOLD"))]
    cols = np.array([PAL[n] for n in names])
    lab = oklab(np.clip(rgb, 0, 1)).astype(np.float32)
    H, W = lab.shape[:2]
    b = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) / 15 - 0.5
    lab[..., 0] += np.tile(b, (H // 4 + 1, W // 4 + 1))[:H, :W].astype(np.float32) * 2 * dither
    cl = oklab(cols).astype(np.float32)
    best, pick = np.full((H, W), 9, np.float32), np.zeros((H, W), int)
    for i, q in enumerate(cl):
        d = (lab[..., 0] - q[0]) ** 2 + 2 * (lab[..., 1] - q[1]) ** 2 + 2 * (lab[..., 2] - q[2]) ** 2
        m = d < best
        best[m], pick[m] = d[m], i
    return (cols[pick] * 255 + 0.5).astype(np.uint8)


def _boxes(al):
    C, B, S = np.array([s[0] for s in al]), np.array([s[1] for s in al]), np.array([s[2] for s in al])
    return C, B, S, (np.abs(B) @ S[..., None])[..., 0]


def bake(props, rooms, photos, width, lift=1.0, place=True):
    """Paints every face. rooms = the building's boxes (for the dark corners). Returns picture (RGBA) and meshes.
    place=False: every piece stands alone round its own origin, so only its own parts darken it and grime() has no places."""
    global PH
    PH = Photos(photos)
    everything = _boxes(props.solids + rooms) if place else None
    own = {} if place else {p: _boxes([s for s in props.solids if s[3] == p] + rooms) for p in {s[3] for s in props.solids}}
    tiles, turned = [], []
    for ch in props.charts:
        c = Ctx(ch, everything if place else own[ch.part["piece"]])
        o = dict(c.o)
        decal, dirt, dust, damp, gain = o.pop("decal", None), o.pop("dirt", 1.0), o.pop("dust", 1.0), o.pop("damp", 1.0), o.pop("gain", 1.0)
        rgb = MATS[ch.part["mat"]](c, **o)
        alpha = None
        if decal:
            q = decal(c, rgb)
            rgb, alpha = q if isinstance(q, tuple) else (q, None)
        rgb = np.clip(grime(c, rgb, dirt, dust, damp, place) * lift * gain, 0, 1)
        sm = resize(rgb, c.pw, c.ph, Image.BOX)
        l = lum(sm)
        if min(c.pw, c.ph) > 3:
            sm = np.clip(sm * (1 + 0.5 * (l - blur(l, 1)) / np.maximum(l, 0.1))[..., None], 0, 1)
        al = np.ones(sm.shape[:2]) if alpha is None else resize(alpha, c.pw, c.ph, Image.BOX)
        t = np.dstack([sm, al])
        rot = c.ph > c.pw
        turned.append(rot)
        tiles.append(np.rot90(t) if rot else t)               # lying down packs tighter
    sizes = [(t.shape[1], t.shape[0]) for t in tiles]
    at, high = pack(sizes, width)
    H = int(np.ceil(high / 64) * 64)
    out = np.zeros((H, width, 4))
    out[..., :3] = PAL["MUD"]
    out[..., 3] = 1
    for t, (x, y) in zip(tiles, at):
        out[y - 1:y + t.shape[0] + 1, x - 1:x + t.shape[1] + 1] = np.pad(t, ((1, 1), (1, 1), (0, 0)), "edge")
    rgb = to_palette(out[..., :3])
    img = np.dstack([rgb, np.where(out[..., 3] > 0.5, 255, 0).astype(np.uint8)])
    meshes = {}
    for ch, (w, h), (x, y), rot in zip(props.charts, sizes, at, turned):
        m = meshes.setdefault((ch.part["piece"], ch.part["layer"]), [])
        def uv(fu, fv):
            fu, fv = np.clip(fu, 0.001, 0.999), np.clip(fv, 0.001, 0.999)
            a, b = (fv, 1 - fu) if rot else (fu, fv)          # rot90: the right edge goes on top
            return ((x + a * w) / width, (y + b * h) / H)
        def tri(a, b, d):
            (p, n, _), (q, _, _), (s, _, _) = a, b, d
            g = np.cross(q - p, s - p)
            if np.linalg.norm(g) < 1e-10:
                return
            m.extend((a, b, d) if g @ n < 0 else (a, d, b))    # Godot: clockwise is the front
        if ch.disc:
            q, n = ch.disc, ch.nrm[0, 0]
            f = lambda d: uv(0.5 + (d @ q["x"]) / (2 * q["r"]), 0.5 - (d @ q["y"]) / (2 * q["r"]))
            mid = (q["c"], n, f(A(0, 0, 0)))
            k = len(q["ring"])
            for i in range(k):
                a, b = q["ring"][i], q["ring"][(i + 1) % k]
                tri(mid, (q["c"] + a, n, f(a)), (q["c"] + b, n, f(b)))
        else:
            R, K = ch.pts.shape[:2]
            v = [[(ch.pts[i, k], ch.nrm[i, k], uv(ch.us[k] / ch.us[-1], ch.vs[i] / ch.vs[-1])) for k in range(K)] for i in range(R)]
            for i in range(R - 1):
                for k in range(K - 1):
                    tri(v[i][k], v[i][k + 1], v[i + 1][k + 1])
                    tri(v[i][k], v[i + 1][k + 1], v[i + 1][k])
    return img, meshes, high
