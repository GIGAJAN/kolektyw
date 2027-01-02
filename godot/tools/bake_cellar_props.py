#!/usr/bin/env python3
"""Bakes the cellar's props (#659 stage 4): every cage, pipe and piece of furniture as shapes with their own painted skin.

  python godot/tools/bake_cellar_props.py <photo folder> [cages] [pipes] [den] [furniture]        (needs Pillow + numpy)
  godot --headless --path godot --import
  godot --headless --path godot -s res://tools/build_cellar.gd ; ... -s res://tools/bake_place.gd -- cellar

Shapes: cellar_props_shapes.py, cellar_furniture_shapes.py. Paint: cellar_props_kit.py. Per set it writes materials/cellar/props_<set>.png (the atlas, every
face has its own place in it) and data/cellar/props_<set>.json + .bin (the meshes, read by build_cellar.gd).
<photo folder>/cc0/ holds Poly Haven photos (licence CC0, 1K colour maps, https://polyhaven.com/a/<name>), used only as grey
detail and as masks; every final colour is a palette colour. RAW PHOTOS NEVER GO INTO THIS PUBLIC REPO:
  wood: old_planks_02, weathered_planks, wood_planks_dirt, worn_planks, wood_planks_grey, rough_wood, wood_peeling_paint_weathered
  metal: rusty_metal_04, rusty_metal_05, rusty_metal_sheet      masonry: damaged_concrete_floor, painted_brick, worn_plaster_wall
How things look came from our own photos (private repo, ZNTK/): 04 bogies (greasy rust), 11 room (desk, peeled paint), 13-14 rubbish.
.bin: per vertex int16 x, y, z in 0.5 mm, int8 normal + 1 spare, uint16 u, v; then uint32 triangle corners.
"""
import json, os, sys, time
sys.dont_write_bytecode = True
import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import cellar_props_kit as kit      # noqa: E402
import cellar_props_shapes as shapes  # noqa: E402
import cellar_furniture_shapes as furniture  # noqa: E402

DATA, MATS = os.path.join(HERE, "..", "data", "cellar"), os.path.join(HERE, "..", "materials", "cellar")
#        shapes, atlas width, brightness
SETS = {"cages": (shapes.cages, 1024, 1.12), "pipes": (shapes.pipes, 1024, 1.1), "den": (shapes.den, 1024, 1.1),
        "furniture": (furniture.furniture, 1024, 1.15)}


def rooms():
    """Walls, floors and ceilings: they darken what stands against them."""
    lay = json.load(open(os.path.join(DATA, "layout.json"), encoding="utf8"))
    out = []
    for s in lay["solids"]:
        if s["mat"].startswith("cellar/") and s["id"] != "floor":
            a, b = np.array(s["a"], float), np.array(s["b"], float)
            out.append(((a + b) / 2, np.eye(3), np.abs(b - a) / 2))
    return out


def save_png(img, path):
    """At most 256 palette colours (one more kind for see-through): a small indexed PNG, nothing lost."""
    cols, idx = np.unique(img.reshape(-1, 4), axis=0, return_inverse=True)
    if len(cols) > 256:
        raise SystemExit("too many colours: %d" % len(cols))
    im = Image.fromarray(idx.reshape(img.shape[:2]).astype(np.uint8), "P")
    im.putpalette(cols[:, :3].astype(np.uint8).tobytes())
    if (cols[:, 3] < 255).any():
        im.info["transparency"] = bytes(int(a) for a in cols[:, 3])
    im.save(path, optimize=True, **({"transparency": im.info["transparency"]} if "transparency" in im.info else {}))


LAYERS = {"solid": "", "cut": "transparency = 4\ncull_mode = 2\n",      # wire, rags, torn paper: see-through, both sides
          "glow": "emission_enabled = true\nemission = Color(0.4, 0.4, 0.4, 1)\nemission_operator = 1\nemission_texture = ExtResource(\"1_t\")\n",
          "bright": "emission_enabled = true\nemission = Color(1, 1, 1, 1)\nemission_operator = 1\nemission_texture = ExtResource(\"1_t\")\n"}       # a lamp seen through a hole (#1276)


def write_materials(name, used, mats=MATS, res="res://materials/cellar", stem=None, note=None):
    """One .tres per layer used. The defaults are the cellar's; bake_depot_props.py passes its own folder and names."""
    stem = stem or "props_%s" % name
    note = note or "The cellar's props, set '%s', layer '%%s' (#659). Written by tools/bake_cellar_props.py, never by hand." % name
    for layer, extra in LAYERS.items():
        if layer not in used:
            continue
        t = '[gd_resource type="StandardMaterial3D" format=3]\n\n[ext_resource type="Texture2D" path="%s/%s.png" id="1_t"]\n' % (res, stem)
        t += "\n; %s\n[resource]\n" % (note % layer)
        t += extra + 'albedo_texture = ExtResource("1_t")\nroughness = 0.9\nmetallic_specular = 0.2\ntexture_filter = 2\ntexture_repeat = false\n'
        with open(os.path.join(mats, "%s%s.tres" % (stem, "" if layer == "solid" else "_" + layer)), "w", encoding="utf8", newline="\n") as f:
            f.write(t)


def save_meshes(meshes, base, comment):
    """base.bin + base.json (layout: see the top of this file). Returns the json's mesh list and the .bin size."""
    blob, info = b"", []
    for (piece, layer), v in meshes.items():
        rows = np.array([np.concatenate([p, n, t]) for p, n, t in v])
        q = np.zeros(len(rows), dtype=[("p", "<i2", 3), ("n", "i1", 4), ("t", "<u2", 2)])
        q["p"] = np.round(rows[:, :3] * 2000)
        q["n"][:, :3] = np.round(rows[:, 3:6] * 127)
        q["t"] = np.round(rows[:, 6:] * 65535)
        u, inv = np.unique(q, return_inverse=True)
        vb, ib = u.tobytes(), inv.astype("<u4").tobytes()
        info.append({"piece": piece, "layer": layer, "at": len(blob), "vertices": len(u), "corners": len(inv)})
        blob += vb + ib
    with open(base + ".bin", "wb") as f:
        f.write(blob)
    with open(base + ".json", "w", encoding="utf8", newline="\n") as f:
        f.write('{"_comment": "%s", "meshes": [\n' % comment)
        f.write(",\n".join("  " + json.dumps(i) for i in info) + "\n]}\n")
    return info, len(blob)


def main():
    root = sys.argv[1]
    for name in sys.argv[2:] or list(SETS):
        t0 = time.time()
        make, width, lift = SETS[name]
        s = kit.Set(659 + len(name))
        make(s)
        img, meshes, high = kit.bake(s, rooms(), os.path.join(root, "cc0"), width, lift)
        path = os.path.join(MATS, "props_%s.png" % name)
        save_png(img, path)
        write_materials(name, {l for _, l in meshes})
        info, size = save_meshes(meshes, os.path.join(DATA, "props_%s" % name),
                                 "Written by tools/bake_cellar_props.py, never by hand (#659). Layout of the .bin: see there.")
        tri = sum(i["corners"] for i in info) // 3
        cols = len(np.unique(img[..., :3].reshape(-1, 3), axis=0))
        print("CELLAR PROPS OK: %s %dx%d px (filled to %d), %d faces, %d meshes, %d triangles, %d colours, png %d B, bin %d B, %.0f s"
              % (name, img.shape[1], img.shape[0], high, len(s.charts), len(info), tri, cols, os.path.getsize(path), size, time.time() - t0))


if __name__ == "__main__":
    main()
