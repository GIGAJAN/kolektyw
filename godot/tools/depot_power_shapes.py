"""The control rooms of the power buildings (#1276), set "power_room" of bake_depot_props.py. First room: the control room on the top
floor of nastElek. Placed by scripts/depot6/depot6_power_rooms.gd from data/depot6/power_rooms.json (piece, set, at, face, floor, solids).

A piece looks along +z and backs on to z 0; y 0 = floor top; x runs to the RIGHT of whoever looks at it. The board and the desk have x 0
in their middle. Nothing here glows. Reused from other sets, so not made again: the stool (set "annex").
"""
import numpy as np
import cellar_props_kit as kit
import depot_power_paint as own
import depot_water_paint as water
from cellar_props_kit import mix
from cellar_props_shapes import on_face, table, worktop
from depot_heat_shapes import A

# power_plain: nothing yet, the decal paints it all (only a decal can give colour and transparency at once)
kit.MATS.update(power_enamel=own.enamel, power_plain=lambda c, **_: np.zeros(c.u.shape + (3,)))

# ================================================================ the board: six cabinets, x -2.85 .. 2.85

N, W = 6, 0.95
H, FRONT = 2.20, 0.535                                             # top of the caps; the face of the panels (handles reach 0.6)
X = [(-2.5 + i) * W for i in range(N)]
LOW, MID, TOP = 0.13, 0.72, 2.11                                   # foot, seam between door and panel, top of the panel
OPEN = 3                                                           # this one lost a door
# round: x from the cabinet's middle, y, r, needle; square: the same with r = half its side; gone = pulled out
ROUND = [(0, -0.22, 1.72, 0.125, -125), (0, 0.22, 1.72, 0.125, -125), (1, 0.22, 1.72, 0.125, -96), (2, 0.0, 1.68, 0.185, 22), (5, -0.24, 1.76, 0.105, -125), (5, 0.24, 1.75, 0.105, 60)]
SQUARE = [(0, 0.0, 1.475, 0.070, -42), (1, -0.24, 1.475, 0.070, -42), (1, 0.0, 1.475, 0.070, -30), (2, -0.335, 1.78, 0.080, -42), (2, 0.335, 1.78, 0.080, 8), (2, -0.335, 1.56, 0.080, -42),
          (4, -0.29, 1.80, 0.098, -42), (4, 0.0, 1.80, 0.098, -42), (4, 0.29, 1.80, 0.098, -12), (4, -0.29, 1.555, 0.098, -42), (4, 0.0, 1.555, 0.098, 30), (5, 0.0, 1.76, 0.070, -42)]
GONE = (1, -0.22, 1.72, 0.112)
PLATES = ["ГЕНЕР. 1", "ГЕНЕР. 2", "СИНХРОН", "", "ЛИНИИ 1-5", "НАСОСЫ"]
SWITCH = {0: [(-0.30, 20), (-0.10, 0), (0.10, 0), (0.30, -45)], 1: [(-0.30, 0), (-0.10, 45), (0.30, 0)], 2: [(-0.20, 0), (0.0, 90), (0.20, 0)],
          4: [(-0.32, 0), (-0.16, 0), (0.0, 45), (0.16, 0), (0.32, 0)], 5: [(-0.28, 0), (0.0, -45), (0.28, 0)]}
LAMPS = {0: 4, 1: 4, 2: 2, 4: 5, 5: 3}
S_Y, L_Y = 0.825, 0.935                                            # the rows of switches and lamps


def drawing():
    """The net as it runs over the cabinets: two machines on the 6 kV bus, a transformer up to 35 kV, five lines, the station's own 0.4."""
    bus = [(6, [(-2.75, 1.17), (-0.05, 1.17)]), (6, [(0.98, 1.17), (2.78, 1.17)]), (35, [(-0.85, 1.34), (-0.05, 1.34)]), (35, [(0.98, 1.34), (1.86, 1.34)]), (0.4, [(1.98, 1.335), (2.72, 1.335)])]
    drops, things = [], []
    for x in (X[0] - 0.05, X[1] + 0.10):
        drops.append((6, [(x, 1.17), (x, 1.02)]))
        things += [("gen", x, 1.05, 6), ("sw", x, 1.17, 6)]
    for x in (X[0] + 0.28, X[1] - 0.25):
        drops.append((6, [(x, 1.17), (x, 1.31), (x + 0.11, 1.31)]))
        things.append(("sw", x, 1.24, 6))
    drops += [(35, [(X[2] + 0.05, 1.34), (X[2] + 0.05, 1.26)]), (6, [(X[2] + 0.05, 1.20), (X[2] + 0.05, 1.17)])]
    things += [("trans", X[2] + 0.05, 1.255, 35), ("sw", X[2] - 0.25, 1.34, 35), ("sw", X[2] - 0.28, 1.17, 6)]
    for i in range(5):
        x = X[4] - 0.32 + 0.16 * i
        drops.append((6, [(x, 1.17), (x, 1.01)]))
        things.append(("sw", x, 1.09, 6))
    things += [("sw", X[4] - 0.10, 1.34, 35), ("trans", X[5] - 0.20, 1.255, 6)]
    drops += [(0.4, [(X[5] - 0.20, 1.335), (X[5] - 0.20, 1.31)]), (0.4, [(X[5] + 0.08, 1.335), (X[5] + 0.08, 1.03)]), (0.4, [(X[5] + 0.27, 1.335), (X[5] + 0.27, 1.03)])]
    things += [("sw", X[5] + 0.08, 1.22, 0.4), ("sw", X[5] + 0.27, 1.22, 0.4)]
    return bus, drops, things


