#!/usr/bin/env python3
"""Bakes the militia car that waits in the wood by the allotments' old road at the top Heat (#1189).

  python godot/tools/bake_plots_militia_car.py                          (Pillow + numpy, about a minute)
  godot --headless --path godot --import
  godot --headless --path godot -s res://tools/build_plots_militia_car.gd

It is the project's one invented 1970s saloon (depot_cars_shapes.py, stretched to life size as in carpark_cars.py), no make, badge or
plate, in an invented livery: dull yellow with a dark blue band all round, one blue lamp on the roof, a bent aerial.
It still runs, so no bricks, flat tyres or missing lamps; but it is an old, muddy country car. The panes are painted dark with two men in
caps behind the windscreen, so it has no inside. Out: materials/plots/militia_car.png + .tres, data/plots/militia_car.json + .bin
(metres round the car's own middle on the ground, nose at -z).
"""
import os
import numpy as np
import bake_carpark_sample as park                                      # sets up the paths
import bake_pgr_sample as pgr
import carpark_cars as cars
import carpark_shapes
import cellar_props_kit as kit
import depot_cars_paint as paint
import depot_paint
from cellar_props_kit import mix, ramp, ss
from PIL import Image, ImageDraw

A, HERE, NAME = kit.A, os.path.dirname(os.path.abspath(__file__)), "militia_car"
NOTE = "Written by tools/bake_plots_militia_car.py, never by hand (#1189)."
BAND = (0.505, 0.655)                                                   # the dark band on the sides, depot car metres above the ground
SPEC = dict(paint=("SAFETY_YELLOW_FADED", "STRAW"), tone=0.34, film=0.34, hood=0, boot=0, door=0, lean=0.5, flat=(0.008, 0.014, 0.006, 0.02), steer=-13, gone=None,
            rust=0.945, lamps=(1, 1), bumpers=(1, 1), glass=cars.GLASS, tail=0.20, middle=0.34, nose=0.18, wide=1.03, lift=0.05, wheel=1.09)
cars.base.SPECS[NAME] = SPEC
paint.SHIFT[NAME] = 140.7
pgr.MUST[NAME] = "SAFETY_YELLOW_FADED STRAW GUARD_TIDY_COAT WORKER_COAT BLUEPRINT RUST".split()   # few pixels, but they say whose car it is
_body = paint.body


def word():
    """The stencil on the doors, as a mask: the word every such car carried, no emblem."""
    img = Image.new("L", (330, 60), 0)
    d = ImageDraw.Draw(img)
    x = 6
    for ch in "МИЛИЦИЯ":                                                # block letters out of straight strokes: a cut stencil, no font file
        for s in {"М": [(0, 0, 0, 9), (6, 0, 6, 9), (0, 0, 3, 5), (6, 0, 3, 5)], "И": [(0, 0, 0, 9), (6, 0, 6, 9), (0, 8, 6, 1)], "Л": [(0, 9, 2, 0), (2, 0, 6, 0), (6, 0, 6, 9)],
                  "Ц": [(0, 0, 0, 8), (5, 0, 5, 8), (0, 8, 7, 8), (7, 8, 7, 11)], "Я": [(6, 0, 6, 9), (6, 0, 1, 0), (0, 1, 0, 4), (1, 5, 6, 5), (3, 5, 0, 9)]}[ch]:
            d.line([(x + s[0] * 5, 5 + s[1] * 4.4), (x + s[2] * 5, 5 + s[3] * 4.4)], fill=255, width=7)
        x += 46
    return np.asarray(img, float) / 255


WORD = word()


