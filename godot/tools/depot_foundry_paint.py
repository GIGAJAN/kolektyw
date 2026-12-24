"""Paint for the outside of depot 6's foundry (#1018): one material, `foundry`, laid out over each whole wall.

The bricks are the very ones of the neighbouring walls: `brick` below is shaders/wall_photo.gdshaderinc in numpy, reading the same
pictures (textures/photo/wall_brick_*.png) at the same map position, so courses, bond, soot and damp run on round the corner
without a seam. Change that shader or its recipe (data/wall_photo.json) and this set wants a new bake. On top comes what only this
wall has, always as another state of the same bricks where possible, so the pixels stay hard: smoke out of broken panes, the gate
and the round window (heavy soot: the foundry in data/depot6/character.json), water below gaps in the cornice, rust under steel.
Every face knows its place (c.P): x from the wall's left end, y up, z out of the wall; and its wall (Place, below). Colours: palette names only.
"""
import json, os
import numpy as np
from PIL import Image
import cellar_props_kit as kit
import depot_canteen_paint as canteen_paint
from cellar_props_kit import PAL, _hash, mix, ramp, ss
from depot_canteen_paint import shape, spread

HERE = os.path.dirname(os.path.abspath(__file__))
# The photo bricks use two dull browns that the kit keeps out of its props (named after skin); lent to it for this bake only.
BORROWED = {"DULL_BRICK": PAL["GUARD_SKIN_DRIED"], "DULL_BRICK_SHADE": PAL["GUARD_SKIN_DRIED_SHADE"]}

PPM, COURSE, STRIP, STRIPS, PIC_W, PIC_H = 64.0, 7.0, 6.0, 12.0, 512, 504
STATES = ("clean", "soot1", "soot2", "soot3", "damp1", "damp2", "wash1", "wash2")
_pics = {}

# smoke that came out of an opening: x from, x to, its top edge, how high it went, how black
SMOKE = [(4.6, 11.4, 6.8, 3.0, 0.95), (1.95, 2.8, 13.0, 1.1, 0.8), (6.0, 7.0, 13.1, 1.5, 0.9), (8.8, 10.1, 13.0, 1.2, 0.8), (6.9, 9.1, 17.3, 1.6, 1.0), (4.2, 5.9, 10.9, 1.8, 0.7), (13.4, 14.8, 12.9, 0.9, 0.7), (3.0, 3.6, 9.0, 1.4, 0.55)]
# water: x, from y, length, width, strength. Under the gaps in cornice and belt, the ends of the sills, the loose downpipe
RUNS = [(1.62, 13.7, 3.6, 0.20, 1.0), (2.1, 13.7, 1.4, 0.14, 0.8), (5.05, 13.7, 5.8, 0.22, 1.0), (5.45, 13.4, 2.6, 0.12, 0.7), (6.9, 13.7, 0.9, 0.3, 0.8), (10.6, 13.7, 4.6, 0.20, 0.9), (11.1, 13.7, 2.0, 0.12, 0.7),
        (12.4, 13.7, 5.2, 0.18, 1.0), (13.9, 13.7, 0.9, 0.25, 0.8), (1.05, 1.45, 1.3, 0.14, 0.9), (3.6, 1.45, 1.4, 0.13, 0.9), (2.8, 1.4, 1.2, 0.12, 0.8), (12.35, 1.45, 1.4, 0.14, 0.9), (14.6, 1.4, 1.3, 0.2, 0.9),
        (5.95, 7.0, 0.5, 0.2, 0.8), (15.1, 4.3, 4.2, 0.22, 1.0), (14.85, 4.2, 3.9, 0.16, 0.9), (5.6, 7.7, 0.7, 0.13, 0.8), (10.3, 7.7, 0.7, 0.15, 0.8), (2.0, 14.9, 0.9, 0.16, 0.8), (6.3, 16.6, 1.5, 0.16, 0.8), (13.3, 15.1, 1.0, 0.25, 0.9)]


RUST = ((4.86, 6.5, 2.8, 0.07), (4.98, 6.5, 1.5, 0.05), (11.08, 6.5, 3.4, 0.08), (11.2, 6.5, 1.8, 0.05), (15.13, 3.2, 0.9, 0.05), (15.13, 1.75, 0.8, 0.05), (15.15, 9.4, 1.2, 0.04), (15.13, 12.4, 1.0, 0.05),
        (1.9, 1.38, 0.7, 0.05), (2.75, 1.38, 0.9, 0.06), (13.2, 1.38, 0.7, 0.05), (6.7, 7.68, 0.5, 0.05), (8.45, 7.68, 0.6, 0.06), (9.3, 7.68, 0.4, 0.05))


