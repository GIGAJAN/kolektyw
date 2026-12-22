#!/usr/bin/env python3
"""Bakes the ground pictures of depot 6 (#692), laid on by shaders/ground_wear.gdshader (WHERE each kind lies = the ground map), and
the concrete of its fence (fence_<state>.png), laid on by shaders/fence_photo.gdshader.

  python godot/tools/bake_photo_ground.py <photo folder> [<preview folder>]     (needs Pillow + numpy)

<photo folder>: a copy of the private repo kolektyw-moodboard (ZNTK/, osiedle/) plus cc0/<name>/<name>.jpg. NEVER put raw photos into
this public repo, only the small results.
  own  zntk-09  trodden red sand with boot prints = the relief of trodden earth (its colour is not used)
  own  zntk-01  dead grass along the works road = the straw in the grass
  own  zntk-08, zntk-09 (clean panel), zntk-13 = the poured concrete of the fence, as on the station platform (bake_photo_station.py)
  own  zntk-08, zntk-13 (through bake_photo_wall.masks) = the big stain shapes and the ragged grain
  CC0  https://polyhaven.com/a/<name> (licence CC0, https://polyhaven.com/license), 1K colour map:
       asphalt_02, tarred_gravel, worn_asphalt, road_damaged (asphalt), cracked_concrete_02, aerial_asphalt_01 (shapes of cracks),
       dry_mud_field_001, forest_ground_05 (earth), brown_mud_02, brown_mud_03 (mud), sparse_grass, grass_ground (grass),
       rubble, gravel_floor_02 (gravel), burned_ground_01 (cinder, coal)
ground_<layer>.png, 512 x 512 px = 10.7 m at 48 px/m, closes on all sides, at most 24 palette colours each. The scans are only 1-3 m
wide, so each picture is sewn from a few hundred ragged scraps of them: no scan shows as a tile. Calm on purpose: everything big
(wet areas, patches, cracks, borders) is laid out by the shader over the whole map. Layers of one kind share the same scraps.
ground_masks.png = numbers, not colours: R stains, G cracks (1 = crack), B grain.
"""
import os, sys
import numpy as np
from PIL import Image
import bake_photo_tex as B
import bake_photo_station as P
import bake_photo_wall as V
from bake_photo_tex import load, resize, lum

N, PPM, SEED = 512, 48, 6920

ASPHALTS = "ASPHALT FELT_GREY FELT_BLACK TAR STEEL_DARK SOOT CINDER MORTAR_DARK CONCRETE_DARK LEAD_GREY BIRCH_MARK SILICATE_DARK GRID_FILLED".split()
EARTHS = "DIRT MUD SOOT PANEL_DARK GRID_FILLED CINDER WOOD_DARK MORTAR_DARK ROBINIA_BARK LOCUST_POD WOOL_DARK FELT_GREY CONCRETE_DARK WALLPAPER_DARK TAR FOG_CELLAR".split()
GRASSES = "GRASS_DULL GRASS_DARK GRASS_LIGHT GUARD_GREEN GUARD_GREEN_DARK DIRT STRAW LOCUST_POD ROBINIA_BARK SOOT MUD PANEL_DARK DITCH_WATER MOSS WOOD_DARK WALLPAPER_DARK STEEL_DARK".split()
STONES = "CONCRETE_DARK SILICATE_DARK LEAD_GREY ASPHALT FELT_GREY FELT_BLACK CINDER MORTAR_DARK SOOT BRICK_SOOT BRICK_DARK FENCE_GREY TAR MORTAR_GREY ETERNIT_DARK WOOD_DARK".split()
ASHES = "CINDER FELT_BLACK FELT_GREY SOOT TAR MORTAR_DARK RUST BIRCH_MARK NEAR_BLACK COAL GRID_FILLED ASPHALT STEEL_DARK PANEL_DARK BRICK_SOOT".split()
WATERS = "CAB_GLASS DITCH_WATER FOG_DEPOT COAL BIRCH_MARK GLASS_DIRTY STEEL_DARK PANEL_DARK FELT_BLACK TAR".split()

