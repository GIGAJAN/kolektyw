#!/usr/bin/env python3
"""Bakes the sheds you can put up on the allotments and the ruins they start from (#834). One picture each.

  python godot/tools/bake_plots_build.py [shed] [ruin]        (Pillow + numpy; no name = both)
  godot --headless --path godot --import
  godot --headless --path godot -s res://tools/build_plots_build.gd

Sizes, prices and the words on the board: data/plots/build.json. Shapes: plots_build_shapes.py. Painting and limits are those of the
other two sheds (bake_plots_sheds.py).
Out: materials/plots/site_build_<id>_<shed|ruin>.png (at most 512 px, 24 palette colours), data/plots/site_build_<id>_<shed|ruin>.json + .bin.
"""
import json, os, sys
sys.dont_write_bytecode = True
from multiprocessing import Pool

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bake_plots_sheds as sheds                   # noqa: E402
import plots_build_shapes as shapes                # noqa: E402

site = sheds.site
KEEP = {"shed": ("PAINT_GREEN_FADED", "WHITEWASH_LIGHT", "WHITEWASH_DARK", "GLASS_DIRTY", "CIRCUIT_GREEN", "COPPER_DARK", "VARNISH", "ALUMINIUM", "GUARD_OLD_COAT", "RUST", "CINDER"),
        "ruin": ("WHITEWASH_LIGHT", "WHITEWASH_DARK", "GRASS_DARK", "MOSS", "GRASS_DULL", "PAINT_GREEN_FADED", "RUST")}
site.NOTE = "Written by tools/bake_plots_build.py, never by hand (#834)."


def main():
    cfg = json.load(open(os.path.join(site.DATA, "build.json"), encoding="utf8"))
    jobs = []
    for one in cfg["sheds"]:
        for part, make in shapes.SETS.items():
            if sys.argv[1:] and part not in sys.argv[1:]:
                continue
            name = "build_%s_%s" % (one["id"], part)
            site.SETS[name] = make
            sheds.KEEP[name] = KEEP[part]
            jobs.append((name, one))
    with Pool(2) as pool:
        for line in pool.imap_unordered(sheds.bake, jobs, 1):
            print(line, flush=True)


if __name__ == "__main__":
    main()
