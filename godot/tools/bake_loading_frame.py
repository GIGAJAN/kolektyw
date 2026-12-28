# The frame round the loading screen picture (#1172): a night's haul and a guard's supper, swept to the edges.
#   python godot/tools/bake_loading_frame.py [folder for previews]
# Writes godot/materials/loading/frame_{top,bottom,left,right,tl,tr,bl,br}.png: four long rows laid from their middle
# outwards, four heaps over the corners. Every pixel is one palette colour or fully clear, so it scales as hard pixels.
# Numbers and what lies where: data/loading_frame.json. The things: loading_junk_things.py. With a folder: previews over
# depot6.png in three window shapes (2x), two corners at 4x and a sheet of all things.
import json
import sys
import zlib
from pathlib import Path

import numpy as np
from PIL import Image

from loading_junk_things import PAL, ROOT, SS, THINGS, Thing, col, fbm, lin, noise

OUT = ROOT / "materials/loading"
CFG = json.loads((ROOT / "data/loading_frame.json").read_text(encoding="utf-8"))
BAYER = (np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) + 0.5) / 16  # as in retro.gdshader


def oklab(c):
    m = np.cbrt(np.clip(c @ np.array([[0.4122, 0.2119, 0.0883], [0.5363, 0.6807, 0.2817], [0.0514, 0.1074, 0.6300]]), 0, None))
    return m @ np.array([[0.2105, 1.9780, 0.0259], [0.7936, -2.4286, 0.7828], [-0.0041, 0.4506, -0.8087]])


COLOURS = np.array([PAL[n] for n in CFG["colours"]], np.uint8)
LAB = oklab(lin(COLOURS / 255))


def sprite(name, angle, seed, size=1.0):
    """One thing, lit: linear colour and where it is, at 1 pixel = 1 unit."""
    t = Thing(name, angle, seed, size)
    l = CFG["light"]
    d = np.array(l["dir"]) / np.linalg.norm(l["dir"])
    h = np.where(t.on, t.h, 0) * t.size
    gy, gx = np.gradient(h, 1 / SS)
    n = np.stack([-np.clip(gx, -2.5, 2.5), -np.clip(gy, -2.5, 2.5), np.ones_like(gx)], -1)
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    lit = l["ambient"] + l["strength"] * np.clip(n @ d, 0, 1)
    half = d + [0, 0, 1]
    glint = np.clip(n @ (half / np.linalg.norm(half)), 0, 1) ** 40 * t.gloss
    grime = 1 - t.dirt * np.clip((fbm(t.x / 6 + 9, t.y / 6, seed + 77) - 0.42) * 2.2, 0, 0.8)
    rgb = (t.rgb * (lit * grime)[..., None] + glint[..., None] * col("CONCRETE_LIGHT") * 0.6) * t.on[..., None]
    m = t.half * 2
    box = lambda a: a.reshape(m, SS, m, SS, -1).mean((1, 3))
    share = box(t.on.astype(float))[..., 0]
    return box(rgb) / np.maximum(share, 1e-6)[..., None], share > 0.5


