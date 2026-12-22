#!/usr/bin/env python3
"""Bakes the look sample of the collective farm (#854, part of #853): a piece of cowshed wall, its roof, the yard, a lamp post.

  python godot/tools/bake_pgr_sample.py [wall] [ends] [ground] [shed] [gate] [roof] [yard] [weeds] [lamp]      (needs Pillow + numpy; no name = all, about 6 min)
  godot --headless --path godot --import
  godot --headless --path godot -s res://tools/build_pgr_sample.gd

Sizes and places: data/pgr/sample.json. Painters: pgr_wall.py, pgr_ground.py, pgr_shapes.py, pgr_lamp_sheet.py; the paint kit is the cellar's (cellar_props_kit.py).
Out: materials/pgr/<name>.png (at most 512 x 512 px and 24 palette colours each) + .tres, data/pgr/<name>.json + .bin (meshes; layout: see bake_cellar_props.py).
SOURCES. No new photo comes in here: the private photo repo and the CC0 libraries could not be reached when this was made. All real detail is taken from
pictures already in this repo (textures/photo/, baked from our own photos: see the header of bake_photo_wall.py, bake_photo_hall.py, bake_photo_ground.py,
bake_photo_rolling.py), used only as light and dark; wood grain is drawn from seeded noise. Every colour is a palette colour.
"""
import json, os, sys, time
sys.dont_write_bytecode = True
import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import cellar_props_kit as kit                                          # noqa: E402
from bake_cellar_wall import load, resize                               # noqa: E402
from bake_cellar_props import save_meshes, save_png                     # noqa: E402
import pgr_ground, pgr_lamp_sheet, pgr_shapes, pgr_wall                 # noqa: E402

DATA, MATS = os.path.join(HERE, "..", "data", "pgr"), os.path.join(HERE, "..", "materials", "pgr")
COLOURS = 24
NOTE = "Look sample of the collective farm (#854). Written by tools/bake_pgr_sample.py, never by hand."
PLANTS = "res://textures/photo/growth_cards.png"


class Repo(kit.Photos):
    """The kit asks for a photo by name: metal, concrete and plaster come from our own baked pictures, wood grain is drawn."""

    @staticmethod
    def _noise(name):
        cut = {"metal": ("rolling_rust", (0, 0, 256, 256)), "concrete": ("hall_cast_base", (0, 0, 512, 512)), "plaster": ("hall_plaster_pale", (0, 0, 512, 512)), "brick": ("hall_cast_base", (0, 0, 512, 512))}
        for k, (f, b) in cut.items():
            if k in name:
                a = load(pgr_wall.PHOTO, f + ".png")[b[1]:b[3], b[0]:b[2]]
                return a if a.shape[0] == 512 else np.kron(a, np.ones((2, 2, 1)))
        r, n = np.random.default_rng(kit.hash_name(name)), 512
        f = lambda across, down: resize(r.random((down, across)), n, n)
        if name == "wood_peeling_paint_weathered":                      # a mask; the kit turns it, so it stands here
            m = 0.5 * f(22, 7) + 0.3 * f(70, 16) + 0.2 * f(180, 60)
            return np.dstack([m, m, 0.35 * f(30, 10) + 0.2]).transpose(1, 0, 2)
        y, x = np.mgrid[0:n, 0:n].astype(float)
        bend, knots = 26 * (f(4, 4) - 0.5) + 5 * (f(12, 20) - 0.5), np.zeros((n, n))
        for _ in range(4):                                              # the grain flows round its knots
            kx, ky, s = r.uniform(0, n), r.uniform(0, n), r.uniform(9, 17)
            d = np.hypot(x - kx, (y - ky) / 2.2)
            bend += np.sign(x - kx) * s * 1.1 * np.exp(-(d / (2.4 * s)) ** 2)
            knots = np.maximum(knots, np.exp(-(d / (0.62 * s)) ** 2))
        g = (0.42 * f(75, 5) + 0.38 * f(170, 9) + 0.2 * f(300, 24))[y.astype(int), np.clip((x + bend).astype(int), 0, n - 1)]
        for _ in range(9):                                              # long drying cracks
            cx, y0, L = r.uniform(0, n), r.uniform(-90, n), r.uniform(90, 330)
            g = np.where((np.abs(x + bend - cx) < r.uniform(1.2, 2.8)) & (y > y0) & (y < y0 + L), g - 0.42, g)
        g = np.clip(g - 0.5 * knots, 0, 1)
        return np.dstack([g, g, g])


_all_colours = kit.to_palette
# Small but important colours the count would drop, and greens far too fresh for moss: per picture.
MUST = {"wall": "BRICK_RED BRICK_DARK BRICK_DULL BRICK_DULL_LIGHT BRICK_SOOT RUST_BRIGHT".split()}
FRESH = "LAMPERIA_GREEN LAMPERIA_LINE CIRCUIT_GREEN LOCO_GREEN OIL_GREEN_DARK OIL_GREEN_LIGHT GUARD_COCKADE GUARD_BOTTLE".split()
REDS = "GUARD_RIBBON GUARD_VEINS GUARD_LIP GUARD_CAPILLARIES GUARD_NOSE_TIP BUM_SCARF SAUSAGE OXIDE_RED BRICK_LIGHT GUARD_SKIN_SWOLLEN GUARD_SKIN_SWOLLEN_SHADE".split()   # not colours of a brick
NEVER = {"wall": FRESH + REDS, "ends": FRESH, "roof": FRESH, "yard": FRESH}
_now = ""


