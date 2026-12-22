"""The mud of the allotment sample (#827): one picture for the whole patch, painted by what is there, and its bumpy mesh.

Path, beds, puddle and what stands on the ground come from data/plots/sample.json. The coarse picture round it (skirt) is painted by
the same rules at the same places, so no seam shows. The bumps are only seen; the floor the player walks on is flat.
"""
import numpy as np
from PIL import Image, ImageDraw
from cellar_props_kit import A, mix, n3, ramp, resize, ss, turn

PX, SS = 512, 2


def to_path(x, z, path):
    """Distance to the trodden line, and how far along it."""
    best, far, L = np.full(x.shape, 99.0), np.zeros(x.shape), 0.0
    for a, b in zip(path, path[1:]):
        a, b = np.array(a, float), np.array(b, float)
        n = np.linalg.norm(b - a)
        t = np.clip(((x - a[0]) * (b - a)[0] + (z - a[1]) * (b - a)[1]) / n ** 2, 0, 1)
        d = np.hypot(x - a[0] - t * (b - a)[0], z - a[1] - t * (b - a)[1])
        m = d < best
        best[m], far[m], L = d[m], (L + t * n)[m], L + n
    return best, far


def shape(x, z, cfg):
    """Height of the ground and the masks: bed, path, water."""
    g = cfg["ground"]
    P = np.stack([x, np.zeros_like(x), z], -1)
    wob = lambda s, c: n3(P, c, s) - 0.5
    y = 0.05 * wob(201, 0.9) + 0.03 * wob(202, 0.35)
    bed = np.zeros_like(x)
    for i, (x0, z0, x1, z1) in enumerate(g["beds"]):
        d = np.minimum(np.minimum(x - x0, x1 - x), np.minimum(z - z0, z1 - z))
        m = ss(-0.02, 0.10, d)
        bed = np.maximum(bed, m)
        row = 0.5 + 0.5 * np.cos((z - z0) / (z1 - z0) * 6 * np.pi + 1.5 * wob(203, 0.8))
        y = np.where(m > 0, y * (1 - m) + m * (g["bed_height"] * (0.55 + 0.45 * row) + 0.05 * wob(204 + i, 0.25)), y)
    d, along = to_path(x, z, g["path"])
    path = ss(g["path_width"] * 0.72, g["path_width"] * 0.28, d + 0.5 * wob(206, 0.35))
    y = y - 0.035 * path
    p = g["puddle"]
    q = np.hypot((x - p["at"][0]) / p["r"][0], (z - p["at"][1]) / p["r"][1]) + 0.75 * wob(207, 0.45)
    y = y - 0.10 * ss(1.15, 0.45, q)
    fx, fz = g["patch"][0], g["patch"][1]
    e = np.minimum(np.minimum(x - fx, fx + g["patch"][2] - x), np.minimum(z - fz, fz + g["patch"][2] - z))
    y = y * ss(0.0, 0.7, e) - 0.012
    return y, bed, path, y < p["water"] - 0.002, along, d


def marks(size, box, seed, draw):
    im = Image.new("L", (size, size), 0)
    k = size / box[2]
    draw(ImageDraw.Draw(im), np.random.default_rng(seed), lambda x, z: ((x - box[0]) * k, (z - box[1]) * k), k)
    return np.asarray(im, float) / 255


