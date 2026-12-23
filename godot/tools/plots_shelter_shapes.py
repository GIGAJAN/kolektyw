"""The lean-to on the allotments where you live (#830), as simple shapes with a paint recipe each.

Its own frame: x along the front, y up, +z out of the open front; numbers in data/plots/shelter.json. Paint, boards and tin are the
site's (plots_site_shapes.py), the ticking and newspaper the cellar's. Four pictures: walls, roof, in (what is inside), yard (outside).
No two panels alike and none quite upright; dirt, rot and soot are laid over the whole hut by where they are in it.
"""
import numpy as np
from cellar_props_kit import A, mix, ramp, ss
from cellar_props_shapes import beam, flat_door, newspaper, plank, planks, ticking
from cellar_furniture_shapes import bucket
from plots_shapes import BLUE, GREEN, GREYP, OLD, felt, rust_run
from plots_site_shapes import bars, corrugated

ARMY = "GUARD_OLD_COAT_DARK CINDER LEAD_GREY CONCRETE_DARK"
TARP = "OIL_GREEN_DARK GRASS_DARK LAMPERIA_LINE GUARD_GREEN PAINT_GREEN_FADED"
OLDBRICK = "GUARD_BOOTS SOOT RUST FLOORBOARDS VARNISH DIRT"
WHITE = ("WHITEWASH_LIGHT", "WHITEWASH_DARK")


def under(cfg, z):
    """Height of the underside of the roof sheets."""
    return cfg["back"] + (cfg["front"] - cfg["back"]) * (z + cfg["size"][1] / 2) / cfg["size"][1]


def years(cfg):
    """What the weather and one man's fire did to the whole hut, by place in it."""
    hx, hz = cfg["hearth"]
    lamp = A(*cfg["lamp"]["at"])

    def f(c, rgb):
        P, y = c.P, c.P[..., 1]
        out = np.maximum(np.abs(P[..., 0]) / (cfg["size"][0] / 2), np.abs(P[..., 2]) / (cfg["size"][1] / 2)) > 1.0
        run = c.n((0.06, 5.0, 0.06), 92)                       # rain runs down the outside only
        rgb = rgb * (1 - 0.40 * (ss(0.52, 0.80, run) * ss(0.4, 1.7, y) * out)[..., None])
        rot = ss(0.60, 0.08, y - 0.45 * (c.n(0.2, 94) - 0.5))
        rgb = mix(rgb, ramp(c.fine, ["GRASS_DARK", "MOSS", "GRASS_DULL"]), rot * out * ss(0.45, 0.65, c.n(0.10, 95, 3)) * 0.55)
        rgb = mix(rgb, "MUD", (c.fine > 0.80) * ss(0.42, 0.06, y) * 0.8)
        d = P - A(hx, 0.4, hz)
        r = np.sqrt(d[..., 0] ** 2 + d[..., 2] ** 2 + (d[..., 1] * np.where(d[..., 1] > 0, 0.42, 1.2)) ** 2)
        rgb = mix(rgb, "SOOT", ss(1.00, 0.35, r + 0.4 * (c.n(0.14, 91) - 0.5)) * (P[..., 2] > 1.4) * 0.95)
        d = P - lamp - A(0, 0.25, 0)
        r = np.sqrt(d[..., 0] ** 2 + d[..., 2] ** 2 + (d[..., 1] * np.where(d[..., 1] > 0, 0.4, 1.6)) ** 2)
        return mix(rgb, "SOOT", ss(0.50, 0.15, r + 0.25 * (c.n(0.1, 97) - 0.5)) * ~out * 0.6)
    return f


def aged(S, n0, age):
    """Lays the weather over everything built since part n0."""
    for p in S.parts[n0:]:
        old = p["o"].get("decal")

        def f(c, rgb, old=old):
            q = old(c, rgb) if old else rgb
            return (age(c, q[0]), q[1]) if isinstance(q, tuple) else age(c, q)
        p["o"]["decal"] = f


def tarp(c, rgb, hem=0.10, own=0):
    """Lorry tarpaulin: washed-out green, white along the folds, patched, frayed below."""
    fold = c.n((0.05, 0.7, 0.05), 401 + own, 2)
    rgb = mix(rgb, "PAINT_GREEN_FADED", ss(0.62, 0.75, fold) * 0.55)
    for k in (0.33, 0.71):                                     # it lay folded for years
        rgb = mix(rgb, "FENCE_GREY", (np.abs(c.v - k * c.h) < 0.007) * (c.fine > 0.35) * 0.7)
    patch = c.rect(c.w * 0.55, c.h * 0.40, c.w * 0.55 + 0.24, c.h * 0.40 + 0.20, 0.008)
    rgb = mix(rgb, ramp(c.fine, ["CINDER", "FELT_GREY"]), patch * 0.9)
    rgb = mix(rgb, "WOOL", (np.abs(c.rect(c.w * 0.55 - 0.012, c.h * 0.40 - 0.012, c.w * 0.55 + 0.252, c.h * 0.40 + 0.212, 0.008) - patch) > 0.5) * ((c.u + c.v) % 0.03 < 0.014) * 0.8)
    rgb = mix(rgb, "MUD", ss(0.5, 0.8, c.n(0.18, 403 + own, 3)) * 0.5)
    low = c.v < c.h - 0.02 - hem * c.n((0.06, 9, 0.06), 404 + own)
    return rgb, (low & (c.n(0.07, 405 + own, 2) < 0.86)).astype(float)


def pallet(S, L=1.2, W=0.8, tone="grey", gone=()):
    """A transport pallet stood on end in the frame it is given: slats outside (-x), three bearers behind."""
    r = S.rng
    for z in (-W / 2 + 0.05, 0.0, W / 2 - 0.05):
        beam(S, (0.045, 0.0, z), (0.045, L, z + r.normal(0, 0.006)), (0.085, 0.085), tone="dark", dens=0.6, nails=())
    for i in range(8):
        if i not in gone:
            y = 0.055 + (L - 0.11) * i / 7
            beam(S, (-0.008, y + r.normal(0, 0.006), -W / 2), (-0.008, y + r.normal(0, 0.010), W / 2), (0.020, r.uniform(0.085, 0.115)), tone=(tone, "brown", "old")[r.integers(3)], j=0.003, back=0.7, backs="+x")


def slab(S, z0, z1, h, mat="wood", y0=0.03, lean=0.0, x=0.0, **o):
    """A whole sheet or door standing in the wall."""
    S.box((x, y0 + h / 2, (z0 + z1) / 2), (0.036, h, z1 - z0), mat, rot=(S.rng.normal(0, 0.8), 0, lean), j=0.006, back=0.8, backs="+x", **o)