DRAWN = drawing()


def panel(i):
    """Everything painted on the panel of cabinet i."""
    def f(c, rgb):
        if c.face != "+z":
            return rgb
        rgb = own.net(c, rgb, *DRAWN)
        rgb = own.plate(c, rgb, X[i] + (0.0, 0.03, -0.02, 0, 0.0, 0.02)[i], 1.985, 0.46, 0.085, PLATES[i], 0.040, 20 + i)
        for x, _ in SWITCH[i]:
            rgb = own.switch_seat(c, rgb, X[i] + x, S_Y)
        for j in range(LAMPS[i]):                                  # a paper strip over every lamp
            x = X[i] + lamp_x(i, j)
            m = (np.abs(c.P[..., 0] - x) < 0.040) & (np.abs(c.P[..., 1] - L_Y - 0.036) < 0.009)
            rgb = mix(rgb, "WHITEWASH_DARK", m * (c.n(0.05, 401) > 0.28) * 0.85)
            rgb = mix(rgb, "TAR", m * (np.abs(c.P[..., 1] - L_Y - 0.036) < 0.003) * (np.abs(c.P[..., 0] - x) < 0.028) * 0.7)
        if GONE[0] == i:
            rgb = own.hole(c, rgb, X[i] + GONE[1], GONE[2], GONE[3])
        if i == 5:
            rgb = own.taped(c, rgb, X[5] - 0.02, 1.53, 0.19, 0.26, 3)
        if i == 2:
            rgb = own.taped(c, rgb, X[2] + 0.335, 1.56, 0.15, 0.17, 8)
        for (k, x, y, r, _) in ROUND + SQUARE:                     # dirt that ran from under the instruments
            if k == i and (int(r * 1000) + int(x * 100)) % 3 != 1:
                px, py = c.P[..., 0] - X[i] - x - r * 0.4, y - r - c.P[..., 1]
                rgb = mix(rgb, "WOOD_DARK", ((np.abs(px + 0.01 * (c.n((0.03, 0.1, 0.03), 402) - 0.5)) < 0.008) & (py > 0)) * kit.ss(0.24, 0.06, py) * (c.fine > 0.2) * 0.65)
        return own.dust(c, rgb, 1.55, 2.25, 0.38)
    return f


def lamp_x(i, j):
    n = LAMPS[i]
    return -0.32 + 0.64 * j / (n - 1)


def door(i):
    def f(c, rgb):
        if c.face != "+z":
            return rgb
        rgb = own.vents(c, rgb, X[i] + 0.02, 0.60, 0.50 if i % 2 else 0.36, 4 if i % 2 else 5)
        rgb = own.lock(c, rgb, X[i] + (0.39 if i % 2 else -0.38), 0.52)
        if i in (1, 4):
            rgb = own.danger(c, rgb, X[i] - 0.02, 0.33, 0.085)
        return rgb
    return f


def screws(i, y0, y1, n=3):
    return [(X[i] + s * (W / 2 - 0.035), y) for s in (-1, 1) for y in np.linspace(y0 + 0.04, y1 - 0.04, n)]


def round_gauge(S, x, y, r, needle, seed, z=FRONT, n=10, **k):
    S.tube([(x, y, z), (x, y, z + 0.036), (x, y, z + 0.046)], [r, r, r * 0.95], n, "stuff", names=own.BAKELITE, dens=2.1, damp=0, dust=0, solid=False, decal=own.round_gauge(x, y, r, needle, seed, **k))


def knob(S, x, y, a, z=FRONT):
    """The grip of a rotary switch."""
    S.box((x, y, z + 0.030), (0.020, 0.074, 0.056), "stuff", rot=(0, 0, a), names=own.BAKELITE, skip="-z", dens=1.5, damp=0, solid=False)


