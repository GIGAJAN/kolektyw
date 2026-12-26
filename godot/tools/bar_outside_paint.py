"""Paint for the outside of the station bar (#1123): one material, `outside`, laid out over the whole building and yard by the place of every spot (metres, see bar_shapes.py).
Dirt has its reasons: mud and damp from the ground, dark runs under the eaves and off the ends of sills, soot by the stovepipe, moss where the roof stays wet, grass worn off where people walk.
Bricks, render, runs and cracks are the depot canteen's (depot_canteen_paint.py, accepted there); the band, the roof, the ground and the words are the bar's own. Palette names only.
"""
import numpy as np
import cellar_props_kit as kit
import depot_canteen_paint as wallkit
from bar_paint import spot, way, write
from cellar_props_kit import _hash, mix, ramp, ss
from depot_canteen_paint import along, bricks, crack, shape, spread

BLUE = "GUARD_OLD_COAT BUM_BEANIE_B GUARD_OLD_CAP_CROWN GUARD_OLD_CAP_TOP PHONE_GREY".split()
BAND = 1.22                                                            # the painted band goes up to here
#       where water comes down: u, from y, length, width, strength
RUNS = {"front": [(.35, 4.0, 2.6, .20, .9), (3.55, 4.0, 1.5, .13, .8), (8.98, 3.9, 3.2, .20, 1.0), (5.2, 4.0, .5, .3, .7), (7.6, 4.0, .5, .22, .6), (3.93, .70, .5, .10, .9), (8.78, .70, .55, .12, 1.0), (1.9, 2.72, 1.9, .10, .7), (3.42, 2.72, 1.5, .12, .8)],
        "back": [(.25, 2.7, 2.4, .26, 1.0), (2.05, 1.45, .8, .09, .8), (2.75, 1.45, 1.0, .10, .9), (5.9, 2.75, 1.3, .16, .8), (7.0, 2.75, 2.2, .30, 1.0), (3.3, 2.75, 1.2, .14, .6), (9.2, 2.7, 2.3, .16, .8)],
        "west": [(.25, 2.8, 2.4, .22, 1.0), (2.7, 3.2, 1.6, .16, .7), (6.6, 3.9, 3.2, .16, .8), (4.9, 3.6, 1.5, .12, .6)],
        "east": [(.3, 3.9, 3.2, .16, .8), (3.0, 3.4, 1.9, .20, .8), (6.65, 2.8, 2.5, .24, 1.0), (5.2, 3.0, 1.2, .13, .6)]}


def render(c, tone=0.0):
    """Cement render nobody has limewashed for twenty years: grey and brown, patched, its last coat hanging on in flakes."""
    big, mid = c.n(1.5, 211, 3), c.n(.33, 212, 3)
    t = .46 + .55 * (big - .5) + .30 * (mid - .5) + .05 * c.photo("worn_plaster_wall", 4.6) + .13 * (c.fine - .5) + tone
    bare = ramp(t, "MORTAR_DARK CONCRETE_DARK SILICATE_DARK MORTAR_GREY FENCE_GREY SILICATE".split())
    wash = ramp(t + .04, "DIRT SILICATE_DARK SILICATE WHITEWASH_DARK SILICATE_LIGHT PLASTER".split())
    flake = .55 * c.n(.85, 213, 2) + .45 * c.n((.13, .10, .13), 214, 3)
    on = (flake < .53).astype(float)
    rgb = bare * (1 - on[..., None]) + wash * on[..., None]
    return mix(rgb, "MORTAR_DARK", np.clip(on - np.roll(on, -1, 0), 0, 1) * .5)


def foot(c, rgb, y, k=1.0):
    """Rain throws mud at a wall that has no pavement: brown to the knee, damp to the waist, a salt line, moss in the wettest corners only."""
    rise = .95 + 1.0 * (c.n((1.1, 9.0, 1.1), 221, 2) - .5) + .30 * (c.n(.13, 222, 3) - .5)
    wet = ss(rise + .20, rise - .40, y) * k
    rgb = mix(rgb, ramp(.5 + .8 * (c.n(.10, 223, 3) - .5) + .3 * (c.fine - .5), ["TAR", "SOOT", "CINDER", "DIRT"]), wet * .50)
    salt = np.exp(-((y - rise - .12) / .03) ** 2) * (c.n(.05, 224, 2) > .5)
    rgb = mix(rgb, "WHITEWASH_DARK", salt * .35 * k)
    splash = ss(.62, .10, y - .5 * (c.n(.09, 225, 3) - .5))
    rgb = mix(rgb, ramp(.5 + .9 * (c.n(.06, 226, 2) - .5) + .3 * (c.fine - .5), ["MUD", "MUD", "WOOD_DARK", "DIRT"]), splash * .78 * k)
    moss = (c.n(.13, 227, 3) - .32 * ss(.1, 1.0, y) + .10 * (c.n(1.2, 229, 2) - .5) > .74) * ss(1.2, .4, y)
    return mix(rgb, ramp(c.fine, ["MOSS", "GRASS_DARK", "MOSS"]), moss * .6)


