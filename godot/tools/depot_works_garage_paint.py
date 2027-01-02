"""Paint for the truck garages of depot 6 (#1273, depot_works_garage_shapes.py): materials `garage` (the wall) and `garage_gates`.

The wall: pale dirty plaster, in places its limewash flaked off the render; red photo brick (the neighbours' own, depot_foundry_paint.lay)
where it fell. All of it laid out over the whole wall by place: water under the eave, damp, salt, mud and moss from the ground, lorry smoke
over the gates, black where shoulders and mirrors rub beside them. Cast piers and beams: the bogie hall's concrete.
The gates: chalky grey-green paint or browned red lead over dull brown rust. Hard steps, no blends. Colours: palette names only.
"""
import numpy as np
import cellar_props_kit as kit
import depot_works_paint as works
import depot_works_gates_paint as G
from cellar_props_kit import mix, ramp, ss
from depot_canteen_paint import shape, spread
from depot_paint import runs as running

F = works.F


def plaster(c, u, y, tone=0.0):
    """(colour, where the limewash is off). Three coats: pale wash, an older yellower one under it, grey render at the bottom."""
    t = 0.56 + tone + 0.60 * (c.n((1.9, 1.3, 1.9), 901, 3) - 0.5) + 0.34 * (c.n(0.38, 902, 3) - 0.5) + 0.12 * (c.fine - 0.5)
    rgb = ramp(t, ["SILICATE_DARK", "FENCE_GREY", "WHITEWASH_DARK", "SILICATE_LIGHT", "SILICATE_LIGHT", "PLASTER"])
    peel = 0.60 * c.n((0.95, 0.75, 0.95), 903, 3) + 0.40 * c.n((0.17, 0.13, 0.17), 904, 3)
    old, bare = peel > 0.555, peel > 0.635
    rgb = np.where(old[..., None], ramp(t - 0.06, ["DIRT", "FENCE_GREY", "WHITEWASH_DARK", "WHITEWASH_DARK", "SILICATE_LIGHT"]), rgb)
    rgb = np.where(bare[..., None], ramp(t, ["MORTAR_DARK", "CONCRETE_DARK", "SILICATE_DARK", "FENCE_GREY", "SILICATE"]), rgb)
    for m in (old, bare):                                          # the coat left above throws a hair of shadow, the one below curls up pale
        k = m.astype(float)
        rgb = mix(rgb, "MORTAR_DARK", np.clip(k - np.roll(k, 2, 0), 0, 1) * 0.50)
        rgb = mix(rgb, "WHITEWASH_LIGHT", np.clip(k - np.roll(k, -2, 0), 0, 1) * 0.35)
    # sixty years of road dust, settled in clouds as large as a lorry
    dust = c.n((2.6, 1.5, 2.6), 905, 3) + 0.25 * (c.n((0.12, 0.5, 0.12), 906, 2) - 0.5)
    rgb = mix(rgb, "DIRT", (dust > 0.46) * 0.20 + (dust > 0.60) * 0.20)
    return rgb, bare


def brick(c, deep=0.0):
    """The red brick behind: sooty and damp in the joints, mortar and lime still sticking to it in lumps."""
    px, py = F.texels(c)
    dark, wet, pale, g = F.weather(c)
    row = np.floor(py / F.COURSE)
    own = kit._hash(np.floor(px / 16 + 0.5 * (row % 2)), row, row * 0, 31)
    rgb = F.lay(px, py, F.state(np.maximum(dark * 0.55, 0.10 + 0.5 * (own - 0.45)) + deep, wet, pale * 0.4, g))
    rgb = mix(rgb, ramp(c.fine, ["BRICK_DARK", "OXIDE_RED"]), (own > 0.55) * 0.30)
    rgb = mix(rgb, "BRICK_SOOT", (own < 0.16) * 0.55)
    lump = c.n((0.10, 0.06, 0.10), 911, 3) + 0.5 * (c.n(0.6, 912, 2) - 0.5)
    return mix(rgb, ramp(0.3 + 0.5 * c.n(0.05, 913, 1) + 0.3 * (c.fine - 0.5), ["MORTAR_DARK", "MORTAR_GREY", "WHITEWASH_DARK", "SILICATE_LIGHT"]), (lump > 0.66) * 0.85)