def lamp(S, x, y, colour, z=FRONT):
    S.tube([(x, y, z), (x, y, z + 0.022)], [0.021, 0.016], 6, "stuff", names=colour, dens=1.6, damp=0, solid=False, decal=own.lamp)


def wire(S, path, colour, r=0.0065):
    S.tube(path, r, 3, "stuff", names=colour, dens=1.2, damp=0, dust=0, caps=False, solid=False)


def board(S):
    ends = dict(lost=0.06, dens=1.2)
    S.solids.append((A(0, 1.1, 0.25), np.eye(3), A(2.84, 1.08, 0.24), S.name))
    for s in (-1, 1):                                              # the two ends, the left one is what one sees first from the stairs
        x = s * N * W / 2
        q = [(x, TOP, 0.0), (x, TOP, FRONT), (x, LOW, FRONT), (x, LOW, 0.0)]
        S.quad(*(q if s < 0 else [q[1], q[0], q[3], q[2]]), "power_enamel", decal=(lambda c, rgb: own.dust(c, rgb, 1.5, 2.2, 0.4)), **ends)
    S.quad((-2.83, LOW, 0.48), (2.83, LOW, 0.48), (2.83, 0, 0.48), (-2.83, 0, 0.48), "heat_steel", tones=["COAL", "TAR", "CINDER"], lost=0.06, dens=0.8)
    for a, b in ((-2.83, X[OPEN] - W / 2), (X[OPEN] + W / 2, 2.83)):  # the dark behind the seams, else the wall shines through them
        S.quad((a, TOP + 0.05, 0.47), (b, TOP + 0.05, 0.47), (b, LOW, 0.47), (a, LOW, 0.47), "stuff", names="NEAR_BLACK COAL", dens=0.25)
    for i, x in enumerate(X):
        lean = (0.0, 0.25, -0.15, 0.1, 0.3, -0.3)[i]
        S.box((x, (TOP - 0.02 + H) / 2, 0.285), (W - 0.006, H - TOP + 0.02, 0.575), "power_enamel", rot=(0, 0, lean), skip="-z" + ("" if i == OPEN else "-y") + ("-x" if i else "") + ("+x" if i < 5 else ""), lost=0.03, dens=0.9, solid=False)
        if i == OPEN:
            cabinet(S, x)
            continue
        dz = (0.0, 0.004, 0.0, 0, 0.006, 0.0)[i]
        S.box((x, (MID + TOP) / 2, FRONT - 0.015 + dz), (W - 0.014, TOP - MID - 0.010, 0.030), "power_enamel", rot=(0, 0, lean * 0.5), skip="-z", lost=-0.02, dens=2.3, damp=0, dust=0, solid=False,
              screws=screws(i, MID, TOP, 4), decal=panel(i))
        S.box((x, (LOW + MID) / 2, FRONT - 0.012), (W - 0.020, MID - LOW - 0.014, 0.024), "power_enamel", rot=(0, (0, 0, 0, 0, 0, 2.2)[i], (0, 0, 0.3, 0, 0, -1.0)[i]), skip="-z", lost=0.05, dens=1.35, solid=False,
              screws=screws(i, LOW, MID, 2), decal=door(i))
        for j, (dx, a) in enumerate(SWITCH[i]):
            knob(S, x + dx, S_Y, a, FRONT + dz)
        for j in range(LAMPS[i]):
            if (i, j) != (4, 1):                                   # one lamp cap is lost
                lamp(S, x + lamp_x(i, j), L_Y, ("BRICK_SOOT OXIDE_RED BRICK_DARK", "OIL_GREEN_DARK LOCO_GREEN", "WALLPAPER_DARK WALLPAPER SAFETY_YELLOW_FADED")[(i + j) % 3], FRONT + dz)
    for k, (i, dx, y, r, needle) in enumerate(ROUND):
        round_gauge(S, X[i] + dx, y, r, needle, k, n=14 if r > 0.15 else 10, cracked=k in (2, 4))
    for k, (i, dx, y, r, needle) in enumerate(SQUARE):
        S.box((X[i] + dx, y, FRONT + 0.022), (2 * r, 2 * r, 0.044), "stuff", rot=(0, 0, (0, 0, 0, 0, 1.5, 0, 0, -1, 0, 0, 0, 2)[k]), names=own.BAKELITE, skip="-z", dens=2.1, damp=0, dust=0, solid=False,
              decal=own.square_gauge(X[i] + dx, y, r, needle, 10 + k, letter="АВАВАТАВАВАВ"[k], cracked=k == 8))
    gx, gy = X[GONE[0]] + GONE[1], GONE[2]                         # what hangs out of the hole
    wire(S, [(gx - 0.03, gy - 0.02, FRONT - 0.02), (gx - 0.035, gy - 0.05, FRONT + 0.045), (gx - 0.05, gy - 0.17, FRONT + 0.030), (gx - 0.035, gy - 0.25, FRONT + 0.045)], "BRICK_SOOT OXIDE_RED BRICK_DARK")
    wire(S, [(gx + 0.03, gy + 0.01, FRONT - 0.02), (gx + 0.035, gy - 0.03, FRONT + 0.050), (gx + 0.060, gy - 0.14, FRONT + 0.035)], "WALLPAPER_DARK WHITEWASH_DARK PLASTER")
    # --- the cables go down here, in a low steel box up to the corner; it ends under the sill of the window
    S.box((2.945, 0.32, 0.27), (0.17, 0.64, 0.50), "power_enamel", skip="-x-y-z", lost=0.14, dens=1.1)


