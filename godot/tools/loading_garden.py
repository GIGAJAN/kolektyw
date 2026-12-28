# The allotments of the loading screen (#1172) as somebody remembers them: a late golden evening, everything looked after.
# Used by tools/bake_loading_art.py when a place has "garden" in data/loading_art.json: the real place gets new paint on its
# boards, grass and a path, and what grows is painted in. Spots are [x, y of the foot] in the 768x432 picture; how big a thing
# is there follows from the ground under it, so all sizes stay in metres.
import numpy as np

W, H = 768, 432


class Garden:
    def __init__(self, pic, col, step, noise, fbm):
        self.pic, self.col, self.step, self.noise, self.fbm = pic, col, step, noise, fbm
        self.g, self.seed = pic.p["garden"], pic.p["seed"]
        self.rng = np.random.default_rng(self.seed)
        self.x, self.y = pic.px, pic.py

    # --- new paint on the real things ---
    def repaint(self, paint):
        g, col = self.g, self.col
        x, y, z = np.moveaxis(self.pic.world, -1, 0)
        solid = ~self.pic.sky
        for h in g["houses"]:
            x0, x1, z0, z1, y0, y1 = h["box"]
            on = solid & (x > x0) & (x < x1) & (z > z0) & (z < z1) & (y > y0) & (y < y1)
            lum = paint.mean(-1)
            mean = np.median(lum[on])
            keep = np.clip((lum / mean) ** h["wear"], 0.55, 1.35)  # whole boards: the old picture only shows through
            along = np.floor((x * h["along"][0] + z * h["along"][1]) / h["boardM"])
            pick = (self.noise(along * 7.3, along * 0 + 2, self.seed + 3) * len(h["paint"]) * 0.999).astype(int)
            coat = np.array([col(n) for n in h["paint"]])[pick]
            edge = np.mod(x * h["along"][0] + z * h["along"][1], h["boardM"]) < h["gapM"]
            coat = coat * np.where(edge, 0.55, 1.0)[..., None]
            paint = np.where(on[..., None], coat * keep[..., None] * h["tone"], paint)
        ground = solid & (np.abs(y) < 0.16) & (self.pic.depth < 60)
        far = np.full((H, W), 99.0)
        for (ax, az), (bx, bz) in zip(g["path"][:-1], g["path"][1:]):
            t = np.clip(((x - ax) * (bx - ax) + (z - az) * (bz - az)) / ((bx - ax) ** 2 + (bz - az) ** 2), 0, 1)
            far = np.minimum(far, np.hypot(x - ax - t * (bx - ax), z - az - t * (bz - az)))
        gx, gz = np.floor(x * 14) / 14, np.floor(z * 14) / 14
        patch, blade = self.fbm(gx / 1.9, gz / 1.9, self.seed + 30), self.noise(self.x / 1.5, self.y / 3.2, self.seed + 31)
        pick = np.clip(patch * 0.75 + blade * 0.45 - 0.1, 0, 0.999)
        grass = np.array([col(n) for n in g["grass"]])[(pick * len(g["grass"])).astype(int)]
        path = far + (patch - 0.5) * 0.9 < g["pathM"]
        clay = np.array([col(n) for n in g["clay"]])[(np.clip(blade * 0.7 + patch * 0.3, 0, 0.999) * len(g["clay"])).astype(int)]
        paint = np.where(ground[..., None], np.where(path[..., None], clay, grass) * 1.2, paint)
        for x0, y0, w, h, name in g["cloths"]:
            box = (self.x > x0) & (self.x < x0 + w) & (self.y > y0) & (self.y < y0 + h) & (self.pic.depth < 18) & (paint.mean(-1) > 0.05)
            paint = np.where(box[..., None], col(name) * np.where(np.mod(self.x - x0, 6) < 2, 0.8, 1.0)[..., None], paint)
        return paint

    def wood(self, c):
        """The wood behind: round crowns in evening haze, warm where the low sun touches them, cooler at the foot."""
        g = self.g["wood"]
        tree = (self.pic.depth > g["fromM"]) & ~self.pic.sky
        near = lambda m: sum(np.roll(np.roll(m, i, 0), j, 1) for i in range(-8, 9, 2) for j in range(-8, 9, 2)) / 81
        on = tree | self.pic.sky & (near(tree.astype(float)) > 0.5)  # single holes between the needles only sparkle: close them
        lump = self.fbm(self.x / 17, self.y / 11, self.seed + 80, 3)
        lit = lump - np.roll(np.roll(lump, 4, 0), 5, 1)  # the side of every lump that looks up and at the sun
        first = on & ~np.roll(on, 3, 0)
        v = np.clip(0.42 + lit * 1.5 + first * 0.25 - (self.y - g["topY"]) / 230 + (lump - 0.5) * 0.4, 0, 0.999)
        v = self.pic.steps(v, 7)
        ramp = np.array([self.col(n) for n in g["ramp"]])
        k = v * (len(ramp) - 1)
        i = np.minimum(k.astype(int), len(ramp) - 2)
        tone = ramp[i] + (ramp[i + 1] - ramp[i]) * (k - i)[..., None]
        tone = tone + (self.col(g["haze"]) - tone) * (self.step(g["hazeY"][0], g["hazeY"][1], self.y) * g["hazeMost"])[..., None]
        c = np.where(on[..., None], tone, c)
        x0, x1, z0, z1 = self.g["mast"]["box"]
        x, y, z = np.moveaxis(self.pic.world, -1, 0)
        mast = (x > x0) & (x < x1) & (z > z0) & (z < z1) & (y > 0.25) & ~self.pic.sky | (self.pic.depth > 90) & ~self.pic.sky
        return np.where(mast[..., None], c + (self.col(self.g["mast"]["haze"]) - c) * self.g["mast"]["most"], c)

    # --- brushes: hard pixels, depth-tested against the real place ---
    def scale(self, foot):
        """Pixels in a metre and the depth for a thing standing on the ground at that pixel."""
        d = self.pic.depth[int(np.clip(foot[1], 0, H - 1)), int(np.clip(foot[0], 0, W - 1))]
        eye, _, _, _, t = self.pic._axes()
        horizon = H / 2 * (1 + np.tan(np.radians(self.pic.cfg["camera"]["at"][4])) / t)
        s = max(foot[1] - horizon, 4) / eye[1]
        return s, H / 2 / t / s

    def put(self, c, mask, colour, d):
        mask = mask & ((self.pic.depth > d - 0.4) | self.pic.sky)
        return np.where(mask[..., None], colour, c)

    def light(self, foot):
        """How much of the sun reaches a thing: the long evening shadow lies over the front of the garden."""
        return 1.0 if self.sun[int(min(foot[1], H - 1)), int(np.clip(foot[0], 0, W - 1))] else self.g["inShade"]

    def blob(self, c, at, r, names, d, k=1.0, squash=1.0, rough=0.35):
        """A round thing lit from the upper left, in as many hard tones as it has names (dark first)."""
        dx, dy = (self.x - at[0]) / r, (self.y - at[1]) / (r * squash)
        n = self.noise(self.x / max(r * 0.28, 1.3), self.y / max(r * 0.24, 1.3), int(at[0] * 3 + at[1])) - 0.5
        on = np.hypot(dx, dy) + n * rough < 1
        v = 0.52 - dx * 0.30 - dy * 0.36 + n * 0.55 + (self.pic.bayer - 0.5) * 0.12
        i = np.clip(v * len(names), 0, len(names) - 1).astype(int)
        return self.put(c, on, np.array([self.col(m) for m in names])[i] * k, d)

    def rect(self, c, x0, y0, x1, y1, colour, d):
        x0, y0, x1, y1 = (round(v) for v in (x0, y0, x1, y1))
        return self.put(c, (self.x > x0) & (self.x < max(x1, x0 + 1)) & (self.y > y0) & (self.y < max(y1, y0 + 1)), colour, d)

    def stroke(self, c, a, b, half, colour, d):
        ax, ay, bx, by = *a, *b
        t = np.clip(((self.x - ax) * (bx - ax) + (self.y - ay) * (by - ay)) / max((bx - ax) ** 2 + (by - ay) ** 2, 1e-6), 0, 1)
        return self.put(c, np.hypot(self.x - ax - t * (bx - ax), self.y - ay - t * (by - ay)) < half, colour, d)

    def long_shadow(self, c, foot, tall, wide):
        """The low sun stands behind the left shoulder: every thing lays a shadow several times its height to the right."""
        s, _ = self.scale(foot)
        far, rise = tall * self.g["shadowLong"] * s, self.g["shadowRise"]
        t = (self.x - foot[0]) / far
        mid = foot[1] - t * far * rise
        half = wide * s * 0.16 * (0.5 + 0.8 * np.clip(t * 1.6, 0, 1)) + (self.noise(self.x / 5, self.y / 2, self.seed + 70) - 0.5) * 2
        on = (t > 0) & (t < 1) & (np.abs(self.y - mid) < half) & (np.abs(self.pic.world[..., 1]) < 0.16) & ~self.pic.sky
        return np.where(on[..., None], c * np.array([0.55, 0.60, 0.72]), c)

    # --- what grows and stands ---
    def sunflower(self, c, foot, tall):
        s, d = self.scale(foot)
        k, x, y, col = self.light(foot), foot[0], foot[1], self.col
        top, lean = y - tall * s, self.rng.uniform(-0.12, 0.12) * s
        c = self.stroke(c, (x, y), (x + lean, top), max(0.022 * s, 0.7), col("MOSS") * k, d)
        for i in range(5):
            h, side = y - tall * s * (0.2 + 0.14 * i), 1 if i % 2 else -1
            c = self.blob(c, (x + side * 0.15 * s, h), 0.15 * s, ["GRASS_DULL", "MOSS", "MOSS_LIGHT"], d, k, 0.5)
        r, hx, hy = self.rng.uniform(0.15, 0.2) * s, x + lean, top
        ang, rad = np.arctan2(self.y - hy, self.x - hx), np.hypot(self.x - hx, (self.y - hy) * 1.1)
        petals = rad < r * (0.86 + 0.18 * np.cos(ang * 11))
        c = self.put(c, petals, np.where((self.x - hx + self.y - hy < -r * 0.2)[..., None], col("BRASS"), col("SAFETY_YELLOW_FADED")) * k, d)
        return self.put(c, rad < r * 0.48, np.where((self.x - hx + self.y - hy < 0)[..., None], col("WOOD"), col("WOOD_DARK")) * k, d)

    def cabbage(self, c, foot):
        s, d = self.scale(foot)
        r = self.rng.uniform(0.17, 0.23) * s
        k, x, y = self.light(foot), foot[0], foot[1] - r * 0.5
        c = self.blob(c, (x, y + r * 0.15), r, ["GRASS_DULL", "GAS_BOTTLE_GREEN", "OIL_GREEN_LIGHT", "LICHEN"], d, k, 0.62, 0.5)
        return self.blob(c, (x, y - r * 0.1), r * 0.5, ["OIL_GREEN_LIGHT", "LICHEN", "LAMPERIA_PALE"], d, k, 0.8, 0.2)

    def dahlia(self, c, foot, names):
        s, d = self.scale(foot)
        k, r = self.light(foot), 0.36 * s
        x, y = foot[0], foot[1] - r * 0.9
        c = self.blob(c, (x, y), r, ["GRASS_DULL", "MOSS", "GAS_BOTTLE_GREEN", "MOSS_LIGHT"], d, k, 1.0, 0.5)
        for i in range(11):
            a, q = self.rng.uniform(0, 6.28), self.rng.uniform(0.1, 1.0) ** 0.6
            f, b = (x + np.cos(a) * r * q, y - r * 0.15 + np.sin(a) * r * q * 0.8), max(0.065 * s, 1.5)
            name = names[i % len(names)]
            c = self.put(c, np.hypot(self.x - f[0], self.y - f[1]) < b, self.col(name) * k, d)
            c = self.put(c, np.hypot(self.x - f[0] + b * 0.4, self.y - f[1] + b * 0.4) < b * 0.42, self.col("EYE_WET") * k, d)
        return c

    def apple_tree(self, c, foot, tall):
        s, d = self.scale(foot)
        x, y, col = foot[0], foot[1], self.col
        fork = (x + 0.12 * s, y - 0.3 * tall * s)
        c = self.stroke(c, (x, y), fork, 0.10 * s, col("WOOD"), d)
        c = self.stroke(c, (x, y), (x + 0.05 * s, y - 0.17 * tall * s), 0.105 * s, col("PLASTER"), d)  # whitewashed foot
        c = self.stroke(c, (x + 0.09 * s, y), (x + 0.14 * s, y - 0.17 * tall * s), 0.04 * s, col("ETERNIT"), d)
        crown = [(-1.0, .50, .5), (.95, .52, .52), (-.55, .66, .62), (.55, .68, .64), (0, .58, .55), (-.1, .82, .62), (.4, .86, .45), (-.65, .8, .42)]
        for dx, _, _ in crown[:4]:
            c = self.stroke(c, fork, (x + dx * s * 0.8, y - 0.6 * tall * s), 0.045 * s, col("WOOD_DARK"), d)
        for dx, h, r in crown:
            c = self.blob(c, (x + dx * s, y - h * tall * s), r * s, ["GRASS_DULL", "MOSS", "GAS_BOTTLE_GREEN", "MOSS_LIGHT", "LICHEN"], d, 1.0, 0.8, 0.6)
        for _ in range(26):
            dx, h, r = crown[self.rng.integers(len(crown))]
            a = self.rng.uniform(0, 6.28)
            f = (x + (dx + np.cos(a) * r * 0.8) * s, y - h * tall * s + np.sin(a) * r * 0.65 * s)
            c = self.put(c, np.hypot(self.x - f[0], self.y - f[1]) < 0.05 * s, col("GUARD_NOSE"), d)
            c = self.rect(c, f[0] - 1, f[1] - 1, f[0], f[1], col("PAPER"), d)
        return c

    def well(self, c, foot):
        s, d = self.scale(foot)
        x, y, col = foot[0], foot[1], self.col
        k = max(self.light(foot), 0.75)
        for i in range(5):  # a crib of round logs
            t = y - (i + 1) * 0.17 * s
            c = self.rect(c, x - 0.62 * s, t, x + 0.62 * s, t + 0.17 * s, col("VARNISH_LIGHT") * k, d)
            c = self.rect(c, x - 0.62 * s, t, x + 0.62 * s, t + 0.05 * s, col("PAPER") * k * 0.8, d)
            c = self.rect(c, x - 0.62 * s, t + 0.13 * s, x + 0.62 * s, t + 0.17 * s, col("WOOD_DARK") * k, d)
            c = self.rect(c, x + 0.4 * s, t, x + 0.62 * s, t + 0.17 * s, col("WOOD") * k, d)
        for q in (-0.52, 0.46):
            c = self.rect(c, x + q * s, y - 2.0 * s, x + (q + 0.09) * s, y - 0.85 * s, col("VARNISH_LIGHT") * k, d)
        c = self.rect(c, x - 0.6 * s, y - 1.5 * s, x + 0.6 * s, y - 1.38 * s, col("WOOD") * k, d)
        c = self.rect(c, x - 0.02 * s, y - 1.4 * s, x + 0.02 * s, y - 1.12 * s, col("PAPER") * k, d)
        c = self.rect(c, x - 0.12 * s, y - 1.13 * s, x + 0.12 * s, y - 0.88 * s, col("BLUEPRINT") * k, d)  # an enamel bucket
        slope = (y - self.y) / s
        roof = (slope > 1.85) & (slope < 2.45) & (np.abs(self.x - x) / s < (2.5 - slope) * 1.35)
        board = np.mod(self.x - x + (y - self.y) * 0.5, max(0.14 * s, 3)) < 1
        return self.put(c, roof, np.where((self.x < x)[..., None], col("BRICK_RED"), col("OXIDE_RED")) * np.where(board, 0.7, 1.0)[..., None] * k, d)

    def pickets(self, c, a, b, tall):
        n = int(abs(b[0] - a[0]) / 5)
        for i in range(n + 1):
            foot = (a[0] + (b[0] - a[0]) * i / n, a[1] + (b[1] - a[1]) * i / n)
            s, d = self.scale(foot)
            k = self.light(foot)
            h = tall * s * self.rng.uniform(0.93, 1.06)
            name = self.g["picketPaint"][self.rng.integers(len(self.g["picketPaint"]))]
            c = self.rect(c, foot[0], foot[1] - h, foot[0] + 3, foot[1], self.col(name) * k, d)
            c = self.rect(c, foot[0] + 1, foot[1] - h - 1, foot[0] + 2, foot[1] - h, self.col(name) * k, d)
            if i < n:
                for q in (0.3, 0.75):
                    c = self.rect(c, foot[0] + 3, foot[1] - h * q, foot[0] + 5, foot[1] - h * q + 1, self.col("GUARD_FUR") * k, d)
        return c

    def smoke(self, c, at, to, d):
        for i in range(16):
            k = i / 15
            x = at[0] + (to[0] - at[0]) * k ** 1.5 + np.sin(k * 7) * 4
            y = at[1] + (to[1] - at[1]) * k
            r = 2.5 + 13 * k
            n = self.noise(self.x / 4, self.y / 3.4, self.seed + 200 + i) - 0.5
            on = (np.hypot(self.x - x, (self.y - y) * 1.3) / r + n * 0.8 < 0.9) & (self.pic.bayer > 0.10 + 0.72 * k)
            c = self.put(c, on, self.col("EYE_WET" if i % 3 == 0 else "WHITEWASH_DARK"), d)
        return self.rect(c, at[0] - 2, at[1], at[0] + 2, at[1] + 11, self.col("GUARD_FUR_DARK"), d)

    def window(self, c, w):
        """A painted frame, a lit room behind two short curtains, flowers in a box on the sill."""
        x0, y0, x1, y1 = w["at"]
        col, d = self.col, 0.0
        near = lambda *a: self.rect(*a, d)
        c = near(c, x0 - 6, y0 - 6, x1 + 7, y1 + 6, col("BLUEPRINT") * 0.55)
        c = near(c, x0 - 4, y0 - 4, x1 + 4, y1 + 4, col("TEXT_PAPER") * 0.85)
        inside = (self.x > x0) & (self.x < x1) & (self.y > y0) & (self.y < y1)
        v = 1 - np.hypot((self.x - (x0 + x1) / 2) / (x1 - x0), (self.y - y0 - 14) / (y1 - y0)) * 1.1
        v = self.pic.steps(v, 5)[..., None]
        c = np.where(inside[..., None], col("COPPER_DARK") + (col("TORCH_BULB") - col("COPPER_DARK")) * v, c)
        half = (x1 - x0) / 2
        fold = np.abs(self.x - (x0 + x1) / 2) / half
        lace = inside & (self.y < y0 + 7 + np.maximum(fold - 0.35, 0) ** 1.3 * (y1 - y0) * 1.5)
        c = np.where(lace[..., None], np.where((np.mod(self.x, 5) < 2)[..., None], col("PAPER"), col("TEXT_PAPER")) * 0.8, c)
        for a in ((x0 + half - 1, y0, x0 + half + 2, y1), (x0, y0 + (y1 - y0) * 0.4, x1, y0 + (y1 - y0) * 0.4 + 2)):
            c = near(c, *a, col("TEXT_PAPER") * 0.75)
        c = near(c, x0 - 7, y1 + 4, x1 + 7, y1 + 12, col("BRICK_RED"))
        c = near(c, x0 - 7, y1 + 10, x1 + 7, y1 + 12, col("BRICK_SOOT"))
        for i in range(13):
            x = x0 - 4 + i * (x1 - x0 + 8) / 12
            c = self.blob(c, (x, y1 + 2), 4.5, ["GRASS_DULL", "MOSS", "MOSS_LIGHT"], d, 1.0, 0.9, 0.5)
        for i in range(15):
            x, y = x0 - 5 + i * (x1 - x0 + 10) / 14, y1 - self.rng.uniform(-3, 4)
            c = near(c, x, y, x + 3, y + 3, col(w["flowers"][i % len(w["flowers"])]))
        return c

    def grow(self, c):
        g = self.g
        self.sun = self.pic.sunlit
        c = self.wood(c)
        c = self.smoke(c, g["smoke"]["from"], g["smoke"]["to"], g["smoke"]["depth"])
        jobs = [(f[1], "sunflower", (f, h)) for *f, h in g["sunflowers"]]
        jobs += [(f[1], "dahlia", (f, names)) for f, names in g["dahlias"]]
        jobs += [(g["appleTree"][1], "apple_tree", (g["appleTree"][:2], g["appleTree"][2])), (g["well"][1], "well", (g["well"],))]
        jobs += [(p[0][1], "pickets", tuple(p)) for p in g["pickets"]]
        for a, b, n in g["cabbageRows"]:
            jobs += [(a[1] + (b[1] - a[1]) * i / (n - 1), "cabbage", ((a[0] + (b[0] - a[0]) * i / (n - 1), a[1] + (b[1] - a[1]) * i / (n - 1)),)) for i in range(n)]
        for a, b, half in g["soil"]:
            soil = self.fbm(self.x / 6, self.y / 2, self.seed + 90)
            t = np.clip((self.x - a[0]) / (b[0] - a[0]), 0, 1)
            on = (self.x > a[0]) & (self.x < b[0]) & (np.abs(self.y - a[1] - (b[1] - a[1]) * t) < half * (0.75 + soil * 0.5)) & (np.abs(self.pic.world[..., 1]) < 0.16)
            tone = np.where((soil > 0.5)[..., None], self.col("VARNISH"), self.col("RUST")) * np.where(self.sun, 1.0, g["inShade"])[..., None]
            c = np.where(on[..., None], tone, c)
        for foot, tall, wide in g["shadows"]:
            c = self.long_shadow(c, foot, tall, wide)
        for _, what, args in sorted(jobs, key=lambda j: j[0]):
            c = getattr(self, what)(c, *args)
        return self.window(c, g["window"])
