"""The truck garages of depot 6 (#1273): the road (west) wall and the folding gates, baked by bake_depot_props.py:

  python godot/tools/bake_depot_props.py - works_garCiez_w works_garCiez_gates

Old plaster on red brick: where it fell off the brick lies FALLEN deeper, with a ragged edge; slim cast piers between the gates, a cast
beam over each gate, a plain cast eave. Sizes come from data/depot6/works.json (so the holes match the colliders), the look from
data/depot6/works_garage.json. Frame, pictures and helpers: depot_works_shapes.py; here only what this building has of its own.
Paint: depot_works_garage_paint.py. Nothing stands out more than 0.25 m; folded leaves reach 0.95 m at most (checked below).
"""
import json, os
import numpy as np
from cellar_props_kit import MATS
from depot_canteen_shapes import A, triangles
import depot_works_shapes as works
import depot_works_gates_shapes as plain
import depot_works_garage_paint as paint
from depot_foundry_shapes import DENS, REACH, Window, tidy

MATS["garage"], MATS["garage_gates"] = paint.garage, paint.gates
ID, WALL, GATES = "garCiez", "works_garCiez_w", "works_garCiez_gates"
FALLEN = -0.035                                                    # the brick behind the plaster
LOOSE = 0.0004                                                     # hair added to every corner: triangles() cannot take corners exactly in line


def load():
    with open(os.path.join(works.DATA, "works_garage.json"), encoding="utf8") as f:
        return json.load(f)


class Gate(Window):
    """A gate's hole; its sides are ragged where the plaster broke off. bites = [(side 0 | 1, path from low to high)]."""
    def outline(self):
        low = [(self.u0, self.y0), (self.u1, self.y0)]
        right = [p for k, path in self.bites if k == 1 for p in path]
        left = [p for k, path in self.bites[::-1] if k == 0 for p in path[::-1]]
        return tidy(low + right + [(self.u1, self.y1), (self.u0, self.y1)] + left)