def cabinet(S, x):
    """The one that was opened: one leaf gone, the other hanging; rows of relays, half the wires pulled out and cut."""
    x0, x1, z0, z1 = x - W / 2 + 0.012, x + W / 2 - 0.012, 0.11, FRONT
    k = dict(tones=own.INSIDE, lost=0.05, damp=0.4)
    S.quad((x0, TOP, z0), (x1, TOP, z0), (x1, LOW, z0), (x0, LOW, z0), "stuff", names="COAL FELT_BLACK FELT_GREY", dens=1.5, damp=0, decal=own.insides)
    S.quad((x0, TOP, z1), (x0, TOP, z0), (x0, LOW, z0), (x0, LOW, z1), "heat_steel", dens=0.9, decal=own.insides, **k)
    S.quad((x1, TOP, z0), (x1, TOP, z1), (x1, LOW, z1), (x1, LOW, z0), "heat_steel", dens=0.9, decal=own.insides, **k)
    S.quad((x0, LOW, z0), (x1, LOW, z0), (x1, LOW, z1), (x0, LOW, z1), "heat_steel", dens=0.9, **dict(k, lost=0.2))
    del S.solids[0]                                                # the board is hollow here: three boxes instead of one, or the relays would be painted black
    S.solids += [(A(c, 1.1, 0.25), np.eye(3), A(w, 1.08, 0.24), S.name) for c, w in (((-2.85 + x0) / 2, (x0 + 2.85) / 2 - 0.01), ((x1 + 2.85) / 2, (2.85 - x1) / 2 - 0.01))]
    r = np.random.default_rng(76)
    for row, y in enumerate((1.84, 1.48, 1.12)):
        for j in range(4):
            if (row, j) in ((0, 2), (2, 0), (1, 3)):               # taken, or never found
                continue
            big = (row + j) % 3 == 0
            S.box((x0 + 0.135 + 0.215 * j, y, z0 + 0.06), (0.15 if big else 0.125, 0.22 if big else 0.18, 0.12), "stuff", rot=(0, 0, r.normal(0, 1.6)), names=own.BAKELITE, skip="-z-y", dens=1.9, damp=0, dust=0.5,
                  decal=own.relay(row * 4 + j, burnt=(row, j) == (1, 2)))
    for y in (0.60, 0.42):
        S.box((x, y, z0 + 0.022), (0.80, 0.050, 0.040), "stuff", names="COAL WALLPAPER_DARK", skip="-z-x+x-y", dens=1.5, damp=0,
              decal=on_face("+z", lambda c, rgb: mix(rgb, "GUARD_BRASS", (np.hypot((c.u % 0.032) - 0.016, c.v - c.h / 2) < 0.007) * 0.9)))
    reds, pale, black, grey = "BRICK_SOOT OXIDE_RED BRICK_DARK", "WALLPAPER_DARK WHITEWASH_DARK PLASTER", "NEAR_BLACK TAR", "GUARD_OLD_COAT GUARD_OLD_CAP_TOP"
    for dx, y, out, drop, colour in ((-0.25, 1.38, 0.34, 0.55, reds), (-0.10, 1.00, 0.40, 0.62, pale), (0.08, 1.36, 0.36, 0.80, black), (0.19, 1.00, 0.30, 0.42, reds), (0.31, 1.70, 0.33, 0.70, grey), (-0.33, 0.58, 0.47, 0.50, black)):
        a = x + dx
        wire(S, [(a, y, z0 + 0.03), (a + 0.01, y - 0.05, z0 + 0.5 * out), (a + 0.03 * np.sin(y * 9), y - 0.45 * drop, z0 + out), (a + 0.05 * np.sin(y * 5), max(y - drop, 0.16), z0 + out * 0.9)], colour, 0.008)
    # --- a bundle that was dragged out and cut, over the sill on to the floor
    S.tube([(x - 0.18, 0.56, z0 + 0.05), (x - 0.14, 0.30, 0.34), (x - 0.10, 0.155, 0.52), (x - 0.04, 0.045, 0.66), (x + 0.10, 0.022, 0.80), (x + 0.16, 0.022, 0.86)], [0.02, 0.024, 0.024, 0.022, 0.021, 0.018], 5, "stuff", names=own.BAKELITE, dens=1.3, damp=0, solid=False)
    # --- the leaf that is left, off its upper hinge
    S.frame((x1 - 0.002, LOW + 0.012, FRONT), (0, 52, 2.6))
    w, h = W / 2 - 0.02, TOP - LOW - 0.05
    def outside(c, rgb):
        if c.face == "+z":
            rgb = mix(rgb, "TAR", ((c.edge > 0.045) & (c.edge < 0.051)) * 0.6)
            return own.brushed(c, rgb, c.text("РЗ-4", 0.11, 0.30, 0.060, 0.015, 6, 0.02), "TEXT_PAPER", 0.75)
        return own.leaf_inside(c, rgb)
    S.box((-w / 2, h / 2, 0), (w, h, 0.020), "power_enamel", lost=0.03, dens=1.5, solid=False, damp=0.5, decal=outside)
    S.box((-w + 0.05, h * 0.50, 0.022), (0.022, 0.13, 0.024), "heat_steel", tones=None, dens=1.5, solid=False)
    S.frame()
    for y in (0.42, 1.75):                                         # hinges of the one that is gone
        S.tube([(x0 - 0.002, y - 0.045, FRONT + 0.004), (x0 - 0.002, y + 0.045, FRONT + 0.004)], 0.012, 4, "heat_steel", tones=None, dens=1.4, solid=False)


