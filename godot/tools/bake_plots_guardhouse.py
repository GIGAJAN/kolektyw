#!/usr/bin/env python3
"""Bakes the watchman's hut by the gate of the allotments (#833). One picture for all of it.

  python godot/tools/bake_plots_guardhouse.py        (Pillow + numpy)
  godot --headless --path godot --import
  godot --headless --path godot -s res://tools/build_plots_guardhouse.gd

Sizes: data/plots/guardhouse.json. Shapes: plots_guardhouse_shapes.py. The painting, packing and limits are the sheds' (bake_plots_sheds.py).
Out: materials/plots/site_guardhouse.png (at most 512 px, 24 palette colours), data/plots/site_guardhouse.json + .bin.
"""
import json, os, sys
sys.dont_write_bytecode = True

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import bake_plots_sheds as sheds                   # noqa: E402
import plots_guardhouse_shapes as shapes           # noqa: E402

sheds.KEEP["guardhouse"] = ("GLASS_BLOCK", "TILE_GREEN_GREY", "OIL_GREEN_LIGHT", "GLASS_DIRTY", "WHITEWASH_LIGHT", "PLASTER", "RUST", "VARNISH", "FLOORBOARDS")
sheds.site.SETS.update(shapes.SETS)
sheds.site.NOTE = "Written by tools/bake_plots_guardhouse.py, never by hand (#833)."

if __name__ == "__main__":
    print(sheds.bake(("guardhouse", json.load(open(os.path.join(sheds.site.DATA, "guardhouse.json"), encoding="utf8")))))