class Garage(works.Works):
    def __init__(self, S, key="W"):
        looks = load()[ID]
        self.building, self.key = next(b for b in works.load("works")["BUILDINGS"] if b["id"] == ID), key
        self.w = works.find(self.building["walls"], key)
        self.look = dict(looks, **looks["walls"][key])
        self.mates, self.lid = [], -works.PROUD
        self.SEED = [self.look["seed"], sum(map(ord, key))]
        works.Sides.__init__(self, S)

    def part(self, tag, dens, **o):
        o["place"] = self.place
        return self.S._part("garage", dict(dens=dens / 73.0, tag=tag, dirt=0.0, dust=0.0, damp=0.0, **o))

    def notches(self, y0, y1, n):                                  # no single bricks out of an edge here: the plaster breaks, see bite()
        return []

    # -- ragged plaster
    def blob(self, u, y, w, h, lo, hi, top):
        """A fallen patch round (u, y): lobed, its edge crumbled, a tongue hanging down. Kept between lo and hi and under `top`."""
        r, n = self.r, int(np.clip(round(7 * (w + h)), 11, 26))
        ph, k = r.uniform(0, 2 * np.pi, 3), r.uniform(0.10, 0.20, 3)
        out = []
        for i in range(n):
            a = 2 * np.pi * (i + r.uniform(-0.25, 0.25)) / n
            s = 1 + sum(k[j] * np.sin((j + 2) * a + ph[j]) for j in range(3)) + r.uniform(-0.13, 0.13)
            p = (u + w / 2 * s * np.cos(a), y + h / 2 * s * np.sin(a) * (1.15 if np.sin(a) < 0 else 0.95))
            out.append((min(max(p[0], lo + 0.03 * r.random()), hi - 0.03 * r.random()), min(max(p[1], -0.045 - 0.01 * r.random()), top - 0.03 * r.random())))
        return [(a + LOOSE * r.random(), b + LOOSE * r.random()) for a, b in out]

    def bite(self, u, s, y0, y1, deep):
        """Plaster gone from an edge that runs up at u, into the wall (s = +1 | -1): the path along the break, from low to high."""
        r = self.r
        n = max(3, round((y1 - y0) / 0.17))
        ys = [y0 + (y1 - y0) * (i + r.uniform(-0.3, 0.3)) / n for i in range(1, n)]
        belly = lambda t: np.sin(np.pi * t) ** 0.6
        return [(u, y0)] + [(u + s * max(0.03, deep * belly((y - y0) / (y1 - y0)) * r.uniform(0.55, 1.1)), y) for y in ys] + [(u, y1)]

    # -- the wall
    def wall(self):
        L, P, r = self.look, self.place, self.r
        eave, pier = L["eave"], L["piers"]
        self.ptop, self.blocked = eave["from"], []
        self.piers = [(self.u(m), half) for m, half in pier["at"]]
        W = [self.glaze(q, i + 1) for i, q in enumerate(self.w["windows"])]
        G = []
        for o in self.w["openings"]:
            a, b = self.span(o["at"] - o["w"] / 2, o["at"] + o["w"] / 2)
            g = Gate("gate", (a + b) / 2, b - a, -0.05, float(o["y"] + o["top"]), 0.0, 1, 1, "o", 0)
            g.bites = []
            G.append(g)
        for at, y0, y1, deep in sorted(L["broken_edges"], key=lambda q: q[1]):       # an edge of a gate or an end of the wall, whichever is there
            u = self.u(at)
            k, g = next((k, g) for g in G + [None] for k in (0, 1) if g is None or abs((g.u0, g.u1)[k] - u) < 0.01)
            if g:
                g.bites.append((k, self.bite(u, 1 if k else -1, y0, y1, deep)))
            else:
                self.ends = getattr(self, "ends", []) + [(u, self.bite(u, 1 if u < 1 else -1, y0, y1, deep))]
        edges = sorted([0.0] + [x for x, _ in self.piers] + [self.wide])             # one picture, cut behind the piers: the cutting is quicker
        foot, top = -0.07, self.top + self.lid
        caps = []
        for at, y, w, h in L["fallen"]:
            u = self.u(at)
            lo, hi = next((a, b) for a, b in zip(edges, edges[1:]) if a < u < b)
            caps.append((self.blob(u, y, w, h, lo + 0.05, hi - 0.05, top - 0.02), FALLEN))
        F, bays = self.F, []
        for a, b in zip(edges, edges[1:]):
            inside = lambda p: a < np.mean([q[0] for q in p]) < b
            line = [(a, foot), (b, foot)]
            for u, path in self.ends:
                if u == b:
                    line += path
            line += [(b, top), (a, top)]
            for u, path in self.ends[::-1]:
                if u == a:
                    line += path[::-1]
            bays.append((tidy(line), [q.outline() for q in W + G if a < q.cu < b], [c for c in caps if inside(c[0])]))
        broken = [(path, k == 1) for g in G for k, path in g.bites] + [(path, u > 0.01) for u, path in self.ends]

        def mesh(emit):
            for line, holes, gone in bays:
                self.plate(emit, F, line, holes + [c for c, _ in gone], gone)
            for path, up in broken:
                for t in triangles(path):
                    emit([(F.flat(u, y, FALLEN), F.out, (u, y)) for u, y in t])
                at_end = abs(path[0][0]) < 0.01 or abs(path[0][0] - self.wide) < 0.01
                line = path if up != at_end else path[::-1]        # the missing piece lies to the left of the walk
                for p, q in zip(line, line[1:]):
                    self.edge(emit, F, p, q, 0.0, FALLEN)
        P.numbers = [(str(n), self.u(at), y, size, brush) for n, at, y, size, brush in L["numbers"]]
        P.gates = [(g.u0, g.u1, g.y1) for g in G]
        self.face(F, (-1 / 32, self.wide + 1 / 32, foot - 0.03, self.top + 1 / 32), "wall", mesh, caps=[c for c, _ in caps] + [path for path, _ in broken])
        self.pictures[-1][1](lambda tri: None)                     # fails now, not after the painting
        for w in W:
            self.window(w)
        for i, (x, half) in enumerate(self.piers):
            self.post(i, x, half, float(pier["cast"]))
        for g in G:
            self.gateway(g)
        self.cast(0.0, self.wide, eave["from"], top, eave["out"], lengths=eave["lengths"], roofed=True)
        self.sides(top)
        self.water()

    def gateway(self, g):
        """The plastered sides of the hole and the cast beam over it."""
        L, r = self.look["beam"], self.r
        for k, u in ((0, g.u0), (1, g.u1)):
            y = g.y0
            cuts = [(path[0][1], path[-1][1]) for q, path in g.bites if q == k]
            for b, f in [s for lo, hi in cuts for s in ((lo, 0.0), (hi, FALLEN))] + [(g.y1, 0.0)]:
                if b - y > 1e-6:
                    q = [A(u, b, REACH), A(u, b, f), A(u, y, f), A(u, y, REACH)]
                    self.quad(*(q if k else q[::-1]), "jamb", DENS, face=(1 - 2 * k, 0, 0), bare=f < 0)
                y = b
        more = [r.uniform(0.0, 0.06) for _ in range(2)]            # no two beams of the same length
        self.cast(g.u0 - L["over"] - more[0], g.u1 + L["over"] + more[1], g.y1, g.y1 + L["high"] + r.uniform(-0.015, 0.015), L["out"], back=REACH)
        for u in (g.u0 - 0.1, g.u1 + 0.1):
            self.place.rust.append((u, g.y1, r.uniform(0.5, 1.7), r.uniform(0.04, 0.07)))

    def cast(self, a, b, y0, y1, d, lengths=1, back=0.0, roofed=False):
        """A cast beam along the wall, in one or more lengths, its lower corner chipped; as Works.ring(). back = how deep its under side goes."""
        r, F = self.r, self.F
        us = [a] + [a + (b - a) * (i + r.uniform(-0.16, 0.16)) / lengths for i in range(1, lengths)] + [b]
        line = self.chips(a, b, 1.5, 0.055)
        spots = [(r.uniform(a + 0.4, b - 0.4), y0 + r.uniform(0.07, 0.14), r.uniform(0.09, 0.2), r.uniform(0.04, 0.07)) for _ in range(lengths)]
        for p, q in zip(us, us[1:]):
            e, depth = d - r.uniform(0.0, 0.012), lambda u: float(np.interp(u, *zip(*line)))
            part = [(p, depth(p))] + [v for v in line if p < v[0] < q] + [(q, depth(q))]

            def mesh(emit, part=part, p=p, q=q, e=e):
                self.plate(emit, F, [(u, y0 + g) for u, g in part] + [(q, y1), (p, y1)], [], [], e)
                self.bevel(emit, part, lambda u, g: (u, y0 + g), A(0, -1, 0), e)
            o = dict(joints=us[1:-1])
            self.face(F, (p, q, y0, y1), "eave", mesh, e, lo=part, spots=spots, **o)
            self.sheet([[A(u, y0, e - g) for u, g in part], [A(u, y0, back) for u, _ in part]], "eave", (0, -1, 0), 40, **o)
            if not roofed:
                self.quad(A(p, y1 + 0.03, 0), A(q, y1 + 0.03, 0), A(q, y1, e), A(p, y1, e), "sill", 32, face=(0, 1, 0.2))
            for u, s in ((p, -1), (q, 1)):
                top = y1 if roofed else y1 + 0.03
                self.quad(A(u, top, 0), A(u, y1, e), A(u, y0, e), A(u, y0, 0), "eave", 40, face=(s, 0, 0), **o)
        self.solid((a, y0, 0.0), (b, y1, d - 0.02))

    def sides(self, top):
        """Both ends of the wall, as thick as the shape; set back where the plaster is gone from the corner."""
        for u, s in ((0.0, -1), (self.wide, 1)):
            y = -0.07
            cuts = [(path[0][1], path[-1][1]) for v, path in self.ends if v == u]
            for b, f in [q for lo, hi in cuts for q in ((lo, 0.0), (hi, FALLEN))] + [(top, 0.0)]:
                q = [A(u, b, REACH), A(u, b, f), A(u, y, f), A(u, y, REACH)]
                self.quad(*(q if s < 0 else q[::-1]), "jamb", DENS, face=(s, 0, 0), bare=f < 0)
                y = b

    def water(self):
        """It comes through under the eave, beside the piers most of all. It stops short over a gate (the beam throws it off) and over the window."""
        r, P, y = self.r, self.place, self.look["eave"]["from"]
        spots = [(x + k * (half + 0.12), r.uniform(1.6, 4.4), r.uniform(0.14, 0.26), 1.0) for x, half in self.piers for k in (-1, 1) if r.random() < 0.75]
        u = 0.25
        while u < self.wide - 0.2:
            spots.append((u, r.uniform(0.3, 1.0) * r.choice([1.0, 1.0, 2.6]), r.uniform(0.07, 0.22), r.uniform(0.6, 1.0)))
            u += r.uniform(0.35, 1.5)
        for n, at, _, size, _ in P.numbers:                        # a painted number stays readable
            spots = [(u, min(long, 0.25), w, k) if abs(u - at) < size * 0.75 else (u, long, w, k) for u, long, w, k in spots]
        P.runs = [q for q in P.runs if q[1] < y] + [(u, y, long, w, k) for u, long, w, k in spots]


