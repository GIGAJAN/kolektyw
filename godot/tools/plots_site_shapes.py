"""What stands in the whole allotment garden (#828) beside the accepted sample: simple shapes with a paint recipe each.

Every piece is built round its own 0, 0 (the ground is y = 0); data/plots/site.json says where it stands. Paint, boards, wire and
weeds are the sample's (plots_shapes.py). Nothing is straight: every board leans a little, by a seed.
"""
import numpy as np
import cellar_props_kit as kit
import plots_shapes as ps
from cellar_props_kit import A, mix, ramp, ss, turn
from cellar_props_shapes import beam, hinge, leaf, netting, padlock, plank
from plots_shapes import BLUE, GREEN, GREYP, OLD, broken_concrete, felt, rust_run

LIFT = 1.12
SPAN, HIGH = 2.5, 1.60       # one stretch of the fence, post to post
WIRE = dict(layer="cut", dens=1.35, dust=0, dirt=0.5, damp=0.6, gain=1.12)
TIN = dict(amount=0.72, dens=0.9)


# ================================================================ fence

def wire_paint(hole=None, own=0):
    def f(c, rgb):
        rgb = mix(rgb, "RUST", ss(0.52, 0.80, c.n(0.35, 111 + own, 3)) * 0.45)
        rgb, m = netting(c, rgb, None, 0.078, 0.0125)
        if hole:
            m = m * (np.hypot((c.u - hole[0]) * 0.9, c.v - (c.h - hole[1])) + 0.16 * (c.n(0.07, 112, 2) - 0.5) > hole[2])
        return rgb, m * ~((c.v > c.h - 0.10) & (c.n(0.10, 113 + own, 2) > 0.60))
    return f


def span(S, name, kind, sag, belly, own, hole=None):
    """A post at x = 0 and the wire to the next one at x = 2.5. The wire is tied at the same height at both ends, so any follows any."""
    r = S.rng
    S.piece(name)
    tip = A(r.normal(0, 0.05), HIGH + r.uniform(0.0, 0.10), r.normal(0, 0.07))
    if kind == "concrete":
        beam(S, tip * -0.08, tip * 1.03, (0.105, 0.12), "concrete", j=0.012, decal=broken_concrete, skip="-y")
    elif kind == "wood":
        beam(S, tip * -0.05, tip * 1.0, (0.085, 0.10), j=0.010, tone="dark", skip="-y", nails=())
    else:
        S.tube([tip * -0.06, tip * 0.45 + A(0.012, 0, -0.01), tip * 1.05], 0.029, 6, "metal", paint=GREEN, amount=0.78, bump=0.002)
    g = []
    for i in range(7):
        y = i / 6
        row = []
        for k in range(11):
            t = k / 10
            slack = np.sin(np.pi * t) ** 0.8
            p = A(t * SPAN, (HIGH - 0.06) * (1 - y) + 0.012, 0)
            p[1] -= sag * slack * (1 - y) ** 1.6 * (1 + 0.35 * np.sin(5 * t + own * 2))
            p[2] += belly * slack * np.sin(np.pi * min(y * 1.15, 1)) + r.normal(0, 0.008) * slack
            if y > 0.99:
                p += A(0, 0.05 * max(0, np.sin(4.4 * t + 1.9 * own)), 0.07 * np.sin(7 * t + own)) * slack
            if hole:
                p[2] -= 0.13 * ss(0.8, 0.3, np.hypot(p[0] - hole[0], p[1] - hole[1]))
            row.append(p)
        g.append(row)
    S.grid(g, "metal", paint=("CONCRETE", "LEAD_GREY"), amount=0.35 + 0.07 * own, decal=wire_paint(hole, own * 7), **WIRE)
    S.tube([p + A(0, 0.004, 0) for p in g[0]], 0.0065, 3, "metal", caps=False, paint=GREYP, amount=0.6, dens=0.4)


def mesh(S, cfg):
    for i, (kind, sag, belly) in enumerate((("steel", 0.10, 0.07), ("concrete", 0.24, -0.12), ("steel", 0.36, 0.15), ("concrete", 0.15, 0.10), ("wood", 0.29, -0.09))):
        span(S, "span%d" % i, kind, sag, belly, i)


def corrugated(S, w, h, n=13, amp=0.016, paint=("ETERNIT", "LEAD_GREY"), amount=0.78, dens=0.95, bend=0.0):
    """A sheet of wavy tin standing at 0, 0, with a gnawed edge and nail holes."""
    g = [[(-w / 2 + w * k / (n - 1), h - (h + 0.03) * i / 2 + 0.02 * np.sin(k * 1.7) * (i == 0), amp * (-1) ** k + bend * i * (k / n - 0.4)) for k in range(n)] for i in range(3)]
    S.grid(g, "metal", layer="cut", paint=paint, amount=amount, dens=dens,
           decal=lambda c, rgb: (mix(rgb, "COAL", sum(c.disc(u * c.w, 0.07, 0.012) for u in (0.2, 0.75))), (np.minimum(c.h - c.v, np.minimum(c.u, c.w - c.u)) + 0.09 * (c.n(0.06, 115, 2) - 0.66) > 0).astype(float)))


def bars(S, w, h, gone=3, bent=4, **o):
    """The head of an iron bed."""
    o = dict(dict(paint=("WHITEWASH_DARK", "GUARD_OLD_CAP_TOP"), amount=0.42, dens=0.8), **o)
    S.tube([(-w / 2, -0.05, 0), (-w / 2, h * 0.82, 0), (-w / 2 + 0.05, h * 0.95, 0), (-w / 2 + 0.16, h, 0), (w / 2 - 0.16, h, 0), (w / 2 - 0.05, h * 0.95, 0), (w / 2, h * 0.82, 0), (w / 2, -0.05, 0)], 0.017, 6, "metal", **o)
    for y in (0.30, 0.78):
        S.tube([(-w / 2, y * h, 0), (0.02, y * h - 0.012, 0.004), (w / 2, y * h, 0)], 0.011, 4, "metal", caps=False, **o)
    for i in range(6):
        if i != gone:
            x = -w / 2 + w * (i + 1) / 7
            S.tube([(x, 0.30 * h, 0), (x + (0.07 if i == bent else 0.004), 0.55 * h, 0.02 * (i == bent)), (x, 0.78 * h, 0)], 0.0075, 4, "metal", caps=False, **o)


