"""Paint for the outside of depot 6's works buildings (#1175, depot_works_shapes.py): material `works`. The bricks, soot, water and steel are
the foundry's painters (depot_foundry_paint.py, which says how a wall is laid out by its place on the map); here is what the works add:
faded lettering, cracks, a stretch laid again with other bricks, coping and beams of cast concrete. What a wall has of it stands in its Place
(words, cracks, repair, look). Look "stone": "silicate" = grey silicate brick and cast concrete, its own painters at the end of this file.
Colours: palette names only.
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


# ---------------------------------------------------------------- grey silicate brick and cast concrete (look "stone": "silicate")
# The hall of the bogies, 1960s-70s: no coal-black brick here. What happens, happens to whole bricks (one a little paler, one blown by the
# frost), so its edges are the edges of bricks; water, lime, damp and moss lie over them by their place on the wall.

_red_lay = F.lay
DULL = np.array([0, 1, 1, 3, 4, 4, 6, 7])                          # the grey pictures of states 2 and 5 have rust-red joints: never on this wall
_bond = {}


def grey_lay(px, py, state, kind="grey"):
    return _red_lay(px, py, DULL[state], "grey")


def bond():
    """Which brick every texel of the grey picture belongs to (stretchers and headers, read from its dark joints): (number, its middle column)."""
    if not _bond:
        pic = F.pictures()["grey"][0][::-1].mean(2)
        h, w = pic.shape
        num, mid = np.zeros((h, w)), np.zeros((h, w))
        for r in range(int(h // F.COURSE)):
            y = int(r * F.COURSE)
            line = pic[y + 1:y + 5].mean(0)
            dark = line < line.mean() * 0.8
            ends = [i for i in range(w) if dark[i] and not dark[i - 1]]
            ends = [e for k, e in enumerate(ends) if k == 0 or e - ends[k - 1] > 5] or [0]
            for k, (a, b) in enumerate(zip(ends, ends[1:] + [ends[0] + w])):
                cols = np.arange(a, b)
                num[y:y + int(F.COURSE), cols % w] = r * 97 + k
                mid[y:y + int(F.COURSE), cols % w] = (a + b) / 2 - cols
        _bond["num"], _bond["mid"] = num, mid
    return _bond["num"], _bond["mid"]


def bricks(px, py):
    """The brick at each spot: its number, its middle in texels along the wall, its course, texels up from the course's foot, is it mortar."""
    num, mid = bond()
    strip, s = np.floor(py / (F.COURSE * F.STRIP)), F.pictures()["n"]["seed"]      # = lay()
    a, b = F.ghash(strip, np.full_like(strip, s * 91.0)), F.ghash(strip + 0.5, np.full_like(strip, s * 57.0))
    tx = np.floor(px + np.floor(a * 32) * 16)
    ty = np.floor(py - strip * F.COURSE * F.STRIP + np.floor(b * F.STRIPS) * F.COURSE * F.STRIP)
    i, j = ty.astype(int) % F.PIC_H, tx.astype(int) % F.PIC_W
    m, up = np.floor(px) + mid[i, j], np.floor(py) % F.COURSE
    joint = (up >= 5) | (_red_lay(px, py, np.zeros(px.shape, int), "grey").mean(-1) < 0.33)
    return num[i, j] + 7000 * np.round(m / 4), m, np.floor(py / F.COURSE), up, joint


def down(c, runs, seed):
    """Water (or lime) that ran down the wall: 0..1, narrow where it begins, torn open below."""
    u, y, out = c.P[..., 0], c.P[..., 1], np.zeros(c.u.shape)
    for a, y0, length, width, k in runs:
        t = (y0 - y) / length
        if t.max() < 0 or np.abs(u - a).min() > 1.0:
            continue
        off = np.abs(u - a - 0.14 * (c.n((9.0, 0.6, 9.0), seed + int(a * 7), 2) - 0.5))
        w = width * (0.45 + 0.6 * np.sqrt(np.clip(t, 0, 1))) * (0.45 + 1.1 * c.n((0.05, 0.7, 0.05), seed, 2))
        out = np.maximum(out, ss(w, w * 0.3, off) * (t > 0) * ss(1.0, 0.35, t + 0.5 * (c.n((0.07, 0.9, 0.07), seed + 1, 2) - 0.5)) * k)
    return out


