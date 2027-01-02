"""The truck garages of depot 6 and the dispatcher's house beside them (#1273): walls, folding gates and flat roofs, baked by bake_depot_props.py:

  python godot/tools/bake_depot_props.py - works_garCiez_w works_garCiez_s works_garCiez_e works_garCiez_n works_garCiez_gates roofs_garCiez
  python godot/tools/bake_depot_props.py - works_dyspoz_w works_dyspoz_n works_dyspoz_e works_dyspoz_s roofs_dyspoz

Old plaster on red brick: where it fell off the brick lies FALLEN deeper, with a ragged edge; slim cast piers between the gates, a cast
beam over each gate, a plain cast eave. Sizes come from data/depot6/works.json (so the holes match the colliders), the look from
data/depot6/works_garage.json. Frame, pictures and helpers: depot_works_shapes.py; here only what this building has of its own.
Paint: depot_works_garage_paint.py. The mast and the horns on the dispatcher's roof: depot_works_mast_shapes.py. The north wall is made only as far as the dispatcher's house ("only").
Nothing stands out more than 0.25 m; folded leaves reach 0.95 m at most (checked below).
"""
import json, os
import numpy as np
from cellar_props_kit import MATS
from depot_canteen_shapes import A, triangles
import depot_works_shapes as works
import depot_works_gates_shapes as plain
import depot_works_garage_paint as paint
import depot_works_roofs_shapes as roofs
from depot_canteen_shapes import UP, Side
from depot_foundry_shapes import DENS, REACH, Window, tidy

roofs.paint.TAGS["garage_tin"] = paint.tin
MATS["garage"], MATS["garage_gates"] = paint.garage, paint.gates
ID, HOUSE = "garCiez", "dyspoz"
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
    def __init__(self, S, key="W", ident=ID):
        looks = load()[ident]
        self.building, self.key = next(b for b in works.load("works")["BUILDINGS"] if b["id"] == ident), key
        self.w = works.find(self.building["walls"], key)
        self.look = dict(looks, **looks["walls"][key])
        if "only" in self.look:                                    # the rest stands behind another house
            self.w = dict(self.w, a=self.look["only"])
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
    def glaze(self, q, i):
        w = works.Works.glaze(self, q, i)
        if self.look.get("no_holes"):                              # afterwards, so that the dice for the rest of the wall fall as before
            w.panes = w.panes.replace("g", "c")
        return w

    def wall(self):
        L, P, r = self.look, self.place, self.r
        eave, pier = L["eave"], L["piers"]
        self.ptop, self.blocked, self.ends = eave["from"], [], []
        self.piers = [(self.u(m), half) for m, half in pier["at"]]
        W = [self.glaze(q, i + 1) for i, q in enumerate(self.w.get("windows", []))]
        G = []
        for o in self.w.get("openings", []):
            a, b = self.span(o["at"] - o["w"] / 2, o["at"] + o["w"] / 2)
            g = Gate(o["kind"], (a + b) / 2, b - a, -0.05, float(o["y"] + o["top"]), 0.0, 1, 1, "o", 0)
            g.bites = []
            G.append(g)
        for at, y0, y1, deep in sorted(L["broken_edges"], key=lambda q: q[1]):       # an edge of a gate or an end of the wall, whichever is there
            u = self.u(at)
            k, g = next((k, g) for g in G + [None] for k in (0, 1) if g is None or abs((g.u0, g.u1)[k] - u) < 0.01)
            if g:
                g.bites.append((k, self.bite(u, 1 if k else -1, y0, y1, deep)))
            else:
                self.ends += [(u, self.bite(u, 1 if u < 1 else -1, y0, y1, deep))]
        edges = sorted([0.0] + [x for x, _ in self.piers] + [self.u(m) for m in L.get("cuts", [])] + [self.wide])             # one picture, cut behind the piers: the cutting is quicker
        foot, top = self.foot - 0.07 if self.foot <= 0 else self.foot, self.top + self.lid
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
                wall = [(max(u, -FALLEN + 0.01 * u), y) if u < 1 else (min(u, self.wide + FALLEN - 0.01 * (self.wide - u)), y) for u, y in path]
                for t in triangles(wall):                          # at a corner of the building it ends at the brick of the next wall
                    emit([(F.flat(u, y, FALLEN), F.out, (u, y)) for u, y in t])
                at_end = abs(path[0][0]) < 0.01 or abs(path[0][0] - self.wide) < 0.01
                line = path if up != at_end else path[::-1]        # the missing piece lies to the left of the walk
                for p, q in zip(line, line[1:]):
                    self.edge(emit, F, p, q, 0.0, FALLEN)
        P.numbers = [(str(n), self.u(at), y, size, brush) for n, at, y, size, brush in L["numbers"]]
        P.gates = [(g.u0, g.u1, g.y1) for g in G if g.name == "gate"]
        P.doors = [(g.u0, g.u1, g.y1) for g in G if g.name != "gate"]
        self.face(F, (-1 / 32, self.wide + 1 / 32, foot - 0.03, self.top + 1 / 32), "wall", mesh, caps=[c for c, _ in caps] + [path for path, _ in broken])
        self.pictures[-1][1](lambda tri: None)                     # fails now, not after the painting
        for w in W:
            self.window(w)
        for i, (x, half) in enumerate(self.piers):
            self.post(i, x, half, float(pier["cast"]))
        for g in G:
            self.gateway(g)
        if eave["out"]:                                            # past = how far it goes on round the corners, over the ends of the next walls' eaves
            a, b = eave.get("past", (0.0, 0.0))
            self.cast(-a, self.wide + b, eave["from"], top, eave["out"], lengths=eave["lengths"], roofed=True)
        self.water()

    def gateway(self, g):
        """The plastered sides of the hole and the cast beam over it."""
        L, r = self.look["beam" if g.name == "gate" else "door_beam"], self.r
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

    def water(self):
        """It comes through under the eave, beside the piers most of all. It stops short over a gate (the beam throws it off) and over the window."""
        r, P, y = self.r, self.place, self.look["eave"]["from"]
        spots = [(x + k * (half + 0.12), r.uniform(1.6, 4.4), r.uniform(0.14, 0.26), 1.0) for x, half in self.piers for k in (-1, 1) if r.random() < 0.75]
        u = 0.25
        while u < self.wide - 0.2:
            spots.append((u, r.uniform(0.3, 1.0) * r.choice([1.0, 1.0, 2.6]), r.uniform(0.07, 0.22), r.uniform(0.6, 1.0)))
            u += r.uniform(0.35, 1.5)
        for n, at, top, size, _ in P.numbers:                        # a painted number stays readable
            half = size * (0.75 if len(n) == 1 else paint.works.length(n) / 2)
            spots = [(u, min(long, 0.25), w, k) if abs(u - at) < half else (u, long, w, k) for u, long, w, k in spots]
            over = lambda q: abs(q[0] - at) < half + 0.1 and q[1] > top  # nor do the sills above it drip through it
            P.runs, P.rust, P.lime = [[(*q[:2], min(q[2], 0.2), *q[3:]) if over(q) else q for q in runs] for runs in (P.runs, P.rust, P.lime)]
        P.runs = [q for q in P.runs if q[1] < y] + [(u, y, long, w, k) for u, long, w, k in spots]