def sign(c, rgb):
    """The name of the gardening cooperative (invented), brushed on by hand long ago."""
    ink = np.maximum(c.text("САДЫ", c.w * 0.09, c.h * 0.10, 0.125, 0.024, 5), c.text("РАССВЕТ-2", c.w * 0.07, c.h * 0.58, 0.108, 0.020, 8))
    ink = ink * (0.42 * c.n(0.16, 171, 3) + 0.30 * c.fine + 0.35 * c.n(0.035, 172, 2) < 0.68)
    rgb = mix(rgb, "BRICK_SOOT", ink * 0.95)
    for u in (0.05, c.w * 0.5, c.w - 0.05):
        rgb = mix(rust_run(c, rgb, u, 0.03, 0.30, 0.018), "TAR", c.disc(u, 0.03, 0.010))
    return rgb


def gate(S, cfg):
    """Two leaves of pipe and wire, their posts, the sign over them, the chain; and what the fence was patched with."""
    r = S.rng
    W, H = cfg["gate"]["leaf"], 1.62
    for name, bent in (("leafa", 0.0), ("leafb", 0.10)):
        S.piece(name)
        o = dict(paint=GREEN, amount=0.70 + bent, bump=0.002, dens=0.8)
        S.tube([(0.03, 0.10, 0), (0.03, H, 0), (W * 0.55, H - 0.35 * bent, 0.02), (W, H - bent, 0), (W, 0.12 - bent * 0.3, bent), (W * 0.5, 0.09, 0), (0.03, 0.10, 0)], 0.021, 6, "metal", caps=False, **o)
        S.tube([(0.03, 0.16, 0), (W * 0.5, 0.82, bent * 0.6), (W, H - 0.08 - bent, 0)], 0.015, 5, "metal", caps=False, **o)
        g = [[(0.03 + (W - 0.03) * k / 6, H - bent * k / 6 - (H - 0.12) * i / 5, 0.012 + (0.05 + bent) * np.sin(np.pi * k / 6) * np.sin(np.pi * i / 5) + r.normal(0, 0.006)) for k in range(7)] for i in range(6)]
        S.grid(g, "metal", paint=("CONCRETE", "LEAD_GREY"), amount=0.5, decal=wire_paint((1.05, 0.30, 0.17) if bent else None, 30 + int(bent * 100)), **WIRE)
        for y in (0.38, 1.32):
            S.tube([(-0.01, y - 0.05, 0), (-0.01, y + 0.05, 0)], 0.028, 6, "metal", amount=0.85)
    S.piece("arch")
    for x, lean in ((-1.56, 0.03), (1.56, -0.05)):
        S.tube([(x, -0.1, 0), (x + lean * 0.4, 1.3, 0.01), (x + lean, 2.62, -0.02)], 0.052, 8, "metal", paint=GREEN, amount=0.74, bump=0.003)
    S.tube([(-1.60, 2.58, -0.02), (0.1, 2.52, 0.0), (1.58, 2.56, -0.02)], 0.028, 6, "metal", paint=GREEN, amount=0.8, bump=0.003)
    S.box((-0.12, 2.82, 0.015), (1.62, 0.52, 0.012), "metal", rot=(-3, 0, -2.2), j=0.012, paint=("WALLPAPER", "SILICATE_DARK"), amount=0.30, dens=1.2, decal=lambda c, rgb: sign(c, rgb) if c.face == "-z" else rgb)
    for x in (-0.7, 0.5):
        beam(S, (x, 2.50, 0), (x + 0.02, 3.02, 0.03), (0.02, 0.03), "metal")
    S.piece("chain")
    p = [A(-0.10, 0.98, -0.05), A(-0.05, 0.84, -0.09), A(0.04, 0.80, -0.10), A(0.12, 0.95, -0.05), A(0.08, 1.05, 0.04), A(-0.06, 1.06, 0.05)]
    S.tube(p, 0.014, 4, "metal", closed=True, amount=0.6, dens=1.6, decal=lambda c, rgb: mix(rgb, "COAL", (np.sin(c.v * 160) > 0.35) * 0.85))
    S.frame((0.03, 0.74, -0.11), (0, -90, 0))
    padlock(S, 0, 0, 0, 1.5, paint=("ALUMINIUM", "LEAD_GREY"))
    S.frame()

    # patches: each leans on the inside of the wire (-z is the garden)
    S.piece("tin")
    S.frame((0, 0.02, -0.16), (8, 0, -5))
    corrugated(S, 0.74, 0.98, bend=0.03)
    S.piece("bedhead")
    S.frame((0, 0.03, -0.17), (7, 2, 6))
    bars(S, 0.92, 1.02)
    S.piece("slats")
    S.frame((0, 0, -0.13), (6, 0, 0))
    for i in range(5):
        y = 0.16 + 0.24 * i + r.normal(0, 0.03)
        beam(S, (-0.78 + r.normal(0, 0.09), y, 0), (0.78 + r.normal(0, 0.09), y + r.normal(0, 0.07), 0.01), (0.020, r.uniform(0.08, 0.14)), tone=OLD[r.integers(6)], paint=GREEN if i == 2 else None, peel=0.6)
    for x in (-0.62, 0.58):
        beam(S, (x, 0.0, -0.02), (x + r.normal(0, 0.05), 1.32, -0.02), (0.03, 0.05), tone="dark")
    S.piece("door")
    S.frame((0.38, 0.0, -0.42), (0, 90, -13))
    leaf(S, 0.74, 1.72, ("grey", "old", "dark"), n=5, paint=BLUE, peel=0.62)
    S.piece("rag")
    S.frame((0, 1.48, -0.05))

    def rag(c, rgb):
        hem = c.v < c.h - 0.05 - 0.30 * c.n((0.09, 9, 0.09), 181)
        return mix(rgb, "MUD", ss(0.45, 0.8, c.n(0.16, 182, 3)) * 0.6), (hem & (c.n(0.08, 183, 2) < 0.83)).astype(float)
    g = [[(-0.42 + 0.84 * k / 6 * (1 - 0.13 * i / 5), 0.02 - 0.05 * np.sin(np.pi * k / 6) - 0.84 * i / 5, -0.02 - 0.045 * np.sin(2.4 * k + 0.7 * i) * (0.3 + i / 5)) for k in range(7)] for i in range(6)]
    S.grid(g, "cloth", layer="cut", names="GUARD_BOOTS ROBINIA_BARK WOOL_DARK DIRT", decal=rag, dens=0.9)
    S.frame()
    span(S, "holespan", "concrete", 0.20, 0.06, 5, hole=(1.3, 0.40, 0.42))