def paint(cfg, box):
    g, n = cfg["ground"], PX * SS
    c = (np.arange(n) + 0.5) / n * box[2]
    x, z = np.meshgrid(box[0] + c, box[1] + c)
    P = np.stack([x, np.zeros_like(x), z], -1)
    N = lambda s, cell, o=2: n3(P, cell, s, o)
    y, bed, path, water, along, pd = shape(x, z, cfg)
    r = np.random.default_rng(cfg["seed"])
    fine = np.kron(r.random((PX, PX)), np.ones((SS, SS)))      # one value per texel: hard pixels
    clod = N(211, 0.075, 3)
    relief = y + 0.030 * clod + 0.012 * N(212, 0.03, 1)

    # footprints: along the path and a few strays; pressed in, a pale rim pushed up
    def steps(d, r2, at, k):
        L = 0.0
        pts = [np.array(p, float) for p in g["path"]]
        side = 1
        for a, b in zip(pts, pts[1:]):
            t = (b - a) / np.linalg.norm(b - a)
            for s in np.arange(0.1, np.linalg.norm(b - a), 0.33):
                for lane in (0, 1):
                    q = a + t * (s + r2.uniform(-0.1, 0.1)) + np.array([-t[1], t[0]]) * (side * 0.11 + r2.normal(0, 0.14))
                    side = -side
                    an = np.arctan2(t[1], t[0]) + r2.normal(0, 0.22)
                    f = np.array([np.cos(an), np.sin(an)])
                    for off, w in ((0.0, 0.052), (0.05, 0.055), (0.10, 0.05), (-0.09, 0.042)):
                        u, v = at(*(q + f * off))
                        d.ellipse([u - w * k, v - w * k, u + w * k, v + w * k], fill=255)
    foot = marks(n, box, 5, steps)
    relief = relief - 0.028 * foot

    gy, gx = np.gradient(relief, box[2] / n)
    light = np.clip(-0.75 * gx - 0.55 * gy, -0.6, 0.6)         # pushed-up edges catch it, dents stay black
    t = 0.40 + 0.55 * (N(213, 1.3, 3) - 0.5) + 0.42 * (clod - 0.5) + 0.26 * (fine - 0.5) + 0.55 * light
    rgb = ramp(t, "COAL GUARD_BOOTS MUD SOOT ROBINIA_BARK CINDER MORTAR_DARK".split())
    # beds: blacker, fat furrows, rotted stalks
    rgb = mix(rgb, ramp(t - 0.06, "COAL GUARD_BOOTS MUD SOOT ROBINIA_BARK WOOD_DARK".split()), bed)
    # path: trodden to grey-brown clay
    clay = ramp(t - 0.02 + 0.55 * (N(222, 0.45, 3) - 0.5) + 0.25 * (fine - 0.5) - 0.16 * foot, "ROBINIA_BARK MORTAR_DARK DIRT CONCRETE_DARK SILICATE_DARK".split())
    rgb = mix(rgb, clay, path * (0.55 + 0.45 * N(214, 0.4)))
    rgb = mix(rgb, "GUARD_BOOTS", foot * path * 0.45)

    # dead grass, matted: short strokes in bunches away from path and beds
    out = (1 - path) * (1 - bed)
    turf = ss(0.52, 0.74, N(215, 0.9, 3) + 0.10 * ss(1.0, 3.0, pd)) * out

    def blades(d, r2, at, k):
        m = int(box[2] ** 2 * (130 if box[2] < 20 else 60))
        for px, pz, a, L in zip(r2.uniform(box[0], box[0] + box[2], m), r2.uniform(box[1], box[1] + box[2], m), r2.normal(0.7, 0.9, m), r2.uniform(0.06, 0.20, m)):
            d.line([at(px, pz), at(px + L * np.cos(a), pz + L * np.sin(a))], fill=int(r2.integers(90, 255)), width=max(1, int(0.022 * k)))
    b = marks(n, box, 7, blades)
    grass = ramp(b + 0.25 * (N(216, 0.5) - 0.5), "GUARD_BOOTS WOOD_DARK ROBINIA_BARK WOOD CINDER WOOL_DARK".split())
    rgb = mix(rgb, "WOOD_DARK", turf * 0.35)
    rgb = mix(rgb, grass, (b > 0.3) * ss(0.25, 0.6, turf + 0.3 * (fine - 0.5)) * 0.9)

    # leaves: thick under the tree and blown against fence and shed, a few everywhere
    tr, sh = cfg["tree"]["at"], cfg["shed"]
    f0, f1 = cfg["fence"]["posts"][0]["at"], cfg["fence"]["posts"][-1]["at"]
    near = lambda q, s: np.exp(-((x - q[0]) ** 2 + (z - q[1]) ** 2) / s ** 2)
    pile = 0.9 * near(tr, 1.7) + 0.35 * near((tr[0] - 1.0, tr[1] + 0.8), 1.6)
    pile = pile + 0.7 * np.exp(-((z - (f0[1] + f1[1]) / 2) / 0.35) ** 2) * (x > f0[0]) * (x < f1[0] + 0.6) + 0.10

    def leaves(d, r2, at, k):
        m = int(box[2] ** 2 * 55)
        for px, pz, a in zip(r2.uniform(box[0], box[0] + box[2], m), r2.uniform(box[1], box[1] + box[2], m), r2.uniform(0, 3.1, m)):
            q = turn(0, np.degrees(a), 0)
            pts = [q @ A(*v) for v in ((-0.040, 0, 0), (0, 0, -0.024), (0.045, 0, 0), (0, 0, 0.024))]
            d.polygon([at(px + v[0], pz + v[2]) for v in pts], fill=int(r2.integers(60, 255)))
    lf = marks(n, box, 9, leaves)
    m = (lf > 0.2) & (pile * 1.15 + 0.5 * (N(217, 0.3) - 0.5) > lf * 0.62 + 0.10) & ~water
    rgb = mix(rgb, "COAL", (np.roll(np.roll(m, 2, 0), 2, 1) & ~m) * 0.5)
    rgb = mix(rgb, ramp((lf * 7.3) % 1, "BRICK_SOOT RUST WOOD VARNISH WOOL_DARK STRAW WOOD_DARK".split()), m * 0.92)

    # stones and bits of brick trodden into the path
    chip = (N(218, 0.045, 1) > 0.86) * ss(0.2, 0.8, path + 0.3 * N(219, 1.0))
    rgb = mix(rgb, ramp(fine, ["CONCRETE_DARK", "SILICATE_DARK", "BRICK_SOOT"]), chip * 0.85)

    # wet ring and the water itself: the night sky in it, scum and leaves at the rim
    p = g["puddle"]
    q = np.hypot((x - p["at"][0]) / p["r"][0], (z - p["at"][1]) / p["r"][1])
    rgb = rgb * (1 - 0.42 * ss(1.7, 0.9, q + 0.6 * (N(207, 0.45) - 0.5)))[..., None]
    # damp black under everything that stands here
    dark = np.zeros_like(x)
    B = turn(0, sh["ry"], 0)
    lx = (x - sh["at"][0]) * B[0, 0] + (z - sh["at"][1]) * B[2, 0]
    lz = (x - sh["at"][0]) * B[0, 2] + (z - sh["at"][1]) * B[2, 2]
    d = np.hypot(np.maximum(np.abs(lx) - sh["size"][0] / 2, 0), np.maximum(np.abs(lz) - sh["size"][1] / 2, 0))
    dark = np.maximum(dark, ss(0.42, 0.0, d + 0.25 * (N(220, 0.2) - 0.5)))
    drip = ss(0.10, 0.02, np.abs(lx - sh["size"][0] / 2 - sh["overhang"])) * (np.abs(lz) < sh["size"][1] / 2 + 0.2)   # the drip line of the roof
    rgb = mix(rgb, "MORTAR_DARK", drip * (N(221, 0.08) > 0.5) * 0.6)
    dark = np.maximum(dark, ss(0.55, 0.12, np.hypot(x - tr[0], z - tr[1])))
    tub = cfg["bathtub"]
    dark = np.maximum(dark, ss(1.0, 0.45, np.hypot((x - tub["at"][0]) * 0.8, (z - tub["at"][1]) * 1.4)))
    rgb = rgb * (1 - 0.55 * dark)[..., None]
    rgb = np.clip(rgb * 1.6, 0, 1)
    return np.dstack([resize(rgb[..., i], PX, PX, Image.BOX) for i in range(3)])


