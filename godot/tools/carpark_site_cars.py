"""The eleven cars that stand in the whole car park beside the sample's three (#861). The same three bodies (carpark_cars.py), each baked for itself: own
length, paint, dents, dirt, a panel off another car, things missing, things tied on top. lot_h burnt out, lot_d has its bonnet up. The ones a person can
lie down beside (WORK, data/carpark/site.json "work") stand high enough and have the estate's real underside with the exhaust and the converter.
No make, badge or number plate on any of them.
"""
import numpy as np
import cellar_props_kit as kit
import carpark_cars as cars
import depot_cars_paint as paint
import depot_cars_shapes as base
from cellar_props_kit import mix, ramp, ss
from carpark_cars import GLASS, Estate, Parked
from depot_cars_shapes import A, HOOD_HINGE, deck_y, turn

WHOLE = dict(hood=0, boot=0, door=0, lean=0, gone=None, bumpers=(1, 1), glass=GLASS)
OPEN = {k: "open" for k in GLASS}
# patch = a panel off another car: (faces, z from, z to, light, dark, which side: -1 left, 1 right, 0 both)
SPECS = {
    "lot_d": dict(WHOLE, paint=("PLASTER", "SILICATE_DARK"), tone=0.40, film=0.20, hood=47, flat=(0.06, 0.07, 0.065, 0.05), steer=-14, rust=0.90, lamps=(1, 0), glass=dict(GLASS, l1="half"),
                  tail=0.10, middle=0.26, nose=0.12, wide=1.0, lift=0.02, wheel=1.02, patch=[("side", 2.36, 3.4, "OXIDE_RED", "BRICK_SOOT", 1)]),
    "lot_e": dict(WHOLE, paint=("PAINT_GREEN_FADED", "OIL_GREEN_DARK"), tone=0.44, film=0.24, boot=5, flat=(0.075, 0.06, 0.07, 0.075), steer=4, rust=0.89, lamps=(1, 1), bumpers=(1, 0),
                  tail=0.18, middle=0.34, nose=0.10, wide=1.02, lift=0.0, wheel=1.02),
    "lot_f": dict(WHOLE, paint=("WALLPAPER", "WALLPAPER_DARK"), tone=0.50, film=0.14, flat=(0.012, 0.015, 0.01, 0.014), steer=-9, rust=0.94, lamps=(1, 1), glass=dict(GLASS, l2="half"),
                  tail=0.14, middle=0.30, nose=0.10, wide=1.01, lift=0.14, wheel=1.14, patch=[("lid", 2.4, 3.4, "WHITEWASH_DARK", "DIRT", 0)]),
    "lot_g": dict(WHOLE, paint=("BLUEPRINT", "GUARD_OLD_COAT"), tone=0.36, film=0.26, flat=(0.014, 0.012, 0.012, 0.02), steer=6, rust=0.93, lamps=(1, 1),
                  tail=0.18, middle=0.30, nose=0.14, wide=1.01, lift=0.13, wheel=1.13),
    "lot_h": dict(WHOLE, paint=("RUST_BRIGHT", "RUST"), burnt=True, hood=9, boot=16, door=9, door_side=1, flat=(0.115, 0.11, 0.115, 0.12), steer=-17, rust=0.5, lamps=(0, 0), bumpers=(1, 0), glass=OPEN,
                  tail=0.14, middle=0.32, nose=0.12, wide=1.01, lift=-0.05, wheel=1.0),
    "lot_i": dict(WHOLE, paint=("GUARD_SWEATER", "SOOT"), tone=0.52, film=0.20, flat=(0.01, 0.02, 0.012, 0.01), steer=-6, rust=0.93, lamps=(), glass=dict(GLASS, l0="board"),
                  tail=0.24, middle=0.40, nose=0.20, wide=1.04, lift=0.14, wheel=1.15),
    "lot_j": dict(WHOLE, paint=("BUM_PATCH_B", "GUARD_COAT_DARK"), tone=0.50, film=0.18, flat=(0.03, 0.02, 0.03, 0.035), steer=10, rust=0.93, lamps=(),
                  tail=0.26, middle=0.44, nose=0.26, wide=1.05, lift=0.02, wheel=1.05),
    "lot_k": dict(WHOLE, paint=("LEAD_GREY", "TAR"), tone=0.52, film=0.22, flat=(0.07, 0.075, 0.06, 0.07), steer=-3, rust=0.88, lamps=(0, 0), bumpers=(0, 1), glass=dict(GLASS, r1="open", front="glass"),
                  tail=0.12, middle=0.26, nose=0.10, wide=1.0, lift=0.0, wheel=1.02, patch=[("side", 1.5, 2.28, "WALLPAPER", "WALLPAPER_DARK", 0)]),
    "lot_l": dict(WHOLE, paint=("WALLPAPER_LIGHT", "WOOL_DARK"), tone=0.52, film=0.12, flat=(0.012, 0.01, 0.018, 0.012), steer=13, rust=0.95, lamps=(1, 1),
                  tail=0.20, middle=0.36, nose=0.16, wide=1.02, lift=0.13, wheel=1.13),
    "lot_m": dict(WHOLE, paint=("GAS_BOTTLE_GREEN", "OIL_GREEN_DARK"), tone=0.44, film=0.30, flat=(0.08, 0.075, 0.07, 0.08), steer=2, rust=0.87, lamps=(0, 1), glass=dict(GLASS, l2="open", r1="open"),
                  tail=0.18, middle=0.34, nose=0.12, wide=1.02, lift=0.01, wheel=1.04, patch=[("lid", 2.4, 3.4, "OXIDE_RED", "BRICK_SOOT", 0)]),
    "lot_n": dict(WHOLE, paint=("OXIDE_RED", "BRICK_SOOT"), tone=0.36, film=0.20, flat=(0.016, 0.012, 0.012, 0.012), steer=-12, rust=0.94, lamps=(),
                  tail=0.22, middle=0.40, nose=0.20, wide=1.04, lift=0.13, wheel=1.13, patch=[("side", 0.0, 0.97, "SILICATE_LIGHT", "WALLPAPER_DARK", -1)]),
}
base.SPECS.update(SPECS)
paint.SHIFT.update({n: 131.3 + 23.7 * i for i, n in enumerate(SPECS)})
WORK = ("lot_f", "lot_g", "lot_i", "lot_l", "lot_n")
ESTATES = ("lot_f", "lot_i", "lot_m")


