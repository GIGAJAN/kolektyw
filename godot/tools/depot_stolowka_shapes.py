"""The outside of depot 6's works canteen (#1274), and what is added to stolowka_look.json after it: one baked shape per outer wall. A plain 1970s block: pale render fallen off in places down to
grey brick, a dark tarred plinth, a moulded cornice under the flat roof, large wooden windows, СТОЛОВАЯ on the wall over the door.

  python godot/tools/bake_depot_props.py - works_stolowka_w

Sizes come from data/depot6/works.json (the colliders too), the damage from data/depot6/stolowka_look.json. Frame as in depot_works_shapes.py:
x = metres from the wall's left end seen from outside, y up, z out of its face. The game keeps the inner 0.2 m of the wall, the door's leaf,
the roof slab and the canopy's slab; the tin edge and the canopy's faces here lie 1 cm outside those. The glass is real
(works_windows.json, written by depot_foundry_windows.py from windows() below). Nothing of a window stands out of its hole but the sill.
Where two baked walls of a building meet, what runs round the corner (cornice, tin, soffit, plinth) is cut at 45 degrees and has no end.
"""
import numpy as np
from cellar_props_kit import MATS
from depot_canteen_shapes import A, UP, area, on_line, rect, splice, triangles
import depot_stolowka_paint as paint
from depot_foundry_shapes import GLASS, REACH, Window
from depot_foundry_sides import Sides
from depot_works_shapes import find, load

MATS["stolowka"] = paint.stolowka
BRICK = -0.035                                                     # the brick lies this far behind the render
SKIN = 0.01                                                        # how far the faces over the game's own slabs stand off them
HANG = 0.3                                                         # the roof slab's edge before the wall (works.json "roofs")


def blob(r, u, y, w, h, n):
    """A piece of fallen render: an uneven lump, never pointed at its ends as an ellipse with few corners is."""
    a = (np.arange(n) + r.uniform(-0.32, 0.32, n)) / n * 2 * np.pi
    square = lambda v: np.sign(v) * np.abs(v) ** 0.62
    k = r.uniform(0.74, 1.06, n)
    return [(u + w / 2 * q * square(np.cos(t)), y + h / 2 * q * square(np.sin(t))) for t, q in zip(a, k)]


class OnMap:
    """Where one wall lies on the building; side, c, start are also what depot_foundry_windows.listed() asks for."""

    def __init__(self, side, c, start, corner, top=4.2, dull=0.0):
        self.top, self.dull = top, dull                            # for the paint: where the wall ends, how grey its render is
        self.side, self.c, self.start = side, c, start
        k = 1.0 if side in "NW" else -1.0
        self.right = A(k, 0, 0) if side in "NS" else A(0, 0, k)
        self.out = {"N": A(0, 0, 1), "S": A(0, 0, -1), "E": A(1, 0, 0), "W": A(-1, 0, 0)}[side]
        self.zero = (A(start, 0, c) if side in "NS" else A(c, 0, start)) - A(corner[0], 0, corner[1])

    def on_map(self, v, point):
        return v[..., :1] * self.right + v[..., 1:2] * UP + v[..., 2:] * self.out + (self.zero if point else 0.0)


