#!/usr/bin/env python3
"""Bakes the whole night car park (#861): everything the accepted sample (bake_carpark_sample.py, #860) does not have yet. The sample's files stay as they are.

  python godot/tools/bake_carpark_site.py [lot_d .. lot_n] [garages_b] [skips] [kiosk] [trees] [kerb] [junk] [fence] [puddles] [ground]     (Pillow + numpy; no name = all, about 12 min)
  godot --headless --path godot --import
  godot --headless --path godot -s res://tools/build_carpark_site.gd

Sizes and places: data/carpark/site.json. Shapes: carpark_site_cars.py, carpark_site_shapes.py; ground: carpark_site_ground.py; kit, paint and limits are the sample's.
Out: materials/carpark/<name>.png (at most 512 px, 24 palette colours) + .tres, data/carpark/<name>.json + .bin (every piece round its own 0, 0),
data/carpark/cars.json (sizes, sill, converter). `fence` paints nothing: it writes the sample fence's single stretches, which use the sample's picture.
"""
import json, os, sys, time
sys.dont_write_bytecode = True
from multiprocessing import Pool
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import cellar_props_kit as kit                                          # noqa: E402
import bake_pgr_sample as pgr                                           # noqa: E402
import bake_carpark_sample as sample                                    # noqa: E402
from bake_cellar_props import save_meshes, save_png                     # noqa: E402
import carpark_cars, carpark_shapes                                     # noqa: E402
import carpark_site_cars as cars, carpark_site_ground as ground, carpark_site_shapes as shapes     # noqa: E402

DATA, MATS = sample.DATA, sample.MATS
NOTE = sample.NOTE = "Written by tools/bake_carpark_site.py, never by hand (#861)."
SETS = {**shapes.SETS, **cars.CARS}
PPM = kit.PPM


def fitted(name, make, seed):
    """The set at the finest pixels that fit into 512 x 512."""
    for k in np.arange(1.55, 0.25, -0.03):
        kit.PPM = PPM * k
        s = kit.Set(seed)
        make(s)
        if sample.high(s) <= 512:
            break
    for piece in {c.part["piece"] for c in s.charts} - {q[3] for q in s.solids}:   # the kit wants something solid in every piece
        s.solids.append((np.array([0.0, -50, 0]), np.eye(3), np.full(3, 0.01), piece))
    return s