# layer -> [base = shares of palette colours, contrast, how much of the photo's own colour stays, colours]. The order is the shader's.
LAYERS = {
    "asphalt":      ["asphalt", {"ASPHALT": 0.7, "LEAD_GREY": 0.3}, 0.036, 0.3, ASPHALTS],
    "asphalt_wet":  ["asphalt", {"TAR": 0.8, "FELT_BLACK": 0.2}, 0.022, 0.2, ASPHALTS],
    "asphalt_worn": ["asphalt", {"CONCRETE_DARK": 0.45, "MORTAR_DARK": 0.55}, 0.045, 0.5, ASPHALTS],
    "dirt":         ["dirt", {"DIRT": 0.62, "WOOD_DARK": 0.38}, 0.050, 0.4, EARTHS],
    "dirt_damp":    ["dirt", {"WOOD_DARK": 0.45, "GRID_FILLED": 0.55}, 0.036, 0.4, EARTHS],
    "mud":          ["mud", {"MUD": 0.55, "GRID_FILLED": 0.45}, 0.045, 0.3, EARTHS],
    "mud_wet":      ["mud", {"MUD": 0.6, "FOG_CELLAR": 0.4}, 0.030, 0.2, EARTHS],
    "grass":        ["grass", {"GRASS_DULL": 0.8, "LOCUST_POD": 0.2}, 0.055, 0.5, GRASSES],
    "grass_dark":   ["grass", {"GRASS_DARK": 0.6, "SOOT": 0.4}, 0.045, 0.4, GRASSES],
    "grass_dead":   ["straw", {"LOCUST_POD": 0.8, "STRAW": 0.2}, 0.060, 0.4, GRASSES],
    "gravel":       ["gravel", {"CONCRETE_DARK": 0.4, "ASPHALT": 0.6}, 0.060, 0.8, STONES],
    "gravel_damp":  ["gravel", {"ASPHALT": 0.6, "SOOT": 0.4}, 0.045, 0.6, STONES],
    "cinder":       ["cinder", {"CINDER": 0.75, "SOOT": 0.25}, 0.045, 0.6, ASHES],
    "coal":         ["cinder", {"COAL": 0.7, "FELT_BLACK": 0.3}, 0.026, 0.1, ASHES],
    "puddle":       ["water", {"CAB_GLASS": 0.75, "DITCH_WATER": 0.25}, 0.016, 0.3, WATERS],
}

# The same poured concrete in seven states: state -> [colour laid over it, how much, extra darkening, contrast]
FENCE_COLOURS = ("CONCRETE CONCRETE_DARK FENCE_GREY SILICATE SILICATE_DARK MORTAR_GREY MORTAR_DARK CINDER ASPHALT FELT_GREY SOOT TAR MOSS "
    "GUARD_GREEN GRASS_LIGHT DITCH_WATER DIRT WOOD_DARK GRID_FILLED MUD RUST RUST_BRIGHT BRICK_SOOT WHITEWASH_DARK LOCUST_POD VARNISH").split()
FENCE = {
    "clean": [None, 0.0, 1.0, 0.050], "grime1": ["MORTAR_DARK", 0.42, 0.95, 0.045], "grime2": ["SOOT", 0.72, 0.95, 0.040],
    "damp": ["GRID_FILLED", 0.62, 0.9, 0.045], "moss": ["MOSS", 0.62, 0.8, 0.060], "rust": ["RUST", 0.66, 0.88, 0.055],
    "bare": ["MORTAR_DARK", 0.55, 0.9, 0.0],
}


def wblur(a, r):
    """Blur that goes on over the edges of the picture."""
    k = min(3 * r, min(a.shape[:2]))
    pad = [(k, k), (k, k)] + [(0, 0)] * (a.ndim - 2)
    return B.blur(np.pad(a, pad, "wrap"), r)[k:-k, k:-k]


def detail(a, r):
    """What is left of a photo without its own big light and colour areas: mean 0, brightness spread 1."""
    d = a - wblur(a, r)
    return d / lum(d).std()


def scan(root, name, metres, r=18, big=1.0):
    """A square CC0 scan at the size it really has (times `big`: coarser grain, reads better in fat pixels)."""
    n = int(round(metres * PPM * big))
    return detail(resize(load(root, "cc0/%s/%s.jpg" % (name, name)), n, n), r)


def crop(root, rel, box, w, h, r=18):
    x0, y0, x1, y1 = box
    return detail(resize(load(root, rel)[y0:y1, x0:x1], w, h), r)