def silicate(c, box, caps=(), **_):
    at, look = c.o["place"], c.o["place"].look
    u, y = box[0] + c.u, box[3] - c.v
    runs, at.runs = at.runs, []                                    # the foundry's soot-black runs are not for this wall: own ones below
    dark, wet, pale, g = F.weather(c)
    at.runs = runs
    px, py = F.texels(c)
    num, m, row, up, joint = bricks(px, py)
    own, lot = kit._hash(num, row, row * 0, 41), kit._hash(num, row, row * 0, 43)
    cu, cy = u + (m - px) / F.PPM, (row + 0.4) * F.COURSE / F.PPM   # the brick's middle: one brick, one answer
    at_brick = lambda cell, seed, n=2: kit.n3(np.stack([cu + at.drift, cy, 0 * cu], -1), cell, seed, n)
    soot = look["soot"]
    rgb = _red_lay(px, py, DULL[F.state(np.minimum(dark * soot * 1.6, 0.45), wet * 0.6, pale, g)], "grey")
    tone, much = look["bricks"]
    rgb = mix(rgb, tone, np.full(u.shape, much))
    # some bricks paler, some darker; more of either in patches as large as a lorry, as the loads came from the works
    t = own + 0.9 * (at_brick((2.6, 1.3, 9), 701, 3) - 0.5)
    face = ~joint
    # old dirt that settled in clouds over the whole wall, brick by brick, in two steps
    cloud = at_brick((3.4, 2.1, 9), 707, 3) + 0.22 * (lot - 0.5)
    rgb = mix(rgb, "CONCRETE_DARK", (cloud > 0.54) * 0.36 * face)
    rgb = mix(rgb, "MORTAR_DARK", (cloud > 0.66) * 0.36 * face)
    rgb = mix(rgb, "TAR", joint * (cloud > 0.50) * 0.45)
    rgb = mix(rgb, "SILICATE_LIGHT", ((t > 0.86) * 0.34 + (t > 1.0) * 0.26) * face)
    rgb = mix(rgb, "SILICATE_DARK", (t < 0.28) * 0.45 * face)
    rgb = mix(rgb, "CONCRETE_DARK", (t < 0.10) * 0.55 * face)
    rgb = mix(rgb, "MORTAR_DARK", (t < -0.04) * 0.45 * face)
    rgb = mix(rgb, ramp(c.fine, ["MORTAR_DARK", "MORTAR_GREY"]), joint * (at_brick((1.1, 0.8, 9), 702) > 0.52) * 0.5)
    # blown by the frost: low down where the splash reaches, by the corners and here and there under the eave, whole faces have come off
    side = np.minimum(cu, at.wide - cu)
    frost = 0.62 * ss(1.25, 0.15, cy + 0.9 * (at_brick((1.5, 9, 9), 703) - 0.5)) + 0.38 * ss(0.95, 0.25, side) * ss(5.5, 1.0, cy) + 0.10 * ss(6.2, 6.7, cy)
    blown = (lot < frost * (0.25 + 1.9 * at_brick((0.55, 0.4, 9), 704))) & face
    deep = ramp(0.45 + 0.8 * (c.n(0.03, 705, 1) - 0.5) + 0.35 * (c.fine - 0.5), ["MORTAR_DARK", "CONCRETE_DARK", "SILICATE_DARK", "SILICATE"])
    ragged = c.n(0.03, 706, 1) > 0.22
    rgb = np.where((blown & ragged)[..., None], mix(rgb, deep, np.full(u.shape, 0.9)) * 0.88, rgb)
    rgb = mix(rgb, "COAL", (blown & ragged & (up == 4)) * 0.55)    # the joint above throws its shadow into the hollow
    rgb = mix(rgb, "SILICATE_LIGHT", (blown & (up == 0)) * 0.35)
    if at.words:
        rgb = stencilled(c, rgb, at, box, own, blown & ragged, joint)
    rgb = gone(c, rgb, u, y, box, caps)
    rgb = F.rust_runs(c, rgb, u, y)
    lime = down(c, at.lime, 720) + 0.35 * g
    rgb = mix(rgb, ramp(c.fine, ["WHITEWASH_DARK", "SILICATE_LIGHT"]), (lime > 0.42) * 0.42)
    water = down(c, runs, 730) + 0.30 * g
    rgb = mix(rgb, "MORTAR_DARK", (water > 0.24) * 0.50)
    rgb = mix(rgb, "TAR", (water > 0.52) * 0.50)
    # coal smoke from the neighbours, caught under the eave; lightly
    smoke = ss(1.3, 0.1, at.slope(u) - 0.3 - y) + 1.2 * (c.n((0.9, 0.5, 9), 741, 3) - 0.5) + 0.35 * g
    rgb = mix(rgb, "SOOT", ((smoke > 0.55) * 0.55 + (smoke > 0.95) * 0.35) * soot)
    for k, (pts, w) in enumerate(at.cracks):
        crack = c.strokes([[(p - box[0], box[3] - q) for p, q in stairs(pts, 3 + k)]], w)
        rgb = mix(rgb, "COAL", (crack > 0.4) * 0.8)
    return foot(c, rgb, at, look["damp"], g)


