"""Paint for the buffer stops of depot 6 (#899): old dark paint gone grey and black with soot, chipped and rubbed, on steel.

Rust is an accent, not the colour of the thing: at the feet, in the seams and as a few thin runs under bolts, always the
dark browns (the torch pushes every rust tone towards orange).
c.P is the point on the straight, undented stop (depot_stops_shapes.py), so paint sits where it belongs on every stop; the
noise is moved per stop, so no two carry the same stain. Colours: palette names only.
"""
import numpy as np
from cellar_props_kit import mix, ramp, ss, n3
from depot_paint import seg

SHIFT = {"stop_a": (0.0, 0.0), "stop_b": (23.7, 5.1), "stop_c": (61.3, 12.9)}
STRIPES = {"stop_a": 0.68, "stop_b": 0.60, "stop_c": 0.55}          # how much of the warning stripes is still there
OLD_PAINT = {"stop_a": 0.56, "stop_b": 0.48, "stop_c": 0.50}
BOLTS = {                                                          # (x, y) from the middle, both sides alike
    "front": [(0.60, 1.42), (0.60, 1.20), (0.675, 1.42), (0.675, 1.20), (1.075, 1.40), (1.075, 1.22)],
    "back": [(0.60, 1.42), (0.60, 1.20), (1.075, 1.40), (1.075, 1.22)],
    "post": [(0.70, 0.97), (0.82, 0.97), (0.70, 0.17), (0.82, 0.17), (0.70, 0.60), (0.82, 0.60)],
}


def stop(c, tag, name, outline=None, mid=None, deep=False, **_):
    x, y, z = c.P[..., 0], c.P[..., 1], c.P[..., 2]
    Q = c.P + np.array([SHIFT[name][0], 0.0, SHIFT[name][1]])
    n = lambda cell, seed, o=2: n3(Q, cell, seed, o)
    ax, fine = np.abs(x), c.fine
    up, wall = c.N[..., 1], np.abs(c.N[..., 1]).mean() < 0.6
    edge = np.full(x.shape, 9.0)
    if outline is not None:
        pts = [tuple(p) for p in outline]
        edge = seg(c.u, c.v, pts + pts[:1])
    big, small, spot = n(0.42, 11), n(0.10, 12, 3), n(0.045, 13)

    # bare steel, black with soot and years of oil
    t = 0.48 + 0.55 * (big - 0.5) + 0.35 * (small - 0.5) + 0.20 * (fine - 0.5)
    rgb = ramp(t, ["COAL", "GUARD_COAT_DARK", "GUARD_COAT", "GUARD_COAT", "GUARD_OLD_COAT_DARK"])
    # what is left of the old grey paint, with a dark broken lip; the greys lean to blue because the torch is yellow: in its
    # light they come out neutral, a true grey would look like wood
    hold = 0.80 * n(0.30, 14, 3) + 0.20 * spot + 0.16 * ss(0.030, 0.0, edge) + 0.14 * ss(0.45, 0.10, y)
    keep = OLD_PAINT[name] - 0.20 * (tag in ("strut", "disc"))      # old rails nobody painted with care; a plate the wagons rubbed
    on = (hold < keep).astype(float)
    old = ramp(0.36 + 0.50 * (big - 0.5) + 0.60 * (small - 0.5) + 0.35 * (spot - 0.5) + 0.26 * (fine - 0.5), ["GUARD_COAT", "GUARD_OLD_COAT_DARK", "GLASS_DIRTY", "GUARD_OLD_COAT", "LEAD_GREY"])
    if tag == "front":
        old = stripes(old, x, y, n, name, small, fine)
    rgb = rgb * (1 - on[..., None]) + old * on[..., None]
    lip = np.clip(on - np.roll(on, 1, 0), 0, 1)
    rgb = mix(rgb, "GUARD_BOOTS", lip * 0.45)
    # rubbed to grey steel at the edges, in patches and not along every edge
    rub = ss(0.013, 0.003, edge) * (n(0.12, 16) > 0.50) * (fine > 0.25)
    rgb = mix(rgb, "LEAD_GREY", rub * 0.8)
    rgb = mix(rgb, "LEAD_GREY", (n((0.16, 0.012, 0.16), 17) > 0.82) * (fine > 0.35) * 0.5)          # scuffs

    if tag in ("disc", "disc_back", "disc_rim", "shank", "collar", "collar_face"):
        rgb = buffer(rgb, tag, x - np.sign(mid[0]) * abs(mid[0]), y - mid[1], z, n, small, spot, fine)

    # soot hangs in runs from the top of every upright face and gathers in the open back of the beam
    if wall:
        drip = ss(0.52, 0.72, n((0.09, 0.7, 0.09), 18)) * ss(0.95, 1.50, y + 0.15 * (big - 0.5))
        rgb = mix(rgb, "COAL", drip * 0.30)
    if deep:                                                       # inside the H soot sits in the corners
        rgb = mix(rgb, "COAL", 0.05 + 0.45 * ss(0.035, 0.0, edge + 0.03 * (small - 0.5)))
    if tag in ("back", "flange") and up.mean() < 0.5:
        rgb = mix(rgb, "COAL", 0.25 + 0.35 * big)

    rgb = rust(c, rgb, tag, ax, x, y, z, edge, n, small, spot, fine)
    rgb = bolts(c, rgb, tag, ax, y, z, mid, fine)
    if up.mean() > 0.6:                                            # dust and bird dirt lie on top
        rgb = mix(rgb, ramp(fine, ["CINDER", "MORTAR_DARK", "DIRT"]), ss(0.42, 0.62, n(0.13, 19, 3)) * (fine > 0.3) * 0.55)
    rgb = mix(rgb, "MUD", ss(0.26, 0.09, y - 0.12 * (small - 0.5)) * (spot > 0.42) * 0.55)              # splashed from the ground
    return rgb


