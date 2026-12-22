"""Puts the farm's real buildings (#856) together from data/pgr/buildings.json: walls with their openings, roofs, everything inside, and the list of what stops the player.
Building frame: +x along it, +y up, z = 0 at its south face and negative to the north (the accepted sample's frame, so cowshed A runs straight on from it).
"""
import numpy as np
from cellar_props_kit import A, n3, turn, unit

I3 = np.eye(3)


class Out:
    """Everything of one building that shares a material and a stretch of the building goes into one mesh."""

    def __init__(self, seed, chunk=15.0):
        self.m, self.solids, self.r, self.chunk, self.seed = {}, [], np.random.default_rng(seed), chunk, seed

    def add(self, mat, P, N, T, shade):
        k = (mat, int(np.floor(P[:, 0].mean() / self.chunk + 0.5)))
        self.m.setdefault(k, []).append(np.hstack([P, N, T, np.broadcast_to(np.asarray(shade, float), (len(P),))[:, None]]))

    def quad(self, mat, tl, tr, br, bl, uv, shade=1.0):
        """Four corners clockwise seen from the front."""
        P = np.array([tl, tr, br, bl], float)
        n = unit(np.cross(P[3] - P[0], P[1] - P[0]))
        i = [0, 1, 2, 0, 2, 3]
        self.add(mat, P[i], np.broadcast_to(n, (6, 3)), np.array(uv, float)[i], shade)

    def box(self, name, x0, x1, y0, y1, z0, z1, ry=0.0, rx=0.0, rz=0.0, out=False):
        self.solids.append(dict(n=name, c=[round((a + b) / 2, 3) for a, b in ((x0, x1), (y0, y1), (z0, z1))], s=[round(abs(b - a), 3) for a, b in ((x0, x1), (y0, y1), (z0, z1))],
                                r=[rx, ry, rz], out=out))

    def hull(self, name, pts, out=False):
        self.solids.append(dict(n=name, hull=[[round(float(v), 3) for v in p] for p in pts], out=out))


class Parts:
    """The baked pieces (bake_pgr_farm.py keeps them in data/pgr/farm_<set>.*)."""

    def __init__(self, sets):
        self.p = {}
        for name, meshes in sets.items():
            for (piece, layer), v in meshes.items():
                a = np.array([np.concatenate([p, n, t]) for p, n, t in v])
                self.p.setdefault(piece, []).append((name + ("" if layer == "solid" else "_cut"), a))

    def versions(self, kind):
        return sorted(k for k in self.p if k.rsplit("_", 1)[0] == kind)

    def put(self, out, name, at, rot=(0, 0, 0), size=1.0, shade=1.0, bend=None):
        """name: a piece, or a kind (then a version is drawn). rot: degrees or a matrix. bend(P) moves the finished points (a sagging roof)."""
        if name not in self.p:
            v = self.versions(name)
            name = v[out.r.integers(len(v))]
        B = rot if isinstance(rot, np.ndarray) else turn(*rot)
        s = np.broadcast_to(np.asarray(size, float), (3,))
        for mat, a in self.p[name]:
            P = (a[:, :3] * s) @ B.T + A(*at)
            N = (a[:, 3:6] / s) @ B.T
            N = N / np.maximum(np.linalg.norm(N, axis=1), 1e-9)[:, None]
            if bend is not None:
                P = bend(P)
            out.add(mat, P, N, a[:, 6:8], np.clip(shade * (0.86 + 0.28 * n3(P, 2.3, out.seed, 2)), 0.25, 1.0) if np.isscalar(shade) else shade)


# ================================================================ pictures of long walls, cut into strips

