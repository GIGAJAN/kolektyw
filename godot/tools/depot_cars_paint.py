"""Paint for the garage cars of depot 6 (#801): one material, `car`, that knows where on the car each texel is.

It reads the point on the unbent car (Chart.loc), so shut lines, rubbers, handles, rust and mud sit where they belong on
every car; the noise is moved per car, so no two carry the same stain. Colours: palette names only.
"""
import numpy as np
import cellar_props_kit as kit
from cellar_props_kit import mix, ramp, ss

ARCHES, HUB_Y, ARCH_R = (0.62, 2.72), 0.29, 0.335
SHIFT = {"car_a": 0.0, "car_b": 37.3, "car_c": 81.9}


def seg(x, y, pts):
    """Distance to a line of points."""
    d = np.full(x.shape, 9.0)
    for (ax, ay), (bx, by) in zip(pts, pts[1:]):
        vx, vy = bx - ax, by - ay
        t = np.clip(((x - ax) * vx + (y - ay) * vy) / max(vx * vx + vy * vy, 1e-9), 0, 1)
        d = np.minimum(d, np.hypot(x - ax - t * vx, y - ay - t * vy))
    return d


def runs(bare, length_px, keep):
    """Rust that runs down the picture from every bare spot."""
    run = np.zeros_like(bare)
    k = np.exp(-1.0 / length_px) * keep
    for y in range(1, bare.shape[0]):
        run[y] = np.maximum(run[y - 1], bare[y - 1]) * k[y]
    return run


def car(c, tag="side", spec=None, name="car_a", **o):
    i, fi = c._cell(c.ch.us, (np.arange(c.u.shape[1]) + 0.5) / c.u.shape[1] * c.w)
    k, fk = c._cell(c.ch.vs, (np.arange(c.u.shape[0]) + 0.5) / c.u.shape[0] * c.h)
    a, f, g = c.ch.loc, fi[None, :, None], fk[:, None, None]
    L = (a[k][:, i] * (1 - f) + a[k][:, i + 1] * f) * (1 - g) + (a[k + 1][:, i] * (1 - f) + a[k + 1][:, i + 1] * f) * g
    c.P = L + np.array([SHIFT[name], 0.0, SHIFT[name] * 0.61])     # own noise; the height stays true
    c.L = L
    return PAINTERS.get(tag, body)(c, L[..., 0], L[..., 1], L[..., 2], tag=tag, spec=spec, name=name, **o)