def stripes(old, x, y, n, name, small, fine):
    """Slanted warning stripes, brushed on by hand long ago: dull yellow and black, whole in some places, gone in others."""
    s = (x + 0.82 * (y - 1.12) + 0.012 * (n(0.10, 21) - 0.5)) / 0.40 % 1.0
    yellow = ramp(0.60 + 0.6 * (n(0.19, 22) - 0.5) + 0.22 * (fine - 0.5), ["MUD", "CINDER", "WALLPAPER_DARK"])
    black = ramp(0.5 + 0.7 * (small - 0.5) + 0.2 * (fine - 0.5), ["COAL", "GUARD_COAT_DARK", "GUARD_HAT_TOP"])
    left = (0.72 * n(0.26, 23, 3) + 0.28 * n(0.05, 24) < STRIPES[name] + 0.05).astype(float)
    paint = np.where((s < 0.5)[..., None], yellow, black)
    film = 0.05 + 0.55 * ss(0.45, 0.80, n(0.23, 25, 3)) + 0.30 * ss(1.40, 1.50, y)                     # soot over it
    paint = mix(paint, "GUARD_HAT_TOP", film)
    return old * (1 - left[..., None]) + paint * left[..., None]


def buffer(rgb, tag, dx, dy, z, n, small, spot, fine):
    r = np.hypot(dx, dy) + 0.022 * (small - 0.5)
    grease = ramp(0.35 + 0.8 * (small - 0.5) + 0.25 * (fine - 0.5), ["NEAR_BLACK", "COAL", "GUARD_BATON", "GUARD_HAT_TOP"])
    if tag == "disc":
        worn = ramp(0.36 + 0.8 * (n(0.06, 31, 3) - 0.5) + 0.3 * (n((0.05, 0.010, 0.1), 32) - 0.5) + 0.3 * (fine - 0.5), ["GUARD_COAT", "GUARD_OLD_COAT_DARK", "GLASS_DIRTY", "GUARD_OLD_COAT"])
        m = ss(0.120, 0.070, r + 0.07 * (spot - 0.5) + 0.02 * (fine - 0.5))
        rgb = rgb * (1 - m[..., None]) + worn * m[..., None]
        g = ss(0.085, 0.105, r) * (r < 0.160 + 0.05 * (spot - 0.5))
        run = (np.abs(dx + 0.03) < 0.012 + 0.02 * (small - 0.4)) & (dy < -0.10)                        # it ran down once
        g = np.maximum(g, run)
        rgb = rgb * (1 - 0.9 * g[..., None]) + grease * 0.9 * g[..., None]
        return mix(rgb, "GUARD_OLD_COAT_DARK", ((r > 0.10) & (r < 0.15) & (spot > 0.74)) * 0.5)
    if tag == "shank":                                             # greased, with the bright rings its sliding left
        rgb = rgb * 0.25 + grease * 0.75
        return mix(rgb, "LEAD_GREY", (n((0.3, 0.3, 0.016), 33) > 0.68) * (fine > 0.3) * 0.6)
    if tag in ("disc_back", "collar_face"):
        m = ss(0.16, 0.09, r)
        rgb = rgb * (1 - 0.7 * m[..., None]) + grease * 0.7 * m[..., None]
    return rgb


