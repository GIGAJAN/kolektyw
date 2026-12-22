#!/usr/bin/env python3
"""Bakes the pictures of depot 6 tracks and rolling stock (#699), laid on by shaders/track_photo.gdshader and rolling_wear.gdshader.

  python godot/tools/bake_photo_rolling.py <photo folder> [<preview folder>]     (needs Pillow + numpy)

<photo folder>: a copy of the private repo kolektyw-moodboard (ZNTK/, osiedle/) plus cc0/<name>/<name>.jpg. NEVER put raw photos into
this public repo, only the small results.
  own  zntk-05  the grey end wall of a wagon (a bare sheet between the ribs, no lettering) = dust and dents of painted steel
  own  zntk-06  the dirty roof edge of a wagon                                             = grime and soot on steel
  own  zntk-04  wheel rims and the oily black bogie frames                                 = rust and oil on running gear
  CC0  https://polyhaven.com/a/<name> (licence CC0, https://polyhaven.com/license), 1K colour map, for what our photos lack:
       green_metal_rust, blue_metal_plate (scratched paint), rusty_metal_04 (how paint comes off in flakes), rust_coarse_01,
       rusty_metal_05 (rust), wood_peeling_paint_weathered (paint on boards), weathered_plank_siding (old boards, sleepers),
       rubble, gravel_floor_02 (ballast stones), sparse_grass (weeds)
rolling_<family>.png, 512 x 512 px = four pictures of 256 px (4 m at 64 px/m), closed on all sides: the SAME paint as
base | pale / dirty | peeling. rolling_rust.png = rust | dark wet rust / grime | oil. track_<layer>.png, 512 px = 10.7 m at 48 px/m.
Every file: at most 24 palette colours. Calm on purpose: everything big (where it rusts, runs, peels) is laid out by the shaders over
the whole wagon or track. wagon_marks_<model>_<side>.png = the graffiti, numbers and door lines of the old box wagon pictures
(places/depot6_old/boxWagon*.png) cut out of their red boards, palette colours, see-through where there is only paint.
"""
import os, sys
import numpy as np
from PIL import Image
import bake_photo_tex as B
import bake_photo_station as P
from bake_photo_tex import load, resize, lum, ss

SEED = 6990
HERE = os.path.dirname(os.path.abspath(__file__))

BROWNS = "RUST RUST_BRIGHT BRICK_SOOT BRICK_DARK SOOT MUD ROBINIA_BARK LOCUST_POD GUARD_COLLAR_FUR WOOD_DARK MORTAR_DARK CINDER".split()
GREYS = "CONCRETE_DARK SILICATE_DARK LEAD_GREY FELT_GREY FELT_BLACK TAR ASPHALT STEEL_DARK CINDER MORTAR_DARK SOOT ETERNIT_DARK".split()
REDS = ["OXIDE_RED", "BRICK_DARK", "BRICK_RED", "GUARD_SKIN_DRIED_SHADE", "GUARD_SKIN_DRIED", "GUARD_MOUTH", "BUM_SCARF", "VARNISH", "BUM_BEANIE_A"]
WOODS = ["GUARD_MOUSTACHE", "GUARD_FUR", "WOOD", "WOOD_DARK", "SILICATE_DARK", "DOG_COAT", "FLOORBOARDS", "GUARD_BROW", "MORTAR_GREY"]
GREENS = ["LOCO_GREEN", "OIL_GREEN_DARK", "OIL_GREEN_LIGHT", "PAINT_GREEN_FADED", "LAMPERIA_GREEN", "GUARD_GREEN", "GAS_BOTTLE_GREEN", "GRASS_DULL", "GUARD_GREEN_DARK", "ETERNIT"]

