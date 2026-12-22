#!/usr/bin/env python3
"""Bakes the photo wall textures of #648: godot/textures/photo/<name>.png, 256x128 px for ONE 6 x 3 m wall (43 px/m).

  python godot/tools/bake_photo_tex.py <photo folder> [<preview folder>] [<wall>]     (needs Pillow + numpy)

<photo folder> = a copy of the private repo kolektyw-moodboard (ZNTK/*.jpg, osiedle/*.jpg; "own/x.jpg" below finds x.jpg in
either), plus cc0/<name>/<name>.jpg (Poly Haven, 1K colour map).
RAW PHOTOS NEVER GO INTO THIS PUBLIC REPO, only the small results. <preview folder> gets x4 pictures of every wall before
and after the palette cut (keep it outside the repo too). <wall> (e.g. lamperia_own) bakes only that one.
CC0 photos, https://polyhaven.com/a/<name>: red_bricks_04, concrete_wall_006, concrete_wall_007, concrete_wall_003 (dirt shapes).
Steps: crop + straighten -> flatten the light -> lay out the whole wall -> shrink -> dirt by height -> at most 24 palette colours.
"""
import os, re, sys
import numpy as np
from PIL import Image, ImageOps

W, H, S = 256, 128, 4          # final size; the wall is laid out S times bigger, then shrunk
PPM = W / 6.0                  # pixels per metre
MAX_COLOURS, DITHER = 24, 0.013  # dither: how far (OKLab lightness) the 4x4 pattern pushes a pixel
HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "textures", "photo")
# Never on a wall: figures, the eye HUD, cable sheaths, and the bright UI / lamp colours.
SKIP = re.compile(r"^(GUARD_(?!GREEN)|EYE_|BUM_|DOG_|FIRE|TORCH|FLASH|MERCURY|SODIUM|DAYLIGHT|GOOD_|WARNING|BRASS|TEXT_|SAFETY|NIGHT|COPPER|CORD_|PHONE_|CABLE_|COAX_|LEAD_|PLASTER_GROOVE)")
# Per wall: palette colours whose hue is wrong there (soot turning olive, mortar turning yellow, paint turning mustard).
OLIVE = "DIRT|STRAW|WOOL|WALLPAPER|PAPER|MOSS|LICHEN|GRASS|DITCH|FOG_|GUARD_GREEN|GAS_|CONCRETE_MOSSY|GRID_|STEEL_DARK|COAL|FLOOR_DARK|BALLAST|LAMPERIA_PALE"
AVOID = {"brick_cc0": OLIVE + "|ALUMINIUM|GLASS|RUST_BRIGHT|VARNISH", "brick_own": OLIVE + "|ALUMINIUM|GLASS|RUST_BRIGHT|VARNISH",
         "lamperia_own": "CIRCUIT|LICHEN|CONCRETE_MOSSY|MOSS|ALUMINIUM|GLASS_DIRTY|WALLPAPER|WOOL|STRAW|DIRT|GUARD_GREEN|GRASS|DITCH|FOG_",
         "panel_cc0": OLIVE + "|ALUMINIUM|GLASS"}


def load(root, rel):
    if rel.startswith("own/"):                                            # own/zntk-..., own/osiedle-... -> the repo's folders
        name = rel[4:]
        rel = ("ZNTK/" if name.startswith("zntk") else "osiedle/") + name
    return np.asarray(ImageOps.exif_transpose(Image.open(os.path.join(root, rel))).convert("RGB"), float) / 255


def img(a):
    return Image.fromarray((np.clip(a, 0, 1) * 255 + 0.5).astype(np.uint8))


def resize(a, w, h, how=Image.BOX):
    if a.ndim == 2:
        return np.asarray(Image.fromarray(a.astype(np.float32)).resize((w, h), how), float)
    return np.dstack([resize(a[..., i], w, h, how) for i in range(a.shape[2])])