def sew(rng, sources, count, lo, hi, turn=True):
    """Ragged scraps of the sources, one over the other, until the picture is covered several times. Scans close on themselves, so a
    scrap may run over their edge; crops of our photos (marked by "crop") may not."""
    out = np.zeros((N, N, 3))
    first = sources[0][0]
    yy, xx = np.mgrid[:N, :N]
    out[:] = first[yy % first.shape[0], xx % first.shape[1]]
    pick = [i for i, s in enumerate(sources) for _ in range(s[1])]
    for _ in range(count):
        src, _, kind = sources[pick[rng.integers(len(pick))]]
        n = int(rng.integers(lo, hi))
        if kind == "crop":
            n = min(n, src.shape[0], src.shape[1])
            y, x = rng.integers(0, src.shape[0] - n + 1), rng.integers(0, src.shape[1] - n + 1)
        else:
            y, x = rng.integers(0, 10000, 2)
        bit = src[np.ix_((np.arange(n) + y) % src.shape[0], (np.arange(n) + x) % src.shape[1])]
        if turn:
            bit = np.rot90(bit, int(rng.integers(4)))
        if rng.random() < 0.5:
            bit = bit[:, ::-1]
        v, u = np.mgrid[:n, :n] / (n - 1) * 2 - 1
        lump = resize(rng.random((7, 7)), n, n, Image.BICUBIC)
        m = B.ss(0.42, 0.55, 1.15 - np.hypot(u, v) + (lump - 0.5) * 0.9 - 0.25)[..., None]
        ys, xs = (np.arange(n) + rng.integers(N)) % N, (np.arange(n) + rng.integers(N)) % N
        out[np.ix_(ys, xs)] = out[np.ix_(ys, xs)] * (1 - m) + bit * m
    return out


