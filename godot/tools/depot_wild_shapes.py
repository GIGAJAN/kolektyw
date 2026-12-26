"""The wild allotments between the tin garages and the wagon graveyard (#1147), set "wild" of bake_depot_props.py. Placed by
scripts/depot6/depot6_wild_plots.gd from data/depot6/wild_plots.json. Every piece stands round its own 0, 0; x east, y up, z = the map's
z (the garages lie at -z, the graveyard at +z). Boards, palings, barrel, tar paper, stalks and stumps are the allotment garden's own
(plots_*_shapes.py): this is the same garden, twenty years further gone. New here: the shed that stands open and the heap of sleepers.
"""
import json
import os
import numpy as np
import cellar_props_kit as kit
from cellar_props_kit import A, mix, ramp, ss, turn, unit
from cellar_props_shapes import beam, plank
from plots_middle_shapes import grown, pales
from plots_shapes import BLUE, GREEN, GREYP, OLD, felt, stalks
from plots_sheds_shapes import lean, years
from plots_site_shapes import barrel, corrugated

ROT = ("dark", "dark", "old", "grey")
WHITE = ("WHITEWASH_DARK", "SILICATE_DARK")
kit.WOODS.update(rot="TAR MUD SOOT WOOD_DARK MORTAR_DARK DIRT")          # wood that lies in the wet: no orange, no varnish
SHED = (2.6, 2.0)            # its footprint: the same numbers as the colliders in wild_plots.json
HEAP = (2.6, 1.25, 1.1)


def only(S, make, names):
    """Runs somebody else's maker and keeps just these of its pieces: {their name: name here}."""
    charts, solids = len(S.charts), len(S.solids)
    make(S, None)
    S.charts[charts:] = [c for c in S.charts[charts:] if c.part["piece"] in names]
    S.solids[solids:] = [(c, b, h, names[n]) for c, b, h, n in S.solids[solids:] if n in names]
    for p in {id(c.part): c.part for c in S.charts[charts:]}.values():
        p["piece"] = names[p["piece"]]
    S.frame()


def swallowed(k):
    """Earth, moss and rot coming up over old wood: k = how much of it."""
    def f(c, rgb):
        up = ss(-0.2, 0.7, c.N[..., 1])
        rgb = mix(rgb, ramp(c.fine, ["GRASS_DARK", "MOSS", "GRASS_DULL"]), ss(0.52, 0.66, c.n(0.10, 401, 3) + 0.10 * up) * k)
        return mix(rgb, "MUD", ss(0.46, 0.66, c.n(0.17, 402, 3)) * k)
    return f


# ================================================================ beds

def beds(S):
    """Boards on edge round black earth, sunk to their upper rim: some gone, some fallen outward, stakes at the corners askew."""
    r = S.rng
    path = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "data", "depot6", "wild_plots.json")
    with open(path, encoding="utf8") as f:
        todo = json.load(f)["beds"]
    for i, (x, z, L, W, _) in enumerate(todo):
        S.piece("bed%d" % i)
        S.frame()
        gone = ss(80.0, 86.0, np.array(z))                       # nearer the graveyard less is left
        c = [A(-L / 2, 0, -W / 2), A(L / 2, 0, -W / 2), A(L / 2, 0, W / 2), A(-L / 2, 0, W / 2)]
        for k in range(4):
            a, b = c[k], c[(k + 1) % 4]
            out = unit(np.cross(b - a, A(0, 1, 0)))
            if np.dot(out, (a + b) / 2) < 0:
                out = -out
            n = max(1, int(round(np.linalg.norm(b - a) / 1.7)))
            for j in range(n):
                if r.random() < 0.10 + 0.30 * gone:
                    continue
                p, q = a + (b - a) * (j + r.uniform(0.0, 0.05)) / n, a + (b - a) * (j + 1 - r.uniform(0.0, 0.10)) / n
                flat = r.random() < 0.22
                roll = r.uniform(62, 84) if flat else r.normal(6, 7)
                y0, y1 = (0.02, 0.03) if flat else (r.uniform(0.01, 0.08), r.uniform(0.0, 0.10))
                t = unit(q - p)
                m = (p + q) / 2 + out * (0.12 if flat else 0.02) + A(0, (y0 + y1) / 2, 0)
                yaw = -np.degrees(np.arctan2(t[2], t[0]))
                S.box(m, (np.linalg.norm(q - p), 0.18, 0.034), "wood", rot=turn(0, yaw, 0) @ turn(roll, 0, np.degrees((y1 - y0) / np.linalg.norm(q - p))), j=0.014, skip="-y",
                      tone=ROT[r.integers(4)], damp=0.8, decal=swallowed(0.45 + 0.4 * gone))
            if r.random() < 0.8:
                S.box(a + A(r.normal(0, 0.02), 0.09, r.normal(0, 0.02)), (0.05, r.uniform(0.26, 0.42), 0.05), "wood", rot=(r.normal(0, 9), r.uniform(0, 40), r.normal(0, 9)), j=0.006, skip="-y", tone="dark")