def walls(S, cfg):
    r = S.rng
    W, D = cfg["size"]
    age, Y = years(cfg), lambda z: under(cfg, z)
    S.piece("walls")
    F = lambda x, z, ry, y=0.0: S.frame((x, y, z), (0, ry, 0))

    # posts: old railway sleepers and whatever trunk was at hand; the round purlins they carry
    F(0, 0, 0)
    x0, x1 = cfg["open"]["x"]

    def tarred(c, rgb):
        return mix(rgb, ramp(c.fine, ["COAL", "TAR"]), ss(0.42, 0.62, c.n((0.10, 0.5, 0.10), 411, 3)) * 0.65)
    for x, z, kind in ((-W / 2, D / 2, "s"), (x1 + 0.04, D / 2, "r"), (W / 2, D / 2, "s"), (-W / 2, 0.02, "r"), (W / 2, -0.02, "r"), (-W / 2, -D / 2, "s"), (0.10, -D / 2 - 0.05, "r"), (W / 2, -D / 2, "s")):
        top = Y(z) - 0.10
        q = A(x + r.normal(0, 0.03), top, z + r.normal(0, 0.02))
        if kind == "s":
            beam(S, (x, -0.04, z), q, (0.13, 0.19), tone="dark", shade=-0.08, j=0.010, skip="-y", decal=tarred, nails=())
        else:
            S.tube([(x, -0.05, z), (x + r.normal(0, 0.03), top * 0.5, z + 0.02), q], [0.075, 0.068, 0.060], 7, "bark", bump=0.006, dens=0.8)
    for z, y in ((D / 2, Y(D / 2)), (0.0, Y(0.0)), (-D / 2, Y(-D / 2))):
        S.tube([(-W / 2 - 0.20, y - 0.055, z), (0.1, y - 0.075, z + 0.02), (W / 2 + 0.22, y - 0.05, z)], [0.060, 0.055, 0.045], 7, "bark", bump=0.004, dens=0.7)

    n0 = len(S.parts)
    # back: a flat's front door, boards, wavy tin, a second door upside down, boards (along = towards -x)
    F(0, -D / 2, -90)
    h = Y(-D / 2) - 0.10
    planks(S, 0, 0.02, h, -2.2, -1.42, OLD, w=0.15, ragged=0.05)
    slab(S, -1.42, -0.64, h, tone="varnish", paint=("VARNISH_LIGHT", "VARNISH"), peel=0.60, lean=1.0, x=0.012, decal=flat_door)
    planks(S, 0, 0.02, h, -0.62, 0.36, OLD, w=0.15, ragged=0.04, gone=(3,))
    slab(S, 0.40, 1.16, h - 0.03, tone="grey", paint=BLUE, peel=0.62, lean=-1.2, x=-0.012, decal=lambda c, rgb: mix(rgb, "COAL", c.disc(c.w * 0.1, c.h * 0.55, 0.016)) if c.face in ("-x", "+x") else rgb)
    planks(S, 0, 0.02, h, 1.18, 2.2, OLD, w=0.16, ragged=0.05, gone=(2,))
    F(-0.10 - 0.02, -D / 2 - 0.05, 0)
    corrugated(S, 1.02, 1.35, n=13)
    F(1.0 - 2.75, -D / 2 - 0.05, 0)
    corrugated(S, 0.5, 1.6, n=7, paint=("PAINT_GREEN_FADED", "LAMPERIA_GREEN"), amount=0.6)
    F(0, -D / 2 - 0.045, -90)
    beam(S, (0, 0.55, -2.2), (0, 0.48, 1.3), (0.024, 0.09), tone="old")
    beam(S, (0, 1.42, -1.6), (0, 1.36, 2.2), (0.024, 0.08), tone="grey")

    # left: boards with a window frame and plastic sheet in it, then two pallets under a tarpaulin (along = towards the front)
    F(-W / 2, 0, 0)
    a, b, y0, y1 = -1.28, -0.30, 0.86, 1.50
    planks(S, 0, 0.02, y0 - 0.02, a - 0.12, b + 0.12, OLD, w=0.16, ragged=0.02)
    planks(S, 0, y1 + 0.04, Y(-0.8) - 0.10, a - 0.12, b + 0.12, OLD, w=0.17, ragged=0.03)
    planks(S, 0, 0.02, Y(-1.4) - 0.1, -1.45, a - 0.02, OLD, w=0.17)
    planks(S, 0, 0.02, Y(-0.2) - 0.1, b + 0.02, -0.04, OLD, w=0.2)
    for p, q in (((-0.01, y0, a - 0.03), (-0.01, y0 - 0.01, b + 0.03)), ((-0.01, y1, a - 0.03), (-0.01, y1 + 0.015, b + 0.03)), ((-0.01, y0, a), (-0.01, y1, a)), ((-0.01, y0, b), (-0.01, y1, b)), ((-0.006, y0, (a + b) / 2 + 0.05), (-0.006, y1, (a + b) / 2 + 0.04))):
        beam(S, p, q, (0.045, 0.060), tone="grey", paint=WHITE, peel=0.62)

    def sheet(c, rgb):                                         # greenhouse foil: milky, creased, wet dirt in the folds
        fold = c.n((0.06, 0.5, 0.06), 331, 2)
        rgb = ramp(0.30 + 0.85 * (fold - 0.3) + 0.2 * (c.fine - 0.5), "ETERNIT_DARK TILE_GREEN_GREY ETERNIT_LIGHT CONCRETE_LIGHT WHITEWASH_LIGHT".split())
        rgb = mix(rgb, "MUD", ss(0.50, 0.80, c.n(0.15, 332, 3)) * 0.6)
        torn = c.poly([(c.w * 0.70, c.h), (c.w * 0.82, c.h * 0.62), (c.w * 0.93, c.h)])
        return rgb, 1.0 - torn
    S.grid([[(-0.030 - 0.018 * np.sin(1.7 * k + i), y1 + 0.02 - (y1 - y0 + 0.05) * i / 3, a - 0.02 + (b - a + 0.04) * k / 5) for k in range(6)] for i in range(4)], "stuff", layer="cut", names="TILE_GREEN_GREY", decal=sheet)
    for z, gone, tilt in ((0.42, (5,), 1.5), (1.02, (2,), -2.0)):
        S.frame((-W / 2 + 0.02, 0.02, z + (0.02 if z > 1 else 0)), (tilt, 0, 0))
        pallet(S, 1.22, 0.62 if z < 1 else 0.60, gone=gone)
    F(-W / 2, 0, 0)
    n = 9
    g = [[(-0.085 - 0.035 * np.sin(1.9 * k + 0.6 * i) * (0.25 + i / 5) - 0.05 * np.sin(np.pi * i / 6), Y(-0.05 + 1.60 * k / (n - 1)) - 0.03 - (1.72 + 0.10 * np.sin(k)) * i / 6, -0.06 + 1.62 * k / (n - 1)) for k in range(n)] for i in range(7)]
    S.grid(g, "cloth", layer="cut", names=TARP, weave=0.03, dens=0.95, decal=tarp)

    # right: plywood, a door off a shed, tin (along = towards the back)
    F(W / 2, 0, 180)

    def ply(c, rgb):
        if c.face not in ("-x", "+x"):
            return rgb
        wet = ss(0.35, 0.0, 1 - c.v / c.h + 0.5 * (c.n(0.15, 421) - 0.5))
        rgb = mix(rgb, "WOOD_DARK", wet * 0.6)
        rgb = mix(rgb, "MUD", ss(0.02, -0.01, c.edge - 0.10 * c.n((0.05, 0.2, 0.05), 6)) * 0.6)
        if c.face == "-x":
            rgb = mix(rgb, "BRICK_SOOT", c.text("ТАРА 7", 0.14, 0.35, 0.10, 0.018, 13) * (c.n(0.04, 422) > 0.36) * 0.85)
        return mix(rgb, "TAR", sum(c.disc(u, v, 0.009) for u in (0.03, c.w - 0.03) for v in np.linspace(0.05, c.h - 0.05, 6)))
    slab(S, -1.42, -0.36, Y(0.4) - 0.14, tone="newer", x=0.0, lean=0.7, decal=ply)
    planks(S, 0.0, 0.02, Y(0) - 0.12, -0.34, 0.34, OLD, w=0.16, ragged=0.04)
    slab(S, 0.36, 1.06, Y(-1.0) - 0.12, tone="old", paint=GREEN, peel=0.55, x=-0.01, lean=-1.4)
    planks(S, 0.0, 0.02, Y(-1.3) - 0.10, 1.08, 1.45, OLD, w=0.17)
    beam(S, (-0.035, 0.62, -1.45), (-0.035, 0.70, 1.45), (0.024, 0.10), tone="grey")

    # the closed half of the front: a door that opens nowhere, and flat tin behind the hearth
    F(0, D / 2, 90)
    slab(S, x1 + 0.08, 1.06, 1.94, tone="grey", paint=WHITE, peel=0.58, x=-0.012, lean=1.2, decal=lambda c, rgb: mix(rust_run(c, rgb, c.w * 0.86, c.h * 0.48, 0.3, 0.02), "COAL", c.disc(c.w * 0.86, c.h * 0.47, 0.018)) if c.face == "-x" else rgb)

    def plate(c, rgb):
        for u in (0.12, 0.5, 0.9):
            rgb = rust_run(c, rgb, u * c.w, 0.03, 0.5, 0.03)
        return mix(rgb, "COAL", sum(c.disc(u * c.w, v, 0.010) for u in (0.04, 0.5, 0.96) for v in (0.03, c.h / 2, c.h - 0.05)))
    S.box((0.0, 0.86, 1.64), (0.010, 1.66, 1.14), "metal", rot=(1.0, 0, 0), j=0.010, paint=("LEAD_GREY", "FENCE_GREY"), amount=0.78, decal=plate, back=0.7, backs="+x")
    planks(S, 0.02, 1.62, Y(D / 2) - 0.10, 1.06, 2.2, OLD, w=0.17, ragged=0.02)
    beam(S, (-0.02, 2.02, x1), (-0.02, 1.98, 1.12), (0.024, 0.15), tone="old")
    aged(S, n0, age)

    # a blanket on a wire, pushed to the side: the only door there is
    F(0, 0, 0)
    n0 = len(S.parts)
    g = [[(x0 + 0.12 + (0.50 - 0.16 * np.sin(np.pi * min(i / 5, 1))) * k / 9, Y(D / 2) - 0.13 - 1.78 * i / 6, D / 2 + 0.02 + 0.050 * (-1) ** k * (0.6 + 0.08 * i)) for k in range(10)] for i in range(7)]

    def hung(c, rgb):
        rgb = mix(rgb, "WHITEWASH_DARK", ((np.abs(c.v - 0.18) < 0.018) | (np.abs(c.v - 0.25) < 0.008)) * 0.55)
        return mix(rgb, "MUD", ss(0.5, 0.0, c.P[..., 1] + 0.4 * (c.n(0.1, 431) - 0.5)) * 0.8), (c.v < c.h - 0.10 * c.n((0.05, 9, 0.05), 432)).astype(float)
    S.grid(g, "cloth", layer="cut", names="GUARD_BOOTS SOOT CINDER MORTAR_DARK", weave=0.04, dens=0.8, decal=hung)
    aged(S, n0, age)
    S.tube([(x0, Y(D / 2) - 0.13, D / 2 + 0.03), (x1, Y(D / 2) - 0.15, D / 2 + 0.03)], 0.006, 3, "metal", caps=False, dens=0.4, solid=False)


