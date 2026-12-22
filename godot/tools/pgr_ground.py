"""The yard in front of the cowshed (#854), painted as ONE picture for the whole 16 x 8 m (two halves of 512 px) and the shape under it: road slabs that
sank and cracked, tractor ruts frozen hard, a puddle under a skin of ice, trodden straw, muck in front of the gate. Places: data/pgr/sample.json.

Detail from pictures already in this repo that were baked from our own photos: ground_mud, ground_mud_wet, ground_dirt, ground_grass_dead,
hall_cast_base, platform_2 (see bake_photo_ground.py, bake_photo_hall.py). Colours: the palette only.
"""
import os
import numpy as np
from cellar_props_kit import PAL, mix, n3, ramp, ss, turn, unit
from bake_cellar_wall import blur, load
from pgr_wall import GREY, PHOTO, SS, Pic

A = lambda *v: np.array(v, float)
MUDS = "COAL SOOT MUD MUD WOOD_DARK MORTAR_DARK DIRT".split()


def slabs(cfg):
    """Road slabs, left to right: middle, half size, turn (degrees), tilt, sink, corner that broke off."""
    r, d = np.random.default_rng(cfg["seed"] + 40), cfg["road"]
    out, z, L = [], (d["z0"] + d["z1"]) / 2, d["z1"] - d["z0"]
    for i in range(d["count"]):
        x = d["x0"] + (i + 0.5) * d["slabW"]
        out.append(dict(i=i, x=x + r.normal(0, 0.015), z=z + r.normal(0, 0.09), hx=d["slabW"] / 2 - 0.035 - abs(r.normal(0, 0.012)), hz=L / 2 - abs(r.normal(0, 0.02)),
                        ry=r.normal(0, 0.9), rx=r.normal(0, 0.55), rz=r.normal(0, 1.0), y=d["top"] - abs(r.normal(0, 0.018)), gone=i in d["missing"],
                        corner=int(r.integers(0, 4)) if r.random() < 0.55 else -1, cut=r.uniform(0.22, 0.5), seed=int(r.integers(1 << 20))))
    return out


def local(s, X, Z):
    a = np.radians(s["ry"])
    dx, dz = X - s["x"], Z - s["z"]
    return dx * np.cos(a) - dz * np.sin(a), dx * np.sin(a) + dz * np.cos(a)


def rut_line(cfg, k, x):
    """Where rut k runs: tractors never drive quite straight, and some swing in to the gate."""
    z = cfg["ground"]["ruts"][k]
    return z + 0.10 * np.sin(x * 0.55 + k * 1.3) + 0.05 * np.sin(x * 1.7 + k) - (0.55 if k < 2 else 0.0) * ss(-0.5, 5.0, x)


def height(cfg, x, z):
    """The mud: ruts with squeezed-up sides, lumps between them."""
    P = np.stack([x, z, np.zeros_like(x)], -1)
    h = 0.028 + 0.035 * (n3(P, (0.9, 0.55, 1), 5) - 0.5) + 0.02 * (n3(P, (0.35, 0.3, 1), 6) - 0.5)
    for k in range(len(cfg["ground"]["ruts"])):
        d = np.abs(z - rut_line(cfg, k, x))
        deep = 0.6 + 0.6 * n3(P, (1.6, 1.6, 1), 7 + k)
        h = h - 0.055 * ss(0.23, 0.12, d) * deep + 0.050 * np.exp(-((d - 0.33) / 0.10) ** 2) * deep
    q = cfg["ground"]["puddle"]
    e = np.hypot((x - q["at"][0]) / q["r"][0], (z - q["at"][1]) / q["r"][1])
    h = h - 0.05 * ss(1.25, 0.5, e)
    g = cfg["ground"]
    rim = np.minimum(np.minimum(x - g["x0"], g["x1"] - x), g["z1"] - z)
    d = cfg["road"]
    under = ss(d["z0"] - 0.05, d["z0"] + 0.15, z) * ss(d["z1"] + 0.05, d["z1"] - 0.15, z)      # the mud lies below the slabs, not through them
    h = h * (1 - under) + 0.020 * under
    return np.maximum(h, 0.004) * ss(0.0, 0.5, rim) + 0.004