class Place:
    """How one wall lies on the map and what happened to it. side + c = its face, start = the map's x or z at its left end (seen from
    outside), turn = as WallPhoto._turn (E and S walls count their bricks back from there), foot..top = the height the soot and damp are
    measured in, slope(u) = where its roof lies if that is not flat; hot = (u, y, reach, how much): soot from the furnace's chimney;
    shift = own noise, so that no two walls get the same stains."""

    def __init__(self, side, c, start, turn=None, foot=0.0, top=14.0, slope=None, smoke=(), runs=(), rust=(), hot=None, shift=0.0):
        self.side, self.c, self.start = side, c, start
        self.k = {"N": 1, "S": 1, "W": -1, "E": -1}[side]           # one step out of the wall along its bricks
        self.base = {"N": start + c, "W": start + c}.get(side, (2 * turn if turn is not None else 0) - start - c)
        self.foot, self.top, self.slope, self.smoke, self.runs, self.rust, self.hot, self.shift = foot, top, slope, smoke, runs, rust, hot, shift


def gable(u):
    """The slopes the shader knows at both ends of the hall: ridge 18.5 m at 8 m, falling to 14."""
    return 18.5 - np.abs(u - 8.0) * (4.5 / 8.0)


FRONT = Place("N", 140.0, -46.0, top=18.5, slope=gable, smoke=SMOKE, runs=RUNS, rust=RUST)


def along(c):
    """Metres along the bricks, the shader's own count (x + z, or back from the turn)."""
    p = c.o["place"]
    return c.P[..., 0] + p.k * c.P[..., 2] + p.base + pictures()["n"]["start_m"]


def pictures():
    if not _pics:
        tex = os.path.join(HERE, "..", "textures", "photo")
        read = lambda n: np.asarray(Image.open(os.path.join(tex, n + ".png")).convert("RGB"), float) / 255
        _pics["red"] = np.stack([read("wall_brick_" + s) for s in STATES])
        _pics["grey"] = np.stack([read("wall_grey_" + s) for s in STATES])
        _pics["masks"] = read("wall_masks")
        with open(os.path.join(HERE, "..", "data", "wall_photo.json"), encoding="utf8") as f:
            _pics["n"] = json.load(f)["recipe"]
    return _pics


# ---------------------------------------------------------------- wall_photo.gdshaderinc in numpy (red brick, no turn: an N wall)

def fract(a):
    return a - np.floor(a)


def ghash(x, y):
    q = [fract(x * 0.1031), fract(y * 0.1031), fract(x * 0.1031)]
    d = q[0] * (q[1] + 33.33) + q[1] * (q[2] + 33.33) + q[2] * (q[0] + 33.33)
    return fract((q[0] + d + q[1] + d) * (q[2] + d))


def mask(k, x, y):
    """The mask picture, smooth between its texels, repeating."""
    a = pictures()["masks"][..., k]
    h, w = a.shape
    u, v = x * w - 0.5, y * h - 0.5
    i, j = np.floor(u).astype(int), np.floor(v).astype(int)
    f, g = u - i, v - j
    at = lambda p, q: a[q % h, p % w]
    return (at(i, j) * (1 - f) + at(i + 1, j) * f) * (1 - g) + (at(i, j + 1) * (1 - f) + at(i + 1, j + 1) * f) * g


def stains(x, y, k):
    n = pictures()["n"]
    s, a, b = n["seed"], n["stain_m"] * k, n["stain2_m"] * k
    return 0.6 * mask(0, x / a + s * 7.3 + k, y / a + s * 7.3 + k) + 0.4 * mask(0, (x * 0.966 + y * 0.259) / b + s * 3.1 + k * 0.7, (y * 0.966 - x * 0.259) / b + s * 3.1 + k * 0.7)


def lay(px, py, state, kind="red"):
    """The bricks at px, py (texels along the wall and up), each pixel in its own state of wear."""
    strip = np.floor(py / (COURSE * STRIP))
    s = pictures()["n"]["seed"]
    a, b = ghash(strip, np.full_like(strip, s * 91.0)), ghash(strip + 0.5, np.full_like(strip, s * 57.0))
    tx = px + np.floor(a * 32) * 16
    ty = py - strip * COURSE * STRIP + np.floor(b * STRIPS) * COURSE * STRIP
    return pictures()[kind][state, np.floor(PIC_H - ty).astype(int) % PIC_H, np.floor(tx).astype(int) % PIC_W]