# ================================================================ paint

def burnt(c, rgb, tag, x, y, z):
    """Fire took the paint: orange scale on what faced the flames, grey ash on top, black round every opening."""
    big, mid = c.n(0.5, 221, 3), c.n(0.13, 222, 3)
    up = np.clip(c.N[..., 1], 0, 1)
    t = 0.40 + 0.55 * (big - 0.5) + 0.40 * (mid - 0.5) + 0.18 * (c.fine - 0.5) + 0.10 * c.photo("rusty_metal_05", 1.0) + 0.10 * up
    out = ramp(t, "COAL SOOT RUST OXIDE_RED RUST_BRIGHT VARNISH_LIGHT".split())
    if tag in ("seat", "dash", "trim", "well", "tyre", "rubber", "tyre_hub"):
        return ramp(0.35 + 0.7 * (mid - 0.5) + 0.2 * (c.fine - 0.5), "NEAR_BLACK COAL SOOT RUST".split())
    out = mix(out, ramp(c.fine, ["MORTAR_GREY", "SILICATE", "CINDER"]), ss(0.50, 0.70, c.n(0.22, 223, 3) + 0.12 * up) * (0.25 + 0.6 * up))
    soot = ss(0.30, 0.02, np.abs(y - 0.88)) * (tag == "side") + (tag == "post") * 0.7 + ss(0.5, 0.0, np.abs(z - 2.5)) * (tag in ("lid", "top")) * 0.8
    out = mix(out, "COAL", np.clip(soot + 0.6 * (big - 0.5), 0, 1) * 0.75)
    if tag == "side":                                              # the shut lines stay
        out = mix(out, "NEAR_BLACK", ss(0.012, 0.005, np.minimum(np.abs(z - 1.53), np.abs(z - 2.26))) * (y > 0.3) * 0.9)
        out = mix(out, kit.rust(c, 0.10), ss(0.5, 0.25, y) * 0.6)  # low down it only rusts
    return out


