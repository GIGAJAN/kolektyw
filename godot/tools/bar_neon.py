"""The bar's one neon sign (#1123), "ПРОМИЛЬЧИК": hand-bent glass tubes on a rusty wire frame, hung inside the window, facing the street (x grows to the right out there).
A person asked for this one shabby sign; its red is brick, not neon. Numbers, dead and tired letters: data/bar/sample.json "neon". What flickers: scripts/bar/bar_neon.gd.
Meshes: neon (frame, joins, transformer), its layer "dead" (glass the bulb shines into) and the unshaded layer "lit": neon and neon_tired.
"""
import numpy as np
import cellar_props_kit as kit
from cellar_props_kit import A, mix, ramp, ss

# One bend after another, in letter widths and heights from the bottom left; every line is one glass tube.
BENDS = {"П": [[(0, 0), (0, 1), (1, 1), (1, 0)]], "Р": [[(0, 0), (0, 1), (.72, 1), (1, .86), (1, .61), (.72, .47), (.05, .47)]],
         "О": [[(.46, 0), (.18, .06), (0, .28), (0, .72), (.18, .94), (.5, 1), (.82, .94), (1, .72), (1, .28), (.82, .06), (.54, 0)]],
         "М": [[(0, 0), (.06, 1), (.5, .32), (.94, 1), (1, 0)]], "И": [[(0, 1), (0, 0), (1, 1), (1, 0)]], "Л": [[(-.04, .02), (.14, .10), (.30, 1), (1, 1), (1, 0)]],
         "Ь": [[(0, 1), (0, 0), (.72, 0), (1, .14), (1, .38), (.72, .52), (.05, .52)]], "Ч": [[(0, 1), (0, .62), (.20, .46), (.93, .46)], [(1, 1), (1, 0)]],
         "К": [[(0, 1), (0, 0)], [(1, 0), (.08, .53), (.98, 1)]]}


def _bend(pts, r):
    """Glass does not turn sharp corners."""
    out = [pts[0]]
    for a, b, c in zip(pts, pts[1:], pts[2:]):
        u, v = a - b, c - b
        k, m = min(r, .45 * np.linalg.norm(u)), min(r, .45 * np.linalg.norm(v))
        p, q = b + u / np.linalg.norm(u) * k, b + v / np.linalg.norm(v) * m
        out += [p, (p + q) / 4 + b / 2, q]
    return out + [pts[-1]]


