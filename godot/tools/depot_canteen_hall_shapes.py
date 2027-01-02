"""What stands and hangs in the dining hall of the works canteen (#1280), set "canteen_hall" of bake_depot_props.py. Placed by
scripts/depot6/depot6_canteen_rooms.gd from data/depot6/canteen_rooms.json.

A piece looks along +z and backs on to z 0 (the face of the wall); y 0 = floor top; x runs to the RIGHT of whoever looks at it. Panelling
starts at x 0; curtains and radiators have x 0 under the middle of their window; table, chairs and palm have their origin in the middle.
Another stretch of wall = one more row in PANELS. Methods come from the station bar (bar_panelling.py, bar_window_shapes.py); its own
pieces do not fit here: that panelling is a jumble by design, the curtain hangs on a sagging wire, the radiator has 48 ribs and a towel.
"""
import numpy as np
import cellar_props_kit as kit
import depot_canteen_hall_paint as own
from cellar_props_kit import A

kit.MATS.update(hall_board=own.board, hall_rail=own.rail, hall_net=own.net, hall_iron=own.iron, hall_laminate=own.laminate, hall_ply=own.ply,
                hall_steel=own.steel, hall_pot=own.pot, hall_frond=own.frond, hall_trunk=own.trunk, hall_glass=own.glass)
CLEAN = dict(dust=0, damp=0, dirt=0.25)
STEEL = dict(dust=0, damp=0, dirt=0.3, solid=False)

# ================================================================ panelling: every board the same, one rail over them

H, B, OUT, WALL = 1.50, 0.125, 0.030, 0.013                        # height, one board, how far it stands off; the bare wall where one is gone
SILL = 0.575                                                       # under a window: up to the lip of its sill
#         length, windows [x0, x1], the board that is gone, boards that let go at the foot or swelled in the middle {number: metres}
PANELS = {"panel_west": (6.0, [(0.305, 2.795), (3.155, 5.645)], None, {9: 0.004, 23: 0.004}),
          "panel_south": (3.1, [], 11, {17: 0.004})}


def wall_behind(S):
    """For the paint only: the wall a piece hangs on keeps its back in the dark."""
    S.solids.append((A(0, 1.6, -0.10), np.eye(3), A(7, 2, 0.10), S.name))


