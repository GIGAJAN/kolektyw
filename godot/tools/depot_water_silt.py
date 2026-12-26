#!/usr/bin/env python3
"""Paints the floors of the three settling basins as they lie when the water is gone (#1125). No photos needed.

  python godot/tools/depot_water_silt.py ; godot --headless --path godot --import

Reads data/depot6/water_station.json ("basins", "silt"), writes materials/depot6_props/water_silt.png and water_silt.tres
(shader: shaders/cellar_water.gdshader, as it is: by world position, one picture over all three basins, nothing repeats).
Twenty years of sludge: black-brown where it is wet, cracked and paler on the banks that dry first, puddles in the low spots, a
dark run in every basin towards the side where the big main leaves, the scraper's old grooves, leaves. Palette colours only, dull
and dark: what lies on it has to be seen. Alpha: 0.96 = a puddle (gives back a lamp a little), 1 = sludge.
"""
import json, os, sys
sys.dont_write_bytecode = True
import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from cellar_props_kit import PAL, _hash, mix, n3, ramp, ss, to_palette   # noqa: E402

MATS = os.path.join(HERE, "..", "materials", "depot6_props")
LEAVES = ("VARNISH", "WOOD", "WOOD_DARK", "FLOORBOARDS", "DIRT")


def cracks(X, Z, size, seed):
    """Metres to the nearest edge between dried cakes, and a number per cake."""
    x, z = X / size, Z / size
    a, b, own = np.full(X.shape, 9.0), np.full(X.shape, 9.0), np.zeros(X.shape)
    for i in (-1, 0, 1):
        for j in (-1, 0, 1):
            u, v = np.floor(x) + i, np.floor(z) + j
            d = np.hypot(u + 0.15 + 0.7 * _hash(u, v, u * 0, seed) - x, v + 0.15 + 0.7 * _hash(u, v, u * 0, seed + 1) - z)
            own = np.where(d < a, _hash(u, v, u * 0, seed + 2), own)
            a, b = np.minimum(a, d), np.where(d < a, a, np.minimum(b, d))
    return (b - a) * size * 0.5, own


