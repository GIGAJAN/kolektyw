"""The paint of the station bar sample (#1123): walls, lino, ceiling, tin counter top, glass and everything written by hand.
Each function paints one whole surface by where it is in the room (metres, see data/bar/sample.json), so no stain comes back. Kit: cellar_props_kit.py.
"""
import numpy as np
import cellar_props_kit as kit
from cellar_props_kit import mix, ramp, ss

kit.LETTERS.update({
    "Ш": [[(.05, 1.4), (.05, 0), (.95, 0), (.95, 1.4)], [(.5, 1.4), (.5, 0)]], "Й": [[(.1, 1.4), (.1, 0), (.9, 1.4), (.9, 0)], [(.3, 1.72), (.5, 1.6), (.7, 1.72)]],
    "Ф": [[(.5, 1.5), (.5, -.1)], [(.5, 1.15), (.05, 1.0), (.05, .5), (.5, .35), (.95, .5), (.95, 1.0), (.5, 1.15)]], "!": [[(.3, 1.4), (.25, .4)], [(.24, .08), (.26, 0)]],
    "?": [[(.1, 1.1), (.3, 1.4), (.75, 1.35), (.8, 1.0), (.45, .7), (.45, .4)], [(.44, .08), (.46, 0)]]})


def write(c, s, u, v, size, width, seed=0, wob=0.05, tilt=0.0, narrow=1.0, up=False):
    """Hand lettering: (u, v) = top left, size = letter width. up: for skins that run bottom to top (bottles)."""
    r, lines, x = np.random.default_rng(seed), [], 0.0
    for ch in s:
        hop = r.normal(0, wob)
        for ln in kit.LETTERS[ch]:
            pts = []
            for a, b in ln:
                du, dv = (x + a + r.normal(0, wob)) * size * narrow, (1.4 - b + hop + r.normal(0, wob)) * size
                pts.append((u + du, v + (1.4 * size - dv if up else dv + du * tilt)))
            lines.append(pts)
        x += 0.6 if ch in " .-!" else 1.28
    return c.strokes(lines, width)


def lean(c, a, y, line, rise, back=None):
    """Like hang(), for a wall whose upper edge climbs along it: the picture is squeezed, the strokes are squeezed with it. back = the far end, when the wall is seen from its end."""
    du, h, draw = ((a if back is None else back - a) - c.u)[0, 0], c.h, c.strokes
    c.u, c.v = c.u + du, 2.6 - y

    def put(u, v):
        top = 2.6 + rise * (u if back is None else back - u)
        return u - du, (top - 2.6 + v) / (top - line) * h
    c.strokes = lambda lines, width: draw([[put(p, q) for p, q in ln] for ln in lines], width)


def hang(c, u, v):
    """From here on u and v mean the place on the whole surface, not in this one strip of it."""
    du, dv, draw = (u - c.u)[0, 0], (v - c.v)[0, 0], c.strokes
    c.u, c.v = c.u + du, c.v + dv
    c.strokes = lambda lines, width: draw([[(a - du, b - dv) for a, b in ln] for ln in lines], width)


def cracks(c, starts, width=0.004, step=0.05):
    """Crooked cracks. starts = (u, v, direction in degrees, length)."""
    lines, r = [], np.random.default_rng(c.seed)
    for u, v, a, L in starts:
        a, pts = np.radians(a), [(u, v)]
        for _ in range(int(L / step)):
            a += r.normal(0, 0.38)
            u, v = u + np.cos(a) * step, v + np.sin(a) * step
            pts.append((u, v))
            if r.random() < 0.13:
                b = a + r.choice([-1, 1]) * 0.9
                lines.append([(u, v), (u + np.cos(b) * 0.07, v + np.sin(b) * 0.07), (u + np.cos(b + .4) * 0.13, v + np.sin(b + .4) * 0.13)])
        lines.append(pts)
    return c.strokes(lines, width)


def spot(a, b, a0, b0, ra, rb):
    """1 in the middle of an oval, 0 at its rim and beyond."""
    return np.clip(1 - np.hypot((a - a0) / ra, (b - b0) / rb), 0, 1)


# ================================================================ the room

def grease(c, rgb, fat, mid):
    """Where heads, hands and wet coats touch the whitewash: no round blot but many rubs on top of each other, with a ragged rim."""
    f = fat ** 0.7 + 0.9 * (mid - 0.5) + 0.35 * (c.n((0.05, 0.02, 0.05), 28, 2) - 0.5)
    rgb = mix(rgb, "WALLPAPER_DARK", ss(0.25, 0.60, f) * 0.35)
    return mix(rgb, "WOOD", ss(0.50, 0.85, f + 0.2 * (c.fine - 0.5)) * 0.40)


