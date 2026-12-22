"""The mud of the whole allotment garden (#828): the sample's ground recipe (plots_ground.py), but for many paths, beds and puddles, and
cut into tiles of 512 px. Everything is painted by where it lies in the garden (never by tile), so no seam and no repeat shows.

Numbers: data/plots/site.json. The bumps are only seen; the floor the player walks on is flat.
"""
import numpy as np
from PIL import Image
from cellar_props_kit import A, mix, n3, ramp, resize, ss, turn
from plots_ground import PX, SS, marks, to_path


def bodies(cfg):
    """What stands on the ground: [x, z, half w, half d, ry] of everything with a collider."""
    out = []
    for t in cfg["things"]:
        b = t.get("body")
        if not b:
            continue
        B = turn(0, t.get("ry", 0), 0)
        o = B @ A(b.get("off", [0, 0])[0], 0, b.get("off", [0, 0])[1])
        half = [b["box"][0] / 2, b["box"][2] / 2] if "box" in b else [b["post"][0] * 0.8] * 2
        out.append((t["at"][0] + o[0], t["at"][1] + o[2], half[0], half[1], t.get("ry", 0) + b.get("ry", 0)))
    return out


def near(box, x0, z0, x1, z1, by=2.5):
    return x1 > box[0] - by and x0 < box[0] + box[2] + by and z1 > box[1] - by and z0 < box[1] + box[2] + by


def path_mask(x, z, cfg, wob):
    m, dist = np.zeros_like(x), np.full(x.shape, 99.0)
    box = (x.min(), z.min(), max(x.max() - x.min(), z.max() - z.min()))
    for p in cfg["paths"]:
        q = np.array(p["pts"], float)
        if not near(box, q[:, 0].min(), q[:, 1].min(), q[:, 0].max(), q[:, 1].max()):
            continue
        d, along = to_path(x, z, p["pts"])
        k = ss(p["w"] * 0.72, p["w"] * 0.28, d + 0.5 * wob)
        if "fade" in p:                                        # nobody walked on from here: the grass takes the path back
            k = k * ss(p["fade"][1], p["fade"][0], along + 6 * wob)
        m = np.maximum(m, k)
        dist = np.minimum(dist, d - p["w"] / 2)
    for s in cfg["spots"]:
        q = np.hypot((x - s["at"][0]) / s["r"][0], (z - s["at"][1]) / s["r"][1])
        m = np.maximum(m, 0.85 * ss(1.15, 0.6, q + 0.9 * wob))
        dist = np.minimum(dist, (q - 1) * min(s["r"]))
    return m, dist


def shape(x, z, cfg):
    """Height of the ground and the masks: bed, path, cleared plot, water, wetness."""
    g = cfg["ground"]
    P = np.stack([x, np.zeros_like(x), z], -1)
    wob = lambda s, c: n3(P, c, s) - 0.5
    y = 0.05 * wob(201, 0.9) + 0.03 * wob(202, 0.35)
    f = cfg["flat"]["rect"]
    flat = ss(-0.5, 0.35, np.minimum(np.minimum(x - f[0], f[2] - x), np.minimum(z - f[1], f[3] - z)) + 0.8 * wob(209, 0.6))
    y = y * (1 - 0.75 * flat)
    bed = np.zeros_like(x)
    box = (x.min(), z.min(), max(x.max() - x.min(), z.max() - z.min()))
    for i, (x0, z0, x1, z1) in enumerate(cfg["beds"]):
        if not near(box, x0, z0, x1, z1):
            continue
        r = np.random.default_rng(cfg["seed"] + i)
        d = np.minimum(np.minimum(x - x0, x1 - x), np.minimum(z - z0, z1 - z))
        m = ss(-0.02, 0.10, d)
        bed = np.maximum(bed, m)
        row = 0.5 + 0.5 * np.cos((z - z0) / (z1 - z0) * r.choice([4, 6, 6]) * np.pi + 1.5 * wob(203, 0.8))
        high = g["bed_height"] * r.uniform(0.6, 1.05)          # some have sunk almost flat
        y = np.where(m > 0, y * (1 - m) + m * (high * (0.55 + 0.45 * row) + 0.05 * wob(204, 0.25)), y)
    path, pd = path_mask(x, z, cfg, wob(206, 0.35))
    y = y - 0.035 * path * (1 - bed)
    wet = np.full(x.shape, 9.0)
    for p in cfg["puddles"]:
        q = np.hypot((x - p["at"][0]) / p["r"][0], (z - p["at"][1]) / p["r"][1]) + 0.75 * wob(207, 0.45)
        rim = ss(1.05, 1.30, q) * ss(2.9, 2.3, q)              # on a trodden path the water would spread to the edge of its picture (#949)
        y = y + (np.maximum(y, -0.016) - y) * rim
        y = y - 0.10 * ss(1.15, 0.45, q)
        wet = np.minimum(wet, q)
    a, b = g["corner"], g["tile"]
    e = np.minimum(np.minimum(x - a[0], a[0] + b * g["count"][0] - x), np.minimum(z - a[1], a[1] + b * g["count"][1] - z))
    return y * ss(0.0, 0.9, e) - 0.012, bed, path, flat, y - 0.012 < cfg["water"] - 0.002, wet, pd


