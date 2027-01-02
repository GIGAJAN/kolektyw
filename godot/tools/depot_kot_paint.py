"""Paint for the hall of the boiler works (kotlarnia, #1276), set "kot_hall" of bake_depot_props.py.

Rolled steel plate that waited ten years for its next rivet: dark mill scale, rust in broad clouds, runs that go DOWN round the drum from
its seams, chalk of men who meant to come back on Monday. Round things are painted by angle and length on the whole object (polar()),
so nothing repeats from course to course. The inside of the drum is lit by one weak lamp: that light is painted (layer "glow").
Colours: palette names only.
"""
import numpy as np
import cellar_props_kit as kit
from cellar_props_kit import LETTERS, mix, n3, ramp, ss
from cellar_props_shapes import brushed
from depot_heat_paint import brown
from depot_paint import seg
import depot_annex_paint as annex
import depot_power_paint as power

SCALE = ["NEAR_BLACK", "COAL", "GUARD_LENS_OFF", "LEAD_GREY"]
LIT = ["NEAR_BLACK", "TAR", "WOOD_DARK", "FLOORBOARDS", "WOOD", "VARNISH", "WALLPAPER", "STRAW", "WALLPAPER_LIGHT"]
CHALK = "WHITEWASH_LIGHT"


def words(a, b, s, at, size, width, seed=1, wob=0.05):
    """Mask of chalk letters where a runs to the reader's right and b up (metres); at = lower left corner."""
    r = np.random.default_rng(seed)
    d, x = np.full(a.shape, 9.0), 0.0
    tilt = r.normal(0, 0.05)
    for ch in s:
        hop = r.normal(0, 0.06)
        for ln in LETTERS.get(ch, []):
            pts = [(at[0] + (x + p + r.normal(0, wob)) * size, at[1] + (q + hop + r.normal(0, wob) + x * tilt) * size) for p, q in ln]
            d = np.minimum(d, seg(a, b, pts))
        x += 0.6 if ch in " ." else 1.28
    return d < width / 2


def chalk(c, rgb, m, k=0.85):
    """Chalk sits on the high grain only."""
    return mix(rgb, CHALK, m * (0.55 * c.n(0.025, 41, 1) + 0.45 * c.fine < 0.62) * k)


def mill(c, rust=0.0, **_):
    """Hot rolled plate left lying: blue-black scale, rust where it broke, pale scratches from the crane."""
    big, mid, small = c.n(0.75, 11, 3), c.n(0.19, 12, 3), c.n(0.045, 13, 2)
    rgb = ramp(0.52 + 0.55 * (big - 0.5) + 0.45 * (mid - 0.5) + 0.22 * (c.fine - 0.5), SCALE)
    hold = 0.50 * big + 0.34 * mid + 0.10 * small + 0.06 * c.fine + rust
    rgb = mix(rgb, "WOOD_DARK", ss(0.42, 0.52, hold) * 0.45)
    bare = (hold > 0.52).astype(float)
    rgb = mix(rgb, brown(c, 0.05 + 0.25 * (small - 0.5)), bare * 0.92)
    return mix(rgb, "GUARD_BOOTS", np.clip(bare - np.roll(bare, 1, 0), 0, 1) * 0.5)


def scale(c, rust=0.0, **_):
    return mill(c, rust)


def polar(c, mid, axis="z"):
    """(angle, 0 = the top or +z; metres along the axis)"""
    a, b = mid
    if axis == "z":
        return np.arctan2(c.P[..., 0] - a, c.P[..., 1] - b), c.P[..., 2]
    return np.arctan2(c.P[..., 0] - a, c.P[..., 2] - b), c.P[..., 1]


def around(d):
    return (d + np.pi) % (2 * np.pi) - np.pi