def water(cfg):
    """The puddle: its own small picture, nearly black, broken cold streaks of sky, scum along the shore."""
    p = cfg["ground"]["puddle"]
    w, h, n = p["r"][0] * 3.0, p["r"][1] * 3.0, 64
    x, z = np.meshgrid(p["at"][0] - w / 2 + (np.arange(n) + 0.5) / n * w, p["at"][1] - h / 2 + (np.arange(n) + 0.5) / n * h)
    P = np.stack([x, np.zeros_like(x), z], -1)
    y = shape(x, z, cfg)[0]
    fine = np.random.default_rng(3).random((n, n))
    t = 0.52 + 0.8 * (n3(P, (0.5, 1, 0.10), 231, 3) - 0.5) + 0.12 * (fine - 0.5)
    rgb = ramp(t, "COAL DITCH_WATER GUARD_BOOTS FLOOR_DARK GLASS_DIRTY ETERNIT_DARK".split())
    shore = ss(-0.030, 0.0, y - p["water"])
    rgb = mix(rgb, "MUD", shore * 0.8)
    rgb = mix(rgb, ramp(fine, ["BRICK_SOOT", "WOOL_DARK", "RUST"]), (n3(P, 0.07, 232) > 0.80) * 0.9)
    return rgb, (p["at"][0], p["at"][1], w, h)