class Skin:
    """Which stretch of which wall lies where: rows of one height in sheets of 512 px. sheets[i] = [(wall, u0, row)]"""

    def __init__(self, stem, ppm, high, walls):
        """walls = {name: [(u0, u1), ...]} in metres; high = metres one row shows."""
        self.stem, self.ppm, self.high, self.w = stem, ppm, high, 512.0 / ppm
        self.px = int(round(high * ppm))
        rows = 512 // self.px
        self.strips, self.walls = [], walls
        for k, parts in walls.items():
            for u0, u1 in parts:
                self.strips += [(k, u0 + i * self.w) for i in range(int(np.ceil((u1 - u0) / self.w - 0.02)))]
        self.where = {s: (i // rows, i % rows) for i, s in enumerate(self.strips)}
        self.count = (len(self.strips) + rows - 1) // rows

    def cuts(self, wall):
        return [u for k, u in self.strips if k == wall]

    def uv(self, wall, mid):
        u0 = max((u for u in self.cuts(wall) if u <= mid + 1e-6), default=self.cuts(wall)[0])
        sheet, row = self.where[wall, u0]
        return "%s_%d" % (self.stem, sheet), lambda u, y: (min(max((u - u0) / self.w, 0.0005), 0.9995), (row * self.px + min(max(1 - y / self.high, 0.002), 0.998) * self.px) / 512.0)


class Side:
    """One wall of a building: u runs left to right seen from outside; at(u, y, d) = the point d metres behind its outer face."""

    def __init__(self, name, L, D, t):
        self.name = name
        self.half = (L if name in "SN" else D) / 2
        self.at = {"S": lambda u, y, d: A(u, y, -d), "N": lambda u, y, d: A(-u, y, -D + d), "E": lambda u, y, d: A(L / 2 - d, y, -D / 2 - u), "W": lambda u, y, d: A(-L / 2 + d, y, -D / 2 + u)}[name]
        self.B = turn(0, {"S": 0, "N": 180, "E": 90, "W": -90}[name], 0)      # a piece whose front looks at +z, turned to look out of this wall
        self.t = t


def tops(w, side, wall, step=0.27):
    """The upper edge of a wall as [(u0, u1, height)]: whole, or fallen down course by course."""
    if "top" not in w:
        return [(-side.half, side.half, wall)]
    us, hs = zip(*w["top"])
    r, out, u = np.random.default_rng(ord(side.name)), [], -side.half
    while u < side.half - 1e-6:
        b = min(u + step, side.half)
        if side.half - b < 0.1:
            b = side.half
        h = np.interp((u + b) / 2, us, hs)
        if h < wall - 0.01:
            h = min(np.floor((h + r.uniform(-0.12, 0.12)) / 0.1) * 0.1, wall)
        if out and abs(out[-1][2] - h) < 1e-6:
            out[-1] = (out[-1][0], b, h)
        else:
            out.append((u, b, float(h)))
        u = b
    return out


def wall(out, P, side, top, holes, skin_out, skin_in, plinth=0.36, lead=0.05, skip=()):
    """Outer and inner face, broken top edge, colliders. holes = [(u0, u1, y0, y1)]; skip = [(u0, u1)] of the outer face that is already there (the sample)."""
    t, s = side.t, side
    us = {-s.half, s.half} | {h[0] for h in holes} | {h[1] for h in holes} | {q[0] for q in top} | {q for a in skip for q in a}
    us |= set(u for u in skin_out.cuts(s.name) if -s.half < u < s.half)
    inner = set(-v for v in skin_in.cuts(s.name)) if skin_in else set()
    us = sorted(us | {v for v in inner if -s.half < v < s.half} | {-s.half + t, s.half - t})
    for a, b in zip(us, us[1:]):
        if b - a < 1e-5:
            continue
        mid = (a + b) / 2
        h = next(q[2] for q in top if q[0] - 1e-6 <= mid <= q[1] + 1e-6)
        solid, y = [], 0.0
        for q in sorted((q for q in holes if q[0] < mid < q[1]), key=lambda q: q[2]):
            if q[2] >= h:
                break
            if q[2] > y:
                solid.append((y, q[2]))
            y = q[3]
        if y < h:
            solid.append((y, h))
        for y0, y1 in solid:
            if not any(q[0] < mid < q[1] for q in skip):
                m, uv = skin_out.uv(s.name, mid)
                lo = y0
                if y0 == 0.0 and lead:
                    out.quad(m, s.at(a, plinth - 0.03, -lead), s.at(b, plinth - 0.03, -lead), s.at(b, 0, -lead), s.at(a, 0, -lead), [uv(a, plinth - 0.03), uv(b, plinth - 0.03), uv(b, 0), uv(a, 0)])
                    out.quad(m, s.at(a, plinth, 0), s.at(b, plinth, 0), s.at(b, plinth - 0.03, -lead), s.at(a, plinth - 0.03, -lead), [uv(a, plinth), uv(b, plinth), uv(b, plinth - 0.03), uv(a, plinth - 0.03)])
                    lo = plinth
                out.quad(m, s.at(a, y1, 0), s.at(b, y1, 0), s.at(b, lo, 0), s.at(a, lo, 0), [uv(a, y1), uv(b, y1), uv(b, lo), uv(a, lo)])
            if skin_in and abs(mid) < s.half - t:
                m, uv = skin_in.uv(s.name, -mid)
                out.quad(m, s.at(b, y1, t), s.at(a, y1, t), s.at(a, y0, t), s.at(b, y0, t), [uv(-b, y1), uv(-a, y1), uv(-a, y0), uv(-b, y0)])
    for (a, b, h), nxt in zip(top, top[1:] + [None]):                          # torn edges where it fell
        if len(top) > 1 and h < 9:
            open_ = [q for q in holes if q[3] >= h and q[2] < h]
            u = a
            while u < b - 1e-6:
                v = min(u + 0.55, b)
                if not any(q[0] < (u + v) / 2 < q[1] for q in open_):
                    P.put(out, "edge", s.at((u + v) / 2, h, 0), s.B, ((v - u) / 0.55, 1, t / 0.38))
                u = v
        if nxt and abs(nxt[2] - h) > 1e-6:
            hi, lo = max(h, nxt[2]), min(h, nxt[2])
            B = s.B if nxt[2] < h else s.B @ turn(0, 180, 0)                     # the taller side looks at the gap
            P.put(out, "torn", s.at(b, lo, 0 if nxt[2] < h else t), B @ turn(0, 0, 0), (1, hi - lo, t / 0.38))


def wall_solids(out, side, top, holes, skip=()):
    """Boxes: the whole wall except doors (windows stay shut to a body)."""
    s, doors = side, [h for h in holes if h[2] <= 0.01]
    us = sorted({q[0] for q in top} | {s.half} | {d[0] for d in doors} | {d[1] for d in doors} | {q for a in skip for q in a})
    merged = []
    for a, b in zip(us, us[1:]):
        mid = (a + b) / 2
        if b - a < 1e-5 or any(q[0] < mid < q[1] for q in skip):
            continue
        h = next(q[2] for q in top if q[0] - 1e-6 <= mid <= q[1] + 1e-6)
        y0 = max([d[3] for d in doors if d[0] < mid < d[1]], default=0.0)
        if y0 >= h:
            continue
        if merged and abs(merged[-1][1] - a) < 1e-6 and merged[-1][2] == y0 and abs(merged[-1][3] - h) < 0.16 and (b - merged[-1][0]) < 60:
            merged[-1] = (merged[-1][0], b, y0, max(h, merged[-1][3]))
        else:
            merged.append((a, b, y0, h))
    for a, b, y0, h in merged:
        p, q = s.at(a, y0, 0), s.at(b, h, s.t)
        out.box("Wall" + s.name, *sorted((p[0], q[0])), y0, h, *sorted((p[2], q[2])))


# ================================================================ the cowsheds

def slope(shed):
    """Underside of the roof sheets: height at z, 0 = the south face; symmetrical about the ridge."""
    D, o = shed["deep"], shed["over"]
    k = (shed["ridge"] - shed["wall"] + 0.02) / (D / 2)
    return k, lambda z: shed["wall"] - 0.02 + k * (np.minimum(-z, z + D))


def sagging(cfg, shed):
    D = shed["deep"]
    q = cfg["roof"].get("sag", [])

    def f(P):
        P = P.copy()
        mid = np.clip(1 - np.abs(P[:, 2] + D / 2) / (D / 2), 0, 1)
        dy = 0.02 * np.sin(P[:, 0] * 1.9 + 0.5) + 0.02 * np.sin(P[:, 0] * 0.7 + P[:, 2])
        for x, w, d in q:
            dy = dy - d * np.exp(-((P[:, 0] - x) / w) ** 2) * (0.35 + 0.65 * mid)
        P[:, 1] += dy * np.clip((P[:, 1] - 2.2) / 0.8, 0, 1)
        return P
    return f


def gone_sheets(cfg, shed, n):
    """{(side, row, column)} of sheets that are not there any more."""
    L = shed["len"]
    out = {tuple(m) for m in cfg["roof"]["missing"]}
    for side, x0, x1, row in cfg["roof"].get("holes", []):
        for i in range(n):
            x = -L / 2 - 0.3 + (i + 0.5) * shed["step"]
            out |= {(side, k, i) for k in range(row, 4) if x0 < x < x1}
    return out


def roof(out, P, cfg, shed, name):
    L, D, ov, (sw, sl), step, row = shed["len"], shed["deep"], shed["over"], shed["sheet"], shed["step"], shed["row"]
    k, y = slope(shed)
    ang = np.degrees(np.arctan(k))
    n = int(round((L + 0.6) / step))
    bend = sagging(cfg, shed)
    gone, slip = gone_sheets(cfg, shed, n), {tuple(s) for s in cfg["roof"].get("slipped", [])}
    r = out.r
    present = lambda side, x: not any(s == side and a < x < b and lo == 0 for s, a, b, lo in cfg["roof"].get("holes", []))
    for side in "SN":
        for i in range(n):
            for j in range(4):
                near = any((side, j + a, i + b) in gone for a, b in ((0, 1), (0, -1), (1, 0), (-1, 0)))
                if (side, j, i) in gone:
                    continue
                x = -L / 2 - 0.3 + i * step + r.normal(0, 0.008)
                s = j * row - ov / np.cos(np.radians(ang)) - (0.30 if (side, j, i) in slip else abs(r.normal(0, 0.02)))
                z = -s * np.cos(np.radians(ang))
                h = shed["wall"] - 0.02 + s * np.sin(np.radians(ang)) + 0.045 + 0.012 * (i % 2) + 0.010 * j + abs(r.normal(0, 0.006))
                yaw = r.normal(0, 0.6) + (5.0 if (side, j, i) in slip else 0)
                shade = 0.95 + r.normal(0, 0.05)
                bad = near and r.random() < 0.45
                v = r.integers(2)
                if side == "S":
                    B, at = turn(0, yaw, 0) @ turn(ang, 0, 0), (x, h, z)
                else:
                    B, at = turn(0, 180 + yaw, 0) @ turn(ang, 0, 0), (x + sw, h, -D - z)
                P.put(out, "topbad_%d" % v if bad else "top", at, B, shade=shade, bend=bend)
                P.put(out, "lowbad_%d" % v if bad else "low", at, B, shade=shade, bend=bend)
    for i in range(int(L / 1.13) + 1):
        x = -L / 2 - 0.1 + i * 1.13
        if ("S", 3, min(int((x + L / 2 + 0.3) / step), n - 1)) in gone or ("N", 3, min(int((x + L / 2 + 0.3) / step), n - 1)) in gone:
            continue
        P.put(out, "ridge", (x, shed["ridge"] + 0.075, -D / 2), (0, r.normal(0, 1), r.normal(0, 0.6)), bend=bend)
    # ---- the timber that carries it: posts by the troughs, ties, rafters, purlins
    a, b = shed["passage"]
    zp = (b + shed["trough"] + 0.12, a - shed["trough"] - 0.12)
    frames = np.linspace(-L / 2 + 0.45, L / 2 - 0.45, int(round(L / shed["bay"])) + 1)
    bay = frames[1] - frames[0]
    slen = D / 2 / np.cos(np.radians(ang))
    rub = cfg["rubble"]
    for i, x in enumerate(frames):
        ok = {s: present(s, x) for s in "SN"}
        both = ok["S"] or ok["N"]
        for z in zp:
            hit = rub["x"][0] < x < rub["x"][1] and rub["z"][0] - 0.5 < z < rub["z"][1] + 0.5
            if hit or (not both and r.random() < 0.35):
                continue
            hp = float(y(np.array(z))) - 0.20 - 0.15
            lean = 0.0 if both else r.normal(0, 2.5)
            P.put(out, "post", (x, 0.15, z), (lean, r.choice([0, 90, 180, 270]), lean * 0.6), (1, hp / 3.46, 1), bend=bend)
            out.box("Post", x - 0.09, x + 0.09, 0.15, 3.0, z - 0.09, z + 0.09)
        for s, sg in (("S", 1), ("N", -1)):
            if ok[s]:
                zm = -D / 2 + sg * D / 4
                P.put(out, "beam", (x + 0.05, float(y(np.array(zm))) - 0.155, zm), turn(0, 90 * sg, 0) @ turn(0, 0, ang), (slen / 4.6, 1.15, 1.2), bend=bend)
            elif name == "b" and r.random() < 0.6:                            # a rafter hangs from the ridge or stands against the wall
                P.put(out, "beam", (x + 0.05, 1.75, -D / 2 + sg * 3.3), turn(0, 90 * sg + r.normal(0, 7), 0) @ turn(0, 0, -r.uniform(30, 40) if r.random() < 0.5 else r.uniform(30, 40)), (0.92, 1.1, 1.1))
        if both:                                                               # the tie, in two lengths
            full = [(-D / 2 + 2.75, "S"), (-D / 2 - 2.75, "N")]
            for z, s in full:
                if ok[s]:
                    P.put(out, "beam", (x - 0.04, shed["wall"] - 0.17, z), (r.normal(0, 0.4), 90, 0), (5.7 / 4.6, 1.2, 1.1), bend=bend)
                    if r.random() < 0.5:
                        P.put(out, "stump", (x + 0.03, 3.55, -D / 2 + (1.05 if s == "S" else -1.05)), turn(0, 90 if s == "S" else -90, 0) @ turn(0, 0, 36), (0.8, 1, 1), bend=bend)
        if i < len(frames) - 1:
            for s, sg in (("S", 1), ("N", -1)):
                xm = x + bay / 2
                for q in (0.35, 1.75, 3.35, 4.95, 5.85):
                    z = -D / 2 + sg * (D / 2 - q)
                    if not (present(s, xm - 1.4) and present(s, xm + 1.4)) and not (name == "b" and r.random() < 0.18 and ok[s]):
                        if ok[s] and r.random() < 0.6:                         # snapped off, its end hanging into the hole
                            P.put(out, "stump", (x + 0.75, float(y(np.array(z))) - 0.16, z), (0, 0, r.uniform(-14, -4)), bend=bend)
                        continue
                    P.put(out, "beam", (xm, float(y(np.array(z))) - 0.028, z), (sg * ang, 0, r.normal(0, 0.15)), (bay / 4.6 + 0.02, 0.62, 1.0), bend=bend)
    for s, sg in (("S", 1), ("N", -1)):                                        # wall plates
        for i in range(10):
            x = -L / 2 + (i + 0.5) * L / 10
            if present(s, x):
                P.put(out, "beam", (x, shed["wall"] - 0.03, -D / 2 + sg * (D / 2 - 0.19)), size=(L / 10 / 4.6, 0.8, 2.0), bend=bend)


def runs(cfg, key):
    """Where cows stood: the rows without the ways through and without what lies on them."""
    (a, b), out = cfg["rows"][key], []
    for q0, q1 in sorted(cfg["cross"][key]):
        out.append([a, q0])
        a = q1
    return out + [[a, b]]


def cowshed(out, P, cfg, shed, name, skin_out, skin_in, floor, skin_room):
    L, D, t, FL = shed["len"], shed["deep"], shed["thick"], 0.15
    r, bend = out.r, sagging(cfg, shed)
    W, H, SY = shed["window"]
    smp = cfg.get("sample")
    for key, w in cfg["walls"].items():
        s = Side(key, L, D, t)
        top = tops(w, s, shed["wall"])
        high = lambda u: next(q[2] for q in top if q[0] - 1e-6 <= u <= q[1] + 1e-6)
        holes = [(u - W / 2, u + W / 2, SY, SY + H) for u, kind, v in w["windows"] if kind not in ("brick", "block")]
        gates = [tuple(g) for g in w.get("gates", [])]
        skip = [tuple(smp)] if smp and key == "S" else []
        extra = [(q[0], q[1], q[2], q[3]) for q in SAMPLE_HOLES] if skip else []
        wall(out, P, s, top, holes + [(a, b, 0.0, h) for a, b, h in gates] + extra, skin_out, skin_in, skip=skip)
        wall_solids(out, s, top, [(a, b, 0.0, h) for a, b, h in gates] + ([SAMPLE_HOLES[-1]] if skip else []), skip)
        for u, kind, v in w["windows"]:
            if kind in ("brick", "block") or high(u) < SY + H:
                continue
            P.put(out, "hole", s.at(u, SY, 0), s.B)
            if kind != "bare":
                P.put(out, "%s_%d" % (kind, v), s.at(u, SY, 0), s.B, shade=0.95)
        for q in extra[:-1]:                                                   # the sample's own windows need the rest of their reveal
            P.put(out, "hole", s.at((q[0] + q[1]) / 2, q[2], 0.0), s.B, ((q[1] - q[0]) / 1.10 * 0.995, (q[3] - q[2]) / 0.62 * 0.99, 1))
        for i, (a, b, h) in enumerate(gates):
            if h < 5:
                P.put(out, "holegate_%d" % (i % 2), s.at((a + b) / 2, 0, 0), s.B, ((b - a) / 2.4, 1, 1))
            P.put(out, "sill_0", s.at((a + b) / 2, 0.0, 0), s.B)
        if key in "WE" and w.get("gable", True):
            for d, flip in ((0.04, 0), (t - 0.04, 180)):
                P.put(out, "gable_%d" % (flip // 180), s.at(0, shed["wall"] - 0.01, d), s.B @ turn(0, flip, 0), bend=bend)
            p = [s.at(u, y, d) for u, y in ((-D / 2, shed["wall"] - 0.05), (D / 2, shed["wall"] - 0.05), (0, shed["ridge"])) for d in (0.0, t)]
            out.hull("Gable" + key, p)
    # ---- the gates in the gables
    W_, E_ = Side("W", L, D, t), Side("E", L, D, t)
    def hang(s, u, right, angle, piece, tilt=0.0, drop=0.0, solid=True):
        """A leaf on the jamb at u; right: it closes to the right. angle = how far it stands open, outwards."""
        B = s.B @ (turn(0, -angle, 0) if right else turn(0, 180 + angle, 0)) @ turn(0, 0, tilt)
        at = s.at(u, FL - 0.03 - drop, 0.12)
        P.put(out, piece, at, B)
        if solid:
            c = at + B @ A(0.6, 1.25, 0)
            e = np.degrees(np.arctan2(-B[2, 0], B[0, 0]))
            out.box("Leaf", c[0] - 0.6, c[0] + 0.6, 0.0, 2.55, c[2] - 0.05, c[2] + 0.05, ry=round(float(e), 2), out=True)
    if name == "a":
        hang(W_, -1.2, True, 4, "leaf_0", 0.6)
        hang(W_, 1.2, False, 68, "leaf_1", -1.0, 0.03)
        hang(E_, -1.2, True, 74, "leaf_2", 2.2, 0.05)
        P.put(out, "leaf_0", E_.at(1.35, 0.07, -0.25), E_.B @ turn(0, -9, 0) @ turn(86, 0, 0) @ turn(0, 0, 0))          # it fell outwards, face down in the mud
    else:
        hang(W_, 1.2, False, 82, "leaf_2", -2.5, 0.06)
        P.put(out, "leaf_1", W_.at(-1.1, 0.07, -0.2), W_.B @ turn(0, 12, 0) @ turn(85, 0, 0))
        S_ = Side("S", L, D, t)
        hang(S_, -5.8, True, 97, "leaf_1", 1.5, 0.03)
    # ---- the floor, one picture; the gutters lie 6 cm lower
    a, b = shed["passage"]
    st = shed["trough"] + shed["stall"]
    zs = [(-t, b + st + shed["gutter"], 0), (b + st + shed["gutter"], b + st, 1), (b + st, a - st, 0), (a - st, a - st - shed["gutter"], 1), (a - st - shed["gutter"], -D + t, 0)]
    x0 = -L / 2 + t
    for i in range(4):
        xa, xb = x0 + i * floor["w"], min(x0 + (i + 1) * floor["w"], L / 2 - t)
        for z1, z0, low in zs:
            uv = lambda x, z: (np.clip((x - xa) / floor["w"], 0.001, 0.999) * floor["u"], np.clip((z + D - t) / (D - 2 * t), 0.001, 0.999) * floor["v"])
            y = FL - 0.06 * low
            m = "%s_%d" % (floor["stem"], i)
            out.quad(m, (xa, y, z0), (xb, y, z0), (xb, y, z1), (xa, y, z1), [uv(xa, z0), uv(xb, z0), uv(xb, z1), uv(xa, z1)], 1.0 if name == "a" else 0.85)
            if low:
                out.quad(m, (xb, FL, z1), (xa, FL, z1), (xa, y, z1), (xb, y, z1), [uv(xb, z1 + 0.05), uv(xa, z1 + 0.05), uv(xa, z1), uv(xb, z1)], 0.6)
                out.quad(m, (xa, FL, z0), (xb, FL, z0), (xb, y, z0), (xa, y, z0), [uv(xa, z0 - 0.05), uv(xb, z0 - 0.05), uv(xb, z0), uv(xa, z0)], 0.6)
    out.box("Floor", -L / 2 + 0.01, L / 2 - 0.01, -0.5, FL, -D + 0.01, -0.01)
    roof(out, P, cfg, shed, name)
    # ---- troughs, tubes, chains
    rub = cfg["rubble"]
    inrub = lambda x, z, g=0.0: rub["x"][0] - g < x < rub["x"][1] + g and rub["z"][0] - g < z < rub["z"][1] + g
    for key, sg, edge in (("S", 1, b), ("N", -1, a)):
        B = I3 if sg < 0 else turn(0, 180, 0)                                  # the high lip (+z of the piece) looks at the passage
        for q0, q1 in runs(cfg, key):
            n = max(int(round((q1 - q0) / 2.2)), 1)
            seg = (q1 - q0) / n
            zt = edge + sg * shed["trough"] / 2
            blocks = []
            for i in range(n):
                x = q0 + (i + 0.5) * seg
                if inrub(x, zt + sg * 0.6, 0.2) and (x - rub["x"][0]) > 0.8:
                    continue
                if name == "b" and r.random() < 0.2:
                    continue
                P.put(out, "trough", (x, FL - 0.02, zt), B @ turn(0, r.normal(0, 0.7), r.normal(0, 0.6)), (seg / 2.2, 1, 1), shade=0.95)
                blocks.append((x - seg / 2, x + seg / 2))
                if r.random() < (0.8 if name == "a" else 0.45):
                    P.put(out, "rail", (x, FL + 1.10, zt + sg * 0.42), (0, 0 if r.random() < 0.5 else 180, r.normal(0, 1.2) + (9 if r.random() < 0.10 else 0)), (seg / 2.2, 1, 1))
                for _ in range(2):
                    if r.random() < (0.42 if name == "a" else 0.15):
                        P.put(out, "chain", (x + r.uniform(-0.9, 0.9), FL + 1.09, zt + sg * 0.42), (0, r.uniform(0, 180), r.normal(0, 2)))
            for p in blocks:
                if out.solids and out.solids[-1]["n"] == "Trough" and abs(out.solids[-1]["c"][0] + out.solids[-1]["s"][0] / 2 - p[0]) < 0.01:
                    c = out.solids.pop()
                    p = (c["c"][0] - c["s"][0] / 2, p[1])
                out.box("Trough", p[0], p[1], 0.1, FL + 0.48, zt - 0.30, zt + 0.30)
            m = int((q1 - q0) / shed["pitch"])
            for i in range(m + 1):
                x = q0 + 0.05 + i * (q1 - q0 - 0.1) / max(m, 1)
                if inrub(x, zt + sg * 1.2, 0.1):
                    continue
                dead = r.random() < cfg["dividers_gone"]
                v = 5 if dead else int(r.choice([0, 0, 0, 1, 1, 2, 2, 3, 4]))
                z0 = edge + sg * (shed["trough"] + 0.06)
                P.put(out, "divider_%d" % v, (x + r.normal(0, 0.03), FL, z0), (0, (0 if sg > 0 else 180) + r.normal(0, 3), 0), shade=1.0)
                if v < 3:
                    out.box("Divider", x - 0.04, x + 0.04, FL, FL + 1.15, *sorted((z0, z0 + sg * 1.7)))
                elif v < 5:
                    out.box("Divider", x - 0.05, x + 0.05, FL, FL + 1.1, *sorted((z0, z0 + sg * 0.25)))
                if v < 2 and r.random() < 0.35:
                    P.put(out, "bowl", (x + 0.03, FL - 0.02, z0 + sg * 0.12), (0, 90 if r.random() < 0.5 else -90, 0), (0.9, 0.95, 0.9))
            for i in range(int((q1 - q0) / 2.6)):
                x, z = r.uniform(q0 + 0.6, q1 - 0.6), edge + sg * r.uniform(1.2, 2.4)
                if not inrub(x, z, 0.5) and name == "a":
                    P.put(out, "heap", (x, FL - 0.005, z), (0, r.uniform(0, 360), 0), (r.uniform(0.7, 1.1), r.uniform(0.25, 0.7), r.uniform(0.7, 1.1)))
    # ---- along the walls: bowls with their pipes, the insulators of the line that is gone, a switch box
    for key in "SN":
        s = Side(key, L, D, t)
        inside = s.B @ turn(0, 180, 0)
        top = tops(cfg["walls"][key], s, shed["wall"])
        for i in range(15):
            u = -20.4 + i * 2.93 + r.normal(0, 0.12)
            x, z = s.at(u, 0, t)[[0, 2]]
            h = next(q[2] for q in top if q[0] - 1e-6 <= u <= q[1] + 1e-6)
            if h > 2.7 and not (smp and key == "S" and 1.5 < u < 4.5) and not any(g[0] - 0.2 < u < g[1] + 0.2 for g in cfg["walls"][key].get("gates", [])):
                P.put(out, "pin_0", s.at(u, 2.62 + r.normal(0, 0.02), t), inside, 1.15)
            if i % 4 == 2 and h > 2 and not inrub(x, z, 0.6) and not (smp and key == "S" and 1.2 < u + 0.7 < 4.8):
                P.put(out, "bowl", s.at(u + 0.7, FL, t), inside)
    if name == "a":
        W2 = Side("W", L, D, t)
        P.put(out, "switch_0", W2.at(1.65, 1.62, t), W2.B @ turn(0, 180, 0), 1.1)
        E2 = Side("E", L, D, t)
        P.put(out, "switch_0", E2.at(-1.7, 1.55, t), E2.B @ turn(0, 180, 0), 1.0)
    # ---- the feed room in the south-west corner
    if "feed_room" in cfg:
        q = cfg["feed_room"]
        rx0, rx1 = q["x"]
        zn = b + 0.20                                                          # its north wall stands back from the passage
        k = (rx1 - rx0) / 4.24
        P.put(out, "wallroom_0", (rx1, FL, zn - 0.12), (0, 180, 0), (k, 1, 1))
        d0, d1 = rx1 - 3.40 * k, rx1 - 2.37 * k
        P.put(out, "wallroom_1", (rx1, FL, -t + 0.02), (0, 90, 0))
        def lined(p, q, v0, holes=()):
            """A face from p to q (x, z; left to right as you look at it), shown with 4 m of the other shed's inner wall from v0 on."""
            p, q = np.array(p), np.array(q)
            n = np.linalg.norm(q - p)
            m, uv = skin_room.uv("N", v0 + n / 2)
            cut = [(0, n, 0.0)] if not holes else [(0, holes[0], 0.0), (holes[0], holes[1], 2.05), (holes[1], n, 0.0)]
            for a, b, lo in cut:
                c, d = p + (q - p) * a / n, p + (q - p) * b / n
                out.quad(m, (c[0], FL + 2.95, c[1]), (d[0], FL + 2.95, d[1]), (d[0], FL + lo, d[1]), (c[0], FL + lo, c[1]), [uv(v0 + a, 2.95), uv(v0 + b, 2.95), uv(v0 + b, lo), uv(v0 + a, lo)])
        lined((rx1, zn - 0.12), (rx0, zn - 0.12), 1.0, (rx1 - d1, rx1 - d0))
        lined((rx0, zn), (rx1 - 0.12, zn), -11.0, (d0 - rx0, d1 - rx0))
        lined((rx1, -t), (rx1, zn - 0.12), 10.2)
        lined((rx1 - 0.12, zn), (rx1 - 0.12, -t), -21.9)
        out.box("RoomNorth", rx0, d0, 0, 3.1, zn - 0.12, zn)
        out.box("RoomNorth", d1, rx1, 0, 3.1, zn - 0.12, zn)
        out.box("RoomOverDoor", d0, d1, FL + 2.05, 3.1, zn - 0.12, zn)
        out.box("RoomEast", rx1 - 0.12, rx1, 0, 3.1, zn, -t)
        P.put(out, "door_0", (d0 + 0.05, FL, zn + 0.02), (0, -98, 0), (1.0, 1, 1))
        out.box("RoomDoor", d0 + 0.0, d0 + 0.07, 0, 2.1, zn + 0.02, zn + 0.98)
        P.put(out, "chest_0", (-20.9, FL, -0.38 - 0.42), (0, 180, 0))
        out.box("Chest", -21.7, -20.1, 0, 0.98, -1.16, -0.44)
        P.put(out, "shelf_0", (rx1 - 0.14, FL, -2.6), (0, -90, 0))
        out.box("Shelf", rx1 - 0.50, rx1 - 0.12, 0, 1.9, -3.4, -1.8)
        for i, (x, z, an) in enumerate(((-21.75, -1.75, 30), (-21.65, -2.35, 200), (-18.45, -0.85, 80), (-21.8, -1.95, 110))):
            P.put(out, "sack_%d" % (i % 3), (x, FL + (0.42 if i == 3 else 0), z), (0, an, 0) if i != 1 else turn(0, an, 0) @ turn(78, 0, 0) if i == 3 else (0, an, 0))
        P.put(out, "churn_0", (-19.0, FL, -0.75), (0, 40, 0))
        P.put(out, "fork_0", (-22.05, FL, -3.6), (0, 90, 8))
        P.put(out, "heap_1", (-20.2, FL, -3.3), (0, 50, 0), (1.1, 0.5, 1.0))
    # ---- where the roof came down
    rx, rz = rub["x"], rub["z"]
    mx, mz, w, d = (rx[0] + rx[1]) / 2, (rz[0] + rz[1]) / 2, rx[1] - rx[0], rz[1] - rz[0]
    for x, z, i, an, sz in ((-0.22, 0.05, 0, 20, 1.15), (0.24, -0.08, 0, 200, 1.05), (0.02, 0.22, 1, 100, 1.1), (-0.05, -0.28, 1, 10, 1.0), (0.33, 0.28, 2, 45, 1.1), (-0.36, -0.28, 2, 130, 1.2), (-0.34, 0.33, 2, 80, 0.9)):
        P.put(out, "rubble_%d" % i, (mx + x * w, FL - 0.02, mz + z * d), (0, an, 0), (sz * w / 6.0, rub["h"] * r.uniform(0.85, 1.05), sz * d / 4.0))
    for i in range(20 if name == "a" else 34):
        x, z = r.uniform(rx[0] - 0.5, rx[1] + 0.5), r.uniform(rz[0], rz[1] + 0.35) if name == "a" else r.uniform(rz[0] - 0.8, rz[1] + 0.1)
        q = np.hypot((x - mx) / (w * 0.5), (z - mz) / (d * 0.5))
        P.put(out, "shard", (x, FL + 0.03 + rub["h"] * 0.72 * max(0, 1 - q) + 0.05, z), (r.normal(0, 16 + 14 * (q < 0.8)), r.uniform(0, 360), r.normal(0, 14)), r.uniform(0.9, 1.35), shade=r.uniform(0.75, 1.0))
    for i in range(16 if name == "a" else 46):
        x, z = r.uniform(rx[0] - 0.7, rx[1] + 0.7), r.uniform(rz[0], rz[1] + 0.5) if name == "a" else r.uniform(rz[0] - 1.2, 1.3)
        inside = -D + t + 0.2 < z < -t - 0.2
        q = np.hypot((x - mx) / (w * 0.5), (z - mz) / (d * 0.5))
        P.put(out, "brick" if r.random() < 0.8 else "lump", (x, (FL if inside else 0.02) + rub["h"] * 0.6 * max(0, 1 - q), z), (r.normal(0, 14), r.uniform(0, 360), r.normal(0, 14)), 1.0, shade=r.uniform(0.75, 1.0))
    lean = ((-0.30, 0.10, 35, -28), (0.06, 0.16, -20, -33), (0.30, -0.05, 60, -24), (0.16, 0.30, 5, 12), (-0.12, -0.1, 100, 20)) if name == "a" else ((-0.3, 0, 70, -26), (0.2, 0.1, 110, -30), (0.38, -0.2, 40, 14))
    for x, z, an, up in lean:                                                  # rafters and purlins on end in the heap
        P.put(out, "beam", (mx + x * w, FL + 0.95, mz + z * d), turn(0, an, 0) @ turn(0, 0, up), (0.80, 1.1, 1.1), shade=0.95)
    for i in range(5 if name == "a" else 3):                                   # whole sheets that slid down, still leaning on the heap
        x, z = mx + w * r.uniform(-0.4, 0.4), mz + d * r.uniform(-0.2, 0.42)
        P.put(out, "low", (x, FL + r.uniform(0.35, 0.8), z), (r.uniform(8, 38), r.uniform(-50, 50), r.normal(0, 10)), shade=0.9)
        P.put(out, "top", (x, FL + 0.8, z - 0.3), (r.uniform(8, 30), r.uniform(-60, 60), r.normal(0, 10)), shade=0.9)
    hw, hd, h = w / 2, d / 2, rub["h"]
    out.hull("Rubble", [(mx + a * hw * p, FL + y, mz + c * hd * p) for y, p in ((0, 1.0), (h * 0.62, 0.55), (h * 0.9, 0.25)) for a, c in ((-1, -0.7), (-0.7, -1), (0.7, -1), (1, -0.7), (1, 0.7), (0.7, 1), (-0.7, 1), (-1, 0.7))])
    # ---- colliders of the roof: slabs where it still is
    k, y = slope(shed)
    for s, sg in (("S", 1), ("N", -1)):
        spans, u = [], -L / 2
        for h0 in sorted((h[1], min(h[2], L / 2)) for h in cfg["roof"].get("holes", []) if h[0] == s and h[3] == 0):
            spans.append((u, h0[0]))
            u = h0[1]
        for p, q in spans + [(u, L / 2)]:
            if q - p > 0.3:
                out.hull("Roof", [(x, float(y(np.array(z))) + e, z) for x in (p, q) for z in (-D / 2 + sg * (D / 2 - 0.02), -D / 2) for e in (-0.02 if z == -D / 2 else 0.0, 0.0)] + [(x, shed["wall"] + 0.06, -D / 2 + sg * (D / 2 - 0.02)) for x in (p, q)])


# the accepted sample's own openings (data/pgr/sample.json): filled in by bake_pgr_farm.py; the last one is its gate
SAMPLE_HOLES = []


# ================================================================ the workshop

def workshop(out, P, cfg, skin_out, skin_in, floor):
    L, D, t, FL, WH, R = cfg["len"], cfg["deep"], cfg["thick"], 0.15, cfg["wall"], cfg["ridge"]
    r = out.r
    door, side = cfg["door"], cfg["side"]
    holes = {k: [] for k in "SNEW"}
    holes["S"].append((door["u"][0], door["u"][1], 0.0, door["h"]))
    holes["E"].append((side["u"][0], side["u"][1], 0.0, side["h"]))
    for k, u, w, y, h in cfg["windows"]:
        holes[k].append((u - w / 2, u + w / 2, y, y + h))
    for key in "SNEW":
        s = Side(key, L, D, t)
        wall(out, P, s, [(-s.half, s.half, WH)], holes[key], skin_out[key], skin_in[key], 0.0, 0.0)
        wall_solids(out, s, [(-s.half, s.half, WH)], holes[key])
        if key in "SN":                                                        # the plastered gable above the eaves
            for d, sk, f in ((0.0, skin_out[key], 1), (t, skin_in[key], -1)):
                m, uv = sk.uv(key, 0)
                i = [(-L / 2 * f, WH), (0, R), (L / 2 * f, WH)]
                p, q = [s.at(u, y, d) for u, y in i], [uv(u * f, y) for u, y in i]
                n = unit(np.cross(p[2] - p[0], p[1] - p[0]))
                out.add(m, np.array(p), np.broadcast_to(n, (3, 3)), np.array(q, float), 1.0)
            out.hull("Gable" + key, [s.at(u, y, d) for u, y in ((-L / 2, WH - 0.05), (L / 2, WH - 0.05), (0, R)) for d in (0.0, t)])
    S_, E_, W_, N_ = (Side(k, L, D, t) for k in "SEWN")
    P.put(out, "holedoor_0", (0, 0, 0))
    P.put(out, "holedoor_1", E_.at(sum(side["u"]) / 2, 0, 0), E_.B)
    a, b = door["leaf"]
    P.put(out, "slide_0", ((a + b) / 2, 0.02, 0.11))
    out.box("SlideDoor", a, b, 0.0, 3.5, 0.05, 0.17, out=True)
    P.put(out, "slider_0", (1.15, 3.58, 0.0))
    u0 = side["u"][0]
    P.put(out, "sidedoor_0", E_.at(u0 + 0.02, FL - 0.02, -0.02), E_.B @ turn(0, -108, 0) @ turn(0, 0, -0.8))
    c = E_.at(u0 + 0.02, 0, -0.02) + E_.B @ turn(0, -108, 0) @ A(0.48, 0, 0)
    out.box("SideDoor", c[0] - 0.48, c[0] + 0.48, 0, 2.1, c[2] - 0.03, c[2] + 0.03, ry=90 - 108, out=True)
    for i, (k, u, w, y, h) in enumerate(cfg["windows"]):
        s = Side(k, L, D, t)
        P.put(out, "win_%d" % i, s.at(u, y, 0), s.B)
    # ---- floor round the pit
    p = cfg["pit"]
    (px0, px1), (pz0, pz1), dp = p["x"], p["z"], p["depth"]
    X, half = L / 2 - t, floor["h"]
    for i in range(2):
        za = -D + t + i * half
        zb = min(za + half, -t)
        for x0, x1, z0, z1 in ((-X, px0, za, zb), (px1, X, za, zb), (px0, px1, za, min(zb, pz0)), (px0, px1, max(za, pz1), zb)):
            if z1 - z0 < 1e-4:
                continue
            uv = lambda x, z: ((x + X) / (2 * X) * floor["u"], np.clip((z - za) / half, 0.001, 0.999) * floor["v"])
            out.quad("farm_shopfloor_%d" % i, (x0, FL, z0), (x1, FL, z0), (x1, FL, z1), (x0, FL, z1), [uv(x0, z0), uv(x1, z0), uv(x1, z1), uv(x0, z1)])
    P.put(out, "sill_0", (0, -0.02, 0), size=(4.4 / 2.44, 1.05, 1.0))
    P.put(out, "sill_0", E_.at(sum(side["u"]) / 2, -0.02, 0), E_.B, (1.0 / 2.44, 1.05, 1.0))
    deep = -1.6
    zc = (pz0 + pz1) / 2
    P.put(out, "pit_0", (0, FL, zc))
    out.box("Floor", -L / 2 + 0.01, px0, deep, FL, -D + 0.01, -0.01)
    out.box("Floor", px1, L / 2 - 0.01, deep, FL, -D + 0.01, -0.01)
    out.box("Floor", px0, px1, deep, FL, -D + 0.01, pz0)
    out.box("Floor", px0, px1, deep, FL, pz1, -0.01)
    out.box("PitFloor", px0, px1, deep, FL - dp, pz0, pz1)
    n = int(round(dp / p["rise"]))
    for i in range(n - 1):                                                     # each step reaches from its own edge to the wall behind it
        out.box("PitStep", px0, px1, deep, FL - p["rise"] * (i + 1), pz0 + p["tread"] * i, pz0 + p["tread"] * (i + 1))
    P.put(out, "plank_0", (0.05, FL + 0.01, pz1 - 0.25), (0, 5, 0))
    out.box("Plank", -0.72, 0.82, FL - 0.02, FL + 0.06, pz1 - 0.38, pz1 - 0.12)
    # ---- roof: the farm's own sheets on timber, a tie every 3.4 m, the hoist's rail under them
    k = (R - WH) / (L / 2)
    ang = np.degrees(np.arctan(k))
    step, row, sw = 1.086, 1.6, 1.128
    n = int(np.ceil((D + 0.6) / step))
    gone, slip = {tuple(m) for m in cfg["roof"]["missing"]}, {tuple(m) for m in cfg["roof"]["slipped"]}
    yy = lambda x: R - 0.02 - k * abs(x)
    for s, sg in (("E", 1), ("W", -1)):
        for i in range(n):
            for j in range(4):
                if (s, j, i) in gone:
                    continue
                q = j * row - 0.38 - (0.28 if (s, j, i) in slip else abs(r.normal(0, 0.02)))
                if q > L / 2 / np.cos(np.radians(ang)) - 0.2:
                    continue
                lim = min(1.0, (L / 2 / np.cos(np.radians(ang)) - q + 0.02) / 1.75)          # the top row is cut at the ridge
                x = sg * (L / 2 - q * np.cos(np.radians(ang)))
                h = WH - 0.02 + q * np.sin(np.radians(ang)) + 0.045 + 0.012 * (i % 2) + 0.010 * j + abs(r.normal(0, 0.006))
                z = -D - 0.25 + i * step + (sw if sg > 0 else 0)
                B = turn(0, 90 * sg + r.normal(0, 0.5) + (4 if (s, j, i) in slip else 0), 0) @ turn(ang, 0, 0)
                sh = 0.95 + r.normal(0, 0.05)
                P.put(out, "top", (x, h, z), B, (1, 1, lim), shade=sh)
                P.put(out, "low", (x, h, z), B, (1, 1, lim), shade=sh * 0.9)
    for i in range(int(D / 1.13) + 1):
        P.put(out, "ridge", (0, R + 0.075, -D - 0.1 + 1.13 * i + 1.13), (0, 90 + r.normal(0, 1), r.normal(0, 0.6)))
    fr = np.linspace(-D + 0.7, -0.7, 6)
    for i, z in enumerate(fr):
        P.put(out, "beam", (0, WH - 0.10, z), (0, 0, r.normal(0, 0.2)), (9.5 / 4.6, 1.5, 1.7))
        for sg in (-1, 1):
            P.put(out, "beam", (sg * L / 4, yy(L / 4) - 0.14, z + 0.10), (0, 0, -sg * ang), (L / 2 / np.cos(np.radians(ang)) / 4.6, 1.2, 1.2))
            P.put(out, "stump", (sg * 1.25, WH + 0.28, z + 0.10), (0, 0, -sg * -38), (0.8, 0.9, 1))
        P.put(out, "stump", (0, WH + 0.45, z + 0.05), (0, 0, 90), (0.55, 1, 1))
    for i in range(5):
        zm, ln = (fr[i] + fr[i + 1]) / 2, fr[i + 1] - fr[i]
        for sg in (-1, 1):
            for x in (0.35, 1.8, 3.3, 4.7):
                P.put(out, "beam", (sg * x, yy(x) - 0.025, zm), turn(0, 90, 0) @ turn(sg * ang, 0, 0), ((ln + (0.7 if i in (0, 4) else 0.04)) / 4.6, 0.6, 1.0))
    P.put(out, "hoistrail_0", (0, WH - 0.215, -D / 2 - 0.2), size=(1, 1, 2.08))
    P.put(out, "hoist_0", (0.0, WH - 0.33, -8.35), (0, 7, 1.2))
    # ---- along the walls
    bn = cfg["bench"]
    zm = sum(bn["z"]) / 2
    P.put(out, "bench_0", (bn["x"], FL, zm), (0, 90, 0))
    out.box("Bench", bn["x"] - 0.37, bn["x"] + 0.37, 0, FL + 0.92, *bn["z"])
    P.put(out, "vice_0", (bn["x"] + 0.24, FL + 0.90, bn["z"][1] - 0.55), (0, 78, 0), 1.15)
    P.put(out, "can_0", (bn["x"] - 0.05, FL + 0.895, bn["z"][0] + 0.45), (0, 55, 0), 0.8)
    P.put(out, "funnel_0", (bn["x"] + 0.12, FL + 0.90, bn["z"][0] + 1.05), (100, 40, 0))
    for i, (x, z, ry) in enumerate(cfg["shelves"]):
        P.put(out, "rack_%d" % i, (x, FL, z), (0, ry + r.normal(0, 1.5), 0))
        out.box("Rack", x - 0.24, x + 0.24, 0, FL + 2.0, z - 0.92, z + 0.92)
    ax = cfg["axle"]
    x, z = ax["at"]
    B = turn(0, ax["ry"], 0)
    P.put(out, "axle_0", (x, FL, z), B)
    P.put(out, "wheel_0", A(x, FL + 0.765, z) + B @ A(0.98, 0, 0), B @ turn(0, 0, 3))
    out.box("Axle", x - 1.0, x + 1.2, 0, FL + 1.1, z - 0.55, z + 0.40, ry=ax["ry"])
    c = A(x, 0, z) + B @ A(0.98, 0, 0)
    out.box("Wheel", c[0] - 0.22, c[0] + 0.22, 0, FL + 1.5, c[2] - 0.72, c[2] + 0.72, ry=ax["ry"])
    for i, (x, z, v) in enumerate(cfg["drums"]):
        P.put(out, "drum_%d" % v, (x, FL, z), (r.normal(0, 1.5), r.uniform(0, 360), r.normal(0, 1.5)))
        out.box("Drum", x - 0.27, x + 0.27, 0, FL + 0.88, z - 0.27, z + 0.27)
    P.put(out, "drum_2", (-3.2, FL + 0.28, -15.9), turn(0, 25, 0) @ turn(0, 0, 90))
    out.box("Drum", -4.1, -3.2, 0, FL + 0.56, -16.15, -15.4, ry=25)
    P.put(out, "tyre_0", (-1.9, FL, -16.6), (0, 20, 0))
    P.put(out, "tyre_0", (-1.75, FL + 0.235, -16.5), (4, 80, 3), 0.96)
    out.box("Tyres", -2.3, -1.4, 0, FL + 0.46, -17.0, -16.1)
    P.put(out, "tyre_0", (4.42, FL + 0.44, -2.1), (0, 0, 74))
    P.put(out, "can_0", (1.0, FL, -3.0), (0, 20, 0))
    P.put(out, "can_0", (3.95, FL, -12.2), (0, 100, 0), 0.9)
    P.put(out, "funnel_0", (4.2, FL + 0.86, -12.88), (12, 0, 0))
    for x, z, i in ((-2.6, -13.9, 0), (-3.1, -14.2, 2)):
        P.put(out, "beam_%d" % (3 + i), (x, FL + 0.06, z), (0, 70 + 9 * i, 0), (0.55, 1, 1.6))
    # ---- the office
    of = cfg["office"]
    ox, oz, oh = of["x"], of["z"], of["h"]
    P.put(out, "officeside_0", (ox, FL, oz))
    P.put(out, "officeside_1", (ox, FL, oz), (0, 90, 0))
    P.put(out, "ceiling_0", (ox, FL + oh, oz))
    out.box("OfficeSouth", ox, L / 2 - t, 0, FL + oh, oz - 0.05, oz + 0.05)
    d0, d1 = of["door"]
    out.box("OfficeWest", ox - 0.05, ox + 0.05, 0, FL + oh, -D + t, d0)
    out.box("OfficeWest", ox - 0.05, ox + 0.05, 0, FL + oh, d1, oz)
    out.box("OfficeOverDoor", ox - 0.05, ox + 0.05, FL + 2.1, FL + oh, d0, d1)
    P.put(out, "door_0", (ox + 0.05, FL, d0 + 0.05), (0, 6, 0), (1, 1.0, 1))
    out.box("OfficeDoor", ox + 0.05, ox + 1.0, 0, FL + 2.0, d0 - 0.06, d0 + 0.04, ry=6)
    P.put(out, "desk_0", (3.9, FL, -14.85), (0, 184, 0))
    out.box("Desk", 3.25, 4.55, 0, FL + 0.76, -15.2, -14.5)
    P.put(out, "chair_0", (3.35, FL + 0.2, -16.0), turn(0, 30, 0) @ turn(0, 0, 88))
    P.put(out, "cupboard_0", (4.3, FL, -17.45), (0, 0, 0))
    out.box("Cupboard", 3.85, 4.75, 0, FL + 1.75, -17.7, -17.2)
    P.put(out, "keys_0", E_.at(5.75, FL + 1.55, t), E_.B @ turn(0, 180, 0))
    P.put(out, "note_0", N_.at(-2.9, FL + 1.5, t), N_.B @ turn(0, 180, 0) @ turn(0, 0, 4))
    P.put(out, "note_0", (ox + 0.05, FL + 0.7, oz - 0.95), (0, 90, -7))
    s = W_
    P.put(out, "switch_0", s.at(8.4, FL + 1.45, t), s.B @ turn(0, 180, 0), 1.35)
    for i in range(6):
        P.put(out, "pin_0", s.at(-8.2 + i * 2.7, 3.55, t), s.B @ turn(0, 180, 0), 1.15)
    for sg in (-1, 1):
        out.hull("Roof", [(x, yy(x) + e, z) for x in (0.0, sg * (L / 2 - 0.02)) for z in (-D, 0.0) for e in (-0.06, 0.0)])


# ================================================================ what grew in cowshed B since the roof went

def weeds(out, cfg, shed, open_x):
    """Crossed cards of dry plants (textures/photo/growth_cards.png, 4 x 4 pictures): thick where rain and light get in."""
    r = out.r
    zmid = [shed["passage"][0] - 1.6, shed["passage"][1] + 1.6]

    def plant(x, z, y, w, h, col, row):
        a = r.uniform(0, np.pi)
        for k in range(2):
            c, s = np.cos(a + k * np.pi / 2) * w / 2, np.sin(a + k * np.pi / 2) * w / 2
            u0, v0 = col / 4 + 0.004, row / 4 + 0.004
            uv = [(u0, v0), (u0 + 0.242, v0), (u0 + 0.242, v0 + 0.242), (u0, v0 + 0.242)]
            P = np.array([(x - c, y + h, z - s), (x + c, y + h, z + s), (x + c, y - 0.02, z + s), (x - c, y - 0.02, z - s)])
            i = [0, 1, 2, 0, 2, 3]
            out.add("weeds", P[i], np.tile(A(0, 1, 0), (6, 1)), np.array(uv)[i], r.uniform(0.7, 1.0))
    for _ in range(cfg["weeds"]):
        x = r.triangular(open_x - 3.5, open_x + 10, 21.8)
        z = r.uniform(-11.3, -0.7)
        if shed["passage"][0] + 0.55 < z < shed["passage"][1] - 0.55 and r.random() < 0.75:
            continue                                                                # people and dogs still walk down the middle
        row = int(r.choice([0, 1, 1, 2, 2, 2, 3]))
        k = r.uniform(0.6, 1.15) * (1.45 if row == 0 else 1.0)
        plant(x, z, 0.14, k, k * r.uniform(0.85, 1.35) * (0.6 if row == 3 else 1), int(r.integers(4)), row)
    for x, z in ((12.6, -9.6), (17.8, -8.8), (5.2, -1.3), (19.6, -2.4)):              # birch and elder shoots, man-high
        for q in range(3):
            plant(x + r.normal(0, 0.25), z + r.normal(0, 0.25), 0.14, r.uniform(1.5, 1.9), r.uniform(1.9, 2.7), int(r.integers(1, 4)), 0)