def rivets(c, rgb, th, t, R, points, head=0.021):
    """points: (angle, metres along, state): h = a head, x = an empty hole. Painted heads: dark seat, dull dome, a lit upper edge."""
    near, lit, hole = np.full(th.shape, 9.0), np.full(th.shape, 9.0), np.full(th.shape, 9.0)
    for a, q, state in points:
        d = np.hypot(around(th - a) * R, t - q)
        if state == "h":
            near = np.minimum(near, d)
            lit = np.minimum(lit, np.hypot(around(th - a + 0.006 * np.sign(a)) * R, t - q + 0.004))
        else:
            hole = np.minimum(hole, d)
    rgb = mix(rgb, "TAR", ss(head * 2.3, head, near) * 0.75)
    rgb = mix(rgb, brown(c, -0.02), (near < head) * 0.9)
    rgb = mix(rgb, "LEAD_GREY", (lit < head * 0.5) * 0.75)
    rgb = mix(rgb, "LEAD_GREY", ((hole < 0.026) & (c.fine > 0.25)) * 0.55)                                 # the drill's burr
    return mix(rgb, "NEAR_BLACK", (hole < 0.017) * 1.0)


# ================================================================ the drum

def drum_out(mid, R, points, seams, lines):
    """The outer skin. seams = (angle) of the long joints, lines = metres of the round ones; both rust and weep."""
    def f(c, rgb):
        th, z = polar(c, mid)
        down = np.abs(th) * R                                      # metres round from the ridge: rust runs along this
        side = np.sign(th)
        Q = np.stack([z, down * 1.0, side * 7.0], -1)
        wet = n3(Q, (0.045, 1.1, 1.0), 51, 2)
        seam = np.minimum.reduce([np.abs(z - q + 0.01 * (c.n(0.2, 52) - 0.5)) for q in lines])
        run = ss(0.60, 0.74, wet + 0.16 * ss(0.20, 0.02, seam)) * ss(0.25, 0.9, down) * ss(4.2, 2.6, down)
        rgb = mix(rgb, "WOOD_DARK", run * 0.55)
        rgb = mix(rgb, "RUST", run * (c.n(0.5, 53, 2) > 0.55) * (c.fine > 0.3) * 0.5)
        brush = (z > 2.02) & (z < 3.60) & (down < 1.25 + 0.10 * (n3(Q, (0.03, 0.4, 1), 54, 2) - 0.5) + 0.25 * (c.n(0.5, 55) - 0.5)) & (side < 0)
        keep = 0.5 * c.n(0.28, 56, 3) + 0.3 * c.n(0.06, 57) + 0.2 * c.fine < 0.56
        rgb = mix(rgb, ramp(0.5 + 0.8 * (c.n(0.12, 58, 2) - 0.5), ["BRICK_SOOT", "OXIDE_RED", "BRICK_DARK"]), brush * keep * 0.72)          # somebody began to prime the middle course
        for q in lines:
            rgb = mix(rgb, "NEAR_BLACK", (np.abs(z - q) < 0.007) * 0.9)
        for a, z0, z1 in seams:
            d = np.abs(around(th - a)) * R
            rgb = mix(rgb, "NEAR_BLACK", ((d < 0.007) & (z > z0) & (z < z1)) * 0.9)
        rgb = rivets(c, rgb, th, z, R, points)
        low = ss(2.3, 3.5, down + 0.3 * (c.n(0.3, 59, 3) - 0.5))
        rgb = mix(rgb, "TAR", low * 0.45)
        lie = ss(1.1, 0.2, down) * (c.fine < 0.2 + 0.65 * c.n(0.14, 60, 3))
        rgb = mix(rgb, ramp(c.fine, ["DIRT", "MORTAR_GREY"]), lie * 0.5)                                      # dust on its back
        west, east = th < 0, th > 0
        arc = -np.abs(th) * R
        m = words(z, arc, "К-7", (0.55, -1.72), 0.21, 0.026, 3) & west
        m |= words(z, arc, "2 СМЕНА", (2.15, -2.18), 0.085, 0.015, 5) & west
        m |= words(-z, arc, "К-7", (-1.30, -1.90), 0.19, 0.026, 8) & east
        m |= words(-z, arc, "НЕ ТРОГАТЬ", (-3.55, -1.72), 0.085, 0.016, 9) & east
        for a, b in (((3.62, -1.35), (3.62, -2.35)), ((1.98, -1.60), (1.98, -2.50))):                       # where the next row was to go
            m |= (seg(z, arc, [a, b]) < 0.007) & west
        for q, n in ((0.35, "12"), (1.55, "14"), (2.9, "9")):
            m |= words(z, arc, n, (q, -1.28), 0.055, 0.012, int(q * 10)) & west
        m |= (np.abs(np.hypot(z - 3.15, arc + 1.55) - 0.115) < 0.008) & west
        return chalk(c, rgb, m)
    return f


