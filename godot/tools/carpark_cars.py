"""The three parked cars of the night car park (#860). The body, its paint and its wear are the garage cars of depot 6 (depot_cars_shapes.py,
depot_cars_paint.py: one invented saloon, no make); here it is stretched to the size of a car somebody still drove last year, and gets two brothers:
  saloon_1   a small boxy saloon, on bricks without a rear wheel
  saloon_2   a longer one with square lamps under a canvas sheet, only its nose looks out
  estate_3   a tall estate with a roof rack: the one that will be worked on, so it has a real underside: floor, axle and the whole exhaust
             with the catalytic converter as the fat piece a third of the way back from the nose
A car is built in the depot car's own metres (x 0..1.6, bonnet towards +z) and stretched at the very end, so the paint still knows where it is.
"""
import numpy as np
import cellar_props_kit as kit
import depot_cars_paint as paint
import depot_cars_shapes as base
import depot_paint
from cellar_props_kit import mix, ramp, ss, unit
from depot_cars_shapes import A, AXLES, DOOR, US, Car, curve, deck_y, lid_x, roof_y

GLASS = dict(front="glass", rear="glass", l0="glass", l1="glass", r0="glass", r1="glass", l2="glass", r2="glass")
#               paint (light, dark); tail / middle / nose = metres added there; wide = times; lift = body over its wheels; wheel = times
base.SPECS.update({
    "saloon_1": dict(paint=("GUARD_OLD_CAP_TOP", "GUARD_OLD_COAT"), tone=0.46, film=0.20, hood=1.4, boot=0, door=0, lean=2.0, flat=(0.02, 0.03, 0.045, 0.02), steer=8, gone=(1, 1), rust=0.93, lamps=(1, 0),
                     bumpers=(1, 1), glass=dict(GLASS, l1="half"), tail=0.16, middle=0.32, nose=0.14, wide=1.01, lift=0.03, wheel=1.04),
    "saloon_2": dict(paint=("WHITEWASH_DARK", "DIRT"), tone=0.45, film=0.15, hood=0, boot=0, door=0, lean=0, flat=(0.03, 0.02, 0.05, 0.03), steer=-5, gone=None, rust=0.94, lamps=(),
                     bumpers=(1, 1), glass=GLASS, tail=0.24, middle=0.42, nose=0.24, wide=1.06, lift=0.03, wheel=1.05),
    "estate_3": dict(paint=("SILICATE_LIGHT", "WALLPAPER_DARK"), tone=0.55, film=0.12, hood=0, boot=0, door=0, lean=0, flat=(0.01, 0.015, 0.01, 0.012), steer=11, gone=None, rust=0.96, lamps=(),
                     bumpers=(1, 1), glass=GLASS, tail=0.20, middle=0.36, nose=0.18, wide=1.03, lift=0.15, wheel=1.16)})
paint.SHIFT.update(saloon_1=11.3, saloon_2=53.9, estate_3=97.1)
CAT = (1.98, 2.40)                                                  # the converter, from its back to its front (depot car metres: nose 3.3)
SQUARE = ((0.17, 0.49), (1.11, 1.43))                              # square lamps, left and right


def under(c, x, y, z, **_):
    """The floor from below: black underseal, road mud, rust along the ribs."""
    rib = np.minimum(np.abs(((z * 3.1) % 1) - 0.5) / 3.1, np.abs(np.abs(x - 0.8) - 0.42))
    t = 0.45 + 0.8 * (c.n(0.12, 201, 3) - 0.5) + 0.2 * (c.fine - 0.5) + 0.25 * ss(0.02, 0.0, rib)
    rgb = ramp(t, ["COAL", "GUARD_BOOTS", "TAR", "CINDER"])
    r = c.n(0.2, 202, 3) + 0.25 * ss(0.03, 0.0, rib)
    rgb = mix(rgb, ramp(c.fine, ["RUST", "OXIDE_RED", "RUST_BRIGHT"]), ss(0.62, 0.78, r) * 0.8)
    return mix(rgb, "DIRT", ss(0.55, 0.8, c.n(0.09, 203, 3)) * 0.45)


