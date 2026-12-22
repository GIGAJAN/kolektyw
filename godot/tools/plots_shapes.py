"""What stands in the allotment sample (#827) as simple shapes with a paint recipe each. World metres: +x east, +z south.

Numbers come from data/plots/sample.json. Boards, padlock and hinges are the cellar's (cellar_props_shapes.py). Triangles go to
the outline; nails, laps, cracks and drips are painted. Nothing is straight: every board leans a little, by a seed.
"""
import numpy as np
import cellar_props_kit as kit
from cellar_props_kit import A, mix, ramp, ss, turn
from cellar_props_shapes import beam, hinge, leaf, netting, padlock, plank

LIFT = {"shed": 1.12, "roof": 1.12, "fence": 1.12, "yard": 1.12}
GREEN, GREYP, BLUE = ("PAINT_GREEN_FADED", "LAMPERIA_GREEN"), ("FENCE_GREY", "LEAD_GREY"), ("GUARD_OLD_CAP_TOP", "GUARD_OLD_COAT")
OLD = ("grey", "grey", "grey", "old", "old", "dark")
# Two more woods for the kit: boards that greyed long ago, and boards put in a few winters ago. No orange: this never saw varnish.
kit.WOODS.update(old="COAL SOOT MORTAR_DARK DIRT CONCRETE_DARK WHITEWASH_DARK", newer="ROBINIA_BARK MORTAR_DARK WOOD DIRT WOOL_DARK WALLPAPER_DARK")


# ================================================================ paint

def bark(c, dead=0.5, **_):
    """Apple bark: cracked into long plates, pale where it has fallen off, lichen on the weather side."""
    crack = c.photo("old_planks_02", 0.5)
    t = 0.42 + 0.17 * crack + 0.5 * (c.n(0.16, 61) - 0.5) + 0.14 * (c.fine - 0.5)
    rgb = ramp(t, "COAL SOOT ROBINIA_BARK MORTAR_DARK CONCRETE_DARK SILICATE_DARK".split())
    bare = ss(0.60, 0.68, c.n((0.10, 0.30, 0.10), 62, 3) + 0.10 * (dead - 0.5))
    rgb = mix(rgb, ramp(0.45 + 0.15 * crack + 0.2 * (c.fine - 0.5), "WOOD_DARK WOOD DIRT WHITEWASH_DARK".split()), bare)
    moss = ss(0.60, 0.72, c.n(0.07, 63, 3)) * ss(-0.5, 0.6, c.N[..., 1] - c.N[..., 2] * 0.6)
    return mix(rgb, ramp(c.fine, ["GRASS_DULL", "LICHEN"]), moss * 0.6)


def felt(c, **_):
    """Tar paper: three strips lapped along the roof, a newer patch, moss in the laps, sun-greyed ridges, water marks."""
    x, z = c.u / c.w, c.v
    t = 0.45 + 0.65 * (c.n(0.35, 71, 3) - 0.5) + 0.34 * (c.fine - 0.5) + 0.3 * (c.n(0.04, 72) - 0.5)
    rgb = ramp(t, "COAL FELT_BLACK TAR FELT_GREY CINDER".split())
    wob = 0.05 * (c.n(0.3, 73) - 0.5)
    for i, at in enumerate((0.31, 0.66)):
        d = z / c.h - at + wob
        rgb = mix(rgb, "COAL", ss(0.010, 0.0, np.abs(d)) * 0.9)
        rgb = mix(rgb, "MORTAR_GREY", ((d > 0.008) & (d < 0.018) & (c.fine > 0.4)) * 0.45)
        rgb = mix(rgb, ramp(c.fine, ["GRASS_DULL", "MOSS"]), ss(0.05, 0.0, np.abs(d)) * (c.n(0.09, 74 + i, 3) > 0.55) * 0.75)
    new = c.rect(c.w * 0.40, c.h * 0.39, c.w * 0.63, c.h * 0.56, 0.02)
    rgb = mix(rgb, ramp(0.35 + 0.5 * (c.fine - 0.5), "COAL FELT_BLACK TAR".split()), new)
    rim = np.clip(new - np.roll(np.roll(new, 3, 0), 3, 1), 0, 1)
    rgb = mix(rgb, "MORTAR_GREY", rim * 0.5)
    run = c.n((0.9, 9, 0.07), 75)                              # rain runs along the slope (x)
    rgb = mix(rgb, "CINDER", ss(0.55, 0.8, run) * x * 0.5)
    rgb = mix(rgb, ramp(c.fine, ["MUD", "WOOD_DARK", "WOOL_DARK"]), (c.n(0.05, 76, 2) > 0.74) * ss(0.4, 1.0, x) * 0.9)  # rotted leaves by the eave
    edge = np.minimum(np.minimum(c.u, c.w - c.u), np.minimum(c.v, c.h - c.v))
    keep = edge + 0.09 * (c.n(0.07, 77, 3) - 0.62) > 0
    return rgb, keep.astype(float)


def rust_run(c, rgb, u, v0, L, wd, k=0.7):
    """One brown run down from a bolt or a rim."""
    m = ss(wd, wd * 0.25, np.abs(c.u - u + 0.012 * (c.n(0.05, 81) - 0.5))) * (c.v > v0) * ss(v0 + L, v0, c.v)
    return mix(rgb, "RUST", m * k)


def weather(cfg):
    """What years did to the whole shed: soot at the flue, rain runs under the roof, green rot from the ground, splashes."""
    sh = cfg["shed"]
    R, at = turn(0, sh["ry"], 0), A(sh["at"][0], 0, sh["at"][1])
    flue = at + R @ A(sh["size"][0] / 2, sh["pipe"]["y"], sh["pipe"]["z"])

    def f(c, rgb):
        y = c.P[..., 1]
        d = c.P - flue
        r = np.sqrt((d[..., [0, 2]] ** 2).sum(-1) + (d[..., 1] * np.where(d[..., 1] > 0, 0.38, 1.3)) ** 2)
        rgb = mix(rgb, "SOOT", ss(0.62, 0.10, r + 0.35 * (c.n(0.12, 91) - 0.5)) * 0.88)
        run = c.n((0.06, 5.0, 0.06), 92)
        rgb = rgb * (1 - 0.42 * (ss(0.52, 0.80, run) * ss(0.7, 2.2, y))[..., None])
        rgb = mix(rgb, "SILICATE_LIGHT", ss(0.72, 0.9, c.n((0.05, 2.0, 0.05), 93)) * ss(0.5, 1.2, y) * ss(2.3, 1.6, y) * 0.35)
        rot = ss(0.62, 0.10, y - 0.45 * (c.n(0.2, 94) - 0.5))
        rgb = mix(rgb, ramp(c.fine, ["GRASS_DARK", "MOSS", "GRASS_DULL"]), rot * ss(0.45, 0.65, c.n(0.10, 95, 3)) * 0.55)
        lx = ((c.P - at) @ R)[..., 0] / sh["size"][0] + 0.5
        eave = sh["high"] + (sh["eaves"] - sh["high"]) * np.clip(lx, 0, 1)
        rgb = rgb * (1 - 0.5 * ss(0.34, 0.0, eave - y))[..., None]      # the roof keeps the boards under it dark
        return mix(rgb, "MUD", (c.fine > 0.80) * ss(0.42, 0.06, y) * 0.8)
    return f