def eaves(c, rgb, y, top):
    s, reach = c.n((.07, 7.0, .07), 231, 2), .35 + 2.0 * c.n((.22, 50.0, .22), 232, 2)
    k = ss(.50, .72, s) * ss(top - reach, top, y)
    rgb = mix(rgb, ramp(c.fine, ["TAR", "SOOT"]), k * .62)
    return mix(rgb, "TAR", ss(top - .42, top, y - .3 * (c.n(.2, 233) - .5)) * .50)


def wall(c, side, box, **_):
    u, y = box[0] + c.u, box[3] - c.v
    top = side.tops[0] + (side.tops[1] - side.tops[0]) * u / side.length
    rgb = render(c)
    # the band: dull blue oil paint, brushed on up to a line somebody drew by eye; it comes off with the render's skin
    line = BAND + .012 * np.sin(u * 1.3) + .008 * np.sin(u * 4.1 + 1)
    big, mid = c.n(.55, 251, 3), c.n(.10, 252, 3)
    skin = ramp(.50 + .55 * (big - .5) + .22 * (mid - .5) + .14 * (c.fine - .5), BLUE)
    hold = .52 * big + .42 * mid + .10 * c.n(.035, 253, 2) + .16 * ss(.75, .40, y)
    on = (y < line) & (hold < .585)
    rgb = np.where(on[..., None], skin, rgb)
    rgb = mix(rgb, "TAR", (on & ~np.roll(on, 2, 0) & (y < line - .05)) * .45)
    rgb = mix(rgb, "OXIDE_RED", ((np.abs(y - line - .022) < .017) & (hold < .57)) * .62)       # a thin red line on top of it, once
    for poly in side.openings:
        a = np.array(poly)
        d = np.maximum(np.maximum(a[:, 0].min() - u, u - a[:, 0].max()), np.maximum(a[:, 1].min() - y, y - a[:, 1].max()))
        rgb = mix(rgb, ramp(.5 + .9 * (c.n(.2, 254, 3) - .5), ["SILICATE_DARK", "SILICATE", "WHITEWASH_DARK"]), ((d < .10) & (c.n(.11, 255, 3) < .60)) * .7)
        rgb = mix(rgb, "TAR", ss(.05, .0, d) * .30)
    box = tuple(box)
    cr = {"front": [((3.88, 3.5), 2.2, .7, 1), ((8.82, .72), -.6, .6, 2), ((3.1, 2.05), 1.2, 1.7, 3), ((2.2, 2.05), 2.1, 1.5, 4)], "back": [((2.75, 1.95), 1.0, 1.0, 5), ((6.95, 2.0), .9, .9, 6), ((5.2, .5), 1.4, 1.6, 7)],
          "west": [((2.9, .5), 1.3, 2.2, 8), ((6.0, 3.6), -1.9, 1.7, 9)], "east": [((5.7, .5), 1.7, 1.9, 10), ((.7, 3.7), -1.2, 1.5, 11)]}[side.name]
    for start, a, L, seed in cr:
        rgb = crack(c, rgb, start, a, L, seed, box)
    if side.name == "west":                                            # nobody reads it there
        rgb = mix(rgb, "TAR", write(c, "САНЯ + ЛЮДА", .85 - box[0], box[3] - 1.72, .085, .013, seed=3, tilt=-.05) * (c.n(.05, 257, 2) < .68) * .75)
    if side.name == "front":                                           # hands and shoulders by the door
        fat = np.maximum(spot(u, y, 3.32, 1.25, .34, .55), .8 * spot(u, y, 1.98, 1.35, .30, .5))
        rgb = mix(rgb, "MUD", ss(.12, .8, fat + .5 * (mid - .5)) * .45)
    # brick where the render has gone
    lintel = np.zeros(u.shape, bool)
    stone, _m = bricks(c, along(c), y, tone=-.08, soldier=lintel)
    px, lost = max(1, int(round(.02 / c.px))), np.zeros(u.shape)
    for poly, _d in side.caps:
        lost = np.maximum(lost, shape(c, box, poly))
    near = np.clip(spread(lost, 2 * px) - lost, 0, 1)
    rgb = mix(rgb, "SILICATE_LIGHT", near * (c.n(.07, 256, 2) > .42) * .45)
    rgb = mix(rgb, "TAR", np.clip(spread(lost, 5 * px) - spread(lost, 4 * px), 0, 1) * (c.n(.09, 258, 2) > .50) * .6)
    rgb = rgb * (1 - lost[..., None]) + stone * lost[..., None]
    rgb = mix(rgb, ramp(c.fine, ["SILICATE_DARK", "MORTAR_GREY"]), lost * (c.n(.06, 259, 2) > .73) * (c.n(.4, 260) > .45) * .8)
    rgb = eaves(c, rgb, y, top)
    for q in RUNS[side.name]:
        rgb = wallkit.run(c, rgb, u, y, *q)
    rgb = foot(c, rgb, y)
    shade = np.clip(lost - np.roll(lost, 3 * px, 0), 0, 1)
    return mix(rgb, "COAL", shade * .5)