def ground(cfg):
    g = cfg["ground"]
    n = int(g["ppm"] * 8)
    p = Pic(n * 2, n, g["ppm"], g["x0"], g["z0"], cfg["seed"] + 1, up=False)
    X, Z, r = p.X, p.Y, p.r
    big, mid, small = p.n(1.9, seed=1), p.n(0.5, seed=2), p.n(0.11, seed=3)
    f = p.fine - 0.5

    # ---- mud and what grows at its edge
    mud = p.photo("ground_mud", size_m=6.3) * 0.5 + p.photo("ground_dirt", size_m=4.1, turn=0.6) * 0.5
    t = 0.46 + 0.35 * (big - 0.5) + 0.35 * (mid - 0.5) + 0.13 * mud + 0.10 * f
    hh = height(cfg, X, Z)
    wide = blur(hh, int(0.05 * p.k)) - blur(hh, int(0.30 * p.k))
    t = t + np.clip(wide * 9, -0.32, 0.30)                                       # wet and dark in the ruts, dry on the ridges
    rgb = ramp(t, MUDS)
    lay = p.photo("ground_grass_dead", size_m=8.0)
    turf = ss(0.52, 0.66, p.n(1.1, seed=4) + 0.28 * ss(1.1, 0.1, Z) * (X < 0.9) + 0.35 * ss(0.8, 0.0, np.minimum(g["z1"] - Z, np.minimum(X - g["x0"], g["x1"] - X))) - 0.3 * np.clip(wide * 9 + 0.2, 0, 1))
    grass = ramp(0.48 + 0.17 * lay + 0.45 * (mid - 0.5) + 0.12 * f, "SOOT MUD GRASS_DARK GRASS_DULL DIRT STRAW".split())
    m = (turf + 0.35 * (small - 0.5) + 0.3 * f > 0.5)
    rgb = np.where(m[..., None], grass, rgb)

    # ---- the prints of tractor tyres: slanted lugs, both ways, worst where it was softest
    lug = np.zeros_like(X)
    for k in range(len(g["ruts"])):
        zc = rut_line(cfg, k, X)
        d = Z - zc
        ph = np.mod(X * 6.2 + np.abs(d) * 9.0 * (1 if k % 2 else -1) + k * 0.37, 1.0)
        a = ((ph < 0.42) & (np.abs(d) < 0.20)).astype(float) * ss(0.38, 0.62, p.n(0.8, seed=20 + k) + 0.10)
        lug = np.maximum(lug, a)
    sh = np.clip(np.roll(lug, -SS, 0) - lug, 0, 1)
    rgb = np.where((lug > 0)[..., None], rgb * 0.62, rgb)
    rgb = mix(rgb, "DIRT", sh * 0.55)
    for i in range(70):                                                      # hoof and boot prints, frozen
        x, z = r.uniform(-7.5, 7.5), r.choice([r.uniform(1.7, 3.4), r.uniform(6.6, 7.8)])
        a, l = r.uniform(0, 3.1), r.choice([0.055, 0.13])
        u, v = (X - x) * np.cos(a) + (Z - z) * np.sin(a), (Z - z) * np.cos(a) - (X - x) * np.sin(a)
        d = np.hypot(u / l, v / 0.048) + 0.3 * (small - 0.5)
        if l < 0.1:
            d = np.where(np.abs(v) < 0.008, 2, d)                             # a cloven hoof
        rgb = np.where((d < 1)[..., None], rgb * 0.55, rgb)
        rgb = mix(rgb, "DIRT", ((d >= 1) & (d < 1.35) & (v > 0)) * 0.45)

    # ---- the road: every slab its own piece of concrete
    edge = np.zeros_like(X, bool)
    cast = p.photo("hall_cast_base", size_m=5.0, turn=0.1) * 0.6 + p.photo("platform_2", size_m=6.0, crop=(0, 0, 504, 150)) * 0.4
    mask = p.photo("wall_masks", 0, 4.7)
    for s in slabs(cfg):
        if s["gone"]:
            continue
        q = np.random.default_rng(s["seed"])
        u, v = local(s, X, Z)
        d = np.minimum(s["hx"] - np.abs(u), s["hz"] - np.abs(v)) - 0.030 * ss(0.55, 0.85, p.n(0.13, seed=30))
        if s["corner"] >= 0:
            cu, cv = (-1, 1)[s["corner"] % 2], (-1, 1)[s["corner"] // 2]
            d = np.minimum(d, (np.abs(u - cu * s["hx"]) + np.abs(v - cv * s["hz"])) * 0.7 - s["cut"] + 0.10 * (mid - 0.5))
        on = d > 0
        edge |= on
        t = 0.52 + q.normal(0, 0.05) + 0.060 * cast + 0.34 * (p.n(0.7, seed=31 + s["i"]) - 0.5) + 0.10 * f
        t = t - 0.20 * ss(0.10, 0.0, d) * (mid > 0.4)
        c = ramp(t, GREY)
        stones = p.n(0.035, seed=33, octaves=1)
        bare = (p.n(0.45, seed=34 + s["i"]) + 0.25 * ss(0.25, 0.0, d)) > 0.66        # frost took the skin off: gravel shows
        c = np.where((bare & (stones > 0.60))[..., None], c * 1.16, np.where((bare & (stones < 0.42))[..., None], c * 0.60, c))
        lipz = bare & ~np.roll(bare, SS, 0)
        c = np.where(lipz[..., None], c * 0.55, c)
        ins = lambda a, b: (s["x"] + a * np.cos(np.radians(s["ry"])) + b * np.sin(np.radians(s["ry"])), s["z"] - a * np.sin(np.radians(s["ry"])) + b * np.cos(np.radians(s["ry"])))
        runs = []
        for j in range(int(q.integers(1, 4))):
            a, b = (-s["hx"], q.uniform(-1, 1) * s["hz"]), (s["hx"], q.uniform(-1, 1) * s["hz"])
            if q.random() < 0.35:
                a, b = (q.uniform(-1, 1) * s["hx"], -s["hz"]), (q.uniform(-1, 1) * s["hx"], s["hz"])
            ln = p.crack(ins(*a), ins(*b), 0.12, 0.07, s["seed"] % 1000 + j)
            runs.append(ln)
            k = int(q.integers(2, len(ln) - 2))
            if q.random() < 0.7:
                runs.append(p.crack(ln[k], ins(q.uniform(-1, 1) * s["hx"], q.choice([-1, 1]) * s["hz"]), 0.10, 0.07, s["seed"] % 1000 + 50 + j))
        line = p.lines(runs, 0.022)
        c = mix(c, "COAL", line * 0.92)
        c = mix(c, "CONCRETE_LIGHT", np.clip(np.roll(line, -SS, 0) - line, 0, 1) * 0.35)
        green = blur(line, int(0.03 * p.k)) + 0.7 * ss(0.12, 0.0, d)
        c = mix(c, ramp(small, ["GRASS_DARK", "MOSS", "GRASS_DULL"]), (green + 0.8 * (small - 0.5) + 0.3 * f > 0.62) * 0.8)
        for a, b in ((-s["hx"] * 0.55, -s["hz"] * 0.78), (s["hx"] * 0.55, -s["hz"] * 0.78), (-s["hx"] * 0.55, s["hz"] * 0.78), (s["hx"] * 0.55, s["hz"] * 0.78)):  # lifting eyes
            x, z = ins(a, b)
            e = np.hypot(X - x, (Z - z) * 1.5)
            c = mix(c, "RUST", ss(0.24, 0.05, e + 0.18 * (small - 0.5)) * 0.55)
            c = mix(c, "COAL", (e < 0.055) * 0.9)
            c = mix(c, "RUST_BRIGHT", ((e > 0.038) & (e < 0.055)) * 0.6)
        rgb = np.where(on[..., None], c, rgb)
        rgb = np.where(((d < 0) & (d > -0.035))[..., None], rgb * 0.45, rgb)              # the dark joint
    # mud carried on to it, most where the wheels come up from the gate
    carry = 0.42 * mask + 0.38 * p.n(1.5, 0.35, seed=35) + 0.28 * ss(3.2, 0.2, np.abs(X - 2.6)) + 0.30 * ss(0.55, 0.0, np.minimum(np.abs(Z - 3.55), np.abs(Z - 6.45)))
    for z0 in (4.15, 5.75):
        carry = carry + 0.17 * ss(0.30, 0.05, np.abs(Z - z0 - 0.06 * np.sin(X)))
    over = edge & (carry + 0.35 * (small - 0.5) + 0.35 * f > 0.70)
    rgb = np.where(over[..., None], ramp(t * 0.0 + 0.45 + 0.13 * mud + 0.3 * (mid - 0.5) + 0.1 * f, MUDS), rgb)
    film = edge & ~over & (carry + 0.5 * f > 0.55)
    rgb = mix(rgb, "MUD", film * 0.42)

    # ---- the concrete pad at the gate, black with years of muck, scraped by the shovel
    a = cfg["apron"]
    d = np.minimum(np.minimum(X - a["x0"], a["x1"] - X), a["z1"] - Z) - 0.05 * ss(0.5, 0.8, p.n(0.14, seed=40))
    on = d > -0.02
    c = ramp(0.52 + 0.06 * cast + 0.30 * (p.n(0.8, seed=41) - 0.5) + 0.1 * f - 0.2 * ss(0.08, 0.0, d), GREY)
    line = p.lines([p.crack((3.1, 0), (2.5, 1.95), 0.12, 0.07, 42), p.crack((2.8, 1.0), (5.9, 1.4), 0.14, 0.07, 43), p.crack((5.0, 1.3), (5.4, 0), 0.10, 0.07, 44)], 0.026)
    c = mix(c, "COAL", line * 0.92)
    c = mix(c, "CONCRETE_LIGHT", np.clip(np.roll(line, -SS, 0) - line, 0, 1) * 0.3)
    slur = 0.55 * p.n(0.55, 0.9, seed=45) + 0.35 * mask + 0.42 * ss(1.7, 0.2, np.abs(X - 2.9)) + 0.15 * ss(1.0, 0.0, Z)
    scr = p.n(0.05, 1.4, seed=46, octaves=2)                                   # straight scrapes out of the gate
    slur = slur - 0.30 * ss(0.62, 0.80, scr) * ss(1.9, 0.6, np.abs(X - 3.0))
    dirt = ramp(0.45 + 0.14 * p.photo("ground_mud_wet", size_m=5.0) + 0.3 * (small - 0.5) + 0.1 * f, "COAL SOOT MUD WOOD_DARK LOCUST_POD".split())
    c = np.where((slur + 0.25 * (small - 0.5) + 0.25 * f > 0.66)[..., None], dirt, mix(c, "MUD", (slur + 0.4 * f > 0.48) * 0.5))
    rgb = np.where(on[..., None], c, rgb)
    rgb = np.where(((d <= -0.02) & (d > -0.09))[..., None], rgb * 0.5, rgb)

    # ---- straw: single stalks trodden flat, thick in front of the gate and round the trough, thin along the wheels
    tr = cfg["trough"]["at"]
    ty = cfg["tyre"]["at"]
    for names, count, wd in ((("DIRT", "WOOL_DARK"), 1500, 0.017), (("STRAW", "WOOL_DARK"), 1300, 0.016), (("STRAW", "WALLPAPER"), 650, 0.013)):
        ls = []
        while len(ls) < count:
            x, z = r.uniform(-7.8, 7.8), r.uniform(0.03, 7.8)
            w = 0.03 + 0.95 * np.exp(-(((x - 2.7) / 1.7) ** 2 + ((z - 0.6) / 0.9) ** 2)) + 0.75 * np.exp(-(((x - tr[0]) / 1.4) ** 2 + ((z - tr[1] - 0.1) / 0.75) ** 2)) \
                + 0.25 * np.exp(-((z - 3.4) / 0.2) ** 2) + 0.20 * np.exp(-((z - 6.6) / 0.25) ** 2) + 0.35 * np.exp(-(((x - ty[0]) / 1.4) ** 2 + ((z - ty[1]) / 1.0) ** 2))
            w *= 0.25 + 1.5 * mid[min(int(z * p.k), mid.shape[0] - 1), min(int((x - g["x0"]) * p.k), mid.shape[1] - 1)] ** 2
            if r.random() > w:
                continue
            an, l = r.normal(0.2, 0.9), r.uniform(0.05, 0.19)
            b = (x + np.cos(an) * l * 0.55, z + np.sin(an) * l * 0.55)
            ls.append([(x, z), b, (b[0] + np.cos(an + r.normal(0, 0.5)) * l * 0.45, b[1] + np.sin(an + r.normal(0, 0.5)) * l * 0.45)])
        m = p.lines(ls, wd)
        rgb = rgb * (1 - 0.35 * np.clip(np.roll(m, SS, 0) - m, 0, 1))[..., None]
        rgb = mix(rgb, ramp(p.n(0.25, seed=50), list(names)), m * 0.9)
    # last leaves, stones, crumbs of brick under the wall
    crumb = p.n(0.035, seed=51, octaves=1) + 0.10 * ss(0.8, 0.0, Z)
    rgb = mix(rgb, "MORTAR_GREY", ((crumb > 0.945) & (mid > 0.45)) * 0.75)
    rgb = np.where(((np.roll(crumb, SS, 0) > 0.945) & (crumb <= 0.945) & (mid > 0.45))[..., None], rgb * 0.5, rgb)
    rgb = mix(rgb, "OXIDE_RED", ((p.n(0.05, seed=52, octaves=1) > 0.91) & (Z < 1.1) & (np.abs(X - 1.2) < 1.6)) * 0.7)
    # hoar frost on what sticks up
    hoar = np.clip(wide * 9, 0, 1) + 0.35 * turf + 0.5 * (p.n(0.8, seed=53) - 0.5)
    rgb = mix(rgb, "MORTAR_GREY", ((hoar + 0.9 * f > 0.62) & ~edge & ~on) * 0.40)

    # ---- the puddle: black water, a skin of ice cracked at the rim
    q = g["puddle"]
    e = np.hypot((X - q["at"][0]) / q["r"][0], (Z - q["at"][1]) / q["r"][1]) + 0.50 * (p.n(0.55, 0.30, seed=54) - 0.5) + 0.12 * (small - 0.5)
    rgb = np.where(((e >= 1) & (e < 1.22))[..., None], rgb * 0.50, rgb)
    ice = p.n(0.5, 0.35, seed=55)
    w = ramp(0.35 + 0.5 * (p.n(0.6, 0.25, seed=56) - 0.5) + 0.12 * f, "NEAR_BLACK COAL DITCH_WATER CAB_GLASS GLASS_DIRTY".split())
    white = p.lines([p.crack((q["at"][0] + q["r"][0] * a0, q["at"][1] - 0.45), (q["at"][0] + q["r"][0] * a1, q["at"][1] + 0.45), 0.10, 0.05, 60 + i)
                     for i, (a0, a1) in enumerate(((-0.6, -0.2), (0.1, 0.45), (0.55, 0.3)))], 0.016)
    w = mix(w, "GLASS_DIRTY", (ice > 0.52) * 0.45)
    w = mix(w, "LEAD_GREY", (np.abs(ice - 0.52) < 0.018) * 0.7)
    w = mix(w, "MORTAR_GREY", white * (ice > 0.45) * 0.6 + ((e > 0.90) & (p.n(0.12, seed=57) > 0.45)) * 0.5)
    rgb = np.where((e < 1)[..., None], w, rgb)
    wet = (e < 0.92)
    # the picture ends in tatters on the depot-style ground round it
    rim = np.minimum(np.minimum(X - g["x0"], g["x1"] - X), g["z1"] - Z)
    keep = rim + 0.9 * (p.n(0.7, seed=58) - 0.62) + 0.35 * (small - 0.5) + 0.12 * f > 0.0
    keep &= rim > 0.02
    p.rgb = rgb * 1.02
    out = p.done()
    al = keep.reshape(p.h, SS, p.w, SS).mean((1, 3))
    return np.dstack([out, al]), wet.reshape(p.h, SS, p.w, SS).mean((1, 3)) > 0.5


def shape(cfg):
    """The mud as a bumpy sheet, the slabs and the pad as tilted blocks. {piece: [corners]}, piece = ground_0 / ground_1 (left and right picture)."""
    g, out = cfg["ground"], {("ground_0", "solid"): [], ("ground_1", "solid"): []}

    def tri(a, b, c, want=None, top=None):
        n = unit(np.cross(b - a, c - a))
        if want is None:
            want = A(0, 1, 0)
        if n @ want < 0:
            b, c, n = c, b, -n
        half = 0 if (a[0] + b[0] + c[0]) / 3 < 0 else 1
        x0 = g["x0"] + half * 8.0
        def uv(q):                                                          # the sides of a slab show the concrete just inside its edge, not one stretched line
            k = 0.05 + (top - q[1]) if top is not None and abs(n[1]) < 0.5 else 0.0
            return min(max((q[0] - n[0] * k - x0) / 8.0, 0.0), 1.0), min(max((q[2] - n[2] * k - g["z0"]) / 8.0, 0.0), 1.0)
        out[("ground_%d" % half, "solid")] += [(a, n, uv(a)), (c, n, uv(c)), (b, n, uv(b))]      # clockwise is the front in Godot

    xs = np.linspace(g["x0"], g["x1"], 33)
    zs = np.concatenate([np.linspace(0, 1.8, 4), np.linspace(2.0, 3.5, 11), [5.0], np.linspace(6.5, 8.0, 11)])
    H = height(cfg, *np.meshgrid(xs, zs))
    V = np.stack([*np.meshgrid(xs, zs), H], -1)[..., [0, 2, 1]]
    a = cfg["apron"]
    for i in range(len(zs) - 1):
        for k in range(len(xs) - 1):
            if xs[k] >= a["x0"] and xs[k + 1] <= a["x1"] and zs[i + 1] <= a["z1"]:
                continue                                                    # under the pad
            tri(V[i, k], V[i, k + 1], V[i + 1, k + 1])
            tri(V[i, k], V[i + 1, k + 1], V[i + 1, k])

    def block(cx, cz, hx, hz, top, deep, R, split=False):
        q = {}
        for sx in (-1, 0, 1):
            for sz in (-1, 1):
                for sy in (0, 1):
                    q[sx, sy, sz] = A(cx, top, cz) + R @ A(sx * hx, -deep if sy == 0 else 0, sz * hz)
        parts = ((-1, 0), (0, 1)) if split else ((-1, 1),)
        for a0, a1 in parts:
            tri(q[a0, 1, -1], q[a1, 1, -1], q[a1, 1, 1], R @ A(0, 1, 0))
            tri(q[a0, 1, -1], q[a1, 1, 1], q[a0, 1, 1], R @ A(0, 1, 0))
            for sz in (-1, 1):
                tri(q[a0, 1, sz], q[a1, 1, sz], q[a1, 0, sz], R @ A(0, 0, sz), top)
                tri(q[a0, 1, sz], q[a1, 0, sz], q[a0, 0, sz], R @ A(0, 0, sz), top)
        for sx in (-1, 1):
            tri(q[sx, 1, -1], q[sx, 1, 1], q[sx, 0, 1], R @ A(sx, 0, 0), top)
            tri(q[sx, 1, -1], q[sx, 0, 1], q[sx, 0, -1], R @ A(sx, 0, 0), top)
    for s in slabs(cfg):
        if not s["gone"]:
            block(s["x"], s["z"], s["hx"], s["hz"], s["y"], 0.13, turn(s["rx"], s["ry"], s["rz"]), abs(s["x"]) < s["hx"])
    block((a["x0"] + a["x1"]) / 2, a["z1"] / 2 + 0.02, (a["x1"] - a["x0"]) / 2, a["z1"] / 2 - 0.02, a["h"], 0.16, np.eye(3))
    return out
