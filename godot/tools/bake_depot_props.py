#!/usr/bin/env python3
"""Bakes depot 6's real-shaped props (#801): low-poly shapes with their own painted skin, one mesh per prop.

  python godot/tools/bake_depot_props.py <photo folder or "-"> [set...]        (needs Pillow + numpy)
  godot --headless --path godot --import

Shapes: one file per set (depot_cars_shapes.py). Paint and packing: cellar_props_kit.py; files are written by the helpers of
bake_cellar_props.py. A piece is modelled round its own origin: x = width (from 0), y up, z from the wall it backs on to
its front; scripts/depot6/depot6_shapes.gd stands it in a prop's frame. Per set it writes materials/depot6_props/<set>.png
(+ <set>.tres, <set>_cut.tres) and data/depot6/props_<set>.json + .bin (.bin layout: see bake_cellar_props.py).
<photo folder>/cc0/ holds the same Poly Haven photos as the cellar's bake; "-" paints with seeded noise instead of them.
The atlas keeps its .png.import (mipmaps on): after adding a NEW set switch "mipmaps/generate" on in it and import again.
"""
import os, sys, time
sys.dont_write_bytecode = True
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import cellar_props_kit as kit                                    # noqa: E402
from bake_cellar_props import save_meshes, save_png, write_materials  # noqa: E402
import depot_cars_shapes                                          # noqa: E402

DATA, MATS = os.path.join(HERE, "..", "data", "depot6"), os.path.join(HERE, "..", "materials", "depot6_props")
#        shapes, atlas width, brightness
SETS = {"cars": (depot_cars_shapes.cars, 1024, 1.1)}


def main():
    root = sys.argv[1]
    os.makedirs(MATS, exist_ok=True)
    for name in sys.argv[2:] or list(SETS):
        t0 = time.time()
        make, width, lift = SETS[name]
        s = kit.Set(801 + len(name))
        make(s)
        img, meshes, high = kit.bake(s, [], root if root == "-" else os.path.join(root, "cc0"), width, lift, place=False)
        path = os.path.join(MATS, "%s.png" % name)
        save_png(img, path)
        write_materials(name, {l for _, l in meshes}, MATS, "res://materials/depot6_props", name,
                        "Depot 6 props, set '%s', layer '%%s' (#801). Written by tools/bake_depot_props.py, never by hand." % name)
        info, size = save_meshes(meshes, os.path.join(DATA, "props_%s" % name),
                                 "Written by tools/bake_depot_props.py, never by hand (#801). Layout of the .bin: see tools/bake_cellar_props.py.")
        tri = {i["piece"]: 0 for i in info}
        for i in info:
            tri[i["piece"]] += i["corners"] // 3
        cols = len(np.unique(img[..., :3].reshape(-1, 3), axis=0))
        print("DEPOT PROPS OK: %s %dx%d px (filled to %d), triangles %s, %d colours, png %d B, bin %d B, %.0f s"
              % (name, img.shape[1], img.shape[0], high, tri, cols, os.path.getsize(path), size, time.time() - t0))


if __name__ == "__main__":
    main()