def plinth(c, side=None, **_):
    y = c.P[..., 1]
    t = .42 + .6 * (c.n(.6, 311, 3) - .5) + .3 * (c.n(.09, 312, 3) - .5) + .06 * c.photo("damaged_concrete_floor", 2.3) + .16 * (c.fine - .5)
    rgb = ramp(t, "TAR CONCRETE_DARK SILICATE_DARK MORTAR_GREY".split())
    tar = c.n(.5, 313, 2) * .6 + .45 * c.n(.07, 314, 3)
    on = tar > .43                                                       # the tar coat, chipped down to cement
    rgb = np.where(on[..., None], ramp(.5 + .7 * (c.n(.12, 315, 2) - .5) + .4 * (c.fine - .5), ["COAL", "FELT_BLACK", "TAR", "FELT_GREY"]), rgb)
    rgb = mix(rgb, "MORTAR_GREY", (~on & np.roll(on, 2, 0)) * .4)
    return foot(c, rgb, y + .10, .85)


def dark(c, **_):
    return ramp(c.fine * .5, ["NEAR_BLACK", "COAL"])


def reveal(c, **_):
    y = c.P[..., 1]
    rgb = render(c, .02)
    rgb = mix(rgb, "TAR", (c.n(.08, 331, 3) > .60) * .55)
    rgb = mix(rgb, "TAR", np.exp(-((y - 1.15) / .4) ** 2) * (.2 + .5 * c.n(.1, 342)))        # hands
    return foot(c, rgb, y) * (.6 if c.N[..., 1].mean() < -.5 else .9)


def zinc(c, tag="zinc", **_):
    """Bare zinc gone white and brown: sill and gutter."""
    big, mid = c.n(.35, 451, 3), c.n(.06, 452, 3)
    rgb = ramp(.48 + .6 * (big - .5) + .3 * (mid - .5) + .15 * (c.fine - .5), ["LEAD_GREY", "MORTAR_GREY", "PHONE_GREY", "ETERNIT_LIGHT"])
    rust = .55 * big + .55 * mid + (.08 if tag == "gutter" else -.02)
    rgb = np.where((rust > .60)[..., None], kit.rust(c, .02), rgb)
    x = along(c)
    rgb = mix(rgb, "TAR", (np.abs((x + .4) % 1.53) < .014) * .8)                                # soldered joints
    if tag == "gutter":
        rgb = mix(rgb, ramp(c.fine, ["MUD", "MOSS"]), ss(.35, .65, np.sin(np.pi * c.v / c.h) - .5 + c.n(.15, 453, 3)) * .55)
    return mix(rgb, "MUD", ss(.45, .75, c.n(.12, 454, 2)) * .45)


def back_door(c, **_):
    """Sheet tin in the last of a grey paint, kicked, chalked by whoever delivers; rust from below."""
    big, mid = c.n(.4, 461, 3), c.n(.08, 462, 3)
    y = c.h - c.v
    rgb = ramp(.45 + .6 * (big - .5) + .25 * (mid - .5) + .13 * (c.fine - .5), ["CINDER", "LEAD_GREY", "GUARD_OLD_CAP_TOP", "MORTAR_GREY"])
    hold = .5 * big + .5 * mid + .30 * ss(.7, .0, y) + .12 * ss(.05, .0, np.minimum(c.u, c.w - c.u))
    bare = hold > .66
    from depot_paint import runs
    rgb = mix(rgb, "RUST", runs(bare.astype(float), .10 * c.dens * kit.SS, .93 + .07 * c.n((.02, 9, .02), 463)) * .6)
    rgb = np.where(bare[..., None], kit.rust(c, .04), rgb)
    rgb = mix(rgb, "TAR", (np.abs(c.v - c.h * .52) < .009) * .7)                                # two sheets
    for a in np.arange(.05, c.w, .13):
        for b in (c.h * .52 - .03, c.h * .52 + .03, .04, c.h - .05):
            rgb = mix(rgb, "TAR", c.disc(a, b, .008))
    rgb = mix(rgb, "WHITEWASH_DARK", write(c, "ПУСТО", .17, .42, .075, .013, seed=8, tilt=.06) * (c.n(.04, 464, 2) < .62) * .8)
    r = np.random.default_rng(41)
    ln = [[(u, c.h - v), (u + r.normal(0, .10), c.h - v + r.normal(0, .03))] for u, v in zip(r.uniform(.05, c.w - .05, 26), np.abs(r.normal(.22, .14, 26)))]
    rgb = mix(rgb, "COAL", c.strokes(ln, .008) * .6)
    fat = spot(c.u, y, c.w - .12, 1.02, .22, .30)
    return mix(rgb, "MUD", ss(.1, .7, fat + .5 * (mid - .5)) * .5)