# family -> [base colour (shares), pale, dirty, what shows under the paint (shares), flakes: metal | board, colours]
FAMILIES = {
    "boards": [{"OXIDE_RED": 0.42, "GUARD_SKIN_DRIED_SHADE": 0.36, "BRICK_SOOT": 0.22}, {"GUARD_SKIN_DRIED_SHADE": 0.6, "OXIDE_RED": 0.25, "GUARD_SKIN_DRIED": 0.15},
               {"BRICK_SOOT": 0.6, "SOOT": 0.4}, {"GUARD_MOUSTACHE": 0.6, "SILICATE_DARK": 0.4}, "board", REDS + WOODS + BROWNS],
    "red": [{"OXIDE_RED": 0.45, "GUARD_SKIN_DRIED_SHADE": 0.3, "BRICK_SOOT": 0.25}, {"GUARD_SKIN_DRIED_SHADE": 0.65, "OXIDE_RED": 0.35},
            {"BRICK_SOOT": 0.55, "SOOT": 0.45}, {"RUST": 0.3, "SOOT": 0.7}, "metal", REDS + BROWNS + GREYS],
    "green": [{"LOCO_GREEN": 0.75, "GRASS_DULL": 0.25}, {"PAINT_GREEN_FADED": 0.6, "LOCO_GREEN": 0.4}, {"OIL_GREEN_DARK": 0.5, "SOOT": 0.5},
              {"RUST": 0.75, "SOOT": 0.25}, "metal", GREENS + BROWNS + ["STEEL_DARK", "TAR", "PANEL_DARK", "SILICATE_DARK"]],
    "steel": [{"FELT_GREY": 0.55, "MORTAR_DARK": 0.45}, {"CONCRETE_DARK": 0.7, "CINDER": 0.3}, {"SOOT": 0.6, "STEEL_DARK": 0.4},
              {"RUST": 0.8, "SOOT": 0.2}, "metal", GREYS + BROWNS],
    "black": [{"TAR": 0.8, "FELT_BLACK": 0.2}, {"FELT_GREY": 0.7, "SOOT": 0.3}, {"FELT_BLACK": 0.6, "MUD": 0.4},
              {"RUST": 0.6, "BRICK_SOOT": 0.4}, "metal", GREYS + BROWNS + ["COAL", "BIRCH_MARK", "PANEL_DARK"]],
    "yellow": [{"SAFETY_YELLOW_FADED": 0.6, "WOOL_DARK": 0.4}, {"WALLPAPER": 0.7, "SAFETY_YELLOW_FADED": 0.3}, {"WALLPAPER_DARK": 0.5, "SOOT": 0.5},
               {"RUST": 0.8, "SOOT": 0.2}, "metal", ["SAFETY_YELLOW_FADED", "WALLPAPER", "WOOL", "WOOL_DARK", "WALLPAPER_DARK", "STRAW", "DIRT"] + BROWNS],
}


def wblur(a, r):
    """Blur that goes on over the edges of the picture."""
    k = min(3 * r, min(a.shape[:2]))
    return B.blur(np.pad(a, [(k, k), (k, k)] + [(0, 0)] * (a.ndim - 2), "wrap"), r)[k:-k, k:-k]


def detail(a, r):
    """What is left of a photo without its own big light and colour areas: mean 0, brightness spread 1."""
    d = a - wblur(a, r)
    return d / lum(d).std()


def scan(root, name, metres, ppm, r, big=1.0):
    n = int(round(metres * ppm * big))
    return detail(resize(load(root, "cc0/%s/%s.jpg" % (name, name)), n, n), r)


def crop(root, rel, box, scale, r):
    x0, y0, x1, y1 = box
    return detail(resize(load(root, rel)[y0:y1, x0:x1], int((x1 - x0) * scale), int((y1 - y0) * scale)), r)


def evenly(a):
    r = np.empty(a.size)
    r[np.argsort(a.reshape(-1), kind="stable")] = np.linspace(0, 1, a.size)
    return r.reshape(a.shape)


def sew(rng, n, sources, count, lo, hi, turn=True):
    """Ragged scraps of the sources, one over the other, closed on all sides: no scan shows as a tile. sources: (field, weight)."""
    first = sources[0][0]
    yy, xx = np.mgrid[:n, :n]
    out = first[yy % first.shape[0], xx % first.shape[1]].copy()
    pick = [i for i, s in enumerate(sources) for _ in range(s[1])]
    for _ in range(count):
        src = sources[pick[rng.integers(len(pick))]][0]
        h, w = (min(int(rng.integers(lo, hi)), src.shape[0]), min(int(rng.integers(lo, hi)), src.shape[1]))
        y, x = rng.integers(0, src.shape[0] - h + 1), rng.integers(0, src.shape[1] - w + 1)
        bit = src[y:y + h, x:x + w]
        if turn:
            bit = np.rot90(bit, int(rng.integers(4)))
        if rng.random() < 0.5:
            bit = bit[:, ::-1]
        h, w = bit.shape[:2]
        v, u = np.mgrid[:h, :w]
        v, u = v / max(h - 1, 1) * 2 - 1, u / max(w - 1, 1) * 2 - 1
        m = ss(0.42, 0.55, 0.9 - np.hypot(u, v) + (resize(rng.random((7, 7)), w, h, Image.BICUBIC) - 0.5) * 0.9)[..., None]
        ys, xs = (np.arange(h) + rng.integers(n)) % n, (np.arange(w) + rng.integers(n)) % n
        out[np.ix_(ys, xs)] = out[np.ix_(ys, xs)] * (1 - m) + bit * m
    return out


