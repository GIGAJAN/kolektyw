"""The hut nobody finished (#1147): a railwaymen's day room begun about 1990 on the meadow west of the station, part of the set "infra".
Where its walls stand and how high each stretch still is: "hut" in data/depot6/infra.json (its colliders are made from the same numbers,
so what you see is what stops you). Bricks, mortar and wear are painted by place, over the whole building, so no seam and no repeat
shows; the broken tops are real steps, brick by brick, two rows of bricks thick.
"""
import numpy as np
import cellar_props_kit as kit
from cellar_props_kit import A, mix, ramp, ss, unit
from cellar_props_shapes import beam

COURSE, BRICK, FOOT = 0.0925, 0.26, 0.25                         # a row with its joint, a brick with its joint, top of the foundation
RUSTY = dict(paint=None, amount=0.9, tone=-0.10, damp=0)


def bricks(c, **_):
    """Grey-white silicate brick laid in a hurry: every fourth row headers, joints grey and squeezed out, tops soaked black by rain."""
    P, n = c.P, np.abs(c.N).reshape(-1, 3).mean(0)
    y = P[..., 1]
    flat = n[1] > 0.7
    a, up = (P[..., 0], P[..., 2]) if flat else (P[..., 0] if n[2] > 0.7 else P[..., 2], y - FOOT)
    h = 0.13 if flat else COURSE
    row = np.floor(up / h + 1e-4)
    f = up / h - row
    head = (row % 4 == 2) & (not flat)
    L = np.where(head, BRICK / 2, BRICK)
    k = a / L + 0.5 * (row % 2) + 0.013 * np.sin(row * 7.1)
    cell = np.floor(k)
    g = k - cell
    r1 = kit._hash(cell, row, head * 1.0, 31)
    r2 = kit._hash(cell, row, head * 1.0, 57)
    t = 0.43 + 0.34 * (r1 - 0.5) + 0.20 * (c.n(0.05, 601, 2) - 0.5) + 0.22 * (c.n(0.9, 602, 3) - 0.5) + 0.16 * (c.fine - 0.5)
    rgb = ramp(t, ["MORTAR_DARK", "CONCRETE_DARK", "SILICATE_DARK", "SILICATE", "SILICATE", "SILICATE_LIGHT"])
    rgb = mix(rgb, ramp(c.fine, ["CONCRETE_DARK", "MORTAR_DARK"]), (r2 > 0.93) * 0.7)                         # frost has taken the face of some
    d = np.minimum(np.minimum(g, 1 - g) * L, np.minimum(f, 1 - f) * h) + 0.006 * (c.n(0.03, 603, 2) - 0.5)
    joint = (d < 0.0085).astype(float)
    rgb = mix(rgb, ramp(0.4 + 0.6 * (c.n(0.04, 604) - 0.3), ["TAR", "MORTAR_DARK", "CONCRETE_DARK", "MORTAR_GREY"]), joint * 0.9)
    if not flat:
        squeezed = (f > 0.70) * (c.n((0.09, 0.03, 0.09), 605, 2) > 0.60) * (1 - joint)                       # lips of mortar nobody struck off
        rgb = mix(rgb, ramp(c.fine, ["MORTAR_GREY", "CONCRETE"]), squeezed * 0.75)
    else:
        rgb = mix(rgb, ramp(c.n(0.05, 606, 2), ["TAR", "MORTAR_GREY", "CONCRETE"]), (c.n(0.12, 607, 2) > 0.48) * 0.75)
    return weather(c, rgb, y, flat)


def weather(c, rgb, y, flat):
    """One story for the whole shell: rain comes in at the open tops and runs down, the foot is green and black."""
    run = c.n((0.10, 2.6, 0.10), 611, 3)
    rgb = mix(rgb, "TAR", ss(0.52, 0.68, run) * (0.25 + 0.35 * ss(0.8, 2.2, y)) * (0.8 if not flat else 0.4))
    rgb = mix(rgb, "WHITEWASH_DARK", ss(0.36, 0.26, run) * ss(0.4, 1.1, y) * 0.35)                            # lime washed out of the joints
    rgb = mix(rgb, "CINDER", ss(0.50, 0.70, c.n(1.1, 612, 3)) * 0.5)
    low = ss(1.0, 0.25, y - 0.55 * (c.n(0.35, 613, 3) - 0.5))
    rgb = mix(rgb, ramp(c.fine, ["GRASS_DARK", "MOSS", "MORTAR_DARK"]), low * (0.25 + 0.6 * (c.n(0.06, 614, 2) > 0.52)))
    if flat:
        rgb = mix(rgb, ramp(c.fine, ["MOSS", "GRASS_DARK", "MOSS_LIGHT"]), (c.n(0.10, 615, 3) + 0.08 * (c.fine - 0.5) > 0.54) * 0.8)
    return mix(rgb, "MUD", ss(0.10, 0.0, y) * 0.6)