def panelling(name, spec=None, ends=(0, 0), aside=0):
    """spec: a row like those in PANELS; a window may give its own height of the boards under it: (x0, x1, top). ends: 1 = the panelling
    stops in the open there, beside a door. aside: its own number, so no two stretches of wall wear the same stains."""
    long, windows, gone, loose = spec or PANELS[name]
    lows = [w[2] if len(w) > 2 else SILL for w in windows]
    windows = [w[:2] for w in windows]

    def f(S):
        S.piece(name)
        wall_behind(S)
        r = np.random.default_rng(1280 + len(name) + aside)
        lean = r.normal(0, 0.018, int(long / B) + 2)
        edges = [0.0] + [e for w in windows for e in w] + [long]
        for i, (x0, x1) in enumerate(zip(edges, edges[1:])):
            low = i % 2 == 1
            sill, at0, at1 = lows[i // 2] if low else H, x0 > 0 or ends[0], x1 < long or ends[1]
            field(S, name, x0, x1, sill, gone, loose, lean, windows, aside)
            if low:                                                # a thin lath closes the boards under the sill
                S.box(((x0 + x1) / 2, sill - 0.014, OUT + 0.007), (x1 - x0, 0.028, 0.014), "hall_rail", aside=aside, skip="-z-x+x", dens=1.5, solid=False, **CLEAN)
            else:
                cap(S, x0, x1, bool(at0), bool(at1), aside)
                feet = (lows[i // 2 - 1] if x0 > 0 else 0.02, lows[i // 2] if x1 < long else 0.02)
                for x, y in ([(x0 + 0.02, feet[0])] if at0 else []) + ([(x1 - 0.02, feet[1])] if at1 else []):       # the boards' edge beside a window or a door
                    S.box((x, (H + y) / 2 - 0.02, (OUT + 0.012) / 2), (0.040, H - y + 0.02, OUT + 0.012), "hall_rail", skip="-z+y", dens=1.5, solid=False, **CLEAN)
        skirt = [0.0, long] if gone is None else [0.0, (gone + 0.1) * B, long]
        for k, (a, b) in enumerate(zip(skirt, skirt[1:])):         # the skirting board is nailed over the boards' feet
            S.box(((a + b) / 2, 0.036, 0.024), (b - a - 0.004 * k, 0.072, 0.048), "hall_rail", rot=(0, 0, 0.12 * k), skip="-z-y" + ("-x" if k == 0 and not ends[0] else "") + ("" if b < long or ends[1] else "+x"), dens=1.4, solid=False, foot=True, aside=aside, **CLEAN)
    return f


def field(S, name, x0, x1, top, gone, loose, lean, windows, aside=0):
    """Boards of one stretch: flat, with hard steps of light from board to board."""
    rows = [top, 0.95, 0.45, 0.0] if top > 1 else [top, 0.28, 0.0]
    cols, tilt = [], []
    for j in range(int(x0 / B + 1e-6), int(np.ceil(x1 / B - 1e-6))):
        off = loose.get(j, 0.0)
        for x in (max(x0, j * B), min(x1, (j + 1) * B)):
            bend = [off * (np.sin(np.pi * y / H) if j % 2 else (1 - y / H) ** 2) for y in rows]
            cols.append([(x, y, WALL if j == gone else OUT + d) for y, d in zip(rows, bend)])
            tilt.append(lean[j] * (2.2 if off else 1.0))
    S.grid(np.array(cols).transpose(1, 0, 2), "hall_board", dens=1.6, width=B, gone=-1 if gone is None else gone, top=top, h=H, windows=windows, side=len(name) + aside, aside=aside, **CLEAN)
    nn = A(0, 0, 1) + A(1, 0, 0) * np.array(tilt)[:, None]
    S.charts[-1].nrm = np.broadcast_to(nn / np.linalg.norm(nn, axis=1)[:, None], S.charts[-1].pts.shape).copy()
    for a, b in zip(cols[1::2], cols[2::2]):                       # where a board stands off its neighbour: the edge one sees, and no slit behind it
        for p, q, p1, q1 in zip(a, b, a[1:], b[1:]):
            if max(abs(p[2] - q[2]), abs(p1[2] - q1[2])) > 0.004:
                S.quad(p, q, q1, p1, "stuff", names="COAL MUD WOOD_DARK", dens=1.0, hard="", **CLEAN)


def cap(S, x0, x1, open0, open1, aside=0):
    """The rail: one moulded length over all the boards; it ends with a cut face beside a window."""
    xs = np.linspace(x0, x1, max(2, int((x1 - x0) / 0.8) + 1))
    prof = [(H + 0.018, 0.0), (H + 0.016, 0.052), (H + 0.004, 0.060), (H - 0.014, 0.050), (H - 0.020, 0.036), (H - 0.040, 0.034), (H - 0.042, OUT)]
    sag = lambda x: -0.004 * np.sin(x * 2.1)
    S.grid([[(x, y + sag(x), z) for x in xs] for y, z in prof], "hall_rail", dens=2.0, cap=True, aside=aside, **CLEAN)
    for x, s in ((x0, -1),) * open0 + ((x1, 1),) * open1:
        q = [(x, H + 0.017, 0.0), (x, H + 0.012, 0.056), (x, H - 0.040, 0.034), (x, H - 0.042, 0.0)]
        S.quad(*(q if s < 0 else [q[1], q[0], q[3], q[2]]), "hall_rail", dens=1.5, **CLEAN)


# ================================================================ curtains: net on a rod that is screwed to the wall on both sides of the window

ROD, ROD_Z, HOLD = 3.12, 0.085, 1.315                              # its height and distance from the wall; the brackets stand beside the window's hole (1.245)
#                     name: sheets (from, to, folds, rings torn off, hem)
CURTAINS = {"curtain_a": [(-1.335, -0.86, 7, (), 0.72), (0.80, 1.335, 7, (2,), 0.75)],
            "curtain_b": [(-1.335, -0.72, 8, (4, 5, 6, 7, 8, 9), 0.70), (0.90, 1.335, 6, (), 0.73)]}


def curtain(name, sheets=None, k=None):
    def f(S):
        S.piece(name)
        wall_behind(S)
        n = list(CURTAINS).index(name) if k is None else k
        S.tube([(-1.375, ROD, ROD_Z), (-0.2, ROD - 0.005, ROD_Z), (0.5, ROD - 0.006, ROD_Z), (1.375, ROD, ROD_Z)], 0.0115, 6, "hall_steel", tone="brass", dens=1.2, **STEEL)
        for s in (-1, 1):
            S.lathe((s * 1.362, ROD, ROD_Z), [(0.010, 0.0), (0.021, 0.006), (0.021, 0.018), (0.012, 0.024)], 7, "hall_steel", axis=(s, 0, 0), tone="brass", dens=1.5, **STEEL)
            S.box((s * HOLD, ROD + 0.005, 0.004), (0.036, 0.100, 0.008), "hall_steel", skip="-z", dens=2.0, screws=[(s * HOLD, ROD + 0.040), (s * HOLD, ROD - 0.032)], **STEEL)
            S.box((s * HOLD, ROD - 0.013, ROD_Z / 2), (0.016, 0.010, ROD_Z + 0.02), "hall_steel", skip="-z", dens=1.5, **STEEL)
        for i, q in enumerate(sheets or CURTAINS[name]):
            sheet(S, n * 2 + i, *q)
    return f


def sheet(S, k, a, b, folds, lost, hem):
    r = np.random.default_rng(880 + k)
    rings = [x for i, x in enumerate(np.linspace(a, b, 10)) if i not in lost]
    for x in rings:
        S.tube([(x, ROD + 0.014, ROD_Z), (x + 0.004, ROD - 0.032, ROD_Z)], 0.0165, 3, "hall_steel", tone="brass", dens=0.8, caps=False, **STEEL)
    n = folds * 4 + 1
    t, knots = np.linspace(0, 1, n), np.linspace(0, 1, folds + 1)
    w = np.interp(t, knots, np.concatenate([[0], np.cumsum(r.uniform(0.5, 1.5, folds))]))
    w, deep = w / w[-1], np.interp(t, knots, r.uniform(0.5, 1.0, folds + 1))
    rows = []
    for v in (0.0, 0.04, 0.18, 0.40, 0.62, 0.82, 1.0):
        row = []
        for i in range(n):
            x = a + (b - a) * w[i]
            lo, hi = max([q for q in rings if q <= x + 1e-6], default=None), min([q for q in rings if q >= x - 1e-6], default=None)
            if lo is None or hi is None:                           # past the last ring: the cloth falls down the one that holds it
                far = abs(x - (hi if lo is None else lo))
                drop, x = 0.022 + 0.72 * (far / abs(b - a)) ** 0.8, x - 0.45 * far * (1 if hi is None else -1)
            else:
                g = hi - lo
                drop = 0.022 + ((g * 0.45 if g > 0.08 else 0.006) * np.sin(np.pi * (x - lo) / g) if g > 1e-4 else 0.0)
            top = ROD - drop
            foot = hem + 0.012 * np.sin(t[i] * 17 + k) - 0.16 * max(drop - 0.1, 0) + 0.03 * t[i]
            waist = 1 - 0.20 * np.exp(-((v - 0.60) / 0.22) ** 2)   # drawn aside by hand to the window's edge
            side = a if a < 0 else b
            amp = 0.030 * deep[i] * min(1, 0.35 + 2 * v)
            row.append((side + (x - side) * waist, top + (foot - top) * v, ROD_Z + amp * np.sin(2 * np.pi * folds * t[i] + 0.6 * np.sin(v * 3 + k))))
        rows.append(row)
    S.grid(rows, "hall_net", layer="cut", dens=2.5, sheet=k, torn=bool(len(lost) > 3), z0=ROD_Z, decal=own.net_holes, dirt=0, dust=0, damp=0)


# ================================================================ a cast-iron radiator of 20 ribs, its two pipes go down through the floor

def radiator(S):
    S.piece("radiator")
    wall_behind(S)
    n, step, y0, y1, z, d = 20, 0.074, 0.070, 0.530, 0.115, 0.060
    for i in range(n):
        x = (i - (n - 1) / 2) * step
        prof = ((0.0, 0.62), (0.030, 1.0), (y1 - y0 - 0.032, 1.0), (y1 - y0, 0.60))
        S.tube([(x + S.rng.normal(0, 0.001), y0 + v + S.rng.normal(0, 0.001), z) for v, _ in prof], [d * q for _, q in prof], 6, "hall_iron", squash=A(0.56, 1, 1), x0=x, half=0.034, cy=(y0, y1), cz=(z - d, z + d), own=i,
               dens=1.25, caps=True, solid=False, dirt=0.3, dust=0, damp=0.2)
        ch = S.charts[-3]                                          # a squeezed tube: its normals lean the other way
        nn = ch.nrm / A(0.56 ** 2, 1, 1)
        ch.nrm = nn / np.linalg.norm(nn, axis=2)[..., None]
    end, pipe = n / 2 * step, dict(solid=False, dirt=0.35, dust=0, damp=0.3, dens=1.0, x0=0, cy=(y0, y1), cz=(z - d, z + d))
    for y in (y0 + 0.055, y1 - 0.055):
        S.tube([(-end, y, z), (end + 0.02, y, z)], 0.019, 5, "hall_iron", own=90, **dict(pipe, dens=0.4))
        S.lathe((-end + 0.004, y, z), [(0.027, 0), (0.027, 0.014), (0.012, 0.026)], 7, "hall_iron", axis=(-1, 0, 0), own=91, **pipe)
    for y, x in ((y1 - 0.055, end + 0.120), (y0 + 0.055, end + 0.060)):
        S.tube([(end + 0.01, y, z), (x - 0.02, y, z), (x, y - 0.02, z), (x + 0.004, -0.01, z)], 0.0125, 6, "hall_iron", caps=False, own=92, **pipe)
        S.lathe((x + 0.004, 0, z), [(0.030, 0), (0.027, 0.008), (0.014, 0.010)], 7, "hall_iron", own=93, **pipe)
    vx = end + 0.055                                               # a tap with its little wheel
    S.tube([(vx - 0.022, y1 - 0.055, z), (vx + 0.022, y1 - 0.055, z)], 0.021, 6, "hall_steel", tone="brass", dens=1.5, **STEEL)
    S.lathe((vx, y1 - 0.050, z), [(0.007, 0.0), (0.007, 0.034), (0.026, 0.036), (0.026, 0.046)], 8, "hall_steel", tone="red", dens=1.5, **STEEL)
    for x in (-0.48, 0.50):                                        # the feet it stands on
        S.box((x, 0.038, z), (0.030, 0.090, 0.085), "hall_iron", skip="-y+y", own=94, **pipe)


# ================================================================ a table for four, 1.2 x 0.8

def outline(hx, hz, cut):
    return [(-hx + cut, -hz), (-hx, -hz + cut), (-hx, hz - cut), (-hx + cut, hz), (hx - cut, hz), (hx, hz - cut), (hx, -hz + cut), (hx - cut, -hz)]


def table(name):
    def f(S):
        S.piece(name)
        top, t, hx, hz, cut, k = 0.76, 0.026, 0.60, 0.40, 0.045, 1 if name.endswith("b") else 0
        rows = [(-hz, hx - cut), (-hz + cut, hx), (hz - cut, hx), (hz, hx - cut)]
        S.grid([[(-w, top, z), (w, top, z)] for z, w in rows], "hall_laminate", dens=2.3, own=k, dirt=0.2, dust=0.25, damp=0)
        S.grid([[(w, top - t, z), (-w, top - t, z)] for z, w in rows], "stuff", names="TAR WOOD_DARK WOOD", dens=0.5, **CLEAN)
        ring = outline(hx, hz, cut)
        ring = ring + ring[:1]
        S.grid([[(x, y, z) for x, z in ring] for y in (top, top - t)], "hall_steel", tone="band", dens=1.8, **CLEAN)
        S.solids.append((A(0, top - t / 2, 0), np.eye(3), A(hx, t / 2, hz), S.name))
        lx, lz, y = hx - 0.075, hz - 0.075, top - t - 0.018
        for s in (-1, 1):
            S.box((0, y, s * lz), (2 * lx, 0.036, 0.022), "hall_steel", skip="+y-x+x", dens=1.1, **STEEL)
            S.box((s * lx, y, 0), (0.022, 0.036, 2 * lz), "hall_steel", skip="+y-z+z", dens=1.1, **STEEL)
            for q in (-1, 1):
                bent = 0.012 if (s, q) == (1, 1) else 0.0          # somebody dragged it once by this leg
                S.tube([(s * lx, top - t, q * lz), (s * (lx + 0.014 + bent), 0.34, q * (lz + 0.010)), (s * (lx + 0.030 - bent), 0.030, q * (lz + 0.022))], 0.0155, 6, "hall_steel", caps=False, dens=1.3, **STEEL)
                S.tube([(s * (lx + 0.030 - bent), 0.045, q * (lz + 0.022)), (s * (lx + 0.032 - bent), 0.0, q * (lz + 0.023))], [0.0195, 0.0215], 6, "stuff", names="NEAR_BLACK COAL TAR", caps=False, dens=1.2, **STEEL)
    return f


def table_things(S):
    """What was left on a table: a faceted glass with dried tea, a second one with paper napkins, a tin ashtray; feet of all at y 0 = the table's top."""
    S.piece("table_things")
    S.solids.append((A(0, -0.02, 0), np.eye(3), A(0.5, 0.02, 0.3), S.name))
    for i, (x, z) in enumerate(((-0.16, 0.08), (0.03, -0.05))):
        S.lathe((x, 0, z), [(0.026, 0.0), (0.034, 0.088), (0.035, 0.096), (0.031, 0.097)], 8, "hall_glass", own=i, dens=2.4, **STEEL)
    S.quad((0.005, 0.135, -0.056), (0.066, 0.150, -0.030), (0.052, 0.030, -0.040), (0.012, 0.030, -0.056), "paper", layer="cut", hard="", folds=1, dens=2.0, dirt=0.3, dust=0, damp=0)
    S.quad((-0.006, 0.140, -0.036), (0.048, 0.126, -0.076), (0.046, 0.030, -0.060), (0.014, 0.030, -0.044), "paper", layer="cut", hard="", folds=1, dens=2.0, dirt=0.3, dust=0, damp=0)
    S.lathe((0.29, 0, 0.10), [(0.040, 0.0), (0.058, 0.014), (0.060, 0.020), (0.052, 0.021)], 9, "hall_steel", tone="tin", dens=2.2, decal=own.ash, **dict(STEEL, dirt=0.8))


# ================================================================ a chair: bent plywood on steel tube

def shell(S, g, t, mat, **o):
    """A bent sheet with a thickness. g[row][column], seen from its front."""
    g = np.array(g, float)
    dv, du = np.gradient(g, axis=0), np.gradient(g, axis=1)
    n = np.cross(dv, du)
    b = g - n / np.linalg.norm(n, axis=2)[..., None] * t
    S.grid(g, mat, front=True, **o)
    S.grid(b[:, ::-1], mat, front=False, **dict(o, dens=o["dens"] * 0.6))
    ring = lambda q: np.concatenate([q[0, ::-1], q[1:, 0], q[-1, 1:], q[-2::-1, -1]])
    S.grid([ring(g), ring(b)], mat, front=False, edge=True, **o)


def chair(name, piece=None, k=None):
    k = (1 if name.endswith("b") else 0) if k is None else k

    def f(S):
        S.piece(piece or name)
        o = dict(solid=False, dens=1.5, **CLEAN)
        for s in (-1, 1):
            x = s * 0.185
            S.tube([(x * 1.06, 0.0, 0.200), (x, 0.400, 0.172), (x, 0.432, 0.135), (x, 0.428, -0.165)], 0.0105, 5, "hall_steel", caps=False, foot=True, **o)
            S.tube([(x * 1.06, 0.0, -0.215), (x, 0.428, -0.165), (x, 0.62, -0.185), (x * 0.97, 0.835, -0.228)], 0.0105, 5, "hall_steel", foot=True, **o)
        S.tube([(-0.19, 0.20, 0.186), (0.19, 0.20, 0.186)], 0.008, 4, "hall_steel", caps=False, **o)
        S.tube([(-0.19, 0.22, -0.190), (0.19, 0.22, -0.190)], 0.008, 4, "hall_steel", caps=False, **o)
        p = dict(own=k, dirt=0.3, dust=0.2, damp=0, dens=2.0)
        rows = [(-0.185, 0.449, 0.185), (-0.06, 0.440, 0.205), (0.12, 0.444, 0.205), (0.195, 0.430, 0.170)]
        shell(S, [[(u * w, y - 0.010 * (1 - u * u), z) for u in (-1, -0.45, 0.45, 1)] for z, y, w in rows], 0.011, "hall_ply", **p)
        hang = np.radians((0.8, -7, -1.5, 1.2)[k])                        # of the second kind one screw of the back is lost
        back = []
        for y, dz, w in ((0.850, -0.226, 0.165), (0.825, -0.221, 0.200), (0.690, -0.190, 0.200), (0.655, -0.184, 0.170)):
            row = []
            for u in (-1, -0.45, 0.45, 1):
                x, q = u * w + 0.18, y - 0.76
                row.append((x * np.cos(hang) - q * np.sin(hang) - 0.18, 0.76 + x * np.sin(hang) + q * np.cos(hang) - (0.004 if k == 1 else 0), dz - 0.024 * (1 - u * u) + 0.020))
            back.append(row)
        shell(S, back, 0.010, "hall_ply", rest=True, **p)
        S.solids.append((S.at + S.B @ A(0, 0.44, 0), S.B, A(0.19, 0.005, 0.18), S.name))
    return f


# ================================================================ an artificial palm in a pot

#         direction (degrees, 0 = +z, 90 = +x), how far out, how much it rises first, drop of its tip, width
FRONDS = [(36, 0.74, 0.36, 0.62, 0.30), (128, 0.60, 0.34, 0.60, 0.30), (110, 0.56, 0.38, 0.46, 0.28), (-6, 0.66, 0.30, 0.72, 0.29), (-42, 0.48, 0.38, 0.52, 0.27), (200, 0.42, 0.50, 0.20, 0.26),
          (-95, 0.40, 0.50, 0.22, 0.26), (58, 0.44, 0.56, 0.22, 0.28), (24, 0.64, 0.12, 0.74, 0.27), (172, 0.46, 0.46, 0.40, 0.27), (-58, 0.44, 0.14, 0.72, 0.28), (-20, 0.34, 0.56, 0.12, 0.25),
          (80, 0.92, 0.10, 0.0, 0.26)]
BROKEN = 12                                                        # this one snapped in the middle and hangs straight down


def palm(S, name="palm", fronds=None, lean=(0.085, 0.065), behind=(-0.36, -0.45), tip=0.0):
    """lean: how far the head hangs out. behind: the walls at its back (x, z), no leaf goes through them. tip: degrees the whole tub stands askew."""
    S.piece(name)
    S.frame((0, 0.2 * np.sin(np.radians(abs(tip))), 0), (tip, 0, 0))
    S.lathe((0, 0, 0), [(0.168, 0.0), (0.176, 0.012), (0.228, 0.318), (0.247, 0.322), (0.249, 0.372), (0.233, 0.376), (0.226, 0.377)], 12, "hall_pot", caps=False, dens=1.7, dirt=0.5, dust=0.3, damp=0.6)
    S.tube([(0, 0.350, 0), (0, 0.372, 0)], [0.229, 0.229], 12, "stuff", names="TAR MUD WOOD_DARK DIRT", dens=1.5, dirt=0.3, dust=0.6, damp=0, solid=False, decal=own.litter)
    line = lambda y: (lean[0] * ((y - 0.372) / 0.86) ** 1.5, y, lean[1] * ((y - 0.372) / 0.86) ** 1.3)        # it leans out into the room
    n = 11
    path, r = [], []
    for i in range(n):                                             # every ring opens upwards, as cut leaf stumps do
        k = 1 - 0.22 * i / n
        path += [line(0.372 + own.RING * i), line(0.372 + own.RING * (i + 0.86))]
        r += [0.046 * k, 0.064 * k]
    S.tube(path + [line(0.372 + own.RING * n + 0.03)], r + [0.040], 7, "hall_trunk", dens=1.8, dirt=0.3, dust=0.3, damp=0)
    head = A(*line(0.372 + own.RING * n))
    for i, (deg, out, rise, drop, wide) in enumerate(fronds or FRONDS):
        q = np.radians(deg)
        d, side = A(np.sin(q), 0, np.cos(q)), A(np.cos(q), 0, -np.sin(q))
        rows = []
        for t in (0.0, 0.16, 0.38, 0.60, 0.82, 1.0):
            m = head + A(0, -0.03 + 0.012 * (i % 3), 0) + d * out * t + A(0, 2.1 * rise * t * (1 - 0.52 * t) - drop * t ** 2.4, 0)
            if i == BROKEN and t > 0.4:
                m = head + d * out * (0.40 + 0.06 * (t - 0.4)) + A(0, 0.04 - 0.78 * (t - 0.38), 0)
            w = wide / 2 * (0.25 + 0.75 * min(1, t * 4)) * (1 - 0.25 * t)
            twist = (0.35 if i % 2 else -0.28) * t
            p = [m - side * w + A(0, -w * (0.42 + twist), 0), m, m + side * w + A(0, -w * (0.42 - twist), 0)]
            rows.append([(max(v[0], behind[0]), v[1], max(v[2], behind[1])) for v in p])      # the walls behind it stop the leaves
        S.grid(rows, "hall_frond", layer="cut", dens=2.1, own=i, decal=own.leaflets, dirt=0, dust=0, damp=0)
    S.frame()


def hall(S):
    for name in PANELS:
        panelling(name)(S)
    for name in CURTAINS:
        curtain(name)(S)
    radiator(S)
    table("table_a")(S)
    table_things(S)
    chair("chair_a")(S)
    chair("chair_b")(S)
    palm(S)