kit.MATS.update(bark=bark)


# ================================================================ the shed

def framer(S, sh):
    """F(x, y, z, ry, rx, rz): the next shapes are given from this spot of the shed, turned."""
    def F(x, y, z, ry=0.0, rx=0.0, rz=0.0):
        S.frame(A(sh["at"][0], 0, sh["at"][1]) + turn(0, sh["ry"], 0) @ A(x, y, z), (rx, sh["ry"] + ry, rz))
    return F


def shed(S, cfg):
    """Walls, door, window (the roof and what hangs on it: see roof)."""
    sh, r = cfg["shed"], S.rng
    W, D = sh["size"]
    age, F = weather(cfg), framer(S, sh)
    top = lambda x: sh["high"] + (sh["eaves"] - sh["high"]) * (x + W / 2) / W
    S.piece("shed")

    # the dark inside: seen through the gaps only
    F(0, 0, 0)
    q = 0.035
    for a, b in (((-W / 2 + q, D / 2 - q), (W / 2 - q, D / 2 - q)), ((W / 2 - q, D / 2 - q), (W / 2 - q, -D / 2 + q)),
                 ((W / 2 - q, -D / 2 + q), (-W / 2 + q, -D / 2 + q)), ((-W / 2 + q, -D / 2 + q), (-W / 2 + q, D / 2 - q))):
        S.quad((a[0], top(a[0]), a[1]), (b[0], top(b[0]), b[1]), (b[0], 0, b[1]), (a[0], 0, a[1]), "stuff", names="NEAR_BLACK COAL NEAR_BLACK", dens=0.16, dust=0, gain=0.55)

    def planked(length, h_of, holes, front=False, gone=()):
        """Boards of uneven width; holes = (z0, z1, y0, y1) left open. Local -x is the outside."""
        cuts, z = [-length / 2], -length / 2
        while z < length / 2 - 0.10:
            z = min(z + 0.155 * r.uniform(0.62, 1.45), length / 2)
            cuts.append(z)
        cuts[-1] = length / 2
        for h in holes:
            cuts = [c for c in cuts if min(abs(c - h[0]), abs(c - h[1])) > 0.05] + [h[0], h[1]]
        cuts = sorted(cuts)
        for i, (a, b) in enumerate(zip(cuts, cuts[1:])):
            if i in gone:
                continue
            gap = 0.002 + abs(r.normal(0, 0.006))
            top_y = min(h_of(a), h_of(b)) - abs(r.normal(0, 0.012))
            low = 0.05 + abs(r.normal(0, 0.03)) + (r.uniform(0.05, 0.16) if r.random() < 0.18 else 0)
            tone, extra = OLD[r.integers(len(OLD))], {}
            if r.random() < 0.13:                              # a board put in later, off something else
                tone, extra = "newer", {}
            elif r.random() < 0.22:
                extra = dict(paint=GREEN if r.random() < 0.7 else BLUE, peel=r.uniform(0.52, 0.72))
            spans = [(low, top_y)]
            for h in holes:
                if a >= h[0] - 0.01 and b <= h[1] + 0.01:
                    spans = [s for s in ((low, h[2]), (h[3], top_y)) if s[1] - s[0] > 0.04]
            for y0, y1 in spans:
                plank(S, r.normal(0, 0.004), y0, y1, a + gap, b - gap, tone, lean=0.45, nails=(0.22, 1.0, y1 - y0 - 0.10), **extra)
                p = S.parts[-1]
                old = p["o"]["decal"]
                p["o"]["decal"] = lambda c, rgb, old=old: age(c, old(c, rgb))
                p["back"], p["backs"] = 0.12, "+x-z+z"

    dr, wn = sh["door"], sh["window"]
    d0, d1 = dr["x"] - dr["w"] / 2, dr["x"] + dr["w"] / 2
    F(0, 0, D / 2, 90)
    planked(W, top, [(d0 - 0.02, d1 + 0.02, 0.0, dr["sill"] + dr["h"] + 0.02)])
    F(W / 2, 0, 0, 180)
    planked(D, lambda z: sh["eaves"], [(-wn["z"] - wn["w"] / 2, -wn["z"] + wn["w"] / 2, wn["y"], wn["y"] + wn["h"])], gone=(3,))
    F(0, 0, -D / 2, -90)
    planked(W, lambda z: top(-z), [])
    F(-W / 2, 0, 0, 0)
    planked(D, lambda z: sh["high"], [])

    # boards nailed across, where the wall gave way
    aged = dict(decal=age, back=0.3, backs="+x")
    F(W / 2 + 0.022, 0, 0, 180)
    beam(S, (-0.012, 0.52, -0.42), (-0.012, 0.60, 0.72), (0.020, 0.135), tone="newer", **aged)
    beam(S, (-0.012, 0.74, 0.52), (-0.012, 0.70, 1.44), (0.020, 0.10), tone="old", **aged)
    F(0, 0, D / 2 + 0.022, 90)
    beam(S, (-0.012, 0.42, 0.30), (-0.012, 0.39, 1.06), (0.020, 0.12), tone="grey", **aged)

    def tin_patch(c, rgb):
        rgb = rust_run(c, rgb, c.w * 0.2, 0.02, 0.4, 0.03)
        return mix(rgb, "TAR", sum(c.disc(u, v, 0.009) for u in (0.03, c.w / 2, c.w - 0.03) for v in (0.03, c.h - 0.03)))
    S.box((-0.008, 1.32, 0.83), (0.006, 0.44, 0.40), "metal", rot=(3.5, 0, 0), j=0.004, skip="+x", paint=GREYP, amount=0.62, decal=tin_patch)
    # corner posts, sill
    F(0, 0, 0)
    for x, z in ((-1, 1), (1, 1), (1, -1), (-1, -1)):
        beam(S, (x * (W / 2 + 0.004), 0.02, z * (D / 2 + 0.004)), (x * (W / 2 + 0.004) + r.normal(0, 0.01), top(x * W / 2), z * (D / 2 + 0.004)), (0.075, 0.075), tone="dark", **aged)
        S.box((x * W / 2, 0.02, z * D / 2), (0.24, 0.12, 0.13), "brick", rot=(0, r.normal(0, 12), 0), j=0.01)

    # door: boards on two strap hinges, hasp and padlock
    F(d1, dr["sill"], D / 2 + 0.016, 90)
    n0 = len(S.parts)
    leaf(S, dr["w"], dr["h"], ("grey", "old", "old", "newer"), n=5, z_brace=False, paint=GREEN, peel=0.60)

    def door_age(c, rgb):
        rgb = age(c, rgb)
        hand = np.linalg.norm(c.P - lock, axis=-1)
        rgb = mix(rgb, "MUD", ss(0.26, 0.03, hand + 0.12 * (c.n(0.05, 96) - 0.5)) * 0.6)
        return mix(rgb, "SILICATE_LIGHT", ((c.fine > 0.66) & (hand < 0.17) & (c.n((0.02, 0.05, 0.02), 97) > 0.6)) * 0.5)
    lock = S.at + S.B @ A(-0.02, 0.98, -dr["w"] + 0.05)
    for p in S.parts[n0:]:
        old = p["o"].get("decal")
        p["o"]["decal"] = lambda c, rgb, old=old: door_age(c, old(c, rgb) if old else rgb)
    for y in (0.34, 1.52):
        hinge(S, -0.002, y, -0.02, -1)
        beam(S, (-0.020, y + 0.11, -0.03), (-0.020, y + 0.13, -dr["w"] + 0.03), (0.018, 0.09), tone="old", decal=door_age, back=0.3, backs="+x")
    padlock(S, -0.004, 0.96, -dr["w"] + 0.05, 1.6, paint=("ALUMINIUM", "LEAD_GREY"))
    F(0, 0, D / 2 + 0.018, 90)
    for a, b in (((0, 0.05, d0 - 0.045), (0, dr["sill"] + dr["h"] + 0.06, d0 - 0.035)), ((0, 0.05, d1 + 0.04), (0, dr["sill"] + dr["h"] + 0.05, d1 + 0.05)),
                 ((0, dr["sill"] + dr["h"] + 0.06, d0 - 0.13), (0, dr["sill"] + dr["h"] + 0.045, d1 + 0.12))):
        beam(S, a, b, (0.030, 0.085), tone="newer" if a[1] < 1 else "old", **aged)
    F(dr["x"], 0.035, D / 2 + 0.33, r.normal(0, 4), 1.5, -2)
    S.box((0, 0, 0), (1.0, 0.09, 0.46), "concrete", j=0.02, skip="-y")

    # window: frame, a dirty pane with a hole, plywood over one half, plastic sheet hanging off the other
    F(W / 2 + 0.012, wn["y"], wn["z"], 180)
    w, h = wn["w"], wn["h"]
    S.quad((0.012, h, -w / 2), (0.012, h, w / 2), (0.012, 0, w / 2), (0.012, 0, -w / 2), "stuff", names="COAL CAB_GLASS GLASS_DIRTY", big=0.7, dens=1.2,
           decal=lambda c, rgb: mix(mix(rgb, "WHITEWASH_DARK", c.strokes([[(0.0, 0.1), (0.2, 0.24), (0.5, 0.2)], [(0.2, 0.24), (0.28, 0.6)], [(0.2, 0.24), (0.12, 0.6)]], 0.007) * 0.7),
                                    "WHITEWASH_DARK", ss(0.06, 0, c.edge) * 0.35))
    for a, b in (((0, -0.02, -w / 2 - 0.05), (0, -0.01, w / 2 + 0.06)), ((0, h + 0.01, -w / 2 - 0.05), (0, h + 0.02, w / 2 + 0.05)),
                 ((0, 0, -w / 2 - 0.01), (0, h, -w / 2)), ((0, 0, w / 2 + 0.01), (0, h, w / 2)), ((0.004, 0, 0.015), (0.004, h, 0.0))):
        beam(S, a, b, (0.036, 0.055), tone="grey", paint=("WHITEWASH_DARK", "SILICATE_DARK"), peel=0.62, back=0.3, backs="+x", decal=age)

    def plywood(c, rgb):
        rgb = age(c, rgb)
        wet = ss(0.55, 0.0, c.v / c.h + 0.6 * (c.n(0.1, 98) - 0.5))
        rgb = mix(rgb, "WOOD_DARK", wet * 0.55)
        lift = ss(0.012, 0, c.edge - 0.05 * c.n((0.05, 0.2, 0.05), 6))
        rgb = mix(rgb, "MUD", lift * 0.6)
        for u in (0.03, c.w - 0.04):
            for v in (0.03, c.h * 0.55, c.h - 0.04):
                rgb = mix(rust_run(c, rgb, u, v, 0.11, 0.013), "TAR", c.disc(u, v, 0.009))
        return rgb
    S.box((-0.030, h / 2 - 0.01, -w / 4 - 0.02), (0.010, h + 0.10, w / 2 + 0.06), "wood", rot=(-3.0, 0, 1.2), j=0.006, skip="+x", tone="newer", decal=plywood)

    def sheet(c, rgb):
        fold = c.n((0.03, 0.4, 0.03), 99, 2)
        rgb = ramp(0.25 + 0.8 * (fold - 0.25) + 0.25 * (c.fine - 0.5), "FLOOR_DARK GLASS_DIRTY ETERNIT_DARK TILE_GREEN_GREY GLASS_BLOCK".split())
        rgb = mix(rgb, "MUD", ss(0.5, 0.8, c.n(0.12, 100, 3)) * 0.6)
        hem = c.v < c.h - 0.10 - 0.22 * c.n((0.05, 9, 0.05), 101)
        return rgb, (hem & (c.n(0.06, 102) < 0.80)).astype(float)
    g = [[(-0.034 - 0.035 * np.sin(2.6 * i / 4 + k) * i / 4, h + 0.05 - (h + 0.16) * i / 4, 0.0 + (w / 2 + 0.06) * k / 4 + 0.02 * i / 4) for k in range(5)] for i in range(5)]
    S.grid(g, "stuff", layer="cut", names="TILE_GREEN_GREY", dens=1.3, decal=sheet)
    beam(S, (-0.044, h + 0.03, -0.02), (-0.044, h + 0.045, w / 2 + 0.09), (0.014, 0.03), tone="dark", nails=())

    S.frame()


