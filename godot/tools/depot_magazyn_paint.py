"""Paint for the outside of depot 6's warehouse with the pattern shop (works building `sklad2`, #1272; shapes: depot_magazyn_shapes.py).
The wall is the works' own painter (depot_works_paint.py) gone darker: over-burnt bricks strewn through it, two coats of coal smoke. What frames
the openings (arches, their legs, beams, cornice, belt) is a harder brick a shade redder than the wall, under the same smoke; the sills are pale stone.
Registered under names of its own (mag_*), so no other building changes. Colours: palette names only.
"""
import numpy as np
import cellar_props_kit as kit
import depot_foundry_paint as F
import depot_works_paint as W
from cellar_props_kit import mix, ramp, ss

# № as a sign writer does it with a wide brush: an N as large as the letters and a small ring over a bar. Two glyphs of our own, so that the
# narrow № of the bus stop (depot_bus_stop_paint.py) stays as it is.
NUMERO = "\ue001\ue002"
kit.LETTERS["\ue001"] = [[(.1, 0), (.1, 1.4)], [(.1, 1.4), (.9, 0)], [(.9, 0), (.9, 1.4)]]
kit.LETTERS["\ue002"] = [[(.12, .98), (.28, 1.32), (.56, 1.32), (.70, .98), (.56, .66), (.28, .66), (.12, .98)], [(.1, .26), (.72, .26)]]


def own_noise(c):
    """The stains of this wall: two walls in one plane (the house and a wing) share theirs, so nothing breaks off at the joint; no others do.
    The place gets "away" from depot_magazyn_shapes.py; the courtyard wall, accepted by a person, has none and keeps its own."""
    away = getattr(c.o["place"], "away", None)
    if away is not None:
        kept, P = {}, c.P + np.array(away)

        def noise(cell, seed=0, octaves=2):
            key = (cell, seed, octaves)
            if key not in kept:
                kept[key] = kit.n3(P, cell, seed, octaves)
            return kept[key]
        c.n = noise


def coat(c, rgb, under=0.0, much=1.0):
    """The smoke of the foundry and the boiler works: over everything, in patches as large as a room, thinner where the rain washes it."""
    s = c.n((2.8, 3.4, 2.8), 1205, 3) + 0.35 * (c.n((0.16, 2.4, 0.16), 1206, 3) - 0.5) + 0.35 * under + 0.10 * (c.fine - 0.5)
    rgb = mix(rgb, "BRICK_SOOT", np.full(c.u.shape, 0.16 * much))
    return mix(rgb, "SOOT", ((s > 0.40) * 0.20 + (s > 0.58) * 0.20 + (s > 0.74) * 0.18) * much)


def wall(c, box, **o):
    at = c.o["place"]
    own_noise(c)
    words, at.words = at.words, []                                 # the letters go on last, over this wall's own soot
    rgb = W.wall(c, box, **o)
    at.words = words
    px, py = F.texels(c)
    row = np.floor(py / F.COURSE)
    col = np.floor(px / 16 + 0.5 * (row % 2))
    own, lot = kit._hash(col, row, row * 0, 1201), kit._hash(col, row, row * 0, 1202)
    joint = (py / F.COURSE - row) < 0.15
    # over-burnt bricks: single ones and small crowds of them, never a pattern
    crowd = c.n((1.5, 0.9, 1.5), 1203, 3)
    rgb = mix(rgb, "COAL", ((own < 0.05 + 0.50 * np.clip(crowd - 0.38, 0, 1)) & ~joint) * (0.34 + 0.24 * lot))
    rgb = mix(rgb, "BRICK", ((own > 0.955 - 0.05 * crowd) & ~joint) * 0.42)
    # the coat of smoke is thick under the cornice; where a wing meets the taller house in one plane that fades out, or it would end in a line
    y = c.P[..., 1]
    under = ss(2.6, 0.2, at.crown - y + 1.6 * (c.n((1.1, 0.8, 1.1), 1204, 3) - 0.5))
    for u in getattr(at, "joins", []):
        under = under * ss(0.1, 2.2, np.abs(c.P[..., 0] - u) + 0.5 * (c.n(0.5, 1207, 2) - 0.5))
    rgb = coat(c, rgb, under)
    rgb = rgb * 0.89                                               # clearly darker than the boiler works beside it (#1175), the same bricks
    return letters(c, rgb, box, words, lot, joint)


def letters(c, rgb, box, words, brick, joint):
    """Whitewash lettering by hand: grey, thin, eaten off brick by brick, washed down a little under every stroke."""
    at = c.o["place"]
    ink, down = np.zeros(c.u.shape), np.zeros(c.u.shape)
    for i, (word, x, top, size, width) in enumerate(words):
        if "№" in word:                                            # one sign longer now, still round the same middle
            word, x = word.replace("№", NUMERO), x - 0.64 * size
        ink = np.maximum(ink, c.text(word, x - box[0], box[3] - top, size, width, seed=26 + i, wob=0.014))
        for k in (0.06, 0.13, 0.20):
            down = np.maximum(down, c.text(word, x - box[0], box[3] - top + k, size, width * 0.7, seed=26 + i, wob=0.014) * (1 - 3.5 * k))
    hold = 0.50 * c.n(0.34, 1211, 3) + 0.28 * brick + 0.22 * c.n((0.05, 0.4, 0.05), 1212, 2)
    keep = (hold < 0.68) * 0.76 + (hold < 0.52) * 0.14
    paint = ramp(0.45 + 0.6 * (c.n(0.12, 1213, 2) - 0.5) + 0.3 * (c.fine - 0.5), ["CONCRETE_DARK", "WHITEWASH_DARK", "SILICATE_LIGHT"])
    rgb = mix(rgb, "WHITEWASH_DARK", (down > ink) * down * (c.n((0.03, 0.5, 0.03), 1214, 2) > 0.56) * 0.14)
    return mix(rgb, paint, ink * keep * np.where(joint, 0.6, 1.0) * (1 - 0.3 * np.clip(F.smoke(c), 0, 1)))


