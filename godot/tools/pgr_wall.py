"""The cowshed wall of the farm sample (#854), painted as ONE picture for the whole 12.8 x 3.2 m: silicate brick, what it was patched with, and
what thirty winters did to it. Every number of where things are comes from data/pgr/sample.json "wall".

Real detail: the brick faces, cement and stains take their light and dark from pictures already in this repo that were baked from our own photos
(textures/photo/hall_plaster_pale, hall_cast_base, wall_masks: see bake_photo_hall.py and bake_photo_wall.py). Colours: the palette only.
"""
import os
import numpy as np
from PIL import Image, ImageDraw
from cellar_props_kit import LETTERS, PAL, _hash, mix, n3, ramp, ss
from bake_cellar_wall import blur, load, lum, resize

PHOTO = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "textures", "photo")
SS = 2
OLD = "SOOT CINDER SILICATE_DARK MORTAR_GREY SILICATE WHITEWASH_DARK SILICATE_LIGHT PLASTER".split()
# The palette's only dull brown-reds, as on the depot's brick walls (bake_photo_wall.py); the kit skips skin colours, so they get a name of their own here.
PAL.update(BRICK_DULL=PAL["GUARD_SKIN_DRIED_SHADE"], BRICK_DULL_LIGHT=PAL["GUARD_SKIN_DRIED"])
RED = "SOOT BRICK_SOOT BRICK_SOOT BRICK_DARK BRICK_DULL BRICK_RED BRICK_DULL_LIGHT".split()
GREY = "TAR CINDER CONCRETE_DARK SILICATE_DARK CONCRETE CONCRETE_LIGHT".split()


class Pic:
    """A picture w x h px at ppm texels per metre, painted at twice the size. X, Y = metres of every texel (Y down the picture unless flipped)."""

    def __init__(self, w, h, ppm, x0, y_top, seed, up=True):
        self.w, self.h, self.ppm = w, h, ppm
        self.k = ppm * SS
        x = x0 + (np.arange(w * SS) + 0.5) / self.k
        y = (np.arange(h * SS) + 0.5) / self.k
        self.X, self.Y = np.meshgrid(x, y_top - y if up else y_top + y)
        self.x0, self.y_top, self.up, self.seed = x0, y_top, up, seed
        self.r = np.random.default_rng(seed)
        self.fine = np.kron(self.r.random((h, w)), np.ones((SS, SS)))        # grain in whole texels of the finished picture
        self.rgb = np.zeros(self.X.shape + (3,))

    def n(self, cx, cy=None, seed=0, octaves=3):
        P = np.dstack([self.X, self.Y, np.zeros_like(self.X)])
        return n3(P, (cx, cy or cx, 1.0), self.seed + seed, octaves)

    def photo(self, name, chan=None, size_m=8.0, turn=0.0, crop=None):
        """Light and dark of a baked photo picture against its surroundings, laid on at size_m per picture (chan = one mask channel as it is)."""
        a = load(PHOTO, name + ".png")
        a = lum(a) if chan is None else a[..., chan]
        if crop:
            a = a[crop[1]:crop[3], crop[0]:crop[2]]
        if chan is None:
            d = a - blur(a, 24)
            a = d / max(d.std(), 1e-6)
        H, W = a.shape
        c, s = np.cos(turn), np.sin(turn)
        u, v = self.X * c + self.Y * s, self.Y * c - self.X * s
        return a[(v / size_m * H).astype(int) % H, (u / size_m * W).astype(int) % W]

    def px(self, x, y):
        return ((x - self.x0) * self.k, ((self.y_top - y) if self.up else (y - self.y_top)) * self.k)

    def lines(self, lines, width):
        im = Image.new("L", (self.X.shape[1], self.X.shape[0]), 0)
        d = ImageDraw.Draw(im)
        for ln in lines:
            d.line([self.px(*p) for p in ln], fill=255, width=max(1, int(round(width * self.k))), joint="curve")
        return np.asarray(im, float) / 255

    def crack(self, a, b, wander=0.06, step=0.05, seed=0):
        """A ragged line from a to b."""
        r = np.random.default_rng(self.seed + seed)
        a, b = np.array(a, float), np.array(b, float)
        n = max(int(np.linalg.norm(b - a) / step), 2)
        q = (b - a) / max(np.linalg.norm(b - a), 1e-6)
        side, off, pts = np.array([-q[1], q[0]]), 0.0, []
        for i in range(n + 1):
            off = off * 0.86 + r.normal(0, wander * 0.5)
            pts.append(tuple(a + (b - a) * i / n + side * off * np.sqrt(abs(np.sin(np.pi * i / n)))))
        return pts

    def done(self):
        sm = resize(np.clip(self.rgb, 0, 1), self.w, self.h, Image.BOX)
        l = lum(sm)
        return np.clip(sm * (1 + 0.55 * (l - blur(l, 1)) / np.maximum(l, 0.1))[..., None], 0, 1)