class Piece:
    def __init__(self, name, w, h):
        self.name, self.w, self.h = name, w, h
        self.seed = CFG["seed"] + zlib.crc32(name.encode()) % 9973
        self.rng = np.random.default_rng(self.seed)
        self.x, self.y = np.meshgrid(np.arange(w) + 0.5, np.arange(h) + 0.5)
        self.rgb, self.on = np.zeros((h, w, 3)), np.zeros((h, w), bool)
        self.things = np.zeros((h, w), bool)
        self.by = np.tile(BAYER, (h // 4 + 1, w // 4 + 1))[:h, :w]

    def bench(self, inside):
        """The dark boards the things lie on, seen only in the gaps."""
        c = CFG["bench"]
        grain = noise(self.x / 23, self.y / 1.6, 5) * 0.8 + fbm(self.x / 9, self.y / 9, 6) * 0.7
        self.rgb = np.where(inside[..., None], col(c["colour"], c["bright"]) * grain[..., None], self.rgb)
        self.on |= inside

    def lay(self, art, cx, cy):
        rgb, on = art
        m = on.shape[0]
        x0, y0 = int(round(cx - m / 2)), int(round(cy - m / 2))
        full = np.zeros((self.h + 2 * m, self.w + 2 * m), bool)
        if not (-m <= x0 <= self.w and -m <= y0 <= self.h):
            return
        full[y0 + m:y0 + 2 * m, x0 + m:x0 + 2 * m] = on
        view = lambda dx, dy: full[m - dy:m - dy + self.h, m - dx:m - dx + self.w]
        me = view(0, 0)
        near = view(1, 0) | view(-1, 0) | view(0, 1) | view(0, -1)
        long = CFG["shadow"]
        dark = near.copy()
        for k in range(1, long + 1):
            cast = view(round(k * 0.5), k)
            dark |= cast if k < long else cast & (self.by > 0.5)
        dark &= ~me
        self.rgb = np.where(dark[..., None], self.rgb * 0.12, self.rgb)
        self.on |= dark | me
        pic = np.zeros((self.h + 2 * m, self.w + 2 * m, 3))
        pic[y0 + m:y0 + 2 * m, x0 + m:x0 + 2 * m] = rgb
        self.rgb = np.where(me[..., None], pic[m:m + self.h, m:m + self.w], self.rgb)
        self.things |= me

    def render(self):
        lab = oklab(self.rgb * CFG["exposure"])
        lab[..., 0] += (self.by - 0.5) * CFG["dither"]
        d = ((lab[..., None, :] - LAB) ** 2 * [1, 2.2, 2.2]).sum(-1)
        img = np.zeros((self.h, self.w, 4), np.uint8)
        img[..., :3] = COLOURS[d.argmin(-1)]
        img[..., 3] = 255
        img[~self.on] = 0
        return Image.fromarray(img, "RGBA")


def bake_bar(side):
    c = CFG["bars"][side]
    p = Piece(side, *c["size"])
    flat = side in ("top", "bottom")
    long, deep = (p.w, p.h) if flat else (p.h, p.w)
    s = p.x if flat else p.y
    t = {"top": p.y, "left": p.x, "bottom": p.h - p.y, "right": p.w - p.x}[side]
    lo, hi = CFG["bench"]["in"]
    p.bench(t < lo + (hi - lo) * noise(s / 13, 0.5, p.seed) + 3 * (noise(s / 3, 4.5, p.seed) - 0.5))
    def at(a, d):
        return {"top": (a, d), "left": (d, a), "bottom": (a, p.h - d), "right": (p.w - d, a)}[side]
    todo, a = [], -8.0
    for i, name in enumerate(c["things"]):
        if a > long + 20:
            break
        # Lying more along the edge than across it, never two at the same slant.
        turn = p.rng.uniform(4, 30) * (1 if i % 2 else -1) + (180 if p.rng.random() < 0.5 else 0) + (0 if flat else 90)
        art = sprite(name, turn, p.seed + i * 13)
        ys, xs = np.nonzero(art[1])
        m = art[1].shape[0] / 2
        u, v = (xs - m, ys - m) if flat else (ys - m, xs - m)
        inner = {"top": v.max() + 1, "left": v.max() + 1, "bottom": -v.min(), "right": -v.min()}[side]
        reach = c["limit"] - p.rng.uniform(0, 1) ** 2 * 8
        d = min(reach - inner, c["limit"] * 0.55)
        a += -u.min()
        todo.append((art, a, d))
        a += u.max() + p.rng.uniform(-4, 3)
    for i in p.rng.permutation(len(todo)):
        p.lay(todo[i][0], *at(todo[i][1], todo[i][2]))
    # Small stuff only where the row left a gap.
    cover = p.things.any(0) if flat else p.things.any(1)
    depth = np.array([(p.things[:, k] if flat else p.things[k]).sum() for k in range(long)])
    k, i = 6, 0
    while k < long - 6:
        if depth[max(0, k - 5):k + 6].mean() < c["limit"] * 0.42:
            name = CFG["small"][i % len(CFG["small"])]
            i += 1
            p.lay(sprite(name, p.rng.uniform(0, 360), p.seed + 900 + i), *at(k, p.rng.uniform(0.35, 0.72) * c["limit"]))
            k += 22
        k += 4
    return p.render()


def bake_corner(name):
    c = CFG["corners"][name]
    w, h = c["size"]
    p = Piece(name, w, h)
    u = p.x if name[1] == "l" else w - p.x
    v = p.y if name[0] == "t" else h - p.y
    p.bench((np.sqrt(u) + np.sqrt(v)) ** 2 / 2 + 9 * (noise(u / 6, v / 6, p.seed) - 0.5) < c["bench"])
    for i, (thing, a, d, turn) in enumerate(c["things"]):
        p.lay(sprite(thing, turn, p.seed + i * 17), a if name[1] == "l" else w - a, d if name[0] == "t" else h - d)
    return p.render()


def lay(parts, w, h, under):
    """The same rules as scripts/loading_frame.gd: sides, then top and bottom, all from their middle, then the corners."""
    im = under.convert("RGBA")
    def put(n, x, y):
        q = parts[n]
        im.alpha_composite(q.crop((max(0, -x), max(0, -y), min(q.width, w - x), min(q.height, h - y))), (max(0, x), max(0, y)))
    put("left", 0, (h - parts["left"].height) // 2)
    put("right", w - parts["right"].width, (h - parts["right"].height) // 2)
    put("top", (w - parts["top"].width) // 2, 0)
    put("bottom", (w - parts["bottom"].width) // 2, h - parts["bottom"].height)
    for n in ("tl", "tr", "bl", "br"):
        put(n, 0 if n[1] == "l" else w - parts[n].width, 0 if n[0] == "t" else h - parts[n].height)
    return im.convert("RGB")


def luma(a):
    return a[..., 0] * 0.2126 + a[..., 1] * 0.7152 + a[..., 2] * 0.0722


def previews(parts, art, out):
    for label, w in (("16x9", 768), ("21x9", 1008), ("4x3", 576)):
        k = max(w / art.width, 432 / art.height)
        big = art.resize((round(art.width * k), round(art.height * k)), Image.NEAREST)
        x, y = (big.width - w) // 2, (big.height - 432) // 2
        im = lay(parts, w, 432, big.crop((x, y, x + w, y + 432)))
        im.resize((w * 2, 864), Image.NEAREST).save(out / f"junk_{label}.png")
        if w == 768:
            zoom = Image.new("RGB", (1296, 520))
            for i, box in enumerate(((0, 302, 160, 432), (608, 302, 768, 432))):
                zoom.paste(im.crop(box).resize((640, 520), Image.NEAREST), (i * 656, 0))
            zoom.save(out / "junk_zoom.png")
            zoom.paste(0, (0, 0, 1296, 520))
            for i, box in enumerate(((0, 0, 160, 130), (608, 0, 768, 130))):
                zoom.paste(im.crop(box).resize((640, 520), Image.NEAREST), (i * 656, 0))
            zoom.save(out / "junk_zoom_top.png")
    sheet = Piece("sheet", 420, 270)
    sheet.bench(np.ones((270, 420), bool))
    for i, n in enumerate(THINGS):
        sheet.lay(sprite(n, -20, 40 + i), 35 + (i % 7) * 58, 34 + (i // 7) * 66)
    sheet.render().convert("RGB").resize((1680, 1080), Image.NEAREST).save(out / "junk_sheet.png")


def main():
    parts = {n: bake_bar(n) for n in CFG["bars"]}
    parts.update({n: bake_corner(n) for n in CFG["corners"]})
    allowed, top = set(PAL.values()), 0
    for n, im in parts.items():
        im.save(OUT / f"frame_{n}.png", optimize=True)
        a = np.array(im)
        on = a[..., 3] > 0
        used = {tuple(int(q) for q in c) for c in np.unique(a[on][:, :3], axis=0)}
        ys, xs = np.nonzero(on)
        u = xs.max() + 1 if n in ("left", "tl", "bl") else im.width - xs.min()
        v = ys.max() + 1 if n in ("top", "tl", "tr") else im.height - ys.min()
        reach = v if n in ("top", "bottom") else u if n in ("left", "right") else f"{u} wide, {v} high"
        if n in ("bl", "br"):   # how wide the heap is where the words stand
            high = xs[ys < im.height - parts["bottom"].height]
            reach += f", {high.max() + 1 if n == 'bl' else im.width - high.min()} wide above the row"
        b = luma(a[on][:, :3].astype(float))
        top = max(top, b.max())
        print(f"frame_{n}: {im.width}x{im.height}, reach {reach}, {len(used)} colours, outside palette {len(used - allowed)}, half-clear {int(((a[..., 3] > 0) & (a[..., 3] < 255)).sum())}, brightest {b.max():.0f}, mean {b.mean():.0f}")
    art = Image.open(OUT / "depot6.png").convert("RGB")
    print(f"brightest frame pixel {top:.0f}, lamp {luma(np.array(art).astype(float)).max():.0f}")
    if len(sys.argv) > 1:
        previews(parts, art, Path(sys.argv[1]))


if __name__ == "__main__":
    main()
