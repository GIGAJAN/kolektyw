"""Pictures of whole surfaces for the farm's real buildings (#856): the inside of the cowshed walls, its floor, the workshop's walls and floor.
Every wall and floor is painted as one piece, by metres on that surface, and only then cut into sheets of 512 px: no stain comes back.
Same method, colours and photo detail as the accepted sample (pgr_wall.py). The outside of the cowsheds is pgr_wall.wall() itself.
"""
import numpy as np
from PIL import Image, ImageDraw
from cellar_props_kit import LETTERS, PAL, mix, ramp, ss
from bake_cellar_wall import blur
from pgr_wall import GREY, OLD, RED, SS, Pic, bond, laid

LIME = "SOOT CINDER CONCRETE_DARK SILICATE_DARK WHITEWASH_DARK PLASTER WHITEWASH_LIGHT".split()


def tools(p, size):
    grain = p.photo("wall_masks", 2, size)
    return lambda t, lo=0.5, rag=0.35: (t + (grain - 0.5) * rag > lo).astype(float)


def writing(p, text, x, y, size):
    out = []
    for i, ch in enumerate(text):
        out += [[(x + (i * 1.28 + a) * size + p.r.normal(0, 0.03) * size, y - (1.4 - b) * size) for a, b in ln] for ln in LETTERS.get(ch, [])]
    return out


