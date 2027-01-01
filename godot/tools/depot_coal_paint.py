"""Paint for the coal heap by the power station (#1177, depot_coal_shapes.py): material `coal`.

Coal has to read as coal at night and not as a hole: each lump in the picture has its own tone and a dark gap round it, the old part is grey
with dust, the dug face is fresh and black with a few dull glints. Laid out over the whole heap. Edges are hard, no blends; palette names only.
"""
import numpy as np
import cellar_props_kit as kit
import depot_paint as D
from cellar_props_kit import _hash, mix, n3, ramp

BLACKS = ["COAL", "COAL", "STEEL_DARK", "TAR", "CINDER", "LEAD_GREY"]


def stones(u, v, size, seed):
    """Broken lumps: (own number of the nearest one, distance to the gap in sizes, how lit its side is -1..1)."""
    a, b = u / size, v / size
    i, j = np.floor(a), np.floor(b)
    best, second = np.full(u.shape, 9.0), np.full(u.shape, 9.0)
    own, du, dv = np.zeros(u.shape), np.zeros(u.shape), np.zeros(u.shape)
    for p in (-1, 0, 1):
        for q in (-1, 0, 1):
            x, y = i + p, j + q
            z = np.zeros_like(x)
            ox, oy = x + _hash(x, y, z, seed), y + _hash(x, y, z + 1, seed)
            k = np.abs(a - ox) * 0.75 + np.abs(b - oy) * 0.75 + 0.35 * np.maximum(np.abs(a - ox), np.abs(b - oy))   # corners, not bubbles
            near = k < best
            second = np.where(near, best, np.minimum(second, k))
            own = np.where(near, _hash(x, y, z + 2, seed), own)
            du, dv = np.where(near, a - ox, du), np.where(near, b - oy, dv)
            best = np.where(near, k, best)
    turn = own * 6.28
    return own, second - best, np.cos(turn) * du + np.sin(turn) * dv


def black(c, at, fresh, dusty, tone=0.0):
    P = c.P + at
    big, gap, lit = stones(c.u + 0.05 * (c.n(0.3, 11) - 0.5), c.v + 0.05 * (c.n(0.3, 12) - 0.5), 0.21, 77)
    own, gap2, lit2 = stones(c.u, c.v, 0.075, 78)
    lumpy = n3(P, 0.55, 1180, 2) + 0.5 * (big - 0.5) > 0.5        # lumps here, slack there
    step = np.where(lumpy, np.where(lit > 0.05, 0.16, -0.05) + 0.46 * (big - 0.5), np.where(lit2 > 0, 0.08, -0.04) + 0.30 * (own - 0.5))
    wide = n3(P, 1.7, 1181, 3) - 0.5
    t = 0.44 + 0.10 * tone + step + 0.30 * wide - 0.10 * fresh + 0.08 * (c.fine - 0.5)
    rgb = ramp(np.round(np.clip(t, 0, 0.8) * 9) / 9, BLACKS)
    hole = np.where(lumpy, gap < 0.13, gap2 < 0.12)
    rgb = mix(rgb, "COAL", hole * np.where(lumpy, 0.85, 0.6))
    film = dusty * (0.55 * n3(P, 0.9, 1182, 3) + 0.45 * n3(P, 0.14, 1183, 2)) + 0.16 * (c.fine - 0.5)
    rgb = mix(rgb, ramp(c.fine, ["CINDER", "LEAD_GREY", "MORTAR_GREY"]), (film > 0.47) * ~hole * 0.45)
    rgb = mix(rgb, ramp(c.fine, ["DIRT", "MORTAR_GREY", "SILICATE_DARK"]), (film > 0.56) * ~hole * 0.45)
    edge = np.where(lumpy, (gap > 0.13) & (gap < 0.24), False)
    glint = edge & (lit > 0.02) & (big > 0.84 - 0.16 * fresh) & (n3(P, 0.07, 1184, 1) > 0.5)
    return mix(rgb, ramp(c.fine, ["GLASS_DIRTY", "LEAD_GREY", "SILICATE_DARK"]), glint * 0.8)


