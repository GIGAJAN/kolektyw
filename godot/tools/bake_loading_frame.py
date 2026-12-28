# The welded scrap frame round the loading screen picture (#1172).
#   python godot/tools/bake_loading_frame.py [folder for previews]
# Writes godot/materials/loading/frame_{top,bottom,left,right,tl,tr,bl,br}.png: four long bars laid from their middle
# outwards, four corner offcuts that cover the joints. Every pixel is one palette colour or fully clear, so it scales
# as hard pixels. Numbers: data/loading_frame.json. With a folder it also lays the frame over depot6.png in three
# window shapes, 2x. Painted as a height map lit from above, so beads, bolts and bent edges agree about the light.
import json
import re
import sys
import zlib
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "materials/loading"
CFG = json.loads((ROOT / "data/loading_frame.json").read_text(encoding="utf-8"))
BAYER = (np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) + 0.5) / 16  # as in retro.gdshader
PAL = {n: tuple(int(h[i:i + 2], 16) for i in (0, 2, 4)) for n, h in
       re.findall(r'const (\w+) := Color\("#(\w{6})"\)', (ROOT / "scripts/palette.gd").read_text(encoding="utf-8"))}
MATS = ["steel", "rust", "green", "weld", "copper"]
STEEL, RUST, GREEN, WELD, COPPER = range(5)


def noise(x, y, seed):
    def h(i, j):
        n = (i.astype(np.int64) * 374761393 + j.astype(np.int64) * 668265263 + seed * 144269) & 0xFFFFFFFF
        n = ((n ^ (n >> 13)) * 1274126177) & 0xFFFFFFFF
        return ((n ^ (n >> 16)) & 0xFFFF) / 65535
    x, y = np.broadcast_arrays(np.asarray(x, float), np.asarray(y, float))
    i, j = np.floor(x), np.floor(y)
    u, v = x - i, y - j
    u, v = u * u * (3 - 2 * u), v * v * (3 - 2 * v)
    return (h(i, j) * (1 - u) + h(i + 1, j) * u) * (1 - v) + (h(i, j + 1) * (1 - u) + h(i + 1, j + 1) * u) * v


def fbm(x, y, seed, octaves=3):
    return sum(noise(x * 2 ** o, y * 2 ** o, seed + o) * 0.5 ** o for o in range(octaves)) / (2 - 0.5 ** (octaves - 1))


