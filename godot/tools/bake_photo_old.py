#!/usr/bin/env python3
"""Bakes the pictures of the signal box, the weigher's hut and the dead growth of depot 6 (#713).

  python godot/tools/bake_photo_old.py <photo folder> [<preview folder>]     (needs Pillow + numpy)

<photo folder>: a copy of the private repo kolektyw-moodboard (ZNTK/, osiedle/) plus cc0/<name>/. NEVER put raw photos into this public
repo, only the small results.
  own  zntk-06  the dirty roof edge of a wagon (grime on felt and glass)
  CC0  https://polyhaven.com/a/<name> (licence CC0, https://polyhaven.com/license), 1K colour maps, for what our photos lack:
       weathered_plank_siding, worn_planks, wood_peeling_paint_weathered (boards, painted frames), tarred_gravel, bitumen (roofing felt),
       dirty_concrete (dirt on glass), bark_willow_02, bark_brown_02 (bark), and cut-outs with an alpha map for the plants:
       wild_rooibos_bush (bare twigs), nettle_plant, shrub_01, shrub_03, shrub_04 (withered leaves, seed stalks), grass_medium_01,
       grass_medium_02 (dry grass)
  ours wall_brick_*.png (tools/bake_photo_wall.py), recoloured to grey silicate brick
old_<family>.png, 512 x 512 px = four pictures of 256 px (4 m at 64 px/m), closed on all sides: base | pale / dirty | broken; read by
shaders/old_photo.gdshader, which lays the wear out over every piece. old_silicate_<state>.png: read by shaders/wall_photo.gdshader.
growth_cards.png, 512 px = 16 see-through cards of 128 px; growth_bark.png = birch | black locust. shaders/growth_photo.gdshader.
Every file: at most 24 palette colours.
"""
import os, sys
import numpy as np
from PIL import Image
import bake_photo_tex as B
import bake_photo_station as P
import bake_photo_rolling as R
from bake_photo_tex import load, resize, lum, ss

SEED = 7130
WOODS = "GUARD_MOUSTACHE GUARD_FUR WOOD WOOD_DARK FLOORBOARDS GUARD_BROW LOCUST_POD ROBINIA_BARK SOOT MUD CINDER MORTAR_DARK PANEL_DARK DIRT CONCRETE_DARK SILICATE_DARK VARNISH".split()
FELTS = "FELT_BLACK FELT_GREY TAR SOOT ASPHALT CINDER MORTAR_DARK STEEL_DARK CONCRETE_DARK MOSS GRASS_DULL GUARD_GREEN MUD PANEL_DARK DIRT".split()
GLASS = "LEAD_GREY GLASS_DIRTY CAB_GLASS STEEL_DARK FLOOR_DARK FELT_GREY CINDER MORTAR_DARK SOOT COAL CONCRETE_DARK GUARD_GREEN_DARK TAR SILICATE_DARK".split()
CREAMS = "PLASTER WHITEWASH_DARK SILICATE SILICATE_LIGHT CONCRETE CONCRETE_DARK SILICATE_DARK MORTAR_GREY DIRT WOOD WOOD_DARK GUARD_MOUSTACHE CINDER SOOT MORTAR_DARK STRAW".split()
SILICATES = "SILICATE SILICATE_DARK SILICATE_LIGHT CONCRETE_DARK CONCRETE MORTAR_GREY MORTAR_DARK CINDER WHITEWASH_DARK ETERNIT ETERNIT_DARK FELT_GREY SOOT DIRT GUARD_GREEN FLOOR_DARK ASPHALT LEAD_GREY".split()
PLANTS = "ROBINIA_BARK LOCUST_POD SOOT MUD WOOD_DARK WOOD DIRT GRASS_DULL GRASS_DARK GRASS_LIGHT GUARD_GREEN GUARD_GREEN_DARK STRAW FLOORBOARDS GUARD_BROW GUARD_MOUSTACHE CINDER WALLPAPER_DARK WOOL_DARK MOSS TAR STEEL_DARK".split()
BARKS = "PLASTER WHITEWASH_DARK SILICATE SILICATE_DARK CONCRETE_DARK CONCRETE BIRCH_MARK SOOT CINDER MORTAR_DARK ROBINIA_BARK LOCUST_POD MUD GUARD_BROW WOOD_DARK FELT_BLACK DIRT MOSS TAR".split()