def wall(c, side="north", line=1.20, span=(0, 4), rise=0.0, top=2.6, **_):
    """Whitewash over the panelling, turned yellow by thirty years of cigarettes, darker towards the ceiling. line = where the panelling ends.
    rise = how fast the ceiling climbs along a side wall, top = how high it is at a wall as wide as the room. v counts down from 2.6 m, the lowest ceiling."""
    y, a = c.P[..., 1], c.P[..., 0] if side in ("north", "south") else c.P[..., 2]
    if rise:
        lean(c, a, y, line, rise, span[1] if side == "west" else None)
    else:
        hang(c, a if side in ("north", "east") else 4 - a if side == "south" else span[1] - a, 2.6 - y)
    over = top - 2.6 + (rise * a if rise else 0.0)                       # how much higher than 2.6 the ceiling is here
    ys = line + (y - line) * (2.6 - line) / (2.6 + over - line)
    big, mid, ph = c.n(0.75, 11, 3), c.n(0.16, 12, 3), np.clip(c.photo("worn_plaster_wall", 1.7, along=False), -1.4, 1.4)
    k = {"north": 0, "east": 1, "south": 2, "west": 3}[side]
    # whitewash: smoke gathers under the ceiling
    smoke = ss(line, 2.6, ys + 0.30 * (big - 0.5))
    t = 0.86 + 0.50 * (big - 0.5) + 0.20 * (mid - 0.5) + 0.07 * ph + 0.09 * (c.fine - 0.5) - 0.62 * smoke
    up = ramp(t, "MORTAR_DARK WOOD WALLPAPER_DARK WHITEWASH_DARK SILICATE_LIGHT WHITEWASH_LIGHT".split())
    runs = ss(0.60, 0.80, c.n((0.05, 1.3, 0.05), 13, 2)) * ss(line + 0.1, 2.5, ys)           # tar that ran down when the steam came
    up = mix(up, "WOOD", runs * 0.55)
    # where it was knocked and rubbed
    rgb = up
    worn = c.n(0.13, 21 + k, 3) * 0.62 + 0.30 * c.n(0.6, 31 + k, 2)
    if side == "east":
        worn += 0.52 * spot(a, y, 2.50, 1.36, 0.62, 0.34)                        # shoulders at the telephone
        scr = [[(u, v + 0.02 * np.sin(u * 9)), (u + L, v + 0.015)] for u, v, L in ((0.3, 1.95, .55), (0.5, 2.02, .8), (0.75, 1.88, .5), (1.2, 2.10, .5), (0.2, 2.16, .35))]
        worn = np.maximum(worn, 0.9 * c.strokes(scr, 0.012) * (c.fine > 0.2))
        greasy = spot(a, y, 2.50, 1.38, 0.85, 0.52)
        rgb = mix(rgb, "WOOD_DARK", ss(0.05, 0.6, greasy + 0.25 * (mid - 0.5)) * 0.62)
    r = np.random.default_rng(300 + k)
    ln = [[(u, v), (u + L, v + r.normal(0, .02)), (u + L * 1.5, v + r.normal(0, .03))] for u, v, L in zip(r.uniform(.1, 3.7, 34), 2.6 - np.abs(r.normal(.78, .22, 34)), r.uniform(.03, .16, 34))]
    more = int((span[1] - span[0] - 4) * 8)
    ln += [[(u, v), (u + L, v + r.normal(0, .02))] for u, v, L in zip(r.uniform(*((-4.9, 0) if side == "north" else (4, span[1] - span[0])), more), 2.6 - np.abs(r.normal(.78, .22, more)), r.uniform(.03, .16, more))]
    knock = c.strokes(ln, 0.006) * (c.fine > 0.25)                        # chair backs, crates, belt buckles
    rgb = mix(rgb, "WHITEWASH_DARK", np.roll(knock, 2, 0) * 0.5)
    rgb = mix(rgb, "TAR", knock * 0.7)
    worn = worn + 0.16 * (c.n(0.04, 26 + k, 2) > 0.72) * ss(0.35, 0.6, big)      # small chips, in flocks
    bare = worn > 0.735
    under = ramp(0.55 + 0.6 * (mid - 0.5) + 0.12 * ph + 0.2 * (c.fine - 0.5), "SILICATE_DARK WHITEWASH_DARK SILICATE_LIGHT PLASTER".split())
    rgb = np.where(bare[..., None], under, rgb)
    lip = bare & ~np.roll(bare, 3, 0)
    rgb = mix(rgb, "MORTAR_DARK", lip * 0.45)
    # plaster gone, bricks showing
    hole = worn + 0.10 * (c.n(0.05, 25, 2) - 0.5) > (0.93 if side == "east" else 0.90)
    row = np.floor(y / 0.078)
    along = (a + 0.125 * (row % 2)) % 0.25
    joint = (y % 0.078 < 0.012) | (along < 0.012)
    own = kit._hash(np.floor((a + 0.125 * (row % 2)) / 0.25), row, row * 0, 7)
    br = ramp(0.25 + 0.6 * own + 0.4 * (mid - 0.5) + 0.2 * (c.fine - 0.5), "BRICK_SOOT BRICK_DARK BRICK_RED BRICK_LIGHT".split())
    br = np.where(joint[..., None], kit.col("MORTAR_DARK"), br)
    rgb = np.where(hole[..., None], br, rgb)
    rgb = mix(rgb, "SOOT", (hole & ~np.roll(hole, 5, 0)) * 0.8)
    # cracks and what hung here once
    cr = {"north": [(3.35, 0.0, 95, 1.0), (0.0, 0.62, 20, 0.7), (2.9, 1.25, 160, 0.5), (-1.9, 0.0, 80, 0.7), (-4.2, 0.35, 15, 1.1)], "east": [(3.3, 0.0, 100, 1.2), (0.9, 0.0, 70, 0.8), (5.3, 0.0, 110, 0.9), (4.6, 1.1, 10, 0.8)],
          "south": [(1.1, 0.0, 80, 1.3), (2.9, 1.3, 40, 0.8), (6.1, 0.55, -50, 0.7), (7.0, 0.55, 200, 0.5), (8.4, 0.0, 85, 0.9)], "west": [(5.1, 0.0, 95, 1.1), (2.9, 0.9, 20, 0.9), (1.7, 0.0, 70, 0.8)]}[side]
    up = lambda u: top - 2.6 + rise * (span[1] - u if side == "west" else u)
    cr = [(u, v - up(u), q, L + up(u)) if v == 0.0 else (u, v, q, L) for u, v, q, L in cr]      # those that begin at the ceiling
    ln = cracks(c, cr, 0.0055)
    rgb = mix(rgb, "WHITEWASH_LIGHT", np.roll(ln, (2, 2), (0, 1)) * 0.25)
    rgb = mix(rgb, "TAR", ln * 0.85)
    if side == "north":                                            # a calendar hung here until the end of its year
        g = c.rect(1.95, 0.24, 2.38, 0.66, 0.006)
        rgb = mix(rgb, "WHITEWASH_LIGHT", g * 0.34)
        rgb = mix(rgb, "TAR", c.disc(2.16, 0.215, 0.008))
        fat = spot(a, y, 0.95, 0.95, 0.9, 0.6)                       # the barman's back
        rgb = mix(rgb, "WOOD_DARK", ss(0.1, 0.8, fat + 0.4 * (mid - 0.5)) * 0.5)
        splash = ss(0.73, 0.80, c.n(0.045, 27, 2)) * spot(a, y, 2.5, 0.9, 0.7, 0.6)
        rgb = mix(rgb, "RUST", (splash > 0.12) * 0.55)
        g = c.rect(-3.62, 0.50, -2.72, 1.12, 0.006)                  # a mirror hung here; the nail and its long scratch stayed
        rgb = mix(rgb, "WHITEWASH_LIGHT", g * 0.30)
        rgb = mix(rgb, "WOOD_DARK", (g - c.rect(-3.605, 0.515, -2.735, 1.105, 0.006)) * 0.5)
        rgb = mix(rgb, "TAR", np.maximum(c.disc(-3.17, 0.47, 0.009), c.strokes([[(-3.02, 0.80), (-2.95, 1.02), (-2.93, 1.30)]], 0.006)))
        fat = spot(a, y, -1.6, 1.42, 0.55, 0.30)                      # heads leant back here for thirty years
        rgb = grease(c, rgb, fat, mid)
    if side == "south":                                           # hands round the door, soot over the radiator
        fat = np.maximum(spot(a, y, -1.92, 1.42, 0.32, 0.45), 0.8 * spot(a, y, -3.2, 1.5, 0.30, 0.45))
        rgb = grease(c, rgb, fat, mid)
    if side == "west":                                             # a pipe leaks upstairs
        d = np.hypot((a - 0.9) / 0.8, (y - 2.6 - over) / 0.75) + 0.35 * (big - 0.5)
        rgb = mix(rgb, "WOOD", ss(0.95, 0.5, d) * 0.4)
        rgb = mix(rgb, "WOOD_DARK", (np.abs(d - 0.93) < 0.022) * 0.7)
        rgb = mix(rgb, "WOOD_DARK", (np.abs(d - 0.66) < 0.016) * 0.5)
        fat = np.maximum(spot(a, y, 5.6, 1.55, 0.62, 0.42), 0.8 * spot(a, y, 3.9, 1.38, 0.5, 0.26))        # wet coats; heads
        rgb = grease(c, rgb, fat, mid)
    corner = np.minimum(a - span[0], span[1] - a)
    return mix(rgb, "MUD", ss(0.55, 0.0, corner + 0.25 * (big - 0.5)) * 0.42)


#        where people go: door to counter by the two gaps, to the tables, to the window
WAYS = (((-2.55, 6.4), (-2.50, 5.3), (-2.35, 3.9), (-1.35, 2.95), (0.15, 2.45), (1.30, 1.85)), ((-2.50, 5.5), (-1.0, 5.35), (0.30, 5.0), (0.45, 3.4), (1.10, 2.2)),
        ((-2.40, 4.1), (-2.75, 2.7), (-2.95, 1.5)), ((-2.45, 4.6), (-3.3, 4.9), (-4.1, 5.35)), ((0.35, 5.3), (1.6, 5.75), (3.1, 5.8)), ((3.45, 2.4), (3.35, 4.0), (3.2, 5.4)))