def main():
    d = json.load(open(os.path.join(HERE, "..", "data", "depot6", "water_station.json"), encoding="utf8"))
    cells, k, out_z = d["basins"]["cells"], d["silt"], d["mains"][0][2]
    x0, x1 = min(c[0] for c in cells), max(c[1] for c in cells)
    z0, z1 = min(c[2] for c in cells), max(c[3] for c in cells)
    ppm, sd = k["pxPerMetre"], k["seed"]
    W, H = round((x1 - x0) * ppm), round((z1 - z0) * ppm)
    X, Z = np.meshgrid(x0 + (np.arange(W) + 0.5) / ppm, z0 + (np.arange(H) + 0.5) / ppm)
    P = np.dstack([X, np.zeros_like(X), Z])
    r = np.random.default_rng(sd)
    fine = r.random(X.shape)
    small, mid = n3(P, 0.10, sd + 1, 3), n3(P, 0.45, sd + 2, 3)
    wall, east, own = np.zeros_like(X), np.zeros_like(X), np.zeros_like(X)
    for i, (a, b, c, e) in enumerate(cells):
        m = (X >= a) & (X <= b)
        wall = np.where(m, np.minimum(np.minimum(X - a, b - X), np.minimum(Z - c, e - Z)), wall)
        east, own = np.where(m, b - X, east), np.where(m, i, own)
    # how high the sludge lies: banks along the walls, a bed worn towards the outlet, which meanders and widens to the west
    bend = 0.75 * np.sin(east * 1.05 + own * 1.9) * ss(0.2, 2.5, east) + 0.5 * (n3(P, 0.9, sd + 3, 2) - 0.5)
    run = np.abs(Z - out_z - bend) - 0.05 * east
    high = 0.95 * (n3(P, 1.15, sd + 4, 3) - 0.5) + 0.26 * (mid - 0.5) + 0.34 * ss(0.8, 0.0, wall) - 0.34 * ss(0.75, 0.05, run) + 0.06 * (own - 1)
    dry = ss(k["dry"], k["dry"] + 0.10, high + 0.10 * (small - 0.5))
    pool = high + 0.05 * (small - 0.5) < k["pools"]
    shore = ss(k["pools"] + 0.10, k["pools"], high) * ~pool
    rgb = ramp(0.46 + 1.0 * high + 0.55 * (mid - 0.5) + 0.55 * (small - 0.5) + 0.25 * (fine - 0.5), "GUARD_BOOTS MUD WOOD_DARK CINDER MORTAR_DARK DIRT".split())
    rgb = mix(rgb, "GRASS_DARK", ss(0.58, 0.75, n3(P, 0.6, sd + 5, 3)) * (fine > 0.35) * 0.45)          # slime that has not died yet
    # the scraper's grooves: it went from end to end of a basin, so they run along z; nearly healed
    groove = np.abs(((X + 0.05 * np.sin(Z * 0.8 + own)) % 0.62) - 0.31) < 0.022
    rgb = mix(rgb, "COAL", groove * (mid > 0.45) * (fine > 0.2) * ~pool * 0.6)
    # the banks that dried: cakes with black cracks and lit rims
    gap, cake = cracks(X + 0.09 * (small - 0.5), Z + 0.09 * (mid - 0.5), 0.34, sd + 6)
    fork, _ = cracks(X + 0.07 * (small - 0.5), Z + 0.05 * (fine - 0.5), 0.17, sd + 9)       # finer ones, only in some cakes
    gap = np.where((cake > 0.55) & (fork < gap), fork + 0.004, gap) + 0.010 * (n3(P, 0.16, sd + 10, 2) > 0.62)
    crust = ramp(0.40 + 0.30 * (cake - 0.5) + 0.5 * (small - 0.5) + 0.25 * (fine - 0.5) + 0.25 * ss(k["dry"], k["dry"] + 0.35, high), "CINDER MORTAR_DARK DIRT CONCRETE_DARK SILICATE_DARK".split())
    rgb = np.where((dry * (0.7 + 0.6 * fine) > 0.5)[..., None], crust, rgb)
    rgb = mix(rgb, "COAL", (gap < 0.004 + 0.011 * dry) * (dry > 0.3) * 0.85)
    rgb = mix(rgb, "SILICATE_DARK", ((gap >= 0.015) & (gap < 0.030) & (dry > 0.8) & (fine > 0.6)) * 0.5)
    # something heavy was pulled to the steps once: two ruts side by side
    for (ax, az), (bx, bz), c in (((50.9, 146.0), (48.9, 144.9), 0.5), ((55.9, 150.5), (57.9, 149.2), -0.6), ((44.0, 148.9), (42.2, 150.3), 0.4)):
        t = np.clip(((X - ax) * (bx - ax) + (Z - az) * (bz - az)) / ((bx - ax) ** 2 + (bz - az) ** 2), 0, 1)
        n = np.hypot(bx - ax, bz - az)
        side = ((X - ax) * (bz - az) - (Z - az) * (bx - ax)) / n + c * t * (1 - t)
        on = (t > 0) & (t < 1) & (small > 0.25)
        rgb = mix(rgb, "COAL", (np.abs(np.abs(side) - 0.13) < 0.035) * on * 0.7)
        rgb = mix(rgb, "CONCRETE_DARK", (np.abs(np.abs(side) - 0.185) < 0.016) * on * (fine > 0.4) * 0.7)
    # wet: the run, the shores, the puddles
    rgb = mix(rgb, "COAL", ss(0.40, 0.0, run + 0.25 * (small - 0.5)) * 0.55)
    rgb = mix(rgb, "NEAR_BLACK", shore * 0.6)
    rgb = np.where(pool[..., None], ramp(0.3 + 0.5 * (mid - 0.5) + 0.1 * (fine - 0.5), "NEAR_BLACK COAL DITCH_WATER".split()), rgb)
    scum = pool & (high > k["pools"] - 0.035) & (fine > 0.45) & (small > 0.45)
    rgb = np.where(scum[..., None], ramp(fine, "MUD GRASS_DARK DIRT".split()), rgb)
    solid = ~pool | scum
    rgb = mix(rgb, "COAL", ss(0.10, 0.0, wall) * 0.55)
    for i in range(int(k["leaves"])):
        a, b, c, e = cells[i % 3]
        u, v = (b - abs(r.normal(0, 1.3)), e - abs(r.normal(0, 1.8))) if i % 5 < 3 else (r.uniform(a, b), r.uniform(c, e))
        if not (a < u < b and c < v < e):
            continue
        L, t = r.uniform(0.030, 0.052), r.uniform(0, np.pi)
        i0, i1, j0, j1 = [int(np.clip(q, 0, n)) for q, n in (((v - z0 - 0.08) * ppm, H), ((v - z0 + 0.08) * ppm + 1, H), ((u - x0 - 0.08) * ppm, W), ((u - x0 + 0.08) * ppm + 1, W))]
        dx, dz = X[i0:i1, j0:j1] - u, Z[i0:i1, j0:j1] - v
        s, w = dx * np.cos(t) + dz * np.sin(t), -dx * np.sin(t) + dz * np.cos(t)
        m = np.abs(s) / L + np.abs(w) / (L * 0.55) < 1
        rgb[i0:i1, j0:j1][m] = PAL[LEAVES[i % len(LEAVES)]] * r.uniform(0.6, 0.9)
        solid[i0:i1, j0:j1] |= m
    alpha = np.where(solid, 1.0, 0.96)
    Image.fromarray(np.dstack([to_palette(rgb), (alpha * 255 + 0.5).astype(np.uint8)]), "RGBA").save(os.path.join(MATS, "water_silt.png"), optimize=True)
    from bake_depot_props import mipmaps_on
    mipmaps_on(os.path.join(MATS, "water_silt.png"))
    t = '[gd_resource type="ShaderMaterial" format=3]\n\n[ext_resource type="Shader" path="res://shaders/cellar_water.gdshader" id="1_sh"]\n'
    t += '[ext_resource type="Texture2D" path="res://materials/depot6_props/water_silt.png" id="2_tex"]\n\n'
    t += "; The drained floors of the settling basins (#1125). Written by tools/depot_water_silt.py from data/depot6/water_station.json, never by hand.\n[resource]\nrender_priority = -1\n"
    t += 'shader = ExtResource("1_sh")\nshader_parameter/tex = ExtResource("2_tex")\nshader_parameter/plan = Vector4(%g, %g, %g, %g)\n' % (x0, z0, x1 - x0, z1 - z0)
    t += "".join("shader_parameter/%s = %s\n" % (n, float(v)) for n, v in k["reflection"].items())
    open(os.path.join(MATS, "water_silt.tres"), "w", encoding="utf8", newline="\n").write(t)
    print("BASIN SILT OK: %dx%d px, %.0f%% puddles, %.0f%% dried" % (W, H, 100 - solid.mean() * 100, (dry > 0.5).mean() * 100))


if __name__ == "__main__":
    main()
