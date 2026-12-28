# The things of the loading screen's frame (#1172), each painted from straight above by maths: a height map, a colour
# and a gloss, in its own x (along) and y, in picture pixels. tools/bake_loading_frame.py lays them out and lights them.
# THINGS: name -> (painter, half of the box it needs).
import re
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parents[1]
SS = 4   # painted this much finer, then averaged down
PAL = {n: tuple(int(h[i:i + 2], 16) for i in (0, 2, 4)) for n, h in
       re.findall(r'const (\w+) := Color\("#(\w{6})"\)', (ROOT / "scripts/palette.gd").read_text(encoding="utf-8"))}
FONT = {"Д": ["01110", "01010", "01010", "01010", "11111", "10001"], "Ы": ["10001", "10001", "11101", "10101", "10101", "11101"],
        "М": ["10001", "11011", "10101", "10101", "10001", "10001"]}


def lin(c):
    c = np.asarray(c, float)
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)


def col(name, k=1.0):
    return lin(np.array(PAL[name]) / 255) * k


def noise(x, y, seed):
    def h(i, j):
        n = (i.astype(np.int64) * 374761393 + j.astype(np.int64) * 668265263 + int(seed) * 144269) & 0xFFFFFFFF
        n = ((n ^ (n >> 13)) * 1274126177) & 0xFFFFFFFF
        return ((n ^ (n >> 16)) & 0xFFFF) / 65535
    x, y = np.broadcast_arrays(np.asarray(x, float), np.asarray(y, float))
    i, j = np.floor(x), np.floor(y)
    u, v = x - i, y - j
    u, v = u * u * (3 - 2 * u), v * v * (3 - 2 * v)
    return (h(i, j) * (1 - u) + h(i + 1, j) * u) * (1 - v) + (h(i, j + 1) * (1 - u) + h(i + 1, j + 1) * u) * v


def fbm(x, y, seed, octaves=3):
    return sum(noise(x * 2 ** o, y * 2 ** o, seed + o) * 0.5 ** o for o in range(octaves)) / (2 - 0.5 ** (octaves - 1))


def dome(r, d):
    return np.sqrt(np.clip(r * r - d * d, 0, None))


class Thing:
    def __init__(self, name, angle, seed, size=1.0):
        paint, half = THINGS[name]
        self.name, self.seed, self.rng = name, seed, np.random.default_rng(seed)
        half = int(np.ceil(half * size)) + 1
        n = half * 2 * SS
        g = (np.arange(n) + 0.5) / SS - half
        sx, sy = np.meshgrid(g, g)
        a = np.radians(angle)
        self.x, self.y = (sx * np.cos(a) + sy * np.sin(a)) / size, (-sx * np.sin(a) + sy * np.cos(a)) / size
        self.half, self.size = half, size
        self.on = np.zeros((n, n), bool)
        self.h, self.gloss = np.zeros((n, n)), np.zeros((n, n))
        self.rgb = np.zeros((n, n, 3))
        self.dirt = 0.5
        paint(self)

    def n(self, f, k=0):
        return fbm(self.x / f + 50, self.y / f + 50, self.seed * 7 + k)

    def put(self, mask, h, colour, gloss=0.0, k=1.0):
        c = col(colour) if isinstance(colour, str) else colour
        c = np.broadcast_to(c, self.rgb.shape) * np.broadcast_to(np.asarray(k, float), self.on.shape)[..., None]
        self.rgb = np.where(mask[..., None], c, self.rgb)
        self.h = np.where(mask, h, self.h)
        self.gloss = np.where(mask, gloss, self.gloss)
        self.on = self.on | mask

    def cut(self, mask):
        self.on = self.on & ~mask

    def tint(self, mask, colour, share=1.0):
        s = (mask * np.asarray(share, float))[..., None]
        self.rgb = self.rgb * (1 - s) + col(colour) * s

    def rust(self, amount, k=9):
        v = self.n(7, k)
        self.tint(v > 1 - amount, "RUST_BRIGHT", 0.55)
        self.tint(v > 1.1 - amount, "RUST", 0.8)
        self.gloss = np.where(v > 1 - amount, 0, self.gloss)

    def path(self, pts):
        """Distance to a bent line, and how far along it we are."""
        pts = np.array(pts, float)
        best, along, run = np.full(self.x.shape, 1e9), np.zeros(self.x.shape), 0.0
        for a, b in zip(pts[:-1], pts[1:]):
            v = b - a
            l = max(np.hypot(*v), 1e-6)
            t = np.clip(((self.x - a[0]) * v[0] + (self.y - a[1]) * v[1]) / l / l, 0, 1)
            d = np.hypot(self.x - a[0] - v[0] * t, self.y - a[1] - v[1] * t)
            along = np.where(d < best, run + t * l, along)
            best = np.minimum(best, d)
            run += l
        return best, along, run

    def tube(self, pts, r, colour, base=0.0, gloss=0.3, k=1.0):
        d, along, long = self.path(pts)
        self.put(d < r, base + dome(r, d), colour, gloss, k)
        return d, along, long


