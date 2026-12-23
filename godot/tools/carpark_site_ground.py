"""The ground of the whole car park (#861): 72 x 48 m painted as ONE picture in the recipe of the accepted sample (carpark_ground.py), cut into tiles of
12 m so that each stays at 512 px. The sample's corner keeps its cracks, patches and puddles; the rest has its own (data/carpark/site.json "marks").
"""
import numpy as np
from PIL import Image, ImageDraw
import carpark_ground as sample
from bake_cellar_wall import blur
from carpark_ground import GRASS, HOLES, PATCHES, ROAD, misses, puddle_at
from cellar_props_kit import LETTERS, mix, n3, ramp, ss
from pgr_wall import SS, Pic

A = lambda *v: np.array(v, float)
# the sample's own long cracks and oil (they are written inside its painter)
CRACKS = [((-9.8, -0.6), (14.6, 1.4)), ((-4.4, -7.5), (-2.6, 9.6)), ((8.2, -7.5), (9.4, 9.6)), ((-9.8, 5.6), (4.0, 4.2)), ((2.6, -1.0), (14.6, -3.0)), ((-7.0, -7.5), (-6.0, 0.0)), ((12.5, 0.4), (13.6, 9.6)),
          ((0.5, 2.4), (1.6, 9.6)), ((-0.5, -7.4), (1.8, -1.0)), ((4.2, -7.5), (4.9, -0.6))]
OIL = [(-1.64, -6.0, 0.5), (3.25, -5.9, 0.62), (8.7, -3.9, 0.6), (13.9, -5.6, 0.42), (-7.0, 1.9, 0.7), (-8.4, -2.9, 0.55), (3.1, 0.3, 0.4), (-8.6, 7.6, 0.6)]


def cfg_all(site, first):
    """The site with the sample's cars and puddles in it."""
    c = dict(site)
    c["puddles"] = first["puddles"] + site["puddles"]
    c["all_cars"] = [dict(q, size=(site["sizes"].get(q["id"]) or first["cars"][q["id"]]["size"])) for q in site["cars"]["list"]]
    return c


def grass(cfg, X, Z):
    """How deep a spot lies in the grass, metres; below 0 = on the asphalt."""
    a = cfg["lot"]["asphalt"]
    d = np.maximum(np.maximum(a[0] - X, X - a[2]), np.maximum(a[1] - Z, Z - a[3]))
    for x0, z0, x1, z1 in cfg["grass"]["strips"]:
        d = np.maximum(d, np.minimum(np.minimum(X - x0, x1 - X), np.minimum(Z - z0, z1 - Z)))
    return d


def height(cfg, X, Z):
    P = np.stack([X, Z, np.zeros_like(X)], -1)
    return 0.012 * (n3(P, 2.6, 403) - 0.5) + ss(0.0, 0.35, grass(cfg, X, Z)) * (0.055 + 0.05 * (n3(P, 0.8, 404) - 0.5)) - 0.004


def in_garage(cfg, X, Z):
    """Metres outside the floors of the two rows."""
    q = cfg["garages"]
    long = sum(g["w"] + 0.07 for g in q["row"])
    z0 = q["at"][1]
    one = np.maximum(np.maximum(q["at"][0] - X, X - q["at"][0] - q["depth"]), np.maximum(z0 - Z, Z - z0 - long))
    return np.minimum(one, np.maximum(np.maximum(-14.9 - X, X + 9.9), np.maximum(-9.3 - Z, Z - 6.3)))