kit.MATS["hut_bricks"] = bricks
kit.LETTERS.setdefault("V", [[(.05, 1.4), (.45, 0), (.9, 1.4)]])


def poured(c, rgb):
    """The foundation: grey, poured in boards, gravel showing, rust under every bar, moss along the top."""
    y, up = c.P[..., 1], np.clip(c.N[..., 1], 0, 1)
    t = 0.45 + 0.4 * (c.n(0.7, 621, 3) - 0.5) + 0.4 * (c.n(0.03, 622, 2) - 0.5) + 0.2 * (c.fine - 0.5)
    rgb = mix(rgb, ramp(t, ["TAR", "CONCRETE_DARK", "SILICATE_DARK", "CONCRETE"]), 0.8 + 0 * y)
    rgb = mix(rgb, "RUST", ss(0.66, 0.78, c.n((0.12, 1.5, 0.12), 623, 2)) * 0.45)
    moss = 0.5 * c.n(0.14, 624, 3) + 0.3 * c.n(0.03, 625) + 0.2 * c.n(0.8, 626) + 0.05 * up
    return mix(rgb, ramp(c.fine, ["GRASS_DARK", "MOSS", "MOSS_LIGHT"]), ss(0.50, 0.58, moss) * (0.35 + 0.5 * up))


def face(S, q, out, mat, **o):
    """Four corners in any turning sense: the side that looks along `out` is the one you see. The first two are the upper edge."""
    q = [A(*p) for p in q]
    if np.dot(np.cross(q[3] - q[0], q[1] - q[0]), A(*out)) < 0:
        q = [q[1], q[0], q[3], q[2]]
    S.quad(*q, mat, hard="", damp=0, dust=0.25, dirt=0.5, **o)


def wall(S, w, r, base):
    """w = {along: "x" or "z", out, in: the two faces across it, steps: [from, to, height]}; heights are met to within a brick."""
    n = 0.13
    a0, a1 = w["steps"][0][0], w["steps"][-1][1]
    m = int(round((a1 - a0) / n))
    edges = np.linspace(a0, a1, m + 1)
    put = (lambda a, y, t: (a, y, t)) if w["along"] == "x" else (lambda a, y, t: (t, y, a))
    H = np.zeros((2, m), int)
    for row in range(2):
        bite = 0
        for i in range(m):
            mid = (edges[i] + edges[i + 1]) / 2
            h = next(s for s in w["steps"] if s[0] - 1e-6 <= mid <= s[1] + 1e-6)
            top = int(round((h[2] - base) / COURSE))
            if i % 2 == row:                                       # a whole brick is gone or is not
                bite = int(r.choice([0, 0, 0, 1, 1, -1])) if len(h) < 4 else 0
            H[row, i] = max(top - bite, 0)
    ts = np.linspace(w["out"], w["in"], 3)
    sgn = np.sign(w["in"] - w["out"])
    up = (0, 1, 0)
    dens = 1.0
    for row in range(2):
        low = H[row].min()
        for t, side, other in ((ts[row], -sgn, H[row - 1] if row else None), (ts[row + 1], sgn, H[1] if row == 0 else None)):
            o = put(0, 0, side)
            if other is None:                                      # a real face: one big picture below, the ragged rows on it
                face(S, (put(a0, base + low * COURSE, t), put(a1, base + low * COURSE, t), put(a1, base, t), put(a0, base, t)), o, "hut_bricks", dens=dens)
            under = np.full(m, low) if other is None else other
            i = 0
            while i < m:
                k = i
                while k + 1 < m and H[row, k + 1] == H[row, i] and under[k + 1] == under[i]:
                    k += 1
                if H[row, i] > under[i]:
                    y0, y1 = base + under[i] * COURSE, base + H[row, i] * COURSE
                    face(S, (put(edges[i], y1, t), put(edges[k + 1], y1, t), put(edges[k + 1], y0, t), put(edges[i], y0, t)), o, "hut_bricks", dens=dens)
                i = k + 1
        i = 0
        while i < m:                                               # tops, and the steps between them
            k = i
            while k + 1 < m and H[row, k + 1] == H[row, i]:
                k += 1
            y = base + H[row, i] * COURSE
            face(S, (put(edges[i], y, ts[row]), put(edges[k + 1], y, ts[row]), put(edges[k + 1], y, ts[row + 1]), put(edges[i], y, ts[row + 1])), up, "hut_bricks", dens=dens)
            for e, nb, d in ((edges[i], H[row, i - 1] if i else 0, -1), (edges[k + 1], H[row, k + 1] if k + 1 < m else 0, 1)):
                if H[row, i] > nb:
                    face(S, (put(e, y, ts[row]), put(e, y, ts[row + 1]), put(e, base + nb * COURSE, ts[row + 1]), put(e, base + nb * COURSE, ts[row])), put(d, 0, 0), "hut_bricks", dens=dens)
            i = k + 1


