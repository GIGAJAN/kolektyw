"""Paint for the outside of depot 6's works canteen (#1274, depot_stolowka_shapes.py): material `stolowka`.

Limewashed render over grey silicate brick, as accepted for the old canteen (#804): its painters do the work (depot_canteen_paint.py). Every
face is first laid out by its place on the building (x, z from the building's corner on the map), so stains run on round the corners, and the
damage of a wall comes from data/depot6/stolowka_look.json. Colours: palette names only.
"""
import numpy as np
import cellar_props_kit as kit
import depot_canteen_paint as C
from cellar_props_kit import mix, ramp, ss
from depot_canteen_paint import along, bricks, foot, plaster, run, shape, spread
from depot_works_paint import length


def render(c, h, y, tone=0.0):
    """The canteen's limewashed render; on the baths (dull > 0) it was never washed white again: bare grey cement in big maps."""
    rgb, k = plaster(c, h, y, tone=tone - 0.16 * c.dull), c.dull
    if k:
        grey = ramp(0.5 + 0.8 * (c.n(0.9, 611, 3) - 0.5) + 0.3 * (c.n(0.12, 612, 2) - 0.5) + 0.15 * (c.fine - 0.5), ["CONCRETE_DARK", "SILICATE_DARK", "MORTAR_GREY", "FENCE_GREY"])
        rgb = mix(rgb, grey, np.where(c.n((0.6, 0.45, 0.6), 613, 3) > 0.46, 0.9, 0.5) * k)
    return rgb


def sign(c, rgb, box, words):
    """The works painter did it with a flat brush and a ruler, once; sun and rain have thinned it ever since."""
    text, mid, top, size, width = words
    ink = c.text(text, mid - length(text) * size / 2 - box[0], box[3] - top, size, width, seed=4, wob=0.006)
    hold = 0.6 * c.n(0.22, 271, 3) + 0.4 * c.n((0.05, 0.3, 0.05), 272, 2)
    keep = 0.46 + (hold < 0.62) * 0.24 + (hold < 0.50) * 0.18     # thinned, nowhere gone: an O with a gap reads as another letter
    return mix(rgb, ramp(0.45 + 0.8 * (c.n(0.10, 273) - 0.5) + 0.3 * (c.fine - 0.5), ["BRICK_SOOT", "OXIDE_RED", "OXIDE_RED", "RUST"]), (ink > 0.5) * keep)


def drips(c, rgb, y, top):
    """Rain over the roof's edge: a few groups of thin streaks with clean wall between them. Evenly spread they turned the render into planks."""
    here = ss(0.53, 0.66, c.n((1.5, 90.0, 1.5), 601, 2))
    reach = 0.25 + 1.5 * c.n((0.20, 50.0, 0.20), 602, 2) * here
    thin = ss(0.55, 0.72, c.n((0.07, 6.0, 0.07), 603, 2))
    rgb = mix(rgb, ramp(c.fine, ["TAR", "MORTAR_DARK"]), thin * here * ss(top - reach, top, y) * 0.55)
    cloud = ss(top - 0.45, top, y - 0.5 * (c.n((0.45, 0.25, 0.45), 604, 3) - 0.5))
    return mix(rgb, ramp(c.fine, ["SOOT", "MORTAR_DARK"]), (cloud > 0.35) * 0.20 + (cloud > 0.75) * 0.20)


