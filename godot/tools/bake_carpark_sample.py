#!/usr/bin/env python3
"""Bakes the look sample of the night car park (#860, part of #859): cars, tin garages, booth, fence, ground, puddles, far panel blocks.

  python godot/tools/bake_carpark_sample.py [saloon_1] [saloon_2] [estate_3] [garages] [booth] [fence] [yard] [ground] [puddles] [weeds] [blocks]     (Pillow + numpy; no name = all, about 5 min)
  godot --headless --path godot --import
  godot --headless --path godot -s res://tools/build_carpark_sample.gd

Sizes and places: data/carpark/sample.json. Shapes: carpark_cars.py, carpark_shapes.py; ground, water and blocks: carpark_ground.py; the paint kit is
the cellar's (cellar_props_kit.py), its cloth, metal and concrete detail comes from pictures already in this repo (class Repo in bake_pgr_sample.py).
Out: materials/carpark/<name>.png (at most 512 x 512 px and 24 palette colours each) + .tres, data/carpark/<name>.json + .bin (meshes in world metres).
"""
import json, os, sys, time
sys.dont_write_bytecode = True
from multiprocessing import Pool
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import cellar_props_kit as kit                                          # noqa: E402
import bake_pgr_sample as pgr                                           # noqa: E402
from bake_cellar_props import save_meshes, save_png                     # noqa: E402
import carpark_cars, carpark_ground, carpark_shapes                     # noqa: E402

DATA, MATS = os.path.join(HERE, "..", "data", "carpark"), os.path.join(HERE, "..", "materials", "carpark")
NOTE = "Written by tools/bake_carpark_sample.py, never by hand (#860)."
CARS = ("saloon_1", "saloon_2", "estate_3")
SETS = {**carpark_shapes.SETS, **{c: getattr(carpark_cars, c) for c in CARS}}
NORMAL_PPM, A = kit.PPM, kit.A
WINDOWS = "SODIUM_LAMP TORCH_BULB FLASHLIGHT WALLPAPER WALLPAPER_LIGHT BRICK_RED GLASS_BLOCK NEAR_BLACK CAB_GLASS".split()   # few pixels, but they carry the picture


def tres(stem, picture=None, cut=False, sides=False, rough=0.88, spec=0.22):
    t = '[gd_resource type="StandardMaterial3D" format=3]\n\n[ext_resource type="Texture2D" path="%s" id="1_t"]\n\n; %s\n[resource]\n' % (picture or "res://materials/carpark/%s.png" % stem, NOTE)
    t += "transparency = 2\nalpha_scissor_threshold = 0.4\n" if cut else ""
    t += "cull_mode = 2\n" if sides else ""
    t += 'albedo_texture = ExtResource("1_t")\nroughness = %s\nmetallic_specular = %s\ntexture_filter = 2\ntexture_repeat = false\n' % (rough, spec)
    with open(os.path.join(MATS, stem + ("_cut" if cut and not picture else "") + ".tres"), "w", encoding="utf8", newline="\n") as f:
        f.write(t)


def high(s, width=512):
    """How tall the picture of this set would get."""
    out = []
    for ch in s.charts:
        d = ch.part["dens"] * (ch.part["back"] if getattr(ch, "face", "quad") in ch.part["backs"] else 1.0)
        w, h = max(int(round(ch.us[-1] * d)), 2), max(int(round(ch.vs[-1] * d)), 2)
        out.append((max(w, h), min(w, h)))
    return kit.pack(out, width)[1] if max(o[0] for o in out) + 2 <= width else 9999


def moved(corners, at, R, sx=1.0):
    """Corners carried to where the piece stands. sx < 0: mirrored."""
    M = R @ np.diag([sx, 1.0, 1.0])
    N = R @ np.diag([1.0 / sx, 1.0, 1.0])
    out = [(M @ p + at, kit.unit(N @ n), t) for p, n, t in corners]
    if sx < 0:
        out = [out[i + j] for i in range(0, len(out), 3) for j in (0, 2, 1)]
    return out


def car_place(cfg, name):
    """Middle of the car on the ground, the way it points, and for the estate the tip that puts its front wheels on the kerb."""
    q = cfg["cars"][name]
    k = carpark_cars.base.SPECS[name]
    mid = A(0.8, 0, (3.4 + k["middle"] + k["nose"] - k["tail"]) / 2)
    R = kit.turn(0, q["ry"], 0)
    at = A(q["at"][0], 0.004, q["at"][1])
    if q.get("nose"):                                              # it tips about the rear axle's wheels
        rear = A(0, 0, 0.62 - mid[2])
        T = kit.turn(-q["nose"], 0, 0)
        return at + R @ (rear - T @ rear) - R @ T @ mid, R @ T
    return at - R @ mid, R