def body(c, x, y, z, tag, spec, name, **_):
    light, dark = spec["paint"]
    side = np.minimum(x, 1.6 - x)                                  # both sides alike in shape, not in stains
    up = np.clip(c.N[..., 1], 0, 1)
    fine, big = c.fine, c.n(0.45, 41, 3)
    mid = c.n(0.16, 42, 3)
    # where water sits: how likely the paint is gone
    wet = 0.5 * ss(0.36, 0.23, y)
    lines = np.full(x.shape, 9.0)                                  # shut lines, painted dark
    rub = np.full(x.shape, 9.0)                                    # edges hands and feet rub
    if tag == "side":
        arch = np.minimum(*[np.hypot(z - q, y - HUB_Y) - ARCH_R for q in ARCHES])
        wet = np.maximum(wet, 0.62 * ss(0.085, 0.0, arch))
        lines = np.minimum(seg(z, y, [(1.53, 0.87), (1.53, 0.31), (1.56, 0.285), (2.24, 0.285), (2.26, 0.31), (2.26, 0.87)]),
                           seg(z, y, [(1.485, 0.87), (1.485, 0.30), (1.22, 0.285), (1.02, 0.45), (0.965, 0.62), (0.95, 0.87)]))
        lines = np.where(z < 1.5, np.maximum(lines, 0.0), lines)
        wet = np.maximum(wet, 0.42 * ss(0.10, 0.0, y - 0.285) * (z > 1.0) * (z < 2.3))            # door bottoms
        wet = np.maximum(wet, 0.42 * ss(0.05, 0.0, 0.865 - y) * (z > 0.6) * (z < 2.4))            # under the window rubbers
        rub = np.minimum(np.abs(y - (0.668 - 0.02 * (z > 2.9))) + 0.004, 9)
    elif tag in ("lid", "top"):
        lines = np.minimum(np.abs(z - 2.43), np.abs(z - 0.61))
        e = np.minimum(np.abs(z - 3.3), np.abs(z - 0.07))
        lines = np.minimum(lines, np.maximum(c.u, 0)) if tag == "lid" else lines
        lines = np.minimum(lines, c.w - c.u) if tag == "lid" else lines
        wet = np.maximum(0.45 * ss(0.10, 0.0, e), 0.38 * ss(0.07, 0.0, lines))
        rub = e
    elif tag in ("nose", "tail"):
        wet = np.maximum(wet, 0.4 * ss(0.07, 0.0, np.abs(y - 0.76)))
        lines = np.minimum(np.abs(y - (0.735 if tag == "nose" else 0.80)), 9)
    elif tag == "post":
        wet = 0.45 * ss(0.12, 0.0, y - 0.86)
    elif tag == "roof":
        lines = np.full(x.shape, 9.0)
        wet = 0.42 * ss(0.10, 0.0, np.minimum(np.minimum(side - 0.235, np.abs(z - 0.95)), np.abs(z - 2.0)))
    elif tag in ("gutter", "rim", "jamb"):
        wet = np.full(x.shape, 0.42)
    t = spec.get("tone", 0.50) + (0.75 + 0.5 * up) * (big - 0.5) + 0.35 * (c.n((0.035, 0.8, 0.035), 48, 2) - 0.5) * (1 - up) + 0.07 * c.photo("rusty_metal_sheet", 1.3) + 0.13 * (fine - 0.5) + 0.18 * (up - 0.4)
    skin = ramp(t, [dark, light, light])
    skin = mix(skin, "WHITEWASH_DARK", ss(0.5, 0.8, c.n(0.3, 44, 3)) * (0.10 + 0.10 * up))        # chalky, sun-dead patches
    hold = 0.50 * c.photo("rusty_metal_04", 1.1, "rb") + 0.55 * c.n(0.24, 43, 3) + 0.25 * (mid - 0.5) - 0.06
    if tag in ("lid", "roof"):                                     # stone chips and leaks: spots of their own on the top faces
        wet = np.maximum(wet, 0.40 * ss(0.66, 0.80, c.n(0.10, 49, 3)))
        t2 = np.minimum(np.abs(np.abs(x - 0.8) - 0.25 - 0.03 * np.abs(z - 1.7)), 9) if tag == "lid" else np.full(x.shape, 9.0)
        skin = mix(skin, dark, ss(0.010, 0.003, t2) * 0.7)         # the pressed ribs
        skin = mix(skin, "LEAD_GREY", (c.n((0.5, 0.5, 0.03), 50, 2) > 0.74) * (fine > 0.4) * 0.35)
    hold = hold + wet + 0.25 * ss(0.012, 0.0, rub) + 0.10 * ss(0.012, 0.0, lines)
    edge = spec["rust"]
    bare = (hold > edge).astype(float)
    blister = ((hold > edge - 0.075) & (bare < 0.5)).astype(float)
    if tag == "side":                                              # paint worn off round the handles
        for hz in (1.60, 1.10):
            d = np.hypot((z - hz) / 1.6, y - 0.755)
            skin = mix(skin, "LEAD_GREY", (ss(0.10, 0.02, d) + 0.5 * (c.n(0.03, 46, 2) - 0.5) > 0.55) * 0.75)
    skin = mix(skin, "RUST_BRIGHT", blister * (0.35 + 0.4 * fine))
    skin = mix(skin, "MORTAR_DARK", np.full(x.shape, spec.get("film", 0.08)) * (0.5 + mid))         # years of garage air
    if np.abs(c.N[..., 1]).mean() < 0.7:
        r = runs(np.maximum(bare, 0.7 * (lines < 0.006) * (mid > 0.55)), 0.075 * c.dens * kit.SS, 0.93 + 0.07 * c.n((0.02, 9.0, 0.02), 47))
        skin = mix(skin, "RUST", r * 0.6)
    rgb = mix(skin, kit.rust(c, 0.04), 0) * (1 - bare[..., None]) + kit.rust(c, 0.02) * bare[..., None]
    lip = np.clip(bare - np.roll(bare, 1, 0), 0, 1)
    rgb = mix(rgb, "GUARD_BOOTS", lip * 0.5)
    holes = (hold > 1.33).astype(float) * (tag == "side")          # rusted right through
    rgb = mix(rgb, "COAL", holes * 0.9)
    if tag == "side":
        rgb = handles(c, rgb, y, z)
        rgb = rgb * (1 - 0.35 * ss(0.03, 0.0, np.abs(y - 0.655)) * (y < 0.668))[..., None]        # shade under the waist line
        if name == "car_c":
            rgb = scrapes(c, rgb, y, z)
    rgb = mix(rgb, "COAL", ss(0.011, 0.006, lines) * 0.9)
    rgb = mix(rgb, light, ss(0.006, 0.0, np.abs(lines - 0.016)) * (fine > 0.45) * 0.35)
    if tag == "tail":                                              # where the number plate was: older paint, two holes
        plate = (np.abs(x - 0.79) < 0.19) & (np.abs(y - 0.575 - 0.03 * (x - 0.79)) < 0.05)
        rgb = mix(rgb, dark, plate * (mid < 0.62) * 0.7)
        rgb = mix(rgb, "COAL", np.minimum(np.hypot(x - 0.67, y - 0.585), np.hypot(x - 0.91, y - 0.59)) < 0.009)
    return dirt(c, rgb, y, z, up, tag)