def weather(c, windows=()):
    """How dark, wet and pale every spot is: the shader's own numbers, then what happened to this wall alone."""
    n, at = pictures()["n"], c.o["place"]
    x, y = along(c), c.P[..., 1]
    X, Y = (np.floor(x * PPM) + 0.5) / PPM, (np.floor(y * PPM) + 0.5) / PPM
    s = n["seed"]
    grain = mask(2, (np.floor(x * PPM) + 0.5) / 512, (np.floor(y * PPM) + 0.5) / 512)
    s1, s2 = stains(X, Y, 1.0), stains(X + 31.7, Y + 12.3, 1.6)
    m = n["streak_m"]
    run = 0.55 * mask(1, X / m + s * 5.7, Y / (m * 2.3)) + 0.45 * mask(1, X / (m * 0.37) + s * 2.9, Y / (m * 1.7) + 0.4)
    tall, up = at.top - at.foot, Y - at.foot
    below = np.minimum(at.top, at.slope(c.P[..., 0]) if at.slope else at.top) - Y
    soot_h, damp_h = np.clip(tall * n["soot_share"], n["soot_min"], n["soot_max"]), np.clip(tall * n["damp_share"], n["damp_min"], n["damp_max"])
    dark = ss(0.05, 1.0, 1 - below / soot_h + (s1 - 0.5) * 1.5 + (run - 0.5) * 1.1) * n["soot_strength"]
    dark = np.maximum(dark, ss(0.50, 0.85, s2 + (run - 0.5) * 0.15) * n["old_soot"])
    reach = tall * (0.25 + 0.75 * mask(0, X / m + s, np.full_like(X, 0.37)))
    dark = np.maximum(dark, ss(0.64, 0.80, run) * (1 - ss(0.5, 1.0, below / reach)) * n["streak_amount"])
    wet = ss(0.0, 1.0, 1 - up / damp_h + (s1 - 0.5) * 1.6) * n["damp_strength"]
    u = c.P[..., 0]
    for w in windows:                                              # dirty water off a window sill
        d = np.minimum(np.abs(u - w.u0 - 0.1), np.abs(u - w.u1 + 0.1))
        k = np.maximum(1 - d / 0.45, (u >= w.u0) * (u <= w.u1) * ss(0.45, 0.8, run) * 0.8)
        dark = np.maximum(dark, np.clip(k * 1.2 + (run - 0.5), 0, 1) * (1 - ss(0.3, 1.0, (w.y0 - Y) / (1 + 2 * s1))) * n["streak_amount"] * (Y < w.y0))
    pale = ss(0.61, 0.92, stains(X + 7.9, Y + 44.1, 1.25) + (run - 0.5) * 0.2) * n["washed"]
    pale = np.maximum(pale, np.exp(-((up - damp_h * (0.75 + s2 * 0.6)) / 0.22) ** 2) * ss(0.4, 0.7, s2) * n["washed"])
    # -- this wall's own story
    for a, y0, length, width, k in at.runs:
        t = (y0 - Y) / length
        wob = 0.12 * (c.n((9.0, 0.5, 9.0), 241 + int(a * 7), 2) - 0.5)
        w = width * (0.5 + 0.8 * np.sqrt(np.clip(t, 0, 1))) * (0.6 + 0.8 * c.n((0.06, 0.8, 0.06), 242, 2))
        dark = np.maximum(dark, ss(w, w * 0.35, np.abs(u - a - wob)) * (t > -0.02) * ss(1.0, 0.4, t + 0.5 * (s1 - 0.5)) * k)
    if at.hot:
        a, y0, reach, k = at.hot
        dark = np.maximum(dark, ss(1.0, 0.1, np.hypot(u - a, 0.6 * (Y - y0)) / reach + 1.1 * (s1 - 0.5)) * k)
    return dark, wet, pale, (grain - 0.5) * n["ragged"] * 2


def smoke(c):
    """Tongues of soot over the openings, widening and breaking up on the way: 0..1, darker than any state of the photo bricks."""
    u, y, out = c.P[..., 0], c.P[..., 1], np.zeros(c.u.shape)
    lick = c.n((0.22, 1.6, 9.0), 251, 3) - 0.5
    for a, b, y0, high, k in c.o["place"].smoke:
        t = (y - y0) / high
        side = np.minimum(u - a, b - u) + 0.45 * np.clip(t, 0, 1) + 0.5 * (c.n((0.5, 0.9, 9.0), 252, 2) - 0.5)
        out = np.maximum(out, ss(-0.05, 0.40, side) * ss(1.0, 0.0, t + 1.5 * lick) * (y > y0 - 0.45) * k)
    hot = c.o["place"].hot
    if hot:                                                        # the furnace's own soot, washed down in long tongues
        far = np.hypot(u - hot[0], 0.75 * (y - hot[1])) / hot[2]
        out = np.maximum(out, ss(1.0, 0.25, far + 1.3 * (c.n((0.35, 2.2, 9.0), 253, 3) - 0.5) + 0.5 * (c.n(1.1, 254, 2) - 0.5)) * hot[3] * 0.8)
    return out


