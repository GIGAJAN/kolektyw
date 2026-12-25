"""Paint of the bar's furniture (#1123). Every table, chair and thing gets its own wear: `own` = its number in data/bar/sample.json; stains go by the place on the piece."""
import numpy as np
import bar_paint as bar
import cellar_props_kit as kit
from bar_paint import spot, write
from cellar_props_kit import mix, ramp, ss


def loc(c, cu, cv, seed, own=0, octaves=3):
    """Noise that sticks to the piece, not to the room: cells of cu x cv metres."""
    return kit.n3(np.dstack([c.u + own * 3.17, c.v + own * 1.71, np.full(c.u.shape, .5)]), (cu, cv, 1), seed, octaves)


def rings(c, rgb, r, n, dark="MUD", k=.75):
    """What glasses left: rings, none of them whole."""
    for u, v, q in zip(r.uniform(.08, c.w - .08, n), r.uniform(.08, c.h - .08, n), r.uniform(.033, .041, n)):
        d = np.hypot(c.u - u, c.v - v)
        part = np.sin(np.arctan2(c.v - v, c.u - u) * 1.5 + u * 40) + r.normal(0, .3) > -.45
        rgb = mix(rgb, dark, (np.abs(d - q) < .0036) * part * k)
        rgb = mix(rgb, dark, ss(q, q * .5, d) * .12)
    return rgb


def burns(c, rgb, r, n):
    """Cigarettes put down on the edge and forgotten."""
    for i in range(n):
        side, a, e = r.integers(4), r.uniform(.1, .6), r.uniform(.004, .05)
        u, v = ((a, e), (a, c.h - e), (e, a), (c.w - e, a))[side]
        du, dv = (c.u - u, c.v - v) if side < 2 else (c.v - v, c.u - u)
        d = np.hypot(du * 2.0, dv * .62)
        rgb = mix(rgb, "RUST", ss(.021, .009, d) * .75)
        rgb = mix(rgb, "COAL", (d < .0105) * .92)
    return rgb


def scratches(c, rgb, r, n, colour, k=.5, width=.0028):
    ln = [[(u, v), (u + L * np.cos(q), v + L * np.sin(q))] for u, v, L, q in zip(r.uniform(0, c.w, n), r.uniform(0, c.h, n), r.uniform(.03, .22, n), r.normal(.3, .9, n))]
    return mix(rgb, colour, c.strokes(ln, width) * (c.fine > .3) * k)


# ================================================================ tables