def roof(S, cfg):
    """Tar-paper roof, stovepipe, rain barrel, the lamp by the door, junk leaning on the walls."""
    sh, r = cfg["shed"], S.rng
    W, D = sh["size"]
    F, pp = framer(S, sh), sh["pipe"]
    S.piece("roof")

    # stovepipe: out through a tin plate, elbow, up past the eave, tin hat
    F(W / 2, pp["y"], pp["z"])
    S.box((0.030, 0, 0), (0.008, 0.34, 0.34), "metal", rot=(4, 0, 0), j=0.006, skip="-x", amount=0.7)
    o, up, pr = pp["out"], pp["top"] - pp["y"], pp["r"]
    S.tube([(0.0, -0.01, 0), (o - 0.10, 0, 0), (o - 0.03, 0.03, 0), (o, 0.10, 0), (o + 0.004, 0.48, 0.002)], [pr, pr, pr * 1.06, pr, pr], 8, "metal", caps=False, amount=0.8, bump=0.003, gain=0.85)
    S.tube([(o + 0.004, 0.44, 0.002), (o + 0.004, 0.46, 0.002), (o + 0.02, 0.98, 0.014), (o + 0.055, up, 0.03)], [pr * 1.13, pr * 1.10, pr * 1.05, pr * 1.02], 8, "metal", caps=False, amount=0.8, bump=0.004)
    S.lathe((o + 0.057, up + 0.05, 0.03), [(0.135, 0), (0.12, 0.01), (0.02, 0.085)], 8, "metal", axis=(0.16, 1, 0.08), amount=0.8, bump=0.006)
    for a in (0.6, 3.6):
        beam(S, (o + 0.055 + 0.05 * np.cos(a), up - 0.03, 0.03 + 0.05 * np.sin(a)), (o + 0.06 + 0.07 * np.cos(a), up + 0.065, 0.03 + 0.07 * np.sin(a)), (0.006, 0.016), "metal")
    beam(S, (0.02, 0.60, 0.10), (o + 0.05, 0.60, 0.05), (0.006, 0.022), "metal")

    # roof: boards, tar paper with a corner torn off and rolled back, battens
    slope = np.degrees(np.arctan2(sh["eaves"] - sh["high"], W))
    ov = sh["overhang"]
    F(0, (sh["high"] + sh["eaves"]) / 2 + 0.035, 0, 0, 0, slope)
    X, Z = (W / 2 + ov) / np.cos(np.radians(slope)), D / 2 + ov
    z = -Z
    while z < Z - 0.02:
        b = min(z + r.uniform(0.17, 0.30), Z)
        S.box((r.normal(0, 0.015), r.normal(0, 0.004), (z + b) / 2), (2 * X, 0.022, b - z - 0.006), "wood", rot=(0, 0, r.normal(0, 0.15)), dens=0.8 if b > Z - 0.75 else 0.4,
              tone=("dark", "old", "grey")[r.integers(3)], shade=-0.05, back=0.5, backs="-y")
        z = b
    xs = np.array([-X - 0.03, -X + 0.02, -0.8, -0.2, 0.35, 0.72, 0.88, 1.02, 1.16, 1.28, X, X + 0.04])
    zs = np.array([-Z - 0.04, -Z + 0.02, -1.0, -0.4, 0.2, 0.75, 0.98, 1.14, 1.30, 1.46, 1.60, Z, Z + 0.04])
    g = []
    for zz in zs:
        row = []
        for xx in xs:
            y = 0.018 + abs(r.normal(0, 0.009))
            if xx in (xs[0], xs[-1]) or zz in (zs[0], zs[-1]):
                y -= 0.055 + r.uniform(0, 0.03)
            p = A(xx, y, zz)
            s = (xx - 0.93 + zz - 1.22) / np.sqrt(2)           # how far beyond the tear line
            if s > 0:
                rad, k = 0.115, min(s / 0.115, 3.6)
                p = A(xx, 0.02, zz) + A(1, 0, 1) / np.sqrt(2) * (rad * np.sin(k) - s + max(s - 3.6 * rad, 0) * np.cos(3.6)) + A(0, rad * (1 - np.cos(k)), 0)
            row.append(p)
        g.append(row)
    S.grid(g, "stuff", layer="cut", names="TAR", dens=0.86, dust=0.6, decal=lambda c, rgb: felt(c))
    for zz, a, b in ((-1.52, -X, X), (-0.62, -X + 0.05, X - 0.02), (0.22, -X, X + 0.02), (1.02, -X + 0.02, 0.52), (1.66, -X, 0.25)):
        q = zz + r.normal(0, 0.03)
        beam(S, (a, 0.045, zz), (b, 0.045, q), (0.024, 0.045), tone=("grey", "dark")[r.integers(2)], skip="-x")

    # rain barrel under the eave
    bl = sh["barrel"]
    F(bl["x"], 0, bl["z"], 20, bl["lean"], -bl["lean"] * 0.6)
    q, H = bl["r"], bl["h"]

    def drum(c, rgb):
        if c.face != "skin":
            return rgb
        for i in range(7):
            rgb = rust_run(c, rgb, c.r.uniform(0, c.w), c.h * c.r.choice([0.09, 0.36, 0.64]), c.r.uniform(0.1, 0.34), c.r.uniform(0.01, 0.03))
        return rgb
    S.lathe((0, 0, 0), [(q, 0), (q, H * 0.32), (q * 1.045, H * 0.345), (q, H * 0.37), (q, H * 0.63), (q * 1.045, H * 0.655), (q, H * 0.68), (q * 0.99, H - 0.015), (q * 1.03, H), (q * 0.93, H - 0.004), (q * 0.92, H - 0.11)],
            12, "metal", paint=BLUE, amount=0.72, bump=0.006, decal=drum,
            capmat=("stuff", dict(names="COAL DITCH_WATER GUARD_BOOTS DITCH_WATER FLOOR_DARK", dust=0, decal=lambda c, rgb: mix(rgb, "WOOL_DARK", (c.n(0.045, 103) > 0.80) * 0.9))))

    # tin shade and bulb by the door, on a bent bracket
    lp = sh["lamp"]
    F(lp["x"], lp["y"], D / 2 + 0.02)
    S.tube([(0, 0.03, 0), (0, 0.10, 0.06), (0, 0.13, lp["out"] - 0.05), (0, 0.10, lp["out"])], 0.009, 4, "metal", caps=False)
    S.lathe((0, 0.0, lp["out"]), [(0.115, 0), (0.105, 0.03), (0.035, 0.085), (0.026, 0.115)], 8, "metal", axis=(0.06, 1, 0.10), paint=GREEN, amount=0.5, bump=0.004, dens=1.5)
    S.lathe((0, 0.028, lp["out"]), [(0.112, 0), (0.100, 0.028), (0.03, 0.080)][::-1], 8, "stuff", names="WALLPAPER PAPER WHITEWASH_LIGHT", caps=False, dens=0.8, dirt=0.2)
    S.box((0, 0.13, 0.0), (0.09, 0.07, 0.03), "stuff", names="GUARD_BATON SOOT CINDER", dens=1.2)
    S.tube([(0.03, 0.15, 0.0), (0.05, 0.30, -0.01), (0.02, 0.42, -0.01)], 0.006, 3, "stuff", names="COAL SOOT", caps=False, dens=0.6)

    # left behind: boards leaning on the wall, a crooked spade
    F(W / 2, 0, -1.18)
    for i, (z, L, t) in enumerate(((-0.12, 1.62, "dark"), (0.04, 1.28, "grey"), (0.17, 1.44, "brown"))):
        beam(S, (0.40 - 0.05 * i, 0.01, z), (0.05 + 0.024 * i, L, z + r.normal(0, 0.10)), (0.024, r.uniform(0.09, 0.15)), tone=t, back=0.4, backs="+x")
    F(-W / 2 + 0.27, 0, D / 2)
    S.tube([(0.02, 0.24, 0.30), (0.0, 0.8, 0.17), (-0.05, 1.34, 0.055)], 0.016, 5, "wood", tone="brown")
    g = [[(x * (0.095 - 0.03 * (i == 3)), 0.30 - 0.10 * i, 0.285 + 0.022 * i + 0.02 * abs(x)) for x in (-1, 0, 1)] for i in range(4)]
    S.grid(g, "metal", layer="cut", amount=0.8)
    S.frame()