def colour(pal, shares):
    return sum(pal[k] * w for k, w in shares.items())


def paint(d, base, contrast, chroma=0.3, lo=-2.4, hi=1.8):
    """A photo's detail on a palette colour; no single pale pixels: they sparkle in the dark."""
    g = np.clip(lum(d), lo, hi)[..., None]
    return base + (g + (d - lum(d)[..., None]) * chroma) * contrast


def save(name, a, pal, colours, allowed):
    px, _ = P.cut(a, pal, list(dict.fromkeys(colours)))
    path = os.path.join(B.OUT, name + ".png")
    Image.fromarray(px).convert("P", palette=Image.ADAPTIVE, colors=32).save(path, optimize=True)
    got = {tuple(c) for c in np.asarray(Image.open(path).convert("RGB")).reshape(-1, 3).tolist()}
    print("%-15s %dx%d  colours %2d  outside the palette %d  mean brightness %.0f" % (name, px.shape[1], px.shape[0], len(got), len(got - allowed), lum(px.astype(float)).mean()))
    assert len(got) <= B.MAX_COLOURS and got <= allowed
    return px


def rolling(root, rng, pal, allowed):
    n, ppm = 256, 64
    sheet = sew(rng, n, [(crop(root, "own/zntk-05-wagon-tyl.jpg", (875, 590, 1050, 890), 0.6, 14), 3), (scan(root, "blue_metal_plate", 2.5, ppm, 14), 2),
                         (scan(root, "green_metal_rust", 1.0, ppm, 14, 1.6), 2)], 260, 24, 80, False)
    dirt = sew(rng, n, [(crop(root, "own/zntk-06-wagon-badania.jpg", (60, 190, 1900, 262), 0.75, 12), 2), (crop(root, "own/zntk-04-wozki-wagonowe.jpg", (1050, 905, 1500, 965), 0.8, 12), 2),
                        (scan(root, "rust_coarse_01", 2.2, ppm, 12), 1)], 300, 22, 70, False)
    rust = sew(rng, n, [(scan(root, "rust_coarse_01", 2.2, ppm, 10), 2), (scan(root, "rusty_metal_05", 1.25, ppm, 10, 1.2), 2),
                        (crop(root, "own/zntk-04-wozki-wagonowe.jpg", (300, 910, 520, 990), 0.7, 10), 2)], 300, 22, 70, False)
    # how paint comes off: pale = paint still there, dark = bare. On boards the flakes run along the grain.
    metal = lum(resize(load(root, "cc0/rusty_metal_04/rusty_metal_04.jpg"), n, n))
    metal = evenly(metal - wblur(metal, 30))
    boards = resize(load(root, "cc0/wood_peeling_paint_weathered/wood_peeling_paint_weathered.jpg"), n, n)
    grain = detail(boards, 10)
    board = evenly(-(boards[..., 0] - boards[..., 2]) + 0.4 * wblur(rng.normal(size=(n, n)), 5))
    old = scan(root, "weathered_plank_siding", 1.57, ppm, 8, n / 100.48)
    out = []
    for name, (base, pale, dirty, under, how, colours) in FAMILIES.items():
        d = sheet * 0.75 + (grain * 0.55 if how == "board" else 0)
        c = 0.020 if name == "black" else 0.028
        one, two = paint(d, colour(pal, base), c), paint(d + dirt * 0.4, colour(pal, pale), c)
        three = paint(d * 0.6 + dirt * 0.8, colour(pal, dirty), 0.022)
        left = (board if how == "board" else metal)
        keep = left > (0.50 if how == "board" else 0.46)
        bare = paint(old if how == "board" else rust, colour(pal, under), 0.034, 0.4)
        four = np.where(keep[..., None], one * 0.96, bare)
        edge = keep & ~np.roll(keep, -1, 0)                                # the shadow right under a flake
        four[np.roll(edge, 1, 0)] *= 0.62
        a = np.vstack([np.hstack([one, two]), np.hstack([three, four])])
        out.append(save("rolling_" + name, a, pal, colours, allowed))
    a = np.vstack([np.hstack([paint(rust, colour(pal, {"RUST": 0.85, "RUST_BRIGHT": 0.15}), 0.040, 0.5), paint(rust, colour(pal, {"RUST": 0.4, "BRICK_SOOT": 0.3, "SOOT": 0.3}), 0.030, 0.4)]),
                   np.hstack([paint(dirt, colour(pal, {"SOOT": 0.55, "MORTAR_DARK": 0.45}), 0.026, 0.3), paint(dirt, colour(pal, {"TAR": 0.6, "MUD": 0.4}), 0.020, 0.2)])])
    out.append(save("rolling_rust", a, pal, BROWNS + GREYS + ["VARNISH", "BUM_BEANIE_A"], allowed))
    return out


