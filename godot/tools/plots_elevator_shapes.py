"""The space elevator on the allotments (#831), stage by stage, as simple shapes with a paint recipe each.

Its own frame: 0, 0 = middle of the four footings, +x east, y up, +z south (towards the gate); numbers in data/plots/elevator.json.
Every piece is one node in the game and is named as scripts/elevator_site.gd wants it: "Marking" only before the first stage,
"Junk" always, "StageN_*" from stage N on, plus "Lantern" and the pieces ending in "Lit", which shine.
Each stage changes the OUTLINE: rail posts, mast, pole with wires, taller mast with horns, cab and dish, capsule. Bolts, welds,
rivets and letters are painted.
"""
import numpy as np
import cellar_props_kit as kit
from cellar_props_kit import A, mix, ramp, ss
from cellar_props_shapes import beam, flat_door, planks
from plots_shapes import BLUE, GREEN, GREYP, broken_concrete, rust_run
from plots_shelter_shapes import tarp, TARP
from plots_site_shapes import barrel, corrugated

kit.LETTERS["Ф"] = [[(.45, 1.4), (.45, 0)], [(.45, 1.15), (.1, 1.0), (.1, .6), (.45, .45), (.85, .6), (.85, 1.0), (.45, 1.15)]]

# Rust here is brown: the brick reds of the kit's rust turn bright red under a warm lamp through the coarse colour steps of the screen.
kit.RUSTS = "SOOT GUARD_BOOTS RUST WOOD RUST_BRIGHT"
kit.NOT_USED += ["BUM_SCARF", "GUARD_REVOLVER_GRIP", "GUARD_HOLSTER"]

ALU = ("ALUMINIUM", "SILICATE_DARK")
WHITE = ("WHITEWASH_LIGHT", "WHITEWASH_DARK")
COPPERS = "GUARD_BOOTS BRICK_SOOT COPPER_DARK COPPER"
SKINS = (dict(paint=ALU, amount=0.40), dict(paint=ALU, amount=0.50), dict(paint=ALU, amount=0.40), dict(paint=GREYP, amount=0.66), dict(paint=GREEN, amount=0.62), dict(amount=0.8))


def limed(c, rgb, top, deep=0.5):
    """Lime brushed on the top end, as on railway markers: it is what you see of them in the dark."""
    y = c.P[..., 1] + 0.12 * (c.n(0.07, 801) - 0.5)
    m = ss(top - deep - 0.05, top - deep + 0.03, y) * ss(top + 0.16, top + 0.08, y) * (c.n(0.05, 802, 2) + 0.35 * c.fine < 0.98)
    return mix(rgb, ramp(0.5 + 0.7 * (c.n(0.12, 803) - 0.5) + 0.2 * (c.fine - 0.5), ["WHITEWASH_DARK", "PLASTER", "WHITEWASH_LIGHT"]), m * 0.92)


def birch(c, rgb):
    """Birch bark: white, short black dashes across, black where the branches were, grey-green and split at the foot."""
    if c.face != "skin":
        return rgb
    rgb = ramp(0.55 + 0.7 * (c.n(0.25, 804, 3) - 0.5) + 0.2 * (c.fine - 0.5), ["SILICATE_DARK", "WHITEWASH_DARK", "PLASTER", "WHITEWASH_LIGHT"])
    rgb = mix(rgb, "COAL", ss(0.66, 0.72, c.n((0.09, 0.022, 0.09), 805, 2)) * 0.9)
    rgb = mix(rgb, "TAR", ss(0.74, 0.80, c.n((0.12, 0.16, 0.12), 806, 2)))
    foot = ss(1.5, 0.2, c.P[..., 1] + 0.9 * (c.n(0.2, 807, 3) - 0.5))
    return mix(rgb, ramp(c.fine, ["COAL", "MORTAR_DARK", "MOSS"]), foot * ss(0.35, 0.55, c.n((0.05, 0.3, 0.05), 808, 2)))


def rail(S, a, b, lime=None, dens=0.8, **k):
    """An old rail: the web is a dark band between head and foot; bolt holes at the ends."""
    def f(c, rgb):
        if c.face in ("+x", "-x", "+z", "-z") and c.w > 0.12:
            rgb = mix(rgb, "COAL", ss(0.030, 0.018, np.abs(c.u - c.w / 2)) * 0.55)
            rgb = mix(rgb, "MORTAR_GREY", (np.abs(c.u - c.w / 2) > c.w / 2 - 0.012) * (c.fine > 0.4) * 0.5)
            for v in (0.10, 0.24, c.h - 0.14):
                rgb = mix(rust_run(c, rgb, c.w / 2, v, 0.35, 0.03), "NEAR_BLACK", c.disc(c.w / 2, v, 0.016))
        return limed(c, rgb, *lime) if lime else rgb
    return beam(S, a, b, (0.10, 0.15), "metal", amount=0.85, decal=f, dens=dens, j=0.004, **k)


def pipe(S, a, b, r, skin=None, n=5, bow=0.0, dens=0.62, **k):
    a, b = A(*a), A(*b)
    mid = (a + b) / 2 + S.rng.normal(0, 1, 3) * bow
    path = [a, mid, b] if bow else [a, b]
    S.tube(path, r, n, "metal", caps=False, dens=dens, **{**(skin or {}), **k})


def welds(c, rgb):
    """Burnt blue-black where a bar was welded on, a rough bead, rust starting under it."""
    for v in (0.05, c.h - 0.05):
        rgb = mix(rgb, "SOOT", ss(0.13, 0.02, np.abs(c.v - v) + 0.05 * (c.n(0.05, 811) - 0.5)) * 0.8)
        rgb = mix(rgb, "MORTAR_GREY", (np.abs(c.v - v) < 0.018) * (c.fine > 0.35) * 0.8)
    return rgb


# ================================================================ on the ground: marking, heap, bench, foundation

def ground(S, cfg):
    marking(S, cfg)
    junk(S, cfg)
    foundation(S, cfg)


def marking(S, cfg):
    r = S.rng
    S.piece("Marking")
    pts = []
    for x, z in ((-2.0, -2.0), (2.1, -1.9), (2.0, 1.8), (-1.9, 2.0)):
        t = A(x + r.normal(0, 0.05), r.uniform(1.0, 1.25), z + r.normal(0, 0.05))
        beam(S, (x, -0.05, z), t, (0.035, 0.05), tone="newer", decal=lambda c, rgb, y=t[1]: limed(c, rgb, y, 0.3), nails=())
        pts.append(A(x, 0.62, z))
    for a, b in zip(pts, pts[1:] + pts[:1]):
        S.tube([a, (a + b) / 2 - A(0, 0.10, 0), b], 0.008, 3, "stuff", names="PLASTER WHITEWASH_LIGHT", caps=False, solid=False, dens=0.4)
    g = [[(pts[2][0] + 0.03 + 0.30 * k / 3, 1.05 - 0.10 * i - 0.05 * k, pts[2][2] + 0.02 + 0.04 * np.sin(2 * k + i)) for k in range(4)] for i in range(3)]
    S.grid(g, "cloth", layer="cut", names="OXIDE_RED BUM_SCARF RUST", decal=lambda c, rgb: (rgb, (c.u < c.w - 0.10 * c.n(0.04, 821)).astype(float)))