# ================================================================ fence, tree, bathtub, weeds

def fence(S, cfg):
    """Posts, wire, patches; the bathtub shares its picture (enamel and zinc need the same greys)."""
    bathtub(S, cfg)
    fc, r = cfg["fence"], S.rng
    S.piece("fence")
    posts = fc["posts"]
    foot = [A(p["at"][0], 0, p["at"][1]) for p in posts]
    tip = [f + A(p["lean"][0], p["h"], p["lean"][1]) for f, p in zip(foot, posts)]
    for f, t, p in zip(foot, tip, posts):
        d = t - f
        if p["kind"] == "concrete":
            beam(S, f - d * 0.08, t + d * 0.03, (0.105, 0.12), "concrete", j=0.012, decal=broken_concrete, skip="-y")
        else:
            S.tube([f - d * 0.06, f + d * 0.45 + A(0.012, 0, -0.01), t + d * 0.05], 0.029, 6, "metal", paint=GREEN, amount=0.78, bump=0.002)
    start = 0.0
    for s in range(len(posts) - 1):
        L = np.linalg.norm(foot[s + 1] - foot[s])
        hl = fc["hole"]
        hole = (hl["at"] - start, hl["r"]) if start < hl["at"] < start + L else None
        cols, rows, g = 11, 7, []
        for i in range(rows):
            y = i / (rows - 1)                                 # 0 = top
            row = []
            for k in range(cols):
                t = k / (cols - 1)
                a, b = tip[s] * (1 - y) + foot[s] * y, tip[s + 1] * (1 - y) + foot[s + 1] * y
                p = a * (1 - t) + b * t
                p[1] = p[1] * 0.955 + 0.012
                slack = np.sin(np.pi * t) ** 0.8
                p[1] -= fc["sag"][s] * slack * (1 - y) ** 1.6 * (1 + 0.35 * np.sin(5 * t + s * 2))
                p[2] += fc["belly"][s] * slack * np.sin(np.pi * min(y * 1.15, 1)) + r.normal(0, 0.008) * slack
                if y > 0.99:                                   # the bottom row has come up out of the mud and curls
                    p[2] += 0.07 * np.sin(7 * t + s) * slack
                    p[1] += 0.05 * max(0, np.sin(4.4 * t + 1.9 * s)) * slack
                if hole:                                       # pushed through: the wire round it leans outward
                    q = np.hypot(t * L - hole[0], (p[1] - hl["y"]))
                    p[2] -= 0.13 * ss(0.62, 0.2, q)
                row.append(p)
            g.append(row)
        H = posts[s]["h"]

        def wire(c, rgb, hole=hole, H=H):
            rgb = mix(rgb, "RUST", ss(0.52, 0.80, c.n(0.35, 111, 3)) * 0.45)
            rgb, m = netting(c, rgb, None, 0.078, 0.0125)
            if hole:
                d = np.hypot((c.u - hole[0]) * 0.92, (c.v - (c.h - hl["y"])) * 1.0) + 0.16 * (c.n(0.07, 112, 2) - 0.5)
                m = m * (d > hole[1])
            low = (c.v > c.h - 0.10) & (c.n(0.10, 113, 2) > 0.62)   # rusted through at the mud
            return rgb, m * ~low
        S.grid(g, "metal", layer="cut", dens=1.35, paint=("CONCRETE", "LEAD_GREY"), amount=0.45, dust=0, dirt=0.5, damp=0.6, gain=1.12, decal=wire)
        S.tube([p + A(0, 0.004, 0) for p in g[0]], 0.0065, 3, "metal", caps=False, paint=GREYP, amount=0.6, dens=0.6)
        if hole:                                               # the cut piece, bent back on the ground
            q = foot[s] + (foot[s + 1] - foot[s]) * hole[0] / L
            f = [[q + A(-0.24 + 0.16 * k, 0.03 + 0.30 * np.sin(1.9 * i / 3) * (1 - 0.35 * i / 3), 0.10 + 0.40 * i / 3 + 0.05 * k * (i / 3)) for k in range(4)] for i in range(4)]
            S.grid(f, "metal", layer="cut", dens=1.35, paint=("CONCRETE", "LEAD_GREY"), amount=0.7, dust=0,
                   decal=lambda c, rgb: (rgb, netting(c, rgb, None, 0.078, 0.0125)[1] * (c.edge + 9 > 0) * (np.minimum(np.minimum(c.u, c.w - c.u), c.h - c.v) + 0.12 * (c.n(0.05, 114) - 0.55) > 0)))
        start += L
    along = lambda at: foot[0] + (foot[1] - foot[0]) * at / np.linalg.norm(foot[1] - foot[0]) if at < np.linalg.norm(foot[1] - foot[0]) else \
        foot[1] + (foot[2] - foot[1]) * (at - np.linalg.norm(foot[1] - foot[0])) / np.linalg.norm(foot[2] - foot[1])

    # the head of an iron bed, wired over the slack end
    b = fc["bed_frame"]
    p, w, h = along(b["at"]), b["w"], b["h"]
    S.frame(p + A(0, 0.03, 0.20), (-7, 2, b["tilt"]))
    o = dict(paint=("WHITEWASH_DARK", "GUARD_OLD_CAP_TOP"), amount=0.42, dens=0.9)
    S.tube([(-w / 2, -0.05, 0), (-w / 2, h * 0.82, 0), (-w / 2 + 0.05, h * 0.95, 0), (-w / 2 + 0.16, h, 0), (w / 2 - 0.16, h, 0), (w / 2 - 0.05, h * 0.95, 0), (w / 2, h * 0.82, 0), (w / 2, -0.05, 0)], 0.017, 6, "metal", **o)
    for y in (0.30, 0.78):
        S.tube([(-w / 2, y * h, 0), (0.02, y * h - 0.012, 0.004), (w / 2, y * h, 0)], 0.011, 4, "metal", caps=False, **o)
    for i in range(6):
        if i != 3:                                             # one bar is gone, one is bent
            x = -w / 2 + w * (i + 1) / 7
            S.tube([(x, 0.30 * h, 0), (x + (0.07 if i == 4 else 0.004), 0.55 * h, 0.02 * (i == 4)), (x, 0.78 * h, 0)], 0.0075, 4, "metal", caps=False, **o)
    # a sheet of corrugated tin
    b = fc["sheet"]
    p, w, h = along(b["at"]), b["w"], b["h"]
    S.frame(p + A(0, 0.02, 0.22), (-9, -3, b["tilt"]))
    n = 15
    g = [[(-w / 2 + w * k / (n - 1), h - (h + 0.05) * i / 2 + 0.02 * np.sin(k * 1.7) * (i == 0), 0.016 * (-1) ** k + 0.03 * i * (k / n - 0.4)) for k in range(n)] for i in range(3)]
    S.grid(g, "metal", layer="cut", paint=("ETERNIT", "LEAD_GREY"), amount=0.78, dens=1.0,
           decal=lambda c, rgb: (mix(rgb, "COAL", sum(c.disc(u, 0.07, 0.012) for u in (0.12, 0.44))), (np.minimum(c.h - c.v, np.minimum(c.u, c.w - c.u)) + 0.09 * (c.n(0.06, 115, 2) - 0.66) > 0).astype(float)))
    S.frame()


