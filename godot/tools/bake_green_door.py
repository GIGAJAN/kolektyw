#!/usr/bin/env python3
"""The baths' green door of the works (#1280): materials/doors/door_wood.png under old green oil paint.

  python godot/tools/bake_green_door.py   then   godot --headless --path godot --import

Same layout as door_wood.png (left half = front, right half = back, hinge on the left of each half, the strip at the hinge is the narrow
sides and the frame). The wood shows where the paint went: round the handle, at the edges, along the foot. Colours: palette names only.
"""
import os, sys
sys.dont_write_bytecode = True
import numpy as np
from PIL import Image
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import cellar_props_kit as kit                                     # noqa: E402
from cellar_props_kit import mix, ramp, ss                         # noqa: E402

DOORS = os.path.join(HERE, "..", "materials", "doors")
LEAF = (0.98, 2.13)                                                # m, width and height of the leaf

wood = np.asarray(Image.open(os.path.join(DOORS, "door_wood.png")).convert("RGB"), float) / 255
H, W = wood.shape[:2]
y, x = np.mgrid[0:H, 0:W]
side = (x >= W // 2).astype(int)
u, v = (x % (W // 2) + 0.5) / (W // 2) * LEAF[0], (1 - (y + 0.5) / H) * LEAF[1]      # from the hinge, over the floor
P = np.stack([u, v, side * 9.0], -1)
n = lambda cell, seed, o=3: kit.n3(P, cell, 1280 + seed, o)
fine = np.random.default_rng(1280).random((H, W))
lum = wood @ np.array([0.3, 0.59, 0.11])
carve = lum / np.maximum(kit.resize(kit.resize(lum, 16, 32), W, H), 0.05)            # only the panels' shadows, not the grain's tone
t = 0.50 + 0.55 * (np.clip(carve, 0.4, 1.5) - 1) + 0.35 * (n(0.45, 1) - 0.5) + 0.10 * (n(0.06, 2) - 0.5) + 0.06 * (fine - 0.5)
rgb = ramp(t, "OIL_GREEN_DARK OIL_GREEN_DARK LAMPERIA_GREEN LAMPERIA_GREEN PAINT_GREEN_FADED".split())
rgb = mix(rgb, "PAINT_GREEN_FADED", 0.30 + 0.55 * ss(0.45, 0.75, n(0.5, 3)) * (0.5 + 0.5 * (side == 0)))   # the yard side is bleached
rgb = mix(rgb, "MORTAR_DARK", 0.18 + 0.30 * ss(0.50, 0.75, n(0.20, 7)))                                   # chalked and dusty
rgb = mix(rgb, "MUD", ss(0.60, 0.74, n((0.02, 0.5, 1), 4, 2)) * ss(0.2, 1.6, v) * 0.35)                    # rain
edge = np.minimum(np.minimum(u, LEAF[0] - u), np.minimum(v, LEAF[1] - v))
hold = 0.5 * n(0.16, 5) + 0.35 * n(0.045, 6, 2) + 0.15 * fine
hold = hold + 0.16 * ss(0.03, 0.0, edge) * (u > 0.02) + 0.20 * ss(0.45, 0.0, v) + 0.20 * ss(0.22, 0.03, np.hypot(u - LEAF[0] + 0.10, (v - 1.02) * 0.7))
bare = hold > 0.70
rgb = mix(rgb, "WALLPAPER_DARK", ((hold > 0.67) & ~bare) * 0.45)
rgb = np.where(bare[..., None], wood, rgb)
rgb = mix(rgb, "MUD", (bare & ~np.roll(bare, 1, 0)) * 0.55)
img = kit.to_palette(np.clip(rgb, 0, 1))
Image.fromarray(img).save(os.path.join(DOORS, "door_wood_green.png"), optimize=True)
with open(os.path.join(DOORS, "door_wood_green.tres"), "w", encoding="utf8", newline="") as f:
    f.write('''[gd_resource type="StandardMaterial3D" format=3]

[ext_resource type="Texture2D" path="res://materials/doors/door_wood_green.png" id="1_tex"]

; door_wood.tres under old green paint, for the one door of the works' baths (#1280). Painted by tools/bake_green_door.py.
[resource]
albedo_texture = ExtResource("1_tex")
roughness = 0.88
metallic_specular = 0.2
texture_filter = 2
''')
path = os.path.join(DOORS, "door_wood_green.png.import")
if not os.path.exists(path):
    with open(path, "w", encoding="utf8", newline="") as f:
        f.write('[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n\n[params]\n\nmipmaps/generate=true\n')
print("GREEN DOOR OK: %dx%d, %.0f%% bare wood" % (W, H, bare.mean() * 100))