def scatter(cfg, per_m2, seed, box, margin=0.3):
    """The same leaves and blades whichever tile asks: drawn for the whole garden, then those near this box."""
    r = np.random.default_rng(seed)
    X0, Z0, S = cfg["ground"]["skirt"]
    m = int(S * S * per_m2)
    q = np.stack([r.uniform(X0, X0 + S, m), r.uniform(Z0, Z0 + S, m), r.random(m), r.random(m), r.random(m)], 1)
    k = (q[:, 0] > box[0] - margin) & (q[:, 0] < box[0] + box[2] + margin) & (q[:, 1] > box[1] - margin) & (q[:, 1] < box[1] + box[2] + margin)
    return q[k]


def paint(cfg, box):
    n = PX * SS
    c = (np.arange(n) + 0.5) / n * box[2]
    x, z = np.meshgrid(box[0] + c, box[1] + c)
    P = np.stack([x, np.zeros_like(x), z], -1)
    N = lambda s, cell, o=2: n3(P, cell, s, o)
    y, bed, path, flat, water, wet, pd = shape(x, z, cfg)
    coarse = box[2] > 20
    fine = np.kron(np.random.default_rng(int(9000 + box[0] * 7 + box[1] * 131)).random((PX, PX)), np.ones((SS, SS)))
    clod = N(211, 0.075, 3)
    relief = y + 0.030 * clod * (1 - 0.4 * flat) + 0.012 * N(212, 0.03, 1)

    def steps(d, _, at, k):
        """Footprints: along every path, two lanes; round the well and on the bare ground they go every way."""
        for i, p in enumerate(cfg["paths"]):
            r2, side = np.random.default_rng(cfg["seed"] * 3 + i), 1
            pts = [np.array(q, float) for q in p["pts"]]
            prints = []
            for a, b in zip(pts, pts[1:]):
                t = (b - a) / np.linalg.norm(b - a)
                for s in np.arange(0.1, np.linalg.norm(b - a), 0.33 if p["w"] < 1.5 else 0.24):
                    for lane in (0, 1):
                        q = a + t * (s + r2.uniform(-0.1, 0.1)) + np.array([-t[1], t[0]]) * (side * 0.11 + r2.normal(0, 0.15 * p["w"]))
                        side = -side
                        prints.append((q, np.arctan2(t[1], t[0]) + r2.normal(0, 0.22)))
            stamp(d, prints, at, k)
        r2 = np.random.default_rng(cfg["seed"] * 5)
        for s in cfg["spots"]:
            stamp(d, [(np.array([s["at"][0] + r2.normal(0, 0.42) * s["r"][0], s["at"][1] + r2.normal(0, 0.42) * s["r"][1]]), r2.uniform(0, 6.3)) for _ in range(int(14 * s["r"][0] * s["r"][1]))], at, k)

    def stamp(d, prints, at, k):
        for q, an in prints:
            if not (box[0] - 0.3 < q[0] < box[0] + box[2] + 0.3 and box[1] - 0.3 < q[1] < box[1] + box[2] + 0.3):
                continue
            f = np.array([np.cos(an), np.sin(an)])
            for off, w in ((0.0, 0.052), (0.05, 0.055), (0.10, 0.05), (-0.09, 0.042)):
                u, v = at(*(q + f * off))
                d.ellipse([u - w * k, v - w * k, u + w * k, v + w * k], fill=255)
    foot = marks(n, box, 5, steps)
    relief = relief - 0.028 * foot
    gy, gx = np.gradient(relief, box[2] / n)
    light = np.clip(-0.75 * gx - 0.55 * gy, -0.6, 0.6)
    broad = N(224, 7.0, 3) - 0.5                               # one end of the garden is wetter and blacker than the other
    t = 0.40 + 0.55 * (N(213, 1.3, 3) - 0.5) + 0.30 * broad + 0.42 * (clod - 0.5) + 0.26 * (fine - 0.5) + 0.55 * light
    rgb = ramp(t, "COAL GUARD_BOOTS MUD SOOT ROBINIA_BARK CINDER MORTAR_DARK".split())
    rgb = mix(rgb, ramp(t - 0.06, "COAL GUARD_BOOTS MUD SOOT ROBINIA_BARK WOOD_DARK".split()), bed)
    # the cleared plot: scraped earth, paler, with the marks of a rake across it
    rake = 0.10 * np.sin((x * 0.96 + z * 0.28) * 34 + 5 * N(225, 0.7)) * (N(226, 0.5) > 0.42)
    rgb = mix(rgb, ramp(t + rake + 0.10, "GUARD_BOOTS MUD SOOT ROBINIA_BARK CINDER MORTAR_DARK DIRT".split()), flat * 0.85)
    clay = ramp(t - 0.02 + 0.55 * (N(222, 0.45, 3) - 0.5) + 0.25 * (fine - 0.5) - 0.16 * foot, "ROBINIA_BARK MORTAR_DARK DIRT CONCRETE_DARK SILICATE_DARK".split())
    worn = path * (1 - bed)
    rgb = mix(rgb, clay, worn * (0.55 + 0.45 * N(214, 0.4)))
    rgb = mix(rgb, "GUARD_BOOTS", foot * worn * 0.45)

    # dead grass, matted: thick along the edges of the plots and by the fence, none on paths, beds and the cleared plot
    out = (1 - path) * (1 - bed) * (1 - 0.8 * flat)
    hx, hz = cfg["fence"]["half"]
    rim = np.minimum(np.abs(np.abs(x) - hx) + 9 * (np.abs(z) > hz + 0.6), np.abs(np.abs(z) - hz) + 9 * (np.abs(x) > hx + 0.6))
    outside = ss(-0.3, 1.2, np.maximum(np.abs(x) - hx, np.abs(z) - hz))
    turf = ss(0.50, 0.74, N(215, 0.9, 3) + 0.10 * ss(0.4, 2.4, pd) + 0.10 * broad + 0.16 * ss(1.3, 0.2, rim) + 0.12 * outside) * out

    def blades(d, _, at, k):
        for px, pz, a, L, v in scatter(cfg, 130 if not coarse else 9, 7, box):
            a, L = 0.7 + 1.55 * (a - 0.5) * 2, 0.06 + 0.14 * L
            d.line([at(px, pz), at(px + L * np.cos(a), pz + L * np.sin(a))], fill=int(90 + 165 * v), width=max(1, int(0.022 * k)))
    b = marks(n, box, 7, blades)
    grass = ramp(b + 0.25 * (N(216, 0.5) - 0.5), "GUARD_BOOTS WOOD_DARK ROBINIA_BARK WOOD CINDER WOOL_DARK".split())
    rgb = mix(rgb, "WOOD_DARK", turf * 0.35)
    rgb = mix(rgb, grass, (b > 0.3) * ss(0.25, 0.6, turf + 0.3 * (fine - 0.5)) * 0.9)

    # leaves: under the trees, blown against the fence, thick under the wood outside, a few everywhere
    pile = 0.10 + 0.55 * np.exp(-(rim / 0.4) ** 2) * (N(227, 2.2) > 0.42) + 0.35 * outside
    for t2 in cfg["things"]:
        if t2["set"] in ("trees", "yard"):
            o = t2.get("body", {}).get("off", [0, 0])
            pile = pile + 0.85 * np.exp(-((x - t2["at"][0] - o[0]) ** 2 + (z - t2["at"][1] - o[1]) ** 2) / 1.8 ** 2)

    def leaves(d, _, at, k):
        for px, pz, a, v, _u in scatter(cfg, 55 if not coarse else 5, 9, box):
            q = turn(0, a * 180, 0)
            pts = [q @ A(*w) for w in ((-0.040, 0, 0), (0, 0, -0.024), (0.045, 0, 0), (0, 0, 0.024))]
            d.polygon([at(px + w[0], pz + w[2]) for w in pts], fill=int(60 + 195 * v))
    lf = marks(n, box, 9, leaves)
    m = (lf > 0.2) & (pile * 1.15 + 0.5 * (N(217, 0.3) - 0.5) > lf * 0.62 + 0.10) & ~water
    rgb = mix(rgb, "COAL", (np.roll(np.roll(m, 2, 0), 2, 1) & ~m) * 0.5)
    rgb = mix(rgb, ramp((lf * 7.3) % 1, "BRICK_SOOT RUST WOOD VARNISH WOOL_DARK STRAW WOOD_DARK".split()), m * 0.92)
    chip = (N(218, 0.045, 1) > 0.86) * ss(0.2, 0.8, path + 0.3 * N(219, 1.0) + 0.35 * flat)
    rgb = mix(rgb, ramp(fine, ["CONCRETE_DARK", "SILICATE_DARK", "BRICK_SOOT"]), chip * 0.85)
    rgb = rgb * (1 - 0.42 * ss(1.7, 0.9, wet))[..., None]

    # damp black under everything that stands here
    dark = np.zeros_like(x)
    for bx, bz, hw, hd, ry in bodies(cfg):
        reach = max(hw, hd) + 1
        if not near(box, bx - reach, bz - reach, bx + reach, bz + reach, 0):
            continue
        B = turn(0, ry, 0)
        lx, lz = (x - bx) * B[0, 0] + (z - bz) * B[2, 0], (x - bx) * B[0, 2] + (z - bz) * B[2, 2]
        d = np.hypot(np.maximum(np.abs(lx) - hw, 0), np.maximum(np.abs(lz) - hd, 0))
        dark = np.maximum(dark, ss(0.42, 0.0, d + 0.25 * (N(220, 0.2) - 0.5)))
    rgb = rgb * (1 - 0.55 * dark)[..., None]
    rgb = np.clip(rgb * 1.6, 0, 1)
    return np.dstack([resize(rgb[..., i], PX, PX, Image.BOX) for i in range(3)])


