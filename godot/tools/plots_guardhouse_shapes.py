"""The watchman's hut by the gate of the allotments (#833), as simple shapes with a paint recipe each.

Its own frame: x along the front, y up, +z out of the door; numbers in data/plots/guardhouse.json. Boards, tin and the way everything is
pushed out of true are the sheds' (plots_sheds_shapes.py). The one house here that a cooperative built and not a man alone: thin brick
under render, painted a municipal blue-green once and never again. The paint comes off the render and the render off the brick, laid out
over the whole house by where it stands: from the ground up, at the corners, under the leaking eave.
"""
import numpy as np
from cellar_props_kit import A, mix, ramp, ss, turn
from cellar_props_shapes import beam, hinge, leaf, padlock, table
from cellar_furniture_shapes import handled, rings
from plots_shapes import GREYP, OLD, rust_run
from plots_shelter_shapes import aged, wavy
from plots_sheds_shapes import earth, lean

SEA = "GLASS_DIRTY OIL_GREEN_LIGHT TILE_GREEN_GREY GLASS_BLOCK GLASS_BLOCK LAMPERIA_PALE".split()   # the municipal blue-green, dirty to clean
LIME = "CINDER CONCRETE_DARK WHITEWASH_DARK PLASTER WHITEWASH_LIGHT".split()
CLAY = "COAL GUARD_BOOTS RUST FLOORBOARDS VARNISH DIRT".split()
TRIM = ("WHITEWASH_LIGHT", "WHITEWASH_DARK")


def along(c):
    """Metres along the wall, the same for every piece of one side, so that nothing starts anew at a joint."""
    side = np.abs(c.N[..., 0]) > 0.7
    return np.where(side, c.P[..., 2] + 7.0, c.P[..., 0]), side


def masonry(c):
    """Bricks laid in courses; returns the picture and where the joints are."""
    s, _ = along(c)
    y = c.P[..., 1] + 0.012 * (c.n(0.5, 801) - 0.5)
    row = np.floor(y / 0.088)
    q = s / 0.262 + 0.5 * (row % 2) + 0.07 * np.sin(row * 7.1)
    own = np.modf(np.abs(np.sin(row * 12.9898 + np.floor(q) * 78.233) * 43758.5))[0]
    fu, fv = q - np.floor(q), y / 0.088 - row
    joint = (fu < 0.09) | (fv < 0.22)
    rgb = ramp(0.56 + 0.50 * (own - 0.5) + 0.35 * (c.n(0.05, 802) - 0.5) + 0.22 * (c.fine - 0.5), CLAY)
    rgb = mix(rgb, ramp(c.fine * 0.7 + 0.3 * own, ["CINDER", "MORTAR_DARK", "SILICATE_DARK"]), joint * 1.0)
    return mix(rgb, "NEAR_BLACK", ((own > 0.975) & ~joint) * 0.85), joint      # here and there one has fallen out


def render(W, D, out, win):
    """Paint over lime over brick. How far gone it is depends on the place, never on the piece."""
    def f(c, rgb):
        s, side = along(c)
        P, y = c.P, c.P[..., 1]
        big, mid, tiny = c.n(0.62, 811, 2), c.n(0.20, 812, 2), c.n(0.05, 813, 2)
        corner = np.where(side, D / 2 - np.abs(P[..., 2]), W / 2 - np.abs(P[..., 0]))
        gone = 0.68 * big + 0.27 * mid + 0.05 * tiny
        if out:
            gone += 0.30 * ss(0.75, 0.0, y - 0.5 * (mid - 0.5)) + 0.16 * ss(0.35, 0.0, corner) + 0.10 * ss(1.9, 2.4, y)
            gone += 0.34 * ss(0.50, 0.08, np.hypot(W / 2 - P[..., 0], D / 2 - P[..., 2]) + 0.25 * (mid - 0.5)) * ss(2.3, 1.5, y)      # the corner at the gate, where the footing went
            if win and np.abs(c.N[..., 2]).mean() > 0.7 and P[..., 2].mean() > 0:   # the front: broken under one end of the window, where water stood on the sill
                gone += 0.34 * ss(0.42, 0.05, np.hypot(P[..., 0] - win["x"][1] + 0.05, (y - win["y"][0] + 0.22) * 0.75))
        else:
            gone += 0.20 * ss(0.30, 0.0, y) + 0.22 * ss(0.8, 0.0, np.hypot(P[..., 0] + W / 2, y - 2.2)) - 0.05
        wet = ss(0.60, 0.80, c.n((0.13, 1.6, 0.13), 814)) * ss(0.40, 0.65, c.n(0.7, 822, 2))    # a few runs, not a curtain of them
        # the lime coat, swollen and mapped with damp
        lime = ramp(0.60 + 0.55 * (c.n(0.3, 815, 3) - 0.5) + 0.20 * (tiny - 0.5) + 0.16 * (c.fine - 0.5) - 0.12 * wet, LIME)
        # the paint: thin over the old whitewash above the line inside, everywhere outside; sun-bleached in the middle of a wall, green at the foot
        tone = 0.62 + 0.60 * (c.n(0.42, 816, 3) - 0.5) + 0.15 * (c.fine - 0.5) - 0.16 * wet - 0.16 * ss(1.0, 0.1, y)
        paint = ramp(tone, SEA)
        flake = 0.40 * c.n((0.15, 0.20, 0.15), 817, 2) + 0.12 * tiny + 0.24 * mid + 0.24 * big + 0.60 * (gone - 0.45)
        level = 1.32 + 0.02 * np.sin(s * 1.7)
        painted = flake < 0.585 if out else (flake < 0.62) & (y < level)
        out_rgb = np.where(painted[..., None], paint, lime)
        up = np.roll(painted, 2, 0)                            # an edge of old paint stands off the wall: dark under it, pale where it broke
        out_rgb = mix(out_rgb, "GLASS_DIRTY", (~painted & up) * 0.55)
        out_rgb = mix(out_rgb, "WHITEWASH_LIGHT", (painted & ~up) * (c.fine > 0.3) * 0.65)
        if not out:
            out_rgb = mix(out_rgb, "OIL_GREEN_DARK", (np.abs(y - level) < 0.017) * (flake < 0.64) * 0.85)
            out_rgb = mix(out_rgb, "WALLPAPER_DARK", ss(1.5, 2.2, y) * ss(0.35, 0.7, c.n(0.4, 818, 3)) * 0.5)
        # hair cracks, one long one in steps
        crack = (np.abs(c.n(0.34, 819, 3) - 0.5) < 0.0045) & (c.n(0.9, 823, 2) > 0.55)
        out_rgb = mix(out_rgb, "COAL", crack * 0.7)
        # render off: a thick broken edge, then brick
        limit = 0.665 if out else 0.715
        bare = gone > limit
        clay, joint = masonry(c)
        edge = np.clip(gone - limit, 0, 1)
        clay = mix(clay, "COAL", (np.roll(gone, 3, 0) < limit) * 0.8)  # the shadow the render throws on it
        clay = mix(clay, ramp(c.fine, ["PLASTER", "WHITEWASH_DARK"]), (c.n(0.06, 820, 2) > 0.66) * 0.7)  # lime that stayed
        out_rgb = np.where(bare[..., None], clay, out_rgb)
        rim = (gone > limit - 0.016) & ~bare
        out_rgb = mix(out_rgb, ramp(c.fine, ["PLASTER", "WHITEWASH_LIGHT"]), rim * 0.85)
        if out:                                                # rain, rot and splashes over all of it
            out_rgb = out_rgb * (1 - 0.30 * (wet * ss(0.7, 2.2, y))[..., None])
            out_rgb = mix(out_rgb, "TAR", ss(0.35, 0.0, 2.38 - y + 0.25 * (mid - 0.5)) * 0.55)
            rot = ss(0.60, 0.08, y - 0.45 * (c.n(0.2, 94) - 0.5))
            out_rgb = mix(out_rgb, ramp(c.fine, ["GRASS_DARK", "MOSS", "GRASS_DULL"]), rot * ss(0.42, 0.62, c.n(0.10, 95, 3)) * 0.65)
            out_rgb = mix(out_rgb, "MUD", (c.fine > 0.72) * ss(0.45, 0.05, y) * 0.85)
        else:
            out_rgb = mix(out_rgb, "MUD", ss(0.22, 0.0, y - 0.15 * (mid - 0.5)) * 0.7)
            out_rgb = mix(out_rgb, "TAR", ss(0.60, 0.74, c.n(0.10, 821, 3)) * ss(1.5, 0.2, y) * 0.5)
        return out_rgb
    return f