# Digits cut out of tin: strokes in a box 0.8 wide and 1.4 high (y up), the gaps are the bridges that held the tin together.
STENCIL = {"1": [[(.14, 1.02), (.34, 1.28)], [(.46, 1.4), (.46, .76)], [(.46, .64), (.46, 0)]],
           "2": [[(.06, .98), (.08, 1.16), (.22, 1.31), (.34, 1.32)], [(.47, 1.32), (.62, 1.26), (.72, 1.10), (.70, .90), (.58, .70), (.44, .54)], [(.36, .45), (.16, .24), (.08, .09), (.34, .09)], [(.46, .09), (.78, .09)]],
           "3": [[(.06, 1.14), (.18, 1.29), (.34, 1.32)], [(.47, 1.32), (.62, 1.26), (.70, 1.10), (.66, .90), (.52, .77), (.36, .75)], [(.52, .70), (.68, .58), (.73, .38), (.64, .18), (.47, .08)], [(.34, .08), (.18, .11), (.06, .26)]]}


def stencilled(c, rgb, at, box, brick, blown, joint):
    """Dark paint dabbed through a stencil sixty years ago: thin in the joints, gone with every face the frost blew off, a faint mist round it."""
    ink, mist = np.zeros(c.u.shape), np.zeros(c.u.shape)
    for word, x, top, size, width in at.words:
        for ch in word:                                            # one digit over a gate: centred by its own width
            xs = [a for ln in STENCIL[ch] for a, _ in ln]
            x0 = x + (length(word) - min(xs) - max(xs)) / 2 * size
            lines = [[(x0 + a * size - box[0], box[3] - top + (1.4 - b) * size) for a, b in ln] for ln in STENCIL[ch]]
            ink = np.maximum(ink, c.strokes(lines, width))
            mist = np.maximum(mist, c.strokes(lines, width * 1.9))
    hold = 0.50 * c.n(0.26, 751, 3) + 0.28 * brick + 0.22 * c.n((0.05, 0.35, 9), 752, 2)
    keep = ((hold < 0.84) * 0.74 + (hold < 0.64) * 0.18) * np.where(joint, 0.75, 1.0) * ~blown
    rgb = mix(rgb, "TAR", (mist > ink) * (c.fine > 0.72) * (hold < 0.5) * ~blown * 0.35)
    return mix(rgb, ramp(0.3 + 0.5 * c.n(0.10, 753, 2) + 0.2 * (c.fine - 0.5), ["COAL", "COAL", "TAR", "SOOT"]), (ink > 0.5) * keep)


def foot(c, rgb, at, much=1.0, g=0.0):
    """Rising damp, its edge going up and down with the ground, and moss in it."""
    y = c.P[..., 1] - at.foot
    edge = 0.02 + 1.15 * c.n((1.9, 9, 1.9), 751, 3) ** 1.5
    k = ss(edge + 0.16, edge - 0.22, y + 0.30 * (c.n(0.10, 752, 2) - 0.5)) * min(1.0, much) + 0.3 * g
    rgb = mix(rgb, ramp(c.fine, ["MUD", "MORTAR_DARK", "TAR"]), (k > 0.35) * 0.28 + (k > 0.75) * 0.20)
    return mix(rgb, ramp(0.2 + 0.6 * c.fine, ["GRASS_DARK", "MOSS", "MOSS_LIGHT"]), (k > 0.3) * (c.n(0.13, 753, 3) + 0.7 * (c.n((1.2, 0.6, 1.2), 754, 2) - 0.5) > 0.58) * (c.fine > 0.2) * 0.6)