def redden(c, rgb, much=0.64):
    """The harder brick of the frames: dark, each its own red, then the smoke that lies on the whole wall, and more where water drips."""
    px, py = F.texels(c)
    own = kit._hash(np.floor(px / 7), np.floor(py / F.COURSE), px * 0, 1221)
    rgb = mix(rgb, ramp(own + 0.3 * (c.fine - 0.5), ["BRICK_SOOT", "BRICK_SOOT", "BRICK_DARK", "BRICK"]), np.full(c.u.shape, much))
    rgb = coat(c, rgb, much=0.8)
    soot = c.n((0.55, 0.9, 0.55), 1222, 3) + 0.4 * (c.n((0.07, 0.8, 0.07), 1223, 2) - 0.5) + 0.12 * (c.fine - 0.5)
    rgb = mix(rgb, "BRICK_SOOT", (soot > 0.54) * 0.30)
    rgb = mix(rgb, "SOOT", (soot > 0.65) * 0.28 + (soot > 0.76) * 0.24)
    chip = (c.edge < 0.022) * (c.n(0.06, 1224, 2) > 0.58)
    rgb = mix(rgb, ramp(c.fine, ["BRICK_LIGHT", "MORTAR_GREY"]), chip * 0.45)
    return mix(rgb, "COAL", (c.n((0.09, 0.05, 0.09), 1225, 2) > 0.80) * 0.5) * 0.92


def arch(c, win, **_):
    own_noise(c)
    return redden(c, F.on_end(c, c.P[..., 0] - win.cu, c.P[..., 1] - win.cy, win.r, 0.15))


def leg(c, **_):
    own_noise(c)
    dark, wet, pale, g = F.weather(c)
    return redden(c, F.lay(*F.texels(c), F.state(np.maximum(0.5 * dark, 0.3 * c.n(0.3, 331, 3)), wet, pale, g)))


def beam(c, win, **_):
    """Bricks on end over a hatch; seen from above and below like any other brick."""
    own_noise(c)
    if abs(c.N[..., 1].mean()) > 0.7:
        return redden(c, F.worn(c, 0.4)) * (0.72 if c.N[..., 1].mean() < 0 else 1.0)
    dark, wet, pale, g = F.weather(c)                              # = the foundry's soldier(), without its thick soot: the beam should show
    pick = F.state(np.maximum(0.5 * dark, 0.15 + 0.5 * (c.n(0.3, 362, 3) - 0.5)), wet * 0, pale, g)
    return redden(c, F.lay((c.P[..., 1] - win.y1) * F.PPM + 20, (c.P[..., 0] - win.u0) * F.PPM + 5000 * F.COURSE, pick))


def course(c, **_):
    own_noise(c)
    rgb = redden(c, F.trim(c), 0.64)
    rgb = mix(rgb, "RUST", (c.n((0.05, 0.9, 0.05), 1231, 2) > 0.74) * 0.40)
    if c.N[..., 1].mean() > 0.7:
        return mix(rgb, ramp(c.fine, ["MOSS", "TAR"]), (c.n(0.13, 1232, 3) > 0.50) * 0.7)
    return rgb


def stone(c, **_):
    """A sill of pale stone: cut smooth once, black crust in its pores, chipped edges, green on top."""
    own_noise(c)
    t = 0.50 + 0.55 * (c.n(0.30, 1241, 3) - 0.5) + 0.25 * (c.n(0.04, 1242, 2) - 0.5) + 0.16 * (c.fine - 0.5)
    rgb = ramp(t, ["CONCRETE_DARK", "SILICATE", "SILICATE_LIGHT", "CONCRETE_LIGHT"])
    rgb = mix(rgb, "MORTAR_DARK", (c.n((0.07, 0.35, 0.07), 1243, 3) > 0.55) * 0.55)
    rgb = mix(rgb, "TAR", (c.n(0.05, 1244, 2) > 0.72) * 0.45)
    rgb = mix(rgb, "WHITEWASH_LIGHT", (c.edge < 0.014) * (c.n(0.08, 1245, 2) > 0.56) * 0.5)
    up = c.N[..., 1].mean()
    if up > 0.5:
        rgb = mix(rgb, ramp(c.fine, ["TAR", "DIRT", "MORTAR_DARK"]), (c.n(0.12, 1246, 3) > 0.46) * 0.65)
        return mix(rgb, "MOSS", (c.n(0.10, 1247, 2) > 0.66) * 0.6)
    return rgb * (0.6 if up < -0.5 else 0.92)


W.OWN.update(mag_arch=arch, mag_leg=leg, mag_beam=beam, mag_course=course, mag_stone=stone)
F.PAINTERS["mag_wall"] = wall
F.BRICKS = F.BRICKS + ("mag_wall",)