def tabletop(c, kind="laminate", own=0, edge=False, **_):
    big, mid, small = loc(c, .30, .30, 701, own), loc(c, .07, .07, 702, own), loc(c, .018, .018, 703, own, 2)
    chip = ramp(.45 + .8 * (small - .5) + .3 * (c.fine - .5), "WOOD_DARK WOOD STRAW WALLPAPER".split())       # pressed sawdust
    if kind == "wood":                                                 # five planks scrubbed for thirty years
        n = np.floor(c.u / .141)
        o = kit._hash(n, n * 0, n * 0, 31)
        g = kit.n3(np.dstack([c.u, c.v + o * 9, o * 7]), (.008, .30, 1), 704, 3)
        rgb = ramp(.42 + .30 * (o - .5) + .75 * (g - .5) + .25 * (big - .5) + .1 * (c.fine - .5), "MUD WOOD_DARK WOOD VARNISH DIRT STRAW".split())
        if edge:
            return mix(rgb, "MUD", ss(.4, .7, mid) * .5)
        rub = spot(c.u, c.v, c.w * .5, c.h * .10, .34, .16) + spot(c.u, c.v, c.w * .5, c.h * .92, .36, .16)
        rgb = mix(rgb, "SILICATE_DARK", ss(.2, .8, rub + .7 * (mid - .5)) * .55)
        rgb = mix(rgb, "COAL", (np.abs(c.u % .141 - .003) < .0032) * .95)
        r = np.random.default_rng(705)
        rgb = scratches(c, rgb, r, 26, "MUD", .65)
        q = np.hypot(c.u - .47, (c.v - .26) * 1.3) + .06 * (mid - .5)           # something red, long ago
        rgb = mix(rgb, "BRICK_SOOT", (q < .10) * .40 + (np.abs(q - .10) < .006) * .45)
        cut = write(c, "ТУТ БЫЛ КОЛЯ", .10, .575, .0235, .0050, 7, .07, .03)
        rgb = mix(rgb, "STRAW", np.roll(cut, 2, 0) * .5)
        rgb = mix(rgb, "COAL", cut * .85)
        return burns(c, rings(c, rgb, r, 6), r, 3)
    # laminate: T1 one that was cream, T4 a grey-blue one, stained by tea
    names = "WALLPAPER_DARK WALLPAPER WALLPAPER_LIGHT WHITEWASH_LIGHT" if own == 0 else "LEAD_GREY SILICATE GLASS_BLOCK SILICATE_LIGHT"
    if edge:                                                           # a metal strip once; sawdust now
        return np.where((mid > .55)[..., None], ramp(.4 + .4 * c.fine, ["LEAD_GREY", "SILICATE"]), chip * .8)
    rgb = ramp(.62 + .6 * (big - .5) + .3 * (mid - .5) + .1 * (c.fine - .5), names.split())
    fleck = kit.n3(np.dstack([c.u, c.v, c.u * 0]), (.010, .005, 1), 706, 1)
    rgb = mix(rgb, names.split()[0], (fleck > .78) * .22)
    r = np.random.default_rng(710 + own)
    rub = np.maximum(spot(c.u, c.v, c.w * .16, c.h * .5, .22, .34), spot(c.u, c.v, c.w * .84, c.h * .5, .22, .34))          # forearms: the pattern is gone, dirt went in
    rgb = mix(rgb, "WOOD", ss(.15, .75, rub + .8 * (mid - .5)) * (.55 if own else .35))
    rgb = scratches(c, rgb, r, 40, "WOOD_DARK", .55)
    rgb = rings(c, rgb, r, 11 if own else 6, "WOOD_DARK")
    rgb = burns(c, rgb, r, 6 if own else 3)
    e = np.minimum(np.minimum(c.u, c.w - c.u), np.minimum(c.v, c.h - c.v))
    corner = np.hypot(np.minimum(c.u, c.w - c.u), np.minimum(c.v, c.h - c.v))
    gone = (e + .022 * (mid - .5) + .012 * (small - .5) < -.001) | (corner + .07 * (mid - .5) < (.040 if own else .028))
    if own:                                                            # a whole piece snapped off, at the side where nobody sits
        gone = gone | (np.hypot((c.u - .43) / 1.9, c.v) + .03 * (mid - .5) < .046)
    rgb = np.where(gone[..., None], chip, rgb)
    rgb = mix(rgb, "COAL", (gone & ~np.roll(gone, 3, 0)) * .7)
    return mix(rgb, "MUD", ss(.10, .0, e + .08 * (mid - .5)) * .30)


