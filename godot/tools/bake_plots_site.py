#!/usr/bin/env python3
"""Bakes the whole allotment garden (#828): everything the accepted sample (bake_plots_sample.py, #827) does not have yet.

  python godot/tools/bake_plots_site.py [mesh] [gate] [tinshed] [ruin] [stead] [green] [trees] [wrecks] [heaps] [grown] [ground] [groundmore] [groundmesh] [puddles] [layout] [roadside]     (Pillow + numpy; no name = all; groundmore = only the ground pictures the road in the wood lies on)
  godot --headless --path godot --import
  godot --headless --path godot -s res://tools/build_plots_site.gd

Sizes and places: data/plots/site.json. Shapes: plots_site_shapes.py, plots_middle_shapes.py (#949). Ground: plots_site_ground.py. Kit, paint and limits are the sample's.
Out: materials/plots/site_<set>.png (at most 512 px, 24 palette colours) + .tres, materials/plots/site_ground_<row><column>.png,
data/plots/site_<set>.json + .bin (every piece round its own 0, 0), data/plots/site_layout.json (where each piece stands).
"""
import json, os, sys, time
sys.dont_write_bytecode = True
from multiprocessing import Pool
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import cellar_props_kit as kit                                          # noqa: E402
import bake_plots_sample as sample                                      # noqa: E402
from bake_cellar_props import save_meshes, save_png                     # noqa: E402
import plots_site_ground as ground, plots_site_shapes as shapes         # noqa: E402
import plots_middle_shapes as middle                                    # noqa: E402

DATA, MATS = sample.DATA, sample.MATS
NOTE = "Written by tools/bake_plots_site.py, never by hand (#828)."
NORMAL_PPM = kit.PPM
SETS = {**shapes.SETS, **middle.SETS}


def high(s, width=512):
    """How tall the picture of this set would get."""
    out = []
    for ch in s.charts:
        p = ch.part
        d = p["dens"] * (p["back"] if getattr(ch, "face", "quad") in p["backs"] else 1.0)
        w, h = max(int(round(ch.us[-1] * d)), 2), max(int(round(ch.vs[-1] * d)), 2)
        out.append((max(w, h), min(w, h)))
    return kit.pack(out, width)[1] if max(o[0] for o in out) + 2 <= width else 9999


def bake_set(args):
    name, cfg = args
    t0 = time.time()
    kit.Photos, kit.to_palette = sample.Drawn, sample.few_colours
    for k in np.arange(1.0, 0.4, -0.04):                       # as fine as the sample if it fits, else a little coarser
        kit.PPM = NORMAL_PPM * k
        s = kit.Set(cfg["seed"] + len(name))
        SETS[name](s, cfg)
        if high(s) <= 512:
            break
    for piece in {c.part["piece"] for c in s.charts} - {q[3] for q in s.solids}:   # the kit wants something solid in every piece
        s.solids.append((np.array([0.0, -50, 0]), np.eye(3), np.full(3, 0.01), piece))
    img, meshes, h = kit.bake(s, [], "-", 512, shapes.LIFT, place=False)
    save_png(img, os.path.join(MATS, "site_%s.png" % name))
    info, size = save_meshes(meshes, os.path.join(DATA, "site_" + name), NOTE)
    tris = {}
    for i in info:
        tris[i["piece"]] = tris.get(i["piece"], 0) + i["corners"] // 3
    return "PLOTS SITE OK: %s %s px (%.0f px per metre, filled to %d), %d colours, bin %d B, %.0f s, triangles %s" % (
        name, img.shape[:2], kit.PPM, h, len(np.unique(img[..., :3].reshape(-1, 3), axis=0)), size, time.time() - t0, tris)


def tile(args):
    cfg, box = args
    return ground.paint(cfg, box)


def quarters(g):
    x, z, s = g["skirt"]
    return [(x + k * s / 2, z + i * s / 2, s / 2) for i in (0, 1) for k in (0, 1)]