def quad(a, tl, tr, br, bl, w, h):
    """Straighten a wall seen at an angle: the four corners in the photo become a w x h rectangle."""
    dst = [(0, 0), (w, 0), (w, h), (0, h)]
    m, v = [], []
    for (x, y), (u, t) in zip(dst, (tl, tr, br, bl)):
        m += [[x, y, 1, 0, 0, 0, -u * x, -u * y], [0, 0, 0, x, y, 1, -t * x, -t * y]]
        v += [u, t]
    c = np.linalg.solve(np.array(m, float), np.array(v, float))
    return np.asarray(img(a).transform((w, h), Image.PERSPECTIVE, c, Image.BICUBIC), float) / 255


def blur(a, r):
    """Box blur twice, edges repeated."""
    r = max(1, int(r))
    k = np.ones(2 * r + 1) / (2 * r + 1)
    for _ in range(2):
        for ax in (0, 1):
            pad = [(0, 0)] * a.ndim
            pad[ax] = (r, r)
            a = np.apply_along_axis(lambda v: np.convolve(v, k, "valid"), ax, np.pad(a, pad, "edge"))
    return a


def lum(a):
    return a @ np.array([0.299, 0.587, 0.114])


def flatten(a, r, keep=0.25):
    """Take out the photo's own light (flash, vignette, shade), keep a little of it."""
    lo = blur(lum(a), r)
    return np.clip(a * ((lo.mean() / np.maximum(lo, 0.02)) ** (1 - keep))[..., None], 0, 1)


def grade(a, target, contrast=1.0, sat=1.0):
    """Move the mean colour to `target`, scale contrast around it and the colour differences between spots."""
    d = (a - a.reshape(-1, 3).mean(0))
    g = lum(d)[..., None]
    return np.array(target) + g * contrast + (d - g) * sat


def ss(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0), 0, 1)
    return t * t * (3 - 2 * t)


def noise(rng, cell_x, cell_y, w=W, h=H):
    g = rng.random((int(h / cell_y) + 3, int(w / cell_x) + 3))
    return resize(g, w + int(2 * cell_x), h + int(2 * cell_y), Image.BICUBIC)[:h, :w]


def sharpen(a, amount):
    return np.clip(a + (a - blur(a, 1)) * amount, 0, 1)


def mix(a, colour, t):
    return a * (1 - t[..., None]) + np.array(colour) * t[..., None]


# ---------------------------------------------------------------- palette

def read_palette():
    src = open(os.path.join(HERE, "..", "scripts", "palette.gd"), encoding="utf8").read()
    out = {}
    for name, hx in re.findall(r'const (\w+) := Color\("#([0-9a-f]{6})"\)', src):
        out[name] = np.array([int(hx[i:i + 2], 16) for i in (0, 2, 4)]) / 255
    return out


def oklab(a):
    c = np.where(a <= 0.04045, a / 12.92, ((np.maximum(a, 0) + 0.055) / 1.055) ** 2.4)
    lms = c @ np.array([[0.4122214708, 0.2119034982, 0.0883024619], [0.5363325363, 0.6806995451, 0.2817188376],
                        [0.0514459929, 0.1073969566, 0.6299787005]])
    return np.cbrt(lms) @ np.array([[0.2104542553, 1.9779984951, 0.0259040371], [0.7936177850, -2.4285922050, 0.7827717662],
                                    [-0.0040720468, 0.4505937099, -0.8086757660]])