def oilcloth(c, own=1, **_):
    """Printed oilcloth: T2 checked, T5 with little flowers. The print is wiped away where elbows and rags go; it cracks along the table's edge."""
    big, mid, small = loc(c, .30, .30, 721, own), loc(c, .07, .07, 722, own), loc(c, .018, .018, 723, own, 2)
    base = ramp(.55 + .7 * (big - .5) + .35 * (mid - .5) + .1 * (c.fine - .5), "WALLPAPER_DARK WALLPAPER WALLPAPER_LIGHT WHITEWASH_LIGHT".split())
    if own == 1:
        s = .064
        a, b = (c.u % s) < s / 2, (c.v % s) < s / 2
        pr = .45 * a + .45 * b
        ink = "OXIDE_RED"
    else:
        s = .088
        row = np.floor(c.v / s)
        u, v = (c.u + s / 2 * (row % 2)) % s - s / 2, c.v % s - s / 2
        d, q = np.hypot(u, v), np.arctan2(v, u)
        pr = .85 * ((d < .019 * (.6 + .4 * np.abs(np.cos(q * 2.5)))) & (d > .005)) + .6 * ((np.abs(u - .4 * v - .012) < .003) & (v > .010) & (v < .036))
        ink = "BUM_BEANIE_B"
    m, k = c.w / 2, c.h / 2
    flat = np.maximum(np.abs(c.u - m) - .357, np.abs(c.v - k) - .357)          # below 0 on the table, above on what hangs
    wiped = .62 * ss(.30, .05, np.hypot(c.u - m, c.v - k)) + .9 * (mid - .5) + .5 * (big - .5)
    seats = np.maximum(spot(c.u, c.v, m, k - .28, .26, .15), spot(c.u, c.v, m, k + .28, .26, .15)) if own == 1 else np.maximum(spot(c.u, c.v, m - .28, k, .15, .26), spot(c.u, c.v, m + .28, k, .15, .26))
    rgb = mix(base, ink, pr * np.clip(1 - np.maximum(ss(.25, .75, wiped), .9 * ss(.1, .7, seats + .7 * (mid - .5))), .12, 1) * .85)
    rgb = mix(rgb, "WOOD", ss(.55, .80, .5 * big + .5 * mid) * .4)
    r = np.random.default_rng(730 + own)
    crack = (np.abs(flat + .006 * (small - .5)) < .0045) & (mid > .36)            # its fold over the table's edge has cracked to the weave
    rgb = mix(rgb, "WOOL_DARK", crack * .8)
    rgb = mix(rgb, "MUD", ((flat > .004) & (flat < .016)) * .35)
    inside = flat < -.02
    rgb = np.where(inside[..., None], scratches(c, rings(c, rgb, r, 9, "WOOD_DARK", .65), r, 18, "WOOD_DARK", .5), rgb)
    for _i in range(4):                                                # burnt through to the board
        u, v = m + r.uniform(-.30, .30), k + r.uniform(-.30, .30)
        d = np.hypot(c.u - u, (c.v - v) * 1.3) + .006 * (small - .5)
        rgb = mix(rgb, "RUST", ss(.021, .010, d) * .8)
        rgb = mix(rgb, "COAL", (d < .0085) * .95)
    cut = c.strokes([[(m + .06, k - .16), (m + .10, k - .02), (m + .09, k + .05)]] if own == 1 else [[(m - .20, k + .19), (m + .02, k + .22)]], .0065)
    rgb = mix(rgb, "WOOD_DARK", cut * .9)
    if own == 1:                                                       # mended with sticking plaster
        for q, dv in ((.2, -.11), (-.15, .0)):
            a, b = (c.u - m - .085) * np.cos(q) + (c.v - k - dv) * np.sin(q), (c.v - k - dv) * np.cos(q) - (c.u - m - .085) * np.sin(q)
            on = (np.abs(a) < .046) & (np.abs(b) < .012)
            rgb = np.where(on[..., None], ramp(.5 + .6 * (small - .5), ["WALLPAPER_DARK", "PAPER", "WALLPAPER_LIGHT"]), rgb)
    return mix(rgb, "MUD", ss(.07, .115, flat + .05 * (mid - .5)) * .65)          # the hem: knees and floor cloths


def wad(c, rgb):
    ln = (np.abs(c.v % .014 - .007) < .0022) * (c.n(.02, 741, 2) > .4)
    return mix(rgb, "SOOT", ln * .6 * (c.face == "+y"))


# ================================================================ chairs

PLY = ("WOOD_DARK VARNISH VARNISH_LIGHT RUST_BRIGHT", "MUD WOOD_DARK VARNISH VARNISH_LIGHT", "WOOD_DARK WOOD STRAW WALLPAPER", "MUD WOOD_DARK WOOD VARNISH")


