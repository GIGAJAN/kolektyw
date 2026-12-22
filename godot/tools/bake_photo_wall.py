#!/usr/bin/env python3
"""Bakes the pictures of the photo brick wall recipe (#660): ONE set for any wall, laid on by shaders/wall_photo.gdshader.

  python godot/tools/bake_photo_wall.py <photo folder> [<preview folder>]     (needs Pillow + numpy)

<photo folder>: a copy of the private repo kolektyw-moodboard (ZNTK/, osiedle/). NEVER put the raw photos into this public
repo. Only our own photos, no internet pictures:
  brick  osiedle-07  real bricks cut out one by one (bake_photo_station.py) and laid again
  dirt   zntk-08     mould and damp of a real wall = the big stain shapes and the streaks
  grain  zntk-13     speckle of a dirty workshop floor = the ragged edges of the stains
wall_brick_<state>.png, 512 x 504 px = 8 x 7.9 m at 64 px/m, the SAME bricks in eight states of wear, so the shader can change the
state from pixel to pixel and every pixel stays a palette colour. It repeats left-right; the shader shuffles strips of 6 courses.
Upright joints stand on even pixels: then they stay one whole pixel in the half-size picture used from about 5 m on.
wall_masks.png = numbers, not colours: R stains, G streaks, B grain, each spread evenly over 0..1 (value 0.8 = the top fifth).
"""
import os, sys
import numpy as np
from PIL import Image
import bake_photo_tex as B
import bake_photo_station as P
from bake_photo_tex import load, resize, blur, lum, flatten, ss, mix

W, COURSES = 512, 72
COURSE, JOINT, FACE = P.COURSE, P.JOINT, P.FACE
H = COURSES * COURSE
SEED = 6600
STATES = ["clean", "soot1", "soot2", "soot3", "damp1", "damp2", "wash1", "wash2"]


# No palette colour much lighter than the brick itself: in the dark, single pale pixels between dark ones sparkle like noise from 8 m
# on. The dull look comes from greys and browns that are as bright as the red next to them.
COLOURS = [n for n in P.BRICK_COLOURS if n not in ("WHITEWASH_DARK", "SILICATE", "BIRCH_MARK", "TAR", "FELT_BLACK", "NEAR_BLACK")] \
    + ["OXIDE_RED", "BRICK", "BRICK_RED", "MORTAR_GREY", "GUARD_SKIN_DRIED", "GUARD_SKIN_DRIED_SHADE"]  # the last two: the palette's only dull brown-reds


def tnoise(rng, nx, ny):
    """Soft noise with nx x ny lumps that goes on over the edges of the picture."""
    g = np.pad(rng.random((ny, nx)), 3, mode="wrap")
    sx, sy = W // nx, H // ny
    a = resize(g, (nx + 6) * sx, (ny + 6) * sy, Image.BICUBIC)[3 * sy:-3 * sy, 3 * sx:-3 * sx]
    return resize(a, W, H, Image.BILINEAR)


def even(b):
    """A brick with an even width."""
    return b if b.shape[1] % 2 == 0 else resize(b, b.shape[1] + 1, FACE, Image.BILINEAR)