WORN = (0.80, 0.52, 0.40, 0.38, 0.46, 0.40)


def way(x, z, pts):
    """Metres from a crooked line."""
    d = np.full(x.shape, 9.0)
    for (a, b), (e, f) in zip(pts, pts[1:]):
        k = np.clip(((x - a) * (e - a) + (z - b) * (f - b)) / ((e - a) ** 2 + (f - b) ** 2), 0, 1)
        d = np.minimum(d, np.hypot(x - a - k * (e - a), z - b - k * (f - b)))
    return d


def lino(c, cfg, **_):
    """Patterned lino, walked through down to its backing and then to the boards: along the counter, from the door, round the tables. Dirt lies where nobody walks."""
    x, z = c.P[..., 0], c.P[..., 2]
    hang(c, x, z)
    big, mid = c.n(0.7, 41, 3), c.n(0.14, 42, 3)
    s = 0.20
    i, j = np.floor(x / s), np.floor(z / s)
    fx, fz = np.abs((x % s) / s - 0.5), np.abs((z % s) / s - 0.5)
    dia = fx + fz
    t = 0.50 + 0.6 * (big - 0.5) + 0.25 * (mid - 0.5) + 0.14 * (c.fine - 0.5)
    ground = ramp(t, "SOOT BRICK_SOOT BRICK_SOOT RUST".split())
    pale = ramp(t, "WOOD_DARK WOOD WALLPAPER_DARK WALLPAPER".split())
    pat = (dia < 0.30) | ((i + j) % 2 == 0) & (dia > 0.60)
    rgb = np.where(pat[..., None], pale, ground)
    rgb = mix(rgb, "MUD", ((np.abs(dia - 0.30) < 0.035) | (np.maximum(fx, fz) > 0.485)) * 0.6)
    # where people stand and where the barman walks
    walk = ss(0.50, 0.0, np.abs(z - 1.76)) * ss(-0.3, 0.5, x) * ss(3.7, 2.8, x)
    walk = np.maximum(walk, 0.92 * ss(0.38, 0.0, np.abs(x - 3.52)) * ss(0.15, 0.5, z) * ss(3.0, 1.7, z))
    walk = np.maximum(walk, 0.95 * ss(0.40, 0.0, np.abs(z - 0.50)) * ss(0.3, 0.8, x))
    walk = np.maximum(walk, 0.72 * spot(x, z, 3.45, 2.45, 0.75, 0.8) ** 0.5)
    drift = 0.35 * (c.n(0.5, 46, 2) - 0.5)
    for pts, k in zip(WAYS, WORN):
        walk = np.maximum(walk, k * ss(0.50, 0.04, way(x, z, pts) + drift))
    walk = np.maximum(walk, 0.95 * spot(x, z, -2.52, 6.0, 0.75, 0.75) ** 0.5)                 # wet boots at the door
    for q in cfg.get("chairs", ()):                                # feet under every chair, and the chair pushed back a thousand times
        if "x" in q:
            t = cfg["tables"][q["table"]]["at"]
            du, dv = np.sign(np.round(q["x"] - t[0], 1)), np.sign(np.round(q["z"] - t[1], 1))
            walk = np.maximum(walk, 0.80 * spot(x, z, q["x"] + 0.10 * du, q["z"] + 0.10 * dv, 0.30 + 0.14 * abs(du), 0.30 + 0.14 * abs(dv)) ** 0.6)
    w = walk * 0.62 + 0.52 * c.n(0.42, 43, 3) + 0.10 * c.n(0.06, 44, 2) - 0.10
    rgb = mix(rgb, "MORTAR_DARK", 0.22 + 0.5 * np.clip(big - 0.35, 0, 1))                      # years of mop water: no colour here is fresh
    rgb = mix(rgb, ramp(0.5 + 0.7 * (mid - 0.5) + 0.2 * (c.fine - 0.5), "WOOD_DARK WOOD WALLPAPER_DARK".split()), ss(0.28, 0.62, w) * 0.80)       # the pattern walked off
    back = w > 0.655
    jute = ramp(0.45 + 0.8 * (mid - 0.5) + 0.12 * np.sin(x * 500) * np.sin(z * 500) + 0.3 * (c.fine - 0.5), "SOOT LOCUST_POD WOOD DIRT".split())
    rgb = np.where(back[..., None], jute, rgb)
    bare = w > 0.79
    bw = 0.115
    n = np.floor(z / bw)
    own = kit._hash(n, n * 0, n * 0, 5)
    grain = c.n((0.35, 1, 0.010), 45, 2)
    board = ramp(0.25 + 0.4 * own + 0.55 * (grain - 0.5) + 0.35 * (mid - 0.5) + 0.12 * (c.fine - 0.5), "TAR WOOD_DARK FLOORBOARDS WOOD VARNISH".split())
    gap = (z % bw < 0.008) | (np.abs((x - 0.6 - 2.3 * own + 1.55) % 3.1 - 1.55) < 0.004)
    rgb = np.where(bare[..., None], np.where(gap[..., None], kit.col("COAL"), board), rgb)
    for m in (back, bare):                                         # the torn edge: a dark step and a pale lip
        rgb = mix(rgb, "TAR", (m & ~np.roll(m, 3, 0)) * (0.85 if m is bare else 0.35) * (mid > 0.38))
        rgb = mix(rgb, "WALLPAPER", (~m & np.roll(m, 2, 0)) * 0.25)
    seam = np.abs(x - 2.32 - 0.004 * np.sin(z * 11))                 # strips of lino, laid side by side; two of the seams under a nailed tin lath
    lath = (seam < 0.017) & (z > 2.05) & (z < 4.62)
    other = np.minimum(np.abs(x + 2.95 - 0.006 * np.sin(z * 7)), np.abs(x - 0.22 - 0.005 * np.sin(z * 5)))
    lath2 = (np.abs(x + 2.95 - 0.006 * np.sin(z * 7)) < 0.017) & (z > 0.4) & (z < 3.1)
    rgb = mix(rgb, "COAL", ((other < 0.007) & ~bare) * 0.9)
    rgb = mix(rgb, "WALLPAPER", ((other > 0.007) & (other < 0.030) & (c.n(0.3, 47, 2) > 0.55) & ~back) * 0.4)      # its lip curls
    seam, lath = np.where(lath2, other, seam), lath | lath2
    rgb = np.where(lath[..., None], kit.rust(c, 0.10), rgb)
    rgb = mix(rgb, "ALUMINIUM", (lath & (seam < 0.007) & (mid > 0.40)) * 0.6)
    rgb = mix(rgb, "COAL", lath * ((z % 0.23) < 0.014) * (seam < 0.007) * 0.9)
    rgb = mix(rgb, "COAL", ((seam < 0.007) & ~lath & ~bare) * 0.9)
    still = 1 - ss(0.05, 0.45, walk)
    rgb = mix(rgb, "MUD", still * ss(0.38, 0.66, big * 0.5 + mid * 0.5) * 0.55)
    wallside = np.minimum(np.minimum(x + 5, 4 - x), np.minimum(z, 6.5 - z))
    rgb = mix(rgb, "TAR", ss(0.22, 0.0, wallside + 0.12 * (mid - 0.5)) * 0.65)
    r = np.random.default_rng(77)
    heel = [[(u, v), (u + r.normal(0, .06), v + r.normal(0, .025)), (u + r.normal(0, .10), v + r.normal(0, .05))] for u, v in zip(r.uniform(-4.4, 3.7, 130), r.uniform(1.0, 6.3, 130))]
    rgb = mix(rgb, "COAL", c.strokes(heel, 0.010) * (c.fine > 0.25) * 0.7)
    for u, v, q in ((2.75, 2.35, 0.17), (0.62, 2.62, 0.24), (1.9, 1.95, 0.12), (-0.62, 4.75, 0.20), (-3.2, 3.55, 0.15), (2.35, 5.15, 0.13), (-1.05, 1.9, 0.10)):    # spilt beer, dried
        d = np.hypot(c.u - u, (c.v - v) * 1.35) + 0.12 * (mid - 0.5)
        rgb = mix(rgb, "SOOT", ss(q, q - 0.03, d) * 0.35)
        rgb = mix(rgb, "SOOT", (np.abs(d - q) < 0.008) * 0.8)
    for u, v in zip(np.r_[r.uniform(.5, 3.1, 26), r.uniform(-4.6, 3.6, 40)], np.r_[r.normal(1.64, .10, 26), r.uniform(.8, 6.2, 40)]):              # butts trodden out
        rgb = mix(rgb, "COAL", (np.hypot(c.u - u, (c.v - v) * 1.6) < r.uniform(.006, .015)) * 0.85)
    return rgb