def quads(name, pics, pal, colours, allowed):
    return R.save("old_" + name, np.vstack([np.hstack(pics[:2]), np.hstack(pics[2:])]), pal, colours, allowed)


def boards(rng, src, n, wide):
    """Boards `wide` px across, each cut from another place of the scan (its grain along x); returns detail and the joints."""
    out, gap = np.zeros((n, n, 3)), np.zeros((n, n))
    for y in range(0, n, wide):
        x = 0
        cuts = sorted(rng.integers(0, n, 2))
        for x0, x1 in ((cuts[0], cuts[1]), (cuts[1], cuts[0] + n)):       # a row is two lengths of board
            if x1 - x0 < 4:
                continue
            row = rng.integers(0, src.shape[0] - wide)
            col = rng.integers(0, src.shape[1])
            bit = np.take(src[row:row + wide], np.arange(x1 - x0) + col, 1, mode="wrap")
            out[y:y + wide, np.arange(x0, x1) % n] = bit + (rng.random() - 0.5) * 0.9
            gap[y:y + wide, x0 % n] = 1
        gap[y] = 1
    return out, gap[..., None]


def families(root, rng, pal, allowed):
    n, ppm = 256, 64
    c = lambda **k: R.colour(pal, k)
    dirt = R.sew(rng, n, [(R.crop(root, "own/zntk-06-wagon-badania.jpg", (60, 190, 1900, 262), 0.75, 12), 2), (R.scan(root, "dirty_concrete", 3.0, ppm, 20), 2)], 300, 24, 80, False)
    grain = R.scan(root, "weathered_plank_siding", 1.57, ppm, 5, 1.8)
    worn = np.rot90(R.scan(root, "worn_planks", 2.0, ppm, 6, 1.5))
    out = []
    # floor boards and old timber
    for name, wide, src, cols in (("floor", 8, worn, [c(FLOORBOARDS=.6, WOOD=.4), c(GUARD_MOUSTACHE=.6, DIRT=.4), c(WOOD_DARK=.5, SOOT=.5), c(ROBINIA_BARK=.6, MUD=.4)]),
                                  ("timber", 16, grain, [c(WOOD_DARK=.6, LOCUST_POD=.4), c(GUARD_BROW=.5, CONCRETE_DARK=.5), c(SOOT=.6, ROBINIA_BARK=.4), c(MUD=.5, LOCUST_POD=.5)])):
        pics = []
        d, gap = boards(rng, src * 0.8 + 0.0, n, wide)
        for i, col in enumerate(cols):
            a = R.paint(d + (dirt * 0.6 if i == 2 else 0), col, 0.034 if i != 1 else 0.04, 0.35)
            if i == 3:                                                    # rotten: the soft wood has fallen out along the grain
                rot = R.evenly(R.wblur(rng.normal(size=(n, n)), 6) + 0.25 * R.wblur(rng.normal(size=(n, n)), 2))
                rot = R.evenly(np.mean([np.roll(rot, k, 1) for k in range(-6, 7)], 0))
                a = np.where((rot > 0.72)[..., None], a * 0.42, a)
                a[(rot > 0.66) & (rot <= 0.72)] *= 1.25
            pics.append(a * (1 - 0.55 * gap))
        out.append(quads(name, pics, pal, WOODS, allowed))
    # painted window and door frames: cream oil paint coming off grey wood
    peel = resize(load(root, "cc0/wood_peeling_paint_weathered/wood_peeling_paint_weathered.jpg"), n, n)
    keep = R.evenly(-(peel[..., 0] - peel[..., 2]) + 0.4 * R.wblur(rng.normal(size=(n, n)), 5)) > 0.52
    d = R.detail(peel, 10) * 0.6 + dirt * 0.5
    four = np.where(keep[..., None], R.paint(d, c(WHITEWASH_DARK=.7, SILICATE=.3), 0.03), R.paint(np.pad(grain, [(0, n), (0, n), (0, 0)], "wrap")[:n, :n], c(GUARD_MOUSTACHE=.4, CONCRETE_DARK=.6), 0.04))
    four[np.roll(keep & ~np.roll(keep, -1, 0), 1, 0)] *= 0.6
    out.append(quads("cream", [R.paint(d, c(WHITEWASH_DARK=.6, SILICATE=.4), 0.03), R.paint(d, c(PLASTER=.35, WHITEWASH_DARK=.65), 0.03),
                               R.paint(d + dirt * .5, c(CONCRETE_DARK=.6, DIRT=.4), 0.032), four], pal, CREAMS, allowed))
    # roofing felt: sanded, sun-bleached, mossy, torn down to the older layer
    grit = R.sew(rng, n, [(R.scan(root, "tarred_gravel", 2.0, ppm, 8, 1.4), 2), (R.scan(root, "tarred_gravel", 2.0, ppm, 16, 1.0), 1)], 300, 24, 80)
    lay = R.detail(resize(load(root, "cc0/bitumen/diffuse.jpg"), n, n), 24)
    d = grit * 0.8 + lay * 0.35 + dirt * 0.35
    moss = R.evenly(R.wblur(rng.normal(size=(n, n)), 7) + 0.5 * R.wblur(rng.normal(size=(n, n)), 2) + lum(dirt) * 0.05)
    out.append(quads("felt", [R.paint(d, c(FELT_GREY=.55, TAR=.45), 0.026, 0.2), R.paint(d, c(CINDER=.5, CONCRETE_DARK=.3, FELT_GREY=.2), 0.03, 0.2),
                              np.where((moss > 0.55)[..., None], R.paint(d, c(MOSS=.45, GRASS_DULL=.55), 0.045, 0.2), R.paint(d, c(TAR=.6, SOOT=.4), 0.024, 0.2)),
                              R.paint(d + dirt * .5, c(FELT_BLACK=.7, SOOT=.3), 0.02, 0.2)], pal, FELTS, allowed))
    # window glass nobody has washed for ten years: dark, dusty, streaked, smeared
    down = np.mean([np.roll(dirt, k, 0) for k in range(-9, 10)], 0)
    d = down / lum(down).std() * 0.7 + dirt * 0.5
    out.append(quads("glass", [R.paint(d, c(CAB_GLASS=.45, GLASS_DIRTY=.55), 0.016, 0.1), R.paint(d, c(GLASS_DIRTY=.85, LEAD_GREY=.15), 0.022, 0.1),
                               R.paint(d, c(GLASS_DIRTY=.45, FELT_GREY=.35, CINDER=.2), 0.034, 0.2), R.paint(d, c(COAL=.8, CAB_GLASS=.2), 0.008, 0.1)], pal, GLASS, allowed))
    return out


