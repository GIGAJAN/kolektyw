"""Paint of the bar's front window (#1123): old frame paint, greasy glass, the night, net curtains and the radiator's many coats.
DENSITY: panes and curtains are painted twice, once for colour and once (True) as grey = how solid each spot is; bake_bar_sample.py makes the see-through channel of it.
"""
import numpy as np
import cellar_props_kit as kit
from cellar_props_kit import mix, ramp, ss

DENSITY = False


def grey(t):
    return np.repeat(np.clip(t, 0, 1)[..., None], 3, 2)


def old_paint(c, rgb):
    """Smoke on what faces the room, dust on what looks up."""
    rgb = mix(rgb, "WALLPAPER_DARK", ss(.45, .75, c.n(.09, 301, 3)) * .5)
    return mix(rgb, "MUD", ss(.5, .95, c.N[..., 1]) * ss(.45, .7, c.n(.05, 302, 2)) * .5)


def wheel(c, rgb):
    if not c.face.startswith("cap"):
        return rgb
    u, v = c.u - c.w / 2, c.v - c.h / 2
    d, q = np.hypot(u, v), np.arctan2(v, u)
    return mix(rgb, "COAL", ((d > .007) & (d < .020) & (np.abs(np.sin(q * 2)) > .45)) * .95)


# ================================================================ glass

def pane(c, pane=0, **_):
    """Greasy glass: a film of smoke inside, dust that ran down outside, one arc wiped with a sleeve; the middle one cracked and taped."""
    big, mid, small = c.n(.5, 311, 3), c.n(.11, 312, 3), c.n(.03, 313, 2)
    e = np.minimum(np.minimum(c.u, c.w - c.u), np.minimum(c.v, c.h - c.v))
    r = np.random.default_rng(320 + pane)
    film = .10 + .34 * ss(.42, .78, .6 * big + .4 * mid) + .34 * ss(.13, .0, e + .08 * (mid - .5)) + .30 * ss(.40, .0, c.h - c.v + .25 * (mid - .5))
    film = film + .20 * ss(.60, .74, c.n((.02, .45, .02), 314, 2)) * ss(0, .5, c.v)
    u0, v0 = c.w * (.35 + .1 * pane), c.h * .95
    d = np.hypot(c.u - u0, c.v - v0)
    film = film * (1 - .60 * ((d > .28) & (d < .52) & (c.u > u0 - .3) & (mid > .3)))
    film = film + .12 * ((np.abs(d - .53) < .010) | (np.abs(d - .40) < .006)) * (small > .4)
    for u, v in zip(r.uniform(.1, c.w - .1, 9), r.uniform(.3, c.h - .1, 9)):
        film = film + .22 * ss(.016, .008, np.hypot(c.u - u, (c.v - v) * .8)) * (small > .42)            # fingers, a forehead
    if pane > 2:                                                     # the upper row: steam and soot of thirty winters, thickest along the top
        film = film * .45 + .02 + .20 * ss(.42, .0, c.v + .22 * (mid - .5))
    film = np.clip(film + .10 * (c.fine - .5), .05, .72)
    rgb = ramp(.35 + .8 * (film - .2) + .25 * (small - .5), "MUD WOOD_DARK MORTAR_DARK WALLPAPER_DARK WALLPAPER".split())
    if pane > 2:                                                     # thin and dark: the red sign hangs behind it and has to read from the road
        rgb = ramp(.30 + .5 * (film - .3) + .25 * (small - .5), "SOOT COAL MUD WOOD_DARK".split())
    if pane == 1:                                                    # somebody's elbow, New Year
        hit = (c.w * .66, c.h * .64)
        ln = []
        for a, L in ((20, .30), (74, .46), (128, .34), (171, .44), (226, .52), (292, .70), (333, .26)):
            q, at, p = np.radians(a), hit, [hit]
            for _k in range(6):
                q += r.normal(0, .16)
                at = (at[0] + np.cos(q) * L / 6, at[1] - np.sin(q) * L / 6)
                p.append(at)
            ln.append(p)
        ln.append([(hit[0] + .075 * np.cos(q) * r.uniform(.7, 1.2), hit[1] + .075 * np.sin(q) * r.uniform(.7, 1.2)) for q in np.linspace(.4, 4.6, 8)])
        ck = c.strokes(ln, .0055) > .4
        rgb = np.where(ck[..., None], ramp(c.fine, ["SILICATE", "WHITEWASH_LIGHT"]), rgb)
        film = np.where(ck, .80, film)
        for (u, v, a, L) in ((hit[0] - .02, hit[1] + .01, 32, .34), (hit[0] - .06, hit[1] + .19, -58, .27), (hit[0] + .05, hit[1] - .14, 74, .23)):
            q = np.radians(a)
            al, ac = (c.u - u) * np.cos(q) - (c.v - v) * np.sin(q), (c.u - u) * np.sin(q) + (c.v - v) * np.cos(q)
            on = (np.abs(ac) < .024) & (np.abs(al) < L / 2 + .008 * np.sin(ac * 700))
            tp = ramp(.55 + .8 * (small - .5) + .25 * (c.fine - .5) - .35 * ss(.016, .024, np.abs(ac)), "WOOD WALLPAPER_DARK WALLPAPER WALLPAPER_LIGHT".split())
            rgb, film = np.where(on[..., None], tp, rgb), np.where(on, .90, film)
    return grey(film) if DENSITY else rgb