def junk(S, cfg):
    """What you have carried here so far, and the bench where you hand it in."""
    r = S.rng
    S.piece("Junk")
    hx, hz = cfg["heap"]
    S.frame((hx, 0, hz), (0, 4, 0))
    for i, (y, z, L, dx) in enumerate(((0.07, -0.26, 2.5, 0.0), (0.07, -0.02, 2.7, 0.1), (0.08, 0.22, 2.3, -0.12), (0.20, -0.12, 2.5, 0.05), (0.21, 0.12, 2.2, 0.2))):
        rail(S, (dx - L / 2, y, z + r.normal(0, 0.03)), (dx + L / 2, y + r.normal(0, 0.015), z + r.normal(0, 0.05)), dens=0.6)
    for i in range(5):
        L, z = r.uniform(1.5, 2.6), -0.25 + 0.12 * i
        pipe(S, (-L / 2 + r.normal(0, 0.1), 0.31 + 0.03 * (i % 2), z), (L / 2, 0.33 + 0.05 * r.random(), z + r.normal(0, 0.14)), r.uniform(0.028, 0.05), SKINS[i % 5], n=6)
    S.frame((hx + 0.35, 0.40, hz - 0.05), (-14, 12, 5))        # tin thrown on top, one sheet curling up
    g = [[(-0.75 + 1.5 * k / 5, 0.05 * np.sin(1.1 * k) + 0.24 * (k / 5) ** 3 * (i > 0), -0.36 + 0.72 * i / 2) for k in range(6)][::-1] for i in range(3)]
    S.grid(g, "metal", layer="cut", paint=ALU, amount=0.45, decal=lambda c, rgb: (rgb, (np.minimum(np.minimum(c.u, c.w - c.u), np.minimum(c.v, c.h - c.v)) + 0.10 * (c.n(0.07, 822, 2) - 0.68) > 0).astype(float)))
    S.frame((hx - 0.95, 0, hz + 0.52), (-16, -8, 0))           # a radiator leaning on the rails
    for i in range(7):
        S.box((-0.24 + 0.08 * i, 0.32, 0), (0.055, 0.62, 0.13), "metal", paint=WHITE, amount=0.5, j=0.003, dens=0.7, skip="-y")

    # the bench: somebody's front door on two oil drums, facing the path
    b = cfg["bench"]
    fr = lambda x, y, z, ry=0.0, lean=0.0, k=0.0: S.frame(A(b["at"][0], 0, b["at"][1]) + kit.turn(0, b["ry"], 0) @ A(x, y, z), (lean, b["ry"] + ry, k))
    barrel(S, fr, -0.56, 0.0, 0.27, 0.76, GREEN, 1.0)
    barrel(S, fr, 0.55, -0.02, 0.27, 0.77, BLUE, -1.0)

    def worn(c, rgb):
        rgb = flat_door(c, rgb)
        if c.face != "-x":
            return rgb
        rgb = mix(rgb, "RUST", ss(0.35, 0.7, c.n(0.10, 823, 3)) * ss(0.7, 0.2, np.abs(c.v - c.h * 0.42)) * 0.6)
        d = np.random.default_rng(7)
        return mix(rgb, "COAL", c.strokes([[(a, v), (a + d.normal(0, 0.10), v + d.normal(0, 0.12))] for a, v in zip(d.uniform(0.08, 0.7, 22), d.uniform(0.3, 1.5, 22))], 0.007) * 0.7)
    fr(0, 0.80, 0, 0, 1.0, 90)
    S.box((0, 0, 0), (0.045, 1.80, 0.76), "wood", tone="varnish", paint=("VARNISH_LIGHT", "VARNISH"), peel=0.55, j=0.005, decal=worn)
    # on it: a decimal weight, a bent angle iron, a rag; under it nothing
    fr(-0.45, 0.83, -0.12, 20)
    S.lathe((0, 0, 0), [(0.085, 0), (0.09, 0.02), (0.085, 0.11), (0.03, 0.13), (0.035, 0.17)], 8, "metal", amount=0.8, dens=1.2)
    S.frame()
    beam(S, *[A(b["at"][0], 0, b["at"][1]) + kit.turn(0, b["ry"], 0) @ A(*p) for p in ((-0.15, 0.85, 0.22), (0.35, 0.87, 0.05))], (0.05, 0.05), "metal", amount=0.8)

    # behind it the board: what to put here, and a scrap of the drawing
    def words(c, rgb):
        if c.face != "+z":
            return rgb
        ink = np.maximum(c.text("МЕТАЛЛ", 0.13, 0.07, 0.165, 0.040, 5), c.text("СЮДА", 0.30, 0.40, 0.155, 0.038, 9))
        ink = np.maximum(ink, c.strokes([[(1.16, 0.40), (1.18, 0.64)], [(1.06, 0.54), (1.18, 0.66), (1.29, 0.53)]], 0.045))
        rgb = mix(rgb, "WHITEWASH_LIGHT", ink * (0.55 * c.n(0.09, 831, 3) + 0.35 * c.fine < 0.66) * 0.95)
        rgb = rgb * (1 - 0.35 * ss(0.5, 0.8, c.n((0.05, 2.0, 0.05), 832)))[..., None]
        for v in (0.235, 0.475):
            rgb = mix(rgb, "NEAR_BLACK", ss(0.010, 0.004, np.abs(c.v - v - 0.004 * np.sin(5 * c.u))))
        for u in (0.09, c.w - 0.10):
            for v in (0.10, 0.36, 0.60):
                rgb = mix(rust_run(c, rgb, u, v, 0.12, 0.013), "TAR", c.disc(u, v, 0.011))
        return rgb
    for x, h, k in ((-0.62, 2.0, 1.5), (0.60, 1.93, -1.0)):
        fr(x, 0, -0.50, 0, 2.0, k)
        S.box((0, h / 2 - 0.05, 0), (0.07, h, 0.06), "wood", tone="dark", j=0.006, skip="-y")
    fr(0.0, 1.60, -0.45, 0, 2.0, -2.2)
    S.box((0, 0, 0), (1.52, 0.70, 0.03), "wood", tone="dark", shade=-0.10, j=0.012, dens=1.15, decal=words, dirt=0.4)
    fr(-0.50, 1.10, -0.425, 0, 4.0, 5.0)
    plan = lambda c, rgb: (mix(mix(mix(rgb, "GUARD_OLD_COAT", c.n(0.1, 841, 3) * 0.5), "WHITEWASH_LIGHT", c.strokes([[(0.20, 0.42), (0.17, 0.05), (0.23, 0.05), (0.20, 0.42)], [(0.06, 0.36), (0.36, 0.36)], [(0.08, 0.12), (0.13, 0.12)], [(0.27, 0.2), (0.34, 0.2)]], 0.008) * 0.8), "PLASTER", ss(0.012, 0, np.abs(c.u - c.w / 2)) * 0.5),
                           (np.minimum(np.minimum(c.u, c.w - c.u), np.minimum(c.v, c.h - c.v)) + 0.05 * (c.n(0.05, 842, 2) - 0.62) > 0).astype(float))
    S.grid([[(-0.21 + 0.42 * k / 3, 0.24 - 0.48 * i / 2, 0.02 * np.sin(2 * k + i)) for k in range(4)] for i in range(3)], "stuff", layer="cut", names="BLUEPRINT GUARD_OLD_CAP_TOP BLUEPRINT", dens=2.6, decal=plan)

    # a stable lantern on the bench: it burns until there is electricity
    lx, ly, lz = cfg["lights"]["lantern"]["at"]
    S.frame((lx, ly - 0.16, lz), (0, 30, 2))
    S.lathe((0, 0, 0), [(0.075, 0), (0.08, 0.02), (0.07, 0.075), (0.045, 0.09)], 8, "metal", paint=GREYP, amount=0.6, dens=1.3)
    S.lathe((0, 0.225, 0), [(0.06, 0), (0.05, 0.03), (0.055, 0.045), (0.02, 0.07)], 8, "metal", paint=GREYP, amount=0.6, dens=1.3)
    for s in (-1, 1):
        S.tube([(0.075 * s, 0.03, 0), (0.085 * s, 0.15, 0), (0.05 * s, 0.25, 0)], 0.008, 3, "metal", caps=False)
    S.piece("LanternLit")
    S.lathe((0, 0.085, 0), [(0.04, 0), (0.062, 0.05), (0.058, 0.10), (0.042, 0.145)], 8, "stuff", names="WALLPAPER_LIGHT PAPER WHITEWASH_LIGHT", caps=False, dens=1.4, dirt=0.2)
    S.frame()


