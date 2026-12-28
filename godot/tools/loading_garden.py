# The allotments of the loading screen (#1172) as somebody remembers them: a late golden evening, everything looked after.
# Used by tools/bake_loading_art.py when a place has "garden" in data/loading_art.json. The camera looked at a real 3D garden
# (loading_garden_stage.gd); its "ids" picture says which pixel belongs to what. Here every part gets its paint by its place
# in the world, and what grows is painted in at its spot in metres [x, z], so near things are large and far things small and
# pale by the same sum as the rest. The low sun stands ahead on the left: long shadows come towards the eye.
import json

import numpy as np
from PIL import Image

W, H = 768, 432


class Garden:
    def __init__(self, pic, col, step, noise, fbm):
        self.pic, self.col, self.step, self.noise, self.fbm = pic, col, step, noise, fbm
        self.g, self.s, self.seed = pic.p["garden"], pic.cfg["stage3d"], pic.p["seed"]
        self.rng = np.random.default_rng(self.seed)
        self.x, self.y = pic.px, pic.py
        names = (pic.root / "tools/loading_garden_stage.gd").read_text(encoding="utf-8")
        names = json.loads("[" + names.split("const IDS := [")[1].split("]")[0] + "]")
        red = np.asarray(Image.open(pic.dir / "ids.png").convert("RGB"))[..., 0]
        self.ids = np.round(red / 8).astype(int)
        self.num = {n: i for i, n in enumerate(names)}

    def on(self, *names):
        return np.isin(self.ids, [self.num[n] for n in names])

    def tones(self, names, v):
        """One of the named colours for every pixel, picked by v = 0..1."""
        c = np.array([self.col(n) for n in names])
        return c[(np.clip(v, 0, 0.9999) * len(names)).astype(int)]

    def ramp(self, names, v, steps=6):
        """The same, but running over from one colour to the next in a few dithered steps."""
        c = np.array([self.col(n) for n in names])
        k = np.clip(self.pic.steps(v, steps), 0, 1) * (len(names) - 1)
        i = np.minimum(k.astype(int), len(names) - 2)
        return c[i] + (c[i + 1] - c[i]) * (k - i)[..., None]

    # --- paint for the built things, by place on the thing ---
    def repaint(self, paint):
        g = self.g
        x, y, z = np.moveaxis(self.pic.world, -1, 0)
        d = self.pic.depth
        snap = lambda v, n: np.floor(v * n) / n
        sx, sy, sz = snap(x, 40), snap(y, 40), snap(z, 40)  # stains keep to the 40 pixels a metre of our textures
        n = self.noise
        seed = self.seed
        blotch = self.fbm(sx * 1.3 + sz * 0.9, sy * 1.6 + sz * 0.4, seed + 1)
        grain = n(sx * 23 + sz * 17, sy * 21, seed + 2)
        out = np.array(paint)

        def lay(names, colour, k=1.0):
            m = self.on(*names)
            out[m] = (colour * (k if np.isscalar(k) else k[..., None]))[m]

        # grass, worn bare along the path; the path wanders a little between its edges
        gx, gz = snap(x, 40), snap(z, 24)
        patch = self.fbm(gx / 1.7, gz / 1.7, seed + 30)
        blade = n(gx * 14, gz * 6, seed + 31)
        lawn = self.tones(g["grass"], patch * 0.8 + blade * 0.42 - 0.1)
        for x0, x1, wide, names in g["fields"]:  # the neighbours' beds behind the fence: straight rows, so they run together far away
            row = np.mod(x, wide) / wide
            crop = self.tones(names, np.abs(row - 0.5) * 2 * 0.75 + (blade - 0.5) * 0.35 + 0.12)
            lawn = np.where(((x > x0) & (x < x1) & (z < g["fieldsZ"][0]) & (z > g["fieldsZ"][1]))[..., None], crop, lawn)
        side = np.abs(x - self.path_x(z)) + (n(gx * 3, gz * 1.6, seed + 32) - 0.5) * 0.24
        clay = self.tones(g["clay"], blade * 0.45 + n(gx * 2.2, gz * 0.9, seed + 33) * 0.6)
        rut = np.abs(np.abs(x - self.path_x(z)) - 0.27) < 0.09
        ground = np.where((side < g["pathM"])[..., None], clay * np.where(rut, 0.8, 1.0)[..., None], lawn)
        ground = np.where(((side >= g["pathM"]) & (side < g["pathM"] + 0.12))[..., None], self.tones(["STRAW", "WOOL", "MOSS_LIGHT"], blade), ground)
        lay(["ground"], ground, 1.15)
        lay(["bed"], self.tones(["SOOT", "RUST", "VARNISH", "WOOD"], n(sx * 9, sz * 6, seed + 34) * 0.6 + patch * 0.4))

        # the fence: every picket its own old coat, dirt from the ground, worn tips
        run = np.where(z < -23.9, x, -z)
        each = np.floor(run / g["picketM"])
        coat = self.tones(g["picketPaint"], n(each * 7.7, each * 0 + 1, seed + 40))
        bare = n(snap(run, 40) * 13, sy * 11, seed + 41) + 0.18 * (y > 0.86) > 0.93
        coat = np.where(bare[..., None], self.col("GUARD_FUR"), coat)
        lay(["picket"], coat, np.clip(0.55 + y * 1.1, 0.5, 1.05))
        lay(["rail"], self.tones(["GUARD_FUR", "WALLPAPER_DARK", "ETERNIT"], blotch), np.clip(0.6 + y * 0.6, 0, 1.0))
        lay(["post"], self.tones(["GUARD_FUR_DARK", "GUARD_FUR", "WALLPAPER_DARK"], n(sx * 30, sy * 3, seed + 42)))

        # the hut: a blue limewash gone chalky, thin where the rain runs, off at the foot and round the corner; painted boards in the gable
        h = self.s["hut"]
        along = np.where(z > h["z"][0] - 0.05, x, -z)
        drip = n(snap(along, 14) * 6, y * 0.8, seed + 50)
        chalk = blotch * 0.62 + drip * 0.26 + grain * 0.16
        wall = self.ramp(g["wall"], (chalk - 0.5) * 1.5 + 0.5)
        foot = 0.32 + 0.55 * self.fbm(snap(along, 20) * 1.4, y * 0 + 3, seed + 51)
        damp = y < foot + 0.18
        wall = np.where(damp[..., None], wall * 0.80, wall)
        corner = np.where(z > h["z"][0] - 0.05, x - h["x"][0], h["z"][0] - z)
        worn = self.fbm(snap(along, 26) * 1.7 + 4, sy * 2.1, seed + 52) + np.clip(0.95 - y, 0, 1) * 0.34 + np.clip(0.5 - corner, 0, 1) * 0.12
        off, rim = worn > g["chipped"], worn > g["chipped"] - 0.03
        course = (np.mod(y, 0.15) < 0.02) | (np.mod(along + np.floor(y / 0.15) * 0.14, 0.28) < 0.02)
        brick = np.where(course[..., None], self.col("WHITEWASH_DARK"), self.tones(["BRICK_RED", "BRICK_LIGHT", "BRICK_RED"], n(np.floor(along / 0.28) * 3, np.floor(y / 0.15) * 5, seed + 53)))
        wall = np.where(rim[..., None], self.col("PLASTER") * 0.85, wall)
        wall = np.where(off[..., None], brick, wall)
        plank = np.floor(x / 0.2)
        gable = self.tones(g["gable"], n(plank * 5.3, plank * 0 + 2, seed + 54)) * (0.85 + 0.3 * n(sx * 26, sy * 2.5, seed + 55))[..., None]
        gable = np.where((np.mod(x, 0.2) < 0.022)[..., None], gable * 0.45, gable)
        gable = np.where((np.abs(y - h["low"]) < 0.05)[..., None], self.col("PLASTER") * 0.8, gable)
        wall = np.where(((y > h["low"] - 0.05) & (z > h["z"][0] - 0.05))[..., None], gable, wall)
        lay(["wall"], wall, 1 - 0.35 * self.step(h["low"] - 0.4, h["low"], y) * (z < h["z"][0] - 0.05))
        lay(["base"], self.tones(["ETERNIT", "WHITEWASH_DARK", "ETERNIT_DARK"], blotch * 0.8 + grain * 0.2))
        lay(["trim"], self.tones(["PAPER", "TEXT_PAPER", "WHITEWASH_LIGHT"], blotch * 0.8 + grain * 0.3), 0.92)
        board = np.floor(z / 0.14)
        door = self.tones(g["door"], n(board * 4.1, board * 0 + 5, seed + 56))
        lay(["door"], np.where((np.mod(z, 0.14) < 0.02)[..., None], door * 0.5, door), np.clip(0.7 + y * 0.25, 0, 1.05))
        sheet = np.floor(z / 0.62)
        tin = self.tones(g["roof"], n(sheet * 3.3, sheet * 0 + 9, seed + 57) * 0.55 + self.fbm(sx * 2.4, sz * 1.1, seed + 58) * 0.5)
        moss = self.fbm(sx * 1.8 + 9, sz * 1.5, seed + 59) > 0.66
        tin = np.where(moss[..., None], self.tones(["MOSS", "MOSS_LIGHT"], grain), tin)
        lay(["roof"], tin, np.where(np.mod(z, 0.62) < 0.05, 0.5, np.where(np.mod(z, 0.62) < 0.11, 1.1, 0.85)))
        bond = (np.mod(y, 0.13) < 0.025) | (np.mod(along + np.floor(y / 0.13) * 0.12, 0.24) < 0.025)
        stack = np.where(bond[..., None], self.col("WHITEWASH_DARK"), self.tones(["BRICK_RED", "BRICK_LIGHT", "BRICK_SOOT"], n(np.floor((x + z) / 0.24) * 3, np.floor(y / 0.13) * 5, seed + 60)))
        lay(["chimney"], stack, 1 - 0.5 * self.step(3.5, 4.1, y))
        lay(["bench"], self.tones(["VARNISH_LIGHT", "WOOL", "VARNISH"], n(sx * 20, sz * 3, seed + 61)))

        # lean-to: the real model, its boards painted; roofed in old tin
        b = np.floor((x * 0.4 - z) / 0.24)
        slat = self.tones(g["leanto"], n(b * 5.9, b * 0 + 4, seed + 62)) * np.where(np.mod(x * 0.4 - z, 0.24) < 0.035, 0.55, 1.0)[..., None]
        slat = np.where((y > 1.95)[..., None], self.tones(["ETERNIT", "BRICK_RED", "RUST_BRIGHT"], blotch), slat)
        lay(["leanto"], slat, np.clip(0.75 + y * 0.2, 0, 1.1))

        ends = np.mod(y, 0.17)
        lay(["log"], self.tones(["VARNISH", "VARNISH_LIGHT", "WOOL"], 1 - ends / 0.17 * 0.7 + (grain - 0.5) * 0.4))
        lay(["wellroof"], np.where((np.mod(x + z * 0.2, 0.2) < 0.03)[..., None], self.col("BRICK_SOOT"), self.tones(["BRICK_RED", "BRICK_LIGHT", "OXIDE_RED"], n(np.floor((x + z * 0.2) / 0.2) * 3, x * 0, seed + 63))))
        lay(["bucket"], self.tones(["BLUEPRINT", "EYE_IRIS_LIGHT"], blotch))
        lay(["line"], np.broadcast_to(self.col("GUARD_FUR_DARK"), out.shape))
        lay(["bark"], np.where((y < 0.75)[..., None], self.col("PLASTER"), self.tones(["WOOD_DARK", "WOOD", "GUARD_FUR"], n(sx * 30, sy * 4, seed + 64))))
        for z0, z1, names in g["cloths"]:
            m = self.on("cloth") & (z < z0) & (z > z1)
            fold = np.mod(z * 5 + y * 0.6, 1)
            tone = self.tones(names, np.mod(y / 0.17, 1) if len(names) > 1 else y * 0)
            out[m] = (tone * np.where(fold < 0.3, 0.8, 1.05)[..., None])[m]
        for h2, (wall_c, roof_c) in zip(self.s["neighbours"], g["neighbours"]):
            here = (x > h2["x"][0] - 0.6) & (x < h2["x"][1] + 0.6) & (z < h2["z"][0] + 0.6) & (z > h2["z"][1] - 0.6)
            m = here & self.on("farwall")
            out[m] = (self.tones(wall_c, np.mod(x / 0.8, 1)) * (0.9 + 0.2 * blotch)[..., None])[m]
            m = here & self.on("farroof")
            out[m] = (self.tones(roof_c, np.mod(z / 1.4, 1)))[m]
        return out

    def path_x(self, z):
        """The middle of the trodden path at a distance: straight on, with a slight sway."""
        return self.g["pathSwayM"] * np.sin(z * 0.45) * self.step(0, 5, -z)

    # --- distance ---
    def air(self, c, d):
        """Everything goes paler and bluer with distance, in the same hard steps for the built and the painted things."""
        a = self.g["air"]
        k = np.clip((np.asarray(d, float) - a["fromM"]) / (a["toM"] - a["fromM"]), 0, 1) ** a["power"] * a["most"]
        return c + (self.col(a["colour"]) * a["light"] - c) * k[..., None] if np.ndim(k) else c + (self.col(a["colour"]) * a["light"] - c) * k

    def in_place(self, c, sky):
        """The lit garden with the air between, in front of everything that is far."""
        self.sun = self.pic.sunlit
        eye = self.pic.cfg["camera"]["at"]
        self.horizon = self.spot(0, eye[2] - 1e5)[1]
        far = self.on("none", "mast") | self.on("ground") & (self.pic.depth > self.g["woodsM"])
        return np.where(far[..., None], self.background(sky), self.air(c, self.pic.depth))

    def background(self, sky):
        """Sky, the mast faint in front of it, then three woods one before the other, each darker, greener and taller at the edges."""
        g = self.g
        c = np.array(sky)
        m = self.on("mast")
        c[m] = c[m] + (self.col(g["mast"]["colour"]) - c[m]) * g["mast"]["strength"]
        for i, w in enumerate(g["woods"]):
            rng = np.random.default_rng(self.seed + 500 + i)
            top = np.full((H, W), 999.0)
            lit = np.zeros((H, W))
            x = -40.0
            while x < W + 40:
                r = rng.uniform(*w["crownPx"])
                e = np.clip((abs(x - w["lowAt"]) - w["flatPx"]) / 330, 0, 1.2)
                cy = w["y"] - w["rise"] * e ** 1.3 + rng.uniform(-0.45, 0.45) * r
                ragged = (self.noise(self.x / max(r * 0.22, 1.6), self.y / max(r * 0.2, 1.6), self.seed + i * 31 + int(x)) - 0.5) * 0.45
                q = np.hypot((self.x - x) / r, (self.y - cy) / (r * 1.05)) + ragged
                in_it = (q < 1) | (np.abs(self.x - x) < r * 0.8 + ragged * r) & (self.y > cy)
                shade = -(self.x - x) / r * 0.35 - (self.y - cy) / r * 0.42 + ragged * 1.1 + rng.uniform(-0.1, 0.1)
                front = in_it & (cy + r * 1.05 > top - 900)
                lit = np.where(front, shade, lit)
                top = np.where(in_it, 0.0, top)
                x += r * rng.uniform(0.75, 1.25)
            on = (top < 1) & (self.y < self.horizon + 20)
            v = self.pic.steps(np.clip(0.42 + lit * 0.5, 0, 0.999), 4)
            ramp = np.array([self.col(n) for n in w["ramp"]])
            k = v * (len(ramp) - 1)
            j = np.minimum(k.astype(int), len(ramp) - 2)
            tone = ramp[j] + (ramp[j + 1] - ramp[j]) * (k - j)[..., None]
            mist = self.step(w["y"] - 6, self.horizon + 4, self.y) * w["mist"]  # evening mist at its foot parts it from the next one
            haze = self.col(g["air"]["colour"]) * g["air"]["light"]
            tone = tone + (haze - tone) * np.clip(w["pale"] + mist * (1 - w["pale"]), 0, 1)[..., None]
            c = np.where(on[..., None], tone, c)
        return c

    # --- brushes: hard pixels, depth-tested against the real stage; feet are spots in the world ---
    def spot(self, x, z, y=0.0):
        """Where a point of the garden is in the picture, how many pixels a metre has there, and how far it is."""
        q = np.array([x, y, z], float)
        px, py = self.pic.project(q)
        eye, _, _, f, t = self.pic._axes()
        d = float((q - eye) @ f)
        return float(px), float(py), H / 2 / t / max(d, 0.1), d

    def cut(self, x0, y0, x1, y1):
        a, b = int(np.clip(np.floor(x0), 0, W)), int(np.clip(np.floor(y0), 0, H))
        return slice(b, max(b, int(np.clip(np.ceil(y1), 0, H)))), slice(a, max(a, int(np.clip(np.ceil(x1), 0, W))))

    def put(self, c, s, mask, colour, d):
        mask = mask & (self.pic.depth[s] > d - 0.3)
        colour = self.air(np.asarray(colour), d)
        c[s] = np.where(mask[..., None], colour, c[s])

    def light(self, x, z):
        """Does the sun reach this spot, or does something's shadow lie on it?"""
        px, py, _, d = self.spot(x, z)
        i, j = int(np.clip(py, 0, H - 1)), int(np.clip(px, 0, W - 1))
        dark = self.g["nearDark"] + (1 - self.g["nearDark"]) * self.step(*self.g["nearM"], np.array(d))
        return (1.0 if self.sun[i, j] or py >= H else self.g["inShade"]) * dark

    def blob(self, c, at, r, names, d, k=1.0, squash=1.0, rough=0.35):
        """A round thing lit from the upper left, in as many hard tones as it has names (dark first)."""
        s = self.cut(at[0] - r * 1.3, at[1] - r * squash * 1.3, at[0] + r * 1.3 + 1, at[1] + r * squash * 1.3 + 1)
        x, y = self.x[s], self.y[s]
        dx, dy = (x - at[0]) / r, (y - at[1]) / (r * squash)
        n = self.noise(x / max(r * 0.28, 1.3), y / max(r * 0.24, 1.3), int(abs(at[0] * 3 + at[1]))) - 0.5
        v = 0.52 - dx * 0.30 - dy * 0.36 + n * 0.55 + (self.pic.bayer[s] - 0.5) * 0.12
        self.put(c, s, np.hypot(dx, dy) + n * rough < 1, self.tones(names, v) * k, d)

    def rect(self, c, x0, y0, x1, y1, colour, d):
        x0, y0 = round(x0), round(y0)
        s = self.cut(x0, y0, max(round(x1), x0 + 1), max(round(y1), y0 + 1))
        self.put(c, s, np.ones(self.x[s].shape, bool), colour, d)

    def stroke(self, c, a, b, half, colour, d, thin=None):
        """A line from a to b; half = half its thickness, thin = the same at the far end."""
        ax, ay, bx, by = *a, *b
        s = self.cut(min(ax, bx) - half - 1, min(ay, by) - half - 1, max(ax, bx) + half + 1, max(ay, by) + half + 1)
        x, y = self.x[s], self.y[s]
        t = np.clip(((x - ax) * (bx - ax) + (y - ay) * (by - ay)) / max((bx - ax) ** 2 + (by - ay) ** 2, 1e-6), 0, 1)
        w = np.maximum(half + ((half if thin is None else thin) - half) * t, 0.55)
        self.put(c, s, np.hypot(x - ax - t * (bx - ax), y - ay - t * (by - ay)) < w, colour, d)

    def leaf(self, c, root, tip, wide, names, d, k):
        """A big pointed leaf with a pale rib; dark on one half."""
        (ax, ay), (bx, by) = root, tip
        long = max(np.hypot(bx - ax, by - ay), 1)
        s = self.cut(min(ax, bx) - wide, min(ay, by) - wide, max(ax, bx) + wide + 1, max(ay, by) + wide + 1)
        x, y = self.x[s], self.y[s]
        t = ((x - ax) * (bx - ax) + (y - ay) * (by - ay)) / long ** 2
        q = ((x - ax) * (by - ay) - (y - ay) * (bx - ax)) / long
        w = wide * np.clip(np.sin(np.clip(t, 0, 1) ** 0.6 * np.pi), 0, 1)
        n = self.noise(x / 2.5, y / 2.5, self.seed + 77)
        v = np.where(q * np.sign(bx - ax + 0.01) > 0, 0.68, 0.30) + (n - 0.5) * 0.35
        self.put(c, s, (np.abs(q) < w) & (t > 0) & (t < 1), self.tones(names, v) * k, d)
        if wide > 4:
            self.stroke(c, root, (ax + (bx - ax) * 0.85, ay + (by - ay) * 0.85), 0.7, self.col("LICHEN") * k * 0.8, d)

    # --- what grows and stands ---
    def sunflower(self, c, x, z, tall):
        px, py, s, d = self.spot(x, z)
        k, col = self.light(x, z), self.col
        lean = self.rng.uniform(-0.12, 0.12) * s
        hx, hy = px + lean, py - tall * s
        self.stroke(c, (px, py), (hx, hy), max(0.024 * s, 0.7), col("MOSS") * k, d)
        if s > 40:
            self.stroke(c, (px - 0.016 * s, py), (hx - 0.016 * s, hy), max(0.006 * s, 0.6), col("LICHEN") * k, d)
        for i in range(8):
            t, side = 0.14 + 0.095 * i, 1 if i % 2 else -1
            at = (px + lean * t, py - tall * s * t)
            r = (0.40 - 0.028 * i) * s * self.rng.uniform(0.85, 1.1)
            self.leaf(c, at, (at[0] + side * r, at[1] + r * self.rng.uniform(0.1, 0.75)), r * 0.30, ["GRASS_DULL", "MOSS", "MOSS_LIGHT"], d, k)
        r = self.rng.uniform(0.15, 0.19) * s
        q = self.cut(hx - r * 1.2, hy - r * 1.2, hx + r * 1.2 + 1, hy + r * 1.2 + 1)
        dx, dy = self.x[q] - hx, (self.y[q] - hy) * 1.1
        ang, rad, a0 = np.arctan2(dy, dx), np.hypot(dx, dy), self.rng.uniform(0, 6)
        for layer, (n, reach) in enumerate(((13, 1.0), (11, 0.86))):
            petal = np.abs(np.sin((ang + a0 + layer) * n / 2))
            on = rad < r * reach * (0.62 + 0.38 * petal ** 0.7)
            v = 0.62 - (dx + dy) / r * 0.28 + (petal - 0.6) * 0.5 - layer * 0.12
            self.put(c, q, on, self.tones(["COPPER_DARK", "SAFETY_YELLOW_FADED", "BRASS", "BRASS"], v) * k, d)
        seeds = self.noise(self.x[q] / 1.7, self.y[q] / 1.7, self.seed + 5)
        v = 0.55 - (dx + dy) / r * 0.5 + (seeds - 0.5) * 0.7 - (rad < r * 0.22) * 0.25
        self.put(c, q, rad < r * 0.46, self.tones(["SOOT", "WOOD_DARK", "WOOD", "VARNISH_LIGHT"], v) * k, d)

    def cabbage(self, c, x, z):
        x += self.rng.uniform(-0.04, 0.04)
        px, py, s, d = self.spot(x, z, 0.12)
        r, k = self.rng.uniform(0.19, 0.25) * s, self.light(x, z)
        y = py - r * 0.35
        if r > 5:
            for a in np.linspace(0.2, np.pi - 0.2, 6) if r < 9 else [*np.linspace(np.pi + 0.3, 2 * np.pi - 0.3, 4), *np.linspace(0.05, np.pi - 0.05, 6)]:
                at = (px + np.cos(a) * r * 0.72, y + np.sin(a) * r * 0.36 + r * 0.1)
                self.blob(c, at, r * 0.52, ["GRASS_DULL", "GAS_BOTTLE_GREEN", "OIL_GREEN_LIGHT", "LICHEN"], d, k, 0.78, 0.25)
                if r > 9:
                    self.stroke(c, (px + np.cos(a) * r * 0.25, y + np.sin(a) * r * 0.1), (at[0] + np.cos(a) * r * 0.3, at[1] + np.sin(a) * r * 0.2), 0.7, self.col("LAMPERIA_PALE") * k * 0.8, d)
        else:
            self.blob(c, (px, y + r * 0.2), r, ["GRASS_DULL", "GAS_BOTTLE_GREEN", "OIL_GREEN_LIGHT"], d, k, 0.62, 0.4)
        self.blob(c, (px, y - r * 0.12), max(r * 0.55, 1.2), ["GAS_BOTTLE_GREEN", "OIL_GREEN_LIGHT", "LICHEN", "LAMPERIA_PALE"], d, k, 0.85, 0.15)

    def dahlia(self, c, x, z, size, names):
        px, py, s, d = self.spot(x, z)
        k, r = self.light(x, z), size * s
        y = py - r * 0.95
        for dx, dy, q in ((0, 0.2, 0.95), (-0.5, 0.35, 0.6), (0.5, 0.4, 0.6), (0, -0.25, 0.75)):
            self.blob(c, (px + dx * r, y + dy * r), r * q, ["GRASS_DULL", "MOSS", "GAS_BOTTLE_GREEN", "MOSS_LIGHT"], d, k, 0.95, 0.5)
        for i in range(16):
            a, q = self.rng.uniform(0, 6.28), self.rng.uniform(0.05, 1.0) ** 0.6
            f, b = (px + np.cos(a) * r * q * 1.05, y - r * 0.1 + np.sin(a) * r * q * 0.95), max(self.rng.uniform(0.045, 0.07) * s, 0.9)
            name = names[i % len(names)]
            m = self.cut(f[0] - b * 1.3, f[1] - b * 1.3, f[0] + b * 1.3 + 1, f[1] + b * 1.3 + 1)
            dx, dy = self.x[m] - f[0], self.y[m] - f[1]
            rad = np.hypot(dx, dy * 1.15)
            petal = 0.82 + 0.18 * np.cos(np.arctan2(dy, dx) * 7 + i)
            tone = self.col(name) * np.where(rad > b * 0.62, 0.78, 1.0)[..., None]
            tone = np.where((rad < b * 0.28)[..., None], self.col("BRASS"), tone) if b > 3 else tone
            self.put(c, m, rad < b * petal, tone * k, d)

    def tree(self, c, x, z, tall, r, fruit):
        """A round apple tree: the sun behind it on the left lights the rim, the belly stays dark."""
        px, py, s, d = self.spot(x, z)
        col = self.col
        fork = (px + 0.03 * tall * s, py - 0.42 * tall * s)
        for dx in (-0.75, -0.3, 0.35, 0.8):
            self.stroke(c, fork, (px + dx * r * s, py - 0.68 * tall * s), 0.045 * s, col("WOOD_DARK"), d, 0.015 * s)
        cy = py - 0.70 * tall * s
        crown = [(0, 0, 0.8), (-0.62, 0.22, 0.5), (0.62, 0.22, 0.5), (-0.38, -0.32, 0.52), (0.4, -0.3, 0.5), (0, -0.55, 0.45), (-0.85, 0.02, 0.36), (0.88, -0.02, 0.36), (0.05, 0.38, 0.5)]
        crown += [(self.rng.uniform(-0.95, 0.95), self.rng.uniform(-0.6, 0.45), self.rng.uniform(0.16, 0.28)) for _ in range(16)]
        for i, (dx, dy, q) in enumerate(crown):
            light = 0.92 - 0.22 * dx - 0.42 * dy
            names = ["GRASS_DULL", "MOSS", "GAS_BOTTLE_GREEN", "MOSS_LIGHT", "LICHEN"] if i < 9 else ["MOSS", "GAS_BOTTLE_GREEN", "MOSS_LIGHT", "WOOL"]
            self.blob(c, (px + dx * r * s, cy + dy * r * s), q * r * s, names, d, light, 0.88, 0.7)
        for _ in range(fruit):
            a, q = self.rng.uniform(0, 6.28), self.rng.uniform(0.1, 1) ** 0.5
            f = (px + np.cos(a) * q * 0.95 * r * s, cy + np.sin(a) * q * 0.7 * r * s)
            b = max(0.055 * s, 0.8)
            m = self.cut(f[0] - b, f[1] - b, f[0] + b + 1, f[1] + b + 1)
            self.put(c, m, np.hypot(self.x[m] - f[0], self.y[m] - f[1]) < b, col("GUARD_NOSE"), d)
            if b > 1.4:
                self.rect(c, f[0] - 1, f[1] - 1, f[0], f[1], col("PAPER"), d)

    def tuft(self, c, x, z, tall, name):
        px, py, s, d = self.spot(x, z)
        k = self.light(x, z)
        for i in range(5 if s > 25 else 2):
            lean = self.rng.uniform(-0.5, 0.5) * tall * s
            self.stroke(c, (px + (i - 2) * 0.03 * s, py), (px + (i - 2) * 0.03 * s + lean, py - tall * s * self.rng.uniform(0.6, 1)), max(0.008 * s, 0.6), self.col(name) * k, d, 0.4)

    def watering_can(self, c, x, z, y):
        """An enamel can hung on the near post by its handle."""
        px, py, s, d = self.spot(x, z, y)
        d -= 0.2
        k, col = self.g["canLight"], self.col
        w, h = 0.13 * s, 0.24 * s
        self.stroke(c, (px - w * 0.8, py + 0.13 * s), (px, py), 0.011 * s, col("GUARD_FUR") * k, d)
        self.stroke(c, (px, py), (px + w * 0.8, py + 0.13 * s), 0.011 * s, col("GUARD_FUR") * k, d)
        top = py + 0.12 * s
        self.stroke(c, (px + w * 0.8, top + h * 0.85), (px + w * 2.35, top + h * 0.02), 0.026 * s, col("BLUEPRINT") * k, d, 0.015 * s)
        self.stroke(c, (px + w * 2.2, top - h * 0.10), (px + w * 2.55, top + h * 0.14), 0.022 * s, col("EYE_IRIS_LIGHT") * k, d)
        m = self.cut(px - w * 1.1, top - 1, px + w * 1.1 + 1, top + h + 1)
        dx, dy = (self.x[m] - px) / w, (self.y[m] - top) / h
        on = (np.abs(dx) < 0.88 + 0.12 * dy) & (dy > 0) & (dy < 1)
        chip = self.noise(self.x[m] / 4, self.y[m] / 3, self.seed + 8) + np.abs(dy - 0.5) * 0.5 > 1.04
        tone = self.tones(["TEXT_PAPER", "EYE_IRIS_LIGHT", "BLUEPRINT", "BLUEPRINT", "GUARD_OLD_CAP_TOP"], 0.45 + dx * 0.42 + (self.pic.bayer[m] - 0.5) * 0.2)
        tone = np.where(((dy < 0.08) | (np.abs(dy - 0.72) < 0.04))[..., None], col("TEXT_PAPER"), tone)
        self.put(c, m, on, np.where(chip[..., None], col("SOOT"), tone) * k, d)

    def smoke(self, c):
        g = self.g["smoke"]
        px, py, s, d = self.spot(*g["at"])
        for i in range(90):
            k = i / 89
            x = px + g["driftPx"][0] * k ** 1.4 + np.sin(k * 8) * 5 * k
            y = py + g["driftPx"][1] * k ** 0.8 - 2
            r = 3.5 + g["widePx"] * k
            m = self.cut(x - r * 1.5, y - r * 1.5, x + r * 1.5, y + r * 1.5)
            n = self.noise(self.x[m] / 4, self.y[m] / 3.4, self.seed + 200 + i) - 0.5
            on = (np.hypot(self.x[m] - x, (self.y[m] - y) * 1.3) / r + n * 0.8 < 0.9) & (self.pic.bayer[m] > 0.1 + 0.8 * k)
            self.put(c, m, on, self.col("EYE_WET" if i % 3 == 0 else "WHITEWASH_DARK"), d)

    def windows(self, c):
        """Lamplight behind short curtains; everything in the wall's own metres, so the panes run away with the wall."""
        x, y, z = np.moveaxis(self.pic.world, -1, 0)
        h = self.s["hut"]
        for list_name, along in (("sideWindows", -z), ("frontWindows", x)):
            for w in h[list_name]:
                a0, a1 = sorted((abs(w[0]), abs(w[1])))
                m = self.on("glass") & (along > a0 - 0.05) & (along < a1 + 0.05) & (y > w[2] - 0.05) & (y < w[3] + 0.05)
                m &= (z > h["z"][0] - 0.1) if list_name == "frontWindows" else (z < h["z"][0] - 0.1)
                u, v = (along - a0) / (a1 - a0) * 2 - 1, (y - w[2]) / (w[3] - w[2])
                glow = self.pic.steps(1.08 - np.hypot(u * 0.75, (v - 0.72) * 1.1), 5)[..., None]
                room = self.col("COPPER_DARK") * 0.8 + (self.col("TORCH_BULB") - self.col("COPPER_DARK") * 0.8) * glow
                pot = (np.abs(u - 0.45) < 0.13) & (v < 0.2) | (np.hypot((u - 0.45) * 0.9, (v - 0.33) * 1.5) + (self.noise(self.x / 2, self.y / 2, 3) - 0.5) * 0.12 < 0.25)
                room = np.where(pot[..., None], self.tones(["OXIDE_RED", "MOSS"], (v > 0.2) * 0.9), room)
                room = np.where(((v < 0.07) | (np.abs(u + 0.4) < 0.17) & (v < 0.3) & (v > 0.05))[..., None], self.col("RUST"), room)  # a table, a jug
                lace = (v > 0.93 - np.maximum(np.abs(u) - 0.22, 0) ** 1.5 * 1.25) | (v > 0.9)
                fold = np.where(np.mod(u * 6, 1) < 0.4, 0.72, 0.95)[..., None]
                room = np.where(lace[..., None], self.col("PAPER") * fold, room)
                c = np.where(m[..., None], room, c)
        return np.where(self.on("farglass")[..., None], self.col("SODIUM_LAMP") * 0.62, c)

    def sill_flowers(self, c):
        """A box of flowers under every window, hung on the wall."""
        h = self.s["hut"]
        for w in h["frontWindows"] + h["sideWindows"]:
            side = w[0] < 0
            for i in range(22):
                t = (i % 11 + 0.5) / 11
                a = w[0] + (w[1] - w[0]) * (t * 1.16 - 0.08)
                at = (h["x"][0] - 0.12, a) if side else (a, h["z"][0] + 0.12)
                px, py, s, d = self.spot(at[0], at[1], w[2] - (0.13 if i < 11 else self.rng.uniform(-0.06, 0.1)))
                d -= 0.12
                k = 1.0 if side else 0.62
                if i < 11:
                    self.rect(c, px - 0.055 * s, py, px + 0.055 * s, py + 0.13 * s, self.col("BRICK_SOOT") * k * 1.2, d)
                    self.blob(c, (px, py - 0.03 * s), 0.075 * s, ["GRASS_DULL", "MOSS", "MOSS_LIGHT"], d, k, 0.9, 0.5)
                else:
                    b = max(0.03 * s, 0.8)
                    self.blob(c, (px, py), b, [["BRICK_RED", "GUARD_NOSE"], ["GUARD_SKIN_YOUNG", "EYE_WET"], ["GUARD_NOSE", "BRICK_LIGHT"]][i % 3], d, k + 0.15, 1.0, 0.2)

    def grow(self, c):
        """Plants from far to near over the lit picture, so that the near ones stand in front."""
        g, s = self.g, self.s
        c = np.array(self.windows(c))
        self.smoke(c)
        self.sill_flowers(c)
        jobs = []
        for x, z, tall, r, *fruit in s["trees"]:
            jobs.append((z, "tree", (x, z, tall, r, fruit[0] if fruit else 0)))
        for x, z, tall in s["sunflowers"]:
            jobs.append((z, "sunflower", (x, z, tall)))
        for (x, z, r), names in zip(s["dahlias"], g["dahlias"]):
            jobs.append((z, "dahlia", (x, z, r, names)))
        for x, z0, z1, n in s["cabbages"]:
            jobs += [(z, "cabbage", (x, z)) for z in np.linspace(z0, z1, int(n))]
        for _ in range(g["tufts"]):  # as many to the square metre far away as near: they thicken with distance by themselves
            z, x = -self.rng.uniform(2.6, 34), self.rng.uniform(-9, 8)
            bed = any(abs(x - b[0]) < b[1] / 2 + 0.05 and b[3] < z < b[2] for b in s["beds"])
            hut = s["hut"]["x"][0] - 0.1 < x < 6.2 and s["hut"]["z"][1] < z < s["hut"]["z"][0]
            if not bed and not hut and abs(x) > g["pathM"]:
                jobs.append((z, "tuft", (x, z, self.rng.uniform(0.07, 0.2), g["tuftPaint"][self.rng.integers(len(g["tuftPaint"]))])))
        p = s["nearPost"]
        jobs.append((p["at"][1] + 0.09, "watering_can", (p["at"][0], p["at"][1] + 0.09, p["canM"])))
        for _, what, args in sorted(jobs, key=lambda j: j[0]):
            getattr(self, what)(c, *args)
        return c