STONES = "CONCRETE_DARK SILICATE_DARK LEAD_GREY ASPHALT FELT_GREY FELT_BLACK CINDER MORTAR_DARK SOOT BRICK_SOOT TAR ETERNIT_DARK WOOD_DARK GUARD_BROW LOCUST_POD RUST MUD PANEL_DARK STEEL_DARK".split()
WEEDS = "GRASS_DULL GRASS_DARK GRASS_LIGHT GUARD_GREEN GUARD_GREEN_DARK DIRT STRAW LOCUST_POD ROBINIA_BARK SOOT MUD PANEL_DARK MOSS WOOD_DARK STEEL_DARK CINDER ASPHALT FELT_GREY".split()


def track(root, rng, pal, allowed):
    n, ppm = 512, 48
    stones = sew(rng, n, [(scan(root, "rubble", 2.0, ppm, 9, 1.5), 3), (scan(root, "gravel_floor_02", 2.0, ppm, 9, 3.0), 2)], 520, 34, 90)
    weeds = sew(rng, n, [(scan(root, "sparse_grass", 2.0, ppm, 14, 1.4), 1)], 420, 34, 90)
    wood = sew(rng, n, [(scan(root, "weathered_plank_siding", 1.57, ppm, 6, 1.3), 1)], 500, 40, 110, False)
    steel = sew(rng, n, [(scan(root, "rust_coarse_01", 2.2, ppm, 8), 2), (scan(root, "rusty_metal_05", 1.25, ppm, 8, 1.2), 2),
                         (crop(root, "own/zntk-04-wozki-wagonowe.jpg", (300, 910, 520, 990), 0.6, 8), 2)], 700, 22, 70, False)
    dark = np.clip(-lum(stones) - 0.7, 0, 1)[..., None]                    # the gaps between the stones stay dark
    layers = {
        "ballast": (paint(stones, colour(pal, {"CONCRETE_DARK": 0.35, "CINDER": 0.65}), 0.042, 0.5), STONES),
        "ballast_oil": (paint(stones, colour(pal, {"SOOT": 0.6, "TAR": 0.4}), 0.036, 0.2), STONES),
        "ballast_rust": (paint(stones, colour(pal, {"RUST": 0.45, "GUARD_BROW": 0.55}), 0.048, 0.3), STONES + ["VARNISH", "GUARD_MOUSTACHE"]),
        "weeds": (np.where((lum(weeds) > -0.1)[..., None], paint(weeds, colour(pal, {"GRASS_DULL": 0.7, "LOCUST_POD": 0.3}), 0.05, 0.4), paint(stones, colour(pal, {"SOOT": 0.6, "CINDER": 0.4}), 0.04)), WEEDS),
        "rail_rust": (paint(steel, colour(pal, {"RUST": 0.65, "BRICK_SOOT": 0.2, "RUST_BRIGHT": 0.15}), 0.034, 0.4), BROWNS + GREYS + ["VARNISH"]),
        "rail_head": (paint(steel, colour(pal, {"LEAD_GREY": 0.55, "CONCRETE_DARK": 0.45}), 0.030, 0.5), BROWNS + GREYS + ["GUARD_ZIP", "GUARD_SKIN_DRIED_SHADE"]),
        "sleeper": (paint(wood, colour(pal, {"ROBINIA_BARK": 0.5, "SOOT": 0.5}), 0.030, 0.3), BROWNS + GREYS + ["PANEL_DARK", "GUARD_BROW"]),
        "sleeper_dry": (paint(wood, colour(pal, {"GUARD_BROW": 0.6, "CINDER": 0.4}), 0.040, 0.4), BROWNS + GREYS + WOODS),
    }
    out = []
    for name, (a, colours) in layers.items():
        if name.startswith("ballast"):
            a = a * (1 - 0.35 * dark)
        out.append(save("track_" + name, a, pal, colours, allowed))
    return out