def foundation(S, cfg):
    """Rails rammed upright on the four footings and tied together, a slab poured between old boards, stubs for the mast."""
    r = S.rng
    S.piece("Stage1_Foundation")
    tops = []
    for p in cfg["posts"]:
        a, b = A(p["at"][0], -0.05, p["at"][1]), A(*p["top"])
        rail(S, a, b, lime=(b[1], 0.62), dens=0.75)
        tops.append((a, b))
        S.box((p["at"][0], 0.10, p["at"][1]), (0.40, 0.03, 0.40), "metal", rot=(0, r.uniform(0, 40), 0), amount=0.9, dens=0.8, skip="-y")
        out = np.sign(a) * A(1, 0, 1)                          # a strut on the inside: the guys pull the posts outwards and in
        pipe(S, (a[0] - out[0] * 0.95, 0.03, a[2] - out[2] * 0.95), a + (b - a) * 0.62, 0.035, dict(amount=0.8), n=5, dens=0.5)
    at = lambda i, y: tops[i][0] + (tops[i][1] - tops[i][0]) * (y + 0.05) / (tops[i][1][1] + 0.05)
    rail(S, at(0, 2.42) - A(0.35, 0, 0.11), at(1, 2.33) + A(0.25, 0, -0.11), dens=0.6)      # the far pair, and one side
    rail(S, at(1, 2.55) - A(-0.11, 0, 0.3), at(2, 2.40) + A(0.11, 0, 0.35), dens=0.6)
    for i in range(4):                                         # rails in the mud from each post to the slab
        a = tops[i][0] * A(1, 0, 1)
        rail(S, a * 0.93 + A(0, 0.005, 0), a * 0.50 + A(0, 0.02, 0), dens=0.5)

    w, h = cfg["slab"]["w"], cfg["slab"]["h"]
    S.box((0, h / 2 - 0.02, 0), (w - 0.06, h, w - 0.06), "concrete", j=0.02, skip="-y", dens=0.62, decal=broken_concrete)
    for ry in (0, 90, 180, 270):                               # the boards it was poured between are still there
        S.frame((0, 0, 0), (0, ry, 0))
        for i, y in enumerate((0.10, 0.29)):
            q = r.uniform(-0.12, 0.12)
            beam(S, (-w / 2 - 0.05 + q, y, w / 2), (w / 2 + 0.05 + q, y + r.normal(0, 0.012), w / 2 + 0.01), (0.17, 0.032), tone=("newer", "grey", "old")[r.integers(3)], dens=0.6, skip="-z",
                 decal=lambda c, rgb: mix(rgb, ramp(c.fine, ["CONCRETE", "CONCRETE_LIGHT"]), ss(0.55, 0.72, c.n((0.16, 0.05, 0.16), 851, 3)) * 0.8))
        for x in (-w / 2 + 0.3, w / 2 - 0.45):
            beam(S, (x, -0.05, w / 2 + 0.04), (x + 0.02, h + r.uniform(0.02, 0.15), w / 2 + 0.05), (0.05, 0.05), tone="dark", nails=())
    S.frame()
    q = cfg["mast"]["foot"]
    for i, (x, z) in enumerate(((-q, -q), (q, -q), (q, q), (-q, q))):
        y = h + (0.95, 0.72, 1.10, 0.84)[i]
        rail(S, (x * 1.01, h - 0.03, z * 1.01), (x * 0.985, y, z * 0.985), lime=(y, 0.3), dens=0.7)
    derrick(S, cfg)