def wall(c, box, caps=(), look=None, windows=(), **_):
    u, y, h = box[0] + c.u, box[3] - c.v, along(c)
    rgb = render(c, h, y, tone=0.10)
    px = max(1, int(round(0.016 / c.px)))
    for poly in look["mended_at"]:                                 # newer cement, never limewashed, its edge smeared out with a trowel
        m = shape(c, box, poly)
        new = ramp(0.5 + 0.7 * (c.n(0.4, 501, 3) - 0.5) + 0.25 * (c.n((0.30, 0.03, 0.30), 502, 2) - 0.5) + 0.15 * (c.fine - 0.5), ["CONCRETE_DARK", "SILICATE_DARK", "MORTAR_GREY", "FENCE_GREY"])
        rgb = rgb * (1 - 0.85 * m[..., None]) + new * 0.85 * m[..., None]
        rgb = mix(rgb, "MORTAR_DARK", np.clip(spread(m, px) - m, 0, 1) * (c.n(0.09, 503, 2) > 0.45) * 0.45)
    for w in windows:                                              # a whiter band round each window, as was the custom
        d = np.maximum(np.maximum(w.u0 - u, u - w.u1), np.maximum(w.y0 - y, y - w.y1))
        d = np.where((u < w.u0) & w.plain[0] | (u > w.u1) & w.plain[1], 9.0, d)      # not on the side where the canopy is near
        band = (d < 0.13) & (c.n(0.10, 251, 3) < 0.66)
        rgb = mix(rgb, ramp(0.5 + 0.9 * (c.n(0.2, 252, 3) - 0.5) + 0.2 * (c.fine - 0.5), ["WHITEWASH_DARK", "PLASTER", "WHITEWASH_LIGHT"]), band * 0.55)
        rgb = mix(rgb, "MORTAR_DARK", ((d > 0.13) & (d < 0.145)) * 0.40)
    if "letters" in look:
        rgb = sign(c, rgb, box, look["letters"])
    for k, w in enumerate(windows):                                # the render cracks from the corners of every hole
        rgb = C.crack(c, rgb, (w.u1, w.y1), 1.0 + 0.2 * (k % 3), 0.55 + 0.2 * (k % 2), 31 * k + 5, box)
        rgb = C.crack(c, rgb, (w.u0, w.y0), -2.1 + 0.2 * (k % 2), 0.6, 31 * k + 8, box)
    lintel = np.zeros(u.shape, bool)
    for w in windows:
        lintel |= (u > w.u0 - 0.15) & (u < w.u1 + 0.15) & (y > w.y1) & (y < w.y1 + 0.23)
    stone, _m = bricks(c, h, y, tone=-0.24, soldier=lintel)
    stone = mix(stone, "BRICK_SOOT", (kit._hash(np.floor(h / C.BRICK_W + 0.5 * (np.floor(y / C.BRICK_H) % 2)), np.floor(y / C.BRICK_H), 0 * y, 77) > 0.72) * ~_m * 0.45)      # odd loads of brick behind the render
    lost = np.zeros(u.shape)
    for poly, _d in caps:
        lost = np.maximum(lost, shape(c, box, poly))
    near = np.clip(spread(lost, 2 * px) - lost, 0, 1)              # round a hole the render is cracked loose, and paler where it broke
    rgb = mix(rgb, "PLASTER", near * (c.n(0.07, 256, 2) > 0.42) * 0.34)
    rgb = mix(rgb, "MORTAR_DARK", np.clip(spread(lost, 5 * px) - spread(lost, 4 * px), 0, 1) * (c.n(0.09, 253, 2) > 0.52) * 0.55)
    rgb = rgb * (1 - lost[..., None]) + stone * lost[..., None]
    crumbs = lost * (c.n(0.06, 254, 2) > 0.73) * (c.n(0.4, 255) > 0.45)
    rgb = mix(rgb, ramp(c.fine, ["SILICATE_DARK", "WHITEWASH_DARK"]), crumbs * 0.8)
    for i, high, black in look["grease"]:                          # the kitchen's steam and fat, out of the little windows and up
        w = windows[i - 1]
        up = (y - w.y1) / high
        wide = (w.u1 - w.u0) / 2 * (1 + 0.5 * np.clip(up, 0, 1)) + 0.10 * (c.n(0.16, 511, 3) - 0.5)
        m = (up > -0.05) * ss(1.0, 0.1, up + 0.5 * (c.n(0.14, 512, 3) - 0.5)) * ss(wide + 0.06, wide - 0.08, np.abs(u - (w.u0 + w.u1) / 2)) * black
        rgb = mix(rgb, ramp(c.fine, ["SOOT", "TAR", "MUD"]), (m > 0.28) * 0.34 + (m > 0.60) * 0.30)
    for k, w in enumerate(windows):                                # off the ends of the sill
        for x, n, wd in ((w.u0 - 0.05, 0.50 + 0.1 * (k % 3), 0.08), (w.u1 + 0.04, 0.58 - 0.1 * (k % 2), 0.10)):
            rgb = run(c, rgb, u, y, x, w.y0 - 0.06, n if w.y0 < 1 else 2.2 * n, wd, 0.9)
    rgb = drips(c, rgb, y, c.top - 0.2)
    for q in look["runs"]:
        rgb = run(c, rgb, u, y, *q)
    for u0, y0, n, wd in look["rust"]:
        t = (y0 - y) / n
        m = ss(wd, wd * 0.2, np.abs(u - u0) + 0.03 * (c.n((0.03, 0.4, 0.03), 521, 2) - 0.5)) * (t > 0) * ss(1.0, 0.4, t + 0.4 * (c.n(0.06, 522, 2) - 0.5))
        rgb = mix(rgb, ramp(c.fine, ["RUST", "OXIDE_RED"]), (m > 0.25) * 0.45 + (m > 0.65) * 0.25)
    rgb = foot(c, rgb, y, 0.9)
    shade = np.clip(lost - np.roll(lost, 2 * px, 0), 0, 1)         # the upper edge of a hole throws a shadow into it
    return mix(rgb, "COAL", shade * 0.45)