def drum_in(mid, R, points, lamp, lines):
    """The inner skin as the lamp shows it: brightest beside it, gone black at both ends; rows of heads throw the painted shade."""
    def f(c, rgb):
        th, z = polar(c, mid)
        d = c.P - np.array(lamp)
        q = np.linalg.norm(d, axis=-1)
        face = np.abs((c.N * d).sum(-1)) / np.maximum(q, 1e-6)
        light = 1.50 * (0.40 + 0.60 * face) / (1 + (q / 1.45) ** 2.2)
        big, mid_, small = c.n(0.6, 71, 3), c.n(0.14, 72, 3), c.n(0.04, 73, 2)
        t = light * (0.80 + 0.55 * (big - 0.5) + 0.60 * (mid_ - 0.5) + 0.25 * (c.fine - 0.5)) + 0.05 * (small - 0.5)
        rot = ss(0.50, 0.60, 0.6 * big + 0.4 * mid_)
        rgb = ramp(t * 0.95 * (1 - 0.28 * rot), LIT)
        rgb = mix(rgb, "RUST", rot * np.clip(light * 1.1, 0, 0.5) * (c.fine > 0.25))
        down = np.abs(th) * R
        wet = n3(np.stack([z, down, np.sign(th) * 7], -1), (0.05, 1.0, 1), 74, 2)
        rgb = mix(rgb, "TAR", ss(0.62, 0.75, wet) * 0.5)
        for x in lines:
            rgb = mix(rgb, "NEAR_BLACK", (np.abs(z - x) < 0.008) * 0.8)
            rgb = mix(rgb, "TAR", ((z - x) * np.sign(x - lamp[2]) > 0) * ss(0.06, 0.01, np.abs(z - x)) * 0.5)
        near, shade = np.full(th.shape, 9.0), np.full(th.shape, 9.0)
        for a, x, state in points:
            e, k = around(th - a) * R, z - x
            near = np.minimum(near, np.hypot(e, k))
            shade = np.minimum(shade, np.hypot(e, k - 0.022 * np.sign(x - lamp[2])))
        rgb = mix(rgb, "NEAR_BLACK", (shade < 0.022) * 0.75)
        rgb = mix(rgb, ramp(np.clip(light * 1.1, 0, 1), LIT), (near < 0.014) * 0.8)
        litter = ss(2.9, 3.7, down + 0.5 * (c.n(0.22, 75, 3) - 0.5))                                          # scale and dirt swept to the bottom
        return mix(rgb, ramp(np.clip(light * 0.9 * (0.5 + small), 0, 1), ["NEAR_BLACK", "SOOT", "WOOD_DARK", "DIRT"]), litter * 0.8)
    return f


def tacked(mid, R):
    """The plate that is only tacked on: newer, its own chalk, no holes drilled in the upper edge yet."""
    def f(c, rgb):
        th, z = polar(c, mid)
        arc = -np.abs(th) * R
        foot = np.hypot((z + 0.05) % 0.38 - 0.19, arc + 2.33)
        rgb = mix(rgb, "LEAD_GREY", (foot < 0.030) * (c.fine > 0.2) * 0.8)                                      # the tacks
        rgb = mix(rgb, "RUST", (np.abs((z + 0.05) % 0.38 - 0.19) < 0.012) * (arc < -2.25) * 0.5)
        m = words(z, arc, "3", (4.15, -1.86), 0.30, 0.030, 15) | words(z, arc, "НЕ ВАРЕН", (4.62, -1.62), 0.070, 0.014, 16)
        m |= (seg(z, arc, [(3.95, -2.05), (5.5, -2.02)]) < 0.006)
        m |= ((z + 0.02) % 0.115 < 0.030) & (np.abs(arc + 2.045) < 0.0065)
        return chalk(c, rgb, m)
    return f


