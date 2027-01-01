"""Paint for the outside of depot 6's works buildings (#1175, depot_works_shapes.py): material `works`. The bricks, soot, water and steel are
the foundry's painters (depot_foundry_paint.py, which says how a wall is laid out by its place on the map); here is what the works add:
faded lettering, cracks, a stretch laid again with other bricks, coping and beams of cast concrete. What a wall has of it stands in its Place
(words, cracks, repair, look). Colours: palette names only.
"""
import numpy as np
import cellar_props_kit as kit
import depot_foundry_paint as F
from cellar_props_kit import mix, ramp, ss
from depot_canteen_paint import spread

kit.LETTERS.setdefault("Й", [[(.1, 1.4), (.1, 0), (.9, 1.4), (.9, 0)], [(.25, 1.75), (.5, 1.58), (.75, 1.75)]])


def length(text):
    """How long a hand-painted word is, in letter widths (Ctx.text)."""
    return sum(0.6 if ch in " ." else 1.28 for ch in text) - 0.28


def stairs(points, seed):
    """The way a crack takes through brick: along the bed joints, then up a head joint."""
    r = np.random.default_rng(seed)
    out = [points[0]]
    for (a, b), (c, d) in zip(points, points[1:]):
        n = 3
        for i in range(1, n + 1):
            x, y = a + (c - a) * i / n, F.COURSE / 64 * round((b + (d - b) * i / n) * 64 / F.COURSE)
            x = round(x * 8) / 8 + r.uniform(-0.01, 0.01)
            out += [(x, out[-1][1]), (x, y)]
    return out


def own_bricks(c, rgb, brick=0.5):
    """The building's own tone, and sixty years of coal smoke on it: blacker the higher, in blotches as large as a room, washed off in streaks."""
    at = c.o["place"]
    tone, much = at.look["bricks"]
    rgb = mix(rgb, tone, much * (0.5 + brick) * np.ones(c.u.shape))
    high = (c.P[..., 1] - at.foot) / (at.top - at.foot)
    old = 0.34 * high + 0.60 * c.n((1.7, 2.6, 1.7), 601, 3) + 0.30 * (c.n((0.25, 2.2, 0.25), 602, 3) - 0.5) + 0.10 * (c.fine - 0.5) + 0.10 * (brick - 0.5)
    k = min(1.0, at.look["soot"])
    rgb = mix(rgb, "BRICK_SOOT", (old > 0.38) * 0.38 * k)
    return mix(rgb, "SOOT", ((old > 0.50) * 0.34 + (old > 0.62) * 0.22) * k)