def pane(c, **_):
    """Glass painted over from inside; a light would only show who is still up."""
    t = .4 + .6 * (c.n(.16, 471, 3) - .5) + .2 * (c.fine - .5)
    rgb = ramp(t, ["CAB_GLASS", "GLASS_DIRTY", "MORTAR_DARK", "WALLPAPER_DARK"])
    rgb = mix(rgb, "COAL", (np.abs(c.u - c.w * .5) < .018) * .9)
    e = np.minimum(np.minimum(c.u, c.w - c.u), np.minimum(c.v, c.h - c.v))
    rgb = mix(rgb, "MUD", ss(.09, .0, e + .05 * (c.n(.05, 472) - .5)) * .7)
    return mix(rgb, "SILICATE", c.strokes([[(.40, .02), (.47, .18), (.45, .30), (.56, .47)], [(.47, .18), (.66, .24)]], .006) * .7)


# ================================================================ the roof

def eternit(c, row=0, col=0, part=None, **_):
    """Grey asbestos-cement, never green as a whole: rain-black in the troughs, pale rubbed crests, moss only where a lap or the low edge stays wet."""
    P = c.P
    x, z = P[..., 0], P[..., 2]
    big, mid, small = c.n(1.1, 501, 3), c.n(.16, 502, 3), c.n(.045, 503, 2)
    own = _hash(np.array(col), np.array(row), np.array(3), 91)
    period, x0 = (.16, -3.35) if part == "canopy" else (.142857, -5.5)
    crest = .5 + .5 * np.cos(2 * np.pi * (x - x0) / period)
    t = .40 + .30 * (own - .5) + .42 * (big - .5) + .20 * (mid - .5) + .30 * (crest - .5) + .13 * (c.fine - .5)
    rgb = ramp(t, "CINDER ETERNIT_DARK ETERNIT_DARK ETERNIT ETERNIT ETERNIT_LIGHT".split())
    if row == 0 and own > .8 or own > .955:                               # a few newer sheets
        rgb = mix(rgb, "ETERNIT_LIGHT", np.full(x.shape, .25))
    rain = ss(.50, .78, c.n((.05, 1, 1.3), 504, 2)) * (1 - .6 * crest)
    rgb = mix(rgb, ramp(c.fine, ["TAR", "SOOT"]), rain * .60)
    lap = c.v if row and row != 9 else np.full(x.shape, 9.0)
    lowend = c.h - c.v
    rgb = mix(rgb, "TAR", ss(.035, .0, lowend + .02 * (mid - .5)) * .7)                         # the sawn edge
    rgb = mix(rgb, "TAR", (np.minimum(c.u, c.w - c.u) < .010) * .7)
    if part != "canopy":
        # moss: along the low edge in thick cushions, in the laps thinner, hardly any further up
        near = ss(2.6, .0, z + .65)
        grow = .62 * mid + .40 * big + .30 * near ** 1.5 + .14 * ss(.30, .0, lowend) * ss(5.5, 1.0, z) - .10 * crest
        m = grow > .80
        rgb = np.where(m[..., None], ramp(.25 + .7 * small + .3 * (c.fine - .5), ["GRASS_DARK", "MOSS", "MOSS", "MOSS_LIGHT"]), rgb)
        rgb = mix(rgb, "TAR", (m & ~np.roll(m, 3, 0)) * .5)
        spots = (c.n(.09, 505, 2) > .80) & ~m                               # lichen in pale rounds
        rgb = mix(rgb, "ETERNIT_LIGHT", spots * .55)
        d = np.hypot(x - 2.4, z - 1.6)
        rgb = mix(rgb, "COAL", ss(1.15, .12, d + .5 * (mid - .5)) * .80)                          # soot round the pipe
    # hook bolts with their rust running down the sheet
    bolts = [(c.w * .19, lowend[0, 0] - .11), (c.w * .74, lowend[0, 0] - .12)] if part != "canopy" else [(.24, c.h - .13), (.80, c.h - .12), (1.36, c.h - .14), (.4, .15), (1.2, .14)]
    for i, (u, v) in enumerate(bolts):
        L = .16 + .22 * _hash(np.array(col), np.array(row), np.array(i), 7)
        run = ss(.030, .006, np.abs(c.u - u) + .02 * (small - .5)) * (c.v > v) * ss(v + L, v, c.v)
        rgb = mix(rgb, "RUST", np.maximum(run, c.disc(u, v, .030) * (small > .35)) * .85)
        rgb = mix(rgb, "RUST_BRIGHT", c.disc(u, v, .016) * .6)
        rgb = mix(rgb, "COAL", c.disc(u, v, .008))
    # what has broken off: corners, edges, and the one sheet that cracked across
    e = np.minimum(np.minimum(c.u, c.w - c.u) + .05, lowend)
    a = (e + .06 * (c.n(.07, 510 + (row * 10 + col) % 7, 2) - .78) > 0)
    if (row, col) in ((0, 2), (3, 7), (0, 8), (3, 3)):
        cu = c.u if col in (2, 7) else c.w - c.u
        a &= (cu * .8 + lowend + .10 * (mid - .5)) > (.24 if col in (2, 3) else .17)
    if part == "canopy":
        a &= (c.w - c.u) * .9 + lowend + .08 * (mid - .5) > .20
    if part in ("a", "b"):
        s = c.v - c.h * .45 - .42 * (c.u - c.w * .5) - .07 * np.sin(c.u * 17) - .05 * np.sin(c.u * 41 + 2)
        a &= s < 0 if part == "a" else s > 0
        rgb = mix(rgb, "ETERNIT_LIGHT", ss(.03, .0, np.abs(s)) * .7)
    elif (row, col) in ((2, 1), (3, 5)):                                   # hair cracks that have not let go yet
        q = [(c.w * .2, 0), (c.w * .32, .4), (c.w * .27, .75), (c.w * .45, 1.2), (c.w * .40, 1.6)]
        rgb = mix(rgb, "COAL", c.strokes([q], .010) * .9)
    return rgb, a.astype(float)