def handles(c, rgb, y, z):
    for hz in (1.60, 1.10):
        inside = (np.abs(z - hz) < 0.062) & (np.abs(y - 0.757) < 0.019)
        rgb = mix(rgb, "COAL", inside * 0.85)
        bar = (np.abs(z - hz) < 0.056) & (np.abs(y - 0.762) < 0.0085)
        rgb = mix(rgb, "SILICATE" if hz > 1.3 else "MORTAR_GREY", bar * 0.9)
        rgb = mix(rgb, "TAR", (np.hypot(z - hz - 0.0, y - 0.722) < 0.007) * 1.0)                   # key hole
    return rgb


def scrapes(c, rgb, y, z):
    r = np.random.default_rng(5)
    for _ in range(7):
        y0, z0, n = r.uniform(0.42, 0.62), r.uniform(1.35, 1.9), r.uniform(0.2, 0.55)
        d = np.abs(y - y0 - 0.06 * (z - z0))
        rgb = mix(rgb, "LEAD_GREY", (d < 0.004) * (z > z0) * (z < z0 + n) * (c.fine > 0.3) * 0.9)
    return rgb


def dirt(c, rgb, y, z, up, tag="", dust=1.0):
    """Dust lies where it can lie, mud was thrown up by the wheels, and everything turned from the sky is a bit darker."""
    m = c.n(0.14, 105, 3)
    rgb = rgb * (0.70 + 0.30 * np.clip(0.55 + 0.6 * c.N[..., 1], 0, 1))[..., None]
    lie = ss(0.45, 0.95, up) * (0.35 + 0.65 * (c.fine < 0.15 + 0.75 * m)) * dust          # a film of grains, not patches
    rgb = mix(rgb, ramp(0.5 + 0.8 * (c.n(0.05, 106, 2) - 0.5) + 0.3 * (c.fine - 0.5), ["DIRT", "MORTAR_GREY", "MORTAR_GREY"]), lie * 0.5)
    splash = ss(0.40, 0.24, y - 0.20 * (m - 0.45))
    rgb = mix(rgb, ramp(0.5 + 0.9 * (c.n(0.06, 107, 3) - 0.5) + 0.3 * (c.fine - 0.5), ["MUD", "CINDER", "DIRT"]), splash * 0.62)
    thrown = 0.0
    for q in ARCHES:                                               # flung backwards from each wheel
        thrown = np.maximum(thrown, ss(0.62, 0.3, np.hypot((z - q + 0.12) * 0.8, y - 0.2)))
    if tag in ("side", "tail"):
        rgb = mix(rgb, "MUD", thrown * (c.n(0.022, 108, 2) > 0.60) * 0.6)
    return rgb


