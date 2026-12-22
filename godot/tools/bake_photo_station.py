#!/usr/bin/env python3
"""Bakes the depot station's brick walls and platform from OUR OWN photos (#648).

  python godot/tools/bake_photo_station.py <photo folder> [<preview folder>]     (needs Pillow + numpy)

<photo folder>: a copy of the private repo kolektyw-moodboard (ZNTK/, osiedle/). NEVER put the raw photos into this public
repo. No internet pictures are used here.
  brick    osiedle-07  real bricks cut out one by one and laid again, so every joint sits on a whole pixel
  dirt     zntk-08     the mould and damp of that wall give the soot and damp their shape
  platform zntk-08, zntk-09  cracked, damp-stained render: one different piece per slab; zntk-13: speckle of a dirty floor
  window   zntk-24     cracked, dirty panes of a hall window (only the glass, no person in the crop)
Each surface is ONE picture of the whole object, only cut into files of at most 512 px. Coordinates are the depot's metres:
  station_gable    x=12.25, z -13..-5, y 0..6.5      64 px/m, left edge = z -5 (seen from outside)
  station_front_*  z=-5, x -12.25..12.25, y 0..4.25  64 px/m, 4 files side by side
  platform_*       x -35..17.5 along, 5 files, 48 px/m; rows 0..160 = top (z -5..-1.65), below = track side (y 0.76..0)
  platform_steps   the end wall and the two steps of the OLD depot's platform, see STEPS
Depot 6 (same station, longer platform):
  station_back_*   z=-13, left edge = x 12.25, y 0..4.25   4 files      station_gable_w  x=-12.25, left edge = z -13
  station_wing_*   the wing unrolled: x=4.5 (z -13..-18), z=-18 (x 4.5..-4.5), x=-4.5 (z -18..-13), y 0..3.4   4 files
  platform_east_*  x 17.5..33.5, 2 files; rows 0..263 = top (z -7.15..-1.65), then 37 rows track side, 37 rows back side
  platform_east_ends  east end (264 px, left = z -1.65), then the return at x=17.5 (103 px, left = z -7.15)
  station_window   the lit window x 5.3..8.8, y 1.35..2.95; scripts/station_photo.gd also throws its shadow with it
Shown by shaders/station_photo.gdshader (scripts/station_photo.gd).
"""
import os, sys
import numpy as np
from PIL import Image
import bake_photo_tex as B
from bake_photo_tex import load, img, resize, blur, lum, flatten, grade, ss, sharpen, mix, oklab

# A course = 7 px = 109 mm (Soviet thick brick, 88 mm + mortar) with 2 px joints. With thin bricks and 1 px joints the
# upright joints fell between the pixels of a 320 line picture at 5 m and the wall read as noise.
PPM, COURSE, JOINT = 64, 7, 2
FACE = COURSE - JOINT
PP = 48                        # platform
SEED = 6482
# The colours of the look accepted on 2026-12-21, fixed: otherwise a new colour in palette.gd would change every picture.
BRICK_COLOURS = ("ASPHALT BIRCH_MARK BRICK_DARK BRICK_SOOT CINDER CONCRETE_DARK FELT_BLACK FELT_GREY FENCE_GREY FLOORBOARDS "
    "MORTAR_DARK MUD NEAR_BLACK PANEL_DARK ROBINIA_BARK RUST SILICATE SILICATE_DARK SOOT TAR VARNISH WHITEWASH_DARK"
    " WOOD WOOD_DARK").split()
CONCRETE_COLOURS = ("ASPHALT CINDER CONCRETE CONCRETE_DARK CONCRETE_LIGHT ETERNIT ETERNIT_DARK ETERNIT_LIGHT FELT_BLACK FELT_GREY "
    "FENCE_GREY LOCUST_POD MORTAR_DARK MORTAR_GREY MOSS NEAR_BLACK OIL_GREEN_DARK PANEL_DARK ROBINIA_BARK SILICATE "
    "SILICATE_DARK SOOT TAR WOOD_DARK").split()


def noise(rng, cx, cy, w, h):
    return B.noise(rng, cx, cy, w, h)