def lay(rng, rows):
    """Bricks in runs as they stood in the photo, courses closed left-right, no upright joint above another."""
    rows = [[even(b) for b in r] for r in rows]
    every = [b for r in rows for b in r]
    out, joint = np.zeros((H, W, 3)), np.zeros((H, W))
    below, first = set(), None
    for c in range(COURSES):
        y = H - (c + 1) * COURSE
        for _ in range(60):
            start, x, course = int(rng.integers(0, 16)) * 2, 0, []
            while W - x > 42:
                r = rows[rng.integers(len(rows))]
                k = int(rng.integers(0, len(r)))
                for b in r[k:k + int(rng.integers(1, 4))]:
                    if W - x - b.shape[1] - JOINT >= 14:
                        course.append(b)
                        x += b.shape[1] + JOINT
            while W - x > 0:                                               # one or two bricks that close the ring
                left = W - x if W - x <= 26 else (W - x) // 4 * 2
                b = min((every[i] for i in rng.integers(0, len(every), 60)), key=lambda q: abs(q.shape[1] + JOINT - left))
                course.append(resize(b, left - JOINT, FACE, Image.BILINEAR))
                x += left
            ends = (np.cumsum([b.shape[1] + JOINT for b in course]) - JOINT + start) % W
            near = below | (first if c == COURSES - 1 else set())
            bad = sum(any((e + o) % W in near for o in range(-3, 4)) for e in ends)
            if bad <= 2:
                break
        x = start
        for b in course:
            cols = (np.arange(b.shape[1]) + x) % W
            out[y + JOINT:y + COURSE, cols] = b
            joint[y:y + COURSE, (np.arange(JOINT) + x + b.shape[1]) % W] = 1
            x += b.shape[1] + JOINT
        joint[y:y + JOINT] = 1
        below = set(int(e) for e in ends)
        first = first or below
    return out, joint


def states(rng, a, joint, pal):
    m = a.reshape(-1, 3)[joint.reshape(-1) < 1].mean(0)
    # dull brown-red, about as bright as the old depot brick: darker faces sink into the black of the night together with the joints
    base = 0.58 * pal["BRICK_RED"] + 0.42 * pal["WHITEWASH_DARK"]
    d = a - m
    g = np.clip(lum(d)[..., None], -0.08, 0.05)                          # no single white bricks
    a = base + g * 1.0 + (d - g) * 0.45
    fine, spots = tnoise(rng, 128, 126), tnoise(rng, 64, 63)      # small lumps only: big ones are the shader's job and would repeat
    t = spots * 0.6 + fine * 0.4
    mortar = np.where((t > 0.86)[..., None], pal["RUST"], np.where((t < 0.42)[..., None], pal["CINDER"], pal["MORTAR_DARK"]))
    keep = np.where(tnoise(rng, 102, 126) > 0.85, 0.5, 0.95)
    a = np.where(joint[..., None] > 0, a * (1 - keep[..., None]) + mortar * keep[..., None], a)
    for _ in range(26):                                                   # spalled bricks: a dark hollow with a lit lower lip
        x, c, n = int(rng.integers(0, W)), int(rng.integers(0, COURSES)), int(rng.integers(6, 14))
        y, cols = c * COURSE + JOINT, (np.arange(n) + x) % W
        a[y:y + FACE - 1, cols] = a[y:y + FACE - 1, cols] * 0.45 + pal["SOOT"] * 0.2
        a[y + FACE - 1, cols] *= 1.25
    up = joint * 0.12 + (spots - 0.5) * 0.25 + (fine - 0.5) * 0.25        # dirt does not lie evenly even at one level
    out = [a]
    for k in (0.14, 0.28, 0.42):
        out.append(mix(a, pal["SOOT"] * 0.6 + pal["MUD"] * 0.4, np.clip(k + up * 0.4, 0, 0.9)))
    for k in (0.22, 0.42):
        s = mix(a * (1 - 0.3 * k), pal["MUD"], np.clip(k + up * 0.6, 0, 0.9))
        out.append(mix(s, pal["MOSS"] * 0.6, joint * (spots > 0.55) * k * 0.8))
    for k in (0.30, 0.55):                                                # rain has washed lime out of the joints over the faces
        s = mix(a, pal["CONCRETE_DARK"], joint * k)
        out.append(mix(s, pal["MORTAR_GREY"], np.clip((k + (fine - 0.5) * 0.25 + (spots - 0.5) * 0.12) * (1 - 0.6 * joint), 0, 0.7)))
    return out