# ================================================================ the desk: 2.05 m, the operator at +z, the board behind it at -z

DW, BACK, REST = 2.05, 0.865, 0.745                                # width, height of the back edge, of the part one writes on
Z1, Z2, Z3 = 0.09, 0.50, 0.79                                      # where the slope begins and ends, the front edge


def desk(S):
    h = DW / 2
    k = dict(lost=0.03, dens=1.15, gain=1.12)
    S.quad((h, BACK, 0), (-h, BACK, 0), (-h, 0.03, 0), (h, 0.03, 0), "power_enamel", dens=1.5, lost=0.05, gain=1.15, decal=own.desk_back)
    for s in (-1, 1):                                              # the ends: one sheet folded after the slope
        for za, zb, ya, yb in ((0, Z1, BACK, BACK), (Z1, Z2, BACK, REST), (Z2, 0.73, REST, REST)):
            q = [(s * h, ya, za), (s * h, yb, zb), (s * h, 0.03, zb), (s * h, 0.03, za)]
            S.quad(*(q if s < 0 else [q[1], q[0], q[3], q[2]]), "power_enamel", hard="", **k)
    S.solids.append((A(0, 0.40, 0.30), np.eye(3), A(h - 0.01, 0.38, 0.28), S.name))
    S.quad((-h, BACK, 0), (h, BACK, 0), (h, BACK, Z1), (-h, BACK, Z1), "power_enamel", dens=1.1, lost=0.05)
    tilt = np.degrees(np.arctan2(BACK - REST, Z2 - Z1))
    L = np.hypot(BACK - REST, Z2 - Z1)
    S.frame((0, BACK, Z1), (tilt, 0, 0))
    S.box((0, -0.006, L / 2), (DW, 0.012, L), "power_enamel", skip="-y-x+x-z", dens=2.0, damp=0, dust=0.5, lost=0.0, solid=False, decal=own.slope)
    for i, x in enumerate((-0.80, -0.60, -0.40, 0.33, 0.53, 0.86)):
        def face(c, rgb, x=x, i=i):
            if c.face != "+y":
                return rgb
            px, py = c.u - c.w / 2, c.h / 2 - c.v
            f = own.scale(c, rgb, px, py, 0.068, (-42, -42, -20, -42, 35, -42)[i], 30 + i, fan=True, cracked=i == 2)
            return np.where((np.maximum(np.abs(px), np.abs(py)) < 0.068)[..., None], f, rgb)
        S.box((x, 0.011, 0.100), (0.165, 0.022, 0.160), "stuff", rot=(0, (0, 0, 2, 0, 0, -3)[i], 0), names=own.BAKELITE, skip="-y", dens=2.0, damp=0, dust=0.3, solid=False, decal=face)
    for i in range(14):                                            # a row of switches; two are broken off
        x = -0.865 + 0.115 * i + (0.235 if i > 6 else 0)
        if i in (4, 11) or x > h - 0.06:
            continue
        S.box((x, 0.022, 0.305), (0.016, 0.040, 0.048), "stuff", rot=(0, (0, 0, 40, 0, 0, -35, 0, 0, 40, 0, 0, 0, 40, 0)[i], 0), names=own.BAKELITE, skip="-y", dens=1.5, damp=0, solid=False)
    S.frame()
    # --- what one writes on: linoleum in a steel rim, worn through by sleeves
    S.box((0, REST - 0.020, (Z2 + Z3) / 2), (DW, 0.040, Z3 - Z2), "stuff", names="MUD FLOORBOARDS WOOD VARNISH", grit=0.3, skip="-z-y", dens=1.5, damp=0, decal=lambda c, rgb: mix(worktop(c, rgb), "TAR", (c.edge < 0.008) * 0.7))
    # --- two pedestals, the knees between them
    for s, a, b in ((-1, -h, -0.42), (1, 0.42, h)):
        c, w = (a + b) / 2, b - a
        S.quad((a, REST - 0.04, 0.73), (b, REST - 0.04, 0.73), (b, 0.03, 0.73), (a, 0.03, 0.73), "power_enamel", **k)
        q = [(b if s < 0 else a, REST - 0.04, z) for z in (0.73, 0.02)] + [(b if s < 0 else a, 0.03, z) for z in (0.02, 0.73)]
        S.quad(*(q if s < 0 else [q[1], q[0], q[3], q[2]]), "power_enamel", **k)
        if s > 0:                                                  # a door that no longer shuts
            S.box((c - 0.005, 0.37, 0.752), (w - 0.07, 0.60, 0.020), "power_enamel", rot=(0, -3.0, -1.2), skip="-z", lost=0.06, dens=1.4, solid=False, decal=on_face("+z", lambda c, rgb: kit.mix(rgb, "NEAR_BLACK", c.disc(0.06, c.h * 0.42, 0.014))))
        else:                                                      # three drawers, the middle one left open and empty
            for j, y in enumerate((0.60, 0.395, 0.17)):
                out = (0.0, 0.15, 0.0)[j]
                hh = (0.16, 0.20, 0.22)[j]
                S.box((c, y, 0.740 + out), (w - 0.06, hh, 0.022), "power_enamel", rot=(0, 0, (0.4, -1.6, 0.0)[j]), skip="" if out else "-z", lost=0.06, dens=1.4, solid=False,
                      decal=on_face("+z", pull))
                if out:
                    for sx in (-1, 1):
                        S.quad((c + sx * (w / 2 - 0.05), y + 0.07, 0.73), (c + sx * (w / 2 - 0.05), y + 0.07, 0.74 + out), (c + sx * (w / 2 - 0.05), y - 0.08, 0.74 + out), (c + sx * (w / 2 - 0.05), y - 0.08, 0.73), "heat_steel", dens=1.0)
                        S.quad((c + sx * (w / 2 - 0.05), y + 0.07, 0.74 + out), (c + sx * (w / 2 - 0.05), y + 0.07, 0.73), (c + sx * (w / 2 - 0.05), y - 0.08, 0.73), (c + sx * (w / 2 - 0.05), y - 0.08, 0.74 + out), "heat_steel", dens=1.0)
                    S.quad((a + 0.05, y - 0.075, 0.73), (b - 0.05, y - 0.075, 0.73), (b - 0.05, y - 0.075, 0.74 + out), (a + 0.05, y - 0.075, 0.74 + out), "stuff", names="SOOT MUD DIRT", dens=1.0)
    S.quad((-0.42, 0.72, 0.02), (0.42, 0.72, 0.02), (0.42, 0.03, 0.02), (-0.42, 0.03, 0.02), "stuff", names="NEAR_BLACK COAL SOOT", dens=0.7)
    # --- the sheet of the last shift and a pencil
    S.frame((0.10, REST + 0.002, 0.645), (0, 9, 0))
    S.box((0, 0.003, 0), (0.36, 0.006, 0.25), "paper", skip="-y", dens=2.0, damp=0, dirt=0.5, solid=False, decal=on_face("+y", own.journal))
    S.tube([(0.03, 0.012, 0.03), (0.15, 0.012, -0.03)], 0.005, 4, "stuff", names="OXIDE_RED BRICK_SOOT", dens=1.8, damp=0, solid=False)
    S.frame()


