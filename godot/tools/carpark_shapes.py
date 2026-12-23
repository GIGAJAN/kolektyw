"""What stands in the night car park (#860) beside its cars: the row of tin garages, the watchman's booth, fence, gate, kerb and litter.
World metres, or metres round a piece's own 0, 0 where it says so. Numbers: data/carpark/sample.json. Triangles go to the outline; ribs, welds,
bolts, runs of rust and numbers are painted. Every sheet is dented, leans and sags a little, by the seed.
"""
import numpy as np
import cellar_props_kit as kit
from cellar_props_kit import A, mix, ramp, ss, turn
from cellar_props_shapes import beam, netting, padlock, plank
from plots_shapes import broken_concrete, rust_run

LIFT = 1.12
STEEL = ("FENCE_GREY", "LEAD_GREY")


# ================================================================ garages

def ribbed(paint_name, step=0.235, seed=0, number=None, words=(), low=0.0, laps=()):
    """The pressed ribs of a sheet with what gathers on them: shade beside each rib, rust from the ground, seams, runs under the roof."""
    def f(c, rgb):
        e = (c.u + 0.012 * np.sin(c.v * 2 + seed)) % step
        rgb = mix(rgb, "COAL", ss(0.014, 0.004, np.abs(e - 0.050)) * 0.50)
        rgb = rgb * (1 + 0.16 * ss(0.012, 0.003, np.abs(e - 0.024)))[..., None]
        for q in laps:                                             # one sheet welded over the next, a bead of rust along it
            d = np.abs(c.u - q * c.w)
            rgb = mix(rgb, kit.rust(c), ss(0.030, 0.006, d + 0.05 * (c.n(0.05, 301 + seed, 2) - 0.5)) * 0.85)
            rgb = mix(rgb, "COAL", (d < 0.005) * 0.8)
        for i in range(int(c.w / 0.42)):
            u = 0.12 + i * 0.42 + c.r.normal(0, 0.03)
            if c.r.random() < 0.6:
                rgb = rust_run(c, rgb, u, 0.03, c.r.uniform(0.25, 1.1), c.r.uniform(0.015, 0.045), 0.75)
        rgb = mix(rgb, "SOOT", ss(0.10, 0.0, c.v + 0.08 * (c.n(0.15, 302) - 0.5)) * 0.5)
        y = c.P[..., 1]
        eaten = ss(0.62, 0.80, c.n(0.10, 303 + seed, 3) - 0.13 + 0.60 * ss(0.30, 0.02, y))
        rgb = mix(rgb, kit.rust(c, -0.05), eaten * 0.9)
        rgb = mix(rgb, "COAL", (c.n(0.07, 304 + seed, 3) + 0.42 * ss(0.12, 0.0, y) > 1.02) * 0.95)                # eaten right through at the foot
        rgb = mix(rgb, "MORTAR_DARK", np.full(y.shape, 0.42 if paint_name[0] == "OXIDE_RED" else 0.14) * (0.6 + 0.8 * c.n(0.4, 307, 3)))      # years of dust: no colour here is fresh
        if number:
            s, u, v, size = number
            ink = c.text(s, u, v, size, size * 0.17, seed + 3)
            ink = ink * (0.45 * c.n(0.10, 305, 3) + 0.35 * c.fine < 0.52)
            rgb = mix(rgb, "TEXT_PAPER", ink * 0.72)
        for s, u, v, size, colour in words:
            ink = c.text(s, u, v, size, size * 0.18, seed + 9)
            rgb = mix(rgb, colour, ink * (0.45 * c.n(0.14, 306, 3) + 0.4 * c.fine < 0.56) * 0.75)
        return rgb
    return f


def dented(S, w, h, dents, bulge=0.0, n=(8, 9), fold=None, **o):
    """A sheet standing at 0, 0 (x 0..w, y 0..h, it faces +z) with dents: (x, y, radius, depth). fold = a free corner bent out."""
    g = []
    for i in range(n[1]):
        row = []
        for k in range(n[0]):
            x, y = w * k / (n[0] - 1), h * (1 - i / (n[1] - 1))
            z = bulge * np.sin(np.pi * x / w) * np.sin(np.pi * y / h) + S.rng.normal(0, 0.003)
            for cx, cy, q, d in dents:
                z -= d * np.exp(-(((x - cx) ** 2 + (y - cy) ** 2) / q ** 2))
            if fold:
                z += fold[0] * max(0.0, x / w + (h - y) / h * fold[1] - fold[2]) ** 1.6
            row.append((x, y, z))
        g.append(row)
    return S.grid(g, "metal", **o)


def garage_frames(cfg):
    """Where each garage stands: middle of its front, turned so that its own +z looks out of the door."""
    q, z, out = cfg["garages"], cfg["garages"]["z0"], []
    for g in q["row"]:
        out.append(((q["x"] + g["set"], 0.0, z - g["w"] / 2), 90.0 + g["turn"], g))
        z -= g["w"] + 0.07
    return out