# ================================================================ palings, junk

def fences(S):
    r = S.rng
    S.piece("pale_flat")                                          # pushed over long ago; the mud has it by now
    S.frame((0, 0.055, 0.60), (-88, 4, 2))
    n0 = len(S.parts)
    pales(S, 2.7, 16, (2, 9, 10), (5, 13), GREEN)
    for p in S.parts[n0:]:
        p["o"]["decal"] = swallowed(0.55)
    S.frame()
    beam(S, (1.30, -0.05, 0.60), (1.52, 0.44, 0.70), (0.08, 0.09), tone="dark", j=0.008)
    S.piece("pale_lean")
    S.frame((0, 0, 0), (-29, 0, -3))
    pales(S, 2.5, 14, (4, 5, 11), (1, 8), BLUE)
    S.frame()
    for x, z, h in ((-1.20, 0.02, 1.16), (1.18, 0.05, 0.72)):
        beam(S, (x, -0.05, z), (x + r.normal(0, 0.04), h, z - 0.42 * h), (0.085, 0.09), tone="dark", j=0.008)
    S.piece("pale_broken")
    S.frame((-0.62, 0, 0), (9, 5, -7))
    pales(S, 1.3, 8, (3,), (5, 7), WHITE)
    S.frame((0.74, 0.08, 0.36), (-71, -17, 5))
    pales(S, 1.2, 7, (4,), (0, 2), WHITE)
    S.frame()
    beam(S, (-1.28, -0.05, 0.05), (-1.38, 1.24, 0.14), (0.09, 0.09), tone="dark", j=0.008)


def junk(S):
    r = S.rng
    S.piece("barrel")
    barrel(S, lambda x, y, z, ry=0.0, rx=0.0, rz=0.0: S.frame((x, y - 0.05, z), (rx, ry, rz)), 0, 0, 0.29, 0.88, BLUE, 5.0)
    S.piece("barrel_down")                                        # rolled off, half sunk, one end rusted through
    barrel(S, lambda x, y, z, ry=0.0, rx=0.0, rz=0.0: S.frame((-0.42, 0.19, 0), (0, 0, -86)), 0, 0, 0.29, 0.88, GREEN, 0.0)
    S.piece("boards")                                             # boards somebody pulled off and dropped
    S.frame()
    for i, (x, z, a, L) in enumerate(((0, 0, 4, 1.9), (0.2, 0.22, -9, 1.5), (-0.15, 0.1, 27, 1.7), (0.35, -0.25, -40, 1.1), (-0.5, -0.28, 74, 0.8))):
        d = A(np.cos(np.radians(a)), 0, np.sin(np.radians(a))) * L / 2
        y = 0.025 + 0.026 * i
        beam(S, A(x, y, z) - d, A(x, y + r.uniform(0.0, 0.05), z) + d, (0.026, r.uniform(0.10, 0.17)), tone=OLD[r.integers(6)], j=0.006, damp=0.7, decal=swallowed(0.4))
    S.piece("tin")                                                # wavy sheets off a roof: one flat, one with a corner bent up
    S.frame((0, 0.045, 0.5), (-88, 0, 0))
    corrugated(S, 0.95, 1.15, n=13, paint=("ETERNIT", "LEAD_GREY"), amount=0.85, dens=0.8)
    S.frame((0.5, 0.075, 0.62), (-81, 24, 0))
    corrugated(S, 0.80, 1.05, n=11, paint=GREYP, amount=0.90, dens=0.8, bend=0.05)
    S.frame()


