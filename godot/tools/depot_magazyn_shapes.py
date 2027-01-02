"""The outside of depot 6's warehouse with the pattern shop (works building `sklad2`, #1272): the works' walls (depot_works_shapes.py, where the frame,
the data files and the bake are explained) with openings of its own: every small round-headed window framed in red brick down to a
pale stone sill, every hatch and door framed the same with a beam of bricks on end, straight red courses under the flat roof.

  python godot/tools/bake_depot_props.py - works_sklad2_e            (about 6 minutes a wall; several walls may be baked side by side)

Two lower wings stand against the courtyard wall: besides the look "cover" there is "cover2", the same kind of rectangle. The game reads both from
shells.json "skins" (scripts/depot6/depot6_magazyn.gd). Paint: depot_magazyn_paint.py.
"""
import json
import depot_magazyn_paint as paint                                # noqa: F401  (registers its painters)
from depot_canteen_shapes import A, UP
from depot_foundry_shapes import COURSE, DENS, REACH, course
from depot_works_shapes import Works

LEG, DEPTH = 0.25, 0.05                                            # the red frame of an opening: as wide as the arch over it, and as proud
SHELF = 0.08                                                       # the flat course over a beam
TAGS = {"wall": "mag_wall", "arch": "mag_arch", "sill": "mag_stone", "trim": "mag_course"}


