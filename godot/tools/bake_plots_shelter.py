#!/usr/bin/env python3
"""Bakes the lean-to on the allotments (#830): walls, roof, what is inside, what stands in front.

  python godot/tools/bake_plots_shelter.py [walls] [roof] [in] [yard]        (Pillow + numpy; no name = all)
  godot --headless --path godot --import
  godot --headless --path godot -s res://tools/build_plots_shelter.gd

Sizes: data/plots/shelter.json. Shapes: plots_shelter_shapes.py. The painting, packing and limits are the site's (bake_plots_site.py).
Out: materials/plots/site_shelter_<set>.png (at most 512 px, 24 palette colours), data/plots/site_shelter_<set>.json + .bin.
"""
import json, os, sys
sys.dont_write_bytecode = True
from multiprocessing import Pool

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import bake_plots_site as site                     # noqa: E402
import plots_shelter_shapes as shelter             # noqa: E402

# Under a warm lamp the coarse colour steps of the screen (retro.gdshader) turn these brick reds into a bright red: old brick and rust stay brown here.
site.kit.NOT_USED += ["BRICK_DARK", "BRICK_RED", "OXIDE_RED", "GUARD_VEINS", "GUARD_CAPILLARIES", "GUARD_RIBBON", "GUARD_NOSTRIL", "EYE_LID_RIM"]
site.SETS.update(shelter.SETS)
site.NOTE = "Written by tools/bake_plots_shelter.py, never by hand (#830)."


def main():
    cfg = json.load(open(os.path.join(site.DATA, "shelter.json"), encoding="utf8"))
    names = [n for n in shelter.SETS if not sys.argv[1:] or n.split("_")[1] in sys.argv[1:]]
    with Pool() as pool:
        for line in pool.imap_unordered(site.bake_set, [(n, cfg) for n in names], 1):
            print(line, flush=True)


if __name__ == "__main__":
    main()