def dry(S):
    r = S.rng
    for i, (kind, h, w) in enumerate((("umbel", 1.15, 0.60), ("dock", 0.85, 0.50), ("umbel", 0.95, 0.55))):
        S.piece("stalk%d" % i)
        S.frame()
        for a in (r.uniform(0, 30), r.uniform(80, 110)):
            d, t = A(np.cos(np.radians(a)), 0, np.sin(np.radians(a))) * w / 2, A(r.normal(0, 0.06), h, r.normal(0, 0.06))
            S.quad(t - d, t + d, d + A(0, -0.02, 0), -d + A(0, -0.02, 0), "stuff", hard="", layer="cut", names="STRAW", dens=0.95, dust=0, dirt=0.5, damp=0.6, decal=stalks(kind))


# ================================================================ the shed

def shed(S):
    """A tool shed with its front gone (the front looks to -z, at the garages): three walls of boards, half a roof, all of it leaning."""
    r = S.rng
    S.piece("shed")
    W, D = SHED
    H = 2.06
    n0 = len(S.parts)
    age = years(W, D, [])

    def wall(L, gaps, holes=(), snapped=()):
        """Upright boards in the plane x = 0, outside at -x; an inner face you can stand in front of."""
        z, i = -L / 2, 0
        while z < L / 2 - 0.02:
            b = min(z + 0.155 * r.uniform(0.7, 1.35), L / 2)
            if L / 2 - b < 0.05:
                b = L / 2
            if i not in holes:
                extra = dict(paint=GREEN if r.random() < 0.7 else BLUE, peel=r.uniform(0.55, 0.75)) if r.random() < 0.28 else {}
                y0 = 0.03 + abs(r.normal(0, 0.03))
                y1 = 1.22 if i in snapped else H - 0.03 - abs(r.normal(0, 0.02))
                plank(S, 0.012 + r.normal(0, 0.003), y0, y1, z + gaps, b - gaps, OLD[r.integers(6)] if r.random() > 0.10 else "newer", lean=0.5, nails=(0.38, 1.62), **extra)
                k = -1
                while S.parts[k]["mat"] != "wood" or "decal" not in S.parts[k]["o"]:
                    k -= 1
                    if -k > 6:
                        break
                else:
                    old = S.parts[k]["o"]["decal"]
                    S.parts[k]["o"]["decal"] = lambda c, rgb, old=old: age(c, old(c, rgb))
                    S.parts[k]["back"], S.parts[k]["backs"] = 0.6, "+x-z+z"
            z, i = b, i + 1

    S.frame((-W / 2, 0, 0), (0, 0, 0))                             # west
    wall(D, 0.004, holes=(), snapped=(2,))
    S.frame((W / 2, 0, 0), (0, 180, 0))                            # east
    wall(D, 0.003)
    S.frame((0, 0, D / 2), (0, 90, 0))                             # north, toward the graveyard: the one that hides you
    wall(W, 0.002)
    S.frame()
    aged = dict(decal=age)
    # frame: corner posts, rails inside, a sill rotted to the ground
    for x, z, h in ((-1, 1, H), (1, 1, H), (-1, -1, H - 0.02), (1, -1, H + 0.02)):
        beam(S, (x * (W / 2 - 0.055), -0.03, z * (D / 2 - 0.055)), (x * (W / 2 - 0.055), h, z * (D / 2 - 0.055)), (0.08, 0.08), tone="dark", j=0.006, **aged)
    for y in (0.40, 1.64):
        beam(S, (-W / 2 + 0.05, y, D / 2 - 0.045), (W / 2 - 0.05, y + 0.02, D / 2 - 0.045), (0.07, 0.04), tone="dark", skip="+z", **aged)
        for x in (-1, 1):
            beam(S, (x * (W / 2 - 0.045), y + 0.01, -D / 2 + 0.05), (x * (W / 2 - 0.045), y, D / 2 - 0.05), (0.04, 0.07), tone="dark", **aged)
    beam(S, (W / 2 - 0.05, 0.45, -D / 2 + 0.12), (W / 2 - 0.05, 1.60, D / 2 - 0.15), (0.03, 0.09), tone="old", **aged)
    # a sheet of tin nailed over the north wall where boards had gone soft; the snapped board on the west side lies in the grass
    S.frame((0.52, 0.42, D / 2 + 0.03), (0, 0, 2.5))
    corrugated(S, 0.85, 1.05, n=13, paint=GREYP, amount=0.8, dens=0.8)
    S.frame()
    # roof: rafters over the whole of it, front to back; boards and tar paper are left on the east half only
    beam(S, (-W / 2 - 0.10, H + 0.06, -D / 2 + 0.05), (W / 2 + 0.10, H + 0.11, -D / 2 + 0.05), (0.08, 0.07), tone="dark", **aged)
    top = lambda z: H + 0.13 - 0.11 * (z / D + 0.5)                # falls to the graveyard
    for i, x in enumerate((-1.12, -0.52, 0.10, 0.66, 1.22)):
        z0, z1 = (-D / 2 - 0.16, D / 2 + 0.18) if i != 1 else (-D / 2 - 0.12, 0.25)   # one has snapped
        beam(S, (x, top(z0) + 0.03, z0), (x + r.normal(0, 0.03), top(z1) + 0.03 - (0.22 if i == 1 else 0), z1), (0.05, 0.085), tone="grey", j=0.005, **aged)
    z = -D / 2 - 0.18
    while z < D / 2 + 0.15:
        b = z + r.uniform(0.15, 0.24)
        left = -0.05 + r.uniform(-0.28, 0.22)                      # torn off unevenly
        beam(S, (left, top((z + b) / 2) + 0.085, (z + b) / 2), (W / 2 + 0.16, top((z + b) / 2) + 0.09, (z + b) / 2 + r.normal(0, 0.01)), (0.022, b - z - 0.008), tone=("dark", "old", "grey")[r.integers(3)], shade=-0.05, dens=0.8, **aged)
        z = b
    xs = np.linspace(0.0, W / 2 + 0.22, 7)
    zs = np.linspace(-D / 2 - 0.24, D / 2 + 0.26, 7)
    g = []
    for i, zz in enumerate(zs):
        row = []
        for k, x in enumerate(xs):
            y = top(zz) + 0.112 + abs(r.normal(0, 0.008)) - (0.06 if i in (0, 6) or k == 6 else 0)
            row.append(A(x + 0.12 * np.sin(zz * 2.3) * (k == 0), y, zz))
        g.append(row)
    S.grid(g, "stuff", layer="cut", names="TAR", dens=0.9, dust=0.6, decal=lambda c, rgb: felt(c))
    flap = [[A(0.02 - 0.34 * i / 3 - 0.05 * np.sin(k), top(zz) + 0.10 - 0.62 * (i / 3) ** 1.5 + 0.03 * np.sin(2 * k + i), zz + 0.04 * i) for i in range(4)] for k, zz in enumerate(np.linspace(-0.15, 0.75, 4))]
    S.grid(flap, "stuff", layer="cut", names="TAR", dens=0.8, dust=0.6, decal=lambda c, rgb: felt(c))     # a strip hanging through the hole
    beam(S, (-0.85, top(0.1) - 0.02, 0.35), (-0.18, 1.02, -0.55), (0.022, 0.15), tone="old", j=0.006, **aged)   # a roof board that came down inside
    # left inside: a shelf on one nail, a spade handle, an old crate split open, leaves blown into the corner
    beam(S, (W / 2 - 0.16, 1.18, 0.10), (W / 2 - 0.16, 1.02, 0.88), (0.022, 0.20), tone="brown", **aged)
    S.tube([(-0.95, 0.02, 0.55), (-1.02, 0.7, 0.72), (-1.10, 1.28, 0.86)], 0.017, 5, "wood", tone="brown")
    for i, (x, y, ry, rx) in enumerate(((0.62, 0.13, 8, 0), (0.62, 0.13, 98, 0), (0.82, 0.10, 30, 62))):
        S.box((x, y, 0.62), (0.52, 0.24, 0.018), "wood", rot=(rx, ry, 3), j=0.006, tone=("grey", "old", "brown")[i], nails=())
    beam(S, (-0.4, 0.02, 0.2), (0.75, 0.035, -0.35), (0.024, 0.14), tone="dark", damp=0.9, decal=swallowed(0.5))
    # everything has gone over together: top 10 cm east and 6 cm toward the graveyard (3.3 degrees)
    lean(S, n0, len(S.parts), lambda x, y, z: (0.050 * np.maximum(y, 0), 0 * y, 0.029 * np.maximum(y, 0)))