def seamless(a, n, axes):
    """n x n px; `axes` closed by fading the overhanging end over the start."""
    o = n // 4
    a = resize(a, n + (o if 1 in axes else 0), n + (o if 0 in axes else 0), Image.BICUBIC)
    for ax in axes:
        a = np.moveaxis(a, ax, 0)
        t = ss(0, 1, (np.arange(o) + 0.5) / o)[:, None]
        a = np.vstack([a[:o] * t + a[n:n + o] * (1 - t), a[o:n]])
        a = np.moveaxis(a, 0, ax)
    return a


def evenly(a):
    r = np.empty(a.size)
    r[np.argsort(a.reshape(-1), kind="stable")] = np.linspace(0, 1, a.size)
    return r.reshape(a.shape)


def masks(root):
    photo = 1 - lum(load(root, "own/zntk-08-czerwony-piasek-pokoj.jpg")[:365])
    room, other = photo[:, 925:1490], photo[:, 300:690]                   # the bare wall on both sides of the pillar and the pipe
    soft = lambda q: evenly(seamless(blur(q, 2) - 0.8 * blur(q, 70), 512, (0, 1)))
    stains = 0.6 * soft(room) + 0.4 * np.roll(soft(other[::-1]), 200, 1)
    lines = blur(room, 1) - blur(room, 14)
    runs = seamless(np.repeat(resize(lines, 565, 24), 8, 0), 512, (0, 1))
    k = 40                                                                # smear downwards: water runs
    runs = sum(np.roll(runs, i, 0) * (1 - i / k) for i in range(k))
    floor = lum(flatten(load(root, "own/zntk-13-gruz-na-podlodze.jpg")[1120:1430, 240:680], 20, 0.0))
    grain = seamless(floor[:300, :300], 512, (0, 1))
    grain = grain - blur(grain, 6)
    grain = grain / (blur(np.abs(grain), 12) + 0.004) + 0.8 * np.random.default_rng(SEED).normal(size=grain.shape)
    return np.dstack([evenly(stains), evenly(runs), evenly(grain)])


def main():
    root, prev = sys.argv[1], sys.argv[2] if len(sys.argv) > 2 else ""
    pal = B.read_palette()
    rng = np.random.default_rng(SEED)
    a, joint = lay(rng, P.photo_bricks(root))
    done = [P.cut(s, pal, COLOURS) for s in states(rng, a, joint, pal)]
    px = np.vstack([d[0] for d in done])
    print("  colours:", " ".join(sorted({n for d in done for n in d[1]})))
    allowed = {tuple((v * 255 + 0.5).astype(int)) for v in pal.values()}
    for i, s in enumerate(STATES):
        path = os.path.join(B.OUT, "wall_brick_%s.png" % s)
        Image.fromarray(px[i * H:(i + 1) * H]).save(path)
        got = {tuple(c) for c in np.asarray(Image.open(path)).reshape(-1, 3).tolist()}
        print("wall_brick_%-6s %dx%d  colours %d  outside the palette %d" % (s, W, H, len(got), len(got - allowed)))
        light = lum(np.asarray(Image.open(path), float))
        print("                   mean brightness: joints %.0f, brick faces %.0f" % (light[joint > 0].mean(), light[joint < 1].mean()))
        assert len(got) <= B.MAX_COLOURS and got <= allowed and light[joint > 0].mean() < light[joint < 1].mean()
    m = (masks(root) * 255 + 0.5).astype(np.uint8)
    Image.fromarray(m).save(os.path.join(B.OUT, "wall_masks.png"))
    if prev:
        sheet = np.hstack([px[i * H:i * H + 252, :240] for i in range(8)])
        Image.fromarray(sheet).resize((sheet.shape[1], sheet.shape[0]), 0).save(os.path.join(prev, "wall_states.png"))
        Image.fromarray(np.hstack([m[..., i] for i in range(3)])).save(os.path.join(prev, "wall_masks.png"))


if __name__ == "__main__":
    main()
