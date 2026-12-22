#!/usr/bin/env python3
"""Bakes the allotment sample (#827, part of #825): shed, wire fence, dead tree, bathtub and the mud they stand in.

  python godot/tools/bake_plots_sample.py [shed] [roof] [fence] [yard] [ground]        (needs Pillow + numpy; no name = all)
  godot --headless --path godot --import
  godot --headless --path godot -s res://tools/build_plots_sample.gd

Sizes and places: data/plots/sample.json. Shapes: plots_shapes.py. Ground picture: plots_ground.py. The paint kit is the cellar's
(cellar_props_kit.py): every face has its own place in the picture and is painted by where it stands, so nothing repeats.
Out: materials/plots/<set>.png (at most 512 x 512 px and 24 palette colours) + .tres, data/plots/<set>.json + .bin (meshes; layout:
see bake_cellar_props.py).
No photos: neither our private photos nor a CC0 library could be reached when this was made, so the grain of wood and rust is
drawn here from seeded noise (class Drawn). Nothing in these pictures comes from outside this repo.
"""
import json, os, sys, time
sys.dont_write_bytecode = True
import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import cellar_props_kit as kit                     # noqa: E402
from bake_cellar_wall import blur, resize          # noqa: E402
from bake_cellar_props import save_meshes, save_png  # noqa: E402
import plots_ground, plots_shapes                  # noqa: E402

DATA, MATS = os.path.join(HERE, "..", "data", "plots"), os.path.join(HERE, "..", "materials", "plots")
COLOURS = 24
NOTE = "Allotment sample (#827). Written by tools/bake_plots_sample.py, never by hand."


class Drawn(kit.Photos):
    """The kit asks for a photo by name; here each name is a seeded drawing: standing wood grain, or pitted rust."""

    @staticmethod
    def _noise(name):
        r, n = np.random.default_rng(kit.hash_name(name)), 512
        f = lambda across, down: resize(r.random((down, across)), n, n)
        if "metal" in name or "concrete" in name or "plaster" in name or "brick" in name:
            a = 0.35 * f(9, 9) + 0.3 * f(40, 40) + 0.35 * f(150, 150)
            pits = f(90, 90) > 0.80
            return np.clip(np.dstack([a, a * 0.9, 0.45 * f(12, 12) + 0.55 * f(60, 60)]) - 0.35 * pits[..., None], 0, 1)
        y, x = np.mgrid[0:n, 0:n].astype(float)
        bend = 26 * (f(4, 4) - 0.5) + 5 * (f(12, 20) - 0.5)
        ring = np.zeros((n, n))
        for _ in range(4):                                     # knots: the grain flows round them
            kx, ky, s = r.uniform(0, n), r.uniform(0, n), r.uniform(9, 17)
            dx, dy = x - kx, (y - ky) / 2.2
            d = np.hypot(dx, dy)
            bend += np.sign(dx) * s * 1.1 * np.exp(-(d / (2.4 * s)) ** 2)
            ring = np.maximum(ring, np.exp(-(d / (0.62 * s)) ** 2))
        col = np.clip((x + bend).astype(int), 0, n - 1)
        g = (0.42 * f(75, 5) + 0.38 * f(170, 9) + 0.2 * f(300, 24))[y.astype(int), col]
        for _ in range(9):                                     # long drying cracks
            cx, y0, L = r.uniform(0, n), r.uniform(-90, n), r.uniform(90, 330)
            on = (np.abs(x + bend - cx) < r.uniform(1.2, 2.8)) & (y > y0) & (y < y0 + L)
            g = np.where(on, g - 0.42, g)
        g = np.clip(g - 0.5 * ring, 0, 1)
        if name == "wood_peeling_paint_weathered":             # used as a mask; the kit lays it down, so it stands here
            m = 0.5 * f(22, 7) + 0.3 * f(70, 16) + 0.2 * f(180, 60)
            return np.dstack([m, m, 0.35 * f(30, 10) + 0.2]).transpose(1, 0, 2)
        return np.dstack([g, g, g])


