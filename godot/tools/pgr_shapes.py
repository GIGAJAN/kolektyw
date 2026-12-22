"""What stands in the farm sample (#854) as simple shapes with a paint recipe each: the cowshed round its wall, the roof, the things in the yard.
World metres: +x along the wall, +y up, +z out of the wall. Numbers: data/pgr/sample.json. Triangles go to the outline; nails, grain, drips are painted.
Nothing is straight: every board, sheet and bar is a little off, by the seed.
"""
import numpy as np
import cellar_props_kit as kit
from cellar_props_kit import A, PAL, mix, n3, ramp, ss, turn

LIFT = {"shed": 1.10, "gate": 1.12, "roof": 1.10, "yard": 1.10}
GREEN, OXIDE = ("PAINT_GREEN_FADED", "LAMPERIA_GREEN"), ("OXIDE_RED", "BRICK_SOOT")
kit.WOODS.update(old="COAL SOOT MORTAR_DARK DIRT CONCRETE_DARK WHITEWASH_DARK", newer="ROBINIA_BARK WOOD_DARK WOOD DIRT WOOL_DARK STRAW",
                 rot="NEAR_BLACK COAL SOOT WOOD_DARK MORTAR_DARK DIRT")


# ================================================================ paint

def reveal(c, course=0.10, **_):
    """The inside of an opening: whitewashed once, brick courses showing, rubbed and dirty."""
    v = np.mod(c.P[..., 1] if abs(c.N[0, 0, 1]) < 0.5 else c.v, course) / course
    t = 0.50 + 0.5 * (c.n(0.22, 11) - 0.5) + 0.07 * c.photo("hall_plaster", 1.6) + 0.12 * (c.fine - 0.5)
    rgb = ramp(t, "SOOT CINDER CONCRETE_DARK SILICATE_DARK WHITEWASH_DARK PLASTER".split())
    rgb = mix(rgb, "MORTAR_DARK", (v < 0.13) * ss(0.35, 0.6, c.n(0.2, 12)) * 0.8)
    chip = ss(0.05, 0.0, c.edge + 0.07 * (c.n(0.06, 13) - 0.4))
    return mix(rgb, "MORTAR_GREY", chip * 0.4)


def lime(c, line=1.35, **_):
    """The inside of the cowshed: lime wash over a tarred foot, cobwebs of soot in the corners, muck splashed up."""
    y = c.P[..., 1]
    t = 0.56 + 0.55 * (c.n(0.7, 21, 3) - 0.5) + 0.07 * c.photo("hall_plaster", 2.6) + 0.12 * (c.fine - 0.5)
    rgb = ramp(t, "SOOT CINDER CONCRETE_DARK SILICATE_DARK WHITEWASH_DARK PLASTER".split())
    if abs(c.N[0, 0, 1]) < 0.5:
        rgb = mix(rgb, "TAR", (y < line + 0.06 * (c.n(0.3, 22) - 0.5)) * ss(0.75, 0.55, c.n(0.12, 23)) * 0.8)
        rgb = mix(rgb, ramp(c.fine, ["MUD", "WOOD_DARK"]), ss(0.9, 0.2, y + 0.9 * (c.n(0.10, 24) - 0.5)) * 0.8)
        rgb = mix(rgb, "TAR", ss(0.55, 0.8, c.n((0.07, 3.0, 0.07), 25)) * 0.5)
    else:
        rgb = mix(rgb, ramp(c.n(0.12, 26), ["COAL", "MUD", "WOOD_DARK"]), 0.85 * ss(0.25, 0.5, c.n(0.5, 27)))
        rgb = mix(rgb, ramp(c.fine, ["WOOL_DARK", "STRAW"]), (c.n((0.16, 1, 0.03), 28, 1) > 0.72) * 0.7)
    return rgb


def pane(c, broken=False, **_):
    """Window glass nobody washed since the farm closed; broken: only the teeth in the putty are left."""
    t = 0.40 + 0.6 * (c.n(0.12, 31, 3, True) - 0.5) + 0.3 * (c.fine - 0.5) + 0.45 * ss(0.05, 0.0, c.edge)
    rgb = ramp(t, "COAL FLOOR_DARK GLASS_DIRTY LEAD_GREY MORTAR_GREY".split())
    a = np.ones(c.u.shape)
    r = np.random.default_rng(c.seed)
    if broken:
        k, pts = 11, []
        for i in range(k):
            an = 2 * np.pi * (i + r.uniform(-0.3, 0.3)) / k
            q = r.uniform(0.62, 1.15) if i % 2 else r.uniform(0.30, 0.75)
            pts.append((c.w * (0.5 + 0.62 * q * np.cos(an)), c.h * (0.5 + 0.62 * q * np.sin(an))))
        a = 1 - c.poly(pts)
        rim = a * (kit.blur(a, 3) < 0.8)
        rgb = mix(rgb, "SILICATE_DARK", rim * 0.7)
    else:
        u, v = c.w * r.uniform(0.2, 0.8), c.h * r.uniform(0.2, 0.8)
        star = [[(u, v), (u + np.cos(x) * 0.5, v + np.sin(x) * 0.5)] for x in r.uniform(0, 6.28, 4)]
        rgb = mix(rgb, "MORTAR_GREY", c.strokes(star, 0.004) * 0.6)
    return rgb, a