def bond(X, Y, L, H, joint, seed, wob=0.0):
    """Courses of bricks: how deep inside its brick each texel is (0 = joint), and the brick's number, its centre and place in it (0..1)."""
    c = np.floor(Y / H)
    rnd = lambda k: _hash(c, np.zeros_like(c), np.full_like(c, k), seed)
    head = (np.mod(c, 6) == 5)                                              # every sixth course lies across
    l = np.where(head, L * 0.5, L)
    off = np.where(np.mod(c, 2) == 0, 0.0, 0.5) * l + (rnd(1) - 0.5) * wob
    q = (X + off) / l
    b = np.floor(q)
    fx, fy = (q - b) * l, Y - c * H
    d = np.minimum(np.minimum(fx, l - fx), np.minimum(fy, H - fy)) - joint * 0.5
    cx = (b + 0.5) * l - off
    return dict(d=d, id=(b, c), cx=cx, cy=(c + 0.5) * H, fx=fx / l, fy=fy / H, rnd=lambda k: _hash(b, c, np.full_like(b, k), seed))


def inside(cx, cy, boxes, grow=0.0):
    m = np.zeros(cx.shape, bool)
    for x0, y0, x1, y1 in boxes:
        m |= (cx > x0 - grow) & (cx < x1 + grow) & (cy > y0 - grow) & (cy < y1 + grow)
    return m


def laid(p, b, names, tone, spread, grit, chip=0.0):
    """Faces of bricks: each with its own shade, a lit upper edge, a dark lower one, broken corners."""
    face = p.photo("hall_plaster_pale", size_m=3.1) * 0.55 + p.photo("hall_cast_base", size_m=2.3, turn=1.57) * 0.45
    t = tone + spread * (b["rnd"](3) - 0.5) + grit * face + 0.10 * (p.fine - 0.5)
    odd = b["rnd"](4)
    t = t - 0.20 * (odd > 0.93) + 0.10 * (odd < 0.05)                       # a few burnt or wet ones, a few pale
    t = t + 0.07 * (b["fy"] > 0.80) - 0.10 * (b["fy"] < 0.20)
    rgb = ramp(t, names)
    nick = p.n(0.05, seed=31, octaves=2)
    keep = b["d"] - chip * ss(0.64, 0.84, nick) * 0.030
    return rgb, keep


# What the sample's wall has at fixed places. A longer wall (#856, bake_pgr_farm.py) brings its own lists in cfg["wall"] under the same names.
SAMPLE = dict(
    holes=[(-0.98, 2.78, -0.62, 2.98), (5.05, 2.62, 5.32, 2.98)],               # a few bricks fell out here: x0, y0, x1, y1
    spalls=[(2.35, 2.59, 0.42, 0.085), (3.95, 2.57, 0.20, 0.06)],               # concrete burst off its steel: x, y, half width, half height
    cracks=[((1.42, 2.76), (0.35, 3.2), 0.013), ((-2.42, 2.45), (-2.95, 3.2), 0.011), ((-4.75, 1.66), (-4.35, 0.36), 0.013),
            ((-1.30, 1.66), (-0.62, 0.42), 0.011), ((4.62, 2.8), (5.25, 3.2), 0.010), ((-5.85, 2.42), (-6.2, 3.2), 0.009)],
    ends=(-6.3, 6.3))                                                           # patches that reach past these run on to the end of the wall


