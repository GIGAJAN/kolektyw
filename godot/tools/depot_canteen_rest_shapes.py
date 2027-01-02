"""The rest of the dining hall of the works canteen (#1280), set "canteen_rest" of bake_depot_props.py: the other walls' panelling, more
curtains, palms and chairs, the serving ledge with the menu over it, and the one table that is laid. The accepted corner (set
"canteen_hall", depot_canteen_hall_shapes.py) keeps its own picture, so nothing of it changes. Same axes as there.
"""
import numpy as np
import cellar_props_kit as kit
import depot_canteen_hall_shapes as hall
import depot_canteen_rest_paint as own
from cellar_props_kit import A
from depot_canteen_hall_shapes import CLEAN, H, OUT, STEEL

kit.MATS.update(rest_wood=own.wood, rest_menu=own.menu, rest_cloth=own.cloth, rest_china=own.china, rest_tea=own.tea, rest_alu=own.alu)
kit.LETTERS.setdefault("Ш", [[(.05, 1.4), (.05, 0), (.95, 0), (.95, 1.4)], [(.5, 1.4), (.5, 0)]])
kit.LETTERS.setdefault("Й", kit.LETTERS["И"] + [[(.3, 1.75), (.5, 1.62), (.7, 1.78)]])

# ================================================================ panelling: (length, windows, gone, loose), which ends stand in the open, its own number

LEDGE = 0.845                                                      # the boards under the hatch end at its ledge
WALLS = {"panel_west_b": ((3.045, [(0.50, 2.99)], None, {3: 0.006}), (1, 0), 3),             # from the yard door to the sample's west wall
         "panel_west_c": ((6.085, [(0.295, 2.785), (3.095, 5.585)], None, {24: 0.006}), (0, 1), 4),
         "panel_south_b": ((4.1, [], None, {21: 0.007, 6: 0.006}), (0, 0), 5),
         "panel_east_a": ((0.645, [], None, {}), (0, 1), 6),
         "panel_east_b": ((6.045, [], 31, {12: 0.006, 40: 0.007}), (1, 0), 7),
         "panel_east_c": ((6.14, [], None, {18: 0.006, 37: 0.006}), (0, 0), 8),
         "panel_wc_s": ((2.36, [], None, {8: 0.006}), (0, 0), 9),
         "panel_wc_a": ((0.855, [], None, {}), (0, 1), 10),
         "panel_wc_b": ((0.735, [], None, {}), (1, 0), 11),
         "panel_hatch_a": ((0.285, [], None, {}), (0, 1), 12),
         "panel_hatch_b": ((3.445, [(0.565, 2.725, LEDGE)], None, {24: 0.006}), (1, 0), 13)}


def corner_post(S):
    """Where the panelling goes round the toilet's corner: a lath over both ends. Origin: the corner, the boards lie on its +z and on its +x side."""
    S.piece("corner_post")
    S.box((0.026, H / 2, 0.026), (0.052, H, 0.052), "hall_rail", skip="-y", dens=1.5, aside=14, **CLEAN)
    S.box((0.033, H + 0.002, 0.033), (0.070, 0.034, 0.070), "hall_rail", skip="", dens=2.0, aside=14, solid=False, **CLEAN)
    S.box((0.030, 0.036, 0.030), (0.064, 0.072, 0.064), "hall_rail", skip="-y", dens=1.5, aside=14, solid=False, foot=True, **CLEAN)


#                     sheets (from, to, folds, rings torn off, hem), number of its moth holes
CURTAINS = {"curtain_c": ([(-1.335, -0.94, 6, (), 0.74), (0.74, 1.335, 8, (), 0.71)], 2),
            "curtain_d": ([(-1.335, -0.80, 7, (8, 9), 0.73)], 3)}          # its other sheet was taken


def chair_down(S):
    """A chair on its back. Its feet point along +z (the seat stands up like a wall), origin in the middle of its length."""
    S.frame((0, 0.232, 0.44), (-90, 0, 0))
    hall.chair("chair_a", "chair_down")(S)
    S.frame()


# ================================================================ what stands on the tables

