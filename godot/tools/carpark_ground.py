"""The ground of the night car park (#860): 30 x 20 m of old asphalt painted as ONE picture (cut into tiles of 10 m so that each stays at 512 px), its
puddles, and the far panel blocks on flat cards. Places: data/carpark/sample.json. Detail from pictures already in this repo that were baked from our own
photos (textures/photo/ground_*, see bake_photo_ground.py). Colours: the palette only.
"""
import numpy as np
from cellar_props_kit import mix, n3, ramp, ss, unit
from bake_cellar_wall import blur
from pgr_wall import SS, Pic

A = lambda *v: np.array(v, float)
ROAD = "NEAR_BLACK COAL TAR ASPHALT CONCRETE_DARK SILICATE_DARK".split()
GRASS = "SOOT MUD GRASS_DARK GRASS_DULL DIRT STRAW".split()
# mended places: middle, half size, turn
PATCHES = [(-1.6, 4.6, 1.7, 0.9, 0.10), (3.9, 3.4, 0.8, 1.9, -0.06), (8.6, 1.5, 1.3, 1.0, 0.18), (-6.9, -2.2, 0.9, 1.4, 0.05), (12.4, 4.4, 0.7, 1.1, -0.12),
           (0.3, -0.4, 2.3, 0.45, 0.03), (5.6, 8.8, 1.9, 0.7, 0.02), (-4.2, 7.6, 1.2, 1.2, 0.3)]
HOLES = [(-2.9, 1.0, 0.62), (4.7, 5.6, 0.75), (9.9, -1.3, 0.45), (-7.9, 5.0, 0.55), (1.6, 7.9, 0.5), (13.2, 1.9, 0.5)]


def puddle_at(p, X, Z):
    """0 in the middle .. 1 at the shore of a puddle, ragged."""
    c, s = np.cos(p["turn"]), np.sin(p["turn"])
    dx, dz = X - p["at"][0], Z - p["at"][1]
    P = np.stack([X, Z, np.zeros_like(X)], -1)
    return np.hypot((dx * c + dz * s) / p["r"][0], (dz * c - dx * s) / p["r"][1]) + 0.75 * (n3(P, 0.55, 401, 3) - 0.5) + 0.20 * (n3(P, 0.12, 402) - 0.5)


def height(cfg, X, Z):
    a = cfg["ground"]["asphalt"]
    P = np.stack([X, Z, np.zeros_like(X)], -1)
    h = 0.012 * (n3(P, 2.6, 403) - 0.5)
    out = ss(0.0, 0.35, np.maximum(np.maximum(a[0] - X, X - a[2]), np.maximum(a[1] - Z, Z - a[3])))
    return h + out * (0.055 + 0.05 * (n3(P, 0.8, 404) - 0.5)) - 0.004


def misses(box, x, z, reach):
    """This tile is too far from a small thing to show any of it."""
    return x + reach < box[0] or x - reach > box[0] + box[2] or z + reach < box[1] or z - reach > box[1] + box[2]


def cars(cfg):
    for c in cfg["cars"].values():
        if isinstance(c, dict):
            yield c