def wall(cfg):
    """The picture (two halves on top of each other). A wall with "px" (its width in texels) comes back whole."""
    w = cfg["wall"]
    has = lambda k: w.get(k, SAMPLE[k])
    p = Pic(w.get("px", 1024), 256, 80, w["x0"], w["h"], cfg["seed"])
    X, Y, r = p.X, p.Y, p.r
    mortar = ramp(0.40 + 0.5 * (p.n(0.4, seed=1) - 0.5) + 0.25 * (p.fine - 0.5), "SOOT MORTAR_DARK CINDER CONCRETE_DARK SILICATE_DARK".split())

    # ---- the wall as it was built: silicate brick, laid fast, joints not struck
    b = bond(X, Y, 0.2625, 0.10, 0.014, 11, 0.02)
    big, mid = p.n(2.4, 1.3, seed=2), p.n(0.55, seed=3)
    rgb, keep = laid(p, b, OLD, 0.62 + 0.42 * (big - 0.5) + 0.26 * (mid - 0.5), 0.24, 0.050, 0.8)
    # frost has blown the faces off whole bricks, in patches: most just above the plinth and under the eaves
    frost = p.n(0.9, 0.5, seed=4) + 0.16 * ss(0.95, 0.4, Y) + 0.10 * ss(2.6, 3.1, Y)
    gone = (b["rnd"](7) < ss(0.56, 0.86, frost) * 0.75) & (b["d"] > 0)
    bed = ramp(0.36 + 0.32 * (p.n(0.05, seed=5) - 0.5) + 0.2 * (p.fine - 0.5), "SOOT CINDER CONCRETE_DARK SILICATE_DARK SILICATE".split())
    rgb = np.where(gone[..., None], bed * (0.72 + 0.5 * (b["fy"] < 0.22) - 0.25 * (b["fy"] > 0.72))[..., None], rgb)
    rgb = np.where((keep > 0)[..., None], rgb, mortar)
    hole = (b["rnd"](8) < 0.010) & (Y > 1.0) & (b["d"] > -0.004)                 # fell out altogether
    hole |= inside(b["cx"], b["cy"], has("holes")) & (b["d"] > -0.004)
    rgb = np.where(hole[..., None], PAL["COAL"] * (0.7 + 0.5 * p.fine[..., None]), rgb)

    # ---- cement render that is left in places, over the brick
    q = np.zeros_like(X)
    for x0, y0, x1, y1 in w["render"]:
        d = np.minimum(np.minimum(X - x0, x1 - X), np.minimum(Y - y0, y1 - Y))
        q = np.maximum(q, ss(-0.05, 0.30, d) * 0.55 + 0.75 * (p.n(0.30, seed=6) - 0.22))
    on = q > 0.52
    skin = ramp(0.55 + 0.5 * (p.n(0.35, seed=7) - 0.5) + 0.07 * p.photo("hall_plaster_pale", size_m=5.0) + 0.1 * (p.fine - 0.5), GREY)
    rgb = np.where(on[..., None], skin, rgb)
    lip = on & ~np.roll(on, -SS, 0)
    rgb = np.where(lip[..., None], PAL["SOOT"], rgb)

    # ---- patches: where a wall was knocked through and closed with what there was
    teeth = 0.13
    def patch(rgb, boxes, bb, names, tone, spread, grit, seed, smear):
        jag = (_hash(np.floor(Y / 0.10), np.zeros_like(Y), np.zeros_like(Y), seed) - 0.5) * 2 * teeth     # the edge follows the old courses in steps
        m = np.zeros(X.shape, bool)
        for x0, y0, x1, y1 in boxes:
            m |= (X > x0 + jag * (has("ends")[0] < x0 < has("ends")[1])) & (X < x1 - jag * (has("ends")[0] < x1 < has("ends")[1])) & (Y > y0) & (Y < y1 - 0.5 * np.abs(jag) * (y1 < 3.1))
        near = blur(m.astype(float), int(0.055 * p.k))
        sm = (near > 0.16 + 0.60 * p.n(0.16, seed=seed)) & ~m
        slop = ramp(0.60 + 0.5 * (p.n(0.09, seed=seed + 1) - 0.5) + 0.2 * (p.fine - 0.5), GREY)
        rgb = np.where(sm[..., None], slop * 0.92, rgb)                          # mortar smeared over the old bricks round it
        f, keep = laid(p, bb, names, tone, spread, grit, 0.7)
        thick = keep - smear * ss(0.45, 0.75, p.n(0.12, seed=seed + 2)) * 0.02
        f = np.where((thick > 0)[..., None], f, slop * 0.85)
        ooze = (thick > 0) & (bb["fy"] > 0.70) & (p.n(0.07, seed=seed + 3) > 0.62)     # it ran out of the joints and nobody wiped it
        f = np.where(ooze[..., None], slop * 0.95, f)
        return np.where(m[..., None], f, rgb), m
    tilt = X * 0.012
    bl = bond(X + 0.11, Y - 0.36 + tilt, 0.40, 0.20, 0.022, 41, 0.10)
    rgb, m1 = patch(rgb, w["blocks"], bl, GREY, 0.56, 0.16, 0.060, 61, 0.6)
    rr = bond(X + 0.03, Y - tilt * 0.8, 0.262, 0.077, 0.013, 21, 0.10)
    rgb, m2 = patch(rgb, w["red"], rr, RED, 0.58 + 0.3 * (mid - 0.5), 0.36, 0.060, 71, 1.0)
    dull = m2 & (rgb[..., 0] > rgb[..., 2] * 1.35)
    rgb = mix(rgb, "CONCRETE_DARK", dull * (0.04 + 0.30 * ss(0.45, 0.8, p.n(0.22, seed=79))))     # lime dust and years: no fresh red

    # ---- lintels and sills: cast concrete, a rusty bar showing
    cast = ramp(0.60 + 0.07 * p.photo("hall_cast_base", size_m=6.0) + 0.45 * (p.n(0.5, 0.2, seed=8) - 0.5) + 0.12 * (p.fine - 0.5), GREY)
    gates = w["gates"] if "gates" in w else [w["gate"]]
    beams = [(g["x0"] - 0.28, g["h"], g["x1"] + 0.28, g["h"] + g["lintel"]) for g in gates]
    for i, o in enumerate(w["windows"]):
        beams.append((o["x"] - o["w"] / 2 - 0.16, o["y"] + o["h"], o["x"] + o["w"] / 2 + 0.14, o["y"] + o["h"] + 0.13))
        beams.append((o["x"] - o["w"] / 2 - 0.07, o["y"] - 0.07, o["x"] + o["w"] / 2 + 0.06, o["y"]))
    for i, (x0, y0, x1, y1) in enumerate(beams):
        e = 0.012 * (p.n(0.06, seed=80 + i) - 0.5) * 2
        m = (X > x0 + e) & (X < x1 + e) & (Y > y0 + e) & (Y < y1 + e)
        rgb = np.where(m[..., None], cast, rgb)
        rgb = mix(rgb, "SOOT", (m & (Y < y0 + 0.014 + e)) * 0.75 + (~m & (X > x0) & (X < x1) & (Y < y0) & (Y > y0 - 0.025)) * 0.55)
        rgb = mix(rgb, "CONCRETE_LIGHT", (m & (Y > y1 - 0.016)) * 0.5)
    def spalled(cx, cy, rx, ry, seed):                                       # the cover has burst off the reinforcement
        d = np.hypot((X - cx) / rx, (Y - cy) / ry) + 0.7 * (p.n(0.10, seed=seed) - 0.5)
        a = mix(rgb, "CINDER", (d < 1) * 0.85)
        a = mix(a, "SOOT", ((d < 1) & (np.roll(d, SS * 2, 0) >= 1)) * 0.9)
        bar = (d < 1) & (np.abs(Y - cy + 0.01) < 0.011)
        return np.where(bar[..., None], ramp(p.fine, ["RUST", "RUST_BRIGHT"]), a)
    for i, q in enumerate(has("spalls")):
        rgb = spalled(*q, 91 + i)

    # ---- plinth: rammed concrete with stones in it
    pl = w["plinth"]
    stone = p.n(0.045, 0.035, seed=9, octaves=1)
    base = ramp(0.46 + 0.07 * p.photo("hall_cast_base", size_m=4.0) + 0.4 * (p.n(0.6, 0.2, seed=10) - 0.5) + 0.12 * (p.fine - 0.5), GREY)
    worn = p.n(0.5, 0.16, seed=12) > 0.60
    base = np.where((worn & (stone > 0.60))[..., None], base * 1.18, np.where((worn & (stone < 0.36))[..., None], base * 0.62, base))
    rgb = np.where((Y < pl)[..., None], base, rgb)
    rgb = mix(rgb, "SOOT", ((Y >= pl) & (Y < pl + 0.018)) * 0.6)

    # ---- the farm's number, brushed on in red lead and half gone
    nr = w.get("number", dict(text="", x=0, y=0, size=1))
    ink = []
    for i, ch in enumerate(nr["text"]):
        for ln in LETTERS[ch]:
            ink.append([(nr["x"] + (i * 1.28 + a) * nr["size"], nr["y"] - (1.4 - c2) * nr["size"] + 0.02 * a) for a, c2 in ln])
    m = p.lines(ink, 0.085)
    rgb = mix(rgb, "BRICK_DARK", m * ss(0.66, 0.50, p.n(0.10, 0.16, seed=13) * 0.7 + 0.3 * p.fine) * 0.9)

    # ---- cracks: the corner of the gate and of the windows let go first
    for i, (a, z, wd) in enumerate(has("cracks")):
        pts = p.crack(a, z, 0.05, 0.05, 100 + i)
        stair = [(x, np.floor(y / 0.10) * 0.10 if k % 2 else np.ceil(y / 0.10) * 0.10) for k, (x, y) in enumerate(pts)]  # along the joints
        m = p.lines([stair], wd)
        rgb = mix(rgb, "COAL", m * 0.95)
        rgb = mix(rgb, "SILICATE_LIGHT", np.clip(np.roll(m, SS, 1) - m, 0, 1) * 0.35)

    # ---- weather, over the whole wall by what stands there
    stain = 0.55 * p.photo("wall_masks", 0, 7.7) + 0.45 * p.photo("wall_masks", 0, 3.3, 0.35)
    run = 0.55 * p.photo("wall_masks", 1, 5.3) + 0.45 * p.photo("wall_masks", 1, 2.05)
    grain = p.photo("wall_masks", 2, 512 / 80.0)
    hard = lambda t, lo=0.5, rag=0.35: (t + (grain - 0.5) * rag > lo).astype(float)
    rgb = rgb * (1 - 0.30 * ss(0.50, 0.85, stain))[..., None]
    below = 3.1 - Y
    drip = ss(0.52, 0.80, run) * ss(1.9 * (0.35 + stain), 0.2, below)
    rgb = mix(rgb, "TAR", hard(drip, 0.42) * 0.50)
    rgb = mix(rgb, "TAR", hard(drip, 0.72) * 0.45)
    rgb = mix(rgb, "SOOT", ss(0.55, 0.0, below + 0.5 * (stain - 0.5)) * 0.62)
    for miss in w["wet"] if "wet" in w else [w["x0"] + (cfg["roof"]["missing"][0] + 0.5) * cfg["roof"]["sheetW"]]:             # no roof sheet here: the rain runs straight down the wall
        wet = ss(0.85, 0.15, np.abs(X - miss) + 0.5 * (run - 0.5) + 0.12 * below * (stain - 0.4))
        rgb = mix(rgb, "GAS_BOTTLE_GREEN", hard(wet, 0.62) * 0.26)
        rgb = mix(rgb, "FLOOR_DARK", hard(wet * run, 0.55) * 0.50)
    for o in w["windows"] + [dict(x=(g["x0"] + g["x1"]) / 2, w=g["x1"] - g["x0"] + 0.4, y=g["h"], h=0) for g in gates]:       # off the ends of every sill
        s = 0.55 + 0.9 * stain
        for e in (-1, 1):
            d = np.abs(X - o["x"] - e * (o["w"] / 2 - 0.02) + 0.05 * (p.n(0.05, 0.5, seed=14) - 0.5))
            t = ss(0.11, 0.0, d) * ss(s, 0.0, o["y"] - 0.07 - Y) * (Y < o["y"] - 0.05)
            rgb = mix(rgb, "TAR", hard(t, 0.42) * 0.55)
        t = ss(0.45, 0.8, run) * (np.abs(X - o["x"]) < o["w"] / 2) * ss(s * 0.7, 0.0, o["y"] - 0.07 - Y) * (Y < o["y"] - 0.05)
        rgb = mix(rgb, "CINDER", hard(t, 0.45) * 0.50)
    # wet foot: green and black climb out of the ground, a line of salt above them
    rise = 0.62 + 0.9 * (stain - 0.4) + 0.25 * np.sin(X * 0.9 + 1.0)
    foot = ss(rise + 0.12, rise * 0.25, Y)
    rgb = rgb * (1 - 0.34 * foot)[..., None]
    alga = p.n(0.16, seed=15)
    rgb = mix(rgb, ramp(alga, "GRASS_DARK GAS_BOTTLE_GREEN MOSS MOSS_LIGHT".split()), hard(foot * 0.9 + 0.55 * (alga - 0.5), 0.55, 0.5) * 0.52)
    rgb = mix(rgb, "TAR", hard(foot + 0.7 * (p.n(0.10, 0.07, seed=16) - 0.5), 0.92, 0.6) * 0.62)
    salt = np.exp(-((Y - rise - 0.10) / 0.055) ** 2) * ss(0.48, 0.70, p.n(0.35, seed=17))
    rgb = mix(rgb, "WHITEWASH_LIGHT", hard(salt * (0.5 + 0.8 * p.n(0.09, seed=20)), 0.62, 0.9) * (salt > 0.3) * 0.32)
    # muck thrown up by hooves, tyres and the shovel: thick round the gate
    near = 0.0 * X
    for x in w["muck"] if "muck" in w else [2.4]:
        near = np.maximum(near, ss(2.6, 0.3, np.abs(X - x) - 0.9))
    clods = p.n(0.045, 0.06, seed=18, octaves=2)
    muck = ss(0.15 + 0.75 * near, 0.0, Y) * 0.9 + 0.55 * (clods - 0.5)
    rgb = mix(rgb, ramp(p.fine, ["MUD", "WOOD_DARK"]), hard(muck, 0.42, 0.4) * 0.88)
    rgb = mix(rgb, "MUD", ((clods + 0.25 * p.n(0.5, seed=21) > 1.00 - 0.06 * near + 0.16 * Y) & (Y < 0.35 + 1.1 * near)) * 0.75)
    # cement and lime dribbled from the gate jamb, bird droppings under the rail
    rgb = mix(rgb, "WHITEWASH_LIGHT", ((p.n(0.035, 0.30, seed=19, octaves=1) > 0.87) & (Y > 1.2) & (stain > 0.55)) * 0.28)
    p.rgb = rgb * 1.03
    a = p.done()
    return (a if "px" in w else np.vstack([a[:, :512], a[:, 512:]])), p