# ================================================================ sheds

def cabin(S, W, D, eaves, ridge, door, r, tin=(), broken=(), wide=0.16):
    """Four walls of upright boards under a pitched roof (ridge along the depth), the dark inside, a door in the front (+z)."""
    top = lambda x: eaves + (ridge - eaves) * (1 - abs(x) / (W / 2))
    age = ps.weather({"shed": dict(at=[0, 0], ry=0, size=[W, D], high=ridge, eaves=eaves, pipe=dict(y=-50, z=0))})
    F = lambda x, y, z, ry=0.0, rx=0.0, rz=0.0: S.frame((x, y, z), (rx, ry, rz))
    dark = dict(names="NEAR_BLACK COAL NEAR_BLACK", dens=0.14, dust=0, gain=0.55)
    q = 0.035
    F(0, 0, 0)
    for z, s in ((D / 2 - q, 1), (-D / 2 + q, -1)):            # front and back, each in two halves up to the ridge
        for a, b in ((-W / 2 + q, 0), (0, W / 2 - q)):
            a, b = (a, b) if s > 0 else (b, a)
            S.quad((a, top(a), z), (b, top(b), z), (b, 0, z), (a, 0, z), "stuff", **dark)
    for x, s in ((W / 2 - q, 1), (-W / 2 + q, -1)):
        S.quad((x, eaves, s * D / 2), (x, eaves, -s * D / 2), (x, 0, -s * D / 2), (x, 0, s * D / 2), "stuff", **dark)

    def wall(L, h_of, gap=None, bare=()):
        z, i = -L / 2, 0
        while z < L / 2 - 0.02:
            b = min(z + wide * r.uniform(0.65, 1.4), L / 2)
            if gap and z < gap[0] < b:
                b = gap[0]
            elif gap and gap[0] - 0.01 <= z < gap[1] - 0.01:
                b = gap[1]
            y0, y1 = 0.05 + abs(r.normal(0, 0.03)), min(h_of(z), h_of(b)) - abs(r.normal(0, 0.012))
            if gap and gap[0] - 0.01 <= z < gap[1] - 0.01:
                y0 = gap[2]
            if i not in bare and y1 - y0 > 0.05:
                extra = dict(paint=GREEN if r.random() < 0.5 else GREYP, peel=r.uniform(0.5, 0.72)) if r.random() < 0.25 else {}
                plank(S, r.normal(0, 0.004), y0, y1, z + 0.004, b - 0.004, OLD[r.integers(6)] if r.random() > 0.12 else "newer", lean=0.5, nails=(0.25, max(y1 - y0 - 0.12, 0.3)), **extra)
                p = S.parts[-1]
                old = p["o"]["decal"]
                p["o"]["decal"] = lambda c, rgb, old=old: age(c, old(c, rgb))
                p["back"], p["backs"] = 0.12, "+x-z+z"
            z, i = b, i + 1
    d0, d1 = door["x"] - door["w"] / 2, door["x"] + door["w"] / 2
    F(0, 0, D / 2, 90)
    wall(W, top, (d0, d1, door["h"] + 0.06))
    F(0, 0, -D / 2, -90)
    wall(W, top, bare=broken)
    F(W / 2, 0, 0, 180)
    wall(D, lambda z: eaves)
    F(-W / 2, 0, 0, 0)
    wall(D, lambda z: eaves)
    aged = dict(decal=age, back=0.3, backs="+x")
    F(0, 0, 0)
    for x in (-1, 1):
        for z in (-1, 1):
            beam(S, (x * (W / 2 + 0.004), 0, z * (D / 2 + 0.004)), (x * (W / 2 + 0.004) + r.normal(0, 0.012), eaves, z * (D / 2 + 0.004)), (0.07, 0.07), tone="dark", **aged)
    # the door, a little off its line
    F(d1, 0.05, D / 2 + 0.02, 90 - door["open"], 0, door.get("hang", 0))
    n0 = len(S.parts)
    leaf(S, door["w"], door["h"], ("grey", "old", "old"), n=4, z_brace=False, paint=door["paint"], peel=0.56)
    for p in S.parts[n0:]:
        old = p["o"].get("decal")
        p["o"]["decal"] = lambda c, rgb, old=old: door.get("mark", lambda c, rgb: rgb)(c, age(c, old(c, rgb) if old else rgb))
    for y in (0.30, door["h"] - 0.35):
        hinge(S, -0.002, y, -0.02, -1)
        beam(S, (-0.018, y + 0.10, -0.03), (-0.018, y + 0.12, -door["w"] + 0.03), (0.016, 0.085), tone="old", **aged)
    return F, top, age


def pitched(S, F, W, D, eaves, ridge, over, sheet):
    """Two slopes; each a wavy sheet whose lower edge hangs."""
    for s in (-1, 1):
        L = np.hypot(W / 2, ridge - eaves) + over
        slope = np.arctan2(ridge - eaves, W / 2)
        n, g = 19, []
        for i in range(4):
            d = L * i / 3
            g.append([(s * d * np.cos(slope), ridge + 0.04 - d * np.sin(slope) + 0.013 * (-1) ** k - (i == 3) * 0.05 * np.sin(k * 0.6 + s) ** 2, (-D / 2 - over + (D + 2 * over) * k / (n - 1)) * (-s)) for k in range(n)])
        F(0, 0, 0)
        S.grid(g, "metal", layer="cut", decal=sheet, **dict(TIN, paint=("LEAD_GREY", "FENCE_GREY")))
    S.tube([(0, ridge + 0.055, -D / 2 - over), (0.01, ridge + 0.05, 0), (0, ridge + 0.055, D / 2 + over)], 0.045, 5, "metal", caps=False, amount=0.85, squash=A(1, 0.5, 1))


