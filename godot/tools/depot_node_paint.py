"""Paint for the old heat node (#1103): the damp concrete of its cellar and the cover slab over it, each painted as ONE surface by
place, plus the marks one careful man left. Used by depot_node_shapes.py and depot_node_rooms.py. Palette names only."""
import numpy as np
import cellar_props_kit as kit
from cellar_props_kit import mix, ramp, ss

GREY = "TAR CONCRETE_DARK SILICATE_DARK CONCRETE CONCRETE_LIGHT".split()


def hair(c, own, n, box, step=0.16, wander=0.10):
    """Cracks: broken lines that wander over the face. box = u0, v0, u1, v1 where they start."""
    r = np.random.default_rng(own)
    out = []
    for _ in range(n):
        p = np.array([r.uniform(box[0], box[2]), r.uniform(box[1], box[3])])
        d = r.uniform(0, 2 * np.pi)
        ln = [tuple(p)]
        for _ in range(int(r.integers(4, 9))):
            d += r.normal(0, 0.5)
            p = p + step * np.array([np.cos(d), np.sin(d)]) + r.normal(0, wander * step, 2)
            ln.append(tuple(p))
        out.append(ln)
    return out


def cell(c, what="wall", size=(4.0, 2.2, 4.3), swept=(1.6, 0.8, 1.5), **_):
    """Walls, floor and ceiling of the cellar. swept = x, z, radius of the dry place round the bed."""
    P = c.P
    x, y, z = P[..., 0], P[..., 1], P[..., 2]
    W, H, D = size
    big, mid = c.n(0.9, 11, 3), c.n(0.22, 12, 3)
    t = 0.50 + 0.55 * (big - 0.5) + 0.32 * (mid - 0.5) + 0.16 * (c.fine - 0.5)
    rgb = ramp(t, GREY)
    if what == "wall":
        lift = 0.55 + 0.02 * np.sin(x * 3 + z * 2)                 # the boards it was cast in
        k = (y + 0.012 * (c.n(0.3, 13) - 0.5)) / lift
        rgb = rgb * (1 - 0.34 * ((k % 1.0) < 0.030) * (c.n(0.10, 14) > 0.36))[..., None]
        plank = np.floor(k)
        rgb = rgb * (0.93 + 0.14 * kit._hash(plank, plank * 0, plank * 0, 7))[..., None]
        dry = ss(2.3, 0.9, np.hypot(x - 3.0, z - 0.5))             # behind the bed it is kept dry
        wet = 0.42 + 0.75 * c.n(0.75, 15, 2) - 0.55 * dry          # how high the black water has stood, place by place
        black = (y + 0.16 * (c.n(0.07, 16, 3) - 0.5) < wet).astype(float)
        rgb = mix(rgb, ramp(0.35 + 0.8 * (c.n(0.14, 17, 2) - 0.5) + 0.3 * (c.fine - 0.5), ["COAL", "TAR", "CINDER"]), black * 0.72)
        for up, wide, k2 in ((0.03, 0.026, 0.62), (0.19, 0.016, 0.42)):   # white salt left where it dried, in two tides
            e = np.abs(y + 0.16 * (c.n(0.07, 16, 3) - 0.5) - wet - up)
            rgb = mix(rgb, ramp(c.fine, ["SILICATE_LIGHT", "WHITEWASH_LIGHT"]), (e < wide * (0.4 + c.n(0.10, 18))) * (c.n(0.05, 19, 2) > 0.42) * k2)
        run = c.n((0.07, 6.0, 0.07), 20)                           # water coming down from the ceiling joint
        rgb = mix(rgb, "TAR", ss(0.62, 0.74, run) * ss(0.6, 2.1, y) * (c.fine > 0.2) * 0.6)
        rgb = mix(rgb, "RUST", ss(0.72, 0.80, c.n((0.05, 5.0, 0.05), 21)) * ss(0.9, 2.2, y) * 0.55)
        fallen = ss(0.735, 0.75, c.n(0.30, 22, 3))                 # skin gone: gravel and one rusty bar
        rgb = mix(rgb, ramp(c.n(0.035, 23), ["TAR", "DIRT", "SILICATE_DARK", "CONCRETE"]), fallen * 0.9)
    elif what == "floor":
        clean = ss(swept[2] + 0.35, swept[2] - 0.25, np.hypot((x - swept[0] - 1.0) * 0.72, z - swept[1]) + 0.5 * (mid - 0.5))
        rgb = mix(rgb, ramp(c.fine, ["MUD", "TAR", "SOOT"]), (0.30 + 0.75 * (big - 0.35)) * (1 - clean))
        pool = ((c.n(0.55, 31, 2) > 0.58) & (clean < 0.4)).astype(float)
        rgb = mix(rgb, "COAL", pool * 0.55)
        rim = np.exp(-((c.n(0.55, 31, 2) - 0.572) / 0.010) ** 2) * (clean < 0.4)
        rgb = mix(rgb, "WHITEWASH_DARK", rim * (c.fine > 0.35) * 0.55)
        walked = ss(0.42, 0.10, np.abs(z - 3.5 + 0.55 * np.clip(x - 0.6, 0, 2)) + 0.3 * (mid - 0.5)) * (x < 2.8)
        rgb = mix(rgb, "DIRT", walked * 0.45)
        broom = np.sin((x * 0.8 + z * 0.6) * 55 + 6 * mid) > 0.80  # strokes of the broom
        rgb = mix(rgb, "MORTAR_GREY", broom * clean * (c.fine > 0.45) * 0.35)
        rgb = mix(rgb, "TAR", c.strokes(hair(c, 41, 5, (0.4, 0.4, c.w - 0.4, c.h - 0.4), 0.22), 0.012) * 0.8)
    else:
        rgb = rgb * 0.86
        rgb = rgb * (1 - 0.30 * (((x + 0.01 * mid) % 0.42) < 0.014) * (c.n(0.1, 32) > 0.4))[..., None]
        soot = ss(1.15, 0.15, np.hypot(x - 1.75, z - 0.55) + 0.5 * (mid - 0.5))            # over the lamp and the pot
        rgb = mix(rgb, ramp(c.fine, ["COAL", "SOOT"]), soot * 0.85)
        damp = ss(0.52, 0.66, c.n(0.5, 33, 3)) * (x > 1.2)
        rgb = mix(rgb, "TAR", damp * 0.5)
        rgb = mix(rgb, "WHITEWASH_LIGHT", np.exp(-((c.n(0.5, 33, 3) - 0.53) / 0.012) ** 2) * (x > 1.2) * (c.fine > 0.3) * 0.6)
        rgb = mix(rgb, "RUST", c.strokes(hair(c, 43, 3, (1.0, 0.5, c.w, c.h), 0.25, 0.03), 0.022) * (c.n(0.05, 34) > 0.35) * 0.8)
    return rgb