def gone(c, rgb, u, y, box, caps):
    """Where bricks fell out: the grey ones behind, clean of weather but furred with dust and old mortar."""
    if not caps:
        return rgb
    lost = np.zeros(u.shape)
    for poly, _ in caps:
        lost = np.maximum(lost, F.shape(c, box, poly))
    px, py = F.texels(c)
    back = grey_lay(px + 137, py + 3 * F.COURSE + 2, np.full(px.shape, 1)) * (0.50 + 0.3 * c.n(0.12, 761, 2))[..., None]
    back = mix(back, ramp(c.fine, ["MORTAR_DARK", "DIRT", "MORTAR_GREY"]), (c.n(0.05, 762, 2) + 0.25 * (c.fine - 0.5) > 0.56) * 0.7)
    rgb = rgb * (1 - lost[..., None]) + back * lost[..., None]
    t = max(1, int(round(1 / 64 / c.px)))
    rgb = mix(rgb, "COAL", np.clip(lost - np.roll(lost, 4 * t, 0), 0, 1) * 0.7)
    rim = np.clip(spread(lost, t) - lost, 0, 1)
    return mix(rgb, ramp(c.fine, ["MORTAR_DARK", "SILICATE_LIGHT"]), rim * (c.n(0.05, 763, 2) > 0.45) * 0.5)


def gravel(P):
    """Stones of mixed size lying close together in grey mortar: (0..1 that stone's own shade, 1 where it is stone, 1 on its upper edge)."""
    Q, i0 = P / 0.050, np.floor(P / 0.050)
    near, second, own, rise = np.full(P.shape[:-1], 9.0), np.full(P.shape[:-1], 9.0), np.zeros(P.shape[:-1]), np.zeros(P.shape[:-1])
    for step in np.ndindex(3, 3, 3):
        i = i0 + np.array(step) - 1
        h = [kit._hash(i[..., 0], i[..., 1], i[..., 2], k) for k in (871, 872, 873, 874, 875)]
        d = Q - i - np.stack(h[:3], -1)
        far = np.sqrt((d * d).sum(-1)) - 0.75 * h[3] ** 2           # the big ones push the small ones aside
        hit = far < near
        second = np.where(hit, near, np.minimum(second, far))
        near, own, rise = np.where(hit, far, near), np.where(hit, h[4], own), np.where(hit, d[..., 1], rise)
    return own, second - near > 0.16, rise > 0.22


def skinless(P, drift, weak=0.0):
    """How badly the skin of the concrete held at a spot: above concrete()'s `skin` it is gone."""
    return kit.n3(P + drift, 0.46, 804, 2) + 0.07 * (kit.n3(P + drift, 0.07, 805, 1) - 0.5) + weak


def concrete(c, tone=0.0, skin=0.6, dark=0.0, weak=0.0, cap=None, seen=None):
    """Old cast concrete of the piers, sills and beams: no marks of boards and no air holes (by flashlight those read as planks and nails,
    #1177), but cloudy patches in hard steps and, where the skin has come off, the gravel. skin = how much of it is left,
    weak = where more of it is gone, dark = damper, cap = (where only small pockets may be bare, pocket(dy) = those pockets), seen = a list
    that gets the bare spots, for guard()."""
    drift = np.array([c.o["place"].drift, 0.0, c.o["place"].drift * 0.7])

    def naked(dy):
        out = skinless(c.P + np.array([0.0, dy, 0.0]), drift, weak) > skin
        return np.where(cap[0], cap[1](dy), out) if cap else out
    cloud = c.n(0.55, 801, 4) + 0.14 * (c.n(0.13, 802, 1) - 0.5) + tone
    rgb = mix(ramp(0.5 + 0.5 * (c.fine - 0.5), ["CONCRETE_DARK", "MORTAR_GREY"]), "MORTAR_GREY", (cloud > 0.50) * 0.55)
    rgb = mix(rgb, "SILICATE", (cloud > 0.66) * 0.34)
    rgb = mix(rgb, "TAR", (cloud < 0.41) * 0.22)
    soil = c.n(0.38, 803, 3) + 0.16 * (c.n(0.11, 806, 1) - 0.5) + dark
    rgb = mix(rgb, "TAR", (soil > 0.58) * 0.24)
    rgb = mix(rgb, "TAR", (soil > 0.70) * 0.26)
    rgb = rgb * (0.80 + 0.07 * (c.n(0.19, 807, 2) > 0.5) + 0.05 * (c.n(0.33, 808, 2) > 0.52))[..., None]      # duller than the brick beside it
    bare, above = naked(0.0), naked(0.018)
    if seen is not None:
        seen.append(bare)
    own, stone, lit = gravel(c.P)
    raw = mix(ramp(own, ["MORTAR_DARK", "CONCRETE_DARK", "MORTAR_GREY", "DIRT", "SILICATE"]), "SILICATE_LIGHT", lit * 0.22)
    raw = np.where(stone[..., None], raw, mix(ramp(c.fine, ["MORTAR_DARK", "TAR"]), "CONCRETE_DARK", np.full(c.u.shape, 0.25)))
    if cap:                                                        # a pocket: small dull stones, never paler than the skin round them
        own, stone, _ = gravel(c.P * 1.35)
        small = mix(ramp(own, ["MORTAR_DARK", "CONCRETE_DARK", "DIRT", "CONCRETE_DARK"]), "TAR", ~stone * 0.40)
        raw = np.where(cap[0][..., None], small * 0.92, raw)
    rgb = np.where(bare[..., None], mix(rgb, raw, np.full(c.u.shape, 0.85)), rgb)
    rgb = mix(rgb, "TAR", (bare & ~above) * 0.45)     # the skin left above throws its shadow into the hollow
    return mix(rgb, "SILICATE", (~bare & above) * 0.30)