def tube_plate(mid, holes, r, lamp=None):
    """The flue plate: rows of holes for the tubes, drawn circles, the biggest stain under the lowest row. lamp: seen from inside."""
    def f(c, rgb):
        x, y = c.P[..., 0] - mid[0], c.P[..., 1] - mid[1]
        near = np.minimum.reduce([np.hypot(x - a, y - b) for a, b in holes])
        if lamp:
            d = np.linalg.norm(c.P - np.array(lamp), axis=-1)
            light = 1.5 / (1 + (d / 1.6) ** 2.2)
            rgb = ramp(light * (0.9 + 0.7 * (c.n(0.3, 81, 3) - 0.5) + 0.35 * (c.fine - 0.5)), LIT)
            return mix(rgb, "NEAR_BLACK", (near < r) * 1.0)
        over = np.minimum.reduce([np.abs(x - a + 0.02 * (c.n(0.06, 82) - 0.5)) + 9.0 * ((y > b) | (y < b - 0.30)) for a, b in holes])
        rgb = mix(rgb, "RUST", (over < 0.015) * (c.n(0.10, 83) > 0.45) * 0.6)
        rgb = mix(rgb, "LEAD_GREY", ((near < r + 0.008) & (c.fine > 0.3)) * 0.6)
        rgb = chalk(c, rgb, (np.abs(np.hypot(x, y) - 1.06) < 0.006) | ((np.abs(x) < 0.005) & (np.abs(y) < 1.1)) | ((np.abs(y + 0.02) < 0.005) & (np.abs(x) < 1.1)), 0.6)
        rgb = chalk(c, rgb, words(-x, y, "46 ОТВ.", (-0.42, -1.00), 0.075, 0.014, 11))
        ring = np.abs(np.hypot(x, y) - 1.19)
        a = np.arctan2(x, y) * 1.19
        head = np.hypot(ring, (a + 0.062) % 0.124 - 0.062)
        rgb = mix(mix(rgb, "TAR", (head < 0.034) * 0.7), brown(c), (head < 0.021) * 0.9)
        return mix(rgb, "NEAR_BLACK", (near < r) * 1.0)
    return f


def spark(k):
    """A hole with the light behind it. k = how strong (0..1)."""
    def f(c, rgb):
        d = np.hypot(c.u - c.w / 2, c.v - c.h / 2) / (c.w / 2)
        rgb = np.broadcast_to(kit.col("STRAW" if k > 0.62 else "SAFETY_YELLOW_FADED"), c.u.shape + (3,)).copy()      # browner tones read pink when lit: a weak one is smaller
        return mix(rgb, "NEAR_BLACK", (d > 0.34 + 0.40 * k) * 1.0)
    return f


def rim(c, rgb):
    """The cut edge of a plate: torch-cut, a little brighter."""
    return mix(rgb, "LEAD_GREY", (c.n(0.05, 91) > 0.5) * (c.fine > 0.35) * 0.5)


# ================================================================ the loose course

def ring_out(mid, R, points, h):
    def f(c, rgb):
        th, y = polar(c, mid, "y")
        wet = n3(np.stack([th * R, y, 0 * y], -1), (0.05, 0.9, 1.0), 95, 2)
        top = ss(h - 0.6, h, y)
        rgb = mix(rgb, "WOOD_DARK", ss(0.58, 0.72, wet + 0.1 * top) * 0.6)
        rgb = mix(rgb, "RUST", ss(0.66, 0.74, wet) * (c.fine > 0.3) * 0.45)
        rgb = mix(rgb, "NEAR_BLACK", ((np.abs(around(th - 2.3)) * R < 0.007)) * 0.9)
        rgb = rivets(c, rgb, th, y, R, points)
        rgb = mix(rgb, "MUD", ss(0.34, 0.03, y + 0.25 * (c.n(0.16, 96, 3) - 0.5)) * 0.65)
        m = np.zeros(th.shape, bool)
        for a, s, b, size, seed in ((-0.95, "ОБЕЧ. 4", 0.62, 0.105, 21), (1.95, "ВЕРХ", 0.70, 0.12, 22), (-2.75, "К-7", 0.48, 0.17, 23)):
            e = around(th - a) * R                                 # seen from outside, +angle is to the reader's right
            m |= words(e, y, s, (0.0, b), size, 0.016, seed)
            if s == "ВЕРХ":
                m |= seg(e, y, [(-0.14, 0.62), (-0.14, 0.94)]) < 0.008
                m |= seg(e, y, [(-0.20, 0.86), (-0.14, 0.95), (-0.08, 0.86)]) < 0.008
        return chalk(c, rgb, m)
    return f