def car(c, tag="side", spec=None, name="car_a", **o):
    rgb = paint.car(c, tag=tag, spec=spec, name=name, **o)
    x, y, z = c.L[..., 0], c.L[..., 1], c.L[..., 2]
    if spec.get("burnt"):
        return burnt(c, rgb, tag, x, y, z)
    for face, z0, z1, light, dark, side in spec.get("patch", ()):
        if tag == face and (not side or (np.mean(x) - 0.8) * side > 0):
            other = paint.car(c, tag=tag, spec=dict(spec, paint=(light, dark), film=spec["film"] * 0.6), name=name, **o)
            rgb = np.where(((z > z0) & (z < z1))[..., None], other, rgb)
    return rgb


def cloth(names, stripe=0.0):
    def f(c, x, y, z, **_):
        t = 0.45 + 0.55 * (c.n(0.12, 231, 3) - 0.5) + 0.06 * np.sin(c.u * 420) * np.sin(c.v * 420) + 0.2 * (c.fine - 0.5) + 0.2 * np.clip(c.N[..., 1], 0, 1) - 0.1
        rgb = ramp(t, names.split())
        if stripe:
            rgb = mix(rgb, "OXIDE_RED", (((c.u / stripe) % 1) < 0.18) * (c.fine < 0.8) * 0.6)
            rgb = mix(rgb, "WOOL", (np.abs((c.u / stripe) % 1 - 0.55) < 0.06) * 0.6)
        return mix(rgb, "MUD", ss(0.60, 0.75, c.n(0.08, 232, 3)) * 0.6)
    return f


def card(c, x, y, z, **_):
    """Cardboard put over the glass against the frost, gone soft in the rain."""
    t = 0.50 + 0.5 * (c.n(0.18, 241, 3) - 0.5) + 0.12 * (c.fine - 0.5) + 0.05 * np.sin(c.u * 260)
    rgb = ramp(t, "WOOD_DARK WOOD WOOL_DARK STRAW WALLPAPER".split())
    rgb = mix(rgb, "WOOD_DARK", ss(0.012, 0.004, np.abs(c.u - c.w * 0.48 - 0.02 * np.sin(c.v * 5))) * 0.8)                 # a fold
    rgb = mix(rgb, "WOOD_DARK", ss(0.45, 0.75, c.n(0.25, 242, 3) + 0.3 * c.v / c.h) * 0.55)                                # wet from below
    return mix(rgb, "STRAW", c.rect(c.w * 0.62, c.h * 0.1, c.w * 0.68, c.h * 0.95, 0.005) * 0.6)                           # tape


def boardy(c, x, y, z, **_):
    t = 0.42 + 0.5 * (c.n((0.02, 0.02, 0.6), 251, 3) - 0.5) + 0.3 * (c.n(0.2, 252, 3) - 0.5) + 0.18 * (c.fine - 0.5)
    rgb = ramp(t, "TAR WOOD_DARK MORTAR_DARK DIRT SILICATE_DARK".split())
    return mix(rgb, "COAL", ss(0.008, 0.002, np.minimum(c.v, c.h - c.v)) * 0.8)


paint.PAINTERS.update(rug=cloth("BUM_CAP BRICK_SOOT OXIDE_RED WOOL_DARK", 0.21), blanket=cloth("GUARD_BOOTS GUARD_FUR_DARK GUARD_FUR WOOL_DARK", 0.33), card=card, boardy=boardy)
kit.MATS["car"] = car


# ================================================================ things on and in them