def broken_concrete(c, rgb):
    """The corner has burst: rusty iron shows and bleeds."""
    if c.h < 0.3:
        return rgb
    burst = ss(0.60, 0.66, c.n((0.09, 0.22, 0.09), 121, 3) + 0.10 * ss(0.03, 0, c.edge))
    rgb = mix(rgb, "CONCRETE_LIGHT", burst * 0.5)
    rod = burst * (np.abs(c.u - c.w * 0.22) < 0.011)
    rgb = mix(rgb, "RUST_BRIGHT", rod)
    rgb = mix(rgb, "RUST", ss(0.03, 0.0, np.abs(c.u - c.w * 0.22)) * ss(0.45, 0.75, c.n((0.05, 0.6, 0.05), 122)) * 0.65)
    return mix(rgb, ramp(c.fine, ["GRASS_DULL", "LICHEN"]), ss(0.62, 0.72, c.n(0.06, 123, 3)) * 0.6)


def tree(S, cfg):
    t, r = cfg["tree"], np.random.default_rng(cfg["seed"] + 5)
    S.piece("tree")
    base, h, q = A(t["at"][0], 0, t["at"][1]), t["h"], t["r"]
    unit = kit.unit

    def limb(p, d, L, r0, depth):
        """A crooked limb; its children start along it and turn up to the light, as on an old apple tree."""
        n = (5, 4, 3, 3)[depth]
        path, dd = [p], unit(d)
        for i in range(n - 1):
            dd = unit(dd + r.normal(0, 0.40, 3) + A(0, 0.10 if depth else 0.03, 0))
            path.append(path[-1] + dd * L / (n - 1))
        rr = np.linspace(r0, r0 * (0.42 if depth < 3 else 0.5), n)
        S.tube(path, np.maximum(rr, 0.006), (6, 5, 4, 3)[depth], "bark", caps=depth < 2, dens=(1.0, 0.9, 0.7, 0.45)[depth], bump=r0 * 0.10, solid=depth < 2)
        if depth == 3:
            return
        for i in range((4, 3, 2)[depth]):
            k = r.uniform(0.35, 1.0) * (n - 1)
            a = min(int(k), n - 2)
            at = path[a] + (path[a + 1] - path[a]) * (k - a)
            side = unit(np.cross(dd, r.normal(0, 1, 3)))
            limb(at, unit(dd * 0.55 + side * 0.9 + A(0, 0.28, 0)), L * r.uniform(0.5, 0.72), np.interp(k, range(n), rr) * 0.62, depth + 1)

    fork = base + A(0.07, h, -0.02)
    S.tube([base + A(-0.02, -0.08, 0), base + A(0, 0.07, 0), base + A(0.045, h * 0.5, 0.02), fork + A(0, 0.10, 0)], [q * 1.45, q * 1.08, q * 0.86, q * 0.80], 8, "bark", bump=0.018, dead=0.7,
           decal=lambda c, rgb: split(c, rgb))
    limb(fork, A(0.55, 0.9, -0.25), 1.75, q * 0.68, 0)
    limb(fork + A(-0.03, 0.02, 0), A(-0.35, 1.0, 0.25), 1.25, q * 0.5, 1)
    # the other half has split away: a torn stub, and the limb lying where it fell
    s0 = fork + A(-0.07, -0.02, 0.06)
    S.tube([s0, s0 + A(-0.13, 0.16, 0.07), s0 + A(-0.19, 0.34, 0.08)], [q * 0.62, q * 0.45, 0.015], 5, "wood", tone="brown", caps=False, bump=0.018)
    S.tube([s0 + A(-0.02, 0, 0.02), s0 + A(-0.10, 0.24, 0.0)], [q * 0.4, 0.01], 4, "wood", tone="fresh", shade=-0.12, caps=False, bump=0.015)
    fall = base + A(-0.45, 0.10, 0.55)
    S.tube([fall, fall + A(-0.55, 0.05, 0.22), fall + A(-1.0, 0.13, 0.14)], [q * 0.55, q * 0.42, q * 0.3], 5, "bark", dead=0.9, bump=0.012, capmat=("wood", dict(tone="brown")))
    for a, d, L in ((0.35, A(-0.4, 0.75, 0.5), 0.75), (0.65, A(-0.8, 0.35, -0.6), 0.8), (0.95, A(-1, 0.45, 0.2), 0.85), (0.95, A(-0.7, 0.05, 0.7), 0.6)):
        limb(fall + A(-1.0 * a, 0.02 + 0.10 * a, 0.18 * a), d, L, q * 0.2, 2)