def eternit(c, rgb):
    """Asbestos-cement sheet: grey, black rain dirt running down the waves, lichen in rounds, a gnawed edge, two bolts."""
    t = 0.55 + 0.5 * (c.n(0.3, 441, 3) - 0.5) + 0.22 * (c.fine - 0.5)
    rgb = ramp(t, "CINDER ETERNIT_DARK ETERNIT ETERNIT_LIGHT".split())
    rgb = mix(rgb, "TAR", ss(0.55, 0.80, c.n((0.05, 0.9, 0.9), 442)) * 0.55)
    rgb = mix(rgb, ramp(c.fine, ["MOSS", "LICHEN", "ETERNIT_LIGHT"]), ss(0.63, 0.70, c.n(0.10, 443, 3)) * 0.75)
    for u in (0.22, 0.74):
        rgb = mix(rust_run(c, rgb, c.w * u, 0.10, 0.4, 0.02), "COAL", c.disc(c.w * u, 0.10, 0.014))
    e = np.minimum(np.minimum(c.u, c.w - c.u), np.minimum(c.v, c.h - c.v))
    return rgb, (e + 0.10 * (c.n(0.09, 444 + c.seed % 50, 2) - 0.70) > 0).astype(float)


def wavy(c, rgb):
    for u in (0.2, 0.5, 0.8):
        rgb = mix(rust_run(c, rgb, c.w * u, 0.08, 0.5, 0.03), "COAL", c.disc(c.w * u, 0.08, 0.012))
    rgb = mix(rgb, "WOOD_DARK", np.full(c.u.shape, 0.42))      # old rust is brown; brighter it turns red under the lamp
    rgb = mix(rgb, "TAR", ss(0.55, 0.8, c.n((0.06, 0.9, 0.9), 451)) * 0.4)
    e = np.minimum(np.minimum(c.u, c.w - c.u), np.minimum(c.v, c.h - c.v))
    return rgb, (e + 0.08 * (c.n(0.06, 452 + c.seed % 50, 2) - 0.68) > 0).astype(float)