def glass(c, x, y, z, spec, mid=(0, 0, 0), kind="glass", **_):
    """Dirty panes you can nearly see through: the dark cabin, the seats' backs, dust in the corners and wiper arcs."""
    t = 0.40 + 0.5 * (c.n(0.2, 51, 2) - 0.5) + 0.14 * (c.fine - 0.5)
    rgb = ramp(t, ["COAL", "GUARD_BOOTS", "TAR"])
    ends = abs(c.N[..., 2]).mean() > 0.4
    if ends:
        seat = np.minimum(np.abs(x - 0.48), np.abs(x - 1.12)) + 0.35 * np.maximum(y - 1.06, 0)
        rgb = mix(rgb, "CINDER", (seat < 0.2) * (y < 1.13) * 0.5)
        rgb = mix(rgb, "CINDER", (np.abs(np.hypot(x - 1.12, (y - 0.98) * 1.3) - 0.15) < 0.011) * (z > 1.5) * 0.7)
    else:
        seat = np.abs(z - 1.47 - 0.25 * (y - 0.9))
        rgb = mix(rgb, "CINDER", (seat < 0.09) * (y < 1.03) * 0.5)
    e = np.minimum(np.minimum(c.u, c.w - c.u), np.minimum(c.v, c.h - c.v) * 1.0)
    film = ss(0.42, 0.72, c.n(0.13, 52, 3) + 0.55 * ss(0.09, 0.0, e) + 0.25 * ss(c.h * 0.4, c.h, c.v))
    if ends and z.mean() > 1.5:                                    # two arcs where the wipers last went
        for px in (0.52, 1.1):
            r = np.hypot(x - px, (y - 0.87) * 1.35)
            film = film * np.where((r < 0.40) & (r > 0.12) & (x < px + 0.33), 0.45, 1.0)
    rgb = mix(rgb, ramp(0.5 + c.n(0.05, 53, 2) - 0.5 + 0.3 * (c.fine - 0.5), ["GLASS_DIRTY", "CINDER", "LEAD_GREY"]), film * 0.72)
    drip = ss(0.62, 0.75, c.n((0.018, 0.6, 0.018), 54, 2)) * film
    rgb = mix(rgb, "SILICATE_DARK", drip * 0.35)
    if (c.seed % 3) == 0:                                          # a crack from the corner
        r = np.random.default_rng(c.seed)
        lines = []
        for _ in range(5):
            p, a = np.array([c.w * 0.86, c.h * 0.85]), r.uniform(3.3, 4.5)
            ln = [tuple(p)]
            for _ in range(5):
                a += r.normal(0, 0.16)
                p = p + 0.07 * np.array([np.cos(a), np.sin(a)])
                ln.append(tuple(p))
            lines.append(ln)
        rgb = mix(rgb, "SILICATE_LIGHT", c.strokes(lines, 0.006) * 0.75)
    return mix(rgb, "COAL", ss(0.012, 0.004, e) * 0.8)