def split(c, rgb):
    """The trunk has torn open from the fork down: a black seam with raw wood on both lips."""
    if c.face != "skin":
        return rgb
    at = c.w * 0.40 + 0.05 * (c.n((9, 0.16, 9), 131) - 0.5) + 0.02 * np.sin(c.v * 11)
    wd = 0.045 * ss(0.08, 0.7, c.h - c.v)
    d = np.abs(c.u - at)
    raw = ramp(0.45 + 0.16 * c.photo("rough_wood", 0.5) + 0.25 * (c.fine - 0.5), "MUD WOOD_DARK WOOD WOOL_DARK STRAW".split())
    m = (d < wd * 2.1 + 0.012 * (c.n(0.03, 132) - 0.5)) * (wd > 0.004)
    return mix(mix(rgb, raw, m), "COAL", d < wd * 0.6)


def bathtub(S, cfg):
    b = cfg["bathtub"]
    S.piece("bathtub")
    L, W, H = b["size"]
    a = np.radians(b["tip"])
    S.frame((b["at"][0], W / 2 * np.sin(a) * 0.93, b["at"][1]), (b["tip"], b["ry"], 0))
    n, r = 14, S.rng
    ang = np.linspace(0, 2 * np.pi, n + 1)
    sup = lambda t, p: (np.sign(np.cos(t)) * abs(np.cos(t)) ** p, np.sign(np.sin(t)) * abs(np.sin(t)) ** p)

    def skin(rows, grow, flip):
        g = []
        for k, y in rows:
            q = []
            for t in ang:
                x, z = sup(t, 0.62)
                q.append((x * (L / 2 * (1 - (1 - k) * 0.7) + grow), y + 0.02 * np.cos(2 * t) * (y > 0.3 * H), z * (W / 2 * k + grow)))
            g.append(q[::-1] if flip else q)
        return g
    rows = [(1.06, H * 0.985), (1.0, H), (0.94, H * 0.6), (0.82, H * 0.16), (0.60, 0.0), (0.0, 0.01)]

    def enamel(c, rgb):
        """Rust round the drain and in a tongue to the lowest side, chips on the rim, a tide line of dirt."""
        lie = c.P[..., 1]
        rgb = mix(rgb, "RUST", ss(0.05, 0.0, np.abs(lie - 0.20 - 0.10 * (c.n(0.14, 141) - 0.5))) * 0.4)
        rgb = mix(rgb, "MUD", ss(0.17, 0.03, lie + 0.10 * (c.n(0.08, 142) - 0.5)) * 0.9)
        t = np.abs(((c.u / c.w * 14) + 0.7 * (c.n(0.1, 143) - 0.5)) - 3.4)
        return mix(rgb, "RUST_BRIGHT", ss(0.55, 0.1, t) * ss(c.h, c.h * 0.5, c.v) * (c.n((0.05, 0.3, 0.05), 144) > 0.42) * 0.6)
    S.grid(skin(rows[1:], 0.0, True), "metal", paint=("WHITEWASH_LIGHT", "PLASTER"), amount=0.30, dens=0.9, decal=enamel, dirt=0.7, gain=0.92)
    S.grid(skin(rows, 0.014, False), "metal", paint=("FENCE_GREY", "OXIDE_RED"), amount=0.72, dens=0.75)
    for x in (-0.38, 0.36):
        S.tube([(x, 0.03, 0.17), (x + 0.02, -0.10, 0.22), (x + 0.05, -0.13, 0.22)], [0.03, 0.02, 0.03], 5, "metal", amount=0.8)
    S.frame()