def cover(c, size=(2.1, 4.6), lid=(1.1, 3.1), gap=(), **_):
    """The slab over the cellar seen from outside: three old cast lengths, moss from the edges, black where water lies. gap = the
    crack the steam comes from, as points x, z."""
    x, z = c.P[..., 0], c.P[..., 2]
    big, mid = c.n(0.8, 51, 3), c.n(0.18, 52, 3)
    rgb = ramp(0.52 + 0.6 * (big - 0.5) + 0.42 * (mid - 0.5) + 0.22 * (c.fine - 0.5), GREY)
    if c.face != "+y":
        return mix(rgb, ramp(c.fine, ["GRASS_DARK", "MOSS"]), (c.n(0.08, 53, 2) > 0.45) * 0.8)
    joint = np.minimum(np.abs(z - 1.42 - 0.03 * np.sin(x * 4)), np.abs(z - 3.86 - 0.02 * np.sin(x * 5 + 1)))
    rgb = rgb * (1 - 0.40 * ss(0.62, 0.72, c.n(0.42, 54, 2))[..., None])                           # where the rain stays
    rgb = mix(rgb, "WHITEWASH_DARK", np.exp(-((c.n(0.42, 54, 2) - 0.60) / 0.010) ** 2) * (c.fine > 0.4) * 0.5)
    gravel = c.n(0.030, 55, 1)
    rgb = mix(rgb, ramp(gravel, ["TAR", "DIRT", "CONCRETE_LIGHT"]), ((c.n(0.33, 56, 3) > 0.62) & (c.fine > 0.15)) * 0.7)
    e = np.minimum(np.minimum(size[0] - x, np.minimum(z, size[1] - z)), joint * 1.6)               # the building's side stays bare
    moss = ss(0.30, 0.02, e + 0.55 * (c.n(0.11, 57, 3) - 0.42))
    rgb = mix(rgb, ramp(0.5 * c.fine + 0.5 * c.n(0.05, 58), ["GRASS_DARK", "MOSS", "MOSS", "MOSS_LIGHT"]), (moss > 0.45) * 0.92)
    rgb = mix(rgb, "COAL", (joint < 0.016 + 0.014 * c.n(0.05, 59)) * 0.9)
    lines = hair(c, 61, 6, (0.2, 0.3, size[0] - 0.2, size[1] - 0.3), 0.20)
    rgb = mix(rgb, "COAL", c.strokes(lines, 0.016) * 0.85)
    rgb = mix(rgb, "COAL", c.strokes([list(gap)], 0.075) * (c.n(0.03, 60) > 0.20))
    d = np.hypot(x - lid[0], z - lid[1])
    rgb = mix(rgb, ramp(c.fine, ["RUST", "OXIDE_RED", "GUARD_BOOTS"]), ss(0.58, 0.34, d + 0.25 * (mid - 0.5)) * 0.75)
    return rgb