def cut(a, pal, names):
    """Like bake_photo_tex.palette_cut, in chunks (these pictures are big). names = the colours to use."""
    h, w = a.shape[:2]
    cols = np.array([pal[n] for n in names])
    bay = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) / 15 - 0.5
    lab = oklab(np.clip(a, 0, 1))
    lab[..., 0] += np.tile(bay, (h // 4 + 1, w // 4 + 1))[:h, :w] * 2 * B.DITHER
    flat, pl = lab.reshape(-1, 3), oklab(cols)
    dist = lambda p, q: ((p[:, None] - q[None]) ** 2 * np.array([1, 2.5, 2.5])).sum(2)
    d = dist(flat[::7], pl)
    best, chosen = np.full(len(d), 9.0), []
    for _ in range(min(B.MAX_COLOURS, len(names))):
        i = int(np.argmin(np.minimum(d, best[:, None]).sum(0)))
        chosen.append(i)
        best = np.minimum(best, d[:, i])
    pick = np.concatenate([np.array(chosen)[np.argmin(dist(flat[i:i + 50000], pl[chosen]), 1)] for i in range(0, len(flat), 50000)])
    return (cols[pick].reshape(h, w, 3) * 255 + 0.5).astype(np.uint8), [names[i] for i in np.unique(pick)]


# ---------------------------------------------------------------- bricks

def photo_bricks(root, box=(285, 770, 316, 452), brick=27):
    """Straighten the courses of the photo wall, find the upright joints, return rows of single bricks (FACE px high).
    box = rows and columns of the photo (the default: above the painted sign, left of the pipe), brick = photo px of one with its joint."""
    a = load(root, "own/osiedle-07-lacznik-luksfery.jpg")[box[0]:box[1], box[2]:box[3]]
    lo, hi, end = round(11 * brick / 27), round(30 * brick / 27), round(14 * brick / 27)
    a = flatten(a, 40, 0.25)
    g = lum(a)
    h, w = g.shape
    ref = B.courses(g[:, w // 3:2 * w // 3].mean(1), 7, 10)
    # the courses lean a little in the photo: follow every mortar line in the left, middle and right part
    part = [g[:, i * w // 3:(i + 1) * w // 3].mean(1) for i in range(3)]
    at = np.array([[y + int(np.argmin([s[min(max(y + o, 0), h - 1)] + abs(o) * 0.002 for o in range(-3, 4)])) - 3 for y in ref] for s in part], float)
    mid = (np.arange(3) + 0.5) * w / 3
    lines = np.array([np.interp(np.arange(w), mid, at[:, k]) for k in range(len(ref))])
    rows, step = [], 20.0 / brick                                         # one brick = 20 px with its joint
    for y0, y1 in zip(lines[:-1], lines[1:]):
        v = np.linspace(0.16, 0.92, 7)[:, None]
        yy = np.clip((y0 * (1 - v) + y1 * v + 0.5).astype(int), 0, h - 1)
        band = a[yy, np.arange(w)[None]]
        gb = band @ np.array([0.299, 0.587, 0.114])
        # an upright joint: a thin column that is off (paler or darker) from both sides over the whole brick height
        near = (np.roll(gb, 2, 1) + np.roll(gb, -2, 1)) / 2
        off = np.abs((gb - near).mean(0)) - 0.5 * (gb - near).std(0)
        off = off / (off.std() + 1e-6)
        n = off.size
        score, prev = np.full(n, -1e9), np.full(n, -1)
        score[:end] = off[:end]
        for x in range(lo, n):
            for s in range(lo, min(x, hi) + 1):
                want = min(abs(s - brick / 2), abs(s - brick))                    # a header or a stretcher
                c = score[x - s] + off[x] - 0.12 * want
                if c > score[x]:
                    score[x], prev[x] = c, x - s
        x, js = n - end + int(np.argmax(score[-end:])), []
        while x >= 0:
            js.append(x)
            x = prev[x]
        js = js[::-1]
        row = []
        for x0, x1 in zip(js[:-1], js[1:]):
            face = band[:, x0 + 1:x1]
            if face.shape[1] < 8:
                continue
            row.append(resize(face, max(7, int(round((x1 - x0) * step)) - JOINT), FACE, Image.BOX))
        if len(row) > 2:
            rows.append(row)
    print("   courses %d, bricks cut out %d, lengths %s px" % (len(rows), sum(map(len, rows)),
          sorted({b.shape[1] for r in rows for b in r})))
    return rows


def lay(rng, rows, w, h):
    """Lay the wall again from those bricks, in runs as they stood in the photo; no upright joint above another."""
    out, joint = np.zeros((h, w, 3)), np.zeros((h, w))
    n = h // COURSE + 1
    below = set()
    for c in range(n):
        y = h - (c + 1) * COURSE                                          # courses start at the ground
        x, here = -int(rng.integers(0, 14)), set()
        while x < w:
            for _ in range(14):
                r = rows[rng.integers(len(rows))]
                k = int(rng.integers(0, len(r)))
                run = r[k:k + int(rng.integers(1, 4))]
                if rng.random() < 0.5:
                    run = [b[:, ::-1] for b in run[::-1]]
                ends = np.cumsum([b.shape[1] + JOINT for b in run]) + x - JOINT
                if not any(e + o in below for e in ends for o in range(-3, 4)):
                    break
            for b in run:
                x1 = x + b.shape[1]
                for yy in range(FACE):
                    if 0 <= y + JOINT + yy < h:
                        l, rr = max(x, 0), min(x1, w)
                        if rr > l:
                            out[y + JOINT + yy, l:rr] = b[yy, l - x:rr - x]
                if x1 + JOINT > 0:
                    joint[max(y, 0):max(y + COURSE, 0), max(x1, 0):x1 + JOINT] = 1
                    here.add(x1)
                x = x1 + JOINT
        joint[max(y, 0):max(y + JOINT, 0)] = 1
        below = here
    return out, joint


def grime_map(root, w, h, flip):
    """Damp and mould of a real wall, stretched once over the whole object."""
    m = 1 - lum(load(root, "own/zntk-08-czerwony-piasek-pokoj.jpg")[:372])
    m = resize(m[:, ::-1] if flip else m, w, h, Image.BICUBIC)
    m = m - 0.6 * blur(m, h // 3)
    lo, hi = np.percentile(m, [4, 96])
    return np.clip((m - lo) / (hi - lo), 0, 1)


def wall(root, rows, pal, w, h, roof, floor, sills, seed, flip, corners):
    """roof(x) = height of the eaves, floor = where the damp starts, sills = [(from, to)] window sills at 1.24 m (metres)."""
    rng = np.random.default_rng(seed)
    a, joint = lay(rng, rows, w, h)
    m = (a.reshape(-1, 3)[joint.reshape(-1) < 1]).mean(0)
    # Dull brown-red. The orange lamp takes the green and blue out, so the brick needs some grey or it glows red.
    base = (0.52 * pal["BRICK_DARK"] + 0.30 * pal["VARNISH"] + 0.18 * pal["CONCRETE_DARK"]) * 1.08
    d = a - m
    g = np.minimum(lum(d)[..., None], 0.12)                              # no single white bricks
    a = base + g * 0.95 + (d - g) * 0.4
    # every brick was burnt a bit differently in stretches of the wall, not evenly
    a *= (0.86 + 0.28 * noise(rng, 90, 60, w, h))[..., None]
    x = (np.arange(w)[None] + 0.5) / PPM
    up = (h - np.arange(h)[:, None] - 0.5) / PPM
    # mortar: sooty in most places, some washed pale, some fallen out
    t = noise(rng, 40, 25, w, h) * 0.7 + noise(rng, 3, 3, w, h) * 0.3
    mortar = np.where((t > 0.70)[..., None], pal["CONCRETE_DARK"], np.where((t < 0.55)[..., None], pal["TAR"] * 0.8, pal["SOOT"]))
    keep = np.where(noise(rng, 5, 4, w, h) > 0.82, 0.5, 0.95)
    a = np.where(joint[..., None] > 0, a * (1 - keep[..., None]) + mortar * keep[..., None], a)
    # spalled bricks: the face has fallen off, a dark hollow with a lit lower lip
    for _ in range(int(w * h / 9000)):
        bx, c = int(rng.integers(0, w - 16)), int(rng.integers(1, h // COURSE - 1))
        if noise_pick(rng, bx / w):
            y = h - (c + 1) * COURSE + JOINT
            L = int(rng.integers(6, 15))
            a[y:y + FACE - 1, bx:bx + L] = a[y:y + FACE - 1, bx:bx + L] * 0.45 + pal["SOOT"] * 0.2
            a[y + FACE - 1, bx:bx + L] *= 1.25
    grime = 0.6 * grime_map(root, w, h, flip) + 0.4 * noise(rng, 70, 40, w, h)
    runs = noise(rng, 4, 110, w, h)
    below = roof(x) - up
    soot = ss(0.30, 1.0, (1.2 - below) / 1.2 + (grime - 0.48) * 1.3 + (runs - 0.5) * 0.5)
    a = mix(a, pal["MUD"], soot * 0.74)
    damp = ss(0.30, 0.95, (0.95 - (up - floor)) / 0.95 + (grime - 0.5) * 1.6)
    a = mix(a * (1 - 0.2 * damp[..., None]), pal["MUD"], damp * 0.6)
    salt = ss(0.60, 0.82, noise(rng, 38, 9, w, h) * 0.6 + noise(rng, 5, 4, w, h) * 0.4) * np.exp(-((up - floor - 1.1) / 0.35) ** 2)
    a = mix(a, pal["WHITEWASH_DARK"] * 0.85, salt * 0.5)
    for s0, s1 in sills:                                                  # dirty water off both ends of a sill
        for e in (s0 + 0.06, s1 - 0.06):
            s = np.exp(-((x - e - (runs - 0.5) * 0.15) / 0.07) ** 2) * (up < 1.22) * ss(-0.2, 1.2, up - floor + 0.6)
            a = mix(a, pal["SOOT"], s * 0.7)
    for cx, wide in corners:                                              # a broken gutter has soaked the wall here for years
        s = np.exp(-((x - cx) / wide) ** 2) * (0.35 + 0.65 * runs)
        a = mix(a, pal["SOOT"], np.clip(s, 0, 1) * 0.65)
    return a


def noise_pick(rng, u):
    return rng.random() < 0.35 + 0.5 * np.sin(u * 9.0 + 1.0) ** 2


# ---------------------------------------------------------------- platform

def slab(rng, sources, w, h):
    """One slab w x h px: its own window of one of the photo walls, turned, never the same twice."""
    src = sources[int(rng.choice(len(sources), p=[0.55, 0.27, 0.18]))]
    k = min(rng.uniform(2.3, 3.4), (src.shape[0] - 2) / w, (src.shape[1] - 2) / h)
    pw, ph = int(h * k), int(w * k)
    x, y = int(rng.integers(0, src.shape[1] - pw)), int(rng.integers(0, src.shape[0] - ph))
    p = src[y:y + ph, x:x + pw]
    p = p[::-1] if rng.random() < 0.5 else p
    p = p[:, ::-1] if rng.random() < 0.5 else p
    return resize(np.swapaxes(p, 0, 1), w, h)


def concrete_field(root, rng, pal, w, h, joints):
    """joints: x of the gaps between slabs in px."""
    # smooth stretches only: the pillar and the pipe marks of that wall would be recognised from slab to slab
    room = load(root, "own/zntk-08-czerwony-piasek-pokoj.jpg")
    door = load(root, "own/zntk-09-czerwony-piasek-korytarz.jpg")[235:520, 1318:1462]   # clean panel under the scribble
    src = [flatten(room[:365, 925:1490], 60, 0.15), flatten(room[:365, 300:690], 60, 0.15), flatten(np.swapaxes(door, 0, 1), 50, 0.15)]
    floor = load(root, "own/zntk-13-gruz-na-podlodze.jpg")[1120:1430, 240:680]   # speckled patch of the workshop floor
    floor = lum(flatten(floor, 40, 0.0))
    floor = (floor - floor.mean()) / floor.std()
    out = np.zeros((h, w, 3))
    for x0, x1 in zip(joints[:-1], joints[1:]):
        s = slab(rng, src, x1 - x0, h)
        s = grade(sharpen(s, 0.9), pal["CONCRETE"] * rng.uniform(0.70, 0.90), rng.uniform(1.7, 2.5), 1.2)
        fy, fx = int(rng.integers(0, floor.shape[0] - 150)), int(rng.integers(0, floor.shape[1] - 200))
        f = resize(floor[fy:fy + 150, fx:fx + 200][::int(rng.choice([-1, 1]))], x1 - x0, h, Image.BILINEAR)
        out[:, x0:x1] = s * (1 + 0.055 * f)[..., None]
    return out


def platform(root, pal):
    rng = np.random.default_rng(SEED)
    w, top, side = 2520, 161, 37
    joints = [0]
    while joints[-1] < w - 100:
        joints.append(joints[-1] + 72 + int(rng.integers(-2, 3)))          # slabs about 1.5 m
    joints[-1] = w
    a = concrete_field(root, rng, pal, w, top, joints)
    X, Z = np.arange(w)[None], (np.arange(top)[:, None] + 0.5) / PP        # Z: metres from the wall, 3.35 = platform edge
    g = 0.5 * np.vstack([noise(rng, 60, 40, w, top)]) + 0.5 * np.hstack([grime_map(root, 504, top, k % 2) if k != 2 else
                                                                         grime_map(root, 504, top, 0)[::-1] for k in range(5)])
    g = 0.5 * g + 0.5 * noise(rng, 130, 60, w, top)
    a *= (0.80 + 0.36 * noise(rng, 150, 45, w, top))[..., None]
    # mud and leaves rot along the wall, the middle is walked clean, soot and oil at the track edge
    mud = ss(0.3, 0.95, (0.75 - Z) / 0.75 + (g - 0.45) * 1.7)
    a = mix(a, pal["MUD"], mud * 0.68)
    edge = ss(0.35, 1.0, (Z - 2.75) / 0.6 + (g - 0.55) * 1.5)
    a = mix(a, pal["SOOT"], edge * 0.55)
    wet = ss(0.60, 0.68, noise(rng, 70, 34, w, top) * 0.75 + noise(rng, 9, 7, w, top) * 0.25)
    a = mix(a, pal["ASPHALT"], wet * 0.5)
    for _ in range(46):                                                    # spilled oil, tar, spat-out things
        cx, cz, r = rng.uniform(0, w), rng.uniform(0.3, 3.2) * PP, rng.uniform(1.5, 9)
        yy = np.arange(top)[:, None]
        q = np.sqrt((X - cx) ** 2 + ((yy - cz) * 1.4) ** 2) / r + (noise(rng, 4, 4, w, top) - 0.5) * 0.9
        a = mix(a, pal["TAR"], (q < 1) * 0.55)
    wob = np.round((noise(rng, 400, 22, w, top) - 0.5) * 2.4)
    for i, j in enumerate(joints):
        d = X + 0.5 - j - wob
        a = mix(a, pal["CONCRETE_DARK"], np.clip(1 - np.abs(d) / 5, 0, 1) * 0.45)
        full = noise(rng, 400, 9, w, top)
        a = mix(a, pal["TAR"], (np.abs(d) < 0.9) * np.where(full > 0.75, 0.35, 0.92))
        a = np.where(((d > 1) & (d < 2.1) & (full > 0.35))[..., None], a * 1.18, a)     # the far lip catches light
        a = mix(a, pal["MOSS"] * 0.72, ((np.abs(d) < 2.4) & (full > 0.62) & (g > 0.48)) * 0.75)
        if i and i < len(joints) - 1 and rng.random() < 0.6:               # broken corner filled with dirt
            s, zc, r = int(rng.choice([-1, 1])), int(rng.choice([0, top - 1])), rng.uniform(5, 13)
            yy = np.arange(top)[:, None]
            tri = (s * (X - j) > 0) & (s * (X - j) + np.abs(yy - zc) < r + (noise(rng, 3, 3, w, top) - 0.5) * 5)
            a = mix(a, pal["CINDER"] * 0.75, tri * 0.8)
    a = crack(rng, a, pal, joints)
    a = mix(a, pal["CONCRETE_DARK"] * 0.7, ((np.arange(top)[:, None] >= top - 1 - (noise(rng, 7, 300, w, top)[:1] > 0.62)) * 0.8))
    # track side: soot from the wagons, water marks down from the joints
    b = concrete_field(root, rng, pal, w, side, joints)
    down = np.arange(side)[:, None] / side
    gs, runs = noise(rng, 60, 20, w, side), noise(rng, 3, 60, w, side)
    b = mix(b * 0.85, pal["SOOT"], np.clip(0.25 + 0.5 * down + (gs - 0.5) * 0.9 + (runs - 0.5) * 0.7, 0, 0.85))
    for j in joints:
        d = np.abs(X + 0.5 - j)
        b = mix(b, pal["TAR"], np.clip((d < 1) * 0.9 + np.exp(-(d / 4.0) ** 2) * 0.5 * runs, 0, 1))
    b[0] *= 1.2
    return np.vstack([a, b])


def crack(rng, a, pal, joints):
    """A few thin cracks across single slabs, from joint to edge."""
    h, w = a.shape[:2]
    for x0, x1 in zip(joints[:-1], joints[1:]):
        if rng.random() > 0.42:
            continue
        x, y = float(x0 + 1), rng.uniform(20, h - 20)
        dy = rng.uniform(-0.7, 0.7)
        while x < x1 - 1 and 1 < y < h - 2:
            xi, yi = int(x), int(y)
            a[yi, xi] = a[yi, xi] * 0.25 + pal["TAR"] * 0.7
            a[yi + 1, xi] = np.minimum(a[yi + 1, xi] * 1.12, 1)
            if rng.random() < 0.3:
                dy = np.clip(dy + rng.uniform(-0.8, 0.8), -1.6, 1.6)
            if rng.random() < 0.05:
                break
            x, y = x + 1, y + dy
    return a


# faces of the platform's end and steps: name, metres wide (z -5.. or -4.4..-2 -> right) and high / deep
STEPS = [("end", 0, 0, 161, 37), ("riser1", 168, 0, 116, 24), ("riser2", 290, 0, 116, 12), ("sides", 410, 0, 94, 24),
         ("tread1", 0, 42, 116, 58), ("tread2", 122, 42, 116, 58)]


def steps(root, pal):
    rng = np.random.default_rng(SEED + 1)
    out = np.zeros((104, 504, 3)) + pal["CINDER"]
    for name, x, y, w, h in STEPS:
        big = concrete_field(root, rng, pal, w, 116, [0, w])[:h] if h < 116 else None
        g = noise(rng, 22, 14, w, h) * 0.6 + noise(rng, 5, 5, w, h) * 0.4
        v, u = (np.arange(h)[:, None] + 0.5) / h, (np.arange(w)[None] + 0.5) / w
        big = big * (0.78 + 0.4 * noise(rng, 50, 30, w, h))[..., None]
        if name.startswith("tread"):                                       # v 0 = against the riser: dirt there, nosing worn pale
            big = mix(big, pal["MUD"], ss(0.3, 0.9, (0.3 - v) / 0.3 + (g - 0.45) * 1.8) * 0.7)
            walked = np.exp(-((u - 0.45) / 0.28) ** 2)
            big = mix(big, pal["SOOT"], ss(0.35, 0.8, g + 0.25 - 0.5 * walked) * 0.45)
            chips = noise(rng, 6, 200, w, h)[:1]
            big = mix(big, pal["CONCRETE_LIGHT"] * 0.9, (v > 0.94) * (chips > 0.4) * 0.5)
            big = mix(big, pal["TAR"], (v > 0.95) * (chips < 0.33) * 0.7)
        else:
            runs = noise(rng, 3, 60, w, h)
            big = mix(big * 0.85, pal["SOOT"], np.clip(0.2 + 0.55 * v + (g - 0.5) + (runs - 0.5) * 0.6, 0, 0.85))
        out[y:y + h, x:x + w] = big
    return out


def platform_east(root, pal):
    """The 16 m added later at the east end: 5.5 m deep, two rows of slabs, poured apart from the old platform."""
    rng = np.random.default_rng(SEED + 4)
    w, top, side, split = 768, 264, 37, 103
    def cuts():
        j = [0]
        while j[-1] < w - 100:
            j.append(j[-1] + 72 + int(rng.integers(-3, 4)))
        return j[:-1] + [w]
    back, front = cuts(), cuts()
    a = np.vstack([concrete_field(root, rng, pal, w, split, back), concrete_field(root, rng, pal, w, top - split, front)])
    # the black fan-shaped smears of that photo came back on slab after slab: keep only their shadow
    soft = np.dstack([blur(a[..., i], 16) for i in range(3)])
    a = np.maximum(a, soft * 0.80)
    X, Y = np.arange(w)[None], np.arange(top)[:, None]
    g = 0.5 * grime_map(root, w, top, True) + 0.25 * noise(rng, 60, 40, w, top) + 0.25 * noise(rng, 130, 60, w, top)
    a *= (0.80 + 0.36 * noise(rng, 150, 45, w, top))[..., None]
    a = mix(a, pal["MUD"], ss(0.3, 0.95, (1.3 - Y / PP) / 1.3 + (g - 0.45) * 1.7) * 0.68)   # nobody walks at the back
    a = mix(a, pal["SOOT"], ss(0.35, 1.0, (Y / PP - 4.9) / 0.6 + (g - 0.55) * 1.5) * 0.55)
    a = mix(a, pal["ASPHALT"], ss(0.60, 0.68, noise(rng, 70, 34, w, top) * 0.75 + noise(rng, 9, 7, w, top) * 0.25) * 0.5)
    for _ in range(22):
        cx, cz, r = rng.uniform(0, w), rng.uniform(14, top - 8), rng.uniform(1.5, 9)
        q = np.sqrt((X - cx) ** 2 + ((Y - cz) * 1.4) ** 2) / r + (noise(rng, 4, 4, w, top) - 0.5) * 0.9
        a = mix(a, pal["TAR"], (q < 1) * 0.55)
    full, wob = noise(rng, 9, 400, w, top), np.round((noise(rng, 22, 400, w, top) - 0.5) * 2.4)
    lines = [(Y + 0.5 - split - wob, full, 1.0)]
    for js, row in ((back, Y < split), (front, Y >= split)):
        for j in js:
            wob = np.round((noise(rng, 400, 22, w, top) - 0.5) * 2.4)
            lines.append((X + 0.5 - j - wob, noise(rng, 400, 9, w, top), row))
    for d, full, on in lines:
        a = mix(a, pal["CONCRETE_DARK"], np.clip(1 - np.abs(d) / 5, 0, 1) * 0.45 * on)
        a = mix(a, pal["TAR"], (np.abs(d) < 0.9) * np.where(full > 0.75, 0.35, 0.92) * on)
        a = np.where(((d > 1) & (d < 2.1) & (full > 0.35) & (np.asarray(on) > 0))[..., None], a * 1.18, a)
        a = mix(a, pal["MOSS"] * 0.72, ((np.abs(d) < 2.4) & (full > 0.62) & (g > 0.48)) * 0.75 * on)
    a[:split] = crack(rng, a[:split].copy(), pal, back)
    a[split:] = crack(rng, a[split:].copy(), pal, front)
    a = mix(a, pal["CONCRETE_DARK"] * 0.7, (Y >= top - 1 - (noise(rng, 7, 300, w, top)[:1] > 0.62)) * 0.8)
    def face(fw, js):
        b = concrete_field(root, rng, pal, fw, 104, js)[:side]
        down = np.arange(side)[:, None] / side
        runs = noise(rng, 3, 60, fw, side)
        b = mix(b * 0.85, pal["SOOT"], np.clip(0.25 + 0.5 * down + (noise(rng, 60, 20, fw, side) - 0.5) * 0.9 + (runs - 0.5) * 0.7, 0, 0.85))
        for j in js:
            d = np.abs(np.arange(fw)[None] + 0.5 - j)
            b = mix(b, pal["TAR"], np.clip((d < 1) * 0.9 + np.exp(-(d / 4.0) ** 2) * 0.5 * runs, 0, 1))
        b[0] *= 1.2
        return b
    return np.vstack([a, face(w, front), face(w, back)]), np.hstack([face(264, [0, 161, 264]), face(103, [0, 103])])


def window(root, pal):
    """The lit station window, 224 x 102 px: 4 x 2 panes, each its own piece of the cracked glass in the photo."""
    rng = np.random.default_rng(SEED + 7)
    glass = load(root, "own/zntk-24-selfie-okno.jpg")[430:660, 345:680]
    glass = lum(flatten(glass, 60, 0.3))
    glass = np.clip((glass - np.percentile(glass, 2)) / (np.percentile(glass, 92) - np.percentile(glass, 2)), 0, 1)
    w, h, bar = 224, 102, 5
    a = np.zeros((h, w, 3))
    dirt = grime_map(root, w, h, False)
    for r in range(2):
        for c in range(4):
            y0, x0 = r * h // 2, c * w // 4
            s = rng.uniform(0.55, 0.95)
            ch, cw = int(230 * s), int(250 * s)
            y, x = int(rng.integers(0, 230 - ch + 1)), int(rng.integers(0, 335 - cw + 1))
            p = resize(glass[y:y + ch, x:x + cw][::int(rng.choice([-1, 1])), ::int(rng.choice([-1, 1]))], 56, 51)
            whole = (r, c) not in ((0, 1), (1, 2), (1, 0))                     # most panes are only dirty, three are cracked
            p = 0.72 + 0.28 * p if whole else 0.35 + 0.65 * p
            a[y0:y0 + 51, x0:x0 + 56] = (p * rng.uniform(0.82, 1.0))[..., None]
    a[:51, 168:] = resize(load(root, "own/zntk-08-czerwony-piasek-pokoj.jpg")[60:200, 950:1100], 56, 51).mean(2)[..., None] * 0.22   # one pane is boarded up
    up = np.arange(h)[:, None] % 51 / 51.0
    a = a * (1 - 0.55 * ss(0.45, 1.1, up + (dirt - 0.5) * 1.1))[..., None]
    a = a * (0.80 + 0.35 * noise(rng, 60, 40, w, h))[..., None]
    a = a * pal["GLASS_BLOCK"] * 1.45
    X, Y = np.arange(w)[None], np.arange(h)[:, None]
    on = np.zeros((h, w), bool)
    for x in (56, 112, 168):
        on |= np.abs(X + 0.5 - x) < bar / 2 + 0.3
    on |= np.abs(Y + 0.5 - 51) < bar / 2 + 0.3
    on |= (X < 2) | (X >= w - 2) | (Y < 2) | (Y >= h - 2)
    return np.where(on[..., None], pal["NEAR_BLACK"], a), on


def main():
    root, prev = sys.argv[1], sys.argv[2] if len(sys.argv) > 2 else ""
    pal = B.read_palette()
    rows = photo_bricks(root)
    ridge = lambda x: 6.4 - np.abs(x - 4.0) * 0.55
    # gable: x = metres from the platform corner (z -5) towards z -13; its window is z -11.64..-10.16
    gable = wall(root, rows, pal, 512, 416, ridge, 0.55, [(5.16, 6.64)], SEED + 2, False, [(7.75, 0.35)])
    front = wall(root, rows, pal, 1568, 272, lambda x: 4.2 + 0 * x, 0.76,
                 [(4.31, 5.89), (8.31, 9.89), (14.61, 16.19), (17.41, 21.19)], SEED + 3, True, [(12.9, 0.4), (24.3, 0.3)])
    brick = np.zeros((416, 512 + 1568, 3)) + pal["MUD"]
    brick[:, :512], brick[-272:, 512:] = gable, front
    plat = platform(root, pal)
    stp = steps(root, pal)
    conc = np.zeros((198 + 104, 2520, 3)) + pal["CINDER"]
    conc[:198], conc[198:, :504] = plat, stp
    # depot 6: the other walls of the station, the longer platform and the lit window (same colours, so no join shows)
    back = wall(root, rows, pal, 1568, 272, lambda x: 4.2 + 0 * x, 0.38,
                [(1.61, 3.39), (4.11, 5.89), (18.11, 19.79), (20.51, 22.19)], SEED + 5, False, [(0.3, 0.35), (16.9, 0.45)])
    gable_w = wall(root, rows, pal, 512, 416, ridge, 0.38, [(3.46, 5.24)], SEED + 6, True, [(0.3, 0.4)])
    wing = wall(root, rows, pal, 1216, 218, lambda x: 3.4 + 0 * x, 0.38, [], SEED + 8, False, [(0.2, 0.35), (13.9, 0.45)])
    brick2 = np.zeros((416, 512 + 1568 + 1216, 3)) + pal["MUD"]
    brick2[:, :512], brick2[-272:, 512:2080], brick2[-218:, 2080:] = gable_w, back, wing
    east, ends = platform_east(root, pal)
    conc2 = np.zeros((338 + 37, 768, 3)) + pal["CINDER"]
    conc2[:338], conc2[338:, :367] = east, ends
    pane, _ = window(root, pal)
    allowed = {tuple((v * 255 + 0.5).astype(int)) for v in pal.values()}
    files = {}
    for a, names, parts in (
            (brick, BRICK_COLOURS, [("station_gable", 0, 0, 512, 416)] + [("station_front_%d" % i, 512 + 392 * i, 144, 392, 272) for i in range(4)]),
            (conc, CONCRETE_COLOURS, [("platform_%d" % i, 504 * i, 0, 504, 198) for i in range(5)] + [("platform_steps", 0, 198, 504, 104)]),
            (brick2, BRICK_COLOURS, [("station_gable_w", 0, 0, 512, 416)] + [("station_back_%d" % i, 512 + 392 * i, 144, 392, 272) for i in range(4)]
             + [("station_wing_%d" % i, 2080 + 304 * i, 198, 304, 218) for i in range(4)]),
            (conc2, CONCRETE_COLOURS, [("platform_east_%d" % i, 384 * i, 0, 384, 338) for i in range(2)] + [("platform_east_ends", 0, 338, 367, 37)]),
            (pane, "NEAR_BLACK FELT_BLACK ASPHALT GLASS_DIRTY GLASS_BLOCK SILICATE_DARK CONCRETE_DARK LEAD_GREY ALUMINIUM TILE_GREEN_GREY".split(), [("station_window", 0, 0, 224, 102)])):
        px, names = cut(a, pal, names)
        print("  colours:", " ".join(names))
        for name, x, y, w, h in parts:
            files[name] = px[y:y + h, x:x + w]
        if prev:
            Image.fromarray(px).save(os.path.join(prev, parts[0][0] + "_all.png"))
    for name, px in files.items():
        path = os.path.join(B.OUT, name + ".png")
        Image.fromarray(px).save(path)
        got = {tuple(c) for c in np.asarray(Image.open(path)).reshape(-1, 3).tolist()}
        print("%-16s %dx%d  colours %d  outside the palette %d" % (name, px.shape[1], px.shape[0], len(got), len(got - allowed)))
        assert len(got) <= B.MAX_COLOURS and got <= allowed and max(px.shape) <= 512


if __name__ == "__main__":
    main()