def sheet_paint(c, rgb):
    """Laps every 0.8 m, nails with rust runs, one sheet much rustier, leaves and moss in the low end."""
    k = np.floor((c.u + 0.1 * np.sin(c.v * 2)) / 0.82)
    own = np.modf(np.abs(np.sin(k * 12.9 + c.seed % 7) * 43.7))[0]
    rgb = mix(rgb, "RUST", ss(0.62, 0.95, own) * (0.35 + 0.5 * c.n(0.3, 191, 3)))
    rgb = rgb * (1 - 0.28 * (np.sin(c.u * 2 * np.pi / 0.105) > 0.2) * (0.6 + 0.4 * c.n(0.4, 192)))[..., None]
    rgb = mix(rgb, "COAL", (np.abs((c.u / 0.82) % 1 - 0.02) < 0.012) * 0.8)
    for i in range(int(c.w / 0.41)):
        for v in (0.09, c.h * 0.55):
            u = 0.2 + i * 0.41 + 0.03 * np.sin(i * 5)
            rgb = mix(rust_run(c, rgb, u, v, 0.22, 0.02), "TAR", c.disc(u, v, 0.010))
    rgb = mix(rgb, ramp(c.fine, ["MUD", "MOSS", "WOOL_DARK"]), (c.n(0.08, 193, 3) > 0.6) * ss(c.h * 0.5, c.h, c.v) * 0.8)
    edge = np.minimum(np.minimum(c.u, c.w - c.u), c.h - c.v)
    return rgb, (edge + 0.10 * (c.n(0.08, 194, 3) - 0.60) > 0).astype(float)


def barrel(S, F, x, z, q, H, paint, lean):
    F(x, 0, z, 40, lean, -lean * 0.5)

    def drum(c, rgb):
        if c.face == "skin":
            for i in range(6):
                rgb = rust_run(c, rgb, c.r.uniform(0, c.w), c.h * c.r.choice([0.09, 0.36, 0.64]), c.r.uniform(0.1, 0.34), c.r.uniform(0.01, 0.03))
        return rgb
    S.lathe((0, 0, 0), [(q, 0), (q, H * 0.32), (q * 1.045, H * 0.345), (q, H * 0.37), (q, H * 0.63), (q * 1.045, H * 0.655), (q, H * 0.68), (q * 0.99, H - 0.015), (q * 1.03, H), (q * 0.93, H - 0.004), (q * 0.92, H - 0.09)],
            12, "metal", paint=paint, amount=0.76, bump=0.008, decal=drum,
            capmat=("stuff", dict(names="COAL DITCH_WATER GUARD_BOOTS DITCH_WATER FLOOR_DARK", dust=0, decal=lambda c, rgb: mix(rgb, "WOOL_DARK", (c.n(0.045, 103) > 0.78) * 0.9))))


def tinshed(S, cfg):
    """A small gabled tool shed under wavy tin, a gutter on wire hooks, a barrel under its end."""
    r = S.rng
    S.piece("tinshed")
    W, D = 2.8, 2.2
    F, top, age = cabin(S, W, D, 1.95, 2.55, dict(x=0.45, w=0.82, h=1.80, open=7, hang=0.8, paint=BLUE), r, broken=(4,))
    pitched(S, F, W, D, 1.95, 2.55, 0.20, sheet_paint)
    # tin nailed over the back corner and one side, a small window under two crossed boards
    F(-0.75, 0.35, -D / 2 - 0.035, 180, 0, 2)
    corrugated(S, 1.0, 1.25, n=15, paint=("LEAD_GREY", "SILICATE_DARK"), dens=0.8)
    F(-W / 2 - 0.02, 1.05, 0.15, 0)
    w, h = 0.60, 0.50
    S.quad((-0.004, h, -w / 2), (-0.004, h, w / 2), (-0.004, 0, w / 2), (-0.004, 0, -w / 2), "stuff", names="COAL CAB_GLASS GLASS_DIRTY", big=0.7,
           decal=lambda c, rgb: mix(rgb, "WHITEWASH_DARK", c.strokes([[(0.0, 0.32), (0.22, 0.2), (0.6, 0.27)], [(0.22, 0.2), (0.3, 0)], [(0.22, 0.2), (0.16, 0.5)]], 0.007) * 0.7))
    for a, b in (((0, -0.02, -w / 2 - 0.05), (0, -0.02, w / 2 + 0.05)), ((0, h + 0.01, -w / 2 - 0.05), (0, h + 0.02, w / 2 + 0.05)), ((0, 0, -w / 2), (0, h, -w / 2)), ((0, 0, w / 2), (0, h, w / 2))):
        beam(S, a, b, (0.036, 0.05), tone="grey", paint=("WHITEWASH_DARK", "SILICATE_DARK"), peel=0.62, back=0.3, backs="+x", decal=age)
    beam(S, (-0.035, 0.02, -w / 2 - 0.12), (-0.035, h - 0.04, w / 2 + 0.10), (0.02, 0.12), tone="newer", decal=age)
    beam(S, (-0.050, h * 0.75, -w / 2 - 0.09), (-0.050, 0.10, w / 2 + 0.14), (0.02, 0.10), tone="old", decal=age)
    # gutter on the +x eave, falling to the front; the short pipe hangs crooked over the barrel
    F(0, 0, 0)
    gx = W / 2 + 0.23
    g = [[(gx + 0.055 * np.cos(a), 1.86 - 0.05 * (z / D + 0.5) - 0.055 * np.sin(a), z) for a in np.linspace(0, np.pi, 5)] for z in (-D / 2 - 0.15, -0.3, 0.4, D / 2 + 0.05)]
    S.grid(g, "metal", layer="cut", **TIN)
    S.tube([(gx, 1.77, D / 2 - 0.32), (gx + 0.03, 1.60, D / 2 - 0.33), (gx + 0.14, 1.16, D / 2 - 0.36)], 0.036, 6, "metal", caps=False, bump=0.004, **TIN)
    barrel(S, F, 1.78, 0.75, 0.30, 0.92, GREEN, 2.0)
    # left behind: boards on the wall, a wheel without a tyre
    F(-W / 2, 0, -0.75)
    for i, (z, L) in enumerate(((-0.1, 1.5), (0.06, 1.75), (0.2, 1.2))):
        beam(S, (-0.42 + 0.05 * i, 0.01, z), (-0.05 - 0.02 * i, L, z + r.normal(0, 0.1)), (0.024, r.uniform(0.09, 0.15)), tone=OLD[i + 2], back=0.4, backs="-x")
    F(0.62 - 1.35, 0.30, D / 2 + 0.14, 0, -14, 0)
    ang = np.linspace(0, 2 * np.pi, 13)[:-1]
    S.tube([(0.27 * np.cos(a), 0.27 * np.sin(a), 0) for a in ang], 0.016, 4, "metal", closed=True, amount=0.85)
    for a in np.linspace(0, np.pi, 5)[:-1]:
        S.tube([(-0.26 * np.cos(a), -0.26 * np.sin(a), 0), (0.26 * np.cos(a), 0.26 * np.sin(a), 0)], 0.006, 3, "metal", caps=False, dens=0.6)
    S.frame()