def rust(c, rgb, tag, ax, x, y, z, edge, n, small, spot, fine):
    """Where water sits: how likely the steel has gone brown there, 0..1; hard edged, broken up by noise."""
    m = np.zeros(x.shape)
    near = lambda d, w: ss(w, 0.0, d)
    if tag in ("post", "strut"):
        m = np.maximum(m, 1.05 * ss(0.38, 0.09, y + 0.10 * (n(0.14, 41) - 0.5)))
    if tag == "post":
        m = np.maximum(m, 0.72 * near(np.abs(y - 1.11), 0.07))
    if tag == "strut":
        m = np.maximum(m, 0.66 * near(np.abs(z + 0.36), 0.05))
    if tag in ("gusset", "lip", "rim"):
        m = np.maximum(m, 0.60 * near(edge, 0.016))
    if tag == "front":
        m = np.maximum(m, 0.70 * near(y - 1.12, 0.035))
        m = np.maximum(m, 0.66 * near(np.abs(np.hypot(ax - 0.875, y - 1.32) - 0.145), 0.025))
    if tag == "back":
        m = np.maximum(m, 0.74 * near(y - 1.15, 0.05))
    if tag == "flange":
        m = np.maximum(m, 0.60 * near(np.abs(z + 0.03), 0.03))
    if tag == "collar":
        m = np.maximum(m, 0.70 * near(z, 0.025))
    if tag == "disc_rim":
        m = np.maximum(m, 0.52 * near(np.abs(z - 0.38), 0.03))
    gone = (m + 0.75 * (small - 0.5) + 0.35 * (spot - 0.5) > 0.60).astype(float)
    brown = ramp(0.55 + 0.8 * (small - 0.5) + 0.25 * (fine - 0.5), ["SOOT", "WOOD_DARK", "FLOORBOARDS", "RUST"])
    return rgb * (1 - 0.92 * gone[..., None]) + brown * 0.92 * gone[..., None]


def bolts(c, rgb, tag, ax, y, z, mid, fine):
    if tag == "collar_face":
        at = [(abs(mid[0]) + 0.112 * np.cos(a), mid[1] + 0.112 * np.sin(a)) for a in np.radians((45, 135, 225, 315))]
    elif tag == "gusset" and abs(c.N[0, 0, 2]) > 0.9:
        at = [(0.615, 1.075), (0.55, 1.115), (0.905, 1.075)]
    elif tag in BOLTS and abs(c.N[0, 0, 2]) > 0.9:
        at = BOLTS[tag]
    else:
        return rgb
    for i, (bx, by) in enumerate(at):
        for s in (-1, 1):
            r = np.random.default_rng(int(c.seed % 9973) * 7 + i * 2 + (s > 0))
            dx, dy = c.P[..., 0] * s - bx, y - by
            if np.abs(dx).min() > 0.03 or np.abs(dy).min() > 0.03:
                continue
            if tag != "collar_face" and r.random() < 0.5:          # a thin run; only some bolts weep
                ln = r.uniform(0.05, 0.17)
                w = r.uniform(0.005, 0.009)
                rgb = mix(rgb, "FLOORBOARDS", (np.abs(dx + 0.004 * np.sin(y * 60)) < w) * (dy < 0) * ss(-ln, -0.3 * ln, dy) * (fine > 0.15) * 0.85)
            d = np.hypot(dx, dy)
            rgb = mix(rgb, "COAL", (np.hypot(dx, dy + 0.004) < 0.020) * 0.85)
            rgb = mix(rgb, "GUARD_LENS_OFF", (d < 0.0135) * 0.9)
            rgb = mix(rgb, "LEAD_GREY", (np.hypot(dx * s + 0.004, dy - 0.005) < 0.006) * 0.8)
    return rgb