def sooted(c, rgb, black, g):
    """Two hard steps of soot, their edges broken up by the grain."""
    rgb = mix(rgb, "SOOT", (black + g * 0.5 > 0.28) * 0.42)
    return mix(rgb, "TAR", (black + g * 0.5 > 0.58) * 0.45)


def state(dark, wet, pale, g):
    pick = np.zeros(dark.shape, int)
    lo = lambda v, k: np.clip(np.floor(v * k + g + 0.5), 1, k).astype(int)
    pick = np.where(pale * 2 + g > 0.5, 5 + lo(pale, 2), pick)
    pick = np.where(dark * 3 + g > 0.5, lo(dark, 3), pick)
    return np.where((wet >= dark) & (wet * 2 + g > 0.5), 3 + lo(wet, 2), pick)


def texels(c):
    return along(c) * PPM, c.P[..., 1] * PPM


# ---------------------------------------------------------------- faces of brick

def moss(c, rgb, much=0.0):
    y = c.P[..., 1] - c.o["place"].foot
    grow = c.n(0.12, 227, 3) - 0.32 * ss(0.05, 1.0, y) + much
    return mix(rgb, ramp(0.2 + 0.6 * c.fine, ["GRASS_DARK", "MOSS", "MOSS_LIGHT"]), (grow > 0.70) * (c.fine > 0.25) * 0.75)


def broken(c, rgb, u, y, box, caps):
    """Where bricks are gone: the ones behind, never weathered but furred with dust, lumps of old mortar, a shadow from above."""
    if not caps:
        return rgb
    lost = np.zeros(u.shape)
    for poly, _ in caps:
        lost = np.maximum(lost, shape(c, box, poly))
    px, py = texels(c)
    px, py = px + 137 + 5 * np.sin(np.floor(py / COURSE) * 2.4), py + COURSE * 3 + 2
    own = _hash(np.floor(px / 16), np.floor(py / COURSE), np.zeros_like(px), 77)
    pick = np.select([own > 0.72, own > 0.38], [2, 3], 3)
    stone = lay(px, py, pick)
    lump = c.n(0.045, 311, 2) + 0.25 * (c.fine - 0.5)
    stone = mix(stone, ramp(0.5 + 0.7 * (c.n(0.05, 312, 2) - 0.5) + 0.3 * (c.fine - 0.5), ["MORTAR_DARK", "DIRT", "MORTAR_GREY"]), (lump > 0.57) * 0.85)
    stone = mix(stone * (0.58 + 0.25 * c.n(0.09, 313, 2))[..., None], "BRICK_SOOT", (own > 0.80) * 0.5)
    rgb = rgb * (1 - lost[..., None]) + stone * lost[..., None]
    t = max(1, int(round(1 / 64 / c.px)))
    rgb = mix(rgb, "COAL", np.clip(lost - np.roll(lost, 5 * t, 0), 0, 1) * 0.72)          # the upper edge throws a shadow into the hole
    rim = np.clip(spread(lost, t) - lost, 0, 1)                    # freshly broken faces and loosened joints round it
    return mix(rgb, ramp(c.fine, ["MORTAR_DARK", "BRICK_LIGHT", "BRICK_RED"]), rim * (c.n(0.05, 314, 2) > 0.45) * 0.5)


def rust_runs(c, rgb, u, y):
    """Under the steel beam's ends, the bars of the windows and the hooks of the lost pipe."""
    for a, y0, length, w in c.o["place"].rust:
        k = ss(w, w * 0.2, np.abs(u - a - 0.04 * (c.n((9.0, 0.3, 9.0), 321, 2) - 0.5)) + 0.03 * (c.fine - 0.5)) * (y < y0) * ss(y0 - length, y0 - 0.1, y)
        rgb = mix(rgb, ramp(c.fine, ["RUST", "OXIDE_RED", "RUST"]), k * (c.n((0.03, 0.3, 0.03), 322, 2) > 0.35) * 0.62)
    return rgb


def wall(c, box, caps=(), windows=(), side=None, jamb=None, pier=None, **_):
    dark, wet, pale, g = weather(c, windows)
    black = smoke(c)
    if jamb:                                                       # waggons and shoulders have blackened the gate's edges
        d = np.abs(c.P[..., 0] - jamb[0])
        dark = np.maximum(dark, ss(0.30, 0.04, d) * ss(3.2, 1.2, c.P[..., 1]) * 0.75)
    rgb = lay(*texels(c), state(dark, wet, pale, g))
    rgb = sooted(c, rgb, black, g)
    u, y = box[0] + c.u, box[3] - c.v                              # the picture's own metres
    if pier is None:
        rgb = broken(c, rgb, u, y, box, caps)
        rgb = rust_runs(c, rgb, u, y)
    return moss(c, rgb)