def garage(S, i, at, ry, g, deep, cfg_row):
    r, W, H, paint = S.rng, g["w"], g["h"], g["paint"]
    S.piece("garages")
    F = lambda x=0.0, y=0.0, z=0.0, a=0.0, b=0.0, d=0.0: S.frame(A(*at) + turn(0, ry, 0) @ A(x, y, z), turn_to(ry, a, b, d))

    def turn_to(base, a, b, d):
        return (b, base + a, d)
    tin = dict(paint=paint, amount=g["rust"], damp=0.8, tone=-0.16 if paint[0] == "OXIDE_RED" else 0.0)
    jamb, head = 0.13, 0.20
    rise = 0.17
    # frame round the doors
    F(-W / 2, 0, 0)
    S.quad((0, H, 0), (jamb, H, 0), (jamb, 0, 0.01), (0, 0, 0), "metal", dens=0.8, **tin)
    F(W / 2 - jamb, 0, 0)
    S.quad((0, H, 0), (jamb, H, 0), (jamb, 0, 0), (0, 0, 0.012), "metal", dens=0.8, **tin)
    F(-W / 2, 0, 0)
    under = H - head                                               # the low gable over the doors, one grid
    S.grid([[(W * k / 4, H + rise * (1 - abs(k - 2) / 2), 0.0) for k in range(5)], [(W * k / 4, under, 0.012 * (k % 2)) for k in range(5)]], "metal", dens=0.95,
           decal=ribbed(paint, seed=i, number=(g["number"], W / 2 - 0.17 + r.normal(0, 0.06), 0.10, 0.125)), **tin)
    # the doors
    lw = (W - 2 * jamb) / 2
    for side in (0, 1):
        opened = g.get("open", 0) if side else 0
        x = -W / 2 + jamb + side * lw
        dents = [(r.uniform(0.2, lw - 0.2), r.uniform(0.25, 0.75), r.uniform(0.18, 0.34), r.uniform(0.02, 0.06)), (r.uniform(0.2, lw - 0.2), r.uniform(0.9, 1.6), r.uniform(0.15, 0.3), r.uniform(-0.02, 0.03))]
        words = [w for w in g["words"] if not side] if "words" in g else [("НЕ СТАВИТЬ", 0.10, 0.62, 0.082, "BRICK_SOOT")] if i == 3 and side == 0 else [("КОЛЯ", 0.22, 1.10, 0.15, "TAR")] if i == 0 and side else []
        o = dict(dens=1.0, decal=ribbed(paint, seed=i * 2 + side, words=words, laps=(0.5,) if (i + side) % 3 == 0 else ()), **tin)
        gap, sag = 0.012, r.uniform(-0.6, 0.6)
        if opened:                                                 # forced: it hangs from its right edge, the free corner bent up and out
            F(x + lw, 0.03, 0.02, 180 + opened, 0, -2.2)
            back = dict(dens=0.6, paint=("CINDER", "SOOT"), amount=0.42, tone=-0.12)
            dented(S, lw - gap, under - 0.05, dents, 0.02, (9, 10), (-0.55, 0.75, 0.95), **back)
            F(x + lw, 0.03, 0.035, 180 + opened, 0, -2.2)
            m = dict(o)
            g2 = []
            for a in range(10):                                    # the painted outside: the same bent sheet seen from the other face
                yy = (under - 0.05) * (1 - a / 9)
                row = []
                for k in range(9):
                    xx = (lw - gap) * (1 - k / 8)
                    zz = -0.012 + 0.02 * np.sin(np.pi * xx / lw) * np.sin(np.pi * yy / under) - 0.55 * max(0.0, xx / lw + (a / 9) * 0.75 - 0.95) ** 1.6
                    for cx, cy, q, d in dents:
                        zz -= d * np.exp(-(((xx - cx) ** 2 + (yy - cy) ** 2) / q ** 2))
                    row.append((xx, yy, zz))
                g2.append(row)
            S.grid(g2, "metal", **m)
        else:
            F(x + gap, 0.02 + r.uniform(0, 0.012), 0.022 + 0.010 * side, r.uniform(-0.7, 0.7), 0, sag)
            dented(S, lw - gap, under - 0.035, dents, 0.018, (8, 9), **o)
        if not opened:                                             # bars welded on, hinges on the outer edge
            edge = 0.04 if side == 0 else lw - 0.05
            for y in (0.28, under - 0.32):
                S.box((edge, y, 0.03), (0.05, 0.13, 0.045), "metal", amount=0.85, dens=0.9, skip="-z")
            S.box((lw / 2, under * 0.50, 0.022), (lw * 0.94, 0.045, 0.03), "metal", rot=(0, 0, r.normal(0, 0.8)), dens=0.8, skip="-z", **tin)
    if not g.get("open"):
        F(0.02, under * 0.47, 0.085, -90)
        padlock(S, 0, 0, 0, 1.9, paint=("BRASS_DARK", "LEAD_GREY") if i % 2 else ("ALUMINIUM", "LEAD_GREY"))
    else:                                                          # the hasp torn off and left hanging
        F(-0.12, under * 0.47, 0.05, 0, 0, 38)
        S.box((0, 0, 0), (0.17, 0.035, 0.006), "metal", amount=0.9, dens=1.8)
    # sides, roof
    # only the ends of the row are seen whole (local +x is the far end)
    for s, seen in ((-1, i == 0), (1, i == len(cfg_row) - 1)):
        g3 = [[(s * W / 2 + s * 0.018 * np.sin(k * 1.9 + a) * (0 < a < 3), H * (1 - a / 3), -deep * k / 8 if s > 0 else -deep * (1 - k / 8)) for k in range(9)] for a in range(4)] if seen else \
             [[(s * W / 2, H, 0 if s > 0 else -0.6), (s * W / 2, H, -0.6 if s > 0 else 0)], [(s * W / 2, 0, 0 if s > 0 else -0.6), (s * W / 2, 0, -0.6 if s > 0 else 0)]]
        F()
        S.grid(g3, "metal", dens=0.62 if seen else 0.5, decal=ribbed(paint, 0.30, seed=20 + i, laps=(0.33, 0.68)) if seen else None, **tin)
    F()
    over = 0.09
    for s in (-1, 1):
        a, b = (-W / 2 - 0.05, H - 0.02), (0.0, H + rise + 0.015)
        p, q = (a, b) if s < 0 else ((0.0, H + rise + 0.015), (W / 2 + 0.05, H - 0.02))
        S.quad((p[0], p[1], -deep), (q[0], q[1], -deep), (q[0], q[1] + r.normal(0, 0.006), over), (p[0], p[1] + r.normal(0, 0.006), over), "metal", dens=0.16, amount=0.8)
        beam(S, (p[0], p[1] - 0.02, over - 0.01), (q[0], q[1] - 0.02, over - 0.01), (0.03, 0.055), "metal", amount=0.75, dens=0.8, paint=STEEL)
    if g.get("open"):                                              # the dark inside
        x0, x1, h = -W / 2 + 0.03, W / 2 - 0.03, H - 0.02
        ins = dict(paint=("SOOT", "COAL"), amount=0.45, dens=0.3)
        S.quad((x0, h, 0), (x0, h, -deep), (x0, 0, -deep), (x0, 0, 0), "metal", **ins)
        S.quad((x1, h, -deep), (x1, h, 0), (x1, 0, 0), (x1, 0, -deep), "metal", **ins)
        S.quad((x0, h, -deep + 0.05), (x1, h, -deep + 0.05), (x1, 0, -deep + 0.05), (x0, 0, -deep + 0.05), "metal", **ins)
        S.quad((x0, h, 0), (x1, h, 0), (x1, h, -deep), (x0, h, -deep), "metal", **ins)
        S.quad((x0, 0.012, -deep), (x1, 0.012, -deep), (x1, 0.012, 0.0), (x0, 0.012, 0.0), "stuff", names="COAL GUARD_BOOTS SOOT MUD", dens=0.5)
        for y in (0.75, 1.35):                                     # a shelf with tins, old tyres in the corner
            F(0, 0, 0)
            beam(S, (x1 - 0.18, y, -3.4), (x1 - 0.18, y + 0.02, -1.4), (0.03, 0.30), tone="dark", dens=0.4)
        for k, y in enumerate((0.10, 0.29, 0.47)):
            tyre(S, (-W / 2 + 0.52 + 0.05 * k, y, -1.75 + 0.04 * k), (0, 1, 0), 0.31, 0.6)
        F(0.12, 0.0, -1.2)
        S.lathe((0.75, 0, -1.4), [(0.13, 0), (0.14, 0.30)], 8, "metal", amount=0.7, dens=0.6)
    S.frame()