def silicate(rng, pal, allowed):
    """Our own photo bricks in grey: the same bond, soot, damp and lime as the red walls (#691), so the same shader lays them out."""
    base = {"clean": ("SILICATE", 1.05), "soot1": ("SILICATE", 1.05), "soot3": ("SILICATE_DARK", 1.0), "damp2": ("SILICATE_DARK", 1.05), "wash2": ("SILICATE_LIGHT", .95)}
    ref = lum(np.asarray(Image.open(os.path.join(B.OUT, "wall_brick_clean.png")).convert("RGB"), float) / 255)
    goal = pal["SILICATE"] * 0.68
    out = []
    for state in base:
        a = np.asarray(Image.open(os.path.join(B.OUT, "wall_brick_%s.png" % state)).convert("RGB"), float) / 255
        l = lum(a)[..., None]
        l = ref.mean() + (l - ref.mean()) * 0.8                             # joints less black than between red bricks
        tint = (a - a.mean(2, keepdims=True)) * 0.10 + l * (goal / lum(goal)) * (lum(goal) / ref.mean())
        out.append(R.save("old_silicate_" + state, np.clip(tint, 0, 1), pal, SILICATES, allowed))
    return out


# cut-outs in the plant scans: (file, alpha, [boxes as shares of 300])
TWIGS = ("wild_rooibos_bush/diffuse.jpg", "wild_rooibos_bush/alpha.png", [(5, 113, 62, 297), (85, 147, 140, 297), (143, 197, 172, 297)])
STALK = ("shrub_03/diffuse.jpg", "shrub_03/alpha.png", [(222, 72, 270, 265), (186, 20, 212, 70)])
NETTLE = ("nettle_plant/dry_diff.jpg", "nettle_plant/alpha.png", [(5, 20, 55, 75), (103, 45, 160, 100), (150, 115, 195, 165), (113, 188, 176, 256)])
LEAVES = ("shrub_04/diffuse.jpg", "shrub_04/alpha.png", [(38, 28, 69, 98), (130, 120, 160, 188), (181, 114, 208, 176), (269, 192, 299, 277), (111, 209, 144, 277), (15, 217, 43, 283)])
BIG = ("shrub_01/diffuse.jpg", "shrub_01/alpha.png", [(5, 177, 76, 271), (17, 24, 60, 90)])
BLADES = ("grass_medium_02/dry_diff.jpg", "grass_medium_02/alpha.png", [(8, 0, 30, 290), (44, 48, 92, 290), (106, 65, 123, 220), (138, 15, 186, 230), (200, 45, 252, 270), (236, 78, 257, 188), (270, 0, 292, 297)])
CLUMPS = ("grass_medium_01/dry_diff.jpg", "grass_medium_01/alpha.png", [(58, 220, 147, 270), (8, 258, 62, 300), (75, 266, 152, 300), (170, 266, 241, 300)])