def moulding(c, **_):
    """The rendered cornice under the roof: chipped along its edges down to the brick, black where the rain comes over."""
    h, y = along(c), c.P[..., 1]
    rgb = render(c, h, y, tone=-0.06)
    worn = c.n((0.20, 0.07, 0.20), 531, 3) + 0.10 * ss(0.03, 0.0, c.edge)
    rgb = np.where((worn > 0.66)[..., None], bricks(c, h, y, tone=-0.15)[0], rgb)
    rgb = mix(rgb, ramp(c.fine, ["TAR", "SOOT"]), ss(0.50, 0.64, c.n((0.55, 3.0, 0.55), 294, 3)) * 0.60)
    return mix(rgb, "MOSS", (c.n(0.09, 295, 3) > 0.72) * 0.45)


def plinth(c, tag, **_):
    """The dark band at the foot: cement under several coats of tar, grey again where it scaled off."""
    rgb = C.plinth(c, tag)
    y = c.P[..., 1]
    coat = 0.55 * c.n(0.55, 541, 3) + 0.45 * c.n(0.08, 542, 3)
    rgb = mix(rgb, ramp(0.5 + 0.8 * (c.n(0.2, 543, 2) - 0.5) + 0.3 * (c.fine - 0.5), ["COAL", "TAR", "TAR", "MORTAR_DARK"]), (coat < 0.57) * 0.66)
    return mix(rgb, "MUD", ss(0.22, 0.02, y + 0.16 * (c.n(0.08, 544, 2) - 0.5)) * 0.5)


def frame(c, win, **_):
    """Wooden frames in old white oil paint, yellow-grey, scaled off to the wood most where the water stands."""
    y = c.P[..., 1]
    t = 0.5 + 0.6 * (c.n(0.12, 361, 3) - 0.5) + 0.2 * (c.fine - 0.5)
    rgb = ramp(t, ["SILICATE", "WHITEWASH_DARK", "SILICATE_LIGHT", "PLASTER"])
    bare = c.n((0.17, 0.20, 0.17), 362, 3) + 0.12 * ss(win[1] + 0.35, win[1], y) + 0.10 * (c.fine - 0.5) > 0.64
    rgb = np.where(bare[..., None], ramp(t, ["TAR", "WOOD_DARK", "DIRT", "SILICATE_DARK"]), rgb)
    return mix(rgb, "TAR", ss(win[1] + 0.12, win[1], y) * 0.5)


def sill(c, win, **_):
    """Cast sills, limewashed with the wall: grey where the water stands, black under their edge, moss in the corners."""
    t = 0.50 + 0.7 * (c.n(0.25, 381, 3) - 0.5) + 0.2 * (c.fine - 0.5)
    rgb = ramp(t, ["CONCRETE_DARK", "SILICATE_DARK", "CONCRETE", "WHITEWASH_DARK"])
    wet = c.n((0.30, 0.12, 0.30), 382, 3) + (0.06 if c.N[..., 1].mean() > 0.5 else 0.0)
    rgb = mix(rgb, ramp(c.fine, ["TAR", "MORTAR_DARK"]), (wet > 0.54) * 0.45)
    return mix(rgb, "MOSS", (c.n(0.10, 383, 2) > 0.70) * 0.55)


def surround(c, **_):
    """The flat band round the door: dirty to the height of hands and shoulders, its edges knocked off."""
    y = c.P[..., 1]
    rgb = render(c, along(c), y, tone=-0.03)
    chip = c.edge < 0.035 * c.n(0.10, 551, 2)
    rgb = np.where(chip[..., None], ramp(c.fine, ["MORTAR_DARK", "SILICATE_DARK", "MORTAR_GREY"]), rgb)
    rgb = mix(rgb, "TAR", np.exp(-((y - 1.1) / 0.40) ** 2) * (0.20 + 0.45 * c.n(0.1, 342)))
    return foot(c, rgb, y)


