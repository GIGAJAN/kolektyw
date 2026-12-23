#!/usr/bin/env python3
"""Bakes the two working sheds on the allotments (#832): the one with the stove and the one with the bench. One picture each.

  python godot/tools/bake_plots_sheds.py [stove] [bench]        (Pillow + numpy; no name = both)
  godot --headless --path godot --import
  godot --headless --path godot -s res://tools/build_plots_sheds.gd

Sizes: data/plots/sheds.json. Shapes: plots_sheds_shapes.py. The painting, packing and limits are the site's (bake_plots_site.py).
Out: materials/plots/site_shed_<name>.png (at most 512 px, 24 palette colours), data/plots/site_shed_<name>.json + .bin.
"""
import json, os, sys
sys.dont_write_bytecode = True
from multiprocessing import Pool

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import numpy as np                                 # noqa: E402
import bake_plots_site as site                     # noqa: E402
import plots_sheds_shapes as sheds                 # noqa: E402

# As in the lean-to: under a warm light the coarse colour steps of the screen turn brick reds into a bright red, so rust and brick stay brown.
site.kit.NOT_USED += ["BRICK_DARK", "BRICK_RED", "OXIDE_RED", "GUARD_VEINS", "GUARD_CAPILLARIES", "GUARD_RIBBON", "GUARD_NOSTRIL", "EYE_LID_RIM"]
# Skin, hair and clothes of people and dogs: dozens of near-equal browns that would eat the 24 places of a picture and leave no green, no copper.
site.kit.NOT_USED += [n for n in site.kit.PAL if n.startswith(("GUARD_", "BUM_", "DOG_")) and n not in ("GUARD_BOOTS", "GUARD_OLD_CAP_TOP", "GUARD_OLD_COAT", "GUARD_OLD_COAT_DARK", "GUARD_BRASS", "GUARD_GREEN")] + ["GRID_FILLED", "PANEL_DARK"]
KEEP = {"shed_stove": ("PAINT_GREEN_FADED", "WHITEWASH_DARK", "RUST", "COPPER_DARK", "VARNISH", "CINDER"),   # small things that would lose the count
        "shed_bench": ("PAINT_GREEN_FADED", "OIL_GREEN_DARK", "WHITEWASH_LIGHT", "RUST", "COPPER_DARK", "COPPER", "VARNISH")}
site.SETS.update({"shed_" + n: f for n, f in sheds.SETS.items()})
site.NOTE = "Written by tools/bake_plots_sheds.py, never by hand (#832)."


def bake(args):
    """As the site's bake, but the 24 colours always hold KEEP and the near-black; the rest is what the picture has most of."""
    kit, sample = site.kit, site.sample
    byte = lambda n: tuple((kit.PAL[n] * 255 + 0.5).astype(np.uint8))

    def few(rgb, dither=0.010):
        old = list(kit.NOT_USED)
        cols, n = np.unique(sample._all_colours(rgb, dither).reshape(-1, 3), axis=0, return_counts=True)
        best = {byte(k) for k in KEEP[args[0]] + ("NEAR_BLACK",)}
        for c in cols[np.argsort(-n)]:
            if len(best) < sample.COLOURS:
                best.add(tuple(c))
        kit.NOT_USED = old + [k for k in kit.PAL if byte(k) not in best]
        try:
            return sample._all_colours(rgb, dither)
        finally:
            kit.NOT_USED = old
    sample.few_colours = few
    return site.bake_set(args)


def main():
    cfg = json.load(open(os.path.join(site.DATA, "sheds.json"), encoding="utf8"))
    names = [n for n in sheds.SETS if not sys.argv[1:] or n in sys.argv[1:]]
    with Pool(2) as pool:
        for line in pool.imap_unordered(bake, [("shed_" + n, cfg[n]) for n in names], 1):
            print(line, flush=True)


if __name__ == "__main__":
    main()