def paint(cfg, box, n=512):
    x0, z0, size = box
    p = Pic(n, n, n / size, x0, z0, cfg["seed"], up=False)
    X, Z, f = p.X, p.Y, p.fine - 0.5
    big, mid, small = p.n(2.6, seed=1), p.n(0.6, seed=2), p.n(0.10, seed=3)

    # ---- asphalt: grey with age, stones showing where the tar has gone, smoother and darker where cars turn
    old = p.photo("ground_asphalt_worn", size_m=5.3) * 0.6 + p.photo("ground_asphalt", size_m=3.7, turn=0.7) * 0.4
    stones = p.n(0.034, seed=4, octaves=1)
    t = 0.56 + 0.30 * (big - 0.5) + 0.18 * (mid - 0.5) + 0.030 * old + 0.045 * f + 0.07 * (stones > 0.80) - 0.06 * (stones < 0.18)
    lane = ss(1.6, 0.4, np.abs(X - 5.0 - 1.1 * np.sin(Z * 0.5))) * ss(-1.0, 3.0, Z) + ss(1.4, 0.3, np.abs(Z + 0.4 - 0.5 * np.sin(X * 0.45)))
    t = t - 0.09 * np.clip(lane, 0, 1)
    rgb = ramp(t, ROAD)

    # ---- mended places: newer, blacker, a proud edge of tar
    for i, (cx, cz, hx, hz, a) in enumerate(PATCHES):
        if misses(box, cx, cz, max(hx, hz) + 1.0):
            continue
        u, v = (X - cx) * np.cos(a) + (Z - cz) * np.sin(a), (Z - cz) * np.cos(a) - (X - cx) * np.sin(a)
        d = np.minimum(hx - np.abs(u), hz - np.abs(v)) + 0.10 * (p.n(0.25, seed=10 + i) - 0.5)
        new = ramp(0.40 + 0.05 * (i % 3) + 0.25 * (mid - 0.5) + 0.03 * old + 0.05 * f + 0.05 * (stones > 0.78), ROAD)
        rgb = np.where((d > 0)[..., None], new, rgb)
        rgb = mix(rgb, "NEAR_BLACK", (np.abs(d) < 0.030) * (0.4 + 0.6 * (small > 0.4)))

    # ---- cracks: long ones across the lot, and nets of small ones where the ground gave way
    runs = [p.crack(a, b, 0.55, 0.12, 20 + i) for i, (a, b) in enumerate((
        ((-9.8, -0.6), (14.6, 1.4)), ((-4.4, -7.5), (-2.6, 9.6)), ((8.2, -7.5), (9.4, 9.6)), ((-9.8, 5.6), (4.0, 4.2)), ((2.6, -1.0), (14.6, -3.0)),
        ((-7.0, -7.5), (-6.0, 0.0)), ((12.5, 0.4), (13.6, 9.6)), ((0.5, 2.4), (1.6, 9.6)), ((-0.5, -7.4), (1.8, -1.0)), ((4.2, -7.5), (4.9, -0.6))))]
    side = [p.crack(ln[k], (ln[k][0] + dx, ln[k][1] + dz), 0.3, 0.08, 40 + i) for i, (ln, k, dx, dz) in enumerate(
        (ln, int(len(ln) * q), 1.9 * np.cos(i * 2.4 + q * 9), 1.9 * np.sin(i * 2.4 + q * 9)) for i, ln in enumerate(runs) for q in (0.2, 0.45, 0.72))]
    line = np.maximum(p.lines(runs, 0.040), p.lines(side, 0.024))
    zone = p.n(2.1, seed=5)
    net = np.minimum(np.abs(p.n(0.30, seed=6, octaves=2) - 0.5), np.abs(p.n(0.36, seed=7, octaves=2) - 0.5)) < 0.022
    line = np.maximum(line, net * (zone > 0.63) * 1.0)
    near = blur(line, int(0.05 * p.k))
    rgb = mix(rgb, "SILICATE_DARK", np.clip(np.roll(line, -SS, 0) - line, 0, 1) * 0.4)
    rgb = mix(rgb, "NEAR_BLACK", line * 0.92)
    rgb = mix(rgb, ramp(small, ["GRASS_DARK", "MOSS", "GRASS_DULL"]), (near * 1.5 + 0.8 * (p.n(0.5, seed=8) - 0.5) + 0.35 * f > 0.62) * 0.75)

    # ---- the painted bays, worn off where the wheels go
    b = cfg["bays"]
    ls = [[(b["x0"] + b["w"] * i + 0.03 * np.sin(i * 5), b["z0"] + 0.1), (b["x0"] + b["w"] * i, b["z1"])] for i in range(b["count"] + 1)]
    white = p.lines(ls, 0.105)
    from PIL import Image, ImageDraw
    from cellar_props_kit import LETTERS
    im = Image.new("L", (X.shape[1], X.shape[0]), 0)
    d = ImageDraw.Draw(im)
    for i in range(b["count"]):                                    # a number at the mouth of each, read as you come from the gate
        for k, ch in enumerate(str(i + 21)):
            for ln in LETTERS[ch]:
                d.line([p.px(b["x0"] + b["w"] * (i + 0.5) + (k - 1) * 0.36 + 0.04 + q * 0.28, b["z1"] - 0.02 - (r - 0.0) * 0.32) for q, r in ln], fill=255, width=int(0.065 * p.k), joint="curve")
    white = np.maximum(white, np.asarray(im, float) / 255)
    left = 0.50 * p.n(0.22, seed=60) + 0.38 * p.n(0.05, seed=61) + 0.28 * p.n(1.7, seed=62) + 0.20 * f
    rgb = mix(rgb, ramp(0.5 + 0.6 * (mid - 0.5) + 0.3 * f, ["SILICATE_DARK", "SILICATE", "WHITEWASH_DARK"]), white * (left < 0.60) * (1 - line) * 0.80)

    # ---- holes down to the stones, some loose grit thrown round them
    for i, (hx, hz, q) in enumerate(HOLES):
        if misses(box, hx, hz, q * 2.6):
            continue
        e = np.hypot(X - hx, (Z - hz) * 1.2) / q + 0.65 * (p.n(0.28, seed=70 + i) - 0.5)
        rgb = np.where(((e >= 0.86) & (e < 1.0))[..., None], rgb * 0.42, rgb)
        grit = ramp(0.40 + 0.6 * (p.n(0.05, seed=80, octaves=1) - 0.5) + 0.3 * f + 0.2 * (e - 0.5), "COAL MUD SOOT CINDER MORTAR_DARK CONCRETE_DARK".split())
        rgb = np.where((e < 0.86)[..., None], grit, rgb)
        rgb = mix(rgb, "MORTAR_GREY", ((e > 1.0) & (e < 1.9) & (p.n(0.04, seed=81, octaves=1) > 0.86)) * 0.6)

    # ---- oil: under every engine, in the empty bays, a trail of drips
    spots = [(b["x0"] + b["w"] * (i + 0.5) + dx, dz, q) for i, (dx, dz, q) in enumerate(((0.15, -6.0, 0.50), (0.1, -3.9, 0.62), (-0.2, -5.9, 0.68), (0.0, -6.8, 0.55), (0.25, -5.6, 0.42), (0.0, -3.7, 0.6)))]
    spots += [(-7.0, 1.9, 0.7), (-8.4, -2.9, 0.55), (3.1, 0.3, 0.4), (-8.6, 7.6, 0.6)]
    for i, (ox, oz, q) in enumerate(spots):
        if misses(box, ox, oz, q * 2.6):
            continue
        e = np.hypot((X - ox) * 1.15, Z - oz) / q + 0.9 * (p.n(0.26, seed=90 + i) - 0.5)
        rgb = rgb * (1 - 0.68 * ss(1.0, 0.55, e))[..., None]
        rgb = mix(rgb, "NEAR_BLACK", (e < 0.42) * 0.6)
        rgb = rgb * (1 - 0.5 * ((e < 2.0) & (p.n(0.06, seed=99, octaves=1) > 0.80) & (e > 0.9)))[..., None]
    for c in cars(cfg):                                            # never rained on, never swept: the dark under each car
        a = np.radians(c["ry"])
        u, v = (X - c["at"][0]) * np.cos(a) - (Z - c["at"][1]) * np.sin(a), (X - c["at"][0]) * np.sin(a) + (Z - c["at"][1]) * np.cos(a)
        d = np.maximum(np.abs(u) - c["size"][0] / 2, np.abs(v) - c["size"][2] / 2)
        rgb = rgb * (1 - 0.42 * ss(0.16, -0.22, d))[..., None]

    # ---- wheel marks from the gate, mud and leaves swept to the edges
    for i, x in enumerate((4.2, 5.7)):
        d = np.abs(X - x - 0.9 * np.sin(Z * 0.33 + 0.4) - 0.02 * Z)
        rgb = mix(rgb, "MUD", ss(0.16, 0.06, d) * ss(-2.0, 6.0, Z) * (p.n(0.09, 0.05, seed=110 + i) > 0.42) * 0.6)
    a = cfg["ground"]["asphalt"]
    rim = np.minimum(np.minimum(X + 9.75, a[2] - X), np.minimum(Z - a[1], a[3] - Z))
    silt = ss(1.0, 0.0, rim) + 0.75 * (p.n(0.7, seed=120) - 0.5) + 0.3 * (small - 0.5) + 0.3 * f
    mud = ramp(0.45 + 0.13 * p.photo("ground_mud", size_m=5.1) + 0.3 * (mid - 0.5) + 0.12 * f, "COAL SOOT MUD WOOD_DARK CINDER DIRT".split())
    rgb = np.where((silt > 0.72)[..., None], mud, mix(rgb, "MUD", ss(0.35, 0.72, silt) * 0.55))
    leaf = p.n(0.045, seed=121, octaves=1) + 0.16 * ss(1.4, 0.0, rim) + 0.10 * (big - 0.5)
    rgb = mix(rgb, ramp(p.n(0.2, seed=122), ["RUST", "WOOL_DARK", "LOCUST_POD", "VARNISH"]), (leaf > 1.02) * 0.7)

    # ---- dead grass outside the asphalt, trodden bare along the fence
    edge = np.maximum(np.maximum(a[0] - X, X - a[2]), np.maximum(a[1] - Z, Z - a[3])) + 0.16 * (p.n(0.3, seed=130) - 0.5) + 0.05 * f
    blades = np.maximum(p.n(0.022, 0.16, seed=131, octaves=2), p.n(0.10, 0.026, seed=132, octaves=2))
    lay = p.photo("ground_grass_dead", size_m=4.0)
    g = ramp(0.40 + 0.12 * lay + 0.42 * (mid - 0.5) + 0.42 * (blades - 0.55) + 0.12 * f, GRASS)
    g = np.where((p.n(0.8, seed=133) + 0.3 * (small - 0.5) > 0.66)[..., None], mud, g)
    gate = ss(3.0, 2.2, np.abs(X - 5.0)) * ss(8.8, 9.4, Z)         # the drive goes on through the gate
    rgb = np.where(((edge > 0) & (gate < 0.5))[..., None], g, rgb)

    # ---- wet ground round the puddles; the water itself lies over it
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
    return [("ground_%d%d" % (i, k), (g["corner"][0] + k * g["tile"], g["corner"][1] + i * g["tile"], g["tile"])) for i in range(g["count"][1]) for k in range(g["count"][0])]


