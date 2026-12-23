#!/usr/bin/env python3
"""Bakes the pictures of the goods on the depot 6 store racks (#869), laid on by shaders/prop_photo.gdshader.

  python godot/tools/bake_store_goods.py     (needs Pillow + numpy, no photo folder)

Made only from pictures already in textures/photo (small results of our own and CC0 photos), put onto other palette colours:
  carton  gallery_paper (creases, blotches)                                          = old cardboard:  base | pale / dirty | damp
  wood    gallery_wood (the same grain)                                               = crate boards gone grey:  base | pale / dirty | dry
  copper  rolling_steel + rolling_rust (scratches, oxide)                             = old copper wire: dark brown | worn bare / black | green
store_<name>.png, 512 x 512 px = four pictures of 256 px (4 m at 64 px/m). At most 24 palette colours each.
"""
import os
import numpy as np
from PIL import Image
import bake_photo_tex as B
import bake_photo_rolling as R

N = 256


def quarter(name, i):
    a = np.asarray(Image.open(os.path.join(B.OUT, name + ".png")).convert("RGB"), float) / 255
    y, x = i // 2 * N, i % 2 * N
    return R.detail(a[y:y + N, x:x + N], 14)


def four(name, d, bases, contrast, colours, pal, allowed):
    a = [R.paint(d[i], R.colour(pal, bases[i]), contrast[i], 0.12) for i in range(4)]
    R.save(name, np.clip(np.vstack([np.hstack(a[:2]), np.hstack(a[2:])]), 0, 1), pal, [c for c in colours.split() if c in pal], allowed)


def ladder(name, d, steps, drawn, pal, allowed):
    """Patches of whole palette colours (or streaks, drawn out along the grain): dithering showed as a grid of dots up close."""
    out = []
    for i in range(4):
        g = B.lum(d[i])
        for shift in (1, 2, 4)[:drawn]:                                               # drawn out along the grain, still closed on all sides
            g = g + np.roll(g, shift, 0) + np.roll(g, -shift, 0)
        g = R.evenly(g)
        a, top = np.zeros((N, N, 3)), 0.0
        for shade, share in steps[i]:
            a[g >= top] = pal[shade]
            top += share
        out.append(a)
    px = (np.vstack([np.hstack(out[:2]), np.hstack(out[2:])]) * 255 + 0.5).astype(np.uint8)
    assert {tuple(c) for c in px.reshape(-1, 3).tolist()} <= {tuple(c) for c in allowed}
    Image.fromarray(px).convert("P", palette=Image.ADAPTIVE, colors=32).save(os.path.join(B.OUT, name + ".png"), optimize=True)


def main():
    pal = B.read_palette()
    allowed = {tuple((v * 255 + 0.5).astype(int)) for v in pal.values()}
    ladder("store_carton", [quarter("gallery_paper", i) for i in range(4)], [
        [("LOCUST_POD", 0.15), ("GUARD_BROW", 0.35), ("WOOD", 0.15), ("GUARD_MOUSTACHE", 0.35)],
        [("DIRT", 0.25), ("GUARD_MOUSTACHE", 0.50), ("GUARD_FUR", 0.25)],
        [("MUD", 0.20), ("ROBINIA_BARK", 0.45), ("WOOD_DARK", 0.35)],
        [("WOOD_DARK", 0.55), ("LOCUST_POD", 0.45)]], 0, pal, allowed)
    ladder("store_wood", [quarter("gallery_wood", i) for i in range(4)], [
        [("WOOD_DARK", 0.12), ("GUARD_BROW", 0.33), ("WOOD", 0.30), ("GUARD_MOUSTACHE", 0.25)],
        [("GUARD_BROW", 0.15), ("GUARD_MOUSTACHE", 0.50), ("GUARD_FUR", 0.35)],
        [("MUD", 0.15), ("ROBINIA_BARK", 0.40), ("WOOD_DARK", 0.35), ("GUARD_BROW", 0.10)],
        [("MORTAR_DARK", 0.25), ("GUARD_BROW", 0.30), ("CONCRETE_DARK", 0.45)]], 3, pal, allowed)
    rust = quarter("rolling_rust", 1)
    d = [quarter("rolling_steel", i) * 0.7 + rust * 0.5 for i in range(4)]
    four("store_copper", d, [{"RUST": 0.55, "WOOD_DARK": 0.30, "SOOT": 0.15}, {"RUST_BRIGHT": 0.50, "COPPER_DARK": 0.10, "RUST": 0.40},
                             {"SOOT": 0.6, "RUST": 0.4}, {"PAINT_GREEN_FADED": 0.35, "OIL_GREEN_DARK": 0.35, "RUST": 0.3}], [0.030, 0.036, 0.020, 0.030],
         "RUST WOOD_DARK SOOT MUD ROBINIA_BARK LOCUST_POD BRICK_SOOT FLOORBOARDS VARNISH RUST_BRIGHT COPPER_DARK OIL_GREEN_DARK MOSS PAINT_GREEN_FADED GUARD_GREEN CINDER", pal, allowed)


if __name__ == "__main__":
    main()
