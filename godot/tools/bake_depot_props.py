#!/usr/bin/env python3
"""Bakes depot 6's real-shaped props (#801): low-poly shapes with their own painted skin, one mesh per prop.

  python godot/tools/bake_depot_props.py <photo folder or "-"> [set...]        (needs Pillow + numpy)
  godot --headless --path godot --import

Shapes: one file per set (depot_cars_shapes.py). Paint and packing: cellar_props_kit.py; files are written by the helpers of
bake_cellar_props.py. A piece is modelled round its own origin: x = width (from 0), y up, z from the wall it backs on to
its front; scripts/depot6/depot6_shapes.gd stands it in a prop's frame. Per set it writes materials/depot6_props/<set>.png
(+ <set>.tres, <set>_cut.tres) and data/depot6/props_<set>.json + .bin (.bin layout: see bake_cellar_props.py).
<photo folder>/cc0/ holds the same Poly Haven photos as the cellar's bake; "-" paints with seeded noise instead of them.
The atlas needs mipmaps: the bake switches them on in <set>.png.import itself (or writes a first one for a new set).

Adding a new set (#802):
  1. depot_<set>_shapes.py: one function that adds the pieces to a kit.Set (see depot_cars_shapes.cars).
  2. depot_<set>_paint.py: its painter(s), built on depot_paint.py with the object's own numbers; the shapes file puts
     them in kit.MATS under a new name (MATS["car"] = paint.car).
  3. A line in SETS below.
  4. Bake, then import (both commands above).
  5. In the game call Depot6Shapes.place(zone, "<set>", "<piece>", frame), as depot6_garages.gd does; depot6_shapes.gd
     finds the files by the set's name, nothing to register there.
  6. godot --headless --path godot -s res://tools/depot6_index.gd (refreshes data/depot6/INDEX.md).
"""
import os, sys, time
sys.dont_write_bytecode = True
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import cellar_props_kit as kit                                    # noqa: E402
from bake_cellar_props import save_meshes, save_png, write_materials  # noqa: E402
import depot_cars_shapes                                          # noqa: E402
import depot_canteen_shapes                                       # noqa: E402
import depot_foundry_sides                                        # noqa: E402
import depot_foundry_shapes                                       # noqa: E402
import depot_foundry_windows                                      # noqa: E402
import depot_works_shapes                                         # noqa: E402
import depot_works_roofs_shapes                                   # noqa: E402
import depot_works_gates_shapes                                   # noqa: E402
import depot_works_garage_shapes                                  # noqa: E402
import depot_works_mast_shapes                                    # noqa: E402
import depot_magazyn_roofs_shapes                                 # noqa: E402
import depot_magazyn_yard_shapes                                  # noqa: E402
import depot_stops_shapes                                         # noqa: E402
import depot_machines_shapes                                      # noqa: E402
import depot_heat_shapes                                          # noqa: E402
import depot_annex_shapes                                         # noqa: E402
import depot_node_shapes                                          # noqa: E402
import depot_wild_shapes                                          # noqa: E402
import depot_yard_overgrown_shapes                                # noqa: E402
import depot_yard_table_shapes                                    # noqa: E402
import depot_water_shapes                                         # noqa: E402
import depot_infra_shapes                                         # noqa: E402
import depot_infra_north_shapes                                   # noqa: E402
import depot_fence_shapes                                         # noqa: E402
import depot_bus_stop_shapes                                      # noqa: E402
import depot_pond_shapes                                          # noqa: E402
import depot_coal_shapes                                          # noqa: E402
import depot_crane_shapes                                         # noqa: E402
import depot_canteen_hall_shapes                                  # noqa: E402
import depot_canteen_rest_shapes                                  # noqa: E402
import depot_canteen_kitchen_shapes                               # noqa: E402
import depot_stolowka_shapes                                      # noqa: E402
import depot_stolowka_roofs                                       # noqa: E402

DATA, MATS = os.path.join(HERE, "..", "data", "depot6"), os.path.join(HERE, "..", "materials", "depot6_props")
#        shapes, atlas width, brightness
SETS = {"cars": (depot_cars_shapes.cars, 1024, 1.1), "canteen": (depot_canteen_shapes.canteen, 2048, 1.0),
        "stops": (depot_stops_shapes.stops, 512, 1.0), "foundry": (depot_foundry_shapes.foundry, 2048, 1.0),
        "foundry_west": (depot_foundry_sides.west, 2048, 1.0), "foundry_south": (depot_foundry_sides.south, 2048, 1.0),
        "foundry_east": (depot_foundry_sides.east, 2048, 1.0),
        "heat": (depot_heat_shapes.heat, 1024, 1.0),
        "annex": (depot_annex_shapes.annex, 1024, 1.0),
        "node": (depot_node_shapes.node, 1024, 1.0),
        "wild": (depot_wild_shapes.wild, 1024, 0.98),
        "yardgrown": (depot_yard_overgrown_shapes.yardgrown, 1024, 1.25),
        "yardthings": (depot_yard_table_shapes.yardthings, 1024, 1.25),
        "infra": (depot_infra_shapes.infra, 1024, 0.98),
        "infra_north": (depot_infra_north_shapes.north, 1024, 0.98),
        "water": (depot_water_shapes.water, 1024, 1.15),
        "mesh_fence": (depot_fence_shapes.mesh_fence, 1024, 1.12),
        "bus_stop": (depot_bus_stop_shapes.bus_stop, 1024, 1.1),
        "pond": (depot_pond_shapes.pond, 1024, 1.0),
        "machines": (depot_machines_shapes.machines, 1024, 1.0),
        "coal_heap": (depot_coal_shapes.coal_heap, 1024, 1.0), "hall_crane": (depot_crane_shapes.hall_crane, 1024, 1.0),
        "works_gates": (depot_works_gates_shapes.gates, 1024, 1.0), "magazyn_yard": (depot_magazyn_yard_shapes.yard, 1024, 1.0),
        **depot_works_garage_shapes.SETS, "works_dyspoz_mast": (depot_works_mast_shapes.mast, 512, 1.0),
        "roofs_chimney": (depot_works_roofs_shapes.chimney, 2048, 1.0), "roofs_kotlarnia": (depot_works_roofs_shapes.kotlarnia, 1024, 1.0),
        "roofs_elektrownia": (depot_works_roofs_shapes.elektrownia, 1024, 1.0), "roofs_nastElek": (depot_works_roofs_shapes.nastElek, 1024, 1.0),
        "roofs_halaWoz": (depot_works_roofs_shapes.halaWoz, 2048, 1.0),
        "roofs_sklad2": (depot_magazyn_roofs_shapes.sklad2, 1024, 1.0)}
