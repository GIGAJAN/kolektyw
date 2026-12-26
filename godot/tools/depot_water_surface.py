#!/usr/bin/env python3
"""Paints the still black water of the three settling basins (#1125). No photos needed.

  python godot/tools/depot_water_surface.py ; godot --headless --path godot --import

Reads data/depot6/water_station.json ("basins" and "surface"), writes materials/depot6_props/water_surface.png and
water_surface.tres (shader: shaders/cellar_water.gdshader, #659, used as it is). One picture over all three basins by world
position, so nothing repeats: near-black water, and what floats on it, pushed by years of the same wind into the north-east corners.
A broken pale line of scum follows the concrete, so a torch finds the edge. Colours from the palette only.
Alpha: 0.96 open water (the only part that gives back a lamp), 1 scum, leaves and weed on it.
"""
import json, os, sys
sys.dont_write_bytecode = True
import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from cellar_props_kit import PAL, n3, ramp, ss, to_palette        # noqa: E402

MATS = os.path.join(HERE, "..", "materials", "depot6_props")
LEAVES = ("VARNISH", "WOOD", "DIRT", "WOOL_DARK", "FLOORBOARDS", "WALLPAPER_DARK", "WOOD_DARK")


def main():
    d = json.load(open(os.path.join(HERE, "..", "data", "depot6", "water_station.json"), encoding="utf8"))
    cells, k = d["basins"]["cells"], d["surface"]
    x0, x1 = min(c[0] for c in cells), max(c[1] for c in cells)
    z0, z1 = min(c[2] for c in cells), max(c[3] for c in cells)
    ppm, sd = k["pxPerMetre"], k["seed"]
    W, H = round((x1 - x0) * ppm), round((z1 - z0) * ppm)
    X, Z = np.meshgrid(x0 + (np.arange(W) + 0.5) / ppm, z0 + (np.arange(H) + 0.5) / ppm)
    P = np.dstack([X, np.zeros_like(X), Z])
    r = np.random.default_rng(sd)
    fine = r.random(X.shape)
    small, mid = n3(P, 0.12, sd + 1, 2), n3(P, 0.8, sd + 2, 3)
    wall, east, north = np.zeros_like(X), np.zeros_like(X), np.zeros_like(X)      # metres to the nearest wall, to the east and to the north one
    for a, b, c, e in cells:
        m = (X >= a) & (X <= b)
        near = np.minimum(np.minimum(X - a, b - X), np.minimum(Z - c, e - Z))
        wall, east, north = np.where(m, near, wall), np.where(m, b - X, east), np.where(m, e - Z, north)
    # the water itself: silt shows a little by the walls, black in the middle; a skin of oil and dust in long tongues
    rgb = ramp(0.10 + 0.30 * ss(1.0, 0.0, wall) + 0.40 * (mid - 0.5) + 0.10 * (fine - 0.5), "NEAR_BLACK COAL GUARD_BOOTS DITCH_WATER MUD".split())
    alpha = np.full(X.shape, 0.96)
    # duckweed and scum drifted together: thick in the lee corner, thin along the walls, a few lost rafts
    lee = ss(k["drift"], 0.0, np.hypot(east, north * 0.8)) + 0.55 * ss(0.9, 0.0, np.minimum(east * 1.4, north)) + 0.28 * ss(0.35, 0.0, wall)
    q = n3(P, (0.55, 1, 0.38), sd + 3, 4) * 0.62 + 0.14 * (small - 0.5) + 0.46 * lee
    raft = (q > 1.0 - k["scum"]) & (fine > 0.10)
    thin = (q > 0.93 - k["scum"]) & ~raft & (fine > 0.62)          # single grains round every raft
    weed = n3(P, 0.45, sd + 4, 3)
    skin = np.where((weed > 0.52)[..., None], ramp(0.45 + 0.9 * (small - 0.5) + 0.5 * (fine - 0.5), "DITCH_WATER GRASS_DARK MOSS MOSS_LIGHT".split()),
                    ramp(0.45 + 0.9 * (small - 0.5) + 0.5 * (fine - 0.5), "MUD WOOD_DARK DIRT WOOL_DARK".split()))
    rgb = np.where((raft | thin)[..., None], skin, rgb)
    # the line at the concrete: froth dried pale, wide in the lee, broken elsewhere
    froth = 0.022 + 0.09 * ss(0.35, 0.85, n3(P, 0.35, sd + 5, 2)) + 0.05 * np.clip(lee, 0, 1)
    rim = (wall < froth) & (n3(P, 0.07, sd + 6) > 0.20)
    rgb = np.where(rim[..., None], ramp(0.45 + 0.8 * (n3(P, 0.05, sd + 7) - 0.5) + 0.6 * (fine - 0.5), "MUD WOOL_DARK WHITEWASH_DARK SILICATE_LIGHT".split()), rgb)
    solid = raft | thin | rim
    # leaves, one by one: most of them where the wind left them
    for i in range(int(k["leaves"])):
        a, b, c, e = cells[int(r.integers(len(cells)))]
        if i % 4:
            u, v = b - abs(r.normal(0, 1.1)), e - abs(r.normal(0, 1.4))
        elif i % 8:
            u, v = r.uniform(a, b), r.uniform(c, e)
        else:
            u, v = r.choice([a + 0.08, b - 0.08]) + r.normal(0, 0.05), r.uniform(c, e)
        if not (a < u < b and c < v < e):
            continue
        L, t = r.uniform(0.030, 0.055), r.uniform(0, np.pi)
        i0, i1, j0, j1 = [int(np.clip(q, 0, n)) for q, n in (((v - z0 - 0.08) * ppm, H), ((v - z0 + 0.08) * ppm + 1, H), ((u - x0 - 0.08) * ppm, W), ((u - x0 + 0.08) * ppm + 1, W))]
        dx, dz = X[i0:i1, j0:j1] - u, Z[i0:i1, j0:j1] - v
        s, w = dx * np.cos(t) + dz * np.sin(t), -dx * np.sin(t) + dz * np.cos(t)
        m = (np.abs(s) / L + np.abs(w) / (L * 0.55) < 1) & (wall[i0:i1, j0:j1] > 0.01)
        rgb[i0:i1, j0:j1][m] = PAL[LEAVES[i % len(LEAVES)]] * r.uniform(0.8, 1.15)
        solid[i0:i1, j0:j1] |= m
    alpha = np.where(solid, 1.0, alpha)
    out = np.dstack([to_palette(rgb), (alpha * 255 + 0.5).astype(np.uint8)])
    png = os.path.join(MATS, "water_surface.png")
    Image.fromarray(out, "RGBA").save(png, optimize=True)
    from bake_depot_props import mipmaps_on
    mipmaps_on(png)
    t = '[gd_resource type="ShaderMaterial" format=3]\n\n[ext_resource type="Shader" path="res://shaders/cellar_water.gdshader" id="1_sh"]\n'
    t += '[ext_resource type="Texture2D" path="res://materials/depot6_props/water_surface.png" id="2_tex"]\n\n'
    t += "; The water of the settling basins (#1125). Written by tools/depot_water_surface.py from data/depot6/water_station.json, never by hand.\n[resource]\n"
    t += 'shader = ExtResource("1_sh")\nshader_parameter/tex = ExtResource("2_tex")\nshader_parameter/plan = Vector4(%g, %g, %g, %g)\n' % (x0, z0, x1 - x0, z1 - z0)
    t += "".join("shader_parameter/%s = %s\n" % (n, float(v)) for n, v in k["reflection"].items())
    open(os.path.join(MATS, "water_surface.tres"), "w", encoding="utf8", newline="\n").write(t)
    print("BASIN WATER OK: %dx%d px, %.0f%% open water" % (W, H, 100 - solid.mean() * 100))


if __name__ == "__main__":
    main()