def stand(cfg, name, meshes):
    """Pieces that were built round their own 0, 0 are put where they belong and joined: one mesh per material in the game."""
    out = {(name, layer): [] for _, layer in meshes}
    if name in CARS:
        at, R = car_place(cfg, name)
        for (_, layer), v in meshes.items():
            out[name, layer] += moved(v, at, R)
    elif name == "booth":
        q = cfg["booth"]
        for (_, layer), v in meshes.items():
            out[name, layer] += moved(v, A(q["at"][0], 0, q["at"][1]), kit.turn(0, q["ry"], 0))
    elif name == "fence":
        q, r = cfg["fence"], np.random.default_rng(cfg["seed"])
        zg = cfg["garages"]["z0"]
        x0, x1, z0, z1, (g0, g1) = -15.1, q["x1"], q["z0"], q["z1"], q["gate"]
        # going this way round, a piece's own +z (the arm of the barbed wire) looks out of the lot
        lines = [((x1, z0), (-9.75, z0)), ((x0, zg + 0.1), (x0, z1)), ((x0, z1), (g0 - 0.05, z1)), ((g1 + 0.05, z1), (x1, z1)), ((x1, z1), (x1, z0))]
        last = -1
        for a, b in lines:
            a, b = np.array(a, float), np.array(b, float)
            L = np.linalg.norm(b - a)
            n, d = max(int(round(L / q["span"])), 1), (b - a) / L
            for i in range(n):
                kind = int(r.choice([k for k in (0, 1, 2, 3, 1) if k != last]))
                last = kind
                p = a + d * L * i / n
                for layer in ("solid", "cut"):
                    out[name, layer] += moved(meshes["span%d" % kind, layer], A(p[0], 0, p[1]), kit.turn(0, np.degrees(np.arctan2(-d[1], d[0])), 0) @ np.diag([L / n / 2.5, 1, 1]))
        for piece, x, ry, sx in (("leafa", g0 + 0.04, 47.0, 1.0), ("leafb", g1 - 0.02, -24.0, -1.0)):      # one half open, one sagging into the mud where it stuck
            for layer in ("solid", "cut"):
                out[name, layer] += moved(meshes[piece, layer], A(x, 0, z1), kit.turn(0, ry, 0), sx)
        out[name, "solid"] += meshes["posts", "solid"]
    else:
        for (_, layer), v in meshes.items():
            out[name, layer] += v
    return out