def lime(x0, w, h, ppm, seed, windows, stalls=(), wet=(), gates=(), rough=0.0):
    """The inside of a cowshed wall: lime wash over silicate brick, blistered and fallen off, a tarred foot, muck, soot. x0 = left end, w x h metres.
    windows = [(centre, half width, sill)], stalls = [(x, number)], wet = [(x, half width)] under holes in the roof, rough 0..1 = open to the weather."""
    p = Pic(int(round(w * ppm)), int(round(h * ppm)), ppm, x0, h, seed)
    X, Y, f = p.X, p.Y, p.fine - 0.5
    hard = tools(p, 512 / ppm)
    big, mid, small = p.n(2.2, 1.2, seed=1), p.n(0.5, seed=2), p.n(0.10, seed=3)
    # ---- brick under it
    b = bond(X, Y, 0.2625, 0.10, 0.014, seed % 97, 0.02)
    face, keep = laid(p, b, OLD, 0.50 + 0.3 * (mid - 0.5), 0.26, 0.05, 1.0)
    mortar = ramp(0.35 + 0.4 * (mid - 0.5) + 0.25 * f, "COAL SOOT MORTAR_DARK CINDER".split())
    under = np.where((keep > 0)[..., None], face, mortar)
    # ---- lime wash, coat on coat; the courses show through, brush strokes across
    t = 0.60 + 0.50 * (big - 0.5) + 0.34 * (mid - 0.5) + 0.05 * p.photo("hall_plaster_pale", size_m=3.3) + 0.10 * f + 0.07 * (p.n(0.5, 0.03, seed=4) - 0.5)
    t = t - 0.10 * (b["d"] < 0) + 0.04 * (b["rnd"](5) - 0.5)
    rgb = ramp(t, LIME)
    # ---- where the wash let go: big scales, their edge lit above and dark below
    loose = 0.62 * p.n(0.75, 0.55, seed=6) + 0.38 * p.n(0.16, seed=7) + 0.20 * ss(1.7, 0.5, Y) * (big - 0.1) + 0.05 * f + 0.16 * rough
    for x, hw in wet:
        loose = loose + 0.16 * ss(hw + 0.5, hw * 0.4, np.abs(X - x))
    off = loose > 0.615
    rgb = np.where(off[..., None], under, rgb)
    lip = off & ~np.roll(off, SS, 0)
    rgb = mix(rgb, "SOOT", lip * 0.8)
    rgb = mix(rgb, "WHITEWASH_LIGHT", (~off & np.roll(off, SS, 0)) * 0.5)
    scale = (~off) & (np.abs(p.n(0.13, 0.10, seed=8) - 0.5) < 0.014) & (loose > 0.50)     # cracked, still hanging on
    rgb = mix(rgb, "CINDER", scale * 0.7)
    # ---- the tarred foot, worn away where cows rubbed; its edge was cut in by hand
    edge = 1.28 + 0.045 * (p.n(0.9, seed=9) - 0.5) + 0.03 * (p.n(0.09, seed=10) - 0.5)
    tar = (Y < edge) & (p.n(0.22, 0.30, seed=11) * 0.7 + 0.3 * small + 0.22 * ss(1.3, 0.2, Y) + 0.08 * f > 0.40) & ~(off & (small > 0.45))
    rgb = np.where(tar[..., None], ramp(0.42 + 0.55 * (mid - 0.5) + 0.20 * f + 0.25 * (b["d"] > 0.012) * (b["rnd"](6) - 0.4), "NEAR_BLACK COAL TAR FELT_GREY CINDER".split()), rgb)
    rub = np.exp(-((Y - 0.98 - 0.10 * (p.n(0.7, seed=12) - 0.5)) / 0.16) ** 2) * ss(0.42, 0.66, p.n(1.1, 0.3, seed=13))
    rgb = mix(rgb, "WOOD_DARK", hard(rub, 0.42) * 0.55)
    # ---- the numbers over the stalls, brushed on in tar
    ink = []
    for x, nr in stalls:
        ink += writing(p, str(nr), x - 0.10 * len(str(nr)), 1.66 + p.r.normal(0, 0.025), 0.15)
    if ink:
        rgb = mix(rgb, "COAL", p.lines(ink, 0.026) * ss(0.72, 0.55, p.n(0.08, seed=14) * 0.7 + 0.3 * p.fine) * ~off * 0.9)
    # ---- cracks from the corners of the windows
    for i, (x, hw, sill) in enumerate(windows):
        s = -1 if i % 2 else 1
        if p.r.random() < 0.6:
            q = p.crack((x + s * hw, sill), (x + s * (hw + p.r.uniform(0.1, 0.5)), p.r.uniform(0.2, 0.9)), 0.05, 0.05, 200 + i)
            m = p.lines([q], 0.012)
            rgb = mix(mix(rgb, "COAL", m * 0.95), "PLASTER", np.clip(np.roll(m, SS, 1) - m, 0, 1) * 0.4)
    # ---- weather and years, by what is there
    stain, run = 0.55 * p.photo("wall_masks", 0, 6.1) + 0.45 * p.photo("wall_masks", 0, 2.9, 0.4), 0.5 * p.photo("wall_masks", 1, 4.3) + 0.5 * p.photo("wall_masks", 1, 1.7)
    rgb = rgb * (1 - 0.34 * ss(0.48, 0.85, stain))[..., None]
    rgb = mix(rgb, "SOOT", hard(ss(0.95, 0.0, h - Y + 0.9 * (stain - 0.5)), 0.55) * 0.55)              # cobwebs and dust up under the roof
    web = (np.abs(p.n(0.35, 0.18, seed=15) - 0.5) < 0.02) & (Y > h - 0.7)
    rgb = mix(rgb, "TAR", web * 0.5)
    for x, hw, sill in windows:                                                                          # rain came in over every sill
        d = np.abs(X - x)
        q = ss(hw + 0.10, hw - 0.20, d) * ss(0.35, 0.75, run) * ss(sill * (0.3 + 0.9 * stain), 0.1, sill - Y) * (Y < sill)
        rgb = mix(rgb, "TAR", hard(q, 0.38) * 0.55)
        rgb = mix(rgb, ramp(p.fine, ["GRASS_DARK", "MOSS"]), hard(q * small, 0.36) * 0.5)
    for x, hw in wet:
        q = ss(hw + 0.35, hw * 0.3, np.abs(X - x) + 0.5 * (run - 0.5)) * (0.55 + 0.6 * run)
        rgb = mix(rgb, "FLOOR_DARK", hard(q, 0.45) * 0.55)
        rgb = mix(rgb, ramp(p.fine, ["GRASS_DARK", "MOSS", "MOSS_LIGHT"]), hard(q * (0.35 + small), 0.70) * 0.45)
    if rough:
        q = ss(0.45, 0.8, run) * ss(0.3, 0.8, stain) * rough
        rgb = mix(rgb, "FLOOR_DARK", hard(q, 0.30) * 0.5)
        rgb = mix(rgb, ramp(p.fine, ["GRASS_DARK", "MOSS"]), hard(small * 0.6 + 0.5 * ss(1.6, 0.0, Y) * rough, 0.70) * 0.5)
    muck = ss(0.75, 0.05, Y - 0.5 * (stain - 0.45)) + 0.8 * (p.n(0.05, 0.07, seed=16) - 0.5)               # splashed up by hooves and the shovel
    rgb = mix(rgb, ramp(0.5 + 0.6 * (small - 0.5) + 0.4 * f, ["COAL", "MUD", "WOOD_DARK", "MORTAR_DARK"]), hard(muck, 0.56, 0.4) * 0.88)
    spat = p.n(0.035, 0.05, seed=17, octaves=2) > 0.86 + 0.06 * Y
    rgb = mix(rgb, "MUD", (spat & (Y < 1.5)) * 0.75)
    for x0g, x1g, hg in gates:                                                                            # hands, cart hubs and shoulders wore the jambs
        d = np.minimum(np.abs(X - x0g), np.abs(X - x1g))
        rgb = mix(rgb, "CINDER", hard(ss(0.30, 0.0, d) * ss(hg, hg - 0.5, Y) * (0.5 + 0.7 * mid), 0.45) * 0.5)
    p.rgb = rgb * 1.14
    return p.done()


