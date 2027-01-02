"""Paint for the courtyard of depot 6's warehouse (#1272, depot_magazyn_yard_shapes.py): materials `mag_yard` and `mag_leaf`.
Every stain lies where it does in the yard (x away from the wall, z along it, y up), so it runs on from face to face. Hard edges, no blends.
The iron and the green door are the works' gates' own (depot_works_gates_paint.py). Colours: palette names only.
"""
import numpy as np
import cellar_props_kit as kit
import depot_works_gates_paint as G
from cellar_props_kit import mix, ramp, ss


# ---------------------------------------------------------------- concrete

def cast(c, tone=0.0):
    """Old poured concrete: clouds of grey, its skin gone in patches down to the gravel."""
    n = c.n
    t = 0.44 + tone + 0.62 * (n(1.1, 1301, 3) - 0.5) + 0.34 * (n(0.16, 1302, 2) - 0.5) + 0.20 * (c.fine - 0.5)
    rgb = ramp(t, ["TAR", "MORTAR_DARK", "CONCRETE_DARK", "SILICATE_DARK", "CONCRETE", "SILICATE_LIGHT"])
    bare = n(0.55, 1303, 3) + 0.15 * (n(0.05, 1304, 2) - 0.5)
    grit = ramp(n(0.030, 1305, 1), ["SOOT", "CINDER", "MORTAR_DARK", "MORTAR_GREY"])
    rgb = mix(rgb, grit, (bare > 0.64) * 0.8)
    return mix(rgb, "TAR", ((bare > 0.61) & (bare <= 0.64)) * 0.5)


def cracks(c, rgb, count, seed):
    """Thin broken lines that wander across the whole face from one edge, each with a branch; they fade out, never close into a ring."""
    r, lines = np.random.default_rng(seed), []
    for _ in range(count):
        u, v, way = r.uniform(0.05, 0.95) * c.w, 0.0, r.uniform(1.0, 2.1)
        path = [(u, v)]
        for k in range(int(r.integers(7, 15))):
            way += r.normal(0, 0.42) + 0.25 * (1.57 - way)
            u, v = u + 0.10 * np.cos(way), v + 0.10 * np.sin(way)
            path.append((u, v))
            if k == 4:
                lines.append([(u, v), (u + r.normal(0, 0.12), v + 0.09), (u + r.normal(0, 0.25), v + 0.16)])
        lines.append(path)
    return mix(rgb, "COAL", (c.strokes(lines, 0.014) > 0.5) * (c.n(0.14, seed, 2) > 0.34) * 0.7)


def deck(c, gap):
    x, z = c.P[..., 0], c.P[..., 2]
    n = c.n
    rgb = cracks(c, cast(c, 0.05), 6, 1311)
    # wheels of barrows: from both doors straight out to the edge, black and ground smooth
    for at, lean in ((-1.5, 0.05), (2.8, -0.04)):
        for s in (-0.36, 0.36):
            d = np.abs(z - at - s - lean * x - 0.10 * (n((0.9, 1, 1), 1321, 2) - 0.5))
            rgb = mix(rgb, "TAR", (d < 0.055 + 0.05 * n(0.3, 1322, 2)) * (n((0.35, 1, 0.08), 1323, 2) > 0.40) * 0.50)
    oil = np.hypot(x - 1.7, (z - 0.9) * 0.8) + 0.9 * (n(0.45, 1324, 3) - 0.5)
    rgb = mix(rgb, "TAR", (oil < 0.45) * 0.5 + (oil < 0.25) * 0.3)
    rgb = mix(rgb, ramp(c.fine, ["MUD", "SOOT", "DIRT"]), (x + 0.45 * n(0.3, 1325, 3) < 0.34) * 0.6)                       # dirt swept to the wall
    rgb = mix(rgb, ramp(c.fine, ["GRASS_DARK", "MOSS", "MOSS_LIGHT"]), (x + 0.5 * n(0.22, 1326, 3) < 0.26) * (n(0.5, 1327, 2) > 0.5) * 0.7)
    wet = n((1.3, 1, 1.6), 1328, 3)
    rgb = mix(rgb, "CINDER", (wet > 0.60) * 0.42)
    near = (x > 2.62 + 0.25 * n(0.16, 1329, 3))
    rgb = mix(rgb, "RUST", near * (n(0.10, 1330, 2) > 0.45) * 0.45)
    hole = (z > gap[0] - 0.12) & (z < gap[1] + 0.12) & (x > 2.72 + 0.3 * (n(0.10, 1331, 2) - 0.5))
    return mix(rgb, ramp(c.fine, ["CINDER", "MORTAR_GREY"]), hole * 0.75)