def plyseat(c, own=0, side="seat", edge=False, **_):
    """Bent plywood under old varnish: worn pale where people sit and lean, veneer chipped off the rim."""
    names = PLY[own * 3 % 4].split()
    big, mid, small = loc(c, .16, .16, 751, own), loc(c, .05, .05, 752, own), loc(c, .014, .014, 753, own, 2)
    if edge and c.face != "sheet":                                      # its under side: never varnished, only thumbed; plain to see on the chairs put up
        g = loc(c, .012, .30, 754, own)
        return mix(ramp(.40 + .7 * (g - .5) + .5 * (big - .5) + .1 * (c.fine - .5), "WOOD_DARK WOOD DIRT WHITEWASH_DARK".split()), "MUD", ss(.55, .75, mid) * .4)
    if edge or side == "edge":                                          # the glued layers
        t = .35 + .5 * (np.sin(c.v * 1700) > 0) + .4 * (mid - .5)
        return mix(ramp(t, "MUD WOOD_DARK WOOD STRAW".split()), "COAL", (small > .7) * .5)
    g = loc(c, .012, .30, 754, own) if side == "seat" else loc(c, .30, .012, 754, own)
    rgb = ramp(.52 + .7 * (g - .5) + .35 * (big - .5) + .1 * (c.fine - .5), names)
    r = np.random.default_rng(760 + own * 3 + (side == "behind"))
    if side == "seat":
        rub = spot(c.u, c.v, c.w * r.uniform(.42, .58), c.h * .52, .20, .21)
    else:
        rub = spot(c.u, c.v, c.w * r.uniform(.4, .6), c.h * .35, .20, .12) * (.9 if side == "front" else .5)
    w = rub + .9 * (mid - .5) + .4 * (small - .5)
    rgb = mix(rgb, "STRAW", ss(.30, .55, w) * .35)
    raw = w > .62
    rgb = np.where(raw[..., None], ramp(.5 + .8 * (g - .5) + .3 * (mid - .5), "WOOD_DARK DIRT SILICATE_DARK WHITEWASH_DARK".split()), rgb)
    rgb = mix(rgb, "MUD", (raw & ~np.roll(raw, 2, 0)) * .5)
    e = np.minimum(np.minimum(c.u, c.w - c.u), np.minimum(c.v, c.h - c.v))
    chips = e + .045 * (mid - .5) + .02 * (small - .5) < .002
    rgb = np.where(chips[..., None], ramp(c.fine, ["WOOD", "STRAW"]), rgb)
    rgb = mix(rgb, "COAL", (chips & ~np.roll(chips, 2, 0)) * .7)
    rgb = scratches(c, rgb, r, 12, "MUD", .7)
    for u in (.07, .93):                                               # the rivets on the tube
        for v in ((.16, .84) if side == "seat" else (.5,)):
            d = np.hypot(c.u - u * c.w, c.v - v * c.h)
            rgb = mix(rgb, "MUD", ss(.018, .006, d) * .7)
            rgb = mix(rgb, "LEAD_GREY", (d < .007) * .9)
    if own == 5 and side == "seat":                                      # split from the front, held by tape
        ln = c.strokes([[(c.w * .60, c.h), (c.w * .57, c.h * .7), (c.w * .62, c.h * .42)]], .007)
        rgb = mix(rgb, "COAL", ln * .95)
        rgb = tape(c, rgb, ((c.w * .60, c.h * .80, .12, .15), (c.w * .59, c.h * .60, -.22, .13)))
    if own == 6 and side == "front":
        rgb = mix(rgb, "BLUEPRINT", write(c, "ТАНЯ!", .11, .07, .023, .0055, 5, .06, .04) * .75)
    return mix(rgb, "MUD", ss(.05, 0, e + .06 * (mid - .5)) * .4)


def tape(c, rgb, strips):
    """Strips of grey sticking tape: (u, v, turned, half length)."""
    for u, v, q, L in strips:
        a, b = (c.u - u) * np.cos(q) + (c.v - v) * np.sin(q), (c.v - v) * np.cos(q) - (c.u - u) * np.sin(q)
        on = (np.abs(b) < .021) & (np.abs(a) < L + .006 * np.sin(b * 700))
        t = .55 + .8 * (loc(c, .03, .03, 771) - .5) + .25 * (c.fine - .5) - .4 * ss(.013, .021, np.abs(b))
        rgb = np.where(on[..., None], ramp(t, "SOOT CONCRETE_DARK FENCE_GREY CONCRETE".split()), rgb)
        rgb = mix(rgb, "COAL", ((np.abs(np.abs(b) - .021) < .002) & (np.abs(a) < L)) * .6)
    return rgb