class Lot(Estate):
    """Any of the bodies: the saloon's cabin unless it is an estate."""

    def __init__(self, S, name):
        super().__init__(S, name)
        if name not in ESTATES:
            self.cabin = lambda: Parked.cabin(self)

    def bars(self, zs, x0=0.28, x1=1.32, top=1.455):
        """A roof rack: cross bars on feet, two rails."""
        for x in (x0, x1):
            self.pipe([(x, top, zs[0] - 0.08), (x + 0.008, top - 0.006, zs[-1] + 0.10)], [0.011] * 2, 4, "steel", 0.8)
        for i, z in enumerate(zs):
            self.pipe([(x0 - 0.05, top + 0.008, z), (x1 + 0.05, top + 0.002, z + 0.01)], [0.011] * 2, 4, "steel", 0.8)
            if i in (0, len(zs) - 1):
                for x in (x0, x1):
                    self.pipe([(x, 1.31, z), (x, top, z)], [0.011] * 2, 4, "steel", 0.8)

    def slab(self, c, s, tag, dens=1.0, ry=0.0, skip=""):
        """A box that moves with the car."""
        c, s, R = A(*c), A(*s) / 2, turn(0, ry, 0)
        p = lambda x, y, z: c + R @ (A(x, y, z) * s)
        for f, q, n in (("+y", [[(-1, 1, -1), (1, 1, -1)], [(-1, 1, 1), (1, 1, 1)]], (0, 1, 0)), ("-y", [[(-1, -1, -1), (1, -1, -1)], [(-1, -1, 1), (1, -1, 1)]], (0, -1, 0)),
                        ("x", [[(1, 1, -1), (1, 1, 1)], [(1, -1, -1), (1, -1, 1)]], (1, 0, 0)), ("x", [[(-1, 1, -1), (-1, 1, 1)], [(-1, -1, -1), (-1, -1, 1)]], (-1, 0, 0)),
                        ("z", [[(-1, 1, 1), (1, 1, 1)], [(-1, -1, 1), (1, -1, 1)]], (0, 0, 1)), ("z", [[(-1, 1, -1), (1, 1, -1)], [(-1, -1, -1), (1, -1, -1)]], (0, 0, -1))):
            if f not in skip:
                self.skin([[p(*a) for a in row] for row in q], tuple(R @ A(*n)), tag, dens)

    def bonnet_up(self):
        """The lid's dark inside with its stiffening frame, the engine, and the stick that holds it."""
        h = A(0.8, deck_y(HOOD_HINGE), HOOD_HINGE)
        R = turn(-self.k["hood"], 0, 1.1)
        mv = (h - R @ h, R)
        lid = [[self.deck(u, z, 0.03) - A(0, 0.012, 0) for u in base.US] for z in (HOOD_HINGE + 0.01, 2.86, 3.12, 3.27)]
        self.skin(lid, (0, -1, 0.4), "under", 0.7, move=mv)
        self.slab((0.80, 0.60, 2.80), (0.34, 0.30, 0.52), "drum", 1.0)
        self.slab((0.80, 0.77, 2.78), (0.20, 0.05, 0.44), "steel", 1.2)
        self.pipe([(0.98, 0.74, 2.62), (1.12, 0.80, 2.70), (1.16, 0.74, 3.02)], [0.03] * 3, 6, "tyre", 0.8)
        self.turned((0.72, 0.80, 2.92), (0, 1, 0), (1, 0, 0), [(0.13, 0.0), (0.13, 0.06), (0.0, 0.065)], 9, "steel", dens=1.0)
        self.slab((1.25, 0.64, 2.62), (0.20, 0.20, 0.17), "seat", 1.0)                         # the battery
        tip = mv[0] + mv[1] @ A(1.30, 0.80, 3.05)
        self.pipe([(1.30, 0.74, 3.10), tuple(tip)], [0.012] * 2, 4, "boardy", 0.9)

    def windscreen(self, tag="card", u0=0.20, u1=1.42):
        """Something laid over the front glass, its foot under the wipers, one corner hanging loose."""
        rows = []
        for i, t in enumerate((0.98, 0.66, 0.34, 0.05)):
            row = []
            for k in range(6):
                x = u0 + (u1 - u0) * k / 5
                bow = 0.03 * (1 - (2 * (x / 1.6) - 1) ** 2)
                p = A(x, (roof := 1.335) * t + 0.905 * (1 - t), 1.985 * t + 2.375 * (1 - t) + bow) + A(0, 0.66, 0.75) * (0.022 + 0.010 * np.sin(k * 2.1 + i * 1.4))
                p += A(0, 0.02, 0.05) * (k == 5) * (i == 0)
                row.append(p)
            rows.append(row)
        self.skin(rows, (0, 0.66, 0.75), tag, 1.0)

    def blanket(self):
        """An old blanket over the bonnet, so the engine stays warm till morning."""
        rows = []
        for i, z in enumerate((2.44, 2.66, 2.90, 3.12, 3.27, 3.40)):
            row = []
            for k, u in enumerate(np.linspace(0.04, 1.0, 9)):
                p = self.deck(min(u, 0.985), min(z, 3.26), 0.03) + A(0, 0.018 + 0.008 * np.sin(k * 2.2 + i * 1.7), 0)
                if z > 3.3:                                        # hangs down over the grille, unevenly
                    p = p * A(1, 1, 0) + A(0, -0.12 - 0.07 * np.sin(k * 0.9), 3.405 + 0.012 * np.sin(k * 2.5))
                if k == 8:                                         # and down over one wing
                    p += A(0.10, -0.10 - 0.03 * np.sin(i * 1.9), 0)
                row.append(p)
            rows.append(row)
        self.skin(rows, (0, 1, 0), "blanket", 1.1)

    def boarded(self, s, z0, z1, y0=0.93, y1=1.27):
        """Plywood screwed on where a window was."""
        x = lambda y: 0.8 + s * (0.665 - 0.10 * (y - 0.87) / 0.44 + 0.014)
        self.skin([[(x(y1), y1, z0 + 0.10), (x(y1), y1 - 0.01, z1)], [(x(y0), y0, z0), (x(y0), y0 + 0.012, z1 + 0.05)]], (s, 0.2, 0), "boardy", 1.2)