def ceiling(c, lamps=((1.7, 1.5),), **_):
    """Whitewash cooked brown by smoke, blackest over the bulb, flaking off in scales."""
    x, z = c.P[..., 0], c.P[..., 2]
    hang(c, x, 4 - z)
    big, mid = c.n(0.8, 61, 3), c.n(0.13, 62, 3)
    d = np.minimum(np.hypot(x - lamps[0][0], z - lamps[0][1]), np.hypot(x - lamps[1][0], z - lamps[1][1]) + 0.22)
    t = 0.58 + 0.6 * (big - 0.5) + 0.2 * (mid - 0.5) + 0.10 * (c.fine - 0.5) - 0.34 * ss(1.3, 0.1, d + 0.5 * (big - 0.5)) + 0.05 * c.photo("worn_plaster_wall", 1.9, along=False)
    rgb = ramp(t, "SOOT WOOD_DARK WOOD WALLPAPER_DARK WALLPAPER WALLPAPER_LIGHT".split())
    rgb = mix(rgb, "SOOT", ss(0.34, 0.05, d + 0.12 * (mid - 0.5)) * 0.8)
    q = np.hypot((x - 3.25) / 1.1, z - 0.75) + 0.30 * (big - 0.5) + 0.08 * (mid - 0.5)         # water from upstairs, dried in rings
    q = np.minimum(q, np.hypot(x + 4.7, (z - 0.9) / 1.3) * 0.8 + 0.30 * (big - 0.5) + 0.08 * (mid - 0.5))      # and down the west wall
    rgb = mix(rgb, "WALLPAPER_LIGHT", ss(0.52, 0.30, q) * 0.35)
    for e, k in ((0.55, .85), (0.41, .6), (0.30, .4)):
        rgb = mix(rgb, "RUST", (np.abs(q - e) < 0.012) * k)
    joint = np.minimum(np.abs(z - 2.72 - 0.003 * np.sin(x * 9)), np.abs(z - 5.11 - 0.004 * np.sin(x * 7)))      # three ceiling slabs
    rgb = mix(rgb, "TAR", (joint < 0.007) * 0.85)
    flake = c.n(0.10, 63, 3) + 0.22 * ss(0.30, 0.0, joint) + 0.22 * ss(0.5, 0.2, q) > 0.80
    under = ramp(0.5 + 0.8 * (mid - 0.5) + 0.2 * (c.fine - 0.5), "CONCRETE_DARK CONCRETE CONCRETE_LIGHT".split())
    rgb = np.where(flake[..., None], under, rgb)
    rgb = mix(rgb, "TAR", (flake & ~np.roll(flake, 3, 0)) * 0.7)
    rgb = mix(rgb, "TAR", cracks(c, [(1.7, 2.5, -80, 1.3), (0.3, 1.0, 30, 0.8), (3.6, 3.4, 200, 0.9), (-1.2, 1.28, 250, 1.4), (-3.4, 3.0, 40, 1.1), (-4.0, -1.1, 20, 1.6), (1.2, -1.0, -60, 1.0)], 0.006) * 0.8)
    return mix(rgb, "SOOT", ss(0.5, 0.0, np.minimum(np.minimum(x + 5, 4 - x), np.minimum(z, 6.5 - z)) + 0.3 * (big - 0.5)) * 0.5)


# ================================================================ the counter

RINGS = ((0.52, 1.20, .036), (0.70, 1.33, .035), (0.755, 1.305, .035), (1.52, 1.31, .036), (1.62, 1.05, .034), (1.95, 1.30, .036), (2.02, 1.27, .036), (1.985, 1.33, .036),
         (2.72, 1.28, .035), (2.90, 1.18, .035), (1.05, 1.02, .045), (0.36, 1.02, .034), (2.60, 1.36, .035))
ELBOWS = ((0.55, .16), (0.98, .24), (1.36, .16), (1.98, .22), (2.72, .18))


