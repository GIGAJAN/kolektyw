"""The outside of the works buildings of depot 6 (#1175): one baked shape per outer wall, made from data. The boiler works came first.

  python godot/tools/bake_depot_props.py - works_kotlarnia_n        building id + side as in works.json (n60 or w-at57 when a side has more walls: find())

Sizes (wall, windows, openings, steps, what must stay free) are read from data/depot6/works.json, where the colliders come from too, so
the holes always match; the collars of the walkways' pipes from works_walks.json. The look comes from data/depot6/works_looks.json; what is broken
where, and the soot and water that follow from it, from its seed. A wall that is not listed there can be baked as a trial.

Frame: the wall as you see it from outside: x = metres from its left end, y up, z out of its face; the finished mesh is moved by half the length
and height, because a .bin holds +-16 m (walls up to 32 m). The bake prints the line for shells.json "skins". Helpers and how a face is
made: depot_foundry_shapes.py, depot_foundry_sides.py. The game keeps the inner 0.2 m of the wall and the gates' leaves (depot6_works.gd).
Nothing stands out more than 0.25 m below 10 m. A wall whose foot is hidden by a lower house (look "from") is made from that height up;
below it the game keeps the whole wall; the same for a part of a wall that a lower house covers (look "cover").
"""
import json, os, re
import numpy as np
from cellar_props_kit import MATS
from depot_canteen_shapes import A, UP
import depot_works_paint as paint
from depot_foundry_paint import Place
from depot_foundry_shapes import COURSE, DENS, GLASS, HALF, HW, OUT, REACH, THICK, Window, course, patch
from depot_foundry_sides import Sides

MATS["works"] = paint.works
DATA = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "data", "depot6")
PROUD = 0.004                                                      # brick stands this much over the game's strip behind it: no two faces in one plane
LINTEL = {"gate": 0.42, "door": 0.26}
ARCH_N = 8                                                          # as in depot6_works_roofs.gd: the arched roof is this many straight pieces
WIDE = 6                                                           # a window with more panes side by side than this is a band


def load(name):
    with open(os.path.join(DATA, name + ".json"), encoding="utf8") as f:
        return json.load(f)


def listed():
    """[(building id, wall key)] of the walls that are in the game."""
    return [(b, k) for b, look in load("works_looks").items() if isinstance(look, dict) for k in look["walls"]]


def set_name(b, key):
    """Also the name of its files: @ is written -at there."""
    return "works_%s_%s" % (b, key.lower().replace("@", "-at"))


def from_name(name):
    """works_kotlarnia_n -> (kotlarnia, N), works_halaWoz_w-at57 -> (halaWoz, W@57)"""
    b, key = name[len("works_"):].rsplit("_", 1)
    return b, key.replace("-at", "@").upper()


def find(walls, key):
    """The one wall a key names: N = the longest on that side; N60 = the one on the line 60; W@57 = the one that has the place 57 along it
    (two walls on one line: the tall bogie hall and its low annex); also both, W-4@57."""
    side, line, place = re.fullmatch(r"([NESW])(-?[\d.]+)?(?:@(-?[\d.]+))?", key).groups()
    fit = [w for w in walls if w["side"] == side and (line is None or abs(w["c"] - float(line)) < 0.05) and (place is None or w["a"][0] < float(place) < w["a"][1])]
    if len(key) == 1 and fit:
        longest = max(w["a"][1] - w["a"][0] for w in fit)
        fit = [w for w in fit if w["a"][1] - w["a"][0] == longest]
    assert len(fit) == 1, "%d walls answer to %s, say which: %s" % (len(fit), key, ["%s%g@%g" % (w["side"], w["c"], sum(w["a"]) / 2) for w in walls])
    return fit[0]