def wall(c, box, works=True, **o):
    at, rgb = c.o["place"], F.wall(c, box, **o)
    look = at.look
    u, y = box[0] + c.u, box[3] - c.v
    dark, wet, pale, g = F.weather(c)
    # a stretch laid again: grey and red bricks off the heap, its edge toothed along the bond
    a, b, y0, y1 = at.repair or (0, 0, 0, 0)
    row = np.floor(y * 64 / F.COURSE)
    tooth = 0.125 * (row % 2) + 0.125 * np.floor(3 * kit._hash(row, row * 0, row * 0, 17))
    lift = 0.2 * (c.n((0.5, 9, 9), 611) - 0.5)
    here = (u > a + tooth) & (u < b - 0.125 * ((row + 1) % 2) - tooth * 0.5) & (y > y0) & (y < y1 + lift)
    px, py = F.texels(c)
    own = kit._hash(np.floor(px / 16 + 0.5 * (row % 2)), row, row * 0, 23)
    pick = F.state(np.maximum(dark * 0.8, 0.2 + 0.5 * (c.n(0.4, 612, 3) - 0.5)), wet, pale, g)
    new = np.where((own > 0.6)[..., None], F.lay(px + 300, py, pick, "grey") * 0.72, F.lay(px + 211, py + 3 * F.COURSE, pick) * 0.92)
    ooze = (c.n((0.09, 0.03, 9), 613, 2) > 0.62) & (py / F.COURSE - row < 0.45)
    new = mix(new, ramp(c.fine, ["MORTAR_DARK", "MORTAR_GREY"]), ooze * 0.7)
    rgb = np.where(here[..., None], new, rgb)
    # this building's own bricks, before anything is painted on them: each a little different
    brick = kit._hash(np.floor(px / 16 + 0.5 * (row % 2)), row, row * 0, 31)
    rgb = own_bricks(c, rgb, brick)
    # lettering, by hand, long ago: whitewash gone grey, eaten off brick by brick, washed away below and sooted over
    ink = np.zeros(c.u.shape)
    for i, (word, x, top, size, width) in enumerate(at.words):
        ink = np.maximum(ink, c.text(word, x - box[0], box[3] - top, size, width, seed=6 + i, wob=0.012))
    hold = 0.55 * c.n(0.30, 621, 3) + 0.25 * brick + 0.20 * c.n((0.05, 0.4, 0.05), 622, 2)
    keep = (hold < 0.64) * 0.62 + (hold < 0.50) * 0.24            # two hard steps: faded, and what is left of the full coat
    joint = (py / F.COURSE - row) < 0.15
    paint = ramp(0.35 + 0.6 * (c.n(0.12, 623, 2) - 0.5) + 0.3 * (c.fine - 0.5), ["CONCRETE_DARK", "WHITEWASH_DARK", "SILICATE_LIGHT"])
    rgb = mix(rgb, paint, ink * keep * np.where(joint, 0.6, 1.0) * (1 - 0.35 * np.clip(F.smoke(c), 0, 1)))
    # cracks: dark, a hair wide, one edge pale where the brick has split
    for k, (pts, w) in enumerate(at.cracks):
        m = c.strokes([[(p - box[0], box[3] - q) for p, q in stairs(pts, 3 + k)]], w)
        rgb = mix(rgb, ramp(c.fine, ["MORTAR_DARK", "BRICK_LIGHT"]), np.clip(spread(m, 2) - m, 0, 1) * (c.n(0.06, 631, 2) > 0.55) * 0.5)
        rgb = mix(rgb, "COAL", (m > 0.4) * 0.85)
    # rising damp: green and black at the foot, its edge going up and down with the ground
    edge = 0.35 + 0.75 * c.n((0.9, 9, 9), 641, 3)
    foot = ss(edge + 0.12, edge - 0.2, y - at.foot + 0.25 * (c.n(0.10, 642, 2) - 0.5)) * min(1.0, look["damp"])
    rgb = mix(rgb, ramp(c.fine, ["TAR", "MUD", "SOOT"]), (foot + g * 0.4 > 0.55) * 0.45)
    return mix(rgb, ramp(0.2 + 0.6 * c.fine, ["GRASS_DARK", "MOSS", "MOSS_LIGHT"]), (foot > 0.4) * (c.n(0.09, 643, 3) > 0.56) * (c.fine > 0.2) * 0.7)


def cast(c, tone=0.0):
    """Old cast concrete: pebbles, pits, black crust, moss on what lies flat."""
    t = 0.42 + tone + 0.6 * (c.n(0.35, 651, 3) - 0.5) + 0.3 * (c.n(0.03, 652, 2) - 0.5) + 0.18 * (c.fine - 0.5)
    rgb = ramp(t, ["SOOT", "MORTAR_DARK", "CONCRETE_DARK", "SILICATE_DARK", "CONCRETE"])
    rgb = mix(rgb, "COAL", (c.n(0.035, 653, 1) > 0.80) * 0.5)
    chip = ss(0.030, 0.0, c.edge + 0.03 * (c.n(0.06, 654, 2) - 0.45))
    rgb = mix(rgb, ramp(c.fine, ["SILICATE_DARK", "CONCRETE_LIGHT"]), (chip > 0.5) * 0.4)
    return mix(rgb, "TAR", (c.n((0.10, 0.7, 0.10), 655, 3) > 0.54) * 0.6)


def coping(c, **_):
    rgb = cast(c)
    up = c.N[..., 1].mean()
    if up > 0.5:
        return mix(rgb, ramp(c.fine, ["GRASS_DARK", "MOSS", "TAR"]), (c.n(0.14, 661, 3) > 0.45) * 0.75)
    return mix(rgb * (0.6 if up < -0.5 else 1.0), "MOSS", (c.n(0.10, 662, 2) > 0.70) * 0.55)