def sheet(c, tint=0.0, broken=0, eave=True, **_):
    """One wave-cement roof sheet: grey, black in the troughs, moss and lichen creeping up from the laps, nails with rust runs."""
    wave = c.o["wave"]
    crest = 0.5 + 0.5 * np.cos(2 * np.pi * (c.P[..., 0] - c.o["x0"]) / wave)
    down = c.v / c.h                                                        # 0 = top end, 1 = eave end
    t = 0.40 + tint + 0.24 * crest + 0.45 * (c.n(0.5, 41, 3) - 0.5) + 0.14 * (c.fine - 0.5)
    rgb = ramp(t, "COAL CINDER ETERNIT_DARK ETERNIT_DARK ETERNIT ETERNIT_LIGHT".split())
    wash = c.n((0.05, 2.0, 2.0), 42)
    rgb = mix(rgb, "FELT_BLACK", ss(0.55, 0.85, wash) * 0.45)
    moss = 0.55 * c.n(0.17, 43, 3) + 0.35 * c.n(0.75, 44) + 0.20 * (1 - crest) + 0.16 * ss(0.65, 1.0, down) + 0.14 * ss(0.14, 0.0, down)
    m = (moss + 0.16 * (c.fine - 0.5) > 0.69)
    rgb = mix(rgb, ramp(c.n(0.05, 45, 2) + 0.3 * (c.fine - 0.5), "GRASS_DARK GRASS_DULL MOSS MOSS".split()), m * 0.9)
    rgb = mix(rgb, "LICHEN", ((c.n(0.06, 46, 2) > 0.76) & ~m) * 0.7)
    for f in (0.13, 0.86):
        for k in range(1, 6, 2):
            u = c.w * (k + 0.5) / 6
            d = np.hypot(c.u - u, c.v - f * c.h)
            rgb = mix(rgb, "RUST", ss(0.03, 0.0, np.abs(c.u - u)) * (c.v > f * c.h) * ss(f * c.h + 0.35, f * c.h, c.v) * 0.7)
            rgb = mix(rgb, "COAL", (d < 0.02) * 0.9)
    a = np.ones(c.u.shape)
    e = 0.05 * (c.n(0.07, 47, 3) - 0.35)
    if eave:
        a = ((c.h - c.v) > e * 0.9).astype(float)
    if broken:                                                               # a corner snapped off along a crooked line
        s = c.u if broken > 0 else c.w - c.u
        a = a * ((c.h - c.v) + 0.75 * s > 0.66 + 0.30 * (c.n(0.16, 48, 3) - 0.5))
        rgb = mix(rgb, "ETERNIT_LIGHT", a * (kit.blur(a, 3) < 0.85) * 0.8)
    crack = c.strokes([[(c.w * (0.55 + 0.05 * np.sin(i * 2.1 + c.seed)), c.h * i / 9) for i in range(3, 10)]], 0.008)
    if c.seed % 3 == 0:
        rgb = mix(rgb, "COAL", crack * 0.9)
    return rgb, a


def foil(c, **_):
    """Silage plastic: black, greyed by the sun on the folds, torn into tatters."""
    fold = c.n((0.10, 0.05, 0.22), 51, 3)
    t = 0.32 + 0.75 * (fold - 0.5) + 0.15 * (c.fine - 0.5) + 0.35 * (c.P[..., 1] - 0.05)
    rgb = ramp(t, "NEAR_BLACK COAL FELT_BLACK TAR CINDER LEAD_GREY".split())
    rgb = mix(rgb, "FENCE_GREY", (np.abs(fold - 0.60) < 0.012) * 0.55)
    rgb = mix(rgb, ramp(c.fine, ["MUD", "WOOD_DARK"]), ss(0.56, 0.72, c.n(0.3, 52, 3)) * 0.8)
    edge = np.minimum(np.minimum(c.u, c.w - c.u), np.minimum(c.v, c.h - c.v))
    a = (edge + 0.55 * (c.n(0.22, 53, 3) - 0.52) > 0.02) & ~((c.n(0.13, 54, 3) > 0.80) & (c.n(0.5, 55) > 0.45))
    return rgb, a.astype(float)


def tread(c, **_):
    """A tractor tyre: slanted lugs, grey cracked rubber, mud in the grooves."""
    a = np.abs(c.u / c.w - 0.5) * 2                                             # 0 = outside of the ring .. 1 = inside
    ph = np.mod(c.v / 0.155 + a * 1.5, 1.0)
    side = c.n(0.12, 61)
    t = 0.40 + 0.5 * (side - 0.5) + 0.2 * (c.fine - 0.5)
    rgb = ramp(t, "NEAR_BLACK COAL FELT_BLACK TAR FELT_GREY".split())
    lug = (ph < 0.45) & (a < 0.62)
    rgb = mix(rgb, "FELT_GREY", lug * 0.55)
    rgb = mix(rgb, "MUD", ((ph >= 0.45) & (a < 0.62)) * 0.75)
    rgb = mix(rgb, "NEAR_BLACK", ((ph > 0.92) & (a < 0.62)) * 0.8)
    return mix(rgb, "GRASS_DULL", ss(0.6, 0.75, c.n(0.10, 62, 3)) * ss(0.2, 0.9, c.N[..., 1]) * 0.7)


def tin(c, **_):
    """Dull dented aluminium of a milk churn, dirt in every dent."""
    t = 0.50 + 0.5 * (c.n(0.10, 71, 3) - 0.5) + 0.16 * (c.fine - 0.5) + 0.05 * c.photo("rusty_metal_sheet", 0.7)
    rgb = ramp(t, "CINDER LEAD_GREY FENCE_GREY SILICATE ALUMINIUM".split())
    scr = c.strokes([[(x, y), (x + 0.10, y + d)] for x, y, d in np.random.default_rng(5).uniform((0, 0, -0.03), (c.w, c.h, 0.03), (14, 3))], 0.004)
    rgb = mix(rgb, "ALUMINIUM", scr * 0.6)
    rgb = mix(rgb, "COAL", ((np.abs(c.P[..., 1] - 0.205) < 0.007) | (np.abs(c.P[..., 1] - 0.56) < 0.006)) * 0.6)
    return mix(rgb, "MUD", ss(0.30, 0.0, c.P[..., 1] - 0.15 + 0.25 * (c.n(0.05, 72) - 0.5)) * 0.85)