def tin(c, **_):
    """Galvanised tin hammered over the boards: grey and greasy in the middle, rubbed bright along the edge, brightest under the elbows."""
    x, y, z = c.P[..., 0], c.P[..., 1], c.P[..., 2]
    big, mid, small = c.n(0.40, 71, 3), c.n(0.09, 72, 3), c.n(0.022, 73, 2)
    front = np.where(z > 1.44, 1.45 + (1.03 - y), z)                     # goes on over the edge
    t = 0.47 + 0.55 * (big - 0.5) + 0.34 * (mid - 0.5) + 0.20 * (small - 0.5) + 0.12 * (c.fine - 0.5)
    rgb = ramp(t, "TAR CINDER CONCRETE_DARK FENCE_GREY LEAD_GREY SILICATE".split())
    rgb = mix(rgb, "WOOD", ss(0.52, 0.76, c.n(0.22, 74, 3)) * 0.55)       # tea, beer, years
    rub = ss(1.33, 1.43, front) * (0.40 + 0.35 * big)
    for e, w in ELBOWS:
        rub = np.maximum(rub, 1.15 * spot(x, front, e, 1.43, w, 0.15 + 0.03 * np.sin(x * 23)) ** 0.7)
    rub = rub + 0.34 * (small - 0.5) + 0.30 * (mid - 0.5)
    rgb = mix(rgb, "ALUMINIUM", ss(0.42, 0.72, rub) * 0.72)
    rgb = mix(rgb, "ALUMINIUM_LIGHT", ss(0.90, 1.12, rub) * 0.7)
    rgb = mix(rgb, "SOOT", ss(0.045, 0.0, z - 0.905 + 0.04 * (mid - 0.5)) * 0.8)       # nobody wipes behind there
    r = np.random.default_rng(5)
    ln = [[(u, v), (u + L * np.cos(q), v + L * np.sin(q))] for u, v, L, q in zip(r.uniform(0, c.w, 46), r.uniform(.03, .52, 46), r.uniform(.03, .20, 46), r.normal(0.2, 0.8, 46))]
    sc = c.strokes(ln, 0.0026)
    rgb = mix(rgb, "ALUMINIUM", sc * (c.fine > 0.35) * 0.55)
    ln = [[(u, v), (u + r.normal(0, .05), v + r.normal(0, .02))] for u, v in zip(r.uniform(0, c.w, 16), r.uniform(.06, .5, 16))]
    rgb = mix(rgb, "TAR", c.strokes(ln, 0.0030) * 0.75)
    for u, v, q in RINGS:                                            # rings of glasses, none of them whole
        d = np.hypot(x - u, z - v) + 0.004 * (small - 0.5)
        ang = np.arctan2(z - v, x - u)
        part = np.sin(ang * 1.5 + u * 40) + 0.8 * (mid - 0.5) * 2 > -0.55
        rgb = mix(rgb, "MUD", (np.abs(d - q) < 0.0032) * part * (y > 1.03) * 0.85)
        rgb = mix(rgb, "WOOD_DARK", ss(q, q * 0.6, d) * (y > 1.03) * 0.22)
    for u, v in ((0.83, 1.418), (1.30, 1.425), (1.71, 1.405), (2.21, 1.42), (2.45, 1.41), (1.12, 1.40)):    # cigarettes left on the edge
        rgb = mix(rgb, "RUST", ss(0.016, 0.006, np.hypot((x - u) * 1.5, (z - v) * 0.6)) * 0.8)
        rgb = mix(rgb, "COAL", (np.hypot((x - u) * 1.9, (z - v) * 0.6) < 0.0085) * 0.9)
    lap = np.minimum(np.abs(x - 1.70), np.abs(x - 1.72))               # one sheet over the next, nailed and sealed with dirt
    rgb = mix(rgb, "COAL", ss(0.010, 0.002, lap) * 0.85)
    rgb = mix(rgb, "SOOT", ss(0.045, 0.0, lap + 0.03 * (mid - 0.5)) * 0.45)
    for u in (*np.arange(0.27, 3.08, 0.187), 1.68, 1.68):               # nails under the edge, each with its rust
        d = np.hypot(x - u - 0.012 * np.sin(u * 50), y - 1.004) + 9 * (z < 1.43)
        rgb = mix(rgb, "RUST_BRIGHT", ss(0.016, 0.007, d) * 0.8)
        rgb = mix(rgb, "TAR", (d < 0.0055) * 0.9)
    for v in (0.98, 1.10, 1.22, 1.34):
        rgb = mix(rgb, "TAR", (np.hypot(x - 1.742, z - v) < 0.006) * 0.9)
    return mix(rgb, "RUST", ss(1.0, 0.975, y + 0.02 * (mid - 0.5)) * 0.7)


def front(c, rgb):
    """What boots, knees and pocket knives did to the boards. Decal over kit.boards."""
    x, y = c.P[..., 0], c.P[..., 1]
    mid = c.n(0.12, 81, 3)
    rub = ss(0.55, 0.85, y) * ss(0.99, 0.88, y) * (0.3 + 0.9 * c.n(0.35, 82, 2))
    rgb = mix(rgb, "VARNISH_LIGHT", ss(0.45, 0.8, rub) * 0.45)
    r = np.random.default_rng(12)
    ln = [[(u, c.h - v), (u + r.normal(0, .07), c.h - v + r.normal(0, .02))] for u, v in zip(r.uniform(.1, 2.8, 60), abs(r.normal(.22, .10, 60)))]
    s = c.strokes(ln, 0.007) * (c.fine > 0.2)
    rgb = mix(rgb, "WALLPAPER", s * 0.55)
    ln = [[(u, v), (u + r.normal(0, .012), v + L)] for u, v, L in zip(r.uniform(.05, 2.8, 15), np.zeros(15), r.uniform(.12, .62, 15))]
    rgb = mix(rgb, "MUD", c.strokes(ln, 0.012) * (0.4 + 0.5 * mid))           # what ran over the edge
    for s, u, v, z in (("ЖДУ ПОЕЗД", 1.62, 0.34, 0.030), ("ВАЛЕРА 97", 0.33, 0.47, 0.024)):
        cut = write(c, s, u, v, z, 0.0055, int(u * 100), 0.07, 0.04)
        rgb = mix(rgb, "WALLPAPER_LIGHT", np.roll(cut, 2, 0) * 0.45)
        rgb = mix(rgb, "COAL", cut * 0.85)
    return rgb


def kick(c, rgb):
    """The kick board: paint only where no boot reaches."""
    n = c.n(0.06, 84, 3) + 0.25 * ss(0.05, 0.13, c.P[..., 1])
    rgb = np.where((n > 0.62)[..., None], ramp(c.n(0.09, 85, 2), "WOOD WALLPAPER_DARK STRAW".split()), rgb)
    return mix(rgb, "MUD", ss(0.06, 0.0, c.P[..., 1] + 0.03 * (n - 0.5)) * 0.7)


# ================================================================ glass

GLASS = {"brown": "MUD RUST VARNISH VARNISH_LIGHT", "green": "OIL_GREEN_DARK CIRCUIT_GREEN OIL_GREEN_LIGHT LICHEN",
         "clear": "GLASS_DIRTY GUARD_OLD_CAP_TOP TILE_GREEN_GREY GLASS_BLOCK SILICATE_LIGHT WHITEWASH_LIGHT"}


def glass(c, kind="brown", facets=0, label=None, words="", dusty=0.5, **_):
    """Glass as PS1 painted it: dark body, two hard streaks of light, a bright rim, dust on the shoulders. u runs round it, v from the bottom up."""
    a = c.u / c.w
    names = GLASS[kind].split()
    if c.face != "skin":
        return ramp(0.35 + 0.5 * (c.fine - 0.5), names)
    up = c.v / c.h
    t = 0.26 + 0.25 * (c.n(0.05, 91, 2, True) - 0.5) + 0.12 * (c.fine - 0.5)
    for a0, w, k in ((0.66, 0.030, 0.55), (0.86, 0.016, 0.38), (0.25, 0.03, 0.4), (0.03, 0.02, 0.3)):
        t = t + k * (np.abs(a - a0 - 0.01 * np.sin(up * 6)) < w) * (up > 0.05) * (up < 0.93)
    if facets:
        q = (a * facets) % 1
        t = np.where(up < 0.76, t + 0.30 * (q < 0.22) - 0.14 * (q > 0.80), t + 0.06)
        t = t + 0.40 * (np.abs(up - 0.77) < 0.018)
    t = t + 0.60 * (up > 0.965) + 0.30 * (up < 0.045)
    rgb = ramp(t, names)
    rgb = mix(rgb, "WALLPAPER_DARK", ss(0.50, 0.78, c.n(0.030, 92, 3, True)) * dusty * 0.8)
    if label:
        v0, v1, pale, dark = label
        torn = 0.012 * (c.n(0.012, 93, 2, True) - 0.5)
        on = (c.v > v0 + torn) & (c.v < v1 + torn * 2.4) & (np.abs(a - 0.75) < 0.24)
        p = ramp(0.60 + 0.7 * (c.n(0.03, 94, 2, True) - 0.5) + 0.2 * (c.fine - 0.5), [dark, pale, pale])
        p = mix(p, dark, ((np.abs(c.v - v0 - 0.006) < 0.0025) | (np.abs(c.v - v1 + 0.008) < 0.0025)) * 0.8)
        size = 0.36 * c.w / (1.28 * max(len(words), 1))
        p = mix(p, "BRICK_SOOT" if dark != "BRICK_SOOT" else "TEXT_PAPER", write(c, words, 0.57 * c.w, (v0 + v1) / 2 - 0.7 * size, size, size * 0.22, 3, 0.02, up=True) * 0.9)
        rgb = np.where((on & (c.n(0.02, 95, 3, True) < 0.76))[..., None], p, rgb)
    return rgb