def front(c, gap=None):
    """The face of the ramp: pale prints of the boards it was cast in, rust from the edge, lorries' bumps, damp and moss from the ground."""
    y, z = c.P[..., 1], c.P[..., 2] + c.P[..., 0] * 0.7
    n = c.n
    rgb = cast(c, 0.13)
    row = np.floor((y + 0.02 * (n((2.5, 1, 2.5), 1341, 2) - 0.5)) / 0.19)
    rgb = mix(rgb, "MORTAR_DARK", (kit._hash(row, row * 0, row * 0, 1342) > 0.5) * 0.16)
    rgb = mix(rgb, "TAR", ((y / 0.19) % 1.0 < 0.09) * (n((0.8, 0.05, 0.8), 1343, 2) > 0.42) * 0.6)
    rgb = cracks(c, rgb, 7 if gap else 0, 1344)
    fall = n((0.07, 3.0, 0.07), 1351, 3) + 0.30 * (n((0.6, 3.0, 0.6), 1352, 2) - 0.5)                                       # water off the edge
    down = np.clip((1.12 - y) / 1.1, 0, 1)
    rgb = mix(rgb, ramp(c.fine, ["RUST", "OXIDE_RED"]), (fall > 0.58 + 0.26 * down) * 0.62)
    rgb = mix(rgb, "TAR", (n((0.09, 2.2, 0.09), 1353, 3) > 0.60 + 0.12 * down) * 0.50)
    if gap:                                                        # the torn-off length let the water in
        hole = (z - 2.09 > gap[0] - 0.1) & (z - 2.09 < gap[1] + 0.1) & (y > 1.0 - 0.45 * n((0.12, 1, 0.12), 1354, 3))
        rgb = mix(rgb, ramp(n(0.03, 1355, 1), ["CINDER", "MORTAR_DARK", "MORTAR_GREY"]), hole * 0.8)
    for i, (at, h) in enumerate(((0.4, 0.72), (3.1, 0.80), (4.0, 0.66))):                                                   # tailboards backed into it
        d = np.hypot((z - 2.09 - at) * 0.55, (y - h) * 1.6) + 0.12 * (n(0.08, 1361 + i, 2) - 0.5)
        rgb = mix(rgb, ramp(c.fine, ["SILICATE_DARK", "MORTAR_GREY"]), (d < 0.13) * 0.7)
        rgb = mix(rgb, "COAL", ((d >= 0.13) & (d < 0.155)) * (y > h) * 0.6)
    wet = y - 0.60 * n((0.35, 9, 0.35), 1365, 3) - 0.10 * (n(0.06, 1366, 2) - 0.5)
    rgb = mix(rgb, "CINDER", (wet < 0.10) * 0.45)
    rgb = mix(rgb, ramp(c.fine, ["MUD", "SOOT"]), (wet < -0.08) * 0.55)
    green = (y < 0.42) & (n((0.20, 0.13, 0.20), 1367, 3) > 0.52 + 0.45 * y) & (c.fine > 0.2)
    return mix(rgb, ramp(0.2 + 0.6 * c.fine, ["GRASS_DARK", "MOSS", "MOSS_LIGHT"]), green * 0.65)


def step(c, tag, at):
    """Trodden hollow and pale in the middle, black in the corner, a broken nose with gravel in it."""
    n, z = c.n, c.P[..., 2]
    rgb = cast(c, 0.05 if tag == "tread" else -0.08)
    nose = np.abs(c.P[..., 0] - at[0]) if tag == "tread" else at[1] - c.P[..., 1]
    deep = (0.289 - nose) if tag == "tread" else (c.P[..., 1] - at[1] + 0.133)
    walked = ss(0.62, 0.15, np.abs(z + 4.25) + 0.3 * (n(0.2, 1371, 2) - 0.5))
    if tag == "tread":
        rgb = mix(rgb, ramp(c.fine, ["CONCRETE", "SILICATE_LIGHT"]), (walked > 0.55) * (nose < 0.20) * 0.45)
    rgb = mix(rgb, ramp(c.fine, ["SOOT", "MUD"]), (deep + 0.05 * (n(0.08, 1372, 2) - 0.5) < 0.05) * 0.65)
    rgb = mix(rgb, ramp(c.fine, ["GRASS_DARK", "MOSS"]), (deep < 0.09) * (walked < 0.4) * (n(0.10, 1373, 3) > 0.45) * 0.7)
    broke = nose + 0.07 * (n(0.07, 1374, 2) - 0.5) < 0.020
    return mix(rgb, ramp(n(0.025, 1375, 1), ["CINDER", "MORTAR_GREY", "SILICATE_LIGHT"]), broke * 0.75)