def plate(c, rgb):
    """An enamel plate nobody can read any more: white enamel gone from the edges and the nail holes, ghosts of letters."""
    if c.face != "+z":
        return rgb
    rgb = ramp(0.72 + 0.5 * (c.n(0.12, 831, 3) - 0.5) + 0.12 * (c.fine - 0.5), "CONCRETE_DARK WHITEWASH_DARK PLASTER WHITEWASH_LIGHT".split())
    ink = np.maximum(c.text("СТОРОЖ", 0.055, 0.045, 0.050, 0.013, 3, 0.02), c.text("САДЫ 2", 0.09, 0.150, 0.030, 0.008, 5, 0.02))
    rgb = mix(rgb, "GUARD_OLD_COAT", ink * (c.n(0.05, 832, 2) < 0.47) * 0.85)
    rgb = mix(rgb, "GUARD_OLD_COAT", ((c.edge > 0.012) & (c.edge < 0.022)) * 0.7)
    lost = 0.5 * c.n(0.09, 833, 3) + 0.25 * c.n(0.03, 834) + 0.42 * ss(0.05, 0.0, c.edge)
    for u, v in ((0.03, 0.03), (c.w - 0.03, 0.03), (0.03, c.h - 0.03), (c.w * 0.62, c.h * 0.42)):
        lost = np.maximum(lost, 0.75 * ss(0.075, 0.02, np.hypot(c.u - u, c.v - v) + 0.05 * (c.n(0.03, 835) - 0.5)))
    rust = ramp(0.5 + 0.6 * (c.n(0.04, 836) - 0.5) + 0.3 * (c.fine - 0.5), ["GUARD_BOOTS", "SOOT", "RUST", "VARNISH"])
    rgb = np.where((lost > 0.43)[..., None], rust, rgb)
    rgb = mix(rgb, "COAL", ((lost > 0.415) & (lost < 0.43)) * 0.8)
    for u in (0.03, c.w * 0.62, c.w - 0.03):
        rgb = rust_run(c, rgb, u, 0.05, 0.25, 0.018, 0.8)
    return rgb