def side(cfg):
    """The two short ends, 6.4 m wide each: the same brick, no openings. Only seen at a slant."""
    out = []
    for i in range(2):
        p = Pic(512, 256, 80, 20.0 + 9 * i, cfg["wall"]["h"], cfg["seed"] + 5 + i)
        X, Y = p.X, p.Y
        b = bond(X, Y, 0.2625, 0.10, 0.014, 13 + i, 0.02)
        rgb, keep = laid(p, b, OLD, 0.60 + 0.3 * (p.n(1.8, 1.1, seed=2) - 0.5), 0.17, 0.045, 1.0)
        gone = b["rnd"](7) < ss(0.55, 0.85, p.n(0.9, 0.5, seed=4) + 0.2 * ss(1.0, 0.4, Y)) * 0.7
        rgb = np.where(gone[..., None], rgb * 0.55, rgb)
        mortar = ramp(0.40 + 0.5 * (p.n(0.4, seed=1) - 0.5) + 0.25 * (p.fine - 0.5), "SOOT MORTAR_DARK CINDER CONCRETE_DARK".split())
        rgb = np.where((keep > 0)[..., None], rgb, mortar)
        stain, run = p.photo("wall_masks", 0, 6.1), p.photo("wall_masks", 1, 3.7)
        g = p.fine
        rgb = mix(rgb, "TAR", ((ss(0.5, 0.8, run) * ss(2.4 * (0.3 + stain), 0.2, 3.1 - Y) + 0.3 * (g - 0.5)) > 0.45) * 0.5)
        rise = 0.7 + 0.9 * (stain - 0.4)
        foot = ss(rise + 0.12, rise * 0.25, Y)
        rgb = rgb * (1 - 0.36 * foot)[..., None]
        rgb = mix(rgb, ramp(p.n(0.16, seed=15), "GRASS_DARK GAS_BOTTLE_GREEN MOSS".split()), (foot + 0.6 * (p.n(0.16, seed=16) - 0.5) + 0.4 * (g - 0.5) > 0.6) * 0.55)
        rgb = mix(rgb, "MUD", (ss(0.3, 0.0, Y) + 0.5 * (p.n(0.05, seed=18) - 0.5) > 0.5) * 0.8)
        p.rgb = rgb
        out.append(p.done())
    return np.vstack(out)
