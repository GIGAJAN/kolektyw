#!/usr/bin/env python3
"""Paints the water of the angler's pond of depot 6 (#1155). No photos needed.

  python godot/tools/depot_pond_surface.py ; godot --headless --path godot --import

Reads data/depot6/pond.json ("surface") and pond_ground.json (where the shore is), writes materials/depot6_props/pond_water.png and
pond_water.tres (shader: shaders/cellar_water.gdshader, used as it is, like the settling basins). One picture over the whole pond by world
position: black in the middle, silty at the rim, a skin of dust in long tongues, duckweed and leaves drifted together at the north end.
The edge is no line: single texels of mud stand out of the shallows, a crust of dry scum follows them in rags.
Alpha: 0 = nothing here (the bank shows), 0.96 open water (gives back a lamp), 1 mud, scum, leaves and weed. Palette colours only.
"""
import json, os, sys
sys.dont_write_bytecode = True
import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from cellar_props_kit import PAL, n3, mix, ramp, ss, to_palette   # noqa: E402

DATA, MATS = os.path.join(HERE, "..", "data", "depot6"), os.path.join(HERE, "..", "materials", "depot6_props")
LEAVES = ("VARNISH", "WOOD", "DIRT", "WOOL_DARK", "FLOORBOARDS", "WALLPAPER_DARK", "WOOD_DARK", "STRAW")


def load(name):
    with open(os.path.join(DATA, name + ".json"), encoding="utf8") as f:
        return json.load(f)


def ground(g, X, Z):
    """Height of the ground, over the same two triangles per square as in the game."""
    h = np.array(g["h"])
    fx, fz = (X - g["x0"]) / g["cell"], (Z - g["z0"]) / g["cell"]
    i, j = np.clip(fx.astype(int), 0, h.shape[1] - 2), np.clip(fz.astype(int), 0, h.shape[0] - 2)
    u, v = np.clip(fx - i, 0, 1), np.clip(fz - j, 0, 1)
    a, b, c, d = h[j, i], h[j, i + 1], h[j + 1, i], h[j + 1, i + 1]
    return np.where(u >= v, a + (b - a) * u + (d - b) * v, a + (d - c) * u + (c - a) * v)