def ring_in(mid, R, points, h):
    def f(c, rgb):
        th, y = polar(c, mid, "y")
        rgb = rivets(c, rgb, th, y, R, points)
        rgb = mix(rgb, "NEAR_BLACK", ss(1.0, 0.0, y + 0.3 * (c.n(0.3, 97, 3) - 0.5)) * 0.65)
        return mix(rgb, "WHITEWASH_DARK", (np.abs(y - 0.23 - 0.05 * (c.n(0.4, 98) - 0.5)) < 0.008) * (c.fine > 0.4) * 0.35)   # water stood in it once
    return f


def sump(c, rgb):
    """What lies in the tub: dried mud, scale, a rag of paper."""
    rgb = ramp(0.45 + 0.9 * (c.n(0.14, 99, 3) - 0.5) + 0.3 * (c.fine - 0.5), ["NEAR_BLACK", "TAR", "MUD", "RUST", "DIRT"])
    return mix(rgb, "TAR", (np.abs(c.n(0.25, 100, 2) - 0.5) < 0.014) * 0.9)


# ================================================================ chains

def links(off):
    """A chain as one see-through strip: every second link from its flat side, the ones between edge on. Two crossed strips, off by one link."""
    def f(c, rgb):
        p = 0.060
        s = c.v / p + off
        odd = (np.floor(s) % 2).astype(bool)
        x, y = np.abs(c.u - c.w / 2), (s - np.floor(s) - 0.5) * p
        flat = np.abs(np.hypot(x, np.maximum(np.abs(y) - 0.016, 0) * 1.0) - 0.0175) < 0.0070
        edge = (x < 0.0075) & (np.abs(y) < 0.046)
        rgb = mix(mill(c, 0.05), "LEAD_GREY", (c.fine > 0.7) * 0.35)
        return rgb, np.where(odd, edge, flat).astype(float)
    return f


# ================================================================ rolls and hearth

def roll(c, rgb):
    """Ground steel: bright bands where plates went through, rust at the ends, grease at the necks."""
    x = c.P[..., 0]
    if c.face != "skin":
        return rgb
    b = ramp(0.5 + 0.6 * (c.n((0.06, 0.5, 0.5), 111, 2) - 0.5) + 0.25 * (c.fine - 0.5), ["GUARD_LENS_OFF", "LEAD_GREY", "FENCE_GREY", "SILICATE_DARK"])
    rgb = mix(rgb, b, ss(0.62, 0.48, c.n(0.22, 112, 3) + 0.25 * ss(0.75, 1.15, np.abs(x + 0.2))) * 0.85)
    return mix(rgb, "TAR", ss(0.95, 1.12, np.abs(x + 0.2)) * 0.6)


def bent_plate(c, rgb):
    """Fresh scale, white roll marks across it, one chalk line with the radius it should get."""
    y = c.v
    rgb = mix(rgb, "LEAD_GREY", (c.n((9.0, 0.03, 0.03), 115, 1) > 0.66) * (c.fine > 0.4) * 0.4)
    m = (np.abs(c.u - c.w * 0.5) < 0.006) | c.text("R 1300", c.w * 0.56, c.h * 0.16, 0.055, 0.012, 31, 0.03).astype(bool)
    return chalk(c, rgb, m, 0.8)


def housing(c, rgb):
    """The cast side frame: bolts, a grease run under the bearings."""
    x, y, z = c.P[..., 0], c.P[..., 1], c.P[..., 2]
    if c.face in ("+x", "-x", "+z"):
        rgb = mix(rgb, "TAR", ss(0.16, 0.02, np.abs(z - 0.6) + 0.10 * (c.n(0.06, 121, 2) - 0.5)) * ss(1.0, 0.6, y) * 0.6)
    return rgb


