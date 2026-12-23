"""The two working sheds on the allotments (#832), as simple shapes with a paint recipe each.

Their own frames: x along the front, y up, +z out of the door; numbers in data/plots/sheds.json. Paint, boards and tin are the site's
(plots_shapes.py, plots_site_shapes.py), the drum and the bench tools are the cellar's, set up again here.
Built by the same man years apart, never the same way twice: "stove" is tall, narrow, of upright boards under tar paper, black round
the flue; "bench" is wide, low and open, of whatever came off a lorry and a cable drum, under tin and a tarpaulin.
Nothing is upright: the finished walls and roof are pushed out of true as a whole (see lean), dirt and soot are laid over the whole shed.
"""
import numpy as np
from cellar_props_kit import A, mix, ramp, ss
from cellar_props_shapes import beam, netting, plank, planks, table, worktop
from cellar_furniture_shapes import bucket
from plots_shapes import BLUE, GREEN, GREYP, OLD, felt, rust_run
from plots_site_shapes import WIRE, corrugated
from plots_shelter_shapes import aged, eternit, slab, tarp, TARP, wavy

BLACKS = "COAL TAR FELT_GREY"
SHEATHS = (BLACKS, BLACKS, "COAL SOOT CINDER", "WHITEWASH_DARK SILICATE_DARK PLASTER", "GUARD_OLD_COAT_DARK CINDER LEAD_GREY")


def lean(S, n0, n1, push):
    """Pushes everything built between two parts out of true, as one thing: push(x, y, z) -> metres to add, arrays in and out."""
    own = {id(p) for p in S.parts[n0:n1]}
    for ch in S.charts:
        if id(ch.part) in own:
            ch.pts = ch.pts + np.stack(push(ch.pts[..., 0], ch.pts[..., 1], ch.pts[..., 2]), -1)
            if ch.disc:                                        # the end of a pipe or a drum: its ring goes along
                c = ch.disc["c"]
                ch.disc["c"] = c + np.stack(push(*c))


def years(W, D, soots):
    """Rain on the outside, rot and splashes from the ground, soot where something burned: soots = (place, reach, strength, up)."""
    def f(c, rgb):
        P, y = c.P, c.P[..., 1]
        out = np.maximum(np.abs(P[..., 0]) / (W / 2), np.abs(P[..., 2]) / (D / 2)) > 1.0
        run = c.n((0.06, 5.0, 0.06), 92)
        rgb = rgb * (1 - 0.42 * (ss(0.50, 0.80, run) * ss(0.4, 1.8, y) * out)[..., None])
        rgb = mix(rgb, "SILICATE_LIGHT", ss(0.72, 0.9, c.n((0.05, 2.0, 0.05), 93)) * ss(0.5, 1.2, y) * out * 0.30)
        rot = ss(0.65, 0.08, y - 0.45 * (c.n(0.2, 94) - 0.5))
        rgb = mix(rgb, ramp(c.fine, ["GRASS_DARK", "MOSS", "GRASS_DULL"]), rot * out * ss(0.45, 0.65, c.n(0.10, 95, 3)) * 0.55)
        rgb = mix(rgb, "MUD", (c.fine > 0.80) * ss(0.42, 0.06, y) * 0.8)
        for at, reach, much, up in soots:
            d = P - A(*at)
            r = np.sqrt(d[..., 0] ** 2 + d[..., 2] ** 2 + (d[..., 1] * np.where(d[..., 1] > 0, up, 1.5)) ** 2)
            rgb = mix(rgb, ramp(c.fine, ["COAL", "SOOT"]), ss(reach, reach * 0.2, r + 0.45 * reach * (c.n(0.13, 91, 3) - 0.5)) * much)
        return rgb
    return f


def earth(S, W, D, front, own, decal, n=8):
    """Trodden floor that spills out of the door and frays into the mud."""
    r = S.rng
    zs = np.concatenate([np.linspace(-D / 2, D / 2, 5), [D / 2 + front * 0.5, D / 2 + front]])

    def f(c, rgb):
        rgb = decal(c, rgb)
        z = c.P[..., 2] - D / 2
        side = np.abs(c.P[..., 0]) - W / 2 + 0.15
        return rgb, ((z < 0) | (np.maximum(z - front * 0.95, side) + 0.55 * (c.n(0.16, own, 3) - 0.35) < 0)).astype(float)
    S.grid([[(-W / 2 + W * k / n, 0.032 + r.normal(0, 0.004) + 0.014 * (z > D / 2 - 0.01), z) for k in range(n + 1)] for z in zs], "stuff", layer="cut", names="COAL MUD GUARD_BOOTS WOOD_DARK CINDER",
           big=0.8, cell=0.3, dens=0.55, dust=0.3, damp=0.4, decal=f)


def loops(S, c, q, turns, names, wire=0.012, flat=True, lift=0.021, **o):
    """A coil of cable: lying (flat) or hanging from a nail in the plane z."""
    r = S.rng
    for t in range(turns):
        k = q * (1 - 0.09 * t) * r.uniform(0.95, 1.05)
        ph = r.uniform(0, 6)
        p = []
        for w in np.arange(9) * 2 * np.pi / 9:
            a, b = k * np.cos(w), k * np.sin(w)
            p.append((c[0] + a, c[1] + 0.013 + lift * t + 0.006 * np.sin(2 * w + ph), c[2] + b) if flat else
                     (c[0] + a * 0.86 + 0.01 * np.sin(ph), c[1] - k * 1.12 + b * 1.12, c[2] + 0.012 + 0.014 * t + 0.010 * np.sin(2 * w + ph)))
        S.tube(p, wire, 4, "stuff", closed=True, names=names, dens=1.15, **o)


# ================================================================ the shed with the stove

def quilted(c, rgb):
    """A flat's front door: padded brown oilcloth under tacks and wire, torn over the cotton wool, the flat's number still on."""
    if c.face not in ("-x", "+x"):
        return rgb
    if c.face == "+x":
        return mix(rgb, "WOOD_DARK", np.full(c.u.shape, 0.4))
    s = 0.25
    a, b = (c.u + c.v * 0.8) / s, (c.u - c.v * 0.8) / s
    da, db = np.abs(a - np.round(a)), np.abs(b - np.round(b))
    puff = np.minimum(da, db) * 2
    rgb = ramp(0.16 + 0.50 * puff + 0.75 * (c.n(0.35, 611, 3) - 0.5) + 0.12 * (c.fine - 0.5), "COAL TAR GUARD_BOOTS WOOD_DARK FLOORBOARDS VARNISH".split())
    rgb = mix(rgb, "GUARD_BRASS", (np.maximum(da, db) < 0.055) * 0.7)
    for u, v, w, h in ((0.60, 0.98, 0.10, 0.17), (0.20, 1.52, 0.15, 0.09), (0.66, 0.26, 0.07, 0.10)):
        d = np.hypot((c.u - u) / w, (c.v - v) / h) + 1.0 * (c.n(0.05, 612, 3) - 0.5)
        rgb = mix(rgb, "COAL", (d < 1.15) * 0.9)
        rgb = mix(rgb, ramp(c.fine * 0.6 + 0.5 * c.n(0.03, 613), ["WOOL_DARK", "WOOL", "WHITEWASH_DARK", "PLASTER"]), (d < 0.95) * 1.0)
    rgb = mix(rgb, "WHITEWASH_DARK", c.disc(c.w * 0.52, 0.30, 0.052) * 0.95)
    rgb = mix(rgb, "COAL", c.text("17", c.w * 0.52 - 0.034, 0.268, 0.028, 0.009, 4))
    rgb = mix(rgb, "COAL", c.disc(0.07, c.h * 0.50, 0.024))
    rgb = mix(rgb, "MUD", ss(0.55, 0.0, c.h - c.v + 0.3 * (c.n(0.12, 614, 3) - 0.5)) * 0.75)
    return mix(rgb, "TAR", (c.edge < 0.022) * 0.7)


