"""The pieces the farm's real buildings (#856) are put together from: simple shapes with a paint recipe each, in the sample's materials (pgr_shapes.py).
Every piece stands round its own origin; pgr_farm_shells.py puts copies of them into the buildings, turned, bent and shaded one by one, from data/pgr/buildings.json.
Several versions of everything, none of them straight. A piece named "<name>_<number>" is one version of <name>.
"""
import numpy as np
import cellar_props_kit as kit
from cellar_props_kit import A, PAL, mix, ramp, ss
import pgr_shapes as sample
from pgr_shapes import CUT, GREEN, aged

RAW = dict(damp=0)                       # hangs in the air: no dirt climbing from its own origin
STEEL = ("LEAD_GREY", "CINDER")
kit.RUSTS = "GUARD_BOOTS SOOT RUST RUST RUST_BRIGHT"       # brown old rust: in the dark the kit's redder one reads as fresh paint


# ================================================================ paint

def under(c, tint=0.0, **_):
    """A wave-cement sheet from below: grey, tide marks of old leaks, dust and cobweb in the troughs, black at the laps."""
    wave = 0.188
    crest = 0.5 - 0.5 * np.cos(2 * np.pi * c.P[..., 0] / wave)
    t = 0.52 + tint + 0.28 * crest + 0.42 * (c.n(0.5, 41, 3, True) - 0.5) + 0.12 * (c.fine - 0.5)
    rgb = ramp(t, "COAL SOOT CINDER ETERNIT_DARK ETERNIT ETERNIT_LIGHT".split())
    leak = c.n((0.25, 0.4, 0.4), 42, 3, True)
    rgb = mix(rgb, "FELT_BLACK", (leak > 0.62) * 0.45)
    rgb = mix(rgb, "WHITEWASH_DARK", np.exp(-((leak - 0.62) / 0.018) ** 2) * 0.55)
    rgb = mix(rgb, "COAL", (ss(0.10, 0.0, c.v) + ss(0.12, 0.0, c.h - c.v)) * 0.4)
    if c.seed % 2:
        u0 = c.w * (0.2 + 0.6 * ((c.seed // 7) % 10) / 10)
        rgb = mix(rgb, "COAL", c.strokes([[(u0 + 0.05 * np.sin(i * 2.3 + c.seed), c.h * i / 8) for i in range(9)]], 0.010) * 0.9)
    return rgb


def under_cut(c, broken=0, **o):
    rgb = under(c, **o)
    a = np.ones(c.u.shape)
    if broken:
        s = c.u if broken > 0 else c.w - c.u
        a = ((c.h - c.v) + 0.75 * s > 0.75 + 0.35 * (c.n(0.16, 48, 3, True) - 0.5)).astype(float)
    return rgb, a


def shard(c, **_):
    """A piece of a sheet that came down: any outline but straight."""
    rgb = under(c, tint=0.05)
    r, k = np.random.default_rng(c.seed), 9
    pts = [(c.w * (0.5 + 0.55 * q * np.cos(an)), c.h * (0.5 + 0.55 * q * np.sin(an))) for q, an in ((r.uniform(0.55, 1.15), 2 * np.pi * (i + r.uniform(-0.3, 0.3)) / k) for i in range(k))]
    a = c.poly(pts)
    return mix(rgb, "ETERNIT_LIGHT", a * (kit.blur(a, 2) < 0.8) * 0.8), a


def chain(c, **_):
    """A tether chain seen flat: links, every other one edge-on."""
    p = 0.052
    q = np.mod(c.v / p, 2.0)
    x = np.abs(c.u - c.w / 2)
    oval = np.hypot(x / (c.w * 0.44), (np.mod(q, 1.0) - 0.5) / 0.60)
    a = np.where(q < 1.0, (oval < 1.0) & (oval > 0.50), x < c.w * 0.14)
    return mix(kit.rust(c, 0.05), "LEAD_GREY", (c.fine > 0.7) * 0.5), a.astype(float)


def hay(c, **_):
    """The bed of a trough: rotten hay, mouse nests, dust."""
    s1, s2 = c.n((0.12, 0.05, 0.018), 81, 2, True), c.n((0.018, 0.05, 0.12), 82, 2, True)
    t = 0.24 + 0.7 * (np.maximum(s1, s2) - 0.45) + 0.4 * (c.n(0.35, 83, 2, True) - 0.5) + 0.18 * (c.fine - 0.5)
    return ramp(t, "NEAR_BLACK COAL MUD WOOD_DARK DIRT WOOL_DARK STRAW".split())


def debris(c, **_):
    """A roof and a loft lying on the floor: cement dust, broken sheets, splinters, silicate brick, moss on what gets rain."""
    big, mid, small = c.n(0.9, 85, 3), c.n(0.28, 86, 3), c.n(0.07, 87, 2)
    rgb = ramp(0.40 + 0.6 * (mid - 0.5) + 0.5 * (small - 0.5) + 0.25 * (c.fine - 0.5), "COAL MUD SOOT CINDER CONCRETE_DARK SILICATE_DARK".split())
    q = c.P / A(0.31, 0.5, 0.26)
    i = np.floor(q + 0.6 * (c.n(0.5, 88)[..., None] - 0.5))
    rnd = kit._hash(i[..., 0], i[..., 1], i[..., 2], 5)
    chunk = (rnd > 0.60) & (c.n(0.16, 89, 2) > 0.36)
    tone = np.where((rnd > 0.86)[..., None], ramp(0.5 + 0.5 * (small - 0.5) + 0.2 * (c.fine - 0.5), "MUD WOOD_DARK DIRT".split()), ramp(0.35 + 0.8 * (rnd - 0.6) + 0.5 * (small - 0.5) + 0.2 * (c.fine - 0.5), "SOOT ETERNIT_DARK SILICATE_DARK SILICATE SILICATE_LIGHT".split()))
    rgb = np.where(chunk[..., None], tone, rgb)
    rgb = mix(rgb, "COAL", (~chunk & np.roll(chunk, 2, 0)) * 0.8)
    rgb = mix(rgb, ramp(c.fine, ["GRASS_DARK", "MOSS"]), ss(0.62, 0.72, big * 0.6 + small * 0.5) * 0.6)
    return mix(rgb, "STRAW", (c.n((0.14, 0.14, 0.016), 90, 1) > 0.80) * 0.6)


def core(c, **_):
    """The inside of a broken brick wall: courses with torn ends, mortar, moss on top."""
    v = np.mod(c.P[..., 1] if abs(c.N[0, 0, 1]) < 0.5 else c.v, 0.10) / 0.10
    t = 0.48 + 0.7 * (c.n(0.12, 91, 2) - 0.5) + 0.25 * (c.fine - 0.5)
    rgb = ramp(t, "SOOT CINDER CONCRETE_DARK SILICATE_DARK SILICATE".split())
    rgb = mix(rgb, "MORTAR_DARK", (v < 0.16) * 0.8)
    return mix(rgb, ramp(c.fine, ["GRASS_DARK", "MOSS"]), ss(0.50, 0.62, c.n(0.18, 92, 3) + 0.16 * ss(0.3, 0.9, c.N[..., 1])) * 0.65)


def hub(c, **_):
    """The dished steel disc in a tractor wheel."""
    rgb = kit.metal(c, paint=("BRICK_DARK", "BRICK_SOOT"), amount=0.55)
    if c.ch.disc:
        r = c.ch.disc["r"]
        d = np.hypot(c.u - r, c.v - r) / r
        for i in range(6):
            a = 2 * np.pi * i / 6
            rgb = mix(rgb, "COAL", c.disc(r * (1 + 0.62 * np.cos(a)), r * (1 + 0.62 * np.sin(a)), r * 0.085) * 0.9)
        rgb = mix(rgb, "NEAR_BLACK", (d < 0.17) * 0.7)
        rgb = mix(rgb, "TAR", (np.abs(d - 0.42) < 0.03) * 0.6)
    return rgb


def tractor_tread(c, **_):
    """A tractor tyre that has stood dry for years (#1050; across = u, round = v): grey-brown cracked rubber, slanted lugs, clay packed between them."""
    x, v = c.u / c.w - 0.5, c.v
    s = np.abs(x)
    ph = np.mod(v / 0.20 + 1.15 * s + 0.5 * (x > 0), 1.0) + 0.05 * (c.n(0.05, 151, 2) - 0.5)     # two rows of lugs, set against each other
    lug = (ph < 0.46) & (s < 0.40)
    mid = c.n(0.16, 152, 3)
    rubber = ramp(0.50 + 0.75 * (mid - 0.5) + 0.30 * (c.fine - 0.5), "TAR FELT_GREY CINDER MORTAR_DARK CONCRETE_DARK".split())
    rubber = mix(rubber, "MORTAR_GREY", (lug & (ph < 0.09)) * 0.6)                                 # the worn front edge of a lug
    crack = (np.abs(c.n((0.05, 0.10, 0.10), 153, 2) - 0.5) < 0.018) & (mid > 0.40)
    rubber = mix(rubber, "COAL", crack * 0.8)
    clay = ramp(0.55 + 0.9 * (c.n(0.07, 154, 3) - 0.5) + 0.3 * (c.fine - 0.5), "MUD WOOD_DARK DIRT DIRT GUARD_FUR".split())
    packed = ~lug & (s < 0.40) & (c.n(0.22, 155, 2) > 0.36)
    rgb = np.where(packed[..., None], clay, rubber)
    rgb = mix(rgb, "COAL", ((ph >= 0.46) & (ph < 0.53) & (s < 0.40)) * 0.8)                        # the shadow under a lug
    splash = c.n(0.10, 156, 3) + 0.25 * ss(0.36, 0.48, s)
    return mix(rgb, "DIRT", (splash > 0.70) * 0.6)


def rusty_rim(c, **_):
    """The rim that tyre sits on (#1050): the red paint nearly gone, brown rust, a pale ring where the tyre rubbed, holes and nuts."""
    t = 0.52 + 0.8 * (c.n(0.14, 161, 3) - 0.5) + 0.35 * (c.fine - 0.5)
    rgb = ramp(t, "SOOT RUST RUST RUST_BRIGHT BRICK_DULL".split())
    rgb = mix(rgb, "BRICK_DARK", (c.n(0.20, 162, 3) > 0.62) * 0.8)
    if c.ch.disc:
        r = c.ch.disc["r"]
        d = np.hypot(c.u - r, c.v - r) / r
        for i in range(6):
            a = 2 * np.pi * i / 6 + 0.2
            x, y = r * (1 + 0.62 * np.cos(a)), r * (1 + 0.62 * np.sin(a))
            rgb = mix(rgb, "MORTAR_GREY", c.disc(x, y, r * 0.115) * 0.5)
            rgb = mix(rgb, "COAL", c.disc(x, y, r * 0.085) * 0.9)
        rgb = mix(rgb, "NEAR_BLACK", (d < 0.17) * 0.7)
        rgb = mix(rgb, "MORTAR_GREY", (np.abs(d - 0.21) < 0.025) * 0.5)
        rgb = mix(rgb, "SOOT", (np.abs(d - 0.42) < 0.03) * 0.6)
    return rgb


def steel(c, paint=("PAINT_GREEN_FADED", "OIL_GREEN_DARK"), amount=0.45, seams=0.0, **_):
    """Painted sheet steel left outside: the paint goes in big patches, first at the foot, the seams and the edges, and every patch runs."""
    light, dark = paint
    y = c.P[..., 1] - c.P[..., 1].min()
    big, mid, fine = c.n(0.75, 141, 2), c.n(0.22, 142, 2), c.n(0.05, 143, 2)
    skin = ramp(0.55 + 0.6 * (big - 0.5) + 0.3 * (mid - 0.5) + 0.14 * (c.fine - 0.5) + 0.04 * c.photo("rusty_metal_sheet", 1.3), [dark, light, light, "TILE_GREEN_GREY" if light == "PAINT_GREEN_FADED" else light])
    d = c.edge if not seams else np.minimum(c.edge, np.abs(np.mod(c.u + seams / 2, seams) - seams / 2))
    lost = 0.52 * big + 0.36 * mid + 0.12 * fine + 0.30 * ss(0.55, 0.0, y) + 0.20 * ss(0.10, 0.0, d) + 0.05 * (c.fine - 0.5)
    lim = 0.92 - amount * 0.8
    bare = lost > lim
    rot = kit.rust(c, 0.10 * (mid - 0.5) - 0.10 * (lost > lim + 0.12))
    if abs(c.N[0, 0, 1]) < 0.5:                                                # brown runs under every bare patch
        run, keep = np.zeros_like(y), np.exp(-1.0 / (0.22 * c.dens * kit.SS)) * (0.93 + 0.07 * c.n((0.03, 9.0, 0.03), 144))
        for k in range(1, y.shape[0]):
            run[k] = np.maximum(run[k - 1], bare[k - 1]) * keep[k]
        skin = mix(skin, "RUST", run * (0.35 + 0.5 * c.n((0.03, 1.5, 0.03), 145)))
    rgb = mix(skin, rot, bare)
    rgb = mix(rgb, "SOOT", (bare & ~np.roll(bare, 2, 0)) * 0.6)
    return mix(rgb, "WHITEWASH_DARK", c.strokes([[(x, v), (x + q, v + 0.02)] for x, v, q in np.random.default_rng(c.seed).uniform((0, 0.4, 0.1), (c.w, max(c.h - 0.4, 0.5), 0.6), (7, 3))], 0.006) * 0.35)


def oily(names="TAR"):
    def f(c, rgb):
        q = c.n((0.10, 0.45, 0.10), 95, 3, True)
        rgb = mix(rgb, "NEAR_BLACK", ss(0.52, 0.70, q) * 0.65)
        return mix(rgb, names, ss(0.6, 0.8, c.n(0.06, 96, 2, True)) * 0.5)
    return f


def paper_board(c, **_):
    """Hardboard over the bench with the painted shadows of tools that are gone."""
    rgb = ramp(0.45 + 0.4 * (c.n(0.4, 97) - 0.5) + 0.15 * (c.fine - 0.5) + 0.05 * c.photo("old_planks_02", 1.0), "MUD WOOD_DARK WOOD VARNISH DIRT".split())
    for k, (u, v, kind) in enumerate(((0.10, 0.2, 0), (0.24, 0.15, 1), (0.38, 0.18, 1), (0.52, 0.2, 2), (0.70, 0.14, 0), (0.86, 0.2, 1))):
        x, y = u * c.w, v * c.h
        L = 0.55 * c.h
        m = c.strokes([[(x, y), (x + 0.02 * (k % 3 - 1), y + L)]], 0.035 if kind else 0.05)
        m = np.maximum(m, c.disc(x, y, 0.055) if kind == 1 else c.rect(x - 0.10, y - 0.035, x + 0.10, y + 0.035) if kind == 2 else 0 * m)
        rgb = mix(rgb, "COAL", m * (c.n(0.05, 98, 2) < 0.62) * 0.75)
        rgb = mix(rgb, "LEAD_GREY", c.disc(x, y - 0.015, 0.008))
    return rgb


kit.MATS.update(under=under, under_cut=sample._see_through(under_cut), shard=sample._see_through(shard), chain=sample._see_through(chain), hay=hay, debris=debris, core=core, hub=hub, tractor_tread=tractor_tread, rusty_rim=rusty_rim, steel=steel, board=paper_board)


# Pieces that hang, or lie below their own origin: for the kit y < 0 is under the floor and pitch dark, so their corners are looked at from high up.
AIR = "top topbad low lowbad ridge beam stump gable glass tin hole rail chain pin switch pit slider win hoistrail hoist keys note ceiling edge torn wheel".split()
_floor_shade = kit.Ctx._shade


def _shade(self, solids):
    if self.ch.part["piece"].rsplit("_", 1)[0] not in AIR:
        return _floor_shade(self, solids)
    P, up = self.P, A(0, 50, 0)
    self.P = P + up
    try:
        return _floor_shade(self, (solids[0] + up,) + tuple(solids[1:]))
    finally:
        self.P = P


kit.Ctx._shade = _shade


def piece(S, name):
    """A new piece; the box far below only keeps the kit's list of shadows from being empty."""
    S.frame()
    S.piece(name)
    S.solids.append((A(0, -9, 0), np.eye(3), A(.1, .1, .1), name))


# ================================================================ the roof

def roofs(S, _):
    r = S.rng
    W, L, wave, amp = 1.128, 1.75, 0.188, 0.027

    def wavy(seg, y0, bend, flip=False, length=L):
        rows = []
        for v in (0.0, 0.5, 1.0):
            line = []
            for k in range(seg + 1):
                a = W * k / seg
                line.append(((a if not flip else W - a), y0 + amp * np.cos(2 * np.pi * a / wave) + bend * np.sin(np.pi * v) * (0.4 + 0.6 * a / W), (v - 1.0) * length))
            rows.append(line)
        return rows
    # origin: the left end of the eave edge; up the slope is -z
    for i in range(6):
        piece(S, "top_%d" % i)
        S.grid(wavy(12, 0.0, r.normal(0, 0.008)), "sheet", tint=r.normal(0, 0.06), broken=0, eave=True, wave=wave, x0=0.0, dens=0.62, dust=0, dirt=0.5, damp=0, **CUT)
    for i in range(2):
        piece(S, "topbad_%d" % i)
        S.grid(wavy(12, 0.0, 0.01), "sheet", tint=r.normal(0, 0.05), broken=1 if i else -1, eave=True, wave=wave, x0=0.0, dens=0.62, dust=0, dirt=0.5, damp=0, **CUT)
    for i in range(9):
        piece(S, "low_%d" % i)
        S.grid(wavy(12, -0.008, r.normal(0, 0.008), True), "under", tint=r.normal(0, 0.06), dens=1.0, dust=0, dirt=0.6, damp=0, layer="cut")
    for i in range(2):
        piece(S, "lowbad_%d" % i)
        S.grid(wavy(12, -0.008, 0.01, True), "under_cut", broken=-1 if i else 1, dens=1.0, dust=0, dirt=0.6, damp=0, **CUT)
    for i in range(3):                                                         # ridge caps, 1.13 m
        piece(S, "ridge_%d" % i)
        S.grid([[(x + (0.02 if j else 0), 0.045 - 0.055 * abs(j - 1) ** 1.4 * 1.6 + r.normal(0, 0.004), 0.17 * (j - 1)) for x in (0.0, 0.57, 1.17)] for j in range(3)], "sheet", tint=0.02, wave=9.0, x0=0.0, eave=False,
               dens=0.45, dust=0, damp=0, dirt=0.5, **CUT)
    for i in range(6):                                                         # what lies on the floor
        piece(S, "shard_%d" % i)
        w, l = r.uniform(0.45, 1.0), r.uniform(0.4, 0.95)
        S.grid([[(w * (k / 6 - 0.5), 0.02 + 0.022 * np.cos(np.pi * k) * (1 if k % 2 else -1) + 0.01 * v, l * (v / 2 - 0.5)) for k in range(7)] for v in range(3)], "shard", dens=0.9, damp=0, dust=0.6, **CUT)


# ================================================================ timber: beams, posts, gables, gates, doors, windows

def timber(S, _):
    r = S.rng
    for i in range(7):                                                         # 4.6 m, along x
        piece(S, "beam_%d" % i)
        S.box((0, 0, 0), (4.6, 0.14, 0.075), "wood", j=0.012, tone=("rot", "old", "old")[i % 3], dens=0.52, dirt=0.6, dust=0.8, **RAW)
    for i in range(3):
        piece(S, "stump_%d" % i)                                               # one that broke
        S.box((0, 0, 0), (1.7 + 0.4 * i, 0.14, 0.075), "wood", j=0.02, tone="rot", dens=0.5, taper=None, **RAW)
        S.box(((1.7 + 0.4 * i) / 2 + 0.10, -0.02, 0.01), (0.24, 0.05, 0.03), "wood", rot=(0, 0, r.normal(0, 14)), j=0.012, tone="newer", dens=0.7, skip="-x", **RAW)
    for i in range(4):                                                         # posts stand on a brick of concrete
        piece(S, "post_%d" % i)
        S.box((0, 1.77, 0), (0.15, 3.38, 0.15), "wood", rot=(r.normal(0, 0.4), r.normal(0, 3), r.normal(0, 0.5)), j=0.008, tone=("old", "rot")[i % 2], dens=0.62, skip="-y+y", decal=aged())
        S.box((0, 0.06, 0), (0.30, 0.18, 0.30), "concrete", rot=(0, r.normal(0, 5), 0), j=0.018, skip="-y", dens=0.6)
    for i in range(2):                                                         # boarded gable 12 m wide, 1.2 m high at the ridge; seen from +z
        piece(S, "gable_%d" % i)
        for s in (-1, 1):
            a, b, m, o = (-6.0, 0.0, 0), (0.0, 1.17, 0), (0.0, 0.0, 0), (6.0, 0.0, 0)
            if s < 0:
                S.quad((-6.0, 0.03, 0), b, m, a, "boards", tones=("old", "old", "rot"), rails=(0.2,), dens=0.5, **RAW)
            else:
                S.quad(b, (6.0, 0.03, 0), o, m, "boards", tones=("old", "rot"), rails=(0.2,), dens=0.5, **RAW)

    def leaf(w, h, gone=(), **k):
        """A plank leaf hung at x = 0, reaching to x = w, bottom at y 0.04; both faces."""
        x, n = 0.0, 0
        while x < w - 0.03:
            b = min(x + 0.15 * r.uniform(0.7, 1.35), w)
            if w - b < 0.06:
                b = w
            lo, hi = 0.04 + abs(r.normal(0, 0.02)) + (r.uniform(0.1, 0.5) if r.random() < 0.25 else 0), h - abs(r.normal(0, 0.015))
            if n not in gone:
                S.box(((x + b) / 2, (lo + hi) / 2, r.normal(0, 0.003)), (b - x - 0.006, hi - lo, 0.028), "wood", rot=(0, 0, r.normal(0, 0.3)), j=0.004, tone="old", paint=GREEN, peel=r.uniform(0.5, 0.75),
                      backs="-z-x+x-y+y", back=0.6, dens=0.72, decal=aged(), **k)
            x, n = b, n + 1
        for y, t in ((0.42, 0.5), (h - 0.38, -0.4)):
            S.box((w / 2, y, 0.030), (w - 0.04, 0.13, 0.030), "wood", rot=(0, 0, t + r.normal(0, 0.6)), j=0.005, tone="old", skip="-z", dens=0.7, decal=aged())
        H = h - 0.85
        S.box((w / 2, h / 2 + 0.02, 0.030), (np.hypot(w - 0.16, H), 0.11, 0.026), "wood", rot=(0, 0, np.degrees(np.arctan2(H, w - 0.16))), j=0.005, tone="old", skip="-z-x+x", dens=0.7, decal=aged())
        for y in (0.42, h - 0.38):
            S.box((0.22, y, 0.050), (0.50, 0.05, 0.010), "metal", skip="-z", dens=0.9)
    piece(S, "leaf_0")
    leaf(1.19, 2.46)
    piece(S, "leaf_1")
    leaf(1.19, 2.46, gone=(3,))
    piece(S, "leaf_2")
    leaf(1.19, 2.40, gone=(5, 6))
    piece(S, "door_0")
    leaf(0.96, 2.0)
    S.tube([(0.86, 0.98, 0.03), (0.86, 1.0, 0.08), (0.86, 1.14, 0.08), (0.86, 1.16, 0.03)], 0.011, 4, "metal", caps=False, dens=1.0)

    # ---- windows 1.10 x 0.62 (origin: the middle of the sill, outer face at z 0); versions more and more broken
    def frame(bad, tilt=0.0):
        x0, x1, y0, y1, z, b = -0.55, 0.55, 0.0, 0.62, -0.17, 0.055
        k = dict(tone="old", paint=GREEN, peel=0.66, dens=0.8, **RAW)
        S.box((0, y0 + b / 2, z), (1.10, b, 0.06), "wood", j=0.004, skip="-x+x-y", backs="-z", **k)
        S.box((0, y1 - b / 2, z), (1.10, b, 0.06), "wood", j=0.004, skip="-x+x+y", backs="-z", **k)
        for i in range(4):
            S.box((x0 + b / 2 + (1.10 - b) * i / 3, 0.31, z + 0.002), (b if i in (0, 3) else 0.036, 0.62 - 2 * b, 0.055), "wood", rot=(0, 0, r.normal(0, 0.8) + tilt * (i == 1)), skip="-y+y", backs="-z", **k)
        S.box((0, 0.31 + r.normal(0, 0.008), z - 0.004), (1.10 - 2 * b, 0.034, 0.045), "wood", rot=(0, 0, r.normal(0, 0.8)), skip="-x+x", backs="-z", **k)
        w, h = (1.10 - 2 * b) / 3, (0.62 - 2 * b) / 2
        for i in range(6):
            if i in bad[1]:
                continue
            a, q = x0 + b + w * (i % 3), y0 + b + h * (i // 3)
            S.quad((a, q + h, z - 0.01), (a + w, q + h, z - 0.01), (a + w, q, z - 0.01), (a, q, z - 0.01), "pane", broken=i in bad[0], dirt=0.3, dust=0, damp=0, dens=0.9, **CUT)
    for i, bad in enumerate((((4,), ()), ((0, 2, 3), ()), ((1, 5), (0, 3)), ((2, 4), (0, 1, 5)))):
        piece(S, "glass_%d" % i)
        frame(bad, 0 if i < 3 else 9)
    for i in range(2):                                                         # shut with tin and a board, from both sides it looks makeshift
        piece(S, "tin_%d" % i)
        frame(((2, 5), (0, 3)))
        S.box((-0.18 + 0.30 * i, 0.30, 0.020), (0.76, 0.76, 0.008), "metal", rot=(0, 0, 4.0 - 9 * i), j=0.014, paint=STEEL if i == 0 else None, amount=0.6, skip="+x-x+y-y", dens=0.75, **RAW)
        S.box((0.02, 0.20 + 0.16 * i, 0.044), (1.44, 0.125, 0.024), "wood", rot=(0, 0, -7.0 + 12 * i), j=0.006, tone="newer", dens=0.7, skip="-z", **RAW)
    for i in range(2):                                                         # the four faces of the hole through the wall
        piece(S, "hole_%d" % i)
        reveal(S, -0.55, 0.55, 0.0, 0.62, 0.38, 0.75)
    piece(S, "holegate_0")
    reveal(S, -1.2, 1.2, 0.0, 2.55, 0.38, 0.55, sill=False)
    piece(S, "holegate_1")
    reveal(S, -1.2, 1.2, 0.0, 2.55, 0.38, 0.55, sill=False)
    piece(S, "sill_0")
    S.box((0, 0.045, -0.12), (2.44, 0.22, 0.62), "concrete", j=0.02, skip="-y", dens=0.6)


def reveal(S, x0, x1, y0, y1, deep, dens, sill=True):
    k = dict(dens=dens, damp=0)
    S.quad((x0, y1, 0), (x0, y1, -deep), (x0, y0, -deep), (x0, y0, 0), "reveal", hard="l", **k)
    S.quad((x1, y1, -deep), (x1, y1, 0), (x1, y0, 0), (x1, y0, -deep), "reveal", hard="r", **k)
    S.quad((x0, y1, 0), (x1, y1, 0), (x1, y1, -deep), (x0, y1, -deep), "concrete", hard="t", gain=0.8, **k)
    if sill:
        S.quad((x0, y0, -deep), (x1, y0, -deep), (x1, y0 - 0.015, 0.035), (x0, y0 - 0.015, 0.035), "concrete", hard="b", **k)


# ================================================================ what stood in the cowshed

def stalls(S, _):
    r = S.rng

    def mossy(c, rgb):
        rgb = mix(rgb, ramp(c.fine, ["MUD", "WOOD_DARK"]), ss(0.50, 0.66, c.n(0.10, 201, 3, True) + 0.25 * ss(0.3, 0.0, c.P[..., 1])) * 0.8)
        rgb = mix(rgb, "TAR", ss(0.56, 0.8, c.n((0.05, 1.5, 0.05), 202, 2, True)) * 0.5)
        return mix(rgb, "CONCRETE_LIGHT", ss(0.03, 0.0, c.edge + 0.04 * (c.n(0.05, 203) - 0.4)) * 0.45)
    # ---- a cast trough, 2.2 m long, cows at -z (low lip), passage at +z (high lip)
    for i in range(4):
        piece(S, "trough_%d" % i)
        k = dict(decal=mossy, dens=0.62)
        S.box((0, 0.25, 0.255), (2.19, 0.50, 0.09), "concrete", rot=(3, 0, r.normal(0, 0.3)), j=0.014, skip="-y", **k)
        lo = 0.30 if i != 2 else 0.24
        S.box((0, lo / 2, -0.26), (2.19, lo, 0.08), "concrete", rot=(-4, 0, r.normal(0, 0.5)), j=0.014, skip="-y", **k)
        n = 7
        S.grid([[(-1.09 + 2.18 * q / (n - 1), (0.15 + r.uniform(0, 0.06) + (0.10 * np.exp(-((q - 1.5 - i) / 1.2) ** 2))) if 0 < v < 2 else 0.17 + 0.05 * v, -0.22 + 0.22 * v) for q in range(n)] for v in range(3)], "hay", dens=0.55, damp=0)
        for s in (-1, 1):
            S.box((s * 1.075, 0.16, 0), (0.05, 0.32, 0.46), "concrete", j=0.01, skip="-y", dens=0.5)
    # ---- bent tubes between two places: x = 0, from the trough (z 0) back to the gutter (z = L)
    L = 1.75
    tube = lambda p, rad=0.025: S.tube(p, rad, 5, "metal", caps=False, dens=0.62, paint=GREEN if r.random() < 0.5 else None, amount=0.75)
    arch = [(0, 0, 0.05), (0, 1.02, 0.05), (0, 1.17, 0.18), (0, 1.12, 1.05), (0, 0.92, L - 0.12), (0, 0.70, L)]
    bent = [arch, [(x + 0.10 * z, y - 0.06 * z, z) for x, y, z in arch], [(0.10 * y, y * 0.97, z + 0.10 * y) for x, y, z in arch],
            [(0, 0, 0.05), (0, 1.02, 0.05), (0, 1.15, 0.2), (0.06, 1.0, 0.75), (0.24, 0.55, 1.2), (0.30, 0.16, 1.5)], [(0, 0, 0.05), (0.02, 0.62, 0.07), (0.16, 0.9, 0.25), (0.42, 0.72, 0.6)]]
    for i, p in enumerate(bent):
        piece(S, "divider_%d" % i)
        tube(p)
        if i < 3:
            tube([(p[4][0], p[4][1], p[4][2]), (p[4][0] + 0.02 * i, 0.0, p[4][2] - 0.02)])
        if i in (0, 2):
            tube([(p[1][0], 0.62, p[1][2]), (p[3][0], 0.60, 1.05), (p[4][0], 0.55, p[4][2])], 0.019)
        S.box((0, 0.012, 0.05), (0.13, 0.024, 0.13), "metal", rot=(0, r.normal(0, 12), 0), j=0.006, skip="-y", dens=0.7)
    piece(S, "divider_5")                                                       # sawn off at the floor
    tube([(0, 0, 0.05), (0.01, 0.20, 0.06)])
    tube([(0, 0, L - 0.14), (0.02, 0.11, L - 0.13)])
    for i in range(3):                                                         # the neck rail along the troughs, 2.2 m
        piece(S, "rail_%d" % i)
        tube([(-1.1, 0, 0), (-0.35, -0.02 * i, 0.03 * (i - 1)), (0.4, -0.05 * i, 0.02), (1.1, 0, 0)], 0.022)
    piece(S, "chain_0")
    for a in (0, 90):
        S.frame((0, 0, 0), (0, a, 0))
        S.quad((-0.018, 0, 0), (0.018, 0, 0), (0.018, -0.75, 0), (-0.018, -0.75, 0), "chain", dens=1.9, damp=0, dust=0, **CUT)
    S.frame()
    S.tube([(0.05 * np.cos(q), -0.80 + 0.05 * np.sin(q), 0) for q in np.linspace(0, 2 * np.pi, 7)[:-1]], 0.007, 3, "metal", closed=True, dens=0.8, solid=False, **RAW)
    piece(S, "chain_1")                                                         # thrown over the rail: two ends
    for x, l in ((-0.03, 0.50), (0.04, 0.95)):
        S.frame((x, 0, 0), (0, 35 if x > 0 else -20, 4 if x > 0 else -3))
        S.quad((-0.018, 0, 0), (0.018, 0, 0), (0.018, -l, 0), (-0.018, -l, 0), "chain", dens=1.9, damp=0, dust=0, **CUT)
    # ---- a drinking bowl with its paddle and its pipe up the wall (back at z 0, faces +z)
    for i in range(2):
        piece(S, "bowl_%d" % i)
        S.frame((0, 0, 0), (0, 0, 0 if i == 0 else 11))
        S.tube([(0, 0.55, 0.14), (0, 0.57, 0.14), (0, 0.66, 0.14), (0, 0.72, 0.14), (0, 0.70, 0.14), (0, 0.62, 0.14)], [0.05, 0.085, 0.125, 0.135, 0.118, 0.08], 8, "metal", paint=STEEL, amount=0.62, dens=0.9,
               capmat=("stuff", dict(names="NEAR_BLACK COAL MUD")), **RAW)
        S.box((0, 0.70, 0.03), (0.13, 0.16, 0.05), "metal", skip="-z", dens=0.9, **RAW)
        S.tube([(0.02, 0.78, 0.035), (0.02, 1.25, 0.03), (0.0, 1.7 if i == 0 else 1.38, 0.03)], 0.012, 4, "metal", caps=False, dens=0.7, **RAW)
    # ---- the old overhead line's insulators (z 0 = the wall), a hook, a switch box with its lid open
    piece(S, "pin_0")
    S.box((0, 0, 0.045), (0.016, 0.016, 0.09), "metal", skip="-z", **RAW)
    S.lathe((0, 0, 0.085), [(0.026, 0.0), (0.034, 0.03), (0.020, 0.045), (0.028, 0.07), (0.010, 0.085)], 6, "porcelain", **RAW)
    piece(S, "switch_0")
    S.box((0, 0, 0.055), (0.20, 0.28, 0.11), "metal", rot=(0, 0, 3), j=0.004, skip="-z", paint=STEEL, amount=0.5, faces={"+z": ("stuff", dict(names="NEAR_BLACK COAL SOOT RUST"))}, **RAW)
    S.box((-0.19, 0.0, 0.16), (0.012, 0.27, 0.19), "metal", rot=(0, -24, 5), j=0.004, paint=STEEL, amount=0.6, **RAW)
    S.tube([(0.03, -0.14, 0.05), (0.03, -0.5, 0.04), (0.05, -1.0, 0.04)], 0.014, 4, "metal", caps=False, **RAW)
    # ---- straw and dung in heaps
    for i in range(3):
        piece(S, "heap_%d" % i)
        S.grid([[(0.27 * (a - 3), 0.012 + (0.30 + 0.08 * i) * np.exp(-(((a - 3.0) / 1.5) ** 2 + ((b - 2.3) / 1.2) ** 2)) + (r.uniform(0, 0.06) if 0 < a < 6 and 0 < b < 4 else -0.01), 0.27 * (b - 2)) for a in range(7)] for b in range(5)],
               "heap", dens=0.7, damp=0, **CUT)
    # ---- the feed room: a meal chest, sacks, a shelf, a churn
    piece(S, "chest_0")
    S.box((0, 0.42, 0), (1.55, 0.80, 0.68), "boards", skip="-y+y", tones=("old", "newer", "rot"), rails=(0.1, 0.7), dens=0.62)
    S.box((0.0, 0.40, 0), (1.45, 0.02, 0.58), "stuff", names="MUD WOOD_DARK DIRT STRAW", skip="-x+x-z+z-y", dens=0.5)
    S.box((0.02, 1.10, -0.36), (1.60, 0.62, 0.03), "boards", rot=(-14, 0, 1.5), tones=("old", "rot"), rails=(0.1, 0.5), dens=0.62)
    for i in range(3):
        piece(S, "sack_%d" % i)
        h = (0.62, 0.34, 0.5)[i]
        S.tube([(0.03 * np.sin(q * 5), h * q, 0.03 * q) for q in (0, 0.12, 0.45, 0.75, 0.92, 1.0)], [0.17, 0.25, 0.26, 0.20, 0.10, 0.13], 8, "cloth", names="WOOD_DARK DIRT WOOL_DARK STRAW WOOL WALLPAPER", dirt=0.55, bump=0.03, dens=0.65, squash=A(1, 1, 0.8))
    piece(S, "shelf_0")
    for y in (0.55, 1.05, 1.55):
        S.box((0, y, 0.17), (1.6, 0.035, 0.32), "wood", rot=(0, 0, r.normal(0, 1.4)), j=0.008, tone="old", dens=0.62)
    for x in (-0.74, 0.74):
        S.box((x, 0.9, 0.17), (0.05, 1.8, 0.28), "wood", rot=(0, 0, r.normal(0, 1)), j=0.006, tone="rot", dens=0.55, skip="-y")
    piece(S, "churn_0")
    S.tube([(0, h, 0) for h in (0.0, 0.03, 0.20, 0.40, 0.47, 0.53, 0.58, 0.59)], [0.155, 0.168, 0.166, 0.168, 0.135, 0.100, 0.098, 0.115], 9, "tin", bump=0.010, dens=0.8, capmat=("stuff", dict(names="NEAR_BLACK COAL SOOT")))
    piece(S, "fork_0")
    S.tube([(0, 0.32, 0), (0.01, 1.0, 0.01), (0, 1.62, 0)], 0.017, 5, "wood", tone="old", dens=0.7)
    for x in (-0.09, -0.03, 0.03, 0.09):
        S.tube([(x * 0.4, 0.33, 0), (x, 0.24, 0.02), (x, 0.0, 0.05)], 0.006, 3, "metal", caps=False, dens=0.7, solid=False)


# ================================================================ rubble and broken edges

def ruin(S, _):
    r = S.rng
    for i, (w, d, h) in enumerate(((3.1, 2.2, 0.95), (2.6, 2.0, 0.62), (2.0, 1.5, 0.40))):        # heaps; pgr_farm_shells.py stands them into each other
        piece(S, "rubble_%d" % i)
        nx, nz = 9, 7
        g = []
        for b in range(nz):
            row = []
            for a in range(nx):
                x, z = w * (a / (nx - 1) - 0.5), d * (b / (nz - 1) - 0.5)
                rim = 0 < a < nx - 1 and 0 < b < nz - 1
                q = np.exp(-((x / (w * 0.30)) ** 2 + (z / (d * 0.30)) ** 2))
                row.append((x + r.normal(0, 0.05), (h * q * r.uniform(0.75, 1.15) + r.uniform(0, 0.10)) if rim else -0.03, z + r.normal(0, 0.05)))
            g.append(row)
        S.grid(g, "debris", dens=1.15, damp=0, dust=0.5)
    for i in range(3):                                                         # a lump of wall that fell in one piece
        piece(S, "lump_%d" % i)
        s = A(0.52, 0.30, 0.38) * (1.0, 0.72, 1.25)[i]
        S.box((0, s[1] / 2, 0), s, "core", rot=(r.normal(0, 9), 0, r.normal(0, 9)), j=0.05, skip="-y", dens=0.7)
    for i in range(3):
        piece(S, "brick_%d" % i)
        S.box((0, 0.05, 0), (0.25, 0.10, 0.12), "core", j=0.012, skip="-y", dens=0.8)
    for i in range(4):                                                         # the torn top of a wall, 0.55 m of it, 0.38 thick
        piece(S, "edge_%d" % i)
        S.quad((-0.275, 0, -0.38), (0.275, 0, -0.38), (0.275, 0, 0), (-0.275, 0, 0), "core", dens=0.85, damp=0)
    for i in range(3):                                                         # and its torn side, 1 m high
        piece(S, "torn_%d" % i)
        S.quad((0, 1, 0), (0, 1, -0.38), (0, 0, -0.38), (0, 0, 0), "core", dens=0.85, damp=0)
    # ---- the feed room's half-brick walls: 4.24 m along x (north, with the door hole) and 4.3 m along z (east): top edge and door frame, the faces are a picture of a real wall (pgr_farm_shells.py)
    for name, w, hole in (("wallroom_0", 4.24, (2.37, 3.40)), ("wallroom_1", 4.34, None)):
        piece(S, name)
        h, t = 2.95, 0.12
        S.quad((0, h, -t), (w, h, -t), (w, h, 0), (0, h, 0), "core", dens=0.45, damp=0)
        if hole:
            S.quad((hole[0], 2.05, 0), (hole[0], 2.05, -t), (hole[0], 0, -t), (hole[0], 0, 0), "reveal", dens=0.6, damp=0)
            S.quad((hole[1], 2.05, -t), (hole[1], 2.05, 0), (hole[1], 0, 0), (hole[1], 0, -t), "reveal", dens=0.6, damp=0)
            S.quad((hole[0], 2.05, 0), (hole[1], 2.05, 0), (hole[1], 2.05, -t), (hole[0], 2.05, -t), "concrete", dens=0.6, damp=0)
            for x in (hole[0] + 0.02, hole[1] - 0.02):
                S.box((x, 1.02, -t / 2), (0.05, 2.05, 0.15), "wood", tone="old", paint=GREEN, peel=0.7, skip="-y+y", dens=0.6)


# ================================================================ the workshop

def shop(S, cfg):
    """The building's own steel and glass: sliding door, side door, windows, hoist."""
    r, w = S.rng, cfg["workshop"]
    d = w["door"]
    piece(S, "slide_0")                                                        # origin: the middle of the leaf's foot; hangs 2.5 cm lower on one side
    lw, lh = d["leaf"][1] - d["leaf"][0], d["h"] + 0.12
    dent = lambda c, rgb: mix(mix(rgb, "COAL", (np.abs(np.mod(c.u, 0.91) - 0.455) < 0.010) * 0.7), "MUD", ss(0.55, 0.1, c.P[..., 1] + 0.6 * (c.n(0.1, 104, 2) - 0.5)) * 0.8)
    S.frame((0, 0, 0), (0.8, 0, -0.7))
    S.quad((-lw / 2, lh, 0.03), (lw / 2, lh, 0.03), (lw / 2, 0.06, 0.03), (-lw / 2, 0.06, 0.03), "steel", amount=0.45, seams=0.91, dens=0.58, decal=lambda c, rgb: mix(dent(c, rgb), "WHITEWASH_DARK", c.text("НЕ СТАВИТЬ", 0.55, 1.0, 0.20, 0.035, 5) * (c.n(0.06, 105, 2) < 0.55) * 0.75))
    S.quad((lw / 2, lh, -0.03), (-lw / 2, lh, -0.03), (-lw / 2, 0.06, -0.03), (lw / 2, 0.06, -0.03), "metal", amount=0.5, dens=0.38, decal=dent)
    for x in (-lw / 2 + 0.03, 0.02, lw / 2 - 0.03):
        S.box((x, lh / 2, 0.0), (0.06, lh - 0.05, 0.085), "metal", paint=("PAINT_GREEN_FADED", "OIL_GREEN_DARK"), amount=0.6, j=0.004, skip="-y", dens=0.5)
    for y in (0.10, 1.45, lh - 0.04):
        S.box((0, y, 0.0), (lw, 0.06, 0.08), "metal", paint=("PAINT_GREEN_FADED", "OIL_GREEN_DARK"), amount=0.6, j=0.003, skip="-x+x", dens=0.5)
    S.tube([(-lw / 2 + 0.16, 1.0, 0.03), (-lw / 2 + 0.16, 1.0, 0.09), (-lw / 2 + 0.16, 1.3, 0.09), (-lw / 2 + 0.16, 1.3, 0.03)], 0.012, 4, "metal", caps=False)
    piece(S, "slider_0")                                                       # its rail and the hood over it, 7.4 m
    S.box((0, 0, 0.09), (7.3, 0.09, 0.05), "metal", rot=(0, 0, 0.25), skip="-x+x", dens=0.5, **RAW)
    S.box((0.1, 0.10, 0.09), (7.4, 0.012, 0.20), "metal", rot=(12, 0, 0.25), dens=0.5, skip="-x+x", **RAW)
    for x in (-3.4, -1.9, -0.5, 1.0, 2.4, 3.5):
        S.box((x, 0.05, 0.04), (0.06, 0.16, 0.09), "metal", j=0.004, skip="-z", dens=0.7, **RAW)
    piece(S, "sidedoor_0")                                                     # sheet steel on an angle frame, hinge at x 0
    S.quad((0, 2.04, 0.02), (0.96, 2.04, 0.02), (0.96, 0.04, 0.02), (0, 0.04, 0.02), "steel", paint=("LEAD_GREY", "CINDER"), amount=0.5, dens=0.8, decal=lambda c, rgb: mix(rgb, "MUD", ss(0.45, 0.05, c.P[..., 1] + 0.5 * (c.n(0.1, 104, 2) - 0.5)) * 0.8))
    S.quad((0.96, 2.04, -0.02), (0, 2.04, -0.02), (0, 0.04, -0.02), (0.96, 0.04, -0.02), "metal", amount=0.5, dens=0.6)
    for y in (0.07, 1.05, 2.01):
        S.box((0.48, y, 0), (0.96, 0.05, 0.05), "metal", j=0.003, dens=0.6)
    for x in (0.025, 0.935):
        S.box((x, 1.04, 0), (0.05, 2.0, 0.05), "metal", j=0.003, dens=0.6)
    # ---- steel windows: many small panes, some out, one version boarded
    def grid_window(name, ww, hh, nx, ny, gone, broken, boards_=False):
        piece(S, name)
        z = -0.12
        for i in range(nx + 1):
            S.box((-ww / 2 + ww * i / nx, hh / 2, z), (0.035, hh, 0.04), "metal", j=0.003, skip="-y+y", dens=0.6, **RAW)
        for i in range(ny + 1):
            S.box((0, hh * i / ny, z), (ww, 0.035, 0.036), "metal", j=0.003, skip="-x+x", dens=0.6, **RAW)
        for k in range(nx * ny):
            if k in gone:
                continue
            a, b = -ww / 2 + ww * (k % nx) / nx, hh * (k // nx) / ny
            S.quad((a, b + hh / ny, z), (a + ww / nx, b + hh / ny, z), (a + ww / nx, b, z), (a, b, z), "pane", broken=k in broken, dirt=0.3, dust=0, damp=0, dens=0.75, **CUT)
        if boards_:
            for k, (y, t) in enumerate(((0.18, 3), (0.42, -4), (0.95, 2), (1.2, -2))):
                S.box((0.03 * (k % 3), y, 0.03), (ww + 0.25, 0.16, 0.025), "wood", rot=(0, 0, t), j=0.008, tone=("old", "newer")[k % 2], dens=0.5, **RAW)
        reveal(S, -ww / 2, ww / 2, 0, hh, 0.30, 0.5)
    grid_window("win_0", 1.9, 1.4, 4, 3, (1, 5, 6, 10), (2, 9))                # the lamp shines in through this one
    grid_window("win_1", 1.7, 1.2, 4, 3, (0, 7), (3, 6, 9))
    grid_window("win_2", 1.9, 1.4, 4, 3, (5, 8), (1,), True)
    grid_window("win_3", 1.9, 1.4, 4, 3, (2, 3, 11), (6, 8), True)
    piece(S, "holedoor_0")
    reveal(S, -2.2, 2.2, 0, 3.4, 0.30, 0.42, sill=False)
    piece(S, "holedoor_1")
    reveal(S, -0.5, 0.5, 0, 2.1, 0.30, 0.55, sill=False)
    # ---- the hoist: an I-beam 8 m, a trolley, a block, chain and hook
    piece(S, "hoistrail_0")
    for y, ww, hh in ((0.0, 0.11, 0.016), (-0.19, 0.11, 0.016), (-0.095, 0.02, 0.18)):
        S.box((0, y, 0), (ww, hh, 8.0), "metal", skip="-z+z", dens=0.42, **RAW)
    piece(S, "hoist_0")
    S.box((0, -0.10, 0), (0.20, 0.22, 0.26), "metal", j=0.006, paint=("SAFETY_YELLOW_FADED", "WOOD_DARK"), amount=0.75, decal=oily(), **RAW)
    S.lathe((0, -0.42, -0.11), [(0.08, 0), (0.15, 0.02), (0.15, 0.20), (0.08, 0.22)], 9, "metal", axis=(0, 0, 1), paint=("SAFETY_YELLOW_FADED", "WOOD_DARK"), amount=0.7, decal=oily(), **RAW)
    for a, x, l in ((0, 0.0, 1.55), (90, 0.0, 1.55), (20, 0.11, 2.05), (110, 0.11, 2.05)):
        S.frame((x, -0.52, 0), (0, a, 0))
        S.quad((-0.022, 0, 0), (0.022, 0, 0), (0.022, -l, 0), (-0.022, -l, 0), "chain", dens=1.5, damp=0, dust=0, **CUT)
    S.frame((0, -2.07, 0))
    S.tube([(0, 0.02, 0), (0, -0.07, 0), (0.07, -0.14, 0), (0.07, -0.21, 0), (0, -0.26, 0), (-0.07, -0.21, 0), (-0.075, -0.16, 0)], [0.026, 0.022, 0.024, 0.024, 0.022, 0.017, 0.008], 5, "metal", decal=oily(), **RAW)


def inner(S, cfg):
    """The workshop's inspection pit and its office corner."""
    r, w = S.rng, cfg["workshop"]
    # ---- the pit, its origin in the middle of the floor above it; y 0 = the workshop floor
    p = w["pit"]
    z0, z1, dp = p["z"][0], p["z"][1], p["depth"]
    zm, L = (z0 + z1) / 2, z1 - z0
    piece(S, "pit_0")
    def soaked(c, rgb):                                                         # cast against boards laid flat; oil came over the edge here and there; black water stood in the bottom
        y = c.P[..., 1]
        Z = c.P[..., 2] + c.P[..., 0]
        plank = np.mod(y + 0.006 * np.sin(Z * 3), 0.19)
        rgb = rgb * (0.80 + 0.22 * kit._hash(np.floor(y / 0.19), np.floor(Z / 1.7), 0 * y, 3))[..., None]
        rgb = mix(rgb, "SOOT", (plank < 0.012) * 0.6)
        # Oil that soaked in where it was spilled (#1050): lobed blots, heavy under the edge, black and wet in the middle, a paler dried rim round each, grit stuck in them
        lobe = 0.50 * c.n(0.62, 114, 2) + 0.32 * c.n(0.21, 111, 2) + 0.18 * c.n(0.06, 116, 2)
        soak = lobe + 0.17 * ss(-0.75, 0.0, y) * (0.3 + 1.4 * c.n(1.4, 117, 2)) + 0.05 * (c.fine - 0.5)
        rgb = mix(rgb, "SOOT", ss(0.50, 0.56, soak) * 0.45)
        rgb = mix(rgb, "WOOD_DARK", ((soak > 0.565) & (soak < 0.585)) * 0.75)
        rgb = mix(rgb, "TAR", (soak >= 0.585) * 0.72)
        rgb = mix(rgb, "NEAR_BLACK", (soak + 0.10 * (c.n(0.13, 118, 2) - 0.5) > 0.655) * 0.80)
        rgb = mix(rgb, "DIRT", ((c.n(0.018, 119, 1) > 0.80) & (soak > 0.54)) * 0.65)
        rgb = mix(rgb, "RUST", ss(0.68, 0.78, c.n((0.16, 0.30, 0.16), 112, 3)) * ss(-0.5, 0, y) * 0.45)
        rgb = mix(rgb, "COAL", (y < -dp + 0.22 + 0.10 * (c.n(0.5, 113) - 0.5)) * 0.75)
        return mix(rgb, "WHITEWASH_DARK", (np.abs(y + dp - 0.24 - 0.10 * (c.n(0.5, 113) - 0.5)) < 0.010) * 0.6)
    k = dict(dens=0.68, damp=0, dust=0, decal=soaked)
    h = L / 2
    for a, b in ((-h, 0), (0, h)):                                               # each long wall in two cuts
        S.quad((-0.5, 0, b), (-0.5, 0, a), (-0.5, -dp, a), (-0.5, -dp, b), "concrete", hard="t", **k)
        S.quad((0.5, 0, a), (0.5, 0, b), (0.5, -dp, b), (0.5, -dp, a), "concrete", hard="t", **k)
    S.quad((-0.5, 0, h), (0.5, 0, h), (0.5, -dp, h), (-0.5, -dp, h), "concrete", hard="t", **k)
    S.charts[-1].pts, S.charts[-1].nrm = S.charts[-1].pts[:, ::-1].copy(), -S.charts[-1].nrm          # it looks back into the pit
    n = int(round(dp / p["rise"]))
    end = -h + p["tread"] * (n - 1)
    for a, b in ((end - 0.02, (end + h) / 2), ((end + h) / 2, h)):
        S.quad((-0.5, -dp, a), (0.5, -dp, a), (0.5, -dp, b), (-0.5, -dp, b), "stuff", names="NEAR_BLACK COAL DITCH_WATER MUD FELT_GREY LEAD_GREY", cell=0.4, big=0.9, grit=0.2, rim=0, dens=0.6, damp=0)
    for i in range(n):
        z, y = -h + p["tread"] * i, -p["rise"] * (i + 1)
        S.quad((-0.5, y + p["rise"], z), (0.5, y + p["rise"], z), (0.5, y, z), (-0.5, y, z), "concrete", hard="t", dens=0.62, damp=0)
        if i < n - 1:
            S.quad((-0.5, y, z), (0.5, y, z), (0.5, y, z + p["tread"]), (-0.5, y, z + p["tread"]), "concrete", hard="b", dens=0.62, damp=0)
    for s in (-1, 1):                                                          # steel angle along both edges
        for a, b in ((-h, 0), (0, h)):
            S.box((s * 0.525, 0.012, (a + b) / 2), (0.09, 0.03, b - a), "metal", rot=(0, r.normal(0, 0.10), 0), j=0.004, skip="-y", dens=0.6, damp=0)
        S.box((s * 0.485, -0.55, 1.3 * s), (0.05, 0.22, 0.34), "metal", skip="-x" if s < 0 else "+x", dens=0.7, damp=0, faces={("+x" if s < 0 else "-x"): ("stuff", dict(names="NEAR_BLACK COAL SOOT RUST"))})       # niche for a lamp
    S.box((0, 0.012, h + 0.03), (1.14, 0.03, 0.08), "metal", skip="-y", dens=0.6, damp=0)
    piece(S, "plank_0")
    S.box((0, 0.03, 0), (1.55, 0.05, 0.25), "wood", j=0.012, tone="rot", skip="-y", dens=0.62, decal=oily())
    # ---- the office corner: a boarded parapet, glass above it (origin: its corner, floor level)
    of = w["office"]
    wx, wz, hh = 5.0 - w["thick"] - of["x"], of["z"] + 18.0 - w["thick"], of["h"]
    def side(L, name, door=None, bad=(), gone=()):
        """Along +x from the corner, looked at from +z."""
        piece(S, name)
        runs = [(0, L)] if door is None else [(0, door[0]), (door[1], L)]
        for a, b in runs:
            if b - a < 0.05:
                continue
            for z, s in ((0.03, 1), (-0.03, -1)):
                q = ((a, 1.0, z), (b, 1.0, z), (b, 0, z), (a, 0, z)) if s > 0 else ((b, 1.0, z), (a, 1.0, z), (a, 0, z), (b, 0, z))
                S.quad(*q, "boards", tones=("old",), paint=("PAINT_GREEN_FADED", "OIL_GREEN_DARK"), peel=0.45, rails=(0.1, 0.9), dens=0.6)
            n = max(int(round((b - a) / 0.75)), 1)
            for i in range(n + 1):
                S.box((a + (b - a) * i / n, hh / 2, 0), (0.07, hh, 0.08), "wood", j=0.005, skip="-y", tone="old", paint=GREEN, peel=0.6, dens=0.55)
            for i in range(n):
                k2 = i + (10 if a > 0 else 0)
                if k2 in gone:
                    continue
                u0, u1 = a + (b - a) * i / n, a + (b - a) * (i + 1) / n
                S.quad((u0, 2.1, 0), (u1, 2.1, 0), (u1, 1.0, 0), (u0, 1.0, 0), "pane", broken=k2 in bad, dirt=0.3, dust=0, damp=0, dens=0.7, **CUT)
        for y in (1.02, 2.12, hh - 0.03):
            for a, b in (runs if y < 2 else [(0, L)]):
                if b - a > 0.05:
                    S.box(((a + b) / 2, y, 0), (b - a, 0.07, 0.10), "wood", j=0.004, skip="-x+x", tone="old", paint=GREEN, peel=0.55, dens=0.5)
        S.quad((0, hh, 0.02), (L, hh, 0.02), (L, 2.14, 0.02), (0, 2.14, 0.02), "boards", tones=("old", "rot"), rails=(), dens=0.4, damp=0)
        S.quad((L, hh, -0.02), (0, hh, -0.02), (0, 2.14, -0.02), (L, 2.14, -0.02), "boards", tones=("old", "rot"), rails=(), dens=0.4, damp=0)
    side(wx, "officeside_0", None, bad=(1,), gone=(2,))
    side(wz, "officeside_1", (-of["door"][1] + of["z"], -of["door"][0] + of["z"]), bad=(1,))
    piece(S, "ceiling_0")
    S.quad((0, 0, -wz), (wx, 0, -wz), (wx, 0, 0), (0, 0, 0), "boards", tones=("rot", "old"), rails=(), dens=0.35, damp=0)
    S.quad((0, -0.03, 0), (wx, -0.03, 0), (wx, -0.03, -wz), (0, -0.03, -wz), "boards", tones=("old", "rot"), rails=(), dens=0.42, damp=0)


def junk(S, cfg):
    """What was left standing in the workshop."""
    r = S.rng
    # ---- a workbench 3 m long (along x, front at +z): steel plate on railway timber, drawers, a vice
    piece(S, "bench_0")
    S.box((0, 0.84, 0), (3.0, 0.09, 0.72), "wood", j=0.008, tone="dark", dens=0.7, decal=oily(), skip="-y")
    S.box((0.1, 0.89, 0.02), (1.9, 0.012, 0.64), "metal", rot=(0, 0.6, 0), skip="-y", dens=0.6, decal=oily())
    for x in (-1.38, -0.2, 1.38):
        for z in (-0.28, 0.28):
            S.box((x, 0.40, z), (0.10, 0.80, 0.10), "wood", rot=(0, 0, r.normal(0, 1)), j=0.006, tone="dark", skip="-y+y", dens=0.5)
    S.box((0, 0.20, 0), (2.8, 0.04, 0.60), "wood", j=0.01, tone="rot", dens=0.42, skip="-x+x")
    S.box((0.62, 0.62, 0.05), (0.70, 0.30, 0.60), "wood", j=0.006, tone="dark", dens=0.6, skip="-y+y-z", decal=oily())
    S.box((0.62, 0.63, 0.40), (0.64, 0.13, 0.10), "wood", rot=(3, 2, 1.5), j=0.004, tone="varnish", dens=0.7, skip="-z")
    S.box((-0.8, 1.55, -0.33), (1.8, 0.85, 0.02), "board", rot=(0, 0, -1.6), skip="-z-x+x-y+y", dens=0.75, damp=0)
    piece(S, "vice_0")
    k = dict(paint=("LEAD_GREY", "OIL_GREEN_DARK"), amount=0.6, dens=1.0, damp=0)
    S.box((0, 0.05, 0), (0.17, 0.10, 0.17), "metal", j=0.004, taper=A(0.8, 0.8), skip="-y", **k)
    S.box((0, 0.145, -0.05), (0.17, 0.11, 0.10), "metal", j=0.004, skip="-y", **k)
    S.box((0, 0.13, 0.03), (0.09, 0.07, 0.22), "metal", j=0.003, **k)
    S.box((0, 0.145, 0.115), (0.17, 0.11, 0.055), "metal", j=0.004, **k)
    S.tube([(0, 0.115, 0.14), (0, 0.115, 0.24)], 0.015, 5, "metal", dens=1.0, damp=0)
    S.tube([(-0.12, 0.13, 0.225), (0.11, 0.10, 0.225)], 0.008, 4, "metal", dens=1.0, damp=0)
    # ---- a steel rack 1.8 m with what nobody wanted
    for i in range(2):
        piece(S, "rack_%d" % i)
        for x in (-0.88, 0.88):
            for z in (-0.20, 0.20):
                S.box((x, 1.0, z), (0.045, 2.0, 0.045), "metal", rot=(0, 0, 0.8 * (1 if i else -1)), paint=STEEL, amount=0.40, skip="-y", dens=0.5)
        ys = (0.14, 0.68, 1.22, 1.78)
        for q, y in enumerate(ys):
            S.box((0, y, 0), (1.78, 0.03, 0.44), "metal", rot=(0, 0, r.normal(0, 0.9) + (4.0 if (i, q) == (1, 2) else 0)), j=0.006, paint=STEEL, amount=0.42, dens=0.45)
        def on(y):
            return y + 0.02
        if i == 0:
            S.box((-0.55, on(0.14) + 0.12, 0.02), (0.46, 0.24, 0.32), "wood", rot=(0, 6, 0), j=0.01, tone="old", dens=0.55, skip="-y")
            for x in (0.02, 0.22, 0.43):
                S.lathe((x, on(0.68), r.normal(0, 0.04)), [(0.085, 0), (0.085, 0.21), (0.078, 0.22)], 7, "metal", paint=(("BRICK_DULL", "BRICK_SOOT"), STEEL, ("OIL_GREEN_LIGHT", "OIL_GREEN_DARK"))[int(x * 5) % 3], amount=0.5, dens=0.6, decal=oily(), damp=0)
            S.box((-0.5, on(1.22) + 0.07, 0), (0.55, 0.14, 0.34), "metal", rot=(0, -5, 0), j=0.008, skip="-y", dens=0.5, damp=0, faces={"+y": ("stuff", dict(names="NEAR_BLACK COAL RUST LEAD_GREY CINDER", cell=0.05, big=0.9))})
            S.tube([(0.45 + 0.17 * np.cos(q), on(1.22) + 0.03, 0.17 * np.sin(q)) for q in np.linspace(0, 6.28, 9)[:-1]], 0.028, 5, "stuff", closed=True, names="NEAR_BLACK COAL FELT_BLACK TAR", dens=0.5, damp=0)
            S.box((0.3, on(1.78) + 0.10, 0), (0.42, 0.20, 0.30), "stuff", names="MUD WOOD_DARK WOOD DIRT", rot=(0, 9, 2), j=0.014, dens=0.55, skip="-y", damp=0)
        else:
            S.box((0.42, on(0.14) + 0.14, 0), (0.62, 0.28, 0.36), "metal", rot=(0, 4, 0), j=0.012, paint=("OIL_GREEN_LIGHT", "OIL_GREEN_DARK"), amount=0.6, dens=0.5, skip="-y")
            S.lathe((-0.45, on(0.14), 0.0), [(0.16, 0), (0.16, 0.05), (0.06, 0.07), (0.06, 0.20), (0.13, 0.22), (0.13, 0.27)], 8, "metal", dens=0.55, decal=oily())
            S.tube([(-0.7, on(0.68) + 0.05, 0.05), (0.5, on(0.68) + 0.06, -0.08)], 0.045, 6, "metal", dens=0.5, damp=0, decal=oily())
            S.box((0.62, on(0.68) + 0.10, 0.02), (0.24, 0.20, 0.28), "stuff", names="COAL TAR CINDER BRICK_SOOT", j=0.01, dens=0.55, skip="-y", damp=0)
            for x in (-0.6, -0.36):
                S.lathe((x, on(1.78), 0), [(0.10, 0), (0.10, 0.17), (0.035, 0.24), (0.035, 0.27)], 7, "metal", paint=STEEL, amount=0.55, dens=0.6, decal=oily(), damp=0)
    # ---- oil drums, 0.57 x 0.88: standing, dented, open; the last lies on its side
    paints = (("OIL_GREEN_LIGHT", "OIL_GREEN_DARK"), ("BRICK_DARK", "BRICK_SOOT"), None, ("BLUEPRINT", "GLASS_DIRTY"))
    prof = [(0.275, 0), (0.285, 0.01), (0.28, 0.03), (0.28, 0.28), (0.293, 0.295), (0.28, 0.31), (0.28, 0.57), (0.293, 0.585), (0.28, 0.60), (0.28, 0.85), (0.285, 0.875), (0.268, 0.878), (0.262, 0.862)]
    for i in range(4):
        piece(S, "drum_%d" % i)
        S.lathe((0, 0, 0), prof, 12, "metal", paint=paints[i], amount=(0.45, 0.55, 0.5, 0.6)[i], bump=0.004 if i < 2 else 0.014, dens=0.62, decal=oily(), damp=0.6,
                capmat=("stuff", dict(names="NEAR_BLACK COAL TAR" if i == 2 else "SOOT RUST OXIDE_RED LEAD_GREY")))
    piece(S, "can_0")
    S.box((0, 0.17, 0), (0.16, 0.34, 0.28), "metal", j=0.006, paint=("GAS_BOTTLE_GREEN", "OIL_GREEN_DARK"), amount=0.5, skip="-y", dens=0.7, decal=oily())
    piece(S, "funnel_0")
    S.lathe((0, 0, 0), [(0.02, 0), (0.025, 0.09), (0.12, 0.20), (0.125, 0.22)], 8, "metal", dens=0.8, damp=0, capmat=("stuff", dict(names="NEAR_BLACK COAL")))
    # ---- a tractor's rear axle on blocks: housing, two trumpets, one hub bare, one wheel still on (along x)
    piece(S, "axle_0")
    Y = 0.78
    k = dict(paint=("BRICK_DARK", "BRICK_SOOT"), amount=0.55, decal=oily())
    S.tube([(-0.30, Y, 0), (-0.22, Y, 0), (0.0, Y, 0), (0.22, Y, 0), (0.30, Y, 0)], [0.15, 0.27, 0.30, 0.27, 0.15], 9, "metal", bump=0.006, dens=0.62, **k)
    S.box((0, Y + 0.04, -0.34), (0.42, 0.46, 0.46), "metal", j=0.02, dens=0.6, **k)
    S.tube([(-0.02, Y - 0.05, 0.26), (-0.02, Y - 0.05, 0.42)], [0.07, 0.05], 7, "metal", dens=0.7, decal=oily())
    S.tube([(-0.28, Y, 0), (-0.82, Y, 0)], [0.14, 0.095], 8, "metal", dens=0.6, **k)
    S.tube([(0.28, Y, 0), (0.80, Y, 0)], [0.14, 0.095], 8, "metal", dens=0.6, **k)
    S.tube([(-0.82, Y, 0), (-0.86, Y, 0), (-0.90, Y, 0), (-1.02, Y, 0)], [0.10, 0.19, 0.19, 0.055], 9, "metal", dens=0.7, decal=oily(), capmat=("hub", {}))
    for x, n in ((-0.55, 3), (0.42, 3)):                                        # what it stands on
        for i in range(n):
            S.box((x + r.normal(0, 0.02), 0.09 + 0.20 * i, r.normal(0, 0.02)), (0.24, 0.19, 0.62) if i % 2 == 0 else (0.52, 0.19, 0.24), "wood", rot=(0, r.normal(0, 4), 0), j=0.008, tone="rot", dens=0.5, decal=oily(), skip="-y" if i == 0 else "")
    piece(S, "wheel_0")                                                         # origin: its middle, turning round x
    R, W = 0.76, 0.40
    prof = [(R - 0.22, -W / 2 + 0.03), (R - 0.05, -W / 2), (R, -W * 0.36), (R + 0.01, 0.0), (R, W * 0.36), (R - 0.05, W / 2), (R - 0.22, W / 2 - 0.03)]
    path = [A(h, 0, 0) for _, h in prof]
    S.tube(path, [q for q, _ in prof], 16, "tractor_tread", caps=False, dens=0.62, damp=0)
    ch = S.charts[-1]                                                            # the tread recipe reads across = u, round = v
    ch.pts, ch.nrm = ch.pts.transpose(1, 0, 2)[:, ::-1], ch.nrm.transpose(1, 0, 2)[:, ::-1]
    ch.us, ch.vs = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(ch.pts[0], axis=0), axis=1))]), np.linspace(0, 2 * np.pi * R, 17)
    S.tube([(-0.10, 0, 0), (-0.03, 0, 0)], [R - 0.21, 0.36], 14, "rusty_rim", dens=0.55, caps=False, damp=0)
    S.tube([(-0.03, 0, 0), (-0.028, 0, 0)], [0.36, 0.36], 14, "rusty_rim", dens=0.6, damp=0)
    S.tube([(0.13, 0, 0), (0.05, 0, 0)], [R - 0.21, 0.30], 14, "rusty_rim", dens=0.5, damp=0)
    piece(S, "tyre_0")                                                          # one that lies about, worn smooth
    S.tube([(0.36 * np.cos(q), 0.12, 0.36 * np.sin(q)) for q in np.linspace(0, 2 * np.pi, 13)[:-1]], 0.125, 7, "stuff", closed=True, names="COAL FELT_BLACK TAR FELT_GREY MORTAR_DARK MORTAR_GREY", cell=0.15, dens=0.5, bias=0.6, dirt=0.5)
    # ---- the office: a desk with a drawer out, a chair on its side, a steel cupboard, a key board
    piece(S, "desk_0")
    S.box((0, 0.74, 0), (1.30, 0.04, 0.66), "wood", tone="varnish", j=0.004, dens=0.65)
    S.box((-0.42, 0.37, 0), (0.42, 0.70, 0.60), "wood", tone="varnish", skip="-y+y", j=0.004, dens=0.6)
    S.box((-0.42, 0.56, 0.36), (0.38, 0.15, 0.22), "wood", rot=(5, 3, 0), tone="varnish", dens=0.6, skip="-z")
    for z in (-0.27, 0.27):
        S.box((0.60, 0.36, z), (0.05, 0.72, 0.05), "wood", tone="varnish", skip="-y+y", dens=0.5)
    S.box((0.15, 0.775, 0.05), (0.30, 0.03, 0.21), "paper", rot=(0, 17, 0), dens=0.9, skip="-y")
    piece(S, "chair_0")
    S.box((0, 0.45, 0), (0.42, 0.035, 0.40), "wood", tone="varnish", dens=0.6)
    for x in (-0.18, 0.18):
        S.box((x, 0.22, 0.17), (0.04, 0.45, 0.04), "wood", tone="varnish", rot=(-3, 0, 0), dens=0.5)
        S.box((x, 0.45, -0.18), (0.04, 0.92, 0.04), "wood", tone="varnish", rot=(4, 0, 0), dens=0.5)
    S.box((0, 0.80, -0.21), (0.40, 0.17, 0.02), "wood", tone="varnish", rot=(4, 0, 0), dens=0.6)
    piece(S, "cupboard_0")
    S.box((0, 0.88, 0), (0.86, 1.72, 0.42), "steel", rot=(0, 0, 0.8), paint=("PAINT_GREEN_FADED", "GAS_BOTTLE_GREEN"), amount=0.45, j=0.006, dens=0.55, skip="-y-z", faces={"+z": ("stuff", dict(names="NEAR_BLACK COAL SOOT", rim=0))})
    S.box((-0.215, 0.88, 0.225), (0.42, 1.66, 0.02), "steel", rot=(0, 0, 0.8), paint=("PAINT_GREEN_FADED", "GAS_BOTTLE_GREEN"), amount=0.45, dens=0.6, skip="-z")
    S.box((0.56, 0.90, 0.36), (0.40, 1.66, 0.02), "steel", rot=(0, -58, 0.8), paint=("PAINT_GREEN_FADED", "GAS_BOTTLE_GREEN"), amount=0.5, dens=0.6)
    S.box((0, 0.95, 0.05), (0.80, 0.02, 0.32), "metal", dens=0.4)
    piece(S, "keys_0")
    S.box((0, 0, 0.012), (0.62, 0.42, 0.024), "wood", tone="varnish", rot=(0, 0, -3), dens=0.9, skip="-z", damp=0, nails=[(-0.22 + 0.11 * (i % 5), 0.10 - 0.16 * (i // 5), 0.024) for i in range(10)])
    piece(S, "note_0")
    S.quad((-0.15, 0.21, 0.004), (0.15, 0.20, 0.004), (0.14, -0.21, 0.010), (-0.15, -0.20, 0.004), "paper", dens=1.0, damp=0)