def brick_skin(c, rgb):
    """A single brick: grey, its edges black with dirt, moss only in crumbs."""
    rgb = mix(rgb, "TAR", ss(0.016, 0.004, c.edge + 0.008 * (c.fine - 0.5)) * 0.75)
    return mix(rgb * 0.92, ramp(c.fine, ["GRASS_DARK", "MOSS", "MORTAR_GREY"]), (0.6 * c.n(0.035, 631, 2) + 0.4 * c.n(0.3, 632) > 0.56) * 0.65)


def loose(S, r, at, n, spread, y=0.0, up=0.0):
    """Bricks that fell and stayed: at = x, z; the pile is `up` high in its middle."""
    for _ in range(n):
        a, d = r.uniform(0, 2 * np.pi), np.sqrt(r.random())
        x, z = at[0] + np.cos(a) * d * spread[0], at[1] + np.sin(a) * d * spread[1]
        h = y + up * (1 - d) + 0.02
        half = r.random() < 0.3
        S.box((x, h, z), (0.13 if half else 0.25, 0.088, 0.12), "stuff", rot=(r.normal(0, 14), r.uniform(0, 180), r.normal(0, 14)), j=0.006, skip="-y",
              names="MORTAR_DARK SILICATE_DARK SILICATE SILICATE_LIGHT", big=0.7, damp=0.1, dens=0.9,
              rim=0, decal=brick_skin)


