"""The old concrete bus stop by the station (#1152), set "bus_stop" of bake_depot_props.py: slab, three precast walls, a flat roof with
a broken corner, plank bench, timetable, name board, leaning post, dented bin. One piece, so its parts darken each other.

Only look: the colliders are the boxes of data/depot6/bus_stop.json, and this follows them to a few centimetres. Origin = the slab's
back corner on the left as you look from the road: x to the right (map -x), y up from the ground, z towards the road (map -z).
"""
import numpy as np
import cellar_props_kit as kit
import depot_bus_stop_paint as paint
from cellar_props_shapes import beam

A = kit.A
kit.MATS.update(stop_out=paint.outside, stop_in=paint.inside, stop_mosaic=paint.mosaic, stop_floor=paint.floor, stop_slab_edge=paint.slab_edge, stop_felt=paint.felt,
                stop_roof_edge=paint.roof_edge, stop_ceiling=paint.ceiling, stop_lump=paint.lump, stop_wall_edge=paint.wall_edge, stop_name=paint.nameplate, stop_flag=paint.flag,
                stop_post=paint.post, stop_bin=paint.bin_skin, stop_rubbish=paint.rubbish, stop_board=paint.board)

# ---------------- the colliders' faces, in this piece's own metres
SLAB = (0.0, 5.4, 0.0, 2.6, 0.10)
X0, X1, IN0, IN1 = 0.80, 5.00, 0.95, 4.85                          # walls: outer faces, inner faces
BACK0, BACK1, FRONT = 0.20, 0.35, 1.90
LOW, HIGH = 0.10, 2.35
ROOF = (0.55, 5.25, 0.05, 2.35, 2.35, 2.52)


def deck(S, xs, zs, top, low, corners, mats, dens, jitter=0.012, **o):
    """A flat slab with a wandering edge. xs, zs = its grid; top, low = height at (x, z); corners = {(row, column): (dx, dz)} broken off.
    mats = top, sides, underside (None = nobody sees it)."""
    g = np.array([[A(x, 0, z) for x in xs] for z in zs])
    R, K = len(zs), len(xs)
    for r in range(R):
        for k in range(K):
            if r in (0, R - 1):                                    # only inwards, so nothing sticks out of the collider
                g[r, k, 2] += (1 if r == 0 else -1) * S.rng.uniform(0, jitter)
            if k in (0, K - 1):
                g[r, k, 0] += (1 if k == 0 else -1) * S.rng.uniform(0, jitter)
    for (r, k), (dx, dz) in corners.items():
        g[r, k] += A(dx, 0, dz)
    up, dn = g.copy(), g.copy()
    for r in range(R):
        for k in range(K):
            up[r, k, 1], dn[r, k, 1] = top(g[r, k, 0], g[r, k, 2]), low(g[r, k, 0], g[r, k, 2])
    S.grid(up, mats[0], dens=dens[0], **o)
    if mats[2]:
        S.grid(dn[::-1], mats[2], dens=dens[2], **o)
    for line in (np.s_[-1, :], np.s_[0, ::-1], np.s_[::-1, -1], np.s_[:, 0]):       # front, back, right, left, each as its viewer sees it
        S.grid([up[line], dn[line]], mats[1], dens=dens[1], **o)