def pier(c, box, caps=(), **o):
    rgb = wall(c, box, caps, **o)
    t = max(1, int(round(1 / 64 / c.px)))
    lost = np.zeros(c.u.shape)
    for poly, _ in caps:
        lost = np.maximum(lost, shape(c, box, poly))
    if caps:
        lump = c.n(0.045, 311, 2) + 0.25 * (c.fine - 0.5)
        rgb = mix(rgb * (1 - 0.22 * lost)[..., None], ramp(c.fine, ["MORTAR_DARK", "MORTAR_GREY"]), lost * (lump > 0.58) * 0.8)
        rgb = mix(rgb, "COAL", np.clip(lost - np.roll(lost, 3 * t, 0), 0, 1) * 0.5)
    return rgb


def worn(c, more=0.0, **_):
    """Any other face of the same bricks: trim, gable bands, reveals. more = extra soot."""
    dark, wet, pale, g = weather(c)
    if abs(c.N[..., 1].mean()) > 0.7:                              # tops and undersides: bricks seen from above
        px, py = (c.P[..., 0] - 46.0) * PPM, (c.P[..., 2] + 140.0) * PPM
    else:
        px, py = texels(c)
    return sooted(c, lay(px, py, state(np.maximum(dark, more + 0.35 * (c.n(0.3, 331, 3) - 0.5)), wet, pale, g)), smoke(c), g)


def trim(c, **_):
    rgb = worn(c, 0.45)
    if c.N[..., 1].mean() > 0.7:
        rgb = mix(rgb, ramp(c.fine, ["TAR", "DIRT", "MOSS"]), (c.n(0.12, 341, 3) > 0.42) * 0.7)
    drip = ss(0.52, 0.72, c.n((0.07, 3.0, 0.07), 342, 2))
    return mix(rgb, "SOOT", drip * 0.35)


def reveal(c, win, box=None, side=None, **_):
    """The thickness of the wall beside a window: brick, dusty, darkest right against the frame."""
    d = -c.P[..., 2]
    rgb = worn(c, 0.4)
    rgb = mix(rgb, "TAR", ss(0.07, 0.165, d + 0.05 * (c.n(0.08, 351, 2) - 0.5)) * 0.55)
    return mix(rgb, ramp(c.fine, ["MORTAR_DARK", "DIRT"]), ss(win.y0 + 0.5, win.y0, c.P[..., 1]) * (c.n(0.07, 352, 2) > 0.4) * 0.6)


def on_end(c, dx, dy, r0, dark):
    """Bricks on end round a centre: their length points outwards."""
    r, a = np.hypot(dx, dy), np.arctan2(dx, dy)
    d, w, p, g = weather(c)
    return lay((r - r0) * PPM + 20, a * r0 * PPM + 3000 * COURSE, state(np.maximum(d, dark + 0.5 * (c.n(0.25, 361, 3) - 0.5)), w * 0, p, g))


def arch(c, win, **_):
    return on_end(c, c.P[..., 0] - win.cu, c.P[..., 1] - win.cy, win.r, 0.5)


def soldier(c, win, **_):
    """Bricks on end over a straight opening."""
    d, w, p, g = weather(c)
    if abs(c.N[..., 1].mean()) > 0.7:
        return worn(c, 0.7)
    pick = state(np.maximum(d, 0.35 + 0.6 * (c.n(0.3, 362, 3) - 0.5)), w * 0, p, g)
    return sooted(c, lay((c.P[..., 1] - win.y1) * PPM + 20, (c.P[..., 0] - win.u0) * PPM + 5000 * COURSE, pick), smoke(c), g)


def soffit(c, win=None, **_):
    return worn(c, 0.8) * 0.85


def ring(c, oculus, **_):
    x, y, r0, _r = oculus
    dx, dy = c.P[..., 0] - x, c.P[..., 1] - y
    rgb = on_end(c, dx, dy, r0, 0.45 + 0.4 * ss(-0.5, 1.5, dy))
    return mix(rgb, "TAR", ss(r0 + 0.05, r0, np.hypot(dx, dy)) * 0.4)


def under(c, **_):
    return worn(c, 0.9) * 0.62