def wall(S):
    w = Garage(S)
    w.build()
    S.skin = w.skin


def write_window():
    """This wall's window in works_windows.json, which depot_foundry_windows.write_works() writes for the walls of works_looks.json only."""
    import cellar_props_kit as kit
    from depot_foundry_windows import listed
    w = Garage(kit.Set(0))
    w.build()
    for k in works.paint.F.BORROWED:
        kit.PAL.pop(k, None)
    path, head = os.path.join(works.DATA, "works_windows.json"), '"windows": [\n'
    with open(path, encoding="utf8", newline="") as f:
        text = f.read()
    a, b = text.split(head)
    rows = ["  " + json.dumps(dict(q, id=ID)) for q in listed([(ID, w)])[0]] + [q.rstrip(",") for q in b.split("\n]}")[0].split("\n") if '"id": "%s"' % ID not in q]
    with open(path, "w", encoding="utf8", newline="\n") as f:
        f.write(a + head + ",\n".join(rows) + "\n]}\n")


# ------------------------------------------------------------------------------------------------------------------ the folding gates

class Panel(plain.Leaf):
    """One narrow sheet in its steel frame, part of a folding leaf; off = where its middle lies in the piece, h = the side its straps are on."""
    def __init__(self, S, look, size, off, h, rail):
        self.S, self.o, self.W, self.H, self.ribs, self.h, self.rail = S, look, size[0] / 2, size[1], look["ribs"], h, rail
        self.spot = paint.G.Spot(look, h, self.W, self.H)
        self.spot.off, self.spot.rail = A(off, 0, 0), rail
        charts, solids, parts = len(S.charts), len(S.solids), len(S.parts)
        self.sheet(1)
        self.sheet(-1)
        self.frame()
        self.straps()
        self.fittings()
        for c in S.charts[charts:]:
            c.pts = c.pts + self.spot.off
        S.solids[solids:] = [(c + self.spot.off, *q) for c, *q in S.solids[solids:]]
        for p in S.parts[parts:]:
            p["mat"] = "garage_gates"

    def frame(self):
        W, H, t, e = self.W, self.H, 0.062, plain.EDGE
        for s in (-1, 1):
            x0, x1 = sorted((s * W, s * (W - t)))
            self.box(x0, x1, 0.0, H, -e, e, "frame")
        a, b = -W + t, W - t
        for y0, y1 in ((0.0, 0.09), (self.rail - 0.035, self.rail + 0.035), (H - 0.075, H)):
            self.box(a, b, y0, y1, -plain.RAIL, plain.RAIL, "frame", skip="-x+x")
        for k, (y0, y1) in zip(self.o["brace"], ((0.09, self.rail - 0.035), (self.rail + 0.035, H - 0.075))):
            if k:
                long, rise = np.hypot(b - a, y1 - y0) - 0.03, np.degrees(np.arctan2(y1 - y0, b - a))
                self.box(-long / 2, long / 2, (y0 + y1) / 2 - 0.022, (y0 + y1) / 2 + 0.022, -0.036, -0.012, "frame", skip="+z-x+x", rot=rise * k)