def hairline(c, rgb, pts):
    """A crack no wider than a hair, gone for a moment here and there. pts = [(along, up)] in metres."""
    u, y, off = c.P[..., 0], c.P[..., 1], np.full(c.u.shape, 9.0)
    for (a, b), (p, q) in zip(pts, pts[1:]):
        t = np.clip(((u - a) * (p - a) + (y - b) * (q - b)) / ((p - a) ** 2 + (q - b) ** 2), 0, 1)
        off = np.minimum(off, np.hypot(u - a - t * (p - a), y - b - t * (q - b)))
    return mix(rgb, "COAL", (off < 0.008) * (c.n(0.11, 881, 1) > 0.25) * 0.75)


def burst(c, rgb, lost):
    """Fresh broken concrete: stones, rust from the iron inside."""
    raw = ramp(c.n(0.025, 811, 1) + 0.3 * (c.fine - 0.5), ["MORTAR_DARK", "DIRT", "SILICATE_DARK", "SILICATE_LIGHT"])
    raw = mix(raw, "RUST", (c.n(0.07, 812, 2) > 0.5) * 0.45)
    return np.where(lost[..., None], raw, rgb)


def arris(c, lo, hi, a, b):
    """Is this spot on a corner that broke off? lo, hi = the outline of both corners, [(how far along, how deep)]."""
    return (b < np.interp(a, *zip(*lo))) | (b > c.o["across"] - np.interp(a, *zip(*hi)))


def scabs(c, rgb, u, y, spots, seen=None):
    """Patches where the skin was pushed off the iron: in each a bar or two, with rust washed down below."""
    for a, b, w, h in spots:
        e = np.hypot((u - a) / w, (y - b) / h) + 0.9 * (c.n(0.07, 821, 2) - 0.5)
        below = (y < b) * ss(w * 0.8, w * 0.2, np.abs(u - a) + 0.05 * (c.n((0.04, 0.5, 0.04), 822, 2) - 0.5)) * ss(h * 4.5, h, b - y)
        rgb = mix(rgb, ramp(c.fine, ["RUST", "OXIDE_RED", "RUST"]), (below > 0.35) * (c.n((0.03, 0.3, 0.03), 823, 2) > 0.42) * 0.5)
        rgb = burst(c, rgb, e < 1)
        if seen is not None:
            seen.append(e < 1)
        rgb = mix(rgb, "COAL", ((e < 1) & (np.hypot((u - a) / w, (y + 0.016 - b) / h) + 0.9 * (c.n(0.07, 821, 2) - 0.5) >= 0.93) & (y > b)) * 0.6)
        iron = (np.abs(u - a + 0.02) < 0.009) | (np.abs(y - b - 0.01) < 0.008)
        rgb = mix(rgb, ramp(c.fine, ["RUST", "RUST_BRIGHT"]), (iron & (e < 0.95)) * 0.9)
    return rgb


RUBBLE = 0.55        # metres of a pier bare from edge to edge: longer than this it reads as a column of stones, not as old concrete (#1177)