def derrick(S, cfg):
    """What the rails were rammed in with: a birch on end, a jib swung aside, a lump of iron still hanging from it. It breaks the tree line."""
    q = cfg["derrick"]
    foot, head, tip = A(q["at"][0], -0.05, q["at"][1]), A(q["at"][0] + 0.06, q["h"], q["at"][1] - 0.05), A(*q["tip"])
    S.tube([foot, (foot + head) / 2 + A(0.04, 0, 0.03), head], [0.15, 0.13, 0.105], 7, "bark", dens=0.6, bump=0.006, decal=birch)
    d = kit.unit((tip - head) * A(1, 0, 1))
    heel = A(head[0], q["h"] - 1.05, head[2])
    S.tube([heel - d * 0.75 - A(0, 0.20, 0), heel, tip], [0.10, 0.10, 0.075], 6, "bark", dens=0.6, bump=0.005)
    pipe(S, heel - A(0, 1.5, 0), heel + (tip - heel) * 0.52, 0.05, SKINS[5])
    for a, b in ((head - A(0, 0.1, 0), tip), (head - A(0, 0.1, 0), heel - d * 0.7 - A(0, 0.18, 0)), (heel - d * 0.7 - A(0, 0.2, 0), foot + A(0, 1.2, 0) - d * 0.14)):
        S.tube([a, b], 0.024, 3, "stuff", names="COAL LEAD_GREY MORTAR_GREY", caps=False, solid=False, dens=0.42)
    y = q["load"]
    S.tube([tip, (tip[0], y + 0.8, tip[2])], 0.026, 3, "stuff", names="COAL LEAD_GREY MORTAR_GREY", caps=False, solid=False, dens=0.42)
    S.lathe((tip[0], y, tip[2]), [(0.20, 0), (0.24, 0.05), (0.24, 0.55), (0.12, 0.66), (0.05, 0.82)], 8, "metal", axis=(0.05, 1, 0.03), amount=0.85, dens=0.7)


# ================================================================ the mast

def half(cfg, y):
    """Half the width of the mast at a height."""
    m = cfg["mast"]
    return m["foot"] + (m["head"] - m["foot"]) * (y - m["from"]) / (m["high"] - m["from"])