class Works(Sides):
    def __init__(self, S, building, key):
        looks = load("works_looks")[building]
        self.building, self.key = next(b for b in load("works")["BUILDINGS"] if b["id"] == building), key
        self.w = find(self.building["walls"], key)
        self.look = dict(looks, **looks["walls"].get(key, {}))
        self.mates = [(find(self.building["walls"], k), look.get("from")) for k, look in looks["walls"].items()]
        self.lid = -PROUD if "cornice" in self.look else PROUD      # under a flat roof the wall ends a hair below its slab ([] = the roof brings its own eave)
        self.SEED = [self.look["seed"], sum(map(ord, key))]
        Sides.__init__(self, S)

    def part(self, tag, dens, **o):
        o["place"] = self.place
        return self.S._part("works", dict(dens=dens / 73.0, tag=tag, dirt=0.0, dust=0.0, damp=0.0, **o))

    def tube(self, path, r, n, tag, dens=44, **o):
        return self.S.tube(path, r, n, "works", solid=False, place=self.place, dens=dens / 73.0, tag=tag, dirt=0.0, dust=0.0, damp=0.0, **o)

    # -- from the map to the wall
    def u(self, m):
        return round(self.dir * (m - self.start), 4)

    def span(self, a, b):
        return tuple(sorted((self.u(a), self.u(b))))

    def make(self):
        self.hair = 0.0
        w, side = self.w, self.w["side"]
        self.dir = 1 if side in "NW" else -1
        self.start = w["a"][0] if self.dir == 1 else w["a"][1]
        self.wide, self.foot = float(w["a"][1] - w["a"][0]), float(self.look.get("from", w["y"][0]))
        self.cover = [(*self.span(*q[:2]), *map(float, q[2:])) for q in [self.look["cover"]]] if "cover" in self.look else []
        self.steps = self.profile()
        self.rise_line = self.gable_arch() if self.look.get("arch") else []
        self.top, self.low_top = max(s[2] for s in self.steps), min(self.steps[0][2], self.steps[-1][2])
        crown, self.top = self.top, max([self.top] + [y for _, y in self.rise_line])
        self.butts = [self.taller(self.start), self.taller(self.start + self.dir * self.wide)]
        assert max(self.wide, self.top - self.foot) <= 31.8, "too large for one .bin: %.1f x %.1f m" % (self.wide, self.top - self.foot)
        sky = lambda u: np.select([(u >= a) & (u < b) for a, b, _ in self.steps], [y for _, _, y in self.steps], self.steps[-1][2])
        if self.rise_line:
            sky = lambda u: np.interp(u, *zip(*self.rise_line))
        turn = None if side in "NW" else self.start + w["c"]
        p = Place(side, float(w["c"]), float(self.start), turn=turn, foot=float(w["y"][0]), top=self.top, slope=sky)
        p.drift = self.look["seed"] % 977 + 40.0 * "NESW".index(side)
        p.smoke, p.runs, p.rust, p.cracks, p.words, p.repair, p.look = [], [], [], [], [], None, self.look
        p.lime, p.wide, p.crown, p.posts = [], self.wide, crown, {}
        p.salt = 1000 * "EWSN".index(side)                         # piers at the same place on two walls do not tell the same story; E, accepted by a person, keeps its own
        mid, low = self.wide / 2, float(round((self.top + self.foot) / 2))
        self.begin("wall", p, self.wide, mid, low)
        at = [self.start + self.dir * mid, low, w["c"]] if side in "NS" else [w["c"], low, self.start + self.dir * mid]
        low = ', "from": %g' % self.foot if "from" in self.look else ""
        low += ', "cover": %s' % json.dumps(self.look["cover"]) if self.cover else ""
        twins = [q for q in self.building["walls"] if q["side"] == side and abs(q["c"] - w["c"]) < 0.05]
        line = '"%s", %g' % (side, w["c"]) + (", %g, %g" % tuple(w["a"]) if len(twins) > 1 else "")      # a lower part's wall on the same line stays as it is
        self.skin = '{"set": "%s", "piece": "wall", "only": [[%s]], "at": [%g, %g, %g], "out": "%s"%s}' % (set_name(self.building["id"], self.key), line, *at, side, low)
        self.wall()

    def profile(self):
        """The top of the wall left to right: [(from, to, height)]."""
        top = float(self.w["y"][1])
        cuts = [(*self.span(a, b), float(y)) for a, b, y, _ in self.w.get("cut", [])]
        xs = sorted({0.0, self.wide} | {v for c in cuts for v in c[:2]})
        out = []
        for a, b in zip(xs, xs[1:]):
            y = min([c[2] for c in cuts if c[0] < b - 1e-6 and c[1] > a + 1e-6] + [top])
            if out and out[-1][2] == y:
                out[-1] = (out[-1][0], b, y)
            else:
                out.append((a, b, y))
        return out

    def roofline(self):
        """The underside of the arched roof over the map's x: ARCH_N straight pieces (works.json "roofs", depot6_works_roofs.gd _arch)."""
        q = next(q for q in self.building["roofs"] if q["kind"] == "arch")
        (x0, x1), y, half = q["rect"][:2], q["y"], (q["rect"][1] - q["rect"][0]) / 2
        rise = q["top"] - load("works")["roofT"] - y
        rad = (half * half + rise * rise) / (2 * rise)
        return [(x0 + (x1 - x0) * i / ARCH_N, y + np.sqrt(max(0.0, rad * rad - (half * (2 * i / ARCH_N - 1)) ** 2)) - (rad - rise)) for i in range(ARCH_N + 1)]

    def gable_arch(self):
        """look "arch": the wall goes on up into the arched roof, all in one plane; its edge is buried 4 cm in the roof. [(along, up)]."""
        line = self.roofline()
        a, b = self.w["a"]
        xs = [a] + [x for x, _ in line if a + 0.01 < x < b - 0.01] + [b]
        return sorted((self.u(x), float(np.interp(x, *zip(*line))) + 0.04) for x in xs)

    def over(self, u):
        if self.rise_line:
            return float(np.interp(u, *zip(*self.rise_line)))
        return next((y for a, b, y in self.steps if a <= u <= b), self.steps[-1][2])

    def taller(self, m):
        """Does a higher neighbour's wall go on in the same plane from this end (map metres)? Then the end is hidden."""
        return any(q["side"] == self.w["side"] and abs(q["c"] - self.w["c"]) < 0.01 and min(abs(q["a"][0] - m), abs(q["a"][1] - m)) < 0.01 and q["y"][1] > self.top
                   for b in load("works")["BUILDINGS"] for q in b["walls"])

    # -- what must stay clear
    def fits(self, u, y, w, h):
        a, b, c, d = u - w / 2 - 0.13, u + w / 2 + 0.13, y - h / 2 - 0.1, y + h / 2 + 0.1
        if a < 0.05 or b > self.wide - 0.05 or c < self.foot + 0.15 or d > min(self.over(a), self.over(b), self.over(u)) - 0.05:
            return False
        return not any(a < q[1] and b > q[0] and c < q[3] and d > q[2] for q in self.keep)

    def pipes(self):
        """Where a pipe or a walkway meets the wall."""
        out = [(*self.span(q[0], q[1]), q[2], q[3]) for q in self.w.get("free", [])]
        along, across = (0, 4) if self.w["side"] in "NS" else (4, 0)
        a0, a1 = self.w["a"]
        for q in load("works_walks")["collars"]:
            if min(abs(q[across] - self.w["c"]), abs(q[across + 1] - self.w["c"])) < 0.02 and q[along] < a1 and q[along + 1] > a0:
                out.append((*self.span(q[along], q[along + 1]), q[2], q[3]))
                self.place.rust += [(self.u(q[along] + 0.2), q[2], 1.9, 0.06), (self.u(q[along + 1] - 0.2), q[2], 1.2, 0.05)]
        return out

    def lamps(self):
        """The plates of the lamps on this wall want whole brick; their bolts bleed."""
        r, out = self.building.get("rects", [self.building.get("rect")]), []
        for q in load("lamps")["lamps"]:
            if q["id"] == self.building["id"] and q["side"] == self.w["side"] and abs(r[q.get("part", 0)]["WESN".index(q["side"])] - self.w["c"]) < 0.01:
                u = self.u(q["at"])
                out.append((u - 0.15, u + 0.15, q["y"] - 0.2, q["y"] + 0.2))
                self.place.rust += [(u - 0.07, q["y"] - 0.13, 0.42, 0.035), (u + 0.08, q["y"] - 0.13, 0.27, 0.03)]
        return out

    # -- openings
    def notches(self, y0, y1, n):
        """Bricks gone at the edges of an opening, one or two steps wide."""
        r, out = self.r, []
        for k in (0, 1):
            y = y0 + r.uniform(0.2, 0.9)
            while n > 0 and y < y1 - 0.75:
                if r.random() < 0.8:
                    a = course(y)
                    b = a + COURSE * int(r.integers(3, 6))
                    big = r.random() < 0.45
                    out.append((k, a, b, HALF * (2 if big else 1)))
                    if big and b + 0.4 < y1:
                        out.append((k, b, b + COURSE * int(r.integers(2, 5)), HALF))
                y += r.uniform(1.1, 2.6) / n
        self.hair += 0.00031
        return [(k, a + self.hair, b + self.hair, w) for k, a, b, w in out]

    def panes(self, w):
        """Letters as in depot_foundry_shapes.windows(), and tin over the lowest or topmost rows of some windows."""
        r, g = self.r, self.look["glass"]
        each = self.look.get("glass_each")                         # every window broken in its own way: its shares stand by themselves
        if each:
            g = dict(g, **each[(w.seed - self.look["seed"] - 1) % len(each)])
        rows = [[r.choice(list("gcpo"), p=[g["smashed"], g["cracked"], g["papered"], 1 - g["smashed"] - g["cracked"] - g["papered"]]) for _ in range(w.cols)] for _ in range(w.rows)]
        if r.random() < g["tin"]:
            cw, rh = (w.u1 - w.u0) / w.cols, (w.y1 - w.y0) / w.rows
            n, m, left = max(1, w.cols - 1) if w.cols <= WIDE else 3, min(2, w.rows), r.random() < 0.5
            n, m = g.get("sheet", (n, m))
            w.tin = [(-0.02 if left else (w.cols - n) * cw + 0.02, w.rows, -0.05, n * cw, m * rh + 0.05, r.uniform(-3, 3), 2 if left else 3)]
            for j in range(w.rows - m, w.rows):
                for i in range(n) if left else range(w.cols - n, w.cols):
                    rows[j][i] = "s"
        return " ".join("".join(q) for q in rows)

    def window(self, w):
        Sides.window(self, w)
        P, r = self.place, self.r
        if "stone" in self.look:                                   # some sills drip at an end, some in the middle, some hardly: no window like the next
            for _ in range(int(r.choice([0, 1, 2, 3, 4], p=[0.1, 0.2, 0.3, 0.25, 0.15]))):
                u = r.choice([w.u0 - 0.1, w.u1 + 0.1]) + r.uniform(-0.05, 0.05) if r.random() < 0.45 else r.uniform(w.u0, w.u1)
                P.runs.append((u, w.y0 - 0.1, r.uniform(0.5, 2.6), r.uniform(0.07, 0.3), r.uniform(0.6, 1.0)))
            for _ in range(int(r.integers(0, 3))):
                P.rust.append((r.uniform(w.u0, w.u1), w.y0 - 0.1, r.uniform(0.3, 1.5), r.uniform(0.03, 0.08)))
            if r.random() < 0.5:
                P.lime.append((r.uniform(w.u0, w.u1), w.y0 - 0.1, r.uniform(0.5, 1.4), r.uniform(0.08, 0.3), r.uniform(0.6, 0.9)))
            return
        P.runs += [(w.u0 - 0.02, w.y0 - 0.05, r.uniform(1.0, 2.6), 0.15, 0.95), (w.u1 + 0.05, w.y0 - 0.05, r.uniform(1.0, 3.2), 0.17, 1.0)]
        P.rust += [(w.u0 + r.uniform(0.2, 0.8) * (w.u1 - w.u0), w.y0 - 0.1, r.uniform(0.6, 1.3), 0.055)]

    def soldiers(self, w):
        """Over a band of windows, and over every window of the grey wall, no bricks on end but one long cast beam (its place in the picture: lintel() in the paint)."""
        if w.cols <= WIDE and "stone" not in self.look:
            return Sides.soldiers(self, w)
        a, b, y0, y1, o = w.u0 - 0.22, w.u1 + 0.22, w.y1, w.y1 + 2 * COURSE, dict(at=w.y1, burst=False)
        self.bar((a, y0, 0.0), (b, y1, 0.045), "lintel", "kb", dens=56, **o)
        self.quad(A(a, y0, 0.045), A(b, y0, 0.045), A(b, y0, GLASS), A(a, y0, GLASS), "lintel", 40, face=(0, -1, 0), **o)
        self.solid((a, y0, 0.0), (b, y1, 0.045))

    def glaze(self, q, i):
        lo, hi = self.span(q["at"] - q["w"] / 2, q["at"] + q["w"] / 2)
        rise = q["w"] / 2 if q.get("arch") else 0.0
        r, (pw, ph) = self.r, self.look["panes"]
        y0, y1 = float(q["sill"]), q["sill"] + q["h"] - rise
        w = Window("%s_%s%d" % (self.building["id"], self.key + "_" * (len(self.key) > 1), i), (lo + hi) / 2, float(q["w"]), y0, y1, rise, max(2, round(q["w"] / pw)), max(2, round((y1 - y0) / ph)), "", self.look["seed"] + i)
        w.panes = self.panes(w)
        w.notches = self.notches(y0, y1, 1)
        if rise:
            w.lost = tuple(int(k) for k in r.choice(np.arange(0, 8), r.integers(0, 3), replace=False))
        if w.rows > 4 and r.random() < 0.6:
            w.lone = (int(r.integers(2, w.rows - 1)),)
        a, b = -0.12, q["w"] + 0.12
        if self.look.get("sills") == "cast":                       # one cast slab, a corner of it off now and then
            w.ends = [(a, b - (r.uniform(0.05, 0.11) if r.random() < 0.4 else 0.0))]
        elif r.random() < 0.65:                                    # a brick or two of the sill gone
            m = r.uniform(0.35, 0.75) * q["w"]
            w.ends = [(a, m), (m + r.uniform(0.2, 0.32), b)]
        else:
            w.ends = [(a, b)]
        # the smoke went out where the panes are gone, most of it high up
        cw, rh = q["w"] / w.cols, (y1 - y0) / w.rows
        for j, row in enumerate(w.panes.split()):
            hit = [k for k, ch in enumerate(row) if ch == "g"]
            if hit and (j < 2 or (j == w.rows // 2 and len(hit) > 1)):
                y = y1 + rise - 0.1 if j < 2 else y1 - j * rh
                self.place.smoke.append((lo + hit[0] * cw - 0.1, lo + (hit[-1] + 1) * cw + 0.1, y, r.uniform(1.2, 2.0) if j < 2 else 0.8, r.uniform(0.75, 1.0) if j < 2 else 0.6))
        return w

    def opening(self, o):
        lo, hi = self.span(o["at"] - o["w"] / 2, o["at"] + o["w"] / 2)
        y0 = self.foot - 0.05 if o["y"] <= self.foot else float(o["y"])
        w = Window(o["kind"], (lo + hi) / 2, float(o["w"]), y0, float(o["y"] + o["top"]), 0.0, 1, 1, "o", 0)      # only its hole and the bricks gone beside it
        w.notches = self.notches(max(y0, self.foot + 0.1), w.y1, 1) if o["kind"] == "gate" else []
        w.beam = self.look.get("lintel", LINTEL)[o["kind"]]
        w.floor = y0 > self.foot
        return w

    def shown(self, u, y):
        """Is this spot of the wall in the shape, or does a lower house hide it?"""
        return y > self.foot and not any(a < u < b and c < y < d for a, b, c, d in self.cover)

    # -- the wall
    def wall(self):
        w, r, P, L = self.w, self.r, self.place, self.look
        own = (L["piers"] or {}).get("at")                         # piers of its own, up to the cornice; else one at each corner, with a head
        self.ledges = [(course(self.top - a), course(self.top - b) if b > 0.05 else self.top - PROUD, d) for a, b, d in L.get("cornice", [])]
        self.ptop = min([y for y, _, d in self.ledges if d > OUT] or [L[k]["from"] for k in ("eave", "ring") if L.get(k)] or [self.top]) if own else self.low_top - L["piers"]["under"] if L["piers"] else self.foot
        self.piers = [(self.u(m), half) for m, half in own] if own else [(HW + 0.05, HW), (self.wide - HW - 0.05, HW)]
        self.blocked = self.pipes()
        lamps = self.lamps()
        W = [self.glaze(q, i + 1) for i, q in enumerate(w.get("windows", []))]
        G = [self.opening(o) for o in w.get("openings", []) if self.shown(self.u(o["at"]), o["y"] + o["top"])]
        self.gates = G
        bands = [q[:2] for q in (L.get("belt"), L.get("cast_belt")) if q]
        self.keep = self.blocked + lamps + [(q.u0 - 0.36, q.u1 + 0.36, q.y0 - 0.2, q.y1 + q.rise + 0.35) for q in W] + [(q.u0 - 0.36, q.u1 + 0.36, q.y0 - 0.2, q.y1 + q.beam + 0.05) for q in G]
        self.keep += [(0.0, 0.7, 0.0, self.ptop + 0.35), (self.wide - 0.7, self.wide, 0.0, self.ptop + 0.35)] + [(0.0, self.wide, *q) for q in bands]
        self.keep += [(a - 0.05, b + 0.05, y - 0.5, y) for a, b, y in self.steps]
        if own:
            self.keep += [(x - h - 0.03, x + h + 0.03, 0.0, self.top) for x, h in self.piers]
        if "stone" in L:                                           # calm brick over a gate: its number is painted there
            self.keep += [(q.u0 - 0.36, q.u1 + 0.36, q.y1, P.crown) for q in G if q.name == "gate"]
        if L.get("ring"):
            self.keep.append((0.0, self.wide, L["ring"]["from"] - 0.1, L["ring"]["to"] + 0.15))
        self.keep += [(a - 0.1, b + 0.1, c, d + 0.4) for a, b, c, d in self.cover]
        self.keep += [(0.0, self.wide, self.ledges[0][0], self.top)] if self.ledges else []
        if "letters" in L:
            for t in L["letters"] if isinstance(L["letters"], list) else [L["letters"]]:
                for text, y, size, width in t["lines"]:
                    n = paint.length(text) * size
                    P.words.append((text, self.u(t["at"]) - n / 2, y, size, width))
                    self.keep.append((self.u(t["at"]) - n / 2 - 0.05, self.u(t["at"]) + n / 2, y - 1.5 * size, y + 0.35 * size))
        if L.get("eave"):
            self.keep.append((0.0, self.wide, L["eave"]["from"] - 0.1, self.top))
        slabs = self.slabs() if len(self.steps) > 1 else []        # where water gets in decides where bricks fall
        caps = self.fallen()
        line = [(0.0, self.steps[0][2] + self.lid)]
        for (_, b, y), (_, _, v) in zip(self.steps, self.steps[1:]):         # the risers too stand a hair out of the strip behind
            e = b - PROUD if v > y else b + PROUD
            line += [(e, y + PROUD), (e, v + PROUD)]
        self.line = self.rise_line or line + [(self.wide, self.steps[-1][2] + self.lid)]
        foot = self.foot - 0.07 if self.foot <= 0 else self.foot
        self.bay(self.sole(foot) + self.line[::-1], (-1 / 32, self.wide + 1 / 32, foot - 0.03, self.top + 1 / 16), W + G, caps, W, works=True)
        self.pictures[-1][1](lambda tri: None)                     # fails now, not after the painting, if this seed makes a face that cannot be cut
        for q in G:
            self.gateway(q)
        for q in W:
            self.window(q)
        for i, (x, half) in enumerate(self.piers if own and "cast" in L["piers"] else ()):
            self.post(i, x, half, float(L["piers"]["cast"]))
        for i, (x, half) in enumerate(self.piers if own and "cast" not in L["piers"] else ()):
            low = max([self.foot] + [d for a, b, _, d in self.cover if a < x < b])
            spots, y = [], low + r.uniform(0.3, 1.0)
            while y < self.ptop - 0.9:
                spots.append((int(r.integers(0, 2)), y, int(r.integers(3, 8))))
                y += r.uniform(1.3, 3.4)
            if half == HW and low <= 0:
                self.pilaster(i, x, self.ptop, spots)
            else:
                self.slim(i, x, half, low, spots)
            for k in (-1, 1):
                if r.random() < 0.6 and 0.2 < x + k * (half + 0.15) < self.wide - 0.2:
                    P.runs.append((x + k * (half + 0.15), self.ledges[0][0], r.uniform(2.5, 7.0), 0.2, 1.0))
        for i, (x, _) in enumerate(self.piers if L["piers"] and not own else ()):
            spots, y = [], self.foot + r.uniform(0.3, 1.0)
            while y < self.ptop - 0.9:
                spots.append((int(r.integers(0, 2)), y, int(r.integers(3, 8))))
                y += r.uniform(1.6, 3.6)
            self.pilaster(i, x, self.ptop, spots)
            self.head(x, broken=i == int(L["seed"]) % 2)
            P.runs.append((x + (0.45 if i == 0 else -0.45), self.ptop, r.uniform(3.5, 7.0), 0.2, 1.0))
        self.edges()
        self.coping(slabs)
        if L["teeth"]:
            self.teeth()
        self.cornice()
        if L.get("belt"):
            self.belt()
        if "cast_belt" in L:
            self.cast_belt(*L["cast_belt"])
        if L.get("eave"):
            self.eave(**{"y0": L["eave"]["from"], "d": L["eave"]["out"]})
        if L.get("ring"):
            self.ring(L["ring"]["from"], L["ring"]["to"], L["ring"]["out"])
        if "stone" in L:                                           # the water from the roof stops short over a gate, for its number
            dry = lambda u, y: any(q.name == "gate" and q.u0 - 0.15 < u < q.u1 + 0.15 and y > q.y1 + q.beam for q in G)
            P.runs = [(u, y, min(n, 0.3), *q) if dry(u, y) else (u, y, n, *q) for u, y, n, *q in P.runs]
            P.lime = [q for q in P.lime if not dry(q[0], q[1])]
        self.cracks(G)
        P.smoke = [(*q[:4], q[4] * L["soot"]) for q in P.smoke]

    def sole(self, foot):
        """The lower edge of the wall from left to right, over what a lower house covers from one end."""
        out = [(0.0, foot), (self.wide, foot)]
        for a, b, _, y in self.cover:
            assert (a < 1e-6) != (b > self.wide - 1e-6), "a cover begins at one end of the wall"
            out = [(0.0, y), (b, y), (b, foot), out[1]] if a < 1e-6 else [out[0], (a, foot), (a, y), (self.wide, y)]
        return out

    # -- cast concrete: piers and the beam under the roof (look "piers" cast, look "eave")
    def chips(self, a0, a1, every, most):
        """A corner knocked off here and there: [(how far along, how deep)], from end to end."""
        r, out = self.r, [(a0, 0.0)]
        a = a0 + r.uniform(0.15, every)
        while a < a1 - 0.7:
            n, g = r.uniform(0.07, 0.38), r.uniform(0.25, 1.0) * most
            out += [(a, 0.0), (a + n * r.uniform(0.15, 0.4), g), (a + n * r.uniform(0.55, 0.85), g * r.uniform(0.5, 1.0)), (a + n, 0.0)]
            a += n + r.uniform(0.3, 1.7) * every
        return out + [(a1, 0.0)]

    def bevel(self, emit, line, at, out, d):
        """The broken faces along a chipped corner: at(along, how deep) = its point in the picture, out = which way the other face looks."""
        F, n = self.F, (out + A(0, 0, 1)) / np.sqrt(2)
        for (a, g), (b, h) in zip(line, line[1:]):
            P = [(F.flat(*at(s, q), d - k), n, at(s, q)) for s, q, k in ((a, g, 0), (b, h, 0), (b, 0, h), (a, 0, g))]
            emit([P[0], P[1], P[2]])
            emit([P[0], P[2], P[3]])

    def post(self, i, x, half, d):
        """A slim cast pier, its corners chipped; in the deep chips the iron shows. At a corner of the building it goes round the end of the
        pier on the wall along z: one post, not two with a notch between them."""
        low = max([self.foot] + [q for a, b, _, q in self.cover if a < x < b])
        r, F, y0, y1, x0, x1 = self.r, self.F, low - 0.05 if low <= 0 else low, self.ptop, x - half, x + half
        for u, s in ((0.0, -1), (self.wide, 1)):
            if abs(x + s * half - u) < 0.01 and self.w["side"] in "NS" and self.post_round(u):
                x0, x1 = (x0 - d, x1) if s < 0 else (x0, x1 + d)
                q = sorted((u, u + s * d))
                self.quad(A(q[1], y1, 0), A(q[0], y1, 0), A(q[0], y0, 0), A(q[1], y0, 0), "under", 24, face=(0, 0, -1))      # seen through the chips of the other one
        self.place.posts[round(float(x0), 2)] = (2 * half if x1 - x0 < 2 * half + 0.01 else x1 - x0, low)
        lo, hi = self.chips(y0, y1, 1.3, 0.065), self.chips(y0, y1, 1.3, 0.065)
        spots = [(x + r.uniform(-0.5, 0.5) * half, r.uniform(low + 0.7, y1 - 0.9), r.uniform(0.05, 0.10), r.uniform(0.08, 0.26)) for _ in range(int(r.choice([0, 1, 2], p=[0.35, 0.4, 0.25])))]

        def mesh(emit):
            self.plate(emit, F, [(x1 - g, y) for y, g in hi] + [(x0 + g, y) for y, g in lo[::-1]], [], [], d)
            self.bevel(emit, lo, lambda y, g: (x0 + g, y), A(-1, 0, 0), d)
            self.bevel(emit, hi, lambda y, g: (x1 - g, y), A(1, 0, 0), d)
        self.face(F, (x0, x1, y0 - 1 / 64, y1), "post", mesh, d, x0=x0, lo=lo, hi=hi, across=self.place.posts[round(float(x0), 2)][0], spots=spots)
        for line, u, s in ((lo, x0, 1), (hi, x1, -1)):
            self.sheet([[A(u, y, 0.0) for y, _ in line[::-1]], [A(u, y, d - g) for y, g in line[::-1]]], "post", (-s, 0, 0), 48, x0=x0)
            for (a, g), (b, h) in zip(line[1::4], line[4::4]):
                deep = max(q for y, q in line if a <= y <= b)
                if deep > 0.045:
                    v = sorted((u + s * 0.012, u + s * 0.026))
                    self.bar((v[0], a + 0.1 * (b - a), d - 0.027), (v[1], b - 0.1 * (b - a), d - 0.013), "iron", "ktb", dens=40)
                    self.place.rust.append((u - s * 0.03, a, r.uniform(0.4, 1.2), 0.04))
        self.solid((x0, y0, 0.0), (x1, y1, d - 0.01))

    def post_round(self, u):
        """Does a cast pier stand at the same corner on the wall round it?"""
        m = self.start + self.dir * u
        for k, look in load("works_looks")[self.building["id"]]["walls"].items():
            w, q = find(self.building["walls"], k), look.get("piers") or {}
            if (w["side"] in "EW") != (self.w["side"] in "EW") and abs(w["c"] - m) < 0.01 and "cast" in q and any(abs(abs(a - self.w["c"]) - h) < 0.01 for a, h in q["at"]):
                return True
        return False

    def ring(self, y0, y1, d):
        """The cast beam tying the end of the hall together where the arch begins: it meets the eave beams of the long walls round both
        corners and goes over their ends. Cast in lengths like them; its top is sloped to shed the rain."""
        r, P, F = self.r, self.place, self.F
        a, b = -d - 0.005, self.wide + d + 0.005
        n = max(2, round((b - a) / 4.4))
        us = [a] + [a + (b - a) * (i + r.uniform(-0.16, 0.16)) / n for i in range(1, n)] + [b]
        line, spots = self.chips(a, b, 2.2, 0.06), [(r.uniform(0.5, self.wide - 0.5), y0 + r.uniform(0.08, 0.22), r.uniform(0.10, 0.24), r.uniform(0.05, 0.09)) for _ in range(3)]
        for p, q in zip(us, us[1:]):
            e, depth = d - r.uniform(0.0, 0.012), lambda u: float(np.interp(u, *zip(*line)))
            part = [(p, depth(p))] + [v for v in line if p < v[0] < q] + [(q, depth(q))]

            def mesh(emit, part=part, p=p, q=q, e=e):
                self.plate(emit, F, [(u, y0 + g) for u, g in part] + [(q, y1), (p, y1)], [], [], e)
                self.bevel(emit, part, lambda u, g: (u, y0 + g), A(0, -1, 0), e)
            o = dict(joints=us[1:-1])
            self.face(F, (p, q, y0, y1), "eave", mesh, e, lo=part, spots=spots, **o)
            self.sheet([[A(u, y0, e - g) for u, g in part], [A(u, y0, 0.0) for u, _ in part]], "eave", (0, -1, 0), 40, **o)
            self.quad(A(p, y1 + 0.06, 0), A(q, y1 + 0.06, 0), A(q, y1, e), A(p, y1, e), "sill", 32, face=(0, 1, 0.2))
            for u, s in ((p, -1), (q, 1)):
                self.quad(A(u, y1 + 0.06, 0), A(u, y1, e), A(u, y0, e), A(u, y0, 0), "eave", 40, face=(s, 0, 0), **o)
        for p, q in ((a, 0.0), (self.wide, b)):                    # the ends that stand free of the wall, seen from round the corner
            self.quad(A(q, y1 + 0.06, 0), A(p, y1 + 0.06, 0), A(p, y0, 0), A(q, y0, 0), "under", 24, face=(0, 0, -1))
        self.solid((a, y0, 0.0), (b, y1, d - 0.02))
        for u in us[1:-1]:
            P.runs.append((u, y0, r.uniform(1.2, 5.0), r.uniform(0.12, 0.26), 1.0))
        u = r.uniform(0.3, 2.0)
        while u < self.wide - 0.3:
            P.runs.append((u, y0, r.uniform(0.3, 1.0) * r.choice([1.0, 1.0, 3.5]), r.uniform(0.06, 0.24), r.uniform(0.55, 1.0)))
            if r.random() < 0.3:
                P.lime.append((u + r.uniform(-0.6, 0.6), y0, r.uniform(0.3, 1.1), r.uniform(0.07, 0.2), 0.8))
            u += r.uniform(0.4, 2.9)

    def under_roof(self, d):
        """How high the underside of the arched roof hangs d in front of the wall (works.json "roofs", depot6_works_roofs.gd _arch)."""
        q = next(q for q in self.building["roofs"] if q["kind"] == "arch")
        (x0, x1), y, half = q["rect"][:2], q["y"], (q["rect"][1] - q["rect"][0]) / 2
        rise = q["top"] - load("works")["roofT"] - y
        rad, step = (half * half + rise * rise) / (2 * rise), (x1 - x0) / ARCH_N
        over = (x1 - self.w["c"] if self.w["side"] == "E" else self.w["c"] - x0) - d
        return y + (np.sqrt(rad * rad - (half - step) ** 2) - (rad - rise)) * over / step

    def eave(self, y0, d):
        """The cast beam the roof lies on, in lengths a hair out of line with each other. Its top is buried 4 cm in the roof: no gap, no two
        faces in one plane; its back closes the slit over the wall's top, seen from inside."""
        r, P, F = self.r, self.place, self.F
        a, b = -0.04, self.wide + 0.04
        n = max(2, round((b - a) / 4.4))
        us = [a] + [a + (b - a) * (i + r.uniform(-0.16, 0.16)) / n for i in range(1, n)] + [b]
        back = self.under_roof(0) + 0.04
        line, spots = self.chips(a, b, 2.2, 0.06), [(r.uniform(0.5, self.wide - 0.5), y0 + r.uniform(0.08, 0.22), r.uniform(0.10, 0.24), r.uniform(0.05, 0.09)) for _ in range(5)]
        for p, q in zip(us, us[1:]):
            e = d - r.uniform(0.0, 0.012)
            depth = lambda u: float(np.interp(u, *zip(*line)))
            part = [(p, depth(p))] + [v for v in line if p < v[0] < q] + [(q, depth(q))]
            top = self.under_roof(e) + 0.04

            def mesh(emit, part=part, p=p, q=q, e=e, top=top):
                self.plate(emit, F, [(u, y0 + g) for u, g in part] + [(q, top), (p, top)], [], [], e)
                self.bevel(emit, part, lambda u, g: (u, y0 + g), A(0, -1, 0), e)
            o = dict(joints=us[1:-1])
            self.face(F, (p, q, y0, top), "eave", mesh, e, lo=part, spots=spots, **o)
            self.sheet([[A(u, y0, e - g) for u, g in part], [A(u, y0, 0.0) for u, _ in part]], "eave", (0, -1, 0), 40, **o)
            for u, s in ((p, -1), (q, 1)):
                self.quad(A(u, back, 0), A(u, top, e), A(u, y0, e), A(u, y0, 0), "eave", 40, face=(s, 0, 0), **o)
        self.quad(A(b, back, PROUD), A(a, back, PROUD), A(a, self.top - 0.05, PROUD), A(b, self.top - 0.05, PROUD), "under", 16, face=(0, 0, -1))
        self.quad(A(0, self.top - PROUD, REACH), A(self.wide, self.top - PROUD, REACH), A(self.wide, self.top - PROUD, 0), A(0, self.top - PROUD, 0), "under", 16, face=UP)
        self.solid((a, y0, 0.0), (b, self.top, d - 0.02))
        for u in us[1:-1]:                                         # the rain comes through at every joint, and where it finds a way between
            P.runs.append((u, y0, r.uniform(1.2, 5.5), r.uniform(0.12, 0.26), 1.0))
        u = r.uniform(0.3, 2.0)
        while u < self.wide - 0.3:
            P.runs.append((u, y0, r.uniform(0.3, 1.0) * r.choice([1.0, 1.0, 3.5]), r.uniform(0.06, 0.24), r.uniform(0.55, 1.0)))
            if r.random() < 0.3:
                P.lime.append((u + r.uniform(-0.6, 0.6), y0, r.uniform(0.3, 1.1), r.uniform(0.07, 0.2), 0.8))
            u += r.uniform(0.4, 2.9)

    def slim(self, i, x, half, low, spots):
        """A pier of another width, or one that begins over a lower roof. Its broken corners go right back to the wall."""
        F, foot = self.F, low - 0.05 if low <= 0 else low
        sides = {0: [(x - half, foot)], 1: [(x + half, foot)]}
        for k, y, n in spots:
            y0, y1, g = course(y), course(y) + n * COURSE, (1 - 2 * k) * min(HALF * 0.75, half * 0.8)
            e = sides[k][0][0]
            if y0 > sides[k][-1][1] + COURSE and y1 < self.ptop - COURSE:
                sides[k] += [(e, y0), (e + g, y0), (e + g, y1), (e, y1)]
        left, right = [sides[k] + [(sides[k][0][0], self.ptop)] for k in (0, 1)]

        def mesh(emit):
            self.plate(emit, F, right + left[::-1], [], [], OUT)
            for line in (left, right[::-1]):
                for a, b in zip(line, line[1:]):
                    self.fold(emit, a, b, OUT)
        # the picture is wider than the pier: its sides are painted with the bricks next to it
        self.face(F, (x - half - 0.26, x + half + 0.26, foot - 1 / 64, self.ptop), "pier", mesh, OUT, pier=i, caps=[], windows=[])
        self.solid((x - half, foot, 0.0), (x + half, self.ptop, OUT - 0.01))

    def cornice(self):
        """Straight courses under a flat roof, each further out than the one below (look "cornice"): [from, to (m under the top), how far out].
        What stands out less than the piers runs from pier to pier. Round a corner the walls along z go on over the end of those along x.
        look "cornice_gaps": the share of its weak spots where bricks are gone; default none (from below they read as black holes): there the
        damp still runs down."""
        r, P, round_ = self.r, self.place, self.w["side"] in "EW"
        for y0, y1, d in self.ledges:
            e = d if round_ else 0.0
            spans, whole = [(-e, self.wide + e)], d > OUT or not self.look["piers"]
            if not whole:
                xs = [v for x, h in sorted(self.piers) for v in (x - h, x + h)]
                spans = [q for q in zip(xs[1::2], xs[2::2]) if q[1] - q[0] > 0.1]
            for a, b in spans:
                holes, u = [], a + r.uniform(0.8, 3.0)
                while u < b - 1.2 and y1 < self.top - 0.05:        # the topmost course carries the roof and is whole
                    n = 0.25 * int(r.integers(1, 5))
                    if self.look.get("cornice_gaps") and r.random() < self.look["cornice_gaps"]:
                        holes.append((u, u + n))
                    P.runs.append((u + n / 2, y0, r.uniform(1.4, 5.0), 0.2, 1.0))
                    u += n + r.uniform(1.8, 5.5)
                for p, q in zip([a] + [h[1] for h in holes], [h[0] for h in holes] + [b]):
                    self.course(p, q, y0, y1, d, a, b, hidden=() if whole and round_ else (a, b))
                self.solid((a, y0, 0.0), (b, y1, d - 0.01))

    def fallen(self):
        """Patches where bricks fell out: most at the foot (frost, splashes) and high up (rain); and one stretch laid again."""
        r, P = self.r, self.place
        lowest = lambda: r.uniform(0.5, 0.95) + self.foot
        for _ in range(60):
            u, y = r.uniform(1.0, self.wide - 1.0), r.uniform(self.foot + 1.2, self.foot + 4.0)
            if self.fits(u, y, 1.5, 1.3):
                P.repair = (u - 0.75, u + 0.75, y - 0.65, y + 0.65)
                self.keep.append(P.repair)
                break
        out, want = [], int(round(self.look["gone"] * self.wide * (self.top - self.foot) / 10))
        for _ in range(4000):
            if len(out) >= want:
                break
            k = r.random()
            u = r.uniform(0.7, self.wide - 0.7)
            y = lowest() if k < 0.3 else self.over(u) - r.uniform(0.7, 1.8) if k < 0.6 else r.uniform(self.foot + 1, self.over(u))
            w = 0.35 + 1.75 * r.random() ** 2.2                       # many small ones, a few large
            h = w * r.uniform(0.55, 1.0) + 0.1
            if self.fits(u, y, w, h):
                # a hair off the brick grid, each its own: corners exactly in line with each other are more than triangles() can take
                du, dy = 0.00037 * (len(out) + 1), 0.00023 * (len(out) + 1)
                out.append(([(p + du, q + dy) for p, q in patch(r, u, y, w, h, u - w / 2 - 0.1, u + w / 2 + 0.1)], -float(r.choice([0.04, 0.05, 0.06]))))
                self.keep.append((u - w / 2 - 0.5, u + w / 2 + 0.5, y - h / 2 - 0.5, y + h / 2 + 0.5))
        return out

    def gateway(self, w):
        """The sides of a gate or door up to where the game's strip begins, and a cast concrete beam over it: its skin has burst off the iron."""
        g0, g1, top, r = w.u0, w.u1, w.y1, self.r
        gate = w.name == "gate"
        for k, u in ((0, g0), (1, g1)):
            y, cuts = w.y0, sorted([q for q in w.notches if q[0] == k], key=lambda q: q[1])
            for b, f in [s for q in cuts for s in ((q[1], 0.0), (q[2], -0.07))] + [(top, 0.0)]:
                if b - y > 1e-6:
                    P = [A(u, b, REACH), A(u, b, f), A(u, y, f), A(u, y, REACH)]
                    self.quad(*(P if k else P[::-1]), "jamb", DENS, face=(1 - 2 * k, 0, 0), foot=w.y0)
                y = b
        if w.floor:
            self.quad(A(g0, w.y0, REACH), A(g1, w.y0, REACH), A(g1, w.y0, 0), A(g0, w.y0, 0), "bed", DENS, face=UP)
        a, b, h, o = g0 - 0.3, g1 + 0.3, w.beam, dict(at=top, burst=gate)
        self.bar((a, top, 0.0), (b, top + h, 0.045), "lintel", "kb", dens=56, **o)
        self.quad(A(a, top, 0.045), A(b, top, 0.045), A(b, top, REACH), A(a, top, REACH), "lintel", 40, face=(0, -1, 0), **o)
        self.solid((a, top, 0.0), (b, top + h, 0.045))
        if gate and "stone" not in self.look:                      # the bare iron
            for x0, x1, t in ((0.12, 0.42, 0.6), (0.68, 0.86, -2.2)):
                self.block(self.F, g0 + (x0 + x1) / 2 * (g1 - g0), top + 0.05, 0.045, (x1 - x0) * (g1 - g0), 0.022, 0.018, "iron", tilt=t, dens=32)
        self.place.smoke.append((g0 - 0.1, g1 + 0.1, top + h - 0.12, 3.4 if gate else 1.2, 1.0 if gate else 0.6))
        self.place.rust += [(a + 0.05, top + 0.05, r.uniform(1.0, 1.8), 0.05), (b - 0.04, top + 0.05, r.uniform(0.6, 1.6), 0.05)]

    def head(self, x, broken):
        """A concrete slab on a pier, sloped to shed the rain."""
        a, b, y, z = max(x - 0.33, 0.01), min(x + 0.33, self.wide - 0.01), self.ptop, OUT + 0.03
        c = b - 0.2 if broken else b
        self.quad(A(a, y + 0.1, z), A(c, y + 0.1, z), A(c, y - 0.004, z), A(a, y - 0.004, z), "coping", 48)
        self.quad(A(a, y + 0.26, 0), A(c, y + 0.26, 0), A(c, y + 0.1, z), A(a, y + 0.1, z), "coping", 48, face=(0, 1, 0.6))
        self.quad(A(a, y - 0.004, z), A(c, y - 0.004, z), A(c, y - 0.004, 0), A(a, y - 0.004, 0), "coping", 32, face=(0, -1, 0))
        for u, s in ((a, -1), (c, 1)):
            self.sheet([[A(u, y + 0.26, 0), A(u, y + 0.1, z)], [A(u, y - 0.004, 0), A(u, y - 0.004, z)]], "coping", (s, 0, 0), 40)
        self.quad(A(x - HW, y - 0.002, 0), A(x + HW, y - 0.002, 0), A(x + HW, y - 0.002, OUT), A(x - HW, y - 0.002, OUT), "bed", 40, face=UP)
        self.solid((a, y, 0.0), (c, y + 0.2, z))

    def edges(self):
        """Both ends of the wall, where the wall round the corner is still an old box (one with a shape of its own covers them), as thick as the
        shape; over that wall's top as thick as the whole wall. And the risers and tops of the steps."""
        axis = lambda w: w["side"] in "NS"
        for u, s, m in ((0.0, -1, self.start), (self.wide, 1, self.start + self.dir * self.wide)):
            if self.butts[int(s > 0)]:
                continue
            near = [w for w in self.building["walls"] if axis(w) != axis(self.w) and abs(w["c"] - m) < 0.01 and w["a"][0] - 0.01 <= self.w["c"] <= w["a"][1] + 0.01]
            top = self.over(u) + self.lid
            other = min(top, near[0]["y"][1]) if near else top
            mate = [lowest for w, lowest in self.mates if near and w is near[0]]
            if mate and self.w["side"] in "EW" and self.post_round(u):      # behind the other wall's corner pier the end stays: it closes the pier's chips
                mate = []
            low = max([self.foot] + [d for a, b, _, d in self.cover if a - 0.01 < u < b + 0.01])
            parts = [(low - 0.07 if low <= 0 else low, mate[0] if mate else other, REACH, 0.0)] if not mate or mate[0] else []
            if top - other > 0.05:
                parts.append((other, top, THICK, PROUD))
                q = sorted((u, u - s * 0.2))
                back = [A(q[0], top, THICK - PROUD), A(q[1], top, THICK - PROUD), A(q[1], other, THICK - PROUD), A(q[0], other, THICK - PROUD)]
                self.quad(*back[::-1], "worn", 32, face=(0, 0, -1))
            for y0, y1, back, d in parts:
                P = [A(u + s * d, y1, back), A(u + s * d, y1, 0), A(u + s * d, y0, 0), A(u + s * d, y0, back)]
                self.quad(*(P if s < 0 else P[::-1]), "worn", DENS, face=(s, 0, 0))
        for p, q in zip(self.line, self.line[1:]):
            if abs(p[0] - q[0]) < 1e-6:                            # a riser looks to where the wall is lower
                s = -1 if q[1] > p[1] else 1
                lo, hi = sorted((p[1], q[1]))
                P = [A(p[0], hi, THICK), A(p[0], hi, 0), A(p[0], lo, 0), A(p[0], lo, THICK)]
                self.quad(*(P if s < 0 else P[::-1]), "worn", DENS, face=(s, 0, 0))
            elif self.lid > 0:
                self.quad(A(p[0], p[1], THICK), A(q[0], q[1], THICK), A(q[0], q[1], 0), A(p[0], p[1], 0), "bed", DENS, face=UP)

    def slabs(self):
        """The coping: [(from, to, higher at its right end, how far out)], each slab with its own fate. Water runs down under every joint."""
        r, out, P = self.r, [], self.place
        for i, (a, b, y) in enumerate(self.steps):
            left = self.steps[i - 1][2] if i else 0.0
            right = self.steps[i + 1][2] if i + 1 < len(self.steps) else 0.0
            over = lambda end: 0.0 if end and self.butts[0 if end < 0 else 1] else 0.08
            x0 = a - over(-1 if i == 0 else 0) if left < y else a + PROUD + 0.004
            x1 = b + over(1 if i + 1 == len(self.steps) else 0) if right < y else b - PROUD - 0.004
            n = max(1, round((x1 - x0) / r.uniform(1.0, 1.7)))
            xs = [x0] + [x0 + (x1 - x0) * (k + r.uniform(-0.12, 0.12)) / n for k in range(1, n)] + [x1]
            for p, q in zip(xs, xs[1:]):
                P.runs.append((p + 0.05, y - 0.08, r.uniform(1.6, 5.6), r.uniform(0.17, 0.26), 1.0))
                k = r.random()
                if k < self.look["coping"]["gone"]:                # bricks still stuck in the mortar
                    P.runs.append(((p + q) / 2, y - 0.02, r.uniform(4.0, 6.0), 0.34, 1.0))
                    for _ in range(3):
                        u, h = r.uniform(p + 0.15, q - 0.15), r.choice([0.07, 0.07, 0.14])
                        self.bar((u - 0.1, y + PROUD, -0.3), (u + 0.1, y + PROUD + h, -0.02), "bed", "b")
                    continue
                if k > 0.85 and q - p > 0.7:                       # a corner off
                    q -= r.uniform(0.25, 0.45)
                slid = k > 0.7
                out.append((p + 0.012, q - 0.012, y, r.uniform(-0.05, 0.05) if slid else r.uniform(-0.015, 0.015), 0.09 + (r.uniform(0.04, 0.10) if slid else r.uniform(-0.015, 0.0))))
        return out

    def coping(self, slabs):
        back, t, k = THICK - 0.06, self.look["coping"]["t"], 0.03          # the top falls k to the front
        for a, b, y, tilt, z in slabs:
            y += PROUD + 0.002
            ya, yb = y + max(0.0, -tilt), y + max(0.0, tilt)
            self.quad(A(a, ya + t - k, z), A(b, yb + t - k, z), A(b, yb, z), A(a, ya, z), "coping", 52)
            self.quad(A(a, ya + t, back), A(b, yb + t, back), A(b, yb + t - k, z), A(a, ya + t - k, z), "coping", 40, face=UP)
            self.quad(A(b, yb + t, back), A(a, ya + t, back), A(a, ya, back), A(b, yb, back), "coping", 32, face=(0, 0, -1))
            self.quad(A(a, ya, z), A(b, yb, z), A(b, yb, back), A(a, ya, back), "coping", 32, face=(0, -1, 0))
            for u, v, s in ((a, ya, -1), (b, yb, 1)):
                P = [A(u, v + t, back), A(u, v + t - k, z), A(u, v, z), A(u, v, back)]
                self.quad(*(P if s < 0 else P[::-1]), "coping", 40, face=(s, 0, 0))
            self.solid((a, y, 0.0), (b, y + t, z))

    def teeth(self):
        """Under the top a row of bricks set out like teeth, some fallen, some broken in half."""
        r, every = self.r, self.look["teeth"]
        gap = 0
        for a, b, y in self.steps:
            y1 = course(y - 0.24)
            n = int((b - a - 0.18) / every)
            for i in range(n):
                u = a + (b - a - (n - 1) * every - 0.125) / 2 + i * every
                gap = gap - 1 if gap > 0 else (int(r.integers(1, 4)) if r.random() < 0.09 else 0)      # they fall in runs
                if gap:
                    continue
                h = COURSE if r.random() < 0.08 else 2 * COURSE
                self.bar((u, y1 - h, 0.0), (u + 0.125, y1, 0.07), "tooth", "kb")
                self.quad(A(u, y1 - h, 0.07), A(u + 0.125, y1 - h, 0.07), A(u + 0.125, y1 - h, 0), A(u, y1 - h, 0), "under", 32, face=(0, -1, 0))
            self.solid((a, y1 - 0.2, 0.0), (b, y1, 0.05))

    def belt(self):
        """The band between the piers; it stops at windows, beams and pipes. look "belt_gaps": the share of its weak spots where a stretch of
        bricks is gone; default none (from below they read as black holes): there the damp still runs down. What the share decides is drawn
        apart from the wall's own numbers, which stay the same with and without it: nothing else on the wall moves."""
        r, (y0, y1), P = self.r, self.look["belt"], self.place
        share, lot = self.look.get("belt_gaps", 0), np.random.default_rng([*self.SEED, 517])
        if y0 < self.foot:
            return
        piers = sorted(self.piers)
        ends = (round(piers[0][0] + piers[0][1], 6), round(piers[-1][0] - piers[-1][1], 6))
        stops = [(q.u0, q.u1) for q in self.windows_and_gates() if q.y0 - 0.15 < y1 and q.y1 + q.rise + getattr(q, "beam", 0.3) > y0] + [q[:2] for q in self.blocked + self.cover if q[2] - 0.05 < y1 and q[3] + 0.05 > y0]
        stops += [(x - h, x + h) for x, h in piers[1:-1]]
        x, runs = ends[0], []
        for a, b in sorted(stops) + [(ends[1], ends[1])]:
            if a - x > 0.3:
                runs.append((x, a))
            x = max(x, b)
        for a, b in runs:
            holes, u = [], a + r.uniform(0.6, 2.0)
            while u < b - 0.9:
                holes.append((u, u + r.uniform(0.25, 0.7)))
                P.runs.append((sum(holes[-1]) / 2, y0, r.uniform(2.5, 4.8), 0.22, 1.0))
                u = holes[-1][1] + r.uniform(1.4, 3.2)
            deep = [r.random() < 0.6 for _ in holes]                # gone in the lower course too
            gone = [(q, d) for q, d in zip(holes, deep) if lot.random() < share]
            self.band(a, b, y0, y1, y0 + 0.12, [q for q, _ in gone], [(p + 0.08, q - 0.08) for (p, q), d in gone if d], (0.05, 0.1), hidden=[*ends, *(v for x, h in piers[1:-1] for v in (x - h, x + h))])
            r.uniform(size=len(holes) - len(gone))                 # band() draws once per piece: as many as with every gap

    def cast_belt(self, y0, y1, d):
        """A plain cast concrete belt along the whole wall, whole from end to end (a gap looks like a black hole from below). Round a corner
        the wall along z goes on over the end of the one along x; against a pier of the neighbour in the same plane it stops a hair short."""
        r, P, along_z, k = self.r, self.place, self.w["side"] in "EW", 0.03
        reach = [d if along_z and self.mates_at(m) else (0.045 if self.butts[i] else 0.0) for i, m in enumerate((self.start, self.start + self.dir * self.wide))]
        a, b = -reach[0], self.wide + reach[1]
        n = max(2, round((b - a) / 1.7))
        us = [a] + [a + (b - a) * (i + r.uniform(-0.1, 0.1)) / n for i in range(1, n)] + [b]
        row = lambda y, z, wob: [A(u, y + (r.uniform(-wob, wob) if 0 < i < n else 0.0), z) for i, u in enumerate(us)]
        back, top, low, under = row(y1, 0.0, 0), row(y1 - k, d, 0.004), row(y0, d, 0.004), row(y0, 0.0, 0)
        o = dict(at=y0, burst=False)
        self.sheet([back, top], "sill" if "stone" in self.look else "coping", (0, 1, 0.3), 40)
        self.sheet([top, low], "lintel", (0, 0, 1), 56, **o)
        self.sheet([low, under], "lintel", (0, -1, 0), 32, **o)
        for u, s, i in ((a, -1, 0), (b, 1, -1)):
            q = [back[i], top[i], low[i], under[i]]
            self.quad(*(q if s < 0 else q[::-1]), "lintel", 40, face=(s, 0, 0), **o)
        self.solid((a, y0, 0.0), (b, y1 - k, d - 0.01))
        for y, long in ((y0, 3.2), (self.top, 1.0)):               # the wet runs down under it, and a little under the eave
            u = r.uniform(0.3, 1.0)
            while u < self.wide - 0.2:
                if r.random() < 0.8:
                    P.runs.append((u, y, r.uniform(0.35, 1.0) * long, r.uniform(0.13, 0.24), r.uniform(0.7, 1.0)))
                u += r.uniform(0.5, 1.5)

    def mates_at(self, m):
        """Has the wall round this corner (map metres) a shape of its own?"""
        return any(w["side"] in "NS" and abs(w["c"] - m) < 0.01 for w, _ in self.mates)

    def windows_and_gates(self):
        return [w for _, _, w in self.glazed] + self.gates

    def cracks(self, gates):
        """One crack climbs from the corner of a gate, one comes down from the top."""
        r, P = self.r, self.place
        if "stone" in self.look:                                   # the ground gave way: from the corner of two windows down to the foot
            for k in r.choice(len(self.glazed), min(2, len(self.glazed)), replace=False):
                w = self.glazed[int(k)][2]
                u, y, pts = w.u0 + r.uniform(0.1, 0.9) * (w.u1 - w.u0), w.y0 - 0.1, []
                while y > self.foot - 0.1:
                    pts.append((u, y))
                    u, y = u + r.uniform(-0.3, 0.3), y - r.uniform(0.2, 0.45)
                P.cracks.append((pts, 0.034))
            return
        for q in gates:
            if q.name == "gate":
                k = 1 if r.random() < 0.5 else -1
                u, y, pts = (q.u1 if k > 0 else q.u0) + 0.15 * k, q.y1 + q.beam, []
                while y < q.y1 + 3.6:
                    pts.append((u, y))
                    u, y = u + r.uniform(-0.22, 0.26) * k, y + r.uniform(0.3, 0.55)
                P.cracks.append((pts, 0.030))
        u = r.uniform(0.3, 0.7) * self.wide
        y, pts = self.over(u) - 0.05, []
        for _ in range(6):
            pts.append((u, y))
            u, y = u + r.uniform(-0.3, 0.3), y - r.uniform(0.25, 0.5)
        P.cracks.append((pts, 0.026))


def builder(b):
    """The class that makes a building's walls: Works, or its own when it has openings of its own."""
    if b == "sklad2":                                              # the warehouse (#1272)
        from depot_magazyn_shapes import Magazyn
        return Magazyn
    return Works


def maker(name):
    """For bake_depot_props.SETS: the function that builds the set `name`."""
    def make(S):
        w = builder(from_name(name)[0])(S, *from_name(name))
        w.build()
        S.skin = w.skin
    return make


def windows():
    """[(building id, finished wall)] of every wall that is in the game, for works_windows.json."""
    import cellar_props_kit as kit
    out = []
    for b, key in listed():
        w = builder(b)(kit.Set(0), b, key)
        w.build()
        for k in paint.F.BORROWED:
            kit.PAL.pop(k, None)
        out.append((b, w))
    from depot_magazyn_roofs_shapes import windows as shaft        # the warehouse's lift shaft (#1272)
    return out + [("sklad2", shaft())]