def bake_set(args):
    name, cfg = args
    t0 = time.time()
    kit.Photos, kit.to_palette, pgr._now = pgr.Repo, pgr.few_colours, name
    for k in np.arange(1.55, 0.3, -0.03):                          # as fine as fits into 512 x 512
        kit.PPM = NORMAL_PPM * k
        s = kit.Set(cfg["seed"] + len(name))
        SETS[name](s) if name in CARS else SETS[name](s, cfg)
        if high(s) <= 512:
            break
    for piece in {c.part["piece"] for c in s.charts} - {q[3] for q in s.solids}:   # the kit wants something solid in every piece
        s.solids.append((A(0, -50, 0), np.eye(3), np.full(3, 0.01), piece))
    img, meshes, h = kit.bake(s, [], "-", 512, carpark_shapes.LIFT, place=False)
    save_png(img, os.path.join(MATS, name + ".png"))
    out = stand(cfg, name, meshes)
    for _, layer in out:
        tres(name, cut=layer == "cut", sides=layer == "cut")
    info, size = save_meshes(out, os.path.join(DATA, name), NOTE)
    return "CARPARK OK: %s %s px, %.0f px per metre, filled to %d, %d colours, bin %d B, %.0f s, %d triangles" % (
        name, img.shape[:2], kit.PPM, h, len(np.unique(img[..., :3].reshape(-1, 3), axis=0)), size, time.time() - t0, sum(i["corners"] for i in info) // 3)


def tile(args):
    return carpark_ground.paint(*args)


def bake_ground(cfg, pool):
    """All tiles share one set of 24 colours, or the seams would show."""
    t0, boxes = time.time(), carpark_ground.tiles(cfg)
    pics = pool.map(tile, [(cfg, b) for _, b in boxes], 1)
    count = {}
    for p in pics:
        c, n = np.unique(pgr._all_colours(p, 0.012).reshape(-1, 3), axis=0, return_counts=True)
        for a, b in zip(map(tuple, c), n):
            count[a] = count.get(a, 0) + int(b)
    best = set(sorted(count, key=lambda a: -count[a])[:pgr.COLOURS])
    keep, kit.NOT_USED = kit.NOT_USED, list(kit.NOT_USED) + [k for k, v in kit.PAL.items() if tuple((v * 255 + 0.5).astype(np.uint8)) not in best]
    for (n, _), p in zip(boxes, pics):
        img = pgr._all_colours(p, 0.012)
        save_png(np.dstack([img, np.full(img.shape[:2], 255, np.uint8)]), os.path.join(MATS, n + ".png"))
        tres(n, rough=0.92, spec=0.2)
    kit.NOT_USED = keep
    info, size = save_meshes({(n, "solid"): carpark_ground.tile_mesh(cfg, b) for n, b in boxes}, os.path.join(DATA, "ground"), NOTE)
    return "CARPARK OK: ground, %d tiles, %d colours, %d triangles, bin %d B, %.0f s" % (len(info), len(best), sum(i["corners"] for i in info) // 3, size, time.time() - t0)


def flat(name, pic):
    """A picture with see-through parts, cut to the palette. The far blocks keep their lit windows' colours, which the kit never uses for paint."""
    keep = kit.NOT_USED
    if name == "blocks":
        kit.NOT_USED = [k for k in keep if k not in ("SODIUM_LAMP", "TORCH_BULB", "FLASHLIGHT")]
        pgr._now, pgr.MUST["blocks"] = "blocks", WINDOWS
    solid = pic[..., 3] > 0.5
    rgb = np.where(solid[..., None], pic[..., :3], kit.PAL["TAR"])
    img = np.dstack([pgr.few_colours(rgb, 0.010), np.where(solid, 255, 0).astype(np.uint8)])
    kit.NOT_USED = keep
    save_png(img, os.path.join(MATS, name + ".png"))
    return "CARPARK OK: %s %s px, %d colours" % (name, img.shape[:2], len(np.unique(img[..., :3].reshape(-1, 3), axis=0)))


def weeds(cfg):
    """Dry plants as crossed cards (textures/photo/growth_cards.png: rows 0 twigs, 1 dock, 2 grass, 3 low tangle): in the strip behind the kerb, along the
    fence, at the foot of the garages and in the cracks."""
    q, out = cfg["weeds"], []
    r = np.random.default_rng(q["seed"])

    def plant(x, z, size, row):
        an, col, tall = r.uniform(0, np.pi), int(r.integers(4)), size * r.uniform(0.75, 1.15)
        u0, v0 = col / 4 + 0.004, row / 4 + 0.004
        lean, n = A(r.normal(0, 0.06), 0, r.normal(0, 0.06)), A(0, 1, 0)
        for k in range(2):
            d = A(np.cos(an + k * 1.45), 0, np.sin(an + k * 1.45)) * size / 2
            p, up = A(x, -0.01, z), A(0, tall, 0) + lean
            v = [(p - d + up, n, (u0, v0)), (p + d + up, n, (u0 + 0.242, v0)), (p + d, n, (u0 + 0.242, v0 + 0.242)), (p - d, n, (u0, v0 + 0.242))]
            out.extend(v[i] for i in (0, 1, 2, 0, 2, 3))
    work = cfg["cars"]["estate_3"]["at"][0]
    for _ in range(q["strip"]):
        x, z = r.uniform(-9.5, 14.6), r.uniform(-9.7, -7.9)
        if abs(x - work) > 1.3 or z < -8.7:
            plant(x, z, r.uniform(0.35, 0.8), int(r.choice([0, 1, 2, 2, 2, 3])))
    for _ in range(q["fence"]):
        side = r.random()
        x, z = (14.7 + r.normal(0, 0.12), r.uniform(-9.5, 9.5)) if side < 0.5 else (r.choice([r.uniform(-14.8, 2.2), r.uniform(8.0, 14.6)]), 9.68 + r.normal(0, 0.10))
        plant(x, z, r.uniform(0.35, 0.85), int(r.choice([0, 1, 2, 2])))
    for _ in range(q["garages"]):
        g = r.integers(0, len(cfg["garages"]["row"]))
        z = cfg["garages"]["z0"] - 3.08 * g - r.choice([0.02, 0.10, 0.2]) + r.normal(0, 0.05)
        plant(cfg["garages"]["x"] + 0.10, z, r.uniform(0.25, 0.55), int(r.choice([1, 2, 2, 3])))
    for _ in range(q["cracks"]):
        x, z = r.uniform(-9.0, 14.0), r.uniform(-7.0, 9.3)
        if abs(x - 5.0) > 1.8:
            plant(x, z, r.uniform(0.12, 0.26), int(r.choice([2, 3])))
    save_meshes({("weeds", "solid"): out}, os.path.join(DATA, "weeds"), NOTE)
    tres("weeds", pgr.PLANTS, cut=True, sides=True)
    return "CARPARK OK: weeds, %d triangles" % (len(out) // 3)


def main():
    cfg = json.load(open(os.path.join(DATA, "sample.json"), encoding="utf8"))
    os.makedirs(MATS, exist_ok=True)
    names = sys.argv[1:] or [*SETS, "ground", "puddles", "weeds", "blocks"]
    kit.Photos, kit.to_palette = pgr.Repo, pgr.few_colours
    with Pool(4) as pool:
        for line in pool.imap(bake_set, [(n, cfg) for n in names if n in SETS]):
            print(line, flush=True)
        if "ground" in names:
            print(bake_ground(cfg, pool))
    if "puddles" in names:
        pic, meshes = carpark_ground.puddles(cfg)
        print(flat("puddles", pic))
        save_meshes(meshes, os.path.join(DATA, "puddles"), NOTE)
        tres("puddles", cut=True, rough=0.30, spec=0.28)            # the one thing here that shines
    if "weeds" in names:
        print(weeds(cfg))
    if "blocks" in names:
        print(flat("blocks", carpark_ground.blocks()))


if __name__ == "__main__":
    main()