def water(cfg):
    """All puddles side by side in one picture, 64 px each: the sample's black water, streaks of cold sky, scum at the shore."""
    n, pics = 64, []
    for i, p in enumerate(cfg["puddles"]):
        w, h = p["r"][0] * 3.2, p["r"][1] * 3.2
        x, z = np.meshgrid(p["at"][0] - w / 2 + (np.arange(n) + 0.5) / n * w, p["at"][1] - h / 2 + (np.arange(n) + 0.5) / n * h)
        P = np.stack([x, np.zeros_like(x), z], -1)
        y = shape(x, z, cfg)[0]
        fine = np.random.default_rng(3 + i).random((n, n))
        t = 0.52 + 0.8 * (n3(P, (0.5, 1, 0.10), 231, 3) - 0.5) + 0.12 * (fine - 0.5)
        rgb = ramp(t, "COAL DITCH_WATER FLOOR_DARK GLASS_DIRTY FLOOR_DARK ETERNIT_DARK ETERNIT".split())
        rgb = mix(rgb, "MUD", ss(-0.030, 0.0, y - cfg["water"]) * 0.8)
        pics.append(mix(rgb, ramp(fine, ["BRICK_SOOT", "WOOL_DARK", "RUST"]), (n3(P, 0.07, 232) > 0.80) * 0.9))
    return np.concatenate(pics, 1)