def heap(c, **_):
    """Old straw and muck in a pile."""
    s1, s2 = c.n((0.09, 0.05, 0.014), 81, 2), c.n((0.014, 0.05, 0.10), 82, 2)
    t = 0.30 + 0.5 * (np.maximum(s1, s2) - 0.45) + 0.4 * (c.n(0.3, 83) - 0.5) + 0.15 * (c.fine - 0.5)
    rgb = ramp(t, "COAL MUD WOOD_DARK DIRT WOOL_DARK STRAW".split())
    edge = np.minimum(np.minimum(c.u, c.w - c.u), np.minimum(c.v, c.h - c.v))
    return rgb, (edge + 0.25 * (np.maximum(s1, s2) - 0.62) > 0.0).astype(float)


def porcelain(c, **_):
    return mix(ramp(0.6 + 0.5 * (c.n(0.04, 91, 2, True) - 0.5) + 0.2 * (c.fine - 0.5), "CINDER WHITEWASH_DARK PLASTER WHITEWASH_LIGHT".split()), "SOOT", ss(0.4, 0.9, c.N[..., 1]) * 0.6)


def _see_through(paint):
    """The kit takes see-through parts from `decal`; these recipes give both at once."""
    def mat(c, **o):
        q = paint(c, **o)
        c.mask = q[1]
        return q[0]
    return mat


kit.MATS.update(reveal=reveal, lime=lime, tread=tread, tin=tin, porcelain=porcelain, pane=_see_through(pane), sheet=_see_through(sheet),
                foil=_see_through(foil), heap=_see_through(heap))
CUT = dict(layer="cut", decal=lambda c, rgb: (rgb, c.mask))


def age(rgb, c, eave=2.7):
    """Rain and rot on standing wood: grey runs, green and black at the foot, muck splashed up."""
    y = c.P[..., 1]
    rgb = rgb * (1 - 0.40 * ss(0.52, 0.80, c.n((0.06, 4.0, 0.06), 101)))[..., None]
    rot = ss(0.95, 0.20, y - 0.6 * (c.n(0.2, 102) - 0.5))
    rgb = mix(rgb, "COAL", rot * 0.45)
    rgb = mix(rgb, ramp(c.fine, ["GRASS_DARK", "MOSS"]), rot * ss(0.5, 0.7, c.n(0.10, 103, 3)) * 0.5)
    muck = ss(0.75, 0.2, y) + 0.7 * (c.n(0.05, 104, 2) - 0.5) > 0.62
    return mix(rgb, ramp(c.fine, ["MUD", "WOOD_DARK"]), muck * 0.85)


def aged(more=None):
    return lambda c, rgb: age(more(c, rgb) if more else rgb, c)


# ================================================================ the wall itself: flat pieces round the openings, on the wall's own picture

def holes(cfg):
    w, g = cfg["wall"], cfg["wall"]["gate"]
    return [(o["x"] - o["w"] / 2, o["x"] + o["w"] / 2, o["y"], o["y"] + o["h"]) for o in w["windows"]] + [(g["x0"], g["x1"], 0.0, g["h"])]


def wall_mesh(cfg):
    """{("wall", "solid"): corners, ("ends", "solid"): corners}. The picture: left half on top, right half below."""
    w, H = cfg["wall"], holes(cfg)
    out = {("wall", "solid"): [], ("ends", "solid"): []}

    def quad(key, tl, tr, br, bl, uvs):
        n = kit.unit(np.cross(A(*bl) - A(*tl), A(*tr) - A(*tl)))
        v = [(A(*q), n, t) for q, t in zip((tl, tr, br, bl), uvs)]
        for i, j, k in ((0, 1, 2), (0, 2, 3)):
            out[key] += [v[i], v[j], v[k]]                                  # clockwise seen from outside

    def uv(x, y):
        return lambda right: ((x - (0.0 if right else w["x0"])) / 6.4, (0.5 if right else 0.0) + (1 - y / w["h"]) * 0.5)

    def flat(x0, x1, y0, y1, z):
        if x1 - x0 < 1e-6 or y1 - y0 < 1e-6:
            return
        R = (x0 + x1) / 2 > 0
        quad(("wall", "solid"), (x0, y1, z), (x1, y1, z), (x1, y0, z), (x0, y0, z), [uv(x0, y1)(R), uv(x1, y1)(R), uv(x1, y0)(R), uv(x0, y0)(R)])
    xs = sorted({w["x0"], 0.0, w["x1"]} | {h[0] for h in H} | {h[1] for h in H})
    p, po = w["plinth"], w["plinthOut"]
    for a, b in zip(xs, xs[1:]):
        hit = [h for h in H if h[0] < (a + b) / 2 < h[1]]
        y = p
        for h in sorted(hit, key=lambda q: q[2]):
            if h[2] > 0:
                flat(a, b, y, h[2], 0.0)
            y = h[3]
        flat(a, b, y, w["h"], 0.0)
        if not any(h[2] == 0 for h in hit):                                  # the plinth stands out a hand's width, with a sloped top
            flat(a, b, 0.0, p - 0.03, po)
            R = (a + b) / 2 > 0
            quad(("wall", "solid"), (a, p, 0), (b, p, 0), (b, p - 0.03, po), (a, p - 0.03, po), [uv(a, p)(R), uv(b, p)(R), uv(b, p - 0.03)(R), uv(a, p - 0.03)(R)])
    for o in w["windows"]:
        if o["kind"] == "brick":
            flat(o["x"] - o["w"] / 2, o["x"] + o["w"] / 2, o["y"], o["y"] + o["h"], -0.055)
    d = w["depth"]
    for i, (x, za, zb) in enumerate(((w["x0"], -d, 0.0), (w["x1"], 0.0, -d))):
        u = d / 6.4
        quad(("ends", "solid"), (x, w["h"], za), (x, w["h"], zb), (x, 0, zb), (x, 0, za), [(0, i * 0.5), (u, i * 0.5), (u, i * 0.5 + 0.5), (0, i * 0.5 + 0.5)])
    return out