def sill(c, win, **_):
    n = c.N[..., 1].mean()
    x, y, z = c.P[..., 0], c.P[..., 1], c.P[..., 2]
    px, py = (z * PPM + 3000, x * PPM) if n > 0.5 else (y * PPM * 0 + 6 + (y - win.y0) * PPM, x * PPM)
    d, w, p, g = weather(c)
    rgb = lay(px, py + 9000 * COURSE, state(np.maximum(d, 0.45 + 0.5 * (c.n(0.2, 371, 3) - 0.5)), w * 0, p, g))
    if n > 0.5:
        rgb = mix(rgb, ramp(c.fine, ["TAR", "DIRT", "MORTAR_DARK"]), (c.n(0.10, 372, 3) > 0.40) * 0.7)
        return mix(rgb, ramp(c.fine, ["GRASS_DARK", "MOSS", "MOSS_LIGHT"]), (c.n(0.08, 373, 2) > 0.66) * 0.7)
    return mix(rgb, "TAR", ss(0.46, 0.7, c.n((0.05, 0.4, 0.05), 374, 2)) * 0.5)


def infill(c, win, **_):
    """Bricked up later: grey silicate bricks and red ones off the rubble heap, sloppy joints, mortar squeezed out."""
    u, y = c.P[..., 0], c.P[..., 1]
    sway = 0.018 * np.sin(u * 3.1 + 0.7) + 0.02 * (c.n((0.7, 9.0, 9.0), 381) - 0.5)
    px, py = u * PPM + 900, (y + sway) * PPM + COURSE * 41
    row = np.floor(py / COURSE)
    own = _hash(np.floor(px / 17 + 0.5 * (row % 2)), row, np.zeros_like(px), 91)
    dark, wet, pale, g = weather(c)
    pick = state(np.maximum(dark * 0.9, 0.25 + 0.6 * (c.n(0.4, 382, 3) - 0.5)), wet, pale, g)
    red = ((own > 0.42) | ((y > win.y0 + 1.8) & (own > 0.2)))[..., None]
    rgb = np.where(red, lay(px, py, pick), mix(lay(px, py, pick, "grey") * 0.74, "DIRT", np.full(u.shape, 0.35)))
    ooze = (py / COURSE - row < 0.36 * c.n((0.05, 9, 9), 383, 2) + 0.05) & (c.n(0.10, 384, 2) > 0.42)
    rgb = mix(rgb, ramp(c.fine, ["MORTAR_DARK", "CONCRETE_DARK", "MORTAR_GREY"]), ooze * 0.8)
    e = np.minimum(u - win.u0, win.u1 - u)
    rgb = mix(rgb, "TAR", ss(0.07, 0.0, e + 0.03 * (c.n(0.05, 385) - 0.5)) * 0.65)
    return moss(c, rgb)


# ---------------------------------------------------------------- glass, steel, tin

def pane_dirt(c, own, e, y0, y1):
    """One dirty pane: own = its own number 0..1, e = metres to its edge, y0..y1 its height."""
    y = c.P[..., 1]
    t = 0.32 + 0.42 * (own - 0.5) + 0.30 * (c.n(0.17, 401, 2) - 0.5) + 0.12 * (c.fine - 0.5)
    rgb = ramp(t, ["COAL", "STEEL_DARK", "GLASS_DIRTY", "GUARD_GREEN", "CINDER"])
    low = ss(0.45, 0.0, (y - y0) / np.maximum(y1 - y0, 1e-6))
    film = ss(0.45, 0.72, c.n(0.10, 402, 3) + 0.42 * ss(0.10, 0.0, e) + 0.30 * low + 0.25 * (own - 0.5))
    rgb = mix(rgb, ramp(0.5 + c.n(0.05, 403, 2) - 0.5 + 0.3 * (c.fine - 0.5), ["CINDER", "MORTAR_DARK", "DIRT"]), film * 0.72)
    drip = ss(0.60, 0.74, c.n((0.02, 0.7, 0.02), 404, 2))
    return mix(rgb, "TAR", drip * 0.55)


def shatter(c, x, y, w, h, r, whole):
    """What is left of a smashed pane: a jagged hole nearly as large as the pane (mask) and its bright edge."""
    n = 15
    a = np.sort((np.arange(n) + r.uniform(-0.35, 0.35, n)) / n * 2 * np.pi)
    k = r.uniform(0.55, 1.05, n) * (0.72 if whole else 1.0)
    p = [(x + w / 2 * (1 + s * np.clip(1.25 * np.cos(t), -1, 1)), y + h / 2 * (1 + s * np.clip(1.25 * np.sin(t), -1, 1))) for t, s in zip(a, k)]
    m = c.poly(p)
    return m, np.clip(spread(m, 2) - m, 0, 1)