def shoulders(c, rgb):
    """Decal: dust that settled on what looks up."""
    return mix(rgb, "WALLPAPER_DARK", ss(0.25, 0.8, c.N[..., 1]) * 0.6)


# ================================================================ paper and pencil

def sheet(names="WALLPAPER WALLPAPER_LIGHT PAPER TEXT_PAPER", dirt=0.3):
    def f(c):
        t = 0.66 + 0.40 * (c.n(0.10, 101, 3, True) - 0.5) + 0.12 * (c.fine - 0.5) - dirt * ss(0.022, 0.0, c.edge + 0.02 * (c.n(0.03, 102, 2, True) - 0.5))
        rgb = ramp(t, names.split())
        return mix(rgb, "WALLPAPER_DARK", ss(0.62, 0.8, c.n(0.07, 103, 3, True)) * dirt * 1.3)
    return f


def fold(c, rgb, us=(), vs=()):
    for q, x in [(u, c.u) for u in us] + [(v, c.v) for v in vs]:
        rgb = mix(rgb, "WALLPAPER_DARK", (np.abs(x - q) < 0.0016) * 0.75)
        rgb = mix(rgb, "TEXT_PAPER", (np.abs(x - q - 0.003) < 0.0014) * 0.4)
    return rgb


def prices(c, _):
    rgb = sheet(dirt=0.45)(c)
    ink = np.zeros(c.u.shape)
    ink = np.maximum(ink, write(c, "ЦЕНЫ", 0.115, 0.030, 0.034, 0.0075, 1, 0.03))
    rows = (("ПИВО 0.5", "6"), ("ВОДКА 100", "9"), ("ЧАЙ", "1"), ("РЫБА", "5"), ("СУП", "7"))
    for i, (a, b) in enumerate(rows):
        v = 0.108 + i * 0.060
        ink = np.maximum(ink, write(c, a, 0.028, v, 0.0215, 0.0052, 10 + i, 0.045, 0.02))
        ink = np.maximum(ink, write(c, b, 0.335, v - 0.002, 0.025, 0.0060, 30 + i, 0.04))
    rgb = mix(rgb, "GUARD_ARMBAND", ink * (0.72 + 0.3 * c.fine))
    red = np.maximum(c.strokes([[(0.02, 0.310), (0.20, 0.300), (0.372, 0.312)], [(0.03, 0.303), (0.36, 0.300)]], 0.0055), write(c, "В ДОЛГ НЕ ДАЮ", 0.022, 0.452, 0.0232, 0.0068, 50, 0.04, -0.01))
    red = np.maximum(red, c.strokes([[(0.03, 0.500), (0.19, 0.506), (0.37, 0.498)]], 0.005))
    rgb = mix(rgb, "GUARD_RIBBON", red * 0.92)
    d = np.hypot(c.u - 0.31, c.v - 0.40)
    rgb = mix(rgb, "VARNISH", (np.abs(d - 0.040) < 0.003) * 0.45)
    rgb = mix(rgb, "WALLPAPER", ss(0.05, 0.02, d + 0.03 * (c.n(0.03, 104, 2) - 0.5)) * 0.4)
    rgb = fold(c, rgb, vs=(0.27,))
    for u, v in ((0.02, 0.016), (0.385, 0.018), (0.385, 0.535)):
        rgb = mix(rgb, "RUST", ss(0.014, 0.005, np.hypot(c.u - u, c.v - v)) * 0.7)
        rgb = mix(rgb, "TAR", (np.hypot(c.u - u, c.v - v) < 0.0055) * 1.0)
    return rgb


def letter(c, _):
    rgb = sheet("WALLPAPER_LIGHT WHITEWASH_LIGHT TEXT_PAPER", 0.25)(c)
    rgb = fold(c, rgb, vs=(0.100, 0.198))
    ink = write(c, "АЛИМЕНТЫ", 0.019, 0.050, 0.0170, 0.0052, 7, 0.008)
    ink = np.maximum(ink, write(c, "ПОВТОРНОЕ", 0.045, 0.022, 0.0088, 0.0026, 8, 0.01))
    ink = np.maximum(ink, write(c, "ДОЛГ ЗА 7 МЕС.", 0.022, 0.092, 0.0100, 0.0030, 9, 0.01))
    r = np.random.default_rng(8)
    for i in range(6):                                              # typed lines, too small to read
        v, u = 0.128 + i * 0.0125, 0.022
        while u < (0.185 if i < 5 else 0.10):
            L = r.uniform(0.008, 0.026)
            ink = np.maximum(ink, c.strokes([[(u, v), (u + L, v)]], 0.0034) * (c.fine > 0.22) * 0.8)
            u += L + 0.005
    rgb = mix(rgb, "CINDER", ink * 0.95)
    d = np.hypot(c.u - 0.160, c.v - 0.245)                              # the office stamp: no real one, only a round blur
    st = ((np.abs(d - 0.026) < 0.0022) | (np.abs(d - 0.019) < 0.0014) | (d < 0.007)) * (c.n(0.012, 105, 2) > 0.36)
    rgb = mix(rgb, "BLUEPRINT", st * 0.8)
    rgb = mix(rgb, "GUARD_ARMBAND", c.strokes([[(0.03, 0.250), (0.045, 0.238), (0.05, 0.257), (0.064, 0.240), (0.072, 0.254), (0.10, 0.244)]], 0.0030) * 0.9)
    for u, v, q in ((0.135, 0.176, 0.036), (0.098, 0.214, 0.036)):                    # it has been used as a coaster more than once
        d = np.hypot(c.u - u, c.v - v)
        rgb = mix(rgb, "WALLPAPER", ss(q, q - 0.012, d) * 0.45)
        rgb = mix(rgb, "VARNISH", (np.abs(d - q) < 0.0030) * (0.6 + 0.4 * c.n(0.02, 106, 2)))
    return rgb