def crack_mask(root, rng):
    """Cracks as they run in the scans, stamped turned at any angle, thin and never a closed net."""
    a = 1 - lum(resize(load(root, "cc0/cracked_concrete_02/cracked_concrete_02.jpg"), 256, 256))
    a = np.clip((wblur(a, 1) - wblur(a, 9)) / 0.10, 0, 1)
    b = 1 - lum(resize(load(root, "cc0/asphalt_02/asphalt_02.jpg"), 256, 256))
    b = np.clip((b - wblur(b, 12)) / 0.16, 0, 1)
    out = np.zeros((N, N))
    for src, count in ((a, 26), (b, 30)):
        big = Image.fromarray((np.tile(src, (2, 2)) * 255).astype(np.uint8))
        for _ in range(count):
            n = int(rng.integers(110, 230))
            t = np.asarray(big.rotate(float(rng.uniform(0, 360)), Image.BILINEAR), float)[256 - n // 2:256 - n // 2 + n, 256 - n // 2:256 - n // 2 + n] / 255
            v, u = np.mgrid[:n, :n] / (n - 1) * 2 - 1
            m = B.ss(0.0, 0.25, 0.95 - np.hypot(u, v) + (resize(rng.random((5, 5)), n, n, Image.BICUBIC) - 0.5) * 0.5)
            ys, xs = (np.arange(n) + rng.integers(N)) % N, (np.arange(n) + rng.integers(N)) % N
            out[np.ix_(ys, xs)] = np.maximum(out[np.ix_(ys, xs)] * (1 - m), t * m)
    return out


def water(root, rng, mud):
    """Still water: nearly one tone in big slow shapes (the sky in it, painted), a few leaves and bits floating."""
    slow = V.evenly(wblur(rng.normal(size=(N, N)), 14)) * 2 - 1
    slow = 0.55 * slow * np.abs(slow)
    bits = lum(mud)
    out = np.repeat((slow * 1.4)[..., None], 3, 2)
    out[wblur(bits, 1) > 1.55] += 2.2
    return out


def fence(root, rng, pal, gravel, allowed, prev):
    """The concrete of our own photos, sewn like the ground, in seven states of the same pixels."""
    raw = P.concrete_field(root, rng, pal, 700, 200, [0, 230, 470, 700])
    d = sew(rng, [(detail(raw, 26), 1, "crop")], 260, 70, 170)
    sheet = []
    for name, (over, amount, dark, contrast) in FENCE.items():
        base = 0.6 * pal["FENCE_GREY"] + 0.4 * pal["CONCRETE_DARK"]
        g = np.clip(lum(d), -2.6, 1.9)[..., None]
        if name == "bare":                                                # the skin has come off: stones and sand
            a = base * 0.55 + pal["MORTAR_DARK"] * 0.4 + np.clip(lum(gravel), -2, 1.9)[..., None] * 0.07
        else:
            a = base if over is None else base * (1 - amount) + pal[over] * amount
            a = a * dark + (g + (d - lum(d)[..., None]) * 0.4) * contrast
        if name == "rust":
            a = a + np.clip(g, 0, 2) * (pal["RUST_BRIGHT"] - pal["RUST"]) * 0.25
        px, _ = P.cut(a, pal, FENCE_COLOURS)
        path = os.path.join(B.OUT, "fence_%s.png" % name)
        Image.fromarray(px).convert("P", palette=Image.ADAPTIVE, colors=32).save(path, optimize=True)
        got = {tuple(c) for c in np.asarray(Image.open(path).convert("RGB")).reshape(-1, 3).tolist()}
        print("fence_%-13s colours %2d  outside the palette %d  mean brightness %.0f" % (name, len(got), len(got - allowed), lum(px.astype(float)).mean()))
        assert len(got) <= B.MAX_COLOURS and got <= allowed
        sheet.append(px[:256, :256])
    if prev:
        Image.fromarray(np.hstack(sheet)).save(os.path.join(prev, "fence_states.png"))


def main():
    root, prev = sys.argv[1], sys.argv[2] if len(sys.argv) > 2 else ""
    pal = B.read_palette()
    rng = np.random.default_rng(SEED)
    fields = {
        "asphalt": sew(rng, [(scan(root, "asphalt_02", 3.0), 3, ""), (scan(root, "tarred_gravel", 2.2, big=1.3), 2, ""),
                             (scan(root, "worn_asphalt", 2.0, big=1.3), 1, ""), (scan(root, "road_damaged", 2.2), 1, "")], 420, 40, 110),
        "dirt": sew(rng, [(scan(root, "dry_mud_field_001", 3.0), 2, ""), (scan(root, "forest_ground_05", 2.0, big=1.2), 2, ""),
                          (crop(root, "own/zntk-09-czerwony-piasek-korytarz.jpg", (300, 930, 1100, 1330), 190, 150), 4, "crop")], 380, 50, 130, False),
        "mud": sew(rng, [(scan(root, "brown_mud_03", 1.3, big=1.7), 3, ""), (scan(root, "brown_mud_02", 1.3, big=1.7), 2, "")], 300, 60, 120, False),
        "grass": sew(rng, [(scan(root, "sparse_grass", 2.0, big=1.3), 3, ""), (scan(root, "grass_ground", 2.5, big=1.2), 2, "")], 380, 40, 110),
        "straw": sew(rng, [(crop(root, "own/zntk-01-teren-wieza-cisnien.jpg", (790, 1345, 1085, 1495), 170, 90), 3, "crop"),
                           (scan(root, "sparse_grass", 2.0, big=1.3), 1, "")], 420, 40, 90, False),
        "gravel": sew(rng, [(scan(root, "rubble", 2.0, big=1.0), 3, ""), (scan(root, "gravel_floor_02", 2.0, big=2.5), 2, "")], 420, 30, 90),
        "cinder": sew(rng, [(np.minimum(scan(root, "burned_ground_01", 1.0, big=1.8), 0.9), 3, ""), (scan(root, "tarred_gravel", 2.2, big=1.4), 2, "")], 420, 40, 90),
    }
    fields["water"] = water(root, rng, fields["mud"])
    allowed = {tuple((v * 255 + 0.5).astype(int)) for v in pal.values()}
    sheet = []
    for name, (field, base, contrast, chroma, colours) in LAYERS.items():
        d = fields[field]
        lo = -1.5 if field == "asphalt" else -2.6                         # the scan's own straight cracks: cracks are the shader's job
        g = np.clip(lum(d), lo, 1.9)[..., None]                         # no white specks: they sparkle in the dark
        a = sum(pal[k] * w for k, w in base.items()) + (g + (d - lum(d)[..., None]) * chroma) * contrast
        if name.startswith("gravel"):                                     # bits of fallen brick and plaster between the stones
            chip = V.evenly(np.repeat(np.repeat(rng.random((N // 4, N // 4)), 4, 0), 4, 1) + 0.12 * rng.random((N, N)))
            a = np.where((chip > 0.965)[..., None], a * 0.4 + pal["BRICK_DARK"] * (0.6 if name == "gravel" else 0.35), a)
        if name == "cinder":
            a = np.where((rng.random((N, N)) > 0.994)[..., None], pal["RUST"], a)
        px, used = P.cut(a, pal, colours)
        path = os.path.join(B.OUT, "ground_%s.png" % name)
        Image.fromarray(px).convert("P", palette=Image.ADAPTIVE, colors=32).save(path, optimize=True)
        back = np.asarray(Image.open(path).convert("RGB"))
        got = {tuple(c) for c in back.reshape(-1, 3).tolist()}
        print("ground_%-13s colours %2d  outside the palette %d  mean brightness %.0f" % (name, len(got), len(got - allowed), lum(back.astype(float)).mean()))
        assert len(got) <= B.MAX_COLOURS and got <= allowed
        sheet.append(px)
    wall = V.masks(root)
    m = np.dstack([wall[..., 0], crack_mask(root, rng), wall[..., 2]])
    Image.fromarray((np.clip(m, 0, 1) * 255 + 0.5).astype(np.uint8)).save(os.path.join(B.OUT, "ground_masks.png"))
    fence(root, np.random.default_rng(SEED + 1), pal, fields["gravel"], allowed, prev)
    if prev:
        rows = [np.hstack(sheet[i:i + 5]) for i in range(0, 15, 5)]
        Image.fromarray(np.vstack(rows)).save(os.path.join(prev, "ground_layers.png"))


if __name__ == "__main__":
    main()