def livery(c, x, y, z, tag, spec, name, **o):
    rgb = _body(c, x, y, z, tag=tag, spec=spec, name=name, **o)
    if tag not in ("side", "nose", "tail"):
        return rgb
    blue = _body(c, x, y, z, tag=tag, spec=dict(spec, paint=("WORKER_COAT", "GUARD_TIDY_COAT")), name=name, **o)
    wob = 0.004 * np.sin(z * 7) + 0.006 * (c.n(0.05, 301, 2) - 0.5)     # masked with newspaper and brushed on by hand
    band = (y + wob > BAND[0]) & (y + wob < BAND[1])
    band &= ~((c.n(0.045, 302, 3) + 0.10 * ss(0.02, 0, np.minimum(np.abs(y - BAND[0]), np.abs(y - BAND[1]))) > 0.70))             # and flaking since
    rgb = np.where(band[..., None], blue, rgb)
    if tag != "side":                                                   # the band runs round the nose and the tail, the word is on the doors
        return rgb
    left = x.mean() < 0.8                                               # it must read from the front on both sides: nose is +z here
    u = ((z - 1.56) / 0.66) if left else ((2.22 - z) / 0.66)
    v = (BAND[1] - 0.028 - y - (0.010 if left else -0.006) * (u - 0.5)) / 0.105
    inside = (u > 0) & (u < 1) & (v > 0) & (v < 1)
    ink = WORD[np.clip((v * WORD.shape[0]).astype(int), 0, WORD.shape[0] - 1), np.clip((u * WORD.shape[1]).astype(int), 0, WORD.shape[1] - 1)] * inside
    ink *= c.n(0.05, 303, 3) + 0.25 * (c.fine - 0.5) < 0.56             # half of the letters have gone with the paint
    return mix(rgb, ramp(c.n(0.03, 304, 2), ["SILICATE_DARK", "WHITEWASH_DARK"]), (ink > 0.5) * 0.72)


def pane(c, x, y, z, **_):
    """Dark glass; behind the windscreen the outlines of two men in flat caps, sitting still."""
    front = abs(c.N[..., 2]).mean() > 0.4 and z.mean() > 1.5

    def cabin(rgb):
        if not front:
            return mix(rgb, "CINDER", (np.abs(z - 1.47 - 0.25 * (y - 0.9)) < 0.09) * (y < 1.03) * 0.4)
        # They are only shapes: the pane behind them is a little paler (the light of the sky through the rear window), a man is one black outline of cap, ears,
        # neck and collar, and of his face there is a dull edge on one cheek.
        rgb = mix(rgb, ramp(0.5 + 0.3 * (c.fine - 0.5), ["GUARD_BOOTS", "CINDER"]), ss(0.88, 0.98, y) * 0.55)
        for px, tall, look in ((0.50, 0.0, 1), (1.12, 0.022, -1)):
            q, h = x - px, y - tall
            a = np.abs(q)
            man = (h < 1.005 - 0.55 * np.maximum(a - 0.05, 0) - 0.6 * np.maximum(a - 0.17, 0)) & (a < 0.25)
            man |= (a < 0.050) & (h < 1.04)
            head = (q / 0.076) ** 2 + ((h - 1.068) / 0.090) ** 2 < 1
            cap = (((q - 0.008 * look) / 0.088) ** 2 + ((h - 1.132) / 0.030) ** 2 < 1) | ((np.abs(q + 0.05 * look) < 0.06) & (np.abs(h - 1.106) < 0.008))
            rgb = mix(rgb, "NEAR_BLACK", (man | head | cap) * 1.0)
            cheek = head & (q * look < -0.026) & (q * look > -0.056) & (h < 1.092) & (h > 1.045)
            rgb = mix(rgb, "MORTAR_DARK", cheek * 0.8)
        return rgb

    def wipers(film):
        if front:
            for px in (0.52, 1.1):
                r = np.hypot(x - px, (y - 0.87) * 1.35)
                film = film * np.where((r < 0.40) & (r > 0.10) & (x < px + 0.33), 0.25, 1.0)
        return film
    c.seed = 0 if not front and z.mean() < 1.3 and x.mean() < 0.8 and abs(c.N[..., 0]).mean() > 0.4 else 1       # one cracked pane, a rear door's: the kit cracks every third
    return depot_paint.glass(c, behind=cabin, wipe=wipers)