def roof(S, cfg):
    """Two rows of whatever sheets there were, lapped, none square to the next; tyres, bricks and a rail end keep them down."""
    r = S.rng
    W, D, o = *cfg["size"], cfg["overhang"]
    Y = lambda z: under(cfg, z)
    S.piece("roof")

    def one(x, w, z0, z1, kind, lift, skew, slip=0.0):
        n = int(w / (0.085 if kind == "e" else 0.062)) | 1
        amp = 0.024 if kind == "e" else 0.013
        g = []
        for i in range(4):                                     # row 0 = the high front edge
            z = z1 + (z0 - z1) * i / 3 + slip
            sag = 0.012 * np.sin(np.pi * i / 3)
            g.append([(x + w * (k / (n - 1) - 0.5) + skew * (z - (z0 + z1) / 2), Y(z) + 0.028 + lift + amp * (-1) ** k - sag - (0.035 * abs(np.sin(k * 0.5 + x)) if i in (0, 3) and kind != "e" else 0), z) for k in range(n)])
        if kind == "e":
            S.grid(g, "stuff", layer="cut", names="ETERNIT", dens=0.8, decal=eternit, dust=0.5)
        else:
            paint = {"t": GREYP, "g": GREEN, "b": BLUE}[kind]
            S.grid(g, "metal", layer="cut", paint=paint, amount=0.86 if kind == "t" else 0.62, dens=0.8, decal=wavy, dust=0.5)
    zb, zf = -D / 2 - o["back"], D / 2 + o["front"]
    x = -W / 2 - o["side"]
    for i, (w, kind, skew, slip) in enumerate(((1.10, "e", 0.01, 0.0), (0.98, "t", -0.03, -0.08), (1.10, "e", 0.0, 0.03), (1.00, "g", 0.02, -0.05), (1.12, "t", -0.01, 0.02))):
        one(x + w / 2, w, zb, 0.22, kind, 0.012 * (i % 2), skew, slip)
        x += w - 0.085
    x = -W / 2 - o["side"] - 0.03
    for i, (w, kind, skew, slip) in enumerate(((0.95, "t", 0.03, 0.05), (1.12, "e", -0.01, -0.06), (1.00, "b", 0.02, 0.07), (1.12, "e", 0.015, -0.02), (1.14, "t", -0.03, 0.04))):
        one(x + w / 2, w, -0.02, zf, kind, 0.045 + 0.012 * (i % 2), skew, slip)
        x += w - 0.075
    tilt = -np.degrees(np.arctan2(cfg["front"] - cfg["back"], D))

    S.frame((-0.75, Y(0.15) + 0.115, 0.15), (tilt - 1.5, 6, 0))  # tar paper over the hole between two sheets
    S.grid([[(-0.55 + 1.1 * k / 5, 0.012 * np.sin(2.1 * k + i) - (0.03 if i in (0, 3) else 0), 0.42 - 0.84 * i / 3) for k in range(6)] for i in range(4)], "stuff", layer="cut", names="TAR", dens=0.8, dust=0.6, decal=lambda c, rgb: felt(c))

    def tyre(x, z, big, ry):
        S.frame((x, Y(z) + 0.115, z), (tilt, ry, 0))

        def tread(c, rgb):
            rgb = rgb * (1 - 0.4 * (np.sin(c.u * 70) > 0.3) * (np.abs(c.v - c.h * 0.46) < 0.09))[..., None]
            return mix(rgb, ramp(c.fine, ["MUD", "MOSS"]), ss(0.55, 0.75, c.n(0.10, 461, 2)) * 0.7)
        S.lathe((0, 0, 0), [(a * big, y * big) for a, y in ((0.20, 0.10), (0.205, 0.02), (0.27, 0.0), (0.33, 0.03), (0.345, 0.09), (0.33, 0.15), (0.27, 0.185), (0.205, 0.17), (0.20, 0.10))], 11, "stuff", caps=False, names="COAL TAR FELT_GREY", bump=0.006, decal=tread, dens=0.8)
    tyre(-1.50, 1.52, 1.0, 10)
    tyre(0.95, 1.50, 0.92, 70)
    tyre(1.55, -0.72, 1.0, 130)
    for x, z in ((-0.55, 1.62), (-0.32, 1.66), (0.02, 0.95), (1.85, 1.55), (2.12, 0.75), (-2.15, -0.9), (-1.2, -1.45), (-0.95, -1.5), (0.45, -1.3), (0.6, -0.4)):
        up = 0.155 if z > -0.02 else 0.10
        S.frame((x, Y(z) + up, z), (tilt, r.uniform(0, 180), 0))
        S.box((0, 0, 0), (0.25, 0.115, 0.12) if x > -2 else (0.38, 0.19, 0.19), "stuff" if x > -2 else "concrete", j=0.008, dens=0.9, names=OLDBRICK)
    S.frame((-1.15, Y(-0.75) + 0.12, -0.75), (tilt, 14, 0))
    beam(S, (-0.85, 0, 0), (0.75, 0.02, 0.05), (0.10, 0.13), tone="dark", j=0.012, nails=())
    S.frame()


