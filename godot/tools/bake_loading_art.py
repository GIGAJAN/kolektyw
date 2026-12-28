# Loading screen pictures (#1172), step 2 of 2: lights and paints the layers of tools/bake_loading_art.gd (run that first).
#   python godot/tools/bake_loading_art.py <place> <folder with the layers> [out.png]
# Writes godot/materials/loading/<place>.png, 768x432, every pixel exactly one palette colour, and prints the numbers
# the picture has to keep (size, colours, dark strip for the tip). All numbers: data/loading_art.json, "paint".
import json
import re
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
W, H = 768, 432
BAYER = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]])  # as in retro.gdshader
TIP_FROM = 337  # the player's tip is written below this line
PAL = {n: tuple(int(h[i:i + 2], 16) for i in (0, 2, 4)) for n, h in
       re.findall(r'const (\w+) := Color\("#(\w{6})"\)', (ROOT / "scripts/palette.gd").read_text(encoding="utf-8"))}


def lin(c):
    c = np.asarray(c, float)
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)


def srgb(c):
    c = np.clip(c, 0, 1)
    return np.where(c <= 0.0031308, c * 12.92, 1.055 * c ** (1 / 2.4) - 0.055)


def col(name):
    return lin(np.array(PAL[name]) / 255)


def step(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def noise(x, y, seed):
    """Value noise, one hashed number per whole x, y."""
    def h(i, j):
        n = (i.astype(np.int64) * 374761393 + j.astype(np.int64) * 668265263 + seed * 144269) & 0xFFFFFFFF
        n = ((n ^ (n >> 13)) * 1274126177) & 0xFFFFFFFF
        return ((n ^ (n >> 16)) & 0xFFFF) / 65535
    i, j = np.floor(x), np.floor(y)
    u, v = step(0, 1, x - i), step(0, 1, y - j)
    return (h(i, j) * (1 - u) + h(i + 1, j) * u) * (1 - v) + (h(i, j + 1) * (1 - u) + h(i + 1, j + 1) * u) * v


def fbm(x, y, seed, octaves=4):
    return sum(noise(x * 2 ** o, y * 2 ** o, seed + o) * 0.5 ** o for o in range(octaves)) / (2 - 0.5 ** (octaves - 1))


class Picture:
    def __init__(self, cfg, folder):
        self.cfg, self.p, self.dir = cfg, cfg["paint"], Path(folder)
        self.px, self.py = np.meshgrid(np.arange(W) + 0.5, np.arange(H) + 0.5)
        self.bayer = (np.tile(BAYER, (H // 4, W // 4)) + 0.5) / 16
        d = np.asarray(Image.open(self.dir / "depth.png").convert("RGB")).astype(float)
        self.depth = ((d[..., 0] + d[..., 1] / 255) / 255) ** 2 * cfg["far"]
        self.sky = d[..., 0] >= 254
        self.world = self._world()

    def layer(self, name, signs=False):
        a = np.array(Image.open(self.dir / f"{name}.png").convert("RGB"))
        for x, y, w, h, dy in [] if signs else self.p["noPlates"]:  # signs would be text in the picture: wall from dy pixels away instead
            a[y:y + h, x:x + w] = a[y + dy:y + dy + h, x:x + w]
        return lin(a / 255)

    def _axes(self):
        *at, yaw, pitch = self.cfg["camera"]["at"]
        y, p = np.radians([yaw, pitch])
        right = np.array([np.cos(y), 0, -np.sin(y)])
        fwd = np.array([-np.sin(y) * np.cos(p), np.sin(p), -np.cos(y) * np.cos(p)])
        return np.array(at, float), right, np.cross(right, fwd), fwd, np.tan(np.radians(self.cfg["camera"]["fov"] / 2))

    def _world(self):
        eye, r, u, f, t = self._axes()
        a = (self.px / W * 2 - 1) * t * W / H * self.depth
        b = (1 - self.py / H * 2) * t * self.depth
        return eye + a[..., None] * r + b[..., None] * u + self.depth[..., None] * f

    def project(self, q):
        eye, r, u, f, t = self._axes()
        q = q - eye
        z = np.maximum(q @ f, 0.01)
        return (q @ r / z / (t * W / H) + 1) * W / 2, (1 - q @ u / z / t) * H / 2

    def steps(self, x, n):
        """Hard steps with a dithered edge, 0..1."""
        return np.floor(np.clip(x, 0, 1) * n + self.bayer) / n

    # --- the picture, back to front ---
    def paint_sky(self):
        s = self.p["sky"]
        c = [col(s[k]) for k in ("top", "high", "mid", "low")]
        seed = self.p["seed"]
        # Cloud banks lie flat and stretch along the horizon; one pale tear in them stands behind the roofs.
        bend = fbm(self.px / 190, self.py / 60, seed) - 0.5
        bank = fbm(self.px / 230 + bend * 0.9, self.py / 46 + self.px / 420 + bend * 2.2, seed + 9, 5)
        (cx, cy), (sx, sy) = s["paleAt"], s["paleSize"]
        pale = np.clip(1 - np.hypot((self.px - cx) / sx, (self.py - cy) / sy), 0, 1)
        v = s["base"] + 0.8 * pale + (bank - 0.5) * 1.05 * (0.35 + pale)
        v = self.steps(v, 9)[..., None]
        return np.where(v < 1 / 3, c[0] + (c[1] - c[0]) * v * 3, np.where(v < 2 / 3, c[1] + (c[2] - c[1]) * (v * 3 - 1), c[2] + (c[3] - c[2]) * (v * 3 - 2)))

    def paint_scene(self, sky):
        p, l = self.p, self.p["light"]
        paint = self.layer("light_ambient")
        grey = paint.mean(-1, keepdims=True)
        paint = grey + (paint - grey) * l["colourful"]
        white = np.maximum(self.layer("light_ambient", True).sum(-1), 0.004)
        lamp, moon = (self.layer(n, True).sum(-1) / white for n in ("light_lamp", "light_moon"))
        lamp = np.where(self.depth > 200, 0, lamp)
        x, y, z = np.moveaxis(self.world, -1, 0)
        # The fixture and the downpipe throw a wedge of shadow up the wall that reads as a mistake: count the light there instead.
        lx, ly, lz = self.cfg["lights"][-1]["at"]
        wall = (np.abs(x - self.p["wet"]["wallXM"]) < 0.35) & (y > ly - 0.7) & (np.abs(z - lz) < 5)
        far = np.sqrt((x - lx) ** 2 + (y - ly) ** 2 + (z - lz) ** 2)
        near = wall & (far > 2) & (far < 4) & (lamp > 0.2)
        guess = np.abs(x - lx) / np.maximum(far, 0.5) ** 1.8
        lamp = np.where(wall, np.maximum(lamp, guess * np.median((lamp / guess)[near])), lamp)
        lamp = lamp * (1 - 0.93 * step(l["roofDarkFromM"], l["roofDarkToM"], y))  # the tin hood keeps the light off the eaves
        lamp = lamp ** l["power"]
        lamp = lamp / (lamp + l["half"])  # near the bulb it saturates, far out it still reaches
        lamp = self.steps(lamp * np.where((x < l["insideXM"]) & (self.depth < 60), l["inside"], 1), l["steps"])  # the halls behind the gates keep their dark
        c = paint * (col(l["ambientColor"]) * l["ambient"] * 10 + col(l["lampColor"]) * (lamp * l["lamp"])[..., None]
                     + col(l["moonColor"]) * (np.minimum(moon, 1) * l["moon"])[..., None])
        h = p["haze"]
        k = self.steps((self.depth - h["fromM"]) / (h["toM"] - h["fromM"]), h["steps"]) * h["max"]
        c = c + (col(p["sky"]["mid"]) * 0.55 - c) * k[..., None]
        return np.where(self.sky[..., None], sky, c)

    def paint_people(self, c):
        """Dark figures; the dog, in front of a black gate, gets a one pixel warm edge along its back."""
        raw = [np.asarray(Image.open(self.dir / f"{n}.png").convert("RGB")).astype(int) for n in ("albedo", "empty")]
        who = np.abs(raw[0] - raw[1]).sum(-1) > 0
        edge = who & ~np.roll(who, 1, 1) | who & ~np.roll(who, 1, 0) & np.roll(who, -1, 1)
        for f in self.cfg["figures"]:
            dog = np.linalg.norm(self.world - np.array(f["dog"]["at"]), axis=-1) < 0.95
            edge &= dog & (self.world[..., 1] > self.p["people"]["edgeAboveM"])
        c = np.where(who[..., None], c * self.p["people"]["body"], c)
        return np.where(edge[..., None], col("COPPER_DARK") * self.p["people"]["edge"], c)

    def paint_wet(self, c, sky):
        w = self.p["wet"]
        x, y, z = np.moveaxis(self.world, -1, 0)
        floor = (np.abs(y - w["floorM"]) < 0.06) & ~self.sky
        # The water lies in long hollows of the concrete, by place on the floor, not by place on the screen.
        gx, gz = np.floor(x * 12) / 12, np.floor(z * 12) / 12
        hollow = fbm(gx / 2.6, gz / 3.6, self.p["seed"] + 40, 4)
        edge = 1 - w["share"] + 0.12
        wet = floor * step(edge - 0.10, edge - 0.02, hollow) * 0.35
        pool = floor & (hollow > edge)
        # What a puddle shows: the ray mirrored in the floor, met with the plane of the hall's front.
        eye = np.array(self.cfg["camera"]["at"][:3], float)
        low = eye.copy()
        low[1] = 2 * w["floorM"] - eye[1]
        ray = self.world - low
        t = (w["wallXM"] - low[0]) / np.where(np.abs(ray[..., 0]) < 1e-4, 1e-4, ray[..., 0])
        q = low + ray * t[..., None]
        ripple = (noise(gx * 5, gz * 5, self.p["seed"] + 70) - 0.5) * 5
        sx, sy = self.project(q)
        ok = (t > 0) & (sx > 0) & (sx < W) & (sy > 0) & (sy < H)
        sx = np.clip(sx + ripple, 0, W - 1).astype(int)
        sy = np.clip(sy + ripple * 2, 0, H - 1).astype(int)
        mirror = np.where(ok[..., None], c[sy, sx], sky[np.clip(H - self.py.astype(int), 0, 200), self.px.astype(int)] * 0.8)
        k = np.where(pool, w["strength"], wet)[..., None]
        c = c * (1 - 0.45 * k) * (1 - k) + mirror * k * 0.95 + c * k * 0.1
        # The lamp itself in the wet concrete: a broken streak that comes towards the eye.
        lx, _ = self.project(np.array(self.p["lampAtM"], float))
        wide = 3 + (self.py - 270) * w["streakWiden"]
        dash = noise(self.px / 9, self.py / 1.6, self.p["seed"] + 90)
        s = floor * np.clip(1 - np.abs(self.px - lx - (dash - 0.5) * 6) / np.maximum(wide, 1), 0, 1) * step(0.42, 0.62, dash)
        return c + col("SODIUM_LAMP") * (self.steps(s, 4) * w["streak"])[..., None]

    def paint_lamp(self, c):
        x, y = (float(np.round(v)) for v in self.project(np.array(self.p["lampAtM"], float)))
        l = col(self.p["light"]["lampColor"])
        r = np.hypot(self.px - x, (self.py - y) * 1.15)
        c = c + l * (self.steps(np.clip(1 - r / 46, 0, 1) ** 2, 5) * 0.30)[..., None]
        head = (np.abs(self.px - x) < 6) & (np.abs(self.py - y) < 2)
        c = np.where(((np.abs(self.px - x) < 8) & (np.abs(self.py - y) < 3))[..., None], col("SODIUM_LAMP"), c)
        return np.where(head[..., None], col("FLASHLIGHT"), c)

    def line(self, c, pts, half, colour):
        """A hard line through points (x, y); half = half its thickness at both ends."""
        for i in range(len(pts) - 1):
            (x0, y0), (x1, y1) = pts[i], pts[i + 1]
            n = int(max(abs(x1 - x0), abs(y1 - y0)) * 2) + 2
            for k in np.linspace(0, 1, n):
                u = (i + k) / (len(pts) - 1)
                h = half[0] + (half[1] - half[0]) * u
                x, y = x0 + (x1 - x0) * k, y0 + (y1 - y0) * k
                a, b = max(0, int(round(x - h))), max(0, int(round(y - h)))
                c[b:max(b + 1, int(round(y + h))), a:max(a + 1, int(round(x + h)))] = colour
        return c

    def paint_near(self, c):
        """The dark frame close to the eye: a leaning pole with its wires and the dead weeds at the edge of the pit."""
        rng = np.random.default_rng(self.p["seed"])
        n = self.p["near"]
        black, edge = col("NEAR_BLACK"), col("CAB_GLASS")
        (fx, fy), (tx, ty) = n["pole"]
        wire = lambda a, b, sag: [(a[0] + (b[0] - a[0]) * k, a[1] + (b[1] - a[1]) * k + sag * 4 * k * (1 - k)) for k in np.linspace(0, 1, 40)]
        for a, b, sag, h in n["wires"]:
            c = self.line(c, wire(a, b, sag), h, black)
        c = self.line(c, [(fx, fy), (tx, ty)], n["poleHalf"], black)
        for a, b, h in n["arms"]:
            c = self.line(c, [a, b], [h, h], black)
        for x, y in n["insulators"]:
            c = self.line(c, [(x, y - 5), (x, y)], [1.6, 1.6], black)
            c[y - 5, x - 1:x + 1] = edge
        for _ in range(n["weeds"]):
            x = rng.uniform(0, W)
            tall = rng.uniform(8, 34) * (0.45 + 0.9 * abs(x / W - 0.5) * 2)
            lean = rng.uniform(-9, 9)
            y = n["weedsFoot"]
            c = self.line(c, [(x, y), (x + lean * 0.3, y - tall * 0.6), (x + lean, y - tall)], [1.0, 0.4], black)
            if rng.random() < 0.3:  # a dry seed head
                c = self.line(c, [(x + lean, y - tall), (x + lean * 1.2, y - tall - 4)], [1.3, 0.6], black)
        return c

    def finish(self, c):
        b = self.p["bottom"]
        k = 1 - step(b["from"], b["black"], self.py)
        side = 1 - 0.55 * step(0.36, 0.52, np.abs(self.px / W - 0.5))
        dark = col("NEAR_BLACK")
        k = self.steps(k * side, 12)[..., None]
        return dark + (c - dark) * k

    def to_palette(self, c):
        """Every pixel becomes one of the two palette colours whose dithered mix comes closest."""
        names = self.p["palette"]
        pal = np.array([PAL[n] for n in names]) / 255
        want = srgb(c).reshape(-1, 3)
        thr = self.bayer.reshape(-1)
        best = np.full(len(want), 9.0)
        out = np.zeros(len(want), int)
        weight = np.array([0.9, 1.2, 0.7])
        for i in range(len(pal)):
            for j in range(i, len(pal)):
                ab = (pal[j] - pal[i]) * weight
                gap = ab @ ab
                t = np.clip(((want - pal[i]) * weight) @ ab / gap, 0, 1) if gap > 0 else np.zeros(len(want))
                miss = (((want - pal[i]) * weight - t[:, None] * ab) ** 2).sum(-1) + 0.035 * gap  # far apart = a noisy mix
                hit = miss < best
                best[hit] = miss[hit]
                out[hit] = np.where(t > thr, j, i)[hit]
        return np.array([PAL[n] for n in names], np.uint8)[out].reshape(H, W, 3)

    def bake(self):
        sky = self.paint_sky()
        c = self.paint_scene(sky)
        c = self.paint_wet(self.paint_people(c), sky)
        c = self.paint_lamp(c)
        c = self.paint_near(c)
        return self.to_palette(self.finish(c))


def check(img):
    used = np.unique(img.reshape(-1, 3), axis=0)
    names = {v: k for k, v in PAL.items()}
    foreign = [tuple(int(v) for v in u) for u in used if tuple(int(v) for v in u) not in names]
    tip = img[TIP_FROM:].astype(float).mean() / 255
    print("size %dx%d, colours %d, not in the palette %d, tip strip %.1f%% of white (brightest pixel %.0f%%), whole picture %.1f%%"
          % (img.shape[1], img.shape[0], len(used), len(foreign), tip * 100, img[TIP_FROM:].max() / 2.55, img.mean() / 2.55))
    ok = img.shape == (H, W, 3) and not foreign and tip < 0.08
    print("LOADING ART OK" if ok else "LOADING ART FAILED")
    return ok


if __name__ == "__main__":
    place = sys.argv[1]
    cfg = json.loads((ROOT / "data/loading_art.json").read_text(encoding="utf-8"))[place]
    out = Path(sys.argv[3]) if len(sys.argv) > 3 else ROOT / "materials/loading" / f"{place}.png"
    out.parent.mkdir(parents=True, exist_ok=True)
    img = Picture(cfg, sys.argv[2]).bake()
    Image.fromarray(img).save(out, optimize=True)
    sys.exit(0 if check(img) else 1)
