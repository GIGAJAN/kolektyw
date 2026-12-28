# Loading screen pictures (#1172), step 2 of 2: lights and paints the layers of tools/bake_loading_art.gd (run that first).
#   python godot/tools/bake_loading_art.py <place> <folder with the layers> [out.png]  (ART_JSON=<file>: try other numbers)
# Writes godot/materials/loading/<place>.png, 768x432, every pixel exactly one palette colour, and prints the numbers
# the picture has to keep (size, colours, dark strip for the tip). All numbers: data/loading_art.json, "paint".
import json
import os
import re
import sys
from pathlib import Path

import numpy as np
from PIL import Image

from loading_garden import Garden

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
        self.root = ROOT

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
        if "evening" in s:
            return self.evening_sky(s["evening"])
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

    def evening_sky(self, e):
        """Dull peach over the wood, dusty blue overhead, long thin clouds lit from below; hard dithered steps."""
        ramp = np.array([col(n) for n in e["ramp"]])  # from the top down
        streak = fbm(self.px / 260 + self.py / 90, self.py / 13 - self.px / 210, self.p["seed"] + 9, 4)
        v = np.clip(self.py / e["toY"], 0, 1) + (fbm(self.px / 300, self.py / 60, self.p["seed"]) - 0.5) * 0.12
        k = self.steps(np.clip(v, 0, 0.999), 11) * (len(ramp) - 1)
        i = np.minimum(k.astype(int), len(ramp) - 2)
        c = ramp[i] + (ramp[i + 1] - ramp[i]) * (k - i)[..., None]
        cloud = self.steps(step(0.54, 0.72, streak) * e["cloud"], 5)[..., None]
        warm = np.where((v > 0.45)[..., None], col(e["cloudLow"]), col(e["cloudHigh"]))
        return c + (warm - c) * cloud

    def paint_scene(self, sky):
        p, l = self.p, self.p["light"]
        paint = self.layer("light_ambient")
        grey = paint.mean(-1, keepdims=True)
        paint = grey + (paint - grey) * l["colourful"]
        self.sunlit = self.layer("light_moon", True).sum(-1) > 0.02
        white = np.maximum(self.layer("light_ambient", True).sum(-1), 0.004)
        lamp, moon = (self.layer(n, True).sum(-1) / white for n in ("light_lamp", "light_moon"))
        lamp = np.where(self.depth > 200, 0, lamp)
        x, y, z = np.moveaxis(self.world, -1, 0)
        if "garden" in p:
            self.garden = Garden(self, col, step, noise, fbm)
            paint = self.garden.repaint(paint)
        if "plain" in p:
            paint = self.age_plain(paint)
        if "frost" in p:
            paint = self.frost(paint)
        if "wallXM" in p["wet"]:
            lamp = self.fill_wedge(lamp)
        lamp = lamp * (1 - 0.93 * step(l["roofDarkFromM"], l["roofDarkToM"], y))  # the tin hood keeps the light off the eaves
        lamp = lamp ** l["power"]
        lamp = lamp / (lamp + l["half"])  # near the bulb it saturates, far out it still reaches
        lamp = self.steps(lamp * np.where((x < l["insideXM"]) & (self.depth < 60), l["inside"], 1), l["steps"])  # the halls behind the gates keep their dark
        c = paint * (col(l["ambientColor"]) * l["ambient"] * 10 + col(l["lampColor"]) * (lamp * l["lamp"])[..., None]
                     + col(l["moonColor"]) * (np.minimum(moon, 1) * l["moon"])[..., None])
        h = p["haze"]
        k = self.steps((self.depth - h["fromM"]) / (h["toM"] - h["fromM"]), h["steps"]) * h["max"]
        c = c + (col(p["sky"]["mid"]) * 0.55 - c) * k[..., None]
        if "garden" in p:
            return self.garden.in_place(c, sky)
        if "windows" in p:
            c = self.dim_windows(c, self.layer("albedo"))
        return np.where(self.sky[..., None], sky, c)

    def fill_wedge(self, lamp):
        """The fixture and the downpipe throw a wedge of shadow up the wall that reads as a mistake: count the light there instead."""
        x, y, z = np.moveaxis(self.world, -1, 0)
        lx, ly, lz = self.cfg["lights"][-1]["at"]
        wall = (np.abs(x - self.p["wet"]["wallXM"]) < 0.35) & (y > ly - 0.7) & (np.abs(z - lz) < 5)
        far = np.sqrt((x - lx) ** 2 + (y - ly) ** 2 + (z - lz) ** 2)
        near = wall & (far > 2) & (far < 4) & (lamp > 0.2)
        guess = np.abs(x - lx) / np.maximum(far, 0.5) ** 1.8
        return np.where(wall, np.maximum(lamp, guess * np.median((lamp / guess)[near])), lamp)

    def age_plain(self, paint):
        """Blocks the place has no picture for yet (silos): rings, rust runs and damp, laid over the whole object."""
        x, y, z = np.moveaxis(self.world, -1, 0)
        for b in self.p["plain"]:
            x0, x1, z0, z1 = b["box"]
            on = (x > x0) & (x < x1) & (z > z0) & (z < z1) & (y > 0.1)
            along = np.floor((x + z * 1.3) * 7) / 7
            run = noise(along * 2.2, y * 0.22, self.p["seed"] + 5) * (0.5 + 0.5 * noise(along * 7, y * 0.5, self.p["seed"] + 6))
            ring = (np.mod(y, b["ringM"]) < 0.10) * 0.45
            k = np.clip(0.55 + run * 1.3 - ring, 0.2, 1.7)[..., None]
            rust = (run > 0.42)[..., None]
            paint = np.where(on[..., None], np.where(rust, paint * 0.6 + col("RUST") * 0.45, paint) * k, paint)
        return paint

    def frost(self, paint):
        """Rime on what looks up at the sky: roofs, bonnets, boot lids, the tops of the weeds; thin and torn on the ground."""
        f = self.p["frost"]
        y = self.world[..., 1]
        dx, dy = np.gradient(self.world, axis=1), np.gradient(self.world, axis=0)
        n = np.cross(dx, dy)
        up = np.abs(n[..., 1]) / np.maximum(np.linalg.norm(n, axis=-1), 1e-9)
        x, z = self.world[..., 0], self.world[..., 2]
        torn = fbm(np.floor(x * 14) / 14 * 1.7, np.floor(z * 14) / 14 * 1.7, self.p["seed"] + 21)
        k = np.where(y > 0.3, step(0.45, 0.75, up) * (0.45 + torn), step(0.52, 0.72, torn) * f["ground"]) * (self.depth < f["farM"]) * (y < f["belowM"])
        k = k * (np.linalg.norm(dx, axis=-1) < 0.3) * (np.linalg.norm(dy, axis=-1) < 1.2)  # not along outlines
        return paint + (col("ALUMINIUM_LIGHT") - paint) * (np.clip(k, 0, 1) * f["strength"])[..., None]

    def dim_windows(self, c, paint):
        """The blocks behind the lot sleep: every window goes out but the few that "keep" names."""
        w = self.p["windows"]
        lit = (self.depth > w["fromM"]) & (paint.max(-1) > w["over"]) & ~self.sky
        keep = np.zeros_like(lit)
        for x, y in w["keep"]:
            keep |= (np.abs(self.px - x) < 5) & (np.abs(self.py - y) < 5)
        c = np.where((lit & ~keep)[..., None], col("CAB_GLASS") * 0.8, c)
        return np.where((lit & keep)[..., None], col("TORCH_BULB") * w["glow"], c)

    def paint_people(self, c):
        """Dark figures. The dog stands half in front of a black gate, half in front of a lit wall: a dull brown coat, a warm
        edge on the side of the lamp and a black line round it keep its shape readable against both."""
        if not self.cfg["figures"]:
            return c
        p = self.p["people"]
        raw = [np.asarray(Image.open(self.dir / f"{n}.png").convert("RGB")).astype(int) for n in ("albedo", "empty")]
        who = np.abs(raw[0] - raw[1]).sum(-1) > 0
        c = np.where(who[..., None], c * p["body"], c)
        y = self.world[..., 1]
        for f in self.cfg["figures"]:
            dog = who & (np.linalg.norm(self.world - np.array(f["dog"]["at"]), axis=-1) < 0.95)
            fat = np.roll(dog, -1, 1) & np.roll(dog, 1, 1) | dog & (np.roll(dog, 1, 1) | np.roll(dog, -1, 1))
            dog &= fat  # the lead, one pixel thin, is not the dog
            round_it = (np.roll(dog, 1, 0) | np.roll(dog, -1, 0) | np.roll(dog, 1, 1) | np.roll(dog, -1, 1)) & ~dog & ~who
            top = dog & ~np.roll(dog, 1, 0)
            front = dog & ~np.roll(dog, 1, 1)
            c = np.where(round_it[..., None], col("NEAR_BLACK"), c)
            c = np.where(dog[..., None], np.where((y > p["bellyM"])[..., None], col(p["coat"]), col(p["legs"])), c)
            c = np.where((top & (y > p["edgeAboveM"]))[..., None], col(p["back"]), c)
            c = np.where((front & (y > p["edgeAboveM"]))[..., None], col(p["back"]), c)
            c = np.where((front & (y <= p["edgeAboveM"]))[..., None], col(p["legEdge"]), c)
        return c

    def march(self, c, sky, on):
        """What the wet ground shows where there is no single wall behind it: the mirrored ray, followed through the depth picture."""
        eye = np.array(self.cfg["camera"]["at"][:3], float)
        at = self.world[on]
        ray = at - eye
        ray /= np.linalg.norm(ray, axis=-1, keepdims=True)
        ray[:, 1] *= -1
        out = np.zeros_like(at)
        todo = np.ones(len(at), bool)
        f = self._axes()[3]
        for t in np.geomspace(0.25, 140, 90):
            q = at + ray * t
            sx, sy = self.project(q)
            i, j = np.clip(sy, 0, H - 1).astype(int), np.clip(sx, 0, W - 1).astype(int)
            behind = (q - eye) @ f - self.depth[i, j]
            hit = todo & (behind > 0) & (behind < 0.5 + t * 0.12) & (sy >= 0) & ~self.sky[i, j]
            out[hit] = c[i, j][hit]
            todo &= ~hit
        out[todo] = sky[i, j][todo]
        res = np.zeros_like(c)
        res[on] = out
        return res

    def paint_wet(self, c, sky):
        if "wallXM" not in self.p["wet"]:
            return self.paint_pools(c, sky)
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

    def paint_pools(self, c, sky):
        w = self.p["wet"]
        x, y, z = np.moveaxis(self.world, -1, 0)
        floor = (y > w["lowM"]) & (y < w["highM"]) & ~self.sky & (self.depth < w["farM"])
        gx, gz = np.floor(x * 12) / 12, np.floor(z * 12) / 12
        hollow = fbm(gx / w["sizeM"], gz / w["sizeM"], self.p["seed"] + 40, 4)
        for px, pz, rx, rz in w["pools"]:  # the place's own puddles
            hollow = np.maximum(hollow, 1.25 - 0.5 * np.hypot((x - px) / rx, (z - pz) / rz) + (hollow - 0.5) * 0.5)
        pool = floor & (hollow > 1 - w["share"])
        shiver = ((noise(gx * 6, gz * 6, self.p["seed"] + 70) - 0.5) * 5).astype(int)
        mirror = self.march(c, sky, pool)
        rows = np.clip(np.arange(H)[:, None] + shiver, 0, H - 1)
        mirror = np.where(pool[rows, np.arange(W)][..., None], mirror[rows, np.arange(W)], mirror)
        rim = floor & ~pool & (hollow > 1 - w["share"] - 0.05)
        c = np.where(rim[..., None], c * 0.45, c)
        return np.where(pool[..., None], c * (1 - w["strength"]) * 0.5 + mirror * w["strength"], c)

    def paint_lamp(self, c):
        x, y = (float(np.round(v)) for v in self.project(np.array(self.p["lampAtM"], float)))
        l = col(self.p["light"]["lampColor"])
        r = np.hypot(self.px - x, (self.py - y) * 1.15)
        c = c + l * (self.steps(np.clip(1 - r / self.p["light"].get("haloPx", 46), 0, 1) ** 2, 5) * 0.30)[..., None]
        gw, gh = self.p["light"].get("glassPx", [6, 2])
        head = (np.abs(self.px - x) < gw) & (np.abs(self.py - y) < gh)
        c = np.where(((np.abs(self.px - x) < gw + 2) & (np.abs(self.py - y) < gh + 1))[..., None], col("SODIUM_LAMP"), c)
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
        """The dark frame close to the eye: a leaning pole with its wires, torn chain-link, a tin garage, dead weeds."""
        rng = np.random.default_rng(self.p["seed"])
        n = self.p["near"]
        black, edge = col("NEAR_BLACK"), col("CAB_GLASS")
        if "mesh" in n:
            c = self.torn_mesh(c, n["mesh"])
        if "garage" in n:
            c = self.tin_garage(c, n["garage"])
        wire = lambda a, b, sag: [(a[0] + (b[0] - a[0]) * k, a[1] + (b[1] - a[1]) * k + sag * 4 * k * (1 - k)) for k in np.linspace(0, 1, 40)]
        for a, b, sag, h in n.get("wires", []):
            c = self.line(c, wire(a, b, sag), h, black)
        if "pole" in n:
            c = self.line(c, n["pole"], n["poleHalf"], black)
        for a, b, h in n.get("arms", []):
            c = self.line(c, [a, b], [h, h], black)
        for x, y in n.get("insulators", []):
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

    def torn_mesh(self, c, m):
        """Chain-link right before the eye with a hole torn in it: you look at the place through the hole."""
        ang = np.arctan2(self.py - m["at"][1], self.px - m["at"][0])
        ragged = (noise(ang * 5 + 20, ang * 0 + 1, self.p["seed"] + 50) - 0.5) * m["ragged"]
        r = np.hypot((self.px - m["at"][0]) / m["r"][0], (self.py - m["at"][1]) / m["r"][1]) + ragged
        pull = np.exp(-np.maximum(r - 1, 0) * 3) * 7  # the wires hang slack towards the hole
        u, v = self.px + np.sin(self.py / 23) * 2, self.py - pull * np.cos((self.px - m["at"][0]) / 90)
        s = m["cell"]
        wire = (np.mod(u + v, s) < 1.35) | (np.mod(u - v, s) < 1.35)
        ends = np.mod(np.floor((u + v) / s) + np.floor((u - v) / s) * 3, 5) / 5 * m["frayed"]
        on = wire & (r > 1 + ends * 0.6)
        c = np.where(on[..., None], col("NEAR_BLACK"), c)
        lit = on & (np.mod(u + v, s) < 1.35) & (np.mod(u - v, s) < 1.35)
        c = np.where(lit[..., None], col("GLASS_DIRTY") * 0.7, c)
        for a, b, h in m["bars"]:
            c = self.line(c, [a, b], h, col("NEAR_BLACK"))
        return c

    def tin_garage(self, c, g):
        """The corner of a welded tin garage at the edge of the picture: pressed ribs, a low gable, rust from the ground up."""
        x0, x1 = g["x"]
        top = g["top"] + (self.px - x0) * g["slope"]
        on = (self.px >= x0) & (self.px < x1) & (self.py > top) & (self.py < g["foot"] + (self.px - x0) * g["footSlope"])
        rib = np.mod(self.px - x0, g["rib"])
        shade = np.where(rib < 2, 0.35, np.where(rib < 4, 1.5, 1.0))
        rust = fbm(self.px / 9, self.py / 26, self.p["seed"] + 60) + (self.py - g["top"]) / (g["foot"] - g["top"]) * 0.35 > 0.72
        coat = np.where(rust[..., None], col("RUST"), col(g["paint"])) * (shade * g["light"] * np.clip(1.25 - (self.px - x0) / (x1 - x0), 0.2, 1))[..., None]
        c = np.where(on[..., None], coat, c)
        roof = (self.px >= x0 - 5) & (np.abs(self.py - top) < 3)
        return np.where(roof[..., None], col("NEAR_BLACK"), c)

    def finish(self, c):
        b = self.p["bottom"]
        torn = (noise(self.px / 5, self.px * 0 + 3, self.p["seed"] + 95) - 0.5) * b.get("tuftsPx", 0)  # grass against the light
        k = 1 - step(b["from"], b["black"], self.py + torn)
        side = 1 - self.p.get("sideDark", 0.55) * step(0.36, 0.52, np.abs(self.px / W - 0.5))
        dark = col("NEAR_BLACK")
        if "dusk" in b:  # the ground goes on under the tip, only just seen: evening shadow, not a bar
            dusk = b["duskMost"] * (0.35 + 0.65 * fbm(self.px / 16, self.py / 4, self.p["seed"] + 97)) * (1 - step(345, 432, self.py) * 0.7)
            dark = dark + (col(b["dusk"]) - dark) * (dusk * step(b["from"], b["black"], self.py))[..., None]
        k = self.steps(k * side, 12)[..., None]
        k = np.maximum(k, b.get("keep", 0))  # what lies in the dark can still be guessed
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
        c = self.garden.grow(c) if "garden" in self.p else self.paint_lamp(c)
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
    cfg = json.loads((Path(os.environ.get("ART_JSON", ROOT / "data/loading_art.json"))).read_text(encoding="utf-8"))[place]
    out = Path(sys.argv[3]) if len(sys.argv) > 3 else ROOT / "materials/loading" / f"{place}.png"
    out.parent.mkdir(parents=True, exist_ok=True)
    img = Picture(cfg, sys.argv[2]).bake()
    Image.fromarray(img).save(out, optimize=True)
    sys.exit(0 if check(img) else 1)