class Magazyn(Works):
    LEDGES = 99.0                                                  # one looks down on this wall from the wings' upper windows: every hole has its floor

    def part(self, tag, dens, **o):
        return Works.part(self, TAGS.get(tag, tag), dens, **o)

    def wall(self):
        self.at_home()
        if "cover2" in self.look:
            q = self.look["cover2"]
            self.cover.append((*self.span(*q[:2]), *map(float, q[2:])))
            self.cover.sort()
            self.skin = self.skin[:-1] + ', "cover2": %s}' % json.dumps(q)
        Works.wall(self)

    def at_home(self):
        """The wings are lower than the house and two of their walls run on in its plane. Smoke and stains are counted as if all were one wall."""
        P, w = self.place, self.w
        P.top = float(self.building["h"])
        P.joins = [u for u, hid in ((0.0, self.butts[0]), (self.wide, self.butts[1])) if hid]
        if (w["side"], w["c"]) == ("E", -78):                      # accepted by a person: stays as it is
            return
        line = sorted({(q["side"], q["c"]) for q in self.building["walls"]}).index((w["side"], w["c"]))
        P.away = (300.0 + self.dir * self.start, 0.0, 47.0 * (line + 1))
        if w["side"] == "S":                                       # its bricks count on from the house's
            P.base = w["c"] - 156.0 - self.start

    def sole(self, foot):
        """The lower edge of the wall, left to right, over a lower house at either end."""
        out = [(0.0, foot), (self.wide, foot)]
        for a, b, _, y in self.cover:
            assert (a < 1e-6) != (b > self.wide - 1e-6), "a cover begins at one end of the wall"
            out = [(0.0, y), (b, y), (b, foot)] + out[1:] if a < 1e-6 else out[:-1] + [(a, foot), (a, y), (self.wide, y)]
        return out

    # -- openings
    def glaze(self, q, i):
        w = Works.glaze(self, q, i)
        r = self.r
        w.notches = []                                             # the frame stands there; its own bricks fall instead: legs()
        w.ends = [(-LEG - 0.06 + r.uniform(-0.012, 0.012), q["w"] + LEG + 0.06 - (r.uniform(0.05, 0.12) if r.random() < 0.35 else 0.0))]
        return w

    def opening(self, o):
        w = Works.opening(self, o)
        w.notches, w.beam = [], LEG + COURSE
        return w

    def legs(self, w, y0, lost, top=""):
        """Red brick down both sides of an opening. lost = the chance that a few bricks of a leg are gone: behind them the plain wall shows."""
        r = self.r
        for k, (a, b) in enumerate(((w.u0 - LEG, w.u0), (w.u1, w.u1 + LEG))):
            beside = [g.y1 for g in self.gates if g is not w and g.u0 - LEG < b - 0.01 and g.u1 + LEG > a + 0.01 and g.y0 < w.y1 and g.y1 > y0]
            lo = max([y0] + beside)                                # a door close by: its leg serves both
            runs = [(lo, w.y1)]
            if w.y1 - lo > 0.7 and r.random() < lost:
                n = COURSE * int(r.integers(1, 4))
                y = course(r.uniform(lo + 0.2, w.y1 - 0.25 - n))
                runs = [(lo, y), (y + n, w.y1)]
            for i, (p, q) in enumerate(runs):
                self.bar((a, p, 0.0), (b, q, DEPTH), "mag_leg", "k" + (top if i + 1 == len(runs) else "") + ("b" if i == 0 and p < 0.5 else ""))
            self.solid((a, lo, 0.0), (b, w.y1, DEPTH - 0.01))

    def window(self, w):
        for g in self.gates:                                       # the sill runs up against a door's leg, not into the door
            if g.y0 < w.y0 < g.y1:
                w.ends = [(max(a, g.u1 + LEG - 0.02 - w.u0) if g.u1 < w.u0 else a, min(b, g.u0 - LEG + 0.02 - w.u0) if g.u0 > w.u1 else b) for a, b in w.ends]
        Works.window(self, w)
        self.legs(w, w.y0 - 0.03, 0.35)                            # down into the sloping sill

    def gateway(self, w):
        """The sides of a hatch or door up to where the game's strip begins, its red frame, and a beam of bricks on end under a flat course."""
        r, g0, g1, top = self.r, w.u0, w.u1, w.y1
        for k, u in ((0, g0), (1, g1)):
            P = [A(u, top, REACH), A(u, top, 0.0), A(u, w.y0, 0.0), A(u, w.y0, REACH)]
            self.quad(*(P if k else P[::-1]), "jamb", DENS, face=(1 - 2 * k, 0, 0), foot=w.y0)
        if w.floor:
            self.quad(A(g0, w.y0, REACH), A(g1, w.y0, REACH), A(g1, w.y0, 0), A(g0, w.y0, 0), "bed", DENS, face=UP)
        self.legs(w, w.y0, 0.8, "t")
        a, b, y, o = g0 - LEG - 0.1, g1 + LEG + 0.1, top + LEG, dict(win=w)
        self.bar((a, top, 0.0), (b, y, DEPTH + 0.015), "mag_beam", "kb", **o)
        self.quad(A(a, top, DEPTH + 0.015), A(b, top, DEPTH + 0.015), A(b, top, REACH), A(a, top, REACH), "mag_beam", 48, face=(0, -1, 0), **o)
        self.bar((a - 0.04, y, 0.0), (b + 0.04, y + COURSE, SHELF + 0.03), "trim", "k")
        self.solid((a, top, 0.0), (b, y + COURSE, DEPTH))
        P = self.place
        P.smoke.append((g0 - 0.1, g1 + 0.1, top + w.beam - 0.05, r.uniform(0.9, 1.6), r.uniform(0.5, 0.85)))
        for u in (a, b):                                           # the water goes round the ends of the flat course
            P.runs.append((u, top, r.uniform(1.0, 2.4), r.uniform(0.12, 0.2), 1.0))
        for u in (g0 - 0.06, g1 + 0.06):                           # the hinges bleed
            for h in (0.45, w.y1 - w.y0 - 0.5):
                P.rust.append((u, w.y0 + h, r.uniform(0.4, 1.1), 0.045))

    # -- what runs round the building
    def round_ends(self, d):
        """(from, to) of a course d out: round a corner the walls along z go on over the end of those along x."""
        e = d if self.w["side"] in "EW" else 0.0
        return -e, self.wide + e

    def course(self, u0, u1, y0, y1, d, a, b, hidden=()):
        """A wing's cornice ends in the open against the taller house in the same plane: that end is closed."""
        Works.course(self, u0, u1, y0, y1, d, a, b, tuple(v for v, hid in ((a, self.butts[0]), (b, self.butts[1])) if v in hidden and not (hid and y1 > self.top - 1.0)))

    def belt(self):
        """Two courses round the whole building between the windows of the first and the second floor, each as far out as the cornice's lowest.
        Whole from end to end; under it the damp runs down at its weak joints."""
        r, (y0, y1), P = self.r, map(course, self.look["belt"]), self.place
        mid = y0 + COURSE
        for p, q, d in ((y0, mid, 0.05), (mid, y1, 0.10)):
            a, b = self.round_ends(d)
            self.course(a, b, p, q, d, a, b, hidden=() if b > self.wide else (a, b))
            self.solid((a, p, 0.0), (b, q, d - 0.01))
        u = r.uniform(0.4, 1.8)
        while u < self.wide - 0.4:
            P.runs.append((u, y0, r.uniform(0.8, 3.6), r.uniform(0.12, 0.24), r.uniform(0.6, 1.0)))
            u += r.uniform(1.1, 3.4)

    def cracks(self, gates):
        """One crack, where the wall was cut for the hatches: from the lowest one's corner up towards the next window (the letters stay whole)."""
        r = self.r
        low = [q for q in gates if q.name == "gate"]
        if not low:
            return Works.cracks(self, gates)
        q = min(low, key=lambda q: (q.y0, q.y1, -q.u1))
        q = max((g for g in low if abs(g.y0 - q.y0) < 0.1), key=lambda g: g.u1)
        u, y, pts = q.u1 + LEG + 0.08, q.y1 - 0.2, []
        while y < q.y1 + 4.9:
            pts.append((u, y))
            u, y = u + r.uniform(-0.10, 0.24), y + r.uniform(0.3, 0.5)
        self.place.cracks.append((pts, 0.028))