def paint(cfg, box, n=512):
    x0, z0, size = box
    m = cfg["marks"]
    p = Pic(n, n, n / size, x0, z0, 860, up=False)                 # the sample's seed: its corner keeps its stains
    X, Z, f = p.X, p.Y, p.fine - 0.5
    big, mid, small = p.n(2.6, seed=1), p.n(0.6, seed=2), p.n(0.10, seed=3)
    vast = p.n(11.0, seed=9)                                       # over 70 m the whole lot needs to drift too

    # ---- asphalt
    old = p.photo("ground_asphalt_worn", size_m=5.3) * 0.6 + p.photo("ground_asphalt", size_m=3.7, turn=0.7) * 0.4
    stones = p.n(0.034, seed=4, octaves=1)
    t = 0.56 + 0.30 * (big - 0.5) + 0.18 * (mid - 0.5) + 0.22 * (vast - 0.5) + 0.030 * old + 0.045 * f + 0.07 * (stones > 0.80) - 0.06 * (stones < 0.18)
    lane = ss(1.6, 0.4, np.abs(X - 5.0 - 1.1 * np.sin(Z * 0.5))) * ss(-1.0, 3.0, Z) + ss(1.4, 0.3, np.abs(Z + 0.4 - 0.5 * np.sin(X * 0.45)))
    lane = lane + ss(1.7, 0.4, np.abs(Z + 21.0 - 0.8 * np.sin(X * 0.21))) * (X > -10) + ss(1.6, 0.4, np.minimum(np.abs(X + 6.6 - 0.4 * np.sin(Z * 0.3)), np.abs(X - 46.3 - 0.5 * np.sin(Z * 0.27)))) * (Z < 1.0) * (Z > -23)
    rgb = ramp(t - 0.09 * np.clip(lane, 0, 1), ROAD)

    # ---- mended places
    for i, (cx, cz, hx, hz, a) in enumerate(list(PATCHES) + [tuple(q) for q in m["patches"]]):
        if misses(box, cx, cz, max(hx, hz) + 1.0):
            continue
        u, v = (X - cx) * np.cos(a) + (Z - cz) * np.sin(a), (Z - cz) * np.cos(a) - (X - cx) * np.sin(a)
        d = np.minimum(hx - np.abs(u), hz - np.abs(v)) + 0.10 * (p.n(0.25, seed=10 + i) - 0.5)
        new = ramp(0.40 + 0.05 * (i % 3) + 0.25 * (mid - 0.5) + 0.03 * old + 0.05 * f + 0.05 * (stones > 0.78), ROAD)
        rgb = np.where((d > 0)[..., None], new, rgb)
        rgb = mix(rgb, "NEAR_BLACK", (np.abs(d) < 0.030) * (0.4 + 0.6 * (small > 0.4)))

    # ---- cracks and nets of them
    ends = CRACKS + [tuple(map(tuple, q)) for q in m["cracks"]]
    runs = [p.crack(a, b, 0.55, 0.12, 20 + i + 20 * (i >= 10)) for i, (a, b) in enumerate(ends)]
    side = [p.crack(ln[k], (ln[k][0] + dx, ln[k][1] + dz), 0.3, 0.08, 40 + i + 40 * (i >= 30)) for i, (ln, k, dx, dz) in enumerate(
        (ln, int(len(ln) * q), 1.9 * np.cos(i * 2.4 + q * 9), 1.9 * np.sin(i * 2.4 + q * 9)) for i, ln in enumerate(runs) for q in ((0.2, 0.45, 0.72) if i < 10 else (0.1, 0.25, 0.43, 0.6, 0.78, 0.92)))]
    line = np.maximum(p.lines(runs, 0.040), p.lines(side, 0.024))
    zone = p.n(2.1, seed=5)
    net = np.minimum(np.abs(p.n(0.30, seed=6, octaves=2) - 0.5), np.abs(p.n(0.36, seed=7, octaves=2) - 0.5)) < 0.022
    line = np.maximum(line, net * (zone > 0.63) * 1.0)
    near = blur(line, int(0.05 * p.k))
    rgb = mix(rgb, "SILICATE_DARK", np.clip(np.roll(line, -SS, 0) - line, 0, 1) * 0.4)
    rgb = mix(rgb, "NEAR_BLACK", line * 0.92)
    rgb = mix(rgb, ramp(small, ["GRASS_DARK", "MOSS", "GRASS_DULL"]), (near * 1.5 + 0.8 * (p.n(0.5, seed=8) - 0.5) + 0.35 * f > 0.62) * 0.75)

    # ---- the painted bays: three rows, whole stretches worn away
    white = np.zeros_like(X)
    im = Image.new("L", (X.shape[1], X.shape[0]), 0)
    d = ImageDraw.Draw(im)
    for b in cfg["bays"]:
        way = 1 if b["z1"] > b["z0"] else -1                       # the numbers are read from the lane
        white = np.maximum(white, p.lines([[(b["x0"] + b["w"] * i + 0.03 * np.sin(i * 5), b["z0"] + 0.1 * way), (b["x0"] + b["w"] * i, b["z1"])] for i in range(b["count"] + 1)], 0.105))
        for i in range(b["count"]):
            for k, ch in enumerate(str(i + b["first"])):
                for ln in LETTERS[ch]:
                    d.line([p.px(b["x0"] + b["w"] * (i + 0.5) + way * ((k - 1) * 0.36 + 0.04 + q * 0.28), b["z1"] - way * (0.02 + r * 0.32)) for q, r in ln], fill=255, width=int(0.065 * p.k), joint="curve")
    white = np.maximum(white, np.asarray(im, float) / 255)
    left = 0.50 * p.n(0.22, seed=60) + 0.38 * p.n(0.05, seed=61) + 0.28 * p.n(1.7, seed=62) + 0.20 * f + 0.10 * (vast - 0.4) * (np.abs(X) + np.abs(Z) > 24)
    rgb = mix(rgb, ramp(0.5 + 0.6 * (mid - 0.5) + 0.3 * f, ["SILICATE_DARK", "SILICATE", "WHITEWASH_DARK"]), white * (left < 0.60) * (1 - line) * 0.80)

    # ---- holes down to the stones
    for i, (hx, hz, q) in enumerate(list(HOLES) + [tuple(q) for q in m["holes"]]):
        if misses(box, hx, hz, q * 2.6):
            continue
        e = np.hypot(X - hx, (Z - hz) * 1.2) / q + 0.65 * (p.n(0.28, seed=70 + i) - 0.5)
        rgb = np.where(((e >= 0.86) & (e < 1.0))[..., None], rgb * 0.42, rgb)
        grit = ramp(0.40 + 0.6 * (p.n(0.05, seed=80, octaves=1) - 0.5) + 0.3 * f + 0.2 * (e - 0.5), "COAL MUD SOOT CINDER MORTAR_DARK CONCRETE_DARK".split())
        rgb = np.where((e < 0.86)[..., None], grit, rgb)
        rgb = mix(rgb, "MORTAR_GREY", ((e > 1.0) & (e < 1.9) & (p.n(0.04, seed=81, octaves=1) > 0.86)) * 0.6)

    # ---- oil, and the dark under each car
    for i, (ox, oz, q) in enumerate(OIL + [tuple(q) for q in m["oil"]]):
        if misses(box, ox, oz, q * 2.6):
            continue
        e = np.hypot((X - ox) * 1.15, Z - oz) / q + 0.9 * (p.n(0.26, seed=90 + i) - 0.5)
        rgb = rgb * (1 - 0.68 * ss(1.0, 0.55, e))[..., None]
        rgb = mix(rgb, "NEAR_BLACK", (e < 0.42) * 0.6)
        rgb = rgb * (1 - 0.5 * ((e < 2.0) & (p.n(0.06, seed=99, octaves=1) > 0.80) & (e > 0.9)))[..., None]
    q = m["burnt"]                                                 # the fire: soot thrown wide, tar that boiled, a ring of ash
    if not misses(box, *q["at"], q["r"] * 2):
        e = np.hypot(X - q["at"][0], Z - q["at"][1]) / q["r"] + 0.55 * (p.n(0.7, seed=140) - 0.5) + 0.12 * f
        rgb = rgb * (1 - 0.72 * ss(1.15, 0.45, e))[..., None]
        rgb = mix(rgb, ramp(small, ["CINDER", "MORTAR_GREY", "SILICATE_DARK"]), ((e > 0.62) & (e < 0.95) & (p.n(0.12, seed=141, octaves=2) > 0.60)) * 0.55)
        rgb = mix(rgb, "RUST", ((e < 0.8) & (p.n(0.07, seed=142, octaves=1) > 0.84)) * 0.6)
    for c in cfg["all_cars"]:
        a = np.radians(c["ry"])
        u, v = (X - c["at"][0]) * np.cos(a) - (Z - c["at"][1]) * np.sin(a), (X - c["at"][0]) * np.sin(a) + (Z - c["at"][1]) * np.cos(a)
        rgb = rgb * (1 - 0.42 * ss(0.16, -0.22, np.maximum(np.abs(u) - c["size"][0] / 2, np.abs(v) - c["size"][2] / 2)))[..., None]

    # ---- wheel marks from the gate, mud and leaves swept to the edges
    for i, x in enumerate((4.2, 5.7)):
        d = np.abs(X - x - 0.9 * np.sin(Z * 0.33 + 0.4) - 0.02 * Z)
        rgb = mix(rgb, "MUD", ss(0.16, 0.06, d) * ss(-2.0, 6.0, Z) * (p.n(0.09, 0.05, seed=110 + i) > 0.42) * 0.6)
    depth = grass(cfg, X, Z)
    rim = np.minimum(-depth, np.maximum(in_garage(cfg, X, Z), 0) + 0.15)
    silt = ss(1.0, 0.0, rim) + 0.75 * (p.n(0.7, seed=120) - 0.5) + 0.3 * (small - 0.5) + 0.3 * f
    mud = ramp(0.45 + 0.13 * p.photo("ground_mud", size_m=5.1) + 0.3 * (mid - 0.5) + 0.12 * f, "COAL SOOT MUD WOOD_DARK CINDER DIRT".split())
    rgb = np.where((silt > 0.72)[..., None], mud, mix(rgb, "MUD", ss(0.35, 0.72, silt) * 0.55))
    trunk = 9.0
    for t_ in cfg["things"]["list"]:
        if t_["set"] == "trees":
            trunk = np.minimum(trunk, np.hypot(X - t_["at"][0], Z - t_["at"][1]))
    leaf = p.n(0.045, seed=121, octaves=1) + 0.16 * ss(1.4, 0.0, rim) + 0.10 * (big - 0.5) + 0.20 * ss(6.0, 1.5, trunk)
    leaves = ramp(p.n(0.2, seed=122), ["RUST", "WOOL_DARK", "LOCUST_POD", "VARNISH"])
    rgb = mix(rgb, leaves, (leaf > 1.02) * 0.7)

    # ---- dead grass
    edge = depth + 0.16 * (p.n(0.3, seed=130) - 0.5) + 0.05 * f
    blades = np.maximum(p.n(0.022, 0.16, seed=131, octaves=2), p.n(0.10, 0.026, seed=132, octaves=2))
    g = ramp(0.40 + 0.12 * p.photo("ground_grass_dead", size_m=4.0) + 0.42 * (mid - 0.5) + 0.42 * (blades - 0.55) + 0.12 * f, GRASS)
    g = np.where((p.n(0.8, seed=133) + 0.3 * (small - 0.5) > 0.66)[..., None], mud, g)
    g = mix(g, leaves, (leaf > 1.06) * 0.6)
    gate = ss(3.0, 2.2, np.abs(X - 5.0)) * ss(8.8, 9.4, Z)
    rgb = np.where(((edge > 0) & (gate < 0.5))[..., None], g, rgb)

    # ---- wet ground round the puddles
    for q in cfg["puddles"]:
        if misses(box, *q["at"], 2.2 * max(q["r"])):
            continue
        e = puddle_at(q, X, Z)
        rgb = rgb * (1 - 0.55 * ss(1.45, 1.0, e))[..., None]
        rgb = mix(rgb, "MUD", ((e > 0.95) & (e < 1.12)) * 0.4)
    p.rgb = rgb * 1.04
    return p.done()