def wall(key, ident=ID):
    def make(S):
        w = Garage(S, key, ident)
        w.build()
        S.skin = w.skin
    return make


class Roof(roofs.Flat):
    """Tar paper on a flat slab: the slab's raw edge under folded tin on the three sides that hang over; flush to the north, where the felt is
    turned up against the dispatcher's house. That house's own roof (no "neighbour") hangs over on all four."""
    def __init__(self, S, ident=ID):
        self.d = load()["roofs"][ident]
        self.b = next(b for b in works.load("works")["BUILDINGS"] if b["id"] == ident)
        self.SEED = self.d["seed"]
        works.Sides.__init__(self, S)

    def part(self, tag, dens, **o):                                # no orange tin here
        return roofs.Flat.part(self, "garage_tin" if tag in ("flashing", "vent") else tag, dens, **o)

    def tube(self, path, r, n, tag, dens=40, **o):
        return roofs.Flat.tube(self, path, r, n, "garage_tin" if tag == "vent" else tag, dens, **o)

    def lie(self, x, z):
        e = min(1.0, (self.HX - abs(x)) / 1.2, (self.HZ - abs(z)) / 1.2)
        return self.y + self.d["dip"] * max(0.0, e) * (0.4 * np.sin(x * 1.1 + 0.8) * np.cos(z * 0.55) + 0.6 * np.sin(z * 0.37 + x * 0.3))

    def make(self):
        d, r = self.d, self.r
        at = self.open("roof", roofs.Place("N", 0.0, 0.0, foot=0.0, top=7.0))
        x0, x1, z0, z1 = self.b["roofs"][0]["rect"]
        wall, free = self.b["rect"], d.get("neighbour")              # the neighbour's wall on the north edge, from x to x
        t = float(works.load("works")["roofT"])
        y = self.b["roofs"][0]["y"]
        self.c, self.y = A(at[2], 0, at[4]), y + t + 0.002
        p = lambda x, h, z: A(x, h, z) - self.c
        mx, mz = (x0 + x1) / 2, (z0 + z1) / 2
        self.HX, self.HZ = (x1 - x0) / 2 - 0.02, (z1 - z0) / 2 - 0.02
        xs, zs = np.linspace(-self.HX, self.HX, 6), np.linspace(-self.HZ, self.HZ, 13 if free else 6)
        P = lambda x, z: (p(mx + x, self.lie(x, z), mz + z), UP, (x + self.HX, roofs.BASE + z + self.HZ))
        spot = lambda x, z: (x - mx + self.HX, z - mz + self.HZ)

        def mesh(emit):
            for a, b in zip(xs, xs[1:]):
                for e, f in zip(zs, zs[1:]):
                    emit([P(a, e), P(b, e), P(b, f)])
                    emit([P(a, e), P(b, f), P(a, f)])
        s = d["soot"]
        self.face(self.F, (0.0, 2 * self.HX, roofs.BASE, roofs.BASE + 2 * self.HZ), "tar", mesh, dens=40, patches=[(*spot(*k[:2]), *k[2:]) for k in d["patches"]],
                  puddles=[(*spot(*k[:2]), k[2]) for k in d["puddles"]], vents=[spot(*k[:2]) for k in d["vents"]], soot=(*spot(*s["at"]), s["r"], *s["wind"]))
        hx, hz = (wall[1] - wall[0]) / 2, (wall[3] - wall[2]) / 2
        mid = p((wall[0] + wall[1]) / 2, 0, (wall[2] + wall[3]) / 2)
        for name, m, right, half, stop in (("S", A(0, 0, -hz), A(-1, 0, 0), hx, (None, None)), ("W", A(-hx, 0, 0), A(0, 0, 1), hz, (None, hz)), ("E", A(hx, 0, 0), A(0, 0, -1), hz, (-hz, None)), ("N", A(0, 0, hz), A(1, 0, 0), hx, (None, None))):
            if name != "N" or not free:
                self.edge4(name, Side(name, mid + m, right, half, (0, 0)), half, stop if free else (None, None))
        if free:
            self.beside(p, free, (x0, x1, z1), y + t, r)
        for x, z, h, tilt, hat in d["vents"]:
            self.vent(p(x, 0, z), h, tilt, hat)

    def beside(self, p, free, at, top, r):
        x0, x1, z1 = at
        for a, b in ((x0 - 0.036, free[0]), (free[1], x1 + 0.036)):                  # the flush edge, either side of the neighbour
            us = np.linspace(a, b, 4 if b - a > 1 else 2)
            low = [r.uniform(-0.006, 0.006) for _ in us]
            row = lambda h, out: [p(u, h + j, z1 + out) for u, j in zip(us, low)]
            self.sheet([[p(u, top, z1 + 0.003) for u in us], [p(u, top - 0.256, z1 + 0.003) for u in us]], "slab", (0, 0, 1), 40)
            self.sheet([row(top + 0.022, -0.15), row(top + 0.012, 0.033)], "flashing", UP, 40)
            self.sheet([row(top + 0.012, 0.033), row(top - 0.066, 0.036)], "flashing", (0, 0, 1), 40)
        us = np.linspace(free[0], free[1], 7)
        high = [r.uniform(0.14, 0.23) for _ in us]
        row = lambda up, out: [p(u, self.y + (h if up is None else up), z1 - out) for u, h in zip(us, high)]
        self.sheet([row(None, 0.012), row(0.04, 0.03)], "strip", (0, 0, -1), 40)
        self.sheet([row(0.04, 0.03), row(0.008, 0.25)], "strip", (0, 1, -0.3), 40)