def bake(cfg):
    g = cfg["ground"]
    bx, bz, bs = g["patch"]
    m, meshes = g["cells"], {}
    c = np.linspace(0, 1, m + 1)
    X, Z = np.meshgrid(bx + c * bs, bz + c * bs)
    Y = shape(X, Z, cfg)[0]
    e = 0.05
    nx = (shape(X - e, Z, cfg)[0] - shape(X + e, Z, cfg)[0]) / (2 * e)
    nz = (shape(X, Z - e, cfg)[0] - shape(X, Z + e, cfg)[0]) / (2 * e)
    nr = np.stack([nx, np.ones_like(nx), nz], -1)
    nr /= np.linalg.norm(nr, axis=-1)[..., None]
    v = lambda i, k: (A(X[i, k], Y[i, k], Z[i, k]), nr[i, k], (c[k], c[i]))
    tri = []
    for i in range(m):
        for k in range(m):
            a, b, d, f = v(i, k), v(i, k + 1), v(i + 1, k + 1), v(i + 1, k)
            tri += [a, b, d, a, d, f] if (i + k) % 2 else [a, b, f, b, d, f]
    meshes["ground", "solid"] = tri
    sx, sz, s = g["skirt"]
    up, tri = A(0, 1, 0), []
    xs, zs = [sx, bx, bx + bs, sx + s], [sz, bz, bz + bs, sz + s]
    w = lambda x, z: (A(x, -0.012, z), up, ((x - sx) / s, (z - sz) / s))
    for i in range(3):
        for k in range(3):
            if (i, k) != (1, 1):
                a, b, d, f = w(xs[k], zs[i]), w(xs[k + 1], zs[i]), w(xs[k + 1], zs[i + 1]), w(xs[k], zs[i + 1])
                tri += [a, b, d, a, d, f]
    meshes["skirt", "solid"] = tri
    pic, (cx, cz, pw, ph) = water(cfg)
    u = lambda a, b: (A(cx + a * pw, g["puddle"]["water"], cz + b * ph), up, (a + 0.5, b + 0.5))
    a, b, d, f = u(-0.5, -0.5), u(0.5, -0.5), u(0.5, 0.5), u(-0.5, 0.5)
    meshes["puddle", "solid"] = [a, b, d, a, d, f]
    return {"ground": paint(cfg, g["patch"]), "skirt": paint(cfg, g["skirt"]), "puddle": pic}, meshes