def crazing(c, rgb, seed):
    """Hair cracks over the plaster, where two slow noises cross their middle: long wandering lines, only in some parts of the wall."""
    for k, cell in enumerate(((1.3, 0.9, 1.3), (0.55, 0.8, 0.55))):
        f = c.n(cell, seed + k, 2)
        edge = np.abs(np.gradient(f, axis=0)) + np.abs(np.gradient(f, axis=1))
        rgb = mix(rgb, "MORTAR_DARK", (np.abs(f - 0.5) < edge * 0.9) * (c.n(0.8, seed + 5 + k, 2) > 0.52) * (c.n(0.07, seed + 9, 1) > 0.25) * 0.65)
    return rgb


def wall(c, box, caps=(), **_):
    at = c.o["place"]
    u, y = box[0] + c.u, box[3] - c.v
    rgb, bare = plaster(c, u, y)
    rgb = crazing(c, rgb, 921)
    t = max(1, int(round(1 / 64 / c.px)))
    lost = np.zeros(u.shape)
    for poly in caps:
        lost = np.maximum(lost, shape(c, box, poly))
    # little ones only painted: round the big patches, where the plaster is next to go
    near = spread(lost, 15 * t)
    lost = np.maximum(lost, near * (0.5 * c.n((0.20, 0.15, 0.20), 931, 1) + 0.5 * c.n(0.6, 932, 1) > 0.66))
    hollow = np.clip(spread(lost, 5 * t) - lost, 0, 1) * (c.n(0.13, 933, 2) > 0.42)
    rgb = mix(rgb, ramp(c.fine, ["CONCRETE_DARK", "FENCE_GREY"]), hollow * 0.60)         # the render shows first
    rgb = numbers(c, rgb, at, box, bare)
    # smoke of the lorries over the gates, grease and rubber beside them
    smoke, rub = np.zeros(u.shape), np.zeros(u.shape)
    for a, b, top in at.gates:
        side = np.minimum(u - a, b - u)
        smoke = np.maximum(smoke, ss(-0.3, 0.7, side) * ss(1.25, 0.25, y - top) * (y > top))
        rub = np.maximum(rub, ss(0.42, 0.05, np.maximum(a - u, u - b)) * ((u < a) | (u > b)) * ss(2.7, 1.5, y) * ss(0.2, 0.6, y))
    for a, b, _ in at.doors:
        rub = np.maximum(rub, 0.8 * ss(0.30, 0.05, np.maximum(a - u, u - b)) * ((u < a) | (u > b)) * ss(1.8, 1.2, y) * ss(0.5, 0.9, y))
    smoke = 0.65 * smoke + 0.9 * (c.n((0.45, 0.9, 9), 941, 3) - 0.5)
    rgb = mix(rgb, "SOOT", (smoke > 0.50) * 0.20 + (smoke > 0.72) * 0.22)
    rub = 0.7 * rub + 0.9 * (c.n((0.30, 0.22, 9), 942, 3) - 0.5)
    rgb = mix(rgb, "TAR", (rub > 0.48) * 0.22 + (rub > 0.68) * 0.28)
    # water off the eave, rust off iron
    water = works.down(c, at.runs, 951) + 0.16 * (c.fine - 0.5)
    rgb = mix(rgb, ramp(c.fine, ["MORTAR_DARK", "CINDER"]), (water > 0.20) * 0.42)
    rgb = mix(rgb, "TAR", (water > 0.55) * 0.40)
    under = ss(0.55, 0.05, at.top - 0.26 - y + 0.5 * (c.n((0.5, 9, 9), 952, 3) - 0.5))
    rgb = mix(rgb, "SOOT", (under > 0.45) * 0.30)
    rgb = F.rust_runs(c, rgb, u, y)
    # the brick, its shadow under the broken edge above, the pale broken edge below
    rgb = np.where(lost[..., None] > 0.5, brick(c), rgb)
    rgb = mix(rgb, "COAL", lost * np.clip(lost - np.roll(lost, 3 * t, 0), 0, 1) * 0.75)
    rgb = mix(rgb, "WHITEWASH_LIGHT", np.clip(np.roll(lost, t, 0) - lost, 0, 1) * (c.n(0.06, 934, 1) > 0.3) * 0.65)
    return ground(c, rgb, y, lost)