def lid(c, rgb):
    """Cast iron lid: raised blocks worn flat, rust, a line of dirt round the rim."""
    u, v = c.P[..., 0] * 0.8 + c.P[..., 2] * 0.6, c.P[..., 2] * 0.8 - c.P[..., 0] * 0.6
    block = ((u % 0.09) < 0.052) & ((v % 0.09) < 0.052)
    rgb = rgb * np.where(block, 1.12, 0.62)[..., None]
    return mix(rgb, "MOSS", ss(0.60, 0.72, c.n(0.09, 62, 2)) * ~block * 0.8)


def tally(c, rgb, u, v, rows, own=5, h=0.13, step=0.042):
    """Days or kilos in fives, in chalk: four strokes and one across."""
    r = np.random.default_rng(own)
    lines = []
    for i, n in enumerate(rows):
        x = u
        for k in range(n):
            y = v + i * h * 1.5
            if k % 5 == 4:
                lines.append([(x - 4.4 * step, y + h * 0.85), (x - 0.3 * step, y + h * 0.15)])
                x += step * 0.9
            else:
                q = r.normal(0, 0.005, 3)
                lines.append([(x + q[0], y + q[1]), (x + q[2] + 0.004, y + h + q[1])])
                x += step
    m = c.strokes(lines, 0.013)
    return mix(rgb, "WHITEWASH_LIGHT", m * (0.6 * c.n(0.02, 63) + 0.4 * c.fine > 0.32) * 0.9)


def litter(c, rgb):
    """Dust, dead leaves and plaster crumbs lying on the floor: the picture's holes are the floor."""
    leaf = c.n((0.050, 0.05, 0.030), 71, 1, True)
    crumb = c.n(0.026, 72, 1, True)
    dirt = c.n(0.30, 73, 3, True)
    far = np.hypot(c.u / c.w - 0.5, c.v / c.h - 0.5) * 2
    here = dirt + 0.30 * (1 - far) > 0.62
    rgb = ramp(0.5 + 0.9 * (dirt - 0.5) + 0.4 * (c.fine - 0.5), ["TAR", "MUD", "DIRT", "MORTAR_GREY"])
    is_leaf = leaf > 0.70
    rgb = np.where(is_leaf[..., None], ramp(c.n(0.09, 74, 1, True), ["WOOD_DARK", "WOOD", "VARNISH", "DIRT"]), rgb)
    is_crumb = crumb > 0.80
    rgb = np.where(is_crumb[..., None], ramp(c.fine, ["PLASTER", "WHITEWASH_LIGHT"]), rgb)
    keep = (here & (c.fine > 0.32)) | (is_leaf & (far < 1.05)) | (is_crumb & (far < 0.9))
    return rgb, keep.astype(float)


kit.MATS.update(node_cell=cell, node_cover=cover)


# ================================================================ the outside, round 2: what breaks the plain box up

BRICKS = "BRICK_SOOT GUARD_SKIN_DRIED_SHADE GUARD_SKIN_DRIED_SHADE GUARD_SKIN_DRIED GUARD_SKIN_DRIED".split()     # the browns the photo walls come out in