def cut_outs(root, spec):
    rgb = load(root, "cc0/" + spec[0])
    al = np.asarray(Image.open(os.path.join(root, "cc0", spec[1])).convert("I"), float)
    al = resize(al / al.max(), rgb.shape[1], rgb.shape[0])
    k = rgb.shape[0] / 300
    out = []
    for x0, y0, x1, y1 in spec[2]:
        s = np.s_[int(y0 * k):int(y1 * k), int(x0 * k):int(x1 * k)]
        out.append(Image.fromarray((np.dstack([rgb[s], al[s]]) * 255).astype(np.uint8), "RGBA"))
    return out


class Card:
    """One 128 px card, drawn at 4x: (0, 0) = the middle of the bottom edge, 1 = its height."""
    S = 512

    def __init__(self, rng):
        self.rng, self.im = rng, Image.new("RGBA", (self.S, self.S))

    def put(self, bit, x, y, tall, turn, tint, wide=1.0):
        """Stands `bit` with its foot at (x, y), `tall` high, leaning `turn` degrees."""
        k = tall * self.S / bit.height
        b = bit.resize((max(2, int(bit.width * k * wide)), max(2, int(bit.height * k))), Image.LANCZOS)
        a = np.asarray(b, float)
        l = lum(a[..., :3])[..., None]
        m = max((l[..., 0] * a[..., 3]).sum() / max(a[..., 3].sum(), 1), 1)
        a[..., :3] = np.clip(tint * 255 * (0.35 + 0.65 * l / m) + (a[..., :3] - l) * 0.25, 0, 255)
        b = Image.fromarray(a.astype(np.uint8), "RGBA")
        big = Image.new("RGBA", (b.height * 2 + b.width, b.height * 2 + b.width))
        c = big.width // 2
        big.paste(b, (c - b.width // 2, c - b.height))
        big = big.rotate(-turn, Image.BICUBIC, center=(c, c))
        at = (int(self.S * (0.5 + x)) - c, int(self.S * (1 - y)) - c)
        lay = Image.new("RGBA", self.im.size)
        lay.paste(big, at)
        self.im = Image.alpha_composite(self.im, lay)

    def done(self, cover):
        a = np.asarray(self.im, float) / 255
        small = resize(np.dstack([a[..., :3] * a[..., 3:], a[..., 3]]), 128, 128)
        al = small[..., 3]
        al[:, [0, 127]] = 0
        al[0] = 0
        return small[..., :3] / np.maximum(al, 0.02)[..., None], al > cover


def cards(root, rng, pal, allowed):
    twigs, stalk, nettle, leaves, big, blades, clumps = [cut_outs(root, s) for s in (TWIGS, STALK, NETTLE, LEAVES, BIG, BLADES, CLUMPS)]
    c = lambda **k: R.colour(pal, k)
    bark, dark = c(ROBINIA_BARK=.6, WOOD_DARK=.4), c(SOOT=.5, ROBINIA_BARK=.5)
    dead = [c(LOCUST_POD=.7, WOOD=.3), c(WOOD=.5, DIRT=.5), c(LOCUST_POD=.5, GRASS_DULL=.5), c(GRASS_DULL=.7, GUARD_GREEN=.3)]
    straw = [c(STRAW=.5, DIRT=.5), c(DIRT=.7, STRAW=.3), c(STRAW=.75, WOOD=.25), c(LOCUST_POD=.6, STRAW=.4)]
    green = [c(GRASS_DULL=.6, GUARD_GREEN=.4), c(GRASS_LIGHT=.6, DIRT=.4), c(GRASS_DARK=.7, LOCUST_POD=.3)]
    any_of = lambda s: s[rng.integers(len(s))]
    g = lambda a: float(rng.normal() * a)
    tiles = []

    def thicket(card, n_twigs, n_leaves, wide=0.42, tall=(0.45, 0.92)):
        tips = []
        for i in range(n_twigs):
            x = (i + 0.5) / n_twigs * 2 - 1 + g(0.08)
            t = rng.uniform(*tall) * (1 - 0.35 * x * x)
            lean = x * 34 + g(8)
            card.put(any_of(twigs), x * wide * 0.55, -0.02, t, lean, bark if rng.random() < .55 else dark, rng.uniform(.8, 1.3))
            for _ in range(3):
                h = rng.uniform(.3, 1) * t
                tips.append((x * wide * 0.55 + np.sin(np.radians(lean)) * h + g(.06), np.cos(np.radians(lean)) * h + g(.05)))
        for _ in range(n_leaves):
            x, y = tips[rng.integers(len(tips))]
            y = max(y, 0.02)
            card.put(any_of(leaves + nettle), x + g(.03), y, rng.uniform(.05, .10), rng.uniform(90, 270), any_of(dead))
    for k in range(4):                                                    # 0-3 dead bushes, the last one keeps the most leaves
        card = Card(rng)
        thicket(card, 11, [14, 40, 70, 120][k])
        for _ in range(6):
            card.put(any_of(blades), g(.2), -.01, rng.uniform(.15, .4), g(22), any_of(straw), 1.6)
        tiles.append(card.done(0.30))
    for k in range(4):                                                    # 4, 5 still a little green, 6, 7 dry stalks with seeds
        card, tone = Card(rng), (green + dead[2:] if k < 2 else dead[:2] + straw[1:])
        for i in range(5):
            x, t, lean = (i - 2) * .11 + g(.03), rng.uniform(.6, .95), (i - 2) * 7 + g(6)
            card.put(any_of(stalk[:1]), x, -.02, t, lean, any_of([bark, dead[1]]) if k < 2 else any_of(dead[:2]), 1.5)
            if k < 2 or i % 2:
                for _ in range(6):
                    h = rng.uniform(.08, .8) * t
                    side = 1 if rng.random() < .5 else -1
                    card.put(any_of(nettle), x + np.sin(np.radians(lean)) * h, h, rng.uniform(.11, .2) * (1.2 - h), side * rng.uniform(60, 125), any_of(tone))
        for _ in range(7):
            card.put(any_of(blades), g(.18), -.01, rng.uniform(.2, .55), g(20), any_of(tone), 1.6)
        tiles.append(card.done(0.30))
    for k in range(4):                                                    # 8, 9 damp dull grass, 10, 11 straw
        card, tone = Card(rng), (green + dead[2:3] if k < 2 else straw)
        for _ in range(170):
            x = g(.17)
            card.put(any_of(blades), float(np.clip(x, -.36, .36)), -.02, rng.uniform(.35, .95), x * 70 + g(13), any_of(tone) * rng.uniform(.65, 1.1), rng.uniform(.35, .8))
        for _ in range(5):
            card.put(any_of(clumps), g(.14), -.02, rng.uniform(.25, .4), g(6), any_of(tone) * .75)
        tiles.append(card.done(0.34))
    for k in range(4):                                                    # 12-14 a branch end with what the autumn left on it, 15 bare
        card = Card(rng)
        tips = []
        for i in range(7):
            lean, t, x = (i - 3) * 27 + g(9), rng.uniform(.4, .62), g(.03)
            card.put(any_of(twigs), x, .28, t, lean, any_of([bark, dark]), 1.1)
            for _ in range(5):
                h = rng.uniform(.25, 1) * t
                tips.append((x + np.sin(np.radians(lean)) * h, .28 + np.cos(np.radians(lean)) * h))
        for _ in range([46, 60, 42, 3][k]):
            x, y = tips[rng.integers(len(tips))]
            card.put(any_of(leaves + big), x + g(.025), y + g(.03), rng.uniform(.07, .12), rng.uniform(110, 250), any_of([straw, dead, green + dead[2:], dead][k]))
        tiles.append(card.done(0.30))
    rgb = np.vstack([np.hstack([t[0] for t in tiles[i:i + 4]]) for i in range(0, 16, 4)])
    al = np.vstack([np.hstack([t[1] for t in tiles[i:i + 4]]) for i in range(0, 16, 4)])
    px, _ = P.cut(np.clip(rgb, 0, 1), pal, PLANTS)
    rgba = np.dstack([px, np.where(al, 255, 0).astype(np.uint8)])
    got = {tuple(q[:3]) for q in rgba.reshape(-1, 4).tolist() if q[3]}
    Image.fromarray(rgba).save(os.path.join(B.OUT, "growth_cards.png"), optimize=True)
    print("growth_cards  colours %d  outside the palette %d  covers %s %%" % (len(got), len(got - allowed), [int(t[1].mean() * 100) for t in tiles]))
    assert len(got) <= B.MAX_COLOURS and got <= allowed
    return rgba


def bark(root, rng, pal, allowed):
    """Birch (left, 4 x 8 m) and black locust: the grain of real bark, the black lips and scars of the birch laid on top."""
    c = lambda **k: R.colour(pal, k)
    rough = lambda name, m: R.detail(resize(load(root, "cc0/%s/diffuse.jpg" % name), int(m * 64), int(m * 64)), 8)
    a = R.sew(rng, 512, [(rough("bark_willow_02", 2.4), 1)], 500, 40, 110, False)[:, :256]
    b = R.sew(rng, 512, [(rough("bark_brown_02", 2.0), 2), (rough("bark_willow_02", 1.6), 1)], 500, 40, 110, False)[:, 256:]
    # birch: thin horizontal lines and torn black patches, wider at the foot of a branch
    flat = np.mean([np.roll(R.wblur(rng.normal(size=(512, 256)), 2), k, 1) for k in range(-10, 11)], 0)
    lips = R.evenly(flat + 0.5 * np.mean([np.roll(R.wblur(rng.normal(size=(512, 256)), 4), k, 1) for k in range(-6, 7)], 0))
    left = R.paint(a * 0.7, c(SILICATE=.5, WHITEWASH_DARK=.5), 0.045, 0.2)
    left = np.where((lips > 0.86)[..., None], R.paint(a, c(BIRCH_MARK=.8, CINDER=.2), 0.02), left)
    left = np.where(((lips > 0.78) & (lips <= 0.86))[..., None], left * 0.72, left)
    right = R.paint(b, c(ROBINIA_BARK=.55, GUARD_BROW=.25, CINDER=.2), 0.05, 0.4)
    return R.save("growth_bark", np.hstack([left, right]), pal, BARKS, allowed)


def main():
    root, prev = sys.argv[1], sys.argv[2] if len(sys.argv) > 2 else ""
    pal = B.read_palette()
    allowed = {tuple((v * 255 + 0.5).astype(int)) for v in pal.values()}
    a = families(root, np.random.default_rng(SEED), pal, allowed)
    b = silicate(np.random.default_rng(SEED + 1), pal, allowed)
    p = cards(root, np.random.default_rng(SEED + 2), pal, allowed)
    k = bark(root, np.random.default_rng(SEED + 3), pal, allowed)
    if prev:
        back = np.where(p[..., 3:] > 0, p[..., :3], np.array([90, 100, 130], np.uint8))
        Image.fromarray(np.vstack([np.hstack(a[:4]), np.hstack([a[4], b[0][:512, :512] if b[0].shape[0] >= 512 else np.pad(b[0], ((0, 512 - b[0].shape[0]), (0, 0), (0, 0))), back, k])])).save(os.path.join(prev, "old.png"))


if __name__ == "__main__":
    main()