def ground(c, rgb, y, lost=0.0):
    """Damp drawn up by the wall in tongues, a salt line on its brim, mud thrown up by wheels, moss at the very foot."""
    rise = 0.50 + 1.30 * (c.n((1.5, 9, 1.5), 961, 3) - 0.35) + 0.35 * (c.n((0.16, 0.16, 0.16), 962, 2) - 0.5)
    rgb = mix(rgb, ramp(c.fine, ["CONCRETE_DARK", "DIRT"]), (y < rise) * 0.50)
    rgb = mix(rgb, ramp(c.fine, ["MORTAR_DARK", "TAR"]), (y < rise * 0.58 - 0.04) * 0.38)
    salt = (np.abs(y - rise - 0.02) < 0.035 * c.n(0.10, 963, 2)) * (c.n(0.22, 964, 2) > 0.45) * (1 - lost)
    rgb = mix(rgb, "WHITEWASH_LIGHT", salt * 0.60)
    splash = y - 0.55 * c.n((0.22, 9, 0.22), 965, 3) + 0.3 * (c.n(0.05, 966, 1) - 0.5)
    rgb = mix(rgb, ramp(c.fine, ["MUD", "DIRT", "TAR"]), (splash < 0.06) * 0.62)
    return mix(rgb, ramp(0.2 + 0.6 * c.fine, ["GRASS_DARK", "MOSS", "MOSS_LIGHT"]), (y < 0.55) * (c.n(0.13, 967, 3) + 0.5 * (c.n((1.1, 0.6, 1.1), 968, 2) - 0.5) - 0.3 * y > 0.55) * (c.fine > 0.2) * 0.65)


def numbers(c, rgb, at, box, bare):
    """Brushed on by hand in the red they painted the gates with, gone wherever the limewash under it went."""
    for i, (n, u, top, size, brush) in enumerate(at.numbers):
        xs = [a for ln in kit.LETTERS[n] for a, _ in ln] if len(n) == 1 else [0.0, works.length(n)]
        ink = c.text(n, u - (min(xs) + max(xs)) / 2 * size - box[0], box[3] - top, size, brush, seed=40 + i, wob=0.02)
        hold = 0.6 * c.n(0.20, 971, 3) + 0.4 * c.n((0.04, 0.30, 0.04), 972, 2)
        rgb = mix(rgb, ramp(0.25 + 0.5 * c.n(0.14, 973, 2) + 0.2 * (c.fine - 0.5), ["BRICK_SOOT", "OXIDE_RED", "BRICK_DARK"]), (ink > 0.5) * ~bare * ((hold < 0.66) * 0.90 + (hold >= 0.66) * 0.45))
    return rgb


def jamb(c, bare=False, **_):
    """The thickness of the wall at a gate and at its ends."""
    y = c.P[..., 1]
    rgb = brick(c, 0.1) if bare else plaster(c, c.P[..., 0], y, -0.10)[0]
    rub = ss(2.4, 1.2, y + 0.9 * (c.n(0.25, 981, 3) - 0.5))
    rgb = mix(rgb, "TAR", (rub > 0.5) * 0.34)
    if not bare:                                                   # its edge knocked off down to the brick
        rgb = np.where(((c.edge < 0.05 * c.n(0.12, 982, 2)) & (c.n(0.3, 983, 2) > 0.5))[..., None], brick(c), rgb)
    return ground(c, rgb, y)


def reveal(c, **_):
    return mix(plaster(c, c.P[..., 0], c.P[..., 1], -0.25)[0], "TAR", ss(0.05, 0.16, -c.P[..., 2]) * 0.45 + 0.12)