def shell(S):
    x0, x1, z0, z1, y = SLAB
    deck(S, [x0, 0.35, 1.8, 3.6, 5.05, x1], [z0, 0.3, 1.3, 2.3, z1], lambda x, z: y - 0.012 * (x < 0.1 and z > 2.4), lambda x, z: 0.0,
         {(4, 0): (0.10, -0.06), (4, 5): (-0.05, -0.12), (0, 5): (-0.06, 0.03)}, ("stop_floor", "stop_slab_edge", None), (1.35, 0.9, 1), damp=0.0, dust=0.3)
    S.solids.append((A(2.7, 0.05, 1.3), np.eye(3), A(2.7, 0.05, 1.3), S.name))
    for x, w in ((X0 + 0.075, 0.075), (X1 - 0.075, 0.075)):
        S.solids.append((A(x, 1.22, 1.05), np.eye(3), A(w, 1.13, 0.85), S.name))
    S.solids.append((A(2.9, 1.22, 0.275), np.eye(3), A(2.1, 1.13, 0.075), S.name))
    S.solids.append((A(2.9, 2.435, 1.2), np.eye(3), A(2.35, 0.085, 1.15), S.name))
    q = dict(damp=0.7, dust=0)
    S.quad((IN0, HIGH, BACK1), (IN1, HIGH, BACK1), (IN1, LOW, BACK1), (IN0, LOW, BACK1), "stop_mosaic", hard="", dens=125 / kit.PPM, **q)
    S.quad((X1, HIGH, BACK0), (X0, HIGH, BACK0), (X0, LOW, BACK0), (X1, LOW, BACK0), "stop_out", hard="lr", dens=0.95, **q)
    #        x of the outer and the inner face, bites out of the front edge: y, half height, depth
    for out, inn, bites in ((X0, IN0, ((0.40, 0.17, 0.045), (1.45, 0.09, 0.025))), (X1, IN1, ((1.66, 0.22, 0.060), (0.95, 0.08, 0.02)))):
        ys = {LOW, HIGH}
        for h, t, _ in bites:
            ys |= {h - t, h - t * 0.35, h + t * 0.4, h + t}
        ys = sorted(ys, reverse=True)
        edge = [FRONT - max([d * S.rng.uniform(0.8, 1.0) for h, t, d in bites if abs(y - h) < t * 0.9] + [S.rng.uniform(0, 0.006)]) for y in ys]
        left = out < inn
        a, b = [[(out, y, BACK0), (out, y, e)] for y, e in zip(ys, edge)], [[(inn, y, e), (inn, y, BACK1)] for y, e in zip(ys, edge)]
        if not left:                                               # seen from the other side
            a, b = [r[::-1] for r in a], [r[::-1] for r in b]
        S.grid(a, "stop_out", side=True, dens=0.95, **q)
        S.grid(b, "stop_in", left=left, dens=1.45, **q)
        S.grid([[(min(out, inn), y, e), (max(out, inn), y, e)] for y, e in zip(ys, edge)], "stop_wall_edge", bites=[(h, t) for h, t, _ in bites], dens=1.2, **q)
        h, t, d = bites[0]
        for i, s in enumerate((0.35, 0.68)):                       # the bars that show in the bite
            x = out + (inn - out) * s
            S.tube([(x, h - t * 0.95, FRONT - d - 0.004), (x + 0.006, h, FRONT - d + 0.022 + 0.014 * i), (x, h + t * 0.95, FRONT - d - 0.004)], 0.007, 4, "metal", caps=False, solid=False, dens=1.6, damp=0, dust=0)


def roof(S):
    x0, x1, z0, z1, y0, y1 = ROOF
    sag = lambda x, z: 0.022 * np.sin(np.pi * np.clip((x - 0.9) / 4.0, 0, 1)) * np.clip((z - 0.4) / 1.9, 0, 1)
    deck(S, [x0, 0.95, 2.0, 2.9, 3.8, 4.85, x1], [z0, 0.45, 1.2, 1.95, z1], lambda x, z: y1 - sag(x, z), lambda x, z: y0 - sag(x, z) * 0.9,
         {(4, 6): (-0.26, -0.19), (4, 0): (0.05, -0.03), (0, 6): (-0.04, 0.05)}, ("stop_felt", "stop_roof_edge", "stop_ceiling"), (0.62, 1.05, 0.95), jitter=0.018, damp=0, dust=0.2)
    y = (y0 + y1) / 2                                              # bars out of the broken corner, one bent down
    for a, b, c in (((4.95, y, 2.10), (5.13, y + 0.004, 2.24), (5.23, y - 0.07, 2.32)), ((5.02, y + 0.03, 2.02), (5.17, y + 0.03, 2.13), (5.24, y + 0.035, 2.20)), ((4.84, y - 0.02, 2.17), (4.98, y - 0.03, 2.29), (5.03, y - 0.12, 2.35))):
        S.tube([a, b, c], 0.009, 4, "metal", solid=False, dens=1.6, damp=0, dust=0)
    felt = dict(names="COAL TAR FELT_GREY", damp=0, dust=0, dens=1.0, solid=False)
    for x, w, L, t in ((1.15, 0.42, 0.15, 14), (4.25, 0.30, 0.24, 22)):              # tar paper torn loose from the front edge
        lean = L * np.sin(np.radians(t))
        top, mid = y1 - sag(x, z1), z1 + 0.004
        p = [(x, top + 0.004, mid - 0.09), (x + w, top + 0.004, mid - 0.09), (x + w, top - 0.02, mid + 0.012), (x, top - 0.02, mid + 0.012)]
        low = [(x + 0.03, top - L * 0.8, mid + 0.012 + lean * 0.8), (x + w - 0.06, top - L, mid + 0.012 + lean)]
        S.quad(*p, "stuff", **felt)
        S.quad(p[3], p[2], low[1], low[0], "stuff", **felt)
        S.quad(p[2], p[3], low[0], low[1], "stuff", **felt)