def night(c, **_):
    """Nearly nothing: a lower black where the ground is, a roof line, and one lamp far down the street, in hard rings."""
    x, y = c.P[..., 0], c.P[..., 1]
    big, mid = c.n(.9, 331, 3), c.n(.16, 332, 3)
    rgb = ramp(.35 + .8 * (big - .5) + .10 * (c.fine - .5) + .10 * (y - 1.2), ["NEAR_BLACK", "GUARD_TIDY_BELT", "NIGHT_SKY", "NIGHT_SKY"])
    lx, ly = 0.95, 1.48
    d = np.hypot(x - lx, (y - ly) * 1.1) + .10 * (mid - .5) + .05 * (c.fine - .5)
    for q, name, k in ((.42, "MUD", .40), (.25, "MUD", .75), (.15, "SOOT", .85), (.095, "WOOD_DARK", .9), (.060, "VARNISH", .9)):
        rgb = mix(rgb, name, (d < q) * k)
    roof = 1.02 + .20 * ((x > 2.9) & (x < 5.2)) + .10 * ((x < .5) & (x > -1.0)) + .26 * ((x < -1.7) & (x > -3.1)) + .015 * np.sin(x * 9)
    land = (y < roof) | (np.abs(x - lx - .06) < .011) & (y < ly + .02) | (np.abs(x - 2.75 - .02 * y) < .012) & (y < 2.5)
    rgb = np.where(land[..., None], ramp(.4 + .6 * (mid - .5) + .3 * (c.fine - .5), ["NEAR_BLACK", "NEAR_BLACK", "COAL"]), rgb)
    wet = (y < .93) * ss(.30, .0, np.abs(x - lx + .10 * (mid - .5))) * ss(.1, .93, y)                  # the lamp again on the wet asphalt
    rgb = mix(rgb, "WOOD_DARK", (wet * (.4 + mid) > .42) * .75)
    rgb = mix(rgb, "STRAW", (np.hypot(x - lx, y - ly) < .034) * 1.0)
    rgb = mix(rgb, "SAFETY_YELLOW_FADED", (np.hypot(x - lx, y - ly) < .022) * 1.0)
    for a, b in ((4.35, 1.10), (.15, .96), (-2.1, 1.12)):                                                      # two windows still awake
        rgb = mix(rgb, "RUST", ((np.abs(x - a) < .022) & (np.abs(y - b) < .026)) * .8)
    return rgb


# ================================================================ net

def _lace(c, kind=0):
    """The woven pattern, on the cloth and not on the folds: flowers in rows, a zigzag and dots along the hem. 0 or 1"""
    p, up = .19, c.h - c.v
    if kind == 1:                                                      # from another shop: a lattice with knots, and a plain double hem
        a, b = (c.u + up * .8) % .15, (c.u - up * .8) % .15
        kn = np.hypot((a - .075), (b - .075)) < .020
        return np.where((((a < .010) | (b < .010) | kn) & (up > .14)) | (np.abs(up - .10) < .008) | (np.abs(up - .07) < .006), 1.0, 0.0)
    row = np.floor((up - .22) / p)
    u, v = (c.u + p / 2 * (row % 2)) % p - p / 2, (up - .22) % p - p / 2
    d, a = np.hypot(u, v), np.arctan2(v, u)
    f = (d < .042 * (.55 + .45 * np.abs(np.cos(a * 2.5)))) & (d > .010) & (up > .22) & (c.v > .10)
    z = np.abs(up - .155 - .026 * (np.abs((c.u % .10) / .05 - 1) * 2 - 1)) < .010
    return np.where(f | z | (np.hypot((c.u % .10) - .05, up - .080) < .026), 1.0, 0.0)


BURNS = (((.013, .33, .92), (.009, .39, .985), (.010, .72, .60)), ((.011, .35, .80),), ((.012, .52, 1.02),), ((.010, .30, .70),))          # cigarettes: size, u, v
TEAR = (.98, 1.10)