def vinyl(c, own=0, edge=False, **_):
    """Padded leatherette, split by keys in back pockets; the stuffing looks out."""
    names = "SOOT BRICK_SOOT BUM_SCARF OXIDE_RED" if own == 4 else "GUARD_COAT_DARK GUARD_OLD_COAT_DARK GUARD_OLD_COAT GUARD_OLD_CAP_CROWN"
    big, mid, small = loc(c, .16, .16, 781, own), loc(c, .05, .05, 782, own), loc(c, .014, .014, 783, own, 2)
    rgb = ramp(.50 + .5 * (big - .5) + .3 * (mid - .5) + .14 * (c.fine - .5), names.split())
    if edge:
        return mix(rgb, "MUD", ss(.4, .7, mid) * .5)
    r = np.random.default_rng(790 + own)
    rgb = mix(rgb, "WALLPAPER_DARK", ss(.35, .8, spot(c.u, c.v, c.w * .5, c.h * .5, .19, .19) + .7 * (mid - .5)) * .4)
    cr = np.abs(loc(c, .05, .035, 784, own) - .5) < .018                        # crazed skin
    rgb = mix(rgb, "COAL", cr * .55)
    P = (c.w * (.60 if own == 4 else .36), c.h * .45)
    d = np.hypot((c.u - P[0]) * .75, c.v - P[1]) + .11 * (mid - .5)
    ln = c.strokes([[P, (P[0] + .10, P[1] + .05), (P[0] + .15, P[1] + .15)], [P, (P[0] - .09, P[1] + .07)], [P, (P[0] + .01, P[1] - .12)]], .009) > .5
    hole = (d < .050) | ln
    foam = ramp(.5 + .9 * (small - .5) + .3 * (c.fine - .5), "WOOD WOOL_DARK WOOL WALLPAPER_LIGHT".split())
    rgb = np.where(hole[..., None], foam, rgb)
    rgb = mix(rgb, "COAL", (hole & ~np.roll(hole, 3, 0)) * .8)
    if own != 4:
        rgb = tape(c, rgb, ((c.w * .55, c.h * .66, .35, .13), (c.w * .50, c.h * .30, -.5, .11), (c.w * .70, c.h * .45, 1.3, .10)))
    e = np.minimum(np.minimum(c.u, c.w - c.u), np.minimum(c.v, c.h - c.v))
    tack = np.hypot((np.where((e == c.u) | (e == c.w - c.u), c.v, c.u)) % .042 - .021, e - .012)
    rgb = mix(rgb, "GUARD_BRASS", (tack < .0055) * (mid > .36) * .85)
    return scratches(c, rgb, r, 8, "COAL", .6)


def plank(c, own=0, **_):
    """The seat of a wooden chair: three boards, one new, polished by trousers."""
    big, mid = loc(c, .2, .2, 801, own), loc(c, .05, .05, 802, own)
    n = np.floor(c.u / .141)
    g = kit.n3(np.dstack([c.u, c.v + n * 5 + own, n * 3]), (.009, .3, 1), 803, 3)
    fresh = (n == 2) & (own % 2 == 1)
    t = .5 + .8 * (g - .5) + .3 * (big - .5) + .1 * (c.fine - .5)
    rgb = np.where(fresh[..., None], ramp(t, "WOOD VARNISH_LIGHT STRAW WALLPAPER_LIGHT".split()), ramp(t, "MUD WOOD_DARK VARNISH VARNISH_LIGHT".split()))
    if c.face != "+y":
        return mix(rgb, "MUD", ss(.4, .7, mid) * .5)
    w = spot(c.u, c.v, c.w * .5, c.h * .5, .21, .20) + .9 * (mid - .5)
    rgb = mix(rgb, "DIRT", (w > .50) * ~fresh * .6)
    rgb = mix(rgb, "STRAW", (w > .72) * .5)
    rgb = mix(rgb, "COAL", (np.abs(c.u % .141 - .002) < .003) * .95)
    r = np.random.default_rng(810 + own)
    rgb = scratches(c, rgb, r, 14, "MUD", .7)
    for u in (.05, .118, .19, .25, .33, .39):
        for v in (.028, c.h - .030):
            rgb = mix(rgb, "TAR", (np.hypot(c.u - u - r.normal(0, .004), c.v - v - r.normal(0, .004)) < .0055) * .95)
    return rgb


def slat(c, rgb):
    mid = c.n(.05, 821, 3)
    rgb = mix(rgb, "STRAW", ss(.4, .75, spot(c.u, c.v, c.w * .5, c.h * .3, .16, .05) + .7 * (mid - .5)) * .45)
    return scratches(c, rgb, np.random.default_rng(822), 6, "MUD", .7)


def wire(c, rgb):
    return mix(rgb, "COAL", (np.abs((c.v + c.u * .04) % .0075 - .00375) < .0013) * .9)


# ================================================================ small things

DOTS = {0: (), 1: ((0, 0),), 2: ((-1, -1), (1, 1)), 3: ((-1, -1), (0, 0), (1, 1)), 4: ((-1, -1), (1, 1), (-1, 1), (1, -1)), 5: ((-1, -1), (1, 1), (-1, 1), (1, -1), (0, 0)),
        6: ((-1, -1), (1, 1), (-1, 1), (1, -1), (-1, 0), (1, 0))}