def tyre(S, c, axis, q, dens=0.8, white=0.0, n=12):
    """An old tyre lying or standing at c."""
    ax = kit.unit(A(*axis))
    x = kit.unit(np.cross(ax, A(0, 0, 1) if abs(ax[2]) < 0.9 else A(1, 0, 0)))
    y = np.cross(ax, x)
    prof = [(0.56, -0.07), (0.72, -0.095), (0.93, -0.085), (1.0, -0.05), (1.0, 0.05), (0.93, 0.085), (0.72, 0.095), (0.56, 0.07)]
    ang = np.linspace(2 * np.pi, 0, n + 1)
    g = [[A(*c) + (x * np.cos(t) + y * np.sin(t)) * q * a + ax * b for t in ang] for a, b in prof]

    def rub(cc, **_):
        lug = (((cc.u * 11) % 1) < 0.35) & (np.abs(cc.v / cc.h - 0.5) < 0.24)
        t = 0.45 + 0.6 * (cc.n(0.08, 321, 3) - 0.5) + 0.25 * (cc.fine - 0.5)
        rgb = ramp(t, ["COAL", "GUARD_BOOTS", "TAR", "CINDER"])
        rgb = mix(rgb, "NEAR_BLACK", lug * 0.8)
        if white:                                                  # whitewashed by the watchman, half of it gone
            on = 0.6 * cc.n(0.13, 322, 3) + 0.35 * cc.fine + 0.5 * ss(0.12, 0.0, cc.P[..., 1]) < white
            rgb = mix(rgb, ramp(t + 0.1, ["CINDER", "WHITEWASH_DARK", "PLASTER"]), on * 0.85)
        return rgb
    kit.MATS["tyre_%d" % (white * 100)] = rub
    S.grid(g, "tyre_%d" % (white * 100), dens=dens, dirt=0.9)