def rubble(at, x0, wide, skin, weak):
    """(top, limit). top = height of the top of the longest stretch of a pier's front that is bare from edge to edge, or None if it is
    shorter than RUBBLE. limit = (heights, the `skin` to use there) so that never more than half the width is bare: also a short band from
    edge to edge looks like a course of stones.
    Measured on a grid of its own, so that the front and both sides of a pier get the same answer. weak = as post() lays it, by place."""
    step = 0.01
    u, y = np.meshgrid(x0 + wide * (np.arange(24) + 0.5) / 24, np.arange(at.posts[round(x0, 2)][1], at.crown, step))
    P = np.stack([u, y, np.full(u.shape, at.look["piers"]["cast"])], -1)
    worn = skinless(P, np.array([at.drift, 0.0, at.drift * 0.7]), weak(P))
    full = (worn > skin).mean(1) > 0.9
    run = best = end = 0
    for i, hit in enumerate(full):
        run = run + 1 if hit else 0
        if run > best:
            best, end = run, i
    return y[end, 0] if best * step > RUBBLE else None, (y[:, 0], np.maximum(skin, np.median(worn, 1)))


def pockets(c, e, x0, wide, r):
    """What may be bare on such a pier below its pour line (e = metres above the line): one ragged pocket hanging from it, under half the
    pier's width and 0.4 m, skin left on both sides. Wide at the top: a tall one floating free looked like a little man, a second small one
    like a nail hole."""
    a = x0 + wide * (0.5 + r.choice([-0.14, 0.14]))

    def pocket(dy):
        P = c.P + np.array([0.0, dy, 0.0])
        out = np.hypot((P[..., 0] - a) / (0.25 * wide), (e + dy + 0.03) / 0.20) + 0.7 * (kit.n3(P, 0.06, 839, 2) - 0.5) < 0.85
        return out & (e + dy < 0) & (np.abs(c.N[..., 0]) < 0.5)
    return e < 0, pocket


def guard(u, y, x0, wide, low, seen, name):
    """Stops the bake when a pier's front is bare from edge to edge (gravel, rusty patches and broken corners together): a person turned that
    down three times on the first wall (#1177). Only above the ground."""
    bare, on = np.any(seen, 0), (u > x0) & (u < x0 + wide)
    up, rows = y[:, 0], (bare & on).sum(1) / np.maximum(on.sum(1), 1)
    step, run = abs(up[1] - up[0]), 0
    for h, part in zip(up, rows):
        run = run + 1 if part > 0.9 and h > low else 0
        if run * step > 0.03:
            raise ValueError("%s: the pier at %.2f m is bare from edge to edge at %.2f m up (gravel, rust patch and broken corners, %.0f %% of its width): another seed, or skin() in post()"
                             % (name, x0, h, 100 * part))
    return rows.max()