def stalks(kind):
    """A clump of dead weeds painted on one card: hogweed umbels, dock spikes or plain bent grass."""
    def f(c, rgb):
        r = np.random.default_rng(c.seed)
        lines, thin, dots = [], [], []
        for i in range({"umbel": 4, "dock": 6, "grass": 17}[kind]):
            x0, lean = c.w * r.uniform(0.25, 0.75), r.normal(0, 0.24)
            top = c.h * r.uniform(0.02, 0.45 if kind != "grass" else 0.7)
            H = c.h - top
            pt = lambda k: (x0 + lean * H * k ** 1.6, c.h - H * k)
            bend = r.random() < 0.3                            # snapped over
            ln = [pt(k) for k in np.linspace(0, 1, 6)]
            if bend:
                ln = ln[:4] + [(ln[3][0] + np.sign(lean) * 0.10, ln[3][1] + 0.05), (ln[3][0] + np.sign(lean) * 0.17, ln[3][1] + 0.17)]
            (thin if kind == "grass" else lines).append(ln)
            e = ln[-1]
            if kind == "umbel":
                for a in np.linspace(-1.25, 1.25, 7):
                    q = (e[0] + 0.10 * np.sin(a), e[1] - 0.085 * np.cos(a))
                    thin.append([e, q])
                    dots.append((q[0], q[1], 0.013))
                for k in (0.45, 0.7):
                    p, s = pt(k), r.choice([-1, 1])
                    thin.append([p, (p[0] + s * 0.07, p[1] - 0.03), (p[0] + s * 0.12, p[1] + 0.05)])
            elif kind == "dock" and not bend:
                for k in np.linspace(0.55, 1.0, 9):
                    p = pt(k)
                    dots.append((p[0] + r.normal(0, 0.012), p[1], r.uniform(0.010, 0.020) * (1.5 - k * 0.6)))
        m = np.maximum(c.strokes(lines, 0.022) if lines else 0, c.strokes(thin, 0.016))
        for u, v, q in dots:
            m = np.maximum(m, c.disc(u, v, q))
        foot = (c.v > c.h - 0.09 + 0.10 * c.n((0.03, 9, 0.03), 151)) & (np.abs(c.u - c.w / 2) < c.w * 0.36)
        t = 0.45 + 0.6 * (c.n(0.10, 152, 2) - 0.5) + 0.3 * (c.fine - 0.5) + 0.12 * (1 - c.v / c.h)
        names = {"umbel": "MUD WOOD_DARK WOOL_DARK DIRT WHITEWASH_DARK", "dock": "GUARD_BOOTS BRICK_SOOT RUST WOOD WOOL_DARK", "grass": "MUD WOOD WOOL_DARK STRAW WOOL"}[kind]
        return ramp(t, names.split()), np.maximum(m, foot * 1.0)
    return f