# ---------------------------------------------------------------- bricks, iron, tin

def pillar(c):
    """Bricks of the wall behind, a shade redder, under the same smoke; the gate's leaves and lorries knocked the corners off."""
    n, P = c.n, c.P
    along = P[..., 2] if abs(c.N[..., 0].mean()) > 0.5 else P[..., 0]
    row = np.floor(P[..., 1] / 0.0781)
    col = np.floor(along / 0.25 + 0.5 * (row % 2) + 0.13)
    joint = (P[..., 1] / 0.0781 - row < 0.17) | (np.abs((along / 0.25 + 0.5 * (row % 2) + 0.13) % 1.0) < 0.06)
    own = kit._hash(col, row, row * 0, 1401)
    rgb = ramp(0.15 + 0.7 * own + 0.35 * (n(0.09, 1402, 2) - 0.5) + 0.15 * (c.fine - 0.5), ["BRICK_SOOT", "BRICK_SOOT", "BRICK_DARK", "BRICK_DARK", "BRICK"])
    rgb = mix(rgb, "MORTAR_DARK", joint * 0.75)
    soot = n((0.5, 0.9, 0.5), 1403, 3) + 0.3 * (n((0.05, 0.8, 0.05), 1404, 2) - 0.5)
    rgb = mix(rgb, "SOOT", (soot > 0.46) * 0.28 + (soot > 0.62) * 0.28)
    rgb = mix(rgb, "WHITEWASH_DARK", (n((0.06, 0.9, 0.06), 1405, 3) > 0.66) * (P[..., 1] > 1.5) * 0.35)                        # lime washed out of the cap
    chip = c.edge + 0.07 * (n(0.10, 1406, 2) - 0.5) < 0.012
    rgb = mix(rgb, ramp(own, ["BRICK", "BRICK_LIGHT"]), chip * 0.6)
    wet = P[..., 1] - 0.9 * n((0.25, 9, 0.25), 1407, 3)
    rgb = mix(rgb, ramp(c.fine, ["MUD", "SOOT"]), (wet < 0.0) * 0.5)
    return mix(rgb, ramp(c.fine, ["GRASS_DARK", "MOSS"]), (P[..., 1] < 0.5) * (n(0.10, 1408, 3) > 0.50 + 0.3 * P[..., 1]) * 0.6) * 0.92


def iron(c, pale=0.0, dark=0.34):
    """Bars that lost their black paint: rust in clouds along the whole gate, paint left in scraps, hands rubbed it at the lock."""
    n = c.n
    t = 0.50 + 0.85 * (n(0.55, 1411, 3) - 0.5) + 0.35 * (n(0.06, 1412, 2) - 0.5) + 0.25 * (c.fine - 0.5)
    rgb = ramp(t, ["SOOT", "BRICK_SOOT", "RUST", "RUST", "OXIDE_RED", "RUST_BRIGHT"])
    rgb = mix(rgb, "TAR", np.full(c.u.shape, dark))
    rgb = mix(rgb, "COAL", (n((0.22, 0.30, 0.22), 1413, 3) > 0.58) * 0.65)
    rgb = mix(rgb, ramp(c.fine, ["MUD", "MOSS"]), (c.P[..., 1] < 0.30 + 0.2 * (n(0.2, 1414, 2) - 0.5)) * (c.fine > 0.4) * 0.5)
    return mix(rgb, ramp(c.fine, ["CINDER", "LEAD_GREY"]), (c.edge < 0.008) * (n(0.08, 1415, 2) > 0.62 - pale) * 0.55)


