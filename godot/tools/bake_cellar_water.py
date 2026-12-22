#!/usr/bin/env python3
"""Paints the water edge at the flooded end of the cellar corridor (#659, stage 6). No photos needed.

  python godot/tools/bake_cellar_water.py ; godot --headless --path godot --import

Reads data/cellar/water.json, writes materials/cellar/water_edge.png and materials/cellar/water.tres (shader:
shaders/cellar_water.gdshader). One picture for the whole strip, by world position: the floor turns dark and wet, an old dried
line, the scum the water left at its edge, then black water with floating dirt. Colours from the palette only.
Alpha: up to 0.6 wet floor, 0.88 open water (the only part that gives back a lamp), 1 scum and dirt.
"""
import json, os, sys
sys.dont_write_bytecode = True
import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from cellar_props_kit import PAL, mix, n3, ramp, ss, to_palette   # noqa: E402

MATS = os.path.join(HERE, "..", "materials", "cellar")


def main():
    d = json.load(open(os.path.join(HERE, "..", "data", "cellar", "water.json"), encoding="utf8"))
    (x0, z0), (x1, z1) = d["a"], d["b"]
    ppm, sd = d["pxPerMetre"], d["seed"]
    W, H = round((x1 - x0) * ppm), round((z1 - z0) * ppm)
    X, Z = np.meshgrid(x0 + (np.arange(W) + 0.5) / ppm, z0 + (np.arange(H) + 0.5) / ppm)
    P = np.dstack([X, np.zeros_like(X), Z])
    r = np.random.default_rng(sd)
    fine = r.random(X.shape)
    big, small = n3(P, 0.55, sd + 1, 3), n3(P, 0.10, sd + 2, 2)
    wall = np.minimum(X - x0, x1 - X)
    # > 0: metres of dry floor to the water, following tongues in the hollows of the screed; it creeps up along the walls
    dry = Z - d["waterline"] - d["waterlineWobble"] * (big - 0.5) - 0.10 * (small - 0.5) - 0.14 * ss(0.22, 0.0, wall)
    band = d["wetBand"] * (0.7 + 0.6 * n3(P, 0.3, sd + 3))
    water = dry < 0
    deep = ss(0.0, -0.7, dry)
    rgb = ramp(0.80 - 0.62 * deep + 0.35 * (n3(P, 0.35, sd + 4) - 0.5) + 0.08 * (fine - 0.5), "COAL GUARD_BOOTS DITCH_WATER MUD".split())
    alpha = np.where(water, 0.88, 0.0)
    wet = ss(1.0, 0.0, dry / band)
    alpha = np.where(~water, np.floor(0.62 * wet ** 0.7 * 4 + 0.75 * fine) / 4 * 0.95, alpha)          # hard steps, not a soft fade
    alpha = np.where(~water, np.minimum(alpha, 0.60), alpha)
    rgb = np.where(water[..., None], rgb, ramp(0.5 + 0.5 * (small - 0.5), "GUARD_BOOTS MUD".split()))
    # where it stood last month: a broken pale line on the floor
    old = (np.abs(dry - band * 0.95) < 0.011) & (n3(P, 0.09, sd + 5) > 0.45)
    rgb, alpha = mix(rgb, "WHITEWASH_DARK", old * 0.8), np.where(old, 0.5, alpha)
    # the scum line right at the edge, wide here, thin there
    rim = (dry < 0.012) & (dry > -0.012 - 0.05 * ss(0.4, 0.8, n3(P, 0.16, sd + 6))) & (n3(P, 0.05, sd + 7) > 0.22)
    foam = ramp(0.35 + 0.7 * (n3(P, 0.05, sd + 8) - 0.5) + 0.7 * (fine - 0.5) + 0.25, "MUD WOOL_DARK WALLPAPER_DARK WHITEWASH_DARK SILICATE_LIGHT".split())
    # rafts of scum drifted together against the walls and the rubble
    q = n3(P, (0.30, 1, 0.16), sd + 9, 3) + 0.22 * ss(0.25, 0.0, wall) + 0.12 * ss(-0.75, -1.1, dry)
    raft = water & (q > 1.0 - d["scum"]) & (fine > 0.12)
    skin = ramp(0.45 + 0.8 * (small - 0.5) + 0.4 * (fine - 0.5), "DITCH_WATER MUD MOSS WOOD_DARK DIRT".split())
    rgb = np.where(raft[..., None], skin, rgb)
    rgb = np.where(rim[..., None], foam, rgb)
    alpha = np.where(raft | rim, 1.0, alpha)
    # leaves, fag ends, bits of paper and plaster, single crumbs
    for i in range(46):
        u, v = r.uniform(x0, x1), d["waterline"] - abs(r.normal(0, 0.45))
        L, w, a = r.uniform(0.012, 0.05), r.uniform(0.008, 0.020), r.uniform(0, np.pi)
        s, t = (X - u) * np.cos(a) + (Z - v) * np.sin(a), -(X - u) * np.sin(a) + (Z - v) * np.cos(a)
        m = (np.abs(s) < L) & (np.abs(t) < w) & (dry < -0.02)
        rgb = np.where(m[..., None], PAL[("WOOD", "WALLPAPER_DARK", "WHITEWASH_DARK", "DIRT", "WOOD_DARK", "SILICATE_DARK")[i % 6]], rgb)
        alpha = np.where(m, 1.0, alpha)
    out = np.dstack([to_palette(rgb), (alpha * 255 + 0.5).astype(np.uint8)])
    Image.fromarray(out, "RGBA").save(os.path.join(MATS, "water_edge.png"), optimize=True)
    t = '[gd_resource type="ShaderMaterial" format=3]\n\n[ext_resource type="Shader" path="res://shaders/cellar_water.gdshader" id="1_sh"]\n'
    t += '[ext_resource type="Texture2D" path="res://materials/cellar/water_edge.png" id="2_tex"]\n\n'
    t += "; The water edge at the flooded end (#659). Written by tools/bake_cellar_water.py from data/cellar/water.json, never by hand.\n[resource]\n"
    t += 'shader = ExtResource("1_sh")\nshader_parameter/tex = ExtResource("2_tex")\nshader_parameter/plan = Vector4(%g, %g, %g, %g)\n' % (x0, z0, x1 - x0, z1 - z0)
    t += "".join("shader_parameter/%s = %s\n" % (k, float(v)) for k, v in d["reflection"].items())
    open(os.path.join(MATS, "water.tres"), "w", encoding="utf8", newline="\n").write(t)
    print("CELLAR WATER OK: %dx%d px, %.0f%% water" % (W, H, water.mean() * 100))


if __name__ == "__main__":
    main()