def tyre_hub(c, x, y, z, mid, cap=True, **_):
    s = 1 if mid[0] > 0.8 else -1
    dy, dz, out = y - mid[1], z - mid[2], (x - mid[0]) * s
    r, a = np.hypot(dy, dz), np.arctan2(dy, dz)
    t = 0.45 + 0.6 * (c.n(0.07, 61, 3) - 0.5) + 0.25 * (c.fine - 0.5)
    rgb = ramp(t, ["COAL", "TAR", "SOOT", "CINDER"])
    rgb = mix(rgb, "COAL", (r > 0.268) * (((a * 34 / np.pi) % 1) < 0.3) * 0.85)                    # tread blocks
    rgb = mix(rgb, "CINDER", (np.abs(r - 0.235) < 0.005) * 0.8)                                    # moulded ring on the wall
    rgb = mix(rgb, "DIRT", ss(0.55, 0.8, c.n(0.05, 62, 3)) * 0.55)
    steel = (r < 0.18).astype(float)
    m = kit.metal(c, paint=("SILICATE_DARK", "LEAD_GREY"), amount=0.62)
    m = mix(m, "COAL", (np.abs(r - 0.125) < 0.018) * (np.abs(((a / np.pi * 4) % 1) - 0.5) < 0.24) * 0.95)   # slots
    m = mix(m, "TAR", (np.abs(r - 0.168) < 0.009) * 0.8)
    if cap:
        m = mix(m, ramp(0.5 + c.n(0.04, 63, 2) - 0.5, ["LEAD_GREY", "SILICATE", "SILICATE_LIGHT"]), (r < 0.072) * (c.n(0.05, 64, 3) < 0.62) * 0.9)
    else:
        m = mix(m, "COAL", (np.abs(r - 0.045) < 0.011) * (np.abs(((a / np.pi * 2.5) % 1) - 0.5) < 0.2) * 0.9)       # bolt holes
    rgb = rgb * (1 - steel[..., None]) + m * steel[..., None]
    rgb = mix(rgb, "MUD", ss(0.16, 0.02, y) * 0.5)
    return rgb * (0.75 + 0.25 * np.clip(0.6 + c.N[..., 1], 0, 1))[..., None]


def lamp(c, x, y, z, tag, mid, **_):
    dx, dy = x - mid[0], y - mid[1]
    r = np.hypot(dx, dy)
    rim = kit.metal(c, paint=("SILICATE", "LEAD_GREY"), amount=0.55)
    if tag == "socket":
        deep = mix(kit.rust(c, -0.25), "COAL", ss(0.085, 0.03, r) * 0.9)
        deep = mix(deep, "RUST_BRIGHT", (np.hypot(dx - 0.02, dy + 0.03) < 0.014) * 0.8)
    else:
        rib = 0.10 * np.sin(dx * 420)
        deep = ramp(0.45 + rib + 0.6 * (c.n(0.05, 65, 2) - 0.5) - 1.6 * dy, ["GLASS_DIRTY", "SILICATE_DARK", "WHITEWASH_DARK"])
        deep = mix(deep, "DIRT", ss(0.5, 0.75, c.n(0.06, 66, 3) + 0.25 * ss(0.0, -0.08, dy)) * 0.7)
        deep = mix(deep, "TAR", ss(0.072, 0.083, r) * 0.7)
    q = (r < 0.084).astype(float)[..., None]
    return rim * (1 - q) + deep * q


def tail_lamp(c, x, y, z, **_):
    t = 0.45 + 0.6 * (c.n(0.05, 67, 2) - 0.5) + 0.2 * (c.fine - 0.5)
    red = ramp(t, ["BRICK_SOOT", "OXIDE_RED", "BRICK_RED"])
    amber = ramp(t, ["RUST", "RUST_BRIGHT", "VARNISH_LIGHT"])
    rgb = np.where((y > 0.585)[..., None], amber, red)
    rgb = mix(rgb, "COAL", (np.abs(y - 0.585) < 0.005) * 0.8)
    rgb = mix(rgb, "COAL", ss(0.010, 0.003, np.minimum(np.minimum(c.u, c.w - c.u), np.minimum(c.v, c.h - c.v))) * 0.8)
    return dirt(c, rgb, y, z, np.clip(c.N[..., 1], 0, 1))


def grille(c, x, y, z, spec, name, **_):
    bars = ((y * 1000 + 3 * np.sin(x * 9)) % 34) < 17
    r = np.random.default_rng(ord(name[-1]))
    rgb = ramp(0.3 + 0.5 * (c.n(0.1, 68, 2) - 0.5), ["GUARD_BOOTS", "COAL", "TAR"])
    m = kit.metal(c, paint=("SILICATE_DARK", "LEAD_GREY"), amount=0.5)
    gone = np.zeros(x.shape, bool)
    for _ in range(4):
        x0, n = r.uniform(0.45, 1.1), int(r.integers(13, 19))
        gone |= (np.floor(y * 1000 / 34) == n) & (x > x0) & (x < x0 + r.uniform(0.1, 0.3))
    b = (bars & ~gone).astype(float)
    rgb = rgb * (1 - b[..., None]) + m * b[..., None]
    rgb = mix(rgb, "COAL", (((y * 1000 + 3 * np.sin(x * 9)) % 34) > 28) * b * 0.5)
    rgb = mix(rgb, "SILICATE_DARK", (np.abs(((x - 0.8) * 5) % 1 - 0.5) < 0.04) * 0.8)              # uprights
    return rgb * ss(-0.02, 0.05, c.v)[..., None] ** 0.5