def roof(S):
    Roof(S).build()


def house_roof(S):
    Roof(S, HOUSE).build()


def write_window():
    """These walls' windows in works_windows.json, which depot_foundry_windows.write_works() writes for the walls of works_looks.json only."""
    import cellar_props_kit as kit
    from depot_foundry_windows import listed
    walls = [Garage(kit.Set(0), k, b) for b in (ID, HOUSE) for k in load()[b]["walls"]]
    for w in walls:
        w.build()
    for k in works.paint.F.BORROWED:
        kit.PAL.pop(k, None)
    path, head = os.path.join(works.DATA, "works_windows.json"), '"windows": [\n'
    with open(path, encoding="utf8", newline="") as f:
        text = f.read()
    a, b = text.split(head)
    rows = ["  " + json.dumps(dict(q, id=w.building["id"], pane=w.look["pane"])) for w in walls if w.glazed for q in listed([(w.building["id"], w)])[0]] + [q.rstrip(",") for q in b.split("\n]}")[0].split("\n") if not any('"id": "%s"' % b in q for b in (ID, HOUSE))]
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


WALLS = {"works_garCiez_" + k.lower(): (wall(k), width, 1.0) for k, width in (("W", 2048), ("S", 1024), ("E", 2048), ("N", 512))}
WALLS.update({"works_dyspoz_" + k.lower(): (wall(k, HOUSE), width, 1.0) for k, width in (("W", 1024), ("S", 512), ("E", 1024), ("N", 1024))})
SETS = dict(WALLS, works_garCiez_gates=(gates, 1024, 1.0), roofs_garCiez=(roof, 2048, 1.0), roofs_dyspoz=(house_roof, 1024, 1.0))