def gearbox(c, rgb):
    if c.face != "+z":
        return rgb
    for v, a in ((0.20, 0.9), (0.52, 0.8)):
        d = np.hypot(c.u - c.w * 0.5, c.v - v)
        rgb = mix(rgb, "COAL", (np.abs(d - 0.115) < 0.006) * 0.9)
        for i in range(6):
            q = np.hypot(c.u - c.w * 0.5 - 0.098 * np.cos(i * 1.047 + a), c.v - v - 0.098 * np.sin(i * 1.047 + a))
            rgb = mix(mix(rgb, "COAL", (q < 0.014) * 0.9), "LEAD_GREY", (q < 0.007) * 0.8)
    rgb = brushed(c, rgb, c.text("ВАЛЬЦЫ", 0.05, 0.70, 0.032, 0.010, 41, 0.02), "WHITEWASH_DARK", 0.85)
    return mix(rgb, "TAR", ss(0.55, 0.9, c.v + 0.2 * (c.n(0.07, 122, 2) - 0.5)) * 0.5)


def buttons(c, rgb):
    if c.face != "+z":
        return rgb
    rgb = mix(rgb, "TAR", ss(0.07, 0.02, np.abs(c.u - c.w / 2)) * 0.5)
    for v, col in ((0.045, "OIL_GREEN_DARK"), (0.095, "OXIDE_RED"), (0.145, "NEAR_BLACK")):
        rgb = mix(mix(rgb, "COAL", c.disc(c.w / 2, v, 0.021)), col, c.disc(c.w / 2, v, 0.014) * 0.95)
    return rgb


def ash(c, rgb):
    """Cold: grey ash, clinker, some coke at the rim, a few rivets nobody took out."""
    x, z = c.P[..., 0], c.P[..., 2] - c.P[..., 2].mean()
    d = np.hypot(x - np.median(x), z)
    rgb = ramp(0.55 + 0.8 * (c.n(0.05, 131, 3) - 0.5) + 0.35 * (c.fine - 0.5), ["SOOT", "CINDER", "LEAD_GREY", "SILICATE_DARK", "WHITEWASH_DARK"])
    coke = ss(0.15, 0.27, d + 0.12 * (c.n(0.05, 132, 2) - 0.5))
    rgb = mix(rgb, ramp(c.n(0.018, 133, 1), ["NEAR_BLACK", "COAL", "CINDER"]), coke * 0.95)
    return mix(rgb, "WOOD_DARK", (c.n(0.03, 134, 2) > 0.76) * (1 - coke) * 0.7)


def tin_top(c, rgb):
    """Rivets in a tin."""
    if c.face != "cap1":
        return rgb
    t = c.n(0.014, 141, 1)
    return mix(ramp(t, ["NEAR_BLACK", "WOOD_DARK", "RUST", "LEAD_GREY"]), "COAL", (np.hypot(c.u - c.w / 2, c.v - c.h / 2) > c.w * 0.44) * 0.8)


# ================================================================ lockers, walls, floor

def locker(k, left, right, leaves=(0, 1), pic=False, tape=False, card=""):
    """Doors of a locker like the annex's, with numbers, paper and dents of its own. leaves: which of the two are on this face."""
    def f(c, rgb):
        if c.face != "+z":
            return rgb
        two = len(leaves) == 2
        m = c.w / 2 - 0.012
        if two:
            rgb = mix(rgb, "COAL", ((np.abs(c.u - m) < 0.006) | (np.abs(c.v - 0.04) < 0.005) | (np.abs(c.v - c.h + 0.07) < 0.005)) * 0.95)
        for i, side in enumerate(leaves):
            u0 = (m if i else 0.0) + 0.09
            for v0 in (0.16, c.h - (0.36 if two else 0.30)):
                for j in range(4):
                    v = v0 + 0.036 * j
                    rgb = mix(rgb, "COAL", c.rect(u0, v, u0 + 0.20, v + 0.013) * 0.95)
                    rgb = mix(rgb, "SILICATE", c.rect(u0, v + 0.013, u0 + 0.20, v + 0.020) * 0.5)
            n = (left, right)[side]
            rgb = brushed(c, rgb, c.text(n, u0 + 0.10 - 0.045 * len(n), 0.40 + 0.02 * side, 0.070, 0.016, 60 + k + side, 0.03), "PLASTER", 0.70 + 0.12 * ((k + side) % 2))
            rgb = annex.hands(c, rgb, u0 + (0.24 if side == 0 else -0.02), 0.90 + 0.06 * side, 0.16)
        if pic:                                                    # where a sheet was glued: a pale square, its corners left
            u0 = 0.11
            box = c.rect(u0, 0.66, u0 + 0.17, 0.90, 0.004)
            rgb = mix(rgb, "TILE_GREEN_GREY", box * (c.fine > 0.2) * 0.6)
            for a, b in ((0, 0), (1, 0), (0, 1)):
                rgb = mix(rgb, "WALLPAPER_LIGHT", box * (np.abs(c.u - u0 - a * 0.17) + np.abs(c.v - 0.66 - b * 0.24) < 0.05) * 0.9)
        if card:                                                   # a name card in its little frame
            u0 = m + 0.12
            rgb = mix(rgb, "COAL", c.rect(u0 - 0.008, 0.56, u0 + 0.158, 0.632) * 0.9)
            rgb = mix(rgb, ramp(c.n(0.04, 151), ["WALLPAPER_DARK", "WALLPAPER"]), c.rect(u0, 0.568, u0 + 0.15, 0.624) * 0.95)
            rgb = mix(rgb, "GUARD_OLD_COAT_DARK", c.text(card, u0 + 0.012, 0.580, 0.018, 0.006, 9, 0.03) * 0.9)
        if tape:
            rgb = mix(rgb, "WALLPAPER_DARK", c.strokes([[(0.07, 1.06), (0.30, 1.13)], [(0.08, 1.14), (0.29, 1.05)]], 0.030) * 0.8)
        return annex.scratches(c, rgb, 0.27 + 0.1 * (k % 2), 1.02, 0.09, 10, 17 + k)
    return f