def post(c, box=None, x0=0.0, lo=None, hi=None, spots=(), **_):
    """A cast pier, each with its own story: how dark, how much of its skin is left, how far the eave has soaked it, where the pouring
    stopped for the night, where it cracked."""
    at, u, y = c.o["place"], c.P[..., 0], c.P[..., 1]
    r = np.random.default_rng(abs(int(round(c.o["x0"] * 100))) + at.salt + 7)
    tone, skin, dark, high = r.uniform(-0.09, 0.05), r.uniform(0.55, 0.66), r.uniform(-0.05, 0.07), at.crown - at.foot
    lines = []
    for k in range(r.choice([0, 1, 2], p=[0.3, 0.5, 0.2])):        # under a pour's edge the gravel was never rammed tight: pockets of bare stones
        level, tilt = at.foot + high * (0.20 + 0.42 * k + r.uniform(0, 0.25)), r.uniform(-0.15, 0.15)
        lines.append((level, tilt))
    drift = np.array([at.drift, 0.0, at.drift * 0.7])
    over = lambda P, k: P[..., 1] - lines[k][0] - lines[k][1] * (P[..., 0] - x0) - 0.11 * (kit.n3(P + drift, (0.17, 9, 0.17), 832 + k, 2) - 0.5)

    def weak(P):
        out = np.zeros(P.shape[:-1])
        for k in range(len(lines)):
            e = over(P, k)
            out += 0.34 * ss(-0.34, -0.02, e) * (e < 0) * kit.n3(P + drift, (0.20, 0.5, 0.20), 834 + k, 1)
        return out
    seams, cap = [over(c.P, k) for k in range(len(lines))], None
    wide = at.posts[round(x0, 2)][0]                               # the sides are not told it
    top, limit = rubble(at, x0, wide, skin, weak)
    if top is None:
        skin = np.interp(y, *limit)
        for _, b, _, h in spots:                                   # no gravel beside a broken-off patch: together they would go from edge to edge
            skin = skin + 0.6 * ss(1.45 * h + 0.25, 1.45 * h + 0.05, np.abs(y - b))
    else:                                                          # hung from the pour line nearest to it, if there is one
        near = min(range(len(lines)), key=lambda k: abs(lines[k][0] - top), default=None)
        e = y - top if near is None else seams[near]
        cap = pockets(c, e, x0, wide, np.random.default_rng(abs(int(round(x0 * 100))) + at.salt + 11))
    seen = []
    rgb = concrete(c, tone, skin, dark, weak(c.P), cap, seen)
    for e in seams:
        rgb = mix(rgb, "TAR", ((e < 0) & (e > -0.45)) * 0.14)
        rgb = mix(rgb, "COAL", (np.abs(e) < 0.022 * c.n(0.10, 838, 1)) * 0.60)
    wet = ss(r.uniform(1.2, 3.2), 0.0, at.crown - y) * 0.75 + 1.5 * (c.n((0.34, 0.50, 0.34), 831, 3) - 0.5) + 0.14 * (c.n(0.12, 836, 1) - 0.5)
    rgb = mix(rgb, "MORTAR_DARK", (wet > 0.40) * 0.45)
    rgb = mix(rgb, "TAR", (wet > 0.62) * 0.45)
    if r.random() < 0.65:                                          # from one corner to the other, in short turns
        a, b, n = at.foot + r.uniform(0.8, 0.6 * high), r.uniform(0.5, 1.3), 7
        left = r.random() < 0.5
        pts = [(x0 + c.o["across"] * ((i / n if left else 1 - i / n) + (r.uniform(-0.12, 0.12) if 0 < i < n else 0)), a + b * i / n + r.uniform(-0.06, 0.06)) for i in range(n + 1)] if box else []
        rgb = hairline(c, rgb, pts)
    if box:
        rgb = scabs(c, rgb, u, y, spots, seen)
        rgb = burst(c, rgb, arris(c, lo, hi, y, u - x0))
        worst = guard(u, y, x0, c.o["across"], at.posts[round(x0, 2)][1], seen + [arris(c, lo, hi, y, u - x0)], "wall " + at.side)
        print("pier at %.2f m: at most %.0f %% of its width bare" % (x0, 100 * worst))
    damp = ss(0.95, 0.10, y - at.foot + 1.3 * (c.n(0.30, 837, 3) - 0.5))
    rgb = mix(rgb, ramp(c.fine, ["MORTAR_DARK", "TAR"]), ((damp > 0.35) * 0.30 + (damp > 0.80) * 0.25))
    return foot(c, rgb, at)


def eave(c, box=None, lo=None, joints=(), spots=(), **_):
    """The long beam under the roof: one casting beside the other, a wet black joint between."""
    u, y = c.P[..., 0], c.P[..., 1]
    low = c.N[..., 1].mean() < -0.5
    hold, seen, whole = 0.68, [], c.o["place"].look.get("whole_beams") and box
    if whole:
        hold = lying(c, hold)
        for a, _, w, _ in spots:                                   # no gravel beside a rusty patch, as on the piers
            hold = hold + 0.6 * ss(1.45 * w + 0.25, 1.45 * w + 0.05, np.abs(u - a))
    rgb = concrete(c, -0.06 if low else 0.0, hold, seen=seen)
    for a in joints:
        rgb = mix(rgb, "TAR", ss(0.16, 0.02, np.abs(u - a) + 0.12 * (c.n((0.09, 0.3, 0.09), 841, 2) - 0.5)) * 0.55)
        rgb = mix(rgb, "COAL", (np.abs(u - a) < 0.009) * 0.8)
    drip = c.n((0.45, 0.5, 0.45), 842, 3) + 0.9 * (c.n((1.5, 9, 9), 843, 2) - 0.5)
    rgb = mix(rgb, "SOOT", (drip > 0.74) * 0.40 * (0.6 + 0.4 * c.fine))
    if box:
        rgb = scabs(c, rgb, u, y, spots, seen)
        chips = y - box[2] < np.interp(u, *zip(*lo))
        if whole:
            unbroken(c, seen + [chips])
        rgb = burst(c, rgb, chips)
    return mix(rgb * (0.62 if low else 1.0), ramp(c.fine, ["GRASS_DARK", "MOSS"]), (c.n(0.13, 844, 3) > 0.66) * 0.45)


