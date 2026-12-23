#!/usr/bin/env python3
"""Bakes the space elevator on the allotments (#831), all its stages.

  python godot/tools/bake_plots_elevator.py [ground] [mast] [top]        (Pillow + numpy; no name = all)
  godot --headless --path godot --import
  godot --headless --path godot -s res://tools/build_plots_elevator.gd

Sizes: data/plots/elevator.json. Shapes: plots_elevator_shapes.py. The painting, packing and limits are the site's (bake_plots_site.py).
Out: materials/plots/site_elev_<set>.png (at most 512 px, 24 palette colours), data/plots/site_elev_<set>.json + .bin. The .bin holds at most
16 m each way, so the shapes are written SHRUNK ("shrink" in elevator.json) and build_plots_elevator.gd puts them back to size.
"""
import json, os, sys
sys.dont_write_bytecode = True
from multiprocessing import Pool

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import bake_plots_shelter                          # noqa: E402,F401  (its warm lamp's rule: old rust stays brown here too)
import bake_plots_site as site                     # noqa: E402
import plots_elevator_shapes as shapes             # noqa: E402

CFG = json.load(open(os.path.join(site.DATA, "elevator.json"), encoding="utf8"))
_save = site.save_meshes
site.save_meshes = lambda meshes, base, note: _save({k: [(p * CFG["shrink"], n, uv) for p, n, uv in v] for k, v in meshes.items()}, base, note)
site.SETS.update(shapes.SETS)
site.NOTE = "Written by tools/bake_plots_elevator.py, never by hand (#831)."


def main():
    names = [n for n in shapes.SETS if not sys.argv[1:] or n.split("_")[1] in sys.argv[1:]]
    with Pool() as pool:
        for line in pool.imap_unordered(site.bake_set, [(n, CFG) for n in names], 1):
            print(line, flush=True)


if __name__ == "__main__":
    main()