def wall_boxes(cfg):
    """The wall as boxes for the kit: what stands close to it gets its dark corners."""
    w, H = cfg["wall"], holes(cfg)
    xs, out = sorted({w["x0"], w["x1"]} | {h[0] for h in H} | {h[1] for h in H}), []
    for a, b in zip(xs, xs[1:]):
        hit = [h for h in H if h[0] < (a + b) / 2 < h[1]]
        for y0, y1 in ([(0.0, w["h"])] if not hit else [(0.0, hit[0][2]), (hit[0][3], w["h"])]):
            if y1 > y0:
                out.append((A((a + b) / 2, (y0 + y1) / 2, -0.19), np.eye(3), A(b - a, y1 - y0, 0.38) / 2))
    return out


# ================================================================ what sits in and on the wall

def opening(S, x0, x1, y0, y1, deep, sill=True):
    """The four inner faces of a hole in the wall."""
    S.quad((x0, y1, 0), (x0, y1, -deep), (x0, y0, -deep), (x0, y0, 0), "reveal", hard="l")
    S.quad((x1, y1, -deep), (x1, y1, 0), (x1, y0, 0), (x1, y0, -deep), "reveal", hard="r")
    S.quad((x0, y1, 0), (x1, y1, 0), (x1, y1, -deep), (x0, y1, -deep), "concrete", hard="t", gain=0.8)
    if sill:
        S.quad((x0, y0, -deep), (x1, y0, -deep), (x1, y0 - 0.015, 0.035), (x0, y0 - 0.015, 0.035), "concrete", hard="b")