def bench(S):
    for x, w in ((1.92, 0.15), (4.28, 0.16)):
        S.box((x, 0.29, 0.585), (w, 0.40, 0.36), "stop_lump", skip="-y", j=0.012, taper=0.94, dens=1.2, dust=0.3)
    #        z, tilt, ends, height of its middle against the feet: every board its own
    boards = ((0.425, 0.5, 1.60, 4.60, -0.016), (0.535, -0.8, 1.63, 4.58, -0.010), (0.645, 1.2, 1.60, 3.36, -0.022), (0.755, -0.6, 1.62, 4.60, -0.013))
    for i, (z, t, a, b, sag) in enumerate(boards):
        k = dict(tone="brown", paint=("PAINT_GREEN_FADED", "GAS_BOTTLE_GREEN"), peel=0.62, decal=paint.sat_on, dens=1.7, damp=0, dust=0.4, solid=i in (0, 3))
        y, m = 0.515, (1.92 + 4.28) / 2
        if b > 4:
            for p, q, skip in ((A(a, y, z), A(m, y + sag, z), "+x"), (A(m, y + sag, z), A(b, y + 0.004 * i, z), "-x")):
                S.box((p + q) / 2, (np.linalg.norm(q - p) + 0.001, 0.042, 0.098), "wood", rot=(t, 0, np.degrees(np.arctan2(q[1] - p[1], q[0] - p[0]))), skip=skip, **k)
        else:                                                      # snapped: what is left of it hangs past the middle, splintered
            S.box(((a + b) / 2, y - 0.004, z), (b - a, 0.042, 0.098), "wood", rot=(t, 0, -0.5), **k)
            for dz, L in ((-0.03, 0.16), (0.012, 0.09), (0.036, 0.20)):
                S.box((b + L / 2 - 0.01, y - 0.016, z + dz), (L, 0.016, 0.022), "wood", rot=(0, 3 * np.sign(dz), -2), tone="fresh", taper=None, dens=1.7, damp=0, solid=False, skip="-x")
            S.box((4.40, y, z), (0.40, 0.042, 0.098), "wood", rot=(t, 1.5, 0), **k)


def furniture(S):
    S.frame((IN1 - 0.016, 1.52, 0.98), (0, -90, 1.6))              # the timetable, on the right-hand wall
    S.box((0, 0, 0), (0.60, 0.74, 0.026), "stop_board", skip="-z", dens=2.9, damp=0, dust=0)
    S.frame((2.75, 2.435, 2.365), (3, 0, -1.3))                    # the name over the front edge, one end lower
    S.box((0, 0, 0), (1.62, 0.29, 0.014), "stop_name", dens=1.75, damp=0, dust=0, solid=False)
    S.frame()
    # the post: 3 degrees off, away from the shelter and a little towards the road
    foot, d = A(0.25, 0.09, 2.20), kit.unit(A(-0.045, 1, 0.028))
    at = lambda h: foot + d * (h - 0.09)
    S.tube([at(0.09), at(1.4), at(2.70)], 0.032, 7, "stop_post", dens=1.3, damp=0.5, dust=0)
    S.tube([A(0.25, 0.09, 2.2), A(0.25, 0.135, 2.2), A(0.248, 0.150, 2.2)], [0.125, 0.105, 0.045], 8, "stop_lump", solid=False, dens=1.1)
    turned = kit.turn(0, 24, 0)
    B = np.array([kit.unit(np.cross(d, turned[:, 2])), d, kit.unit(np.cross(np.cross(d, turned[:, 2]), d))]).T
    c, w, h = at(2.37) + B @ A(0.0, 0, 0.037), 0.42, 0.52
    p = [[c + B @ A(w * (k / 3 - 0.5), h * (0.5 - r / 3), 0.05 * max(0, k - 2 + 0.0) * max(0, r - 2) - 0.02 * (k == 0) * (r == 0)) for k in range(4)] for r in range(4)]    # one corner bent
    p = np.array(p)
    S.grid(p, "stop_flag", dens=3.0, damp=0, dust=0)
    S.grid(p[:, ::-1] - B[:, 2] * 0.003, "stop_flag", back=True, dens=1.2, damp=0, dust=0)
    # the bin: a tin urn on a leaning foot, kicked in at the front
    base, up = A(0.35, 0.10, 0.60), kit.unit(A(0.045, 1, 0.03))
    path = [base + up * t for t in (0.0, 0.10, 0.14, 0.36, 0.56, 0.68, 0.70)]
    first = len(S.charts)
    S.tube(path, [0.135, 0.125, 0.150, 0.165, 0.172, 0.178, 0.186], 12, "stop_bin", caps=False, bump=0.005, dens=1.6, damp=0.5, dust=0)
    ch = S.charts[first]
    hit = A(0.42, 0.44, 0.78)                                      # where the boot landed
    far = np.linalg.norm(ch.pts - hit, axis=-1)
    ch.pts -= ch.nrm * (0.055 * kit.ss(0.20, 0.02, far))[..., None]
    rim = ch.pts[-1]
    mid = base + up * 0.52
    inner = mid + (rim - path[-1]) * 0.86
    S.grid([rim[::-1], (rim + (path[-1] - rim) * 0.07 - up * 0.004)[::-1], inner[::-1]][::-1], "stop_bin", inner=True, dens=1.2, damp=0, dust=0)
    S.grid([[mid + (p - mid) * s for p in inner] for s in (0.02, 1.0)], "stop_rubbish", dens=2.6, damp=0, dust=0)


def bus_stop(S):
    S.piece("bus_stop")
    shell(S)
    roof(S)
    bench(S)
    furniture(S)