def inside(S, cfg):
    r = S.rng
    W, D = cfg["size"]
    age = years(cfg)
    S.piece("in")
    S.frame()

    # trodden earth, boards on it where the feet go, a rag rug by the bed
    S.grid([[(-W / 2 + W * k / 8, (0.032 + r.normal(0, 0.004)) if 0 < i < 6 else (-0.03 if i == 6 else 0.03), -D / 2 + (D + 0.40) * i / 6) for k in range(9)] for i in range(7)], "stuff", names="COAL MUD GUARD_BOOTS WOOD_DARK CINDER", big=0.8, cell=0.3, dens=0.55, dust=0.3, damp=0.4,
           decal=lambda c, rgb: mix(rgb, "WOOL_DARK", (c.n(0.035, 471, 2) > 0.80) * 0.7))
    x = -1.95
    while x < 1.3:
        w = r.uniform(0.13, 0.21)
        z0, z1 = r.uniform(-0.62, -0.45), r.uniform(0.85, 1.35)
        if r.random() > 0.12:
            beam(S, (x + w / 2, 0.045, z0), (x + w / 2 + r.normal(0, 0.012), 0.043, z1), (w - 0.012, 0.024), tone=("dark", "old", "brown", "grey")[r.integers(4)], paint=("FLOORBOARDS", "VARNISH") if r.random() < 0.35 else None, peel=0.75, dens=0.75, back=0.12, backs="-y", dust=0.45)
        x += w

    def rug(c, rgb):
        k = np.floor((c.v + 0.012 * (c.n(0.05, 481) - 0.5)) / 0.045).astype(int)
        names = ("WOOL_DARK", "OXIDE_RED", "SOOT", "GUARD_OLD_CAP_TOP", "WALLPAPER_DARK", "BRICK_SOOT", "CINDER")
        rgb = rgb * 0
        for i, n in enumerate(names):
            rgb = mix(rgb, n, ((k * 5 + k // 3) % 7 == i) * 1.0)
        rgb = rgb * (0.80 + 0.35 * (np.sin(c.u * 190) > 0) * (c.fine > 0.2))[..., None]
        rgb = mix(rgb, "MUD", ss(0.42, 0.75, c.n(0.18, 482, 3)) * 0.65)
        return rgb, (np.minimum(c.u, c.w - c.u) > 0.03 * c.n(0.02, 483)).astype(float)
    S.frame((-0.75, 0.064, 0.36), (0, 7, 0))
    S.grid([[(0.62 - 1.24 * i / 5, 0.006 + 0.010 * (i == 4) * (k > 1), -0.28 + 0.56 * k / 3) for k in range(4)] for i in range(6)], "stuff", layer="cut", names="WOOL_DARK", dens=1.0, decal=rug, dirt=0.6)

    # the iron bed: head by the lamp, a net that has sagged, a striped mattress, one grey army blanket
    bx, _, bz = cfg["bed"]["at"]
    L, B = 1.90, 0.80
    iron = dict(paint=GREYP, amount=0.52, dens=0.9)
    S.frame((bx + L / 2, 0.05, bz), (0, 90, -3))
    bars(S, B, 0.98, gone=1, bent=3, **iron)
    S.frame((bx - L / 2, 0.05, bz), (0, 90, 2))
    bars(S, B, 0.74, gone=4, bent=2, **iron)
    S.frame((bx, 0, bz))
    for s in (-1, 1):
        S.box((0, 0.31, s * (B / 2 - 0.015)), (L, 0.045, 0.020), "metal", **iron)
    # low = how far the middle hangs
    sag = lambda u, v: -0.085 * np.sin(np.pi * u) ** 1.2 * (1 - 0.35 * abs(2 * v - 1)) + 0.010 * np.sin(7 * u + 3 * v)
    us, vs = np.linspace(0, 1, 10), np.linspace(0, 1, 6)
    for y, up in ((0.455, 1), (0.335, -1)):
        g = [[(-L / 2 + 0.03 + (L - 0.06) * u, y + sag(u, v) - (0.03 if up > 0 and v in (0, 1) else 0), (B / 2 - 0.02) * (2 * v - 1)) for u in us] for v in (vs if up > 0 else vs[::-1])]
        S.grid(g, "cloth", names="SILICATE_DARK WHITEWASH_DARK PLASTER", weave=0.03, dens=0.95 if up > 0 else 0.3, decal=ticking, damp=0)
    for s in (-1, 1):
        g = [[(q * s, y + sag((q * s + L / 2) / L, 0) - (0.03 if y > 0.4 else 0), s * (B / 2 - 0.02 + 0.012 * (y < 0.4))) for q in np.linspace(-L / 2 + 0.03, L / 2 - 0.03, 10)] for y in (0.455, 0.335)]
        S.grid(g, "cloth", names="SILICATE_DARK WHITEWASH_DARK PLASTER", weave=0.03, dens=0.8, decal=ticking, damp=0)

    def army(c, rgb):
        rgb = mix(rgb, "TAR", ((np.abs(c.u - 0.10) < 0.020) | (np.abs(c.u - 0.16) < 0.008)) * 0.75)       # the dark stripes at the foot
        rgb = mix(rgb, "SOOT", ss(0.60, 0.78, c.n(0.13, 491, 3)) * 0.6)
        hole = c.n(0.045, 492, 2) > 0.86
        patch = c.rect(c.w * 0.62, c.h * 0.52, c.w * 0.62 + 0.15, c.h * 0.52 + 0.13, 0.006)
        rgb = mix(rgb, "WOOL_DARK", patch * 0.8)
        return rgb, 1.0 - hole * 1.0
    g = []
    for v in np.linspace(0, 1, 9):                             # thrown back at the pillow, hanging over the front edge
        row = []
        for k, u in enumerate(np.linspace(0, 1, 11)):
            xx = -L / 2 + 0.03 + (1.12 + 0.18 * np.sin(2.6 * v + 0.4)) * u
            uu = (xx + L / 2) / L
            if v < 0.66:
                q = v / 0.66
                p = A(xx, 0.476 + sag(uu, q) + 0.018 * np.sin(9 * u + 5 * q) + 0.035 * ss(0.85, 1.0, u), -B / 2 + 0.03 + (B - 0.02) * q)
            else:
                q = (v - 0.66) / 0.34
                p = A(xx + 0.02 * q, 0.476 + sag(uu, 1) - 0.02 - (0.27 + 0.08 * np.sin(4 * u + 1)) * q, B / 2 + 0.02 + 0.022 * np.sin(11 * u) * q)
            row.append(p)
        g.append(row)
    S.grid(g, "cloth", layer="cut", names=ARMY, weave=0.05, dens=1.0, decal=army, damp=0, dust=0.4)
    pil = lambda c, rgb: mix(rgb, "WOOD", np.exp(-((c.n(0.12, 495, 2) - 0.60) / 0.03) ** 2) * 0.5)
    S.frame((bx + L / 2 - 0.24, 0.475, bz - 0.02), (3, 8, 5))
    g = [[(0.17 * x * (1 - 0.12 * abs(z)), 0.060 * (1 - abs(x) ** 3) * (1 - abs(z) ** 3) - 0.018 * np.exp(-(x * x + z * z) * 4) + r.normal(0, 0.003), 0.29 * z * (1 - 0.10 * abs(x))) for x in np.linspace(-1, 1, 6)] for z in np.linspace(-1, 1, 7)]
    S.grid(g, "cloth", names="WOOL_DARK WALLPAPER_DARK WHITEWASH_DARK PLASTER", weave=0.03, dens=1.3, decal=pil, damp=0)

    # a fruit crate on its side for a table: lamp, a mug, a heel of bread on paper
    cx, cz = cfg["crate"]
    S.frame((cx, 0.045, cz), (0, -5, 0))
    for x in (-0.19, 0.19):
        for z in (-0.20, 0.20):
            beam(S, (x, 0, z), (x, 0.44, z), (0.028, 0.028), tone="dark", nails=())
    for i in range(4):
        y = 0.05 + 0.115 * i
        beam(S, (-0.205, y, -0.215), (-0.205, y + r.normal(0, 0.006), 0.215), (0.010, 0.088), tone=("brown", "grey")[i % 2])
        beam(S, (0.205, y, -0.215), (0.205, y + r.normal(0, 0.006), 0.215), (0.010, 0.088), tone=("grey", "brown")[i % 2])
        beam(S, (-0.2, y, -0.212), (0.2, y, -0.212), (0.09, 0.010), tone="old")
    for i in range(3):
        z = -0.15 + 0.15 * i
        beam(S, (-0.225, 0.452, z), (0.225, 0.452 + r.normal(0, 0.003), z + r.normal(0, 0.004)), (0.014, 0.138), tone=("brown", "old", "grey")[i], dens=1.5,
             decal=lambda c, rgb: mix(rgb, "TAR", (np.abs(np.hypot(c.P[..., 0] - cx + 0.10, c.P[..., 2] - cz - 0.09) - 0.042) < 0.005) * 0.6))
    beam(S, (-0.2, 0.05, 0.19), (0.2, 0.06, 0.19), (0.09, 0.012), tone="brown")
    S.lathe((-0.12, 0.05, 0.02), [(0.045, 0), (0.05, 0.02), (0.05, 0.13), (0.047, 0.14)], 8, "stuff", names="COAL OIL_GREEN_DARK MOSS WALLPAPER_DARK", dens=1.6)
    S.lathe((0.07, 0.05, 0.04), [(0.038, 0), (0.04, 0.16), (0.022, 0.20), (0.022, 0.215)], 7, "stuff", names="OIL_GREEN_DARK GAS_BOTTLE_GREEN LAMPERIA_GREEN", dens=1.6)
    lx, ly, lz = cfg["lamp"]["at"]
    S.frame((lx, 0.502, lz), (0, 20, 1.5))
    S.lathe((0, 0, 0), [(0.062, 0), (0.064, 0.012), (0.030, 0.026), (0.028, 0.034), (0.060, 0.048), (0.066, 0.075), (0.050, 0.102), (0.026, 0.112), (0.030, 0.128), (0.034, 0.136)], 9, "metal", paint=("GUARD_BRASS", "WALLPAPER_DARK"), amount=0.42, dens=2.0, bump=0.001)
    S.tube([(0.03, 0.118, 0), (0.062, 0.118, 0)], 0.004, 4, "metal", dens=2)
    S.lathe((0.07, 0.118, 0), [(0.013, 0), (0.013, 0.004)], 7, "metal", axis=(1, 0, 0), dens=2)
    S.piece("glow")                                            # the glass: the only thing here that shines (tools/build_plots_shelter.gd)

    def glass(c, rgb):
        rgb = ramp(1.05 - np.abs(c.v / c.h - 0.72) * 1.5 + 0.2 * (c.fine - 0.5), "WOOD_DARK VARNISH_LIGHT STRAW GUARD_BRASS PAPER TEXT_PAPER".split())
        return mix(rgb, "SOOT", ss(0.30, 0.05, c.v / c.h + 0.3 * (c.n(0.03, 499) - 0.5)) * 0.9)
    S.lathe((0, 0.134, 0), [(0.030, 0), (0.043, 0.030), (0.040, 0.060), (0.026, 0.095), (0.022, 0.165), (0.024, 0.170)], 9, "stuff", caps=False, names="PAPER", dens=2.4, dust=0, dirt=0, damp=0, decal=glass)
    S.piece("in")

    # on the back wall: newspaper against the draught, a coat on a nail, a shelf with jars
    S.frame()

    def news(c, rgb):
        rows = ((c.v % 0.026) < 0.012) & (c.n((0.012, 9, 0.012), 6, 1) > 0.3) & (c.edge > 0.02) & ((c.u / c.w * 3) % 1 > 0.06)
        rgb = mix(rgb, "CINDER", rows * 0.6)
        if c.seed % 2:
            rgb = mix(rgb, "TAR", c.text("ВЕСТИ", 0.05, 0.03, 0.055, 0.012, c.seed % 50))
        rgb = mix(rgb, "MORTAR_DARK", c.rect(c.w * 0.55, c.h * 0.4, c.w * 0.9, c.h * 0.65, 0.004) * 0.7)
        rgb = mix(rgb * 0.86, "WOOD", ss(0.42, 0.68, c.n((0.12, 0.5, 0.12), 502, 3)) * 0.65)          # rain that came through
        return age(c, rgb), (c.edge + 0.16 * (c.n(0.07, 4, 3, True) - 0.60) > 0).astype(float)
    zz = -D / 2 + 0.050
    for i, (x, y, w, h, t) in enumerate(((-1.95, 1.22, 0.42, 0.58, 3), (-1.52, 1.17, 0.42, 0.60, -2), (-1.08, 1.25, 0.44, 0.56, 1.5), (-0.62, 1.16, 0.44, 0.60, -4), (0.62, 1.05, 0.42, 0.58, 5), (-0.20, 1.24, 0.42, 0.56, 2))):
        a = np.radians(t)
        q = [A(x, y, zz + 0.004 * (i % 3)) + A(u * w / 2 * np.cos(a) - v * h / 2 * np.sin(a), u * w / 2 * np.sin(a) + v * h / 2 * np.cos(a), 0) for u, v in ((-1, 1), (1, 1), (1, -1), (-1, -1))]
        S.quad(*q, "paper", layer="cut", names="CINDER MORTAR_GREY FENCE_GREY GUARD_HAIR WHITEWASH_DARK", dens=1.0, damp=0, decal=news)

    def coat(c, rgb):
        rgb = mix(rgb, "COAL", (np.abs(c.u - c.w * 0.5) < 0.007) * 0.8)
        for v in (0.30, 0.45, 0.60):
            rgb = mix(rgb, "GUARD_BUCKLE", c.disc(c.w * 0.54, c.h * v, 0.011))
        rgb = mix(rgb, "TAR", (np.abs(c.v - c.h * 0.66) < 0.006) * (np.abs(c.u / c.w - 0.5) > 0.14) * 0.8)
        u, v = np.abs(c.u / c.w - 0.5), c.v / c.h
        arm = u - 0.13 - 0.33 * ss(0.0, 0.16, v) + 0.17 * ss(0.66, 0.68, v)                        # sleeves end above the skirt
        rgb = mix(rgb, "COAL", (np.abs(u - 0.27 - 0.03 * v) < 0.018) * (v > 0.17) * (v < 0.67) * 0.9)
        rgb = mix(rgb, "GUARD_FUR", ss(0.10, 0.06, v + 0.06 * (c.n(0.03, 513) - 0.5)) * (u < 0.2) * 0.9)
        return rgb, ((arm < 0) & (c.v < c.h - 0.04 * c.n((0.05, 9, 0.05), 512))).astype(float)
    S.grid([[(0.98 + (k / 6 - 0.5) * 0.62, 1.62 - 1.02 * i / 5 - 0.10 * abs(k / 6 - 0.5) * (i == 0), zz + 0.05 + 0.030 * (-1) ** k * (0.3 + 0.12 * i) - 0.05 * abs(k / 6 - 0.5)) for k in range(7)] for i in range(6)], "cloth", layer="cut", names="GUARD_COAT GUARD_OLD_COAT_DARK GUARD_OLD_COAT LEAD_GREY", dens=1.1, dust=0.4, decal=coat, damp=0)
    beam(S, (-1.75, 1.60, zz + 0.09), (-0.72, 1.585, zz + 0.10), (0.022, 0.17), tone="old")
    for x in (-1.6, -0.85):
        beam(S, (x, 1.44, zz + 0.01), (x, 1.58, zz + 0.14), (0.018, 0.03), tone="dark", nails=())
    for x, h, rr, names in ((-1.62, 0.15, 0.045, "GLASS_DIRTY MOSS GAS_BOTTLE_GREEN"), (-1.50, 0.13, 0.042, "BRICK_SOOT BRICK_DARK OXIDE_RED"), (-1.36, 0.11, 0.05, "RUST OXIDE_RED LEAD_GREY"), (-1.02, 0.15, 0.045, "GLASS_DIRTY VARNISH WALLPAPER_DARK"), (-0.90, 0.09, 0.035, "LEAD_GREY ALUMINIUM RUST")):
        S.lathe((x, 1.605, zz + 0.09 + r.normal(0, 0.015)), [(rr, 0), (rr, h * 0.8), (rr * 0.85, h * 0.88), (rr * 0.85, h)], 7, "stuff", names=names, dens=1.2, damp=0)

    # rubber boots by the bed's foot, a bucket under the drip
    for i, x in enumerate((-2.02, -1.90)):
        S.frame((x, 0.055, 0.02 + 0.05 * i), (0, 160 + 25 * i, (0, 9)[i]))
        S.box((0, 0.045, 0.055), (0.095, 0.085, 0.25), "stuff", names="COAL TAR FELT_GREY", j=0.008, taper=A(0.8, 0.86), dens=1.1)
        S.lathe((0, 0.07, -0.02), [(0.052, 0), (0.055, 0.12), (0.062, 0.25)], 7, "stuff", names="COAL TAR FELT_GREY", squash=A(0.9, 1, 1.1), bump=0.004, dens=1.0, capmat=("stuff", dict(names="NEAR_BLACK COAL NEAR_BLACK")))
    bucket(S, (0.75, 0.045, -1.18), 40, ("FENCE_GREY", "LEAD_GREY"), "slops", -20)
    S.frame()


def yard(S, cfg):
    r = S.rng
    age = years(cfg)
    hx, hz = cfg["hearth"]
    S.piece("yard")

    # the hearth: bricks without mortar on three sides, two bars across, a black kettle
    def burnt(c, rgb):
        d = np.hypot(c.P[..., 0] - hx, c.P[..., 2] - hz)
        return mix(rgb, ramp(c.fine, ["COAL", "SOOT"]), ss(0.42, 0.16, d + 0.25 * (c.n(0.08, 521) - 0.5)) * 0.9)
    for lay in range(3):
        y = 0.055 + 0.113 * lay
        for x, z, t in ((-0.30, -0.10, 90), (-0.30, 0.15, 90), (-0.17, -0.20, 0), (0.09, -0.20, 0), (0.30, -0.12, 90), (0.30, 0.13, 90)):
            if lay == 2 and (x, z) == (0.30, 0.13):
                continue
            S.frame((hx + x + 0.06 * (lay % 2) * (t == 0) + r.normal(0, 0.008), y, hz + z + r.normal(0, 0.008)), (0, t + r.normal(0, 4), 0))
            S.box((0, 0, 0), (0.25, 0.108, 0.12), "stuff", names=OLDBRICK, big=0.8, cell=0.09, j=0.007, decal=burnt, dens=0.95)
    S.frame((hx, 0, hz))
    S.grid([[(-0.24 + 0.48 * k / 4, 0.03 + 0.06 * np.sin(np.pi * k / 4) * np.sin(np.pi * i / 3) + r.normal(0, 0.008), -0.14 + 0.46 * i / 3) for k in range(5)] for i in range(4)], "stuff", names="COAL SOOT CINDER MORTAR_GREY", cell=0.06, big=0.9, decal=lambda c, rgb: mix(rgb, "SILICATE_DARK", (c.n(0.05, 522, 2) > 0.66) * 0.6))
    for i in range(4):
        beam(S, (r.uniform(-0.12, 0.0), 0.08 + 0.02 * i, r.uniform(-0.05, 0.10)), (r.uniform(0.02, 0.15), 0.10 + 0.01 * i, r.uniform(0.12, 0.34)), (0.03, 0.035), "stuff", names="COAL SOOT CINDER")
    for z in (-0.10, 0.03):
        S.tube([(-0.38, 0.355, z), (0.36, 0.350, z + 0.02)], 0.009, 5, "metal", amount=0.9)

    def enamel(c, rgb):
        if c.face != "skin":
            return rgb
        for i, (u, v, q) in enumerate(((0.15, 0.55, 0.03), (0.42, 0.35, 0.022), (0.70, 0.60, 0.035))):
            d = np.hypot(c.u - u * c.w, c.v - v * c.h) + 0.03 * (c.n(0.03, 531 + i) - 0.5)
            rgb = mix(mix(rgb, "COAL", (d < q) * 0.9), "RUST_BRIGHT", (d < q * 0.5) * 0.7)
        return mix(rgb, "COAL", ss(0.10, 0.0, c.P[..., 1] - 0.41 + 0.10 * (c.n(0.04, 535) - 0.5)) * 0.95)
    S.frame((hx - 0.06, 0.362, hz - 0.03), (0, 155, 2))
    S.lathe((0, 0, 0), [(0.095, 0), (0.108, 0.02), (0.112, 0.06), (0.092, 0.125), (0.060, 0.150), (0.055, 0.158), (0.020, 0.170), (0.012, 0.176), (0.014, 0.192)], 10, "metal", paint=BLUE, amount=0.30, dens=1.7, bump=0.002, tone=-0.15, decal=enamel)
    S.tube([(0.095, 0.055, 0), (0.155, 0.090, 0), (0.200, 0.165, 0)], [0.024, 0.017, 0.012], 6, "metal", paint=BLUE, tone=-0.15, amount=0.4, dens=1.6)
    S.tube([(-0.080, 0.130, 0), (-0.085, 0.215, 0), (0.0, 0.250, 0), (0.080, 0.215, 0), (0.075, 0.130, 0)], 0.006, 4, "metal", caps=False, amount=0.7, dens=1.4)

    # firewood: split logs and sawn-up boards against the door
    S.frame()
    wx, wz = 0.72, 1.80
    for i in range(11):
        lay = (0, 0, 0, 0, 1, 1, 1, 2, 2, 0, 1)[i]
        x = wx + (-0.21 + 0.14 * i if i < 4 else -0.14 + 0.14 * (i - 4) if i < 7 else -0.07 + 0.14 * (i - 7) if i < 9 else r.uniform(-0.2, 0.2))
        y, L = 0.06 + 0.105 * lay, r.uniform(0.17, 0.23)
        if i > 8:                                              # rolled off
            a = r.uniform(0, 3)
            S.tube([(wx - 0.1 + 0.4 * (i - 9), 0.05, wz + 0.38), (wx - 0.1 + 0.4 * (i - 9) + 0.34 * np.cos(a), 0.045, wz + 0.38 + 0.34 * np.sin(a))], 0.062, (3, 4)[i % 2], "wood", tone=("newer", "brown")[i % 2], bump=0.012)
            continue
        S.tube([(x, y, wz - L + 0.02), (x + r.normal(0, 0.012), y + r.normal(0, 0.008), wz + L)], [r.uniform(0.058, 0.078)] * 2, (3, 4, 5)[i % 3], "wood", tone=("brown", "newer", "grey", "old")[i % 4], bump=0.012, dens=0.9)

    # the washing line: from the corner post to a leaning pole
    W, D = cfg["size"]
    px, pz = cfg["pole"]
    a, b = A(-W / 2 - 0.05, 1.98, D / 2), A(px - 0.10, 1.96, pz)
    S.tube([(px, -0.05, pz), (px - 0.03, 1.0, pz + 0.01), (px - 0.11, 2.05, pz)], [0.042, 0.038, 0.030], 6, "bark", bump=0.004, dens=0.8)
    beam(S, (px + 0.55, -0.02, pz - 0.03), (px - 0.05, 1.05, pz), (0.03, 0.045), tone="grey", nails=())
    line = lambda t: a + (b - a) * t - A(0, 0.17 * np.sin(np.pi * t), 0)
    S.tube([line(t) for t in np.linspace(0, 1, 9)], 0.0055, 3, "stuff", names="WOOL_DARK DIRT", caps=False, dens=0.6, solid=False)

    def cloth(t0, t1, h, names, cut, wave, own):
        g = []
        for i in range(5):
            row = []
            for k in range(7):
                t = t0 + (t1 - t0) * k / 6
                row.append(line(t) + A(0, 0.006 - h * i / 4, 0.022 * np.sin(wave * k + own) * (0.2 + i / 3) + 0.05 * (i / 4) ** 2))
            g.append(row)
        S.grid(g, "cloth", layer="cut", names=names, weave=0.03, dens=1.0, damp=0, dirt=0.6, decal=cut)

    def vest(c, rgb):                                          # a sailor's striped vest, washed thin, pegged by the hem
        rgb = mix(rgb, "GUARD_OLD_COAT", ((c.v % 0.062) < 0.026) * 0.8)
        u, v = np.abs(c.u / c.w - 0.5), c.v / c.h
        body = (u < 0.36) & ((v < 0.66) | (u > 0.16) & (v < 0.97) & (u < 0.31))
        return mix(rgb, "WOOL_DARK", ss(0.55, 0.75, c.n(0.12, 541, 2)) * 0.5), (body & (c.n(0.05, 542, 2) < 0.88)).astype(float)

    def longjohns(c, rgb):
        u, v = np.abs(c.u / c.w - 0.5), c.v / c.h
        leg = (u < 0.40 - 0.10 * v) & ((v < 0.30) | (u > 0.05 + 0.04 * v))
        rgb = mix(rgb, "WOOL_DARK", (np.hypot((u - 0.2) * 0.4, (v - 0.55) * 0.9) + 0.1 * (c.n(0.05, 551) - 0.5) < 0.09) * 0.8)
        return rgb, (leg & (c.v < c.h - 0.04 * c.n(0.05, 552))).astype(float)

    def footcloth(c, rgb):
        rgb = mix(rgb, "WOOD", ss(0.5, 0.75, c.n(0.10, 561, 3)) * 0.5)
        return rgb, (c.edge * 0 + np.minimum(np.minimum(c.u, c.w - c.u), c.h - c.v) > 0.03 * c.n(0.03, 562)).astype(float)
    cloth(0.13, 0.38, 0.62, "WHITEWASH_DARK SILICATE_LIGHT PLASTER WHITEWASH_LIGHT", vest, 1.1, 1)
    cloth(0.46, 0.66, 0.92, "WALLPAPER_DARK WHITEWASH_DARK PLASTER", longjohns, 1.4, 4)
    cloth(0.73, 0.83, 0.52, "WOOL_DARK DIRT WHITEWASH_DARK", footcloth, 0.9, 2)
    cloth(0.85, 0.94, 0.44, "WOOL_DARK DIRT WHITEWASH_DARK", footcloth, 1.0, 6)
    for t in (0.15, 0.36, 0.47, 0.65, 0.74, 0.82, 0.86, 0.93):
        p = line(t)
        S.box(p + A(0, 0.0, 0.004), (0.012, 0.062, 0.018), "wood", tone="brown", dens=1.0, solid=False)

    # a dented milk can for the water, and a door mat of an old tyre tread
    S.frame((-2.62, 0.0, 1.42), (0, 30, -2))
    S.lathe((0, 0, 0), [(0.145, 0), (0.15, 0.02), (0.15, 0.36), (0.095, 0.46), (0.095, 0.53), (0.115, 0.545), (0.112, 0.585), (0.03, 0.60)], 10, "metal", paint=("FENCE_GREY", "LEAD_GREY"), amount=0.55, bump=0.006, dens=1.1)
    S.frame()


SETS = {"shelter_walls": walls, "shelter_roof": roof, "shelter_in": inside, "shelter_yard": yard}