def well(c, x, y, z, **_):
    rgb = ramp(0.35 + 0.6 * (c.n(0.12, 69, 3) - 0.5) + 0.2 * (c.fine - 0.5), ["COAL", "GUARD_BOOTS", "SOOT", "MUD"])
    return mix(rgb, "RUST", ss(0.62, 0.8, c.n(0.09, 70, 3)) * 0.4)


def trim(c, x, y, z, **_):
    t = 0.42 + 0.5 * (c.n(0.2, 71, 3) - 0.5) + 0.18 * (c.fine - 0.5)
    rgb = ramp(t, ["GUARD_BOOTS", "SOOT", "MORTAR_DARK", "CINDER"])
    rgb = mix(rgb, "RUST", ss(0.6, 0.75, c.n(0.13, 72, 3)) * 0.5)
    return mix(rgb, "COAL", (np.abs(y - 0.6) < 0.007) * 0.6)


def seat(c, x, y, z, name, **_):
    names = {"car_a": "MUD WOOD_DARK MORTAR_DARK DIRT", "car_b": "COAL TAR SOOT CINDER", "car_c": "SOOT BRICK_SOOT WOOD DIRT"}[name].split()
    rgb = ramp(0.5 + 0.55 * (c.n(0.12, 73, 3) - 0.5) + 0.18 * (c.fine - 0.5), names)
    rgb = mix(rgb, names[0], (np.abs((x * 12.5) % 1 - 0.5) < 0.09) * 0.7)                          # stitched pleats
    torn = c.n(0.09, 74, 3) > 0.70
    rgb = mix(rgb, ramp(c.fine, ["STRAW", "DIRT", "VARNISH_LIGHT"]), torn * 0.85)                  # stuffing
    return dirt(c, rgb, y + 1, z, np.clip(c.N[..., 1], 0, 1))


def dash(c, x, y, z, **_):
    rgb = ramp(0.45 + 0.5 * (c.n(0.1, 75, 3) - 0.5) + 0.2 * (c.fine - 0.5), ["COAL", "TAR", "SOOT"])
    for px in (1.06, 1.19):                                        # two dials in front of the wheel
        r = np.hypot(x - px, y - 0.82)
        rgb = mix(rgb, "SILICATE_DARK", (np.abs(r - 0.045) < 0.006) * 0.9)
    return dirt(c, rgb, y + 1, z, np.clip(c.N[..., 1], 0, 1))


def steel(c, x, y, z, tag, **_):
    if tag == "drum":
        rgb = kit.metal(c, amount=0.8)
        rgb = mix(rgb, "COAL", ss(0.6, 0.75, c.n(0.06, 76, 3)) * 0.6)
    else:
        rgb = kit.metal(c, paint=("SILICATE_DARK", "LEAD_GREY"), amount=0.52, chips=0.25)
    return dirt(c, rgb, y + (1 if tag == "drum" else 0), z, np.clip(c.N[..., 1], 0, 1), dust=0.7)


def rubber(c, x, y, z, **_):
    return ramp(0.4 + 0.5 * (c.n(0.05, 77, 2) - 0.5) + 0.25 * (c.fine - 0.5), ["COAL", "GUARD_BOOTS", "TAR", "CINDER"])


PAINTERS = dict(glass=glass, tyre_hub=tyre_hub, lamp=lamp, socket=lamp, tail_lamp=tail_lamp, grille=grille, well=well, trim=trim, seat=seat,
                dash=dash, bumper=steel, steel=steel, drum=steel, rubber=rubber, tyre=rubber)