def main():
    k, g = load("pond")["surface"], load("pond_ground")
    patch = next(p for p in load("relief")["patches"] if "pond" in p)
    x0, z0, x1, z1 = patch["rect"]
    ppm, sd = k["pxPerMetre"], k["seed"]
    W, H = round((x1 - x0) * ppm), round((z1 - z0) * ppm)
    X, Z = np.meshgrid(x0 + (np.arange(W) + 0.5) / ppm, z0 + (np.arange(H) + 0.5) / ppm)
    P = np.dstack([X, np.zeros_like(X), Z])
    r = np.random.default_rng(sd)
    fine = r.random(X.shape)
    small, mid, big = n3(P, 0.12, sd + 1, 2), n3(P, 0.8, sd + 2, 3), n3(P, 2.6, sd + 3, 2)
    deep = patch["pond"]["water"] - ground(g, X, Z)
    rag = deep + 0.055 * (small - 0.5) + 0.11 * (mid - 0.5) + 0.02 * (fine - 0.5)    # depth as the eye finds it: lumps of mud, blades, silt
    # black water, brown where the bottom comes up
    rgb = ramp(0.10 + 0.66 * ss(0.30, 0.02, rag) + 0.30 * (mid - 0.5) + 0.10 * (fine - 0.5), "NEAR_BLACK COAL GUARD_BOOTS DITCH_WATER MUD".split())
    # dust: long thin tongues, grain by grain, never a sheet
    tongue = n3(P, (2.4, 1, 0.42), sd + 4, 3)
    film = (0.4 + 0.6 * big) * ss(0.60 - 0.25 * k["dust"], 0.80 - 0.25 * k["dust"], tongue) * ss(0.03, 0.12, rag)
    rgb = np.where((fine < 0.26 * film)[..., None], ramp(small, "DITCH_WATER MUD FLOOR_DARK CINDER".split()), rgb)
    # grease from the sheds: rings of three dull colours, broken up
    ox, oz, orad = k["oil"]
    far = np.hypot(X - ox, Z - oz) / orad + 1.1 * (n3(P, 0.7, sd + 5, 2) - 0.5)
    q = n3(P, (1.5, 1, 0.55), sd + 10, 2)
    band = np.sin(q * 46)
    grease = (far < 0.9) & (np.abs(band) > 0.62) & (fine > 0.35) & (small > 0.40)
    rgb = np.where(grease[..., None], np.where((band > 0)[..., None], PAL["GUARD_COAT_DARK"], np.where((q > 0.52)[..., None], PAL["LOCUST_POD"], PAL["FLOOR_DARK"])), rgb)
    # duckweed: what the wind pushed over to the reeds in the north, rafts torn off it, a thin beard along the rest of the shore
    lx, lz, lr = k["lee"]
    lee = ss(1.15, 0.25, np.hypot((X - lx) * 0.9, Z - lz) / lr + 0.5 * (big - 0.5))
    beard = ss(0.16, 0.0, rag) * ss(0.35, 0.65, big)
    m = n3(P, (0.62, 1, 0.40), sd + 6, 4) * 0.62 + 0.14 * (small - 0.5) + 0.50 * lee + 0.24 * beard
    raft = (m > 1.02 - k["scum"]) & (fine > 0.08)
    thin = (m > 0.93 - k["scum"]) & ~raft & (fine > 0.66)
    green = n3(P, 0.5, sd + 7, 3) > 0.40
    t = 0.45 + 0.9 * (small - 0.5) + 0.5 * (fine - 0.5)
    skin = np.where(green[..., None], ramp(t, "DITCH_WATER GRASS_DARK GRASS_DULL MOSS".split()), ramp(t, "MUD WOOD_DARK DIRT WOOL_DARK".split()))
    rgb = np.where((raft | thin)[..., None], skin, rgb)
    solid = raft | thin | grease
    # the shore: mud showing through, then a crust of scum along it, thick here and missing there
    mud = rag < 0.045
    rgb = np.where(mud[..., None], ramp(0.45 + 0.9 * (small - 0.5) + 0.3 * (fine - 0.5), "COAL GUARD_BOOTS MUD MUD WOOD_DARK".split()), rgb)
    crust = np.abs(rag - 0.050 - 0.02 * (mid - 0.5)) < 0.002 + 0.016 * ss(0.48, 0.80, n3(P, 0.7, sd + 8, 2)) + 0.010 * lee
    crust &= n3(P, 0.09, sd + 9) > 0.42
    rgb = np.where(crust[..., None], ramp(0.35 + 0.8 * (small - 0.5) + 0.6 * (fine - 0.5), "MUD DIRT WOOL_DARK WHITEWASH_DARK".split()), rgb)
    solid |= mud | crust
    # leaves, one by one: half of them where the wind left them, a good part under the birches
    bx, bz = k["birch"]
    for i in range(int(k["leaves"])):
        u, v = (r.normal(lx - 0.6, 1.4), r.normal(lz, 1.9)) if i % 2 else (r.normal(bx, 1.5), r.normal(bz, 1.0)) if i % 4 else (r.uniform(x0, x1), r.uniform(z0, z1))
        a, b = int((v - z0) * ppm), int((u - x0) * ppm)
        if not (4 < a < H - 4 and 4 < b < W - 4) or rag[a, b] < 0.02:
            continue
        L, t = r.uniform(0.030, 0.055), r.uniform(0, np.pi)
        s = (slice(a - 3, a + 4), slice(b - 3, b + 4))
        dx, dz = X[s] - u, Z[s] - v
        p, w = dx * np.cos(t) + dz * np.sin(t), -dx * np.sin(t) + dz * np.cos(t)
        m = np.abs(p) / L + np.abs(w) / (L * 0.55) < 1
        rgb[s][m] = PAL[LEAVES[i % len(LEAVES)]] * r.uniform(0.75, 1.1)
        solid[s] |= m
    alpha = np.where(solid, 1.0, 0.96)
    alpha[(rag < 0.012) & ~crust] = 0.0
    out = np.dstack([to_palette(rgb), (alpha * 255 + 0.5).astype(np.uint8)])
    png = os.path.join(MATS, "pond_water.png")
    Image.fromarray(out, "RGBA").save(png, optimize=True)
    from bake_depot_props import mipmaps_on
    mipmaps_on(png)
    t = '[gd_resource type="ShaderMaterial" format=3]\n\n[ext_resource type="Shader" path="res://shaders/cellar_water.gdshader" id="1_sh"]\n'
    t += '[ext_resource type="Texture2D" path="res://materials/depot6_props/pond_water.png" id="2_tex"]\n\n'
    t += "; The water of the angler's pond (#1155). Written by tools/depot_pond_surface.py from data/depot6/pond.json, never by hand.\n[resource]\n"
    t += 'shader = ExtResource("1_sh")\nshader_parameter/tex = ExtResource("2_tex")\nshader_parameter/plan = Vector4(%g, %g, %g, %g)\n' % (x0, z0, x1 - x0, z1 - z0)
    t += "".join("shader_parameter/%s = %s\n" % (n, float(v)) for n, v in k["reflection"].items())
    with open(os.path.join(MATS, "pond_water.tres"), "w", encoding="utf8", newline="\n") as f:
        f.write(t)
    wet = deep > 0
    print("POND WATER OK: %dx%d px, %.0f m2, %.0f%% of it open water" % (W, H, wet.sum() / ppm ** 2, 100 * (wet & (alpha == 0.96)).sum() / wet.sum()))


if __name__ == "__main__":
    main()