def masonry(c, top=3.8, **_):
    """The walls' own bond on a small brick thing (the vent head): courses and joints by place, so they run round its corners; soot under
    the slab, white salt and moss low down where the snow lay."""
    P, N = c.P, c.N
    along = np.where(np.abs(N[..., 0]) > 0.5, P[..., 2], P[..., 0])
    y = P[..., 1]
    row = np.floor(y / 0.082)
    a = along / 0.26 + 0.5 * (row % 2) + 0.05 * np.sin(row * 2.3)
    joint = ((y / 0.082) % 1 < 0.17) | ((a % 1) < 0.055)
    own = kit._hash(np.floor(a), row, np.floor(a) * 0 + np.round(np.abs(N[..., 0])), 11)
    rgb = ramp(0.62 + 0.55 * (own - 0.5) + 0.35 * (c.n(0.05, 201, 2) - 0.5) + 0.2 * (c.fine - 0.5), BRICKS)
    rgb = mix(rgb, "BRICK_RED", (own > 0.86) * 0.35)
    rgb = mix(rgb, ramp(c.n(0.03, 202), ["TAR", "MORTAR_DARK", "MORTAR_GREY"]), joint * 0.92)
    gone = ss(0.66, 0.70, c.n(0.16, 203, 3))                       # faces the frost took off
    rgb = mix(rgb, ramp(c.fine, ["BRICK_SOOT", "BRICK_DARK", "VARNISH"]), gone * ~joint * 0.8)
    rgb = mix(rgb, ramp(c.fine, ["COAL", "SOOT"]), ss(top - 0.35, top, y + 0.25 * (c.n(0.12, 204, 3) - 0.5)) * 0.75)
    run = c.n((0.05, 5.0, 0.05), 205)
    rgb = mix(rgb, "TAR", ss(0.60, 0.72, run) * 0.5)
    foot = ss(3.32, 3.04, y + 0.25 * (c.n(0.10, 206, 3) - 0.5))
    return mix(rgb, ramp(c.fine, ["GRASS_DARK", "MOSS", "WHITEWASH_DARK"]), foot * (c.n(0.06, 207) > 0.4) * 0.7)


def roof(c, tar=True, size=(7.5, 5.9), **_):
    """The roof slab. Above: strips of tar paper by place, laps, one big patch, puddles, moss at the edge. Below and on the edges: concrete,
    under the edge black from the rain, and tar paper hanging over it torn to different lengths."""
    P, N = c.P, c.N
    x, z, y = P[..., 0], P[..., 2] + 0.5, P[..., 1]                 # + 0.5: depot_node_shell.py, OFF
    big, mid = c.n(0.8, 211, 3), c.n(0.15, 212, 3)
    grey = ramp(0.46 + 0.5 * (big - 0.5) + 0.35 * (mid - 0.5) + 0.2 * (c.fine - 0.5), GREY)
    if c.face == "+y":
        rgb = ramp(0.45 + 0.6 * (big - 0.5) + 0.3 * (mid - 0.5) + 0.25 * (c.fine - 0.5), ["COAL", "TAR", "FELT_GREY", "CINDER"])
        lap = (z + 0.02 * np.sin(x * 2.1)) / 0.96
        rgb = rgb * (1 - 0.45 * ((lap % 1) < 0.030))[..., None]
        patch = c.rect(1.4, 0.7, 3.1, 1.9, 0.05) if c.w > 5 else 0 * x
        rgb = mix(rgb, "COAL", patch * 0.5)
        rgb = mix(rgb, "MORTAR_DARK", ss(0.60, 0.68, c.n(0.6, 213, 2)) * 0.45)
        e = np.minimum(np.minimum(x, size[0] - x), np.minimum(z, size[1] - z))
        return mix(rgb, ramp(c.fine, ["GRASS_DARK", "MOSS", "MOSS_LIGHT"]), (ss(0.45, 0.0, e + 0.7 * (c.n(0.13, 214, 3) - 0.45)) > 0.4) * 0.85)
    if c.face == "-y":
        stain = c.n(0.55, 215, 3)
        rgb = mix(grey, "TAR", ss(0.50, 0.62, stain) * 0.55)
        rgb = mix(rgb, "WHITEWASH_LIGHT", np.exp(-((stain - 0.505) / 0.012) ** 2) * (c.fine > 0.35) * 0.5)
        fallen = ss(0.66, 0.68, c.n(0.45, 216, 3))                 # the plaster lying on the floor below came from here
        rgb = mix(rgb, ramp(c.n(0.03, 217), ["TAR", "DIRT", "SILICATE_DARK"]), fallen * 0.85)
        bars = ((x % 0.24) < 0.022) & (fallen > 0.5)
        return mix(rgb, "RUST", bars * 0.9)
    down = c.n((0.09, 9.0, 0.09), 218, 2)                          # the edge: torn paper over concrete
    rgb = mix(grey, "TAR", 0.35 + 0.5 * ss(0.4, 0.7, c.n((0.05, 5, 0.05), 219)))
    rgb = mix(rgb, "RUST", ss(0.74, 0.80, c.n((0.06, 5, 0.06), 220)) * 0.6)
    return mix(rgb, ramp(c.fine, ["COAL", "TAR", "FELT_GREY"]), ((c.v < c.h * (0.35 + 1.2 * (down - 0.2))) & (down > 0.22)) * 1.0)


def slats(c, rgb):
    """Louvre steel: grey paint nearly all gone, rust thick on the upper edge."""
    return mix(rgb, "RUST", ss(0.045, 0.0, c.v + 0.05 * (c.n(0.05, 221) - 0.5)) * 0.7)


kit.MATS.update(node_brick=masonry, node_roof=roof)