def drawing(c, _):
    """Wax crayon: a house, a sun, a yellow taxi, a big one and a small one holding hands."""
    rgb = sheet("WALLPAPER_LIGHT WHITEWASH_LIGHT TEXT_PAPER", 0.25)(c)
    wax = c.fine > 0.20
    r = np.random.default_rng(4)

    def line(pts, colour, w=0.0050):
        nonlocal rgb
        rgb = mix(rgb, colour, c.strokes([[(u + r.normal(0, .0012), v + r.normal(0, .0012)) for u, v in q] for q in pts], w) * wax)
    grass = [[(u, 0.196), (u + 0.004, 0.182 - r.uniform(0, .008))] for u in np.arange(0.01, 0.28, 0.008)]
    line(grass, "LAMPERIA_GREEN")
    line([[(0.028, 0.192), (0.028, 0.120), (0.092, 0.120), (0.092, 0.192)], [(0.018, 0.124), (0.060, 0.074), (0.102, 0.124)], [(0.052, 0.192), (0.052, 0.158), (0.069, 0.158), (0.069, 0.192)]], "GUARD_RIBBON")
    line([[(0.033 + k * 0.007, 0.119), (0.056 + k * 0.003, 0.082 + k * 0.004)] for k in range(8)], "BRICK_DARK", 0.0034)
    line([[(0.036, 0.132), (0.048, 0.132), (0.048, 0.146), (0.036, 0.146), (0.036, 0.132)]], "BLUEPRINT", 0.003)
    line([[(0.238 + 0.019 * np.cos(q), 0.034 + 0.019 * np.sin(q)) for q in np.linspace(0, 6.4, 14)]] + [[(0.238 + 0.024 * np.cos(q), 0.034 + 0.024 * np.sin(q)), (0.238 + 0.037 * np.cos(q), 0.034 + 0.037 * np.sin(q))] for q in np.linspace(0.4, 6.2, 9)], "SAFETY_YELLOW_FADED", 0.0048)
    for u, v, h, colour in ((0.128, 0.188, 0.082, "BLUEPRINT"), (0.158, 0.190, 0.050, "GUARD_RIBBON")):
        q = h * 0.17
        line([[(u, v - h * .32), (u, v - h * .66)], [(u - q * .8, v), (u, v - h * .32), (u + q * .8, v)], [(u + q * np.cos(a), v - h * .83 + q * np.sin(a)) for a in np.linspace(0, 6.4, 10)]], colour)
    line([[(0.112, 0.160), (0.128, 0.143), (0.145, 0.166), (0.158, 0.162), (0.172, 0.170)]], "BLUEPRINT", 0.0036)
    line([[(0.184, 0.180), (0.184, 0.160), (0.204, 0.158), (0.212, 0.142), (0.244, 0.142), (0.252, 0.158), (0.272, 0.161), (0.272, 0.180), (0.184, 0.180)]] + [[(0.188 + k * .009, 0.178), (0.192 + k * .009, 0.160)] for k in range(9)], "SAFETY_YELLOW_FADED", 0.0042)
    line([[(u + .009 * np.cos(q), 0.183 + .009 * np.sin(q)) for q in np.linspace(0, 6.4, 9)] for u in (0.203, 0.254)], "TAR", 0.0042)
    rgb = mix(rgb, "GUARD_RIBBON", write(c, "ПАПЕ", 0.088, 0.020, 0.0195, 0.0052, 14, 0.09, 0.05) * wax * 0.95)
    rgb = fold(c, rgb, us=(0.146,), vs=(0.108,))
    for u in (0.012, 0.278):
        rgb = mix(rgb, "TAR", (np.hypot(c.u - u, c.v - 0.012) < 0.005) * 1.0)
    return rgb


def debts(c, _):
    """The debt notebook, both pages: squared paper, names, tallies, most of it never crossed out."""
    rgb = sheet("WALLPAPER_LIGHT WHITEWASH_LIGHT TEXT_PAPER", 0.45)(c)
    grid = (c.u % 0.0125 < 0.0016) | (c.v % 0.0125 < 0.0016)
    rgb = mix(rgb, "GLASS_BLOCK", grid * 0.45)
    s = 0.0118
    left = ("КОЛЯ ТАКСИ 14", "САНЫЧ 32", "ПЕТРОВИЧ 8", "ЛЕХА 51", "ДЯДЯ ВИТЯ 19", "КОЛЯ ЕЩЕ 6")
    right = ("ПАПА ЛЕНЫ 27", "ВАЛЕРА 40", "САНЫЧ 5", "ДО ЗАРПЛАТЫ", "КАКОЙ ?")
    ink = write(c, "ДОЛГИ", 0.060, 0.016, 0.0165, 0.0046, 60, 0.03)
    for i, w in enumerate(left):
        ink = np.maximum(ink, write(c, w, 0.012, 0.058 + i * 0.036, s, 0.0031, 61 + i, 0.05, 0.02, 0.86))
    for i, w in enumerate(right):
        ink = np.maximum(ink, write(c, w, 0.228, 0.030 + i * 0.038, s, 0.0031, 71 + i, 0.05, -0.02, 0.92))
    ink = np.maximum(ink, c.strokes([[(0.010, 0.142), (0.13, 0.136)], [(0.012, 0.137), (0.128, 0.143)], [(0.226, 0.118), (0.33, 0.112)]], 0.0034))
    rgb = mix(rgb, "SOOT", ink * (0.70 + 0.3 * c.fine))
    d = np.abs(c.u - c.w / 2)
    rgb = mix(rgb, "WOOD_DARK", ss(0.016, 0.0, d) * 0.75)
    thumb = spot(c.u, c.v, 0.40, 0.28, 0.07, 0.06) + spot(c.u, c.v, 0.02, 0.28, 0.06, 0.05)
    rgb = mix(rgb, "WOOD", ss(0.0, 0.8, thumb) * 0.5)
    q = np.hypot(c.u - 0.345, c.v - 0.225)
    return mix(rgb, "VARNISH", (np.abs(q - 0.035) < 0.003) * (c.n(0.02, 107, 2) > 0.35) * 0.55)


def card(lines, ink="GUARD_ARMBAND", names="WALLPAPER WALLPAPER_LIGHT PAPER TEXT_PAPER", strips=0):
    """A taxi driver's card. lines = (words, u, v, size). strips = a fringe of tear-off numbers, some gone."""
    def f(c, _):
        rgb = sheet(names, 0.4)(c)
        m = np.zeros(c.u.shape)
        for i, (s, u, v, z) in enumerate(lines):
            m = np.maximum(m, write(c, s, u, v, z, z * 0.25, 80 + i + len(s), 0.03))
        rgb = mix(rgb, ink, m * 0.95)
        rgb = mix(rgb, "TAR", (np.hypot(c.u - c.w / 2, c.v - 0.007) < 0.0042) * 1.0)
        if strips:
            k = np.floor(c.u / c.w * strips)
            fr = c.v > c.h * 0.70
            cut = (c.u % (c.w / strips) < 0.0022) & fr
            rgb = mix(rgb, "WOOD_DARK", cut * 0.9)
            rgb = mix(rgb, ink, fr * (np.abs((c.u % (c.w / strips)) - c.w / strips / 2) < 0.0045) * (np.sin(c.v * 900) > -0.1) * (c.v > c.h * 0.75) * 0.8)
            return rgb, np.where(fr & np.isin(k, (1, 2, 5)), 0.0, 1.0)
        return rgb
    return f


def pencil(c, _):
    """Numbers and thoughts pencilled on the wall round the telephone. Only the strokes are there, the rest is see-through."""
    ink = np.zeros(c.u.shape)
    for i, (s, u, v, z, t) in enumerate((("ВАЛЯ 2-19-45", 0.04, 0.10, 0.028, 0.05), ("СВЕТА 4-12", 1.00, 0.025, 0.026, 0.05), ("5-61-03", 0.05, 0.31, 0.033, -0.05), ("АДВОКАТ 3-05-88", 0.98, 0.52, 0.0215, -0.03),
                                       ("ТЕЩЕ НЕ ЗВОНИТЬ", 0.98, 0.112, 0.0230, 0.02), ("ЗАВТРА ОТДАМ", 0.03, 0.495, 0.0235, 0.02))):
        ink = np.maximum(ink, write(c, s, u, v, z, z * 0.28, 90 + i, 0.03, t))
    ink = np.maximum(ink, c.strokes([[(0.99, 0.050), (1.15, 0.047), (1.33, 0.065)], [(1.00, 0.035), (1.32, 0.057)]] + [[(0.92 + k * .020, 0.60), (0.925 + k * .020, 0.64)] for k in range(4)] + [[(0.905, 0.63), (0.995, 0.61)]], 0.0085))
    return ramp(0.4 + 0.6 * c.fine, ["TAR", "SOOT", "MORTAR_DARK"]), ink * (c.fine > 0.08)