def lining(side, seed):
    """The walls of a small room, like the control room's (depot_power_paint.wall), each room its own stains. The partition behind is bare
    pale plaster, which would glare through the holes: here they are painted too, as the grey render under the coats."""
    def f(c, rgb):
        c.P = c.P + np.array([37.0 * seed, 0.0, 53.0 * seed])
        rgb, keep = power.wall(c, side)
        raw = ramp(0.45 + 0.7 * (c.n(0.14, 161, 3) - 0.5) + 0.3 * (c.fine - 0.5), ["TAR", "MORTAR_DARK", "CONCRETE_DARK", "MORTAR_GREY"])
        return np.where((keep > 0.5)[..., None], rgb, raw)
    return f


def soot(names, seed, reach=0.72):
    """A stain with a ragged rim and no holes in it."""
    def f(c, rgb):
        q = np.hypot((c.u / c.w - 0.5) * 2, (c.v / c.h - 0.5) * 2) + 0.95 * (c.n(0.35, seed, 3) - 0.5) + 0.22 * (c.n(0.06, seed + 1, 2) - 0.5)
        rgb = ramp(0.45 + 0.9 * (c.n(0.13, seed + 2, 3) - 0.5) + 0.3 * (c.fine - 0.5), names)
        return rgb, ((q < reach) & ((q < reach - 0.16) | (c.fine > 0.45))).astype(float)
    return f


def chalk_floor(shapes, seed):
    """Chalk drawn on the concrete, half scuffed off. shapes(x, z) -> mask."""
    def f(c, rgb):
        m = shapes(c.P[..., 0], c.P[..., 2])
        keep = 0.6 * c.n(0.35, seed, 3) + 0.4 * c.n(0.03, seed + 1, 1) < 0.56
        return ramp(c.fine, ["SILICATE_LIGHT", "WHITEWASH_DARK", "WHITEWASH_LIGHT"]), (m & keep).astype(float)
    return f


def crumbs(names, seed, share=0.10):
    """Slag and scale: single grains, thick in the middle, none at the rim."""
    def f(c, rgb):
        d = np.hypot((c.u / c.w - 0.5) * 2, (c.v / c.h - 0.5) * 2) + 0.5 * (c.n(0.25, seed, 3) - 0.5)
        m = c.n(0.030, seed + 1, 1) > 0.62 + 0.38 * np.clip(d, 0, 1) - share
        return ramp(c.n(0.020, seed + 2, 1), names), (m & (d < 0.95)).astype(float)
    return f


def cut_out(pts):
    """A piece of plate with this outline (0..1 of the quad)."""
    def f(c, rgb):
        m = c.poly([(a * c.w, b * c.h) for a, b in pts])
        edge = m * (1 - np.minimum.reduce([np.roll(m, s, ax) for s in (-2, 2) for ax in (0, 1)]))
        return mix(mill(c, 0.03), "LEAD_GREY", edge * 0.7), m
    return f