def build(name, *extra):
    def f(S):
        c = Lot(S, name)
        for g in (c.sides, c.lids, c.cabin, c.inside, c.lamps, c.wheels):
            g()
        if name in WORK:
            c.underside()
        for g in extra:
            g(c)
        c.finish()
    return f


def planks(c):
    c.bars((1.06, 1.50, 1.90))
    r = np.random.default_rng(5)
    for i, x in enumerate((0.46, 0.62, 0.79, 0.93)):
        c.slab((x, 1.482 + 0.004 * i, 1.55 + r.normal(0, 0.10)), (0.13, 0.026, 2.3 + r.normal(0, 0.15)), "boardy", 0.7, r.normal(0, 1.4))
    c.slab((0.70, 1.512, 1.40), (0.12, 0.026, 2.0), "boardy", 0.7, 4)
    for z in (1.12, 1.86):                                         # tied down with cord
        c.pipe([(0.30, 1.46, z), (0.42, 1.515, z), (0.72, 1.545, z), (1.0, 1.51, z), (1.10, 1.46, z)], [0.007] * 5, 3, "seat", 0.6)


def moving_house(c):
    c.bars((0.55, 0.95, 1.35, 1.72))
    c.pipe([(0.50, 1.575, 0.22), (0.50, 1.585, 0.60), (0.505, 1.575, 1.40), (0.52, 1.56, 2.02)], [0.105, 0.112, 0.108, 0.10], 9, "rug", 0.9)
    c.turned((0.50, 1.575, 0.22), (0, 0, -1), (0, 1, 0), [(0.105, 0.0), (0.0, 0.004)], 9, "rug", dens=0.9)
    c.slab((0.95, 1.60, 0.98), (0.42, 0.26, 0.60), "card", 0.9, 4)
    c.slab((0.98, 1.56, 1.60), (0.34, 0.18, 0.30), "blanket", 0.9, -8)
    c.pipe([(0.28, 1.46, 1.02), (0.40, 1.70, 1.02), (0.74, 1.74, 1.0), (1.18, 1.735, 1.0), (1.32, 1.46, 0.98)], [0.007] * 5, 3, "seat", 0.6)


CARS = {
    "lot_d": build("lot_d", Lot.bonnet_up),
    "lot_e": build("lot_e", lambda c: c.windscreen("blanket")),
    "lot_f": build("lot_f"),
    "lot_g": build("lot_g", planks),
    "lot_h": build("lot_h"),
    "lot_i": build("lot_i", moving_house, lambda c: c.boarded(-1, 0.93, 1.45)),
    "lot_j": build("lot_j", Lot.windscreen),
    "lot_k": build("lot_k"),
    "lot_l": build("lot_l", Lot.blanket),
    "lot_m": build("lot_m", lambda c: c.bars((0.6, 1.1, 1.6))),
    "lot_n": build("lot_n"),
}


def middle(name):
    """The point of the car's own metres that stands at its 0, 0 in the game."""
    k = base.SPECS[name]
    return A(0.8, 0, (3.4 + k["middle"] + k["nose"] - k["tail"]) / 2)


def converter(name):
    """Middle of the converter, from the car's middle on the ground."""
    k = base.SPECS[name]
    z = np.mean(cars.CAT) + k["middle"] * np.interp(np.mean(cars.CAT), [0.96, 2.38], [0, 1])
    return A((1.21 - 0.8) * k["wide"], 0.066 + k["lift"], z - middle(name)[2])