def marks(pal, allowed):
    """Graffiti, numbers and door lines of the old wagon sides: whatever is not the red board of the six pictures' common background."""
    old = os.path.join(HERE, "..", "places", "depot6_old")
    pics = {(m, s): np.asarray(Image.open(os.path.join(old, "boxWagon%d_%d.png" % (m, s))).convert("RGB"), float) / 255 for m in (1, 2, 3) for s in (0, 1)}
    back = np.median(np.stack(list(pics.values())), 0)
    # the X and the frame of the door are in every picture: darker than the boards round them
    h, w = back.shape[:2]
    names = "TEXT_PAPER PLASTER PAPER SAFETY_YELLOW_FADED WALLPAPER WARNING_BLACK SOOT GUARD_BATON_WHITE_GRIP GUARD_OLD_CAP_TOP GLASS_BLOCK ALUMINIUM BUM_PATCH_B PHONE_GREY GUARD_LIP GUARD_CAPILLARIES EYE_SKIN EYE_IRIS_LIGHT WHITEWASH_DARK SILICATE".split()
    door = np.zeros((h, w), bool)
    u0, u1 = int(w * 0.415), int(w * 0.585)
    zone = lum(back)[:, u0:u1]
    door[:, u0:u1] = zone < 0.74 * np.median(zone)
    for (m, s), a in pics.items():
        d = np.abs(a - back).sum(2)
        hue = (a[..., 0] > a[..., 1] * 1.45) & (a[..., 0] < 0.52)          # red-brown = the old painted rust spots: the shader rusts
        on = (d > 0.16) & ~hue
        near = sum(np.roll(np.roll(on, i, 0), j, 1).astype(int) for i in (-1, 0, 1) for j in (-1, 0, 1))
        on &= near >= 4
        px, _ = P.cut(np.clip(a * 0.86, 0, 1), pal, names)                 # old, washed-out spray
        rgba = np.dstack([px, np.where(on, 255, 0).astype(np.uint8)])
        rgba[door & ~on] = [*(pal["BRICK_SOOT"] * 255 + 0.5).astype(np.uint8), 255]
        rgba[rgba[..., 3] == 0] = 0
        path = os.path.join(B.OUT, "wagon_marks_%d_%d.png" % (m, s))
        Image.fromarray(rgba).save(path, optimize=True)
        got = {tuple(c[:3]) for c in rgba.reshape(-1, 4).tolist() if c[3]}
        print("wagon_marks_%d_%d  %dx%d  colours %2d  outside the palette %d  covers %.0f %%" % (m, s, w, h, len(got), len(got - allowed), on.mean() * 100))
        assert len(got) <= B.MAX_COLOURS and got <= allowed


def shunter_marks(pal, allowed):
    """The warning stripes and the number of the shunter model, in palette colours."""
    for i, names in ((0, ["SAFETY_YELLOW_FADED", "WALLPAPER", "WARNING_BLACK", "SOOT", "WALLPAPER_DARK"]), (2, ["PAPER", "WALLPAPER", "WARNING_BLACK", "WOOL_DARK"])):
        a = np.asarray(Image.open(os.path.join(HERE, "..", "places", "depot6_old", "shunter_%d.png" % i)).convert("RGB"), float) / 255
        px, _ = P.cut(a, pal, names)
        assert {tuple(c) for c in px.reshape(-1, 3).tolist()} <= allowed
        Image.fromarray(px).save(os.path.join(B.OUT, "shunter_marks_%d.png" % i), optimize=True)


def main():
    root, prev = sys.argv[1], sys.argv[2] if len(sys.argv) > 2 else ""
    pal = B.read_palette()
    allowed = {tuple((v * 255 + 0.5).astype(int)) for v in pal.values()}
    a = rolling(root, np.random.default_rng(SEED), pal, allowed)
    b = track(root, np.random.default_rng(SEED + 1), pal, allowed)
    marks(pal, allowed)
    shunter_marks(pal, allowed)
    if prev:
        a.append(a[-1] * 0)
        Image.fromarray(np.vstack([np.hstack(a[:4]), np.hstack(a[4:8])])).save(os.path.join(prev, "rolling.png"))
        Image.fromarray(np.vstack([np.hstack(b[:4]), np.hstack(b[4:])])).save(os.path.join(prev, "track.png"))


if __name__ == "__main__":
    main()