def net(c, sheet=0, kind=0, edge="right", fold=.03, z0=3.92, **_):
    """Net gone grey and yellow. Thicker where it is folded edge-on, at the hem, and where forty hands a day pull it."""
    big, mid, small = c.n(.5, 341, 3), c.n(.10, 342, 3), c.n(.03, 343, 2)
    up = c.h - c.v
    steep = 1 - np.abs(c.N[..., 2])
    near = np.clip((z0 - c.P[..., 2]) / fold, -1, 1)                                             # 1 = fold towards you
    lace = _lace(c, kind)
    side = c.w - c.u if edge == "right" else c.u                                                 # the edge people pull
    hand = ss(.24, .0, side + .10 * (mid - .5)) * ss(.42, .10, np.abs(c.v - c.h * .56) + .10 * (mid - .5))
    tv = c.v - TEAR[1]                                                                           # caught on a chair, never sewn up
    slit, off = .036 * ss(0, .06, tv) * ss(.30, .10, tv), np.abs(c.u - TEAR[0] - .05 * tv - .008 * np.sin(tv * 60))
    if DENSITY:
        hem, head = ss(.034, .028, up), ss(.034, .028, c.v)
        t = .34 + .34 * ss(.10, .60, steep) + .10 * near + .24 * lace * (mid + small > .62) + .10 * (big - .5) + .25 * hand + .42 * np.maximum(hem, head) + .10 * ss(.35, 0, up)
        m = c.dens / 3                                                                          # a thread every third pixel
        t = np.clip(t + .16 * ((np.floor(c.u * m * 3) % 3 == 0) | (np.floor(c.v * m * 3) % 3 == 0)) - .07, .26, .92)
        t = np.where(up < .010 + .012 * np.abs(np.sin(c.u * np.pi / .05)), 0, t)                   # scallops
        for q, u, v in BURNS[sheet]:
            t = np.where(np.hypot(c.u - u, c.v - v) + .006 * (small - .5) < q, 0, t)
        if sheet == 0:
            t = np.where((off < slit) | (np.abs(tv - .015) < .008) & (c.u > TEAR[0] - .03) & (c.u < TEAR[0] + .09), 0, t)
        return grey(t)
    t = .56 + .52 * near + .30 * (big - .5) + .16 * (mid - .5) + .10 * (c.fine - .5) + .12 * lace - .20 * ss(.30, .0, c.v) - .22 * ss(.25, .7, steep)
    rgb = ramp(t, ("WOOD WALLPAPER_DARK WALLPAPER WHITEWASH_DARK SILICATE_LIGHT WHITEWASH_LIGHT", "WOOD_DARK DIRT SILICATE_DARK WHITEWASH_DARK SILICATE_LIGHT SILICATE_LIGHT", "WOOD WALLPAPER_DARK WALLPAPER WALLPAPER WALLPAPER_LIGHT PAPER")[kind].split())
    rgb = mix(rgb, "WALLPAPER", ss(.45, .75, c.n((.09, .8, .09), 344, 2)) * .45)                   # smoke settles in long streaks
    rgb = mix(rgb, "WOOD", ss(.34, .0, up + .22 * (mid - .5)) * .62)
    rgb = mix(rgb, "MUD", ss(.075, .0, up + .05 * (mid - .5)) * .45)
    rgb = mix(rgb, "WOOD_DARK", hand * (.45 + .5 * mid))
    if sheet == 0:
        q = np.hypot((c.u - .55) / .20, (c.v - 1.25) / .15) + .3 * (mid - .5)                     # tea, or beer: a tide line
        rgb = mix(rgb, "VARNISH", (np.abs(q - .8) < .07) * .55 + (q < .8) * .2)
        rgb = mix(rgb, "WOOD_DARK", ss(.022, .0, np.abs(off - slit)) * (tv > 0) * (tv < .30) * .5)
    for z, u, v in BURNS[sheet]:
        rgb = mix(rgb, "MUD", ss(z + .012, z + .002, np.hypot(c.u - u, c.v - v)) * .9)
    return rgb


# ================================================================ cast iron