def open_mean(cfg, box, pic):
    """The mean colour outside the wood, whose floor is painted black (#1189)."""
    c = (np.arange(ground.PX) + 0.5) / ground.PX * box[2]
    x, z = np.meshgrid(box[0] + c, box[1] + c)
    return pic[ground.wood_depth(x, z, ground.before_more(cfg)) < -0.5].mean(0)


def bake_puddles(cfg):
    w = ground.water(cfg)
    n = len(ground.before_more(cfg)["puddles"])                # the later ones (at the end of the list) take the colours of these and change none of them
    late = np.array([[i * 4 + k >= n for k in range(4)] for i in range(4)]).repeat(128, 0).repeat(128, 1)
    new, w = w.copy(), np.where(late[..., None], 0, w)
    img, a = sample.few_colours(w[..., :3], 0.012), (w[..., 3] * 255).astype(np.uint8)
    for m, most in ((a == 255, sample.COLOURS - 4), (a == 178, 4)):  # water and wet mud share the 24 colours of the picture
        c, back, n = np.unique(img[m], axis=0, return_inverse=True, return_counts=True)
        best = c[np.argsort(-n)[:most]].astype(int)
        img[m] = best[((c[:, None].astype(int) - best[None]) ** 2).sum(-1).argmin(1)][back.reshape(-1)]
    a2 = (new[..., 3] * 255).astype(np.uint8)
    for v in (255, 178):
        have, at = np.unique(img[a == v], axis=0).astype(int), late & (a2 == v)
        img[at] = have[((new[at][:, None, :3] * 255 - have[None]) ** 2).sum(-1).argmin(1)]
    a = np.where(late, a2, a)
    img[a == 0] = 0
    save_png(np.dstack([img, a]), os.path.join(MATS, "site_puddles.png"))
    for i in range(ground.PUDDLES, len(cfg["puddles"]), ground.PUDDLES):          # those that find no room there, in the same colours
        w = ground.water(cfg, i)
        a2 = (w[..., 3] * 255).astype(np.uint8)
        more = np.zeros(w.shape[:2] + (3,), np.uint8)
        for v in (255, 178):
            have, at = np.unique(img[a == v], axis=0).astype(int), a2 == v
            more[at] = have[((w[at][:, None, :3] * 255 - have[None]) ** 2).sum(-1).argmin(1)]
        save_png(np.dstack([more, a2]), os.path.join(MATS, "site_puddles%d.png" % (i // ground.PUDDLES + 1)))


def bake_ground(cfg, pool, all_of_it=True):
    """All tiles share one set of 24 colours, or the seams would show. Which ones was counted once over the whole garden and stands in ground.colours,
    so that a tile added later does not change the pictures of all the others. all_of_it = False: only the pictures the road in the wood lies on."""
    t0, g = time.time(), cfg["ground"]
    names = ["ground_%d%d" % (i, k) for i in range(g["count"][1]) for k in range(g["count"][0])] + ["skirt_%d%d" % (i, k) for i in (0, 1) for k in (0, 1)]
    boxes = [ground.tile_box(cfg, i, k) for i in range(g["count"][1]) for k in range(g["count"][0])] + quarters(g)
    names[-4:-4] = ["ground_m%d" % i for i in range(len(g["more"]))]          # the ground outside the gate (#1189)
    boxes[-4:-4] = [(x, z, g["tile"]) for x, z, _ in g["more"]]
    names[-4:-4] = ["strip_%d" % i for i in range(len(g["strip"]))]           # the way round the fence, half as fine
    boxes[-4:-4] = [(x, z, g["strip_size"]) for x, z in g["strip"]]
    ways = [cfg["edge"]["more"]["path"]] + ground.ways_on(cfg["edge"]["more"])
    touched = [n for n, b in zip(names, boxes) if any(ground.near(b, *np.min(w, 0) - 8, *np.max(w, 0) + 8) for w in ways)]
    want = names if all_of_it else touched + ["ground_02", "ground_%d1" % (g["count"][1] - 1)]
    todo = [(n, b) for n, b in zip(names, boxes) if n in want]
    done = dict(zip([n for n, _ in todo], pool.map(tile, [(cfg, b) for _, b in todo], 1)))
    pics = [done.get(n, np.zeros((ground.PX, ground.PX, 3))) for n in names]
    small = len(names) - 4
    edge = np.mean([pics[names.index("ground_%d%d" % (i, k))][a] for i, k, a in ((0, 2, np.s_[:80]), (g["count"][1] - 1, 1, np.s_[-80:]))], axis=(0, 1, 2))
    for q in [q for q in range(4) if names[small + q] in done]:  # the coarse pictures take the tone of the fine ones they meet
        pics[small + q] = np.clip(pics[small + q] * edge / open_mean(cfg, boxes[small + q], pics[small + q]), 0, 1)
    strips = list(zip(boxes[small - len(g["strip"]):small], pics[small - len(g["strip"]):small]))
    tiles = small - len(strips)
    mine = [i for i in range(tiles) if all_of_it or names[i] in touched]
    for i, p in zip(mine, pool.starmap(ground.dissolve, [(cfg, boxes[i], pics[i], pics[small:], strips) for i in mine], 1)):
        pics[i] = p
    best = {tuple((kit.PAL[k] * 255 + 0.5).astype(np.uint8)) for k in g["colours"]}
    keep, kit.NOT_USED = kit.NOT_USED, list(kit.NOT_USED) + [k for k, v in kit.PAL.items() if tuple((v * 255 + 0.5).astype(np.uint8)) not in best]
    for n, p in zip(names, pics):
        if not all_of_it and n not in touched:
            continue
        img = sample._all_colours(p, 0.012)
        save_png(np.dstack([img, np.full(img.shape[:2], 255, np.uint8)]), os.path.join(MATS, "site_%s.png" % n))
    kit.NOT_USED = keep
    bake_puddles(cfg)
    bake_ground_mesh(cfg)
    print("PLOTS SITE OK: ground, %d pictures, %.0f s" % (len(names) if all_of_it else len(touched), time.time() - t0))


def bake_ground_mesh(cfg):
    """Only the shape of the fine tiles; the pictures stay as they are."""
    t0, g = time.time(), cfg["ground"]
    tiles = {"ground_%d%d" % (i, k): ground.tile_box(cfg, i, k) for i in range(g["count"][1]) for k in range(g["count"][0])}
    tiles.update({"ground_m%d" % i: (x, z, g["tile"]) for i, (x, z, _) in enumerate(g["more"])})
    cells = {"ground_m%d" % i: q[2] for i, q in enumerate(g["more"])}
    meshes = {(n, "solid"): ground.tile_mesh(cfg, b, cells.get(n, 0)) for n, b in tiles.items()}
    info, size = save_meshes(meshes, os.path.join(DATA, "site_ground"), NOTE)
    print("PLOTS SITE OK: ground, %d tiles, %d triangles, bin %d B, %.0f s" % (len(info), sum(i["corners"] for i in info) // 3, size, time.time() - t0))


def beside(x, z, b):
    """Metres from a spot to the nearest side of a body (0 = inside it)."""
    a = np.radians(b[4])
    dx, dz = x - b[0], z - b[1]
    return float(np.hypot(max(abs(dx * np.cos(a) - dz * np.sin(a)) - b[2], 0), max(abs(dx * np.sin(a) + dz * np.cos(a)) - b[3], 0)))


def layout(cfg):
    """Where each small thing stands: fence stretches, patches, plot and bed boards, weeds. By a seed, never on a path or the cleared plot."""
    r = np.random.default_rng(cfg["seed"] + 1)
    out = []

    def put(set_, piece, x, z, ry=0.0, sx=1.0, flip=False, tint=1.0, y=0.0, s=1.0, rz=0.0, sway=False):
        out.append({"set": set_, "piece": piece, "at": [round(float(x), 3), round(float(y), 3), round(float(z), 3)], "ry": round(float(ry), 1), "rz": rz, "stretch": round(float(sx), 4),
                    "scale": round(float(s), 3), "flip": bool(flip), "tint": round(float(tint), 3), "sway": sway})

    # the fence: every stretch starts at a post and runs along its side
    fc = cfg["fence"]
    hx, hz = fc["half"]
    gx, gw = fc["gate"]
    runs = [("n", (hx, -hz), (-hx, -hz)), ("w", (-hx, -hz), (-hx, hz)), ("s", (-hx, hz), (gx - gw / 2 - 0.06, hz)), ("s", (gx + gw / 2 + 0.06, hz), (hx, hz)), ("e", (hx, hz), (hx, -hz))]
    last = -1
    for side, a, b in runs:                                    # going this way round, local +z points out of the garden
        a, b = np.array(a, float), np.array(b, float)
        L = np.linalg.norm(b - a)
        n = int(round(L / fc["span"]))
        d = (b - a) / L
        ry = np.degrees(np.arctan2(-d[1], d[0]))
        for i in range(n):
            p = a + d * L * i / n
            k = int(r.integers(5))
            k = (k + 1) % 5 if k == last else k
            last = k
            name = "span%d" % k
            if side == fc["hole"]["side"] and i == fc["hole"]["span"]:
                q = p + d * 1.3
                put("site_gate", "holespan", p[0], p[1], ry, L / n / fc["span"], sway=True)
                put("site_gate", "slats", q[0], q[1], ry + 2)
                continue
            put("site_mesh", name, p[0], p[1], ry, L / n / fc["span"], tint=r.uniform(0.72, 1.12), sway=True)
    ry_of = {"n": 180.0, "s": 0.0, "e": 90.0, "w": -90.0}
    for piece, side, at in fc["patches"]:
        x, z = {"n": (-hx + at, -hz), "s": (-hx + at, hz), "e": (hx, -hz + at), "w": (-hx, -hz + at)}[side]
        put("site_gate", piece, x, z, ry_of[side] + r.normal(0, 3), tint=r.uniform(0.8, 1.1), flip=r.random() < 0.5)
    g = cfg["gate"]
    put("site_gate", "arch", gx, hz, 0)
    put("site_gate", "leafa", gx - gw / 2, hz, g["ry"][0], rz=g["rz"][0])
    put("site_gate", "leafb", gx + gw / 2, hz, g["ry"][1], rz=g["rz"][1], y=-0.02)
    put("site_gate", "chain", g["chainAt"][0], g["chainAt"][1], 0)  # off the open gate, round the west post (#1189)

    def boards(x0, z0, x1, z1, step, gone, keep):
        c = [(x0, z0), (x1, z0), (x1, z1), (x0, z1)]
        for k in range(4):
            a, b = np.array(c[k], float), np.array(c[(k + 1) % 4], float)
            L = np.linalg.norm(b - a)
            n = max(1, int(round(L / step)))
            d = (b - a) / L
            for i in range(n):
                p = a + d * L * (i + 0.5) / n + r.normal(0, 0.03, 2)
                if r.random() < gone or not keep(p):
                    continue
                put("site_green", "edge%d" % r.integers(6), p[0], p[1], np.degrees(np.arctan2(-d[1], d[0])) + r.normal(0, 1.8), L / n / 2.2 * r.uniform(0.9, 1.0), flip=r.random() < 0.5, tint=r.uniform(0.75, 1.15), y=r.uniform(-0.05, 0.0))

    def masks(x, z):
        q = ground.shape(np.array([[x]], float), np.array([[z]], float), cfg)
        return [float(m[0, 0]) for m in q]                     # height, bed, path, flat, water, wetness, metres to a path
    for x0, z0, x1, z1 in cfg["plots"]:
        boards(x0, z0, x1, z1, 2.2, 0.36, lambda p: masks(*p)[2] < 0.3)
    for x0, z0, x1, z1 in cfg["beds"][cfg["sample_beds"]:]:
        boards(x0, z0, x1, z1, 2.0, 0.14, lambda p: True)

    # rows of cut cabbages: some stumps pulled out, none quite in line
    for q in cfg["rows"]:
        a, b = np.array(q["from"], float), np.array(q["to"], float)
        n = int(np.linalg.norm(b - a) / q["step"]) + 1
        for i in range(n):
            if r.random() < q["gone"]:
                continue
            x, z = a + (b - a) * i / max(n - 1, 1) + r.normal(0, 0.05, 2)
            put("site_grown", "cabbage%d" % r.integers(4), x, z, r.uniform(0, 360), y=max(0.0, float(ground.shape(np.array([[x]]), np.array([[z]]), cfg)[0][0, 0])) - 0.01, flip=r.random() < 0.5, tint=r.uniform(0.8, 1.15), s=r.uniform(0.85, 1.35))

    # weeds: thick at the foot of the fence, along the plot boards and round whatever stands here, thin in the open
    solid = ground.bodies(cfg)
    rects = cfg["plots"]
    n = 0
    for _ in range(cfg["weeds"]["tries"]):
        x, z = r.uniform(-hx - 1.6, hx + 1.6), r.uniform(-hz - 1.6, hz + 1.6)
        rim = min(abs(abs(x) - hx), abs(abs(z) - hz)) if abs(x) < hx + 1.7 and abs(z) < hz + 1.7 else 9
        board = min(max(max(a - x, x - c, b - z, z - d), min(x - a, c - x, z - b, d - z)) if a - 1 < x < c + 1 and b - 1 < z < d + 1 else 9 for a, b, c, d in rects)
        foot = min((beside(x, z, b) for b in solid), default=9.0)
        lush = max(0.75 * np.exp(-(rim / 0.45) ** 2), 0.55 * np.exp(-(board / 0.38) ** 2), 0.60 * np.exp(-((foot - 0.25) / 0.35) ** 2))
        want = max(lush, cfg["weeds"]["open"])
        want *= 0.25 + 1.5 * float(kit.n3(np.array([[x, 0.0, z]]), 4.5, 301, 2)[0])     # they grow in patches
        if r.random() > want:
            continue
        _y, bed, path, flat, _w, wet, _d = masks(x, z)
        if path > 0.12 or flat > 0.02 or wet < 1.0 or abs(x - gx) < 1.9 and z > hz - 2.5 or foot < 0.08:
            continue
        if bed < 0.5 and r.random() < cfg["weeds"]["tall"] * lush:
            put("site_grown", "tall%d" % r.integers(5), x, z, r.uniform(0, 360), flip=r.random() < 0.5, tint=r.uniform(0.6, 1.1), s=r.uniform(0.65, 1.15))
            n += 1
            continue
        k = int(r.choice(12, p=[0.055] * 4 + [0.07] * 3 + [0.114] * 5))
        put("site_green", "weed%d" % k, x, z, r.uniform(0, 360), flip=r.random() < 0.5, tint=r.uniform(0.6, 1.15), s=r.uniform(0.7, 1.2) * (0.7 if bed > 0.5 else 1.0))
        n += 1
    with open(os.path.join(DATA, "site_layout.json"), "w", encoding="utf8", newline="\n") as f:
        f.write('{"_comment": "%s", "pieces": [\n' % NOTE + ",\n".join(json.dumps(o) for o in out) + "\n]}\n")
    print("PLOTS SITE OK: layout, %d pieces, %d of them weeds" % (len(out), n))


def roadside(cfg):
    """Grass by the old road, in its middle, in the ditches and at the foot of the wood round the gate (#1189). Added to the layout by a seed of its own,
    so the garden inside the fence stays as it is."""
    path, r, g = os.path.join(DATA, "site_layout.json"), np.random.default_rng(cfg["seed"] + 1189), cfg["road"]
    full, cfg = cfg, ground.before_more(cfg)
    old = [p for p in json.load(open(path, encoding="utf8"))["pieces"] if "road" not in p]
    out = []
    for _ in range(g["grass"]["tries"]):
        x, z = r.uniform(-33.5, 33.5), r.uniform(23.0, 55.5)
        X, Z = np.array([[x]]), np.array([[z]])
        deep = float(ground.wood_depth(X, Z, cfg)[0, 0])
        if deep > 0.8:
            continue
        m = {k: float(v[0, 0]) for k, v in ground.road(X, Z, cfg).items()}
        if max(m["rut"], m["hole"]) > 0.3 or float(ground.shape(X, Z, cfg)[5][0, 0]) < 1.3 or abs(x - 2.0) < 2.4 and z < 24.6:
            continue
        a, b, c, d = g["grass"]["none"]
        if a < x < c and b < z < d:
            continue
        clump = float(kit.n3(np.array([[x, 0.0, z]]), 1.6, 321, 2)[0])
        edge = np.exp(-((deep + 0.4) / 0.9) ** 2)
        want = max(1.2 * edge, 1.5 * m["mid"], 0.8 * m["ditch"], g["grass"]["verge"] * m["verge"], 0.10 * (1 - m["mud"])) * (0.1 + 1.6 * max(clump - 0.25, 0))
        if r.random() > want:
            continue
        tall = m["mid"] < 0.2 and r.random() < g["grass"]["tall"] * (0.35 + edge)
        name = ("site_grown", "tall%d" % r.integers(5)) if tall else ("site_green", "weed%d" % int(r.choice(12, p=[0.055] * 4 + [0.07] * 3 + [0.114] * 5)))
        size = r.uniform(0.6, 1.15) if tall else r.uniform(0.45, 0.75) if m["mid"] > 0.2 else r.uniform(0.8, 1.4)
        out.append({"set": name[0], "piece": name[1], "at": [round(x, 3), -0.03, round(z, 3)], "ry": round(r.uniform(0, 360), 1), "rz": 0.0, "stretch": 1.0, "scale": round(size, 3),
                    "flip": bool(r.random() < 0.5), "tint": round(r.uniform(0.6, 1.1), 3), "sway": False, "road": True})
    for x, z, ry, thick, far in g["sticks"]:                   # boughs the wind broke off, lying where nobody drives
        out.append({"set": "site_heaps", "piece": "trunk", "at": [x, -0.04, z], "ry": ry, "rz": 0.0, "stretch": far, "scale": thick, "flip": False, "tint": 0.7, "sway": False, "road": True})
    if "more" in g or "more" in full["road"]:
        out = [o for o, d in zip(out, driven(full, *np.array([[o["at"][0], o["at"][2]] for o in out]).T)) if not d] + wood_side(full)
        ways = [full["edge"]["more"]["path"]] + ground.ways_on(full["edge"]["more"])
        far = lambda o: min(ground.to_path(np.array([[o["at"][0]]]), np.array([[o["at"][2]]]), w)[0][0, 0] for w in ways)
        out = [o for o in out if far(o) > (1.35 if o["piece"].startswith("tall") else 0.95 if o["scale"] > 0.7 else 0)]   # nothing high where your face goes by in the saddle
    with open(path, "w", encoding="utf8", newline="\n") as f:
        f.write('{"_comment": "%s", "pieces": [\n' % NOTE + ",\n".join(json.dumps(o) for o in old + out) + "\n]}\n")
    print("PLOTS SITE OK: roadside, %d weeds" % len(out))


def driven(cfg, x, z):
    """For every one of these spots: is it in a rut, a hole or the water of the road that runs on into the wood?"""
    X, Z = np.asarray(x)[None], np.asarray(z)[None]
    m = ground.wood_road(X, Z, cfg)
    return ((np.maximum(m["rut"], m["hole"]) > 0.3) | (m["mud"] > 0.5) & (m["mid"] < 0.5) | (ground.shape(X, Z, cfg)[5] < 1.3))[0]


def wood_side(cfg):
    """The same along the road inside the wood, with dice of its own: higher and thicker, in patches, up to the rut where nobody drives; and in the old
    stub past the turning place, which the wood takes back."""
    m, r, out = cfg["road"]["more"], np.random.default_rng(cfg["seed"] + 1190), []
    middle, thin = m["grass"]["middle"], m["grass"]["thin"]
    for x0, z0, x1, z1 in m["grass"]["boxes"]:
        n = int((x1 - x0) * (z1 - z0) * m["grass"]["per_m2"])
        x, z, roll, high, turn, size, tint = r.uniform(x0, x1, n), r.uniform(z0, z1, n), *r.random((5, n))
        flip, kind, weed = r.random(n) < 0.5, r.integers(5, size=n), r.choice(12, n, p=[0.055] * 4 + [0.07] * 3 + [0.114] * 5)
        X, Z = x[None], z[None]
        deep = ground.wood_depth(X, Z, cfg)[0]
        k = {a: v[0] for a, v in ground.wood_road(X, Z, cfg).items()}
        old = {a: np.broadcast_to(v, X.shape)[0] for a, v in ground.first_road(X, Z, cfg).items()}
        stub = old["verge"] * (z > 46.5) * (x > 6.3)
        ok = (deep > -6.5) & (deep < 0.9) & ~driven(cfg, x, z)
        ok &= ~((k["close"] < 0.05) & (stub < 0.3) | (np.maximum(old["rut"], old["hole"]) > 0.35) & (stub < 0.3))
        clump = kit.n3(np.stack([x, np.zeros(n), z], -1)[None], 1.5, 421, 2)[0]
        edge = np.exp(-((deep + 0.9) / 1.0) ** 2)
        want = np.maximum.reduce([1.3 * edge * k["close"], 1.2 * k["mid"], 0.9 * k["ditch"], m["grass"]["verge"] * k["verge"], stub, np.full(n, 0.08)]) * (0.1 + 1.7 * np.maximum(clump - 0.25, 0))
        island = np.hypot(x - middle[0], z - middle[1]) < middle[2]    # the middle of the turning ruts, where no wheel goes
        want = want * np.where((z > thin[1]) & (np.hypot(x - thin[0], z - thin[1]) > thin[2]), thin[3], 1.0)  # past the bars of the three ways
        ok &= roll < np.maximum(want, island * (0.15 + 0.9 * np.maximum(clump - 0.3, 0)))
        tall = ((k["mid"] < 0.2) | island) & (high < m["grass"]["tall"] * (0.3 + edge + 0.5 * stub + 0.6 * island + 0.4 * k["verge"]))
        size = np.where(tall, 0.6 + 0.6 * size, np.where((k["mid"] > 0.2) & ~island, 0.4 + 0.3 * size, 0.8 + 0.7 * size))
        for i in np.where(ok)[0]:
            out.append({"set": "site_grown" if tall[i] else "site_green", "piece": "tall%d" % kind[i] if tall[i] else "weed%d" % weed[i], "at": [round(float(x[i]), 3), -0.03, round(float(z[i]), 3)],
                        "ry": round(360 * float(turn[i]), 1), "rz": 0.0, "stretch": 1.0, "scale": round(float(size[i]), 3), "flip": bool(flip[i]), "tint": round(0.5 + 0.45 * float(tint[i]), 3), "sway": False, "road": True})
    for x, z, ry, thick, far in m["sticks"]:
        out.append({"set": "site_heaps", "piece": "trunk", "at": [x, -0.05, z], "ry": ry, "rz": 0.0, "stretch": far, "scale": thick, "flip": False, "tint": 0.6, "sway": False, "road": True})
    return out


def main():
    cfg = json.load(open(os.path.join(DATA, "site.json"), encoding="utf8"))
    asked = sys.argv[1:] or list(SETS) + ["ground", "layout", "roadside"]
    with Pool() as pool:
        for line in pool.imap_unordered(bake_set, [(n, cfg) for n in asked if n in SETS], 1):
            print(line, flush=True)
        if "ground" in asked or "groundmore" in asked:
            bake_ground(cfg, pool, "ground" in asked)
        elif "puddles" in asked:
            bake_puddles(cfg)
    if "groundmesh" in asked:
        bake_ground_mesh(cfg)
    if "layout" in asked:
        layout(cfg)
    if "roadside" in asked or "layout" in asked:
        roadside(cfg)


if __name__ == "__main__":
    main()