def curve(pts, n=40):
    """A smooth line through the points (Catmull-Rom)."""
    p = np.array([pts[0], *pts, pts[-1]], float)
    out = []
    for i in range(1, len(p) - 2):
        for t in np.linspace(0, 1, max(3, n // (len(pts) - 1)), endpoint=False):
            out.append(0.5 * (2 * p[i] + (p[i + 1] - p[i - 1]) * t + (2 * p[i - 1] - 5 * p[i] + 4 * p[i + 1] - p[i + 2]) * t * t
                              + (3 * p[i] - p[i - 1] - 3 * p[i + 1] + p[i + 2]) * t ** 3))
    return out + [p[-2]]


def ring(r, a0, a1, n=44, squash=1.0):
    a = np.linspace(np.radians(a0), np.radians(a1), n)
    return np.stack([np.cos(a) * r, np.sin(a) * r * squash], 1)


def copper_end(t, x, y, direction, long=8, strands=6, spread=3.2):
    d = np.radians(direction)
    for i in range(strands):
        off = (i / (strands - 1) - 0.5) * 2
        bend = off * spread + t.rng.normal(0, 0.7)
        l = long * t.rng.uniform(0.75, 1.1)
        p = [(0, off * 1.1), (l * 0.55, off * 1.4), (l, bend)]
        t.tube([(x + a * np.cos(d) - b * np.sin(d), y + a * np.sin(d) + b * np.cos(d)) for a, b in p], 0.75, "COPPER", 1.0, 0.5, t.rng.uniform(0.75, 1.5))


# --- glass ---
def bottle(t, glass, broken=False):
    x, y = t.x, t.y
    s = np.clip((x - 5) / 9, 0, 1)
    w = 7.6 + (2.9 - 7.6) * s * s * (3 - 2 * s)
    w = np.where(x > 19.5, 3.7, w)
    w = np.where(x < -20.5, 7.6 - (-20.5 - x) * 1.1, w)
    end = 23 if not broken else 7 + np.abs((y * 1.15 + 20) % 6 - 3) * 2.6 - y * 0.25
    on = (np.abs(y) < w) & (x > -23) & (x < end)
    h = dome(w, y)
    # Dark in the middle, lit through along both sides: that is what makes it glass.
    k = 0.45 + 1.3 * np.clip(np.abs(y) / w - 0.5, 0, 1) + (np.abs(x + 21) < 1.2) * 0.7
    t.put(on, h, glass, 1.6, k)
    if broken:
        t.tint(on & (x > end - 1.8), "GLASS_BLOCK", 0.95)
        for cx, cy, a, l in ((17, -3, 0.5, 4.5), (20, 4, 2.3, 3.6), (14.5, 6.5, 4.0, 2.6)):
            u, v = (x - cx) * np.cos(a) + (y - cy) * np.sin(a), -(x - cx) * np.sin(a) + (y - cy) * np.cos(a)
            shard = (u > -l) & (np.abs(v) < (l - u) * 0.34)
            t.put(shard, 0.8, glass, 0.6, 1.5)
            t.tint(shard & (v < -(l - u) * 0.34 + 0.9), "GLASS_BLOCK", 0.9)
    else:
        t.put(on & (x > 20), dome(3.7, y), glass, 1.2, 1.4)
        t.put(on & (x > 22), 0.5, "NEAR_BLACK")
    kind = t.seed % 4   # 0 = the label soaked off, only a scrap of it left
    lab = on & (np.abs(x + 9) < 7.2) & (t.n(5, 3) < (0.3 if kind == 0 else 0.68))
    t.put(lab, h + 0.3, "PAPER", 0, 0.62)
    t.tint(lab & (np.abs(x + 9) < 5.8) & (np.abs(y) < 2.3), ("SOOT", "BRICK_RED", "GUARD_OLD_COAT", "OIL_GREEN_DARK")[kind], 0.9)
    t.tint(lab & (np.abs(np.abs(y) - 4) < 0.5), "SOOT", 0.7)
    t.dirt = 0.4


def glass_tumbler(t):
    """A faceted glass lying on its side."""
    x, y = t.x, t.y
    w = 7.4 + (x + 12) / 24 * 2.6
    on = (np.abs(y) < w) & (np.abs(x) < 12)
    facet = np.floor((np.arcsin(np.clip(y / w, -1, 1)) + 1.57) / 0.449)
    mid = np.sin((facet + 0.5) * 0.449 - 1.57)
    h = w * np.sqrt(np.clip(1 - mid ** 2, 0, 1)) - (y - mid * w) * mid * 0.8
    t.put(on, h, "GLASS_BLOCK", 0.9, 0.34 + 0.25 * (facet % 2))
    smooth = on & (x > 7.6)
    t.put(smooth, dome(w, y), "GLASS_BLOCK", 1.0, 0.4 + 0.7 * np.clip(np.abs(y) / w - 0.6, 0, 1))
    t.tint(on & (np.abs(x - 7.6) < 0.6), "TEXT_GREY", 0.8)
    t.tint(on & (x < -9.2), "GLASS_BLOCK", 0.75)
    e = ((x - 12) / 2.8) ** 2 + (y / 10) ** 2
    t.put(e < 1, 3, "CAB_GLASS", 0.0, 1.0)
    t.put((e < 1) & (e > 0.68), 5, "SILICATE_LIGHT", 0.4)
    t.dirt = 0.2


# --- a guard's supper ---
def newspaper(t):
    x, y = t.x, t.y
    rag = (noise(x / 4, y / 4, t.seed) - 0.5) * 3
    on = (np.abs(x) + rag < 29) & (np.abs(y) + rag < 21) & (x + y * 1.2 < 41)
    fold = np.abs(((x + 200) % 19.3) - 9.6)
    t.put(on, 1 + fold * 0.09 + t.n(9) * 1.5, "PAPER", 0, 0.62)
    c = ((x + 29) % 14.5)
    row = (y + 100) % 3
    text = on & (row < 1.25) & (c > 1.4) & (c < 13.2 - 4 * (noise(np.floor(y / 3), np.floor(x / 14.5), t.seed) > 0.7)) & (noise(x * 0.8, np.floor(y / 3) * 3, t.seed + 1) > 0.27)
    head = (y < -11) & (x > -27.5) & (x < 14)
    t.tint(text & ~head, "SOOT", 0.75)
    t.tint(on & head & (y > -18) & (y < -13) & ((x + 40) % 5.5 < 4) & (noise(np.floor((x + 40) / 5.5), 3, t.seed) > 0.12), "NEAR_BLACK", 0.85)
    t.tint(on & (np.hypot((x - 3) / 1.3, y - 2) + rag * 2 < 13), "WOOD_DARK", 0.42)
    t.dirt = 0.5


def sausage(t):
    """A ring of smoked sausage: one end tied off with string, the other bitten."""
    p = ring(13.5, 25, 318)
    d, along, long = t.path(p)
    r = 5.6 + (noise(along / 6, 1.5, t.seed) - 0.5) * 0.9
    t.put(d < r, dome(r, d), "SAUSAGE", 0.9, 0.8 + 0.5 * t.n(4, 2))
    t.tint((d < r) & (noise(along / 1.7, d / 3, t.seed + 2) > 0.74), "MUD", 0.45)
    bx, by = p[0]
    bite = np.hypot(t.x - bx + 0.6, t.y - by + 3.6)
    face = np.hypot((t.x - bx) / 5.3, (t.y - by - 0.2) / 3.5)
    t.put(face < 1, 4.5, "GUARD_NOSE", 0.2, 1.15)
    t.tint((face < 0.85) & (noise(t.x / 1.2, t.y / 1.2, t.seed + 5) > 0.66), "TEXT_PAPER", 0.8)
    t.cut(bite < 2.4)
    ex, ey = p[-1]
    t.tube([(ex - 1, ey - 1.0), (ex + 2.8, ey + 2.2)], 1.8, "SAUSAGE", 1, 0.2, 0.6)
    t.tube([(ex + 0.4, ey + 2.6), (ex + 3.2, ey - 0.8)], 0.8, "TEXT_PAPER", 3, 0, 0.8)
    t.tube(curve([(ex + 2.6, ey + 0.6), (ex + 5.5, ey + 0.5), (ex + 5.5, ey - 3)]), 0.6, "TEXT_PAPER", 1, 0, 0.7)


def bread(t):
    """The heel of a dark tin loaf, cut side up."""
    x, y = t.x, t.y
    w = np.where(y < -1, 15.5 * np.sqrt(np.clip(1 - ((y + 5) / 7.5) ** 2 * 0.55, 0, 1)), 11.8)   # it rose over the tin
    e = np.minimum(w - np.abs(x), np.minimum(11 - y, 11.5 + y)) + (noise(x / 5, y / 5, t.seed) - 0.5) * 1.6
    t.put(e > 0, 4 + np.clip(e, 0, 2.5), "MUD", 0.3, 1.3)
    crumb = e > 2.1
    t.put(crumb, 6 + t.n(2.5) * 1.6, "GUARD_SKIN_DRIED", 0, 1.05 + 0.4 * t.n(6, 2))
    t.tint(crumb & (noise(x / 1.5, y / 1.2, t.seed + 4) > 0.83), "WOOD_DARK", 0.8)
    t.dirt = 0.3
    for i in range(7):
        a, q = t.rng.uniform(0, 6.28), t.rng.uniform(14, 18)
        t.put(np.hypot(x - np.cos(a) * q, y - np.sin(a) * q * 0.9) < t.rng.uniform(0.6, 1.2), 1, "VARNISH_LIGHT")


def cucumber(t):
    x, y = t.x, t.y
    c = 0.012 * x * x - 1.2
    w = 5.6 * np.sqrt(np.clip(1 - (np.abs(x) / 14.5) ** 3.2, 0, 1))
    d = y - c
    bumps = noise(x / 1.7, d / 1.7, t.seed) > 0.72
    t.put(np.abs(d) < w, dome(w, d) + bumps * 0.9, "MOSS_LIGHT", 0.9, 0.75 + 0.3 * t.n(5))
    t.tint((np.abs(d) < w) & (noise(x / 9, d / 1.1, t.seed + 3) > 0.6), "LICHEN", 0.6)
    t.tint((np.abs(d) < w) & bumps, "OIL_GREEN_DARK", 0.55)
    face = np.hypot((x - 10.6) / 3, (y - 0.1) / 4.7)
    t.cut(x > 11.6)
    t.put(face < 1, 4, "LICHEN", 0.4, 0.9)
    t.put(face < 0.72, 4, "STRAW", 0.4, 1.7)
    t.tint((face < 0.72) & (noise(x / 0.9, y / 0.9, t.seed + 8) > 0.62), "TEXT_PAPER", 0.7)


def packet(t):
    """A crushed packet of invented cigarettes, ДЫМ, two of them sliding out."""
    x, y = t.x, t.y
    for oy, l, a in ((-4.2, 9, 0.05), (1.5, 5, -0.12)):
        cigarette_at(t, 14, oy, 14 + l, oy + a * l, 1.8, 0)
    rag = (noise(x / 5, y / 5, t.seed) - 0.5) * 2.4
    e = np.minimum(16 - np.abs(x), 10.5 - np.abs(y)) + rag
    crease = np.abs((x * 0.55 + y) % 13 - 6.5) * 0.5 + np.abs((x * 0.7 - y + 3) % 17 - 8.5) * 0.35
    t.put(e > 0, 2.5 + crease + np.clip(e, 0, 1.5), "BRICK_RED", 0.15, 1.1)
    t.tint((e > 0) & (np.abs(y) < 5.4), "PAPER", 0.9)
    t.tint((e > 0) & (x > 13.2), "ALUMINIUM", 0.8)
    for i, ch in enumerate("ДЫМ"):
        for j, line in enumerate(FONT[ch]):
            for k, bit in enumerate(line):
                if bit == "1":
                    t.tint((np.abs(x - (-11.2 + i * 7.6 + k * 1.3)) < 0.72) & (np.abs(y - (-3.4 + j * 1.35)) < 0.72), "NEAR_BLACK", 0.95)


def cigarette_at(t, x0, y0, x1, y1, r, tip):
    d, along, long = t.tube([(x0, y0), (x1, y1)], r, "TEXT_PAPER", 0.5, 0, 0.75)
    on = d < r
    if tip:
        t.tint(on & (along < long * 0.32), "WORKER_VEST", 0.95)
        t.tint(on & (np.abs(along - long * 0.34) < 0.5), "BRICK_DARK", 0.8)


def cigarette(t):
    cigarette_at(t, -10, 0, 9.5, 0.8, 1.9, 1)


def butt(t):
    cigarette_at(t, -4.5, 0, 2.6, 0.6, 1.9, 1)
    t.tint(t.on & (t.x > 1.6), "NEAR_BLACK", 0.85)
    t.put((np.hypot((t.x - 5.2) / 1.6, t.y - 0.9) < 1.3) & (t.n(1.5) > 0.4), 0.6, "GUARD_SMOKE", 0, 0.6)


def match(t):
    used = t.rng.random() < 0.5
    pts = [(-6.5, 0), (1, 0.2), (6, -1.4 if used else 0.2)]
    t.tube(pts, 0.85, "STRAW", 0.5, 0, 1.5)
    t.put(np.hypot(t.x - 6, t.y - pts[-1][1]) < 1.5, 1.8, "NEAR_BLACK" if used else "GUARD_VEINS", 0.2, 1.3)


def cap(t):
    r, a = np.hypot(t.x, t.y), np.arctan2(t.y, t.x)
    rim = 4.6 + 0.2 * np.sin(a * 21)
    up = t.rng.random() < 0.5
    t.put(r < rim, 2.6 - np.clip(r - 3.2, 0, 9) * 1.2, "ALUMINIUM", 0.5, 0.42 + 0.2 * np.sin(a * 21))
    t.put(r < 3.5, 1.0 if up else 2.8, ["CINDER", "BRICK_RED", "WALLPAPER"][t.seed % 3], 0.2, 1.1)
    if not up:
        t.tint(r < 1.4, "PAPER", 0.7)
    t.rust(0.45)


# --- scrap ---
def coil(t):
    """A coil of cable tied with wire, the cut end showing copper."""
    for i, (r, q) in enumerate(((15.6, 0.94), (12.3, 1.0), (14.2, 0.9))):
        p = ring(r, i * 50, i * 50 + 360, 50, q) + t.rng.normal(0, 0.9, 2)
        t.tube(p, 2.1, "CABLE_BLACK", i * 1.5, 0.7, 2.6)
    t.tube(curve([(14.5, 3), (16.5, 10), (12, 16), (5, 17.5)]), 2.1, "CABLE_BLACK", 3, 0.7, 2.6)
    copper_end(t, 5, 17.5, 185, 8, 5, 2.4)
    for a in (200, 330):
        c, s = np.cos(np.radians(a)), np.sin(np.radians(a))
        t.tube([(c * 9.5, s * 9.5), (c * 18, s * 17)], 0.9, "COPPER_DARK", 6, 0.3)
    t.dirt = 0.3


def cable(t):
    """A length of thick power cable, sheath cut back, copper splayed."""
    p = curve([(-23, 5), (-12, -4), (2, 3), (12, -1)])
    t.tube(p, 3.6, "CABLE_BLACK", 0, 0.8, 2.6)
    t.tube([(10, -0.3), (14, -1.6)], 2.7, "COAX_CREAM", 1.5, 0.1, 0.45)
    copper_end(t, 13.5, -1.4, -14, 10, 7, 4.5)
    t.dirt = 0.3


def gear(t):
    r, a = np.hypot(t.x, t.y), np.arctan2(t.y, t.x)
    n = 13
    tooth = np.clip(np.sin(a * n) * 2.2, -1, 1)
    gone = np.abs((a * n / 6.283) % n - 4.2) < 0.9    # one tooth knocked off
    out = 13.4 + np.where(gone, -1.6, tooth * 1.9)
    t.put(r < out, 4 - np.clip(r - 10.2, 0, 1) * 0.2, "GUARD_BUCKLE", 0.5, 0.9)
    t.put((r < 10) & (r > 6), 2.2, "MORTAR_DARK", 0.2)
    t.put(r < 6, 5, "GUARD_BUCKLE", 0.5, 0.95)
    for i in range(4):
        b = i * 1.571 + 0.4
        t.put(np.hypot(t.x - np.cos(b) * 8, t.y - np.sin(b) * 8) < 1.5, -1, "NEAR_BLACK")
    t.rust(0.5)
    t.cut((r < 3) | ((np.abs(t.y) < 1) & (t.x > 0) & (t.x < 4.2)))


def spring(t):
    n = 8
    for i in range(n):
        x = -14 + i * 4
        t.tube([(x + 2, 5), (x + 4, -5)], 0.9, "GUARD_ZIP", 0, 0.2, 0.45)
    for i in range(n):
        x = -14 + i * 4
        t.tube(curve([(x, -5.3), (x + 0.4, 0), (x + 2, 5.3)], 8), 1.35, "GUARD_CUFF_STEEL", 4, 0.8, 0.75)
    t.rust(0.42)


def hexagon(t, cx, cy, r, a0=0.0):
    a = np.arctan2(t.y - cy, t.x - cx) - a0
    return np.hypot(t.x - cx, t.y - cy) * np.cos((a % 1.0472) - 0.5236) - r * 0.9


def bolt(t):
    x, y = t.x, t.y
    t.put((np.abs(y) < 3) & (x > -8) & (x < 12.5), dome(3, y) + 0.8 * ((x % 2.4 < 1.2) & (x > -1)), "GUARD_BUCKLE", 0.5, 0.9)
    head = (np.abs(y) < 6.2) & (x > -13) & (x < -7.5)
    t.put(head, np.where(np.abs(y) < 3, 5.5, 5.5 - (np.abs(y) - 3) * 1.2), "GUARD_BUCKLE", 0.4, 1.0)
    t.rust(0.55)


def nut(t):
    h = hexagon(t, 0, 0, 5.6, 0.3)
    r = np.hypot(t.x, t.y)
    t.put(h < 0, 3.5 - np.clip(h + 1.2, 0, 2), "GUARD_BUCKLE", 0.5, 1.0)
    t.rust(0.5)
    t.put(r < 2.7, -2, "NEAR_BLACK")


def spanner(t):
    """Open jaw at one end, ring at the other."""
    x, y = t.x, t.y
    c = "GUARD_CUFF_STEEL"
    w = 2.7 + 0.5 * np.abs(x) / 15
    t.put((np.abs(y) < w) & (np.abs(x) < 17), 2.6 - 0.9 * (np.abs(y) < w - 1.3), c, 0.6, 0.72)
    e = np.hypot(x + 19, y)
    t.put(e < 6.2, 3 - np.clip(e - 5, 0, 2) * 0.8, c, 0.6, 0.75)
    j = np.hypot((x - 19) / 1.05, y)
    t.put(j < 7.8, 3 - np.clip(j - 6.5, 0, 2) * 0.8, c, 0.6, 0.75)
    t.tint(t.on & (np.abs(y) < 0.7) & (np.abs(x) < 9) & (x % 2.6 < 1.7), "SOOT", 0.6)
    t.rust(0.4)
    t.cut(hexagon(t, -19, 0, 3.6) < 0)
    u, v = (x - 19) * 0.966 + y * 0.259, -(x - 19) * 0.259 + y * 0.966
    t.cut((u > -2) & (np.abs(v) < 3.6))


def elbow(t):
    """A cast pipe elbow with a collar at both ends, one threaded stub still in it."""
    p = [(-14, 8)] + [tuple(q) for q in ring(11, 90, 0, 14) + [-5, -3]] + [(6, -13)]
    d, along, long = t.tube(p, 6, "GUARD_BUCKLE", 0, 0.3, 0.62)
    t.rust(0.75)
    t.put((np.abs(t.x + 11.5) < 2.7) & (np.abs(t.y - 8) < 7.8), dome(7.8, t.y - 8) + 0.5, "GUARD_BUCKLE", 0.4, 0.8)
    t.put((np.abs(t.y + 10) < 2.7) & (np.abs(t.x - 6) < 7.8), dome(7.8, t.x - 6) + 0.5, "GUARD_BUCKLE", 0.4, 0.8)
    t.rust(0.4, 12)
    stub = (np.abs(t.x - 6) < 5) & (t.y < -12.7) & (t.y > -18)
    t.put(stub, dome(5, t.x - 6) + (t.y % 1.8 < 0.9) * 0.8, "GUARD_BUCKLE", 0.5, 0.8)
    m = np.hypot((t.x + 14.4) / 1.9, (t.y - 8) / 6.2)
    t.put(m < 1, 1, "NEAR_BLACK")
    t.dirt = 0.4


def radiator(t):
    """Two ribs broken off a cast-iron radiator, white paint flaking."""
    x, y = t.x, t.y
    for oy in (-6.3, 6.3):
        yy = y - oy
        e = np.hypot(np.clip(np.abs(x) - 16, 0, None), yy)
        body = e < 5.7
        t.put(body, dome(5.7, e) * 0.9, "WHITEWASH_DARK", 0.2, 0.8)
        for s in (-1.8, 1.8):
            t.put((np.abs(x) < 13.5) & (np.abs(yy - s * 1.1) < 0.65), 1.2, "SOOT", 0, 0.7)
    for sx in (-15.5, 15.5):
        t.put((np.abs(x - sx) < 3.6) & (np.abs(y) < 3), dome(4.5, x - sx) + 1, "WHITEWASH_DARK", 0.2, 0.7)
        q = np.hypot(x - sx, y - 13)
        t.put(q < 3.6, 2.5, "RUST", 0.1, 1.2)
        t.put(q < 2, 0.5, "NEAR_BLACK")
    v = t.n(6, 4)
    t.tint(t.on & (v > 0.52), "RUST", 0.92)
    t.tint(t.on & (v > 0.52) & (v < 0.56), "RUST_BRIGHT", 0.9)


def angle_iron(t):
    """A bent length of angle iron with bolt holes."""
    x, y = t.x, t.y - 0.006 * t.x ** 2 + 2
    on = (np.abs(y) < 6.5) & (np.abs(x) < 24 + (noise(y / 2, 0.5, t.seed) - 0.5) * 3)
    t.put(on, 2.0, "GUARD_BUCKLE", 0.25, 0.7)
    t.put(on & (y < -3.4), 7.5, "GUARD_BUCKLE", 0.3, 0.95)
    t.rust(0.55)
    leg = on & (y < -3.4)
    t.tint(leg, "GUARD_CUFF_STEEL", 0.45)
    t.tint(on & (np.abs(y + 2.8) < 0.7), "NEAR_BLACK", 0.9)
    t.tint(on & (y > 5.5), "NEAR_BLACK", 0.5)
    for hx in (-15, 1, 16):
        t.put(np.hypot(x - hx, y - 1.8) < 2.1, -1, "NEAR_BLACK")


def tin(t):
    """An empty tin on its side, the jagged lid bent back."""
    x, y = t.x, t.y
    on = (np.abs(y) < 9) & (x > -12) & (x < 9)
    t.put(on, dome(9.2, y) + 0.7 * (np.sin(x * 2.1) > 0.2) * (x < 7), "ALUMINIUM", 0.7, 0.62)
    lab = on & (x > -9.5) & (x < 5) & (t.n(6, 5) < 0.6)
    t.put(lab, dome(9.2, y), "GUARD_OLD_CAP_TOP", 0.1, 1.0)
    t.tint(lab & (np.abs(x + 2.2) < 2.2), "PAPER", 0.85)
    t.rust(0.36)
    e = np.hypot((x - 9) / 3.4, y / 9)
    t.put(e < 1, 5, "ALUMINIUM", 0.5, 0.8)
    t.put(e < 0.76, 0, "NEAR_BLACK", 0)
    a = np.arctan2(y - 1, x - 17.5)
    lid = np.hypot((x - 17.5) / 0.72, y - 1) - 8.2 - 0.7 * np.sign(np.sin(a * 11))
    t.put(lid < 0, 4 + (x - 17) * 0.4 + 0.6 * (np.abs(lid + 3.4) < 0.7), "ALUMINIUM", 0.7, 0.75)
    t.rust(0.36, 14)


def board(t):
    """A circuit board with a corner snapped off."""
    x, y = t.x, t.y
    on = (np.abs(x) < 18) & (np.abs(y) < 12) & (x - y * 0.9 + (noise(y / 2, x / 9, t.seed) - 0.5) * 4 < 21)
    t.put(on, 1.5, "LAMPERIA_GREEN", 0.2, 1.0)
    lane = (np.abs((y + 60) % 3 - 1.5) < 0.42) & (noise(np.floor(x / 5), np.floor(y / 3), t.seed) > 0.4)
    t.tint(on & lane, "BRASS_DARK", 0.55)
    for cx, cy, w, h in ((-8, -4.5, 6.5, 2.8), (-8.5, 5, 5, 2.8), (5, 5.5, 5.2, 2.6)):
        pins = (np.abs(x - cx) < w) & (np.abs(y - cy) < h + 1.5) & ((x + 40) % 2.2 < 1.1)
        t.put(pins, 2, "ALUMINIUM", 0.3, 1.0)
        t.put((np.abs(x - cx) < w) & (np.abs(y - cy) < h), 3.6, "GUARD_BATON", 0.4, 1.3)
    for cx, cy, c in ((3.5, -6, "BRICK_RED"), (8, -5, "WORKER_VEST")):
        q = np.hypot(x - cx, y - cy)
        t.put(q < 2.5, 5, c, 0.2, 1.2)
        t.put(q < 1.3, 5, "ALUMINIUM", 0.2, 0.9)
    t.put(on & (x < -16.2) & (y % 2.4 < 1.5), 1.8, "BRASS", 0.6, 0.8)
    t.put((np.hypot(x + 14, y - 10) < 1.2) | (np.hypot(x + 14, y + 10) < 1.2), 0, "NEAR_BLACK")


def spoon(t):
    x, y = t.x, t.y
    c = "ALUMINIUM"
    w = 1.5 + 1.3 * np.clip((x - 4) / 14, 0, 1)
    t.put((np.abs(y) < w) & (x > -11) & (x < 20), 2.5 - 0.3 * np.abs(y), c, 0.6, 0.62)
    b = np.hypot((x + 15) / 8, y / 5.6)
    t.put(b < 1, 1 + b * b * 4, c, 0.9, 0.62)
    t.tint(b < 0.55, "STEEL_DARK", 0.35)
    t.dirt = 0.6


def watch(t):
    """A man's wristwatch, strap laid open, one lug end torn."""
    x, y = t.x, t.y
    w = 3.9 - 0.04 * np.abs(x)
    t.put((np.abs(y) < w) & (x > -21) & (x < 16), 1.6 + (np.abs(y) < w - 1) * 0.6, "WOOD", 0.2, 0.9)
    for hx in (-17, -13.6, -10.2):
        t.put(np.hypot(x - hx, y) < 0.8, 0, "NEAR_BLACK")
    t.put((np.abs(x - 16) < 2.4) & (np.abs(y) < 5.2), 3, "BRASS_DARK", 0.6, 0.8)
    t.put((np.abs(x - 16) < 1) & (np.abs(y) < 3.4), 1, "NEAR_BLACK")
    r = np.hypot(x, y)
    t.put(r < 8, 5 - np.clip(r - 6.6, 0, 2), "BRASS_DARK", 0.9, 0.85)
    t.put(np.hypot(x, y + 8.8) < 1.5, 3, "BRASS_DARK", 0.5)
    t.put(r < 6.2, 4, "TEXT_PAPER", 0.1, 0.8)
    a = np.arctan2(y, x)
    t.tint((r < 5.8) & (r > 4.3) & (np.abs((a / 0.5236) % 1 - 0.5) > 0.36), "NEAR_BLACK", 0.9)
    for p, q in (((0, 0), (2.6, -1.8)), ((0, 0), (-1.2, -4.2))):
        d, _, _ = t.path([p, q])
        t.tint(d < 0.62, "NEAR_BLACK", 1)
    t.dirt = 0.3


def bulb(t):
    x, y = t.x, t.y
    g = np.hypot(x - 5, y)
    s = np.clip((x + 6) / 7, 0, 1)
    neck = (np.abs(y) < 3.6 + 4.4 * s * s) & (x > -6) & (x < 2)
    t.put(neck | (g < 8.8), np.where(g < 8.8, dome(8.8, g), dome(5, y)), "GLASS_BLOCK", 1.3, 0.35 + 0.75 * np.clip(g / 8.8 - 0.62, 0, 1) * (x > 0))
    t.tint(np.hypot(x - 7, y + 1) < 5.5 * t.n(3, 2), "SOOT", 0.5)
    for q in (-1.6, 1.6):
        d, _, _ = t.path([(-5, q * 0.4), (4, q * 1.6)])
        t.tint(d < 0.5, "SILICATE_LIGHT", 0.8)
    d, _, _ = t.path([(4, -2.6), (5.4, -1), (3.6, 0), (5.4, 1.2), (4, 2.6)])
    t.tint(d < 0.6, "COPPER", 0.95)
    t.put((np.abs(y) < 4) & (x > -13) & (x < -5.4), dome(4.2, y) + 0.9 * (np.sin(x * 2.7) > 0), "BRASS_DARK", 0.7, 0.7)
    t.put((np.abs(y) < 2) & (x > -14.6) & (x < -13), 1, "SOOT")


THINGS = {
    "bottle_green": (lambda t: bottle(t, "GUARD_BOTTLE"), 25), "bottle_brown": (lambda t: bottle(t, "VARNISH"), 25),
    "bottle_broken": (lambda t: bottle(t, "GUARD_BOTTLE", True), 28), "glass": (glass_tumbler, 18),
    "newspaper": (newspaper, 38), "sausage": (sausage, 23), "bread": (bread, 20), "cucumber": (cucumber, 17),
    "packet": (packet, 27), "cigarette": (cigarette, 13), "butt": (butt, 8), "match": (match, 9), "cap": (cap, 6),
    "coil": (coil, 24), "cable": (cable, 29), "gear": (gear, 17), "spring": (spring, 21), "bolt": (bolt, 15), "nut": (nut, 7),
    "spanner": (spanner, 29), "elbow": (elbow, 23), "radiator": (radiator, 24), "angle_iron": (angle_iron, 27),
    "tin": (tin, 26), "board": (board, 23), "spoon": (spoon, 25), "watch": (watch, 23), "bulb": (bulb, 17),
}