def garages(S, cfg):
    for i, (at, ry, g) in enumerate(garage_frames(cfg)):
        garage(S, i, at, ry, g, cfg["garages"]["depth"], cfg["garages"]["row"])


# ================================================================ booth

def booth(S, cfg):
    """Plywood on a timber frame, tin over the holes, a slanting tin roof, one dark window. Round its own middle; the door looks to -x (the gate)."""
    r, (W, D), H = S.rng, cfg["booth"]["size"], cfg["booth"]["h"]
    x0, x1, z0, z1, B = -W / 2, W / 2, -D / 2, D / 2, 0.18
    S.piece("booth")

    def ply(c, rgb):
        """Sheets of plywood: seams, nails with runs, plies coming apart at the foot, damp."""
        for q in (0.0, c.w * 0.52, c.w):
            rgb = mix(rgb, "COAL", ss(0.010, 0.004, np.abs(c.u - q)) * 0.85)
        y = c.P[..., 1]
        for u in (0.05, c.w * 0.52 - 0.04, c.w * 0.52 + 0.04, c.w - 0.05):
            for v in np.arange(0.1, c.h, 0.34):
                v = v + 0.03 * np.sin(v * 9 + u * 5)
                rgb = mix(rust_run(c, rgb, u, v, 0.16, 0.016), "TAR", c.disc(u, v, 0.008))
        wet = ss(0.55, 0.18, y - 0.25 * (c.n(0.14, 331, 3) - 0.4))
        rgb = rgb * (1 - 0.5 * wet[..., None])
        peel = ss(0.64, 0.74, c.n((0.16, 0.05, 0.16), 332, 3) + 0.35 * ss(0.6, 0.2, y))
        rgb = mix(rgb, ramp(c.fine, ["WOOD_DARK", "VARNISH", "WOOL_DARK"]), peel * 0.75)
        return mix(rgb, "SOOT", ss(0.18, 0.0, c.v + 0.1 * (c.n(0.12, 333) - 0.5)) * 0.55)
    wall = dict(tone="grey", paint=("PAINT_GREEN_FADED", "OIL_GREEN_DARK"), peel=0.60, decal=ply, dens=0.95)
    top = lambda x: H - 0.26 * (x - x0) / W                       # the roof falls to the back (+x)
    # north and south sides, the back
    S.quad((x0, top(x0), z1), (x1, top(x1), z1), (x1, B, z1), (x0, B, z1), "wood", **wall)
    S.quad((x1, top(x1), z0), (x0, top(x0), z0), (x0, B, z0), (x1, B, z0), "wood", **wall)
    S.quad((x1, top(x1), z1), (x1, top(x1), z0), (x1, B, z0), (x1, B, z1), "wood", **dict(wall, dens=0.5))
    # the front: door in its +z half, window beside it
    d0, d1, wz0, wz1, wy0, wy1, dh = -0.05, 0.70, z0 + 0.17, -0.22, 1.05, 1.68, 1.92
    for a, b, lo, hi in ((d1, z1, B, H), (d0, d1, dh, H), (z0, d0, wy1, H), (z0, wz0, wy0, wy1), (wz1, d0, wy0, wy1), (z0, d0, B, wy0)):
        S.quad((x0, hi, a), (x0, hi, b), (x0, lo, b), (x0, lo, a), "wood", hard="", **wall)

    def pane(c, rgb):
        rgb = ramp(0.42 + 0.7 * (c.n(0.16, 341, 3) - 0.5) + 0.15 * (c.fine - 0.5), ["NEAR_BLACK", "COAL", "CAB_GLASS", "GLASS_DIRTY"])
        rgb = mix(rgb, "MORTAR_GREY", ss(0.55, 0.8, c.n(0.10, 342, 3) + 0.3 * ss(c.h * 0.5, c.h, c.v)) * 0.45)
        rag = (c.u > c.w * 0.56) & (c.v < c.h * 0.8 + 0.03 * np.sin(c.u * 40))                                    # a rag for a curtain
        rgb = mix(rgb, ramp(0.5 + 0.4 * np.sin(c.u * 70), ["GUARD_BOOTS", "MORTAR_DARK", "WALLPAPER_DARK"]), rag * 0.6)
        rgb = mix(rgb, "SILICATE_LIGHT", c.strokes([[(0.0, 0.42), (0.16, 0.30), (0.30, 0.46)], [(0.16, 0.30), (0.20, 0.0)]], 0.006) * 0.7)
        return mix(rgb, "COAL", (c.edge < 0.012) * 0.9)
    S.quad((x0 + 0.05, wy1, wz0), (x0 + 0.05, wy1, wz1), (x0 + 0.05, wy0, wz1), (x0 + 0.05, wy0, wz0), "stuff", names="COAL CAB_GLASS", decal=pane, dens=1.3, dirt=0.4, dust=0)
    for a, b in (((wy0, wz0), (wy0, wz1)), ((wy1, wz0), (wy1, wz1)), ((wy0, wz0), (wy1, wz0)), ((wy0, wz1), (wy1, wz1)), ((wy0, (wz0 + wz1) / 2 + 0.05), (wy1, (wz0 + wz1) / 2 + 0.05))):
        beam(S, (x0 - 0.004, a[0], a[1]), (x0 - 0.004, b[0], b[1]), (0.075, 0.05), tone="grey", paint=("WHITEWASH_DARK", "SILICATE_DARK"), peel=0.6, dens=1.1)
    beam(S, (x0 - 0.10, wy0 - 0.03, wz0 - 0.06), (x0 - 0.10, wy0 - 0.045, wz1 + 0.05), (0.022, 0.16), tone="grey", dens=1.0)
    # the door: planks, a tin patch, shut, a little askew
    S.frame((x0 - 0.018, B + 0.02, d1 - 0.02), (0, 0, 0.0))
    S.frame((x0 - 0.018, B + 0.02, d1 - 0.02), (1.1, 0, 0))
    n = 5
    for k in range(n):
        w = (d1 - d0 - 0.04) / n
        plank(S, 0, 0.0, dh - B - 0.04 - abs(r.normal(0, 0.01)), -(k + 1) * w + 0.003, -k * w - 0.003, "brown", paint=("OXIDE_RED", "BRICK_SOOT"), peel=0.55, nails=(0.25, 1.45), lean=0.2)
    for y in (0.25, 1.45):
        S.box((-0.022, y, -0.17), (0.008, 0.045, 0.34), "metal", amount=0.85, dens=1.3, skip="+x")
    S.box((-0.020, 0.42, -0.36), (0.008, 0.36, 0.42), "metal", rot=(3, 0, 0), paint=STEEL, amount=0.65, dens=1.1, skip="+x",
          decal=lambda c, rgb: mix(rgb, "TAR", sum(c.disc(u, v, 0.008) for u in (0.03, c.w - 0.03) for v in (0.03, c.h / 2, c.h - 0.03))))
    S.box((-0.045, 0.92, -0.60), (0.03, 0.16, 0.03), "metal", amount=0.5, dens=1.2)
    S.frame((x0 - 0.028, 0.98, d0 + 0.13), (0, 0, 0))
    padlock(S, 0, 0, 0, 1.5, paint=("ALUMINIUM", "LEAD_GREY"))
    S.frame()
    # corners, the sill it stands on, a step
    for x in (x0, x1):
        for z in (z0, z1):
            beam(S, (x, B - 0.05, z), (x, top(x) + 0.01, z), (0.07, 0.07), tone="grey", dens=0.7, damp=1.2)
    for z in (z0 + 0.05, z1 - 0.05):
        S.box((0, 0.09, z), (W + 0.1, 0.19, 0.14), "wood", tone="dark", dens=0.6)
    S.box((x0 + 0.03, 0.09, 0), (0.12, 0.17, D - 0.2), "wood", tone="dark", dens=0.6)
    S.box((x0 - 0.30, 0.07, 0.32), (0.36, 0.14, 0.72), "concrete", rot=(2, 5, -2), j=0.015, dens=0.8, skip="-y")
    # tin nailed on the gate side, over a hole
    S.frame((-0.42, 0.34, z1 + 0.014), (0, 0, 2.5))
    S.grid([[(0.85 * k / 8, 0.72 * (1 - a / 2) + 0.012 * np.sin(k * 1.7), 0.012 * (-1) ** k + 0.03 * (k > 6) * (a > 1)) for k in range(9)] for a in range(3)], "metal", paint=("LEAD_GREY", "SILICATE_DARK"), amount=0.62, dens=0.9,
           decal=lambda c, rgb: mix(rust_run(c, rgb, 0.1, 0.05, 0.4, 0.03), "COAL", sum(c.disc(u * c.w, 0.05, 0.010) for u in (0.06, 0.4, 0.93))))
    # the board: hand-painted, invented price
    S.frame((0.05, 1.62, z1 + 0.02), (0, 0, -1.8))

    def board(c, rgb):
        ink = np.maximum(c.text("СТОЯНКА", 0.06, 0.05, 0.088, 0.017, 5), c.text("СУТКИ 500 Р", 0.09, 0.24, 0.057, 0.011, 8))
        rgb = mix(rgb, "BRICK_SOOT", ink * (0.4 * c.n(0.12, 351, 3) + 0.35 * c.fine < 0.55) * 0.95)
        for u in (0.03, c.w - 0.03):
            rgb = mix(rust_run(c, rgb, u, 0.03, 0.22, 0.014), "TAR", c.disc(u, 0.03, 0.008))
        return rgb
    S.box((0, 0, 0), (0.92, 0.38, 0.016), "metal", j=0.006, paint=("PLASTER", "WHITEWASH_DARK"), amount=0.34, dens=1.5, skip="-z", decal=board, damp=0)
    S.frame()
    # roof of old tin on battens, bricks to hold it, the stove pipe
    g = [[(x0 - 0.30 + (W + 0.50) * k / 4, top(x0 - 0.30 + (W + 0.50) * k / 4) + 0.045 + 0.02 * np.sin(k * 2.1 + a) - 0.05 * (a == 0) * (k == 0), z0 - 0.20 + (D + 0.40) * a / 4) for k in range(5)] for a in range(5)]
    S.grid(g, "metal", amount=0.75, paint=STEEL, dens=0.5)
    S.grid([[A(*p) - A(0, 0.03, 0) for p in row[::-1]] for row in g], "metal", amount=0.9, dens=0.3)
    ring = [A(*g[a][0]) for a in range(5)]
    S.grid([ring, [p - A(0, 0.075, 0) for p in ring]], "metal", amount=0.75, paint=STEEL, dens=0.9)
    ring = [A(*g[4][k]) for k in range(5)]
    S.grid([ring, [p - A(0, 0.07, 0) for p in ring]], "metal", amount=0.75, paint=STEEL, dens=0.9)
    px, pz = 0.55, -0.45
    S.tube([(px, 1.95, pz), (px + 0.01, 2.55, pz), (px + 0.05, 2.95, pz + 0.02)], 0.055, 8, "metal", amount=0.9, tone=-0.12, dens=0.9, bump=0.004)
    S.tube([(px + 0.05, 2.99, pz + 0.02), (px + 0.06, 3.09, pz + 0.02)], [0.12, 0.01], 8, "metal", amount=0.9, dens=0.8)
    for a in (0, 2.1, 4.2):
        beam(S, (px + 0.05 + 0.05 * np.cos(a), 2.93, pz + 0.02 + 0.05 * np.sin(a)), (px + 0.05 + 0.09 * np.cos(a), 3.0, pz + 0.02 + 0.09 * np.sin(a)), (0.005, 0.014), "metal", dens=0.6)
    for x, z in ((-0.5, -0.6), (0.3, 0.6), (0.62, 0.3)):
        S.box((x, top(x) + 0.095, z), (0.25, 0.065, 0.12), "brick", rot=(0, r.uniform(0, 90), 5), j=0.004, dens=0.8)
    # the tin plate over the bulb: its arm comes out of the wall above the door
    bx, by, bz = cfg["bulb"]["at"]
    S.tube([(x0, by + 0.16, bz), (bx + 0.05, by + 0.20, bz), (bx, by + 0.10, bz)], 0.012, 5, "metal", amount=0.8, dens=0.8, caps=False)
    S.tube([(bx, by + 0.10, bz), (bx, by + 0.06, bz), (bx, by - 0.005, bz)], [0.03, 0.05, 0.15], 9, "metal", paint=("PAINT_GREEN_FADED", "OIL_GREEN_DARK"), amount=0.55, dens=1.3)