def gates(S):
    of = load()["gates"][ID]
    (wide, high), rail, hinges = of["size"], of["rail"], of["hinges"]
    for name, look in of["look"].items():
        first = len(S.charts)
        S.piece(name)
        h = -1 if name.split("_")[1][0] == "s" else 1              # the side of the jamb
        iron = lambda *q, tag="plate": (S.box(((q[0] + q[1]) / 2, (q[2] + q[3]) / 2, (q[4] + q[5]) / 2), (abs(q[1] - q[0]), q[3] - q[2], q[5] - q[4]), "garage_gates",
                                 spot=spot, tag=tag, dens=plain.DENS, dirt=0.0, dust=0.0, damp=0.0))
        if isinstance(look, list):                                 # shut: two sheets side by side, the seam between them, where it folds
            gap = of["seam"]
            w = (wide - gap) / 2
            for k, q in zip((h, -h), look):
                spot = Panel(S, q, (w, high), k * (w + gap) / 2, h, rail).spot
            iron(-gap, gap, 0.0, high, -0.02, -0.005, tag="seam")              # the strip behind the seam: no light through it
            reach = 0.0
        else:                                                      # folded: one sheet of the pair, flat against the other
            second = name.endswith("1")
            spot = Panel(S, look, (of["folded"], high), 0.0, -h if second else h, rail).spot
            reach = 0.03
            x = -h * of["folded"] / 2                              # the outer end, where the two are hinged together
            if not second:
                for y in hinges:
                    iron(x, x - h * 0.028, y - 0.075, y + 0.075, -0.02, 0.12)
        size = wide if isinstance(look, list) else of["folded"]
        for c in S.charts[first:]:
            p = c.pts.reshape(-1, 3)
            assert (np.abs(p[:, 0]) < size / 2 + reach + 1e-3).all() and p[:, 1].min() > -1e-3 and p[:, 1].max() < high + 1e-3 and np.abs(p[:, 2]).max() < 0.1201, (name, c.part["o"]["tag"], p.min(0), p.max(0))