def felt(c, **_):
    big, mid = c.n(.4, 521, 3), c.n(.07, 522, 3)
    rgb = ramp(.45 + .6 * (big - .5) + .3 * (mid - .5) + .2 * (c.fine - .5), ["COAL", "FELT_BLACK", "TAR", "FELT_GREY"])
    rgb = mix(rgb, "FENCE_GREY", ((np.abs(c.u % .5 - .02) < .010) | (mid > .74)) * .35)
    e = np.minimum(np.minimum(c.u, c.w - c.u), np.minimum(c.v, c.h - c.v))
    return rgb, (e + .10 * (c.n(.08, 523, 2) - .68) > 0).astype(float)


def flue(c, **_):
    rgb = kit.rust(c, -.04)
    y = c.P[..., 1]
    return mix(rgb, "COAL", ss(3.4, 3.95, y + .3 * (c.n(.1, 531, 3) - .5)) * .8)


# ================================================================ things in the yard

def loose(c, **_):
    rgb = bricks(c, c.u * .9 + (c.seed % 97) * .37, c.v * 0 + .05, tone=-.24)[0]
    rgb = mix(rgb, "MORTAR_GREY", (c.n(.05, 541, 2, True) > .62) * .7)
    return foot(c, mix(rgb, "TAR", ss(.012, .0, c.edge) * .4), c.P[..., 1] + .25, .8)


def rubble(c, **_):
    if c.seed % 3:
        rgb = ramp(.5 + .7 * (c.n(.04, 551, 2, True) - .5) + .3 * (c.fine - .5), ["CONCRETE_DARK", "SILICATE_DARK", "SILICATE", "WHITEWASH_DARK"])
    else:
        rgb = ramp(.5 + .7 * (c.n(.04, 552, 2, True) - .5) + .3 * (c.fine - .5), ["MORTAR_DARK", "SILICATE_DARK", "MORTAR_GREY"])
    return mix(rgb, "MUD", ss(.05, .01, c.P[..., 1]) * .7)


def barrel(c, **_):
    y = c.P[..., 1]
    rgb = mix(kit.rust(c, -.16), "SOOT", .25 + .3 * c.n(.25, 560, 3))
    skin = ramp(.5 + .7 * (c.n(.2, 561, 3) - .5) + .2 * (c.fine - .5), ["GUARD_OLD_COAT", "BUM_BEANIE_B", "GUARD_OLD_CAP_TOP"])
    hold = .55 * c.n(.30, 562, 3) + .5 * c.n(.06, 563, 3) + .15 * ss(.35, .0, y)
    rgb = np.where((hold < .47)[..., None], skin, rgb)
    for v in (.285, .575):
        rgb = mix(rgb, "RUST_BRIGHT", ss(.020, .006, np.abs(y - v)) * .5)
    rgb = mix(rgb, "TAR", ss(.55, .75, c.n((.05, .6, .05), 564, 2)) * .5)
    return mix(rgb, "MUD", ss(.22, .0, y + .15 * (c.n(.07, 565) - .5)) * .7)


def bin_(c, **_):
    y = c.P[..., 1]
    big, mid = c.n(.25, 571, 3), c.n(.05, 572, 3)
    rgb = ramp(.45 + .6 * (big - .5) + .3 * (mid - .5) + .15 * (c.fine - .5), ["CONCRETE_DARK", "LEAD_GREY", "MORTAR_GREY", "PHONE_GREY"])
    bare = .5 * big + .5 * mid + .22 * ss(.25, .0, y) > .62
    rgb = np.where(bare[..., None], kit.rust(c, .0), rgb)
    if c.face == "sheet":
        rib = np.abs((c.u % .085) - .042) < .008
        rgb = mix(rgb, "TAR", (rib & (y > .12) & (y < .6)) * .45)
    rgb = mix(rgb, "MUD", ss(.55, .75, c.n((.05, .4, .05), 573, 2)) * .5)
    return mix(rgb, "MUD", ss(.20, .0, y + .1 * (mid - .5)) * .75)


def sat_on(c, rgb):
    """Boards greyed by rain and polished by trousers in two places."""
    if c.face != "+y":
        return rgb
    x = c.P[..., 0]
    sit = np.maximum(spot(x, x * 0, .72, 0, .34, 1), spot(x, x * 0, 1.46, 0, .32, 1))
    rgb = mix(rgb, "WALLPAPER_DARK", ss(.1, .7, sit + .5 * (c.n(.06, 581, 2) - .5)) * .5)
    return mix(rgb, "COAL", write(c, "ВИТЯ", .30, .035, .040, .007, seed=5) * .7) if c.h > .10 else rgb