def pull(c, rgb):
    """A drawer's cut-out handle, black with hands."""
    rgb = mix(rgb, "TAR", kit.ss(0.13, 0.03, np.hypot((c.u - c.w / 2) * 0.7, c.v - 0.05) + 0.06 * (c.n(0.04, 411) - 0.5)) * 0.5)
    return mix(rgb, "NEAR_BLACK", ((np.abs(c.u - c.w / 2) < 0.055) & (np.abs(c.v - 0.05) < 0.012)) * 1.0)


# ================================================================ the table under the window

def phone_table(S):
    top = 0.735
    table(S, -0.80, 0.80, 0.02, 0.66, top, 0.055, "dark", n=3, thick=0.035)
    t = top + 0.003
    # --- the telephone: a black bakelite body, its dial, the receiver across it
    S.frame((-0.47, t, 0.30), (0, 14, 0))
    S.box((0, 0.045, 0), (0.215, 0.090, 0.195), "stuff", names=own.BAKELITE, skip="-y", taper=A(0.74, 0.50), dens=2.2, damp=0, dust=0.9)
    lie = 62
    d = A(0, np.cos(np.radians(lie)), np.sin(np.radians(lie)))
    p = A(0, 0.052, 0.071)
    S.tube([p, p + d * 0.012], 0.049, 10, "stuff", names=own.BAKELITE, dens=2.4, damp=0, dust=0.3, solid=False, decal=own.phone_dial)
    for s in (-1, 1):
        S.box((s * 0.045, 0.098, -0.010), (0.014, 0.030, 0.060), "stuff", names=own.BAKELITE, skip="-y", dens=1.8, damp=0, solid=False)
    S.tube([(-0.118, 0.098, -0.008), (-0.112, 0.112, -0.010), (-0.080, 0.126, -0.012), (0.080, 0.126, -0.008), (0.112, 0.112, -0.006), (0.118, 0.098, -0.004)], [0.026, 0.027, 0.014, 0.014, 0.027, 0.026], 6, "stuff", names=own.BAKELITE, dens=2.0, damp=0, dust=0.9, solid=False)
    S.tube([(-0.105, 0.09, -0.01), (-0.165, 0.014, 0.03), (-0.150, 0.007, -0.06), (-0.06, 0.007, -0.12), (0.02, 0.02, -0.095)], 0.006, 3, "stuff", names=own.BAKELITE, dens=1.3, damp=0, solid=False, caps=False)
    S.frame()
    # --- the log of the shifts, left open; a glass in its holder; loose sheets
    S.frame((0.10, t, 0.34), (0, -8, 0))
    S.box((0, 0.013, 0), (0.43, 0.026, 0.30), "paper", skip="-y", decal=water.logbook, dens=2.2, damp=0, dirt=0.4)
    S.frame()
    x, z = 0.49, 0.25
    S.lathe((x, t, z), [(0.030, 0), (0.037, 0.004), (0.035, 0.068), (0.033, 0.070), (0.034, 0.112), (0.030, 0.112), (0.028, 0.030), (0.003, 0.028)], 8, "stuff", names="COAL LEAD_GREY SILICATE", dens=2.8, damp=0, dust=0.3, caps=False, decal=own.holder)
    S.tube([(x + 0.034, t + 0.060, z + 0.010), (x + 0.066, t + 0.054, z + 0.018), (x + 0.064, t + 0.020, z + 0.018), (x + 0.034, t + 0.014, z + 0.010)], 0.005, 4, "heat_steel", tones=["LEAD_GREY", "FENCE_GREY", "SILICATE"], lost=0.05, dens=2, damp=0, solid=False, caps=False)
    for i, (px, pz, a) in enumerate(((0.62, 0.45, 25), (0.55, 0.50, -12), (-0.14, 0.53, 40))):
        flat_sheet(S, px, t + 0.003 + 0.002 * i, pz, a, 0.21, 0.29, i)