def hut(S, cfg):
    r = np.random.default_rng(1990)
    d = cfg["hut"]
    S.piece("hut")
    S.frame()
    for f in d["foundation"]:
        x0, x1, z0, z1 = f
        S.box(((x0 + x1) / 2, FOOT / 2 - 0.05, (z0 + z1) / 2), (x1 - x0, FOOT + 0.10, z1 - z0), "concrete", j=0.012, skip="-y", decal=poured, dens=0.8)
    for w in d["walls"]:
        wall(S, w, r, w.get("base", FOOT))
    for x0, x1, y0, y1, z0, z1 in d["lintels"]:
        S.box(((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), (x1 - x0, y1 - y0, z1 - z0), "concrete", j=0.006, rot=(0, 0, r.normal(0, 0.5)), decal=poured, dens=0.9)
    for x, z in d["rebar"]:                                        # bars that were to hold a wall: bent by whoever tried to pull them out
        h = r.uniform(0.18, 0.55)
        e = r.normal(0, 0.10, 2)
        S.tube([(x, FOOT - 0.02, z), (x + e[0] * 0.3, FOOT + h * 0.6, z + e[1] * 0.3), (x + e[0] * 1.6, FOOT + h, z + e[1] * 1.6)], 0.0085, 3, "metal", caps=False, solid=False, dens=1.0, **RUSTY)
    loose(S, r, (-2.2, 1.9), 7, (0.8, 0.45))
    loose(S, r, (-2.6, 3.55), 6, (0.9, 0.35))
    loose(S, r, (3.0, -1.9), 6, (0.4, 0.8))
    loose(S, r, (-1.6, -2.2), 5, (1.3, 0.35))
    loose(S, r, (4.45, -1.2), 5, (0.25, 1.1))


def slabs(S):
    """Three hollow slabs that were to be the ceiling, on rotten timbers; water stands in the holes, moss on the top one."""
    r = np.random.default_rng(7)
    S.piece("slabs")

    def holes(c, rgb):
        rgb = poured(c, rgb)
        if c.face in ("+z", "-z"):
            for i in range(6):
                u = c.w * (i + 0.5) / 6
                rgb = mix(rgb, "CONCRETE", c.disc(u, c.h * 0.5, 0.078) * 0.35)
                rgb = mix(rgb, "COAL", c.disc(u, c.h * 0.5, 0.066))
                rgb = mix(rgb, "RUST", c.disc(u, c.h * 0.84, 0.03) * 0.5 * (i % 3 == 1))
        if c.face in ("+x", "-x"):
            rgb = mix(rgb, "TAR", ss(0.03, 0.0, np.abs(c.v - c.h * 0.55)) * (c.n(0.2, 641, 2) > 0.45) * 0.6)
        return rgb
    y = 0.0
    for k, (dx, dz, ry) in enumerate(((0.0, 0.0, 0.0), (0.05, -0.06, 1.2), (-0.06, 0.10, -1.6))):
        for z in (-1.5, 1.45):
            S.box((0.02 * k, y + 0.032, z), (1.26, 0.075, 0.10), "wood", rot=(0, r.normal(0, 4), 0), j=0.006, tone="rot", skip="-y", dens=0.8)
        y += 0.065
        S.box((dx, y + 0.10, dz), (1.19, 0.20, 3.96), "concrete", rot=(0, ry, r.normal(0, 0.5)), j=0.010, decal=holes, dens=0.8, skip="-y" if k == 0 else "")
        y += 0.20


def pallet(S):
    """A pallet of bricks that went over when its boards rotted."""
    r = np.random.default_rng(12)
    S.piece("pallet")
    S.frame((0.0, 0.03, 0.0), (0, 14, -7))
    for z in (-0.36, 0.0, 0.36):
        S.box((0, 0.03, z), (1.0, 0.07, 0.09), "wood", tone="rot", j=0.008, dens=0.8)
    for x in (-0.42, -0.21, 0.0, 0.22, 0.43):
        S.box((x, 0.075, 0), (0.13, 0.022, 0.84), "wood", tone="rot", j=0.006, dens=0.8)
    for row in range(3):                                           # what is still stacked
        for i in range(3 - row):
            for k in range(5):
                if r.random() < 0.12 * row:
                    continue
                S.box((-0.36 + 0.262 * i + r.normal(0, 0.012), 0.132 + 0.090 * row, -0.27 + 0.135 * k + r.normal(0, 0.006)), (0.25, 0.088, 0.12), "stuff", rot=(0, r.normal(0, 4), 0), j=0.004, skip="-y",
                      names="MORTAR_DARK SILICATE_DARK SILICATE SILICATE_LIGHT", big=0.6, damp=0.1, dens=0.9,
                      rim=0, decal=brick_skin)
    S.frame()
    loose(S, r, (0.42, 0.05), 14, (0.42, 0.5), up=0.16)


def sand(S):
    """Building sand that has slumped and grown over: only its crown is still sand."""
    r = np.random.default_rng(5)
    S.piece("sand")
    n, g = 9, []
    for i in range(n):
        row = []
        for k in range(n):
            u, v = i / (n - 1) * 2 - 1, k / (n - 1) * 2 - 1
            e = np.hypot(u, v)
            q = max(0.0, 1 - e)
            h = 0.60 * (1.55 * q * q * (3 - 2 * q) if q < 0.5 else 0.775 + 0.45 * (q - 0.5))
            row.append(A(1.36 * v + r.normal(0, 0.05) * (q > 0), -0.04 + h * r.uniform(0.86, 1.06), 1.30 * u + r.normal(0, 0.05) * (q > 0)))
        g.append(row)

    def grown(c, rgb):
        y = c.P[..., 1]
        rgb = mix(rgb, "MUD", ss(0.55, 0.7, c.n((0.12, 0.5, 0.12), 661, 3)) * 0.5)
        green = 0.6 * c.n(0.22, 662, 3) + 0.25 * c.n(0.04, 663) + 0.35 * ss(0.45, 0.05, y) + 0.1 * (c.fine - 0.5)
        return mix(rgb, ramp(0.7 * c.fine + 0.4 * (c.n(0.1, 664) - 0.3), ["GRASS_DARK", "GRASS_DULL", "MOSS", "STRAW"]), ss(0.46, 0.54, green) * 0.92)
    S.grid(g, "stuff", names="DIRT WOOL_DARK DOG_COAT STRAW", big=0.7, grit=0.5, cell=0.14, rim=0, dust=0, damp=0, dirt=0.3, decal=grown)


def trough(S):
    """The bricklayers' tin trough, their last mix set hard in it with the shape of a shovel."""
    S.piece("trough")
    L, W, H = 0.95, 0.56, 0.21
    S.frame((0, 0.02, 0), (0, 0, 3))
    lo, hi = A(L * 0.40, 0, W * 0.38), A(L / 2, H, W / 2)
    c = lambda sx, sz, q: A(sx * q[0], q[1], sz * q[2])
    for (ax, az), (bx, bz) in (((-1, -1), (1, -1)), ((1, -1), (1, 1)), ((1, 1), (-1, 1)), ((-1, 1), (-1, -1))):
        q = (c(ax, az, hi), c(bx, bz, hi), c(bx, bz, lo), c(ax, az, lo))
        out = unit(A(ax + bx, 0, az + bz))
        for o, k in ((out, 0), (-out, 1)):
            face(S, q, o, "metal", paint=("SILICATE_DARK", "LEAD_GREY"), amount=0.78, dens=1.1)
    g = [[A(x, 0.135 + 0.035 * np.sin(5 * x + 3 * z) + (0.03 if i in (0, 4) else 0), z) for x in np.linspace(-L * 0.465, L * 0.465, 6)] for i, z in enumerate(np.linspace(-W * 0.45, W * 0.45, 5))]
    S.grid(g, "concrete", decal=poured, damp=0)
    S.frame()


def board(S):
    """The site board, on two posts that no longer agree. The year was painted over once, by hand, and then nobody came at all."""
    S.piece("board")
    S.frame((0, 0, 0), (-7, 0, 5))
    W, H, y0 = 1.62, 0.98, 0.92
    for x, top in ((-0.62, 1.98), (0.60, 2.04)):
        beam(S, (x, -0.10, -0.05), (x + 0.02, top, -0.05), (0.075, 0.085), tone="dark", j=0.006, dens=0.8, damp=0.1)

    def words(c, rgb):
        rust = 0.55 * c.n(0.13, 671, 3) + 0.30 * c.n(0.03, 672) + 0.30 * ss(0.05, 0.0, c.edge) + 0.10 * ss(0.75, 1.0, c.v / c.h)
        for u in (0.18, 1.42):                                     # nails, and what ran from them
            for v in (0.07, 0.88):
                rgb = mix(rgb, "RUST", ss(0.022, 0.004, np.abs(c.u - u)) * (c.v > v) * ss(v + 0.3, v, c.v) * 0.8)
                rgb = mix(rgb, "GUARD_BOOTS", c.disc(u, v, 0.012))
        ink = c.text("СТРОИТЕЛЬСТВО", 0.17, 0.10, 0.077, 0.019, 3, 0.02)
        ink = np.maximum(ink, c.text("БЫТОВКИ", 0.30, 0.29, 0.115, 0.027, 5, 0.02))
        ink = np.maximum(ink, c.text("СРОК СДАЧИ:", 0.17, 0.57, 0.066, 0.016, 7, 0.02))
        ink = np.maximum(ink, c.text("IV КВ. 19", 0.17, 0.74, 0.080, 0.019, 9, 0.02))
        rgb = mix(rgb, "GUARD_OLD_COAT_DARK", ink * (0.55 + 0.35 * c.n(0.08, 673, 2)))
        patch = c.rect(0.93, 0.70, 1.19, 0.90, 0.012)              # a daub of another paint, and the new year on it
        rgb = mix(rgb, ramp(c.fine, ["WHITEWASH_DARK", "SILICATE_LIGHT"]), patch * 0.92)
        rgb = mix(rgb, "OXIDE_RED", c.text("91", 0.95, 0.735, 0.086, 0.021, 11, 0.06) * 0.9)
        rgb = mix(rgb, "SOOT", ss(0.55, 0.75, c.n((0.05, 0.9, 0.05), 674, 2)) * 0.45)
        return mix(rgb, ramp(0.7 * c.fine + 0.3 * c.n(0.05, 675), ["GUARD_BOOTS", "SOOT", "RUST", "OXIDE_RED"]), ss(0.50, 0.53, rust - 0.10 * (ink > 0.5) - 0.05 * ((c.u > 0.12) & (c.u < 1.5) & (c.v > 0.08) & (c.v < 0.88))))
    tin = dict(paint=("PAINT_GREEN_FADED", "GUARD_OLD_CAP_TOP"), amount=0.15, chips=0.3, damp=0)
    a = [(-W / 2, y0 + H, 0.0), (W / 2, y0 + H, 0.0), (W / 2, y0, 0.0), (-W / 2 + 0.03, y0 + 0.02, 0.0)]
    S.quad(*a, "metal", hard="lrtb", dens=1.8, decal=words, **tin)
    S.quad(A(*a[1]) - A(0, 0, 0.006), A(*a[0]) - A(0, 0, 0.006), A(*a[3]) - A(0, 0, 0.006), A(*a[2]) - A(0, 0, 0.006), "metal", dens=0.7, **RUSTY)
    S.frame()


def site(S, cfg):
    hut(S, cfg)
    slabs(S)
    pallet(S)
    sand(S)
    trough(S)
    board(S)