class Stolowka(Sides):
    def __init__(self, S, building, key):
        works = load("works")
        self.building, self.key, self.roof_t = next(b for b in works["BUILDINGS"] if b["id"] == building), key, works["roofT"]
        self.w, look = find(self.building["walls"], key), load("stolowka_look")
        baked = look["walls"][building]
        self.look = dict(look, **baked[key])
        # the baked walls round this one's left and right corner; low = those that stand on the ground there, not behind a lower house
        beside = {"W": "SN", "N": "WE", "E": "NS", "S": "EW"}[self.w["side"]]
        edge = {"W": self.building["rect"][0], "E": self.building["rect"][1], "S": self.building["rect"][2], "N": self.building["rect"][3]}[self.w["side"]]
        self.met = [s in baked for s in beside]
        self.met_low = [s in baked and edge not in baked[s].get("cover", [])[:2] for s in beside]
        # a corner where the other building of the two stands: its wall runs on there, or this one's end is buried in it
        rects, lim = {b["id"]: b["rect"] for b in works["BUILDINGS"] if b["id"] in look["walls"]}, dict(zip("WESN", self.building["rect"]))
        spot = lambda s, out=0.0: [(lim[t] + out * (1 if t in "EN" else -1) * (t == self.w["side"])) for t in (sorted((s, self.w["side"]), key="WESN".index))]
        other = lambda p: any(r[0] <= p[0] <= r[1] and r[2] <= p[1] <= r[3] for b, r in rects.items() if b != building)
        self.joined, self.buried = [other(spot(s)) for s in beside], [other(spot(s, 0.1)) for s in beside]
        self.corner = next(iter(rects[b] for b in look["walls"]))[::2]      # both are painted from one corner: stains run on from wall to wall
        self.SEED = self.look["seed"]
        Sides.__init__(self, S)

    def part(self, tag, dens, **o):
        return self.S._part("stolowka", dict(dens=dens / 73.0, tag=tag, dirt=0.0, dust=0.0, damp=0.0, place=self.place, **o))

    def tube(self, path, r, n, tag, dens=44, **o):
        return self.S.tube(path, r, n, "stolowka", solid=False, place=self.place, dens=dens / 73.0, tag=tag, dirt=0.0, dust=0.0, damp=0.0, **o)

    def u(self, m):
        return round(self.dir * (m - self.start), 4)

    def make(self):
        w, side = self.w, self.w["side"]
        self.dir = 1 if side in "NW" else -1
        self.start = float(w["a"][0] if self.dir == 1 else w["a"][1])
        self.wide, self.top = float(w["a"][1] - w["a"][0]), float(w["y"][1])
        mid, low = self.wide / 2, 2.0
        self.begin("wall", OnMap(side, float(w["c"]), self.start, self.corner, self.top, self.look.get("dull", 0.0)), self.wide, mid, low)
        at = [self.start + self.dir * mid, low, w["c"]] if side in "NS" else [w["c"], low, self.start + self.dir * mid]
        self.skin = '{"set": "%s", "piece": "wall", "only": [["%s", %g]], "at": [%g, %g, %g], "out": "%s"%s}' % (
            set_name(self.building["id"], self.key), side, w["c"], *at, side, ', "cover": %s' % self.look["cover"] if "cover" in self.look else "")
        self.panes = [self.glaze(i, q) for i, q in enumerate(w.get("windows", []))]
        self.cover = None                                          # [u0, u1, top]: a lower house stands there, the game keeps its own wall behind it
        if "cover" in self.look:
            a, b = sorted(map(self.u, self.look["cover"][:2]))
            self.cover = (a, b, float(self.look["cover"][3]))
            assert abs(b - self.wide) < 1e-6 and a > 0, "a cover reaches the wall's right end"
        self.doors = [(self.u(o["at"]) - o["w"] / 2, self.u(o["at"]) + o["w"] / 2, float(o["top"])) for o in w.get("openings", [])]
        self.wall()
        for win in self.panes:
            self.window(win)
        for d in self.doors:
            self.door(*d)
        self.cornice()
        self.roof_edge()
        self.plinth()
        for k in self.building.get("canopies", []):
            if k["side"] == side:
                self.canopy(k)
        if "pipe" in self.look:
            self.downpipe(*self.look["pipe"])

    def glaze(self, i, q):
        g = self.look["glazing"]
        cols, rows = g["big"] if q["w"] > 1.5 else g["small"]
        w = Window("%s_%s%d" % (self.building["id"], self.key, i + 1), self.u(q["at"]), float(q["w"]), float(q["sill"]), float(q["sill"] + q["h"]), 0.0, cols, rows, self.look["panes"][i], self.look["seed"] + i + 1)
        near = [sorted((self.u(k["a"][0]), self.u(k["a"][1]))) for k in self.building.get("canopies", []) if k["side"] == self.w["side"]]
        w.plain = [any(0 < w.u0 - b < 0.5 for a, b in near), any(0 < a - w.u1 < 0.5 for a, b in near)]      # beside a canopy: no white band there
        assert [len(p) for p in w.panes.split()] == [cols] * rows, "%s: panes %s" % (w.name, w.panes)
        w.tin = [(u, rows, dy, a, b, tilt, corner) for n, u, dy, a, b, tilt, corner in self.look["tin"] if n == i + 1]
        w.ends = [(a, b) for n, a, b in self.look["sills"] if n == i + 1] or [(-0.07, q["w"] + 0.07)]
        return w

    # -- the flat wall: render with its holes, brick behind them
    def wall(self):
        L, F, r = self.look, self.F, self.r
        holes, caps = [rect(w.u0, w.u1, w.y0, w.y1) for w in self.panes], []
        for n, k, a, b in L["corners"]:
            i = {"bl": 0, "br": 1, "tr": 2, "tl": 3}[k]
            (cu, cy), e, f = holes[n - 1][i], 1 if i in (1, 2) else -1, 1 if i > 1 else -1
            path = [(cu - e * a, cy), (cu - e * a * 0.8, cy + f * b * 0.55), (cu - e * a * 0.2, cy + f * b), (cu + e * b * 0.5, cy + f * b * 0.7), (cu + e * b, cy - f * a * 0.1), (cu + e * b * 0.6, cy - f * a * 0.7), (cu, cy - f * a)]
            holes[n - 1], cap = splice(holes[n - 1], i, path)
            caps.append((cap, BRICK))
        for u, y, w, h in L["lost"]:
            p = blob(r, u, y, w, h, 21 if w > 1.5 else 16 if w > 0.7 else 12)
            caps.append((p, BRICK))
            holes.append(p)
        L["mended_at"] = [blob(r, *q, 12) for q in L["mended"]]
        low, top = -0.05, self.top - 0.004
        outline = [(0.0, low)]
        for a, b, t in sorted(self.doors):
            outline += [(a, low), (a, t), (b, t), (b, low)]
        outline += [(self.wide, low)] if not self.cover else [(self.cover[0], low), (self.cover[0], self.cover[2]), (self.wide, self.cover[2])]
        outline += [(self.wide, top), (0.0, top)]
        edges = [e for w in self.panes for q in [rect(w.u0, w.u1, w.y0, w.y1)] for e in zip(q, q[1:] + q[:1])]
        of_window = lambda a, b: any(on_line(p, q, a) and on_line(p, q, b) and min(p[0], q[0]) - 1e-6 <= min(a[0], b[0]) and max(a[0], b[0]) <= max(p[0], q[0]) + 1e-6
                                     and min(p[1], q[1]) - 1e-6 <= min(a[1], b[1]) and max(a[1], b[1]) <= max(p[1], q[1]) + 1e-6 for p, q in edges)
        flat = triangles(outline, holes)

        def mesh(emit):
            for t in flat:
                emit([(F.flat(*p), F.out, p) for p in t])
            for cap, d in caps:
                for t in triangles(cap):
                    emit([(F.flat(*p, d), F.out, p) for p in t])
                loop = cap if area(cap) > 0 else cap[::-1]
                for a, b in zip(loop, loop[1:] + loop[:1]):
                    if not of_window(a, b):
                        self.edge(emit, F, a, b, 0.0, d)
            for hole in holes[:len(self.panes)]:                   # the render's own thickness round the windows
                loop = hole if area(hole) > 0 else hole[::-1]
                for a, b in zip(loop, loop[1:] + loop[:1]):
                    if of_window(a, b):
                        self.edge(emit, F, a, b, 0.0, BRICK)
        self.face(F, (-1 / 32, self.wide + 1 / 32, low - 0.03, self.top), "wall", mesh, caps=caps, look=L, windows=self.panes)
        for u, s, met in ((0.0, -1, self.met[0] or self.joined[0]), (self.wide, 1, self.met[1] or self.joined[1])):      # as thick as the shape, seen from round the corner
            if not met:
                self.end(u, self.cover[2] if self.cover and s > 0 else low, top, s)

    # -- a window: reveal, wooden frame, sill. The glass is the game's
    def window(self, w):
        D, o = GLASS, dict(win=(w.cu, w.y0, w.y1))
        self.glazed.append((self.S.name, self.place, w))
        for q, n in ((((w.u0, w.y1, D), (w.u0, w.y1, BRICK), (w.u0, w.y0, BRICK), (w.u0, w.y0, D)), (1, 0, 0)), (((w.u1, w.y1, BRICK), (w.u1, w.y1, D), (w.u1, w.y0, D), (w.u1, w.y0, BRICK)), (-1, 0, 0)),
                     (((w.u0, w.y1, D), (w.u1, w.y1, D), (w.u1, w.y1, BRICK), (w.u0, w.y1, BRICK)), (0, -1, 0))):
            self.quad(*[A(*p) for p in q], "reveal", 48, face=n, **o)
        g, b = self.look["glazing"], dict(dens=52, **o)
        t, m, cw, rh = g["frame"], g["bar"] / 2, (w.u1 - w.u0) / w.cols, (w.y1 - w.y0) / w.rows
        bar = lambda u0, u1, y0, y1, d, skip: (w.bars.append((u0, u1, y0, y1)), self.bar((u0, y0, D), (u1, y1, D + d), "frame", skip, **b))
        bar(w.u0, w.u0 + t, w.y0, w.y1, 0.060, "kltb")
        bar(w.u1 - t, w.u1, w.y0, w.y1, 0.060, "krtb")
        bar(w.u0 + t, w.u1 - t, w.y0, w.y0 + t + 0.02, 0.064, "klrb")
        bar(w.u0 + t, w.u1 - t, w.y1 - t, w.y1, 0.060, "klrt")
        for i in range(1, w.cols):
            u = w.u0 + i * cw
            bar(u - m, u + m, w.y0 + t, w.y1 - t, 0.056, "ktb")
        if w.rows > 1:                                             # one transom, a quarter down; the panes below it make one sheet
            bar(w.u0 + t, w.u1 - t, w.y1 - rh - m * 1.15, w.y1 - rh + m * 1.15, 0.066, "klr")
        self.sheets(w, cw, rh)
        y, dn = w.y0, UP * 0.06
        self.quad(A(w.u0, y + 0.03, D), A(w.u1, y + 0.03, D), A(w.u1, y + 0.004, 0), A(w.u0, y + 0.004, 0), "sill", 48, face=UP, **o)
        for a, c in w.ends:
            a, c, d = w.u0 + a, w.u0 + c, 0.11
            k = [self.r.uniform(-0.010, 0.004) for _ in range(2)]
            P = [A(a, y + 0.004, 0), A(c, y + 0.004, 0), A(c, y - 0.016 + k[0], d), A(a, y - 0.016 + k[1], d)]
            self.quad(P[0], P[1], P[2], P[3], "sill", 48, face=UP, **o)
            self.quad(P[3], P[2], P[2] - dn, P[3] - dn, "sill", 52, face=(0, 0, 1), **o)
            self.quad(P[0], P[3], P[3] - dn, P[0] - dn, "sill", 48, face=(-1, 0, 0), **o)
            self.quad(P[2], P[1], P[1] - dn, P[2] - dn, "sill", 48, face=(1, 0, 0), **o)
            self.quad(P[3] - dn, P[2] - dn, P[1] - dn, P[0] - dn, "under", 32, face=(0, -1, 0))
            self.solid((a, y - 0.07, 0.0), (c, y, d))

    def door(self, a, b, t):
        """The thickness of the wall beside the door and a flat band of render round it."""
        k, d = 0.13, 0.03
        self.quad(A(a, t, REACH), A(a, t, d), A(a, -0.05, d), A(a, -0.05, REACH), "surround", 52, face=(1, 0, 0))
        self.quad(A(b, t, d), A(b, t, REACH), A(b, -0.05, REACH), A(b, -0.05, d), "surround", 52, face=(-1, 0, 0))
        self.quad(A(a, t, d), A(b, t, d), A(b, t, REACH), A(a, t, REACH), "surround", 48, face=(0, -1, 0))
        self.bar((a - k, -0.05, 0), (a, t, d), "surround", "krtb", dens=60)
        self.bar((b, -0.05, 0), (b + k, t, d), "surround", "kltb", dens=60)
        self.bar((a - k, t, 0), (b + k, t + k, d), "surround", "kb", dens=60)
        self.solid((a - k, 0, 0), (a, t, d))
        self.solid((b, 0, 0), (b + k, t, d))

    # -- what runs along the whole wall
    def along(self, a, b, gaps, step=1.6):
        """Places along a stretch; both ends of a broken part are steep."""
        us = {round(float(v), 3) for v in np.linspace(a, b, max(2, int(round((b - a) / step)) + 1))}
        us = {v for v in us if v in (round(a, 3), round(b, 3)) or not any(p - 0.15 < v < q + 0.15 for p, q in gaps)}
        for p, q in gaps:
            us |= {p - 0.03, p, (p * 0.6 + q * 0.4), q, q + 0.025}
        return sorted(us)

    def row(self, us, y, z, met):
        """One line of a strip: y(v), z(v) at the places us; its ends run on to the 45 degree line of a corner where a baked wall meets this one."""
        at = lambda i, v: -z(v) if i == 0 and met[0] else self.wide + z(v) if i == len(us) - 1 and met[1] else v
        return [A(at(i, v), y(v), z(v)) for i, v in enumerate(us)]

    def loose(self, us, met):
        """The places free to be crooked: at a shared corner both walls keep to the same numbers."""
        return set(us[1:-1]) | ({us[0]} if not met[0] else set()) | ({us[-1]} if not met[1] else set())

    def cornice(self):
        """Two steps of render under the slab; the upper one is broken off in places, never through to the wall."""
        gaps, steps = [tuple(q) for q in self.look["cornice"]], self.look["cornice_steps"]
        us = self.along(0.0, self.wide, gaps)
        free = self.loose(us, self.met)
        for i, (y0, y1, d) in enumerate(steps):
            broken = lambda v: i == len(steps) - 1 and any(p - 1e-6 <= v <= q + 1e-6 for p, q in gaps)
            z = {v: (0.078 + self.r.uniform(0, 0.02) if broken(v) else d + self.r.uniform(-0.006, 0.006) * (v in free)) for v in us}
            line = lambda y, out: self.row(us, lambda v: y, out, self.met)
            back = steps[0][2] - 0.01 if i else 0.0
            self.sheet([line(y1, z.get), line(y0, z.get)], "moulding", (0, 0, 1), 56)
            self.sheet([line(y0, z.get), line(y0, lambda v: back)], "moulding", (0, -1, 0), 40)
            for v, s, met in ((us[0], -1, self.met[0] or self.buried[0]), (us[-1], 1, self.met[1] or self.buried[1])):
                if met:
                    continue
                P = [A(v, y1, 0), A(v, y1, z[v]), A(v, y0, z[v]), A(v, y0, 0)]
                self.quad(*(P if s < 0 else P[::-1]), "moulding", 40, face=(s, 0, 0))
            self.solid((0, y0, 0), (self.wide, y1, d - 0.01))

    def roof_edge(self):
        """Folded tin over the edge of the roof slab, in lengths, bent by ladders and snow; under it the slab's damp underside."""
        y, a, b = self.top, *(u + s * (HANG + SKIN) * (met or not join) for u, s, met, join in zip((0.0, self.wide), (-1, 1), self.met, self.joined))      # against a higher house it stops
        us = self.along(a, b, [], 1.1)
        free = self.loose(us, self.met)
        low = {v: y - 0.045 + self.r.uniform(-0.018, 0.014) * (v in free) for v in us}
        out = {v: HANG + SKIN + 0.012 + self.r.uniform(0, 0.022) * (v in free) for v in us}
        line = lambda y, z: self.row(us, y if callable(y) else lambda v: y, z if callable(z) else lambda v: z, self.met)
        up = y + self.roof_t + 0.03
        self.sheet([line(up, HANG - 0.14), line(up + 0.005, HANG + SKIN)], "apron", (0, 1, 0), 36)
        self.sheet([line(up + 0.005, HANG + SKIN), line(low.get, out.get)], "apron", (0, 0, 1), 52, smooth=False)
        self.sheet([line(low.get, out.get), line(y - 0.005, HANG - 0.02)], "under", (0, -1, 0), 30)
        s0, s1 = (0.0 if self.met[0] else a), (self.wide if self.met[1] else b)
        self.quad(A(s0 - HANG * self.met[0], y - 0.004, HANG), A(s1 + HANG * self.met[1], y - 0.004, HANG), A(s1, y - 0.004, 0.0), A(s0, y - 0.004, 0.0), "soffit", 36, face=(0, -1, 0))
        for v, s, met in ((a, -1, self.met[0] or self.buried[0]), (b, 1, self.met[1] or self.buried[1])):
            if met:
                continue
            P = [A(v, up, HANG - 0.14), A(v, up, HANG + SKIN), A(v, low[us[0 if s < 0 else -1]], HANG + SKIN), A(v, y - 0.03, HANG - 0.14)]
            self.quad(*(P if s < 0 else P[::-1]), "apron", 40, face=(s, 0, 0))
        self.solid((a, y, 0.0), (b, up, HANG))

    def plinth(self):
        top, d, k = self.look["plinth_size"]["top"], self.look["plinth_size"]["out"], 0.13
        xs = [0.0] + [v for a, b, _ in sorted(self.doors) for v in (a - k, b + k)] + [self.cover[0] if self.cover else self.wide]
        for a, b in zip(xs[::2], xs[1::2]):
            gaps = [tuple(q) for q in self.look["plinth"] if a < q[0] < b]
            us = self.along(a, b, gaps, 1.3)
            met = (a == 0.0 and self.met_low[0], b == self.wide and self.met_low[1])      # only the two corners of the wall, not the door's sides
            on = (met[0] or a == 0.0 and self.joined[0], met[1] or b == self.wide and self.joined[1])      # the next house's plinth runs on: same numbers, no end
            free = self.loose(us, on)
            gone = lambda v: any(p - 1e-6 <= v <= q + 1e-6 for p, q in gaps)
            wob = {v: self.r.uniform(-0.015, 0.015) * (v in free) for v in us}
            high = {v: top + wob[v] - (self.r.uniform(0.10, 0.20) if gone(v) else 0.0) for v in us}
            out = {v: (0.035 if gone(v) else d + 0.3 * wob[v]) for v in us}
            row = lambda y, z: self.row(us, y, z, met)
            self.sheet([row(lambda v: high[v], lambda v: out[v]), row(lambda v: 0.2, lambda v: out[v] * 0.5 + d * 0.5), row(lambda v: -0.05, lambda v: d + 0.005)], "plinth", (0, 0, 1), 56)
            self.sheet([row(lambda v: high[v] + 0.03, lambda v: 0.0), row(lambda v: high[v], lambda v: out[v])], "plinth_top", (0, 1, 0), 48)
            for v, s, m in ((us[0], -1, on[0]), (us[-1], 1, on[1])):
                if m:
                    continue
                P = [A(v, high[v] + 0.03, 0), A(v, high[v], out[v]), A(v, -0.05, d + 0.005), A(v, -0.05, 0)]
                self.quad(*(P if s < 0 else P[::-1]), "plinth", 44, face=(s, 0, 0))
            self.solid((a, 0, 0), (b, top, d - 0.01))

    def canopy(self, k):
        """The faces of the slab over the door, 1 cm round the game's own, hung on two iron rods."""
        a, b = sorted((self.u(k["a"][0]), self.u(k["a"][1])))
        for w in self.panes:
            left, right = min([w.u0] + [w.u0 + q[0] for q in w.ends]), max([w.u1] + [w.u0 + q[1] for q in w.ends])      # the sill counts too
            assert right < a - SKIN - 0.3 or left > b + SKIN + 0.3, "the canopy comes within 30 cm of %s" % w.name
        x0, x1, y0, y1, d = a - SKIN, b + SKIN, k["y"] - SKIN, k["y"] + 0.14 + SKIN, k["out"] + SKIN
        self.quad(A(x0, y1, d), A(x1, y1, d), A(x1, y0, d), A(x0, y0, d), "canopy", 64, face=(0, 0, 1))
        self.quad(A(x0, y1, 0), A(x0, y1, d), A(x0, y0, d), A(x0, y0, 0), "canopy", 56, face=(-1, 0, 0))
        self.quad(A(x1, y1, d), A(x1, y1, 0), A(x1, y0, 0), A(x1, y0, d), "canopy", 56, face=(1, 0, 0))
        self.quad(A(x0, y0, d), A(x1, y0, d), A(x1, y0, 0), A(x0, y0, 0), "canopy_under", 60, face=(0, -1, 0))
        xs, zs = np.linspace(x0, x1, 5), (0.0, 0.4, 0.85, d - 0.02)   # the felt: folded up against the wall, in waves, curled at the front
        lift = lambda i, j: 0.012 + (0.10 if j == 0 else self.r.uniform(0.0, 0.03))
        self.sheet([[A(x, y1 + lift(i, j), z + (0.006 if j == 0 else 0.0)) for i, x in enumerate(xs)] for j, z in enumerate(zs)], "canopy_top", (0, 1, 0), 44)
        self.quad(A(x0, y1 + 0.022, d + 0.004), A(x1, y1 + 0.03, d + 0.004), A(x1, y1 - 0.015, d + 0.004), A(x0, y1 - 0.025, d + 0.004), "apron", 48, face=(0, 0, 1))
        self.solid((x0, y0, 0), (x1, y1, d))
        for x in (a + 0.16, b - 0.16):
            self.tube([A(x, 3.20, 0.0), A(x, 3.16, 0.05), A(x, y1 + 0.02, 1.02)], 0.014, 5, "iron", dens=36)
            self.block(self.F, x, 3.19, 0.0, 0.11, 0.11, 0.012, "iron", tilt=4, skip="b", dens=44)
            self.block(self.F, x, y1 + 0.03, 0.98, 0.09, 0.05, 0.09, "iron", skip="b", dens=36)

    def downpipe(self, u, low):
        """From the roof's edge down; its lower lengths are gone, the last one hangs crooked."""
        t = self.top
        self.pipe([(u, t - 0.01, 0.235), (u, t - 0.12, 0.235), (u, t - 0.42, 0.10), (u + 0.01, 2.6, 0.10), (u - 0.02, low + 0.45, 0.10), (u - 0.10, low, 0.16)], r=0.055, hooks=((u, t - 0.7, 3), (u, 2.2, -5)), bare=((u, 0.95, 10),))


def set_name(building, key):
    return "works_%s_%s" % (building, key.lower())


def listed():
    """(building, wall) of every wall in stolowka_look.json."""
    return [(b, k) for b, walls in load("stolowka_look")["walls"].items() for k in walls]


def maker(building, key):
    """For bake_depot_props.SETS."""
    def make(S):
        w = Stolowka(S, building, key)
        w.build()
        S.skin = w.skin
    return make


def windows():
    """[(building id, finished wall)], for works_windows.json."""
    import cellar_props_kit as kit
    from depot_foundry_paint import BORROWED
    out = []
    for building, key in listed():
        w = Stolowka(kit.Set(0), building, key)
        if not w.w.get("windows"):
            continue
        w.build()
        for k in BORROWED:
            kit.PAL.pop(k, None)
        out.append((building, w))
    return out