def ruin(S, cfg):
    """A shed that has come down: three posts, a stump of wall, the roof lying over the heap; and the privy, still standing, askew."""
    r = S.rng
    S.piece("ruin")
    W, D = 2.4, 2.5
    for a, b in (((-1, -1), (1, -1)), ((1, -1), (1, 1)), ((1, 1), (-1, 1)), ((-1, 1), (-1, -1))):
        beam(S, (a[0] * W / 2, 0.05, a[1] * D / 2), (b[0] * W / 2, 0.04, b[1] * D / 2), (0.13, 0.13), tone="dark", skip="-y")
    for x, z, h, lx, lz in ((-1, -1, 2.0, 0.10, -0.05), (1, -1, 1.75, 0.22, 0.12), (-1, 1, 1.25, -0.16, 0.1)):
        beam(S, (x * W / 2, 0.05, z * D / 2), (x * W / 2 + lx, h, z * D / 2 + lz), (0.10, 0.10), tone="dark", j=0.008)
    S.frame((0, 0, -D / 2 - 0.03), (3, -90, 0))
    z, i = -W / 2, 0
    while z < W / 2 - 0.05:                                    # the back wall: some boards whole, some snapped, some gone
        b = z + 0.16 * r.uniform(0.7, 1.35)
        if r.random() > 0.2:
            snap = r.random() < 0.45
            plank(S, 0, 0.06, r.uniform(0.5, 1.2) if snap else 1.72 - abs(r.normal(0, 0.05)), z + 0.005, b - 0.005, OLD[r.integers(6)], broken=snap, **(dict(paint=GREEN, peel=0.62) if r.random() < 0.3 else {}))
        z, i = b, i + 1
    S.frame()
    # the roof slid off to the front: rafters and tar paper from the back wall down to the mud
    for x in (-0.95, -0.2, 0.62):
        beam(S, (x + r.normal(0, 0.05), 1.42, -0.95), (x + r.normal(0, 0.12), 0.05, 1.45 + r.normal(0, 0.1)), (0.06, 0.09), tone="grey", j=0.006)
    g = [[(-1.25 + 2.2 * k / 7 + 0.05 * np.sin(i * 1.3), 1.50 - 1.40 * (i / 7) ** (0.9 + 0.05 * k) - 0.16 * np.sin(np.pi * i / 7) * (0.5 + 0.5 * np.sin(k * 1.9)) + r.normal(0, 0.02), -1.05 + 2.55 * i / 7 + r.normal(0, 0.02)) for k in range(8)] for i in range(8)]
    S.grid(g, "stuff", layer="cut", names="TAR", dens=0.85, dust=0.6, decal=lambda c, rgb: felt(c))
    for i in range(9):
        x, z, a = r.uniform(-0.9, 1.3), r.uniform(0.0, 1.35), r.uniform(0, np.pi)
        L, y = r.uniform(0.5, 1.5), 0.04 + 0.03 * i
        d = A(np.cos(a), 0, np.sin(a)) * L / 2
        beam(S, A(x, y + r.uniform(0, 0.12), z) - d, A(x, y, z) + d, (0.022, r.uniform(0.09, 0.15)), tone=OLD[r.integers(6)], back=0.6, backs="-x")
    for i in range(5):
        S.box((r.uniform(0.6, 1.5), 0.05, r.uniform(-0.9, 1.1)), (0.25, 0.12, 0.12), "brick", rot=(r.normal(0, 8), r.uniform(0, 180), r.normal(0, 8)), j=0.008)

    S.piece("privy")
    n0, s0 = len(S.charts), len(S.solids)

    def heart(c, rgb):
        """A diamond cut in the door."""
        d = np.abs(c.P[..., 0] + 0.02) + 0.7 * np.abs(c.P[..., 1] - 1.52)
        return mix(mix(rgb, "WOOD_DARK", (d < 0.095) * 0.8), "NEAR_BLACK", d < 0.075)
    W, D = 1.0, 1.1
    F, top, age = cabin(S, W, D, 1.92, 2.18, dict(x=0.0, w=0.66, h=1.72, open=0, paint=GREEN, mark=heart), r, wide=0.15)
    pitched(S, F, W, D, 1.92, 2.18, 0.14, sheet_paint)
    F(0, 0, 0)
    B = turn(-2.0, 0, 4.0)                                     # the pit has caved in on one side: the whole box leans
    for ch in S.charts[n0:]:
        ch.pts, ch.nrm = ch.pts @ B.T, ch.nrm @ B.T
    S.solids[s0:] = [(B @ c, B @ R, h, name) for c, R, h, name in S.solids[s0:]]


# ================================================================ well, greenhouse, compost, trough, footings