def tile_mesh(cfg, box):
    m = cfg["ground"]["cells"]
    c = np.linspace(0, 1, m + 1)
    X, Z = np.meshgrid(box[0] + c * box[2], box[1] + c * box[2])
    e = 0.05
    Y = height(cfg, X, Z)
    N = np.stack([(height(cfg, X - e, Z) - height(cfg, X + e, Z)) / (2 * e), np.ones_like(X), (height(cfg, X, Z - e) - height(cfg, X, Z + e)) / (2 * e)], -1)
    N /= np.linalg.norm(N, axis=-1)[..., None]
    v = lambda i, k: (A(X[i, k], Y[i, k], Z[i, k]), N[i, k], (c[k], c[i]))
    out = []
    for i in range(m):
        for k in range(m):
            out += [v(i, k), v(i, k + 1), v(i + 1, k + 1), v(i, k), v(i + 1, k + 1), v(i + 1, k)]
    return out


def puddles(cfg, n=102):
    """All the water side by side in one picture (RGBA) and a flat sheet for each."""
    pics, mesh, count = [], [], len(cfg["puddles"])
    for i, q in enumerate(cfg["puddles"]):
        w = 2.9 * max(q["r"])
        X, Z = np.meshgrid(q["at"][0] - w / 2 + (np.arange(n) + 0.5) / n * w, q["at"][1] - w / 2 + (np.arange(n) + 0.5) / n * w)
        e = puddle_at(q, X, Z)
        P = np.stack([X, Z, np.zeros_like(X)], -1)
        fine = np.random.default_rng(3 + i).random((n, n))
        rgb = ramp(0.55 + 0.8 * (n3(P, (1.3, 0.22, 1), 411, 2) - 0.5) + 0.06 * (fine - 0.5), "NEAR_BLACK GUARD_COAT_DARK CAB_GLASS GUARD_COAT GLASS_DIRTY LEAD_GREY".split())
        rgb = mix(rgb, "MUD", ss(0.80, 1.0, e) * 0.75)
        rgb = mix(rgb, ramp(fine, ["RUST", "WOOL_DARK", "LOCUST_POD"]), (n3(P, 0.05, 412, 1) > 0.995) * 0.8)
        pics.append(np.dstack([rgb, (e < 1.0).astype(float)]))
        for a, b, c, d in (((0, 0), (1, 0), (1, 1), 0), ((0, 0), (1, 1), (0, 1), 0)):
            for u, v in (a, b, c):
                mesh.append((A(q["at"][0] + (u - 0.5) * w, 0.011, q["at"][1] + (v - 0.5) * w), A(0, 1, 0), ((i + np.clip(u, 0.01, 0.99)) / count, v)))
    return np.concatenate(pics, 1), {("puddles", "cut"): mesh}