def few_colours(rgb, dither=0.010):
    """The palette, then only the 24 of its colours that carry the most of this picture."""
    before = keep = list(kit.NOT_USED)
    kit.NOT_USED = keep = keep + NEVER.get(_now, []) + ([] if _now == "wall" else ["BRICK_DULL", "BRICK_DULL_LIGHT"])
    cols, n = np.unique(_all_colours(rgb, dither).reshape(-1, 3), axis=0, return_counts=True)
    must = [tuple(int(v) for v in (kit.PAL[k] * 255 + 0.5).astype(np.uint8)) for k in MUST.get(_now, [])]
    best = (must + [c for c in (tuple(int(v) for v in q) for q in cols[np.argsort(-n)]) if c not in must])[:COLOURS]
    kit.NOT_USED = keep + [k for k, v in kit.PAL.items() if tuple(int(x) for x in (v * 255 + 0.5).astype(np.uint8)) not in best]
    try:
        return _all_colours(rgb, dither)
    finally:
        kit.NOT_USED = before


def picture(rgb, name, alpha=None, dither=0.012):
    a = np.full(rgb.shape[:2], 255, np.uint8) if alpha is None else np.where(alpha > 0.5, 255, 0).astype(np.uint8)
    img = np.dstack([few_colours(rgb, dither), a])
    assert max(img.shape[:2]) <= 512
    save_png(img, os.path.join(MATS, name + ".png"))
    return img


def material(stem, tex, cut=False, sides=False, rough=0.9, spec=0.2):
    t = '[gd_resource type="StandardMaterial3D" format=3]\n\n[ext_resource type="Texture2D" path="%s" id="1_t"]\n\n; %s\n[resource]\n' % (tex, NOTE)
    t += "transparency = 2\nalpha_scissor_threshold = 0.4\n" if cut else ""
    t += "cull_mode = 2\n" if sides else ""
    t += 'albedo_texture = ExtResource("1_t")\nroughness = %s\nmetallic_specular = %s\ntexture_filter = 2\ntexture_repeat = false\n' % (rough, spec)
    with open(os.path.join(MATS, stem + ".tres"), "w", encoding="utf8", newline="\n") as f:
        f.write(t)


def main():
    global _now
    cfg = json.load(open(os.path.join(DATA, "sample.json"), encoding="utf8"))
    kit.Photos, kit.to_palette = Repo, few_colours
    res = "res://materials/pgr/%s.png"
    for name in sys.argv[1:] or ["wall", "ends", "ground", "shed", "gate", "roof", "yard", "weeds", "lamp"]:
        _now = name
        t0, meshes, img = time.time(), None, np.zeros((1, 1, 4), np.uint8)
        if name == "wall":
            img = picture(pgr_wall.wall(cfg)[0], "wall")
            material("wall", res % "wall")
            meshes = pgr_shapes.wall_mesh(cfg)
        elif name == "ends":
            img = picture(pgr_wall.side(cfg), "ends")
            material("ends", res % "ends")
        elif name == "ground":
            a, _ = pgr_ground.ground(cfg)
            for i in (0, 1):
                img = picture(a[:, i * 512:(i + 1) * 512, :3], "ground_%d" % i, a[:, i * 512:(i + 1) * 512, 3])
                material("ground_%d" % i, res % ("ground_%d" % i), cut=True)
            meshes = pgr_ground.shape(cfg)
        elif name == "lamp":
            img = picture(pgr_lamp_sheet.sheet(cfg), "lamp_post")
            material("lamp_post", res % "lamp_post")
        elif name == "weeds":
            meshes = pgr_shapes.weeds(cfg, pgr_ground.slabs(cfg))
            material("weeds", PLANTS, cut=True, sides=True)
        else:
            s = kit.Set(cfg["seed"] + len(name))
            getattr(pgr_shapes, name)(s, cfg)
            img, meshes, high = kit.bake(s, pgr_shapes.wall_boxes(cfg) if name != "roof" else [], "-", 512, pgr_shapes.LIFT[name], place=False)
            print("%s: filled to %d of 512" % (name, high))
            assert img.shape[0] <= 512, "the set does not fit its picture"
            save_png(img, os.path.join(MATS, name + ".png"))
            for layer in {l for _, l in meshes}:
                material(name + ("" if layer == "solid" else "_cut"), res % name, layer == "cut", layer == "cut")
        n = 0
        if meshes:
            info, _ = save_meshes(meshes, os.path.join(DATA, name), "Written by tools/bake_pgr_sample.py, never by hand (#854).")
            n = sum(i["corners"] for i in info) // 3
        print("PGR OK: %s %dx%d px, %d triangles, %d colours, %.0f s" % (name, img.shape[1], img.shape[0], n, len(np.unique(img[..., :3].reshape(-1, 3), axis=0)), time.time() - t0))


if __name__ == "__main__":
    main()