def stead(S, cfg):
    r = S.rng
    S.piece("well")
    q = 0.56

    def ring(c, rgb):
        rgb = broken_concrete(c, rgb)
        rgb = mix(rgb, "COAL", ss(0.018, 0.004, np.abs(c.P[..., 1] - 0.44 - 0.01 * np.sin(c.u * 6))) * 0.9)
        rgb = mix(rgb, ramp(c.fine, ["GRASS_DARK", "MOSS", "GRASS_DULL"]), ss(0.50, 0.68, c.n(0.13, 201, 3) + 0.25 * ss(0.5, 0.0, c.P[..., 1])) * 0.65)
        return rgb * (1 - 0.35 * ss(0.5, 0.8, c.n((0.06, 4.0, 0.06), 202)))[..., None]
    S.lathe((0, -0.05, 0), [(q, 0), (q, 0.47), (q - 0.018, 0.485), (q - 0.004, 0.50), (q + 0.01, 0.92), (q - 0.09, 0.935)], 14, "concrete", caps=False, bump=0.012, decal=ring)
    ang = np.linspace(0, 2 * np.pi, 15)[::-1]
    S.grid([[(k * np.cos(a), y, k * np.sin(a)) for a in ang] for k, y in ((q - 0.09, 0.885), (q - 0.09, 0.15))], "concrete", dens=0.7, dirt=1.4,
           decal=lambda c, rgb: rgb * (1 - 0.85 * ss(0.05, 0.6, c.v))[..., None])
    S.quad((-0.5, 0.16, -0.5), (0.5, 0.16, -0.5), (0.5, 0.16, 0.5), (-0.5, 0.16, 0.5), "stuff", hard="", names="NEAR_BLACK COAL DITCH_WATER", dens=0.5, dust=0, gain=0.6)
    # two posts for the drum: one snapped; the drum hangs from the other and lies on the rim
    beam(S, (-0.68, -0.05, 0.02), (-0.74, 1.72, -0.03), (0.11, 0.12), tone="dark", j=0.008)
    beam(S, (0.70, -0.05, 0), (0.76, 1.02, 0.05), (0.11, 0.12), tone="dark", j=0.008)
    for i in range(3):
        S.box((0.735 + 0.03 * i - 0.02, 1.09, 0.02 + 0.03 * i), (0.03, r.uniform(0.12, 0.26), 0.035), "wood", rot=(r.normal(0, 8), 0, r.normal(0, 8)), taper=A(0.4, 0.2), tone="fresh", shade=-0.12, dirt=0.6)
    a, b = A(-0.72, 1.36, 0.0), A(0.50, 0.93, 0.16)
    S.tube([a, a + (b - a) * 0.12, a + (b - a) * 0.13, a + (b - a) * 0.88, a + (b - a) * 0.89, b + (b - a) * 0.06], [0.022, 0.022, 0.105, 0.10, 0.022, 0.022], 9, "wood", tone="grey", bump=0.004,
           capmat=("wood", dict(tone="brown")))
    d = kit.unit(b - a)
    for k in (0.42, 0.47, 0.53, 0.60):                         # what is left of the chain, wound on
        m = a + (b - a) * k
        e = kit.unit(np.cross(d, A(0, 0, 1)))
        f = np.cross(d, e)
        S.tube([m + (e * np.cos(t) + f * np.sin(t)) * 0.112 for t in np.linspace(0, 2 * np.pi, 9)[:-1]], 0.011, 3, "metal", closed=True, amount=0.85, dens=0.7)
    S.tube([A(-0.80, 1.38, 0), A(-0.98, 1.44, -0.02), A(-1.00, 1.12, -0.10), A(-1.20, 1.12, -0.11)], 0.014, 5, "metal", amount=0.8)
    # half of the plank lid, pushed aside
    S.frame((0.10, 0.93, -0.30), (-6, 14, 9))
    for i in range(3):
        S.box((0.02 * i, 0.012, -0.15 + 0.17 * i), (1.02 - 0.07 * i, 0.026, 0.155), "wood", rot=(r.normal(0, 1), r.normal(0, 2), 0), tone=("grey", "dark", "old")[i], j=0.005)
    # the bucket, on its side in the mud
    S.frame((0.92, 0.13, 0.62), (0, 35, 84))
    S.lathe((0, -0.14, 0), [(0.095, 0), (0.135, 0.27), (0.142, 0.275), (0.128, 0.27)], 9, "metal", paint=GREYP, amount=0.5, bump=0.005, capmat=("stuff", dict(names="NEAR_BLACK COAL SOOT")))
    S.frame()

    S.piece("greenhouse")
    W, L = 2.3, 4.2
    for x in (-1, 1):
        beam(S, (x * W / 2, 0.08, -L / 2), (x * W / 2 + r.normal(0, 0.06), 0.06, L / 2), (0.05, 0.19), tone="dark", paint=("WHITEWASH_DARK", "SILICATE_DARK"), peel=0.75, j=0.01)
    beam(S, (-W / 2, 0.08, -L / 2), (W / 2, 0.07, -L / 2), (0.05, 0.18), tone="dark")
    white = dict(paint=("WHITEWASH_DARK", "SILICATE_DARK"), peel=0.66, tone="grey", dens=0.8)
    tops = []
    for i, z in enumerate(np.linspace(-L / 2, L / 2, 5)):       # hoops of laths: upright at one end, flat at the other
        fall = (0.0, 0.12, 0.45, 0.85, 1.0)[i]
        ridge = A(0.25 * fall + r.normal(0, 0.05), 1.75 - 1.45 * fall, z + 0.75 * fall)
        tops.append(ridge)
        for s in (-1, 1):
            if (i, s) == (3, -1):
                continue
            knee = A(s * W / 2 * (1 - 0.12 * fall) + 0.3 * fall, 1.12 * (1 - 0.86 * fall) + 0.04, z + 0.4 * fall)
            beam(S, (s * W / 2, 0.05, z), knee, (0.035, 0.05), **white)
            beam(S, knee, ridge, (0.035, 0.05), **white)
    beam(S, tops[0], tops[2], (0.04, 0.05), **white)
    beam(S, tops[2] + A(0.1, -0.05, 0), tops[4] + A(0.2, 0, 0.1), (0.04, 0.05), **white)

    def film(c, rgb):
        """Torn sheeting: grey-green, stiff, full of holes, in strips toward the bottom."""
        fold = c.n((0.05, 0.6, 0.05), 211, 2)
        rgb = ramp(0.25 + 0.75 * (fold - 0.25) + 0.25 * (c.fine - 0.5), "FLOOR_DARK GLASS_DIRTY ETERNIT_DARK TILE_GREEN_GREY".split())
        rgb = mix(rgb, "MUD", ss(0.42, 0.75, c.n(0.2, 212, 3)) * 0.7)
        tear = c.n((0.10, 0.9, 0.10), 213, 3) + 0.35 * c.v / c.h
        return rgb, ((tear < 0.72) & (c.n(0.07, 214) < 0.80)).astype(float)
    for s, z0, z1, k1 in ((-1, -2.1, -0.3, 1.0), (1, -2.05, -1.0, 0.75), (1, 0.1, 1.9, 0.3)):
        g = [[(s * (W / 2 + 0.03) * min(1, 0.05 + i / 2.2) + r.normal(0, 0.02) + 0.05 * np.sin(k * 1.4 + i), (1.78 - 0.66 * i / 2.2 if i < 2.2 else 1.1 * (5 - i) / 2.8) * k1 + 0.05 - 0.10 * np.sin(np.pi * k / 6) * (i < 3), z0 + (z1 - z0) * k / 6) for k in range(7)] for i in range(6)]
        S.grid(g, "stuff", layer="cut", names="TILE_GREEN_GREY", dens=0.7, decal=film)
    S.piece("compost")
    for (a, b), n in ((((-0.7, -0.6), (-0.7, 0.6)), 4), (((-0.7, -0.6), (0.7, -0.6)), 4), (((0.7, -0.6), (0.7, 0.55)), 3)):
        for i in range(n):
            if r.random() < 0.12:
                continue
            j = lambda: r.normal(0, 0.03)
            beam(S, (a[0] + j(), 0.10 + 0.19 * i, a[1] + j()), (b[0] + j(), 0.10 + 0.19 * i + j(), b[1] + j()), (0.022, 0.15), tone=OLD[r.integers(6)], back=0.6, backs="-x")
    for x, z in ((-0.72, -0.62), (0.72, -0.62), (-0.74, 0.62), (0.73, 0.58)):
        beam(S, (x, -0.02, z), (x + r.normal(0, 0.05), r.uniform(0.7, 0.98), z + r.normal(0, 0.05)), (0.06, 0.06), tone="dark")
    g = [[(-0.66 + 1.32 * k / 6, max(0.0, 0.62 * np.sin(np.pi * (k + 0.7) / 7.4) ** 0.6 * (1 - 0.9 * max(0, (i - 3) / 4) ** 1.3)) + r.normal(0, 0.03), -0.55 + 1.55 * i / 7) for k in range(7)] for i in range(8)]

    def rot(c, rgb):
        rgb = ramp(0.42 + 0.9 * (c.n(0.10, 221, 3) - 0.5) + 0.4 * (c.fine - 0.5), "COAL GUARD_BOOTS MUD WOOD_DARK ROBINIA_BARK".split())
        ln = [[(u, v), (u + 0.10 * np.cos(a), v + 0.10 * np.sin(a))] for u, v, a in zip(c.r.uniform(0, c.w, 110), c.r.uniform(0, c.h, 110), c.r.uniform(0, 3.1, 110))]
        return mix(rgb, ramp(c.fine, ["WOOL_DARK", "WOOD", "RUST"]), c.strokes(ln, 0.014) * 0.85)
    S.grid(g, "stuff", names="MUD", decal=rot, dust=0)

    n0, s0 = len(S.charts), len(S.parts)
    k0 = len(S.solids)
    ps.bathtub(S, {"bathtub": dict(at=[0, 0], ry=0, tip=0, size=[1.5, 0.7, 0.44])})
    B = turn(1.5, 0, 2.5)
    for p in S.parts[s0:]:
        p["piece"] = "trough"
    for ch in S.charts[n0:]:
        ch.pts, ch.nrm = ch.pts @ B.T + A(0, 0.15, 0), ch.nrm @ B.T
    S.solids[k0:] = [(B @ c + A(0, 0.15, 0), B @ R, h, "trough") for c, R, h, _ in S.solids[k0:]]
    S.piece("trough")
    S.quad((-0.62, 0.42, -0.27), (0.62, 0.42, -0.27), (0.62, 0.42, 0.27), (-0.62, 0.42, 0.27), "stuff", hard="", names="COAL DITCH_WATER GUARD_BOOTS DITCH_WATER FLOOR_DARK", dust=0, dens=0.7,
           decal=lambda c, rgb: mix(rgb, ramp(c.fine, ["WOOL_DARK", "RUST", "WOOD_DARK"]), (c.n(0.06, 231, 2) > 0.70) * 0.9))
    for x, z in ((-0.5, 0.15), (-0.46, -0.14), (0.48, 0.16), (0.5, -0.12)):
        S.box((x, 0.06, z), (0.25, 0.12, 0.12), "brick", rot=(0, r.normal(0, 14), 0), j=0.008, skip="-y")

    for i in range(2):                                         # footings for a mast that was never put up: nearly flush with the mud
        S.piece("block%d" % i)

        def bolts(c, rgb):
            for u in (0.13, c.w - 0.14):
                for v in (0.14, c.h - 0.13):
                    rgb = mix(rgb, "RUST", ss(0.085, 0.02, np.hypot(c.u - u, c.v - v) + 0.05 * (c.n(0.05, 241) - 0.5)) * 0.75)
                    rgb = mix(rgb, "COAL", c.disc(u, v, 0.018))
            return mix(rgb, "MUD", ss(0.07, 0.0, c.edge + 0.12 * (c.n(0.09, 242, 3) - 0.35)) * 0.8)
        S.box((0, 0.01, 0), (0.62, 0.17, 0.60), "concrete", rot=(r.normal(0, 1), 0, r.normal(0, 1)), j=0.022, skip="-y", decal=bolts, dens=1.2, gain=1.12, dirt=0.5, damp=0.5)
        for x, z in ((-0.18, -0.17), (0.18, 0.17)) if i else ((-0.18, 0.16),):
            S.tube([(x, 0.08, z), (x + r.normal(0, 0.015), 0.17, z)], 0.011, 5, "metal", amount=0.9)