def herring(c, rgb):
    """What is left of a label nobody ever designed twice: a blue ring and a fish."""
    if c.face != "skin":
        return rgb
    v = c.v / c.h
    on = (np.abs(v - .52) < .22) & (c.n(.05, 591, 3) < .62)
    rgb = mix(rgb, "BUM_BEANIE_B", on * .8)
    fish = np.hypot((c.u - .16) / .075, (v - .52) / .12) < 1
    return mix(rgb, "WHITEWASH_DARK", (fish | (np.abs(c.u - .245) < .02) & (np.abs(v - .52) < .10)) * on * .8)


def kicked(c, rgb):
    """The street side of the door: rain, boots, one shoulder."""
    y, mid = c.h - c.v, c.n(.10, 601, 3)
    hand = np.maximum(spot(c.u, y, c.w - .10, 1.0, .22, .36), .7 * spot(c.u, y, c.w * .5, 1.25, .4, .16))
    rgb = mix(rgb, "MUD", ss(.05, .7, hand + .4 * (mid - .5)) * .55)
    r = np.random.default_rng(57)
    ln = [[(u, c.h - v), (u + r.normal(0, .07), c.h - v + r.normal(0, .02))] for u, v in zip(r.uniform(.05, c.w - .05, 44), np.abs(r.normal(.36, .17, 44)))]
    rgb = mix(rgb, "COAL", c.strokes(ln, .007) * (c.fine > .2) * .7)
    rgb = mix(rgb, "MUD", ss(.55, .0, y + .35 * (mid - .5)) * .55)
    return mix(rgb, "COAL", ss(.02, .0, np.minimum(c.u, c.w - c.u)) * .8)


def hours(lines):
    """Opening hours, brushed by hand on a bit of white board; the lower half in another mood."""
    def f(c, rgb):
        if c.face != "+z":
            return rgb
        n = max(len(s) for s in lines)
        size = (c.w - .05) / (n * 1.28)
        ink = np.zeros(c.u.shape)
        for i, s in enumerate(lines):
            q = size * (1.12 if i in (0, 1) else .98)
            wide = (sum(.6 if ch in " .-!" else 1.28 for ch in s) - .28) * q
            ink = np.maximum(ink, write(c, s, (c.w - wide) / 2 - .004 * (i % 2), .055 + i * .125, q, .0105, seed=20 + i, wob=.045, tilt=(-.02, .015, .03, -.01)[i % 4]))
        rgb = mix(rgb, "GUARD_OLD_COAT_DARK", ink * (c.n(.035, 611, 2) < .90) * .95)
        rgb = mix(rgb, "OXIDE_RED", c.strokes([[(.05, .295), (c.w * .5, .302), (c.w - .06, .292)]], .008) * .8)
        for a, b in ((.03, .03), (c.w - .03, .035), (.035, c.h - .03), (c.w - .035, c.h - .035)):
            run = ss(.010, .003, np.abs(c.u - a)) * (c.v > b) * ss(b + .10, b, c.v)
            rgb = mix(mix(rgb, "RUST", run * .8), "TAR", c.disc(a, b, .009))
        return mix(rgb, "MUD", ss(.10, .0, c.h - c.v + .08 * (c.n(.05, 612) - .5)) * .4)
    return f


# ================================================================ the ground

PATHS = (((3.6, 9.4), (1.2, 8.7), (-1.4, 8.1), (-2.5, 7.3), (-2.55, 6.6)), ((-9.0, 9.2), (-5.5, 8.4), (-3.2, 7.6), (-2.55, 6.7)), ((-2.0, 7.6), (.2, 7.65), (2.0, 7.7)), ((-6.0, 8.3), (-6.3, 5.0), (-6.1, 1.0), (-5.3, -1.3), (-2.4, -1.2)),
         ((-2.3, -.4), (-1.2, -1.5), (1.0, -1.7), (3.2, -1.5)))
TROD = (1.0, .8, .75, .62, .8)
ROAD = "COAL TAR FELT_GREY ASPHALT ASPHALT CONCRETE_DARK SILICATE_DARK".split()
GRASS = "SOOT MUD GRASS_DARK GRASS_DULL DIRT STRAW".split()
MENDED = ((-7.6, 10.2, 1.3, .7, .06), (.8, 12.2, 1.7, .8, -.04), (8.4, 10.0, .8, 1.0, .1))
PITS = ((-3.4, 11.3, .75), (4.9, 9.9, .55), (-10.8, 12.6, .6), (10.6, 12.3, .7), (2.0, 9.25, .5))