def edge(c):
    """The ramp's angle iron: wheels and crates keep its upper edge bare, the rest is rust with dents full of soot."""
    n, x, y = c.n, c.P[..., 0], c.P[..., 1]
    rgb = iron(c, dark=0.10)
    top = c.N[..., 1].mean() > 0.5
    rub = (np.abs(x - 3.0) if top else 1.2 - y) + 0.05 * (n((0.1, 0.1, 0.25), 1421, 3) - 0.5)
    rgb = mix(rgb, ramp(c.fine, ["CINDER", "LEAD_GREY", "STEEL" if "STEEL" in kit.PAL else "LEAD_GREY"]), (rub < 0.030) * (n((1, 1, 0.4), 1422, 2) > 0.30) * 0.75)
    rgb = mix(rgb, "SOOT", (n((0.05, 0.05, 0.10), 1423, 2) > 0.72) * 0.6)
    bolt = np.hypot((c.P[..., 2] + 0.2) % 0.9 - 0.45, (y - 1.145) if not top else (x - 2.94))
    return mix(mix(rgb, "COAL", (bolt < 0.026) * 0.7), "RUST_BRIGHT", (bolt < 0.014) * 0.7)


def tin(c, under):
    """Corrugated roofing: dull zinc left in the lee, rust from every overlap and nail row, soot off the wall and wet leaves on top."""
    n, x, z = c.n, c.P[..., 0], c.P[..., 2]
    sheet = np.floor((z - 1.2) / 0.8)
    own = kit._hash(sheet, sheet * 0, sheet * 0, 1431)
    t = 0.42 + 0.30 * (own - 0.5) + 0.5 * (n(0.5, 1432, 3) - 0.5) + 0.2 * (c.fine - 0.5)
    rgb = ramp(t, ["CINDER", "MORTAR_DARK", "LEAD_GREY", "CONCRETE"])
    lap = np.abs((z - 1.2) % 0.8 - 0.02)
    eat = n((0.5, 1, 0.12), 1433, 3) + 0.30 * (own - 0.3) + 0.25 * ss(0.14, 0.0, lap) + 0.22 * ss(0.45, 0.0, 1.6 - x)
    rust = ramp(0.5 + 0.9 * (n(0.16, 1434, 3) - 0.5) + 0.3 * (c.fine - 0.5), ["SOOT", "BRICK_SOOT", "RUST", "OXIDE_RED"])
    rgb = mix(rgb, rust, (eat > 0.50) * 0.9)
    rgb = mix(rgb, "TAR", ((eat > 0.47) & (eat <= 0.50)) * 0.6)
    rgb = mix(rgb, "COAL", (lap < 0.012) * 0.7)
    if under:
        return mix(rgb, "SOOT", (n(0.4, 1435, 3) > 0.45) * 0.35)
    rgb = mix(rgb, ramp(c.fine, ["MUD", "MOSS", "DIRT"]), (x - 0.5 * n((1, 1, 0.3), 1436, 3) < 0.02) * 0.7)
    for at in (0.12, 0.80, 1.45):
        nail = np.hypot(x - at, (z % 0.2) - 0.1)
        rgb = mix(rgb, "COAL", (nail < 0.014) * 0.8)
    return rgb


def yard(c, tag, gap=None, step=None, under=False, **_):
    return {"deck": lambda: deck(c, gap), "front": lambda: front(c, gap), "side": lambda: front(c), "broken": lambda: mix(cast(c), ramp(c.n(0.03, 1355, 1), ["SOOT", "CINDER", "MORTAR_GREY"]), np.full(c.u.shape, 0.7)),
            "riser": lambda: treads(c, tag, step), "tread": lambda: treads(c, tag, step), "pillar": lambda: pillar(c), "cap": lambda: cast(c, 0.05) * 0.9, "edge": lambda: edge(c),
            "iron": lambda: iron(c), "beam": lambda: iron(c, 0.0, 0.5), "forged": lambda: iron(c, 0.12, 0.45), "tin": lambda: tin(c, under)}[tag]()


treads = step


# ---------------------------------------------------------------- the leaves