# ================================================================ fence

def wire(own, hole=None):
    def f(c, rgb):
        rgb = mix(rgb, "RUST", ss(0.48, 0.78, c.n(0.4, 111 + own, 3)) * 0.6)
        rgb, m = netting(c, rgb, None, 0.105, 0.0130)
        if hole:
            m = m * (np.hypot((c.u - hole[0]) * 0.9, c.v - (c.h - hole[1])) + 0.16 * (c.n(0.07, 112, 2) - 0.5) > hole[2])
        return rgb, m * ~((c.v > c.h - 0.10) & (c.n(0.10, 113 + own, 2) > 0.60))
    return f


def span(S, name, high, sag, belly, own, hole=None):
    """A concrete post at x = 0 with an arm for two barbed wires, and 2.5 m of chain-link to the next post. Any follows any."""
    r = S.rng
    S.piece(name)
    tip = A(r.normal(0, 0.05), high, r.normal(0, 0.06))
    beam(S, tip * -0.06, tip * 1.02, (0.10, 0.12), "concrete", j=0.012, decal=broken_concrete, skip="-y", dens=0.75)
    beam(S, tip * 0.97, tip + A(0.0, 0.32, 0.20), (0.03, 0.03), "metal", amount=0.85, dens=0.8)
    g = []
    for i in range(6):
        y, row = i / 5, []
        for k in range(8):
            t = k / 7
            slack = np.sin(np.pi * t) ** 0.8
            p = A(t * 2.5, (high - 0.08) * (1 - y) + 0.012, 0)
            p[1] -= sag * slack * (1 - y) ** 1.6 * (1 + 0.35 * np.sin(5 * t + own * 2))
            p[2] += belly * slack * np.sin(np.pi * min(y * 1.15, 1)) + r.normal(0, 0.008) * slack
            if y > 0.99:
                p += A(0, 0.05 * max(0, np.sin(4.4 * t + 1.9 * own)), 0.07 * np.sin(7 * t + own)) * slack
            if hole:
                p[2] -= 0.13 * ss(0.8, 0.3, np.hypot(p[0] - hole[0], p[1] - hole[1]))
            row.append(p)
        g.append(row)
    S.grid(g, "metal", paint=("LEAD_GREY", "CINDER"), amount=0.42 + 0.06 * own, decal=wire(own * 7, hole), layer="cut", dens=1.05, dust=0, dirt=0.5, damp=0.6)
    for a, b in ((0.16, 0.10), (0.31, 0.19)):                      # barbed wire: a rusty line, its barbs are a flicker of pixels
        drop = r.uniform(0.05, 0.16)
        S.grid([[(2.5 * k / 5, high + a - drop * np.sin(np.pi * k / 5) + q, b) for k in range(6)] for q in (0.022, -0.022)], "metal", layer="cut", amount=0.9, dens=1.2, dust=0, dirt=0,
               decal=lambda c, rgb: (rgb, ((np.abs(c.v - c.h / 2) < 0.006) | ((np.abs((c.u + c.v) % 0.13 - 0.05) < 0.007))).astype(float)))