def things_b(S):
    """A tin bowl with a spoon left in it, a salt cellar, a heel of bread gone hard."""
    S.piece("table_things_b")
    S.solids.append((A(0, -0.02, 0), np.eye(3), A(0.5, 0.02, 0.3), S.name))
    S.lathe((-0.20, 0, 0.14), [(0.052, 0.0), (0.085, 0.030), (0.096, 0.052), (0.092, 0.054)], 10, "rest_alu", soup=True, dens=2.3, **STEEL)
    S.tube([(-0.22, 0.022, 0.13), (-0.16, 0.050, 0.19), (-0.10, 0.085, 0.25)], [0.010, 0.005, 0.006], 4, "rest_alu", dens=2.3, **STEEL)
    S.lathe((0.10, 0, -0.06), [(0.024, 0.0), (0.030, 0.012), (0.026, 0.040), (0.016, 0.046)], 7, "hall_glass", own=1, dens=2.6, **STEEL)
    S.box((0.22, 0.022, 0.16), (0.095, 0.044, 0.060), "stuff", rot=(0, 27, 0), j=0.006, names="MUD WOOD_DARK VARNISH WALLPAPER_DARK", skip="-y", dens=2.4, **STEEL)


def things_c(S):
    """A glass on its side in the ring it left, a stack of four bowls nobody carried back."""
    S.piece("table_things_c")
    S.solids.append((A(0, -0.02, 0), np.eye(3), A(0.5, 0.02, 0.3), S.name))
    S.lathe((0.02, 0.034, 0.02), [(0.026, 0.0), (0.034, 0.088), (0.035, 0.096), (0.031, 0.097)], 8, "hall_glass", own=0, axis=(0.9, 0.0, 0.42), dens=2.4, **STEEL)
    for i in range(4):
        S.lathe((-0.30 + 0.006 * (i % 2), i * 0.016, -0.14 + 0.004 * i), [(0.050, 0.0), (0.082, 0.030), (0.092, 0.050)] + ([(0.088, 0.052)] if i == 3 else []), 10, "rest_alu",
                caps=i == 3, soup=i == 3, dens=1.7, **STEEL)


def meal(S):
    """Somebody is expected: a washed and ironed cloth, four full plates, four glasses of tea. y 0 = the table's top."""
    S.piece("meal")
    r = np.random.default_rng(59)
    hx, hz, y = 0.612, 0.412, 0.005
    xs, zs = np.linspace(-hx, hx, 5), np.linspace(-hz, hz, 4)
    S.grid([[(x, y + 0.002 * ((i + k) % 2), z) for i, x in enumerate(xs)] for k, z in enumerate(zs)], "rest_cloth", dens=2.0, top=True, hx=hx, hz=hz, dirt=0, dust=0, damp=0)
    ring = []                                                      # the part that hangs: soft waves, long ears at the corners
    for (x0, z0), (x1, z1), n in (((-hx, hz), (hx, hz), 9), ((hx, hz), (hx, -hz), 7), ((hx, -hz), (-hx, -hz), 9), ((-hx, -hz), (-hx, hz), 7)):
        ring += [(x0 + (x1 - x0) * t, z0 + (z1 - z0) * t, t) for t in np.linspace(0, 1, n + 1)[:-1]]
    ring.append(ring[0])
    rows = []
    for v in (0.0, 0.35, 1.0):
        row = []
        for i, (x, z, t) in enumerate(ring):
            k = i % (len(ring) - 1)
            ear = 1.0 if t == 0 else 0.0
            out = v * (0.010 + 0.016 * np.sin(k * 2.4) + 0.030 * ear)
            d = A(np.sign(x) * (abs(x) >= hx - 1e-6), np.sign(z) * (abs(z) >= hz - 1e-6))
            row.append((x + d[0] * out, y - v * (0.215 + 0.012 * np.sin(k * 1.7) + 0.055 * ear), z + d[1] * out))
        rows.append(row)
    S.grid(rows, "rest_cloth", dens=1.6, top=False, hx=hx, hz=hz, gain=1.22, dirt=0, dust=0, damp=0)
    S.grid([q[::-1] for q in rows], "rest_cloth", dens=0.7, top=False, hx=hx, hz=hz, gain=1.22, dirt=0, dust=0, damp=0)
    S.solids.append((A(0, -0.02, 0), np.eye(3), A(hx, 0.02, hz), S.name))
    new = dict(dirt=0, dust=0, damp=0, solid=False)
    for s, x in ((1, -0.28), (1, 0.29), (-1, -0.27), (-1, 0.28)):
        z = s * 0.245
        S.lathe((x, y, z), [(0.070, 0.0), (0.082, 0.010), (0.116, 0.024), (0.113, 0.027)], 12, "rest_china", cx=x, cz=z, caps=True, dens=2.6, **new)
        bx = x + s * 0.155                                         # each spoon on the right of whoever sits there
        S.box((bx, y + 0.006, z + s * 0.01), (0.011, 0.005, 0.135), "rest_alu", rot=(0, r.normal(0, 2), 0), skip="-y", clean=True, dens=2.4, **new)
        S.lathe((bx, y + 0.002, z - s * 0.072), [(0.014, 0.0), (0.019, 0.006), (0.016, 0.007)], 7, "rest_alu", squash=A(0.85, 1, 1.35), clean=True, dens=2.4, **new)
        gx, gz = x + s * 0.105, z - s * 0.145
        S.lathe((gx, y, gz), [(0.026, 0.0), (0.033, 0.078), (0.034, 0.094), (0.031, 0.095)], 8, "rest_tea", dens=2.4, **new)
    S.lathe((0.0, y, 0.02), [(0.058, 0.0), (0.074, 0.008), (0.098, 0.018), (0.095, 0.021)], 12, "rest_china", cx=0.0, cz=0.02, empty=True, dens=2.2, **new)
    for i in range(5):                                             # bread, cut and laid in a fan
        S.box((-0.045 + 0.022 * i, y + 0.036 + 0.002 * i, 0.02), (0.012, 0.066, 0.084), "stuff", rot=(0, 3 * i - 6, 64 - 2 * i), names="WOOD_DARK VARNISH WALLPAPER_DARK WALLPAPER_DARK", bias=0.62, rim=0.0, decal=own.crust, skip="-y", dens=2.2, **new)