_all_colours = kit.to_palette


def few_colours(rgb, dither=0.010):
    """The palette, then only the colours that carry the most of this picture, 24 with the near-black."""
    keep = list(kit.NOT_USED)
    first = _all_colours(rgb, dither)
    cols, n = np.unique(first.reshape(-1, 3), axis=0, return_counts=True)
    best = {tuple(c) for c in cols[np.argsort(-n)[:COLOURS - 1]]}
    best.add(tuple((kit.PAL["NEAR_BLACK"] * 255 + 0.5).astype(np.uint8)))   # the dark in the gaps must stay dark
    kit.NOT_USED = keep + [k for k, v in kit.PAL.items() if tuple((v * 255 + 0.5).astype(np.uint8)) not in best]
    try:
        return _all_colours(rgb, dither)
    finally:
        kit.NOT_USED = keep


def write(name, cut=None, ground=False):
    """One .tres per layer: solid = plain material (ground: plots_ground.gdshader); cut = plots_cut.gdshader, numbers from sample.json."""
    head = '[ext_resource type="Texture2D" path="res://materials/plots/%s.png" id="1_t"]\n' % name
    shaded = lambda sh, extra="": ('[gd_resource type="ShaderMaterial" format=3]\n\n%s[ext_resource type="Shader" path="res://shaders/%s.gdshader" id="2_s"]\n'
                                   '\n; %s\n[resource]\nshader = ExtResource("2_s")\nshader_parameter/tex = ExtResource("1_t")\n%s' % (head, sh, NOTE, extra))
    wet = (0.30, 0.28) if name == "puddle" else (0.9, 0.2)          # the puddle is the one thing here that shines
    solid = '[gd_resource type="StandardMaterial3D" format=3]\n\n%s\n; %s\n[resource]\nalbedo_texture = ExtResource("1_t")\nroughness = %s\nmetallic_specular = %s\ntexture_filter = 2\ntexture_repeat = false\n' % ((head, NOTE) + wet)
    files = {name: shaded("plots_ground") if ground else solid}
    if cut:
        files[name + "_cut"] = shaded("plots_cut", "".join("shader_parameter/%s = %s\n" % (k, v) for k, v in cut.items() if k[0] != "_"))
    for stem, text in files.items():
        with open(os.path.join(MATS, stem + ".tres"), "w", encoding="utf8", newline="\n") as f:
            f.write(text)


def main():
    cfg = json.load(open(os.path.join(DATA, "sample.json"), encoding="utf8"))
    kit.Photos, kit.to_palette = Drawn, few_colours
    for name in sys.argv[1:] or ["shed", "roof", "fence", "yard", "ground"]:
        t0 = time.time()
        if name == "ground":
            pics, meshes = plots_ground.bake(cfg)
            for stem, rgb in pics.items():
                img = few_colours(rgb, 0.012)
                img = np.dstack([img, np.full(img.shape[:2], 255, np.uint8)])
                save_png(img, os.path.join(MATS, stem + ".png"))
                write(stem, ground=stem != "puddle")
        else:
            s = kit.Set(cfg["seed"] + len(name))
            getattr(plots_shapes, name)(s, cfg)
            img, meshes, high = kit.bake(s, [], "-", 512, plots_shapes.LIFT[name], place=False)
            print("%s: filled to %d of 512" % (name, high))
            save_png(img, os.path.join(MATS, name + ".png"))
            write(name, cfg["cut"])
        info, size = save_meshes(meshes, os.path.join(DATA, name), "Written by tools/bake_plots_sample.py, never by hand (#827).")
        print("PLOTS OK: %s %s px, %d meshes, %d triangles, %d colours, bin %d B, %.0f s" % (name, img.shape[:2], len(info),
              sum(i["corners"] for i in info) // 3, len(np.unique(img[..., :3].reshape(-1, 3), axis=0)), size, time.time() - t0))


if __name__ == "__main__":
    main()