def neon(S, cfg):
    q, w = cfg["neon"], cfg["window"]
    (x0, x1), (y0, y1), z, n = q["x"], q["y"], q["z"], len(q["word"])
    lefts, h, wide, rad = q["letters"], y1 - y0, q["wide"], q["tube"]
    glass = dict(dirt=0, dust=0, damp=0, solid=False)
    joins = []
    for i, ch in enumerate(q["word"]):
        state = "dead" if i in q["dead"] else "tired" if i == q["tired"] else "lit"
        S.piece("neon_tired" if state == "tired" else "neon")
        left, r = lefts[i], S.rng
        t = np.radians(-q["tilt"] if i == q["crooked"] else r.normal(0, .9))              # one has slipped off its upper clip
        drop = .022 if i == q["crooked"] else 0.0
        ends = []
        for line in BENDS[ch]:
            pts = []
            for a, b in line:
                p = A(a * wide + r.normal(0, .0016), (b - 1) * h + r.normal(0, .0016))       # bent by hand; it hangs from its top left corner
                pts.append(A(left + p[0] * np.cos(t) - p[1] * np.sin(t), y1 - drop + p[0] * np.sin(t) + p[1] * np.cos(t), z + r.normal(0, .0015)))
            path = _bend(pts, .032)
            S.tube(path, rad, 5, "neon_glass", state=state, layer="dead" if state == "dead" else "lit", **glass)
            ends += [path[0], path[-1]]
        joins.append(ends)
    # the joins: the same tube, dipped in black paint, taken round the back from letter to letter
    S.piece("neon")
    black = dict(names="NEAR_BLACK COAL TAR SOOT", dirt=.2, dust=.3, damp=0, solid=False, caps=False, dens=.6)
    b = z - .022
    for i, e in enumerate(joins):
        if len(e) == 4:
            S.tube([e[1], A(e[1][0], e[1][1], b), A(e[2][0], e[2][1], b), e[2]], rad * .85, 5, "stuff", **black)
        if i + 1 < n:                                                # down behind its own stem, along the bottom, up behind the next: the name stays clean
            p, s, low = e[-1], joins[i + 1][0], y0 + S.rng.uniform(-.004, .006)
            way = [p, A(p[0], p[1], b), A(p[0], low, b), A(s[0], low - .003, b), A(s[0], s[1], b), s]
            S.tube([a for k, a in enumerate(way) if not k or np.linalg.norm(a - way[k - 1]) > .012], rad * .85, 5, "stuff", **black)
    # the frame: two rods, a few ties, everything rusty and none of it straight
    rust = dict(amount=.9, damp=0, solid=False, caps=False, dens=.5)
    f = z - .030
    for k, y in enumerate((y0 + .055, y1 - .055)):
        S.tube([(x, y + .006 * np.sin(x * 2.1 + k) - .004 * k, f) for x in np.linspace(x0 - .02, x1 + .06, 7)], .0042, 4, "metal", **rust)
    for x in (lefts[1] - .045, lefts[4] - .048, lefts[7] - .040, lefts[9] - .050):
        S.tube([(x, y0 + .03, f + .003), (x + .004, y1 - .02, f + .003)], .0036, 4, "metal", **rust)
    for x, dx in ((lefts[2] - .046, -.015), (lefts[8] - .044, .022)):                     # hung from the lintel on two bits of wire
        S.tube([(x + dx, w["y"][1], z), (x + dx * .5, y1 + .03, z - .012), (x, y1 - .055, f - .005), (x + .006, y1 - .066, f + .006)], .0022, 3, "metal", **rust)
    # the transformer: a dusty tin box that hums, its cable hanging where it was dropped
    bx, by = q["box"]
    S.box((bx, by, z - .020), (.125, .105, .066), "metal", rot=(0, 0, -4), paint=("LEAD_GREY", "CINDER"), amount=.42, dirt=.6, dust=1.0, damp=0, solid=False, decal=box)
    cable = dict(names="NEAR_BLACK COAL SOOT CINDER", dirt=.3, dust=.6, damp=0, solid=False, caps=False, dens=.5)
    S.tube([(bx - .055, by - .030, z - .02), (bx - .080, by - .042, z - .022), joins[-1][-1] + A(.034, -.075, -.018), joins[-1][-1] + A(.006, -.004, -.010), joins[-1][-1]], .0052, 4, "stuff", **cable)
    k = (by - w["y"][0]) / 1.42                                       # as long as it is down to the sill
    S.tube([(bx + .040, by - .050, z - .02), (bx + .066, by - .20 * k, z - .022), (bx + .030, by - .52 * k, z - .018), (bx + .055, by - .86 * k, z - .03), (bx + .030, by - 1.33 * k, z - .045),
            (bx - .03, w["y"][0] + .013, z - .055), (bx + .09, w["y"][0] + .012, z - .03)], .0060, 5, "stuff", **cable)


def neon_glass(c, state="lit", **_):
    """Lit: gas the colour of old brick, tired at both ends. Dead: grey glass with a black burnt end. All: dust on top."""
    mid, small = c.n(.09, 401, 2), c.n(.02, 402, 2)
    end = np.minimum(c.v, c.h - c.v) if c.face == "skin" else np.zeros(c.u.shape)
    front = np.abs(c.N[..., 2])
    if state == "dead":
        t = .42 + .30 * front + .5 * (mid - .5) + .3 * (small - .5) + .1 * (c.fine - .5)
        rgb = ramp(t, "SOOT GLASS_DIRTY SILICATE_DARK SILICATE WHITEWASH_DARK".split())
        rgb = mix(rgb, "COAL", ss(.07, .01, end + .03 * (small - .5)) * .9)
    else:
        t = .25 + .48 * front + .45 * (mid - .5) + .14 * (c.fine - .5) - .5 * ss(.05, .0, end)
        rgb = ramp(t, "BRICK_SOOT GUARD_RIBBON GUARD_RIBBON GUARD_RIBBON WARNING_RED".split())
    rgb = mix(rgb, "BRICK_SOOT" if state != "dead" else "MORTAR_GREY", ss(.35, .9, c.N[..., 1]) * ss(.35, .65, small) * .7)
    return mix(rgb, "COAL", (end < .012) * 1.0)


def box(c, rgb):
    if c.face not in ("+z", "-z"):
        return mix(rgb, "MORTAR_GREY", ss(.5, .9, c.N[..., 1]) * .6)
    rgb = mix(rgb, "COAL", ((np.abs(c.v % .012 - .006) < .0022) & (np.abs(c.u - c.w / 2) < .038) & (c.v > .058) & (c.v < .094)) * .9)      # louvres
    plate = c.rect(.030, .018, .092, .044, .002)
    rgb = np.where((plate > 0)[..., None], ramp(c.fine, ["WALLPAPER_DARK", "WALLPAPER"]), rgb)
    return mix(rgb, "GUARD_RIBBON", c.strokes([[(.056, .020), (.049, .032), (.060, .031), (.053, .042)]], .004) * plate * .95)              # mind the voltage


kit.MATS.update(neon_glass=neon_glass)
SETS = dict(neon=neon)