def stove(S, cfg):
    r = S.rng
    W, D = cfg["size"]
    hi, lo, wn, dr, pp = cfg["left"], cfg["right"], cfg["window"], cfg["door"], cfg["pipe"]
    sx, sz = cfg["stove"]["at"]
    Y = lambda x: hi + (lo - hi) * (x + W / 2) / W             # underside of the roof
    age = years(W, D, [((-W / 2, pp["y"], sz), 0.85, 0.95, 0.30), ((sx, 1.0, sz), 1.15, 0.80, 0.45)])
    F = lambda x, z, ry, y=0.0, rx=0.0, rz=0.0: S.frame((x, y, z), (rx, ry, rz))
    S.piece("all")

    n0 = len(S.parts)
    F(0, 0, 0)
    for x, z in ((-1, 1), (1, 1), (1, -1), (-1, -1)):
        beam(S, (x * (W / 2 - 0.04), -0.04, z * (D / 2 - 0.04)), (x * (W / 2 - 0.04) + r.normal(0, 0.015), Y(x * W / 2) - 0.04, z * (D / 2 - 0.04)), (0.085, 0.085), tone="dark", nails=())
    for x in (dr["x"][0] - 0.05, dr["x"][1] + 0.05):
        beam(S, (x, 0, D / 2 - 0.02), (x + 0.01, Y(x) - 0.06, D / 2 - 0.03), (0.08, 0.09), tone="brown", nails=())

    # left wall (from the gate): upright boards, few of one width, the window sawn out of them
    a, b = wn["z"]
    y0, y1 = wn["y"]
    F(-W / 2, 0, 0)
    planks(S, 0, 0.02, hi - 0.02, -D / 2 - 0.02, a - 0.03, OLD, w=0.17, ragged=0.05, gap=0.010, back=0.6)
    planks(S, 0, 0.02, y0 - 0.02, a - 0.03, b + 0.03, OLD, w=0.15, ragged=0.02, back=0.6)
    planks(S, 0.004, y1 + 0.03, hi - 0.02, a - 0.03, b + 0.03, ("newer", "old"), w=0.22, ragged=0.02, back=0.6)
    planks(S, 0, 0.02, hi - 0.02, b + 0.03, D / 2 + 0.03, OLD, w=0.20, ragged=0.04, back=0.6, paint=GREEN, peel=0.62)
    for p, q in (((-0.012, y0, a - 0.09), (-0.012, y0 - 0.015, b + 0.07)), ((-0.012, y1, a - 0.06), (-0.012, y1 + 0.02, b + 0.10)), ((-0.010, y0, a), (-0.010, y1, a - 0.01)), ((-0.010, y0, b), (-0.010, y1, b))):
        beam(S, p, q, (0.042, 0.062), tone="grey", paint=("WHITEWASH_LIGHT", "WHITEWASH_DARK"), peel=0.60)
    g = [[(-0.034 - 0.030 * np.sin(np.pi * k / 4) * np.sin(np.pi * i / 3), y1 + 0.03 - (y1 - y0 + 0.07) * i / 3, a - 0.04 + (b - a + 0.09) * k / 4) for k in range(5)] for i in range(4)]
    S.grid(g, "metal", paint=GREYP, amount=0.7, decal=lambda c, rgb: netting(c, rgb, (c.w * 0.80, c.h * 0.80, 0.13), 0.115, 0.020), **dict(WIRE, dens=1.9))
    for k in (0.28, 0.66):                                     # two bars of reinforcing rod behind the wire
        z = a + (b - a) * k
        S.tube([(0.012, y0 - 0.02, z), (0.018, (y0 + y1) / 2, z + 0.012 * (k > 0.5)), (0.012, y1 + 0.02, z)], 0.009, 4, "metal", caps=False, amount=0.9)
    beam(S, (-0.022, 0.62, -1.46), (-0.022, 0.50, 0.25), (0.022, 0.13), tone="newer")
    beam(S, (-0.022, 0.38, -0.2), (-0.022, 0.44, 1.52), (0.022, 0.10), tone="dark")

    # back: boards, half of them behind a sheet of old tin
    F(0, -D / 2, -90)
    planks(S, 0, 0.02, 2.06, -W / 2 - 0.02, -0.30, OLD, w=0.17, ragged=0.03, gap=0.010, gone=(2,), back=0.6)
    planks(S, 0, 0.02, 2.24, -0.30, 0.45, OLD, w=0.18, ragged=0.03, gap=0.010, back=0.6)
    planks(S, 0, 0.02, 2.40, 0.45, W / 2 + 0.02, OLD, w=0.16, ragged=0.04, gap=0.010, back=0.6)
    F(0.62, -D / 2 - 0.045, 180, 0.12, 0, 3)
    corrugated(S, 1.02, 1.45, n=13, paint=("LEAD_GREY", "FENCE_GREY"), amount=0.85)

    # right, the low side: slabs laid flat one over the other, bark edges and all
    F(W / 2, 0, 180)
    y = 0.03
    while y < lo - 0.10:
        h = r.uniform(0.15, 0.27)
        x = -0.012 - 0.010 * r.random()
        S.box((x, y + h / 2 - 0.01, r.normal(0, 0.05)), (0.026, h, D + r.uniform(0.02, 0.16)), "wood", rot=(r.normal(0, 0.9), 0, 4.0), j=0.010, tone=OLD[r.integers(6)] if r.random() > 0.2 else "brown", back=0.6, backs="+x", skip="-y",
              nails=[S.at + S.B @ A(x - 0.02, y + h / 2, z) for z in (-1.42, 0.02, 1.42)],
              decal=lambda c, rgb: mix(rgb, ramp(c.fine, ["SOOT", "ROBINIA_BARK", "COAL"]), (c.v > c.h - 0.012 - 0.05 * c.n((0.16, 0.5, 0.16), 621, 3)) * 0.9) if c.face == "-x" else rgb)
        y += h - 0.022

    # front: a few boards, the board over the way in; the door of a flat hangs open against them
    F(0, D / 2, 90)
    d0, d1 = dr["x"]
    planks(S, 0, 0.02, 2.24, d1 + 0.05, 0.62, OLD, w=0.17, ragged=0.03, back=0.6)
    planks(S, 0, 0.02, 2.13, 0.62, W / 2 + 0.03, OLD, w=0.19, ragged=0.03, back=0.6, paint=BLUE, peel=0.66)
    beam(S, (-0.012, dr["h"] + 0.10, d0 - 0.20), (-0.012, dr["h"] + 0.075, d1 + 0.18), (0.026, 0.17), tone="newer")
    beam(S, (0.0, dr["h"] + 0.27, d0 - 0.15), (0.0, dr["h"] + 0.22, d1 + 0.06), (0.022, 0.18), tone="old", back=0.6)
    F(d1 + 0.06, D / 2 + 0.062, 90, 0.05, 0, 0)
    S.box((-0.020, 0.965, 0.415), (0.050, 1.90, 0.83), "stuff", rot=(1.8, 0, -1.5), j=0.012, names="COAL GUARD_BOOTS WOOD_DARK", decal=quilted, dens=1.1, back=0.3, backs="+x", skip="-y")
    for y in (0.32, 1.60):
        S.tube([(0.0, y - 0.05, -0.012), (0.0, y + 0.05, -0.012)], 0.014, 5, "metal", dens=1.4)
    S.tube([(-0.052, 0.93, 0.76), (-0.085, 0.93, 0.76), (-0.085, 0.93, 0.68)], 0.010, 5, "metal", paint=("ALUMINIUM", "LEAD_GREY"), amount=0.4, dens=1.8)

    # roof: boards across the slope, tar paper over most of it, a tin sheet lapped over the rest; weights
    slope = np.degrees(np.arctan2(lo - hi, W))
    F(0, 0, 0, (hi + lo) / 2 + 0.03, 0, slope)
    X, Z = (W / 2 + 0.24) / np.cos(np.radians(slope)), D / 2 + 0.24
    for x in (-0.95, -0.05, 0.92):
        S.tube([(x, -0.055, -Z + 0.05), (x + 0.01, -0.075, 0), (x, -0.050, Z - 0.02 + r.uniform(0, 0.12))], [0.050, 0.046, 0.040], 6, "bark", bump=0.004, dens=0.6)
    z = -Z
    while z < Z - 0.02:
        q = min(z + r.uniform(0.17, 0.30), Z)
        over = 0.05 * r.random() + (0.14 if r.random() < 0.25 else 0)
        S.box((over / 2, r.normal(0, 0.004), (z + q) / 2), (2 * X + over, 0.024, q - z - 0.008), "wood", rot=(0, r.normal(0, 0.4), 0), dens=0.75 if q > Z - 0.3 or z < -Z + 0.2 else 0.45, tone=("dark", "old", "grey")[r.integers(3)], shade=-0.05, skip="+y" if q < 0.9 else "")
        z = q
    n, m = 9, 8
    g = []
    for i in range(m):
        z = -Z - 0.05 + (Z + 0.62) * i / (m - 1)
        row = []
        for k in range(n):
            x = -X - 0.05 + (2 * X + 0.10) * k / (n - 1)
            y = 0.022 + abs(r.normal(0, 0.012)) + 0.030 * abs(np.sin(2.1 * k + 1.3 * i)) * (i == m - 1)
            y -= (0.10 + 0.05 * np.sin(1.7 * i)) * (k in (0, n - 1)) + (0.08 + 0.04 * np.sin(2.3 * k)) * (i == 0)
            row.append((x, y, z))
        g.append(row)
    S.grid(g, "stuff", layer="cut", names="TAR", dens=0.72, dust=0.6, decal=lambda c, rgb: felt(c))
    n = 17
    g = [[(-X - 0.10 + (2 * X + 0.16) * i / 3, 0.052 + 0.014 * (-1) ** k + 0.03 * (i == 3) * np.sin(k * 0.7) - 0.02 * (i in (0, 3)), 0.44 + (Z - 0.32) * k / (n - 1) + 0.055 * (i / 3)) for i in range(4)] for k in range(n)]
    S.grid([list(q) for q in zip(*g)][::-1], "metal", layer="cut", paint=GREYP, amount=0.84, dens=0.72, decal=wavy, dust=0.5)
    for x, z in ((-0.9, 0.52), (0.15, 0.60), (0.95, 0.50), (-1.1, -0.7), (0.75, -1.35), (0.2, -0.4)):
        S.box((x, 0.115 if z > 0 else 0.095, z), (0.25, 0.115, 0.12), "stuff", rot=(0, r.uniform(0, 180), 0), j=0.008, dens=0.85, names="GUARD_BOOTS SOOT RUST FLOORBOARDS VARNISH DIRT")
    beam(S, (-0.55, 0.09, -1.15), (0.55, 0.10, -0.85), (0.09, 0.11), tone="dark", j=0.012, nails=())
    aged(S, n0, age)

    # flue: out through a tin plate, up past the roof, a tin hat; nobody has swept it since it was put up
    F(-W / 2, sz, 0, pp["y"])
    o, up, q = -pp["out"], pp["top"] - pp["y"], 0.058
    S.box((-0.030, 0, 0), (0.008, 0.36, 0.34), "metal", rot=(5, 0, 0), j=0.008, skip="+x", amount=0.8, decal=age)
    pipe = dict(caps=False, amount=0.85, gain=0.85, dens=0.9)
    S.tube([(0.10, -0.02, 0), (o + 0.10, 0, 0), (o + 0.03, 0.03, 0), (o, 0.10, 0), (o - 0.004, up * 0.45, 0.002)], [q, q, q * 1.06, q, q], 8, "metal", bump=0.003, **pipe)
    S.tube([(o - 0.004, up * 0.42, 0.002), (o - 0.004, up * 0.44, 0.002), (o - 0.03, up * 0.75, 0.014), (o - 0.075, up, 0.03)], [q * 1.13, q * 1.10, q * 1.05, q * 1.02], 8, "metal", bump=0.004, decal=lambda c, rgb: mix(rgb, "SOOT", ss(pp["top"] - 0.5, pp["top"], c.P[..., 1] + 0.2 * (c.n(0.1, 631) - 0.5)) * 0.9), **pipe)
    S.lathe((o - 0.08, up + 0.055, 0.03), [(0.150, 0), (0.13, 0.012), (0.02, 0.10)], 8, "metal", axis=(-0.22, 1, 0.10), amount=0.85, bump=0.008)
    for a in (0.6, 3.6):
        beam(S, (o - 0.072 + 0.052 * np.cos(a), up - 0.03, 0.03 + 0.052 * np.sin(a)), (o - 0.078 + 0.075 * np.cos(a), up + 0.07, 0.03 + 0.075 * np.sin(a)), (0.006, 0.018), "metal")
    S.tube([(0.02, 0.42, 0.20), (o - 0.01, 0.50, 0.0), (0.02, 0.44, -0.24)], 0.006, 3, "metal", caps=False, dens=0.6)

    # leaning outside: split logs under the low eave, two boards by the window
    F(W / 2 + 0.28, -0.35, 0)
    for i in range(20):
        lay = (0, 1, 2, 3)[min(i // 6, 3)]
        z = -0.64 + 0.24 * (i % 6) + 0.07 * (lay % 2) + r.normal(0, 0.02)
        k = r.uniform(0.17, 0.22)
        S.tube([(-k, 0.075 + 0.150 * lay + r.normal(0, 0.008), z), (k * r.uniform(0.8, 1.1), 0.075 + 0.150 * lay, z + r.normal(0, 0.02))], [r.uniform(0.075, 0.105)] * 2, (3, 4, 5)[i % 3], "wood", tone=("brown", "newer", "grey", "old")[i % 4], bump=0.014, dens=0.8, decal=age)
    F(-W / 2, 1.18, 0)
    for i, (z, L) in enumerate(((0.10, 1.55), (-0.06, 1.18))):
        beam(S, (-0.34 + 0.06 * i, 0.01, z), (-0.05 - 0.02 * i, L, z - 0.10 + 0.06 * i), (0.024, 0.12), tone=("dark", "grey")[i], decal=age)
    walls = len(S.parts)

    # ---- inside
    def ash(c, rgb):
        d = np.hypot(c.P[..., 0] - sx, (c.P[..., 2] - sz - 0.55) * 0.8)
        rgb = mix(rgb, ramp(c.fine, ["CINDER", "FELT_GREY", "SILICATE_DARK"]), ss(0.62, 0.12, d + 0.5 * (c.n(0.14, 641, 3) - 0.5)) * 0.85)
        return mix(rgb, "COAL", (c.n(0.04, 642, 2) > 0.76) * 0.8)
    F(0, 0, 0)
    earth(S, W, D, 0.75, 643, ash)
    beam(S, (-1.02, 0.045, D / 2 + 0.28), (-0.10, 0.050, D / 2 + 0.36), (0.030, 0.24), tone="dark", nails=(), skip="-x")
    S.box((sx, 0.044, sz + 0.30), (0.74, 0.008, 1.20), "metal", rot=(0, 3, 0), j=0.006, skip="-y", amount=0.95, decal=lambda c, rgb: mix(rgb, "COAL", ss(0.4, 0.7, c.n(0.16, 644, 3)) * 0.8))

    # asbestos-cement sheets stood behind the drum, black already
    for x, ry, rx in ((sx + 0.02, 0, -4),):
        F(x, -D / 2 + 0.115, ry, 0.03, rx, 1.5)
        S.grid([[(-0.46 + 0.92 * k / 8, 1.36 - 1.36 * i / 2, 0.016 * (-1) ** k) for k in range(9)] for i in range(3)], "stuff", layer="cut", names="ETERNIT", dens=0.7, decal=lambda c, rgb: (lambda q: (age(c, q[0]), q[1]))(eternit(c, rgb)))

    def scorched(c, rgb):
        if c.face != "skin":
            return rgb
        y, hot = c.P[..., 1], c.n(0.2, 311, 3)
        rgb = mix(rgb, "WOOD", ss(0.55, 0.8, hot) * ss(0.2, 0.45, y) * 0.6)
        rgb = mix(rgb, "LEAD_GREY", ss(0.5, 0.7, c.n(0.3, 312, 2)) * ss(0.55, 0.9, y) * 0.5)
        fr = (c.P[..., 2] > sz + 0.2) * ss(0.16, 0.05, np.abs(c.P[..., 0] - sx) + 0.05 * hot) * ss(0.44, 0.52, y) * ss(0.95, 0.6, y)
        return mix(rgb, "COAL", fr * 0.85)
    F(sx, sz, -90)                                             # from here +x is out of the fire door, as in the cellar
    S.lathe((0, 0, 0), [(0.27, 0.08), (0.29, 0.09), (0.288, 0.35), (0.306, 0.362), (0.306, 0.378), (0.288, 0.39), (0.290, 0.65), (0.306, 0.662), (0.306, 0.678), (0.288, 0.69), (0.290, 0.95), (0.300, 0.965), (0.296, 0.98), (0.272, 0.965)],
            14, "metal", amount=0.9, damp=0.3, decal=scorched, dens=1.05, caps=False)
    S.tube([(0, 0.964, 0), (0, 0.970, 0)], [0.275, 0.272], 14, "metal", damp=0)
    S.box((0.275, 0.34, 0), (0.07, 0.26, 0.32), "metal", skip="-x", dens=1.3, damp=0.3, decal=lambda c, rgb: mix(rgb, "COAL", c.rect(0.03, 0.03, c.w - 0.03, c.h - 0.03) * 0.95) if c.face == "+x" else rgb)
    for dx, dz, a in ((-0.10, 0.14, 80), (0.10, -0.14, 76), (-0.12, -0.10, 4), (0.12, 0.10, -5)):
        S.box((dx, 0.055, dz), (0.24, 0.078, 0.11), "stuff", names="GUARD_BOOTS SOOT RUST FLOORBOARDS DIRT", rot=(0, a, 0), j=0.005, skip="-y")
    S.lathe((-0.10, 0.97, 0.13), [(0.075, 0), (0.08, 0.004), (0.08, 0.075), (0.074, 0.075), (0.07, 0.02), (0.005, 0.018)], 8, "metal", caps=False, paint=GREYP, amount=0.6, dens=1.5)
    F(sx, sz, 0)
    S.tube([(0, 0.96, 0), (0.004, 1.36, 0), (0, pp["y"] - 0.12, 0), (-0.02, pp["y"] - 0.03, 0), (-0.10, pp["y"] - 0.02, 0), (-W / 2 - sx + 0.06, pp["y"] - 0.02, 0)], [0.058, 0.058, 0.060, 0.064, 0.060, 0.058], 8, "metal", caps=False, damp=0, tone=-0.06, dens=0.9)
    S.tube([(0.38, 0.05, 0.40), (0.31, 0.62, 0.10)], 0.008, 4, "metal", dens=1.2)

    # a pail of ash with the shovel in it
    ax, az = 0.02, -1.12
    bucket(S, (ax, 0.045, az), 25, GREYP, "coal", 30)
    S.frame((ax, 0.045, az))
    ring = lambda q, y: [(q * np.cos(t), y + r.normal(0, 0.006) * (q > 0.02) * (q < 0.13), q * np.sin(t)) for t in np.arange(11) * np.pi / 5]
    g = [ring(q, y) for q, y in ((0.146, 0.262), (0.10, 0.315), (0.05, 0.345), (0.004, 0.350))]
    for h in g:
        h[-1] = h[0]
    S.grid(g, "stuff", names="CINDER FELT_GREY SILICATE_DARK SILICATE_LIGHT", cell=0.05, dens=1.4, damp=0)
    beam(S, (0.03, 0.27, 0.02), (0.12, 0.74, 0.05), (0.018, 0.022), tone="brown", nails=())

    # what is left of the cables: a heap of offcuts, a few with the copper showing
    ox, oz = 0.82, -0.98
    S.frame((ox, 0, oz))
    S.grid([[(0.42 * u, 0.035 + 0.17 * max(0, 1 - u * u * 1.1) * max(0, 1 - v * v * 1.1) + r.normal(0, 0.008), 0.42 * v) for u in np.linspace(-1, 1, 6)] for v in np.linspace(-1, 1, 6)], "stuff", names="COAL TAR SOOT FELT_GREY", big=0.9, cell=0.05, dens=0.9, damp=0.3,
           decal=lambda c, rgb: mix(mix(rgb, "WHITEWASH_DARK", (np.abs(np.sin(c.u * 24 + 12 * c.n(0.14, 651))) < 0.05) * 0.5), "COPPER_DARK", (c.n(0.03, 652) > 0.86) * 0.8))
    for i in range(24):
        t, q = r.uniform(0, 6.3), 0.40 * r.random() ** 0.6
        x, z, y = q * np.cos(t), q * np.sin(t), 0.05 + 0.19 * (1 - (q / 0.42) ** 2)
        a, L, bend = r.uniform(0, 6.3), r.uniform(0.16, 0.34), r.uniform(-0.12, 0.12)
        d, s = A(np.cos(a), 0, np.sin(a)), A(-np.sin(a), 0, np.cos(a))
        p = [A(x, y, z) - d * L / 2 - A(0, 0.03, 0), A(x, y + 0.02, z) + s * bend, A(x, y + r.uniform(-0.02, 0.05), z) + d * L / 2]
        S.tube(p, r.uniform(0.011, 0.020), 4, "stuff", names=SHEATHS[i % 5], dens=1.0, solid=False, capmat=("metal", dict(paint=("COPPER", "COPPER_DARK"), amount=0.1)))

    # a stool: a round of trunk for a seat, three legs out of true
    F(0.80, 0.42, 20, 0.03)
    for a in (0.4, 2.5, 4.6):
        S.tube([(0.16 * np.cos(a), 0, 0.16 * np.sin(a)), (0.09 * np.cos(a + 0.1), 0.37, 0.09 * np.sin(a + 0.1))], [0.018, 0.024], 5, "wood", tone=("brown", "grey", "dark")[int(a)  % 3], bump=0.003)
    S.lathe((0, 0.365, 0), [(0.150, 0), (0.165, 0.01), (0.160, 0.055), (0.150, 0.062)], 9, "wood", axis=(0.03, 1, -0.02), tone="dark", bump=0.010, capmat=("wood", dict(tone="brown", decal=lambda c, rgb: mix(rgb, "COAL", ss(0.5, 0.72, c.n(0.06, 661, 2)) * 0.7))))

    # on the right wall: a lath with nails, wire hooks, a pair of tongs, a singed quilted jacket
    F(W / 2 - 0.035, 0, 0)
    beam(S, (0, 1.55, -0.55), (0, 1.52, 0.75), (0.022, 0.07), tone="grey")
    S.tube([(-0.02, 1.53, -0.30), (-0.03, 1.28, -0.31), (-0.02, 1.02, -0.27)], 0.008, 4, "metal", caps=False)
    S.tube([(-0.02, 1.53, -0.29), (-0.035, 1.28, -0.26), (-0.02, 1.02, -0.32)], 0.008, 4, "metal", caps=False)

    def jacket(c, rgb):
        rgb = mix(rgb, "COAL", (np.abs((c.u / c.w * 8) % 1 - 0.5) < 0.10) * 0.55)
        rgb = mix(rgb, "COAL", ss(0.55, 0.72, c.n(0.16, 671, 2)) * 0.6)
        hole = c.n(0.09, 672, 2)
        rgb = mix(rgb, "WOOL", (hole > 0.86) * 0.9)
        u, v = np.abs(c.u / c.w - 0.5), c.v / c.h
        return rgb, ((u - 0.15 - 0.34 * ss(0.0, 0.20, v) + 0.18 * ss(0.80, 0.82, v) < 0) & (c.v < c.h - 0.05 * c.n((0.05, 9, 0.05), 673))).astype(float)
    S.grid([[(-0.05 - 0.035 * (-1) ** k * (0.3 + 0.14 * i) - 0.02 * i, 1.54 - 0.80 * i / 4 - 0.10 * abs(k / 6 - 0.5) * (i == 0), 0.62 - 0.60 * k / 6) for k in range(7)] for i in range(5)], "cloth", layer="cut", names="SOOT CINDER MORTAR_DARK CONCRETE_DARK", dens=1.3, decal=jacket, damp=0)
    S.frame()

    # the whole house leans a hand towards the gate and its roof has a belly; the drum and what stands on the floor do not
    def push(x, y, z):
        k = np.clip(y, 0, None) / 2.3
        top = ss(1.9, 2.2, y) * (y < 2.75)
        return -0.085 * k + 0.024 * k * np.sin(2.2 * z), -0.075 * top * np.cos(np.pi * z / 3.8) * np.cos(np.pi * x / 3.4) + 0.03 * top * np.sin(1.4 * z + 0.6), 0.030 * k + 0.018 * k * np.sin(2.0 * x + 1)
    lean(S, n0, walls, push)


# ================================================================ the shed with the bench

def lorry(c, rgb):
    """A side board of a lorry: green, chipped, straps with bolts, half a number."""
    if c.face not in ("-x", "+x"):
        return rgb
    for u in (0.24, c.w * 0.52, c.w - 0.28):
        rgb = mix(rgb, ramp(c.fine, ["COAL", "RUST", "SOOT"]), (np.abs(c.u - u) < 0.028) * 0.9)
        for v in (0.06, c.h - 0.06):
            rgb = mix(rust_run(c, rgb, u, v, 0.3, 0.02), "LEAD_GREY", c.disc(u, v, 0.012))
    return rgb


def cheek(c, rgb):
    """The side of a cable drum: planks in one round, a ring of bolts, the hole of the axle, a stencilled word."""
    if not c.face.startswith("cap"):
        return rgb
    k = np.floor((c.u + 0.01 * (c.n(0.4, 701) - 0.5)) / 0.135)
    own = np.modf(np.abs(np.sin(k * 12.9 + 2) * 43.7))[0]
    grain = c.photo("old_planks_02", 1.0)
    rgb = ramp(0.40 + 0.40 * (own - 0.5) + 0.14 * grain + 0.35 * (c.n(0.3, 702) - 0.5) + 0.1 * (c.fine - 0.5), "SOOT MORTAR_DARK DIRT CONCRETE_DARK SILICATE_DARK WHITEWASH_DARK".split())
    rgb = mix(rgb, "COAL", (np.abs(c.u / 0.135 - np.round(c.u / 0.135)) < 0.045) * 0.9)
    m = c.w / 2
    d = np.hypot(c.u - m, c.v - m)
    word = np.maximum(c.text("КАБЕЛЬ", m - 0.50, m - 0.46, 0.130, 0.030, 6), c.text("3Х70", m - 0.30, m + 0.26, 0.105, 0.026, 9))
    rgb = mix(rgb, "WHITEWASH_LIGHT", word * (0.45 * c.n(0.10, 703, 3) + 0.35 * c.fine + 0.25 * c.n(0.03, 704) < 0.62) * 0.85)
    for a in np.arange(8) * np.pi / 4 + 0.2:
        u, v = m + 0.30 * np.cos(a), m + 0.30 * np.sin(a)
        rgb = mix(rust_run(c, rgb, u, v, 0.2, 0.022), "COAL", c.disc(u, v, 0.018))
    rgb = mix(rgb, ramp(c.fine, ["RUST", "SOOT"]), (np.abs(d - 0.115) < 0.035) * 0.9)
    return mix(rgb, "NEAR_BLACK", (d < 0.075) * 1.0)


def bench(S, cfg):
    r = S.rng
    W, D = cfg["size"]
    lo, hi = cfg["back"], cfg["front"]
    Y = lambda z: lo + (hi - lo) * (z + D / 2) / D
    bx, bz = cfg["bench"]["at"]
    top = cfg["bench"]["top"]
    lx, ly, lz = cfg["lamp"]["at"]
    x0, x1 = cfg["open"]["x"]
    age = years(W, D, [((lx, ly + 0.25, lz), 0.42, 0.7, 0.35)])
    F = lambda x, z, ry, y=0.0, rx=0.0, rz=0.0: S.frame((x, y, z), (rx, ry, rz))
    S.piece("all")
    n0 = len(S.parts)

    # round posts with the bark on, purlins that have bent under the tin
    F(0, 0, 0)
    for x, z, q in ((-W / 2, D / 2, 0.075), (x1 + 0.06, D / 2 - 0.02, 0.062), (W / 2, D / 2, 0.070), (-W / 2, -D / 2, 0.065), (W / 2, -D / 2, 0.068), (-0.1, -D / 2 - 0.05, 0.055)):
        h = Y(z) - 0.06
        S.tube([(x + r.normal(0, 0.02), -0.05, z), (x + r.normal(0, 0.04), h * 0.5, z + r.normal(0, 0.02)), (x + r.normal(0, 0.02), h, z)], [q, q * 0.92, q * 0.82], 7, "bark", bump=0.007, dens=0.75)
    beam(S, (-W / 2 + 0.03, 1.70, D / 2 - 0.02), (-1.17, Y(D / 2) - 0.12, D / 2 - 0.02), (0.05, 0.075), tone="brown", nails=())        # a strut in the corner
    for z in (-D / 2, 0.05, D / 2 + 0.02):
        S.tube([(-W / 2 - 0.24, Y(z) - 0.045, z), (-0.35, Y(z) - 0.085, z + 0.02), (W / 2 + 0.20, Y(z) - 0.04, z)], [0.058, 0.052, 0.044], 7, "bark", bump=0.004, dens=0.6)

    # left: two side boards off a lorry, one over the other, chain-link above them
    F(-W / 2 - 0.05, 0, 0)
    for i, (y, h, x, tilt, paint) in enumerate(((0.06, 0.60, 0.0, 0.7, GREEN), (0.68, 0.56, -0.02, -1.4, BLUE))):
        S.box((x, y + h / 2, 0.02 * i), (0.040, h, D + 0.10 - 0.16 * i), "wood", rot=(tilt, 0, 0), j=0.008, paint=paint, peel=0.42, photo="weathered_planks", decal=lambda c, rgb: mix(lorry(c, rgb), "COAL", (np.abs(c.v - c.h / 2) < 0.006) * 0.9) if c.face in ("-x", "+x") else rgb, back=0.7, backs="+x")
    g = [[(0.02 - 0.05 * np.sin(np.pi * k / 6) * np.sin(np.pi * i / 3 + 0.3), 2.00 + 0.24 * k / 6 - 0.10 * np.sin(np.pi * k / 6) - (0.80 + 0.20 * k / 6) * i / 3, -D / 2 + D * k / 6) for k in range(7)] for i in range(4)]
    S.grid(g, "metal", paint=GREYP, amount=0.6, decal=lambda c, rgb: netting(c, rgb, (1.7, 0.38, 0.26), 0.13, 0.024), **dict(WIRE, dens=1.0))
    F(-W / 2 - 0.02, -0.55, 0, 1.18)                           # sacking hung over the wire where the wind comes from

    def sacking(c, rgb):
        rgb = mix(rgb, "MUD", ss(0.45, 0.8, c.n(0.16, 711, 3)) * 0.6)
        return rgb, ((c.v < c.h - 0.04 - 0.24 * c.n((0.09, 9, 0.09), 712)) & (c.n(0.07, 713, 2) < 0.84)).astype(float)
    S.grid([[(-0.03 - 0.03 * np.sin(2.4 * k + 0.7 * i) * (0.3 + i / 4), 0.86 - 0.05 * np.sin(np.pi * k / 5) - 0.90 * i / 4, -0.55 + 1.00 * k / 5) for k in range(6)] for i in range(5)], "cloth", layer="cut", names="WOOD_DARK DIRT WOOL_DARK WALLPAPER_DARK", dens=0.8, decal=sacking)

    # back: boards laid flat, each another width, two with daylight between them; a sheet of ply with a stencil
    F(0, -D / 2, -90)
    y = 0.02
    i = 0
    while y < lo - 0.09:
        h = r.uniform(0.11, 0.23)
        cut = r.uniform(-0.5, 0.6)
        for a, b in ((-W / 2 - r.uniform(0, 0.10), cut), (cut, W / 2 + r.uniform(0, 0.12))):
            if i == 5 and a > -1:
                continue
            S.box((r.normal(0, 0.006), y + h / 2, (a + b) / 2), (0.024, h - 0.010, b - a - 0.006), "wood", rot=(r.normal(0, 0.5), 0, 0), j=0.006, tone=OLD[r.integers(6)] if r.random() > 0.2 else ("newer", "brown")[r.integers(2)], back=0.8, backs="+x",
                  paint=(GREEN if r.random() < 0.5 else GREYP) if r.random() < 0.18 else None, peel=0.6, nails=[S.at + S.B @ A(s * 0.013, y + h / 2 + q, z) for z in (a + 0.05, b - 0.05) for q in (-0.03, 0.03) for s in (-1, 1)])
        y += h
        i += 1
    F(0.95, -D / 2 - 0.035, 180, 0.35, 0, -4)
    corrugated(S, 0.80, 1.05, n=11, paint=GREEN, amount=0.72)

    # right: the cheek of a cable drum leant and nailed on, boards round it
    F(W / 2, 0, 180)
    planks(S, 0.02, 0.02, Y(0.9) - 0.12, -D / 2 - 0.05, -0.62, OLD, w=0.18, ragged=0.03, back=0.6)
    planks(S, 0.02, 0.02, Y(-0.05) - 0.12, -0.62, 0.62, OLD, w=0.19, ragged=0.05, back=0.6, gone=(2,))
    planks(S, 0.02, 0.02, Y(-0.9) - 0.10, 0.62, D / 2 + 0.05, OLD, w=0.17, ragged=0.04, back=0.6)
    F(W / 2 + 0.03, 0.10, 0, 0.77)
    S.lathe((0, 0, 0), [(0.755, 0.0), (0.76, 0.05)], 18, "wood", axis=(1, 0.07, 0), tone="dark", decal=cheek, dens=0.95, bump=0.008)

    # the shut end of the front: tin off a garage, its word upside down now, a slat across
    F(0, D / 2, 90)

    def garage(c, rgb):
        for u in (0.10, 0.5, 0.88):
            rgb = rust_run(c, rgb, u * c.w, 0.05, 0.6, 0.03)
        rgb = mix(rgb, "WHITEWASH_DARK", c.text("Ь И П", 0.10, c.h * 0.62, 0.13, 0.030, 3) * (c.n(0.05, 721, 2) > 0.42) * 0.8) if c.face == "-x" else rgb
        return mix(rgb, "COAL", sum(c.disc(u * c.w, v, 0.011) for u in (0.05, 0.5, 0.95) for v in (0.04, c.h / 2, c.h - 0.05)))
    S.box((0.0, 0.98, 1.24), (0.012, 1.90, 0.98), "metal", rot=(-1.6, 0, 0), j=0.014, paint=("PAINT_GREEN_FADED", "FENCE_GREY"), amount=0.66, decal=garage, back=0.5, backs="+x")
    planks(S, 0.014, 1.90, Y(D / 2) - 0.10, x1 + 0.05, W / 2, ("old", "newer"), w=0.3, ragged=0.02)
    beam(S, (-0.022, 1.32, x1), (-0.022, 1.22, W / 2 + 0.10), (0.022, 0.11), tone="grey")
    beam(S, (-0.022, 0.40, x1 + 0.03), (-0.022, 0.46, W / 2 + 0.05), (0.022, 0.09), tone="old")

    # roof: three rusty sheets, none square to the next, and the lorry's tarpaulin over the hole, tied down with bricks on strings
    F(0, 0, 0)
    zb, zf = -D / 2 - 0.26, D / 2 + 0.50

    def sheet(x, w, skew, lift, slip, kind, curl=0.0):
        n = int(w / (0.085 if kind == "e" else 0.066)) | 1
        g = []
        for i in range(4):                                     # row 0 = the high front edge
            t = i / 3
            z = zf + (zb - zf) * t + slip
            g.append([(x + w * (k / (n - 1) - 0.5) + skew * (z - 0.1), Y(z) + 0.020 + lift + 0.014 * (-1) ** k * (1.6 if kind == "e" else 1) - 0.03 * np.sin(np.pi * t) + curl * (i == 0) * (k / (n - 1)) ** 3, z) for k in range(n)])
        if kind == "e":
            S.grid(g, "stuff", layer="cut", names="ETERNIT", dens=0.62, decal=eternit, dust=0.5)
        else:
            S.grid(g, "metal", layer="cut", paint=GREYP if kind == "t" else BLUE, amount=0.86 if kind == "t" else 0.62, dens=0.62, decal=wavy, dust=0.5)
    sheet(-1.42, 1.02, 0.03, 0.000, 0.05, "t")
    sheet(-0.48, 1.06, -0.03, 0.014, -0.07, "e")
    sheet(0.50, 1.08, 0.05, 0.026, 0.09, "b", 0.13)
    sheet(1.42, 1.00, -0.02, 0.010, -0.03, "t")
    n, m = 8, 8                                                # over the right end and down the wall
    g = []
    for i in range(m):
        d = 0.62 - 1.55 * i / (m - 1)                          # metres from the eave: + on the roof, - hanging
        row = []
        for k in range(n):
            z = zb - 0.06 + 1.62 * k / (n - 1)
            x = W / 2 + 0.24
            if d >= 0:
                p = (x - d, Y(z) + 0.075 + 0.012 * np.sin(2.3 * k + i), z)
            else:
                p = (x + 0.030 + 0.045 * np.sin(1.9 * k + 0.5 * i) * min(1, -d * 2), Y(z) + 0.055 + d * (1 - 0.22 * np.sin(np.pi * k / (n - 1))), z + 0.03 * np.sin(1.3 * k) * -d)
            row.append(p)
        g.append(row)
    S.grid([q[::-1] for q in g], "cloth", layer="cut", names=TARP, weave=0.03, dens=0.72, decal=lambda c, rgb: tarp(c, rgb, 0.16, 7))
    tilt = -np.degrees(np.arctan2(hi - lo, D))
    old = "GUARD_BOOTS SOOT RUST FLOORBOARDS VARNISH DIRT"
    for x, z in ((-1.75, 0.95), (-1.0, 1.35), (0.05, 1.45), (0.95, 0.3), (-0.9, -1.1), (0.3, -1.25), (1.45, -0.8)):
        F(x, z, r.uniform(0, 180), Y(z) + 0.12)
        S.box((0, 0, 0), (0.25, 0.115, 0.12), "stuff", names=old, j=0.008, dens=0.85)
    F(-0.62, 0.35, 12, Y(0.35) + 0.125, tilt)
    S.lathe((0, 0, 0), [(a, y) for a, y in ((0.20, 0.10), (0.205, 0.02), (0.27, 0.0), (0.33, 0.03), (0.345, 0.09), (0.33, 0.15), (0.27, 0.185), (0.205, 0.17), (0.20, 0.10))], 11, "stuff", caps=False, names=BLACKS, bump=0.006, dens=0.7,
            decal=lambda c, rgb: mix(rgb * (1 - 0.4 * (np.sin(c.u * 70) > 0.3) * (np.abs(c.v - c.h * 0.46) < 0.09))[..., None], ramp(c.fine, ["MUD", "MOSS"]), ss(0.55, 0.75, c.n(0.10, 461, 2)) * 0.7))
    F(0.35, -0.55, -8, Y(-0.55) + 0.12, tilt)
    beam(S, (-0.95, 0, 0), (0.85, 0.02, 0.05), (0.08, 0.11), tone="dark", j=0.012, nails=())

    # the only door: another tarpaulin rolled up under the front edge, tied with wire
    F(0, D / 2 + 0.11, 0)
    pts = [(x0 - 0.05, 2.27, 0), (x0 + 0.55, 2.215, 0.01), (-0.35, 2.185, 0.02), (0.25, 2.205, 0.01), (x1 + 0.10, 2.26, 0)]
    S.tube(pts, [0.060, 0.082, 0.070, 0.086, 0.062], 8, "cloth", names=TARP, bump=0.010, dens=0.8, decal=lambda c, rgb: mix(mix(rgb, "COAL", (np.abs(np.sin(c.u * 15 + c.v * 1.5)) < 0.10) * 0.8), "MUD", ss(0.5, 0.8, c.n(0.18, 731, 3)) * 0.5))
    for x, y in ((-1.10, 2.215), (-0.38, 2.185), (0.30, 2.208)):
        S.tube([(x + 0.01 * np.cos(a), y + 0.10 * np.sin(a), 0.015 + 0.098 * np.cos(a)) for a in np.arange(8) * np.pi / 4], 0.007, 3, "stuff", closed=True, names="WOOL_DARK STRAW DIRT", dens=0.8)
    S.tube([(-1.10, 2.13, 0.06), (-1.12, 1.93, 0.08), (-1.09, 1.84, 0.07)], 0.007, 3, "stuff", caps=False, names="WOOL_DARK STRAW DIRT", dens=0.8)
    aged(S, n0, age)

    # leaning outside: a car's bonnet by the left wall, a reel rim
    F(-W / 2 - 0.13, 0.45, 0, 0.0, 0, -11)
    S.grid([[(-0.02 - 0.05 * np.sin(np.pi * k / 5), 0.86 - 0.88 * i / 4, -0.55 + 1.1 * k / 5 + 0.05 * (i - 2) * (k / 5 - 0.5)) for k in range(6)] for i in range(5)], "metal", layer="cut", paint=("GUARD_OLD_CAP_TOP", "GUARD_OLD_COAT"), amount=0.66, dens=0.8,
           decal=lambda c, rgb: (age(c, rust_run(c, rgb, c.w * 0.5, 0.1, 0.5, 0.05)), (np.minimum(np.minimum(c.u, c.w - c.u), np.minimum(c.v, c.h - c.v)) + 0.05 * (c.n(0.08, 741) - 0.7) > 0).astype(float)))
    walls = len(S.parts)

    # ---- inside
    F(0, 0, 0)

    def skins(c, rgb):                                         # years of cut insulation trodden in, thickest before the bench
        d = np.hypot((c.P[..., 0] - bx) * 0.7, c.P[..., 2] - bz - 0.5)
        k = ss(1.0, 0.2, d)
        s = np.abs(np.sin(c.u * 55 + 14 * c.n(0.09, 751)) * np.sin(c.v * 47 + 14 * c.n(0.11, 752)))
        rgb = mix(rgb, "WHITEWASH_DARK", (s > 0.93) * (c.n(0.06, 753) > 0.5) * k * 0.85)
        rgb = mix(rgb, "COAL", (s < 0.05) * k * 0.8)
        return mix(rgb, "COPPER_DARK", (c.n(0.022, 754, 1) > 0.90) * k * 0.9)
    earth(S, W, D, 0.75, 755, skins, 9)
    for i in range(3):                                         # duckboard where he stands
        beam(S, (bx - 0.75 + r.normal(0, 0.04), 0.055, bz + 0.56 + 0.20 * i), (bx + 0.72 + r.normal(0, 0.05), 0.055, bz + 0.55 + 0.20 * i + r.normal(0, 0.01)), (0.026, 0.17), tone=("dark", "old", "brown")[i], dens=0.85)

    # the plank bench: the cellar's tools on it, in the cellar's order
    F(bx, bz, 0)
    table(S, -0.88, 0.88, -0.31, 0.31, top, 0.075, "brown", "x", 3, 0.060)
    beam(S, (-0.80, 0.10, 0.24), (0.80, 0.62, 0.25), (0.024, 0.09), tone="old")
    beam(S, (-0.82, 0.22, -0.02), (0.82, 0.20, 0.0), (0.028, 0.34), tone="dark")
    S.frame((bx, 0, bz), (0, 90, 0))                           # as in the cellar: x across the bench, -x where he stands, z along it
    T = lambda x, z, y=0.0: (x - 3.15, y, z + 1.60)
    t0 = top + 0.008
    for i in range(6):
        a = np.radians(-11 + r.normal(0, 7))
        c, d = A(*T(3.03 + 0.012 * i, -1.84 + 0.014 * i)), A(-np.sin(a), 0, np.cos(a)) * r.uniform(0.2, 0.27)
        S.tube([c - d + A(0, t0 + 0.004 * (i % 2), 0), c + A(r.normal(0, 0.012), t0 + 0.004, 0), c + d + A(0, t0, 0)], 0.0075, 4, "metal", paint=("COPPER", "COPPER_DARK"), amount=0.2, dens=1.6, damp=0, dust=0.2)
    for i in range(7):
        a, b, q = r.uniform(2.92, 3.3), r.uniform(-1.5, -0.9), r.uniform(0, 3.1)
        S.tube([T(a, b, t0), T(a + 0.05 * np.cos(q), b + 0.05 * np.sin(q), t0 + 0.012), T(a + 0.10 * np.cos(q + 0.6), b + 0.10 * np.sin(q + 0.6), t0)], 0.009, 4, "stuff", names=SHEATHS[i % 5], dens=1.4)
    loops(S, T(3.28, -2.12, top), 0.10, 3, BLACKS)
    loops(S, T(3.12, -2.30, top), 0.075, 2, SHEATHS[3], 0.009)
    loops(S, T(3.16, -1.35, 0.225), 0.15, 4, BLACKS, 0.015, lift=0.026)
    loops(S, T(3.12, -1.95, 0.225), 0.13, 3, SHEATHS[4], 0.012)
    S.box(T(3.10, -1.98, t0 + 0.002), (0.16, 0.006, 0.030), "metal", rot=(0, 119, 0), dens=2, paint=("ALUMINIUM", "LEAD_GREY"), amount=0.35)
    S.box(T(3.165, -1.86, t0 + 0.008), (0.11, 0.024, 0.032), "wood", rot=(0, 119, 0), tone="varnish", dens=1.8)
    vz = -1.12                                                 # the hand stripper: two rollers and a crank
    iron = dict(paint=("RUST", "SOOT"), amount=0.5, dens=1.4)
    S.box(T(3.33, vz, top + 0.045), (0.12, 0.09, 0.16), "metal", skip="-y", **iron)
    for dz in (-0.075, 0.075):
        S.box(T(3.33, vz + dz, top + 0.13), (0.13, 0.13, 0.026), "metal", **iron)
    for y in (0.105, 0.16):
        S.tube([T(3.33, vz - 0.065, top + y), T(3.33, vz + 0.065, top + y)], 0.022, 7, "metal", dens=1.6)
    S.tube([T(3.33, vz + 0.06, top + 0.105), T(3.33, vz + 0.13, top + 0.105), T(3.33, vz + 0.14, top + 0.09), T(3.33, vz + 0.15, top + 0.0), T(3.33, vz + 0.16, top - 0.01), T(3.33, vz + 0.225, top - 0.01)], [0.009, 0.009, 0.01, 0.01, 0.016, 0.018], 5, "metal", dens=1.6, paint=("WOOD", "MUD"), amount=0.3)
    S.tube([T(3.33, vz - 0.06, top + 0.125), T(3.32, vz - 0.30, top + 0.13), T(3.29, vz - 0.52, top + 0.07), T(3.26, vz - 0.78, top + 0.01)], 0.018, 6, "stuff", names=BLACKS, dens=1.2)

    # coils on nails over the bench, a few tools on a board
    zz = -D / 2 + 0.035
    F(0, 0, 0)
    for x, y, q, n, wire, k in ((-1.42, 1.72, 0.20, 4, 0.014, 0), (-0.98, 1.80, 0.15, 3, 0.010, 3), (-0.60, 1.70, 0.18, 4, 0.016, 1), (-0.20, 1.78, 0.12, 3, 0.009, 4), (1.10, 1.74, 0.22, 5, 0.013, 2), (1.46, 1.62, 0.14, 3, 0.011, 0)):
        S.tube([(x, y - 0.01, zz - 0.02), (x + 0.004, y + 0.012, zz + 0.085)], 0.007, 4, "metal", dens=1.2)
        loops(S, (x, y - 0.005, zz), q, n, SHEATHS[k], wire, flat=False)
    loops(S, (-1.30, 0.045, 0.25), 0.24, 5, BLACKS, 0.019, lift=0.034)
    loops(S, (-1.24, 0.215, 0.27), 0.19, 3, SHEATHS[3], 0.013)

    # a crate to sit on, stencilled, a folded sack on it
    cx, cz = 0.98, -0.28
    F(cx, cz, -14, 0.035)
    for x in (-0.20, 0.20):
        for z in (-0.15, 0.15):
            beam(S, (x, 0, z), (x, 0.34, z), (0.032, 0.032), tone="dark", nails=())
    for i in range(3):
        y = 0.06 + 0.118 * i
        for z in (-0.172, 0.172):
            beam(S, (-0.225, y + r.normal(0, 0.005), z), (0.225, y + r.normal(0, 0.005), z), (0.10, 0.012), tone=("brown", "old", "grey")[(i + (z > 0)) % 3])
        for x in (-0.222, 0.222):
            beam(S, (x, y, -0.166), (x, y + r.normal(0, 0.005), 0.166), (0.012, 0.10), tone=("grey", "brown")[i % 2])
    for i in range(3):
        beam(S, (-0.235, 0.352, -0.115 + 0.115 * i), (0.235, 0.352 + r.normal(0, 0.003), -0.115 + 0.115 * i), (0.014, 0.108), tone=("old", "brown", "grey")[i])
    S.grid([[(0.19 - 0.38 * k / 4, 0.366 + 0.030 * np.sin(np.pi * k / 4) ** 0.5 * (0 < i < 3) + r.normal(0, 0.003) - 0.10 * (i == 3), -0.13 + 0.10 * i) for k in range(5)][::-1] for i in range(4)], "cloth", names="WOOD_DARK DIRT WOOL_DARK WALLPAPER_DARK", dens=1.1, damp=0)

    # the lamp: hangs by its bail from a wire hook under the middle purlin
    F(lx, lz, 20, ly - 0.200, 2)
    S.lathe((0, 0, 0), [(0.062, 0), (0.066, 0.012), (0.066, 0.055), (0.040, 0.080), (0.030, 0.100), (0.034, 0.122), (0.034, 0.136)], 9, "metal", paint=GREEN, amount=0.55, dens=1.6, bump=0.001)
    S.lathe((0, 0.300, 0), [(0.034, 0), (0.042, 0.008), (0.040, 0.030), (0.022, 0.055), (0.026, 0.062), (0.010, 0.075)], 8, "metal", paint=GREEN, amount=0.7, dens=1.6)
    for s in (-1, 1):
        S.tube([(s * 0.050, 0.05, 0), (s * 0.072, 0.13, 0), (s * 0.068, 0.27, 0), (s * 0.034, 0.315, 0)], 0.005, 4, "metal", caps=False, dens=1.4)
    S.tube([(-0.068, 0.27, 0), (-0.055, 0.40, 0), (0.0, 0.445, 0), (0.055, 0.40, 0), (0.068, 0.27, 0)], 0.004, 3, "metal", caps=False, dens=1.2)
    F(lx, lz, 0)
    S.tube([(0, ly + 0.225, 0), (0.010, ly + 0.245, 0), (0.0, ly + 0.32, 0), (-0.01, Y(lz) - 0.09, 0.0)], 0.005, 3, "metal", caps=False, dens=1.0)
    S.piece("glow")                                            # the glass: the only thing here that shines (tools/build_plots_sheds.gd)

    def glass(c, rgb):
        rgb = ramp(1.05 - np.abs(c.v / c.h - 0.60) * 1.5 + 0.2 * (c.fine - 0.5), "WOOD_DARK VARNISH_LIGHT STRAW GUARD_BRASS PAPER TEXT_PAPER".split())
        return mix(rgb, "SOOT", ss(0.34, 0.05, c.v / c.h + 0.3 * (c.n(0.03, 499) - 0.5)) * 0.9)
    F(lx, lz, 20, ly - 0.200, 2)
    S.lathe((0, 0.134, 0), [(0.030, 0), (0.048, 0.040), (0.050, 0.080), (0.040, 0.130), (0.032, 0.168)], 9, "stuff", caps=False, names="PAPER", dens=2.2, dust=0, dirt=0, damp=0, decal=glass)
    S.piece("all")
    S.frame()

    # it has slid sideways, away from the wind, and the tin sags between the posts
    def push(x, y, z):
        k = np.clip(y, 0, None) / 2.2
        up = ss(1.75, 2.1, y)
        return 0.070 * k * k + 0.015 * k * np.sin(2.4 * z), -0.060 * up * np.sin(np.pi * np.clip((x + 1.7) / 2.4, 0, 1)) + 0.035 * up * np.sin(1.1 * x + 1.0), -0.030 * k + 0.02 * k * np.sin(1.6 * x)
    lean(S, n0, walls, push)


SETS = {"stove": stove, "bench": bench}