def glass(c, win, **_):
    u, y = c.P[..., 0], c.P[..., 1]
    cw, rh = (win.u1 - win.u0) / win.cols, (win.y1 - win.y0) / win.rows
    i = np.clip(np.floor((u - win.u0) / cw), 0, win.cols - 1)
    j = np.clip(np.floor((win.y1 - y) / rh), 0, win.rows - 1)      # from the top; the arch belongs to the top row
    own = _hash(i, j, np.zeros_like(i), win.seed)
    fu, bottom = (u - win.u0) - i * cw, win.y1 - (j + 1) * rh
    top = np.where(j == 0, win.y1 + win.rise, bottom + rh)
    e = np.minimum(np.minimum(fu, cw - fu), np.minimum(y - bottom, top - y))
    rgb = pane_dirt(c, own, e, bottom, top)
    r = np.random.default_rng(win.seed)
    for q, row in enumerate(win.panes.split()):
        for k, kind in enumerate(row):
            here = (i == k) & (j == q)
            x0, v0 = k * cw, win.rise + q * rh
            if kind == "p":                                        # sooty paper or paint on the inside
                skin = ramp(0.45 + 0.7 * (c.n(0.12, 411 + k, 3) - 0.5) + 0.25 * (c.fine - 0.5), ["TAR", "CINDER", "DIRT", "MORTAR_DARK"])
                rgb = mix(rgb, skin, here * (c.n(0.16, 412, 3) < 0.66) * 0.8)
            if kind in "gsc":
                hole, bright = shatter(c, x0 + 0.03, v0 + 0.03, cw - 0.06, rh - 0.06, r, kind == "c") if kind != "c" else (0, 0)
                if kind != "c":
                    rgb = mix(rgb, "SILICATE_DARK", bright * here * (c.n(0.08, 416, 2) > 0.5) * 0.6)
                    rgb = mix(rgb, "COAL", hole * here * 0.97)
                    rgb = mix(rgb, "TAR", hole * here * (c.n(0.25, 413, 2) > 0.62) * 0.8)                   # something lighter far inside
            if kind == "c":                                        # a star where the stone hit, and one small hole
                cx, cy = x0 + cw * r.uniform(0.3, 0.7), v0 + rh * r.uniform(0.3, 0.7)
                lines = []
                for t in np.arange(4) / 4 * 2 * np.pi + r.uniform(-0.5, 0.5, 4):
                    p, ln = np.array([cx, cy]), [(cx, cy)]
                    for _ in range(int(r.integers(2, 9))):
                        t += r.normal(0, 0.42)
                        p = p + 0.09 * np.array([np.cos(t), np.sin(t)])
                        ln.append(tuple(p))
                    lines.append(ln)
                rgb = mix(rgb, "SILICATE_DARK", c.strokes(lines, 0.010) * here * (c.n(0.07, 415, 2) > 0.38) * 0.75)
                rgb = mix(rgb, "COAL", (np.hypot(u - win.u0 - cx, win.y1 + win.rise - y - cy) < 0.035 + 0.02 * c.fine) * 0.9)
    rgb = mix(rgb, "COAL", ss(0.11, 0.03, np.minimum(u - win.u0, win.u1 - u)) * 0.6)        # the wall's shadow on it
    if win.fill:                                                   # dust from the bricklaying
        rgb = mix(rgb, "MORTAR_DARK", ss(win.bricked + 1.75, win.bricked + 0.55, y + 0.5 * (c.n(0.2, 414, 2) - 0.5)) * 0.5)
    return mix(rgb, "COAL", ss(win.y1 - 0.4, win.y1 + win.rise, y) * 0.5)


def round_glass(c, oculus, smashed, **_):
    x, y, r0, _r = oculus
    dx, dy = c.P[..., 0] - x, c.P[..., 1] - y
    i, j = np.digitize(dx, (-0.48, 0.48)), np.digitize(dy, (-0.48, 0.48))
    e = np.minimum(np.minimum(np.abs(dx + 0.48), np.abs(dx - 0.48)), np.minimum(np.abs(dy + 0.48), np.abs(dy - 0.48)))
    rgb = pane_dirt(c, _hash(i, j, i * 0, 5), np.minimum(e, r0 - np.hypot(dx, dy)), y + (j - 1.5) * 0.96, y + (j - 0.5) * 0.96)
    r = np.random.default_rng(16)
    for a, b in smashed:                                           # the smoke went out here
        hole, bright = shatter(c, r0 - 0.48 + (a - 1) * 0.96 + 0.03, r0 - 0.48 + (1 - b) * 0.96 + 0.03, 0.9, 0.9, r, False)
        here = (i == a) & (j == b)
        rgb = mix(rgb, "SILICATE_DARK", bright * here * (c.n(0.08, 416, 2) > 0.5) * 0.6)
        rgb = mix(rgb, "COAL", hole * here * 0.97)
    return mix(rgb, "COAL", ss(r0 - 0.16, r0 - 0.02, np.hypot(dx, dy)) * 0.6)