def blocks():
    """Three panel blocks as flat pictures, 512 x 512: the walls in the upper half, and in the same places in the lower half only the lit windows."""
    out = np.zeros((512, 512, 4))
    r = np.random.default_rng(8606)
    fine = r.random((512, 512))
    #          x, y, w, h px; floors, windows across, stairwells every n windows
    for x0, y0, w, h, floors, across, stair in ((0, 4, 300, 68, 5, 40, 8), (0, 84, 300, 136, 9, 36, 9), (312, 4, 100, 216, 16, 10, 5)):
        yy, xx = np.mgrid[0:h, 0:w]
        P = np.dstack([xx, yy, np.zeros((h, w))]).astype(float)
        t = 0.45 + 0.5 * (n3(P, 34.0, 421) - 0.5) + 0.35 * (n3(P, (5, 60, 1), 422) - 0.5) + 0.12 * (fine[:h, :w] - 0.5)
        body = ramp(t, "TAR CINDER CONCRETE_DARK SILICATE_DARK CONCRETE".split())
        fh, top = (h - 10) / floors, 8
        cw = w / across
        body = mix(body, "COAL", ((yy - top) % fh < 1).astype(float) * 0.55)                              # joints of the panels
        body = mix(body, "COAL", (xx % (cw * 2) < 1).astype(float) * 0.45)
        al, lit = np.ones((h, w)), np.zeros((h, w, 4))
        al[:4] = 0
        for q in range(int(w / 46) + 1):                           # lift houses, pipes and aerials on the roof
            a = int(12 + q * 46 + r.integers(-6, 6))
            body[0:8, a:a + 9], al[1:8, a:a + 9] = ramp(np.array([[0.2]]), ["TAR", "COAL"])[0, 0], 1
            al[0:5, min(a + 20, w - 1)] = 1
        for i in range(floors):
            y = int(round(top + i * fh + fh * 0.28))
            for k in range(across):
                a = int(round(k * cw + cw * 0.22))
                ww, hh = max(2, int(round(cw * 0.55))), max(3, int(round(fh * 0.46)))
                st = k % stair == stair // 2
                body[y:y + hh, a:a + ww] = ramp(np.array([[r.random()]]), ["NEAR_BLACK", "CAB_GLASS", "GLASS_DIRTY"])[0, 0]
                if k % stair in (1, 6) and not st:                 # a balcony, boarded up or full of junk
                    body[y + hh - 1:y + hh + 2, a - 1:a + ww + 1] = ramp(np.array([[r.random()]]), ["CINDER", "SILICATE_DARK", "WOOD"])[0, 0]
                on = r.random() < (0.50 if st else 0.07)
                if on:
                    name = "WALLPAPER" if st else r.choice(["SODIUM_LAMP", "TORCH_BULB", "FLASHLIGHT", "TORCH_BULB", "WALLPAPER_LIGHT", "BRICK_RED", "GLASS_BLOCK"])
                    c = ramp(np.array([[0.0]]), [name, name])[0, 0]
                    lit[y:y + hh, a:a + ww, :3], lit[y:y + hh, a:a + ww, 3] = c, 1
                    if not st and r.random() < 0.5:                # a curtain drawn half way
                        lit[y:y + hh, a:a + ww // 2, :3] = c * 0.55
        out[y0:y0 + h, x0:x0 + w] = np.dstack([body, al])
        out[256 + y0:256 + y0 + h, x0:x0 + w] = lit
    return out