def pipe(c, x, y, z, tag, **_):
    """The exhaust: brown rust all over; the converter is burnt blue-grey steel with a pressed seam, pale and clean next to it."""
    if tag == "pipe":
        rgb = kit.rust(c, 0.06)
        return mix(rgb, "COAL", ss(0.6, 0.8, c.n(0.07, 204, 3)) * 0.5)
    t = 0.60 + 0.55 * (c.n(0.08, 205, 3) - 0.5) + 0.2 * (c.fine - 0.5)
    rgb = ramp(t, ["CINDER", "LEAD_GREY", "FENCE_GREY", "SILICATE", "ALUMINIUM"])
    e = np.minimum(z - CAT[0], CAT[1] - z)
    rgb = mix(rgb, kit.rust(c, 0.12), ss(0.10, 0.02, e + 0.06 * (c.n(0.04, 206, 3) - 0.5)) * 0.9)       # the cones and welds rust first
    rgb = mix(rgb, "RUST_BRIGHT", ss(0.62, 0.78, c.n(0.06, 207, 3)) * 0.7)
    rgb = mix(rgb, "COAL", (np.abs(y - 0.098) < 0.006) * 0.75)                                            # the seam where its two halves meet
    for q in (CAT[0] + 0.15, (CAT[0] + CAT[1]) / 2, CAT[1] - 0.15):                                       # pressed ribs
        rgb = mix(rgb, "TAR", ss(0.010, 0.003, np.abs(z - q)) * 0.7)
    return rgb


def square_lamp(c, x, y, z, **_):
    e = np.minimum(np.minimum(c.u, c.w - c.u), np.minimum(c.v, c.h - c.v))
    t = 0.45 + 0.12 * np.sin(x * 420) + 0.6 * (c.n(0.05, 65, 2) - 0.5)
    rgb = ramp(t, ["GLASS_DIRTY", "SILICATE_DARK", "WHITEWASH_DARK"])
    rgb = mix(rgb, ramp(c.fine, ["VARNISH_LIGHT", "RUST_BRIGHT"]), (np.abs(x - 0.8) > 0.55) * 0.75)       # the amber corner
    rgb = mix(rgb, "COAL", ss(0.004, 0.0, np.abs(np.abs(x - 0.8) - 0.55)))
    rgb = mix(rgb, "DIRT", ss(0.45, 0.75, c.n(0.07, 66, 3)) * 0.6)
    return mix(rgb, "TAR", ss(0.013, 0.007, e) * 0.9)


def canvas(c, x, y, z, hem=None, **_):
    """Army canvas gone pale on top, black damp and mud at the hem, a sewn patch, seams across, two holes."""
    up = np.clip(c.N[..., 1], 0, 1)
    fold = c.n((0.35, 0.9, 0.05), 211, 2)
    t = 0.36 + 0.30 * up + 0.5 * (c.n(0.5, 212, 3) - 0.5) + 0.40 * (fold - 0.5) * (1 - 0.6 * up) + 0.05 * np.sin(c.u * 500) * np.sin(c.v * 500) + 0.12 * (c.fine - 0.5)
    rgb = ramp(t, "COAL GUARD_BOOTS FLOOR_DARK GUARD_GREEN BUM_PATCH_A FENCE_GREY".split())
    for q in (0.72, 1.55, 2.30):                                   # where its widths were sewn together
        d = np.abs(z - q - 0.02 * np.sin(x * 4))
        rgb = mix(rgb, "COAL", ss(0.010, 0.004, d) * 0.7)
        rgb = mix(rgb, "WOOL_DARK", (np.abs(d - 0.022) < 0.004) * (np.sin(c.u * 300) > 0) * 0.5)
    e = np.maximum(np.abs(x - 0.62) - 0.19, np.abs(z - 1.86) - 0.14)
    rgb = mix(rgb, ramp(t, ["WOOD_DARK", "BUM_PATCH_A", "WOOL_DARK"]), (e < 0) * (up > 0.5) * 0.9)
    rgb = mix(rgb, "COAL", (np.abs(e) < 0.007) * (up > 0.5) * (np.sin((x + z) * 160) > -0.2) * 0.8)
    wet = ss(0.52, 0.26, y + 0.22 * (c.n(0.12, 213, 3) - 0.5))
    rgb = rgb * (1 - 0.45 * wet[..., None])
    rgb = mix(rgb, "MUD", ss(0.36, 0.24, y + 0.1 * (c.n(0.05, 214) - 0.5)) * 0.7)
    rgb = mix(rgb, "STRAW", (c.n(0.028, 215, 1) > 0.93) * (up > 0.7) * 0.7)                                # leaves and droppings lying on the roof
    rgb = mix(rgb, "WHITEWASH_LIGHT", (c.n(0.034, 216, 1) > 0.95) * (up > 0.8) * 0.8)
    return rgb