def steel(c, **o):
    return mix(F.foundry(c, "steel", **o), "TAR", np.full(c.u.shape, 0.45))


def tin(c, **_):
    """The folded edge and the pipes of the roof: the gates' dull brown, zinc left here and there, a dark seam every sheet."""
    rgb = rusty(c, lambda cell, seed, octaves=2: c.n(cell, seed, octaves), 0.08)
    rgb = mix(rgb, ramp(c.fine, ["CINDER", "LEAD_GREY"]), (c.n((0.6, 0.3, 0.6), 991, 3) > 0.60) * 0.6)
    return mix(rgb, "COAL", ((c.u % 1.93) < 0.028) * 0.7)


OWN = dict(wall=wall, jamb=jamb, reveal=reveal, soffit=reveal, steel=steel)


def garage(c, tag, **o):
    place, kept = o["place"], {}
    P = c.P + np.array([place.drift, 0.0, place.drift * 0.7])

    def noise(cell, seed=0, octaves=2):                            # asked for many times over: kept
        key = (cell, seed, octaves)
        if key not in kept:
            kept[key] = kit.n3(P, cell, seed, octaves)
        return kept[key]
    c.n = noise
    if tag in OWN:
        rgb = OWN[tag](c, **o)
        if tag == "wall":                                          # finished pixels: the kit's sharpening taken back, as in foundry()
            q = rgb.reshape(rgb.shape[0] // kit.SS, kit.SS, rgb.shape[1] // kit.SS, kit.SS, 3).mean((1, 3))
            l = kit.lum(q)
            rgb = rgb / (1 + 0.5 * (l - kit.blur(l, 1)) / np.maximum(l, 0.1)).repeat(kit.SS, 0).repeat(kit.SS, 1)[..., None]
        return rgb
    return works.CAST[tag](c, **o) if tag in works.CAST else F.foundry(c, tag, **o)


# ---------------------------------------------------------------- the folding gates

COATS = {"green": ["CONCRETE_DARK", "PAINT_GREEN_FADED", "TILE_GREEN_GREY", "PAINT_GREEN_FADED", "WHITEWASH_DARK"],
         "red": ["SOOT", "MUD", "CINDER", "RUST", "CINDER", "DIRT"]}


def rusty(c, n, deep=0.0):
    """Dull brown, as on the old boiler in the yard, never red or orange: clouds from scale black to earth, long drips, a little ochre."""
    t = 0.50 - deep + 1.05 * (n((0.45, 0.8, 1), 21, 3) - 0.5) + 0.40 * (n((0.05, 0.55, 1), 22, 2) - 0.5) + 0.28 * (n((0.05, 0.06, 1), 23, 2) - 0.5) + 0.20 * (c.fine - 0.5)
    rgb = ramp(t, ["COAL", "SOOT", "MUD", "RUST", "CINDER", "CINDER"])
    scale = n((0.16, 0.30, 1), 24, 3)
    rgb = mix(rgb, "SOOT", (scale > 0.63) * 0.62)
    return mix(rgb, "VARNISH", ((scale < 0.27) & (c.fine > 0.3)) * 0.35)


def sheet(c, s, side, frame):
    look, x, y, out = s.look, c.P[..., 0], c.P[..., 1], side > 0
    n = lambda cell, seed, octaves=2: s.n(c.P, cell, seed, octaves, side)
    rust = rusty(c, n, 0.10 if frame else -0.03)
    t = 0.42 + 0.25 * look["fade"] * out + 0.70 * (n((0.5, 1.1, 1), 31, 3) - 0.5) + 0.35 * (n((0.05, 1.0, 1), 32, 2) - 0.5) + 0.14 * (c.fine - 0.5)
    skin = ramp(t, COATS[look["coat"]])
    grime = n((0.08, 1.3, 1), 33, 3) + 0.25 * (n((0.7, 0.6, 1), 34, 2) - 0.5)
    skin = mix(skin, "SOOT", (grime > 0.56) * 0.30 + (grime > 0.68) * 0.25)
    f = s.wear(c.P, side) + (0.05 if frame else 0.0)
    a, b = s.limit[side]
    bare = (f > a).astype(float)
    primer = (f > b) & (f <= a) & (n((0.05, 0.08, 1), 35, 2) > 0.40)
    upright = np.abs(c.N[..., 1]).mean() < 0.5
    if upright and c.h > 0.3:
        run = running(bare, 0.34 * c.dens * kit.SS, 0.93 + 0.07 * n((0.022, 9, 1), 36, 1)) * (n((0.03, 1.2, 1), 37, 2) > 0.44) + 0.12 * (c.fine - 0.5)
        skin = mix(skin, ramp(c.fine, ["SOOT", "RUST"]), (run > 0.22) * 0.42 + (run > 0.55) * 0.30)
    skin = mix(skin, ramp(c.fine, ["MUD", "RUST"]), primer * 0.85)
    rgb = mix(rust, skin, 1 - bare)
    if upright and c.h > 0.1:                                      # the torn edge of the paint
        rgb = mix(rgb, "SOOT", np.clip(bare - np.roll(bare, 2, 0), 0, 1) * 0.60)
    if not frame:                                                  # the flanks of the ribs are dark, dirt lies beside them
        rib = np.abs(c.N[..., 0]) > 0.3
        rgb = mix(rgb, "TAR", rib * (0.42 + 0.2 * (n((0.1, 0.4, 1), 39) > 0.55)))
    for i, (sy, long, _) in enumerate(look["straps"] if out else ()):
        d = sy - 0.04 - y
        under = (np.abs(x) > s.half - long) & (x * s.hinge > 0) & (d > 0) & (d < 0.06 + 1.3 * np.clip(n((0.05, 9, 1), 51 + i, 2) - 0.45, 0, 1))
        rgb = mix(rgb, ramp(c.fine, ["SOOT", "RUST"]), under * 0.65)
    d = s.rail - 0.035 - y                                         # water stands on the middle rail and runs over it
    rgb = mix(rgb, ramp(c.fine, ["RUST", "SOOT"]), ((d > 0) & (d < 0.9 * np.clip(n((0.06, 9, 1), 61, 2) - 0.42, 0, 1))) * 0.55)
    hx, hy = s.hand
    reach = np.hypot(x - hx, (y - hy) * 0.62) + 0.16 * (n((0.10, 0.12, 1), 62, 3) - 0.5)
    rgb = mix(rgb, "TAR", ((reach < 0.20) * 0.36 + (reach < 0.12) * 0.30) * look["grease"])
    wet = y - 0.75 * n((0.16, 9, 1), 81, 3) - 0.25 * (n((0.07, 0.12, 1), 82, 2) - 0.5)
    rgb = mix(rgb, ramp(c.fine, ["MUD", "SOOT", "TAR"]), (wet < 0.16) * 0.36 + (wet < -0.08) * 0.34)
    rgb = mix(rgb, ramp(c.fine, ["DIRT", "CINDER"]), ((y < 0.6) & (n((0.035, 0.04, 1), 83, 1) > 0.58 + 0.5 * y)) * 0.55)
    if frame:
        rgb = mix(rgb, "STEEL_DARK", np.full(x.shape, 0.72))         # it holds the sheet: dark against it also from across the road
        rgb = mix(rgb, ramp(c.fine, ["RUST_BRIGHT", "LEAD_GREY"]), (c.edge < 0.010) * (n((0.07, 0.10, 1), 85, 2) > 0.60) * 0.5)
    return rgb


def gates(c, tag, spot, **o):
    c.P = c.P - spot.off                                           # two sheets in one piece: each is painted round its own middle
    if tag in ("sheet", "frame"):
        side = 1 if c.face == "out" else -1 if c.face == "in" else -1 if c.N[..., 2].mean() < -0.5 else 1
        return sheet(c, spot, side, tag == "frame")
    if tag == "seam":
        return ramp(c.fine * 0.5, ["COAL", "TAR"])
    return mix(G.gates(c, tag, spot, **o), ramp(c.fine, ["SOOT", "CINDER"]), np.full(c.u.shape, 0.5))       # the small iron: no orange either