def boards(c, s, side):
    """Upright boards in the iron frame: brown-red oil paint worn to grey wood, one board newer than the rest, rust under every bolt, black feet."""
    P = c.P
    x, y = P[..., 0], P[..., 1]
    n = lambda cell, seed, octaves=2: s.n(P, cell, seed, octaves, side)
    r = np.random.default_rng(s.seed + 3)
    cuts = [-s.half]
    while cuts[-1] < s.half:
        cuts.append(cuts[-1] + r.uniform(0.115, 0.165))
    cuts = np.array(cuts)
    lean = x + 0.006 * (y - s.high / 2) * (r.random() - 0.5)
    i = np.clip(np.searchsorted(cuts, lean, "right") - 1, 0, len(cuts) - 2)
    own = r.random(len(cuts))[i]
    grain = n((0.011, 0.9, 1), 1501, 2) + 0.4 * (n((0.03, 0.35, 1), 1502, 2) - 0.5) 
    t = 0.46 + 0.45 * (own - 0.5) + 0.55 * (grain - 0.5) + 0.30 * (n((0.5, 0.7, 1), 1503, 3) - 0.5) + 0.12 * (c.fine - 0.5)
    rgb = ramp(t, ["TAR", "WOOD_DARK", "MORTAR_DARK", "WOOD", "DIRT", "SILICATE_DARK"])
    rgb = mix(rgb, "CINDER", (n((0.3, 0.6, 1), 1504, 3) > 0.52) * 0.35)
    # the paint keeps to whole boards: each holds it longer or shorter
    a, b = s.limit[side]
    f = s.wear(P, side) + 0.22 * (own - 0.5) + 0.16 * (grain - 0.5)
    fade = s.look["fade"]
    skin = ramp(0.55 - 0.15 * fade + 0.7 * (n((0.7, 1.1, 1), 1505, 3) - 0.5) + 0.25 * (grain - 0.5) + 0.12 * (c.fine - 0.5), ["TAR", "BRICK_SOOT", "WOOD_DARK", "BRICK_DARK", "RUST"])
    rgb = mix(rgb, skin, (f <= a) * 0.80)
    rgb = mix(rgb, "SOOT", ((f > a) & (f <= a + 0.02)) * 0.4)
    fresh = i == r.integers(1, len(cuts) - 2)                      # a board put in later
    rgb = mix(rgb, ramp(t, ["WOOD_DARK", "WOOD", "VARNISH", "DIRT"]), fresh * 0.8)
    e = np.minimum(lean - cuts[i], cuts[i + 1] - lean)
    rgb = mix(rgb, "COAL", (e < 0.0045 + 0.004 * own) * 0.92)
    rgb = mix(rgb, "TAR", ((e < 0.014) & (c.fine > 0.45)) * 0.4)
    for k, (bx, by, far) in enumerate(s.bolts):                    # water off the straps
        d = by - 0.03 - y
        tear = (d > 0) & (d < far * 0.8) & (np.abs(x - bx - 0.01 * np.sin(y * 9 + k)) < 0.022 * (1.1 - d / far))
        rgb = mix(rgb, ramp(c.fine, ["RUST", "OXIDE_RED"]), tear * 0.65)
    hx, hy = s.hand
    reach = np.hypot(x - hx, (y - hy) * 0.6) + 0.16 * (n((0.1, 0.12, 1), 1506, 3) - 0.5)
    rgb = mix(rgb, "TAR", ((reach < 0.20) * 0.35 + (reach < 0.12) * 0.25) * s.look["grease"])
    soot = s.high - y - 0.5 * n((0.25, 1, 1), 1507, 3)
    rgb = mix(rgb, "SOOT", (soot < 0.08) * 0.5)
    wet = y - 0.65 * n((0.12, 9, 1), 1508, 3)
    rgb = mix(rgb, ramp(c.fine, ["MUD", "SOOT", "TAR"]), (wet < 0.06) * 0.45 + (wet < -0.10) * 0.3)
    rgb = mix(rgb, ramp(c.fine, ["GRASS_DARK", "MOSS"]), (y < 0.25) * (n((0.1, 0.08, 1), 1509, 3) > 0.62) * 0.6)
    return rgb * 0.84                                              # the smoke of the whole yard lies on it too


def leaf(c, tag, spot, **o):
    if spot.look["kind"] == "boards":
        if tag == "sheet":
            return boards(c, spot, 1 if c.face == "out" else -1)
        if tag == "frame":                                         # bare angle iron
            n = lambda cell, seed, octaves=2: spot.n(c.P, cell, seed, octaves, 1)
            rgb = mix(G.rusty(c, n, 0.06), "TAR", np.full(c.u.shape, 0.30))
            return mix(rgb, ramp(c.fine, ["RUST_BRIGHT", "LEAD_GREY"]), (c.edge < 0.010) * (n((0.07, 0.10, 1), 85, 2) > 0.58) * 0.5)
    return G.gates(c, tag, spot, **o)