# ================================================================ small things

def can(c, rgb):
    """The ashtray was a tin of sprats: what is left of its paper."""
    if c.face != "skin":
        return rgb
    on = (c.n(0.018, 111, 3, True) < 0.60) & (c.v > 0.006) & (c.v < 0.040)
    p = np.where((np.abs(c.v - 0.023) < 0.007)[..., None], kit.col("WALLPAPER_LIGHT"), kit.col("GUARD_RIBBON"))
    p = mix(p, "SOOT", 0.35 * c.n(0.02, 112, 2, True) + 0.1)
    return np.where(on[..., None], p, rgb)


def ash(c, rgb):
    t = 0.45 + 0.9 * (c.n(0.012, 113, 2, True) - 0.5) + 0.4 * (c.fine - 0.5)
    return ramp(t, "COAL CINDER MORTAR_GREY GUARD_SMOKE".split())


def butt(c, rgb):
    """A papirosa end: cardboard tube, then paper, then burnt."""
    a = c.v / c.h if c.face == "skin" else np.full(c.u.shape, 0.0 if c.face == "cap0" else 1.0)
    rgb = np.where((a < 0.62)[..., None], kit.col("PAPER"), kit.col("TEXT_PAPER"))
    rgb = mix(rgb, "WOOD", 0.7 * ss(0.4, 0.7, c.n(0.008, 114, 2, True)))
    return mix(rgb, "COAL", ss(0.74, 0.82, a))


def seat(c, rgb):
    """Vinyl split by thirty years of taxi drivers, foam showing, held together with tape."""
    x, z = c.P[..., 0] - 1.0, c.P[..., 2] - 1.95
    mid = c.n(0.05, 121, 3)
    rgb = ramp(0.5 + 0.7 * (mid - 0.5) + 0.2 * (c.fine - 0.5), "SOOT BRICK_SOOT BRICK_SOOT RUST".split())
    rgb = mix(rgb, "WOOD_DARK", ss(0.10, 0.0, np.hypot(x, z) + 0.05 * (mid - 0.5)) * 0.5)
    rgb = mix(rgb, "OXIDE_RED", ss(0.55, 0.75, c.n(0.03, 122, 2)) * ss(0.10, 0.17, np.hypot(x, z)) * 0.6)
    top = c.N[..., 1] > 0.35
    tear = np.abs(x * 0.55 + z + 0.035 - 0.015 * np.sin(x * 40)) < 0.018 * ss(0.15, 0.02, np.abs(x + 0.03))
    rgb = np.where((tear & top)[..., None], ramp(c.fine, ["WOOL_DARK", "WOOL", "STRAW"]), rgb)
    rgb = mix(rgb, "COAL", (tear & ~np.roll(tear, 2, 0) & top) * 0.8)
    for q, off, w in ((0.35, 0.035, 0.024), (1.30, -0.03, 0.022), (0.55, -0.055, 0.020)):        # three strips of tape, none straight
        d = x * np.sin(q) - z * np.cos(q) + off
        on = np.abs(d) < w
        tp = ramp(0.5 + 0.8 * (c.n(0.03, 123, 2) - 0.5) + 0.25 * (c.fine - 0.5) - 0.5 * ss(w * 0.6, w, np.abs(d)), "SOOT CONCRETE_DARK FENCE_GREY CONCRETE".split())
        rgb = np.where(on[..., None], tp, rgb)
        rgb = mix(rgb, "COAL", (np.abs(np.abs(d) - w) < 0.0022) * 0.7)
    return rgb


def dial(c, rgb):
    """Finger holes and the number of the taxi rank under the middle, rubbed away."""
    if not c.face.startswith("cap"):
        return rgb
    u, v = c.u - c.w / 2, c.v - c.h / 2
    d = np.hypot(u, v)
    rgb = mix(ramp(0.4 + 0.5 * (c.n(0.02, 131, 2, True) - 0.5) + 0.3 * (c.fine - 0.5), "LEAD_GREY SILICATE ALUMINIUM".split()), "WOOD_DARK", 0.25 * c.n(0.015, 132, 2, True))
    for i in range(10):
        a = np.radians(-60 - i * 30)
        q = np.hypot(u - 0.037 * np.cos(a), v - 0.037 * np.sin(a))
        rgb = mix(rgb, "TEXT_PAPER", (q < 0.0088) * 0.75)
        rgb = mix(rgb, "COAL", ((q < 0.0088) & (q > 0.0062)) * 0.95)
        rgb = mix(rgb, "COAL", (q < 0.0032) * 0.9)
    rgb = mix(rgb, "PAPER", (d < 0.018) * 0.9)
    rgb = mix(rgb, "SOOT", ((np.abs(d - 0.018) < 0.0016) | (d > 0.0515)) * 0.9)
    return mix(rgb, "SOOT", (d < 0.012) * (np.abs(v) < 0.0025) * 0.7)


def bakelite(c, rgb):
    """Grease and dust on black bakelite, a grey rub where the hand takes it, a crack mended with tape."""
    rub = c.n(0.035, 141, 3, True)
    rgb = mix(rgb, "MORTAR_GREY", ss(0.55, 0.8, rub) * 0.45)
    return mix(rgb, "WALLPAPER_DARK", ss(0.3, 0.9, c.N[..., 1]) * 0.55)


def phone_front(c, rgb):
    rgb = bakelite(c, rgb)
    u, v = c.u, c.v
    rgb = mix(rgb, "SILICATE", (np.abs(v - 0.022) < 0.0022) * (np.abs(u - c.w / 2) < 0.055) * 0.8)
    plate = c.rect(0.050, 0.196, 0.142, 0.232, 0.002)
    rgb = np.where((plate > 0)[..., None], ramp(0.6 + 0.6 * (c.n(0.02, 142, 2) - 0.5), ["WALLPAPER", "PAPER", "TEXT_PAPER"]), rgb)
    rgb = mix(rgb, "GUARD_RIBBON", write(c, "ТАКСИ 05", 0.055, 0.205, 0.0092, 0.0030, 5, 0.03) * 0.95)
    tape = np.abs((u - 0.02) * 0.4 + v - 0.262) < 0.011
    rgb = np.where(tape[..., None], ramp(0.4 + 0.6 * c.fine, ["CONCRETE_DARK", "FENCE_GREY", "CONCRETE"]), rgb)
    return mix(rgb, "COAL", (np.abs(np.abs((u - 0.02) * 0.4 + v - 0.262) - 0.011) < 0.0016) * 0.8)


def coil(c, rgb):
    return mix(rgb, "MORTAR_GREY", (np.sin((c.v * 1.0 + c.u * 0.5) * 520) > 0.45) * 0.6)


kit.MATS.update(wall=wall, lino=lino, ceiling=ceiling, tin=tin, glass=glass)