def bake_set(args):
    name, cfg = args
    t0 = time.time()
    kit.Photos, kit.to_palette, pgr._now = pgr.Repo, pgr.few_colours, name
    s = fitted(name, (lambda s: SETS[name](s)) if name in cars.CARS else (lambda s: SETS[name](s, cfg)), cfg["seed"] + kit.hash_name(name) % 997)
    img, meshes, h = kit.bake(s, [], "-", 512, carpark_shapes.LIFT, place=False)
    save_png(img, os.path.join(MATS, name + ".png"))
    if name in cars.CARS:
        mid = cars.middle(name)
        meshes = {k: [(p - mid, n, t) for p, n, t in v] for k, v in meshes.items()}
    sample.tres(name)
    info, size = save_meshes(meshes, os.path.join(DATA, name), NOTE)
    return "CARPARK SITE OK: %s %s px, %.0f px per metre, filled to %d, %d colours, bin %d B, %.0f s, triangles %s" % (
        name, img.shape[:2], kit.PPM, h, len(np.unique(img[..., :3].reshape(-1, 3), axis=0)), size, time.time() - t0, {i["piece"]: i["corners"] // 3 for i in info})


def fence_parts(first):
    """The sample's fence baked once more only for its stretches (the same seed gives the same places in its picture, which stays untouched)."""
    kit.Photos, kit.to_palette, pgr._now = pgr.Repo, pgr.few_colours, "fence"
    s = fitted("fence", lambda s: carpark_shapes.fence(s, first), first["seed"] + len("fence"))
    img, meshes, _ = kit.bake(s, [], "-", 512, carpark_shapes.LIFT, place=False)
    from PIL import Image
    old = np.asarray(Image.open(os.path.join(MATS, "fence.png")).convert("RGBA"))
    same = float((old[..., :3] == img[..., :3]).all(-1).mean())
    if old.shape != img.shape or same < 0.99:
        raise SystemExit("the sample's fence.png is not what its painter gives (%.3f the same): bake the sample first" % same)
    info, size = save_meshes(meshes, os.path.join(DATA, "fence_parts"), NOTE)
    return "CARPARK SITE OK: fence stretches, picture %.4f the same, %s" % (same, {i["piece"] + "/" + i["layer"]: i["corners"] // 3 for i in info})


def numbers(first):
    """cars.json: size over everything, the height of the sill and the middle of the converter, all from the car's middle on the ground."""
    out = {}
    for name in cars.CARS:
        bin_ = open(os.path.join(DATA, name + ".bin"), "rb").read()
        n = sum(m["vertices"] for m in json.load(open(os.path.join(DATA, name + ".json"), encoding="utf8"))["meshes"])
        p = np.ndarray((n, 7), "<i2", bin_[:n * 14])[:, :3] * 0.0005
        k = cars.base.SPECS[name]
        out[name] = {"size": [round(float(2 * max(-p[:, 0].min(), p[:, 0].max())), 2), round(float(p[:, 1].max()), 2), round(float(2 * max(-p[:, 2].min(), p[:, 2].max())), 2)], "sill": round(0.225 + k["lift"], 2)}
        if name in cars.WORK:
            out[name]["cat"] = [round(float(v), 2) for v in cars.converter(name)]
    q = first["cars"]["estate_3"]                                  # the sample's estate stands tipped on the kerb
    at, R = sample.car_place(first, "estate_3")
    k = carpark_cars.base.SPECS["estate_3"]
    mid = cars.middle("estate_3")
    w = at + R @ (cars.converter("estate_3") + mid) - np.array([q["at"][0], 0, q["at"][1]])
    c = kit.turn(0, q["ry"], 0).T @ w
    out["estate_3"] = {"size": q["size"], "sill": 0.42, "cat": [round(float(v), 2) for v in c]}
    for name in ("saloon_1", "saloon_2"):
        out[name] = {"size": first["cars"][name]["size"], "sill": 0.0}
    with open(os.path.join(DATA, "cars.json"), "w", encoding="utf8", newline="\n") as f:
        f.write('{\n  "_comment": "%s Each parked car from its middle on the ground, bonnet to +z: size x, y, z; sill = how high the body starts; cat = middle of the converter.",\n' % NOTE)
        f.write(",\n".join('  "%s": %s' % (n, json.dumps(v)) for n, v in out.items()) + "\n}\n")
    return out


def tile(args):
    return ground.paint(*args)


def bake_ground(cfg, pool):
    """All tiles share one set of 24 colours, or the seams would show."""
    t0, boxes = time.time(), ground.tiles(cfg)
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
        sample.tres(n, rough=0.92, spec=0.2)
    kit.NOT_USED = keep
    info, size = save_meshes({(n, "solid"): ground.tile_mesh(cfg, b) for n, b in boxes}, os.path.join(DATA, "site_ground"), NOTE)
    return "CARPARK SITE OK: ground, %d tiles, %d colours, %d triangles, bin %d B, %.0f s" % (len(info), len(best), sum(i["corners"] for i in info) // 3, size, time.time() - t0)


def main():
    cfg = json.load(open(os.path.join(DATA, "site.json"), encoding="utf8"))
    first = json.load(open(os.path.join(DATA, "sample.json"), encoding="utf8"))
    names = sys.argv[1:] or [*SETS, "fence", "puddles", "ground"]
    kit.Photos, kit.to_palette = pgr.Repo, pgr.few_colours
    with Pool(4) as pool:
        for line in pool.imap(bake_set, [(n, cfg) for n in names if n in SETS]):
            print(line, flush=True)
        if "fence" in names:
            print(fence_parts(first), flush=True)
        cfg["sizes"] = {n: v["size"] for n, v in numbers(first).items()}
        if "puddles" in names:
            pic, meshes = ground.puddles(cfg)
            print(sample.flat("site_puddles", pic))
            save_meshes(meshes, os.path.join(DATA, "site_puddles"), NOTE)
            sample.tres("site_puddles", cut=True, rough=0.30, spec=0.28)
    if "ground" in names:                                              # a new pool: the sizes and the shared colours are only known now
        with Pool(4) as pool:
            print(bake_ground(ground.cfg_all(cfg, first), pool), flush=True)


if __name__ == "__main__":
    main()