def guardhouse(S, cfg):
    r = S.rng
    W, D, T = cfg["size"][0], cfg["size"][1], cfg["wall"]
    wi, di = W / 2 - T, D / 2 - T                              # the inside faces: x = +-wi, z = +-di
    dr, wn, dk = cfg["door"], cfg["window"], cfg["desk"]
    Y = lambda z: cfg["back"] + (cfg["front"] - cfg["back"]) * (z + D / 2) / D
    F = lambda x, z, ry, y=0.0, rx=0.0, rz=0.0: S.frame((x, y, z), (rx, ry, rz))
    S.piece("all")
    n0 = len(S.parts)
    F(0, 0, 0)

    # ---- the walls: sheets of one skin, outside and inside
    d0, d1 = dr["x"]
    w0, w1 = wn["x"]
    v0, v1 = wn["y"]
    shell, plain = render(W, D, True, wn), render(W, D, False, None)
    ph = cfg["phone"]["at"]

    def lining(c, rgb):
        """The wall behind the telephone: greasy where heads leaned, pencil that somebody tried to rub out."""
        rgb = plain(c, rgb)
        if c.P[..., 0].mean() < wi - 0.02:
            return rgb
        y, z = c.P[..., 1], c.P[..., 2]
        d = np.hypot((z - ph[2] - 0.02) * 0.85, y - ph[1] - 0.42) + 0.22 * (c.n(0.11, 825, 3) - 0.5)
        rgb = mix(rgb, ramp(c.fine * 0.7, ["MUD", "WOOD_DARK", "DIRT"]), ss(0.66, 0.10, d) * 0.42)
        q = np.random.default_rng(826)
        ln = []
        for i in range(7):                                     # tallies and crossed out scrawls
            u, v = c.w / 2 + (ph[2] - 0.02) + q.uniform(-0.62, 0.42), c.h - ph[1] - q.uniform(0.10, 0.62)
            ln.append([(u + 0.022 * k, v + 0.020 * (-1) ** k * q.uniform(0.4, 1)) for k in range(int(q.integers(4, 9)))])
        return mix(rgb, "COAL", c.strokes(ln, 0.007) * (c.fine > 0.2) * 0.6)

    def wall(side, a0, a1, y0, y1, out=True, step=0.32):
        """side: front, back, left, right. y1 = None: up to the roof."""
        x, z = (W / 2, D / 2) if out else (wi, di)
        at = {"front": lambda a, y: (a, y, z), "back": lambda a, y: (a, y, -z), "left": lambda a, y: (-x, y, a), "right": lambda a, y: (x, y, a)}[side]
        top = lambda a: y1 if y1 is not None else Y(z if side == "front" else -z if side == "back" else a) - (0.0 if out else 0.10)
        cols = np.linspace(a0, a1, max(2, int(np.ceil((a1 - a0) / step)) + 1))
        if (side in ("back", "right")) == out:                 # seen from its own side, columns run to the right
            cols = cols[::-1]
        rows = [y for y in (dr["h"], v1, 1.36, v0, 0.52) if y0 + 0.01 < y < (y1 or 9) - 0.01]      # the same heights everywhere, or a bent wall gapes at the joints
        S.grid([[at(a, top(a)) for a in cols]] + [[at(a, y) for a in cols] for y in rows + [y0]], "stuff", names="PLASTER", dens=(0.84 if side in ("front", "right") else 0.60) if out else 1.05 if side == "right" else 0.68, gain=1.0 if out else 0.78,
               dust=0, damp=0.25 if out else 0, dirt=0.8, decal=shell if out else lining)

    for out in (True, False):
        e = W / 2 if out else wi
        wall("front", -e, d0, 0, None, out)
        wall("front", d0, d1, dr["h"], None, out)
        wall("front", d1, w0, 0, None, out)
        wall("front", w0, w1, 0, v0, out)
        wall("front", w0, w1, v1, None, out)
        wall("front", w1, e, 0, None, out)
        wall("back", -e, e, 0, None, out)
        e = D / 2 if out else di
        wall("left", -e, e, 0, None, out)
        wall("right", -e, e, 0, None, out)
    for c, s in (((0, 1.1, D / 2 - T / 2), None), ((0, 1.1, -D / 2 + T / 2), (W, 2.2, T - 0.08)), ((-W / 2 + T / 2, 1.1, 0), (T - 0.08, 2.2, D)), ((W / 2 - T / 2, 1.1, 0), (T - 0.08, 2.2, D))):
        if s:                                                  # what makes the corners dark
            S.solids.append((A(*c), np.eye(3), A(*s) / 2, "all"))

    # the thickness of the wall in the two holes: worn render, a brick showing
    def jamb(a, b, h):
        """a, b: outer and inner edge at the top; it hangs down h."""
        S.quad(a, b, (b[0], b[1] - h, b[2]), (a[0], a[1] - h, a[2]), "stuff", names="PLASTER", dens=0.8, dust=0, damp=0.3, decal=worn)

    def worn(c, rgb):
        rgb = ramp(0.50 + 0.6 * (c.n(0.14, 841, 3) - 0.5) + 0.18 * (c.fine - 0.5), LIME)
        rgb = mix(rgb, ramp(0.6 + 0.4 * (c.fine - 0.5), SEA), (c.n(0.10, 842, 3) < 0.46) * 1.0)
        clay = ramp(0.45 + 0.7 * (c.n(0.05, 843) - 0.5) + 0.2 * (c.fine - 0.5), CLAY)
        clay = mix(clay, "MORTAR_DARK", ((c.P[..., 1] / 0.088) % 1 < 0.22) * 1.0)
        rgb = np.where((c.n(0.18, 844, 3) + 0.3 * ss(0.03, 0, c.edge) + 0.12 * ss(0.5, 0, c.P[..., 1]) > 0.66)[..., None], clay, rgb)
        hand = ss(0.35, 0.05, np.abs(c.P[..., 1] - 1.05)) * ss(0.35, 0.65, c.n(0.08, 845, 3))
        return mix(rgb, "MUD", hand * 0.6)
    zo, zi = D / 2, di
    jamb((d0, dr["h"], zi), (d0, dr["h"], zo), dr["h"])        # left side of the door, seen from inside the hole
    jamb((d1, dr["h"], zo), (d1, dr["h"], zi), dr["h"])
    jamb((w0, v1, zi), (w0, v1, zo), v1 - v0)
    jamb((w1, v1, zo), (w1, v1, zi), v1 - v0)
    S.quad((w0, v0, zi), (w1, v0, zi), (w1, v0, zo), (w0, v0, zo), "stuff", names="PLASTER", decal=worn)
    for a, b, y in ((d0, d1, dr["h"]), (w0, w1, v1)):
        S.quad((a, y, zo), (b, y, zo), (b, y, zi), (a, y, zi), "stuff", names="PLASTER", dens=0.6, decal=worn)
    beam(S, (d0 - 0.10, dr["h"] + 0.055, zo + 0.012), (d1 + 0.13, dr["h"] + 0.040, zo + 0.014), (0.05, 0.12), tone="dark")       # lintel boards let into the render
    beam(S, (w0 - 0.11, v1 + 0.055, zo + 0.012), (w1 + 0.09, v1 + 0.065, zo + 0.012), (0.04, 0.10), tone="old")
    S.box(((w0 + w1) / 2 + 0.01, v0 - 0.012, zo + 0.045), (w1 - w0 + 0.16, 0.012, 0.15), "metal", rot=(16, 0, -1.6), j=0.006, paint=GREYP, amount=0.8)      # a tin sill, bent

    # door frame, threshold trodden hollow
    for x, k in ((d0 + 0.012, 0.010), (d1 - 0.012, -0.014)):
        beam(S, (x, 0, zo - 0.05), (x + k * 0.3, dr["h"], zo - 0.05), (0.07, 0.030), tone="grey", paint=TRIM, peel=0.66, nails=())
    S.box(((d0 + d1) / 2, 0.018, zo - 0.07), (d1 - d0, 0.034, 0.20), "wood", rot=(0, 0.6, 0), j=0.006, tone="dark", skip="-y")

    # the window: painted frame, a cross, four panes: one gone, one cracked from corner to corner, one mended with tape
    zf = zo - 0.055
    frame = dict(tone="grey", paint=TRIM, peel=0.55, nails=(), dens=1.1)
    xm, ym = (w0 + w1) / 2 + 0.02, v0 + (v1 - v0) * 0.60
    for a, b, t in (((w0 + 0.02, v0, zf), (w0 + 0.03, v1, zf), 0.05), ((w1 - 0.02, v0, zf), (w1 - 0.03, v1, zf), 0.05), ((w0, v0 + 0.02, zf), (w1, v0 + 0.015, zf), 0.05), ((w0, v1 - 0.02, zf), (w1, v1 - 0.03, zf), 0.05),
                    ((xm, v0, zf), (xm - 0.01, v1, zf), 0.034), ((w0, ym, zf), (w1, ym - 0.008, zf), 0.030)):
        beam(S, a, b, (0.040, t), **frame)

    def glass(kind, own):
        def f(c, rgb):
            w, h = c.w, c.h
            rgb = ramp(0.45 + 0.7 * (c.n(0.05, own) - 0.5) + 0.3 * (c.fine - 0.5), "GLASS_DIRTY CONCRETE_DARK SILICATE_DARK TILE_GREEN_GREY".split())
            dirt = ss(0.05, 0.0, c.edge + 0.05 * (c.n(0.04, own + 1) - 0.4)) + ss(0.62, 0.72, c.n(0.07, own + 2, 3)) + ss(h * 0.30, 0.0, h - c.v) * (c.n(0.05, own + 3) > 0.45)
            if kind == "shards":                               # only teeth in the putty
                a = np.arctan2(c.v - h * 0.48, c.u - w * 0.5)
                tooth = 0.030 + 0.075 * np.abs(np.modf(a * 1.75 + 0.35 * np.sin(a * 3))[0])
                on = c.edge < tooth
                rgb = mix(rgb, "WHITEWASH_LIGHT", (np.abs(c.edge - tooth) < 0.008) * 0.8)
                return rgb, on.astype(float)
            on = dirt > 0.55
            hit = (w * 0.62, h * 0.36)
            if kind == "cracked":
                ln = [[hit, (w * (0.5 + 0.8 * np.cos(q)), h * (0.5 + 0.8 * np.sin(q)))] for q in (0.3, 1.25, 2.2, 3.3, 4.1, 5.4)]
                ln += [[(hit[0] + 0.05 * np.cos(q), hit[1] + 0.05 * np.sin(q)) for q in np.arange(0.2, 4.6, 0.7)]]
                m = c.strokes(ln, 0.0075) > 0.4
                rgb = mix(rgb, "WHITEWASH_LIGHT", m * 0.9)
                on = on | m
            if kind == "taped":
                m = c.strokes([[(0, h * 0.78), (w * 0.45, h * 0.52), (w, h * 0.10)]], 0.020) > 0.4
                rgb = mix(rgb, ramp(c.fine, ["WALLPAPER_DARK", "WOOD", "DIRT"]), m * 1.0)
                on = on | m
            return rgb, on.astype(float)
        return f
    for x0, x1, y0, y1, kind, own in ((w0 + 0.04, xm - 0.015, v0 + 0.04, ym - 0.012, "cracked", 851), (xm + 0.015, w1 - 0.04, v0 + 0.04, ym - 0.012, "taped", 861), (w0 + 0.04, xm - 0.015, ym + 0.012, v1 - 0.045, "dirty", 871), (xm + 0.015, w1 - 0.04, ym + 0.012, v1 - 0.045, "shards", 881)):
        S.quad((x0, y1, zf), (x1, y1, zf), (x1, y0, zf), (x0, y0, zf), "stuff", layer="cut", names="GLASS_DIRTY", dens=1.7, dust=0, damp=0, dirt=0.4, decal=glass(kind, own))

    # the door hangs open past the corner, dropped on its hinges; its inside looks at the gate
    F(d0 - 0.015, zo + 0.050, 97, 0.035, 0, 2.0)
    sea = ("GLASS_BLOCK", "OIL_GREEN_LIGHT")
    leaf(S, 0.90, 1.94, ("grey", "old", "dark"), n=5, z_brace=False, paint=sea, peel=0.52)
    for a, b, t in (((-0.022, 0.33, -0.88), (-0.022, 0.31, -0.02), 0.11), ((-0.022, 1.62, -0.89), (-0.022, 1.60, -0.02), 0.11), ((-0.022, 0.40, -0.10), (-0.022, 1.54, -0.80), 0.10)):
        beam(S, a, b, (0.022, t), tone="old", paint=sea, peel=0.66)
    for y in (0.34, 1.58):
        hinge(S, -0.036, y, -0.02, -1)
    beam(S, (0.018, 0.98, -0.60), (0.018, 0.985, -1.03), (0.006, 0.045), "metal", amount=0.85)      # the hasp, on the side that was outside
    F(d1 + 0.075, zo + 0.030, 90)                              # and its lock, hung back on the staple by the door
    padlock(S, 0.0, 0.92, 0.0, 1.6, paint=("ALUMINIUM", "LEAD_GREY"))

    # bricks that stand out where the corner has lost its render
    old = "GUARD_BOOTS SOOT RUST FLOORBOARDS VARNISH DIRT"
    F(0, 0, 0)
    for i in range(11):
        y = 0.05 + 0.088 * i * (1.0 if i < 8 else 1.9)
        x, z = (W / 2 - 0.085 + r.uniform(0, 0.025), D / 2 - 0.045 + r.uniform(0, 0.022)) if i % 2 else (W / 2 - 0.045 + r.uniform(0, 0.025), D / 2 - 0.09 + r.uniform(0, 0.022))
        S.box((x, y, z), (0.25, 0.070, 0.12) if i % 2 else (0.12, 0.070, 0.25), "stuff", rot=(r.normal(0, 1.2), r.normal(0, 2.5), r.normal(0, 1)), names=old, j=0.007, dens=0.95, skip="-x-z")
    # what fell off it lies at its foot
    for i in range(12):
        a, q = r.uniform(-0.4, 2.3), r.uniform(0.05, 0.42)
        x, z = W / 2 + 0.24 + q * np.cos(a) * 0.55, D / 2 - 0.45 + (q * np.sin(a) - 0.1) * 0.9
        if i % 3:
            S.box((x, 0.035 + 0.055 * (i % 2) * (q < 0.25), z), (0.24 * r.uniform(0.5, 1), 0.065, 0.115), "stuff", rot=(r.uniform(-14, 14), r.uniform(0, 180), r.uniform(-14, 14)), names=old, j=0.008, dens=0.75)
        else:
            S.box((x, 0.03, z), (r.uniform(0.14, 0.30), 0.028, r.uniform(0.12, 0.22)), "stuff", rot=(r.uniform(-16, 16), r.uniform(0, 180), r.uniform(-16, 16)), names="CONCRETE_DARK WHITEWASH_DARK GLASS_BLOCK PLASTER", j=0.018, dens=0.75)
    S.box((W / 2 + 0.10, 0.27, 0.42), (0.030, 0.56, 0.44), "stuff", rot=(4, 0, 15), names="PLASTER", j=0.030, dens=0.8, decal=lambda c, rgb: shell(c, rgb) if c.face == "+x" else rgb)  # a whole plate of render, slid down and leaning

    # the plate
    F(0.60, D / 2 + 0.030, 0, 2.02, -3, -4.5)
    S.box((0, 0, 0), (0.50, 0.24, 0.008), "metal", j=0.005, dens=1.35, decal=plate, skip="-z")

    # ---- the roof: rafters that show their ends, tin laid on in four sheets, the last one lifted by the wind
    F(0, 0, 0)
    tilt = lambda z: Y(z)
    for x in (-1.18, -0.38, 0.42, 1.20):
        beam(S, (x, tilt(-D / 2 - 0.22) + 0.02, -D / 2 - 0.22), (x + r.normal(0, 0.02), tilt(D / 2 + 0.36) + 0.02 - 0.02 * abs(x), D / 2 + 0.36 + r.normal(0, 0.04)), (0.075, 0.05), tone=("dark", "old")[int(x > 0)], nails=(), dens=0.6)
    beam(S, (-W / 2 - 0.20, Y(D / 2 + 0.34) + 0.005, D / 2 + 0.36), (0.30, Y(D / 2 + 0.34) - 0.02, D / 2 + 0.37), (0.022, 0.14), tone="grey", paint=TRIM, peel=0.72)         # half of the fascia board is left
    beam(S, (0.42, Y(D / 2 + 0.34) - 0.03, D / 2 + 0.36), (W / 2 + 0.16, Y(D / 2 + 0.34) - 0.13, D / 2 + 0.38), (0.022, 0.13), tone="old")
    zb, zt = -D / 2 - 0.30, D / 2 + 0.46

    def sheet(x, w, skew, lift, slip, paint, amount, curl=0.0):
        n = int(w / 0.085) | 1
        g = []
        for i in range(5):                                     # row 0 = the high front edge
            t = i / 4
            z = zt + (zb - zt) * t + slip
            g.append([(x + w * (k / (n - 1) - 0.5) + skew * (z - 0.1), Y(z) + 0.062 + lift + 0.013 * (-1) ** k - 0.055 * np.sin(np.pi * t) * np.sin(np.pi * np.clip((x + W / 2) / W, 0, 1)) - 0.030 * (i == 0) * np.sin(k * 0.9 + x) ** 2 + curl * max(0, 1 - i * 0.55) * (k / (n - 1)) ** 2, z) for k in range(n)])
        S.grid(g, "metal", layer="cut", paint=paint, amount=amount, dens=0.62, decal=wavy, dust=0.5)
    sheet(-1.10, 0.86, 0.04, 0.000, 0.03, GREYP, 0.86)
    sheet(-0.36, 0.84, -0.03, 0.014, -0.06, ("PAINT_GREEN_FADED", "FENCE_GREY"), 0.70)
    sheet(0.40, 0.86, 0.03, 0.004, 0.07, GREYP, 0.84)
    sheet(1.12, 0.84, -0.05, 0.018, -0.02, GREYP, 0.90, 0.17)
    for x, z in ((-1.2, -0.9), (-0.75, 0.9), (0.10, 0.2), (0.55, -1.15), (1.0, 0.35)):
        F(x, z, r.uniform(0, 180), Y(z) + 0.115 - 0.03 * (abs(x) < 0.6))
        S.box((0, 0, 0), (0.25, 0.10, 0.12), "stuff", names=old, j=0.008, dens=0.7)
    F(0.75, -0.35, 6, Y(-0.35) + 0.10, -5)
    beam(S, (-0.75, 0, 0), (0.72, 0.03, 0.06), (0.07, 0.10), tone="dark", j=0.012, nails=())

    # the telephone comes in on an iron bracket with two china cups; its wire hangs over from the lamp post
    bx, bz = W / 2 + 0.02, D / 2 - 0.35
    F(0, 0, 0)
    S.tube([(bx - 0.03, 1.95, bz), (bx + 0.10, 2.02, bz), (bx + 0.16, 2.30, bz), (bx + 0.13, 2.92, bz + 0.03)], 0.014, 5, "metal", amount=0.9, dens=0.9)
    beam(S, (bx + 0.14, 2.78, bz - 0.20), (bx + 0.14, 2.81, bz + 0.24), (0.024, 0.030), "metal", amount=0.9)
    cups = []
    for dz, lost in ((-0.17, 0), (0.20, 1)):
        cups.append((bx + 0.14, 2.87, bz + dz))
        S.lathe((bx + 0.14, 2.80, bz + dz), [(0.012, 0), (0.038, 0.012), (0.034, 0.045), (0.022, 0.055), (0.030, 0.075), (0.016, 0.10)] if not lost else [(0.012, 0), (0.036, 0.012), (0.030, 0.035), (0.010, 0.040)], 7, "stuff", names="WHITEWASH_DARK PLASTER WHITEWASH_LIGHT", dens=1.3, dust=0)
    R = turn(0, cfg["ry"], 0)
    q = cfg["wire_to"]["at"]
    end = R.T @ A(q[0] - cfg["at"][0], q[1], q[2] - cfg["at"][1])
    a = A(*cups[0])
    S.tube([a + (end - a) * t - A(0, 0.42 * np.sin(np.pi * t), 0) for t in np.linspace(0, 1, 9)], 0.007, 3, "stuff", caps=False, names="COAL TAR", dens=0.3, dust=0)
    b = A(*cups[1])                                            # the second one tore off long ago
    S.tube([b, b + A(0.05, -0.20, 0.03), b + A(0.03, -0.75, 0.05), b + A(0.09, -1.15, 0.02), b + A(0.20, -1.32, 0.10)], 0.007, 3, "stuff", caps=False, names="COAL TAR", dens=0.4, dust=0)
    S.tube([a, (bx + 0.07, 2.60, bz - 0.12), (bx + 0.015, 2.05, bz - 0.10), (bx + 0.012, 1.30, bz - 0.30), (bx - 0.03, 1.10, bz - 0.34)], 0.007, 3, "stuff", caps=False, names="COAL TAR", dens=0.5, dust=0)
    walls = len(S.parts)

    # ---- inside
    F(0, 0, 0)

    def ceil(c, rgb):
        rgb = mix(rgb, ramp(0.5 + 0.7 * (c.n(0.3, 891, 3) - 0.5) + 0.2 * (c.fine - 0.5), ["SILICATE_DARK", "WHITEWASH_DARK", "PLASTER"]), (c.n((0.09, 1, 0.4), 892, 3) < 0.52) * 0.85)
        wet = c.n(0.5, 893, 3)
        rgb = mix(rgb, "WOOD", np.exp(-((wet - 0.60) / 0.022) ** 2) * 0.8)
        return mix(rgb, "TAR", ss(0.62, 0.72, wet) * 0.6)
    lo, hi = Y(-di) - 0.10, Y(di) - 0.10
    S.quad((-wi, hi, di), (wi, hi, di), (wi, lo, -di), (-wi, lo, -di), "boards", tones=("old", "dark", "grey"), width=0.17, rails=(), dens=0.62, damp=0, decal=ceil)
    e = 0.03                                                   # its upper side: without it the moon shines in between the tin and the wall
    S.quad((-W / 2 + e, lo + 0.015, -D / 2 + e), (W / 2 - e, lo + 0.015, -D / 2 + e), (W / 2 - e, hi + 0.015, D / 2 - e), (-W / 2 + e, hi + 0.015, D / 2 - e), "stuff", names="COAL SOOT", dens=0.06)

    def lino(c, rgb):
        """Floorboards painted brown once, walked bare from the door to the desk; mud carried in."""
        k = c.P[..., 0] / 0.15 + 0.04 * np.sin(c.P[..., 2] * 2)
        own = np.modf(np.abs(np.sin(np.floor(k) * 12.9) * 43.7))[0]
        grain = c.n((0.012, 1, 0.5), 901)
        bare = ramp(0.38 + 0.35 * (own - 0.5) + 0.55 * (grain - 0.5) + 0.12 * (c.fine - 0.5), "SOOT MORTAR_DARK DIRT CONCRETE_DARK SILICATE_DARK".split())
        paint = ramp(0.5 + 0.4 * (own - 0.5) + 0.5 * (c.n(0.2, 902) - 0.5) + 0.12 * (c.fine - 0.5), "GUARD_BOOTS WOOD_DARK FLOORBOARDS VARNISH".split())
        x, z = c.P[..., 0], c.P[..., 2]
        way = np.minimum(np.abs(x + 0.55 - 0.45 * ss(1.3, -0.6, z)), 9)
        on = c.n((0.08, 1, 0.2), 903, 3) + 0.35 * ss(0.25, 0.75, way) > 0.62
        rgb = np.where(on[..., None], paint, bare)
        rgb = mix(rgb, "NEAR_BLACK", ((k % 1) < 0.075) * 0.9)
        mud = ss(0.75, 0.0, np.hypot((x + 0.58) * 0.9, (z - 1.45) * 0.55) + 0.35 * (c.n(0.13, 904, 3) - 0.5))
        rgb = mix(rgb, ramp(c.fine, ["COAL", "MUD", "WOOD_DARK"]), mud * 0.85)
        return mix(rgb, "CINDER", ss(0.60, 0.8, c.n(0.10, 905, 3)) * 0.45)
    S.quad((-wi, 0.022, -di), (wi, 0.022, -di), (wi, 0.022, di), (-wi, 0.022, di), "stuff", names="DIRT", dens=0.85, damp=0, dust=0.5, decal=lino)
    F(-0.59, D / 2 + 0.75, 0)                                  # trodden mud from the door towards the path
    g_at = S.at.copy()

    def way(c, rgb):
        rgb = ramp(0.45 + 0.6 * (c.n(0.12, 911, 3) - 0.5) + 0.35 * (c.fine - 0.5), "COAL MUD GUARD_BOOTS WOOD_DARK DIRT".split())
        e = np.minimum(np.abs(np.abs(c.P[..., 0] - g_at[0]) - 0.62), 9) * np.sign(0.62 - np.abs(c.P[..., 0] - g_at[0]))
        e = np.minimum(e, D / 2 + 1.62 - c.P[..., 2])
        return rgb, (e + 0.42 * (c.n(0.17, 912, 3) - 0.56) > 0).astype(float)
    S.grid([[(-0.70 + 1.40 * k / 5, 0.026 + r.uniform(0, 0.010), -0.78 + 1.70 * i / 5) for k in range(6)] for i in range(6)], "stuff", layer="cut", names="MUD", dens=0.6, dust=0.2, damp=0.2, decal=way)

    # skirting, half gone
    F(0, 0, 0)
    beam(S, (-wi + 0.012, 0.07, -di), (-wi + 0.014, 0.075, 0.35), (0.018, 0.085), tone="brown", nails=(), dens=0.7)
    beam(S, (-wi, 0.07, -di + 0.012), (0.52, 0.062, -di + 0.014), (0.018, 0.085), tone="dark", nails=(), dens=0.7)

    # ---- the desk: a kitchen table's legs, a clerk's box of drawers; it stands against the right wall
    top = dk["top"]
    x0, x1 = dk["x"]
    z0, z1 = dk["z"]

    def veneer(c, rgb):
        rgb = mix(rgb, "COAL", (c.edge < 0.006) * 0.7)
        return handled(c, rgb, c.w / 2, c.h * 0.4, 0.13, 0.6)

    def desktop(c, rgb):
        if c.face != "+y":
            return rgb
        cloth = c.rect(0.03, 0.05, c.w - 0.03, c.h - 0.05, 0.012)             # a sheet of oilcloth tacked on, worn through where the elbows were
        skin = ramp(0.45 + 0.6 * (c.n(0.2, 921, 3) - 0.5) + 0.16 * (c.fine - 0.5), "OIL_GREEN_DARK GAS_BOTTLE_GREEN PAINT_GREEN_FADED".split())
        hole = c.n(0.14, 922, 3) + 0.28 * ss(0.20, 0.0, np.hypot((c.P[..., 0] - x0 - 0.08) * 0.8, c.P[..., 2] + 0.52)) > 0.64
        rgb = np.where(((cloth > 0.5) & ~hole)[..., None], skin, rgb)
        rgb = mix(rgb, "COAL", ((cloth > 0.5) & (c.edge < 0.062)) * 0.5)
        return rings(c, rgb, ((c.w * 0.42, c.h * 0.20), (c.w * 0.55, c.h * 0.27), (c.w * 0.30, c.h * 0.86)))
    S.box(((x0 + x1) / 2, top - 0.016, (z0 + z1) / 2), (x1 - x0, 0.032, z1 - z0), "wood", rot=(0, 0, 0), j=0.004, tone="varnish", damp=0, dens=1.25, decal=desktop)
    S.box(((x0 + x1) / 2 + 0.02, top - 0.032 - 0.085, (z0 + z1) / 2), (x1 - x0 - 0.05, 0.17, z1 - z0 - 0.06), "wood", tone="varnish", photo="worn_planks", damp=0, skip="+y+x", decal=veneer)
    for z, w, out in ((z0 + 0.32, 0.46, 0.0), (z1 - 0.31, 0.48, 0.055)):       # two drawers, one that no longer shuts
        S.box((x0 + 0.030 - out / 2, top - 0.118, z), (0.022 + out, 0.125, w), "wood", rot=(0, 1.2 * (out > 0), 0.8), tone="varnish", photo="worn_planks", damp=0, dens=1.2, decal=veneer, skip="+x")
        S.lathe((x0 + 0.018 - out, top - 0.115, z), [(0.008, 0), (0.008, 0.012), (0.017, 0.018), (0.015, 0.028), (0.004, 0.031)], 7, "metal", axis=(-1, 0, 0), paint=("GUARD_BRASS", "RUST"), amount=0.5, dens=1.8, damp=0)
    for x in (x0 + 0.055, x1 - 0.045):
        for z in (z0 + 0.06, z1 - 0.06):
            S.tube([(x + r.normal(0, 0.008), 0.02, z + r.normal(0, 0.012)), (x, 0.30, z), (x, top - 0.18, z)], [0.022, 0.027, 0.031], 6, "wood", tone="varnish", caps=False, dens=0.9)
    # a register lying open, a pencil, a tea glass, a tin with stubs
    F(x0 + 0.17, z0 + 0.30, 82, top + 0.004)

    def page(c, rgb):
        rgb = mix(rgb, "LEAD_GREY", ((c.v % 0.021) < 0.005) * (c.edge > 0.012) * 0.55)
        rgb = mix(rgb, "GUARD_OLD_COAT", ((c.v % 0.021) > 0.010) * (c.n((0.010, 9, 9), 931, 1) > 0.5) * (c.u < c.w * 0.72) * (c.v < c.h * 0.62) * 0.7 * (c.edge > 0.015))
        return mix(rgb, "WOOD", ss(0.55, 0.72, c.n(0.08, 932, 3)) * 0.5)
    for s in (-1, 1):
        S.grid([[(s * 0.004 + s * 0.145 * (k / 3 if s > 0 else 1 - k / 3), 0.012 + 0.020 * np.sin(np.pi * (k / 3 if s > 0 else 1 - k / 3)) ** 0.7 * (1 if s > 0 else 0.6), -0.105 + 0.21 * i) for k in range(4)] for i in range(2)], "paper", dens=1.7, damp=0, folds=0, decal=page)
    S.box((0, 0.005, 0), (0.315, 0.010, 0.225), "stuff", names="COAL OIL_GREEN_DARK GAS_BOTTLE_GREEN", j=0.003, dens=1.0, damp=0, skip="-y")
    S.tube([(0.03, 0.040, -0.05), (0.13, 0.034, 0.075)], 0.0045, 5, "wood", tone="varnish", dens=1.6, damp=0)
    F(x0 + 0.13, z1 - 0.13, 0, top)
    S.lathe((0, 0, 0), [(0.028, 0), (0.033, 0.055), (0.036, 0.105), (0.031, 0.105), (0.026, 0.030), (0.002, 0.030)], 9, "stuff", caps=False, names="GLASS_DIRTY CINDER GLASS_BLOCK", dens=1.8, damp=0, dust=0.3, decal=lambda c, rgb: mix(rgb, "WOOD_DARK", (c.v > c.h * 0.12) * (c.v < c.h * 0.32) * 0.7))
    S.tube([(0.010, 0.03, 0.0), (-0.035, 0.150, 0.012)], 0.0035, 4, "metal", paint=("ALUMINIUM", "LEAD_GREY"), amount=0.3, dens=1.6, damp=0)

    # the stool, pushed in crooked
    F(0.40, -0.95, 24)
    for a in (0.6, 2.2, 3.7, 5.3):
        S.tube([(0.150 * np.cos(a), 0.02, 0.150 * np.sin(a)), (0.105 * np.cos(a), 0.42, 0.105 * np.sin(a))], [0.015, 0.018], 5, "wood", tone="brown", dens=0.9)
    S.box((0, 0.432, 0), (0.31, 0.028, 0.30), "wood", rot=(1.0, 0, -1.6), j=0.010, tone="brown", paint=("GLASS_BLOCK", "OIL_GREEN_LIGHT"), peel=0.66, dens=1.2, damp=0)

    # ---- left wall: the key board, the calendar, a rain cape; everything a hand's width out of line
    F(-wi + 0.018, -0.55, 90, 1.50, 0, 1.8)                    # here +x is to the right along the wall (-z), +z into the room

    def keyboard(c, rgb):
        if c.face != "+z":
            return rgb
        rgb = mix(rgb, ramp(c.fine * 0.6 + 0.3, SEA), (c.n((0.10, 0.05, 0.10), 941, 3) < 0.27) * 0.55)
        for i in range(12):
            u, v = c.w * (0.085 + 0.166 * (i % 6)), c.h * (0.22 + 0.45 * (i // 6))
            rgb = mix(rgb, "MUD", c.disc(u, v + 0.05, 0.026) * (c.n(0.03, 942) > 0.42) * 0.6)    # rubbed dark by keys
            rgb = mix(rgb, "WHITEWASH_LIGHT", c.text(str(i + 1), u - 0.022, v - 0.052, 0.018, 0.006, i, 0.02) * (c.n(0.03, 943) < 0.6) * 0.9)
            rgb = mix(rgb, "COAL", c.disc(u, v, 0.007))
        return rgb
    kw, kh = 0.62, 0.36
    S.box((0, 0, 0), (kw, kh, 0.022), "wood", j=0.005, tone="dark", dens=1.5, damp=0, skip="-z", decal=keyboard)
    for i in range(12):
        x, y = kw * (0.085 + 0.166 * (i % 6) - 0.5), kh * (0.5 - 0.22 - 0.45 * (i // 6))
        S.tube([(x, y - 0.002, 0.008), (x + 0.002 * (i % 3), y + 0.004 - 0.018 * (i == 8), 0.036)], 0.0035, 4, "metal", dens=1.2, damp=0)
        if i in (1, 4, 6, 7, 11):                              # five keys nobody came back for
            q = r.uniform(-9, 9)
            key = dict(paint=(("ALUMINIUM", "LEAD_GREY"), ("GUARD_BRASS", "RUST"))[i % 2], amount=0.45, dens=1.6, damp=0)
            x2 = x + np.sin(np.radians(q)) * 0.1
            S.lathe((x, y - 0.016, 0.026), [(0.019, -0.002), (0.020, 0.003)], 7, "metal", axis=(0.15, 0, 1), **key)
            S.tube([(x, y - 0.028, 0.026), (x2, y - 0.105, 0.024)], 0.0058, 4, "metal", **key)
            S.box((x2 + 0.013, y - 0.094, 0.024), (0.026, 0.022, 0.006), "metal", **key)

    def month(c, rgb):
        """A tear-off calendar that stopped: the year is long gone, and so are most of its days."""
        w, h = c.w, c.h
        rgb = mix(rgb, ramp(c.fine, ["RUST", "SOOT"]), c.rect(0, 0, w, 0.10, 0.003) * 0.9)
        rgb = mix(rgb, "WHITEWASH_LIGHT", c.text("1988", 0.030, 0.020, 0.040, 0.010, 3, 0.02))
        rgb = mix(rgb, "TAR", c.text("26", 0.055, 0.130, 0.062, 0.016, 4, 0.012))
        rgb = mix(rgb, "TAR", c.text("АПР", 0.055, 0.245, 0.032, 0.009, 5, 0.02))
        rgb = mix(rgb, "WOOD", ss(0.50, 0.75, c.n(0.10, 951, 3)) * 0.55)
        e = (h - c.v) - 0.045 * c.n(0.03, 952, 2, True) - 0.05 * ss(w * 0.7, w, c.u)
        return rgb, (e > 0).astype(float)
    F(-wi + 0.010, 0.18, 90, 1.56, 0, -3.5)
    S.grid([[(-0.125 + 0.25 * k / 3, 0.18 - 0.36 * i / 3, 0.004 + 0.018 * (i == 3) * (k == 3) + 0.006 * (i == 3)) for k in range(4)] for i in range(4)], "paper", layer="cut", dens=1.8, damp=0, decal=month)
    S.tube([(0.0, 0.172, 0.0), (0.0, 0.178, 0.022)], 0.004, 4, "metal", dens=1.4, damp=0)

    def cape(c, rgb):
        rgb = mix(rgb, "COAL", ss(0.42, 0.25, c.n((0.05, 0.7, 0.05), 961)) * 0.55)
        rgb = mix(rgb, "MUD", ss(0.55, 0.0, c.h - c.v + 0.3 * (c.n(0.1, 962, 3) - 0.5)) * 0.6)
        u, v = np.abs(c.u / c.w - 0.5), c.v / c.h
        return rgb, ((u < 0.10 + 0.38 * ss(0.0, 0.30, v)) & (c.v < c.h - 0.10 * c.n((0.08, 9, 0.08), 963)) & (c.n(0.07, 964, 2) < 0.86)).astype(float)
    F(-wi + 0.03, 0.86, 90, 0)
    beam(S, (-0.26, 1.72, 0.0), (0.24, 1.70, 0.0), (0.020, 0.07), tone="old", dens=0.8)
    for x in (-0.16, 0.02, 0.17):
        S.tube([(x, 1.70, 0.0), (x, 1.69, 0.045), (x, 1.725, 0.06)], 0.005, 4, "metal", dens=1.1, damp=0)
    S.grid([[(0.02 + (k / 8 - 0.5) * 0.60, 1.70 - 1.15 * i / 5 - 0.05 * abs(k / 8 - 0.5) * (i == 0), 0.050 + 0.030 * (-1) ** k * (0.25 + 0.17 * i) + 0.012 * i) for k in range(9)] for i in range(6)], "cloth", layer="cut", names="SOOT GUARD_BATON GAS_BOTTLE_GREEN PAINT_GREEN_FADED DIRT", dens=0.95, damp=0, decal=cape)
    F(-0.93, 0.80, 25)                                         # rubber boots under it, one fallen over
    boot = dict(names="COAL TAR SOOT CINDER", dens=1.0, damp=0.4)
    S.tube([(0, 0.05, 0.0), (0, 0.18, -0.01), (0.012, 0.36, -0.015)], [0.046, 0.043, 0.055], 7, "stuff", caps=False, **boot)
    S.tube([(0, 0.058, -0.045), (0, 0.055, 0.07), (0, 0.045, 0.165)], [0.040, 0.047, 0.034], 7, "stuff", **boot)
    S.tube([(0.16, 0.055, 0.12), (0.20, 0.055, -0.02), (0.27, 0.060, -0.18)], [0.044, 0.042, 0.050], 7, "stuff", caps=False, **boot)
    S.tube([(0.15, 0.045, 0.10), (0.06, 0.045, 0.15)], [0.044, 0.032], 7, "stuff", **boot)

    # the bulb on its wire, a switch box by the door, the wire stapled across
    lx, ly, lz = cfg["lamp"]["at"]
    F(0, 0, 0)
    cy = Y(lz) - 0.10
    flex = dict(names="COAL TAR SOOT", dens=0.8, damp=0, caps=False)
    S.tube([(lx - 0.02, cy, lz), (lx + 0.006, (cy + ly) / 2, lz + 0.004), (lx, ly + 0.085, lz)], 0.0055, 4, "stuff", **flex)
    S.tube([(lx - 0.02, cy - 0.006, lz), (0.10, Y(0.7) - 0.115, 0.7), (0.12, Y(di) - 0.115, di - 0.012), (0.10, 1.42, di - 0.010)], 0.0055, 4, "stuff", **flex)
    S.lathe((lx, ly + 0.045, lz), [(0.019, 0), (0.021, 0.012), (0.019, 0.040), (0.008, 0.052)], 8, "stuff", names="COAL GUARD_BATON SOOT", dens=1.8, damp=0)
    S.box((0.10, 1.38, di - 0.018), (0.075, 0.075, 0.036), "stuff", names="COAL GUARD_BATON SOOT", rot=(0, 0, 5), dens=1.8, damp=0, skip="+z")
    S.piece("glow")                                            # the bulb: the only thing here that shines (tools/build_plots_guardhouse.gd)

    def bulb(c, rgb):
        rgb = ramp(1.0 - np.abs(c.v / c.h - 0.45) * 0.9 + 0.15 * (c.fine - 0.5), "VARNISH_LIGHT STRAW PAPER TEXT_PAPER".split())
        return mix(rgb, "WOOD", (c.n(0.012, 971) > 0.72) * 0.6)
    S.lathe((lx, ly, lz), [(0.004, -0.040), (0.022, -0.034), (0.031, -0.014), (0.028, 0.010), (0.016, 0.034), (0.014, 0.048)], 9, "stuff", caps=False, names="PAPER", dens=2.4, dust=0, dirt=0, damp=0, decal=bulb)
    S.piece("all")
    S.frame()

    # the footing has sunk at the gate corner: the shell leans that way, its walls have a belly; the lining, where the telephone and the map hang, stays plumb
    def push(x, y, z):
        far = np.clip(np.maximum(np.abs(x) - wi, np.abs(z) - di) / T, 0, 1.0)
        k = np.clip(y, 0, None) / 2.3
        roof = ss(Y(z) - 0.04, Y(z) + 0.03, y)                 # not the top of the lining: daylight would come in between it and the ceiling
        w = np.maximum(far, roof)
        belly = 0.028 * np.sin(np.pi * np.clip(y / 2.3, 0, 1))
        dx = 0.075 * k * k + belly * np.sin(1.9 * z + 0.6) + 0.012 * np.sin(4.1 * z + 2.7 * y)
        dz = 0.050 * k * k + belly * np.sin(2.1 * x + 0.4) + 0.012 * np.sin(3.7 * x + 3.1 * y)
        return dx * w, (-0.045 * ss(-1.0, 1.6, x + 0.5 * z) * k) * w, dz * w
    lean(S, n0, walls, push)


SETS = {"guardhouse": guardhouse}
