"""The bridge crane standing dead in the bogie hall of depot 6 (#1177), set "hall_crane" of bake_depot_props.py: riveted plate girders on
runway beams, end carriages with wheels, a trolley with drum, motor and gearbox, a forged hook in its block on two ropes, the driver's cabin.
Every part stands in its own box of data/depot6/works.json "crane" (the colliders, which know nothing of this shape); only the block over the
hook and the ropes are wider than the thin box "chain", out of anyone's reach. Written in metres of the map, modelled round "look" > "shape".
"""
import json, os
import numpy as np
import cellar_props_kit as kit
import depot_crane_paint as paint
from cellar_props_kit import A

HERE = os.path.dirname(os.path.abspath(__file__))
WORKS = os.path.join(HERE, "..", "data", "depot6", "works.json")


class Crane:
    def __init__(self, S, crane):
        self.S, self.q = S, crane["look"]
        self.boxes = {k: v["boxes"] for k, v in crane.items()}
        self.r = np.random.default_rng(self.q["seed"])
        self.o = A(self.q["shape"][2], 0, self.q["shape"][3])
        S.frame(-self.o)

    # --- helpers: everything is steel with a tag that says how it aged
    def opt(self, tag, o):
        return dict(dict(tag=tag, at=self.o, look=self.q, dirt=0.55, dust=0.4, damp=0.0), **o)

    def block(self, x0, x1, y0, y1, z0, z1, tag, skip="", **o):
        self.S.box(((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), (x1 - x0, y1 - y0, z1 - z0), "crane", skip=skip, **self.opt(tag, o))

    def round(self, path, r, n, tag, **o):
        self.S.tube(path, r, n, "crane", **self.opt(tag, o))

    def wheel(self, x, y, z, r, axis, wide, n, lip=0.022):
        """A cast wheel with a lip on its inner side; axis = x or z, it turns round that."""
        d = A(1, 0, 0) if axis == "x" else A(0, 0, 1)
        m, h = A(x, y, z), wide / 2
        self.round([m - d * h, m + d * h * 0.35, m + d * h * 0.36, m + d * h], [r, r, r + lip, r + lip], n, "wheel", dens=1.1)
        self.round([m - d * (h + 0.035), m + d * (h + 0.035)], r * 0.33, 6, "grease", dens=1.1)

    # --- the parts
    def runways(self):
        for i, (x0, x1, y0, y1, z0, z1) in enumerate(self.boxes["runway"]):
            m, n = (x0 + x1) / 2, self.q["runwayPieces"]
            zs = np.linspace(z0, z1, n + 1)
            for a, b in zip(zs, zs[1:]):                           # rolled lengths, spliced
                k = dict(dens=0.62, ends=[float(a), float(b)])
                self.block(x0, x1, y0, y0 + 0.022, a, b, "flange", "+z-z", **k)
                self.block(m - 0.008, m + 0.008, y0 + 0.022, y1 - 0.082, a, b, "runweb", "+z-z+y-y", **k)
                self.block(x0, x1, y1 - 0.082, y1 - 0.06, a, b, "flange", "+z-z", **k)
                self.block(m - 0.032, m + 0.032, y1 - 0.06, y1, a, b, "rail", "+z-z-y", **k)
            for a, b, f in ((z0, z0 + 0.012, "+z"), (z1 - 0.012, z1, "-z")):
                self.block(x0 + 0.02, x1 - 0.02, y0 + 0.022, y1 - 0.082, a, b, "plate", "+y-y")
            inner = 1 if i == 0 else -1                            # the room's side
            for t in self.boxes["tie"]:
                if (t[0] < 0) == (x0 < 0):
                    z = (t[4] + t[5]) / 2
                    a, b = sorted((m + inner * 0.008, m + inner * 0.14))
                    self.block(a, b, y0 + 0.022, y1 - 0.082, z - 0.007, z + 0.007, "plate", "+y-y" + ("-x" if inner > 0 else "+x"))

    def ties(self):
        for x0, x1, y0, y1, z0, z1 in self.boxes["tie"]:
            west, z = x0 < 0, (z0 + z1) / 2
            a, b = (x0, x0 + 0.022) if west else (x1 - 0.022, x1)
            self.block(a, b, y0, y1, z0, z1, "plate", "-x" if west else "+x")
            a, b = (x0 + 0.022, x1) if west else (x0, x1 - 0.022)
            self.block(a, b, y0 + 0.075, y1, z - 0.03, z + 0.03, "plate", "-x+x")

    def carriages(self):
        for x0, x1, y0, y1, z0, z1 in self.boxes["carriage"]:
            m = (x0 + x1) / 2
            for a, b in ((x0 + 0.05, x0 + 0.075), (x1 - 0.075, x1 - 0.05)):
                self.block(a, b, y0 + 0.07, y1 - 0.016, z0 + 0.22, z1 - 0.22, "side", "+y")
            self.block(x0 + 0.03, x1 - 0.03, y1 - 0.016, y1, z0 + 0.2, z1 - 0.2, "flange", "")
            for z, f in ((z0 + 0.2, 1), (z1 - 0.2, -1)):
                self.wheel(m, y0 + 0.15, z, 0.15, "x", 0.13, 10)
                for x in (x0 + 0.045, x1 - 0.045):                 # axle boxes
                    self.block(x - 0.035, x + 0.035, y0 + 0.08, y0 + 0.22, z - 0.07 + 0.03 * f, z + 0.07 + 0.03 * f, "greasy", "")
            self.block(m - 0.13, m + 0.13, y0 + 0.16, y1 - 0.02, z0 + 0.3, z0 + 0.33, "plate", "+y")
            self.block(m - 0.13, m + 0.13, y0 + 0.16, y1 - 0.02, z1 - 0.33, z1 - 0.3, "plate", "+y")

    def girders(self):
        q = self.q
        cs = self.boxes["carriage"]
        ix0, ix1 = cs[0][1] + 0.012, cs[1][0] - 0.012              # between the carriages it has its full height
        top = cs[0][3] + 0.006
        for i, (x0, x1, y0, y1, z0, z1) in enumerate(self.boxes["girder"]):
            m = (z0 + z1) / 2
            f = y1 - 0.04                                          # top of the upper flange, under the trolley's rail
            k = dict(rows=[y0 + 0.055, f - 0.055], girder=i)
            self.block(ix0, ix1, y0 + 0.022, f - 0.022, m - 0.008, m + 0.008, "web", "+y-y", **k)
            self.block(ix0, ix1, y0, y0 + 0.022, z0, z1, "flange", "", **k)
            self.block(x0 + 0.03, x1 - 0.03, f - 0.022, f, z0, z1, "flange", "", **k)
            self.block(x0 + 0.03, x1 - 0.03, f, y1, m - 0.025, m + 0.025, "rail", "-y")
            for a, b, far in ((x0 + 0.03, ix0, "+x"), (ix1, x1 - 0.03, "-x")):   # the cranked ends, lying on the carriages
                self.block(a, b, top, f - 0.022, m - 0.05, m + 0.05, "side", "+y-y" + far)
            for x in np.linspace(ix0 + 0.03, ix1 - 0.03, q["stiffeners"]):
                for a, b, s in ((z0 + 0.012, m - 0.008, "+z"), (m + 0.008, z1 - 0.012, "-z")):
                    self.block(x - 0.009, x + 0.009, y0 + 0.022, f - 0.022, a, b, "plate", "+y-y" + s, dens=0.9)

    def trolley(self):
        x0, x1, y0, y1, z0, z1 = self.boxes["trolley"][0]
        rails = [(b[4] + b[5]) / 2 for b in self.boxes["girder"]]
        m, hook = (z0 + z1) / 2, (x0 + x1) / 2
        for z in rails:
            for x in (x0 + 0.18, x1 - 0.18):
                self.wheel(x, y0 + 0.09, z, 0.09, "z", 0.07, 10, 0.016)
            self.block(x0 + 0.02, x1 - 0.02, y0 + 0.13, y0 + 0.24, z - 0.06, z + 0.06, "side", "")
        for x, w in ((x0 + 0.12, 0.05), (hook + 0.36, 0.05)):
            self.block(x - w, x + w, y0 + 0.15, y0 + 0.23, rails[0] + 0.06, rails[1] - 0.06, "side", "+z-z")
        # the drum lies along the girders, its ropes come down between them
        y, a, b = y0 + 0.40, x0 + 0.27, hook + 0.30
        self.round([(a, y, m), (a + 0.03, y, m), (a + 0.031, y, m), (b - 0.031, y, m), (b - 0.03, y, m), (b, y, m)], [0.2, 0.2, 0.155, 0.155, 0.2, 0.2], 14, "drum", dens=1.3)
        self.round([(a - 0.13, y, m), (b + 0.1, y, m)], 0.035, 6, "grease")
        self.block(a - 0.13, a - 0.05, y0 + 0.23, y + 0.08, m - 0.09, m + 0.09, "greasy", "-y")
        gx = b + 0.06                                              # gearbox: split casing with a lid
        self.block(gx, gx + 0.2, y0 + 0.2, y + 0.02, m - 0.22, m + 0.42, "case", "-y")
        self.block(gx - 0.02, gx + 0.22, y + 0.02, y + 0.045, m - 0.25, m + 0.45, "case", "")
        self.S.box((gx + 0.1, y + 0.125, m + 0.1), (0.2, 0.16, 0.56), "crane", taper=0.72, skip="-y", **self.opt("case", {}))
        mz, my = m + 0.33, y0 + 0.43                               # the motor beside the drum, its brake between
        self.round([(x0 + 0.09, my, mz), (x0 + 0.13, my, mz), (x0 + 0.14, my, mz), (x0 + 0.55, my, mz), (x0 + 0.56, my, mz), (x0 + 0.62, my, mz)],
                   [0.1, 0.13, 0.145, 0.145, 0.13, 0.08], 12, "motor", dens=1.2)
        self.round([(x0 + 0.62, my, mz), (gx, my, mz)], 0.022, 5, "grease")
        self.round([(x0 + 0.72, my, mz), (x0 + 0.84, my, mz)], 0.1, 10, "greasy")
        self.block(x0 + 0.16, x0 + 0.54, y0 + 0.24, my - 0.1, mz - 0.13, mz + 0.13, "side", "-y+y")
        self.block(x0 + 0.24, x0 + 0.42, my + 0.13, my + 0.2, mz - 0.07, mz + 0.07, "case", "-y")     # its terminal box
        self.S.box((x0 + 0.45, y0 + 0.39, z0 + 0.16), (0.5, 0.3, 0.17), "crane", rot=(0, 3, 0), **self.opt("cupboard", {}))  # resistors and contactors

    def hook(self):
        x0, x1, y0, y1, z0, z1 = self.boxes["hook"][0]
        t = self.boxes["trolley"][0]
        x, z, r = (x0 + x1) / 2, (z0 + z1) / 2, 0.115
        axle = y1 + 0.27
        for s in (-1, 1):                                          # two falls of rope round one sheave
            self.round([(x + s * r, axle, z), (x + s * r, t[2] + 0.26, z)], 0.0125, 4, "rope", caps=False, dens=0.7)
        self.round([(x, axle, z - 0.035), (x, axle, z - 0.012), (x, axle, z + 0.012), (x, axle, z + 0.035)], [r + 0.022, r - 0.008, r - 0.008, r + 0.022], 12, "greasy", dens=1.3)
        for s in (-1, 1):                                          # cheeks of the block, wide above and narrow at the hook
            c = z + s * 0.052
            pts = [(-0.10, 0.13), (0.10, 0.13), (0.155, 0.02), (0.085, -0.25), (-0.085, -0.25), (-0.155, 0.02)]
            g = lambda d: [[(x + a, axle + b, c + d) for a, b in pts[:3]], [(x + a, axle + b, c + d) for a, b in (pts[5], pts[4], pts[3])]]
            rows = [[pts[0], pts[1]], [pts[5], pts[2]], [pts[4], pts[3]]]
            for d, flip in ((0.011, 1), (-0.011, -1)):
                self.S.grid([[(x + a, axle + b, c + d) for a, b in row[::flip]] for row in rows], "crane", **self.opt("cheek", dict(dens=1.5)))
            loop = [(x + a, axle + b) for a, b in pts] + [(x + pts[0][0], axle + pts[0][1])]
            self.S.grid([[(a, b, c - 0.011) for a, b in loop], [(a, b, c + 0.011) for a, b in loop]], "crane", **self.opt("greasy", {}))
        self.round([(x, axle, z - 0.085), (x, axle, z + 0.085)], 0.03, 6, "grease")
        self.block(x - 0.09, x + 0.09, y1 - 0.035, y1 + 0.035, z - 0.075, z + 0.075, "greasy", "")      # the crosshead it turns in
        c = A(x, y0 + 0.155, z)
        path, rs = [(x, y1 - 0.03, z), (x, y1 - 0.075, z), (x + 0.035, c[1] + 0.105, z)], [0.03, 0.03, 0.033]
        for deg, rr in ((35, 0.036), (5, 0.041), (-30, 0.045), (-65, 0.046), (-100, 0.045), (-135, 0.041), (-165, 0.034), (-188, 0.025)):
            a = np.radians(deg)
            path.append((c[0] + 0.11 * np.cos(a), c[1] + 0.11 * np.sin(a), z))
            rs.append(rr)
        path.append((c[0] - 0.135, c[1] + 0.065, z))
        rs.append(0.012)
        self.round(path, rs, 8, "hook", dens=1.8)

    def cabin(self):
        x0, x1, y0, y1, z0, z1 = self.boxes["cabin"][0]
        sill, head, p = self.q["sill"], y1 - 0.07, 0.05
        k = dict(dens=1.0)
        self.S.box(((x0 + x1) / 2, y1 - 0.03, (z0 + z1) / 2), (x1 - x0, 0.055, z1 - z0), "crane", j=0.005, **self.opt("roof", dict(k)))
        self.block(x0, x1, y0, y0 + 0.05, z0, z1, "floor", "", **k)
        for x in (x0 + 0.005, x1 - p - 0.005):
            for z in (z0 + 0.005, z1 - p - 0.005):
                self.block(x, x + p, y0 + 0.05, head + 0.02, z, z + p, "green", "+y-y", **k)
        t = 0.016
        for n, (a0, a1, b0, b1, skip) in {"W": (x0 + 0.015, x0 + 0.015 + t, z0 + p, z1 - p, "+z-z"), "E": (x1 - 0.015 - t, x1 - 0.015, z0 + p, z1 - p, "+z-z"),
                                          "S": (x0 + p, x1 - p, z0 + 0.015, z0 + 0.015 + t, "+x-x"), "N": (x0 + p, x1 - p, z1 - 0.015 - t, z1 - 0.015, "+x-x")}.items():
            self.block(a0, a1, y0 + 0.05, sill, b0, b1, "green", skip + "-y", side=n, inner={"W": "+x", "E": "-x", "S": "+z", "N": "-z"}[n], **k)
            if n in "WE":
                x = (a0 + a1) / 2
                c = [(x, head, b0), (x, head, b1), (x, sill, b1), (x, sill, b0)]
            else:
                z = (b0 + b1) / 2
                c = [(a0, head, z), (a1, head, z), (a1, sill, z), (a0, sill, z)]
            self.S.quad(*c, "crane", layer="cut", **self.opt("pane", dict(dens=1.5, dirt=0.3, dust=0, decal=paint.window(self.q["panes"][n])))) 
        # inside: a stool with a back, two drum controllers with their cranks, a fuse box on the back wall
        y = y0 + 0.05
        x, z = x0 + 0.68, (z0 + z1) / 2 + 0.04
        self.round([(x, y, z), (x, y + 0.46, z)], 0.03, 5, "inside", caps=False)
        self.S.box((x, y + 0.49, z), (0.34, 0.06, 0.34), "crane", rot=(0, 24, 0), **self.opt("seat", {}))
        self.S.box((x + 0.19, y + 0.78, z + 0.07), (0.04, 0.26, 0.32), "crane", rot=(0, 24, -8), **self.opt("seat", {}))
        for s, turned in ((-1, 25), (1, 140)):
            a, b = x0 + 0.3, (z0 + z1) / 2 + s * 0.31
            self.round([(a, y, b), (a, y + 0.66, b), (a, y + 0.69, b)], [0.1, 0.1, 0.07], 8, "column", dens=1.1)
            d = A(np.cos(np.radians(turned)), 0, np.sin(np.radians(turned)))
            e = A(a, y + 0.71, b)
            self.round([e, e + d * 0.2], 0.014, 4, "grease")
            self.round([e + d * 0.19, e + d * 0.19 + A(0, 0.11, 0)], [0.016, 0.02], 5, "knob")
        self.block(x1 - 0.14, x1 - 0.035, y + 0.35, y + 0.68, z0 + 0.3, z0 + 0.62, "cupboard", "+x")
        for b in self.boxes["cabinHanger"]:
            self.block(*b, "side", "+y")

    def hangers(self):
        for h in self.boxes["hanger"]:
            x0, x1, y0, y1, z0, z1 = h
            self.block(*h, "bar", "+y", dens=0.8)
            self.block(x0 - 0.05, x1 + 0.05, y1 - 0.012, y1, z0, z1 + 0.1, "plate", "+y")                # bolted under the girder
        for a in self.boxes["arm"]:
            self.block(*a, "bar", "", dens=0.8)

    def build(self):
        for f in (self.runways, self.ties, self.carriages, self.girders, self.trolley, self.hook, self.cabin, self.hangers):
            n = len(self.S.charts)
            f()
            tris = sum((len(c.disc["ring"]) if c.disc else 2 * (c.pts.shape[0] - 1) * (c.pts.shape[1] - 1)) for c in self.S.charts[n:])
            print("  %-10s %4d triangles" % (f.__name__, tris))


def hall_crane(S):
    d = json.load(open(WORKS, encoding="utf8"))
    kit.MATS["crane"] = paint.crane
    S.piece("crane")
    Crane(S, next(b["crane"] for b in d["BUILDINGS"] if "crane" in b)).build()