def fence(S, cfg):
    h = cfg["fence"]["h"]
    for i, (sag, belly, hole) in enumerate(((0.08, 0.07, None), (0.24, -0.10, None), (0.42, 0.16, None), (0.14, 0.09, (1.4, 0.42, 0.40)))):
        span(S, "span%d" % i, h + 0.04 * np.sin(i * 2), sag, belly, i, hole)
    # two leaves of pipe and wire; piece 0, 0 = the foot of the hinge, they run to +x
    W = (cfg["fence"]["gate"][1] - cfg["fence"]["gate"][0]) / 2 - 0.06
    for name, drop, bent in (("leafa", 0.0, 0.03), ("leafb", 0.17, 0.16)):
        S.piece(name)
        H = 1.80
        o = dict(paint=("PAINT_GREEN_FADED", "OIL_GREEN_DARK"), amount=0.66 + bent, bump=0.002, dens=0.7)
        low = lambda t: 0.19 - drop * t
        S.tube([(0.04, low(0), 0), (0.04, H, 0), (W * 0.55, H - drop * 0.55 - bent * 0.3, 0.02), (W, H - drop, bent), (W, low(1), bent), (W * 0.5, low(0.5) - 0.01, 0), (0.04, low(0), 0)], 0.024, 6, "metal", caps=False, **o)
        S.tube([(0.04, 0.25, 0), (W * 0.5, 0.95 - drop / 2, bent * 0.6), (W, H - 0.1 - drop, bent)], 0.016, 5, "metal", caps=False, **o)
        S.tube([(W * 0.5, low(0.5), bent * 0.2), (W * 0.51, H - drop * 0.5, 0.02)], 0.016, 5, "metal", caps=False, **o)
        g = [[(0.04 + (W - 0.04) * k / 7, H - drop * k / 7 - (H - 0.2) * i / 5, 0.012 + (0.05 + bent) * np.sin(np.pi * k / 7) * np.sin(np.pi * i / 5)) for k in range(8)] for i in range(6)]
        S.grid(g, "metal", paint=("LEAD_GREY", "CINDER"), amount=0.55, decal=wire(30 + int(bent * 100), (1.55, 0.35, 0.30) if bent > 0.1 else None), layer="cut", dens=1.05, dust=0, dirt=0.5, damp=0.6)
    S.piece("posts")                                               # the gate's own posts, in the world
    a, b = cfg["fence"]["gate"]
    z = cfg["fence"]["z1"]
    for x, lean in ((a, -0.05), (b, 0.08)):
        S.tube([(x, -0.1, z), (x + lean * 0.4, 1.2, z + 0.01), (x + lean, 2.18, z - 0.02)], 0.06, 8, "metal", paint=("PAINT_GREEN_FADED", "OIL_GREEN_DARK"), amount=0.72, bump=0.003, dens=0.9)
    S.tube([(b - 0.05, 1.10, z + 0.02), (b - 0.12, 0.80, z + 0.08), (b - 0.03, 0.62, z + 0.10), (b + 0.05, 0.9, z + 0.08), (b + 0.05, 1.1, z + 0.02)], 0.013, 4, "metal", amount=0.8, dens=1.2,
           decal=lambda c, rgb: mix(rgb, "COAL", (np.sin(c.v * 160) > 0.35) * 0.85))