def flat_sheet(S, x, y, z, a, w, d, i, curl=0.0):
    B = kit.turn(0, a, 0)
    q = [B @ A(s * w / 2, 0, e * d / 2) + A(x, y + (curl if (s, e) == (1, 1) else 0), z) for s, e in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
    S.quad(*q, "paper", layer="cut", dens=1.6, damp=0, dirt=0.6, decal=lambda c, rgb: (own.journal(c, rgb) if i % 3 else mix(rgb, "CINDER", (((c.v / 0.019) % 1 < 0.4) & (c.edge > 0.025)) * 0.5), own.ragged(c, 0.012, 361 + i)))


# ================================================================ the clock (the works' system clock), its two hands each a piece of their own

CR, CY, TIME = 0.19, 2.75, (3, 20)                                 # radius, height of its middle over the floor, the time it shows


def clock(S):
    """Modelled at its height, or the bake would take the wall under it for the floor."""
    S.tube([(0, CY, 0), (0, CY, 0.060), (0, CY, 0.068)], [CR * 0.97, CR, CR * 0.94], 16, "power_enamel", tones=["COAL", "GLASS_DIRTY", "LEAD_GREY", "FENCE_GREY"], dens=2.2, damp=0, dust=0.5, decal=own.clock_face(CR, CY))


def hand(length, width, angle, z):
    def f(S):
        S.frame((0, CY, z), (0, 0, -angle))
        S.quad((-width * 0.35, length, 0), (width * 0.35, length, 0), (width, -0.035, 0), (-width, -0.035, 0), "stuff", names="NEAR_BLACK COAL TAR", hard="", dens=2.0, damp=0, dust=0, dirt=0)
        S.frame()
    return f


# ================================================================ flat things: no colliders. x, z = metres from the room's south-west corner (map -3, 93)

def traces(S):
    def patch(x0, x1, z0, z1, names, seed, reach=0.72, dens=0.62, y=0.004):
        S.quad((x0, y, z0), (x1, y, z0), (x1, y, z1), (x0, y, z1), "power_plain", layer="cut", hard="", dens=dens, damp=0, dust=0, dirt=0, decal=own.stain(names, seed, reach))
    wet, dust = ["MUD", "TAR", "CINDER", "WOOD_DARK"], ["DIRT", "CONCRETE_DARK", "MORTAR_GREY", "SILICATE_DARK"]
    patch(4.55, 6.08, 1.0, 2.75, wet, 511)                         # rain through the smashed panes of the long window
    patch(5.00, 6.08, 3.9, 6.5, wet, 523, y=0.005)
    patch(2.80, 4.30, 4.6, 6.55, wet, 531, 0.66)
    patch(0.60, 3.30, 0.62, 2.2, dust, 541, 0.66, y=0.003)         # dust nobody walked through, along the board
    patch(3.10, 5.90, 0.62, 1.75, ["SOOT", "CINDER", "DIRT"], 551, 0.60)
    for i, (x, z, a) in enumerate(((3.05, 1.35, 20), (3.38, 1.62, -35), (2.35, 1.15, 70), (4.55, 1.95, 10), (3.55, 3.45, 48), (4.62, 4.55, -18), (1.45, 1.75, -62), (5.35, 5.10, 33))):
        flat_sheet(S, x, 0.007 + 0.0015 * i, z, a, 0.21, 0.295, i, curl=0.02 * (i % 2))
    r = np.random.default_rng(61)
    for _ in range(16):                                            # splinters of glass under the window
        x, z, s = r.uniform(5.35, 6.02), r.choice((1.7, 4.9)) + r.normal(0, 0.45), r.uniform(0.02, 0.06)
        a = r.uniform(0, 360)
        B = kit.turn(0, a, 0)
        S.quad(*[B @ A(*q) * s + A(x, 0.008, z) for q in ((-0.2, 0, -1), (0.3, 0.06, -0.8), (0.7, 0.1, 0.9), (-0.6, 0, 0.5))], "stuff", names="GLASS_DIRTY GLASS_BLOCK SILICATE_LIGHT", layer="cut", hard="", dens=1.0, damp=0, dust=0, dirt=0)


def lining(S):
    """Oil paint and whitewash on the three walls of the room; x, z as in traces(). Room 6.1 x 6.6 m, windows as in works.json."""
    e, top, w, d = 0.010, 3.24, 6.1, 6.6
    k = dict(layer="cut", hard="", dens=0.62, damp=0, dust=0, dirt=0)
    east, north = [(0.70, 6.30, 1.0, 2.4)], [(0.60, 5.80, 1.0, 2.4)]
    def q(pts, side, windows):
        S.quad(*pts, "power_plain", decal=lambda c, rgb: own.wall(c, side, windows), **k)
    for c, half in (((2.95, 1.1, 0.29), (2.84, 1.1, 0.28)), ((5.03, 0.42, 3.1), (1.02, 0.42, 0.4)), ((5.0, 0.70, 6.2), (0.8, 0.05, 0.35))):
        S.solids.append((A(*c), np.eye(3), A(*half), S.name))      # what stands along the walls darkens them
    q([(0.02, top, e), (w, top, e), (w, 0, e), (0.02, 0, e)], "S", ())
    q([(w - e, top, 0), (w - e, top, d), (w - e, 0, d), (w - e, 0, 0)], "E", east)
    q([(w, top, d - e), (2.72, top, d - e), (2.72, 0, d - e), (w, 0, d - e)], "N", north)


def power_room(S):
    m, h = TIME[1] * 6.0, TIME[0] * 30.0 + TIME[1] * 0.5
    for name, make in dict(control_board=board, control_desk=desk, phone_table=phone_table, clock=clock, clock_hour=hand(0.095, 0.0085, h, 0.070), clock_minute=hand(0.145, 0.0060, m, 0.073),
                           control_room_traces=traces, control_room_walls=lining).items():
        S.piece(name)
        S.frame()
        make(S)
        if not any(q[3] == name for q in S.solids):                # the bake asks every piece what shades it; a flat one shades nothing
            S.solids.append((A(0, 50, 0), np.eye(3), A(0.01, 0.01, 0.01), name))