class Piece:
    """One PNG: a height map, a material and a tone per pixel, all in screen directions (down is down)."""

    def __init__(self, name, w, h):
        self.name, self.w, self.h = name, w, h
        self.seed = CFG["seed"] + zlib.crc32(name.encode()) % 9973
        self.rng = np.random.default_rng(self.seed)
        self.x, self.y = np.meshgrid(np.arange(w) + 0.5, np.arange(h) + 0.5)
        self.on = np.zeros((h, w), bool)
        self.z = np.zeros((h, w))
        self.edge = np.full((h, w), 99.0)   # pixels to the nearest worn edge
        self.tone = np.zeros((h, w))
        self.paint = np.zeros((h, w))       # how much green is left here
        self.rust = np.zeros((h, w))
        self.fixed = np.full((h, w), -1)    # beads, bolts, wire: material on top of the bar's own

    def bar(self, sel, s, t, width, shape, green, tone, lift=0.0, rust=0.0):
        """sel = where this length lies, s along it, t in from the window's edge."""
        width = width + (noise(s / 37, 0.5, self.seed + 3) - 0.5) * 2.6 - (noise(s / 7, 3.5, self.seed + 4) > 0.8) * 1.0
        on = sel & (t < width)
        d = width - t
        z = np.full(t.shape, 4.0) + lift
        if shape == "angle_out":    # the standing leg at the window's edge
            z = np.where(t < 3.4, 7.5, z) + lift
        elif shape == "angle_in":   # the standing leg along the picture
            z = np.where(d < 3.4, 7.0, z) + lift
        z = z - np.clip(1.6 - d, 0, 2) * 1.1 * noise(s / 11, 7.5, self.seed + 7)   # unevenly: the edge is worn round
        # Old steel is dented and pitted, never flat.
        z = z + (fbm(s / 23, t / 11, self.seed + 5) - 0.5) * 3.2 - (fbm(s / 3.1, t / 2.7, self.seed + 6, 2) > 0.74) * 0.7
        self.on |= on
        self.z = np.where(on, z, self.z)
        leg = np.abs(t - 3.4) if shape == "angle_out" else np.abs(d - 3.4) if shape == "angle_in" else 99
        self.edge = np.where(on, np.minimum(d, leg), self.edge)
        self.tone = np.where(on, tone, self.tone)
        self.paint = np.where(on, green, self.paint)
        self.rust = np.where(on, np.clip(1 - d / 3.0, 0, 1) * 0.1 + rust, self.rust)

    def dome(self, cx, cy, r, high, mat, squash=1.0):
        q = ((self.x - cx) ** 2 + ((self.y - cy) * squash) ** 2) / (r * r)
        hit = q < 1
        base = self.z[hit].mean() if hit.any() else 0
        self.z = np.where(hit, base * 0.5 + self.z * 0.5 + high * np.sqrt(np.clip(1 - q, 0, 1)), self.z)
        self.fixed = np.where(hit, mat, self.fixed)
        self.tone = np.where(hit, 0, self.tone)
        self.on |= hit

    def bead(self, a, b, r=2.6, keep=None):
        """A lumpy weld laid by an unsteady hand: overlapping drops, burnt and rusty steel round it."""
        a, b = np.array(a, float), np.array(b, float)
        long = max(np.hypot(*(b - a)), 1)
        side = np.array([-(b - a)[1], (b - a)[0]]) / long
        k = 0.0
        while k <= long:
            p = a + (b - a) * k / long + side * self.rng.normal(0, 0.55)
            rr = r * self.rng.uniform(0.75, 1.3)
            near = np.clip(1 - np.hypot(self.x - p[0], self.y - p[1]) / (rr + 4.5), 0, 1)
            self.rust = np.maximum(self.rust, near * 0.55)
            self.paint = self.paint * (1 - np.clip(near * 2.2, 0, 1))   # the paint burned off
            on = self.on.copy()
            self.dome(*p, rr, 2.6, WELD)
            if keep is not None:
                self.on = on | (self.on & keep)
            k += self.rng.uniform(1.8, 3.0)
        for i in range(max(2, int(long / 9))):     # spatter
            p = a + (b - a) * self.rng.random() + side * self.rng.choice([-1, 1]) * self.rng.uniform(4, 8)
            x, y = int(p[0]), int(p[1])
            if 0 <= x < self.w and 0 <= y < self.h and self.on[y, x] and self.fixed[y, x] < 0:
                self.z[y, x] += 1.4

    def run(self, cx, cy, long, wide):
        """Rust runs straight down from here, thinner and broken towards its end."""
        for i in range(max(1, int(wide * 0.8))):
            x0 = cx + self.rng.uniform(-wide, wide) * 0.75
            l = long * self.rng.uniform(0.35, 1.0)
            k = (self.y - cy) / l
            x = x0 + (noise(self.y / 9, i + 0.5, self.seed + 40) - 0.5) * 1.6
            half = np.where(k < 0.45, 1.1, 0.6)
            hit = (k > 0) & (k < 1) & (np.abs(self.x - x) < half) & (noise(self.x * 0.9, self.y / 3.5, self.seed + 50 + i) > k * 0.75)
            self.rust = np.where(hit, np.maximum(self.rust, 0.72 - 0.34 * k), self.rust)
            self.tone = np.where(hit & (self.fixed < 0), np.maximum(self.tone, 0.2 - 0.16 * k), self.tone)

    def bolt(self, cx, cy, r, long=None):
        self.run(cx, cy + r * 0.6, long or self.rng.uniform(34, 90), r + 0.6)
        ring = np.hypot(self.x - cx, self.y - cy)
        self.rust = np.maximum(self.rust, np.clip(1 - (ring - r) / 3.2, 0, 1) * 0.42)
        a0 = self.rng.uniform(0, np.pi / 3)
        ang = np.arctan2(self.y - cy, self.x - cx) - a0
        hexr = ring * np.cos((ang % (np.pi / 3)) - np.pi / 6)
        hit = hexr < r * 0.92
        self.z = np.where((ring < r + 1.3) & ~hit, self.z - 1.6, self.z)   # it sits in a pressed ring
        self.z = np.where(hit, 8.4 - np.clip(hexr - r * 0.5, 0, 9) * 0.9 + (noise(self.x / 2, self.y / 2, self.seed + 8) - 0.5), self.z)
        self.fixed = np.where(hit, STEEL, self.fixed)
        self.tone = np.where(hit, 0.06, self.tone)
        self.edge = np.where(hit, 99, self.edge)

    def hole(self, cx, cy, r):
        ring = np.hypot(self.x - cx, self.y - cy)
        self.run(cx, cy + r, self.rng.uniform(10, 26), r)
        self.rust = np.maximum(self.rust, np.clip(1 - (ring - r) / 2.5, 0, 1) * 0.4)
        self.z = np.where(ring < r, -3.0, self.z)
        self.tone = np.where(ring < r, -0.6, self.tone)

    def rivet(self, cx, cy):
        self.run(cx, cy + 1.5, self.rng.uniform(8, 20), 2)
        ring = np.hypot(self.x - cx, self.y - cy)
        self.rust = np.maximum(self.rust, np.clip(1 - (ring - 2) / 2.5, 0, 1) * 0.35)
        self.dome(cx, cy, 3.1, 3.6, STEEL)
        self.tone = np.where(ring < 3.1, 0.1, self.tone)

    def wire(self, cx, cy, r):
        """A bit of stripped copper: three uneven turns round the bolt and two loose ends."""
        def stroke(pts, bright):
            for x, y in pts:
                i, j = int(x), int(y)
                if 0 <= i < self.w and 0 <= j < self.h:
                    self.fixed[j, i], self.tone[j, i], self.on[j, i] = COPPER, bright, True
                    self.z[j, i] = 9.0
        def bent(ends, bright):
            p = np.array(ends) + [cx, cy]
            q = np.linspace(0, len(p) - 1, 200)
            stroke(zip(np.interp(q, range(len(p)), p[:, 0]), np.interp(q, range(len(p)), p[:, 1])), bright)
        # The turns cross the bolt aslant, pulled tight by hand; the ends stick out where the pliers let go.
        k = r + 1.4
        bent([(-k, 3), (-1, 1), (k, -2.5)], -0.12)
        bent([(-k, 0.4), (-1, -1.6), (k, -5)], 0.0)
        bent([(k, -5), (k + 1.6, -3), (k + 0.4, 0), (k - 1, 3), (1, 5.4), (-k, 3)], -0.28)
        bent([(-k, 0.4), (-k - 1, -2), (-k + 0.5, -5), (-2, -7), (0.5, -9.5)], -0.12)
        bent([(k, -2.5), (k + 2.4, -0.5), (k + 2, 4), (k + 3.4, 8), (k + 2.2, 12), (k + 4.4, 15)], -0.06)

    def render(self):
        l, r = CFG["light"], CFG["rust"]
        x, y = self.x, self.y
        # Rust: big blotches over the whole piece, the edges, and what ran down. Hard patches, not a veil.
        blotch = fbm(x / 31, y / 31, self.seed + 11, 4)
        fine = fbm(x / 5, y / 5, self.seed + 12, 2)
        rust = blotch * r["blotch"] + fine * 0.25 + self.rust + np.clip(1 - self.edge / 2.5, 0, 1) * r["edge"] * noise(x / 9, y / 9, self.seed + 13)
        # Paint holds in the middle of the faces, chips off along edges and in flakes; a rusty rim round every chip.
        left = self.paint - fbm(x / 13, y / 13, self.seed + 14, 4) * 0.75 - np.clip(1 - self.edge / 3.2, 0, 1) * 0.35 - self.rust * 0.55
        green = left > 0
        rim = (left > -0.045) & ~green & (self.paint > 0)
        z = self.z + green * 0.7
        mat = np.where(rust > r["from"], RUST, STEEL)
        mat = np.where(rim, RUST, mat)
        mat = np.where(green & (self.rust < 0.42), GREEN, mat)
        mat = np.where(self.fixed >= 0, self.fixed, mat)
        mat = np.where((self.fixed == WELD) & (rust > r["from"] + 0.2) & (noise(x / 2, y / 2, self.seed + 15) > 0.45), RUST, mat)
        # Light from above; the window's edge has no slope of its own, the picture's side falls away.
        pad, there = np.pad(z, 1, mode="edge"), np.pad(self.on, 1, mode="edge")
        def side(dy, dx):   # nothing beyond the cut edge: it would light up as one clean line
            cut = np.s_[1 + dy:self.h + 1 + dy, 1 + dx:self.w + 1 + dx]
            return np.where(there[cut], pad[cut], z)
        gx, gy = (side(0, 1) - side(0, -1)) / 2, (side(1, 0) - side(-1, 0)) / 2
        slope = -(gx * -l["dir"][0] + gy * -l["dir"][1]) * -1
        lit = np.clip(slope, -1.6, 1.6) * l["strength"]
        # What stands up throws a short shadow down.
        for k in (1, 2, 3):
            above = np.pad(z, ((k, 0), (0, 0)), mode="edge")[:-k]
            lit = np.where(above > z + 1.1 * k + 0.6, np.minimum(lit, -0.26), lit)
        grime = (fbm(x / 47, y / 19, self.seed + 16, 4) - 0.5) * 0.42 + (fine - 0.5) * 0.16
        v = l["flat"] + self.tone + lit + grime + (l["top"] if self.name[0] == "t" else l["bottom"] if self.name[0] == "b" else 0)
        v = np.where(mat == RUST, v + np.clip(rust - r["from"], 0, 0.3) * 0.25, v)
        v = np.where(mat == COPPER, 0.72 + self.tone, v)
        steps = 7
        by = np.tile(BAYER, (self.h // 4 + 1, self.w // 4 + 1))[:self.h, :self.w]
        idx = np.clip(np.floor(np.clip(v, 0, 1) * (steps - 1) + 0.5 + (by - 0.5) * l["dither"]), 0, steps - 1).astype(int)
        table = np.array([[PAL[n] for n in CFG["ramps"][m]] for m in MATS], np.uint8)
        img = np.zeros((self.h, self.w, 4), np.uint8)
        img[..., :3] = table[mat, idx]
        img[self.on, 3] = 255
        return self.shade_edge(img, by)

    def shade_edge(self, img, by):
        """Dark cut edge and a thin shadow on the picture, in hard pixels."""
        s = CFG["shadow"]
        near = self.on.copy()
        for k in range(s["solid"] + s["dither"]):
            grown = near.copy()
            grown[1:] |= near[:-1]
            grown[:, 1:] |= near[:, :-1]
            grown[:, :-1] |= near[:, 1:]
            if k < 1:
                grown[:-1] |= near[1:]
            new = grown & ~near
            show = new & ((k < s["solid"]) | (by > (0.35 if k == s["solid"] else 0.7)))
            img[show] = (*PAL["NEAR_BLACK"], 255)
            near = grown
        img[img[..., 3] == 0] = 0
        return img


def bake_bar(side):
    c = CFG["bars"][side]
    flat = side in ("top", "bottom")
    p = Piece(side, *((c["length"], c["depth"]) if flat else (c["depth"], c["length"])))
    s = (p.x if flat else p.y) - c["length"] / 2
    t = {"top": p.y, "left": p.x, "bottom": p.h - p.y, "right": p.w - p.x}[side]
    at = lambda a, d: {"top": (a + p.w / 2, d), "bottom": (a + p.w / 2, p.h - d), "left": (d, a + p.h / 2), "right": (p.w - d, a + p.h / 2)}[side]
    start, joints = -c["length"] / 2, []
    for q in c["pieces"]:
        cut = q["to"] + (t - 7) * p.rng.uniform(-0.18, 0.18)    # nobody saws square
        k = np.clip((s - start) / (q["to"] - start), 0, 1)
        p.bar((s >= start - 3) & (s < cut) & ((s >= start) | ~p.on), s, t, q["width"][0] + (q["width"][1] - q["width"][0]) * k, q["shape"], q["green"], q["tone"], rust=q.get("rust", 0))
        start = q["to"]
        joints.append((q["to"], q["width"][1]))
    for a, d, r in c["holes"]:
        p.hole(*at(a, d), r)
    for a, d, r in c["bolts"]:
        p.bolt(*at(a, d), r)
    for a, wide in joints[:-1]:
        p.run(*at(a, wide * 0.5), 46, 5)
        p.bead(at(a - 1, 0.5), at(a + 1.5, wide - 1.5), 2.7)
    return p.render()


def bake_corner(name):
    c = CFG["corners"][name]
    w, h = c["size"]
    p = Piece(name, w, h)
    # u, v = in from the corner along the window's edges.
    u = p.x if name[1] == "l" else w - p.x
    v = p.y if name[0] == "t" else h - p.y
    at = lambda a: (a[0] if name[1] == "l" else w - a[0], a[1] if name[0] == "t" else h - a[1])
    (lu, a0, a1), (lv, b0, b1) = c["arms"]
    tilt = p.rng.uniform(-0.2, 0.2, 2)
    p.bar(v < lv + (u - 8) * tilt[0], v, u, b0 + (b1 - b0) * v / lv, "flat", c["green"], c["tone"] - 0.02, 1.0, c.get("rust", 0))
    p.bar(u < lu + (v - 8) * tilt[1], u, v, a0 + (a1 - a0) * u / lu, "angle_out" if name == "tl" else "flat", c["green"], c["tone"], 1.5, c.get("rust", 0))
    if c["gusset"]:   # the riveted patch: one plate with a cut-off inner corner
        g = c["gusset"]
        d = (g * 1.5 - (u + v)) / 1.414
        rough = (noise(u / 5, v / 5, p.seed + 20) - 0.5) * 1.6
        plate = (d + rough > 0) & (u < g + 1) & (v < g)
        p.on |= plate
        p.rust = np.where(plate, c["plateRust"], p.rust)
        p.tone = np.where(plate, 0.05, p.tone)
        p.z = np.where(plate, 9.0 - np.clip(1.5 - d, 0, 2) * 0.8 + (fbm(u / 17, v / 17, p.seed + 21) - 0.5) * 4, p.z)
        p.edge = np.where(plate, np.clip(d, 0, 99), p.edge)
    ends = [(at((lu - 0.5, 1)), at((lu - 0.5 + 6 * tilt[1], a1 - 1.5)), "u"), (at((1, lv - 0.5)), at((b1 - 1.5, lv - 0.5 + 6 * tilt[0])), "v")]
    for a in c.get("rivets", []):
        p.rivet(*at(a))
    for a in c.get("rivetGone", []):
        p.hole(*at(a), 2.0)
    for i, a in enumerate(c.get("bolts", [])):
        p.bolt(*at(a), a[2], 30)
    if "bead" in c:
        p.run(*at(c["bead"][1]), 34, 6)
        p.bead(at(c["bead"][0]), at(c["bead"][1]), 3.3)
        p.dome(*at(c["bead"][1]), 4.4, 2.4, WELD)     # the last drop, where he held the rod too long
    for a, b, _ in ends:
        p.bead(a, b, 2.3)
    if "wire" in c:
        b = c["bolts"][c["wire"]]
        p.wire(*at(b), b[2])
    return p.render()


def lay(parts, w, h, under):
    """The same rules the game uses: sides, then top and bottom, all from their middle, then the corners."""
    im = under.convert("RGBA")
    put = lambda n, x, y: im.alpha_composite(parts[n].crop((max(0, -x), max(0, -y), min(parts[n].width, w - x), min(parts[n].height, h - y))), (max(0, x), max(0, y)))
    put("left", 0, (h - parts["left"].height) // 2)
    put("right", w - parts["right"].width, (h - parts["right"].height) // 2)
    put("top", (w - parts["top"].width) // 2, 0)
    put("bottom", (w - parts["bottom"].width) // 2, h - parts["bottom"].height)
    put("tl", 0, 0)
    put("tr", w - parts["tr"].width, 0)
    put("bl", 0, h - parts["bl"].height)
    put("br", w - parts["br"].width, h - parts["br"].height)
    return im.convert("RGB")


def luma(a):
    return a[..., 0] * 0.2126 + a[..., 1] * 0.7152 + a[..., 2] * 0.0722


def main():
    parts = {n: Image.fromarray(bake_bar(n), "RGBA") for n in CFG["bars"]}
    parts.update({n: Image.fromarray(bake_corner(n), "RGBA") for n in CFG["corners"]})
    allowed = set(PAL.values())
    top = 0
    for n, im in parts.items():
        im.save(OUT / f"frame_{n}.png", optimize=True)
        a = np.array(im)
        on = a[..., 3] > 0
        used = {tuple(int(q) for q in c) for c in np.unique(a[on][:, :3], axis=0)}
        ys, xs = np.nonzero(on)
        reach = {"top": ys.max() + 1, "bottom": im.height - ys.min(), "left": xs.max() + 1, "right": im.width - xs.min()}.get(n)
        if reach is None:   # corners: how far in along the diagonal both ways
            u = xs + 1 if n[1] == "l" else im.width - xs
            v = ys + 1 if n[0] == "t" else im.height - ys
            reach = int(np.minimum(u, v).max())
        b = luma(a[on][:, :3].astype(float))
        top = max(top, b.max())
        print(f"frame_{n}: {im.width}x{im.height}, {len(used)} colours, outside palette {len(used - allowed)}, half-clear {int(((a[..., 3] > 0) & (a[..., 3] < 255)).sum())}, reach {reach}, brightest {b.max():.0f}, mean {b.mean():.0f}")
    art = Image.open(OUT / "depot6.png").convert("RGB")
    print(f"brightest frame pixel {top:.0f}, lamp {luma(np.array(art).astype(float)).max():.0f}")
    if len(sys.argv) > 1:
        for label, w in (("16x9", 768), ("21x9", 1008), ("4x3", 576)):
            k = max(w / art.width, 432 / art.height)
            big = art.resize((round(art.width * k), round(art.height * k)), Image.NEAREST)
            x, y = (big.width - w) // 2, (big.height - 432) // 2
            lay(parts, w, 432, big.crop((x, y, x + w, y + 432))).resize((w * 2, 864), Image.NEAREST).save(Path(sys.argv[1]) / f"frame_{label}.png")


if __name__ == "__main__":
    main()