# ================================================================ the heap

def heap(S):
    """Sleepers taken up from the graveyard, stacked crosswise and slid; boards thrown on top. Fills its collider, no more, no less."""
    r = S.rng
    S.piece("heap")
    W, H, D = HEAP

    def tarred(c, rgb):
        """Creosote gone grey on top and black below; the pale prints of the rail plates, bolt holes in them."""
        rgb = mix(rgb, ramp(0.4 + 0.5 * (c.n(0.12, 411, 3) - 0.4), "TAR SOOT CINDER".split()), ss(0.66, 0.40, c.n(0.25, 412, 3)) * 0.65)
        if c.ch.grain == "u" and c.w > 1.5:
            for u in (0.42, c.w - 0.46):
                rgb = mix(rgb, "RUST", c.rect(u - 0.12, 0.02, u + 0.12, c.h - 0.02, 0.035) * ss(0.35, 0.65, c.n(0.06, 413, 2)) * 0.45)
                rgb = mix(rgb, "COAL", sum(c.disc(u + s, c.h * q, 0.014) for s, q in ((-0.07, 0.3), (0.07, 0.7))))
        return swallowed(0.28)(c, rgb)
    wood = dict(tone="dark", decal=tarred, j=0.012)
    h, y = 0.165, 0.0
    for lay in range(5):
        if lay % 2 == 0:                                           # along the heap, four abreast
            for k in range(4):
                z = -D / 2 + 0.135 + k * (D - 0.27) / 3
                if lay == 2 and k == 1:
                    continue                                       # one has been pulled out: a black slot
                short = 0.25 if (lay, k) in ((2, 3), (4, 0)) else 0.0
                S.box((r.normal(0, 0.012) + short / 2, y + h / 2, z), (W - 0.05 - short, h - 0.006, 0.235), "wood", rot=(r.normal(0, 0.8), r.normal(0, 0.6), 0), skip="-y", dens=0.9 if k in (0, 3) else 0.5, **wood)
        else:                                                      # across, short pieces
            for k in range(6):
                x = -W / 2 + 0.14 + k * (W - 0.28) / 5 + r.normal(0, 0.03)
                S.box((x, y + h / 2, r.normal(0, 0.01)), (0.235, h - 0.006, D - 0.04 - (0.12 if k == 2 else 0)), "wood", rot=(0, r.normal(0, 2.0), r.normal(0, 0.8)), skip="-y", dens=0.8, **wood)
        y += h
    for k in range(9):                                             # boards on top, thrown any way, still inside the outline
        a = (3, -4, 7, -8, 2, -2, 9, -6, 4)[k]
        L = r.uniform(1.7, 2.5)
        x, z = r.uniform(-1, 1) * (W - L) / 2, -0.36 + 0.72 * ((k * 5) % 9) / 8
        q = y + 0.02 + 0.043 * k
        d = A(np.cos(np.radians(a)), 0, np.sin(np.radians(a))) * L / 2
        beam(S, A(x, q, z) - d, A(x, q + r.uniform(-0.02, 0.03), z) + d, (0.030, r.uniform(0.15, 0.24)), tone=OLD[r.integers(6)], j=0.008, decal=swallowed(0.3), **(dict(paint=GREEN, peel=0.7) if k in (2, 6) else {}))
    S.box((-0.55, H - 0.10, 0.08), (0.95, 0.15, 0.22), "wood", rot=(0, 24, 3), skip="-y", **wood)   # one more sleeper end keeps them down
    for x, z in ((-0.7, -D / 2 - 0.01), (0.75, D / 2 + 0.01)):    # stakes that held the stack
        beam(S, (x, -0.05, z), (x + r.normal(0, 0.05), H + r.uniform(-0.2, 0.02), z), (0.05, 0.05), tone="dark", j=0.006)


def wild(S):
    beds(S)
    fences(S)
    junk(S)
    dry(S)
    only(S, grown, {"tripod0": "tripod", "cabbage0": "cabbage0", "cabbage1": "cabbage1"})
    shed(S)
    heap(S)
    for p in S.parts:
        if p["o"].get("tone") == "dark":
            p["o"]["tone"] = "rot"
    for name in {c.part["piece"] for c in S.charts} - {s[3] for s in S.solids}:   # the bake asks every piece for its solid parts; sheets and cards have none
        S.solids.append((A(0, -9, 0), np.eye(3), A(0.01, 0.01, 0.01), name))