# ================================================================ boards, poles, weeds, trees

def green(S, cfg):
    r = S.rng
    for i in range(6):                                         # rotten boards laid on edge: plots and beds; x = -0.5..0.5, stretched
        S.piece("edge%d" % i)
        L = 2.2
        parts = ((-0.5, 0.5),) if i % 3 else ((-0.5, r.uniform(-0.08, 0.02)), (r.uniform(0.08, 0.15), 0.5))
        for a, b in parts:
            y0, y1 = r.uniform(0.02, 0.07), r.uniform(-0.01, 0.07)
            S.box(((a + b) / 2 * L, (y0 + y1) / 2 + 0.01, r.normal(0, 0.012)), ((b - a) * L, 0.17, 0.032), "wood", rot=(r.normal(0, 8), 0, np.degrees((y1 - y0) / ((b - a) * L))), j=0.012, skip="-y",
                  tone=("dark", "grey", "dark", "brown", "old", "dark")[i], shade=-0.04, damp=0.75, dens=0.9)
        if i % 2 == 0:
            S.box((-0.5 * L, 0.08, 0.02), (0.05, 0.28, 0.05), "wood", rot=(r.normal(0, 7), r.uniform(0, 40), r.normal(0, 7)), j=0.006, skip="-y", tone="dark")
    for i, kind in enumerate(("umbel", "umbel", "umbel", "umbel", "dock", "dock", "dock", "grass", "grass", "grass", "grass", "grass")):
        S.piece("weed%d" % i)
        h = {"umbel": 1.05, "dock": 0.78, "grass": 0.46}[kind] * r.uniform(0.85, 1.15)
        w = {"umbel": 0.55, "dock": 0.42, "grass": 0.60}[kind]
        for a in ((0, 82) if kind != "dock" else (0,)):
            d = A(np.cos(np.radians(a)), 0, np.sin(np.radians(a))) * w / 2
            t = A(r.normal(0, 0.05), 0, r.normal(0, 0.05))
            p = A(0, -0.02, 0)
            S.quad(p - d + t + A(0, h, 0), p + d + t + A(0, h, 0), p + d, p - d, "stuff", hard="", layer="cut", names="STRAW", dens=0.95, dust=0, dirt=0.5, damp=0.6, decal=ps.stalks(kind))

    def vine(c, rgb):
        """Last year's beans: dry brown strings and curled leaves."""
        r2 = np.random.default_rng(c.seed)
        lines = [[(c.w * (0.5 + 0.34 * np.sin(v * 9 + p) * (1 - 0.4 * v)), c.h * (1 - v)) for v in np.linspace(0, r2.uniform(0.6, 1.0), 14)] for p in r2.uniform(0, 6, 3)]
        m = c.strokes(lines, 0.013)
        for ln in lines:
            for u, v in ln[2:]:
                if r2.random() < 0.6:
                    m = np.maximum(m, c.poly([(u, v), (u + r2.normal(0, 0.05), v + 0.05), (u + r2.normal(0, 0.03), v + 0.10)]))
        return ramp(0.45 + 0.7 * (c.n(0.07, 251, 2) - 0.5) + 0.3 * (c.fine - 0.5), "MUD WOOD_DARK RUST WOOD WOOL_DARK STRAW".split()), m
    for i in range(2):                                         # bean poles: pairs crossed under a ridge pole, some fallen
        S.piece("beans%d" % i)
        n, L = 4 + i, 2.6
        for k in range(n):
            x = -L / 2 + L * k / (n - 1)
            for s in (-1, 1):
                if (k * 2 + (s > 0)) in ((3, 6), (2, 5, 8))[i]:  # these lie in the mud
                    if s > 0:
                        S.tube([(x, 0.03, 0.5), (x + 0.8, 0.04, 0.9), (x + 1.5, 0.02, 1.15)], [0.016, 0.015, 0.010], 4, "wood", tone="dark", caps=False, dens=0.6)
                    continue
                top = A(x + r.normal(0, 0.12), r.uniform(1.75, 2.1), -s * 0.10 + r.normal(0, 0.04))
                foot = A(x + r.normal(0, 0.05), -0.03, s * 0.42)
                S.tube([foot, (foot + top) / 2 + A(r.normal(0, 0.03), 0, r.normal(0, 0.03)), top], [0.017, 0.015, 0.010], 4, "wood", tone=("dark", "grey", "brown")[r.integers(3)], caps=False, dens=0.6)
                if r.random() < 0.65:
                    q = A(0.17, 0, 0.0)
                    S.quad(top * 0.9 + foot * 0.1 - q, top * 0.9 + foot * 0.1 + q, foot + q, foot - q, "stuff", hard="", layer="cut", names="STRAW", dens=0.7, dust=0, dirt=0.5, decal=vine)
        S.tube([(-L / 2 - 0.2, 1.62, 0.0), (0, 1.55, 0.02), (L / 2 + 0.15, 1.66 - 0.5 * i, 0.03)], 0.014, 4, "wood", tone="grey", caps=False, dens=0.6)


def trees(S, cfg):
    for name, seed, h, q in (("treea", 911, 1.05, 0.19), ("treeb", 937, 0.70, 0.16)):
        n0 = len(S.parts)
        k0 = len(S.solids)
        ps.tree(S, {"seed": seed, "tree": dict(at=[0, 0], h=h, r=q)})
        for p in S.parts[n0:]:
            p["piece"] = name
        S.solids[k0:] = [s[:3] + (name,) for s in S.solids[k0:]]


SETS = {"mesh": mesh, "gate": gate, "tinshed": tinshed, "ruin": ruin, "stead": stead, "green": green, "trees": trees}