def ground(c, cfg, **_):
    """Trodden grass, mud where feet and barrels go, an old road that crumbles at its edge, scraps of the asphalt that once went up to the door."""
    o = cfg["outside"]
    x, z = c.P[..., 0], c.P[..., 2]
    du, dv, draw = (x - c.u)[0, 0], (z - c.v)[0, 0], c.strokes
    strokes = lambda lines, width: draw([[(a - du, b - dv) for a, b in ln] for ln in lines], width)
    big, mid, small = c.n(2.4, 701, 3), c.n(.55, 702, 3), c.n(.10, 703, 3)
    f = c.fine - .5
    blades = np.maximum(c.n((.030, 1, .16), 704, 2), c.n((.13, 1, .035), 705, 2))
    grass = ramp(.40 + .42 * (mid - .5) + .30 * (big - .5) + .36 * (blades - .55) + .08 * f, GRASS)
    mud = ramp(.46 + .5 * (mid - .5) + .14 * (small - .5) + .07 * f, "COAL MUD MUD WOOD_DARK CINDER DIRT".split())
    (x0, x1), (z0, z1) = o["walls"]["x"], o["walls"]["z"]
    house = np.maximum(np.maximum(x0 - x, x - x1), np.maximum(z0 - z, z - z1))
    walk = np.zeros(x.shape)
    for pts, k in zip(PATHS, TROD):
        walk = np.maximum(walk, k * ss(.85, .12, way(x, z, pts) + .55 * (c.n(.6, 706, 2) - .5)))
    walk = np.maximum(walk, .9 * spot(x, z, -2.5, 7.6, 1.6, 1.3) ** .5)
    walk = np.maximum(walk, .85 * ss(.75, .15, house + .4 * (mid - .5)))                         # rain off the roof keeps the foot of the wall bare
    walk = np.maximum(walk, .8 * spot(x, z, 3.7, -1.1, 1.3, 1.0) ** .5)
    lost = walk + .55 * (mid - .5) + .25 * (small - .5)
    rgb = np.where((lost > .46)[..., None], mud, mix(grass, "MUD", ss(.10, .46, lost) * .6))
    rgb = mix(rgb, "DIRT", ((lost > .80) & (mid > .45)) * .4)                                  # trodden hard
    stones = c.n(.045, 707, 1) > .86
    rgb = mix(rgb, ramp(c.fine, ["CINDER", "MORTAR_GREY"]), (stones & (lost > .40)) * .6)
    # what is left of the asphalt in front of the bar
    bed = ss(8.9, 7.9, z) * ss(6.4, 7.0, z) * ss(-5.4, -4.2, x) * ss(4.6, 3.4, x)
    slab = bed * .5 + .55 * (c.n(.9, 708, 3) - .5) + .22 * (small - .5) > .46
    old = ramp(.50 + .30 * (big - .5) + .25 * (mid - .5) + .10 * (stones * 1.0) + .16 * f, ROAD)
    # the road: grey with age, its rim eaten
    r0, r1 = o["ground"]["road"]
    rim = np.minimum(z - r0, r1 - z) + .55 * (c.n(.8, 709, 3) - .5) + .20 * (small - .5)
    road = rim > 0
    tar = road | slab
    rgb = np.where(tar[..., None], old, rgb)
    rut = np.exp(-((z - 10.35 - .10 * np.sin(x * .4)) / .22) ** 2) + np.exp(-((z - 12.1 - .10 * np.sin(x * .4)) / .24) ** 2)
    rgb = mix(rgb, "COAL", road * rut * (mid > .3) * .38)
    for i, (cx, cz, hx, hz, a) in enumerate(MENDED):
        u, v = (x - cx) * np.cos(a) + (z - cz) * np.sin(a), (z - cz) * np.cos(a) - (x - cx) * np.sin(a)
        d = np.minimum(hx - np.abs(u), hz - np.abs(v)) + .12 * (c.n(.25, 710 + i, 2) - .5)
        rgb = np.where((d > 0)[..., None], ramp(.32 + .25 * (mid - .5) + .16 * f, ROAD), rgb)
        rgb = mix(rgb, "NEAR_BLACK", (np.abs(d) < .035) * .7)
    r = np.random.default_rng(1123)
    lines = []
    for a, b, q, L in ((-13.8, 11.6, .1, 9), (-4.8, 13.6, -1.2, 5), (12.9, 10.8, 3.0, 8), (1.6, 8.8, 1.1, 5), (7.0, 13.6, -1.7, 5), (-9.5, 8.8, 1.3, 5), (-3.9, 7.6, .4, 3), (1.2, 7.2, 1.0, 2)):
        p, ln = np.array([a, b]), []
        for _k in range(int(L / .22)):
            ln.append(tuple(p))
            q += r.normal(0, .30)
            p = p + .22 * np.array([np.cos(q), np.sin(q)])
            if r.random() < .16:
                s = q + r.choice([-1, 1]) * 1.1
                lines.append([tuple(p), tuple(p + .3 * np.array([np.cos(s), np.sin(s)])), tuple(p + .62 * np.array([np.cos(s + .4), np.sin(s + .4)]))])
        lines.append(ln)
    ck = strokes(lines, .045) * tar
    rgb = mix(rgb, "SILICATE_DARK", np.clip(np.roll(ck, -3, 0) - ck, 0, 1) * .4)
    rgb = mix(rgb, "NEAR_BLACK", ck * .9)
    grown = kit.blur(ck, 5) * 1.6 + .6 * (small - .5) > .45
    rgb = mix(rgb, ramp(small, ["GRASS_DARK", "MOSS", "GRASS_DULL"]), grown * tar * .7)
    for i, (hx, hz, q) in enumerate(PITS):
        e = np.hypot(x - hx, (z - hz) * 1.3) / q + .7 * (c.n(.28, 720 + i, 2) - .5)
        rgb = np.where(((e > .84) & (e < 1))[..., None], rgb * .4, rgb)
        rgb = np.where((e < .84)[..., None], mud * .85, rgb)
    step = tar & ~np.roll(tar, 3, 0)                                       # the broken edge has a thickness
    rgb = mix(rgb, "NEAR_BLACK", step * .6)
    rgb = mix(rgb, "SILICATE_DARK", (tar & ~np.roll(tar, -3, 0)) * .35)
    silt = tar & (ss(.9, .0, rim) * road + .8 * slab + .8 * (mid - .5) + .3 * f > .78)
    rgb = mix(rgb, mud_colour(small), silt * .55)
    # small things: leaves, butts and corks before the door and the bench, a stain where the bar's bucket is emptied
    leaf = c.n(.05, 730, 1) + .12 * ss(2.0, .0, house) + .10 * (big - .5)
    rgb = mix(rgb, ramp(c.n(.2, 731), ["RUST", "WOOL_DARK", "LOCUST_POD"]), (leaf > 1.00) * .7)
    bits = c.n(.032, 732, 1) + .22 * np.maximum(spot(x, z, -1.9, 7.3, 1.3, .9), spot(x, z, .8, 7.6, 1.4, .8))
    rgb = mix(rgb, "WALLPAPER_LIGHT", (bits > 1.05) * .75)
    wet = np.minimum(np.hypot((x + 1.5) / 1.3, (z + 1.9) / .8), np.hypot(x - 3.9, z + .75) / .8) + .5 * (mid - .5)
    rgb = mix(rgb, "NEAR_BLACK", ss(1.0, .5, wet) * .55)
    far = np.minimum(np.minimum(x - o["ground"]["x"][0], o["ground"]["x"][1] - x), np.minimum(z - o["ground"]["z"][0], o["ground"]["z"][1] - z))
    return mix(rgb, "NEAR_BLACK", ss(2.4, .2, far + 1.2 * (mid - .5)) * .85)