_seat = paint.PAINTERS["seat"]
paint.PAINTERS.update(under=under, pipe=pipe, cat=pipe, lamp_sq=square_lamp, canvas=canvas, seat=lambda c, x, y, z, **o: _seat(c, x, y, z, **dict(o, name="car_a")))


class Parked(Car):
    def __init__(self, S, name):
        super().__init__(S, name)
        k = self.k
        self.zz = lambda z: z + np.interp(z, [0, 0.28, 0.96, 2.38, 3.06, 3.4], [-k["tail"], 0, 0, k["middle"], k["middle"], k["middle"] + k["nose"]])
        S.solids[-1] = (A(0.8, 0.34, 1.75), np.eye(3), A(0.62, 0.05, 1.7), name)

    def stretch(self, p):
        q = p.copy()
        q[..., 0] = (p[..., 0] - 0.8) * self.k["wide"] + 0.8
        q[..., 1] += self.k["lift"]
        q[..., 2] = self.zz(p[..., 2])
        return q

    def bend(self, p, loc):
        return self.stretch(super().bend(p, loc))

    def wheels(self):
        first = len(self.S.charts)
        super().wheels()
        for ch in self.S.charts[first:]:                           # wheels are moved and made larger, never stretched
            z0 = AXLES[int(ch.pts[..., 2].mean() > 1.7)]
            s = np.sign(ch.pts[..., 0].mean() - 0.8)
            q = ch.pts.copy()
            if hasattr(ch, "loc") and ch.part["o"]["tag"] == "drum":
                q[..., 1] += self.k["lift"]
            elif hasattr(ch, "loc"):
                q[..., 1] *= self.k["wheel"]
                q[..., 2] = (q[..., 2] - z0) * self.k["wheel"] + z0
            q[..., 2] += float(self.zz(z0)) - z0
            q[..., 0] += s * 0.8 * (self.k["wide"] - 1)
            ch.pts = q

    def lamps(self):
        super().lamps()
        if self.k["lamps"]:
            return
        for x0, x1 in SQUARE:
            y0, y1, z, b = 0.475, 0.632, 3.352, 3.26
            self.skin([[(x0, y1, z), ((x0 + x1) / 2, y1, z + 0.012), (x1, y1, z)], [(x0, y0, z - 0.01), ((x0 + x1) / 2, y0, z), (x1, y0, z - 0.01)]], (0, 0, 1), "lamp_sq", 1.7)
            ring = [(x0, y0), (x0, y1), (x1, y1), (x1, y0), (x0, y0)]
            self.skin([[(x, y, z - 0.004) for x, y in ring], [(x, y, b) for x, y in ring]], ("from", ((x0 + x1) / 2, 0.55, 3.3)), "bumper", 0.8)