def unbroken(c, bare):
    """Stops the bake when a low cast piece (beam, course, sill) is bare from its lower edge to its upper one: the rule of guard(), lying down.
    Only for a look that says "skin" or "whole_beams"."""
    full, run = np.any(bare, 0).mean(0) > 0.9, 0
    for hit in full:
        run = run + 1 if hit else 0
        if run * c.px > 0.03:
            raise ValueError("wall %s: a cast beam is bare from edge to edge: another seed, or more \"skin\"" % c.o["place"].side)


def slab(c, **_):
    """Sills: concrete, moss and dirt lying on top, black where the water hangs on the edge."""
    skin = c.o["place"].look.get("skin")                           # how much of it low pieces keep; none = the big hall's
    rgb = concrete(c, 0.0, skin or 0.66)
    if c.N[..., 1].mean() > 0.5:
        return mix(rgb, ramp(c.fine, ["MUD", "MOSS", "GRASS_DARK"]), (c.n(0.16, 851, 3) > 0.50) * 0.65)
    return burst(c, rgb, c.n((0.20, 0.06, 0.20), 852, 2) > 0.80)


def lying(c, skin):
    """The `skin` for a beam's front with which never more than two fifths of its height is bare gravel."""
    place = c.o["place"]
    return np.maximum(skin, np.quantile(skinless(c.P, np.array([place.drift, 0.0, place.drift * 0.7])), 0.6, axis=0))


def beam(c, at=0.0, **_):
    """The cast beam over a window: rust at its lower edge where the steel frame is built in."""
    place, skin, seen = c.o["place"], c.o["place"].look.get("skin"), []
    hold, whole = skin or 0.66, skin or place.look.get("whole_beams")
    if whole and c.N[..., 2].mean() > 0.5:
        hold = lying(c, hold)
    rgb, y = concrete(c, 0.0, hold, seen=seen), c.P[..., 1]
    if c.N[..., 2].mean() > 0.5:
        deep = (0.05 if whole else 0.10) * ss(0.62, 0.78, c.n((0.30, 9, 9), 862, 3))
        if whole:
            unbroken(c, seen + [(y - at) < deep])
        rgb = mix(rgb, ramp(c.fine, ["RUST", "OXIDE_RED"]), (c.n((0.06, 9, 9), 861, 2) > 0.66) * ss(0.16, 0.0, y - at) * 0.55)
        rgb = burst(c, rgb, (y - at) < deep)
    return rgb


def grey_side(c, tag, **o):
    """Every other face of brick (reveals, the ends of the wall): the foundry's painters, laying grey bricks."""
    F.lay = grey_lay
    try:
        return {"bed": bed, "jamb": side_of_gate}[tag](c, **o) if tag in ("bed", "jamb") else F.foundry(c, tag, **o)
    finally:
        F.lay = _red_lay


def side_of_gate(c, **o):
    """The thickness of the grey wall beside a gate: rubbed black up to shoulder height, its edges knocked pale."""
    rgb, y = F.worn(c, 0.15), c.P[..., 1]
    rub = ss(2.2, 1.0, y - o.get("foot", 0.0) + 0.8 * (c.n(0.25, 691, 3) - 0.5))
    rgb = mix(rgb, "TAR", (rub > 0.5) * 0.35)
    return mix(rgb, ramp(c.fine, ["SILICATE", "SILICATE_LIGHT"]), (c.edge < 0.02) * (c.n(0.07, 692, 2) > 0.55) * 0.4)


CAST = dict(post=post, eave=eave, sill=slab, lintel=beam)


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
    if o["place"].look.get("stone") == "silicate":
        return CAST[tag](c, **o) if tag in CAST else grey_side(c, tag, **o)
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
F.PAINTERS["works_wall"] = lambda c, tag=None, **o: silicate(c, **o) if c.o["place"].look.get("stone") == "silicate" else wall(c, **o)
F.BRICKS = F.BRICKS + ("works_wall",)