def mud_colour(t):
    return ramp(t, ["MUD", "WOOD_DARK", "DIRT"])


def edge(c, own=0, **_):
    """Black shapes: bushes, thin trunks, a fence that has lost some boards, a pole. Hard-edged; hardly lighter than the sky behind."""
    y, u = c.h - c.v, c.u
    r = np.random.default_rng(900 + own)
    n1 = lambda cell, s: kit.n3(np.dstack([u, u * 0, u * 0 + own * 50.0]), cell, s, 3)
    n2 = lambda cell, s: kit.n3(np.dstack([u, y, u * 0 + own * 50.0]), cell, s, 2)
    top = 1.5 + 2.6 * (n1(3.4, 901) - .35) + .7 * (n1(.5, 902) - .5)
    a = (y < top) & ((n2(.16, 903) > .30 + .30 * ss(top - 1.0, top, y)) | (y < 1.0))
    trunks = []
    for x in r.uniform(.5, c.w - .5, 15):                                  # bare trees
        hh, x2 = r.uniform(3.0, 5.0), x + r.normal(0, .25)
        trunks.append([(x, c.h), (x2, c.h - hh)])
        for k in np.linspace(.35, .95, 8):
            s, L = r.choice([-1, 1]), r.uniform(.4, 1.1) * (1.25 - k)
            bx, by = x + (x2 - x) * k, hh * k
            trunks.append([(bx, c.h - by), (bx + s * L * .6, c.h - by - L * .55), (bx + s * L * .8, c.h - by - L)])
    a = a | (c.strokes(trunks, .055) > .4)
    board = np.floor(u / .16)
    fence = (y < 1.75 + .10 * _hash(board, board * 0, board * 0 + own, 5)) & (u % .16 > .012) & (_hash(board, board * 0 + 1, board * 0 + own, 6) > .10) & (n1(5.0, 904) > .44)
    a = a | fence | (y < .45)
    rgb = ramp(.30 + .5 * (n2(.30, 905) - .5) + .3 * (c.fine - .5), ["NEAR_BLACK", "COAL", "COAL", "GRASS_DARK"])
    rgb = mix(rgb, "SOOT", (fence & (y < 1.8)) * .5)
    return rgb, a.astype(float)


PAINTERS = dict(wall=wall, plinth=plinth, dark=dark, reveal=reveal, zinc=zinc, gutter=zinc, back_door=back_door, pane=pane, eternit=eternit, felt=felt, flue=flue, loose=loose, rubble=rubble, barrel=barrel, bin=bin_, ground=ground, edge=edge)


def outside(c, tag, **o):
    q = PAINTERS[tag](c, **(dict(o, tag=tag) if tag in ("zinc", "gutter") else o))
    if isinstance(q, tuple):
        q, c.holes = q
    return q


def cut(c, rgb):
    """The decal of everything with a gnawed edge: where the painter above says there is nothing."""
    return rgb, c.holes