def canopy(c, tag, **_):
    """The slab over the door: cast concrete, tar paper on top, its front edge burst open over the iron."""
    y = c.P[..., 1]
    if tag == "canopy_top":
        rgb = ramp(0.42 + 0.7 * (c.n(0.3, 561, 3) - 0.5) + 0.25 * (c.fine - 0.5), ["FELT_BLACK", "TAR", "FELT_GREY", "CONCRETE_DARK"])
        return mix(rgb, ramp(c.fine, ["GRASS_DARK", "MOSS", "MUD"]), (c.n(0.17, 562, 3) > 0.52) * 0.7)
    t = 0.48 + 0.7 * (c.n(0.35, 563, 3) - 0.5) + 0.25 * (c.n(0.06, 564, 2) - 0.5) + 0.15 * (c.fine - 0.5)
    rgb = ramp(t, ["TAR", "CONCRETE_DARK", "SILICATE_DARK", "MORTAR_GREY", "SILICATE"])
    if tag == "canopy_under":                                      # water has come through: dark clouds with a pale rim, iron showing in one place
        w = 0.6 * c.n(0.45, 565, 3) + 0.4 * c.n(0.12, 566, 2)
        rgb = mix(rgb, "TAR", (w > 0.54) * 0.45)
        rgb = mix(rgb, "WHITEWASH_DARK", ((w > 0.52) & (w < 0.545)) * 0.5)
        off = np.hypot((c.u - c.w * 0.68) / 0.34, (c.v - c.h * 0.40) / 0.22) + 0.9 * (c.n(0.09, 567, 2) - 0.5) < 1
        rgb = np.where(off[..., None], ramp(c.n(0.03, 568, 1), ["MORTAR_DARK", "DIRT", "SILICATE_DARK"]), rgb)
        rgb = mix(rgb, ramp(c.fine, ["RUST", "OXIDE_RED"]), off * (((c.u % 0.16) < 0.018) | ((c.v % 0.21) < 0.016)) * 0.95)
        return rgb * 0.8
    burst = c.v > c.h - 0.10 * ss(0.46, 0.60, c.n((0.26, 9, 0.26), 569, 3)) - 0.012 * c.fine
    rgb = np.where(burst[..., None], mix(ramp(c.n(0.03, 570, 1), ["MORTAR_DARK", "DIRT", "SILICATE_DARK"]), "RUST", np.full(y.shape, 0.30)), rgb)
    rgb = mix(rgb, ramp(c.fine, ["RUST", "RUST_BRIGHT"]), burst * (np.abs(c.v - c.h + 0.035) < 0.009) * 0.9)
    return mix(rgb, "TAR", ss(0.45, 0.70, c.n((0.06, 1.5, 0.06), 571, 2)) * 0.6)


def worn(c, **_):
    """The thickness of the wall seen from round the corner."""
    return foot(c, bricks(c, along(c), c.P[..., 1], tone=-0.08)[0], c.P[..., 1])


def soffit(c, **_):
    """The under side of the roof slab: damp concrete, darker to its edge."""
    rgb = C.slab(c)
    return mix(rgb * 0.8, "TAR", (c.n(0.4, 581, 3) > 0.55) * 0.35)


def pipe(c, tag, **_):
    return C.metal(c, "gutter" if tag == "pipe" else tag)


def apron(c, **_):
    """Folded tin round the edge of the roof."""
    y = c.P[..., 1]
    zinc = ramp(0.40 + 0.7 * (c.n(0.45, 592, 3) - 0.5) + 0.2 * (c.fine - 0.5), ["COAL", "TAR", "CONCRETE_DARK", "LEAD_GREY"])
    old = 0.65 * c.n((0.6, 0.25, 0.6), 593, 3) + 0.35 * c.n(0.07, 594, 2)
    rgb = mix(zinc, ramp(0.5 + 0.9 * (c.n(0.12, 591, 3) - 0.5) + 0.3 * (c.fine - 0.5), ["SOOT", "BRICK_SOOT", "BRICK_SOOT", "RUST"]), (old > 0.53) * 0.8)
    seam = (along(c) + 0.37) % 1.83
    rgb = mix(rgb, "COAL", (seam < 0.020) * 0.8)
    return mix(rgb, "TAR", (c.n((0.35, 0.5, 0.35), 595, 3) > 0.55) * 0.45)


PAINTERS = dict(wall=wall, moulding=moulding, plinth=plinth, plinth_top=plinth, frame=frame, surround=surround, canopy=canopy, canopy_top=canopy, canopy_under=canopy, worn=worn, soffit=soffit,
                pipe=pipe, iron=pipe, flue=C.flue, apron=apron, reveal=C.reveal, sill=sill, under=C.under, tin=C.tin, tin_edge=C.tin)


def stolowka(c, tag="wall", place=None, **o):
    """From the wall's own frame (along, up, out) to the building's: x, z from its south-west corner."""
    c.P, c.N = place.on_map(c.P, True), place.on_map(c.N, False)
    o["tag"], kept, c.top, c.dull = tag, {}, place.top, place.dull

    def noise(cell, seed=0, octaves=2):                            # asked for again by every run and crack: kept, as in works()
        key = (cell, seed, octaves)
        if key not in kept:
            kept[key] = kit.n3(c.P, cell, seed, octaves)
        return kept[key]
    c.n = noise
    return PAINTERS[tag](c, **o)
