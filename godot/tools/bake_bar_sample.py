#!/usr/bin/env python3
"""Bakes the look sample of the seedy station bar (#1123): the counter corner.

  python godot/tools/bake_bar_sample.py [north east plain floor ceiling top counter bottles glass things phone papers]     (Pillow + numpy; no name = all, 4 at a time)
  godot --headless --path godot --import
  godot --headless --path godot -s res://tools/build_bar_sample.gd

Sizes and places: data/bar/sample.json. Shapes: bar_shapes.py, paint: bar_paint.py; the kit under them is the cellar's (cellar_props_kit.py), as in the car park.
Out: materials/bar/<name>.png (at most 512 x 512 px and 24 palette colours each) + .tres, data/bar/<name>.json + .bin (meshes in world metres).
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
import bar_shapes                                                       # noqa: E402

DATA, MATS = os.path.join(HERE, "..", "data", "bar"), os.path.join(HERE, "..", "materials", "bar")
NOTE = "Written by tools/bake_bar_sample.py, never by hand (#1123)."
# Few pixels, but they carry the picture: the 24-colour count must not drop them.
MUST = {"papers": "GUARD_ARMBAND GUARD_RIBBON SAFETY_YELLOW_FADED BLUEPRINT LAMPERIA_GREEN VARNISH SOOT", "things": "GUARD_RIBBON COAL TEXT_PAPER WOOL OXIDE_RED BRICK_SOOT",
        "top": "ALUMINIUM_LIGHT ALUMINIUM RUST_BRIGHT COAL", "bottles": "CIRCUIT_GREEN OIL_GREEN_DARK VARNISH_LIGHT GUARD_RIBBON WALLPAPER_LIGHT", "north": "BRICK_RED BRICK_DARK BRICK_SOOT",
        "east": "BRICK_RED BRICK_DARK BRICK_SOOT", "phone": "TEXT_PAPER GUARD_RIBBON COAL MORTAR_GREY WALLPAPER_DARK FENCE_GREY SILICATE ALUMINIUM LEAD_GREY CINDER SOOT WOOD_DARK WOOD", "glass": "WHITEWASH_LIGHT GUARD_ARMBAND"}
FRESH = "CIRCUIT_GREEN GUARD_COCKADE LOCO_GREEN LAMPERIA_LINE GUARD_BOTTLE OIL_GREEN_DARK OIL_GREEN_LIGHT".split()     # greens too deep for paint that has stood in smoke
NEVER = {"north": FRESH, "east": FRESH, "plain": FRESH, "floor": ["BRICK_RED", "BRICK_LIGHT", "BRICK_DARK"], "things": ["BRICK_RED", "BRICK_LIGHT"]}
LIFT = 1.12
CLEAR = (0.16, 0.85)                                                    # how solid clear glass is: its dark body, its bright rim


def tres(stem, picture, mode="", rough=0.88, spec=0.22):
    t = '[gd_resource type="StandardMaterial3D" format=3]\n\n[ext_resource type="Texture2D" path="res://materials/bar/%s.png" id="1_t"]\n\n; %s\n[resource]\n' % (picture, NOTE)
    t += {"cut": "transparency = 2\nalpha_scissor_threshold = 0.4\ncull_mode = 2\n", "glass": "transparency = 1\ncull_mode = 2\n"}.get(mode, "")
    t += 'albedo_texture = ExtResource("1_t")\nroughness = %s\nmetallic_specular = %s\ntexture_filter = 2\ntexture_repeat = false\n' % (rough, spec)
    with open(os.path.join(MATS, stem + ".tres"), "w", encoding="utf8", newline="\n") as f:
        f.write(t)


def high(s, width=512):
    """How tall the picture of this set would get."""
    out = []
    for ch in s.charts:
        d = ch.part["dens"] * (ch.part["back"] if getattr(ch, "face", "quad") in ch.part["backs"] else 1.0)
        w, h = max(int(round(ch.us[-1] * d)), 2), max(int(round(ch.vs[-1] * d)), 2)
        out.append((max(w, h), min(w, h)))
    return kit.pack(out, width)[1] if max(o[0] for o in out) + 2 <= width else 9999


def bake_set(args):
    name, cfg = args
    t0 = time.time()
    kit.Photos, kit.to_palette, pgr._now = pgr.Repo, pgr.few_colours, name
    pgr.MUST[name], pgr.NEVER[name] = MUST.get(name, "").split(), NEVER.get(name, [])
    ppm = 900.0
    while True:                                                        # as fine as fits into 512 x 512
        kit.PPM = ppm
        s = kit.Set(cfg["seed"] + sum(map(ord, name)))
        bar_shapes.SETS[name](s, cfg)
        if high(s) <= 512:
            break
        ppm *= 0.98
    img, meshes, h = kit.bake(s, bar_shapes.solids(cfg), "-", 512, LIFT)      # place=True: the whole room darkens its corners
    if name == "glass":                                                # see-through where it is dark, solid where light catches it
        l = kit.lum(img[..., :3] / 255.0)
        k = np.round(np.clip((l - 0.30) / 0.40, 0, 1) * 4) / 4
        img = np.dstack([img[..., :3], ((CLEAR[0] + (CLEAR[1] - CLEAR[0]) * k) * 255).astype(np.uint8)])
    save_png(img, os.path.join(MATS, name + ".png"))
    for layer in {l for _, l in meshes}:
        if name == "top":
            tres(name, name, rough=0.72, spec=0.35)                      # tin rubbed by sleeves: the least dull thing here
        else:
            tres(name + ("_cut" if layer == "cut" else ""), name, "cut" if layer == "cut" else "glass" if name == "glass" else "")
    info, size = save_meshes(meshes, os.path.join(DATA, name), NOTE)
    return "BAR OK: %s %s px, %.0f px per metre, filled to %d, %d colours, bin %d B, %.0f s, %d triangles" % (
        name, img.shape[:2], ppm, h, len(np.unique(img[..., :3].reshape(-1, 3), axis=0)), size, time.time() - t0, sum(i["corners"] for i in info) // 3)


def main():
    cfg = json.load(open(os.path.join(DATA, "sample.json"), encoding="utf8"))
    os.makedirs(MATS, exist_ok=True)
    names = sys.argv[1:] or list(bar_shapes.SETS)
    if set(names) - set(bar_shapes.SETS):
        raise SystemExit("no such part: %s" % sorted(set(names) - set(bar_shapes.SETS)))
    with Pool(4) as pool:
        for line in pool.imap_unordered(bake_set, [(n, cfg) for n in names], 1):
            print(line, flush=True)


if __name__ == "__main__":
    main()