# ================================================================ the hatch to the kitchen and the menu over it

def hatch(S):
    """Serving hatch, 2.0 x 1.2 m: a casing of boards, a thick ledge that reaches 25 cm into the hall, trays and glasses waiting on it. Origin: the hall's
    face of the partition under the middle of the hole, y 0 = the hall's floor; the partition lies between z 0 and z -0.12."""
    S.piece("hatch")
    hall.wall_behind(S)
    y0, y1, w, back = 0.885, 2.09, 1.0, -0.12
    o = dict(dust=0.2, damp=0, dirt=0.3)
    for i, (a, b) in enumerate(((0.120, 0.252), (-0.014, 0.117), (-0.165, -0.017))):          # three planks
        S.box((0.004 * i, y0 + 0.004 + 0.002 * i, (a + b) / 2), (2.10 if a > 0 else 1.99, 0.042, b - a), "rest_wood", rot=(0.5 * (i - 1), 0, 0.10), ledge=True, dens=1.9, **o)
    for s in (-0.72, 0.05, 0.74):                                  # steel angles under it
        S.box((s, y0 - 0.030, 0.118), (0.032, 0.006, 0.215), "hall_steel", skip="+y", dens=1.2, **STEEL)
        S.tube([(s, y0 - 0.190, OUT + 0.014), (s, y0 - 0.036, 0.205)], 0.010, 4, "hall_steel", caps=False, dens=1.2, **STEEL)
    for z, lean in ((0.012, 0.3), (back - 0.012, -0.2)):           # casing on both faces of the partition
        for s in (-1, 1):
            S.box((s * (w + 0.045), (y0 + y1) / 2 + 0.06, z), (0.095, y1 - y0 + 0.02, 0.024), "rest_wood", rot=(0, 0, lean * s), skip="-z" if z > 0 else "+z", dens=1.4, **o)
        S.box((0.0, y1 + 0.045, z), (2.22, 0.095, 0.026), "rest_wood", rot=(0, 0, lean), skip="-z" if z > 0 else "+z", dens=1.4, **o)
    for s in (-1, 1):                                              # its cheeks and head
        S.box((s * (w - 0.009), (y0 + y1) / 2, back / 2), (0.018, y1 - y0, 0.135), "rest_wood", skip="-y+y" + ("+x" if s > 0 else "-x"), dens=1.1, **o)
    S.box((0, y1 - 0.009, back / 2), (2 * w - 0.03, 0.018, 0.135), "rest_wood", skip="+y-x+x", dens=1.1, **o)
    top = y0 + 0.030
    for i in range(6):                                             # trays
        S.box((-0.66 + S.rng.normal(0, 0.008), top + 0.007 + 0.013 * i, 0.055 + S.rng.normal(0, 0.006)), (0.42, 0.009, 0.31), "rest_alu", rot=(0, S.rng.normal(2, 2.5), 0), skip="-y", tray=True, dens=2.0 if i == 5 else 1.0, **STEEL)
    for i, (x, z) in enumerate(((0.58, 0.10), (0.67, 0.13), (0.62, 0.02), (0.78, 0.07), (0.72, -0.05))):
        S.lathe((x, top, z), [(0.026, 0.0), (0.034, 0.088), (0.035, 0.096), (0.031, 0.097)], 8, "hall_glass", own=i % 2, dens=1.8, **STEEL)