def tiles(cfg):
    g = cfg["ground"]
    return [("site_ground_%d%d" % (i, k), (g["corner"][0] + k * g["tile"], g["corner"][1] + i * g["tile"], g["tile"])) for i in range(g["count"][1]) for k in range(g["count"][0])]


def tile_mesh(cfg, box):
    """One tile round its own north-west corner."""
    m, e = cfg["ground"]["cells"], 0.05
    c = np.linspace(0, 1, m + 1)
    X, Z = np.meshgrid(box[0] + c * box[2], box[1] + c * box[2])
    Y = height(cfg, X, Z)
    N = np.stack([(height(cfg, X - e, Z) - height(cfg, X + e, Z)) / (2 * e), np.ones_like(X), (height(cfg, X, Z - e) - height(cfg, X, Z + e)) / (2 * e)], -1)
    N /= np.linalg.norm(N, axis=-1)[..., None]
    v = lambda i, k: (A(X[i, k] - box[0], Y[i, k], Z[i, k] - box[1]), N[i, k], (c[k], c[i]))
    out = []
    for i in range(m):
        for k in range(m):
            out += [v(i, k), v(i, k + 1), v(i + 1, k + 1), v(i, k), v(i + 1, k + 1), v(i + 1, k)]
    return out


def puddles(site):
    """The site's own puddles, each sheet of water round its own middle; in the picture they lie four in a row."""
    k, n = 4, 128
    pic, meshes = sample.puddles({"puddles": site["puddles"]}, n)
    count = len(site["puddles"])
    rows = -(-count // k)
    out = np.zeros((rows * n, k * n, 4))
    for i in range(count):
        out[(i // k) * n:(i // k + 1) * n, (i % k) * n:(i % k + 1) * n] = pic[:, i * n:(i + 1) * n]
    v, sheets = meshes["puddles", "cut"], {}
    for i, q in enumerate(site["puddles"]):
        sheets["puddle%d" % i, "cut"] = [(p - A(q["at"][0], 0, q["at"][1]), nn, ((i % k + t[0] * count - i) / k, (i // k + min(max(t[1], 0.01), 0.99)) / rows)) for p, nn, t in v[i * 6:i * 6 + 6]]
    return out, sheets