# ================================================================ kerb and litter

def yard(S, cfg):
    r = S.rng
    S.piece("yard")
    b = cfg["bays"]
    x, end = b["x0"] - 0.3, b["x0"] + b["w"] * b["count"] + 1.6
    i = 0
    while x < end:                                                 # kerb stones, one sunk, one knocked over, one gone
        L = 1.0
        if i == 13:
            S.box((x + 0.55, 0.055, b["z0"] + 0.33), (L, 0.24, 0.14), "concrete", rot=(74, 14, 0), j=0.012, dens=0.75)
        elif i != 4:
            S.box((x + L / 2, -0.03 - (0.05 if i == 8 else 0) + r.normal(0, 0.008), b["z0"] - 0.08 + r.normal(0, 0.012)), (L - 0.02, 0.34, 0.15), "concrete", rot=(r.normal(0, 2.5), r.normal(0, 1.0), r.normal(0, 0.9)), j=0.010, dens=0.75, skip="-y",
                  decal=lambda c, rgb: mix(rgb, "WHITEWASH_DARK", ((np.floor(c.P[..., 0] / 0.5) % 2 == 0) & (0.6 * c.n(0.09, 361, 3) + 0.35 * c.fine < 0.44)) * 0.75))
        x, i = x + L, i + 1
    q = cfg["tyres"]                                               # tyres dug in half way for a border, whitewashed once
    for k, tx in enumerate(q["x"]):
        tyre(S, (tx, 0.03 + r.normal(0, 0.03), q["z"] - k * q["step"]), (1, r.normal(0, 0.12), r.normal(0, 0.15)), 0.31, 0.75, white=0.62)
    # by the garages: a wheel off saloon_1, a jerrycan, bricks, a crate; by the booth: a stack of tyres, a bucket
    tyre(S, (2.75, 0.10, -2.55), (0.12, 1, 0.05), 0.29, 0.9)
    for k in range(3):
        tyre(S, (12.75 + 0.04 * k, 0.10 + 0.19 * k, 8.55 - 0.03 * k), (0.03, 1, -0.02 * k), 0.31, 0.75)
    S.frame((-9.35, 0, 3.35), (0, 24, 0))
    S.box((0, 0.21, 0), (0.17, 0.42, 0.33), "metal", j=0.006, paint=("GUARD_GREEN", "OIL_GREEN_DARK"), amount=0.5, dens=1.3, skip="-y",
          decal=lambda c, rgb: mix(rgb, "COAL", ss(0.008, 0.003, np.minimum(np.abs(c.u - c.v * c.w / c.h), np.abs(c.w - c.u - c.v * c.w / c.h))) * 0.5) if c.face in "+x-x" else rgb)
    S.tube([(0, 0.42, -0.10), (0, 0.47, -0.08), (0, 0.47, 0.06), (0, 0.42, 0.08)], 0.010, 4, "metal", amount=0.7)
    S.frame()
    for k in range(9):
        S.box((-9.2 + r.normal(0, 0.28), 0.03 + 0.06 * (k > 6), 0.42 + r.normal(0, 0.20)), (0.25, 0.065, 0.12), "brick", rot=(r.normal(0, 4), r.uniform(0, 180), r.normal(0, 4)), j=0.005, dens=0.8, skip="-y")
    S.lathe((9.0, 0, 6.35), [(0.10, 0), (0.135, 0.26), (0.14, 0.27)], 9, "metal", paint=("ALUMINIUM", "LEAD_GREY"), amount=0.6, dens=0.9,
            capmat=("stuff", dict(names="COAL CAB_GLASS")))
    S.frame((-8.7, 0.02, 6.9), (0, 33, 0))                         # a door panel somebody gave up on, lying in the corner by the fence
    S.grid([[(1.0 * k / 5, 0.05 + 0.05 * np.sin(k * 1.1 + a), 0.8 * a / 3) for k in range(6)] for a in range(4)], "metal", paint=("OXIDE_RED", "BRICK_SOOT"), amount=0.6, dens=0.7)
    S.frame()


SETS = dict(garages=garages, booth=booth, fence=fence, yard=yard)