def steel(c, win=None, **_):
    """Window bars: grey-green paint, most of it gone, rust underneath."""
    t = 0.5 + 0.6 * (c.n(0.12, 421, 3) - 0.5) + 0.2 * (c.fine - 0.5)
    rgb = ramp(t, ["TAR", "OIL_GREEN_DARK", "PAINT_GREEN_FADED", "LEAD_GREY"])
    bare = 0.6 * c.n(0.35, 422, 3) + 0.4 * c.n(0.05, 423, 2) > 0.44
    return np.where(bare[..., None], kit.rust(c, -0.06), rgb)


def beam(c, **_):
    """The gate's I-beam: scale and rust, soot from below, a number chalked on it long ago."""
    x, y = c.P[..., 0], c.P[..., 1]
    rgb = kit.rust(c, -0.08 + 0.35 * (c.n((0.9, 0.2, 0.2), 431, 3) - 0.5))
    rgb = mix(rgb, "TAR", (c.n((0.35, 0.09, 0.09), 432, 3) > 0.55) * 0.7)
    rgb = mix(rgb, "COAL", ss(2.2, 0.4, np.abs(x - 8)) * 0.35)
    if c.h > 0.2 and c.N[..., 2].mean() > 0.5:                     # rivets in the web
        near = np.abs(((x + 0.1) / 0.45) % 1 - 0.5) * 0.45
        for v in (6.58, 6.72):
            d = np.hypot(near, y - v)
            rgb = mix(rgb, "RUST_BRIGHT", (d < 0.020) * 0.8)
            rgb = mix(rgb, "COAL", ((d >= 0.020) & (d < 0.034)) * 0.7)
    return rgb


def cap(c, pier=0, **_):
    """The pinnacles: rendered brick, the render mostly off, black from the furnace on top."""
    rgb = worn(c, 0.6) * 0.85
    t = 0.45 + 0.6 * (c.n(0.3, 441, 3) - 0.5) + 0.2 * (c.fine - 0.5)
    skin = ramp(t, ["TAR", "MORTAR_DARK", "CONCRETE_DARK", "MORTAR_GREY"])
    rgb = np.where((c.n(0.22, 442 + pier, 3) > 0.47)[..., None], skin, rgb)
    rgb = mix(rgb, "SOOT", ss(0.45, 0.7, c.n((0.09, 1.2, 0.09), 443, 2)) * 0.6)
    return mix(rgb, "MOSS", (c.n(0.09, 444, 2) > 0.70) * (c.N[..., 1].mean() > 0.3) * 0.6)


def pier_top(c, **_):
    return worn(c, 0.7)


def tin(c, tag, win=None, **_):
    return mix(canteen_paint.tin(c, tag) * 0.74, "SOOT", ss(0.45, 0.7, c.n((0.12, 0.9, 0.12), 451, 3)) * 0.55)


def pipe(c, **_):
    return canteen_paint.metal(c, "gutter") * 0.9


def iron(c, **_):
    return kit.rust(c, -0.05)


def flue(c, **_):
    return ramp(0.3 + 0.4 * (c.fine - 0.5), ["COAL", "GUARD_BOOTS", "TAR"])


PAINTERS = dict(wall=wall, worn=worn, pier=pier, pier_top=pier_top, trim=trim, rake=trim, reveal=reveal, arch=arch, soldier=soldier, soffit=soffit, ring=ring, under=under, sill=sill, infill=infill, glass=glass,
                round_glass=round_glass, steel=steel, beam=beam, cap=cap, tin=tin, tin_edge=tin, pipe=pipe, iron=iron, flue=flue)
BRICKS = ("wall", "pier")


def foundry(c, tag="wall", **o):
    far = o["place"].shift
    if far:
        c.n = lambda cell, *a, **k: kit.n3(c.P + np.array([far, 0.0, far * 0.7]), cell, *a, **k)
    rgb = PAINTERS[tag](c, tag=tag, **o)
    if tag in BRICKS:
        # The kit sharpens every picture after painting; these pixels are finished already, so take that back beforehand
        # (or our joints would come out harder than the same joints next door).
        q = rgb.reshape(rgb.shape[0] // kit.SS, kit.SS, rgb.shape[1] // kit.SS, kit.SS, 3).mean((1, 3))
        l = kit.lum(q)
        rgb = rgb / (1 + 0.5 * (l - kit.blur(l, 1)) / np.maximum(l, 0.1)).repeat(kit.SS, 0).repeat(kit.SS, 1)[..., None]
    return rgb