def straws(p, n, zone, length=(0.05, 0.16), seed=1):
    """Loose straw and hay: n short strokes, as thick as zone(x, z) 0..1 asks. Returns light 0..1 and a mask."""
    r = np.random.default_rng(p.seed + seed)
    im, tone = Image.new("L", (p.X.shape[1], p.X.shape[0]), 0), 0
    d = ImageDraw.Draw(im)
    x, z = r.uniform(p.X[0, 0], p.X[0, -1], n), r.uniform(p.Y[0, 0], p.Y[-1, 0], n)
    keep = r.random(n) < zone(x, z)
    clump = np.repeat(r.uniform(0, 6.3, n // 12 + 1), 12)[:n]
    for i in np.nonzero(keep)[0]:
        a, L = clump[i] + r.normal(0, 0.7), r.uniform(*length)
        tone = int(r.integers(70, 255))
        d.line([p.px(x[i], z[i]), p.px(x[i] + np.cos(a) * L, z[i] + np.sin(a) * L)], fill=tone, width=SS)
    a = np.asarray(im, float) / 255
    return a, a > 0


def shed_floor(x0, w, z0, z1, ppm, seed, shed, rows, wet, dark, wild=None):
    """The cowshed floor from above: X along, Y = z (north on top). shed = the sizes in buildings.json "shed", rows = {"S": [[x0, x1]..], "N": ..} where cows stood,
    wet = [(x, z, radius)] under holes, dark = [(x0, x1, z0, z1)] things that stand here, wild = x from which the sky is open: mud, moss and dead grass took the floor."""
    p = Pic(int(round(w * ppm)), int(round((z1 - z0) * ppm)), ppm, x0, z0, seed, up=False)
    X, Z, f = p.X, p.Y, p.fine - 0.5
    hard = tools(p, 512 / ppm)
    big, mid, small = p.n(2.6, 1.6, seed=1), p.n(0.55, seed=2), p.n(0.11, seed=3)
    a, b = shed["passage"]
    side = np.maximum(a - Z, Z - b)                                                    # metres outwards from the passage
    st0, st1 = shed["trough"], shed["trough"] + shed["stall"]
    gut1 = st1 + shed["gutter"]
    inrow = np.zeros_like(X, bool)
    for key, runs in rows.items():
        for q0, q1 in runs:
            inrow |= (X > q0) & (X < q1) & ((Z > b) if key == "S" else (Z < a))
    stall = inrow & (side > st0) & (side <= st1)
    gutter = inrow & (side > st1) & (side <= gut1)
    walk = side > gut1
    # ---- concrete poured in bays, floated by hand, worn down to the stones where carts and hooves went
    t = 0.47 + 0.075 * p.photo("hall_floor_base", size_m=4.0) + 0.05 * p.photo("hall_cast_base", size_m=5.0, turn=0.2) + 0.36 * (big - 0.5) + 0.20 * (mid - 0.5) + 0.10 * f
    rgb = ramp(t, "TAR CINDER CONCRETE_DARK CONCRETE_DARK SILICATE_DARK CONCRETE".split())
    bay = np.abs(np.mod(X + 0.02 * np.sin(Z * 5), 3.0) - 1.5) > 1.489
    rgb = mix(rgb, "COAL", bay * (small > 0.3) * 0.8)
    r = np.random.default_rng(seed + 9)
    for i in range(16):                                                                # cracks across the bays, over the whole length
        x, z = -22 + 44 * (i + r.random()) / 16, r.uniform(z0, z1)
        m = p.lines([p.crack((x, z), (x + r.normal(0, 1.3), z + r.choice([-1, 1]) * r.uniform(1.2, 3.5)), 0.09, 0.06, 300 + i)], 0.015)
        rgb = mix(mix(rgb, "COAL", m * 0.9), "SILICATE_DARK", np.clip(np.roll(m, SS, 0) - m, 0, 1) * 0.5)
    # ---- the gutter: a black channel full of frozen dung, its rims broken
    rgb = np.where(gutter[..., None], ramp(0.42 + 0.7 * (small - 0.5) + 0.5 * (mid - 0.5) + 0.25 * f, "NEAR_BLACK COAL MUD WOOD_DARK MORTAR_DARK".split()), rgb)
    ice = gutter & (p.n(0.9, 0.2, seed=5) > 0.60)
    rgb = np.where(ice[..., None], ramp(0.5 + 0.8 * (p.n(0.12, seed=6) - 0.5) + 0.2 * f, "COAL DITCH_WATER GLASS_DIRTY LEAD_GREY".split()), rgb)
    for s in (st1, gut1):
        rgb = mix(rgb, "SILICATE_DARK", inrow * (np.abs(side - s + 0.03 * (small - 0.5)) < 0.022) * (mid > 0.35) * 0.6)
    # ---- muck: thick behind the cows, thin where people walked, cart tracks down the passage
    lay = 0.62 * ss(st0 + 0.9, st1, side) * stall + 0.40 * stall + 0.62 * walk + 0.24 * (side < 0) + 0.45 * (~inrow & (side > 0) & ~walk)
    for z in (a + 0.62, b - 0.60):
        lay = lay + 0.26 * ss(0.17, 0.05, np.abs(Z - z - 0.10 * np.sin(X * 0.37 + z))) * (side < 0)
    trod = ss(0.55, 0.15, np.abs(side - gut1 - 0.75 - 0.15 * np.sin(X * 0.6))) * walk
    q = lay - 0.22 * trod + 0.75 * (p.n(0.42, 0.34, seed=7) - 0.5) + 0.5 * (small - 0.5) + 0.10 * f
    muck = ramp(0.44 + 0.55 * (mid - 0.5) + 0.35 * (small - 0.5) + 0.22 * f, "COAL MUD MUD WOOD_DARK DIRT".split())
    thick = q > 0.44
    rgb = np.where(thick[..., None], muck, rgb)
    rgb = mix(rgb, "DIRT", (thick & ~np.roll(thick, SS, 0)) * 0.45)
    rgb = mix(rgb, "COAL", (~thick & np.roll(thick, -SS, 0)) * 0.5)
    rgb = mix(rgb, "MUD", hard(q, 0.24, 0.5) * ~thick * 0.45)
    for i in range(420):                                                               # hooves, two toes each
        x, side0 = r.uniform(-22, 22), r.uniform(st0 + 0.5, gut1 + 1.2)
        z = (b + side0) if r.random() < 0.5 else (a - side0)
        if not (X[0, 0] - 0.2 < x < X[0, -1] + 0.2):
            continue
        an = r.normal(np.pi / 2, 0.6)
        u, v = (X - x) * np.cos(an) + (Z - z) * np.sin(an), (Z - z) * np.cos(an) - (X - x) * np.sin(an)
        d = np.hypot(u / 0.062, v / 0.048) + 0.35 * (small - 0.5)
        rgb = np.where(((d < 1) & (np.abs(v) > 0.008) & thick)[..., None], rgb * 0.55, rgb)
    # ---- under the holes in the roof: water, moss, rotten leaves
    for x, z, rad in wet:
        d = np.hypot((X - x) / 1.25, Z - z) / rad + 0.8 * (p.n(0.45, seed=8) - 0.5) + 0.3 * (small - 0.5)
        rgb = rgb * (1 - 0.35 * ss(1.15, 0.7, d))[..., None]
        rgb = mix(rgb, ramp(small + 0.5 * f, "GRASS_DARK GRASS_DARK MOSS".split()), hard(ss(1.05, 0.35, d) * (0.30 + small), 0.60) * 0.6)
        rgb = np.where((d < 0.42 + 0.25 * (small - 0.5))[..., None], ramp(0.5 + 0.7 * (p.n(0.2, seed=10) - 0.5) + 0.15 * f, "COAL DITCH_WATER GLASS_DIRTY LEAD_GREY".split()), rgb)
    # ---- straw and hay: drifts by the troughs, trampled in the stalls, a trail down the passage
    drift = lambda x, z: np.interp(np.abs(z - (a + b) / 2), [0, 0.75, 1.1, 1.75, 2.4, 3.2, 3.8, 5.6], [0.10, 0.16, 0.75, 0.7, 0.55, 0.40, 0.10, 0.22]) * (0.25 + 1.0 * (np.sin(x * 0.9 + z * 0.7) * np.sin(x * 0.37 + 1.3) > -0.15))
    n = int(w * 900)
    a1, m1 = straws(p, n, lambda x, z: drift(x, z), seed=21)
    rgb = np.where(m1[..., None], ramp(a1 * 0.9 + 0.12 * f, "MUD WOOD_DARK DIRT WOOL_DARK STRAW WOOL".split()), rgb)
    pile = ss(0.60, 0.72, p.n(0.8, 0.5, seed=11)) * inrow * (side > 0) * (side < st1)
    s1, s2 = p.n(0.11, 0.022, seed=12, octaves=2), p.n(0.022, 0.11, seed=13, octaves=2)
    rgb = np.where((pile + 0.5 * (np.maximum(s1, s2) - 0.6) > 0.55)[..., None], ramp(0.35 + 0.8 * (np.maximum(s1, s2) - 0.5) + 0.2 * f, "MUD WOOD_DARK DIRT WOOL_DARK STRAW".split()), rgb)
    if wild is not None:
        open_ = ss(wild - 2.5, wild + 3.0, X + 2.0 * (mid - 0.5))
        soil = open_ * (0.55 + 0.45 * ss(-0.7, 0.6, side)) + 0.95 * (big - 0.5) + 0.5 * (small - 0.5) + 0.12 * f
        rgb = np.where((soil > 0.44)[..., None], ramp(0.45 + 0.5 * (mid - 0.5) + 0.4 * (small - 0.5) + 0.10 * p.photo("ground_dirt", size_m=4.1), "COAL MUD MUD WOOD_DARK DIRT LOCUST_POD".split()), rgb)
        grass = soil + 0.9 * (p.n(0.8, seed=14) - 0.55) > 0.62
        rgb = np.where(grass[..., None], ramp(0.45 + 0.17 * p.photo("ground_grass_dead", size_m=8.0) + 0.4 * (mid - 0.5) + 0.12 * f, "SOOT MUD GRASS_DARK GRASS_DULL DIRT STRAW".split()), rgb)
    # ---- dark where things stand and along the walls
    e = np.minimum(np.minimum(X + 22.12, 22.12 - X), np.minimum(Z + 11.62, -0.38 - Z))
    shade = ss(0.35, 0.0, e)
    for q0, q1, q2, q3 in dark:
        dx, dz = np.maximum(np.maximum(q0 - X, X - q1), 0), np.maximum(np.maximum(q2 - Z, Z - q3), 0)
        shade = np.maximum(shade, ss(0.22, 0.0, np.hypot(dx, dz)))
    rgb = rgb * (1 - 0.55 * shade)[..., None]
    p.rgb = rgb * 1.34
    return p.done()


def plastered(x0, w, h, ppm, seed, inside, windows, gates=(), gable=None, words=(), wet=()):
    """A plastered brick wall of the workshop. inside: green oil paint to 1.5 m, black with hands and exhaust; outside: grey roughcast fallen off the brick."""
    p = Pic(int(round(w * ppm)), int(round(h * ppm)), ppm, x0, h, seed)
    X, Y, f = p.X, p.Y, p.fine - 0.5
    hard = tools(p, 512 / ppm)
    eave = 4.3
    big, mid, small = p.n(2.4, 1.6, seed=1), p.n(0.6, seed=2), p.n(0.11, seed=3)
    b = bond(X, Y, 0.262, 0.077, 0.012, seed % 89, 0.03)
    face, keep = laid(p, b, RED, 0.44 + 0.35 * (mid - 0.5), 0.36, 0.06, 0.8)
    under = np.where((keep > 0)[..., None], face, ramp(0.45 + 0.6 * (small - 0.5) + 0.2 * f, "SOOT MORTAR_DARK CINDER CONCRETE_DARK".split()))
    under = mix(under, "MORTAR_GREY", ss(0.56, 0.7, p.n(0.14, seed=4)) * 0.45)                              # the bed coat left on the brick
    t = 0.52 + 0.45 * (big - 0.5) + 0.34 * (mid - 0.5) + 0.07 * p.photo("hall_plaster_base", size_m=4.4) + 0.05 * p.photo("hall_cast_base", size_m=3.1) + 0.12 * f
    rgb = ramp(t, LIME[:-1] if inside else "TAR CINDER CONCRETE_DARK SILICATE_DARK MORTAR_GREY CONCRETE WHITEWASH_DARK".split())
    if inside:                                                                       # oil paint, its band cut in with a line, blistered
        edge = 1.52 + 0.012 * np.sin(X * 1.1)
        skin = ramp(0.5 + 0.5 * (mid - 0.5) + 0.05 * p.photo("hall_paint_dirty", size_m=3.7) + 0.12 * f, "OIL_GREEN_DARK FLOOR_DARK GAS_BOTTLE_GREEN PAINT_GREEN_FADED TILE_GREEN_GREY".split())
        on = (Y < edge) & (0.6 * p.n(0.35, seed=5) + 0.4 * small + 0.06 * f < 0.60)
        rgb = np.where(on[..., None], skin, rgb)
        rgb = mix(rgb, "OIL_GREEN_DARK", ((np.abs(Y - edge) < 0.016) & (mid > 0.36)) * 0.85)
        rgb = mix(rgb, "WHITEWASH_LIGHT", (on & ~np.roll(on, -SS, 0) & (Y < edge - 0.04)) * 0.4)
    under = mix(under, "CONCRETE_DARK", 0.10 + 0.32 * ss(0.4, 0.8, p.n(0.3, seed=15)))                       # dust and lime on the bare brick: no fresh red
    # ---- plaster gone: worst at the foot, over the lintels, at the corners
    end = np.minimum(X - x0, x0 + w - X)
    lose = 0.66 * p.n(1.1, 0.8, seed=6) + 0.34 * p.n(0.2, seed=7) + 0.05 * f + 0.12 * ss(1.0, 0.1, Y) + 0.09 * ss(0.6, 0.0, end) + (0.0 if inside else 0.05)
    for x, hw, y0, y1 in windows:
        lose = lose + 0.10 * ss(0.5, 0.0, np.hypot(np.maximum(np.abs(X - x) - hw, 0), np.maximum(np.maximum(y0 - Y, Y - y1), 0)))
    off = lose > 0.62
    rgb = np.where(off[..., None], under, rgb)
    rgb = mix(rgb, "COAL", (off & ~np.roll(off, SS, 0)) * 0.8)
    rgb = mix(rgb, "WHITEWASH_DARK", (~off & np.roll(off, SS, 0)) * 0.6)
    net = (~off) & (np.abs(p.n(0.5, 0.4, seed=8) - 0.5) < 0.008) & (lose > 0.44)
    rgb = mix(rgb, "SOOT", net * 0.75)
    for x0g, x1g, hg in gates:                                                       # concrete lintel, chipped jambs
        m = (X > x0g - 0.3) & (X < x1g + 0.3) & (Y > hg) & (Y < hg + 0.30 + 0.01 * (small - 0.5))
        rgb = np.where(m[..., None], ramp(0.55 + 0.4 * (mid - 0.5) + 0.06 * p.photo("hall_cast_base", size_m=4.0) + 0.12 * f, GREY), rgb)
        rgb = mix(rgb, "SOOT", (m & (Y < hg + 0.03)) * 0.7 + (~m & (np.abs(Y - hg - 0.30) < 0.012) & (X > x0g - 0.3) & (X < x1g + 0.3)) * 0.6)
        d = np.minimum(np.abs(X - x0g), np.abs(X - x1g)) * (Y < hg) + 9 * (Y >= hg)
        rgb = np.where((d < 0.10 + 0.14 * (p.n(0.25, seed=9) - 0.3))[..., None], under * 0.9, rgb)
    ink = []
    for text, x, y, s in words:
        ink += writing(p, text, x, y, s)
    if ink:
        rgb = mix(rgb, "BRICK_DARK", p.lines(ink, 0.045 if not inside else 0.03) * ss(0.68, 0.50, p.n(0.12, seed=10) * 0.7 + 0.3 * p.fine) * ~off * 0.85)
    for i in range(int(w / 3.2)):
        x = x0 + w * (i + p.r.random()) / int(w / 3.2)
        m = p.lines([p.crack((x, p.r.uniform(2.6, h)), (x + p.r.normal(0, 0.6), p.r.uniform(0.2, 1.8)), 0.07, 0.06, 400 + i)], 0.013)
        rgb = mix(rgb, "COAL", m * 0.9)
    # ---- weather outside, exhaust and hands inside
    stain, run = 0.55 * p.photo("wall_masks", 0, 7.1) + 0.45 * p.photo("wall_masks", 0, 3.1, 0.35), 0.55 * p.photo("wall_masks", 1, 5.1) + 0.45 * p.photo("wall_masks", 1, 2.1)
    rgb = rgb * (1 - 0.34 * ss(0.48, 0.85, stain))[..., None]
    top = (eave if gable is None else np.maximum(gable - np.abs(X) * (gable - eave) / 5.0, eave)) - Y
    drip = ss(0.50, 0.80, run) * ss(2.2 * (0.35 + stain), 0.2, top)
    rgb = mix(rgb, "TAR", hard(drip, 0.42) * 0.5)
    rgb = mix(rgb, "SOOT", hard(ss(0.7 if not inside else 1.7, 0.0, top + 1.0 * (stain - 0.5)), 0.5) * 0.6)
    for x, hw, y0, y1 in windows:
        q = ss(hw + 0.12, hw - 0.1, np.abs(X - x)) * ss(0.35, 0.75, run) * ss(1.1 * (0.3 + stain), 0.0, y0 - Y) * (Y < y0)
        rgb = mix(rgb, "TAR", hard(q, 0.38) * 0.6)
    for x in wet:
        q = ss(0.75, 0.0, np.abs(X - x + 0.5 * (p.n(0.6, 1.6, seed=16) - 0.5)) + 1.1 * (run - 0.5)) * (0.35 + 0.9 * run) * ss(0.0, 3.0, Y + 1.5 * (mid - 0.3))
        rgb = mix(rgb, "FLOOR_DARK", hard(q, 0.45) * 0.6)
        rgb = mix(rgb, ramp(p.fine, ["GRASS_DARK", "MOSS"]), hard(q * (0.3 + small), 0.68) * 0.45)
    foot = ss(0.75 + 0.9 * (stain - 0.4), 0.1, Y)
    rgb = rgb * (1 - 0.38 * foot)[..., None]
    if inside:
        grease = np.exp(-((Y - 1.12) / 0.33) ** 2) * ss(0.42, 0.7, p.n(1.3, 0.7, seed=11)) + 0.5 * (small - 0.5)
        rgb = mix(rgb, "TAR", hard(grease, 0.42) * 0.62)
        rgb = mix(rgb, "NEAR_BLACK", (p.n(0.05, 0.07, seed=12, octaves=2) > 0.86) * (Y < 1.9) * (mid > 0.5) * 0.7)    # oil flicked off a rag
    else:
        rgb = mix(rgb, ramp(p.n(0.16, seed=13), "GRASS_DARK GAS_BOTTLE_GREEN MOSS MOSS_LIGHT".split()), hard(foot * 0.9 + 0.55 * (p.n(0.16, seed=13) - 0.5), 0.58, 0.5) * 0.5)
    rgb = mix(rgb, ramp(p.fine, ["MUD", "WOOD_DARK"]), hard(ss(0.30, 0.0, Y) + 0.7 * (p.n(0.05, seed=14) - 0.5), 0.5) * 0.8)
    p.rgb = rgb
    return p.done()


def shop_floor(x0, w, z0, z1, ppm, seed, pit, dark, wet):
    """The workshop floor from above: concrete black with forty years of oil, tractor tracks from the door over the pit, sawdust, ground-in filings."""
    p = Pic(int(round(w * ppm)), int(round((z1 - z0) * ppm)), ppm, x0, z0, seed, up=False)
    X, Z, f = p.X, p.Y, p.fine - 0.5
    hard = tools(p, 512 / ppm)
    big, mid, small = p.n(2.2, seed=1), p.n(0.55, seed=2), p.n(0.10, seed=3)
    t = 0.46 + 0.08 * p.photo("hall_floor_base", size_m=4.0) + 0.04 * p.photo("hall_floor_dry", size_m=5.3, turn=0.3) + 0.36 * (big - 0.5) + 0.22 * (mid - 0.5) + 0.10 * f
    rgb = ramp(t, "TAR CINDER CONCRETE_DARK CONCRETE_DARK SILICATE_DARK CONCRETE".split())
    rgb = mix(rgb, "COAL", ((np.abs(np.mod(Z + 0.02 * np.sin(X * 4), 3.6) - 1.8) > 1.788) & (small > 0.3)) * 0.8)
    r = np.random.default_rng(seed + 4)
    for i in range(9):
        x, z = r.uniform(-4.5, 4.5), r.uniform(-17, -1)
        m = p.lines([p.crack((x, z), (x + r.normal(0, 1.5), z + r.normal(0, 1.8)), 0.10, 0.06, 500 + i)], 0.015)
        rgb = mix(mix(rgb, "COAL", m * 0.9), "SILICATE_DARK", np.clip(np.roll(m, SS, 0) - m, 0, 1) * 0.5)
    # ---- oil: a black lake round the pit, single drips and rings of cans everywhere
    dp = np.hypot(np.maximum(np.abs(X) - 0.55, 0), np.maximum(np.maximum(pit[0] - Z, Z - pit[1]), 0))
    soak = 0.50 * ss(1.7, 0.05, dp) + 1.1 * (p.n(0.8, seed=5) - 0.5) + 0.35 * (small - 0.5) + 0.12 * ss(-3.2, -4.4, X)
    lake = ramp(0.40 + 0.6 * (mid - 0.5) + 0.25 * f, "NEAR_BLACK COAL FELT_BLACK TAR SOOT".split())
    rgb = np.where((soak > 0.47)[..., None], lake, rgb)
    rgb = mix(rgb, "SOOT", ((soak > 0.30) & (soak <= 0.47)) * (0.45 + 0.4 * small))
    for i in range(46):
        x, z, rad = r.uniform(-4.6, 4.6), r.uniform(-17.5, -0.4), r.uniform(0.04, 0.22)
        d = np.hypot((X - x) * r.uniform(0.7, 1.3), Z - z) + 0.5 * rad * (small - 0.5)
        rgb = mix(rgb, "FELT_BLACK", (d < rad) * 0.8) if i % 5 else mix(rgb, "COAL", (np.abs(d - rad) < 0.012) * 0.7)
    for s in (-1, 1):                                                                  # tractor tyres, in from the door and astride the pit
        zc = s * 0.95 + 0.06 * np.sin(Z * 0.8 + s)
        d = np.abs(X - zc)
        ph = np.mod(Z * 6.2 + d * 9.0, 1.0)
        rgb = mix(rgb, "MUD", ((ph < 0.45) & (d < 0.20)) * ss(0.40, 0.62, p.n(1.1, seed=6 + s) + 0.12 * ss(-6, -0.4, Z)) * 0.8)
        rgb = mix(rgb, "DIRT", ((ph >= 0.45) & (ph < 0.58) & (d < 0.20)) * ss(-5, -0.4, Z) * (small > 0.45) * 0.7)
    drift = ss(-2.4, -0.3, Z + 1.2 * (mid - 0.5)) * ss(1.2, -0.4, X)                       # blown in through the door: mud, leaves
    rgb = np.where((drift + 0.7 * (small - 0.5) > 0.55)[..., None], ramp(0.45 + 0.6 * (small - 0.5) + 0.3 * f, "MUD WOOD_DARK DIRT LOCUST_POD".split()), rgb)
    a1, m1 = straws(p, int(w * (z1 - z0) * 26), lambda x, z: 0.06 + 0.5 * (z > -2.6) * (x < 0.6), (0.03, 0.09), 31)
    rgb = np.where(m1[..., None], ramp(a1, "MUD WOOD_DARK DIRT WOOL_DARK STRAW".split()), rgb)
    for x, z in wet:
        d = np.hypot(X - x, Z - z) + 0.7 * (p.n(0.4, seed=9) - 0.5)
        rgb = rgb * (1 - 0.35 * ss(1.0, 0.5, d))[..., None]
        rgb = mix(rgb, ramp(small, "GRASS_DARK MOSS".split()), hard(ss(0.9, 0.3, d) * (0.4 + small), 0.5) * 0.7)
    filings = p.n(0.022, seed=10, octaves=1)
    rgb = mix(rgb, "RUST", ((filings > 0.86) & (mid > 0.52)) * 0.7)
    e = np.minimum(np.minimum(X + 4.7, 4.7 - X), np.minimum(Z + 17.7, -0.3 - Z))
    shade = np.maximum(ss(0.4, 0.0, e), 0.0)
    for q0, q1, q2, q3 in dark:
        dx, dz = np.maximum(np.maximum(q0 - X, X - q1), 0), np.maximum(np.maximum(q2 - Z, Z - q3), 0)
        shade = np.maximum(shade, ss(0.25, 0.0, np.hypot(dx, dz)))
    rgb = rgb * (1 - 0.6 * shade)[..., None]
    p.rgb = rgb * 1.05
    return p.done()