def weeds(S, cfg):
    """Cards along the fence foot, the shed, the beds and the edge of the patch: two crossed cards a clump."""
    r = np.random.default_rng(cfg["seed"] + 9)
    S.piece("beds")                                            # one mesh with the bed boards (see-through layer)
    spots = []
    f = [A(p["at"][0], 0, p["at"][1]) for p in cfg["fence"]["posts"]]
    for t in (0.06, 0.24, 0.33, 0.78, 0.92, 1.12, 1.30, 1.63, 1.86, 2.0):  # through the foot of the mesh, not over the hole
        a = f[min(int(t), 1)]
        p = a + (f[min(int(t), 1) + 1] - a) * (t - min(int(t), 1))
        spots.append((p[0], p[2] + r.normal(0, 0.05), ("grass", "umbel", "grass", "dock")[r.integers(4)], 1.0))
    for x, z, k, s in ((-4.55, -0.9, "umbel", 1.1), (-1.75, -3.7, "umbel", 1.15), (-1.72, -2.9, "grass", 0.9), (0.45, 1.0, "grass", 0.9), (4.6, 0.6, "dock", 0.9), (2.7, 1.2, "dock", 0.75), (3.6, 2.9, "grass", 0.9),
                       (0.8, 3.8, "umbel", 1.0), (5.3, 2.2, "umbel", 1.2), (2.95, -1.75, "grass", 0.9), (5.9, -2.6, "grass", 1.0), (-3.7, 1.2, "grass", 0.8), (-4.3, 3.2, "umbel", 1.1), (1.9, 3.2, "grass", 0.65)):
        spots.append((x, z, k, s))
    for x, z, kind, s in spots:
        h = {"umbel": 1.05, "dock": 0.78, "grass": 0.46}[kind] * s * r.uniform(0.85, 1.15)
        w = {"umbel": 0.55, "dock": 0.42, "grass": 0.60}[kind] * s
        a = r.uniform(0, 180)
        for q in ((a, a + 80) if kind != "dock" else (a,)):
            d = A(np.cos(np.radians(q)), 0, np.sin(np.radians(q))) * w / 2
            t = A(r.normal(0, 0.05), 0, r.normal(0, 0.05))
            p = A(x, -0.02, z)
            S.quad(p - d + t + A(0, h, 0), p + d + t + A(0, h, 0), p + d, p - d, "stuff", hard="", layer="cut", names="STRAW", dens=0.95, dust=0, dirt=0.5, damp=0.6, decal=stalks(kind))


def beds(S, cfg):
    """Rotted boards round the two beds, half sunk, one end burst; the planks over the puddle."""
    r = np.random.default_rng(cfg["seed"] + 11)
    S.piece("beds")
    for i, (x0, z0, x1, z1) in enumerate(cfg["ground"]["beds"]):
        c = [(x0, z0), (x1, z0), (x1, z1), (x0, z1)]
        for k in range(4):
            a, b = A(c[k][0], 0, c[k][1]), A(c[(k + 1) % 4][0], 0, c[(k + 1) % 4][1])
            if (i, k) == (1, 3):                               # this end has fallen flat
                beam(S, a + A(-0.32, 0.02, 0.1), b + A(-0.12, 0.03, 0.05), (0.03, 0.15), tone="dark")
                continue
            parts = [(0.0, 1.0)] if k % 2 else [(0.0, r.uniform(0.42, 0.56)), (r.uniform(0.60, 0.66), 1.0)]
            for u, v in parts:
                p, q = a + (b - a) * u, a + (b - a) * v
                lean = A(r.normal(0, 0.03), 0, r.normal(0, 0.03))
                y0, y1 = r.uniform(0.02, 0.07), r.uniform(-0.01, 0.08)
                side = kit.unit(np.cross(b - a, A(0, 1, 0)))
                t = kit.unit(q - p)
                m = (p + q) / 2 + A(0, (y0 + y1) / 2 + 0.01, 0) + lean
                S.box(m, (np.linalg.norm(q - p), 0.17, 0.032), "wood", rot=turn(r.normal(0, 7), -np.degrees(np.arctan2(t[2], t[0])), np.degrees((y1 - y0) / np.linalg.norm(q - p))), j=0.012, skip="-y",
                      tone=("dark", "grey", "dark", "brown")[r.integers(4)], shade=-0.04, damp=0.75)
            S.box(a + A(0, 0.08, 0), (0.05, 0.30, 0.05), "wood", rot=(r.normal(0, 7), r.uniform(0, 40), r.normal(0, 7)), j=0.006, skip="-y", tone="dark")
    for x0, z0, x1, z1, w in cfg["ground"]["planks"]:
        beam(S, (x0, 0.022, z0), (x1, 0.034, z1), (w, 0.034), tone="grey", j=0.007, damp=0.12, shade=0.08,
             decal=lambda c, rgb: mix(rgb, "MUD", ss(0.48, 0.62, c.n((0.12, 0.12, 0.2), 161, 3)) * 0.85))


def yard(S, cfg):
    tree(S, cfg)
    weeds(S, cfg)
    beds(S, cfg)