def palette_cut(a, pal, avoid):
    """Every pixel becomes one palette colour: pick the 24 colours that serve this wall best, then nearest + light 4x4 dither."""
    names = [n for n in pal if not SKIP.match(n) and not re.match(avoid, n)]
    cols = np.array([pal[n] for n in names])
    b = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) / 15 - 0.5
    lab = oklab(np.clip(a, 0, 1))
    lab[..., 0] += np.tile(b, (H // 4, W // 4)) * 2 * DITHER
    d = ((lab.reshape(-1, 1, 3) - oklab(cols)[None]) ** 2 * np.array([1, 2.5, 2.5])).sum(2)
    best, chosen = np.full(len(d), 9.0), []
    for _ in range(MAX_COLOURS):
        i = int(np.argmin(np.minimum(d, best[:, None]).sum(0)))
        chosen.append(i)
        best = np.minimum(best, d[:, i])
    pick = np.array(chosen)[np.argmin(d[:, chosen], 1)]
    used = [names[i] for i in dict.fromkeys(pick.tolist())]
    return (cols[pick].reshape(H, W, 3) * 255 + 0.5).astype(np.uint8), used


# ---------------------------------------------------------------- brick

def courses(sig, lo, hi):
    """Rows of the mortar lines: the chain of dark rows with a believable spacing."""
    p = sig - np.convolve(np.pad(sig, hi, "edge"), np.ones(2 * hi + 1) / (2 * hi + 1), "valid")
    p, n, mid = p / p.std(), len(p), (lo + hi) / 2
    best, prev = np.where(np.arange(n) < hi, p, 1e9), np.full(n, -1)
    for i in range(lo, n):
        for s in range(lo, min(hi, i) + 1):
            c = best[i - s] + p[i] + 0.15 * (s - mid) ** 2 * (8.0 / mid) ** 2
            if i >= hi and c < best[i] or i < hi and c < best[i] - 1:
                best[i], prev[i] = c, i - s
    i, out = n - hi + int(np.argmin(best[n - hi:])), []
    while i >= 0:
        out.append(i)
        i = prev[i]
    return out[::-1]


def straight_bricks(a, sig, lo, hi, scale_x, blocks):
    """Resample so that every brick course is exactly 4 final pixels high and its mortar line fills the first of them.
    Without this the 1 px mortar beats against the pixel grid and the wall turns to stripes."""
    h, w = sig.shape
    ref = courses(sig[:, w // 3:2 * w // 3].mean(1), lo, hi)
    xs = (np.arange(blocks) + 0.5) * w / blocks
    lines = []
    for b in range(blocks):
        s = sig[:, int(b * w / blocks):int((b + 1) * w / blocks)].mean(1)
        lines.append([y + int(np.argmin([s[min(max(y + o, 0), h - 1)] + abs(o) * 0.002 for o in range(-3, 4)])) - 3 for y in ref])
    lines = np.array(lines, float)
    n, c = len(ref) - 1, 4 * S
    out_w = int(w * scale_x)
    ux = (np.arange(out_w) + 0.5) / scale_x
    at = np.array([np.interp(ux, xs, lines[:, k]) for k in range(n + 1)])
    out = np.zeros((n * c, out_w, 3))
    for k in range(n):
        step = at[k + 1] - at[k]
        for j in range(c):
            y = np.clip(at[k] + step * ((j + 0.5) / c - 0.125), 0, h - 1.001)
            x = np.clip(ux - 0.5, 0, w - 1.001)
            yi, xi, fy, fx = y.astype(int), x.astype(int), (y % 1)[:, None], (x % 1)[:, None]
            out[k * c + j] = ((a[yi, xi] * (1 - fx) + a[yi, xi + 1] * fx) * (1 - fy)
                              + (a[yi + 1, xi] * (1 - fx) + a[yi + 1, xi + 1] * fx) * fy)
    return out, n


def lay_strips(strips, w):
    """Put strips side by side; each join follows the least visible path instead of a straight line."""
    out = strips[0]
    for s in strips[1:]:
        ov = 14 * S
        e = ((out[:, -ov:] - s[:, :ov]) ** 2).sum(2)
        cost = e.copy()
        for y in range(1, len(e)):
            p = np.pad(cost[y - 1], 1, constant_values=1e9)
            cost[y] += np.minimum(np.minimum(p[:-2], p[1:-1]), p[2:])
        x, m = int(np.argmin(cost[-1])), np.zeros(e.shape, bool)
        for y in range(len(e) - 1, -1, -1):
            m[y, x:] = True
            if y:
                lo = max(0, x - 1)
                x = lo + int(np.argmin(cost[y - 1, lo:x + 2]))
        out = np.hstack([out[:, :-ov], np.where(m[..., None], s[:, :ov], out[:, -ov:]), s[:, ov:]])
    assert out.shape[1] >= w, out.shape
    return out[:, :w]


def strips_of(bricks, layout):
    """layout: (first course, mirrored) per strip, 32 courses each."""
    c = 4 * S
    return [bricks[r * c:(r + 32) * c, ::-1 if m else 1] for r, m in layout]


def brick_wall(strips, mortar, line, pal, grime, seed, tone, contrast, sat):
    """Bricks from the strips, then soot under the top, damp from the ground, a pale salt line."""
    rng = np.random.default_rng(seed)
    a = resize(lay_strips(strips, W * S), W, H)
    a = grade(sharpen(a, 0.7), tone, contrast, sat)
    # hand fix: the mortar pixel of each course, stronger here and weaker there (some of it has fallen out)
    row = (np.arange(H) % 4 == 0)[:, None] * line * (0.3 + ss(0.3, 0.75, noise(rng, 9, 6)))
    a = mix(a, mortar, row)
    up = 3.0 - (np.arange(H)[:, None] + 0.5) / PPM          # height above the floor in metres
    n = 0.55 * grime + 0.45 * noise(rng, 26, 14)
    drips = noise(rng, 3, 40)
    soot = ss(0.35, 1.0, (up - 1.75) / 1.25 + (n - 0.5) * 1.5 + (drips - 0.5) * 0.45)
    a = mix(a, pal["SOOT"], soot * 0.72)
    damp = ss(0.35, 0.9, (0.75 - up) / 0.75 + (n - 0.45) * 1.3)
    a = mix(a * (1 - 0.25 * damp[..., None]), pal["MUD"], damp * 0.62)
    salt = ss(0.62, 0.85, noise(rng, 18, 7) * 0.6 + noise(rng, 4, 3) * 0.4) * np.exp(-((up - 0.85) / 0.3) ** 2)
    return mix(a, pal["WHITEWASH_DARK"], salt * 0.55)


# ---------------------------------------------------------------- lamperia

def flakes(patch):
    """Cut every peeled spot (not green) out of a straightened piece of the photo: list of (colours, mask)."""
    green = patch[..., 1] - 0.5 * (patch[..., 0] + patch[..., 2])
    bare = blur(green, 1) < 0.55 * np.percentile(green, 75)
    seen, out = np.zeros(bare.shape, bool), []
    for y0, x0 in np.argwhere(bare):
        if seen[y0, x0]:
            continue
        seen[y0, x0], todo, px = True, [(y0, x0)], []
        while todo:
            y, x = todo.pop()
            px.append((y, x))
            for yy, xx in ((y + 1, x), (y - 1, x), (y, x + 1), (y, x - 1)):
                if 0 <= yy < bare.shape[0] and 0 <= xx < bare.shape[1] and bare[yy, xx] and not seen[yy, xx]:
                    seen[yy, xx] = True
                    todo.append((yy, xx))
        px = np.array(px)
        (t, l), (b, r) = px.min(0), px.max(0) + 1
        if len(px) < 40 or l == 0 or r == bare.shape[1]:    # too small, or cut off by the edge of the photo piece
            continue
        m = np.zeros((b - t, r - l))
        m[px[:, 0] - t, px[:, 1] - l] = 1
        out.append((patch[t:b, l:r], m))
    return sorted(out, key=lambda f: -f[1].sum())


def lamperia(root, pal, grime):
    rng = np.random.default_rng(648)
    room = load(root, "own/zntk-11-pokoj-zielone-sciany.jpg")
    white = load(root, "own/zntk-08-czerwony-piasek-pokoj.jpg")
    mw, mh = int(0.62 * PPM * S), int(1.5 * PPM * S)
    left = flatten(quad(room, (1392, 332), (1636, 310), (1632, 940), (1392, 880), mw, mh), 30)
    right = flatten(quad(room, (1716, 302), (1976, 280), (1940, 880), (1710, 925), mw, mh), 30)
    clean = flatten(quad(room, (170, 480), (330, 470), (350, 760), (170, 760), 128, 256), 20)
    # The whole 6 m of distemper is one unbroken piece of the other room's wall: damp streaks, cracks, no repeat.
    top = flatten(white[:372], 150, 0.75)
    top = grade(sharpen(resize(top, W, H), 0.9), pal["PLASTER"] * 0.94, 1.35, 1.2)
    # The oil paint keeps the unevenness of the plaster under it: the lower, more scarred part of the same wall, mirrored.
    under = lum(sharpen(resize(flatten(white[90:420, 1500:250:-1], 25, 0.0), W, H), 0.8))
    paint = np.ones((H, W, 3)) * pal["LAMPERIA_PALE"]
    grain = lum(resize(np.hstack([clean, clean[:, ::-1]] * 4), W, H))
    shade = 0.96 + (under - under.mean()) * 2.6 + (grain - grain.mean()) * 3.5 + (noise(rng, 50, 20) - 0.5) * 0.24
    paint *= np.minimum(shade, 1.04)[..., None]                  # nothing brighter: the palette has no paler green than the paint

    big = np.repeat(np.repeat(paint, S, 0), S, 1)
    bits = flakes(left) + flakes(right)
    print("   flakes cut from the photo:", len(bits))
    half, covered = H * S // 2, np.zeros((H * S, W * S), bool)
    placed = 0
    for i in range(900):
        col, m = bits[int(rng.random() ** 1.5 * len(bits))]
        k = rng.uniform(0.8, 1.5)
        fh, fw = max(4, int(m.shape[0] * k)), max(4, int(m.shape[1] * k))
        col, m = resize(col, fw, fh, Image.BILINEAR), resize(m, fw, fh, Image.BILINEAR) > 0.5
        if rng.random() < 0.5:
            col, m = col[:, ::-1], m[:, ::-1]
        if rng.random() < 0.75:   # tear the piece in two along a ragged line, so no shape comes back twice
            t = rng.uniform(0, 2 * np.pi)
            yy, xx = np.mgrid[-1:1:fh * 1j, -1:1:fw * 1j]
            m = m & (np.cos(t) * xx + np.sin(t) * yy + (noise(rng, 6, 6, fw, fh) - 0.5) * 1.1 < rng.uniform(-0.1, 0.5))
        x = int(rng.uniform(-0.3 * fw, W * S - 0.7 * fw))
        up = 1.5 * rng.random() ** 1.7                       # metres above the floor: most of the peeling is low
        y = H * S - int(up * PPM * S) - fh // 2
        # Whole stretches of the wall held better than others (a stove, a wardrobe, a leaking pipe).
        luck = 0.5 + 0.5 * np.sin(x / (W * S) * 11.0 + 0.8) * np.cos(x / (W * S) * 4.1)
        if y < half + 3 * S or luck < rng.random() * (0.35 + up) or placed > 95:
            continue
        ys, xs = np.nonzero(m)
        ok = (ys + y < H * S) & (xs + x >= 0) & (xs + x < W * S)
        ys, xs = ys[ok], xs[ok]
        if len(ys) < 50:
            continue
        if up > 0.25 and covered[ys + y, xs + x].mean() > 0.1:
            continue
        # shadow of the curled edge below-right, a light torn edge above
        for dy, dx, f in ((S, S // 2, 0.55), (-S // 2, 0, 1.28)):
            yy, xx = np.clip(ys + y + dy, 0, H * S - 1), np.clip(xs + x + dx, 0, W * S - 1)
            free = ~covered[yy, xx]
            big[yy[free], xx[free]] = paint[yy[free] // S, xx[free] // S] * f
        c = col[ys, xs]
        big[ys + y, xs + x] = pal["WHITEWASH_LIGHT"] * 0.97 + (c - np.median(c, 0)) * 1.25
        covered[ys + y, xs + x] = True
        placed += 1
    low = sharpen(resize(big, W, H), 0.35)
    print("   flakes on the wall: %d, bare plaster %.0f%%" % (placed, 200 * covered.mean()))

    up = 3.0 - (np.arange(H)[:, None] + 0.5) / PPM
    x = np.arange(W)
    edge = np.round(64 + 0.8 * np.sin(x / 31.0) + 0.7 * (noise(rng, 14, 200)[0] - 0.5) * 2).astype(int)  # painted by hand
    rows = np.arange(H)[:, None]
    a = np.where((rows >= edge)[..., None], low, top)
    worn = noise(rng, 7, 5)
    line = ((rows >= edge - 1) & (rows <= edge)) & (worn > 0.27)
    a = mix(a, pal["LAMPERIA_LINE"], line * 0.85)
    # dust and soot washed off the whitewash: it sits under the painted edge and runs down the oil paint in thin drips
    r2 = np.random.default_rng(6481)
    shelf = np.round(1 + 3.5 * ss(0.35, 0.8, noise(r2, 12, 200)[0]) * r2.random(W))
    drip = ((rows > edge) & (rows <= edge + shelf)) * 0.6
    for _ in range(34):
        at, long, wide = r2.uniform(0, W), 5 + 42 * r2.random() ** 1.6, 1 + (r2.random() < 0.25)
        for k in range(int(long)):
            at += (r2.random() < 0.09) * r2.choice([-1, 1])                  # a drip wanders on uneven plaster
            c = int(at) % W
            fade = 0.95 * (1 - k / long) ** 0.7
            if r2.random() < 0.9:
                drip[edge[c] + 1 + k, c:c + (wide if k < long * 0.4 else 1)] = fade
    a = mix(a, pal["CONCRETE_DARK"], drip * 0.8)
    # greasy band where hands and shoulders rub, soot under the ceiling, dirt splashed up from the floor
    n = 0.6 * grime + 0.4 * noise(rng, 9, 5)
    hands = ss(0.5, 0.75, n) * np.exp(-((up - 1.15) / 0.22) ** 2)
    a = mix(a, pal["CINDER"], hands * 0.5)
    soot = ss(0.45, 1.05, (up - 2.1) / 0.9 + (n - 0.5) * 1.3 + (noise(rng, 3, 50) - 0.5) * 0.7)
    a = mix(a, pal["CINDER"], soot * 0.6)
    dirt = ss(0.3, 1.0, (0.42 - up) / 0.42 + (n - 0.42) * 1.5)
    return mix(a, pal["MUD"], dirt * 0.72)


# ---------------------------------------------------------------- concrete panels

def concrete(root, pal, grime):
    rng = np.random.default_rng(6480)
    one = flatten(load(root, "cc0/concrete_wall_007/concrete_wall_007.jpg"), 160, 0.6)
    two = flatten(load(root, "cc0/concrete_wall_006/concrete_wall_006.jpg"), 260, 0.8)
    # Two different photos: real neighbouring panels came from different batches and never match.
    a = np.hstack([grade(sharpen(resize(one, 128, H), 1.0), pal["CONCRETE"] * 0.93, 2.1, 1.5),
                   grade(sharpen(resize(two, 128, H), 0.8), pal["FENCE_GREY"] * 1.02, 1.5, 0.8)])
    up = 3.0 - (np.arange(H)[:, None] + 0.5) / PPM
    x, rows = np.arange(W)[None], np.arange(H)[:, None]
    n = 0.55 * grime + 0.45 * noise(rng, 24, 12)
    streak = noise(rng, 2.5, 60)
    soot = ss(0.4, 1.05, (up - 1.9) / 1.1 + (n - 0.5) * 1.2 + (streak - 0.5) * 1.0)
    a = mix(a, pal["ASPHALT"], soot * 0.62)
    damp = ss(0.3, 0.95, (0.6 - up) / 0.6 + (n - 0.45) * 1.4)
    a = mix(a, pal["TAR"], damp * 0.55)
    # joints: a crooked cement smear, a dark gap that opens and closes, damp around it
    for jx in (0, 128, 256):
        wob = np.round((noise(rng, 200, 30)[:, :1] - 0.5) * 2.6)
        d = np.abs(x + 0.5 - jx - wob)
        smear = noise(rng, 200, 5)[:, :1] * 3.5 + 0.8
        a = mix(a, pal["CONCRETE_DARK"], np.clip(1 - (d - smear) / 5, 0, 1) * 0.4)
        a = mix(a, pal["CONCRETE_LIGHT"], (d < smear) * (0.5 - 0.35 * soot))
        a = mix(a, pal["TAR"], (d < 0.6 + (noise(rng, 200, 3)[:, :1] > 0.62)) * (0.88 * (noise(rng, 200, 7)[:, :1] > 0.08)))
    a = mix(a, pal["TAR"], (rows < 1 + (noise(rng, 6, 200)[:1] > 0.6)) * 0.8)
    # sawn-off lifting loops and the rust that has run down from them
    for lx, ly, run in ((23, 7, 30), (101, 8, 13), (155, 6, 20), (229, 8, 44)):
        for k in range(run):
            wide = 1 + (k < run * 0.35) + (k < 5)
            for q in range(wide):
                y, xx = ly + 2 + k, lx + q - (k % 11 == 7)
                t = 0.75 * (1 - k / run) ** 0.7 * (0.55 + 0.45 * rng.random())
                a[y, xx] = a[y, xx] * (1 - t) + pal["RUST_BRIGHT" if k < run * 0.4 and q == 0 else "RUST"] * t
        a[ly:ly + 2, lx - 1:lx + 3] = pal["TAR"]
        a[ly + 1, lx:lx + 2] = pal["RUST"]
    return a


def main():
    root, prev = sys.argv[1], sys.argv[2] if len(sys.argv) > 2 else ""
    pal = read_palette()
    # Shape of the dirt: real mould on a real wall, so the soot edges are not computer noise.
    mould = 1 - lum(load(root, "cc0/concrete_wall_003/concrete_wall_003.jpg"))
    mould = resize(np.hstack([mould, mould[::-1, ::-1]]), W, H)
    mould = np.clip((mould - np.percentile(mould, 5)) / np.ptp(np.percentile(mould, [5, 95])), 0, 1)

    cc0 = load(root, "cc0/red_bricks_04/red_bricks_04.jpg")
    cc0, n1 = straight_bricks(cc0, cc0[..., 0] - cc0[..., 2], 21, 27, 4 * S / 24.4, 8)
    own = load(root, "own/osiedle-07-lacznik-luksfery.jpg")[262:800, 318:456]
    own = flatten(own, 60, 0.3)
    own = np.clip(own + (own - blur(own, 2)) * 0.5, 0, 1)    # bring out the thin upright joints before they are shrunk away
    own, n2 = straight_bricks(own, lum(own), 7, 10, 4 * S / 8.3 * 0.94, 3)
    # The one hole in that wall must stay one hole: the other strips get it bricked up with courses from lower down.
    c, mended = 4 * S, own.copy()
    mended[40 * c:48 * c] = own[50 * c:58 * c]
    own_strips = [strips_of(b, [l])[0] for b, l in ((own, (0, False)), (own, (n2 - 32, True)), (mended, (15, True)),
                                                    (mended, (n2 - 34, False)), (own, (4, True)))]
    print("brick courses found: cc0 %d, own %d" % (n1, n2))
    only = sys.argv[3] if len(sys.argv) > 3 else ""
    walls = {
        "brick_cc0": brick_wall(strips_of(cc0, [(1, False), (n1 - 33, True)]), pal["MORTAR_DARK"], 0.3, pal, mould, 11,
                                pal["BRICK_DARK"] * 1.02, 1.3, 0.75),
        "brick_own": brick_wall(own_strips, pal["MORTAR_DARK"], 0.25, pal, mould[:, ::-1], 12, pal["BRICK_DARK"] * 1.08, 1.3, 0.95),
        "lamperia_own": lamperia(root, pal, mould[:, ::-1]),
        "panel_cc0": concrete(root, pal, mould),
    }
    os.makedirs(OUT, exist_ok=True)
    allowed = {tuple((v * 255 + 0.5).astype(int)) for v in pal.values()}
    for name, a in walls.items():
        if only and name != only:
            continue
        px, used = palette_cut(a, pal, AVOID[name])
        path = os.path.join(OUT, name + ".png")
        Image.fromarray(px).save(path)
        # count again from the saved file: this is the number the PR quotes
        got = {tuple(c) for c in np.asarray(Image.open(path)).reshape(-1, 3).tolist()}
        print("%-13s %dx%d  colours %d  outside the palette %d  | %s" % (name, W, H, len(got), len(got - allowed), " ".join(used)))
        assert len(got) <= MAX_COLOURS and got <= allowed
        if prev:
            both = np.vstack([np.asarray(img(a)), np.zeros((4, W, 3), np.uint8), px])
            Image.fromarray(both).resize((W * 4, len(both) * 4), Image.NEAREST).save(os.path.join(prev, name + "_before_after.png"))


if __name__ == "__main__":
    main()