def heap(c, at, look, **_):
    P = c.P + at
    x, y, z = P[..., 0], P[..., 1], P[..., 2]
    x0, x1, z0, z1 = look["inside"]
    crest = look["face"]["crest"]
    fresh = np.clip((x - crest + 0.6 * (n3(P, 0.5, 1190, 3) - 0.5)) / 0.35, 0, 1)
    fresh = np.maximum(fresh, 0.5 * (np.abs(x - 2.0) < 1.5))       # the belt's hollow slides too
    up = np.clip((c.N[..., 1] - 0.55) / 0.4, 0, 1)
    rgb = black(c, at, fresh, (0.45 + 0.65 * up) * (1 - 0.72 * fresh))
    trickle = n3(np.stack([y * 0 + x * 0.25, y * 0, z], -1), (1.1, 1, 0.34), 1191, 3) + 0.5 * (n3(P, 0.13, 1195, 2) - 0.5)      # slack that ran down the dug face
    low = np.clip(1.25 - y / 1.9, 0, 1)
    run = (fresh > 0.6) & (trickle + 0.25 * low + 0.1 * (c.fine - 0.5) > 0.86)
    rgb = mix(rgb, ramp(c.fine, ["SOOT", "STEEL_DARK", "CINDER"]), run * 0.7)
    side = np.minimum(np.minimum(z - z0, z1 - z), x - x0)          # damp comes off the walls and up from the ground
    wet = (side + 0.5 * (n3(P, 0.3, 1192, 3) - 0.5) < 0.16) | (y + 0.4 * (n3(P, 0.25, 1193, 3) - 0.5) < 0.12)
    rgb = mix(rgb, "TAR", wet * 0.55)
    ash = (fresh < 0.4) & (n3(P, 0.75, 1194, 3) > 0.70) & (c.fine > 0.25)                  # a grey skin of wind-blown dirt
    return mix(rgb, ramp(c.fine, ["CINDER", "DIRT", "MORTAR_GREY"]), ash * 0.45)


def lump(c, at, fresh, tone, **_):
    up = float(np.clip(c.N[..., 1].mean(), 0, 1))
    own = np.random.default_rng(c.seed + len(c.face) * 7 + ord(c.face[1])).uniform(-1, 1)   # every broken side another grey
    t = 0.56 + 0.07 * tone + 0.12 * own + 0.14 * up - 0.10 * fresh + 0.22 * (c.n(0.05, 1201, 2) - 0.5) + 0.08 * (c.fine - 0.5)
    rgb = ramp(np.round(np.clip(t, 0, 1) * 9) / 9, BLACKS)
    layer = np.abs((c.v * 1.0 + 0.3 * c.u) % 0.055 - 0.02) < 0.006  # coal splits in layers
    rgb = mix(rgb, "COAL", layer * (c.n(0.07, 1202, 1) > 0.5) * 0.7)
    rgb = mix(rgb, ramp(c.fine, ["CINDER", "MORTAR_GREY"]), (up > 0.5) * (c.n(0.06, 1203, 2) > 0.45 + 0.25 * fresh) * 0.5)
    rim = (c.edge < 0.012) & (c.n(0.16, 1204, 2) > 0.60) & (c.fine > 0.25)
    return mix(rgb, ramp(c.fine, ["LEAD_GREY", "MORTAR_GREY", "SILICATE_DARK"]), rim * 0.5)


def blade(c, **_):
    return mix(kit.rust(c, 0.05), "LEAD_GREY", (c.v > c.h * 0.7) * (c.n(0.05, 1211, 2) > 0.45) * 0.6)


def handle(c, **_):
    rgb = ramp(0.45 + 0.6 * (c.n((0.03, 0.4, 0.03), 1212, 2) - 0.5) + 0.25 * (c.fine - 0.5), ["SOOT", "WOOD_DARK", "WOOD", "DIRT"])
    return mix(rgb, "SOOT", (c.n(0.12, 1213, 2) > 0.62) * 0.6)


def stain(at):
    """Dust on the concrete: thick where the coal lay, torn off in tongues above."""
    def f(c, rgb):
        P = c.P + at
        x, y = P[..., 0], P[..., 1]
        line = 1.72 - 0.62 * np.clip(x - 5.6, 0, 9) + 0.45 * (n3(P, 0.7, 1221, 3) - 0.5)
        k = 0.75 * (n3(P, (0.10, 0.5, 0.10), 1222, 3)) + 0.25 * c.fine - 0.9 * (y - line)
        low = 0.72 * n3(P, 0.2, 1223, 3) + 0.28 * c.fine - 1.1 * (y - 0.20)                # splashed up from the ground
        on = (k > 0.56) | (low > 0.62)
        rgb = ramp(0.6 * n3(P, 0.3, 1224, 2) + 0.4 * c.fine, ["COAL", "TAR", "SOOT", "CINDER"])
        return rgb, on.astype(float)
    return f


TAGS = dict(heap=heap, lump=lump, blade=blade, handle=handle, stain=lambda c, **_: np.zeros(c.u.shape + (3,)))


def coal(c, tag, **o):
    return TAGS[tag](c, **o)