def beacon(c, x, y, z, **_):
    """The blue lamp, switched off: ribbed glass, a lost chip, soot and dust on top."""
    a = np.arctan2(x - 0.8, z - 1.62)
    t = 0.70 + 0.25 * np.sin(a * 9) + 0.6 * (c.n(0.04, 305, 2) - 0.5) + 0.2 * (c.fine - 0.5)
    rgb = ramp(t, ["GUARD_TIDY_COAT", "WORKER_COAT", "BLUEPRINT", "BLUEPRINT"])
    return mix(rgb, "DIRT", ss(0.55, 0.75, c.n(0.05, 306, 3)) * 0.6)


class Militia(cars.Parked):
    def on_roof(self):
        c = (0.8, cars.roof_y(1.62) + 0.058, 1.62)                      # a little off true: it was fitted in a garage
        up = (0.03, 1, -0.02)
        self.turned(c, up, (0, 0, 1), [(0.115, 0.0), (0.108, 0.030), (0.086, 0.034)], 10, "bumper", dens=1.4)
        self.turned(c, up, (0, 0, 1), [(0.084, 0.03), (0.090, 0.11), (0.066, 0.165), (0.0, 0.185)], 10, "beacon", dens=1.8)
        cars.Estate.pipe(self, [(0.16, 0.86, 2.36), (0.13, 1.25, 2.22), (0.05, 1.62, 1.95)], [0.007, 0.005, 0.004], 3, "steel", 0.7)          # the aerial


def make(s):
    c = Militia(s, NAME)
    for f in (c.sides, c.lids, c.cabin, c.lamps, c.on_roof, c.wheels, c.finish):
        f()
    drop = ("trim",)                                                    # nobody sees in: the panes are painted
    s.charts[:] = [ch for ch in s.charts if ch.part["o"]["tag"] not in drop]


def main():
    paint.PAINTERS.update(glass=pane, beacon=beacon)
    paint.body = livery                                                 # car() falls back to it for every painted panel
    kit.Photos, kit.to_palette, pgr._now = pgr.Repo, pgr.few_colours, NAME
    for k in np.arange(1.55, 0.3, -0.03):                               # as fine as fits into 512 x 512
        kit.PPM = park.NORMAL_PPM * k
        s = kit.Set(1189)
        make(s)
        if park.high(s) <= 512:
            break
    img, meshes, h = kit.bake(s, [], "-", 512, carpark_shapes.LIFT, place=False)
    park.save_png(img, os.path.join(HERE, "..", "materials", "plots", NAME + ".png"))
    R = kit.turn(0, 180, 0)
    mid = A(0.8, 0, (3.4 + SPEC["middle"] + SPEC["nose"] - SPEC["tail"]) / 2)
    out = {(NAME, "solid"): park.moved(meshes[NAME, "solid"], -(R @ mid), R)}
    info, _ = park.save_meshes(out, os.path.join(HERE, "..", "data", "plots", NAME), NOTE)
    P = np.array([p for p, _, _ in out[NAME, "solid"]])
    for ch in s.charts:
        if ch.part["o"]["tag"] == "lamp":
            print("lamp glass, middle:", np.round(R @ (ch.pts[-1, 0] - mid), 3))
    with open(os.path.join(HERE, "..", "materials", "plots", NAME + ".tres"), "w", encoding="utf8", newline="\n") as f:
        f.write('[gd_resource type="StandardMaterial3D" format=3]\n\n[ext_resource type="Texture2D" path="res://materials/plots/%s.png" id="1_t"]\n\n; %s\n[resource]\n'
                'albedo_texture = ExtResource("1_t")\nroughness = 0.88\nmetallic_specular = 0.2\ntexture_filter = 2\ntexture_repeat = false\n' % (NAME, NOTE))
    print("MILITIA CAR OK: %s px, filled to %d, %.0f px per metre, %d colours, %d triangles, %s to %s m" % (
        img.shape[:2], h, kit.PPM, len(np.unique(img[..., :3].reshape(-1, 3), axis=0)), info[0]["corners"] // 3, np.round(P.min(0), 2), np.round(P.max(0), 2)))


if __name__ == "__main__":
    main()