def domino(c, dots=None, **_):
    """Black plastic, thumbed grey, white dots half rubbed out."""
    rgb = ramp(.45 + .6 * (c.n(.012, 831, 2) - .5) + .3 * (c.fine - .5), "NEAR_BLACK COAL SOOT CINDER".split())
    rgb = mix(rgb, "MORTAR_GREY", ss(.0035, 0, c.edge) * .7)
    if c.face != "+y":
        return rgb
    if dots:
        rgb = mix(rgb, "WHITEWASH_DARK", (np.abs(c.u - c.w / 2) < .0010) * .9)
        for k, n in enumerate(dots):
            for a, b in DOTS[n]:
                d = np.hypot(c.u - c.w * (.25 + .5 * k) - b * .0066, c.v - c.h / 2 - a * .0066)
                rgb = mix(rgb, "TEXT_PAPER", (d < .0025) * 1.0)
    return rgb


def pressed(c, rgb):
    """Brown pressed glass: ribs that catch the light."""
    if c.face != "skin":
        return rgb
    return mix(rgb, "STRAW", (np.sin(c.u / c.w * 2 * np.pi * 14) > .55) * (c.v < c.h * .55) * .55)


def pages(c, rgb):
    return mix(rgb, "WOOD", (np.abs(c.v % .003 - .0015) < .0006) * .6)