def lattice(S, cfg, levels, gone=(), wood=()):
    """Bay by bay out of whatever pipe there was: legs, a ring at each level, one or two braces a side; no two bays alike."""
    r = S.rng
    ways = ((-1, -1), (1, -1), (1, 1), (-1, 1))
    corner = lambda i, y: A(ways[i % 4][0] * half(cfg, y), y, ways[i % 4][1] * half(cfg, y)) + A(0.05 * np.sin(y * 0.9 + 1), 0, 0.04 * np.sin(y * 0.7))
    for b, (y0, y1) in enumerate(zip(levels, levels[1:])):
        for i in range(4):
            skin = SKINS[(b * 3 + i * 2 + i // 2) % 6]
            pipe(S, corner(i, y0 - 0.05), corner(i, y1 + 0.12), 0.078 if b % 2 else 0.086, skin, n=6, decal=welds, dens=0.72)
            pipe(S, corner(i, y1), corner(i + 1, y1 + r.normal(0, 0.03)), 0.045, SKINS[r.integers(6)], n=4, dens=0.55)
            if (b, i) in gone:
                continue
            a, c = (i, i + 1) if (b + i) % 2 else (i + 1, i)
            if (b, i) in wood:                                 # a sleeper board wired in where the pipe ran out
                beam(S, corner(a, y0 + 0.05), corner(c, y1 - 0.05), (0.05, 0.16), tone="old", dens=0.6)
            else:
                pipe(S, corner(a, y0 + 0.04), corner(c, y1 - 0.04), 0.044, SKINS[r.integers(6)], n=4, bow=0.05 * (r.random() < 0.3), dens=0.55)
    return corner


def ladder(S, cfg, y0, y1, lost=()):
    r = S.rng
    p = lambda s, y: A(0.28 + s * 0.19, y, half(cfg, y) + 0.12)
    for s in (-1, 1):
        pipe(S, p(s, y0), p(s, y1 + 0.2 * (s > 0)), 0.026, SKINS[3], n=4, dens=0.5)
    n = int((y1 - y0) / 0.42)
    for i in range(n):
        if i not in lost:
            y = y0 + 0.25 + 0.42 * i
            pipe(S, p(-1, y + r.normal(0, 0.01)), p(1, y + r.normal(0, 0.02)), 0.018, SKINS[r.integers(6)], n=3, dens=0.5, solid=False)


def mast(S, cfg):
    tower(S, cfg)
    tether(S, cfg)


def guys(S, cfg, corner, y, r=0.024):
    """Steel rope from the mast to the heads of the rail posts, a thimble and a turnbuckle painted where it is tied."""
    for i, p in enumerate(cfg["posts"]):
        a, b = corner(i, y), A(*p["top"]) - A(0, 0.16, 0)
        S.tube([a, (a + b) / 2 - A(0, 0.16, 0), b], r, 3, "stuff", names="COAL LEAD_GREY MORTAR_GREY", caps=False, solid=False, dens=0.42)
        d = kit.unit(a - b)
        S.tube([b + d * 0.10, b + d * 0.16, b + d * 0.55, b + d * 0.62], [0.02, 0.05, 0.05, 0.02], 5, "metal", amount=0.8, caps=False, dens=0.7)


def tower(S, cfg):
    """Stage 2: aluminium pipe on the rail stubs, guyed to the four posts; the legs end at different heights."""
    r, m = S.rng, cfg["mast"]
    S.piece("Stage2_Tower")
    top = m["first"]
    n = 5
    ys = [m["from"] + (top - m["from"]) * k / n for k in range(n + 1)]
    corner = lattice(S, cfg, ys, gone=((3, 1), (1, 3)), wood=((2, 2),))
    for i, e in enumerate((0.9, 0.25, 0.6, 1.25)):
        pipe(S, corner(i, top), corner(i, top + e), 0.074, SKINS[(i * 2 + 1) % 6], n=6, dens=0.6)
    guys(S, cfg, corner, top - 0.25)
    ladder(S, cfg, m["from"], top, lost=(5, 14, 15))
    # a hoist for what comes next: a beam over the edge with a pulley, a rope and a hook
    beam(S, (-0.30, top + 0.12, -0.7), (-0.42, top + 0.34, 1.80), (0.11, 0.09), tone="dark")
    S.lathe((-0.44, top + 0.16, 1.68), [(0.13, 0), (0.09, 0.025), (0.13, 0.05)], 9, "metal", axis=(1, 0, 0), amount=0.7)
    S.tube([(-0.42, top + 0.16, 1.80), (-0.42, top - 1.6, 1.83), (-0.42, top - 3.4, 1.80)], 0.02, 3, "stuff", names="COAL SOOT WOOL_DARK", caps=False, solid=False, dens=0.4)
    S.tube([(-0.42, top - 3.4, 1.80), (-0.42, top - 3.52, 1.80), (-0.36, top - 3.62, 1.80), (-0.28, top - 3.55, 1.80)], 0.03, 4, "metal", amount=0.8)
    # one splice sleeve per leg, where a second pipe was driven over the first
    for i, k in enumerate((1, 3, 2, 4)):
        S.tube([corner(i, ys[k] - 0.35), corner(i, ys[k] + 0.30)], 0.115, 6, "metal", amount=0.85, dens=0.7)


def tether(S, cfg):
    """Stage 4: the mast to its full height, two horns to hold what will come, the winch, and copper going up until the fog takes it."""
    r, m = S.rng, cfg["mast"]
    S.piece("Stage4_Tether")
    lo, hi = m["first"], m["high"]
    ys = [lo + (hi - lo) * k / 4 for k in range(5)]
    corner = lattice(S, cfg, ys, gone=((2, 0),), wood=((1, 1),))
    guys(S, cfg, corner, hi - 0.3, 0.026)
    ladder(S, cfg, lo + 0.2, hi, lost=(3, 9))
    for s in (-1, 1):                                          # the horns: bent rails, a brace each, chain hanging from one
        rail(S, (s * 0.35, hi + 0.02, 0.0), (s * 1.32, hi + 0.34, 0.02), dens=0.6)
        rail(S, (s * 1.27, hi + 0.22, 0.02), (s * (1.36 + 0.05 * s), hi + 2.05 + 0.18 * s, 0.03), dens=0.6)
        pipe(S, (s * 0.52, hi - 0.9, 0), (s * 1.28, hi + 0.30, 0.0), 0.05, SKINS[3 + (s > 0)], dens=0.6)
    for z in (-0.5, 0.5):
        beam(S, (-0.75, hi + 0.06, z), (0.78, hi + 0.08, z * 1.1), (0.12, 0.14), tone="dark", dens=0.6)
    S.tube([(-1.31, hi + 1.8, 0.05), (-1.10, hi + 1.0, 0.08), (-1.24, hi + 0.35, 0.05)], 0.028, 4, "metal", amount=0.8, solid=False, dens=0.6)

    def strands(c, rgb):
        rgb = ramp(0.5 + 0.35 * np.sin((c.v * 9 + c.u * 22) * 2) + 0.5 * (c.n(0.4, 861) - 0.5), COPPERS.split())
        return mix(rgb, ramp(c.fine, ["MOSS_LIGHT", "TILE_GREEN_GREY"]), ss(0.66, 0.78, c.n((0.05, 0.5, 0.05), 862, 3)) * 0.7)
    q = cfg["tether"]
    ends = np.linspace(0.62, q["thins"], 6)                    # in lengths: one long strip would not fit the picture
    for a, b in zip(ends, ends[1:]):
        S.tube([(0, a, 0), (0, b, 0)], q["r"], 5, "stuff", names=COPPERS, caps=False, dens=0.7, dirt=0, decal=strands)

    def fog(c, rgb):                                           # fewer and fewer pixels of it, then none
        k = (c.P[..., 1] - q["thins"]) / (q["to"] - q["thins"])
        return strands(c, rgb), (kit._hash(np.floor(c.u / 0.035), np.floor(c.v / 0.07), c.u * 0, 5) > ss(0.05, 1.0, k)).astype(float)
    n = 4
    for a in (A(1, 0, 0), A(0, 0, 1)):
        for i in range(n):
            row = lambda t: [A(0, q["thins"] + (q["to"] - q["thins"]) * t, 0) + a * k * q["r"] * (1 + 1.6 * t) for k in (-1, 1)]
            S.grid([row((i + 1) / n), row(i / n)], "stuff", layer="cut", names=COPPERS, dens=0.7, dirt=0, decal=fog)

    # the winch: a tractor's engine block, a drum of copper, a chain guard bent out of tin
    wx, wz = cfg["winch"]
    S.frame((wx, 0, wz), (0, -9, 0))
    for z in (-0.26, 0.26):
        beam(S, (-0.85, 0.07, z), (0.85, 0.07, z), (0.14, 0.13), tone="dark", nails=())
    S.box((0.52, 0.45, 0), (0.55, 0.60, 0.42), "metal", paint=BLUE, amount=0.6, j=0.02,
          decal=lambda c, rgb: mix(mix(rgb, "NEAR_BLACK", ((c.v * 14) % 1 < 0.35) * (c.v < c.h * 0.55) * (np.abs(c.u - c.w / 2) < c.w * 0.36) * 0.8), "TAR", ss(0.55, 0.75, c.n((0.05, 0.4, 0.05), 871, 2)) * 0.7))
    S.tube([(0.62, 0.72, -0.1), (0.62, 0.98, -0.1), (0.68, 1.20, -0.14)], 0.045, 6, "metal", amount=0.9)
    S.lathe((-0.70, 0.48, 0), [(0.36, 0), (0.36, 0.035), (0.20, 0.04), (0.245, 0.12), (0.25, 0.60), (0.20, 0.70), (0.36, 0.705), (0.355, 0.74)], 12, "stuff", names=COPPERS, axis=(1, 0, 0), dirt=0.5,
            decal=lambda c, rgb: mix(rgb if c.face != "skin" else rgb * (0.72 + 0.4 * (np.sin(c.v * 150) > 0))[..., None], "RUST", ((c.v < 0.22) | (c.v > c.h - 0.22) if c.face == "skin" else c.v < 99) * 1.0), capmat=("metal", dict(amount=0.8)))
    for s in (-0.76, 0.10):
        S.box((s, 0.30, 0), (0.05, 0.46, 0.34), "metal", amount=0.85, taper=A(1, 0.4), skip="-y")
    S.frame()
    S.tube([(wx - 0.35, 0.70, wz - 0.1), (0.05, 0.62, 0.10)], 0.028, 4, "stuff", names=COPPERS, caps=False, solid=False, dirt=0)
    S.lathe((0.0, 0.62, -0.03), [(0.16, 0), (0.11, 0.03), (0.16, 0.06)], 9, "metal", axis=(0, 0, 1), amount=0.7)


# ================================================================ power, control, capsule

def top(S, cfg):
    power(S, cfg)
    control(S, cfg)
    launch(S, cfg)


def power(S, cfg):
    """Stage 3: a tarred pole with a transformer on its back, three wires in from beyond the wood, one thick cable to the mast."""
    p = cfg["pole"]
    x, z, h = p["at"][0], p["at"][1], p["h"]
    S.piece("Stage3_Power")
    head = A(x + 0.12, h, z - 0.05)
    at = lambda y: A(x, 0, z) + (head - A(x, 0, z)) * y / h
    S.tube([at(-0.05), at(h * 0.5), head], [0.17, 0.145, 0.115], 8, "wood", tone="dark", shade=-0.05, dens=0.55, bump=0.005, decal=lambda c, rgb: limed(c, rgb, 1.5, 0.5) if c.face == "skin" else rgb)
    d = kit.unit(A(*p["wires"]) - head)
    side = kit.unit(A(-d[2], 0, d[0]))
    ends = []
    for k, y, L in ((0, h - 0.22, 1.05), (1, h - 0.95, 0.72)):
        beam(S, at(y) - side * L - A(0, 0.05, 0), at(y) + side * L + A(0, 0.03, 0), (0.12, 0.10), tone="dark", dens=0.7)
        for s in ((-0.93, 0.93) if k == 0 else (0.64,)):
            e = at(y) + side * s + A(0, 0.05, 0)
            S.lathe(e, [(0.022, 0), (0.022, 0.07), (0.07, 0.08), (0.05, 0.13), (0.07, 0.15), (0.045, 0.24)], 7, "stuff", names="WHITEWASH_DARK PLASTER GUARD_BATON_WHITE_GRIP WHITEWASH_LIGHT", dens=0.9, dirt=0.5)
            ends.append(e + A(0, 0.18, 0))
    far = A(*p["wires"])
    for i, e in enumerate(ends):
        b = far + side * (0.9 * (i - 1)) + A(0, 0.3 * i, 0)
        path = [e + (b - e) * t - A(0, 4 * p["sag"] * t * (1 - t), 0) for t in np.linspace(0, 1, 7)]
        S.tube(path, 0.036, 3, "stuff", names="COAL CABLE_BLACK SOOT", caps=False, solid=False, dens=0.25)
    # the transformer: an oil tank with fins on a shelf of rails
    s2 = A(-0.93, 0, 0.37)                                     # towards the gate's left, so the outline shows from there
    y = h - 2.75
    c = at(y) + s2 * 0.52
    for k in (-0.2, 0.2):
        rail(S, at(y - 0.05) + A(0, 0, k) - s2 * 0.2, at(y - 0.05) + A(0, 0, k) + s2 * 1.0, dens=0.6)
    pipe(S, at(y - 0.95), at(y - 0.08) + s2 * 0.85, 0.05, SKINS[5])

    def tank(q, rgb):
        if q.face in ("+z", "-z", "+x", "-x"):
            rgb = rgb * (1 - 0.55 * ((q.u * 9) % 1 < 0.42) * (q.v > 0.12) * (q.v < q.h - 0.14))[..., None]
            for u in (0.15, 0.5, 0.8):
                rgb = mix(rgb, "TAR", ss(0.035, 0.01, np.abs(q.u - u * q.w + 0.02 * (q.n(0.05, 881) - 0.5))) * (q.v > 0.08) * (q.v < q.h * (0.4 + 0.5 * u)) * 0.8)
        if q.face == "+z":
            rgb = mix(rgb, "WHITEWASH_LIGHT", q.text("380", 0.16, 0.45, 0.13, 0.03, 4) * (q.n(0.04, 882) > 0.36) * 0.9)
        return rgb
    S.box(c + A(0, 0.55, 0), (0.80, 1.02, 0.66), "metal", rot=(0, 8, 1.5), paint=("LOCO_GREEN", "OIL_GREEN_DARK"), amount=0.50, j=0.015, decal=tank)
    S.lathe(c + A(-0.36, 1.18, 0.0), [(0.14, 0), (0.14, 0.72)], 8, "metal", axis=(1, 0, 0), paint=("LOCO_GREEN", "OIL_GREEN_DARK"), amount=0.6, dens=0.8)
    for i in range(3):
        S.lathe(c + A(-0.25 + 0.25 * i, 1.04, 0.24), [(0.05, 0), (0.07, 0.05), (0.045, 0.09), (0.065, 0.13), (0.03, 0.27)], 6, "stuff", names="BRICK_SOOT RUST WOOD", dens=0.8)
    # one thick cable to the mast, hung badly, and down its leg
    hx = half(cfg, 9.7)
    a, b = c + A(0, 1.32, 0.24), A(hx + 0.08, 9.7, 0.3)
    path = [a + (b - a) * t - A(0, 4 * 0.55 * t * (1 - t), 0) for t in np.linspace(0, 1, 7)] + [A(half(cfg, yy) + 0.10, yy, 0.28 + 0.06 * np.sin(yy)) for yy in (8.6, 6.5, 4.4, 2.4, 0.5)]
    S.tube(path, 0.055, 5, "stuff", names="COAL CABLE_BLACK SOOT", solid=False, dens=0.4)
    # the lamp on a bent arm; its glass is a piece of its own
    lx, ly, lz = cfg["lights"]["work"]["at"]
    e = at(ly + 0.1)
    S.tube([e, e + (A(lx, ly + 0.42, lz) - e) * 0.6 + A(0, 0.15, 0), (lx, ly + 0.36, lz)], 0.028, 5, "metal", amount=0.7, dens=0.7)
    S.lathe((lx, ly + 0.06, lz), [(0.24, 0), (0.21, 0.05), (0.07, 0.18), (0.05, 0.28)], 10, "metal", axis=(0.12, 1, -0.05), paint=GREEN, amount=0.5, bump=0.006, caps=False, dens=0.9)
    S.piece("Stage3_LampLit")
    S.lathe((lx, ly - 0.02, lz), [(0.02, 0), (0.075, 0.05), (0.07, 0.12), (0.03, 0.17)], 7, "stuff", names="PAPER WHITEWASH_LIGHT", dens=1.0, dirt=0)
    S.piece("Stage3_Power")
    # fuse box on the pole, an empty cable drum by the fence
    S.box(at(1.35) + A(-0.17, 0, 0.06), (0.16, 0.52, 0.40), "metal", rot=(2, 0, 3), paint=GREYP, amount=0.5, j=0.006, decal=lambda q, rgb: mix(rgb, "OXIDE_RED", q.strokes([[(0.22, 0.10), (0.15, 0.24), (0.24, 0.24), (0.17, 0.40)]], 0.026) * 0.85) if q.face == "-x" else rgb)
    dx, dz = cfg["drum"]
    S.frame((dx, 0.61, dz), (4, 62, 0))

    def spool(q, rgb):
        if q.face == "skin":
            return rgb
        rr = np.hypot(q.u - q.w / 2, q.v - q.h / 2)
        rgb = mix(rgb, "NEAR_BLACK", (((q.u * 7 + 0.03 * np.sin(q.v * 9)) % 1) < 0.07) * 0.9)
        rgb = mix(rgb, "NEAR_BLACK", (rr < 0.06) * 1.0)
        rgb = mix(rgb, "COAL", (np.abs(rr - 0.40) < 0.012) * 0.8)
        return mix(rgb, "WHITEWASH_LIGHT", q.text("КАБЕЛЬ", 0.24, 0.34, 0.10, 0.024, 3) * (q.n(0.04, 883) > 0.38) * 0.8)
    for z0 in (-0.36, 0.28):
        S.lathe((0, 0, z0), [(0.62, 0), (0.62, 0.07)], 14, "wood", axis=(0, 0, 1), tone="grey", dens=0.9, decal=spool)
    S.lathe((0, 0, -0.29), [(0.30, 0), (0.30, 0.57)], 10, "stuff", axis=(0, 0, 1), names="COAL CABLE_BLACK SOOT", caps=False, dens=0.6, decal=lambda q, rgb: rgb * (0.65 + 0.5 * (np.sin(q.v * 110) > 0))[..., None])
    S.frame()


def control(S, cfg):
    """Stage 5: a crane driver's cab hung on the mast with a light in it, and a dish riveted from tin petals, one lost."""
    k = cfg["cab"]
    c, (w, h, d) = A(*k["at"]), k["size"]
    S.piece("Stage5_Control")
    S.frame(c, (1.5, 3, -2.0))

    def panel(q, rgb):
        if q.face in ("+y", "-y"):
            return rgb
        for u in (0.02, q.w * 0.48, q.w - 0.03):
            rgb = mix(rgb, "COAL", (np.abs(q.u - u) < 0.012) * 0.8)
            for v in np.arange(0.08, q.h, 0.16):
                rgb = mix(rgb, "TAR", q.disc(u + 0.03, v, 0.013))
        for u in (0.2, 0.6, 0.85):
            rgb = rust_run(q, rgb, u * q.w, 0.05 + 0.4 * u, 0.8, 0.05)
        return mix(rgb, "MORTAR_GREY", q.rect(q.w * 0.55, q.h * 0.66, q.w * 0.86, q.h * 0.92, 0.02) * 0.55)
    skin = dict(paint=("CONCRETE_LIGHT", "TILE_GREEN_GREY"), amount=0.45, dens=0.62, decal=panel, j=0.012)
    S.box((0, 0, 0), (w, h, d), "metal", **skin)
    S.box((0, h / 2 + 0.12, 0.03), (w + 0.34, 0.09, d + 0.36), "metal", rot=(3, 0, 5), amount=0.8, dens=0.5, j=0.02)
    S.tube([(-0.6, h / 2, -0.4), (-0.6, h / 2 + 0.75, -0.42), (-0.52, h / 2 + 0.95, -0.42)], 0.075, 7, "metal", amount=0.85, dens=0.6)
    S.lathe((-0.50, h / 2 + 1.0, -0.42), [(0.15, 0), (0.02, 0.1)], 7, "metal", amount=0.8, dens=0.6)
    # frames round the windows, stood off the wall; the panes shine
    wins = (("z", 0.0, 1.35, 0.78), ("x", 0.05, 1.05, 0.74))
    for way, off, ww, hh in wins:
        P = (lambda a, y, o: (a + off, y + 0.25, d / 2 + o)) if way == "z" else (lambda a, y, o: (-w / 2 - o, y + 0.25, a + off))
        for a0, y0, a1, y1 in ((-ww / 2, hh / 2, ww / 2, hh / 2), (-ww / 2, -hh / 2, ww / 2, -hh / 2), (-ww / 2, -hh / 2, -ww / 2, hh / 2), (ww / 2, -hh / 2, ww / 2, hh / 2), (0.12, -hh / 2, 0.10, hh / 2)):
            beam(S, P(a0, y0, 0.04), P(a1, y1, 0.04), (0.07, 0.07), "metal", paint=GREYP, amount=0.6, dens=0.6)
    S.piece("Stage5_WindowLit")

    def pane(q, rgb):
        rgb = mix(rgb, "WALLPAPER_DARK", ss(0.18, 0.0, q.edge + 0.15 * (q.n(0.1, 891) - 0.5)) * 0.8)
        rgb = mix(rgb, "WOOD_DARK", q.rect(q.w * 0.16, q.h * 0.42, q.w * 0.34, q.h, 0.01) + q.rect(q.w * 0.60, q.h * 0.70, q.w * 0.95, q.h, 0.01))   # shelves and a box standing against the light
        return mix(rgb, "WOOD_DARK", ss(0.5, 0.8, q.n(0.16, 892, 3)) * 0.6)
    for way, off, ww, hh in wins:
        P = (lambda a, y: (a + off, y + 0.25, d / 2 + 0.018)) if way == "z" else (lambda a, y: (-w / 2 - 0.018, y + 0.25, a + off))
        S.quad(P(-ww / 2, hh / 2), P(ww / 2, hh / 2), P(ww / 2, -hh / 2), P(-ww / 2, -hh / 2), "stuff", names="WALLPAPER_LIGHT WALLPAPER PAPER", dens=0.8, dirt=0, damp=0, decal=pane)
    S.piece("Stage5_Control")
    S.frame()
    m = half(cfg, c[1])
    for z in (-0.65, 0.65):                                    # brackets under it, back to the mast
        rail(S, c + A(-w / 2 + 0.1, -h / 2 - 0.10, z), A(m, c[1] - h / 2 - 0.04, z), dens=0.55)
        pipe(S, c + A(-w / 2 + 0.35, -h / 2 - 0.14, z), (-half(cfg, c[1] - 2.6), c[1] - 2.7, z * 0.9), 0.05, SKINS[5])
    S.tube([c + A(0.7, -h / 2, 0.5), A(-half(cfg, 6.0) - 0.06, 6.0, 0.55), A(-half(cfg, 3.0) - 0.06, 3.0, 0.6), A(-half(cfg, 0.6) - 0.05, 0.5, 0.6)], 0.05, 5, "stuff", names="COAL CABLE_BLACK SOOT", solid=False, dens=0.4)

    # the dish
    q = cfg["dish"]
    o, R = A(*q["at"]), q["r"]
    f = kit.unit(A(*q["looks"]))
    u = kit.unit(np.cross(A(0, 1, 0), f))
    v = np.cross(f, u)
    n = 12
    r = S.rng
    for i in range(n):
        if i == q["lost"]:
            continue
        a0, a1 = 2 * np.pi * i / n, 2 * np.pi * (i + 0.97) / n
        bend = r.normal(0, 0.05)
        pt = lambda a, s: o + (u * np.cos(a) + v * np.sin(a)) * R * s + f * (0.42 * R * s * s + bend * s ** 3)
        S.grid([[pt(a, s) for a in (a0, (a0 + a1) / 2, a1)] for s in (1.0, 0.6, 0.12)], "metal", layer="cut", dens=0.62, solid=False, dirt=0.6,
               **SKINS[(0, 1, 0, 3, 2, 0, 1, 0, 2, 1, 0, 0)[i]], decal=lambda c2, rgb: mix(mix(rgb, "TAR", ((c2.u < 0.03) | (np.abs(c2.v - 0.06) < 0.014)) * 0.6), "RUST", ss(0.6, 0.8, c2.n(0.2, 893, 3)) * 0.6))
    tip = o + f * R * 1.02
    for i in (1, 5, 9):
        a = 2 * np.pi * i / n
        pipe(S, o + (u * np.cos(a) + v * np.sin(a)) * R * 0.86 + f * 0.31 * R, tip, 0.024, SKINS[3], n=4, solid=False)
    S.lathe(tip - f * 0.12, [(0.09, 0), (0.09, 0.22)], 7, "metal", axis=f, amount=0.7)
    S.lathe(o - f * 0.42, [(0.16, 0), (0.18, 0.44)], 8, "metal", axis=f, paint=GREYP, amount=0.6)
    b = o - f * 0.3
    rail(S, (-0.3, b[1] - 0.25, 0.0), b, dens=0.6)
    pipe(S, (half(cfg, b[1] - 1.5), b[1] - 1.6, 0), b - A(0.15, 0.05, 0), 0.05, SKINS[4])


def launch(S, cfg):
    """Stage 6: a cistern stood on end between the horns, a funnel for a nose, fins sawn out of doors, a red lamp on the top."""
    k = cfg["capsule"]
    y, R, H = k["y"], k["r"], k["h"]
    S.piece("Stage6_Launch")
    S.frame((0, y, 0), (1.2, 0, -1.5))

    def hull(c, rgb):
        if c.face != "skin":
            return mix(rgb, "SOOT", ss(1.0, 0.2, np.hypot(c.u - c.w / 2, c.v - c.h / 2)) * 0.8)
        v = c.h - c.v                                          # height along the skin
        for q in (0.95, 1.95, 2.95):                           # seams with rivets
            rgb = mix(rgb, "COAL", ss(0.022, 0.012, np.abs(c.v - q - 0.01 * np.sin(c.u * 3))) * 0.8)
            rgb = mix(rgb, "TAR", (np.abs(c.v - q - 0.055) < 0.018) * ((c.u * 8) % 1 < 0.26))
        band = ss(0.21, 0.19, np.abs(c.v - 2.55 + 0.03 * (c.n(0.1, 901) - 0.5)))
        rgb = mix(rgb, ramp(c.fine, ["RUST", "RUST_BRIGHT", "GUARD_BOOTS"]), band * 0.9)
        for i in range(12):
            rgb = rust_run(c, rgb, c.r.uniform(0, c.w), c.r.choice([0.97, 1.97, 2.75]), c.r.uniform(0.3, 1.0), c.r.uniform(0.03, 0.08))
        rgb = mix(rgb, "TAR", c.text("КОСМОЛИФТ", c.w * k["words"], 1.15, 0.24, 0.055, 12) * (0.55 * c.n(0.10, 902, 3) + 0.35 * c.fine < 0.68) * 0.9)
        u = c.w * k["hatch"]
        rgb = mix(rgb, "MORTAR_DARK", c.rect(u - 0.38, 1.98, u + 0.38, 3.0, 0.01) * 0.55)
        rgb = mix(rgb, "COAL", c.ring(u, 2.32, 0.19, 0.06) + c.disc(u, 2.32, 0.14) + c.disc(u + 0.28, 2.6, 0.04))
        return mix(rgb, "SOOT", ss(0.9, 0.0, v + 0.5 * (c.n(0.2, 903) - 0.5)) * 0.8)
    S.lathe((0, 0, 0), [(R * 0.55, 0), (R * 0.93, 0.16), (R, 0.45), (R, H * 0.55), (R * 0.99, H * 0.72), (R * 0.80, H * 0.86), (R * 0.42, H * 0.95), (R * 0.34, H), (0.09, H + 0.16)], 13, "metal", paint=ALU, amount=0.44, bump=0.03, dens=0.62, decal=hull)
    for i, (a, L) in enumerate(((35, 1.55), (155, 1.35), (268, 1.6))):
        t = np.radians(a)
        o, s = A(np.cos(t), 0, np.sin(t)), A(-np.sin(t), 0, np.cos(t))
        g = lambda w: [o * (R * 0.97) + A(0, L, 0) + s * w, o * (R + 0.62) + A(0, 0.15 - 0.1 * i, 0) + s * w, o * (R + 0.60) + A(0, -0.62, 0) + s * w, o * (R * 0.9) + A(0, 0.10, 0) + s * w]
        a1, b1 = g(0.03), g(-0.03)
        o2 = dict(paint=(GREEN, WHITE, BLUE)[i], amount=0.55, dens=0.6)
        S.quad(a1[0], a1[1], a1[2], a1[3], "metal", **o2)
        S.quad(b1[1], b1[0], b1[3], b1[2], "metal", **o2)
        S.quad(a1[1], a1[0], b1[0], b1[1], "metal", **o2)
        S.quad(a1[2], a1[1], b1[1], b1[2], "metal", **o2)
    for s in (-1, 1):                                          # clamped between the horns with sleepers and chain
        beam(S, (s * R * 0.9, 0.95, -0.28), (s * (R + 0.30), 0.98, -0.25), (0.16, 0.18), tone="dark")
        beam(S, (s * R * 0.9, 0.92, 0.24), (s * (R + 0.32), 0.95, 0.25), (0.16, 0.18), tone="dark")
    S.tube([(-R - 0.08, 1.3, 0.2), (-0.7, 1.22, 0.92), (0.0, 1.18, R + 0.07), (0.7, 1.24, 0.92), (R + 0.08, 1.32, 0.2)], 0.03, 4, "metal", amount=0.8, solid=False)
    lx, ly = 0.42, H * 0.90
    pipe(S, (lx, ly - 0.2, 0), (lx + 0.06, H + 0.55, 0.0), 0.035, SKINS[3])
    S.lathe((lx + 0.06, H + 0.52, 0), [(0.12, 0), (0.13, 0.05)], 8, "metal", amount=0.7)
    S.lathe((lx + 0.06, H + 0.86, 0), [(0.13, 0), (0.03, 0.06)], 8, "metal", amount=0.7)
    S.piece("Stage6_LampLit")
    S.lathe((lx + 0.06, H + 0.57, 0), [(0.10, 0), (0.15, 0.10), (0.15, 0.20), (0.10, 0.30)], 8, "stuff", names="BUM_SCARF BRICK_LIGHT BUM_SCARF", dens=1.0, dirt=0, caps=False)
    S.frame()


SETS = dict(elev_ground=ground, elev_mast=mast, elev_top=top)