class Estate(Parked):
    def cabin(self):
        T = (1.0, 0.92, 0.08, 0.0)
        top = lambda z: curve(z, (0.28, 1.315), (0.9, 1.335), (1.5, 1.345), (1.98, 1.31))

        def post(zb, zt, t):
            return A(lid_x(zb) * (1 - t) + 0.225 * t, deck_y(zb) * (1 - t) + top(zt) * t, zb * (1 - t) + zt * t)

        def one(m, s):
            g, side = self.k["glass"], "l" if s < 0 else "r"
            grid = lambda ps: m([[post(zb, zt, t) for zb, zt in ps] for t in T])
            back = [(0.10, 0.28), (0.24, 0.38), (0.80, 0.83), (0.95, 0.98), (1.485, 1.485), DOOR[:1] * 2]
            door = [DOOR[:1] * 2, (1.58, 1.58), (2.195, 1.865), (2.26, 1.92)]
            self.frame(6, grid(back), [(1, 1, 2), (1, 3, 4)], (s, 0, 0), "post", pane=[g[side + "2"], g[side + "0"]])
            self.frame(4, grid(door), [(1, 1, 2)], (s, 0, 0), "post", pane=[g[side + "1"]])
            self.skin(grid([(2.26, 1.92), (2.36, 1.98)]), (s, 0, 0), "post")
            for ps in (back[:2], back[2:4], back[4:], door[:2], door[2:]):
                self.skin(grid(ps)[[0, 3]] + A(-s * 0.03, 0, 0), (-s, 0, 0), "trim", 0.6)
            zs = (0.28, 0.7, 1.16, 1.6, 1.98)
            e = [A(0.222, top(z) + 0.005, z) for z in zs]
            self.skin(m([[p for p in e], [p + A(-0.022, 0.002, 0) for p in e], [p + A(-0.018, -0.02, 0) for p in e]]), (s, 0.6, 0), "gutter")
        self.both(one)

        def across(z, y, up, push):
            return [A(0.225 + u * 1.15, y + up * (1 - abs(2 * u - 1) ** 2.4), z + push * (1 - (2 * u - 1) ** 2)) for u in US]
        zs = (0.28, 0.7, 1.16, 1.6, 1.98)
        roof = [across(z, top(z), c, p) for z, c, p in zip(zs, (0.03, 0.05, 0.06, 0.052, 0.03), (-0.03, 0, 0, 0, 0.03))]
        self.skin(roof, (0, 1, 0), "roof")
        self.skin(np.array(roof)[::2] - A(0, 0.022, 0), (0, -1, 0), "trim", 0.5)
        for z0, z1, edge, push, name, o in ((2.36, 1.98, roof[-1], 0.03, "front", (0, 0.75, 1)), (0.10, 0.28, roof[0], -0.03, "rear", (0, 0.4, -1))):
            w = lid_x(z0) if z0 < 1 else 0.135
            foot = [self.deck(u, z0, 0.03 if z0 > 1 else 0.02) * A(0, 1, 0) + A(w + u * (1.6 - 2 * w), 0, z0 + push * (1 - (2 * u - 1) ** 2)) for u in US]
            P = [[a * t + b * (1 - t) for a, b in zip(edge, foot)] for t in (1, 0.92, 0.09, 0)]
            self.frame(len(US), P, [(1, 1, 5)], o, "post", pane=[self.k["glass"][name]], off=A(0, -0.02, -0.02 if z0 > 1 else 0.02))

    def rack(self):
        """A home-made roof rack: four bars, two rails, a coil of rope left on it."""
        def rod(a, b, r=0.011):
            self.pipe([A(*a), A(*b)], [r, r], 4, "steel", 0.8)
        for x in (0.30, 1.30):
            rod((x, 1.455, 0.52), (x + 0.01, 1.45, 1.74))
            for z in (0.62, 1.62):
                rod((x, 1.33, z), (x, 1.47, z))
        for z in (0.55, 0.92, 1.30, 1.70):
            rod((0.26, 1.462, z), (1.34, 1.458, z + 0.01))

    def pipe(self, path, r, n, tag, dens=1.4, squash=(1, 1), body=True):
        """A round (or flat oval) skin along a path that runs mostly along z or x."""
        path, rows = [A(*p) for p in path], []
        for i, p in enumerate(path):
            d = unit(path[min(i + 1, len(path) - 1)] - path[max(i - 1, 0)])
            up = A(0, 1, 0) if abs(d[1]) < 0.9 else A(1, 0, 0)
            x = unit(np.cross(up, d))
            y = np.cross(d, x)
            rows.append([p + (x * np.cos(a) * squash[0] + y * np.sin(a) * squash[1]) * r[i] for a in np.linspace(0, 2 * np.pi, n + 1)])
        i = len(path) // 2 - 1
        return self.skin(rows, ("from", (path[i] + path[i + 1]) / 2), tag, dens, body=body)

    def underside(self):
        """Seen from a crouch beside the front wheel: the exhaust hangs on the side of the lamp, a hand's width inside the sill."""
        self.skin([[(0.1, 0.222, 3.2), (0.8, 0.236, 3.2), (1.5, 0.222, 3.2)], [(0.1, 0.222, 1.6), (0.8, 0.25, 1.6), (1.5, 0.222, 1.6)], [(0.1, 0.222, 0.12), (0.8, 0.236, 0.12), (1.5, 0.222, 0.12)]], (0, -1, 0), "under", 0.55)
        x = 1.28
        self.pipe([(x - 0.24, 0.25, 2.86), (x - 0.05, 0.14, 2.62), (x, 0.095, CAT[1] - 0.02)], [0.026] * 3, 7, "pipe")
        a, b = CAT
        self.pipe([(x, 0.098, b), (x, 0.098, b - 0.07), (x, 0.098, b - 0.09), (x, 0.098, a + 0.09), (x, 0.098, a + 0.07), (x, 0.098, a)], [0.030, 0.094, 0.102, 0.102, 0.094, 0.030], 10, "cat", 2.0, (1.0, 0.78))
        self.pipe([(x, 0.095, a + 0.02), (x - 0.02, 0.135, 1.62), (x - 0.05, 0.14, 1.32)], [0.024] * 3, 7, "pipe")
        self.pipe([(x - 0.05, 0.14, 1.34), (x - 0.05, 0.14, 1.31), (x - 0.06, 0.14, 0.98), (x - 0.06, 0.14, 0.95)], [0.03, 0.078, 0.078, 0.03], 8, "pipe", 1.2, (1.15, 0.85))
        self.pipe([(x - 0.06, 0.14, 0.97), (x - 0.02, 0.19, 0.62), (x + 0.05, 0.17, 0.30), (x + 0.06, 0.165, -0.02)], [0.02] * 4, 6, "pipe")
        for z, d in ((CAT[1] + 0.05, 0.012), (CAT[0] - 0.05, 0.012)):                                      # flanges with their bolts
            self.pipe([(x, 0.096, z + d), (x, 0.096, z - d)], [0.045, 0.045], 6, "pipe")
        self.pipe([(0.2, 0.15, 0.62), (0.68, 0.15, 0.62), (0.8, 0.15, 0.62), (0.92, 0.15, 0.62), (1.4, 0.15, 0.62)], [0.03, 0.035, 0.085, 0.035, 0.03], 7, "drum", 0.8)     # rear axle
        self.pipe([(0.22, 0.17, 2.74), (1.38, 0.17, 2.74)], [0.032, 0.032], 5, "drum", 0.8)
        self.pipe([(0.8, 0.15, 0.70), (0.8, 0.185, 2.2)], [0.03, 0.03], 6, "drum", 0.7)