def news(c, _):
    """A local paper folded to its small ads. The name and every ad are invented."""
    rgb = bar.sheet("SILICATE_DARK WHITEWASH_DARK SILICATE_LIGHT SILICATE_LIGHT", .35)(c)
    r = np.random.default_rng(841)
    ink = np.maximum(write(c, "ВЕСТИ С ПЕРРОНА", .012, .012, .0088, .0032, 1, .01), c.strokes([[(.008, .031), (.198, .031)], [(.008, .034), (.198, .034)], [(.071, .040), (.071, .280)], [(.138, .040), (.138, .280)]], .0014))
    ads = (("КУПЛЮ", "ГАРАЖ"), ("ПРОДАМ", "ПАЛЬТО"), ("ПРОПАЛ", "КОТ"), ("СДАМ", "УГОЛ"), ("ИЩУ", "МУЖА"), ("МЕНЯЮ", "ДИВАН"), ("ОТДАМ", "БАЯН"), ("НУЖЕН", "ШОФЕР"), ("КУПЛЮ", "ШИНЫ"))
    for i, (a, b) in enumerate(ads):
        u, v = .012 + .0665 * (i % 3), .042 + .080 * (i // 3)
        ink = np.maximum(ink, write(c, a, u, v, .0062, .0022, 10 + i, .01))
        ink = np.maximum(ink, write(c, b, u, v + .012, .0062, .0022, 30 + i, .01))
        for k in range(8):                                              # the rest too small to read
            y, x = v + .028 + k * .0058, u
            while x < u + (.050 if k < 7 else .025):
                L = r.uniform(.004, .012)
                ink = np.maximum(ink, c.strokes([[(x, y), (x + L, y)]], .0020) * (c.fine > .25) * .75)
                x += L + .003
    rgb = mix(rgb, "SOOT", ink * .9)
    u, v = .012 + .0665 + .026, .042 + .080 + .030                         # somebody thought about it
    rgb = mix(rgb, "GUARD_ARMBAND", c.strokes([[(u + .036 * np.cos(a) * (1 + .02 * a), v + .041 * np.sin(a)) for a in np.linspace(.3, 7.1, 22)]], .0030) * .9)
    q = np.hypot(c.u - .165, c.v - .235)
    rgb = mix(rgb, "VARNISH", (np.abs(q - .036) < .0028) * (c.n(.02, 842, 2) > .4) * .6)
    rgb = bar.fold(c, rgb, us=(.104,), vs=(.146,))
    return rgb


def tweed(c, rgb):
    """Herringbone gone greasy; round the band the little squares taxi drivers sewed on."""
    if c.face == "skin":
        w = .5 + .5 * np.sin((c.v + .5 * np.abs(c.u % .022 - .011)) * 900)
        rgb = mix(rgb, "GUARD_FUR", w * .55)
        k = np.floor(c.u / (c.w / 34)) + np.floor((c.v - .004) / .0085)
        band = (c.v > .004) & (c.v < .021)
        rgb = np.where(band[..., None], np.where((k % 2 == 0)[..., None], kit.col("SILICATE_DARK"), kit.col("COAL")), rgb)
        rgb = mix(rgb, "COAL", (np.abs(c.u % (c.w / 8) - .002) < .0018) * (c.v > .03) * .7)
    return mix(rgb, "WALLPAPER_DARK", ss(.5, .8, c.n(.04, 851, 3)) * .4)


def peak(c, rgb):
    e = np.minimum(np.minimum(c.u, c.w - c.u), c.h - c.v)
    return mix(rgb, "WHITEWASH_DARK", ss(.009, .002, e + .006 * (c.n(.012, 852, 2) - .5)) * .75)


# ================================================================ by the walls

def enamel(c, part="body", box=(0, 1, 1), **_):
    """Thick factory enamel, once white. Fridge: grease round the pull, rust along its foot and door rim. Shade: green-grey never, just dirt and black chips."""
    x, y = c.P[..., 0], c.P[..., 1]
    big, mid, small = c.n(.40, 861, 3), c.n(.075, 862, 3), c.n(.022, 863, 2)
    if part == "inside":                                               # lit from below by its own bulb
        return ramp(.95 - .75 * c.v / c.h + .5 * (mid - .5) + .15 * (c.fine - .5), "WALLPAPER_DARK WALLPAPER WALLPAPER_LIGHT PAPER".split())
    t = .66 + .45 * (big - .5) + .22 * (mid - .5) + .10 * (c.fine - .5)
    rgb = ramp(t, ("LEAD_GREY GUARD_OLD_CAP_TOP PHONE_GREY SILICATE" if part == "shade" else "WALLPAPER_DARK WHITEWASH_DARK WALLPAPER_LIGHT SILICATE_LIGHT WHITEWASH_LIGHT").split())
    if part == "shade":
        hold = mid + .5 * (small - .5) + .35 * ss(.05, .0, c.v)
        rgb = np.where((hold > .74)[..., None], ramp(c.fine, ["COAL", "SOOT", "RUST"]), rgb)
        return mix(rgb, "MUD", ss(.4, .7, big) * .35)
    x0, x1, h = box
    foot = ss(.45, .10, y)
    rgb = mix(rgb, "WALLPAPER", ss(.60, .72, c.n((.02, .35, .02), 864, 2)) * .45)         # years of things that ran down
    seam = np.minimum(np.minimum(x - x0, x1 - x), np.minimum(y - .135, h - .105 - y)) if part == "door" else np.full(x.shape, 9.0)
    hold = .62 * mid + .30 * big + .16 * (small - .5) + .16 * foot + .16 * ss(.030, .0, seam)
    bare = hold > .72
    run = ss(.66, .80, c.n((.025, .5, .025), 865, 2)) * foot
    rgb = mix(rgb, "RUST", run * .6)
    rgb = np.where(bare[..., None], ramp(.45 + .9 * (small - .5) + .3 * (c.fine - .5), "COAL SOOT RUST RUST_BRIGHT".split()), rgb)
    rgb = mix(rgb, "RUST", (~bare & (hold > .685)) * .5)
    if part == "door":
        hand = spot(x, y, x1 - .10, .90, .15, .26) + .7 * (mid - .5)
        rgb = mix(rgb, "WOOD", ss(.15, .7, hand) * .7)
        r = np.random.default_rng(866)
        for a, b, q in zip(r.uniform(x0 + .08, x1 - .1, 6), r.uniform(.2, .6, 6), r.uniform(.02, .045, 6)):       # kicked shut: dents
            d = np.hypot(x - a, (y - b) * 1.2) / q
            rgb = mix(rgb, "WOOD_DARK", ss(1, .3, d) * .4)
            rgb = mix(rgb, "WHITEWASH_LIGHT", (np.abs(d - 1) < .12) * (y > b) * .4)
        u0 = (x0 - x[0, 0]) + c.u[0, 0]
        v0 = y[0, 0] - 1.205 + c.v[0, 0]
        plate = c.rect(u0 + .060, v0, u0 + .262, v0 + .052, .002)          # its name: invented, half the chrome is gone
        rgb = np.where((plate > 0)[..., None], ramp(.5 + .7 * (small - .5), ["LEAD_GREY", "SILICATE", "ALUMINIUM"]), rgb)
        rgb = mix(rgb, "GUARD_ARMBAND", write(c, "СУГРОБ", u0 + .074, v0 + .010, .0225, .0062, 3, .015) * .95)
        rgb = mix(rgb, "COAL", (np.hypot(c.u - u0 - .254, c.v - v0 - .008) < .004) * .9)
    else:
        rgb = mix(rgb, "MUD", ss(.35, .9, c.N[..., 1]) * ss(.35, .7, mid) * .55)       # greasy dust on top
    return rgb


def rack(c, rgb):
    mid = c.n(.05, 871, 3)
    if c.face == "+z":
        r = np.random.default_rng(872)
        for u in (.10, .27, .45, .80):                                    # each hook has polished its own spot
            rgb = mix(rgb, "WOOD_DARK", spot(c.u, c.v, u, .07, .05, .06) * .7)
        rgb = mix(rgb, "TAR", np.maximum(c.disc(.62, .045, .005), c.disc(.62, .070, .005)))   # one hook is gone, its screws' holes stayed
        rgb = mix(rgb, "WALLPAPER_LIGHT", (np.hypot((c.u - .62) / .7, c.v - .057) < .026) * (mid > .4) * .35)
        rgb = scratches(c, rgb, r, 10, "MUD", .6)
    return rgb


def jacket(c, sleeve=False, **_):
    """A work jacket of thin blue-grey canvas, washed pale on the folds, black at cuffs and pockets."""
    big, mid, small = c.n(.22, 881, 3), c.n(.05, 882, 3), c.n(.014, 883, 2)
    names = "GUARD_OLD_COAT_DARK GUARD_OLD_COAT GUARD_OLD_CAP_CROWN GUARD_OLD_CAP_TOP PHONE_GREY".split()
    weave = .05 * ((c.u % .006 < .003) ^ (c.v % .006 < .003))
    t = .38 + .5 * (big - .5) + .35 * (mid - .5) + weave + .1 * (c.fine - .5)
    if sleeve:
        a = c.v / c.h
        t = t + .16 * np.sin(c.u / c.w * 12.6 + 3 * mid)
        rgb = ramp(t, names)
        patch = (np.abs(a - .52) < .11) & (np.abs(c.u / c.w - .30 + .02 * (small - .5)) < .19)        # an elbow patch in another cloth
        rgb = np.where(patch[..., None], ramp(.4 + .6 * (mid - .5) + .2 * (c.fine - .5), ["COAL", "MUD", "GUARD_FUR_DARK"]), rgb)
        return mix(rgb, "MUD", ss(.80, 1.0, a + .15 * (mid - .5)) * .7)
    x = c.u - c.w / 2
    fold = np.abs(np.sin(x * 34 + 2.5 * big + c.v * 1.5))
    rgb = ramp(t + .22 * (fold - .5) * ss(.12, .35, c.v), names)
    flap = x + .010 * np.sin(c.v * 9)
    rgb = mix(rgb, "NEAR_BLACK", (np.abs(flap) < .0045) * .9)                                      # the front, unbuttoned halfway
    rgb = mix(rgb, names[3], ((flap > .0045) & (flap < .011)) * .5)
    for v in (.16, .30, .44, .58):
        gone = v == .44
        d = np.hypot(x - .022, c.v - v)
        rgb = mix(rgb, "COAL", (d < (.0035 if gone else .0095)) * .95)
        rgb = mix(rgb, "MORTAR_GREY", (np.hypot(x - .024, c.v - v - .003) < .0032) * (not gone) * .7)
    for s in (-1, 1):                                                   # pockets, full of small change once
        a, b = s * x - .105, c.v - .500
        edge = (np.maximum(np.abs(a) / .062, np.abs(b) / .070) > .94) & (np.abs(a) < .062) & (np.abs(b) < .070)
        rgb = mix(rgb, "GUARD_COAT_DARK", edge * .85)
        rgb = mix(rgb, "MUD", spot(a, b, 0, -.055, .075, .040) * .8)
    a, b = x + .10, c.v - .235                                              # breast pocket with a pencil-sharp ink stain
    rgb = mix(rgb, "GUARD_COAT_DARK", ((np.abs(a) < .046) & (np.abs(b) < .046) & (np.maximum(np.abs(a), np.abs(b)) > .042)) * .85)
    rgb = mix(rgb, "GUARD_ARMBAND", (np.hypot(a - .01, (b - .045) * .7) + .02 * (small - .5) < .017) * .8)
    rgb = mix(rgb, "WALLPAPER_DARK", ss(.62, .78, .5 * big + .5 * mid) * .4)
    return mix(rgb, "MUD", ss(.10, .0, c.h - c.v + .06 * (mid - .5)) * .6)


kit.MATS.update(tabletop=tabletop, oilcloth=oilcloth, plyseat=plyseat, vinyl=vinyl, plank=plank, domino=domino, enamel=enamel, jacket=jacket)