def lintel(c, at=0.0, burst=True, **_):
    """The beam over a gate or door: black from the smoke, burst open over the iron at its lower edge."""
    x, y = c.P[..., 0], c.P[..., 1]
    rgb = mix(cast(c, 0.05), "TAR", (F.smoke(c) + 0.7 * (c.n(0.3, 671, 3) - 0.5) > 0.62) * 0.5)
    if c.N[..., 2].mean() > 0.5:
        burst = burst & ((y - at) < 0.13 * ss(0.44, 0.62, c.n((0.35, 9, 9), 672, 3)) + 0.02 * (c.fine - 0.5))
        rgb = np.where(burst[..., None], mix(ramp(c.n(0.03, 673, 1), ["MORTAR_DARK", "DIRT", "SILICATE_DARK"]), "RUST", np.full(x.shape, 0.35)), rgb)
        run = (c.n((0.05, 9, 9), 674, 2) > 0.60) * ss(0.42, 0.05, y - at)
        rgb = mix(rgb, ramp(c.fine, ["RUST", "OXIDE_RED"]), run * 0.5)
        form = np.abs(((y - at) / 0.14 + 0.03 * np.sin(x * 2)) % 1 - 0.5) > 0.46      # the boards it was cast between
        rgb = mix(rgb, "MORTAR_DARK", form * ~burst * 0.6)
    return rgb


def bed(c, **_):
    """Brick seen from above where the coping lay, still full of its mortar."""
    rgb = F.worn(c, 0.4)
    rgb = mix(rgb, ramp(0.4 + 0.6 * (c.fine - 0.5), ["MORTAR_DARK", "CONCRETE_DARK", "MORTAR_GREY"]), (c.n(0.09, 681, 3) > 0.46) * 0.75)
    return mix(rgb, "MOSS", (c.n(0.12, 682, 2) > 0.66) * 0.6)


def jamb(c, foot=0.0, **_):
    """The thickness of the wall beside the gate: rubbed black by hands, loads and lorries up to shoulder height."""
    y = c.P[..., 1] - foot
    rgb = F.worn(c, 0.5)
    rub = ss(2.2, 1.0, y + 0.8 * (c.n(0.25, 691, 3) - 0.5))
    rgb = mix(rgb, "TAR", (rub > 0.5) * 0.5)
    return mix(rgb, ramp(c.fine, ["BRICK_LIGHT", "MORTAR_GREY"]), (c.edge < 0.02) * (c.n(0.07, 692, 2) > 0.55) * 0.4)


def tooth(c, **_):
    return own_bricks(c, F.trim(c))


OWN = dict(coping=coping, lintel=lintel, bed=bed, jamb=jamb, tooth=tooth)


def works(c, tag="wall", **o):
    # every wall its own stains; the same noise is asked for many times over (each run of water, each layer): kept, or a wall takes twice as long
    kept, P = {}, c.P + np.array([o["place"].drift, 0.0, o["place"].drift * 0.7])

    def noise(cell, seed=0, octaves=2):
        key = (cell, seed, octaves)
        if key not in kept:
            kept[key] = kit.n3(P, cell, seed, octaves)
        return kept[key]
    c.n = noise
    if tag == "wall" and o.get("works"):                           # through the foundry's own door: it takes the kit's sharpening back
        return F.foundry(c, "works_wall", **o)
    if tag == "sill" and o["place"].look.get("sills") == "cast":
        return coping(c)
    if tag in OWN:
        return OWN[tag](c, **o)
    rgb = F.foundry(c, tag, **o)
    look = o["place"].look
    if tag == "trim" and (look.get("cornice") or not look.get("belt_gaps")):      # courses that run whole: chipped bricks, a few rusty tears
        rgb = mix(rgb, ramp(c.fine, ["BRICK_RED", "BRICK_LIGHT"]), (c.n((0.09, 0.05, 0.09), 711, 2) > 0.76) * 0.5)
        rgb = mix(rgb, "RUST", (c.n((0.05, 0.9, 0.05), 712, 2) > 0.74) * 0.45)
    return own_bricks(c, rgb) if tag in SAME else rgb


SAME = ("pier", "worn", "arch", "reveal", "soldier", "sill", "trim")
F.PAINTERS["works_wall"] = lambda c, tag=None, **o: wall(c, **o)
F.BRICKS = F.BRICKS + ("works_wall",)