def window(S, o):
    r = S.rng
    x0, x1, y0, y1 = o["x"] - o["w"] / 2, o["x"] + o["w"] / 2, o["y"], o["y"] + o["h"]
    if o["kind"] == "brick":
        opening(S, x0, x1, y0, y1, 0.055)
        return
    opening(S, x0, x1, y0, y1, 0.24)
    S.quad((x0 - 0.1, y1 + 0.1, -0.42), (x1 + 0.1, y1 + 0.1, -0.42), (x1 + 0.1, y0 - 0.1, -0.42), (x0 - 0.1, y0 - 0.1, -0.42), "lime", line=0, dens=0.25, gain=0.30)
    z, b, wood = -0.17, 0.055, dict(tone="old", paint=GREEN, peel=0.62)
    S.box(((x0 + x1) / 2, y0 + b / 2, z), (x1 - x0, b, 0.06), "wood", j=0.004, skip="-x+x-y-z", **wood)
    S.box(((x0 + x1) / 2, y1 - b / 2, z), (x1 - x0, b, 0.06), "wood", j=0.004, skip="-x+x+y-z", **wood)
    n = 3
    for i in range(n + 1):
        x = x0 + b / 2 + (x1 - x0 - b) * i / n
        S.box((x, (y0 + y1) / 2, z + 0.002), (b if i in (0, n) else 0.036, y1 - y0 - 2 * b, 0.055), "wood", rot=(0, 0, r.normal(0, 0.7)), skip="-y+y-z", **wood)
    ym = (y0 + y1) / 2 + r.normal(0, 0.008)
    S.box(((x0 + x1) / 2, ym, z - 0.004), (x1 - x0 - 2 * b, 0.034, 0.045), "wood", rot=(0, 0, r.normal(0, 0.8)), skip="-x+x-z", **wood)
    for i in range(6):
        a, q = x0 + b + (x1 - x0 - 2 * b) * (i % n) / n, y0 + b + (y1 - y0 - 2 * b) * (i // n) / 2
        w, h = (x1 - x0 - 2 * b) / n, (y1 - y0 - 2 * b) / 2
        bad = i in o["broken"]
        S.quad((a, q + h, z - 0.01), (a + w, q + h, z - 0.01), (a + w, q, z - 0.01), (a, q, z - 0.01), "pane", broken=bad, dirt=0.3, dust=0, damp=0, dens=1.0, **CUT)
    if o["kind"] == "ply":                                                    # half shut with a tin sheet, a board nailed across
        S.box((x0 + 0.33, (y0 + y1) / 2 - 0.02, 0.018), (0.72, 0.74, 0.008), "metal", rot=(0, 0, 4.0), j=0.012, skip="-z", paint=("LEAD_GREY", "CINDER"), amount=0.62, backs="+x-x+y-y")
        S.box(((x0 + x1) / 2 - 0.02, y0 + 0.21, 0.040), (1.42, 0.125, 0.024), "wood", rot=(0, 0, -7.0), j=0.006, skip="-z", tone="newer",
              nails=[(x0 - 0.10, y0 + 0.30, 0.05), (x0 - 0.06, y0 + 0.26, 0.05), (x1 + 0.08, y0 + 0.13, 0.05), (x1 + 0.03, y0 + 0.12, 0.05)])


def shed(S, cfg):
    """Windows, timber under the roof, boarded gables."""
    w, r = cfg["wall"], S.rng
    S.piece("shed")
    for o in w["windows"]:
        window(S, o)
    # ---- timber under the roof
    t = np.tan(np.radians(cfg["roof"]["slope"]))
    under = lambda z: cfg["roof"]["eave"] + (cfg["roof"]["over"] - z) * t - 0.075
    S.box((0, w["h"] - 0.02, -0.16), (12.7, 0.14, 0.16), "wood", tone="rot", skip="-y-z-x+x", dens=0.5)
    x = w["x0"] + 0.18
    while x < w["x1"] - 0.05:
        z0 = cfg["roof"]["over"] - 0.10 - abs(r.normal(0, 0.03))
        L = 2.1
        S.box((x + r.normal(0, 0.03), under(z0 - L / 2 * np.cos(np.arctan(t))) - 0.02, z0 - L / 2 * np.cos(np.arctan(t))), (0.065, 0.12, L), "wood", rot=(cfg["roof"]["slope"], r.normal(0, 0.8), 0), j=0.006,
              tone="old", skip="-z", dens=0.55)
        x += 1.13 + r.normal(0, 0.03)
    for z in (0.18, -0.55, -1.30):
        S.box((0, under(z) + 0.052, z), (12.6, 0.035, 0.07), "wood", rot=(cfg["roof"]["slope"], 0, 0), tone="old", skip="-x+x", dens=0.4)
    gz = -w["depth"]
    for i, x in enumerate((w["x0"] + 0.02, w["x1"] - 0.02)):                                                       # boarded gables above the brick
        a, b = (x, w["h"], 0.0), (x, w["h"], gz)
        c1, c0 = (x, under(gz) + 0.05, gz), (x, under(0) + 0.05, 0.0)
        S.quad(*((c1, c0, a, b) if i == 0 else (c0, c1, b, a)), "boards", tones=("old", "old", "rot"), rails=(0.2,), dens=0.6)
    S.quad((w["x1"], under(gz) + 0.05, gz), (w["x0"], under(gz) + 0.05, gz), (w["x0"], 0, gz), (w["x1"], 0, gz), "boards", tones=("rot",), dens=0.16, rails=())


def gate(S, cfg):
    """The sliding leaf on its rusty rail, half open, what it lets you see of the inside, and the old wire along the eaves."""
    w, g, r = cfg["wall"], cfg["wall"]["gate"], S.rng
    S.piece("gate")
    # ---- the inside, as much of it as the half-open gate shows
    fl, x0, x1, dz, top = cfg["apron"]["h"], 0.7, 5.3, -4.3, 2.95
    opening(S, g["x0"], g["x1"], 0.0, g["h"], w["thick"], sill=False)
    S.quad((x0, fl, dz), (x1, fl, dz), (x1, fl, 0.05), (x0, fl, 0.05), "lime", dens=0.46, damp=0)
    S.quad((x0, top, dz), (x1, top, dz), (x1, 0, dz), (x0, 0, dz), "lime", dens=0.36)
    S.quad((x0, top, -0.38), (x0, top, dz), (x0, 0, dz), (x0, 0, -0.38), "lime", dens=0.34)
    S.quad((x1, top, dz), (x1, top, -0.38), (x1, 0, -0.38), (x1, 0, dz), "lime", dens=0.34)
    S.quad((x0, top, -0.38), (x1, top, -0.38), (x1, top, dz), (x0, top, dz), "boards", tones=("rot",), dens=0.22, gain=0.7, rails=())
    for z in (-1.7, -3.1):
        S.box(((x0 + x1) / 2, top - 0.10, z), (x1 - x0, 0.2, 0.16), "wood", rot=(0, r.normal(0, 1), 0), tone="rot", skip="-x+x+y", dens=0.5)
    S.box((3.95, fl + 0.20, -2.5), (0.42, 0.40, 3.2), "concrete", skip="-y-z", dens=0.45, j=0.02)                       # feeding ledge
    for i, z in enumerate((-1.35, -2.35, -3.35)):                                                                   # bent tubes between the stalls
        lean = r.normal(0, 0.05) + (0.35 if i == 1 else 0)
        S.tube([(3.7, fl, z), (3.68 - lean * 0.6, fl + 0.85, z + lean), (3.45 - lean, fl + 1.12, z + lean), (2.4 - lean, fl + 1.05 - lean * 0.6, z + lean), (2.32, fl, z)], 0.026, 5, "metal", caps=False, dens=0.5)
    S.grid([[(2.05 + 0.32 * i, fl + 0.015 + 0.36 * np.exp(-(((i - 2.4) / 1.5) ** 2 + ((k - 2) / 1.3) ** 2)) + (r.uniform(0, 0.05) if 0 < i < 6 and 0 < k < 4 else -0.01), -0.75 - 0.33 * (4 - k)) for i in range(7)] for k in range(5)],
           "heap", dens=0.8, damp=0, **CUT)
    # ---- the rail and its brackets
    ry, (r0, r1) = g["railY"], g["rail"]
    S.box(((r0 + r1) / 2, ry, 0.115), (r1 - r0, 0.075, 0.012), "metal", rot=(0, 0, 0.35), skip="-x+x-y")
    S.box(((r0 + r1) / 2, ry - 0.036, 0.128), (r1 - r0, 0.012, 0.036), "metal", rot=(0, 0, 0.35), skip="-x+x")
    for x in (r0 + 0.12, 2.6, 3.8, 5.0, r1 - 0.12):
        S.box((x, ry + 0.012, 0.055), (0.06, 0.05, 0.11), "metal", j=0.004, skip="-z")
    S.box((r1 + 0.0, ry - 0.01, 0.13), (0.03, 0.13, 0.06), "metal", skip="-y")
    # ---- the leaf: boards of all widths, half its paint gone, off one of its wheels
    lw, bottom, ltop = g["leafW"], fl + 0.03, ry - 0.13
    S.frame((g["leafX"], (bottom + ltop) / 2, 0.155), (0.6, 0.0, g["leafTilt"]))
    h, z, i = ltop - bottom, -lw / 2, 0
    while z < lw / 2 - 0.03:
        b = min(z + 0.158 * r.uniform(0.66, 1.38), lw / 2)
        if lw / 2 - b < 0.06:
            b = lw / 2
        lo = -h / 2 + abs(r.normal(0, 0.02)) + (r.uniform(0.07, 0.20) if r.random() < 0.28 else 0)
        hi = h / 2 - abs(r.normal(0, 0.012))
        new = i in (4, 11)
        k = dict(tone="newer") if new else dict(tone="old", paint=GREEN, peel=r.uniform(0.48, 0.70))
        if i == 7:                                                             # a board that rotted off below the middle rail
            lo = -h * 0.10
        S.box(((z + b) / 2, (lo + hi) / 2, r.normal(0, 0.003)), (b - z - 0.004 - abs(r.normal(0, 0.006)), hi - lo, 0.028), "wood", rot=(r.normal(0, 0.3), 0, r.normal(0, 0.25)), j=0.003,
              nails=[S.at + S.B @ A((z + b) / 2 + q, y, 0.02) for q in (-0.03, 0.035) for y in (-h * 0.36, h * 0.36)], backs="-z-x+x", back=0.35, decal=aged(), **k)
        z, i = b, i + 1
    for y, tilt in ((-h * 0.36, 0.4), (h * 0.36, -0.3)):
        S.box((0.01, y, 0.030), (lw - 0.05, 0.135, 0.030), "wood", rot=(0, 0, tilt), j=0.005, tone="old", paint=GREEN, peel=0.62, skip="-z", decal=aged())
    L = np.hypot(lw - 0.5, h * 0.60)
    S.box((-0.02, 0, 0.030), (L, 0.12, 0.026), "wood", rot=(0, 0, np.degrees(np.arctan2(h * 0.60, lw - 0.5))), j=0.005, tone="old", skip="-z-x+x", decal=aged())
    S.box((0.72, -h * 0.22, 0.020), (0.62, 0.40, 0.006), "metal", rot=(0, 0, 3.0), j=0.01, skip="-z-x+x-y", paint=("LEAD_GREY", "CINDER"), amount=0.75, decal=aged())        # tin over the hole
    S.tube([(-lw / 2 + 0.12, -0.02, 0.045), (-lw / 2 + 0.12, 0.0, 0.10), (-lw / 2 + 0.12, 0.24, 0.10), (-lw / 2 + 0.12, 0.26, 0.045)], 0.011, 4, "metal", caps=False)
    for k, x in enumerate((-lw / 2 + 0.38, lw / 2 - 0.38)):
        drop = 0.0 if k == 0 else 0.035
        S.box((x, h / 2 + 0.03 - drop, 0.028), (0.055, 0.46, 0.010), "metal", rot=(0, 0, r.normal(0, 2)), skip="-z-y")
        S.frame((g["leafX"] + x, ry + 0.075 - drop * 0.6, 0.125), (0, 0, 0))
        S.tube([(0, 0, -0.018), (0, 0, 0.022)], 0.062, 8, "metal", solid=False)
        S.frame((g["leafX"], (bottom + ltop) / 2, 0.155), (0.6, 0.0, g["leafTilt"]))
    S.frame()
    # ---- the old overhead wire along the eaves, on porcelain, torn off past the bricked-up window
    pins = [(-6.1, 2.98), (-4.45, 2.93), (-2.75, 2.96), (-0.95, 2.90), (0.85, 2.95)]
    for x, y in pins:
        S.box((x, y - 0.05, 0.045), (0.016, 0.016, 0.09), "metal", skip="-z")
        S.lathe((x, y - 0.05, 0.085), [(0.026, 0.0), (0.034, 0.03), (0.020, 0.045), (0.028, 0.07), (0.010, 0.085)], 6, "porcelain")
    for (a, ya), (b, yb) in zip(pins[2:], pins[3:]):
        S.tube([(a + (b - a) * t2, ya + (yb - ya) * t2 - 0.17 * 4 * t2 * (1 - t2), 0.088) for t2 in np.linspace(0, 1, 7)], 0.0075, 3, "stuff", caps=False, solid=False, names="COAL CABLE_BLACK FELT_GREY")
    S.tube([(-2.75, 2.96, 0.088), (-2.88, 2.72, 0.10), (-2.93, 2.35, 0.13), (-2.90, 2.12, 0.11), (-2.98, 2.02, 0.09)], 0.0075, 3, "stuff", caps=False, solid=False, names="COAL CABLE_BLACK FELT_GREY")
    S.tube([(0.85, 2.95, 0.088), (1.0, 2.90, 0.07), (1.05, 2.66, 0.035), (1.05, 1.62, 0.03)], 0.010, 4, "metal", caps=False, solid=False)
    S.box((1.05, 1.50, 0.05), (0.17, 0.24, 0.10), "metal", rot=(0, 0, 3), j=0.004, skip="-z", paint=("LEAD_GREY", "CINDER"), amount=0.5)      # switch box, its lid gone
    S.box((1.05, 1.50, 0.101), (0.13, 0.19, 0.004), "stuff", rot=(0, 0, 3), skip="-z-x+x-y+y", names="NEAR_BLACK COAL SOOT RUST", solid=False)


# ================================================================ the roof

def roof(S, cfg):
    """Three rows of wave sheets. The eave line sags between the rafters, no two sheets lie alike, one is gone, two are snapped."""
    q, w, r = cfg["roof"], cfg["wall"], S.rng
    S.piece("roof")
    t = np.radians(q["slope"])
    n = int(round((w["x1"] - w["x0"] + 0.1) / (q["sheetW"] * 1.0)))
    step = (w["x1"] - w["x0"] + 0.30) / n
    sag = lambda x, s: -q["sag"] * (0.55 * np.exp(-((x + 1.0) / 1.6) ** 2) + 0.35 * np.exp(-((x - 5.6) / 0.9) ** 2) + 0.22 * np.sin(x * 1.9 + 0.5)) * (1 - s / 5.5)
    for row in (2, 1, 0):
        for i in range(n):
            if row == 0 and i in q["missing"]:
                continue
            x0 = w["x0"] - 0.15 + i * step
            s0 = row * (q["sheetL"] - 0.18) - (abs(r.normal(0, 0.05)) if row == 0 else 0)       # measured up the slope from the eave
            slip = (r.uniform(-0.03, 0.03) if row else r.choice([0.0, 0.0, -0.05, 0.03]))
            yaw, lift = np.radians(r.normal(0, 0.8)), abs(r.normal(0, 0.012)) + 0.012 * (i % 2) + 0.02 * row
            if row == 0 and i in q["broken"]:
                yaw += 0.03
            pts = []
            seg = 24 if row == 0 else 12
            for s in ((s0 + q["sheetL"], s0 + slip) if row else (s0 + q["sheetL"], s0 + q["sheetL"] * 0.5, s0 + slip)):
                line = []
                for k in range(seg + 1):
                    a = q["wave"] * 6 * k / seg
                    x = x0 + a + yaw * (s0 + q["sheetL"] - s) * 1.0
                    bump = q["amp"] * np.cos(2 * np.pi * a / q["wave"])
                    y = q["eave"] + s * np.sin(t) + bump * np.cos(t) + lift + sag(x, s) + (0.02 * np.sin(k * 0.5) if row == 0 and i in q["broken"] else 0)
                    line.append((x, y, q["over"] - s * np.cos(t) + bump * np.sin(t)))
                pts.append(line)
            br = 0 if row or i not in q["broken"] else (1 if i % 2 else -1)
            S.grid(pts, "sheet", tint=r.normal(0, 0.05), broken=br, eave=row == 0, wave=q["wave"], x0=x0, dens=0.80 if row == 0 else 0.34, damp=0, dust=0, dirt=0.6, **CUT)
            # one long box per sheet: what is under the roof goes dark
            m = (s0 + q["sheetL"] / 2)
            S.solids.append((A(x0 + step / 2, q["eave"] + m * np.sin(t), q["over"] - m * np.cos(t)), turn(q["slope"], 0, 0), A(step / 2, 0.01, q["sheetL"] / 2), "roof"))
    S.solids = [(A(0, -9, 0), np.eye(3), A(.1, .1, .1), "roof")]                 # the paint of the sheets carries its own dark: no corners needed


# ================================================================ things in the yard

def yard(S, cfg):
    r = S.rng
    S.piece("yard")
    # ---- a cast feed trough, one end cracked, half full of ice and rotten hay
    q = cfg["trough"]
    L, H, D = q["size"]
    S.frame((q["at"][0], 0.0, q["at"][1]), (1.5, q["ry"], -1.8))
    def mossy(c, rgb):
        up = ss(0.3, 0.9, c.N[..., 1])
        rgb = mix(rgb, ramp(c.fine, ["GRASS_DARK", "MOSS", "MOSS_LIGHT"]), ss(0.55, 0.70, c.n(0.11, 201, 3) + 0.15 * up) * 0.75)
        rgb = mix(rgb, "TAR", ss(0.56, 0.8, c.n((0.05, 1.5, 0.05), 202)) * 0.5)
        crack = c.strokes([[(c.w * 0.72 + 0.03 * np.sin(k * 2.4), c.h * k / 6) for k in range(7)]], 0.012) if c.w > 1.0 else 0 * c.u
        rgb = mix(rgb, "COAL", crack * 0.95)
        return mix(rgb, "CONCRETE_LIGHT", ss(0.03, 0.0, c.edge + 0.04 * (c.n(0.05, 203) - 0.4)) * 0.45)
    k = dict(decal=mossy, j=0.012)
    for s in (-1, 1):
        S.box((0, H / 2, s * (D / 2 - 0.045)), (L, H, 0.09), "concrete", rot=(s * -5.0, 0, 0), skip="-y", **k)
        S.box((s * (L / 2 - 0.045), H / 2 - (0.02 if s < 0 else 0.05), 0), (0.10, H - 0.02, D - 0.10), "concrete", rot=(0, 0, s * 4.0), skip="-y", **k)
    S.quad((-L / 2 + 0.08, H * 0.60, -D / 2 + 0.07), (L / 2 - 0.08, H * 0.60, -D / 2 + 0.07), (L / 2 - 0.08, H * 0.60, D / 2 - 0.07), (-L / 2 + 0.08, H * 0.60, D / 2 - 0.07), "stuff",
           names="NEAR_BLACK COAL MUD DITCH_WATER WOOL_DARK GLASS_DIRTY", big=1.0, cell=0.22, grit=0.3)
    # ---- a 40-litre milk churn, dented, its lid beside it
    q = cfg["churn"]
    y = cfg["apron"]["h"]
    S.frame((q["at"][0], y, q["at"][1]), (4.0, q["ry"], -5.0))
    S.tube([(0, h, 0) for h in (0.0, 0.03, 0.20, 0.40, 0.47, 0.53, 0.58, 0.59)], [0.155, 0.168, 0.166, 0.168, 0.135, 0.100, 0.098, 0.115], 9, "tin", bump=0.010, capmat=("stuff", dict(names="NEAR_BLACK COAL SOOT")))
    for s in (-1, 1):
        S.tube([(s * 0.098, 0.56, 0), (s * 0.175, 0.535, 0), (s * 0.185, 0.45, 0), (s * 0.155, 0.40, 0)], 0.011, 4, "tin", caps=False)
    S.frame((q["at"][0] - 0.02, y + 0.02, q["at"][1] + 0.42), (14, 50, 6))
    S.tube([(0, 0, 0), (0, 0.035, 0), (0, 0.05, 0)], [0.105, 0.11, 0.06], 9, "tin", bump=0.004)
    # ---- a tooth harrow stood against the wall and grown in
    q = cfg["harrow"]
    W, Hh = q["size"]
    S.frame((q["at"][0], 0.05, q["at"][1]), (-(90 - q["lean"]), 3.0, 2.0))
    for i in range(5):
        x = -W / 2 + W * i / 4
        S.box((x + r.normal(0, 0.012), Hh / 2, 0), (0.036, Hh * (1.0 if i != 3 else 0.86), 0.022), "metal", rot=(r.normal(0, 1), 0, r.normal(0, 1.8)), skip="-y")
    for i in range(4):
        yy = Hh * (0.08 + 0.28 * i)
        S.box((0, yy, 0.022), (W + 0.06, 0.034, 0.020), "metal", rot=(r.normal(0, 0.7), r.normal(0, 0.8), r.normal(0, 1.2)), skip="-z")
        for m in range(5):
            if (i * 5 + m) in (7, 13):
                continue
            x = -W / 2 + W * m / 4
            S.box((x, yy, 0.10), (0.024, 0.15, 0.024), "metal", rot=(90 + r.normal(0, 7), 0, r.normal(0, 7)), taper=A(0.35, 0.35), skip="-y+y", solid=False)
    S.tube([(-0.35, Hh, 0.0), (-0.28, Hh + 0.02, 0.10), (-0.10, Hh - 0.22, 0.13), (0.04, Hh - 0.42, 0.12)], 0.013, 4, "metal", caps=False)
    # ---- silage plastic under an old tractor tyre
    q = cfg["tyre"]
    S.frame((q["at"][0], 0.05, q["at"][1]), (0, 24, 0))
    pts = []
    for k in range(8):
        line = []
        for i in range(10):
            x, z = -1.35 + 0.30 * i, -0.85 + 0.25 * k
            d = np.hypot(x, z)
            y = 0.035 + 0.10 * abs(np.sin(i * 1.7 + k * 0.9)) * ss(0.55, 0.9, d) * (1 if 0 < k < 7 and 0 < i < 9 else 0.15) + r.uniform(0, 0.025)
            line.append((x + r.normal(0, 0.03), y, z + r.normal(0, 0.03)))
        pts.append(line)
    S.grid(pts, "foil", dens=0.85, damp=0, dust=0.6, **CUT)
    R = q["r"]
    S.frame((q["at"][0], 0.17, q["at"][1]), (3, 10, -4))
    S.tube([(np.cos(a) * (R - 0.15), 0, np.sin(a) * (R - 0.15)) for a in np.linspace(0, 2 * np.pi, 14, endpoint=False)], 0.15, 8, "tread", closed=True, bump=0.004)
    S.frame()


# ================================================================ dry weeds: crossed cards on the depot's own plant picture

def weeds(cfg, slabs):
    """Corners of all plants as one mesh. Tiles of textures/photo/growth_cards.png: rows 0 twigs, 1 dock, 2 grass, 3 low tangle."""
    q, a = cfg["weeds"], cfg["apron"]
    r, out = np.random.default_rng(q["seed"]), []

    def plant(x, z, y, size, col, row, high):
        an = r.uniform(0, np.pi)
        u0, v0 = col / 4 + 0.004, row / 4 + 0.004
        u1, v1 = u0 + 0.242, v0 + 0.242
        lean = A(r.normal(0, 0.06), 0, r.normal(0, 0.06))
        for k in range(2):
            d = A(np.cos(an + k * 1.45), 0, np.sin(an + k * 1.45)) * size / 2
            p, up = A(x, y - 0.02, z), A(0, high, 0) + lean
            n = kit.unit(A(0, 0.75, 0.65))
            v = [(p - d + up, n, (u0, v0)), (p + d + up, n, (u1, v0)), (p + d, n, (u1, v1)), (p - d, n, (u0, v1))]
            for i in (0, 1, 2, 0, 2, 3):
                out.append(v[i])
    for i in range(q["wall"]["count"]):
        x = r.uniform(*q["wall"]["x"])
        row = r.choice([0, 1, 1, 2, 2])
        s = r.uniform(0.40, 0.75) * (1.25 if row < 2 else 1)
        plant(x, r.uniform(*q["wall"]["z"]), 0.02, s, int(r.integers(4)), int(row), s * r.uniform(0.8, 1.25))
    for x, z, s in ((-5.95, 0.75, 0.9), (-4.75, 0.72, 0.8), (6.25, 0.3, 0.9), (6.5, 0.8, 0.8), (-5.45, 2.2, 0.6), (-3.1, 2.45, 0.55), (-4.6, 2.85, 0.5), (0.45, 2.98, 0.55), (0.98, 3.05, 0.5)):
        plant(x, z, 0.02, s, int(r.integers(4)), int(r.choice([1, 2])), s)
    joints = [s for s in slabs if not s["gone"]]
    for i in range(q["joints"]["count"]):
        s = joints[r.integers(len(joints))]
        side = r.choice([-1, 1])
        if r.random() < 0.7:
            x, z = s["x"] + side * (s["hx"] + 0.02), s["z"] + r.uniform(-0.95, 0.95) * s["hz"]
        else:
            x, z = s["x"] + r.uniform(-1, 1) * s["hx"], s["z"] + side * (s["hz"] + 0.04)
        k = r.uniform(0.18, 0.36)
        plant(x, z, 0.03, k * 1.3, int(r.integers(4)), int(r.choice([2, 2, 3])), k)
    for i in range(q["verge"]["count"]):
        x, z = r.uniform(-8.6, 8.6), r.choice([r.uniform(7.7, 9.0), r.uniform(6.95, 7.25)])
        if abs(x + 2.6) < 1.0 and z > 7:
            continue                                                             # where the player starts
        k = r.uniform(0.30, 0.62)
        plant(x, z, 0.0, k * 1.2, int(r.integers(4)), int(r.choice([1, 2, 2])), k)
    return {("weeds", "solid"): out}