def sheet_over(car):
    """The canvas over saloon_2: from behind the bonnet over the roof and down the tail, tucked and hanging in folds."""
    r = np.random.default_rng(77)
    hoods = [(0.0, 0.86, 0.20), (0.10, 0.90, 0.16), (0.45, 0.945, 0.14), (0.72, 1.10, 0.16), (0.98, 1.345, 0.22), (1.5, 1.375, 0.225), (1.95, 1.345, 0.23), (2.25, 1.10, 0.17), (2.48, 0.935, 0.135), (2.74, 0.905, 0.15)]
    across = 17
    rows = []
    for i, (z, y, x) in enumerate(hoods):
        belly = 0.028 if 0.7 < z < 2.2 else 0.012
        low = 0.30 + 0.05 * np.sin(z * 4.1) + (0.24 if i == len(hoods) - 1 else 0.0)
        half = [(-0.055, low), (-0.06, 0.44), (-0.035, 0.66), (0.02 if y > 1 else 0.055, 0.80 + 0.04 * (y > 1)), ((x + 0.03) / 2, (0.84 + y) / 2 + 0.03), (x, y - 0.02), (x + 0.10, y), (0.55, y + belly), (0.8, y + belly * 1.2)]
        half[3] = (min(half[3][0], x), min(half[3][1], y - 0.05))
        row = []
        for k in range(across):
            j = min(k, across - 1 - k)
            px, py = half[j]
            row.append(A(px if k <= 8 else 1.6 - px, py, z))
        rows.append(row)
    tail = []                                                      # the end hanging down behind
    for y, back in ((0.30, 0.0), (0.58, 0.03)):
        row = []
        for k in range(across):
            j = min(k, across - 1 - k)
            u = (0.0, 0.03, 0.07, 0.12, 0.20, 0.30, 0.42, 0.6, 0.8)[j]
            row.append(A(u - 0.05 * (j < 3) if k <= 8 else 1.6 - u + 0.05 * (j < 3), min(y + 0.04 * np.sin(k * 1.9), rows[0][k][1] - 0.02 * (2 - len(tail))), -0.075 - back + 0.03 * np.sin(k * 2.4) * (0.6 - y) * 2))
        tail.append(row)
    P = np.array(tail + rows)
    for i in range(2, P.shape[0]):                                 # folds: every other column in and out, more towards the hem
        for k in range(across):
            j = min(k, across - 1 - k)
            loose = (0.035, 0.026, 0.014, 0.006, 0.004, 0, 0, 0.004, 0.006)[j]
            sgn = -1 if k <= 8 else 1
            P[i, k, 0] += sgn * loose * (0.6 + np.sin(i * 2.7 + k)) + r.normal(0, 0.002)
            P[i, k, 1] += r.normal(0, 0.006)
    P[-1, :, 1] += np.where((np.arange(across) > 4) & (np.arange(across) < 12), 0.012, 0.0)
    car.skin(P, (0, 1, 0), "canvas", 1.35)
    lip = P[-1]                                                    # its thickness at the bonnet, and the dark behind it
    car.skin([lip, lip + A(0, -0.028, -0.02)], (0, -0.2, 1), "canvas", 1.0)