def tile_box(cfg, i, k):
    g = cfg["ground"]
    return (g["corner"][0] + k * g["tile"], g["corner"][1] + i * g["tile"], g["tile"])


def tile_mesh(cfg, box):
    """Bumpy ground of one tile, counted from its own middle."""
    m = cfg["ground"]["cells"]
    c = np.linspace(0, 1, m + 1)
    X, Z = np.meshgrid(box[0] + c * box[2], box[1] + c * box[2])
    e, h = 0.05, lambda x, z: shape(x, z, cfg)[0]
    Y = h(X, Z)
    nr = np.stack([(h(X - e, Z) - h(X + e, Z)) / (2 * e), np.ones_like(X), (h(X, Z - e) - h(X, Z + e)) / (2 * e)], -1)
    nr /= np.linalg.norm(nr, axis=-1)[..., None]
    mx, mz = box[0] + box[2] / 2, box[1] + box[2] / 2
    v = lambda i, k: (A(X[i, k] - mx, Y[i, k], Z[i, k] - mz), nr[i, k], (c[k], c[i]))
    tri = []
    for i in range(m):
        for k in range(m):
            a, b, d, f = v(i, k), v(i, k + 1), v(i + 1, k + 1), v(i + 1, k)
            tri += [a, b, d, a, d, f] if (i + k) % 2 else [a, b, f, b, d, f]
    return tri