def menu_board(S):
    """A slate in a frame, hung a little crooked; chalk, wiped with a wet rag and written over. The words are ours."""
    S.piece("menu_board")
    S.solids.append((A(0, 2.5, -0.10), np.eye(3), A(2, 2, 0.10), S.name))      # the wall
    S.frame((0, 2.54, 0.0), (0, 0, 0.9))
    w, h = 1.36, 0.58
    S.quad((-w / 2, h / 2, 0.018), (w / 2, h / 2, 0.018), (w / 2, -h / 2, 0.018), (-w / 2, -h / 2, 0.018), "rest_menu", hard="", dens=2.6, **CLEAN)
    o = dict(dens=1.6, solid=False, **CLEAN)
    for s in (-1, 1):
        S.box((0, s * (h / 2 + 0.012), 0.017), (w + 0.07, 0.042, 0.034), "rest_wood", rot=(0, 0, 0.25 * s), skip="-z", **o)
        S.box((s * (w / 2 + 0.014), 0, 0.016), (0.042, h + 0.02, 0.032), "rest_wood", skip="-z-y+y", **o)
    S.box((0.36, -h / 2 - 0.020, 0.040), (0.34, 0.012, 0.050), "rest_wood", skip="-z", **o)   # a lath for the chalk
    S.box((0.40, -h / 2 - 0.006, 0.042), (0.050, 0.013, 0.013), "stuff", names="WHITEWASH_DARK SILICATE_LIGHT WHITEWASH_LIGHT", rot=(0, 20, 0), dens=2.4, **STEEL)
    S.frame()


# ================================================================ palms

def other(seed, lift=1.0, count=12):
    """Another plant of the same make: leaves turned, some longer, some lost. The last one hangs broken."""
    r = np.random.default_rng(seed)
    out = []
    for i in range(count):
        a = i * 137.5 + r.normal(0, 14)
        toward = np.cos(np.radians((a + 180) % 360 - 180 - 35))    # the walls are at its back: the long ones point into the room
        low = i % 3 == 0
        out.append((a, 0.50 + 0.20 * toward + r.uniform(-0.04, 0.10), (0.14 if low else 0.44) * lift + r.uniform(-0.05, 0.08), (0.70 if low else 0.34) + r.uniform(-0.1, 0.14), r.uniform(0.25, 0.30)))
    return out + [(r.uniform(20, 70), 0.90, 0.10, 0.0, 0.26)]


def rest(S):
    for name, (spec, ends, aside) in WALLS.items():
        hall.panelling(name, spec, ends, aside)(S)
    corner_post(S)
    for name, (sheets, k) in CURTAINS.items():
        hall.curtain(name, sheets, k)(S)
    hall.table("table_b")(S)
    for name, k in (("chair_c", 2), ("chair_d", 3)):               # sixty chairs of two kinds looked stamped
        hall.chair(name, k=k)(S)
    chair_down(S)
    things_b(S)
    things_c(S)
    meal(S)
    hatch(S)
    menu_board(S)
    hall.palm(S, "palm_b", other(7), (0.05, 0.10), (-0.28, -0.42))
    hall.palm(S, "palm_c", other(21, 0.9, 10), (0.30, 0.10), (-0.42, -0.38), 3.5)