def rope(car, z0, z1, seed):
    """Washing line thrown over the canvas and tied to the bumpers' brackets."""
    w = [(-0.075, 0.26), (-0.085, 0.5), (-0.05, 0.72), (0.05, 0.90), (0.24, 1.39), (0.8, 1.44), (1.36, 1.39), (1.55, 0.90), (1.65, 0.72), (1.685, 0.5), (1.675, 0.26)]
    path = [A(x, y + 0.006, z0 + (z1 - z0) * i / (len(w) - 1) + 0.02 * np.sin(i * 2 + seed)) for i, (x, y) in enumerate(w)]
    Estate.pipe(car, path, [0.007] * len(path), 3, "seat", 0.6)


def saloon_1(S):
    c = Parked(S, "saloon_1")
    for f in (c.sides, c.lids, c.cabin, c.inside, c.lamps, c.wheels, c.finish):
        f()


def saloon_2(S):
    c = Parked(S, "saloon_2")
    for f in (c.sides, c.lids, c.lamps, c.wheels, lambda: sheet_over(c), lambda: rope(c, 1.18, 1.34, 1), lambda: rope(c, 1.80, 1.66, 4), c.finish):
        f()


def estate_3(S):
    c = Estate(S, "estate_3")
    for f in (c.sides, c.lids, c.cabin, c.inside, c.lamps, c.wheels, c.underside, c.rack, c.finish):
        f()