SETS.update({depot_stolowka_shapes.set_name(*k): (depot_stolowka_shapes.maker(*k), 2048, 1.0) for k in depot_stolowka_shapes.listed()})      # #1274
SETS.update(roofs_stolowka=(depot_stolowka_roofs.stolowka, 1024, 1.0), roofs_laznia=(depot_stolowka_roofs.laznia, 1024, 1.0))
SETS.update(canteen_hall=(depot_canteen_hall_shapes.hall, 1024, 1.0))                                                                         # #1280
SETS.update(canteen_rest=(depot_canteen_rest_shapes.rest, 1024, 1.0), canteen_kitchen=(depot_canteen_kitchen_shapes.kitchen, 1024, 1.0))
# The walls of the works buildings (#1175) are made from data: works_<building>_<side>. Any wall can be baked; those in works_looks.json are in the game.
WORKS = [depot_works_shapes.set_name(*q) for q in depot_works_shapes.listed()]


def recipe(name):
    return (depot_works_shapes.maker(name), 2048, 1.0) if name.startswith("works_") and name not in SETS else SETS[name]


def mipmaps_on(png):
    """Without them the atlas shimmers at a distance. A new set has no .import yet: Godot keeps this short one and fills it in."""
    path = png + ".import"
    if not os.path.exists(path):
        text = '[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n\n[params]\n\nmipmaps/generate=true\n'
    else:
        with open(path, encoding="utf8", newline="") as f:
            old = f.read()
        text = old.replace("mipmaps/generate=false", "mipmaps/generate=true")
        if text == old:
            return
    with open(path, "w", encoding="utf8", newline="") as f:
        f.write(text)


def one(make, seed, root, width, lift):
    s = kit.Set(seed)
    make(s)
    img, meshes, high = kit.bake(s, [], root if root == "-" else os.path.join(root, "cc0"), width, lift, place=False)
    if hasattr(s, "skin"):
        print("shells.json skins: " + s.skin)
    if hasattr(s, "remesh"):                                      # a set may cut its painted faces into finer shapes (#804)
        s.remesh(meshes)
    if hasattr(s, "later"):                                       # pieces added later: this picture stays as it is in the corner of a wider one (#609)
        blocks, fill = [(img, meshes, 0, 0)], [img.shape[0], 0]
        for i, extra in enumerate(s.later):
            im2, more, _ = one(extra, seed + 100 * (i + 1), root, width, lift)
            col = int(fill[1] < fill[0])
            blocks.append((im2, more, col * width, fill[col]))
            fill[col] += im2.shape[0]
        high = max(fill)
        big, meshes = np.zeros((high, 2 * width, 4), img.dtype), {}
        big[:] = img[-1, -1]
        for im, ms, x, y in blocks:
            h = im.shape[0]
            big[y:y + h, x:x + width] = im
            meshes.update({key: [(p, n, ((uv[0] * width + x) / (2 * width), (uv[1] * h + y) / high)) for p, n, uv in m] for key, m in ms.items()})
        img = big
    return img, meshes, high


def main():
    root = sys.argv[1]
    os.makedirs(MATS, exist_ok=True)
    for name in sys.argv[2:] or list(SETS) + WORKS:
        t0 = time.time()
        make, width, lift = recipe(name)
        img, meshes, high = one(make, 801 + len(name), root, width, lift)
        path = os.path.join(MATS, "%s.png" % name)
        save_png(img, path)
        mipmaps_on(path)
        write_materials(name, {l for _, l in meshes}, MATS, "res://materials/depot6_props", name,
                        "Depot 6 props, set '%s', layer '%%s' (#801). Written by tools/bake_depot_props.py, never by hand." % name)
        info, size = save_meshes(meshes, os.path.join(DATA, "props_%s" % name),
                                 "Written by tools/bake_depot_props.py, never by hand (#801). Layout of the .bin: see tools/bake_cellar_props.py.")
        if name.startswith("foundry"):
            depot_foundry_windows.write()
        if name in WORKS or name.startswith(("works_stolowka", "works_laznia")):
            depot_foundry_windows.write_works()
        if name in WORKS + list(depot_works_garage_shapes.WALLS):
            depot_works_garage_shapes.write_window()
        tri = {i["piece"]: 0 for i in info}
        for i in info:
            tri[i["piece"]] += i["corners"] // 3
        cols = len(np.unique(img[..., :3].reshape(-1, 3), axis=0))
        print("DEPOT PROPS OK: %s %dx%d px (filled to %d), triangles %s, %d colours, png %d B, bin %d B, %.0f s"
              % (name, img.shape[1], img.shape[0], high, tri, cols, os.path.getsize(path), size, time.time() - t0))


if __name__ == "__main__":
    main()
