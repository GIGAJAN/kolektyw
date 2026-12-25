#!/usr/bin/env python3
"""Bakes the look samples of the seedy station bar (#1123): the bar hall, and the outside (the sets called out_...).

  python godot/tools/bake_bar_sample.py [names, see SETS]     (Pillow + numpy; no name = all, 4 at a time)
  godot --headless --path godot --import
  godot --headless --path godot -s res://tools/build_bar_sample.gd [-- outside]

Sizes and places: data/bar/sample.json. Shapes: bar_shapes.py, paint: bar_paint.py; the wooden panelling: bar_panelling.py, the front window: bar_window_shapes.py + bar_window_paint.py; the sign: bar_neon.py; the front door: bar_door.py; tables, chairs, small things, fridge, coats: bar_furniture_shapes.py + bar_furniture_paint.py; the outside: data/bar/outside.json, bar_outside_shapes.py + bar_outside_paint.py; the kit under them is the cellar's (cellar_props_kit.py), as in the car park.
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
import bar_outside_shapes as outside                                     # noqa: E402
import bar_shapes                                                       # noqa: E402
import bar_window_paint                                                 # noqa: E402
import bar_window_shapes                                                # noqa: E402

DATA, MATS = os.path.join(HERE, "..", "data", "bar"), os.path.join(HERE, "..", "materials", "bar")
NOTE = "Written by tools/bake_bar_sample.py, never by hand (#1123)."
# Few pixels, but they carry the picture: the 24-colour count must not drop them.
MUST = {"papers": "GUARD_ARMBAND GUARD_RIBBON SAFETY_YELLOW_FADED BLUEPRINT LAMPERIA_GREEN VARNISH SOOT", "things": "GUARD_RIBBON COAL TEXT_PAPER WOOL OXIDE_RED BRICK_SOOT",
        "top": "ALUMINIUM_LIGHT ALUMINIUM RUST_BRIGHT COAL", "bottles": "CIRCUIT_GREEN OIL_GREEN_DARK VARNISH_LIGHT GUARD_RIBBON WALLPAPER_LIGHT", "north": "BRICK_RED BRICK_DARK BRICK_SOOT",
        "east": "BRICK_RED BRICK_DARK BRICK_SOOT", "phone": "TEXT_PAPER GUARD_RIBBON COAL MORTAR_GREY WALLPAPER_DARK FENCE_GREY SILICATE ALUMINIUM LEAD_GREY CINDER SOOT WOOD_DARK WOOD", "glass": "WHITEWASH_LIGHT GUARD_ARMBAND",
        "night": "SAFETY_YELLOW_FADED STRAW VARNISH_LIGHT RUST NIGHT_SKY NEAR_BLACK", "radiator": "OXIDE_RED RUST_BRIGHT RUST COAL", "panes": "WHITEWASH_LIGHT WALLPAPER_LIGHT", "neon": "WARNING_RED BRICK_RED BRICK_DARK BRICK_SOOT GLASS_DIRTY SILICATE_DARK GUARD_RIBBON",
        "door": "GUARD_OLD_CAP_TOP BUM_BEANIE_B GUARD_ARMBAND NEAR_BLACK", "tables": "OXIDE_RED BUM_BEANIE_B COAL WHITEWASH_LIGHT RUST_BRIGHT", "chairs": "OXIDE_RED BUM_SCARF WOOL WALLPAPER_LIGHT GUARD_OLD_COAT BLUEPRINT RUST_BRIGHT",
        "litter": "TEXT_PAPER GUARD_ARMBAND NEAR_BLACK STRAW GUARD_FUR", "out_door": "GUARD_OLD_CAP_TOP BUM_BEANIE_B GUARD_ARMBAND NEAR_BLACK", "out_canopy": "GUARD_OLD_COAT_DARK WHITEWASH_LIGHT RUST_BRIGHT PAPER", "out_roof": "MOSS RUST_BRIGHT ETERNIT_LIGHT ETERNIT", "out_bench": "WALLPAPER_LIGHT BUM_BEANIE_B",
        "out_yard": "CIRCUIT_GREEN OIL_GREEN_DARK VARNISH_LIGHT BUM_BEANIE_B RUST_BRIGHT RUST", **{"out_" + k: "GUARD_OLD_CAP_TOP BUM_BEANIE_B GUARD_OLD_COAT MOSS" for k in ("front", "back", "west", "east")},
        "hall": "GUARD_OLD_COAT GUARD_OLD_CAP_CROWN GUARD_OLD_CAP_TOP GUARD_ARMBAND PAPER WHITEWASH_LIGHT RUST_BRIGHT"}
FRESH = "CIRCUIT_GREEN GUARD_COCKADE LOCO_GREEN LAMPERIA_LINE GUARD_BOTTLE OIL_GREEN_DARK OIL_GREEN_LIGHT LAMPERIA_GREEN PAINT_GREEN_FADED TILE_GREEN_GREY MOSS MOSS_LIGHT LICHEN".split()     # no green in this room but bottles and crayons
WALLS = ("out_front", "out_back", "out_east", "out_west", "out_canopy")   # the red line over the band, and under the opening hours; anywhere else rust stays brown
NEVER = {"north": FRESH, "east": FRESH, "south": FRESH, "west": FRESH, "floor": ["BRICK_RED", "BRICK_LIGHT", "BRICK_DARK"], "things": ["BRICK_RED", "BRICK_LIGHT"],
         **{k: FRESH for k in ("panel_north", "panel_east", "panel_south", "panel_west", "window", "panes", "curtain", "radiator", "neon", "tables", "chairs", "litter", "hall")}, "door": FRESH + pgr.REDS,
         **{k: FRESH + [q for q in pgr.REDS if q != "OXIDE_RED" or k not in WALLS] for k in outside.SETS}, "out_yard": pgr.REDS + ["BRICK_RED", "BRICK_DARK"]}
LIFT = 1.12
SETS = dict(bar_shapes.SETS, **outside.SETS)
SEEN_THROUGH = ("panes", "curtain")
HALVED = ("floor", "ceiling", "out_front", "out_ground")                                           # one surface in two pictures: painted and cut to 24 colours as one, then cut in two
TALL = dict(floor=1024, ceiling=1024, out_front=1024, out_ground=2048)
CLEAR = (0.16, 0.85)                                                    # how solid clear glass is: its dark body, its bright rim


def tres(stem, picture, mode="", rough=0.88, spec=0.22):
    t = '[gd_resource type="StandardMaterial3D" format=3]\n\n[ext_resource type="Texture2D" path="res://materials/bar/%s.png" id="1_t"]\n\n; %s\n[resource]\n' % (picture, NOTE)
    t += {"cut": "transparency = 2\nalpha_scissor_threshold = 0.4\ncull_mode = 2\n", "glass": "transparency = 1\ncull_mode = 2\n",
          "lit": "shading_mode = 0\n", "dead": "backlight_enabled = true\nbacklight = Color(0.35, 0.35, 0.35, 1)\n",
          "curtain": "transparency = 1\ncull_mode = 2\nbacklight_enabled = true\nbacklight = Color(1, 1, 1, 1)\n",      # net: seen from the street the lamps behind it make it glow
          "night": "shading_mode = 0\ndisable_fog = true\n"}.get(mode, "")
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


def density(name, cfg):
    """Panes and curtains once more, as grey: how solid each spot is, in 8 steps. The same shapes, so the same places in the picture."""
    s = kit.Set(cfg["seed"] + sum(map(ord, name)))
    SETS[name](s, cfg)
    few, kit.to_palette, bar_window_paint.DENSITY = kit.to_palette, lambda rgb: (rgb * 255 + .5).astype(np.uint8), True
    try:
        g = kit.bake(s, [(np.zeros(3) - 90, np.eye(3), np.ones(3))], "-", 512)[0][..., 0] / 255.0       # one far box: no corners to darken
    finally:
        kit.to_palette, bar_window_paint.DENSITY = few, False
    return (np.round(np.clip(g, 0, 1) * 8) / 8 * 255).astype(np.uint8)


def halve(name, img, meshes):
    """The two halves lie one under the other in the tall picture; each gets its own, and its mesh points into that one."""
    out = {}
    for (piece, layer), v in meshes.items():
        t = [q[2][1] * img.shape[0] for q in v]
        a, b = max(int(min(t)) - 1, 0), min(int(np.ceil(max(t))) + 1, img.shape[0])
        assert b - a <= 512
        save_png(img[a:b], os.path.join(MATS, "%s_%s.png" % (name, layer)))
        out[piece, layer] = [(p, n, (u, (w * img.shape[0] - a) / (b - a))) for p, n, (u, w) in v]
    return out


def bake_set(args):
    name, cfg = args
    t0 = time.time()
    kit.Photos, kit.to_palette, pgr._now = pgr.Repo, pgr.few_colours, name
    pgr.MUST[name], pgr.NEVER[name] = MUST.get(name, "").split(), NEVER.get(name, [])
    ppm = 900.0
    while True:                                                        # as fine as fits into 512 x 512
        kit.PPM = ppm
        s = kit.Set(cfg["seed"] + sum(map(ord, name)))
        SETS[name](s, cfg)
        if high(s) <= TALL.get(name, 512):
            break
        ppm *= 0.98
    if name == "neon":                                                 # the one thing here that may glow red
        kit.NOT_USED = [n for n in kit.NOT_USED if n != "WARNING_RED"]
    img, meshes, h = kit.bake(s, outside.solids(cfg, name) if name in outside.SETS else bar_shapes.solids(cfg), "-", 512, LIFT)      # place=True: the whole room darkens its corners
    if name == "glass":                                                # see-through where it is dark, solid where light catches it
        l = kit.lum(img[..., :3] / 255.0)
        k = np.round(np.clip((l - 0.30) / 0.40, 0, 1) * 4) / 4
        img = np.dstack([img[..., :3], ((CLEAR[0] + (CLEAR[1] - CLEAR[0]) * k) * 255).astype(np.uint8)])
    if name in SEEN_THROUGH:
        img = np.dstack([img[..., :3], density(name, cfg)])
    if name in ("south", "panel_south"):
        meshes = bar_window_shapes.opening(cfg, meshes)
    if hasattr(s, "walls"):
        meshes = outside.real_walls(s, name, meshes)
    if name == "out_ground":
        meshes = outside.hole(cfg, meshes)
    if name in ("out_ground", "out_edge"):                               # too far out for the 16 metres of the .bin: kept round the middle of the ground
        g = cfg["outside"]["ground"]
        mid = np.array([sum(g["x"]) / 2, 0, sum(g["z"]) / 2])
        meshes = {k: [(p - mid, n, t) for p, n, t in v] for k, v in meshes.items()}
    if name in HALVED:
        meshes = halve(name, img, meshes)
    else:
        save_png(img, os.path.join(MATS, name + ".png"))
    for layer in {l for _, l in meshes}:
        if name in HALVED:
            tres(name + "_" + layer, name + "_" + layer)
        elif name == "top":
            tres(name, name, rough=0.72, spec=0.35)                      # tin rubbed by sleeves: the least dull thing here
        else:
            tres(name + ("" if layer == "solid" else "_" + layer), name, layer if layer != "solid" else "curtain" if name == "curtain" else "glass" if name == "glass" or name in SEEN_THROUGH else "night" if name == "night" else "")
    info, size = save_meshes(meshes, os.path.join(DATA, name), NOTE)
    return "BAR OK: %s %s px, %.0f px per metre, filled to %d, %d colours, bin %d B, %.0f s, %d triangles" % (
        name, img.shape[:2], ppm, h, len(np.unique(img[..., :3].reshape(-1, 3), axis=0)), size, time.time() - t0, sum(i["corners"] for i in info) // 3)


def main():
    cfg = json.load(open(os.path.join(DATA, "sample.json"), encoding="utf8"))
    cfg["outside"] = json.load(open(os.path.join(DATA, "outside.json"), encoding="utf8"))
    os.makedirs(MATS, exist_ok=True)
    names = sys.argv[1:] or list(SETS)
    if set(names) - set(SETS):
        raise SystemExit("no such part: %s" % sorted(set(names) - set(SETS)))
    with Pool(4, maxtasksperchild=1) as pool:
        for line in pool.imap_unordered(bake_set, [(n, cfg) for n in names], 1):
            print(line, flush=True)


if __name__ == "__main__":
    main()