def iron(c, x0=0.0, half=.037, cy=(.12, .62), cz=(0, .14), own=0, **_):
    """Coat on coat of cream oil paint, the last one runny; chipped to an older coat, to black iron, to rust. Dust and soot sit between the ribs."""
    x, y, z = c.P[..., 0], c.P[..., 1], c.P[..., 2]
    big, mid, small = c.n(.40, 351, 3), c.n(.075, 352, 3), c.n(.022, 353, 2)
    o = np.random.default_rng(3500 + own).random(6)
    rib = own < 90
    t = .66 + .30 * (big - .5) + .22 * (mid - .5) + .12 * (o[0] - .5) + .10 * (c.fine - .5)
    rgb = ramp(t, "WALLPAPER_DARK WHITEWASH_DARK WALLPAPER_LIGHT SILICATE_LIGHT WHITEWASH_LIGHT WHITEWASH_LIGHT".split())
    drip = ss(.62, .72, c.n((.012, .16, .012), 354, 2)) * (small > .3)                            # it was painted hot
    rgb = mix(rgb, "WALLPAPER", drip * .55)
    side = np.clip(np.abs(x - x0) / half, 0, 1) if rib else np.zeros(x.shape)
    front = (z < cz[0] + .07) if rib else np.ones(x.shape, bool)
    # chips: on the nose of the rib where buckets and boots hit it, and low down
    hold = .60 * mid + .30 * big + .14 * (small - .5) + .10 * (o[1] - .5) + (.18 * ss(.45, .0, side) * front if rib else .04) + .13 * ss(.32, .12, y) + .10 * ss(.55, .62, y)
    first, bare = hold > .640, hold > .690
    rgb = np.where(first[..., None], ramp(c.fine, ["SILICATE_DARK", "WALLPAPER_DARK"]), rgb)
    metal = ramp(.40 + .8 * (small - .5) + .7 * (big - .5) + .25 * (c.fine - .5), "TAR SOOT CINDER RUST RUST_BRIGHT".split())
    rgb = np.where(bare[..., None], metal, rgb)
    rgb = mix(rgb, "WHITEWASH_LIGHT", (first & ~np.roll(first, -2, 0)) * .5)
    if rib:                                                         # the joints weep: rust from both nipples, down the flanks
        for v, L, wet in ((cy[1] - .055, .10 + .26 * o[2], o[3]), (cy[0] + .055, .06, o[4])):
            run = ss(.35, .75, side) * (y < v + .02) * ss(L, 0, v - y) * (.35 + .9 * wet)
            rgb = mix(rgb, "RUST", ss(.25, .8, run + .5 * (small - .5)) * .85)
            rgb = mix(rgb, "RUST_BRIGHT", ss(.022, .010, np.hypot(np.abs(np.abs(x - x0) - half) * .8, y - v)) * wet * .9)
        if own in (6, 7, 19, 34, 43):                                       # these leak every winter
            m = ss(.42, .60, .5 * small + .5 * mid + .25 * ss(.45, .15, y) - .1)
            rgb = mix(rgb, "RUST", m * .8)
            rgb = mix(rgb, "RUST_BRIGHT", (m > .75) * (small > .55) * .8)
        rgb = mix(rgb, "MUD", ss(.62, 1.0, side) * .80)                 # nobody gets a finger in there
        rgb = mix(rgb, "COAL", (z > cz[0] + .10) * .5)
    elif own == 90:                                                 # the pipe seen between the ribs
        rgb = mix(mix(rgb, "RUST", (.5 + mid) * .8), "COAL", np.full(x.shape, .45))
    rgb = mix(rgb, "MORTAR_GREY", ss(.35, .85, c.N[..., 1]) * ss(.30, .60, mid) * .75)
    return mix(rgb, "MUD", ss(.22, .10, y + .04 * (mid - .5)) * .55)


def towel(c, **_):
    """A waffle kitchen towel with two red stripes, grey from wiping tables."""
    mid, big = c.n(.06, 361, 3), c.n(.2, 362, 2)
    waf = ((c.u % .016 < .005) | (c.v % .016 < .005))
    t = .60 + .5 * (big - .5) + .3 * (mid - .5) + .12 * (c.fine - .5) - .10 * waf + .12 * np.sin(c.u * 41 + 1.2)
    rgb = ramp(t, "WOOD_DARK DIRT WHITEWASH_DARK SILICATE_LIGHT WHITEWASH_LIGHT".split())
    up = c.h - c.v
    rgb = mix(rgb, "OXIDE_RED", ((np.abs(up - .050) < .011) | (np.abs(up - .080) < .006)) * (mid > .25) * .85)
    q = np.hypot((c.u - .20) / .09, (up - .16) / .07) + .4 * (mid - .5)
    rgb = mix(rgb, "WOOD", (q < 1) * .45 + (np.abs(q - 1) < .08) * .3)
    return mix(rgb, "MUD", ss(.012, .004, np.minimum(np.minimum(c.u, c.w - c.u), up)) * .5)


kit.MATS.update(pane=pane, night=night, net=net, iron=iron, towel=towel)
